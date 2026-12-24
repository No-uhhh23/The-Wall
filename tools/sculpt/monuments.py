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


def _old_face(add):
    """Cheeks, brow, eyes, nose, lips and moustache of an old man of stone (right half)."""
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


def giant_head():
    """A stone king, buried to the beard."""
    a = Animal("head"); add = lambda s, k=.06, cut=False: a.add("b", s, k, cut=cut)
    add(Ball((0, .36, -.14), (.76, .86, .90)), .1); add(Ball((0, -.34, .18), (.60, .62, .62)), .2); add(Ball((0, -.80, .52), (.25, .21, .22)), .12)
    add(L([(0, -.5, -.2, .48, .5, .45), (0, -1.3, -.2, .55, .55, .5), (0, -1.75, -.2, .8, .6, .6)]), .12)                       # neck
    _old_face(add)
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


def _half(a, ax, h):
    """The mirrored field of `a` on a full grid whose x runs evenly to both sides."""
    m = len(ax[0]) // 2
    _, F = a.field(h, (0., ax[1][0], ax[2][0]), (ax[0][-1] - h * .5, ax[1][-1] - h * .5, ax[2][-1] - h * .5))
    F = F[:m + 1]
    return np.concatenate([F[:0:-1], F], 0)


def warden():
    """The colossus at the foot of the climb (ClimbScenery._warden): a cloaked keeper of the
    road, hands on a great sword. One unit is 10 m; y 0 is the plinth's foot, its top .28. The head is `warden_head`."""
    h = .0125; lo, hi = (-.0125, -.42, -.70), (1.30, 4.72, 1.02)
    cloth = Animal("warden"); add = lambda s, k=.06, cut=False: cloth.add("b", s, k, cut=cut)
    add(L([(0, .20, .10, .86, .52, .60), (0, .60, .08, .80, .48, .54), (0, 1.4, .06, .68, .42, .46), (0, 2.1, .04, .58, .40, .38), (0, 2.7, .04, .66, .42, .40), (0, 3.15, .02, .66, .38, .34), (0, 3.45, .0, .36, .30, .28)]), .1)   # robe
    add(L([(.62, 3.32, -.04, .24, .24, .26), (.84, 3.02, -.02, .20, .34, .30), (.92, 2.3, -.04, .17, .42, .34), (.98, 1.3, -.02, .19, .46, .40), (1.05, .45, .02, .20, .48, .46), (1.08, .18, .04, .21, .48, .50)]), .10)   # cloak
    add(L([(0, 3.40, -.16, .62, .30, .22), (0, 2.6, -.24, .80, .34, .24), (0, .2, -.20, 1.0, .40, .24)]), .1)
    add(L([(0, 3.02, .40, .30, .10, .10), (.32, 3.12, .36, .16, .13, .11), (.60, 3.34, .16, .15, .15, .13), (.66, 3.42, -.10, .14, .15, .14)]), .06)     # cowl laid over the shoulders
    add(L([(0, 2.86, .42, .26, .09, .09), (.34, 2.95, .36, .16, .12, .10), (.70, 3.20, .16, .14, .13, .12), (.80, 3.24, -.06, .12, .13, .12)]), .05)
    add(L([(.80, 3.10, .02, .19, .20, .20), (.93, 2.72, .18, .19, .20, .20), (.92, 2.46, .34, .19, .19, .20), (.66, 2.38, .56, .18, .17, .20), (.42, 2.38, .70, .15, .14, .18)]), .06)     # sleeve
    add(L([(.88, 2.40, .32, .12, .14, .14), (.72, 2.10, .46, .10, .16, .14), (.60, 1.76, .54, .08, .14, .10), (.55, 1.55, .56, .04, .06, .05)]), .09)     # and its long cuff hanging
    add(Ball((.36, 2.37, .73), (.085, .10, .14)), .02, True)                                                                                      # open cuff
    # hood: a deep cowl round the face, a fold standing at the crown
    add(Ball((0, 3.92, -.10), (.47, .56, .52)), .10); add(L([(0, 4.28, .28, .17, .13, .13), (0, 4.42, .02, .20, .14, .14), (0, 4.36, -.28, .20, .16, .16), (0, 4.02, -.56, .16, .14, .14)]), .12)
    add(L([(0, 4.40, .30, .10, .075, .08), (.18, 4.32, .32, .09, .08, .08), (.33, 4.08, .32, .085, .085, .085), (.385, 3.78, .30, .09, .09, .09), (.34, 3.48, .32, .10, .10, .10), (.20, 3.22, .40, .11, .10, .10), (0, 3.10, .45, .12, .09, .09)]), .05)
    add(Ball((0, 3.82, .22), (.315, .50, .46)), .05, True)
    hard = Animal("warden_iron"); put = lambda s, k=.02, cut=False: hard.add("b", s, k, cut=cut)
    f = .80
    put(L([(0, .30, f, .13, .05, .05), (0, .7, f, .165, .06, .06), (0, 1.80, f, .185, .065, .065)]), .01)                                            # blade
    put(L([(.045, .55, f + .058, .022, .03, .03), (.045, 1.60, f + .062, .022, .03, .03)]), .015, True)                                              # its fuller
    put(L([(0, 1.91, f, .10, .085, .085), (.30, 1.89, f, .08, .075, .075), (.48, 1.84, f, .08, .085, .085), (.56, 1.76, f, .07, .07, .07)]), .03)     # guard, its ends turned down
    put(Ball((0, 1.87, f + .05), (.12, .13, .09)), .03)
    put(L([(0, 1.9, f, .062, .062, .062), (0, 2.16, f, .070, .070, .070), (0, 2.42, f, .060, .060, .060)]), .01)
    put(Ball((0, 2.52, f), (.125, .125, .10)), .02); put(Ball((0, 2.52, f + .10), (.06, .06, .035)), .02, True)
    put(L([(.36, 2.37, .70, .085, .085, .09), (.22, 2.37, .76, .10, .075, .085), (.13, 2.36, .82, .10, .07, .075)]), .04)                               # hand
    for j, (y, x0) in enumerate(((2.43, .03), (2.355, -.01), (2.28, .0), (2.21, .03))):                                                               # four fingers round the grip
        put(L([(.20, y + .01, .84, .042, .040, .040), (.12, y, .915, .042, .040, .040), (.05 + x0, y - .012, .915, .038, .037, .037), (.0 + x0, y - .02, .885, .03, .03, .03)]), .014)
    put(L([(.24, 2.44, .76, .05, .05, .05), (.15, 2.50, .80, .045, .045, .045), (.09, 2.49, .86, .034, .034, .034)]), .02)                               # thumb
    put(L([(0, 2.30, .43, .3, .055, .055), (.34, 2.30, .37, .16, .055, .055), (.60, 2.32, .12, .06, .055, .055)]), .02)                                   # belt
    put(L([(0, 3.02, .505, .07, .07, .045), (.0, 2.90, .49, .05, .05, .04)]), .02)                                                                    # clasp
    def relief(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij')
        n = noise(ax, 1.3, 201, 2, (1, .35, 1)); t = np.clip(Y / 2.3, 0, 1)
        # pleats fan out from the belt, deep at the hem; the cloak has its own, longer and wider
        s = X / (1.25 - .55 * t) + n * .05; pl = np.abs(np.sin(np.pi * (s * 7. + .5)))
        skirt = (np.abs(X) < .80 - .16 * t) * (Z > .05) * np.clip((2.25 - Y) * 2.5, 0, 1)
        r = np.clip(1 - pl, 0, 1) ** 1.6 * .105 * (1 - .55 * t) * skirt
        s2 = Z * 4.2 + X * 2.4 + n * .5; pc = np.abs(np.sin(np.pi * s2))
        cloak = np.clip((np.abs(X) - (.76 - .14 * t)) * 10, 0, 1) * np.clip((3.0 - Y) * 1.4, 0, 1)
        r = r + np.clip(1 - pc, 0, 1) ** 1.5 * .085 * cloak
        # folds that sag across the cowl and the sleeves
        sag = Y - .62 * X * X + n * .16; ps = np.abs(np.sin(np.pi * sag * 4.3)); some = np.clip(noise(ax, 1.4, 203, 2) * 1.6 + .55, .12, 1)
        r = r + np.clip(1 - ps, 0, 1) ** 2.4 * .058 * some * np.clip((Y - 2.45) * 4, 0, 1) * np.clip((3.55 - Y) * 5, 0, 1)
        hs = np.abs(np.sin(np.pi * (np.hypot(X, Y - 3.8) * 6.5 + n * .4)))
        r = r + np.clip(1 - hs, 0, 1) ** 1.8 * .026 * np.clip((Y - 3.6) * 5, 0, 1)
        G = F + r
        # plinth: three courses of great blocks, joints worn open
        c = np.array([[-.42, -.10, 1.18, .92], [-.10, .13, 1.10, .86], [.13, .28, 1.20, .94]]); wob = noise(ax, 2.2, 205, 2) * .012
        for k, (y0, y1, w, d) in enumerate(c):
            q = np.stack([np.abs(X) - w, np.abs(Z - d + .75) - .75, np.abs(Y - (y0 + y1) / 2) - (y1 - y0) / 2 + .004]); e = .022
            b = np.linalg.norm(np.maximum(q + e, 0), axis=0) + np.minimum((q + e).max(0), 0) - e
            j = np.abs(np.mod(X / .46 + .5 * (k % 2), 1) - .5) * .46
            G = np.minimum(G, b + wob + np.clip(.014 - j, 0, .014) * 1.6)
        H = _half(hard, ax, h); edge = np.clip(noise(ax, 5, 207, 2) - .4, 0, 1) * .05
        G = np.minimum(G, H + edge * (Y < 1.8))
        # what the years took: a shoulder split away, the hood's edge and the cloak's hem broken
        nb = noise(ax, 3, 208, 3)
        for v, d in ((A([.80, .58, .20]), 2.64), (A([-.55, -.05, .83]), 1.10)):
            v = v / np.linalg.norm(v); G = np.maximum(G, np.where(Y > .32, X * v[0] + Y * v[1] + Z * v[2] - d + nb * .06, -9))
        bite = .15 - np.sqrt((X + .30) ** 2 + (Y - 4.32) ** 2 + (Z - .40) ** 2) + nb * .05
        G = np.maximum(G, bite)
        crack = np.clip(.035 - np.abs(noise(ax, 1.0, 209, 3, (1, .5, 1))), 0, .035) * .9
        beds = noise(ax, .9, 210, 2, (.3, 5, .3)) * .012
        return G + crack + beds + np.clip(noise(ax, 2.6, 211, 2) - .4, 0, .5) * .07 + noise(ax, 8, 212, 3) * .008 - F
    return mesh(cloth, h, lo, hi, relief, True, soft=.6)


def warden_head():
    """The Warden's face, looking down at whoever comes up the road. Head units, as giant_head."""
    a = Animal("warden_head"); add = lambda s, k=.06, cut=False: a.add("b", s, k, cut=cut)
    add(Ball((0, .36, -.14), (.74, .84, .88)), .1); add(Ball((0, -.34, .18), (.56, .62, .62)), .2); add(Ball((0, -.80, .52), (.25, .21, .22)), .12)
    _old_face(add)
    add(Ball((.285, .235, .715), (.175, .110, .150)), .02); add(Ball((.285, .10, .70), (.15, .05, .12)), .03)                                                                           # heavy lids, half shut
    for i, (x, f, w) in enumerate(((.06, .80, .10), (.19, .76, .10), (.32, .67, .10), (.44, .54, .10), (.54, .36, .09))):            # long beard in ropes
        e = .10 * i
        add(L([(x, -.56 + e, f, w * .8, .10, .10), (x * 1.0, -.95 + e * .8, f + .10, w, .12, .11), (x * .85, -1.40 + e * .6, f + .09, w * .95, .11, .10), (x * .62, -1.85 + e * .8, f + .06, w * .7, .09, .08), (x * .45, -2.15 + e, f + .04, w * .25, .04, .04)]), .03)
    def relief(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij'); n = noise(ax, 2.5, 60, 2)
        beard = np.clip((-.52 - Y) * 5, 0, 1) * np.clip(Z * 3, 0, 1); face = np.clip((Z - .25) * 4, 0, 1) * (1 - beard)
        st = np.abs(np.sin(X * 40 + n * 2.6 + Y * 2)) ** .6 * .036 * beard
        brow = np.abs(np.sin(X * 30 + Y * 20 + n * 2)) * .020 * np.exp(-((Y - .40) / .07) ** 2) * (Z > .3)
        lines = np.clip(1 - np.abs(np.sin((Y - .1 * X * X) * 24)), 0, 1) ** 2 * .034 * np.clip((Y - .52) * 8, 0, 1) * np.clip((.9 - Y) * 8, 0, 1)
        split = np.clip(.024 - np.abs(X + .16 - .30 * (Y - .1) + n * .07), 0, .024) * 3.4 * (Y > -.95) * (Y < 1.1)                 # a crack across one eye
        # rain has run from the corners of his eyes for so long that it has cut its own way down
        tear = np.clip(.030 - np.abs(np.abs(X) - .235 - .10 * np.clip(.1 - Y, 0, 1) - n * .02), 0, .03) * 1.7 * np.clip((.06 - Y) * 14, 0, 1) * np.clip((Y + .62) * 6, 0, 1) * (Z > .3)
        crow = np.clip(1 - np.abs(np.sin(np.arctan2(Y - .20, np.abs(X) - .30) * 7)), 0, 1) ** 2 * .024 * np.exp(-((np.hypot(np.abs(X) - .52, Y - .20) / .10) ** 2))
        # the chisel's flats, still there where the weather has not reached
        wob = noise(ax, 1.4, 265, 2); fl = np.abs(np.mod((X * .5 + Y * 1.0 + Z * .3 + wob * .10) * 13, 1) - .5) * 2; flats = fl * .010 * face * np.clip(noise(ax, 2, 266, 2) * 2 + .7, 0, 1)
        flake = np.clip(np.abs(noise(ax, 2.6, 267, 2)) - .30, 0, .25) * .16                                                      # and where frost has lifted plates off
        nose = np.clip(.085 - np.sqrt(X ** 2 + (Y + .13) ** 2 + (Z - 1.08) ** 2) + n * .03, 0, .1) * 1.0
        lock = np.where(Y < -1.62, np.clip((-1.62 - Y) * 1.2 + noise(ax, 5, 268, 2) * .05, 0, .4), 0) * (np.abs(X - .12) < .16)   # the beard's longest rope has gone
        return st + brow + lines + split + tear + crow + flats + flake + nose + lock + noise(ax, 1.1, 63, 2, (.35, 5, .35)) * .016 + np.clip(.03 - np.abs(noise(ax, 1.7, 269, 3)), 0, .03) * .7 + wear(ax, 264, .05, .012)
    return mesh(a, .0140, (-.02, -2.3, -.5), (.85, 1.25, 1.36), relief, True, soft=.42)


def warden_arch():
    """The mouth of the Warden's niche: worn jambs and an arch of great wedges. Units as `warden`; front leans with the cliff."""
    h = .021; lo, hi = (-1.95, -.6, .05), (1.95, 6.35, 1.25); ax, (X, Y, Z) = grid(lo, hi, h)
    cy, ry = 4.55, 1.0; R = np.where(Y > cy, np.hypot(X, (Y - cy) / ry), np.abs(X)); n = noise(ax, 1.6, 221, 3)
    th = np.where(Y > cy, np.arctan2(Y - cy, np.abs(X)) * 1.4 / .52, 0) + np.where(Y > cy, 0, (Y - cy) / .62)
    front = .80 - .068 * Y
    def ring(r0, r1, z): return np.maximum(np.maximum(r0 - R, R - r1), np.maximum(Z - front - z, .10 - Z))
    k = np.floor(th); j = np.abs(th - k - .5); step = (np.random.default_rng(8).uniform(-1, 1, 64)[(k.astype(int) + 32) % 64]) * .022
    F = ring(1.22, 1.60, -.02) + step + np.clip(j - .47, 0, .03) * 1.0
    F = np.minimum(F, ring(1.17, 1.30, .05) + step * .5)
    groove = np.clip(.018 - np.abs(R - 1.44), 0, .018) * 1.6; F = F + groove * (Z > front - .12)
    runes = np.abs(np.hypot(R - 1.52, (th - k - .5) * .5) - .045); F = F + np.clip(.014 - runes, 0, .014) * 1.8 * (Z > front - .12)
    F = F + n * .035 + np.clip(noise(ax, 1.1, 223, 2) - .25, 0, .6) * .22 + noise(ax, 6, 224, 3) * .014
    return solid(F, lo, h, .6)


ALL = {"giant_head": (giant_head, 52000, 2600), "giant_hand": (giant_hand, 26000, 1800), "giant_sword": (giant_sword, 11000, 500), "giant_hammer": (giant_hammer, 12000, 400), "giant_anvil": (giant_anvil, 11000, 400),
       "ice_fall": (ice_fall, 46000, 2200),
       "warden": (warden, 60000, 600), "warden_head": (warden_head, 34000, 200), "warden_arch": (warden_arch, 16000, 300),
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
