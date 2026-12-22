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
    add(L([(0, -.42, -.16, .34, .34, .34), (0, -1.05, -.22, .32, .33, .33), (0, -1.7, -.24, .42, .42, .42)]), .14)                     # neck
    add(Ball((.335, -.06, .50), (.20, .15, .19)), .14)                                                                                # cheekbone
    add(L([(.05, .375, .775, .05, .045, .05), (.22, .390, .74, .07, .05, .055), (.41, .315, .61, .06, .045, .05), (.55, .19, .43, .03, .03, .03)]), .07)   # brow
    add(Ball((.27, .13, .80), (.17, .10, .13)), .07, True); add(Ball((.265, .12, .615), (.150, .118, .125)), .02)                      # the eye, closed
    lash = [(.125, .115, .735), (.19, .072, .755), (.27, .055, .755), (.35, .072, .725), (.415, .125, .665)]
    for p, q in zip(lash[:-1], lash[1:]): add(Rod(p, q, .010), .008, True)
    for p, q in zip(lash[:-1], lash[1:]): add(Rod(A(p) - A([0, .022, -.004]), A(q) - A([0, .022, -.004]), .013), .012)
    add(L([(0, .33, .76, .055, .05, .05), (0, .14, .83, .055, .055, .06), (0, -.03, .915, .070, .065, .075), (0, -.10, .92, .080, .05, .07), (0, -.145, .83, .07, .03, .05)]), .05)   # nose
    add(Ball((.075, -.105, .84), (.045, .042, .06)), .03); add(Ball((.040, -.150, .87), (.022, .018, .03)), .01, True)
    add(L([(0, -.315, .795, .055, .034, .034), (.045, -.300, .79, .05, .034, .03), (.13, -.325, .745, .045, .025, .02), (.205, -.355, .665, .015, .01, .01)]), .02)       # lips
    add(L([(0, -.415, .785, .08, .045, .04), (.10, -.405, .75, .06, .036, .03), (.20, -.36, .665, .015, .01, .01)]), .02)
    add(L([(0, -.362, .85, .04, .008, .008), (.11, -.355, .80, .04, .008, .008), (.215, -.350, .69, .02, .007, .007)]), .010, True)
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
    def relief(ax, F):
        X, Y, Z = grid(ax); th = np.arctan2(X, Z + .22); n = noise(ax, 1.5, 95, 3)
        bark = (np.abs(np.sin(th * 15 + n * 4 + Y * 1.2)) ** .6 - .62) * .055 * ss(2.4, 1.1, Y)
        return bark + np.sin((Y * 5 + n * 3) * 6) * .008 + cracks(ax, 1.5, 96, .035) * .6 + noise(ax, 6, 97, 2) * .012
    return mesh(a, .030, (-.03, -.22, -2.5), (2.5, 3.15, 2.2), relief, True, soft=.6)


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


ALL = {"mother_head": (mother_head, 60000, 1800), "mother_body": (mother_body, 60000, 3200), "mother_hand": (mother_hand, 22000, 1200),
       "ear0": (lambda: ear(31), 24000, 900), "ear1": (lambda: ear(47), 24000, 900), "stack0": (lambda: stack(4), 22000, 1400), "stack1": (lambda: stack(8), 22000, 1400), "stack2": (lambda: stack(15), 22000, 1400)}

if __name__ == "__main__":
    want = [w for w in sys.argv[2:]] or list(ALL)
    monuments.write(sys.argv[1], {("place_" + n): ALL[n] for n in want})
