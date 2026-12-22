"""The Long Table (scripts/wonders/kinds/long_table.gd): a board split from one tree,
its chairs and the meal on it. Used by wonders.py. One unit = one metre."""
from monuments import *


class Rod:
    """A straight round bar, thicker or thinner at the far end."""
    def __init__(s, a, b, r, r1=None): s.a, s.b, s.r, s.r1 = A(a), A(b), r, r if r1 is None else r1; m = max(s.r, s.r1); s.lo, s.hi = np.minimum(a, b) - m, np.maximum(a, b) + m
    def __call__(s, p):
        ab = s.b - s.a; t = np.clip((p - s.a) @ ab / (ab @ ab), 0, 1); return np.linalg.norm(p - s.a - t[:, None] * ab, axis=1) - (s.r + (s.r1 - s.r) * t)


class Turned:
    """Turned on a lathe: rows of (height, radius) round the upright through c."""
    def __init__(s, c, rows): s.c = A(c); q = A(rows); s.y, s.r = q[:, 0], q[:, 1]; m = s.r.max(); s.lo, s.hi = s.c + A([-m, s.y[0], -m]), s.c + A([m, s.y[-1], m])
    def __call__(s, p):
        q = p - s.c; y = q[:, 1]; r = np.interp(y, s.y, s.r); d = (np.hypot(q[:, 0], q[:, 2]) - r) * .8
        return np.maximum(d, np.maximum(s.y[0] - y, y - s.y[-1]))


class Slab:
    """A box with rounded corners."""
    def __init__(s, c, h, r): s.c, s.h, s.r = A(c), A(h), r; s.lo, s.hi = s.c - s.h, s.c + s.h
    def __call__(s, p):
        q = np.abs(p - s.c) - s.h + s.r; return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - s.r


def grid(ax): return np.meshgrid(*ax, indexing='ij')
def bent(add, pts, r, k=.015):
    for i in range(len(pts) - 1): add(Rod(pts[i], pts[i + 1], r[i], r[i + 1]), k)
def maker(name):
    a = Animal(name); return a, lambda s, k=.02, cut=False: a.add("b", s, k, mirror=False, cut=cut)


def board():
    """Eleven metres of one oak, bark edges and all, on forked boughs."""
    a, add = maker("board"); rng = np.random.default_rng(5); H = 5.5
    for x0 in np.arange(-H + .5, H, 1.0): add(Slab((x0, .745, 0), (.53, .055, .60), .03), .012)
    for x in (-4.3, -1.5, 1.4, 4.2):
        for s in (-1, 1):
            j = rng.uniform(-.1, .1, 3); foot = (x + j[0], -.25, s * .44); knee = (x + j[1] * .5, .36, s * .17)
            bent(add, [foot, (x + j[0] * .7, .06, s * .36 + j[2] * .3), knee, (x + j[1] * .3, .70, s * .32)], [.095, .078, .082, .070], .04)
            bent(add, [knee, (x + .16 + j[2] * .4, .70, s * .20)], [.060, .046], .05)
        bent(add, [(x, .35, -.17), (x + .02, .39, 0), (x, .35, .17)], [.062, .066, .062], .05)
    def relief(ax, F):
        X, Y, Z = grid(ax); top = np.clip((Y - .62) / .05, 0, 1)
        edge = .50 + .055 * np.sin(X * 1.3 + (Z > 0) * 2.1) + .032 * np.sin(X * 4.1 + (Z > 0)) + noise(ax, 3.5, 4, 2) * .035 - (Y - .74) * .35
        live = np.maximum(np.abs(Z) - edge, np.abs(X) - H + .05 + noise(ax, 6, 9, 2) * .05)
        F2 = np.where(top > 0, np.maximum(F, live), F)
        grain = noise(ax, 9, 7, 3, (.12, 1, 1)) * .006 + cracks_(ax, 3.2, 12) * .30 * top
        bark = noise(ax, 13, 3, 3, (.5, 1, 1)) * .012 * (np.abs(Z) > edge - .05)
        return F2 - F + grain + bark + (1 - top) * noise(ax, 9, 17, 3, (1, .3, 1)) * .012
    return mesh(a, .022, (-5.7, -.30, -.68), (5.7, .86, .68), relief, soft=.45)


def cracks_(ax, f, seed, w=.035): return np.clip(w - np.abs(noise(ax, f, seed, 3, (.10, 1, 1))), 0, w)


def chair(high):
    a, add = maker("chair"); up = 1.42 if high else 1.08
    leg = [(-.10, .021), (.02, .025), (.10, .030), (.14, .022), (.17, .022), (.21, .031), (.32, .033), (.40, .026), (.43, .031), (.48, .026)]
    for s in (-1, 1):
        add(Turned((s * .205, 0, -.18), leg), .008)                                   # f is forward: the front legs
        bent(add, [(s * .215, -.10, .235), (s * .20, .22, .20), (s * .20, .47, .19), (s * .205, up * .76, .235), (s * .215, up, .31)], [.026, .030, .031, .027, .022], .012)
        add(Ball((s * .216, up + .025, .318), (.030, .040, .030)), .012)
        bent(add, [(s * .207, .185, -.17), (s * .205, .20, .01), (s * .207, .18, .20)], [.013, .020, .013], .008)
    bent(add, [(-.2, .20, 0), (0, .205, 0), (.2, .20, 0)], [.013, .020, .013], .008)
    bent(add, [(-.2, .30, -.18), (0, .30, -.18), (.2, .30, -.18)], [.013, .021, .013], .008)
    add(Slab((0, .478, 0), (.248, .026, .235), .022), .01); add(Ball((0, .575, .02), (.27, .098, .25)), .02, True)
    n = 4 if high else 3
    for k in range(n):
        y = .63 + (up - .09 - .63) * k / (n - 1); z = .195 + .115 * np.clip((y - .5) / (up - .5), 0, 1) ** 1.3; h = .036 + (.022 if k == n - 1 else 0)
        for t in np.linspace(-1, 1, 9):
            b = 1 - t * t; add(Slab((t * .19, y + h * .35 * b, z + .030 * b), (.034, h * (1 + .28 * b), .0125), .011), .010)
    def relief(ax, F): return noise(ax, 26, 5, 3, (1, .2, 1)) * .0022 + noise(ax, 6, 8, 2) * .004
    return mesh(a, .0115, (-.27, -.10, -.27), (.27, up + .09, .37), relief, soft=.5)


def roast():
    """A goose, trussed and browned."""
    a, add = maker("roast")
    add(L([(0, .085, .17, .055, .05, .05), (0, .10, .08, .115, .085, .075), (0, .105, -.04, .135, .105, .085), (0, .09, -.14, .085, .07, .06), (0, .085, -.19, .035, .03, .03)]), .02)
    for s in (-1, 1):
        add(Ball((s * .115, .075, .075), (.050, .055, .085), .35), .018)                                       # thigh
        bent(add, [(s * .115, .085, .13), (s * .085, .10, .225)], [.034, .017], .012); add(Ball((s * .083, .102, .235), (.021, .019, .018)), .006)
        bent(add, [(s * .125, .10, -.10), (s * .158, .07, -.02), (s * .13, .07, -.115)], [.030, .024, .015], .010)     # wing, folded
    def relief(ax, F):
        X, Y, Z = grid(ax); return noise(ax, 24, 3, 3) * .0035 + np.abs(np.sin(Z * 95 + noise(ax, 9, 5, 2) * 3)) * .0016 + cracks2(ax, 14, 6) * .22
    return mesh(a, .0062, (-.20, .0, -.24), (.20, .24, .28), relief, soft=.6)


def cracks2(ax, f, seed, w=.05): return np.clip(w - np.abs(noise(ax, f, seed, 3)), 0, w)


def loaf():
    a, add = maker("loaf"); [add(Ball((x, .042, 0), (.075, r, r * 1.15)), .05) for x, r in ((-.09, .050), (-.03, .062), (.03, .063), (.09, .050))]
    for x in (-.085, -.028, .03, .088): add(Rod((x - .028, .112, -.050), (x + .028, .112, .050), .017), .010, True)
    def relief(ax, F): return noise(ax, 16, 3, 3) * .004 + cracks2(ax, 22, 8) * .10
    return mesh(a, .006, (-.18, -.01, -.09), (.18, .12, .09), relief, soft=.6)


def pie():
    a, add = maker("pie"); add(Turned((0, 0, 0), [(0, .112), (.012, .118), (.045, .142), (.052, .142)]), .006); add(Ball((0, .035, 0), (.138, .052, .138)), .012)
    for i in range(26): t = 2 * np.pi * i / 26; add(Ball((.139 * np.cos(t), .054, .139 * np.sin(t)), (.0185, .012, .0185)), .008)       # crimped by thumb
    for i in range(5): t = 2 * np.pi * i / 5; add(Rod((.028 * np.cos(t), .092, .028 * np.sin(t)), (.075 * np.cos(t), .086, .075 * np.sin(t)), .0065), .006, True)
    def relief(ax, F): return noise(ax, 20, 3, 3) * .003 + cracks2(ax, 16, 4) * .08
    return mesh(a, .0058, (-.17, -.005, -.17), (.17, .11, .17), relief, soft=.6)


def fruit():
    """Pears, apples and a bunch of grapes, heaped."""
    a, add = maker("fruit"); rng = np.random.default_rng(4)
    for x, z, y, r in ((-.07, -.03, .04, .042), (.02, -.07, .04, .040), (.06, .02, .042, .043), (-.03, .06, .04, .041), (-.01, -.01, .098, .042)):
        add(Ball((x, y, z), (r, r * .92, r)), .003); add(Ball((x, y + r * .98, z), (.014, .012, .014)), .010, True); add(Rod((x, y + r * .6, z), (x + .008, y + r * 1.45, z + .004), .0028), .002)
    add(Ball((.085, .052, -.075), (.036, .040, .036)), .003); add(Ball((.105, .092, -.092), (.021, .034, .021)), .02)                  # a pear leaning on them
    for i in range(34): t = i / 34; add(Ball((.10 + .055 * t + rng.normal() * .013, .075 - .058 * t + rng.normal() * .008, .035 + .07 * t + rng.normal() * .018), (.0125,) * 3), .002)
    return mesh(a, .0052, (-.14, -.01, -.14), (.20, .165, .16), None, soft=.5)


def goblet():
    a, add = maker("goblet"); add(Turned((0, 0, 0), [(0, .036), (.006, .038), (.014, .018), (.03, .008), (.05, .0085), (.058, .015), (.066, .0085), (.078, .012), (.09, .030), (.115, .039), (.15, .037), (.156, .040)]), .003)
    add(Turned((0, 0, 0), [(.092, .012), (.10, .030), (.12, .034), (.15, .032), (.17, .034)]), .003, True)
    def relief(ax, F): X, Y, Z = grid(ax); return np.sin(np.arctan2(Z, X) * 9) * .0011 * ((Y > .085) & (Y < .135)) + noise(ax, 30, 4, 2) * .0007
    return mesh(a, .0040, (-.046, -.004, -.046), (.046, .165, .046), relief, soft=.5)


def dish():
    """A plate and a spoon, laid straight, and a bowl beside it."""
    a, add = maker("dish")
    add(Turned((0, 0, 0), [(0, .085), (.006, .095), (.014, .135), (.020, .142), (.024, .142)]), .003); add(Turned((0, 0, 0), [(.0105, .088), (.018, .112), (.030, .134)]), .004, True)
    add(Turned((-.235, 0, .02), [(0, .038), (.010, .042), (.030, .074), (.055, .085), (.060, .085)]), .003); add(Turned((-.235, 0, .02), [(.014, .030), (.034, .066), (.070, .079)]), .003, True)
    bent(add, [(.18, .008, -.09), (.18, .012, 0), (.18, .008, .05)], [.0055, .0048, .0045], .002); add(Ball((.18, .010, .075), (.019, .0075, .029)), .004); add(Ball((.18, .020, .075), (.015, .009, .024)), .003, True)
    def relief(ax, F): return noise(ax, 14, 4, 2) * .0012
    return mesh(a, .0050, (-.33, -.004, -.15), (.21, .066, .15), relief, soft=.5)


def bones():
    """What is left on a plate."""
    a, add = maker("bones")
    for (x, z), t, l in (((-.02, .02), .4, .06), ((.03, -.02), 1.9, .05), ((0, -.03), 2.8, .045), ((-.03, -.01), 1.2, .035)):
        d = A([np.cos(t), 0, np.sin(t)]) * l; c = A([x, .022, z]); add(Rod(c - d, c + d + A([0, .008, 0]), .0055), .004)
        for e in (-1, 1):
            for s in (-1, 1): add(Ball(c + e * d + A([-np.sin(t) * .006 * s, .004 * (e > 0) * 2, np.cos(t) * .006 * s]), (.0085,) * 3), .004)
    return mesh(a, .0036, (-.1, .004, -.1), (.1, .05, .1), None, soft=.5)


ALL = {"board": (board, 42000, 400), "chair": (lambda: chair(False), 7000, 200), "chair_high": (lambda: chair(True), 9000, 200), "roast": (roast, 7000, 40), "loaf": (loaf, 2400, 40),
       "pie": (pie, 4500, 40), "fruit": (fruit, 7000, 40), "goblet": (goblet, 1800, 40), "dish": (dish, 3200, 40), "bones": (bones, 1800, 40)}
