"""Monsters on two legs: brutes, golems, goblin kinds, the witch, the treant and the armoured dead.

Man lays out hips, spine, arms and legs from the catalog's shape and hangs the
muscles on them. The rest pose is a stoop with slack arms; +x of a joint swings
its limb forward (MobMotion.biped). Hands hang knuckles forward, thumbs inward.
"""
from beast import *

L = Loft
MOUTH, TOOTH, BONE, NOSE = V3(.13, .035, .04), V3(.88, .84, .70), V3(.78, .74, .62), V3(.07, .055, .06)
lerp = lambda a, b, t: a * (1 - t) + b * t


class Man(Beast):
    def __init__(s, name, d, **o):
        super().__init__(name, d); sh = s.sh; s.opt = o; g = o.get
        s.tx, s.ty, s.tz = sh["torso"]; s.ll, s.lr, s.al, s.ar = sh["leg_len"], sh["leg_r"], sh["arm_len"], sh["arm_r"]; s.fi, s.hr, s.hu = sh["fist"], sh["head"], sh["hunch"]
        s.surf = g("surf", SKIN); s.cr = g("cracks", 0.); s.soft = .035 * max(s.tx / .3, .7); H = s.ll + s.lr; s.H = H; p = s.pivot
        p("hips", "", (0, H, 0)); p("torso", "hips", (0, H + .15 * s.ty, 0)); s.t0 = V3(0, H + .15 * s.ty, 0)
        s.lean = s.hu * g("lean", 1.0) + .06
        s.P0 = s.tr(1.72, .10); p("head", "torso", s.P0); s.ang = g("nod", .0); s.fd = V3(0, np.sin(s.ang), np.cos(s.ang)); s.up = V3(0, np.cos(s.ang), -np.sin(s.ang)); p("jaw", "head", s.hd(.10, .12))
        w = g("wide", 1.08); S = s.tr(1.48, -.02, w * s.tx); out, fore = g("out", .20), g("fore", .42)
        while True:                                                          # long arms hang wider, clear of the feet
            E = S + V3(np.sin(out), -np.cos(out), -.06) * s.al * .5; W = E + unit(V3(.02 + (out - .2) * .4, -1, fore)) * s.al * .5
            if W[1] > s.fi * 2.1 + .06 or out > .7: break
            out += .03; fore += .05
        s.S, s.E, s.W_ = S, E, W; s.dw = unit(W - E)
        hipx = s.tx * g("hipx", .55); ank = s.lr * .95; s.T = V3(hipx, H, 0); s.K = V3(hipx * 1.10, H * .53, .13 * H); s.A = V3(hipx * 1.08, ank, -.06 * H)
        for sd, sg in (("l", -1), ("r", 1)):
            m = A([sg, 1, 1]); p("arm_" + sd, "torso", S * m); p("elbow_" + sd, "arm_" + sd, E * m); p("hand_" + sd, "elbow_" + sd, W * m)
            p("thigh_" + sd, "hips", s.T * m); p("knee_" + sd, "thigh_" + sd, s.K * m); p("foot_" + sd, "knee_" + sd, s.A * m)
            s.legs.append(["thigh_" + sd, "knee_" + sd, "foot_" + sd, 0, sg, [float(s.A[0] * sg), 0., -float(s.A[2] + .05 * H)]])
        s.at_mouth = s.hd(1.2, .3)

    def tr(s, u, f=0., x=0.):
        """On the torso: u torso heights up the bent spine, f torso depths forward, x across."""
        a = s.lean * (.5 + u * .55); n = 12; q = V3(0, 0, 0)
        for i in range(n): t = (i + .5) / n * u; b = s.lean * (.3 + 1.0 * t); q = q + V3(0, np.cos(b), np.sin(b)) * u / n * s.ty
        b = s.lean * (.3 + u); return s.t0 + q + V3(0, -np.sin(b), np.cos(b)) * f * s.tz + V3(x, 0, 0)

    def hd(s, t, u, x=0.): return s.P0 + (s.fd * t + s.up * u + V3(x, 0, 0)) * s.hr
    def R(s, t, u, w, ru, rd=None, x=0.): return tuple(s.hd(t, u, x)) + (w * s.hr, ru * s.hr, (ru if rd is None else rd) * s.hr)
    def r(s, u, f, w, ru, rd=None, x=0.): return tuple(s.tr(u, f, x * s.tx)) + (w * s.tx, ru * s.tz, (ru if rd is None else rd) * s.tz)

    # ------------------------------------------------------------------ heavy arms that rest on the body
    # Where a fist lies on a thigh the two would grow into one skin, which tears into a web when the arm
    # goes up. With s.apart on, a thin cut keeps them two bodies, and neither side follows the other's bones.
    apart = 0.
    SIDES = dict(arm=("arm",), fore=("elbow", "hand"), trunk=("torso", "head", "jaw"), legs=("hips", "thigh", "knee", "foot"))

    def side_of(s, bone): return next(k for k, v in s.SIDES.items() if bone.startswith(v))

    def meet(s, a, b, y):
        """How freely two sides may grow together at height y: 1 = joined, 0 = cut apart."""
        k = {a, b}
        if k in ({"arm", "fore"}, {"trunk", "legs"}): return np.ones_like(y)
        return ss(s.S[1] - 1.5 * s.ar, s.S[1] - .7 * s.ar, y) if k == {"arm", "trunk"} else np.zeros_like(y)

    def field(s, h, lo, hi):
        if not s.apart: return super().field(h, lo, hi)
        every = s.parts; F = {}
        for k in s.SIDES: s.parts = [q for q in every if s.side_of(q[0]) == k]; ax, F[k] = super().field(h, lo, hi)
        s.parts = every; y = ax[1][None, :, None]; out = None
        cut = {k: np.maximum.reduce([F[k]] + [(F[k] - F[o] + s.apart) / 2 - s.meet(k, o, y) for o in F if o != k]) for k in F}
        for f in cut.values():                                              # joined softly where they do meet
            if out is None: out = f; continue
            g = np.maximum(.02 - np.abs(out - f), 0) / .02; out = np.minimum(out, f) - g * g * .005 * (np.abs(out - f) < .02) * (np.minimum(out, f) < .3)
        return ax, out

    def weights(s, P, soft=.03):
        if not s.apart or len(P) != len(getattr(s, "N", ())): return super().weights(P, soft)
        keys = list(s.pivots); s_ = [s.side_of(k) if k.startswith(sum(s.SIDES.values(), ())) else "trunk" for k in keys]
        bi, bw = super().weights(P - s.N * s.apart * .8, .004); mine = np.array([s_[i] for i in bi[np.arange(len(P)), bw.argmax(1)]])      # just under the skin there is no doubt whose it is
        B, W = super().weights(P, soft); W = W.copy()
        for k in s.SIDES:
            for o in s.SIDES:
                if o != k: m = (mine == k)[:, None] & (np.array(s_)[B] == o); W *= np.where(m, s.meet(k, o, P[:, 1])[:, None], 1)
        lost = W.sum(1) < 1e-4; B[lost], W[lost] = bi[lost], bw[lost]
        o = np.argsort(-W, 1); W = np.take_along_axis(W, o, 1); return np.take_along_axis(B, o, 1), W / W.sum(1)[:, None]

    # ------------------------------------------------------------------ body
    def trunk(s, belly=.0, chest=1., waist=.80, gaunt=False, neck=1.):
        c = s.c["skin"]; s.use(c, s.surf, s.cr, 0); tx, ty, tz, B = s.tx, s.ty, s.tz, s.tr
        s.add("hips", L([(0, s.H - .16 * ty, .0, .62 * tx, .62 * tz, .60 * tz), (0, s.H + .08 * ty, 0, .80 * tx * max(waist, .8), .70 * tz, .72 * tz)]), .05); s.add("hips", Ball((.40 * tx, s.H - .06 * ty, -.35 * tz), (.40 * tx, .30 * ty, .50 * tz)), .05)
        # path runs up, so "up" of a loft row is the back... radius above = toward -f
        s.add("torso", L([s.r(.0, 0, .84 * waist, .72, .74 + belly), s.r(.40, .04, .90 * waist, .74, .80 + belly), s.r(.80, .0, .96 * lerp(waist, 1, .5), .84, .80 + belly * .5), s.r(1.15, -.04, 1.0 * chest, .92, .84), s.r(1.42, -.05, .92 * chest, .84, .70), s.r(1.62, -.02, .55, .60, .50)]), .05)
        if not s.opt.get("smooth"): s.add("torso", Ball(B(1.20, .55, .40 * tx), (.46 * tx, .30 * ty, .38 * tz * (1 if not gaunt else .5)), -.2), .035)                    # chest plates
        s.add("torso", L([s.r(.55, -.45, .20, .32, x=.50), s.r(1.05, -.55, .30, .40, x=.55), s.r(1.40, -.45, .26, .36, x=.62)]), .05)             # shoulder blades
        s.add("torso", L([s.r(1.64, -.10, .18, .30, x=.20), s.r(1.52, -.15, .24, .38, x=.62), s.r(1.46, -.05, .22, .36, x=.98)]), .05)             # yoke
        s.add("torso", L([tuple(B(1.45, -.1)) + (.50 * tx * neck, .5 * tz * neck, .5 * tz * neck), tuple(s.hd(-.15, .35)) + (.62 * s.hr * neck,) * 3]), .05)
        if gaunt:
            for i in range(4): s.add("torso", L([s.r(1.18 - i * .17, -.45, .05, .07, x=.72), s.r(1.12 - i * .17, .30, .05, .07, x=.88), s.r(1.05 - i * .17, .86, .05, .07, x=.38)]), .018)
        elif not s.opt.get("smooth"):
            for i in range(3): s.add("torso", Ball(B(.78 - i * .24, .70 + belly * .9, .24 * tx), (.23 * tx, .11 * ty, .16 * tz)), .03)

    def arms(s, bulk=1., low=None, forearm=1.):
        c = s.c["skin"]; low = c if low is None else low; r = s.ar; S, E, W = s.S, s.E, s.W_; b = bulk; T = lambda p, w, u=None, d=None: tuple(p) + (w * r, (u or w) * r, (d or u or w) * r)
        s.use(c, s.surf, s.cr, 1); s.add("arm_*", Ball(S + V3(-.1 * r, .05 * r, 0), (1.55 * r * b, 1.55 * r * b, 1.55 * r * b)), .05)
        s.add("arm_*", L([T(S + V3(-.5 * r, -.3 * r, 0), 1.2 * b), T(lerp(S, E, .5), 1.16 * b, 1.25 * b, 1.35 * b), T(E, .92)]), .035); s.add("arm_*", L([T(lerp(S, E, .3) + V3(0, 0, .55 * r), .6 * b), T(lerp(S, E, .62) + V3(0, 0, .6 * r), .75 * b), T(E + V3(0, .1 * r, .3 * r), .4)]), .03)
        s.use(mix(c, low, .5)); f = forearm; s.add("elbow_*", L([T(E, .94), T(lerp(E, W, .30), 1.18 * f, 1.2 * f), T(lerp(E, W, .72), .86 * f), T(W, .72)]), .03); s.add("elbow_*", Ball(E + V3(0, .05 * r, -.7 * r), (.5 * r, .5 * r, .5 * r)), .025)

    def hands(s, fingers=4, claw=None, low=None, ln=1., grip=(), kind=None):
        """Open hands, or a fist round a haft for the sides in grip."""
        c = s.c["skin"]; low = c if low is None else low; claw = s.c["detail"] if claw is None else claw; q = s.fi; W, d = s.W_, s.dw; x = getattr(s, 'xh', V3(1, 0, 0)); bk = unit(np.cross(d, x)); bk = bk if bk[2] > 0 else -bk      # bk: back of the hand, forward
        s.use(low, s.surf if kind is None else kind, s.cr * .6, 1); T = lambda p, w, u: tuple(p) + (w * q, u * q, u * q); s.add("hand_*", L([T(W - d * .15 * q, .50, .42), T(W + d * .45 * q, .72, .42), T(W + d * .95 * q, .82, .36)]), .025); s.use(c if low is c else low)
        for k in range(fingers):
            u = (k - (fingers - 1) / 2) * 1.55 / fingers; a = W + d * 1.0 * q + x * u * q; w = 1.0 / fingers + .02
            if grip: e1, e2 = a + d * .28 * q + bk * .08 * q, a + d * .22 * q - bk * .50 * q; e3 = a - d * .12 * q - bk * .62 * q
            else: sp = x * u * .55; e1 = a + (d + sp * .5) * .55 * q * ln + bk * .10 * q; e2 = e1 + unit(d + sp * .4 - bk * .55) * .50 * q * ln; e3 = e2 + unit(d - bk * 1.3) * .34 * q * ln
            s.add("hand_*", L([T(a - d * .2 * q, w, w), T(a, w * 1.08, w * 1.10), T(lerp(a, e1, .55), w * .84, w * .84), T(e1, w * 1.02, w * 1.06), T(lerp(e1, e2, .55), w * .76, w * .76), T(e2, w * .90, w * .94), T(e3, w * .62, w * .62)]), .008)
            if claw is not False: s.talon(e3, e3 - e2, -bk, w * .56 * q, .72 * q * s.opt.get("claws", 1.), "hand_*", claw, low)
        th = W + d * .35 * q - x * .62 * q; e1 = th + unit(d * .8 - x * .6 - bk * .3) * .55 * q; e2 = e1 + unit(d - bk * .5 + x * .1) * .45 * q
        if grip: e2 = e1 + unit(x * .9 - bk * .8) * .5 * q
        s.add("hand_*", L([T(th, .30, .30), T(e1, .27, .27), T(e2, .19, .19)]), .012)
        if claw is not False and not grip: s.talon(e2, e2 - e1, -bk, .15 * q, .55 * q * s.opt.get("claws", 1.), "hand_*", claw, low)
        s.palm = W + d * .85 * q - bk * .28 * q

    def shanks(s, bulk=1., low=None, toes=3, claw=None, foot=1., flat=False):
        c = s.c["skin"]; low = c if low is None else low; claw = s.c["detail"] if claw is None else claw; r = s.lr; b = bulk; T_, K, A_ = s.T, s.K, s.A; T = lambda p, w, u=None, d=None: tuple(p) + (w * r, (u or w) * r, (d or u or w) * r)
        s.use(c, s.surf, s.cr, 1); s.add("thigh_*", L([T(T_ + V3(-.1 * r, .1 * r, 0), 1.45 * b, 1.6 * b), T(lerp(T_, K, .45), 1.36 * b, 1.5 * b), T(K, 1.02, 1.05)]), .045); s.add("thigh_*", Ball(K + V3(0, .05 * r, .45 * r), (.62 * r, .7 * r, .62 * r)), .02)
        s.use(mix(c, low, .5)); s.add("knee_*", L([T(K, 1.0), T(lerp(K, A_, .35) + V3(0, 0, -.25 * r), 1.08 * b, 1.18 * b), T(lerp(K, A_, .75), .76), T(A_, .78)]), .03)
        s.use(low, s.surf, s.cr * .5, 1); q = r * foot; a = V3(A_[0], 0, A_[2]); s.add("foot_*", L([T(A_, .80), tuple(a + V3(0, .62 * q, .55 * q)) + (1.0 * q, .62 * q, .65 * q), tuple(a + V3(.08 * q, .42 * q, 1.6 * q)) + (1.18 * q, .42 * q, .48 * q)]), .025, floor=True); s.add("foot_*", Ball(a + V3(0, .45 * q, -.65 * q), (.66 * q, .60 * q, .55 * q)), .025, floor=True)
        if flat: return
        if claw is False: claw = dark(low, .5)
        style = s.opt.get("toes", "claw" if s.surf in (SCALE, BARK, STONE) else "paw"); tq = .86 * q; mid = (toes - 1) / 2; fat = min((1. / toes + .05) / .86, .44); cl = min(.62 * s.opt.get("claws", 1.) + .15, 1.15)
        s.use(mix(dark(low, .55), (.10, .075, .065), .5), SKIN, 0., 1); s.add("foot_*", Ball(a + V3(.06 * q, .14 * q, 1.35 * q), (1.0 * q, .17 * q, .55 * q)), .03 * q, floor=True); s.detail.add(len(s.parts) - 1); s.use(low, s.surf, s.cr * .5)
        for k in range(toes):
            u = k - mid; an = u * (.20 if style == "claw" else .12) * 4 / max(toes, 3) + .05; s.toe("foot_*", a + V3((u * 2.05 / toes + .08) * q, 0, (1.52 - .07 * u * u) * q), V3(np.sin(an), 0, np.cos(an)), tq, (1.45 if style == "claw" else 1.12) * (1 - .05 * u * u), style, fat, low, claw, cl)
        s.patch((max(a[0] - 1.9 * q, .004), -.012, a[2] - 1.5 * q), (a[0] + 2.1 * q, max(1.35 * q, .5 * q + .05), a[2] + 4.4 * q), max(q * .042, .0026), 1300, 1.0 * q)

    # ------------------------------------------------------------------ heads
    def look(s, t, u, x, r, brow=.8, pupil="slit", socket=None, bone="head"):
        c = s.c["skin"]; hr = s.hr; k = r * hr; s.use(dark(c, .6) if socket is None else socket, SKIN, 0, 0); s.add(bone, Ball(s.hd(t + .05, u, x), (k * 1.5, k * 1.35, k * 1.5)), .012, cut=True); s.use(c, s.surf, 0)
        if brow: s.add(bone, L([s.R(t + .12, u + r * (1.5 - brow), r * .5, r * .55, x=x - r * 1.5), s.R(t + .12, u + r * 1.5, r * .8, r * .7, x=x), s.R(t - .15, u + r * (1.6 + brow * .3), r * .6, r * .6, x=x + r * 1.5)]), .012)
        s.eye(s.hd(t - .02, u, x), k, V3(.28, 0, 0) + s.up * .1 + s.fd, bone, pupil=pupil)

    def skull(s, snout=.35, brow=1., chin=1., wide=1., cheek=1.):
        """Ogre-ish head: heavy brow, wide jaw, short muzzle."""
        s.use(s.c["skin"], s.surf, s.cr * .5, 0); w = wide
        s.add("head", L([s.R(-.65, .75, .55 * w, .55), s.R(-.10, .85, .88 * w, .78, .80), s.R(.45, .75, .78 * w, .55, .62), s.R(.80, .60, .55 * w, .32, .36)]), .03); s.add("head", L([s.R(.55, 1.02, .30, .16 * brow, x=0), s.R(.52, 1.02, .30, .18 * brow, x=.32 * w), s.R(.22, .98, .22, .16, x=.66 * w)]), .025)
        s.add("head", L([s.R(.45, .42, .60 * w, .30), s.R(.80 + snout * .5, .36, .46 * w, .24), s.R(.82 + snout, .34, .28 * w, .16)]), .03); s.add("head", Ball(s.hd(.42, .48, .55 * w), (.26 * s.hr * cheek, .20 * s.hr, .30 * s.hr)), .03)
        s.add("jaw", L([s.R(-.05, .12, .66 * w, .26, .28), s.R(.50, .0, .60 * w * chin, .20, .26 * chin), s.R(.86 + snout * .8, .02, .36 * w * chin, .16, .22 * chin)]), .02)

    def lips(s, t1, w, u=.17, n=5, ln=.16, tusk=0., t0=.35, gap=.03, curve=.0, big=1.):
        s.use(MOUTH, SKIN, 0, 0); g = gap; s.add("head", L([s.R(t0 - .15, u, w * 1.5, g, x=0), s.R(t1 * .7, u, w * 1.5, g * 1.2), s.R(t1 + .4, u + curve, w * 1.4, g * 1.4)]), .006, cut=True); s.use(s.c["skin"], s.surf, 0)
        for k in range(n):
            a = (k + .5) / n * 1.35; x, t = np.sin(a) * w, t0 + (t1 - t0) * np.cos(a); l = ln * (1.25 if k == 1 else .85) * big
            s.spike(s.hd(t, u + .03, x), -s.up, l * .24 * s.hr, l * s.hr, "head", TOOTH, mirror=True); s.spike(s.hd(t - .03, u - .05, x * .95), s.up, l * .22 * s.hr, l * .9 * s.hr, "jaw", TOOTH, mirror=True)
        if tusk: s.spike(s.hd(t1 * .92, u - .08, w * .78), s.up + s.fd * .25 + V3(.25, 0, 0), .10 * s.hr, tusk * s.hr, "jaw", TOOTH, bend=tuple(-V3(.12, 0, 0) * s.hr), sides=7, n=8, mirror=True)
        s.at_mouth = s.hd(t1 + .1, u)

    def nose(s, t, u, w=.2, r=.12):
        s.use(s.c["skin"], s.surf, 0); s.add("head", L([s.R(t - .25, u + .35, .09, .10), s.R(t, u + .06, w, r), s.R(t + .04, u - .02, w * .9, r * .8)]), .02); s.use(NOSE, SKIN); s.add("head", Ball(s.hd(t + .08, u - .03, w * .5), (.05 * s.hr, .05 * s.hr, .08 * s.hr)), .006, cut=True)

    def ears(s, ln=.8, up=.3, back=.4, w=.24, t=-.05, u=.7, x=.78):
        a = s.hd(t, u, x); d = unit(V3(1, 0, 0) + s.up * up - s.fd * back); k = s.hr; f = s.fd
        for m, off, c in ((1, 0, s.c["skin"]), (.68, .05, mix(s.c["belly"], MOUTH, .3))): s.tube([tuple(a - d * .1 * k + f * off * k) + (w * .5 * m * k,), tuple(a + d * ln * .35 * k + f * off * k) + (w * m * k,), tuple(a + d * ln * k * (.98 if m < 1 else 1)) + (.002,)], "head", dark(c, .1), c, SKIN, sides=8, n=8, flat=.3, up=tuple(f), mirror=True)

    def horns(s, t, u, x, ln, r, d=(.5, 1, -.2), bend=(0, 0, 0), ridge=.10, col=None, tip=None):
        c = s.c["detail"] if col is None else col; k = s.hr; a = s.hd(t, u, x); d = unit(d); b = A(bend); s.tube([tuple(a - d * r * .5 * k) + (r * k,), tuple(a + d * ln * .35 * k) + (r * .85 * k,), tuple(a + (d * ln * .75 + b * .45) * k) + (r * .5 * k,), tuple(a + (d * ln + b) * k) + (.002,)], "head", dark(c, .25), light(c, .3) if tip is None else tip, sides=8, n=14, ridge=ridge, mirror=True)

    def tail(s, col=None, end=None):
        n = 4; at = V3(0, s.H - .02, -s.tz * .55); par = "hips"; step = s.ll * .42; pts = [at + V3(0, -.55 * step * (1 - np.exp(-i * .9)) * 1.6, -step * i * .92) for i in range(n + 1)]; s.use(s.c["skin"], s.surf, 0, 0)
        for i in range(n): s.pivot("tail%d" % i, par, pts[i]); par = "tail%d" % i; w = s.lr * lerp(1.0, .28, i / n); w2 = s.lr * lerp(1.0, .28, (i + 1) / n); s.add(par, L([tuple(pts[i]) + (w,) * 3, tuple(pts[i + 1]) + (w2,) * 3]), .03)
        s.tail_pts = pts

    def go(s, h=.0115, tris=8000, wide=0.):
        x = s.W_[0] + s.fi * 1.3 + .06; s.sculpt(h, (-.02, -.03, min(s.tr(1.0, -1.6)[2], -s.lr * 2.5) - (s.ll * 1.75 if "tail3" in s.pivots else 0) - .05), (max(x, s.tx * 1.3) + wide, s.P0[1] + s.hr * 2.6, max(s.P0[2] + s.hr * 2.2, s.W_[2] + s.fi * 2, s.lr * 4) + .06)); s.tris = tris; N, P = s.N, s.P
        if not s.opt.get("flatpaint"): front = s.isin("torso", "hips") * ss(.05, .75, N[:, 2]) * ss(s.tx * .95, s.tx * .45, np.abs(P[:, 0])); s.shade(s.c["belly"], front * .75 * (s.code // 16 == s.surf)); s.shade(dark(s.c["skin"], .35), s.isin("torso", "arm") * ss(.1, .9, -N[:, 2] + N[:, 1] * .4) * .55 * (s.code // 16 == s.surf))
        return s

    # ------------------------------------------------------------------ things worn and carried
    def cloth(s, rows, bones, col, edge=None, torn=.0, mirror=False, folds=0., nk=13):
        """A hanging sheet: rows of (points across); torn eats its lower edge."""
        G = []; R = A(rows)
        for i in np.linspace(0, len(R) - 1, 9):
            j = min(int(i), len(R) - 2); t = i - j; q = spline(R[j] * (1 - t) + R[j + 1] * t, nk); f = i / (len(R) - 1)
            if folds: q = q + np.outer(np.sin(np.linspace(0, 6.28 * 3.5, nk)) * folds * f, [0, 0, 1])
            G.append(q)
        G = A(G)
        if torn: bite = s.rng.uniform(0, 1, nk) * torn * (.4 + .6 * (np.arange(nk) % 2)); G[-1] += (G[-3] - G[-1]) * bite[:, None]; G[-2] += (G[-3] - G[-2]) * bite[:, None] * .4
        s.sheet(G, bones, col, edge=dark(col, .35) if edge is None else edge, mirror=mirror)

    def cape(s, col, to=.25, w=1.15, torn=.7, folds=.03):
        tx, tz, B = s.tx, s.tz, s.tr; top = [B(1.50, -.35 - .5 * np.cos(a), np.sin(a) * tx * w) + V3(0, .02, 0) for a in np.linspace(-1.3, 1.3, 7)]; mid = [B(1.0, -.75 - .5 * np.cos(a), np.sin(a) * tx * w) for a in np.linspace(-1.35, 1.35, 7)]; y = to * s.H; low = [V3(np.sin(a) * tx * w * 1.25, y, B(.3, -1.1)[2] - .10 - .06 * np.cos(a)) for a in np.linspace(-1.35, 1.35, 7)]; hip = [lerp(A(m), A(l), .5) + V3(0, 0, -.02) for m, l in zip(mid, low)]
        s.cloth([top, mid, hip, low], "torso", col, torn=torn, folds=folds, nk=19)

    def skirt(s, col, y=.42, w=1.0, torn=.6, n=5):
        """Strips hung from the belt; the side ones follow the thighs."""
        tx, tz = s.tx, s.tz; yb = s.H + .06 * s.ty; lo = s.H * y
        for sg in (1, -1):
            a = [V3(x * tx * w * .8, yb, sg * tz * .78 * np.sqrt(max(1 - x * x * .6, .1))) for x in (-.55, 0, .55)]; b = [V3(x * tx * w * .85, lo, sg * (tz * .85 + .05)) for x in (-.55, 0, .55)]; s.cloth([a, b], "hips", col, torn=torn, folds=.012)
        a = [V3(tx * w * (.52 + .32 * np.sin(q)), yb, tz * .78 * np.cos(q)) for q in (.2, 1.57, 2.9)]; b = [V3(tx * w * (.62 + .42 * np.sin(q)), lerp(lo, yb, .15), (tz * .86 + .03) * np.cos(q)) for q in (.2, 1.57, 2.9)]; s.cloth([a, b], {"hips": .5, "thigh_*": .5}, dark(col, .12), torn=torn, folds=.012, mirror=True)

    def belt(s, col, r=.022, u=.06, buckle=None):
        c = V3(0, s.H + u * s.ty, 0); ring = [tuple(c + V3(np.sin(a) * s.tx * .86, .0, np.cos(a) * s.tz * .86)) + (r,) for a in np.linspace(0, 6.283, 17)]; s.tube(ring, "hips", col, None, SKIN, sides=6, n=33, flat=2.0, up=(0, 1, 0))
        if buckle is not None: s.ball(c + V3(0, 0, s.tz * .88), (.05, .045, .02), "hips", buckle, METAL)

    def plate(s, c, r, bone, col, basis=None, edge=None, cut=.35, seg=14, rings=7, mirror=True, thick=1.04, rivets=0):
        """A beaten metal shell: a dome opening along -axis y of basis, with a rolled rim."""
        M = np.eye(3) if basis is None else A(basis); r = np.broadcast_to(A(r), 3); P, N, I, C = [], [], [], []; edge = light(col, .22) if edge is None else edge; top = np.arccos(-1 + 2 * cut) if cut else np.pi; top = np.pi * (1 - cut)
        for side, m in ((1, 1.), (-1, .93)):
            b = len(P)
            for j in range(rings + 1):
                for k in range(seg):
                    v, a = top * j / rings, 6.28318 * k / seg; n = V3(np.sin(v) * np.cos(a), np.cos(v), np.sin(v) * np.sin(a)); lip = 1 + .05 * (j == rings); P.append(A(c) + (n * r * m * lip) @ M); N.append(unit((n / r) @ M) * side); C.append((A(edge) if j >= rings - 1 else A(col)) * (1 if side > 0 else .4))
            for j in range(rings):
                for k in range(seg): p, q = b + j * seg + k, b + j * seg + (k + 1) % seg; t = [[p, q, p + seg], [q, q + seg, p + seg]]; I += t if side > 0 else [x[::-1] for x in t]
        s.mesh(P, N, I, bone, col, METAL, cols=C, mirror=mirror)
        for k in range(rivets): a = 6.28318 * (k + .5) / rivets; v = top * .90; n = V3(np.sin(v) * np.cos(a), np.cos(v), np.sin(v) * np.sin(a)); s.ball(A(c) + (n * r * 1.03) @ M, .010, bone, edge, METAL, seg=6, rings=4, mirror=mirror)

    def cuff(s, a, b, ra, rb, bone, col, flare=1.12, edge=None, mirror=True):
        """A greave, vambrace or ring from a to b."""
        edge = light(col, .22) if edge is None else edge; s.tube([tuple(a) + (ra * flare,), tuple(lerp(A(a), A(b), .06)) + (ra * flare,), tuple(lerp(A(a), A(b), .12)) + (ra,), tuple(lerp(A(a), A(b), .55)) + ((ra + rb) * .52,), tuple(lerp(A(a), A(b), .9)) + (rb,), tuple(b) + (rb * flare,)], bone, col, edge, METAL, sides=10, n=11, mirror=mirror)

    def sword(s, ln, w, col, bone="hand_r", grip=.10, notch=.5, haft=(.24, .15, .10), guard=None, curve=0.):
        """Blade held forward from the right fist, edge down."""
        o = s.palm; d = unit(V3(0, -.12, 1)); x = V3(1, 0, 0); u = np.cross(d, x); u = u if u[1] > 0 else -u; n = 15; P, N, I, C = [], [], [], []; g = s.c["detail"] if guard is None else guard
        s.tube([tuple(o - d * grip * 1.3) + (.017,), tuple(o + d * grip) + (.015,)], bone, haft, None, BARK, sides=7, n=5); s.ball(o - d * grip * 1.5, .027, bone, g, METAL, seg=8, rings=5); b0 = o + d * grip
        s.tube([tuple(b0 - u * w * 1.7) + (.012,), tuple(b0 + d * .01) + (.019,), tuple(b0 + u * w * 1.7) + (.012,)], bone, g, None, METAL, sides=6, n=7)
        for i in range(n):
            t = i / (n - 1); ww = w * (1 - .25 * t) * (1 if t < .82 else max((1 - t) / .18, .02)); c = b0 + d * ln * t + u * curve * ln * t * t; bite = notch * w * .35 * (s.rng.random() ** 3); q = [c + u * ww, c + x * .009, c - u * (ww - bite), c - x * .009]
            for j in range(4): a, e = q[j], q[(j + 1) % 4]; nn = unit(np.cross(e - a, d)); nn = nn if nn @ ((a + e) / 2 - c) > 0 else -nn; P += [a, e]; N += [nn, nn]; ed = lambda v: light(col, .35) if abs((v - c) @ u) > ww * .6 else A(col) * .72; C += [ed(a), ed(e)]
        for i in range(n - 1):
            for j in range(4): a = i * 8 + j * 2; I += [[a, a + 1, a + 8], [a + 1, a + 9, a + 8]]
        I = np.array(I); fn = np.cross(A(P)[I[:, 1]] - A(P)[I[:, 0]], A(P)[I[:, 2]] - A(P)[I[:, 0]]); I[np.einsum('ij,ij->i', fn, A(N)[I[:, 0]]) < 0] = I[np.einsum('ij,ij->i', fn, A(N)[I[:, 0]]) < 0][:, ::-1]; s.mesh(P, N, I, bone, col, METAL, cols=np.clip(C, 0, 1))

    def rocks(s, n, where, r=(.05, .12), col=None, push=.2, moss=None):
        w = np.clip(where(s.P, s.N, s.dom), 0, 1); col = s.c["detail"] if col is None else col
        for i in s.rng.choice(len(w), n, p=w / w.sum()):
            q = s.rng.uniform(*r); nn = s.N[i]; x = unit(np.cross(nn, s.rng.normal(size=3))); y = np.cross(nn, x); cc = A(col) * s.rng.uniform(.8, 1.2); P, N, I, C = [], [], [], []; m = s.rng.integers(5, 8); base = [(x * np.cos(6.28 * k / m) + y * np.sin(6.28 * k / m)) * q * s.rng.uniform(.8, 1.15) for k in range(m)]; c = s.P[i] + nn * q * push; top = [b * s.rng.uniform(.45, .7) + nn * q * s.rng.uniform(.45, .8) for b in base]; tp = nn * q * .72
            def face(v): 
                nr = unit(np.cross(v[1] - v[0], v[2] - v[0])); nr = nr if nr @ (sum(v) / len(v)) > 0 else -nr; b = len(P); P.extend(c + z for z in v); N.extend([nr] * len(v)); k = s.rng.uniform(.88, 1.1); g = (moss is not None) * max(nr[1], 0) * .8; C.extend([np.clip(mix(cc * k, moss if moss is not None else cc, g), 0, 1)] * len(v)); I.extend([b, b + j, b + j + 1] for j in range(1, len(v) - 1))
            for k in range(m): k2 = (k + 1) % m; face([base[k] - nn * q * .5, base[k2] - nn * q * .5, top[k2], top[k]]); face([top[k], top[k2], tp])
            s.mesh(P, N, I, s.dom[i], col, STONE, cols=C)

    def pick(s, n, where):
        w = np.clip(where(s.P, s.N, s.dom), 0, 1); return s.rng.choice(len(w), n, p=w / w.sum())


body = lambda *k: (lambda s: s.isin(*k))
back = lambda N: ss(.0, .7, -N[:, 2] + N[:, 1] * .5)


# ---------------------------------------------------------------- the fur and hide brutes
def rimeclaw(d):
    s = Man("rimeclaw", d, surf=FUR, claws=1.6, fore=.5, out=.26, nod=-.05); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; hide = mix(b, (.30, .34, .46), .45); s.trunk(chest=1.08, waist=.86, belly=.05, neck=1.2); s.arms(1.12, low=mix(c, b, .4), forearm=1.15); s.hands(3, claw=k, low=hide, kind=SKIN, ln=.9); s.shanks(1.1, low=mix(c, b, .5), toes=3, claw=k, foot=1.05)
    s.skull(snout=.30, brow=1.3, chin=1.12, wide=1.0); s.use(hide, SKIN); s.add("head", L([s.R(.62, .72, .52, .22), s.R(.86, .52, .46, .20), s.R(1.14, .38, .28, .14)]), .02); s.nose(1.06, .52, .20, .10); s.look(.66, .84, .33, .105, 1.0); s.lips(1.06, .42, .19, 5, .17, tusk=.55); s.horns(-.05, 1.30, .56, 1.45, .27, (1., .10, -.25), (.15, .55, .75), ridge=.16, tip=(.42, .37, .31)); s.go(.0125, 7500); P0 = s.P0
    s.shade(dark(hide, .1), s.isin("head", "jaw") * ss(.35, .75, s.N[:, 2]) * .9); s.shade(hide, s.isin("torso") * ss(.55, .95, s.N[:, 2]) * ss(s.tx * .6, s.tx * .3, np.abs(s.P[:, 0])) * .55)
    r = s.rng; ice = V3(.70, .80, .86); s.mottle((.40, .37, .33), 3., .46, .64, .7, 1 - s.isin("head", "jaw", "hand", "foot")); fur = lambda P, N, bb: s.isin("torso", "hips", "arm", "elbow", "thigh", "knee") * (1 - .85 * s.isin("torso") * ss(.5, .9, N[:, 2]) * (np.abs(P[:, 0]) < s.tx * .42))
    down = lambda p, n: (0, -1, -.12); s.tufts(900, fur, .30, .019, None, light(c, .16), lift=.22, flow=down, jitter=.2, seg=3); s.tufts(230, lambda P, N, bb: s.isin("elbow", "knee") * 1. + s.isin("arm") * .5, .32, .019, (.36, .33, .29), (.58, .55, .50), lift=.15, flow=down, jitter=.2, seg=3)          # felted, darker where it drags
    s.tufts(300, lambda P, N, bb: s.isin("torso", "arm") * ss(s.tr(1.05)[1], s.tr(1.5)[1], P[:, 1]) * (.3 + back(N)), .38, .021, None, light(c, .28), lift=.55, flow=lambda p, n: (n[0] * .4, -.75, -.6), seg=3); s.tufts(70, lambda P, N, bb: s.isin("head") * (P[:, 2] < P0[2] + .06) * 1., .20, .022, None, light(c, .2), lift=.4, flow=lambda p, n: (p[0], -.8, -.4))
    s.tufts(120, lambda P, N, bb: s.isin("jaw") * ss(.3, -.5, N[:, 1]), .40, .026, (.48, .45, .41), light(c, .3), lift=.12, flow=lambda p, n: (0, -1, .12), jitter=.18, seg=3)
    for i in range(13): a_ = r.uniform(-1.2, 1.2); p = s.hd(.75 * np.cos(a_), -.75 - .5 * r.random(), .62 * np.sin(a_)); s.spike(p, (0, -1, 0), r.uniform(.012, .020), r.uniform(.10, .24), "jaw", ice, (.94, .96, .98), surf="crystal", sides=5)      # what it drank froze in its beard
    for i in s.pick(16, lambda P, N, bb: s.isin("elbow", "arm") * ss(.0, -.6, N[:, 1])): s.spike(s.P[i] - V3(0, .10, 0), (0, -1, 0), r.uniform(.010, .018), r.uniform(.10, .20), s.dom[i], ice, (.94, .96, .98), surf="crystal", sides=5)
    s.frost((.86, .87, .88), .7, s.isin("torso", "arm", "head"), .55)
    return s


def rimehide_troll(d):
    s = Man("rimehide_troll", d, surf=SKIN, claws=1.5, fore=.55, out=.24, nod=-.22, lean=1.15); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; s.trunk(chest=1.05, waist=.78, belly=.12, neck=1.05); s.arms(1.12, low=dark(c, .2), forearm=1.2); s.hands(4, claw=light(k, .3), low=dark(c, .22)); s.shanks(1.08, low=dark(c, .2), toes=3, claw=light(k, .3), foot=1.15)
    s.skull(snout=.45, brow=1.2, chin=1.25, wide=.95); s.add("head", L([s.R(.75, .78, .14, .16), s.R(1.10, .62, .17, .15), s.R(1.42, .36, .19, .16), s.R(1.46, .22, .13, .10)]), .025); s.look(.70, .80, .36, .10, 1.2); s.lips(1.15, .42, .15, 5, .18, tusk=.7); s.ears(1.2, .15, .5, .26); s.horns(.05, 1.35, .42, .9, .15, (.45, .8, -.3), (.1, .1, -.35)); s.go(.0122, 8000); s.use(c); r = s.rng; P, N = s.P, s.N; moss, ice = V3(.27, .30, .19), k
    s.mottle((.21, .245, .25), 3.4, .46, .62, .75); s.mottle((.47, .42, .36), 6., .56, .68, .55, 1., 3); s.shade((.44, .27, .25), s.isin("head") * ss(.9, 1.5, (P - s.P0) @ s.fd / s.hr) * .55); s.shade((.24, .20, .19), s.isin("hand", "foot") * .5)
    warts = lambda P, N, bb: s.isin("torso", "arm", "elbow", "head", "thigh") * back(N); s.tufts(230, warts, .022, .026, dark(c, .2), (.50, .50, .42), lift=2.5, kind=SKIN, sides=5, seg=3, curl=0)
    s.tufts(330, lambda P, N, bb: (s.isin("head") * (N[:, 1] > .1) * (P[:, 2] < s.P0[2] - .01) + s.isin("torso") * (np.abs(P[:, 0]) < .20) * back(N) + s.isin("torso", "arm") * ss(.65, .95, N[:, 1])), .32, .022, dark(moss, .25), (.62, .66, .58), lift=.32, flow=lambda p, n: (n[0] * .2, -.9, -.5), jitter=.28, seg=4)          # a mane of moss, stiff with frost
    s.shade((.22, .25, .16), s.isin("torso", "arm") * ss(.55, .95, N[:, 1]) * .8); s.frost((.78, .82, .82), .55, s.isin("torso", "arm", "head"), .7)
    for i in s.pick(9, lambda P, N, bb: s.isin("torso", "arm") * back(N) * (P[:, 1] > s.tr(1.1)[1])):                      # ice where the rock-cold sweat sits longest, a few big ones
        for q in range(3): s.crystal(P[i] + r.normal(size=3) * .02, N[i] + V3(0, .5, -.2) + r.normal(size=3) * .3, .022 / (q * .4 + 1), r.uniform(.10, .19) / (q * .3 + 1), s.dom[i], mix(ice, (.42, .52, .58), .4))
    s.belt((.36, .30, .21), .024); hide = (.27, .20, .15); s.skirt(hide, .52, 1.02, .9); s.tufts(110, lambda P, N, bb: s.isin("hips") * 1., .20, .020, dark(hide, .3), (.44, .36, .28), lift=.2, flow=lambda p, n: (0, -1, 0), seg=4)
    for i in range(9):                                                        # and what is left of supper, on a string
        a = -1.25 + 2.5 * i / 8; p = V3(np.sin(a) * s.tx * .93, s.H + .02, np.cos(a) * s.tz * .98); l = r.uniform(.10, .19); q = p + V3(r.normal() * .02, -l - .03, .03); s.tube([tuple(p) + (.006,), tuple(p + V3(0, -.05, .02)) + (.005,)], "hips", (.30, .24, .17), None, SKIN, sides=4, n=3); s.tube([tuple(p + V3(0, -.045, .02)) + (.022,), tuple(lerp(p, q, .4)) + (.012,), tuple(lerp(p, q, .8)) + (.012,), tuple(q) + (.023,)], "hips", dark(BONE, .3), dark(BONE, .1), SKIN, sides=6, n=8); s.ball(q + V3(.012, 0, 0), .016, "hips", dark(BONE, .15), SKIN, seg=7, rings=5)
    s.ball(V3(-.02, s.H - .10, s.tz * 1.02), (.060, .066, .062), "hips", dark(BONE, .1), SKIN, seg=10, rings=8); [s.ball(V3(-.02 + x, s.H - .095, s.tz * 1.02 + .052), (.017, .019, .014), "hips", (.05, .04, .04), SKIN, seg=7, rings=5) for x in (-.024, .024)]
    return s


def cinder_imp(d):
    s = Man("cinder_imp", d, surf=SKIN, claws=1.4, fore=.6, out=.32, nod=-.05, cracks=.55); c, k, g = s.c["skin"], s.c["detail"], s.c["glow"]; s.trunk(chest=.98, waist=.68, belly=.22, neck=.62); s.arms(.95, low=dark(c, .3)); s.hands(3, claw=(.09, .07, .07), low=dark(c, .3), ln=1.15); s.shanks(1.05, low=dark(c, .3), toes=2, claw=(.09, .07, .07), foot=1.35)
    s.skull(snout=.22, brow=1.1, chin=.92, wide=1.02); s.add("head", L([s.R(.85, .62, .08, .10), s.R(1.18, .52, .10, .08), s.R(1.36, .40, .05, .05)]), .02); s.look(.74, .76, .36, .16, .9); s.lips(1.02, .50, .16, 7, .15, curve=.02); s.ears(1.35, .55, .35, .27); s.horns(.02, 1.38, .42, 1.25, .16, (.35, 1, -.1), (.35, .2, .45), col=(.16, .12, .12), tip=(.85, .35, .12)); s.tail(); s.go(.0085, 6500); e = s.tail_pts[-1]; r = s.rng; P, N = s.P, s.N; ash = V3(.40, .37, .36)
    s.heat(np.clip(s.isin("torso") * ss(.45, .9, N[:, 2]) * ss(s.tr(.9)[1], s.tr(1.5)[1], P[:, 1]) * 1.5 + s.isin("hand") * ss(.1, -.6, N[:, 2]) * 1.5, 0, 1)); s.mottle(ash, 9., .56, .66, .55, s.isin("torso", "arm", "elbow", "thigh", "knee", "head") * ss(-.3, .5, N[:, 1])); s.mottle((.17, .09, .07), 5., .5, .64, .6, 1., 4)
    s.shade((.95, .42, .12), s.isin("hand") * ss(.5, .1, s.open) * .6); s.shade((.30, .10, .05), s.isin("head") * ss(.25, .05, s.open) * .7); s.frost(ash, .5, s.isin("head", "torso", "arm"), .75)
    for i in range(9): a = r.normal(size=3) * .5 + V3(0, .5, -1); s.spike(e + r.normal(size=3) * .008, a, .012, r.uniform(.05, .11), "tail3", (1, 1, 1), surf="glow", bend=(0, .04, 0))
    s.tufts(60, lambda P, N, bb: s.isin("head") * (N[:, 1] > .45) * (P[:, 2] < s.P0[2] + .06) * (np.abs(P[:, 0]) < .10), .15, .013, (.05, .04, .04), (.62, .22, .06), lift=1.1, flow=lambda p, n: (0, .8, -.7), kind=SKIN, seg=4)      # singed hair, still smoking
    o = s.palm; d = unit(V3(.05, .55, .85)); s.tube([tuple(o - d * .13) + (.013,), tuple(o + d * .12) + (.015,), tuple(o + d * .27) + (.021,)], "hand_r", (.30, .20, .13), (.07, .055, .05), BARK, sides=6, n=6)          # and it brought its own torch
    s.wrap(o + d * .20, o + d * .29, .020, .026, "hand_r", (.16, .12, .10), 3); s.ball(o + d * .30, (.030, .036, .030), "hand_r", (1, 1, 1), surf="glow", seg=8, rings=6); [s.spike(o + d * .30 + r.normal(size=3) * .012, V3(r.normal() * .25, 1, -.2 + r.normal() * .25), .020, r.uniform(.07, .15), "hand_r", (1, 1, 1), surf="glow", bend=(0, 0, -.03)) for _ in range(5)]
    q = s.tr(1.05, -1.25)                                                     # kindling for later, tied on its back
    for i in range(11): a = r.uniform(0, 6.28); w = r.uniform(0, .055); p = q + V3(0, np.sin(a) * w, np.cos(a) * w * .7 - .02); l = r.uniform(.16, .26); s.tube([tuple(p + V3(-l, r.normal() * .02 - .03, 0)) + (.010,), tuple(p + V3(l, r.normal() * .02 + .03, 0)) + (.008,)], "torso", mix((.34, .24, .16), (.52, .42, .30), r.random()), None, BARK, sides=5, n=3)
    for x in (-.09, .09): s.tube([tuple(q + V3(x, np.sin(a) * .07, np.cos(a) * .055 - .02)) + (.008,) for a in np.linspace(0, 6.283, 9)], "torso", (.42, .32, .20), None, SKIN, sides=4, n=12)
    for sg in (-1, 1): s.tube([tuple(q + V3(sg * .09, .06, .0)) + (.010,), tuple(s.tr(1.50, -.1, sg * .13)) + (.010,), tuple(s.tr(1.2, .95, sg * .15)) + (.010,), tuple(s.tr(.8, .3, sg * .27)) + (.010,), tuple(q + V3(sg * .09, -.05, .0)) + (.010,)], "torso", (.30, .20, .13), None, SKIN, sides=5, n=18, flat=.6)
    return s


def thornkin(d):
    """The hedge's own child: sticks tied in a bundle, a hedgehog's face looking out from under an acorn cup."""
    s = Man("thornkin", d, surf=BARK, claws=1.6, fore=.6, out=.34, nod=-.12, smooth=True, flatpaint=True); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; s.trunk(chest=.90, waist=.62, belly=.05, neck=.55); s.arms(.8, low=dark(c, .2), forearm=1.1); s.hands(3, claw=(.55, .45, .30), low=dark(c, .2), ln=1.45); s.shanks(.8, low=dark(c, .2), toes=3, claw=(.36, .27, .17), foot=1.4); hr = s.hr
    fur = V3(.52, .41, .29); s.use(fur, FUR); s.add("head", L([s.R(-.55, .75, .80, .72), s.R(.05, .78, 1.02, .88, .78), s.R(.55, .62, .78, .58, .52), s.R(1.05, .44, .42, .30, .28), s.R(1.52, .42, .22, .17)]), .03); s.add("jaw", L([s.R(.0, .10, .60, .20, .24), s.R(.6, .06, .42, .14, .17), s.R(1.15, .16, .18, .08, .10)]), .02)
    s.use(NOSE, CHITIN); s.add("head", Ball(s.hd(1.66, .50), (.15 * hr, .13 * hr, .13 * hr)), .008); s.use(MOUTH, SKIN); s.add("head", L([s.R(.35, .24, .8, .02), s.R(1.6, .27, .5, .03)]), .006, cut=True); s.use(fur, FUR); s.at_mouth = s.hd(1.5, .3)
    s.go(.0075, 7000); P, N = s.P, s.N; r = s.rng; face = s.isin("head", "jaw"); s.shade((.74, .64, .50), face * ss(.35, .95, (P - s.P0) @ s.fd / hr) * .7); s.shade((.24, .17, .12), face * np.exp(-((np.abs(P[:, 0]) / hr - .46) / .20) ** 2) * ss(.35, .6, (P - s.P0) @ s.up / hr) * .8)
    s.eye(s.hd(.80, .80, .47), .155 * hr, V3(.5, 0, 0) + s.up * .15 + s.fd, pupil=None); s.ball(s.hd(.92, .87, .52), .045 * hr, "head", (.98, .94, .90), HORN, seg=6, rings=4, mirror=True)          # two wet berries
    s.shade((.10, .07, .05), ss(.62, .40, np.linalg.norm((np.abs(P * [1, 0, 0]) + P * [0, 1, 1]) - s.hd(.72, .78, .46), axis=1) / hr * 2.6) * face)
    def sticks(bone, a, e, R, n, w=.013, mirror=True):
        a, e = A(a), A(e); dd = unit(e - a); x = unit(np.cross(dd, [.1, .2, 1])); y = np.cross(dd, x)
        for i in range(n):
            g = 6.283 * (i + r.random() * .6) / n; o = (x * np.cos(g) + y * np.sin(g)) * R; tw = (x * np.cos(g + .8) + y * np.sin(g + .8)) * R; u0, u1 = r.uniform(-.10, .06), r.uniform(.94, 1.16); cc = mix((.24, .17, .12), (.46, .36, .24), r.random() ** 1.5); ww = w * r.uniform(.7, 1.35); s.tube([tuple(a + (e - a) * u0 + o) + (ww,), tuple(lerp(a, e, .5) + lerp(o, tw, .5) * 1.08) + (ww * .95,), tuple(a + (e - a) * u1 + tw) + (ww * .7,)], bone, dark(cc, .15), cc, BARK, sides=5, n=5, mirror=mirror)
    sticks("torso", s.tr(-.05), s.tr(1.45), s.tx * .80, 19, .019, False); sticks("arm_*", s.S, s.E, s.ar * 1.0, 6, .012); sticks("elbow_*", s.E, s.W_, s.ar * 1.05, 6, .012); sticks("thigh_*", s.T, s.K, s.lr * 1.05, 6, .013); sticks("knee_*", s.K, s.A, s.lr * .95, 6, .012)
    cord = V3(.50, .42, .27)
    for u, w in ((.30, .82), (.95, .92)): s.wrap(s.tr(u - .05), s.tr(u + .07), s.tx * w * 1.06, s.tx * w * 1.08, "torso", cord, 3, .020)
    for a, e, bn, q in ((s.S, s.E, "arm_*", s.ar), (s.E, s.W_, "elbow_*", s.ar), (s.T, s.K, "thigh_*", s.lr), (s.K, s.A, "knee_*", s.lr)): s.wrap(lerp(a, e, .45), lerp(a, e, .62), q * 1.22, q * 1.22, bn, cord, 2, .013, mirror=True)
    s.tufts(330, lambda P, N, bb: s.isin("head") * ss(.35, -.05, (P - s.P0) @ s.fd / hr) * ss(-.4, .1, N[:, 1] - N[:, 2]) + s.isin("torso") * ss(.1, .7, -N[:, 2]) * ss(s.tr(.5)[1], s.tr(1.1)[1], P[:, 1]), .19, .0065, (.13, .10, .085), (.78, .68, .50), lift=1.1, flow=lambda p, n: (p[0] * 2, -.1, -1), jitter=.35, curl=.05, kind=HORN, sides=4)      # quills
    top = s.hd(-.12, 1.44); ax = unit(s.up + s.fd * .10 + V3(.16, 0, 0)); fx = unit(np.cross(ax, [0, 0, 1])); fz = np.cross(fx, ax); cup, G = V3(.42, .30, .18), []
    for y, R in ((-.34, .92), (-.24, 1.02), (-.02, .98), (.20, .80), (.36, .52), (.44, .20)): G.append([top + ax * y * hr + (fx * np.cos(a) + fz * np.sin(a)) * R * hr * (1 + .035 * np.sin(a * 9 + y * 20)) for a in np.linspace(0, 6.2832, 19)])
    s.shell(G[::-1], "head", cup, BARK, edge=dark(cup, .35), C=np.clip(np.array([cup * (.72 + .45 * ((i + j) % 2)) for i in range(6) for j in range(19)]), 0, 1), thick=.02); s.tube([tuple(top + ax * .40 * hr) + (.014,), tuple(top + ax * .75 * hr + fx * .06 * hr) + (.010,), tuple(top + ax * 1.0 * hr + fx * .28 * hr) + (.012,)], "head", (.30, .21, .13), None, BARK, sides=6, n=7)
    for i in range(3): a = 2.2 + i * .55; s.leaf(top + (fx * np.cos(a) + fz * np.sin(a)) * .9 * hr, fx * np.cos(a) + fz * np.sin(a) + V3(0, .25, 0), (0, 1, .1), .14, .075, "head", mix((.46, .30, .12), (.30, .34, .13), i / 2))
    for i in range(44): j = s.spot(s.isin("torso", "arm", "hips") * (.25 + back(N))); s.leaf(P[j] + N[j] * .03, N[j] * .5 + V3(r.normal() * .4, -.8, r.normal() * .3), N[j], r.uniform(.07, .11), .046, s.dom[j], mix(k, (.50, .28, .11), r.random() ** 1.6))
    for i in range(8): j = s.spot(s.isin("torso", "arm") * 1.); s.ball(P[j] + N[j] * .045, (.017, .020, .017), s.dom[j], (.50, .09, .08), SLIME, seg=7, rings=5)
    for i in s.pick(26, lambda P, N, bb: s.isin("elbow", "arm", "knee", "thigh") * 1.): s.spike(P[i] + N[i] * .02, N[i] + V3(0, .2, 0), .010, r.uniform(.045, .085), s.dom[i], (.30, .20, .14), (.66, .52, .32), sides=4, n=3)
    return s


def sandscale_raider(d):
    s = Man("sandscale_raider", d, surf=SCALE, claws=1.1, fore=.6, out=.26, nod=-.08); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; s.trunk(chest=1.02, waist=.72, neck=.72); s.arms(1.08, low=dark(c, .15)); s.hands(3, claw=(.18, .13, .10), low=dark(c, .2), grip=True); s.shanks(1.1, low=dark(c, .2), toes=3, claw=(.18, .13, .10), foot=1.25)
    s.use(c, SCALE); s.add("head", L([s.R(-.70, .80, .55, .50), s.R(-.10, .85, .84, .72, .66), s.R(.55, .68, .66, .46, .42), s.R(1.15, .48, .46, .30, .26), s.R(1.72, .36, .30, .20, .16)]), .025); s.add("jaw", L([s.R(-.1, .14, .60, .22, .24), s.R(.7, .02, .44, .14, .18), s.R(1.60, .08, .24, .10, .13)]), .015); s.use(NOSE, SKIN); s.add("head", Ball(s.hd(1.72, .48, .15), (.05 * s.hr,) * 3), .005, cut=True)
    s.look(.52, .92, .52, .14, 1.0); s.lips(1.66, .36, .19, 8, .13, t0=.3); s.horns(-.3, 1.3, .45, 1.1, .16, (.35, .5, -1), (0, .35, -.2)); s.tail(); s.go(.0095, 7500); r = s.rng; P, N = s.P, s.N; on = s.isin("torso", "head", "tail", "arm", "thigh", "elbow", "knee"); st = np.sin(P[:, 1] * 30 + 2.2 * np.sin(P[:, 0] * 11) + (s.noise(7.) - .5) * 3); s.shade(k, on * ss(.25, .6, st) * (.25 + .75 * back(N)) * .85); s.shade((.62, .30, .16), on * ss(.18, .0, np.abs(st - .18)) * back(N) * .6); s.shade((.60, .52, .34), s.isin("head", "jaw") * ss(.1, -.6, N[:, 1]) * .8); w, lin = s.c["cape"], V3(.60, .52, .39)
    for i in range(12): t = i / 11; p = s.tr(1.7 - 1.6 * t, -.95 - .1 * np.sin(t * 3)); s.spike(p, V3(0, .5, -1), .018, .09 * (1 - .4 * t), "torso" if t < .95 else "hips", k, light(k, .4))
    for i in range(8): p = lerp(s.tail_pts[i // 2], s.tail_pts[i // 2 + 1], (i % 2) / 2); s.spike(p + V3(0, s.lr * (.9 - .08 * i), 0), V3(0, 1, -.8), .013, .06 - .004 * i, "tail%d" % (i // 2), k, light(k, .4))
    for i in range(4): a = -.5 + i * .28; s.spike(s.hd(-.35, .95 - .3 * i, .82), V3(1, .3 - .3 * i, -.9), .10 * s.hr, .6 * s.hr, "head", k, light(k, .4), mirror=True)
    for i in range(3): s.tube([tuple(s.tr(1.50 + .07 * i, .55 * np.cos(a) - .1, np.sin(a) * s.tx * (.92 - .13 * i)) + V3(0, .04 * np.cos(a + i) + .01 * np.sin(a * 3 + i), 0)) + (.036,) for a in np.linspace(0, 6.283, 13)], "torso", mix(w, lin, .15 * i), dark(w, .2), SKIN, sides=7, n=26, ridge=.05)          # a scarf wound three times
    B = s.tr; top, low = [], []                                               # the mantle: woven, with a border of the clan's teeth
    nk, nr = 21, 13; G, C = [], []; pal = [w, V3(.66, .47, .22), V3(.13, .20, .22), V3(.70, .60, .44)]
    for j in range(nr):
        v = j / (nr - 1)
        for i in range(nk):
            u = i / (nk - 1); a = np.pi + (u - .5) * 3.0; q = B(1.50 - 1.35 * min(v * 1.25, 1), np.cos(a) * (.95 + .35 * v), np.sin(a) * s.tx * (1.12 + .10 * v)); q = q + V3(0, -.34 * max(v - .72, 0) / .28, -.05 * v + .025 * np.sin(u * 22) * v); G.append(q)
            x, y = i % 4, j; cc = w * (.85 + .25 * (i % 2)); cc = pal[1] if y in (2, 9) else cc; cc = pal[2] if y in (3, 8) else cc; cc = pal[3] if y in (5, 6) and (i + y) % 3 == 0 else cc; cc = pal[1] if y == 11 and i % 2 else cc; C.append(cc)
    G = A(G).reshape(nr, nk, 3); G[-1] += (G[-3] - G[-1]) * (r.random(nk) * .6)[:, None]; s.sheet(G, "torso", w, cols=np.clip(A(C), 0, 1)); s.belt((.26, .16, .10), .022, buckle=(.52, .42, .24)); s.skirt(mix(lin, (.4, .3, .2), .4), .45, 1.05, .7); s.skirt(dark(w, .1), .62, 1.10, .9)
    s.tube([tuple(s.tr(1.45, .2, -.75 * s.tx)) + (.016,), tuple(s.tr(1.0, 1.02, -.15 * s.tx)) + (.016,), tuple(s.tr(.25, .86, .62 * s.tx)) + (.016,)], "torso", (.30, .19, .12), None, SKIN, sides=6, n=12, flat=1.8, up=(0, .3, 1))
    for i in range(4): u_ = .3 + .17 * i; p = lerp(s.tr(1.0, 1.10, -.15 * s.tx), s.tr(.25, .94, .62 * s.tx), u_); s.spike(p, (0, -1, .1), .012, .055, "torso", TOOTH, light(TOOTH, .2), sides=5, n=4)
    rst = lambda q: mix(s.c["blade"], (.42, .24, .14), q); o = s.S + V3(.02, .02, 0)
    s.plate(o * MIR, (s.ar * 2.3, s.ar * 1.25, s.ar * 2.3), "arm_l", rst(.2), turn(roll=.55), cut=.55, mirror=False, seg=16, rivets=9); s.ball(o * MIR + V3(-.05, s.ar * 1.2, 0), (.030, .022, .030), "arm_l", rst(.0), METAL, seg=9, rings=5)      # somebody's shield boss on one shoulder
    for i in range(3): s.box(o + V3(.015 + .030 * i, .062 - .040 * i, .0), (.055, .010, .085 - .006 * i), "arm_r", rst(.3 + .2 * i), METAL, turn(roll=-.55 - .22 * i), chip=.18)      # roof slates and a hinge on the other
    s.wrap(lerp(s.E, s.W_, .20), lerp(s.E, s.W_, .98), s.ar * 1.16, s.ar * .90, "elbow_*", lin, 6, mirror=True, loose=.004); s.wrap(lerp(s.K, s.A, .30), lerp(s.K, s.A, 1.0), s.lr * 1.08, s.lr * .82, "knee_*", dark(lin, .15), 6, mirror=True, loose=.004); s.sword(.62, .045, s.c["blade"], guard=k, curve=.14); return s


def fen_witch(d):
    s = Man("fen_witch", d, surf=SKIN, claws=2.0, fore=.75, out=.34, nod=-.12, lean=1.2); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; w = s.c["cape"]; s.trunk(chest=.9, waist=.66, gaunt=True, neck=.52); s.arms(.92, low=dark(c, .2)); s.hands(4, claw=(.14, .13, .09), low=dark(c, .25), ln=1.35); s.shanks(.95, low=dark(c, .2), toes=3, claw=(.14, .13, .09), foot=1.5)
    s.skull(snout=.22, brow=1.1, chin=.86, wide=.86, cheek=1.2); s.add("head", L([s.R(.72, .80, .10, .14), s.R(1.18, .74, .13, .14), s.R(1.52, .50, .11, .13), s.R(1.56, .26, .07, .08)]), .02); s.look(.66, .80, .33, .13, 1.1, pupil=None); s.lips(.98, .38, .15, 4, .14); s.ears(1.1, .1, .5, .22); s.go(.0085, 6500); r = s.rng
    s.tufts(60, lambda P, N, bb: s.isin("torso", "arm", "head"), .015, .013, dark(c, .2), light(c, .1), lift=2.5, kind=SKIN, sides=5, curl=0)
    for i in range(95):                                                                         # wet hair with weed in it
        a = r.uniform(.6, 5.68); o = s.hd(-.05 + .62 * np.cos(a), 1.05 + r.uniform(0, .4), .72 * np.sin(a)); l = r.uniform(.24, .55); f = V3(np.sin(a) * .06, 0, np.cos(a) * .06); cc = mix((.16, .17, .12), (.34, .40, .20), r.random()); s.tube([tuple(o - f * .5) + (.013,), tuple(o + f + V3(0, -.10, 0)) + (.014,), tuple(o + f * 1.3 + V3(r.normal() * .03, -l, r.normal() * .02 - .02)) + (.002,)], {"head": .55, "torso": .45}, dark(cc, .3), cc, FUR, sides=4, n=6, surf="hair")
    s.horns(-.1, 1.35, .42, 1.7, .13, (.55, .9, -.2), (.5, .5, .35), col=(.30, .25, .18)); X = lambda a, y, w_, z: V3(np.sin(a) * w_, y, np.cos(a) * z)
    P, N = s.P, s.N; s.mottle((.20, .24, .17), 5., .48, .64, .7); s.shade((.46, .33, .27), s.isin("head") * ss(.9, 1.6, (P - s.P0) @ s.fd / s.hr) * .5); s.shade((.13, .14, .10), s.isin("hand", "foot") * .65)
    pal = [V3(.17, .18, .12), V3(.26, .24, .15), V3(.13, .15, .135), V3(.33, .29, .18), V3(.22, .145, .11)]
    for lay, (u_, R_, l0, l1, n_, bn) in enumerate(((None, 1.00, .50, .60, 17, "hips"), (None, 1.14, .34, .46, 15, "hips"), (.75, 1.16, .42, .58, 13, "torso"), (1.15, 1.24, .34, .50, 13, "torso"), (1.48, 1.16, .24, .40, 13, "torso"))):      # five skirts, each older than the one over it
        for i in range(n_):
            a = 6.283 * (i + .5 * (lay % 2)) / n_ + r.normal() * .05; o = V3(np.sin(a) * s.tx * R_, s.H + .05, np.cos(a) * s.tz * R_) if u_ is None else s.tr(u_, np.cos(a) * R_, np.sin(a) * s.tx * R_)
            if u_ is not None and lay < 4 and abs(np.sin(a)) > .93: continue
            s.rag(o, V3(np.cos(a), 0, -np.sin(a)), V3(np.sin(a) * .22, -1, np.cos(a) * .22 - (.10 if u_ is not None and np.cos(a) < 0 else 0)), r.uniform(.11, .17), r.uniform(l0, l1), bn, pal[r.integers(0, 5)] * r.uniform(.8, 1.15), torn=.9, nk=5, curl=.022)
    s.tufts(130, lambda P, N, bb: s.isin("torso") * ss(s.tr(1.0)[1], s.tr(1.4)[1], P[:, 1]) * (.3 + back(N)), .30, .010, (.24, .24, .13), (.46, .43, .26), lift=.35, flow=lambda p, n: (n[0] * .4, -1, n[2] * .4), kind=SKIN, seg=4)      # a cape of cut reed
    net = V3(.44, .39, .28)
    for i in range(9):                                                        # a fishing net over one shoulder
        a = -.2 + i * .30; s.tube([tuple(s.tr(1.52 - .62 * u, np.cos(a + u * .5) * (1.22 + .12 * u), np.sin(a + u * .5) * s.tx * (1.16 + .22 * u))) + (.0055,) for u in np.linspace(0, 1, 5)], "torso", net, dark(net, .3), SKIN, sides=3, n=8); s.tube([tuple(s.tr(1.52 - .62 * u, np.cos(a - u * .5) * (1.22 + .12 * u), np.sin(a - u * .5) * s.tx * (1.16 + .22 * u))) + (.0055,) for u in np.linspace(0, 1, 5)], "torso", net, dark(net, .3), SKIN, sides=3, n=8)
    for i in range(7): a = -1.1 + 2.2 * i / 6; p = s.tr(1.40 - .16 * np.cos(a), .98 + .3 * np.cos(a), np.sin(a) * s.tx * .75); l = r.uniform(.05, .10); s.tube([tuple(p) + (.012,), tuple(p + V3(0, -l * .5, .008)) + (.007,), tuple(p + V3(0, -l, .012)) + (.012,)], "torso", dark(BONE, .2), BONE, SKIN, sides=5, n=6)
    # a stick as crooked as she is, and a jar of marsh light to see by
    o = s.palm; q = [o + V3(.02, -.62, -.10), o + V3(-.02, -.25, .02), o, o + V3(.03, .34, .03), o + V3(-.03, .62, .0), o + V3(.02, .84, .08), o + V3(.0, .90, .22), o + V3(.0, .80, .30)]; wood = V3(.27, .21, .15); s.tube([tuple(v) + (w_,) for v, w_ in zip(q, (.016, .019, .020, .022, .020, .021, .016, .010))], "hand_r", dark(wood, .2), wood, BARK, sides=7, n=26, ridge=.10)
    j = o + V3(0, .52, .30); s.tube([tuple(o + V3(0, .80, .30)) + (.004,), tuple(j + V3(0, .10, 0)) + (.004,)], "hand_r", net, None, SKIN, sides=4, n=3); s.ball(j, (.040, .052, .040), "hand_r", (1, 1, 1), surf="glow", seg=9, rings=6); [s.tube([tuple(j + V3(np.cos(a) * w_, y_, np.sin(a) * w_)) + (.007,) for a in np.linspace(0, 6.283, 9)], "hand_r", (.32, .24, .13), None, METAL, sides=4, n=13) for y_, w_ in ((.062, .040), (-.055, .044), (.0, .058))]; s.ball(j + V3(0, .078, 0), (.040, .016, .040), "hand_r", (.30, .22, .13), BARK, seg=9, rings=4)
    for a in (0, 1.57, 3.14, 4.71): s.tube([tuple(j + V3(np.cos(a) * .042, .060, np.sin(a) * .042)) + (.0045,), tuple(j + V3(np.cos(a) * .060, .0, np.sin(a) * .060)) + (.0045,), tuple(j + V3(np.cos(a) * .046, -.055, np.sin(a) * .046)) + (.0045,)], "hand_r", (.32, .24, .13), None, METAL, sides=4, n=6)
    s.belt((.28, .24, .15), .016); return s


# ---------------------------------------------------------------- stone, slag, wood and mushroom
def rocky(name, d, nod=0., cr=0., chest=1.05, waist=.82, head=1., beds=0., core=None):
    s = Man(name, d, surf=STONE, fore=.36, out=.20, nod=nod, cracks=cr, smooth=True, flatpaint=True); s.apart = .04; c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; r = s.rng; tx, ty, tz, B = s.tx, s.ty, s.tz, s.tr; s.use(dark(c, .30), STONE, cr if core is None else core, 0)
    def rk(bone, p, rad, cc=None, k_=.012, n=15): s.use(A(c if cc is None else cc) * r.uniform(.86, 1.12), STONE, cr); s.add(bone, Crag(p, V3(*rad) * 1.10, r, n - 4, beds if n > 12 else 0.), k_ * .5)
    s.add("hips", Ball((0, s.H, 0), (tx * .62, ty * .34, tz * .62)), .03); s.add("torso", L([s.r(.0, 0, .55, .5), s.r(.8, 0, .74, .62), s.r(1.4, 0, .66, .56)]), .03)                                  # the dark core the slabs hang on
    rk("hips", (0, s.H - .02, tz * .25), (tx * .50, ty * .30, tz * .52)); rk("hips", (tx * .46, s.H, -tz * .05), (tx * .40, ty * .34, tz * .72))
    rk("torso", B(.42, .28), (tx * .62, ty * .32, tz * .62)); rk("torso", B(.50, -.25, tx * .42), (tx * .48, ty * .34, tz * .66)); rk("torso", B(1.08, .30, tx * .40), (tx * .56 * chest, ty * .42, tz * .74)); rk("torso", B(1.12, -.48, tx * .36), (tx * .62 * chest, ty * .50, tz * .72)); rk("torso", B(1.52, -.30, tx * .52), (tx * .46, ty * .26, tz * .62)); rk("torso", B(1.66, -.55), (tx * .40, ty * .24, tz * .5))
    q = s.ar; S, E, W = s.S, s.E, s.W_; s.use(dark(c, .3), STONE, cr if core is None else core, 1); T = lambda p, w: tuple(p) + (w * q,) * 3; s.add("arm_*", L([T(S, 1.0), T(E, .72)]), .02); s.add("elbow_*", L([T(E, .72), T(W, .7)]), .02)
    rk("arm_*", S + V3(.15 * q, .30 * q, 0), (2.0 * q, 1.75 * q, 1.95 * q)); rk("arm_*", lerp(S, E, .55), (1.32 * q, 1.7 * q, 1.35 * q)); rk("elbow_*", lerp(E, W, .20), (1.30 * q, 1.35 * q, 1.35 * q)); rk("elbow_*", lerp(E, W, .68), (1.52 * q, 1.75 * q, 1.5 * q), k)
    f = s.fi; dn = s.dw; rk("hand_*", W + dn * .55 * f, (.92 * f, .80 * f, .90 * f), k)
    for i in range(3): rk("hand_*", W + dn * 1.12 * f + V3((i - 1) * .55 * f, 0, .22 * f), (.32 * f, .46 * f, .42 * f), None, .006, 12); rk("hand_*", W + dn * 1.35 * f + V3((i - 1) * .52 * f, 0, -.28 * f), (.28 * f, .30 * f, .42 * f), None, .006, 12)
    rk("hand_*", W + dn * .75 * f + V3(-.78 * f, 0, .15 * f), (.32 * f, .50 * f, .36 * f), None, .008, 12); s.palm = W + dn * f
    l = s.lr; H_, K, A_ = s.T, s.K, s.A; s.use(dark(c, .3), STONE, cr if core is None else core, 1); T = lambda p, w: tuple(p) + (w * l,) * 3; s.add("thigh_*", L([T(H_, .9), T(K, .7)]), .02); s.add("knee_*", L([T(K, .7), T(A_, .7)]), .02)
    rk("thigh_*", lerp(H_, K, .42), (1.35 * l, 1.45 * l, 1.45 * l)); rk("thigh_*", K + V3(0, 0, .30 * l), (.85 * l, .80 * l, .85 * l), k); rk("knee_*", lerp(K, A_, .55), (1.28 * l, 1.40 * l, 1.30 * l)); g = V3(A_[0], 0, A_[2])
    s.use(k, STONE, cr * .5, 1); s.add("foot_*", Crag(g + V3(0, .55 * l, .45 * l), (1.32 * l, .85 * l, 1.7 * l), r, 11, beds), .008, floor=True)
    for i in range(3): s.use(A(k) * r.uniform(.85, 1.1), STONE, 0); s.add("foot_*", Crag(g + V3((i - 1) * .80 * l, .38 * l, 1.95 * l), (.48 * l, .55 * l, .62 * l), r, 9), .005, floor=True)
    h_ = s.hr * head; s.use(dark(c, .3), STONE, cr if core is None else core); s.add("torso", L([tuple(B(1.45)) + (tx * .4, tz * .4, tz * .4), tuple(s.hd(-.1, .3)) + (.55 * h_,) * 3]), .03); rk("head", s.hd(-.05, .85), (.98 * h_, .92 * h_, .98 * h_)); rk("head", s.hd(.52, 1.12), (.86 * h_, .26 * h_, .46 * h_), k, .008, 12)
    rk("head", s.hd(.55, .45, .42), (.42 * h_, .34 * h_, .42 * h_), None, .008); rk("jaw", s.hd(.42, .02), (.72 * h_, .32 * h_, .62 * h_), k, .008, 13); s.use((.05, .035, .03), SKIN); s.add("head", L([s.R(.75, .82, .72, .13), s.R(1.3, .82, .72, .15)]), .01, cut=True); s.add("head", L([s.R(.45, .24, .9, .035), s.R(1.4, .24, .9, .06)]), .008, cut=True)
    s.eye(s.hd(.72, .82, .33), .115 * s.hr, s.fd, pupil=None); s.at_mouth = s.hd(1.1, .22); return s, rk


def slag_golem(d):
    """What a foundry throws out, stacked and walking: cold plates over a hot heart, and a crucible for a head that still pours."""
    s, rk = rocky("slag_golem", d, cr=0., core=.95); c, k, g = s.c["skin"], s.c["detail"], s.c["glow"]; r = s.rng; tx, tz, B, hr = s.tx, s.tz, s.tr, s.hr; iron, rust = V3(.13, .115, .115), V3(.34, .17, .10); s.go(.0135, 9500); P, N = s.P, s.N
    s.mottle((.33, .19, .13), 3.2, .54, .68, .6); s.mottle((.36, .36, .35), 7., .60, .70, .45, 1., 3); s.shade((.55, .16, .05), ss(.40, .08, s.open) * .7)
    o = s.hd(-.10, 1.42); ax = unit(s.up + s.fd * .22); fx = V3(1, 0, 0); fz = np.cross(fx, ax); G = []                      # the crucible, tipped forward, its lip burnt thin
    for y, R in ((-.35, .92), (-.05, 1.12), (.55, 1.30), (1.02, 1.38), (1.18, 1.46)): G.append([o + ax * (y - (.12 * max(np.sin(a), 0) ** 6 if y > 1 else 0)) * hr + (fx * np.cos(a) + fz * np.sin(a)) * R * hr * (1 + (.10 * max(np.sin(a), 0) ** 6 if y > 1 else 0)) for a in np.linspace(0, 6.2832, 23)])
    s.shell(G, "head", iron, METAL, edge=mix(rust, (.9, .4, .15), .35), thick=.045, C=np.clip(np.array([mix(iron, rust, .25 + .5 * r.random()) * r.uniform(.85, 1.15) for _ in range(5 * 23)]), 0, 1)); s.ball(o + ax * .92 * hr, (1.22 * hr, .06 * hr, 1.22 * hr), "head", (1, 1, 1), surf="glow", seg=18, rings=5)
    for y, R in ((.10, 1.18), (.80, 1.37)): s.tube([tuple(o + ax * y * hr + (fx * np.cos(a) + fz * np.sin(a)) * R * hr) + (.075 * hr,) for a in np.linspace(0, 6.2832, 19)], "head", rust, iron, METAL, sides=6, n=30)
    T_ = lambda q: (q - o) @ ax / hr                                                                                                                 # slag that ran over the lip, clung and set
    for a, l in ((.35, .62), (-.55, 1.25), (1.15, 1.45), (2.35, .8), (-1.7, 1.1)):
        rows = []; dr = lambda a: fx * np.sin(a) + fz * np.cos(a)
        for k_ in range(9): t = k_ / 8; y = 1.20 - l * t; R = np.interp(y, [-.35, -.05, .55, 1.02, 1.18], [.92, 1.12, 1.30, 1.38, 1.46]); rows.append(tuple(o + ax * y * hr + dr(a + .05 * np.sin(t * 7 + a)) * (R + .035) * hr) + ((.050 - .018 * t + .016 * (k_ == 8)),))
        s.tube(rows, "head", (.85, .34, .07), dark(iron, .1), STONE, sides=7, n=18, crack=.85, flat=1.)
    for x, l in ((-.62, .42), (-.30, .30), (.36, .50), (.72, .34), (.05, .22)):                                                                       # and what dripped off it, down shoulders and chest
        on = np.where(s.isin("torso") & (N[:, 2] > .1))[0]; q = V3(x * tx * 1.25, s.tr(1.56)[1], tz * 1.1); rows = []
        for k_ in range(9): t = k_ / 8; i_ = on[np.linalg.norm(P[on] - q - V3(0, -l * t, 0), axis=1).argmin()]; rows.append(tuple(P[i_] + N[i_] * .012) + (.052 - .020 * t + .018 * (k_ == 8),))
        w_ = nd.gaussian_filter1d(A([r_[:3] for r_ in rows]), .8, axis=0, mode="nearest"); s.tube([tuple(v) + (r_[3],) for v, r_ in zip(w_, rows)], "torso", (.60, .20, .05), dark(iron, .1), STONE, sides=7, n=18, crack=.85)
    for sg in (-1, 1): s.tube([tuple(o + ax * .5 * hr + fx * sg * 1.28 * hr) + (.045,), tuple(o + ax * .55 * hr + fx * sg * 1.75 * hr) + (.045,), tuple(o + ax * .55 * hr + fx * sg * 1.95 * hr) + (.062,)], "head", iron, rust, METAL, sides=8, n=8)          # trunnions it once swung from
    for i in range(13):                                                       # reinforcing rods, bent where they tore loose
        j = s.spot(s.isin("torso", "arm", "elbow") * (back(N) + .15) * (P[:, 1] > .5)); q, n = P[j], unit(N[j] + V3(0, .5, 0)); l = r.uniform(.16, .42); u = unit(n + r.normal(size=3) * .5); s.tube([tuple(q - n * .05) + (.013,), tuple(q + n * l * .5) + (.013,), tuple(q + n * l * .5 + u * l * .5) + (.012,)], s.dom[j], rust, dark(rust, .3), METAL, sides=5, n=7, ridge=.12)
    p = B(1.60, -.70, -tx * .42); u = unit(V3(-.18, 1, -.30)); e = p + u * .46; s.cuff(p, e, .105, .085, "torso", mix(iron, rust, .3), mirror=False); s.cuff(e - u * .03, e + unit(u + V3(-.5, .1, 0)) * .22, .095, .100, "torso", mix(iron, rust, .5), mirror=False); s.ball(e, (.07, .03, .07), "torso", (1, 1, 1), surf="glow")          # one flue
    for sg in (-1, 1):                                                        # a chain still round its middle
        for i in range(9): a = sg * (.12 + i * .34); q = B(.30, 1.02 * np.cos(a) + .02, np.sin(a) * tx * .98) + V3(0, -.02 * np.cos(a * 2), 0); v = V3(np.cos(a), 0, -np.sin(a)); w = V3(0, 1, 0) if i % 2 else V3(np.sin(a), 0, np.cos(a)); s.tube([tuple(q + v * np.cos(b) * .066 + w * np.sin(b) * .038) + (.013,) for b in np.linspace(0, 6.283, 9)], "hips" if False else "torso", iron, rust, METAL, sides=5, n=13)
    s.rocks(14, lambda P, N, bb: s.isin("torso", "arm") * back(N), (.05, .10)); return s


def crag_sentinel(d):
    s, rk = rocky("crag_sentinel", d); m = s.c["belly"]; r = s.rng; s.go(.0135, 9000); s.shade(m, s.isin("torso", "arm", "head", "hips", "foot") * ss(.35, .8, s.N[:, 1]) * .85); s.tufts(520, lambda P, N, bb: s.isin("torso", "arm", "head", "elbow") * ss(.45, .9, N[:, 1]), .06, .016, m, light(m, .3), lift=.9, jitter=.9, kind=SKIN)
    s.tufts(70, lambda P, N, bb: s.isin("arm", "torso", "elbow") * ss(.2, -.5, N[:, 1]), .24, .010, dark(m, .2), light(m, .15), lift=.1, flow=lambda p, n: (0, -1, 0), kind=SKIN, seg=4); s.rocks(16, lambda P, N, bb: s.isin("torso", "arm") * back(N), (.06, .13), moss=m)
    def rune(bone, o, x, y, k, strokes, lit=False): n = unit(np.cross(x, y)); n = n if n[2] > 0 else -n; [s.tube([tuple(o + (x * a[0] + y * a[1]) * k + n * .001) + (.012 if not lit else .008,), tuple(o + (x * b_[0] + y * b_[1]) * k + n * .001) + (.012 if not lit else .008,)], bone, (.12, .13, .13) if not lit else (1, 1, 1), None, STONE, sides=5, n=3, surf="glow" if lit else "extra") for a, b_ in strokes]
    def front(bone, x, y):                                                                          # nearest skin to the front at x, y
        q = np.where(s.isin(bone) & (np.abs(s.P[:, 0] - x) < .03) & (np.abs(s.P[:, 1] - y) < .03))[0]; return s.P[q[s.P[q, 2].argmax()]]
    up = unit(s.tr(1.2) - s.tr(.8)); X = V3(1, 0, 0); ar_ = lambda r_, a0, a1, m_=9: [(r_ * np.sin(a), r_ * np.cos(a)) for a in np.linspace(a0, a1, m_)]; ch = lambda q: list(zip(q[:-1], q[1:])); spi = [(t * .13 * np.sin(t), t * .13 * np.cos(t)) for t in np.linspace(.6, 8.5, 22)]
    G = [ch(ar_(.9, .5, 5.8, 14)) + ch(ar_(.35, 0, 6.283, 8)), ch(spi), ch([(-.9, -.1), (0, .8), (.9, -.1)]) + ch([(-.9, -.8), (0, .1), (.9, -.8)])]
    for i, x in enumerate((-.25, 0, .25)): rune("torso", front("torso", x * s.tx * 1.7, s.tr(1.08)[1] + (.05 if i == 1 else 0)), X, up, .10, G[i], i == 1)
    rune("head", front("head", 0, s.hd(0, 1.15)[1]), X, s.up, .05, G[2])
    for sg in (-1, 1): x = s.S[0] * sg + .04 * sg; rune("arm_" + "lr"[sg > 0], front("arm_" + "lr"[sg > 0], x, s.S[1]), X, V3(0, 1, 0), .15, G[1])
    s.mottle((.60, .60, .50), 5., .56, .66, .55, 1. - s.isin("hand") * .5); s.mottle((.62, .48, .22), 8., .64, .72, .5, 1., 3); tx, B = s.tx, s.tr       # lichen, grey and orange
    st = V3(.40, .40, .385); lean = V3(0, 1, -.22)                              # the gate it was carved to guard, carried on its back
    def slab(a, e, w, dp, cc):
        a, e = A(a), A(e); u = unit(e - a); x = unit(np.cross(u, [0, 0, 1])); z = np.cross(x, u); rows = []
        for v, k in ((0, .85), (.06, 1.02), (.35, 1.05), (.65, .98), (.94, .92), (1, .70)): rows.append([lerp(a, e, v) + (x * np.sign(np.cos(b)) * abs(np.cos(b)) ** .45 * w + z * np.sign(np.sin(b)) * abs(np.sin(b)) ** .45 * dp) * k * (1 + .05 * np.sin(b * 5 + v * 7)) for b in np.linspace(0, 6.2832, 17)])
        rows = [[lerp(rows[0][0], rows[0][8], .5)] * 17] + rows + [[lerp(rows[-1][0], rows[-1][8], .5)] * 17]; C = np.clip([cc * r.uniform(.86, 1.12) * (.75 + .3 * i / 7) for i in range(8) for _ in range(17)], 0, 1); s.shell(rows, "torso", cc, STONE, edge=cc, thick=.001, C=C)
    top = []
    for sg in (-1, 1): a = B(1.15, -1.05, sg * tx * .72); e = a + unit(lean + V3(sg * .10, 0, 0)) * (.70 + .04 * sg); slab(a, e, .165, .12, st); top.append(e)
    d_ = unit(top[1] - top[0]); lo, hi = top[0] - d_ * .20 + V3(0, .07, 0), top[1] + d_ * .20 + V3(0, .07, 0); slab(lo, hi, .115, .17, light(st, .06))
    for i in range(330): u = r.random(); q_ = lerp(lo, hi, u) + V3(0, .10 + r.normal() * .008, r.uniform(-.13, .13)); h = unit(V3(r.normal() * .4, 1, r.normal() * .4)); s.spike(q_, h, .014, r.uniform(.04, .10), "torso", dark(m, .15), light(m, .25), sides=3, n=2)
    for i in range(16): q_ = lerp(lo, hi, r.random()) + V3(0, .03, .13); s.tube([tuple(q_) + (.010,), tuple(q_ + V3(r.normal() * .02, -.12, .03)) + (.008,), tuple(q_ + V3(r.normal() * .03, -r.uniform(.2, .42), .02)) + (.002,)], "torso", dark(m, .25), m, SKIN, sides=4, n=5)
    n0 = lerp(lo, hi, .76) + V3(0, .125, 0)                                      # and somebody has moved in
    for i in range(46): b = r.uniform(0, 6.28); R_ = r.uniform(.07, .105); y = r.uniform(-.01, .045); s.tube([tuple(n0 + V3(np.cos(b) * R_, y, np.sin(b) * R_)) + (.006,), tuple(n0 + V3(np.cos(b + 1.1) * R_ * 1.05, y + r.normal() * .012, np.sin(b + 1.1) * R_ * 1.05)) + (.005,)], "torso", mix((.30, .22, .14), (.52, .42, .27), r.random()), None, BARK, sides=4, n=4)
    for i in range(3): b = i * 2.1; s.ball(n0 + V3(np.cos(b) * .032, .022, np.sin(b) * .032), (.024, .031, .024), "torso", (.55, .72, .72), SKIN, seg=8, rings=6)
    return s


def hoodoo_gargant(d):
    """A desert pillar that got up: soft banded stone worn thin, and the one hard boulder it has carried since before it could walk."""
    s, rk = rocky("hoodoo_gargant", d, chest=1.02, head=1.05, beds=8.); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; r = s.rng; tx = s.tx
    o = s.tr(1.50, -.62); u = unit(V3(.05, 1, .12)); bands = (c, b, V3(.42, .20, .20), light(b, .1), c, V3(.66, .40, .20), b)
    for i, w in enumerate((.30, .23, .25, .17, .20, .145, .18)): s.use(bands[i] * r.uniform(.95, 1.05), STONE, 0, 0); s.add("torso", Rock(o + u * (.05 + .105 * i) + V3(r.normal() * .02, 0, 0), V3(w, .072, w * .95), r, 13), .012)          # the pillar
    cap = o + u * .80 + V3(.05, 0, .05); s.use(k, STONE); s.add("torso", Crag(cap, (.60, .20, .50), r, 11, 4.), .006); s.add("torso", Crag(cap + V3(-.08, .15, -.03), (.42, .13, .36), r, 10, 4.), .006)
    for sg, l in ((1, .40), (-1, .30)):                                      # two younger ones on the shoulders
        q = s.S * V3(sg, 1, 1) + V3(0, .22, -.10); s.use(b, STONE, 0, 0); [s.add("arm_" + "lr"[sg > 0], Rock(q + V3(0, l * v, 0), V3(w, l * .22, w), r, 12), .008) for v, w in ((.1, .11), (.42, .075), (.72, .085))]; s.use(k, STONE); s.add("arm_" + "lr"[sg > 0], Crag(q + V3(.02 * sg, l, 0), (.17, .07, .155), r, 9), .005)
    s.sculpt(.0142, (-1., -.03, -.95), (max(s.W_[0] + s.fi * 1.4, tx * 1.4) + .1, cap[1] + .45, 1.1)) if False else s.sculpt(.0150, (-.02, -.03, -.95), (max(s.W_[0] + s.fi * 1.4, tx * 1.4) + .1, cap[1] + .45, 1.1)); s.tris = 14500; P, N = s.P, s.N
    y = P[:, 1] + .012 * np.sin(P[:, 0] * 4 + P[:, 2] * 3) + .006 * np.sin(P[:, 0] * 17); f = (y * 2.05) % 1; hard = np.linalg.norm(s.C - k, axis=1) < .05
    for a, e, cc, w in ((.0, .20, b, .55), (.20, .27, V3(.36, .19, .17), .6), (.50, .56, V3(.70, .56, .41), .7), (.56, .78, V3(.55, .36, .22), .5), (.90, .95, V3(.33, .18, .16), .6)): s.shade(cc, ss(a, a + .025, f) * ss(e + .02, e, f) * w * ~hard)
    s.shade((.20, .09, .075), ss(.42, .12, s.open) * .6); s.shade((.55, .32, .22), hard * ss(.4, .9, N[:, 1]) * .5)
    m = V3(.40, .42, .20)
    for i in s.pick(13, lambda P, N, bb: s.isin("torso", "arm", "elbow") * ss(.6, .95, N[:, 1])):
        for q in range(15): v = unit(N[i] + r.normal(size=3) * .75 + V3(0, .3, 0)); s.spike(P[i], v, .011, r.uniform(.08, .19), s.dom[i], mix((.38, .29, .18), m, .5), mix(m, (.72, .64, .34), r.random()), sides=4, n=3, bend=(0, -.03, 0))
    return s


def barkhide_treant(d):
    s = Man("barkhide_treant", d, surf=BARK, claws=0, fore=.4, out=.26, nod=.0, smooth=True, flatpaint=True, lean=.8); s.apart = .04; c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; r = s.rng; g = s.c["glow"]; s.trunk(chest=1.0, waist=.78, neck=1.15); s.arms(1.08, low=dark(c, .15), forearm=1.35); s.hands(4, claw=False, low=dark(c, .2), ln=1.7); s.shanks(1.2, low=dark(c, .15), foot=1.1, flat=True)
    B = s.tr; s.use(dark(c, .12), BARK)                                                              # roots and cords wound round the trunk
    for i in range(9): a = 6.28 * i / 9 + .2; tw = .9; s.add("torso", L([tuple(B(u, np.cos(a + u * tw) * (.92 - .1 * u), np.sin(a + u * tw) * s.tx * (.86 + .16 * u))) + (r.uniform(.035, .065),) * 3 for u in (-.1, .35, .8, 1.2, 1.55)]), .018, mirror=False)
    for sd in range(3): s.add("arm_*", L([tuple(lerp(s.S, s.E, t) + V3(np.sin(sd * 2.1 + t * 2), 0, np.cos(sd * 2.1 + t * 2)) * s.ar * 1.18) + (.036,) * 3 for t in (0, .5, 1)]), .015); s.add("elbow_*", L([tuple(lerp(s.E, s.W_, t) + V3(np.sin(sd * 2.1 + t * 2), 0, np.cos(sd * 2.1 + t * 2)) * s.ar * (1.38 - .5 * t)) + (.036,) * 3 for t in (0, .5, 1.05)]), .015)
    a_ = V3(s.A[0], 0, s.A[2])
    for i in range(7): a = -2.4 + 4.8 * i / 6 + .1; q = V3(np.sin(a), 0, np.cos(a)); l = s.lr * (2.5 + r.uniform(-.5, .8)); s.use(dark(c, .15), BARK, 0, 1); s.add("foot_*", L([tuple(a_ + V3(0, s.lr * 1.0, 0) + q * s.lr * .4) + (s.lr * .42,) * 3, tuple(a_ + V3(0, s.lr * .42, 0) + q * l * .6) + (s.lr * .30,) * 3, tuple(a_ + V3(0, .015, 0) + q * l) + (s.lr * .10,) * 3]), .02, floor=True)
    s.use(c, BARK); s.add("head", L([s.R(-.5, .75, .80, .75), s.R(.1, .85, 1.0, 1.0, .85), s.R(.62, .72, .80, .66, .55)]), .03); s.add("head", L([s.R(.72, 1.05, .16, .15, x=.05), s.R(.72, 1.18, .24, .18, x=.45), s.R(.35, 1.32, .20, .15, x=.9)]), .02); s.add("head", L([s.R(.75, .85, .16, .18), s.R(1.22, .52, .22, .18), s.R(1.18, .36, .14, .12)]), .03); s.add("jaw", L([s.R(.0, .05, .75, .25, .3), s.R(.65, -.05, .62, .2, .32), s.R(.95, -.02, .35, .16, .3)]), .025)
    s.look(.78, .82, .44, .14, 0, pupil=None, socket=(.04, .03, .02)); s.use((.04, .03, .02), SKIN); s.add("head", L([s.R(.3, .20, .7, .05), s.R(1.4, .20, .7, .09)]), .01, cut=True); s.at_mouth = s.hd(1.1, .2); hole = B(1.02, .92, .02); s.use((.05, .04, .035), SKIN, 0, 0); s.add("torso", Ball(hole, (.135, .20, .22)), .02, cut=True); s.go(.0128, 8500); s.C *= np.clip(.62 + .5 * s.open, 0, 1.1)[:, None]; P, N = s.P, s.N; s.mottle((.46, .45, .40), 4., .52, .66, .55); s.mottle((.16, .12, .10), 7., .55, .68, .5, 1., 3); s.shade((.50, .38, .25), s.isin("torso") * ss(1.75, 1.15, np.linalg.norm((P - hole) / [.135, .20, .19], axis=1)) * ss(.0, .6, N[:, 2]) * .8)          # old split, the wood pale round it
    s.tube([tuple(hole + V3(np.sin(a) * .152, np.cos(a) * .220, .02 - .05 * abs(np.sin(a)))) + (.034,) for a in np.linspace(0, 6.283, 13)], "torso", dark(c, .1), light(c, .12), BARK, sides=7, n=26, ridge=.12)
    ow = hole + V3(0, -.05, .045); z_ = 1.5; s.ball(ow, (.105, .13, .075), "torso", (.17, .13, .10), SKIN, seg=12, rings=9); s.ball(ow + V3(0, .060, .022) * z_, (0.090, 0.075, 0.063), "torso", (.23, .18, .13), SKIN, seg=12, rings=8); s.spike(ow + V3(0, .052, .058) * z_, (0, -1, .5), .013, .034, "torso", (.60, .48, .26))          # an owl lives there
    for sg in (-1, 1): s.ball(ow + V3(sg * .025, .064, .050) * z_, (0.033, 0.033, 0.021), "torso", (.40, .32, .22), SKIN, seg=10, rings=6); s.ball(ow + V3(sg * .025, .064, .060) * z_, .019, "torso", (.95, .62, .12), SLIME, seg=8, rings=6); s.ball(ow + V3(sg * .025, .064, .0705) * z_, .0095, "torso", (.02, .02, .02), SLIME, seg=6, rings=5); s.spike(ow + V3(sg * .034, .098, .015) * z_, (sg * .35, 1, 0), .018, .048, "torso", (.17, .13, .10))
    for i in range(30): a = -1.45 + 2.9 * i / 29; p = s.hd(.72 * np.cos(a) + .1, -.18, .66 * np.sin(a)); l = r.uniform(.24, .52) * (.5 + .7 * np.cos(a)); s.tube([tuple(p) + (.020,), tuple(p + V3(r.normal() * .02, -l * .5, .03)) + (.014,), tuple(p + V3(r.normal() * .04, -l, .0)) + (.002,)], "jaw", dark(c, .2), mix(c, b, .5), BARK, sides=5, n=6)
    lf, mo = (V3(.62, .27, .08), V3(.72, .46, .12), V3(.44, .14, .07), V3(.42, .40, .14)), b
    def branch(bone, o, dd, l, w, lv):
        e = o + unit(dd) * l; m = lerp(o, e, .5) + r.normal(size=3) * l * .10; s.tube([tuple(o - unit(dd) * w) + (w,), tuple(m) + (w * .72,), tuple(e) + (w * (.35 if lv else .06),)], bone, dark(c, .15), light(c, .08), BARK, sides=6 if lv > 1 else 4, n=7 if lv > 1 else 5)
        if lv: [branch(bone, lerp(o, e, t), unit(dd) + r.normal(size=3) * .62 + V3(0, .25, 0), l * r.uniform(.45, .68), w * .52, lv - 1) for t in ((.5, .8, 1.) if lv > 1 else (.6, 1.))]
        else:
            for q in range(9): v = unit(r.normal(size=3) + V3(0, -.1, 0)); cc = lf[int(r.random() ** 1.3 * 4)] * r.uniform(.85, 1.15); s.leaf(lerp(o, e, r.uniform(.3, 1.05)) + r.normal(size=3) * .03, v, r.normal(size=3) + V3(0, .6, 0), r.uniform(.10, .15), r.uniform(.07, .10), bone, np.clip(cc, 0, 1))
    for sg in (-1, 1): branch("head", s.hd(-.05, 1.55, .55 * sg), V3(sg * .75, 1, -.15), .50, .046, 2); branch("torso", s.tr(1.52, -.35, sg * s.tx * .72), V3(sg * .7, 1, -.6), .34, .045, 2)
    branch("torso", s.tr(1.5, -.75), V3(.1, 1, -.7), .36, .042, 2); s.tufts(560, lambda P, N, bb: s.isin("torso", "arm", "head", "elbow", "foot") * ss(.25, .85, N[:, 1]), .06, .017, mo, light(mo, .3), lift=.8, jitter=.9, kind=SKIN); s.tufts(80, lambda P, N, bb: s.isin("arm", "elbow", "torso") * ss(.1, -.6, N[:, 1]), .26, .010, dark(mo, .2), mo, lift=.1, flow=lambda p, n: (0, -1, 0), kind=SKIN, seg=4)
    for i in s.pick(9, lambda P, N, bb: s.isin("torso", "thigh", "arm") * (np.abs(N[:, 1]) < .4)): p, n = s.P[i], s.N[i]; q = r.uniform(.04, .075); s.ball(p, (q, q * .28, q * .8), s.dom[i], (.70, .52, .30), SKIN, basis=A([unit(np.cross(V3(0, 1, 0), n)), V3(0, 1, 0), n]))
    return s


def sporecap(d):
    s = Man("sporecap", d, surf=BARK, claws=0, fore=.5, out=.30, nod=.0, smooth=True, lean=.7); c, b, k, g = s.c["skin"], s.c["belly"], s.c["detail"], s.c["glow"]; r = s.rng; s.trunk(chest=.92, waist=.96, belly=.28, neck=1.25); s.arms(1.05, forearm=1.2); s.hands(3, claw=False, ln=.75, low=mix(c, k, .25)); s.shanks(1.2, low=mix(c, dark(k, .3), .3), toes=3, claw=False, foot=1.15)
    hr = s.hr; s.use(b, SKIN); s.add("head", L([s.R(-.35, .55, .92, .85), s.R(.20, .55, .98, .85, .75), s.R(.62, .42, .74, .55, .45)]), .04); s.add("jaw", L([s.R(.1, -.12, .72, .25, .3), s.R(.75, -.12, .5, .2, .25)]), .025); s.look(.78, .74, .42, .19, .5, pupil=None, socket=(.12, .05, .09)); s.lips(.98, .42, .10, 0, .1); s.use(MOUTH)
    o = s.hd(-.30, 1.78); R_, Hc = hr * 2.25, hr * 1.30; s.use(k, SKIN, 0, 0); s.add("head", L([tuple(o + V3(0, y * Hc, -.02 * y)) + (R_ * w, R_ * w, R_ * w) for y, w in ((-.10, .985), (.12, 1.0), (.40, .90), (.68, .66), (.90, .34), (1.0, .10))][::-1]), .012) if False else None
    n, m = 30, 11; P, N, I, C = [], [], [], []                                                       # the cap: a lathe with a wavy brim, its gills beneath
    prof = [(.04, 1.30), (.16, 1.22), (.34, .98), (.56, .72), (.80, .42), (.97, .0), (1.02, -.34), (.96, -.46), (.78, -.26), (.55, -.08), (.30, .0)]
    for j, (w, y) in enumerate(prof):
        for i in range(n): a = 6.28318 * i / n; wv = 1 + .05 * np.sin(a * 3 + .6) * w + .025 * np.sin(a * 7); P.append(o + V3(np.sin(a) * w * wv * R_, (y + .07 * np.sin(a * 4 + 1) * w * (j > 3)) * Hc, np.cos(a) * w * wv * R_)); cc = np.clip(mix(light(k, .22), dark(k, .35), ss(.2, 1., w) + .12 * np.sin(a * 11 + w * 6)) * (1.15 if (i * 7 + j * 3) % 5 == 0 else 1.), 0, 1) if j < 7 else mix(b, dark(k, .3), .25 + .35 * (i % 2)); C.append(np.clip(cc, 0, 1))
    P = A(P)
    for j in range(m - 1):
        for i in range(n): p, q = j * n + i, j * n + (i + 1) % n; I += [[p, p + n, q], [q, p + n, q + n]]
    I = np.array(I); fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); N = np.zeros_like(P); [np.add.at(N, I[:, j], fn) for j in range(3)]; N /= np.linalg.norm(N, axis=1)[:, None]
    if N[n + 2] @ V3(0, 1, 0) < 0: N = -N; I = I[:, ::-1]
    s.mesh(P, N, I, "head", k, SKIN, cols=C); s.go(.0105, 6000)
    for i in range(26): t = r.integers(2, 6); u = r.integers(0, n); p, nn = P[t * n + u], N[t * n + u]; q = r.uniform(.012, .034); s.ball(p, (q, q * .30, q * r.uniform(.8, 1.1)), "head", (.70, .57, .40), SKIN, seg=9, rings=5, basis=A([unit(np.cross(nn, V3(.3, .1, 1))), nn, unit(np.cross(unit(np.cross(nn, V3(.3, .1, 1))), nn))]))
    for i in range(n): a = 6.28318 * (i + .5) / n; dd = V3(np.sin(a), 0, np.cos(a)); s.tube([tuple(o + dd * R_ * .34 + V3(0, -.02 * Hc, 0)) + (.012,), tuple(o + dd * R_ * .62 + V3(0, -.18 * Hc, 0)) + (.020,), tuple(o + dd * R_ * .90 + V3(0, -.38 * Hc, 0)) + (.006,)], "head", mix(b, k, .2), b, SKIN, sides=4, n=5, flat=.25, up=tuple(np.cross(dd, [0, 1, 0])))
    s.cloth([[o + V3(np.sin(a) * .95 * hr, -.35 * hr, np.cos(a) * .95 * hr) for a in np.linspace(0, 6.283, 9)], [o + V3(np.sin(a) * 1.5 * hr, -1.0 * hr, np.cos(a) * 1.5 * hr) for a in np.linspace(0, 6.283, 9)]], "head", light(b, .2), mix(b, k, .3), torn=.7, folds=.0, nk=25)
    for i in s.pick(15, lambda P, N, bb: s.isin("torso", "arm", "thigh", "elbow") * (back(N) + .15)):
        p, nn = s.P[i], unit(s.N[i] + V3(0, .8, 0)); l = r.uniform(.04, .10); s.tube([tuple(p) + (.012,), tuple(p + nn * l) + (.009,)], s.dom[i], b, None, SKIN, sides=6, n=3); glow = r.random() < .22; s.ball(p + nn * l, (l * .5, l * .30, l * .5), s.dom[i], (1, 1, 1) if glow else k, SKIN, surf="glow" if glow else "extra", seg=9, rings=5)
    for i, (u_, x_, z_, w_) in enumerate(((1.62, 1.0, .10, .20), (1.44, 1.22, -.15, .17), (1.58, -1.02, .0, .22), (1.34, -1.20, .15, .15), (1.20, .75, -.9, .16), (.85, -.5, -1.0, .18), (.55, .45, -1.0, .13), (.60, .95, .25, .12))): p = s.tr(u_, z_, x_ * s.tx); s.bracket(p, V3(x_, 0, z_ * .9), w_, "arm_l" if x_ < -.95 else "arm_r" if x_ > .97 else "torso", mix((.50, .30, .15), (.34, .22, .15), r.random()))          # shelves of bracket fungus
    for i in range(3): a = 1.0 + i * 1.9; p = s.tr(.25 + .3 * i, .82 * np.cos(a), .92 * s.tx * np.sin(a)); s.tube([tuple(p) + (.045,), tuple(p + unit(V3(np.sin(a), .5, np.cos(a))) * .13) + (.036,)], "torso", dark(c, .2), light(c, .25), BARK, sides=8, n=4)          # stubs of old branches
    st = np.arctan2(s.P[:, 0], s.P[:, 2] - .02); s.shade(mix(dark(c, .45), k, .25), s.isin("torso", "hips", "arm", "elbow") * ss(.35, .9, np.sin(np.where(s.isin("torso", "hips"), st * 13, s.P[:, 2] * 110) + np.sin(s.P[:, 1] * 9))) * .2); s.shade(mix(b, c, .35), s.isin("hand") * .8); s.mottle((.20, .15, .11), 6., .5, .66, .7, s.isin("torso", "hips", "arm", "thigh", "knee", "elbow")); s.mottle((.56, .50, .40), 9., .60, .70, .5, s.isin("torso", "arm", "thigh"), 3); s.shade(b, s.isin("head", "jaw") * .7 * (s.open > .3)); m_ = V3(.38, .46, .24); s.shade(m_, s.isin("foot", "knee") * ss(.3, .0, s.P[:, 1]) * .6); s.tufts(160, lambda P, N, bb: s.isin("torso", "arm", "foot") * ss(.3, .9, N[:, 1]), .05, .014, m_, light(m_, .3), lift=1., jitter=.8, kind=SKIN); return s


# ---------------------------------------------------------------- the armoured dead
GLOVE = V3(.115, .082, .062)      # leather that has been wet and dry a hundred times


def dead(name, d, cloak=None, helm="crest", chest="full", worn=(1, 1), limbs=True):
    s = Man(name, d, surf=SKIN, claws=.5, fore=.62, out=.24, nod=-.06, flatpaint=True); c, k, m = s.c["skin"], s.c["detail"], s.c["metal"] * .70; r = s.rng; s.use(c); s.trunk(chest=.92, waist=.62, gaunt=True, neck=.55); s.arms(.66, low=BONE, forearm=.74); s.hands(4, claw=False, low=GLOVE, grip=True); s.use(c); s.shanks(.62, low=GLOVE, toes=0, claw=False, foot=1.0); hr = s.hr
    s.use(BONE, SKIN, 0, 0); s.add("head", L([s.R(-.70, .85, .62, .60), s.R(-.10, .95, .86, .80, .72), s.R(.52, .90, .70, .56, .50)]), .02); s.add("head", L([s.R(.30, .60, .34, .14, x=.42), s.R(.62, .60, .24, .14, x=.42), s.R(.80, .46, .20, .22, x=.14)]), .02); s.add("jaw", L([s.R(-.05, .22, .60, .13), s.R(.42, .02, .56, .12, .18), s.R(.70, .0, .38, .13, .22)]), .015)
    s.use((.04, .03, .03), SKIN); s.add("head", Ball(s.hd(.72, .86, .33), (.20 * hr, .18 * hr, .28 * hr)), .012, cut=True); s.add("head", L([s.R(.97, .64, .035, .05), s.R(.97, .53, .07, .04)]), .008, cut=True); s.eye(s.hd(.66, .86, .33), .10 * hr, s.fd, pupil=None); s.at_mouth = s.hd(.95, .2)
    for i in range(6): a = -1.1 + 2.2 * i / 5; s.spike(s.hd(.27 + .50 * np.cos(a), .32, .44 * np.sin(a)), -s.up, .055 * hr, .16 * hr, "head", BONE, light(BONE, .2)); s.spike(s.hd(.25 + .48 * np.cos(a), .10, .42 * np.sin(a)), s.up, .05 * hr, .13 * hr, "jaw", BONE, light(BONE, .2))
    s.go(.0098, 6500); s.shade(dark(c, .62), ss(.55, .15, s.open) * .7); s.shade((.30, .24, .20), ss(.5, .8, np.sin(s.P[:, 1] * 31 + s.P[:, 0] * 23) * np.sin(s.P[:, 2] * 27)) * .35); rust = mix(m, (.36, .17, .09), .5); tx, ty, tz, B, ar = s.tx, s.ty, s.tz, s.tr, s.ar; mm = lambda t=.2: mix(m, rust, .1 + r.uniform(0, t))
    # breastplate with a keel, lames below, gorget above
    def shell(rows, bone, col, a0, a1, nk=13, edge=None):
        G = A([[p(a) for a in np.linspace(a0, a1, nk)] for p in rows]); R_, K_ = G.shape[:2]; P = G.reshape(-1, 3); I = np.array([t for i in range(R_ - 1) for j in range(K_ - 1) for t in ([i * K_ + j, i * K_ + j + 1, i * K_ + j + K_], [i * K_ + j + 1, i * K_ + j + K_ + 1, i * K_ + j + K_])]); fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); N = np.zeros_like(P); [np.add.at(N, I[:, j], fn) for j in range(3)]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9; ce = P.mean(0) * [0, 1, 0]
        if (N * (P - ce)).sum() < 0: N = -N; I = I[:, ::-1]
        e = np.zeros((R_, K_)); e[[0, -1]] = 1; e[:, [0, -1]] = 1; C = np.where(e.reshape(-1, 1) > 0, light(col, .28) if edge is None else edge, A(col)); s.mesh(P, N, I, bone, col, METAL, cols=C); s.mesh(P - N * .012, -N, I[:, ::-1], bone, col, METAL, cols=C * .4)
    ring = lambda u, w, f, keel=0.: (lambda a: B(u, np.cos(a) * f + keel * max(np.cos(a), 0) ** 8, np.sin(a) * tx * w))
    F0 = [ring(1.44, .66, .84), ring(1.28, .90, 1.04, .05), ring(1.02, .92, 1.08, .12), ring(.72, .84, 1.02, .12), ring(.52, .76, .95, .06)]
    if chest == "full": shell(F0, "torso", mm(), -1.75, 1.75); shell([ring(1.46, .74, .90), ring(1.05, .90, 1.06), ring(.55, .76, .92)], "torso", mm(), 1.75, 4.53)
    elif chest == "broken":                                                  # one half held on, its edge torn by whatever went through
        G = A([[p(lerp(-1.75, .25 + .22 * np.sin(j * 2.6 + .5), u)) for u in np.linspace(0, 1, 11)] for j, p in enumerate(F0)]); s.shell(G, "torso", mm(), METAL, edge=light(m, .2), thick=.014); shell([ring(1.46, .74, .90), ring(1.05, .90, 1.06)], "torso", mm(), 1.95, 4.40)
    if chest != "none":
        for i in range(3): shell([ring(.52 - i * .17, .78 + i * .06, .97 + i * .05), ring(.32 - i * .17, .85 + i * .06, 1.04 + i * .05)], "torso" if i < 2 else "hips", mm(.6), -1.6, 1.6)
        s.cuff(B(1.44, -.05), s.hd(-.05, .12), tx * .60, hr * .80, "torso", mm(), mirror=False)
    for sd, sg in (("l", 0), ("r", 1)):
        for i, u in enumerate((0, 1, 2)):
            if worn[sg]: s.plate((s.S + V3(.02 + .012 * i, .030 - .042 * i, 0)) * (V3(1, 1, 1) if sg else MIR), (ar * (1.95 - .10 * i), ar * 1.55, ar * (1.95 - .1 * i)), "arm_" + sd, mm(.7), turn(roll=(-.55 - .16 * i) * (1 if sg else -1)), cut=.54, mirror=False, rivets=8 if i == 0 else 0)
    S, E, W, T_, K, A_ = s.S, s.E, s.W_, s.T, s.K, s.A; (s.cuff(lerp(E, W, .22), lerp(E, W, .94), ar * 1.35, ar * .98, "elbow_*", mm(.5)) if limbs else s.wrap(lerp(E, W, .1), lerp(E, W, 1.), ar * 1.15, ar * .95, "elbow_*", (.36, .31, .23), 7, mirror=True, loose=.004)); s.plate(E + V3(.0, 0, -.02), (ar * 1.25, ar * 1.2, ar * 1.3), "elbow_*", mm(.5), turn(pitch=1.9), cut=.5); (s.cuff(lerp(K, A_, .10), lerp(K, A_, .92), s.lr * 1.10, s.lr * .88, "knee_*", mm(.5)) if limbs else s.wrap(lerp(K, A_, .1), lerp(K, A_, 1.), s.lr * .95, s.lr * .80, "knee_*", (.33, .28, .21), 8, mirror=True, loose=.004)); s.plate(K + V3(0, .01, .03), (s.lr * 1.15, s.lr * 1.15, s.lr * 1.2), "knee_*", mm(.4), turn(pitch=-1.35), cut=.5); s.cuff(lerp(T_, K, .30), lerp(T_, K, .85), s.lr * 1.22, s.lr * 1.05, "thigh_*", mm(.8))
    g = V3(A_[0], 0, A_[2]); [s.plate(g + V3(.005, .0, .155 - .06 * i), (s.lr * (1.24 + .05 * i), s.lr * (.86 + .22 * i), s.lr * 1.45), "foot_*", mm(.7), cut=.50) for i in range(4)]
    # gauntlets: a flared cuff, a back plate, a scale on every knuckle, one of them lost
    q_, d_ = s.fi, s.dw; xh = getattr(s, "xh", V3(1, 0, 0)); bk = unit(np.cross(d_, xh)); bk = bk if bk[2] > 0 else -bk; M_ = A([xh, bk, unit(np.cross(xh, bk))]); s.cuff(W - d_ * .75 * q_, W + d_ * .12 * q_, ar * 1.45, ar * 1.02, "elbow_*", mm(.8)); s.plate(W + d_ * .52 * q_ + bk * .10 * q_, (.86 * q_, .46 * q_, .62 * q_), "hand_*", mm(.7), M_, cut=.5)
    for k_ in range(4): s.plate(W + d_ * (1.10 + .02 * (k_ % 2)) * q_ + xh * (k_ - 1.5) * .40 * q_ + bk * .16 * q_, (.21 * q_, .22 * q_, .26 * q_), "hand_*", mm(.8), M_, cut=.5, seg=8, rings=4)
    # helm: open face, nose guard, cheek plates
    if helm == "none": s.belt((.17, .12, .08), .022); return s, mm
    H_ = s.hd; s.plate(H_(-.10, .92), (hr * 1.10, hr * 1.10, hr * 1.16), "head", mm(.2), A([V3(1, 0, 0), s.up, s.fd]), cut=.50, mirror=False, seg=20, rings=9, rivets=14); s.tube([tuple(H_(1.04, 1.02)) + (.05 * hr * 2,), tuple(H_(1.06, .72)) + (.055 * hr * 2,), tuple(H_(1.02, .46)) + (.03 * hr * 2,)], "head", light(m, .1), None, METAL, sides=6, n=6, flat=.5, up=tuple(s.fd))
    shell([lambda a: H_(np.cos(a) * 1.06 - .1, .98, np.sin(a) * 1.08), lambda a: H_(np.cos(a) * 1.04 - .1, .45, np.sin(a) * 1.04), lambda a: H_(np.cos(a) * .98 - .05, .0 - .1 * np.cos(a), np.sin(a) * .92)], "head", mm(.4), .85, 5.43, 17)
    if helm == "crest":
        s.tube([tuple(H_(1.02, 1.15)) + (.035,), tuple(H_(.4, 2.05)) + (.030,), tuple(H_(-.55, 1.98)) + (.030,), tuple(H_(-1.22, 1.15)) + (.02,)], "head", light(m, .15), None, METAL, sides=6, n=12, flat=.5); [s.tube([tuple(H_(.95 - q * 2.0, 2.02 - 1.0 * (q - .42) ** 2)) + (.016,), tuple(H_(.90 - q * 2.3, 2.65 - 1.5 * (q - .4) ** 2 + r.uniform(-.25, .1), r.normal() * .06)) + (.012,), tuple(H_(.6 - q * 2.6, 2.95 - 1.9 * (q - .35) ** 2 + r.uniform(-.5, .1), r.normal() * .15)) + (.002,)], "head", dark(cloak, .45), mix(cloak, (.35, .28, .22), .5), FUR, sides=4, n=5, surf="hair") for q in np.linspace(0, .9, 60) if r.random() > .25]
    elif helm == "plume": [s.tube([tuple(H_(.55 - q * 1.1, 1.95 - abs(q - .4) * .35)) + (.014,), tuple(H_(.3 - q * 1.6, 2.5 + r.uniform(-.1, .2), r.normal() * .1)) + (.015,), tuple(H_(-.5 - q * 1.5, 2.2 - q + r.uniform(-.2, .2), r.normal() * .2)) + (.002,)], "head", dark(cloak, .3), light(cloak, .1), FUR, sides=4, n=6, surf="hair") for q in np.linspace(0, 1, 46)]
    s.belt((.22, .15, .10), .022, buckle=light(m, .2)); cl = cloak if cloak is not None else V3(.26, .20, .16); s.tufts(70, lambda P, N, bb: s.isin("arm", "thigh", "hips"), .08, .012, (.16, .14, .13), (.30, .27, .25), lift=.1, flow=lambda p, n: (0, -1, 0), kind=METAL); return s, mm


def chain(s, pts, bones, col, k=.020, w=.0055):
    """Links along a line, every second one turned."""
    L_ = spline(A(pts), 40); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L_, axis=0), axis=1))]; n = max(int(d[-1] / (k * 1.45)), 2)
    for i in range(n):
        q, e = (V3(*[np.interp(x, d, L_[:, j]) for j in range(3)]) for x in (d[-1] * i / n, d[-1] * (i + 1) / n)); u = unit(e - q); x = unit(np.cross(u, [.3, .2, 1])); x = x if i % 2 else np.cross(u, x); m = (q + e) / 2; s.tube([tuple(m + u * np.cos(a) * k + x * np.sin(a) * k * .58) + (w,) for a in np.linspace(0, 6.283, 8)], bones(i / n) if callable(bones) else bones, col, None, METAL, sides=4, n=9)


def surcoat(s, col, field_, low=.10, sew=None, back_=True):
    """A knight's coat hung over what is left: front and back panels, painted with an old device, rotted from the hem up."""
    tx, H = s.tx, s.H; nk, nr, r = 37, 30, s.rng
    for sg in (1, -1) if back_ else (1,):
        G, C = [], []; bite = r.uniform(0, 1, nk) ** 2 * .55
        for j in range(nr):
            v = j / (nr - 1); y = lerp(1.46, .0, min(v / .45, 1)); dn = max(v - .45, 0) / .55
            for i in range(nk):
                x = (i / (nk - 1) - .5) * 2; f = np.sqrt(max(1 - (x * .72) ** 2, .1)); q = s.tr(y, sg * f * (1.17 + .02 * np.sin(x * 9)), x * tx * lerp(.62, .86, min(v * 3, 1))); dq = min(dn, 1 - bite[i] * ss(.3, 1, dn)); q = q + V3(x * .05 * dn, -dq * (H - low), sg * (.05 * dn + .022 * np.sin(x * 11 + 1) * dn)); G.append(q); C.append(field_(x, v, r))
        G = A(G).reshape(nr, nk, 3); b = (lambda i, nk=nk, nr=nr: {"torso": 1.} if (i // nk) / (nr - 1) < .42 else {"hips": 1.} if (i // nk) / (nr - 1) < .62 else {"hips": .6, "thigh_l": .4 * (i % nk < nk / 2), "thigh_r": .4 * (i % nk >= nk / 2)}); s.sheet(G, b, col, cols=np.clip(A(C), 0, 1))


def tower(col, pale, dirt):
    """The old device: a pale tower, more dirt than paint by now."""
    def f(x, v, r):
        y = (v - .12) / .34; on = (abs(x) < .26 and .25 < y < 1.) or (abs(x) < .38 and .10 < y < .30 and int((x + .4) * 6.5) % 2 == 0) or (abs(x) < .38 and .26 < y < .40); on = (abs(x) < .30 and .16 < y < 1.02) or (abs(x) < .46 and .0 < y < .10 and int((x + .46) * 5.44) % 2 == 0) or (abs(x) < .46 and .08 <= y < .20); on = on and not (abs(x) < .10 and y > .66) and not (abs(x) < .05 and .32 < y < .5); c = pale if on and r.random() > .05 else col * (.88 + .2 * r.random()); return mix(c, dirt, min(.15 + .75 * max(v - .35, 0) / .65 + .12 * r.random(), .9))
    return f


def revenant(d):
    s, m = dead("revenant", d, A(d["colors"]["cape"])[:3], chest="broken", worn=(1, 0)); r = s.rng; cl = s.c["cape"]; surcoat(s, cl, tower(cl, V3(.56, .50, .38), V3(.17, .135, .10)), .16); B, tx = s.tr, s.tx; rust = V3(.27, .15, .095)
    chain(s, [B(1.52, -.6, -tx * .5), B(1.40, .75, -tx * .15), B(1.02, 1.32, tx * .30), B(.62, 1.05, tx * .80), B(.45, -.2, tx * 1.0), B(.62, -1.15, tx * .3), B(1.0, -1.25, -tx * .4), B(1.52, -.6, -tx * .5)], "torso", rust, .030, .0085)          # the chain that held it to the Wall
    w = s.W_; chain(s, [w + V3(.035, .01, .03), w + V3(.05, -.10, .02), w + V3(.03, -.26, .0), w + V3(.05, -.40, -.02)], "elbow_r", rust, .026, .0075); chain(s, [(w + V3(.035, .01, .03)) * MIR, (w + V3(.05, -.12, .02)) * MIR, (w + V3(.04, -.24, .03)) * MIR], "elbow_l", rust, .026, .0075)
    for sg in (V3(1, 1, 1), MIR): q = lerp(s.E, w, .97) * sg; s.cuff(q + V3(0, .03, 0), q - V3(0, .03, 0), s.ar * 1.15, s.ar * 1.1, "elbow_" + ("r" if sg[0] > 0 else "l"), rust, mirror=False)
    for u, x in ((1.12, .52), (.93, .56), (.76, .52)): s.tube([tuple(B(u + .06, .55, x * tx * 1.55)) + (.018,), tuple(B(u, .98, x * tx * 1.1)) + (.018,), tuple(B(u - .05, 1.10, x * tx * .45)) + (.016,)], "torso", dark(BONE, .35), dark(BONE, .15), SKIN, sides=6, n=8)          # ribs where the plate is gone
    s.sword(.84, .046, (.36, .30, .27), notch=1.4); return s


def revenant_shieldbearer(d):
    """It held a gate; now it carries the gate."""
    s, m = dead("revenant_shieldbearer", d, A(d["colors"]["cape"])[:3], "plume", worn=(1, 0)); r = s.rng; cl = s.c["cape"]; s.sword(.62, .050, (.36, .31, .28), notch=.8); s.skirt(cl, .40, 1.14, .9)
    w = lerp(s.E, s.W_, .75) * MIR; an = 1.72; F = unit(V3(-.10, -np.sin(an), np.cos(an))); o = w + F * max(.085, ((s.palm + s.dw * s.fi * .9) * MIR - w) @ F + .05); s.pivot("shield", "elbow_l", w); Y = unit(V3(0, np.cos(an), np.sin(an))); X = np.cross(Y, F); M = A([X, Y, F]); o = o - Y * .02; HW, HH = .30, .56; iron = V3(.17, .15, .145); rust = V3(.33, .17, .10)
    for i in range(6):                                                        # a door off its hinges: six planks, the outer one split
        x = (i - 2.5) / 3; top = HH + .06 * np.cos(x * 1.5) - (.24 if i == 5 else .05 * r.random()); bot = HH - (.16 if i == 0 else .06 * r.random()); s.box(o + X * x * HW + Y * (top - bot) / 2, (HW / 6 * .94, (top + bot) / 2, .020), "shield", mix((.27, .175, .11), (.19, .135, .10), r.random()), BARK, M, chip=.05)
    for y in (-.36, .30): s.box(o + Y * y + F * .024, (HW * 1.02, .040, .010), "shield", mix(iron, rust, .4), METAL, M, chip=.03); [s.ball(o + Y * y + X * x * HW + F * .036, (.017, .017, .011), "shield", light(iron, .15), METAL, seg=7, rings=5, basis=M) for x in np.linspace(-.85, .85, 6)]
    for i, sg in enumerate((-1, 1)): s.tube([tuple(o + Y * .30 + X * sg * .06 * q + X * sg * .02 + Y * (.10 * np.sin(q * 2.2) * sg) + F * .036) + (.013,) for q in np.linspace(0, 2.4, 9)], "shield", iron, rust, METAL, sides=5, n=16)          # scrolled hinge
    k = o - Y * .06 + F * .045; s.tube([tuple(k + (X * np.sin(a) + Y * np.cos(a)) * .070 + F * (.012 - .010 * np.cos(a))) + (.013,) for a in np.linspace(0, 6.283, 13)], "shield", mix(iron, rust, .5), None, METAL, sides=6, n=22); s.box(k + Y * .085, (.045, .036, .014), "shield", iron, METAL, M); s.box(o + X * HW * .55 - Y * .03 + F * .024, (.036, .055, .006), "shield", iron, METAL, M); s.ball(o + X * HW * .55 - Y * .03 + F * .031, (.009, .016, .004), "shield", (1, 1, 1), surf="glow", basis=M)          # knocker and keyhole, something looking through it
    for i in range(5): p = o + X * r.uniform(-.8, .8) * HW + Y * r.uniform(-.25, .45) + F * .02; u = unit(F + r.normal(size=3) * .35); s.tube([tuple(p) + (.0065,), tuple(p + u * r.uniform(.12, .26)) + (.0065,)], "shield", (.30, .22, .15), None, BARK, sides=4, n=2)          # arrows it stopped
    br, mo = V3(.36, .22, .17), V3(.47, .44, .39); S = s.S                     # the wall it stood in came along on one shoulder
    for y in range(4):
        for a in range(5 - y // 2):
            q = -1.0 + 2.0 * (a + .5 * (y % 2)) / 4.2; c_ = S + V3(.035 + .10 * np.cos(q) * (1 - .16 * y), -.055 + .060 * y, .135 * np.sin(q) * (1 - .14 * y)); f = unit(V3(np.cos(q), .25, np.sin(q))); z = unit(np.cross(f, [0, 1, 0])); s.box(c_, (.050, .026, .036), "arm_r", mix(br, V3(.42, .38, .34), r.random() * .7), STONE, A([z, np.cross(f, z) * -1, f]), chip=.10)
    s.ball(S + V3(.03, .03, 0), (.105, .125, .13), "arm_r", mo * .75, STONE, seg=12, rings=8); return s


def revenant_archer(d, name="revenant_archer"):
    """Thin as its own bow, hooded, wrapped where it came apart, carrying other people's arrows, some of them still in it."""
    cl = V3(.17, .185, .145) if name == "revenant_archer" else A(d["colors"]["cape"])[:3]; s, m = dead(name, d, cl, "none", chest="none", worn=(0, 0), limbs=False); r = s.rng; o = s.palm * MIR; H_ = s.hd; B, tx, hr = s.tr, s.tx, s.hr; lin = V3(.36, .31, .23)
    G = [[H_(np.cos(a) * w_ * 1.16 - bk_, u_ + .14 * np.cos(a), np.sin(a) * w_) for a in np.linspace(a_, 6.283 - a_, 19)] for u_, w_, bk_, a_ in ((2.30, .06, .55, .1), (2.12, .60, .30, .30), (1.75, 1.05, .14, .52), (1.2, 1.24, .08, .66), (.6, 1.22, .10, .72), (.0, 1.28, .14, .66), (-.55, 1.75, .20, .42), (-1.0, 2.25, .25, .30))]; s.shell(G, "head", cl, SKIN, edge=dark(cl, .3), thick=.014, C=np.clip([cl * r.uniform(.82, 1.12) for _ in range(8 * 19)], 0, 1))          # a deep hood with a point that has given up
    s.tube([tuple(H_(-.45, 2.25)) + (.28 * hr,), tuple(H_(-1.0, 2.15)) + (.18 * hr,), tuple(H_(-1.45, 1.6)) + (.03 * hr,)], "head", cl, dark(cl, .3), SKIN, sides=7, n=7); s.cape(cl, .42, 1.15, 1.2); s.skirt(dark(cl, .15), .50, 1.12, 1.); s.skirt(lin * .7, .62, 1.18, 1.)
    s.wrap(B(.15), B(1.30), tx * .86, tx * .98, "torso", lin, 9, .045, loose=.006); s.tube([tuple(B(1.5, .3, -tx * .7)) + (.017,), tuple(B(1.0, 1.12, 0)) + (.017,), tuple(B(.2, .80, tx * .8)) + (.017,)], "torso", (.20, .13, .085), None, SKIN, sides=6, n=12, flat=1.7, up=(0, .3, 1))
    def arrow(p, u, l, bone, fl=True, broken=False): p, u = A(p), unit(u); e = p + u * l; s.tube([tuple(p) + (.0055,), tuple(e) + (.0055,)], bone, (.36, .27, .18), None, BARK, sides=4, n=2); [s.spike(e - u * .10, u * .9 + V3(np.cos(b), 0, np.sin(b)) * .35, .015, .11, bone, (.40, .36, .30), (.22, .18, .15), flat=.2) for b in (0, 2.1, 4.2)] if not broken else s.spike(e, u + r.normal(size=3) * .4, .006, .03, bone, (.62, .50, .34))
    for u_, f_, x_, l, b_ in ((1.28, .95, -.45, .26, 0), (.95, 1.0, .40, .12, 1), (1.22, -1.1, .30, .30, 0), (.70, -1.0, -.45, .22, 0)): arrow(B(u_, f_ * .8, x_ * tx), V3(x_ * .5, .25, f_), l, "torso", broken=bool(b_))          # it never took these out
    arrow(lerp(s.T, s.K, .5) + V3(.03, 0, .02), V3(.7, .3, .6), .16, "thigh_r", broken=True)
    F = V3(0, -1, 0); U = V3(0, .10, 1); bow = [o + U * y * .74 + F * (.19 * (1 - (abs(y) * 1.05) ** 2) - .16 + (.08 if abs(y) > .95 else 0)) for y in (-1., -.8, -.4, 0, .4, .8, 1.)]; s.tube([tuple(p + F * .10) + (.021 if abs(i - 3) < 2 else .011,) for i, p in enumerate(bow)], "hand_l", (.22, .15, .10), (.30, .22, .15), BARK, sides=7, n=22)
    s.tube([tuple(bow[0] + F * .10) + (.0028,), tuple(bow[-1] + F * .10) + (.0028,)], "hand_l", (.62, .56, .44), None, SKIN, sides=4, n=3); [s.wrap(lerp(bow[a], bow[b], .1) + F * .10, lerp(bow[a], bow[b], .8) + F * .10, .021, .019, "hand_l", lin, 5, .016) for a, b in ((2, 3), (4, 5))]
    q = B(1.15, -1.35, .12); u = unit(V3(.45, 1, -.1)); s.cuff(q - u * .26, q + u * .20, .050, .062, "torso", (.20, .13, .09), mirror=False)
    for i in range(8): a = r.normal(size=3) * .022; arrow(q + a * .6, u + r.normal(size=3) * .05, r.uniform(.28, .40), "torso")
    return s


def snuffling(d):
    """A piece of the dark that puts out candles: gaunt, sooty, its head a snuffer's cone with one ember left inside, its hands two fingers and a thumb."""
    s = Man("snuffling", d, surf=SKIN, claws=.01, fore=.75, out=.24, nod=-.25, smooth=True, wide=1.0); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; r = s.rng
    s.trunk(chest=.92, waist=.60, gaunt=True, neck=.55); s.arms(.92, low=dark(c, .3), forearm=.8); q, W, dw = s.fi, s.W_, s.dw; bk = unit(np.cross(dw, V3(1, 0, 0))); bk = bk if bk[2] > 0 else -bk
    s.use(b, SKIN, 0, 1); T = lambda p, w: tuple(p) + (w * q, w * q, w * q); s.add("hand_*", L([T(W - dw * .1 * q, .42), T(W + dw * .7 * q, .52), T(W + dw * 1.1 * q, .40)]), .02)
    for x, sg, ln in ((.30, 1, 1.), (-.05, 1, 1.12), (.12, -1, .85)):                      # thumb and fingers, about to pinch
        a = W + dw * .9 * q + V3(x * q, 0, 0) + bk * .22 * q * sg; e = a + (dw * 1.3 + bk * .85 * sg) * q * ln; f = e + (dw * 1.35 - bk * .35 * sg) * q * ln; g = f + (dw * .62 - bk * .52 * sg) * q * ln; s.add("hand_*", L([T(a - dw * .2 * q, .24), T(e, .20), T(f, .17), T(g, .24), T(g + (dw * .16 - bk * .12 * sg) * q, .12)]), .008)
    s.use(dark(c, .35), SKIN, 0, 1); H = s.H; K, A_ = s.K, s.A; lr = s.lr
    s.add("thigh_*", L([tuple(s.T + V3(0, .02, 0)) + (1.25 * lr,) * 3, tuple(lerp(s.T, K, .5)) + (1.0 * lr,) * 3, tuple(K) + (.85 * lr,) * 3]), .03); s.add("knee_*", L([tuple(K) + (.85 * lr,) * 3, tuple(lerp(K, A_, .5)) + (.62 * lr,) * 3, tuple(A_) + (.42 * lr,) * 3]), .02); s.add("foot_*", L([tuple(A_) + (.44 * lr,) * 3, tuple(A_ + V3(0, -.55 * lr, .9 * lr)) + (.36 * lr, .3 * lr, .3 * lr), tuple(A_ + V3(0, -.7 * lr, 2.4 * lr)) + (.12 * lr, .10 * lr, .10 * lr)]), .015)
    s.use(c, SKIN); s.add("head", Ball(s.hd(-.15, .55), (.52 * s.hr, .62 * s.hr, .52 * s.hr)), .03); s.add("jaw", Ball(s.hd(-.1, .3), (.2 * s.hr,) * 3), .02)
    s.go(.0095, 6000); hr = s.hr; o = s.hd(.10, .10); ax = unit(s.up * .92 - s.fd * .55); f = unit(np.cross(V3(1, 0, 0), ax)); f = f if f[2] > 0 else -f; prof = [(1.28, -.42), (1.32, -.20), (1.20, .20), (.98, .75), (.70, 1.30), (.42, 1.80), (.20, 2.15), (.10, 2.45)]
    iron, seg = k, 22; ring = lambda R, y, dent=0.: [o + (V3(np.cos(a), 0, 0) + f * np.sin(a)) * R * hr * (1 + dent * np.sin(a * 5 + y * 3)) + ax * y * hr for a in np.linspace(0, 6.2832, seg + 1)]
    G = [ring(R, y, .018) for R, y in prof][::-1]; s.shell(G, "head", iron, METAL, edge=light(k, .2), thick=.018, C=np.clip([mix(k, (.10, .085, .08), min(.18 + .7 * abs(np.sin(a * 2.3 + y)) * r.random() + (.35 if y > 4 else 0), .9)) for y in range(len(prof)) for a in range(seg + 1)], 0, 1))
    s.ball(o + ax * 2.6 * hr, .13 * hr, "head", iron, METAL, seg=10, rings=7); s.tube([tuple(p) + (.045 * hr,) for p in ring(1.30, -.42)], "head", light(k, .15), dark(k, .2), METAL, sides=6, n=seg * 2)
    s.ball(s.hd(.95, .10), (.15 * hr, .15 * hr, .12 * hr), "head", (1, 1, 1), surf="eye", seg=9, rings=6)                # the one ember it could not put out
    wax = V3(.72, .62, .42)
    for i in range(12): a = r.uniform(0, 6.28); R0, l = 1.05, r.uniform(.3, .9); at = lambda y: o + (V3(np.cos(a), 0, 0) + f * np.sin(a)) * np.interp(y, [-.42, .2, .75, 1.3, 1.8], [1.33, 1.24, 1.02, .74, .46]) * hr + ax * y * hr; y0 = r.uniform(.3, 1.5); s.tube([tuple(at(y0)) + (.05 * hr,), tuple(at(y0 - l * .6)) + (.045 * hr,), tuple(at(max(y0 - l, -.4))) + (.075 * hr,), tuple(at(max(y0 - l - .1, -.45))) + (.01,)], "head", wax * .8, wax, SLIME, sides=6, n=7)
    B = s.tr; n = 0                                                            # a shroud of soot, in layers, thin as burnt paper at the hem
    for lay, (u_, R_, l0, l1, n_) in enumerate(((.20, 1.15, .72, .95, 12), (.95, 1.28, .60, .90, 13), (1.66, .85, .55, .88, 14))):
        for i in range(n_):
            a = 6.283 * (i + .5 * (lay % 2)) / n_; p = B(u_, np.cos(a) * R_, np.sin(a) * s.tx * R_); s.rag(p, V3(np.cos(a), 0, -np.sin(a)), V3(np.sin(a) * .10, -1, np.cos(a) * .10 - (.12 if np.cos(a) < 0 else 0)), r.uniform(.10, .15), r.uniform(l0, l1), "torso" if lay else "hips", mix(c, (.20, .18, .185), r.random() * .7), (.30, .27, .26), torn=1., nk=5, nr=8, curl=.020)
    for sg in (-1, 1):                                                          # sleeves worn to strings
        M_ = V3(sg, 1, 1)
        for i in range(9): a = r.uniform(0, 6.28); p = lerp(s.S, s.E, r.uniform(.1, 1.)) * M_; s.rag(p, V3(np.cos(a), 0, np.sin(a)), (0, -1, -.1), .09, r.uniform(.22, .42), "arm_" + "lr"[sg > 0], mix(c, (.20, .18, .185), r.random() * .7), (.28, .25, .24), torn=1., nk=4, curl=.015)
    s.shade(mix(b, (.10, .085, .08), .75), s.isin("hand") * ss(.15, -.05, s.P[:, 1] - s.W_[1]) * ss(.0, -.22, s.P[:, 1] - s.W_[1]) * .55); s.shade(b, s.isin("elbow") * ss(s.E[1], s.W_[1], s.P[:, 1]) * .8)
    for i in range(7):                                                        # the ends of the candles it has put out, on a string
        a = -1.15 + 2.3 * i / 6; p = B(1.34 - .20 * np.cos(a), 1.12 + .38 * np.cos(a), np.sin(a) * s.tx * 1.15); l = r.uniform(.045, .10); s.tube([tuple(p) + (.017,), tuple(p + V3(0, -l, .006)) + (.019,)], "torso", b * .92, b, SLIME, sides=8, n=4); s.tube([tuple(p) + (.0035,), tuple(p + V3(0, .035, 0)) + (.003,)], "torso", (.05, .04, .04), None, SKIN, sides=4, n=2)
    return s



RECIPES = {f.__name__: f for f in (rimeclaw, cinder_imp, slag_golem, crag_sentinel, sporecap, thornkin, sandscale_raider, barkhide_treant, rimehide_troll, fen_witch, hoodoo_gargant, revenant, revenant_shieldbearer, revenant_archer, snuffling)}
