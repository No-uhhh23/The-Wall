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


def weeper(h=.0085):
    a = Animal("weeper"); add = lambda s, k=.04, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    # The robe: narrow at the waist, spread and heavy at the foot, one knee pressing through it.
    add(Loft([(0, -.14, .02, .47, .40, .40), (0, .10, .02, .40, .33, .33), (0, .45, .01, .285, .23, .23), (0, .80, .0, .205, .165, .165), (0, 1.04, -.005, .172, .128, .128),
              (0, 1.24, .0, .198, .138, .138), (0, 1.42, -.01, .215, .120, .120), (0, 1.52, .0, .13, .085, .085)]), .05)
    add(Loft([(.09, .95, .06, .08, .08, .08), (.12, .62, .20, .085, .085, .085), (.13, .30, .20, .07, .07, .07), (.13, .0, .20, .06, .06, .06)]), .12)
    for s in (-1, 1): add(Ball((s * .205, 1.435, -.01), (.085, .075, .085)), .07)                    # shoulders
    add(Rod((0, 1.46, .0), (0, 1.63, .045), .062, .056), .05)                                         # neck, bent forward
    # The head under its veil: brow, nose, cheekbones, lips and chin press through the cloth.
    hc = A((0, 1.715, .085)); p = .42; c, s_ = np.cos(p), np.sin(p)
    at = lambda x, y, f: tuple(hc + A((x, y * c - f * s_, f * c + y * s_)) * A((1, 1, 1)))              # head's own axes, chin toward the chest
    at = lambda x, y, f: (x, hc[1] + y * c - f * s_, hc[2] + f * c + y * s_)
    add(Ball(at(0, .025, -.02), (.096, .118, .120), -p), .05)
    add(Ball(at(0, -.055, .035), (.070, .085, .075), -p), .04)
    for s in (-1, 1):
        add(Ball(at(s * .042, .014, .104), (.026, .016, .018)), .012, True)                            # sockets
        add(Ball(at(s * .041, .010, .090), (.021, .013, .014)), .008)                                  # closed eyes
        add(Ball(at(s * .050, -.022, .078), (.026, .020, .024)), .022)
        add(Rod(at(s * .010, .040, .111), at(s * .064, .036, .088), .0105), .014)                      # brow
    add(Rod(at(0, .034, .110), at(0, -.026, .138), .0095, .0145), .014); add(Ball(at(0, -.032, .128), (.021, .011, .014)), .012)
    add(Rod(at(-.020, -.060, .112), at(.020, -.060, .112), .0085), .008); add(Rod(at(-.016, -.076, .108), at(.016, -.076, .108), .0095), .008)
    add(Rod(at(-.026, -.068, .118), at(.026, -.068, .118), .0035), .005, True)
    add(Ball(at(0, -.106, .086), (.026, .020, .024)), .022)
    # A crown of broken points holds the veil.
    for k in range(9):
        th = (k - 4) * .40; ln = (.075, .13, .06, .15, .19, .10, .16, .05, .11)[k]
        b = at(.104 * np.sin(th), .070, .108 * np.cos(th) - .012); t = at(.128 * np.sin(th), .070 + ln, .130 * np.cos(th) - .02)
        add(Rod(b, t, .0135, .0035), .010)
    # The veil falls from it over the shoulders and down her back.
    for s in (-1, 1):
        add(Loft([(s * .062, 1.80, .02, .055, .07, .07), (s * .108, 1.66, -.02, .040, .10, .10), (s * .165, 1.50, -.05, .060, .11, .11), (s * .225, 1.25, -.085, .055, .10, .10), (s * .250, .95, -.11, .045, .085, .085), (s * .262, .66, -.125, .020, .05, .05)]), .045)
    add(Loft([(0, 1.80, -.05, .085, .06, .06), (0, 1.55, -.11, .16, .06, .06), (0, 1.15, -.15, .20, .05, .05), (0, .6, -.21, .24, .05, .05), (0, .1, -.33, .28, .05, .05)]), .05)
    # Arms held out, wide sleeves hanging from them; hands cupped together.
    for s in (-1, 1):
        S, E, W = A((s * .215, 1.405, .02)), A((s * .262, 1.125, .150)), A((s * .078, 1.165, .372))
        add(Rod(S, E, .066, .058), .05); add(Rod(E, W, .056, .038), .03)
        for t in np.linspace(0, .92, 9):                                                              # the sleeve, deepest under the elbow
            q = E + (W - E) * t; d = .40 * (1 - t) ** 1.15 + .055
            add(Loft([(q[0], q[1] + .02, q[2], .036, .034, .034), (q[0] + s * .012, q[1] - d * .5, q[2] - .012, .030, .030, .030), (q[0] + s * .02, q[1] - d, q[2] - .02, .012, .016, .016)]), .034)
        fw = (W - E) / np.linalg.norm(W - E)
        add(Rod(W - fw * .02, W + fw * .035, .026, .030), .012)
        P = A((s * .044, 1.160, .420)); add(Ball(P, (.044, .020, .050)), .020)                         # palm
        for i in range(4):
            o = P + A((s * (.030 - i * .018), .004, .040)); m = o + A((-s * .003, .016, .036)); e = m + A((-s * .004, .034, .014))
            add(Rod(o, m, .0115, .0105), .006); add(Rod(m, e, .0105, .0075), .004)
            add(Ball(m, (.0118,) * 3), .003)
        o = P + A((s * .044, .010, -.012)); m = o + A((s * .012, .030, .024)); add(Rod(o, m, .0130, .0115), .008); add(Rod(m, m + A((-s * .010, .026, .020)), .0112, .0080), .004)
    def relief(ax, F):
        X, Y, Z = grid(ax); th = np.arctan2(X, Z + .02); n = noise(ax, 2.0, 41, 3); n2 = noise(ax, 5.5, 47, 2)
        head = ss(1.60, 1.66, Y) * ss(.0, .06, Z); hands = ss(.33, .38, Z) * ss(1.08, 1.13, Y)
        front = ss(-.1, .15, Z)
        down = ss(1.08, .25, Y)
        # Robe: deep pipes that open toward the hem, some dying out, bent by the knee and by the wind.
        ph = th * 9.0 + n * 1.35 + Y * 1.1 + .55 * np.sin(Y * 3.1 + th)
        pipe = np.abs(np.sin(ph)) ** .62 - .66
        small = np.abs(np.sin(ph * 2.35 + 1.1 + n * 1.2)) ** .7 - .6
        robe = (pipe * .050 + small * .017 * ss(-.2, .4, n)) * down
        # Bodice: cloth drawn in thin swags toward the girdle.
        torso = ss(.98, 1.10, Y) * ss(1.50, 1.38, Y) * ss(.20, .15, np.abs(X))
        swag = np.sin((Y * 52 + 46 * X ** 2 * 6 + n * 2.4)) * .0065 * torso
        girdle = np.exp(-((Y - 1.045 + .03 * np.cos(th)) / .020) ** 2) * .012 * ss(.21, .18, np.hypot(X, Z))
        # Veil and sleeves: long pulls that hang straight down from where the cloth is held.
        hang = ss(.12, .20, np.abs(X)) * ss(.60, .75, Y) * ss(1.70, 1.50, Y) * (1 - hands)
        pull = (np.abs(np.sin(X * 74 + Z * 52 + n * 2.6)) ** .7 - .6) * .013 * hang
        back = (np.abs(np.sin(X * 34 + n * 2.0)) ** .7 - .6) * .022 * ss(-.08, -.16, Z) * ss(1.75, 1.5, Y)
        face = (np.sin(X * 95 + Y * 14 + n2 * 2.0) * .0011) * head
        G = F - (robe + swag + pull + back) * (1 - head) * (1 - hands) - girdle + face
        # Age: beds in the stone, cracks, whole flakes gone, one side of her split open.
        beds = noise(ax, 1.2, 63, 2, (.4, 6, .4)) * .0055
        crack = np.clip(.045 - np.abs(noise(ax, 1.9, 71, 3)), 0, .045) * .42 * (1 - head * .6)
        chip = np.clip(noise(ax, 4.2, 77, 2) - .52, 0, .25) * .11 * (1 - head) * (1 - hands)
        grain = noise(ax, 16, 80, 2) * .0014
        G = G + beds + crack + chip + grain
        d = (X * -.80 + Y * .42 + Z * .10) - .845 + noise(ax, 3.0, 85, 3) * .050                        # her right shoulder has come away
        G = np.maximum(G, d * .8)
        return G - F
    return mesh(a, h, (-.60, -.14, -.46), (.60, 1.98, .60), relief, soft=.45)


ALL = {"weeper": (weeper, 64000, 700)}

if __name__ == "__main__":      # a picture: every corner drawn as a dot, nearest wins, lit from one side
    from PIL import Image
    P, N, I, cav = weeper(); H = 1000; s = H / 2.2; W = 620; im = []
    T = P[I].mean(1); 
    for yaw in (0., .7):
        c, q = np.cos(yaw), np.sin(yaw); pts = np.concatenate([P, T, P[I[:, [0, 1]]].mean(1), P[I[:, [1, 2]]].mean(1)]); nn = np.concatenate([N, N[I[:, 0]], N[I[:, 0]], N[I[:, 1]]]); cc = np.concatenate([cav, cav[I[:, 0]], cav[I[:, 0]], cav[I[:, 1]]])
        x = pts[:, 0] * c + pts[:, 2] * q; z = -pts[:, 0] * q + pts[:, 2] * c; nx = nn[:, 0] * c + nn[:, 2] * q; nz = -nn[:, 0] * q + nn[:, 2] * c
        l = np.clip(nx * .62 + nn[:, 1] * .55 + nz * .45, 0, 1) * .85 + .12; l = l * (.35 + .65 * cc)
        u = np.clip((x * s + W / 2).astype(int), 0, W - 1); v = np.clip((H - (pts[:, 1] + .15) * s).astype(int), 0, H - 1)
        o = np.argsort(z); g = np.zeros((H, W)); g[v[o], u[o]] = l[o]; im.append(g)
    Image.fromarray((np.concatenate(im, 1) * 255).astype(np.uint8)).save(sys.argv[1]); print(len(P), len(I))
