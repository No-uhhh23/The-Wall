"""Small things for the quiet stretches of trail (scripts/wonders/small/): a scarecrow, crows,
a grave with a spade in it, a music box, a trunk with something in it, a dry well's rim, a
traveller who sat down, a kettle, a wicker cage and what is in it. Used by wonders.py.
One unit = one metre; drawn facing -Z, as the game has it."""
from monuments import *
from feast import Rod, Turned, Slab, bent, maker, cracks2, grid
from wayside import Raw, about, ss


def scarecrow():
    """A coat on crossed poles, a sack for a head, straw where hands should be. 2.1 m; head and hat are a piece of their own."""
    a, add = maker("scarecrow"); rng = np.random.default_rng(12)
    add(Rod((0, -.35, .02), (.02, 1.72, .02), .042, .036), .01); add(Rod((-.86, 1.33, .03), (.86, 1.41, .03), .030, .026), .01)
    add(L([(0, .60, 0, .25, .17, .17), (.01, .85, 0, .215, .15, .15), (0, 1.08, 0, .195, .135, .14), (0, 1.30, 0, .215, .125, .13), (0, 1.43, .01, .13, .085, .09)]), .06)
    for s in (-1, 1):
        dy = .04 * s; bent(add, [(s * .16, 1.36 + dy * .2, .02), (s * .42, 1.36 + dy * .5, .03), (s * .70, 1.33 + dy, .03)], [.095, .082, .098], .05)
        add(L([(s * .40, 1.30 + dy * .5, .03, .07, .06, .05), (s * .50, 1.16 + dy * .6, .03, .085, .05, .04), (s * .60, 1.05 + dy, .03, .045, .03, .02)]), .06)              # the sleeve sags off the pole
        for k in range(15): t = rng.uniform(-.55, .55); u = rng.uniform(-.55, .55); add(Rod((s * .70, 1.34 + dy, .03), (s * (.70 + rng.uniform(.13, .24)), 1.34 + dy + t * .2, .03 + u * .2), .0085, .004), .004)
    for k in range(13):                                                                     # the hem in rags
        t = k / 13 * 6.283; x, z = np.cos(t) * .235, np.sin(t) * .16; l = rng.uniform(.08, .30); add(L([(x, .64, z, .055, .05, .03), (x * 1.05, .64 - l * .6, z * 1.06, .040, .05, .022), (x * 1.04, .62 - l, z * 1.02, .012, .02, .010)]), .025)
    for k in range(18): t = rng.uniform(0, 6.28); add(Rod((np.cos(t) * .10, .66, np.sin(t) * .07), (np.cos(t) * .17, rng.uniform(.34, .50), np.sin(t) * .12), .008, .004), .005)      # straw out of the bottom
    add(Slab((0, .98, -.150), (.012, .34, .010), .008), .006); [add(Ball((.035, .80 + .13 * k, -.158), (.013, .013, .008)), .003) for k in range(4)]
    def relief(ax, F):
        X, Y, Z = grid(ax); return np.sin((Y * .8 + np.abs(X) * .9) * 46 + noise(ax, 4, 3, 2) * 6) * .0055 * (Y > .5) + noise(ax, 9, 5, 3) * .010 + noise(ax, 60, 6, 2) * .0012
    return about(mesh(a, .0115, (-1.02, -.36, -.30), (1.02, 1.78, .30), relief, soft=.5))


def scare_head():
    """Its head: a flour sack tied at the neck, eyes burnt in, a stitched mouth, a hat that has seen weather. Neck at 0."""
    a, add = maker("scare_head"); add(L([(0, -.09, .01, .10, .09, .09), (0, -.02, .01, .060, .055, .055), (0, .06, 0, .125, .115, .115), (0, .17, -.005, .148, .135, .14), (0, .28, 0, .125, .12, .125), (0, .34, .01, .07, .07, .07)]), .03)
    for s, r in ((-1, .030), (1, .024)): add(Ball((s * .060, .195, -.146), (r, r * 1.1, .026)), .012, True); [add(Rod((s * .060 - .030, .195 - q * .030, -.135), (s * .060 + .030, .195 + q * .030, -.138), .0062), .002) for q in (-1, 1)]
    add(Rod((-.075, .085, -.135), (.0, .070, -.150), .010), .006, True); add(Rod((.0, .070, -.150), (.080, .100, -.130), .010), .006, True)
    for x in (-.055, -.025, .005, .035, .062): add(Rod((x, .062 + abs(x) * .25, -.146 + abs(x) * .16), (x + .006, .108 + abs(x) * .2, -.144 + abs(x) * .16), .0042), .003)                  # the stitches
    bent(add, [(.062 * np.cos(t), -.02, .01 + .058 * np.sin(t)) for t in np.linspace(0, 6.283, 13)], [.011] * 13, .004)
    add(Turned((0, 0, 0), [(.268, .285), (.276, .292), (.286, .20), (.296, .135), (.36, .118), (.42, .100), (.445, .060), (.455, .01)]), .02)
    def relief(ax, F):
        X, Y, Z = grid(ax); hat = Y > .262; return noise(ax, 7, 8, 3) * .012 + np.sin(np.arctan2(Z, X) * 13 + Y * 9) * .005 * (Y < .03) + hat * (.055 * np.sin(X * 7 + 1) * np.clip(np.hypot(X, Z) - .13, 0, .2) * 1.6) + noise(ax, 55, 4, 2) * .0014
    return about(mesh(a, .0085, (-.33, -.13, -.33), (.33, .49, .33), relief, soft=.5))


def crow_sit():
    """A crow on its feet, looking at you sideways. Stands on 0, beak to -f; .36 m long."""
    a, add = maker("crow"); add(L([(0, .112, .19, .020, .014, .014), (0, .134, .10, .046, .038, .038), (0, .156, .01, .056, .053, .053), (0, .182, -.07, .045, .049, .049), (0, .224, -.108, .030, .032, .032)]), .02)
    add(Ball((0, .243, -.118), (.033, .032, .039)), .016); add(L([(0, .240, -.150, .014, .013, .013), (0, .234, -.192, .0105, .011, .011), (0, .218, -.232, .003, .005, .003)]), .008); add(L([(0, .11, .15, .034, .010, .010), (0, .078, .28, .042, .007, .007), (0, .062, .345, .036, .004, .004)]), .012)
    for s in (-1, 1):
        add(L([(s * .055, .175, -.055, .014, .045, .035), (s * .062, .150, .03, .014, .046, .040), (s * .046, .118, .13, .010, .026, .022), (s * .020, .098, .205, .006, .010, .010)]), .008)
        bent(add, [(s * .026, .11, -.005), (s * .028, .045, .010), (s * .030, .006, -.004)], [.014, .0062, .0056], .006)
        for t in (-.5, 0, .5): add(Rod((s * .030, .006, -.004), (s * .030 + np.sin(t) * .035, .004, -.004 - np.cos(t) * .042), .0050, .0032), .002)
        add(Rod((s * .030, .006, -.004), (s * .030, .004, .028), .0046, .003), .002); add(Ball((s * .031, .250, -.128), (.006, .0065, .0065)), .003)
    def relief(ax, F): X, Y, Z = grid(ax); return np.abs(np.sin((Z * 1.0 + Y * .5) * 120 + np.abs(X) * 60)) * .0020 * (Z > -.08) + noise(ax, 30, 4, 2) * .0016
    return about(mesh(a, .0055, (-.095, -.006, -.255), (.095, .295, .37), relief, soft=.45))


def crow_fly():
    """The same crow with its wings out flat; the game beats them. Wingspan .9 m, middle at 0."""
    a, add = maker("crowf"); add(L([(0, 0, .15, .022, .016, .016), (0, 0, .06, .050, .040, .040), (0, 0, -.02, .056, .048, .048), (0, .008, -.11, .038, .036, .036)]), .02); add(Ball((0, .014, -.150), (.031, .030, .038)), .014)
    add(L([(0, .012, -.180, .012, .012, .012), (0, .006, -.232, .003, .004, .003)]), .008); add(L([(0, 0, .13, .030, .010, .010), (0, 0, .235, .062, .006, .006), (0, 0, .265, .055, .004, .004)]), .012)
    for s in (-1, 1):
        add(L([(s * .03, .012, -.03, .03, .013, .060), (s * .13, .014, -.045, .03, .011, .075), (s * .24, .012, -.030, .03, .009, .070), (s * .33, .010, .0, .02, .006, .050)]), .012)
        for k in range(6): t = k / 5; add(L([(s * (.20 + .11 * t), .010, .0 - .02 * t, .013, .006, .02), (s * (.24 + .20 * t), .008, .115 - .105 * t, .015, .0055, .02), (s * (.245 + .215 * t), .008, .135 - .115 * t, .006, .004, .006)]), .004)        # fingers of the wing
    def relief(ax, F): X, Y, Z = grid(ax); return np.abs(np.sin(np.abs(X) * 95 + Z * 40)) * .0014 + noise(ax, 30, 5, 2) * .0012
    return about(mesh(a, .0062, (-.50, -.06, -.245), (.50, .06, .28), relief, soft=.4))


def grave():
    """A fresh grave: heaped earth and clods, a board at its head with a hood of two planks. Head at +f (away)."""
    a, add = maker("grave"); rng = np.random.default_rng(8)
    add(L([(0, -.07, -1.28, .25, .09, .14), (0, -.01, -1.02, .37, .13, .2), (0, .02, -.3, .41, .165, .3), (.01, .01, .45, .39, .15, .2), (0, -.05, .84, .27, .10, .14)]), .08)
    for _ in range(150): t, r = rng.uniform(0, 6.28), rng.uniform(.4, 1.75) ** .65; s = rng.uniform(.018, .060) * (1 if r < 1.05 else .75); add(Ball((np.cos(t) * .50 * r, max(.14 * (1 - r ** 2), 0) + s * .3, np.sin(t) * 1.12 * r - .22), (s, s * .75, s)), .015)
    x = .62
    for y in range(3): add(Slab((.0 + .008 * y, .20 + .205 * y, 1.07 + .004 * y), (.305 - .012 * (y == 0), .099, .019), .010), .003)
    for s in (-1, 1): add(Slab((s * .215, .36, 1.095), (.028, .52, .018), .010), .003); add(Rod((s * .375, .70, 1.05), (0, .90, 1.05), .024), .008); add(Rod((s * .375, .70, 1.10), (0, .90, 1.10), .024), .008)
    def relief(ax, F):
        X, Y, Z = grid(ax); wood = Z > .98; mark = np.minimum(np.abs(np.hypot(X, Y - .47) - .070), np.maximum(np.abs(X) - .006, np.abs(Y - .36) - .14)); mark = np.minimum(mark, np.maximum(np.abs(Y - .33) - .006, np.abs(X) - .07))
        return np.where(wood, noise(ax, 26, 3, 3, (.16, 1.4, 1)) * .0045 + np.clip(.012 - mark, 0, .012) * .55 * (Z < 1.062), noise(ax, 9, 4, 3) * .022 + noise(ax, 26, 5, 2) * .007)
    return about(mesh(a, .0135, (-.74, -.16, -1.68), (.74, .98, 1.18), relief, soft=.5))


def spade():
    """A spade standing in the earth, its handle polished by hands. Blade bottom at 0."""
    a, add = maker("spade"); add(Rod((0, .24, 0), (.015, 1.02, .012), .0165, .0155), .006); add(Rod((-.062, 1.045, .012), (.092, 1.045, .012), .0165), .006); add(Rod((0, .20, 0), (0, .36, .002), .023, .019), .01)
    add(Slab((0, .125, 0), (.092, .135, .0085), .007), .006); [add(Slab((s * .058, .262, 0), (.034, .007, .015), .006), .004) for s in (-1, 1)]
    def relief(ax, F): X, Y, Z = grid(ax); return noise(ax, 24, 3, 3, (1, .2, 1)) * .0022 * (Y > .37) + noise(ax, 12, 5, 3) * .0030 * (Y < .3) + np.maximum(0, np.abs(X) * .5 + .02 - Y) * .4
    return about(mesh(a, .0062, (-.115, -.02, -.045), (.115, 1.08, .05), relief, soft=.45))


def music_box():
    """A little walnut box, lid thrown back, brass comb and drum inside, a key in its side. .24 m wide, stands on 0."""
    a, add = maker("mbox"); add(Slab((0, .062, 0), (.120, .056, .082), .012), .004); add(Slab((0, .095, 0), (.106, .045, .068), .004), .002, True)
    add(Slab((0, .175, .098), (.120, .078, .011), .010), .004); add(Slab((0, .175, .088), (.098, .058, .006), .004), .002, True)
    for s in (-1, 1): add(Ball((s * .098, .010, -.062), (.017, .014, .027)), .004); add(Ball((s * .098, .010, .062), (.017, .014, .027)), .004); add(Rod((s * .072, .112, .086), (s * .050, .112, .086), .0065), .002)
    add(Rod((-.075, .078, .012), (.075, .078, .012), .024), .002); add(Slab((0, .083, -.035), (.078, .0032, .021), .002), .001); [add(Slab((x, .086, -.015), (.0024, .0028, .016), .001), .0005) for x in np.linspace(-.072, .072, 15)]
    add(Rod((.118, .060, 0), (.158, .060, 0), .0055), .002); add(Ball((.170, .072, 0), (.0065, .017, .013)), .004); add(Ball((.170, .048, 0), (.0065, .017, .013)), .004)
    rng = np.random.default_rng(3); [add(Ball((rng.uniform(-.07, .07), .078 + .025 * np.cos(t), .012 + .025 * np.sin(t)), (.0026,) * 3), .001) for t in rng.uniform(0, 6.28, 70)]
    def relief(ax, F):
        X, Y, Z = grid(ax); inlay = np.abs(np.hypot(X * .8, (Y - .062) * 1.5) - .045); return noise(ax, 30, 3, 3, (.2, 1, 1)) * .0014 + np.clip(.003 - inlay, 0, .003) * .8 * (Z < -.076)
    return about(mesh(a, .0036, (-.135, -.006, -.095), (.185, .262, .118), relief, soft=.45))


def _bands(add, y0, y1, x, z): [add(Slab((s * .30, (y0 + y1) / 2, 0), (.030, (y1 - y0) / 2 + .008, z + .009), .008), .003) for s in (-1, 1)]
def trunk():
    """A travelling trunk without its lid: planks, iron straps, rope round it. 1 m wide, hollow. Stands on 0."""
    a, add = maker("trunk"); add(Slab((0, .245, 0), (.50, .235, .30), .022), .005); _bands(add, .02, .47, .5, .30); add(Slab((0, .33, 0), (.462, .24, .262), .01), .004, True)
    for s in (-1, 1): add(Slab((s * .488, .25, -.288), (.028, .235, .028), .008), .003); add(Slab((s * .488, .25, .288), (.028, .235, .028), .008), .003); bent(add, [(s * .512, .30, -.10), (s * .555, .27, -.06), (s * .555, .27, .06), (s * .512, .30, .10)], [.014, .017, .017, .014], .006)
    add(Slab((0, .40, -.312), (.052, .062, .014), .008), .003); add(Ball((0, .392, -.330), (.011, .018, .012)), .003, True)
    def relief(ax, F): X, Y, Z = grid(ax); return noise(ax, 14, 3, 3, (.15, 1.3, 1.3)) * .006 + np.clip(.010 - np.abs((Y * 6.4) % 1 - .5) / 6.4, 0, .010) * .9 + noise(ax, 6, 5, 2) * .004
    return about(mesh(a, .0105, (-.59, -.02, -.36), (.59, .52, .35), relief, soft=.45))
def trunk_lid():
    """Its lid, domed. The hinge is at 0; it reaches to -f."""
    a, add = maker("trunkl"); add(L([(-.50, .0, -.30, .012, .15, .30), (-.488, .0, -.30, .012, .165, .31), (.488, .0, -.30, .012, .165, .31), (.50, .0, -.30, .012, .15, .30)]), .004)
    for s in (-1, 1): add(L([(s * .30 - .030, 0, -.30, .01, .176, .322), (s * .30 + .030, 0, -.30, .01, .176, .322)]), .003)
    add(Ball((0, -.0, -.30), (.468, .135, .272)), .004, True); add(Slab((0, -.30, -.30), (.7, .30, .5), .001), .001, True); add(Slab((0, .012, -.612), (.040, .040, .010), .006), .003)
    def relief(ax, F): X, Y, Z = grid(ax); return noise(ax, 14, 7, 3, (.15, 1.3, 1.3)) * .006 + np.clip(.010 - np.abs((np.arctan2(Y, Z + .3) * 3.2) % 1 - .5) / 14, 0, .010) * .9
    return about(mesh(a, .0105, (-.60, -.10, -.76), (.60, .70, .16), relief, soft=.45))


def curb():
    """The rim of a dry well: three rounds of mossy field stones, one side fallen in. 2 m across, up to .75 m."""
    h = .024; lo, hi = (-1.75, -.25, -1.55), (1.55, .95, 1.55); ax = [np.arange(lo[i], hi[i] + h, h, dtype=np.float32) for i in range(3)]; X, Y, Z = [g.astype(np.float32) for g in grid(ax)]
    r = np.hypot(X, Z); t = np.arctan2(Z, X); wob = noise(ax, 1.6, 4, 2); ri = np.floor(np.clip((Y + .20) / .225, 0, 4)); n = 13 + (ri % 2); u = (t / 6.2832 * n + ri * .43 + .10 * np.sin(ri * 7 + t * 2)) % 1; k = np.floor(t / 6.2832 * n + ri * .43 + .10 * np.sin(ri * 7 + t * 2))
    top = .70 - .55 * np.exp(-((np.abs(np.arctan2(np.sin(t - 2.7), np.cos(t - 2.7)))) / .55) ** 2) + .10 * np.sin(k * 5.3 + ri)
    vy = ((Y + .20) / .225) % 1; cell = np.maximum(np.abs(u - .5) * 2, np.abs(vy - .5) * 2)
    F = np.maximum(np.abs(r - .96 - .05 * np.sin(k * 3.7 + ri * 2)) - .185, Y - top); F = F + .075 * np.clip((cell - .66) / .34, 0, 1) ** 2.2 + wob * .02
    rng = np.random.default_rng(5)
    for _ in range(9): a = 2.7 + rng.normal() * .35; d = rng.uniform(1.25, 1.62); s = rng.uniform(.08, .17); F = np.minimum(F, (np.sqrt(((X - np.cos(a) * d) / 1.2) ** 2 + ((Y - s * .35) / .8) ** 2 + (Z - np.sin(a) * d) ** 2) - s) * .8 + wob * .03)
    return about(mesh(Raw(ax, (F + noise(ax, 6, 9, 3) * .014).astype(np.float32)), h, lo, hi, None, soft=.5))


def sitter():
    """A traveller who sat down to rest a long while ago: hood, cloak and bones, knees up, back to +f. Sits on 0."""
    a, add = maker("sitter")
    add(L([(0, .02, .02, .23, .16, .20), (0, .20, .05, .205, .16, .15), (0, .42, .10, .195, .15, .125), (0, .60, .125, .215, .12, .11), (0, .70, .12, .13, .09, .09)]), .06)                                  # the cloak on what is left of a back
    for s, ky, kf in ((-1, .43, -.36), (1, .30, -.46)):
        bent(add, [(s * .10, .12, -.02), (s * .125, ky, kf)], [.090, .062], .05); bent(add, [(s * .125, ky, kf), (s * .12, .07, kf - .22 if s < 0 else kf - .36)], [.058, .040], .03)                          # the knees, still in wool
        add(L([(s * .12, .05, (kf - .19 if s < 0 else kf - .34), .042, .05, .045), (s * .125, .05, (kf - .29 if s < 0 else kf - .44), .044, .04, .04), (s * .13, .035, (kf - .37 if s < 0 else kf - .52), .030, .03, .025)]), .025)
        add(L([(s * .20, .60, .10, .075, .07, .07), (s * .255, .42, .02, .062, .06, .06), (s * .225, .30, -.12, .052, .05, .05)]), .05)
        bent(add, [(s * .225, .30, -.12), (s * .165, .30, -.25), (s * .09, .285 if s < 0 else .20, -.30)], [.021, .013, .015], .008); [add(Rod((s * .09, .285 if s < 0 else .20, -.30), (s * (.045 + .016 * k), .262 if s < 0 else .165, -.33 - .012 * k), .0070, .0048), .003) for k in range(4)]
    add(Ball((0, .795, .055), (.128, .155, .150), -.2), .05); add(Ball((0, .78, -.075), (.092, .122, .10), -.2), .015, True)                                                                                        # the hood
    add(Ball((.0, .800, -.022), (.066, .078, .078), -.2), .006); add(Ball((0, .735, -.055), (.043, .036, .048), -.2), .012)                                                                                           # and who is in it
    for s in (-1, 1): add(Ball((s * .026, .792, -.096), (.0185, .020, .026)), .005, True)
    add(Ball((0, .762, -.102), (.009, .014, .016)), .003, True); [add(Rod((x, .728, -.100), (x, .712, -.098), .0048), .002) for x in np.linspace(-.024, .024, 5)]
    def relief(ax, F):
        X, Y, Z = grid(ax); bone = np.sqrt(X ** 2 + (Y - .78) ** 2 + (Z + .04) ** 2) < .098; hand = (np.abs(X) < .23) & (Y < .33) & (Y > .15) & (Z < -.13) & (Z > -.42) & (np.abs(X) < .115)
        return np.where(bone | hand, noise(ax, 28, 5, 2) * .0014, np.sin((X * 1.1 + Y * .55 + np.abs(Z) * .3) * 58 + noise(ax, 4, 3, 2) * 7) * .0060 + noise(ax, 10, 6, 3) * .010)
    return about(mesh(a, .0085, (-.36, -.03, -1.03), (.36, .99, .34), relief, soft=.45))


def kettle():
    """An iron kettle, sooty, round as an apple. Hangs from its bail; the bottom is at 0."""
    a, add = maker("kettle"); add(Turned((0, 0, 0), [(0, .075), (.012, .098), (.05, .122), (.095, .118), (.13, .090), (.145, .066), (.152, .072), (.160, .064), (.172, .030), (.178, .012), (.190, .016), (.200, .006)]), .008)
    bent(add, [(0, .070, -.105), (0, .095, -.160), (0, .150, -.190), (0, .165, -.215)], [.024, .017, .013, .013], .010); bent(add, [(np.cos(t) * .098, .130 + np.sin(t) * .165, 0) for t in np.linspace(0, np.pi, 13)], [.0070] * 13, .004)
    def relief(ax, F): return noise(ax, 14, 3, 3) * .0026 + noise(ax, 45, 4, 2) * .0009
    return about(mesh(a, .0056, (-.14, -.01, -.24), (.14, .315, .14), relief, soft=.45))


def cage():
    """A wicker cage with a domed top and an open door-hole at -f. .56 m high, ring on top."""
    a, add = maker("cage"); n = 15; R = lambda y: .155 * np.sqrt(np.clip(1 - np.clip((y - .30) / .19, 0, 1) ** 2, 0, 1))
    add(Turned((0, 0, 0), [(0, .160), (.012, .168), (.024, .160), (.030, .150)]), .006)
    for k in range(n):
        t = 6.2832 * (k + .5) / n - np.pi / 2; w = .007 * np.sin(k * 5)
        ys = [.02, .12, .22, .30, .36, .41, .45, .475, .488]
        if min(abs(t + np.pi / 2), abs(t + np.pi / 2 - 6.2832)) < .32: ys = [y for y in ys if y >= .22]
        bent(add, [((R(y) + w) * np.cos(t), y, (R(y) + w) * np.sin(t)) for y in ys], [.0052] * len(ys), .003)
    for j, y in enumerate((.075, .15, .225, .30, .385)):
        for d in (-.006, .006):
            pts = [((R(y) + .006 * np.sin(t * n / 2 + (d > 0) * np.pi)) * np.cos(t), y + d, (R(y) + .006 * np.sin(t * n / 2 + (d > 0) * np.pi)) * np.sin(t)) for t in np.linspace(-np.pi / 2 + (.42 if y < .2 else 0), 1.5 * np.pi - (.42 if y < .2 else 0), 46)]; bent(add, pts, [.0055] * 46, .002)
    bent(add, [(np.cos(t) * .026, .512 + np.sin(t) * .026, 0) for t in np.linspace(-np.pi / 2, 1.5 * np.pi, 13)], [.0055] * 13, .003); add(Rod((-.15, .15, .02), (.15, .15, .02), .0065), .003)
    return about(mesh(a, .0052, (-.185, -.006, -.185), (.185, .55, .185), None, soft=.4))


def _way(pts, n=22):
    """A bough through these points (x, y, z, radius), smoothly."""
    from scipy.interpolate import CubicSpline
    p = np.array(pts, float); t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p[:, :3], axis=0), axis=1) ** .5)]; q = CubicSpline(t, p)(np.linspace(0, t[-1], n)); return [tuple(v[:3]) for v in q], [max(v, .004) for v in q[:, 3]]
def _bough(add, pts, n=22, k=.02, least=.004): a, r = _way(pts, n); r = [max(v, least) for v in r]; bent(add, a, r, k)
def stump():
    """A sawn stump, bark on, a splinter where it tore, roots into the ground. Top at .53."""
    a, add = maker("stump"); rng = np.random.default_rng(9); add(L([(0, -.12, 0, .36, .1, .36), (0, .12, 0, .31, .2, .31), (.01, .36, .01, .285, .2, .285), (0, .50, 0, .285, .1, .285)]), .06); add(Slab((0, .80, 0), (.5, .272, .5), .004), .012, True)
    for k in range(7): t = k * .898 + rng.uniform(-.2, .2); r = rng.uniform(.55, .85); c, z = np.cos(t), np.sin(t); w = rng.uniform(-.25, .25); _bough(add, [(c * .16, .22, z * .16, .115), (c * .34, .06, z * .34, .085), (c * r * .8 - z * w * .3, -.02, z * r * .8 + c * w * .3, .055), (c * r - z * w, -.13, z * r + c * w, .02)], 9, .06)
    add(Slab((.16, .54, .19), (.075, .055, .022), .008), .02)
    def relief(ax, F):
        X, Y, Z = grid(ax); r = np.hypot(X, Z); t = np.arctan2(Z, X); top = (Y > .505) & (r < .26); bark = np.abs(np.sin(t * 15 + noise(ax, 5, 3, 3, (1, .35, 1)) * 5)) ** .6 * .024 - noise(ax, 13, 8, 3, (1, .3, 1)) * .012
        crack = np.minimum(np.abs(np.sin(t - .7)) * r, np.abs(np.sin(t * .5 + .4)) * r) ; return np.where(top, np.sin(r * 230 + noise(ax, 5, 4, 2) * 5) * .0016 + np.clip(.008 - crack, 0, .008) * 1.4, bark * (Y < .52))
    return about(mesh(a, .0115, (-.92, -.18, -.92), (.92, .72, .92), relief, soft=.5))
def _whole(rel, soft=.5):
    """The same relief, minus whatever it breaks loose: thin tips leave no chips in the air."""
    def f(ax, F):
        d = rel(ax, F); lab, n = nd.label(nd.gaussian_filter(F + d, soft) < .002); size = np.bincount(lab.ravel()); size[0] = 0; keep = nd.binary_dilation(lab == size.argmax(), iterations=2); return np.where(keep, d, np.maximum(d, .03 - F))
    return f
def chime_tree():
    """A dead thorn with one long bough held out over the road side. The bough runs along +X at about 2.4 m."""
    a, add = maker("chimetree"); rng = np.random.default_rng(21)
    _bough(add, [(.10, -.30, .08, .24), (-.03, .5, .04, .165), (.02, 1.3, -.02, .135), (.03, 1.95, .0, .12), (.35, 2.42, .05, .092), (1.0, 2.70, .12, .070), (1.75, 2.72, .05, .048), (2.35, 2.52, .10, .026), (2.72, 2.30, .02, .008)], 34, .03, .027)
    _bough(add, [(.02, 1.75, 0, .10), (-.22, 2.35, -.12, .075), (-.42, 2.95, -.10, .052), (-.62, 3.45, -.32, .030), (-.98, 3.86, -.36, .007)], 18, .03, .027); _bough(add, [(-.38, 2.75, -.11, .045), (-.72, 2.98, .10, .030), (-.93, 3.36, .30, .016), (-1.28, 3.55, .34, .006)], 13, .02, .027)
    _bough(add, [(.85, 2.67, .11, .045), (1.12, 3.02, -.06, .028), (1.45, 3.22, -.12, .016), (1.62, 3.55, -.30, .006)], 13, .02, .027); _bough(add, [(1.6, 2.72, .06, .034), (1.85, 2.94, .22, .018), (2.2, 3.02, .30, .006)], 9, .02, .027); _bough(add, [(-.60, 3.42, -.30, .026), (-.50, 3.75, -.48, .014), (-.62, 4.0, -.62, .005)], 8, .02, .027)
    for q in ((-.10, 1.15, .02, -.30, 1.32, .10), (.05, 1.62, -.05, .20, 1.70, -.22)): add(Rod(q[:3], q[3:], .045, .030), .03)                 # stubs
    for k in range(6): t = k * 1.047 + rng.uniform(-.2, .2); c, z = np.cos(t), np.sin(t); r = rng.uniform(.5, .8); _bough(add, [(c * .06, .25, z * .06, .11), (c * .28, .05, z * .28, .07), (c * r, -.14, z * r, .025)], 8, .06, .027)
    def relief(ax, F): X, Y, Z = grid(ax); t = np.arctan2(Z, X); return noise(ax, 13, 8, 3, (1, .28, 1)) * .020 + np.abs(np.sin(t * 5 + Y * 3.1 + noise(ax, 3, 3, 2) * 3)) * .014 * (Y < 1.9) + noise(ax, 40, 5, 2, (1, .3, 1)) * .003
    return about(mesh(a, .0165, (-1.40, -.36, -.90), (2.85, 4.10, .90), _whole(relief), soft=.5))
def crook():
    """A crooked pole with a hook of its own growing, for hanging things on. The hook ends at (.70, 2.27, 0)."""
    a, add = maker("crook"); _bough(add, [(0, -.35, 0, .060), (.05, .45, .02, .054), (-.03, 1.1, -.01, .049), (.0, 1.7, .01, .045), (.10, 2.14, .02, .041), (.36, 2.40, .01, .033), (.62, 2.36, 0, .023), (.705, 2.25, 0, .013)], 34, .015)
    add(Rod((-.03, 1.05, 0), (-.13, 1.14, .03), .026, .018), .02); add(Rod((.06, 2.02, .02), (-.03, 2.16, .05), .024, .015), .02)
    for k in range(5): bent(add, [((.044 + .009) * np.cos(t) + .02, 1.80 + .021 * k + .003 * t, (.044 + .009) * np.sin(t) + .012) for t in np.linspace(0, 6.283, 13)], [.0085] * 13, .003)       # cord round it, where it split
    for t in (0, 2.1, 4.2): add(Ball((np.cos(t) * .10, .01, np.sin(t) * .10), (.10, .07, .09)), .02)
    def relief(ax, F): X, Y, Z = grid(ax); return noise(ax, 26, 8, 3, (1, .22, 1)) * .0075 + noise(ax, 9, 3, 2) * .006
    return about(mesh(a, .0095, (-.26, -.38, -.24), (.80, 2.50, .24), relief, soft=.45))
def seat_log():
    """A length of trunk to sit on, sawn at both ends. Along Z, 1.7 m, lies on 0."""
    a, add = maker("seatlog"); _bough(add, [(.03, .15, -.95, .165), (.0, .16, -.3, .175), (-.01, .15, .35, .168), (.03, .16, .95, .175)], 12, .02); [add(Slab((0, .2, s * 1.35), (.6, .6, .50), .003), .006, True) for s in (-1, 1)]; add(Rod((.05, .22, .30), (.13, .40, .36), .050, .040), .03); add(Rod((-.08, .2, -.42), (-.21, .30, -.46), .036, .028), .02)
    def relief(ax, F):
        X, Y, Z = grid(ax); r = np.hypot(X - .01, Y - .155); t = np.arctan2(Y - .155, X); end = np.abs(Z) > .838; return np.where(end, np.sin(r * 260 + noise(ax, 6, 3, 2) * 4) * .0016, np.abs(np.sin(t * 11 + noise(ax, 5, 3, 3, (1, 1, .3)) * 5)) ** .6 * .014 - noise(ax, 14, 5, 3, (1, 1, .3)) * .010)
    return about(mesh(a, .0105, (-.30, -.05, -.90), (.24, .48, .90), relief, soft=.5))


ALL = {"stump": (stump, 9000, 400), "chime_tree": (chime_tree, 14000, 500), "crook": (crook, 5000, 200), "seat_log": (seat_log, 6000, 200),
       "scarecrow": (scarecrow, 13000, 60), "scare_head": (scare_head, 6500, 40), "crow_sit": (crow_sit, 2600, 30), "crow_fly": (crow_fly, 2200, 30), "grave": (grave, 11000, 120), "spade": (spade, 2600, 30),
       "music_box": (music_box, 8500, 40), "trunk": (trunk, 7000, 80), "trunk_lid": (trunk_lid, 5000, 60), "curb": (curb, 15000, 500), "sitter": (sitter, 16000, 80), "kettle": (kettle, 4200, 40), "cage": (cage, 12000, 40)}
