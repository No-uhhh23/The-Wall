"""Everything Lily's house is modelled with: hewn boards, turned pots, bark,
cloth, leaves, books, bottles, stones. Plain numpy; no two pieces come out alike.

House space: metres, x right, y up, z out of the front door, the shop's floor at
y 0.06. UVs are given in metres and scaled per surface (textures.SCALE); a
surface with scale 0 takes 0..1 UVs. Tints are multiplied by two, so .5 is
"as painted".
"""
import contextlib
import numpy as np
from numba import njit
from textures import SCALE, INDEX

A = lambda *v: np.asarray(v[0] if len(v) == 1 else v, float)
unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)
lerp = lambda a, b, t: a + (b - a) * t
NEUTRAL = (.5, .5, .5)


def hexc(h, k=1.):
    """A tint from the colour wanted on a white surface."""
    c = A([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.clip(c * .5 * k, 0, 1)


def smooth1(x, seed, f=1.):
    """Cheap smooth 1D noise, about -1..1."""
    r = np.random.default_rng(int(seed) % (2 ** 31)); a = r.uniform(0, 6.283, 5); w = f * A([.7, 1.37, 2.3, 3.9, 6.1]) * r.uniform(.85, 1.15, 5)
    return sum(np.sin(np.asarray(x)[..., None] * w + a)[..., k] * m for k, m in enumerate((.42, .3, .2, .12, .07)))


def noise3(P, seed, f=1.):
    """Smooth 3D noise, about -1..1, as a sum of slanted waves."""
    r = np.random.default_rng(int(seed) % (2 ** 31)); out = 0
    for k in range(9):
        d = unit(r.normal(size=3)); w = f * r.uniform(.7, 2.6) * (1 + k * .25)
        out = out + np.sin(P @ d * w + r.uniform(0, 6.283) + .7 * np.sin(P @ unit(r.normal(size=3)) * w * .6)) / (1 + k * .35)
    return out / 3.2


def rounded(p, soft=65., lip=.16):
    """An outline with its corners worn round: open curves become smooth, sharp corners keep a small radius.
    Returns the points and where each lies on the old outline (counted in its points)."""
    p = A(p); L = np.linalg.norm(np.diff(p, axis=0), axis=1); m = p[:, 0].max(); lim = lip * max(m, 1e-6); out, u = [p[0]], [0.]
    for i in range(1, len(p) - 1):
        a, b = L[i - 1], L[i]
        if a < 1e-9 or b < 1e-9: out.append(p[i]); u.append(i); continue
        d, e = (p[i] - p[i - 1]) / a, (p[i + 1] - p[i]) / b; turn = np.degrees(np.arccos(np.clip(d @ e, -1, 1)))
        if turn < 4: out.append(p[i]); u.append(i); continue
        q, w = (.5 * a, .5 * b) if turn < soft else (min(.5 * a, lim), min(.5 * b, lim)); n = 2 + int(turn / (24 if m > .06 else 34 if m > .03 else 60)) - (m < .012)
        for t in np.linspace(0, 1, n + 1): out.append((1 - t) ** 2 * (p[i] - d * q) + 2 * t * (1 - t) * p[i] + t * t * (p[i] + e * w)); u.append(i - (1 - t) * q / a if t < .5 else i + (2 * t - 1) * w / b)
    out, u = np.vstack([out, p[-1:]]), np.r_[u, len(p) - 1]; keep = np.r_[True, np.linalg.norm(np.diff(out, axis=0), axis=1) > 1e-6]
    return out[keep], np.maximum.accumulate(u[keep])


def spline(pts, n):
    """Catmull-Rom through rows of pts, n points evenly along it."""
    P = A(pts)
    if len(P) == 2: return P[0] + (P[1] - P[0]) * np.linspace(0, 1, n)[:, None]
    k = len(P) - 1; s = np.linspace(0, k, max(n * 4, 64)); i = np.minimum(s.astype(int), k - 1); t = (s - i)[:, None]
    p0, p1, p2, p3 = P[np.maximum(i - 1, 0)], P[i], P[i + 1], P[np.minimum(i + 2, k)]
    c = .5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c[:, :3], axis=0), axis=1))]
    q = np.linspace(0, d[-1], n)
    return np.stack([np.interp(q, d, c[:, j]) for j in range(c.shape[1])], 1)


def frames(C, up):
    """Axes across a path (right, up'), carried along it without twisting."""
    T = unit(np.gradient(C, axis=0)); up = A(up); n = len(C)
    U = np.zeros((n, 3)); u = up - T[0] * (up @ T[0])
    if np.linalg.norm(u) < 1e-4: u = np.cross(T[0], [1, 0, 0.01])
    U[0] = unit(u)
    for i in range(1, n):
        u = U[i - 1] - T[i] * (U[i - 1] @ T[i]); U[i] = unit(u)
    return np.cross(U, T), U, T


@njit(cache=True)
def _normals(P, F, w, cosc):
    m = len(F); n = w.max() + 1
    fn = np.zeros((m, 3)); fa = np.zeros((m, 3))
    for i in range(m):
        a, b, c = P[F[i, 0]], P[F[i, 1]], P[F[i, 2]]
        nx = np.cross(b - a, c - a); l = np.sqrt((nx * nx).sum())
        if l > 1e-14: fn[i] = nx / l
        for k in range(3):
            p, q, r = P[F[i, k]], P[F[i, (k + 1) % 3]], P[F[i, (k + 2) % 3]]
            u, v = q - p, r - p; d = np.sqrt((u * u).sum() * (v * v).sum())
            if d > 1e-14: fa[i, k] = np.arccos(min(1., max(-1., (u * v).sum() / d))) * min(l, .02) ** .5
    start = np.zeros(n + 1, np.int64)
    for i in range(m):
        for k in range(3): start[w[F[i, k]] + 1] += 1
    start = np.cumsum(start); fill = start.copy(); inc = np.zeros(m * 3, np.int64)
    for i in range(m):
        for k in range(3): inc[fill[w[F[i, k]]]] = i * 3 + k; fill[w[F[i, k]]] += 1
    out = np.zeros((m, 3, 3))
    for i in range(m):
        for k in range(3):
            v = w[F[i, k]]; s = np.zeros(3)
            for j in range(start[v], start[v + 1]):
                g = inc[j] // 3
                if (fn[g] * fn[i]).sum() > cosc: s += fn[g] * fa[g, inc[j] % 3]
            l = np.sqrt((s * s).sum()); out[i, k] = s / l if l > 1e-12 else fn[i]
    return out


class Part:
    """One finished piece: corners already split where normals or UVs part."""
    def __init__(s, P, N, UV, F, mat, tint, emit, sway, gloss):
        s.P, s.N, s.UV, s.F, s.mat, s.tint, s.emit, s.sway, s.gloss = P, N, UV, F, mat, tint, emit, sway, gloss


def _same(K, first=False):
    """Numbers equal rows alike; with first, also where each kind first turns up."""
    K = np.ascontiguousarray(K.astype(np.int64)); h = np.zeros(len(K), np.uint64)
    for j in range(K.shape[1]): h = (h ^ K[:, j].astype(np.uint64)) * np.uint64(0x9E3779B97F4A7C15); h ^= h >> np.uint64(29)
    _, i, inv = np.unique(h, return_index=True, return_inverse=True)
    return (inv.ravel(), i) if first else inv.ravel()


def quads(n, m, wrap=False):
    """Triangles of an n x m grid of points (row by row); wrap closes the rows."""
    i, j = np.meshgrid(np.arange(n - 1), np.arange(m if wrap else m - 1), indexing='ij'); j2 = (j + 1) % m
    a, b, c, d = i * m + j, i * m + j2, (i + 1) * m + j2, (i + 1) * m + j
    return np.stack([np.stack([a, b, c], -1), np.stack([a, c, d], -1)], 2).reshape(-1, 3)


class Kit:
    def __init__(s, seed=1):
        s.M = np.eye(4); s.groups = {}; s.cur = 'main'; s.lamps = []; s.flames = []; s.spots = {}; s.boxes = []; s.origin = {}
        s.r = np.random.default_rng(seed); s.n = seed * 100003; s.surf = 'solid'; s.tone = None; s.extra = {}

    # ---- where the next pieces go
    @contextlib.contextmanager
    def at(s, p=(0, 0, 0), yaw=0., pitch=0., roll=0., scale=1.):
        """Moves (and turns, degrees) everything made inside."""
        old = s.M; c, q = np.cos(np.radians([yaw, pitch, roll])), np.sin(np.radians([yaw, pitch, roll]))
        Ry = A([[c[0], 0, q[0]], [0, 1, 0], [-q[0], 0, c[0]]]); Rx = A([[1, 0, 0], [0, c[1], -q[1]], [0, q[1], c[1]]]); Rz = A([[c[2], -q[2], 0], [q[2], c[2], 0], [0, 0, 1]])
        m = np.eye(4); m[:3, :3] = Ry @ Rx @ Rz * (A(scale) if np.ndim(scale) else scale); m[:3, 3] = p; s.M = old @ m
        try: yield s
        finally: s.M = old

    @contextlib.contextmanager
    def group(s, name, origin=None):
        """Pieces that become a mesh of their own (doors, lids, tools). origin: its pivot, here."""
        old = s.cur; s.cur = name
        if origin is not None: m = s.M.copy(); m[:3, 3] = s.w(origin); s.origin[name] = m
        try: yield s
        finally: s.cur = old

    @contextlib.contextmanager
    def surface(s, kind):
        """'solid', 'leaf' (two-sided, sways), 'glass' or 'picture'."""
        old = s.surf; s.surf = kind
        try: yield s
        finally: s.surf = old

    def w(s, p): return s.M[:3, :3] @ A(p) + s.M[:3, 3]
    def seed(s): s.n += 1; return s.n
    def u(s, a, b): return s.r.uniform(a, b)
    def pick(s, seq): return seq[int(s.r.integers(len(seq)))]
    def spot(s, name, p): s.spots.setdefault(name, []).append(s.w(p).round(4).tolist())
    def lamp(s, p, color, power, kind='lamp', size=.03): s.lamps.append(dict(p=s.w(p).tolist(), c=list(color), e=power, kind=kind, r=size))
    def flame(s, p, h=.05, kind='candle'): s.flames.append(dict(p=s.w(p).tolist(), h=h, kind=kind, g=s.cur))

    def box(s, lo, hi):
        """A box the player bumps into."""
        lo, hi = A(lo), A(hi); c = (lo + hi) / 2; h = (hi - lo) / 2; R = s.M[:3, :3]
        s.boxes.append(dict(c=s.w(c).tolist(), h=h.tolist(), yaw=float(np.arctan2(R[0, 2], R[2, 2]))))

    def add(s, P, F, UV, mat, tint=NEUTRAL, emit=0., sway=0., gloss=None, crease=50., N=None, shift=True, flip=None, weld=True):
        """Files a mesh. P (n,3), F triangles, UV (n,2) in metres (or 0..1)."""
        P = A(P).reshape(-1, 3); F = np.asarray(F, np.int64).reshape(-1, 3); UV = A(UV).reshape(-1, 2)
        if flip is None:                              # closed shapes face outward
            a, b, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]; o = P.mean(0)
            flip = np.einsum('ij,ij->i', a - o, np.cross(b - o, c - o)).sum() < 0
        if flip: F = F[:, ::-1]
        a, b, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]; F = F[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-10]     # nothing without area
        P = P @ s.M[:3, :3].T + s.M[:3, 3]
        if np.linalg.det(s.M[:3, :3]) < 0: F = F[:, ::-1]
        sc = SCALE[mat]
        if sc: UV = UV / sc + (np.floor(s.r.random(2) * 1024) / 1024 if shift else 0)
        n = len(P); tint = np.broadcast_to(A(tint), (n, 3)); emit, sway = np.broadcast_to(emit, n), np.broadcast_to(sway, n)
        g = np.broadcast_to(1. if gloss is None else gloss, n)
        if N is None:
            w = _same(np.round(P * 2e4)) if weld else np.arange(n)
            cn = _normals(P, F, w, np.cos(np.radians(crease))).reshape(-1, 3); f = F.reshape(-1)
            inv, i = _same(np.c_[w[f], np.round(UV[f] * 4096), np.round(cn * 100), np.round(tint[f] * 255)], True)
            src = F.reshape(-1)[i]; N = cn[i]; F = inv.reshape(-1, 3)
        else:
            src = np.arange(n); N = unit(A(N) @ np.linalg.inv(s.M[:3, :3]))
        k = INDEX[mat]
        s.groups.setdefault((s.cur, s.surf), []).append(Part(P[src], N, UV[src], F, k, tint[src], emit[src], sway[src], g[src]))
        return s.groups[(s.cur, s.surf)][-1]

    # ------------------------------------------------ shapes everything is made of

    def sweep(s, path, sec, mat, up=(0, 1, 0), tint=NEUTRAL, caps=True, endmat=None, closed=True, uv=None, frame=None, **kw):
        """A cross-section carried along a path. sec: (m,2) or (n,m,2), (right, up) in metres."""
        C = A(path); n = len(C); S = A(sec)
        if S.ndim == 2: S = np.broadcast_to(S, (n,) + S.shape)
        m = S.shape[1]; R, U, T = frame if frame is not None else frames(C, up)
        if closed: S = np.concatenate([S, S[:, :1]], 1); mm = m + 1
        else: mm = m
        P = C[:, None] + R[:, None] * S[..., :1] + U[:, None] * S[..., 1:2]
        per = np.concatenate([np.zeros((n, 1)), np.cumsum(np.linalg.norm(np.diff(S, axis=1), axis=2), 1)], 1).max(0)
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]
        UV = np.stack(np.broadcast_arrays(per[None], L[:, None]), -1) if uv is None else A(uv).reshape(n, mm, 2)
        t = np.broadcast_to(A(tint), (n, 3)) if np.ndim(tint) < 3 else None
        tt = np.repeat(t[:, None], mm, 1) if t is not None else A(tint)
        PP, UU, FF, TT = [P.reshape(-1, 3)], [UV.reshape(-1, 2)], [quads(n, mm)], [tt.reshape(-1, 3)]
        k = n * mm
        kw.setdefault('flip', None if closed and caps else False)
        if caps and closed:
            for e, sg in ((0, 1), (n - 1, -1)):
                ring = P[e, :-1]; c = ring.mean(0); q = S[e, :-1]
                if endmat: continue
                PP.append(np.vstack([ring, c])); UU.append(np.vstack([q, q.mean(0)])); TT.append(np.repeat(tt[e, :1], m + 1, 0))
                i = np.arange(m); tri = np.stack([k + i, k + (i + 1) % m, np.full(m, k + m)], 1); FF.append(tri[:, ::-1] if sg > 0 else tri); k += m + 1
        part = s.add(np.vstack(PP), np.vstack(FF), np.vstack(UU), mat, np.vstack(TT), **kw)
        if caps and closed and endmat:
            for e, sg in ((0, -1), (n - 1, 1)):
                ring = P[e, :-1]; c = ring.mean(0); q = S[e, :-1]; rr = np.abs(q - q.mean(0)).max() * 2.05
                i = np.arange(m); tri = np.stack([i, (i + 1) % m, np.full(m, m)], 1)
                uv2 = np.vstack([(q - q.mean(0)) / rr + .5, [[.5, .5]]])
                nn = T[e] * sg; a, b, d = ring[0], ring[1], c
                s.add(np.vstack([ring, c]), tri, uv2, endmat, tt[e, 0], N=np.repeat(nn[None], m + 1, 0), flip=bool(np.cross(b - a, d - a) @ nn < 0))
        return part

    def board(s, a, b, w, t, mat='wood', up=(0, 1, 0), wear=1., tint=None, r=None, step=.11, ends=True, taper=1., bow=0., seed=None, cross=None, back=True, round=(0, 0), **kw):
        """A hand-hewn board from a to b: w across, t thick along `up`. Never straight, never even.
        round: how far the corners at each end are rounded off, seen from above, for table tops and benches."""
        a, b = A(a), A(b); L = np.linalg.norm(b - a); sd = s.seed() if seed is None else seed; g = np.random.default_rng(sd)
        n = max(3, int(L / step) + 1); q = np.linspace(0, 1, n)
        r = min(w, t) * .22 if r is None else r; r = min(r, w * .49, t * .49)
        e = min(r * .9, L * .2); d = np.unique(np.r_[0, e * .35 / L, e / L, q[1:-1][(q[1:-1] * L > e * 1.5) & ((1 - q[1:-1]) * L > e * 1.5)], 1 - e / L, 1 - e * .35 / L, 1]); arc = (1 - np.cos(np.linspace(.35, np.pi / 2, 7)))
        d = np.unique(np.r_[d, round[0] * arc / L if round[0] else [], 1 - round[1] * arc / L if round[1] else []])
        shrink = np.interp(d * L, [0, e * .35, e, L - e, L - e * .35, L], [.75, .35, 0, 0, .35, .75]) * r if ends else 0 * d
        C = a + (b - a) * d[:, None]; T = unit(b - a); u = A(up); u = unit(u - T * (u @ T)); right = np.cross(u, T); x = d * L
        k = min(wear, 3.) * min(w, .3)
        C = C + right * (smooth1(x, sd, 2.2) * .016 * k)[:, None] + u * (smooth1(x, sd + 1, 2.) * .010 * min(wear, 3.) * min(t * 2, .3) + bow * 4 * d * (1 - d))[:, None]
        ww = (w / 2 * lerp(1, taper, d) * (1 + .035 * wear * smooth1(x, sd + 2, 3.)) - shrink); tt = (t / 2 * lerp(1, .5 + .5 * taper, d) * (1 + .05 * wear * smooth1(x, sd + 3, 3.5)) - shrink)
        for R, x_ in ((round[0], x), (round[1], L - x)):
            if R: ww = ww - (R - np.sqrt(np.clip(R * R - np.clip(R - x_, 0, R) ** 2, 0, None))) * .92
        if cross is None: cross = max(0, int(w / .13))
        ks = []                                                             # corners, each three points, plus points along wide faces
        for sx, sy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            for z in (0, 45, 90): ks.append((sx, sy, np.cos(np.radians(a0 + z)), np.sin(np.radians(a0 + z)), None))
            if cross and sy * sx * (1 if a0 in (0, 180) else 0): ks += [(sx, sy, 0, sy, (j + 1) / (cross + 1)) for j in range(cross)]
        S = np.zeros((len(d), len(ks), 2))
        for j, (sx, sy, cx, cy, mid) in enumerate(ks):
            rr = np.minimum(r * (1 + .5 * wear * smooth1(x, sd + 10 + j // 3 * 0 + (sx > 0) + 2 * (sy > 0), 5.) * .6), np.minimum(ww, tt) * .95)
            if mid is None: S[:, j, 0] = sx * (ww - rr) + rr * cx; S[:, j, 1] = sy * (tt - rr) + rr * cy
            else:
                S[:, j, 0] = sx * (ww - rr) * (1 - 2 * mid); S[:, j, 1] = sy * tt * (1 + .03 * wear * smooth1(x + j, sd + 30 + j, 4.))
        if not back:                                                        # nobody sees its underside: leave it out
            i = [j for j, q in enumerate(ks) if not (q[1] < 0 and q[2] ** 2 < .3)]; up_ = [j for j in i if ks[j][1] > 0]; lo = [j for j in i if ks[j][1] < 0]
            S = S[:, [j for j in lo if ks[j][0] > 0] + up_ + [j for j in lo if ks[j][0] < 0]]; kw.update(closed=False, flip=False)
        tn = A(tint if tint is not None else NEUTRAL) * (1 + g.uniform(-.09, .09) * min(wear, 1.5)) * (1 + g.uniform(-.025, .025, 3))
        return s.sweep(C, S, mat, u, np.clip(tn, 0, 1), frame=(np.repeat(right[None], len(d), 0), np.repeat(u[None], len(d), 0), np.repeat(T[None], len(d), 0)), **kw)

    def block(s, c, size, mat='wood', yaw=0., wear=1., tint=None, r=None, along=None, **kw):
        """A board given by its middle and size; the grain runs along its longest side."""
        size = A(size); k = int(np.argmax(size)) if along is None else along
        with s.at(c, yaw):
            d = np.zeros(3); d[k] = size[k] / 2
            up, w, t = {0: ((0, 1, 0), size[2], size[1]), 1: ((0, 0, 1), size[0], size[2]), 2: ((0, 1, 0), size[0], size[1])}[k]
            return s.board(-d, d, w, t, mat, up, wear, tint, r, **kw)

    def lathe(s, prof, mat, seg=20, tint=NEUTRAL, wob=.0, uvround=None, squash=None, spiral=0., **kw):
        """Turned round +Y. prof: rows of radius, height, bottom to top along the outside (and back down the inside).
        Its corners are rounded and it gets as many sides as its size calls for (crystals, crease < 30, keep their facets)."""
        p = A(prof); t = A(tint)
        if kw.get('crease', 40.) >= 30:
            n0, seg0 = len(p), seg; p, u = rounded(p); r_ = p[:, 0].max(); seg = max(seg, int(np.clip(11 + 2 * np.pi * r_ / .019, 12, 30 if r_ < .09 else 52)))
            if t.ndim == 2: t = np.stack([np.interp(u, np.arange(n0), t[:, j]) for j in range(3)], 1)
            for q in ('emit', 'gloss'):
                if np.ndim(kw.get(q, 0)): kw[q] = np.repeat(np.interp(u, np.arange(n0), A(kw[q]).reshape(n0, seg0 + 1)[:, 0]), seg + 1)
        sd = s.seed(); a = np.linspace(0, 2 * np.pi, seg + 1); a[-1] = 0
        rad = p[:, 0][:, None] * (1 + wob * smooth1(np.cos(a) * 1.3 + p[:, 1][:, None] * 3, sd, 1.) + wob * smooth1(np.sin(a) * 1.3 - p[:, 1][:, None] * 2, sd + 1, 1.))
        aa = a + spiral * p[:, 1][:, None]
        P = np.stack([rad * np.cos(aa), np.broadcast_to(p[:, 1][:, None], rad.shape), -rad * np.sin(aa)], -1)
        if squash: P = squash(P)
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        rm = p[:, 0].max() if uvround is None else uvround
        if SCALE[mat]: rm = max(1, round(2 * np.pi * rm / SCALE[mat])) * SCALE[mat] / (2 * np.pi)
        UV = np.stack(np.broadcast_arrays(np.linspace(0, 2 * np.pi * rm, seg + 1)[None], L[:, None]), -1)
        t = np.repeat(t[:, None], seg + 1, 1).reshape(-1, 3) if t.ndim == 2 else t
        kw.setdefault('crease', 40.); kw.setdefault('flip', None)
        return s.add(P.reshape(-1, 3), quads(len(p), seg + 1), UV.reshape(-1, 2), mat, t, **kw)

    def tube(s, pts, r, mat, sides=8, n=None, tint=NEUTRAL, rough=0., up=(0, 0, 1), flat=1., tips=False, **kw):
        """A round rod through pts. r: one radius, or one per point. tips: round ends, like a run of wax."""
        P = A(pts); rr = np.broadcast_to(A(r), len(P)); L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum()
        n = n or max(3, int(L / max(np.mean(rr) * 2.2, .02)) + 1); m = float(np.max(rr))
        if len(P) > 2 and m >= .002:                                        # bends in steps too small to see
            t = np.diff(spline(P, 160), axis=0); t = t / (np.linalg.norm(t, axis=1, keepdims=True) + 1e-12); n = max(n, min(int(np.degrees(np.arccos(np.clip((t[1:] * t[:-1]).sum(1), -1, 1))).sum() / 13) + 2, int(L / .006) + 2))
        sides = max(sides, 16 if m > .03 else 12 if m > .012 else 10 if m > .007 else 8 if m > .0045 else 6 if m > .0028 else 0)
        Q = spline(np.c_[P, rr], n); a = np.linspace(0, 2 * np.pi, sides, endpoint=False); sd = s.seed()
        if tips:
            u = np.array([.15, .60, .90])[:, None]; end = lambda c, o: np.c_[c[None, :3] + unit(c[:3] - o[:3]) * c[3] * np.sqrt(1 - u * u), c[3] * u]
            Q = np.vstack([end(Q[0], Q[1]), Q, end(Q[-1], Q[-2])[::-1]]); n = len(Q)
        l = np.linspace(0, L, n)[:, None]
        q = Q[:, 3:4] * (1 + rough * (smooth1(np.cos(a) * 2 + l * 6, sd) + smooth1(np.sin(a) * 2 - l * 5, sd + 1)))
        S = np.stack([q * np.cos(a), q * np.sin(a) * flat], -1)
        return s.sweep(Q[:, :3], S, mat, up, tint, **kw)

    def limb(s, pts, r, sides=14, n=None, tint=NEUTRAL, ridge=.16, seed=None, mat='bark', **kw):
        """A living branch or root: ridged, swelling at knots, thicker at its forks."""
        P = A(pts); rr = np.broadcast_to(A(r), len(P)); sd = s.seed() if seed is None else seed; g = np.random.default_rng(sd)
        L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum(); n = n or max(4, int(L / max(np.mean(rr) * .9, .025)) + 1)
        Q = spline(np.c_[P, rr], n); l = np.linspace(0, L, n); a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        ph = .9 * smooth1(l, sd, 1.1)[:, None] + a[None]
        k = 3 + int(g.integers(3))
        rid = (np.abs(np.sin(ph * k / 2 + 1.1 * smooth1(l, sd + 3, 2.)[:, None])) ** .7 - .55) * ridge
        rid = rid + ridge * .5 * np.sin(ph * (k * 2 + 1) + l[:, None] * 5 / max(rr.max() * 12, .3))
        kn = sum(.28 * np.exp(-((l[:, None] - g.uniform(0, L)) / (rr.mean() * 1.4)) ** 2) * np.maximum(0, np.cos(a - g.uniform(0, 6.283))) ** 3 for _ in range(int(L / max(rr.mean() * 14, .25))))
        q = Q[:, 3:4] * (1 + rid + kn + .10 * smooth1(l, sd + 5, 4.)[:, None])
        S = np.stack([q * np.cos(a), q * np.sin(a)], -1)
        C = Q[:, :3] + np.stack([smooth1(l, sd + 7 + j, 3. / max(L, .5) + 2.) for j in range(3)], 1) * rr.mean() * .35 * np.sin(np.pi * np.linspace(0, 1, n))[:, None]
        kw.setdefault('crease', 75.)
        return s.sweep(C, S, mat, (.3, .2, 1), tint, **kw)

    def ball(s, c, r, mat, sub=2, tint=NEUTRAL, lump=0., f=3., power=2., cut=0., **kw):
        """A pebble, fruit, knob or boulder: r is a number or three. power > 2 squares it off, cut slices facets."""
        m = float(np.max(r)); sub = sub if cut else max(sub, 3 if m > (.14 if mat == 'stone' else .055) and mat != 'moss' else 2 if m > .009 else 1)
        P, F = ico(sub); r = np.broadcast_to(A(r), 3); sd = s.seed(); g = np.random.default_rng(sd)
        if power != 2.: P = P / (np.abs(P) ** power).sum(1, keepdims=True) ** (1 / power)
        for _ in range(int(cut * 10)):
            d = unit(g.normal(size=3)); h = g.uniform(.72, .95); over = np.maximum(P @ d - h, 0); P = P - d * over[:, None] * .85
        if lump: P = P * (1 + lump * noise3(P, sd, f))[:, None]
        Q = P * r; m = np.abs(P); uv = np.stack([np.arctan2(P[:, 2], P[:, 0]) * r.mean(), P[:, 1] * r.mean() * 1.4], 1)
        # box-mapped so nothing pinches at the poles
        tri = Q[F]; nn = np.abs(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])); ax = nn.argmax(1)
        V = tri.reshape(-1, 3); ax = np.repeat(ax, 3); uv = np.where((ax == 0)[:, None], V[:, [2, 1]], np.where((ax == 1)[:, None], V[:, [0, 2]], V[:, [0, 1]]))
        with s.at(c): return s.add(V, np.arange(len(V)).reshape(-1, 3), uv, mat, tint, **{'crease': 80., **kw})

    def relief(s, w, h, height, mat, tint=NEUTRAL, res=.010, keep=.35, tone=None, cut=0., **kw):
        """A carved panel standing in XY, facing +Z. height: image, metres of relief, top row first. keep: share of triangles left.
        cut: ground lower than this is left out, so that only what is raised lies on whatever is behind."""
        n, m = max(4, int(h / res)), max(4, int(w / res)); import scipy.ndimage as nd
        gy, gx = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, m), indexing='ij')
        z = nd.map_coordinates(nd.gaussian_filter(height, height.shape[1] * res / w * .45), [gy * (height.shape[0] - 1), gx * (height.shape[1] - 1)], order=1)
        P = np.stack([(gx - .5) * w, (.5 - gy) * h, z], -1).reshape(-1, 3); F = quads(n, m)[:, ::-1]
        if keep < 1: P, F = decimate(P, F, keep)
        if cut: F = F[P[F][:, :, 2].max(1) > cut]
        t = np.broadcast_to(A(tint), (len(P), 3)) if tone is None else tone(P)
        return s.add(P, F, P[:, :2], mat, t, flip=False, crease=80., **kw)

    # ------------------------------------------------ cloth

    def sheet(s, P, mat, uv=None, tint=NEUTRAL, thick=0., **kw):
        """A grid of points (n, m, 3) as cloth, seen from both sides; thick gives it a hem to look at."""
        P = A(P); n, m = P.shape[:2]
        if uv is None:
            du = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2).mean(0))]; dv = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))]
            uv = np.stack(np.broadcast_arrays(du[None], dv[:, None]), -1)
        F = quads(n, m); V = P.reshape(-1, 3); UV = A(uv).reshape(-1, 2); kw.setdefault('crease', 80.); t = np.broadcast_to(A(tint), (n, m, 3)).reshape(-1, 3)
        off = np.floor(s.r.random(2) * 1024) / 1024 * SCALE[mat]
        if kw.pop('shift', True): UV = UV + off
        if not thick:
            s.add(V, F, UV, mat, t, flip=False, shift=False, **kw); return s.add(V, F, UV, mat, t, flip=True, shift=False, **kw)
        gu, gv = np.gradient(P, axis=1), np.gradient(P, axis=0); N = unit(np.cross(gu, gv)); e = np.minimum(np.minimum.outer(np.arange(n), np.full(m, 9)), np.minimum.outer(np.arange(n)[::-1], np.full(m, 9)))
        e = np.minimum(e, np.minimum.outer(np.full(n, 9), np.minimum(np.arange(m), np.arange(m)[::-1]))); h = thick / 2 * np.sqrt(np.clip(e / 1.5, .12, 1))[..., None]
        a, b = (P + N * h).reshape(-1, 3), (P - N * h).reshape(-1, 3); k = n * m; idx = np.arange(k).reshape(n, m)
        rim = np.r_[idx[0], idx[1:, -1], idx[-1, -2::-1], idx[-2:0, 0]]; r2 = np.roll(rim, -1)
        G = np.vstack([F, F[:, ::-1] + k, np.stack([r2, rim, rim + k], 1), np.stack([r2, rim + k, r2 + k], 1)])
        return s.add(np.vstack([a, b]), G, np.vstack([UV, UV]), mat, np.vstack([t, t]), flip=False, shift=False, **kw)

    def cushion(s, w, d, h, mat, tint=NEUTRAL, n=14, piping=None, puff=.5, **kw):
        """A plump cushion lying in XZ, its underside at y 0, its corners rounded."""
        n = int(n * 1.35); g = np.linspace(-1, 1, n); g = g * (1.35 - .35 * g * g); x, z = np.meshgrid(g, g); sd = s.seed()
        k = (1 - np.abs(x) ** 3.4) * (1 - np.abs(z) ** 3.4); k = np.clip(k, 0, 1) ** puff
        pin = 1 - .07 * (1 - np.abs(x) ** 2) * np.abs(z) ** 6, 1 - .07 * (1 - np.abs(z) ** 2) * np.abs(x) ** 6
        V = np.stack([x, x * 0, z], -1).reshape(-1, 3)
        wr = 1 + .10 * noise3(V, sd, 2.2).reshape(n, n)
        rd = min(w, d) * .30; X, Z = x * w / 2 * pin[1], z * d / 2 * pin[0]                     # corners drawn in to a radius
        cx, cz = np.clip(np.abs(X) - (w / 2 - rd), 0, None) / rd, np.clip(np.abs(Z) - (d / 2 - rd), 0, None) / rd
        ax, az = cx * np.sqrt(np.clip(1 - cz ** 2 / 2, 0, 1)), cz * np.sqrt(np.clip(1 - cx ** 2 / 2, 0, 1))
        X, Z = X + np.sign(X) * (ax - cx) * rd, Z + np.sign(Z) * (az - cz) * rd; UV = np.stack([X, Z], -1).reshape(-1, 2); F = quads(n, n)
        top = np.stack([X, h * .5 + h * .5 * k * wr, Z], -1).reshape(-1, 3); bot = np.stack([X, h * .5 - h * .5 * k ** .8, Z], -1).reshape(-1, 3)
        p = s.add(np.vstack([top, bot]), np.vstack([F, F[:, ::-1] + n * n]), np.vstack([UV, UV]), mat, tint, crease=85., **kw)
        if piping is not None:
            idx = np.arange(n * n).reshape(n, n); rim = np.r_[idx[0], idx[1:, -1], idx[-1, -2::-1], idx[-2:-1 - n + 1, 0]] if n > 2 else idx[0]
            ring = top[np.r_[idx[0], idx[1:, -1], idx[-1, -2::-1], idx[-2:0:-1, 0], idx[0, :1]]]
            s.tube(ring[::1], .007, 'linen', 5, n=len(ring), tint=piping, caps=False, flip=None)
        return p

    # ------------------------------------------------ growing things

    def leaves(s, at, to, up, L, W, tint, mat='leaf', bend=.25, fold=.35, sway=.6, rows=3, emit=0.):
        """Many leaves in one go. at/to/up: (k,3) stalk end, direction, face; L, W: lengths and widths."""
        at, to, up = A(at).reshape(-1, 3), unit(A(to).reshape(-1, 3)), A(up).reshape(-1, 3); k = len(at)
        if mat == 'leaf':                             # the sheet is green already: a tint only leans it
            q = A(tint); l = q.mean(-1, keepdims=True); tint = np.clip(lerp(.5, .5 * q / l, .55) * (l / .21) ** .35, 0, 1)
        L, W = np.broadcast_to(L, k), np.broadcast_to(W, k); side = unit(np.cross(to, up)); up = np.cross(side, to)
        big = L.max() if k else 0.; rows = 3 if k > 2000 else max(rows, 7 if big > .055 else 5 if big > .030 else 0)              # the larger, the rounder
        if rows > 4: q = np.linspace(0, 1, rows); q = q + .06 * np.sin(q * 2 * np.pi) * -1; wid = np.interp(q, [0, .12, .32, .58, .80, .93, 1], [.22, .52, .86, 1, .90, .60, .16] if mat == 'petal' else [.12, .60, .98, .92, .56, .24, .0])
        elif mat == 'petal': wid = {3: [.30, 1., .55], 4: [.2, .8, 1., .55], 2: [.4, 1.]}[rows]
        else: wid = {3: [.45, 1., .0], 4: [.25, 1., .78, .0], 2: [.9, 0]}[rows]
        t = np.linspace(0, 1, rows); P, UV = [], []
        if mat == 'leaf' and rows == 3: t = A(0, .38, 1)
        if mat == 'leaf' and rows == 4: t = A(0, .3, .66, 1)
        if rows > 4: t = q
        if mat == 'petal' and rows == 3: t = A(0, .58, 1)
        for j in range(rows):
            c = at + to * (L * t[j])[:, None] - up * (L * bend * t[j] ** 2)[:, None]
            for q in (-1, 0, 1):                     # the middle rib, and an edge either side
                P.append(c + side * (q * W * .5 * wid[j])[:, None] + up * (abs(q) * W * .5 * wid[j] * fold)[:, None]); UV.append(np.broadcast_to([.5 + q * .5 * max(wid[j], .1), 1 - t[j]], (k, 2)))
        P, UV = np.stack(P, 1), np.stack(UV, 1); f = quads(rows, 3); m = rows * 3
        F = (np.arange(k)[:, None, None] * m + f[None]).reshape(-1, 3)
        tn = np.broadcast_to(A(tint), (k, 3)); sw = np.repeat(np.linspace(.35, 1, rows), 3) * sway
        with s.surface('leaf'):
            return s.add(P.reshape(-1, 3), F, UV.reshape(-1, 2), mat, np.repeat(tn, m, 0), emit=np.repeat(np.broadcast_to(emit, k), m), sway=np.tile(sw, k), crease=70., flip=False, weld=False)

    def bloom(s, c, face, r, tint, n=5, heart=None, cup=.35, layers=1, emit=0., sway=.6, rows=3):
        """One open flower looking along `face`."""
        f = unit(A(face)); a = unit(np.cross(f, [.31, .87, .12])); b = np.cross(f, a); at, to, up, L = [], [], [], []
        for l in range(layers):
            for i in range(n):
                t = 2 * np.pi * (i + .5 * l) / n + s.u(-.1, .1); d = a * np.cos(t) + b * np.sin(t); k = cup + .45 * l
                at.append(A(c) + d * r * .06); to.append(d + f * k); up.append(f - d * k); L.append(r * (1 - .22 * l) * s.u(.9, 1.08))
        L = A(L); s.leaves(at, to, up, L, L * (3.6 / n + .18), tint, 'petal', .22, -.22, sway, rows, emit)
        if heart is not None: s.ball(A(c) + f * r * .10, r * .17, 'fleece', 1, heart, emit=emit)

    def sprig(s, pts, L, W, tint, gap=.03, r=.003, stem=None, droop=.2, both=True, sway=.6, spread=1., emit=0., jitter=.12):
        """A stem with leaves up both sides."""
        P = A(pts); n = max(4, int(np.linalg.norm(np.diff(P, axis=0), axis=1).sum() / gap)); C = spline(P, n); R, U, T = frames(C, (.1, 1, .2))
        if r: s.tube(P, np.linspace(r, r * .4, len(P)), 'leaf' if stem is None else 'bark', 4, tint=A(tint) * .8 if stem is None else stem, caps=False, flip=None)
        k = np.arange(1, n); sg = np.where(k % 2, 1., -1.)[:, None]; roll = (k * 2.4)[:, None]
        side = unit(R[k] * sg + U[k] * s.r.uniform(-.5, .5, (n - 1, 1))) if both else R[k] * np.cos(roll) + U[k] * np.sin(roll)
        to = side * spread + T[k] * .8 - A([0, droop, 0]); up = np.cross(T[k], side) * sg if both else T[k]
        tp = np.linspace(1, .55, n - 1) * s.r.uniform(.8, 1.2, n - 1)
        up = np.where((up[:, 1:2] < 0), -up, up)
        tn = np.clip(A(tint) * s.r.uniform(1 - jitter * 2, 1 + jitter * 2, (n - 1, 1)) * s.r.uniform(.95, 1.05, (n - 1, 3)), 0, 1)
        return s.leaves(C[k], to, up, L * tp, W * tp, tn, sway=sway, emit=emit)


# ------------------------------------------------ helpers

_ICO = {}


def ico(sub):
    if sub in _ICO: return _ICO[sub]
    p = (1 + 5 ** .5) / 2
    V = A([[-1, p, 0], [1, p, 0], [-1, -p, 0], [1, -p, 0], [0, -1, p], [0, 1, p], [0, -1, -p], [0, 1, -p], [p, 0, -1], [p, 0, 1], [-p, 0, -1], [-p, 0, 1]])
    F = np.array([[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]])
    V = unit(V)
    for _ in range(sub):
        e = np.sort(np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); inv = inv.ravel()
        mid = unit(V[u[:, 0]] + V[u[:, 1]]); m = inv.reshape(3, -1).T + len(V); V = np.vstack([V, mid])
        F = np.vstack([np.stack([F[:, 0], m[:, 0], m[:, 2]], 1), np.stack([F[:, 1], m[:, 1], m[:, 0]], 1), np.stack([F[:, 2], m[:, 2], m[:, 1]], 1), m])
    _ICO[sub] = (V, F); return V, F


def ring(n, r, y=0., a0=0., wob=0., seed=0):
    a = a0 + np.linspace(0, 2 * np.pi, n, endpoint=False); q = r * (1 + wob * smooth1(a, seed, 2.))
    return np.stack([q * np.cos(a), np.full(n, y), q * np.sin(a)], 1)


def decimate(P, F, ratio):
    """Fewer triangles, spent where the shape bends."""
    import bpy
    me = bpy.data.meshes.new('d'); me.from_pydata(P.tolist(), [], F.tolist()); ob = bpy.data.objects.new('d', me); bpy.context.scene.collection.objects.link(ob)
    md = ob.modifiers.new('d', 'DECIMATE'); md.ratio = ratio; md.use_collapse_triangulate = True
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); m = ev.to_mesh(); m.calc_loop_triangles()
    Q = np.zeros(len(m.vertices) * 3, np.float32); m.vertices.foreach_get('co', Q); T = np.zeros(len(m.loop_triangles) * 3, np.int32); m.loop_triangles.foreach_get('vertices', T)
    ev.to_mesh_clear(); bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    return Q.reshape(-1, 3).astype(float), T.reshape(-1, 3).astype(np.int64)
