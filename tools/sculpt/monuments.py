"""Bones, rock and standing stones for the land beyond the Wall
(scripts/beyond/beyond_monuments.gd). Same soft volumes as the animals, plus
noise carved into the field, so ledges, chips and cracks are real relief.

  bash tools/sculpt/bake_monuments.sh            all of them
  bash tools/sculpt/bake_monuments.sh skull rib  only these

x right, y up, f forward (the game's -Z). One unit is not a metre here: the
game scales each piece.
"""
import sys
from sculpt import *

L = Loft


def noise(ax, freq, seed, octaves=3, stretch=(1, 1, 1)):
    """Smooth noise over a grid, about -1..1."""
    out, amp, tot = 0, 1., 0
    for o in range(octaves):
        rng = np.random.default_rng(seed * 31 + o); size = 48
        T = rng.uniform(-1, 1, (size,) * 3)
        c = [np.mod(a * freq * 2 ** o * stretch[i] + 17.3 * i, size) for i, a in enumerate(ax)]
        out = out + amp * nd.map_coordinates(T, np.meshgrid(*c, indexing='ij'), order=1, mode='grid-wrap')
        tot += amp; amp *= .5
    return out / tot * 1.6


def mesh(a, h, lo, hi, relief=None, mirror=False, soft=.7):
    if mirror:
        n0 = int(round(-lo[0] / h)); lo = (-n0 * h, lo[1], lo[2])
        ax, F = a.field(h, lo, hi); half = F[n0:]
        F = np.concatenate([half[:0:-1], half], 0); o = A([-(half.shape[0] - 1) * h, lo[1], lo[2]])
        ax = [o[0] + np.arange(F.shape[0]) * h, ax[1], ax[2]]
    else:
        ax, F = a.field(h, lo, hi); o = A(lo)
    if relief is not None: F = F + relief(ax, F)
    F = nd.gaussian_filter(F, soft)
    for i in range(3):                       # never an open edge
        s = [slice(None)] * 3
        for e in (0, -1): s[i] = e; F[tuple(s)] = np.maximum(F[tuple(s)], .01)
    V, I = nets(F)
    G = [nd.sobel(F, i) for i in range(3)]
    samp = lambda X, v: nd.map_coordinates(X, v.T, order=1, mode='nearest')
    nb = adjacency(I, len(V)); V = V * .4 + .6 * nb(V)
    N = np.stack([samp(g, V) for g in G], 1); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    cav = np.clip(samp(F, V + N * 4) / (4 * h), 0, 1) * .5 + np.clip(samp(F, V + N * 10) / (10 * h), 0, 1) * .5
    return o + V * h, N, I, cav


def skull():
    a = Animal("skull"); add = lambda s, k=.04, cut=False: a.add("b", s, k, cut=cut)
    add(Ball((0, 1.16, -.28), (.60, .52, .74)), .1)
    add(Ball((.30, 1.20, -.62), (.30, .34, .34)), .15)
    add(L([(0, 1.02, .05, .52, .36, .36), (0, .86, .48, .43, .30, .25), (0, .74, .84, .33, .23, .20), (0, .68, 1.06, .24, .15, .15)]), .14)
    add(L([(0, 1.22, .50, .12, .09, .09), (.24, 1.25, .50, .12, .10, .10), (.46, 1.13, .36, .10, .09, .09), (.58, .98, .20, .07, .08, .08)]), .08)
    add(L([(.34, .76, .62, .09, .09, .08), (.52, .72, .34, .075, .085, .08), (.62, .74, .02, .06, .075, .07), (.56, .82, -.28, .07, .08, .08)]), .06)
    add(Ball((.60, .99, .02), (.13, .19, .25)), .07, True)
    add(Ball((.30, 1.00, .60), (.165, .145, .34)), .05, True)
    add(Ball((.30, .98, .40), (.12, .11, .22)), .06, True)
    add(L([(.07, 1.00, .84, .045, .05, .05), (.085, .86, 1.02, .065, .08, .07), (.06, .77, 1.16, .05, .05, .05)]), .03, True)
    add(Ball((0, .52, -.05), (.34, .24, .62)), .1, True)                       # hollow below
    for i in range(8):                                                         # upper teeth
        t = i / 7; x = .06 + .28 * np.sin(t * 1.5); f = 1.10 - .62 * t ** 1.35; big = 1.7 if i == 2 else (1.0 if i != 5 else .55)
        add(L([(x, .62, f, .045, .042, .042), (x * 1.04, .53, f + .01, .040, .038, .038), (x * 1.03, .53 - .13 * big, f - .01, .012, .012, .012)]), .014)
    add(L([(.58, .70, -.16, .06, .10, .09), (.56, .40, -.06, .065, .16, .15), (.46, .15, .30, .07, .12, .10), (.30, .08, .78, .07, .10, .09), (.10, .07, 1.06, .09, .09, .08), (0, .07, 1.08, .09, .09, .08)]), .05)
    for i in range(7):
        if i == 4: continue
        t = i / 6; x = .07 + .31 * np.sin(t * 1.4); f = 1.07 - .62 * t ** 1.3; big = 1.6 if i == 1 else 1.
        add(L([(x, .14, f, .042, .04, .04), (x, .22, f, .036, .034, .034), (x, .24 + .09 * big, f - .01, .011, .011, .011)]), .012)
    add(L([(.34, 1.50, -.30, .17, .17, .17), (.62, 1.76, -.46, .145, .145, .145), (.98, 1.84, -.42, .115, .115, .115), (1.22, 1.66, -.12, .08, .08, .08), (1.26, 1.38, .16, .045, .045, .045), (1.20, 1.22, .34, .012, .012, .012)]), .06)
    def relief(ax, F):
        n = noise(ax, 5, 3, 4); crack = np.abs(noise(ax, 2.3, 8, 3))
        X, Y, Z = np.meshgrid(*ax, indexing='ij')
        ring = np.sin(np.hypot(X, Z + .2) * 46 + n * 2) * .010 * np.clip((np.abs(X) - .55) * 5, 0, 1) * (Y > 1.15)
        hole = np.clip(.16 - np.sqrt((X + .25) ** 2 + (Y - 1.62) ** 2 + (Z + .35) ** 2) + n * .05, 0, .2)
        return n * .012 + np.clip(.05 - crack, 0, .05) * .5 + ring + hole * 1.3
    return mesh(a, .0165, (-.02, -.12, -1.2), (1.42, 2.1, 1.32), relief, True)


def vertebra():
    a = Animal("vertebra"); add = lambda s, k=.06, cut=False: a.add("b", s, k, cut=cut)
    add(L([(0, 0, -.52, .40, .34, .34), (0, 0, -.40, .43, .37, .37), (0, 0, 0, .30, .26, .27), (0, 0, .40, .43, .37, .37), (0, 0, .52, .40, .34, .34)]), .05)
    add(L([(.20, .05, .10, .13, .17, .16), (.62, .12, .02, .10, .13, .12), (.98, .24, -.10, .09, .11, .10)]), .10)
    add(Ball((1.00, .25, -.11), (.13, .15, .17)), .06)
    add(L([(.12, .26, -.2, .07, .10, .10), (.20, .52, -.36, .06, .08, .08), (.16, .70, -.52, .03, .05, .05)]), .07)
    add(Ball((0, .02, .62), (.30, .25, .12)), .06, True); add(Ball((0, .02, -.62), (.30, .25, .12)), .06, True)
    def relief(ax, F):
        n = noise(ax, 6, 5, 4); return n * .022 + np.clip(.05 - np.abs(noise(ax, 3, 9, 3)), 0, .05) * .5
    return mesh(a, .022, (-.02, -.55, -.75), (1.25, .95, .75), relief, True)


RIB = [(0, .06, .06, .085, .075, .075), (.0, .0, .22, .075, .055, .055), (.02, .03, .50, .085, .050, .050), (.06, .28, .88, .095, .048, .048),
       (.12, .70, 1.04, .095, .045, .045), (.19, 1.12, .95, .088, .041, .041), (.26, 1.44, .70, .078, .037, .037), (.31, 1.63, .36, .062, .032, .032), (.33, 1.68, .10, .030, .020, .020)]


def rib(rows=RIB, end=None, seed=4):
    a = Animal("rib"); a.add("b", L(rows), .02)
    def relief(ax, F):
        n = noise(ax, 7, seed, 4); fib = noise(ax, 3, seed + 3, 2, (9, 1.2, 1.2))
        d = n * .012 + fib * .004 + np.clip(.05 - np.abs(noise(ax, 2.6, seed + 6, 3)), 0, .05) * .3
        if end:                              # snapped off, splintered
            X, Y, Z = np.meshgrid(*ax, indexing='ij')
            d = d + np.maximum(0, (Y - end) * .9 + noise(ax, 4, seed + 9, 2, (7, .6, .6)) * .10)
        return d
    return mesh(a, .0125, (-.16, -.12, -.10), (.50, 1.80, 1.18), relief)


def arch():
    a = Animal("arch"); add = lambda s, k=.12, cut=False: a.add("b", s, k, cut=cut)
    add(L([(0, -.36, -.98, .40, .40, .46), (.0, .20, -.90, .28, .27, .30), (.02, .75, -.80, .21, .19, .23), (.03, 1.28, -.58, .23, .24, .20), (.02, 1.63, -.24, .17, .17, .17),
           (0, 1.72, .10, .14, .14, .15), (-.02, 1.60, .44, .17, .18, .18), (-.01, 1.22, .70, .20, .20, .22), (0, .70, .82, .23, .25, .20), (0, .20, .94, .34, .38, .26), (0, -.36, .98, .42, .46, .34)]), .1)
    add(Ball((.10, -.12, -1.16), (.30, .34, .30))); add(Ball((-.16, -.16, 1.30), (.34, .42, .34))); add(Ball((.24, -.22, .84), (.30, .30, .34)))
    add(Ball((-.30, -.28, -.62), (.26, .24, .26))); add(L([(.0, 1.70, -.42, .12, .12, .12), (.02, 1.92, -.48, .07, .10, .10), (.03, 2.02, -.50, .04, .06, .06)]), .08)
    def relief(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij')
        big = noise(ax, 2.2, 11, 2); n = noise(ax, 7, 12, 4)
        y = Y + big * .05 + Z * .05
        beds = np.random.default_rng(5).uniform(-1, 1, 64); c = (y + 1) * 15; i = np.floor(c).astype(int) % 64; t = c - np.floor(c)
        s = np.clip((t - .72) / .28, 0, 1); s = s * s * (3 - 2 * s); bed = beds[i] * (1 - s) + beds[(i + 1) % 64] * s
        flute = np.abs(noise(ax, 4.5, 15, 2, (1, .22, 1)))
        block = np.abs(noise(ax, 3.1, 27, 2)); patch = np.clip(noise(ax, 1.6, 29, 1) + .35, 0, 1)      # beds weather out only in places
        return big * .10 - np.clip(block, 0, .5) * .10 + n * .024 + bed * .015 * patch - np.clip(flute, 0, .4) * .07 + .03 + np.clip(.05 - np.abs(noise(ax, 2.4, 19, 2)), 0, .05) * .6 - .012
    return mesh(a, .0125, (-.82, -.42, -1.6), (.82, 2.15, 1.8), relief, soft=.6)


def stone(seed, w, d, lean=0., spiral=False, notch=False):
    """A standing stone one unit tall, foot sunk to -.25."""
    rng = np.random.default_rng(seed); h = .0085
    lo, hi = (-w - .1, -.28, -d - .1), (w + .1, 1.08, d + .1); ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]
    X, Y, Z = np.meshgrid(*ax, indexing='ij'); t = np.clip(Y, 0, 1); X = X - lean * t
    n = noise(ax, 3, seed, 2)
    k = 7.; W, D = w * (1 - .34 * t ** 1.6 + .10 * n), d * (1 - .25 * t ** 1.4)
    F = ((np.abs(X) / W) ** k + (np.abs(Z) / D) ** k) ** (1 / k) * min(w, d) - min(w, d)
    F = np.maximum(F, Y - 1. + .25 * (X / w) * rng.uniform(-1, 1) + .06 * n); F = np.maximum(F, -.26 - Y)
    for _ in range(9):                       # split faces
        v = rng.normal(size=3) * (1, .55, 1); v /= np.linalg.norm(v); v[1] = abs(v[1])
        r = abs(v[0]) * w + abs(v[2]) * d + v[1] * .5; q = X * v[0] + (Y - .5) * v[1] + Z * v[2] - r * rng.uniform(.80, .98)
        F = np.maximum(F, q)
    F = F + noise(ax, 9, seed + 1, 4) * .012 + np.clip(.06 - np.abs(noise(ax, 3.5, seed + 2, 3)), 0, .06) * .28
    if notch: F = np.maximum(F, .10 - np.hypot(Y - .70, X - .02) )                                            # a holed stone
    if spiral:
        for cx, cy, R, sg in ((0.0, .60, .115, 1), (.03, .36, .075, -1)):
            r = np.hypot(X - cx, Y - cy); th = np.arctan2(Y - cy, X - cx) * sg
            f = np.abs(np.mod(r / .030 - th / (2 * np.pi), 1) - .5) * 2
            F = F + np.clip(f - .45, 0, .4) * .030 * (r < R) * (Z > 0)
    F = nd.gaussian_filter(F, .8)
    for i in range(3):
        s = [slice(None)] * 3
        for e in (0, -1): s[i] = e; F[tuple(s)] = np.maximum(F[tuple(s)], .01)
    V, I = nets(F); G = [nd.sobel(F, i) for i in range(3)]
    samp = lambda M, v: nd.map_coordinates(M, v.T, order=1, mode='nearest')
    nb = adjacency(I, len(V)); V = V * .5 + .5 * nb(V)
    N = np.stack([samp(g, V) for g in G], 1); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    cav = np.clip(samp(F, V + N * 4) / (4 * h), 0, 1) * .6 + .4
    return A(lo) + V * h, N, I, cav


def mound():
    """The broken rock the Beacon grows out of."""
    a = Animal("mound"); add = lambda s, k=.16: a.add("b", s, k); rng = np.random.default_rng(3)
    add(Ball((0, -.25, 0), (1.0, .62, 1.0)))
    for i in range(9):
        t = 2 * np.pi * i / 9 + rng.uniform(-.3, .3); c, s = np.cos(t), np.sin(t); H = rng.uniform(.3, .95); r = rng.uniform(.20, .32)
        add(L([(c * .62, -.1, s * .62, r * 1.5, r * 1.5, r * 1.5), (c * .74, H * .5, s * .74, r, r, r), (c * .90, H, s * .90, r * .3, r * .3, r * .3)]), .06)
    def relief(ax, F):
        n = noise(ax, 3, 21, 2); m = noise(ax, 9, 22, 4); e = np.abs(noise(ax, 4, 23, 2, (1, .45, 1)))
        X, Y, Z = np.meshgrid(*ax, indexing='ij'); d = n * .07 + m * .024 - np.clip(e, 0, .4) * .10 + .01
        g = np.random.default_rng(6)           # split like slate: each spur keeps a few flat faces
        for i in range(34):
            v = g.normal(size=3) * (1, .5, 1); v /= np.linalg.norm(v); v[1] = abs(v[1]); q = X * v[0] + Y * v[1] + Z * v[2] - g.uniform(.80, 1.02) - .12 * v[1]
            d = np.maximum(d, np.minimum(q, .25) - F)
        return d
    return mesh(a, .021, (-1.45, -.5, -1.45), (1.45, 1.35, 1.45), relief, soft=.6)


def solid(F, lo, h, soft=.7):
    """Mesh of a field computed straight on a grid."""
    F = nd.gaussian_filter(F, soft)
    for i in range(3):
        s = [slice(None)] * 3
        for e in (0, -1): s[i] = e; F[tuple(s)] = np.maximum(F[tuple(s)], .01)
    V, I = nets(F); G = [nd.sobel(F, i) for i in range(3)]
    samp = lambda M, v: nd.map_coordinates(M, v.T, order=1, mode='nearest')
    nb = adjacency(I, len(V)); V = V * .5 + .5 * nb(V)
    N = np.stack([samp(g, V) for g in G], 1); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    cav = np.clip(samp(F, V + N * 4) / (4 * h), 0, 1) * .5 + np.clip(samp(F, V + N * 9) / (9 * h), 0, 1) * .5
    return A(lo) + V * h, N, I, cav


def grid(lo, hi, h):
    ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]
    return ax, np.meshgrid(*ax, indexing='ij')


def wear(ax, seed, chips=.05, fine=.012):
    """Weathering for carved stone and old iron: chips out of it, grain, a few cracks."""
    c = noise(ax, 2.6, seed, 2)
    return np.clip(c - .35, 0, .5) * chips * 2 + noise(ax, 9, seed + 1, 4) * fine + np.clip(.05 - np.abs(noise(ax, 2.1, seed + 2, 3)), 0, .05) * .45


def giant_head():
    """A stone king, buried to the beard."""
    a = Animal("head"); add = lambda s, k=.06, cut=False: a.add("b", s, k, cut=cut)
    add(Ball((0, .36, -.14), (.76, .86, .90)), .1); add(Ball((0, -.34, .18), (.60, .62, .62)), .2); add(Ball((0, -.80, .52), (.25, .21, .22)), .12)
    add(L([(0, -.5, -.2, .48, .5, .45), (0, -1.3, -.2, .55, .55, .5), (0, -1.75, -.2, .8, .6, .6)]), .12)                       # neck
    add(Ball((.42, -.04, .52), (.23, .15, .22)), .12)                                                                          # cheekbone
    add(L([(0, .36, .80, .10, .085, .08), (.20, .42, .78, .10, .09, .085), (.42, .40, .64, .09, .085, .08), (.60, .27, .42, .06, .06, .06)]), .05)   # brow
    add(Ball((.30, .20, .86), (.19, .115, .17)), .05, True); add(Ball((.29, .185, .66), (.155, .115, .115)), .012)
    add(L([(.12, .20, .755, .03, .022, .02), (.28, .285, .80, .04, .026, .022), (.46, .20, .66, .03, .02, .02)]), .015)          # lids
    add(L([(.13, .15, .75, .02, .018, .016), (.28, .095, .775, .03, .02, .018), (.45, .16, .66, .02, .016, .016)]), .015)
    add(L([(0, .40, .80, .085, .08, .08), (0, .18, .91, .085, .09, .10), (0, -.02, 1.02, .11, .10, .12), (0, -.12, 1.04, .13, .085, .12), (0, -.17, .93, .13, .05, .08)]), .04)
    add(Ball((.115, -.12, .92), (.075, .07, .095)), .03); add(Ball((.06, -.19, .95), (.04, .035, .05)), .015, True)
    add(L([(0, -.37, .83, .09, .045, .04), (.13, -.36, .82, .07, .04, .035), (.25, -.42, .72, .03, .02, .02)]), .025)            # lips
    add(L([(0, -.49, .82, .09, .05, .05), (.14, -.48, .79, .07, .04, .04), (.25, -.43, .72, .03, .02, .02)]), .025)
    add(L([(0, -.425, .90, .05, .012, .012), (.14, -.42, .87, .05, .012, .012), (.27, -.44, .76, .03, .010, .010)]), .012, True)
    add(L([(.03, -.27, .90, .07, .05, .05), (.20, -.30, .86, .08, .06, .06), (.36, -.44, .72, .08, .06, .06), (.42, -.68, .62, .06, .06, .06), (.40, -.90, .60, .025, .03, .03)]), .03)   # moustache
    for x, f, w, e in ((.07, .74, .12, 0), (.24, .68, .12, .06), (.41, .52, .12, .14), (.54, .30, .11, .22), (.60, .05, .10, .3)):  # beard, lock by lock
        add(L([(x, -.62 + e, f, w * .8, .11, .10), (x * 1.05, -.95 + e, f + .07, w, .12, .10), (x * 1.02, -1.30 + e * .6, f + .03, w * .9, .11, .10), (x * 1.1, -1.62 + e * .4, f + .06, w * .35, .05, .05)]), .03)
    add(Ball((.77, .10, -.06), (.075, .25, .15)), .03); add(Ball((.84, .12, -.02), (.05, .15, .08)), .03, True); add(Ball((.79, -.16, -.02), (.06, .08, .07)), .03)
    add(Ball((0, .82, -.13), (.83, .27, .95)), .10)                                                                            # hair bound under the crown
    for k in range(7):                                                                                                         # and falling down his back, lock by lock
        th = np.radians(101 + k * 13); x, z = .77 * np.sin(th), -.14 + .90 * np.cos(th); w = .15 + .02 * (k % 2); e = .10 * (k % 3)
        add(L([(x * .85, .62, z * .9, w, .12, w), (x, .30, z, w, .14, w), (x * 1.05, -.15, z * 1.04, w * 1.05, .14, w), (x * .98, -.62, z * .98, w * .95, .14, w * .9), (x * 1.02, -1.15 - e, z * 1.0, w * .75, .12, w * .7), (x * 1.04, -1.5 - e, z * 1.02, .05, .05, .05)]), .035)
    def relief(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij')
        r = np.hypot(X / .83, (Z + .13) / .97); th = np.arctan2(X, Z + .13)
        y = Y - .06 * np.cos(th) - .74
        p = np.abs(np.mod(th / (2 * np.pi) * 9 + .5, 1) - .5) * 2; i = np.floor(th / (2 * np.pi) * 9 + .5) % 9
        top = .20 + .52 * np.clip(1 - p * 1.35, 0, 1) ** .8 * np.take(np.array([1., 1., .35, .9, 1., .25, 1., .8, 1.]), i.astype(int))
        band = np.maximum((np.abs(r - 1.02 - .10 * np.clip(y, 0, 1)) - .065) * .85, np.maximum(-y, (y - top) * .62))
        band = np.minimum(band, np.maximum((np.abs(r - 1.05) - .075) * .85, np.abs(y - .035) - .035))
        band = np.maximum(band, .055 - np.hypot(p * .30, y - .13) * 1.0) if False else band
        gem = np.sqrt((X / 1.) ** 2 + ((y - .17) / 1.3) ** 2 + (Z - .93) ** 2) - .10
        G = np.minimum(np.minimum(F, band), gem)
        hair = np.clip((np.abs(X) - .50) * 6, 0, 1) * (Y < .7) + (Y < -.55) * np.clip((Z + .2) * 3, 0, 1)
        n = noise(ax, 2.5, 60, 2)
        strands = np.abs(np.sin((X * 26 + Z * 22 + n * 2.2) * 1.0)) * .020 * np.clip(hair, 0, 1)
        beds = noise(ax, 1.1, 63, 2, (.35, 5, .35))                # wind has found the soft layers in the stone
        G = G + strands + beds * .016 + wear(ax, 64, .07)
        v = A([.75, .55, -.35]); v /= np.linalg.norm(v)           # a slab has come off the crown behind one ear
        return np.maximum(G, X * v[0] + Y * v[1] + Z * v[2] - 1.12 + n * .10) - F
    return mesh(a, .0165, (-.02, -1.5, -1.35), (1.18, 1.72, 1.36), relief, True, soft=.6)


def giant_hand():
    """Reaching up out of the sand, fingers half closed (a right hand, palm forward)."""
    a = Animal("hand"); add = lambda s, k=.05, cut=False: a.add("b", s, k, cut=cut)
    add(L([(0, -1.4, -.06, .34, .30, .30), (0, -.75, -.04, .30, .25, .25), (0, -.30, 0, .31, .23, .22), (0, .05, 0, .45, .23, .20), (-.01, .45, .0, .53, .19, .18), (-.01, .66, .0, .49, .15, .15)]), .06)
    add(Ball((.32, .02, .13), (.20, .34, .17)), .09); add(Ball((-.32, -.02, .10), (.17, .34, .15)), .09)                        # heel and ball of the palm
    F4 = [(-.40, .60, .78, .105, .55), (-.14, .68, .96, .118, .42), (.13, .70, 1.04, .122, .34), (.39, .66, .95, .118, .46)]     # x, y, length, girth, curl
    for x, y, ln, g, cu in F4:
        pts, p, ang = [], A([x, y - .12, 0.]), 0.
        sp = x * .16
        rows = [(*p, g, g * 1.05, g)]
        for j, (seg, bend) in enumerate(((.46, .35), (.31, 1.0), (.24, .8))):
            for s in (.5, 1.):
                ang += cu * bend * .5
                p = p + A([sp * .5 * seg, np.cos(ang), np.sin(ang)]) * (ln * seg * .5 + (.06 if j == 0 else 0))
                k = g * (1.04 if s == 1. else .90) * (1 - .10 * j)
                rows.append((*p, k, k, k))
        rows.append((*(p + A([0, np.cos(ang), np.sin(ang)]) * .05), g * .55, g * .5, g * .5))
        add(L(rows), .035)
        add(Ball((x, y + .02, -.12), (.10, .11, .07)), .05)                                                                     # knuckle
    add(L([(.34, -.12, .06, .16, .15, .15), (.58, .16, .16, .15, .14, .14), (.74, .44, .28, .125, .12, .12), (.80, .62, .36, .13, .125, .12), (.82, .82, .48, .11, .10, .10), (.81, .93, .55, .05, .05, .05)]), .07)
    add(L([(-.46, .42, .25, .30, .018, .018), (0, .36, .25, .30, .018, .018), (.44, .50, .24, .20, .018, .018)]), .03, True)      # lines of the palm
    def relief(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij')
        cuff = np.maximum(np.abs(np.hypot(X, Z * 1.15 + .02) - .40) - .075, np.abs(Y + .62 - .03 * np.cos(X * 9)) - .16)        # a broad arm ring
        rim = np.maximum(np.abs(np.hypot(X, Z * 1.15 + .02) - .44) - .075, np.abs(np.abs(Y + .62) - .14) - .035)
        G = np.minimum(np.minimum(F, cuff), rim)
        gone = Y - 1.22 + (X + .14) * .8 + noise(ax, 5, 80, 2) * .08
        G = np.where((X < .0) & (X > -.29) & (Y > .9), np.maximum(G, gone), G)                                                    # one finger lost
        return G + noise(ax, 1.1, 83, 2, (.35, 5, .35)) * .014 + wear(ax, 84, .06) - F
    return mesh(a, .0165, (-.80, -1.3, -.62), (1.06, 1.95, 1.0), relief, soft=.6)


def giant_sword():
    """Driven into the dune point first; the hilt is what you see."""
    lo, hi, h = (-.62, -.1, -.2), (.62, 2.75, .2), .0115; ax, (X, Y, Z) = grid(lo, hi, h)
    w = .23 - .035 * np.clip(Y / 1.7, 0, 1) * -1; n = noise(ax, 6, 90, 2)
    edge = np.clip(noise(ax, 5, 91, 2, (0.2, 1, .2)) - .45, 0, 1) * .22
    thick = .062 * (1 - np.clip(np.abs(X) / w, 0, 1) ** 2.2) + .004 - .026 * np.clip(1 - (X / .055) ** 2, 0, 1)
    blade = np.maximum(np.maximum((np.abs(X) - w + edge), (np.abs(Z) - thick) * .8), Y - 1.75)
    yy = Y - 1.78 + .24 * np.clip(np.abs(X), 0, .6) ** 2
    guard = np.sqrt((np.maximum(np.abs(X) - .47, 0)) ** 2 + yy ** 2 + (Z * .9) ** 2) - (.072 + .035 * np.clip((np.abs(X) - .38) * 8, 0, 1))
    boss = np.sqrt((X / 1.25) ** 2 + (Y - 1.78) ** 2 + (Z / .9) ** 2) - .125
    grip = np.maximum(np.hypot(X, Z) - (.062 + .012 * np.sin(np.pi * np.clip((Y - 1.85) / .6, 0, 1)) + .009 * np.sin(Y * 95 + np.arctan2(Z, X))), np.abs(Y - 2.15) - .33)
    pom = np.sqrt(X ** 2 + (Y - 2.55) ** 2 + (Z / .72) ** 2) - .125; pom = np.maximum(pom, -(np.sqrt(X ** 2 + (Y - 2.55) ** 2 + (np.abs(Z) - .10) ** 2) - .062))
    F = np.minimum.reduce([blade, guard, boss, grip, pom]) + noise(ax, 14, 92, 3) * .004 + np.clip(n - .35, 0, 1) * .012
    return solid(F, lo, h, .6)


def giant_hammer():
    """The head of a smith's hammer, x along its length."""
    lo, hi, h = (-1.2, -.72, -.72), (1.2, .72, .72), .017; ax, (X, Y, Z) = grid(lo, hi, h); ux = np.abs(X)
    s = .40 + .07 * np.clip((ux - .45) * 5, 0, 1) - .10 * np.clip((ux - .86) / .20, 0, 1) ** 2
    s = s + .045 * np.exp(-((ux - .52) / .05) ** 2) + .03 * np.exp(-((ux - .30) / .03) ** 2)
    oc = np.maximum(np.maximum(np.abs(Y), np.abs(Z)), (np.abs(Y) + np.abs(Z)) * .78)
    F = np.maximum(oc - s, ux - 1.05)
    collar = np.maximum(np.hypot(X, Z) - .27, np.abs(Y) - .56); F = np.minimum(F, collar)
    rune = np.abs(np.hypot(X, (np.abs(Z) - .0) * 0 + Y * 1.0) - .19)                                                               # a ring cut in each cheek
    F = F + np.clip(.035 - rune, 0, .035) * .7 * (np.abs(Z) > .36)
    mush = np.clip(noise(ax, 5, 95, 2), -.3, .6) * .05 * np.clip((ux - .8) * 5, 0, 1)                                              # faces mushroomed by use
    return solid(F - mush * .6 + wear(ax, 96, .018, .006), lo, h, .6)


def giant_anvil():
    lo, hi, h = (-1.35, -.1, -.62), (2.0, 1.34, .62), .0185; ax, (X, Y, Z) = grid(lo, hi, h)
    t = np.clip(Y / 1.2, 0, 1)
    Lx = .82 - .40 * np.sin(np.pi * np.clip(t * 1.25, 0, 1)) ** 1.3 + .26 * np.clip((t - .62) / .2, 0, 1); Lz = .50 - .25 * np.sin(np.pi * np.clip(t * 1.25, 0, 1)) ** 1.3 - .10 * np.clip((t - .62) / .2, 0, 1)
    q = np.stack([np.abs(X + .10) - Lx, np.abs(Z) - Lz, np.abs(Y - .6) - .6]); r = .05
    body = np.linalg.norm(np.maximum(q + r, 0), axis=0) + np.minimum((q + r).max(0), 0) - r
    u = np.clip((X - .70) / 1.15, 0, 1); rad = .30 * np.sqrt(np.maximum(1 - u, 0)) * (1 - .12 * u)
    horn = np.maximum(np.maximum((np.hypot(Z, (Y - .96 - .10 * u) * 1.1) - rad) * .8, .55 - X), np.maximum(X - 1.88, Y - 1.2))
    k = .06; hh = np.clip(.5 + .5 * (body - horn) / k, 0, 1); F = body * (1 - hh) + horn * hh - k * hh * (1 - hh)
    hole = np.maximum(np.maximum(np.abs(X + .86) - .075, np.abs(Z) - .075), 1.0 - Y); F = np.maximum(F, -hole)
    F = np.maximum(F, -(np.hypot(X + .2, np.maximum(0, .02 - Y)) - .0) * 0 - 1) ; foot = .26 - np.hypot(X + .1, Y + .06); F = np.maximum(F, foot)
    dent = np.clip(noise(ax, 4.5, 98, 2) - .1, 0, .5) * .045 * (Y > 1.0)
    return solid(F + dent + wear(ax, 99, .05, .008), lo, h, .7)


def ice_fall():
    """A waterfall stopped by the cold: x across, y up 0..3, facing -Z."""
    a = Animal("fall"); add = lambda s, k=.07: a.add("b", s, k); rng = np.random.default_rng(12)
    for i in range(17):                                             # the sheet behind
        x = -.80 + .1 * i + rng.uniform(-.03, .03); top = 3.0 - .28 * abs(x) ** 2 + rng.uniform(-.05, .05); b = rng.uniform(-.03, .05)
        add(L([(x * .86, top, -.30, .07, .07, .07), (x * .90, top - .12, -.06, .09, .08, .08), (x * .95, 2.1, .02 + b, .10, .09, .09), (x, 1.2, .05 + b, .12, .11, .11), (x * 1.08, .45, .10 + b, .14, .13, .13), (x * 1.2, -.1, .20, .19, .18, .18)]), .06)
    for i in range(30):                                             # columns and icicles in front, some never reached the pool
        x = rng.uniform(-.82, .82); top = rng.choice([2.9, 2.55, 2.0, 1.5, 1.05]) - .2 * x * x + rng.uniform(-.1, .1); ln = rng.uniform(.4, 1.3); w = rng.uniform(.045, .095); f = .10 + .05 * rng.uniform(0, 1) + (3 - top) * .05
        end = max(top - ln, -.1); full = end < .05
        add(L([(x, top, f - .10, w * .7, w * .7, w * .7), (x, top - .1, f, w * 1.2, w * 1.2, w * 1.2), (x * 1.01, top - ln * .45, f + .05, w, w, w), (x * 1.02, top - ln * .8, f + .06, w * (.9 if full else .5), w * .9, w * .9), (x * 1.02, end, f + .06, w * (1.8 if full else .06), w * (1.8 if full else .06), w * (1.8 if full else .06))]), .035)
    for i in range(16):                                             # frozen spray heaped at the foot
        x = rng.uniform(-1.1, 1.1); add(Ball((x, rng.uniform(-.12, .05), rng.uniform(.15, .62)), (rng.uniform(.14, .30), rng.uniform(.10, .24), rng.uniform(.14, .26))), .09)
    for y in (2.35, 1.62, .95):                                     # ledges it broke over
        for i in range(8): add(Ball((-.75 + .21 * i + rng.uniform(-.05, .05), y + rng.uniform(-.07, .07), .08), (.15, .07, .12)), .07)
    def relief(ax, F):
        return noise(ax, 5, 41, 3, (1.6, .16, 1.6)) * .022 + noise(ax, 6, 44, 3, (.5, 1.5, .5)) * .010
    return mesh(a, .019, (-1.5, -.22, -.42), (1.5, 3.14, 1.0), relief, soft=.6)


ALL = {"giant_head": (giant_head, 52000, 2600), "giant_hand": (giant_hand, 26000, 1800), "giant_sword": (giant_sword, 11000, 500), "giant_hammer": (giant_hammer, 12000, 400), "giant_anvil": (giant_anvil, 11000, 400),
       "ice_fall": (ice_fall, 46000, 2200),
       "skull": (skull, 26000, 1500), "vertebra": (vertebra, 5000, 260), "rib": (rib, 5000, 320), "rib_broken": (lambda: rib(end=.92, seed=14), 3600, 220),
       "arch": (arch, 44000, 2600), "mound": (mound, 26000, 1500),
       "stone0": (lambda: stone(2, .17, .10, .03, spiral=True), 7000, 160), "stone1": (lambda: stone(5, .13, .12, -.05), 5000, 140), "stone2": (lambda: stone(9, .21, .09, .0, notch=True), 7000, 260),
       "stone3": (lambda: stone(13, .15, .09, .07), 5000, 140), "stone4": (lambda: stone(21, .12, .10, -.02), 5000, 140)}

def write(path, pieces):
    """Sculpts every piece ({name: (function, most triangles, most in its collision)}) into one file for bake_monuments.gd."""
    head, blob = [], b''
    for n in pieces:
        P, N, I, cav = pieces[n][0]()
        P, N = P * [1, 1, -1], N * [1, 1, -1]
        a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
        g = np.einsum('ij,ij->i', np.cross(b - a, c - a), N[I[:, 0]] + N[I[:, 1]] + N[I[:, 2]]); I = np.where((g > 0)[:, None], I[:, ::-1], I)
        for x in (P, N, cav): blob += np.asarray(x, '<f4').tobytes()
        blob += np.asarray(I, '<i4').tobytes(); head.append([n, len(P), len(I), pieces[n][1], pieces[n][2]]); print(n, len(P), len(I), P.min(0).round(2), P.max(0).round(2), flush=True)
    j = json.dumps(head).encode(); open(path, 'wb').write(len(j).to_bytes(4, 'little') + j + blob)


if __name__ == "__main__":
    write(sys.argv[1], {n: ALL[n] for n in (sys.argv[2:] or list(ALL))})
