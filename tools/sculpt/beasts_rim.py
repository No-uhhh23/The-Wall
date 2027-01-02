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
from beasts_fly import Fly, feather
from beasts_bug import Bug, carapace, abdomen, pincer
from beasts_soft import Worm
from beasts_biped import Man, dead, chain, surcoat, BONE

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
    for z0, u0, w0, r0 in ((.62, .60, .46, .13), (.50, .52, .74, .17), (.22, .44, .98, .13)): s.add("head", Ball(H(z0 * hz, u0 * hy, w0 * hx), (r0 * 1.6 * hx, r0 * hy, r0 * 1.7 * hx), s.ang), .045)                      # a heavy brow over each eye
    s.add("head", L([R(.12 * hz, -.22 * hy, .20 * hx, .20 * hy, .20 * hy, .92 * hx), R(.42 * hz, -.26 * hy, .22 * hx, .17 * hy, .20 * hy, .84 * hx), R(.72 * hz, -.40 * hy, .18 * hx, .15 * hy, .18 * hy, .62 * hx)]), .04)                       # cheek bone, down to the tusk
    s.add("head", Ball(H(.55 * hz, .16 * hy, .93 * hx), (.17 * hx, .21 * hy, .21 * hx), s.ang), .035, cut=True)                # the hollow the eye sits in
    p = [H(.80 * hz, -.28 * hy)]; drop = p[0][1] - .13                                                            # the trunk: four joints, nearly to the ground, then a curl and two fingers
    for dy, df in ((-.30, .135), (-.31, .045), (-.27, .0), (-.10, .135)): p.append(p[-1] + V3(0, dy * drop / .98, df))
    w = (.122, .092, .070, .054, .040); par = "head"; tr = dark(c, .10)
    for i in range(4):
        k = "trunk%d" % i; s.pivot(k, par, p[i]); par = k; s.use(mix(tr, (.29, .23, .20), min(i / 2, 1)), FUR if i < 1 else SKIN, 0, 0)
        a, b = p[i], p[i + 1]; n = 7; up_ = V3(0, 0, .035 if i == 3 else 0); s.add(k, L([tuple(lerp(a, b, t) - up_ * np.sin(np.pi * max(min(t, 1), 0))) + (lerp(w[i], w[i + 1], t) * (1.05 if j % 2 else .93),) * 3 for j, t in enumerate(np.linspace(-.10 if i else -.3, 1.02, 2 * n))]), .018)
    s.add("trunk3", L([tuple(p[4] + V3(0, .025, -.02)) + (.034, .022, .022), tuple(p[4] + V3(0, .040, .045)) + (.016, .012, .012)]), .015); s.add("trunk3", L([tuple(p[4] + V3(0, -.015, -.01)) + (.032, .02, .02), tuple(p[4] + V3(0, -.030, .030)) + (.016, .010, .010)]), .012); s.use((.09, .05, .05), SKIN); s.add("trunk3", Ball(p[4] + V3(0, .006, .022), (.017, .012, .022)), .006, cut=True); s.use(c, FUR)
    s.eye_at(.55 * hz, .15 * hy, .80 * hx, .120 * hx, (.90, .06, .42), .35, "round"); s.at_mouth = H(.8 * hz, -.9 * hy)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("ear_" + sd, "head", H(-.25 * hz, .30 * hy, .86 * hx) * [sg, 1, 1])
    e0 = H(-.30 * hz, .38 * hy, .80 * hx); E_ = [[e0 + V3(x, y, z) for x, y, z in row] for row in (((0, .05, .03), (.01, .0, .05), (.01, -.06, .05), (.0, -.12, .04)), ((.07, .10, -.05), (.085, .01, -.04), (.075, -.09, -.03), (.05, -.18, -.01)), ((.13, .09, -.14), (.155, -.02, -.15), (.13, -.14, -.12), (.08, -.25, -.06)), ((.14, .05, -.20), (.165, -.05, -.225), (.14, -.18, -.18), (.075, -.30, -.09)))]; s.shell(E_, "ear_*", mix(c, (.30, .20, .13), .4), FUR, edge=(.30, .20, .13), thick=.018, mirror=True)       # a real ear: a folded leaf of skin, fringed
    rim = [E_[i][0] for i in (1, 2, 3)] + E_[3][1:] + [E_[i][3] for i in (2, 1)]
    for i in range(46): q = i / 45 * (len(rim) - 1.001); at = lerp(rim[int(q)], rim[int(q) + 1], q % 1) - V3(.01, 0, 0); l = r.uniform(.10, .20); s.tube([tuple(at) + (.018,), tuple(at + V3(.03, -.35 * l, -.25 * l)) + (.015,), tuple(at + V3(.02, -l, -.35 * l)) + (.001,)], "ear_*", c, (.34, .23, .145), FUR, sides=3, n=4, mirror=True, surf="hair", flat=.5)
    for i in range(26): at = lerp(E_[2][0], E_[1][3], r.random()) + r.normal(size=3) * [.0, .04, .03] + V3(.022, 0, -.01); l = r.uniform(.10, .17); s.tube([tuple(at) + (.018,), tuple(at + V3(.022, -.5 * l, -.2 * l)) + (.015,), tuple(at + V3(.008, -l, -.4 * l)) + (.001,)], "ear_*", c, (.32, .215, .135), FUR, sides=3, n=4, mirror=True, surf="hair", flat=.5)
    s.tail(3, s.lr * .34, .5, 1.05); s.go(.0125, 10500); s.even(.12); P, N = s.P, s.N; iv = s.c["detail"]
    for sg in (1, -1):                                                                                            # out, down, and round again; the left one ends in an old break
        a = H(.72 * hz, -.55 * hy, .54 * hx); T_ = [a, a + V3(.045, -.17, .12), a + V3(.13, -.29, .34), a + V3(.17, -.24, .60), a + V3(.11, -.03, .79), a + V3(-.02, .15, .80)]; W_ = [.050, .052, .046, .037, .026, .003]
        if sg < 0: T_, W_ = T_[:4] + [lerp(T_[3], T_[4], .55), lerp(T_[3], T_[4], .60)], [.050, .052, .046, .037, .031, .014]
        s.tube([tuple(q * [sg, 1, 1]) + (w_,) for q, w_ in zip(T_, W_)], "head", dark(iv, .42), light(iv, .12), sides=10, n=22, ridge=.03)
        if sg < 0:                                                                                                 # splinters, and the yellow core
            e, dv = T_[-1], unit(T_[-1] - T_[-2]); x = unit(np.cross(dv, V3(0, 1, 0))); y = np.cross(dv, x)
            for i in range(11): q = 6.283 * i / 11 + r.normal() * .15; o = e - dv * .035 + (x * np.cos(q) + y * np.sin(q)) * .022; s.spike(o * [sg, 1, 1], (dv + (x * np.cos(q) + y * np.sin(q)) * .12) * [sg, 1, 1], .011, r.uniform(.03, .115), "head", dark(iv, .25), light(iv, .3), sides=4, n=4)
            s.spike((e - dv * .02) * [sg, 1, 1], dv * [sg, 1, 1], .016, .035, "head", (.60, .46, .25), (.72, .60, .36), sides=6, n=4)
    body = s.isin("body", "neck"); s.shade((.31, .21, .135), body * ss(.0, .7, N[:, 1]) * ss(.4, .65, s.noise(3.)) * .7); s.shade(dark(c, .5), low(s, .42) * .75); s.shade((.30, .235, .20), s.isin("trunk1", "trunk2", "trunk3") * .6)
    eye_ = np.exp(-(np.linalg.norm(np.abs(s.P) * [1, 1, 1] - H(.55 * hz, .15 * hy, .86 * hx), axis=1) / (.34 * hx)) ** 4); s.shade((.115, .085, .075), eye_ * .85)      # bare dark skin round the eye
    hair = lambda f: (lambda P, N, b: f(P, N, b) * (s.code // 16 == FUR) * (1 - np.clip(eye_ * 1.6, 0, 1)))
    s.tufts(392, hair(lambda P, N, b: s.isin("body", "neck") * ss(-.35, .1, N[:, 1]) * ss(1., .75, N[:, 1])), .25, .026, None, (.36, .245, .155), lift=.16, flow=lambda q, n: (n[0] * .12, -1, -.18), jitter=.14, seg=4, curl=.15, flat=.45)
    s.tufts(281, hair(lambda P, N, b: s.isin("body", "neck") * ss(.15, -.45, N[:, 1])), .40, .030, dark(c, .2), (.29, .19, .12), lift=.05, flow=lambda q, n: (n[0] * .2, -1, -.10), jitter=.12, seg=4, curl=.05, flat=.45)              # the skirt
    s.tufts(281, hair(lambda P, N, b: s.isin("fl", "fr", "hl", "hr") * ss(.16, .24, P[:, 1])), .21, .025, None, (.29, .19, .125), lift=.14, flow=lambda q, n: (0, -1, -.08), jitter=.15, seg=4)
    s.tufts(157, hair(lambda P, N, b: s.isin("head") * ss(.45, .85, (P - s.P0) @ s.up / hy)), .17, .022, (.17, .11, .075), (.34, .225, .14), lift=.35, flow=lambda q, n: (n[0] * .8, -.7, .1), jitter=.3, seg=4)                       # a fringe over the brow
    s.tufts(124, hair(lambda P, N, b: s.isin("jaw", "head") * ss(.0, -.6, N[:, 1])), .26, .021, dark(c, .2), (.28, .185, .12), lift=.05, flow=lambda q, n: (0, -1, -.1), jitter=.15, seg=4); s.tufts(40, lambda P, N, b: s.isin("tail2"), .20, .013, dark(c, .4), flow=lambda q, n: (0, -1, -.1))
    s.tufts(197, hair(lambda P, N, b: s.isin("body", "neck", "head") * ss(.72, .95, N[:, 1])), .17, .030, (.60, .62, .66), (.90, .92, .95), lift=.22, flow=lambda q, n: (q[0] * 3, -.1, -1), jitter=.35, seg=3)                       # and the old snow
    s.shade((.80, .83, .88), s.isin("body", "neck", "head") * ss(.62, .95, N[:, 1] + (s.noise(7.) - .5) * .5) * .85); return s


def lynx_head(s):
    """A small cat's face: a round skull, a muzzle hardly longer than the nose on it, big forward eyes and a shut mouth."""
    hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H; c = s.c["skin"]; pale = light(s.c["belly"], .1); a = .62 * hz; s.use(c, FUR, 0, 0)
    s.add("head", L([R(-.80 * hz, .0, .70 * hx, .70 * hy, .70 * hy), R(-.15 * hz, .12 * hy, .98 * hx, .88 * hy, .74 * hy), R(.32 * hz, .06 * hy, .84 * hx, .72 * hy, .58 * hy), R(a, -.02 * hy, .52 * hx, .46 * hy, .40 * hy)]), .03)
    s.add("head", L([R(.25 * hz, .50 * hy, .20 * hx, .14 * hy, .2 * hy), R(a + .10 * sn, .27 * hy, .15 * hx, .11 * hy, .2 * hy), R(a + .62 * sn, .04 * hy, .13 * hx, .09 * hy, .14 * hy)]), .02); s.add("head", Ball(H(.05 * hz, -.16 * hy, .68 * hx), (.36 * hx, .46 * hy, .44 * hz), s.ang), .03)
    s.use(pale); s.add("head", L([R(a - .10 * sn, -.24 * hy, .26 * hx, .24 * hy, .22 * hy, .20 * hx), R(a + .45 * sn, -.26 * hy, .22 * hx, .21 * hy, .20 * hy, .17 * hx)]), .012)                                       # whisker pads
    s.add("jaw", L([R(-.10 * hz, -.60 * hy, .50 * hx, .24 * hy, .24 * hy), R(.45 * hz, -.62 * hy, .36 * hx, .16 * hy, .20 * hy), R(a + .30 * sn, -.60 * hy, .20 * hx, .13 * hy, .16 * hy)]), .016); s.use(dark(pale, .75)); s.add("head", L([R(a + .72 * sn, -.10 * hy, .010, .012, .012), R(a + .80 * sn, -.36 * hy, .008, .010, .012)]), .003, cut=True)
    s.mouth(.62 * hz, a + 1.2 * sn, -.475 * hy, .62 * hx, .003, .05 * hy); s.use((.30, .13, .125), SKIN); s.add("head", L([R(a + .86 * sn, .06 * hy, .20 * hx, .06 * hy, .10 * hy), R(a + 1.02 * sn, -.06 * hy, .11 * hx, .07 * hy, .11 * hy)]), .005); s.use((.10, .06, .06)); s.add("head", Ball(H(a + 1.12 * sn, -.03 * hy, .085 * hx), (.045 * hx, .035 * hy, .05 * hx)), .003, cut=True)
    s.eye_at(.44 * hz, .27 * hy, .50 * hx, .185 * hx, (.50, .12, .86), .75, "slit"); s.spike(H(a + .42 * sn, -.40 * hy, .20 * hx), -s.up, .05 * hy, .24 * hy, "head", TOOTH, mirror=True); s.at_mouth = H(a + sn, -.4 * hy)
    for i in range(7): v = unit(V3(1, .10 - .10 * i / 2 + .15, .10 + .05 * (i % 3))); o = H(a + (.15 + .10 * (i % 3)) * sn, (-.14 - .05 * i) * hy, .38 * hx); s.tube([tuple(o) + (.0022,), tuple(o + v * .055) + (.0018,), tuple(o + v * .11 + V3(0, -.014, -.012)) + (.0004,)], "head", (.92, .92, .90), None, FUR, sides=3, n=5, mirror=True, surf="hair")


def drift_lynx(d):
    """Snow with ears. It walks on top of what you sink into."""
    s = Quad("drift_lynx", d, nod=-.10, neck_y=.32, neck_up=.42, neck_out=.80, stance=.62, claws=.42); r = s.rng; c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; hx, hy, hz = s.hx, s.hy, s.hz
    s.trunk(hump=-.10, tuck=.46, rump=1.10, chest=.86); by, bz, bx = s.by, s.bz, s.bx; s.add("body", L([(bx * .30, s.y0 + .62 * by, -.92 * bz, bx * .42, by * .50, by * .55), (bx * .34, s.y0 + .92 * by, -.60 * bz, bx * .52, by * .56, by * .70), (bx * .24, s.y0 + .66 * by, -.18 * bz, bx * .44, by * .40, by * .5)]), .07); s.add("body", Ball((s.x * .92, s.y0 + .10 * by, -.60 * bz), (bx * .50, by * 1.05, bz * .34), .25), .06); s.use(s.c["skin"], FUR, 0, 0); s.neckline(1.05, 1.1, 1.05); s.limbs(1.12, low=light(c, .35), claw=(.10, .09, .09), paw=1.30); lynx_head(s); s.ears(-.30 * hz, .70 * hy, .58 * hx, hy * 1.15, hx * .34, .30, .10); s.tail(2, s.lr * .85, .85, .25)
    s.go(.0105, 9000); s.even(.08); P, N = s.P, s.N; y = (P[:, 1] - s.y0) / s.by; fur = (s.code // 16 == FUR); body = s.isin("body", "neck") * fur; legs = s.isin("fl", "fr", "hl", "hr") * fur; u = (P - s.P0) @ s.up / hy; t = (P - s.P0) @ s.fd
    s.shade((.40, .37, .345), body * ss(.2, .9, y + (s.noise(6.) - .5) * .6) * .8); s.shade(b, body * ss(-.1, -.6, y) * .95); s.shade(light(b, .4), legs * ss(.36, .10, P[:, 1]) * .8)
    s.spots((.13, .115, .115), 74, (.013, .030), .82); s.mottle((.19, .17, .165), 16., .60, .68, .75, legs * ss(.12, .3, P[:, 1]), 5)
    face = s.isin("head", "jaw") * fur; s.shade(light(b, .3), face * ss(.10, -.25, u) * .95); s.shade(light(b, .2), face * np.exp(-(((np.abs(P[:, 0]) - .55 * hx) / (.24 * hx)) ** 2 + ((u - .27) / .34) ** 2)) * ss(.1 * hz, .3 * hz, t) * .7)
    for x0, u0 in ((.30, .62), (.55, .52)): s.shade(k, face * np.exp(-((np.abs(P[:, 0]) - x0 * hx) / (.045 * hx)) ** 2) * ss(.35, .5, u) * .9)                                                    # brow lines, a cheek stripe
    s.shade(k, face * np.exp(-((u - (.02 - .5 * (np.abs(P[:, 0]) / hx - .7))) / .06) ** 2) * ss(.62, .8, np.abs(P[:, 0]) / hx) * .9); s.shade(k, s.isin("tail1") * .95)
    e = s.H(-.30 * hz, .70 * hy, .58 * hx); d_ = unit(V3(.30, 0, 0) + s.up - s.fd * .10); tip = e + d_ * hy * 1.08
    for i in range(11): v = d_ + r.normal(size=3) * .13 + V3(.05, 0, 0); s.tube([tuple(tip - d_ * .022 + r.normal(size=3) * .003) + (.0062,), tuple(tip + v * .035) + (.0058,), tuple(tip + v * r.uniform(.055, .095) + V3(.014, -.004, -.02)) + (.0006,)], "ear_*", k, dark(k, .3), FUR, sides=3, n=4, mirror=True, surf="hair")          # the black brushes
    for i in range(34):                                                                                            # side whiskers, long as a beard and split in two
        q = r.uniform(0, 1); at = s.H((-.06 - .12 * q) * hz, (.05 - .75 * q) * hy, (.86 - .16 * q) * hx); v = unit(V3(.62 - .30 * q, -.85, -.10) + r.normal(size=3) * .13); l = r.uniform(.09, .15) * (.8 + .5 * q); s.tube([tuple(at) + (.0135,), tuple(at + v * l * .5 + V3(.012, 0, 0)) + (.012,), tuple(at + v * l) + (.0008,)], "head", light(b, .1), light(b, .55) if q < .75 else k, FUR, sides=3, n=5, mirror=True, surf="hair", flat=.5)
    cc = lambda P, N, bb: body; s.tufts(560, lambda P, N, bb: body * ss(-.7, .1, N[:, 1]), .052, .010, None, light(c, .30), lift=.16, jitter=.16); s.tufts(230, lambda P, N, bb: body * ss(0, -.7, N[:, 1]), .075, .012, None, light(b, .5), lift=.12, flow=lambda q, n: (0, -1, -.4))
    s.tufts(260, lambda P, N, bb: s.isin("neck") * fur * 1. + s.isin("body") * ss(.6 * s.bz, .9 * s.bz, P[:, 2]), .125, .015, None, light(b, .4), lift=.35, flow=lambda q, n: (n[0] * .4, -.8, -.5)); s.tufts(260, lambda P, N, bb: legs * 1., .06, .012, None, light(b, .4), lift=.2, flow=lambda q, n: (0, -1, -.2)); s.tufts(34, lambda P, N, bb: s.isin("tail1"), .06, .013, k)
    s.shade((.86, .88, .92), s.isin("body") * ss(.82, .98, N[:, 1]) * ss(.45, .6, s.noise(9., 5)) * .6); return s


def hush_elk(d):
    """The oldest bull on the cape. What hangs from its antlers was a wood once; nothing makes a sound near it."""
    s = Quad("hush_elk", d, hoof=True, er=.235, et=.30, pupil="bar", nod=-.50, neck_up=.70, neck_out=.72, neck_y=.45, stance=.50, broad=1.32, limb=.95); r = s.rng; c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; hx, hy, hz, sn, H = s.hx, s.hy, s.hz, s.sn, s.H
    s.trunk(hump=.34, tuck=.24, rump=.86, chest=1.05); s.neckline(1.25, 1.3, 1.35); s.limbs(1.12, low=(.36, .32, .27), claw=(.085, .075, .07)); grazer(s); a = .7 * hz
    s.use(dark(c, .12), FUR, 0, 0); s.add("head", L([s.R(a + .30 * sn, .02 * hy, .60 * hx, .50 * hy, .46 * hy), s.R(a + .78 * sn, -.02 * hy, .72 * hx, .52 * hy, .50 * hy), s.R(a + 1.08 * sn, -.16 * hy, .62 * hx, .38 * hy, .42 * hy)]), .035); s.use((.10, .08, .075), SKIN); s.add("head", Ball(H(a + 1.22 * sn, -.06 * hy, .50 * hx), (.20 * hx, .17 * hy, .22 * hx)), .012, cut=True)      # the heavy overhanging nose
    s.use(c, FUR); s.add("neck", L([(0, s.y0 - .35 * s.by, .92 * s.bz, .040, .10, .14), tuple(H(-.35 * hz, -1.15 * hy)) + (.030, .06, .09)]), .05); s.ears(-.35 * hz, .42 * hy, .72 * hx, hy * 1.35, hx * .32, 1.1, .3, .2); s.tail(2, s.lr * .5, .7, .9)
    s.add("head", L([s.R(-.05 * hz, .62 * hy, .20 * hx, .14 * hy, .2 * hy, .62 * hx), s.R(.40 * hz, .56 * hy, .20 * hx, .13 * hy, .2 * hy, .60 * hx), s.R(.80 * hz, .30 * hy, .15 * hx, .10 * hy, .15 * hy, .46 * hx)]), .03); s.go(.012, 9500); s.even(.10); P, N = s.P, s.N; fur = s.code // 16 == FUR; y = (P[:, 1] - s.y0) / s.by; tr = s.isin("body", "neck")
    s.shade((.135, .10, .08), s.isin("neck", "head", "jaw") * fur * .45); e_ = np.exp(-(np.linalg.norm(np.abs(P) - H(.36 * hz, .30 * hy, .72 * hx), axis=1) / (.42 * hx)) ** 2); s.shade((.34, .27, .21), s.isin("body") * ss(.75, .1, P[:, 2] / s.bz) * ss(-.2, .4, y) * .75); s.shade((.60, .55, .47), s.isin("body") * ss(-.80, -1., P[:, 2] / s.bz) * .9); s.shade(dark(c, .45), tr * ss(-.25, -.7, y) * .8); s.shade((.44, .39, .33), s.isin("head", "jaw") * fur * ss(a + .5 * sn, a + 1. * sn, (P - s.P0) @ s.fd) * .7); s.shade((.80, .73, .60), e_ * 1.); nz = np.exp(-(np.linalg.norm(np.abs(P) - H(a + 1.22 * sn, -.06 * hy, .62 * hx), axis=1) / (.24 * hx)) ** 2); s.shade((.03, .02, .02), nz); s.shade((.58, .52, .44), s.isin("head", "jaw") * fur * ss(a + .75 * sn, a + 1.15 * sn, (P - s.P0) @ s.fd) * (1 - nz) * .55)
    s.tufts(470, lambda P, N, bb: s.isin("neck") * fur + s.isin("body") * ss(.45 * s.bz, .85 * s.bz, P[:, 2]), .20, .020, None, (.25, .195, .155), lift=.18, flow=lambda q, n: (n[0] * .2, -1, -.35), jitter=.15, seg=4); s.tufts(300, lambda P, N, bb: s.isin("body") * ss(-.5, .2, N[:, 1]) * ss(.6 * s.bz, .2 * s.bz, P[:, 2]), .085, .013, None, light(c, .3), lift=.2, jitter=.15)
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
            for z in range(r.integers(1, 4)):                                                                       # old man's beard: thin tangles, long and short, none alike
                h = lerp(o, q, r.uniform(.25, 1.05)) * [sg, 1, 1]; l = r.uniform(.08, .20) if r.random() < .55 else r.uniform(.28, .55); cc = mix(moss, (.62, .64, .50), r.random())
                for u in range(r.integers(3, 7)):
                    h2 = h + r.normal(size=3) * [.022, 0, .022]; l2 = l * r.uniform(.35, 1.1); w = V3(r.normal() * .03, 0, r.normal() * .03); s.tube([tuple(h2 + V3(0, .015, 0)) + (.0065,), tuple(h2 + w + V3(0, -l2 * .33, 0)) + (.0095,), tuple(h2 - w * .6 + V3(0, -l2 * .68, 0)) + (.0060,), tuple(h2 + w * 1.5 + V3(0, -l2, 0)) + (.0006,)], "head", dark(cc, .25), light(cc, .15), SKIN, sides=3, n=6, flat=.45, up=(0, 0, 1), surf="hair")
        for i in range(16): v = rim[r.integers(0, n_)][0]; v = lerp(o, v, r.uniform(.15, .85)) + V3(0, .012 - .10 * .5, 0); s.ball(v * [sg, 1, 1], (r.uniform(.02, .045), .013, r.uniform(.02, .045)), "head", mix(moss, (.28, .34, .16), r.random()), SKIN, seg=6, rings=4)
    m_ = lambda P, N, bb: tr * ss(.35, .85, N[:, 1]) * ss(.40, .60, s.noise(3.2, 7) + .25 * ss(.3, -.5, P[:, 2] / s.bz)); s.shade((.36, .40, .22), m_(P, N, None) * .85); s.tufts(270, m_, 0.095, .028, (.34, .39, .20), (.58, .62, .36), lift=.32, kind=SKIN, jitter=.5, flat=.35, flow=lambda q, n: (n[0] * .9, -.6, -.4)); return s


def veilneck(d):
    """Stands on stilts above the hot sand and opens its own shade."""
    s = Quad("veilneck", d, hoof=False, nod=-.42, neck_up=.90, neck_out=.40, neck_y=.45, stance=.55, et=.34, er=.20, pupil="bar", claws=.20, limb=.92); r = s.rng; c, b, k, red = s.c["skin"], s.c["belly"], s.c["detail"], s.c["accent"]; hx, hy, hz, sn, H = s.hx, s.hy, s.hz, s.sn, s.H
    s.trunk(hump=.10, tuck=.40, rump=.84, chest=.95); a0, a1 = V3(0, s.y0 + .15 * s.by, .60 * s.bz), s.P0; q = lambda t, z=0.: lerp(a0, a1, t) + V3(0, 0, .13 * np.sin(np.pi * t) + z)
    s.use(c, FUR, 0, 0); s.add("neck", L([tuple(a0 - V3(0, .02, .04)) + (s.bx * .74, s.by * .70, s.by * .76), tuple(q(.18)) + (.128, .150, .150), tuple(q(.45)) + (.084, .098, .098), tuple(q(.75)) + (.070, .080, .080), tuple(a1) + (hx * .80, hy * .82, hy * .85)]), .06)
    s.limbs(.95, low=dark(c, .18), toes=2, claw=k, paw=1.25); grazer(s); s.ears(-.20 * hz, .55 * hy, .72 * hx, hy * 1.5, hx * .30, .9, .25, .1); s.tail(4, s.lr * .42, .5, 1.1); s.go(.0115, 9000)
    P, N = s.P, s.N; y = (P[:, 1] - s.y0) / s.by; tr = s.isin("body", "neck", "hl_u", "hr_u", "fl_u", "fr_u"); stripe = np.sin(P[:, 2] * 24 + np.sin(P[:, 1] * 7) * 1.4 + (s.noise(5.) - .5) * 2.4 + np.abs(P[:, 0]) * 6)
    s.shade((.36, .20, .13), tr * ss(.0, .8, y) * .55); s.shade(light(b, .1), s.isin("body") * ss(.42, .78, stripe) * ss(1., .4, y) * ss(-.75, -.2, y) * .75); s.shade(b, s.isin("body", "neck") * ss(-.3, -.75, N[:, 1]) * .9)
    ring = np.sin(P[:, 1] * 38 + (s.noise(9.) - .5)); s.shade(k, s.isin("fl_l", "fr_l", "hl_l", "hr_l", "fl_f", "fr_f", "hl_f", "hr_f") * ss(.35, .75, ring) * .8); s.shade(b, s.isin("fl_l", "fr_l", "hl_l", "hr_l") * ss(-.35, -.75, ring) * .6); s.shade(k, s.isin("head", "jaw") * ss(.75 * hz, 1.1 * hz, (P - s.P0) @ s.fd) * .75); s.shade(light(b, .2), s.isin("head") * np.exp(-(P[:, 0] / (.24 * hx)) ** 2) * ss(-.2, .3, (P - s.P0) @ s.up / hy) * ss(1. * hz, .5 * hz, (P - s.P0) @ s.fd) * .8)
    # the veil: a sail down each side of the neck, held out on long spines. Folded along the back it is a stripe; opened, it is shade for a calf
    n = 11; R_ = []; m_ = q(.45)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("veil_" + sd, "neck", m_ * [sg, 1, 1])
    for i in range(n):
        t = lerp(.10, .98, i / (n - 1)); p = q(t); th = lerp(.15, .068, min(t * 2.2, 1.)); up_ = unit(V3(.95, .25 + .62 * t, -.80)); h = .66 * np.sin(np.pi * lerp(.16, .90, i / (n - 1))) ** .7 * r.uniform(.94, 1.05); st = p + up_ * th * .55; R_.append((st, up_, h)); s.tube([tuple(st - up_ * .03) + (.0115,), tuple(st + up_ * h * .55 + V3(0, .03, -.02)) + (.0080,), tuple(st + up_ * h * 1.07 + V3(0, .05, -.07)) + (.0012,)], "veil_*", dark(c, .4), light(b, .1), HORN, sides=5, n=7, mirror=True)
    G, C = [], []; kk = np.linspace(0, n - 1, (n - 1) * 3 + 1)
    for u in np.linspace(0, 1, 10):
        row = []
        for j in kk:
            i = min(int(j), n - 2); f = j - i; e = [R_[i + m][0] + R_[i + m][1] * R_[i + m][2] * u + V3(0, .055 * np.sin(np.pi * u * .5) * u, -.055 * u * u) for m in (0, 1)]; sag = np.sin(np.pi * f); row.append(lerp(e[0], e[1], f) - R_[i][1] * .075 * u * u * sag + V3(0, 0, .045 * u * sag))
            w = u * 5.6 + .30 * np.sin(j * .9); cc = mix(dark(red, .25), (.78, .36, .15), u); cc = mix(cc, light(b, .15), ss(.35, .6, np.sin(w * 3.1)) * .85); e_ = np.exp(-(((u - .60) / .13) ** 2 + ((j / (n - 1) - .55) / .10) ** 2)); cc = mix(cc, (.09, .05, .08), ss(.35, .6, e_)); cc = mix(cc, (.88, .66, .28), ss(.72, .85, e_)); cc = mix(cc, (.13, .07, .10), ss(.90, .97, u) * .8); C.append(cc * (.92 if sag > .5 else 1.05))
        G.append(row)
    s.sheet(G, "veil_*", red, cols=np.clip(A(C), 0, 1), mirror=True)
    s.tufts(260, lambda P, N, bb: s.isin("body") * ss(-.3, .5, N[:, 1]), .055, .009, None, light(c, .3), lift=.2, jitter=.15); s.tufts(60, lambda P, N, bb: s.isin("tail3"), .17, .010, k, flow=lambda q, n: (0, -1, -.2)); s.tufts(70, lambda P, N, bb: s.isin("body") * ss(.35, .75, y) * ss(.3 * s.bz, .8 * s.bz, P[:, 2]), .12, .012, dark(c, .35), light(c, .1), lift=.6)
    for i in range(7): v = unit(V3(.5, .1, 1) + r.normal(size=3) * .25); at = H(.36 * hz, .33 * hy, .80 * hx); s.tube([tuple(at + v * .008) + (.0018,), tuple(at + v * .035 + V3(.012, -.004, 0)) + (.0004,)], "head", k, None, HORN, sides=3, n=3, mirror=True)      # lashes against the sand
    return s


def pillars(s, col, nail, k=1.):
    """Round feet on a flat sole, with toenails: for whatever is too heavy for paws. The Quad needs own_feet="fh"."""
    for t, J in (("f", s.F), ("h", s.K)):
        g, q = V3(J[3][0], 0, J[3][2]), s.lr * k; s.use(col, s.surf, 0, 1); s.add(t + "*_f", L([tuple(J[2]) + (1.02 * q, 1.05 * q, 1.05 * q), tuple(g + V3(0, .95 * q, .14 * q)) + (1.16 * q, 1.2 * q, 1.2 * q), tuple(g + V3(0, .25 * q, .26 * q)) + (1.38 * q, .8 * q, 1.42 * q)]), .02, floor=True); s.add(t + "*_f", Ball(g + V3(0, .30 * q, .26 * q), (1.42 * q, .42 * q, 1.46 * q)), .03, floor=True)
        for a in (-.95, -.32, .32, .95): s.ball(g + V3(np.sin(a) * 1.32, .30, .26 + np.cos(a) * 1.36) * q, (.27 * q, .27 * q, .16 * q), t + "*_f", nail, HORN, seg=8, rings=5, mirror=True)
    s.use(s.c["skin"], s.surf, 0, 0)


def thunderquill(d):
    """The low rumble in the grass is not weather."""
    s = Quad("thunderquill", d, squat=True, nod=-.34, neck_y=.10, neck_up=.05, neck_out=.95, stance=.72, claws=.75, broad=1.15); r = s.rng; c, b, iv = s.c["skin"], s.c["belly"], s.c["detail"]; hx, hy, hz, sn, H, R = s.hx, s.hy, s.hz, s.sn, s.H, s.R; blk = V3(.045, .035, .035)
    s.trunk(hump=.10, tuck=-.10, rump=1.12, chest=.86); s.neckline(1.2, 1.2, 1.1); s.limbs(1.1, low=dark(c, .3), toes=4, claw=(.12, .10, .09), paw=1.05); a = .6 * hz; s.use(c, FUR, 0, 0)
    s.add("head", L([R(-.7 * hz, .05 * hy, .82 * hx, .78 * hy, .74 * hy), R(-.1 * hz, .16 * hy, .98 * hx, .84 * hy, .78 * hy), R(.45 * hz, .10 * hy, .80 * hx, .72 * hy, .62 * hy), R(a + .55 * sn, .0, .66 * hx, .62 * hy, .52 * hy), R(a + 1.15 * sn, -.08 * hy, .52 * hx, .48 * hy, .42 * hy)]), .03)      # a blunt heavy muzzle
    s.add("jaw", L([R(-.1 * hz, -.62 * hy, .60 * hx, .26 * hy, .26 * hy), R(.5 * hz, -.72 * hy, .46 * hx, .18 * hy, .20 * hy), R(a + .85 * sn, -.66 * hy, .30 * hx, .14 * hy, .16 * hy)]), .02); s.mouth(.30 * hz, a + 1.6 * sn, -.50 * hy, 1.2 * hx, .012, .04 * hy)
    s.use(mix(NOSE, (.25, .14, .13), .5), SKIN); s.add("head", L([R(a + 1.05 * sn, .22 * hy, .34 * hx, .16 * hy, .22 * hy), R(a + 1.35 * sn, .08 * hy, .30 * hx, .20 * hy, .24 * hy)]), .015); s.use((.05, .03, .03)); s.add("head", Ball(H(a + 1.48 * sn, .08 * hy, .15 * hx), (.07 * hx, .10 * hy, .08 * hx)), .005, cut=True); s.use(c, FUR)
    for u, bn, sg in ((-.42, "head", -1), (-.60, "jaw", 1)): s.tube([tuple(H(a + 1.10 * sn, u * hy, .085 * hx)) + (.095 * hx,), tuple(H(a + 1.24 * sn, (u + sg * .22) * hy, .085 * hx)) + (.090 * hx,), tuple(H(a + 1.20 * sn, (u + sg * .46) * hy, .08 * hx)) + (.05 * hx,)], bn, (.62, .38, .16), (.80, .62, .34), HORN, sides=6, n=6, flat=.6, up=(0, 0, 1), mirror=True)       # orange gnawing teeth
    s.eye_at(.30 * hz, .34 * hy, .70 * hx, .115 * hx, (.86, .22, .42), .5, "round"); s.ears(-.22 * hz, .50 * hy, .74 * hx, hy * .62, hx * .30, .9, .2); s.at_mouth = H(a + sn, -.4 * hy); s.tail(2, s.lr * .85, .6, .35)
    for k_, par in (("wing_l", 0), ("wing_r", 1)): s.pivot(k_, "body", V3(.02 * (1 if par else -1), s.y0 + .15 * s.by, -.10 * s.bz))
    s.go(.0115, 8000); s.even(.08); P, N = s.P, s.N; s.shade(b, s.isin("body", "neck", "jaw") * ss(-.2, -.8, N[:, 1]) * .7); s.shade((.30, .24, .19), s.isin("head") * ss(.75 * hz, 1.2 * hz, (P - s.P0) @ s.fd) * .7); fur = lambda P, N, bb: (s.code // 16 == FUR)
    s.tufts(420, lambda P, N, bb: fur(P, N, bb) * s.isin("body", "neck") * ss(.75, .1, N[:, 1]), .11, .013, None, (.36, .29, .22), lift=.25, jitter=.18); s.tufts(240, lambda P, N, bb: fur(P, N, bb) * s.isin("fl", "fr", "hl", "hr", "head"), .055, .011, None, light(c, .25), lift=.3)
    def quill(o, dv, ln, w, bone, droop):                                                                          # white root, black bands, a point as white as a tooth
        dv = unit(dv); g = lambda t: o + dv * ln * t - V3(0, droop * ln * t * t, 0); cut_ = (0., .16, .36, .50, .72, .84, 1.); cc = (iv, blk, light(iv, .1), blk, iv, blk)
        for i in range(6): w0, w1 = w * (1 - .85 * cut_[i] ** 2.5), w * (1 - .985 * cut_[i + 1] ** 2.5); s.tube([tuple(g(cut_[i])) + (w0,), tuple(g(cut_[i + 1])) + (max(w1, .0008),)], bone, cc[i], cc[i], HORN, sides=4, n=2)
    top = np.where(s.isin("body") & (N[:, 1] > -.05) & (P[:, 2] < .42 * s.bz) & (P[:, 2] > -1.0 * s.bz))[0]
    for i in r.choice(top, 135):
        t = (P[i, 2] / s.bz + 1.) / 1.42; o, n_ = P[i], N[i]; ln = lerp(.44, .80, np.sin(np.pi * min(t * .8 + .18, 1))) * r.uniform(.72, 1.1) * (.62 + .38 * ss(-.05, .6, n_[1])); quill(o - n_ * .02, V3(n_[0] * 1.05, .42 + .30 * t, -1.0) + r.normal(size=3) * .10, ln, .0125 * r.uniform(.8, 1.15), "wing_r" if o[0] > 0 else "wing_l", .16)
    for i in r.choice(np.where(s.isin("tail") & (N[:, 2] < .4))[0], 26): quill(P[i] - N[i] * .01, V3(N[i][0], N[i][1] * .6 + .2, -1.2), r.uniform(.12, .24), .011, "tail1", 0.)
    s.tufts(210, lambda P, N, bb: s.isin("neck", "head") * ss(.35, .8, N[:, 1]) * ss(.55 * hz, .1 * hz, (P - s.P0) @ s.fd) + s.isin("body") * ss(.3, .7, N[:, 1]) * ss(.35 * s.bz, .6 * s.bz, P[:, 2]), .36, .0085, blk, light(iv, .2), lift=.62, flow=lambda q, n: (n[0] * 1.1, .25, -1), jitter=.16, seg=4)          # the pale mane
    for i in range(12): at = H(a + .9 * sn, (-.05 - .03 * (i % 4)) * hy, .55 * hx); v = unit(V3(1, .3 - .16 * (i % 5), .15 - .1 * (i // 4)) + r.normal(size=3) * .1); s.tube([tuple(at) + (.0030,), tuple(at + v * .12) + (.0022,), tuple(at + v * .22 + V3(0, -.03, 0)) + (.0005,)], "head", (.75, .70, .62), None, HORN, sides=3, n=5, mirror=True)
    return s


def obsidian_rhino(d):
    """It sharpened itself on the mountain. The mountain is still warm in the cracks."""
    s = Quad("obsidian_rhino", d, squat=True, nod=-.42, neck_y=.20, neck_up=.10, neck_out=.95, stance=.62, own_feet="fh", surf=SKIN, broad=1.05); r = s.rng; c, b, k, g = s.c["skin"], s.c["belly"], s.c["detail"], s.c["glow"]; hx, hy, hz, sn, H, R = s.hx, s.hy, s.hz, s.sn, s.H, s.R; bx, by, bz, y0 = s.bx, s.by, s.bz, s.y0
    s.trunk(hump=.20, tuck=.08, rump=.92, chest=.98); s.neckline(1.25, 1.35, 1.15); s.limbs(1.06, low=dark(c, .15)); pillars(s, dark(c, .2), (.33, .29, .25), .95); a = .7 * hz; s.use(c, SKIN, 0, 0)
    s.add("head", L([R(-.75 * hz, .20 * hy, .80 * hx, .82 * hy, .74 * hy), R(-.15 * hz, .30 * hy, .92 * hx, .78 * hy, .84 * hy), R(.35 * hz, .02 * hy, .74 * hx, .56 * hy, .72 * hy), R(a + .15 * sn, -.10 * hy, .62 * hx, .46 * hy, .56 * hy), R(a + .70 * sn, .02 * hy, .70 * hx, .52 * hy, .60 * hy), R(a + 1.12 * sn, -.16 * hy, .56 * hx, .36 * hy, .42 * hy)]), .035)        # saddle of the nose, wide lip
    s.add("jaw", L([R(-.1 * hz, -.72 * hy, .62 * hx, .28 * hy, .26 * hy), R(a + .2 * sn, -.80 * hy, .48 * hx, .18 * hy, .20 * hy), R(a + 1.0 * sn, -.72 * hy, .44 * hx, .15 * hy, .16 * hy)]), .02); s.mouth(.55 * hz, a + 1.7 * sn, -.58 * hy, 1.3 * hx, .010, .03 * hy)
    s.use(dark(c, .75)); s.add("head", Ball(H(a + 1.02 * sn, -.02 * hy, .56 * hx), (.10 * hx, .13 * hy, .16 * hx)), .01, cut=True); s.use(c); s.eye_at(.28 * hz, .22 * hy, .76 * hx, .110 * hx, (.92, .15, .36), 1., "round"); s.ears(-.55 * hz, .85 * hy, .55 * hx, hy * .85, hx * .30, .5, .1); s.tail(3, s.lr * .36, .5, 1.1)
    for z0, w, u in ((.62, .98, .14), (-.60, .98, .10)): s.add("body", Ball((bx * .52, y0 + by * u, bz * z0), (bx * .62 * w, by * .92, bz * .36)), .06)                    # shoulder and haunch, each under its own plate
    for z0, lean, lo, dp in ((.93, .20, 1.9, .040), (.24, -.10, 2.1, .036), (-.34, .12, 2.1, .036)):                 # the folds between: deep, slanting, with a rolled lip
        arc = lambda off, k_, rr: [(np.sin(q) * bx * k_, y0 + by * (np.cos(q) * k_ + .20 * np.exp(-((z0 - .55) / .4) ** 2)), bz * z0 + off + lean * bz * (np.cos(q) - .4) * .5, rr) for q in np.linspace(-lo, lo, 17)]
        s.add("body", Chain(arc(-.052, 1.035, .036)), .035); s.add("body", Chain(arc(.0, 1.07, dp)), .022, cut=True)
    s.add("body", Ball((bx * 1.16, y0 - .02 * by, -.20 * bz), (bx * .34, by * .62, bz * .26)), .07, cut=True); s.add("body", Ball((0, y0 + by * 1.22, -.20 * bz), (bx * .55, by * .30, bz * .34)), .08, cut=True)              # flanks fallen in, a sag in the back
    s.add("body", L([(bx * .34, y0 + by * .98, -.86 * bz, .035, .05, .05), (bx * .60, y0 + by * .84, -.62 * bz, .055, .06, .06), (bx * .82, y0 + by * .40, -.50 * bz, .045, .06, .05)]), .035); s.add("body", L([(bx * .50, y0 + by * 1.12, .42 * bz, .035, .05, .05), (bx * .92, y0 + by * .55, .62 * bz, .050, .07, .05), (bx * .98, y0 - by * .15, .80 * bz, .055, .07, .06)]), .035)              # hip bone, edge of the shoulder blade
    for i in range(5): z_ = (.12 - .13 * i) * bz; s.add("body", L([(bx * .74, y0 + .55 * by, z_, .014, .020, .018), (bx * 1.0, y0 + .02 * by, z_ - .02, .017, .024, .020), (bx * .86, y0 - .55 * by, z_ + .03, .014, .018, .018)]), .03)
    for i in range(9): z_ = lerp(-.80, .70, i / 8) * bz; s.add("body", Ball((0, y0 + by * (.90 + .20 * np.exp(-((z_ / bz - .45) / .3) ** 2)), z_), (.034, .050, .050)), .06)                 # the chain of the spine
    for u in (.2, .62): s.add("neck", Chain([(np.sin(q) * bx * .72, s.y0 + by * (.10 + np.cos(q) * .86), bz * (1.02 + .22 * u), .020) for q in np.linspace(-2., 2., 13)]), .02, cut=True)
    s.at_mouth = H(a + sn, -.4 * hy); s.go(.0118, 12500); P, N = s.P, s.N; body = s.isin("body", "neck"); legs = s.isin("fl", "fr", "hl", "hr")
    s.mottle((.29, .265, .25), 3.5, .46, .64, .8, 1.); s.mottle((.115, .105, .11), 9., .54, .64, .7, 1., 4); s.shade((.36, .33, .31), ss(.25, .9, N[:, 1] + (s.noise(8.) - .5) * .5) * (body + s.isin("head")) * .75); s.shade((.36, .14, .08), ss(.40, .12, s.open) * body * .8); s.shade(dark(c, .45), low(s, .32) * .7); crease = np.abs(np.sin(P[:, 1] * 46 + (s.noise(7.) - .5) * 5)); s.shade(dark(c, .5), (s.isin("head", "neck") + legs) * ss(.22, .05, crease) * .55)
    from scipy.spatial import cKDTree                                                                                # the hide has dried and split: plates with deep edges, bigger on the back than on the belly
    for n_, sd, w_, amt in ((300, 5, .020, 1.), (1300, 9, .009, .5)):
        q_ = P[np.random.default_rng(sd).choice(len(P), n_, replace=False)]; d2, _ = cKDTree(q_).query(P + (s.noise(9., sd)[:, None] - .5) * .05, k=2); ck = ss(w_ * 1.6, w_ * .2, d2[:, 1] - d2[:, 0]) * (s.isin("body", "neck", "head") + legs) * ss(-.9, -.1, N[:, 1]); s.shade((.035, .028, .028), ck * amt * .92)
        if n_ < 500: s.P = P = P - N * (ck * .011)[:, None]; cell = np.random.default_rng(3).uniform(.72, 1.22, n_)[_[:, 0]]; s.C = np.clip(s.C * cell[:, None], 0, 1)
    s.shade((.52, .47, .42), ss(.45, .95, N[:, 1]) * ss(.42, .6, s.noise(4., 12)) * (body + s.isin("head")) * .55)              # ash on its back
    def horn(o, pts, w0, thin):                                                                                       # one blade of black glass, struck from both sides
        X = catmull(A(pts), 15); n = len(X)
        for sg in (1, -1):
            for i in range(n - 1):
                ta, tb = i / (n - 1), (i + 1) / (n - 1); wa, wb = [w0 * (1 - q ** 2.2) ** .8 * (1 + .10 * np.sin(q * 21 + 1.3)) + .003 for q in (ta, tb)]; sx_ = V3(sg, 0, 0); FW = {q: unit(V3(0, ax[2], -ax[1])) for q in (i, i + 1) for ax in (unit(X[min(q + 1, n - 1)] - X[max(q - 1, 0)]),)}; fw = FW[i]; mid = lambda q, w, f: X[q] + FW[q] * w * f + sx_ * w * thin * (1 - abs(f) ** 1.6)
                for f0, f1 in ((-1, -.38), (-.38, .30), (.30, 1)):
                    qd = [mid(i, wa, f0), mid(i, wa, f1), mid(i + 1, wb, f1), mid(i + 1, wb, f0)]; nn = unit(np.cross(qd[1] - qd[0], qd[3] - qd[0])); nn = nn if nn @ (sx_ + fw * (f0 + f1) * .4) > 0 else -nn; nn = unit(nn + r.normal(size=3) * .22); e_ = .016 + .03 * r.random() ** 2; v = V3(.17, .19, .235) * r.uniform(.6, 1.2) if r.random() < .17 else V3(e_, e_ * .95, e_ * 1.1); edge_ = V3(.19, .18, .215) if abs(f0) == 1 or abs(f1) == 1 else v; cc = [edge_ if abs(f0) == 1 else v, edge_ if abs(f1) == 1 else v * 1.3, edge_ if abs(f1) == 1 else v, edge_ if abs(f0) == 1 else v * .8]; ii = [[0, 1, 2], [0, 2, 3]]; ii = ii if np.cross(qd[1] - qd[0], qd[2] - qd[0]) @ nn > 0 else [q_[::-1] for q_ in ii]
                    s.mesh(qd, [nn] * 4, ii, "head", v, METAL, cols=cc, surf="crystal")
    def catmull(q, n):
        q = np.vstack([2 * q[0] - q[1], q, 2 * q[-1] - q[-2]]); m = len(q) - 3; out = []
        for t in np.linspace(0, m - 1e-6, n): i = int(t); u = t - i; a, b_, c_, d_ = q[i:i + 4]; out.append(.5 * (2 * b_ + (c_ - a) * u + (2 * a - 5 * b_ + 4 * c_ - d_) * u * u + (3 * b_ - a - 3 * c_ + d_) * u ** 3))
        return A(out)
    def glass(o, dv, w, ln, bone, bend, twist=0., n=9, sides=6, mirror=False):                                        # knapped, not grown: flat faces, a bright edge down each
        dv = unit(dv); x = unit(np.cross(dv, V3(.1, .2, .95) if abs(dv[2]) < .9 else V3(0, 1, 0))); y = np.cross(dv, x); rows = []
        for i in range(n):
            t = i / (n - 1); ce = o + dv * ln * t + A(bend) * ln * t * t; w_ = w * (1 - t ** 1.6) * (1 + .10 * np.sin(i * 2.7)) + .002; rows.append([ce + (x * np.cos(q) * 1.05 + y * np.sin(q) * 1.35) * w_ * (1 + .14 * np.sin(i * 1.9 + j * 2.3)) for j, q in enumerate(np.linspace(0, 6.283, sides + 1)[:-1] + twist * t)])
        for i in range(n - 1):
            for j in range(sides):
                q0, q1, q2, q3 = rows[i][j], rows[i][(j + 1) % sides], rows[i + 1][(j + 1) % sides], rows[i + 1][j]; m = (q0 + q1 + q2 + q3) / 4
                for T_ in ((q0, q1, q2), (q0, q2, q3)):
                    nn = np.cross(T_[1] - T_[0], T_[2] - T_[0]); nn = nn / (np.linalg.norm(nn) + 1e-9); ce = o + dv * ln * (i + .5) / (n - 1) + A(bend) * ln * ((i + .5) / (n - 1)) ** 2; ii = [[0, 1, 2]]
                    if nn @ (m - ce) < 0: nn = -nn; ii = [[0, 2, 1]]
                    v = mix(V3(.035, .032, .042), (.36, .38, .46), r.random() ** 5); s.mesh(list(T_), [nn] * 3, ii, bone, v, 0, cols=[v, v * 1.25, v * .8], surf="crystal", mirror=mirror)
    h0 = H(a + .72 * sn, .25 * hy); horn(h0, [h0, h0 + s.fd * .20 + s.up * .24, h0 + s.fd * .28 + s.up * .56, h0 + s.fd * .14 + s.up * .95], .118, .52); h1 = H(a - .12 * sn, .28 * hy); horn(h1, [h1, h1 + s.fd * .07 + s.up * .16, h1 + s.fd * .05 + s.up * .38], .080, .5); s.tube([tuple(h0 + s.up * .06 + (s.fd * np.cos(q) * .135 + V3(np.sin(q) * .085, 0, 0))) + (.028,) for q in np.linspace(0, 6.283, 13)], "head", dark(c, .35), None, STONE, sides=6, n=26, ridge=.3)
    for i in range(17):                                                                                               # what the mountain left in its back
        z = r.uniform(-.15, .92) * bz; x = r.normal() * .42 * bx; cand = np.argmin(np.abs(P[:, 0] - x) + np.abs(P[:, 2] - z) + (N[:, 1] < .3) * 9 + ~s.isin("body") * 9); o, n_ = P[cand], N[cand]; l = r.uniform(.08, .27) * (1.15 - abs(x) / bx * .6); glass(o - n_ * .03, n_ + V3(0, .3, -.75) + r.normal(size=3) * .15, r.uniform(.026, .052), l, "body", (0, 0, -.1), .3, 4, 5)
    for u in range(5): glass(H((-.5 + .1 * u) * hz, (.55 - .30 * u) * hy, (.80 + .05 * u) * hx), V3(1, .35 - .15 * u, -.7), .020, .10 + .02 * (u % 2), "head", (0, 0, -.1), 0., 4, 5, True)
    top = np.where(body & (N[:, 1] > .1) & (s.open < .45))[0]
    for i in r.choice(top, 34): s.ball(P[i] + N[i] * .002, (r.uniform(.006, .013), .004, r.uniform(.012, .03)), s.dom[i], (1, 1, 1), surf="glow", seg=6, rings=4)                                      # embers in the folds
    s.tufts(26, lambda P, N, bb: s.isin("tail2"), .16, .011, dark(c, .7), flow=lambda q, n: (0, -1, -.1)); return s


def lakemaw(d):
    """A sunken log with reeds growing on it. Logs do not turn to look at you."""
    s = Quad("lakemaw", d, squat=False, nod=-.02, neck_y=.05, stance=1.12, surf=SCALE, claws=.9, broad=1.15); r = s.rng; c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; hx, hy, hz, sn, H, R = s.hx, s.hy, s.hz, s.sn, s.H, s.R
    s.trunk(hump=.02, tuck=-.10, rump=.90, chest=.92); s.neckline(1.25, 1.0, 1.1); s.limbs(.92, low=dark(c, .2), claw=(.16, .14, .11), paw=1.05); a = .55 * hz; s.use(c, SCALE, 0, 0)
    s.add("head", L([R(-.8 * hz, .10 * hy, 1.02 * hx, .82 * hy, .70 * hy), R(-.1 * hz, .22 * hy, 1.16 * hx, .84 * hy, .66 * hy), R(.45 * hz, .14 * hy, .92 * hx, .62 * hy, .50 * hy), R(a + .30 * sn, .05 * hy, .62 * hx, .44 * hy, .40 * hy), R(a + .62 * sn, .02 * hy, .58 * hx, .38 * hy, .38 * hy), R(a + .88 * sn, .02 * hy, .72 * hx, .42 * hy, .40 * hy), R(a + 1.08 * sn, -.02 * hy, .52 * hx, .34 * hy, .34 * hy)]), .03)          # a long face, wide again at the tip
    s.add("jaw", L([R(-.35 * hz, -.55 * hy, 1.0 * hx, .32 * hy, .34 * hy), R(.45 * hz, -.60 * hy, .80 * hx, .24 * hy, .28 * hy), R(a + .60 * sn, -.56 * hy, .50 * hx, .18 * hy, .24 * hy), R(a + .92 * sn, -.54 * hy, .52 * hx, .18 * hy, .22 * hy), R(a + 1.04 * sn, -.52 * hy, .34 * hx, .13 * hy, .16 * hy)]), .02); s.mouth(-.10 * hz, a + 1.5 * sn, -.38 * hy, 1.7 * hx, .012, .05 * hy)
    s.add("head", Ball(H(.10 * hz, .72 * hy, .58 * hx), (.32 * hx, .36 * hy, .36 * hx), s.ang), .03); s.eye_at(.16 * hz, .84 * hy, .66 * hx, .150 * hx, (.70, .42, .56), .9, "slit"); s.add("head", Ball(H(a + .96 * sn, .40 * hy, .22 * hx), (.17 * hx, .16 * hy, .17 * hx)), .02); s.use(NOSE * .4, SKIN); s.add("head", Ball(H(a + 1.03 * sn, .50 * hy, .22 * hx), (.055 * hx, .06 * hy, .08 * hx)), .005, cut=True); s.use(c, SCALE); s.at_mouth = H(a + sn, -.4 * hy)
    s.use((.45, .20, .19), SKIN); s.add("jaw", L([R(-.1 * hz, -.44 * hy, .62 * hx, .10 * hy, .1 * hy), R(a + .85 * sn, -.46 * hy, .34 * hx, .06 * hy, .06 * hy)]), .01); s.use(c, SCALE); s.tail(6, s.bx * .62, .10, .10); s.go(.0125, 9500); P, N = s.P, s.N; bark = V3(.26, .215, .155); on = s.isin("body", "neck", "tail", "head", "fl", "fr", "hl", "hr")
    s.shade(b, ss(-.15, -.6, N[:, 1]) * .95); grain = np.sin(np.arctan2(P[:, 0], P[:, 1] - s.y0) * 15 + (s.noise(3.) - .5) * 6 + P[:, 2] * 2.); s.shade(bark, on * ss(-.1, .4, N[:, 1]) * ss(-.2, .5, grain) * .8); s.shade((.085, .075, .055), on * ss(.0, .5, N[:, 1]) * ss(.6, .95, -grain) * .8); s.mottle((.25, .29, .12), 5., .54, .66, .75, on * ss(.2, .7, N[:, 1])); s.shade((.055, .05, .04), s.isin("jaw", "head") * ss(.05, -.02, np.abs((P - s.P0) @ s.up / hy + .32)) * .5)
    for bn, t0, t1, w, u, dn, n in (("head", a + 1.02 * sn, .30 * hz, .60, -.30, -1, 13), ("jaw", a + .97 * sn, .35 * hz, .55, -.46, 1, 12)):                          # teeth outside the lips, no two the same
        for i in range(n): q = i / (n - 1); ww = (w + .12 * np.exp(-((q - .12) / .10) ** 2) - .06 * np.exp(-((q - .42) / .16) ** 2) + .30 * q ** 1.8) * hx; l = hy * (.62 if i in (1, 2, 6) else .34) * r.uniform(.75, 1.15); s.spike(H(lerp(t0, t1, q), u * hy, ww), s.up * dn + V3(.32, 0, .05), l * .20, l, bn, (.72, .65, .47), (.90, .86, .72), mirror=True)
    top = lambda x, z, bone=("body", "tail", "neck"): np.argmin(np.abs(P[:, 0] - x) + np.abs(P[:, 2] - z) + (N[:, 1] < .15) * 9 + ~s.isin(*bone) * 9)
    zz = np.linspace(.85 * s.bz, s.T[-2][2], 27)
    for i, z in enumerate(zz):                                                                                       # rows of scutes, torn like bark, running down into the tail's saw
        f = 1 - i / len(zz)
        for x in ((.16, .46, .76) if i < 14 else (.10,)):
            for sg in (1, -1): j = top(sg * x * s.bx * min(1, .35 + f), z + r.normal() * .008); w = r.uniform(.026, .045) * (1.25 if x < .2 else .9); s.tube([tuple(P[j] - N[j] * .015 + V3(0, 0, w * 1.4)) + (w * .55,), tuple(P[j] + N[j] * w * (.35 + .5 * (x < .2)) + V3(0, .3 * w, -w * .4)) + (w * .8,), tuple(P[j] + N[j] * w * (.55 + 1.1 * (x < .2)) + V3(0, .4 * w, -w * 2.1)) + (.003,)], s.dom[j], dark(bark, .4), mix(bark, (.36, .34, .20), r.random()), BARK, sides=5, n=5, flat=.55, ridge=.10)
    for q in range(5):                                                                                               # what has taken root
        j = top(r.uniform(-.5, .5) * s.bx, r.uniform(-.75, .65) * s.bz, ("body",)); o = P[j]
        for i in range(r.integers(4, 9)): l = r.uniform(.14, .42); v = V3(r.normal() * .25, 1, -.2 + r.normal() * .2); cc = mix((.24, .30, .10), (.50, .46, .22), r.random()); s.tube([tuple(o + V3(r.normal() * .02, -.01, r.normal() * .02)) + (.0065,), tuple(o + v * l * .55) + (.0060,), tuple(o + v * l + V3(v[0] * .08, -.05 * (i % 2), -.05)) + (.0008,)], "body", dark(cc, .3), cc, SKIN, sides=3, n=6, flat=.4, surf="hair")
    j = top(.30 * s.bx, -.15 * s.bz, ("body",)); o = P[j]; w_ = V3(.36, .31, .23); s.tube([tuple(o - V3(0, .03, 0)) + (.050,), tuple(o + V3(.05, .09, -.03)) + (.040,), tuple(o + V3(.12, .20, -.08)) + (.030,), tuple(o + V3(.13, .26, -.13)) + (.018,)], "body", dark(w_, .3), w_, BARK, sides=7, n=10, ridge=.14); s.tube([tuple(o + V3(.07, .13, -.04)) + (.020,), tuple(o + V3(.02, .22, -.02)) + (.012,), tuple(o + V3(-.01, .28, .02)) + (.003,)], "body", dark(w_, .3), w_, BARK, sides=6, n=6, ridge=.14)          # the broken branch that finishes the lie
    w = V3(.20, .25, .09); s.tufts(110, lambda P, N, bb: s.isin("body", "tail", "neck", "head") * ss(.25, .8, N[:, 1]) * ss(.5, .62, s.noise(5., 3)), .13, .012, w, light(w, .25), lift=.12, flow=lambda q, n: (n[0] * 1.4, -.7, -.4), kind=SKIN, seg=4)
    for i in range(7): t = r.uniform(.2, 1.) * sn; x = r.uniform(.3, .55) * hx * (1 if i % 2 else -1); o = H(a + t, -.62 * hy, x); l = r.uniform(.05, .16); s.tube([tuple(o) + (.012,), tuple(o + V3(r.normal() * .01, -l * .5, 0)) + (.012,), tuple(o + V3(r.normal() * .02, -l, 0)) + (.001,)], "jaw", w, light(w, .2), SKIN, sides=4, n=5, flat=.3)
    return s


def moon_otter(d):
    """Wears last night's moon on its chest and will not say where it found it."""
    s = Quad("moon_otter", d, squat=True, nod=-.16, neck_y=.35, neck_up=.60, neck_out=.80, stance=.78, claws=.25); r = s.rng; c, b = s.c["skin"], s.c["belly"]; hx, hy, hz, sn, H, R = s.hx, s.hy, s.hz, s.sn, s.H, s.R; a = .55 * hz
    s.trunk(hump=.05, tuck=.22, rump=1.05, chest=.84); s.add("body", L([(0, s.y0 + .30 * s.by, .30 * s.bz, .055, .060, .10), (0, s.y0 + .92 * s.by, -.18 * s.bz, .066, .070, .13), (0, s.y0 + .62 * s.by, -.70 * s.bz, .060, .060, .11)]), .07); s.neckline(1.12, 1.05, 1.10); s.limbs(1.10, low=dark(c, .25), claw=(.10, .08, .08), paw=1.25); s.use(c, FUR, 0, 0)
    s.add("head", L([R(-.85 * hz, -.05 * hy, 1.0 * hx, .88 * hy, .90 * hy), R(-.10 * hz, .08 * hy, 1.06 * hx, .84 * hy, .86 * hy), R(.45 * hz, -.02 * hy, .84 * hx, .66 * hy, .66 * hy), R(a + .5 * sn, -.16 * hy, .66 * hx, .46 * hy, .46 * hy), R(a + 1.0 * sn, -.22 * hy, .46 * hx, .34 * hy, .34 * hy)]), .022); s.use(mix(c, b, .8)); s.add("head", Ball(H(a + .62 * sn, -.34 * hy, .30 * hx), (.36 * hx, .34 * hy, .42 * hx), s.ang), .012)                                      # whisker pads
    s.add("jaw", L([R(-.05 * hz, -.72 * hy, .58 * hx, .24 * hy, .24 * hy), R(a + .3 * sn, -.72 * hy, .40 * hx, .17 * hy, .20 * hy), R(a + .85 * sn, -.66 * hy, .20 * hx, .11 * hy, .14 * hy)]), .012); s.mouth(.45 * hz, a + 1.7 * sn, -.58 * hy, 1.0 * hx, .005, .02 * hy)
    s.use((.045, .035, .04), CHITIN); s.add("head", L([R(a + .98 * sn, .06 * hy, .30 * hx, .12 * hy, .18 * hy), R(a + 1.22 * sn, -.04 * hy, .22 * hx, .13 * hy, .16 * hy)]), .006); s.use(c, FUR); s.eye_at(.48 * hz, .30 * hy, .56 * hx, .150 * hx, (.62, .30, .72), .0, "round"); s.ears(-.10 * hz, .52 * hy, .84 * hx, hy * .50, hx * .26, 1.2, .1); s.at_mouth = H(a + sn, -.4 * hy)
    s.tail(5, s.bx * .72, .12, .28); s.go(.0070, 8500); s.even(.06); P, N = s.P, s.N; fr = (s.code // 16 == FUR); u = (P - s.P0) @ s.up / hy; f = (P - s.P0) @ s.fd; ang = s.isin("head", "jaw", "neck", "body")
    s.shade((.26, .20, .175), ang * ss(.1, .8, N[:, 1]) * ss(.45, .6, s.noise(9.)) * .5); s.shade(b, fr * s.isin("head", "jaw") * ss(-.30, -.60, u) * .95); s.shade(mix(c, b, .55), fr * s.isin("neck", "body") * ss(-.2, -.75, N[:, 1]) * .8)
    back = fr * s.isin("body", "neck", "tail"); top = ss(.25, .75, N[:, 1])                                                    # a month of moons down its back: new at the neck, full on the arch, gone again at the tail
    for k in range(9): z = lerp(1.18, -1.30, k / 8) * s.bz; ph = 1 - abs(k - 4) / 4.4; rad = .036 + .020 * ph; dx, dz = P[:, 0], P[:, 2] - z; r1 = np.hypot(dx, dz); r2 = np.hypot(dx - (1 if k < 4 else -1) * rad * (.55 + 1.5 * ph), dz); s.shade((.93, .95, 1.0), back * top * ss(rad, rad * .86, r1) * (1. if k == 4 else ss(rad * .92, rad * 1.04, r2)))
    s.shade((.62, .68, .80), fr * s.isin("head") * ss(.0, .9, u) * ss(.6 * hx, .1 * hx, np.abs(P[:, 0])) * .45)
    s.C *= (1 + .55 * (ss(.80, .97, s.noise(26., 5)) * fr * ss(-.1, .5, N[:, 1])))[:, None]
    s.tufts(760, lambda P, N, bb: fr * s.isin("body", "neck", "tail"), .030, .0036, None, light(c, .22), lift=.16, jitter=.12, seg=3); s.tufts(130, lambda P, N, bb: fr * s.isin("neck", "head", "jaw") * ss(-.0, -.6, N[:, 1]), .032, .0052, None, light(b, .4), lift=.18, jitter=.2, seg=3); s.tufts(110, lambda P, N, bb: s.isin("tail3", "tail4") * 1., .045, .0062, dark(c, .2), light(c, .1), lift=.12)
    for i in range(8):                                                                                                # whiskers, a few long ones
        q = i / 7; at = H(a + (.50 + .35 * (i % 3) / 2) * sn, (-.24 - .16 * (i % 2)) * hy, (.50 - .10 * q) * hx); v = unit(V3(1, .22 - .55 * q, .10 - .5 * (i % 2))); l = r.uniform(.09, .13); s.tube([tuple(at) + (.0010,), tuple(at + v * l * .6) + (.0008,), tuple(at + v * l + V3(0, -.016, -.012)) + (.0002,)], "head", (.90, .92, .96), None, FUR, sides=3, n=4, mirror=True, surf="hair")
    mo = H(a + 1.28 * sn, -.80 * hy); G = []; I = []; q = 34; m = 22                          # the moon itself: a waxing one, with uneven seas, craters, and a side that keeps its secrets
    for j_ in range(m + 1): G += [V3(np.sin(np.pi * j_ / m) * np.cos(2 * np.pi * k / q), np.cos(np.pi * j_ / m), np.sin(np.pi * j_ / m) * np.sin(2 * np.pi * k / q)) for k in range(q)]
    for j_ in range(m): I += [t_ for k in range(q) for t_ in ([j_ * q + k, j_ * q + (k + 1) % q, (j_ + 1) * q + k], [j_ * q + (k + 1) % q, (j_ + 1) * q + (k + 1) % q, (j_ + 1) * q + k])]
    G = A(G); w = G + .16 * np.sin(G[:, [1, 2, 0]] * 5.3 + 1.7) + .09 * np.sin(G[:, [2, 0, 1]] * 11. + .4); sea = np.zeros(len(G))
    for d_, r_ in (((.35, .45, .80), .34), ((.62, .12, .75), .30), ((-.10, .62, .75), .22), ((-.45, .10, .88), .26), ((.75, .50, -.2), .40), ((-.80, -.2, .4), .30), ((.9, -.1, .3), .24)): sea = np.maximum(sea, ss(r_ * 1.25, r_ * .70, np.linalg.norm(w - unit(d_), axis=1)))
    tone = 1.0 - .46 * sea; hgt = -.012 * sea
    for d_, r_ in (((.22, -.62, .75), .17), ((-.35, -.35, .87), .10), ((.55, -.35, .75), .09), ((.05, .05, 1.), .07), ((-.2, .85, .45), .10), ((.95, -.3, -.1), .15), ((-.65, .55, .5), .12)): e_ = np.linalg.norm(G - unit(d_), axis=1) / r_; tone += .26 * np.exp(-((e_ - 1.) / .30) ** 2) - .30 * ss(.85, .4, e_); hgt += .030 * np.exp(-((e_ - 1.) / .3) ** 2) - .045 * ss(.9, .3, e_)
    lit = ss(-.34, .30, G @ unit((.62, .42, .55))); s.mesh(mo + G * (.056 * (1 + hgt))[:, None], G, I, "head", (1, 1, 1), surf="glow", cols=np.clip((V3(1.0, .97, .88) * tone[:, None]) * (.0 + lit)[:, None] + V3(.055, .075, .14) * (tone * (1 - lit))[:, None], 0, 1))
    s.meta["halo"] = ["head", float(mo[0]), float(mo[1]), -float(mo[2])]                  # and the moon itself, where it can be watched
    s.ball(H(.62 * hz, .33 * hy, .74 * hx), (.0035,) * 3, "head", (1, 1, 1), SLIME, seg=5, rings=4, mirror=True); return s


# ------------------------------------------------------------------------------- in the air
def plumage(s, k, at, S, dk, c, pale, tip, bar=.0, hand=(.50, .78), arm=(.40, .50), w=1., wild=0., flash=None):
    """Two feathered wings: three layers on the arm, three on the hand. flash: colour at the root of the long feathers."""
    r = s.rng; el = at + V3(.40, .06, .06) * S / 1.3; w3 = V3(.62, .02, .06) * S / 1.3; s.wings(at, el); up = V3(0, 1, .06); T = lambda p, a, b=None: tuple(p) + (a * k, (b or a) * k, (b or a) * k); j = lambda: 1 + r.normal() * wild
    s.use(c, FUR, 0, 0); s.add("wing_*", L([T(at - V3(.04, 0, 0) * k, .10, .075), T((at + el) / 2 + V3(0, .02, .03), .080, .050), T(el, .050, .038)]), .03); s.add("wing_*_tip", L([T(el, .048, .038), T(el + w3 * .55, .034, .028), T(el + w3 * .95, .014, .012)]), .02)
    for lay, (n, l0, l1, wd, y, cc) in enumerate(((10, arm[0], arm[1], .055, -.012, dk), (10, arm[0] * .6, arm[1] * .6, .048, .018, c), (10, arm[0] * .34, arm[1] * .34, .040, .040, pale))):
        for i in range(n): u = i / (n - 1); p = at + (el - at) * u + V3(0, y, -.02 + .015 * lay) * k; feather(s, p, (.10 + .22 * u + r.normal() * wild * .3, -.03, -1), up, (l0 + (l1 - l0) * u) * k * S / 1.3 * j(), wd * k * w, "wing_*", cc, tip if lay == 0 else light(cc, .1), bar=bar if lay < 2 else 0)
    for lay, (n, l0, l1, wd, y, cc) in enumerate(((11, hand[0], hand[1], .050, -.010, dk), (9, hand[0] * .56, hand[1] * .42, .042, .014, c), (8, .15, .16, .034, .030, pale))):
        for i in range(n):
            u = i / (n - 1); a = .30 + 1.12 * u ** 1.25; p = el + w3 * (u * .95) + V3(0, y, -.01) * k; ln = (l0 + (l1 - l0) * np.sin(u * 2.2)) * k * S / 1.3 * j(); dv = (np.sin(a), .02 + .06 * u, -np.cos(a)); feather(s, p, dv, up, ln, wd * k * w * (1 - .18 * u), "wing_*_tip", cc, tip if lay == 0 else light(cc, .1), bar=bar if lay < 2 else 0)
            if flash is not None and lay == 0 and i > 2:                                       # the white patch a skua shows when it means you
                for sg in (1, -1): feather(s, p + V3(0, .012 * sg + y, 0) * k, dv, V3(0, sg, 0), ln * .58, wd * k * 1.25, "wing_*_tip", flash, flash)
    return el


def shingle(s, n, where, ln, w, col=None, tip=None, lift=.1, flow=(0, -.12, -1)):
    """Small feathers laid over the body like roof tiles."""
    r = s.rng; q = np.clip(where(s.P, s.N), 0, 1); q = q / q.sum()
    for i in r.choice(len(q), n, p=q): nn = s.N[i]; dd = V3(*flow) + r.normal(size=3) * .14; dd = unit(dd - nn * (dd @ nn)); cc = (s.C[i] if col is None else A(col)) * r.uniform(.85, 1.1); feather(s, s.P[i] - nn * .004, dd + nn * lift, nn, ln * r.uniform(.8, 1.2), w, s.dom[i], np.clip(cc, 0, 1), np.clip(cc * .72 if tip is None else A(tip), 0, 1), mirror=False)


def talons(s, k, t, col, claw, web=None, feathered=None, big=1.):
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("talon_" + sd, "body", t * [sg, 1, 1])
    f = t + V3(.02, -.17, -.02) * k; T = lambda p, a: tuple(p) + (a * k,) * 3; s.use(feathered if feathered is not None else col, FUR if feathered is not None else SCALE, 0, 1); s.add("talon_*", L([T(t + V3(0, .06, .01) * k, .078), T(t + V3(.01, -.07, 0) * k, .058), T(f + V3(0, .02, 0) * k, .042 if feathered is not None else .022), T(f + V3(0, -.07, .03) * k, .038 if feathered is not None else .020)]), .02); s.use(col, SCALE, 0, 1); g = f + V3(0, -.09, .03) * k; E_ = []
    for x, z in ((-.060, .10), (.0, .125), (.060, .10), (.0, -.075)):
        e = g + V3(x, -.030, z) * k * big; E_.append(e); q_ = lambda u, y=0.: lerp(g, e, u) + V3(0, y * big, 0) * k; r_ = lambda p, a_: T(p, a_ * big)
        s.add("talon_*", L([r_(g, .021), r_(q_(.22, .008), .0165), r_(q_(.42, .016), .0215), r_(q_(.60, .012), .0155), r_(q_(.80, .010), .0195), r_(e, .0145)]), .006)
        for u in (.42, .80): s.add("talon_*", Ball(q_(u, -.006), A([.019, .013, .019]) * k * big), .006)         # pads under the joints
        s.talon(e, (x * 2, -.25, np.sign(z)), (0, -1, -.2 * np.sign(z)), .0135 * k * big, (.045 if web is not None else .105) * k * big, "talon_*", claw, col)
    if web is not None: s.sheet([[g, g, g], [lerp(g, e, .5) for e in E_[:3]], [lerp(g, e, .95) for e in E_[:3]]], "talon_*", web, mirror=True)


def whiteout_owl(d):
    """The snow that is falling the wrong way."""
    s = Fly("whiteout_owl", d); k = s.B_[0] / .24; r = s.rng; c, b, dk = s.c["skin"], s.c["belly"], s.c["detail"]; q = lambda x, y, z, w, u=None, dn=None: (x * k, y * k, z * k, w * k, (u or w) * k, (dn or u or w) * k)
    s.use(c, FUR); s.add("body", L([q(0, .02, -.46, .09, .06), q(0, .02, -.30, .17, .14), q(0, .0, -.05, .245, .22, .24), q(0, .03, .18, .245, .22, .25), q(0, .09, .32, .19, .18, .20)]), .04)
    nb = V3(0, .12, .28) * k; P0 = V3(0, .23, .44) * k; s.pivot("neck", "body", nb); s.pivot("head", "neck", P0); s.add("neck", L([tuple(nb - V3(0, .02, .05) * k) + (.20 * k,) * 3, tuple(P0 + V3(0, -.02, -.02) * k) + (.185 * k,) * 3]), .04); H = lambda x, y, z: P0 + V3(x, y, z) * k
    s.add("head", Ball(H(0, .02, .02), (.205 * k, .185 * k, .180 * k)), .03); s.add("head", Ball(H(.078, -.005, .165), (.098 * k, .110 * k, .060 * k)), .012, cut=True)          # two shallow bowls to catch a heartbeat with
    s.add("head", L([tuple(H(0, .12, .150)) + (.020 * k, .03 * k, .03 * k), tuple(H(0, .02, .185)) + (.022 * k, .03 * k, .03 * k), tuple(H(0, -.05, .175)) + (.028 * k, .03 * k, .03 * k)]), .02); s.pivot("jaw", "head", H(0, -.045, .10)); s.use(dk, HORN); s.add("jaw", L([tuple(H(0, -.070, .13)) + (.018 * k,) * 3, tuple(H(0, -.090, .175)) + (.008 * k,) * 3]), .006); s.at_mouth = H(0, -.05, .20)
    s.tube([tuple(H(0, .005, .165)) + (.026 * k,), tuple(H(0, -.030, .215)) + (.022 * k,), tuple(H(0, -.080, .218)) + (.012 * k,), tuple(H(0, -.112, .200)) + (.0015,)], "head", (.10, .09, .09), (.05, .045, .045), HORN, sides=8, n=9)
    s.eye(H(.074, .010, .128), .040 * k, (.40, .02, 1.), pupil="round"); s.use(c, FUR); at = V3(.19, .10, .14) * k; plumage(s, k, at, s.span, mix(c, dk, .16), c, light(c, .4), mix(c, dk, .30), bar=.16, hand=(.52, .70), arm=(.46, .54), w=1.45); s.pivot("tail0", "body", V3(0, .02, -.42) * k)
    for i in range(9): a = (i - 4) * .16; feather(s, V3(np.sin(a) * .08, .03 - abs(i - 4) * .004, -.38) * k, (np.sin(a), -.05, -np.cos(a)), (0, 1, .06), (.34 - .012 * abs(i - 4)) * k, .066 * k, "tail0", c, mix(c, dk, .3), mirror=False, bar=.2)
    talons(s, k, V3(.11, -.16, .06) * k, (.30, .27, .25), (.06, .055, .06), feathered=light(c, .3), big=1.15); s.go(.0100 * k, 5200, ext=(1.3 * k * max(s.span / 1.3 / k, 1), -.56 * k, .62 * k, -.62 * k, 1.0 * k)); P, N = s.P, s.N; hd = s.isin("head"); x, y, z = np.abs(P[:, 0]) / k, (P[:, 1] - P0[1]) / k, (P[:, 2] - P0[2]) / k
    dist = np.hypot(x - .078, y + .005); s.shade((.30, .29, .32), hd * (z > .03) * ss(.052, .030, dist) * .95); s.shade((.17, .155, .16), hd * (z > -.02) * ss(.018, .0, np.abs(dist - .108)) * ss(.03, .06, z + .06) * .85); s.shade((.17, .155, .16), hd * (z > .05) * ss(.014, .004, x) * ss(.02, .05, y) * .7)
    for sg in (1, -1):                                                                                                # the disc: feathers combed outward from each eye
        for i in range(34): a = 6.283 * i / 34; dv = V3(np.cos(a), np.sin(a), .38); o = H(sg * (.076 + .040 * np.cos(a)), .004 + .040 * np.sin(a), .146); feather(s, o, dv, V3(-np.cos(a) * .35, -np.sin(a) * .35, 1), .062 * k * r.uniform(.9, 1.1), .0105 * k, "head", light(c, .5), mix(c, dk, .25) if i % 2 else c, mirror=False)
    front = lambda P: ss(P0[2] + .09 * k, P0[2] + .02 * k, P[:, 2]); shingle(s, 430, lambda P, N: s.isin("body") * 1. + s.isin("neck") * .9, .115 * k, .040 * k, None, light(c, .5)); shingle(s, 240, lambda P, N: s.isin("head") * front(P), .070 * k, .024 * k, None, light(c, .5), .16, (0, -.2, -1)); shingle(s, 200, lambda P, N: s.isin("wing") * ss(.65, .3, np.abs(N[:, 2])), .14 * k, .040 * k, None, light(c, .4), .0)
    s.tufts(210, lambda P, N, bb: s.isin("talon") * (P[:, 1] > -.44 * k) * 1., .06 * k, .010 * k, None, (.95, .95, .96), lift=.25, flow=lambda p, n: (0, -1, -.1))
    for i in r.choice(np.where(s.isin("body", "wing", "head") & (N[:, 1] > .1) & (P[:, 2] < P0[2] + .02 * k))[0], 120): feather(s, P[i] + N[i] * .012 * k, unit(V3(0, -.1, -1) - N[i] * (V3(0, -.1, -1) @ N[i])), N[i], .045 * k, .022 * k, s.dom[i], mix(c, dk, .55), mix(c, dk, .75), mirror=False)              # scorched flecks on the back
    return s


def storm_skua(d):
    """Thief of the headlands. It does not hunt, it collects."""
    s = Fly("storm_skua", d); k = s.B_[0] / .24; r = s.rng; c, b, dk = s.c["skin"], s.c["belly"], s.c["detail"]; q = lambda x, y, z, w, u=None, dn=None: (x * k, y * k, z * k, w * k, (u or w) * k, (dn or u or w) * k)
    s.use(c, FUR); s.add("body", L([q(0, .04, -.46, .09, .07), q(0, .02, -.30, .20, .15, .17), q(0, -.01, -.05, .265, .205, .27), q(0, .01, .19, .265, .205, .29), q(0, .07, .36, .20, .17, .22)]), .04); nb = V3(0, .09, .36) * k; P0 = V3(0, .175, .505) * k; s.pivot("neck", "body", nb); s.pivot("head", "neck", P0); s.add("neck", L([tuple(nb - V3(0, .02, .06) * k) + (.185 * k,) * 3, tuple(P0) + (.140 * k,) * 3]), .04); H = lambda x, y, z: P0 + V3(x, y, z) * k; R = lambda y, z, w, u, dn=None, x=0.: tuple(H(x, y, z)) + (w * k, u * k, (dn or u) * k)
    s.add("head", L([R(.0, -.06, .130, .116), R(.022, .04, .134, .114), R(.005, .13, .080, .068), R(-.005, .17, .050, .048)]), .02); s.add("head", L([R(.072, .02, .03, .018, x=.062), R(.066, .10, .03, .018, x=.076), R(.045, .15, .018, .012, x=.045)]), .014); s.use(dk, HORN); s.add("head", L([R(.004, .15, .043, .043, .026), R(.006, .24, .036, .038, .022), R(-.008, .31, .030, .036, .02), R(-.070, .345, .009, .016)]), .010); s.add("head", L([R(.030, .16, .034, .020), R(.030, .25, .028, .018)]), .008); s.use(dk * .3, SKIN); s.add("head", Ball(H(.022, .022, .262), (.010 * k, .008 * k, .018 * k)), .003, cut=True)
    s.pivot("jaw", "head", H(0, -.03, .10)); s.use(dk, HORN); s.add("jaw", L([R(-.040, .13, .038, .016), R(-.044, .23, .028, .014), R(-.050, .30, .010, .008)]), .008); s.use((.32, .09, .08), SKIN); s.add("head", L([R(-.022, .10, .06, .004), R(-.026, .22, .06, .004), R(-.034, .36, .06, .004)]), .003, cut=True); s.eye(H(.086, .038, .095), .024 * k, (.9, .1, .4), pupil="round"); s.at_mouth = H(0, -.03, .33)
    at = V3(.17, .09, .20) * k; plumage(s, k, at, s.span, dark(c, .35), c, light(c, .15), dark(c, .55), hand=(.40, .74), arm=(.32, .34), w=1.15, wild=.05, flash=V3(.80, .78, .73)); s.pivot("tail0", "body", V3(0, .03, -.48) * k)
    for i in range(9): a = (i - 4) * .10; feather(s, V3(np.sin(a) * .07, .035 - abs(i - 4) * .004, -.46) * k, (np.sin(a), -.04, -np.cos(a)), (0, 1, .06), (.235 if i == 4 else .200 - .012 * abs(i - 4)) * k, .062 * k, "tail0", dark(c, .3), dark(c, .5), mirror=False)
    talons(s, k, V3(.085, -.14, -.06) * k, (.085, .08, .085), (.05, .045, .05), web=(.10, .09, .095)); s.go(.0095 * k, 5200, ext=(1.25 * k * max(s.span / 1.3 / k, 1), -.48 * k, .46 * k, -.64 * k, 1.0 * k)); P, N = s.P, s.N; hn = s.isin("head", "neck") * (s.code // 16 == FUR)
    s.shade(b, s.isin("body") * ss(-.1, -.7, N[:, 1]) * .6); s.shade((.62, .50, .33), hn * ss(.42, .56, s.noise(16.)) * .55); s.shade((.085, .07, .065), hn * ss(P0[1] + .035 * k, P0[1] + .075 * k, P[:, 1]) * s.isin("head") * .9); s.shade((.82, .79, .73), s.isin("body", "wing") * ss(.60, .70, s.noise(12., 3)) * ss(0, .5, N[:, 1]) * .5)
    shingle(s, 380, lambda P, N: s.isin("body") * 1. + s.isin("neck") * .5, .11 * k, .032 * k, None, (.52, .43, .32), .12); shingle(s, 210, lambda P, N: s.isin("wing") * ss(.65, .3, np.abs(N[:, 2])), .13 * k, .034 * k, None, None, .0); shingle(s, 90, lambda P, N: s.isin("neck") * ss(-.4, .3, N[:, 1]), .12 * k, .014 * k, (.66, .52, .32), (.80, .68, .44), .30)            # gold hackles, raised when it steals
    s.tube([tuple(H(.012, -.052, .20)) + (.006 * k,), tuple(H(.05, -.11, .20)) + (.006 * k,), tuple(H(.03, -.19, .19)) + (.005 * k,), tuple(H(-.03, -.25, .21)) + (.005 * k,)], "jaw", (.55, .47, .33), None, SKIN, sides=4, n=9); m = H(-.03, -.285, .21)
    s.tube([tuple(m + V3(np.cos(a) * .026, np.sin(a) * .034, 0) * k) + (.0055 * k,) for a in np.linspace(0, 6.283, 11)], "jaw", (.66, .50, .20), None, METAL, sides=5, n=16); s.ball(m + V3(0, -.036, 0) * k, (.013 * k,) * 3, "jaw", (.16, .36, .38), SLIME, seg=7, rings=5)       # somebody's ring on a cord
    return s


def cloud_ray(d):
    """It swims where the land ends. From above it is only another cloud; from below it carries the evening stars."""
    s = Fly("cloud_ray", d); k = s.B_[0] / .5; r = s.rng; c, b, dk, g = s.c["skin"], s.c["belly"], s.c["detail"], s.c["glow"]; S = s.span; q = lambda y, z, w, u, dn=None, x=0.: (x * k, y * k, z * k, w * k, u * k, (dn or u) * k)
    s.use(c, SKIN); s.add("body", L([q(.0, -.95, .07, .07), q(.03, -.60, .26, .16, .12), q(.06, -.10, .52, .27, .20), q(.05, .40, .54, .24, .19), q(.02, .78, .38, .14, .13), q(.01, .92, .28, .07, .08)]), .05); s.add("body", L([q(.28, .10, .10, .07), q(.20, -.45, .06, .06), q(.08, -.85, .03, .03)]), .06)
    hp = V3(0, .02, .70) * k; s.pivot("neck", "body", hp); s.pivot("head", "neck", hp); s.pivot("jaw", "head", hp + V3(0, -.05, .1) * k); s.use((.10, .10, .14), SKIN); s.add("body", Ball(V3(0, -.015, .97) * k, (.25 * k, .045 * k, .16 * k)), .03, cut=True)
    s.tube([(.27 * k, .02 * k, .72 * k, .085 * k), (.33 * k, .0, .98 * k, .075 * k), (.27 * k, -.05 * k, 1.20 * k, .055 * k), (.17 * k, -.06 * k, 1.30 * k, .018 * k)], "head", dark(c, .1), dk, SKIN, sides=8, n=14, flat=.38, up=(1, .4, 0), mirror=True); s.at_mouth = V3(0, 0, 1.0) * k
    s.use(c, SKIN); s.add("body", Ball(V3(.40, .05, .62) * k, (.075 * k, .075 * k, .10 * k)), .03); s.eye(V3(.445, .055, .66) * k, .038 * k, (1, .1, .35), "body", pupil="bar"); at, el = V3(.34, .03, .08) * k, V3(.34 * k + S * .46, .05 * k, .02 * k); s.wings(at, el); s.go(.017 * k, 5000, ext=(.7 * k, -.25 * k, .40 * k, -1.05 * k, 1.1 * k)); P, N = s.P, s.N
    s.shade(b, ss(.05, -.35, N[:, 1])); s.mottle((.52, .56, .66), 2.2, .46, .62, .7, ss(0, .4, N[:, 1])); s.mottle((.86, .88, .93), 3.4, .56, .68, .7, ss(0, .4, N[:, 1]), 3)
    lead = lambda u: .62 * k * (1 - u) ** .75 - .10 * k * np.sin(np.pi * u) - u ** 2 * .42 * k; trail = lambda u: -.62 * k * (1 - u) ** .55 - u ** 1.6 * .55 * k + .16 * k * np.sin(np.pi * u) ** 2; X0 = .30 * k; XW = S - .30 * k
    def wing(u0, u1, bone, top, n=9, m=15):
        G, C = [], []
        for u in np.linspace(u0, u1, n):
            row = []
            for v in np.linspace(0, 1, m):
                z = lerp(lead(u), trail(u), v); th = .20 * k * (1 - u) ** 1.1 * np.sin(np.pi * min(v * .92 + .04, 1)) ** .6 + .004; frill = .035 * k * np.sin(u * 46) * ss(.80, 1., v) * (1 - u); row.append(V3(X0 + XW * u, .03 * k + .06 * k * u ** 2 + (th if top else -th * .7) + frill, z)); e = (np.sin(u * 9 + v * 4 + 2 * np.sin(v * 7)) * .5 + .5) * (np.sin(u * 23 - v * 9) * .5 + .5)
                cc = mix(c, (.50, .55, .66), e) if top else b; cc = mix(cc, (.92, .94, .97), ss(.55, .8, e) * .6) if top else cc; cc = mix(cc, dk, ss(.10, .0, v) * .6 + ss(.90, 1., u) * .8 + ss(.92, 1., v) * .5); C.append(cc)
            G.append(row)
        s.sheet(G, bone, c, cols=np.clip(A(C), 0, 1), mirror=True)
    um = (el[0] - X0) / XW
    for top in (True, False): wing(0., um + .02, "wing_*", top); wing(um - .01, 1., "wing_*_tip", top)
    for i in range(70):                                                                                             # lights along the belly and under the wings, in lines like stars being joined up
        u = r.random() ** .8; v = [.22, .45, .70][i % 3] + r.normal() * .03; x = X0 + XW * u; z = lerp(lead(u), trail(u), v); w = r.uniform(.006, .017) * k * (1 - .5 * u); th = .20 * k * (1 - u) ** 1.1 * np.sin(np.pi * v) ** .6; s.ball(V3(x, .03 * k + .06 * k * u * u - th * .7 - .008 * k, z), (w, w * .5, w * 1.3), "wing_*" if u < um else "wing_*_tip", (1, 1, 1), surf="glow", seg=6, rings=4, mirror=True)
    for i in range(26): a = i / 25; s.ball(V3((.10 + .22 * np.sin(np.pi * a)) * k, (-.155 - .035 * np.sin(np.pi * a)) * k, lerp(.55, -.7, a) * k), (.010 * k, .006 * k, .013 * k), "body", (1, 1, 1), surf="glow", seg=6, rings=4, mirror=True)
    p = V3(0, .0, -.92) * k; par = "body"; seg_ = .52 * k
    for i in range(5):
        s.pivot("tail%d" % i, par, p); par = "tail%d" % i; e = p + V3(0, 0, -seg_); w0, w1 = .075 * k * (1 - i / 5.3), .075 * k * (1 - (i + 1) / 5.3); s.tube([tuple(p + V3(0, 0, .03 * k)) + (w0,), tuple(e) + (w1,)], par, mix(c, dk, i / 5), mix(c, dk, (i + 1) / 5), SKIN, sides=7, n=5)
        if i == 4: s.sheet([[e + V3(0, y * .16 * k * f, -z_ * .30 * k) for y in np.linspace(-1, 1, 5)] for z_, f in ((-.6, .1), (-.1, .6), (.35, 1.), (.7, .75), (1., .15))], par, dk, cols=[mix(dk, c, .5 * (j % 2)) for j in range(25)])
        p = e
    for i in range(18):                                                                                             # rags of cloud it has torn loose and drags along
        u = r.uniform(.05, .92); o = V3(X0 + XW * u, .03 * k + .06 * k * u * u, trail(u) + .03 * k); l = r.uniform(.3, .8) * k; sw = r.normal() * .12; w = r.uniform(.03, .07) * k; s.sheet([[o + V3(x_ * w * (1 - t) + sw * t * k, -.05 * t * k + .03 * k * np.sin(t * 7 + i), -l * t) for x_ in (-1, 0, 1)] for t in np.linspace(0, 1, 6)], ("wing_*" if u < um else "wing_*_tip").replace("*", "*" if i % 2 else "r"), (.90, .92, .96), cols=[mix((.93, .94, .97), (.70, .75, .84), t) for t in np.linspace(0, 1, 6) for _ in range(3)], mirror=bool(i % 2))
    return s


# ------------------------------------------------------------------------------- many legs
def plank(s, a, b, w, up_, bone, col, th=.022, n=5, warp=.02, broken=0.):
    """A real board between two points: bowed, chipped, its end splintered."""
    r = s.rng; a, b = A(a), A(b); d = unit(b - a); x = unit(np.cross(d, unit(up_))); y = np.cross(x, d); ln = np.linalg.norm(b - a); cc = A(col) * r.uniform(.75, 1.2)
    s.box((a + b) / 2, (w / 2, th / 2, ln / 2 * (1 - .06 * broken)), bone, cc, BARK, A([x, y, d]), chip=.05)
    if broken:
        for i in range(5): s.spike(b - d * ln * .06 + x * (i - 2) * w * .21, d + x * r.normal() * .15, w * .13, r.uniform(.05, .22) * broken, bone, cc, light(cc, .3), kind=BARK, sides=4, n=3, flat=.5)


def wreckback(d):
    """It outgrew every shell on the shore. Then a ship came in."""
    s = Bug("wreckback", d); th = s.th; O = s.O; r = s.rng; c, j = s.c["skin"], s.c["detail"]; wd, wl = V3(.235, .185, .135), V3(.40, .355, .285); iron = V3(.19, .125, .095); s.use(c, CHITIN); s.pivot("head", "body", O + [0, .02, .80 * th]); s.pivot("abdomen", "body", O + [0, .10, -.55 * th])
    s.add("body", L([tuple(O + [0, .06, -.80 * th]) + (.62 * th, .42 * th, .34 * th), tuple(O + [0, .04, -.10 * th]) + (.78 * th, .46 * th, .42 * th), tuple(O + [0, .02, .50 * th]) + (.70 * th, .40 * th, .38 * th), tuple(O + [0, .0, .86 * th]) + (.46 * th, .22 * th, .26 * th)]), .03); h = O + [0, .05, .86 * th]
    for u in (.0, .32): s.add("body", Chain([(np.sin(q) * .74 * th, O[1] + np.cos(q) * .46 * th + .03, (u + .10 * np.cos(q)) * th, .018) for q in np.linspace(-1.7, 1.7, 11)]), .02, cut=True)
    s.use(j); s.add("head", L([tuple(h + V3(0, -.12, 0) * th) + (.36 * th, .18 * th, .24 * th), tuple(h + V3(0, -.16, .18) * th) + (.26 * th, .12 * th, .18 * th)]), .02)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("fang_" + sd, "head", h + [sg * .12 * th, -.12 * th, .18 * th])
    s.add("fang_*", L([tuple(h + V3(.13, -.05, .16) * th) + (.10 * th, .09 * th, .09 * th), tuple(h + V3(.12, -.34, .24) * th) + (.08 * th, .07 * th, .07 * th), tuple(h + V3(.05, -.52, .20) * th) + (.02 * th,) * 3]), .008); s.use(c)
    s.tube([tuple(h + V3(.16, .06, .02) * th) + (.060 * th,), tuple(h + V3(.24, .42, .16) * th) + (.05 * th,), tuple(h + V3(.27, .70, .22) * th) + (.062 * th,)], "head", c, j, CHITIN, sides=7, n=7, mirror=True); s.eye(h + V3(.27, .82, .24) * th, .115 * th, (.25, .25, 1), pupil="bar")
    for x, l, w in ((.10, 1.3, .026), (.18, .7, .020)): s.tube([tuple(h + V3(x, .02, .1) * th) + (w * th,), tuple(h + V3(x * 3.0, .40, .6) * th) + (w * .7 * th,), tuple(h + V3(x * 7., .15, .5 + l) * th) + (.002,)], "head", (.52, .22, .13), (.72, .42, .24), CHITIN, sides=5, n=9, mirror=True)
    s.at_mouth = h + [0, -.05, .25 * th]; pincer(s, V3(.62 * th, -.04, .72 * th), .40, .24, .86, light(j, .55)); s.legs_(z=(.45, -.35), fan=(.55, -.55), lift=.72, thick=1.15, spines=4, x=.72); s.go(.0118, 7500, -1.2, 1.2, 1.9); P, N = s.P, s.N; s.code = np.where(s.code // 16 == CHITIN, s.code + (STONE - CHITIN) * 16, s.code)
    s.shade((.62, .30, .15), ss(.1, .9, N[:, 1]) * ss(.42, .62, s.noise(5.)) * .7); s.mottle((.20, .085, .06), 9., .54, .66, .75, 1., 3); s.shade((.74, .55, .38), s.isin("leg") * ss(.72, .93, np.sin(P[:, 1] * 21 + P[:, 0] * 5)) * .7); s.shade((.80, .66, .50), ss(-.2, -.8, N[:, 1]) * s.isin("body", "head", "pincer", "finger") * .7); s.shade((.10, .12, .11), ss(.20, .02, P[:, 1]) * .5); s.shade((.60, .57, .50), ss(.25, .8, N[:, 1]) * ss(.50, .66, s.noise(11., 6)) * .75); s.shade((.17, .19, .12), ss(.52, .64, s.noise(6., 8)) * s.isin("body", "leg") * .6)
    s.regrow(["pincer_r", "finger_r"], s.pivots["pincer_r"][1], 1.50, (.43, .235, .165), .45); s.regrow(["pincer_l", "finger_l"], s.pivots["pincer_l"][1], .78)
    # the bow of a ship, keel to the sky behind it, tilted like a hat: ribs, strakes, stem, figurehead, bowsprit
    ax, up_ = unit(V3(-.10, .80, -.60)), unit(V3(.05, .60, .80)); sx = unit(np.cross(up_, ax)); o = O + V3(0, .10, -.42) * th; L_, W_ = 2.75 * th, .98 * th; Q = lambda t, a, k=1.: o + ax * L_ * t + (sx * np.sin(a) * (1 - .10 * np.cos(a)) + up_ * -np.cos(a) * .92) * W_ * k * (1 - max(t, 0) ** 1.9) ** .62 + up_ * (-.34 * t * t) * th
    gone = {(2, 3), (3, 3), (2, 4), (6, 1), (9, 2), (10, 2)}; ns = 13
    for i in range(ns):
        a0 = lerp(-2.25, 2.25, i / (ns - 1))
        for m, (t0, t1) in enumerate(((-.16, .10), (.08, .34), (.32, .56), (.54, .76), (.74, .95))):
            if (i, m) in gone: continue
            a, e = Q(t0 + r.normal() * .008, a0), Q(t1, a0 * lerp(1, .92, t1)); nn = unit((a + e) / 2 - (o + ax * L_ * (t0 + t1) / 2)); w = 4.5 / ns * W_ * 1.18 * (1 - max((t0 + t1) / 2, 0) ** 1.9) ** .62 + .012; cc = mix(wd, (.34, .33, .30), r.random() * .7); cc = mix(cc, (.20, .24, .13), .55 * (r.random() < .25)); cc = V3(.36, .115, .085) * r.uniform(.8, 1.1) if i in (3, 9) and r.random() < .75 else cc; plank(s, a, e, w, nn, "abdomen", cc, .030, broken=.9 if (i, m + 1) in gone or (m == 0 and r.random() < .5) else 0.)
            if m in (1, 3): [s.ball(lerp(a, e, q) + nn * .018, (.0095,) * 3, "abdomen", iron, METAL, seg=5, rings=3) for q in (.12, .88)]
    for t in (.02, .24, .46, .66): s.tube([tuple(Q(t, a, .90)) + (.030,) for a in np.linspace(-2.4, 2.4, 13)], "abdomen", dark(wd, .45), dark(wd, .3), BARK, sides=5, n=25)                       # ribs, seen through the holes
    s.tube([tuple(Q(t, 0, 1.03)) + (.050 - .016 * t,) for t in np.linspace(-.12, .985, 9)], "abdomen", dark(wd, .3), dark(wd, .15), BARK, sides=6, n=24, flat=1.4, up=tuple(up_), ridge=.06); tp = Q(.985, 0, 1.); s.tube([tuple(tp - ax * .06) + (.055,), tuple(tp + ax * .10 + up_ * .02) + (.050,), tuple(tp + ax * .40 + up_ * .16) + (.030,), tuple(tp + ax * .56 + up_ * .20) + (.026,)], "abdomen", dark(wd, .1), wl, BARK, sides=7, n=12, ridge=.06)                         # the bowsprit, snapped
    for i in range(6): s.spike(tp + ax * .55 + up_ * .20 + r.normal(size=3) * .012, ax + r.normal(size=3) * .22, .012, r.uniform(.05, .15), "abdomen", wl, light(wl, .3), kind=BARK, sides=4, n=3)
    fg = tp - up_ * .13 - ax * .10; pw = V3(.60, .55, .46); s.ball(fg, (.085, .12, .075), "abdomen", pw, BARK, seg=12, rings=9, basis=A([sx, ax, up_])); s.ball(fg + ax * .155 - up_ * .025, (.052, .062, .055), "abdomen", light(pw, .15), BARK, seg=12, rings=9, basis=A([sx, ax, up_]))                    # a wooden lady, worn smooth, still looking ahead
    for sg in (1, -1): s.tube([tuple(fg + ax * .07 + sx * sg * .07) + (.026,), tuple(fg + ax * .0 + sx * sg * .11 - up_ * .05) + (.022,), tuple(fg - ax * .05 + sx * sg * .03 - up_ * .09) + (.018,)], "abdomen", pw, None, BARK, sides=6, n=7)
    for i in range(9): a = lerp(-1.9, 1.9, i / 8); s.tube([tuple(fg + ax * .19 + sx * np.sin(a) * .035) + (.018,), tuple(fg + ax * .13 + sx * np.sin(a) * .062 + up_ * .035) + (.017,), tuple(fg - ax * .02 + sx * np.sin(a) * .085 + up_ * .05) + (.006,)], "abdomen", (.52, .36, .16), (.62, .46, .24), BARK, sides=5, n=6)
    ch = [Q(.34, -1.65, 1.06), Q(.20, -1.9, 1.10) - V3(0, .04, 0), Q(-.05, -1.95, 1.25) - V3(0, .12, 0)]; chain(s, [lerp(ch[0], ch[1], .0), ch[1], ch[2], ch[2] - V3(.02, .22, 0)], "abdomen", iron, .034, .010); an = ch[2] - V3(.02, .26, 0); s.tube([tuple(an) + (.017,), tuple(an - V3(0, .34, 0)) + (.020,)], "abdomen", iron, None, METAL, sides=6, n=4); s.tube([tuple(an + V3(0, -.24, -.17)) + (.004,), tuple(an + V3(0, -.33, -.10)) + (.020,), tuple(an + V3(0, -.36, 0)) + (.022,), tuple(an + V3(0, -.33, .10)) + (.020,), tuple(an + V3(0, -.24, .17)) + (.004,)], "abdomen", iron, None, METAL, sides=6, n=14); s.tube([tuple(an + V3(-.10, -.03, 0)) + (.012,), tuple(an + V3(.10, -.03, 0)) + (.012,)], "abdomen", iron, None, METAL, sides=5, n=3)          # the anchor never let go
    for i in range(7):                                                                                              # torn rigging and weed
        a = r.uniform(-2.1, 2.1); p = Q(r.uniform(-.05, .5), a, 1.04); l = r.uniform(.25, .75); rope = i < 3; cc = (.50, .42, .29) if rope else mix((.16, .20, .08), (.30, .20, .08), r.random()); [s.tube([tuple(p + V3(u * .03, .02, 0)) + (.010 if rope else .020,), tuple(p + V3(u * .05 + r.normal() * .03, -l * .5, -.02)) + (.010 if rope else .022,), tuple(p + V3(u * .06 + r.normal() * .05, -l * r.uniform(.7, 1), 0)) + (.008 if rope else .002,)], "abdomen", dark(cc, .25), cc, SKIN, sides=4, n=7, flat=1. if rope else .22, up=(0, 0, 1)) for u in ((0,) if rope else (-1, 0, 1))]
    for i in range(46): a = r.normal() * 1.1; t = abs(r.normal()) * .28; p, w = Q(t, a, 1.03), r.uniform(.016, .036); nn = unit(p - (o + ax * L_ * t)); s.tube([tuple(p - nn * .01) + (w,), tuple(p + nn * w * 1.3) + (w * .55,), tuple(p + nn * w * 1.2) + (w * .28,)], "abdomen", (.55, .53, .47), (.80, .77, .70), STONE, sides=7, n=4, ridge=.12)
    ln = Q(.12, 2.15, 1.16); s.ball(ln, (.045, .06, .045), "abdomen", (1, 1, 1), surf="glow", seg=8, rings=6); [s.tube([tuple(ln + V3(np.cos(a) * w, y, np.sin(a) * w)) + (.009,) for a in np.linspace(0, 6.283, 9)], "abdomen", (.42, .31, .14), None, METAL, sides=5, n=12) for y, w in ((.065, .042), (-.065, .050))]; [s.tube([tuple(ln + V3(np.cos(a) * .046, .065, np.sin(a) * .046)) + (.006,), tuple(ln + V3(np.cos(a) * .050, -.065, np.sin(a) * .050)) + (.006,)], "abdomen", (.42, .31, .14), None, METAL, sides=4, n=3) for a in (.4, 1.97, 3.54, 5.1)]; s.tube([tuple(ln + V3(0, .07, 0)) + (.006,), tuple(ln + V3(0, .17, 0)) + (.006,)], "abdomen", iron, None, METAL, sides=4, n=3)                              # the port lamp, still lit
    return s


def sunjar_scarab(d):
    """Drinks the noon and keeps it for the night. The jar on its back is never quite shut."""
    s = Bug("sunjar_scarab", d); th = s.th; O = s.O; r = s.rng; c, b, j, g = s.c["skin"], s.c["belly"], s.c["detail"], s.c["glow"]; gold = V3(.62, .44, .17); X, Y, Z = s.ab; s.use(c, CHITIN); ht = .37; s.pivot("head", "body", O + [0, .02, .46]); s.pivot("abdomen", "body", O + [0, .06, .10]); ap = O + V3(0, .09, -.30)
    s.add("body", L([tuple(O + [0, .02, -.55 * th]) + (.86 * th, .56 * th, .42 * th), tuple(O + [0, .06, .0]) + (1.02 * th, .50 * th, .44 * th), tuple(O + [0, .03, .75 * th]) + (.90 * th, .40 * th, .38 * th)]), .03); s.add("body", L([(0, O[1] + .10, .08, .36, .215, .18), (0, O[1] + .09, .24, .43, .225, .17), (0, O[1] + .06, .39, .37, .165, .13), (0, O[1] + .03, .47, .25, .10, .09)]), .02); s.add("body", Chain([(np.sin(q) * .435, O[1] - .01, .24 + np.cos(q) * .235, .024) for q in np.linspace(-1.75, 1.75, 17)]), .018); s.add("body", Chain([(np.sin(q) * .395, O[1] + .035, .24 + np.cos(q) * .205, .012) for q in np.linspace(-1.7, 1.7, 17)]), .012, cut=True); s.add("body", Chain([(0, O[1] + .335, z_, .010) for z_ in np.linspace(.0, .24, 6)]), .02, cut=True); s.add("body", Ball((.20, O[1] + .20, .36), (.075, .055, .055)), .03); s.add("body", L([(0, O[1] + .24, .26, .075, .07, .08), (0, O[1] + .40, .42, .036, .036, .038), (0, O[1] + .45, .60, .007, .007, .008)]), .05)                   # the horn of its shoulders
    h = O + [0, .02, .54]; s.add("head", L([tuple(h + V3(0, .02, -.12) * ht) + (.44 * ht, .26 * ht, .24 * ht), tuple(h + V3(0, .0, .22) * ht) + (.42 * ht, .16 * ht, .18 * ht), tuple(h + V3(0, -.05, .44) * ht) + (.34 * ht, .06 * ht, .08 * ht)]), .02)
    for i in range(5): a = (i - 2) * .46; s.spike(h + V3(np.sin(a) * .36, -.05, .24 + np.cos(a) * .22) * ht, (np.sin(a) * .8, .05, 1), .075 * ht, .24 * ht, "head", dark(c, .2), gold, sides=5)          # a digger's rake
    s.tube([tuple(h + V3(0, .18, .12) * ht) + (.13 * ht,), tuple(h + V3(0, .62, .42) * ht) + (.095 * ht,), tuple(h + V3(0, 1.20, .42) * ht) + (.065 * ht,), tuple(h + V3(0, 1.60, .08) * ht) + (.012 * ht,)], "head", c, gold, CHITIN, sides=9, n=16, ridge=.05)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("fang_" + sd, "head", h + [sg * .16 * ht, -.12 * ht, .32 * ht])
    s.add("fang_*", L([tuple(h + V3(.16, -.10, .30) * ht) + (.07 * ht,) * 3, tuple(h + V3(.18, -.20, .50) * ht) + (.05 * ht,) * 3, tuple(h + V3(.05, -.22, .64) * ht) + (.015 * ht,) * 3]), .008); s.eye(h + V3(.37, .06, .06) * ht, .095 * ht, (1, .3, .3), pupil=None); s.at_mouth = h + [0, -.1 * ht, .5 * ht]
    for i in range(5): u = i / 4; s.tube([tuple(h + V3(.30, .02, .28) * ht) + (.03 * ht,), tuple(h + V3(.52, .10, .46) * ht) + (.026 * ht,), tuple(h + V3(.62 + .10 * u, .12 + .22 * u, .60 + .10 * np.sin(u * 3)) * ht) + (.034 * ht,)], "head", j, gold, CHITIN, sides=5, n=7, mirror=True)          # fans of feeler
    s.use(b, CHITIN); s.add("abdomen", L([tuple(ap + V3(0, -.35 * Y, .85 * Z)) + (.55 * X, .35 * Y, .35 * Y), tuple(ap + V3(0, -.42 * Y, .0)) + (.88 * X, .42 * Y, .45 * Y), tuple(ap + V3(0, -.35 * Y, -.80 * Z)) + (.45 * X, .3 * Y, .3 * Y)]), .03); s.use(c, CHITIN)
    s.legs_(z=(1.15, -1.05), fan=(.75, -.80), lift=.42, thick=1.10, spines=6, x=.72, joint=dark(c, .3), foot=(.10, .08, .07)); s.go(.0110, 7000, -1.6, 1.4, 1.5); P, N = s.P, s.N; up = ss(.1, .8, N[:, 1]); s.shade(j, up * s.isin("body", "head") * ss(.4, .62, s.noise(4.)) * .6); s.shade(gold, s.isin("body") * (N[:, 1] > .15) * ss(.030, .014, np.abs(np.hypot(P[:, 0], (P[:, 2] - .22) * 1.25) - .19)) * .9)
    for i in range(12): a = 6.283 * i / 12; u = (P[:, [0, 2]] - [0, .22]) * [1, 1.25]; w = u @ [np.cos(a), np.sin(a)]; v = np.abs(u @ [-np.sin(a), np.cos(a)]); s.shade(gold, s.isin("body") * (N[:, 1] > .15) * ss(.215, .23, w) * ss(.33, .30, w) * ss(.05 * th, .03 * th, v) * .9)                      # a sun nobody carved
    top = lambda a, v, k_: ap + V3(np.sin(a) * X * np.sin(v) * k_, np.cos(a) * np.sin(v) * Y * 1.05 * k_ - .08 * Y, np.cos(v) * Z * 1.05)                                    # the jar: a full amber belly under two half-open wing cases
    for k_, col, surf, n0 in ((.80, None, "glow", 0), (.93, V3(.80, .50, .16), "crystal", 0)):
        n1, n2 = 9, 17; X_ = np.array([[top(a, v, k_) for a in np.linspace(-1.9, 1.9, n2)] for v in np.linspace(.12, 3.0, n1)]).reshape(-1, 3); I = np.array([q for i in range(n1 - 1) for m in range(n2 - 1) for q in ([i * n2 + m, i * n2 + m + 1, i * n2 + m + n2], [i * n2 + m + 1, i * n2 + m + n2 + 1, i * n2 + m + n2])]); fn = np.cross(X_[I[:, 1]] - X_[I[:, 0]], X_[I[:, 2]] - X_[I[:, 0]]); m_ = X_[I].mean(1) - ap; I = np.where(((fn * m_).sum(1) < 0)[:, None], I[:, ::-1], I); NN = X_ - ap; NN /= np.linalg.norm(NN, axis=1)[:, None]
        if surf == "glow":
            for i in range(16): a = r.uniform(-1.1, 1.1) * .5; v = r.uniform(.5, 2.7); w = r.uniform(.03, .075) * X / .4; s.ball(top(a, v, .90), (w, w * .7, w), "abdomen", (1, 1, 1), surf="glow", seg=7, rings=5)
        else: s.mesh(X_, NN, I, "abdomen", col, SLIME, cols=np.clip([col * (.55 + .6 * abs(np.sin(i * 1.7))) for i in range(len(X_))], 0, 1))
    for i in range(7): v = lerp(.45, 2.75, i / 6); s.tube([tuple(top(a, v, .955)) + (.011,) for a in np.linspace(-1.2, 1.2, 9)], "abdomen", (.40, .21, .07), None, CHITIN, sides=5, n=17)              # the hoops of the barrel
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("elytra_" + sd, "abdomen", ap + V3(sg * .10, .75 * Y, .85 * Z))
    G, C = [], []; m1, m2 = 13, 9
    for i in range(m1):
        v = lerp(.10, 2.95, i / (m1 - 1)); row = []
        for m in range(m2): a = lerp(.07 + .13 * ss(.3, 2.4, v), 1.92, m / (m2 - 1)); row.append(top(a, v, 1.10) + V3(.05, .02, 0)); cc = mix(c, j, .5 + .5 * np.sin(a * 11)); cc = mix(cc, light(c, .25), ss(.5, .9, np.sin(v * 9 + a * 5)) * .4); C.append(cc)
        G.append(row)
    s.shell(G, "elytra_*", c, CHITIN, edge=gold, thick=.022, mirror=True, C=np.clip(A(C), 0, 1))
    for m in (2, 4, 6): s.tube([tuple(G[i][m] + unit(G[i][m] - ap) * .004) + (.010 if m == 4 else .007,) for i in range(m1)], "elytra_*", dark(c, .2), light(c, .1), CHITIN, sides=5, n=24, mirror=True)
    s.bristles(150, .055, .0045, (.35, .24, .12), (.66, .50, .28), lambda P, N, b_: s.isin("leg") * 1. + s.isin("body") * ss(-.1, -.5, N[:, 1])); return s


def vent_crawler(d):
    """A small volcano with somewhere to be."""
    s = Bug("vent_crawler", d); th = s.th; O = s.O; r = s.rng; c, b, j, g = s.c["skin"], s.c["belly"], s.c["detail"], s.c["glow"]; s.use(c, STONE); s.pivot("head", "body", O + [0, .03, .34]); s.pivot("abdomen", "body", O + [0, .15 * th, -.40 * th])
    s.add("body", L([tuple(O + [0, .0, -1.15 * th]) + (.60 * th, .32 * th, .34 * th), tuple(O + [0, .0, -.40 * th]) + (1.05 * th, .46 * th, .42 * th), tuple(O + [0, .0, .30 * th]) + (1.0 * th, .44 * th, .42 * th), tuple(O + [0, -.02, .85 * th]) + (.55 * th, .28 * th, .30 * th)]), .03)
    ht = .60; h = O + [0, .03, .40]; s.add("body", L([(0, O[1] + .02, .22, .24, .17, .16), (0, O[1] + .05, .40, .19, .14, .13)]), .03)
    s.add("head", L([tuple(h + V3(0, .06, .02) * ht) + (.40 * ht, .30 * ht, .26 * ht), tuple(h + V3(0, .10, .30) * ht) + (.47 * ht, .27 * ht, .20 * ht), tuple(h + V3(0, .05, .56) * ht) + (.36 * ht, .17 * ht, .10 * ht), tuple(h + V3(0, .0, .74) * ht) + (.24 * ht, .08 * ht, .06 * ht)]), .025); s.add("head", L([tuple(h + V3(.14, .33, .20) * ht) + (.10 * ht, .09 * ht, .12 * ht), tuple(h + V3(.34, .30, .34) * ht) + (.12 * ht, .08 * ht, .10 * ht), tuple(h + V3(.52, .20, .26) * ht) + (.07 * ht, .06 * ht, .09 * ht)]), .02)              # a brow like a ledge
    s.add("head", Ball(h + V3(0, -.10, .52) * ht, (.24 * ht, .10 * ht, .24 * ht)), .015, cut=True)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("fang_" + sd, "head", h + [sg * .30 * ht, -.06 * ht, .36 * ht])
    s.use(dark(c, .35), STONE); s.add("fang_*", L([tuple(h + V3(.30, -.05, .34) * ht) + (.15 * ht, .13 * ht, .13 * ht), tuple(h + V3(.46, -.08, .66) * ht) + (.13 * ht, .11 * ht, .11 * ht), tuple(h + V3(.38, -.10, .96) * ht) + (.095 * ht, .08 * ht, .08 * ht), tuple(h + V3(.10, -.10, 1.16) * ht) + (.025 * ht,) * 3]), .01); [s.add("fang_*", L([tuple(h + V3(x_, -.09, z_) * ht) + (.06 * ht,) * 3, tuple(h + V3(x_ - .15, -.10, z_ + .03) * ht) + (.012 * ht,) * 3]), .01) for x_, z_ in ((.36, .74), (.34, .92))]; s.use(c, STONE)
    [s.eye(h + V3(x, y, z) * ht, w * ht, (x * 1.5, .15, .9), pupil=None) for x, y, z, w in ((.13, .165, .60, .062), (.27, .165, .54, .070), (.40, .150, .44, .048))]; s.at_mouth = h + [0, -.05 * ht, .75 * ht]
    s.ball(h + V3(0, -.07, .44) * ht, (.21 * ht, .055 * ht, .20 * ht), "head", (1, 1, 1), surf="glow", seg=10, rings=6); [s.spike(h + V3(x_, .02, .70 - abs(x_) * .5) * ht, (x_ * .3, -1, .15), .030 * ht, .13 * ht, "head", (.10, .08, .08), (.32, .16, .10), kind=STONE, sides=5) for x_ in (-.24, -.12, 0, .12, .24)]
    s.legs_(z=(.75, -1.10), fan=(.62, -.75), lift=.42, thick=1.35, spines=2, kind=STONE, x=.88, joint=(.36, .16, .085), foot=(.06, .055, .055))
    for q in range(s.P_): e = s.feet[q]; [s.box(e + V3(np.sin(g_) * .035, .045, np.cos(g_) * .035), V3(.030, .050 + .02 * r.random(), .030), "leg%d*_k" % q, mix((.12, .11, .11), (.24, .20, .18), r.random()), STONE, turn(0, g_, 0), chip=.2, mirror=True) for g_ in (0, 1.6, 3.1, 4.7)]                     # feet of broken basalt
    o = O + V3(0, .18, -.45) * th; hc = 1.62 * th; prof = lambda t: lerp(1.60, .50, t ** .70) * th; lean = lambda t: V3(.10 * t, 0, -.42 * t) * th                                                                                       # the cone: ash beds, gullies, a crater with a lip
    s.use(c, STONE, .5); s.add("abdomen", L([tuple(o + lean(t) + V3(0, hc * t, 0)) + (prof(t),) * 3 for t in (-.06, .2, .45, .7, .92)], ) if False else Ball(o, (1.35 * th, .55 * th, 1.45 * th)), .05)
    for i in range(16): t = i / 15; ce = o + lean(t) + V3(0, hc * t, 0); w = prof(t) * (1 + .055 * np.sin(i * 2.4)); s.add("abdomen", Ball(ce, (w, .16 * th, w * 1.04)), .055)
    for i in range(11): a = 6.283 * i / 11 + r.normal() * .15; pts = [o + lean(t) + V3(np.sin(a + .15 * np.sin(t * 5 + i)) * prof(t) * 1.03, hc * t, np.cos(a + .15 * np.sin(t * 5 + i)) * prof(t) * 1.06) for t in np.linspace(.0, .92, 7)]; s.add("abdomen", Chain([tuple(p) + (.045 * th * (1.4 - .5 * i_ / 6),) for i_, p in enumerate(pts)]), .045, cut=True)
    ct = o + lean(1.) + V3(0, hc * 1.04, 0); s.add("abdomen", Ball(ct + V3(0, .16, 0) * th, (.38 * th, .50 * th, .39 * th)), .03, cut=True); s.use(c, STONE, 0)
    s.go(.0125, 9500, -1.6, 2.2, 1.6); P, N = s.P, s.N; cone = s.isin("abdomen"); tt = (P[:, 1] - o[1]) / hc; bed = np.sin(tt * 34 + (s.noise(4.) - .5) * 5); s.shade((.26, .12, .085), cone * ss(.2, .8, bed) * .75); s.shade((.085, .075, .078), cone * ss(.3, .9, -bed) * .7); s.shade((.40, .37, .35), ss(.35, .9, N[:, 1]) * ss(.45, .6, s.noise(5., 3)) * .7); s.shade((.62, .52, .20), cone * ss(.72, .95, tt + (s.noise(7.) - .5) * .4) * .55); s.shade((.05, .045, .045), cone * ss(.5, .15, s.open) * .6)
    s.shade((.50, .17, .06), s.isin("leg", "body") * ss(.35, .1, s.open) * .8); rim = [ct + V3(np.sin(a) * .44, -.02 + .05 * np.sin(a * 3), np.cos(a) * .45) * th for a in np.linspace(0, 6.283, 13)]
    s.ball(ct - V3(0, .10, 0) * th, (.36 * th, .10 * th, .37 * th), "abdomen", (1, 1, 1), surf="glow", seg=14, rings=6)
    for a, l in ((.5, .85), (2.6, .55), (4.4, .70)):                                                                   # last week's lava, still running down the outside
        pts = [o + lean(t) + V3(np.sin(a + .25 * np.sin(t * 6)) * (prof(t) * 1.02 + .01), hc * t, np.cos(a + .25 * np.sin(t * 6)) * (prof(t) * 1.05 + .01)) for t in np.linspace(1.0, 1. - l, 9)]
        s.tube([tuple(p) + (.060 * th * (1 - .35 * i / 8) + .012,) for i, p in enumerate(pts)], "abdomen", (.10, .07, .065), (.14, .12, .115), STONE, sides=7, n=22, ridge=.10, flat=.6, up=(np.sin(a), .5, np.cos(a))); s.tube([tuple(p + unit(V3(np.sin(a), .35, np.cos(a))) * .060 * th) + (.040 * th * (1 - .6 * i / 6),) for i, p in enumerate(pts[:7])], "abdomen", (1, 1, 1), None, STONE, sides=5, n=16, surf="glow", flat=.6, up=(np.sin(a), .5, np.cos(a)))
    s.tube([tuple(p) + (.075 * th * (1 + .3 * np.sin(i * 2.1)),) for i, p in enumerate(rim)], "abdomen", (.16, .10, .085), (.12, .09, .08), STONE, sides=7, n=40, ridge=.14)          # the lip, spatter welded on spatter
    for i in r.choice(np.where(cone & (tt < .75) & (N[:, 1] > .1))[0], 34): w = r.uniform(.03, .10) * th; s.box(P[i] + N[i] * w * .3, V3(w, w * .8, w * .9), "abdomen", mix((.10, .09, .09), (.30, .15, .11), r.random()), STONE, turn(r.uniform(0, 3), r.uniform(0, 3), r.uniform(0, 3)), chip=.28)                                       # bombs that came down again
    for i in r.choice(np.where(s.isin("body", "leg") & (s.open < .3))[0], 26): s.ball(P[i] + N[i] * .002, (r.uniform(.005, .010),) * 3, s.dom[i], (1, 1, 1), surf="glow", seg=5, rings=3)
    return s


# ------------------------------------------------------------------------------- and the rest
def veil_cobra(d):
    """It keeps its last skin on, over its face, the way a widow would."""
    s = Worm("veil_cobra", d, SCALE, .94, .10); c, b, k, acc = s.c["skin"], s.c["belly"], s.c["detail"], s.c["accent"]; r = s.rng; R_ = s.r; s.tube_(); s.use(c, SCALE)
    s.headed((-.7, .02, .90, .74, .72), (.2, .16, 1.16, .76, .62), (.90, .14, 1.04, .60, .44), (1.55, .02, .74, .42, .30), (2.05, -.08, .46, .28, .20)); s.headed((.1, .10, .28, .36, .36, .80), (.6, .0, .28, .30, .30, .78)); s.jawed((-.1, -.52, .92, .26, .30), (.95, -.58, .78, .18, .22), (1.60, -.54, .50, .14, .16), (1.95, -.50, .30, .10, .12)); s.gape(.1, 2.7, -.38, 1.5, .03)
    s.look(1.00, .40, .66, .17, 1.2); s.use(NOSE, SKIN); s.add("head", Ball(s.H(2.02, .10, .20), (.05 * R_, .05 * R_, .08 * R_)), .004, cut=True); s.go(.0125, 8500); s.ventral(); P, N = s.P, s.N; z = P[:, 2]; long = ~s.isin("jaw", "head")
    rows = np.sin(z * 15 + 1.6 * np.cos(np.arctan2(P[:, 0], P[:, 1] - R_) * 2) + (s.noise(6.) - .5) * 1.2); s.shade(k, long * ss(.35, .7, rows) * ss(-.3, .1, N[:, 1]) * .85); s.shade(acc, long * ss(.10, .0, np.abs(rows - .30)) * ss(-.2, .2, N[:, 1]) * .8); s.shade(k, s.isin("head") * ss(.12, .04, np.abs((P - s.P0)[:, 1] / R_ - .26)) * ss(.2, .6, (P - s.P0)[:, 2] / R_) * .9); s.shade(b, ss(-.25, -.6, N[:, 1]))
    s.teeth(.7, 1.85, .72, .34, -.30, -.52, .16, 5, 4.2); s.tube([tuple(s.H(.8, -.40)) + (.026,), tuple(s.H(2.3, -.42)) + (.014,)], "jaw", (.40, .08, .12), (.62, .16, .20), SLIME, sides=6, n=5, flat=.4)
    for sg in (-1, 1): s.tube([tuple(s.H(2.3, -.42)) + (.012,), tuple(s.H(2.7, -.40, sg * .10)) + (.007,), tuple(s.H(3.0, -.30, sg * .28)) + (.001,)], "jaw", (.62, .16, .20), None, SLIME, sides=5, n=5)
    # the hood grows out of the neck itself, on six leaves hinged along it, so that it opens and never parts from her
    zs = [s.sp * (q + 1) for q in range(3)]
    for q in range(3):
        for sd, sg in (("l", -1), ("r", 1)): s.pivot("hood%d_%s" % (q, sd), "f%d" % q, V3(sg * .45 * R_, s.r + .10 * R_, zs[q]))
    za, zb = s.P0[2] - .15 * R_, .12 * s.sp; n, m = 13, 33; wide = lambda v: 3.55 * np.sin(np.pi * np.clip(v * .90 + .07, 0, 1)) ** .72 * (1 - .42 * v); G, C = [], []
    for i in range(m):
        v = i / (m - 1); z_ = lerp(za, zb, v); row = []
        for q in range(n):
            u = q / (n - 1); w = wide(v); row.append(V3((.30 + w * u) * R_, s.r + (.48 - .62 * u * u + .10 * np.sin(v * 40) * u) * R_, z_ - .30 * u * u * R_)); rib = .5 + .5 * np.sin(v * 58 + u * 1.5); cc = mix(mix(c, b, .20 + .50 * u), k, .42 * rib); e = np.hypot((u - .50) / .30, (v - .34) / .125)
            for lo, hi, col in ((1.35, 1.2, k), (1.02, .92, V3(.90, .76, .46)), (.72, .62, acc), (.42, .32, V3(.04, .025, .03))): cc = mix(cc, col, ss(lo, hi, e))
            C.append(mix(cc, k, ss(.86, 1., u) * .9))
        G.append(row)
    def hinge(z_):                                                                                                    # which leaves hold a point of the hood
        q = np.clip((z_ - zs[0]) / s.sp, 0, 2); lo = int(min(q, 1)); f = q - lo; return {"hood%d_*" % lo: 1 - f, "hood%d_*" % (lo + 1): f}
    s.sheet(G, lambda i: hinge(G[i // n][i % n][2]), c, cols=np.clip(A(C), 0, 1), mirror=True)
    for i in range(1, m - 1, 3): s.tube([tuple(G[i][0] + V3(0, .012, 0)) + (.024,), tuple(G[i][n // 2] + V3(0, .006, 0)) + (.014,), tuple(G[i][-1]) + (.003,)], hinge(G[i][0][2]), dark(c, .25), mix(c, b, .3), SCALE, sides=5, n=7, mirror=True)
    # her last skin: caught on the comb, it hangs down her back like a bride's veil and leaves the face bare
    pale = V3(.80, .74, .62)
    for lay in range(3):
        n1, n2 = 13, 9; ln_ = (3.4, 5.4, 7.2)[lay] * R_; W = (1.15, 1.0, .75)[lay] * R_; grid, cc, ho = [], [], np.zeros((n1 - 1, n2 - 1), bool)
        for i in range(n1):
            v = i / (n1 - 1); row = [V3((q / (n2 - 1) * 2 - 1) * W * (1 + .25 * v) + .05 * R_ * np.sin(v * 9 + q + lay), s.r + (1.02 + .30 * lay * (.4 + v) + .16 * np.sin(q * 1.9 + v * 5 + lay) + .28 * np.sin(np.pi * v)) * R_ - .30 * R_ * (q / (n2 - 1) * 2 - 1) ** 2, s.P0[2] + .55 * R_ - v * ln_ * (1 + .10 * np.sin(q * 2.3 + lay))) for q in range(n2)]; grid.append(row); cc += [pale * (.70 + .30 * ((i + q) % 2)) * (1 - .1 * lay) for q in range(n2)]
        for i in range(5, n1 - 1):
            for q in range(n2 - 1): ho[i, q] = r.random() < .10 + .75 * ((i - 4) / (n1 - 5)) ** 2
        hang = lambda i: (lambda v: {"head": 1 - ss(.05, .35, v), "f2": ss(.05, .35, v) * (1 - ss(.45, .95, v) * .7), "f1": ss(.05, .35, v) * ss(.45, .95, v) * .7})(i // n2 / (n1 - 1)); s.sheet(grid, hang, pale, cols=cc, holes=ho)
    for i in range(5): u = (i - 2) / 2; s.tube([tuple(s.H(.75 - .2 * abs(u), .80, u * .55)) + (.030 * (1.2 - .4 * abs(u)),), tuple(s.H(.55 - .2 * abs(u), 1.35 - .2 * abs(u), u * .75)) + (.018,), tuple(s.H(.10, 1.75 - .35 * abs(u), u * .95)) + (.002,)], "head", dark(acc, .2), light(b, .1), HORN, sides=6, n=7)              # a comb of horn that holds it
    ridge = np.where((np.abs(P[:, 0]) < .12 * R_) & (N[:, 1] > .6))[0]
    for i in range(18): z_ = lerp(-.1 * s.sp, s.z0 * .80, i / 17); o = ridge[np.argmin(np.abs(P[ridge, 2] - z_))]; l = .085 * (1 - .65 * i / 17); s.spike(P[o] - V3(0, l * .15, 0), (0, 1, -.9), l * .30, l, s.dom[o], k, acc, kind=HORN)
    return s


def false_lamp(d):
    """Eighty ships steered for that light."""
    s, m = dead("false_lamp", d, V3(.13, .15, .15), "none", chest="none", worn=(0, 0), limbs=False); r = s.rng; H_ = s.hd; B, tx, hr = s.tr, s.tx, s.hr; oil, tar = s.c["cape"], V3(.11, .105, .095); weed = V3(.17, .20, .09); brass = V3(.46, .33, .14)
    s.skirt(dark(oil, .25), .30, 1.22, .8, 7); s.skirt(oil, .52, 1.30, .9, 6)                                               # an oilskin coat, split up the back, its hem in ribbons
    cloth = lambda a, b_, ra, rb, bone, col: s.tube([tuple(lerp(a, b_, -.16)) + (ra * .35,), tuple(lerp(a, b_, .0)) + (ra * .92,), tuple(lerp(a, b_, .22)) + (ra * 1.06,), tuple(lerp(a, b_, .55)) + ((ra + rb) * .47,), tuple(lerp(a, b_, .86)) + (rb * 1.08,), tuple(lerp(a, b_, 1.02)) + (rb * .95,), tuple(lerp(a, b_, 1.10)) + (rb * .30,)], bone, dark(col, .18), light(col, .06), SKIN, sides=12, n=11, mirror=True, ridge=.03)
    fold = lambda a, u: 1 + (.075 * np.sin(a * 8 + np.sin(u * 3) * .8) + .03 * np.sin(a * 17 + 1)) * ss(1.5, .9, u)
    rows = [(1.56, .62, .80), (1.44, .98, 1.05), (1.15, 1.08, 1.16), (.75, 1.02, 1.12), (.30, 1.00, 1.10), (-.12, 1.08, 1.18)]; G = [[B(u, np.cos(a) * f * fold(a, u), np.sin(a) * tx * w * fold(a, u)) for a in np.linspace(.20, 6.08, 33)] for u, w, f in rows]; s.shell(G, "torso", oil, SKIN, edge=dark(oil, .35), thick=.016, C=np.clip([oil * (.62 + .55 * (fold(a, u) - .93) / .14) for u, w, f in rows for a in np.linspace(.20, 6.08, 33)], 0, 1))
    for i in range(5): s.ball(B(1.30 - .30 * i, 1.12, tx * .24), (.017, .017, .010), "torso", brass, METAL, seg=8, rings=5); s.tube([tuple(B(1.30 - .30 * i, 1.13, tx * .22)) + (.006,), tuple(B(1.29 - .30 * i, 1.15, 0)) + (.006,), tuple(B(1.30 - .30 * i, 1.13, -tx * .22)) + (.006,)], "torso", (.42, .36, .25), None, SKIN, sides=4, n=5)
    cloth(s.S, s.E, s.ar * 1.62, s.ar * 1.42, "arm_*", oil); cloth(s.E, lerp(s.E, s.W_, .80), s.ar * 1.42, s.ar * 1.75, "elbow_*", oil * .95); fd_ = unit(s.W_ - s.E); sx_ = unit(np.cross(fd_, V3(.1, .2, .95))); sy_ = np.cross(fd_, sx_)
    for i in range(11):                                                                                                    # sleeves rotted to ribbons at the wrist
        a = 6.283 * i / 11; o = lerp(s.E, s.W_, .74) + (sx_ * np.cos(a) + sy_ * np.sin(a)) * s.ar * 1.55; l = r.uniform(.09, .24); s.tube([tuple(o) + (.030,), tuple(o + fd_ * l * .5 + V3(0, -l * .2, 0)) + (.026,), tuple(o + fd_ * l * .7 + V3(0, -l * .75, 0)) + (.004,)], "elbow_*", dark(oil, .25), dark(oil, .1), SKIN, sides=4, n=6, flat=.25, up=tuple(sx_ * np.cos(a) + sy_ * np.sin(a)), mirror=True)
    s.cuff(lerp(s.K, s.A, .05), lerp(s.K, s.A, 1.02), s.lr * 1.55, s.lr * 1.25, "knee_*", tar); s.plate(V3(s.A[0], .05, s.A[2] + .06), (s.lr * 1.35, s.lr * 1.5, s.lr * 2.2), "foot_*", tar, cut=.5)
    G = [[H_(np.cos(a) * w * 1.08 - bk, u + lift * np.cos(a), np.sin(a) * w) for a in np.linspace(0, 6.283, 27)] for u, w, bk, lift in ((1.98, .10, .20, 0), (1.92, .62, .16, .02), (1.62, .98, .12, .04), (1.22, 1.10, .10, .06), (1.10, 1.42, .22, .10), (.86, 1.95, .48, .20))]; s.shell(G, "head", oil * .95, SKIN, edge=dark(oil, .4), thick=.018, C=np.clip([oil * r.uniform(.8, 1.15) for _ in range(6 * 27)], 0, 1))           # the sou'wester
    for i in range(44):                                                                                                    # a beard and hair of wrack
        a = r.uniform(-1.5, 1.5) if i < 44 else r.uniform(1.6, 4.68); o = H_(.55 * np.cos(a) + .12, .02 if i < 44 else .75, .62 * np.sin(a)); f = V3(np.sin(a) * .05, 0, np.cos(a) * .07); l = r.uniform(.16, .46); cc = mix(weed, (.30, .20, .08), r.random()); w = r.uniform(.010, .018); s.tube([tuple(o) + (w,), tuple(o + f + V3(0, -l * .35, 0)) + (w * 1.1,), tuple(o + f * 1.5 + V3(r.normal() * .03, -l, r.normal() * .02)) + (.002,)], {"head": .6, "torso": .4}, dark(cc, .3), cc, SKIN, sides=3, n=5, flat=.35, up=(0, 0, 1))
        if i % 5 == 0: s.ball(o + f * 1.2 + V3(0, -l * .6, .01), (.014, .018, .014), {"head": .5, "torso": .5}, (.34, .27, .10), SLIME, seg=6, rings=5)
    for i in s.pick(16, lambda P, N, b: s.isin("arm", "thigh", "elbow", "knee", "torso") * 1.): p, n = s.P[i], s.N[i]; q = s.ar * .9; w = r.uniform(.010, .024); o = p + n * q; s.tube([tuple(o - n * .02) + (w,), tuple(o + n * w) + (w * .55,), tuple(o + n * w * .9) + (w * .3,)], s.dom[i], (.55, .52, .45), (.78, .75, .68), STONE, sides=6, n=4, ridge=.12)
    o = s.palm; U = unit(V3(.02, 1, .16)); wood = V3(.29, .235, .17); lo, hi = o - U * .78, o + U * 1.18; s.tube([tuple(lo) + (.017,), tuple(o) + (.019,), tuple(hi) + (.016,)], "hand_r", dark(wood, .3), wood, BARK, sides=7, n=14, ridge=.06); iron = V3(.21, .14, .10)
    s.spike(hi - U * .02, U + V3(0, 0, .15), .018, .20, "hand_r", iron, light(iron, .3), kind=METAL, sides=6); s.tube([tuple(hi) + (.015,), tuple(hi + V3(0, .02, .12)) + (.014,), tuple(hi + V3(0, -.06, .21)) + (.013,), tuple(hi + V3(0, -.16, .20)) + (.012,), tuple(hi + V3(0, -.20, .13)) + (.002,)], "hand_r", iron, light(iron, .25), METAL, sides=6, n=16)          # a boat hook
    j = hi + V3(0, -.42, .21); chain(s, [hi + V3(0, -.10, .21), j + V3(0, .17, 0)], "hand_r", iron, .020, .006); s.ball(j, (.062, .085, .062), "hand_r", (1, 1, 1), surf="glow", seg=10, rings=7); s.meta["halo"] = ["hand_r", float(j[0]), float(j[1]), -float(j[2])]
    for y, w in ((.105, .060), (-.105, .074), (.0, .084)): s.tube([tuple(j + V3(np.cos(a) * w, y, np.sin(a) * w)) + (.0095,) for a in np.linspace(0, 6.283, 11)], "hand_r", brass, None, METAL, sides=5, n=16)
    for a in np.linspace(0, 6.283, 7)[:-1]: s.tube([tuple(j + V3(np.cos(a) * .058, .105, np.sin(a) * .058)) + (.0065,), tuple(j + V3(np.cos(a) * .086, .0, np.sin(a) * .086)) + (.0065,), tuple(j + V3(np.cos(a) * .072, -.105, np.sin(a) * .072)) + (.0065,)], "hand_r", brass, None, METAL, sides=4, n=7)
    s.tube([tuple(j + V3(0, .10, 0)) + (.066,), tuple(j + V3(0, .15, 0)) + (.045,), tuple(j + V3(0, .175, 0)) + (.012,)], "hand_r", brass, dark(brass, .3), METAL, sides=9, n=5); s.ball(j - V3(0, .125, 0), (.075, .018, .075), "hand_r", dark(brass, .2), METAL, seg=10, rings=4)
    # what it has caught: a net over its back, and the faces of the ones who followed the light
    from beasts_boss import visage
    y1 = s.K[1] * .82; tz = s.tz; top_ = B(1.42, -1.15, 0); fc = [(.16, -.40, 1.12, .25), (.23, .46, 1.02, -.35), (.47, .02, 1.25, .1), (.52, -.82, .95, .6), (.61, .76, 1.0, -.2), (.80, -.34, 1.0, -.5)]; both = {"torso": .55, "hips": .45}
    def bag(p, v, lift=0.):
        y = lerp(top_[1], y1, p); hw = tx * lerp(1.0, 1.62, ss(0, .8, p)); out = tz * 1.10 + .19 * np.sin(np.pi * min(p * .78 + .08, 1)) + lift; near = max([.30 * hr * sz * np.exp(-(((p - fp) / .085) ** 2 + ((v - fv) / .30) ** 2)) for fp, fv, sz, _ in fc]); ca = np.cos(v * 1.25); return V3(np.sin(v * 1.25) * hw * 1.02, y, top_[2] + tz * 1.05 - (out + near) * max(ca, .05) - .02)
    gr = [[bag(p, v, -.035) for v in np.linspace(-1, 1, 15)] for p in np.linspace(0, 1, 13)]; s.shell(gr, both, dark(oil, .45), SKIN, edge=dark(oil, .5), thick=.012, C=np.clip([mix(dark(oil, .55), weed, .5 * r.random()) for _ in range(13 * 15)], 0, 1), out=(0, 0, -1))
    for fp, fv, sz, roll in fc: o = bag(fp, fv, -.075); n_ = unit(V3(np.sin(fv * 1.25) * .9, .10, -np.cos(fv * 1.25))); visage(s, o, n_, unit(V3(np.sin(roll), np.cos(roll), 0)), hr * sz, both, mix(V3(.92, .92, .80), V3(.74, .82, .76), r.random()), wear=.4, res=(20, 16)); m_ = s.solid["extra"][-2]; V_, K_ = np.meshgrid(np.linspace(1.12, -1.05, 20), np.linspace(-1, 1, 16), indexing="ij"); e_ = ss(.80, 1.04, np.hypot(K_ * .98, V_ * .92)).ravel(); m_["C"] = m_["C"] * (1 - e_)[:, None] + V3(.045, .055, .05) * e_[:, None] if len(m_["C"]) == len(e_) else m_["C"]
    for q in np.arange(-9, 15, 2.2):
        for sg in (1, -1):
            pts = []
            for u in np.linspace(0, 1, 15): v = sg * (-1 + (q + u * 9 - .5) / 7.); pts += [bag(u, v, .012)] if abs(v) <= 1.02 else []
            if len(pts) > 2: s.tube([tuple(p) + (.0105,) for p in pts], both, (.50, .44, .32), (.38, .34, .25), SKIN, sides=3, n=min(2 * len(pts), 24))
    for i in range(9): v = lerp(-1, 1, i / 8); p = bag(.0, v, .03); s.ball(p, (.040, .034, .034), both, mix(V3(.52, .33, .18), (.60, .52, .40), r.random()), BARK, seg=8, rings=6)          # cork floats
    for i in range(20): p = bag(r.uniform(.2, 1.), r.uniform(-.95, .95), .015); l = r.uniform(.10, .34); cc = mix(weed, (.30, .20, .08), r.random()); s.tube([tuple(p) + (.012,), tuple(p + V3(r.normal() * .02, -l * .5, -.02)) + (.015,), tuple(p + V3(r.normal() * .04, -l, .0)) + (.002,)], both, dark(cc, .25), cc, SKIN, sides=4, n=5, flat=.3, up=(0, 0, 1))
    bell = V3(tx * .30, s.H - .10, s.tz * 1.02 + .055); s.tube([tuple(bell + V3(0, .055, 0)) + (.012,), tuple(bell + V3(0, .045, 0)) + (.034,), tuple(bell) + (.044,), tuple(bell - V3(0, .06, 0)) + (.060,), tuple(bell - V3(0, .075, 0)) + (.070,), tuple(bell - V3(0, .080, 0)) + (.010,)], "hips", brass, dark(brass, .3), METAL, sides=12, n=11); s.ball(bell - V3(0, .092, 0), .017, "hips", iron, METAL, seg=6, rings=4)                  # the bell of the last one
    for q in range(4): s.tube([tuple(V3(-tx * .42 + np.cos(a) * (.085 + .010 * q), s.H - .13 + np.sin(a) * (.12 + .008 * q), s.tz * 1.02 + .045 + .012 * (q % 2))) + (.013,) for a in np.linspace(0, 6.283, 11)], "hips", (.45, .38, .26), (.36, .30, .20), SKIN, sides=5, n=16, ridge=.15)
    s.belt((.20, .14, .09), .022, buckle=brass); return s


def streamer(s, o, dv, ln, w, bone, col, tip, wave=.10, n=12, torn=.5, side=(0, 1, 0), sag=.12, k=5):
    """Cloth that has not hung down in a hundred years: it stands on the wind."""
    r = s.rng; o, dv = A(o), unit(dv); up_ = unit(A(side) - dv * (A(side) @ dv)); ou = np.cross(dv, up_); ph = r.uniform(0, 6); end = r.uniform(1 - torn, 1, k); G, C = [], []
    for i in range(n):
        t = i / (n - 1); row = []
        for j in range(k): u = (j / (k - 1) - .5) * 2; tt = t * end[j]; q = o + dv * ln * tt + up_ * u * w * .5 * (1 + .5 * tt) + ou * wave * ln * np.sin(tt * 6.2 + ph + u * .7) * tt ** .7 + V3(0, -sag * ln * tt * tt, 0); row.append(q); cc = mix(col, tip, t) * (.74 + .34 * (.5 + .5 * np.cos(tt * 6.2 + ph + u * .7))); C.append(cc)
        G.append(row)
    s.sheet(G, (lambda i: bone(i // k / (n - 1))) if callable(bone) else bone, col, cols=np.clip(A(C), 0, 1))


def spiral(col, pale, dirt):
    """Windhallow's device: a gust, curled three times round nothing."""
    def f(x, v, r):
        q, y = x / .62, (v - .27) / .20; d, a = np.hypot(q, y), np.arctan2(y, q); on = d < 1.08 and np.cos(a * 1 - d * 11.0) > .15 or (.0 < x < .9 and abs(y - .92) < .17); return mix(pale if on and r.random() > .06 else col * (.88 + .2 * r.random()), dirt, min(.10 + .6 * max(v - .5, 0) / .5 + .1 * r.random(), .8))
    return f


def ysolde_gale(d):
    """The last reeve of Windhallow. Her sword is lost, so she took the weather vane."""
    from beasts_boss import Lord, two_hands, harness, trimmed, visage
    s = Lord("ysolde_gale", d, surf=SKIN, flatpaint=True, claws=.6); r = s.rng; sk, steel, gold, blue = s.c["skin"], s.c["metal"], V3(.66, .50, .24), s.c["cape"]; pale, hair_ = V3(.66, .72, .76), V3(.78, .78, .74); B, H_ = s.tr, s.hd; tx, ty, tz, ar, lr, hr = s.tx, s.ty, s.tz, s.ar, s.lr, s.hr; W = unit(V3(-.95, .16, -.42))                             # the way the wind blows, whatever the weather
    s.trunk(belly=-.02, chest=.92, waist=.70, neck=.62); s.arms(.80, forearm=.72); two_hands(s, V3(.20, .19, .20), steel * .8, steel * .8, METAL, .85, 1.05); s.shanks(.90, low=dark(steel, .3), toes=0, claw=False, foot=.74)
    s.use(sk, SKIN, 0, 0); s.add("head", L([s.R(-.62, .80, .56, .52), s.R(-.10, .86, .74, .76, .66), s.R(.36, .72, .66, .66, .62), s.R(.66, .55, .46, .50, .50)]), .03); s.add("jaw", L([s.R(.05, .10, .50, .22, .26), s.R(.48, -.08, .34, .18, .20), s.R(.70, -.12, .20, .13, .15)]), .03)
    s.go(.0088, 11000); P, N = s.P, s.N; s.shade(dark(sk, .55), 0 * P[:, 0]); mail = s.isin("neck", "torso", "arm", "elbow", "thigh", "knee", "hips") * 1.; s.shade((.17, .19, .215), mail * .97); s.shade((.33, .35, .37), mail * (np.sin(P[:, 1] * 150) * np.sin((np.abs(P[:, 0]) + P[:, 2]) * 150) > .25) * .8)
    at = s.hd(.68, .48); X_, u_ = visage(s, at, s.fd, s.up, .94 * hr, "head", sk, wear=.25, res=(46, 38)); fp = lambda x, v, h: at + (X_ * x * .98 + u_ * v + s.fd * h) * hr; s.at_mouth = fp(0, -.46, .5)                         # a face like the ones on old tombs: long, even, and not looking at you
    s.eye(fp(.29, .165, .305), .088 * hr, (.1, .05, 1), pupil=None); s.tube([tuple(fp(x, -.455 - .03 * x * x, .455 - 1.1 * x * x)) + (.012 * hr,) for x in np.linspace(-.19, .19, 7)], "head", (.16, .11, .13), None, SKIN, sides=4, n=9)
    for x0 in (.29, -.29): s.tube([tuple(fp(x0 + .02 * np.sin(q * 5), .06 - .55 * q, .34 + .10 * q - .20 * q * q)) + (.020 * hr * (1 - q * .7),) for q in np.linspace(0, 1, 7)], "head", (.66, .78, .84), None, SKIN, sides=4, n=10, flat=.4, up=tuple(s.fd))          # where the wind has had her crying for a century, frozen
    mm = harness(s, steel, gold); ring = lambda u, w, f, keel=0.: (lambda a: B(u, np.cos(a) * f + keel * max(np.cos(a), 0) ** 6, np.sin(a) * tx * w))
    trimmed(s, [[p(a) for a in np.linspace(-1.85, 1.85, 21)] for p in (ring(1.50, .60, .74), ring(1.34, .88, 1.10, .06), ring(1.02, .94, 1.22, .10), ring(.72, .80, 1.00, .12), ring(.44, .74, .92, .06))], "torso", mm(.2), gold, .009, .013); trimmed(s, [[p(a) for a in np.linspace(1.75, 4.53, 15)] for p in (ring(1.52, .66, .82), ring(1.05, .92, 1.06), ring(.44, .76, .92))], "torso", mm(.4), gold, .009, .013)
    for i in range(3):
        for sg in (1, -1): s.tube([tuple(ring(1.30 - .16 * i, .92, 1.17)(sg * a) + V3(0, .05 * np.sin(a * 2.2), .012)) + (.0065 * (1.2 - a / 1.6),) for a in np.linspace(.08, 1.35, 9)], "torso", gold, light(gold, .2), METAL, sides=5, n=18)          # gusts chased into the breast
    for k in range(4): trimmed(s, [[ring(.44 - .15 * k - .14 * v, .76 + .05 * k + .03 * v, .94 + .05 * k + .04 * v)(a) for a in np.linspace(-1.5, 1.5, 13)] for v in (0, 1)], "torso" if k < 2 else "hips", mm(.5), gold if k == 3 else dark(steel, .3), .007, .011, sides=False)
    for sd, m_ in (("r", V3(1, 1, 1)), ("l", MIR)):                                                                    # shoulders: three swept wings of plate
        for i in range(4 if sd == "l" else 3): o = s.S + V3(.02 + .03 * i, .075 - .055 * i, .0) ; G = [[(o + V3(np.cos(a) * ar * (1.7 + .15 * i) * u + .02, np.sin(q) * ar * 1.2 * (1 - u * .4) + ar * .5 * (1 - u), np.sin(a) * ar * 2.0 * u - .10 * u * (a < -.6))) * m_ for a, q in zip(np.linspace(-1.9, 1.5, 11), np.linspace(0, 3.14, 11))] for u in (.25, .6, .9, 1.08)]; trimmed(s, G, "arm_" + sd, mm(.3), gold, .008, .012)
    ringh = lambda u, q, a, bk=-.07: H_(np.cos(a) * q - bk, u, np.sin(a) * q * .92)                                          # an open helm with a tall comb and two gull wings
    trimmed(s, [[ringh(u, q, a) for a in np.linspace(0, 6.283, 25)] for u, q in ((1.72, .18), (1.62, .52), (1.40, .80), (1.12, .92))], "head", mm(.2), gold, .035 * hr, .045 * hr, sides=False); trimmed(s, [[ringh(u, q, a) for a in np.linspace(.95, 5.33, 19)] for u, q in ((1.14, .93), (.70, .94), (.20, .90), (-.10, .98))], "head", mm(.3), gold, .035 * hr, .045 * hr); s.tube([tuple(H_(.86, 1.16)) + (.075 * hr,), tuple(H_(.99, .92)) + (.05 * hr,), tuple(H_(1.02, .70)) + (.012 * hr,)], "head", gold, None, METAL, sides=6, n=6, flat=.5, up=(0, 0, 1))
    for sg in (1, -1):                                                                                                 # two gull wings, thrown up as high again as the head
        for lay in range(3):
            for i in range(9 - lay): u = i / (8 - lay); o = H_(.10 - .50 * u, .95 + .34 * u + .10 * lay, sg * (.92 + .05 * lay)); feather(s, o, V3(sg * (.42 + .30 * u), 1.35 - 1.10 * u, -.40 - .75 * u), V3(sg, .10, .25), (3.3 - 1.5 * abs(u - .15) - .95 * lay) * hr, .17 * hr, "head", mix(steel, V3(.90, .91, .90), .35 + .25 * lay), (light(gold, .1), V3(.20, .23, .30), V3(.93, .94, .94))[lay], mirror=False)
        s.ball(H_(.22, .98, sg * .98), (.20 * hr, .20 * hr, .12 * hr), "head", gold, METAL, seg=10, rings=7)
    trimmed(s, [[H_(np.cos(a) * q * (1 + .62 * max(np.cos(a), 0) ** 8), h_, np.sin(a) * q * .94) for a in np.linspace(-1.25, 1.25, 17)] for h_, q in ((1.36, .93), (1.02, 1.04), (.80, 1.10))], "head", mm(.2), gold, .045 * hr, .05 * hr)          # a beak of a visor over the brow: her eyes look out from under it
    for sg in (1, -1): s.ball(fp(sg * .29, .165, .335), (.10 * hr, .075 * hr, .05 * hr), "head", (1, 1, 1), surf="glow", seg=10, rings=6)
    for i in range(17):                                                                                                # a ruff of primaries standing up behind the head
        a = lerp(1.35, 4.93, i / 16); o = B(1.52, np.cos(a) * .80, np.sin(a) * tx * .72); feather(s, o, V3(np.sin(a) * .95, 1.15, np.cos(a) * .85), V3(-np.sin(a), .2, -np.cos(a)), .34 + .16 * abs(np.cos(a)), .042, "torso", mix(blue, steel, .15 + .5 * (i % 2)), (.88, .90, .90), mirror=False)
    for sd, m_ in (("r", V3(1, 1, 1)), ("l", MIR)):                                                                    # gauntlets flared like bells, and a wing of blades from each elbow
        d_ = unit(s.W_ - s.E); x_ = unit(np.cross(d_, V3(0, 0, 1))); z_ = np.cross(x_, d_); trimmed(s, [[(lerp(s.E, s.W_, t_) + (x_ * np.cos(q) + z_ * np.sin(q)) * ar * k_) * m_ for q in np.linspace(0, 6.283, 19)] for t_, k_ in ((1.02, 1.05), (.80, 1.15), (.55, 1.55), (.34, 2.15))], "elbow_" + sd, mm(.2), gold, .007, .010, sides=False)
        for i in range(5): o = lerp(s.E, s.W_, .42 - .09 * i) - V3(0, 0, ar * 1.3); feather(s, o * m_, V3(.45 * m_[0], .55 + .1 * i, -1.0), V3(1, 0, .2) * m_, .30 + .035 * i, .036, "elbow_" + sd, light(steel, .1), light(gold, .1), mirror=False)
    for i in range(9):                                                                                                 # a riding coat, split before, down to the ankles
        a = lerp(.55, 5.73, i / 8); streamer(s, V3(np.sin(a) * tx * 1.10, s.H + .05, np.cos(a) * tz * 1.30), V3(np.sin(a) * .26, -1, np.cos(a) * .30) + W * .12, 1.02 + .06 * (i % 3), .23, "hips", dark(blue, .15 * (i % 2)), mix(blue, pale, .22), .035, 11, .16, (np.cos(a), 0, -np.sin(a)), .0)
    # The wind turns (MobMotion._wind): hair and cloak hang on joints of their own, that swing round behind them.
    root = B(1.50, -.95, 0); go = unit(V3(W[0], 0, W[2])); on = [("torso", 0)]
    for key, far in (("gale0", 0), ("gale1", .30), ("gale2", .85), ("gale3", 1.50)): s.pivot(key, on[-1][0], root + go * far); on.append((key, far))
    s.pivot("lock0", "head", H_(-.35, .1, 0)); s.pivot("lock1", "lock0", H_(-.35, .1, 0) + go * .30)
    def chain(keys, at):                                                                                               # share of each joint at t: one hands over to the next
        def f(t):
            i = max([k for k, q in enumerate(at) if t >= q] or [0])
            if i == len(at) - 1: return {keys[i]: 1.}
            q = float(ss(at[i], at[i + 1], t)); return {keys[i]: 1 - q, keys[i + 1]: q}
        return f
    cloak = chain(("torso", "gale0", "gale1", "gale2", "gale3"), (.02, .12, .28, .52, .85)); lock = chain(("head", "lock0", "lock1"), (.0, .25, .65))
    for i in range(34):                                                                                                # white hair in heavy locks, all of it going the same way
        a = r.uniform(1.7, 4.6); o = H_(np.cos(a) * .66 - .05, r.uniform(-.25, .65), np.sin(a) * .70); l = r.uniform(.55, 1.15); w = unit(W + r.normal(size=3) * [.08, .14, .10]); y = r.uniform(0, 6); q = r.uniform(.020, .034); s.tube([tuple(o) + (q * .8,), tuple(o + w * l * .25 + V3(0, -.05, -.05)) + (q,), tuple(o + w * l * .50 + V3(0, .045 * np.sin(y) - .02, .05 * np.cos(y))) + (q * .85,), tuple(o + w * l * .76 + V3(0, .07 * np.sin(y + 1.6), .05 * np.cos(y + 1.6))) + (q * .5,), tuple(o + w * l + V3(0, .09 * np.sin(y + 3) - .04, 0)) + (.0010,)], lambda i: lock(i // 4 / 11), dark(hair_, .30 * r.random()), light(hair_, .3), FUR, sides=4, n=12, surf="hair", flat=.42, up=(0, 1, .4))
    for i in range(6): u = i / 5; streamer(s, B(1.58 - .10 * u, -.95 - .12 * np.sin(np.pi * u), lerp(.90, -1.0, u) * tx), W + V3(0, -.30 + .06 * i, -.25 + .10 * u), 2.35 + .45 * np.sin(np.pi * u), .44, cloak, dark(blue, .1) if i % 2 else blue, mix(blue, pale, .30), .065, 16, .35, (.3 * (u - .5), 1, -.55), .20, 7)                          # the cloak, six torn lengths of it
    s.tube([tuple(B(1.60, -.80, x * tx)) + (.030,) for x in np.linspace(-1.05, 1.05, 7)], "torso", dark(blue, .3), None, SKIN, sides=7, n=14, ridge=.1); [s.ball(B(1.50, .80, sg * tx * .82), (.040, .040, .022), "torso", gold, METAL, seg=10, rings=6) for sg in (1, -1)]
    for i in range(7): a = lerp(-1.4, 1.4, i / 6); streamer(s, V3(np.sin(a) * tx * .95, s.H + .02, np.cos(a) * tz * 1.05), V3(np.sin(a) * .15, -1, np.cos(a) * .10) + W * .38, .62 + .10 * (i % 3), .17, "hips", mix(blue, pale, .12 * (i % 2)), dark(blue, .35), .05, 9, .30, (np.cos(a), 0, -np.sin(a)), .0)
    s.belt((.20, .16, .12), .024, buckle=gold); q0 = V3(-tx * 1.12, s.H + .04, tz * .30); dv = unit(V3(-.16, -.80, -.62)); s.tube([tuple(q0) + (.034,), tuple(q0 + dv * .45) + (.030,), tuple(q0 + dv * .95) + (.020,)], "hips", (.10, .13, .19), None, SKIN, sides=8, n=6, flat=2.0, up=(1, 0, 0)); [s.tube([tuple(q0 + dv * a_) + (w,), tuple(q0 + dv * b_) + (w * .95,)], "hips", gold, None, METAL, sides=8, n=3, flat=1.7, up=(1, 0, 0)) for a_, b_, w in ((-.02, .07, .044), (.50, .54, .038), (.88, .97, .028))]                              # an empty scabbard
    o = s.palm; U = unit(V3(.05, 1, .10)); iron = V3(.17, .18, .19); lo, hi = o - U * .82, o + U * 1.42; X, F = unit(np.cross(U, V3(0, 0, 1))), V3(0, 0, 1); F = unit(F - U * (F @ U)); s.tube([tuple(lo) + (.012,), tuple(lo + U * .10) + (.021,), tuple(o) + (.020,), tuple(hi) + (.018,)], "hand_r", iron, None, METAL, sides=8, n=12); s.wrap(o - U * .22, o + U * .24, .024, .024, "hand_r", (.17, .13, .11), 9, .03); s.spike(lo + U * .02, -U, .022, .22, "hand_r", iron, light(iron, .3), kind=METAL, sides=6)
    h = hi; s.ball(h - U * .28, (.050, .050, .050), "hand_r", gold, METAL, seg=12, rings=8); s.ball(h - U * .02, (.036, .036, .036), "hand_r", gold, METAL, seg=10, rings=7)                                                            # the vane: a gull in beaten copper, four arms with the winds on them, a long blade where the arrow was
    for dd, l in ((X, .26), (-X, .26), (F, .20), (-F, .20)): s.tube([tuple(h - U * .16) + (.012,), tuple(h - U * .16 + dd * l) + (.009,)], "hand_r", iron, None, METAL, sides=5, n=3); e = h - U * .16 + dd * l; s.tube([tuple(e + (U * np.cos(a) + dd * np.sin(a)) * .034 + dd * .034) + (.0085,) for a in np.linspace(0, 6.283, 9)], "hand_r", gold, None, METAL, sides=5, n=12)
    cu, vd = V3(.40, .25, .16), V3(.30, .50, .44); P2 = lambda a, b: h + F * a + U * b; V2 = lambda a, b, w: tuple(P2(a, b)) + (w,)
    def leaf(pts, th, c0, c1, kind=METAL, n=16): s.tube([V2(*p) for p in pts], "hand_r", c0, c1, kind, sides=8, n=n, flat=th, up=tuple(X))
    s.tube([V2(-.30, .20, .012), V2(-.12, .15, .050), V2(.04, .13, .062), V2(.15, .19, .040), V2(.22, .28, .042), V2(.27, .285, .030)], "hand_r", vd, mix(cu, vd, .3), METAL, sides=9, n=18, flat=.62, up=tuple(X)); s.spike(P2(.27, .285), F - U * .12, .022, .12, "hand_r", gold, light(gold, .3), kind=METAL, sides=6)          # a gull
    for sg in (1, -1):
        s.ball(P2(.225, .300) + X * sg * .024, (.010,) * 3, "hand_r", (1, 1, 1), surf="glow", seg=6, rings=4); s.tube([tuple(P2(.02, .17) + X * sg * .03) + (.030,), tuple(P2(-.10, .40) + X * sg * .10) + (.030,), tuple(P2(-.30, .60) + X * sg * .13) + (.010,)], "hand_r", cu, vd, METAL, sides=7, n=12, flat=.5, up=tuple(X))
        for k in range(9): q = k / 8; o_ = lerp(P2(.02, .17), P2(-.26, .56), q) + X * sg * (.03 + .09 * q); feather(s, o_, -F * (1.0 - .2 * q) + U * (.05 + .95 * q), X * sg, .30 + .16 * q, .030, "hand_r", mix(vd, cu, .5 * r.random()), light(vd, .25), mirror=False)          # beaten wings, thrown up
    for k in range(5): feather(s, P2(-.27, .20), -F + U * (.36 - .18 * k), X, .34, .032, "hand_r", mix(vd, cu, .4 * r.random()), light(vd, .2), mirror=False)
    s.tube([V2(.05, .06, .030), V2(.22, .02, .062), V2(.46, .015, .075), V2(.72, .06, .058), V2(.95, .17, .026), V2(1.06, .26, .002)], "hand_r", dark(steel, .15), light(steel, .5), METAL, sides=8, n=22, flat=.17, up=tuple(X)); s.tube([V2(.08, .075, .010), V2(.46, .062, .012), V2(.90, .175, .005)], "hand_r", gold, None, METAL, sides=6, n=12, flat=2.4, up=tuple(X))          # and under the bird the long edge that was the arrow
    for i in range(3): streamer(s, h - U * (.30 + .03 * i), W + V3(0, .1 * i - .1, 0), .80 - .12 * i, .055, "hand_r", (pale, blue, gold)[i], (pale, blue, gold)[i], .08, 12, .15, U, .05, 3)
    return s


def gale_guard(d):
    """They have leaned into it so long that they would fall over if it stopped."""
    s, m = dead("gale_guard", d, A(d["colors"]["cape"])[:3], "plume", worn=(1, 1)); r = s.rng; blue = s.c["cape"]; pale = V3(.60, .64, .64); steel = s.c["metal"]; W = unit(V3(-.95, .10, -.42)); surcoat(s, blue, spiral(blue, pale, V3(.30, .32, .33)), .18); s.shade((.60, .62, .60), ss(.55, .68, s.noise(9., 7)) * .5); H_, B, tx, hr = s.hd, s.tr, s.tx, s.hr; hair_ = V3(.62, .60, .54)
    for sg in (1, -1):
        for i in range(5): u = i / 4; feather(s, H_(.15 - .35 * u, 1.10 + .08 * u, sg * 1.02), V3(sg * .35, 1.05 - .95 * u, -.75 - .4 * u), V3(sg, .15, 0), (1.25 - .4 * abs(u - .3)) * hr, .12 * hr, "head", mix(steel, pale, .5), pale, mirror=False)
    for i in range(3): streamer(s, B(1.50 - .08 * i, -.98, (.55 - .55 * i) * tx), W + V3(0, -.42 + .1 * i, -.3), 1.05 + .15 * i, .24, "torso", blue if i != 1 else dark(blue, .2), mix(blue, pale, .4), .07, 13, .55, (.0, 1, -.6), .22)
    for i in range(24): a = r.uniform(1.7, 4.6); o = H_(np.cos(a) * .85, r.uniform(-.1, .3), np.sin(a) * .85); l = r.uniform(.25, .55); s.tube([tuple(o) + (.009,), tuple(o + (W + r.normal(size=3) * .16) * l * .5 + V3(0, -.03, 0)) + (.009,), tuple(o + (W + r.normal(size=3) * .16) * l) + (.0008,)], "head", dark(hair_, .3), hair_, FUR, sides=3, n=6, surf="hair")
    o = s.palm; U = unit(V3(.04, 1, .22)); wood = V3(.36, .33, .29); lo, hi = o - U * .75, o + U * 1.15; s.tube([tuple(lo) + (.016,), tuple(o) + (.018,), tuple(hi) + (.015,)], "hand_r", dark(wood, .2), wood, BARK, sides=7, n=10, ridge=.05); X = unit(np.cross(U, V3(0, 0, 1))); s.cuff(hi - U * .12, hi + U * .02, .022, .028, "hand_r", steel, mirror=False)
    s.tube([tuple(hi) + (.020,), tuple(hi + U * .10) + (.050,), tuple(hi + U * .24) + (.034,), tuple(hi + U * .46) + (.001,)], "hand_r", dark(steel, .1), light(steel, .5), METAL, sides=8, n=9, flat=.22, up=tuple(X)); [s.tube([tuple(hi + U * .03) + (.012,), tuple(hi + U * .01 + F_ * .12) + (.012,), tuple(hi + U * .10 + F_ * .19) + (.002,)], "hand_r", steel, light(steel, .4), METAL, sides=5, n=7) for F_ in (unit(np.cross(X, U)), -unit(np.cross(X, U)))]; streamer(s, hi - U * .16, W, .72, .16, "hand_r", pale, blue, .09, 12, .4, U, .06)      # a pennon that never drops
    w = lerp(s.E, s.W_, .75) * MIR; an = 1.72; F = unit(V3(-.10, -np.sin(an), np.cos(an))); c0 = w + F * max(.085, ((s.palm + s.dw * s.fi * .9) * MIR - w) @ F + .05); s.pivot("shield", "elbow_l", w); Y = unit(V3(0, np.cos(an), np.sin(an))); X2 = np.cross(Y, F); c0 = c0 - Y * .02                        # a kite shield curved like a sail with the wind in it
    G, C = [], []; wid = lambda v: .30 * (1 - max(v - .30, 0) ** 1.6 * 1.55) * min(1, .72 + v * 1.2)
    for i in range(11):
        v = i / 10; row = []
        for j in range(9): u = (j / 8 - .5) * 2; row.append(c0 + X2 * u * max(wid(v), .01) + Y * (lerp(.55, -.68, v) + .05 * (1 - u * u) * (v < .05)) + F * (.085 * (1 - u * u) * np.sin(np.pi * min(v + .12, 1)) - .02)); C.append(mix(blue * (1.15 if (j // 4 + (i > 4)) % 2 else .8), (.33, .34, .34), .15 + .5 * r.random() ** 3))
        G.append(row)
    s.shell(G, "shield", blue, METAL, edge=light(steel, .3), thick=.020, C=np.clip(A(C), 0, 1), out=F); s.tube([tuple(p + F * .004) + (.015,) for p in [g[0] for g in G] + [g[-1] for g in G[::-1]] + [G[0][q] for q in range(7, -1, -1)]], "shield", steel, light(steel, .2), METAL, sides=6, n=60); sf = lambda x, y: c0 + X2 * x + Y * y + F * (.085 * (1 - (x / .30) ** 2) * np.sin(np.pi * np.clip((.55 - y) / 1.23 + .12, 0, 1)) - .012); [s.tube([tuple(sf((.035 + .165 * q) * np.cos(a0 + 7.4 * q), .10 + (.035 + .185 * q) * np.sin(a0 + 7.4 * q))) + (.0035 + .011 * np.sin(np.pi * min(q * 1.05, 1)) ** .6,) for q in np.linspace(0, 1, 22)], "shield", pale * .9, light(pale, .3), METAL, sides=6, n=44, flat=.6, up=tuple(F)) for a0 in (0, 2.094, 4.189)]                              # three gusts turning about the boss
    s.ball(c0 + Y * .10 + F * .09, (.045, .045, .030), "shield", light(steel, .2), METAL, seg=10, rings=6)
    for i in range(3): p = G[3 + 2 * i][2 + 2 * i] + F * .02; u = unit(F + r.normal(size=3) * .3); s.tube([tuple(p) + (.0065,), tuple(p + u * r.uniform(.14, .26)) + (.0065,)], "shield", (.34, .28, .22), None, BARK, sides=4, n=2)
    return s


def gale_bowman(d):
    """The same wind, forty steps higher."""
    from beasts_biped import revenant_archer
    s = revenant_archer(d, "gale_bowman"); blue, pale = s.c["cape"], V3(.60, .64, .64); W = unit(V3(-.95, .12, -.42)); B, tx = s.tr, s.tx
    for i in range(5): streamer(s, B(1.55 - .06 * i, -.9, (.8 - .4 * i) * tx), W + V3(0, -.30 + .08 * i, -.2), 1.10 + .18 * (i % 3), .20, "torso", blue if i % 2 else dark(blue, .2), mix(blue, pale, .45), .08, 13, .6, (0, 1, -.6), .15)
    for i in range(4): streamer(s, s.hd(-1.2, 1.9 - .5 * i, .3 * (i % 2)), W, .55, .07, "head", pale, blue, .09, 10, .3, (0, 1, 0), .06, 3)
    s.shade((.62, .64, .62), ss(.55, .68, s.noise(9., 7)) * .5); return s


RECIPES = {"hoarback_mammoth": mammoth, "drift_lynx": drift_lynx, "hush_elk": hush_elk, "veilneck": veilneck, "thunderquill": thunderquill, "obsidian_rhino": obsidian_rhino, "lakemaw": lakemaw, "moon_otter": moon_otter,
           "whiteout_owl": whiteout_owl, "storm_skua": storm_skua, "cloud_ray": cloud_ray, "wreckback": wreckback, "sunjar_scarab": sunjar_scarab, "vent_crawler": vent_crawler, "veil_cobra": veil_cobra, "false_lamp": false_lamp, "ysolde_gale": ysolde_gale, "gale_guard": gale_guard, "gale_bowman": gale_bowman}
