"""What is left of the creatures that died beside the trails beyond the Wall
(scripts/beyond/beyond_remains.gd). Each is a whole skeleton laid out the way
the body fell: vertebra by vertebra along a bent spine, ribs, limbs and a skull
of its own, with whatever dried hide, wing skin or growth is still on it.

  bash tools/sculpt/bake_remains.sh             all of them
  bash tools/sculpt/bake_remains.sh elk drake   only these

x right, y up, f forward (the game's -Z), metres, the ground at y = 0.
"""
import json, sys
from functools import lru_cache
from sculpt import *
from monuments import noise, mesh, L

BONE, HORN, HIDE, SHELL, FUNGUS, WOOD, IRON, GLASS = range(8)
UP = A((0, 1, 0))
unit = lambda v: A(v) / (np.linalg.norm(v) + 1e-9)


class Rope:
    """A round limb of any direction. Rows: x, y, f, radius."""
    def __init__(s, rows, n=0):
        R = spline(rows, n or (len(rows) - 1) * 5 + 1); s.C, s.r = R[:, :3], np.maximum(R[:, 3], .001)
        m = s.r[:, None]; s.lo, s.hi = (s.C - m).min(0), (s.C + m).max(0)

    def __call__(s, p):
        best = np.full(len(p), 9.)
        for a, b, ra, rb in zip(s.C[:-1], s.C[1:], s.r[:-1], s.r[1:]):
            ab = b - a; t = np.clip((p - a) @ ab / (ab @ ab + 1e-12), 0, 1)
            best = np.minimum(best, np.linalg.norm(p - a - t[:, None] * ab, axis=1) - ra - (rb - ra) * t)
        return best


def worn(seed, freq=9., amount=.008, cracks=.4):
    def f(ax, F):
        return noise(ax, freq, seed, 4) * amount + np.clip(.05 - np.abs(noise(ax, freq * .45, seed + 5, 3)), 0, .05) * cracks
    return f


def sculpt(parts, h, lo, hi, mirror=True, relief=None, soft=.6):
    a = Animal("x")
    for p in parts: a.add("b", p[0], p[1] if len(p) > 1 else .03, cut=len(p) > 2 and p[2])
    return mesh(a, h, lo, hi, relief, mirror, soft)


def teeth(xs, y, f0, f1, size, n, down=True, fang=(), curve=1.):
    """A row of pegs from f0 back to f1; xs = half width there."""
    out = []; d = -1 if down else 1
    for i in range(n):
        t = i / max(n - 1, 1); x = xs[0] + (xs[1] - xs[0]) * t ** curve; f = f0 + (f1 - f0) * t; g = size * (2.6 if i in fang else 1.)
        out.append((Rope([(x * .98, y - d * size * .9, f, size * .5), (x, y, f, size * (.62 if i in fang else .5)), (x * 1.03, y + d * g * .7, f + size * .1, size * (.5 if i in fang else .42)), (x, y + d * g * 1.5, f - size * (.6 if i in fang else 0), size * .12)], 6), size * .25))
    return out


# --- single bones, one unit long along f -----------------------------------------
@lru_cache(None)
def vert(kind):
    tall, wide, back = {"thor": (1.05, .55, -.45), "lumb": (.62, 1.0, -.12), "neck": (.34, .55, -.05), "tail": (.22, .30, -.1)}[kind]
    p = [(L([(0, 0, -.44, .29, .27, .27), (0, 0, -.34, .31, .29, .29), (0, 0, 0, .21, .20, .20), (0, 0, .34, .31, .29, .29), (0, 0, .44, .28, .26, .26)]), .05),
         (Ball((0, .30, 0), (.20, .15, .30)), .08),
         (L([(0, .34, .10, .085, .17, .17), (0, .34 + tall * .55, .10 + back * .5, .066, .15, .15), (0, .34 + tall, .08 + back, .085, .13, .12)]), .06),
         (Rope([(.18, .16, .02, .11), (.18 + wide * .5, .20, -.05, .075), (.18 + wide, .16, -.14, .085)]), .08),
         (Rope([(.16, .34, .20, .08), (.20, .38, .48, .06)]), .05), (Rope([(.14, .36, -.2, .08), (.17, .44, -.5, .055)]), .05),
         (Ball((0, .29, 0), (.085, .075, .9)), .03, True), (Ball((0, 0, .54), (.20, .19, .12)), .05, True), (Ball((0, 0, -.54), (.20, .19, .12)), .05, True)]
    return sculpt(p, .034, (-.02, -.4, -1.05), (1.35, 1.6, .75), relief=worn(3, 5, .016, .3))


@lru_cache(None)
def longbone(kind):
    if kind == "thigh":
        p = [(Rope([(0, 0, .36, .070), (.004, .012, 0, .056), (0, 0, -.36, .074)]), .05), (Ball((.085, .01, .44), (.075, .075, .07)), .06), (Ball((-.075, .0, .455), (.05, .065, .075)), .05),
             (Ball((.058, -.02, -.44), (.052, .085, .075)), .035), (Ball((-.058, -.02, -.44), (.052, .085, .075)), .035), (Ball((0, .07, -.44), (.022, .05, .08)), .03, True)]
    elif kind == "shin":
        p = [(Rope([(0, 0, .36, .062), (0, .01, .05, .044), (0, 0, -.38, .050)]), .05), (Ball((0, .0, .43), (.105, .080, .055)), .05), (Ball((0, 0, -.44), (.066, .056, .045)), .04), (L([(0, .05, .38, .018, .04, .04), (0, .05, .05, .012, .02, .03)]), .03),
             (Rope([(.075, -.02, .38, .022), (.088, -.03, .0, .014), (.066, -.01, -.42, .022)]), .02), (Ball((0, .0, .50), (.05, .045, .03)), .03, True)]
    else:   # cannon bones and toes
        p = [(Rope([(0, 0, .40, .088), (0, 0, .28, .062), (0, 0, -.2, .056), (0, 0, -.36, .078)]), .04), (Ball((.048, 0, -.43), (.044, .072, .062)), .02), (Ball((-.048, 0, -.43), (.044, .072, .062)), .02), (Ball((0, 0, .50), (.06, .06, .05)), .03, True)]
    return sculpt(p, .0145, (-.2, -.16, -.58), (.2, .16, .58), False, worn(7, 14, .005, .12))


@lru_cache(None)
def blade():
    """Shoulder blade: socket at +f."""
    p = [(L([(0, 0, .47, .055, .075, .075), (0, 0, .36, .030, .060, .060), (0, .01, .1, .019, .14, .13), (0, .02, -.25, .018, .25, .21), (0, .02, -.46, .026, .27, .24)]), .03),
         (L([(.03, .03, .34, .012, .03, .03), (.055, .05, .1, .012, .035, .035), (.045, .06, -.40, .014, .02, .02)]), .03), (Ball((0, 0, .54), (.045, .06, .045)), .02, True)]
    def r(ax, F):
        hole = np.clip(noise(ax, 5, 4, 2) - .55, 0, 1) * .09
        return noise(ax, 12, 5, 3) * .004 + hole
    return sculpt(p, .0145, (-.10, -.32, -.62), (.14, .36, .58), False, r)


@lru_cache(None)
def pelvis():
    p = [(L([(0, .02, .30, .13, .06, .07), (0, .03, 0, .10, .06, .06), (0, .03, -.32, .05, .035, .035)]), .05),
         (L([(.10, .02, .22, .06, .05, .05), (.24, .06, .30, .04, .10, .08), (.40, .11, .42, .028, .15, .12), (.47, .13, .47, .02, .10, .08)]), .06),
         (Rope([(.15, .0, .20, .055), (.21, -.08, -.02, .062), (.20, -.15, -.18, .070), (.19, -.19, -.42, .045), (.21, -.17, -.56, .060)]), .05),
         (Rope([(.20, -.16, -.16, .05), (.11, -.27, -.18, .036), (0, -.30, -.2, .042)]), .04), (Rope([(.19, -.20, -.48, .04), (.09, -.29, -.42, .03), (0, -.31, -.30, .035)]), .04),
         (Ball((.275, -.14, -.16), (.06, .06, .065)), .02, True), (Rope([(0, .07, .22, .03), (0, .16, .14, .025)]), .04), (Rope([(0, .07, .0, .03), (0, .15, -.08, .022)]), .04)]
    return sculpt(p, .0165, (-.02, -.40, -.70), (.60, .32, .62), relief=worn(9, 11, .006, .15))


@lru_cache(None)
def hoof():
    p = [(L([(.05, .10, -.10, .055, .09, .07), (.055, .05, .06, .058, .07, .07), (.045, .02, .20, .030, .03, .04)]), .02), (Ball((0, 0, .1), (.012, .3, .3)), .01, True)]
    return sculpt(p, .0145, (-.02, -.06, -.24), (.16, .24, .28), relief=lambda ax, F: np.sin(ax[1][None, :, None] * 150) * .002)


# --- skulls: the back of the head at f = -.5, the nose near +.5 --------------------
@lru_cache(None)
def grazer(broad=1., flat=0.):
    b = broad
    p = [(Ball((0, .20, -.27), (.135 * b, .125, .20)), .06), (L([(0, .235, -.16, .15 * b, .075, .10), (0, .215, .02, .135 * b, .065, .10), (0, .165, .22, .090 * b, .055, .085), (0, .125, .40, .072 * b, .038, .060), (0, .105, .50, .070 * b, .018, .022)]), .06),
         (Rope([(.115 * b, .285, -.17, .030), (.170 * b, .265, -.10, .028), (.168 * b, .195, -.01, .026), (.125 * b, .165, .04, .03)]), .04), (Rope([(.115 * b, .285, -.17, .030), (.172 * b, .215, -.21, .026), (.170 * b, .150, -.12, .026), (.125 * b, .155, .02, .03)]), .035),
         (Ball((.175 * b, .215, -.105), (.085, .052, .060)), .02, True), (Rope([(.165 * b, .160, -.12, .022), (.165 * b, .150, -.26, .020), (.125 * b, .165, -.38, .026)]), .035),
         (Ball((.150 * b, .215, -.29), (.045, .05, .075)), .04, True), (Ball((0, .17, -.47), (.10 * b, .09, .045)), .05), (Ball((0, .125, -.52), (.033, .033, .06)), .015, True), (Ball((.045, .105, -.50), (.028, .028, .035)), .02),
         (L([(0, .205, .40, .040 * b, .045, .050), (0, .175, .30, .034 * b, .035, .030)]), .02, True), (Ball((0, .13, .55), (.022, .06, .10)), .02, True), (L([(0, .215, .33, .012, .012, .012), (0, .262, .06, .018, .012, .012)]), .02),
         (Ball((0, .035, .02), (.052 * b, .060, .34)), .03, True), (Ball((.10 * b, .125, .155), (.014, .012, .016)), .012, True), (Rope([(.10 * b, .30, -.24, .038), (.125 * b, .335, -.27, .036)]), .04)]
    p += teeth((.068 * b, .092 * b), .085, .22, -.09, .030, 6)
    return sculpt(p, .0098, (-.02, -.0, -.62), (.30, .42, .60), relief=worn(12, 14, .0045, .14))


@lru_cache(None)
def grazer_jaw(b=1.):
    p = [(L([(.030, .0, .48, .024, .022, .020), (.040 * b, .0, .34, .018, .024, .022), (.075 * b, .0, .10, .018, .042, .036), (.110 * b, .02, -.16, .017, .055, .060), (.125 * b, .05, -.27, .015, .07, .085)]), .02),
         (L([(.125 * b, .10, -.28, .015, .06, .06), (.135 * b, .19, -.30, .016, .035, .035), (.135 * b, .235, -.31, .024, .02, .02)]), .03), (L([(.12 * b, .12, -.22, .010, .03, .03), (.125 * b, .265, -.235, .008, .022, .022)]), .025), (Ball((0, 0, .47), (.045, .017, .055)), .02)]
    p += teeth((.055 * b, .100 * b), .035, .20, -.10, .026, 6, False) + teeth((.012, .045), .012, .52, .49, .020, 4, False)
    return sculpt(p, .0098, (-.02, -.12, -.46), (.24, .36, .62), relief=worn(13, 14, .004, .12))


@lru_cache(None)
def hunter(b=1., third=False):
    """Bears and hounds: crest, forward eyes, long canines."""
    p = [(Ball((0, .21, -.24), (.140 * b, .130, .20)), .06), (L([(0, .27, -.10, .125 * b, .06, .10), (0, .245, .04, .100 * b, .055, .10), (0, .195, .22, .080 * b, .048, .075), (0, .165, .40, .072 * b, .042, .058), (0, .145, .47, .060 * b, .028, .040)]), .06),
         (L([(0, .33, -.02, .014, .012, .02), (0, .365, -.20, .011, .035, .05), (0, .33, -.42, .014, .050, .06), (0, .26, -.48, .05, .02, .05)]), .03),
         (Rope([(.090 * b, .185, .09, .034), (.155 * b, .165, .0, .030), (.225 * b, .185, -.12, .027), (.215 * b, .190, -.23, .026), (.140 * b, .175, -.31, .03)]), .035), (Rope([(.095 * b, .295, -.02, .024), (.135 * b, .290, -.055, .015)]), .03), (Rope([(.150 * b, .180, .0, .024), (.160 * b, .225, -.045, .012)]), .02),
         (Ball((.120 * b, .235, .010), (.060, .050, .062)), .018, True), (Ball((.135 * b, .24, -.17), (.050, .075, .085)), .045, True), (L([(0, .185, .47, .040 * b, .040, .036), (0, .185, .36, .030 * b, .03, .026)]), .015, True), (L([(0, .20, .47, .006, .05, .05), (0, .20, .36, .006, .04, .04)]), .008),
         (Ball((0, .10, .05), (.050 * b, .042, .34)), .03, True), (Ball((0, .16, -.45), (.10 * b, .09, .05)), .04), (Ball((0, .125, -.50), (.032, .032, .05)), .012, True), (Ball((.075 * b, .095, -.33), (.030, .035, .045)), .025)]
    if third: p += [(Rope([(0, .375, -.105, .020), (.056, .36, -.075, .020), (.056, .335, -.005, .018), (0, .32, .02, .016)]), .03), (Ball((0, .35, -.04), (.044, .055, .046)), .015, True)]
    p += teeth((.060 * b, .098 * b), .115, .40, -.02, .028, 6, fang=(0,)) + teeth((.012, .042 * b), .115, .475, .45, .018, 3)
    return sculpt(p, .0098, (-.02, .0, -.60), (.34, .46, .56), relief=worn(17, 14, .0045, .14))


@lru_cache(None)
def hunter_jaw(b=1.):
    p = [(L([(.022, .01, .42, .030, .030, .030), (.055 * b, .0, .28, .021, .036, .034), (.095 * b, .0, .05, .020, .042, .036), (.150 * b, .02, -.16, .018, .050, .045), (.175 * b, .055, -.24, .024, .025, .025)]), .02), (L([(.135 * b, .05, -.10, .013, .05, .05), (.150 * b, .15, -.17, .010, .045, .045), (.150 * b, .205, -.215, .008, .02, .03)]), .025),
         (Rope([(.160 * b, .01, -.19, .02), (.155 * b, .0, -.28, .011)]), .02), (Ball((0, .01, .41), (.035, .024, .045)), .02)]
    p += teeth((.050 * b, .100 * b), .035, .385, .0, .026, 6, False, (0,)) + teeth((.010, .034), .035, .45, .435, .016, 3, False)
    return sculpt(p, .0098, (-.02, -.08, -.38), (.26, .30, .54), relief=worn(18, 14, .004, .12))


@lru_cache(None)
def tusker():
    """High domed head, one great nose hole where a face should be, sockets for four tusks."""
    p = [(Ball((0, .40, -.20), (.27, .27, .25)), .08), (L([(0, .36, -.02, .22, .15, .20), (0, .18, .12, .17, .11, .13), (0, .02, .24, .15, .08, .10)]), .08), (Rope([(.09, .20, .16, .095), (.12, .02, .28, .088), (.14, -.10, .36, .080)]), .05), (Ball((.145, -.14, .39), (.055, .055, .05)), .02, True),
         (Rope([(.21, .16, .02, .05), (.25, .05, .08, .043)]), .05), (Ball((.262, .02, .10), (.026, .03, .03)), .01, True), (L([(0, .36, .16, .10, .055, .05), (0, .34, .02, .09, .05, .05)]), .03, True), (Ball((.10, .40, .12), (.05, .035, .08)), .03, True), (L([(0, .28, .20, .026, .03, .03), (0, .33, .215, .012, .02, .02)]), .02),
         (Rope([(.17, .35, .10, .042), (.245, .32, .06, .042), (.275, .22, .0, .038), (.235, .13, -.02, .035)]), .04), (Ball((.27, .245, .045), (.065, .068, .070)), .025, True), (Rope([(.24, .13, -.02, .032), (.275, .13, -.16, .028), (.22, .16, -.28, .035)]), .035), (Ball((.27, .30, -.17), (.055, .10, .085)), .05, True),
         (Ball((0, .22, -.43), (.16, .16, .07)), .06), (Ball((0, .20, -.50), (.045, .045, .06)), .015, True), (Ball((0, .02, -.02), (.055, .10, .30)), .05, True)]
    p += [(Ball((.095, .055, -.02), (.038, .06, .12)), .015)]
    def r(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij')
        hole = np.clip(.055 - np.sqrt((X - .15) ** 2 + (Y - .60) ** 2 + (Z + .16) ** 2) + noise(ax, 9, 25, 2) * .03, 0, .1)
        return worn(21, 11, .007, .2)(ax, F) + hole * 1.2
    return sculpt(p, .0108, (-.02, -.24, -.60), (.38, .74, .50), relief=r)


@lru_cache(None)
def serpent_skull():
    p = [(L([(0, .10, -.42, .12, .07, .06), (0, .14, -.22, .17, .09, .07), (0, .15, .02, .19, .075, .06), (0, .12, .24, .15, .06, .045), (0, .09, .42, .09, .045, .035), (0, .075, .50, .05, .03, .028)]), .05), (Rope([(.10, .13, -.36, .045), (.23, .12, -.40, .036), (.285, .06, -.36, .034)]), .05),
         (Rope([(.10, .19, .16, .030), (.175, .20, .04, .036), (.205, .17, -.10, .030), (.24, .12, -.28, .028)]), .035), (Ball((.165, .155, .045), (.055, .042, .072)), .015, True), (Ball((.12, .19, -.21), (.05, .06, .12)), .035, True), (Ball((.052, .155, .39), (.022, .03, .035)), .012, True),
         (Rope([(.165, .235, .02, .026), (.20, .285, -.06, .018), (.225, .33, -.16, .006)]), .02), (Rope([(.14, .22, -.20, .024), (.19, .28, -.30, .015), (.21, .32, -.40, .005)]), .02), (Rope([(0, .21, -.02, .026), (0, .25, -.14, .014), (0, .26, -.26, .005)]), .02), (Ball((0, .06, -.05), (.10, .045, .30)), .04, True),
         (Rope([(.090, .08, .40, .034), (.098, -.02, .43, .029), (.096, -.13, .40, .020), (.088, -.21, .33, .005)]), .02)]
    p += teeth((.105, .165), .075, .30, -.08, .030, 7)
    return sculpt(p, .0098, (-.02, -.24, -.56), (.36, .38, .60), relief=worn(31, 13, .005, .15))


@lru_cache(None)
def serpent_jaw():
    p = [(L([(.035, 0, .46, .024, .024, .022), (.085, 0, .30, .021, .032, .028), (.150, 0, .02, .021, .038, .032), (.215, .01, -.22, .022, .045, .038), (.270, .03, -.36, .028, .032, .03)]), .02)] + teeth((.045, .175), .02, .44, -.05, .034, 9, False, (0, 2))
    return sculpt(p, .0098, (-.02, -.06, -.44), (.34, .16, .54), relief=worn(32, 13, .004, .12))


@lru_cache(None)
def drake_skull():
    p = [(Ball((0, .20, -.26), (.13, .12, .18)), .06), (L([(0, .235, -.14, .15, .075, .09), (0, .215, .04, .115, .06, .08), (0, .175, .24, .085, .05, .065), (0, .165, .40, .078, .055, .055), (0, .135, .50, .050, .035, .045)]), .05), (L([(0, .315, -.12, .02, .015, .03), (0, .285, .06, .018, .016, .03), (0, .235, .24, .016, .02, .03), (0, .235, .38, .012, .025, .03)]), .02),
         (Rope([(.07, .275, .08, .026), (.135, .300, -.02, .032), (.185, .305, -.14, .028), (.215, .33, -.24, .010)]), .03), (Ball((.140, .235, -.04), (.055, .046, .066)), .018, True), (Rope([(.12, .175, .04, .028), (.180, .165, -.06, .027), (.200, .150, -.22, .027), (.165, .115, -.36, .032)]), .03), (Rope([(.170, .175, -.10, .02), (.165, .255, -.14, .016)]), .02), (Ball((.165, .215, -.215), (.045, .042, .062)), .025, True),
         (Ball((.090, .205, .17), (.030, .026, .070)), .015, True), (Ball((.050, .195, .435), (.026, .020, .036)), .012, True), (Ball((0, .06, .0), (.06, .06, .36)), .04, True), (Rope([(.195, .15, -.20, .022), (.245, .13, -.30, .014), (.27, .12, -.39, .004)]), .02), (Rope([(0, .24, .43, .022), (0, .30, .41, .016), (0, .345, .36, .004)]), .015), (Ball((0, .16, -.43), (.07, .07, .05)), .03)]
    p += teeth((.040, .108), .118, .46, -.02, .026, 9, fang=(1, 4))
    return sculpt(p, .0098, (-.02, .0, -.56), (.34, .42, .60), relief=worn(41, 13, .006, .2))


@lru_cache(None)
def drake_jaw():
    p = [(L([(.025, .02, .46, .030, .034, .036), (.060, .0, .32, .020, .030, .030), (.100, .0, .08, .020, .036, .032), (.150, .015, -.16, .020, .060, .045), (.170, .04, -.33, .026, .030, .03)]), .02), (Rope([(.16, .02, -.22, .02), (.195, -.03, -.30, .010), (.215, -.06, -.37, .004)]), .02), (Ball((0, .015, .45), (.036, .03, .05)), .02), (Rope([(0, -.0, .44, .02), (0, -.06, .40, .008)]), .02)]
    p += teeth((.040, .120), .03, .47, .02, .024, 8, False, (1,), .6)
    return sculpt(p, .0098, (-.02, -.09, -.42), (.27, .20, .56), relief=worn(42, 13, .005, .15))


@lru_cache(None)
def beaked():
    """The old tortoise: hooked beak, blunt horns over the eyes."""
    p = [(Ball((0, .18, -.12), (.20, .16, .30)), .06), (L([(0, .20, .02, .20, .11, .12), (0, .17, .22, .145, .10, .10), (0, .14, .36, .085, .085, .08), (0, .06, .44, .035, .06, .09), (0, -.03, .42, .012, .02, .03)]), .05), (Ball((.180, .20, .10), (.070, .070, .080)), .025, True), (Rope([(.10, .30, .16, .03), (.185, .295, .08, .036), (.225, .29, -.02, .012)]), .03), (Ball((0, .20, .37), (.055, .038, .06)), .02, True),
         (Rope([(.19, .11, .12, .03), (.225, .12, -.06, .035), (.21, .15, -.26, .04)]), .04), (Ball((.20, .20, -.17), (.06, .075, .10)), .05, True), (Rope([(0, .30, -.12, .04), (0, .29, -.36, .035), (0, .25, -.52, .015)]), .05), (Ball((0, .03, -.05), (.11, .06, .30)), .04, True), (Ball((0, .13, -.42), (.05, .05, .06)), .02, True)]
    return sculpt(p, .0108, (-.02, -.08, -.58), (.32, .40, .54), relief=worn(51, 11, .006, .18))


@lru_cache(None)
def antler():
    """A palm as wide as a door, tined all along; the right one, rooted at the origin, growing out along +x."""
    p = [(Rope([(0, 0, 0, .042), (.10, .10, -.03, .034), (.24, .16, -.08, .034), (.36, .24, -.10, .04)]), .03), (Ball((0, 0, 0), (.055, .04, .055)), .02), (Rope([(.05, .06, 0, .024), (.10, .10, .14, .018), (.10, .20, .26, .004)]), .025), (Rope([(.20, .16, -.06, .022), (.27, .20, .10, .016), (.27, .31, .18, .004)]), .025)]
    for i, (x, y, r) in enumerate(((.42, .30, .085), (.52, .39, .095), (.62, .50, .09), (.68, .62, .075))): p.append((Ball((x, y, -.10 - .02 * i), (r, r * 1.1, .026)), .05))
    for i, (a, b) in enumerate((((.42, .22), (.60, .10)), ((.54, .29), (.76, .20)), ((.64, .40), (.90, .36)), ((.71, .52), (.98, .56)), ((.72, .64), (.93, .80)), ((.66, .68), (.74, .95)), ((.56, .52), (.54, .80)))):
        m = ((a[0] + b[0]) / 2 + .02, (a[1] + b[1]) / 2 - .02); p.append((Rope([(*a, -.12, .032), (*m, -.10, .022), (*b, -.03, .004)]), .035))
    return sculpt(p, .0105, (-.08, -.08, -.24), (1.04, 1.0, .32), False, lambda ax, F: noise(ax, 9, 61, 3, (1, 1, 1)) * .006)


@lru_cache(None)
def shell():
    """A tortoise's back, stove in on one side: hollow, plates inside, scutes outside."""
    lo, hi, h = (-1.02, -.12, -1.25), (1.02, .98, 1.25), .0165; ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]; X, Y, Z = np.meshgrid(*ax, indexing='ij')
    rng = np.random.default_rng(5); pts = [(0, z) for z in (-.88, -.44, 0, .44, .88)] + [(s * .52, z) for s in (-1, 1) for z in (-.68, -.22, .22, .68)] + [(s * (.86 + .08 * np.cos(z)), z) for s in (-1, 1) for z in np.linspace(-.95, .95, 9)]
    q = A(pts) + rng.normal(size=(len(pts), 2)) * .02; d = np.sort(np.stack([np.hypot(X - a, (Z - b)) - (.10 if i < 13 else 0) for i, (a, b) in enumerate(q)]), 0); edge = d[1] - d[0]; mid = d[0]
    e = np.sqrt((X / .92) ** 2 + (np.maximum(Y, -1) / .80) ** 2 + (Z / 1.14) ** 2); out = (e - 1) * .82
    out = out - .050 * np.clip(1 - (mid + .10) / .30, 0, 1) - .012 * np.sin(np.clip(mid + .1, 0, 1) * 95) * .35 + .040 * np.clip(1 - edge / .055, 0, 1)
    rim = np.clip(1 - np.abs(Y - .06) / .13, 0, 1) * .05; F = np.maximum(out - rim, -(e - .925) * .82)
    ribs = np.abs(np.mod(Z / .28 + .5, 1) - .5) * .28; F = np.minimum(F, np.maximum(np.abs(e - .92) * .8 - .035, ribs - .045)); F = np.maximum(F, -Y - .1 + .03 * noise(ax, 4, 71, 2))
    n = noise(ax, 3.2, 72, 3); hole = np.sqrt((X - .62) ** 2 + (Y - .62) ** 2 * 1.1 + ((Z - .12) * .75) ** 2) - .50 + n * .16; bars = np.maximum(np.abs(e - .925) * .8 - .026, ribs - .035)
    F = np.maximum(F, np.where(hole < .26, np.minimum(-hole, np.maximum(bars, -(hole + .30))), -hole)); arch = np.hypot(X / 1.3, (Y + .05) * 1.05) - .36; F = np.maximum(F, np.where(np.abs(Z) > .7, -arch, -9.))
    for sx, sz in ((-1, .62), (1, .62), (-1, -.66), (1, -.66)): F = np.maximum(F, .24 - np.sqrt((X - sx * .95) ** 2 * .5 + (Y + .02) ** 2 + (Z - sz) ** 2))
    F = F + noise(ax, 9, 73, 3) * .006 + np.clip(.05 - np.abs(noise(ax, 3, 74, 3)), 0, .05) * .4
    from monuments import solid
    return solid(F, lo, h, .6)


@lru_cache(None)
def husk(part):
    """Dead glass mantis: a cast of armour with nothing in it."""
    if part == "belly":
        rows = [(0, 0, .52, .10, .09, .08), (0, .01, .34, .20, .14, .12), (0, .02, 0, .25, .17, .14), (0, .01, -.32, .20, .14, .11), (0, 0, -.56, .07, .05, .05)]
        def r(ax, F):
            X, Y, Z = np.meshgrid(*ax, indexing='ij'); band = np.mod(Z * 7.2 + .10 * np.cos(X * 9), 1); G = F - .022 * band
            inside = -(F + .030); split = np.sqrt((X - .07) ** 2 + (Y - .20) ** 2 + ((Z + .06) * .42) ** 2) - .155 + noise(ax, 6, 82, 3) * .05
            return np.maximum(np.maximum(G, inside), -split) - F + noise(ax, 12, 81, 3) * .003
        return sculpt([(L(rows), .02)], .0115, (-.32, -.2, -.66), (.32, .26, .62), False, r)
    if part == "chest":
        p = [(L([(0, 0, -.50, .10, .08, .07), (0, .0, -.30, .105, .085, .07), (0, .03, 0, .065, .055, .05), (0, .05, .30, .085, .07, .06), (0, .05, .48, .11, .055, .055)]), .03), (Rope([(.07, .10, .44, .022), (.17, .14, .40, .018), (.22, .19, .30, .005)]), .02), (L([(0, .10, .38, .012, .03, .03), (0, .09, -.30, .012, .03, .03)]), .02)]
        return sculpt(p, .0115, (-.02, -.12, -.62), (.28, .24, .60), relief=worn(83, 9, .006, .25))
    p = [(L([(0, .16, -.05, .13, .10, .08), (0, .06, .06, .11, .08, .08), (0, -.08, .12, .05, .05, .05)]), .05), (Ball((.155, .17, .0), (.070, .115, .085)), .02), (Ball((.185, .18, .04), (.060, .085, .060)), .015, True), (Rope([(.05, -.08, .13, .026), (.09, -.16, .17, .020), (.03, -.24, .19, .005)]), .02), (Rope([(.04, .24, .02, .014), (.10, .42, .10, .009), (.20, .60, .06, .006)]), .015)]
    return sculpt(p, .0100, (-.02, -.28, -.20), (.28, .64, .26), relief=worn(84, 10, .004, .15))


@lru_cache(None)
def bracket(seed):
    """Shelf fungus: flat below, ringed on top, growing along +f."""
    def r(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij'); d = np.hypot(X, Z + .1) + noise(ax, 3, seed, 2) * .05
        return np.maximum(F, -Y - .03) - F + np.sin(d * 34) * .010
    return sculpt([(Ball((0, 0, .06), (.42, .15, .34)), .05), (Ball((.16, .03, .16), (.22, .10, .20)), .05)], .03, (-.6, -.12, -.4), (.6, .3, .55), False, r)


@lru_cache(None)
def crystal_spray(seed):
    rng = np.random.default_rng(seed); P, N, I, C = [], [], [], []; o = 0
    for k in range(9):
        d = unit((rng.normal() * .55, 1, rng.normal() * .55)); r = rng.uniform(.035, .09); ln = rng.uniform(.25, 1.) * (1.2 - abs(d[0]) * .6); s = unit(np.cross(d, (.3, .1, 1))); u = np.cross(d, s); b = A((d[0], 0, d[2])) * .16
        ring = lambda t, q: [b + d * t + (s * np.cos(a) + u * np.sin(a)) * q for a in np.arange(6) * np.pi / 3 + k]
        lo, hi, tip = ring(-.1, r * .8), ring(ln * .78, r), b + d * ln
        for j in range(6):
            i = (j + 1) % 6
            for f in ((lo[j], lo[i], hi[i]), (lo[j], hi[i], hi[j]), (hi[j], hi[i], tip)):
                n = unit(np.cross(f[1] - f[0], f[2] - f[0])); n = n if n @ (A(f).mean(0) - b - d * ln * .4) > 0 else -n
                P += list(f); N += [n] * 3; C += [.4, .4, .9]; I.append([o, o + 1, o + 2]); o += 3
    return A(P), A(N), np.array(I), A(C)


# --- laying a body out ---------------------------------------------------------------
def basis(fwd, up=UP):
    T = unit(fwd); S = np.cross(up, T); S = unit(S) if np.linalg.norm(S) > .05 else A((1, 0, 0)); return np.stack([S, np.cross(T, S), T], 1)


def turn(axis, deg):
    k = unit(axis); a = np.radians(deg); K = A([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]]); return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


class Body:
    def __init__(s, name, seed):
        s.name = name; s.rng = np.random.default_rng(seed); s.items = []; s.solid = []; s.scale = 1.

    def raw(s, piece, mat, budget=0, tone=None):
        P, N, I, C = piece; s.items.append((P, N, I, C, mat, s.rng.uniform(.25, .9) if tone is None else tone, budget)); return P

    def put(s, piece, M, at, mat=BONE, budget=400, sink=None, tone=None):
        """sink: let it lie on the ground, that deep in it."""
        P, N, I, C = piece; P = P @ M.T + at; N = N @ np.linalg.inv(M); N /= np.linalg.norm(N, axis=1)[:, None]
        if sink is not None: P = P - [0, P[:, 1].min() + sink, 0]
        s.raw((P, N, I, C), mat, budget, tone); return P

    def bone(s, a, b, kind="thigh", thick=1., up=UP, budget=420):
        a, b = A(a), A(b); ln = np.linalg.norm(b - a); t = thick * ln ** .5 * .75; s.put(longbone(kind), basis(a - b, up) * [t, t, ln], (a + b) / 2, budget=budget)

    def leg(s, pts, kinds, thick=1., foot=None, up=UP, claws=4, size=1.):
        for a, b, k in zip(pts[:-1], pts[1:], kinds):
            g = unit(A(b) - a) * .012; s.bone(A(a) + g, A(b) - g, k, thick * (.85 if k == "toe" else 1.), up)
        d = A(pts[-1]) - pts[-2]; d[1] *= .3; d = unit(d)
        if foot == "hoof": s.put(hoof(), basis(d, up) * .56 * size, A(pts[-1]) + d * .03 * size, HORN, 420)
        if foot == "paw":
            side = unit(np.cross(up, d))
            for i in range(claws + 1):                       # the small bones of the wrist
                q = A(pts[-1]) + side * (i - claws / 2) * .034 * size + d * s.rng.uniform(-.01, .02) * size; s.bone(q - d * .024 * size, q + d * .024 * size, "toe", .95 * size ** .5, up, 90)
            for i in range(claws):
                w = (i - (claws - 1) / 2); a = A(pts[-1]) + side * w * .040 * size + d * .03 * size; e = unit(d + side * w * .13 + s.rng.normal(size=3) * .05); b = a + e * .105 * size; c = b + e * .065 * size - UP * .012
                s.bone(a, b, "toe", .66 * size ** .5, up, 130); s.bone(b, c, "toe", .72 * size ** .5, up, 90); s.horn([(*c, .017 * size), (*(c + e * .035 * size + UP * .014 * size), .014 * size), (*(c + e * .085 * size - UP * .012 * size), .002)], 6, 6)

    def horn(s, rows, n=12, sides=8, mat=HORN, rings=0., tone=None, flat=1.):
        P, N, I, l = tube(rows, sides, n, flat=flat)
        if rings:
            c = np.repeat(spline(rows, n)[:, :3], sides, 0); P = c + (P - c) * (1 + rings * np.where(np.arange(len(P)) // sides % 2, 1, -1) * (1 - l))[:, None]
        return s.raw((P, N, I, .55 + .4 * l), mat, 0, tone)

    # -- spine and ribs --
    def spine(s, rows, n):
        """rows: x, y, f, size, roll (degrees the back is tipped towards +x)."""
        fine = spline(rows, 200); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(fine[:, :3], axis=0), axis=1))]; at = np.linspace(0, d[-1], n)
        R = np.stack([np.interp(at, d, fine[:, i]) for i in range(5)], 1); T = np.gradient(R[:, :3], axis=0); out = []
        for i in range(n):
            M = turn(T[i], 0) @ basis(T[i]); r = np.radians(R[i, 4]); U = M[:, 1] * np.cos(r) + M[:, 0] * np.sin(r); out.append((R[i, :3], basis(T[i], U), R[i, 3], d[-1] / (n - 1)))
        return out

    def bones(s, frames, kind, tall=1., gap=0., budget=230, jitter=4.):
        for i, (c, M, z, step) in enumerate(frames):
            if s.rng.random() < gap: continue
            k = kind if isinstance(kind, str) else kind(i / max(len(frames) - 1, 1)); J = turn(s.rng.normal(size=3), s.rng.normal() * jitter)
            s.put(vert(k), J @ M * [z, z * (tall if k == "thor" else 1), step * 1.02], c, budget=budget)

    CURVE = A([(.12, .05, 0), (.36, .13, -.03), (.72, -.08, -.10), (.96, -.52, -.16), (.95, -1.0, -.17), (.72, -1.42, -.12), (.40, -1.70, -.02)])

    def ribline(s, frame, side, W, H, tip=0., n=22, reach=1.):
        c, M, z, step = frame; p = spline(s.CURVE, 60)[: max(int(60 * reach), 8)]; p = p[np.linspace(0, len(p) - 1, n).astype(int)] * [W, H, H]; a = np.radians(tip); R = A([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]])
        p = (p @ R.T) * [side, 1, 1]; return c + p @ M.T

    def cage(s, frames, W, H, thick=.03, tips=(0, 0), wide=(1, 1), gone=.06, snap=.12, taper=lambda t: .62 + .38 * np.sin(np.pi * min(t * 1.15 + .12, 1)), jitter=3., skip=(), hide=None, sides=(0, 1)):
        n = len(frames)
        for k in sides:
            side = (-1, 1)[k]
            for i, fr in enumerate(frames):
                if (k, i) in skip or s.rng.random() < gone: continue
                q = taper(i / (n - 1)); reach = s.rng.uniform(.35, .7) if s.rng.random() < snap else 1.; C = s.ribline(fr, side, W * wide[k] * q, H * q, tips[k] + s.rng.normal() * jitter, 18, reach)
                s.ribbon(C, fr[1][:, 2], thick * (.8 + .3 * q), reach < 1)

    def ribbon(s, C, along, w, broken=False, thin=.52, mat=BONE):
        """A rib: flat, thicker at the head, along the line C."""
        n, m = len(C), 8; T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9; P, N, K = [], [], []; ph = s.rng.uniform(0, 6)
        for i in range(n):
            t = i / (n - 1); X = unit(along - T[i] * (along @ T[i])); Y = np.cross(T[i], X); r = w * (1.0 + .45 * np.exp(-t * 22) - .30 * np.exp(-((t - .10) / .05) ** 2) + .22 * np.exp(-((1 - t) / .06) ** 2) * (not broken)) * (1 + .06 * np.sin(t * 17 + ph))
            tw = .5 * np.sin(t * 2.5 + ph * .1)
            for j in range(m):
                a = 2 * np.pi * j / m; u, v = np.cos(a), np.sin(a) * thin; ca, sa = np.cos(tw), np.sin(tw); d = X * (u * ca - v * sa) + Y * (u * sa + v * ca); P.append(C[i] + d * r + (T[i] * s.rng.uniform(-1.2, 2.2) * w if broken and i == n - 1 else 0)); N.append(unit(X * u * thin + Y * v / thin)); K.append(.95 if np.sin(a) > -.3 else .6)
        I = [t for i in range(n - 1) for j in range(m) for a, b in [(i * m + j, i * m + (j + 1) % m)] for t in ([a, b, a + m], [b, b + m, a + m])]; I += [[0, j + 1, j] for j in range(1, m - 1)] + [[(n - 1) * m, (n - 1) * m + j, (n - 1) * m + j + 1] for j in range(1, m - 1)]
        s.raw((A(P), A(N), np.array(I), A(K)), mat)

    def sheet(s, grid, keep, mat=HIDE, thick=.010, tone=.5):
        """Dried skin over a grid of points [i, j, 3]; keep[i, j] > 0 is where it still holds."""
        a, b = grid.shape[:2]; G = grid.copy(); du, dv = np.gradient(G, axis=0), np.gradient(G, axis=1); N = np.cross(du, dv); N /= np.linalg.norm(N, axis=2)[..., None] + 1e-9; on = keep > 0
        for _ in range(2):                                    # the torn edge follows the tear, not the grid
            for ax, st in ((0, 1), (0, -1), (1, 1), (1, -1)):
                nb = np.roll(keep, st, ax); m = (keep <= 0) & (nb > 0) & ~on; t = (nb / (nb - keep + 1e-9))[..., None]; G[m] = (np.roll(grid, st, ax) * (1 - t) + grid * t)[m]; on = on | m
            break
        ids = np.arange(a * b).reshape(a, b); q = [ids[:-1, :-1], ids[1:, :-1], ids[1:, 1:], ids[:-1, 1:]]; ok = on.ravel(); I = []
        for t in ((0, 1, 2), (0, 2, 3)):
            tri = np.stack([q[k].ravel() for k in t], 1); I.append(tri[ok[tri].all(1)])
        I = np.concatenate(I); inner = (keep > 0).ravel()[:, None]; P = G.reshape(-1, 3); Nf = N.reshape(-1, 3); used = np.zeros(len(P), bool); used[I.ravel()] = True; mp = np.cumsum(used) - 1; n = used.sum()
        cav = np.where(inner[:, 0], .85, .5)[used]; P0, N0, inn = P[used], Nf[used], inner[used]; I = mp[I]; s.raw((np.r_[P0 + N0 * thick * inn, P0 - N0 * thick * inn], np.r_[N0, -N0], np.r_[I, I[:, ::-1] + n], np.r_[cav, cav * .6]), mat, 0, tone)

    def skin(s, frames, side, W, H, tip=0., wide=1., span=(0., 1.), drop=(0., .8), hold=.1, seed=1, taper=None, off=.03, per=5):
        """Hide shrunk onto the ribs: it hangs in between them and tears in strips."""
        taper = taper or (lambda t: .62 + .38 * np.sin(np.pi * min(t * 1.15 + .12, 1))); n = len(frames); lines = A([s.ribline(fr, side, W * wide * taper(i / (n - 1)) + off, H * taper(i / (n - 1)) + off, tip, 40) for i, fr in enumerate(frames)])
        u = np.linspace(span[0] * (n - 1), span[1] * (n - 1), int((span[1] - span[0]) * (n - 1) * per) + 1); i0 = np.minimum(u.astype(int), n - 2); t = u - i0; G = lines[i0] * (1 - t)[:, None, None] + lines[i0 + 1] * t[:, None, None]
        j0, j1 = int(drop[0] * 39), int(drop[1] * 39); G = G[:, j0:j1 + 1]; mid = G.mean(1, keepdims=True); sag = np.sin(np.pi * t) ** 2; inward = A([f[0] - f[1][:, 1] * H * .8 for f in frames]); inward = (inward[i0] * (1 - t)[:, None] + inward[i0 + 1] * t[:, None])[:, None, :] - G; inward /= np.linalg.norm(inward, axis=2)[..., None]
        v = np.linspace(0, 1, G.shape[1]); G = G + inward * (sag[:, None] * .035 * np.sin(np.pi * np.clip(v * .9 + .1, 0, 1)))[..., None]
        rs = np.random.default_rng(seed); f = lambda a, b: nd.zoom(rs.normal(size=(a + 1, b + 1)), (G.shape[0] / (a + 1), G.shape[1] / (b + 1)), order=1, grid_mode=False)[: G.shape[0], : G.shape[1]]
        e = np.linspace(0, 1, G.shape[0])[:, None]; keep = hold + .40 * f(4, 3) + .24 * f(12, 5) + .12 * f(30, 9) + .40 - 1.0 * np.maximum(v[None] - .60, 0) - 5. * np.maximum(np.abs(e - .5) - .44, 0) - .12 * sag[:, None]; s.sheet(G, keep)

    def web(s, A0, A1, hold, seed, sag=.10, tone=.5, mat=HIDE):
        """Wing skin between two finger bones."""
        n, m = 26, 14; a, b = spline(A0, n), spline(A1, n); v = np.linspace(0, 1, m)[None, :, None]; G = a[:, None] * (1 - v) + b[:, None] * v; w = np.linspace(0, 1, n)[:, None]; G[..., 1] -= sag * np.sin(np.pi * v[..., 0]) * (.3 + w)
        G[..., 1] = np.maximum(G[..., 1], .02); rs = np.random.default_rng(seed); f = lambda p, q: nd.zoom(rs.normal(size=(p, q)), (n / p, m / q), order=1)[:n, :m]
        s.sheet(G, hold + .35 * f(6, 4) + .2 * f(13, 7) - .9 * np.maximum(w - .62, 0) * (.5 + np.sin(np.pi * v[..., 0])) * 2 + .5 * (np.abs(v[..., 0] - .5) * 2) ** 4 * (w < .85), mat, .006, tone)

    def head(s, skull, jaw, at, fwd, up, size, gape=0., sink=None, budget=(5200, 1500), jaw_off=(0, 0, 0), hinge=(0, .10, -.30), drop=.10):
        M = basis(fwd, up) * size; at = A(at)
        if sink is not None:
            y = (skull[0] @ M.T)[:, 1].min(); at = A((at[0], -y - sink, at[2]))
        s.put(skull, M, at, budget=budget[0], tone=.7)
        if jaw is not None:
            h = A(hinge); J = turn((1, 0, 0), gape); s.put(jaw, M @ J, at + M @ (h + A((0, -drop, 0)) - J @ h + jaw_off), budget=budget[1], tone=.6)
        return lambda p: at + M @ A(p), M

    def litter(s, spots, kind="toe", size=.2):
        for x, f in spots:
            a = s.rng.uniform(0, 6.3); d = A((np.cos(a), s.rng.normal() * .08, np.sin(a))) * size / 2; c = A((x, .015, f)); s.bone(c - d, c + d, kind, .8, budget=140)

    def shaft(s, a, b, r=.016, head=.0, snapped=False):
        a, b = A(a), A(b); d = b - a; s.horn([(*a, r), (*(a + d * .5 + s.rng.normal(size=3) * .012), r * .95), (*b, r * .9)], 8, 7, WOOD)
        if head: e = unit(d); s.horn([(*(b - e * .02), r * 1.2), (*(b + e * .05), head * .5), (*(b + e * .10), head), (*(b + e * .30), .002)], 8, 4, IRON, flat=.3)

    def ball(s, at, half, turn_y=0.):
        s.solid.append([[float(v) for v in at], [float(v) for v in half], float(turn_y)])


# --- the dead ---------------------------------------------------------------------------
def elk():
    """Vale: a great elk down on its side, neck thrown back, one palm of antler in the air."""
    s = Body("elk", 11); B = [(-.05, .30, -1.05, .17, -84), (0, .36, -.45, .17, -82), (.0, .38, .25, .18, -80), (-.05, .36, .72, .17, -76)]; fr = s.spine(B, 21); s.bones(fr, lambda t: "lumb" if t < .32 else "thor", 1.5)
    cage = fr[7:20]; kw = dict(tips=(-10, 6), wide=(.55, 1.05)); s.cage(cage, .36, .50, .021, **kw, skip={(1, 3)}); s.skin(cage, 1, .36, .50, 6, 1.05, (.30, 1.), (0, .88), .26, 4)
    n = s.spine([(-.07, .36, .78, .17, -74), (-.20, .32, 1.05, .16, -64), (-.48, .24, 1.28, .15, -60), (-.80, .20, 1.30, .13, -60)], 7); s.bones(n, "neck")
    at, M = s.head(grazer(), grazer_jaw(), (-1.16, .14, 1.12), (-.92, -.05, -.45), (-.35, .85, .45), .72, -14, .05)
    for sd in (1, -1):
        p = at((sd * .125, .345, -.27)); s.put(antler(), M / .72 @ (turn((0, 1, 0), 12 * sd) * [sd, 1, 1]) @ turn((0, 0, 1), 20) * .92, p, HORN, 2600, tone=.75)
    s.put(pelvis(), basis((.0, .04, 1), (-1, .16, 0)) * .62, (-.03, .30, -1.18), budget=1500); s.bones(s.spine([(-.06, .22, -1.42, .10, -80), (-.14, .07, -1.62, .08, -80), (-.10, .02, -1.86, .05, -70)], 7), "tail", budget=110)
    s.put(blade(), basis((.75, -.30, .35), (-.2, .25, 1)) * .52, (.24, .74, .56), budget=500)
    s.leg([(.45, .52, .70), (.62, .26, .42), (1.02, .12, .66), (1.40, .06, .50)], ["thigh", "shin", "toe"], 1.0, "hoof"); s.leg([(.40, .10, .78), (.72, .06, .98), (1.10, .04, 1.18), (1.28, .04, .92)], ["thigh", "shin", "toe"], 1.0, "hoof")
    s.leg([(.10, .44, -1.22), (.62, .26, -1.0), (.98, .16, -1.42), (1.42, .05, -1.32)], ["thigh", "shin", "toe"], 1.1, "hoof"); s.leg([(.10, .12, -1.30), (.52, .05, -1.52), (.90, .03, -1.86)], ["thigh", "shin"], 1.1)
    s.litter([(1.15, -.35), (.95, .12), (-.55, -.7)]); s.ball((.18, .4, .1), (.5, .42, 1.0)); return s


def bear():
    """Deepwood: a three-eyed bear on its back. The wood has been growing through it for years."""
    s = Body("bear", 23); fr = s.spine([(.0, .10, -.95, .21, 176), (.04, .06, -.3, .23, 180), (0, .08, .4, .23, 184), (-.03, .16, .85, .21, 188)], 17); s.bones(fr, lambda t: "lumb" if t < .3 else "thor", .8)
    cage = fr[5:16]; s.cage(cage, .52, .56, .032, tips=(-9, -5), gone=.05, snap=.16); s.skin(cage, 1, .52, .56, -5, 1, (.0, .75), (.04, .85), .16, 9); s.skin(cage, -1, .52, .56, -9, 1, (.3, 1.), (.04, .6), .06, 8)
    s.bones(s.spine([(-.04, .19, .92, .20, 188), (-.05, .24, 1.12, .19, 200), (-.02, .24, 1.30, .18, 215)], 4), "neck"); at, M = s.head(hunter(1.28, True), hunter_jaw(1.28), (.10, .2, 1.62), (.45, -.04, .9), (-.42, .9, .12), .80, -24, .05, (6500, 1900))
    s.put(pelvis(), basis((0, -.10, 1), (0, -1, 0)) * .86, (0, .16, -1.12), budget=1500); s.put(blade(), basis((.85, .35, .2), (0, .3, 1)) * .50, (.42, .22, .72), budget=500); s.put(blade(), basis((-.85, .30, .2), (0, .3, 1)) * .50, (-.45, .20, .70), budget=500)
    s.leg([(.66, .34, .76), (1.02, .12, .92), (1.32, .07, 1.20)], ["thigh", "shin"], 1.5, "paw", claws=5, size=1.35); s.leg([(-.68, .30, .72), (-.98, .42, .48), (-1.22, .08, .62)], ["thigh", "shin"], 1.5, "paw", claws=5, size=1.35)
    s.leg([(.28, .22, -1.22), (.62, .46, -1.30), (.95, .08, -1.44)], ["thigh", "shin"], 1.6, "paw", claws=5, size=1.3); s.leg([(-.28, .16, -1.24), (-.72, .10, -1.40), (-.98, .05, -1.78)], ["thigh", "shin"], 1.6, "paw", claws=5, size=1.3)
    for rows in ([(-1.5, -.08, .2, .075), (-.85, .05, .05, .065), (-.52, .42, .02, .055), (-.25, .16, .10, .05), (.25, .14, .18, .045), (.62, .30, .16, .04), (.95, .04, .30, .03), (1.35, -.06, .30, .015)], [(-1.3, -.08, .55, .05), (-.62, .10, .40, .045), (-.52, .62, .30, .035), (-.42, .82, .10, .025), (-.18, .92, .02, .012)], [(-.8, -.05, -.4, .045), (-.35, .06, -.30, .04), (.05, .16, -.42, .035), (.45, .06, -.62, .025), (.9, -.05, -.85, .012)], [(.62, .3, .16, .03), (.60, .62, .24, .02), (.40, .80, .30, .008)]): s.horn(rows, 26, 8, WOOD, .08)
    for i, (p, d, z) in enumerate((((-.56, .34, .06), (-1, .2, .3), .22), ((-.60, .50, .24), (-1, .3, 0), .16), ((-.60, .20, .00), (-1, .1, -.2), .17), ((.10, .19, -.02), (.2, .6, -.6), .15), ((.60, .32, -.35), (1, .2, 0), .15))): s.put(bracket(i % 2), basis(d) * z, p, FUNGUS, 420)
    s.litter([(.8, -.2), (-.9, -.7)], size=.24); s.ball((0, .35, .1), (.52, .42, .85)); return s


def tusk_rows(at, pts, r):
    return [(*at(p), r * w) for p, w in zip(pts, np.linspace(1, .08, len(pts)) ** .7)]


def mammoth():
    """Frostpeaks: a four-tusked giant that knelt down in the snow, its winter coat frozen on one flank."""
    s = Body("mammoth", 31); fr = s.spine([(0, 1.00, -1.75, .30, 4), (0, 1.36, -1.0, .32, 6), (-.02, 1.62, -.1, .34, 7), (-.03, 1.60, .75, .33, 5)], 21); s.bones(fr, lambda t: "lumb" if t < .25 else "thor", .85, budget=360); cage = fr[6:20]
    s.cage(cage, .84, .96, .046, tips=(2, 6), gone=.05, snap=.14, skip={(1, 8), (1, 9)}); s.skin(cage, -1, .84, .96, 2, 1, (.0, .92), (-.0, .95), .34, 12, off=.05, per=6)
    s.skin(cage, 1, .84, .96, 6, 1, (.40, 1.), (0, .7), .16, 15, off=.05, per=6)
    s.bones(s.spine([(-.03, 1.52, .90, .32, 5), (.02, 1.40, 1.15, .30, 0), (.06, 1.24, 1.38, .30, 0)], 5), "neck", budget=300); at, M = s.head(tusker(), None, (.10, .62, 1.95), (.10, .10, 1), (.10, 1, -.1), 1.30, budget=(9000, 0))
    for sd in (1, -1):
        s.horn(tusk_rows(at, [(sd * .125, .0, .30), (sd * .155, -.19, .46), (sd * .28, -.30, .78), (sd * .42, -.27, 1.12), (sd * .40, -.06, 1.40), (sd * .22, .18, 1.44)][:6 if sd > 0 else 4], .095), 26, 12, BONE, .012, .95); s.horn(tusk_rows(at, [(sd * .25, .05, .08), (sd * .30, -.08, .18), (sd * .37, -.20, .36), (sd * .40, -.18, .54)], .048), 10, 8, BONE, 0, .9)
    s.put(pelvis(), basis((0, .45, 1), (0, 1, -.3)) * 1.35, (0, .86, -1.90), budget=2200); s.put(blade(), basis((.05, -.9, .28), (.2, .2, 1)) * 1.0, (.80, 1.02, .82), budget=700); s.put(blade(), basis((-.05, -.9, .28), (-.2, .2, 1)) * 1.0, (-.86, 1.00, .80), budget=700)
    s.leg([(.80, .56, 1.00), (.92, .16, .50), (.98, .10, 1.18)], ["thigh", "shin"], 1.9, None); s.leg([(-.84, .54, .98), (-1.05, .14, .55), (-1.20, .10, 1.15)], ["thigh", "shin"], 1.9, None); s.leg([(.36, .58, -1.90), (.82, .22, -1.35), (.98, .10, -2.0)], ["thigh", "shin"], 2.0, None); s.leg([(-.36, .56, -1.92), (-.92, .16, -1.55), (-1.02, .08, -2.15)], ["thigh", "shin"], 2.0, None)
    for k, (x, f) in enumerate(((.98, 1.32), (-1.22, 1.30), (.98, -2.16), (-1.04, -2.32))): s.litter([(x + dx, f + .05 * dx) for dx in (-.10, 0, .10)], size=.2)
    for i in range(14):                                          # ice hanging off the ribs and the brow
        k = s.rng.integers(1, 13); z = .62 + .38 * np.sin(np.pi * min(k / 13 * 1.15 + .12, 1)); q = s.ribline(cage[k], 1, .84 * z, .96 * z, 6, 22)[s.rng.integers(5, 13)]; ln = s.rng.uniform(.12, .42); s.horn([(*q, .026), (*(q - UP * ln * .5), .015), (*(q - UP * ln), .002)], 6, 6, GLASS)
    s.ball((0, .8, -.4), (.78, .85, 1.45)); s.ball((.1, .55, 1.95), (.42, .6, .55)); return s


def serpent():
    """Sunscar: a horned sand wyrm, surfacing and diving along its own grave."""
    s = Body("serpent", 41); path = [(.10, -.55, -3.7, .10, 0), (-.25, .05, -3.2, .13, 0), (-.45, .42, -2.7, .17, 6), (-.25, .10, -2.1, .20, 12), (.15, -.35, -1.6, .23, 10), (.50, .10, -1.0, .25, 0), (.55, .62, -.4, .27, -8), (.25, .68, .25, .28, -10), (-.20, .42, .85, .27, -4), (-.38, .30, 1.45, .24, 4), (-.12, .42, 1.95, .235, 6), (.12, .44, 2.42, .225, 0)]
    fr = s.spine(path, 62); s.bones(fr, "thor", .55, budget=130, jitter=2.); T = lambda t: .46 + .54 * np.sin(np.pi * min(max(t, 0) * .95 + .06, 1)) ** .7
    keep = [f for f in fr[1:-4]]; n = len(keep)
    for i, f in enumerate(keep):
        q = T(i / (n - 1))
        for sd in (-1, 1):
            if s.rng.random() < .07: continue
            C = s.ribline(f, sd, .44 * q, .40 * q, s.rng.normal() * 4, 13, s.rng.uniform(.4, .7) if s.rng.random() < .10 else .93)
            if C[:, 1].max() > -.02: s.ribbon(C, f[1][:, 2], .021 * (.6 + .5 * q))
    s.skin(fr[28:48], -1, .44, .40, 0, 1, (0, 1), (0, .9), .14, 5, lambda t: 1., .025, 4)
    s.head(serpent_skull(), serpent_jaw(), (.20, .40, 2.86), (.18, -.10, 1), (.10, 1, .10), 1.08, 30, None, (6000, 2200), hinge=(0, .06, -.36), drop=.05); s.litter([(1.0, -.1), (-.9, .9)], "shin", .4); s.ball((.35, .3, -.1), (.42, .45, .8)); s.ball((.2, .35, 2.8), (.3, .4, .5)); return s


def tortoise():
    """Mirefen: an island-backed tortoise, its roof stove in, still reaching for the water."""
    s = Body("tortoise", 53); s.put(shell(), turn((0, 0, 1), 5) @ turn((1, 0, 0), -4) * [1.18, 1.12, 1.18], (0, .03, 0), SHELL, 15000, tone=.5); s.bones(s.spine([(.02, .50, -1.0, .15, 0), (.0, .78, -.3, .16, 0), (0, .78, .4, .16, 0), (0, .50, 1.05, .15, 0)], 13), "tail", budget=170)
    s.bones(s.spine([(0, .46, 1.12, .19, 0), (.06, .30, 1.45, .19, 0), (.18, .24, 1.80, .18, 0), (.30, .22, 2.08, .17, 0)], 7), "neck", budget=260); s.head(beaked(), None, (.44, .06, 2.45), (.35, -.08, 1), (-.12, 1, 0), .70, budget=(5500, 0), sink=.03)
    for sd in (1, -1):
        s.leg([(sd * .72, .28, .78), (sd * 1.14, .20, 1.02), (sd * 1.48, .06, 1.30 + .1 * sd)], ["thigh", "shin"], 1.6, "paw", claws=5, size=1.3); s.leg([(sd * .70, .24, -.80), (sd * 1.10, .15, -1.05), (sd * 1.32, .05, -1.42)], ["thigh", "shin"], 1.6, "paw", claws=4, size=1.2)
    s.bones(s.spine([(0, .28, -1.25, .12, 0), (-.08, .08, -1.6, .10, 0), (-.28, .03, -2.0, .05, 0)], 8), "tail", budget=110)
    for i, (x, f, r) in enumerate(((1.42, .10, 30), (1.25, .48, 100), (1.52, -.35, 200))):          # scutes that came away
        G = A([[(x + (a - 4) * .045 * np.cos(r) - (b - 4) * .045 * np.sin(r), .035 + .030 * np.cos((a - 4) * .3) * np.cos((b - 4) * .3), f + (a - 4) * .045 * np.sin(r) + (b - 4) * .045 * np.cos(r)) for b in range(9)] for a in range(9)]); K = A([[.9 - np.hypot(a - 4, b - 4) / 4.4 + .12 * np.sin(6 * np.arctan2(b - 4, a - 4)) for b in range(9)] for a in range(9)]); s.sheet(G, K, SHELL, .014, .8)
    for i, (p, d, z) in enumerate((((-.72, .60, .42), (-.7, .3, .5), .19), ((-.93, .36, .22), (-1, .2, .2), .15), ((-.52, .62, -.72), (-.3, .4, -.8), .16))): s.put(bracket(i % 2), basis(d) * z, p, FUNGUS, 360)
    s.ball((0, .42, 0), (.95, .5, 1.2)); return s


def drake():
    """Ashen Reach: a drake that came down burning, wings still half open."""
    s = Body("drake", 61); fr = s.spine([(.05, .42, -1.0, .17, 10), (.0, .56, -.4, .19, 6), (0, .66, .2, .20, 0), (0, .60, .75, .19, -4)], 17); s.bones(fr, "thor", .95); s.cage(fr[4:16], .36, .42, .022, tips=(4, 12), gone=.08, snap=.2)
    s.bones(s.spine([(0, .58, .82, .18, -4), (.10, .52, 1.10, .17, 0), (.34, .30, 1.42, .16, 10), (.68, .16, 1.62, .15, 14), (1.02, .16, 1.88, .14, 6)], 12), "neck", 1., budget=190); at, M = s.head(drake_skull(), drake_jaw(), (1.24, .1, 2.24), (.50, -.03, 1), (.18, 1, -.05), .86, 16, .035, (6500, 2200), hinge=(0, .08, -.34), drop=.055)
    for sd in (1, -1):
        s.horn([(*at((sd * .10, .29, -.24)), .046), (*at((sd * .19, .38, -.38)), .040), (*at((sd * .27, .40, -.60)), .030), (*at((sd * .28, .52, -.78)), .004)], 18, 9, HORN, .07); s.horn([(*at((sd * .13, .22, -.32)), .028), (*at((sd * .23, .22, -.46)), .02), (*at((sd * .30, .26, -.60)), .003)], 10, 7, HORN, .06)
    s.bones(s.spine([(.05, .38, -1.10, .16, 10), (-.05, .16, -1.55, .14, 8), (-.45, .07, -2.05, .11, 4), (-1.0, .05, -2.35, .08, 0), (-1.55, .03, -2.30, .05, 0), (-1.85, .02, -2.05, .03, 0)], 24), "thor", .7, budget=100); s.put(pelvis(), basis((0, .2, 1), (.15, 1, 0)) * .60, (.05, .36, -1.10), budget=1300)
    s.leg([(.18, .30, -1.18), (.62, .34, -.85), (.80, .10, -1.30), (1.02, .05, -1.05)], ["thigh", "shin", "toe"], 1.25, "paw", claws=3, size=1.4); s.leg([(-.18, .26, -1.18), (-.60, .14, -.95), (-.86, .06, -1.40)], ["thigh", "shin"], 1.25, "paw", claws=3, size=1.4)
    for sd, lift, hold in ((1, .55, .02), (-1, 0., .16)):
        sh, el, wr = A((sd * .24, .52, .62)), A((sd * .78, .66 + lift * .5, .20)), A((sd * 1.28, .34 + lift, .82)); s.put(blade(), basis((sd * .7, -.1, .3), (0, .3, 1)) * .4, (sd * .14, .60, .50), budget=400); s.bone(sh, el, "thigh", 1.15); s.bone(el, wr, "shin", 1.05)
        tips = [A((sd * 2.35, .04 + lift * .8, .95)), A((sd * 2.40, .03 + lift * .35, .05)), A((sd * 1.95, .03, -.75)), A((sd * 1.25, .03, -1.0))]; F = []
        for i, t in enumerate(tips):
            m = (wr + t) / 2 + UP * (.16 + .06 * i + lift * .1); snap_ = sd > 0 and i == 1; rows = [(*wr, .024), (*m, .015), (*t, .005)]; F.append([wr, m, t]); s.horn(rows[:2] if snap_ else rows, 14, 7, BONE)
        F.append([el, (el + (sd * .55, .0, -.55)) / 2 + (0, .02, 0), A((sd * .42, .10, -.75))]); s.horn([(*wr, .024), (*(wr + (0, .07, .10)), .018), (*(wr + (0, .05, .20)), .003)], 6, 6, HORN)
        for i in range(4): s.web(F[i], F[i + 1] if i < 3 else [wr, el, F[4][2]], hold - (.25 if i == 1 else 0), 70 + i + (9 if sd < 0 else 0), .07, .35)
    s.litter([(.7, .9), (-.6, 1.2)]); s.ball((0, .35, .1), (.38, .42, .95)); s.ball((1.2, .2, 2.2), (.3, .3, .5), 27); return s


def mantis():
    """Shimmerglass: a glassblade mantis, hollow as a lantern, crystal seeding in the empty shell."""
    s = Body("mantis", 71); s.put(husk("belly"), basis((-.18, .10, 1), (.35, 1, 0)) * 1.75, (.10, .30, -.85), SHELL, 6500, tone=.55); s.put(husk("chest"), basis((.06, .22, 1), (.15, 1, 0)) * 1.45, (.02, .50, .62), SHELL, 2400, tone=.65); s.put(husk("head"), basis((.35, -.55, 1), (.5, .7, .5)) * .95, (.30, .52, 1.55), SHELL, 3600, tone=.75)
    def limb(pts, r):
        for i, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
            a, b = A(a), A(b); q = r * (1 - .28 * i)
            s.horn([(*a, q * 1.35), (*(a * .85 + b * .15), q), (*((a + b) / 2 + (0, .02, 0)), q * .9), (*(a * .12 + b * .88), q * .75), (*b, q * 1.1)], 12, 7, SHELL)
    for pts, r in (([(.16, .42, .10), (.75, 1.10, .28), (1.25, .30, .55), (1.42, .02, .78)], .050), ([(.16, .40, -.12), (.80, 1.00, -.42), (1.35, .22, -.85), (1.46, .02, -1.15)], .050), ([(-.12, .42, .10), (-.70, .92, .35), (-1.20, .14, .30), (-1.45, .02, .50)], .050), ([(-.12, .38, -.14), (-.62, .30, -.60), (-1.18, .05, -.95), (-1.40, .02, -1.30)], .050)): limb(pts, r)
    for sd, a, b, c in ((1, (.12, .60, 1.12), (.70, .92, 1.45), (.72, .10, 1.95)), (-1, (-.06, .58, 1.12), (-.62, .30, 1.42), (-1.02, .05, 2.05))):
        a, b, c = A(a), A(b), A(c); s.horn([(*a, .05), (*((a + b) / 2), .075), (*b, .05)], 10, 8, SHELL); d = c - b; bow = unit(np.cross(d, (0, 0, 1) if sd > 0 else (0, 1, 0))) * .14 * sd
        s.horn([(*b, .055), (*(b + d * .3 + bow), .085), (*(b + d * .7 + bow), .065), (*c, .004)], 18, 8, SHELL, 0, .85, .38)
        for k in range(7):
            q = b + d * (.14 + .10 * k) + bow * (.6 + .4 * np.sin(k * .6)); s.horn([(*q, .020), (*(q - bow * .9), .003)], 4, 5, SHELL)
    for sd, sdd in ((1, 3), (-1, 4)):                                  # what is left of the wings
        a = [A((sd * .05, .60, .02)), A((sd * .52, .62, -.85)), A((sd * .85, .12, -1.80))]; b = [A((sd * .02, .58, -.06)), A((sd * .24, .66, -.95)), A((sd * .30, .10, -2.05))]
        s.web(a, b, .20, sdd, -.03, .9, SHELL); [s.horn([(*p, r) for p, r in zip(q, (.016, .010, .003))], 12, 5, SHELL) for q in (a, b)]
    for p, z, sd in (((.18, .38, -.95), .52, 1), ((.05, .36, -.55), .38, 2), ((.02, .55, .62), .26, 3), ((-.62, -.02, -.2), .30, 4), ((.62, -.02, -1.2), .36, 5)): s.put(crystal_spray(sd), np.eye(3) * z, p, GLASS, 0)
    s.ball((.08, .3, -.7), (.42, .35, .95)); return s


def ox():
    """Highlands: a calf with two heads grew up after all. Somebody's spears are still in it."""
    s = Body("ox", 83); fr = s.spine([(.05, .40, -1.25, .22, 74), (0, .44, -.55, .23, 72), (0, .46, .25, .24, 70), (.04, .44, .75, .24, 66)], 19); s.bones(fr, lambda t: "lumb" if t < .32 else "thor", 1.55, budget=260); cage = fr[6:18]; s.cage(cage, .46, .58, .034, tips=(6, -10), wide=(1.05, .5), gone=.04, snap=.10); s.skin(cage, -1, .46, .58, 6, 1.05, (.0, .72), (0, .9), .26, 21, off=.035)
    for (pts, at, fwd, up) in (([(.05, .44, .84, .23, 66), (.22, .40, 1.12, .21, 50), (.52, .27, 1.32, .20, 30)], (.80, .20, 1.54), (.88, -.06, .62), (-.28, .95, .1)), ([(.02, .44, .84, .23, 66), (-.12, .34, 1.18, .21, 50), (-.26, .24, 1.50, .20, 70)], (-.40, .20, 1.86), (-.42, -.02, 1.0), (.75, .62, .15))):
        s.bones(s.spine(pts, 5), "neck", budget=260); q, M = s.head(grazer(1.35), grazer_jaw(1.35) if up[0] < 0 else None, at, fwd, up, .72, -9, .04, (5500, 1500))
        for sd in (1, -1): s.horn([(*q((sd * .13, .325, -.27)), .062), (*q((sd * .34, .37, -.31)), .056), (*q((sd * .62, .36, -.20)), .044), (*q((sd * .80, .50, .0)), .026), (*q((sd * .78, .72, .10)), .004)], 24, 11, HORN, .035)
    s.put(pelvis(), basis((0, .02, 1), (1, .3, 0)) * .82, (.04, .36, -1.42), budget=1600); s.bones(s.spine([(.06, .28, -1.75, .12, 74), (.12, .08, -2.05, .09, 70), (.05, .02, -2.40, .05, 60)], 8), "tail", budget=110); s.put(blade(), basis((-.75, -.30, .35), (.2, .25, 1)) * .62, (-.28, .86, .58), budget=500)
    s.leg([(-.52, .60, .74), (-.74, .30, .44), (-1.16, .13, .66), (-1.50, .06, .42)], ["thigh", "shin", "toe"], 1.5, "hoof", size=1.3); s.leg([(-.46, .12, .82), (-.86, .08, 1.02), (-1.26, .05, 1.20), (-1.55, .04, 1.02)], ["thigh", "shin", "toe"], 1.5, "hoof", size=1.3); s.leg([(-.12, .52, -1.48), (-.72, .30, -1.18), (-1.12, .15, -1.62), (-1.52, .06, -1.52)], ["thigh", "shin", "toe"], 1.6, "hoof", size=1.3); s.leg([(-.12, .14, -1.55), (-.62, .07, -1.78), (-1.02, .04, -2.12)], ["thigh", "shin"], 1.6)
    s.shaft((.62, 1.95, -.35), (-.14, .50, -.05), .019, .05); s.shaft((-.95, 1.42, .55), (-.22, .55, .35), .018, .05); s.shaft((1.30, .03, -.6), (.75, .05, .35), .018, .05); s.litter([(-1.0, -.3), (.6, -.9)], size=.24); s.ball((-.2, .42, -.1), (.55, .46, 1.1)); return s


def hound():
    """Anywhere: a hunting beast curled up where it stopped, skin dried on like a drum."""
    s = Body("hound", 97); fr = s.spine([(-.48, .20, -.62, .115, -50), (-.62, .30, -.15, .12, -52), (-.50, .36, .30, .125, -52), (-.18, .36, .62, .125, -48)], 17); s.bones(fr, lambda t: "lumb" if t < .35 else "thor", 1.05, budget=170); cage = fr[6:16]; s.cage(cage, .24, .30, .016, tips=(-4, 4), wide=(.7, 1.), gone=.03, snap=.08); s.skin(cage, 1, .24, .30, 4, 1., (.0, 1.), (0, .92), .30, 31, off=.018)
    s.bones(s.spine([(-.12, .35, .66, .12, -46), (.12, .28, .76, .115, -30), (.34, .18, .74, .11, -10)], 5), "neck", budget=200); s.head(hunter(.86), hunter_jaw(.86), (.60, .1, .52), (.62, -.05, -.62), (.12, 1, .06), .52, -10, .02, (5000, 1400)); s.put(pelvis(), basis((-.12, .1, 1), (-.7, .75, 0)) * .42, (-.42, .20, -.74), budget=1000)
    s.leg([(-.12, .26, .42), (.10, .13, .24), (.36, .06, .20)], ["thigh", "shin"], .95, "paw", size=.9); s.leg([(-.16, .20, .70), (.02, .08, 1.0), (.34, .04, 1.08)], ["thigh", "shin"], .95, "paw", size=.9); s.leg([(-.30, .26, -.78), (.05, .24, -.50), (.10, .08, -.92), (.32, .04, -.80)], ["thigh", "shin", "toe"], .95, "paw", size=.9); s.leg([(-.36, .10, -.82), (-.06, .06, -1.08), (.34, .04, -1.10)], ["thigh", "shin"], .95, "paw", size=.9)
    s.bones(s.spine([(-.40, .14, -.92, .08, -50), (-.62, .04, -1.15, .07, -40), (-1.0, .03, -1.05, .05, -20), (-1.18, .02, -.70, .03, 0)], 15), "tail", budget=80); s.shaft((-.95, .92, .10), (-.42, .32, .22), .011, 0); s.shaft((-.70, 1.0, .62), (-.30, .34, .40), .011, 0); s.ball((-.45, .25, .1), (.3, .28, .5)); return s


def giant(skull):
    """Sunscar: something the size of a hill, a tenth its size here. Its ribs still stand out of the sand."""
    s = Body("giant", 101 + skull); s.scale = 10.
    if not skull:
        fr = s.spine([(-.05, -.12, -1.5, .16, 0), (.02, .20, -.9, .19, 4), (.05, .44, -.2, .21, 6), (.0, .42, .45, .20, 3), (-.08, .16, 1.05, .17, 0), (-.12, -.12, 1.45, .14, 0)], 21); s.bones(fr, "thor", .8, budget=420); s.cage(fr[3:17], .52, .50, .034, tips=(3, 8), gone=.14, snap=.22, jitter=5.)
        for x, f, y in ((.72, .35, .6), (-.78, -.35, 2.2)): s.bone((x - .18 * np.cos(y), .02, f - .18 * np.sin(y)), (x + .18 * np.cos(y), .03, f + .18 * np.sin(y)), "thigh", .8)
    else:
        fr = s.spine([(-.10, -.16, -1.55, .15, 0), (-.16, .14, -1.05, .18, -6), (-.10, .26, -.55, .19, -10), (.0, .24, -.12, .18, -6), (.05, .20, .16, .17, 0)], 15); s.bones(fr, "thor", .8, budget=420); s.cage(fr[2:9], .44, .42, .032, tips=(-4, 6), gone=.12, snap=.25, jitter=5.)
        at, M = s.head(drake_skull(), drake_jaw(), (.14, .13, .62), (.18, .12, 1), (.22, 1, -.1), .98, 24, None, (9000, 3200), hinge=(0, .08, -.34), drop=.05)
        for sd in (1, -1): s.horn([(*at((sd * .10, .29, -.24)), .060), (*at((sd * .24, .40, -.36)), .052), (*at((sd * .40, .40, -.30)), .040), (*at((sd * .50, .30, -.12)), .024), (*at((sd * .50, .26, .06)), .004)], 24, 11, HORN, .06)
        s.bones(s.spine([(.55, .0, -.5, .16, 40), (.60, .0, -.38, .16, 60)], 2), "lumb", budget=420)
    return s


ALL = {"giant_spine": lambda: giant(0), "giant_skull": lambda: giant(1), "elk": elk, "bear": bear, "mammoth": mammoth, "serpent": serpent, "tortoise": tortoise, "drake": drake, "mantis": mantis, "ox": ox, "hound": hound}

if __name__ == "__main__":
    out, want = sys.argv[1], sys.argv[2:] or list(ALL)
    for n in want:
        b = ALL[n](); head, blob = [], []
        for P, N, I, C, mat, tone, budget in b.items:
            P, N, I = P * [1, 1, -1] * b.scale, N * [1, 1, -1], np.asarray(I); p, q, r = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
            g = np.einsum('ij,ij->i', np.cross(q - p, r - p), N[I[:, 0]] + N[I[:, 1]] + N[I[:, 2]]); I = np.where((g > 0)[:, None], I[:, ::-1], I)
            blob += [np.asarray(x, '<f4').tobytes() for x in (P, N, C)] + [np.asarray(I, '<i4').tobytes()]; head.append([len(P), len(I), mat, round(float(tone), 3), int(budget * (1.8 if budget < 700 else 1.25))])
        Q = np.concatenate([i[0] for i in b.items]); j = json.dumps({"name": n, "pieces": head, "solid": b.solid}).encode(); open(f"{out}/{n}.bin", 'wb').write(len(j).to_bytes(4, 'little') + j + b''.join(blob)); print(n, len(head), "pieces", Q.min(0).round(2), Q.max(0).round(2), flush=True)
