"""What the three towns are modelled with, on top of Lily's kit (tools/lily_house/kit.py):
curved walls with real openings, things to walk on, doors, paving, furniture.

Town space: metres, x right, y up, the way in at -Z, the levelled ground at y 0.
"""
import contextlib, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.append(os.path.join(HERE, '../lily_house'))
import numpy as np
from textures import SCALE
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


_W = []


def _worn():
    """A block with its edges and corners worn off: 24 points, 44 triangles."""
    if not _W:
        P, ix = [], {}
        for c in [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]:
            for ax in range(3): ix[c, ax] = len(P); P.append([v if i == ax else v * .9 for i, v in enumerate(c)])
        P = A(P); F = []
        quad = lambda a, b, c, d: F.extend([[a, b, c], [a, c, d]])
        for ax in range(3):
            o = [i for i in range(3) if i != ax]
            for sg in (-1, 1):
                q = []
                for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)): c = [0, 0, 0]; c[ax] = sg; c[o[0]] = u; c[o[1]] = v; q.append(ix[tuple(c), ax])
                quad(*q)
            for u in (-1, 1):
                for v in (-1, 1):                 # the edge along ax between the faces of the other two axes
                    a, b = [0, 0, 0], [0, 0, 0]; a[ax], b[ax] = -1, 1; a[o[0]] = b[o[0]] = u; a[o[1]] = b[o[1]] = v; a, b = tuple(a), tuple(b); quad(ix[a, o[0]], ix[b, o[0]], ix[b, o[1]], ix[a, o[1]])
        for c in [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]: F.append([ix[c, 0], ix[c, 1], ix[c, 2]])
        F = np.array(F); a, b, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]; bad = (np.cross(b - a, c - a) * (a + b + c)).sum(1) < 0; F[bad] = F[bad][:, ::-1]; _W.extend([P, F])
    return _W


def _merge(a, b):
    """Lines a with lines b put in; those of a that lie too near one of b give way (never the first or last)."""
    gap = np.diff(b).min() * .6; keep = np.abs(a[:, None] - b[None]).min(1) > gap; keep[[0, -1]] = True; b = b[(b > a[0] + gap * .5) & (b < a[-1] - gap * .5)]
    return np.sort(np.r_[a[keep], b])


class TownKit(Kit):
    def __init__(s, seed=1):
        super().__init__(seed); s.soup = []; s.doors = []; s.marks = {}; s.stands = []; s.house = 'out'; s.shells = {}

    def add(s, *a, **kw):
        p = super().add(*a, **kw); p.house = s.house; return p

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
    def wall(s, f, u, v, res, holes=(), mat='clinker', metric=1., inside=False, tint=None, tone=None, skin=True, solid=None, kind='stone', uv=None, lines=None, **kw):
        """A wall given as f(u, y) -> points, with holes in it. metric: metres of s per unit of u at which holes are drawn."""
        def grid(res, lines=None):
            nu = max(4, int(np.ceil((u[1] - u[0]) * metric / res))) + 1; nv = max(3, int(np.ceil((v[1] - v[0]) / res))) + 1
            ql, yl = (np.linspace(*u, nu) * metric, np.linspace(*v, nv)) if lines is None else (lines[0] * metric, lines[1])
            for h in holes:                                                    # finer lines where something is cut out
                c = max(3, int(np.ceil(h.w / min(res, h.w / 5)))); d = max(3, int(np.ceil(h.h / min(res, h.w / 4)))); ql = _merge(ql, np.linspace(h.at - h.w / 2, h.at + h.w / 2, c + 1)); yl = _merge(yl, np.linspace(h.y0, h.y0 + h.h, d + 1))
            yl = yl[(yl >= v[0] - 1e-9) & (yl <= v[1] + 1e-9)]; q, y = np.meshgrid(ql / metric, yl); nv, nu = q.shape; F = quads(nv, nu); m = q * metric; cell = np.minimum.outer(np.gradient(yl), np.gradient(ql))
            alive = np.ones(len(F), bool)
            for h in holes:
                d = h(m, y); near = (d < res * 1.2) & (np.abs(m - h.at) < h.w) if h.w < 50 else d < res * 1.2; R_ = np.minimum(cell, res)
                if not near.any(): continue
                inside_ = d.ravel() < 0; dead = inside_[F].all(1); edge = np.zeros(q.size, bool); edge[F[~dead]] = True
                mv = (edge & (d.ravel() < R_.ravel() * .5) & (d.ravel() > -R_.ravel() * 1.7)).reshape(q.shape)            # points beside the rim go onto it
                for _ in range(4):
                    e = 1e-3; gx = (h(m + e, y) - h(m - e, y)) / (2 * e); gy = (h(m, y + e) - h(m, y - e)) / (2 * e); d = h(m, y); g2 = gx * gx + gy * gy + 1e-9
                    m = np.where(mv, m - gx * d / g2, m); y = np.where(mv, np.clip(y - gy * d / g2, v[0], v[1]), y)
                d = h(m, y).ravel(); alive &= ~(d[F].mean(1) < -1e-3)
            return m / metric, y, F[alive]
        if skin:
            q, y, F = grid(res, lines); P = f(q, y).reshape(-1, 3); UV = np.stack([q.ravel() * metric, y.ravel()], 1) if uv is None else uv(q, y).reshape(-1, 2)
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
        B, X_, Y_, Z_, Sz = [], [], [], [], []
        for i in range(n):
            a = A([np.interp((q[i], (q[i] + q[i + 1]) / 2, q[i + 1]), l, L[:, k]) for k in (0, 1)]).T; T = unit(a[2] - a[0]); N = A([T[1], -T[0]]); c = a[1] + N * (d / 2 + grow); e = .05
            p = [fo(A([x[0] / metric]), A([x[1]]))[0] for x in (c, c + T * e, c + N * e)]; nx = unit(p[2] - p[0]); o = unit(np.cross(unit(p[1] - p[0]), nx)); o = o if o @ (p[0] - fo(A([c[0] / metric]), A([c[1]]))[0] + (p[0] * [1, 0, 1] - s.axis)) > 0 else -o
            tk = t * s.u(.85, 1.2); B.append(p[0] + o * (t * .6 - tk / 2 + .0) + nx * d * s.u(-.04, .06)); X_.append(np.cross(nx, o)); Y_.append(nx); Z_.append(o); Sz.append((q[i + 1] - q[i] - gap, d * s.u(.94, 1.1), tk))
        s.bricks(B, X_, Y_, Z_, A(Sz), mat, NEUTRAL if tints is None else tints, back=False)
    axis = np.zeros(3)

    # ---- the kit's rods and turned things pick their own fineness for a small house: `coarse` loosens it out of doors
    coarse = 1.

    def tube(s, pts, r, mat, sides=8, n=None, tint=NEUTRAL, rough=0., up=(0, 0, 1), flat=1., tips=False, **kw):
        if s.coarse >= 1: return super().tube(pts, r, mat, sides, n, tint, rough, up, flat, tips, **kw)
        P = A(pts); rr = np.broadcast_to(A(r), len(P)); m = float(np.max(rr)); L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum()
        n = n or max(2, int(L / max(m * 5, .10)) + 1) if len(P) > 2 else n or 2; sides = min(sides, 4 if m < .02 else 5 if m < .035 else 7 if m < .09 else 10); a = np.linspace(0, TAU, sides, endpoint=False); Q = spline(np.c_[P, rr], n); q = Q[:, 3:4]
        if tips: q = q.copy(); q[0] *= .4; q[-1] *= .4
        return s.sweep(Q[:, :3], np.stack([q * np.cos(a), q * np.sin(a) * flat], -1), mat, up, tint, **{'crease': 75., **kw})

    def lathe(s, prof, mat, seg=20, tint=NEUTRAL, wob=.0, uvround=None, squash=None, spiral=0., **kw):
        if s.coarse >= 1: return super().lathe(prof, mat, seg, tint, wob, uvround, squash, spiral, **kw)
        p, t = A(prof), A(tint); m = float(p[:, 0].max()); seg0 = seg; seg = 7 if m < .06 else 9 if m < .16 else 13 if m < .5 else 20 if m < 1.2 else 30; n = len(p); u = np.linspace(0, 1, seg0 + 1)
        for q in ('emit', 'gloss'):
            if np.ndim(kw.get(q, 0)): kw[q] = np.repeat(A(kw[q]).reshape(n, -1)[:, 0], seg + 1)
        sd = s.seed(); a = np.linspace(0, TAU, seg + 1); a[-1] = 0; y = p[:, 1][:, None]; rad = p[:, 0][:, None] * (1 + wob * smooth1(np.cos(a) * 1.3 + y * 3, sd) + wob * smooth1(np.sin(a) * 1.3 - y * 2, sd + 1)); aa = a + spiral * y
        P = np.stack([rad * np.cos(aa), np.broadcast_to(y, rad.shape), -rad * np.sin(aa)], -1); P = squash(P) if squash else P; rm = m if uvround is None else uvround; rm = max(1, round(TAU * rm / SCALE[mat])) * SCALE[mat] / TAU if SCALE[mat] else rm
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; UV = np.stack(np.broadcast_arrays(np.linspace(0, TAU * rm, seg + 1)[None], L[:, None]), -1); t = np.repeat(t[:, None], seg + 1, 1).reshape(-1, 3) if t.ndim == 2 else t
        return s.add(P.reshape(-1, 3), quads(n, seg + 1), UV.reshape(-1, 2), mat, t, **{'crease': 50., 'flip': None, **kw})

    def ball(s, c, r, mat, sub=2, tint=NEUTRAL, lump=0., f=3., power=2., cut=0., **kw):
        if s.coarse >= 1 or cut: return super().ball(c, r, mat, sub, tint, lump, f, power, cut, **kw)
        m = float(np.max(r)); sub = min(sub, 0 if m < .02 else 1 if m < .09 else 2); P, F = ico(sub); r = np.broadcast_to(A(r), 3); P = P / (np.abs(P) ** power).sum(1, keepdims=True) ** (1 / power); P = P * (1 + lump * noise3(P, s.seed(), f))[:, None] if lump else P
        with s.at(c): return s.add(P * r, F, np.stack([P[:, 0] + P[:, 2] * .6, P[:, 1] + P[:, 2] * .4], 1) * m, mat, tint, **{'crease': 80., **kw})

    @contextlib.contextmanager
    def rough(s, q=.5):
        old = s.coarse; s.coarse = q
        try: yield s
        finally: s.coarse = old

    # ---- masonry that stands proud, and things that ran and set
    def bricks(s, C, X, Y, Z, size, mat='clinker', tint=NEUTRAL, worn=.02, back=True, **kw):
        """Many worn blocks at once. C centres, X/Y/Z their axes (Z looks out), size (n,3) or 3 full lengths. tint: one, or a list to pick from."""
        C = A(C).reshape(-1, 3); n = len(C)
        if not n: return
        size = np.broadcast_to(A(size), (n, 3)) * .5; X, Y, Z = (np.broadcast_to(A(v), (n, 3)) for v in (X, Y, Z)); r = np.random.default_rng(s.seed()); V, F = _worn(); F = F if back else F[V[F][:, :, 2].max(1) > -.89]; m = len(V); sg = np.sign(V); ax = np.abs(V) > .99
        b = np.minimum(worn, size.min(1) * .45)[:, None, None] * r.uniform(.6, 1.5, (n, m, 1)); q = sg[None] * size[:, None] - np.where(ax[None], 0, sg[None] * b) ; q = q + r.normal(0, worn * .22, q.shape) * (size[:, None] > .03)
        P = C[:, None] + q[..., :1] * X[:, None] + q[..., 1:2] * Y[:, None] + q[..., 2:] * Z[:, None]
        uv = np.where(ax[None, :, 2:], q[..., :2], np.where(ax[None, :, :1], q[..., [2, 1]], q[..., [0, 2]])) + r.uniform(0, 9, (n, 1, 2))
        t = A(tint); t = t[r.integers(len(t), size=n)] if t.ndim == 2 else np.broadcast_to(t, (n, 3)); t = np.clip(t * r.uniform(.78, 1.2, (n, 1)), 0, 1)
        G = (np.arange(n)[:, None, None] * m + F[None]).reshape(-1, 3)
        s.add(P.reshape(-1, 3), G, uv.reshape(-1, 2), mat, np.repeat(t, m, 0), **{'crease': 89., 'flip': bool(np.linalg.det(np.stack([X[0], Y[0], Z[0]])) < 0), **kw})

    def course(s, f, y, r_metric, d=.12, h=.11, w=.27, out=.05, mat='clinker', tint=NEUTRAL, skip=None, tilt=0., u=(-np.pi, np.pi), gap=.014, inward=False, **kw):
        """A ring of real bricks standing proud of the wall f at height y (a number or a function of the angle)."""
        q = np.linspace(*u, 400); yy = np.broadcast_to(y(q) if callable(y) else y, q.shape).astype(float); P = f(q, yy); l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; n = max(3, int(l[-1] / w)); at = np.interp((np.arange(n) + .5) / n * l[-1], l, q)
        if skip is not None: at = at[~np.array([bool(skip(a)) for a in at], bool)]
        if not len(at): return
        ya = np.interp(at, q, yy); e = 1e-2; p = f(at, ya); X = unit(f(at + e, ya) - f(at - e, ya)); up = np.broadcast_to(A([0., 1, 0]), X.shape); Z = unit(np.cross(X, up)); Z = np.where((((p - s.local_axis(ya)) * Z).sum(1, keepdims=True) > 0) != inward, Z, -Z); X = np.cross(up, Z)
        c, k = np.cos(tilt), np.sin(tilt); Y, Z2 = up * c + Z * k, Z * c - up * k
        s.bricks(p + Z2 * (out - d / 2), X, Y, Z2, np.stack([np.full(len(at), l[-1] / n - gap), np.full(len(at), h), np.full(len(at), d)], 1), mat, tint, back=False, **kw)

    def local_axis(s, y): return np.stack([np.zeros_like(y), y, np.zeros_like(y)], 1) + s.axis * [1, 0, 1]

    def pour(s, f, u, y0, fall, thick=.07, mat='wax', tint=NEUTRAL, tongues=5, res=.12, tone=None, metric=1., lip=.0, seed=None, **kw):
        """Something that ran down the wall f(u, y) from y0 and set there in tongues: wax, glaze. y0: height or function of u; fall: (shortest, longest) run."""
        g = np.random.default_rng(s.seed() if seed is None else seed); w = abs(u[1] - u[0]) * metric; nu = max(int(w / res), tongues * 6) + 1; q = np.linspace(u[0], u[1], nu); z = np.linspace(0, 1, nu); D = np.full(nu, fall[0]); rid = np.zeros(nu)
        for i in range(tongues):
            c, l, wd = (i + g.uniform(.2, .8)) / tongues, g.uniform(*fall), g.uniform(.32, .55) / tongues; b = np.clip(1 - ((z - c) / wd) ** 2, 0, 1) ** .5; D = np.maximum(D, fall[0] + (l - fall[0]) * b); rid = np.maximum(rid, b)
        side = np.clip(np.minimum(z, 1 - z) / .04, 0, 1) ** .5 if w < TAU * metric * .97 else np.ones(nu); D = D * (.35 + .65 * side); nv = max(5, int(D.max() / (res * 1.5)) + 1); t = np.linspace(0, 1, nv) ** .85; Y0 = np.broadcast_to(y0(q) if callable(y0) else y0, q.shape)
        T, Q = np.meshgrid(t, q, indexing='ij'); Y = Y0[None] - D[None] * T; P = f(Q, Y); e = 2e-2
        N = unit(np.cross(f(Q + e, Y) - f(Q - e, Y), f(Q, Y + e) - f(Q, Y - e))); s_ = np.sign((N * (P - (P.reshape(-1, 3).mean(0) * [0, 1, 0]) - s.axis * [1, 0, 1])).sum()); N = N * s_
        k = (.45 + .55 * rid[None] * np.clip(T * 2.2, 0, 1) + .35 * np.exp(-((T - .90) / .07) ** 2) * rid[None]) * np.sqrt(np.clip((1 - T) / .07, 0, 1)) * side[None]; k = k + .10 * smooth1(Q * metric * 2.4, g.integers(1e6)) * (1 - T) * side[None]
        P = P + N * (thick * k - .012)[..., None] * np.where(T < 1e-6, 1. if lip else .3, 1.)[..., None]
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[nv // 2], axis=0), axis=1))]; UV = np.stack(np.broadcast_arrays(d[None], Y), -1); tn = A(tint) if tone is None else tone(P.reshape(-1, 3), T.ravel())
        F = quads(nv, nu); V = P.reshape(-1, 3); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; fl = (np.cross(b - a, c - a) * N.reshape(-1, 3)[F[:, 0]]).sum() < 0
        s.add(V, F, UV.reshape(-1, 2), mat, tn, flip=bool(fl), crease=88., **kw)

    def candles(s, p, n=5, spread=.25, h=(.08, .4), r=(.025, .06), tints=((.5, .45, .33), (.5, .38, .2), (.45, .33, .18)), lit=.7, light=0., puddle=True, flame=1.):
        """Candles burnt down together in their own run wax, standing on p."""
        with s.at(p, s.u(0, 360)):
            if puddle: s.lathe([(0, .02), (spread * .7, .022), (spread * 1.15, .012), (spread * 1.25, -.02)], 'wax', tint=A(s.pick(tints)) * .95, wob=.12)
            top = 0.
            for i in range(n):
                a = i * 2.4 + s.u(-.3, .3); q = spread * (i / max(n, 1)) ** .6 * .9; hh = lerp(h[1], h[0], (i / max(n - 1, 1)) ** .8) * s.u(.8, 1.15); rr = s.u(*r); t = A(s.pick(tints)); x = (np.cos(a) * q, 0, np.sin(a) * q); on = s.u(0, 1) < lit
                s._stick(x, rr, hh, t, on, flame)
                top = max(top, hh)
            if light: s.lamp((0, top + .15, 0), (1, .58, .24), light, size=.08)

    def _stick(s, x, r, h, t, lit, flame):
        with s.at(x, s.u(0, 360)):
            n = 9 if s.coarse >= 1 else 7; a = np.linspace(0, TAU, n + 1); rows = [(1.5, 0), (1.1, .14), (1.0, .55), (1.0, .95), (.82, 1.), (.45, .965), (0, .96)]; w = 1 + .08 * np.sin(a * 2 + s.u(0, 6)); P = np.stack([np.stack([r * q * w * np.cos(a), np.full(n + 1, h * y), r * q * w * np.sin(a)], 1) for q, y in rows])
            s.add(P.reshape(-1, 3), quads(len(rows), n + 1), np.stack(np.broadcast_arrays(a[None] * r, A([[0, .1, .3, .5, .55, .6, .65]]).T * h * 2), -1).reshape(-1, 2), 'wax', t, emit=np.repeat(A([0, 0, .02, .22, .34, .4, .4]) * lit, n + 1), flip=None, crease=70.)
            if lit: s.flame((0, h + r * .25, 0), max(.05, r * 2.6) * flame)

    # ---- wood, rope, stone
    def post(s, a, b, r, mat='oldwood', tint=NEUTRAL, taper=.85, solid=True, sides=11, **kw):
        """A peeled trunk, never quite straight."""
        a, b = A(a), A(b); L = np.linalg.norm(b - a); q = np.linspace(0, 1, 5)[:, None]; w = s.r.normal(0, .012 * L ** .5, (5, 3)); w[[0, -1]] = 0
        s.tube(a + (b - a) * q + w, r * lerp(1, taper, q[:, 0]), mat, sides, n=max(4, int(L / .5)), tint=A(tint) * s.u(.85, 1.1), rough=.05, up=(.3, .1, 1), **kw)
        if solid and r > .05: s.pole(a, b, r)

    def pole(s, a, b, r):
        a, b = A(a), A(b); s.poles = getattr(s, 'poles', []) + [(s.w(a), s.w(b), r)]; R = ring(6, r); d = unit(b - a); x = unit(np.cross(d, [.3, .1, 1.])); z = np.cross(x, d); P = np.vstack([a + R[:, :1] * x + R[:, 2:] * z, b + R[:, :1] * x + R[:, 2:] * z]); s.solid(P, quads(2, 6, True), 'wood')

    def line(s, a, b, r=.016, sag=.0, mat='rope', n=9, tint=NEUTRAL, **kw):
        """A rope hanging from a to b."""
        a, b = A(a), A(b); t = np.linspace(0, 1, n)[:, None]; P = a + (b - a) * t - A([0, 1, 0]) * sag * 4 * t * (1 - t); s.tube(P, r, mat, 5, n=n, tint=tint, caps=False, **kw); return P

    def lash(s, p, axis, r, h=.14, mat='rope', tint=NEUTRAL):
        """Turns of cord round a joint."""
        axis = unit(A(axis)); x = unit(np.cross(axis, [.31, .2, .93])); z = np.cross(axis, x); t = np.linspace(0, 1, 40)[:, None]; a = t * TAU * max(3, round(h / .035))
        s.tube(A(p) + axis * (t - .5) * h + (x * np.cos(a) + z * np.sin(a)) * r * 1.06, .013, mat, 5, n=40, tint=tint)

    def paving(s, inside, lo, hi, size=.42, mat='stone', tints=(NEUTRAL,), y=.02, h=.09, gap=.03, wob=.25, kind='stone', mix=None):
        """Flat stones laid by hand wherever inside(x, z) is true: every one its own shape. mix: radii from big to small, for a floor of odd stones."""
        from scipy.spatial import Voronoi
        g = np.random.default_rng(s.seed()); nx, nz = int((hi[0] - lo[0]) / size), int((hi[1] - lo[1]) / size); X, Z = np.meshgrid(np.arange(-1, nx + 2), np.arange(-1, nz + 2)); X = X + .5 * (Z % 2)
        C = np.stack([lo[0] + X * size, lo[1] + Z * size], -1).reshape(-1, 2) + g.uniform(-wob, wob, (X.size, 2)) * size
        if mix: C = s.scatter(inside, lo, hi, mix, g)
        V = Voronoi(C); P, F, UV, T, k = [], [], [], [], 0
        for i, reg in enumerate(V.point_region):
            r = V.regions[reg]
            if -1 in r or len(r) < 3 or not inside(*C[i]): continue
            q = V.vertices[r]; c = q.mean(0); a = np.arctan2(q[:, 1] - c[1], q[:, 0] - c[0]); q = q[np.argsort(a)]; R = np.linalg.norm(q - c, axis=1)
            if R.max() > size * 1.3: continue
            m = np.vstack([q * .74 + np.roll(q, -1, 0) * .26, q * .26 + np.roll(q, -1, 0) * .74]).reshape(2, -1, 2).transpose(1, 0, 2).reshape(-1, 2)            # corners worn off
            n = len(m); d = unit(m - c); lift = g.uniform(-.012, .016); tilt = g.normal(0, .012, 2)
            for off, dy in ((gap * .3, -min(h, .06)), (gap * .5 + .022, 0.)):
                e = m - d * off; P.append(np.c_[e[:, 0], y + lift + dy + (e - c) @ tilt, e[:, 1]]); UV.append(e)
            P.append([[c[0], y + lift + .004, c[1]]]); UV.append(c[None]); i0 = k; F.append(quads(2, n, True) + i0); j = np.arange(n); F.append(np.stack([i0 + n + j, i0 + n + (j + 1) % n, np.full(n, i0 + 2 * n)], 1)); k += 2 * n + 1
            T.append(np.broadcast_to(np.clip(A(s.pick(tints)) * g.uniform(.82, 1.16), 0, 1), (2 * n + 1, 3)))
        if P: s.add(np.vstack(P), np.vstack(F)[:, ::-1], np.vstack(UV), mat, np.vstack(T), crease=80., flip=False).floor = True

    def scatter(s, inside, lo, hi, radii, g):
        """Middles of stones: the big ones thrown down first, smaller ones wherever they still fit."""
        from scipy.spatial import cKDTree
        C, R = np.zeros((0, 2)), np.zeros(0); lo, hi = A(lo), A(hi); n = np.ceil((hi - lo) / .5).astype(int); G = np.array([[inside(lo[0] + (i + .5) * .5, lo[1] + (j + .5) * .5) for j in range(n[1])] for i in range(n[0])], bool); D = G.copy()
        for a in (-2, -1, 0, 1, 2):
            for b in (-2, -1, 0, 1, 2): D |= np.roll(G, (a, b), (0, 1))
        U = np.argwhere(D)
        for i, r in enumerate(radii):
            c = lo + (U[g.integers(len(U), size=int(len(U) * .25 / (r * r) * (.35 if i < len(radii) - 1 else 1.2)))] + g.uniform(0, 1, (int(len(U) * .25 / (r * r) * (.35 if i < len(radii) - 1 else 1.2)), 2))) * .5
            if len(C): t = cKDTree(C); c = c[[all(np.hypot(*(C[j] - q)) > R[j] + r for j in t.query_ball_point(q, radii[0] + r)) for q in c]]
            keep = []; cell = {}
            for q in c:
                g_ = tuple((q // (2 * r)).astype(int))
                if all(np.hypot(*(q - o)) > 2 * r for a in (-1, 0, 1) for b in (-1, 0, 1) for o in cell.get((g_[0] + a, g_[1] + b), ())): cell.setdefault(g_, []).append(q); keep.append(q)
            if keep: C = np.vstack([C, keep]); R = np.r_[R, np.full(len(keep), r)]
        return C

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

    def glazing(s, hole, fo, fi, metric=1., mid=.5, mat='pane', tint=(.5, .5, .5), emit=.5, bars='iron', kind='solid'):
        """Old glass filling an opening, seen and lit from both sides."""
        L = A(hole.line); L = L if np.allclose(L[0], L[-1]) else np.vstack([L, L[:1]]); c = L[:-1].mean(0); rr = np.linspace(0, 1, 4)[:, None, None]; Q = c + (L - c) * rr; at = lambda f: f(Q[..., 0] / metric, Q[..., 1]); P = lerp(at(fo), at(fi), mid)
        with s.surface(kind):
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
            if what == 'books':
                m = int(w * s.u(.6, .95) / .042); th = s.r.uniform(.022, .055, m); x = np.cumsum(th + .002) - th / 2 - w / 2; hh = s.r.uniform(min(.15, h * .65), min(.25, h * .92), m); dd = s.r.uniform(.12, .17, m); t = s.r.choice([0, 0, 0, 0, 1], m) * s.u(-.15, .15)
                s.bricks(np.stack([x, hh / 2, dd * 0], 1), np.stack([np.cos(t), np.sin(t), 0 * t], 1), np.stack([-np.sin(t), np.cos(t), 0 * t], 1), (0, 0, 1), np.stack([th, hh, dd], 1), 'leather', [hexc(c) for c in ('6e3424', '31443c', '4a3a58', '7a5c2c', '2e3440', '8a6a4a')], .006); return
            x = -w / 2 + .05
            while x < w / 2 - .05:
                r = s.u(.035, .075); hh = min(h * .85, r * s.u(2., 3.2)); c = (x + r, 0, s.u(-.05, .04))
                if what == 'jars': props.jar(s, c, r, hh, s.pick(T), s.pick(('cloth', 'cork', 'cloth')))
                elif what == 'bottles': props.bottle(s, c, h=min(.28, h * .8), glow=0.)
                elif what == 'candles': [s._stick((c[0] + s.u(-.04, .04), 0, z), s.u(.016, .032), s.u(.08, min(.26, h * .8)), A(s.pick(((.5, .48, .42), (.5, .42, .3), (.46, .35, .22)))), False, 1.) for z in (-.06, .05)]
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

    # ---- wax
    def drips(s, f, u, y0, fall, n, w=(.05, .12), metric=1., mat='wax', tint=NEUTRAL, floor=None, skew=2., **kw):
        """Single runs down the wall f(u, y): each leaves the edge wide, thins, wanders a little and ends in a round drop.
        y0: height, function of u, or (low, high) to start anywhere between; fall: (shortest, longest); w: half as wide as they are; floor: none goes below."""
        g = np.random.default_rng(s.seed()); V, F, UV, T, at = [], [], [], [], 0; X = A([-1, -.72, -.28, .28, .72, 1]); Z = np.sqrt(np.clip(1 - X ** 2, 0, 1))
        order = (np.arange(n) + g.uniform(.05, .95, n)) / n
        for q in order:
            c = u[0] + (u[1] - u[0]) * q; b = g.uniform(*w) * g.choice([.7, 1., 1., 1.35]); L = fall[0] + (fall[1] - fall[0]) * g.random() ** skew; L = max(L, b * 5); top = float(y0(np.array([c]))[0]) if callable(y0) else g.uniform(*y0) if np.ndim(y0) else y0
            if floor is not None: L = min(L, top - (floor(c) if callable(floor) else floor))
            if L < b * 4: continue
            e = b / L; t = np.unique(np.r_[0, .03, .08, np.linspace(.14, 1 - 4 * e, max(2, int(L / .38))) if 4 * e < .8 else .4, 1 - A([3.2, 2.4, 1.7, 1.1, .6, .25, 0]) * e]); t = t[(t >= 0) & (t <= 1)]
            soft = np.ndim(y0) and not callable(y0); wide = b * ((S(-.08, .3, t) if soft else 1 + 1.1 * np.exp(-t * L / (b * 2.2))) - .38 * S(.05, .75, t) + .62 * np.exp(-((t - 1 + 1.35 * e) / (1.05 * e)) ** 2)) * np.sqrt(np.clip((1 - t) / (1.3 * e), 0, 1)); high = wide * (.62 + .45 * np.exp(-((t - 1 + 1.35 * e) / (1.1 * e)) ** 2)) * S(-.01, .05, t)
            way = b * .9 * np.cumsum(g.normal(0, .35, len(t))) * S(0, .3, t); way -= way[0]; Y = (top - L * t)[:, None] + 0 * X; U = c + (way[:, None] + wide[:, None] * X) / metric
            P = f(U, Y); h = 2e-2; N = unit(np.cross(f(U + h, Y) - f(U - h, Y), f(U, Y + h) - f(U, Y - h))); mid = f(np.array([u[0] + (u[1] - u[0]) * v for v in (0, .25, .5, .75)]), np.full(4, top)).mean(0) if u[1] - u[0] > 5 else None
            N = N * (np.sign((N * (P - (mid * [1, 0, 1] + [0, 1, 0] * P))).sum()) if mid is not None else np.sign((N * (P - s.axis * [1, 0, 1]) * [1, 0, 1]).sum()) or 1)
            P = P + N * (high[:, None] * Z - .010)[..., None]; q_ = quads(len(t), 6); p = P.reshape(-1, 3); a_, b_, c_ = p[q_[:, 0]], p[q_[:, 1]], p[q_[:, 2]]
            if (np.cross(b_ - a_, c_ - a_) * N.reshape(-1, 3)[q_[:, 0]]).sum() < 0: q_ = q_[:, ::-1]
            V.append(p); F.append(q_ + at); at += len(p); UV.append(np.stack([U * metric, Y], -1).reshape(-1, 2)); tn = A(tint(P.reshape(-1, 3))) if callable(tint) else A(tint)
            T.append(np.clip(np.broadcast_to(tn, p.shape) * g.uniform(.93, 1.07) * (1.03 - .10 * np.repeat(t, 6))[:, None], 0, 1))
        if V: s.add(np.vstack(V), np.vstack(F), np.vstack(UV), mat, np.vstack(T), flip=False, crease=85., **kw)

    def spill(s, p, r, more, h=.10, mat='wax', tint=NEUTRAL, lobes=2.2, inner=.0, skip=None):
        """What ran out over the ground and set there: thick, one skin, a round lip, fingers where it found a way."""
        n, m = max(54, int(TAU * (r + more) / .22)), 9; a = np.linspace(0, TAU, n, endpoint=False); C = np.stack([np.cos(a), 0 * a, np.sin(a)], 1); q = noise3(C * lobes, s.seed(), 1.) * .5 + .5 + .22 * noise3(C * lobes * 3, s.seed(), 1.); R = r + more * np.clip(q, 0, 1.2) ** 1.6
        for _ in range(3): R = R * .5 + (np.roll(R, 1) + np.roll(R, -1)) * .25          # wax has no corners
        if skip is not None: R = np.where([skip(np.cos(v), np.sin(v)) for v in a], inner, R)
        t = np.r_[0, np.linspace(.25, .85, m - 5), .93, .975, 1., 1.0]; H = h * np.r_[1.25, np.linspace(1.15, .85, m - 5), .66, .36, 0., -.4]; X = inner + (R[:, None] - inner) * t[None]; P = np.stack([C[:, :1] * X, H[None] * (1 + .12 * noise3(np.stack([C[:, :1] * X, 0 * X, C[:, 2:] * X], -1).reshape(-1, 3), s.seed(), 1.4).reshape(X.shape)), C[:, 2:] * X], -1)
        P[:, -2, 1] = .012; P[:, -1, 1] = -.05; i, j = np.meshgrid(np.arange(n), np.arange(m - 1 + (len(t) - m)), indexing='ij'); k = len(t); i, j = i.ravel(), j.ravel(); a_, b_, c_, d_ = i * k + j, ((i + 1) % n) * k + j, ((i + 1) % n) * k + j + 1, i * k + j + 1; F = np.vstack([np.stack([a_, b_, c_], 1), np.stack([a_, c_, d_], 1)])
        V = P.reshape(-1, 3); e = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); F = np.where((e[:, 1:2] < 0), F[:, ::-1], F); 
        with s.at(p): return s.add(V, F, V[:, [0, 2]], mat, np.clip(A(tint) * (1 + .07 * noise3(V, s.seed(), .8))[:, None], 0, 1), flip=False, crease=85.)
