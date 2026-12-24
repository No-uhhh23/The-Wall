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
    """Four of them, shawls over their heads, the smallest a little behind: until one walks round, and they are stone."""
    h = .68; ax, G = grid((-44, -16, -27), (44, 68, 27), h); X, Y, Z = G; F = np.full(X.shape, 50.)
    for k, (x, z, r, H, bow) in enumerate([(-24, 3, 6.6, 50, .06), (-6, -4, 7.6, 63, .03), (11, 2, 6.0, 46, -.05), (26, -3, 4.8, 29, -.10)]):
        t = Y / H; px = X - x - bow * np.clip(Y - H * .5, 0, 99) - noise(ax, .03, 60 + k, 1) * 1.0; pz = Z - z + np.clip(Y - H * .66, 0, 99) * .24
        wide = np.interp(t, [-.4, 0, .20, .44, .56, .66, .73, .78, .82, .88, .94, .98, 1.], r * A([2.9, 2.15, 1.55, 1.02, 1.04, 1.24, 1.12, .84, .76, .76, .60, .34, .05]))      # skirt, waist, shoulders, a veiled head
        deep = np.interp(t, [-.4, 0, .20, .44, .56, .66, .73, .78, .82, .88, .94, .98, 1.], r * A([2.7, 2.00, 1.45, .92, .90, .86, .82, .80, .80, .80, .64, .36, .05]))
        th = np.arctan2(pz, px); fold = np.sin(th * 11 + noise(ax, .05, 90 + k, 1) * 3) * .055 * r * (1 - ss(.50, .62, t)) + np.sin(th * 5 + k) * .05 * r * (1 - ss(.70, .78, t))      # the cloth hangs in folds
        q = np.hypot(px / wide, pz / deep); one = (q - 1) * np.minimum(wide, deep) * .85 - fold
        F = smin(F, np.maximum(one, (Y - H) * .85), 1.0)
        arms = (np.sqrt((px / (r * 1.0)) ** 2 + ((Y - H * (.555 + .02 * np.abs(px) / r)) / (H * .032)) ** 2 + ((pz + r * .80) / (r * .42)) ** 2) - 1) * r * .4      # arms folded under the shawl
        F = smin(F, arms, 1.6)
        F = np.maximum(F, -(np.sqrt((px / (r * .44)) ** 2 + ((Y - H * .862) / (H * .052)) ** 2 + ((pz + r * .86) / (r * .62)) ** 2) - 1) * r * .44)      # the shadow under the shawl
    F = F * .92 - strata(ax, G, 31, (2.2, 6.5), 4.6, .26, joint=.3, miss=.02) * ss(-6, 6, Y)
    return whole(F, ax, h, .6)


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


def nunatak():
    """One tooth of dark rock: four faces, four edges like knives, every bed tipped the same way."""
    h = 1.0; ax, G = grid((-60, -20, -50), (60, 86, 50), h); X, Y, Z = G; F = np.full(X.shape, 90.)
    for k, (x, z, H, R, tw, lean) in enumerate([(0, 0, 80, 40, .3, .10), (-27, 9, 44, 26, 1.0, -.05), (25, -8, 52, 25, .75, .16), (5, 24, 31, 20, .2, .0)]):
        t = np.clip(1 - Y / H, 0, 1.6); px = X - x - lean * Y; pz = Z - z; w = R * (.10 * t + .90 * t ** 1.55); an = np.arctan2(pz, px) + tw + .18 * noise(ax, .03, 40 + k, 1, (1, .3, 1)); r = np.hypot(px, pz)
        a = np.abs(np.mod(an, np.pi / 2) - np.pi / 4); F = np.minimum(F, np.maximum(r * np.cos(np.pi / 4 - a) / .74 * (.86 + .14 * np.cos(4 * an)) - w, (Y - H) * .8) * .74)      # a square with drawn-out corners
    couloir = np.clip(.30 - np.abs(noise(ax, .055, 21, 2, (1, .10, 1))), 0, .3) * 13
    for sx, sz, d in [(.95, .3, 33), (.2, -1., 31), (-.75, .65, 36)]:      # flat scars where whole sides have come away
        F = np.maximum(F, (X * sx + Z * sz + (Y - 20) * .42 - d) * .9 / np.hypot(sx, sz))
    F = F + couloir * ss(0, 14, Y) - strata(ax, G, 22, (3.6, 9.), 11., 1.15, (.42, .12), 1.0, .8, .0) * (1 - .85 * ss(46, 58, Y)); return whole(F, ax, h, .4)


def columns(seed, foot, tall, lo, hi, h=.42, size=3., cut=None, bend=None):
    """Basalt cooled into pillars. foot(x, z) < 0 inside; tall(x, z, dice) = where a pillar broke off; bend(X, Y, Z) = where
    on the ground the pillar that passes here is rooted."""
    from scipy.spatial import cKDTree
    g = np.random.default_rng(seed); n = int(max(hi[0] - lo[0], hi[2] - lo[2]) / size) + 4; P = []
    for i in range(-n, n):
        for k in range(-n, n): P.append(((i + .5 * (k % 2)) * size + g.normal() * size * .13, k * size * .866 + g.normal() * size * .13))
    P = A(P); ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]
    GX, GZ = np.meshgrid(ax[0], ax[2], indexing='ij'); d, ix = cKDTree(P).query(np.stack([GX, GZ], -1), 2)
    edge = (d[..., 1] - d[..., 0]) * .5; c = P[ix[..., 0]]; dice = g.uniform(0, 1, len(P))[ix[..., 0]]
    top = np.where(foot(c[..., 0], c[..., 1]) < 0, tall(c[..., 0], c[..., 1], dice), -99)
    X, Y, Z = np.meshgrid(*ax, indexing='ij')
    if bend is None: E = edge[:, None, :]; T = top[:, None, :]; J = dice[:, None, :]
    else:
        x, z = bend(X, Y, Z); i = np.clip(np.rint((x - lo[0]) / h).astype(int), 0, len(ax[0]) - 1); k = np.clip(np.rint((z - lo[2]) / h).astype(int), 0, len(ax[2]) - 1); E, T, J = edge[i, k], top[i, k], dice[i, k]
    joint = np.mod(Y / 4.6 + J * 7, 1); in_ = ((Y < T - np.clip(.5 - E, 0, 1) * .8) & (E > .20 + .30 * (joint < .09))).astype('f4')
    if cut is not None: in_ *= cut(X, Y, Z, J) > 0
    F = .5 - nd.gaussian_filter(in_, 1.05); return whole(F * h * 4, ax, h, .5)


def colonnade():
    """The Organ: tall pipes in three ranks behind, stops and steps coming down before them to where one would sit and play."""
    foot = lambda x, z: np.maximum(np.abs(x) / 36 + np.clip(-z - 6, 0, 99) / 16 - 1, np.abs(z) / 15.5 - 1)
    def tall(x, z, r):
        back = 19 + 12 * np.cos(np.abs(np.mod(x + 12, 24) - 12) / 12 * np.pi) * .55 + 9 * np.exp(-(x / 11) ** 2); step = 12.5 - (6.5 - z) * 1.02
        t = np.where(z > 5.5, back + (r - .5) * 3 - 9 * (r > .93), step + (r - .5) * 1.8 + 6 * (r > .95)); return np.maximum(t - 11 * ss(26, 37, np.abs(x)), .8 + 2 * r)
    return columns(3, foot, tall, (-44, -9, -21), (44, 44, 24), .46, 2.9, None, lambda X, Y, Z: (X / (1 + np.clip(Y - 8, 0, 60) * .0042), Z - np.clip(Y - 12, 0, 60) * .10))


def buttress():
    """Pillars laid bare in a steep wall: they climb it in broken steps and go back into it at both ends. The wall falls 1.6 m a metre towards +z; the origin lies on it."""
    foot = lambda x, z: np.maximum(z - 11 - 4 * np.sin(x * .23 + 1) - 2.5 * np.sin(x * .61), np.abs(x) - 31)
    tall = lambda x, z, r: 9.5 + 3.5 * np.sin(x * .19) - 1.6 * z - 15 * (np.abs(x) / 31) ** 2.5 + 9 * (np.round(r * 4) / 4 - .5) - 9 * (r > .84)
    # (the bake turns z round)
    return columns(14, lambda x, z: foot(x, -z), lambda x, z, r: tall(x, -z, r), (-34, -34, -21), (34, 48, 14), .5, 3.3)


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
    """Obsidian: blades that split without grain, each struck hollow where a flake went, one of them split in two."""
    rel = lambda ax, X, Y, Z: noise(ax, .9, 72, 1) * .02
    it = [(-2.0, 0, .3, .12, 4.4, 1.6, 27, .05), (2.6, 1.2, .5, .34, 3.6, 1.3, 21, .05), (-6.5, -2, 3.4, .42, 3.4, 1.2, 17, .06), (7.5, -3, .1, .62, 3.0, 1.1, 14.5, .05), (0, 6.5, 1.6, .55, 3.0, 1.1, 14, .06), (-1, -6, 4.6, .60, 2.9, 1.1, 13, .06),
          (-10, 3, 2.7, .85, 2.4, .9, 10, .08), (10, 5, .8, .95, 2.3, .9, 9.5, .08), (4, -8.5, 5.3, .90, 2.1, .8, 8, .1), (-6, 9, 2.1, .95, 2.0, .8, 7.5, .1), (13, -1, -.1, 1.15, 1.8, .7, 7, .1)]
    keep = noise
    def scooped(ax, X, Y, Z):
        g = np.random.default_rng(77); S = np.zeros(X.shape)
        for x, z, yaw, lean, w, d, H, tip in it[:6]:
            for j in range(5):
                u = g.uniform(.15, .62) * H; R = g.uniform(3.0, 5.5); side = 1 if j % 2 else -1; q = d * (1 - (1 - tip) * (u / H) ** 1.6); o = (q + R - g.uniform(.25, .55)) * side; al = g.uniform(-.5, .5) * w
                a, b = al * np.cos(lean) + u * np.sin(lean), o; cx, cz = x + a * np.cos(yaw) - b * np.sin(yaw), z + a * np.sin(yaw) + b * np.cos(yaw); cy = u * np.cos(lean) - al * np.sin(lean)
                S = np.maximum(S, np.clip(R - np.sqrt((X - cx) ** 2 + (Y - cy) ** 2 + (Z - cz) ** 2), 0, .7))
        return S * 1.2 + rel(ax, X, Y, Z)
    return shards(it, (-23, -8, -20), (25, 30, 20), .36, 9, 3, .9, .10, scooped, True)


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
    'butte0': (throne, 26000, 1600), 'butte1': (anvil, 17000, 1100),
    'butte2': (theatre, 22000, 1300), 'sisters': (sisters, 18000, 1500), 'fin': (fin, 20000, 2200),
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
