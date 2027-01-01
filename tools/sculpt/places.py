"""Sculpts for the hand-made places beyond the mountains (scripts/beyond/places/).
Same soft volumes and output as monuments.py, into models/beyond/place_<name>.res.

  bash tools/sculpt/bake_monuments.sh --places [names]

x right, y up, f forward (the game's -Z).
"""
import sys
import monuments
from monuments import *
from feast import Rod


def grid(ax): return np.meshgrid(*ax, indexing='ij')
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def cracks(ax, f, seed, w=.05): return np.clip(w - np.abs(noise(ax, f, seed, 3)), 0, w)


def path(add, pts, k, n=5):
    """A round limb along a curve: rows of x, y, f, radius."""
    q = spline(pts, (len(pts) - 1) * n + 1)
    for a, b in zip(q[:-1], q[1:]): add(Rod(a[:3], b[:3], max(a[3], .004), max(b[3], .004)), k)


# --- the Leafmother: a woman the wood has grown into. Head: one unit = half its height ---

def mother_head():
    a = Animal("head"); add = lambda s, k=.06, cut=False: a.add("b", s, k, cut=cut)
    add(Ball((0, .34, -.12), (.70, .80, .82)), .1); add(Ball((0, -.22, .16), (.545, .66, .60)), .2); add(Ball((0, -.70, .44), (.165, .15, .16)), .16)   # skull, face, chin
    add(L([(0, -.42, -.16, .34, .34, .34), (0, -1.05, -.22, .30, .33, .31), (0, -1.6, -.24, .26, .30, .28)]), .14)                     # neck
    add(Ball((.335, -.06, .50), (.20, .15, .19)), .14)                                                                                # cheekbone
    add(L([(.05, .375, .775, .05, .045, .05), (.22, .390, .74, .07, .05, .055), (.41, .315, .61, .06, .045, .05), (.55, .19, .43, .03, .03, .03)]), .07)   # brow
    add(Ball((.27, .13, .80), (.19, .125, .16)), .05, True); add(Ball((.265, .12, .600), (.150, .118, .125)), .015)                      # the eye, closed
    lash = [(.125, .115, .735), (.19, .072, .755), (.27, .055, .755), (.35, .072, .725), (.415, .125, .665)]
    for p, q in zip(lash[:-1], lash[1:]): add(Rod(p, q, .024), .012, True)
    for p, q in zip(lash[:-1], lash[1:]): add(Rod(A(p) - A([0, .022, -.004]), A(q) - A([0, .022, -.004]), .013), .012)
    add(L([(0, .33, .76, .055, .05, .05), (0, .14, .83, .055, .055, .06), (0, -.03, .915, .070, .065, .075), (0, -.10, .92, .080, .05, .07), (0, -.145, .83, .07, .03, .05)]), .05)   # nose
    add(Ball((.075, -.105, .84), (.045, .042, .06)), .03); add(Ball((.040, -.150, .87), (.022, .018, .03)), .01, True)
    add(L([(0, -.315, .795, .055, .034, .034), (.045, -.300, .79, .05, .034, .03), (.13, -.325, .745, .045, .025, .02), (.205, -.355, .665, .015, .01, .01)]), .02)       # lips
    add(L([(0, -.415, .785, .08, .045, .04), (.10, -.405, .75, .06, .036, .03), (.20, -.36, .665, .015, .01, .01)]), .02)
    add(L([(0, -.362, .85, .06, .022, .05), (.11, -.355, .80, .05, .020, .05), (.225, -.345, .69, .025, .014, .03)]), .012, True)
    add(Ball((0, -.225, .86), (.022, .055, .02)), .03, True)                                                                         # the dip under the nose
    for k in range(11):                                                                                                               # her hair is roots, drawn back from the brow
        th = np.radians(26 + k * 14.5); s, c = np.sin(th), np.cos(th); r = .085 + .025 * (k % 3); e = .16 * ((k * 5) % 4)
        path(add, [(s * .20, 1.05, c * .30 - .12, r * .8), (s * .56, .90 - .06 * c, c * .74 - .10, r), (s * .74, .44, c * .84 - .12, r), (s * (.76 + .05 * (k % 2)), -.10, c * .82 - .14, r * .95),
                   (s * .70, -.65 - e * .3, c * .74 - .16, r * .85), (s * (.78 + .10 * (k % 2)), -1.2 - e, c * .80 - .14, r * .55), (s * .86, -1.55 - e * .5, c * .92 - .1, .02)], .035)
    for k in range(4):                                                                                                                # and one comes loose across her temple
        path(add, [(.10 + k * .15, 1.02 - k * .03, .30 - k * .10, .05), (.22 + k * .13, .80 - k * .02, .62 - k * .13, .055), (.47 + k * .06, .50, .60 - k * .16, .05), (.63 + k * .02, .05, .42 - k * .12, .04)], .03)
    for k in range(7):                                                                                                                # stumps where the crown goes on growing
        th = np.radians(10 + k * 27); s, c = np.sin(th), np.cos(th)
        path(add, [(s * .40, .92, c * .45 - .14, .15), (s * .58, 1.28, c * .62 - .16, .12), (s * .80, 1.62 + .08 * (k % 2), c * .84 - .18, .085)], .07)
    def relief(ax, F):
        X, Y, Z = grid(ax); face = ss(.42, .62, Z) * ss(.62, .48, np.abs(X)) * ss(.72, .55, Y)
        n = noise(ax, 1.6, 90, 3)
        grain = np.sin((Y * 7.0 + n * 3.2) * 5.5 + X * 9 * n) * .008                                                                  # the lines run round her like growth rings
        bark = (np.abs(np.sin(np.arctan2(X, Z + .12) * 19 + n * 5 + Y * 1.5)) ** .6 - .6) * .030
        return grain * (.35 + .4 * face) + bark * (1 - face) + cracks(ax, 1.4, 91, .035) * .5 * (1 - .75 * face) + noise(ax, 7, 92, 2) * .006
    return mesh(a, .0165, (-.02, -1.75, -1.25), (1.35, 1.85, 1.15), relief, True, soft=.6)


def mother_body():
    """Shoulders, breast and lap, going over into roots; the arms come forward and down. One unit = her head's half height x 2.4."""
    a = Animal("body"); add = lambda s, k=.10, cut=False: a.add("b", s, k, cut=cut)
    add(L([(0, 3.10, -.22, .17, .16, .16), (0, 2.80, -.24, .24, .18, .20), (0, 2.55, -.24, .52, .24, .26), (0, 2.15, -.22, .56, .36, .36), (0, 1.65, -.20, .44, .34, .33), (0, 1.15, -.22, .56, .44, .42), (0, .55, -.25, .92, .75, .70), (0, -.2, -.25, 1.35, 1.10, 1.0)]), .12)
    path(add, [(.42, 2.62, -.22, .17), (.66, 2.50, -.20, .175), (.86, 2.10, -.10, .145), (1.00, 1.62, .10, .125), (1.02, 1.32, .30, .135), (.92, 1.02, .62, .115), (.74, .72, .95, .095), (.56, .48, 1.26, .080), (.47, .36, 1.45, .085)], .07)      # arm
    rng = np.random.default_rng(5)
    for k in range(15):                                                                                                              # roots off her hips, some over the arms' foot
        th = np.radians(4 + k * 12.2 + rng.uniform(-3, 3)); s, c = np.sin(th), np.cos(th); R = rng.uniform(1.7, 2.35); r = rng.uniform(.11, .21); w = rng.uniform(-.2, .2)
        path(add, [(s * .30, 1.55 - .3 * (k % 2), c * .26 - .22, r * .6), (s * .58, .95, c * .50 - .22, r), (s * .98, .46, c * .92 - .22, r * 1.1), (s * 1.42 + c * w, .16 + .10 * (k % 3), c * 1.36 - .22 - s * w, r * .85), (s * R + c * w * 1.8, -.12, c * R - .22 - s * w * 1.8, r * .35)], .09)
    for k in range(9):                                                                                                               # and hair-roots down her back and over the shoulder
        th = np.radians(70 + k * 13.5); s, c = np.sin(th), np.cos(th)
        path(add, [(s * .20, 3.05, c * .2 - .26, .05), (s * .36, 2.62, c * .28 - .26, .065), (s * .60, 2.10, c * .40 - .24, .06), (s * .58, 1.55, c * .46 - .24, .055), (s * .74, .95 - .1 * (k % 3), c * .62 - .24, .03)], .04)
    for k in range(15):                                                                                                              # her hair goes on down as roots: round the neck, over shoulder and breast
        th = np.radians(3 + k * 12.4 + rng.uniform(-3, 3)); s, c = np.sin(th), np.cos(th); w = rng.uniform(-.07, .07); r = rng.uniform(.046, .078); end = rng.uniform(.0, .55)
        path(add, [(s * .175, 3.50, c * .175 + .16, r * .8), (s * .20, 3.24, c * .20 + .05, r * 1.1), (s * .235, 2.98, c * .215 - .10, r * 1.2), (s * .43 + w * .4, 2.70, c * .27 - .22, r * 1.15), (s * .565 + w, 2.24, c * .385 - .22, r), (s * .47 + w * 1.6, 1.74 - end * .3, c * .37 - .20, r * .8), (s * .56 + w * 2, 1.30 - end, c * (.45 + end * .3) - .21, r * .4)], .014)
    for k in range(4):                                                                                                                # and some wind on down the arms
        t = k * 1.57
        path(add, [(.40 + .02 * k, 2.80 - .03 * k, -.24 + .10 * np.cos(t), .060)] + [(x + q * 1.02 * np.cos(t + j * .75) * .7, y + q * 1.02 * np.cos(t + j * .75) * .45, f + q * 1.04 * np.sin(t + j * .75), .058 - .005 * j) for j, (x, y, f, q) in enumerate([(.66, 2.50, -.20, .175), (.86, 2.10, -.10, .145), (1.00, 1.62, .10, .125), (1.02, 1.32, .30, .135), (.92, 1.02, .62, .115), (.74, .72, .95, .095)])], .014)
    def relief(ax, F):
        X, Y, Z = grid(ax); th = np.arctan2(X, Z + .22); n = noise(ax, 1.5, 95, 3)
        bark = (np.abs(np.sin(th * 15 + n * 4 + Y * 1.2)) ** .6 - .62) * .055 * (.42 + .58 * ss(2.4, 1.1, Y))
        return bark + np.sin((Y * 5 + n * 3) * 6) * .008 + cracks(ax, 1.5, 96, .035) * .6 + noise(ax, 6, 97, 2) * .012
    return mesh(a, .025, (-.03, -.22, -2.5), (2.5, 3.72, 2.2), relief, True, soft=.6)


def mother_hand():
    """A right hand held out, palm up (toward y), fingers forward and a little curled."""
    a = Animal("hand"); add = lambda s, k=.04, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    path(add, [(.02, .05, -1.5, .235), (.01, .02, -.95, .20), (0, 0, -.55, .215)], .06)
    add(Ball((0, -.02, -.05), (.43, .15, .52)), .08); add(Ball((-.26, .05, -.22), (.17, .13, .30)), .08); add(Ball((.27, .05, -.20), (.13, .12, .32)), .08); add(Ball((0, .05, .30), (.36, .08, .12)), .06)
    add(Ball((0, .17, -.02), (.21, .09, .27)), .10, True)
    for x, z, ln, r, cu in ((-.32, .33, .80, .098, .62), (-.11, .43, .98, .104, .50), (.12, .42, .93, .100, .56), (.33, .28, .72, .086, .74)):
        p = A([x, -.02, z]); ang = -.10; rows = [(*p, r * 1.08)]
        for j, seg in enumerate((.42, .32, .26)):
            for t in (.5, 1.):
                ang += cu * .5 * (.55 if j == 0 else 1.0); p = p + A([x * .10, np.sin(ang), np.cos(ang)]) * ln * seg * .5
                rows.append((*p, r * (1.03 if t == 1. else .88) * (1 - .12 * j)))
        rows.append((*(p + A([0, np.sin(ang), np.cos(ang)]) * .03), r * .45)); path(add, rows, .028, 3)
    path(add, [(-.30, .02, -.32, .13), (-.52, .10, -.06, .125), (-.60, .21, .20, .105), (-.56, .33, .42, .085), (-.51, .39, .52, .045)], .05)
    for k in range(4): path(add, [(-.2 + .14 * k, -.13, -1.3, .03), (-.18 + .12 * k, -.17, -.5, .035), (-.24 + .16 * k, -.16, .1, .02)], .03)         # tendons, like roots
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 2, 99, 3)
        return np.sin((Z * 6 + n * 2.5) * 6) * .006 + cracks(ax, 2.2, 98, .035) * .35 + (np.abs(np.sin(np.arctan2(X, Y) * 9 + n * 4)) ** .6 - .6) * .02 * ss(-.4, -1.0, Z) + noise(ax, 8, 94, 2) * .005
    return mesh(a, .0165, (-.85, -.40, -1.4), (.62, .95, 1.55), relief, soft=.6)


# --- the Listening Bowl: an ear, taller than a house. One unit = half its height ----------

def ear(seed):
    """A left ear standing in the ground, opening forward, its lobe half buried."""
    a = Animal("ear"); add = lambda s, k=.06, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    add(Ball((-.03, .12, -.10), (.58, .90, .17)), .1); add(Ball((.18, -.45, -.12), (.38, .55, .20)), .14)                                # the shell and what it grows from
    add(Ball((.06, .06, .16), (.40, .70, .20)), .10, True)                                                                           # hollowed
    path(add, [(.20, .06, .06, .06), (.34, .22, .16, .085), (.42, .56, .16, .10), (.22, .92, .12, .115), (-.14, .98, .10, .115), (-.44, .74, .10, .110), (-.56, .34, .10, .105), (-.55, -.06, .10, .10), (-.42, -.40, .10, .095), (-.22, -.66, .08, .10)], .05, 7)        # helix
    path(add, [(.12, .52, .10, .05), (-.10, .60, .11, .070), (-.28, .36, .13, .085), (-.33, .02, .14, .090), (-.24, -.26, .14, .095), (-.06, -.42, .13, .085)], .05, 7)      # antihelix
    path(add, [(.24, .66, .08, .04), (.04, .56, .10, .06), (-.14, .46, .12, .07)], .05)
    path(add, [(.36, .02, .10, .08), (.27, -.12, .20, .10), (.27, -.24, .16, .08)], .05); add(Ball((-.10, -.36, .16), (.10, .08, .09)), .04)     # tragus and its opposite
    add(Ball((-.02, -.76, .04), (.26, .27, .125)), .07)                                                                              # lobe
    add(Ball((.10, -.10, .02), (.135, .17, .30)), .05, True); add(Rod((.12, -.12, .05), (.20, -.10, -.35), .10, .085), .03, True)       # and the way in
    add(L([(.12, -.70, -.12, .42, .20, .22), (.12, -1.05, -.12, .62, .34, .36), (.10, -1.35, -.10, .85, .55, .55)]), .16)
    def relief(ax, F):
        n = noise(ax, 1.8, seed, 3)
        return noise(ax, 1.0, seed + 1, 2, (.35, 5, .35)) * .014 + wear(ax, seed + 2, .06, .010) + cracks(ax, 1.4, seed + 3, .04) * .5 + n * .012
    return mesh(a, .0165, (-.95, -1.25, -.72), (1.05, 1.18, .55), relief, soft=.6)


# --- the Singing Stacks: sea stone, bored through by the wind. One unit = a third of its height ---

def stack(seed):
    rng = np.random.default_rng(seed); a = Animal("stack"); add = lambda s, k=.12, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    lean = rng.uniform(-.16, .16, 2); rows = []
    for y, w in ((-.3, .80), (0, .66), (.35, .46), (.8, .37), (1.3, .43), (1.8, .47), (2.3, .40), (2.7, .30), (2.95, .14)):
        rows.append((lean[0] * y * y * .5, y, lean[1] * y * y * .5, w * rng.uniform(.9, 1.12), w * rng.uniform(.85, 1.1), w * rng.uniform(.85, 1.1)))
    add(L(rows), .1)
    at = lambda y: (lean[0] * y * y * .5, lean[1] * y * y * .5)
    for i, (y, r, t) in enumerate(((1.02, .15, 0.), (1.72, .215, .5), (2.28, .115, -.6), (1.42, .085, 1.9), (.62, .075, 1.2))):               # the mouths, each right through
        x, z = at(y); d = A([np.sin(t), .10, np.cos(t)])
        add(Rod(A([x, y, z]) - d * .9, A([x, y, z]) + d * .9, r * .82, r * 1.0), .05, True)
        for s in (-1, 1): add(Ball(A([x, y, z]) + d * .47 * s, (r * 1.5, r * 1.5, r * 1.5)), .10, True)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 1.0, seed, 3); w = noise(ax, .9, seed + 1, 2, (.3, 1, .3))
        beds = np.sin((Y + w * .10) * 21) * .020 + np.sin((Y + w * .12) * 47 + 1) * .009                                               # worn into its layers
        th = np.arctan2(X, Z)
        flute = (np.abs(np.sin(th * 3.5 + n * 2.2)) ** .7 - .6) * .05 * ss(.1, 1.2, Y)
        return beds * (1 + .6 * n) + flute + n * .035 + cracks(ax, .9, seed + 2, .04) * .8 + noise(ax, 5, seed + 3, 3) * .014
    return mesh(a, .026, (-1.05, -.28, -1.05), (1.05, 3.1, 1.05), relief, soft=.6)


# --- the Mill of Masks. One unit = half a mask's height ---------------------------------

def mask(kind):
    """Carved from one board, hollow behind; laughing, weeping, or nothing at all."""
    a = Animal("mask"); add = lambda s, k=.05, cut=False: a.add("b", s, k, cut=cut)
    long = {"laugh": 0., "weep": .22, "blank": .06}[kind]
    add(Ball((0, .10, -.10), (.70, .88, .52)), .08); add(Ball((0, -.45 - long, -.02), (.46, .52, .40)), .20)
    add(Ball((0, .05, -.36), (.62, .86, .54)), .05, True); add(Ball((0, -.45 - long, -.26), (.38, .46, .38)), .1, True)
    if kind == "laugh":
        add(L([(.06, .42, .36, .07, .07, .07), (.26, .56, .30, .09, .07, .07), (.50, .44, .16, .06, .05, .05)]), .06)
        add(L([(.12, .22, .40, .03, .04, .04), (.28, .33, .36, .05, .055, .055), (.46, .22, .24, .03, .035, .035)]), .03, True); add(Rod((.28, .30, -.3), (.28, .30, .5), .055), .03, True)
        add(L([(0, .30, .40, .08, .07, .08), (0, .0, .52, .11, .09, .11), (0, -.12, .50, .14, .08, .10)]), .06)
        add(Ball((.40, -.10, .27), (.20, .17, .13)), .10)
        add(L([(0, -.58, .40, .12, .10, .16), (.20, -.48, .36, .12, .10, .14), (.42, -.22, .20, .05, .04, .05)]), .04, True)
        for x in (.07, .20, .32): add(Ball((x, -.40 + x * .35, .30 - x * .25), (.055, .06, .04)), .012)
    elif kind == "weep":
        add(L([(.06, .58, .32, .07, .06, .06), (.26, .46, .32, .09, .07, .07), (.50, .26, .18, .06, .05, .05)]), .06)
        add(L([(.12, .30, .40, .04, .05, .05), (.28, .22, .38, .06, .075, .075), (.46, .06, .24, .03, .04, .04)]), .03, True); add(Rod((.28, .2, -.3), (.28, .2, .5), .07), .03, True)
        add(L([(0, .34, .40, .07, .06, .07), (0, -.08, .50, .08, .08, .09), (0, -.22, .46, .11, .06, .08)]), .06)
        for x, y in ((.25, -.45), (.33, -.70)): add(L([(x, .10, .40, .018, .02, .02), (x * 1.05, (y + .1) / 2, .36, .022, .02, .02), (x * 1.02, y, .26, .035, .04, .04)]), .02, True)       # worn by something running down
        add(Ball((0, -.68, .36), (.13, .20, .22)), .05, True)
    else:
        add(L([(.05, .36, .38, .09, .06, .06), (.30, .36, .30, .10, .06, .06), (.54, .26, .12, .06, .05, .05)]), .08)
        add(Rod((.26, .16, -.3), (.26, .16, .6), .042), .02, True)
        add(L([(0, .32, .40, .05, .05, .05), (0, -.12, .47, .06, .06, .07), (0, -.18, .44, .08, .05, .06)]), .08)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 1.4, 70 + len(kind), 3)
        gouge = np.abs(np.sin((X * 7 + Y * 1.2 + n * 1.6) * 5)) * .010                                                      # the knife's long strokes
        split = np.clip(.035 - np.abs(X - .30 - n * .08), 0, .035) * .9 * ss(.25, .6, Y)
        return gouge + split + cracks(ax, 1.6, 71, .03) * .35 + noise(ax, 8, 72, 2) * .006
    return mesh(a, .0165, (-.02, -1.35, -.72), (.80, 1.06, .75), relief, True, soft=.55)


# --- the Salt Leviathan's skull: the old one (monuments.py) made whole behind, for you walk out under it ---

def leviathan_skull():
    got = []; keep = monuments.mesh
    monuments.mesh = lambda *x, **k: got.append((x, k))
    try: monuments.skull()
    finally: monuments.mesh = keep
    (a, h, lo, hi, relief, *rest), kw = got[0]; add = lambda s, k=.05, cut=False: a.add("b", s, k, cut=cut)
    path(add, [(0, 1.66, .10, .05), (0, 1.76, -.30, .075), (0, 1.74, -.66, .085), (0, 1.58, -.98, .07)], .06)                          # the crest along the top
    path(add, [(0, 1.60, -.98, .075), (.26, 1.54, -.92, .080), (.50, 1.32, -.80, .080), (.60, 1.02, -.66, .075), (.54, .72, -.56, .085), (.46, .52, -.50, .06)], .05)   # and the ridge the neck pulled on
    add(Ball((.66, 1.20, -.40), (.20, .27, .26)), .07, True)                                                                         # sunken temples
    add(Ball((.27, 1.20, -1.10), (.19, .24, .17)), .07, True); add(Ball((.30, .78, -.98), (.16, .15, .18)), .06, True)                # hollows either side of the joint
    add(L([(0, .98, -.80, .27, .24, .24), (0, .96, -1.02, .23, .20, .20), (0, .94, -1.20, .26, .20, .12)]), .08)                       # where the neck sat
    add(Ball((.13, .90, -1.24), (.11, .13, .09)), .03); add(Ball((0, 1.04, -1.30), (.10, .085, .22)), .03, True)
    add(L([(.57, .92, -.40, .075, .12, .14), (.58, .62, -.24, .070, .17, .20), (.54, .36, -.08, .070, .15, .18)]), .07)               # the jaw's own blade
    add(Ball((.655, .60, -.16), (.05, .13, .12)), .05, True)
    path(add, [(.05, 1.50, -1.12, .020), (.16, 1.36, -1.08, .024), (.14, 1.18, -1.12, .02), (.27, 1.02, -1.06, .012)], .012)
    def more(ax, F):
        X, Y, Z = grid(ax); back = ss(-.2, -.6, Z)
        return relief(ax, F) + back * (cracks(ax, 1.5, 41, .045) * -.9 + noise(ax, 9, 43, 3) * .012)
    return keep(a, h, (lo[0], lo[1], -1.42), hi, more, *rest, **kw)


# --- the Mirror Door: a frame of salt, two figures who lean their foreheads together over it. One unit = a metre ---

def door_frame():
    a = Animal("frame"); add = lambda s, k=.08, cut=False: a.add("b", s, k, cut=cut)
    add(L([(1.60, -.5, 0, .75, .60, .60), (1.58, .0, 0, .55, .46, .46), (1.62, .6, 0, .44, .36, .36), (1.70, 1.5, 0, .36, .31, .31), (1.70, 2.4, 0, .42, .33, .33), (1.62, 3.1, 0, .47, .34, .34), (1.45, 3.6, 0, .36, .28, .28)]), .1)     # a robed body for each post
    add(Ball((1.10, 4.10, .02), (.32, .42, .34)), .12); add(Ball((1.28, 4.22, -.10), (.36, .44, .36)), .1); add(Rod((1.44, 3.55, 0), (1.18, 3.95, 0), .19), .1)    # her head, bent in
    add(Ball((.60, 4.36, 0), (.36, .20, .20)), .10); add(L([(1.02, 4.42, 0, .18, .17, .17), (.5, 4.55, 0, .22, .17, .17), (0, 4.62, 0, .24, .20, .20)]), .1)      # foreheads and hair meet: the lintel
    path(add, [(1.70, 3.15, .25, .17), (1.48, 2.70, .46, .14), (1.24, 2.86, .40, .115), (1.10, 3.22, .26, .10), (1.08, 3.44, .16, .11)], .05)                   # a hand held to the edge
    path(add, [(1.66, 3.15, -.25, .17), (1.44, 2.50, -.46, .14), (1.22, 2.36, -.40, .115), (1.10, 2.60, -.24, .11)], .05)
    for k in range(6): t = k / 5.; path(add, [(1.86 - .1 * k, 3.4, .20 - .08 * k, .05), (2.02 - .14 * k, 2.2, .30 - .12 * k, .065), (1.98 - .16 * k, 1.0, .36 - .14 * k, .06), (2.14 - .18 * k, .02, .52 - .20 * k, .05)], .06)
    add(Ball((0, 1.95, 0), (1.19, 2.42, 2.0)), .03, True)                                                                                                       # the opening
    add(Ball((0, -.24, 0), (1.9, .27, .85)), .1); add(Ball((1.75, -.18, 0), (.95, .34, .90)), .15)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 1.1, 74, 3); th = np.arctan2(X - 1.65, Z)
        folds = (np.abs(np.sin(th * 5 + n * 1.6 + Y * .5)) ** .7 - .62) * .060 * ss(3.2, 1.6, Y)
        crust = np.clip(noise(ax, 3.4, 75, 2) - .15, 0, 1) * .055 * ss(1.4, .0, Y)                                                                             # salt has climbed up them
        return -folds - crust + noise(ax, 6, 76, 3) * .010 + cracks(ax, 1.0, 77, .04) * .5
    return mesh(a, .035, (-.03, -.5, -.95), (2.75, 4.95, .95), relief, True, soft=.6)


def horn_gate():
    """A gate of hewn blocks with nothing left round it: three stepped arches between two towers, a horn on each."""
    h = .026; lo, hi = (-2.75, -.5, -.95), (2.75, 6.9, .95); ax, (X, Y, Z) = monuments.grid(lo, hi, h); rng = np.random.default_rng(74)
    n = noise(ax, 1.3, 74, 3); X = X + n * .018; aZ = np.abs(Z); aX = np.abs(X); cy = 2.95
    both = lambda *q: np.maximum.reduce(q); box = lambda x0, x1, y0, y1, d: both(x0 - aX, aX - x1, y0 - Y, Y - y1, aZ - d)
    R = np.where(Y > cy, np.hypot(X, (Y - cy) * .92), aX)
    course = .30; row = np.floor((Y + 9) / course).astype(int); tab = rng.uniform(-1, 1, 4096)
    def ashlar(U, seed, wide=.62):                                                # courses of blocks, each set a little in or out
        sh = tab[(row * 7 + seed) % 4096] * .5; c = np.floor(U / wide + sh).astype(int); out = tab[(row * 131 + c * 17 + seed * 5) % 4096]
        ju = np.abs((U / wide + sh) % 1 - .5) * wide; jv = np.abs(((Y + 9) / course) % 1 - .5) * course
        return out * .016 + np.clip(np.maximum(ju - wide / 2 + .024, jv - course / 2 + .024), 0, .024) * 1.5
    blocks = np.where(aZ > .30, ashlar(X, 3), ashlar(Z + 5, 11))
    wall = both(aX - 1.75, Y - 4.92, -.6 - Y, aZ - .44) + blocks
    F = both(wall, 1.52 - R)                                                      # the wall, open under its widest arch
    th = np.where(Y > cy, np.arctan2((Y - cy), aX) * 5.4, (Y - cy) / course); k = np.floor(th).astype(int); jt = np.clip(np.abs(th - k - .5) - .44, 0, .06)
    for r0, r1, d in ((1.20, 1.42, .30), (1.40, 1.62, .42), (1.60, 1.80, .54)):   # the stepped orders, in wedges
        F = np.minimum(F, both(r0 - R, R - r1, aZ - d, -.6 - Y) + tab[(k * 13 + int(r0 * 50)) % 4096] * .016 + jt * .45)
    F = np.minimum(F, both(aX - .20 - (Y - 4.40) * .10, 4.18 - Y, Y - 4.98, aZ - .64))                                               # keystone
    side = X > 0
    tall = np.where(side, 5.15, 4.70)
    tower = both(1.62 - aX, aX - 2.42 - .05 * (3 - Y).clip(0), Y - tall, -.6 - Y, aZ - .70 - .04 * (3 - Y).clip(0)) + np.where(aZ > .5, ashlar(X, 29, .5), ashlar(Z + 5, 41, .5))
    niche = both(np.hypot((aX - 2.02), np.maximum(Y - 3.05, 0) * .8) - .19, .75 - Y, .55 - aZ); tower = np.maximum(tower, -niche)       # a tall blind niche in each
    F = np.minimum(F, tower)
    for y0, y1, o in ((-.6, .22, .16), (.22, .36, .09), (3.62, 3.76, .07), (3.76, 3.92, .13)): F = np.minimum(F, box(1.62 - o * .3, 2.42 + o, y0, y1, .70 + o) + blocks * .4)   # plinth, string course
    F = np.minimum(F, np.where(side, box(1.52, 2.54, 5.05, 5.24, .84), 9.)); F = np.minimum(F, both(aX - 1.7, 4.86 - Y, Y - 5.04, aZ - .58) + blocks * .3)               # cornices
    F = F + np.clip(noise(ax, 1.5, 75, 2) - .30, 0, .5) * .12 * ss(.05, -.05, np.abs(F) - .1) + noise(ax, 6, 76, 3) * .010 + cracks(ax, .9, 77, .045) * .7             # bites out of the edges
    ruin = 4.45 + .55 * ss(-2.6, 1.0, X) + .5 * noise([ax[0], ax[1] * 0, ax[2]], 1.1, 79, 2) + .30 * np.floor(X * 2.1 + .3) % .37; F = np.where((X < 1.45) & (X > -1.5), np.maximum(F, Y - np.maximum(ruin, 4.6)), F)
    a = Animal("horns"); add = lambda s, k=.05, cut=False: a.add("b", s, k, mirror=False, cut=cut)                                     # the horns: hers whole, his broken off
    add(L([(2.02, 5.0, 0, .40, .42, .42), (2.28, 5.45, 0, .33, .34, .34), (2.36, 5.95, 0, .25, .26, .26), (2.12, 6.38, 0, .17, .17, .17), (1.68, 6.55, 0, .09, .09, .09), (1.38, 6.47, 0, .03, .03, .03)]), .05)
    add(L([(-2.02, 4.5, 0, .40, .42, .42), (-2.28, 4.95, 0, .33, .34, .34), (-2.37, 5.32, 0, .27, .28, .28)]), .05)
    _, H = a.field(h, lo, tuple(A(lo) + (A(F.shape) - 1) * h)); H = H[:F.shape[0], :F.shape[1], :F.shape[2]]
    turn = np.arctan2(Y - np.where(side, 5.5, 5.0), aX - 1.55); H = H + (np.abs((turn * 7.5) % 1 - .5) - .25) * .055 + n * .02
    H = np.where(side, H, np.maximum(H, Y - 5.22 - .25 * (aX - 2.3) - noise(ax, 3, 80, 2) * .08))
    F = np.minimum(F, H)
    return monuments.solid(F, lo, h, .5)


# --- the Sleeper: a giant on its side under the turf. One unit = 8 m -----------------------

def sleeper():
    """Lies along x with its back to the west, head at -x on its folded arm; knees drawn up toward f."""
    a = Animal("sleeper"); add = lambda s, k=.14, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    row = lambda pts, k=.12: path(add, pts, k)
    add(Ball((-2.25, .52, .10), (.46, .44, .50)), .1); add(Ball((-2.12, .40, .42), (.30, .32, .28)), .12)                                         # head, and the face pressed toward the arm
    row([(-2.02, .50, .62, .085), (-2.16, .52, .74, .075), (-2.24, .48, .70, .06)], .06); add(Ball((-2.42, .55, .56), (.10, .07, .10)), .08)            # nose, brow
    add(Ball((-2.28, .92, .04), (.13, .10, .19)), .05); add(Ball((-2.26, .97, .06), (.07, .06, .11)), .03, True)                                    # one ear up
    row([(-1.95, .50, .0, .30), (-1.55, .62, -.10, .36)], .16)                                                                                # neck
    row([(-1.50, .55, -.12, .62), (-.95, .60, -.22, .66), (-.35, .52, -.28, .54), (.25, .55, -.20, .58), (.65, .60, -.02, .62)], .2)                       # shoulder, ribs, waist, hip
    add(Ball((-1.35, 1.08, .02), (.36, .30, .34)), .16)                                                                                         # the upper shoulder
    row([(-1.30, 1.05, .10, .24), (-1.05, .78, .62, .21), (-.95, .46, 1.02, .19), (-1.35, .34, 1.30, .16), (-1.75, .26, 1.32, .13)], .09)                      # upper arm, its hand by the chin
    for i in range(4): row([(-1.80, .24, 1.22 + i * .085, .062), (-2.02, .27, 1.18 + i * .095, .055), (-2.12, .14, 1.16 + i * .095, .040)], .035)
    row([(-1.35, .20, .10, .22), (-1.85, .14, .62, .20), (-2.45, .12, .80, .18), (-2.75, .10, .55, .14)], .09)                                        # the lower arm, a pillow
    row([(.60, .78, .0, .44), (.80, .84, .62, .37), (.72, .74, 1.24, .30)], .12); row([(.72, .74, 1.24, .28), (1.10, .56, .86, .23), (1.62, .40, .52, .18), (1.92, .30, .34, .14)], .10)     # the upper leg
    row([(.55, .26, .05, .40), (.50, .22, .80, .34), (.42, .18, 1.52, .28)], .12); row([(.42, .18, 1.52, .26), (.98, .14, 1.22, .22), (1.62, .12, .90, .18), (1.95, .12, .72, .14)], .10)      # and the one below
    row([(1.94, .30, .30, .15), (2.10, .24, .52, .13), (2.18, .18, .72, .08)], .06); row([(1.96, .12, .70, .14), (2.14, .10, .92, .12), (2.24, .08, 1.12, .07)], .06)                    # feet
    add(Ball((.20, .38, .30), (1.02, .74, 1.05)), .18); add(Ball((.95, .30, .85), (1.15, .56, .85)), .22); add(Ball((1.6, .12, .6), (.95, .34, .75)), .2)      # a blanket of turf from the waist down
    add(Ball((-1.3, -.24, .10), (1.75, .30, 1.2)), .22); add(Ball((1.0, -.22, .5), (1.75, .30, 1.45)), .22)                 # the ground has come up round it
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 1.3, 78, 3)
        hair = (np.abs(np.sin((Z * 5 + n * 1.3) * 5)) ** .6 - .6) * .05 * ss(-2.15, -2.45, X) * ss(.25, .5, Y) * ss(.42, .20, Z)
        turf = np.clip(noise(ax, 2.6, 79, 2) - .05, 0, 1) * .055 * ss(.35, .9, Y + n * .2)                                                      # sods lie on whatever looks up
        return hair - turf + n * .022 + cracks(ax, 1.3, 80, .04) * .6 + noise(ax, 6, 81, 3) * .010
    return mesh(a, .032, (-3.3, -.30, -1.15), (2.75, 1.45, 2.05), relief, soft=.65)


# --- the long walk up: people the ash fell on while they walked. One unit = one metre ---

def ash(pose, seed):
    """Somebody walking uphill, set in ash: the shape of a person, the small things worn off."""
    a = Animal("ash"); row = lambda pts, k=.05: a.add("b", L([(p[0], p[1], p[2], p[3], p[3], p[4] if len(p) > 4 else p[3]) for p in pts]), k, mirror=False)
    def one(o, S, lean, stride, arms, head=0., coat=.62, turn=0., pack=False, kneel=False):
        ct, st = np.cos(turn), np.sin(turn)
        P = lambda x, y, z: (o[0] + S * (x * ct + z * st), o[1] + S * y, o[2] + S * (z * ct - x * st))
        def limb(pts, k=.05): row([P(*p[:3]) + tuple(S * r for r in p[3:]) for p in pts], k * S)
        hy = .50 if kneel else .93; f = lambda y: lean * (y - hy) / .55       # leaning from the hips
        limb([(0, hy - .04, 0, .165, .13), (0, hy + .14, f(hy + .14), .150, .115), (0, hy + .32, f(hy + .32), .172, .120), (0, hy + .47, f(hy + .47), .165, .108), (0, hy + .54, f(hy + .54), .075, .07)], .07)
        limb([(-.19, hy + .46, f(hy + .46), .070), (0, hy + .50, f(hy + .50), .080), (.19, hy + .46, f(hy + .46), .070)], .07)
        nk = hy + .57; hz = f(nk) + .03
        limb([(0, nk - .04, hz - .02, .056), (0, nk + .05, hz + .02, .058)], .03)
        a.add("b", Ball(P(0, nk + .165, hz + .045 + head * .05), (.082 * S, .118 * S, .100 * S), -head), .03 * S, mirror=False)
        a.add("b", Ball(P(0, nk + .19, hz + .005), (.094 * S, .108 * S, .102 * S)), .04 * S, mirror=False)                                      # hair, or a shawl over it
        limb([(0, nk + .11, hz + .125 + head * .02, .022), (0, nk + .15, hz + .145, .018)], .02)                                              # a nose
        if kneel:
            limb([(.09, .48, .02, .105), (.12, .44, .40, .085), (.12, .08, .42, .060), (.12, .03, .52, .055)], .06)
            limb([(-.09, .48, 0, .105), (-.12, .10, .14, .085), (-.12, .06, -.28, .062), (-.12, .05, -.42, .05)], .06)
        else:
            for sg in (1, -1):
                z = stride * sg; up = .10 if sg < 0 else 0.
                limb([(.085 * sg, .90, 0, .110), (.090 * sg, .50 + up * .4, z * .55 + .06, .078), (.092 * sg, .11 + up, z - up * .5, .054)], .05)
                limb([(.092 * sg, .055 + up * .6, z - .05 - up * .4, .055), (.095 * sg, .035, z + .15, .046)], .04)
        q = .5 if kneel else coat                                                                                                            # a coat, blown back from the slope
        limb([(0, hy + .10, f(hy + .1) - .01, .165, .130), (0, hy - .10, -.02, .205, .165), (0, max(.08, hy - q * .6), -.05, .235, .215 + abs(stride) * .25), (0, max(.02, hy - q), -.09, .250, .245 + abs(stride) * .35)], .06)
        for sg, el, ha in arms:
            sh = (.205 * sg, hy + .455, f(hy + .455)); limb([sh + (.066,), tuple(el) + (.054,), tuple(ha) + (.040,)], .05)
            e, h = A(el), A(ha); d = (h - e) / np.linalg.norm(h - e); limb([tuple(h) + (.036,), tuple(h + d * .09) + (.040,), tuple(h + d * .17) + (.018,)], .02)
        if pack: a.add("b", Ball(P(0, hy + .34, f(hy + .34) - .24), (.19 * S, .23 * S, .14 * S)), .05 * S, mirror=False)
    o = (0, 0, 0)
    if pose == "trudge": one(o, 1., .16, .26, [(1, (.27, 1.16, .10), (.13, 1.24, .30)), (-1, (-.27, 1.16, .10), (-.13, 1.26, .30))], .5, pack=True)
    elif pose == "staff": one(o, .97, .20, .22, [(1, (.33, 1.18, .28), (.30, 1.22, .52)), (-1, (-.28, 1.12, .02), (-.24, .92, .18))], .3, .80); row([(.31, -.1, .56, .022), (.30, .8, .54, .020), (.29, 1.58, .50, .026)], .02)
    elif pose == "child":
        one((-.12, 0, 0), 1., .13, .24, [(1, (.27, 1.12, .0), (.33, .88, .06)), (-1, (-.28, 1.14, .02), (-.20, .98, .22))], .2, .85)
        one((.42, 0, -.06), .62, .10, .20, [(-1, (-.27, 1.25, .05), (-.24, 1.42, .16)), (1, (.27, 1.12, .0), (.26, .92, .12))], -.5, .5)
    elif pose == "back": one(o, 1.02, .08, .24, [(1, (.34, 1.18, -.20), (.36, 1.02, -.50)), (-1, (-.27, 1.14, .08), (-.20, 1.00, .28))], .1)            # a hand held out behind
    elif pose == "ahead": one(o, .96, .18, .24, [(1, (.32, 1.20, .28), (.30, 1.10, .58)), (-1, (-.28, 1.13, .02), (-.22, .95, .20))], .0, .85)           # and one held out in front
    elif pose == "shield": one(o, 1.03, .10, .22, [(1, (.27, 1.44, .30), (.02, 1.66, .34)), (-1, (-.28, 1.12, .02), (-.26, .88, .10))], .2)
    elif pose == "carry":
        one(o, 1., .06, .22, [(1, (.29, 1.14, .16), (.02, 1.12, .36)), (-1, (-.29, 1.12, .16), (-.04, 1.20, .38))], .7, .85)
        row([(-.24, 1.30, .30, .075), (0, 1.18, .33, .10), (.20, 1.14, .30, .085), (.34, .98, .28, .055), (.36, .80, .27, .042)], .05); a.add("b", Ball((-.27, 1.40, .30), (.080, .090, .085)), .03, mirror=False)
    else: one(o, 1., .26, 0, [(1, (.27, .62, .42), (.16, .30, .62)), (-1, (-.28, .52, .36), (-.20, .10, .60))], .8, kneel=True)
    a.add("b", Ball((0, -.13, 0), (.52, .20, .58)), .10, mirror=False)                                                                       # ash drifted round the feet
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 3.4, seed, 3)
        th = np.arctan2(X, Z + .05); fold = (np.abs(np.sin(th * 4.5 + n * 1.3)) ** .7 - .6) * .022 * ss(1.0, .5, Y) * ss(.12, .3, Y)
        gone = np.clip(noise(ax, 2.1, seed + 9, 2) - .58, 0, .3) * .30                                                                        # pieces have fallen away
        return fold + n * .010 + noise(ax, 13, seed + 5, 2) * .0045 + cracks(ax, 2.6, seed + 4, .035) * .32 + gone
    return mesh(a, .0135, (-.62, -.30, -.78), (.82, 1.95, .92), relief, soft=.45)


ALL = {"leviathan_skull": (leviathan_skull, 52000, 2600), "mother_head": (mother_head, 60000, 1800), "mother_body": (mother_body, 84000, 3200), "mother_hand": (mother_hand, 22000, 1200),
       "ear0": (lambda: ear(31), 24000, 900), "ear1": (lambda: ear(47), 24000, 900), "mask0": (lambda: mask("laugh"), 9000, 260), "mask1": (lambda: mask("weep"), 9000, 260), "mask2": (lambda: mask("blank"), 8000, 260),
       "door_frame": (door_frame, 34000, 1600), "horn_gate": (horn_gate, 60000, 2200), "sleeper": (sleeper, 60000, 3200),
       "stack0": (lambda: stack(4), 22000, 1400), "stack1": (lambda: stack(8), 22000, 1400), "stack2": (lambda: stack(15), 22000, 1400),
       **{"ash_" + p: (lambda p=p, i=i: ash(p, 60 + i * 7), 7000, 160) for i, p in enumerate(["trudge", "staff", "child", "back", "ahead", "shield", "carry", "kneel"])}}

if __name__ == "__main__":
    want = [w for w in sys.argv[2:]] or list(ALL)
    monuments.write(sys.argv[1], {("place_" + n): ALL[n] for n in want})
