"""Sculpts for the wonders beyond the Wall (scripts/wonders/). Same soft volumes and
output as monuments.py, into models/beyond/wonder_<name>.res.

  bash tools/sculpt/bake_monuments.sh --wonders [names]

x right, y up, f forward (the game's -Z).
"""
import sys
import monuments
from monuments import *
import feast
from feast import Rod


def grid(ax): return np.meshgrid(*ax, indexing='ij')
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def cracks(ax, f, seed, w=.05): return np.clip(w - np.abs(noise(ax, f, seed, 3)), 0, w)


# --- the sleeper: one eye of a face as big as a hill. One unit = the eyeball's radius ---

def socket():
    a = Animal("socket"); add = lambda s, k=.25, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    add(Ball((.2, -.2, -1.15), (3.3, 2.5, 1.45)), .3)                                                    # the skull it all lies on
    add(Ball((0, .95, -.55), (2.55, 1.45, 1.02)), .3)                                                    # the forehead, up behind the brow
    add(L([(-2.5, .55, -.35, .42, .42, .42), (-1.5, 1.38, .30, .46, .44, .40), (-.2, 1.72, .62, .50, .46, .42), (1.0, 1.55, .55, .48, .44, .40), (1.9, .95, .20, .46, .42, .40), (2.5, .2, -.3, .4, .4, .4)]), .35)   # brow
    add(L([(1.9, 1.3, .1, .40, .5, .5), (2.05, .4, .55, .42, .5, .5), (2.15, -.6, 1.05, .46, .55, .55), (2.1, -1.5, 1.25, .60, .55, .5), (2.0, -1.9, .8, .6, .4, .4)]), .4)     # the nose, buried to the nostril
    add(L([(-2.7, -.3, -.6, .5, .5, .5), (-1.9, -1.15, .10, .60, .50, .50), (-.7, -1.75, .40, .66, .52, .50), (.6, -1.8, .35, .6, .5, .5), (1.6, -1.5, .3, .5, .5, .5)]), .4)     # cheekbone
    for r, w in ((1.42, .13), (1.62, .08)):                                                              # bags of an old eye
        add(L([(r * np.cos(t), r * np.sin(t) * .92, .16, w, w, w) for t in np.linspace(-2.75, -.35, 9)]), .10)
    add(Ball((0, 0, 0), (1.30, 1.22, 1.24)), .10, True)
    def relief(ax, F):
        X, Y, Z = grid(ax); r = np.hypot(X, Y * 1.08); th = np.arctan2(Y, X)
        n = noise(ax, 1.6, 3, 4); fold = np.sin(r * 21 + noise(ax, 1.1, 9, 2) * 5) * ss(2.6, 1.5, r)          # skin gathers round the socket
        crow = np.sin(th * 34 + n * 3) * ss(1.5, 2.1, r) * ss(3.0, 2.1, r) * (X < -.9)                      # crow's feet
        return n * .085 + fold * .022 + crow * .020 + cracks(ax, 1.1, 14, .07) * 1.0 + noise(ax, 5, 5, 3) * .022
    return mesh(a, .045, (-3.4, -2.9, -1.5), (3.4, 2.7, 2.1), relief, soft=.8)


def lid(upper):
    h = .024; lo, hi = (-1.36, -1.36, -.45), (1.36, 1.36, 1.42); ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]
    X, Y, Z = grid(ax); r = np.sqrt(X * X + Y * Y + Z * Z); s = 1 if upper else -1
    n = noise(ax, 2.2, 21, 3); edge = -.10 if upper else -.10
    el = np.arctan2(Y, np.maximum(np.hypot(X * .55, Z), 1e-3) * np.sign(Z + .3) )                         # 0 at the slit, up is +
    t = .055 + .035 * np.exp(-((s * (el - edge) - .06) / .07) ** 2)                                       # a thick wet rim
    F = np.abs(r - 1.115) - t
    F = np.maximum(F, -(s * (el - edge)) * .9); F = np.maximum(F, -Z - .22)
    fold = np.sin(el * 30 + n * 1.5) * .5 + np.sin(el * 13 + X * 1.4) * .5
    F = F + fold * .012 * ss(.05, .35, s * (el - edge)) + n * .014 + noise(ax, 9, 4, 3) * .008 + cracks(ax, 2.6, 31, .05) * .35
    class Raw:                                                                                          # mesh() wants an Animal
        def field(self, *_): return ax, F
    return mesh(Raw(), h, lo, hi, None, soft=.7)


# --- the onlookers: travellers in hooded cloaks, turned to stone. One unit = one metre ---

def onlooker(pose, seed):
    a = Animal("onlooker"); add = lambda s, k=.05, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    lean = {"wait": 0., "point": .03, "hide": .07, "reach": .11}[pose]
    y = lambda t: t * 1.0
    add(L([(0, -.12, 0, .36, .34, .34), (0, .10, 0, .34, .31, .33), (.0, .55, lean * .25, .265, .235, .25), (0, .95, lean * .5, .225, .175, .185), (0, 1.25, lean * .8, .235, .165, .165), (0, 1.42, lean, .20, .14, .14), (0, 1.52, lean * 1.1, .10, .09, .10)]), .05)
    add(L([(-.235, 1.38, lean, .075, .08, .08), (0, 1.45, lean, .10, .09, .09), (.235, 1.38, lean, .075, .08, .08)]), .08)        # shoulders
    hy, hf = 1.63 - (.05 if pose == "hide" else 0), lean * 1.4 + .02
    add(Ball((0, hy + .005, hf - .015), (.158, .200, .185), -.15 if pose == "hide" else 0), .07)
    add(Ball((0, hy - .13, hf - .10), (.12, .12, .10)), .06)                                       # the hood falls in a fold behind
    add(Ball((0, hy - .02, hf + .15), (.100, .150, .185)), .015, True)                             # nothing inside
    rim = [(.120 * np.sin(t), hy - .005 + .165 * np.cos(t), hf + .115 - .05 * (1 - np.cos(t)) * .5 + .018 * np.cos(t)) for t in np.linspace(-2.45, 2.45, 19)]
    for i in range(18): add(Rod(rim[i], rim[i + 1], .021), .022)                                   # its hem
    def arm(side, elbow, hand, drop=.10):
        s = A((side * .225, 1.37, lean)); e, h = A(elbow), A(hand); d = h - e; d = d / np.linalg.norm(d)
        add(Rod(s, e, .082, .078), .05); add(Rod(e, h, .076, .070), .04)
        for t in np.linspace(.35, 1, 5): add(Ball(e + (h - e) * t - A([0, drop * .55 * t, 0]), (.058, .04 + drop * .55 * t, .058)), .035)    # the sleeve hangs open
        add(Ball(h + d * .055 - A([0, drop * .35, 0]), (.040, .030 + drop * .40, .040)), .012, True)
        n = np.cross(d, (0, 1, 0)); n = n / (np.linalg.norm(n) + 1e-6)
        add(Rod(h - d * .06, h + d * .05, .027), .008); add(Ball(h + d * .085, (.036, .028, .040)), .018)
        th = h + d * .075 - n * .034 * side; add(Rod(th, th + d * .055 + A([0, .022, 0]), .0135, .010), .010)
        return h + d * .105, d, n
    def fingers(p, d, n, curl, only=False):
        for i in range(4):
            o = p + n * (i - 1.5) * .0215; c = curl if not only or i != 2 else 0
            q = o + d * .050 + A([0, -.016 * c, 0]); e = q + d * (.050 - .04 * c) + A([0, -.042 * c, 0])
            add(Rod(o, q, .0135, .0125), .005); add(Rod(q, e, .0125, .0095), .005)
    if pose == "wait":
        for s in (-1, 1): p, d, n = arm(s, (s * .27, 1.08, .06), (s * .06, 1.02, .24), .13); fingers(p, d, n, .8)
    elif pose == "point":
        p, d, n = arm(1, (.30, 1.24, .28), (.24, 1.30, .56), .15); fingers(p, d, n, 1, True)
        p, d, n = arm(-1, (-.31, 1.08, .0), (-.29, .82, .10), .08); fingers(p, d, n, .5)
    elif pose == "hide":
        for s in (-1, 1): p, d, n = arm(s, (s * .27, 1.20, .27), (s * .085, 1.47, .285), .12); fingers(p, d, n, .1)
    else:
        for s in (-1, 1): p, d, n = arm(s, (s * .29, 1.20, .33), (s * .20, 1.34, .62), .17); fingers(p, d, n, .35)
    def relief(ax, F):
        X, Y, Z = grid(ax); th = np.arctan2(X, Z - lean * .5); n = noise(ax, 3.2, seed, 3)
        down = ss(1.30, .15, Y); k = 9 + seed % 4
        folds = (np.abs(np.sin(th * k * .5 + n * 1.3 + Y * .8)) - .5) * down * .062                          # the cloak hangs in folds
        folds += np.sin((Y * 9 + np.cos(th) * 1.4) * 2.2 + n * 2) * .008 * ss(.9, 1.2, Y) * ss(1.55, 1.4, Y)
        hem = np.maximum(0, .05 - Y) * .0
        chip = np.clip(noise(ax, 4.5, seed + 7, 2) - .62, 0, 1) * .10                                       # bits have fallen off
        return -folds + n * .010 + noise(ax, 14, seed + 2, 3) * .006 + cracks(ax, 3, seed + 4, .05) * .28 + chip
    return mesh(a, .0105, (-.55, -.12, -.48), (.55, 1.95, .92), relief, soft=.55)


# --- the chain. One unit = a link's length ---------------------------------------------

def link():
    a = Animal("link"); R = .15; q = []
    for t in np.linspace(0, 2 * np.pi, 33):
        c, s = np.cos(t), np.sin(t); q.append((.20 * c, .34 * np.sign(s) * min(abs(s) * 1.4, 1) ** .9 + .0 * s, 0.))
    q = []                                                                                              # a stadium: two bows and two straights
    for t in np.linspace(0, np.pi, 11): q.append((.205 * np.cos(t), .28 + .205 * np.sin(t), 0))
    for t in np.linspace(np.pi, 2 * np.pi, 11): q.append((.205 * np.cos(t), -.28 + .205 * np.sin(t), 0))
    q.append(q[0])
    for i in range(len(q) - 1): a.add("b", Rod(q[i], q[i + 1], .088 if abs(q[i][1]) < .4 else .080), .012, mirror=False)
    a.add("b", Ball((.205, .02, 0), (.108, .12, .108)), .04, mirror=False)                                 # the weld
    def relief(ax, F): return noise(ax, 14, 3, 3) * .0035 + noise(ax, 4, 6, 2) * .004 + np.clip(noise(ax, 11, 8, 2) - .5, 0, 1) * .022 + cracks(ax, 9, 5, .03) * .10
    return mesh(a, .0095, (-.34, -.62, -.14), (.34, .62, .14), relief, soft=.6)


# --- the drifter: something like a ray, as long as a street. One unit = half its span ---

def drifter():
    h = .0125; lo, hi = (-1.12, -.24, -1.02), (1.12, .26, .72); n0 = int(round(-lo[0] / h)); ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]
    X, Y, Z = grid(ax); x = np.abs(X)
    lead = .56 - .62 * x ** 1.35 - .10 * np.exp(-(x / .10) ** 2)                                           # front edge of the wing
    back = -.46 + .56 * x ** .8 + .035 * np.sin(x * 26) * ss(.2, .5, x)                                    # torn trailing edge
    chord = np.maximum(lead - back, .001); u = np.clip((lead - Z) / chord, 0, 1)
    th = (.150 * np.exp(-(x / .20) ** 2) + .050 * (1 - x) ** 1.0 + .008) * np.sqrt(np.clip(u * (1 - u) * 4, 0, 1)) ** .9
    F = np.maximum(np.abs(Y + .10 * x ** 2.2 - .02 * np.exp(-(x / .25) ** 2)) - th, np.maximum(Z - lead, back - Z) * .7); F = np.maximum(F, x - 1.05)
    def add(sh, k):
        nonlocal F
        d = sh(np.stack([x, Y, Z], -1).reshape(-1, 3)).reshape(F.shape); g = np.maximum(k - np.abs(F - d), 0) / k; F = np.minimum(F, d) - g * g * k * .25
    add(Loft([(.0, .02, .30, .11, .075, .075), (0, .03, -.1, .10, .08, .08), (0, .02, -.45, .055, .045, .045), (0, .0, -.75, .022, .02, .02), (0, .01, -1.0, .006, .006, .006)]), .08)       # back and tail
    add(Loft([(.085, .0, .42, .035, .035, .035), (.12, -.02, .56, .030, .04, .04), (.105, -.05, .68, .018, .026, .026)]), .05)                                          # horns of the mouth
    F = F - np.clip(np.cos(x * 60 - Z * 14), .3, 1) * .0035 * ss(.12, .3, x) + noise(ax, 6, 4, 3) * .004                                                            # ribs under the skin
    class Raw:
        def field(self, *_): return ax, F
    return mesh(Raw(), h, lo, hi, None, soft=.8)


# --- the long walker: pieces hung on joints. One unit = its height / 10 ----------------

def walker_body():
    a = Animal("walker"); add = lambda s, k=.12, cut=False, m=True: a.add("b", s, k, mirror=m, cut=cut)
    add(L([(0, -.25, 0, .30, .22, .22), (0, .15, .02, .34, .22, .24), (0, .7, -.05, .24, .17, .17), (0, 1.3, -.10, .30, .22, .20), (0, 1.95, -.12, .44, .30, .24), (0, 2.40, -.05, .36, .22, .20), (0, 2.75, .10, .13, .13, .13), (0, 3.15, .30, .11, .11, .11)]), .1)
    add(L([(0, 2.42, -.10, .14, .14, .14), (.42, 2.46, -.08, .15, .14, .14), (.64, 2.36, -.04, .13, .13, .13)]), .15)
    add(Ball((0, 3.42, .42), (.20, .36, .24), .35), .10); add(Ball((0, 3.18, .55), (.12, .20, .13), .3), .1)
    add(Ball((0, 3.18, .66), (.055, .19, .06), .3), .03, True); add(Ball((.085, 3.44, .62), (.048, .062, .06)), .03, True)
    for i in range(7): t = i / 6; add(L([(.05, 2.05 - t * .95, -.32, .035, .035, .035), (.27 - .04 * t, 1.95 - t * .95, -.16, .04, .04, .04), (.30 - .05 * t, 1.82 - t * .92, .08, .036, .036, .036), (.08, 1.78 - t * .85, .19, .025, .025, .025)]), .05)
    for i in range(16): add(Ball((0, 2.5 - i * .17, -.215 + .07 * np.sin(i * .28)), (.05, .055, .10)), .05)
    def relief(ax, F): return noise(ax, 3, 6, 3, (1.4, .5, 1.4)) * .030 + noise(ax, 9, 7, 3) * .010 + cracks(ax, 2.4, 9, .05) * .4
    return mesh(a, .026, (-.02, -.6, -.55), (.90, 3.95, .95), relief, True)


def walker_limb(leg):
    """Hangs down from its joint at 0 to -1; a leg's half, or an arm's."""
    a = Animal("limb"); add = lambda s, k=.04: a.add("b", s, k, mirror=False)
    g = .062 if leg else .046
    add(L([(0, .02, 0, g * 1.2, g * 1.2, g * 1.2), (0, -.22, .012, g * 1.05, g * 1.1, g * 1.1), (0, -.6, 0, g * .62, g * .66, g * .66), (0, -.96, 0, g * .82, g * .9, g * .9), (0, -1.02, 0, g * .6, g * .6, g * .6)]))
    add(Ball((0, 0, 0), (g * 1.25,) * 3)); add(Ball((0, -1., .01), (g * .95,) * 3))
    def relief(ax, F): return noise(ax, 9, 16, 3, (1.5, .3, 1.5)) * .011 + noise(ax, 22, 17, 2) * .004
    return mesh(a, .0095, (-.14, -1.12, -.14), (.14, .12, .14), relief)


def walker_end(foot):
    a = Animal("end"); add = lambda s, k=.03: a.add("b", s, k, mirror=False)
    if foot:
        add(L([(0, .10, -.02, .055, .055, .055), (0, .0, -.05, .07, .06, .06), (0, -.03, .10, .085, .05, .045), (0, -.05, .22, .075, .03, .03)]))
        for x, l in ((-.075, .20), (-.025, .27), (.03, .25), (.08, .17)): add(L([(x * .8, -.04, .16, .026, .026, .026), (x * 1.4, -.03, .22 + l * .5, .022, .026, .022), (x * 1.7, -.07, .22 + l, .010, .012, .010)]))
    else:
        add(L([(0, .02, 0, .042, .042, .042), (0, -.12, .01, .062, .030, .030), (0, -.22, .02, .060, .024, .024)]))
        for x, l in ((-.055, .34), (-.02, .43), (.018, .41), (.055, .33)): add(L([(x * .8, -.19, .02, .018, .018, .018), (x * 1.5, -.22 - l * .45, .05, .014, .016, .014), (x * 1.6, -.22 - l * .8, .02, .012, .014, .012), (x * 1.5, -.22 - l, -.03, .005, .006, .005)]))
        add(L([(.05, -.08, .02, .020, .020, .020), (.12, -.18, .05, .016, .018, .016), (.13, -.32, .05, .006, .008, .006)]))
    def relief(ax, F): return noise(ax, 14, 26, 3) * .005
    return mesh(a, .0085, (-.2, -.72, -.16) if not foot else (-.2, -.16, -.16), (.2, .1, .16) if not foot else (.2, .2, .56), relief, soft=.5)


ALL = {"socket": (socket, 46000, 3000), "lid_up": (lambda: lid(True), 15000, 500), "lid_low": (lambda: lid(False), 13000, 500),
       "onlooker0": (lambda: onlooker("wait", 3), 17000, 260), "onlooker1": (lambda: onlooker("point", 12), 17000, 260), "onlooker2": (lambda: onlooker("hide", 22), 17000, 260), "onlooker3": (lambda: onlooker("reach", 33), 15000, 260),
       "link": (link, 7000, 260), "drifter": (drifter, 26000, 200),
       "walker_body": (walker_body, 16000, 200), "walker_leg": (lambda: walker_limb(True), 3500, 100), "walker_arm": (lambda: walker_limb(False), 3000, 100), "walker_foot": (lambda: walker_end(True), 4000, 100), "walker_hand": (lambda: walker_end(False), 4500, 100)}

ALL.update(feast.ALL)

if __name__ == "__main__":
    want = [w for w in sys.argv[2:]] or list(ALL)
    monuments.write(sys.argv[1], {("wonder_" + n): ALL[n] for n in want})
