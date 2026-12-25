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


def shards(items, lo, hi, h, seed, sides=6, sharp=.5, k=.6, relief=None, one=False):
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
    return whole(F, ax, h, .6) if one else solid(F, ax_lo(ax), h, .6)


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


def whole(F, ax, h, soft=.6):
    """Mesh of the largest piece only: what floats loose is not rock."""
    lab, n = nd.label(F < 0)
    if n > 1: keep = np.argmax(np.bincount(lab.ravel())[1:]) + 1; F = np.where((lab > 0) & (lab != keep), .6 * h, F)
    return solid(F, ax_lo(ax), h, soft)


def strata(ax, G, seed, thick=(2.2, 6.5), cell=6., out=2.2, dip=(0., 0.), joint=.7, wave=1.2, miss=.12):
    """How far the rock stands out (+) or back (-) of its mean face, in metres: bed on bed, each its own hardness, each
    split by upright joints into blocks that have moved, some gone. This is what throws the shadows."""
    X, Y, Z = G; g = np.random.default_rng(seed); y = Y + X * dip[0] + Z * dip[1] + noise(ax, .020, seed, 1) * wave
    lo, hi = y.min() - 1, y.max() + 1; b = [lo]
    while b[-1] < hi: b.append(b[-1] + g.uniform(*thick) * (.45 if len(b) % 2 else 1.))
    b = A(b); K = len(b); k = np.clip(np.searchsorted(b, y) - 1, 0, K - 2)
    from scipy.spatial import cKDTree
    GX, GZ = np.meshgrid(ax[0], ax[2], indexing='ij'); q = np.stack([GX, GZ], -1); O = np.zeros((K, *GX.shape), 'f4'); E = np.zeros_like(O)
    span = max(np.ptp(ax[0]), np.ptp(ax[2])); mid = A([ax[0].mean(), ax[2].mean()])
    for i in range(K):
        s = cell * g.uniform(.7, 1.6); n = int(span / s) + 3; P = np.stack(np.meshgrid(np.arange(n), np.arange(n)), -1).reshape(-1, 2) * s - span / 2 - s + mid + g.normal(size=(n * n, 2)) * s * .28
        d, ix = cKDTree(P).query(q, 2); v = g.uniform(-1, 1, len(P)); v[g.uniform(size=len(P)) < miss] = -2.4; hard = g.uniform(.25, 1.) if i % 2 == 0 else g.uniform(-1., -.3)
        O[i] = hard + v[ix[..., 0]] * .55; E[i] = (d[..., 1] - d[..., 0]) * .5
    I0 = np.arange(len(ax[0]))[:, None, None]; I2 = np.arange(len(ax[2]))[None, None, :]; o = O[k, I0, I2]; e = E[k, I0, I2]
    up = y - b[k]; down = b[k + 1] - y
    return o * out - np.clip(joint - e, 0, joint) * 1.5 - np.clip(.5 - np.minimum(up, down), 0, .5) * 1.3 + noise(ax, .30, seed + 4, 3) * .35


def boulders(G, seed, n, r0, r1, size, ground):
    """Blocks that have come down, lying at all angles between r0 and r1 from the middle. ground(x, z) -> y."""
    X, Y, Z = G; F = np.full(X.shape, 60., 'f4'); g = np.random.default_rng(seed)
    for i in range(n):
        an = g.uniform(0, 2 * np.pi); r = r0 + (r1 - r0) * g.uniform() ** .8; x, z = np.cos(an) * r[0], np.sin(an) * r[1]; s = size * g.uniform(.45, 1.25)
        T = turned(g.uniform(0, 6.3), g.normal() * .45, g.normal() * .45); L = [T[0, j] * (X - x) + T[1, j] * (Y - ground(x, z) - s * .25) + T[2, j] * (Z - z) for j in range(3)]
        F = np.minimum(F, np.maximum(np.maximum(np.abs(L[0]) - s, np.abs(L[1]) - s * g.uniform(.45, .8)), np.abs(L[2]) - s * g.uniform(.55, .9)))
    return F


def table(seed, R, H, long=1., talus=.34, plan=None, wall=None, h=1.2, out=2.4, cell=7., blocks=16, thick=(2.4, 7.5)):
    """A table of rock. plan(x, z, r) adds to the distance from the edge (+ cuts in), wall(t) = metres the face stands out at height t (0 foot, 1 top)."""
    reach = H * talus * 1.5 + 9; W = R * long + reach; D = R + reach; ax, G = grid((-W, -H * .28, -D), (W, H * 1.10, D), h); X, Y, Z = G
    r = np.hypot(X / long, Z); t = Y / H; e = R + (wall(t) if wall else 0) + noise(ax, 1.0 / R, seed + 20, 2, (1, .04, 1)) * R * .14
    F = r - e
    if plan is not None: F = np.maximum(F, plan(X, Z, Y))
    top = H * (1 + .02 * noise(ax, .05, seed + 6, 2, (1, 0, 1)))
    body = np.maximum(F * .92 - strata(ax, G, seed, thick, cell, out), (Y - top) * .85 + np.abs(noise(ax, .16, seed + 7, 2)) * .8)
    lift = lambda rr: H * talus - (rr - R) * .72
    skirt = (Y - lift(r + noise(ax, .05, seed + 8, 2, (1, .2, 1)) * 5) + 1.6 * np.abs(noise(ax, .20, seed + 9, 2))) * .75
    F = np.minimum(body, np.maximum(skirt, r - R - reach + 6))
    if blocks: F = np.minimum(F, boulders(G, seed + 3, blocks, A([R * long * .98, R * .98]), A([R * long + reach * .62, R + reach * .62]), R * .10 + 1.2, lambda x, z: lift(np.hypot(x / long, z))))
    return whole(F, ax, h, .6)


def ax_lo(ax): return (ax[0][0], ax[1][0], ax[2][0])


def throne():
    """The great table, split from crown to foot; one half has begun to lean away, and a lower step is left on its shoulder."""
    def plan(X, Z, Y):
        c = X * .92 + Z * .38 - 6 - (Y - 30) * .05; cleft = 3.4 + np.clip(Y - 26, 0, 99) * .055 - np.abs(c); step = np.where(X < -16 + 5 * np.sin(Z * .12), (Y - 56), -99)
        return np.maximum(cleft * .9, np.maximum(step * .9, np.where((X > 26) & (Z > 4), Y - 66, -99)))
    return table(11, 34, 82, 1.45, .25, plan, lambda t: -3.5 * ss(.62, .66, t) + 3.2 * ss(.90, .93, t), 1.3, 2.9, 8.5, 18, (3.0, 9.))


def anvil():
    """A table worn to a waist under a cap that is twice too big for it."""
    return table(17, 13, 58, 1.2, .22, None, lambda t: 2.6 - 6.2 * ss(.36, .60, t) + 10.5 * ss(.79, .83, t) - 1.8 * ss(.90, .93, t), .9, 1.7, 5., 12, (1.8, 5.2))


def theatre():
    """A long low table, a round bay eaten into its front, three pillars left where its end used to be."""
    def plan(X, Z, Y):
        bay = 24 + np.clip(Y - 14, 0, 30) * .35 - np.hypot(X + 10, (Z - 44) * 1.05); gap = np.full(X.shape, -99.)
        for a, w in ((34, 2.4), (49, 2.1), (62, 1.8)): gap = np.maximum(gap, w + np.clip(Y - 16, 0, 40) * .06 - np.abs(X - a - 3 * np.sin(Z * .10)))
        return np.maximum(bay * .9, gap * .9)
    return table(23, 42, 38, 1.75, .22, plan, lambda t: 2.4 * ss(.86, .90, t), 1.35, 1.7, 8., 14, (2.4, 6.5))


def sisters():
    """Four towers left of one wall, split along the same upright joints: a shoulder, a neck where the soft bed was, a hard
    block for a head. The smallest stands a little behind. From far off they are four women, from near only stone."""
    h = .62; ax, G = grid((-46, -16, -28), (46, 68, 28), h); X, Y, Z = G; F = np.full(X.shape, 50.); jag = noise(ax, .10, 71, 2, (1, .05, 1))
    for k, (x, z, r, H, bow, tw) in enumerate([(-25, 3, 7.4, 50, .05, .2), (-6, -3, 8.6, 63, .02, -.15), (13, 2, 7.0, 45, -.04, .35), (29, -4, 5.8, 29, -.08, .1)]):
        t = Y / H; px = X - x - bow * np.clip(Y - H * .5, 0, 99); pz = Z - z; u = px * np.cos(tw) + pz * np.sin(tw); v = pz * np.cos(tw) - px * np.sin(tw)
        out_ = np.interp(t, [0, .30, .32, .64, .655, .70, .72, .77, .785, .93, .945, 1.], r * A([1.22, 1.08, .98, .92, 1.04, 1.02, .66, .62, .84, .82, .70, .68]))
        q = np.maximum(np.maximum(np.abs(u) - out_ * 1.05, np.abs(v) - out_ * .86), (np.abs(u) + np.abs(v)) * .74 - out_ * 1.10) + jag * 1.6 + np.clip(.10 - np.abs(noise(ax, .13, 80 + k, 1, (1, .04, 1))), 0, .1) * 16
        F = np.minimum(F, np.maximum(q, (Y - H) * .85 + noise(ax, .2, 5, 1) * .7))
    F = F * .92 - strata(ax, G, 31, (2.4, 7.5), 5.5, .85, (.03, .0), joint=.55, wave=.5, miss=.06)
    lift = 9.5 - np.maximum(np.hypot(np.clip(np.abs(X - 1) - 22, 0, 99), Z) - 7, 0) * .95 + noise(ax, .06, 9, 2, (1, .2, 1)) * 4
    F = np.minimum(F, (Y - lift + 1.3 * np.abs(noise(ax, .2, 10, 2))) * .75); F = np.minimum(F, boulders(G, 8, 16, A([14., 10.]), A([42., 22.]), 2.6, lambda x, z: 9.5 - max(np.hypot(max(abs(x - 1) - 22, 0), z) - 7, 0) * .95))
    return whole(F, ax, h, .5)


def fin(seed=5, L=62, H=48):
    """A wall of stone, crest broken into steps, with one great window worn through and a slab that has slid from under it."""
    h = .85; ax, G = grid((-L - 14, -14, -26), (L + 14, H * 1.15, 26), h); X, Y, Z = G; g = np.random.default_rng(seed)
    mid = noise(ax, .018, seed, 1, (1, .05, 0)) * 9; u = X / L; stepx = np.floor(X / 7.5 + .3); jag = np.random.default_rng(seed).uniform(-1, 1, 64)[(stepx.astype(int) + 30) % 64]
    crest = H * (.60 + .40 * np.cos(u * 1.25 - .15)) + jag * 3.4 - 12 * ss(.55, 1, np.abs(u))
    F = np.maximum(np.maximum(np.abs(Z - mid) - 4.6 - np.clip(12 - Y, 0, 40) * .75, np.abs(X) - L), (Y - crest) * .9)
    F = F * .92 - strata(ax, G, seed, (1.8, 5.2), 6., 1.9, (.035, 0), .6)
    hole = (np.sqrt(((X + 15) / 18.5) ** 2 + ((Y - 11) / 19.) ** 2) - 1) * 15 + strata(ax, G, seed + 7, (2., 4.6), 5., 1.1, (.035, 0)) * .8; small = np.maximum(np.abs(X - 30 - (Y - 16) * .2) - 3.6, np.abs(Y - 18) - 6.5)
    F = np.maximum(F, -np.minimum(hole, small)); F = np.minimum(F, boulders(G, seed + 3, 15, A([3., 3.]), A([44., 19.]), 3.2, lambda x, z: 1.2))
    return whole(F, ax, h, .6)


def worn(H, cell, keep, steps=20, cut=.045, steep=2.8):
    """Water runs down a height map (metres, `cell` apart) and cuts it: gullies that join, ridges left sharp between them. keep = where nothing sinks."""
    n, m = H.shape; H = H.copy(); near = [(i, j) for i in (-1, 0, 1) for j in (-1, 0, 1) if i or j]; far = A([np.hypot(i, j) * cell for i, j in near]); idx = np.arange(n * m).reshape(n, m); start = H.copy()
    for _ in range(steps):
        P = np.pad(H, 1, mode='edge'); drop = np.stack([(H - P[1 + i:n + 1 + i, 1 + j:m + 1 + j]) / f for (i, j), f in zip(near, far)]); k = drop.argmax(0)
        I, J = np.meshgrid(np.arange(n), np.arange(m), indexing='ij'); to = (np.clip(I + np.array(near)[k, 0], 0, n - 1) * m + np.clip(J + np.array(near)[k, 1], 0, m - 1)).ravel(); to = np.where(drop.max(0).ravel() <= 0, idx.ravel(), to)
        up = np.argsort(H.ravel()); area = np.ones(n * m)
        for q in up[::-1].tolist():
            if to[q] != q: area[to[q]] += area[q]
        h = H.ravel().copy(); f = cut * np.sqrt(area) / far[k].ravel(); stay = keep.ravel(); st = far[k].ravel() * steep
        for q in up.tolist():
            t = to[q]
            if t != q and not stay[q]: h[q] = min((h[q] + f[q] * h[t]) / (1 + f[q]), h[t] + st[q] * 1.0)
        H = h.reshape(n, m); H = H * .96 + nd.gaussian_filter(H, .7) * .04
    return H


def nunatak():
    """A crag of the same stone as the ranges, worn the same way: water has cut its flanks into gullies, sharp ribs run up between them to the summit."""
    c = 1.1; x = np.arange(-72, 72 + c, c); z = np.arange(-52, 52 + c, c); X, Z = np.meshgrid(x, z, indexing='ij'); ax = [x, A([0.]), z]
    n2 = lambda f, sd, o: noise(ax, f, sd, o)[:, 0, :]
    wx, wz = X + n2(.05, 51, 2) * 9, Z + n2(.05, 52, 2) * 9; H = np.full(X.shape, -60.)
    for px, pz, top, slope, long, tw in [(0, 0, 90, 2.5, .72, .3), (-25, 7, 48, 2.3, .85, 1.0), (24, -7, 58, 2.4, .8, -.1), (7, 19, 34, 2.0, .8, .8), (-8, -18, 32, 2.0, .8, 2.2)]:
        u = (wx - px) * np.cos(tw) + (wz - pz) * np.sin(tw); v = (wz - pz) * np.cos(tw) - (wx - px) * np.sin(tw); H = np.maximum(H, top - slope * np.maximum(np.hypot(u * long, v), (np.abs(u) * long + np.abs(v)) * .78))
    H += n2(.07, 53, 3) * 11 + n2(.35, 54, 2) * 1.2; edge = (np.abs(X) > 70) | (np.abs(Z) > 50) | (H < -18); H = np.maximum(H, -20); H = np.maximum(worn(H, c, edge), H - 15)
    k = 1.6; H = nd.zoom(H, k, order=3); X, Z = nd.zoom(X, k, order=1), nd.zoom(Z, k, order=1); n, m = H.shape
    ax = [np.linspace(-72, 72, n), A([0.]), np.linspace(-52, 52, m)]; dip = H + X * .30 + Z * .12 + noise(ax, .04, 55, 1)[:, 0, :] * 5; bed = 5.2; q = dip / bed; f = q - np.floor(q); broken = ss(-.1, .25, noise(ax, .07, 56, 2)[:, 0, :])
    gy, gx = np.gradient(H, axis=1), np.gradient(H, axis=0); cell = ax[0][1] - ax[0][0]; st = np.hypot(gx, gy) / cell; H = H + (ss(.35, .95, f) - f) * bed * .9 * broken * ss(.5, 1.1, st) + noise(ax, .45, 57, 2)[:, 0, :] * .5      # beds that stand out here and there, never all round
    gx, gy = np.gradient(H, axis=0) / cell, np.gradient(H, axis=1) / (ax[2][1] - ax[2][0]); N = np.stack([-gx, np.ones_like(H), -gy], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
    cav = np.clip(.62 + (H - nd.gaussian_filter(H, 3)) * .16 + (H - nd.gaussian_filter(H, 9)) * .05, 0, 1); V = np.stack([X, H, Z], -1).reshape(-1, 3); i = np.arange(n * m).reshape(n, m); a, b, d, e = i[:-1, :-1].ravel(), i[1:, :-1].ravel(), i[1:, 1:].ravel(), i[:-1, 1:].ravel()
    I = np.concatenate([np.stack([a, b, d], 1), np.stack([a, d, e], 1)]); I = I[(V[I][:, :, 1] > -19.5).any(1)]; used = np.unique(I); new = np.zeros(n * m, int); new[used] = np.arange(len(used))
    return V[used], N.reshape(-1, 3)[used], new[I], cav.ravel()[used]


def drained(P, tops, land, step=1.):
    """The heights of the pillars at P, those raised that stand lower than every way out by more than one can jump."""
    import heapq
    from scipy.spatial import Delaunay
    near = [set() for _ in P]
    for t in Delaunay(P).simplices:
        for a in t: near[a].update(t)
    h = np.maximum(tops, land); done = np.zeros(len(P), bool); q = [(h[i], i) for i in range(len(P)) if tops[i] <= land[i]]; done[[i for _, i in q]] = True; heapq.heapify(q)
    while q:
        y, i = heapq.heappop(q)
        for j in near[i]:
            if not done[j]: done[j] = True; h[j] = max(h[j], y - step); heapq.heappush(q, (h[j], j))
    return np.where(tops > -99, np.maximum(tops, np.where(h > land, h, tops)), tops)


def columns(seed, foot, tall, lo, hi, h=.42, size=3., cut=None, bend=None, land=None, step=1.):
    """Basalt cooled into pillars. foot(x, z) < 0 inside; tall(x, z, dice) = where a pillar broke off; bend(X, Y, Z) = where
    on the ground the pillar that passes here is rooted. land(x, z) = the ground it stands on: no pillar then ends in a pit
    between taller ones that one cannot jump out of (tests/way_out_test.gd)."""
    from scipy.spatial import cKDTree
    g = np.random.default_rng(seed); n = int(max(hi[0] - lo[0], hi[2] - lo[2]) / size) + 4; P = []
    for i in range(-n, n):
        for k in range(-n, n): P.append(((i + .5 * (k % 2)) * size + g.normal() * size * .13, k * size * .866 + g.normal() * size * .13))
    P = A(P); ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]
    GX, GZ = np.meshgrid(ax[0], ax[2], indexing='ij'); d, ix = cKDTree(P).query(np.stack([GX, GZ], -1), 2)
    edge = (d[..., 1] - d[..., 0]) * .5; dice = g.uniform(0, 1, len(P)); tops = np.where(foot(P[:, 0], P[:, 1]) < 0, tall(P[:, 0], P[:, 1], dice), -99)
    if land is not None: tops = drained(P, tops, land(P[:, 0], P[:, 1]), step)
    top = tops[ix[..., 0]]; dice = dice[ix[..., 0]]
    X, Y, Z = np.meshgrid(*ax, indexing='ij')
    if bend is None: E = edge[:, None, :]; T = top[:, None, :]; J = dice[:, None, :]
    else:
        x, z = bend(X, Y, Z); i = np.clip(np.rint((x - lo[0]) / h).astype(int), 0, len(ax[0]) - 1); k = np.clip(np.rint((z - lo[2]) / h).astype(int), 0, len(ax[2]) - 1); E, T, J = edge[i, k], top[i, k], dice[i, k]
    joint = np.mod(Y / 4.6 + J * 7, 1); in_ = ((Y < T - np.clip(.5 - E, 0, 1) * .8) & (E > .20 + .30 * (joint < .09))).astype('f4')
    if cut is not None: in_ *= cut(X, Y, Z, J) > 0
    F = .5 - nd.gaussian_filter(in_, 1.05); return whole(F * h * 4, ax, h, .5)


def prism(P, y0, ys, tilt, dark, out, g, slip=.05):
    """One upright pillar: outline P (n, 2), foot at y0, cut across at the heights ys into drums that have moved a little;
    tilt = how the break on top slopes; dark(side, y) = openness of a side at a height."""
    mid = P.mean(0); n = len(P); y = y0
    for k, top in enumerate(ys):
        last = k == len(ys) - 1; Q = P + g.normal(0, slip, 2) * (k > 0); q = lambda f, h, sl=0.: np.column_stack([mid[0] + (Q[:, 0] - mid[0]) * f, h + sl * ((Q - mid) @ tilt), mid[1] + (Q[:, 1] - mid[1]) * f])
        sl = 1. if last else 0.; lip = .30 if last else .10
        core = A((mid[0], (y + top) / 2, mid[1])); R = [q(.965, y), q(1., y + .10), q(1., top - lip, sl), q(1 - lip * .45, top, sl)]
        for r in range(3):
            for i in range(n):
                j = (i + 1) % n; a, b, c, d = R[r][i], R[r][j], R[r + 1][j], R[r + 1][i]
                for t in ((a, b, c), (a, c, d)): out.append((*t, [dark(i, v[1]) * (1 if r == 1 else 1.3 if last and r == 2 else .75) for v in t], core))
        if last: m = R[3].mean(0); out.extend((R[3][i], R[3][(i + 1) % n], m, [.8, .8, .8], core) for i in range(n))
        y = top


def faces(out):
    """Flat faces from triangles (a, b, c, openness of the three, a point behind the face)."""
    T = A([[a, b, c] for a, b, c, *_ in out]); o = A([t[3] for t in out]); inside = A([t[4] for t in out]); N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); l = np.linalg.norm(N, axis=1); ok = l > 1e-6
    T, o, N = T[ok], o[ok], N[ok] / l[ok, None]; N *= np.sign(np.einsum('ij,ij->i', N, T.mean(1) - inside[ok]) + 1e-9)[:, None]
    return T.reshape(-1, 3), np.repeat(N, 3, 0), np.arange(len(T) * 3).reshape(-1, 3), np.clip(o.ravel(), 0, 1)


def block(P, y0, top, tilt, out):
    """The same pillar (prism) without drums and edges, as wide as its drums have moved."""
    mid = P.mean(0); n = len(P); P = mid + (P - mid) * (1 + .08 / np.linalg.norm(P - mid, axis=1, keepdims=True)); q = lambda p, y: A((p[0], y, p[1])); core = q(mid, (y0 + top) / 2); T = [q(p, top + (p - mid) @ tilt) for p in P]
    for i in range(n):
        j = (i + 1) % n; a, b = q(P[i], y0), q(P[j], y0); out.extend((*t, [1.] * 3, core) for t in ((a, b, T[j]), (a, T[j], T[i]), (T[i], T[j], q(mid, top))))


def colonnade(solid=False):
    """The Organ: pipes in ranks behind, stops and steps coming down before them to where one would sit and play. Every
    pillar is a true prism; some have snapped, and what broke off lies at the foot. solid = what one bumps into: every
    pillar in one piece (thinning out the drums left holes one fell through)."""
    from scipy.spatial import Voronoi
    g = np.random.default_rng(3); size = 4.3; S = [((i + .5 * (k % 2)) * size + g.normal() * size * .10, k * size * .866 + g.normal() * size * .10) for i in range(-14, 15) for k in range(-9, 10)]
    V = Voronoi(S); S = A(S); foot = lambda x, z: max(abs(x) / 36 + max(-z - 6, 0) / 16, abs(z) / 15.5) < 1; tops = np.full(len(S), -20.); dice = g.uniform(0, 1, len(S))
    for i, (x, z) in enumerate(S):
        if not foot(x, z): continue
        back = 21 + 9 * np.cos(np.abs(np.mod(x + 12, 24) - 12) / 12 * np.pi) * .6 + 9 * np.exp(-(x / 11) ** 2); step = 14 - (6.5 - z) * 1.15; r = dice[i]
        t = back + (r - .5) * 6 - 11 * (r > .88) if z > 5 else step + (r - .5) * 5 + 7 * (r > .90); tops[i] = max(t - 11 * ss(26, 37, abs(x)), .6 + 2.4 * r)
    snapped = tops; tops = drained(S, tops, np.zeros(len(S)), .9); near = [[] for _ in S]
    for (a, b), _ in zip(V.ridge_points, V.ridge_vertices): near[a].append(b); near[b].append(a)
    out = []
    lean = lambda p: A((p[0] * (1 + max(p[1] - 8, 0) * .003), p[1], p[2] + max(p[1] - 12, 0) * .07))
    for i in np.nonzero(tops > -10)[0]:
        mark = len(out); P = V.vertices[V.regions[V.point_region[i]]]; c = P.mean(0); P = P[np.argsort(np.arctan2(*(P - c).T))]; keep = np.linalg.norm(P - np.roll(P, 1, 0), axis=1) > .55; P = P[keep]
        d = np.linalg.norm(P - c, axis=1, keepdims=True); P = c + (P - c) * (1 - .24 / d); m = (P + np.roll(P, -1, 0)) / 2
        side = [min(near[i], key=lambda j, u=u: np.linalg.norm(S[j] - (c + (u - c) * 2))) for u in m]
        dark = lambda k, y, side=side: .16 + .62 * float(ss(tops[side[k]] - 3.5, tops[side[k]] + 1.5, y))
        ys = []; y = -9 + g.uniform(2, 6)
        while y < snapped[i] - 1.6: ys.append(y); y += g.uniform(3.6, 10.)
        tilt = g.normal(0, .10, 2) + (g.normal(0, .35, 2) if dice[i] > .88 else 0); prism(P, -9., ys + [tops[i]], tilt, dark, out, g)
        if solid: del out[mark:]; block(P, -9., tops[i], tilt, out)
    parts = [faces([(lean(a), lean(b), lean(c), w, lean(e)) for a, b, c, w, e in out])]
    for x, z, yaw, L, r, roll in [(-24, -17.5, .25, 11, 1.9, .10), (-9, -20.5, -.5, 14, 2.1, -.05), (7, -18.5, .9, 9, 1.8, .22), (17, -20, .1, 13, 2.0, .06), (27, -16, -.8, 8, 1.8, -.12), (-31, -13, 1.4, 7, 1.7, .3), (1, -24, 2.7, 6, 1.7, .0)]:      # lying where they fell
        an = np.sort(np.arange(6) * np.pi / 3 + g.uniform(-.16, .16, 6)); P = np.column_stack([np.cos(an), np.sin(an)]) * r; o = []; tilt = g.normal(0, .3, 2); prism(P, 0., [L * .55, L], tilt, lambda k, y: .62, o, g, .12)
        if solid: o = []; block(P, 0., L, tilt, o)
        o += [(A((P[i][0] * .93, 0, P[i][1] * .93)), A((P[(i + 1) % 6][0] * .93, 0, P[(i + 1) % 6][1] * .93)), A((0, 0, 0)), [.7] * 3, A((0, 1, 0))) for i in range(6)]
        Vv, Nn, I, C = faces(o); M = turned(yaw, np.pi / 2 - .05, roll)
        parts.append((Vv @ M.T + A((x - np.cos(yaw) * L / 2, r * .45, z + np.sin(yaw) * L / 2)), Nn @ M.T, I, C))
    n = np.cumsum([0] + [len(p[0]) for p in parts]); return np.concatenate([p[0] for p in parts]), np.concatenate([p[1] for p in parts]), np.concatenate([p[2] + k for p, k in zip(parts, n)]), np.concatenate([p[3] for p in parts])


def buttress():
    """Pillars laid bare in a steep wall: they climb it in broken steps and go back into it at both ends. The wall falls 1.6 m a metre towards +z; the origin lies on it."""
    foot = lambda x, z: np.maximum(z - 11 - 4 * np.sin(x * .23 + 1) - 2.5 * np.sin(x * .61), np.abs(x) - 31)
    tall = lambda x, z, r: 9.5 + 3.5 * np.sin(x * .19) - 1.6 * z - 15 * (np.abs(x) / 31) ** 2.5 + 9 * (np.round(r * 4) / 4 - .5) - 9 * (r > .84)
    # (the bake turns z round)
    return columns(14, lambda x, z: foot(x, -z), lambda x, z, r: tall(x, -z, r), (-34, -34, -21), (34, 48, 14), .5, 3.3, land=lambda x, z: 1.6 * z, step=-.3)


def sea_gate():
    """A vault of pillars leaning in from both sides; where they fell out of the roof, their stumps hang."""
    foot = lambda x, z: np.maximum(np.abs(z + 2.5 * np.sin(x * .07)) - 8.5, np.abs(x) - 29)
    def tall(x, z, r): return 31 + 6 * np.cos(x * .10) + 6 * (r - .5) - 24 * ss(16, 29, np.abs(x)) - 6 * (np.abs(z) > 5.) * (r > .35) + 5 * (r > .93)
    cut = lambda X, Y, Z, J: np.where(np.abs(X) < 15.5, Y - (22.5 - 9.5 * (np.abs(X) / 14) ** 2.6 + (J - .5) * 7.5), 1.)
    return columns(8, foot, tall, (-36, -9, -15), (36, 44, 15), .44, 2.6, cut, lambda X, Y, Z: (X * (1 + np.clip(Y, 0, 40) * .0055), Z))


def fang():
    """A tooth of black rock, fluted from root to tip, chipped along its inner edge; a broken one beside it."""
    h = .72; ax, G = grid((-26, -16, -20), (40, 78, 20), h); X, Y, Z = G; F = np.full(X.shape, 50.)
    def tooth(pts, seed, broken=None):
        q = spline(pts, 60); best = np.full(X.shape, 1e9); R = np.ones(X.shape); S = np.zeros(X.shape); An = np.zeros(X.shape); run = 0.
        for a, b in zip(q[:-1], q[1:]):
            v = b[:3] - a[:3]; L2 = v @ v; l = np.sqrt(L2); t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / L2, 0, 1)
            dx, dy, dz = X - a[0] - t * v[0], Y - a[1] - t * v[1], Z - a[2] - t * v[2]; d = np.sqrt(dx * dx + dy * dy + dz * dz); m = d < best
            nx, ny = v[1] / l, -v[0] / l; best = np.where(m, d, best); R = np.where(m, a[3] + (b[3] - a[3]) * t, R); S = np.where(m, run + t * l, S); An = np.where(m, np.arctan2(dz, dx * nx + dy * ny), An); run += l
        blade = 1 - .30 * np.abs(np.sin(An)) ** 1.3 + .10 * np.cos(An); flute = np.abs(np.sin(An * 2.5 + .5 * np.sin(S * .09 + seed) + .5 * noise(ax, .05, seed + 5, 1))) * .20
        chip = np.clip(noise(ax, .13, seed + 2, 1) - .30, 0, 1) * 5 * np.clip(np.cos(An), 0, 1) ** 2; ring = beds(S + 3 * noise(ax, .07, seed, 1), seed + 6, 5.5) * .45
        f = (best - R * (blade - flute) + chip - ring * np.clip(R / 8, .1, 1)) * .85
        return f if broken is None else np.maximum(f, broken)
    F = tooth([(2, -18, 0, 19), (-4, 4, 0, 13.5), (-7, 25, 1, 10.6), (-4, 45, 1, 7.9), (6, 61, 0, 4.6), (20, 71, -1, 1.5), (28, 73, -1, .15)], 51)
    B = tooth([(16, -16, 5, 12), (20, 5, 6, 7.6), (23, 18, 6, 5.8), (29, 31, 5, 4)], 57, (Y - 21 + (X - 22) * .7 + noise(ax, .3, 58, 2) * 1.2) * .8)
    F = smin(F, B, 2.)
    return whole(F + noise(ax, .32, 53, 3) * .35, ax, h, .55)


def dyke():
    """A wall of cordwood: melt that set in a crack and split across it, log on log, ends outward. The ash has blown away on both sides."""
    from scipy.spatial import cKDTree
    h = .56; ax, G = grid((-62, -14, -13), (62, 48, 13), h); X, Y, Z = G; g = np.random.default_rng(6); s = 2.5; P = []
    for i in range(-30, 31):
        for k in range(-9, 26): P.append(((i + .5 * (k % 2)) * s + g.normal() * s * .14, k * s * .866 + g.normal() * s * .14))
    P = A(P); GX, GY = np.meshgrid(ax[0], ax[1], indexing='ij'); d, ix = cKDTree(P).query(np.stack([GX, GY], -1), 2); e = ((d[..., 1] - d[..., 0]) * .5)[:, :, None]; c = P[ix[..., 0]]; r = g.uniform(0, 1, len(P))[ix[..., 0]]
    x = c[..., 0]; crest = 9 + 27 * np.exp(-((x + 30) / 15) ** 2) + 33 * np.exp(-((x - 2) / 11) ** 2) + 20 * np.exp(-((x - 33) / 10) ** 2) - 14 * np.exp(-((x + 15.5) / 3.6) ** 2) + (r - .5) * 7 - 14 * ss(48, 60, np.abs(x))
    there = (c[..., 1] < crest)[:, :, None]; mid = 5 * np.sin(X * .055); half = (3.1 + 3.4 * np.clip(1 - Y / 30, 0, 1.4))
    a = (2.6 * (r - .5) - 2.2 * (r > .90))[:, :, None]; b = (2.6 * (np.mod(r * 7.3, 1) - .5) - 2.2 * (np.mod(r * 3.7, 1) > .90))[:, :, None]
    in_ = (there & (e > .33) & (Z - mid < half + a) & (Z - mid > -half - b)).astype('f4'); core = there & (Z - mid < half - 1.1) & (Z - mid > -half + 1.1) & (e > .02)
    F = (.5 - nd.gaussian_filter(np.maximum(in_, core), 1.05)) * h * 4; F = np.minimum(F, boulders(G, 63, 16, A([4., 7.]), A([52., 11.]), 1.5, lambda x, z: 5 * np.sin(x * .055) * 0 + .3))
    return whole(F + noise(ax, .5, 62, 2) * .10, ax, h, .5)


def glass():
    """Obsidian: blades struck off a block, flat faces running out to edges as thin as a knife. Openness = how thin the glass is."""
    g = np.random.default_rng(9); out = []
    it = [(-2.0, 0, .3, .12, 4.6, 1.5, 27, 0), (2.8, 1.2, .5, .34, 3.7, 1.25, 21, 1), (-6.5, -2, 3.4, .42, 3.5, 1.15, 17, 1), (7.5, -3, .1, .62, 3.1, 1.05, 14.5, 0), (0, 6.5, 1.6, .55, 3.1, 1.05, 14, 1), (-1, -6, 4.6, .60, 3.0, 1.0, 13, 0),
          (-10, 3, 2.7, .85, 2.4, .8, 10, 0), (10, 5, .8, .95, 2.3, .8, 9.5, 1), (4, -8.5, 5.3, .90, 2.1, .7, 8, 0), (-6, 9, 2.1, .95, 2.0, .7, 7.5, 1), (13, -1, -.1, 1.15, 1.8, .6, 7, 0)]
    it += [(np.cos(a) * r, np.sin(a) * r * .8, g.uniform(0, 6.3), g.uniform(.9, 1.5), g.uniform(.5, 1.1), g.uniform(.15, .35), g.uniform(1.6, 4.2), int(k % 2)) for k, (a, r) in enumerate(zip(g.uniform(0, 6.28, 22), g.uniform(9, 21, 22)))]      # splinters round about
    for x, z, yaw, lean, w, d, H, hand in it:
        root = min(7., H * .5 + .6); n = 9; M = turned(yaw, lean, g.uniform(-.12, .12)); skew = (1 if hand else -1) * w * g.uniform(.25, .75)
        t = np.sort(np.concatenate([[0, .04], (np.arange(n - 3) + g.uniform(.2, .8, n - 3)) / (n - 3) * .86 + .08, [.955]])); half = lambda u: w * np.clip(1 - np.clip(u, 0, 1) ** 1.7, .05, 1)
        L = [A((-half(u) * g.uniform(.80, 1.06) + skew * u ** 2, u * (H + root) - root)) for u in t]; R = [A((half(u) * g.uniform(.80, 1.06) + skew * u ** 2, u * (H + root) - root)) for u in t + g.uniform(-.02, .02, n)]
        ring = L + [A((skew * 1.02, H))] + R[::-1]; m = len(ring); spine = A([(skew * u ** 2 * .9 + g.uniform(-.12, .12) * w, u * (H + root) - root) for u in (.02, .22, .45, .68, .86)])
        for s_ in (1, -1):
            near = [min(range(5), key=lambda k, p=p: abs(spine[k][1] - p[1] * .94 + root * .02)) for p in ring]
            inner = [p + (spine[k] - p) * g.uniform(.30, .52) for p, k in zip(ring, near)]; dq = [d * (1 - np.clip((q[1] + root) / (H + root), 0, 1) ** 1.8 * .85) for q in inner]
            I3 = [A((q[0], q[1], s_ * e * g.uniform(.40, 1.0))) for q, e in zip(inner, dq)]; E3 = [A((p[0], p[1], 0.)) for p in ring]; S3 = [A((q[0], q[1], s_ * d * (1 - np.clip((q[1] + root) / (H + root), 0, 1) ** 1.8 * .85) * g.uniform(.95, 1.35))) for q in spine]; tr = []
            for i in range(m - 1):
                a, b, c, e = E3[i], E3[i + 1], I3[i + 1], I3[i]
                tr += [(a, b, c, [1., 1., .5]), (a, c, e, [1., .5, .5])] if i % 2 else [(a, b, e, [1., 1., .5]), (b, c, e, [1., .5, .5])]
                k, l = near[i], near[i + 1]; tr.append((e, c, S3[l], [.5, .5, .42]))
                if k != l: tr += [(e, S3[u], S3[v], [.5, .42, .42]) for u, v in ([(q, q + 1) for q in range(k, l)] if l > k else [(q, q - 1) for q in range(k, l, -1)])]
            for a, b, c, o in tr: out.append((*(M @ v + A((x, 0, z)) for v in (a, b, c)), o, M @ ((a + b + c) / 3 - A((0, 0, s_ * 5.))) + A((x, 0, z))))
    return faces(out)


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


ALL = {  # triangles, collision triangles (the fewest that leave no more than 5 % of the rock more than a metre off)
    'butte0': (throne, 26000, 4000), 'butte1': (anvil, 17000, 2100),
    'butte2': (theatre, 22000, 5700), 'sisters': (sisters, 18000, 4600), 'fin': (fin, 20000, 6600),
    'seracs': (seracs, 18000, 5500), 'ice_wall': (ice_wall, 26000, 5600), 'ice_arch': (ice_arch, 14000, 3200), 'nunatak': (nunatak, 24000, 4900),
    'colonnade': (colonnade, 26000, 0), 'colonnade_solid': (lambda: colonnade(True), 0, 6000), 'buttress': (buttress, 24000, 12000), 'sea_gate': (sea_gate, 24000, 20000), 'fang': (fang, 15000, 4400),
    'dyke': (dyke, 16000, 7300), 'glass': (glass, 9000, 4200),
    # small ones, strewn by the hundred (rim_strewn.gd)
    'drift0': (lambda: drift(3), 2600, 700), 'drift1': (lambda: drift(8), 2600, 700), 'flow0': (lambda: flow(4), 3400, 1000), 'flow1': (lambda: flow(9), 3400, 1000),
    'clinker': (lambda: clinker(6), 3000, 800), 'floes': (lambda: floes(5), 3200, 1400)}

def make(k): return ALL[k][0]()


if __name__ == '__main__':
    import monuments
    from multiprocessing import Pool
    want = sys.argv[2:] or list(ALL)
    with Pool(4) as p: got = dict(zip(want, p.map(make, want, 1)))
    monuments.write(sys.argv[1], {'rim_' + k: (lambda k=k: got[k], *ALL[k][1:]) for k in want})
