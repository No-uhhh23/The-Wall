"""Many-legged monsters: spiders, scorpion, crab, strider, mantis."""
from beast import *
L = Loft


class Bug(Beast):
    def __init__(s, name, d):
        super().__init__(name, d); sh = s.sh; s.P_, s.th, s.hh, s.lr, s.Fm = sh["pairs"], sh["thorax"], sh["hip_h"], sh["leg_r"], sh["femur"]; s.ab = sh["abdomen"]; s.soft = .016; s.fine = (); s.meta["yaw"] = {}; s.meta["mouth_on"] = "head"; s.at_mouth = V3(0, s.hh, s.th * 1.6)
        s.pivot("body", "", (0, s.hh, 0)); s.O = V3(0, s.hh, 0)

    def legs_(s, z=(.7, -.75), fan=(.85, -.85), lift=.8, thick=1., knee=None, spines=5, hair=0, foot=None, col=None, joint=None, kind=CHITIN, x=.7):
        """Coxa, femur up to the knee, shin down, a clawed toe."""
        c = s.c["skin"] if col is None else col; j = s.c["detail"] if joint is None else joint; r = s.lr * thick; F = s.Fm; s.feet = []; T_ = V3(0, 1, 0)
        for i in range(s.P_):
            t = i / max(s.P_ - 1, 1); f = fan[0] + (fan[1] - fan[0]) * t; d = V3(np.cos(f), 0, np.sin(f)); h = s.O + [x * s.th, 0, s.th * (z[0] + (z[1] - z[0]) * t)]; k = h + (d * np.cos(lift) + T_ * np.sin(lift)) * F
            out = (k[1]) / np.tan(1.2) ; e = V3(*(k + d * out)[[0]], 0, (k + d * out)[2]); m = k + (e - k) * .62 + d * .06 * F; a, b = "leg%d*_h" % i, "leg%d*_k" % i
            for sd, sg in (("l", -1), ("r", 1)):
                s.pivot("leg%d%s_h" % (i, sd), "body", h * [sg, 1, 1]); s.pivot("leg%d%s_k" % (i, sd), "leg%d%s_h" % (i, sd), k * [sg, 1, 1]); s.meta["yaw"]["leg%d%s_h" % (i, sd)] = float(f if sg > 0 else np.pi - f)
                s.legs.append(["leg%d%s_h" % (i, sd), "leg%d%s_k" % (i, sd), [float(e[0] * sg), 0., -float(e[2])], float(t), sg])
            q = lambda p, w, u=None: tuple(p) + (w * r, (u or w) * r, (u or w) * r)
            s.use(j, kind, 0, 1); s.add(a, L([q(h - d * .3 * r, 1.5), q(h + (k - h) * .10, 1.45), q(h + (k - h) * .16, 1.0)]), .012)
            s.use(c); s.add(a, L([q(h + (k - h) * .12, .85), q(h + (k - h) * .4 + T_ * .02, 1.25, 1.45), q(h + (k - h) * .8 + T_ * .015, 1.05, 1.15), q(k - (k - h) * .02, .8)]), .01)
            s.use(j); s.add(a, Ball(k, (1.15 * r,) * 3), .012); s.use(mix(c, j, .35)); s.add(b, L([q(k + (m - k) * .04, .7), q(k + (m - k) * .35 + d * .012, 1.0, 1.1), q(m, .72)]), .01)
            s.use(j); s.add(b, L([q(m - (m - k) * .04, .85), q(m + (e - m) * .15, .7), q(m + (e - m) * .85, .42)]), .008)
            s.spike(e + (m - e) * .16, unit(e - m), .5 * r, np.linalg.norm(e - m) * .17, b, foot if foot is not None else dark(j, .3), dark(j, .5), mirror=True); n = unit(np.cross(k - h, T_))
            for w in range(spines):
                u = .22 + .68 * w / max(spines - 1, 1); p = k + (m - k) * u; o = unit(d + n * (.7 if w % 2 else -.7) + T_ * .2); s.spike(p + o * r * .7, o - T_ * .5, r * .22, r * (2.3 - u), b, j, light(j, .3), mirror=True, sides=4, n=4)
                if w < 3: p = h + (k - h) * (.35 + w * .2); s.spike(p + unit(np.cross(n, k - h)) * r * 1.0 * (1 if np.cross(n, k - h)[1] > 0 else -1), T_ + d * .3, r * .26, r * 1.7, a, j, light(j, .3), mirror=True, sides=4, n=4)
            s.feet.append(e)
        s.use(c, kind, 0, 0)

    def go(s, h=.0115, tris=7000, back=None, top=None, front=None):
        fx = max(e[0] for e in s.feet) + .08; fz = max(e[2] for e in s.feet) + .1; bz = min(e[2] for e in s.feet) - .1; ky = s.hh + s.Fm * .8
        s.sculpt(h, (-.02, -.03, min(bz, back or 0)), (fx, max(ky + .15, top or 0), max(fz, front or 0))); s.tris = tris; N = s.N; b = s.isin("body", "abdomen", "head"); s.shade(s.c["belly"], ss(-.1, -.8, N[:, 1]) * b * .6); return s

    def bristles(s, n, ln, r, col, tip=None, where=None, **k): s.tufts(n, where or (lambda P, N, b: (N[:, 1] > -.5) * 1.), ln, r, col, tip, lift=k.pop("lift", 1.1), flow=k.pop("flow", lambda p, n: (0, -.2, -1)), **k)

    def spider_face(s, big=1.):
        th = s.th; h = s.O + [0, .05 * th, 1.05 * th]; s.pivot("head", "body", h); s.h = h; c, j = s.c["skin"], s.c["detail"]; s.use(c, CHITIN); r = th
        s.add("head", L([tuple(h - [0, 0, .25 * r]) + (.55 * r, .45 * r, .42 * r), tuple(h + [0, .04 * r, .2 * r]) + (.60 * r, .46 * r, .42 * r), tuple(h + [0, .0, .42 * r]) + (.40 * r, .32 * r, .34 * r)]), .02)
        for sd, sg in (("l", -1), ("r", 1)): s.pivot("fang_" + sd, "head", h + [sg * .19 * r, -.18 * r, .42 * r])
        f = h + [.19 * r, -.18 * r, .42 * r]; s.use(j); s.add("fang_*", L([tuple(f + [0, .08 * r, -.05 * r]) + (.14 * r, .16 * r, .16 * r), tuple(f + [.01 * r, -.12 * r, .10 * r]) + (.17 * r, .18 * r, .18 * r), tuple(f + [0, -.34 * r, .10 * r]) + (.10 * r, .11 * r, .11 * r)]), .008); s.use(c)
        s.spike(f + [0, -.38 * r, .10 * r], (-.18, -1, -.1), .075 * r, .42 * r * big, "fang_*", dark(j, .4), (.75, .68, .6), bend=(0, 0, -.12 * r), mirror=True)
        for x in (0, 1):                                                                              # feelers
            p = h + [.40 * r, -.12 * r, .30 * r]
        s.tube([tuple(p) + (.07 * r,), tuple(p + [.12 * r, .06 * r, .35 * r]) + (.075 * r,), tuple(p + [.10 * r, -.35 * r, .58 * r]) + (.05 * r,), tuple(p + [.04 * r, -.62 * r, .60 * r]) + (.012 * r,)], "head", c, j, CHITIN, sides=6, n=8, mirror=True)
        e = lambda x, y, z, q: s.eye(h + V3(x, y, z) * r, q * r, (x, y * .5, .6), pupil=None)
        e(.13, .26, .50, .115); e(.33, .24, .40, .085); e(.40, .36, .16, .060); e(.17, .42, .32, .055); s.at_mouth = h + [0, -.15 * r, .7 * r]


def abdomen(s, tilt=.25, fat=1., rings=0):
    A_ = s.ab; th = s.th; p = s.O + [0, .15 * th, -.95 * th]; s.pivot("abdomen", "body", p); s.ap = p; s.use(s.c["skin"], CHITIN, 0, 0); up = np.sin(tilt); X, Y, Z = A_
    q = lambda z, y, w: tuple(p + [0, y * Y + up * z * Z * .5, -z * Z]) + (X * w * fat, Y * w * fat, Y * w * fat * .92)
    s.add("abdomen", L([q(-.12, -.1, .22), q(.12, .05, .30), q(.45, .20, .82), q(.95, .30, 1.), q(1.45, .26, .82), q(1.80, .12, .42), q(1.95, .05, .14)]), .02)
    s.use(s.c["detail"]); s.add("abdomen", L([q(1.80, .0, .16), q(2.02, -.02, .08)]), .01); s.use(s.c["skin"]); s.ac = p + [0, .28 * Y + up * .45 * Z, -.95 * Z]
    return s


def carapace(s, w=1., h=.62, l=1.08):
    th = s.th; s.use(s.c["skin"], CHITIN); O = s.O; s.add("body", L([tuple(O + [0, 0, -1.0 * th * l]) + (.45 * th * w, h * .55 * th, .40 * th), tuple(O + [0, .04, -.45 * th * l]) + (.92 * th * w, h * 1.05 * th, .52 * th), tuple(O + [0, .04, .25 * th * l]) + (.96 * th * w, h * 1.1 * th, .52 * th), tuple(O + [0, .02, .95 * th * l]) + (.60 * th * w, h * .8 * th, .42 * th)]), .02)
    for a in (.55, 1.0, 1.5): s.add("body", L([(0.03, O[1] + h * 1.10 * th, -.18 * th, .02, .028, .02), (np.sin(a) * .55 * th * w, O[1] + h * .98 * th, (-.18 + np.cos(a) * .55) * th, .022, .03, .02), (np.sin(a) * .9 * th * w, O[1] + h * .35 * th, (-.18 + np.cos(a) * .95) * th, .015, .02, .02)]), .03)      # ridges out to each leg


def gloomweaver(d):
    """Black velvet, and on its back the pale face of something it has eaten. It carries next year's brood along in silk."""
    s = Bug("gloomweaver", d); carapace(s); s.spider_face(1.25); abdomen(s, .35, 1.05); s.legs_(spines=6); s.go(.0118, 7000, -1.5, 1.35); P, N = s.P, s.N; r = s.rng; b = s.isin("abdomen"); q = (P - s.ac) / s.ab; x, z = np.abs(q[:, 0]), -q[:, 2]; up = ss(.05, .35, N[:, 1])
    s.mottle((.15, .12, .17), 4., .5, .66, .5, s.isin("abdomen", "body", "head")); bone = V3(.74, .68, .57); wob = (s.noise(9.) - .5) * .10
    face = ss(.07, -.02, np.hypot(x / .50, (z - .12) / .44) - 1 + wob) + ss(.05, -.02, np.maximum(x - .27 + .12 * (z - .5), np.abs(z - .60) - .20) + wob * .4); s.shade(bone, b * up * np.clip(face, 0, 1) * .92)          # brow and jaw
    holes = ss(1.12, .88, np.hypot((x - .21) / .145, (z - .20 - (x - .21) * .35) / .15) + wob) + ss(1.1, .85, np.hypot(x / .055, (z - .43) / .085)) + ss(.55, .8, np.abs(np.mod(x * 10., 1) - .5) * 2) * (z > .55) * (z < .76) * (x < .24); s.shade((.07, .055, .07), b * up * np.clip(holes, 0, 1))
    s.shade(bone * .8, b * ss(.55, .95, s.noise(16.)) * ss(.6, 1.1, z) * .6); s.shade((.42, .34, .34), s.isin("leg") * ss(.86, .97, np.sin(P[:, 1] * 27)) * .75)
    silk = V3(.80, .77, .70)
    for x_, y_, z_, w in ((.26, -.52, -.55, .15), (-.30, -.50, -.90, .17), (.10, -.70, -1.10, .13), (-.06, -.62, -.40, .11)):          # the brood, wrapped and slung under
        at = s.ap + V3(x_, y_ * s.ab[1] * 1.15, z_ * s.ab[2]); s.ball(at, (w * .86, w, w * .86), "abdomen", silk * .92, SKIN, seg=10, rings=7)
        for k in range(5): a = r.uniform(0, 6.28); u = unit(V3(np.cos(a), r.uniform(-.5, .5), np.sin(a))); v = unit(np.cross(u, r.normal(size=3))); s.tube([tuple(at + (u * np.cos(g) * [.86, 1, .86] + v * np.sin(g) * [.86, 1, .86]) * w * 1.02) + (.006,) for g in np.linspace(0, 5.2, 9)], "abdomen", light(silk, .4), None, SKIN, sides=3, n=11)
        for k in range(3): s.tube([tuple(at + V3(r.uniform(-.4, .4), .8, r.uniform(-.4, .4)) * w) + (.006,), tuple(at + V3(r.normal() * .06, w + .20, r.normal() * .08)) + (.003,)], "abdomen", silk, None, SKIN, sides=3, n=3)
    s.bristles(620, .075, .0050, (.13, .11, .14), (.44, .38, .42), lambda P, N, b: s.isin("abdomen") * (N[:, 1] > -.4) * (1 - up * np.clip(face, 0, 1)) + s.isin("leg", "body") * .8, lift=.8); return s


def shardling(d):
    """A geode that got up. Dull river stone outside, and where the back has split the violet hollow shows."""
    s = Bug("shardling", d); ice = s.c["detail"]; carapace(s, 1.0, .66); s.spider_face(1.0); abdomen(s, .45, 1.0); X, Y, Z = s.ab; o = s.ac; r = s.rng
    for k in range(9): a = r.uniform(-1.5, 1.5); v = r.uniform(-.6, 1.1); n = unit(V3(np.sin(a) * np.cos(v), np.cos(a) * np.cos(v), -np.sin(v))); s.use(mix(s.c["skin"], (.46, .42, .38), r.random()), STONE); s.add("abdomen", Rock(o + n * [X, Y, Z] * .80, V3(.17, .13, .17) * r.uniform(.8, 1.15), r, 10), .03)
    s.use((.22, .13, .32), STONE); s.add("abdomen", Ball(o + V3(.0, .72 * Y, -.02), (.72 * X, .74 * Y, .86 * Z)), .012, cut=True); s.use(s.c["skin"], STONE)
    s.legs_(spines=3, thick=1.2, foot=dark(ice, .3), kind=STONE, joint=(.27, .22, .28)); s.go(.0112, 6500, -1.3, 1.1); P, N = s.P, s.N; q = (P - o - V3(0, .72 * Y, -.02)) / [.72 * X, .74 * Y, .86 * Z]; d_ = np.linalg.norm(q, axis=1); ab = s.isin("abdomen")
    s.shade((.83, .80, .76), ab * ss(1.30, 1.22, d_) * ss(1.10, 1.14, d_) * (P[:, 1] > o[1] + .1 * Y) * .9); s.shade((.46, .30, .52), ab * ss(1.14, 1.10, d_) * ss(1.03, 1.06, d_) * .9); s.mottle((.22, .205, .20), 6., .52, .66, .65, 1 - (d_ < 1.05) * ab); s.mottle((.52, .50, .38), 13., .62, .70, .6, ss(.2, .7, N[:, 1]) * (d_ > 1.3), 5)
    inn = np.where(ab & (d_ < 1.06))[0]
    for i in r.choice(inn, 46):                                                    # the lining: every point leans to the middle
        t = unit(o + V3(0, 1.15 * Y, 0) - P[i]); s.crystal(P[i] - t * .02, t + N[i] * .5 + r.normal(size=3) * .16, r.uniform(.020, .040), r.uniform(.09, .20), "abdomen", mix(dark(ice, .25), (.70, .52, .80), r.random() ** 2), (.90, .80, .95), sides=6 if i % 3 else 5)
    for k in range(3): s.crystal(o + V3((k - 1) * .10, -.05 * Y, (k % 2) * .12 - .08), V3((k - 1) * .25, 1, -.15 + .15 * k), .052 - .008 * k, .46 - .07 * k, "abdomen", mix(ice, (.62, .44, .76), .4), (.94, .86, .98), sides=6)
    for i in range(s.P_): k = s.pivots["leg%dr_k" % i][1]; s.crystal(k + [0, .01, 0], V3(.2, 1, 0) + r.normal(size=3) * .2, .020, .10, "leg%d*_h" % i, dark(ice, .1), mirror=True); s.crystal(k + [.02, .0, .02], V3(.5, .8, .4), .014, .07, "leg%d*_h" % i, ice, mirror=True)
    return s


def fen_strider(d):
    """Dressed like a heron, and as patient: slate back, white throat, black crest, and the marsh still hanging off its elbows."""
    s = Bug("fen_strider", d); carapace(s, .95, .75, 1.1); s.spider_face(1.45); abdomen(s, .65, 1.0); s.legs_(lift=.78, spines=5, thick=1.08); s.go(.0125, 6500, -1.5, 1.9); P, N = s.P, s.N; r = s.rng; g = s.c["belly"]; k = s.c["detail"]; core = s.isin("abdomen", "body", "head"); x = np.abs(P[:, 0])
    s.shade((.40, .47, .53), core * ss(.3, .9, N[:, 1]) * ss(.4, .6, s.noise(5., 3)) * .7); s.shade(g, core * ss(.1, -.35, N[:, 1])); edge = ss(.10, .0, np.abs(N[:, 1] - .02)); s.shade(k, core * edge * .9)               # black line between slate and white
    s.shade(k, s.isin("abdomen", "body") * ss(.035, .015, np.abs(x - .055)) * ss(.4, .8, N[:, 1])); drop = s.isin("abdomen") * ss(-.1, -.4, N[:, 1]) * ss(.60, .66, s.noise(17.)); s.shade(k, drop * .85)          # crown stripes, a streaked breast
    y = P[:, 1]; legs = s.isin("leg"); s.shade((.46, .27, .18), legs * ss(.55, .85, np.sin(y * 9.5 + 1)) * .8); s.shade(g, legs * ss(.93, .985, np.sin(y * 9.5 - .9)))
    w = V3(.27, .33, .12)
    for i in range(s.P_):                                                          # weed curtains, wettest at the knee
        h, kn = s.pivots["leg%dr_h" % i][1], s.pivots["leg%dr_k" % i][1]
        for sg, sd in ((1, "r"), (-1, "l")):
            for j in range(9):
                t = r.uniform(.45, 1.); p = (h + (kn - h) * t) * [sg, 1, 1]; l = r.uniform(.12, .40) * (.5 + t * .6); c = mix(w, (.44, .42, .18), r.random() * .7); s.tube([tuple(p + V3(0, .02, 0)) + (.016,), tuple(p + V3(r.normal() * .02, -l * .5, r.normal() * .02)) + (.013,), tuple(p + V3(r.normal() * .04, -l, r.normal() * .04)) + (.002,)], "leg%d%s_h" % (i, sd), dark(c, .25), c, SKIN, sides=4, n=5, flat=.25, up=(0, 0, 1))
    hd = s.pivots["head"][1]
    for i in range(5): u = i / 4; s.tube([tuple(hd + V3((u - .5) * .10, .10, -.02)) + (.012,), tuple(hd + V3((u - .5) * .20, .33, -.20 - .05 * (i % 2))) + (.009,), tuple(hd + V3((u - .5) * .34, .36, -.46 - .08 * (i % 2))) + (.001,)], "head", k, (.30, .32, .36), SKIN, sides=5, n=8, flat=.5)      # the crest
    s.bristles(200, .09, .0045, None, (.62, .62, .56), lambda P, N, b: s.isin("leg") * 1.); s.tufts(90, lambda P, N, b: s.isin("abdomen") * ss(-.1, -.5, N[:, 1]), .17, .012, g, light(g, .3), lift=.15, flow=lambda p, n: (0, -1, -.4), flat=.3, kind=SKIN); return s


def pincer(s, at, reach, spread, big, tooth, bones=("claw", "pincer", "finger"), droop=0.):
    """An arm with a real claw: upper arm, wrist, fat palm, fixed and moving finger."""
    th = s.th; c, j = s.c["skin"], s.c["detail"]; r = s.lr; a = s.O + at; e = a + V3(spread, .10 - droop, reach * .55); w = a + V3(spread * .55, -.02 - droop, reach); B = big
    for sd, sg in (("l", -1), ("r", 1)): M = V3(sg, 1, 1); s.pivot("claw_" + sd, "body", a * M); s.pivot("pincer_" + sd, "claw_" + sd, w * M); s.pivot("finger_" + sd, "pincer_" + sd, (w + [-.10 * B, .02, .52 * B]) * M)
    q = lambda p, x, y=None: tuple(p) + (x, y or x, y or x); s.use(j, CHITIN, 0, 0); s.add("claw_*", Ball(a, (r * 1.9,) * 3), .02); s.use(c); s.add("claw_*", L([q(a, r * 1.3), q((a + e) / 2 + [0, .02, 0], r * 1.9, r * 2.1), q(e, r * 1.45)]), .012); s.use(j); s.add("claw_*", Ball(e, (r * 1.7,) * 3), .012); s.use(c); s.add("claw_*", L([q(e, r * 1.3), q((e + w) / 2 + [.02, .02, 0], r * 1.8, r * 2.0), q(w, r * 1.3)]), .012)
    s.add("pincer_*", L([q(w, r * 1.2), q(w + [.02, .01, .16 * B], .17 * B, .15 * B), q(w + [.03, .01, .40 * B], .23 * B, .185 * B), q(w + [.02, .0, .60 * B], .17 * B, .13 * B)]), .015); s.use(mix(c, j, .5)); s.add("pincer_*", L([q(w + [.10 * B, .0, .52 * B], .10 * B, .11 * B), q(w + [.17 * B, -.005, .80 * B], .075 * B, .085 * B), q(w + [.08 * B, -.01, 1.10 * B], .02 * B, .025 * B)]), .015)
    f = w + [-.10 * B, .02, .52 * B]; s.add("finger_*", L([q(f, .085 * B, .10 * B), q(f + [-.09 * B, .02, .26 * B], .07 * B, .085 * B), q(f + [.06 * B, .0, .56 * B], .018 * B, .022 * B)]), .01)
    for k in range(5): u = k / 4; s.spike(w + [(.115 - .03 * u) * B + .02 * B * (1 - 4 * (u - .5) ** 2), 0, (.62 + .36 * u) * B], (-1, 0, .1), .022 * B, .05 * B, "pincer_*", tooth, mirror=True, sides=4, n=3); s.spike(f + [(-.055 + .02 * u) * B, .01, (.12 + .32 * u) * B], (1, 0, .1), .022 * B, .05 * B, "finger_*", tooth, mirror=True, sides=4, n=3)
    for k in range(4): s.spike(w + [.16 * B, .10 * B, (.18 + .13 * k) * B], (.8, .8, -.2), .03 * B, .08 * B, "pincer_*", j, light(j, .3), mirror=True, sides=5, n=4)
    s.use(c)


def dune_stinger(d):
    s = Bug("dune_stinger", d); th = s.th; O = s.O; c, j = s.c["skin"], s.c["detail"]; carapace(s, 1.05, .55, 1.15); h = O + [0, .02, 1.0 * th]; s.pivot("head", "body", h); s.add("head", L([tuple(h - [0, 0, .3 * th]) + (.62 * th, .34 * th, .3 * th), tuple(h + [0, 0, .1 * th]) + (.55 * th, .30 * th, .28 * th), tuple(h + [0, -.02, .28 * th]) + (.34 * th, .18 * th, .2 * th)]), .02)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("fang_" + sd, "head", h + [sg * .15 * th, -.08 * th, .28 * th])
    s.use(j); s.add("fang_*", L([tuple(h + V3(.16, -.08, .22) * th) + (.10 * th,) * 3, tuple(h + V3(.17, -.10, .48) * th) + (.085 * th,) * 3, tuple(h + V3(.10, -.12, .68) * th) + (.02 * th,) * 3]), .008); s.eye(h + V3(.10, .30, .12) * th, .07 * th, (.3, .8, .5), pupil=None); s.eye(h + V3(.44, .16, .20) * th, .045 * th, (.8, .4, .5), pupil=None); s.at_mouth = h + [0, -.05, .4 * th]
    X, Y, Z = s.ab; p = O + [0, .10 * th, -.95 * th]; s.pivot("abdomen", "body", p); p0 = p; s.use(c, CHITIN)
    for k in range(6): t = k / 5; q = p - [0, -.02 * np.sin(t * 3), Z * (.06 + 1.62 * t)]; w = X * (.92 + .16 * np.sin(t * 3.1) - .38 * t); s.add("abdomen", L([tuple(q + [0, 0, .11]) + (w * .86, Y * .80, Y * .7), tuple(q) + (w, Y * 1.0, Y * .75), tuple(q - [0, 0, .095]) + (w * 1.02, Y * 1.06, Y * .7), tuple(q - [0, 0, .12]) + (w * .8, Y * .7, Y * .6)]), .006)
    at = p + [0, .2 * Y, -1.72 * Z]; par = "abdomen"; ang = 2.75; s.T = [at]                         # the tail, arched over the back
    for k in range(5):
        r = X * (.40 - .035 * k); ln = Z * .44; e = at + V3(0, np.sin(ang), np.cos(ang)) * ln; key = "tail%d" % k; s.pivot(key, par, at); D = unit(e - at); s.use(c); s.add(key, L([tuple(at + D * .01) + (r * .62,) * 3, tuple(at + D * ln * .35) + (r * .95, r * 1.0, r * .9), tuple(at + D * ln * .78) + (r * .98, r * 1.08, r * .9), tuple(e - D * .01) + (r * .66,) * 3]), .005); nn = V3(0, -D[2], D[1]); nn = nn * (1 if k < 2 else 1)
        for u in (.35, .75): s.spike(at + D * ln * u + V3(.5 * r, 0, 0) - V3(0, D[2], -D[1]) * r * .8, V3(.4, -D[2], D[1]), r * .16, r * .55, key, j, mirror=True, sides=4, n=3)
        at = e; par = key; ang -= .52; s.T.append(e)
    D = V3(0, np.sin(ang), np.cos(ang)); s.use(mix(c, j, .5)); s.add(par, Ball(at + D * .10, (X * .30, X * .33, X * .40)), .012); b = at + D * .20; s.spike(b, D + V3(0, .35, 0), X * .13, Z * .52, par, dark(j, .2), (1, .72, .30), bend=(0, -.14, .02), n=8, sides=7); s.use(c)
    pincer(s, V3(.55 * th, 0, .9 * th), s.Fm * .95, .20, .50, j); s.legs_(z=(.55, -.8), fan=(.55, -1.0), lift=.75, spines=4, thick=1.05); s.go(.0112, 8500, -2.15, 1.75, 1.4); P, N = s.P, s.N; b = s.isin("abdomen", "tail", "body", "head"); sand = V3(.80, .64, .43)
    s.mottle((.20, .125, .085), 4.5, .48, .64, .7); s.shade(sand, b * ss(.86, 1., s.open) * ss(0, .6, N[:, 1]) * .5); s.shade(sand, s.isin("leg", "claw", "pincer", "finger") * ss(.90, 1., s.open) * .35); s.shade(dark(c, .6), (1 - s.open) * .9 * b); s.shade(sand * .92, b * ss(.66, .74, s.noise(7., 4)) * ss(.6, .9, N[:, 1]) * .4); s.shade((.34, .13, .06), s.isin("pincer", "finger") * ss(.9, 1.35, P[:, 2]) * .8)
    for k in range(-3, 6):                                                          # plate over plate, the hind edge worn pale by the sand
        if k < 0: t = (k + 3) / 3; zc = O[2] + .55 * th - t * 1.15 * th; w, hy, bn, y0 = th * (.80 + .26 * np.sin(t * 2.6)), .60 * th, "body", O[1] + .02
        else: t = k / 5; zc = p0[2] - Z * (.06 + 1.62 * t); w = X * (.92 + .16 * np.sin(t * 3.1) - .38 * t) * 1.06; hy, bn, y0 = Y * 1.10, "abdomen", p0[1] + .02 * np.sin(t * 3)
        G_ = [[(np.sin(a) * w * (1 + .05 * v), y0 + hy * np.cos(a) * (.98 + .10 * v), zc + .12 - .27 * v - .05 * np.cos(a * 1.5) * v + .012 * np.sin(a * 13 + k * 2) * v) for a in np.linspace(-1.4, 1.4, 13)] for v in np.linspace(0, 1, 5)]; C_ = np.array([mix(c, (.17, .11, .08), r_) * (.8 + .5 * v) for v in np.linspace(0, 1, 5) for r_ in np.linspace(0, 1, 13) * 0 + .5]); C_[-13:] = sand * .95; C_[-26:-13] = mix(c, sand, .22); s.shell(G_, bn, c, CHITIN, C=np.clip(C_, 0, 1))
    G = D; s.ball(at + G * .10 + V3(0, 0, .01), (X * .27, X * .29, X * .36), par, (.93, .56, .16), 0, surf="crystal", seg=12, rings=8); r = s.rng                               # you can see the venom move
    for k in range(4):                                                             # and the ones who came before you: a broken spear and two arrows
        p = [V3(.12, .0, -.35), V3(-.16, .0, -.62), V3(-.05, .0, .10), V3(.20, 0, -.85)][k] * [1, 1, 1] + O; i = np.argmin(np.linalg.norm((P - p) * [1, .15, 1], axis=1) + (N[:, 1] < .3) * 9); u = unit(V3([.5, -.6, .2, .7][k], 1, -.55)); l = [.52, .30, .26, .22][k]; w = .017 if k == 0 else .008
        s.tube([tuple(P[i] - u * .03) + (w,), tuple(P[i] + u * l) + (w * .95,)], s.dom[i], (.40, .30, .20), (.56, .45, .32), BARK, sides=6, n=4)
        if k: [s.sheet([[P[i] + u * (l - .085) + q * 0, P[i] + u * l * .99], [P[i] + u * (l - .095) + q * .028, P[i] + u * (l - .01) + q * .030]], s.dom[i], (.60, .22, .16), (.72, .60, .46)) for q in (unit(np.cross(u, [1, 0, .3])), -unit(np.cross(u, [1, 0, .3])), unit(np.cross(u, [0, .3, 1])))]
    s.bristles(260, .06, .0045, j, (.86, .68, .45), lambda P, N, b: s.isin("leg", "claw", "pincer", "tail") * 1.); return s


def mudclaw_crab(d):
    s = Bug("mudclaw_crab", d); th = s.th; O = s.O; c, j = s.c["skin"], s.c["detail"]; s.use(c, CHITIN); s.pivot("head", "body", O + [0, .02, .62 * th]); s.pivot("abdomen", "body", O + [0, 0, -.8 * th])
    s.add("body", L([tuple(O + [0, .0, -.95 * th]) + (.70 * th, .30 * th, .34 * th), tuple(O + [0, .05, -.45 * th]) + (1.12 * th, .62 * th, .46 * th), tuple(O + [0, .05, .15 * th]) + (1.34 * th, .68 * th, .48 * th), tuple(O + [0, .02, .62 * th]) + (1.08 * th, .44 * th, .40 * th), tuple(O + [0, .0, .82 * th]) + (.72 * th, .18 * th, .28 * th)]), .02); s.add("abdomen", L([tuple(O + [0, -.06, -.8 * th]) + (.5 * th, .2 * th, .2 * th), tuple(O + [0, -.12, -1.02 * th]) + (.34 * th, .14 * th, .14 * th)]), .03)
    for x, z, r in ((.0, -.25, .34), (.0, .25, .26), (.45, .05, .30), (.45, -.45, .24), (.85, .0, .22), (.80, .38, .18)): s.add("body", Ball(O + V3(x, .62 - x * x * .32 - max(abs(z) - .2, 0) * .3, z) * th, (r * th, .16 * th, r * th * .85)), .03)       # knobbly shell
    for k in range(7): a = .30 + k * .26; s.spike(O + V3(np.sin(a) * 1.28, .10, np.cos(a) * .80 + .02) * th, (np.sin(a), .1, np.cos(a)), .06 * th, .24 * th, "body", light(j, .15), light(j, .5), mirror=True)
    h = O + [0, .05, .72 * th]
    s.use(j); s.add("head", L([tuple(h + V3(.0, -.10, .0) * th) + (.45 * th, .20 * th, .26 * th), tuple(h + V3(0, -.14, .16) * th) + (.36 * th, .13 * th, .20 * th)]), .02)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("fang_" + sd, "head", h + [sg * .12 * th, -.12 * th, .18 * th])
    s.add("fang_*", L([tuple(h + V3(.13, -.05, .16) * th) + (.10 * th, .09 * th, .09 * th), tuple(h + V3(.12, -.30, .22) * th) + (.08 * th, .07 * th, .07 * th), tuple(h + V3(.05, -.44, .20) * th) + (.02 * th,) * 3]), .008); s.use(c)
    s.tube([tuple(h + V3(.30, .10, .02) * th) + (.055 * th,), tuple(h + V3(.33, .42, .10) * th) + (.05 * th,), tuple(h + V3(.34, .60, .14) * th) + (.06 * th,)], "head", c, j, CHITIN, sides=7, n=6, mirror=True); s.eye(h + V3(.34, .70, .15) * th, .10 * th, (.2, .2, 1), pupil="bar")
    for x, l in ((.10, .8), (.16, .6)): s.tube([tuple(h + V3(x, .05, .1) * th) + (.02 * th,), tuple(h + V3(x * 2.4, .45, .5) * th) + (.014 * th,), tuple(h + V3(x * 5, .5, .5 + l) * th) + (.002,)], "head", j, None, CHITIN, sides=5, n=8, mirror=True)
    s.at_mouth = h + [0, -.05, .25 * th]; pincer(s, V3(.85 * th, -.02, .60 * th), .36, .22, .78, light(j, .55)); s.legs_(z=(.25, -.75), fan=(.25, -.75), lift=.70, thick=1.15, spines=3, x=1.0); s.go(.0118, 7500, -1.2, 1.1, 1.75); mud = V3(.22, .17, .12); P, N = s.P, s.N; r = s.rng; b = s.isin("body")
    s.mottle((.42, .40, .22), 5., .48, .62, .7, b * ss(0, .5, N[:, 1])); s.mottle((.15, .15, .12), 7., .54, .64, .7, 1., 3); s.shade((.62, .58, .44), b * ss(.8, 1, s.open) * ss(.3, .9, N[:, 1]) * .45); s.shade(s.c["belly"], b * ss(-.2, -.7, N[:, 1]) * .8); s.shade(mud, ss(.34, .02, P[:, 1] + (s.noise(9.) - .5) * .2) * .9); s.shade((.54, .33, .20), s.isin("leg") * ss(.55, .9, np.sin(P[:, 1] * 24)) * .45)
    crack = [V3(-.62, 0, .34), V3(-.40, 0, .10), V3(-.48, 0, -.12), V3(-.22, 0, -.36), V3(-.26, 0, -.62)]                       # an old blow that healed
    dd = np.full(len(P), 9.)
    for q0, q1 in zip(crack[:-1], crack[1:]): A0, A1 = (O + q0 * th)[[0, 2]], (O + q1 * th)[[0, 2]]; ab = A1 - A0; tt = np.clip((P[:, [0, 2]] - A0) @ ab / (ab @ ab), 0, 1); dd = np.minimum(dd, np.linalg.norm(P[:, [0, 2]] - A0 - tt[:, None] * ab, axis=1))
    s.shade((.72, .66, .52), b * (N[:, 1] > .2) * ss(.040, .024, dd) * .8); s.shade((.06, .055, .05), b * (N[:, 1] > .2) * ss(.017, .010, dd)); top = np.where(b & (N[:, 1] > .5))[0]
    for c0 in r.choice(top, 5):                                                    # barnacles keep together
        for i in np.argsort(np.linalg.norm(P - P[c0], axis=1) + r.uniform(0, .07, len(P)))[:5]: q = r.uniform(.016, .036); s.tube([tuple(P[i] - N[i] * .01) + (q,), tuple(P[i] + N[i] * q * 1.2) + (q * .55,), tuple(P[i] + N[i] * q * 1.12) + (q * .3,)], "body", (.56, .53, .46), (.78, .75, .66), STONE, sides=7, n=4, ridge=.12)
    back = top[(P[top, 2] < O[2] - .1 * th)]
    for c0 in r.choice(back, 3):                                                   # and the riverbank it was asleep under
        for k in range(8):
            i = np.argsort(np.linalg.norm(P - P[c0], axis=1))[r.integers(0, 60)]; u = unit(V3(r.normal() * .22, 1, -.15 + r.normal() * .2)); l = r.uniform(.28, .62); m = P[i] + u * l * .6 + V3(0, 0, -.02); e = P[i] + u * l + V3(r.normal() * .06, -.02, -.10 * l); cc = mix((.36, .40, .16), (.62, .54, .28), r.random()); s.tube([tuple(P[i] - u * .02) + (.012,), tuple(m) + (.010,), tuple(e) + (.002,)], "body", dark(cc, .35), cc, SKIN, sides=4, n=6, flat=.35)
            if k < 2: s.tube([tuple(m) + (.004,), tuple(m + u * .10) + (.021,), tuple(m + u * .20) + (.020,), tuple(m + u * .25) + (.003,)], "body", (.26, .16, .10), (.34, .22, .13), FUR, sides=7, n=8)
    s.tufts(90, lambda P, N, b_: b * ss(.45, .05, np.abs(N[:, 1])), .15, .014, (.14, .19, .09), (.34, .38, .16), lift=.2, flow=lambda p, n: (p[0], -.9, -.3), flat=.3, kind=SKIN)
    s.regrow(["pincer_r", "finger_r"], s.pivots["pincer_r"][1], 1.42, (.80, .73, .58), .86); s.regrow(["pincer_l", "finger_l"], s.pivots["pincer_l"][1], .72); return s


def glassblade_mantis(d):
    s = Bug("glassblade_mantis", d); th = s.th; O = s.O; c, j, ice = s.c["skin"], dark(s.c["skin"], .45), s.c["detail"]; s.use(c, CHITIN); N0 = O + [0, .62, .42]; h = O + [0, .70, .52]; q = lambda p, w, u=None: tuple(p) + (w, u or w, u or w)
    s.add("body", L([q(O + [0, -.02, -.34], .12, .13), q(O + [0, .02, -.10], .19, .17), q(O + [0, .12, .12], .16, .15), q(O + [0, .34, .28], .095, .10), q(O + [0, .56, .38], .125, .12), q(N0, .07)]), .025); s.add("body", L([(.03, O[1] + .62, .30, .012, .02, .02), (.05, O[1] + .36, .175, .012, .02, .02), (.06, O[1] + .18, -.06, .012, .02, .02)]), .02)
    s.pivot("head", "body", N0); s.fine = ("head",); s.use(c); s.add("head", L([q(h + [0, .07, -.05], .13, .07), q(h + [0, .02, .03], .135, .085), q(h + [0, -.09, .09], .06, .06), q(h + [0, -.17, .10], .028, .035)]), .02); s.add("head", L([q(N0, .05), q(h, .05)]), .03); e = h + [.135, .055, .02]; s.use(j); s.add("head", Ball(e, (.075, .10, .085)), .02); s.ball(e + [.020, .012, .014], (.072, .100, .080), "head", (.050, .062, .060), CHITIN, seg=14, rings=9, flat=True, mirror=True); s.ball(e + [.074, .030, .052], (.012, .020, .012), "head", (1, 1, 1), surf="eye", seg=6, rings=4, mirror=True); s.use(c); s.add("head", L([q(e + [-.075, .055, .085], .014, .016), q(e + [.01, .105, .060], .018, .020), q(e + [.075, .085, -.01], .010, .012)]), .012)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("fang_" + sd, "head", h + [sg * .03, -.17, .11])
    s.spike(h + [.03, -.165, .11], (-.1, -1, .15), .018, .10, "fang_*", j, ice, bend=(-.02, 0, 0), mirror=True); s.at_mouth = h + [0, -.18, .15]
    s.tube([tuple(h + [.045, .11, .02]) + (.010,), tuple(h + [.12, .36, .10]) + (.007,), tuple(h + [.26, .52, .02]) + (.005,), tuple(h + [.40, .56, -.14]) + (.0015,)], "head", j, ice, CHITIN, sides=5, n=12, mirror=True); s.eye(h + [.03, .115, .06], .018, (.2, 1, .5), pupil=None)
    X, Y, Z = s.ab; p = O + [0, .02, -.30]; s.pivot("abdomen", "body", p)
    for k in range(7): t = k / 6; g = p + [0, .05 * np.sin(t * 3) + .16 * t * t, -Z * (.08 + 1.55 * t)]; w = X * (.55 + .5 * np.sin(.4 + t * 2.4)) * (1 - .25 * t); s.use(mix(c, s.c["belly"], .25 * (k % 2))); s.add("abdomen", L([q(g + [0, 0, .09], w * .9, Y * .72 * w / X), q(g, w, Y * .95 * w / X), q(g - [0, -.01, .10], w * 1.05, Y * 1.0 * w / X), q(g - [0, 0, .125], w * .7, Y * .6 * w / X)]), .006)
    # folded glass wings along the back
    for lay, (l_, w_) in enumerate(((1.12, .17), (.95, .13))):
        G = [[p + V3(.03 + .02 * lay + v * w_ * np.sin(.35 + u * 2.4), .16 + .05 * lay + .10 * np.sin(u * 1.4) - v * .10, .16 - u * l_) for v in np.linspace(0, 1, 5)] for u in np.linspace(0, 1, 9)]; s.sheet(np.array(G).transpose(1, 0, 2), "abdomen", mix(ice, c, .3), light(ice, .3), mirror=True)
    # reaping arms: a long coxa, a thorned femur, a blade of glass
    a = O + [.10, .52, .40]; el = a + [.17, -.30, .16]; w = el + [.03, .34, .28]; tip = w + [-.05, -.62, .34]
    for sd, sg in (("l", -1), ("r", 1)): M = V3(sg, 1, 1); s.pivot("claw_" + sd, "body", a * M); s.pivot("finger_" + sd, "claw_" + sd, el * M); s.pivot("pincer_" + sd, "finger_" + sd, w * M)
    s.use(c); s.add("claw_*", L([q(a, .055), q((a + el) / 2, .058, .066), q(el, .042)]), .012); s.use(j); s.add("claw_*", Ball(el, (.05,) * 3), .01); s.use(c); s.add("finger_*", L([q(el, .042), q(el + (w - el) * .4, .055, .085), q(w, .04, .045)]), .01); s.use(j); s.add("pincer_*", Ball(w, (.048,) * 3), .01)
    fw = unit(w - el); un = unit(np.cross([1, 0, 0], fw)); un = un if un[2] > 0 else -un
    for k in range(6): u = .15 + .14 * k; s.spike(el + (w - el) * u + un * .06, un + fw * .25, .013, .10 - .008 * k, "finger_*", mix(ice, j, .3), light(ice, .3), mirror=True, sides=4, n=4)
    # the blade: a curved wedge with bevelled faces
    D = tip - w; bl = []; n0 = 11; P, N, I, C = [], [], [], []; sd_ = unit(np.cross(D, un)); bk = unit(np.cross(sd_, D)); bk = bk if bk[2] > 0 else -bk; rows = []
    for k in range(n0): t = k / (n0 - 1); cc = w + D * t + bk * .11 * np.sin(np.pi * t) ; wd = .085 * (1 - t) ** .55 * (.55 + .45 * min(t * 5, 1)) + .002; rows.append((cc + bk * wd * .55, cc - bk * wd * 1.1, .020 * (1 - t) + .001, t))
    for sg in (1, -1):
        for k in range(n0 - 1):
            for q0, q1, sh in ((0, 1, 0), (1, 2, 1)):
                pt = lambda r, z: (r[0], (r[0] * .45 + r[1] * .55) + sd_ * sg * r[2], r[1])[z]; quad = [pt(rows[k], q0), pt(rows[k], q1), pt(rows[k + 1], q1), pt(rows[k + 1], q0)]; nn = unit(np.cross(quad[2] - quad[0], quad[3] - quad[1])); nn = nn if nn @ sd_ * sg > 0 else -nn; b = len(P); P += quad; N += [nn] * 4; I += [[b, b + 1, b + 2], [b, b + 2, b + 3]]; C += [mix(ice, dark(ice, .45), .75 if not sh else 0) if z != 2 else light(ice, .55) for z in ((q0, q1, q1, q0))]
    s.mesh(P, N, I, "pincer_*", ice, 0, cols=np.clip(C, 0, 1), surf="crystal", mirror=True)
    for k in range(5): u = .15 + k * .16; r = rows[int(u * 10)]; s.spike(r[1], -bk + unit(D) * .5, .010, .055, "pincer_*", light(ice, .3), surf="crystal", mirror=True, sides=4, n=3)
    s.legs_(z=(.25, -.80), fan=(.35, -.75), lift=.72, thick=1.1, spines=5); s.go(.0112, 7000, -1.55, 1.85, 1.4); g = s.c["belly"]; P, N = s.P, s.N; r = s.rng; pink = V3(.70, .36, .46); s.shade(g, s.isin("body", "abdomen", "claw", "head") * ss(.45, .9, s.noise(4., 1)) * .7); s.shade((.93, .88, .83), ss(-.1, -.7, N[:, 1]) * .6); s.shade(pink, s.isin("abdomen", "body") * ss(.55, .9, s.open) * .5); s.shade(pink, s.isin("leg") * ss(.75, .95, np.sin(P[:, 1] * 13)) * .7); s.shade((.44, .50, .28), s.isin("body") * ss(.05, .02, np.abs(P[:, 0])) * ss(.3, .7, N[:, 1]) * .8)
    def petal(p, o, up, l, w, bone, mirror=True):                                  # it does not hide among orchids, it is one
        o, up = unit(o), unit(up); x = unit(np.cross(o, up)); G, C = [], []
        for v in np.linspace(-1, 1, 7):
            for u in np.linspace(0, 1, 6): wd = w * np.sin(np.pi * min(.10 + u * .90, 1)) ** .7 * (1 if u < .99 else .15); G.append(p + o * l * u + x * v * wd - up * (.30 * wd * v * v - .10 * l * np.sin(u * 2.4))); vein = (abs(round(v * 3)) % 2 == 1); C.append(mix(mix((.94, .87, .84), pink, ss(.55, 1., u) * .75 + .30 * ss(.25, 0, u)), pink, .30 * vein))
        s.sheet(A(G).reshape(7, 6, 3), bone, (.93, .85, .83), cols=np.clip(A(C), 0, 1), mirror=mirror)
    for i in range(s.P_):
        h, k = s.pivots["leg%dr_h" % i][1], s.pivots["leg%dr_k" % i][1]; f = unit(k - h); dn = unit(np.cross(np.cross(f, [0, 1, 0]), f))
        for u, l in ((.55, .15), (.82, .21)): petal(h + (k - h) * u, dn * -.9 + f * .55, np.cross(f, dn), l, l * .48, "leg%d*_h" % i)
    for a_ in (-1.05, -.35, .35, 1.05): petal(O + V3(np.sin(a_) * .10, .50 + .10 * np.cos(a_), .30), (np.sin(a_) * 1.1, np.cos(a_) * .55 + .25, -.75), (np.sin(a_) * .3, 1, .5), .25, .10, "body", mirror=False)      # a collar of them
    return s


RECIPES = {f.__name__: f for f in (gloomweaver, shardling, fen_strider, dune_stinger, mudclaw_crab, glassblade_mantis)}
