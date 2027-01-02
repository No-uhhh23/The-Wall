"""The Leafmother awake (scripts/bosses/colossus/): every part that moves is a sculpt of its own.
    python3 tools/sculpt/mother.py out.bin [names...]      then tools/sculpt/bake_mother.gd (see bake_mother.sh)
One unit = 7.4 m for seat, trunk, ribs; head, mask and hands are in metres / 3.6 and / 2.3. f is forward (the game's -Z).
"""
import sys
import numpy as np
import monuments
from monuments import A, Animal, Ball, L, mesh, noise
from feast import Rod
from places import cracks, grid, path, ss

HEART = A([0, 2.02, -.02])          # the hollow in her breast


def strands(ax, k, sharp, seed, lean=0., f0=-.22, s=1.5):
    """Wood that grew upward and round: long ropes of it, as a height."""
    X, Y, Z = grid(ax); n = noise(ax, s, seed, 3); th = np.arctan2(X, Z - f0)
    return np.abs(np.sin(th * k + n * 3.4 + Y * lean)) ** sharp


def seat():
    """What never moves: hips gone over into roots, a crater of root fins round the waist, toes of root far out."""
    a = Animal("seat"); add = lambda s, k=.10, cut=False: a.add("b", s, k, cut=cut); rng = np.random.default_rng(5)
    add(L([(0, .98, -.22, .58, .44, .44), (0, .72, -.24, .78, .60, .58), (0, .35, -.25, 1.05, .86, .82), (0, -.25, -.25, 1.5, 1.25, 1.2)]), .12)
    for k in range(17):
        th = np.radians(3 + k * 10.9 + rng.uniform(-3, 3)); s, c = np.sin(th), np.cos(th); R = rng.uniform(1.75, 2.45); r = rng.uniform(.10, .20); w = rng.uniform(-.25, .25)
        if c > .80: R *= .80                                     # the way to her hands stays open
        path(add, [(s * .50, 1.22 + .16 * (k % 3), c * .38 - .22, r * .42), (s * .64, .92, c * .50 - .22, r * .9), (s * .98, .50, c * .90 - .22, r * 1.15), (s * 1.40 + c * w, .20 + .12 * (k % 3), c * 1.36 - .22 - s * w, r * .95),
                   (s * R * .88 + c * w * 1.4, .04, c * R * .88 - .22 - s * w * 1.4, r * .55), (s * R * 1.08 + c * w * 2.2, -.14, c * R * 1.08 - .22 - s * w * 2.2, r * .22)], .075, 6)
        for q in range(2):                                     # each splits before it goes under
            e = (-1) ** q * rng.uniform(.22, .5); p = (s * 1.40 + c * w, .20 + .12 * (k % 3), c * 1.36 - .22 - s * w)
            path(add, [(*p, r * .55), (p[0] + s * .35 + c * e * .6, .10, p[2] + c * .35 - s * e * .6, r * .42), (p[0] + s * .62 + c * e * 1.3, -.10, p[2] + c * .62 - s * e * 1.3, r * .16)], .05)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 1.5, 95, 3)
        return (strands(ax, 15, .6, 41, 1.2) - .62) * .06 * ss(1.5, .5, np.hypot(X, Z + .22)) + cracks(ax, 1.6, 96, .035) * .7 + noise(ax, 6, 97, 2) * .013 + np.sin((Y * 5 + n * 3) * 6) * .006
    return mesh(a, .021, (-.03, -.22, -2.75), (2.75, 1.55, 2.45), relief, True, soft=.55)


def trunk():
    """Waist to neck and both arms to the wrist: ropes of wood wound about a woman's shape, her breast open."""
    a = Animal("trunk"); add = lambda s, k=.08, cut=False: a.add("b", s, k, cut=cut); rng = np.random.default_rng(8)
    add(L([(0, 3.46, .10, .15, .14, .14), (0, 3.10, -.17, .165, .15, .16), (0, 2.80, -.24, .22, .17, .20), (0, 2.56, -.24, .50, .23, .26), (0, 2.18, -.22, .55, .35, .36), (0, 1.68, -.20, .41, .30, .31), (0, 1.22, -.22, .47, .36, .36), (0, .70, -.25, .58, .44, .44)]), .11)
    path(add, [(.04, 2.66, -.05, .045), (.30, 2.72, -.06, .055), (.58, 2.66, -.18, .06)], .05)                          # collarbone
    add(Ball((.655, 2.50, -.21), (.20, .19, .20)), .09)
    path(add, [(.60, 2.53, -.21, .165), (.78, 2.26, -.15, .150), (.92, 1.92, -.02, .125), (1.01, 1.60, .10, .112), (1.02, 1.44, .20, .135), (.96, 1.18, .46, .145), (.84, .88, .78, .128), (.68, .62, 1.08, .108), (.56, .48, 1.26, .100), (.50, .40, 1.38, .092)], .06, 8)      # arm
    path(add, [(.70, 2.40, -.04, .07), (.88, 2.06, .04, .085), (.99, 1.68, .15, .05)], .05)                              # its biceps, and the cords of the forearm
    for q in range(3): path(add, [(1.05 - .05 * q, 1.42, .14 + .08 * q, .050), (1.03 - .09 * q, 1.15, .50, .058), (.82 - .08 * q, .84, .84 + .02 * q, .042), (.58, .50 + .03 * q, 1.24, .022)], .018)
    for k in range(22):                                                                                                 # ropes over breast, belly and back; those in front part round the hollow
        th = np.radians(4 + k * 8.0 + rng.uniform(-2, 2)); s, c = np.sin(th), np.cos(th); w = rng.uniform(-.10, .10); r = rng.uniform(.038, .075); end = rng.uniform(0, .35)
        part = .20 * max(c, 0) ** 3 * (1 if s > .05 else 1.6)
        path(add, [(s * .15, 3.42, c * .13 + .07, r * .7), (s * .17, 3.14, c * .16 - .15, r), (s * .25, 2.86, c * .20 - .22, r * 1.15), (s * .45 + w * .4 + part * .5, 2.58, c * .26 - .23, r * 1.15), (s * .545 + w + part, 2.14, c * .375 - .21, r * 1.05),
                   (s * .425 + w * 1.4 + part * .4, 1.68, c * .33 - .20, r), (s * .46 + w * .6, 1.24, c * .38 - .22, r * 1.1), (s * .60, .80 - end, c * .50 - .24, r * .7)], .016)
    for k in range(5):                                                                                                  # and round the arms
        t = k * 1.256; arm = [(.62, 2.54, -.21, .175), (.78, 2.26, -.15, .158), (.92, 1.92, -.02, .132), (1.01, 1.60, .10, .118), (1.02, 1.40, .24, .142), (.96, 1.18, .46, .150), (.84, .88, .78, .132), (.68, .62, 1.08, .112), (.56, .48, 1.26, .102), (.50, .40, 1.38, .09)]
        path(add, [(.32, 2.86 - .05 * k, -.24 + .1 * np.cos(t), .05)] + [(x + q * np.cos(t + j * .55), y + q * .6 * np.cos(t + j * .55) * .5, f + q * np.sin(t + j * .55), .046 - .0035 * j) for j, (x, y, f, q) in enumerate(arm)], .014)
    add(Ball((1.05, 1.50, .13), (.165, .17, .15)), .05); add(Ball((1.13, 1.56, .08), (.075, .09, .08)), .03); add(Ball((1.01, 1.36, .30), (.165, .17, .17)), .06); add(Ball((.95, 1.16, .50), (.150, .16, .17)), .06)     # a burl for an elbow, a forearm with flesh on it
    add(Ball((.72, 2.66, -.20), (.18, .14, .19)), .05); add(Ball((.84, 2.48, -.28), (.13, .17, .15)), .04)
    line = A([(.62, 2.60, -.21), (.80, 2.30, -.15), (.93, 1.95, -.02), (1.03, 1.62, .10), (1.03, 1.40, .24), (.96, 1.18, .46), (.84, .88, .78), (.68, .62, 1.08)]); thick = [.20, .165, .135, .135, .165, .165, .14, .115]
    wr = A((.50, .40, 1.38)); wd = A((-.06, -.08, .12)); wd = wd / np.linalg.norm(wd); wu = np.cross(wd, A((1, 0, 0))); wu /= np.linalg.norm(wu); wv = np.cross(wd, wu)
    for k in range(13):
        t = k * .4833; o = wu * np.cos(t) + wv * np.sin(t); o2 = wu * np.cos(t + .5) + wv * np.sin(t + .5); ln = (.20, .11, .26, .15)[k % 4]
        path(add, [(*(wr - wd * .30 + o * .085), .030), (*(wr - wd * .08 + o * .095), .036), (*(wr + wd * .05 + o2 * .102), .030), (*(wr + wd * ln * .6 + o2 * .118), .020), (*(wr + wd * ln + o2 * (.125 + .03 * (k % 3))), .004)], .016, 5)
    for k in range(34):                                                                                                 # plates of bark that stand off, and what broke off there
        u = rng.uniform(.1, 6.6); i = int(u); p = line[i] + (line[i + 1] - line[i]) * (u - i); w = line[i + 1] - line[i]; w = w / np.linalg.norm(w); r = thick[i] + (thick[i + 1] - thick[i]) * (u - i)
        o = rng.normal(size=3); o[0] += .5; o -= w * o.dot(w); o /= np.linalg.norm(o); q = p + o * r * .92; ln = rng.uniform(.07, .15)
        if k % 4: path(add, [(*(q - w * ln), .020), (*(q + o * .018), .032), (*(q + w * ln + o * .045), .007)], .010, 4)
        else: path(add, [(*(q - o * .03), .034), (*(q + o * ln * .8 - w * .03), .022), (*(q + o * ln * 1.5 - w * .09 + rng.normal(size=3) * .02), .011)], .02, 4)
    add(Ball(HEART + A([0, 0, .10]), (.235, .36, .30)), .05, True)                                                       # the hollow, taller than a door
    add(Ball(HEART + A([0, -.02, -.10]), (.20, .28, .20)), .05, True)
    for k in range(7): path(add, [(.03 + .03 * k, 2.02 + .30 * np.cos(k), -.26, .02), (.06 + .02 * k, 2.0 + .22 * np.cos(k), -.20, .016), (.02, 2.02 + .08 * np.cos(k), -.10, .008)], .01)
    def relief(ax, F):
        X, Y, Z = grid(ax); body = ss(.72, .5, np.abs(X)); n = noise(ax, 2.2, 95, 3)
        inside = ss(1.15, .8, np.sqrt((X / .25) ** 2 + ((Y - HEART[1]) / .38) ** 2 + ((Z - .05) / .34) ** 2))
        bark = (strands(ax, 21, .6, 43, 1.6) - .62) * .034 * body + (np.abs(np.sin((X * 26 - Z * 20 + n * 3))) ** .6 - .6) * .034 * (1 - body)
        return bark * (1 - .6 * inside) + cracks(ax, 1.8, 96, .03) * .55 * (1 - inside) + noise(ax, 7, 97, 2) * .009 + np.sin((Y * 9 + n * 2) * 7) * .010 * inside
    return mesh(a, .0165, (-.03, .06, -.85), (1.30, 3.62, 1.72), relief, True, soft=.5)


def ribs():
    """Half of the lattice over the hollow (her left, +x): roots that grew shut over it. Hinge at x .30."""
    a = Animal("ribs"); add = lambda s, k=.012, cut=False: a.add("b", s, k, mirror=False, cut=cut); rng = np.random.default_rng(3)
    for k in range(8):
        y = 2.34 - k * .088; w = .285 * np.sqrt(max(.10, 1 - ((y - 2.02) / .42) ** 2)) + .05; r = rng.uniform(.021, .034); d = rng.uniform(-.05, .05)
        path(add, [(w + .05, y + .05, .055, r * 1.25), (w * .86, y + .02, .135, r * 1.1), (w * .48, y - .012 + d * .4, .195, r), (w * .12, y - .03 + d, .212, r * .7), (-.035 + .03 * (k % 2), y - .03 + d * 1.5, .205, r * .3)], .012, 6)
    path(add, [(.27, 2.40, .07, .03), (.325, 2.20, .09, .034), (.33, 1.98, .09, .036), (.29, 1.72, .08, .03)], .02)
    for k in range(5): path(add, [(.25 - .04 * k, 2.36 - .06 * k, .15, .012), (.17 - .01 * k, 2.15 - .05 * k, .20, .014), (.14 + .02 * k, 1.88, .19, .012), (.20, 1.70, .14, .008)], .008)
    return mesh(a, .0075, (-.10, 1.60, -.02), (.42, 2.50, .30), lambda ax, F: noise(ax, 22, 5, 2) * .0035 + np.abs(np.sin(noise(ax, 5, 6, 2) * 9)) * .004, soft=.5)


def skull():
    """Her head without the face: hair of root drawn back, the stumps of her crown, and in front a hollow with splinters round it."""
    a = Animal("head"); add = lambda s, k=.06, cut=False: a.add("b", s, k, cut=cut)
    add(Ball((0, .36, -.16), (.70, .78, .80)), .1); add(Ball((0, -.18, .02), (.50, .60, .52)), .2)
    add(L([(0, -.42, -.18, .32, .30, .32), (0, -1.05, -.24, .29, .32, .30), (0, -1.6, -.24, .25, .29, .27)]), .12)
    add(Ball((0, .10, .50), (.40, .58, .56)), .05, True); add(Ball((0, .0, .25), (.30, .42, .40)), .06, True)
    for k in range(11):
        th = np.radians(30 + k * 14.0); s, c = np.sin(th), np.cos(th); r = .085 + .028 * (k % 3); e = .22 * ((k * 5) % 4)
        path(add, [(s * .20, 1.05, c * .30 - .12, r * .8), (s * .56, .90 - .06 * c, c * .74 - .10, r), (s * .75, .44, c * .84 - .12, r), (s * (.77 + .05 * (k % 2)), -.10, c * .82 - .14, r * .95),
                   (s * .71, -.65 - e * .3, c * .74 - .16, r * .85), (s * (.80 + .12 * (k % 2)), -1.25 - e, c * .82 - .14, r * .55), (s * .88, -1.75 - e * .7, c * .94 - .1, .018)], .03)
        path(add, [(s * .24, 1.02, c * .34 - .12, .03), (s * .62, .84, c * .78 - .10, .04), (s * .81, .40, c * .90 - .12, .036), (s * (.80 + .09 * (k % 2)), -.2, c * .88 - .14, .04), (s * .80, -.9 - e, c * .84 - .15, .03), (s * .90, -1.35 - e, c * .9 - .1, .01)], .014)
    for k in range(8):
        th = np.radians(8 + k * 24); s, c = np.sin(th), np.cos(th)
        path(add, [(s * .40, .92, c * .45 - .14, .15), (s * .58, 1.28, c * .62 - .16, .12), (s * .80, 1.62 + .10 * (k % 2), c * .84 - .18, .085)], .06)
        path(add, [(s * .52, 1.10, c * .56 - .15, .07), (s * .74, 1.30, c * .80 - .17, .055), (s * 1.00, 1.38 + .12 * (k % 2), c * 1.05 - .18, .02)], .05)
    for k in range(13):                                                                                                   # splinters leaning into the hollow: what she has for teeth
        y = .58 - k * .088; w = .40 * np.sqrt(max(.05, 1 - ((y - .10) / .60) ** 2)); ln = .17 + .07 * ((k * 3) % 4) / 3
        path(add, [(w + .05, y, .42, .032), (w - ln * .5, y - .02, .50, .020), (w - ln, y - .05, .50, .003)], .012)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 1.6, 90, 3); ins = ss(1.25, .9, np.sqrt((X / .40) ** 2 + ((Y - .1) / .58) ** 2 + ((Z - .5) / .56) ** 2))
        return (np.abs(np.sin(np.arctan2(X, Z + .12) * 19 + n * 5 + Y * 1.5)) ** .6 - .6) * .032 * (1 - ins) + cracks(ax, 1.4, 91, .035) * .5 * (1 - ins) + noise(ax, 7, 92, 2) * .006 + np.sin((Y * 6 + n * 3) * 9) * .014 * ins
    return mesh(a, .0165, (-.02, -2.30, -1.35), (1.45, 1.95, 1.05), relief, True, soft=.55)


def face(side):
    """Half of her face: a mask of smooth wood, an inch thick at this size, holes for the eyes. It split along a crooked line."""
    a = Animal("face"); add = lambda s, k=.06, cut=False: a.add("b", s, k, mirror=True, cut=cut)
    add(Ball((0, .34, -.12), (.66, .76, .80)), .1); add(Ball((0, -.22, .16), (.545, .66, .60)), .2); add(Ball((0, -.71, .44), (.165, .15, .16)), .16)
    add(Ball((.33, -.07, .50), (.20, .145, .19)), .14)
    add(L([(.04, .285, .87, .065, .060, .07), (.17, .315, .865, .085, .065, .085), (.36, .335, .735, .085, .065, .085), (.53, .25, .50, .05, .05, .06), (.62, .12, .34, .02, .02, .02)]), .06)                 # brow: heavy, drawn down to the nose
    for k in range(5): path(add, [(.05 + .03 * k, .30 + .045 * k, .88 - .02 * k, .020), (.20 + .05 * k, .37 + .07 * k, .80 - .05 * k, .034), (.42 + .05 * k, .36 + .09 * k, .58 - .06 * k, .030), (.60, .20 + .10 * k, .30 - .03 * k, .014)], .022)      # the brow is roots, not flesh
    add(Ball((.275, .115, .84), (.215, .150, .25)), .05, True)
    add(Ball((.36, -.33, .62), (.15, .24, .15)), .09, True)                                                              # cheeks fallen in
    path(add, [(.17, -.02, .80, .018), (.33, -.085, .74, .050), (.50, -.03, .52, .058), (.60, .10, .32, .03)], .035)            # cheekbone
    path(add, [(.60, .05, .32, .035), (.53, -.30, .40, .045), (.40, -.60, .46, .050), (.18, -.80, .52, .05), (0, -.85, .55, .05)], .05)      # jaw
    add(L([(0, .34, .77, .055, .05, .05), (0, .14, .84, .05, .055, .06), (0, -.03, .925, .065, .065, .075), (0, -.10, .93, .075, .05, .07), (0, -.145, .84, .07, .03, .05)]), .05)   # nose
    add(Ball((.073, -.105, .85), (.045, .042, .06)), .03); add(Ball((.038, -.152, .88), (.022, .018, .03)), .01, True)
    path(add, [(0, -.285, .83, .040), (.12, -.300, .79, .036), (.25, -.375, .66, .028), (.33, -.50, .54, .014)], .03)          # lips like the lips of an old wound in a trunk, drawn down
    path(add, [(0, -.475, .80, .046), (.12, -.480, .76, .038), (.24, -.490, .64, .024)], .03)
    add(L([(0, -.380, .84, .07, .046, .16), (.13, -.395, .78, .06, .038, .16), (.25, -.445, .66, .03, .020, .10), (.33, -.53, .54, .012, .010, .05)]), .012, True)
    for k in range(3): path(add, [(.02 + .08 * k, -.30, .80 - .03 * k, .012), (.035 + .08 * k, -.39, .80 - .035 * k, .007), (.02 + .09 * k, -.47, .78 - .04 * k, .011)], .008)      # grown half shut
    add(Ball((0, -.225, .87), (.022, .055, .02)), .03, True)
    add(Ball((.268, .118, .62), (.165, .092, .30)), .018, True)                                                          # the eye's own hole, an almond
    for k in range(3): path(add, [(.30 + .05 * k, .62 + .05 * k, .58 - .08 * k, .02), (.47 + .03 * k, .36, .55 - .07 * k, .026), (.545 + .02 * k, .0, .44 - .06 * k, .024), (.50, -.42, .36 - .06 * k, .012)], .02)      # veins at the temple
    path(add, [(.06, -.55, .66, .012), (.16, -.72, .52, .018), (.22, -1.0, .30, .014)], .02)
    inner = Animal("in"); iadd = lambda s, k=.06, cut=False: inner.add("b", s, k, mirror=True, cut=cut)
    iadd(Ball((0, .30, -.14), (.55, .62, .70)), .1); iadd(Ball((0, -.20, .12), (.43, .54, .46)), .2)
    def relief(ax, F):
        X, Y, Z = grid(ax); _, G = inner.field(ax[0][1] - ax[0][0], [q[0] for q in ax], [q[-1] for q in ax])
        G = G[:F.shape[0], :F.shape[1], :F.shape[2]]; n = noise(ax, 1.6, 90, 3); m = noise(ax, 4, 77, 2)
        flow = np.abs(X) * 15 + n * 6.5 + np.abs(Y + .1) * 2.2; fur = np.abs(np.sin(flow)) ** .55; fine = np.abs(np.sin(flow * 2.7 + m * 5)) ** .6
        grain = (fur - .62) * .030 * ss(.02, .22, np.abs(X)) + (fine - .6) * .013 + np.sin((Y * 7.0 + n * 3.2) * 5.5) * .004      # furrows that run with the trunk's
        out = F + grain + cracks(ax, 1.5, 93, .03) * .75 + cracks(ax, 3.4, 94, .03) * .35 + noise(ax, 8, 92, 2) * .006
        seam = X + .045 * np.sin(Y * 7.3 + 1.0) + .030 * np.sin(Y * 17.0) + .012 * np.sign(np.sin(Y * 31 + m * 6))
        out = np.maximum(out, -G)                                                                                         # hollow behind
        out = np.maximum(out, .16 - Z - .10 * np.cos(Y * 9) * .3)                                                          # only what faces you
        out = np.maximum(out, Y - .80 - .05 * np.sin(X * 14)); out = np.maximum(out, -.93 - Y)
        out = np.maximum(out, (.004 - seam) if side > 0 else (seam + .004))
        return out - F
    return mesh(a, .0125, (-.72, -1.0, .05), (.72, .95, 1.10), relief, soft=.5)


def hand():
    """A right hand of wood, palm toward y, fingers straight along f: the game bends them (bones at the knuckles)."""
    a = Animal("hand"); add = lambda s, k=.04, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    path(add, [(.02, .03, -1.22, .15), (.01, .01, -.95, .185), (0, 0, -.58, .225)], .06)
    for k in range(9):
        t = k * .698; path(add, [(np.cos(t) * .15, np.sin(t) * .15 + .02, -1.28, .012), (np.cos(t + .3) * .19, np.sin(t + .3) * .18 + .02, -1.0, .050), (np.cos(t + .8) * .26, np.sin(t + .8) * .15, -.55, .040), (np.cos(t + 1.0) * .34, np.sin(t + 1.0) * .10, -.15, .012)], .016)
    add(Ball((0, -.02, -.05), (.43, .155, .54)), .08); add(Ball((-.26, .05, -.22), (.17, .13, .30)), .07); add(Ball((.27, .05, -.20), (.13, .12, .32)), .07); add(Ball((0, .05, .34), (.37, .08, .12)), .06)
    add(Ball((0, .18, -.02), (.19, .085, .26)), .09, True)
    for x, z, ln, r in FINGERS:
        for j, (t0, t1) in enumerate(((0, .42), (.42, .74), (.74, 1.0))):
            d = x * .18; p = lambda t: (x + d * t, .0, z + ln * t)
            path(add, [(*p(t0), r * (1.22 - .10 * j)), (*p((t0 + t1) / 2), r * (.90 - .11 * j)), (*p(t1), r * (1.04 - .12 * j))], .022, 5)
        path(add, [(*p(.97), r * .62), (x + d * 1.1, -.01, z + ln * 1.10, r * .46), (x + d * 1.22, .01, z + ln * 1.24, .008)], .02)      # the tip runs out in a thorn
        path(add, [(x * .9, -.10, .0, .022), (x * 1.02, -.02 - r * .9, z + ln * .12, .026), (x + d * .5, -r * .85, z + ln * .5, .020), (x + d * .9, -r * .7, z + ln * .9, .008)], .014)      # root over the knuckles
    path(add, [(-.28, .02, -.34, .13), (-.50, .06, -.10, .128), (-.64, .09, .16, .108)], .05); path(add, [(-.64, .09, .16, .108), (-.71, .11, .38, .088), (-.73, .12, .54, .05), (-.74, .13, .66, .008)], .03)
    for k in range(7): path(add, [(-.2 + .07 * k, -.16 + .01 * k, -1.25, .030), (-.18 + .06 * k, -.19, -.6, .034), (-.30 + .10 * k, -.15, .0, .028), (-.33 + .11 * k, -.08, .30, .012)], .014)
    for k in range(4): path(add, [(-.12 + .09 * k, .19, -1.2, .026), (-.10 + .07 * k, .19, -.72, .028), (-.20 + .13 * k, .12, -.3, .012)], .014)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 2, 99, 3)
        return np.sin((Z * 6 + n * 2.5) * 6) * .005 + cracks(ax, 2.2, 98, .035) * .4 + (np.abs(np.sin(X * 30 + n * 5)) ** .6 - .6) * .012 * ss(.12, -.05, Y) + noise(ax, 8, 94, 2) * .005
    return mesh(a, .0135, (-.95, -.42, -1.38), (.72, .46, 1.75), relief, soft=.5)


FINGERS = ((-.32, .33, .86, .124), (-.11, .43, 1.04, .132), (.12, .42, .98, .126), (.33, .28, .78, .108))


def heart():
    """What sits in the hollow: a seed as large as a man, ribbed, roots holding it."""
    a = Animal("heart"); add = lambda s, k=.06, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    add(L([(0, .98, 0, .05, .05, .05), (0, .70, 0, .30, .28, .28), (0, .25, 0, .50, .46, .46), (0, -.25, 0, .47, .44, .44), (0, -.70, 0, .24, .24, .24), (0, -1.0, 0, .03, .03, .03)]), .05)
    for k in range(9):
        t = k * .698 + .2; w = lambda y, r: (np.sin(t + y * .9) * r, y, np.cos(t + y * .9) * r)
        path(add, [(*w(1.35, .10), .05), (*w(.95, .17), .055), (*w(.55, .40), .05), (*w(.05, .505), .046), (*w(-.45, .395), .038), (*w(-.85 + .2 * (k % 3), .16), .016)], .02)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 2.4, 7, 3); th = np.arctan2(X, Z)
        return (np.abs(np.sin(th * 9 + Y * 4 + n * 3)) ** .6 - .6) * .03 + cracks(ax, 3.0, 8, .04) * .7 + noise(ax, 9, 9, 2) * .006
    return mesh(a, .018, (-.68, -1.08, -.68), (.68, 1.48, .68), relief, soft=.55)


ALL = {"seat": (seat, 90000, 4200), "trunk": (trunk, 110000, 0), "ribs": (ribs, 16000, 0), "skull": (skull, 64000, 0),
       "face_l": (lambda: face(1), 30000, 0), "face_r": (lambda: face(-1), 30000, 0), "hand": (hand, 40000, 0), "heart": (heart, 16000, 0)}

if __name__ == "__main__":
    want = sys.argv[2:] or list(ALL)
    monuments.write(sys.argv[1], {n: ALL[n] for n in want})
