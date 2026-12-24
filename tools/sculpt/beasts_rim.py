"""The land round the two squares: every animal here belongs to one named land of BeyondRim.

    the Pale Reach      mammoth, lynx, owl            the Red Dunes    veilneck, scarab, cobra
    Hushback Cape       elk                           the East Cape    thunderquill
    the Black Headlands wreckback, false lamp, skua   the Cinder Horn  rhinoceros, vent crawler
    the lakes           lakemaw, moon otter           past the rim     cloud ray
    Windhallow          its reeve
"""
from beast import *
from beasts_quad import Quad, grazer, reptile_head, coat, low, MOUTH, TOOTH, NOSE
from beasts_mount import feline, rows_of, wisp, near

L = Loft
lerp = lambda a, b, t: a * (1 - t) + b * t


def mammoth(d):
    """A hill of hair with last winter still on its back. One tusk is chipped; it knows every way across the snow."""
    s = Quad("hoarback_mammoth", d, squat=True, nod=-.30, neck_y=.62, neck_up=.55, neck_out=.75, stance=.56, claws=.10, clear=.8, own_feet="fh"); r = s.rng; c = s.c["skin"]; hx, hy, hz, H, R = s.hx, s.hy, s.hz, s.H, s.R
    s.trunk(hump=.40, tuck=-.06, rump=.82, chest=1.0); s.neckline(1.15, 1.2, 1.2); s.limbs(1.22, low=dark(c, .30), toes=4, claw=(.46, .40, .31), paw=.92); s.use(c, FUR, 0, 0)
    for t, J in (("f", s.F), ("h", s.K)):                                                                         # round pillars on a flat sole, with toenails
        g, q = V3(J[3][0], 0, J[3][2]), s.lr; s.use(dark(c, .22), FUR, 0, 1); s.add(t + "*_f", L([tuple(J[2]) + (1.02 * q, 1.05 * q, 1.05 * q), tuple(g + V3(0, .95 * q, .14 * q)) + (1.16 * q, 1.2 * q, 1.2 * q), tuple(g + V3(0, .25 * q, .26 * q)) + (1.38 * q, .8 * q, 1.42 * q)]), .02, floor=True); s.add(t + "*_f", Ball(g + V3(0, .30 * q, .26 * q), (1.42 * q, .42 * q, 1.46 * q)), .03, floor=True)
        for a in (-.95, -.32, .32, .95): s.ball(g + V3(np.sin(a) * 1.32, .30, .26 + np.cos(a) * 1.36) * q, (.27 * q, .27 * q, .16 * q), t + "*_f", (.50, .43, .33), HORN, seg=8, rings=5, mirror=True)
    s.use(c, FUR, 0, 0); s.add("head", L([R(-.75 * hz, .10 * hy, .74 * hx, .72 * hy, .70 * hy), R(-.10 * hz, .22 * hy, .98 * hx, .88 * hy, .86 * hy), R(.45 * hz, .10 * hy, .84 * hx, .78 * hy, .86 * hy), R(.85 * hz, -.18 * hy, .56 * hx, .52 * hy, .60 * hy)]), .04)
    s.add("head", Ball(H(-.10 * hz, .92 * hy), (.60 * hx, .46 * hy, .62 * hz), s.ang), .06)                    # the high dome
    s.add("head", L([R(.35 * hz, .52 * hy, .30 * hx, .12 * hy, .16 * hy, .45 * hx), R(.70 * hz, .30 * hy, .24 * hx, .12 * hy, .18 * hy, .46 * hx)]), .04)
    s.add("head", L([R(.30 * hz, -.30 * hy, .30 * hx, .26 * hy, .28 * hy, .52 * hx), R(.95 * hz, -.72 * hy, .24 * hx, .20 * hy, .22 * hy, .52 * hx)]), .035)       # tusk sockets
    s.add("jaw", L([R(.0, -.78 * hy, .46 * hx, .22 * hy, .22 * hy), R(.55 * hz, -.98 * hy, .30 * hx, .18 * hy, .18 * hy), R(.85 * hz, -1.05 * hy, .14 * hx, .12 * hy, .12 * hy)]), .03)
    p = [H(.80 * hz, -.28 * hy)]                                                                                  # the trunk, four joints, its end curled a little forward
    for dy, df in ((-.215, .095), (-.225, .030), (-.205, -.020), (-.130, .085)): p.append(p[-1] + V3(0, dy, df))
    w = (.112, .086, .066, .053, .043); par = "head"; tr = dark(c, .12)
    for i in range(4):
        k = "trunk%d" % i; s.pivot(k, par, p[i]); par = k; s.use(mix(tr, (.27, .21, .18), i / 4), FUR if i < 1 else SKIN, 0, 0)
        a, b = p[i], p[i + 1]; n = 5; s.add(k, L([tuple(lerp(a, b, t)) + (lerp(w[i], w[i + 1], t) * (1.03 if j % 2 else .95),) * 3 for j, t in enumerate(np.linspace(-.12 if i else -.3, 1.02, 2 * n))]), .018)
    s.use((.09, .05, .05), SKIN); s.add("trunk3", Ball(p[4] + V3(0, -.030, .022), (.020, .022, .020)), .008, cut=True); s.use(c, FUR)
    s.eye_at(.55 * hz, .10 * hy, .80 * hx, .115 * hx, (.92, .10, .30), .7, "round"); s.at_mouth = H(.8 * hz, -.9 * hy)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("ear_" + sd, "head", H(-.25 * hz, .30 * hy, .86 * hx) * [sg, 1, 1])
    e0 = H(-.25 * hz, .30 * hy, .84 * hx); s.tube([tuple(e0 + V3(-.02, .05, 0)) + (.050,), tuple(e0 + V3(.055, .01, -.05)) + (.100,), tuple(e0 + V3(.075, -.12, -.075)) + (.080,), tuple(e0 + V3(.05, -.22, -.06)) + (.004,)], "ear_*", dark(c, .2), dark(c, .05), FUR, sides=8, n=9, flat=.22, up=(1, 0, .5), mirror=True)
    s.tail(3, s.lr * .34, .5, 1.05); s.go(.0125, 10500); P, N = s.P, s.N; iv = s.c["detail"]
    for sg in (1, -1):                                                                                            # out, down, and round again; the left one ends in an old break
        a = H(.72 * hz, -.55 * hy, .54 * hx); T_ = [a, a + V3(.045, -.17, .12), a + V3(.13, -.29, .34), a + V3(.17, -.24, .60), a + V3(.11, -.03, .79), a + V3(-.02, .15, .80)]; W_ = [.050, .052, .046, .037, .026, .003]
        if sg < 0: T_, W_ = T_[:4] + [lerp(T_[3], T_[4], .55), lerp(T_[3], T_[4], .60)], [.050, .052, .046, .037, .031, .014]
        s.tube([tuple(q * [sg, 1, 1]) + (w_,) for q, w_ in zip(T_, W_)], "head", dark(iv, .42), light(iv, .12), sides=10, n=22, ridge=.03)
    body = s.isin("body", "neck"); s.shade((.31, .21, .135), body * ss(.0, .7, N[:, 1]) * ss(.4, .65, s.noise(3.)) * .7); s.shade(dark(c, .5), low(s, .42) * .75); s.shade((.30, .235, .20), s.isin("trunk1", "trunk2", "trunk3") * .6)
    hair = lambda f: (lambda P, N, b: f(P, N, b) * (s.code // 16 == FUR))
    s.tufts(620, hair(lambda P, N, b: s.isin("body", "neck") * ss(-.35, .1, N[:, 1]) * ss(1., .75, N[:, 1])), .25, .026, None, (.36, .245, .155), lift=.16, flow=lambda q, n: (n[0] * .12, -1, -.18), jitter=.14, seg=4, curl=.15, flat=.45)
    s.tufts(430, hair(lambda P, N, b: s.isin("body", "neck") * ss(.15, -.45, N[:, 1])), .40, .030, dark(c, .2), (.29, .19, .12), lift=.05, flow=lambda q, n: (n[0] * .2, -1, -.10), jitter=.12, seg=5, curl=.05, flat=.45)              # the skirt
    s.tufts(430, hair(lambda P, N, b: s.isin("fl", "fr", "hl", "hr") * ss(.16, .24, P[:, 1])), .21, .025, None, (.29, .19, .125), lift=.14, flow=lambda q, n: (0, -1, -.08), jitter=.15, seg=4)
    s.tufts(240, hair(lambda P, N, b: s.isin("head") * ss(.45, .85, (P - s.P0) @ s.up / hy)), .17, .022, (.17, .11, .075), (.34, .225, .14), lift=.35, flow=lambda q, n: (n[0] * .8, -.7, .1), jitter=.3, seg=4)                       # a fringe over the brow
    s.tufts(190, hair(lambda P, N, b: s.isin("jaw", "head") * ss(.0, -.6, N[:, 1])), .26, .021, dark(c, .2), (.28, .185, .12), lift=.05, flow=lambda q, n: (0, -1, -.1), jitter=.15, seg=4); s.tufts(40, lambda P, N, b: s.isin("tail2"), .20, .013, dark(c, .4), flow=lambda q, n: (0, -1, -.1))
    s.tufts(300, hair(lambda P, N, b: s.isin("body", "neck", "head") * ss(.72, .95, N[:, 1])), .17, .030, (.60, .62, .66), (.90, .92, .95), lift=.22, flow=lambda q, n: (q[0] * 3, -.1, -1), jitter=.35, seg=3)                       # and the old snow
    s.shade((.80, .83, .88), s.isin("body", "neck", "head") * ss(.62, .95, N[:, 1] + (s.noise(7.) - .5) * .5) * .85); return s


def drift_lynx(d):
    """Snow with ears. It walks on top of what you sink into."""
    s = Quad("drift_lynx", d, nod=-.10, neck_y=.32, neck_up=.42, neck_out=.80, stance=.62, claws=.85); r = s.rng; c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; hx, hy, hz = s.hx, s.hy, s.hz
    s.trunk(hump=.02, tuck=.34, rump=1.16, chest=.95); s.neckline(1.05, 1.1, 1.05); s.limbs(1.18, low=light(c, .35), claw=(.10, .09, .09), paw=1.62); feline(s, .85); s.ears(-.30 * hz, .70 * hy, .58 * hx, hy * 1.25, hx * .34, .30, .10); s.tail(2, s.lr * .85, .85, .25)
    s.go(.0105, 9000); P, N = s.P, s.N; y = (P[:, 1] - s.y0) / s.by; fur = (s.code // 16 == FUR); body = s.isin("body", "neck") * fur; legs = s.isin("fl", "fr", "hl", "hr") * fur; u = (P - s.P0) @ s.up / hy; t = (P - s.P0) @ s.fd
    s.shade((.40, .37, .345), body * ss(.2, .9, y + (s.noise(6.) - .5) * .6) * .8); s.shade(b, body * ss(-.1, -.6, y) * .95); s.shade(light(b, .4), legs * ss(.36, .10, P[:, 1]) * .8)
    s.spots((.13, .115, .115), 74, (.013, .030), .82); s.mottle((.19, .17, .165), 16., .60, .68, .75, legs * ss(.12, .3, P[:, 1]), 5)
    face = s.isin("head", "jaw") * fur; s.shade(light(b, .3), face * ss(.10, -.25, u) * .95); s.shade(light(b, .2), face * np.exp(-(((np.abs(P[:, 0]) - .55 * hx) / (.24 * hx)) ** 2 + ((u - .27) / .34) ** 2)) * ss(.1 * hz, .3 * hz, t) * .7)
    for x0, u0 in ((.30, .62), (.55, .52)): s.shade(k, face * np.exp(-((np.abs(P[:, 0]) - x0 * hx) / (.045 * hx)) ** 2) * ss(.35, .5, u) * .9)                                                    # brow lines, a cheek stripe
    s.shade(k, face * np.exp(-((u - (.02 - .5 * (np.abs(P[:, 0]) / hx - .7))) / .06) ** 2) * ss(.62, .8, np.abs(P[:, 0]) / hx) * .9); s.shade(k, s.isin("tail1") * .95)
    e = s.H(-.30 * hz, .70 * hy, .58 * hx); d_ = unit(V3(.30, 0, 0) + s.up - s.fd * .10); tip = e + d_ * hy * 1.17
    for i in range(11): v = d_ + r.normal(size=3) * .13 + V3(.05, 0, 0); s.tube([tuple(tip - d_ * .022 + r.normal(size=3) * .003) + (.0062,), tuple(tip + v * .055) + (.0055,), tuple(tip + v * r.uniform(.10, .145) + V3(.014, -.004, -.02)) + (.0006,)], "ear_*", k, dark(k, .3), FUR, sides=3, n=4, mirror=True, surf="hair")          # the black brushes
    for i in range(34):                                                                                            # side whiskers, long as a beard and split in two
        q = r.uniform(0, 1); at = s.H((-.06 - .12 * q) * hz, (.05 - .75 * q) * hy, (.86 - .16 * q) * hx); v = unit(V3(.62 - .30 * q, -.85, -.10) + r.normal(size=3) * .13); l = r.uniform(.09, .15) * (.8 + .5 * q); s.tube([tuple(at) + (.0135,), tuple(at + v * l * .5 + V3(.012, 0, 0)) + (.012,), tuple(at + v * l) + (.0008,)], "head", light(b, .1), light(b, .55) if q < .75 else k, FUR, sides=3, n=5, mirror=True, surf="hair", flat=.5)
    cc = lambda P, N, bb: body; s.tufts(560, lambda P, N, bb: body * ss(-.7, .1, N[:, 1]), .085, .013, None, light(c, .35), lift=.30, jitter=.22); s.tufts(230, lambda P, N, bb: body * ss(0, -.7, N[:, 1]), .12, .015, None, light(b, .5), lift=.18, flow=lambda q, n: (0, -1, -.4))
    s.tufts(260, lambda P, N, bb: s.isin("neck") * fur * 1. + s.isin("body") * ss(.6 * s.bz, .9 * s.bz, P[:, 2]), .125, .015, None, light(b, .4), lift=.35, flow=lambda q, n: (n[0] * .4, -.8, -.5)); s.tufts(260, lambda P, N, bb: legs * 1., .06, .012, None, light(b, .4), lift=.2, flow=lambda q, n: (0, -1, -.2)); s.tufts(34, lambda P, N, bb: s.isin("tail1"), .06, .013, k)
    s.tufts(120, lambda P, N, bb: s.isin("body", "neck") * ss(.80, .97, N[:, 1]), .05, .017, (.80, .84, .90), (.95, .97, 1.), lift=.25); return s


def hush_elk(d):
    """The oldest bull on the cape. What hangs from its antlers was a wood once; nothing makes a sound near it."""
    s = Quad("hush_elk", d, hoof=True, er=.155, et=.30, pupil="bar", nod=-.50, neck_up=.70, neck_out=.72, neck_y=.45, stance=.50, broad=1.32, limb=.95); r = s.rng; c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; hx, hy, hz, sn, H = s.hx, s.hy, s.hz, s.sn, s.H
    s.trunk(hump=.34, tuck=.24, rump=.86, chest=1.05); s.neckline(1.25, 1.3, 1.35); s.limbs(1.12, low=(.36, .32, .27), claw=(.085, .075, .07)); grazer(s); a = .7 * hz
    s.use(dark(c, .12), FUR, 0, 0); s.add("head", L([s.R(a + .30 * sn, .02 * hy, .60 * hx, .50 * hy, .46 * hy), s.R(a + .78 * sn, -.02 * hy, .72 * hx, .52 * hy, .50 * hy), s.R(a + 1.08 * sn, -.16 * hy, .62 * hx, .38 * hy, .42 * hy)]), .035); s.use((.10, .08, .075), SKIN); s.add("head", Ball(H(a + 1.30 * sn, -.10 * hy, .34 * hx), (.10 * hx, .13 * hy, .16 * hx)), .008, cut=True)      # the heavy overhanging nose
    s.use(c, FUR); s.add("neck", L([(0, s.y0 - .35 * s.by, .92 * s.bz, .040, .10, .14), tuple(H(-.35 * hz, -1.15 * hy)) + (.030, .06, .09)]), .05); s.ears(-.35 * hz, .42 * hy, .72 * hx, hy * 1.35, hx * .32, 1.1, .3, .2); s.tail(2, s.lr * .5, .7, .9)
    s.go(.012, 9500); P, N = s.P, s.N; fur = s.code // 16 == FUR; y = (P[:, 1] - s.y0) / s.by; tr = s.isin("body", "neck")
    s.shade((.115, .085, .07), s.isin("neck", "head", "jaw") * fur * .75); s.shade((.34, .27, .21), s.isin("body") * ss(.75, .1, P[:, 2] / s.bz) * ss(-.2, .4, y) * .75); s.shade((.60, .55, .47), s.isin("body") * ss(-.80, -1., P[:, 2] / s.bz) * .9); s.shade(dark(c, .45), tr * ss(-.25, -.7, y) * .8); s.shade((.44, .39, .33), s.isin("head", "jaw") * fur * ss(a + .5 * sn, a + 1. * sn, (P - s.P0) @ s.fd) * .7)
    s.tufts(560, lambda P, N, bb: s.isin("neck") * fur + s.isin("body") * ss(.45 * s.bz, .85 * s.bz, P[:, 2]), .20, .020, None, (.25, .195, .155), lift=.18, flow=lambda q, n: (n[0] * .2, -1, -.35), jitter=.15, seg=4); s.tufts(300, lambda P, N, bb: s.isin("body") * ss(-.5, .2, N[:, 1]) * ss(.6 * s.bz, .2 * s.bz, P[:, 2]), .085, .013, None, light(c, .3), lift=.2, jitter=.15)
    s.tufts(120, lambda P, N, bb: s.isin("neck", "jaw") * ss(-.35, -.85, N[:, 1]), .30, .022, (.12, .095, .08), (.24, .19, .15), lift=.03, flow=lambda q, n: (0, -1, -.1), jitter=.1, seg=5); s.tufts(110, lambda P, N, bb: tr * ss(.7, .95, N[:, 1]) * ss(.0, .3 * s.bz, P[:, 2]), .20, .018, (.10, .075, .065), (.30, .24, .19), lift=.55)
    # palmate antlers: a beam, a wide cupped blade, points along its edge, each side its own
    bone, moss = k, V3(.40, .45, .33)
    for sg in (1, -1):
        q0 = H(-.18 * hz, .62 * hy, .42 * hx); j = lambda v: V3(*v) + r.normal(size=3) * .014; e = [q0, q0 + V3(.13, .075, -.05), q0 + V3(.30, .13, -.09), q0 + V3(.44, .24, -.10)]; e[2:] = [j(v) for v in e[2:]]
        s.tube([tuple(v * [sg, 1, 1]) + (w,) for v, w in zip(e, (.040, .034, .032, .040))], "head", dark(bone, .35), bone, HORN, sides=8, n=12, ridge=.10)
        for at, dv, l in ((.18, (.25, .25, 1.), .27), (.34, (.60, .35, .85), .25)):                                 # brow tines
            v = lerp(e[0], e[2], at * 2); dv = unit(dv) + r.normal(size=3) * .05; s.tube([tuple(v * [sg, 1, 1]) + (.026,), tuple((v + dv * l * .55 + V3(0, .01, 0)) * [sg, 1, 1]) + (.019,), tuple((v + dv * l + V3(0, .09, 0)) * [sg, 1, 1]) + (.002,)], "head", bone, light(bone, .3), HORN, sides=6, n=8, ridge=.08)
        o = e[2]; n_ = 9; rim = []; G = []
        for i in range(n_):                                                                                         # the blade, fanned back and up from the end of the beam
            g = lerp(1.05, -1.15, i / (n_ - 1)); out = V3(.50 * np.cos(g) + .05, .30 + .30 * np.cos(g * .8), .56 * np.sin(g)); rim.append((o + out * r.uniform(.90, 1.08), out))
        for v in np.linspace(.0, 1, 6): G.append([(lerp(o + V3(.02 * (i - 4) * 0, 0, .05 * (4 - i) / 4), rim[i][0], v) - V3(0, .115 * np.sin(np.pi * v) , 0)) * [sg, 1, 1] for i in range(n_)])
        vv = np.repeat(np.linspace(0, 1, 6), n_); C = A(bone)[None] * (.62 + .5 * vv)[:, None] * (1 - .16 * (np.tile(np.arange(n_), 6) % 2))[:, None]
        G2 = [[p + V3(0, .020 * (1 - v * .6), 0) for p in row] for v, row in zip(np.linspace(0, 1, 6), G)]
        for g_, sn_, cc in ((G2, 1, C), (G, -1, C * .72)):
            X = A(g_).reshape(-1, 3); I = np.array([t for a_ in range(5) for q in range(n_ - 1) for t in ([a_ * n_ + q, a_ * n_ + q + 1, a_ * n_ + q + n_], [a_ * n_ + q + 1, a_ * n_ + q + n_ + 1, a_ * n_ + q + n_])]); fn = np.cross(X[I[:, 1]] - X[I[:, 0]], X[I[:, 2]] - X[I[:, 0]]); NN = np.zeros_like(X)
            for w in range(3): np.add.at(NN, I[:, w], fn)
            NN /= np.linalg.norm(NN, axis=1)[:, None] + 1e-9
            if NN[:, 1].sum() * sn_ < 0: NN = -NN; I = I[:, ::-1]
            s.mesh(X, NN, I, "head", bone, HORN, cols=np.clip(cc, 0, 1))
        for i, (q, out) in enumerate(rim):                                                                          # points
            l = r.uniform(.12, .24) * (1.15 if i in (1, 3, 5) else .85); dv = unit(out * [.8, 1.1, 1.] + V3(0, .25, 0)); s.tube([tuple((q - out * .22) * [sg, 1, 1]) + (.020,), tuple(q * [sg, 1, 1]) + (.026,), tuple((q + dv * l * .55) * [sg, 1, 1]) + (.017,), tuple((q + dv * l + V3(0, .05, 0)) * [sg, 1, 1]) + (.002,)], "head", dark(bone, .05), light(bone, .32), HORN, sides=6, n=9, ridge=.06)
            for z in range(3 if r.random() < .8 else 1):                                                             # old man's beard
                h = lerp(o, q, r.uniform(.35, 1.05)) * [sg, 1, 1]; l = r.uniform(.12, .42); cc = mix(moss, (.62, .64, .50), r.random()); m = r.integers(2, 5)
                for u in range(m): h2 = h + r.normal(size=3) * [.022, 0, .022]; s.tube([tuple(h2 + V3(0, .02, 0)) + (.009,), tuple(h2 + V3(r.normal() * .02, -l * .5, r.normal() * .02)) + (.0125,), tuple(h2 + V3(r.normal() * .03, -l * r.uniform(.8, 1.1), r.normal() * .03)) + (.0008,)], "head", dark(cc, .25), light(cc, .15), SKIN, sides=4, n=6, flat=.35, up=(0, 0, 1))
        for i in range(16): v = rim[r.integers(0, n_)][0]; v = lerp(o, v, r.uniform(.15, .85)) + V3(0, .012 - .10 * .5, 0); s.ball(v * [sg, 1, 1], (r.uniform(.02, .045), .013, r.uniform(.02, .045)), "head", mix(moss, (.28, .34, .16), r.random()), SKIN, seg=6, rings=4)
    s.tufts(170, lambda P, N, bb: tr * ss(.72, .97, N[:, 1]) * ss(.55, .7, s.noise(5., 7)), .055, .015, (.24, .29, .14), (.46, .50, .28), lift=.8, kind=SKIN, jitter=.6, flat=.3); return s


def veilneck(d):
    """Stands on stilts above the hot sand and opens its own shade."""
    s = Quad("veilneck", d, hoof=False, nod=-.42, neck_up=.90, neck_out=.40, neck_y=.45, stance=.55, et=.34, er=.20, pupil="bar", claws=.35, limb=.95); r = s.rng; c, b, k, red = s.c["skin"], s.c["belly"], s.c["detail"], s.c["accent"]; hx, hy, hz, sn, H = s.hx, s.hy, s.hz, s.sn, s.H
    s.trunk(hump=.10, tuck=.40, rump=.84, chest=.95); a0, a1 = V3(0, s.y0 + .15 * s.by, .60 * s.bz), s.P0; q = lambda t, z=0.: lerp(a0, a1, t) + V3(0, 0, .13 * np.sin(np.pi * t) + z)
    s.use(c, FUR, 0, 0); s.add("neck", L([tuple(a0 - V3(0, .02, .04)) + (s.bx * .74, s.by * .70, s.by * .76), tuple(q(.18)) + (.128, .150, .150), tuple(q(.45)) + (.084, .098, .098), tuple(q(.75)) + (.070, .080, .080), tuple(a1) + (hx * .80, hy * .82, hy * .85)]), .06)
    s.limbs(.95, low=dark(c, .18), toes=2, claw=k, paw=1.45); grazer(s); s.ears(-.20 * hz, .55 * hy, .72 * hx, hy * 1.5, hx * .30, .9, .25, .1); s.tail(4, s.lr * .42, .5, 1.1); s.go(.0115, 9000)
    P, N = s.P, s.N; y = (P[:, 1] - s.y0) / s.by; tr = s.isin("body", "neck", "hl_u", "hr_u", "fl_u", "fr_u"); stripe = np.sin(P[:, 2] * 24 + np.sin(P[:, 1] * 7) * 1.4 + (s.noise(5.) - .5) * 2.4 + np.abs(P[:, 0]) * 6)
    s.shade((.36, .20, .13), tr * ss(.0, .8, y) * .55); s.shade(light(b, .1), s.isin("body") * ss(.42, .78, stripe) * ss(1., .4, y) * ss(-.75, -.2, y) * .75); s.shade(b, s.isin("body", "neck") * ss(-.3, -.75, N[:, 1]) * .9)
    ring = np.sin(P[:, 1] * 38 + (s.noise(9.) - .5)); s.shade(k, s.isin("fl_l", "fr_l", "hl_l", "hr_l", "fl_f", "fr_f", "hl_f", "hr_f") * ss(.35, .75, ring) * .8); s.shade(b, s.isin("fl_l", "fr_l", "hl_l", "hr_l") * ss(-.35, -.75, ring) * .6); s.shade(k, s.isin("head", "jaw") * ss(.75 * hz, 1.1 * hz, (P - s.P0) @ s.fd) * .75); s.shade(light(b, .2), s.isin("head") * np.exp(-(P[:, 0] / (.24 * hx)) ** 2) * ss(-.2, .3, (P - s.P0) @ s.up / hy) * ss(1. * hz, .5 * hz, (P - s.P0) @ s.fd) * .8)
    # the veil: skin between long neck spines, striped, worn at the edge
    n = 13; R_ = []
    for i in range(n):
        t = lerp(.05, .97, i / (n - 1)); p = q(t); th = lerp(.16, .070, min(t * 2.2, 1.)); up_ = unit(V3(0, .35 + .55 * t, -1)); h = .46 * np.sin(np.pi * lerp(.14, .93, i / (n - 1))) ** .75 * r.uniform(.92, 1.06); st = p + up_ * th * .7; R_.append((st, up_, h)); s.tube([tuple(st - up_ * .03) + (.0105,), tuple(st + up_ * h * .6 + V3(0, .02, 0)) + (.0075,), tuple(st + up_ * h * 1.08 + V3(0, .055, 0)) + (.0012,)], "neck", dark(c, .4), light(b, .1), HORN, sides=5, n=7)
    for sd in (0,):
        G, C = [], []; kk = np.linspace(0, n - 1, (n - 1) * 2 + 1)
        for u in np.linspace(0, 1, 9):
            row = []
            for j in kk:
                i = min(int(j), n - 2); f = j - i; e = [R_[i + m][0] + R_[i + m][1] * R_[i + m][2] * u + V3(0, .035 * u * u, 0) for m in (0, 1)]; sag = f > 0; row.append(lerp(e[0], e[1], f) - R_[i][1] * .045 * u * sag * r.uniform(.5, 1.7) + V3(.016 * np.sin(j * 1.9) * u, 0, 0))
                w = u * 5.2 + .35 * np.sin(j * .9); cc = mix(red, (.80, .40, .18), u); cc = mix(cc, light(b, .15), ss(.35, .6, np.sin(w * 3.1)) * .85); cc = mix(cc, (.13, .07, .10), ss(.90, .97, u) * .8); C.append(cc * (.86 if sag else 1.05))
            G.append(row)
        s.sheet(G, "neck", red, cols=A(C))
    s.tufts(260, lambda P, N, bb: s.isin("body") * ss(-.3, .5, N[:, 1]), .055, .009, None, light(c, .3), lift=.2, jitter=.15); s.tufts(60, lambda P, N, bb: s.isin("tail3"), .17, .010, k, flow=lambda q, n: (0, -1, -.2)); s.tufts(70, lambda P, N, bb: s.isin("body") * ss(.35, .75, y) * ss(.3 * s.bz, .8 * s.bz, P[:, 2]), .12, .012, dark(c, .35), light(c, .1), lift=.6)
    for i in range(7): v = unit(V3(.5, .1, 1) + r.normal(size=3) * .25); at = H(.36 * hz, .33 * hy, .80 * hx); s.tube([tuple(at + v * .008) + (.0018,), tuple(at + v * .035 + V3(.012, -.004, 0)) + (.0004,)], "head", k, None, HORN, sides=3, n=3, mirror=True)      # lashes against the sand
    return s


RECIPES = {"hoarback_mammoth": mammoth, "drift_lynx": drift_lynx, "hush_elk": hush_elk, "veilneck": veilneck}
