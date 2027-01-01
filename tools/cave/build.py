"""Models the cave, bakes its light with Cycles and writes it out for pack.gd.

    godot --headless --path . --script res://tools/cave/export_plan.gd -- /tmp/cave     (where everything goes)
    python3 tools/cave/build.py [samples] [x0,z0,x1,z1]      (all of it, or one box while working)
    godot --headless --path . --script res://tools/cave/pack.gd -- /tmp/cave

Light is kept per point in three sets the game mixes live: daylight through the
roof and the mouth, lanterns, and the coloured glow of fungus, crystals and doors.
"""
import json, math, sys, time, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy, mathutils
from numba import njit
from scipy.spatial import cKDTree
import field as F, gates, layout, model

OUT = '/tmp/cave'; LMAX = 8.; CHUNK = 24.
B = lambda q: np.stack([np.asarray(q)[..., 0], -np.asarray(q)[..., 2], np.asarray(q)[..., 1]], -1)
unit = lambda v: v / (np.linalg.norm(v, axis=1, keepdims=True) + 1e-9)
COL = dict(rock=(.38, .33, .30), flow=(.52, .48, .42), floor=(.30, .26, .23), wood=(.2, .15, .1))
SETS = ('sky', 'lamp', 'glow')


def add_mesh(name, P, T, tint=None):
    me = bpy.data.meshes.new(name); me.vertices.add(len(P)); me.vertices.foreach_set('co', B(P).ravel().astype(np.float32)); me.loops.add(T.size); me.loops.foreach_set('vertex_index', T.ravel().astype(np.int32)); me.polygons.add(len(T)); me.polygons.foreach_set('loop_start', np.arange(0, T.size, 3, dtype=np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(T), bool))
    m = bpy.data.materials.new(name); m.use_nodes = True; p = m.node_tree.nodes['Principled BSDF']; p.inputs['Roughness'].default_value = 1; p.inputs['Specular IOR Level'].default_value = 0; me.materials.append(m); me.update(calc_edges=True)
    if tint is not None:
        t = me.attributes.new('tint', 'FLOAT_COLOR', 'POINT'); t.data.foreach_set('color', np.c_[tint, np.ones(len(P))].ravel().astype(np.float32)); a = m.node_tree.nodes.new('ShaderNodeAttribute'); a.attribute_name = 'tint'; m.node_tree.links.new(a.outputs['Color'], p.inputs['Base Color'])
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


def feelers(P, N):
    p = P + N * .05; a = unit(np.cross(N, np.where(np.abs(N[:, :1]) < .8, [[1., 0, 0]], [[0, 1., 0]]))); b = np.cross(N, a); r = .01
    V = np.stack([p + a * r, p - a * r * .5 + b * r * .87, p - a * r * .5 - b * r * .87], 1).reshape(-1, 3); o = add_mesh('feel', V, np.arange(len(V)).reshape(-1, 3))
    c = o.data.color_attributes.new('light', 'FLOAT_COLOR', 'POINT'); o.data.color_attributes.active_color = c; o.visible_shadow = o.visible_diffuse = o.visible_glossy = o.visible_transmission = o.visible_camera = False
    for q in o.data.polygons[:1]: pass
    return o


def light(l):
    k = l.get('spot'); d = bpy.data.lights.new('l', 'SPOT' if k else 'AREA' if 'w' in l else 'POINT'); d.energy = l['e']; o = bpy.data.objects.new('l', d); p = mathutils.Vector(B(np.array(l['p'], float))); o.location = p
    d.color = l['c'] if l['kind'] == 'glow' else (1, 1, 1)
    if k: d.spot_size = math.radians(k); d.spot_blend = .55
    if 'w' in l: d.shape = 'RECTANGLE'; d.size, d.size_y = l['w']
    else: d.shadow_soft_size = l['r']
    o.visible_camera = o.visible_glossy = False
    if 'to' in l: o.rotation_euler = (mathutils.Vector(B(np.array(l['to'], float))) - p).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.collection.objects.link(o); return o


def lamps(p, A, th):
    L = list(th.lamps)
    for x, z, w, e, dx, dz in layout.SHAFTS:
        if not th.inside(x, z): continue
        y = layout.roof(x + dx, z + dz, *A[1:3], A[11]) - 5; fl = F.floor_at(A[0], x, z); h = y - fl; L.append(dict(kind='sky', p=(x + dx, y, z + dz), to=(x, fl, z), spot=w * 2, e=e * 40. * h * h * 4 * math.pi * .25, r=.7))
    if th.hi[2] > -330:      # the open sky before the mouth
        for y, h in ((12, 26), (38, 26), (64, 26), (92, 30)): c = p['centre'][y]; w = 2 * p['half'][y] + 22; L.append(dict(kind='sky', p=(c, y, -286.), to=(c, y - 6, -330.), w=(w, h), e=w * h * math.pi * (2.2 if y < 20 else 1.5)))
    return L


def main(spp=24, area=None, draft=False):
    t0 = time.time(); say = lambda *a: print('%4.0f s ' % (time.time() - t0), *a, flush=True)
    p, fl = F.load(OUT); A = layout.arrays(p, fl); lo = np.array([-143., -3., -655.]); hi = np.array([126., 47., -294.])
    if area: lo[[0, 2]], hi[[0, 2]] = area[:2], area[2:]
    boxes = [(lo, hi)]
    if hi[2] > -372:      # the tall crack apart from the low halls; the two grids share a row of cells
        k = math.ceil((-372. - lo[2]) / F.VOX) + 1; q = math.ceil((max(lo[0], -26.) - lo[0]) / F.VOX); top = lo[2] + (k - 1) * F.VOX
        boxes = [(lo, np.array([hi[0], hi[1], top])), (np.array([lo[0] + q * F.VOX, -3., top - F.VOX]), np.array([min(hi[0], 26.), 106., hi[2]]))]
    th = model.Things(A, (lo, hi)); th.stones(); th.teeth(); th.fangs(p['fangs']); L, G = layout.grown(p, A); th.lanterns(L); th.candles(p['doors']); th.rubble(p['doors']); th.fungus(G); th.crystals(layout.CRYSTALS); say('things', len(th.parts))
    M = [F.mesh(a, b, A) for a, b in boxes]; V = np.vstack([m[0] for m in M]); N = np.vstack([m[1] for m in M]); T = np.vstack([m[2] + o for m, o in zip(M, np.cumsum([0] + [len(m[0]) for m in M]))])
    T = T[np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1) > 1e-7]; say('rock', len(V), len(T))
    here = [(i, d) for i, d in enumerate(p['doors']) if th.inside(d['p'][0], d['p'][2])]; S = [gates.sheet(i, d, A) for i, d in here]; S = [(P, N_, np.where((np.einsum('ij,ij->i', np.cross(P[T_[:, 1]] - P[T_[:, 0]], P[T_[:, 2]] - P[T_[:, 0]]), N_[T_[:, 0]]) < 0).mean() > .5, T_[:, ::-1].T, T_.T).T, uv, wk) for P, N_, T_, uv, wk in S]; say('gates', sum(len(x[2]) for x in S)); nr = len(V)
    V = np.vstack([V] + [x[0] for x in S]); N = np.vstack([N] + [x[1] for x in S])      # (dressed with the rock, then taken out again)
    q = F.about(V, *A); W = np.zeros((len(V), 4)); up = N[:, 1]; low = np.clip((V[:, 1] - np.array([F.floor_at(fl, x, z) for x, z in V[:, [0, 2]]])), 0, 99)
    W[:, 0] = q[:, 2]; W[:, 1] = np.clip((up - .66) / .2, 0, 1) * np.clip((4.5 - low) / 1.5, 0, 1); W[:, 2] = np.clip(1.25 - q[:, 0] / 1.8, 0, 1) * W[:, 1]
    damp = np.array([F.vn(x * .13, y * .13, z * .13, 95) for x, y, z in V]); pool = np.array([layout.dry(A[7], x, z) for x, z in V[:, [0, 2]]]); W[:, 3] = np.clip(np.clip(.45 + .9 * damp, 0, 1) * .75 + np.clip(1.5 - pool, 0, .5) * 2 * (low < 1), 0, 1)
    for i, c in enumerate(A[4]): W[:, 0] = np.maximum(W[:, 0], np.clip(1.6 - np.hypot(V[:, 0] - c[0], V[:, 2] - c[1]) / (c[2] * 1.5), 0, 1) * (1 - W[:, 1]))
    hard = np.zeros(len(V))
    for d in p['doors']:      # a gate was hewn where the rock is hard: dripstone gives way some metres round it, raggedly
        o = np.array(d['out'], float); q = V - d['p']; u = np.abs(q @ [o[2], 0, -o[0]]); k = np.flatnonzero((np.abs(q @ o) < 8) & (u < 12) & (q[:, 1] < 16)); r = np.where(q[k, 1] < gates.SPRING, u[k], np.hypot(u[k], q[k, 1] - gates.SPRING)) - gates.HW
        r += np.array([1.9 * F.vn(x * .45, y * .45, z * .45, 71) + 1.0 * F.vn(x * 1.3, y * 1.3, z * 1.3, 72) for x, y, z in V[k]]); hard[k] = np.maximum(hard[k], gates.ss(7.2, 3.8, r))
    W[:, 2] = np.maximum(W[:, 2], hard * (1 - W[:, 1]))      # (on walls; on the ground it is how much it is walked)
    sheets = []
    for (i, d), (P, N_, T_, uv, wk) in zip(here, S):
        x = model.Part(P, T_, N_); x.W = W[nr:nr + len(P)]; nr += len(P); x.W[:, 1] = np.where(wk > 1.5, 1., x.W[:, 1] * (wk < .5)); x.W[:, 2] = np.where(wk > 1.5, 1., np.maximum(wk, x.W[:, 2]));      # (on a gate: how much the stone is worked)
        x.uv = uv; x.uv[uv[:, 2] == 99, 2] = len(p['doors']); x.door = i; sheets.append(x)
    n = len(V) - sum(len(x[0]) for x in S); V, N, W = V[:n], N[:n], W[:n]
    rock = [model.Part(V, T, N)]; rock[0].W = W; rocky = rock + [x for x in th.parts if x.layer is None]; loose = [x for x in th.parts if x.layer is not None]
    say('dressed'); G = {}
    for nm, ps in (('rock', rocky), ('things', loose), ('gate', sheets)):
        if not ps: continue
        o = np.cumsum([0] + [len(x.P) for x in ps]); G[nm] = dict(P=np.vstack([x.P for x in ps]), N=np.vstack([x.N for x in ps]), T=np.vstack([x.F + k for x, k in zip(ps, o)]), W=np.vstack([x.W for x in ps]), tint=np.vstack([x.tint for x in ps]), emit=np.concatenate([x.emit for x in ps]), lay=np.concatenate([np.full(len(x.P), x.layer or 0) for x in ps]), stand=np.concatenate([np.full(len(x.P), x.stand_in) for x in ps]))
    if sheets: G['gate'].update(uv=np.vstack([x.uv for x in sheets]), door=np.concatenate([np.full(len(x.P), x.door) for x in sheets]))
    if 'repaint' in sys.argv: return repaint(G)
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.world = bpy.data.worlds.new('w'); sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs[1].default_value = 0
    g = G['rock']; c = np.array(COL['rock']) * (1 - g['W'][:, :1]) + np.array(COL['flow']) * g['W'][:, :1]; c = c * (1 - g['W'][:, 1:2]) + np.array(COL['floor']) * g['W'][:, 1:2]
    add_mesh('rock', g['P'], g['T'], c)
    if sheets: add_mesh('gate', G['gate']['P'], G['gate']['T'], np.broadcast_to(np.array(COL['rock']) * .9, G['gate']['P'].shape))
    s = add_mesh('things', G['things']['P'], G['things']['T'], np.array(COL['wood']) * G['things']['tint']); s.visible_shadow = False      # posts and caps don't black out their own lamp
    L = lamps(p, A, th); say('lamps', len(L)); obs = {k: [light(l) for l in L if l['kind'] == k] for k in SETS}
    P, Nn = (np.vstack([G[k][q] for k in G]) for q in 'PN'); fe = feelers(P, Nn)
    sc.cycles.samples = spp; sc.cycles.max_bounces = 5; sc.cycles.diffuse_bounces = 4; sc.cycles.sample_clamp_indirect = 3; sc.cycles.use_adaptive_sampling = False; b = sc.render.bake; b.target = 'VERTEX_COLORS'; b.use_pass_direct = b.use_pass_indirect = True; b.use_pass_color = False; sc.world.light_settings.distance = 1.6
    def bake(kind):
        bpy.ops.object.select_all(action='DESELECT'); fe.select_set(True); bpy.context.view_layer.objects.active = fe; bpy.ops.object.bake(type=kind); a = np.zeros(len(P) * 12, np.float32); fe.data.color_attributes['light'].data.foreach_get('color', a); return a.reshape(-1, 3, 4)[:, :, :3].mean(1).astype(float)
    R = {'ao': bake('AO')[:, 0]}; say('ao')
    for k in SETS:
        for j in SETS:
            for o in obs[j]: o.hide_render = j != k
        R[k] = bake('DIFFUSE') if obs[k] else np.zeros((len(P), 3)); say(k, R[k].mean(0).round(3))
    D = np.zeros_like(P)
    for l in L:
        v = np.array(l['p']) - P; d2 = (v * v).sum(1) + .3; u = v / np.sqrt(d2)[:, None]; D += u * (l['e'] / d2 * np.clip((u * Nn).sum(1) + .1, 0, 1))[:, None]
    D = unit(unit(D) * .8 + Nn * .35 + 1e-6); write(G, R, D); chart(A); th.solid += [gates.sheet(i, d, A, True) for i, d in here]; solid(boxes, A, th)
    pools = [dict(p=q.tolist(), line=rim(q)) for q in A[7] if th.inside(q[0], q[1])]; fe.hide_render = True
    json.dump(dict(lamps=[l for l in L if l['kind'] != 'sky'], flames=th.flames, fungi=th.fungi, shafts=[dict(p=l['p'], to=l['to'], w=l['spot']) for l in L if 'spot' in l], pools=pools, box=[lo.tolist(), hi.tolist()]), open(OUT + '/cave.json', 'w'))
    for i, q in enumerate([] if draft else pools): pano(q['p'], A, obs, f'{OUT}/pool_{i}.png')
    say('done')


def rim(q):
    r = []
    for a in np.linspace(0, 2 * math.pi, 48, endpoint=False):
        x = z = 0; k = 1.; c, s = math.cos(q[6]), math.sin(q[6])
        for _ in range(4): u, v = math.cos(a) * k * q[2], math.sin(a) * k * q[3]; x, z = q[0] + u * c - v * s, q[1] + u * s + v * c; k = 1.06 / (1 + .16 * F.vn(x * .35, 7., z * .35, 75) + .05 * F.vn(x * 1.2, 7., z * 1.2, 76))
        r.append([x, z])
    return r


def octa(n):
    n = n / (np.abs(n).sum(1, keepdims=True) + 1e-9); a = n[:, :2].copy(); g = n[:, 2] < 0; s = np.where(a >= 0, 1., -1.); a[g] = ((1 - np.abs(a[:, ::-1])) * s)[g]; return a * .5 + .5


def write(G, R, D):
    head, f, done = [], open(OUT + '/cave.bin', 'wb'), 0; r8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8).tobytes(); en = lambda v: np.sqrt(np.clip(v / LMAX, 0, 1))
    allP = np.vstack([G[k]['P'] for k in G]); allN = np.vstack([G[k]['N'] for k in G]); good = np.flatnonzero(R['ao'] > .03); bad = np.flatnonzero(R['ao'] <= .03); tr = cKDTree(allP[good]); d, i = tr.query(allP[bad], k=6); i = good[i]; w = np.exp(-d / .3) * (np.einsum('ikj,ij->ik', allN[i], allN[bad]).clip(0, 1) + .05) + 1e-9; w /= w.sum(1, keepdims=True)
    for k in SETS: R[k][bad] = (R[k][i] * w[..., None]).sum(1)
    for nm, g in G.items():
        n = len(g['P']); s = slice(done, done + n); done += n; X = np.hstack([R['glow'][s], R['lamp'][s, :1], R['sky'][s, :1], R['ao'][s, None]]); T = g['T']; e = np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); e = np.vstack([e, e[:, ::-1]]); m = np.bincount(e[:, 0], minlength=n)[:, None] + 1e-9
        av = np.stack([np.bincount(e[:, 0], X[e[:, 1], c], n) for c in range(6)], 1) / m; X = np.where(m > .5, .5 * X + .5 * av, X)      # calms the grain
        for _ in range(3): av = np.stack([np.bincount(e[:, 0], X[e[:, 1], c], n) for c in range(3)], 1) / m; X[:, :3] = np.where(m > .5, .5 * X[:, :3] + .5 * av, X[:, :3])
        c0 = en(X[:, :4]); c1 = np.c_[en(X[:, 4]), octa(D[s]), X[:, 5]]; col = g['W'] if nm != 'things' else np.c_[g['tint'], g['lay'] / 255.]; c2 = np.c_[g['emit'], np.zeros((n, 3))]
        T = T[~g['stand'][T[:, 0]]]; c = g['P'][T].mean(1); cell = ((c[:, 0] + 200) // CHUNK).astype(int) * 100 + ((c[:, 2] + 700) // CHUNK).astype(int)
        if nm == 'gate': cell = g['door'][T[:, 0]]      # one piece each
        for k in np.unique(cell):
            t = T[cell == k]; u, inv = np.unique(t, return_inverse=True); t = inv.reshape(-1, 3)[:, ::-1]; head.append(dict(name=f'{nm}_{k}', surf=nm, v=len(u), i=t.size))
            for a in (g['P'][u].astype('<f4').tobytes(), g['N'][u].astype('<f4').tobytes(), r8(col[u]), r8(c0[u]), r8(c1[u]), r8(c2[u]), g['uv'][u].astype('<f4').tobytes() if nm == 'gate' else b'', t.astype('<i4').tobytes()): f.write(a)
    f.close(); json.dump(head, open(OUT + '/head.json', 'w')); print('points', sum(h['v'] for h in head), 'triangles', sum(h['i'] for h in head) // 3, 'pieces', len(head), flush=True)


def repaint(G):
    """What the stone is (flow, ground, worked, damp) written anew into a baked cave.bin whose points have not moved: 2 min instead of 10."""
    b = np.memmap(OUT + '/cave.bin', np.uint8, 'r+'); at = 0
    for nm, g in G.items():
        T = g['T']; T = T[~g['stand'][T[:, 0]]]; c = g['P'][T].mean(1); cell = g['door'][T[:, 0]] if nm == 'gate' else ((c[:, 0] + 200) // CHUNK).astype(int) * 100 + ((c[:, 2] + 700) // CHUNK).astype(int)
        for k in np.unique(cell):
            t = T[cell == k]; u = np.unique(t); n = len(u); assert b[at:at + n * 12].tobytes() == g['P'][u].astype('<f4').tobytes(), 'the points have moved: bake again'
            if nm != 'things': b[at + n * 24:at + n * 28] = (np.clip(g['W'][u], 0, 1) * 255 + .5).astype(np.uint8).ravel()
            at += n * (24 + 16 + (16 if nm == 'gate' else 0)) + t.size * 4
    assert at == len(b); b.flush(); print('repainted')


def solid(boxes, A, th):
    """What people bump into: the same rock, coarser, with the big stones and posts."""
    M = [F.mesh(a, b, A, .8) for a, b in boxes]; S = [m[0][m[2]] for m in M] + [P[T] for P, T in th.solid]; S = np.vstack(S).astype('<f4'); S.tofile(OUT + '/solid.f32'); print('solid', len(S), flush=True)


def chart(A):
    """The caves from above at walking height, for the round map (MiniCharts): 255 air, 0 rock."""
    x = -145 + (np.arange(145) + .5) * 2; z = -670 + (np.arange(185) + .5) * 2; X, Z = np.meshgrid(x, z); y = np.array([F.floor_at(A[0], u, v) for u, v in zip(X.ravel(), Z.ravel())])
    d = np.min([F.ask(np.c_[X.ravel(), y + up, Z.ravel()], *A) for up in (1.6, 3.5, 6.)], 0); (np.clip(.5 - d / 6, 0, 1) * 255).astype(np.uint8).tofile(OUT + '/plan.bin')


def spots(q, A):
    """Free places to look from, just over the water: the middle first (a column may stand there)."""
    P = [np.array([q[0] + math.cos(t) * q[2] * r, q[4] + 1.2, q[1] + math.sin(t) * q[3] * r]) for r, n in ((0., 1), (.5, 9), (.8, 12)) for t in np.arange(n) * math.tau / n]
    return [x for x in P if F.ask(x[None], *A)[0] < -.7] or P[:1]


def pano(q, A, obs, path):
    """What the pool mirrors: the hall seen from its water."""
    from PIL import Image
    sc = bpy.context.scene; c = bpy.data.cameras.new('pano'); c.type = 'PANO'; c.panorama_type = 'EQUIRECTANGULAR'; o = bpy.data.objects.new('pano', c); sc.collection.objects.link(o); sc.camera = o; o.rotation_euler = (math.pi / 2, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = 768, 384; sc.cycles.samples = 16; sc.cycles.use_denoising = True; sc.render.image_settings.file_format = 'OPEN_EXR'; sc.view_settings.view_transform = 'Standard'
    def shoot(ks):
        for k in SETS:
            for l in obs[k]: l.hide_render = k not in ks; l.data.color = l.data.color if k != 'lamp' else (1., .56, .24)
        sc.render.filepath = OUT + '/pano.exr'; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(OUT + '/pano.exr', check_existing=False); a = np.array(im.pixels[:]).reshape(384, 768, 4)[::-1, :, :3]; bpy.data.images.remove(im); return a
    for at in spots(q, A):
        o.location = B(at).tolist(); r = [shoot(('lamp', 'glow'))]
        if r[0].mean() > .002: break              # (else inside a stone)
    r.append(shoot(('sky',)))
    Image.fromarray((np.dstack([np.sqrt(np.clip(r[0] / 4, 0, 1)), np.sqrt(np.clip(r[1].mean(-1) / 4, 0, 1))]) * 255 + .5).astype(np.uint8), 'RGBA').save(path)


if __name__ == '__main__':
    a = [x for x in sys.argv[1:] if x != 'repaint']; main(int(a[0]) if a else 24, [float(v) for v in a[1].split(',')] if len(a) > 1 else None, 'draft' in a)
