"""What the three towns are modelled with, on top of Lily's kit (tools/lily_house/kit.py):
curved walls with real openings, things to walk on, doors, paving, furniture.

Town space: metres, x right, y up, the way in at -Z, the levelled ground at y 0.
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.append(os.path.join(HERE, '../lily_house'))
import numpy as np
from kit import Kit, A, unit, lerp, hexc, smooth1, noise3, spline, frames, quads, ring, ico, NEUTRAL  # noqa: F401
import props  # noqa: F401
TAU = 2 * np.pi
S = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))


# ---- openings: signed distance (metres, inside below 0) on an unrolled wall (s along, y up)

def arch(c, w, h, y0=0.):
    """Round-headed: w wide, h to the crown, standing on y0."""
    def f(s, y):
        x = np.abs(s - c); r = w / 2; yc = y0 + h - r
        return np.where(y > yc, np.hypot(x, y - yc) - r, np.maximum(x - r, y0 - y))
    f.at, f.y0, f.w, f.h = c, y0, w, h
    f.line = [(c + w / 2, y0), (c + w / 2, y0 + (h - w / 2) * .5)] + [(c + w / 2 * np.cos(t), y0 + h - w / 2 + w / 2 * np.sin(t)) for t in np.linspace(0, np.pi, 15)] + [(c - w / 2, y0 + (h - w / 2) * .5), (c - w / 2, y0)]
    return f


def disc(c, y, r, foot=None):
    """Round; foot: a flat bottom at that height."""
    f = lambda s, q: np.hypot(s - c, q - y) - r if foot is None else np.maximum(np.hypot(s - c, q - y) - r, foot - q)
    f.at, f.y0, f.w, f.h = c, y - r if foot is None else foot, 2 * r, 2 * r if foot is None else y + r - foot
    if foot is None: f.line = [(c + r * np.cos(t), y + r * np.sin(t)) for t in np.linspace(0, TAU, 25)]
    else: a = np.arcsin((foot - y) / r); f.line = [(c + r * np.cos(t), y + r * np.sin(t)) for t in np.linspace(a, np.pi - a, 23)]
    return f


class TownKit(Kit):
    def __init__(s, seed=1):
        super().__init__(seed); s.soup = []; s.doors = []; s.marks = {}; s.stands = []; s.house = 'out'; s.steps = []

    # ---- things to stand on and bump into
    def solid(s, P, F, kind='stone'):
        """Triangles the player meets but never sees. kind: how it sounds underfoot."""
        P = A(P).reshape(-1, 3) @ s.M[:3, :3].T + s.M[:3, 3]; s.soup.append((P, np.asarray(F).reshape(-1, 3), kind))

    def slab(s, lo, hi, kind='wood'):
        """A solid box in this frame, whatever way the frame leans."""
        (a, b, c), (d, e, f) = lo, hi; P = A([[x, y, z] for x in (a, d) for y in (b, e) for z in (c, f)])
        s.solid(P, [[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]], kind)

    def ramp(s, path, w, kind='wood', drop=.3):
        """A walkable ribbon along path (points on its top, middle line)."""
        C = A(path); T = np.gradient(C, axis=0); T[:, 1] = 0; R = unit(np.cross(T, [0, 1, 0])); w = np.broadcast_to(w, len(C))[:, None]
        P = np.stack([C - R * w / 2, C + R * w / 2, C + R * w / 2 - [0, drop, 0], C - R * w / 2 - [0, drop, 0]], 1); s.solid(P, quads(len(C), 4, True), kind)

    def mark(s, name, p, yaw=0.):
        """A place the game knows: you stand at p looking along yaw (degrees, 0 = -Z here)."""
        f = s.M[:3, :3] @ A([-np.sin(np.radians(yaw)), 0, -np.cos(np.radians(yaw))]); s.marks[name] = dict(p=s.w(p).round(3).tolist(), yaw=float(np.degrees(np.arctan2(-f[0], -f[2]))))

    # ---- curved walls
    def wall(s, f, u, v, res, holes=(), mat='clinker', metric=1., inside=False, tint=None, tone=None, skin=True, solid=None, kind='stone', uv=None, wrap=False, **kw):
        """A wall given as f(u, y) -> points, with holes in it. metric: metres of s per unit of u at which holes are drawn."""
        def grid(res):
            nu = max(4, int(np.ceil((u[1] - u[0]) * metric / res))) + 1; nv = max(3, int(np.ceil((v[1] - v[0]) / res))) + 1
            q, y = np.meshgrid(np.linspace(*u, nu), np.linspace(*v, nv)); q, y = q.astype(float), y.astype(float); F = quads(nv, nu); m = q * metric
            alive = np.ones(len(F), bool)
            for h in holes:
                d = h(m, y); near = d < res * 1.2
                if not near.any(): continue
                inside_ = d.ravel() < 0; dead = inside_[F].all(1); edge = np.zeros(q.size, bool); edge[F[~dead]] = True
                mv = (edge & (d.ravel() < res * .45) & (d.ravel() > -res * 1.6)).reshape(q.shape)            # points beside the rim go onto it
                for _ in range(4):
                    e = 1e-3; gx = (h(m + e, y) - h(m - e, y)) / (2 * e); gy = (h(m, y + e) - h(m, y - e)) / (2 * e); d = h(m, y); g2 = gx * gx + gy * gy + 1e-9
                    m = np.where(mv, m - gx * d / g2, m); y = np.where(mv, np.clip(y - gy * d / g2, v[0], v[1]), y)
                d = h(m, y).ravel(); alive &= ~(d[F].mean(1) < -1e-3)
            return m / metric, y, F[alive]
        if skin:
            q, y, F = grid(res); P = f(q, y).reshape(-1, 3); UV = np.stack([q.ravel() * metric, y.ravel()], 1) if uv is None else uv(q, y).reshape(-1, 2)
            t = NEUTRAL if tint is None else tint
            if tone is not None: t = tone(P, q.ravel(), y.ravel())
            a, b, c = (P[F[:, i]] for i in range(3)); mid = P.mean(0); n = np.cross(b - a, c - a); out = a - mid; out[:, 1] *= .2; flip = (n * out).sum() < 0
            s.add(P, F, UV, mat, t, flip=bool(flip != inside), **{'crease': 60., 'shift': False, **kw})
        if solid:
            q, y, F = grid(solid); s.solid(f(q, y).reshape(-1, 3), F, kind)

    def rim(s, hole, fo, fi, metric=1., mat='clinker', tint=NEUTRAL, n=None, solid=True, **kw):
        """The thickness of the wall round an opening, from its outside (fo) to its inside (fi)."""
        L = A(hole.line); n = n or 3; o, i = fo(L[:, 0] / metric, L[:, 1]), fi(L[:, 0] / metric, L[:, 1]); t = np.linspace(0, 1, n)[None, :, None]; P = o[:, None] * (1 - t) + i[:, None] * t
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]; UV = np.stack(np.broadcast_arrays(t[..., 0] * .45, d[:, None]), -1); F = quads(len(L), n); Q = P.reshape(-1, 3)
        a, b, c = Q[F[:, 0]], Q[F[:, 1]], Q[F[:, 2]]; s.add(Q, F, UV.reshape(-1, 2), mat, tint, flip=bool((np.cross(b - a, c - a) * (Q.mean(0) - a)).sum() < 0), crease=50., **kw)
        if solid: s.solid(Q, F)

    def voussoirs(s, hole, fo, metric=1., d=.26, t=.12, n=None, mat='clinker', tints=None, gap=.012, grow=0.):
        """Cut stones or bricks standing round an opening, proud of the wall."""
        L = spline(np.c_[A(hole.line), np.zeros(len(hole.line))], 200)[:, :2]; l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; n = n or max(5, int(l[-1] / .17)); q = np.linspace(0, l[-1], n + 1)
        for i in range(n):
            a = A([np.interp((q[i], (q[i] + q[i + 1]) / 2, q[i + 1]), l, L[:, k]) for k in (0, 1)]).T; T = unit(a[2] - a[0]); N = A([T[1], -T[0]]); c = a[1] + N * (d / 2 + grow); e = .05
            p = [fo(A([x[0] / metric]), A([x[1]]))[0] for x in (c, c + T * e, c + N * e)]; tx, nx = unit(p[1] - p[0]), unit(p[2] - p[0]); o = unit(np.cross(tx, nx)); o = o if o @ (p[0] - fo(A([c[0] / metric]), A([c[1]]))[0] + (p[0] * [1, 0, 1] - s.axis)) > 0 else -o
            w = q[i + 1] - q[i] - gap; tn = NEUTRAL if tints is None else s.pick(tints)
            s.board(p[0] - nx * d / 2 + o * t * .1, p[0] + nx * d / 2 * s.u(.9, 1.12) + o * t * .1, w, t * s.u(.85, 1.2), mat, up=o, wear=.8, tint=A(tn) * s.u(.85, 1.1), r=.018, cross=0, step=.5)
    axis = np.zeros(3)

    # ---- wood, rope, stone
    def post(s, a, b, r, mat='oldwood', tint=NEUTRAL, taper=.85, solid=True, sides=11, **kw):
        """A peeled trunk, never quite straight."""
        a, b = A(a), A(b); L = np.linalg.norm(b - a); q = np.linspace(0, 1, 5)[:, None]; w = s.r.normal(0, .012 * L ** .5, (5, 3)); w[[0, -1]] = 0
        s.tube(a + (b - a) * q + w, r * lerp(1, taper, q[:, 0]), mat, sides, n=max(4, int(L / .5)), tint=A(tint) * s.u(.85, 1.1), rough=.05, up=(.3, .1, 1), **kw)
        if solid and r > .05: s.pole(a, b, r)

    def pole(s, a, b, r):
        a, b = A(a), A(b); R = ring(6, r); d = unit(b - a); x = unit(np.cross(d, [.3, .1, 1.])); z = np.cross(x, d); P = np.vstack([a + R[:, :1] * x + R[:, 2:] * z, b + R[:, :1] * x + R[:, 2:] * z]); s.solid(P, quads(2, 6, True), 'wood')

    def line(s, a, b, r=.016, sag=.0, mat='rope', n=9, tint=NEUTRAL, **kw):
        """A rope hanging from a to b."""
        a, b = A(a), A(b); t = np.linspace(0, 1, n)[:, None]; P = a + (b - a) * t - A([0, 1, 0]) * sag * 4 * t * (1 - t); s.tube(P, r, mat, 5, n=n, tint=tint, caps=False, **kw); return P

    def lash(s, p, axis, r, h=.14, mat='rope', tint=NEUTRAL):
        """Turns of cord round a joint."""
        axis = unit(A(axis)); x = unit(np.cross(axis, [.31, .2, .93])); z = np.cross(axis, x); t = np.linspace(0, 1, 40)[:, None]; a = t * TAU * max(3, round(h / .035))
        s.tube(A(p) + axis * (t - .5) * h + (x * np.cos(a) + z * np.sin(a)) * r * 1.06, .013, mat, 5, n=40, tint=tint)

    def paving(s, inside, lo, hi, size=.42, mat='stone', tints=(NEUTRAL,), y=.02, h=.09, gap=.03, wob=.25, kind='stone'):
        """Flat stones laid by hand wherever inside(x, z) is true: every one its own shape."""
        from scipy.spatial import Voronoi
        g = np.random.default_rng(s.seed()); nx, nz = int((hi[0] - lo[0]) / size), int((hi[1] - lo[1]) / size); X, Z = np.meshgrid(np.arange(-1, nx + 2), np.arange(-1, nz + 2)); X = X + .5 * (Z % 2)
        C = np.stack([lo[0] + X * size, lo[1] + Z * size], -1).reshape(-1, 2) + g.uniform(-wob, wob, (X.size, 2)) * size; V = Voronoi(C); P, F, UV, T, k = [], [], [], [], 0
        for i, reg in enumerate(V.point_region):
            r = V.regions[reg]
            if -1 in r or len(r) < 3 or not inside(*C[i]): continue
            q = V.vertices[r]; c = q.mean(0); a = np.arctan2(q[:, 1] - c[1], q[:, 0] - c[0]); q = q[np.argsort(a)]; R = np.linalg.norm(q - c, axis=1)
            if R.max() > size * 1.3: continue
            m = np.vstack([q * .74 + np.roll(q, -1, 0) * .26, q * .26 + np.roll(q, -1, 0) * .74]).reshape(2, -1, 2).transpose(1, 0, 2).reshape(-1, 2)            # corners worn off
            n = len(m); d = unit(m - c); lift = g.uniform(-.012, .016); tilt = g.normal(0, .012, 2)
            for off, dy in ((gap * .5, -h), (gap * .5, -.016), (gap * .5 + .022, 0.)):
                e = m - d * off; P.append(np.c_[e[:, 0], y + lift + dy + (e - c) @ tilt, e[:, 1]]); UV.append(e)
            P.append([[c[0], y + lift + .004, c[1]]]); UV.append(c[None]); i0 = k; F.append(quads(3, n, True) + i0); j = np.arange(n); F.append(np.stack([i0 + 2 * n + j, i0 + 2 * n + (j + 1) % n, np.full(n, i0 + 3 * n)], 1)); k += 3 * n + 1
            T.append(np.broadcast_to(np.clip(A(s.pick(tints)) * g.uniform(.82, 1.16), 0, 1), (3 * n + 1, 3)))
        if P: s.add(np.vstack(P), np.vstack(F)[:, ::-1], np.vstack(UV), mat, np.vstack(T), crease=38., flip=False)

    def flagfloor(s, r, y=0., mat='stone', tints=(NEUTRAL,), size=.5, cut=None, kind='stone'):
        """A round floor with something to stand on."""
        s.paving(lambda x, z: np.hypot(x, z) < r + .12 and (cut is None or cut(x, z)), (-r - .3, -r - .3), (r + .3, r + .3), size, mat, tints, y)
        s.disk(r + .1, y, 'stone' if mat != 'wood' else mat, (.12, .11, .11), kind)

    def disk(s, r, y, mat, tint=NEUTRAL, kind='stone', n=28, skin=True, below=.02):
        R = ring(n, r, y); P = np.vstack([R, [[0, y, 0]]]); F = np.stack([np.arange(n), np.full(n, n), (np.arange(n) + 1) % n], 1)
        if skin: Q = P - [0, below, 0]; s.add(Q, F, Q[:, [0, 2]], mat, tint, flip=False)
        s.solid(np.vstack([P, P - [0, .4, 0]]), np.vstack([F, F[:, ::-1] + n + 1]), kind)

    def boards(s, inside, lo, hi, y=0., w=.24, mat='oldwood', tint=NEUTRAL, along='x', t=.045, kind=None, gap=.012, step=.5):
        """A floor of planks: cut to the shape inside(x, z), each its own length."""
        a, b = (0, 1) if along == 'x' else (1, 0); q = lo[b]
        while q < hi[b]:
            ww = w * s.u(.8, 1.2); p = np.linspace(lo[a], hi[a], 160); at = lambda v: (v, q + ww / 2) if a == 0 else (q + ww / 2, v); ok = np.array([bool(inside(*at(v))) for v in p]); i = 0
            while i < len(p):
                if not ok[i]: i += 1; continue
                j = i
                while j + 1 < len(p) and ok[j + 1]: j += 1
                x0, x1 = p[i], p[j]; cuts = [x0]
                while x1 - cuts[-1] > 3.4: cuts.append(cuts[-1] + s.u(1.7, 3.1))
                cuts.append(x1)
                for c, d in zip(cuts[:-1], cuts[1:]):
                    if d - c > .12:
                        e, f = at(c + .006), at(d - .006); s.board((e[0], y - t / 2 + s.u(-.004, .004), e[1]), (f[0], y - t / 2 + s.u(-.004, .004), f[1]), ww - gap, t, mat, tint=A(tint) * s.u(.82, 1.12), step=step, wear=.8, cross=0, back=False)
                i = j + 1
            q += ww

    # ---- doors and windows
    def door(s, name, hole, fo, metric=1., deep=.2, who=''):
        """The frame an opening's door hangs in: returns the middle of its sill and the yaw that looks out."""
        L = A([[hole.at - .3, hole.y0], [hole.at + .3, hole.y0]]); a, b = fo(L[:, 0] / metric, L[:, 1] + .9); m = (a + b) / 2; m[1] = fo(A([hole.at / metric]), A([hole.y0]))[0][1]; t = unit((b - a) * [1, 0, 1]); n = np.cross(t, [0, 1, 0]); n = n if n @ (m - s.axis) > 0 else -n
        return m - n * deep, float(np.degrees(np.arctan2(n[0], n[2])))

    def hang(s, name, p, yaw, w, h, leaf, side=-1, swing=118.):
        """leaf(k): models the leaf shut, in XY, hinge at x 0, its width along +x (times -side), facing +Z out."""
        with s.at(p, yaw):
            with s.at((side * w / 2, 0, 0), 0, scale=(1, 1, 1)):
                with s.group('Door_' + name, (0, 0, 0)): leaf(s, -side)
            M = s.M; s.doors.append(dict(name=name, p=s.w((0, 0, 0)).tolist(), yaw=float(np.degrees(np.arctan2(M[0, 2], M[2, 2]))), half=w / 2, h=h, side=side, swing=swing, house=s.house))
            s.spot('door_' + name, (0, 0, 1.2))

    def glazing(s, hole, fo, fi, metric=1., mid=.5, mat='pane', tint=(.5, .5, .5), emit=.5, bars='iron', kindle=True):
        """Old glass filling an opening, seen and lit from both sides."""
        L = A(hole.line); L = L if np.allclose(L[0], L[-1]) else np.vstack([L, L[:1]]); c = L[:-1].mean(0); rr = np.linspace(0, 1, 4)[:, None, None]; Q = c + (L - c) * rr; at = lambda f: f(Q[..., 0] / metric, Q[..., 1]); P = lerp(at(fo), at(fi), mid)
        with s.surface('glass'):
            for fl in (False, True): s.add(P.reshape(-1, 3), quads(4, len(L)), Q.reshape(-1, 2), mat, tint, emit=emit, flip=fl, crease=80., shift=False)
        s.solid(P.reshape(-1, 3), quads(4, len(L)))
        if bars:
            line = lerp(fo(L[:, 0] / metric, L[:, 1]), fi(L[:, 0] / metric, L[:, 1]), mid); s.tube(line, .035, bars, 6, n=len(L) * 2, caps=False)

    # ---- furniture (each stands at p, its back toward -Z when turned by yaw 0)
    def table(s, p, w=1.5, d=.8, h=.76, yaw=0., mat='wood', tint=NEUTRAL, round_=False):
        with s.at(p, yaw):
            if round_:
                s.lathe([(0, h - .06), (w / 2 - .02, h - .06), (w / 2, h - .035), (w / 2 - .015, h), (0, h)], mat, tint=tint, wob=.012); s.lathe([(.26, 0), (.24, .05), (.09, .12), (.06, h * .5), (.10, h - .12), (.2, h - .06)], mat, tint=A(tint) * .85)
            else:
                n = max(2, int(d / .24))
                for i in range(n): s.board((-w / 2, h - .025, (i + .5) / n * d - d / 2), (w / 2, h - .025, (i + .5) / n * d - d / 2), d / n - .008, .05, mat, tint=A(tint) * s.u(.88, 1.1))
                for x in (-1, 1):
                    for z in (-1, 1): s.board((x * (w / 2 - .10), 0, z * (d / 2 - .09)), (x * (w / 2 - .14), h - .05, z * (d / 2 - .12)), .075, .075, mat, up=(0, 0, 1), tint=A(tint) * .85)
                    s.board((x * (w / 2 - .12), h - .11, -d / 2 + .1), (x * (w / 2 - .12), h - .11, d / 2 - .1), .04, .09, mat, tint=A(tint) * .8)
                s.board((-w / 2 + .12, .2, 0), (w / 2 - .12, .2, 0), .05, .07, mat, tint=A(tint) * .8)
            s.box((-w / 2, 0, -d / 2 if not round_ else -w / 2), (w / 2, h, d / 2 if not round_ else w / 2)); return h

    def stool(s, p, h=.46, r=.17, mat='wood', tint=NEUTRAL):
        with s.at(p, s.u(0, 360)):
            s.lathe([(0, h - .05), (r - .02, h - .05), (r, h - .03), (r - .01, h), (r * .6, h - .012), (0, h - .015)], mat, tint=tint, wob=.02)
            for i in range(3): a = TAU * i / 3; s.tube([(np.cos(a) * r * .55, h - .05, np.sin(a) * r * .55), (np.cos(a) * r * 1.05, 0, np.sin(a) * r * 1.05)], (.022, .017), mat, 7, tint=A(tint) * .85)
            s.box((-r, 0, -r), (r, h, r))

    def bench(s, p, w=1.5, yaw=0., mat='wood', tint=NEUTRAL, h=.45):
        with s.at(p, yaw):
            s.board((-w / 2, h - .03, 0), (w / 2, h - .03, 0), .30, .06, mat, tint=tint, round=(.06, .06))
            for x in (-1, 1): s.board((x * (w / 2 - .2), 0, 0), (x * (w / 2 - .22), h - .05, 0), .25, .05, mat, up=(1, 0, 0), tint=A(tint) * .85)
            s.box((-w / 2, 0, -.15), (w / 2, h, .15))

    def bed(s, p, yaw=0., w=.95, l=1.95, mat='wood', tint=NEUTRAL, cover=NEUTRAL, cloth='quilt', pillow=NEUTRAL):
        """Its head toward -Z."""
        with s.at(p, yaw):
            for z, h in ((-l / 2, .95), (l / 2, .55)):
                for x in (-1, 1): s.board((x * w / 2, 0, z), (x * w / 2, h, z), .08, .08, mat, up=(0, 0, 1), tint=tint); s.ball((x * w / 2, h + .03, z), .05, mat, tint=tint)
                for y in np.arange(.32, h - .02, .16): s.board((-w / 2, y, z), (w / 2, y, z), .14, .03, mat, up=(0, 0, 1), tint=A(tint) * s.u(.9, 1.08))
            for x in (-1, 1): s.board((x * w / 2, .30, -l / 2), (x * w / 2, .30, l / 2), .05, .16, mat, tint=tint)
            with s.at((0, .30, 0)): s.cushion(w - .06, l - .08, .22, 'linen', (.47, .44, .38), n=10)
            with s.at((0, .46, -l / 2 + .28), 0, 8): s.cushion(w * .72, .36, .15, 'linen', pillow, n=9)
            g = np.linspace(-1, 1, 15); q = np.linspace(0, 1, 13); X, Q = np.meshgrid(g, q); hang = np.clip(np.abs(X) - .86, 0, 1) / .14; sd = s.seed()
            Y = .535 - .23 * hang ** 1.3 + .018 * noise3(np.stack([X * 2, Q * 3, X * 0], -1).reshape(-1, 3), sd, 1.6).reshape(X.shape) * (1 - hang); Z = -l / 2 + .52 + Q * (l - .52); s.sheet(np.stack([X * (w / 2 + .03) + .0 * Q, Y - .1 * S(.94, 1, Q), Z], -1), cloth, tint=cover, thick=.03)
            s.box((-w / 2, 0, -l / 2), (w / 2, .55, l / 2))

    def shelves(s, p, yaw=0., w=1.4, h=1.9, d=.32, n=4, fill=('jars', 'books'), mat='wood', tint=NEUTRAL, tints=None, back=True):
        with s.at(p, yaw):
            for x in (-1, 1): s.board((x * w / 2, 0, 0), (x * w / 2, h, 0), d, .045, mat, up=(1, 0, 0), tint=A(tint) * .92)
            if back:
                m = max(3, int(w / .26))
                for i in range(m): x = (i + .5) / m * w - w / 2; s.board((x, .05, -d / 2 + .01), (x, h - .02, -d / 2 + .01), w / m - .006, .02, mat, up=(0, 0, 1), tint=A(tint) * s.u(.62, .78), step=.5)
            ys = np.linspace(.12, h - .02, n + 1)
            for i, y in enumerate(ys):
                s.board((-w / 2, y, 0), (w / 2, y, 0), d, .035, mat, tint=A(tint) * s.u(.92, 1.06), bow=-.006)
                if i < n: s.fill(s.pick(fill), (0, y + .018, .0), w - .12, ys[i + 1] - y - .06, d, tints)
            s.box((-w / 2, 0, -d / 2), (w / 2, h, d / 2))

    def fill(s, what, p, w, h, d, tints=None):
        """A row of things on a shelf."""
        T = tints or [hexc(c) for c in ('b07a45', '7c8f6a', 'a3563f', 'd8c08a', '6b7c86')]
        with s.at(p):
            if what == 'books': props.books(s, (-w / 2, 0, -.02), w * s.u(.6, .95), h=(min(.16, h * .7), min(.25, h * .92)), d=(.12, .17)); return
            x = -w / 2 + .05
            while x < w / 2 - .05:
                r = s.u(.035, .075); hh = min(h * .85, r * s.u(2., 3.2)); c = (x + r, 0, s.u(-.05, .04))
                if what == 'jars': props.jar(s, c, r, hh, s.pick(T), s.pick(('cloth', 'cork', 'cloth')))
                elif what == 'bottles': props.bottle(s, c, h=min(.28, h * .8), glow=0.)
                elif what == 'candles': [props.candle(s, (c[0] + s.u(-.04, .04), 0, c[2] + s.u(-.07, .07)), s.u(.08, min(.26, h * .8)), s.u(.016, .032), lit=False, tint=s.pick(((.5, .45, .33), (.5, .38, .2), (.42, .3, .16)))) for _ in range(3)]
                elif what == 'cloth':
                    r = .13; n = int(min(h * .8, .3) / .05)
                    for i in range(max(2, n)):
                        with s.at((x + r, i * .05, 0), s.u(-4, 4)): s.cushion(.25, d * .8, .052, 'linen', s.pick(T), n=7)
                elif what == 'pots': s.lathe([(0, 0), (r * .6, 0), (r, hh * .4), (r * .75, hh * .85), (r * .85, hh), (r * .7, hh), (r * .6, hh * .85)], 'glaze', tint=s.pick(T))
                elif what == 'ropes': s.coil((x + .11, 0, 0), .10, 4); r = .11
                x += 2 * r + s.u(.01, .06)

    def coil(s, p, r=.2, n=5, t=.018, tint=NEUTRAL):
        """A coil of rope lying down."""
        q = np.linspace(0, 1, n * 14); a = q * n * TAU; rr = r * (1 + .06 * np.sin(q * 31)); s.tube(np.stack([rr * np.cos(a), t + q * t * 2 * n * .8, rr * np.sin(a)], 1) + A(p), t, 'rope', 6, n=n * 14, tint=tint)

    def crate(s, p, w=.7, h=.55, d=.5, yaw=0., mat='oldwood', tint=NEUTRAL, lid=True):
        with s.at(p, yaw):
            m = max(2, int(h / .2))
            for sg in (-1, 1):
                for i in range(m): y = (i + .5) / m * h; s.board((-w / 2, y, sg * d / 2), (w / 2, y, sg * d / 2), h / m - .01, .025, mat, up=(0, 0, 1), tint=A(tint) * s.u(.85, 1.1)); s.board((sg * w / 2, y, -d / 2), (sg * w / 2, y, d / 2), h / m - .01, .025, mat, up=(1, 0, 0), tint=A(tint) * s.u(.85, 1.1))
                for q in (-1, 1): s.board((sg * (w / 2 - .05), 0, q * (d / 2 + .02)), (sg * (w / 2 - .05), h, q * (d / 2 + .02)), .07, .025, mat, up=(0, 0, 1), tint=A(tint) * .8)
            if lid:
                for i in range(3): z = (i + .5) / 3 * d - d / 2; s.board((-w / 2 - .02, h + .012, z), (w / 2 + .02, h + .012, z), d / 3 - .008, .028, mat, tint=A(tint) * s.u(.9, 1.12))
            s.box((-w / 2, 0, -d / 2), (w / 2, h, d / 2))

    def barrel(s, p, r=.32, h=.85, mat='wood', tint=NEUTRAL, lid=True, hoop='iron', lying=False):
        with s.at(p, s.u(0, 360), 90 if lying else 0):
            n = 15; y = np.linspace(0, 1, 7); q = r * (.80 + .20 * np.sin(np.pi * (.08 + .84 * y)))
            for i in range(n):
                a = TAU * i / n; P = np.stack([q * np.cos(a), y * h, q * np.sin(a)], 1); s.sweep(P, [(-r * np.pi / n * .97, -.012), (r * np.pi / n * .97, -.012), (r * np.pi / n * .97, .012), (0, .018), (-r * np.pi / n * .97, .012)], mat, (np.cos(a), 0, np.sin(a)), tint=A(tint) * s.u(.85, 1.1))
            for t in (.1, .28, .72, .9): rr = np.interp(t, y, q) + .016; s.lathe([(rr, h * t - .022), (rr + .008, h * t - .02), (rr + .008, h * t + .02), (rr, h * t + .022)], hoop, flip=False)
            if lid: s.lathe([(0, h - .05), (q[-1] - .01, h - .05), (q[-1] - .01, h - .03), (0, h - .03)], mat, tint=A(tint) * .95)
            if not lying: s.box((-r, 0, -r), (r, h, r))

    def sack(s, p, r=.24, h=.5, tint=(.42, .36, .27)):
        with s.at(p, s.u(0, 360)): s.lathe([(0, 0), (r * .8, 0), (r, h * .2), (r * .95, h * .5), (r * .55, h * .78), (r * .22, h * .86), (r * .34, h), (r * .2, h * .98), (0, h * .9)], 'linen', tint=tint, wob=.10); s.lash((0, h * .855, 0), (0, 1, 0), r * .24, .05)

    def rugged(s, p, w, l, yaw=0., mat='matting', tint=NEUTRAL, round_=False):
        """A mat on the floor."""
        with s.at(p, yaw):
            if round_: s.lathe([(0, .012), (w / 2 - .04, .012), (w / 2, .006), (w / 2 - .01, -.004)], mat, tint=tint, wob=.015)
            else: g, q = np.meshgrid(np.linspace(-w / 2, w / 2, 9), np.linspace(-l / 2, l / 2, 11)); s.sheet(np.stack([g, .012 + .004 * smooth1(g * 3 + q * 5, s.seed()), q], -1), mat, tint=tint, thick=.014)

    def counter(s, p, w=2.2, d=.6, h=1.0, yaw=0., mat='wood', tint=NEUTRAL, front=None, topmat=None):
        """People are served over +Z."""
        with s.at(p, yaw):
            m = int(w / .22)
            for i in range(m): x = (i + .5) / m * w - w / 2; s.board((x, .02, d / 2 - .04), (x, h - .05, d / 2 - .04), w / m - .006, .035, front or mat, up=(0, 0, 1), tint=A(tint) * s.u(.84, 1.08))
            for x in (-1, 1):
                for i in range(3): z = (i + .5) / 3 * d - d / 2; s.board((x * (w / 2 - .02), .02, z), (x * (w / 2 - .02), h - .05, z), d / 3 - .006, .035, front or mat, up=(1, 0, 0), tint=A(tint) * .9)
            for i in range(2): z = (i + .5) / 2 * (d + .12) - (d + .12) / 2; s.board((-w / 2 - .06, h - .025, z), (w / 2 + .06, h - .025, z), (d + .12) / 2 - .006, .055, topmat or mat, tint=A(tint) * s.u(1., 1.12), round=(.05, .05))
            s.box((-w / 2, 0, -d / 2), (w / 2, h, d / 2)); return h

    def sign(s, p, yaw, w=1.5, h=.5, name='', hang=.35):
        """One worn wooden slab; the game carves the words. Its middle at p, facing yaw's +Z."""
        with s.at(p, yaw):
            for x in (-1, 1): s.line((x * w * .36, h / 2 + hang, 0), (x * w * .36, h / 2 - .02, 0), .014)
            g = s.w((0, 0, .035)); M = s.M; s.stands.append(dict(text=name, p=g.tolist(), yaw=float(np.degrees(np.arctan2(M[0, 2], M[2, 2]))), w=w, h=h))
