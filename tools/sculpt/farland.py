"""Statues and carved things for the places in the land beyond the two old squares:
Windhallow first (scripts/beyond/windhallow.gd). Same tools as places.py.

  bash tools/sculpt/bake_monuments.sh --farland [names...]
"""
import monuments
from places import *
from feast import Slab


def links(add, pts, long, wide, r, turn=0):
    """A chain laid along a spline: oval links, each turned a quarter from the last."""
    P = spline(pts, 200); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    at = lambda d: A([np.interp(d, s, P[:, i]) for i in range(3)]); step = long - r * 2.6; n = int(s[-1] / step)
    for i in range(n):
        a, b = at(i * step), at(min(i * step + step, s[-1])); d = (b - a) / (np.linalg.norm(b - a) + 1e-9)
        q = np.cross(d, [1, 0, 0] if abs(d[0]) < .8 else [0, 1, 0]); q /= np.linalg.norm(q); w = np.cross(d, q); e = q if (i + turn) % 2 else w; c = (a + b) / 2
        ring = [c + d * (np.sign(np.cos(t)) * (long - wide) / 2 + np.cos(t) * (wide / 2 - r)) + e * np.sin(t) * (wide / 2 - r) for t in np.linspace(0, 2 * np.pi, 11)[:-1] + .31]
        for k in range(10): add(Rod(ring[k], ring[(k + 1) % 10], r), .012)


def ringed(add, pts, r, k=.02):
    """A closed cord through pts."""
    for i in range(len(pts)): add(Rod(pts[i], pts[(i + 1) % len(pts)], r), k)


def folds(row, pts, n, amp, k=.03, twist=0., ends=(.4, .3), arc=(0, 6.283), seed=0):
    """Creases in cloth: n rolls along the skin of the tube through pts (x, y, f, radius), `amp` thick."""
    rng = np.random.default_rng(seed); R = spline(pts, 9); C, r = R[:, :3], R[:, 3]; T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    up = A([0, 0, 1.]) if abs(T[0][2]) < .8 else A([0, 1., 0])
    for i in range(n):
        t0 = arc[0] + (arc[1] - arc[0]) * (i + rng.uniform(-.25, .25)) / n; q = []; b = rng.uniform(.75, 1.25)
        for j in range(9):
            u = np.cross(up, T[j]); u /= np.linalg.norm(u); v = np.cross(T[j], u); t = t0 + twist * j / 8 + .12 * np.sin(j * 1.3 + i); s = j / 8
            q.append((*(C[j] + (u * np.cos(t) + v * np.sin(t)) * r[j] * .97), amp * b * min(1, ends[0] + 3 * s, ends[1] + 3 * (1 - s))))
        row(q, k)


def old_face(ball, row, c, s=1., drift=.0, wide=1.):
    """A bearded face looking along f, its middle (between the eyes) at c; `drift` blows the beard to one side."""
    x0, y0, f0 = c; P = lambda x, y, f, *r: (x0 + x * s * wide, y0 + y * s, f0 + f * s, *[q * s for q in r])
    B = lambda x, y, f, rx, ry, rf, k, cut=False: ball((x0 + x * s * wide, y0 + y * s, f0 + f * s), (rx * s, ry * s, rf * s), k * s, cut)
    B(0, .09, -.27, .30, .37, .33, .03); B(0, -.17, -.16, .22, .22, .21, .08)
    row([P(-.27, .045, -.09, .050), P(-.16, .100, .025, .062), P(-.045, .066, .068, .050)], .030 * s); row([P(.27, .045, -.09, .050), P(.16, .100, .025, .062), P(.045, .066, .068, .050)], .030 * s)      # brows, drawn together
    row([P(-.03, .16, .035, .014), P(-.025, .10, .075, .018)], .015 * s, True); row([P(.03, .16, .035, .014), P(.025, .10, .075, .018)], .015 * s, True)
    for y in (.19, .255): row([P(-.17, y - .02, -.03, .010), P(0, y + .015, .060, .013), P(.17, y - .02, -.03, .010)], .014 * s, True)                              # lines on the forehead
    for q in (1, -1):
        B(q * .115, .000, .050, .078, .040, .045, .025, True); B(q * .112, -.004, .000, .066, .036, .038, .006)
        row([P(q * .040, .006, .028, .010), P(q * .108, .030, .046, .016), P(q * .190, -.004, -.004, .010)], .006 * s)                                      # the lids, half shut
        row([P(q * .045, -.030, .030, .008), P(q * .112, -.046, .034, .014), P(q * .180, -.024, -.004, .008)], .012 * s)
        B(q * .175, -.110, -.015, .085, .060, .080, .05); row([P(q * .07, -.10, .085, .012), P(q * .135, -.18, .055, .015), P(q * .17, -.26, .01, .010)], .018 * s, True)
    row([P(0, .07, .058, .034), P(0, -.015, .108, .036), P(0, -.075, .155, .044), P(0, -.118, .162, .050)], .016 * s)
    for q in (1, -1): B(q * .048, -.116, .118, .034, .030, .044, .012); B(q * .026, -.150, .150, .014, .014, .020, .006, True)
    B(0, -.36, -.07, .19, .26, .17, .06)
    for q in (1, -1):      # moustache, in three locks a side
        for j in range(3): row([P(q * .010, -.158 - j * .016, .140 - j * .008, .022), P(q * (.075 + .01 * j), -.180 - j * .036, .112 - j * .006, .032), P(q * (.150 + .012 * j) + drift * .1, -.255 - j * .055, .052, .027), P(q * (.200 + .01 * j) + drift * .3, -.36 - j * .06, .0, .006)], .007 * s)
    for j, (n, y, long) in enumerate(((13, -.20, .50), (11, -.24, .38), (8, -.27, .26))):      # the beard, in three layers
        for k in range(n):
            u = (k - (n - 1) / 2) / ((n - 1) / 2); x = u * (.235 - .05 * j); f = .105 + .022 * j - .19 * u * u; d = drift * (.8 + .25 * ((k * 5) % 3)); l = long * (.86 + .14 * ((k * 7) % 3))
            row([P(x, y - .02 * abs(u), f - .02, .026), P(x * 1.10 + d * .10, y - l * .35, f + .012, .034), P(x * 1.02 + d * .45, y - l * .72, f - .03, .029), P(x * .8 + d * 1.0, y - l, f - .10, .005)], .006 * s)


def keeper_head(seed, drift, turn):
    """A head in a hood the wind has blown back to a peak. The neck comes down at (0, 0, 0); same unit as the body."""
    a = Animal("head"); rng = np.random.default_rng(seed)
    add = lambda s, k=.06, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    row = lambda pts, k=.05, cut=False: path(add, pts, k) if not cut else [add(L([(*q, q[3], q[3]) for q in pts]), k, True)]
    ball = lambda c, r, k=.05, cut=False: add(Ball(c, r), k, cut)
    row([(0, -.30, -.30, .30), (0, .0, -.08, .28), (0, .22, .06, .26)], .08)
    ball((0, .50, .02), (.42, .47, .45), .05); ball((0, .10, -.10), (.47, .28, .42), .10); ball((0, -.12, -.16), (.50, .32, .44), .12)
    peak = [(0, .80, -.02, .33), (.02, .90, -.42, .22), (.05, .88, -.80, .12), (.10, .96, -1.14, .02)]; row(peak, .10)
    folds(row, peak, 9, .030, .025, .5, seed=seed)
    ball((0, .30, .62), (.275, .36, .46), .05, True); ball((0, .60, .10), (.30, .24, .27), .03)
    old_face(ball, row, (0, .42, .28), 1.0, drift)
    rim = [A([.325 * np.sin(t), .45 + .44 * np.cos(t), .40 - .10 * np.cos(t) - .13 * np.sin(t) ** 2]) for t in np.linspace(-2.55, 2.55, 25)]
    for p, q in zip(rim[:-1], rim[1:]): add(Rod(p, q, .045), .02); add(Rod(p * [1.10, 1, 1] + A([0, .045 * (p[1] > .4), -.10]), q * [1.10, 1, 1] + A([0, .045 * (q[1] > .4), -.10]), .026), .015)
    for k in range(9):      # folds of the hood, from the rim back and down over the collar
        t = np.radians(-100 + k * 25); s_, c_ = np.sin(t), np.cos(t)
        row([(s_ * .37, .48 + .46 * c_, .24 - .1 * s_ * s_, .024), (s_ * .455, .46 + .46 * c_, -.02, .034), (s_ * (.46 + .06 * (c_ < 0)), .38 + .42 * c_, -.28, .032), (s_ * .40, .24 + .34 * c_, -.50, .012)], .02)
    def relief(ax, Fd):
        X, Y, Z = grid(ax); return cracks(ax, 1.1, seed + 2, .015) * .35 + np.clip(noise(ax, 5., seed + 1, 2) - .42, 0, 1) * .03 * ss(.3, .5, np.abs(X) + ss(.5, .8, Y))
    return mesh(a, .0125, (-.66, -.46, -1.24), (.72, 1.12, .66), relief, soft=.5)


def keeper(sx, seed):
    """One of the two who haul Windhallow back from the brink: hooded, all their weight forward, hands closed on a
    chain that comes over the shoulder (the game hangs the chain). One unit = 5 m; sx mirrors it."""
    a = Animal("keeper"); rng = np.random.default_rng(seed)
    F = lambda r: [(p[0] * sx, *p[1:]) for p in r]
    add = lambda s, k=.06, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    row = lambda pts, k=.05: path(add, F(pts), k)
    ball = lambda c, r, k=.05, cut=False: add(Ball((c[0] * sx, c[1], c[2]), r), k, cut)
    # what they stand on: two courses of rock, a sill to brace each foot against
    add(Slab((0, -.42, -.12), (1.12, .34, 2.10), .10), .05); add(Slab((.05 * sx, -.02, .0), (.98, .11, 1.92), .05), .02)
    add(Slab((.45 * sx, .16, 1.66), (.42, .18, .16), .04), .03); add(Slab((-.45 * sx, .14, -1.70), (.40, .16, .14), .04), .03)
    # boots, the front one flat, the back one on its toes
    row([(.45, .95, .98, .21), (.45, .58, .98, .215), (.45, .30, .98, .19)], .05); row([(.45, .22, .84, .185), (.45, .24, 1.12, .19), (.45, .19, 1.40, .14)], .05)
    ringed(add, [A([.45 * sx + .235 * np.cos(t), .80, .98 + .235 * np.sin(t)]) for t in np.linspace(0, 6.283, 13)[:-1]], .045, .03)
    row([(-.42, .92, -.90, .21), (-.44, .60, -1.14, .20), (-.45, .38, -1.36, .17)], .05); row([(-.45, .40, -1.42, .16), (-.45, .24, -1.24, .17), (-.45, .17, -.98, .13)], .05)
    # the long coat: trunk bowed into the pull, one skirt stretched over the front knee, the rest dragged back
    add(L(F([(0, 2.92, .78, .60, .36, .36), (0, 2.62, .60, .70, .44, .44), (0, 2.28, .36, .58, .42, .42), (0, 1.98, .14, .55, .42, .44), (0, 1.62, -.08, .64, .48, .52), (0, 1.24, -.36, .70, .50, .58), (0, .92, -.70, .64, .40, .50)])), .10)
    row([(.22, 1.86, .10, .40), (.36, 1.62, .60, .38), (.44, 1.34, .96, .31), (.45, 1.02, 1.00, .29), (.46, .80, .92, .27)], .10)
    row([(-.24, 1.74, -.10, .38), (-.36, 1.36, -.52, .34), (-.42, 1.02, -.92, .28)], .10)
    for k in range(9):      # its folds, from the belt to the hem
        x = (k - 4) / 4.; j = rng.uniform(-.05, .05)
        row([(x * .50, 1.98 - .02 * abs(x), -.16 + .26 * abs(x), .050), (x * .60 + j, 1.60, -.52 + .22 * abs(x), .095), (x * .70 + j * 2, 1.18, -.94 + .2 * abs(x), .110), (x * .78 + j * 2, .84 + .06 * (k % 2), -1.26 + .2 * abs(x), .070), (x * .80, .74 + .10 * (k % 3), -1.48 + .2 * abs(x), .02)], .05)
    for k in range(6):
        y = k * .10; row([(.02 + k * .03, 1.90 - y * .3, .52 - y * .2, .045), (.20 + k * .045, 1.62 - y, .98 - y * .1, .060), (.34 + k * .05, 1.28 - y * .6, 1.27 - y * .12, .055), (.38 + k * .055, .92, 1.24 - y * .2, .045), (.38 + k * .055, .74 - .03 * (k % 2), 1.14 - y * .2, .02)], .04)
    belt = [A([.57 * np.cos(t) * sx, 2.04 - .05 * np.sin(t), .16 + .47 * np.sin(t)]) for t in np.linspace(0, 6.283, 25)[:-1]]
    ringed(add, belt, .075, .025); ringed(add, [p + A([0, .10, .05]) for p in belt], .045, .02)
    row([(-.10, 2.04, .66, .06), (-.14, 1.74, .74, .055), (-.24, 1.40, .62, .06), (-.40, 1.20, .30, .02)], .03)      # the belt's end, flying
    # sleeves, cuffs, fists closed on the chain
    row([(.62, 2.88, .74, .30), (.80, 2.50, .92, .27), (.76, 2.20, 1.12, .25)], .08); row([(.76, 2.20, 1.12, .25), (.60, 2.26, 1.34, .24), (.46, 2.36, 1.48, .235)], .06)
    row([(-.62, 2.86, .76, .30), (-.82, 2.48, 1.00, .27), (-.70, 2.12, 1.22, .25)], .08); row([(-.70, 2.12, 1.22, .25), (-.42, 2.06, 1.42, .24), (-.20, 2.08, 1.54, .235)], .06)
    row([(.44, 2.37, 1.49, .17), (.33, 2.43, 1.57, .15)], .03); row([(-.18, 2.09, 1.55, .17), (-.05, 2.12, 1.62, .15)], .03)
    for (hx, hy, hz), d in (((.24, 2.47, 1.62), 1), ((.10, 2.14, 1.66), -1)):      # a palm on one side, four fingers round the links, a thumb over them
        ball((hx + d * .10, hy, hz - .01), (.10, .17, .14), .03)
        for q in range(4): row([(hx + d * .10, hy + .13 - q * .085, hz + .08, .055), (hx - d * .02, hy + .135 - q * .085, hz + .175, .056), (hx - d * .14, hy + .12 - q * .085, hz + .10, .048), (hx - d * .13, hy + .115 - q * .085, hz + .0, .040)], .010)
        row([(hx + d * .11, hy + .15, hz + .02, .055), (hx + d * .02, hy + .215, hz + .09, .052), (hx - d * .09, hy + .20, hz + .13, .040)], .014)
    folds(row, [(.62, 2.88, .74, .30), (.80, 2.50, .92, .27), (.76, 2.20, 1.12, .25)], 8, .078, .02, 1.1, seed=seed); folds(row, [(.76, 2.20, 1.12, .25), (.60, 2.26, 1.34, .24), (.46, 2.36, 1.48, .235)], 7, .064, .02, .9, seed=seed + 1)
    folds(row, [(-.62, 2.86, .76, .30), (-.82, 2.48, 1.00, .27), (-.70, 2.12, 1.22, .25)], 8, .078, .02, -1.1, seed=seed + 2); folds(row, [(-.70, 2.12, 1.22, .25), (-.42, 2.06, 1.42, .24), (-.20, 2.08, 1.54, .235)], 7, .064, .02, -.9, seed=seed + 3)
    folds(row, [(.22, 1.86, .10, .42), (.36, 1.62, .60, .39), (.44, 1.34, .96, .32), (.45, 1.02, 1.00, .30), (.46, .78, .92, .28)], 11, .080, .02, .8, seed=seed + 4)
    folds(row, [(0, 2.92, .74, .48), (0, 2.62, .56, .56), (0, 2.28, .34, .52), (0, 2.04, .18, .50)], 11, .070, .025, .5, seed=seed + 5)
    folds(row, [(0, 1.98, .10, .50), (0, 1.62, -.10, .56), (0, 1.24, -.38, .60), (0, .84, -.74, .56)], 14, .100, .03, .15, seed=seed + 6)
    # the mantle on the shoulders, and the cloak: one heavy sheet, straight out behind
    add(L(F([(0, 3.16, 1.02, .34, .20, .24), (0, 3.02, .78, .70, .26, .30), (0, 2.84, .46, .84, .26, .34)])), .10)
    ball((0, 2.60, -.05), (.72, .34, .85), .16)
    for k in range(11):
        x = (k - 5) / 5.; w = .13 * np.sin(k * 2.3); r = .135 + .045 * (k % 2)
        row([(x * .62, 3.08 - .10 * x * x, .50, r * .8), (x * .78, 2.92 - .05 * (k % 2), .06, r), (x * .94, 2.66 + w * .6, -.62, r * 1.05), (x * 1.06 + w * .4, 2.44 + w * 1.2, -1.30, r), (x * 1.14 + w * .7, 2.40 + w * 1.6 + .08 * abs(x), -1.94, r * .75), (x * 1.18 + w, 2.50 + w * 2.2, -2.36 - .12 * (k % 3), .03)], .075)
    def relief(ax, Fd):
        X, Y, Z = grid(ax); n = noise(ax, 1.5, seed, 3)
        joints = np.clip(.03 - np.abs(((Y + n * .015 + Z * .02) * 1.55) % 1. - .5) * .9, 0, .03)                                                     # built in courses, like the walls
        scour = np.clip(noise(ax, 3.2, seed + 1, 2) - .40, 0, 1) * .05 * ss(-.2, 1., Z)                                                              # pitted on the weather side
        return joints * .5 + scour + cracks(ax, .8, seed + 2, .02) * .5
    return mesh(a, .0225, (-1.45, -.80, -2.72), (1.45, 3.40, 2.10), relief, soft=.5)


ALL = {"keeper0": (lambda: keeper(1, 11), 80000, 1500), "keeper1": (lambda: keeper(-1, 29), 80000, 1500),
       "keeper_head0": (lambda: keeper_head(5, .20, 0), 24000, 300), "keeper_head1": (lambda: keeper_head(8, -.24, 0), 24000, 300)}

def make(k): return ALL[k][0]()


if __name__ == "__main__":
    from multiprocessing import Pool
    want = sys.argv[2:] or list(ALL)
    with Pool(4) as p: got = dict(zip(want, p.map(make, want, 1)))
    monuments.write(sys.argv[1], {"far_" + k: (lambda k=k: got[k], *ALL[k][1:]) for k in want})
