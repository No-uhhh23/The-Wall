"""Four-legged monsters: hounds, boar, bear, ram, stag, aurochs, tortoises, basilisk, toad."""
from beast import *

L = Loft
MOUTH, TOOTH, NOSE = V3(.13, .035, .04), V3(.90, .86, .74), V3(.07, .055, .06)


class Quad(Beast):
    def __init__(s, name, d, **o):
        super().__init__(name, d); sh = s.sh; s.o = o; s.clr = o.get('clear', 1.); g = o.get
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
        nb = V3(0, s.y0 + s.by * g("neck_y", .35), s.bz * g("neck_z", .80)); s.NB = nb; s.P0 = nb + V3(0, s.nk * g("neck_up", .55), s.nk * g("neck_out", .85))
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
        r = s.lr; c = s.c["skin"]; low = c if low is None else low; claw = s.c["detail"] if claw is None else claw; F, K = s.F, s.K; M = lambda a, b, t: a * (1 - t) + b * t; b_ = bulk; fl = s.rich and not s.o.get("squat"); slim = .80 if fl else 1.      # the muscles make the shape, the core under them is lean
        T = lambda p, w, u, d: tuple(p) + (w * r * slim, u * r * slim, d * r * slim)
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
        if s.rich and not squat: s.muscles(b_)
        for t, J in (("f", F), ("h", K)):
            if t in s.o.get("own_feet", ""): continue
            foot = t + "*_f"; g = V3(J[3][0], 0, J[3][2]); s.use(low, s.surf, s.cr * .4, 1)
            slim = 1.
            if s.hoof:
                s.add(foot, L([T(J[2], .82, .86, .9), T(g + V3(0, 1.0 * r, .30 * r), .92, .95, 1.0)]), .02)
                s.use(claw, HORN, 0)
                for x in (-1, 1): s.add(foot, L([T(g + V3(x * .52 * r, 1.0 * r, .35 * r), .52, .95, .9), T(g + V3(x * .60 * r, .45 * r, .62 * r), .62, 1.15, 1.05), T(g + V3(x * .66 * r, -.1 * r, .85 * r), .68, 1.4, 1.2)]), .006, floor=True)
                s.use(low, s.surf); s.add(foot, Ball(g + V3(.5 * r, 1.45 * r, -.75 * r), (.24 * r, .4 * r, .3 * r)), .012); s.add(foot, Ball(g + V3(-.5 * r, 1.45 * r, -.75 * r), (.24 * r, .4 * r, .3 * r)), .012)
            else:
                q = r * paw
                s.add(foot, L([T(J[2], .82, .86, .86), tuple(g + V3(0, .85 * q, .35 * q)) + (1.15 * q, .8 * q, .8 * q), tuple(g + V3(0, .55 * q, .95 * q)) + (1.12 * q, .50 * q, .55 * q)]), .02, floor=True)
                s.paw(foot, g, q, toes, low, claw)
        return s

    def muscles(s, b=1.):
        """What lies under a short coat: each muscle its own belly, from bone to bone, with the furrow between two of them left open."""
        r = s.lr; F, K = s.F, s.K; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; M = lambda a, c, t: a * (1 - t) + c * t; o = lambda p, x, u, f: p + V3(x * r, u * r, f * r); W = lambda p, w, u, d=None: tuple(p) + (w * r, u * r, (u if d is None else d) * r)
        s.use(s.c["skin"], s.surf, s.cr, 1); k = .085 * r
        def belly(bone, a, c, w, fat, e=.45, k=k, cut=False):      # thin at both ends, fullest a little above the middle
            s.add(bone, L([W(a, w * .45, fat * .42), W(M(a, c, .22), w * .86, fat * .88), W(M(a, c, e), w, fat), W(M(a, c, .76), w * .72, fat * .66), W(c, w * .34, fat * .32)]), k, **({'cut': True} if cut else {}))
        top = V3(s.x * .62, y + .74 * by, .34 * bz)                                                                                  # fore: blade, deltoid, triceps, forearm
        belly("body", top, o(F[0], .55 * b, .9, .9), .62, 1.15); belly("f*_u", o(F[0], .70 * b, 1.7, .55), o(M(F[0], F[1], .80), .52 * b, 0, .55), .80 * b, 1.0)
        belly("f*_u", o(F[0], .62 * b, 1.4, -1.5), o(F[1], .42, .35, -.75), .82 * b, 1.10 * b, .40); belly("f*_u", o(F[0], .1, .2, 1.25), o(F[1], .1, .5, .55), .80, .80)
        belly("f*_l", o(F[1], .42, .1, .45), o(M(F[1], F[2], .72), .20, 0, .30), .62 * b, .66); belly("f*_l", o(F[1], .28, -.1, -.55), o(M(F[1], F[2], .66), .1, 0, -.30), .62 * b, .62); belly("f*_l", o(F[1], -.45, 0, .1), o(M(F[1], F[2], .6), -.3, 0, 0), .5, .7)
        hip = V3(s.x * .66, y + .66 * by, -.40 * bz); s.add("body", Ball(hip, (.55 * r, .42 * r, .75 * r)), .035)                         # hind: point of the hip, gluteus, thigh in front, the long one behind, calf
        belly("body", o(hip, .1, .1, -.3), o(K[0], .55 * b, .9, -1.2), .85, 1.35); belly("h*_u", o(K[0], .72 * b, 1.7, 1.25), o(K[1], .40, .55, .85), .95 * b, 1.35 * b, .48)
        belly("h*_u", o(K[0], .78 * b, 1.2, -1.15), o(K[1], .45, -.45, -.55), .88 * b, 1.35 * b, .46); belly("h*_u", o(K[0], .25, .3, -2.35), o(M(K[1], K[2], .30), .1, 0, -.70), .78 * b, .95 * b, .5)
        belly("h*_l", o(K[1], .34, .0, -.35), o(M(K[1], K[2], .74), .12, 0, -.35), .66 * b, .86 * b, .34); belly("h*_l", o(K[1], .36, -.1, .55), o(M(K[1], K[2], .70), .16, 0, .35), .48, .55, .34)
        s.add("h*_l", L([W(M(K[1], K[2], .55) + V3(0, .1 * r, -.55 * r), .26, .30), W(K[2] + V3(0, .55 * r, -.72 * r), .30, .36)]), .12 * r)           # the tendon to the hock
        s.add("body", L([(bx * .20, y - .02 * by, .96 * bz, .5 * r, .9 * r, .9 * r), (bx * .30, y - .30 * by, .84 * bz, .8 * r, 1.2 * r, 1.1 * r), (bx * .34, y - .62 * by, .62 * bz, .6 * r, .8 * r, .7 * r)]), .022)                  # two halves of the breast
        if s.surf == FUR or s.surf == SCALE:
            for i in range(5): s.add("body", L([(bx * .80, y + .40 * by, (.20 - i * .135) * bz, .010, .014, .014), (bx * .955, y - .02 * by, (.14 - i * .135) * bz, .011, .017, .017), (bx * .80, y - .44 * by, (.15 - i * .135) * bz, .010, .013, .013)]), .020)

    def paw(s, foot, g, q, toes, low, claw):
        """Toes one can count: each jointed and padded, its claw grown from it, and a small one on the inner side."""
        style = s.o.get("toes", "claw" if s.surf == SCALE else "paw"); cl = s.o.get("claws", 1.) * (1.05 if style == "claw" else .80); mid = (toes - 1) / 2; gap = (2.15 if style == "claw" else 2.25) / toes; fat = min((.285 if style == "claw" else .335) * (4 / toes) ** .8, .46)
        if style == "paw" and s.rich: gap *= 1.16; fat *= .93
        s.use(mix(dark(low, .55), (.10, .075, .065), .5), SKIN, 0., 1); s.add(foot, Ball(g + V3(0, .14 * q, .62 * q), (.92 * q, .17 * q, .58 * q)), .03 * q, floor=True); s.detail.add(len(s.parts) - 1); s.use(low, s.surf)
        for k in range(toes):
            u = k - mid; a = u * (.30 if style == "claw" else .20 if s.rich else .13) * 4 / max(toes, 3); s.toe(foot, g + V3(u * gap * q, 0, (.72 - .07 * u * u) * q), V3(np.sin(a), 0, np.cos(a)), q, (1.72 if style == "claw" else 1.50 if s.rich else 1.22) * (1 - .05 * u * u), style, fat, low, claw, cl)
        if toes > 2 and not s.o.get("squat"): s.toe(foot, g + V3(-.78 * q, 0, .12 * q), V3(-.80, 0, .55) if style == "claw" else V3(-.35, 0, 1.), q * .72, .95, style, fat * 1.05, low, claw, cl * .8, back=True)
        w = (1.1 + gap * mid + 1.1) * q; s.patch((max(g[0] - w, .004), -.012, g[2] - 1.5 * q), (g[0] + w, max(1.35 * q, .5 * q + .05), g[2] + 3.9 * q), max(q * .042, .0026), 2200 if s.rich else 1300, 1.0 * q)

    # ------------------------------------------------------------------- heads
    def eye_at(s, t, u, x, r, out=(.80, .22, .55), brow=.8, pupil="slit", lid=None):
        s.use(dark(s.c["skin"], .45), SKIN, 0, 0); q = .74 if s.rich else 1.; s.add("head", Ball(s.H(t, u, x * 1.10), (r * 1.02 * q, r * .98 * q, r * 1.08 * q), s.ang), .006, cut=True); s.use(s.c["skin"], s.surf, 0)
        if brow: s.add("head", L([s.R(t - 1.9 * r, u + 1.5 * r, r * .7, r * .5, r * .6, x * 1.05), s.R(t, u + 1.25 * r, r * .95, r * .55, r * .6, x * 1.12), s.R(t + 1.7 * r, u + (.95 - brow * .75) * r, r * .6, r * .4, r * .5, x * .86)]), .012)
        s.add("head", L([s.R(t - 1.4 * r, u - .5 * r, r * .5, r * .35, r * .4, x * 1.05), s.R(t + .1 * r, u - 1.15 * r, r * .7, r * .35, r * .4, x * 1.10), s.R(t + 1.5 * r, u - .5 * r, r * .4, r * .3, r * .4, x * .92)]), .01)
        o = V3(out[0], 0, 0) + s.up * out[1] + s.fd * out[2]; s.lids = getattr(s, 'lids', []) + [(s.H(t, u, x * 1.10), r * 1.04, unit(o), pupil)]      # set once the skin is there: see go()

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
            s.spike(s.H(t, u_up, w), -s.up + s.fd * .10 + V3(.08, 0, 0), r, l, "head", getattr(s, 'tooth', TOOTH), bend=tuple(-s.fd * l * .15), mirror=True)
            if k < n - 1: s.spike(s.H(t + (t0 - t1) * .5 / n, u_lo, w * .93), s.up + V3(.06, 0, 0), r * .9, l * (.95 if k != 0 else 1.5 * big), "jaw", getattr(s, 'tooth', TOOTH), mirror=True)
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
        clear = lambda P: np.prod([ss(r * 2.2 * s.clr, r * 4.5 * s.clr, np.linalg.norm(np.abs(P * [1, 0, 0]) + P * [0, 1, 1] - at - V3(0, r, 0), axis=1)) for at, r, _, _ in getattr(s, 'lids', [])] or [np.ones(len(P))], axis=0)
        super().tufts(n, lambda P, N, b: where(P, N, b) * clear(P), *a, **k)

    def go(s, h=.0115, tris=7000):
        if s.rich and not hasattr(s, 'faces'):                               # a mount's head in finer clay than its trunk
            c = A([s.H(t, u) for t in (-.8 * s.hz, .62 * s.hz + 1.7 * s.sn) for u in (-2.0 * s.hy, 1.5 * s.hy)]); s.faces = [((0, c[:, 1].min(), c[:, 2].min()), (1.5 * s.hx, c[:, 1].max(), c[:, 2].max()), max(.0044 * s.hx / .15, .0036), 12000, lambda p: (p - s.P0) @ s.fd + .62 * s.hz)]
        s.sculpt(h, (-.02, -.03, -s.bz * 1.05 - s.tl - .15), (max(s.bx * 1.35, s.x + s.lr * 3) + .12, s.y0 + s.by * 2.2 + s.nk + s.hy * 2, s.P0[2] + s.hz * 1.2 + s.sn * 1.3 + .1)); s.tris = tris
        for at, r, o, pupil in getattr(s, 'lids', []):                       # an eye sits in the skin, never under it
            v = s.P - at; f = v @ o; near = (np.linalg.norm(v - f[:, None] * o, axis=1) < r * .6) & (f > -r) & (f < r * 2.6)
            s.eye(at + o * np.clip((np.percentile(f[near], 92) if near.any() else 0.) - r * getattr(s, 'sunk', .72), 0., r * 1.7), r, o, pupil=pupil); e = at + o * np.clip((np.percentile(f[near], 92) if near.any() else 0.) - r * getattr(s, 'sunk', .72), 0., r * 1.7); v = unit(V3(0, 1, 0) - o * o[1])
            if s.rich and "eye" in s.c:                                      # heavy lids round it: the upper one cuts the eye, and that is where a beast of prey gets its look
                x = unit(np.cross([0, 1, 0], o)); u = np.cross(o, x); c_ = s.lid_col if hasattr(s, 'lid_col') else A(s.c["skin"])[:3] * .55; w_ = np.sign((s.fd @ x)) or 1.
                for a0, a1, th, k in getattr(s, 'almond', ((-.35, np.pi + .30, .34, .60), (np.pi + .1, 2 * np.pi - .1, .20, .66))):
                    rows = [tuple(e + unit(o * .92 + x * np.cos(a) * 1.25 + u * (np.sin(a) * k - getattr(s, 'slant', .16) * np.cos(a) * w_)) * r * 1.03) + (r * th * (.55 + .45 * abs(np.sin(a))),) for a in np.linspace(a0, a1, 11)]
                    s.tube(rows, "head", c_, c_, SKIN, sides=7, n=18, up=tuple(o), mirror=True)
            else: s.ball(e + v * r * .36 - o * r * .22, (r * 1.22, r * .95, r * 1.22), "head", s.lid_col if hasattr(s, 'lid_col') else dark(s.c["skin"], .30), s.surf if s.surf != FUR else SKIN, seg=9, rings=6, basis=A([np.cross(v, o), v, o]), mirror=True)
            s.shade((.05, .04, .04), ss(r * 1.45, r * 1.05, np.linalg.norm(np.abs(s.P * [1, 0, 0]) + s.P * [0, 1, 1] - at, axis=1)))
        # paler underneath, darker on the spine: how real coats go
        if s.rich: fl = np.where(s.code // 16 == s.surf, 1., 0.) * s.isin("body", "neck", "hl_", "hr_", "fl_", "fr_"); s.C = s.C * (1 - .62 * (fl * ss(.97, .62, s.open)))[:, None]      # the furrows between muscles hold shade
        N, P = s.N, s.P; body = s.isin("body", "neck"); s.shade(s.c["belly"], ss(-.05, -.75, N[:, 1]) * np.where(body, .85, .0) * ss(s.y0 + s.by * .1, s.y0 - s.by * .5, P[:, 1]))
        s.shade(dark(s.c["skin"], .4), ss(.6, .98, N[:, 1]) * body * .55 * (s.code // 16 == s.surf)); return s

    def stripes(s, col, f=17., amt=.8):
        P = s.P; w = np.sin(P[:, 2] * f + np.sin(P[:, 1] * 9) * 1.1 + np.sin(P[:, 0] * 13) * .6); s.shade(col, ss(.35, .75, w) * amt * ss(-.35, .25, s.N[:, 1]) * s.isin("body", "neck", "tail"))

    def spots(s, col, n=26, r=(.03, .07), amt=.75):
        i = s.rng.choice(np.where(s.isin("body", "h", "neck") & (s.N[:, 1] > -.2))[0], n); m = np.zeros(len(s.P))
        for c in i: m = np.maximum(m, ss(1.15, .8, np.linalg.norm(s.P - s.P[c], axis=1) / s.rng.uniform(*r)))
        s.shade(col, m * amt)

    def done(s, path):
        s.last()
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
    o = dict(dict(lean=True, nod=-.30), **o); s = Quad(name, d, **o); s.tooth = o.get("tooth", TOOTH); s.trunk(hump=o.get("hump", .06), tuck=o.get("tuck", .42), rump=o.get("rump", .9), chest=o.get("chest", 1.)); s.neckline(o.get("nw", .95), 1.15); s.limbs(o.get("bulk", 1.0), low=dark(s.c["skin"], .25), paw=1.05); s.canine(o.get("fang", 1.15)); s.tail(4, s.lr * .75, .35, .55); o.get("more", lambda s: None)(s)
    if o.get("ears", True): s.ears(-.30 * s.hz, .62 * s.hy, .55 * s.hx, s.hy * 1.15, s.hx * .34, .35, .30)
    s.go(.011, 7500)
    s.shade(mix(s.c["skin"], s.c["belly"], .7), s.isin("head", "jaw") * ss(.1, -.5, (s.P - s.P0) @ s.up / s.hy) * .8); return s


def coat(s, n=150, ln=.10, r=.012, tip=None):
    """Loose fur that breaks the outline: neck, withers, elbows, haunches, tail."""
    neck = lambda P, N, b: s.isin("neck") * 1.0 + s.isin("body") * ss(.25 * s.bz, .75 * s.bz, P[:, 2]) * .7
    s.tufts(n, neck, ln * 1.25, r * 1.2, None, tip); s.tufts(n // 2, lambda P, N, b: s.isin("body") * ss(.2, -.6, N[:, 1]) * .8 + s.isin("body") * ss(-.4, -.9, P[:, 2] / s.bz) * .5, ln, r, None, tip)
    s.tufts(n // 2, lambda P, N, b: s.isin("fl_u", "fr_u", "hl_u", "hr_u", "fl_l", "fr_l", "hl_l", "hr_l") * ss(-.2, -.8, N[:, 2]), ln * .9, r * .9, None, tip)


def brush(s, n=70, ln=.16, r=.016, tip=None, **k): s.tufts(n, lambda P, N, b: s.isin("tail"), ln, r, None, tip, lift=.45, flow=lambda p, nn: (0, -.25, -1), **k)


def grade(s, col, z0, z1, on, amt=1.):
    """Paint that comes in along the body, tail (z0) to nose (z1), in body lengths."""
    s.shade(col, ss(z0, z1, s.P[:, 2] / s.bz) * on * amt)


def low(s, h): return ss(h, h * .45, s.P[:, 1] + (s.noise(8.) - .5) * h * .5)            # how near the ground


def rimefang_wolf(d):
    """An old northern wolf: black saddle, white mask and socks; winter only sits on it."""
    s = hound("rimefang_wolf", d, fang=1.45); P, N = s.P, s.N; c, w = s.c["skin"], s.c["belly"]; dk = V3(.20, .21, .25); body = s.isin("body", "neck", "tail"); y = (P[:, 1] - s.y0) / s.by; fur = s.code // 16 == FUR
    s.shade(dk, body * ss(.05, .55, y + (s.noise(7.) - .5) * .7) * .85); s.shade((.42, .36, .31), body * np.exp(-((y - .05) / .28) ** 2) * .45); s.shade(w, body * ss(-.25, -.6, y) * .9); s.shade(w, low(s, .30) * s.isin("fl", "fr", "hl", "hr") * .85)
    u = (P - s.P0) @ s.up / s.hy; t = (P - s.P0) @ s.fd; s.shade(dk, s.isin("head") * fur * ss(.25, .75, u) * .75); s.shade(w, s.isin("head", "jaw") * fur * ss(.15, -.25, u) * .95); s.shade(w, s.isin("head") * fur * np.exp(-(np.abs(P[:, 0]) / s.hx / .2) ** 2) * ss(s.hz * .9, s.hz * .4, t) * ss(.6, .4, u) * .6)
    ruff = lambda P, N, b: s.isin("neck") * 1. + s.isin("body") * ss(.35 * s.bz, .8 * s.bz, P[:, 2]); s.tufts(300, ruff, .19, .018, None, light(w, .35), lift=.5); s.tufts(110, lambda P, N, b: s.isin("body", "neck") * ss(.7, .95, N[:, 1]), .17, .015, None, (.62, .64, .68), lift=.75); coat(s, 150, .13, .015); brush(s, 150, .21, .019, (.10, .10, .12))
    s.tufts(60, lambda P, N, b: s.isin("head") * (np.abs(P[:, 0]) > .6 * s.hx) * (P[:, 2] < s.P0[2] + .1), .13, .014, None, light(w, .3), lift=.4, flow=lambda p, n: (p[0] * .6, -.6, -.8))
    ice = s.c["detail"]
    for k in range(9): i = s.spot(s.isin("neck") * ss(.1, .7, N[:, 1])); s.crystal(P[i], N[i] + V3(0, .1, -1.), .009, s.rng.uniform(.05, .11), s.dom[i], ice, sides=4)      # ice caught in the ruff
    for k in range(7): i = s.spot(s.isin("neck", "jaw") * ss(-.5, -.95, N[:, 1])); s.spike(P[i], (0, -1, 0), .008, s.rng.uniform(.06, .12), s.dom[i], ice, (.95, .98, 1), surf="crystal")
    return s


def hollow_stalker(d):
    """Starved past living: hide over a ribcage one can see into, a bare skull worn like a mask."""
    s = Quad("hollow_stalker", d, lean=True, nod=-.42, neck_up=.70, neck_out=.70, stance=.70); bone, ink = s.c["detail"], V3(.045, .035, .04); s.trunk(hump=.10, tuck=.62, rump=.84); s.neckline(.88, 1.05); s.limbs(.92, low=dark(s.c["skin"], .35), paw=1.1, claw=dark(bone, .35)); s.canine(1.25); s.lids = []; s.use((.035, .028, .03), SKIN, 0, 0); s.add("head", Ball(s.H(.34 * s.hz, .27 * s.hy, .60 * s.hx), (.30 * s.hx, .30 * s.hy, .34 * s.hx), s.ang), .006, cut=True); s.add("head", Ball(s.H(.62 * s.hz + 1.0 * s.sn, .10 * s.hy, .13 * s.hx), (.10 * s.hx, .15 * s.hy, .16 * s.hx), s.ang), .006, cut=True); s.use(s.c["skin"], FUR); s.tail(4, s.lr * .6, .3, .5)
    bx, by, bz, y0 = s.bx, s.by, s.bz, s.y0; s.use(ink, SKIN, 0, 0)
    for i in range(5):                                                       # the gaps between the ribs, cut through
        z = (.40 - i * .165) * bz; s.add("body", L([(bx * .70, y0 + .42 * by, z + .02, .05, .030, .030), (bx * .98, y0 + .02 * by, z - .02, .09, .036, .036), (bx * .74, y0 - .46 * by, z - .07, .06, .028, .028)]), .010, cut=True)
    s.ears(-.30 * s.hz, .62 * s.hy, .55 * s.hx, s.hy * 1.0, s.hx * .26, .7, .75, .1); s.go(.0095, 8500); s.ball(s.H(.35 * s.hz, .24 * s.hy, .50 * s.hx), .085 * s.hx, "head", (1, 1, 1), surf="eye", seg=8, rings=5, mirror=True); s.sock = np.linalg.norm(np.abs(s.P * [1, 0, 0]) + s.P * [0, 1, 1] - s.H(.34 * s.hz, .27 * s.hy, .56 * s.hx), axis=1) / s.hx; P, N = s.P, s.N
    for i in range(6):                                                       # and the ribs themselves
        z = (.485 - i * .165) * bz; s.tube([(bx * .20, y0 + .80 * by, z + .06, .014), (bx * .74, y0 + .52 * by, z + .02, .016), (bx * .97, y0 + .02 * by, z - .02, .016), (bx * .74, y0 - .50 * by, z - .07, .013), (bx * .38, y0 - .72 * by, z - .08, .008)], "body", dark(bone, .12), bone, HORN, sides=6, n=11, mirror=True)
    m = np.where(s.isin("body", "neck") & (np.abs(P[:, 0]) < .03) & (N[:, 1] > .5))[0]
    for k in range(15): z = bz * (.92 - 1.78 * k / 14); i = m[np.argmin(np.abs(P[m, 2] - z))]; l = .055 * (1 + .9 * np.exp(-((k - 4) / 3) ** 2)); s.ball(P[i] + V3(0, .004, 0), (.022, .026, .030), s.dom[i], dark(bone, .1), HORN, seg=7, rings=5); s.spike(P[i], (s.rng.normal() * .12, 1, -.75), .016, l, s.dom[i], dark(bone, .2), light(bone, .15), sides=5, n=4)      # the spine stands out of the hide
    u = (P - s.P0) @ s.up / s.hy; t = (P - s.P0) @ s.fd; face = s.isin("head") * (s.code // 16 == FUR) * ss(-.35 * s.hz, -.05 * s.hz, t + (s.noise(14.) - .5) * .09) * ss(-.42, -.25, u); s.shade(bone, face); s.code = np.where(face > .5, STONE * 16, s.code); s.shade(dark(bone, .72), face * ss(.62, .78, s.noise(11., 3, (1.6, 1, .6))) * .75); s.shade((.33, .25, .17), face * ss(.55, .30, s.sock) * .8); s.shade((.03, .025, .025), ss(.345, .30, s.sock) * s.isin("head")); s.shade((.30, .22, .15), face * ss(.022, .010, np.abs(P[:, 0] + .008 * np.sin(P[:, 2] * 90))) * .8)
    s.mottle((.10, .085, .08), 6., .45, .62, .8, s.isin("body", "neck", "hl", "hr", "fl", "fr"))
    s.tufts(260, lambda P, N, b: s.isin("neck") * 1. + s.isin("body") * ss(.4 * bz, .8 * bz, P[:, 2]) * ss(-.2, .5, N[:, 1]) + s.isin("tail") * .8, .20, .011, (.09, .08, .075), (.24, .21, .19), lift=.35, jitter=.5); s.tufts(70, lambda P, N, b: s.isin("fl_l", "fr_l", "hl_l", "hr_l") * ss(0, -.8, N[:, 2]), .10, .010, (.09, .08, .075), (.24, .21, .19)); return s


def briar_hound(d):
    """Woven, not born: withies for muscle, canes over the back, hips and turning leaves."""
    s = hound("briar_hound", d, ears=False, nod=-.16, neck_up=.10, neck_out=1.0, neck_y=.25, tuck=.25, hump=.12, tooth=(.40, .32, .20), stance=.8, fang=1.5); P, N = s.P, s.N; s.code = np.where((s.code // 16 == FUR), BARK * 16, s.code); c, a = s.c["skin"], s.c["accent"]; up = s.isin("body", "neck"); s.code = np.where((s.code // 16 == FUR) & s.isin("body", "neck", "fl", "fr", "hl", "hr", "tail"), BARK * 16, s.code)
    s.mottle(dark(c, .45), 7., .42, .6, .75, stretch=(1, .5, .5)); s.mottle(a, 5., .50, .66, .8, up * ss(.1, .7, N[:, 1]), 2); s.shade((.17, .13, .09), low(s, .22) * .6)
    r = s.rng; top = lambda z, x: P[np.where(up & (N[:, 1] > .1))[0]][np.argmin(np.abs(P[np.where(up & (N[:, 1] > .1))[0]] - V3(x, s.y0 + s.by, z)) @ A([1.5, .2, 1]))]
    for k in range(9): z = s.bz * (.95 - 1.75 * (k + .5) / 9); x = r.uniform(-.8, .8) * s.bx; s.cane(top(z + .16, x), top(z - .20, -x * .7), .0085, "body" if z < .75 * s.bz else "neck", (.30, .21, .15), rise=r.uniform(.07, .17), thorns=11, leaves=6, wander=.03)
    hz, hy, hx, sn = s.hz, s.hy, s.hx, s.sn
    for k in range(15):                                                       # the head is plaited: withies wound from nape to nose, their ends left long
        ph = r.uniform(0, 6.28); w = r.choice([-1, 1]) * r.uniform(1.2, 3.2); q_ = []; cc = mix((.25, .18, .13), (.38, .30, .18), r.random()); e0 = r.uniform(-.75, .1); e1 = r.uniform(.55, .95)
        for t_ in np.linspace(e0, e1, 9):
            f = max(t_, 0); wd = hx * (.98 - .56 * f) ; hh = hy * (.86 - .50 * f); a_ = ph + w * t_; ca = np.cos(a_); ca = max(ca, -.30); q_.append(tuple(s.H(t_ * (hz * .62 + sn), .02 * hy + hh * ca - .10 * hy * f, wd * np.sin(a_))) + (.0125 * (1 - .45 * f) * r.uniform(.8, 1.2),))
        s.tube(q_, "head", dark(cc, .3), cc, BARK, sides=5, n=16)
    for x_, l in ((.55, .34), (.80, .24), (.30, .20)):                         # where ears would be, it leafed
        a0 = s.H(-.45 * hz, .60 * hy, x_ * hx); d_ = unit(V3(x_ * .9, .55, -1.)); s.tube([tuple(a0) + (.014,), tuple(a0 + d_ * l * .5 + V3(0, .03, 0)) + (.010,), tuple(a0 + d_ * l + V3(0, .09, 0)) + (.002,)], "head", (.24, .17, .12), (.40, .30, .18), BARK, sides=5, n=6, mirror=True)
        for j in range(6): u_ = .35 + .11 * j; [s.leaf((a0 + d_ * l * u_ + V3(0, .06 * u_, 0)) * [sg, 1, 1], (d_ + r.normal(size=3) * .8) * [sg, 1, 1], (0, 1, .2), .065, .040, "head", mix(a, (.66, .34, .12), r.random())) for sg in (1, -1)]
    for k in range(26): i = s.spot(up * ss(.0, .7, N[:, 1])); q = P[i] + N[i] * .05; s.ball(q, (.017, .021, .017), s.dom[i], (.62, .12, .07), SLIME, seg=8, rings=6); s.spike(q + V3(0, .018, 0), (0, 1, 0), .006, .015, s.dom[i], (.16, .12, .08), sides=4, n=3)      # rose hips
    s.tufts(240, lambda P, N, b: up * ss(.0, .7, N[:, 1]) + s.isin("tail") * .5, .075, .024, dark(a, .15), mix(a, (.62, .40, .16), .55), lift=.55, flat=.2, kind=SKIN, jitter=.6); s.tufts(150, lambda P, N, b: s.isin("neck", "fl_u", "fr_u", "hl_u", "hr_u") * 1., .13, .007, (.24, .18, .12), (.40, .34, .20), lift=.4, kind=BARK, jitter=.5); return s


def magma_hound(d):
    """Basalt that runs: columns broken along the back, the fire deep under and in the throat."""
    def slabs(s):                                                              # cooled crust, broken and riding on what still moves
        r = np.random.default_rng(4)
        for bone, c, e, n in (("body", V3(.46, .28, -.55) * [s.bx, s.by, s.bz], .15, 5), ("body", V3(.52, .42, .50) * [s.bx, s.by, s.bz], .15, 6), ("neck", V3(.10, .25, .88) * [1, s.by, s.bz], .10, 4)):
            for k in range(n): s.use(V3(.13, .115, .12) * r.uniform(.8, 1.3), STONE, .5, 0); s.add(bone, Crag(V3(0, s.y0, 0) + c + np.clip(r.normal(size=3), -1.3, 1.3) * [.03, .06, .10], V3(.6, .85, 1.1) * e * r.uniform(.6, 1.), r), .006)
        for t_, u, w, e in ((-.1, .62, .30, .36), (.35, .52, .30, .30), (.0, .30, .72, .30), (.7, .22, .2, .22)): s.use((.12, .105, .11), STONE, .3, 0); s.add("head", Crag(s.H(t_ * s.hz, u * s.hy, w * s.hx), V3(s.hx, s.hy * .8, s.hz * 1.2) * e, r), .006)
        s.use(s.c["skin"], STONE, .95, 0)
    s = hound("magma_hound", d, surf=STONE, cracks=.95, fang=1.0, more=slabs, ears=False, lean=False, nod=-.30, neck_up=.25, neck_out=.95, hump=.34, tuck=.05, rump=.72, chest=1.18, bulk=1.25, nw=1.25, stance=.78); P, N = s.P, s.N; r = s.rng; u = (P[:, 1] - s.y0) / s.by; s.shade((.085, .075, .078), np.full(len(P), .7)); s.mottle((.17, .15, .15), 4., .5, .66, .7)
    s.heat(np.clip(ss(.25, .8, u) * s.isin("body", "neck") + ss(.2, -.6, N[:, 1]) * s.isin("neck", "body") * .9 + s.isin("head", "jaw") * .15, 0, 1))
    m = np.where(s.isin("body", "neck") & (N[:, 1] > .25))[0]
    for i in r.choice(m, 46):                                               # broken columns, low on the flank, tall on the spine
        big = np.exp(-(P[i, 0] / (s.bx * .4)) ** 2) * ss(-1.0, .5, P[i, 2] / s.bz); q = r.uniform(.030, .050) * (.6 + .6 * big); l = r.uniform(.03, .06) + .13 * big * r.uniform(.4, 1.); dv = unit(N[i] * .6 + V3(0, 1.0, -.45) + r.normal(size=3) * .05); x = unit(np.cross(dv, [1, .1, .2])); y = np.cross(dv, x); sl = r.normal(size=2) * .35; R0 = [(x * np.cos(k * 1.0472) + y * np.sin(k * 1.0472)) * q for k in range(6)]; b0 = P[i] - dv * .02; PP, NN, II, CC = [], [], [], []; g = r.uniform(.8, 1.25) * V3(.115, .105, .11)
        tp = [b0 + v + dv * (l + (v @ x) * sl[0] + (v @ y) * sl[1]) for v in R0]
        for k in range(6): k2 = (k + 1) % 6; b = len(PP); nn = unit(np.cross(tp[k] - (b0 + R0[k]), R0[k2] - R0[k])); nn = nn if nn @ R0[k] > 0 else -nn; PP += [b0 + R0[k], b0 + R0[k2], tp[k2], tp[k]]; NN += [nn] * 4; CC += [V3(.16, .07, .045), V3(.16, .07, .045), g, g]; II += [[b, b + 1, b + 2], [b, b + 2, b + 3]]
        b = len(PP); PP += tp; NN += [dv] * 6; CC += [g * 1.35] * 6; II += [[b, b + k, b + k + 1] for k in range(1, 5)]; s.mesh(PP, NN, II, s.dom[i], g, STONE, cols=CC)
        if big > .5 and r.random() < .7: s.ball(P[i], V3(q * 1.7, q * .55, q * 1.9), s.dom[i], (1, 1, 1), surf='glow', seg=7, rings=4)
    s.shade((.95, .42, .12), s.isin("jaw", "head") * (1 - s.open) * .55); 
    for x_, l, b_ in ((.62, .17, -.5), (.86, .11, -.9)): s.crystal(s.H(-.2 * s.hz, .45 * s.hy, x_ * s.hx), V3(x_ * .8, .8, b_), .036, l, "head", (.10, .09, .095), (.20, .18, .185), surf="extra", mirror=True)      # splintered basalt for ears
    s.shade((.10, .09, .095), s.isin("hl", "hr", "body") * ss(-.2, -.7, P[:, 2] / s.bz) * .6)
    for i in range(3): s.ball(s.T[i + 1], (.055 - .010 * i,) * 3, "tail%d" % i, (.11, .10, .105), STONE, seg=7, rings=5, flat=True)
    return s


def thornback_boar(d):
    s = Quad("thornback_boar", d, hoof=True, nod=-.42, neck_y=.18, stance=.55); s.trunk(hump=.26, tuck=.12, rump=.88, chest=1.05); s.neckline(1.25, 1.35, 1.1); s.limbs(1.25, low=dark(s.c["skin"], .4), claw=(.13, .11, .10)); hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R
    s.add("head", L([R(-.8 * hz, .05 * hy, .80 * hx, .85 * hy, .75 * hy), R(-.1 * hz, .08 * hy, .90 * hx, .80 * hy, .72 * hy), R(.5 * hz, -.05 * hy, .62 * hx, .52 * hy, .46 * hy), R(.65 * hz + .5 * sn, -.16 * hy, .44 * hx, .36 * hy, .32 * hy), R(.65 * hz + .95 * sn, -.20 * hy, .40 * hx, .34 * hy, .30 * hy)]), .03)
    s.add("head", Ball(s.H(.02, -.25 * hy, .60 * hx), (.34 * hx, .44 * hy, .46 * hz), s.ang), .03)
    s.add("jaw", L([R(-.05 * hz, -.66 * hy, .52 * hx, .25 * hy, .24 * hy), R(.5 * hz, -.72 * hy, .44 * hx, .18 * hy, .20 * hy), R(.65 * hz + .75 * sn, -.70 * hy, .32 * hx, .14 * hy, .15 * hy)]), .016); s.mouth(.35 * hz, .65 * hz + 1.4 * sn, -.53 * hy, 1.3 * hx, .012, .05 * hy)
    pink = V3(.33, .185, .155); s.use(pink, SLIME, 0); s.add("head", L([R(.65 * hz + .92 * sn, -.17 * hy, .42 * hx, .37 * hy, .33 * hy), R(.65 * hz + 1.12 * sn, -.16 * hy, .44 * hx, .39 * hy, .33 * hy)]), .008)
    s.use(NOSE, SKIN); s.add("head", Ball(s.H(.65 * hz + 1.36 * sn, -.13 * hy, .19 * hx), (.085 * hx, .14 * hy, .13 * hx), s.ang), .006, cut=True); s.use(s.c["skin"], FUR)
    s.eye_at(.46 * hz, .36 * hy, .50 * hx, .150 * hx, (.55, .25, .80), .8); s.ears(-.35 * hz, .66 * hy, .62 * hx, hy * .95, hx * .30, .6, .15); iv = s.c["detail"]; t = .62 * hz + .62 * sn
    q = lambda *a: s.H(*a)
    for sg in (1, -1):                                                        # the left one broke on somebody's shield
        T_ = [tuple(q(t - .02, -.62 * hy, .30 * hx)) + (.030,), tuple(q(t + .03, -.52 * hy, .62 * hx)) + (.031,), tuple(q(t + .10, -.05 * hy, .92 * hx)) + (.024,)] + ([tuple(q(t + .10, .50 * hy, .90 * hx)) + (.013,), tuple(q(t + .05, .90 * hy, .72 * hx)) + (.001,)] if sg > 0 else [tuple(q(t + .10, .16 * hy, .93 * hx)) + (.017,), tuple(q(t + .09, .21 * hy, .92 * hx)) + (.004,)])
        s.tube([(a_ * sg, *r_) for a_, *r_ in T_], "jaw", dark(iv, .4), light(iv, .1), sides=8, n=14)
    s.tube([tuple(q(t + .06, -.42 * hy, .32 * hx)) + (.02,), tuple(q(t + .09, -.30 * hy, .58 * hx)) + (.018,), tuple(q(t + .09, .02 * hy, .66 * hx)) + (.001,)], "head", dark(iv, .2), iv, sides=7, n=8, mirror=True); s.at_mouth = s.H(.65 * hz + sn, -.5 * hy)
    s.tail(3, s.lr * .28, .5, .9); s.go(.0115, 8000); P, N = s.P, s.N; c = s.c["skin"]; coat_ = s.isin("body", "neck", "head", "fl", "fr", "hl", "hr") * (s.code // 16 == FUR); mud = V3(.20, .15, .10)
    s.shade((.10, .08, .075), coat_ * ss(.15, .85, N[:, 1] + (s.noise(6.) - .5)) * .7); s.mottle((.34, .23, .15), 5., .5, .68, .55, coat_); s.shade(light(c, .22), s.isin("head") * coat_ * ss(.3 * hz, .8 * hz, (P - s.P0) @ s.fd) * .5); s.shade(mud, low(s, .34) * .85); s.shade(mud, s.isin("body") * ss(-.1, -.7, N[:, 1]) * .7)
    s.tufts(26, lambda P, N, b: s.isin("tail2"), .12, .011, dark(c, .5), lift=.3)
    s.tufts(230, lambda P, N, b: s.isin("body", "neck") * ss(.80, .98, N[:, 1]) + s.isin("head") * ss(.85, 1, N[:, 1]) * (P[:, 2] < s.P0[2] - .04) * .7, .27, .013, (.055, .045, .045), (.40, .32, .25), lift=.95, flow=lambda p, n: (p[0] * 1.5, .1, -1))      # the crest it raises
    s.tufts(380, lambda P, N, b: s.isin("body", "neck") * ss(-.3, .5, N[:, 1]) * (np.abs(N[:, 1]) < .9), .15, .011, None, light(c, .22), lift=.4); s.tufts(170, lambda P, N, b: s.isin("body", "neck", "jaw") * ss(.3, -.5, N[:, 1]), .12, .012, dark(mud, .1), light(mud, .12), lift=.35, flow=lambda p, n: (0, -1, -.3))
    sc = V3(.46, .30, .26); m = np.where(s.isin("body", "neck") & (N[:, 1] > .35) & (np.abs(P[:, 0]) > .04))[0]; at = []
    for i in s.rng.permutation(m):                                            # thorns broken off in it, healed round
        if len(at) >= 13: break
        if any(np.linalg.norm(P[i] - q) < .15 for q in at): continue
        at.append(P[i]); r = s.rng.uniform(.016, .028); l = r * s.rng.uniform(4., 11.); s.shade(sc, ss(r * 3.2, r * 1.6, np.linalg.norm(P - P[i], axis=1)) * .8); th = s.c["accent"]; dv = N[i] + V3(0, .4, -.7) + s.rng.normal(size=3) * .25
        s.tube([tuple(P[i] - N[i] * r * .5) + (r,), tuple(P[i] + unit(dv) * l * .5) + (r * .72,), tuple(P[i] + unit(dv) * l) + (r * (.45 if len(at) % 2 else .03),)], s.dom[i], dark(th, .55), mix(th, (.40, .30, .20), .6), BARK, sides=6, n=5)
        if len(at) % 2: s.ball(P[i] + unit(dv) * l, r * .44, s.dom[i], (.66, .58, .40), BARK, seg=6, rings=4)
    return s


def bramble_bear(d):
    s = Quad("bramble_bear", d, squat=False, nod=-.22, stance=.60, neck_y=.30, claws=1.35); s.trunk(hump=.30, tuck=.05, rump=1.02, chest=1.05); s.neckline(1.25, 1.35, 1.2); s.limbs(1.35, low=dark(s.c["skin"], .3), toes=5, claw=(.80, .72, .56), paw=1.15); hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R; a = .55 * hz; b = s.c["belly"]
    s.add("head", L([R(-.7 * hz, .05 * hy, .80 * hx, .80 * hy, .75 * hy), R(-.1 * hz, .12 * hy, 1.02 * hx, .90 * hy, .80 * hy), R(.35 * hz, .08 * hy, .86 * hx, .72 * hy, .62 * hy)]), .03); s.use(b); s.add("head", L([R(.35 * hz, -.05 * hy, .56 * hx, .44 * hy, .40 * hy), R(a + .55 * sn, -.10 * hy, .46 * hx, .36 * hy, .34 * hy), R(a + 1.1 * sn, -.12 * hy, .38 * hx, .28 * hy, .28 * hy)]), .035); s.use(s.c["skin"])
    s.add("head", Ball(s.H(.0, -.15 * hy, .72 * hx), (.38 * hx, .48 * hy, .46 * hz), s.ang), .035); s.add("jaw", L([R(-.1 * hz, -.60 * hy, .56 * hx, .27 * hy, .25 * hy), R(.45 * hz, -.68 * hy, .46 * hx, .18 * hy, .20 * hy), R(a + .95 * sn, -.64 * hy, .28 * hx, .13 * hy, .15 * hy)]), .018); s.mouth(.28 * hz, a + 1.5 * sn, -.48 * hy, 1.3 * hx, .013, .06 * hy)
    s.use(NOSE, CHITIN); s.add("head", Ball(s.H(a + 1.16 * sn, .04 * hy), (.20 * hx, .15 * hy, .12 * hx), s.ang), .008); s.use(s.c["skin"], FUR); s.eye_at(.42 * hz, .40 * hy, .62 * hx, .125 * hx, (.72, .25, .64), .7, "round")
    s.fangs(a + 1.0 * sn, -.38 * hy, -.54 * hy, .27 * hx, .24 * hy, 6, 1.35); s.tongue(.1 * hz, a + .9 * sn, -.54 * hy, .2 * hx); s.at_mouth = s.H(a + sn, -.4 * hy)
    s.ears(-.35 * hz, .78 * hy, .72 * hx, hy * .55, hx * .34, .45, .1); s.tail(3, s.lr * .5, .6, .8); s.go(.012, 8500); g = s.c["accent"]; P, N = s.P, s.N; c = s.c["skin"]; fur = s.code // 16 == FUR; r = s.rng
    s.mottle(dark(c, .45), 3., .45, .62, .6, fur); s.shade((.50, .40, .30), fur * s.isin("neck", "body") * ss(.75, .95, P[:, 2] / s.bz) * ss(.4, -.2, N[:, 1]) * .5); s.shade((.60, .54, .46), s.isin("head", "jaw") * fur * ss(.2 * hz, .8 * hz, (P - s.P0) @ s.fd) * .55); s.shade(dark(c, .55), low(s, .30) * fur * .8)
    s.tufts(520, lambda P, N, b: s.isin("neck", "body") * ss(-.75, .1, N[:, 1]) * ss(.95, .6, N[:, 1]), .17, .020, None, light(c, .20), lift=.35); s.tufts(260, lambda P, N, b: s.isin("body", "neck", "jaw") * ss(.1, -.6, N[:, 1]), .19, .019, dark(c, .25), light(c, .1), lift=.3, flow=lambda p, n: (0, -1, -.2)); s.tufts(200, lambda P, N, b: s.isin("fl_u", "fr_u", "hl_u", "hr_u", "fl_l", "fr_l") * 1., .15, .018, None, light(c, .16), lift=.35)
    up = s.isin("body", "neck") & (N[:, 1] > .3); U = P[up]; top = lambda x, z: U[np.argmin(np.abs(U - V3(x, s.y0 + s.by * 1.2, z)) @ A([1.4, .15, 1]))]
    s.shade((.22, .27, .12), s.isin("body", "neck") * ss(.55, .95, N[:, 1] + (s.noise(5.) - .5) * .5) * .8); s.tufts(260, lambda P, N, b: s.isin("body", "neck") * ss(.5, .95, N[:, 1]), .085, .024, dark(g, .2), light(g, .15), lift=.7, flat=.2, kind=SKIN, jitter=.7)
    for k in range(15):                                                       # the thicket: long canes that arch and root again
        x0, x1 = r.uniform(-.85, .85, 2) * s.bx; z0 = s.bz * r.uniform(-.75, .85); z1 = np.clip(z0 + r.uniform(-.5, .5), -.85 * s.bz, .9 * s.bz); x1 = np.sign(x0) * s.bx * r.uniform(.9, 1.15); a_ = top(x0 * .6, z0); b_ = P[np.argmin(np.linalg.norm(P - V3(x1, s.y0 - r.uniform(-.1, .75) * s.by, z1), axis=1) + 9 * ~s.isin("body", "neck"))]
        out = V3(np.sign(x0) * .07, 0, 0); m_ = (a_ + b_) / 2 + V3(np.sign(x0) * .16, r.uniform(.16, .30), 0); Q = spline([tuple(a_ - V3(0, .02, 0)), tuple(a_ * .7 + m_ * .3 + V3(0, .10, 0)), tuple(m_), tuple(b_ + out), tuple(b_ + out * .8 + V3(0, -r.uniform(.14, .34), r.normal() * .05))], 13); w_ = r.uniform(.011, .016); cc = V3(.30, .19, .16) if k % 3 else V3(.34, .28, .15)      # each arches out of the hump and trails down the flank
        s.tube([tuple(q) + (w_ * (1 - .75 * i / 12),) for i, q in enumerate(Q)], "body", dark(cc, .2), light(cc, .1), BARK, sides=5, n=13)
        for j in range(8): i = r.integers(1, 12); dv = unit(r.normal(size=3)); s.spike(Q[i] + dv * w_ * .5, dv, w_ * .5, w_ * 2.8, "body", light(cc, .2), light(cc, .5), sides=3, n=3, kind=BARK)
        for j in range(9): i = r.integers(2, 13); dv = unit(r.normal(size=3) + V3(np.sign(x0) * .5, .1, 0)); s.leaf(Q[i], dv, (np.sign(x0) * .5, 1, .2), r.uniform(.07, .10), .055, "body", mix((.24, .32, .13), (.55, .24, .12), r.random() ** 2.5))
        if k % 3 < 2:                                                        # heavy with fruit
            c_ = Q[10] + out * .5
            for j in range(9): s.ball(c_ + r.normal(size=3) * .030 - V3(0, .03, 0), .023, "body", mix((.055, .025, .085), (.40, .07, .12), float(r.random() < .3)), SLIME, seg=6, rings=4)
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
    s.eye_at(s.o.get("et", .30) * hz, .22 * hy, .70 * hx, s.o.get("er", .125) * hx, (.86, .16, .48), .9, s.o.get("pupil", "bar")); s.at_mouth = s.H(a + sn, -.4 * hy)


def shardhorn_stag(d):
    """Dusk made into a deer: violet coat, a silver saddle of falling stars, winter branches of glass on its brow."""
    s = Quad("shardhorn_stag", d, hoof=True, er=.20, et=.34, pupil=None, nod=-.55, neck_up=.98, neck_out=.38, neck_y=.40, stance=.52, limb=.86); s.trunk(hump=.04, tuck=.40, rump=.90); s.neckline(.86, 1.0, 1.05); s.limbs(1.05, low=(.16, .13, .22), claw=(.30, .32, .42)); grazer(s); s.ears(-.30 * s.hz, .45 * s.hy, .72 * s.hx, s.hy * 1.45, s.hx * .34, 1.0, .25, .25); s.tail(3, s.lr * .6, .6, .7); s.go(.0112, 7500)
    b = s.c["belly"]; P, N = s.P, s.N; fur = s.code // 16 == FUR; y = (P[:, 1] - s.y0) / s.by; hy, hx, hz = s.hy, s.hx, s.hz; u = (P - s.P0) @ s.up / hy; t = (P - s.P0) @ s.fd
    s.shade((.20, .16, .30), s.isin("body", "neck", "hl_u", "hr_u", "fl_u", "fr_u") * ss(.2, .8, y + (s.noise(5.) - .5) * .5) * .75); s.shade((.70, .69, .76), s.isin("body") * ss(.62, .40, np.abs(P[:, 2] / s.bz + .05) + (s.noise(9., 2) - .5) * .35) * ss(-.05, .30, y + (s.noise(6., 4) - .5) * .5) * .92)
    s.shade(b, s.isin("tail", "body") * ss(-.85, -1.02, P[:, 2] / s.bz) * .9); s.shade((.90, .89, .92), s.isin("head") * fur * ss(.34, .20, np.abs(P[:, 0]) / hx * (1 + .9 * ss(.1 * hz, .9 * hz, t))) * ss(-.05, .2, u) * .95); s.shade((.12, .10, .17), s.isin("head") * fur * ss(.32, .45, np.abs(P[:, 0]) / hx) * ss(-.3 * hz, 0, t) * ss(.9 * hz, .5 * hz, t) * .7); s.shade((.13, .11, .18), s.isin("head", "jaw") * ss(.75 * hz, 1.3 * hz, t) * .8); s.shade(light(b, .25), s.isin("neck") * ss(.1, -.7, N[:, 1] - N[:, 2] * .9) * .7)
    s.spots((.86, .88, .98), 46, (.010, .021), .85)                           # stars, small ones
    s.tufts(330, lambda P, N, bb: s.isin("neck") * ss(.45, -.45, N[:, 1] - N[:, 2] * .8) + s.isin("body") * ss(.75 * s.bz, .95 * s.bz, P[:, 2]), .20, .014, None, light(b, .4), lift=.35, flow=lambda p, n: (0, -1, -.1)); s.tufts(60, lambda P, N, bb: s.isin("tail"), .12, .013, light(b, .3), flow=lambda p, n: (0, -.8, -1)); s.tufts(90, lambda P, N, bb: s.isin("neck") * ss(.6, .95, N[:, 1] - N[:, 2] * .3), .13, .012, (.17, .14, .25), (.45, .42, .58), lift=.6)
    ice = s.c["detail"]; r = s.rng; Y = lambda t, u, x: s.P0 + V3(x, u, t); wood = V3(.23, .20, .30)
    beam = [Y(-.05 * hz, .75 * hy, .42 * hx), Y(-.50 * hz, 1.7 * hy, 1.05 * hx), Y(-.85 * hz, 2.9 * hy, 2.0 * hx), Y(-.50 * hz, 4.2 * hy, 2.35 * hx), Y(.05 * hz, 5.1 * hy, 2.0 * hx)]; rr = [.036, .030, .023, .015, .003]
    s.tube([tuple(p) + (q,) for p, q in zip(beam, rr)], "head", mix(wood, ice, .35), mix(ice, (.90, .94, 1.), .6), HORN, sides=6, n=16, ridge=.16, mirror=True, surf="crystal"); B = spline([tuple(p) for p in beam], 40)
    for k, (f, dv, l) in enumerate(((.10, (.15, .35, 1.), .24), (.26, (.75, .45, .75), .26), (.40, (-.15, 1, -.45), .20), (.52, (.95, .6, .35), .30), (.66, (-.55, .9, .2), .20), (.78, (.8, .9, .1), .22), (.88, (-.4, 1., .35), .14))):      # every tine grows wood first, then turns to glass
        a = B[int(f * 39)]; dv = unit(dv); c = unit(dv + V3(0, .55, .15)); m = a + dv * l * .55; e = m + c * l * .6; w = .021 * (1.1 - f * .5); s.tube([tuple(a) + (w,), tuple(m) + (w * .8,), tuple(m + c * l * .18) + (w * .72,)], "head", mix(wood, ice, .6 + f * .3), mix(ice, (1, 1, 1), .3), HORN, sides=6, n=6, ridge=.12, mirror=True, surf="crystal"); s.crystal(m + c * l * .12, c, w * .95, l * .62, "head", mix(ice, (.80, .74, 1.), f), sides=5, mirror=True)
        for q in range(2): s.crystal(a + dv * l * (.2 + .25 * q), r.normal(size=3) + V3(0, .3, 0), .006, r.uniform(.03, .055), "head", ice, sides=4, mirror=True)
    for i in r.choice(np.where(s.isin("neck") & (N[:, 1] - N[:, 2] * .3 > .7))[0], 9): s.crystal(P[i], N[i] + V3(0, .25, -.9), .010, r.uniform(.05, .12), "neck", ice, sides=5)
    return s


def stonehorn_ram(d):
    """A cliff that eats grass: a fleece to its knees, lichen on horns as old as the pass."""
    s = Quad("stonehorn_ram", d, hoof=True, et=.46, er=.215, nod=-.55, neck_y=.45, stance=.55); f, s.c["skin"], wool = s.c["belly"], s.c["belly"], s.c["skin"]; s.trunk(hump=.16, tuck=.0, chest=1.12, rump=1.06); s.neckline(1.3, 1.2, 1.2); s.limbs(1.2, low=dark(f, .3), claw=(.15, .13, .12)); s.use(f, FUR); grazer(s); s.ears(-.1 * s.hz, .25 * s.hy, .80 * s.hx, s.hy * .8, s.hx * .28, 1., .1, .4)
    s.use(wool, FUR, 0, 0); r = s.rng
    for k in range(46):                                                       # the fleece hangs in felted ropes, not in balls
        a, z = r.uniform(.05, 2.0), r.uniform(-.98, .86); w = np.sqrt(max(1 - z * z * .66, .1)); q = lambda b, g: V3(np.sin(b) * s.bx * g * w, s.y0 + np.cos(b) * s.by * .98 * w, z * s.bz - (b - a) * .05); e = r.uniform(.038, .058); s.add("body", L([tuple(q(a, 1.) * [1, 1, 1]) + (e, e, e), tuple(q(a + .35, 1.07)) + (e * 1.1,) * 3, tuple(q(a + .75, 1.06) - V3(0, .03, 0)) + (e * .6,) * 3]), .014)
    s.use(f); s.tail(3, s.lr * .7, .8, 1.); s.go(.012, 9000); P, N = s.P, s.N; m = s.isin("body", "neck"); hn = s.c["detail"]
    s.shade(dark(wool, .45), m * (1 - s.open) * 1.6); s.mottle((.46, .42, .36), 4., .45, .62, .6, m); s.shade((.33, .29, .24), m * ss(-.1, -.8, N[:, 1]) * .8); s.shade(dark(f, .5), s.isin("head", "jaw") * .35); s.shade((.70, .67, .60), s.isin("head", "jaw") * ss(.7 * s.hz, 1.2 * s.hz, (P - s.P0) @ s.fd) * .6)
    s.tufts(900, lambda P, N, b: s.isin("body") * ss(-.95, -.2, N[:, 1]) + s.isin("neck") * ss(-.7, 0, N[:, 1]), .17, .019, None, light(wool, .28), lift=.35, flow=lambda p, n: (0, -1, -.35), jitter=.35); s.tufts(260, lambda P, N, b: s.isin("body", "neck") * ss(0, -.7, N[:, 1]), .26, .022, (.36, .32, .27), (.62, .57, .48), lift=.15, flow=lambda p, n: (0, -1, -.05)); s.tufts(120, lambda P, N, b: s.isin("fl_u", "fr_u", "hl_u", "hr_u", "fl_l", "fr_l") * 1., .16, .017, wool, light(wool, .2), lift=.3)
    s.tufts(70, lambda P, N, b: s.isin("head") * ss(.6, .95, N[:, 1]) * (P[:, 2] < s.P0[2] + .02), .11, .02, wool, lift=.6); s.tufts(90, lambda P, N, b: s.isin("jaw"), .20, .013, wool, light(wool, .3), flow=lambda p, n: (0, -1, -.1))
    hx, hy, hz = s.hx, s.hy, s.hz; c = s.H(-.10 * hz, .55 * hy, .62 * hx); rows = []
    rows.append(tuple(c - s.up * .10 - s.fd * .06 - V3(.045, 0, 0)) + (.050,))
    for k in range(16): th = .1 + 8.3 * k / 15; R_ = .195 * (1 - .56 * k / 15); rows.append(tuple(c + s.up * (R_ * np.cos(th) - .195 + .15) - s.fd * R_ * np.sin(th) + V3(.034 * max(th, 0) + .020, 0, 0)) + (max(.064 * (1 - k / 16.8), .003),))
    P_, N_, I_, L_ = tube(rows, sides=10, n=60, up=(1, 0, 0)); C_ = spline(A(rows)[:, :3], 60); ring = np.repeat(np.arange(60), 10); step = (ring % 4) / 3.; P_ = C_[ring] + (P_ - C_[ring]) * (1.10 - .20 * step)[:, None]; col = A(hn) * (1.08 - .40 * step)[:, None]; li = np.clip(lumps(P_ * 22) * 2.4 - 1.1, 0, 1)[:, None] * (N_[:, 1:2] > -.2); col = col * (1 - li) + A([.58, .60, .30]) * li       # every ring a year, with lichen in it
    s.mesh(P_, N_, I_, "head", hn, HORN, along=L_, cols=np.clip(col, 0, 1), mirror=True)
    s.tube([(0, *q) for q in ((s.y0 - .55 * s.by, .80 * s.bz, .012), (s.y0 - .85 * s.by, .84 * s.bz, .010))], "neck", (.30, .20, .12), None, SKIN, sides=5, n=3); s.ball((0, s.y0 - 1.0 * s.by, .85 * s.bz), (.045, .055, .045), "neck", (.42, .34, .20), METAL, seg=10, rings=6); return s      # somebody's bell


def stormhorn_aurochs(d):
    """A thunderhead with hooves: the mane boils forward, and where it was struck the scars fork down its side."""
    s = Quad("stormhorn_aurochs", d, hoof=True, clear=.95, er=.15, et=.42, nod=-.48, neck_y=.22, stance=.52, broad=1.25, cracks=.0); s.trunk(hump=.56, tuck=.16, rump=.80, chest=1.10); s.neckline(1.45, 1.7, 1.6); s.limbs(1.35, low=dark(s.c["skin"], .35), claw=(.10, .09, .09)); grazer(s); hx, hy, hz, sn = s.hx, s.hy, s.hz, s.sn; a = .7 * hz; R_ = s.R
    s.use(mix(s.c["skin"], (.40, .34, .30), .5), s.surf, 0, 0); s.add("head", L([R_(.42 * hz, -.05 * hy, .92 * hx, .56 * hy, .60 * hy), R_(a + .30 * sn, -.13 * hy, .86 * hx, .50 * hy, .52 * hy), R_(a + .95 * sn, -.18 * hy, .94 * hx, .46 * hy, .48 * hy)]), .04); s.add("jaw", L([R_(.45 * hz, -.70 * hy, .62 * hx, .16 * hy, .18 * hy), R_(a + .85 * sn, -.66 * hy, .70 * hx, .14 * hy, .17 * hy)]), .03)          # a bull's muzzle is as wide as its brow
    s.use((.045, .038, .042), SLIME, 0, 0); s.add("head", Ball(s.H(a + 1.18 * sn, -.10 * hy), (.80 * hx, .36 * hy, .13 * hz), s.ang), .02); s.use((.012, .008, .010), SKIN); s.add("head", Ball(s.H(a + 1.46 * sn, -.04 * hy, .42 * hx), (.17 * hx, .15 * hy, .16 * hx), s.ang), .012, cut=True); s.use(s.c["skin"], s.surf)
    s.ears(-.15 * s.hz, .30 * s.hy, .85 * s.hx, s.hy * .8, s.hx * .28, 1., .15, .35)
    s.add("neck", L([(0, s.y0 - .55 * s.by, .78 * s.bz, .03, .10, .12), tuple(s.H(-.4 * s.hz, -.95 * s.hy)) + (.025, .06, .07)]), .05); s.tail(4, s.lr * .35, .6, 1.2); s.go(.0125, 8500); k = V3(.105, .10, .125); hn = s.c["detail"]; g = s.c["glow"]; P, N = s.P, s.N; r = s.rng; side = s.isin("body", "hl_u", "hr_u")
    s.mottle((.34, .28, .24), 3.2, .48, .64, .6, side); s.shade((.62, .56, .48), s.isin("body") * np.exp(-(P[:, 0] / .045) ** 2) * ss(.6, .9, N[:, 1]) * ss(.2, -.2, P[:, 2] / s.bz) * .55); s.shade((.60, .54, .48), s.isin("head", "jaw") * (s.code // 16 != SLIME) * ss(.74 * s.hz, .92 * s.hz, (P - s.P0) @ s.fd) * .75)
    for sg in (1, -1):                                                         # Lichtenberg: one trunk at the withers, forking to the haunch
        stack = [(V3(sg * s.bx * .55, s.y0 + .75 * s.by, .10 * s.bz), V3(0, -.55, -1.), .30, .022, 0)]
        while stack:
            q, dv, l, w, dp = stack.pop(); dv = unit(dv + r.normal(size=3) * [0, .45, .35]); e = q + dv * l; T = np.clip((P - q) @ dv / l, 0, 1); D = np.linalg.norm((P - q - np.outer(T * l, dv)) * [.25, 1, 1], axis=1) * (1 + .5 * lumps(P * 40)); m = side * (P[:, 0] * sg > .05) * ss(w * 1.9, w * .8, D); s.shade((.50, .30, .34), m * .8)
            if dp < 4:                                                         # it never quite went out
                pts = [P[np.argmin(np.linalg.norm((P - (q + dv * l * f_)) * [.3, 1, 1], axis=1) + 9 * ((P[:, 0] * sg < .05) | (side < .5)))] for f_ in np.linspace(0, 1, 6)]; s.tube([tuple(v * [1, 1, 1] + V3(sg * .004, 0, 0) + r.normal(size=3) * .006) + (max(w * .36 * (1 - .12 * i), .003),) for i, v in enumerate(pts)], "body", (1, 1, 1), None, sides=4, n=8, surf="glow")
            if dp < 4: stack += [(e, dv + V3(0, -.6, .1), l * .72, w * .75, dp + 1), (e, dv + V3(0, .5, -.2), l * .66, w * .68, dp + 1)]
    s.tufts(430, lambda P, N, b: s.isin("neck") * ss(s.P0[2] + .02, s.P0[2] - .08, P[:, 2]) + s.isin("body") * ss(.10 * s.bz, .5 * s.bz, P[:, 2]) * ss(-.6, .3, N[:, 1]), .34, .036, k, (.20, .19, .235), lift=.22, flow=lambda p, n: (n[0] * .25, -1., -.30), curl=.35, jitter=.16, seg=4, flat=.42); s.tufts(230, lambda P, N, b: s.isin("head", "neck") * ss(.05, .35, (P - s.P0) @ s.up / s.hy) * ss(.52 * s.hz, .30 * s.hz, (P - s.P0) @ s.fd) * ss(-.25 * s.hz, .0, (P - s.P0) @ s.fd) * ss(.62 * s.hx, .40 * s.hx, np.abs(P[:, 0])), .15, .028, k, (.21, .20, .25), lift=.42, curl=.3, jitter=.22, seg=4, flow=lambda p, n: (p[0] * .5, -.35, 1.) if (p - s.P0) @ s.fd > -.1 * s.hz else (p[0] * 3, -.8, .3)); s.shade(dark(s.c["skin"], .45), s.isin("head", "jaw") * (s.code // 16 != SLIME) * ss(.78 * s.hz, .5 * s.hz, (P - s.P0) @ s.fd) * .6); s.tufts(110, lambda P, N, b: s.isin("jaw", "neck") * ss(-.4, -.9, N[:, 1]), .34, .026, k, (.19, .18, .22), jitter=.14, flow=lambda p, n: (0, -1, -.1)); s.tufts(46, lambda P, N, b: s.isin("tail3"), .20, .014, k, flow=lambda p, n: (0, -1, -.1))
    hx, hy, hz = s.hx, s.hy, s.hz; q = s.H
    A_ = [tuple(q(-.15 * hz, .55 * hy, .45 * hx)) + (.062,), tuple(q(-.20 * hz, .72 * hy, 1.4 * hx)) + (.056,), tuple(q(.15 * hz, .85 * hy, 2.4 * hx)) + (.044,), tuple(q(.85 * hz, 1.45 * hy, 2.65 * hx)) + (.028,), tuple(q(1.40 * hz, 2.4 * hy, 2.15 * hx)) + (.001,)]
    s.tube(A_, "head", dark(hn, .62), hn, sides=9, n=26, ridge=.07, mirror=True)
    S_ = spline(A_, 30); pt = [S_[i] for i in range(6, 27, 3)]
    for sg in (1, -1):
        z = [V3(sg * p[0], p[1], p[2]) + V3(0, .92, .35) * p[3] * .97 + r.normal(size=3) * [.003, .002, .012] for p in pt]; s.tube([tuple(v) + (.013 * (1 - .6 * i / len(z)),) for i, v in enumerate(z)], "head", g, None, sides=4, n=len(z) * 2, surf="glow")
        for j in range(0, len(z) - 1): e_ = z[j] + V3(sg * r.uniform(-.05, .08), r.uniform(-.10, -.04), r.uniform(-.04, .05)); s.tube([tuple(z[j]) + (.008,), tuple((z[j] + e_) / 2 + r.normal(size=3) * .010) + (.006,), tuple(e_) + (.001,)], "head", g, None, sides=3, n=4, surf="glow")       # the crack it left, still live
    return s


def tortoise(name, d, moss=False):
    s = Quad(name, d, squat=True, nod=-.12, stance=.86, neck_y=.05, neck_up=.42, neck_out=.95, surf=SCALE, limb=1.0, claws=.8); bx, by, bz, y = s.bx, s.by, s.bz, s.y0; c, sc = s.c["skin"], s.c["shell"]; s.trunk(tuck=.1); a, b = V3(0, y + .0 * by, .55 * bz), s.P0
    s.add("neck", L([tuple(a) + (s.hx * 1.15, s.hy * 1.3, s.hy * 1.2), tuple((a + b) / 2 - V3(0, .015, 0)) + (s.hx * .85, s.hy * .95, s.hy * 1.0), tuple(b) + (s.hx * .78, s.hy * .85, s.hy * .85)]), .04)
    for k in range(4): q = a + (b - a) * (.25 + k * .2); s.add("neck", L([tuple(q + V3(-.0, 0, .0)) + (s.hx * (1.06 - .07 * k), s.hy * (1.17 - .08 * k), s.hy * (1.15 - .06 * k)), tuple(q + V3(0, 0, .022)) + (s.hx * (1.02 - .07 * k), s.hy * (1.12 - .08 * k), s.hy * (1.1 - .06 * k))]), .02)      # wrinkles
    s.limbs(1.15, low=dark(c, .15), toes=4, claw=light(s.c["detail"], .1) if not moss else (.30, .25, .18), paw=1.0); hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R
    s.use(c, SCALE); s.add("head", L([R(-.7 * hz, 0, .72 * hx, .72 * hy, .72 * hy), R(-.1 * hz, .08 * hy, 1. * hx, .90 * hy, .76 * hy), R(.45 * hz, .06 * hy, .80 * hx, .72 * hy, .60 * hy), R(.85 * hz, -.02 * hy, .50 * hx, .52 * hy, .44 * hy)]), .03); hn = dark(mix(c, sc, .5), .25)
    s.use(hn, HORN); s.add("head", L([R(.62 * hz, .0, .60 * hx, .56 * hy, .36 * hy), R(.98 * hz + sn * .4, -.10 * hy, .36 * hx, .42 * hy, .40 * hy), R(1.10 * hz + sn, -.40 * hy, .12 * hx, .20 * hy, .28 * hy)]), .015); s.add("jaw", L([R(.55 * hz, -.70 * hy, .50 * hx, .20 * hy, .18 * hy), R(.95 * hz + sn * .3, -.64 * hy, .26 * hx, .16 * hy, .14 * hy)]), .015); s.use(c, SCALE); s.add("jaw", L([R(-.15 * hz, -.62 * hy, .62 * hx, .28 * hy, .24 * hy), R(.5 * hz, -.70 * hy, .52 * hx, .20 * hy, .18 * hy)]), .02)
    s.mouth(.10 * hz, 1.0 * hz + sn * .55, -.50 * hy, 1.3 * hx, .006); s.eye_at(.42 * hz, .32 * hy, .70 * hx, .135 * hx, (.80, .2, .56), 1.2, "round" if moss else "slit"); s.at_mouth = s.H(hz + sn, -.45 * hy)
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
    """A hill that walks: turf and ferns, a young birch leaning with the wind, a stone or two it once slept against."""
    s, o, (X, Y, Z) = tortoise("mossback_tortoise", d, True); r = s.rng; P, N = s.P, s.N; g = V3(.23, .30, .11); m = s.isin("body") * (s.code // 16 == STONE); s.mottle((.42, .40, .33), 5., .5, .66, .6, m); s.shade(g, m * ss(.30, .85, N[:, 1] + (s.noise(6.) - .5) * .7) * .9); s.mottle((.66, .66, .52), 11., .62, .70, .55, m, 4); s.mottle(dark(s.c["skin"], .4), 9., .5, .64, .55, s.isin("head", "neck", "fl", "fr", "hl", "hr"))
    s.tufts(760, lambda P, N, b: m * ss(.45, .95, N[:, 1]), .075, .011, dark(g, .1), (.50, .56, .24), lift=1.1, jitter=.8, flat=.3, kind=SKIN); s.tufts(90, lambda P, N, b: m * ss(.5, .05, np.abs(N[:, 1] - .1)), .17, .010, (.20, .26, .10), (.40, .44, .20), lift=.15, flow=lambda p, n: (0, -1, 0), flat=.3, kind=SKIN)
    top = np.where((m > 0) & (N[:, 1] > .55))[0]; F = P[top]; near = lambda x, z: top[np.argmin((F[:, 0] - x) ** 2 + (F[:, 2] - z) ** 2)]
    for k in range(17): i = r.choice(top); [s.frond(P[i], N[i] + V3(np.cos(a), .25, np.sin(a)) * 1.1, r.uniform(.10, .19), "body", mix(g, (.40, .46, .16), r.random()), n=5) for a in np.linspace(0, 6.28, 5)[:-1] + r.uniform(0, 2)] if k < 9 else flower(s, P[i] + N[i] * .05, N[i], .026, "body", (.93, .90, .78) if k % 2 else (.70, .58, .82))
    i = near(.12, -.16); q = P[i]; lean = V3(.30, 0, -.16); T_ = [q - V3(0, .04, 0), q + lean * .35 + V3(0, .22, 0), q + lean * .8 + V3(0, .46, 0), q + lean * 1.45 + V3(0, .70, 0)]; Q = spline([tuple(v) + (w,) for v, w in zip(T_, (.030, .022, .015, .004))], 16)
    s.tube(Q, "body", (.66, .62, .55), (.42, .30, .22), BARK, sides=7, n=16)                                       # the birch
    for k in range(16):
        c = Q[r.integers(6, 16)]; dv = unit(r.normal(size=3) * [1, .6, 1] + V3(.4, .5, -.2)); e = c[:3] + dv * r.uniform(.09, .20); s.tube([tuple(c[:3]) + (.006,), tuple((c[:3] + e) / 2 + V3(0, .02, 0)) + (.004,), tuple(e) + (.0015,)], "body", (.40, .29, .20), None, BARK, sides=3, n=4)
        for j in range(9): w = r.normal(size=3); s.leaf(e * .75 + c[:3] * .25 + w * .045, w + V3(.4, -.3, 0), r.normal(size=3) + V3(0, 1, 0), .062, .044, "body", mix((.44, .50, .17), (.78, .58, .16), r.random() ** 2))
    for x, z, k in ((-.20, .12, .085), (-.10, .20, .05), (.22, .30, .06)): i = near(x, z); s.ball(P[i] + V3(0, k * .2, 0), (k, k * .8, k * 1.1), "body", mix((.44, .43, .40), g, .25), STONE, seg=8, rings=5, flat=True)
    for k in range(7): i = s.spot(m * ss(.45, .1, np.abs(N[:, 1] - .15))); s.bracket(P[i], N[i], r.uniform(.04, .075), "body", (.55, .36, .20))
    s.tufts(40, lambda P, N, b: s.isin("jaw") * ss(-.2, -.8, N[:, 1]), .15, .010, (.25, .30, .12), (.44, .46, .24), lift=.1, flow=lambda p, n: (0, -1, 0), kind=SKIN); return s


def glassback_tortoise(d):
    """One great bed of smoky quartz grown slowly through the shell, a season in every layer."""
    s, o, (X, Y, Z) = tortoise("glassback_tortoise", d); ice = s.c["detail"]; r = s.rng; P, N = s.P, s.N; m = s.isin("body") * (s.code // 16 == STONE); smoke = V3(.23, .19, .27); s.mottle(dark(s.c["skin"], .4), 8., .5, .64, .6, s.isin("head", "neck", "fl", "fr", "hl", "hr")); s.shade((.62, .60, .66), m * ss(.62, .72, s.noise(12., 2)) * .4)
    C0 = o + V3(.03, Y * .72, -.12)
    s.shade(smoke, m * ss(.62, .30, np.linalg.norm((P - C0) * [1, .7, .8], axis=1)) * .85)
    for k in range(34):                                                       # leaning out from one heart, the oldest in the middle
        a = k * 2.399; q = np.sqrt(k / 34.); at = C0 + V3(np.sin(a) * .34 * q, -.10 * q * q - .06, np.cos(a) * .44 * q); dv = unit(V3(np.sin(a) * q * .85, 1.05, np.cos(a) * q * .85 - .10) + r.normal(size=3) * .10); big = 1.15 - q * .85; l = (.62 * big + .06) * r.uniform(.75, 1.05); w = (.068 * big + .020) * r.uniform(.8, 1.1)
        c = mix(mix(smoke, (.50, .46, .62), r.random() * .6), ice, .15 + .55 * q); s.crystal(at, dv, w, l, "body", c, light(mix(c, (.86, .84, 1.), .55), .1), sides=6)
        if k % 2: x = unit(np.cross(dv, r.normal(size=3))); s.crystal(at + dv * l * .1 + x * w, dv + x * .35, w * .45, l * .45, "body", mix(c, ice, .4), sides=5)
    for k in range(11): i = s.spot(m * ss(.6, .2, np.abs(N[:, 1] - .35))); s.crystal(P[i], N[i] + V3(0, .5, -.1) + r.normal(size=3) * .2, r.uniform(.012, .024), r.uniform(.05, .10), "body", mix(smoke, ice, .5))
    for i in r.choice(np.where(s.isin("neck", "head") & (N[:, 1] > .6) & (s.P[:, 2] < s.P0[2] + .04))[0], 7): s.crystal(P[i], N[i] + V3(0, .2, -.7), .012, r.uniform(.03, .06), s.dom[i], mix(smoke, ice, .6))
    return s


def reptile_head(s, teeth=9, frill=True):
    hx, hy, hz, sn, R = s.hx, s.hy, s.hz, s.sn, s.R; a = .7 * hz
    s.add("head", L([R(-.75 * hz, .0, .75 * hx, .72 * hy, .70 * hy), R(-.15 * hz, .12 * hy, 1.05 * hx, .88 * hy, .74 * hy), R(.35 * hz, .10 * hy, .80 * hx, .72 * hy, .55 * hy), R(a + .3 * sn, -.05 * hy, .58 * hx, .48 * hy, .42 * hy), R(a + .85 * sn, -.10 * hy, .50 * hx, .42 * hy, .34 * hy), R(a + 1.15 * sn, -.16 * hy, .34 * hx, .30 * hy, .24 * hy)]), .025)
    s.add("jaw", L([R(-.25 * hz, -.62 * hy, .72 * hx, .30 * hy, .28 * hy), R(.35 * hz, -.72 * hy, .56 * hx, .20 * hy, .20 * hy), R(a + 1.0 * sn, -.64 * hy, .36 * hx, .16 * hy, .18 * hy)]), .015); s.mouth(.0, a + 1.6 * sn, -.48 * hy, 1.4 * hx, .009, .05 * hy); s.use(NOSE, SKIN); s.add("head", Ball(s.H(a + 1.05 * sn, .12 * hy, .24 * hx), (.05 * hx, .08 * hy, .08 * hx)), .005, cut=True); s.use(s.c["skin"], s.surf)
    s.eye_at(.28 * hz, .42 * hy, .66 * hx, .16 * hx, (.82, .3, .48), 1.1); s.fangs(a + 1.0 * sn, -.40 * hy, -.56 * hy, .33 * hx, .34 * hy, teeth, 1.2, .1 * hz); s.tongue(.1 * hz, a + .9 * sn, -.54 * hy, .22 * hx); s.at_mouth = s.H(a + sn, -.4 * hy)


def sand_basilisk(d):
    """Painted like the canyon it hunts in, and it opens a sail to the sun."""
    s = Quad("sand_basilisk", d, squat=False, nod=-.05, stance=.98, surf=SCALE, neck_y=.05, claws=1.3); s.trunk(tuck=.05, rump=.95); s.neckline(1.25, 1.1, 1.1); s.limbs(1.05, low=dark(s.c["skin"], .2), claw=(.24, .17, .12)); reptile_head(s); s.tail(4, s.bx * .55, .12, .22); s.go(.0112, 8000); a, k = s.c["accent"], s.c["detail"]; P, N = s.P, s.N; r = s.rng; hx, hy, hz, q = s.hx, s.hy, s.hz, s.H; y = (P[:, 1] - s.y0) / s.by; on = s.isin("body", "neck", "tail", "head", "fl", "fr", "hl", "hr")
    w = P[:, 1] * 11 + (s.noise(3.) - .5) * 5 + np.abs(P[:, 0]) * 3                # the strata: rust, cream, rose and ochre, tilted a little
    for lo, c in ((.0, (.52, .25, .15)), (1.6, (.80, .66, .47)), (3.0, (.62, .38, .27)), (4.6, (.76, .50, .26))): s.shade(c, on * ss(.55, .85, np.sin(w - lo)) * ss(-.7, -.2, N[:, 1]) * .8)
    s.shade((.26, .13, .10), s.isin("head") * np.exp(-(((P - s.P0) @ s.up / hy - .42) / .16) ** 2) * ss(hz * 1.1, -.2 * hz, (P - s.P0) @ s.fd) * .85); s.spots((.88, .78, .60), 40, (.012, .03), .6)
    s.tube([tuple(q(-.25 * hz, .65 * hy, .55 * hx)) + (.034,), tuple(q(-.75 * hz, 1.35 * hy, .85 * hx)) + (.027,), tuple(q(-1.05 * hz, 2.4 * hy, .75 * hx)) + (.001,)], "head", dark(k, .2), light(k, .45), sides=8, n=16, ridge=.10, mirror=True)
    for j in range(4): s.spike(q(-.45 * hz - .02 * j, (.35 - .32 * j) * hy, (.85 + .06 * j) * hx), V3(1, 0, 0) + s.up * (.4 - .3 * j) - s.fd * 1.1, .018, .15 - .018 * j, "head", k, light(k, .4), mirror=True)
    m = np.where(s.isin("body", "neck") & (np.abs(P[:, 0]) < .03) & (N[:, 1] > .5))[0]; n = 12; Z = np.linspace(.86, -.92, n) * s.bz; R_ = []       # the sail: long spines, skin between them, a dark eye painted on it
    for i, z in enumerate(Z): v = P[m[np.argmin(np.abs(P[m, 2] - z))]] - V3(0, .015, 0); h = s.by * 1.75 * np.sin(np.pi * (i + 1.) / (n + .6)) ** .8 * (.92 + .16 * (i % 2)); dv = unit(V3(0, 1, -.42)); R_.append((v * [0, 1, 1], dv, h)); s.tube([tuple(v * [0, 1, 1]) + (.014,), tuple(v * [0, 1, 1] + dv * h * .6 - V3(0, 0, .02)) + (.009,), tuple(v * [0, 1, 1] + dv * h * 1.07 - V3(0, 0, .06)) + (.001,)], "body", dark(k, .2), light(a, .3), HORN, sides=5, n=8)
    G, C = [], []; kk = np.linspace(0, n - 1, (n - 1) * 2 + 1)
    for u in np.linspace(0, 1, 7):
        row = []
        for j in kk:
            i = min(int(j), n - 2); f = j - i; p0 = [R_[i + e][0] + R_[i + e][1] * R_[i + e][2] * u - V3(0, 0, .06) * u * u for e in (0, 1)]; p = p0[0] * (1 - f) + p0[1] * f - V3(0, .035 * u * (f > 0), 0) + V3(.012 * np.sin(j * 2.1) * u, 0, 0); row.append(p); e = np.hypot((j - 5.2) / 2.0, (u - .58) / .27); c = mix((.70, .30, .16), (.93, .70, .36), u); c = mix(c, (.20, .10, .12), ss(1.05, .85, e)); c = mix(c, (.36, .62, .60), ss(.72, .55, e)); c = mix(c, (.10, .06, .08), ss(.34, .24, e)); C.append(mix(c, (.36, .14, .10), .75 * (u > .95)))
        G.append(row)
    s.sheet(G, "body", a, cols=A(C)); 
    for i in range(1, s.tn + 1):
        for j in range(3): t = (i - 1 + j / 3) ; c0, c1 = s.T[i - 1], s.T[i]; p = c0 * (1 - j / 3) + c1 * j / 3; l = .11 * (1 - t / 4.6); s.spike(p + V3(0, s.bx * .50 * (1 - t / 4.3), 0), (0, 1, -.8), l * .3, l, "tail%d" % (i - 1), a, light(a, .3))
    s.tufts(120, lambda P, N, b: s.isin("body", "tail0", "tail1", "hl_u", "hr_u") * (np.abs(N[:, 0]) > .5) * (N[:, 1] > -.1), .05, .017, k, light(k, .35), lift=.8, kind=HORN, sides=4, seg=3); return s


def lantern_toad(d):
    """Broad as a door and pleased with itself. Marsh lights live in the glands of its back, under skin thin as paper."""
    s = Quad("lantern_toad", d, squat=False, nod=.10, stance=1.12, surf=SKIN, neck_y=-.02, neck_out=1.9); c, b = s.c["skin"], s.c["belly"]; s.trunk(tuck=-.16, rump=1.0, chest=1.08); hx, hy, hz, R = s.hx, s.hy, s.hz, s.R
    s.neckline(1.12, 1.1, 1.25); s.limbs(1.1, low=dark(c, .15), toes=3, claw=(.24, .20, .12), paw=1.25); s.use(c, SKIN)
    s.add("head", L([R(-.7 * hz, .10 * hy, 1.05 * hx, .85 * hy, .85 * hy), R(.1 * hz, .06 * hy, 1.22 * hx, .78 * hy, .60 * hy), R(.65 * hz, -.06 * hy, 1.04 * hx, .54 * hy, .40 * hy), R(1.02 * hz, -.14 * hy, .62 * hx, .32 * hy, .24 * hy)]), .035); s.use(b); s.add("jaw", L([R(-.8 * hz, -.60 * hy, 1.10 * hx, .40 * hy, .62 * hy), R(.1 * hz, -.66 * hy, 1.16 * hx, .26 * hy, .56 * hy), R(.62 * hz, -.60 * hy, .98 * hx, .20 * hy, .30 * hy), R(.98 * hz, -.50 * hy, .56 * hx, .13 * hy, .15 * hy)]), .02)
    s.mouth(-.25 * hz, 1.4 * hz, -.40 * hy, 1.7 * hx, .004, .05 * hy); s.use(dark(c, .15), SKIN); s.add("head", Chain([tuple(s.H(-.2 * hz, -.34 * hy, 1.16 * hx)) + (.022,), tuple(s.H(.40 * hz, -.33 * hy, 1.10 * hx)) + (.022,), tuple(s.H(.86 * hz, -.27 * hy, .68 * hx)) + (.020,), tuple(s.H(1.12 * hz, -.24 * hy, 0)) + (.018,)]), .02)       # a lip
    s.use(c, SKIN); s.add("head", Ball(s.H(.02 * hz, .74 * hy, .66 * hx), (.27 * hx, .36 * hy, .27 * hz)), .025); s.use(MOUTH, SKIN); s.add("head", Ball(s.H(.98 * hz, .08 * hy, .22 * hx), (.022, .018, .022)), .006, cut=True); s.use(c)
    s.add("neck", L([R(-.75 * hz, .55 * hy, .10, .05, .05, .95 * hx), R(-1.35 * hz, .50 * hy, .13, .07, .06, 1.05 * hx)]), .03)      # the poison glands behind the eyes
    s.at_mouth = s.H(1.1 * hz, -.4 * hy); s.tl = .01; s.T = []; s.go(.0118, 8000); P, N = s.P, s.N; r = s.rng; E = s.H(.13 * hz, .84 * hy, .78 * hx); o_ = unit(V3(.62, .16, .77)); s.eye(E, .160 * hx, o_, pupil=None); x_ = unit(np.cross([0, 1, 0], o_)); s.ball(E + o_ * .160 * hx * .80, (.115 * hx, .040 * hx, .045 * hx), "head", (.015, .012, .02), HORN, seg=9, rings=6, basis=A([x_, np.cross(o_, x_), o_]), mirror=True); s.tube([tuple(E + V3(-.055, .032, -.03)) + (.012,), tuple(E + V3(.0, .062, .008)) + (.019,), tuple(E + V3(.045, .040, .0)) + (.012,)], "head", dark(c, .1), None, SKIN, sides=6, n=8, mirror=True)
    up = ss(-.2, .3, N[:, 1]) * s.isin("body", "head", "neck", "hl", "hr", "fl", "fr") * (s.code // 16 == SKIN)       # fallen leaves: big brown shapes with a pale vein down the back
    s.mottle((.36, .25, .13), 4.2, .50, .56, .85, up); s.mottle((.17, .17, .09), 5.5, .56, .61, .85, up, 3); s.mottle((.52, .42, .20), 8., .62, .66, .7, up, 6); s.shade((.70, .66, .38), s.isin("body", "neck", "head") * np.exp(-((P[:, 0] + (s.noise(9.) - .5) * .03) / .011) ** 2) * ss(.6, .9, N[:, 1]) * .8)
    s.shade(b, s.isin("body", "neck", "jaw") * ss(-.15, -.6, N[:, 1])); s.shade((.45, .42, .24), s.isin("jaw", "body") * ss(-.1, -.5, N[:, 1]) * ss(.55, .62, s.noise(15.)) * .7)
    s.tufts(260, lambda P, N, bb: s.isin("body", "head", "hl_u", "hr_u", "fl_u", "fr_u", "neck") * ss(-.1, .5, N[:, 1]), .026, .022, None, light(c, .22), lift=2.5, kind=SKIN, sides=5, seg=3, curl=0)
    g = s.c["glow"]; m = np.where(s.isin("body") & (N[:, 1] > .40))[0]; at = []
    for i in r.permutation(m):                                                # lamps in two loose rows; each has a lid of skin
        big = np.exp(-((np.abs(P[i, 0]) - .55 * s.bx) / (.22 * s.bx)) ** 2)
        if len(at) >= 15: break
        if big < .35 or any(np.linalg.norm(P[i] - q) < .13 for q in at): continue
        at.append(P[i]); q = r.uniform(.034, .060) * (.6 + .5 * big); s.ball(P[i] + N[i] * q * .10, q, "body", (1, 1, 1), surf="glow", seg=10, rings=7); s.shade(mix(g, c, .25), ss(q * 3.4, q * 1.2, np.linalg.norm(P - P[i], axis=1)) * .75)
        x = unit(np.cross(N[i], [.2, .1, 1])); y = np.cross(N[i], x); ring = [P[i] + (x * np.cos(a) + y * np.sin(a)) * q * 1.02 + N[i] * q * (.12 + .22 * np.sin(a)) for a in np.linspace(0, 6.283, 11)]          # a swollen lip of skin, higher behind
        s.tube([tuple(v) + (q * .30,) for v in ring], "body", dark(c, .1), None, SKIN, sides=5, n=14)
    s.pivot("tongue", "jaw", s.H(.2 * hz, -.52 * hy)); s.tube([tuple(s.H(.2 * hz, -.52 * hy)) + (.05,), tuple(s.H(.6 * hz, -.50 * hy)) + (.07,), tuple(s.H(.85 * hz, -.50 * hy)) + (.055,)], "tongue", (.62, .20, .26), (.80, .34, .40), SLIME, sides=8, n=8, flat=.4); return s


RECIPES = {f.__name__: f for f in (rimefang_wolf, hollow_stalker, briar_hound, magma_hound, thornback_boar, bramble_bear, shardhorn_stag, stonehorn_ram, stormhorn_aurochs, mossback_tortoise, glassback_tortoise, sand_basilisk, lantern_toad)}
