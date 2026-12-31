"""The Weeper, who stands before the first gate beyond: a veiled giant, head bowed, who pours light out of her
cupped hands (gate_sights.gd, Glasswind Steppe). Two units tall, x right, y up, f forward.

  bash tools/sculpt/bake_monuments.sh --wonders weeper
  python tools/sculpt/weeper.py /tmp/w.png        a quick picture of her, without the game
"""
import sys
import monuments
from monuments import *
from feast import Rod


def grid(ax): return np.meshgrid(*ax, indexing='ij')
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def head_(add, fine):
    """Her head, bowed. The body has only its rough form; the face is a finer piece of its own (weeper_face)."""
    hc = A((0, 1.735, .095)); p = .50; c, s_ = np.cos(p), np.sin(p); H = 1.44 if fine else 1.36
    at = lambda x, y, f: (x * H, hc[1] + (y * c - f * s_) * H, hc[2] + (f * c + y * s_) * H)               # head's own axes, chin toward the chest
    b_ = lambda x, y, f, r, k, cut=False: add(Ball(at(x, y, f), tuple(q * H for q in r), -p), k, cut)
    d_ = lambda u, v, r, k, r1=None, cut=False: add(Rod(at(*u), at(*v), r * H, None if r1 is None else r1 * H), k, cut)
    b_(0, .025, -.02, (.092, .118, .115), .04); b_(0, -.055, .030, (.064, .088, .072), .035)
    if not fine: return
    b_(0, .058, .036, (.072, .046, .062), .035)                                                         # the forehead stands over the eyes
    for s in (-1, 1):
        b_(s * .046, -.030, .070, (.033, .030, .029), .026)                                             # cheekbones
        b_(s * .043, -.074, .086, (.017, .024, .014), .022, True)                                       # and the hollow under them
        b_(s * .040, .008, .118, (.030, .019, .030), .014, True)                                        # sockets, soft at the rim
        b_(s * .040, .001, .088, (.0235, .0150, .0165), .004)                                           # closed lids
        d_((s * .019, -.007, .104), (s * .040, -.013, .105), .0022, .0025, None, True); d_((s * .040, -.013, .105), (s * .060, -.005, .093), .0022, .0025, None, True)      # where they meet
        d_((s * .015, .040, .0965), (s * .042, .034, .0925), .0095, .020, .0095); d_((s * .042, .034, .0925), (s * .070, .010, .066), .0095, .020, .0060)      # brows drawn up in grief
        b_(s * .0108, -.031, .119, (.0068, .0066, .010), .006); b_(s * .0062, -.0385, .124, (.0028, .003, .005), .003, True)      # wings of the nose, nostrils
        d_((s * .021, -.038, .104), (s * .033, -.066, .090), .0055, .014, .0040)                         # from nose to mouth
    d_((0, .044, .092), (0, .008, .106), .0105, .018, .0078); d_((0, .008, .106), (0, -.022, .123), .0078, .012, .0088); b_(0, -.028, .125, (.0086, .0076, .0098), .007)
    b_(0, -.052, .096, (.023, .018, .017), .014)
    b_(0, -.072, .086, (.034, .026, .024), .018)                                                        # the mouth stands a little forward
    b_(0, -.0722, .118, (.0200, .0042, .014), .003, True)                                               # just open
    for s in (-1, 1):
        d_((s * .034, -.0775, .0935), (s * .011, -.0640, .1095), .0034, .006, .0060); d_((s * .011, -.0640, .1095), (0, -.0658, .1115), .0060, .004, .0050)
        d_((s * .028, -.0810, .0970), (s * .008, -.0835, .1090), .0040, .006, .0070); d_((s * .008, -.0835, .1090), (0, -.0835, .1090), .0070, .005, .0070)
    b_(0, -.110, .086, (.022, .017, .019), .014)


def weeper_face(h=.0034):
    a = Animal("weeperface"); head_(lambda s, k=.04, cut=False: a.add("b", s, k, mirror=False, cut=cut), True)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 3.0, 41, 3)
        crack = np.clip(.030 - np.abs(noise(ax, 3.1, 71, 3)), 0, .030) * .10 * ss(.42, .55, noise(ax, 1.7, 75, 2) + .5)
        chip = np.clip(noise(ax, 9., 77, 2) - .42, 0, .25) * .030
        run = (np.abs(np.sin(X * 150 + n * 3)) ** .6 - .6) * .0011
        return crack + chip + run + noise(ax, 34, 80, 2) * .0007
    return mesh(a, h, (-.18, 1.46, -.06), (.18, 1.95, .36), relief, soft=.45)


def weeper_fallen(h=.0036):
    """The head of another like her, broken off at the neck, its crown split. Lies beside the way to the water."""
    a = Animal("weeperfallen"); add = lambda s, k=.04, cut=False: a.add("b", s, k, mirror=False, cut=cut); head_(add, True)
    add(Rod((0, 1.66, .055), (0, 1.50, -.030), .078, .092), .03)                                          # what is left of the neck
    for s in (-1, 1): add(Loft([(s * .096, 1.83, .03, .030, .06, .06), (s * .128, 1.73, .04, .024, .06, .06), (s * .118, 1.60, .03, .022, .05, .05)]), .02)      # and of the veil about her cheeks
    add(Loft([(0, 1.86, .0, .11, .06, .06), (0, 1.76, -.08, .12, .05, .05), (0, 1.60, -.11, .10, .04, .04)]), .03)
    p = .50; c, s_ = np.cos(p), np.sin(p); at = lambda x, y, f: A((x * 1.44, 1.735 + (y * c - f * s_) * 1.44, .095 + (f * c + y * s_) * 1.44))      # as in head_
    on = lambda t, y, r=1.: at(np.sin(t) * .101 * r, y, -.012 + np.cos(t) * .122 * r)                      # a crown round her brow, a piece of it gone
    for k in range(26):
        t0, t1 = -2.5 + k * .19, -2.5 + (k + 1) * .19
        if 20 <= k <= 21: continue
        add(Rod(on(t0, .066), on(t1, .066), .0135), .004); add(Rod(on(t0, .092, .96), on(t1, .092, .96), .0085), .004)
    for k in range(11):
        t = -2.0 + k * .40
        if k == 9: continue
        add(Rod(on(t, .075), on(t, .075 + (.10, .05, .12, .04, .09, .055, .11, .03, .075, 0, .06)[k], 1.12), .0150, .0095), .006)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 3.0, 41, 3); face = ss(.10, .15, Z) * ss(.12, .08, np.abs(X))
        crack = np.clip(.034 - np.abs(noise(ax, 2.3, 71, 3)), 0, .034) * .55 * (1 - .55 * face)
        chip = np.clip(noise(ax, 7., 77, 2) - .36, 0, .3) * .085 * (1 - .8 * face)
        cloth = (np.abs(np.sin(X * 120 + Z * 60 + n * 3)) ** .7 - .6) * .0035 * (1 - ss(.05, .11, Z))
        G = F + crack + chip + cloth + noise(ax, 26, 80, 2) * .0016
        cut = -(Y - 1.545 + .35 * (Z - .0)) + noise(ax, 5., 91, 3) * .040                                   # the break under the jaw
        side = (X * .74 + Y * .60 - Z * .30) - 1.150 + noise(ax, 4., 93, 3) * .045                          # one temple is gone
        return np.maximum(np.maximum(G, cut), side) - F
    return mesh(a, h, (-.22, 1.42, -.22), (.22, 2.08, .36), relief, soft=.45)


def weeper(h=.0078):
    a = Animal("weeper"); add = lambda s, k=.04, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    # The robe: narrow at the waist, spread and heavy at the foot, one knee pressing through it.
    add(Loft([(0, -.14, .02, .47, .40, .40), (0, .10, .02, .40, .33, .33), (0, .45, .01, .285, .23, .23), (0, .80, .0, .205, .165, .165), (0, 1.04, -.005, .172, .128, .128),
              (0, 1.24, .0, .198, .138, .138), (0, 1.42, -.01, .215, .120, .120), (0, 1.52, .0, .13, .085, .085)]), .05)
    add(Loft([(.09, .95, .06, .08, .08, .08), (.12, .62, .20, .085, .085, .085), (.13, .30, .20, .07, .07, .07), (.13, .0, .20, .06, .06, .06)]), .12)
    for s in (-1, 1): add(Ball((s * .205, 1.435, -.01), (.085, .075, .085)), .07)                    # shoulders
    add(Rod((0, 1.46, .0), (0, 1.63, .045), .062, .056), .05)                                         # neck, bent forward
    head_(add, False)
    # A crown like a broken sun stands behind her head: long rays, some snapped off short.
    for k in range(13):
        th = (k - 6) * .235; ln = (.10, .22, .15, .27, .09, .31, .36, .30, .33, .12, .25, .17, .20)[k]
        d = A((np.sin(th), np.cos(th), -.10)); b = A((0, 1.775, .000)) + d * .150
        add(Rod(b, b + d * (.03 + ln), .0180, .0085 if ln > .13 else .013), .012)
    for k in range(24):                                                                                # the band the rays stand on
        t0, t1 = -1.62 + k * .135, -1.62 + (k + 1) * .135; q = lambda t: A((0, 1.775, -.002)) + A((np.sin(t), np.cos(t), -.10)) * .198
        add(Rod(q(t0), q(t1), .0125), .006)
    add(Ball((0, 1.850, .000), (.130, .105, .130)), .05)                                                # the veil, round over her head
    # The veil falls from it over the shoulders and down her back.
    for s in (-1, 1):
        add(Loft([(s * .088, 1.825, -.005, .045, .06, .06), (s * .155, 1.68, -.04, .036, .09, .09), (s * .165, 1.50, -.05, .060, .11, .11), (s * .225, 1.25, -.085, .055, .10, .10), (s * .250, .95, -.11, .045, .085, .085), (s * .262, .66, -.125, .020, .05, .05)]), .045)
        add(Loft([(s * .092, 1.855, .070, .030, .05, .05), (s * .128, 1.745, .100, .020, .055, .055), (s * .122, 1.640, .105, .024, .06, .06), (s * .100, 1.530, .080, .034, .06, .06), (s * .070, 1.440, .085, .034, .05, .05)]), .022)      # its edge, close about her cheeks
    add(Loft([(0, 1.76, -.05, .080, .06, .06), (0, 1.55, -.11, .16, .06, .06), (0, 1.15, -.15, .20, .05, .05), (0, .6, -.21, .24, .05, .05), (0, .1, -.33, .28, .05, .05)]), .05)
    # Arms held out, wide sleeves hanging from them; hands cupped together.
    for s in (-1, 1):
        S, E, W = A((s * .222, 1.405, .02)), A((s * .365, 1.130, .085)), A((s * .125, 1.040, .350))
        add(Rod(S, E, .064, .052), .04); add(Rod(E, W, .050, .031), .018); add(Rod(E + (W - E) * .35, W, .024, .020), .02); add(Ball(W + A((s * .018, .012, -.01)), (.020,) * 3), .008)
        for t in np.linspace(0, .50, 15):                                                             # the sleeve: one hanging sheet, deepest under the elbow, its hem worn uneven
            q = E + (W - E) * t; d = .43 * (1 - t / .60) ** .75 + .05 + .014 * np.sin(t * 41 + s)
            add(Loft([(q[0], q[1] + .02, q[2], .034, .034, .034), (q[0] + s * .006, q[1] - d * .5, q[2] - .030, .025, .028, .028), (q[0] - s * .006, q[1] - d, q[2] - .050, .015, .022, .022)]), .030)
        fw = (W - E) / np.linalg.norm(W - E)
        add(Rod(W - fw * .02, W + fw * .035, .034, .036), .015)
        # The hands lie open side by side like a bowl, the fingers curled up at its rim, and the light runs over between them.
        P = A((s * .078, 1.020, .400)); add(Loft([(s * .100, 1.036, .345, .044, .030, .030), (s * .082, 1.022, .405, .070, .024, .048), (s * .074, 1.004, .462, .066, .021, .026)]), .02)
        for i in range(4):
            ln = (.90, 1.06, 1., .78)[i] * 1.30; o = P + A((s * (-.054 + i * .036), -.014, .058)); m = o + A((s * (-.002 + i * .003), -.014, .044)) * ln; n_ = m + A((s * i * .002, .014, .040)) * ln; e = n_ + A((0, .042, .004)) * ln
            add(Rod(o, m, .0185, .0165), .007); add(Rod(m, n_, .0165, .0142), .004); add(Rod(n_, e, .0150, .0118), .004)
            add(Ball(m, (.0200,) * 3), .004); add(Ball(n_, (.0168,) * 3), .003)
        o = P + A((s * .066, .006, -.020)); m = o + A((s * .040, .010, .040)); add(Rod(o, m, .0215, .0180), .012); add(Rod(m, m + A((s * .012, -.028, .040)), .0178, .0110), .005); add(Ball(m, (.0195,) * 3), .004)
    def relief(ax, F):
        X, Y, Z = grid(ax); th = np.arctan2(X, Z + .02); n = noise(ax, 2.0, 41, 3); n2 = noise(ax, 5.5, 47, 2)
        head = np.maximum(ss(1.58, 1.64, Y) * ss(.0, .06, Z), ss(1.70, 1.80, Y)); hands = np.maximum(ss(.33, .37, Z) * ss(.76, .80, Y), ss(.17, .22, Z) * ss(.90, .95, Y) * ss(1.25, 1.18, Y) * ss(.05, .09, np.abs(X)))
        front = ss(-.1, .15, Z)
        down = ss(1.08, .25, Y)
        # Robe: deep pipes that open toward the hem, some dying out, bent by the knee and by the wind.
        ph = th * 9.0 + n * 1.35 + Y * 1.1 + .55 * np.sin(Y * 3.1 + th)
        pipe = np.abs(np.sin(ph)) ** .50 - .72
        small = np.abs(np.sin(ph * 2.35 + 1.1 + n * 1.2)) ** .7 - .6
        robe = (pipe * .115 + small * .044 * ss(-.2, .4, n)) * down
        # Bodice: cloth drawn in thin swags toward the girdle.
        torso = ss(.98, 1.10, Y) * ss(1.50, 1.38, Y) * ss(.20, .15, np.abs(X))
        swag = np.sin((Y * 52 + 46 * X ** 2 * 6 + n * 2.4)) * .0065 * torso
        girdle = np.exp(-((Y - 1.045 + .03 * np.cos(th)) / .020) ** 2) * .012 * ss(.21, .18, np.hypot(X, Z))
        # Veil and sleeves: long pulls that hang straight down from where the cloth is held.
        hang = ss(.12, .20, np.abs(X)) * ss(.60, .75, Y) * ss(1.70, 1.50, Y) * (1 - hands)
        pull = (np.abs(np.sin(X * 74 + Z * 52 + n * 2.6)) ** .7 - .6) * .013 * hang
        back = (np.abs(np.sin(X * 34 + n * 2.0)) ** .7 - .6) * .022 * ss(-.08, -.16, Z) * ss(1.75, 1.5, Y)
        face = 0 * head
        G = F - (robe + swag + pull + back) * (1 - head) * (1 - hands) - girdle + face
        # Age: beds in the stone, cracks, whole flakes gone, one side of her split open.
        beds = noise(ax, 1.2, 63, 2, (.4, 6, .4)) * .0055
        crack = np.clip(.045 - np.abs(noise(ax, 1.9, 71, 3)), 0, .045) * .42 * (1 - head * .6)
        chip = np.clip(noise(ax, 4.2, 77, 2) - .52, 0, .25) * .11 * (1 - head) * (1 - hands)
        grain = noise(ax, 16, 80, 2) * .0014
        G = G + beds + crack + chip + grain
        d = (X * -.80 + Y * .42 + Z * .10) - .845 + noise(ax, 3.0, 85, 3) * .050                        # her right shoulder has come away
        G = np.maximum(G, np.where(Y < 1.60, d * .8, -1.))
        return G - F
    return mesh(a, h, (-.60, -.14, -.46), (.60, 2.36, .66), relief, soft=.45)


def broken_ring(h=.0115):
    """A ring of stone that something came through: carved bands and signs, bites out of it, pieces that never fell. One unit in radius."""
    ax = [np.arange(lo, hi + h, h) for lo, hi in ((-1.26, 1.26), (-1.22, 1.42), (-.15, .15))]
    X, Y, Z = grid(ax); F = np.full(X.shape, .2); n = noise(ax, 2.4, 11, 3); fine = noise(ax, 9., 15, 3)
    def bar(x, y, z):
        r = np.hypot(x, y); th = np.arctan2(y, x); q = np.abs(r - 1)
        d = np.maximum(q - .105, np.abs(z) - .078)
        d = np.maximum(d, -np.maximum(np.abs(q - .062) - .009, .064 - np.abs(z)))                  # two grooves round it
        k = th / (2 * np.pi) * 44; i = np.floor(k); u = (k - i - .5); v = (r - 1) / .05             # a sign cut into every stone
        a_ = np.take(np.array([.0, .8, -.7, 1.4, .3, -1.2, .6]), (i * 5 % 7).astype(int)); w = u * np.cos(a_) * 2.6 + v * np.sin(a_)
        cut = np.minimum(np.abs(w) - .12, np.abs(np.hypot(u * 2.2, v * .8) - .55) - .09) * .045
        d = np.maximum(d, -np.maximum(np.maximum(cut, .060 - np.abs(z)), np.abs(r - 1) - .046))
        return np.maximum(d, -np.maximum(np.abs(u - np.sign(u) * .5) * .142 - .0035, .066 - np.abs(z))), th
    base, th = bar(X, Y, Z)
    def gap(c, w): return (np.abs(np.angle(np.exp(1j * (th - c)))) - w) * np.hypot(X, Y)
    for c, w in ((1.05, .30), (2.72, .13), (-.25, .10)): base = np.maximum(base, -(gap(c, w) + n * .075 + fine * .02))
    F = np.minimum(F, base)
    for c, w, dx, dy, t in ((.90, .075, .07, .09, .3), (1.10, .10, .10, .17, -.25), (1.29, .055, .02, .10, .5), (2.72, .045, -.09, .04, .4), (-.25, .040, .10, -.02, -.5)):   # they hang where they broke away
        x, y = X - dx, Y - dy; px, py = np.cos(c), np.sin(c); u, v = x - px, y - py; x, y = px + u * np.cos(t) - v * np.sin(t), py + u * np.sin(t) + v * np.cos(t)
        d, a = bar(x, y, Z); F = np.minimum(F, np.maximum(d, (np.abs(np.angle(np.exp(1j * (a - c)))) - w) + n * .05 + fine * .015))
    F = F + np.clip(noise(ax, 4., 21, 2) - .45, 0, .3) * .10 + fine * .004
    return solid(F, [a[0] for a in ax], h, .5)


def dead_city(h=.0105):
    """Spires standing in a lake, some snapped, some leaning on each other, bridges between them. About 1.4 units tall."""
    ax = [np.arange(lo, hi + h, h) for lo, hi in ((-1.22, 1.22), (-.12, 1.52), (-.34, .34))]; X, Y, Z = grid(ax); n = noise(ax, 4., 91, 3); n2 = noise(ax, 11., 95, 2)
    F = np.maximum((np.hypot(X / 1.12, Z / .30) - 1) * .30 + n * .02, Y - .035 - .05 * np.clip(n, 0, 1))                  # the rock and rubble it stands on
    rng = np.random.default_rng(5)
    T = [(-.02, .02, 1.42, .118, 0), (.20, -.05, 1.02, .085, 0), (-.24, .06, .90, .090, 1), (.41, .05, .66, .075, 0), (-.46, -.04, 1.16, .068, 0), (-.66, .06, .56, .080, 1), (.63, -.02, .88, .058, 0), (.83, .04, .42, .070, 1), (-.87, 0, .36, .055, 0), (.10, .14, .60, .050, 0),
         (-.13, -.12, .74, .055, 0), (.31, .16, .40, .06, 1), (-.36, .15, .46, .05, 0), (.52, -.14, .55, .045, 0), (1.0, -.05, .22, .05, 1), (-1.02, .05, .20, .05, 1), (-.56, .16, .30, .05, 0), (.73, .15, .26, .045, 0)]
    prof = A([(-.2, 1.5), (0, 1.35), (.10, 1.12), (.30, 1.02), (.304, .84), (.54, .76), (.544, .60), (.72, .54), (.735, .66), (.76, .66), (.765, .44), (.80, .40), (1.0, .015), (1.2, .0)])
    for x, z, t, r, broken in T:
        lean = rng.uniform(-.03, .03) + (.14 if x == .63 else 0); sl = tuple(slice(max(np.searchsorted(ax[i], c - w), 0), np.searchsorted(ax[i], c + w)) for i, c, w in ((0, x, r * 2.2 + .14), (2, z, r * 2.2)))
        sl = (sl[0], slice(None), sl[1]); u, y, v = X[sl] - x - lean * Y[sl], Y[sl], Z[sl] - z; th = np.arctan2(v, u) + x * 5; q = np.hypot(u, v)
        R = r * np.interp(y / t, prof[:, 0], prof[:, 1]); side = np.abs(((th / (2 * np.pi) * 8) % 1) - .5) * 2                            # eight sides, a rib at every corner
        R = R * (.92 + .10 * side ** 2 + .16 * np.clip(side - .74, 0, 1) * (y / t < .73) * 4 * .5)
        slit = (side < .30) * (np.abs(((y / t * 9) % 1) - .5) < .33) * (y / t > .08) * (y / t < .72); R = R - slit * r * .16
        d = (q - R) * .8
        for k in range(8 if r > .06 else 0):                                                                                            # pinnacles round the first setback
            a_ = (k + .0) * np.pi / 4 - x * 5 * 0; pu, pv = np.cos(a_) * r * 1.0, np.sin(a_) * r * 1.0; hp = (y / t - .30) * t / (r * 1.5); d = np.minimum(d, np.maximum((np.hypot(u - pu, v - pv) - r * .16 * np.clip(1 - hp, 0, 1)) * .8, .26 * t - y))
        if broken: d = np.maximum(d, (y - t * .74 + u * 1.3 + n[sl] * .09) * .6)
        F[sl] = np.minimum(F[sl], d)
    for x0, x1, y, z in ((-.02, .20, .50, 0), (-.24, -.46, .47, .01), (.20, .41, .36, 0), (.41, .63, .44, .02), (-.46, -.66, .30, .01), (-.02, -.24, .66, .03)):      # bridges, some with the middle gone
        lo, hi = min(x0, x1), max(x0, x1); w = (X - lo) / (hi - lo); arch = y - .05 * (2 * w - 1) ** 2 - .012; d = np.maximum(np.maximum(np.abs(Z - z) - .014, np.abs(Y - y) - .010), np.maximum(lo - X, X - hi)); under = np.maximum(np.maximum(np.abs(Z - z) - .011, np.maximum(arch - Y - .0 * w, Y - y)), np.maximum(lo - X, X - hi))
        if y in (.36, .30): d = np.maximum(d, .05 - np.abs(w - .55) * (hi - lo) + n * .03)
        F = np.minimum(F, d)
    F = F + np.clip(n - .5, 0, .4) * .07 + n2 * .0016
    return solid(F, [a[0] for a in ax], h, .35)


def broken_stair(h=.10):
    """Thirty steps of a great stair down a slope, in metres: 9 m down over 18 m, 6 m wide, hollowed by feet, one side fallen away."""
    ax = [np.arange(lo, hi + h, h) for lo, hi in ((-4.1, 4.1), (-10.9, 1.3), (-1.2, 19.2))]; X, Y, Z = grid(ax)
    n = noise(ax, .55, 31, 3); fine = noise(ax, 2.4, 33, 3); k = np.clip(np.floor(Z / .6), 0, 30); off = np.sin(k * 7.1) * .05
    slab = np.floor((X + np.sin(k * 3.7) * .9) / 1.55); tilt = np.sin(slab * 5.3 + k * 2.9); u = (X + np.sin(k * 3.7) * .9) / 1.55 - slab
    top = -k * .30 + tilt * .035 + (np.abs(tilt) > .93) * -.16 - .10 * np.exp(-(X / 1.3) ** 2) + (u - .5) * tilt * .05
    edge = np.clip(((Z / .6) % 1) - .82, 0, .18) * .35                                                    # rounded noses
    F = (Y - top + edge) * .8; F = np.maximum(F, .012 - (np.minimum(u, 1 - u)) * 1.55 + np.clip(top - .12 - Y, 0, 1) * 4) if False else F + np.clip(.035 - np.minimum(u, 1 - u) * 1.55, 0, .035) * 1.6
    slope = -Z * .5
    side = np.abs(X + off) - 3.05 - n * .35
    F = np.maximum(F, side); F = np.maximum(F, slope - 1.5 - Y)
    for s, gone in ((-1, (-2., 5.2)), (1, (-2., 7.4)), ):                                              # low walls beside it, broken through
        w = np.maximum(np.abs(X - s * 3.35) - .34 - fine * .03, np.maximum(slope - 1.5 - Y, Y - slope - .42 - .10 * np.sin(np.floor(Z / 1.9) * 4.)))
        cap = np.maximum(np.abs(X - s * 3.35) - .44, np.abs(Y - slope - .42) - .09); w = np.minimum(w, cap); w = w + np.clip(.05 - np.abs(((Z / 1.9) % 1) - .5) * 0 - np.minimum((Z / 1.9) % 1, 1 - (Z / 1.9) % 1) * 1.9, 0, .05)
        g = np.minimum(Z - gone[0], gone[1] - Z) + n * .8; w = np.maximum(w, g + 1e-3); F = np.minimum(F, w)
    F = np.maximum(F, np.maximum(-Z - .9 + n * .3, Z - 18.6 + n * .4)); bite = np.clip(n - .42, 0, .5) * .9; F = F + bite + np.abs(fine) * .022
    P, N, I, cav = solid(F.astype(np.float32), [a_[0] for a_ in ax], h, .45); return P, N, I, cav


def ring_terrace(h=.045):
    """The landing at the head of the stair, in metres: cracked flags with a great ring of signs cut into them, one lip fallen away."""
    ax = [np.arange(lo, hi + h, h) for lo, hi in ((-7.6, 7.6), (-.75, .75), (-6.4, 4.4))]; X, Y, Z = grid(ax); n = noise(ax, .5, 51, 3); fine = noise(ax, 3., 53, 3); m = noise(ax, 1.2, 55, 2)
    row = np.floor((Z + 20) / 1.25); u = (X + 40 + (row % 2) * .9 + np.sin(row * 5.) * .3) / 1.8; k = np.floor(u); u = u - k; v = (Z + 20) / 1.25 - row; q = np.sin(k * 12.9 + row * 78.2) * 43758.5; q = q - np.floor(q); q2 = np.sin(k * 39.3 + row * 11.1) * 9758.5; q2 = q2 - np.floor(q2)
    top = (q - .5) * .07 + (u - .5) * (q2 - .5) * .10 + (v - .5) * (q - .5) * .08 - (q2 > .90) * .22
    joint = np.minimum(np.minimum(u, 1 - u) * 1.8, np.minimum(v, 1 - v) * 1.25) + m * .03; top = top - np.clip(.03 - joint, 0, .03) * 1.0
    r = np.hypot(X, Z + .6); th = np.arctan2(Z + .6, X)
    for R in (4.35, 3.15, 1.15): top = top - 0
    c = th / (2 * np.pi) * 26; i_ = np.floor(c); a = (c - i_ - .5) * 2 * np.pi / 26 * 3.75; b = r - 3.75; t = np.take(np.array([.0, .8, -.7, 1.4, .3, -1.2, .6]), (i_ * 5 % 7).astype(int)); w = a * np.cos(t) + b * np.sin(t)
    sign = np.minimum(np.abs(w) - .075, np.abs(np.hypot(a * 1.3, b) - .28) - .07); top = top - 0 * (np.abs(b) < .44)
    ray = np.abs(((th / (2 * np.pi) * 8) % 1) - .5) * r; top = top - 0 * (r > 1.3) * (r < 3.0)
    crack = 0; top = top - crack + fine * .012
    F = (Y - top) * .8; F = np.maximum(F, np.abs(X) - 7.0 + n * 1.3); F = np.maximum(F, -Z - 5.8 + n * .9); F = np.maximum(F, Z - 3.6 + n * .5 - .55 * np.clip(np.abs(X + 2.) - 3.4, 0, 3) * 0); F = np.maximum(F, -.62 - Y)
    return solid(F.astype(np.float32), [a_[0] for a_ in ax], h, .4)


ALL = {"weeper": (weeper, 110000, 700), "weeper_fallen": (weeper_fallen, 40000, 500), "weeper_face": (weeper_face, 60000, 200), "broken_ring": (broken_ring, 26000, 500), "dead_city": (dead_city, 30000, 200), "broken_stair": (broken_stair, 30000, 200), "ring_terrace": (ring_terrace, 60000, 200)}

if __name__ == "__main__":      # a picture: every corner drawn as a dot, nearest wins, lit from one side
    from PIL import Image
    P, N, I, cav = weeper(); H = 1000; s = H / 2.5; W = 620; im = []
    T = P[I].mean(1); 
    for yaw in (0., .7):
        c, q = np.cos(yaw), np.sin(yaw); pts = np.concatenate([P, T, P[I[:, [0, 1]]].mean(1), P[I[:, [1, 2]]].mean(1)]); nn = np.concatenate([N, N[I[:, 0]], N[I[:, 0]], N[I[:, 1]]]); cc = np.concatenate([cav, cav[I[:, 0]], cav[I[:, 0]], cav[I[:, 1]]])
        x = pts[:, 0] * c + pts[:, 2] * q; z = -pts[:, 0] * q + pts[:, 2] * c; nx = nn[:, 0] * c + nn[:, 2] * q; nz = -nn[:, 0] * q + nn[:, 2] * c
        l = np.clip(nx * .62 + nn[:, 1] * .55 + nz * .45, 0, 1) * .85 + .12; l = l * (.35 + .65 * cc)
        u = np.clip((x * s + W / 2).astype(int), 0, W - 1); v = np.clip((H - (pts[:, 1] + .15) * s).astype(int), 0, H - 1)
        o = np.argsort(z); g = np.zeros((H, W)); g[v[o], u[o]] = l[o]; im.append(g)
    Image.fromarray((np.concatenate(im, 1) * 255).astype(np.uint8)).save(sys.argv[1]); print(len(P), len(I))
