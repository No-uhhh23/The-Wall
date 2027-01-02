"""What hangs inside Moonfall (scripts/bosses/hatchling/): every part that moves is a sculpt of its own.
    bash tools/sculpt/bake_mother.sh --hatch [names...]
One unit = 5 m for the trunk, 2.9 m for the skull and the jaw, 1.7 m for a hand, 1 m for the heart. f is forward (the game's -Z).
"""
import sys
import numpy as np
import monuments
from monuments import A, Animal, Ball, L, mesh, noise
from places import cracks, grid, path, ss

HEART = A([0, 1.22, .16])
FINGERS = ((-.25, .30, 1.20, .066), (-.085, .38, 1.48, .070), (.095, .37, 1.40, .068), (.26, .27, 1.05, .062))
ARM = ((.44, 1.60, -.02, .135), (.60, 1.47, -.05, .130), (.76, 1.18, -.10, .078), (.93, .86, -.13, .060), (1.00, .72, -.13, .108), (1.00, .58, -.06, .088), (.94, .28, .08, .058), (.86, -.05, .22, .046), (.80, -.28, .32, .054))


def trunk():
    """Nothing was ever fed to it. A spine with hide drawn over it, a cage of ribs that never closed, and arms that kept growing."""
    a = Animal("trunk"); add = lambda s, k=.06, cut=False: a.add("b", s, k, cut=cut); rng = np.random.default_rng(4)
    add(L([(0, -1.25, -.26, .035, .035, .035), (0, -.95, -.22, .060, .055, .06), (0, -.60, -.14, .095, .085, .09), (0, -.28, -.07, .135, .12, .13), (0, .02, -.02, .215, .15, .17)]), .06)          # what should have been legs: it runs out into the cord
    add(L([(0, .02, -.02, .215, .15, .17), (0, .32, -.03, .145, .125, .15), (0, .58, -.04, .165, .15, .15), (0, .86, -.02, .285, .235, .16), (0, 1.20, -.02, .345, .285, .22), (0, 1.48, -.05, .315, .225, .18), (0, 1.66, -.07, .18, .15, .15)]), .07)
    add(L([(0, 1.62, -.08, .125, .13, .12), (0, 1.86, -.02, .092, .105, .10), (0, 2.10, .09, .088, .10, .10), (0, 2.30, .22, .10, .11, .11)]), .06)                                          # the neck, long
    add(Ball((.20, .03, -.02), (.10, .13, .10)), .06)                                                                 # hips with nothing under them
    path(add, [(.02, 1.60, .09, .030), (.18, 1.655, .11, .034), (.36, 1.64, .03, .036), (.48, 1.62, -.03, .05)], .025)     # collarbone
    add(L([(.14, 1.58, -.20, .05, .09, .04), (.33, 1.44, -.24, .10, .15, .035), (.30, 1.18, -.23, .05, .08, .03)]), .04)    # shoulder blade
    path(add, [(x, y, z, r * .74) for x, y, z, r in ARM], .030, 6)
    path(add, [(.50, 1.60, .02, .05), (.68, 1.34, -.02, .062), (.84, 1.02, -.07, .040), (.95, .78, -.09, .022)], .022)      # biceps
    path(add, [(.52, 1.55, -.10, .05), (.72, 1.25, -.17, .058), (.90, .92, -.19, .036), (1.02, .72, -.19, .03)], .022)
    for q in range(4): path(add, [(1.02 - .02 * q, .66, -.14 + .05 * q, .030), (1.03 - .05 * q, .44, -.03 + .03 * q, .036), (.95 - .04 * q, .14, .12 + .02 * q, .020), (.84 - .02 * q, -.18, .25 + .03 * q, .010)], .012)      # cords of the forearm
    add(Ball((1.03, .72, -.18), (.060, .085, .055)), .03); add(Ball((1.06, .68, -.06), (.045, .06, .05)), .02); add(Ball((.955, .70, -.05), (.04, .06, .05)), .02)     # two knobs and the point of the elbow
    path(add, [(1.02, .74, -.20, .050), (1.05, .84, -.31, .028), (1.05, .97, -.38, .003)], .02, 6)
    for q in range(6): t = q / 5; b = A([.56, 1.50, -.14]) * (1 - t) + A([.95, .92, -.19]) * t; ln = .09 + .07 * np.sin(t * 3.1); path(add, [(*(b + A([0, 0, .03])), .020), (*(b + A([.02, .03, -.5 * ln])), .013), (*(b + A([.03, .09, -ln])), .002)], .012, 4)      # thorns along the back of it, as on the spine
    for q in range(5): t = q / 4; b = A([1.0, .56, -.13]) * (1 - t) + A([.87, -.10, .16]) * t; ln = .11 - .05 * t; path(add, [(*(b + A([0, .01, .03])), .016), (*(b + A([.02, .05, -.5 * ln])), .011), (*(b + A([.03, .12, -ln])), .002)], .012, 4)
    for q in range(7):                                                                                                # long lean strands that wind down the whole arm, hollows between them
        pts = []
        for j, (x, y, z, r) in enumerate(ARM):
            p0, p1 = A(ARM[max(j - 1, 0)][:3]), A(ARM[min(j + 1, len(ARM) - 1)][:3]); d = (p1 - p0) / np.linalg.norm(p1 - p0); u = np.cross(d, [0, 0, 1.]); u /= np.linalg.norm(u); v = np.cross(d, u)
            w = q * 2 * np.pi / 7 + j * .24; e = A([x, y, z]) + (u * np.cos(w) + v * np.sin(w)) * r * .97; pts.append((*e, r * (.20, .30, .38, .30, .20, .36, .34, .24, .16)[j]))
        path(add, pts, .010, 6)
    for k in range(3): path(add, [(.06 + .05 * k, 2.20, .17 - .04 * k, .022), (.075 + .05 * k, 1.95, .04 - .03 * k, .024), (.07 + .09 * k, 1.68, .04 - .04 * k, .018)], .016)       # cords of the neck
    for k in range(27):                                                                                               # every knuckle of the spine stands out
        t = k / 26; y = -1.05 + 3.25 * t; f = np.interp(y, [-1.25, -.28, .32, .9, 1.25, 1.62, 1.9, 2.3], [-.27, -.17, -.17, -.25, -.30, -.21, -.11, .11]); big = np.interp(y, [-1.1, 0, .9, 1.4, 2.2], [.45, .8, 1.1, 1.25, .7])
        add(Ball((0, y, f), (.030 * big, .036, .046 * big)), .018); path(add, [(0, y, f - .02, .024 * big), (0, y - .045, f - .075 * big, .013 * big), (0, y - .09, f - .12 * big, .002)], .012, 4)
    add(Ball(HEART + A([0, .0, .06]), (.205, .33, .225)), .045, True); add(Ball((0, .78, .17), (.15, .24, .13)), .06, True)        # open in front from the collarbones to the belly
    for k in range(9):                                                                                                # ribs that reach for each other and do not meet
        y = 1.52 - k * .098; w = (.235, .285, .318, .338, .345, .335, .31, .275, .23)[k]; d = (.15, .19, .215, .23, .235, .225, .20, .165, .12)[k]; gap = (.03, .035, .05, .065, .075, .095, .12, .145, .15)[k]; r = .026 - .0008 * k
        path(add, [(w * .80, y + .09, -.15, r), (w * 1.02, y + .035, -.02, r * 1.1), (w * .93, y - .02, d * .62, r * 1.1), (w * .58, y - .055, d * .98, r), (gap + .03, y - .06, d * 1.05, r * .8), (gap, y - .045 + .012 * (k % 3), d * 1.02, r * .35)], .012, 7)
    for k in range(6):                                                                                                # strings across the gap
        y = 1.42 - k * .12 + rng.uniform(-.03, .03); path(add, [(.16, y, .19, .008), (0, y - rng.uniform(.02, .07), .17, .0045)], .006, 4)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 2.0, 21, 3); m = noise(ax, 6, 22, 2); arm = ss(.36, .5, np.abs(X))
        fold = (np.abs(np.sin(Y * 34 + n * 6)) ** .7 - .6) * .0075 * ss(.55, .25, Y) * ss(-1.3, -.9, Y)                       # wrinkled where it thins
        cord = (np.abs(np.sin((X * 20 - Z * 24) + n * 2.2)) ** .7 - .6) * .010 * arm
        return fold + cord + m * .0045 + (np.abs(np.sin(Y * 21 + np.abs(X) * 4)) ** .8 - .6) * .009 * ss(.9, 1.0, Y) * ss(1.6, 1.5, Y) * (1 - arm) * ss(.08, -.05, Z)
    return mesh(a, .0125, (-.03, -1.32, -.52), (1.16, 2.46, .48), relief, True, soft=.5)


def skull():
    """A dome with no eyes in it, drawn out behind into the two points of a new moon. Whatever it was to see was going to be very bright."""
    a = Animal("skull"); add = lambda s, k=.05, cut=False: a.add("b", s, k, cut=cut)
    add(Ball((0, .22, .02), (.36, .33, .50)), .10); add(Ball((0, .30, -.30), (.34, .28, .40)), .14); add(L([(0, .10, .36, .22, .20, .24), (0, -.02, .66, .150, .125, .18), (0, -.06, .86, .085, .075, .08)]), .10)      # a long blunt muzzle
    add(L([(0, -.12, -.42, .17, .17, .17), (0, -.06, -.25, .20, .19, .2)]), .10)
    path(add, [(.10, .36, -.34, .24), (.34, .48, -.46, .20), (.62, .72, -.48, .150), (.80, 1.06, -.38, .105), (.84, 1.42, -.16, .066), (.77, 1.68, .08, .036)], .07, 8); path(add, [(.79, 1.60, .0, .052), (.755, 1.77, .16, .034), (.71, 1.88, .30, .016), (.68, 1.94, .40, .001)], .008, 8)                    # the horns of the moon
    for k in range(4): path(add, [(.20 + .03 * k, .30 - .05 * k, .44 - .18 * k, .024), (.30 + .03 * k, .20 - .03 * k, .25 - .2 * k, .030), (.30 + .02 * k, .06, -.02 - .18 * k, .018)], .022)                         # folds where eyes would be
    add(Ball((.265, .145, .41), (.060, .035, .10)), .035, True)                                                          # and the dents for them
    path(add, [(.06, .30, .50, .03), (.17, .36, .36, .055), (.30, .30, .22, .05), (.36, .18, .10, .03)], .05)              # a heavy brow
    add(Ball((.165, .215, .475), (.095, .060, .075)), .035, True)                                                         # under it the hollows, grown shut
    path(add, [(.085, .225, .475, .010), (.165, .190, .462, .016), (.245, .215, .405, .010)], .014)                        # the seam where the lids met
    path(add, [(0, .10, .70, .020), (0, .26, .52, .034), (0, .47, .30, .030), (0, .56, .02, .034), (0, .50, -.30, .05)], .05)  # keel along the crown
    for k in range(3): path(add, [(.02, .50 - .05 * k, .22 + .10 * k, .008), (.10 + .02 * k, .47 - .06 * k, .18 + .11 * k, .020), (.22 + .02 * k, .40 - .06 * k, .06 + .11 * k, .018), (.31, .30 - .05 * k, -.06 + .1 * k, .008)], .020)
    path(add, [(.26, .06, .36, .030), (.33, -.02, .10, .042), (.28, -.10, -.16, .03)], .03)                                # cheekbone
    add(L([(0, -.20, .90, .035, .045, .10), (0, -.21, .60, .100, .055, .14), (0, -.19, .25, .165, .06, .2), (0, -.17, .0, .14, .06, .16)]), .02, True)                                                            # the roof of the mouth
    for s in (0, 1):
        for k in range(11 - 2 * s):                                                                                       # two rows, and none of them straight
            t = k / 10; z = .875 - t * .80 - s * .03; x = np.interp(t, [0, .25, 1], [.020, .095, .195]) - .034 * s; ln = (.19, .13, .26, .12, .17)[k % 5] * (1 - .45 * t) * (1 - .35 * s)
            path(add, [(x, -.10, z, .020), (x + .012, -.16 - ln * .45, z + .020, .0135), (x + .002, -.16 - ln, z - .01, .0015)], .008, 4)
    for k in range(3): path(add, [(.055 + .02 * k, .03 + .05 * k, .72 - .1 * k, .012), (.11 + .03 * k, .02 + .06 * k, .55 - .12 * k, .016), (.16 + .04 * k, -.03 + .05 * k, .33 - .1 * k, .010)], .012)
    add(Ball((.032, .035, .895), (.012, .026, .03)), .01, True)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 2.4, 31, 3); h = ss(.42, .62, np.abs(X)) * ss(.45, .6, Y)
        ring = (np.abs(np.sin(np.hypot(np.abs(X) - .1, Y - .2) * 30 + n * 2)) ** .7 - .6) * .024 * h
        return ring + (np.abs(np.sin(Z * 26 + np.abs(X) * 12 + n * 5)) ** .7 - .6) * .006 * (1 - h) * ss(.5, .2, Y) + noise(ax, 7, 32, 2) * .004 + cracks(ax, 2.2, 33, .025) * (.35 * h + .22 * ss(.12, .25, Y))
    return mesh(a, .0125, (-.03, -.56, -.86), (1.00, 2.00, 1.02), relief, True, soft=.35)


def jaw():
    """Hinge at (0, -.12, .0). Thin, and forked at the chin."""
    a = Animal("jaw"); add = lambda s, k=.03, cut=False: a.add("b", s, k, cut=cut)
    path(add, [(.235, -.10, -.02, .055), (.230, -.24, .12, .050), (.185, -.305, .36, .045), (.115, -.315, .62, .040), (.040, -.30, .82, .034), (.045, -.335, .95, .016), (.06, -.37, 1.03, .003)], .03, 7)
    add(L([(0, -.335, .62, .09, .022, .1), (0, -.335, .35, .14, .024, .2), (0, -.30, .10, .15, .026, .14)]), .03)
    add(L([(0, -.27, .66, .035, .020, .07), (0, -.265, .42, .065, .035, .14), (0, -.26, .15, .07, .05, .14)]), .03)                     # tongue
    for k in range(9):
        t = k / 8; z = .86 - t * .68; x = np.interp(t, [0, .3, 1], [.030, .105, .205]); ln = (.13, .22, .11, .17)[k % 4] * (1 - .45 * t); path(add, [(x, -.30, z, .018), (x + .010, -.24 + ln * .4, z + .015, .012), (x - .004, -.24 + ln, z - .01, .0015)], .008, 4)
    for k in range(4): path(add, [(.21 - .02 * k, -.06, -.02 + .05 * k, .008), (.20 - .02 * k, -.17, .05 + .05 * k, .010), (.19 - .02 * k, -.28, .10 + .06 * k, .012)], .006)
    return mesh(a, .0115, (-.02, -.44, -.14), (.34, .04, 1.08), lambda ax, F: noise(ax, 9, 41, 2) * .004, True, soft=.5)


def hand():
    """Longer than the forearm. Palm toward y, fingers straight along f: the game bends them."""
    a = Animal("hand"); add = lambda s, k=.03, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    path(add, [(.02, .0, -1.22, .115), (.01, .0, -.95, .105), (0, .0, -.62, .125)], .05)
    add(Ball((0, .0, -.12), (.285, .085, .46)), .06); add(Ball((-.20, .03, -.24), (.13, .09, .24)), .05); add(Ball((0, .10, -.06), (.14, .05, .24)), .06, True)
    for x, z, ln, r in FINGERS:
        d = x * .18; p = lambda t: (x + d * t, .0, z + ln * t)
        path(add, [(x * .55, -.05, -.62, .030), (x * .80, -.075, -.15, .034), (x, -.045, z - .03, r * .95)], .020)                 # the long bones on the back of it
        for j, (t0, t1) in enumerate(((0, .42), (.42, .74), (.74, 1.0))):
            q = 1 - .13 * j; path(add, [(*p(t0), r * 1.12 * q), (*p(t0 + (t1 - t0) * .22), r * .72 * q), (*p(t0 + (t1 - t0) * .7), r * .64 * q), (*p(t1), r * .98 * q)], .016, 6); add(Ball((p(t0)[0], -.022, p(t0)[2]), (r * .95 * q, r * .95 * q, r * 1.1 * q)), .02)
        path(add, [(*p(.96), r * .62), (x + d * 1.08, -.018, z + ln * 1.10, r * .58), (x + d * 1.15, .012, z + ln * 1.24, r * .34), (x + d * 1.18, .085, z + ln * 1.36, .002)], .010, 6)      # the nail is a hook
    path(add, [(-.20, .02, -.40, .085), (-.42, .05, -.16, .078), (-.64, .09, .16, .066)], .04); path(add, [(-.64, .09, .16, .070), (-.72, .11, .38, .046), (-.74, .12, .55, .050), (-.75, .15, .70, .028), (-.74, .22, .84, .002)], .016)
    for k in range(5): path(add, [(-.10 + .05 * k, .09, -1.15, .016), (-.09 + .045 * k, .09, -.75, .020), (-.17 + .09 * k, .06, -.38, .010)], .012)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 2.5, 51, 3); return (np.abs(np.sin(Z * 30 + n * 5)) ** .7 - .6) * .0055 * ss(.25, .32, Z) * ss(1.7, 1.5, Z) + noise(ax, 8, 52, 2) * .004
    return mesh(a, .0118, (-.86, -.20, -1.36), (.42, .32, 2.34), relief, soft=.5)


def heart():
    """Two thirds of a man high, and it has already been beating for longer than there have been people."""
    a = Animal("heart"); add = lambda s, k=.05, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    add(Ball((.04, .10, 0), (.36, .46, .34)), .1); add(Ball((-.12, -.18, .03), (.28, .44, .28)), .12); add(Ball((.20, .36, -.02), (.20, .22, .2)), .08); add(Ball((-.20, .34, .04), (.18, .2, .18)), .08)
    for p in ([(.10, .42, 0, .13), (.16, .72, -.05, .12), (.05, .95, -.16, .10)], [(-.14, .42, .05, .10), (-.22, .70, .02, .09), (-.38, .90, -.08, .07)], [(.28, .30, .0, .08), (.46, .46, -.06, .07), (.60, .66, -.14, .05)]): path(add, p, .05)
    for k in range(7):
        t = k * .9; path(add, [(np.sin(t) * .18 + .03, .46, np.cos(t) * .16, .030), (np.sin(t + .5) * .40 + .02, .16, np.cos(t + .5) * .36, .032), (np.sin(t + 1.1) * .34 - .06, -.22, np.cos(t + 1.1) * .32, .022), (np.sin(t + 1.5) * .12 - .12, -.56, np.cos(t + 1.5) * .12, .008)], .020)
    return mesh(a, .014, (-.62, -.72, -.5), (.72, 1.08, .5), lambda ax, F: noise(ax, 7, 61, 2) * .008, soft=.5)


ALL = {"trunk": (trunk, 90000, 0), "skull": (skull, 52000, 0), "jaw": (jaw, 16000, 0), "hand": (hand, 34000, 0), "heart": (heart, 12000, 0)}

if __name__ == "__main__":
    want = sys.argv[2:] or list(ALL)
    monuments.write(sys.argv[1], {n: ALL[n] for n in want})
