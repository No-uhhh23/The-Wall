"""Carved marble for Lily's fountain court: pieces, one shared texture sheet, and the baking.

A piece is either
  Grid   a surface P(u, s), u along it and s round it. The game's mesh is a coarse
         sampling of it, the sheet holds the real normals at every texel, so the
         carving (veins, flutes, relief) costs no triangles.
  Solid  a sculpted lump (signed distance field, tools/sculpt), thinned out for the
         game, its normals read off the fine version by rays.
Normals in the sheet are in the MODEL's space (no tangents, no seams).

Sheet 1 (rgb): normal. Sheet 2: r = open to the sky (occlusion and dirt in the
cuts), g = gilded, b = thin (light comes through).
Space: metres, y up, right-handed as in Godot. Nothing here runs in the game.
"""
import json
import numpy as np
from scipy import ndimage as nd

A = lambda v: np.asarray(v, float)
TAU = 2 * np.pi


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)


_rng = np.random.default_rng(3)
_tab = _rng.random((64, 64, 64)).astype(np.float32)


def noise(p, f=1.0, octaves=2):
    """Soft value noise at points p (..., 3), about -1..1."""
    out = 0; amp = 1; tot = 0
    for o in range(octaves):
        q = np.asarray(p, float) * f * 2 ** o + 13.7 * o
        i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t); i &= 63; j = (i + 1) & 63
        g = lambda a, b, c: _tab[a, b, c]
        x0, y0, z0 = i[..., 0], i[..., 1], i[..., 2]; x1, y1, z1 = j[..., 0], j[..., 1], j[..., 2]
        a, b, c = t[..., 0], t[..., 1], t[..., 2]
        v = ((g(x0, y0, z0) * (1 - a) + g(x1, y0, z0) * a) * (1 - b) + (g(x0, y1, z0) * (1 - a) + g(x1, y1, z0) * a) * b) * (1 - c) \
            + ((g(x0, y0, z1) * (1 - a) + g(x1, y0, z1) * a) * (1 - b) + (g(x0, y1, z1) * (1 - a) + g(x1, y1, z1) * a) * b) * c
        out = out + amp * (v * 2 - 1); tot += amp; amp *= .5
    return out / tot


class Grid:
    """fn(u, s) -> P (..., 3) for arrays of one shape. low: the game's rows (u) and columns (s).
    mask(u, s, P) -> (gild, thin, wet), each 0..1. flip: the normal points the other way
    (an open piece only: one that closes round itself finds its outside alone)."""
    def __init__(s, name, fn, low, mask=None, density=1.0, periodic=True, flip=False, dirt=1.0):
        s.name, s.fn, s.mask, s.density, s.periodic, s.flip, s.dirt = name, fn, mask, density, periodic, flip, dirt
        lin = lambda x: np.linspace(0, 1, x + 1) if np.isscalar(x) else A(x)
        s.u, s.s = lin(low[0]), lin(low[1])
        U, S = np.meshgrid(np.linspace(0, 1, 60), np.linspace(0, 1, 60), indexing='ij')
        P = fn(U, S)
        if periodic:        # which way is out: away from the middle of each round
            n = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); s.flip = np.einsum('ijk,ijk->', n, P - P.mean(1, keepdims=True)) < 0
        s.along = np.linalg.norm(np.diff(P, axis=0), axis=-1).sum(0).max()
        s.round = np.linalg.norm(np.diff(P, axis=1), axis=-1).sum(1).max()

    def normals(s, P, du, ds):
        a = np.gradient(P, axis=0); b = np.gradient(P, axis=1)
        n = np.cross(a, b); l = np.linalg.norm(n, axis=-1, keepdims=True)
        n = n / (l + 1e-15)
        bad = l[..., 0] < 1e-13
        if bad.any():
            k = nd.distance_transform_edt(bad, return_distances=False, return_indices=True); n = n[tuple(k)]
        return -n if s.flip else n

    def size(s, ppm):
        return max(int(s.round * ppm * s.density), 12), max(int(s.along * ppm * s.density), 12)      # px across (s), down (u)

    def bake(s, w, h, gut):
        """Everything the sheet needs, on the texel grid with `gut` pixels of overlap."""
        u = (np.arange(-gut, h + gut) + .5) / h; v = (np.arange(-gut, w + gut) + .5) / w
        v = v % 1.0 if s.periodic else np.clip(v, 0, 1)
        U, S = np.meshgrid(np.clip(u, 0, 1), v, indexing='ij')
        P = s.fn(U, S)
        # (the seam: a periodic row is unwrapped before it is differentiated, P closes by itself)
        N = s.normals(P, 1 / h, 1 / w)
        g, t, _ = s.mask(U, S, P) if s.mask else (0 * U, 0 * U, 0 * U)
        # how deep it lies in the cuts: the surface against its own blurred self
        px = max(s.along / h, s.round / w)
        cut = 0
        for r in (.004, .012):
            k = max(r / px, .8)
            cut = cut + np.einsum('...i,...i->...', nd.gaussian_filter(P, (k, k, 0), mode='nearest') - P, N) / r
        return P, N, g, t, np.clip(cut * s.dirt, -.6, 1.6)

    def mesh(s, fine=False):
        u, v = (np.linspace(0, 1, 3 * len(s.u)), np.linspace(0, 1, 2 * len(s.s))) if fine else (s.u, s.s)
        U, S = np.meshgrid(u, v, indexing='ij')
        P = s.fn(U, S)
        # smooth normals from a fine sampling, for the far meshes
        e = 1e-3
        a = s.fn(np.clip(U + e, 0, 1), S) - s.fn(np.clip(U - e, 0, 1), S)
        b = s.fn(U, (S + e) % 1 if s.periodic else np.clip(S + e, 0, 1)) - s.fn(U, (S - e) % 1 if s.periodic else np.clip(S - e, 0, 1))
        n = np.cross(a, b); l = np.linalg.norm(n, axis=-1)
        bad = l < 1e-12; n = n / (l[..., None] + 1e-15)
        if bad.any() and not bad.all():
            k = nd.distance_transform_edt(bad, return_distances=False, return_indices=True); n = n[tuple(k)]
        n = -n if s.flip else n
        nu, ns = U.shape; i = np.arange((nu - 1) * ns).reshape(nu - 1, ns)[:, :-1].ravel()
        F = np.concatenate([np.stack([i, i + 1, i + ns], 1), np.stack([i + 1, i + ns + 1, i + ns], 1)])
        wet = s.mask(U, S, P)[2] if s.mask else 0 * U
        V = P.reshape(-1, 3); c = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        F = F[np.linalg.norm(c, axis=1) > 1e-9]
        return V, n.reshape(-1, 3), np.stack([S, U], -1).reshape(-1, 2), F, np.broadcast_to(wet, U.shape).reshape(-1)


class Solid:
    """fine: (V, N, F) of the sculpted lump. tris: what is left of it in the game."""
    def __init__(s, name, V, F, tris, mask=None, density=1.0, relief=None, dirt=1.0):
        import fast_simplification, trimesh, xatlas
        s.name, s.mask, s.density, s.relief, s.dirt = name, mask, density, relief, dirt
        s.fine = trimesh.Trimesh(V, F, process=False)
        v, f = fast_simplification.simplify(V.astype('f4'), F.astype('i4'), target_count=tris, agg=4)
        lo = trimesh.Trimesh(v, f, process=True)
        at = xatlas.Atlas(); at.add_mesh(lo.vertices.astype('f4'), lo.faces.astype('u4'), lo.vertex_normals.astype('f4'))
        co = xatlas.ChartOptions(); co.max_iterations = 2; po = xatlas.PackOptions(); po.padding = 4; po.resolution = 0
        area = lo.area
        po.texels_per_unit = 1.0; po.resolution = int(np.sqrt(area / .62) * 420 * density)
        po.texels_per_unit = 0
        at.generate(co, po)
        m, f2, uv = at[0]
        s.V, s.F, s.UV = lo.vertices[m], f2.astype(int), uv
        s.N = np.asarray(lo.vertex_normals)[m]
        s.area = area; s.aspect = at.width / at.height

    def size(s, ppm):
        a = s.area * (ppm * s.density) ** 2 / .62
        return int(np.sqrt(a * s.aspect)), int(np.sqrt(a / s.aspect))

    def bake(s, w, h, gut):
        W, H = w + 2 * gut, h + 2 * gut
        P = np.zeros((H, W, 3)); N = np.zeros((H, W, 3)); hit = np.zeros((H, W), bool)
        T = s.UV * [w, h] + gut
        for f in s.F:        # raster in the sheet
            a, b, c = T[f]
            x0, y0 = np.floor(np.minimum(np.minimum(a, b), c) - .5).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c) + .5).astype(int)
            x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, W), min(y1, H)
            X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
            d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(d) < 1e-9: continue
            k0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / d; k1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / d; k2 = 1 - k0 - k1
            m = (k0 > -.02) & (k1 > -.02) & (k2 > -.02)
            K = np.stack([k0[m], k1[m], k2[m]], 1); yy, xx = np.nonzero(m); yy += y0; xx += x0
            P[yy, xx] = K @ s.V[f]; N[yy, xx] = K @ s.N[f]; hit[yy, xx] = True
        N = unit(N); p, n = P[hit], N[hit]
        D = .02; ray = s.fine.ray
        loc, ri, ti = ray.intersects_location(p + n * D, -n, multiple_hits=False)
        good = np.linalg.norm(loc - p[ri], axis=1) < D * 1.6
        loc, ri, ti = loc[good], ri[good], ti[good]
        import trimesh
        bc = trimesh.triangles.points_to_barycentric(s.fine.triangles[ti], loc)
        fn = unit((s.fine.vertex_normals[s.fine.faces[ti]] * bc[..., None]).sum(1))
        n2 = n.copy(); n2[ri] = np.where((np.einsum('ij,ij->i', fn, n[ri]) > 0)[:, None], fn, n[ri]); p2 = p.copy(); p2[ri] = loc
        cut = np.zeros(len(p))
        cv = getattr(s, 'cav', None)
        if cv is not None: cut[ri] = (cv[s.fine.faces[ti]] * bc).sum(1)
        P[hit] = p2; N[hit] = n2
        C = np.zeros((H, W)); C[hit] = cut
        k = nd.distance_transform_edt(~hit, return_distances=False, return_indices=True)
        P, N, C = P[tuple(k)], N[tuple(k)], C[tuple(k)]
        g, t, _ = s.mask(P, N) if s.mask else (0 * C, 0 * C, 0 * C)
        return P, N, g, t, np.clip(C * s.dirt, -.6, 1.6)

    def mesh(s, fine=False):
        wet = s.mask(s.V, s.N)[2] if s.mask else np.zeros(len(s.V))
        return s.V, s.N, s.UV, s.F, np.broadcast_to(wet, len(s.V))


def pack(sizes, width, gut):
    """Shelves: [(w, h)] -> [(x, y)], total height."""
    order = sorted(range(len(sizes)), key=lambda i: -sizes[i][1]); at = [None] * len(sizes); shelves = []; top = 0
    for i in order:
        w, h = sizes[i][0] + 2 * gut, sizes[i][1] + 2 * gut
        best = None
        for sh in shelves:
            if sh[2] + w <= width and h <= sh[1] and (best is None or sh[1] < best[1]): best = sh
        if best is None:
            best = [top, h, 0]; shelves.append(best); top += h
        at[i] = (best[2], best[0]); best[2] += w
    return at, top


def shade(P, N, R, rays=48, seed=1):
    """How much sky each point sees, by rays against the scene R (a ray_pyembree intersector)."""
    r = np.random.default_rng(seed); open_ = np.zeros(len(P))
    t = unit(np.cross(N, np.where(np.abs(N[:, :1]) > .8, [[0, 1., 0]], [[1., 0, 0]]))); b = np.cross(N, t)
    for k in range(rays):
        a = r.random(len(P)) * TAU; q = np.sqrt((k + r.random(len(P))) / rays)
        d = t * (q * np.cos(a))[:, None] + b * (q * np.sin(a))[:, None] + N * np.sqrt(1 - q * q)[:, None]
        tri = R.intersects_first(P + N * .004, d)
        open_ += tri < 0
    return open_ / rays


def bake(groups, width, height, path, ppm=430, gut=3, occluders=None, rays=48, ao_step=2):
    """groups: name -> pieces. Each group becomes one mesh; all share the sheet. occluders: name -> extra (V, F)."""
    import trimesh
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    from PIL import Image
    pieces = [(g, p) for g, ps in groups.items() for p in ps]
    while True:
        sizes = [p.size(ppm) for _, p in pieces]
        at, top = pack(sizes, width, gut)
        if top <= height and all(s[0] + 2 * gut <= width for s in sizes): break
        ppm *= .985
    print(f'{len(pieces)} pieces, {ppm:.0f} texels a metre, {top}/{height} rows')
    nm = np.zeros((height, width, 3), 'f4'); nm[..., 1] = 1; mk = np.zeros((height, width, 3), 'f4'); mk[..., 0] = 1
    out = {}; meshes = {g: [] for g in groups}; solid = {g: [] for g in groups}
    for (g, p), (w, h), (x, y) in zip(pieces, sizes, at):
        V, N, UV, F, wet = p.mesh()
        uv = (UV * [w, h] + gut + [x, y]) / [width, height]
        meshes[g].append((V, N, uv, F, wet)); f = p.mesh(True); solid[g].append((f[0], f[3]))
    for g, ms in meshes.items():
        off = 0; Fs = []
        for m in ms: Fs.append(m[3] + off); off += len(m[0])
        out[g] = [np.concatenate([m[i] for m in ms]) for i in range(3)] + [np.concatenate(Fs), np.concatenate([m[4] for m in ms])]
    scenes = {}
    for g in out:
        parts = [trimesh.Trimesh(v, f, process=False) for v, f in solid[g] + list((occluders or {}).get(g, []))]
        scenes[g] = RayMeshIntersector(trimesh.util.concatenate(parts))
    for (g, p), (w, h), (x, y) in zip(pieces, sizes, at):
        P, N, gild, thin, cut = p.bake(w, h, gut)
        k = ao_step; p0, n0 = P[::k, ::k], N[::k, ::k]
        ao = shade(p0.reshape(-1, 3), n0.reshape(-1, 3), scenes[g], rays).reshape(p0.shape[:2])
        ao = nd.gaussian_filter(ao, .8)
        yy, xx = np.meshgrid(np.arange(P.shape[0]) / k, np.arange(P.shape[1]) / k, indexing='ij')
        ao = nd.map_coordinates(ao, [yy, xx], order=1, mode='nearest')
        r = slice(y, y + h + 2 * gut), slice(x, x + w + 2 * gut)
        nm[r] = N
        mk[r] = np.stack([np.clip(ao * (1 - .55 * np.clip(cut, 0, 1)) + .10 * np.clip(-cut, 0, 1), 0, 1), np.broadcast_to(gild, ao.shape), np.broadcast_to(thin, ao.shape)], -1)
    im = lambda a: Image.fromarray(np.clip(a * 255 + .5, 0, 255).astype('u1'))
    im(nm * .5 + .5).save(path + '_normal.webp', quality=93, method=4); im(mk).save(path + '_mask.webp', quality=90, method=4)
    return out


def write(path, meshes):
    """name -> [P, N, UV, F, wet], as bake.gd reads it (Godot: clockwise is the front)."""
    head = []; blob = b''
    for n, (P, N, UV, F, wet) in meshes.items():
        c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); g = np.einsum('ij,ij->i', c, N[F].sum(1))
        F = np.where((g > 0)[:, None], F[:, ::-1], F)
        head.append([n, len(P), len(F)])
        for x in (P, N, UV, wet): blob += np.asarray(x, '<f4').tobytes()
        blob += np.asarray(F, '<i4').tobytes()
        print(f'  {n}: {len(P)} points, {len(F)} triangles')
    j = json.dumps(head).encode(); open(path, 'wb').write(len(j).to_bytes(4, 'little') + j + blob)
