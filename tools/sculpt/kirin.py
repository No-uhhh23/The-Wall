"""The kirin: a deer-dragon. Horse-like trunk and limbs, a fine dragon-deer
head with antlers and barbels, scales down the back, a flowing mane, tufts
behind the legs and an ox tail with a plume."""
import sys
from sculpt import *

rng = np.random.default_rng(7)


def mirror_rows(rows): return [[-r[0]] + list(r[1:]) for r in rows]


def make():
    a = Animal("kirin"); L = Loft
    # ---- joints (right side; the left is mirrored) --------------------------
    piv = a.pivot
    piv("body", "", (0, 1.11, 0))
    piv("neck", "body", (0, 1.30, .42)); piv("neck1", "neck", (0, 1.68, .72)); piv("head", "neck1", (0, 2.00, .90))
    piv("jaw", "head", (0, 1.89, .95))
    FL = [(.175, 1.08, .47), (.18, .90, .31), (.165, .47, .345), (.16, .17, .325), (.16, .085, .375)]
    HL = [(.15, 1.20, -.49), (.185, .91, -.30), (.165, .56, -.665), (.16, .18, -.645), (.16, .085, -.595)]
    for s, sg in (("l", -1), ("r", 1)):
        for tag, J in (("f", FL), ("h", HL)):
            par = "body"
            for i, key in enumerate(["0", "1", "2", "_foot", "_hoof"]):
                k = tag + s + key; piv(k, par, (sg * J[i][0], J[i][1], J[i][2])); par = k
    T = [(0, 1.37, -.74), (0, 1.27, -.93), (0, 1.08, -1.05), (0, .86, -1.10)]
    par = "body"
    for i, t in enumerate(T): piv("tail%d" % i, par, t); par = "tail%d" % i

    add = a.add
    # ---- trunk: rows are x, y, f, half width, up, down -----------------------
    add("body", L([(0, 1.17, -.80, .07, .10, .12), (0, 1.17, -.70, .155, .205, .21), (0, 1.21, -.52, .205, .26, .24), (0, 1.20, -.30, .205, .235, .22),
                   (0, 1.15, -.05, .235, .25, .29), (0, 1.13, .15, .24, .295, .335), (0, 1.15, .32, .205, .345, .36), (0, 1.15, .46, .165, .29, .28), (0, 1.14, .57, .10, .18, .17)]), .05)
    add("body", L([(.03, 1.40, -.55, .05, .05, .04), (.045, 1.395, -.25, .055, .035, .05), (.04, 1.395, .05, .05, .035, .05), (.03, 1.45, .28, .04, .05, .05)]), .05)   # back muscle
    add("body", Ball((.115, 1.27, -.47), (.115, .165, .235), .15), .06)       # gluteal
    add("body", Ball((.055, 1.02, .50), (.08, .12, .12), -.4), .05)            # breast
    add("body", Ball((.13, 1.10, .02), (.125, .24, .30)), .08)                 # rib cage
    # ---- neck: deep at the chest, fine at the throat, arched -----------------
    add("neck", L([(0, 1.22, .34, .15, .235, .26), (0, 1.40, .52, .122, .205, .215), (0, 1.60, .675, .096, .158, .155), (0, 1.80, .79, .08, .128, .12)]), .07)
    add("neck1", L([(0, 1.70, .735, .087, .142, .135), (0, 1.88, .83, .077, .118, .112), (0, 2.00, .90, .073, .10, .10)]), .05)
    add("neck", L([(.075, 1.10, .50, .03, .04, .04), (.072, 1.40, .62, .028, .035, .035), (.055, 1.70, .80, .02, .03, .03)]), .045)   # neck strap muscle
    # ---- shoulder and fore limb ----------------------------------------------
    add("body", L([(.115, 1.42, .235, .035, .07, .07), (.155, 1.27, .33, .05, .105, .10), (.175, 1.09, .465, .055, .075, .075)]), .05)   # blade
    add("f*0", L([(.15, 1.25, .25, .045, .08, .09), (.175, 1.08, .275, .058, .10, .09), (.18, .93, .285, .05, .06, .06)]), .05)            # triceps
    add("f*0", L([(.175, 1.08, .47, .065, .07, .075), (.183, .97, .38, .062, .075, .075), (.18, .90, .31, .055, .07, .065)]), .05)        # upper arm
    add("f*1", L([(.178, .94, .31, .055, .075, .08), (.18, .80, .325, .062, .077, .08), (.173, .64, .338, .047, .056, .057), (.166, .52, .345, .035, .037, .039), (.165, .47, .345, .040, .043, .043)]), .035)
    add("f*1", Ball((.165, .475, .368), (.034, .045, .026)), .02)               # knee cap
    add("f*1", Ball((.166, .478, .305), (.02, .032, .02)), .02)                 # pisiform
    add("f*2", L([(.165, .46, .343, .036, .038, .040), (.163, .40, .338, .027, .027, .034), (.161, .28, .33, .026, .026, .034), (.16, .205, .325, .031, .032, .038), (.16, .17, .325, .033, .036, .04)]), .02)
    # ---- hind limb -------------------------------------------------------------
    add("h*0", L([(.135, 1.24, -.50, .085, .17, .17), (.165, 1.07, -.42, .088, .165, .15), (.183, .93, -.315, .068, .095, .095)]), .06)  # thigh
    add("h*0", L([(.095, 1.22, -.70, .065, .10, .09), (.14, 1.02, -.66, .065, .09, .085), (.165, .87, -.57, .048, .07, .06), (.17, .78, -.52, .03, .04, .035)]), .05)   # hamstrings
    add("h*0", Ball((.165, .90, -.46), (.05, .11, .11)), .05)
    add("h*0", Ball((.188, .925, -.275), (.04, .05, .04)), .03)                # stifle
    add("h*1", L([(.182, .92, -.32, .06, .09, .095), (.18, .80, -.43, .056, .07, .078), (.171, .68, -.555, .038, .043, .048), (.166, .59, -.645, .035, .04, .04), (.165, .56, -.665, .036, .043, .043)]), .035)
    add("h*1", L([(.168, .80, -.55, .014, .018, .018), (.165, .67, -.67, .012, .013, .013), (.165, .615, -.715, .02, .022, .022)]), .02)  # Achilles tendon
    add("h*1", L([(.172, .82, -.50, .022, .05, .05), (.167, .70, -.61, .017, .045, .045), (.165, .62, -.68, .016, .03, .03)]), .02)
    add("h*2", L([(.165, .62, -.715, .024, .026, .03), (.165, .56, -.685, .035, .045, .045), (.163, .48, -.665, .031, .036, .036), (.161, .34, -.655, .027, .028, .034), (.16, .22, -.648, .031, .032, .038), (.16, .18, -.645, .034, .037, .041)]), .02)
    # ---- pasterns and cloven hooves ---------------------------------------------
    for t, f in (("f", .325), ("h", -.645)):
        foot = t + "*_foot"
        add(foot, L([(.16, .17, f, .030, .032, .034), (.16, .12, f + .032, .029, .028, .030), (.16, .08, f + .055, .034, .033, .035)]), .015)
        add(foot, Ball((.135, .155, f - .042), (.011, .022, .012)), .01); add(foot, Ball((.185, .155, f - .042), (.011, .022, .012)), .01)   # dew claws
        for x in (-1, 1):
            add(t + "*_hoof", L([(.16 + x * .019, .078, f + .052, .021, .040, .038), (.16 + x * .024, .035, f + .066, .026, .052, .046), (.16 + x * .027, -.012, f + .08, .029, .066, .052)]), .006, floor=True)
    # ---- head --------------------------------------------------------------------
    P0, ang = A([0, 2.02, .90]), -.66
    fd, up = A([0, np.sin(ang), np.cos(ang)]), A([0, np.cos(ang), -np.sin(ang)])
    H = lambda t, u, x=0.: tuple(P0 + fd * t + up * u + A([x, 0, 0]))
    R = lambda t, u, w, ru, rd, x=0.: H(t, u, x) + (w, ru, rd)
    add("head", L([R(-.03, .0, .062, .07, .075), R(.07, .005, .078, .085, .10), R(.17, .0, .078, .082, .105), R(.29, -.005, .056, .066, .078), R(.41, -.012, .045, .050, .050), R(.50, -.018, .046, .046, .044), R(.555, -.024, .036, .034, .034)]), .03)
    add("jaw", L([R(.15, -.075, .045, .03, .03), R(.30, -.072, .034, .026, .022), R(.43, -.066, .030, .022, .018), R(.515, -.062, .027, .02, .016)]), .016)
    add("head", Ball(H(.115, -.05, .052), (.030, .068, .072), ang), .025)         # cheek
    add("head", L([R(.085, .075, .022, .018, .02, .058), R(.14, .072, .026, .018, .02, .069), R(.19, .054, .02, .014, .016, .066), R(.225, .03, .012, .010, .012, .06)]), .014)   # brow
    add("head", L([R(.18, .062, .022, .018, .02), R(.32, .050, .019, .016, .02), R(.45, .030, .020, .014, .02)]), .025)    # bridge of the nose
    add("head", L([R(.205, .0, .014, .012, .014, .062), R(.30, .004, .010, .010, .012, .050)]), .02)                       # cheekbone
    add("head", Ball(H(.505, .012, .030), (.017, .020, .026), ang), .016)                                                  # nostril wing
    add("head", Ball(H(.158, .034, .080), (.018, .024, .031), ang), .012, cut=True)                                        # eye socket
    add("head", Ball(H(.527, .014, .041), (.012, .008, .014), ang), .006, cut=True)                                        # nostril
    add("head", L([R(.30, -.040, .10, .0035, .0035), R(.42, -.044, .10, .004, .004), R(.60, -.050, .10, .004, .004)]), .006, cut=True)   # mouth
    a.eyes = [(H(.160, .034, .0575), .0245)]
    # ---- tail dock ----------------------------------------------------------------
    for i in range(4):
        p, q = T[i], T[i + 1] if i < 3 else (0, .74, -1.10)
        r0, r1 = .052 - i * .009, .052 - (i + 1) * .009
        if i == 0: p = (0, 1.36, -.70)
        add("tail%d" % i, L([p + (r0, r0, r0), q + (r1, r1, r1)]), .03)

    P_, N_, I_, cav = a.build(hi=(.36, 2.2, 1.5), lo=(-.02, -.03, -1.2))
    B, W = a.weights(P_)
    x, y, f = np.abs(P_[:, 0]), P_[:, 1], P_[:, 2]
    ss = lambda a0, b0, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a0) / (b0 - a0), 0, 1))
    keys = list(a.pivots); dom = np.array(keys)[B[:, 0]]
    isin = lambda *pre: np.array([k.startswith(pre) for k in dom])
    leg = isin("f", "h") & ~isin("head")
    ht = (P_ - P0) @ fd; hu = (P_ - P0) @ up
    head = isin("head", "jaw"); neck = isin("neck")
    # the neck's own axis, to tell throat from crest
    ax = spline([(1.22, .34), (1.40, .52), (1.60, .675), (1.80, .79), (2.0, .90)], 60)
    di = ((P_[:, None, 1:] - ax[None]) ** 2).sum(2).argmin(1) if len(P_) < 4e5 else None
    tn = np.gradient(ax, axis=0); tn /= np.linalg.norm(tn, axis=1)[:, None]
    nside = (P_[:, 1] - ax[di, 0]) * tn[di, 1] - (P_[:, 2] - ax[di, 1]) * tn[di, 0]
    throat = np.where(neck, ss(.0, -.13, nside), 0)
    belly = ss(1.04, .86, y) * ~leg * ~head * ~isin("tail") + throat
    belly = np.maximum(belly, isin('body') * ss(.42, .53, f) * ss(.15, .07, x) * ss(1.42, 1.30, y))
    belly = np.maximum(belly, np.where(head, ss(-.035, -.085, hu), 0))
    belly = np.maximum(belly, np.where(leg, ss(.165, .10, x) * ss(.6, .85, y), 0))
    legs = np.where(leg | isin("body"), ss(.80, .42, y), 0)
    eye = np.linalg.norm(np.abs(P_) * [1, 0, 0] + P_ * [0, 1, 1] - A(a.eyes[0][0]), axis=1)
    muzzle = np.maximum(np.where(head, ss(.36, .50, ht), 0), ss(.048, .034, eye))
    hoof = np.where(isin("fl_hoof", "fr_hoof", "hl_hoof", "hr_hoof"), ss(.092, .078, y), 0)
    for i in range(3): nb = None
    # scales: the back, the sides of the neck, shoulder and haunch, the brow of the nose
    sc = np.where(neck, ss(-.10, -.02, nside), 0) + np.where(head, ss(.02, .05, hu) * .8, 0)
    sc = np.maximum(sc, np.where(~neck & ~head, ss(1.02, 1.22, y) , 0)); sc = np.maximum(sc, np.where(leg, ss(.78, 1.0, y), 0))
    sc = np.maximum(sc, isin("tail") * 1.); sc *= (1 - hoof)
    arc = np.where(neck | head, nside, 0)
    U = np.where(neck, di * .0165, np.where(head, .95 + ht, -f + .0))     # along
    V = np.where(neck, nside * 1.15, np.where(head, hu * 1.2, (1.45 - y) + x * .35))   # around
    hide = dict(P=P_, N=N_, I=I_, C=np.stack([np.clip(belly, 0, 1), legs, muzzle, cav], 1), UV=np.stack([U, V], 1), UV2=np.stack([sc, hoof], 1), B=B, W=W)

    # ---- ears ---------------------------------------------------------------------
    hornl, hairl = [], []
    def both(lst, rows, bones, shade, **kw):
        lst.append((rows, bones, shade, kw)); lst.append((mirror_rows(rows), bones, shade, kw))
    ear = [H(.035, .06, .062) + (.016,), H(.005, .095, .10) + (.033,), H(-.045, .125, .15) + (.034,), H(-.12, .135, .205) + (.018,), H(-.165, .13, .23) + (.002,)]
    a.ear = ear
    # ---- antlers ---------------------------------------------------------------------
    beam = [H(.075, .07, .043) + (.021,), H(.045, .15, .062) + (.018,), H(-.04, .26, .105) + (.0165,), H(-.15, .36, .165) + (.0145,), H(-.235, .48, .195) + (.011,), H(-.25, .61, .175) + (.002,)]
    both(hornl, beam, {"head": 1}, 1.0, sides=8, n=22)
    both(hornl, [H(.052, .135, .058) + (.0135,), H(.10, .205, .075) + (.011,), H(.135, .30, .075) + (.0015,)], {"head": 1}, 1.0, sides=7, n=9)
    both(hornl, [H(-.085, .30, .128) + (.012,), H(-.055, .39, .16) + (.0095,), H(-.05, .49, .155) + (.0015,)], {"head": 1}, 1.0, sides=7, n=9)
    both(hornl, [H(-.195, .41, .182) + (.0105,), H(-.28, .45, .225) + (.008,), H(-.37, .52, .235) + (.0015,)], {"head": 1}, 1.0, sides=7, n=9)

    # ---- mane: big S-shaped locks, longest at the crest, in two layers -------------------
    crest = spline([(1.50, .30), (1.575, .41), (1.70, .535), (1.85, .655), (1.985, .77), (2.085, .865), (2.11, .95)], 80)   # y, f along the top line
    ct = np.gradient(crest, axis=0); ct /= np.linalg.norm(ct, axis=1)[:, None]
    for k in range(96):
        t = (k + rng.random()) / 96; i = int(t * 79); c, d = crest[i], ct[i]; bk = A([d[1], -d[0]])            # out of the crest
        if bk[0] < 0: bk = -bk
        ln = (.24 + .27 * np.sin(np.pi * min(t * 1.02, 1)) ** .8) * rng.uniform(.8, 1.2); sx = (1 if k % 2 else -1) * rng.uniform(.3, 1.)
        out = bk; down = -d
        q = lambda o, w, x: (x, c[0] + out[0] * o + down[0] * w, c[1] + out[1] * o + down[1] * w)
        wv = rng.uniform(.6, 1.2)
        rows = [q(-.03, 0, sx * .012) + (.020,), q(.05 * wv, .03, sx * .03) + (.027,), q(.085 * wv, ln * .33, sx * .065) + (.025,), q(.045 * wv, ln * .68, sx * .10) + (.017,), q(.085 * wv, ln * 1.05, sx * .115) + (.001,)]
        b = {"neck": max(0, 1 - t * 1.9), "neck1": min(t * 1.9, max(0, (1.02 - t) * 3), 1), "head": max(0, (t - .82) * 5)}
        hairl.append((rows, {k_: v for k_, v in b.items() if v > 0} or {"head": 1}, rng.uniform(.75, 1.1), dict(sides=5, n=11, up=(1, 0, 0), flat=1.9)))
    for k in range(13):                                                  # forelock, swept back over the poll
        sx = rng.uniform(-1, 1); ln = rng.uniform(.8, 1.2)
        hairl.append(([H(.075 - abs(sx) * .03, .07, sx * .03) + (.014,), H(.085, .115 + .02 * ln, sx * .045) + (.019,), H(.02, .15 * ln, sx * .07) + (.015,), H(-.10 * ln, .15 * ln, sx * .10) + (.001,)], {"head": 1}, rng.uniform(.8, 1.1), dict(sides=5, n=9, up=(1, 0, 0), flat=.6)))
    for k in range(30):                                                  # beard, from chin and jaw, streaming down and back
        u_ = rng.random(); t = .16 + u_ * .33; ln = (.10 + .13 * u_) * rng.uniform(.75, 1.2); x_ = rng.uniform(-1, 1)
        p = A(H(t, -.075, x_ * .02)); w_ = rng.uniform(.6, 1.2)
        rows = [tuple(p) + (.010,), tuple(p + A([x_ * .012, -.38 * ln, -.10 * ln])) + (.0125,), tuple(p + A([x_ * .018, -.75 * ln, -.34 * ln * w_])) + (.009,), tuple(p + A([x_ * .012, -1.1 * ln, -.42 * ln * w_])) + (.0008,)]
        hairl.append((rows, {"jaw": 1}, rng.uniform(.8, 1.1), dict(sides=5, n=8, up=(1, 0, 0), flat=.7)))
    # barbels from the upper lip
    both(hornl, [H(.475, -.015, .040) + (.0085,), H(.50, .01, .085) + (.0078,), H(.47, .035, .15) + (.0062,), H(.36, -.01, .20) + (.0045,), H(.27, -.10, .215) + (.0032,), H(.22, -.13, .25) + (.0008,)], lambda l: {"head": 1}, 1.1, sides=6, n=16)
    # tufts behind elbows, knees, hocks and fetlocks
    def tuft(bone, at, ln, r, n, back=.75):
        for k in range(n):
            o = rng.uniform(-1, 1); L_ = ln * rng.uniform(.7, 1.15); p = A(at) + A([o * .016, rng.uniform(-.05, .05), 0])
            rows = [tuple(p) + (r * .8,), tuple(p + A([o * .012, -.12, -.32 * back]) * L_) + (r,), tuple(p + A([o * .05, -.5, -.62 * back]) * L_) + (r * .7,), tuple(p + A([o * .08, -.92, -.62 * back]) * L_) + (.0008,)]
            for m, sd in ((rows, "r"), (mirror_rows(rows), "l")):
                hairl.append((m, {bone.replace("*", sd): 1}, rng.uniform(.8, 1.1), dict(sides=5, n=8, up=(1, 0, 0), flat=.8)))
    tuft("f*1", (.18, .84, .255), .24, .012, 13)
    tuft("h*2", (.165, .60, -.725), .24, .012, 13)
    tuft("f*2", (.16, .20, .292), .12, .010, 9)
    tuft("h*2", (.16, .21, -.678), .12, .010, 9)
    # the tail: a short dock clothed in long hair that falls and streams back
    dock = spline(T + [(0, .74, -1.10)], 60)
    for k in range(96):
        s0 = rng.random() ** .8; i0 = int(s0 * 58); p = dock[i0]; d = dock[i0 + 1] - p; d /= np.linalg.norm(d); j = min(int(s0 * 4), 3)
        a_ = rng.uniform(0, 2 * np.pi); side = A([np.cos(a_), 0, 0]) + np.cross([1, 0, 0], d) * np.sin(a_)
        ln = (.30 + .24 * s0) * rng.uniform(.75, 1.1); r = rng.uniform(.015, .023); q_ = rng.uniform(-1, 1)
        rows = [tuple(p + side * .01) + (r * .7,), tuple(p + d * ln * .25 + side * .05 + A([0, -.02, 0])) + (r * 1.15,), tuple(p + d * ln * .5 + side * .07 + A([q_ * .02, -ln * .18, 0])) + (r * 1.1,),
                tuple(p + d * ln * .66 + side * .06 + A([q_ * .04, -ln * .36, -.02])) + (r * .7,), tuple(p + d * ln * .74 + side * .05 + A([q_ * .06, -ln * .52, -.10 - .05 * q_])) + (.0008,)]
        hairl.append((rows, {"tail%d" % j: 1}, rng.uniform(.75, 1.1), dict(sides=5, n=10, up=tuple(side), flat=.7)))

    hair = strands(a, hairl); horn = strands(a, hornl)
    # ears: cupped leaves, coat outside and pale inside
    def leaf(rows, flip):
        R_ = spline(rows, 12); C = R_[:, :3]; w = R_[:, 3]; t_ = np.gradient(C, axis=0); t_ /= np.linalg.norm(t_, axis=1)[:, None]
        open_ = fd * .75 + A([.55, 0, 0]) + up * .1; P, N, I = [], [], []
        for i in range(12):
            o = open_ - t_[i] * (open_ @ t_[i]); o /= np.linalg.norm(o); s_ = np.cross(t_[i], o)
            for j in range(9):
                an = (j / 8 - .5) * 2.7 + np.pi; P.append(C[i] + (s_ * np.sin(an) + o * (np.cos(an) * .8 + .35)) * w[i] * 1.0); N.append(s_ * np.sin(an) + o * np.cos(an) * 1.)
        P, N = A(P), A(N); m = len(P)
        for i in range(11):
            for j in range(8): q = i * 9 + j; I += [[q, q + 1, q + 9], [q + 1, q + 10, q + 9]]
        I = np.array(I); P2 = np.concatenate([P, P - N * .004]); N2 = np.concatenate([N, -N]); I2 = np.concatenate([I, I + m])
        if flip: P2 = P2 * [-1, 1, 1]; N2 = N2 * [-1, 1, 1]
        c = np.zeros((2 * m, 4)); c[:, 3] = 1; c[m:, 0] = 1; c[m:, 3] = .55; c[:m, 2] = np.repeat(np.linspace(0, 1, 12) ** 3, 9) * .6
        return P2, N2, I2, c
    for fl in (False, True):
        key = "ear_l" if fl else "ear_r"; piv(key, "head", A(H(.035, .06, .062)) * [(-1 if fl else 1), 1, 1])
        p, n, i, c = leaf(ear, fl); off = len(hide['P']); m = len(p); b = np.zeros((m, 4), int); b[:, 0] = list(a.pivots).index(key); w = np.zeros((m, 4)); w[:, 0] = 1
        for k_, v in dict(P=p, N=n, I=i + off, C=c, UV=np.zeros((m, 2)), UV2=np.zeros((m, 2)), B=b, W=w).items(): hide[k_] = np.concatenate([hide[k_], v])
    a.meta = {"eyes": [[e[0][0], e[0][1], -e[0][2], e[1]] for e in a.eyes], "eye_out": [.86, .18, -.47],
              "W": .245, "D": .30, "L": 1.5, "top": 1.43, "saddle_z": .0, "gait": "hoof",
              "noseband": [list(A(H(.375, -.028)) * [1, 1, -1]), .058, .080], "browband": [list(A(H(.06, 0)) * [1, 1, -1]), .088, .10], "hdir": [0, fd[1], -fd[2]]}
    save(sys.argv[1], a, {"hide": hide, "hair": hair, "horn": horn})


make()
