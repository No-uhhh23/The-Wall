"""Builds a town, bakes its light with Cycles and writes it out for pack.gd.

    python3 tools/towns/build.py <town> [samples] [out dir]
    godot --headless --path . --script res://tools/towns/pack.gd -- <out dir> <town>

Per point: the small lamps in colour, how much of the sky it sees, and the
light of the one great source that a town's story can change (the Long
Candle, the drowned bell, the lighthouse). The sun and moon are live.
"""
import importlib, json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); os.environ.setdefault('LILY_TMP', '/tmp/town_tex'); sys.path.append(HERE + '/../lily_house')
import numpy as np
import tkit, blend, bake, bpy
from tkit import A, unit
from textures import LAYERS
SETS = ('lamps', 'sky', 'great'); LMAX = 6.; GRID = 18.; bake.SETS = SETS


def cells(town, k):
    """Sorts every piece: 'far' (walls and roofs, seen from anywhere), 'near' (small things outside), 'in' (rooms)."""
    for (g, s), ps in k.groups.items():
        for p in ps:
            c = p.P.mean(0); size = np.linalg.norm(np.ptp(p.P, axis=0)); ins = town.indoors(k, p.house, p.P[::max(1, len(p.P) // 24)]).mean() > .8
            tri = np.linalg.norm(np.cross(p.P[p.F[:, 1]] - p.P[p.F[:, 0]], p.P[p.F[:, 2]] - p.P[p.F[:, 0]]), axis=1).mean() if len(p.F) else 0
            where = p.house if p.house in town.SOLO else '%d_%d' % ((c[0] + 200) // GRID, (c[2] + 200) // GRID)
            p.cell = f'{where}|in' if ins else f'{where}|{"floor" if getattr(p, "floor", 0) else "near" if size < .75 or (size < 4 and tri < .004) else "far"}'


    room = {}                                                              # no mesh over 65 000 points: its indices then take half the space
    for (g, s), ps in k.groups.items():
        for p in ps:
            q = (g, s, p.cell); room[q] = room.get(q, 0) + len(p.P); n = room[q] // 52000
            if n and '|' in p.cell: p.cell = p.cell.replace('|', '+%d|' % n)


def main(name, spp=24, out=None):
    out = out or f'/tmp/bake_{name}'; os.makedirs(out, exist_ok=True); t0 = time.time(); town = importlib.import_module(name); k = tkit.TownKit(7); town.make(k); cells(town, k); print('points', sum(len(p.P) for ps in k.groups.values() for p in ps), 'triangles', sum(len(p.F) for ps in k.groups.values() for p in ps), flush=True)
    sc = blend.reset(); blend.sky((1, 1, 1), 1.); obs = blend.build(k); bake.matte(); L = {q: [] for q in SETS}
    for l in k.lamps: o = blend.lamp(l); L['great' if l['kind'] == 'great' else 'lamps'].append(o); o.data.color = (1, 1, 1) if l['kind'] == 'great' else l['c']
    me = bpy.data.meshes.new('g'); q = 150.; y = getattr(town, 'BED', -.06); me.from_pydata([(-q, -q, y), (q, -q, y), (q, q, y), (-q, q, y)], [], [(0, 1, 2, 3)]); o = bpy.data.objects.new('g', me); bpy.context.scene.collection.objects.link(o); mt = bpy.data.materials.new('g'); mt.use_nodes = True; mt.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*town.GROUND[:3], 1); me.materials.append(mt)
    for (g, s), o in obs.items():
        if g.startswith('Door_'): o.visible_shadow = False; o.visible_diffuse = False
    sc.cycles.max_bounces = 4; sc.cycles.diffuse_bounces = 3; sc.cycles.transparent_max_bounces = 4; sc.cycles.sample_clamp_indirect = 3; sc.cycles.use_adaptive_sampling = False; b = sc.render.bake; b.target = 'VERTEX_COLORS'; b.use_pass_direct = b.use_pass_indirect = True; b.use_pass_color = False

    def go(f, n, kind='DIFFUSE'):
        t = time.time(); sc.cycles.samples = n; bpy.ops.object.select_all(action='DESELECT'); o = f[0]; o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.bake(type=kind); v = bake.felt(f); print(kind, '%.0f s' % (time.time() - t), 'mean', v.mean(0).round(4), flush=True); return v
    f = bake.feelers('both', k, True); go(f, 1); bake.face_the_room(k, f); bpy.data.objects.remove(f[0]); f = bake.feelers('feel', k); res = {}
    sc.world.light_settings.distance = .12; free = go(f, 6, 'AO')[:, 0]
    for s in SETS:
        for q in ('lamps', 'great'):
            for o in L[q]: o.hide_render = q != s
        blend.sky((1, 1, 1), 1. if s == 'sky' else 0.); res[s] = go(f, spp if s != 'sky' else spp // 2) if s == 'sky' or L[s] else np.zeros((f[2], 3))
    res['sky'] = res['sky'].mean(1, keepdims=True).repeat(3, 1); bake.unbury(name, k, res, free); write(name, town, k, res, out)
    json.dump(dict(flames=[[*np.round(f['p'], 3).tolist(), round(f['h'], 3), f['kind']] for f in k.flames], lamps=[[*np.round(l['p'], 2).tolist(), *l['c'], l['e'], l['kind']] for l in k.lamps], spots=k.spots, doors=k.doors, signs=k.stands, boxes=[[*np.round(b['c'], 3).tolist(), *np.round(b['h'], 3).tolist(), round(b['yaw'], 4)] for b in k.boxes]), open(f'{out}/town.json', 'w'))
    with open(f'{out}/solid.bin', 'wb') as fh:
        head = []
        for kind in sorted({s[2] for s in k.soup}):
            T = np.vstack([P[F].reshape(-1, 9) for P, F, q in k.soup if q == kind]); c = np.floor((T.reshape(-1, 3, 3).mean(1)[:, [0, 2]] + 200) / GRID).astype(int); key = c[:, 0] * 1000 + c[:, 1]
            for u in np.unique(key): t = T[key == u]; head.append([kind, len(t)]); fh.write(t.astype('<f4').tobytes())
        json.dump(head, open(f'{out}/solid.json', 'w'))
    json.dump(k.marks, open(f'{HERE}/marks_{name}.json', 'w')) if k.marks else None; print('all %.0f s' % (time.time() - t0))


def way(P, N, k):
    """The way most lamplight comes from."""
    D = np.zeros_like(P); X = P.astype(np.float32); n = N.astype(np.float32)
    for l in k.lamps:
        v = np.asarray(l['p'], np.float32) - X; d2 = (v * v).sum(1); m = d2 < 144.
        if m.any(): w = v[m] / np.sqrt(d2[m] + .02)[:, None]; D[m] += w * (l['e'] / (d2[m] + .05) * np.clip((w * n[m]).sum(1) + .15, 0, 1))[:, None]
    return unit(D + N * 1e-3)


def write(name, town, k, res, out):
    head = []; blob = open(f'{out}/town.bin', 'wb'); done = 0; en = lambda v: np.sqrt(np.clip(v / LMAX, 0, 1)); r8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8).tobytes()
    for (g, s), ps in k.groups.items():
        n = np.cumsum([0] + [len(p.P) for p in ps]); P, N = (np.vstack([getattr(p, q) for p in ps]) for q in 'PN'); F = np.vstack([p.F + o for p, o in zip(ps, n)]); V = {q: res[q][done:done + len(P)] for q in SETS}; done += len(P)
        W = bake.calm(P, F, np.hstack([V['lamps'], V['sky'][:, :1], V['great'][:, :1]]), 2); lay = np.concatenate([np.full(len(p.P), p.mat) for p in ps]); cc = lambda q: np.concatenate([getattr(p, q) for p in ps])
        C = np.c_[np.vstack([p.tint for p in ps]), lay / 255.]; c0 = np.c_[en(W[:, :3]), np.sqrt(np.clip(W[:, 3], 0, 1))]; c1 = np.c_[en(W[:, 4:5]), W[:, 4:5] * 0, bake.octa(way(P, N, k))]; c2 = np.c_[cc('emit'), cc('sway'), np.clip(cc('gloss') / 2, 0, 1), np.ones(len(P))]; UV = np.vstack([p.UV for p in ps]); M = k.origin.get(g)
        if M is not None: I = np.linalg.inv(M); P = P @ I[:3, :3].T + I[:3, 3]; N = unit(N @ np.linalg.inv(I[:3, :3]))
        cell = np.concatenate([np.full(len(p.F), p.cell if g == 'main' else g) for p in ps])
        for c in np.unique(cell):
            f = F[cell == c]; u, inv = np.unique(f, return_inverse=True); f = inv.reshape(-1, 3)[:, ::-1]; head.append(dict(group=str(c), own=M is not None, surf=s, v=len(u), i=len(f) * 3, frame=None if M is None else M[:3, :4].T.ravel().tolist()))
            for a in (P[u].astype('<f4').tobytes(), N[u].astype('<f4').tobytes(), UV[u].astype('<f4').tobytes(), r8(C[u]), r8(c0[u]), r8(c1[u]), r8(c2[u]), f.astype('<i4').tobytes()): blob.write(a)
    blob.close(); json.dump(head, open(f'{out}/town_mesh.json', 'w')); tier = {}
    for h in head: q = h['group'].split('|')[-1] if '|' in h['group'] else 'own'; tier[q] = [tier.get(q, [0, 0])[0] + 1, tier.get(q, [0, 0])[1] + h['i'] // 3]
    print('pieces and triangles by tier', tier)


if __name__ == '__main__': a = sys.argv[1:]; main(a[0], int(a[1]) if len(a) > 1 else 24, a[2] if len(a) > 2 else None)
