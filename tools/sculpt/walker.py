"""The Long Walker of Frostpeak: an elk as tall as a mountain's shoulder, frozen in mid stride (gate_sights.gd OWN).
Its legs are towers, the road runs beneath its belly, its antlers carry ice. x right, y up, f forward; the withers at 1.6.
"""
from weeper import *


def long_walker(h=.0095):
    a = Animal("walker"); add = lambda s, k=.03, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    # Trunk: a deep keeled chest, tucked loin, high withers.
    add(Loft([(0, 1.50, .50, .085, .13, .10), (0, 1.46, .36, .135, .21, .12), (0, 1.47, .16, .150, .21, .13), (0, 1.50, -.06, .130, .165, .13), (0, 1.52, -.28, .125, .145, .12), (0, 1.50, -.46, .105, .13, .10), (0, 1.47, -.57, .055, .07, .06)]), .05)
    add(Ball((0, 1.63, .24), (.075, .10, .17)), .07)                                                    # withers
    add(Loft([(0, 1.52, -.58, .022, .03, .03), (0, 1.44, -.66, .020, .04, .025), (0, 1.33, -.68, .008, .02, .015)]), .02)      # tail
    # Neck, stretched low and forward, and the long head hanging from it.
    add(Loft([(0, 1.56, .40, .095, .15, .11), (0, 1.64, .58, .072, .115, .09), (0, 1.70, .76, .058, .09, .08), (0, 1.72, .90, .052, .075, .07)]), .05)
    add(Loft([(0, 1.735, .90, .058, .070, .07), (0, 1.700, 1.02, .052, .060, .06), (0, 1.625, 1.14, .036, .044, .05), (0, 1.560, 1.23, .031, .036, .04), (0, 1.525, 1.275, .027, .030, .025)]), .025)
    for s in (-1, 1):
        add(Ball((s * .047, 1.705, 1.015), (.020, .016, .026)), .006, True); add(Ball((s * .040, 1.708, 1.012), (.013, .011, .015)), .003)      # eyes, deep under the brow
        add(Rod((s * .030, 1.742, .995), (s * .056, 1.722, 1.030), .012, .009), .010)
        add(Ball((s * .017, 1.532, 1.285), (.008, .010, .010)), .004, True)                              # nostrils
        add(Loft([(s * .055, 1.755, .89, .016, .022, .016), (s * .120, 1.775, .855, .014, .030, .014), (s * .185, 1.760, .830, .004, .010, .006)]), .012)      # ears
    # Legs: longer than any elk's, every one at another moment of the stride. (hip, knee, hock, hoof)
    L = [((.105, 1.42, .34), (.120, .98, .52), (.120, .50, .56), (.125, .03, .72)), ((-.105, 1.42, .34), (-.118, .96, .30), (-.120, .48, .20), (-.122, .03, .12)),
         ((.100, 1.44, -.42), (.125, 1.02, -.34), (.120, .56, -.60), (.122, .03, -.56)), ((-.100, 1.44, -.42), (-.125, 1.02, -.50), (-.120, .60, -.84), (-.122, .03, -.98))]
    for n, leg in enumerate(L):
        H_, K, C, F_ = map(A, leg); m = (H_ + K) / 2; hind = n > 1
        add(Loft([(*H_, .070, .11, .11 if hind else .085), (*m, .056, .08, .085 if hind else .06), (*K, .040, .05, .045)]), .045)
        add(Ball(K, (.044, .050, .046)), .02); add(Rod(K, C, .033, .024), .018); add(Ball(C, (.033, .044, .038)), .015); add(Rod(C, F_ + A((0, .05, 0)), .025, .024), .012)
        add(Ball(F_ + A((0, .078, 0)), (.030, .026, .032)), .012)
        for s in (-1, 1): add(Loft([(F_[0] + s * .013, .070, F_[2] + .004, .020, .02, .028), (F_[0] + s * .017, .0, F_[2] + .022, .027, .02, .044)]), .005)      # cloven
    # The beard and the skirts of its coat, long sheets of it, stiff with ice.
    g = np.random.default_rng(5)
    for k in range(40):
        t = k / 39.; z = .92 - 1.30 * t; top = np.interp(z, [-.40, -.06, .16, .36, .58, .76, .92], [1.40, 1.36, 1.29, 1.28, 1.53, 1.61, 1.65]); ln = (.10 + .16 * g.random()) * (1.25 if z > .3 else .75); x = (g.random() - .5) * (.09 if z > .4 else .17)
        add(Loft([(x, top + .05, z, .026, .03, .030), (x * 1.1, top - ln * .5, z - .012, .016, .02, .022), (x * 1.1, top - ln, z - .030, .003, .01, .004)]), .022)
    # Antlers: beams with many tines, wider than the beast is long.
    for s in (-1, 1):
        q = lambda x, y, f: A((s * x, y, f))
        beam = [q(.030, 1.775, .915), q(.120, 1.900, .850), q(.260, 2.000, .770), q(.400, 2.100, .720), q(.520, 2.240, .700), q(.590, 2.420, .720)]
        for i in range(5): add(Rod(beam[i], beam[i + 1], (.026, .024, .022, .020, .016)[i], (.024, .022, .020, .016, .006)[i]), .012)
        for b, t, r in ((0, (.090, 1.860, 1.120), .015), (1, (.130, 2.090, 1.000), .014), (2, (.250, 2.230, .800), .014), (2, (.360, 2.020, .930), .012), (3, (.400, 2.370, .700), .014), (3, (.560, 2.110, .860), .011), (4, (.480, 2.470, .640), .012), (4, (.690, 2.300, .780), .011)):
            e = q(*t); m = (beam[b] + e) / 2 + A((0, -.018, .010)); add(Rod(beam[b], m, r, r * .8), .012); add(Rod(m, e, r * .8, r * .25), .006)
    # What the cold has hung on it: icicles under antlers, jaw and belly.
    g = np.random.default_rng(8)
    for k in range(46):
        s = 1 if k % 2 else -1; t = g.random(); ln = .05 + .17 * g.random() ** 2
        if k < 24: o = A((s * (.12 + .40 * t), 1.895 + .24 * t ** 1.3, .850 - .15 * t))
        elif k < 34: o = A((s * .02 * t, 1.65 - .11 * t, 1.02 + .20 * t))
        else: o = A((s * .05 * g.random(), 1.27 + .06 * abs(t - .3), .42 - .75 * t)); ln *= 1.3
        add(Rod(o, o - A((0, ln, 0)), .0100, .0020), .006)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 2.4, 41, 3); body = ss(1.02, 1.30, Y) * ss(1.86, 1.78, Y) * ss(.98, .86, Z)
        # A long coat, hanging in frozen locks from spine, neck and thigh: tangled, longest under throat and belly.
        n2 = noise(ax, 6.5, 43, 2); m2 = noise(ax, 1.3, 47, 2)
        lock = np.abs(np.sin(Z * 21 + n * 9.0 + n2 * 1.6 + Y * 5.0 + X * 7)) ** .7 - .60; tuft = np.abs(np.sin(Z * 57 + X * 23 + n * 12 + n2 * 3)) ** .8 - .55
        low = ss(1.52, 1.30, Y); mane = ss(.28, .55, Z) * ss(1.02, .88, Z)
        G = F - (lock * (.010 + .020 * mane + .016 * low) * ss(-.7, .5, m2) + tuft * (.007 + .007 * mane)) * body
        rib = np.abs(np.sin(Z * 33 + Y * 4)) * ss(.24, .10, Z) * ss(-.34, -.22, Z) * ss(1.34, 1.42, Y) * ss(1.60, 1.52, Y)      # starved: ribs show behind the shoulder
        G = G - (rib - .5) * .011
        crack = np.clip(.040 - np.abs(noise(ax, 2.1, 71, 3)), 0, .04) * .30; chip = np.clip(noise(ax, 5., 77, 2) - .5, 0, .25) * .05
        rime = noise(ax, 14, 83, 2) * .0030 * ss(.2, .9, noise(ax, 1.6, 85, 2) + .5)
        return G + (crack + chip) * ss(1.88, 1.80, Y) - rime - F
    return mesh(a, h, (-.76, -.03, -1.10), (.76, 2.54, 1.36), relief, soft=.45)


ALL.update({"long_walker": (long_walker, 110000, 2400)})
