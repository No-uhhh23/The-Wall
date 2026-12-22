"""The flesh of the bosses. Their regalia (iron, crowns, shrines, chains, the pieces that break off
stage by stage) still comes from scripts/bosses/boss_look_*.gd and hangs on the same pivots."""
from beast import *
from beasts_quad import Quad, spine_row, TOOTH, NOSE, MOUTH
from beasts_soft import Blob, Worm
from beasts_biped import Man, lerp

L = Loft


def scars(s, n, where, col, ln=(.10, .22), w=.010):
    """Old cuts healed pale: bare welts that follow the skin."""
    m = np.where(where(s.P, s.N))[0]
    for i in s.rng.choice(m, n):
        d = unit(np.cross(s.N[i], s.rng.normal(size=3))); l = s.rng.uniform(*ln); q = s.P - s.P[i]; t = q @ d; bow = .25 * l * (1 - (2 * t / l) ** 2)
        e = np.linalg.norm(q - d * np.clip(t, -l / 2, l / 2)[:, None] - np.cross(s.N[i], d) * (bow * (np.abs(t) < l / 2))[:, None], axis=1); s.shade(col, ss(w * 1.9, w * .7, e))


# ---------------------------------------------------------------- Old Gnasher
def old_gnasher(d):
    s = Quad("old_gnasher", d, hoof=True, nod=-.34, stance=.60, neck_y=.35, limb=1.); hide = V3(.27, .195, .16); bris = V3(.13, .095, .085); s.c["skin"] = hide; s.cr = .0
    s.trunk(hump=.34, tuck=.10, rump=.92, chest=1.12); bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H
    s.add("body", L([(0, y + .95 * by, .02 * bz, .10, .10, .16), (0, y + 1.16 * by, .38 * bz, .16, .13, .20), (0, y + .98 * by, .78 * bz, .13, .12, .18)]), .10)                             # withers
    for i in range(4): z = (.46 - i * .24) * bz; s.add("body", L([(bx * .70, y + .52 * by, z + .05, .025, .035, .035), (bx * 1.0, y - .08 * by, z, .030, .040, .040), (bx * .72, y - .66 * by, z - .06, .025, .035, .035)]), .05)   # slabs over the ribs
    s.neckline(1.12, 1.25, 1.15); s.add("neck", L([(0, y - .30 * by, .92 * bz, .16, .12, .16), tuple(H(-.2 * hz, -.95 * hy)) + (.13, .09, .12)]), .07)                                   # dewlap
    s.limbs(1.30, low=dark(hide, .45), claw=(.12, .10, .10)); s.use(hide, FUR, 0, 0)
    s.add("head", L([R(-.85 * hz, .05 * hy, .84 * hx, .92 * hy, .80 * hy), R(-.15 * hz, .14 * hy, .92 * hx, .86 * hy, .74 * hy), R(.42 * hz, .0 * hy, .66 * hx, .60 * hy, .50 * hy), R(.62 * hz + .45 * sn, -.14 * hy, .47 * hx, .41 * hy, .34 * hy), R(.62 * hz + 1.05 * sn, -.18 * hy, .42 * hx, .36 * hy, .31 * hy)]), .035)
    s.add("head", Ball(H(.05, -.28 * hy, .62 * hx), (.36 * hx, .46 * hy, .46 * hz), s.ang), .035); s.add("head", L([R(.35 * hz, .52 * hy, .16 * hx, .12 * hy, .2 * hy), R(.62 * hz + .75 * sn, .20 * hy, .20 * hx, .12 * hy, .2 * hy)]), .02)       # jowls; the bone of the nose
    for t, u, x, r in ((.62, .02, .58, .055), (.42, -.30, .86, .045), (.80, -.02, .46, .038)): s.add("head", Ball(H(t * hz, u * hy, x * hx), (r * .8, r, r), s.ang), .016)                                       # warts
    for i in range(4): t = .62 * hz + (.30 + .19 * i) * sn; s.use(dark(hide, .4), SKIN); s.add("head", Chain([tuple(H(t, .34 * hy - .03 * i, x * .40 * hx) - s.up * abs(x) ** 2 * .22 * hy) + (.008,) for x in np.linspace(-1, 1, 7)]), .010, cut=True)      # a snarl wrinkles the snout
    s.use(hide, FUR)
    s.add("jaw", L([R(-.05 * hz, -.72 * hy, .58 * hx, .28 * hy, .27 * hy), R(.5 * hz, -.80 * hy, .50 * hx, .20 * hy, .23 * hy), R(.62 * hz + .82 * sn, -.76 * hy, .36 * hx, .16 * hy, .17 * hy)]), .018); s.mouth(.25 * hz, .62 * hz + 1.5 * sn, -.56 * hy, 1.35 * hx, .016, .05 * hy)
    pink = V3(.34, .19, .165); s.use(pink, SKIN); a = .62 * hz + sn; s.add("head", L([R(a - .02, -.15 * hy, .46 * hx, .42 * hy, .35 * hy), R(a + .14 * sn, -.13 * hy, .50 * hx, .45 * hy, .36 * hy)]), .010)
    s.use(NOSE, SKIN); s.add("head", Ball(H(a + .32 * sn, -.10 * hy, .20 * hx), (.125 * hx, .19 * hy, .18 * hx), s.ang), .007, cut=True); s.use(hide, FUR)
    s.eye_at(.46 * hz, .40 * hy, .54 * hx, .105 * hx, (.55, .20, .82), 1.25, "round"); s.ears(-.38 * hz, .74 * hy, .66 * hx, hy * .95, hx * .32, .75, .2, .15); iv = V3(.80, .72, .54); t = .62 * hz + .62 * sn; q = H
    s.tube([tuple(q(t - .03, -.68 * hy, .32 * hx)) + (.048,), tuple(q(t + .03, -.60 * hy, .72 * hx)) + (.052,), tuple(q(t + .13, -.22 * hy, 1.16 * hx)) + (.046,), tuple(q(t + .20, .38 * hy, 1.32 * hx)) + (.032,), tuple(q(t + .17, .98 * hy, 1.18 * hx)) + (.016,), tuple(q(t + .10, 1.28 * hy, .98 * hx)) + (.001,)], "jaw", dark(iv, .38), light(iv, .35), sides=10, n=22, ridge=.06, mirror=True)
    s.tube([tuple(q(t - .10, -.48 * hy, .40 * hx)) + (.030,), tuple(q(t - .07, -.40 * hy, .78 * hx)) + (.031,), tuple(q(t - .03, -.05 * hy, 1.00 * hx)) + (.020,), tuple(q(t - .05, .30 * hy, 1.00 * hx)) + (.001,)], "head", dark(iv, .35), iv, sides=8, n=12, ridge=.06, mirror=True)
    for i in range(6): tt = .30 * hz + i * .062; s.spike(H(tt, -.60 * hy, (.52 - i * .035) * hx), s.up + V3(.1, 0, 0), .014, .055, "jaw", dark(iv, .25), mirror=True); s.spike(H(tt + .03, -.50 * hy, (.54 - i * .035) * hx), -s.up + V3(.1, 0, 0), .013, .045, "head", dark(iv, .25), mirror=True)
    s.at_mouth = H(a, -.5 * hy); s.tail(3, .045, .5, .9); s.go(.0125, 15000); P, N = s.P, s.N
    s.stripes(dark(hide, .4), 9, .35); s.shade((.30, .24, .16), ss(s.y0 * .55, .02, P[:, 1]) * .6); s.shade((.42, .30, .26), s.isin("head") * ss(.35 * hz, .9 * hz, (P - s.P0) @ s.fd) * .5)
    scars(s, 15, lambda P, N: s.isin("body", "neck", "head", "fl_u", "fr_u") & (np.abs(N[:, 0]) > .4), (.52, .36, .30), (.12, .30), .011)
    s.tufts(720, lambda P, N, b: s.isin("body", "neck") * ss(.30, .80, N[:, 1]) * ss(-1.0, .2, P[:, 2] / bz + .35), .27, .015, bris, (.42, .30, .22), lift=.85, seg=4)
    s.tufts(120, lambda P, N, b: s.isin("head") * ss(.45, .9, N[:, 1]) * (P[:, 2] < s.P0[2] + .06), .17, .013, bris, (.40, .28, .2), lift=.8)
    s.tufts(520, lambda P, N, b: s.isin("body", "neck", "fl_u", "fr_u", "hl_u", "hr_u") * ss(.5, .0, N[:, 1]), .13, .014, None, dark(hide, .15), lift=.18)
    s.tufts(150, lambda P, N, b: s.isin("jaw", "neck") * ss(-.1, -.7, N[:, 1]), .19, .013, bris, (.38, .27, .2), lift=.2, flow=lambda p, n: (0, -1, -.3)); s.tufts(40, lambda P, N, b: s.isin("tail2"), .20, .012, bris, lift=.3); return s


# ---------------------------------------------------------------- the Bog Mother
def bog_mother(d):
    s = Blob("bog_mother", d, SLIME); mud, sl, pale = V3(.165, .20, .115), V3(.30, .37, .16), V3(.55, .58, .36); s.c["skin"] = mud * 1.15; s.c["belly"] = sl; R = s.R; r = s.rng; s.cr = 0.; row = s.row
    s.heap(1.20, .95, 10, (.16, .30))
    s.use(mix(mud, sl, .35), SLIME)                                                                 # rolls of flesh, one sagging over the next
    for y0, w, rr, sag in ((1.36, .70, .13, .10), (1.06, .92, .15, .14), (.42, 1.10, .17, .10)):
        for a0, a1 in ((.62, 2.0), (1.8, 3.3)): s.add("body", Chain([tuple(s.q(np.sin(a) * w, y0 - sag * np.sin(a * 2.3 + y0 * 5) - .05, np.cos(a) * w)) + (rr * R * (.75 + .35 * np.sin(a * 3 + y0 * 9)),) for a in np.linspace(a0, a1, 7)]), .09 * R)
    s.use(mix(mud, sl, .6), SLIME)
    for sx in (.32, .60): s.add("face", L([row(sx, .56, .86 - sx * .35, .16, .10, .12), row(sx * 1.1, .34, .98 - sx * .35, .20, .13, .15), row(sx * 1.05, .16, 1.02 - sx * .35, .13, .08, .1)]), .07 * R)                                   # jowls
    s.add("face", Ball(s.q(0, .38, 1.0), (.34 * R, .17 * R, .20 * R)), .09 * R)
    s.maw(.66, .74, 12, .22, .105, .93, (.52, .54, .42), (.10, .025, .03), .16)
    s.use(dark(mud, .3), SLIME); s.add("face", Ball(s.q(.075, 1.04, 1.02), (.035 * R, .05 * R, .10 * R)), .03 * R, cut=True); s.use(mix(mud, sl, .5), SLIME); s.add("face", Ball(s.q(.10, 1.06, .93), (.07 * R, .08 * R, .10 * R)), .05 * R)                       # two slits for a nose
    s.peepers(.34, 1.17, .125, "bar", 1.35, .82); 
    s.go(.020, 15000); P, N = s.P, s.N; s.shade(sl, ss(.1, .9, np.sin(P[:, 0] * 9 + 2 * np.sin(P[:, 1] * 8)) * np.sin(P[:, 2] * 10 + P[:, 1] * 5)) * .55); s.shade(pale, s.isin("mouth") * .22 + s.isin("face") * ss(.75 * R, .2 * R, P[:, 1]) * .35); s.shade((.07, .06, .04), ss(.22, .02, P[:, 1] / R) * .7)
    top = lambda y: (s.isin("body", "face") * ss(-.1, .4, N[:, 2]) * (P[:, 1] > y * R) * (np.linalg.norm((np.abs(P) - s.q(.34, 1.17, .85)) * [1, 1, .4], axis=1) > .27 * R))
    w = top(1.05) * (P[:, 1] < 1.62 * R); used = []                                                 # smaller eyes that opened later, each under its own lid
    for i in r.choice(len(P), 400, p=w / w.sum()):
        if len(used) > 6: break
        p, n = P[i], unit(N[i] + V3(0, 0, .5)); e = r.uniform(.045, .085) * R
        if any(np.linalg.norm(p - u) < .19 * R for u in used): continue
        used.append(p); s.ball(p - n * e * .1, e * 1.45, "face", mix(mud, sl, .6), SLIME, seg=12, rings=8); s.eye(p + n * e * .75, e * .92, n + V3(0, -.1, .3), "face", "bar", mirror=False); x = unit(np.cross([0, 1, 0], n)); u = np.cross(n, x)
        s.tube([tuple(p + n * e * .6 - x * e * 1.35 + u * e * .15) + (e * .22,), tuple(p + n * e * 1.35 + u * e * .75) + (e * .46,), tuple(p + n * e * .6 + x * e * 1.35 + u * e * .15) + (e * .22,)], "face", dark(sl, .25), sl, SLIME, sides=7, n=9, up=tuple(n))
    s.bubbles(75, (.018, .06), mix(sl, pale, .35), lambda P, N: ss(-.3, .5, N[:, 1]) * s.isin("body", "face"))                  # warts
    weed = V3(.20, .30, .11); s.tufts(420, lambda P, N, b: s.isin("body") * ss(.45, .0, N[:, 1]) * (P[:, 1] > .35 * R) * (P[:, 2] < .62 * R), .36, .017, weed, (.36, .42, .18), lift=.10, flow=lambda p, n: (0, -1, 0), kind=SKIN, seg=5, flat=.3)
    s.tufts(260, lambda P, N, b: s.isin("body", "face") * ss(.35, .9, N[:, 1]), .11, .030, (.25, .37, .13), (.42, .52, .22), lift=.5, flat=.25, kind=SKIN); s.tufts(60, lambda P, N, b: s.isin("mouth") * ss(.0, -.6, N[:, 1]), .22, .010, (.40, .46, .22), (.6, .66, .36), lift=.05, flow=lambda p, n: (0, -1, 0), kind=SLIME, seg=5)
    for i in range(13): a = r.uniform(0, 6.28); o = s.q(np.sin(a) * 1.02, .12, np.cos(a) * 1.02); e = s.q(np.sin(a + .3) * 1.55, .03, np.cos(a + .3) * 1.55); s.tube([tuple(o + V3(0, .08, 0)) + (.055,), tuple((o + e) / 2 + V3(0, .05, 0)) + (.036,), tuple(e) + (.004,)], "body", (.22, .155, .10), (.34, .26, .17), BARK, sides=7, n=9, ridge=.12)
    return s


# ---------------------------------------------------------------- Sandmaw
def sandmaw(d):
    s = Worm("sandmaw", d, SKIN, .95, .13); hide, bel, ch, tooth = V3(.50, .32, .19), V3(.74, .58, .38), V3(.29, .165, .115), V3(.92, .85, .68); s.c.update(skin=hide, belly=bel); r = s.rng; R_ = s.r; s.tube_(-.09)
    for key, z in s.keys:                                                                           # soft folds between the rings, pads to grip with
        rr, y = s.rad(z), s.yc(z); s.use(dark(hide, .12), SKIN)
        for q in (.28, .40): s.add(key, L([(0, y, z - s.sp * q - .016, rr * .94, rr * .90, rr * .84), (0, y, z - s.sp * q + .016, rr * .94, rr * .90, rr * .84)]), .02)
        s.use(bel, SKIN)
        for q in (.18, -.16): s.add(key, Chain([(x * rr * .60, y - rr * (.93 - .30 * x * x), z + s.sp * q, rr * (.17 - .06 * x * x)) for x in np.linspace(-1, 1, 7)]), .03)
    s.use(hide, SKIN); s.headed((-.9, .0, .92, .90, .88), (-.3, .0, 1.10, 1.06, 1.02), (.25, .0, 1.12, 1.08, 1.05), (.55, .0, .98, .96, .94)); s.use((.12, .03, .035), SKIN); s.add("head", Ball(s.H(.62, 0), (.80 * R_, .80 * R_, .42 * R_)), .02, cut=True)
    for k in range(8): a = 6.283 * (k + .5) / 8; s.use(dark(hide, .15), SKIN); s.add("head", Ball(s.H(.20, np.sin(a) * 1.05, np.cos(a) * 1.05), (.17 * R_,) * 3), .05, mirror=False)                                  # a knuckle round every eye
    s.go(.0145, 13000); s.ventral(); z = s.P[:, 2]; s.shade(dark(hide, .5), ss(.3, .8, np.sin(z * 15 + 2 * np.sin(s.P[:, 0] * 14))) * ss(-.2, .4, s.N[:, 1]) * .45); s.shade((.80, .68, .46), ss(.35, .1, s.open) * .5)
    for k in range(8): a = 6.283 * (k + .5) / 8; o = V3(np.cos(a), np.sin(a), .35); s.eye(s.H(.26, np.sin(a) * 1.15, np.cos(a) * 1.15), .095 * R_, o, pupil="round", mirror=False)
    for ring in range(3):                                                                            # teeth all the way down the gullet
        n = 18 - ring * 4
        for k in range(n): a = 6.283 * (k + .5 * (ring % 2)) / n; u = V3(np.cos(a), np.sin(a), 0); s.spike(s.H(.60 - ring * .16, 0) + u * R_ * (.88 - ring * .17), -u * .8 + V3(0, 0, .6), R_ * .065, R_ * (.36 - ring * .05), "head", dark(tooth, .2), light(tooth, .3), sides=6)
    for n_, (key, z) in enumerate(s.keys[::-1]):                                                    # lapped plates, split and sand-worn; every third set is regalia, it breaks off
        if n_ % 3 == 1 and n_ < len(s.keys): pass
        else:
            rr, y = s.rad(z), s.yc(z)
            for k in range(5):
                a0 = -1.42 + k * .568; cc = np.clip(ch * r.uniform(.85, 1.25), 0, 1); wear = r.uniform(.7, 1.); K = np.linspace(0, .60, 7); G, C = [], []
                for v in np.linspace(0, 1, 7):
                    for u in K:
                        a = a0 + u * (1 - .10 * v); lift = 1.0 + .13 * v + .05 * np.sin(u / .60 * np.pi); ln = (.60 + .16 * np.sin(u / .60 * np.pi) - .07 * r.random() * (v > .9)) * wear; G.append((np.sin(a) * rr * lift, y + np.cos(a) * rr * lift * .95, z + s.sp * (.46 - 1.10 * v * ln / .76))); C.append(mix(cc * (.7 + .4 * v), (.62, .48, .30), ss(.72, 1., v) * .8))
                G = A(G).reshape(7, 7, 3)[:, ::-1]; s.shell(G, key, cc, CHITIN, thick=.016, C=A(C).reshape(7, 7, 3)[:, ::-1].reshape(-1, 3))
        rr, y = s.rad(z), s.yc(z)
        for x, l in ((0, .95), (.62, .55)): s.spike((x * rr, y + rr * np.cos(x) * .98, z - s.sp * .30), (x * .8, 1, -1.05), .16 * rr, l * rr, key, dark(ch, .15), tooth, bend=(0, -.05 * rr, -.25 * rr), sides=7, n=7, mirror=x > 0)
        s.spike((rr * .95, y - rr * .25, z), (1, .0, -.9), .14 * rr, .70 * rr, key, ch, tooth, bend=(0, -.12 * rr, -.2 * rr), sides=6, n=6, mirror=True)
    e = V3(0, s.yc(s.z0), s.z0 + .05); s.tube([tuple(e) + (.05,), tuple(e + V3(.10, .05, -.20)) + (.040,), tuple(e + V3(.13, .12, -.42)) + (.022,), tuple(e + V3(.06, .20, -.60)) + (.001,)], s.keys[0][0], ch, tooth, CHITIN, sides=7, n=12, mirror=True)      # forked tail
    s.tufts(240, lambda P, N, b: ss(-.55, .1, N[:, 1]) * ~s.isin("head", "jaw"), .12, .006, dark(ch, .2), (.7, .55, .36), lift=.7, flow=lambda p, n: (0, -.3, -1), kind=HORN); return s


# ---------------------------------------------------------------- the lords
class Lord(Man):
    """A two-legged boss, sculpted upright on MobRig's own joints so that the regalia fits; the hunch and
    the hang of the arms are put back in the game ("bend")."""
    def __init__(s, name, d, **o):
        super().__init__(name, d, **{"smooth": False, **o}); sh = s.sh; tx, ty, tz = s.tx, s.ty, s.tz; s.lean = 0.; H = s.H; s.legs = []; p = lambda k, v: s.pivots.__setitem__(k, (s.pivots[k][0], A(v)))
        s.P0 = s.t0 + V3(0, 1.8 * ty, .35 * tz); p("head", s.P0); s.ang = 0.; s.fd, s.up = V3(0, 0, 1), V3(0, 1, 0); p("jaw", s.P0 + V3(0, .15, .30) * s.hr)
        s.S = s.t0 + V3(1.08 * tx, 1.55 * ty, 0); w = .62; s.dw = V3(np.sin(w), -np.cos(w), 0); s.xh = V3(np.cos(w), np.sin(w), 0); s.E = s.S + s.dw * s.al * .5; s.W_ = s.E + s.dw * s.al * .5
        s.T = V3(.55 * tx, H, 0); s.K = s.T - V3(0, s.ll * .5, 0); s.A = V3(s.T[0], s.lr * .95, 0); s.at_mouth = s.hd(1.2, .3)
        for sd, sg in (("l", -1), ("r", 1)):
            m = A([sg, 1, 1]); p("arm_" + sd, s.S * m); p("elbow_" + sd, s.E * m); p("hand_" + sd, (s.W_ + s.dw * .6 * s.fi) * m); p("thigh_" + sd, s.T * m); p("knee_" + sd, s.K * m); p("foot_" + sd, s.A * m)
            s.legs.append(["thigh_" + sd, "knee_" + sd, "foot_" + sd, 0, sg, [float(s.A[0] * sg), 0., 0.]])
        s.meta["bend"] = {"torso": [-s.hu, 0, 0], "arm_l": [.05, 0, -.18], "arm_r": [.05, 0, .18], "elbow_l": [.3, 0, 0], "elbow_r": [.3, 0, 0]}; s.meta["spread"] = {k + sd: [0, 0, w * sg] for k in ("arm_", "elbow_", "hand_") for sd, sg in (("l", -1), ("r", 1))}


def kharzul(d):
    s = Lord("kharzul", d, surf=STONE, cracks=.75, flatpaint=True, wide=1.); slag, iron = V3(.175, .15, .145), V3(.27, .25, .25); s.c["skin"] = slag; s.c["belly"] = light(slag, .05); r = s.rng; B = s.tr; tx, ty, tz = s.tx, s.ty, s.tz
    s.trunk(belly=.20, chest=1.12, waist=.98, neck=1.35); s.arms(1.30, forearm=1.45); s.hands(4, iron, ln=1., grip=("r",)); s.shanks(1.25, toes=3, claw=iron, foot=1.25)
    s.use(dark(slag, .1), STONE, .9)                                                                 # burnt muscle bunched under a crust
    s.add("torso", L([s.r(1.05, -.5, .5, .5, x=.0), s.r(1.5, -.55, .8, .55, x=.0), s.r(1.75, -.30, .5, .4, x=.0)]), .06); s.add("arm_*", Ball(lerp(s.S, s.E, .25) + V3(.45 * s.ar, 0, .1 * s.ar), (1.0 * s.ar, 1.5 * s.ar, 1.15 * s.ar)), .04); s.add("elbow_*", Ball(lerp(s.E, s.W_, .30) + V3(.45 * s.ar, 0, 0), (.85 * s.ar, 1.4 * s.ar, 1.0 * s.ar)), .035)
    for k in range(2): s.add("torso", L([s.r(.30 + k * .28, .50, .10, .16, x=.84), s.r(.36 + k * .28, .10, .10, .16, x=1.0)]), .04)
    s.skull(.12, 1.3, 1.2, 1.1, 1.1); s.lips(1.0, .40, .16, 4, .14)
    s.go(.0135, 14000, s.fi * 1.3); P, N = s.P, s.N; s.shade((.10, .085, .08), ss(.2, .9, N[:, 1]) * .55); s.shade((.55, .16, .05), ss(.45, .1, s.open) * .55)
    s.rocks(95, lambda P, N, b: (s.isin("torso") * ss(.35, -.2, N[:, 2]) * (P[:, 1] > s.H + .1) + s.isin("arm") * .9 + s.isin("elbow") * .5 + s.isin("thigh") * .5) * ss(-.7, -.1, N[:, 1]), (.05, .13), slag, -.12)
    s.rocks(26, lambda P, N, b: s.isin("hand", "foot", "knee") * ss(-.2, .4, N[:, 2]) * ss(-.4, .2, N[:, 1]), (.03, .06), dark(slag, .15), .05); return s


def hrimgar(d):
    s = Lord("hrimgar", d, surf=SKIN, cracks=.18, claws=1.2); sk, ice = V3(.43, .52, .65), V3(.60, .80, .95); s.c["skin"] = sk; s.c["belly"] = light(sk, .18); r = s.rng; B = s.tr; tx, ty, tz, hr = s.tx, s.ty, s.tz, s.hr
    s.trunk(belly=.04, chest=1.08, waist=.80, neck=1.25); s.arms(1.18, low=dark(sk, .25), forearm=1.25); s.hands(4, ice, low=dark(sk, .3)); s.shanks(1.18, low=dark(sk, .25), toes=4, claw=ice, foot=1.15)
    s.use(sk, SKIN)
    for k in range(3): s.add("arm_*", L([tuple(lerp(s.S, s.E, .1) + V3((k - 1) * .7, .3, .75) * s.ar) + (.10 * s.ar,) * 3, tuple(lerp(s.S, s.E, .75) + V3((k - 1) * .5, 0, .95) * s.ar) + (.12 * s.ar,) * 3]), .03)                 # sinews
    s.add("elbow_*", L([tuple(lerp(s.E, s.W_, .1) + V3(.2, 0, .85) * s.ar) + (.13 * s.ar,) * 3, tuple(lerp(s.E, s.W_, .9) + V3(-.1, 0, .55) * s.ar) + (.10 * s.ar,) * 3]), .03)
    s.skull(.20, 1.5, 1.15, 1.02, 1.25); s.use(dark(sk, .2), SKIN)
    s.add("head", Ball(s.hd(.72, .40, .62), (.24 * hr, .20 * hr, .22 * hr)), .05, cut=True)                                                       # starved cheeks
    for k in range(3): s.add("head", Chain([tuple(s.hd(.80 - .10 * k - .25 * x * x, 1.12 + .13 * k, x * .55)) + (.018 * hr / .24,) for x in np.linspace(-1, 1, 7)]), .012, cut=True)
    s.use(sk, SKIN); s.nose(1.10, .50, .16, .13); s.look(.72, .74, .34, .135, 1.25, None, (.03, .04, .07)); s.lips(1.12, .40, .16, 5, .17, tusk=.55)
    s.go(.0125, 14000, s.fi * 1.7); P, N = s.P, s.N; s.shade((.78, .88, .96), ss(.3, .9, N[:, 1]) * .55); s.shade((.22, .27, .42), s.isin("hand", "foot") * .55 + ss(.45, .1, s.open) * .4)
    vein = np.abs(np.sin(P[:, 1] * 13 + 3 * np.sin(P[:, 0] * 9)) + .6 * np.sin(P[:, 2] * 17 + P[:, 1] * 7)); s.shade((.25, .38, .62), ss(.10, .02, vein) * s.isin("arm", "elbow", "torso", "thigh", "knee") * .6)
    fur = V3(.78, .79, .82); win = lambda P: (P[:, 2] > .45 * tz) & (np.abs(P[:, 0]) < .62 * tx) & (P[:, 1] < s.t0[1] + 1.62 * ty)
    s.tufts(1050, lambda P, N, b: s.isin("torso", "arm") * ss(s.t0[1] + 1.10 * ty, s.t0[1] + 1.5 * ty, P[:, 1]) * ~win(P) * (np.linalg.norm(P - s.P0, axis=1) > .8 * hr) * (P[:, 1] > s.S[1] - 1.1 * s.ar), .27, .024, dark(fur, .30), light(fur, .55), lift=.55, flow=lambda p, n: (p[0] * .5, -1, n[2] * .4), seg=4)       # the mantle
    s.tufts(170, lambda P, N, b: s.isin("elbow", "knee") * ss(.1, .8, -N[:, 2]), .15, .015, dark(fur, .25), light(fur, .4), lift=.3, flow=lambda p, n: (0, -1, -.3)); s.tufts(110, lambda P, N, b: s.isin("head") * ss(.35, .9, N[:, 1] - N[:, 2] * .9) * (P[:, 2] < s.P0[2] + .1 * hr), .30, .017, dark(fur, .2), light(fur, .5), lift=.3, flow=lambda p, n: (p[0] * 1.2, -.6, -1), seg=4)
    s.tufts(120, lambda P, N, b: s.isin("jaw") * ss(.3, -.3, N[:, 1]), .22, .014, dark(fur, .15), light(fur, .6), lift=.15, flow=lambda p, n: (0, -1, .15), seg=4)
    for i in s.pick(46, lambda P, N, b: s.isin("arm", "elbow", "thigh", "knee") * ss(.1, .8, np.abs(N[:, 0]))): s.crystal(P[i], N[i] + V3(0, .5, 0), .016, r.uniform(.04, .10), s.dom[i], ice)
    return s


def rootwarden(d):
    s = Lord("rootwarden", d, surf=BARK, cracks=.30, claws=0, smooth=True, flatpaint=True); bark, pale, moss, bone = V3(.30, .22, .165), V3(.46, .36, .26), V3(.28, .40, .16), V3(.80, .75, .62); s.c["skin"] = bark; r = s.rng; B = s.tr; tx, ty, tz, hr = s.tx, s.ty, s.tz, s.hr
    s.use(bark, BARK, .3, 0); s.add("hips", Ball((0, s.H, 0), (.80 * tx, .50 * ty, .80 * tz)), .05); s.add("torso", L([s.r(-.05, -.35, .55, .45), s.r(.6, -.62, .34, .30), s.r(1.2, -.62, .55, .36), s.r(1.62, -.12, .95, .72), s.r(1.92, .10, .45, .5)]), .05)                      # a spine of old wood under a heavy crown
    s.add("torso", L([s.r(1.55, .0, .55, .6, x=.35), s.r(1.62, .0, .35, .50, x=.95)]), .06)
    for k in range(17):                                                                             # the braided cage; light leaks between the roots
        a = 6.283 * k / 17; tw = .8 if k % 2 else -.65; w = r.uniform(.055, .105); s.use(mix(bark, pale, r.uniform(0, .45)), BARK, .25); wide = lambda v: .66 + .42 * np.sin(min(v * 1.1, 1) * np.pi * .62)
        s.add("torso", L([tuple(B(-.08 + v * 1.78, np.cos(a + tw * v) * wide(v), np.sin(a + tw * v) * tx * wide(v))) + (tx * w * (1.35 - .5 * v) * (1 + .18 * np.sin(v * 9 + k)),) * 3 for v in np.linspace(0, 1, 7)]), .022, mirror=False)
    s.arms(1.15, low=dark(bark, .15), forearm=1.30); s.hands(4, claw=False, low=dark(bark, .1), ln=1.65); s.shanks(1.22, low=dark(bark, .1), foot=1.15, flat=True)
    X = lambda a, q: V3(np.sin(a), 0, np.cos(a)) * q
    for sd in range(4):
        q = sd * 1.6; s.use(mix(bark, pale, .15 * sd), BARK, .1)
        s.add("arm_*", L([tuple(lerp(s.S, s.E, t) + X(q + t * 2.4, s.ar * 1.18)) + (s.ar * (.30 - .06 * t),) * 3 for t in (0, .35, .7, 1)]), .016); s.add("elbow_*", L([tuple(lerp(s.E, s.W_, t) + X(q + 1 + t * 2.6, s.ar * (1.42 - .55 * t))) + (s.ar * (.30 - .08 * t),) * 3 for t in (0, .35, .7, 1.1)]), .016)
        s.add("thigh_*", L([tuple(lerp(s.T, s.K, t) + X(q + t * 1.8, s.lr * 1.32)) + (s.lr * .28,) * 3 for t in (0, .5, 1)]), .018); s.add("knee_*", L([tuple(lerp(s.K, s.A, t) + X(q + .8 + t * 1.8, s.lr * (1.1 - .15 * t))) + (s.lr * .26,) * 3 for t in (0, .5, 1)]), .016)
    a_ = V3(s.A[0], 0, s.A[2])
    for i in range(9): a = -2.7 + 5.4 * i / 8; q = X(a, 1); l = s.lr * r.uniform(2.3, 3.4); s.use(dark(bark, .1 * (i % 3)), BARK, 0, 1); s.add("foot_*", L([tuple(a_ + V3(0, s.lr * 1.0, 0) + q * s.lr * .4) + (s.lr * .40,) * 3, tuple(a_ + V3(0, s.lr * .42, 0) + q * l * .6) + (s.lr * .27,) * 3, tuple(a_ + V3(0, .02, 0) + q * l) + (s.lr * .09,) * 3]), .02, floor=True)
    s.use(moss, SKIN, 0, 0); s.add("arm_*", Ball(s.S + V3(.3 * s.ar, .35 * s.ar, 0), (1.85 * s.ar, 1.75 * s.ar, 1.9 * s.ar)), .05)
    s.use(bone, HORN, 0, 0); hd = s.hd                                                              # the stag's skull, with roots holding on to it
    s.add("head", L([s.R(-.40, .78, .46, .46, .42), s.R(.10, .82, .66, .52, .46), s.R(.62, .62, .54, .42, .36), s.R(1.05, .38, .36, .32, .26), s.R(1.55, .16, .28, .24, .20), s.R(1.98, .0, .23, .18, .14)]), .03)
    s.add("head", L([s.R(.80, .92, .10, .10, x=.34), s.R(.40, 1.02, .13, .12, x=.58), s.R(-.02, .80, .12, .14, x=.70)]), .02); s.add("head", L([s.R(.90, .40, .08, .10, x=.38), s.R(.45, .44, .11, .12, x=.64), s.R(-.05, .50, .09, .11, x=.66)]), .02)          # brow ridge, cheek arch
    s.use((.05, .045, .04), HORN); s.add("head", Ball(hd(.46, .70, .60), (.23 * hr, .22 * hr, .25 * hr)), .015, cut=True); s.add("head", L([s.R(1.45, .32, .07, .09, x=.10), s.R(1.95, .16, .08, .09, x=.09)]), .012, cut=True); s.add("head", Ball(hd(.95, .60, .32), (.10 * hr, .07 * hr, .2 * hr)), .012, cut=True); s.use(bone, HORN)
    s.add("jaw", L([s.R(-.05, .18, .10, .16, .16, x=.50), s.R(.55, -.10, .09, .13, .15, x=.36), s.R(1.15, -.18, .09, .10, .11, x=.19), s.R(1.75, -.20, .10, .09, .09, x=.05)]), .02)
    for k in range(4): s.use(mix(bark, pale, .1 * k), BARK, 0); s.add("head", L([s.R(-.65, .10 + k * .34, .15, .15, x=.42), s.R(-.10, .28 + k * .30, .12, .12, x=.76 - .06 * k), s.R(.42 + .10 * k, .30 + k * .34, .04, .04, x=.66 - .13 * k)]), .02)
    s.use(bark, BARK); s.add("head", Ball(hd(-.45, .60), (.74 * hr, .80 * hr, .55 * hr)), .04)
    s.go(.0135, 15000, s.fi * 2.3); P, N = s.P, s.N; s.eye(hd(.42, .70, .52), .13 * hr, (.75, .1, .65), pupil=None); s.shade(dark(bone, .45), (s.code // 16 == HORN) * ss(.5, .1, s.open) * .8); wood = s.code // 16 == BARK; s.shade(moss, wood * ss(.35, .85, N[:, 1]) * .8); s.shade((.16, .11, .08), wood * ss(.5, .1, s.open) * .6)
    for i in range(6): t = .75 + i * .14; s.spike(hd(t, .20 - .11 * i * .8, .40 - .035 * i), (.05, -1, .05), .045 * hr, .17 * hr, "head", bone, mirror=True); s.spike(hd(t + .06, -.06 - .012 * i, .32 - .028 * i), (.05, 1, 0), .04 * hr, .13 * hr, "jaw", bone, mirror=True)
    s.tufts(900, lambda P, N, b: (s.isin("arm") * (P[:, 1] > s.S[1] - 1.2 * s.ar) + s.isin("torso") * (P[:, 1] > s.t0[1] + 1.35 * ty)) * ss(-.3, .4, N[:, 1]), .10, .024, moss, light(moss, .38), lift=.6, jitter=.7, flat=.3, kind=SKIN)
    s.tufts(330, lambda P, N, b: s.isin("torso", "arm") * (P[:, 1] > s.t0[1] + 1.2 * ty) * ss(.35, -.4, N[:, 2]), .50, .017, dark(moss, .25), light(moss, .25), lift=.12, flow=lambda p, n: (0, -1, -.12), kind=SKIN, seg=5, flat=.3); s.tufts(110, lambda P, N, b: s.isin("elbow", "hand", "thigh") * ss(.2, -.5, N[:, 1]) + s.isin("elbow") * .3, .24, .011, moss, light(moss, .3), lift=.1, flow=lambda p, n: (0, -1, 0), kind=SKIN, seg=4)
    s.tufts(46, lambda P, N, b: s.isin("jaw") * ss(.0, -.6, N[:, 1]), .30, .012, moss, light(moss, .3), lift=.05, flow=lambda p, n: (0, -1, 0), kind=SKIN, seg=5); return s


RECIPES = {f.__name__: f for f in (old_gnasher, bog_mother, sandmaw, kharzul, hrimgar, rootwarden)}
