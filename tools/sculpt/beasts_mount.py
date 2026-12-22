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
        b, W, rg = s.b, s.W, s.b.rng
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
            rough = rg.uniform(-1, 1, nc) * ragged; rough[[0, -1]] = 0; G, uu, vv, B = [], [], [], []
            for i in range(nr):
                for j in range(nc): v, u = i / (nr - 1), j / (nc - 1); G.append(fn(u, v * (1 + rough[j] * v ** 6))); uu.append(u); vv.append(v); B.append(wf(u, v))
            G, uu, vv = A(G), A(uu), A(vv); b.sheet(G.reshape(nr, nc, 3), lambda i: {k: w for k, w in B[i % len(B)].items() if w > .004} or {"body": 1}, web, cols=paint(G, uu, vv), mirror=True, open_=1.)
        for i in range(3):
            fn = lambda u, v, i=i: (lerp(curve(i, v), curve(i + 1, v), u) - W) * (1 - scallop * np.sin(np.pi * u) * v ** 2) + W + V3(0, 1, 0) * sag * np.sin(np.pi * u) * v * s.ln[i] * 1.2
            panel(fn, lambda u, v, i=i: {"wing_*_f%d" % i: 1 - u, "wing_*_f%d" % (i + 1): u}, 11, 9, i)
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
        panel(fn, wf, 11, 15, 4)
        G = []                                                                       # the small sail before the elbow
        for i in range(4):
            for j in range(9): u, v = j / 8, i / 3; a = armline(1 - u); f = lerp(s.S + V3(0, .02, .02), W, u) + V3(0, 0, -.06) * np.sin(np.pi * u); G.append(lerp(a, f, v))
        b.sheet(A(G).reshape(4, 9, 3), lambda i: {"wing_*": 1 - ss(.3, .7, (i % 9) / 8), "wing_*_arm": ss(.3, .7, (i % 9) / 8) + 1e-3}, web, cols=np.tile(web * .85, (36, 1)), mirror=True, open_=1.)


# ------------------------------------------------------------------ the dragon
def aldervane(d):
    """A dragon the colour of the wood it sleeps in: bark hide, leaves of copper for scales, branching horns."""
    s = Quad("aldervane", d, surf=SCALE, nod=-.16, neck_y=.30, neck_up=.80, neck_out=.62, stance=.74, cracks=.12, claws=1.25)
    hide, bel, copper, gold, horn, moss = V3(.135, .098, .066), V3(.48, .345, .185), V3(.335, .150, .055), V3(.66, .42, .13), V3(.27, .205, .145), V3(.215, .235, .085)
    s.c.update(skin=hide, belly=bel); r = s.rng; bx, by, bz, y, nk = s.bx, s.by, s.bz, s.y0, s.nk; hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H
    m1 = s.NB + V3(0, .30 * nk, .42 * nk); m2 = s.NB + V3(0, .60 * nk, .53 * nk); joint(s, "neck2", "neck", m1)
    s.trunk(hump=.06, tuck=.30, rump=.94, chest=1.10); s.limbs(1.06, low=dark(hide, .25), claw=(.085, .07, .06), paw=1.12); s.use(hide, SCALE, .12, 0)
    s.add("body", L([(0, y - .30 * by, .80 * bz, .07, .20, .26), (0, y - .55 * by, .45 * bz, .09, .20, .22), (0, y - .45 * by, .05 * bz, .06, .15, .15)]), .08)                               # keel of the breast
    s.add("body", L([(bx * .45, y + .64 * by, .62 * bz, .10, .11, .12), (bx * .74, y + .55 * by, .36 * bz, .11, .14, .14), (bx * .60, y + .55 * by, -.10 * bz, .06, .08, .08)]), .07)
    a = V3(0, y + .10 * by, .62 * bz); w0, w1 = bx * .72, hx * .98
    s.add("neck", L([T(a, w0, by * .80, by * .82), T(s.NB + V3(0, .02, .02), bx * .56, by * .58, by * .62), T(m1, bx * .42, by * .44, by * .46)]), .07)
    s.add("neck2", L([T(m1, bx * .42, by * .44, by * .46), T(m2, w1 * .92, by * .37, by * .38), T(s.P0 + V3(0, .0, -.02), w1 * .78, hy * .90, hy * .95)]), .04)
    line = [s.NB, m1, m2, s.P0]                                                      # rings of the throat
    for i in range(15):
        t = i / 14 * 2.9; k = min(int(t), 2); c = lerp(line[k], line[k + 1], t - k); f = unit(line[k + 1] - line[k]); n = V3(0, -f[2], f[1]); wd = np.interp(t, [0, 1, 2, 3], [bx * .56, bx * .42, w1 * .92, w1 * .78]); dn = np.interp(t, [0, 1, 2, 3], [by * .62, by * .46, by * .38, hy * .92])
        s.use(mix(hide, bel, .7), SCALE, .1); s.add("neck" if t < 1 else "neck2", Chain([tuple(c + V3(x * wd * .72, 0, 0) + n * dn * (.97 - .30 * x * x)) + (.026 - .010 * x * x,) for x in np.linspace(-1, 1, 7)]), .016)
    for i in range(8): z = (.72 - i * .20) * bz; s.use(mix(hide, bel, .7), SCALE, .1); s.add("body", Chain([(x * bx * .58, y - by * (float(np.interp(z / bz, [-.7, -.48, -.06, .34, .72], [.58, .62, .64, 1.08, .92])) - .28 * x * x), z - .03 * x * x, .046 - .016 * x * x) for x in np.linspace(-1, 1, 7)]), .018)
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
    s.tail(6, bx * .50, .13, .16); s.go(.0125, 21000); P, N = s.P, s.N
    s.shade(copper * .8, ss(.05, .75, N[:, 1]) * .55 * (s.code // 16 == SCALE) * ~s.isin("jaw")); s.shade(moss, ss(.55, .95, N[:, 1]) * s.isin("body") * .5); s.shade(copper, s.isin("head") * ss(.3, .9, N[:, 1]) * .5)
    wing.skin(.062, V3(.17, .11, .075), V3(.155, .062, .030), V3(.40, .185, .050), V3(.50, .30, .10), ragged=.05)

    def leaf(p, n, f, ln, w, bone, c, lift=.10, e=gold):
        """A scale like a fallen leaf: a rib down the middle, a point, the edges turned up."""
        n = unit(n); f = unit(f - n * (f @ n)); x = np.cross(n, f); vs = (0, .22, .52, .80, 1.); wd = (.50, .95, .98, .55, .03); P_, N_, C_, I_ = [], [], [], []
        for i, v in enumerate(vs):
            for u in (-1, 0, 1):
                P_.append(p + f * ln * (v - .22) + x * u * w * wd[i] + n * (.008 + .24 * w * (1 - abs(u)) * (1 - v * .5) + lift * ln * v)); N_.append(unit(n + x * u * .45 - f * lift)); C_.append(mix(c * (.62 + .42 * v) * (1.25 if u == 0 else 1.), e, max(ss(.62, 1.05, v) * .55, .32 * (abs(u) == 1) * v)))
        for i in range(4):
            for j in range(2): k = i * 3 + j; I_ += [[k, k + 1, k + 3], [k + 1, k + 4, k + 3]]
        s.mesh(P_, N_, I_, bone, c, SKIN, cols=np.clip(C_, 0, 1), open_=.95)
    fall = (copper, copper, V3(.50, .285, .075), V3(.215, .115, .06), V3(.40, .20, .06), hide * 1.3, moss)                          # the colours of one autumn
    tint = lambda: mix(fall[r.integers(len(fall))], fall[r.integers(len(fall))], r.uniform(0, .5)) * r.uniform(.8, 1.1)
    Tz = s.T
    for part, n_, w, dm in (("neck", 130, lambda P, N: (N[:, 1] - N[:, 2] * .8 > -.10), .066), ("body", 210, lambda P, N: (N[:, 1] > .02), .092), ("tail", 170, lambda P, N: (N[:, 1] > -.15), .070), ("fl_u", 16, lambda P, N: P[:, 0] * N[:, 0] > 0, .075), ("fr_u", 16, lambda P, N: P[:, 0] * N[:, 0] > 0, .075), ("hl_u", 24, lambda P, N: P[:, 0] * N[:, 0] > 0, .080), ("hr_u", 24, lambda P, N: P[:, 0] * N[:, 0] > 0, .080)):
        idx = r.permutation(np.where(s.isin(part) * w(P, N))[0]); got = []
        for i in idx:
            if len(got) >= n_: break
            q = 1. if part != "tail" else float(np.interp(P[i][2], [Tz[-1][2], Tz[0][2]], [.42, 1.]))
            if part == "neck": q = float(np.interp(P[i][1], [s.NB[1], s.P0[1]], [1.15, .72]))
            if got and np.min(np.linalg.norm(A(got) - P[i], axis=1)) < dm * q: continue
            got.append(P[i]); fl = V3(P[i][0] * .4, -.10, -1) if part in ("body", "tail") else (V3(0, -.75, -.65) if part == "neck" else V3(0, -1, -.35)); leaf(P[i], N[i], fl, dm * 2.0 * q * r.uniform(.9, 1.15), dm * .80 * q, s.dom[i], tint())
    # crest: tall leaves stood on edge down the spine, none where a rider sits
    def crest(p, h, bone, back=.7, c=None):
        c = copper if c is None else c; f = unit(V3(0, back * .55, -1)); up = unit(V3(0, 1, -back)); vs = np.linspace(0, 1, 7); prof = [.55, .95, 1., .88, .66, .36, .02]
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
        s.shell(G, tb, copper, CHITIN, thick=.008, C=np.clip([mix(copper * (.75 + .3 * v) * (1.3 if u == 0 else 1), gold, max(.8 * (u == 1), ss(.6, 1, v) * .6)) for v in vs for u in (0, .5, 1.)], 0, 1), inner=.7)
    # horns that branch like old wood
    def branch(rows, bone="head", n=22, sides=8): s.tube([tuple(H(*q[:3])) + (q[3],) for q in rows], bone, dark(horn, .45), light(horn, .28), BARK, sides=sides, n=n, ridge=.09, mirror=True)
    t_, u_, x_ = hz, hy, hx
    branch([(-.40 * t_, .55 * u_, .48 * x_, .044), (-.95 * t_, 1.15 * u_, .82 * x_, .038), (-1.95 * t_, 1.45 * u_, 1.15 * x_, .029), (-2.95 * t_, 1.95 * u_, 1.30 * x_, .018), (-3.70 * t_, 2.95 * u_, 1.05 * x_, .003)], n=30, sides=9)
    branch([(-1.45 * t_, 1.32 * u_, 1.00 * x_, .023), (-2.05 * t_, 2.15 * u_, 1.35 * x_, .015), (-2.45 * t_, 2.75 * u_, 1.45 * x_, .002)], n=14); branch([(-2.10 * t_, 1.52 * u_, 1.18 * x_, .020), (-2.85 * t_, 1.45 * u_, 1.70 * x_, .013), (-3.45 * t_, 1.90 * u_, 1.95 * x_, .002)], n=14)
    branch([(-.42 * t_, .12 * u_, .82 * x_, .028), (-.95 * t_, .15 * u_, 1.25 * x_, .021), (-1.50 * t_, .50 * u_, 1.45 * x_, .003)], n=14); branch([(-.35 * t_, -.35 * u_, .84 * x_, .020), (-.80 * t_, -.55 * u_, 1.15 * x_, .014), (-1.15 * t_, -.45 * u_, 1.30 * x_, .002)], n=10)
    for k in range(6): p = H((.70 - .22 * k) * hz, -.90 * hy, (.26 + .07 * k) * hx); s.spike(p, (.35, -1, -.8), .013, .055 + .013 * k, "jaw", horn, light(horn, .3), mirror=True)
    for k in range(7): q = near(s, H((-.75 + .10 * k) * hz, (.55 - .19 * k) * hy, .95 * hx), "head"); leaf(P[q], N[q] + V3(.4, 0, 0), V3(.45, .35 - .14 * k, -1), .19 - .008 * k, .040, "head", mix(copper, gold, .2), lift=.25); leaf(P[q] * MIR, (N[q] + V3(.4, 0, 0)) * MIR, V3(-.45, .35 - .14 * k, -1), .19 - .008 * k, .040, "head", mix(copper, gold, .2), lift=.25)
    s.spike(H(a + .95 * sn, .24 * hy), s.up - s.fd * .35, .020, .075, "head", horn, light(horn, .3))
    s.tufts(170, lambda P, N, b: s.isin("body", "neck") * ss(.5, .95, N[:, 1]), .055, .013, moss, light(moss, .25), lift=.8, jitter=.8, flat=.3, kind=SKIN); return s


def ruff(s):
    """1 behind the jaw, 0 on the face: where a mane may grow."""
    return lambda P: ss(.03, -.03, (P - s.P0) @ s.fd)


def tail_of(s, r0, r1, n, angles, ring=None, par0="body", at=None):
    """A tail of any curve: one angle (up from straight back) a joint."""
    p = V3(0, s.y0 + .34 * s.by, -.94 * s.bz) if at is None else A(at); ln = s.tl / n; par = par0; s.T = [p]
    for i in range(n):
        a = angles[i]; q = p + V3(0, np.sin(a) * ln, -np.cos(a) * ln); b = "tail%d" % i; s.pivot(b, par, p); par = b; f0, f1 = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
        if ring: ring(b, p, q, f0, f1, i)
        else: s.add(b, L([T(p + (V3(0, 0, .08) if i == 0 else 0), f0), T(q, f1)]), .03)
        p = q; s.T.append(p)
    s.tn = n


def feline(s, big=1., mane=False):
    """A great cat's head: broad short muzzle, heavy cheeks, a long straight nose, round ears."""
    hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H; c = s.c["skin"]; pale = mix(c, s.c["belly"], .75); a = .55 * hz; s.use(c, FUR, 0, 0)
    s.add("head", L([R(-.80 * hz, .0, .70 * hx, .70 * hy, .70 * hy), R(-.20 * hz, .10 * hy, .95 * hx, .84 * hy, .74 * hy), R(.25 * hz, .08 * hy, .84 * hx, .72 * hy, .60 * hy), R(a + .1 * sn, .0, .54 * hx, .50 * hy, .46 * hy)]), .03)
    s.add("head", L([R(.15 * hz, .52 * hy, .24 * hx, .16 * hy, .2 * hy), R(a + .3 * sn, .30 * hy, .19 * hx, .13 * hy, .2 * hy), R(a + .95 * sn, .10 * hy, .17 * hx, .11 * hy, .16 * hy)]), .02)                               # the bridge of the nose
    s.add("head", Ball(H(.02 * hz, -.16 * hy, .66 * hx), (.36 * hx, .50 * hy, .46 * hz), s.ang), .03)                                                                                                    # cheek bones
    s.use(pale); s.add("head", L([R(a + .10 * sn, -.18 * hy, .30 * hx, .26 * hy, .22 * hy, .20 * hx), R(a + .62 * sn, -.20 * hy, .27 * hx, .26 * hy, .22 * hy, .20 * hx), R(a + 1.0 * sn, -.20 * hy, .17 * hx, .18 * hy, .17 * hy, .15 * hx)]), .018)             # whisker pads
    s.add("jaw", L([R(-.10 * hz, -.60 * hy, .56 * hx, .26 * hy, .24 * hy), R(.45 * hz, -.66 * hy, .44 * hx, .18 * hy, .20 * hy), R(a + .60 * sn, -.62 * hy, .31 * hx, .15 * hy, .19 * hy), R(a + .92 * sn, -.60 * hy, .22 * hx, .13 * hy, .18 * hy)]), .016)
    s.mouth(.30 * hz, a + 1.5 * sn, -.46 * hy, 1.3 * hx, .010, .05 * hy); s.use(mix(NOSE, (.30, .14, .13), .5), SKIN)
    s.add("head", L([R(a + .92 * sn, .13 * hy, .22 * hx, .07 * hy, .10 * hy), R(a + 1.12 * sn, .03 * hy, .17 * hx, .08 * hy, .12 * hy)]), .008); s.use(NOSE * .3); s.add("head", Ball(H(a + 1.17 * sn, .02 * hy, .10 * hx), (.05 * hx, .05 * hy, .05 * hx)), .004, cut=True)
    s.eye_at(.40 * hz, .27 * hy, .55 * hx, .135 * hx, (.62, .16, .78), .95, "round"); s.fangs(a + .92 * sn, -.36 * hy, -.52 * hy, .24 * hx, .26 * hy, 6, 1.15 * big); s.tongue(.1 * hz, a + .8 * sn, -.52 * hy, .20 * hx); s.at_mouth = H(a + sn, -.4 * hy)


# ----------------------------------------------------------------- the manticore
def azkar(d):
    """A red-maned lion with a bat's wings and a scorpion's tail."""
    s = Quad("azkar", d, nod=-.20, neck_y=.40, neck_up=.66, neck_out=.72, stance=.66, claws=1.35, lean=True); r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz = s.hx, s.hy, s.hz
    c, b = V3(.40, .255, .155), V3(.62, .44, .27); s.c.update(skin=c, belly=b); web, bone = V3(.20, .085, .060), V3(.20, .115, .080); mane, tip = V3(.115, .042, .028), V3(.29, .105, .050); ch = V3(.115, .060, .050)
    s.trunk(hump=.10, tuck=.32, rump=.94, chest=1.10); s.neckline(1.15, 1.25, 1.2); s.limbs(1.16, low=dark(c, .15), claw=(.10, .08, .07), paw=1.20); feline(s, .85)
    s.ears(-.30 * hz, .66 * hy, .66 * hx, hy * .62, hx * .34, .50, .15); s.use(c, FUR, 0, 0)
    s.add("body", L([(bx * .45, y + .62 * by, .56 * bz, .08, .09, .10), (bx * .74, y + .52 * by, .32 * bz, .09, .12, .12), (bx * .60, y + .52 * by, -.10 * bz, .05, .06, .06)]), .06)
    S = V3(bx * .66, y + by * .68, bz * .38); E = S + V3(.33, .10, -.22); W_ = E + V3(.50, .08, .32); wing = Wing(s, S, E, W_, (1.38, 1.36, 1.18, .95), (bx * .55, y + by * .45, -bz * .58)); wing.arm(.048)
    s.use(ch, CHITIN, .0, 0)
    def ring(k, p, q, f0, f1, i):                                                       # a scorpion's tail: beads of shell, narrow between
        m = lerp(p, q, .52); s.use(ch if i else mix(c, ch, .5), CHITIN if i else FUR); s.add(k, L([T(p + (V3(0, .0, .10) if i == 0 else 0), f0 * .74), T(lerp(p, q, .20), f0 * 1.10), T(m, f0 * 1.16), T(lerp(p, q, .82), f1 * 1.04), T(q, f1 * .72)]), .008)
    tail_of(s, .082, .050, 6, (.10, .42, .86, 1.36, 1.92, 2.55), ring)
    e, t_ = s.T[-1], unit(s.T[-1] - s.T[-2]); s.use(dark(ch, .2), CHITIN); s.add("tail5", Ball(e + t_ * .075, (.070, .078, .085), .3), .01); s.go(.0115, 13500)
    s.spike(e + t_ * .13, t_ + V3(0, -.35, .1), .036, .26, "tail5", (.05, .035, .035), (.02, .015, .015), bend=(0, -.13, .02), sides=8, n=10)
    for i in range(1, 6):
        for sg in (1, -1): m = lerp(s.T[i], s.T[i + 1], .75); dt = unit(s.T[i + 1] - s.T[i]); up = V3(0, dt[2], -dt[1]) * -1.; s.spike(m + up * -.055 + V3(sg * .03, 0, 0), dt * .7 - up + V3(sg * .4, 0, 0), .012, .07, "tail%d" % i, ch, light(ch, .3))
    wing.skin(.048, bone, web, V3(.36, .14, .075), V3(.42, .22, .12), ragged=.10)
    s.shade(mix(b, (1, .95, .85), .25), s.isin("head", "jaw") * ss(.0, -.6, (s.P - s.P0) @ s.up / s.hy) * .6)
    fl = lambda p, n: unit(V3(p[0] * 1.6, -.35 - .5 * ss(s.P0[1], s.NB[1], p[1]), -1.0))
    ring_ = lambda P: ss(-.02, -.12, (P - s.P0) @ s.fd - .02)                            # behind the jaw, all the way round
    s.tufts(820, lambda P, N, b_: s.isin("neck") * ruff(s)(P) + s.isin("body") * ss(.42 * bz, .72 * bz, P[:, 2]) + s.isin("head") * ring_(P) * .9, .24, .0125, mane, tip, lift=.45, flow=fl, seg=4, curl=.15)
    s.tufts(400, lambda P, N, b_: ruff(s)(P) * s.isin("neck", "body") * ss(.30, -.5, N[:, 1]) * ss(.45 * bz, .75 * bz, P[:, 2]), .27, .0125, dark(mane, .25), tip, lift=.25, flow=lambda p, n: (0, -1, -.25), seg=4)
    s.tufts(130, lambda P, N, b_: s.isin("head") * ring_(P) * ss(.3, .9, N[:, 1])  , .15, .011, mane, tip, lift=.5, flow=lambda p, n: (0, -.3 if n[1] > 0 else -1, -1))
    s.tufts(110, lambda P, N, b_: s.isin("fl_u", "fr_u", "fl_l", "fr_l") * ss(-.2, -.8, N[:, 2]), .12, .014, dark(c, .35), None); return s


# ----------------------------------------------------------------- the winter stag
def hoarking(d):
    """An elk as old as the snow: a crown of antlers, a ruff to its knees, frost in its coat."""
    s = Quad("hoarking", d, hoof=True, nod=-.50, neck_up=.88, neck_out=.52, neck_y=.40, stance=.56, limb=.84); s.meta["hoof"] = True; r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz, sn = s.hx, s.hy, s.hz, s.sn
    c, b, ice = V3(.42, .40, .385), V3(.74, .75, .77), V3(.74, .84, .90); s.c.update(skin=c, belly=b); wood, old = V3(.215, .165, .130), V3(.56, .50, .43)
    s.trunk(hump=.20, tuck=.26, rump=.95, chest=1.08); s.neckline(1.15, 1.25, 1.35); s.limbs(1.14, low=dark(c, .55), claw=(.10, .095, .10)); grazer(s); s.tongue(.40 * hz, .70 * hz + .80 * sn, -.47 * hy, .36 * hx); s.ears(-.30 * hz, .42 * hy, .74 * hx, hy * 1.25, hx * .36, 1.0, .25, .25); s.tail(3, s.lr * .7, .6, .8); s.go(.0118, 10500)
    s.shade(light(b, .4), s.isin("body", "neck") * ss(.55, .95, s.N[:, 1]) * .75); s.shade(dark(c, .30), s.isin("head") * ss(.25, .9, (s.P - s.P0) @ s.fd / hz) * .55); s.shade(b, s.isin("body", "tail") * ss(-.85, -1.02, s.P[:, 2] / bz) * .9)
    Y = lambda t, u, x: s.P0 + V3(x * hx, u * hy, t * hz); tube_ = lambda rows, n, **k: s.tube([tuple(Y(*q[:3])) + (q[3],) for q in rows], "head", wood, old, BARK, sides=8, n=n, ridge=.05, mirror=True, **k)
    tube_([(-.10, .70, .40, .040), (-.50, 1.45, 1.35, .037), (-1.05, 2.45, 2.75, .033), (-1.10, 3.80, 3.85, .027), (-.45, 5.20, 4.15, .018), (.15, 6.15, 3.75, .003)], 34)                                 # the beam
    for rows, n in (([(-.20, .85, .60, .028), (.55, .95, 1.00, .022), (1.35, 1.55, 1.15, .013), (1.70, 2.45, 1.00, .002)], 14), ([(-.42, 1.25, 1.10, .026), (.40, 1.65, 1.85, .020), (1.10, 2.55, 2.10, .011), (1.25, 3.35, 1.95, .002)], 14),
                    ([(-.85, 2.10, 2.25, .025), (-.15, 2.75, 3.05, .019), (.45, 3.85, 3.25, .010), (.45, 4.60, 3.05, .002)], 14), ([(-1.10, 3.00, 3.25, .024), (-1.85, 4.00, 3.95, .016), (-2.10, 5.05, 3.95, .002)], 12),
                    ([(-1.02, 4.00, 3.95, .021), (-.75, 4.75, 5.05, .013), (-.35, 5.75, 5.45, .002)], 12), ([(-.60, 5.00, 4.12, .017), (-1.10, 6.00, 3.80, .010), (-1.15, 6.75, 3.35, .002)], 10), ([(-.95, 2.30, 2.55, .018), (-1.75, 2.80, 2.75, .012), (-2.35, 3.45, 2.65, .002)], 10)): tube_(rows, n)
    for q in ((-.75, 1.75, 1.95), (-1.0, 2.25, 2.5), (-1.12, 3.2, 3.4), (-1.05, 3.7, 3.8), (-.8, 4.5, 4.05), (.30, 1.45, 1.75), (.05, 2.90, 3.15), (-1.55, 3.5, 3.7), (-.75, 4.6, 5.0), (.80, 1.0, 1.05)): s.crystal(Y(*q) - V3(0, .02, 0), (r.uniform(-.06, .06), -1, r.uniform(-.06, .06)), r.uniform(.008, .013), r.uniform(.07, .20), "head", ice, light(ice, .5), mirror=True, sides=4)
    frost = light(b, .55); down = lambda p, n: (p[0] * .5, -1, -.22)
    s.tufts(760, lambda P, N, bb: s.isin("neck") * ruff(s)(P) + s.isin("body") * ss(.45 * bz, .85 * bz, P[:, 2]), .25, .0125, mix(c, b, .35), frost, lift=.30, flow=down, seg=4, curl=.12)
    s.tufts(400, lambda P, N, bb: ruff(s)(P) * s.isin("neck", "body") * ss(.2, -.7, N[:, 1] - N[:, 2] * .5) * ss(.40 * bz, .80 * bz, P[:, 2]), .36, .0125, c, frost, lift=.18, flow=down, seg=4, curl=.08)
    s.tufts(220, lambda P, N, bb: s.isin("body") * ss(-.1, -.7, N[:, 1]), .17, .010, c, b, lift=.2, flow=lambda p, n: (0, -1, -.3)); s.tufts(280, lambda P, N, bb: s.isin("body") * ss(.1, .8, N[:, 1]), .10, .010, None, frost, lift=.35)
    s.tufts(60, lambda P, N, bb: s.isin("jaw") * ss(-.2, -.8, N[:, 1]) * ss(.05, -.05, (P - s.P0) @ s.fd - .75 * hz), .15, .009, c, frost, lift=0., jitter=.12, curl=0., flow=lambda p, n: (0, -1, -.1)); s.tufts(110, lambda P, N, bb: s.isin("fl_l", "fr_l", "hl_l", "hr_l", "fl_f", "fr_f", "hl_f", "hr_f") * ss(-.1, -.8, N[:, 2]), .10, .012, dark(c, .4), frost, lift=.25, flow=lambda p, n: (0, -1, -.4)); s.tufts(40, lambda P, N, bb: s.isin("tail"), .13, .015, frost, None, flow=lambda p, n: (0, -.8, -1))
    m = np.where(s.isin("body") & (s.N[:, 1] > .55) & (np.abs(s.P[:, 0]) < .20) & (s.P[:, 2] > .35 * bz))[0]
    for i in r.choice(m, 9): s.crystal(s.P[i], s.N[i] + V3(0, .3, -.8) + r.normal(size=3) * .15, r.uniform(.012, .022), r.uniform(.08, .20), s.dom[i], ice, light(ice, .5))
    return s


# ------------------------------------------------------------------ the night cat
def umbrel(d):
    """A black panther the size of a horse. The marks on its coat are stars, and they hold still when it moves fast."""
    s = Quad("umbrel", d, nod=-.16, neck_y=.32, neck_up=.40, neck_out=.92, stance=.60, claws=1.2, lean=True); r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz = s.hx, s.hy, s.hz
    c, b, star = V3(.058, .056, .078), V3(.105, .100, .135), V3(.66, .72, .86); s.c.update(skin=c, belly=b)
    s.trunk(hump=.08, tuck=.36, rump=1.0, chest=1.04); s.neckline(1.05, 1.15, 1.1); s.limbs(1.12, low=dark(c, .1), claw=(.62, .64, .70), paw=1.18); feline(s, .78); s.ears(-.32 * hz, .68 * hy, .62 * hx, hy * .66, hx * .36, .42, .12); s.use(c, FUR, 0, 0)
    tail_of(s, .052, .030, 7, (-.50, -.62, -.50, -.20, .22, .60, .80)); s.go(.0110, 13000)
    P, N = s.P, s.N; s.shade(V3(.100, .092, .150), s.isin("body", "neck", "hl_u", "hr_u", "fl_u", "fr_u") * ss(.1, .9, N[:, 1]) * .65)
    side = np.where(s.isin("body", "hl_u", "hr_u", "fl_u", "fr_u", "neck") & (N[:, 1] > -.25) & (P[:, 0] > .03))[0]; got = []
    for i in r.permutation(side):                                                         # stars: a few bright, many faint
        if len(got) >= 62: break
        if got and np.min(np.linalg.norm(A(got) - P[i], axis=1)) < .060: continue
        got.append(P[i]); big = len(got) <= 9; k = r.uniform(.0085, .0115) if big else r.uniform(.0035, .0060); n = N[i]; x = unit(np.cross(n, [.2, 1, .3])); M = A([x, n, np.cross(x, n)])
        for sg in (1, -1): s.ball(P[i] * V3(sg, 1, 1) + n * V3(sg, 1, 1) * .002, (k, k * .30, k), s.dom[i] if sg > 0 else s.dom[i].replace("r_", "l_"), (1, 1, 1) if big else star, HORN, seg=6, rings=3, basis=M * V3(sg, 1, 1), surf="glow" if big else "extra")
    P_ = A(got)                                                                           # and hair-thin lines between the near ones, like a chart
    for i in range(0, 9):
        o = np.argsort(np.linalg.norm(P_ - P_[i], axis=1))[1:3]
        for j in o:
            q = [near(s, lerp(P_[i], P_[j], t)) for t in (0, .25, .5, .75, 1)]; pts = [s.P[v] + s.N[v] * .0015 for v in q]
            if P_[i][2] < P_[j][2] or j > 8: s.tube([tuple(v) + (.0014,) for v in pts], lambda k, q=q: {s.dom[q[min(k // 3, 4)]].replace("r_", "*_") if s.dom[q[min(k // 3, 4)]][:2] in ("fr", "hr") else s.dom[q[min(k // 3, 4)]]: 1}, star * .75, None, HORN, sides=3, n=5, mirror=True)
    s.tufts(520, lambda P, N, bb: s.isin("neck") * ruff(s)(P) + s.isin("body") * ss(.35 * bz, .80 * bz, P[:, 2]) * ss(-.6, .2, N[:, 1]), .12, .0085, dark(c, .1), V3(.16, .15, .24), lift=.38, seg=4, curl=.1)
    s.tufts(80, lambda P, N, bb: s.isin("head") * ss(-.05, -.7, ((P - s.P0) @ s.fd) / hz)  , .09, .008, c, V3(.16, .15, .24), lift=.4)
    s.tufts(230, lambda P, N, bb: s.isin("tail5", "tail6") * 1. + s.isin("tail4") * .4, .17, .009, c, V3(.20, .19, .30), lift=.35, flow=lambda p, n: (0, .1, -1), seg=4); s.tufts(130, lambda P, N, bb: s.isin("fl_u", "fr_u", "hl_u", "hr_u") * ss(-.3, -.9, N[:, 2]), .08, .008, c, None)
    for k in range(4):                                                                     # whiskers
        o = s.H(.55 * hz + .75 * s.sn, (-.12 - .05 * k) * hy, .40 * hx); s.tube([tuple(o) + (.0022,), tuple(o + V3(.09, .015 - .012 * k, -.01)) + (.0016,), tuple(o + V3(.17, -.005 - .025 * k, -.05)) + (.0004,)], "head", (.62, .62, .68), None, HORN, sides=3, n=5, mirror=True)
    return s


RECIPES = {f.__name__: f for f in (aldervane, azkar, hoarking, umbrel)}
