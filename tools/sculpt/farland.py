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


def blind_face(ball, row, c, s=1., drift=.0, seed=0):
    """An old man's face looking along f with a cloth tied over the eyes, c between them: he hauls by feel. The beard
    is one heavy sheet of locks that the wind takes to one side."""
    x0, y0, f0 = c; P = lambda x, y, f, *r: (x0 + x * s, y0 + y * s, f0 + f * s, *[q * s for q in r])
    B = lambda x, y, f, rx, ry, rf, k, cut=False: ball((x0 + x * s, y0 + y * s, f0 + f * s), (rx * s, ry * s, rf * s), k * s, cut)
    B(0, .09, -.27, .30, .37, .34, .03); B(0, -.17, -.13, .225, .23, .23, .10)
    B(0, .15, -.03, .235, .075, .105, .06)
    for q in (1, -1):
        B(q * .165, -.085, -.020, .095, .060, .095, .05); B(q * .130, -.185, -.005, .085, .10, .10, .06)
        B(q * .110, .030, .030, .080, .055, .065, .05)                                       # what the eyes do to the cloth
        row([P(q * .062, -.085, .088, .012), P(q * .125, -.150, .092, .014), P(q * .160, -.235, .050, .010)], .02 * s, True)
    # the nose, long and once broken
    row([P(0, .10, .070, .040), P(.006, .03, .108, .040), P(.012, -.035, .150, .043), P(.004, -.090, .192, .046), P(0, -.122, .190, .046)], .018 * s)
    for q in (1, -1): B(q * .050, -.118, .135, .034, .032, .046, .014); B(q * .024, -.152, .168, .014, .014, .022, .006, True)
    # the cloth: three turns of it, pulled tight over the bridge of the nose, dragged down toward the temples
    row([P(x, .036, .045 - .06 * abs(x) - 1.75 * x * x, .088) for x in np.linspace(-.29, .29, 9)], .01 * s)
    for j, y in enumerate((.092, .038, -.014)):
        z = lambda x: .100 - .06 * abs(x) - 1.75 * x * x + .040 * np.exp(-(x / .055) ** 2)
        row([P(x, y - .10 * abs(x) * (j - .6) + .010 * np.sin(x * 14 + j * 2.4), z(x) + .012 * (1 - j % 2), .036, ) for x in np.linspace(-.31, .31, 13)], .004 * s)
        row([P(x, y - .031 - .10 * abs(x) * (j - .1) + .010 * np.sin(x * 14 + j * 2.4 + .5), z(x) + .042, .007) for x in np.linspace(-.27, .27, 11)], .006 * s, True)
    # mouth, set hard; two heavy sweeps of moustache
    row([P(-.075, -.238, .085, .018), P(0, -.246, .128, .026), P(.075, -.238, .085, .018)], .015 * s)
    row([P(-.08, -.216, .096, .008), P(0, -.214, .140, .010), P(.08, -.216, .096, .008)], .008 * s, True)
    for q in (1, -1):
        for j in range(4): row([P(q * .012, -.165 - j * .010, .155 - j * .006, .024), P(q * (.075 + .012 * j), -.182 - j * .024, .138 - j * .012, .034), P(q * (.150 + .014 * j) + drift * .10, -.250 - j * .045, .080 - j * .01, .030), P(q * (.205 + .012 * j) + drift * .32, -.345 - j * .050, .030, .020), P(q * (.20 + .012 * j) + drift * .55, -.43 - j * .055, .0, .005)], .008 * s)
    mass = [P(0, -.22, -.01, .215), P(drift * .10, -.40, .015, .215), P(drift * .38, -.62, .01, .185), P(drift * .85, -.84, -.05, .110), P(drift * 1.55, -1.08, -.16, .012)]
    row(mass, .06 * s)
    folds(row, [(a, b, c_, r * .96) for a, b, c_, r in mass], 10, .066 * s, .004 * s, .9, (.7, .6), seed=seed); folds(row, [(a, b, c_, r * 1.10) for a, b, c_, r in mass], 9, .040 * s, .003 * s, 1.5, (.5, .3), seed=seed + 3)
    for k in range(7):      # ends that have got loose
        u = (k - 3) / 3.; d = drift * (1.0 + .10 * (k * 3 % 5)); row([P(u * .13 + d * .45, -.60 - .02 * (k % 3), .10 - .10 * u * u, .030), P(u * .15 + d * .85, -.80 - .03 * (k % 3), .05, .026), P(u * .17 + d * 1.35, -.95 - .07 * ((k * 5) % 4), -.06, .005)], .012 * s)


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
    ball((0, .30, .66), (.335, .42, .48), .05, True); ball((0, .60, .10), (.33, .24, .27), .03)
    blind_face(ball, row, (0, .43, .30), 1.22, drift, seed)
    for k, (y, w) in enumerate(((.47, .038), (.40, .030))):      # the ends of the cloth, out under the hood's rim and away
        q = 1 if drift > 0 else -1; row([(q * .30, y, .34, w), (q * .44, y - .02, .30, w * 1.1), (q * (.60 + .05 * k), y - .07 + .04 * k, .16, w), (q * (.66 + .08 * k), y - .06 - .05 * k, -.10, w * .9), (q * (.78 + .05 * k), y - .14 - .02 * k, -.34 - .06 * k, .010)], .02)
    rim = [A([.385 * np.sin(t), .46 + .46 * np.cos(t), .40 - .10 * np.cos(t) - .13 * np.sin(t) ** 2]) for t in np.linspace(-2.55, 2.55, 25)]
    for p, q in zip(rim[:-1], rim[1:]): add(Rod(p, q, .045), .02); add(Rod(p * [1.10, 1, 1] + A([0, .045 * (p[1] > .4), -.10]), q * [1.10, 1, 1] + A([0, .045 * (q[1] > .4), -.10]), .026), .015)
    for k in range(9):      # folds of the hood, from the rim back and down over the collar
        t = np.radians(-100 + k * 25); s_, c_ = np.sin(t), np.cos(t)
        row([(s_ * .37, .48 + .46 * c_, .24 - .1 * s_ * s_, .024), (s_ * .455, .46 + .46 * c_, -.02, .034), (s_ * (.46 + .06 * (c_ < 0)), .38 + .42 * c_, -.28, .032), (s_ * .40, .24 + .34 * c_, -.50, .012)], .02)
    def relief(ax, Fd):
        X, Y, Z = grid(ax); return cracks(ax, 1.1, seed + 2, .015) * .35 + np.clip(noise(ax, 5., seed + 1, 2) - .42, 0, 1) * .012 * ss(.3, .5, np.abs(X) + ss(.5, .8, Y))
    return mesh(a, .0125, (-.95, -.98, -1.24), (.95, 1.12, .70), relief, soft=.35)


def keeper(sx, seed):
    """One of the two who haul Windhallow back from the brink: hooded, all their weight forward, hands closed on a
    chain that comes over the shoulder (the game hangs the chain). One unit = 5 m; sx mirrors it."""
    a = Animal("keeper"); rng = np.random.default_rng(seed)
    F = lambda r: [(p[0] * sx, *p[1:]) for p in r]
    add = lambda s, k=.06, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    row = lambda pts, k=.05: path(add, F(pts), k)
    ball = lambda c, r, k=.05, cut=False: add(Ball((c[0] * sx, c[1], c[2]), r), k, cut)
    # boots, the front one flat, the back one on its toes
    row([(.45, .95, .98, .21), (.45, .58, .98, .215), (.45, .30, .98, .19)], .05); row([(.45, .22, .84, .185), (.45, .24, 1.12, .19), (.45, .19, 1.40, .14)], .05)
    ringed(add, [A([.45 * sx + .235 * np.cos(t), .80, .98 + .235 * np.sin(t)]) for t in np.linspace(0, 6.283, 13)[:-1]], .045, .03)
    row([(-.42, .92, -.90, .21), (-.44, .60, -1.14, .20), (-.45, .38, -1.36, .17)], .05); row([(-.45, .40, -1.42, .16), (-.45, .24, -1.24, .17), (-.45, .17, -.98, .13)], .05)
    # the long coat: trunk bowed into the pull, one skirt stretched over the front knee, the rest dragged back
    add(L(F([(0, 2.92, .78, .60, .36, .36), (0, 2.62, .60, .70, .44, .44), (0, 2.28, .36, .58, .42, .42), (0, 1.98, .14, .55, .42, .44), (0, 1.62, -.08, .64, .48, .52), (0, 1.24, -.36, .70, .50, .58), (0, .92, -.70, .64, .40, .50)])), .10)
    row([(.22, 1.86, .10, .40), (.36, 1.62, .60, .38), (.44, 1.34, .96, .31), (.45, 1.02, 1.00, .29), (.46, .80, .92, .27)], .10)
    ball((.27, 1.60, .60), (.27, .42, .30), .10)
    row([(-.24, 1.74, -.10, .38), (-.36, 1.36, -.52, .34), (-.42, 1.02, -.92, .28)], .10)
    for k in range(9):      # its folds, from the belt to the hem
        x = (k - 4) / 4.; j = rng.uniform(-.05, .05)
        row([(x * .50, 1.98 - .02 * abs(x), -.16 + .26 * abs(x), .050), (x * .60 + j, 1.60, -.52 + .22 * abs(x), .095), (x * .70 + j * 2, 1.18, -.94 + .2 * abs(x), .110), (x * .78 + j * 2, .84 + .06 * (k % 2), -1.26 + .2 * abs(x), .070), (x * .80, .74 + .10 * (k % 3), -1.48 + .2 * abs(x), .02)], .05)
    for k in range(6):
        y = k * .10; row([(.02 + k * .03, 1.90 - y * .3, .52 - y * .2, .045), (.20 + k * .045, 1.62 - y, .98 - y * .1, .060), (.34 + k * .05, 1.28 - y * .6, 1.27 - y * .12, .055), (.38 + k * .055, .92, 1.24 - y * .2, .045), (.38 + k * .055, .74 - .03 * (k % 2), 1.14 - y * .2, .02)], .04)
    belt = [A([.57 * np.cos(t) * sx, 2.04 - .05 * np.sin(t), .16 + .47 * np.sin(t)]) for t in np.linspace(0, 6.283, 25)[:-1]]
    ringed(add, belt, .075, .025); ringed(add, [p + A([0, .10, .05]) for p in belt], .045, .02)
    row([(-.10, 2.04, .66, .06), (-.14, 1.74, .74, .055), (-.24, 1.40, .62, .06), (-.40, 1.20, .30, .02)], .03)      # the belt's end, flying
    # the sleeves, pushed up to the elbow (what comes out of them is keeper_arms)
    for up in ([(.60, 2.90, .72, .30), (.78, 2.56, .90, .265), (.80, 2.30, 1.06, .225)], [(-.60, 2.88, .74, .30), (-.80, 2.52, .96, .265), (-.76, 2.24, 1.14, .225)]):
        row(up, .08); folds(row, up, 9, .070, .02, 1.1, seed=seed + len(up))
        for j in range(3): c = A([up[2][0], up[2][1] + .16 - .075 * j, up[2][2] - .10 + .05 * j]); ringed(add, [A([c[0] * sx + (.215 - .012 * j) * np.cos(t), c[1] + .10 * np.sin(t), c[2] + .20 * np.sin(t)]) for t in np.linspace(0, 6.283, 15)[:-1]], .052, .025)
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


def kit(name, sx=1):
    a = Animal(name); F = lambda r: [(p[0] * sx, *p[1:]) for p in r]
    add = lambda sh, k=.05, cut=False: a.add("b", sh, k, mirror=False, cut=cut)
    row = lambda pts, k=.05, cut=False: path(add, F(pts), k) if not cut else [add(L([(q[0] * sx, *q[1:3], q[3], q[3], q[3]) for q in pts]), k, True)]
    ball = lambda c, r, k=.05, cut=False: add(Ball((c[0] * sx, c[1], c[2]), r), k, cut)
    return a, add, row, ball


def keeper_arms(sx, seed):
    """Their forearms and hands by themselves, finer than the rest: bare to the elbow, roped with muscle, all eight
    fingers round the chain. The chain runs up through (.10, 2.14, 1.66) and (.24, 2.47, 1.62)."""
    a, add, row, ball = kit("arms", sx)
    for q, el, wr, C, tilt in ((1, (.80, 2.27, 1.08), (.50, 2.40, 1.46), A([.24, 2.47, 1.62]), .10), (-1, (-.76, 2.21, 1.16), (-.24, 2.05, 1.52), A([.09, 2.13, 1.66]), .06)):
        el, wr = A(el), A(wr); m = lambda t, up=0., out=0.: el + (wr - el) * t + A([0, up, 0]) + A([.4 * q, 0, -.6]) * out
        row([(*m(0), .165), (*m(.22, .02), .168), (*m(.50, .015), .142), (*m(.80), .108), (*m(1.), .096)], .05)
        for k in range(4):      # muscle and sinew
            t0 = k * 1.35 + .4; o = lambda r: A([0, np.cos(t0) * r, np.sin(t0) * r * .8]) + A([.3 * q * np.sin(t0) * r, 0, 0])
            row([(*(m(.05) + o(.11)), .05), (*(m(.30) + o(.128)), .062), (*(m(.62) + o(.098)), .040), (*(m(.98) + o(.072)), .018)], .02)
        for t in (.74, .82, .90):      # rope, wound round the wrist and worked in
            d = (wr - el) / np.linalg.norm(wr - el); u = np.cross(d, [0, 1., 0]); u /= np.linalg.norm(u); v = np.cross(d, u); c = m(t)
            pts = [c + (u * np.cos(w) + v * np.sin(w)) * (.128 - .02 * (t - .74) * 6) + d * .02 * np.cos(w) for w in np.linspace(0, 6.283, 15)[:-1]]; ringed(add, [A([p[0] * sx, *p[1:]]) for p in pts], .026, .006)
        # the hand: a palm behind the chain, fingers right round it, the thumb down over them
        back = np.arctan2(wr[2] - C[2], wr[0] - C[0]); turn = -q
        at = lambda ang, rad, y: (C[0] + np.cos(back + turn * ang) * rad + tilt * y, C[1] + y, C[2] + np.sin(back + turn * ang) * rad)
        ball(at(.05, .175, -.005), (.105, .165, .105), .05); ball(at(.55, .180, -.005), (.085, .160, .085), .05)
        row([(*wr, .096), (*at(.0, .20, .0), .10)], .05)
        for j in range(4):
            y = .125 - j * .083; g = (1., 1.06, 1.02, .88)[j]
            K = [at(.95, .205, y), at(1.65, .195 * (.98 + .02 * g), y + .008), at(2.55, .185, y + .002), at(3.45, .165, y - .008), at(4.0, .135, y - .010)]
            row([(*K[0], .050 * g), (*K[1], .047 * g), (*K[2], .043 * g), (*K[3], .040 * g), (*K[4], .032 * g)], .010)
            for i, r in ((0, .056), (1, .052), (2, .047)): ball(K[i], (r * g, r * g * .92, r * g), .016)
            row([(*at(.95, .235, y), .016), (*at(.45, .255, y * .8), .013), (*at(.02, .270, y * .45), .010)], .018)      # its sinew over the back of the hand
        row([(*at(-.25, .185, .09), .062), (*at(-.85, .190, .150), .056), (*at(-1.45, .205, .165), .050), (*at(-2.05, .215, .130), .044), (*at(-2.45, .215, .085), .034)], .02)
        ball(at(-1.40, .208, .166), (.054, .050, .054), .015); ball(at(-.75, .190, .148), (.060, .056, .060), .015)
    def relief(ax, Fd): return cracks(ax, 1.4, seed, .012) * .30 + np.clip(noise(ax, 6., seed + 1, 2) - .42, 0, 1) * .02
    return mesh(a, .0115, (-1.10, 1.80, .80), (1.10, 2.80, 1.98), relief, soft=.4)


def young_face(ball, row, c, s):
    """A smooth face looking along f, eyes closed; c between the eyes."""
    x0, y0, f0 = c; P = lambda x, y, f, *r: (x0 + x * s, y0 + y * s, f0 + f * s, *[q * s for q in r])
    B = lambda x, y, f, rx, ry, rf, k, cut=False: ball((x0 + x * s, y0 + y * s, f0 + f * s), (rx * s, ry * s, rf * s), k * s, cut)
    B(0, .08, -.27, .29, .36, .33, .03); B(0, -.16, -.15, .215, .24, .20, .10); B(0, -.335, -.015, .085, .07, .08, .08)
    for q in (1, -1):
        row([P(q * .035, .075, .068, .022), P(q * .14, .105, .035, .024), P(q * .245, .055, -.07, .016)], .035 * s)
        B(q * .118, .002, .050, .080, .042, .045, .03, True); B(q * .114, -.004, .002, .068, .038, .040, .010); row([P(q * .040, -.012, .030, .006), P(q * .115, -.036, .044, .011), P(q * .190, -.010, -.004, .006)], .005 * s)
        B(q * .16, -.12, -.005, .085, .080, .085, .08); B(q * .036, -.118, .105, .024, .020, .030, .012)
    row([P(0, .07, .056, .024), P(0, -.03, .100, .026), P(0, -.10, .140, .034)], .022 * s)
    row([P(-.075, -.205, .070, .012), P(-.025, -.192, .098, .020), P(0, -.197, .098, .017), P(.025, -.192, .098, .020), P(.075, -.205, .070, .012)], .010 * s); row([P(-.06, -.222, .075, .014), P(0, -.232, .096, .024), P(.06, -.222, .075, .014)], .010 * s)
    row([P(-.075, -.212, .092, .004), P(0, -.214, .114, .005), P(.075, -.212, .092, .004)], .006 * s, True)


def figurehead(seed=3):
    """Her who stands in the wind: leaning out from a scroll like a ship's figurehead, arms drawn back, hair and gown
    streaming. Foot of the scroll at y 0, one unit = 2 m."""
    a, add, row, ball = kit("figurehead"); rng = np.random.default_rng(seed)
    row([(0, .06, -.34, .10), (0, .10, -.05, .15), (0, .32, .10, .17), (0, .52, .0, .17), (0, .62, -.18, .13), (0, .52, -.30, .08), (0, .42, -.22, .04)], .02)          # the scroll she grows out of
    add(Slab((0, .03, -.16), (.26, .05, .32), .03), .02)
    add(L([(0, .50, -.06, .20, .20, .18), (0, .80, .02, .235, .20, .20), (0, 1.02, .08, .20, .18, .17), (0, 1.20, .13, .152, .13, .125), (0, 1.38, .20, .185, .14, .13), (0, 1.52, .25, .165, .10, .10), (0, 1.60, .27, .08, .06, .06)]), .06)
    for q in (1, -1):
        ball((q * .078, 1.375, .300), (.082, .085, .074), .085); ball((q * .175, 1.53, .24), (.070, .060, .065), .04)
        row([(q * .185, 1.53, .23, .055), (q * .270, 1.36, .05, .047), (q * .285, 1.22, -.10, .041), (q * .235, 1.16, -.26, .034), (q * .20, 1.15, -.33, .032)], .025)
        ball((q * .195, 1.145, -.36), (.030, .022, .050), .02); [row([(q * (.18 + j * .012), 1.15 - .004 * j, -.38, .010), (q * (.18 + j * .013), 1.155, -.45, .007)], .006) for j in range(4)]
    row([(0, 1.56, .27, .062), (0, 1.70, .315, .058)], .03); young_face(ball, row, (0, 1.835, .385), .42)
    for k in range(15):      # hair, all of it blown one way
        t = np.radians(-105 + k * 15); s_, c_ = np.sin(t), np.cos(t); j = rng.uniform(-.05, .05); d = rng.uniform(.75, 1.2)
        row([(s_ * .105, 1.865 + c_ * .125, .345, .022), (s_ * .140, 1.86 + c_ * .155, .22, .036), (s_ * .15 + j * .5, 1.83 + c_ * .15 + j, .02, .040), (s_ * .17 + j, 1.76 + c_ * .13 + j * 1.6, -.20 * d, .032), (s_ * .16 + j * 1.8, 1.78 + c_ * .12 + j * 3, -.42 * d, .006)], .018)
    ball((0, 1.86, .20), (.135, .150, .17), .03)
    for k in range(13):      # the gown: from under the breast back over the scroll, its hem flying
        t = np.radians(-150 + k * 25); s_, c_ = np.sin(t), np.cos(t); j = rng.uniform(-.03, .03)
        row([(s_ * .14, 1.24, .13 + c_ * .115, .016), (s_ * .205 + j, 1.00, .07 + c_ * .165, .027), (s_ * .245 + j, .76, .01 + c_ * .195, .033), (s_ * .245 + j * 2, .52 + .05 * (k % 2), -.10 + c_ * .19, .030), (s_ * .25 + j * 3, .40 + .09 * (k % 3), -.36 + c_ * .13, .008)], .016)
    row([(-.16, 1.27, .20, .016), (0, 1.255, .27, .018), (.16, 1.27, .20, .016)], .01); row([(0, 1.25, .26, .02), (.04, 1.05, .30, .017), (.10, .86, .22, .016), (.20, .72, -.02, .008)], .012)
    def relief(ax, Fd): return cracks(ax, 2.2, seed + 2, .012) * .3
    return mesh(a, .0125, (-.46, -.06, -.74), (.46, 2.12, .66), relief, soft=.5)


def lord(seed=7):
    """One who held the edge, lying as they laid him: long coat, hands on the hilt, the blade down his body.
    Head at -f, on his back; one unit = 1 m."""
    a, add, row, ball = kit("lord"); rng = np.random.default_rng(seed)
    P = lambda x, up, along: (x, up, along)
    add(L([(0, .12, -.52, .20, .12, .10), (0, .14, -.34, .245, .13, .12), (0, .14, .0, .20, .115, .12), (0, .13, .30, .215, .11, .12), (0, .11, .70, .19, .10, .10), (0, .10, .98, .16, .08, .09)]), .06)
    for q in (1, -1):
        row([(q * .075, .11, .5, .085), (q * .085, .10, .95, .060)], .05); row([(q * .085, .09, .98, .052), (q * .10, .18, 1.05, .048), (q * .115, .245, 1.05, .030)], .03)
        row([(q * .235, .15, -.42, .075), (q * .275, .13, -.18, .066), (q * .20, .20, -.02, .056), (q * .06, .275, -.10, .044)], .03); ball((q * .235, .18, -.43), (.10, .085, .10), .025)
    for j in range(4): row([(.055, .285 - .0 * j, -.155 + j * .030, .016), (.0, .312, -.155 + j * .030, .017), (-.045, .290, -.15 + j * .030, .015)], .006); row([(-.055, .275, -.03 + j * .028, .016), (.0, .305, -.03 + j * .028, .017), (.045, .285, -.03 + j * .028, .015)], .006)
    add(Slab((0, .275, .46), (.042, .012, .46), .010), .006); add(Slab((0, .285, .46), (.010, .016, .45), .006), .004)                                              # blade
    row([(-.17, .27, -.005 + .06, .018), (0, .285, .06, .024), (.17, .27, .055, .018)], .01); row([(0, .29, .04, .018), (0, .30, -.19, .018)], .006); ball((0, .30, -.225), (.034, .034, .034), .01)
    # head on a cushion, the face up: built looking along f, then laid back
    add(Slab((0, .045, -.72), (.24, .055, .17), .05), .02)
    lie = lambda c: (c[0], c[2] + .16, -c[1] - .74); b2 = lambda c, r, k=.05, cut=False: add(Ball(lie(c), (r[0], r[2], r[1])), k, cut); r2 = lambda pts, k=.05, cut=False: row([(*lie(p[:3]), p[3]) for p in pts], k, cut)
    b2((0, .03, -.01), (.105, .13, .11), .03); old_face(b2, r2, (0, .0, .085), .33, .03); row([(0, .12, -.60, .075), (0, .13, -.68, .07)], .03)
    for k in range(13):
        t = np.radians(-96 + k * 16); s_, c_ = np.sin(t), np.cos(t); r2([(s_ * .075, .04 + c_ * .085, .06, .012), (s_ * .112, .035 + c_ * .115, .0, .020), (s_ * .135, -.03 + c_ * .10, -.055, .020), (s_ * (.15 + .02 * (k % 2)), -.12 + c_ * .05, -.07, .006)], .012)
    for k in range(12):      # coat folds to the ankles
        x = (k - 5.5) / 5.5; row([(x * .12, .245 - .08 * x * x, .02, .010), (x * .185, .235 - .12 * x * x, .32, .020), (x * .185, .205 - .12 * x * x, .68, .021), (x * .19, .165 - .09 * x * x, .93 + .02 * (k % 3), .010)], .014)
    row([(-.20, .16, .03, .022), (0, .262, .03, .024), (.20, .16, .03, .022)], .01)
    def relief(ax, Fd): return cracks(ax, 2.6, seed + 2, .010) * .3
    return mesh(a, .0115, (-.42, -.02, -1.0), (.42, .40, 1.16), relief, soft=.5)


def gale_hound(sx=1, seed=4):
    """What guards the stair: a great shaggy hound lying into the wind, ears flat, mane streaming, a chain for a collar.
    Looks along f; one unit = 1 m, it lies 2.6 m long."""
    a, add, row, ball = kit("hound", sx); rng = np.random.default_rng(seed)
    add(L([(0, .44, -.95, .30, .30, .34), (0, .52, -.62, .35, .30, .40), (0, .56, -.15, .32, .28, .42), (0, .64, .28, .36, .34, .48), (0, .82, .52, .28, .32, .42)]), .10)
    row([(0, .86, .50, .27), (.02, 1.10, .66, .22), (.04, 1.26, .80, .19)], .10)
    ball((.05, 1.36, .90), (.185, .175, .22), .05); row([(.06, 1.32, 1.00, .150), (.072, 1.275, 1.12, .122), (.080, 1.265, 1.21, .100)], .04); row([(.06, 1.17, 1.00, .095), (.078, 1.125, 1.14, .080), (.082, 1.130, 1.20, .062)], .02)      # skull, muzzle, jaw
    ball((.084, 1.330, 1.290), (.064, .044, .046), .008); ball((.05, 1.325, 1.335), (.014, .014, .02), .004, True); ball((.118, 1.325, 1.335), (.014, .014, .02), .004, True); row([(-.075, 1.215, 1.02, .016), (-.035, 1.195, 1.16, .018), (.080, 1.180, 1.300, .020), (.195, 1.195, 1.16, .018), (.215, 1.215, 1.02, .016)], .006, True)
    [row([(.082 + q * .072, 1.215, 1.262, .017), (.082 + q * .074, 1.150, 1.275, .004)], .004) for q in (1, -1)]; [row([(.08 + j * .045, 1.09, 1.16 - abs(j) * .03, .028), (.08 + j * .06, 1.00, 1.13 - abs(j) * .03, .026), (.08 + j * .075, .90 + .02 * abs(j), 1.03, .006)], .016) for j in (-2, -1, 0, 1, 2)]
    for q in (1, -1):
        row([(.05 + q * .045, 1.425, 1.115, .034), (.05 + q * .120, 1.475, 1.03, .050), (.05 + q * .185, 1.45, .88, .034)], .014); ball((.055 + q * .112, 1.385, 1.085), (.050, .036, .050), .010, True); ball((.055 + q * .106, 1.383, 1.062), (.036, .030, .032), .004)
        row([(.05 + q * .15, 1.46, .86, .080), (.05 + q * .25, 1.50, .68, .082), (.05 + q * .31, 1.44, .48, .055), (.05 + q * .33, 1.38, .34, .010)], .02)                                       # ears, blown flat
        row([(q * .30, .66, .30, .20), (q * .36, .34, .24, .15), (q * .34, .14, .52, .11), (q * .31, .115, .92, .095), (q * .31, .11, 1.14, .10)], .05)                # forelegs
        for j in range(4): row([(q * .31 + (j - 1.5) * .052, .125, 1.12, .046), (q * .31 + (j - 1.5) * .060, .105, 1.25, .044), (q * .31 + (j - 1.5) * .062, .045, 1.305, .014)], .012)
        ball((q * .30, .42, -.72), (.21, .34, .36), .06); row([(q * .40, .22, -.55, .14), (q * .43, .12, -.85, .09), (q * .43, .10, -.35, .085)], .05); [row([(q * .43 + (j - 1) * .055, .105, -.34, .042), (q * .43 + (j - 1) * .06, .08, -.20, .032)], .012) for j in range(3)]
    row([(0, .42, -1.18, .13), (.22, .20, -1.42, .11), (.52, .14, -1.28, .11), (.62, .14, -.92, .10), (.58, .13, -.66, .03)], .05)
    for k in range(58):      # shaggy coat: locks lying back along the wind
        t = np.radians(rng.uniform(-112, 112)); z = rng.uniform(-.85, .62); s_, c_ = np.sin(t), np.cos(t); up = .58 + .18 * ss(.1, .6, z); w = .345; h = .32 + .10 * ss(.0, .5, z); l = rng.uniform(.26, .42) * (1 + .4 * ss(.2, .6, z)); r = rng.uniform(.030, .050)
        row([(s_ * w * .97, up + c_ * h * .97, z, r * .6), (s_ * (w + .025), up - .02 + c_ * (h + .025), z - l * .4, r), (s_ * (w + .045) , up - .05 + c_ * (h + .035), z - l * .8, r * .8), (s_ * (w + .075), up - .06 + c_ * (h + .06), z - l * 1.1, .006)], .022)
    for k in range(22):      # the mane, longer
        t = np.radians(-125 + k * 11.9 + rng.uniform(-4, 4)); s_, c_ = np.sin(t), np.cos(t); m = k % 2; l = rng.uniform(.8, 1.15); cy, cz = (1.20, .72) if m else (1.02, .60)
        row([(.03 + s_ * .19, cy + c_ * .19, cz + .06, .034), (.02 + s_ * .27, cy - .02 + c_ * .26, cz - .16, .050), (s_ * .33, cy - .07 + c_ * .30, cz - .42 * l, .042), (s_ * .36, cy - .08 + c_ * .34, cz - .66 * l, .008)], .024)
    links(add, [(p[0] * sx, *p[1:]) for p in [(.02 + .30 * np.cos(t), .98 + .10 * np.sin(t), .66 + .30 * np.sin(t)) for t in np.linspace(-.2, 3.4, 14)]] + [(-.16 * sx, .62, .86), (-.10 * sx, .30, 1.00), (.05 * sx, .06, 1.22), (.0, .05, 1.42)], .19, .12, .024)
    add(Slab((0, .0, -.05), (.72, .06, 1.52), .03), .02)
    def relief(ax, Fd):
        X, Y, Z = grid(ax); return cracks(ax, 1.6, seed + 2, .014) * .35
    return mesh(a, .0175, (-.80, -.06, -1.62), (.80, 1.68, 1.52), relief, soft=.5)


def toll_hand():
    """The giant's open hand, palm up, the wrist going down into the turf. Fingers toward f, two metres of them."""
    a, add, row, ball = kit("hand")
    row([(.02, -1.2, -1.62, .44), (.02, -.35, -1.44, .43), (.02, .22, -1.05, .40), (.0, .46, -.55, .40)], .10)
    ball((.0, .46, .02), (.66, .25, .70), .14); ball((.38, .60, -.30), (.30, .19, .44), .10); ball((-.40, .57, -.22), (.23, .17, .48), .10)
    for x in (-.49, -.17, .16, .47): ball((x, .60, .52), (.165, .13, .16), .06)
    ball((.02, .93, .06), (.34, .28, .42), .16, True)
    for x, l, c in ((-.50, .84, 1.25), (-.175, 1.0, 1.0), (.155, 1.04, .82), (.47, .94, .92)):
        P = [(x, .50, .55), (x * 1.10, .53, .55 + .48 * l), (x * 1.13, .53 + .26 * c, .55 + .84 * l), (x * 1.08, .53 + .60 * c, .55 + 1.02 * l)]
        row([(*P[0], .185), (*P[1], .168), (*P[2], .150), (*P[3], .112)], .05)
        for p, r in ((P[1], .182), (P[2], .165)): ball(p, (r, r * .95, r), .04)
        for p, y, z in ((P[1], .165, -.02), (P[2], .10, -.13)): row([(p[0] - .15, p[1] + y, p[2] + z, .016), (p[0], p[1] + y + .012, p[2] + z - .01, .020), (p[0] + .15, p[1] + y, p[2] + z, .016)], .02, True)
        ball((P[3][0], P[3][1] + .02, P[3][2] + .10), (.075, .10, .03), .02)
    row([(.46, .46, -.42, .23), (.84, .60, -.08, .20), (1.05, .82, .24, .175), (1.04, 1.10, .46, .125)], .07); ball((.90, .66, .02), (.20, .19, .20), .05)
    for q in ([(-.60, .78, .30, .018), (-.20, .80, .30, .028), (.20, .84, .44, .020)], [(-.56, .76, .06, .016), (-.10, .74, .10, .028), (.36, .82, .26, .020)], [(.10, .76, -.52, .018), (.06, .74, -.10, .028), (.30, .82, .24, .020)]): row(q, .03, True)
    for t in range(3): row([(-.36, .30 + .10 * t, -1.12 + .10 * t, .016), (0, .62 + .06 * t, -1.10 + .14 * t, .020), (.40, .30 + .10 * t, -1.12 + .10 * t, .016)], .02, True)
    def relief(ax, Fd):
        X, Y, Z = grid(ax); return cracks(ax, 1.1, 3, .03) * .8 + noise(ax, 5, 7, 2) * .012 + noise(ax, 1.4, 8, 2) * .03
    return mesh(a, .026, (-1.05, -1.3, -2.3), (1.45, 1.55, 2.3), relief, soft=.6)


def beast_skull():
    """The skull that is the door of the Hall of One Beast: one walks in between the jaws. It has more eyes than it should."""
    a, add, row, ball = kit("skull")
    ball((0, 2.25, -.95), (1.42, .95, 1.55), .3); row([(0, 2.30, -.3, 1.05), (0, 2.12, 1.0, .82), (0, 1.92, 2.1, .60), (0, 1.80, 2.75, .40)], .25)
    for q in (1, -1):
        row([(q * 1.30, 1.95, -1.5, .34), (q * 1.45, 1.85, -.5, .30), (q * 1.22, 1.75, .6, .28), (q * .85, 1.60, 1.7, .25), (q * .42, 1.52, 2.6, .20)], .16)           # the rim the teeth stand in
        for k, (x, y, f, r) in enumerate(((1.12, 2.42, .10, .36), (.92, 2.38, .92, .26), (.72, 2.22, 1.56, .19), (.52, 2.08, 2.04, .13))):                          # eyes, four a side, each smaller
            ball((q * x, y, f), (r, r * .92, r * 1.05), .07, True); ball((q * (x - .06), y + r * .95, f - .05), (r * .9, .10, r * 1.2), .08)
        ball((q * .17, 2.05, 2.92), (.13, .15, .22), .05, True)
        for k in range(9): t = k / 8; x, f = 1.42 - .98 * t ** 1.6, -.75 + 3.3 * t; l = (.42, .55, .48, .62, .50, .58, .82, .55, .36)[k]; row([(q * x, 1.62 - .1 * t, f, .13), (q * (x + .02), 1.42 - .1 * t, f + .02, .11), (q * (x - .03), 1.56 - .1 * t - l, f - .10, .02)], .03)
        row([(q * 1.52, 1.75, -1.75, .30), (q * 1.62, .95, -1.95, .34), (q * 1.58, .32, -1.45, .36), (q * 1.42, .16, -.2, .31), (q * 1.12, .16, 1.2, .27), (q * .78, .20, 2.3, .23), (q * .62, .24, 2.75, .18)], .14)  # the jaw, split and laid open
        for k in range(8): t = k / 7; x, f = 1.42 - .72 * t ** 1.5, -.35 + 2.95 * t; l = (.36, .42, .40, .50, .44, .48, .70, .40)[k]; row([(q * x, .36, f, .12), (q * (x + .01), .52, f, .10), (q * (x - .03), .40 + l, f - .08, .018)], .03)
        row([(q * 1.05, 2.85, -1.2, .34), (q * 1.75, 3.45, -1.7, .27), (q * 2.45, 3.60, -2.5, .20), (q * 2.85, 3.25, -3.3, .12), (q * 2.80, 2.80, -3.8, .03)], .12)                # horns, swept back
        for k in range(5): t = k / 4; row([(q * (1.25 + .95 * t), 3.05 + .45 * t, -1.32 - .9 * t, .30 - .07 * t), (q * (1.31 + .95 * t), 3.0 + .47 * t, -1.36 - .9 * t, .31 - .07 * t)], .03)
        row([(q * .30, 3.12, -1.3, .16), (q * .26, 3.02, .2, .15), (q * .20, 2.75, 1.3, .12), (q * .12, 2.42, 2.3, .08)], .10)
    ball((0, 1.0, 0), (1.02, .92, 3.6), .10, True)
    def relief(ax, Fd):
        X, Y, Z = grid(ax); return cracks(ax, .8, 3, .03) * 1.1 + cracks(ax, 2.2, 5, .02) * .5 + noise(ax, 1.3, 7, 3) * .035
    return mesh(a, .040, (-3.2, -.3, -4.1), (3.2, 4.0, 4.1), relief, soft=.6)


def toll_stone(seed, H, W, D, sx, hand):
    """One of the two stones: split by frost along its beds, and pressed into it, at the height of his chest, a hand."""
    h = .085; ax, (X, Y, Z) = monuments.grid((-W - 1.6, -1.6, -D - 1.0), (W + 1.6, H + .8, D + 1.0), h); t = np.clip(Y / H, -.2, 1.05)
    x = X - sx * .75 * t * np.abs(t) + noise(ax, .12, seed + 1, 2) * .5; z = Z + noise(ax, .12, seed + 2, 2) * .45
    w = W * (1.10 - .42 * t + .06 * np.sin(Y * .9 + seed)); d = D * (1.10 - .34 * t)
    F = ((np.abs(x / w) ** 3.6 + np.abs(z / d) ** 3.6) ** (1 / 3.6) - 1) * D * .9
    top = H * (1 - .05 * (1 + sx * X / W)) - .25 * np.abs(noise(ax, .5, seed + 3, 2)) * 2 - .5 * ss(.2, .5, noise(ax, .35, seed + 9, 1)); F = np.maximum(F, (Y - top) * .8)
    y = Y + .5 * noise(ax, .18, seed + 4, 2) + X * .10 * sx; F = F + .10 * np.sin(y * 1.9) * np.sin(y * .77 + 1) + np.abs(noise(ax, .55, seed + 5, 3)) * .34 - .10                      # beds and faces
    for k in range(3): F += .15 * np.exp(-((y - (2.4 + 3.9 * k + .7 * np.sin(seed + k * 2))) / .10) ** 2)                                                                        # splits right round
    F += np.clip(.05 - np.abs(noise(ax, .32, seed + 6, 3, (1, .35, 1))), 0, .05) * 5 + noise(ax, 3.2, seed + 7, 2) * .025
    if hand:
        u, v = X - sx * .3, Y - 5.2; q = np.sqrt((u / .62) ** 2 + ((v + .1) / .72) ** 2) * .65 - .65; seg = lambda a, b, r: np.hypot(u - (a[0] + (b[0] - a[0]) * (T := np.clip(((u - a[0]) * (b[0] - a[0]) + (v - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2), 0, 1))), v - (a[1] + (b[1] - a[1]) * T)) - r
        for a_, b_ in (((-.45, .55), (-.66, 1.35)), ((-.17, .65), (-.24, 1.70)), ((.13, .65), (.18, 1.72)), ((.42, .55), (.56, 1.46))): q = np.minimum(q, seg(a_, b_, .155))
        q = np.minimum(q, seg((-sx * .5, -.35), (-sx * 1.12, .28), .18)); F += .42 * ss(.10, -.10, q)
    return monuments.solid(F, (ax[0][0], ax[1][0], ax[2][0]), h)


ALL = {"beast_skull": (beast_skull, 11000, 900), "toll_hand": (toll_hand, 9000, 700), "toll_stone0": (lambda: toll_stone(3, 13.6, 1.75, 1.30, -1, True), 9000, 260), "toll_stone1": (lambda: toll_stone(8, 11.6, 1.70, 1.25, 1, False), 8000, 260),
       "keeper_arms0": (lambda: keeper_arms(1, 5), 9000, 900), "keeper_arms1": (lambda: keeper_arms(-1, 6), 9000, 900),
       "keeper0": (lambda: keeper(1, 11), 40000, 1500), "keeper1": (lambda: keeper(-1, 29), 40000, 1500),
       "keeper_head0": (lambda: keeper_head(5, .20, 0), 26000, 300), "keeper_head1": (lambda: keeper_head(8, -.24, 0), 26000, 300),
       "figurehead": (figurehead, 8000, 250), "lord": (lord, 5000, 160), "hound0": (lambda: gale_hound(1, 4), 8000, 300), "hound1": (lambda: gale_hound(-1, 9), 8000, 300)}

def make(k): return ALL[k][0]()


if __name__ == "__main__":
    from multiprocessing import Pool
    want = sys.argv[2:] or list(ALL)
    with Pool(4) as p: got = dict(zip(want, p.map(make, want, 1)))
    monuments.write(sys.argv[1], {"far_" + k: (lambda k=k: got[k], *ALL[k][1:]) for k in want})
