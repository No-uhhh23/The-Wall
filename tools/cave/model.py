"""The loose things in the cave: boulders and scree, thin dripstone, lanterns on
posts, glowing fungus. Each piece is a Part; rock ones wear the cave's own rock
material (weights), the rest a fixed surface (layer, tint, glow).
"""
import math
import numpy as np
import field as F, layout
from textures import LAYERS


class Part:
    def __init__(s, P, F_, N=None, flow=0., floor=0., path=0., wet=0., layer=None, tint=(1, 1, 1), emit=0., stand_in=False):
        s.P = np.asarray(P, float); s.F = np.asarray(F_, int); n = len(s.P); one = lambda v: np.broadcast_to(np.asarray(v, float), (n,)).copy()
        s.N = normals(s.P, s.F) if N is None else N; s.W = np.stack([one(flow), one(floor), one(path), one(wet)], 1)
        s.layer = layer; s.tint = np.broadcast_to(np.asarray(tint, float), (n, 3)).copy(); s.emit = one(emit); s.stand_in = stand_in      # stand_in: only for the bake's mirrors, the game draws its own


def normals(P, T):
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P)
    for k in range(3): np.add.at(N, T[:, k], f)
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)


def ball(n):
    t = (1 + 5 ** .5) / 2; P = np.array([(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)], float)
    T = np.array([(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)])
    for _ in range(n):
        m = len(P); E = np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); key, inv = np.unique(np.sort(E, 1), axis=0, return_inverse=True); inv = inv.ravel(); q = m + inv.reshape(3, -1)
        P = np.vstack([P, P[key].mean(1)]); T = np.vstack([np.c_[T[:, 0], q[0], q[2]], np.c_[T[:, 1], q[1], q[0]], np.c_[T[:, 2], q[2], q[1]], np.c_[q[0], q[1], q[2]]])
    return P / np.linalg.norm(P, axis=1, keepdims=True), T


BALLS = [ball(n) for n in range(5)]
rot = lambda a, b, c: (lambda x, y, z: y @ x @ z)(np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]), np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]]), np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]]))


def boulder(rng, size, detail):
    """Broken off a bed: flat faces, worn corners, small chips."""
    D, T = BALLS[detail]; k = rng.integers(8, 13); n = rng.normal(size=(k, 3)); n /= np.linalg.norm(n, axis=1, keepdims=True); off = rng.uniform(.5, 1., k)
    c = np.clip(D @ n.T, 1e-3, None); r = (off / c); r = np.minimum(r, 1.25); s = 34.; R = -np.log(np.exp(-s * r).sum(1)) / s     # soft corners
    R = R * (1 + .05 * np.array([F.fbm(*(d * 2.3 + size * 7), 3, 3) for d in D]))
    P = D * R[:, None] * np.array([rng.uniform(.8, 1.35), rng.uniform(.5, .85), rng.uniform(.75, 1.1)]) * size
    return P @ rot(rng.normal() * .3, rng.random() * 6.3, rng.normal() * .3).T, T


def lathe(rings, seg, close=True):
    """rings: list of (centre, radius) -> tube."""
    a = np.arange(seg) / seg * 2 * math.pi; P = np.vstack([np.array(c) + np.stack([np.cos(a) * r, a * 0, np.sin(a) * r], 1) for c, r in rings]); T = []
    for i in range(len(rings) - 1):
        for k in range(seg): p, q = i * seg + k, i * seg + (k + 1) % seg; T += [(p, p + seg, q), (q, p + seg, q + seg)]
    return P, np.array(T)


def tube(pts, r, seg=8, rough=0., seed=0):
    pts = np.asarray(pts, float); n = len(pts); r = np.broadcast_to(r, (n,)); d = np.gradient(pts, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); P = []
    u = np.cross(d[0], [0, 0, 1.] if abs(d[0, 2]) < .9 else [1., 0, 0]); a = np.arange(seg) / seg * 2 * math.pi; rng = np.random.default_rng(seed)
    w = 1 + rough * np.sin(a * 3 + rng.random() * 6) + rough * rng.normal(size=seg) * .6
    for i in range(n):
        u = u - d[i] * (u @ d[i]); u /= np.linalg.norm(u); v = np.cross(d[i], u); P.append(pts[i] + (np.cos(a) * r[i] * w)[:, None] * u + (np.sin(a) * r[i] * w)[:, None] * v)
    P = np.vstack(P); T = []
    for i in range(n - 1):
        for k in range(seg): p, q = i * seg + k, i * seg + (k + 1) % seg; T += [(p, q, p + seg), (q, q + seg, p + seg)]
    m = len(P); P = np.vstack([P, pts[:1], pts[-1:]]); T += [(m, (k + 1) % seg, k) for k in range(seg)] + [(m + 1, (n - 1) * seg + k, (n - 1) * seg + (k + 1) % seg) for k in range(seg)]
    return P, np.array(T)


def box(c, h):
    c, h = np.array(c, float), np.array(h, float); P, T = [], []
    for ax in range(3):
        for s in (-1, 1):
            n = np.zeros(3); n[ax] = s; u = np.zeros(3); u[(ax + 1) % 3] = 1; v = np.cross(n, u); m = len(P); P += [c + (n + a * u + b * v) * h for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; T += [(m, m + 1, m + 2), (m, m + 2, m + 3)]
    return np.array(P), np.array(T)


class Things:
    def __init__(s, A, box_, seed=3):
        s.A = A; s.lo, s.hi = np.array(box_[0]), np.array(box_[1]); s.parts = []; s.solid = []; s.lamps = []; s.flames = []; s.fungi = []; s.rng = np.random.default_rng(seed)

    def inside(s, x, z): return s.lo[0] + 1 < x < s.hi[0] - 1 and s.lo[2] + 1 < z < s.hi[2] - 1

    def ground(s, xz):
        P = np.array([[x, F.floor_at(s.A[0], x, z) + 4.5, z] for x, z in xz], float).reshape(-1, 3); y = F.drop(P, -.25, *s.A); return y

    def stones(s, per=.55):
        """Scree and fallen blocks, thick under the walls, none on the way."""
        r, A = s.rng, s.A; C = r.uniform(s.lo[[0, 2]], s.hi[[0, 2]], (int((s.hi - s.lo)[[0, 2]].prod() * per), 2)); P = np.array([[x, F.floor_at(A[0], x, z) + 1., z] for x, z in C]); q = F.about(P, *A); bare = q[:, 1]
        clump = np.array([F.vn(x * .16, 1., z * .16, 90) for x, z in C]); wall = np.clip((bare + 7) / 6, 0, 1); keep = (bare < 1.5) & (q[:, 3] > 4.8) & (P[:, 2] < -300) & (r.random(len(C)) < wall ** 1.6 * np.clip(.25 + 1.3 * clump, 0, 1) + .02)
        size = np.clip(.12 * r.random(len(C)) ** -.6, .11, 1.5); size = np.where(q[:, 0] < size * 1.5 + .3, 0, size); keep &= size > 0
        C, size = C[keep], size[keep]; y = s.ground(C); steep = np.ptp([s.ground(C + [dx, dz]) for dx, dz in ((.35, 0), (-.35, 0), (0, .35), (0, -.35))], axis=0)      # (nothing lies still on a wall: it seemed to float there)
        for (x, z), z0, yy, st in zip(C, size, y, steep):
            if np.isnan(yy) or layout.dry(A[7], x, z) < 1.2: continue
            P, T = boulder(r, z0, 3 if z0 > .7 else 2 if z0 > .26 else 1)
            if not st < .75: continue
            P += [x, yy + z0 * .12, z]; s.parts.append(Part(P, T, flow=.0, wet=.1 + .3 * r.random()))
            if z0 > .55: Q, U = BALLS[1]; i = np.argmax(Q @ (P - [x, yy + z0 * .12, z]).T, 1); s.solid.append((P[i], U))

    def teeth(s, per=.10):
        """Thin dripstone in families under every roof."""
        r, A = s.rng, s.A; n = int((s.hi - s.lo)[[0, 2]].prod() * per / 4); C = r.uniform(s.lo[[0, 2]], s.hi[[0, 2]], (n, 2)); C = np.vstack([C + r.normal(size=C.shape) * .9 for _ in range(5)])
        P = np.array([[x, F.floor_at(A[0], x, z) + 2.4, z] for x, z in C]); q = F.about(P, *A); ok = (q[:, 1] < -.5) & (q[:, 3] > 5) & (P[:, 2] < -305); P = P[ok]; y = F.drop(P, .3, *A)
        for (x, y0, z), t in zip(P, y):
            if np.isnan(t) or t - y0 < 1.5 or t > 60: continue
            ln = min((t - y0) * r.uniform(.12, .4), r.uniform(.5, 3.4)); r0 = ln * r.uniform(.05, .10) + .03; s.spike(x, t + .25, z, ln + .25, r0, -1)
        E = np.array([h[:3] for h in A[6]]).reshape(-1, 3)

    def spike(s, x, y, z, ln, r0, way):
        r = s.rng; n = 6; seg = 6; t = np.linspace(0, 1, n) ** .8; bend = r.normal(size=2) * .03 * ln; ph = r.random() * 6
        R = [((x + bend[0] * u * u, y + way * ln * u, z + bend[1] * u * u), r0 * ((1 - u) ** .8 * (1 + 1.1 * math.exp(-u * 6)) + .03) * (1 + .12 * math.sin(u * 9 + ph))) for u in t]; P, T = lathe(R, seg)
        a = np.tile(np.arange(seg), n); c = np.repeat([q[0] for q in R], seg, 0); P = c + (P - c) * (1 + .12 * np.sin(a * 2.7 + ph))[:, None]
        if way < 0: T = T[:, ::-1]
        s.parts.append(Part(P, T, flow=1., wet=.8))

    def fangs(s, L):
        """The great teeth of the mouth: tapering, bent, fluted like dripstone, worn and chipped."""
        for i, f in enumerate(L):
            o, d, bend = (np.array(f[k]) for k in ('base', 'dir', 'bend')); ln, r0 = f['length'], f['r0']
            if not s.inside(o[0], o[2]): continue
            u = np.cross(d, [0, 0, 1.]); u /= np.linalg.norm(u); v = np.cross(u, d); seg = int(np.clip(r0 * 34, 16, 44)); n = int(np.clip(ln * 6, 16, 52)); o = o - d * r0 * 1.2; a = np.arange(seg) / seg * 2 * math.pi; R = []
            for t in np.linspace(0, 1, n):
                r = r0 * ((1 - t) ** .95 * (1 + 1.3 * math.exp(-t * 6)) + .025); c = o + d * (ln + r0 * 1.2) * t + bend * t * t * ln * .25 + (u * F.vn(t * 3, i, 0., 63) + v * F.vn(t * 3, i, 5., 64)) * r0 * .5 * t
                w = 1 + .10 * np.sin(a * f['flutes'] + f['ph'] + t * 3) + .05 * math.sin(t * ln * 2.6 + f['ph']); p = c + ((np.cos(a) * w)[:, None] * u + (np.sin(a) * w)[:, None] * v) * r
                R.append(p + (p - c) * np.array([.55 * F.fbm(*(q * 1.1), 65, 4) for q in p])[:, None])
            P = np.vstack(R + [o[None], (o + d * (ln + r0 * 1.2) + bend * ln * .25)[None]]); T = []
            for j in range(n - 1):
                for k in range(seg): p, q = j * seg + k, j * seg + (k + 1) % seg; T += [(p, q, p + seg), (q, q + seg, p + seg)]
            T += [(n * seg + 1, (n - 1) * seg + k, (n - 1) * seg + (k + 1) % seg) for k in range(seg)]; T = np.array(T)
            e = P[T[seg, 1]] - P[T[seg, 0]]; g = P[T[seg, 2]] - P[T[seg, 0]]
            if np.cross(e, g) @ (P[T[seg]].mean(0) - R[0].mean(0)) < 0: T = T[:, ::-1]
            s.parts.append(Part(P, T, flow=.45 + .25 * math.sin(i * 2.4), wet=.35))
            if d[1] > .8 and ln > 1.8 and o[1] < 2: s.solid.append(tube([o + d * (ln * t) for t in (.0, .4, .75)], [r0 * 1.7, r0 * .7, r0 * .3], 7))

    def lanterns(s, L):
        for x, z, deg, lit in L:
            if not s.inside(x, z): continue
            r = s.rng; y = s.ground([(x, z)])[0]; assert not np.isnan(y), ('lantern in the rock', x, z); a = math.radians(deg); d = np.array([math.cos(a), 0, math.sin(a)]); o = np.array([x, y, z]); lean = d * -.10 + r.normal(size=3) * [.05, 0, .05]; h = 2.55
            post = [o + [0, -.2, 0], o + lean * .4 + [0, .9, 0], o + lean * .7 + [0, 1.7, 0], o + lean + [0, h, 0]]; P, T = tube(post, [.085, .075, .07, .055], 8, .10, int(x * 7) & 255); s.parts.append(Part(P, T, layer=6, tint=(.8, .78, .75))); s.solid.append(tube(post, .16, 5))
            arm = [o + lean * .85 + [0, 2.18, 0], o + lean + d * .3 + [0, 2.4, 0], o + lean + d * .62 + [0, 2.46, 0]]; P, T = tube(arm, [.045, .04, .03], 7, .08); s.parts.append(Part(P, T, layer=6, tint=(.8, .78, .75)))
            c = arm[-1] + [0, -.42, 0]; s.wire(arm[-1] + [0, .03, 0], c + [0, .24, 0], .008)
            for sx in (-1, 1):
                for sz in (-1, 1): s.wire(c + [sx * .085, -.17, sz * .085], c + [sx * .085, .15, sz * .085], .010)
            for q, w in ((-.18, .105), (.15, .105)): P, T = box(c + [0, q, 0], (w, .013, w)); s.parts.append(Part(P, T, normal(T, P), layer=7))
            P, T = lathe([(c + [0, .16, 0], .15), (c + [0, .22, 0], .09), (c + [0, .27, 0], .025), (c + [0, .29, 0], .001)], 8); s.parts.append(Part(P, T, layer=7))
            P, T = BALLS[2]
            if lit: s.parts.append(Part(P * [.035, .06, .035] + c + [0, -.07, 0], T, layer=7, tint=(1., .62, .25), emit=1.)); s.lamps.append(dict(kind='lamp', p=c.tolist(), c=(1., .62, .30), e=700., r=.06)); s.flames.append(c.tolist())
            for _ in range(9): b = r.random() * 6.3; q = r.uniform(.10, .3); z0 = r.uniform(.09, .2); P, T = boulder(r, z0, 2); s.parts.append(Part(P + o + [math.cos(b) * q, z0 * .3 + r.random() * .12, math.sin(b) * q], T))

    def candles(s, doors):
        """Stubs somebody burnt before the gates, on one side or both: what little light the old names get."""
        r = np.random.default_rng(31)
        for i, d in enumerate(doors):
            q, o = np.array(d['p'], float), np.array(d['out'], float); side = np.array([o[2], 0, -o[0]]); first = [-1, 1][i % 2]
            for sx in (first, -first)[:1 if i % 3 == 2 else 2] + (first * 2,):      # (the last in the passage: it has depth, and its floor and walls show)
                deep = abs(sx) > 1; c = q + (side * sx * .5 * r.uniform(1.5, 1.7) - o * r.uniform(3.4, 4.4) if deep else side * sx * r.uniform(3.2, 3.7) + o * r.uniform(.70, .95)); tops = []
                if not s.inside(c[0], c[2]): continue
                for _ in range(int(r.integers(5, 10))):
                    x, z = c[0] + r.normal() * .17, c[2] + r.normal() * .17; y = s.ground([(x, z)])[0]
                    if np.isnan(y): continue
                    h, w = .06 + .32 * r.random() ** 1.5, r.uniform(.038, .075); b = r.normal(size=2) * .012; n = 11; f = np.array([x, y - .03, z])
                    P, T = lathe([(f, w * 2.9), (f + [0, .034, 0], w * 2.2), (f + [b[0], .055, b[1]], w * 1.35), (f + [b[0], h * .55, b[1]], w * 1.02), (f + [b[0], h * .88, b[1]], w * .94), (f + [b[0], h, b[1]], w * .80), (f + [b[0], h - .02, b[1]], w * .5), (f + [b[0], h - .025, b[1]], 1e-4)], n)      # run down and spread at the foot
                    run = np.repeat(r.normal(size=(1, n, 1)), 8, 0) * np.array([.45, .34, .30, .20, .12, .10, 0, 0])[:, None, None]; P = (P.reshape(8, n, 3) + (P.reshape(8, n, 3) - P.reshape(8, n, 3).mean(1, keepdims=True)) * run * [1, 0, 1]).reshape(-1, 3); P[5 * n:6 * n, 1] += r.normal(size=n) * .010; lit = r.random() < .6 or not tops; s.parts.append(Part(P, T, layer=2, tint=np.array([.86, .76, .60]) * r.uniform(.80, 1.), emit=np.repeat([0, .0, .0, .07, .20, .34, .34, .34], n) * lit))
                    if lit: t = f + [b[0], h + .022, b[1]]; tops.append(t); P, T = BALLS[1]; s.parts.append(Part(P * [.013, .042, .013] + t + [0, .012, 0], T, layer=7, tint=(1., .60, .22), emit=.62))
                if tops: m = np.mean(tops, 0); s.lamps.append(dict(kind='lamp', p=(m + o * .15 + [0, .30, 0]).tolist(), c=(1., .62, .30), e=300. if deep else 520., r=.12)); s.flames.append(m.tolist())
            # one more burns where the passage bends away, low behind the corner: so the way goes on, and isn't a black wall
            bend = [-1, 1][(i * 5 // 2) % 2]; c = q - o * 8.0 + side * bend * 3.0; y = s.ground([(c[0], c[2])])[0]
            if s.inside(c[0], c[2]) and not np.isnan(y): s.lamps.append(dict(kind='lamp', p=[c[0], y + .9, c[2]], c=(1., .58, .26), e=150., r=.16))

    def rubble(s, doors):
        """What has come off the gates in all that time: chips and lumps heaped against their feet, thinning out to the way."""
        r = np.random.default_rng(47)
        for d in doors:
            q, o = np.array(d['p'], float), np.array(d['out'], float); side = np.array([o[2], 0, -o[0]])
            for sx in (-1, 1):
                heaps = r.uniform(2.35, 4.3, 3)
                for k in range(104):
                    if k < 34: u, w, z0 = heaps[k % 3] + r.normal() * .38, .25 + abs(r.normal()) * .50, min(.05 + .05 * r.random() ** -.55, .40)
                    else: u, w, z0 = 2.24 - abs(r.normal()) * .30, -abs(r.uniform(-.2, 1) * 6.5), min(.035 + .040 * r.random() ** -.6, .30)      # along the foot of the passage
                    x, _, z = q + side * sx * u + o * w
                    if not s.inside(x, z): continue
                    y = s.ground([(x, z)])[0]
                    if np.isnan(y) or y > q[1] + 1.2: continue
                    P, T = boulder(r, z0, 2 if z0 > .22 else 1 if z0 > .075 else 0); s.parts.append(Part(P + [x, y - z0 * .16, z], T, flow=.0, wet=.15 + .3 * r.random()))
                for n_ in range(int(r.integers(2, 5)) + 4):      # blocks of the arch itself, long since down and half in the ground
                    u, w, z0 = r.uniform(2.75, 4.5), r.uniform(.35, .95), r.uniform(.26, .50) * (1.5 if doors.index(d) % 4 == 1 else 1)
                    if n_ < 4: u, w, z0 = r.uniform(4.5, 6.1), r.uniform(.15, .75), r.uniform(.24, .55)      # and where the worked face sinks into the ground
                    x, _, z = q + side * sx * u + o * w
                    if not s.inside(x, z): continue
                    y = s.ground([(x, z)])[0]
                    if np.isnan(y) or y > q[1] + 1.2: continue
                    P, T = boulder(r, z0, 2); P = P + [x, y - z0 * .22, z]; s.parts.append(Part(P, T, flow=.0, wet=.2 + .2 * r.random())); s.solid.append((P[:12], BALLS[0][1]))

    def wire(s, a, b, r): P, T = tube([a, (np.array(a) + b) / 2, b], r, 5); s.parts.append(Part(P, T, layer=7))

    def fungus(s, L):
        """Where the mushrooms stand (s.fungi, for tools/cave/mushroom.gd's mesh); the parts here are rough stand-ins."""
        r = s.rng
        for x, z, n, wide, col in L:
            if not s.inside(x, z): continue
            off = r.normal(size=(n, 2)) * wide * .6; y = s.ground(off + [x, z]); top = []; at = []; r2 = np.random.default_rng(abs(int(x * 31 + z * 17)))
            for (dx, dz), yy in zip(off, y):
                if np.isnan(yy) or layout.dry(s.A[7], x + dx, z + dz) < 1.1 or F.path_near(x + dx, z + dz, s.A[8]) < .25: continue
                h = .10 + .5 * r.random() ** 2.2; w = h * r.uniform(.34, .5); seg = 9 if h > .25 else 6; b = r.normal(size=2) * .18 * h; o = np.array([x + dx, yy - .03, z + dz]); tip = o + [b[0], h, b[1]]; top.append(tip)
                P, T = tube([o, o + [b[0] * .3, h * .5, b[1] * .3], tip], [w * .20, w * .13, w * .12], 5); s.parts.append(Part(P, T, layer=2, tint=(.9, 1., .95), emit=.10, stand_in=True)); at.append([*o, h, w, *b, r2.uniform(.75, 1.)])
                prof = [(.74, .0), (.62, .45), (.30, .85), (-.06, 1.), (-.12, .93), (.05, .1)]; P, T = lathe([(tip + [0, w * a, 0], max(w * q, 1e-4)) for a, q in prof], seg)
                e = np.repeat([.34, .37, .5, .8, 1., .7], seg); s.parts.append(Part(P, T, layer=2, tint=np.array(col) * .9 + .1, emit=e * r.uniform(.7, 1.), stand_in=True))
            if top: c = np.mean(top, 0); s.fungi.append(dict(c=list(col), at=[[round(float(v), 4) for v in q] for q in at])); s.lamps.append(dict(kind='glow', p=(c + [0, .45, 0]).tolist(), c=col, e=14. * n, r=.5))


    def crystals(s, L):
        """Prisms bursting from one root, lit from inside, brightest at the tips."""
        r = s.rng
        for x, z, size, n, col in L:
            if not s.inside(x, z): continue
            y = s.ground([(x, z)])[0]
            if np.isnan(y): print('crystal in the rock', x, z); continue
            col = np.array(col); root = np.array([x, y - .25, z]); tips = []
            for k in range(n):
                t = k / n; a = r.random() * 6.3; tilt = .12 + 1.0 * t * r.uniform(.7, 1.1); d = np.array([math.cos(a) * math.sin(tilt), math.cos(tilt), math.sin(a) * math.sin(tilt)]); h = size * (1 - .65 * t) * r.uniform(.75, 1.1); w = h * r.uniform(.10, .16); o = root + np.array([math.cos(a), 0, math.sin(a)]) * size * .22 * t
                u = np.cross(d, [0, 0, 1.]); u /= np.linalg.norm(u); v = np.cross(d, u); g = np.arange(6) / 6 * 2 * math.pi + r.random(); f = 1 + r.normal(size=6) * .13; e = (np.cos(g) * f)[:, None] * u + (np.sin(g) * f)[:, None] * v
                A_, B_ = o + e * w * .8, o + d * h * .80 + e * w + np.outer(r.normal(size=6) * w * .25, d); tip = o + d * h + e[0] * w * .3; tips.append(tip); P, T, E = [], [], []
                for i in range(6):
                    j = (i + 1) % 6; m = len(P); P += [A_[i], A_[j], B_[j], B_[i], B_[i], B_[j], tip]; T += [(m, m + 2, m + 1), (m, m + 3, m + 2), (m + 4, m + 6, m + 5)]; q = r.uniform(.8, 1.15); E += [.30 * q, .30 * q, .62 * q, .62 * q, .60 * q, .60 * q, .95 * q]
                P, T = np.array(P), np.array(T); f0 = np.cross(P[T[0, 1]] - P[T[0, 0]], P[T[0, 2]] - P[T[0, 0]])
                if f0 @ (P[T[0]].mean(0) - o - d * h * .4) < 0: T = T[:, ::-1]
                s.parts.append(Part(P, T, layer=2, tint=col * .85 + .15, emit=np.array(E)))
                if h > 1.2: s.solid.append((P, T))
            c = np.mean(tips, 0); s.lamps.append(dict(kind='glow', p=(c + [0, .3, 0]).tolist(), c=col.tolist(), e=(260. if col[0] > .9 else 520.) * size, r=.7))


def normal(T, P): return normals(P, T)
