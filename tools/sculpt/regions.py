"""Great forms of rock and ice for the four new regions at the rim (scripts/beyond/rim/rim_regions.gd):
red desert, tundra, black headlands, the Cinder Horn. Into models/beyond/rim_<name>.res.

  bash tools/sculpt/bake_monuments.sh --regions [names]

Unlike the other sculpts these are in metres. Each reaches well under y = 0, so it can stand on a slope.
"""
import sys
from monuments import *

ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def smin(a, b, k): g = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - g * g * k * .25


def beds(y, seed, thick):
    """Layers of harder and softer stone, -1..1 by height, with sharp steps between them."""
    v = np.random.default_rng(seed).uniform(-1, 1, 256); c = y / thick + 40; i = np.floor(c).astype(int) % 256
    s = ss(.80, 1., c - np.floor(c)); return v[i] * (1 - s) + v[(i + 1) % 256] * s


def weather(ax, Y, seed, bed=1.6, thick=5., gully=3., grain=.5, wander=2.):
    """What wind and frost do to layered rock: ledges, upright gullies, joints, chips."""
    big = noise(ax, .030, seed, 2); y = Y + big * wander
    g = np.abs(noise(ax, .11, seed + 1, 2, (1, .13, 1))); j = np.abs(noise(ax, .22, seed + 2, 2, (1, .3, 1)))
    ledge = beds(y, seed, thick) * .65 + beds(y, seed + 5, thick * .31) * .35
    return -ledge * bed * (.55 + .45 * np.clip(noise(ax, .05, seed + 3, 1) + .6, 0, 1)) + np.clip(.34 - g, 0, .34) * gully * 2.4 \
        + np.clip(.12 - j, 0, .12) * grain * 9 + noise(ax, .35, seed + 4, 3) * grain


def butte(seed, R, H, long=1., talus=.36, tiers=1, h=1.):
    """A table of rock: sheer beds over a skirt of rubble."""
    out = H * (talus + .28) * 1.35 + 8; W = R * long + out; D = R + out
    ax, (X, Y, Z) = grid((-W, -H * .28, -D), (W, H * 1.12, D), h)
    turn = noise(ax, .9 / R, seed + 20, 2, (1, .05, 1)); r = np.hypot(X / long, Z) * (1 + .30 * turn)
    t = Y / H; step = sum(ss(a - .015, a + .015, t) for a in np.linspace(talus, 1, tiers + 1)[1:-1]) * R * .20
    edge = R - step - np.clip(t - talus, 0, 1) * H * .05 + np.clip(talus - t, 0, 2) * H * 1.30
    cliff = ss(talus - .06, talus + .06, t)
    rub = np.abs(noise(ax, .16, seed + 9, 2)) * 1.6 + np.abs(noise(ax, .05, seed + 8, 2, (1, .3, 1))) * 5
    F = (r - edge) * .8 + weather(ax, Y, seed, 1.9 * R / 40 + .5, H * .085, 2.2 + R / 14) * cliff + (rub - 2.) * (1 - cliff)
    top = H * (1 + .030 * noise(ax, .06, seed + 6, 2)) + noise(ax, .22, seed + 7, 2) * .7 - beds(X * .5 + Z * .3, seed + 4, 9.) * H * .03
    return solid(np.maximum(F, (Y - top) * .8), ax_lo(ax), h)


def ax_lo(ax): return (ax[0][0], ax[1][0], ax[2][0])


def sisters():
    """Four pillars left standing of one table."""
    h = .8; ax, (X, Y, Z) = grid((-42, -16, -30), (42, 66, 30), h); F = np.full(X.shape, 50.)
    for k, (x, z, r, H) in enumerate([(-20, 3, 6.5, 47), (-4, -5, 7.5, 61), (11, 3, 5.4, 41), (23, -3, 4.4, 24)]):
        lean = noise(ax, .03, 60 + k, 1) * 2; q = np.hypot(X - x + lean, Z - z) * (1 + .22 * noise(ax, .10, 70 + k, 2, (1, .1, 1)))
        t = Y / H; e = r * (1 - .28 * ss(.55, .80, t) + .30 * ss(.84, .88, t)) + np.clip(.30 - t, 0, 2) * H * .55
        F = smin(F, np.maximum(q - e, (Y - H + noise(ax, .2, 80 + k, 2)) * .8), 2.)
    return solid(F * .85 + weather(ax, Y, 31, 1.15, 4.2, 1.5, .4), ax_lo(ax), h)


def fin(seed=5, L=62, H=44):
    """A wall of stone with a window worn through it."""
    h = .85; ax, (X, Y, Z) = grid((-L - 14, -14, -24), (L + 14, H * 1.25, 24), h)
    mid = noise(ax, .018, seed, 1, (1, .1, 0)) * 9; u = X / L
    crest = H * (.62 + .38 * np.cos(u * 1.25 - .15)) * (1 + .10 * noise(ax, .06, seed + 1, 2, (1, 0, 0))) - 9 * ss(.45, 1, np.abs(u))
    thick = 5.4 + np.clip(9 - Y, 0, 30) * .85 + 1.6 * noise(ax, .05, seed + 2, 1)
    F = np.maximum(np.abs(Z - mid) - thick, np.abs(X) - L); F = np.maximum(F, (Y - crest) * .7)
    hole = (np.sqrt(((X + 15) / 19) ** 2 + ((Y - 11) / 17.5) ** 2) - 1) * 15 + noise(ax, .09, seed + 3, 2) * 1.6
    small = (np.sqrt(((X - 29) / 6.5) ** 2 + ((Y - 17) / 5.) ** 2) - 1) * 5 + noise(ax, .12, seed + 4, 2)
    F = np.maximum(F, -np.minimum(hole, small))
    return solid(F * .85 + weather(ax, Y, seed, 1.25, 4.6, 2., .45), ax_lo(ax), h)


def shards(items, lo, hi, h, seed, sides=6, sharp=.5, k=.6, relief=None):
    """Leaning blades and blocks: [x, z, yaw, lean out, half width, half thickness, height, tip 0..1]."""
    ax, (X, Y, Z) = grid(lo, hi, h); F = np.full(X.shape, 60.); g = np.random.default_rng(seed)
    for x, z, yaw, lean, w, d, H, tip in items:
        c, s = np.cos(yaw), np.sin(yaw); px, pz = X - x, Z - z; a = px * c + pz * s; b = -px * s + pz * c
        cl, sl = np.cos(lean), np.sin(lean); up = Y * cl + a * sl; a = a * cl - Y * sl
        t = np.clip(up / H, -.6, 1.2); w_ = w * (1 - (1 - tip) * np.clip(t, 0, 1) ** 1.2); d_ = d * (1 - (1 - tip) * np.clip(t, 0, 1) ** 1.6)
        q = np.maximum(np.abs(a) - w_, np.abs(b) - d_)
        for i in range(sides):
            an = g.uniform(0, 2 * np.pi); r = abs(np.cos(an)) * w_ + abs(np.sin(an)) * d_
            q = np.maximum(q, a * np.cos(an) + b * np.sin(an) + (up - H * .5) * g.uniform(-.02, .10) - r * g.uniform(.74, .95))
        for i in range(2): q = np.maximum(q, (up - H * g.uniform(.86, 1)) * .8 + a * g.uniform(-sharp, sharp) + b * g.uniform(-sharp, sharp))
        F = smin(F, q, k)
    F = np.maximum(F, lo[1] + 1 - Y)
    if relief is not None: F = F + relief(ax, X, Y, Z)
    return solid(F, ax_lo(ax), h, .6)


def ring(seed, n, R, lean, w, d, H, tip, squash=1., spread=.35):
    g = np.random.default_rng(seed); out = []
    for i in range(n):
        an = 2 * np.pi * i / n + g.uniform(-spread, spread); r = R * np.sqrt(g.uniform(.05, 1)); f = 1 - .55 * (r / R) ** 1.5
        out.append((np.cos(an) * r, np.sin(an) * r * squash, an, lean * r / R * g.uniform(.5, 1.3), w * g.uniform(.65, 1.25), d * g.uniform(.65, 1.25), H * f * g.uniform(.7, 1.1), tip * g.uniform(.4, 1.3)))
    return out


def lump(g, at, turn, half, H, tip, cuts=5, chips=6, flat=1.):
    """One block of ice: flat broken faces that meet in thin bevelled edges. at = middle of its foot, turn = 3x3."""
    from scipy.spatial import HalfspaceIntersection, ConvexHull
    w, d = half; pl = [(A(n), o) for n, o in (((1, 0, 0), w), ((-1, 0, 0), w), ((0, 0, 1), d), ((0, 0, -1), d), ((0, -1, 0), 0.))]
    def side(a, r, up): n = A((np.cos(a), up, np.sin(a))); pl.append((n / np.linalg.norm(n), (r + up * H * .5) / np.linalg.norm(n)))
    for a in (0, .5, 1, 1.5): side(a * np.pi, (w, d)[int(a * 2) % 2], (1 - tip) * (w, d)[int(a * 2) % 2] / H)
    for _ in range(cuts): a = g.uniform(0, 6.283); side(a, (abs(np.cos(a)) * w + abs(np.sin(a)) * d) * g.uniform(.72, .94), g.uniform(-.03, .12))
    for _ in range(2): n = A((g.uniform(-.5, .5) * flat, 1, g.uniform(-.5, .5) * flat)); pl.append((n / np.linalg.norm(n), H * (1 - g.uniform(.03, .16) * flat) / np.linalg.norm(n)))
    hull = lambda: ConvexHull(HalfspaceIntersection(A([[*n, -o] for n, o in pl]), A((0, H * .35, 0))).intersections)
    for _ in range(chips):                           # corners knocked off
        P = hull().points; p = P[g.integers(len(P))]; n = p - A((0, H * .5, 0)) * A((1, g.uniform(.6, 1), 1)); n = n / A((w, H * .5, d)) + g.normal(0, .25, 3); n /= np.linalg.norm(n)
        o = (P @ n).max() - g.uniform(.12, .5) * min(w, d)
        if o - n[1] * H * .35 > .3 * min(w, d): pl.append((n, o))
    h = hull(); E = {}
    for t, nb in enumerate(h.neighbors):             # a thin bevel on every sharp edge
        for k, u in enumerate(nb):
            if u > t and h.equations[t, :3] @ h.equations[u, :3] < .93:
                v = np.delete(h.simplices[t], k); n = h.equations[t, :3] + h.equations[u, :3]; n /= np.linalg.norm(n); E[tuple(n.round(2))] = (n, float((h.points[v] @ n).max()) - .022 * min(w, d) - .03)
    pl += list(E.values()); h = hull(); T = h.points[h.simplices]; N = np.repeat(h.equations[:, None, :3], 3, 1)
    big = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) > 1e-5; T, N = T[big].reshape(-1, 3), N[big].reshape(-1, 3)
    return T @ turn.T + at, N @ turn.T


def turned(yaw, lean, side=0.):
    c, s = np.cos(yaw), np.sin(yaw); a, b = np.cos(lean), np.sin(lean); e, f = np.cos(side), np.sin(side)
    return A([[c, 0, s], [0, 1, 0], [-s, 0, c]]) @ A([[a, b, 0], [-b, a, 0], [0, 0, 1]]) @ A([[1, 0, 0], [0, e, -f], [0, f, e]])


def ice(seed, items, lumps=()):
    """Columns [x, z, yaw, lean, half width, half thickness, height, tip], each snapped across into pieces that have slid a little; and loose lumps."""
    g = np.random.default_rng(seed); out = []
    for x, z, yaw, lean, w, d, H, tip in items:
        M = turned(yaw, lean, g.uniform(-.08, .08)); y = -11.; k = 0; full = H + 11
        while y < H - 1.5:
            tall = min(g.uniform(.28, .55) * full, H - y); tall = H - y if H - y - tall < 3 else tall; f = 1 - (1 - tip) * max(y, 0) / H
            slip = A((g.normal() * .07 * w, 0, g.normal() * .10 * d)) * (k > 0)
            out.append(lump(g, A((x, 0, z)) + M @ (A((0, y - 2.2 * (k > 0), 0)) + slip), M @ turned(g.normal() * .09 * (k > 0), g.normal() * .03), (w * f * g.uniform(.9, 1.04), d * f * g.uniform(.9, 1.04)), tall + 2.2 * (k > 0), .62 + .3 * tip if y + tall > H - 1 else .95, flat=1. if y + tall > H - 1 else .15))
            y += tall; k += 1
    for at, M, half, H in lumps: out.append(lump(g, A(at), M, half, H, .8, 4, 5))
    V = np.concatenate([a for a, _ in out]); N = np.concatenate([b for _, b in out])
    ax = np.linalg.norm(V[:, [0, 2]], axis=1); open_ = np.clip(.35 + .5 * ss(-2, 16, V[:, 1]) + .15 * N[:, 1] + g.uniform(-.12, .12, len(V) // 3).repeat(3), 0, 1)
    return V, N, np.arange(len(V)).reshape(-1, 3), open_


def fallen(g, n, X, Z, big):
    return [((g.uniform(*X), g.uniform(-1.4, -.2), g.uniform(*Z)), turned(g.uniform(0, 6.28), g.uniform(-.6, .6), g.uniform(-.5, .5)), (g.uniform(.5, 1) * big, g.uniform(.4, .9) * big), g.uniform(1., 2.2) * big) for _ in range(n)]


def seracs(): return ice(4, ring(4, 13, 21, .42, 6.2, 4.4, 31, .45, .62), fallen(np.random.default_rng(6), 16, (-27, 27), (-17, 17), 2.2))


def ice_wall():
    """The broken front of a glacier: blocks shoulder to shoulder, some fallen forward."""
    g = np.random.default_rng(12); it = []
    for i in range(15):
        x = -56 + 8 * i + g.uniform(-2, 2); H = 30 - 14 * abs(i - 6.5) / 7 + g.uniform(-6, 5)
        it.append((x, g.uniform(-3, 3) + 5, g.uniform(-.25, .25), g.uniform(-.10, .10), 5.4, 8 + g.uniform(-2, 3), H, .82))
        if i % 2: it.append((x + g.uniform(-3, 3), -5 + g.uniform(-2, 1), g.uniform(-.4, .4), g.uniform(-.2, .2), 3., 3., H * g.uniform(.35, .7), .7))
    for i in range(8): it.append((g.uniform(-48, 48), g.uniform(-16, -9), g.uniform(0, 3), g.uniform(.3, .9), 3.6, 3., g.uniform(6, 13), .7))
    return ice(12, it, fallen(g, 26, (-56, 56), (-21, -7), 2.4))


def ice_arch():
    """What is left of a glacier's mouth: great blocks that still hold each other up."""
    g = np.random.default_rng(41); L = []
    for k in range(15):
        a = np.pi * (k - .5) / 13; t = 4.6 + 1.3 * np.cos(2 * a) + g.uniform(-.5, .7)
        M = turned(g.normal() * .10, np.pi / 2 - a + g.normal() * .06, g.normal() * .06)
        L.append((A((2 + np.cos(a) * 21 * 1.18, -3 + np.sin(a) * 21, g.normal() * .7)) - M @ A((0, 4.2, 0)), M @ turned(np.pi / 2 * (k % 2), 0), (t, t), 8.4))
    legs = [(-23, 0, .3, .05, 7, 6.5, 11, .7), (27, 1, 1.2, -.04, 6, 6, 8, .7)]
    L = [((p), M @ turned(0, 0), h, H) for p, M, h, H in L]
    return ice(41, legs, L + fallen(g, 12, (-28, 32), (-12, 12), 1.9))


def nunatak():
    """A dark peak the ice has never covered."""
    it = [(0, 0, .4, .10, 17, 12, 74, .10), (15, 5, .9, .20, 12, 9, 52, .12), (-17, 3, 3.4, .16, 13, 9, 47, .12), (4, -13, 4.7, .18, 11, 9, 38, .12), (27, 8, .3, .30, 9, 8, 29, .15), (-29, 6, 3.0, .28, 9, 8, 25, .2), (-6, 14, 1.8, .24, 11, 8, 30, .15)]
    def rel(ax, X, Y, Z):
        f = np.abs(noise(ax, .10, 21, 2, (1, .22, 1))); g = np.abs(noise(ax, .24, 25, 2, (1, .35, 1))); y = Y + X * .35 + Z * .1
        return np.clip(.45 - f, 0, .45) * 12 + np.clip(.3 - g, 0, .3) * 5 - beds(y, 22, 5.2) * 1.5 + noise(ax, .28, 23, 3) * .8 - np.clip(10 - Y, 0, 30) * .55 - 1.6
    return shards(it, (-58, -20, -46), (58, 80, 46), .95, 2, 9, .5, .8, rel)


def columns(seed, foot, tall, lo, hi, h=.42, size=3., cut=None):
    """Basalt cooled into upright pillars. foot(x, z) < 0 inside; tall(x, z, dice) = where a pillar broke off."""
    from scipy.spatial import cKDTree
    g = np.random.default_rng(seed); n = int(max(hi[0] - lo[0], hi[2] - lo[2]) / size) + 4; P = []
    for i in range(-n, n):
        for k in range(-n, n): P.append(((i + .5 * (k % 2)) * size + g.normal() * size * .13, k * size * .866 + g.normal() * size * .13))
    P = A(P); ax, _ = None, None; ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]
    GX, GZ = np.meshgrid(ax[0], ax[2], indexing='ij'); d, ix = cKDTree(P).query(np.stack([GX, GZ], -1), 2)
    edge = (d[..., 1] - d[..., 0]) * .5; c = P[ix[..., 0]]; dice = g.uniform(0, 1, len(P))[ix[..., 0]]
    top = np.where(foot(c[..., 0], c[..., 1]) < 0, tall(c[..., 0], c[..., 1], dice), -99)
    X, Y, Z = np.meshgrid(*ax, indexing='ij'); E = edge[:, None, :]; T = top[:, None, :]; J = dice[:, None, :]
    joint = np.mod(Y / 4.6 + J * 7, 1); in_ = ((Y < T - np.clip(.5 - E, 0, 1) * .8) & (E > .20 + .30 * (joint < .09))).astype('f4')
    if cut is not None: in_ *= cut(X, Y, Z, J) > 0
    F = .5 - nd.gaussian_filter(in_, 1.15); return solid(F * h * 4, ax_lo(ax), h, .5)


def colonnade():
    foot = lambda x, z: np.abs(z - 7 * np.sin(x * .05)) - 9.5 * np.sqrt(np.clip(1 - (x / 37) ** 2, 0, 1))
    tall = lambda x, z, r: 27 - 17 * (np.abs(x + 5) / 38) ** 1.7 + 5 * (r - .5) * 2 * (r > .35) - 14 * (r > .86) - np.clip(-(z - 7 * np.sin(x * .05)) - 1, 0, 9) * 2.6
    return columns(3, foot, tall, (-41, -9, -21), (41, 34, 21), .46)


def buttress():
    """Pillars laid bare in a steep wall: they climb it in broken steps and go back into it at both ends. The wall falls 1.6 m a metre towards +z; the origin lies on it."""
    foot = lambda x, z: np.maximum(z - 11 - 4 * np.sin(x * .23 + 1) - 2.5 * np.sin(x * .61), np.abs(x) - 31)
    tall = lambda x, z, r: 9.5 + 3.5 * np.sin(x * .19) - 1.6 * z - 15 * (np.abs(x) / 31) ** 2.5 + 9 * (np.round(r * 4) / 4 - .5) - 9 * (r > .84)
    # (the bake turns z round)
    return columns(14, lambda x, z: foot(x, -z), lambda x, z, r: tall(x, -z, r), (-34, -34, -21), (34, 48, 14), .5, 3.3)


def sea_gate():
    """Pillars that kept their roof: a black arch."""
    foot = lambda x, z: np.maximum(np.abs(z + 3 * np.sin(x * .07)) - 7.5, np.abs(x) - 29)
    tall = lambda x, z, r: 30 + 4 * np.cos(x * .09) + 5 * (r - .5) - 20 * ss(17, 30, np.abs(x - 2)) - 4 * (np.abs(z) > 4.5) * (r > .4)
    cut = lambda X, Y, Z, J: (np.sqrt(((X + 1) / 12.5) ** 2 + (np.clip(Y, 0, 99) / 21.) ** 2) - 1) * 12 + (J - .5) * 5
    return columns(8, foot, tall, (-33, -9, -14), (33, 38, 14), .42, 2.8, cut)


def fang():
    """A hooked horn of black rock."""
    h = .8; ax, (X, Y, Z) = grid((-24, -16, -20), (42, 78, 20), h); F = np.full(X.shape, 50.)
    def horn(pts, F):
        q = spline(pts, 40)
        for a, b in zip(q[:-1], q[1:]):
            v = b[:3] - a[:3]; t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / (v @ v), 0, 1)
            F = np.minimum(F, np.sqrt((X - a[0] - t * v[0]) ** 2 + (Y - a[1] - t * v[1]) ** 2 + ((Z - a[2] - t * v[2]) * 1.25) ** 2) - (a[3] + (b[3] - a[3]) * t))
        return F
    F = horn([(0, -18, 0, 19), (-3, 4, 0, 13), (-5, 26, 1, 10), (-1, 46, 1, 7.6), (9, 61, 0, 5), (22, 68, -1, 2.4), (30, 67, -1, .5)], F)
    F = smin(F, horn([(13, -16, 4, 13), (17, 5, 5, 8), (19, 19, 5, 5.5), (25, 30, 4, 3), (32, 34, 3, .5)], np.full(X.shape, 50.)), 3.)
    f = np.abs(noise(ax, .13, 51, 2, (1, .16, 1)))
    return solid(F + np.clip(.4 - f, 0, .4) * 6 - beds(Y - X * .5, 52, 3.4) * .7 + noise(ax, .3, 53, 3) * .6, ax_lo(ax), h)


def dyke():
    """Melt that set in a crack; the ash round it has blown away."""
    g = np.random.default_rng(6); it = []
    for i in range(13):
        x = -48 + 8 * i; H = 40 * (1 - (abs(x + 8) / 62) ** 1.5) * g.uniform(.6, 1.15) + 5
        it.append((x, 6 * np.sin(x * .05) + g.uniform(-1.5, 1.5), g.uniform(-.2, .2), g.uniform(-.22, .12), 7.5, 4.2, H, .22))
    def rel(ax, X, Y, Z):
        return np.clip(.4 - np.abs(noise(ax, .16, 61, 2, (1, .3, 1))), 0, .4) * 4 + noise(ax, .30, 62, 3) * .9 - np.clip(6 - Y, 0, 20) * .6 + noise(ax, .08, 63, 2) * 1.4
    return shards(it, (-66, -14, -22), (66, 52, 22), .8, 6, 5, .5, 1.6, rel)


def glass():
    """Obsidian: blades that split without grain."""
    rel = lambda ax, X, Y, Z: np.clip(.5 - np.abs(noise(ax, .16, 71, 1)), 0, .5) * .7 + noise(ax, .9, 72, 1) * .03
    return shards(ring(9, 17, 12, .75, 3.0, 1.5, 24, .06, .85), (-25, -8, -23), (25, 27, 23), .42, 9, 6, .7, .15, rel)


def drift(seed):
    """Snow the wind has packed and undercut: long back, sharp lip, a hollow in its lee."""
    h = .085; ax, (X, Y, Z) = grid((-5.6, -.9, -3.4), (5.6, 1.35, 2.2), h); F = np.full(X.shape, 9.)
    g = np.random.default_rng(seed); n = noise(ax, .35, seed, 2, (1, .3, 1))
    for i in range(4):                       # one crest behind the other, each a scale
        x0, z0, L, H = g.uniform(-2.2, 2.2), -1.5 + i * .95, g.uniform(2.6, 4.2), g.uniform(.70, 1.25) * (1 - .12 * i)
        along = np.clip(1 - ((X - x0) / L) ** 2, 0, 1) ** .7; crest = z0 + .55 * np.sin(X * .8 + i * 2.1 + seed) + n * .35
        d = Z - crest - .55 * np.clip(Y, 0, 2) * along          # the lip hangs over
        top = H * along * (np.clip(1 + d / 2.6, 0, 1) ** 1.4) - .06 - .25 * (1 - along)
        F = smin(F, np.maximum((Y - top) * .9, d * .8), .10)
    F = np.maximum(F, -.85 - Y)
    grain = noise(ax, 1.5, seed + 3, 2, (.35, 5, 1.6))
    return solid(F + grain * .035 + np.clip(.12 - np.abs(noise(ax, .8, seed + 4, 1)), 0, .12) * .25, ax_lo(ax), h)


def flow(seed):
    """A tongue of lava that stopped here: its skin wrinkled into ropes, split at the edges."""
    h = .10; ax, (X, Y, Z) = grid((-5.2, -1.3, -4.2), (5.2, 1.9, 4.6), h); g = np.random.default_rng(seed); top = np.full(X.shape, -1.2); rope = np.zeros(X.shape)
    n = noise(ax, .28, seed, 2, (1, .1, 1))
    for i in range(6):                       # toes, each run out from under the last
        a = g.uniform(-1.1, 1.1); r = g.uniform(0, 2.4); x0, z0, R, H = np.sin(a) * r * 1.3, np.cos(a) * r - .8, g.uniform(1.3, 2.4), g.uniform(.55, 1.25)
        q = np.hypot((X - x0) * .85, (Z - z0) * (1 - .25 * np.sign(Z - z0))) / R * (1 + .16 * n)
        t = H * np.clip(1 - q ** 3.2, -1.5, 1); mine = t > top; top = np.maximum(top, t)
        rope = np.where(mine, np.sin((np.hypot(X - x0, (Z - z0 + R * 1.1) * 1.3) + n * .5) * 8.5) * np.clip(1.15 - q, 0, 1), rope)
    F = np.maximum((Y - top) * .62, -1.25 - Y)
    split = np.clip(.10 - np.abs(noise(ax, .55, seed + 5, 2)), 0, .10)
    return solid(F - rope * .125 + split * 2.4 + noise(ax, 1.8, seed + 6, 3) * .05, ax_lo(ax), h)


def clinker(seed):
    """Crust broken into slabs and pushed up on edge."""
    g = np.random.default_rng(seed); it = []
    for i in range(15):
        a = g.uniform(0, 6.28); r = 2.9 * np.sqrt(g.uniform(0, 1))
        it.append((np.cos(a) * r * 1.3, np.sin(a) * r, g.uniform(0, 3.14), g.uniform(-.9, .9), g.uniform(.5, 1.25), g.uniform(.16, .34), g.uniform(.6, 1.7), .8))
    return shards(it, (-5.4, -1.2, -4.4), (5.4, 2.2, 4.4), .095, seed, 5, .5, .12, lambda ax, X, Y, Z: noise(ax, 1.6, seed + 2, 3) * .06)


def floes(seed):
    """Lake ice of an older winter, snapped and stood on end."""
    g = np.random.default_rng(seed); it = []
    for i in range(17):
        a = g.uniform(0, 6.28); r = 2.3 * np.sqrt(g.uniform(0, 1))
        it.append((np.cos(a) * r * 1.5, np.sin(a) * r * .8, g.uniform(-.6, .6) + .4, g.uniform(-1.05, .6), g.uniform(.45, 1.1), g.uniform(.08, .16), g.uniform(.6, 1.9), .8))
    return shards(it, (-5.4, -1.2, -3.6), (5.4, 2.6, 3.6), .06, seed, 6, .9, .02, lambda ax, X, Y, Z: beds(Y, 3, .22) * .012 + noise(ax, 1.4, seed + 2, 2) * .02)


ALL = {  # triangles, collision triangles
    'butte0': (lambda: butte(11, 34, 82, 1.45, .40, 2, 1.25), 22000, 1600), 'butte1': (lambda: butte(17, 17, 58, 1.2, .42, 1, .9), 15000, 1100),
    'butte2': (lambda: butte(23, 46, 38, 1.7, .45, 1, 1.3), 18000, 1300), 'sisters': (sisters, 18000, 1500), 'fin': (fin, 20000, 2200),
    'seracs': (seracs, 18000, 4000), 'ice_wall': (ice_wall, 26000, 7000), 'ice_arch': (ice_arch, 14000, 3000), 'nunatak': (nunatak, 22000, 1600),
    'colonnade': (colonnade, 26000, 1500), 'buttress': (buttress, 20000, 1500), 'sea_gate': (sea_gate, 24000, 1800), 'fang': (fang, 15000, 1300),
    'dyke': (dyke, 16000, 1500), 'glass': (glass, 9000, 1200),
    # small ones, strewn by the hundred (rim_strewn.gd)
    'drift0': (lambda: drift(3), 2600, 220), 'drift1': (lambda: drift(8), 2600, 220), 'flow0': (lambda: flow(4), 3400, 260), 'flow1': (lambda: flow(9), 3400, 260),
    'clinker': (lambda: clinker(6), 3000, 300), 'floes': (lambda: floes(5), 3200, 320)}

def make(k): return ALL[k][0]()


if __name__ == '__main__':
    import monuments
    from multiprocessing import Pool
    want = sys.argv[2:] or list(ALL)
    with Pool(4) as p: got = dict(zip(want, p.map(make, want, 1)))
    monuments.write(sys.argv[1], {'rim_' + k: (lambda k=k: got[k], *ALL[k][1:]) for k in want})
