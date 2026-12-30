"""python3 thin.py <bake dir> <out dir> x0 x1 z0 z1 y0 y1: leaves out every triangle nobody can ever see, between bake.py and pack.gd.

A triangle stays if any of some hundreds of places in the room's air (the box given, and before its front door)
sees it from its front, or if it touches one that is seen. Moving parts stay whole and hide nothing.
Needs embreex (pip). A few minutes."""
import json, multiprocessing as mp, os, shutil, sys, time
import numpy as np
from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene

def _look(es): return look(es)


src, out = sys.argv[1:3]; x0, x1, z0, z1, y0, y1 = map(float, sys.argv[3:9]); t0 = time.time(); os.makedirs(out, exist_ok=True)
for name in json.load(open(f'{src}/house.json')):
    head = json.load(open(f'{src}/{name}.json')); f = open(f'{src}/{name}.bin', 'rb'); parts = []
    for h in head: n = int(h['v']); cols = [np.frombuffer(f.read(n * s), np.uint8).reshape(n, s) for s in (12, 12, 8, 4, 4, 4, 4)]; parts.append((cols, np.frombuffer(f.read(int(h['i']) * 4), np.int32).reshape(-1, 3)))
    pick = [j for j, h in enumerate(head) if h['frame'] is None and h['surf'] == 'solid']
    V = [np.frombuffer(parts[j][0][0].tobytes(), np.float32).reshape(-1, 3) for j in pick]; T = np.concatenate([V[a][parts[j][1]] for a, j in enumerate(pick)]); scene = EmbreeScene(); TriangleMesh(scene, T.astype(np.float32))
    a, b, c = T[:, 0], T[:, 1], T[:, 2]; N = -np.cross(b - a, c - a); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12      # (Godot winds the other way)
    given = np.concatenate([np.frombuffer(parts[j][0][1].tobytes(), np.float32).reshape(-1, 3)[parts[j][1][:, 0]] for j in pick])
    if np.einsum('ij,ij->i', N, given).sum() < 0: N = -N
    r = np.random.default_rng(3); n = 300; eyes = np.c_[r.uniform(x0, x1, n), r.uniform(y0, y1, n), r.uniform(z0, z1, n)]; a_ = r.uniform(0, 2 * np.pi, 84); w = r.uniform(1.8, 5, 84)      # and all round it, through the windows
    eyes = np.vstack([eyes, np.c_[x1 * np.sign(np.cos(a_)) * np.abs(np.cos(a_)) ** .4 + np.cos(a_) * w, r.uniform(.8, y1, 84), z1 * np.sign(np.sin(a_)) * np.abs(np.sin(a_)) ** .4 + np.sin(a_) * w]]); C = (a + b + c) / 3
    def look(es):
        seen = np.zeros(len(T), bool)
        for q, e in enumerate(es):
            P = [C, C * .3 + a * .7, C * .3 + b * .7, C * .3 + c * .7][q % 4]; i = np.flatnonzero(~seen); d = e - P[i]; i = i[np.einsum('ij,ij->i', d, N[i]) > 0]
            if len(i): o = (P[i] + N[i] * .0015).astype(np.float32); seen[i[np.asarray(scene.run(o, (e - o).astype(np.float32), query='DISTANCE')) >= 1.]] = True
        return np.packbits(seen)
    ways = os.cpu_count(); globals()['look'] = look
    with mp.get_context('fork').Pool(ways) as pool: seen = np.unpackbits(np.bitwise_or.reduce(pool.map(_look, [eyes[k::ways] for k in range(ways)])))[:len(T)].astype(bool)
    at = 0; before = sum(len(p[1]) for p in parts)
    for k, j in enumerate(pick):
        cols, F = parts[j]; s = seen[at:at + len(F)]; at += len(F); _, w = np.unique(np.round(V[k] * 4000).astype(np.int64), axis=0, return_inverse=True); w = w.reshape(-1)
        lit = np.zeros(w.max() + 1, bool); lit[w[F[s]].reshape(-1)] = True; F = F[lit[w[F]].any(1)]; u, inv = np.unique(F, return_inverse=True); parts[j] = ([x[u] for x in cols], inv.reshape(-1, 3).astype(np.int32)); head[j]['v'] = len(u); head[j]['i'] = F.size
    with open(f'{out}/{name}.bin', 'wb') as g: [[g.write(x.tobytes()) for x in cols] + [g.write(F.tobytes())] for cols, F in parts]
    json.dump(head, open(f'{out}/{name}.json', 'w')); shutil.copy(f'{src}/room_{name}.png', out)
    print(name, before, '->', sum(len(p[1]) for p in parts), 'triangles', round(time.time() - t0), 's')
shutil.copy(f'{src}/house.json', out)
