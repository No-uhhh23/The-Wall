"""Builds both floors, bakes four kinds of light into them with Cycles and
writes them out for pack.gd.

    python3 tools/lily_house/bake.py [samples] [out dir]      (about 15 minutes)
    python3 tools/lily_house/bake.py like <earlier out dir> [out dir]      (3 minutes)

    HOUSE=emberforge python3 tools/lily_house/bake.py 96 /tmp/ember_bake      (another house: tools/emberforge/room.py)

The second is for small changes of shape: every point takes the light of the
nearest one in the earlier bake.

Light is kept per point, one set for each thing that changes on its own in the
game: lamps and fire (in colour), the sky at the windows, the cauldron, the
tree's glow. Each point also gets the way most light comes from, so carved and
woven surfaces still catch it.
"""
import json, os, shutil, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
import blend
from blend import B
from kit import Kit, A, unit
from textures import LAYERS
import ground, upper
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

SETS = ('lamps', 'sky', 'brew', 'magic')
LMAX = 8.0            # brightest light kept, as in lily_house_light.gdshaderinc
CELL = 3.0
HERE = os.path.dirname(os.path.abspath(__file__))
HOUSE = os.environ.get('HOUSE', 'lily')      # another folder of tools/ with a room.py (emberforge): one floor, middle at the origin


def kits():
    if HOUSE != 'lily': sys.path.insert(0, os.path.join(HERE, '..', HOUSE)); import room; k = Kit(7); room.make(k); return {'ground': k}
    g, u = Kit(3), Kit(5); ground.make(g); upper.make(u); return {'ground': g, 'upper': u}


def matte():
    """Bake materials: colour and nothing else."""
    for m in bpy.data.materials:
        p = m.node_tree.nodes.get('Principled BSDF')
        if p is None: continue
        for l in list(m.node_tree.links):
            if l.to_node == p and l.to_socket.name.startswith('Emission'): m.node_tree.links.remove(l)
        p.inputs['Emission Strength'].default_value = 0; p.inputs['Metallic'].default_value = 0; p.inputs['Roughness'].default_value = 1; p.inputs['Specular IOR Level'].default_value = 0


def lights(K):
    L = {s: [] for s in SETS}
    for f, k in K.items():
        for l in k.lamps:
            kd = l['kind']
            if kd.startswith('sky'):
                _, side, w, h = kd.split(':'); w, h = float(w), float(h); d = bpy.data.lights.new('sky', 'AREA'); d.shape = 'RECTANGLE'; d.size, d.size_y = w, h; d.energy = np.pi * w * h * 1.0; d.spread = np.pi
                o = bpy.data.objects.new('sky', d); inward = {'front': (0, 0, -1), 'back': (0, 0, 1), 'left': (1, 0, 0), 'right': (-1, 0, 0)}[side]; import mathutils
                p = A(l['p']) - A(inward) * .06; o.location = B(p).tolist(); o.rotation_euler = mathutils.Vector(B(A(inward)).tolist()).to_track_quat('-Z', 'Y').to_euler(); bpy.context.scene.collection.objects.link(o); L['sky'].append(o)
            else:
                o = blend.lamp(l); o.data.color = l['c'] if kd in ('lamp', 'fire') else (1, 1, 1); L['lamps' if kd in ('lamp', 'fire') else kd].append(o)
    return L


def toward(P, N, K):
    """The way most of the light comes from at each point."""
    D = np.zeros_like(P); 
    for k in K.values():
        for l in k.lamps:
            e = l['e'] * (14. if l['kind'].startswith('sky') else 1.); v = A(l['p']) - P; d2 = (v * v).sum(1) + .02; u = v / np.sqrt(d2)[:, None]
            D += u * (e / d2 * np.clip((u * N).sum(1) + .15, 0, 1))[:, None]
    return unit(D + N * 1e-3)


def octa(n):
    n = n / (np.abs(n).sum(1, keepdims=True) + 1e-9); a = n[:, :2].copy(); neg = n[:, 2] < 0
    s = np.where(a >= 0, 1., -1.); a[neg] = ((1 - np.abs(a[:, ::-1])) * s)[neg]; return a * .5 + .5


def feelers(name, k, both=False):
    """A tiny floating triangle just off every point of a floor: the light is
    baked on these, not on the model, whose points sit in corners and seams
    where a ray starts out already blocked. Leaves get one on each side."""
    P, N, leaf = [], [], []
    for (g, s), ps in k.groups.items():
        for p in ps: P.append(p.P); N.append(p.N); leaf.append(np.full(len(p.P), both or s == 'leaf'))
    P, N, leaf = np.vstack(P), unit(np.vstack(N)), np.concatenate(leaf); w = np.flatnonzero(leaf); at = np.r_[np.arange(len(P)), w]; n = np.vstack([N, -N[w]]); p = P[at] + n * .007
    a = unit(np.cross(n, np.where(np.abs(n[:, :1]) < .8, [[1., 0, 0]], [[0, 1., 0]]))); b = np.cross(n, a); r = .0015
    V = np.stack([p + a * r, p - a * r * .5 + b * r * .87, p - a * r * .5 - b * r * .87], 1).reshape(-1, 3); m = len(p)
    me = bpy.data.meshes.new(name); me.vertices.add(m * 3); me.vertices.foreach_set('co', B(V).ravel().astype(np.float32)); me.loops.add(m * 3); me.loops.foreach_set('vertex_index', np.arange(m * 3, dtype=np.int32)); me.polygons.add(m); me.polygons.foreach_set('loop_start', np.arange(0, m * 3, 3, dtype=np.int32))
    mt = bpy.data.materials.new(name); mt.use_nodes = True; q = mt.node_tree.nodes['Principled BSDF']; q.inputs['Specular IOR Level'].default_value = 0; me.materials.append(mt); me.update(calc_edges=True)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); c = me.color_attributes.new('light', 'FLOAT_COLOR', 'POINT'); me.color_attributes.active_color = c
    o.visible_shadow = o.visible_diffuse = o.visible_glossy = o.visible_transmission = o.visible_camera = False
    return o, at, len(P)


def felt(f):
    o, at, n = f; a = np.zeros(len(o.data.vertices) * 4, np.float32); o.data.color_attributes['light'].data.foreach_get('color', a); v = a.reshape(-1, 3, 4)[:, :, :3].mean(1).astype(float)
    return np.stack([np.bincount(at, v[:, c], n) for c in range(3)], 1) / np.bincount(at, minlength=n)[:, None]


def face_the_room(k, f):
    """Cycles lights both sides of everything, the game only the front: any piece
    that gets its light from behind is turned round. f: feelers(both=True), baked."""
    o, at, n = f; a = np.zeros(len(o.data.vertices) * 4, np.float32); o.data.color_attributes['light'].data.foreach_get('color', a); v = a.reshape(-1, 3, 4)[:, :, :3].mean((1, 2)).astype(float)
    front, back = v[:n], v[n:]; done = 0; turned = {}
    for (g, s), ps in k.groups.items():
        for p in ps:
            m = len(p.P); lf, lb = front[done:done + m], back[done:done + m]; done += m
            if s in ('leaf', 'glass'): continue
            _, w = np.unique(np.round(p.P * 5e3), axis=0, return_inverse=True); w = w.ravel(); e = w[p.F]; q = w.max() + 1
            _, c = connected_components(coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 2]])), (q, q)), directed=False); fc = c[e[:, 0]]; c = c[w]; cnt = np.bincount(c); nc = len(cnt)
            ed = np.sort(np.vstack([e[:, :2], e[:, 1:], e[:, ::2]]), 1); ed = ed[:, 0] * q + ed[:, 1]; _, i, times = np.unique(ed, return_inverse=True, return_counts=True); shut = np.bincount(np.tile(fc, 3), times[i] != 2, nc) == 0      # no loose edge: a body with an inside
            mid = np.stack([np.bincount(c, p.P[:, x]) / cnt for x in range(3)], 1)[fc]; x, y, z = (p.P[p.F[:, j]] - mid for j in range(3)); vol = np.bincount(fc, np.einsum('ij,ij->i', x, np.cross(y, z)), nc)
            lf, lb = np.bincount(c, lf) / cnt, np.bincount(c, lb) / cnt; bad = np.where(shut, vol < 0, (lb > .01) & (lf < .2 * lb))
            if bad.any(): i = bad[c]; j = i[p.F[:, 0]]; p.F = np.where(j[:, None], p.F[:, ::-1], p.F); p.N = np.where(i[:, None], -p.N, p.N); name = LAYERS[p.mat][0]; turned[name] = turned.get(name, 0) + int(j.sum())
    print('turned round', turned, flush=True)


def main(spp=96, out='/tmp/lily_bake', like=None):
    os.makedirs(out, exist_ok=True); t0 = time.time(); K = kits(); sc = blend.reset(); blend.sky((0, 0, 0), 0)
    obs = {f: blend.build(k) for f, k in K.items()}; matte(); L = lights(K); F = {f: feelers('both_' + f, k, True) for f, k in K.items()}
    for f, d in obs.items():
        for (g, s), o in d.items():
            if g in ('QuiltTucked',): o.hide_render = True
            if g in ('Hot', 'Hammer', 'Hand', 'ChestLid', 'RecipeBook', 'BedCushions', 'Quill', 'Quill2') or g.startswith('Door') or s == 'glass': o.visible_shadow = False; o.visible_diffuse = False
    sc.cycles.samples = max(spp // 3, 1); sc.cycles.max_bounces = 5; sc.cycles.diffuse_bounces = 4; sc.cycles.transparent_max_bounces = 16; sc.cycles.sample_clamp_indirect = 3; sc.cycles.use_adaptive_sampling = False
    b = sc.render.bake; b.target = 'VERTEX_COLORS'; b.use_pass_direct = True; b.use_pass_indirect = True; b.use_pass_color = False; sc.world.light_settings.distance = .10
    print('scene %.0f s' % (time.time() - t0), flush=True); res = {}

    def bake(f, kind):
        t = time.time(); bpy.ops.object.select_all(action='DESELECT'); o = F[f][0]; o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.bake(type=kind); v = felt(F[f]); print(f, kind, '%.0f s' % (time.time() - t), 'mean', v.mean(0).round(4), flush=True); return v
    for o in L['brew'] + L['magic']: o.hide_render = True
    n = sc.cycles.samples; sc.cycles.samples = 1
    for f in K: bake(f, 'DIFFUSE'); face_the_room(K[f], F[f]); bpy.data.objects.remove(F[f][0]); F[f] = feelers('feel_' + f, K[f])
    if like:
        for f, k in K.items(): write(f, k, K, borrow(k, f'{like}/{f}'), None, out)
        rest(K, out); [shutil.copy(f'{like}/room_{f}.png', out) for f in K]; return
    sc.cycles.samples = n
    open_ = {f: bake(f, 'AO')[:, 0] for f in K}
    for s in SETS:
        for q in SETS:
            for o in L[q]: o.hide_render = q != s
        for f in K: res[f, s] = np.zeros((F[f][2], 3)) if s == 'brew' and f == 'upper' else bake(f, 'DIFFUSE')
    for o, _, _ in F.values(): o.hide_render = True
    for f, k in K.items(): write(f, k, K, {s: res[f, s] for s in SETS}, open_[f], out)
    rest(K, out); rooms(K, obs, L, out); print('all %.0f s' % (time.time() - t0))


def rest(K, out):
    json.dump({f: dict(lamps=[l for l in k.lamps if not l['kind'].startswith('sky')], flames=k.flames, spots=k.spots, boxes=k.boxes) for f, k in K.items()}, open(f'{out}/house.json', 'w'))


def borrow(k, path):
    """The light of an earlier bake, for the points of k: from the nearest ones in the same part that face the same way."""
    blob = open(path + '.bin', 'rb').read(); o = 0; old = {}
    for h in json.load(open(path + '.json')):
        v = h['v']; P, N = (np.frombuffer(blob, '<f4', v * 3, o + a * v).reshape(-1, 3).astype(float) for a in (0, 12)); a, b = (np.frombuffer(blob, np.uint8, v * 4, o + q * v).reshape(-1, 4) for q in (36, 40)); o += v * 48 + h['i'] * 4
        if h['frame']: M = np.array(h['frame']).reshape(4, 3).T; P = P @ M[:, :3].T + M[:, 3]; N = unit(N @ M[:, :3].T)
        old.setdefault((h['group'].split('_')[0], h['surf']), []).append((np.c_[P, N * .03], (np.c_[a, b[:, :2]] / 255.) ** 2 * LMAX))
    R = []
    for (g, s), ps in k.groups.items():
        at, lit = (np.vstack(q) for q in zip(*old[g, s])); d, i = cKDTree(at).query(np.c_[np.vstack([p.P for p in ps]), unit(np.vstack([p.N for p in ps])) * .03], k=4); w = np.exp(-d / .004) + 1e-9 / (d + 1e-3); R.append(((w / w.sum(1, keepdims=True))[..., None] * lit[i]).sum(1)); far = (d[:, 0] > .02).sum()
        if far: print(path, g, s, 'points that moved', far, 'of', len(d))
    R = np.vstack(R); return dict(lamps=R[:, :3], sky=R[:, 3:4].repeat(3, 1), brew=R[:, 4:5].repeat(3, 1), magic=R[:, 5:6].repeat(3, 1))


def calm(P, F, v, n=2):
    """Takes the grain out of the light: each point leans on its neighbours in the same piece."""
    m = len(P); i = np.concatenate([F[:, 0], F[:, 1], F[:, 2], F[:, 1], F[:, 2], F[:, 0]]); j = np.concatenate([F[:, 1], F[:, 2], F[:, 0], F[:, 0], F[:, 1], F[:, 2]])
    c = np.bincount(i, minlength=m)[:, None] + 1e-9
    for _ in range(n): s = np.stack([np.bincount(i, v[j, q], m) for q in range(v.shape[1])], 1) / c; v = np.where(c > .5, .5 * v + .5 * s, v)
    return v


def unbury(floor, k, res, free):
    """free: how open each point is; the ones buried in something else borrow the light of the nearest that isn't."""
    allP, allN = (np.vstack([getattr(p, q) for ps in k.groups.values() for p in ps]) for q in 'PN'); good = free > .06; tree = cKDTree(allP[good]); bad = np.flatnonzero(~good); print(floor, 'buried points', len(bad))
    dist, i = tree.query(allP[bad], k=8); g = np.flatnonzero(good)[i]; w = np.exp(-dist / .03) * (np.einsum('ikj,ij->ik', allN[g], allN[bad]).clip(0, 1) + .05) + 1e-9; w /= w.sum(1, keepdims=True)
    for q in SETS: res[q][bad] = (res[q][g] * w[..., None]).sum(1)


def write(floor, k, K, res, free, out):
    """free: see unbury(); None when the light was borrowed whole and has had all this done to it."""
    if free is not None: unbury(floor, k, res, free)
    head = []; blob_ = open(f'{out}/{floor}.bin', 'wb'); done = 0; leaves = {}
    for (g, s), ps in k.groups.items():
        n = np.cumsum([0] + [len(p.P) for p in ps]); P = np.vstack([p.P for p in ps]); N = np.vstack([p.N for p in ps]); F = np.vstack([p.F + o for p, o in zip(ps, n)])
        V = {q: res[q][done:done + len(P)] for q in SETS}; done += len(P)
        if g.startswith('Door') and free is not None:
            I = np.linalg.inv(k.origin[g]); at = np.c_[P @ I[:3, :3].T + I[:3, 3], N @ I[:3, :3].T * .05]; flip = [1, 1, -1, 1, 1, -1]
            if 'Front' in g: j = cKDTree(at).query(at * flip)[1]; V = {q: np.maximum(v, .85 * v[j]) for q, v in V.items()}; leaves[g[-1], s] = at, V      # a leaf's other face lies against the wall: lit like its brother, for when it is shut
            else: there, lit = leaves[g[-1], s]; j = cKDTree(there).query(at)[1]; V = {q: v[j] * (.32 if q == 'sky' else .6) for q, v in lit.items()}; V['sky'] = np.maximum(V['sky'], .05)      # these stand out in the garden, where no light is baked
        W = calm(P, F, n=int(free is not None), v=np.hstack([V['lamps'], V['sky'][:, :1], V['brew'][:, :1], V['magic'][:, :1]])); en = lambda v: np.sqrt(np.clip(v / LMAX, 0, 1)); D = octa(toward(P, N, K))
        lay = np.concatenate([np.full(len(p.P), p.mat) for p in ps]); C = np.c_[np.vstack([p.tint for p in ps]), lay / 255.]
        c0 = en(W[:, :4]); c1 = np.c_[en(W[:, 4:6]), D]; c2 = np.c_[np.concatenate([p.emit for p in ps]), np.concatenate([p.sway for p in ps]), np.clip(np.concatenate([p.gloss for p in ps]) / 2, 0, 1), np.ones(len(P))]
        UV = np.vstack([p.UV for p in ps]); M = k.origin.get(g); 
        if M is not None: I = np.linalg.inv(M); P = P @ I[:3, :3].T + I[:3, 3]; N = unit(N @ np.linalg.inv(I[:3, :3]))
        cell = np.zeros(len(F), int) if g != 'main' else np.concatenate([np.full(len(p.F), int((p.P[:, 0].mean() + 6) // CELL) * 10 + int((p.P[:, 2].mean() + 6) // CELL)) for p in ps])
        for c in np.unique(cell):
            f = F[cell == c]; u, inv = np.unique(f, return_inverse=True); f = inv.reshape(-1, 3)[:, ::-1]; r8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8).tobytes()
            head.append(dict(group=g if g != 'main' else 'main_%d' % c, surf=s, v=len(u), i=len(f) * 3, frame=None if M is None else M[:3, :4].T.ravel().tolist()))
            for a in (P[u].astype('<f4').tobytes(), N[u].astype('<f4').tobytes(), UV[u].astype('<f4').tobytes(), r8(C[u]), r8(c0[u]), r8(c1[u]), r8(c2[u]), f.astype('<i4').tobytes()): blob_.write(a)
    blob_.close(); json.dump(head, open(f'{out}/{floor}.json', 'w')); print(floor, 'points', sum(h['v'] for h in head), 'triangles', sum(h['i'] for h in head) // 3, 'pieces', len(head))


def rooms(K, obs, L, out):
    """What shiny things reflect: each floor seen from its middle. Colour: by lamplight, alpha: by day."""
    from PIL import Image
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; c = bpy.data.cameras.new('pano'); c.type = 'PANO'; c.panorama_type = 'EQUIRECTANGULAR'; o = bpy.data.objects.new('pano', c); sc.collection.objects.link(o); sc.camera = o; o.rotation_euler = (np.pi / 2, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = 512, 256; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.render.image_settings.file_format = 'OPEN_EXR'; sc.view_settings.view_transform = 'Standard'
    for f, p in (('ground', (-.6, 1.65, .9)), ('upper', (-.6, 5.6, .6))):
        if f not in K: continue
        o.location = B(A(p)).tolist(); R = []
        for s in (('lamps', 'magic'), ('sky',)):
            for q in SETS:
                for l in L[q]: l.hide_render = q not in s
            sc.render.filepath = f'{out}/pano.exr'; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(f'{out}/pano.exr', check_existing=False); a = np.array(im.pixels[:]).reshape(256, 512, 4)[::-1, :, :3]; bpy.data.images.remove(im); R.append(a)
        rgba = np.dstack([np.sqrt(np.clip(R[0] / 4, 0, 1)), np.sqrt(np.clip(R[1].mean(-1) / 4, 0, 1))]); Image.fromarray((rgba * 255 + .5).astype(np.uint8), 'RGBA').save(f'{out}/room_{f}.png')


if __name__ == '__main__':
    a = sys.argv[1:]
    if a[:1] == ['like']: main(3, a[2] if len(a) > 2 else '/tmp/lily_bake', a[1]); sys.exit()
    main(int(a[0]) if a else 96, a[1] if len(a) > 1 else '/tmp/lily_bake')
