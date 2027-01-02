"""Sculpts an animal as ONE closed skin from its anatomy, for MountRig.

Bones, muscles and tendons are soft volumes (signed distance fields) melted
together, so shoulders flow into legs and the neck into the chest. The surface
is extracted, smoothed, painted with masks and given bone weights. Nothing
here runs in the game: `bake.sh` turns the result into res://models/mounts/*.res.

Space: x to the animal's right, y up, f forward (the game's -Z), metres at
size 1, feet on y = 0. Parts are written for the right side and mirrored.
"""
import json, sys
import numpy as np
from scipy import ndimage as nd

A = lambda v: np.asarray(v, float)


def spline(pts, n):
    """Catmull-Rom through rows of pts."""
    P = A(pts)
    if len(P) == 2:
        t = np.linspace(0, 1, n)[:, None]
        return P[0] * (1 - t) + P[1] * t
    out, k = [], len(P) - 1
    for s in np.linspace(0, k, n):
        i = min(int(s), k - 1); t = s - i
        p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, k)]
        out.append(.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return A(out)


class Loft:
    """Rows: x, y, f, half width, radius above, radius below (normal to the path, in the side plane)."""
    def __init__(s, rows, n=0):
        R = spline(rows, n or (len(rows) - 1) * 6 + 1)
        s.C, s.w, s.u, s.d = R[:, :3], np.maximum(R[:, 3], .002), np.maximum(R[:, 4], .002), np.maximum(R[:, 5], .002)
        T = np.gradient(s.C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        s.T = T
        N = np.stack([0 * T[:, 0], T[:, 2], -T[:, 1]], 1)      # up-ish, in the side plane
        s.N = N / (np.linalg.norm(N, axis=1)[:, None] + 1e-9)
        m = np.max([s.w, s.u, s.d], axis=0)[:, None]
        s.lo, s.hi = (s.C - m).min(0), (s.C + m).max(0)

    def local(s, p):
        best = np.full(len(p), 1e9); idx = np.zeros(len(p), int); tt = np.zeros(len(p))
        for i in range(len(s.C) - 1):
            a, b = s.C[i], s.C[i + 1]; ab = b - a
            t = np.clip((p - a) @ ab / (ab @ ab), 0, 1)
            q = p - a - t[:, None] * ab; d = np.einsum('ij,ij->i', q, q)
            m = d < best; best[m] = d[m]; idx[m] = i; tt[m] = t[m]
        L = lambda v: v[idx] * (1 - tt if v.ndim == 1 else (1 - tt)[:, None]) + v[idx + 1] * (tt if v.ndim == 1 else tt[:, None])
        return idx + tt, p - L(s.C), L(s.N), L(s.T), L(s.w), L(s.u), L(s.d)

    def __call__(s, p):
        _, q, N, T, w, u, d = s.local(p)
        n = np.einsum('ij,ij->i', q, N); al = np.einsum('ij,ij->i', q, T)
        S = np.cross(N, T); x = np.einsum('ij,ij->i', q, S)
        r = np.where(n > 0, u, d); e = np.minimum(w, r)
        k0 = np.sqrt((x / w) ** 2 + (n / r) ** 2 + (al / e) ** 2)
        k1 = np.sqrt((x / w ** 2) ** 2 + (n / r ** 2) ** 2 + (al / e ** 2) ** 2)
        return np.where(k0 < .05, (k0 - 1) * e, k0 * (k0 - 1) / (k1 + 1e-9))


class Ball:
    """An ellipsoid; `pitch` tips it nose-up in the side plane."""
    def __init__(s, c, r, pitch=0.0):
        s.c, s.r = A(c), A(r); m = max(r); s.lo, s.hi = s.c - m, s.c + m
        s.cs, s.sn = np.cos(pitch), np.sin(pitch)

    def __call__(s, p):
        q = p - s.c
        y, f = q[:, 1] * s.cs - q[:, 2] * s.sn, q[:, 1] * s.sn + q[:, 2] * s.cs
        q = np.stack([q[:, 0], y, f], 1)
        k0 = np.linalg.norm(q / s.r, axis=1); k1 = np.linalg.norm(q / s.r ** 2, axis=1)
        return np.where(k0 < .05, (k0 - 1) * s.r.min(), k0 * (k0 - 1) / (k1 + 1e-9))


class Animal:
    def __init__(s, name):
        s.name = name; s.parts = []; s.pivots = {}; s.hair = []; s.horn = []; s.eyes = []; s.meta = {}; s.masks = {}

    def pivot(s, key, parent, at):
        s.pivots[key] = (parent, A(at))

    def add(s, bone, shape, k=.04, mirror=True, cut=False, floor=False):
        """bone may hold '*' for the side letter (l / r). cut carves instead."""
        s.parts.append((bone, shape, k, mirror, cut, floor))

    # -- the field ------------------------------------------------------------
    def field(s, h, lo, hi):
        ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]
        F = np.full([len(a) for a in ax], .3, np.float64)
        for bone, sh, k, mirror, cut, floor in s.parts:
            pad = k + .03
            sl = []
            for i in range(3):
                a = np.searchsorted(ax[i], sh.lo[i] - pad); b = np.searchsorted(ax[i], sh.hi[i] + pad)
                sl.append(slice(a, b))
            sub = np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
            if not len(sub): continue
            d = sh(sub)
            if floor: d = np.maximum(d, -sub[:, 1])
            d = d.reshape(F[tuple(sl)].shape); f = F[tuple(sl)]
            g = np.maximum(k - np.abs((f + d) if cut else (f - d)), 0) / k
            F[tuple(sl)] = np.maximum(f, -d) + g * g * k * .25 if cut else np.minimum(f, d) - g * g * k * .25
        return ax, F

    def build(s, h=.009, lo=(-.02, -.02, -1.0), hi=(.45, 2.3, 1.5)):
        n0 = int(round(-lo[0] / h)); lo = (-n0 * h, lo[1], lo[2])
        ax, F = s.field(h, lo, hi)
        half = F[n0:]                         # x >= 0, then mirrored
        F = np.concatenate([half[:0:-1], half], 0); o = A([-(half.shape[0] - 1) * h, lo[1], lo[2]])
        F = nd.gaussian_filter(F, .7)
        V, I = nets(F); s.o, s.h, s.F = o, h, F
        G = [nd.sobel(F, i) / (8 * 4 * h) for i in range(3)]
        samp = lambda X, v: nd.map_coordinates(X, v.T, order=1, mode='nearest')
        grad = lambda v: np.stack([samp(g, v) for g in G], 1)
        nb = adjacency(I, len(V))
        for it in range(6):
            V = V * .5 + .5 * nb(V)
            g = grad(V); V -= np.clip(samp(F, V) / h / (np.einsum('ij,ij->i', g, g) + 1e-6), -2, 2)[:, None] * g
        g = grad(V); N = g / (np.linalg.norm(g, axis=1)[:, None] + 1e-9)
        P = o + V * h
        cav = np.clip(samp(F, V + N * (.035 / h)) / .035, 0, 1) * .6 + np.clip(samp(F, V + N * (.09 / h)) / .09, 0, 1) * .4
        return P, N, I, cav

    def cut_finer(s, h, lo, hi, tris, top):
        """The same field again in a small box away from the middle, h fine, thinned to tris: feet."""
        import fast_simplification as fs
        ax, F = s.field(h, lo, hi); F = nd.gaussian_filter(F, .6); V, I = nets(F); G = [nd.sobel(F, i) / (8 * 4 * h) for i in range(3)]
        samp = lambda X, v: nd.map_coordinates(X, v.T, order=1, mode='nearest'); grad = lambda v: np.stack([samp(g, v) for g in G], 1)
        def settle(V, n, nb=None):
            for it in range(n):
                if nb: V = V * .5 + .5 * nb(V)
                g = grad(V); V = V - np.clip(samp(F, V) / h / (np.einsum('ij,ij->i', g, g) + 1e-6), -2, 2)[:, None] * g
            return V
        V = settle(V, 4, adjacency(I, len(V))); y = lo[1] + V[:, 1] * h; I = I[(y[I] < top + .012).all(1)]
        V, I = fs.simplify(V.astype('f4'), I.astype('i4'), target_reduction=float(np.clip(1 - tris / max(len(I), 1), 0, .97)), agg=7); I = I.astype(int); u, J = np.unique(I, return_inverse=True); V, I = V[u].astype(float), J.reshape(-1, 3)
        V = settle(V, 2); g = grad(V); N = g / (np.linalg.norm(g, axis=1)[:, None] + 1e-9)
        cav = np.clip(samp(F, V + N * (.014 / h)) / .014, 0, 1) * .6 + np.clip(samp(F, V + N * (.035 / h)) / .035, 0, 1) * .4
        return A(lo) + V * h, N, I, cav

    def cut_face(s, h, lo, hi, tris, keep):
        """The same field again across the middle, h fine, kept where keep(points) holds and thinned to tris: a head."""
        import fast_simplification as fs
        ax, F = s.field(h, (-6 * h, lo[1], lo[2]), hi); half = F[6:]; F = nd.gaussian_filter(np.concatenate([half[:0:-1], half], 0), .7); o = A([-(half.shape[0] - 1) * h, lo[1], lo[2]])
        V, I = nets(F); G = [nd.sobel(F, i) / (8 * 4 * h) for i in range(3)]; samp = lambda X, v: nd.map_coordinates(X, v.T, order=1, mode='nearest'); grad = lambda v: np.stack([samp(g, v) for g in G], 1)
        def settle(V, n, nb=None):
            for it in range(n):
                if nb: V = V * .5 + .5 * nb(V)
                g = grad(V); V = V - np.clip(samp(F, V) / h / (np.einsum('ij,ij->i', g, g) + 1e-6), -2, 2)[:, None] * g
            return V
        V = settle(V, 4, adjacency(I, len(V))); I = I[keep(o + V * h)[I].all(1)]
        V, I = fs.simplify(V.astype('f4'), I.astype('i4'), target_reduction=float(np.clip(1 - tris / max(len(I), 1), 0, .97)), agg=5); I = I.astype(int); u, J = np.unique(I, return_inverse=True); V, I = V[u].astype(float), J.reshape(-1, 3)
        V = settle(V, 2); g = grad(V); N = g / (np.linalg.norm(g, axis=1)[:, None] + 1e-9)
        cav = np.clip(samp(F, V + N * (.018 / h)) / .018, 0, 1) * .55 + np.clip(samp(F, V + N * (.05 / h)) / .05, 0, 1) * .45
        return o + V * h, N, I, cav

    # -- weights --------------------------------------------------------------
    def weights(s, P, soft=.03):
        names = []; D = []
        Q = P * [-1, 1, 1]
        acc = {}
        for bone, sh, k, mirror, cut, floor in s.parts:
            if cut: continue
            for side, pts in (('r', P), ('l', Q)) if '*' in bone else ((None, np.abs(P) * [1, 0, 0] + P * [0, 1, 1]),):
                b = bone.replace('*', side) if side else bone
                far = np.any((pts < sh.lo - .3) | (pts > sh.hi + .3), axis=1)
                d = np.full(len(P), 9.); d[~far] = sh(pts[~far])
                acc[b] = np.minimum(acc.get(b, 9.), d)
        names = list(acc); D = np.stack([acc[n] for n in names], 1)
        W = np.exp(-(D - D.min(1)[:, None]) / soft)
        top = np.argsort(-W, 1)[:, :4]
        w = np.take_along_axis(W, top, 1); w[w < .02] = 0; w /= w.sum(1)[:, None]
        keys = list(s.pivots); return np.array([keys.index(n) for n in names])[top], w


def nets(F):
    """Naive surface nets on a whole grid."""
    S = F < 0
    c = [S[a:S.shape[0] - 1 + a, b:S.shape[1] - 1 + b, d:S.shape[2] - 1 + d] for a in (0, 1) for b in (0, 1) for d in (0, 1)]
    n = sum(x.astype(np.int8) for x in c); cell = np.argwhere((n > 0) & (n < 8))
    ids = -np.ones(c[0].shape, int); ids[tuple(cell.T)] = np.arange(len(cell))
    acc = np.zeros((len(cell), 3)); cnt = np.zeros(len(cell))
    corner = A([[a, b, d] for a in (0, 1) for b in (0, 1) for d in (0, 1)]).astype(int)
    val = np.stack([F[tuple((cell + k).T)] for k in corner], 1)
    for i in range(8):
        for j in range(i + 1, 8):
            if np.abs(corner[i] - corner[j]).sum() != 1: continue
            a, b = val[:, i], val[:, j]; m = (a < 0) != (b < 0)
            t = a[m] / (a[m] - b[m]); acc[m] += corner[i] + t[:, None] * (corner[j] - corner[i]); cnt[m] += 1
    V = cell + acc / cnt[:, None]; tri = []
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        s0 = [slice(1, -1)] * 3; s0[ax] = slice(0, -1); s1 = list(s0); s1[ax] = slice(1, None)
        a, b = S[tuple(s0)], S[tuple(s1)]; e = np.argwhere(a != b); e += [0 if i == ax else 1 for i in range(3)]
        inside = S[tuple(e.T)]
        du, dv = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[v]
        q = [ids[tuple((e - x).T)] for x in (0 * du, du, du + dv, dv)]
        q = np.stack(q, 1); q[~inside] = q[~inside][:, ::-1]
        tri += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    return V, np.concatenate(tri)


def adjacency(I, n):
    from scipy.sparse import coo_matrix
    e = np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]])
    M = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr(); M.data[:] = 1
    d = np.asarray(M.sum(1)).ravel(); return lambda v: (M @ v) / d[:, None]


def tube(rows, sides=6, n=12, up=(0, 1, 0), flat=1.0):
    """A tapering lock or horn. Rows: x, y, f, radius. Returns P, N, I, along."""
    R = spline(rows, n); C, r = R[:, :3], np.maximum(R[:, 3], .0008)
    T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
    U = A(up) - T[0] * (A(up) @ T[0])
    if np.linalg.norm(U) < .05: U = np.cross(T[0], [1, 0, 0])
    U /= np.linalg.norm(U); P, N, L = [], [], []
    for i in range(n):
        U = U - T[i] * (U @ T[i]); U /= np.linalg.norm(U) + 1e-9; S = np.cross(T[i], U)
        for j in range(sides):
            a = 2 * np.pi * j / sides; d = S * np.cos(a) + U * np.sin(a) * flat
            P.append(C[i] + d * r[i]); m = S * np.cos(a) * flat + U * np.sin(a); N.append(m / np.linalg.norm(m)); L.append(i / (n - 1))
    I = []
    for i in range(n - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            I += [[a, b, a + sides], [b, b + sides, a + sides]]
    for j in range(1, sides - 1): I.append([0, j + 1, j]); k = (n - 1) * sides; I.append([k, k + j, k + j + 1])
    return A(P), A(N), np.array(I), A(L)


def save(path, animal, surfaces):
    """surfaces: name -> dict(P, N, I, C(4), UV, UV2, B(4 bone ids), W(4))."""
    head = {"name": animal.name, "meta": animal.meta, "surfaces": [],
            "pivots": [[k, p, [v[0], v[1], -v[2]]] for k, (p, v) in animal.pivots.items()]}
    blob = b''
    for n, s in surfaces.items():
        flip = A([1, 1, -1])
        I = s['I']; P = s['P'] * flip; N = s['N'] * flip
        a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]     # Godot: clockwise is the front
        g = np.einsum('ij,ij->i', np.cross(b - a, c - a), N[I[:, 0]] + N[I[:, 1]] + N[I[:, 2]])
        I = np.where((g > 0)[:, None], I[:, ::-1], I)
        arr = [P, N, s['C'], s['UV'], s['UV2'], s['W']]
        head["surfaces"].append([n, len(P), len(I)])
        for x in arr: blob += np.asarray(x, '<f4').tobytes()
        blob += np.asarray(s['B'], '<i4').tobytes() + np.asarray(I, '<i4').tobytes()
    j = json.dumps(head).encode(); open(path, 'wb').write(len(j).to_bytes(4, 'little') + j + blob)
    print(animal.name, {n: (len(s['P']), len(s['I'])) for n, s in surfaces.items()})


def strands(animal, items):
    """Locks and horns into one surface. items: (rows, bones{name:w} or fn(along)->{}, shade, kwargs)."""
    keys = list(animal.pivots); P, N, I, C, UV, UV2, B, W = [], [], [], [], [], [], [], []; off = 0
    for rows, bones, shade, kw in items:
        p, n, i, l = tube(rows, **kw); P.append(p); N.append(n); I.append(i + off); off += len(p)
        C.append(np.stack([np.full(len(p), shade), l, 0 * l, 0 * l + 1], 1)); UV.append(np.stack([l * 0, l], 1)); UV2.append(np.stack([l, l * 0], 1))
        b = np.zeros((len(p), 4), int); w = np.zeros((len(p), 4))
        for v in range(len(p)):
            m = bones(l[v]) if callable(bones) else bones
            t = sum(m.values())
            for q, (kk, ww) in enumerate(list(m.items())[:4]): b[v, q] = keys.index(kk); w[v, q] = ww / t
        B.append(b); W.append(w)
    cat = np.concatenate
    return dict(P=cat(P), N=cat(N), I=cat(I), C=cat(C), UV=cat(UV), UV2=cat(UV2), B=cat(B), W=cat(W))
