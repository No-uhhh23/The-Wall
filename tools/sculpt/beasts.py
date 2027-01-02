"""Anatomy of the ram, the wolf and the lizard you can ride. steeds.py paints and saddles them.

They share one set of limb muscles, hung on each animal's own joints, so the
haunch runs into the croup and the shoulder into the chest. Rows are
x, y, f, half width, radius above, radius below (see sculpt.py).
"""
import sys
from sculpt import *

L = Loft
rng = np.random.default_rng(11)
CLAW = (.085, .075, .068)
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
mix = lambda a, b, t: A(a) * (1 - t) + A(b) * t
row = lambda p, w, u, d: tuple(p) + (w, u, d)
flipx = lambda rows: [(-r[0],) + tuple(r[1:]) for r in rows]


def trunk_at(rows, f):
    """centre height, half width, up, down of the trunk at f."""
    R = A(rows); o = np.argsort(R[:, 2]); return [np.interp(f, R[o, 2], R[o, k]) for k in (1, 3, 4, 5)]


def fore(a, J, m, trunk, slim=1.0):
    """Shoulder blade, upper arm, forearm and cannon on joints J; m scales the muscle."""
    S, E, C, K = [A(j) for j in J[:4]]; g = np.linalg.norm(S - E) / .26
    y, w, u, d = trunk_at(trunk, S[2] - .2 * g); top = y + u
    B0 = A([S[0] * .62, top - .06 * m, S[2] - .24 * g]); add = a.add
    add("body", L([row(B0, .04 * m, .07 * m, .07 * m), row(mix(B0, S, .5) + [.012, 0, 0], .055 * m, .11 * m, .105 * m), row(S, .06 * m, .085 * m, .085 * m)]), .030 * m)
    T0 = mix(B0, E, .42) + [S[0] * .1, 0, -.03 * g]
    add("f*0", L([row(T0, .05 * m, .09 * m, .09 * m), row(mix(T0, E, .5) + [.004, 0, -.02], .06 * m, .10 * m, .09 * m), row(E, .05 * m, .062 * m, .062 * m)]), .028 * m)
    add("f*0", L([row(S, .066 * m, .075 * m, .08 * m), row(mix(S, E, .55), .064 * m, .078 * m, .078 * m), row(E, .055 * m, .07 * m, .066 * m)]), .028 * m)
    add("f*0", L([row(B0 + [S[0] * .18, -.05, .06 * g], .030 * m, .05 * m, .06 * m), row(mix(B0, S, .55) + [S[0] * .16, .01, .05 * g], .040 * m, .075 * m, .075 * m), row(mix(S, E, .55) + [.022 * m, 0, .035], .036 * m, .05 * m, .05 * m)]), .016 * m)      # deltoid
    s = m * slim
    add("f*1", L([row(E + [.016, .01, .035], .024 * m, .03 * m, .03 * m), row(mix(E, C, .25) + [.018, 0, .030], .032 * m, .046 * m, .046 * m), row(mix(E, C, .70) + [.004, 0, .012], .016 * s, .018 * s, .018 * s)]), .012 * m)
    add("f*1", L([row(mix(E, C, -.07), .054 * m, .072 * m, .078 * m), row(mix(E, C, .25), .062 * m, .076 * m, .08 * m), row(mix(E, C, .62), .046 * s, .054 * s, .056 * s), row(mix(E, C, .9), .037 * s, .039 * s, .041 * s), row(C, .041 * s, .044 * s, .044 * s)]), .022 * m)
    add("f*1", Ball(C + [0, .005, .022 * s], (.034 * s, .045 * s, .026 * s)), .02)
    add("f*2", L([row(C, .038 * s, .040 * s, .043 * s), row(mix(C, K, .35), .032 * s, .031 * s, .037 * s), row(mix(C, K, .8), .034 * s, .034 * s, .037 * s), row(K, .037 * s, .038 * s, .04 * s)]), .025)


def hind(a, J, m, rump, slim=1.0):
    """Haunch: gluteal, thigh, hamstrings from the seat bone `rump` to the shank, calf, tendon, cannon."""
    H, S, C, K = [A(j) for j in J[:4]]; add = a.add; g = np.linalg.norm(H - S) / .40; rump = A(rump)
    add("body", Ball(H * [.85, 1, 1] + [0, .06 * g, .02], (.115 * m, .16 * g, .23 * g), .15), .036 * m)
    add("h*0", L([row(H + [-.005, .02 * g, 0], .088 * m, .165 * m, .165 * m), row(mix(H, S, .5) + [.02 * m, 0, -.03 * g], .092 * m, .165 * m, .15 * m), row(S + [0, .02, -.01], .068 * m, .095 * m, .095 * m)]), .036 * m)
    q = mix(S, C, .42)                                      # where the hamstrings tie in, behind the shank
    add("h*0", L([row(rump, .068 * m, .10 * m, .085 * m), row(mix(rump, q, .42) + [.02 * m, 0, -.012 * g], .068 * m, .092 * m, .082 * m), row(mix(rump, q, .78) + [.006, 0, 0], .05 * m, .072 * m, .06 * m), row(q, .032 * m, .042 * m, .038 * m)]), .030 * m)
    add("h*0", Ball(mix(S, rump, .42) + [.006, -.03, 0], (.056 * m, .12 * g, .12 * g)), .028 * m)
    add("h*0", L([row(H + [.030 * m, .02, .10 * g], .05 * m, .07 * m, .08 * m), row(mix(H, S, .5) + [.040 * m, 0, .055 * g], .062 * m, .10 * m, .095 * m), row(S + [.014, .03, .01], .034 * m, .04 * m, .04 * m)]), .016 * m)      # the big one in front of the thigh
    add("h*0", Ball(S + [.003, .012, .025], (.042 * m, .052 * m, .042 * m)), .04)
    s = m * slim
    add("h*1", L([row(mix(S, C, -.04), .06 * m, .088 * m, .092 * m), row(mix(S, C, .32), .057 * m, .072 * m, .08 * m), row(mix(S, C, .68), .04 * s, .046 * s, .052 * s), row(mix(S, C, .92), .035 * s, .04 * s, .041 * s), row(C, .037 * s, .043 * s, .044 * s)]), .024 * m)
    back = A([0, .012, -.052 * s])
    add("h*1", L([row(mix(S, C, .45) + back * .9, .018 * s, .03 * s, .03 * s), row(mix(S, C, .75) + back * 1.05, .013 * s, .017 * s, .017 * s), row(C + back, .021 * s, .024 * s, .024 * s)]), .03)
    add("h*2", L([row(C + back * .9 + [0, .02, 0], .026 * s, .028 * s, .032 * s), row(C + [0, 0, -.015], .037 * s, .044 * s, .044 * s), row(mix(C, K, .3), .033 * s, .035 * s, .037 * s), row(mix(C, K, .8), .033 * s, .034 * s, .037 * s), row(K, .036 * s, .038 * s, .041 * s)]), .025)


def foot(a, t, J, kind, r, horn):
    K, F = A(J[3]), A(J[4]); add = a.add; ft, hf = t + "*_foot", t + "*_hoof"
    if kind == "hoof":
        add(ft, L([row(K, .034 * r, .036 * r, .038 * r), row(mix(K, F, .6), .031 * r, .031 * r, .034 * r), row(F + [0, -.005, 0], .036 * r, .035 * r, .037 * r)]), .015)
        for x in (-1, 1):
            add(hf, L([row(F + [x * .020 * r, -.008, 0], .022 * r, .041 * r, .039 * r), row(F + [x * .025 * r, -.05, .014], .027 * r, .053 * r, .047 * r), row(F + [x * .028 * r, -F[1] - .012, .028], .030 * r, .066 * r, .053 * r)]), .006, floor=True)
        return
    style = "paw" if kind == "paw" else "claw"; q = (.058 if kind == "paw" else .050) * r; c = a.c["skin"]; g = A([F[0], 0, F[2] + .01]); n = 4; kind_ = a.kind
    add(ft, L([row(K, .038 * r, .040 * r, .042 * r), row(mix(K, F, .6), .046 * r, .036 * r, .040 * r), row(F, .056 * r, .038 * r, .036 * r)]), .03)
    add(hf, L([tuple(mix(K, F, .8)) + (.9 * q, .8 * q, .8 * q), tuple(g + [0, .55 * q, .55 * q]) + (1.12 * q, .50 * q, .55 * q)]), .02, floor=True)
    for k in range(n):
        u = k - 1.5; an = u * (.30 if style == "claw" else .13); a.toe(hf, g + A([u * (.54 if style == "claw" else .56) * q, 0, (.42 - .07 * u * u) * q]), A([np.sin(an), 0, np.cos(an)]), q, (1.72 if style == "claw" else 1.22) * (1 - .05 * u * u), style, .285 if style == "claw" else .335, c, CLAW, 1.05 if style == "claw" else .80)
    a.toe(hf, g + A([-.78 * q, 0, -.1 * q]), A([-.80, 0, .55]) if style == "claw" else A([-.35, 0, 1.]), q * .72, .95, style, .30, c, CLAW, .8, back=True)
    a.use(c, kind_, None, 0); a.patch((max(g[0] - 2.9 * q, .004), -.012, g[2] - 1.9 * q), (g[0] + 2.9 * q, max(1.35 * q, .5 * q + .05), g[2] + 3.9 * q), q * .042, 2200, 1.0 * q)


def surface(a, P, D):
    """Slides points P out along D until they lie on the sculpt so far."""
    P, D = A(P), A(D); sg = np.where(P[:, :1] < 0, [[-1, 1, 1]], [[1, 1, 1]]); Q = P * sg; D = D * sg
    for i in range(14):
        d = np.min([sh(Q) for _, sh, _, _, cut, _ in a.parts if not cut], 0); Q = Q + D * np.where(np.abs(d) > .002, -d, 0)[:, None]
    return Q * sg


def round_neck(nk, n, lo=0., hi=1., squeeze=1.):
    """n points spiralling round the neck: how far up (0..1), axis point, tangent, outward."""
    out = []
    for k in range(n):
        t = lo + (hi - lo) * (k + .5) / n; i = min(int(t * 3), 2); q = mix(nk[i], nk[i + 1], t * 3 - i); e = A(nk[i + 1][:3]) - A(nk[i][:3]); e /= np.linalg.norm(e)
        an = k * 2.39996; n_ = A([0, e[2], -e[1]]); out.append((t, q[:3], e, A([np.cos(an), 0, 0]) + n_ * np.sin(an)))
    return out


class Head:
    """A frame along the face: H(t, u, x) with t towards the nose and u up."""
    def __init__(s, at, ang, k=1.0):
        s.P, s.a, s.k = A(at), ang, k; s.fd, s.up = A([0, np.sin(ang), np.cos(ang)]), A([0, np.cos(ang), -np.sin(ang)])
    def __call__(s, t, u, x=0.): return tuple(s.P + (s.fd * t + s.up * u + A([x, 0, 0])) * s.k)
    def r(s, t, u, w, ru, rd, x=0.): return s(t, u, x) + (w * s.k, ru * s.k, rd * s.k)
    def ball(s, t, u, x, r): return Ball(s(t, u, x), A(r) * s.k, s.a)


def ears(a, H, rows, bone="ear_*"):
    """Solid cupped ears, moved by their own pivots."""
    for sd, sg in (("l", -1), ("r", 1)): a.pivot("ear_" + sd, "head", A(H(*rows[0][:3])) * [sg, 1, 1])
    a.add(bone, L([H.r(t, u, w, h, h, x) for t, u, x, w, h in rows]), .02)
    a.add(bone, L([H.r(t + .022, u + .012, w * .55, h * .8, h * .8, x + .012) for t, u, x, w, h in rows[1:-1]]), .012, cut=True)


def build(a, kind):
    """Bones, muscles and head of one kind, into the sculpt `a`. Hair and horn come back as rows for whoever paints them."""
    add = a.add; piv = a.pivot; hair, horn = [], []; M = dict(gait="paw", saddle=.0)
    def both(lst, rows, bones, shade, **kw): lst.append((rows, bones, shade, kw)); lst.append((flipx(rows), bones, shade, kw))

    # ---------------------------------------------------------------- each animal
    if kind == "wolf":
        # A courser among wolves: a deep narrow chest, the belly drawn up behind it, and leg to spare.
        trunk = [(0, 1.20, -.74, .065, .08, .09), (0, 1.21, -.64, .115, .135, .14), (0, 1.225, -.48, .145, .155, .155), (0, 1.235, -.26, .125, .130, .115), (0, 1.195, 0, .165, .185, .195),
                 (0, 1.145, .22, .185, .245, .305), (0, 1.135, .40, .165, .265, .305), (0, 1.13, .53, .130, .210, .220), (0, 1.14, .61, .085, .13, .13)]
        FL = [(.130, 1.09, .50), (.145, .86, .34), (.135, .39, .385), (.135, .125, .40), (.135, .062, .445)]
        HL = [(.115, 1.20, -.50), (.155, .87, -.27), (.135, .46, -.70), (.135, .125, -.62), (.135, .06, -.575)]
        nk = [(0, 1.17, .34, .135, .18, .22), (0, 1.29, .56, .118, .155, .175), (0, 1.42, .75, .105, .132, .142), (0, 1.49, .87, .098, .115, .122)]
        piv0 = [(0, 1.25, .46), (0, 1.39, .70), (0, 1.505, .89)]
        T = [(0, 1.26, -.71), (0, 1.17, -.95), (0, 1.04, -1.18), (0, .93, -1.40), (0, .88, -1.62)]; tr = (.048, .015)
        H = Head((0, 1.515, .87), -.20, 1.30); mf, mh, slim, ft = .92, 1.0, 1.12, ("paw", "paw", 1.08); rump = (.066, 1.17, -.695)
    elif kind == "ram":
        trunk = [(0, 1.05, -.64, .09, .10, .11), (0, 1.05, -.55, .17, .18, .19), (0, 1.06, -.40, .215, .225, .235), (0, 1.05, -.20, .235, .235, .27), (0, 1.03, .02, .25, .26, .305),
                 (0, 1.03, .22, .245, .29, .31), (0, 1.05, .37, .205, .285, .27), (0, 1.06, .48, .15, .20, .19), (0, 1.07, .55, .09, .12, .11)]
        FL = [(.165, .96, .42), (.175, .76, .28), (.16, .38, .31), (.155, .15, .29), (.155, .08, .335)]
        HL = [(.15, 1.05, -.42), (.185, .77, -.24), (.165, .45, -.54), (.16, .155, -.52), (.16, .08, -.475)]
        nk = [(0, 1.13, .32, .165, .20, .23), (0, 1.27, .46, .14, .175, .19), (0, 1.42, .58, .115, .14, .145), (0, 1.50, .66, .095, .11, .11)]
        piv0 = [(0, 1.20, .40), (0, 1.38, .54), (0, 1.52, .67)]
        T = [(0, 1.13, -.62), (0, 1.09, -.69), (0, 1.03, -.735), (0, .97, -.76), (0, .92, -.77)]; tr = (.05, .035)
        low = lambda p: (p[0], p[1] * .72 if p[1] < .75 else p[1] - .21) + tuple(p[2:])      # short stout legs under a great deal of ram
        trunk, FL, HL, nk, piv0, T = [[low(p) for p in q] for q in (trunk, FL, HL, nk, piv0, T)]; FL[4], HL[4] = (.155, .08, .335), (.16, .08, -.475); FL[3], HL[3] = (.155, .135, .29), (.16, .14, -.52)
        H = Head((0, 1.32, .65), -.62, 1.06); mf, mh, slim, ft = 1.05, 1.05, 1.12, ("hoof", "hoof", 1.15); rump = (.085, .80, -.58)
    else:                                                       # lizard: a broad, low body and sprawled legs
        trunk = [(0, .62, -.98, .15, .125, .12), (0, .62, -.80, .215, .165, .155), (0, .64, -.60, .255, .195, .175), (0, .66, -.30, .30, .22, .20), (0, .66, .05, .33, .235, .215),
                 (0, .66, .38, .305, .23, .20), (0, .67, .62, .245, .205, .18), (0, .68, .78, .19, .17, .155)]
        nk = [(0, .67, .60, .215, .18, .165), (0, .70, .80, .18, .155, .145), (0, .745, .98, .16, .135, .125), (0, .775, 1.12, .155, .12, .11)]
        piv0 = [(0, .69, .74), (0, .72, .90), (0, .77, 1.08)]
        T = [(0, .62, -.92), (0, .56, -1.40), (0, .46, -1.90), (0, .38, -2.40), (0, .36, -2.95)]; tr = (.145, .015)
        H = Head((0, .79, 1.06), -.10, 1.1); mf = mh = 1.0; slim = 1.0; ft = ("claw", "claw", 1.25)
        FL = [(.20, .62, .58), (.50, .66, .50), (.56, .30, .60), (.58, .10, .63), (.59, .06, .68)]
        HL = [(.19, .62, -.68), (.52, .68, -.54), (.58, .33, -.70), (.60, .10, -.66), (.61, .06, -.60)]

    # ---------------------------------------------------------------- joints
    piv("body", "", (0, 1., 0)); piv("neck", "body", piv0[0]); piv("neck1", "neck", piv0[1]); piv("head", "neck1", piv0[2]); piv("jaw", "head", H(.10, -.05))
    for s, sg in (("l", -1), ("r", 1)):
        for tag, J in (("f", FL), ("h", HL)):
            par = "body"
            for i, key in enumerate(["0", "1", "2", "_foot", "_hoof"]):
                k = tag + s + key; piv(k, par, A(J[i]) * [sg, 1, 1]); par = k
    par = "body"
    for i in range(4): piv("tail%d" % i, par, T[i]); par = "tail%d" % i

    # ---------------------------------------------------------------- trunk, neck, tail, limbs
    add("body", L(trunk), .06)
    n1 = len(nk) - 2
    add("neck", L(nk[:n1 + 1]), .11); add("neck1", L([tuple(mix(nk[n1 - 1], nk[n1], .6))] + nk[n1:]), .07)
    dock = tr[0]
    for i in range(4):
        r0, r1 = [tr[0] + (tr[1] - tr[0]) * (k / 4) ** .85 for k in (i, i + 1)]
        p = tuple(A(T[0]) + [0, .0, .12 if tr[0] > .1 else .05]) if i == 0 else T[i]
        add("tail%d" % i, L([p + (r0 * (1.12 if i == 0 else 1), r0, r0), T[i + 1] + (r1, r1, r1)]), .10 if i == 0 else .04)
    if kind != "lizard":
        fore(a, FL, mf, trunk, slim); hind(a, HL, mh, rump, slim)
        # back muscle either side of the spine, and the breast between the shoulders
        rows = [];
        for f in np.linspace(HL[0][2] - .06, FL[0][2] - .2, 5):
            y, w, u, d = trunk_at(trunk, f); rows.append((w * .24, y + u - .045, f, w * .26, .045, .05))
        add("body", L(rows), .06)
        y, w, u, d = trunk_at(trunk, FL[0][2]); add("body", Ball((w * .32, y - d * .35, FL[0][2] + .02), (w * .5, d * .6, .11), -.4), .09)
    else:
        for t, J, m in (("f", FL, 1.25), ("h", HL, 1.42)):
            S, E, C, K = [A(j) for j in J[:4]]
            add("body", Ball(S * [.9, 1.03, 1], (.15 * m, .13 * m, .19 * m)), .12)
            add(t + "*0", L([row(S * [.8, 1, 1], .13 * m, .12 * m, .12 * m), row(mix(S, E, .5), .105 * m, .098 * m, .10 * m), row(E, .072 * m, .072 * m, .072 * m)]), .10)
            add(t + "*1", L([row(E, .066 * m, .068 * m, .07 * m), row(mix(E, C, .32), .072 * m, .076 * m, .082 * m), row(C, .044 * m, .046 * m, .046 * m)]), .03)
            add(t + "*0", L([row(S * [1.0, 1.10, 1], .06 * m, .06 * m, .09 * m), row(mix(S, E, .5) + [0, .045 * m, .01], .055 * m, .05 * m, .075 * m), row(E + [0, .02, 0], .04 * m, .035 * m, .045 * m)]), .02)
            add(t + "*2", L([row(C, .047 * m, .048 * m, .048 * m), row(K, .043 * m, .045 * m, .045 * m)]), .03)
    foot(a, "f", FL, ft[0], ft[2], horn); foot(a, "h", HL, ft[1], ft[2] * (.98 if ft[0] == ft[1] else .9), horn)

    # ---------------------------------------------------------------- heads (H.r: t, u, half width, up, down, x)
    R = H.r
    if kind == "wolf":
        add("head", L([R(-.05, -.01, .070, .078, .085), R(.05, .004, .088, .084, .092), R(.13, -.002, .080, .074, .080), R(.190, -.014, .064, .056, .058), R(.26, -.024, .054, .046, .046), R(.322, -.028, .048, .041, .038), R(.355, -.029, .040, .034, .030)]), .030)
        for x_ in (-1, 1): add("head", L([R(.23, -.040, .018, .020, .018, x_ * .034), R(.305, -.042, .024, .024, .020, x_ * .028), R(.350, -.042, .018, .018, .016, x_ * .018)]), .008)      # the lips
        add("head", L([R(.13, .058, .018, .014, .02), R(.22, .032, .018, .012, .02), R(.33, .012, .018, .010, .018)]), .012)
        add("jaw", L([R(.10, -.072, .046, .028, .028), R(.20, -.078, .044, .023, .024), R(.29, -.075, .037, .019, .020), R(.33, -.072, .028, .016, .016)]), .014)
        add("head", H.ball(.075, -.040, .060, (.036, .060, .064)), .030)
        add("head", L([R(.070, .058, .030, .020, .020, .052), R(.135, .050, .030, .018, .016, .058), R(.205, .022, .018, .012, .012, .038)]), .009)
        add("head", H.ball(.362, -.006, 0, (.030, .022, .022)), .005); add("head", H.ball(.377, -.008, .019, (.011, .007, .008)), .003, cut=True)
        add("head", H.ball(.150, .018, .070, (.014, .014, .021)), .010, cut=True)
        add("head", L([R(.22, -.058, .10, .003, .003), R(.33, -.058, .10, .0035, .0035), R(.50, -.056, .10, .004, .004)]), .006, cut=True)
        a.eyes = [(H(.150, .018, .0560), .0190)]
        ears(a, H, [(.0, .046, .056, .052, .028), (-.022, .092, .073, .045, .023), (-.044, .134, .087, .027, .015), (-.062, .170, .096, .003, .003)])
    elif kind == "ram":
        add("head", L([R(-.04, -.005, .075, .08, .085), R(.06, .005, .083, .088, .095), R(.16, .004, .072, .080, .090), R(.27, .002, .054, .068, .068), R(.37, -.010, .046, .050, .050), R(.43, -.022, .036, .034, .034)]), .035)
        add("jaw", L([R(.12, -.075, .042, .03, .03), R(.26, -.070, .032, .024, .022), R(.39, -.062, .026, .018, .016)]), .016)
        add("head", H.ball(.10, -.045, .048, (.032, .06, .065)), .03)
        add("head", L([R(.075, .066, .024, .018, .02, .055), R(.14, .056, .022, .016, .018, .064), R(.18, .03, .012, .010, .012, .06)]), .016)
        add("head", H.ball(.150, .026, .078, (.016, .020, .026)), .012, cut=True)
        add("head", L([R(.20, .070, .030, .016, .03), R(.30, .062, .028, .014, .03), R(.385, .030, .026, .012, .03)]), .016)            # a ram's high bent nose
        add("head", L([R(.33, .008, .016, .020, .022, .028), R(.395, .006, .019, .022, .022, .032), R(.425, -.006, .014, .016, .016, .024)]), .009)      # the wings of it
        add("head", L([R(.25, -.034, .016, .014, .012, .036), R(.36, -.036, .020, .018, .014, .030), R(.42, -.036, .018, .018, .014, .014)]), .008)      # upper lip, split in the middle
        add("head", L([R(.438, .004, .003, .006, .006), R(.446, -.060, .003, .006, .006)]), .004, cut=True)
        add("head", L([R(.14, -.030, .012, .016, .020, .066), R(.24, -.018, .010, .012, .014, .054), R(.31, -.008, .008, .009, .010, .044)]), .008)
        add("head", L([R(.395, .020, .010, .006, .006, .044), R(.418, .008, .013, .008, .008, .038), R(.424, -.006, .010, .005, .005, .028)]), .004, cut=True)
        add("head", L([R(.20, -.052, .10, .0042, .0042), R(.36, -.054, .10, .0048, .0048), R(.50, -.054, .10, .005, .005)]), .004, cut=True)
        a.eyes = [(H(.150, .026, .0580), .0245)]
        ears(a, H, [(-.01, .015, .075, .018, .018), (-.03, .01, .115, .026, .030), (-.055, -.005, .165, .024, .028), (-.075, -.02, .205, .005, .005)])
        turns = [];                                              # horns: back, down, round under the ear and forward
        for i in range(15):
            t = i / 14; an = 1.75 + t * 5.6; r = .175 * (1 - t * .50)
            turns.append(tuple(A(H(-.015, .035, .060 + .05 * min(t * 4, 1) + .13 * t)) + H.up * (r * np.sin(an) - .172 + .055) * 1.0 + H.fd * (r * np.cos(an) + .02)) + (.056 * (1 - t) ** .75 + .003,))
        turns.insert(0, tuple(A(turns[0][:3]) + H.fd * .05 - H.up * .055 - [.035, 0, 0]) + (.03,))      # rooted in the skull
        both(horn, turns, {"head": 1}, 1.0, sides=10, n=40)
        for k in range(12):
            t = rng.uniform(.26, .36); x_ = rng.uniform(-1, 1); p = A(H(t, -.085, x_ * .015)); ln = rng.uniform(.10, .16)
            hair.append(([tuple(p) + (.012,), tuple(p + A([x_ * .01, -.5 * ln, -.1 * ln])) + (.012,), tuple(p + A([x_ * .015, -ln, -.3 * ln])) + (.001,)], {"jaw": 1}, rng.uniform(.8, 1.1), dict(sides=5, n=7, up=(1, 0, 0))))
        pts, dirs, bones = [], [], []                            # fleece: curls melted into the skin
        for k in range(330):
            f = -.64 + 1.10 * (k + .5) / 330; y, w, u, d = trunk_at(trunk, f); an = -1.0 + 2.55 * ((k * .618034) % 1); pts.append((.002, y, f)); dirs.append((np.cos(an), np.sin(an), 0)); bones.append("body")
        for t, q, e, dr in round_neck(nk, 110, .1, .86): pts.append(np.abs(q) + [.002, 0, 0]); dirs.append(np.abs(dr) * [1, 0, 0] + dr * [0, 1, 1]); bones.append("neck" if t < .66 else "neck1")
        for J, b_, n in ((HL, "h*0", 60), (FL, "f*0", 45)):
            for k in range(n): pts.append(mix(J[0], J[1], rng.uniform(-.35, .75)) + [0, 0, rng.uniform(-.16, .10)]); dirs.append((1, 0, 0)); bones.append(b_)
        for p, d, b_ in zip(surface(a, pts, dirs), dirs, bones): r = rng.uniform(.036, .052); add(b_, Ball(p + A(d) * r * .05, (r, r, r)), .012)
    else:
        add("head", L([R(-.06, .0, .145, .105, .090), R(.05, .008, .162, .102, .090), R(.15, .0, .142, .088, .074), R(.24, -.014, .116, .068, .058), R(.31, -.024, .092, .054, .046), R(.35, -.030, .062, .036, .030)]), .05)     # a tortoise's blunt face, not a crocodile's
        add("jaw", L([R(.03, -.078, .125, .034, .034), R(.14, -.080, .108, .030, .028), R(.24, -.074, .086, .024, .022), R(.32, -.068, .056, .017, .015)]), .015)
        add("head", H.ball(.0, -.035, .125, (.050, .062, .085)), .04)                                              # the jaw muscle
        add("head", L([R(.06, .085, .036, .022, .026, .070), R(.125, .088, .038, .024, .026, .094), R(.19, .056, .026, .014, .018, .086)]), .016)      # a heavy brow
        add("head", H.ball(.118, .046, .124, (.014, .021, .030)), .010, cut=True)
        add("head", H.ball(.322, .002, .040, (.010, .008, .012)), .004, cut=True); add("head", H.ball(.300, .010, .038, (.022, .014, .022)), .012)
        add("head", L([R(.05, -.052, .19, .0035, .0035), R(.18, -.056, .19, .004, .004), R(.42, -.046, .19, .004, .004)]), .005, cut=True)
        a.eyes = [(H(.118, .046, .1080), .0275)]
        for k in range(5):
            an = -.15 + k * .38; p = lambda o, bk: H(-.05 - bk, .0 + np.sin(an) * (.085 + o * .8), np.cos(an) * (.135 + o))
            both(horn, [p(-.01, 0) + (.020,), p(.035, .06) + (.015,), p(.07, .15) + (.001,)], {"head": 1}, 1., sides=7, n=8)
    if kind == "lizard":                              # spines from the neck to the tail
        top = [(p[1] + p[4] * .93, p[2]) for p in nk][::-1] + [(p[1] + p[4] * .95, p[2]) for p in trunk[::-1] if p[2] < nk[0][2] - .1]
        top += [(T[i][1] + (tr[0] + (tr[1] - tr[0]) * (i / 4) ** .85) * .95, T[i][2]) for i in range(1, 5)]
        ln_ = np.cumsum([0] + [np.hypot(top[i + 1][0] - top[i][0], top[i + 1][1] - top[i][1]) for i in range(len(top) - 1)]); big = .20 if kind == "drake" else .085
        s_ = .05
        while s_ < ln_[-1] - .08:
            i = min(int(np.searchsorted(ln_, s_, 'right')) - 1, len(top) - 2); t = (s_ - ln_[i]) / (ln_[i + 1] - ln_[i]); y = top[i][0] * (1 - t) + top[i + 1][0] * t; f = top[i][1] * (1 - t) + top[i + 1][1] * t
            d = A([0, top[i][0] - top[i + 1][0], top[i][1] - top[i + 1][1]]); d /= np.linalg.norm(d); up_ = A([0, d[2], -d[1]]); h = big * (.55 + .45 * np.sin(np.pi * min(s_ / ln_[-1] * 1.25, 1))) * (1 - .55 * s_ / ln_[-1])
            p = A([0, y, f]); saddle = abs(f - M["saddle"]) < .42
            if not saddle:
                bi, bw = a.weights(p[None] * [1, 1, 1] + [[1e-4, 0, 0]], .06); ks = list(a.pivots)
                horn.append(([tuple(p - up_ * .03) + (h * .26,), tuple(p + up_ * h * .5 - d * h * .18) + (h * .17,), tuple(p + up_ * h - d * h * .62) + (.001,)], {ks[b_]: w_ for b_, w_ in zip(bi[0], bw[0]) if w_ > 0}, 1., dict(sides=7, n=7, up=tuple(d), flat=.5)))
            s_ += h
    dockl = spline(T, 60)
    if kind == "wolf":                                           # a full brush, a ruff and breeches
        for k in range(64):                                      # fur standing off its cheeks, and a crest between the ears
            v = rng.random(); x_ = .088 + .012 * v; p = A(H(.085 - .10 * v, .010 - .115 * v + rng.normal() * .012, x_ * .92)); ln = rng.uniform(.13, .20); out = A([.75, 0, 0]) - H.fd * .95 - H.up * (.15 + .75 * v)
            both(hair, [tuple(p) + (.013,), tuple(p + out * ln * .45) + (.018,), tuple(p + out * ln - H.up * ln * .15) + (.001,)], {"head": 1}, rng.uniform(.95, 1.35), sides=5, n=5, up=(1, 0, 0), flat=.45)
        for k in range(26):
            p = A(H(.10 - .15 * rng.random(), .088, rng.normal() * .022)); ln = rng.uniform(.06, .10); out = -H.fd * .95 + H.up * .42 + A([rng.normal() * .2, 0, 0])
            hair.append(([tuple(p) + (.012,), tuple(p + out * ln * .5) + (.015,), tuple(p + out * ln - H.up * ln * .1) + (.001,)], {"head": 1}, rng.uniform(.7, .95), dict(sides=5, n=5, up=(0, 1, 0), flat=.45)))
        for k in range(150):
            s0 = rng.random() ** .85; i0 = int(s0 * 57); p = dockl[i0]; d = dockl[i0 + 1] - p; d /= np.linalg.norm(d); a_ = rng.uniform(0, 2 * np.pi); side = A([np.cos(a_), 0, 0]) + np.cross([1, 0, 0], d) * np.sin(a_)
            ln = .20 * rng.uniform(.8, 1.15); r = rng.uniform(.020, .028); fat = .075 * np.sin(np.pi * min(.12 + s0 * .8, 1)) ** .7
            hair.append(([tuple(p + side * .012) + (r * .6,), tuple(p + d * ln * .3 + side * fat * .8) + (r * 1.1,), tuple(p + d * ln * .7 + side * fat) + (r * .9,), tuple(p + d * ln * 1.15 + side * fat * .75) + (.001,)], {"tail%d" % min(int(s0 * 4), 3): 1}, rng.uniform(.8, 1.1), dict(sides=5, n=6, up=tuple(side), flat=.5)))
        ring = round_neck(nk, 280, .05, .97) + [r for r in round_neck(nk, 420, .05, .60) if r[3][1] < -.25]; base = surface(a, [q for _, q, _, _ in ring], [d for *_, d in ring])
        for (t, _, e, dr), p in zip(ring, base):
            p = p + dr * .030 * (1 - ss(.2, .5, t)); ln = rng.uniform(.14, .21) * (1.15 - .4 * t); r = rng.uniform(.024, .032); fall = -e + A([0, -.45, 0])
            hair.append(([tuple(p + e * .02 - dr * .008) + (r * .6,), tuple(p + fall * ln * .35 + dr * .026) + (r,), tuple(p + fall * ln * .75 + dr * .040) + (r * .7,), tuple(p + fall * ln * 1.1 + dr * .036) + (.001,)], {"neck": 1 - ss(.5, .8, t) + 1e-3, "neck1": ss(.5, .8, t) + 1e-3}, rng.uniform(.8, 1.12) * (1.35 if dr[1] < -.2 else 1.), dict(sides=5, n=6, up=tuple(dr), flat=.4)))
    return dict(H=H, T=T, trunk=trunk, nk=nk, hair=hair, horn=horn, FL=FL, HL=HL, tr=tr)
