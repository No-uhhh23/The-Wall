"""Four-legged monsters: hounds, boar, bear, ram, stag, aurochs, tortoises, basilisk, toad."""
from beast import *

L = Loft
MOUTH, TOOTH, NOSE = V3(.13, .035, .04), V3(.90, .86, .74), V3(.07, .055, .06)


class Quad(Beast):
    def __init__(s, name, d, **o):
        super().__init__(name, d); sh = s.sh; s.o = o; g = o.get
        s.bx, s.by, s.bz = sh["body"]; s.ll = sh["leg_len"]; s.lr = sh["leg_r"] * g("limb", 1.); s.nk = sh["neck"]; s.hx, s.hy, s.hz = sh["head"]; s.sn = sh["snout"]; s.tl = sh.get("tail", .4)
        s.y0 = s.ll + s.by * .6; s.Hh = s.y0 - s.by * .35; s.hoof = g("hoof", False); s.surf = g("surf", FUR); s.cr = g("cracks", 0.); s.soft = .03 * max(s.bz / .7, .8)
        H, x = s.Hh, s.bx * g("stance", .62); s.x = x; fz, hz = s.bz * .60, -s.bz * .50
        ank = s.lr * (1.0 if not s.hoof else 1.5)
        s.F = [V3(x, H, fz), V3(x * 1.05, H * .60, fz - .17 * H), V3(x, max(H * .13, ank), fz - .02 * H), V3(x, 0, fz + .03 * H)]
        if g("squat"):      # thick pillars, no hock
            s.K = [V3(x, H * 1.02, hz), V3(x * 1.05, H * .55, hz + .12 * H), V3(x, max(H * .15, ank), hz - .04 * H), V3(x, 0, hz)]
        else:
            s.K = [V3(x, H * 1.05, hz), V3(x * 1.08, H * .62, hz + .17 * H), V3(x, H * .29, hz - .19 * H), V3(x, 0, hz - .10 * H)]
        p = s.pivot; p("body", "", (0, s.y0, 0))
        nb = V3(0, s.y0 + s.by * g("neck_y", .35), s.bz * .80); s.NB = nb; s.P0 = nb + V3(0, s.nk * g("neck_up", .55), s.nk * g("neck_out", .85))
        p("neck", "body", nb); p("head", "neck", s.P0)
        for t, J in (("f", s.F), ("h", s.K)):
            for sd, sg in (("l", -1), ("r", 1)):
                par = "body"
                for k, j in zip("ulf", J): p(t + sd + "_" + k, par, j * [sg, 1, 1]); par = t + sd + "_" + k
                s.legs.append([t + sd + "_u", t + sd + "_l", t + sd + "_f", t == "f", sg, [float(J[3][0] * sg), 0., -float(J[3][2])]])
        s.ang = g("nod", -.25); s.fd = V3(0, np.sin(s.ang), np.cos(s.ang)); s.up = V3(0, np.cos(s.ang), -np.sin(s.ang))
        p("jaw", "head", s.H(.0, -.45 * s.hy))

    def H(s, t, u, x=0.): return s.P0 + s.fd * t + s.up * u + V3(x, 0, 0)
    def R(s, t, u, w, ru, rd, x=0.): return tuple(s.H(t, u, x)) + (w, ru, rd)

    # ------------------------------------------------------------------ trunk
    def trunk(s, hump=0., tuck=.2, rump=1., chest=1., belly=None):
        bx, by, bz, y = s.bx, s.by, s.bz, s.y0; s.use(s.c["skin"], s.surf, s.cr, 0)
        s.add("body", L([(0, y + .12 * by, -1.02 * bz, .30 * bx, .30 * by, .34 * by), (0, y + .10 * by, -.84 * bz, .72 * bx * rump, .70 * by * rump, .62 * by), (0, y + .06 * by, -.48 * bz, .93 * bx * rump, .86 * by * rump, (.86 - tuck * .6) * by),
                         (0, y, -.06 * bz, .92 * bx, .84 * by, (.92 - tuck) * by), (0, y, .34 * bz, 1.02 * bx * chest, (.94 + hump) * by, 1.0 * by * chest), (0, y + .02 * by, .68 * bz, .84 * bx * chest, (.86 + hump * .7) * by, .92 * by), (0, y + .06 * by, .95 * bz, .44 * bx, .52 * by, .55 * by)]), .05)
        r = s.lr
        s.add("body", L([(s.x * .55, y + (.62 + hump * .6) * by, .36 * bz, r * .8, by * .30, by * .28), (s.x * .85, y + .15 * by, .50 * bz, r * 1.15, by * .40, by * .36), tuple(s.F[0]) + (r * 1.35, r * 1.6, r * 1.6)]), .05)      # shoulder blade
        s.add("body", Ball((s.x * .72, y + .12 * by, -.58 * bz), (bx * .44 * rump, by * .66 * rump, bz * .30), .2), .06)                                                                                                        # haunch
        s.add("body", L([(bx * .16, y + .80 * by, -.70 * bz, .035, .05, .04), (bx * .17, y + (.80) * by, 0, .04, .05, .04), (bx * .13, y + (.90 + hump) * by, .40 * bz, .04, .05, .05)]), .05)                              # back muscle
        for i in range(3):                                                                                                                                                                                                     # ribs just showing
            if s.o.get("lean"): s.add("body", L([(bx * .72, y + .45 * by, (.16 - i * .17) * bz, .012, .016, .016), (bx * .93, y - .05 * by, (.12 - i * .17) * bz, .014, .018, .018), (bx * .62, y - .55 * by, (.10 - i * .17) * bz, .01, .014, .014)]), .03)

    def neckline(s, w=1., up=1., dn=1.):
        a, b = V3(0, s.y0 + .10 * s.by, .62 * s.bz), s.P0; m = (a + b) / 2 + V3(0, .04, 0); hx, hy = s.hx * w, s.hy; s.use(s.c["skin"], s.surf, s.cr, 0)
        s.add("neck", L([tuple(a) + (s.bx * .74, s.by * .74, s.by * .74), tuple(m) + (max(hx * .98, s.bx * .40), hy * 1.15 * up, hy * 1.2 * dn), tuple(b) + (hx * .84, hy * .86 * up, hy * .9 * dn)]), .06)

    # ------------------------------------------------------------------- legs
    def limbs(s, bulk=1., feather=0, toes=4, claw=None, low=None, paw=1.):
        r = s.lr; c = s.c["skin"]; low = c if low is None else low; claw = s.c["detail"] if claw is None else claw; F, K = s.F, s.K; M = lambda a, b, t: a * (1 - t) + b * t; b_ = bulk
        T = lambda p, w, u, d: tuple(p) + (w * r, u * r, d * r)
        s.use(c, s.surf, s.cr, 1)
        s.add("f*_u", L([T(F[0] + V3(0, .3 * r, 0), 1.35 * b_, 2.0 * b_, 2.0 * b_), T(M(F[0], F[1], .5), 1.30 * b_, 1.75 * b_, 1.7 * b_), T(F[1], 1.0, 1.2, 1.15)]), .04)
        s.add("f*_u", L([T(M(F[0], F[1], .1) + V3(0, 0, -1.9 * r), .8, 1.2, 1.2), T(F[1] + V3(0, .3 * r, -.5 * r), .75, .85, .85)]), .04)          # triceps to the elbow
        s.use(mix(c, low, .55)); s.add("f*_l", L([T(F[1], 1.05, 1.2, 1.2), T(M(F[1], F[2], .3), 1.12 * b_, 1.22 * b_, 1.15 * b_), T(M(F[1], F[2], .72), .76, .82, .8), T(F[2], .82, .86, .86)]), .03)
        s.use(c); s.add("h*_u", L([T(K[0] + V3(0, .4 * r, 0), 1.6 * b_, 2.7 * b_, 2.7 * b_), T(M(K[0], K[1], .5), 1.55 * b_, 2.2 * b_, 2.1 * b_), T(K[1], 1.05, 1.3, 1.25)]), .05)
        s.add("h*_u", L([T(K[0] + V3(-.2 * r, -.6 * r, -2.2 * r), 1.0, 1.4, 1.4), T(M(K[1], K[2], .35) + V3(0, .4 * r, -.3 * r), .75, .9, .9)]), .05)                                           # hamstring
        squat = s.o.get("squat")
        s.use(mix(c, low, .5)); s.add("h*_l", L([T(K[1], 1.1, 1.3, 1.3), T(M(K[1], K[2], .35), 1.05 * b_, 1.25 * b_, 1.25 * b_), T(M(K[1], K[2], .75), .74, .85, .85), T(K[2], .74, .84, .86)] if not squat else [T(K[1], 1.2, 1.4, 1.4), T(M(K[1], K[2], .5), 1.1, 1.25, 1.25), T(K[2], 1., 1.05, 1.05)]), .03)
        s.use(low)
        if not squat:
            s.add("h*_l", Ball(K[2] + V3(0, .45 * r, -.65 * r), (.42 * r, .7 * r, .45 * r)), .025)                      # point of the hock
            s.add("h*_f", L([T(K[2], .72, .82, .84), T(M(K[2], K[3], .5), .62, .68, .72), T(M(K[2], K[3], .86), .74, .8, .8)]), .02)
        for t, J in (("f", F), ("h", K)):
            foot = t + "*_f"; g = V3(J[3][0], 0, J[3][2]); s.use(low, s.surf, s.cr * .4, 1)
            if s.hoof:
                s.add(foot, L([T(J[2], .82, .86, .9), T(g + V3(0, 1.0 * r, .30 * r), .92, .95, 1.0)]), .02)
                s.use(claw, HORN, 0)
                for x in (-1, 1): s.add(foot, L([T(g + V3(x * .52 * r, 1.0 * r, .35 * r), .52, .95, .9), T(g + V3(x * .60 * r, .45 * r, .62 * r), .62, 1.15, 1.05), T(g + V3(x * .66 * r, -.1 * r, .85 * r), .68, 1.4, 1.2)]), .006, floor=True)
                s.use(low, s.surf); s.add(foot, Ball(g + V3(.5 * r, 1.45 * r, -.75 * r), (.24 * r, .4 * r, .3 * r)), .012); s.add(foot, Ball(g + V3(-.5 * r, 1.45 * r, -.75 * r), (.24 * r, .4 * r, .3 * r)), .012)
            else:
                q = r * paw
                s.add(foot, L([T(J[2], .82, .86, .86), tuple(g + V3(0, .85 * q, .35 * q)) + (1.15 * q, .8 * q, .8 * q), tuple(g + V3(0, .62 * q, 1.15 * q)) + (1.35 * q, .62 * q, .7 * q)]), .02, floor=True)
                for k in range(toes):
                    x = (k - (toes - 1) / 2) * 2.3 / toes; fw = 1.9 - .22 * abs(x) ** 2
                    s.add(foot, L([tuple(g + V3(x * q, .60 * q, 1.0 * q)) + (.42 * q, .50 * q, .55 * q), tuple(g + V3(x * 1.12 * q, .62 * q, (fw - .1) * q)) + (.44 * q, .52 * q, .52 * q), tuple(g + V3(x * 1.16 * q, .36 * q, (fw + .35) * q)) + (.36 * q, .34 * q, .34 * q)]), .008, floor=True)
                    s.spike(g + V3(x * 1.17 * q, .42 * q, (fw + .5) * q), (x * .12, .08, 1), .20 * q, 1.15 * q * s.o.get("claws", 1.), foot, claw, dark(claw, .45), bend=(0, -.55 * q, 0), mirror=True)
        return s

    # ------------------------------------------------------------------- heads
    def eye_at(s, t, u, x, r, out=(.80, .22, .55), brow=.8, pupil="slit", lid=None):
        s.use(dark(s.c["skin"], .45), SKIN, 0, 0); s.add("head", Ball(s.H(t, u, x * 1.10), (r * 1.25, r * 1.2, r * 1.5), s.ang), .012, cut=True); s.use(s.c["skin"], s.surf, 0)
        if brow: s.add("head", L([s.R(t - 1.9 * r, u + 1.5 * r, r * .7, r * .5, r * .6, x * 1.05), s.R(t, u + 1.25 * r, r * .95, r * .55, r * .6, x * 1.12), s.R(t + 1.7 * r, u + (.95 - brow * .75) * r, r * .6, r * .4, r * .5, x * .86)]), .012)
        s.add("head", L([s.R(t - 1.4 * r, u - .5 * r, r * .5, r * .35, r * .4, x * 1.05), s.R(t + .1 * r, u - 1.15 * r, r * .7, r * .35, r * .4, x * 1.10), s.R(t + 1.5 * r, u - .5 * r, r * .4, r * .3, r * .4, x * .92)]), .01)
        o = V3(out[0], 0, 0) + s.up * out[1] + s.fd * out[2]; s.lids = getattr(s, 'lids', []) + [(s.H(t, u, x), r, unit(o), pupil)]      # set once the skin is there: see go()

    def mouth(s, t0, t1, u, w, gap=.0045, hook=0.):
        s.use(MOUTH, SKIN, 0, 0); n = 5; s.add("head", L([s.R(t0 + (t1 - t0) * i / (n - 1), u + hook * (i / (n - 1)) ** 2, w, gap + .006 * i / n, gap + .006 * i / n) for i in range(n)]), .005, cut=True); s.use(s.c["skin"], s.surf, s.cr * .5)

    def ears(s, t, u, x, ln, w, out=.45, back=.35, droop=0., inner=None):
        c = s.c["skin"]; a = s.H(t, u, x); d = unit(V3(out, 0, 0) + s.up * (1 - droop) - s.fd * back); f = unit(s.fd * .8 + V3(.45, 0, 0)); f = unit(f - d * (f @ d))
        rows = lambda k, off: [tuple(a - d * ln * .12 + f * off) + (w * .55 * k,), tuple(a + d * ln * .30 + f * off) + (w * k,), tuple(a + d * ln * .68 + f * off - V3(0, droop * ln * .3, 0)) + (w * .66 * k,), tuple(a + d * ln - V3(0, droop * ln * .8, 0)) + (.002,)]
        for sd in ("r", "l"): s.pivot("ear_" + sd, "head", a * (V3(1, 1, 1) if sd == "r" else MIR))
        s.tube(rows(1, 0), "ear_*", dark(c, .12), c, FUR if s.surf == FUR else SKIN, sides=8, n=8, flat=.32, up=tuple(f), mirror=True)
        s.tube(rows(.70, w * .17), "ear_*", inner if inner is not None else mix(s.c["belly"], MOUTH, .4), None, SKIN, sides=6, n=7, flat=.25, up=tuple(f), mirror=True, open_=.75)

    def fangs(s, t1, u_up, u_lo, w1, ln, n=5, big=1., t0=None):
        """A row of teeth in each lip; the front ones long."""
        t0 = s.hz * .35 if t0 is None else t0
        for k in range(n):
            q = k / (n - 1); t = t1 * (1 - q) + t0 * q; w = w1 * (1 + .55 * q); l = ln * ((1.9 * big if k == 1 else .8) if k < 2 else .75 - .3 * q); r = l * .20
            s.spike(s.H(t, u_up, w), -s.up + s.fd * .10 + V3(.08, 0, 0), r, l, "head", TOOTH, bend=tuple(-s.fd * l * .15), mirror=True)
            if k < n - 1: s.spike(s.H(t + (t0 - t1) * .5 / n, u_lo, w * .93), s.up + V3(.06, 0, 0), r * .9, l * (.95 if k != 0 else 1.5 * big), "jaw", TOOTH, mirror=True)
        for x in (-.6, -.2, .2, .6): s.spike(s.H(t1 + ln * .25, u_up, w1 * x), -s.up, ln * .11, ln * .5, "head", TOOTH)

    def tongue(s, t0, t1, u, w):
        s.tube([tuple(s.H(t0, u)) + (w * .7,), tuple(s.H((t0 + t1) / 2, u + w * .15)) + (w,), tuple(s.H(t1 * .92, u + w * .1)) + (w * .7,), tuple(s.H(t1, u)) + (w * .1,)], "jaw", dark((.62, .22, .24), .15), (.72, .30, .32), SKIN, sides=8, n=8, flat=.35)

    def canine(s, big=1.):
        hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R; c = s.c["skin"]; s.use(c, s.surf, s.cr * .7, 0); a = .62 * hz
        s.add("head", L([R(-.75 * hz, .02 * hy, .62 * hx, .62 * hy, .62 * hy), R(-.20 * hz, .10 * hy, .92 * hx, .82 * hy, .72 * hy), R(.22 * hz, .10 * hy, .90 * hx, .72 * hy, .60 * hy), R(a, -.04 * hy, .60 * hx, .46 * hy, .42 * hy), R(a + .4 * sn, -.10 * hy, .45 * hx, .33 * hy, .34 * hy), R(a + .9 * sn, -.13 * hy, .40 * hx, .28 * hy, .30 * hy), R(a + 1.12 * sn, -.16 * hy, .28 * hx, .20 * hy, .22 * hy)]), .03)
        s.add("head", Ball(s.H(-.02 * hz, -.20 * hy, .62 * hx), (.36 * hx, .42 * hy, .48 * hz), s.ang), .03)
        s.add("head", L([R(a - .1 * hz, .22 * hy, .15 * hx, .10 * hy, .15 * hy), R(a + .9 * sn, .07 * hy, .13 * hx, .08 * hy, .12 * hy)]), .02)
        s.add("head", L([R(a - .05 * hz, -.12 * hy, .10 * hx, .08 * hy, .12 * hy, .50 * hx), R(a + .85 * sn, -.18 * hy, .10 * hx, .08 * hy, .10 * hy, .34 * hx)]), .015)       # whisker pads, a snarl
        s.add("jaw", L([R(-.12 * hz, -.56 * hy, .52 * hx, .26 * hy, .24 * hy), R(.45 * hz, -.64 * hy, .44 * hx, .17 * hy, .20 * hy), R(a + .45 * sn, -.63 * hy, .33 * hx, .13 * hy, .16 * hy), R(a + .98 * sn, -.60 * hy, .25 * hx, .11 * hy, .14 * hy)]), .016)
        s.mouth(.30 * hz, a + 1.4 * sn, -.46 * hy, 1.3 * hx, .030 * hy + .003, .06 * hy)
        s.use(NOSE, CHITIN, 0); s.add("head", Ball(s.H(a + 1.10 * sn, .02 * hy), (.20 * hx, .16 * hy, .14 * hx), s.ang), .008); s.use(NOSE * .4, SKIN); s.add("head", Ball(s.H(a + 1.18 * sn, .0, .10 * hx), (.055 * hx, .06 * hy, .06 * hx)), .004, cut=True)
        s.eye_at(.36 * hz, .26 * hy, .56 * hx, .145 * hx, (.72, .22, .64), 1.0)
        s.fangs(a + .98 * sn, -.36 * hy, -.52 * hy, .27 * hx, .30 * hy, 6, big); s.tongue(.1 * hz, a + .85 * sn, -.52 * hy, .20 * hx)
        s.at_mouth = s.H(a + sn, -.4 * hy)

    # -------------------------------------------------------------------- tail
    def tail(s, n=4, r0=None, r1=.3, droop=.35, kind=None):
        r0 = s.lr * .8 if r0 is None else r0; p = V3(0, s.y0 + .30 * s.by, -.94 * s.bz); ln = s.tl / n; par = "body"; s.use(s.c["skin"], s.surf if kind is None else kind, s.cr * .6, 0); a = -droop; s.T = [p]
        for i in range(n):
            q = p + V3(0, np.sin(a) * ln, -np.cos(a) * ln); s.pivot("tail%d" % i, par, p); par = "tail%d" % i; f0, f1 = r0 * (1 - (1 - r1) * i / n), r0 * (1 - (1 - r1) * (i + 1) / n)
            st = p + V3(0, 0, .08) if i == 0 else p; s.add("tail%d" % i, L([tuple(st) + (f0, f0, f0), tuple(q) + (f1, f1, f1)]), .03); p = q; a += (droop * .55 if s.tl < 1 else droop * .45) / n * 2; s.T.append(p)
        s.tn = n

    def tufts(s, n, where, *a, **k):
        """Hair, but none over the eyes."""
        clear = lambda P: np.prod([ss(r * 2.2, r * 4.5, np.linalg.norm(np.abs(P * [1, 0, 0]) + P * [0, 1, 1] - at - V3(0, r, 0), axis=1)) for at, r, _, _ in getattr(s, 'lids', [])] or [np.ones(len(P))], axis=0)
        super().tufts(n, lambda P, N, b: where(P, N, b) * clear(P), *a, **k)

    def go(s, h=.0115, tris=7000):
        s.sculpt(h, (-.02, -.03, -s.bz * 1.05 - s.tl - .15), (max(s.bx * 1.35, s.x + s.lr * 3) + .12, s.y0 + s.by * 2.2 + s.nk + s.hy * 2, s.P0[2] + s.hz * 1.2 + s.sn * 1.3 + .1)); s.tris = tris
        for at, r, o, pupil in getattr(s, 'lids', []):                       # an eye sits in the skin, never under it
            v = s.P - at; f = v @ o; near = (np.linalg.norm(v - f[:, None] * o, axis=1) < r * .8) & (f > 0) & (f < r * 5)
            s.eye(at + o * max(0., (np.median(f[near]) if near.any() else 0.) - r * .30), r, o, pupil=pupil)
        # paler underneath, darker on the spine: how real coats go
        N, P = s.N, s.P; body = s.isin("body", "neck"); s.shade(s.c["belly"], ss(-.05, -.75, N[:, 1]) * np.where(body, .85, .0) * ss(s.y0 + s.by * .1, s.y0 - s.by * .5, P[:, 1]))
        s.shade(dark(s.c["skin"], .4), ss(.6, .98, N[:, 1]) * body * .55 * (s.code // 16 == s.surf)); return s

    def stripes(s, col, f=17., amt=.8):
        P = s.P; w = np.sin(P[:, 2] * f + np.sin(P[:, 1] * 9) * 1.1 + np.sin(P[:, 0] * 13) * .6); s.shade(col, ss(.35, .75, w) * amt * ss(-.35, .25, s.N[:, 1]) * s.isin("body", "neck", "tail"))

    def spots(s, col, n=26, r=(.03, .07), amt=.75):
        i = s.rng.choice(np.where(s.isin("body", "h", "neck") & (s.N[:, 1] > -.2))[0], n); m = np.zeros(len(s.P))
        for c in i: m = np.maximum(m, ss(1.15, .8, np.linalg.norm(s.P - s.P[c], axis=1) / s.rng.uniform(*r)))
        s.shade(col, m * amt)

    def done(s, path):
        s.meta["mouth"] = [float(s.at_mouth[0]), float(s.at_mouth[1]), -float(s.at_mouth[2])]
        ren = lambda k: re.sub(r"^([fh])([lr])_([ulf])$", lambda m: "leg%d_%s" % ("fh".index(m[1]) * 2 + "lr".index(m[2]), m[3]), k)
        s.pivots = {ren(k): (ren(p), v) for k, (p, v) in s.pivots.items()}; s.legs = [[ren(a), ren(b), ren(c), *more] for a, b, c, *more in s.legs]
        for items in s.solid.values():
            for it in items: it["B"] = [{ren(k): v for k, v in b.items()} for b in it["B"]]
        s.write(path, s.tris)


# --------------------------------------------------------------------- the pack

def spine_row(s, n, z0, z1, hgt, col, kind=BARK, r=.3, back=.6, sway=.25):
    """Thorns / quills along the back, on the real surface."""
    m = np.where(s.isin("body", "neck") & (np.abs(s.P[:, 0]) < .03) & (s.N[:, 1] > .5))[0]
    for k in range(n):
        z = s.bz * (z0 + (z1 - z0) * k / max(n - 1, 1)); i = m[np.argmin(np.abs(s.P[m, 2] - z))]; q = 1 - abs(k / max(n - 1, 1) - .45) * 1.1; l = s.by * hgt * (.55 + .55 * q) * s.rng.uniform(.85, 1.15)
        for x, sc in ((0, 1.), (1, .62), (-1, .62)):
            p = s.P[i] + V3(x * s.bx * .24, -.05 * s.by * abs(x), s.rng.uniform(-.03, .03)); s.spike(p, (x * .55 + s.rng.uniform(-.1, .1), 1, -back), l * r * .5 * sc ** .5, l * sc, "neck" if s.dom[i] == "neck" else "body", col, light(col, .35), bend=(0, 0, -l * sway * sc), kind=kind, sides=5)


def hound(name, d, mane=None, **o):
    s = Quad(name, d, lean=True, nod=-.30, **o); s.trunk(hump=.06, tuck=.42, rump=.9); s.neckline(.95, 1.15); s.limbs(1.0, low=dark(s.c["skin"], .25), paw=1.05); s.canine(o.get("fang", 1.15)); s.tail(4, s.lr * .75, .35, .55)
    s.ears(-.30 * s.hz, .62 * s.hy, .55 * s.hx, s.hy * 1.15, s.hx * .34, .35, .30); s.go(.011, 7500)
    s.shade(mix(s.c["skin"], s.c["belly"], .7), s.isin("head", "jaw") * ss(.1, -.5, (s.P - s.P0) @ s.up / s.hy) * .8); return s


def coat(s, n=150, ln=.10, r=.012, tip=None):
    """Loose fur that breaks the outline: neck, withers, elbows, haunches, tail."""
    neck = lambda P, N, b: s.isin("neck") * 1.0 + s.isin("body") * ss(.25 * s.bz, .75 * s.bz, P[:, 2]) * .7
    s.tufts(n, neck, ln * 1.25, r * 1.2, None, tip); s.tufts(n // 2, lambda P, N, b: s.isin("body") * ss(.2, -.6, N[:, 1]) * .8 + s.isin("body") * ss(-.4, -.9, P[:, 2] / s.bz) * .5, ln, r, None, tip)
    s.tufts(n // 2, lambda P, N, b: s.isin("fl_u", "fr_u", "hl_u", "hr_u", "fl_l", "fr_l", "hl_l", "hr_l") * ss(-.2, -.8, N[:, 2]), ln * .9, r * .9, None, tip)


def brush(s, n=70, ln=.16, r=.016, tip=None, **k): s.tufts(n, lambda P, N, b: s.isin("tail"), ln, r, None, tip, lift=.45, flow=lambda p, nn: (0, -.25, -1), **k)


def rimefang_wolf(d):
    s = hound("rimefang_wolf", d, fang=1.7); tip = (.95, .97, 1.); s.stripes(dark(s.c["belly"], .25), 12, .35); coat(s, 230, .15, .016, tip); brush(s, 90, .20, .019, tip)
    ice = s.c["detail"]; m = np.where(s.isin("body", "neck") & (s.N[:, 1] > .55) & (s.P[:, 2] > -.1))[0]
    for i in s.rng.choice(m, 13): s.crystal(s.P[i], s.N[i] + V3(0, .4, -.7), .022, s.rng.uniform(.10, .24), s.dom[i], ice)
    return s
def hollow_stalker(d):
    s = hound("hollow_stalker", d, fang=1.4); g = (.36, .30, .22); s.stripes((.08, .07, .06), 15, .7); coat(s, 170, .13, .012, g); brush(s, 50, .13, .012, g)
    spine_row(s, 11, .85, -.8, .75, s.c["detail"], HORN, .26); return s
def briar_hound(d):
    s = hound("briar_hound", d); a = s.c["accent"]; s.use(); s.shade(a, s.isin("body", "neck") * ss(.35, .85, s.N[:, 1]) * .7); coat(s, 120, .11, .012, a)
    s.tufts(190, lambda P, N, b: s.isin("body", "neck", "tail") * ss(-.1, .6, N[:, 1]), .10, .026, a, light(a, .25), lift=.5, flat=.22, kind=SKIN); spine_row(s, 10, .85, -.85, .8, s.c["detail"], BARK, .3); return s
def magma_hound(d):
    s = hound("magma_hound", d, surf=STONE, cracks=.95, fang=1.2); s.shade((.10, .085, .085), np.full(len(s.P), .35)); spine_row(s, 12, .85, -.85, .72, (.15, .12, .12), STONE, .42)
    s.tufts(110, lambda P, N, b: s.isin("body", "neck", "fl_u", "fr_u", "hl_u", "hr_u") * ss(-.3, .5, N[:, 1]), .09, .034, (.14, .115, .115), (.42, .18, .08), lift=.45, flat=.4, kind=STONE, sides=5, seg=3); return s


def thornback_boar(d):
    s = Quad("thornback_boar", d, hoof=True, nod=-.42, neck_y=.18, stance=.55); s.trunk(hump=.26, tuck=.12, rump=.88, chest=1.05); s.neckline(1.25, 1.35, 1.1); s.limbs(1.25, low=dark(s.c["skin"], .4), claw=(.13, .11, .10)); hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R
    s.add("head", L([R(-.8 * hz, .05 * hy, .80 * hx, .85 * hy, .75 * hy), R(-.1 * hz, .08 * hy, .90 * hx, .80 * hy, .72 * hy), R(.5 * hz, -.05 * hy, .62 * hx, .52 * hy, .46 * hy), R(.65 * hz + .5 * sn, -.16 * hy, .44 * hx, .36 * hy, .32 * hy), R(.65 * hz + .95 * sn, -.20 * hy, .40 * hx, .34 * hy, .30 * hy)]), .03)
    s.add("head", Ball(s.H(.02, -.25 * hy, .60 * hx), (.34 * hx, .44 * hy, .46 * hz), s.ang), .03)
    s.add("jaw", L([R(-.05 * hz, -.66 * hy, .52 * hx, .25 * hy, .24 * hy), R(.5 * hz, -.72 * hy, .44 * hx, .18 * hy, .20 * hy), R(.65 * hz + .75 * sn, -.70 * hy, .32 * hx, .14 * hy, .15 * hy)]), .016); s.mouth(.35 * hz, .65 * hz + 1.4 * sn, -.53 * hy, 1.3 * hx, .012, .05 * hy)
    pink = V3(.42, .24, .20); s.use(pink, SKIN, 0); s.add("head", L([R(.65 * hz + .92 * sn, -.17 * hy, .42 * hx, .37 * hy, .33 * hy), R(.65 * hz + 1.12 * sn, -.16 * hy, .44 * hx, .39 * hy, .33 * hy)]), .008)
    s.use(NOSE, SKIN); s.add("head", Ball(s.H(.65 * hz + 1.36 * sn, -.13 * hy, .19 * hx), (.085 * hx, .14 * hy, .13 * hx), s.ang), .006, cut=True); s.use(s.c["skin"], FUR)
    s.eye_at(.46 * hz, .36 * hy, .50 * hx, .150 * hx, (.55, .25, .80), .8); s.ears(-.35 * hz, .66 * hy, .62 * hx, hy * .95, hx * .30, .6, .15); iv = s.c["detail"]; t = .62 * hz + .62 * sn
    q = lambda *a: s.H(*a)
    s.tube([tuple(q(t - .02, -.62 * hy, .30 * hx)) + (.030,), tuple(q(t + .03, -.52 * hy, .62 * hx)) + (.031,), tuple(q(t + .10, -.05 * hy, .92 * hx)) + (.024,), tuple(q(t + .10, .50 * hy, .90 * hx)) + (.013,), tuple(q(t + .05, .90 * hy, .72 * hx)) + (.001,)], "jaw", dark(iv, .25), light(iv, .3), sides=8, n=14, mirror=True)
    s.tube([tuple(q(t + .06, -.42 * hy, .32 * hx)) + (.02,), tuple(q(t + .09, -.30 * hy, .58 * hx)) + (.018,), tuple(q(t + .09, .02 * hy, .66 * hx)) + (.001,)], "head", dark(iv, .2), iv, sides=7, n=8, mirror=True); s.at_mouth = s.H(.65 * hz + sn, -.5 * hy)
    s.tail(3, s.lr * .28, .5, .9); s.go(.0115, 8000); s.stripes(dark(s.c["skin"], .45), 15, .45); s.tufts(26, lambda P, N, b: s.isin("tail2"), .12, .011, dark(s.c["skin"], .5), lift=.3)
    s.tufts(330, lambda P, N, b: s.isin("body", "neck") * ss(.25, .8, N[:, 1]) + s.isin("head") * ss(.7, 1, N[:, 1]) * (P[:, 2] < s.P0[2] - .06) * .5, .17, .011, dark(s.c["skin"], .35), (.62, .48, .34), lift=.75)
    s.tufts(130, lambda P, N, b: s.isin("body", "neck", "jaw") * ss(.3, -.5, N[:, 1]), .10, .011, None, lift=.35); spine_row(s, 9, .75, -.75, .62, s.c["accent"], BARK, .34, .5); return s


def bramble_bear(d):
    s = Quad("bramble_bear", d, squat=False, nod=-.22, stance=.60, neck_y=.30, claws=1.35); s.trunk(hump=.30, tuck=.05, rump=1.02, chest=1.05); s.neckline(1.25, 1.35, 1.2); s.limbs(1.35, low=dark(s.c["skin"], .3), toes=5, claw=(.80, .72, .56), paw=1.15); hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R; a = .55 * hz; b = s.c["belly"]
    s.add("head", L([R(-.7 * hz, .05 * hy, .80 * hx, .80 * hy, .75 * hy), R(-.1 * hz, .12 * hy, 1.02 * hx, .90 * hy, .80 * hy), R(.35 * hz, .08 * hy, .86 * hx, .72 * hy, .62 * hy)]), .03); s.use(b); s.add("head", L([R(.35 * hz, -.05 * hy, .56 * hx, .44 * hy, .40 * hy), R(a + .55 * sn, -.10 * hy, .46 * hx, .36 * hy, .34 * hy), R(a + 1.1 * sn, -.12 * hy, .38 * hx, .28 * hy, .28 * hy)]), .035); s.use(s.c["skin"])
    s.add("head", Ball(s.H(.0, -.15 * hy, .72 * hx), (.38 * hx, .48 * hy, .46 * hz), s.ang), .035); s.add("jaw", L([R(-.1 * hz, -.60 * hy, .56 * hx, .27 * hy, .25 * hy), R(.45 * hz, -.68 * hy, .46 * hx, .18 * hy, .20 * hy), R(a + .95 * sn, -.64 * hy, .28 * hx, .13 * hy, .15 * hy)]), .018); s.mouth(.28 * hz, a + 1.5 * sn, -.48 * hy, 1.3 * hx, .013, .06 * hy)
    s.use(NOSE, CHITIN); s.add("head", Ball(s.H(a + 1.16 * sn, .04 * hy), (.20 * hx, .15 * hy, .12 * hx), s.ang), .008); s.use(s.c["skin"], FUR); s.eye_at(.42 * hz, .40 * hy, .62 * hx, .125 * hx, (.72, .25, .64), .7, "round")
    s.fangs(a + 1.0 * sn, -.38 * hy, -.54 * hy, .27 * hx, .24 * hy, 6, 1.35); s.tongue(.1 * hz, a + .9 * sn, -.54 * hy, .2 * hx); s.at_mouth = s.H(a + sn, -.4 * hy)
    s.ears(-.35 * hz, .78 * hy, .72 * hx, hy * .55, hx * .34, .45, .1); s.tail(3, s.lr * .5, .6, .8); s.go(.012, 8500); g = s.c["accent"]; s.shade(g, s.isin("body", "neck") * ss(.6, .95, s.N[:, 1]) * .55); coat(s, 330, .12, .015, light(s.c["skin"], .16)); s.tufts(170, lambda P, N, b: s.isin("body") * ss(.4, -.4, N[:, 1]), .12, .015, None)
    s.tufts(200, lambda P, N, b: s.isin("body", "neck") * ss(.3, .85, N[:, 1]), .09, .026, g, light(g, .3), lift=.55, flat=.2, kind=SKIN); spine_row(s, 11, .8, -.8, .62, (.30, .22, .14), BARK, .28, .4)
    m = np.where(s.isin("body", "neck") & (s.N[:, 1] > .6))[0]
    for i in s.rng.choice(m, 9): flower(s, s.P[i] + s.N[i] * .035, s.N[i], .040, s.dom[i], (.86, .52, .62))
    return s


def flower(s, p, n, r, bone, col):
    n = unit(n); x = unit(np.cross(n, [.3, .1, 1])); y = np.cross(n, x)
    for k in range(5):
        a = 6.283 * k / 5; d = x * np.cos(a) + y * np.sin(a); s.ball(p + d * r * .75 + n * r * .1, (r * .62, r * .10, r * .42), bone, light(col, .12 * (k % 2)), SKIN, seg=6, rings=4, basis=A([d, n, np.cross(d, n)]))
    s.ball(p + n * r * .15, r * .32, bone, (.95, .78, .30), SKIN, seg=6, rings=4)


def grazer(s, horned=None):
    """The long head of ram, stag and aurochs."""
    hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R; a = .7 * hz; w = s.o.get("broad", 1.)
    s.add("head", L([R(-.6 * hz, .0, .66 * hx, .66 * hy, .66 * hy), R(-.05 * hz, .08 * hy, .88 * hx, .78 * hy, .78 * hy), R(.4 * hz, .03 * hy, .74 * hx * w, .62 * hy, .66 * hy), R(a + .15 * sn, -.07 * hy, .54 * hx * w, .46 * hy, .46 * hy), R(a + .75 * sn, -.13 * hy, .50 * hx * w, .40 * hy, .38 * hy), R(a + 1.12 * sn, -.17 * hy, .38 * hx * w, .28 * hy, .28 * hy)]), .03)
    s.add("head", Ball(s.H(.12 * hz, -.28 * hy, .52 * hx), (.26 * hx, .46 * hy, .42 * hz), s.ang), .025); s.add("head", L([R(.25 * hz, .55 * hy, .18 * hx, .10 * hy, .15 * hy), R(a + .4 * sn, .24 * hy, .17 * hx, .09 * hy, .15 * hy)]), .02)
    s.add("jaw", L([R(.0, -.66 * hy, .40 * hx, .22 * hy, .20 * hy), R(.5 * hz, -.66 * hy, .34 * hx, .17 * hy, .17 * hy), R(a + .85 * sn, -.58 * hy, .30 * hx * w, .14 * hy, .15 * hy)]), .02); s.mouth(.62 * hz, a + 1.6 * sn, -.46 * hy, 1.3 * hx, .004, .04 * hy)
    s.use(mix(s.c["skin"], NOSE, .75), SKIN); s.add("head", Ball(s.H(a + 1.02 * sn, -.10 * hy), (.36 * hx * w, .26 * hy, .10 * hz), s.ang), .015); s.use(NOSE * .4, SKIN); s.add("head", Ball(s.H(a + 1.1 * sn, -.05 * hy, .26 * hx * w), (.075 * hx, .075 * hy, .12 * hx), s.ang), .006, cut=True); s.use(s.c["skin"], s.surf)
    s.eye_at(.30 * hz, .22 * hy, .70 * hx, .15 * hx, (.92, .16, .34), .55, "bar"); s.at_mouth = s.H(a + sn, -.4 * hy)


def shardhorn_stag(d):
    s = Quad("shardhorn_stag", d, hoof=True, nod=-.55, neck_up=.95, neck_out=.42, neck_y=.40, stance=.55, limb=.95); s.trunk(hump=.05, tuck=.32, rump=.95); s.neckline(.92, 1.05, 1.1); s.limbs(1.12, low=dark(s.c["skin"], .45), claw=(.40, .52, .68)); grazer(s); s.ears(-.30 * s.hz, .45 * s.hy, .72 * s.hx, s.hy * 1.3, s.hx * .34, 1.0, .25, .25); s.tail(3, s.lr * .6, .6, .7); s.go(.0112, 7500)
    b = s.c["belly"]; s.shade(b, s.isin("tail", "body") * ss(-.85, -1.02, s.P[:, 2] / s.bz) * .9); s.spots(light(b, .3), 34, (.018, .036), .65)
    s.tufts(210, lambda P, N, bb: s.isin("neck") * ss(.45, -.45, N[:, 1] - N[:, 2] * .8) + s.isin("body") * ss(.75 * s.bz, .95 * s.bz, P[:, 2]), .16, .015, None, light(b, .4), lift=.35, flow=lambda p, n: (0, -1, -.1)); s.tufts(40, lambda P, N, bb: s.isin("tail"), .10, .014, light(b, .3), flow=lambda p, n: (0, -.8, -1))
    ice = s.c["detail"]; hy, hx, hz = s.hy, s.hx, s.hz; X = s.crystal                                   # antlers: glass branches, each tine a shard
    Y = lambda t, u, x: s.P0 + V3(x, u, t)
    beam = [Y(-.05 * hz, .75 * hy, .42 * hx), Y(-.45 * hz, 1.75 * hy, .95 * hx), Y(-.75 * hz, 2.9 * hy, 1.75 * hx), Y(-.45 * hz, 4.0 * hy, 2.15 * hx)]; rr = [.026, .022, .018, .012]
    s.tube([tuple(p) + (r,) for p, r in zip(beam, rr)], "head", dark(ice, .45), ice, HORN, sides=6, n=14, surf="crystal", mirror=True)
    for at, dv, r, l in ((beam[0] * .7 + beam[1] * .3, (.25, .55, 1.), .019, .20), (beam[1], (.7, .7, .75), .020, .24), (beam[1] * .5 + beam[2] * .5, (.1, 1, -.35), .017, .20), (beam[2], (1, .65, .3), .019, .25), (beam[2] * .4 + beam[3] * .6, (-.35, 1, -.2), .016, .19), (beam[3], (.25, 1, .55), .017, .26), (beam[3], (.8, .75, -.25), .015, .19)): X(at, dv, r, l, "head", ice, mirror=True)
    m = np.where(s.isin("body") & (s.N[:, 1] > .5) & (np.abs(s.P[:, 0]) < .2))[0]
    for i in s.rng.choice(m, 17): X(s.P[i], s.N[i] + V3(0, .35, -.45) + s.rng.normal(size=3) * .15, s.rng.uniform(.018, .034), s.rng.uniform(.09, .25), "body", ice)
    m = np.where(s.isin("fl_u", "fr_u", "hl_u", "hr_u") & (np.abs(s.N[:, 0]) > .6) & (s.P[:, 0] * s.N[:, 0] > 0))[0]
    for i in s.rng.choice(m, 10): X(s.P[i], s.N[i] + V3(0, .8, -.5), .014, s.rng.uniform(.05, .10), s.dom[i], ice)
    return s


def stonehorn_ram(d):
    s = Quad("stonehorn_ram", d, hoof=True, nod=-.55, neck_y=.45, stance=.55); f, s.c["skin"], wool = s.c["belly"], s.c["belly"], s.c["skin"]; s.trunk(hump=.1, tuck=.0, chest=1.05); s.neckline(1.3, 1.2, 1.2); s.limbs(1.2, low=dark(f, .3), claw=(.15, .13, .12)); s.use(f, FUR); grazer(s); s.ears(-.1 * s.hz, .25 * s.hy, .80 * s.hx, s.hy * .8, s.hx * .28, 1., .1, .4)
    s.use(wool, FUR, 0, 0); r = s.rng
    for k in range(64):                                                  # a fleece of locks
        a, z = r.uniform(-.15, 2.15), r.uniform(-.98, .86); w = np.sqrt(max(1 - z * z * .72, .1)); q = V3(np.sin(a) * s.bx * 1.02 * w, s.y0 + np.cos(a) * s.by * .98 * w, z * s.bz); e = r.uniform(.075, .115); s.add("body", Ball(np.maximum(q, [0, 0, -9]), (e, e, e * 1.1)), .012)
    for k in range(18):
        a, t = r.uniform(0, 2.6), r.uniform(0, .72); q = V3(0, s.y0 + .25 * s.by, .72 * s.bz) * (1 - t) + s.P0 * t; s.add("neck", Ball(q + V3(np.sin(a), np.cos(a), 0) * s.by * (.70 - .32 * t), (.075,) * 3), .012)
    s.use(f); s.tail(3, s.lr * .7, .8, 1.); s.go(.012, 9000); s.shade(dark(wool, .35), s.isin("body", "neck") * (1 - s.open) * 1.6); hn = s.c["detail"]
    hx, hy, hz = s.hx, s.hy, s.hz; c = s.H(-.10 * hz, .55 * hy, .62 * hx); rows = []
    for k in range(12): th = 5.9 * k / 11; R_ = .165 * (1 - .45 * k / 11); rows.append(tuple(c + s.up * (R_ * np.cos(th) - .165 + .13) - s.fd * R_ * np.sin(th) + V3(.022 * th + .012, 0, 0)) + (max(.066 * (1 - k / 11.6), .003),))
    s.tube(rows, "head", hn, light(hn, .25), STONE, sides=9, n=44, up=(1, 0, 0), ridge=.13, mirror=True); s.tufts(50, lambda P, N, b: s.isin("head") * ss(.6, .95, N[:, 1]) * (P[:, 2] < s.P0[2] + .02), .07, .02, wool, lift=.6); s.tufts(60, lambda P, N, b: s.isin("jaw"), .11, .012, wool, flow=lambda p, n: (0, -1, -.2)); return s


def stormhorn_aurochs(d):
    s = Quad("stormhorn_aurochs", d, hoof=True, nod=-.48, neck_y=.22, stance=.52, broad=1.25, cracks=.0); s.trunk(hump=.42, tuck=.12, rump=.84, chest=1.08); s.neckline(1.45, 1.7, 1.6); s.limbs(1.4, low=dark(s.c["skin"], .35), claw=(.10, .09, .09)); grazer(s); s.ears(-.15 * s.hz, .30 * s.hy, .85 * s.hx, s.hy * .8, s.hx * .28, 1., .15, .35)
    s.add("neck", L([(0, s.y0 - .55 * s.by, .78 * s.bz, .03, .10, .12), tuple(s.H(-.4 * s.hz, -.95 * s.hy)) + (.025, .06, .07)]), .05); s.tail(4, s.lr * .35, .6, 1.2); s.go(.0125, 8500); k = dark(s.c["skin"], .45); hn = s.c["detail"]; g = s.c["glow"]
    m = s.isin("body", "neck"); s.code = np.where(m & (s.N[:, 1] > .1) & (s.P[:, 2] > -.1), s.code + 11, s.code)
    s.tufts(420, lambda P, N, b: s.isin("neck") * 1. + s.isin("body") * ss(.15 * s.bz, .5 * s.bz, P[:, 2]) * ss(-.6, .3, N[:, 1]), .19, .018, k, (.36, .29, .24), lift=.35, flow=lambda p, n: (0, -.9, -.45)); s.tufts(80, lambda P, N, b: s.isin("head") * ss(.5, .9, N[:, 1]) * (P[:, 2] < s.P0[2] + s.hz * .3), .10, .017, k, (.36, .29, .24), lift=.5); s.tufts(70, lambda P, N, b: s.isin("jaw", "neck") * ss(-.4, -.9, N[:, 1]), .22, .014, k, flow=lambda p, n: (0, -1, -.1)); s.tufts(36, lambda P, N, b: s.isin("tail3"), .17, .013, k, flow=lambda p, n: (0, -1, -.1))
    hx, hy, hz = s.hx, s.hy, s.hz; q = s.H
    s.tube([tuple(q(-.15 * hz, .55 * hy, .45 * hx)) + (.056,), tuple(q(-.20 * hz, .75 * hy, 1.35 * hx)) + (.052,), tuple(q(.15 * hz, .85 * hy, 2.25 * hx)) + (.041,), tuple(q(.85 * hz, 1.35 * hy, 2.45 * hx)) + (.026,), tuple(q(1.35 * hz, 2.2 * hy, 2.05 * hx)) + (.001,)], "head", dark(hn, .55), hn, sides=9, n=26, ridge=.07, mirror=True)
    s.tube([tuple(q(.15 * hz, .915 * hy, 2.32 * hx)) + (.044,), tuple(q(.32 * hz, .95 * hy, 2.4 * hx)) + (.040,)], "head", g, None, sides=9, n=3, surf="glow", mirror=True); return s


def tortoise(name, d, moss=False):
    s = Quad(name, d, squat=True, nod=-.12, stance=.86, neck_y=.05, neck_up=.42, neck_out=.95, surf=SCALE, limb=1.0, claws=.8); bx, by, bz, y = s.bx, s.by, s.bz, s.y0; c, sc = s.c["skin"], s.c["shell"]; s.trunk(tuck=.1); a, b = V3(0, y + .0 * by, .55 * bz), s.P0
    s.add("neck", L([tuple(a) + (s.hx * 1.15, s.hy * 1.3, s.hy * 1.2), tuple((a + b) / 2 - V3(0, .015, 0)) + (s.hx * .85, s.hy * .95, s.hy * 1.0), tuple(b) + (s.hx * .78, s.hy * .85, s.hy * .85)]), .04)
    for k in range(4): q = a + (b - a) * (.25 + k * .2); s.add("neck", L([tuple(q + V3(-.0, 0, .0)) + (s.hx * (1.06 - .07 * k), s.hy * (1.17 - .08 * k), s.hy * (1.15 - .06 * k)), tuple(q + V3(0, 0, .022)) + (s.hx * (1.02 - .07 * k), s.hy * (1.12 - .08 * k), s.hy * (1.1 - .06 * k))]), .02)      # wrinkles
    s.limbs(1.15, low=dark(c, .15), toes=4, claw=light(s.c["detail"], .1) if not moss else (.30, .25, .18), paw=1.0); hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R
    s.use(c, SCALE); s.add("head", L([R(-.7 * hz, 0, .72 * hx, .72 * hy, .72 * hy), R(-.1 * hz, .08 * hy, 1. * hx, .90 * hy, .76 * hy), R(.45 * hz, .06 * hy, .80 * hx, .72 * hy, .60 * hy), R(.85 * hz, -.02 * hy, .50 * hx, .52 * hy, .44 * hy)]), .03); hn = dark(mix(c, sc, .5), .25)
    s.use(hn, HORN); s.add("head", L([R(.62 * hz, .0, .60 * hx, .56 * hy, .36 * hy), R(.98 * hz + sn * .4, -.10 * hy, .36 * hx, .42 * hy, .40 * hy), R(1.10 * hz + sn, -.40 * hy, .12 * hx, .20 * hy, .28 * hy)]), .015); s.add("jaw", L([R(.55 * hz, -.70 * hy, .50 * hx, .20 * hy, .18 * hy), R(.95 * hz + sn * .3, -.64 * hy, .26 * hx, .16 * hy, .14 * hy)]), .015); s.use(c, SCALE); s.add("jaw", L([R(-.15 * hz, -.62 * hy, .62 * hx, .28 * hy, .24 * hy), R(.5 * hz, -.70 * hy, .52 * hx, .20 * hy, .18 * hy)]), .02)
    s.mouth(.10 * hz, 1.0 * hz + sn * .55, -.50 * hy, 1.3 * hx, .006); s.eye_at(.42 * hz, .32 * hy, .70 * hx, .17 * hx, (.86, .2, .46), .9, "round" if moss else "slit"); s.at_mouth = s.H(hz + sn, -.45 * hy)
    # the shell: a dome of thick scutes over a flared rim
    s.use(sc, STONE, 0, 0); o = V3(0, y + .30 * by, .02); X, Y, Z = bx * 1.24, by * 1.42, bz * 1.10; s.add("body", Ball(o, (X, Y, Z)), .012); s.use(dark(sc, .25), STONE)
    rim = 15
    for k in range(rim):
        a_ = np.pi * k / (rim - 1); s.add("body", Ball(o + V3(np.sin(a_) * X * 1.02, -.16 * by, np.cos(a_) * Z * 1.03), (.105, .058, .105)), .012)
    pt = [(0, .92), (0, .42), (0, -.10), (0, -.60), (0, -1.02)] + [(.55, .70), (.62, .20), (.62, -.32), (.55, -.80)] + [(1.05, .62), (1.12, .22), (1.15, -.18), (1.10, -.58), (.95, .95), (.95, -.95)]
    for u, v in pt:                                                                                # u: down the side, v: along the back
        n = unit(V3(np.sin(u) * np.cos(v * .95), np.cos(u) * np.cos(v * .95), np.sin(v * 1.0))); q = o + n * [X, Y, Z]; nn = unit(n / [X, Y, Z]); r = .155 if u < .3 else .135
        for e, (g_, hh) in enumerate(((1., .012), (.72, .034), (.42, .054))):
            s.use(mix(sc, light(sc, .30), e * .5), STONE); ax = unit(np.cross([0, 0, 1], nn)) if abs(nn[2]) < .95 else V3(1, 0, 0); s.add("body", Slab(q + nn * hh * .55, (r * g_, r * g_ * .98, hh * .6), A([ax, np.cross(nn, ax), nn]), .012), .006)
    s.tail(3, s.lr * .8, .15, .25); s.go(.0125, 9500); s.P0y = o; body = s.isin("body")
    s.shade(dark(sc, .55), body * (1 - s.open) * 1.5 * (s.code // 16 == STONE)); return s, o, (X, Y, Z)


def mossback_tortoise(d):
    s, o, _ = tortoise("mossback_tortoise", d, True); g = V3(.30, .40, .16); m = s.isin("body") * (s.code // 16 == STONE); s.shade(g, m * ss(.35, .9, s.N[:, 1]) * .8)
    s.tufts(520, lambda P, N, b: s.isin("body") * (s.code // 16 == STONE) * ss(.45, .95, N[:, 1]), .065, .017, g, light(g, .3), lift=.9, jitter=.9, flat=.3, kind=SKIN); top = np.where(m & (s.N[:, 1] > .6))[0]
    for i in s.rng.choice(top, 11): flower(s, s.P[i] + s.N[i] * .05, s.N[i], .040, "body", V3(.9, .8, .5) if s.rng.random() < .35 else V3(.86, .56, .70))
    for i in s.rng.choice(top, 6): s.tube([tuple(s.P[i]) + (.012,), tuple(s.P[i] + s.N[i] * .06) + (.011,)], "body", (.80, .74, .60), None, SKIN, sides=6, n=3); s.ball(s.P[i] + s.N[i] * .07, (.045, .026, .045), "body", (.62, .28, .20), SKIN)
    return s


def glassback_tortoise(d):
    s, o, (X, Y, Z) = tortoise("glassback_tortoise", d); ice = s.c["detail"]; r = s.rng
    for k in range(9):                                                                               # thickets of glass, tallest amidships
        u, v = r.uniform(-.75, .75), -.75 + 1.5 * k / 8; n = unit(V3(np.sin(u) * np.cos(v), np.cos(u) * np.cos(v), np.sin(v))); q = o + n * [X, Y, Z]; big = 1.15 - abs(v) * .7
        for j in range(6): d_ = unit(n + V3(0, .55, -.15) + r.normal(size=3) * .34); s.crystal(q + r.normal(size=3) * [.07, .01, .07], d_, r.uniform(.025, .055) * big, (.42 if j == 0 else r.uniform(.12, .27)) * big, "body", mix(ice, (.72, .66, 1.), r.uniform(0, .7)), sides=6 if j == 0 else 5)
    for k in range(14): a = np.pi * k / 13; q = o + V3(np.sin(a) * X * 1.1, -.10 * s.by, np.cos(a) * Z * 1.1); s.crystal(q, (np.sin(a), .25, np.cos(a)), .022, r.uniform(.05, .11), "body", ice, mirror=0 < k < 13)
    for i in r.choice(np.where(s.isin("neck", "head") & (s.N[:, 1] > .6))[0], 9): s.crystal(s.P[i], s.N[i] + V3(0, .2, -.7), .012, r.uniform(.03, .07), s.dom[i], ice)
    return s


def reptile_head(s, teeth=9, frill=True):
    hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R; a = .7 * hz
    s.add("head", L([R(-.75 * hz, .0, .75 * hx, .72 * hy, .70 * hy), R(-.15 * hz, .12 * hy, 1.05 * hx, .88 * hy, .74 * hy), R(.35 * hz, .10 * hy, .80 * hx, .72 * hy, .55 * hy), R(a + .3 * sn, -.05 * hy, .58 * hx, .48 * hy, .42 * hy), R(a + .85 * sn, -.10 * hy, .50 * hx, .42 * hy, .34 * hy), R(a + 1.15 * sn, -.16 * hy, .34 * hx, .30 * hy, .24 * hy)]), .025)
    s.add("jaw", L([R(-.25 * hz, -.62 * hy, .72 * hx, .30 * hy, .28 * hy), R(.35 * hz, -.72 * hy, .56 * hx, .20 * hy, .20 * hy), R(a + 1.0 * sn, -.64 * hy, .36 * hx, .16 * hy, .18 * hy)]), .015); s.mouth(.0, a + 1.6 * sn, -.48 * hy, 1.4 * hx, .009, .05 * hy); s.use(NOSE, SKIN); s.add("head", Ball(s.H(a + 1.05 * sn, .12 * hy, .24 * hx), (.05 * hx, .08 * hy, .08 * hx)), .005, cut=True); s.use(s.c["skin"], s.surf)
    s.eye_at(.28 * hz, .42 * hy, .66 * hx, .16 * hx, (.82, .3, .48), 1.1); s.fangs(a + 1.0 * sn, -.40 * hy, -.56 * hy, .33 * hx, .34 * hy, teeth, 1.2, .1 * hz); s.tongue(.1 * hz, a + .9 * sn, -.54 * hy, .22 * hx); s.at_mouth = s.H(a + sn, -.4 * hy)


def sand_basilisk(d):
    s = Quad("sand_basilisk", d, squat=False, nod=-.05, stance=.98, surf=SCALE, neck_y=.05, claws=1.3); s.trunk(tuck=.05, rump=.95); s.neckline(1.25, 1.1, 1.1); s.limbs(1.05, low=dark(s.c["skin"], .2), claw=(.24, .17, .12)); reptile_head(s); s.tail(4, s.bx * .55, .12, .22); s.go(.0112, 8000); a, k = s.c["accent"], s.c["detail"]; s.stripes(k, 13, .6)
    s.shade(a, s.isin("head", "neck", "body") * ss(.7, 1, s.N[:, 1]) * .5); hx, hy, hz, q = s.hx, s.hy, s.hz, s.H
    s.tube([tuple(q(-.25 * hz, .65 * hy, .55 * hx)) + (.034,), tuple(q(-.75 * hz, 1.35 * hy, .85 * hx)) + (.027,), tuple(q(-1.05 * hz, 2.4 * hy, .75 * hx)) + (.001,)], "head", dark(k, .2), light(k, .45), sides=8, n=16, ridge=.10, mirror=True)
    for j in range(5): s.spike(q(-.45 * hz - .02 * j, (.35 - .32 * j) * hy, (.85 + .06 * j) * hx), V3(1, 0, 0) + s.up * (.4 - .3 * j) - s.fd * 1.1, .018, .15 - .018 * j, "head", k, light(k, .4), mirror=True)
    keys = [("neck", .95, .75), ("body", .75, -.85)]; spine_row(s, 15, 1.0, -.95, 1.15, a, HORN, .20, .7, .35)
    for i in range(1, s.tn + 1):
        for j in range(3): t = (i - 1 + j / 3) ; c0, c1 = s.T[i - 1], s.T[i]; p = c0 * (1 - j / 3) + c1 * j / 3; l = .15 * (1 - t / 4.6); s.spike(p + V3(0, s.bx * .50 * (1 - t / 4.3), 0), (0, 1, -.8), l * .2, l, "tail%d" % (i - 1), a, light(a, .3))
    s.tufts(120, lambda P, N, b: s.isin("body", "tail0", "tail1", "hl_u", "hr_u") * (np.abs(N[:, 0]) > .5) * (N[:, 1] > -.1), .05, .017, k, light(k, .35), lift=.8, kind=HORN, sides=4, seg=3); return s


def lantern_toad(d):
    s = Quad("lantern_toad", d, squat=False, nod=-.02, stance=.92, surf=SKIN, neck_y=-.05); c, b = s.c["skin"], s.c["belly"]; s.trunk(tuck=-.12, rump=.95, chest=1.02); hx, hy, hz, R = s.hx, s.hy, s.hz, s.R
    s.neckline(1.05, 1.1, 1.1); s.limbs(1.1, low=dark(c, .15), toes=3, claw=(.24, .20, .12), paw=1.25); s.use(c, SKIN)
    s.add("head", L([R(-.6 * hz, .05 * hy, .92 * hx, .85 * hy, .80 * hy), R(.1 * hz, .05 * hy, 1.05 * hx, .82 * hy, .62 * hy), R(.7 * hz, -.08 * hy, .86 * hx, .56 * hy, .40 * hy), R(1.15 * hz, -.18 * hy, .45 * hx, .30 * hy, .22 * hy)]), .035); s.use(b); s.add("jaw", L([R(-.4 * hz, -.62 * hy, .96 * hx, .32 * hy, .45 * hy), R(.4 * hz, -.72 * hy, .94 * hx, .24 * hy, .36 * hy), R(1.08 * hz, -.58 * hy, .45 * hx, .16 * hy, .18 * hy)]), .02)
    s.mouth(-.25 * hz, 1.5 * hz, -.42 * hy, 1.4 * hx, .007, .06 * hy); s.use(c, SKIN); s.add("head", Ball(s.H(.05 * hz, .72 * hy, .58 * hx), (.24 * hx, .40 * hy, .28 * hz)), .025); s.eye(s.H(.13 * hz, .82 * hy, .68 * hx), .17 * hx, (.75, .3, .6), pupil="bar"); s.add("head", L([R(-.15 * hz, 1.13 * hy, .11 * hx, .06, .03, .60 * hx), R(.25 * hz, 1.14 * hy, .12 * hx, .05, .02, .66 * hx)]), .015); s.at_mouth = s.H(1.1 * hz, -.4 * hy)
    s.tl = .01; s.T = []; s.go(.0118, 8000); s.spots(dark(c, .45), 26, (.04, .09), .7); s.tufts(210, lambda P, N, bb: s.isin("body", "head", "hl_u", "hr_u", "fl_u", "fr_u") * ss(-.1, .5, N[:, 1]), .03, .026, dark(c, .1), light(c, .22), lift=2.5, kind=SKIN, sides=5, seg=3, curl=0)
    g = s.c["glow"]; m = np.where(s.isin("body") & (s.N[:, 1] > .45))[0]                                # lanterns: glowing sacs in the back
    for i in s.rng.choice(m, 13): r = s.rng.uniform(.028, .060); s.ball(s.P[i] + s.N[i] * r * .25, r, "body", (1, 1, 1), surf="glow", seg=10, rings=6); s.ball(s.P[i] - s.N[i] * r * .15, r * 1.22, "body", dark(c, .35), SKIN, seg=9, rings=5)
    s.pivot("tongue", "jaw", s.H(.2 * hz, -.52 * hy)); s.tube([tuple(s.H(.2 * hz, -.52 * hy)) + (.05,), tuple(s.H(.7 * hz, -.50 * hy)) + (.07,), tuple(s.H(.98 * hz, -.50 * hy)) + (.055,)], "tongue", (.62, .20, .26), (.80, .34, .40), SLIME, sides=8, n=8, flat=.4); return s


RECIPES = {f.__name__: f for f in (rimefang_wolf, hollow_stalker, briar_hound, magma_hound, thornback_boar, bramble_bear, shardhorn_stag, stonehorn_ram, stormhorn_aurochs, mossback_tortoise, glassback_tortoise, sand_basilisk, lantern_toad)}
