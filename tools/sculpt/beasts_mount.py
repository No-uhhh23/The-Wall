"""The hidden mounts: beasts you find, beat and then ride. The one you fight and
the one you ride are the same body, so these carry what both need: long necks
in two joints, wings with fingers that fold, and a clear back for a saddle.

The dragon (aldervane), the manticore (azkar), the stag (hoarking), the cat (umbrel).
"""
from beasts_quad import *

lerp = lambda a, b, t: A(a) * (1 - t) + A(b) * t
T = lambda p, w, u=None, d=None: tuple(p) + (w, u if u is not None else w, d if d is not None else (u if u is not None else w))


def joint(s, key, after, at):
    """A pivot let into a chain: `key` hangs on `after`, and what hung there hangs on `key`."""
    out = {}
    for k, (p, v) in s.pivots.items():
        out[k] = (key if p == after and k != "jaw" else p, v)
        if k == after: out[key] = (after, A(at))
    s.pivots = out


def near(s, p, *bones):
    """The skin vertex closest to p (on these bones, if any are named)."""
    m = np.where(s.isin(*bones))[0] if bones else np.arange(len(s.P)); return m[np.argmin(np.linalg.norm(s.P[m] - A(p), axis=1))]


# ------------------------------------------------------------------- wings
class Wing:
    """A bat's arm: shoulder, elbow, wrist and four fingers with skin between.

    Joints: wing_* (upper arm), wing_*_arm (forearm), wing_*_tip (wrist),
    wing_*_f0..3. Rest is spread flat; scripts/mobs/mob_wings.gd folds it."""
    ANG = (4, 31, 58, 86)

    def __init__(s, b, at, el, wr, ln, back, ang=None):
        s.b, s.S, s.E, s.W, s.back = b, A(at), A(el), A(wr), A(back); s.ln = ln
        s.d = [unit((np.cos(np.radians(a)), .05 - .001 * a, -np.sin(np.radians(a)))) for a in (ang or s.ANG)]
        for sd, sg in (("l", -1), ("r", 1)):
            m = V3(sg, 1, 1); w = "wing_" + sd; b.pivot(w, "body", s.S * m); b.pivot(w + "_arm", w, s.E * m); b.pivot(w + "_tip", w + "_arm", s.W * m)
            for i in range(4): b.pivot(w + "_f%d" % i, w + "_tip", s.W * m)
        b.meta["wings"] = list(map(float, ang or s.ANG))

    def arm(s, r, k=.03):
        """Real arm muscles, melted into the shoulder."""
        b, S, E, W = s.b, s.S, s.E, s.W
        b.add("wing_*", L([T(S - (E - S) * .12, r * 1.5, r * 1.7), T(lerp(S, E, .35), r * 1.25, r * 1.45), T(lerp(S, E, .75), r * .85, r * .95), T(E, r * .85, r * .85)]), k)
        b.add("wing_*_arm", L([T(E, r * .85, r * .85), T(lerp(E, W, .25), r * .90, r * .95), T(lerp(E, W, .7), r * .55, r * .58), T(W, r * .60, r * .60)]), k * .7)

    def skin(s, r, bone, web, edge, vein, sag=.055, scallop=.20, ragged=0.):
        """The fingers, the skin between them, and the thumb claw."""
        b, W, rg = s.b, s.W, s.b.rng; b.meta["veins"] = True
        tip = [W + d * l for d, l in zip(s.d, s.ln)]
        curve = lambda i, t: lerp(W, tip[i], t) + V3(0, 1, 0) * s.ln[i] * (.10 * np.sin(np.pi * t) - .03 * t) + V3(0, 0, -1) * s.ln[i] * .10 * t * t * (1 - i / 4)
        for i in range(4):
            q = [curve(i, t) for t in (0, .33, .36, .39, .68, .71, .74, 1.)]; rr = [r * .60, r * .40, r * .50, r * .38, r * .28, r * .36, r * .24, .002]
            b.tube([tuple(p) + (w * (1 - .1 * i),) for p, w in zip(q, rr)], "wing_*_f%d" % i, bone, dark(bone, .3), SKIN, sides=6, n=22, mirror=True)
        b.spike(W + V3(0, r * .3, r * .2), (.25, .35, 1), r * .42, r * 3.2, "wing_*_tip", dark(bone, .45), (.05, .04, .04), bend=(0, -r * .9, 0), mirror=True, sides=6)
        def paint(G, u, v, seams=()):
            """u: across the panel 0..1, v: out to the free edge 0..1."""
            C = web[None] * (1 - v)[:, None] + A(edge)[None] * v[:, None]
            side = .5 + .5 * np.cos((v * 7 - np.abs(u - .5) * 5) * 2 * np.pi); C = C * (1 - .22 * (side > .72))[:, None]           # side veins, like a leaf's
            C = np.where((np.abs(u - .5) < .07)[:, None], mix(C, vein, .5), C); C = np.where((v > .93)[:, None], C * .55, C); return np.clip(C, 0, 1)
        def panel(fn, wf, nr, nc, seed):
            rough = rg.uniform(-1, 1, nc) * ragged; rough = np.where(rough > 0, rough * .4, rough); rough[[0, -1]] = 0; G, uu, vv, B = [], [], [], []
            for i in range(nr):
                for j in range(nc): v, u = i / (nr - 1), j / (nc - 1); G.append(fn(u, v * (1 + rough[j] * v ** 6)) + V3(0, .0045 * np.sin(u * 30 + seed) * v ** .5 * np.sin(np.pi * u) * (1.4 - v), 0)); uu.append(u); vv.append(v); B.append(wf(u, v))
            G, uu, vv = A(G), A(uu), A(vv); b.sheet(G.reshape(nr, nc, 3), lambda i: {k: w for k, w in B[i % len(B)].items() if w > .004} or {"body": 1}, web, cols=paint(G, uu, vv), mirror=True, open_=1.)
        for i in range(3):
            fn = lambda u, v, i=i: (lerp(curve(i, v), curve(i + 1, v), u) - W) * (1 - scallop * np.sin(np.pi * u) * v ** 2) + W + V3(0, 1, 0) * sag * np.sin(np.pi * u) * v * s.ln[i] * 1.2
            panel(fn, lambda u, v, i=i: {"wing_*_f%d" % i: 1 - u, "wing_*_f%d" % (i + 1): u}, 16, 15, i)
        def armline(u): return lerp(W, s.E, u / .5) if u < .5 else lerp(s.E, s.S, (u - .5) / .5)
        def trail(u): return lerp(tip[3], s.back, u) * 1.
        def fn(u, v):
            a, e = armline(u), trail(u); e = e + (lerp(W, s.S, u) - e) * scallop * 1.15 * np.sin(np.pi * u); p = lerp(a, e, v)
            if u < .12: p = lerp(curve(3, v), p, u / .12)
            return p + V3(0, 1, 0) * sag * np.sin(np.pi * min(u, .999)) * np.sin(np.pi * min(v * .8, 1)) * s.ln[3]
        def wf(u, v):
            k = (1 - v) * ss(0, .14, u); arm = "wing_*_arm" if u < .5 else "wing_*"; o = {"wing_*_f3": (1 - k) * (1 - u), "body": (1 - k) * u}
            if .4 < u < .6: t = (u - .4) / .2; o["wing_*_arm"] = k * (1 - t); o["wing_*"] = k * t
            else: o[arm] = o.get(arm, 0) + k
            return o
        panel(fn, wf, 16, 25, 4)
        G = []                                                                       # the small sail before the elbow
        for i in range(4):
            for j in range(9): u, v = j / 8, i / 3; a = armline(1 - u); f = lerp(s.S + V3(0, .02, .02), W, u) + V3(0, 0, -.06) * np.sin(np.pi * u); G.append(lerp(a, f, v))
        b.sheet(A(G).reshape(4, 9, 3), lambda i: {"wing_*": 1 - ss(.3, .7, (i % 9) / 8), "wing_*_arm": ss(.3, .7, (i % 9) / 8) + 1e-3}, web, cols=np.tile(web * .85, (36, 1)), mirror=True, open_=1.)


# ------------------------------------------------------------------ the dragon
def aldervane(d):
    """A dragon that is one autumn from end to end: green still at the throat, gold over the shoulders, copper on the back,
    crimson down the tail, every leaf in its row like a hawk's feather. Birch bark under it, and late blossom in its horns."""
    s = Quad("aldervane", d, surf=SCALE, nod=-.16, neck_y=.30, neck_up=.80, neck_out=.62, stance=.74, cracks=.12, claws=1.25)
    hide, bel, copper, gold, horn, moss = V3(.135, .098, .066), V3(.48, .345, .185), V3(.335, .150, .055), V3(.66, .42, .13), V3(.27, .205, .145), V3(.215, .235, .085); birch, green, red = V3(.70, .655, .56), V3(.235, .330, .075), V3(.47, .065, .040)
    s.c.update(skin=hide, belly=bel); r = s.rng; bx, by, bz, y, nk = s.bx, s.by, s.bz, s.y0, s.nk; hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H
    m1 = s.NB + V3(0, .30 * nk, .42 * nk); m2 = s.NB + V3(0, .60 * nk, .53 * nk); joint(s, "neck2", "neck", m1)
    s.trunk(hump=.06, tuck=.30, rump=.94, chest=1.10); s.limbs(1.06, low=dark(hide, .25), claw=(.085, .07, .06), paw=1.12); s.use(hide, SCALE, .12, 0)
    s.add("body", L([(0, y - .30 * by, .80 * bz, .07, .20, .26), (0, y - .55 * by, .45 * bz, .09, .20, .22), (0, y - .45 * by, .05 * bz, .06, .15, .15)]), .08)                               # keel of the breast
    s.add("body", L([(bx * .45, y + .64 * by, .62 * bz, .10, .11, .12), (bx * .74, y + .55 * by, .36 * bz, .11, .14, .14), (bx * .60, y + .55 * by, -.10 * bz, .06, .08, .08)]), .07)
    a = A0 = V3(0, y + .10 * by, .62 * bz); w0, w1 = bx * .72, hx * .98
    s.add("neck", L([T(a, w0, by * .80, by * .82), T(s.NB + V3(0, .02, .02), bx * .56, by * .58, by * .62), T(m1, bx * .42, by * .44, by * .46)]), .07)
    s.add("neck2", L([T(m1, bx * .42, by * .44, by * .46), T(m2, w1 * .92, by * .37, by * .38), T(s.P0 + V3(0, .0, -.02), w1 * .78, hy * .90, hy * .95)]), .04)
    line = [s.NB, m1, m2, s.P0]                                                      # rings of the throat
    for i in range(15):
        t = i / 14 * 2.9; k = min(int(t), 2); c = lerp(line[k], line[k + 1], t - k); f = unit(line[k + 1] - line[k]); n = V3(0, -f[2], f[1]); wd = np.interp(t, [0, 1, 2, 3], [bx * .56, bx * .42, w1 * .92, w1 * .78]); dn = np.interp(t, [0, 1, 2, 3], [by * .62, by * .46, by * .38, hy * .92])
        s.use(birch * (.86 + .14 * (i % 2)), BARK, .0); s.add("neck" if t < 1 else "neck2", Chain([tuple(c + V3(x * wd * .72, 0, 0) + n * dn * (.97 - .30 * x * x)) + (.026 - .010 * x * x,) for x in np.linspace(-1, 1, 7)]), .016)
    for i in range(8): z = (.72 - i * .20) * bz; s.use(mix(birch, bel, i / 9.), BARK, .0); s.add("body", Chain([(x * bx * .58, y - by * (float(np.interp(z / bz, [-.7, -.48, -.06, .34, .72], [.58, .62, .64, 1.08, .92])) - .28 * x * x), z - .03 * x * x, .046 - .016 * x * x) for x in np.linspace(-1, 1, 7)]), .018)
    # the head: long, lean, a hawk's brow
    s.use(hide, SCALE, .05); a = .72 * hz
    s.add("head", L([R(-.85 * hz, .02 * hy, .70 * hx, .74 * hy, .74 * hy), R(-.20 * hz, .16 * hy, .98 * hx, .84 * hy, .72 * hy), R(.38 * hz, .10 * hy, .74 * hx, .66 * hy, .50 * hy), R(a + .30 * sn, -.05 * hy, .50 * hx, .42 * hy, .38 * hy), R(a + .80 * sn, -.10 * hy, .43 * hx, .38 * hy, .34 * hy), R(a + 1.20 * sn, -.22 * hy, .27 * hx, .28 * hy, .24 * hy)]), .02)
    s.add("head", L([R(-.10 * hz, .82 * hy, .10 * hx, .12 * hy, .2 * hy, .64 * hx), R(.30 * hz, .70 * hy, .15 * hx, .15 * hy, .2 * hy, .66 * hx), R(.72 * hz, .34 * hy, .08 * hx, .08 * hy, .12 * hy, .40 * hx)]), .016)
    s.add("head", L([R(.45 * hz, .50 * hy, .11 * hx, .09 * hy, .2 * hy), R(a + 1.05 * sn, .22 * hy, .11 * hx, .10 * hy, .2 * hy)]), .015); s.add("head", Ball(H(-.08 * hz, -.22 * hy, .70 * hx), (.32 * hx, .46 * hy, .44 * hz), s.ang), .025)
    s.add("head", L([R(.0, -.30 * hy, .09 * hx, .10 * hy, .10 * hy, .84 * hx), R(a, -.26 * hy, .09 * hx, .08 * hy, .10 * hy, .54 * hx), R(a + .8 * sn, -.30 * hy, .07 * hx, .07 * hy, .08 * hy, .40 * hx)]), .012)                                   # the lip line
    s.add("head", Ball(H(a + 1.02 * sn, .12 * hy, .22 * hx), (.14 * hx, .13 * hy, .18 * hx), s.ang), .012)
    s.add("jaw", L([R(-.20 * hz, -.64 * hy, .68 * hx, .28 * hy, .28 * hy), R(.35 * hz, -.74 * hy, .50 * hx, .18 * hy, .20 * hy), R(a + .55 * sn, -.68 * hy, .35 * hx, .14 * hy, .17 * hy), R(a + 1.05 * sn, -.64 * hy, .26 * hx, .13 * hy, .18 * hy)]), .014)
    s.mouth(.0, a + 1.6 * sn, -.48 * hy, 1.4 * hx, .012, .05 * hy); s.use(dark(hide, .7), SKIN); s.add("head", Ball(H(a + 1.10 * sn, .13 * hy, .27 * hx), (.05 * hx, .06 * hy, .09 * hx)), .005, cut=True); s.use(hide, SCALE)
    s.eye_at(.30 * hz, .40 * hy, .66 * hx, .145 * hx, (.80, .20, .58), 1.25); s.fangs(a + 1.04 * sn, -.40 * hy, -.56 * hy, .29 * hx, .30 * hy, 10, .72, .1 * hz); s.tongue(.1 * hz, a + .95 * sn, -.54 * hy, .18 * hx); s.at_mouth = H(a + sn, -.4 * hy)
    # wings
    S = V3(bx * .66, y + by * .70, bz * .40); E = S + V3(.44, .12, -.30); W_ = E + V3(.66, .10, .42); wing = Wing(s, S, E, W_, (1.75, 1.72, 1.52, 1.25), (bx * .55, y + by * .50, -bz * .62)); s.use(hide, SCALE, .05, 0); wing.arm(.062)
    s.tail(6, bx * .50, .13, .16); F0, K0 = list(s.F), list(s.K); s.go(.0125, 21000); P, N = s.P, s.N
    s.shade(copper * .8, ss(.05, .75, N[:, 1]) * .55 * (s.code // 16 == SCALE) * ~s.isin("jaw")); s.shade(moss, ss(.55, .95, N[:, 1]) * s.isin("body") * .5); s.shade(copper, s.isin("head") * ss(.3, .9, N[:, 1]) * .5)
    wing.skin(.062, V3(.20, .135, .090), V3(.50, .255, .050), V3(.50, .075, .035), V3(.72, .50, .16), ragged=.10, scallop=.30)
    bk = s.code // 16 == BARK; s.shade(V3(.10, .08, .07), bk * ss(.60, .68, s.noise(1., 3, (5, 34, 34))) * .85)                       # the dark ticks of birch

    def leaf(p, n, f, ln, w, bone, c, lift=.10, e=gold): leaf_tile(s, p, n, f, ln, w, bone, c, e, lift)
    year = [(0., green), (.22, mix(green, gold, .55)), (.40, V3(.80, .47, .09)), (.58, V3(.66, .28, .05)), (.78, copper * 1.1), (1., red)]
    def hue(t): t = float(np.clip(t, 0, 1)); return A([np.interp(t, [q[0] for q in year], [q[1][k] for q in year]) for k in range(3)])
    def lay(t0, t1, ln, wd, lift=.10):
        def fn(p, n, fl, bone, t, a_, row):
            w = t0 + (t1 - t0) * t; k = abs(a_) / 2.; c = hue(w + r.normal() * .035) * (.92 - .22 * k) * r.uniform(.86, 1.08); q = ln(t) if callable(ln) else ln
            leaf_tile(s, p, n, unit(fl + V3(p[0], 0, 0) * .25 - V3(0, .45, 0) * k), q * r.uniform(.94, 1.08), q * wd, bone, c, light(hue(w - .20), .28), lift, 1.)
        return fn
    dock = s.T[0]; z_ = P[:, 2]; w_ = np.interp(z_, [s.T[-1][2], dock[2], .3 * bz, bz], [1., .74, .44, .34]) + (s.noise(9., 4) - .5) * .12        # its own scales, a year's colours from the breast to the tail
    yr = np.stack([np.interp(w_, [q[0] for q in year], [q[1][k] for q in year]) for k in range(3)], 1) * (.44 + .40 * s.noise(21., 8))[:, None]; m_ = (s.code // 16 == SCALE) * s.isin("body", "tail", "fl_u", "fr_u", "hl_u", "hr_u", "fl_l", "fr_l", "hl_l", "hr_l") * ss(-.55, .10, N[:, 1] + .4 * np.abs(N[:, 0])) * ss(K0[2][1] * .5, K0[1][1], P[:, 1] + (s.noise(8., 6) - .5) * .25)
    s.C = s.C * (1 - m_[:, None]) + yr * m_[:, None]; s.shade(moss, ss(.72, .98, N[:, 1]) * s.isin("body") * .35)
    rows_of(s, ("neck", "neck2"), [A0 + V3(0, .02, .06), s.NB, m1, m2, s.P0 + V3(0, 0, -.03)], 21, 13, 2.05, lay(.38, .04, lambda t: .165 - .062 * t, .50), taper=lambda t: 1 - .30 * t)
    line = [s.NB, m1, m2, s.P0]
    # crest: tall leaves stood on edge down the spine, none where a rider sits
    def crest(p, h, bone, back=.7, c=None):
        c = hue(float(np.interp(p[2], [s.T[-1][2], dock[2], .3 * bz, s.P0[2]], [1., .72, .42, .06]))) * 1.05 if c is None else c; f = unit(V3(0, back * .55, -1)); up = unit(V3(0, 1, -back)); vs = np.linspace(0, 1, 7); prof = [.55, .95, 1., .88, .66, .36, .02]
        G = [[p - up * h * .10 + up * h * v + f * (u * h * .30 * prof[i]) + V3((.018 * (1 - abs(u)) * (1 - v)), 0, 0) for u in (-1, 0, 1)] for i, v in enumerate(vs)]; C = np.clip([mix(c * (.6 + .5 * v) * (1.2 if u == 0 else 1), gold, ss(.45, 1., v) * .7) for v in vs for u in (-1, 0, 1)], 0, 1)
        for sg in (1, -1): s.shell([[q * V3(sg, 1, 1) for q in row] for row in G], bone, c, CHITIN, thick=.004, C=C, inner=.8)
    ridge = np.where((np.abs(P[:, 0]) < .03) & (N[:, 1] - N[:, 2] * .5 > .3) & s.isin("neck", "body"))[0]
    for k in range(13): t = k / 12 * 2.75 + .12; q = min(int(t), 2); c = lerp(line[q], line[q + 1], t - q) + V3(0, .25, -.2); i = ridge[np.argmin(np.linalg.norm(P[ridge] - c, axis=1))]; crest(P[i], .125 + .055 * np.sin(k / 12 * 3.1), s.dom[i], .9)
    for k, z in enumerate(np.linspace(-.12, -.98, 9)): i = ridge[np.argmin(np.abs(P[ridge, 2] - z * bz))]; crest(P[i], .13 + .05 * np.sin(k / 8 * 3.1), s.dom[i], .8)
    for i in range(s.tn):
        for j in range(3): t = i + j / 3; p = lerp(s.T[i], s.T[i + 1], j / 3); rr = bx * .50 * (1 - .87 * t / s.tn); crest(p + V3(0, rr * .85, 0), .15 * (1 - t / (s.tn * 1.35)), "tail%d" % i, .9)
    e = s.T[-1]; dt = unit(s.T[-1] - s.T[-2]); side = V3(1, 0, 0); tb = "tail%d" % (s.tn - 1)                         # the tail ends in one great leaf
    for sg in (1, -1):
        vs = np.linspace(0, 1, 9); pr = [.10, .45, .86, 1., .95, .78, .52, .25, .01]; G = [[e + dt * (.52 * v - .05) + side * sg * u * .17 * pr[i] * (1 - .10 * (i % 2)) + V3(0, .020 * (1 - u) - .03 * v * v + .02 * u, 0) for u in (0, .5, 1.)] for i, v in enumerate(vs)]
        s.shell(G, tb, red, CHITIN, thick=.008, C=np.clip([mix(red * (.80 + .35 * v) * (1.3 if u == 0 else 1), gold, max(.8 * (u == 1), ss(.6, 1, v) * .6)) for v in vs for u in (0, .5, 1.)], 0, 1), inner=.7)
    # horns that branch like old wood
    def branch(rows, bone="head", n=22, sides=8): s.tube([tuple(H(*q[:3])) + (q[3],) for q in rows], bone, dark(horn, .45), light(horn, .28), BARK, sides=sides, n=n, ridge=.09, mirror=True)
    t_, u_, x_ = hz, hy, hx
    branch([(-.40 * t_, .55 * u_, .48 * x_, .044), (-.95 * t_, 1.15 * u_, .82 * x_, .038), (-1.95 * t_, 1.45 * u_, 1.15 * x_, .029), (-2.95 * t_, 1.95 * u_, 1.30 * x_, .018), (-3.70 * t_, 2.95 * u_, 1.05 * x_, .003)], n=30, sides=9)
    branch([(-1.45 * t_, 1.32 * u_, 1.00 * x_, .023), (-2.05 * t_, 2.15 * u_, 1.35 * x_, .015), (-2.45 * t_, 2.75 * u_, 1.45 * x_, .002)], n=14); branch([(-2.10 * t_, 1.52 * u_, 1.18 * x_, .020), (-2.85 * t_, 1.45 * u_, 1.70 * x_, .013), (-3.45 * t_, 1.90 * u_, 1.95 * x_, .002)], n=14)
    branch([(-.42 * t_, .12 * u_, .82 * x_, .028), (-.95 * t_, .15 * u_, 1.25 * x_, .021), (-1.50 * t_, .50 * u_, 1.45 * x_, .003)], n=14); branch([(-.35 * t_, -.35 * u_, .84 * x_, .020), (-.80 * t_, -.55 * u_, 1.15 * x_, .014), (-1.15 * t_, -.45 * u_, 1.30 * x_, .002)], n=10)
    for k in range(6): p = H((.70 - .22 * k) * hz, -.90 * hy, (.26 + .07 * k) * hx); s.spike(p, (.35, -1, -.8), .013, .055 + .013 * k, "jaw", horn, light(horn, .3), mirror=True)
    for k in range(7): q = near(s, H((-.75 + .10 * k) * hz, (.55 - .19 * k) * hy, .95 * hx), "head"); leaf(P[q], N[q] + V3(.4, 0, 0), V3(.45, .35 - .14 * k, -1), .19 - .008 * k, .040, "head", hue(.10 + .07 * k), lift=.25); leaf(P[q] * MIR, (N[q] + V3(.4, 0, 0)) * MIR, V3(-.45, .35 - .14 * k, -1), .19 - .008 * k, .040, "head", hue(.10 + .07 * k), lift=.25)
    s.spike(H(a + .95 * sn, .24 * hy), s.up - s.fd * .35, .020, .075, "head", horn, light(horn, .3))
    petal = V3(.90, .80, .74)                                                                        # it flowers out of season, only on the horns and the nape
    tips = [(-2.95, 1.95, 1.30), (-3.45, 2.55, 1.15), (-2.35, 2.62, 1.43), (-2.05, 2.15, 1.35), (-3.20, 1.72, 1.85), (-2.70, 1.47, 1.62), (-1.35, .42, 1.40), (-1.95, 1.46, 1.16), (-1.10, 1.22, .90)]
    for q in tips:
        for sg in (1, -1):
            c_ = H(q[0] * hz, q[1] * hy, q[2] * hx) * V3(sg, 1, 1)
            for k in range(r.integers(2, 5)): o = unit(r.normal(size=3) + V3(0, .6, 0)); flower(s, c_ + o * r.uniform(.022, .050), o, r.uniform(.017, .026), "head", mix(petal, V3(.86, .52, .50), r.random() * .6))
            for k in range(3): o = unit(r.normal(size=3) + V3(0, .3, -.4)); s.leaf(c_ + o * .02, o, r.normal(size=3), r.uniform(.05, .08), .032, "head", hue(r.random()), None)
    nape = np.where(s.isin("neck2", "neck") & (N[:, 1] - N[:, 2] * .8 > .75) & (np.abs(P[:, 0]) < .10))[0]
    for i in r.choice(nape, 16): flower(s, P[i] + N[i] * .045, N[i] + r.normal(size=3) * .25, r.uniform(.018, .028), s.dom[i], mix(petal, V3(.86, .52, .50), r.random() * .6))
    s.tufts(170, lambda P, N, b: s.isin("body", "neck") * ss(.5, .95, N[:, 1]), .045, .011, moss, light(moss, .25), lift=.8, jitter=.8, flat=.3, kind=SKIN); return s


def rows_of(s, parts, line, n, across, spread, fn, taper=lambda t: 1.):
    """Lay things in proper rows over a round part: n rows along `line`, `across` in each, out to `spread` radians from the top,
    every other row set half a step over. fn(p, normal, flow, bone, t, k, row) lays one."""
    C = spline([tuple(p) for p in line], 90); Tn = np.gradient(C, axis=0); Tn /= np.linalg.norm(Tn, axis=1)[:, None]; m = np.where(s.isin(*parts))[0]; Q, NQ = s.P[m], s.N[m]; near_ = np.array([((C - q) ** 2).sum(1).argmin() for q in Q])
    for i in range(n):
        t = (i + .5) / n; c = C[int(t * 89)]; f = Tn[int(t * 89)]; up = unit(V3(0, 1, 0) - f * f[1]); on = np.abs(near_ - t * 89) < 90 / n * .8
        if on.sum() < 4: continue
        v = Q[on] - c; an = np.arctan2(v[:, 0], v @ up); idx = np.where(on)[0]; cnt = max(int(across * taper(t)), 3)
        for k in range(cnt + (i % 2)):
            a = ((k + (0 if i % 2 else .5)) / cnt * 2 - 1) * spread; d = np.abs(an - a) + .6 * np.abs(near_[on] - t * 89) / 89
            j = np.argmin(d)
            if d[j] < .25: fn(Q[idx[j]], NQ[idx[j]], -f, s.dom[m[idx[j]]], t, a, i)


def snug(s, tiles, keel=.20, thick=.013):
    """Horn scales that follow the body under them: every corner is set on the skin itself, so none stands off like a leaf.
    tiles: (point, normal, flow, length, half width, bone, colour, colour of the lip)."""
    from scipy.spatial import cKDTree
    us, vs = A([-1, -.55, 0, .55, 1]), A([0, .40, .78, 1.0, 1.05]); wd = A([.62, 1.0, .86, .40, .36]); T = cKDTree(s.P); nu, nv = len(us), len(vs); up = A([-.15, .55, 1.0, 1.0, -.55]); I = [t for i in range(nv - 1) for j in range(nu - 1) for t in ([i * nu + j, i * nu + j + 1, i * nu + j + nu], [i * nu + j + 1, i * nu + j + nu + 1, i * nu + j + nu])]
    by = {}
    for p, n, f, ln, w, bone, c, e in tiles: by.setdefault(bone, []).append((p, n, f, ln, w, c, e))
    for bone, L_s in by.items():
        P_, N_, C_, I_ = [], [], [], []
        for k, (p, n, f, ln, w, c, e) in enumerate(L_s):
            n = unit(n); f = unit(f - n * (f @ n)); x = np.cross(n, f); U, V_ = np.meshgrid(us, vs); g = p + f * ((V_ - .25 - .10 * U ** 2 * V_) * ln)[..., None] + x * (U * w * wd[:, None])[..., None]; g = g.reshape(-1, 3)
            i = T.query(g, 3)[1]; sn_ = s.N[i].mean(1); sn_ = sn_ + n * .6; sn_ /= np.linalg.norm(sn_, axis=1)[:, None]; d = np.einsum('ijk,ik->ij', s.P[i] - g[:, None], sn_).mean(1); d = np.clip(d, -ln * .5, ln * .5)
            hgt = thick * (w / .05) * (up[:, None] * (1 - .45 * us[None] ** 4)) + keel * w * np.exp(-(us[None] / .35) ** 2) * np.sin(np.pi * np.clip(vs, 0, 1))[:, None] ; q = g + sn_ * (d + hgt.reshape(-1))[:, None]
            nn = sn_ + (x * us[None, :, None] * .62).repeat(nv, 0).reshape(-1, 3) + f * A([-.25, .0, .35, .80, 1.3])[:, None].repeat(nu, 1).reshape(-1)[:, None]; nn /= np.linalg.norm(nn, axis=1)[:, None]
            cv = A([.30, .85, 1.25, 0, 0])[:, None] * (1 - .28 * us[None] ** 2) * (1 + .30 * np.exp(-(us[None] / .22) ** 2)); col = A(c)[:3] * cv[..., None]; col[3] = A(e)[:3]; col[4] = A(e)[:3] * .30; col[2] = col[2] * .78 + A(e)[:3] * .22
            I_.append(A(I).astype(int) + k * nu * nv); P_.append(q); N_.append(nn); C_.append(col.reshape(-1, 3))
        s.mesh(np.concatenate(P_), np.concatenate(N_), np.concatenate(I_), bone, (1, 1, 1), PLATE, along=np.tile(np.repeat(np.clip(vs, 0, 1), nu), len(P_)), cols=np.clip(np.concatenate(C_), .004, 1), open_=1.)


def leaf_tile(s, p, n, f, ln, w, bone, c, e, lift=.10, notch=0.):
    """One leaf: ribbed, pointed, its edge a brighter colour."""
    n = unit(n); f = unit(f - n * (f @ n)); x = np.cross(n, f); vs = (0, .36, .74, 1.); wd = (.45, 1.02, .72, .02); P_, N_, C_, I_ = [], [], [], []
    for i, v in enumerate(vs):
        for u in (-1, 0, 1): P_.append(p + f * ln * (v - .20 - notch * abs(u) * (i % 2) * .06) + x * u * w * wd[i] + n * (.008 + .22 * w * (1 - abs(u)) * (1 - v * .5) + lift * ln * v)); N_.append(unit(n + x * u * .45 - f * lift)); C_.append(mix(c * (.30 + .78 * v) * (1.35 if u == 0 else 1.), e, max(ss(.60, 1.0, v) * .9, .65 * (abs(u) == 1) * ss(.2, .7, v))))
    for i in range(len(vs) - 1):
        for j in range(2): k = i * 3 + j; I_ += [[k, k + 1, k + 3], [k + 1, k + 4, k + 3]]
    s.mesh(P_, N_, I_, bone, c, SKIN, cols=np.clip(C_, 0, 1), open_=.95)


def wisp(s, p, d, ln, r, bone, c, tip, curl=.5, up=.35, n=9, kind=FUR):
    """A lick of hair or smoke that curls over at its end."""
    d = unit(d); x = unit(np.cross(d, V3(0, 1, 0)) + V3(1e-4, 0, 0)); a = s.rng.uniform(-1, 1); u = np.cross(x, d)
    rows = [tuple(p + d * ln * t * (1 - .15 * t) + (x * a * .35 + V3(0, up, 0)) * ln * t * t * .5 + (u * np.sin(t * 6.0 * curl) + x * np.cos(t * 5.0 * curl + a) * .6 - x * np.cos(a) * .6) * ln * .16 * t) + (r * (np.sin(np.pi * min(t * .85 + .10, 1.)) ** .8 if t < 1 else 0) + .0006,) for t in np.linspace(0, 1, 7)]
    s.tube(rows, bone, c, tip, kind, sides=4, n=n, flat=.6, open_=.95)


def ruff(s):
    """1 behind the jaw, 0 on the face: where a mane may grow."""
    return lambda P: ss(.03, -.03, (P - s.P0) @ s.fd)


def tail_of(s, r0, r1, n, angles, ring=None, par0="body", at=None):
    """A tail of any curve: one angle (up from straight back) a joint."""
    p = V3(0, s.y0 + .34 * s.by, -.94 * s.bz) if at is None else A(at); ln = s.tl / n; par = par0; s.T = [p]
    for i in range(n):
        a = angles[i]; q = p + V3(0, np.sin(a) * ln, -np.cos(a) * ln); b = "tail%d" % i; s.pivot(b, par, p); par = b; f0, f1 = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
        if ring: ring(b, p, q, f0, f1, i)
        else: s.add(b, L([T(p + (V3(0, 0, .08) if i == 0 else 0), f0), T(q, f1)]), .03 if i < 2 else .006)
        p = q; s.T.append(p)
    s.tn = n


def feline(s, big=1.):
    """A great cat's head: low flat crown, a straight nose, a deep square muzzle with full lips, a chin, and cheeks that hold the jaw."""
    hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H; c = s.c["skin"]; pale = mix(c, s.c["belly"], .75); a = .55 * hz; s.use(c, FUR, 0, 0)
    s.add("head", L([R(-.85 * hz, .02 * hy, .60 * hx, .56 * hy, .66 * hy), R(-.30 * hz, .08 * hy, .76 * hx, .56 * hy, .70 * hy), R(.14 * hz, .08 * hy, .62 * hx, .58 * hy, .56 * hy), R(a, .0, .46 * hx, .48 * hy, .46 * hy)]), .03)
    for x in (-1, 1): s.add("head", L([R(-.42 * hz, .58 * hy, .14 * hx, .10 * hy, .2 * hy, x * .20 * hx), R(.10 * hz, .58 * hy, .15 * hx, .12 * hy, .2 * hy, x * .20 * hx), R(.36 * hz, .46 * hy, .14 * hx, .11 * hy, .2 * hy, x * .26 * hx)]), .012); s.add("head", L([R(.16 * hz, .50 * hy, .16 * hx, .09 * hy, .14 * hy, x * .44 * hx), R(.40 * hz, .44 * hy, .15 * hx, .10 * hy, .12 * hy, x * .42 * hx), R(.58 * hz, .30 * hy, .09 * hx, .06 * hy, .10 * hy, x * .28 * hx)]), .009)            # a shelf of brow; two swells of the forehead, a furrow between
    s.add("head", L([R(.20 * hz, .46 * hy, .24 * hx, .12 * hy, .2 * hy), R(a + .10 * sn, .38 * hy, .20 * hx, .12 * hy, .2 * hy), R(a + .55 * sn, .32 * hy, .21 * hx, .11 * hy, .2 * hy), R(a + .98 * sn, .24 * hy, .24 * hx, .10 * hy, .18 * hy)]), .010)            # the long straight bridge of the nose
    s.add("head", L([R(-.50 * hz, -.02 * hy, .22 * hx, .24 * hy, .30 * hy, .68 * hx), R(-.10 * hz, -.04 * hy, .20 * hx, .17 * hy, .22 * hy, .76 * hx), R(.24 * hz, -.06 * hy, .15 * hx, .12 * hy, .16 * hy, .60 * hx), R(.52 * hz, -.08 * hy, .10 * hx, .09 * hy, .12 * hy, .42 * hx)]), .016)        # the cheek bone, standing out under the eye
    s.add("head", Ball(H(-.34 * hz, -.36 * hy, .58 * hx), (.34 * hx, .46 * hy, .38 * hz), s.ang), .025)                                                                                                    # the muscle of the jaw
    s.add("head", L([R(a - .02 * sn, -.04 * hy, .42 * hx, .36 * hy, .34 * hy), R(a + .52 * sn, -.04 * hy, .37 * hx, .34 * hy, .34 * hy), R(a + .98 * sn, -.05 * hy, .30 * hx, .30 * hy, .32 * hy)]), .015)                   # a square muzzle
    s.use(pale)
    for x in (-1, 1): s.add("head", L([R(a + .26 * sn, -.20 * hy, .20 * hx, .24 * hy, .22 * hy, x * .25 * hx), R(a + .74 * sn, -.20 * hy, .245 * hx, .29 * hy, .28 * hy, x * .235 * hx), R(a + 1.14 * sn, -.21 * hy, .17 * hx, .21 * hy, .24 * hy, x * .165 * hx)]), .007)             # whisker pads, full and round
    s.use(c); s.add("jaw", L([R(-.16 * hz, -.58 * hy, .56 * hx, .28 * hy, .26 * hy), R(.42 * hz, -.68 * hy, .43 * hx, .17 * hy, .22 * hy), R(a + .58 * sn, -.70 * hy, .32 * hx, .13 * hy, .20 * hy)]), .016)
    s.use(pale); s.add("jaw", L([R(a + .46 * sn, -.70 * hy, .30 * hx, .13 * hy, .18 * hy), R(a + .88 * sn, -.70 * hy, .25 * hx, .14 * hy, .20 * hy)]), .010)                                                                                            # a chin
    s.mouth(.34 * hz, a + 1.5 * sn, -.51 * hy, 1.3 * hx, .008, .03 * hy)
    s.add("head", L([tuple(H(a + 1.36 * sn, .02 * hy)) + (.022 * hx, .05 * hy, .07 * hy), tuple(H(a + 1.36 * sn, -.50 * hy)) + (.022 * hx, .05 * hy, .07 * hy)]), .005, cut=True)                                                                         # the cleft under the nose
    s.use(s.nose if hasattr(s, "nose") else V3(.16, .065, .060), SKIN); s.add("head", L([R(a + 1.00 * sn, .22 * hy, .27 * hx, .07 * hy, .10 * hy), R(a + 1.22 * sn, .15 * hy, .27 * hx, .10 * hy, .11 * hy), R(a + 1.27 * sn, .00 * hy, .15 * hx, .05 * hy, .10 * hy)]), .005)      # the leather of it
    s.use(NOSE * .12, SKIN)
    for x in (-1, 1): s.add("head", L([R(a + 1.38 * sn, .12 * hy, .060 * hx, .045 * hy, .045 * hy, x * .12 * hx), R(a + 1.28 * sn, .15 * hy, .050 * hx, .040 * hy, .040 * hy, x * .22 * hx)]), .003, cut=True)
    s.use(c); s.eye_at(.36 * hz, .24 * hy, .45 * hx, .165 * hx, (.46, .10, .88), 1.0, "round"); s.fangs(a + .92 * sn, -.38 * hy, -.60 * hy, .25 * hx, .22 * hy, 6, 1.25 * big); s.tongue(.1 * hz, a + .8 * sn, -.58 * hy, .20 * hx); s.at_mouth = H(a + sn, -.45 * hy)
    s.faces = [((0, s.P0[1] - 1.9 * hy, s.P0[2] - 1.1 * hz), (1.25 * hx, s.P0[1] + 1.5 * hy, s.P0[2] + a + 2.0 * sn), .0034 * hx / .15, 12000, lambda p: (p - s.P0) @ s.fd + .62 * hz)]


def grown_cat(s, k=1.15, limb=1.12, paw=1.24, neck=1.24, head=None, size=.242):
    """A real cat's body, grown from a picture (grown.py), on the joints of this Quad; its paws and toes too. Call after limbs() with own_feet and before go()."""
    from grown import Skin, Bones, dress
    F, K, y = s.F, s.K, s.y0 - .087; B = lambda f: (0, y, f); g0 = V3(0, 0, 0); m = .09; fz, hz = F[0][2], K[0][2]; G = lambda x, y, z: (x, y, z)
    b = Bones([(B(hz - .40), B(hz), G(-.75, m, 0), G(-.40, m, 0), .30, k), (B(hz), B(fz), G(-.40, m, 0), G(.40, m, 0), .30, k), (B(fz), B(fz + .20), G(.40, m, 0), G(.57, m, 0), .24, k),
        (K[0], K[1], G(-.41, .15, .09), G(-.27, -.13, .11), .17, 1.12), (K[1], K[2], G(-.27, -.13, .11), G(-.485, -.47, .095), .11, limb), (K[2], K[3], G(-.485, -.47, .095), G(-.405, -.698, .115), .07, paw),
        (F[0], F[1], G(.42, .08, .10), G(.33, -.15, .125), .13, 1.10), (F[1], F[2], G(.33, -.15, .125), G(.43, -.59, .095), .09, limb), (F[2], F[3], G(.43, -.59, .095), G(.478, -.698, .095), .07, paw),
        (s.NB, s.P0, G(.42, .24, 0), G(.745, .50, 0), .17, neck), (s.P0, s.H(size, 0), G(.745, .50, 0), G(.938, .46, 0), .17, size / .195)]); b.low = (.46, .34)
    def keep(q): return np.interp(q[:, 1], [.24, .30, .38, .80, .90, 1.0], [-9., -.62, -.515, -.515, -.50, -.47]) + .05 * ss(.07, .03, np.abs(q[:, 0])) * (q[:, 1] > .40) - q[:, 2]          # its tail is ours
    s.use(s.c["skin"], s.surf, 0, 0); q = s.y0 - .087; s.add("body", L([(0, q + .10, hz - .12, .10, .14, .16), (0, q, hz, .155, .24, .31), (0, q, (hz + fz) / 2, .17, .25, .33), (0, q, fz, .155, .26, .35), (0, q + .06, fz + .20, .10, .18, .24)]), .03)      # not seen: it tells the big trunk that it is trunk, not leg
    dress(s, Skin("cat"), b, None, own=("tail",), keep=keep, head=head)


def supple(s, r=.05):
    """Weights that run into each other over a hand's breadth, so that a deep body bends without tearing. Lips and tail keep their own."""
    from scipy.spatial import cKDTree; n, m = len(s.P), len(s.pivots); D = np.zeros((n, m)); np.add.at(D, (np.arange(n)[:, None], s.B), s.W); on = np.where(~s.isin("head", "jaw", "tail"))[0]; T = cKDTree(s.P)
    for it in range(2):
        E = D.copy()
        for i, k in zip(on, T.query_ball_point(s.P[on], r, workers=-1)):
            k = np.array(k); w = np.maximum(s.N[k] @ s.N[i], 0) * (1 - (np.linalg.norm(s.P[k] - s.P[i], axis=1) / r) ** 2 * .9); w *= (s.P[k, 0] * s.P[i, 0] > 0) | (np.abs(s.P[i, 0]) < .03); E[i] = (D[k] * w[:, None]).sum(0) / (w.sum() + 1e-9) if w.sum() > 1e-6 else D[i]
        D = E
    s.B = np.argsort(-D, 1)[:, :4]; W = np.take_along_axis(D, s.B, 1); W[W < .02] = 0; s.W = W / W.sum(1)[:, None]; s.dom = np.array(list(s.pivots))[s.B[:, 0]]


def grown_cat_head(s, size=.242, lion=False):
    """The head of the same cat, grown on its own (grown/cat_head.npz: x ahead, y up, z out; the eye at .60, .42, .22, the nose tip at .95, .20). In place of feline().
    What is added here only tells the skin its bones and paint; the shape is the grown one."""
    from types import SimpleNamespace; from grown import Head
    H = SimpleNamespace(P=s.P0, fd=s.fd, up=s.up, k=size / .56); h = Head("lion_head" if lion else "cat_head", H, (.42, .366), (.924, .262)); v = h.skin.V; h.skin.calm(v[:, 0] < (.25 if lion else .55), .030); k = h.k; c = s.c["skin"]
    h.at, h.slope, h.top, h.holes = -.44, .30, None, ((.612, .415, .232, .060),); h.swell = ((.70, -.12, 0, .20, .026), (.50, -.07, .12, .16, .024), (.80, .05, .13, .12, .012), (.685, .480, .165, .055, .020), (.60, .515, .245, .050, .012)); lip = lambda x: -.030 - .020 * ss(.80, .50, x)
    if lion: h.swell, h.at, h.slope, h.holes = ((.70, -.14, 0, .14, .014), (.665, .490, .160, .050, .026), (.60, .510, .235, .055, .018), (.845, .060, .110, .075, .014)), -.66, .45, ((.628, .405, .200, .058),)      # its mane belongs to it, back to the shoulders
    h.slit = lambda p: np.maximum(np.abs(p[:, 1] - lip(p[:, 0])) - .0045, np.maximum((.55 if lion else .47) - p[:, 0], p[:, 0] - .90))
    o = lambda x, y, z=0.: h.out([(x, y, z)])[0]; row = lambda x, y, w, u, d: tuple(o(x, y)) + (w * k, u * k, d * k); s.use(c, FUR, 0, 0); s.pivots["jaw"] = ("head", o(.12, .08))
    s.add("head", L([row(-.05, .33, .33, .36, .34), row(.30, .33, .36, .34, .30), row(.60, .26, .27, .22, .24), row(.92, .14, .16, .12, .15)]), .02)
    s.add("jaw", L([row(.14, -.01, .22, .02, .05), row(.45, -.085, .21, .025, .05), row(.66, -.10, .15, .045, .06), row(.84, -.095, .10, .040, .06)]), .01)
    s.use(MOUTH, SKIN, 0, 0); s.add("head", L([row(x, lip(x), .30, .008, .008) for x in ((.57, .66, .78, .90) if lion else (.47, .6, .75, .90))]), .005, cut=True); s.use(c, FUR, 0, 0)
    for x, z, l, b in (((.790, .150, .125, "head"), (.720, .066, .055, "jaw")) if lion else ((.745, .090, .070, "head"), (.720, .066, .055, "jaw"))): up = s.up * (-1 if b == "head" else 1); s.spike(o(x, lip(x) - .01 * (-1 if b == "head" else 1), z) - up * .006, up + V3(.05, 0, 0), .0125 if lion else .0095, l * k * 1.6, b, TOOTH, mirror=True, sides=7)
    s.tongue((.50 - .42) * k, (.80 - .42) * k, (-.055 - .366) * k, .055 * k); s.at_mouth = o(.92, -.03); s.sunk, s.slant, s.almond = 1.14, .36, ((-.30, np.pi + .25, .20, .54), (np.pi + .1, 2 * np.pi - .1, .20, .40)); s.lids = [(o(*((.604, .405, .186) if lion else (.590, .415, .215))), .0315, unit(V3(.56, 0, 0) + s.up * .10 + s.fd * .80 - s.up * .12), "round")]
    a, b = o(.2, .9), o(.97, -.30); s.faces = [((0, b[1], s.P0[2] - .46 * k), (.52 * k, a[1], b[2] + .03), .0030, 20000, lambda p: (p - s.P0) @ s.fd + .34 * k)]; s.hd = h; return h


def grown_cat_paint(s, nose, pale, ink, ear, lion=False):
    """Nose leather, lips, whisker roots, the tear line, a pale chin and the soft inside of the ear."""
    g = s.hd.into(s.P); x, y, z = g.T; hm = s.isin("head", "jaw") * 1.; seg = lambda p, q: np.linalg.norm(g - A(p) - np.outer(np.clip((g - A(p)) @ (A(q) - A(p)) / ((A(q) - A(p)) @ (A(q) - A(p))), 0, 1), A(q) - A(p)), axis=1)
    s.shade(pale, hm * ss(.62, .78, x) * ss(.17, .08, y) * .75); s.shade(pale, hm * ss(.055, .02, seg((.56, .505, .24), (.70, .49, .15))) * .55); s.shade(pale, hm * ss(.05, .02, seg((.60, .335, .27), (.70, .33, .19))) * .45)
    s.shade(ink, hm * ss(.034, .014, seg((.685, .385, .165), (.80, .10, .225))) * .8); s.shade(ink, hm * ss(.032, .012, np.abs(y + .035)) * (ss(.53, .60, x) if lion else ss(.44, .54, x)) * .95)
    if lion: s.shade(nose, hm * ss(.855, .875, x) * ss(.055, .075, y) * ss(.235, .205, y) * ss(.018, 0., z - .035 - .55 * np.clip(y - .06, 0, .15)) * .95); s.shade(ink * .5, hm * ss(.030, .014, np.hypot((y - .125 - .25 * (z - .06)) * 1.6, z - .065)) * (x > .84)); s.shade(ink, hm * ss(.012, .005, z) * ss(.84, .88, x) * ss(.08, .05, y) * ss(-.05, -.02, y))
    else:
        s.shade(nose, hm * ss(.885, .895, x) * ss(.115, .14, y) * ss(.285, .255, y) * ss(.125, .10, z)); s.shade(ink * .5, hm * ss(.030, .016, np.hypot((x - .925) * .8, np.hypot(y - .185, z - .062)))); s.shade(ink, hm * ss(.016, .006, z) * ss(.86, .90, x) * ss(.15, .12, y) * ss(-.05, -.02, y))
    for r_ in range(4):
        for i in range(5): s.shade(ink, hm * ss(.011, .005, np.hypot(x - .865 + .038 * i + .012 * r_, y - .095 + .034 * r_)) * (z > .05) * .85)
    s.shade(ear, s.isin("head") * ss(.44, .50, y) * ss(.30, .34, z) * ss(.10, .45, s.N @ s.fd) * (x < .36) * .8)
    for k in range(7):                                                                     # whiskers
        o = s.hd.out([(.80 - .028 * (k % 4), .085 - .030 * (k // 2), .205)])[0]; f = V3(1, .22 - .11 * k + .1 * (k % 2), -.35 - .12 * (k % 3)); n = .17 + .03 * (k % 3); s.tube([tuple(o - f * .006) + (.0011,), tuple(o + unit(f) * n * .5 + V3(0, .006, 0)) + (.0008,), tuple(o + unit(f) * n + V3(0, -.012, -.03)) + (.0002,)], "head", (.66, .66, .72), None, HORN, sides=3, n=12, mirror=True)


def grown_paws(s, c):
    """What tells the grown toes that they are feet, and finer clay for them. Before go()."""
    for f_, J in (("f*_f", s.F), ("h*_f", s.K)): r_ = s.lr; g_ = V3(J[3][0], 0, J[3][2]); s.use(c, FUR, 0, 0); s.add(f_, L([T(J[2], .8 * r_), T(g_ + V3(0, .05, .05), 1.2 * r_, .8 * r_, .8 * r_), T(g_ + V3(0, .03, .12), 1.2 * r_, .5 * r_, .5 * r_)]), .02, floor=True); s.patch((.004, -.012, g_[2] - .12), (g_[0] + .16, .12, g_[2] + .24), .0030, 2600, .075)


def grown_claws(s, root=(.30, .31, .38), tip=(.70, .72, .80), big=1.):
    """Claws out of the toes that grew. After go()."""
    for bone, J in (("f*_f", s.F), ("h*_f", s.K)):                                         # claws out of the toes that grew
        m = np.where(s.isin(bone[0] + "r_f") & (s.P[:, 1] > .018) & (s.P[:, 1] < .060))[0]; X = s.P[m]; lo_, hi_ = X[X[:, 2] > X[:, 2].max() - .05][:, 0].min(), X[X[:, 2] > X[:, 2].max() - .05][:, 0].max()
        for q in (.10, .37, .64, .90): at = lo_ + (hi_ - lo_) * q; k = m[np.argmax(X[:, 2] - 6. * np.abs(X[:, 0] - at))]; o = s.P[k]; s.spike(o + V3(0, .004, -.014), V3((q - .5) * .25, -.10, 1), .0080 * big, .044 * big, bone, root, tip, bend=(0, -.016 * big, 0), sides=7, n=7, mirror=True)


def cat_face(s, dark_, light_, amt=1.):
    """The paint that makes it a face: black lips, a tear line, pale over the eye, on the lip and the chin, and rows of whisker roots."""
    P = s.P; hx, hy, hz, sn = s.hx, s.hy, s.hz, s.sn; a = .55 * hz; t, u, x = (P - s.P0) @ s.fd, (P - s.P0) @ s.up, np.abs(P[:, 0]); head = s.isin("head", "jaw") * amt
    s.shade(light_, head * ss(a + .25 * sn, a + .60 * sn, t) * ss(.06 * hy, -.06 * hy, u) * .85); s.shade(light_, head * ss(.15 * hy, .07 * hy, np.hypot((t - .45 * hz) * .45, u - .52 * hy)) * (x > .25 * hx) * .7)
    s.shade(light_, head * ss(.20 * hy, .08 * hy, np.hypot((t - .44 * hz) * .6, u - .02 * hy)) * (x > .3 * hx) * .55)
    s.shade(dark_, head * ss(.030 * hy, .012 * hy, np.abs(u - .10 * hy + (t - .62 * hz) * .55)) * ss(.56 * hz, .62 * hz, t) * ss(a + .62 * sn, a + .40 * sn, t) * (x > .12 * hx) * .9)
    s.shade(dark_, head * ss(.085 * hy, .035 * hy, np.abs(u + .46 * hy)) * ss(.20 * hz, .34 * hz, t) * .95)
    for k in range(4):
        for i in range(5): s.shade(dark_, head * ss(.030 * hy, .012 * hy, np.hypot(t - a - (.50 + .12 * i + .03 * k) * sn, u - (.02 - .085 * k) * hy)) * (x > .1 * hx) * .8)


# ----------------------------------------------------------------- the manticore
def azkar(d):
    """The manticore: a lion gone the colour of dried blood, scarred by everything that tried, on wings that have been
    burnt and torn and still carry it. Its sting is bare bone."""
    s = Quad("azkar", d, nod=-.14, neck_y=.35, neck_z=.63, neck_up=.50, neck_out=.84, stance=.62, claws=1.1, lean=True, own_feet="fh"); r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz = s.hx, s.hy, s.hz
    c, b = V3(.270, .092, .042), V3(.37, .17, .09); s.c.update(skin=c, belly=b); web, bone = V3(.150, .034, .030), V3(.115, .060, .050); mane, tip, ember = V3(.090, .022, .014), V3(.25, .050, .020), V3(.60, .160, .040); ch, bn = V3(.105, .050, .040), V3(.62, .54, .42)
    s.trunk(hump=.10, tuck=.46, rump=.96, chest=1.10); s.neckline(1.05, 1.2, 1.15); s.limbs(1.18, low=c, claw=(.62, .54, .42), paw=1.22); hd = grown_cat_head(s, .29, lion=True); s.use(c, FUR, 0, 0)
    s.add("body", L([(bx * .45, y + .62 * by, .56 * bz, .08, .09, .10), (bx * .74, y + .52 * by, .32 * bz, .09, .12, .12), (bx * .60, y + .52 * by, -.10 * bz, .05, .06, .06)]), .06); grown_paws(s, c); s.use(c, FUR, 0, 0)
    S = V3(bx * .66, y + by * .68, bz * .38); E = S + V3(.37, .11, -.24); W_ = E + V3(.56, .08, .36); wing = Wing(s, S, E, W_, (1.55, 1.50, 1.30, 1.02), (bx * .55, y + by * .45, -bz * .58)); wing.arm(.046)
    def ring(k, p, q, f0, f1, i):                                                       # a scorpion's tail: beads of shell, narrow between
        m = lerp(p, q, .52); s.use(mix(ch, bn, (i / 5.) ** 1.6 * .85) if i else mix(c, ch, .5), CHITIN if i < 4 else HORN); s.add(k, L([T(p + (V3(0, .0, .10) if i == 0 else 0), f0 * .70), T(lerp(p, q, .20), f0 * 1.12), T(m, f0 * 1.20), T(lerp(p, q, .82), f1 * 1.04), T(q, f1 * .66)]), .008)
    tail_of(s, .078, .046, 6, (.02, .34, .82, 1.36, 1.96, 2.62), ring, at=(0, .88, -.50)); s.use(c, FUR, 0, 0); grown_cat(s, k=1.24, limb=1.26, paw=1.50, neck=1.40, head=hd, size=.29)
    e, t_ = s.T[-1], unit(s.T[-1] - s.T[-2]); s.use(bn, HORN); s.add("tail5", Ball(e + t_ * .075, (.064, .078, .092), .3), .01); s.go(.0110, 15000); supple(s); grown_claws(s, (.34, .26, .18), (.70, .62, .48), 1.25); P, N = s.P, s.N
    s.spike(e + t_ * .13, t_ + V3(0, -.35, .1), .034, .34, "tail5", bn, light(bn, .35), bend=(0, -.18, .03), sides=8, n=12)
    for k in range(5): s.ball(e + t_ * (.42 + .012 * k) + V3(0, -.10 - .035 * k, .04), .011 - .0018 * k, "tail5", (1, 1, 1), surf="glow", seg=6, rings=4)                                         # what drips from it
    for i in range(1, 6):
        for sg in (1, -1): m = lerp(s.T[i], s.T[i + 1], .75); dt = unit(s.T[i + 1] - s.T[i]); up = V3(0, dt[2], -dt[1]) * -1.; s.spike(m + up * -.055 + V3(sg * .03, 0, 0), dt * .7 - up + V3(sg * .4, 0, 0), .014, .10, "tail%d" % i, mix(ch, bn, i / 5.), light(bn, .2))
    wing.skin(.046, bone, web, V3(.44, .095, .040), V3(.30, .10, .07), ragged=.42, scallop=.30)
    s.shade(V3(.055, .036, .036), s.isin("body", "hl_u", "hr_u", "fl_u", "fr_u") * ss(.45, 1., N[:, 1]) * .85); s.shade(b * .9, s.isin("head", "jaw") * ss(.0, -.6, (P - s.P0) @ s.up / hy) * .7)
    g_ = s.hd.into(P); gx, gy, gz = g_.T; s.shade(mane * 1.1, s.isin("fl_l", "fr_l", "hl_l", "hr_l", "fl_f", "fr_f", "hl_f", "hr_f") * ss(.42, .12, P[:, 1]) * .75); s.shade(c * .55, s.isin("body") * ss(.5, 1., N[:, 1]) * .6); grown_cat_paint(s, V3(.050, .022, .020), V3(.36, .21, .12), V3(.022, .012, .012), V3(.34, .17, .13), lion=True)
    rim_ = lambda g: .335 + .42 * ss(.60, .68, g[:, 1]) + .12 * ss(.0, -.14, g[:, 1]); s.shade(mix(mane, tip, .35), s.isin("head", "jaw", "neck") * ss(.05, -.05, gx - rim_(g_)) * .9)      # under the mane the skin is dark
    H_ = s.hd; on = np.where(((s.isin("head", "jaw") & (gx < rim_(g_)) & (gx > .0)) | (s.isin("neck") & (gx < rim_(g_))) | (s.isin("body", "fr_u") & (gx > -.72) & (gy > -.72) & (N[:, 1] > -.6) & (P[:, 2] > bz * (.34 + .26 * ss(.0, .6, N[:, 1]))))) & ~(s.isin("head") & (np.linalg.norm(g_ - A([.30, .74, .45]), axis=1) < .125)) & ~((gy > .56) & (gx > .36) & (N[:, 1] < -.15)))[0]; got = np.zeros((0, 3)); mid = s.P0 - s.fd * .02 - s.up * .02
    for i in r.permutation(on):                                                           # the mane: black at the root, and it ends like coals
        if len(got) >= 1080: break
        p, n = P[i], N[i]; front = ss(-.16, .0, gx[i] - rim_(g_[i:i + 1])[0]) * s.isin("head", "jaw", "neck")[i]
        if len(got) and np.linalg.norm(got - p, axis=1).min() < (.0135 if front > .2 else .024): continue
        got = np.vstack([got, p]); o = p - mid; o = o - s.fd * (o @ s.fd); o = unit(o + 1e-6); under = ss(.2, -.6, o @ s.up)
        f = unit(-s.fd * (.75 - .35 * under) + o * .55 * front + V3(0, -.42 - .55 * (1 - front), 0) * (1 - ss(.35, .9, o[1]) * .75) + V3(p[0] * 1.2, 0, 0)); top = s.isin("head")[i] * ss(.50, .62, gy[i]) * ss(.25, .40, gx[i]); f = lerp(f, unit(-s.fd * .85 + s.up * .55 + V3(p[0] * 2.2, 0, 0)), top); f = f - n * min(f @ n, 0) * 1.05; f = unit(f + r.normal(size=3) * .11 + n * (.28 + .25 * front))
        ln = r.uniform(.22, .33) * (1 - .42 * front) * (1 - .45 * front * ss(.45, .9, n[1] + .5 * (gy[i] > .62))); fall = V3(0, -ln * .34 * (1 - .6 * top) * (1 - ss(.5, 1., n[1]) * .6), 0); k = r.uniform(.8, 1.25); j = r.random()
        s.lock([tuple(p - n * .012) + (.012 * k,), tuple(p + n * .020 + f * ln * .33) + (.020 * k,), tuple(p + n * .024 + f * ln * .68 + fall * .40) + (.017 * k,), tuple(p + n * .012 + f * ln * .96 + fall) + (.002,)], {s.dom[i]: 1}, mix(mane, tip, .15 + .5 * j), mix(tip, ember, r.random() ** 1.3), n=7, soft=unit(n + o * .4))
    for k_ in range(190):                                                                 # fur over the root of the tail, thinning out where the shell begins
        u_ = 1.5 * r.random() ** 1.3; q = int(u_); a = lerp(s.T[q], s.T[q + 1], u_ - q); dr = unit(s.T[q + 1] - s.T[q]); o = unit(r.normal(size=3)); o = unit(o - dr * (o @ dr)); ln = r.uniform(.10, .17) * (1.15 - .3 * u_)
        s.lock([tuple(a + o * .052) + (.009,), tuple(a + o * .084 + dr * ln * .35) + (.014,), tuple(a + o * .088 + dr * ln * .7) + (.011,), tuple(a + o * .078 + dr * ln) + (.001,)], "tail%d" % q, mix(c, mane, .35), mix(c, tip, r.random()), n=5, soft=o)
    for bone_, m_, cnt, l0 in (("elbow", s.isin("fr_u", "fr_l") & (N[:, 2] < -.45) & (P[:, 1] > .30), 60, .12), ("back", s.isin("body") & (N[:, 1] > .7) & (np.abs(P[:, 0]) < .05) & (P[:, 2] < .35 * bz), 60, .10)):      # feathers behind the elbow, and a dark crest down the spine
        m_ = np.where(m_)[0]
        for i in r.choice(m_, min(cnt, len(m_)), replace=False): p, n = P[i], N[i]; f = unit(V3(0, -.9 if bone_ == "elbow" else -.05, -.8) + n * .35 + r.normal(size=3) * .1); q = l0 * r.uniform(.8, 1.3); [s.lock([tuple((p - n * .008) * m) + (.007,), tuple((p + n * .010 + f * q * .5) * m) + (.010,), tuple((p + f * q) * m) + (.001,)], {s.dom[i] if m[0] > 0 else s.dom[i].replace("r_", "l_"): 1}, mix(mane, tip, .3), mix(tip, ember, r.random() * .6), n=5, soft=n * m) for m in ((V3(1, 1, 1), V3(-1, 1, 1)) if bone_ == "elbow" else (V3(1, 1, 1),))]
    return s


# ----------------------------------------------------------------- the winter stag
def hoarking(d):
    """An elk as old as the snow. Kings of some lost people hung their rings on its antlers, and it has worn them since;
    its coat falls to its knees like a cloak and ends in ice."""
    s = Quad("hoarking", d, hoof=True, nod=-.42, neck_up=.88, neck_out=.56, neck_y=.40, stance=.56, limb=.86); s.meta["hoof"] = True; r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H
    c, b, ice = V3(.235, .215, .215), V3(.66, .68, .72), V3(.66, .82, .92); s.c.update(skin=c, belly=b); wood, old, gold = V3(.190, .140, .110), V3(.60, .53, .45), V3(.66, .46, .16); frost = V3(.86, .89, .93)
    s.trunk(hump=.26, tuck=.24, rump=.95, chest=1.10); s.neckline(1.25, 1.35, 1.45); s.limbs(1.16, low=dark(c, .45), claw=(.060, .055, .062))
    # the face: a long dry Roman nose, a broad soft muzzle, heavy brows
    a = .62 * hz; s.use(c, FUR, 0, 0)
    s.add("head", L([R(-.70 * hz, -.02 * hy, .74 * hx, .74 * hy, .80 * hy), R(-.10 * hz, .06 * hy, .98 * hx, .84 * hy, .86 * hy), R(.38 * hz, .04 * hy, .84 * hx, .72 * hy, .74 * hy), R(a + .20 * sn, .02 * hy, .60 * hx, .58 * hy, .54 * hy), R(a + .55 * sn, .02 * hy, .54 * hx, .56 * hy, .46 * hy), R(a + .88 * sn, -.06 * hy, .64 * hx, .50 * hy, .44 * hy), R(a + 1.12 * sn, -.16 * hy, .54 * hx, .36 * hy, .34 * hy)]), .025)
    s.add("head", Ball(H(.10 * hz, -.26 * hy, .60 * hx), (.32 * hx, .52 * hy, .46 * hz), s.ang), .03); s.add("head", L([R(.0, .58 * hy, .16 * hx, .16 * hy, .2 * hy, .60 * hx), R(.34 * hz, .52 * hy, .19 * hx, .15 * hy, .2 * hy, .68 * hx), R(.66 * hz, .34 * hy, .11 * hx, .10 * hy, .14 * hy, .50 * hx)]), .016)
    s.add("head", L([R(.30 * hz, .64 * hy, .17 * hx, .10 * hy, .15 * hy), R(a + .4 * sn, .56 * hy, .19 * hx, .10 * hy, .15 * hy), R(a + .75 * sn, .42 * hy, .17 * hx, .08 * hy, .12 * hy)]), .02)
    s.add("jaw", L([R(-.05 * hz, -.66 * hy, .54 * hx, .28 * hy, .24 * hy), R(.5 * hz, -.66 * hy, .46 * hx, .22 * hy, .20 * hy), R(a + .60 * sn, -.60 * hy, .44 * hx, .18 * hy, .18 * hy), R(a + .98 * sn, -.60 * hy, .44 * hx, .17 * hy, .17 * hy)]), .02)
    s.add("head", L([R(a + .5 * sn, -.34 * hy, .18 * hx, .16 * hy, .16 * hy, .40 * hx), R(a + .98 * sn, -.32 * hy, .20 * hx, .18 * hy, .14 * hy, .32 * hx)]), .012); s.mouth(.62 * hz, a + 1.6 * sn, -.50 * hy, 1.3 * hx, .0016, -.03 * hy); s.use(V3(.085, .080, .090), SKIN); s.add("head", Ball(H(a + 1.06 * sn, -.04 * hy), (.46 * hx, .30 * hy, .13 * hz), s.ang), .015); s.use(NOSE * .3, SKIN); s.add("head", Ball(H(a + 1.10 * sn, .02 * hy, .36 * hx), (.11 * hx, .11 * hy, .17 * hx), s.ang), .006, cut=True); s.use(c, FUR)
    s.eye_at(.34 * hz, .20 * hy, .78 * hx, .215 * hx, (.88, .12, .46), .8, "bar"); s.at_mouth = H(a + sn, -.4 * hy)
    s.ears(-.34 * hz, .42 * hy, .78 * hx, hy * 1.15, hx * .36, 1.0, .25, .25); s.tail(3, s.lr * .7, .6, .8); s.go(.0112, 13500); P, N = s.P, s.N; ht_, hu_ = (P - s.P0) @ s.fd, (P - s.P0) @ s.up
    s.shade(V3(.40, .385, .385), s.isin("body", "neck") * ss(.1, .9, N[:, 1]) * .8); s.shade(b, s.isin("body", "tail") * ss(-.85, -1.02, P[:, 2] / bz) * .9); s.shade(V3(.105, .092, .095), s.isin("head", "jaw") * ss(-.2, .7, ht_ / hz) * .85)
    s.shade(frost, s.isin("head") * ss(.24, .12, np.abs(P[:, 0]) / hx - .10 * np.sin(ht_ * 40)) * ss(.30 * hy, .5 * hy, hu_) * ss(a + .80 * sn, a + .5 * sn, ht_) * .9); s.shade(b, s.isin("head") * ss(.30, .20, np.hypot((ht_ - .30 * hz) / hz, (hu_ - .20 * hy) / hy)) * .75 * ss(.0, .1, np.abs(hu_ - .22 * hy) / hy)); s.shade(b, s.isin("jaw") * ss(-.45, -.70, hu_ / hy) * ss(.3, .8, ht_ / hz) * .9)
    # the crown
    Y = lambda t, u, x: s.P0 + V3(x * hx, u * hy, t * hz); tube_ = lambda rows, n, **k: s.tube([tuple(Y(*q[:3])) + (q[3] * 1.15,) for q in rows], "head", wood, old, BARK, sides=9, n=n, ridge=.06, mirror=True, **k)
    beam = [(-.10, .70, .40, .042), (-.50, 1.45, 1.35, .038), (-1.05, 2.45, 2.75, .034), (-1.10, 3.80, 3.85, .028), (-.45, 5.20, 4.15, .019), (.15, 6.15, 3.75, .003)]; tube_(beam, 36)
    tines = (([(-.20, .85, .60, .028), (.55, .95, 1.00, .022), (1.35, 1.55, 1.15, .013), (1.70, 2.45, 1.00, .002)], 14), ([(-.42, 1.25, 1.10, .026), (.40, 1.65, 1.85, .020), (1.10, 2.55, 2.10, .011), (1.25, 3.35, 1.95, .002)], 14),
             ([(-.85, 2.10, 2.25, .025), (-.15, 2.75, 3.05, .019), (.45, 3.85, 3.25, .010), (.45, 4.60, 3.05, .002)], 14), ([(-1.10, 3.00, 3.25, .024), (-1.85, 4.00, 3.95, .016), (-2.10, 5.05, 3.95, .002)], 12),
             ([(-1.02, 4.00, 3.95, .021), (-.75, 4.75, 5.05, .013), (-.35, 5.75, 5.45, .002)], 12), ([(-.60, 5.00, 4.12, .017), (-1.10, 6.00, 3.80, .010), (-1.15, 6.75, 3.35, .002)], 10), ([(-.95, 2.30, 2.55, .018), (-1.75, 2.80, 2.75, .012), (-2.35, 3.45, 2.65, .002)], 10))
    for rows, n in tines: tube_(rows, n)
    def band(rows, t, wide, sg, fat=1.2):                                                    # a ring of old gold pushed down over a tine
        C = spline([tuple(Y(*q[:3])) + (q[3],) for q in rows], 40); i = int(t * 39); p, dr = C[i][:3], unit(C[min(i + 1, 39)][:3] - C[max(i - 1, 0)][:3]); rr = C[i][3] * 1.15 * fat; m = V3(sg, 1, 1)
        s.tube([tuple((p + dr * wide * q) * m) + (rr * w,) for q, w in ((-1, .9), (-.9, 1.12), (-.3, 1.0), (.3, 1.0), (.9, 1.12), (1., .9))], "head", gold * .8, gold * 1.2, METAL, sides=12, n=14)
        for q in range(4): a_ = q * 1.57 + t * 9; o = unit(np.cross(dr, V3(np.cos(a_), .2, np.sin(a_)))); s.ball((p + o * rr * 1.02) * m, rr * .20, "head", V3(.25, .42, .62) if (q + i) % 2 else V3(.52, .10, .09), HORN, seg=6, rings=4)
        return p, rr
    for (rows, t, w_, sg) in ((beam, .20, .020, 1), (beam, .20, .020, -1), (beam, .47, .026, 1), (beam, .66, .013, -1), (beam, .50, .012, -1), (tines[0][0], .34, .014, 1), (tines[1][0], .40, .012, -1), (tines[2][0], .42, .016, 1), (tines[3][0], .38, .012, -1), (tines[4][0], .30, .014, 1), (tines[4][0], .45, .010, -1), (tines[1][0], .62, .010, 1)): band(rows, t, w_, sg)
    for q, sg, l in (((-.98, 2.75, 3.02), 1, .16), ((.42, 1.68, 1.88), -1, .07), ((-1.35, 3.35, 3.5), 1, .12), ((-1.08, 3.3, 3.45), -1, .20)):              # rings on chains, and two small crowns nobody claimed
        p = Y(*q) * V3(sg, 1, 1) - V3(0, .02, 0); [s.ball(p - V3(0, k * .017, 0), (.0055, .009, .0055), "head", gold, METAL, seg=5, rings=4) for k in range(int(l / .017))]; e = p - V3(0, l, 0); R_ = .030 if l < .15 else .050
        s.tube([tuple(e + V3(np.cos(t) * R_, -R_ * (1 + np.sin(t)) if R_ < .04 else -.02 + .006 * np.sin(t * 3), np.sin(t) * R_ if R_ > .04 else 0)) + (.006 if R_ < .04 else .009,) for t in np.linspace(0, 6.4, 13)], "head", gold, gold * 1.2, METAL, sides=6, n=22)
        if R_ > .04: [s.spike(e + V3(np.cos(t) * R_, -.018, np.sin(t) * R_), (0, 1, 0), .010, .034, "head", gold, gold * 1.3, kind=METAL, sides=4) for t in np.linspace(0, 6.28, 9)[:-1]]
    for q in ((-.75, 1.75, 1.95), (-1.12, 3.2, 3.4), (-1.05, 3.7, 3.8), (-.8, 4.5, 4.05), (.05, 2.90, 3.15), (-1.55, 3.5, 3.7), (-.75, 4.6, 5.0), (.80, 1.0, 1.05)): s.crystal(Y(*q) - V3(0, .02, 0), (r.uniform(-.06, .06), -1, r.uniform(-.06, .06)), r.uniform(.008, .013), r.uniform(.07, .20), "head", ice, light(ice, .5), mirror=True, sides=4)
    # the cloak: long flat locks in layers from the nape to the knees, darker under, each ending white
    def lock(i, ln, w, out, droop=1., cc=None, back=-.25):
        p, n = P[i], N[i]; f = unit(V3(p[0] * .35, -droop, back) + r.normal(size=3) * .10); f = unit(f - n * min(f @ n, 0) * .7); cc = mix(c, V3(.44, .43, .44), r.random()) if cc is None else cc; sw = V3(-n[2], 0, n[0]) * r.uniform(-.5, .5) * ln * .22
        s.tube([tuple(p - n * .012) + (w * .55,), tuple(p + n * out + f * ln * .28) + (w,), tuple(p + n * out * 1.25 + f * ln * .64 + sw) + (w * .82,), tuple(p + n * out * .9 + f * ln + sw * .4) + (.0012,)], {s.dom[i]: 1}, cc * .85, mix(frost, cc, .12 + .3 * r.random()), FUR, sides=5, n=8, flat=.36, up=tuple(n), open_=.95)
    def layer(where, count, gap, ln, w, out, **k):
        got = []
        for i in r.permutation(np.where(where > .4)[0]):
            if len(got) >= count * 2.1: break
            if got and np.min(np.linalg.norm(A(got) - P[i], axis=1)) < gap * .68: continue
            got.append(P[i]); lock(i, ln * r.uniform(.7, 1.25), w * r.uniform(.5, .85), out, **k)
    side = np.abs(N[:, 0]) > .35; saddle = np.abs(P[:, 2]) < .42 * bz
    layer(s.isin("neck") * ruff(s)(P) * ((P - s.P0) @ s.fd < -.50 * hz), 210, .040, .30, .024, .030); layer(s.isin("body") * (P[:, 2] > .46 * bz), 130, .050, .40, .028, .030); layer(ruff(s)(P) * s.isin("neck", "body") * (N[:, 1] - N[:, 2] * .5 < -.1) * (P[:, 2] > .45 * bz), 70, .050, .52, .028, .014, cc=dark(c, .1))
    layer(s.isin("body", "hl_u", "hr_u") * side * (P[:, 1] < y + .05 * by) * (P[:, 1] > y - .75 * by) * (P[:, 2] < .46 * bz), 120, .055, .34, .026, .012); layer(s.isin("body") * ~saddle * (N[:, 1] > .3) * (P[:, 2] < 0), 70, .055, .20, .022, .016, droop=.35, back=-1.); layer(s.isin("hl_u", "hr_u") * (N[:, 2] < .2), 46, .055, .24, .022, .010)
    s.tufts(150, lambda P, N, bb: s.isin("fl_l", "fr_l", "hl_l", "hr_l", "fl_f", "fr_f", "hl_f", "hr_f") * ss(.2, -.8, N[:, 2]), .13, .013, dark(c, .3), frost, lift=.25, flow=lambda p, n: (0, -1, -.3)); s.tufts(40, lambda P, N, bb: s.isin("tail"), .16, .018, frost, None, flow=lambda p, n: (0, -.8, -1))
    for k in range(26):                                                        # a beard, and what has frozen in it
        q = H(r.uniform(.05, .95) * hz, -.92 * hy, r.normal() * .22 * hx); l = r.uniform(.12, .26); s.tube([tuple(q) + (.010,), tuple(q + V3(0, -l * .5, -.01)) + (.014,), tuple(q + V3(r.normal() * .02, -l, -.03)) + (.001,)], "jaw", c, frost, FUR, sides=5, n=6, flat=.5, up=(1, 0, 0))
        if k % 4 == 0: s.crystal(q + V3(0, -l * .55, 0), (0, -1, 0), .009, l * .8, "jaw", ice, light(ice, .5), sides=4)
    m = np.where(s.isin("body") & (N[:, 1] > .45) & (np.abs(P[:, 0]) < .20) & (P[:, 2] > .42 * bz))[0]
    for i in r.choice(m, 15): s.crystal(P[i] - N[i] * .02, N[i] + V3(0, .4, -.9) + r.normal(size=3) * .18, r.uniform(.014, .028), r.uniform(.12, .32), s.dom[i], ice, light(ice, .5))
    return s


# ------------------------------------------------------------------ the night cat
def umbrel(d):
    """A black panther the size of a horse. The marks on its coat are stars, and they hold still when it moves fast;
    the end of its tail is not quite there."""
    s = Quad("umbrel", d, nod=-.14, neck_y=.35, neck_z=.63, neck_up=.52, neck_out=.90, stance=.60, claws=.9, lean=True, own_feet="fh"); r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz = s.hx, s.hy, s.hz
    c, b, star, haze = V3(.034, .034, .060), V3(.060, .056, .095), V3(.70, .76, .92), V3(.27, .20, .50); s.c.update(skin=c, belly=b)
    s.trunk(hump=.06, tuck=.52, rump=.98, chest=1.02); s.neckline(1.0, 1.12, 1.05); s.limbs(1.16, low=c, claw=(.55, .57, .66), paw=1.22); hd = grown_cat_head(s); s.use(c, FUR, 0, 0)
    s.add("body", L([(bx * .50, y + .72 * by, .52 * bz, .05, .10, .12), (bx * .55, y + .86 * by, .40 * bz, .042, .075, .10), (bx * .50, y + .70 * by, .22 * bz, .04, .05, .07)]), .035)                        # shoulder blades that stand above the spine, as a stalking cat's do
    grown_paws(s, c)
    s.use(c, FUR, 0, 0); tail_of(s, .056, .026, 8, (-1.05, -.95, -.62, -.36, -.02, .34, .66, .90), at=(0, .865, -.47)); grown_cat(s, head=hd); s.go(.0105, 15000); supple(s)
    grown_claws(s)
    grown_cat_paint(s, V3(.17, .11, .16), V3(.17, .16, .25), V3(.010, .010, .016), V3(.20, .15, .26)); P, N = s.P, s.N; s.shade(V3(.070, .058, .115), s.isin("body", "neck", "hl_u", "hr_u", "fl_u", "fr_u") * ss(.3, 1., N[:, 1]) * .7)
    band = np.exp(-((P[:, 1] - (y - .04 * by + .34 * by * np.sin(P[:, 2] * 3.4 + .9))) / (.30 * by)) ** 2) * s.isin("body", "neck", "hl_u", "hr_u", "fl_u", "fr_u") * ss(.0, .06, np.abs(P[:, 0]))      # the river of light that crosses every clear night
    s.shade(V3(.20, .14, .42), band * ss(.36, .64, s.noise(7., 4)) * .9); s.shade(V3(.34, .36, .66), band * ss(.52, .74, s.noise(13., 9)) * .75)
    side = np.where(s.isin("body", "hl_u", "hr_u", "fl_u", "fr_u", "neck") & (N[:, 1] > -.35) & (P[:, 0] > .03) & ((P - s.P0) @ s.fd < -.75 * hz))[0]; got = []; w = .25 + band[side]
    def spark(i, k, big):
        n = N[i]; x = unit(np.cross(n, [.2, 1, .3])); M = A([x, n, np.cross(x, n)])
        for sg in (1, -1):
            f = V3(sg, 1, 1); bn = s.dom[i] if sg > 0 else s.dom[i].replace("r_", "l_"); s.ball(P[i] * f + n * f * .002, (k, k * .35, k), bn, (1, 1, 1) if big else star, HORN, seg=6, rings=3, basis=M * f, surf="glow" if big else "extra")
            if big:                                                                    # four thin rays
                for q in range(4): a = 1.5708 * q + .4; e = x * np.cos(a) + np.cross(x, n) * np.sin(a); s.tube([tuple((P[i] + n * .003 + e * k * .6) * f) + (k * .30,), tuple((P[i] + n * .003 + e * k * (3.6 if q % 2 else 2.4)) * f) + (.0004,)], bn, (1, 1, 1), None, HORN, sides=3, n=2, surf="glow")
    dust = np.where((P[:, 0] > .012) & ~s.isin("tail", "fr_f", "hr_f", "jaw") & (N[:, 1] > -.35) & (s.hd.into(P)[:, 0] < .80) & (np.linalg.norm(s.hd.into(P) - A([.61, .415, .23]), axis=1) > .14))[0]; far = []                # and dust of stars over all of it, the face too
    for i in r.permutation(dust):
        if len(far) > 150: break
        if far and np.linalg.norm(P[far] - P[i], axis=1).min() < .045: continue
        far.append(i); spark(i, r.choice([.0014, .0020, .0030], p=[.5, .35, .15]), False)
    for i in r.choice(side, 700, replace=False, p=w / w.sum()):                              # stars: a few bright, many faint, thickest in the river
        if len(got) >= 120: break
        if got and np.min(np.linalg.norm(A(got) - P[i], axis=1)) < (.17 if len(got) < 11 else .026): continue
        got.append(P[i]); big = len(got) <= 11; spark(i, r.uniform(.0105, .0145) if big else r.uniform(.0028, .0056), big)
    P_ = A(got[:11]); seen = set()                                                       # and hair-thin lines between the bright ones, like a chart
    for i in range(11):
        for j in np.argsort(np.linalg.norm(P_ - P_[i], axis=1))[1:3]:
            if (min(i, j), max(i, j)) in seen or np.linalg.norm(P_[i] - P_[j]) > .40: continue
            seen.add((min(i, j), max(i, j))); q = [near(s, lerp(P_[i], P_[j], t)) for t in np.linspace(0, 1, 9)]; pts = [s.P[v] + s.N[v] * .002 for v in q]
            nm = lambda k, q=q: {(lambda z: z[0] + "*" + z[2:] if z[:2] in ("fr", "hr") else z)(s.dom[q[min(int(k // 3 * 8 / 11 + .5), 8)]]): 1}
            s.tube([tuple(v) + (.0016,) for v in pts], nm, star * .8, None, HORN, sides=3, n=12, mirror=True)
    # the coat is cropped like velvet; only at the nape, elbows and tail does it come away as smoke
    m = np.where(s.isin("neck", "body") & (N[:, 1] > .25) & (P[:, 2] > .30) & (np.abs(P[:, 0]) < .075) & ((P - s.P0) @ s.fd < -.06))[0]; got = []
    for i in r.permutation(m):                                                              # a low crest of smoke down the nape
        if len(got) >= 120: break
        if got and np.min(np.linalg.norm(A(got) - P[i], axis=1)) < .016: continue
        got.append(P[i]); p, n = P[i], N[i]; f = V3(p[0] * 2.5, -.12, -1); f = unit(f - n * (f @ n)) + r.normal(size=3) * .09; ln = r.uniform(.13, .24); k = r.uniform(.8, 1.15)
        s.lock([tuple(p - n * .010) + (.008 * k,), tuple(p + n * .020 + f * ln * .30) + (.012 * k,), tuple(p + n * .034 + f * ln * .68) + (.010 * k,), tuple(p + n * .040 + f * ln + V3(0, .02, 0)) + (.001,)], {s.dom[i]: 1}, c * 1.1, haze * r.uniform(.30, .70), n=6, soft=n)
    for k in range(300):                                                                    # the tail is furred from its root, longer toward the end
        t = 7.4 * r.random() ** .8; q = min(int(t), 7); a = lerp(s.T[q], s.T[q + 1], t - q); dr = unit(s.T[q + 1] - s.T[q]); o = unit(r.normal(size=3)); o = unit(o - dr * (o @ dr)); R_ = .056 - .030 * t / 8; ln = .060 + .012 * t
        s.lock([tuple(a + o * R_ * .8) + (.008,), tuple(a + o * (R_ + .010) + dr * ln * .35) + (.012,), tuple(a + o * (R_ + .014) + dr * ln * .7) + (.009,), tuple(a + o * (R_ + .010) + dr * ln) + (.001,)], "tail%d" % q, c * 1.15, mix(c * 1.6, haze, .08 * t * r.random()), n=4, soft=o)
    for k in range(95):                                                                     # and the end of the tail comes apart in it
        t = 8 - 3.2 * r.random() ** 1.2; q = min(int(t), 7); a = lerp(s.T[q], s.T[q + 1], t - q); dr = unit(s.T[q + 1] - s.T[q]); o = unit(r.normal(size=3)); o = unit(o - dr * (o @ dr)); ln = r.uniform(.20, .38) * (.55 + .11 * (t - 4)); w_ = r.uniform(.8, 1.3)
        s.lock([tuple(a) + (.010 * w_,), tuple(a + o * .022 + dr * ln * .30) + (.016 * w_,), tuple(a + o * (.030 + .10 * ln) + dr * ln * .68 + V3(0, .02, 0)) + (.014 * w_,), tuple(a + o * (.03 + .18 * ln) + dr * ln + V3(0, .06, 0)) + (.001,)], "tail%d" % q, c * 1.2, mix(haze, V3(.46, .40, .72), r.random()), n=7, soft=o)
    for k in range(9): a = s.T[-1] + r.normal(size=3) * V3(.10, .10, .13) + V3(0, .10, -.14); s.ball(a, r.uniform(.003, .007), "tail7", (1, 1, 1), surf="glow", seg=5, rings=3)                      # and sparks in it
    return s


# --------------------------------------------------------------- the stable's two
def plume(s, p, n, f, ln, w, bone, c, lift=.10, e=None, bars=0):
    """A small feather or a scale: a rib down the middle, a round end, laid on the skin."""
    n = unit(n); f = unit(f - n * (f @ n)); x = np.cross(n, f); vs = (0, .25, .55, .82, 1.); wd = (.50, .92, 1., .74, .12); P_, N_, C_, I_ = [], [], [], []; e = light(c, .25) if e is None else e
    for i, v in enumerate(vs):
        for u in (-1, 0, 1):
            P_.append(p + f * ln * (v - .22 - .06 * abs(u) * v) + x * u * w * wd[i] + n * (.006 + .22 * w * (1 - abs(u)) * (1 - v * .5) + lift * ln * v)); N_.append(unit(n + x * u * .45 - f * lift)); C_.append(mix(c * (.60 + .45 * v) * (1.2 if u == 0 else 1.), e, ss(.70, 1., v) * .8 if not bars else float(i % 2) * .7))
    for i in range(4):
        for j in range(2): k = i * 3 + j; I_ += [[k, k + 1, k + 3], [k + 1, k + 4, k + 3]]
    s.mesh(P_, N_, I_, bone, c, FEATHER, cols=np.clip(C_, 0, 1), along=A([v * ln for v in vs for _ in range(3)]), open_=A([0., .5, 1.] * 5))


def clothe(s, n_, where, dm, flow, tint, ln=2.0, wd=.80, size=None, lift=.10, edge=None, bars=0):
    """Feathers or scales over a part of the skin, none on top of the next."""
    r = s.rng; P, N = s.P, s.N; idx = r.permutation(np.where(where(P, N))[0]); got = []
    for i in idx:
        if len(got) >= n_: break
        q = 1. if size is None else size(P[i])
        if got and np.min(np.linalg.norm(A(got) - P[i], axis=1)) < dm * q: continue
        got.append(P[i]); c = tint(P[i]); plume(s, P[i], N[i], flow(P[i], N[i]), dm * ln * q * r.uniform(.9, 1.15), dm * wd * q, s.dom[i], c, lift, edge if edge is None else edge(c), bars)


class Plumed(Wing):
    """The same arm and the same folding, but with feathers for the skin."""

    def vane(s, path, wide, bones, col, off=0., slot=0., n=8, under=True):
        """One flight feather along path(v). col(v) paints it; slot narrows its outer half."""
        b = s.b; vs = np.linspace(0, 1, n); C0 = A([path(v) for v in vs]); Tn = np.gradient(C0, axis=0); P, N, C, B = [], [], [], []
        for i, v in enumerate(vs):
            t = unit(Tn[i]); x = unit(np.cross(V3(0, 1, 0), t)); up = np.cross(t, x); w = wide * min(1., .45 + v * 3) * (1 - slot * ss(.50, .66, v)) * (1 - ss(.86, 1.06, v) ** 1.5); c = col(v)
            for u in (-1, 0, 1): P.append(C0[i] + x * u * w + up * (off + .10 * wide * (1 - abs(u)))); N.append(unit(up + x * u * .35)); C.append(c * (1.18 if u == 0 else 1. if u > 0 else .88)); B.append(bones(v))
        I = [t for i in range(n - 1) for j in range(2) for t in ([i * 3 + j, i * 3 + j + 1, i * 3 + j + 3], [i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3])]; P, N = A(P), A(N)
        fl = np.cross(P[I[0][1]] - P[I[0][0]], P[I[0][2]] - P[I[0][0]]) @ N[0] < 0; I = [t[::-1] for t in I] if fl else I; f = lambda k: {q: w for q, w in B[k % len(B)].items() if w > .004} or {"body": 1}
        along = np.repeat(np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C0, axis=0), axis=1))]), 3); ac = A([0., .5, 1.] * n); b.mesh(P, N, I, f, C[0], FEATHER, cols=np.clip(C, 0, 1), mirror=True, along=along, open_=ac)
        if under: b.mesh(P - N * .003, -N, [t[::-1] for t in I], f, C[0], FEATHER, cols=np.clip(A(C) * .9 + .06, 0, 1), mirror=True, along=along, open_=ac)

    def plumes(s, r, long, mid, small):
        """long(k, v), mid(k, v), small(k, v): the paint of flight feathers, coverts and the little ones on the arm."""
        W = s.W; tip = [W + d * l for d, l in zip(s.d, s.ln)]
        curve = lambda i, t: lerp(W, tip[i], t) + V3(0, 1, 0) * s.ln[i] * (.10 * np.sin(np.pi * t) - .03 * t) + V3(0, 0, -1) * s.ln[i] * .10 * t * t * (1 - i / 4)
        def hand(q): i = min(int(q), 2); f = q - i; return (lambda v: lerp(curve(i, v), curve(i + 1, v), f)), (lambda v: {"wing_*_f%d" % i: 1 - f, "wing_*_f%d" % (i + 1): f})
        def armline(u): return lerp(W, s.E, u / .5) if u < .5 else lerp(s.E, s.S, (u - .5) / .5)
        def arm(u):
            a, e = armline(u), lerp(tip[3], s.back, u); e = e + (lerp(W, s.S, u) - e) * .16 * np.sin(np.pi * u)
            def path(v):
                p = lerp(a, e, v) + V3(0, 1, 0) * .05 * np.sin(np.pi * v) * s.ln[3]
                return lerp(curve(3, v), p, min(u / .12, 1))
            def wf(v):
                k = (1 - v) * ss(0, .14, u); m = "wing_*_arm" if u < .5 else "wing_*"; o = {"wing_*_f3": (1 - k) * (1 - u), "body": (1 - k) * u}
                if .4 < u < .6: t = (u - .4) / .2; o["wing_*_arm"] = k * (1 - t); o["wing_*"] = k * t
                else: o[m] = o.get(m, 0) + k
                return o
            return path, wf
        cut = lambda path, a, b_: (lambda v: path(a + (b_ - a) * v))
        for k, u in enumerate(np.linspace(.04, .97, 15)): p, w = arm(u); s.vane(p, .070 * s.ln[3], w, lambda v, k=k: long(k + 11, v), off=-.004)
        for k in range(11): q = (10 - k) / 10 * 3; p, w = hand(q); s.vane(p, .062 * s.ln[0], w, lambda v, k=k: long(k, v), off=.0016 * k, slot=.45, n=10)
        for row, (n_, reach, wide, hue) in enumerate(((26, .50, .058, mid), (28, .27, .052, mid), (30, .13, .046, small))):
            for k in range(n_):
                q = k / (n_ - 1) * 2 - .02; h = .012 + .010 * row
                if q < .85: p, w = hand((.85 - q) / .85 * 3) if False else hand(3 * (q / .85)); a_ = .02
                else: p, w = arm((q - .85) / 1.15 * .98); a_ = -.02
                s.vane(cut(p, a_, reach * (1 + .10 * np.sin(k * 2.4))), wide * s.ln[3], (lambda v, w=w, a_=a_, reach=reach: w(max(a_ + (reach - a_) * v, 0))), lambda v, k=k, row=row, hue=hue: hue(k + row * 7, v), off=h, n=5, under=False)


def griffin(d):
    """A harpy eagle in front, a lion behind: slate crest, barred wings, a coat like dry grass."""
    s = Quad("griffin", d, nod=-.10, neck_y=.42, neck_up=.86, neck_out=.50, stance=.66, claws=1.2, lean=True, own_feet="f"); r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H
    c, b = V3(.42, .285, .135), V3(.62, .50, .34); slate, ash, white, ink = V3(.135, .135, .150), V3(.40, .40, .41), V3(.74, .71, .65), V3(.050, .050, .058); horn = V3(.075, .072, .078); foot_ = V3(.46, .36, .15)
    s.c.update(skin=c, belly=b); s.trunk(hump=.08, tuck=.34, rump=.96, chest=1.10); s.neckline(1.05, 1.2, 1.25); s.limbs(1.12, low=dark(c, .10), claw=(.10, .09, .08), paw=1.15)
    # talons: scaled like old brass, knuckled, and made for one thing
    ankle = s.F[2][1]; q = s.lr; g = V3(s.F[3][0], 0, s.F[3][2]); T_ = lambda p, w, u=None: tuple(p) + (w * q, (u or w) * q, (u or w) * q); s.use(foot_, SCALE, 0, 0)
    s.add("f*_f", L([T_(s.F[2] + V3(0, .3 * q, 0), .80), T_(g + V3(0, 1.0 * q, -.1 * q), .74), T_(g + V3(0, .75 * q, .25 * q), .95, .70)]), .015, floor=True)
    for a_, l in ((-.55, 2.1), (.0, 2.5), (.55, 2.1), (3.05, 1.35)):
        f = V3(np.sin(a_), 0, np.cos(a_)); o = g + V3(0, .62 * q, .2 * q)
        s.add("f*_f", L([T_(o, .50), T_(o + f * l * .35 * q + V3(0, .16 * q, 0), .46, .50), T_(o + f * l * .55 * q - V3(0, .10 * q, 0), .36), T_(o + f * l * .78 * q + V3(0, .02 * q, 0), .40, .44), T_(o + f * l * q - V3(0, .20 * q, 0), .34)]), .010, floor=True)
        s.spike(o + f * (l + .10) * q - V3(0, .12 * q, 0), f + V3(0, .25, 0), .24 * q, 1.45 * q, "f*_f", horn, dark(horn, .4), bend=(0, -.95 * q, 0), mirror=True, sides=7, n=7)
    # the head: a hook, a shelf of brow, and eyes that face forward
    s.use(ash, FUR, 0, 0); a = .58 * hz
    s.add("head", L([R(-.85 * hz, -.04 * hy, .74 * hx, .74 * hy, .80 * hy), R(-.15 * hz, .06 * hy, 1.00 * hx, .92 * hy, .86 * hy), R(.38 * hz, .02 * hy, .80 * hx, .72 * hy, .66 * hy), R(a + .10 * sn, -.04 * hy, .50 * hx, .50 * hy, .46 * hy)]), .03)
    s.add("head", L([R(-.10 * hz, .52 * hy, .16 * hx, .14 * hy, .2 * hy, .66 * hx), R(.36 * hz, .50 * hy, .17 * hx, .13 * hy, .2 * hy, .60 * hx), R(.74 * hz, .30 * hy, .11 * hx, .09 * hy, .14 * hy, .36 * hx)]), .014)
    s.use(foot_ * 1.1, SKIN); s.add("head", L([R(a - .02 * sn, .06 * hy, .44 * hx, .38 * hy, .36 * hy), R(a + .26 * sn, .06 * hy, .38 * hx, .36 * hy, .32 * hy)]), .008)                       # the cere
    s.use(horn, HORN); s.add("head", L([R(a + .24 * sn, .05 * hy, .36 * hx, .37 * hy, .34 * hy), R(a + .58 * sn, .03 * hy, .29 * hx, .34 * hy, .36 * hy), R(a + .82 * sn, -.12 * hy, .20 * hx, .27 * hy, .34 * hy), R(a + .96 * sn, -.38 * hy, .11 * hx, .20 * hy, .22 * hy), R(a + .99 * sn, -.66 * hy, .030 * hx, .08 * hy, .12 * hy)]), .006)
    s.use(mix(horn, foot_, .3), HORN); s.add("jaw", L([R(.12 * hz, -.60 * hy, .52 * hx, .20 * hy, .20 * hy), R(a + .15 * sn, -.56 * hy, .34 * hx, .14 * hy, .18 * hy), R(a + .72 * sn, -.56 * hy, .20 * hx, .10 * hy, .14 * hy)]), .012)
    s.mouth(.22 * hz, a + .92 * sn, -.40 * hy, 1.2 * hx, .006, -.10 * hy); s.use(dark(horn, .6), SKIN); s.add("head", Ball(H(a + .16 * sn, .14 * hy, .40 * hx), (.09 * hx, .06 * hy, .12 * hx), s.ang), .004, cut=True)
    s.lid_col = ash * .55; s.eye_at(.34 * hz, .20 * hy, .64 * hx, .165 * hx, (.70, .12, .70), 1.5, "round"); s.at_mouth = H(a + sn, -.4 * hy); s.use(c, FUR, 0, 0)
    s.add("body", L([(bx * .45, y + .62 * by, .58 * bz, .08, .10, .11), (bx * .74, y + .54 * by, .34 * bz, .09, .12, .12), (bx * .60, y + .52 * by, -.10 * bz, .05, .06, .06)]), .06)
    S = V3(bx * .66, y + by * .70, bz * .40); E = S + V3(.36, .12, -.24); W_ = E + V3(.54, .10, .36); wing = Plumed(s, S, E, W_, (1.62, 1.55, 1.25, .95), (bx * .62, y + by * .50, -bz * .55)); s.use(slate, FUR, 0, 0); wing.arm(.050); s.use(c, FUR, 0, 0)
    tail_of(s, .046, .026, 6, (-.55, -.62, -.40, -.05, .35, .60)); s.go(.0110, 15000); P, N = s.P, s.N
    # paint of the flight feathers: barred like the harpy's, white where the bars part
    def long(k, v): bar = .5 + .5 * np.cos((v * (5.5 if k < 11 else 4.) + .05 * k) * 6.283); return mix(mix(white * .92, slate * 1.1, ss(.35, .60, bar)), ink, ss(.88, .97, v))
    def mid(k, v): return mix(mix(slate * (.9 + .25 * ((k * 37) % 7) / 7), ash, .15), white, ss(.86, .95, v) * .75)
    def small(k, v): return mix(slate * .8, ash * .8, ss(.5, 1., v) * .5 + .2 * ((k * 29) % 5) / 5)
    wing.plumes(.050, long, mid, small)
    # lion: darker along the spine, pale below, a brindle one has to look for
    s.shade(V3(.27, .165, .075), s.isin("body") * ss(.55, .98, N[:, 1]) * .55); s.stripes(V3(.30, .19, .09), 21., .35); s.shade(ash, s.isin("head", "jaw") * ss(a + .02 * sn, a - .10 * sn, (P - s.P0) @ s.fd) * 1.); s.shade(mix(slate, ash, .6), s.isin("neck") * 1.); s.shade(mix(white, ash, .5), np.maximum(s.isin("body") * ss(.02, .14, P[:, 2] / bz), s.isin("fl_u", "fr_u", "fl_l", "fr_l") * 1.)); s.shade(foot_ * .62, s.isin("fl_f", "fr_f") * ss(.3, -.6, N[:, 1]) * .5)
    # eagle: white breast, black collar, grey head; the feathers thin out into the lion's coat behind the shoulder
    front = lambda P: P[:, 2] / bz; z0 = lambda P: .18 + .14 * np.sin(P[:, 1] * 23 + P[:, 0] * 11)
    def tint(p):
        up = ((p - s.NB) @ unit(s.P0 - s.NB)) / np.linalg.norm(s.P0 - s.NB); fr = p[2] - lerp(s.NB, s.P0, np.clip(up, 0, 1))[2]
        t = white if fr > .02 or p[1] < y else slate
        if .34 < up < .78: t = slate * 1.7 if up < .70 else slate * 1.5
        if up > .78: t = ash
        return t * r.uniform(.82, 1.08)
    down = lambda p, n: V3(p[0] * .5, -1.0, -.30 if n[2] > 0 else -.75)
    clothe(s, 330, lambda P, N: s.isin("neck") & ((P - s.P0) @ s.fd < .02), .042, down, tint, ln=2.4, wd=.72)
    clothe(s, 240, lambda P, N: s.isin("body") & (front(P) > z0(P)), .056, down, tint, ln=2.3, wd=.74); clothe(s, 110, lambda P, N: s.isin("body") & (front(P) > z0(P) - .28) & (front(P) < z0(P) + .04), .060, lambda p, n: V3(p[0] * .3, -.7, -1.), lambda p: mix(c, white if p[1] < y else slate, r.uniform(.2, .7)), ln=2.0, wd=.60)
    clothe(s, 150, lambda P, N: s.isin("fl_u", "fr_u", "fl_l", "fr_l") & (P[:, 1] > ankle * 1.05), .048, lambda p, n: V3(p[0] * .1, -1, -.35), lambda p: mix(white, ash, r.uniform(0, .45)) * .95, ln=2.6, wd=.70, lift=.16, bars=1, edge=lambda c_: slate * 1.4)            # barred trousers down to the brass
    clothe(s, 150, lambda P, N: s.isin("head") & ((P - s.P0) @ s.fd < .30 * hz), .026, lambda p, n: V3(p[0] * .8, -.35, -1.), lambda p: ash * r.uniform(.85, 1.15), ln=2.2, wd=.72, lift=.06)
    # the double crest, raised when it hears something
    for k in range(15):
        u = (k - 7) / 7; sg = np.sign(u) if u else 1; root = H((-.30 - .16 * abs(u)) * hz, (.86 - .20 * abs(u)) * hy, u * .58 * hx); lnk = hy * (1.55 + .95 * np.exp(-((abs(u) - .62) / .22) ** 2)) * r.uniform(.92, 1.05); dr = unit(-s.fd * .95 + s.up * (.72 + .25 * abs(u)) + V3(u * .55, 0, 0)); x = unit(np.cross(dr, V3(1.0 - .55 * abs(u), .25, .55 * (1 if u >= 0 else -1)))); nn = unit(np.cross(x, dr)); G = []; C = []
        vs = np.linspace(0, 1, 7)
        for v in vs:
            for w_ in (-1, 0, 1): G.append(root + dr * lnk * v - s.fd * .16 * lnk * v * v + x * w_ * hx * .20 * (.5 + 1.2 * v) * (1 - ss(.70, 1.08, v) ** 1.4) + nn * .008 * (1 - abs(w_))); C.append(mix(mix(slate, ink, ss(.1, .5, v)), ash * 1.2, ss(.90, 1., v) * .8) * (1.3 if w_ == 0 else 1))
        s.shell(A(G).reshape(7, 3, 3), "head", ink, SKIN, thick=.003, C=np.clip(C, 0, 1), inner=.9)
    s.tufts(150, lambda P, N, b_: s.isin("tail5") * 1., .20, .011, dark(c, .45), ink, lift=.35, flow=lambda p, n: (0, .1, -1), seg=4); s.tufts(260, lambda P, N, b_: s.isin("body") * ss(.05, -.4, front(P)) + s.isin("hl_u", "hr_u") * .6, .060, .010, None, light(c, .25), lift=.22, flow=lambda p, n: (0, -.4, -1))
    s.tufts(90, lambda P, N, b_: s.isin("hl_u", "hr_u", "hl_l", "hr_l") * ss(-.2, -.8, N[:, 2]), .11, .013, dark(c, .25), light(c, .1)); return s


def drake(d):
    """A young fire drake: black as a hearth, every scale lipped with copper, and the fire it was hatched in still showing
    between the plates of its belly and throat."""
    s = Quad("drake", d, surf=SCALE, nod=-.22, neck_y=.34, neck_up=.70, neck_out=.72, stance=.76, cracks=.10, claws=1.35); r = s.rng; bx, by, bz, y, nk = s.bx, s.by, s.bz, s.y0, s.nk; hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H
    hide, bel, wine, copper, horn = V3(.120, .078, .066), V3(.58, .235, .075), V3(.235, .052, .034), V3(.60, .285, .105), V3(.085, .070, .066); pale = V3(.50, .40, .29); s.c.update(skin=hide, belly=bel)
    s.trunk(hump=.12, tuck=.24, rump=.96, chest=1.16); s.neckline(1.30, 1.45, 1.40); s.limbs(1.18, low=dark(hide, .15), claw=(.060, .050, .047), paw=1.22); s.use(hide, SCALE, .10, 0)
    s.add("body", L([(bx * .45, y + .64 * by, .62 * bz, .10, .11, .12), (bx * .76, y + .55 * by, .36 * bz, .12, .14, .15), (bx * .60, y + .55 * by, -.10 * bz, .06, .08, .08)]), .07)
    # a blunt, heavy head: more ram than snake
    s.use(hide, SCALE, .04); a = .66 * hz
    s.add("head", L([R(-.90 * hz, .02 * hy, .80 * hx, .80 * hy, .84 * hy), R(-.20 * hz, .14 * hy, 1.04 * hx, .90 * hy, .82 * hy), R(.36 * hz, .08 * hy, .84 * hx, .74 * hy, .60 * hy), R(a + .30 * sn, -.04 * hy, .62 * hx, .52 * hy, .46 * hy), R(a + .78 * sn, -.06 * hy, .56 * hx, .48 * hy, .42 * hy), R(a + 1.14 * sn, -.18 * hy, .38 * hx, .36 * hy, .32 * hy)]), .02)
    s.add("head", L([R(-.15 * hz, .78 * hy, .15 * hx, .15 * hy, .2 * hy, .68 * hx), R(.28 * hz, .68 * hy, .20 * hx, .18 * hy, .24 * hy, .68 * hx), R(.72 * hz, .36 * hy, .11 * hx, .10 * hy, .14 * hy, .44 * hx)]), .016); s.add("head", Ball(H(-.08 * hz, -.26 * hy, .76 * hx), (.36 * hx, .52 * hy, .48 * hz), s.ang), .025)
    for i in range(4): t = a + (.10 + .24 * i) * sn; s.use(dark(hide, .35), SKIN); s.add("head", Chain([tuple(H(t - abs(x) * .16 * sn, (.40 - .05 * i) * hy - .10 * hy * x * x, x * .46 * hx)) + (.006,) for x in np.linspace(-1, 1, 7)]), .008, cut=True)
    s.use(hide, SCALE, .04); s.add("head", Ball(H(a + 1.00 * sn, .22 * hy, .30 * hx), (.17 * hx, .15 * hy, .20 * hx), s.ang), .012); s.add("head", L([R(.05 * hz, -.34 * hy, .10 * hx, .10 * hy, .11 * hy, .88 * hx), R(a, -.30 * hy, .10 * hx, .09 * hy, .11 * hy, .62 * hx), R(a + .85 * sn, -.34 * hy, .08 * hx, .08 * hy, .09 * hy, .48 * hx)]), .012)
    s.add("jaw", L([R(-.20 * hz, -.68 * hy, .76 * hx, .30 * hy, .32 * hy), R(.35 * hz, -.78 * hy, .60 * hx, .20 * hy, .26 * hy), R(a + .55 * sn, -.74 * hy, .46 * hx, .16 * hy, .22 * hy), R(a + 1.02 * sn, -.70 * hy, .36 * hx, .15 * hy, .24 * hy)]), .014)
    s.mouth(.0, a + 1.6 * sn, -.50 * hy, 1.4 * hx, .013, .05 * hy); s.use(dark(hide, .7), SKIN); s.add("head", Ball(H(a + 1.08 * sn, .24 * hy, .35 * hx), (.06 * hx, .07 * hy, .09 * hx)), .005, cut=True); s.use(hide, SCALE)
    s.eye_at(.32 * hz, .38 * hy, .72 * hx, .135 * hx, (.74, .18, .66), 1.45); s.fangs(a + 1.00 * sn, -.42 * hy, -.58 * hy, .38 * hx, .28 * hy, 9, .85, .1 * hz); s.tongue(.1 * hz, a + .90 * sn, -.56 * hy, .22 * hx); s.at_mouth = H(a + sn, -.4 * hy)
    S = V3(bx * .68, y + by * .72, bz * .42); E = S + V3(.40, .13, -.28); W_ = E + V3(.60, .10, .40); wing = Wing(s, S, E, W_, (1.62, 1.60, 1.38, 1.10), (bx * .58, y + by * .50, -bz * .60)); s.use(hide, SCALE, .05, 0); wing.arm(.062)
    s.tail(6, bx * .52, .16, .22); F0, K0 = list(s.F), list(s.K); s.go(.0118, 17000); P, N = s.P, s.N
    s.shade(wine, ss(.40, .66, s.noise(4., 2)) * .55); s.shade(copper, s.isin("head") * ss(.30, 1.15, (P - s.P0) @ s.fd / (hz + sn)) * ss(-.2, .6, N[:, 1]) * .45); s.shade(copper * .8, s.isin("fl_l", "fr_l", "hl_l", "hr_l", "fl_f", "fr_f", "hl_f", "hr_f") * ss(.45, .70, s.noise(6., 5)) * .35)
    under = s.isin("body", "neck") * ss(.05, -.65, N[:, 1] - .55 * N[:, 2] * s.isin("neck")); s.shade(bel, under * .9); s.code = np.where(under > .45, SCALE * 16 + 11, s.code)
    ht_ = ((P - s.P0) @ s.fd); hu_ = ((P - s.P0) @ s.up); on = s.isin("head") & (P[:, 0] > -.25 * hx)                    # three claws went across its nose once
    for k in range(3): s.shade(V3(.50, .36, .30), on * ss(.0075, .003, np.abs(ht_ - (a + (.10 + .21 * k) * sn) + P[:, 0] * .45 - .01 * np.sin(hu_ * 60))) * ss(-.35 * hy, -.1 * hy, hu_))
    wing.skin(.062, V3(.105, .075, .066), V3(.155, .030, .020), V3(.82, .300, .045), V3(.95, .50, .12), ragged=.07)
    # its scales are the skin's own (mob_hide.gdshader): coal along the back, wine down the flanks, here and there one gone to copper
    dock = s.T[0]; NB, P0 = s.NB, s.P0; coal = V3(.082, .070, .070); hid = (1 - np.clip(under * 1.4, 0, 1)) * ~s.isin("jaw")
    s.shade(coal, hid * ss(-.25, .75, N[:, 1] + (s.noise(5., 7) - .5) * .8) * .85); s.shade(wine * 1.15, hid * ss(.35, -.35, N[:, 1] + (s.noise(7., 3) - .5)) * .55 * s.isin("body", "neck", "tail", "fl_u", "fr_u", "hl_u", "hr_u")); s.shade(copper * .75, hid * ss(.60, .78, s.noise(16., 9)) * .5)
    # throat, breast and belly: broad plates one behind the other, with the fire showing where they part
    arc = spline([tuple(P0 + V3(0, -hy * .9, .0)), tuple(lerp(P0, NB, .55) + V3(0, -by * .42, .10)), tuple(NB + V3(0, -by * .62, .14)), (0, y - by * .55, bz * .96), (0, y - by * 1.02, bz * .52), (0, y - by * .82, -.10 * bz), (0, y - by * .58, -.60 * bz)], 120); ln_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(arc, axis=0), axis=1))]); front = np.where(s.isin("neck", "body") & (np.abs(P[:, 0]) < .02) & (N[:, 1] < .3))[0]; belly = []; np_ = 23
    for k in range(np_):
        t = (k + .5) / np_; c = A([np.interp(t * ln_[-1], ln_, arc[:, j]) for j in range(3)]); c2 = A([np.interp(min(t + .02, 1) * ln_[-1], ln_, arc[:, j]) for j in range(3)]); f = unit(c2 - c); out = unit(V3(0, f[2], -f[1]) * (1 if f[2] < 0 else -1)); out = out if out @ (c - V3(0, y, .3 * bz)) > 0 or t < .35 else -out
        i = front[np.argmin(np.linalg.norm(P[front] - c, axis=1))]; hw = float(np.interp(t, [0, .2, .5, .75, 1], [.085, .120, .205, .185, .120])); hot = mix(bel, V3(.34, .11, .045), ss(.25, .0, np.abs(t - .45)) * .2 + .25 * r.random())
        belly.append((P[i], N[i], f, ln_[-1] / np_ * 1.75, hw, s.dom[i], hot * .85, mix(hot, V3(.92, .55, .22), .6)))
    snug(s, belly, keel=.0, thick=.004)
    # horns: two great ones swept back and out, one with its tip gone; smaller ones down the jaw
    def hn(rows, n=20, tip_=pale, m=True, ridge=.07): s.tube([tuple(H(*q[:3])) + (q[3],) for q in rows], "head", dark(horn, .35), tip_, HORN, sides=9, n=n, ridge=ridge, mirror=m)
    hn([(-.35 * hz, .62 * hy, .52 * hx, .058), (-1.00 * hz, 1.20 * hy, .95 * hx, .052), (-1.95 * hz, 1.35 * hy, 1.40 * hx, .040)]); s.tube([tuple(H(-1.92 * hz, 1.35 * hy, 1.38 * hx)) + (.041,), tuple(H(-2.70 * hz, 1.65 * hy, 1.45 * hx)) + (.024,), tuple(H(-3.15 * hz, 2.35 * hy, 1.15 * hx)) + (.002,)], "head", mix(horn, pale, .6), pale, HORN, sides=9, n=14, ridge=.07)
    p = H(-1.92 * hz, 1.35 * hy, 1.38 * hx) * MIR; s.tube([tuple(p) + (.041,), tuple(p - s.fd * .07 + V3(-.01, .01, 0)) + (.036,), tuple(p - s.fd * .085 + V3(-.01, .012, 0)) + (.012,)], "head", mix(horn, pale, .6), pale * 1.1, HORN, sides=7, n=5)
    hn([(-.45 * hz, .10 * hy, .88 * hx, .034), (-.95 * hz, .18 * hy, 1.35 * hx, .025), (-1.45 * hz, .55 * hy, 1.50 * hx, .002)], 12); hn([(-.35 * hz, -.40 * hy, .90 * hx, .026), (-.75 * hz, -.55 * hy, 1.20 * hx, .018), (-1.10 * hz, -.45 * hy, 1.32 * hx, .002)], 10)
    for k in range(5): s.spike(H((.75 - .26 * k) * hz, -.98 * hy, (.36 + .07 * k) * hx), (.35, -1, -.7), .016, .050 + .014 * k, "jaw", horn, pale, mirror=True)
    s.spike(H(a + .74 * sn, .34 * hy), s.up - s.fd * .15, .034, .115, "head", horn, pale, bend=tuple(-s.fd * .04), sides=8, kind=HORN)
    # the spine: broken-topped plates, none where a rider sits
    m_ = np.where((np.abs(P[:, 0]) < .03) & (N[:, 1] - N[:, 2] * .4 > .3) & s.isin("neck", "body"))[0]
    def fin(p, h, bone):
        G = [[p + V3(0, h * v - h * .12, -h * (.55 * v * v) + u * h * .34 * (1 - v) ** .7) for u in (-1, -.3, .3, 1)] for v in (0, .35, .7, 1.)]; C = [mix(horn, pale, ss(.3, 1., v) * .8) for v in (0, .35, .7, 1.) for _ in range(4)]
        for sg in (1, -1): s.shell([[q + V3(sg * .010 * (1 - v_ / 3), 0, 0) for q in row][::sg] for v_, row in enumerate(G)], bone, horn, HORN, thick=.003, C=A(C), inner=.9)
    for z in np.linspace(1.35, .52, 8): i = m_[np.argmin(np.abs(P[m_, 2] - z * bz))]; fin(P[i], .115 * r.uniform(.8, 1.2), s.dom[i])
    for z in np.linspace(-.42, -.98, 5): i = m_[np.argmin(np.abs(P[m_, 2] - z * bz))]; fin(P[i], .125 * r.uniform(.8, 1.2), s.dom[i])
    for i in range(s.tn):
        for j in range(3): t = i + j / 3; p = lerp(s.T[i], s.T[i + 1], j / 3); fin(p + V3(0, bx * .52 * (1 - .84 * t / s.tn) * .85, 0), .125 * (1 - t / (s.tn * 1.4)) * r.uniform(.85, 1.15), "tail%d" % i)
    e = s.T[-1]; dt = unit(s.T[-1] - s.T[-2])                                                       # a club of horn at the end of it
    s.ball(e + dt * .03, (.062, .050, .095), "tail5", horn, HORN, seg=10, rings=7)
    for k, (u, v) in enumerate(((1, .1), (.8, .8), (.0, 1.))): s.spike(e + dt * .02 + V3(u * .04, v * .03, 0), V3(u, v, 0) + dt * .8, .024, .13, "tail5", horn, pale, mirror=u > 0, sides=6)
    return s


RECIPES = {f.__name__: f for f in (aldervane, azkar, hoarking, umbrel, griffin, drake)}
