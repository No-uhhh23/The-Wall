"""The other mounts, each one closed skin: wolf, ram, griffin, drake, lizard.

    python tools/sculpt/beasts.py wolf out.bin     (or `bash tools/sculpt/bake.sh wolf 16000`)

They share one set of limb muscles, hung on each animal's own joints, so the
haunch runs into the croup and the shoulder into the chest. Rows are
x, y, f, half width, radius above, radius below (see sculpt.py).
"""
import sys
from sculpt import *

L = Loft
rng = np.random.default_rng(11)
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
    add("body", L([row(B0, .04 * m, .07 * m, .07 * m), row(mix(B0, S, .5) + [.012, 0, 0], .055 * m, .11 * m, .105 * m), row(S, .06 * m, .085 * m, .085 * m)]), .08 * m)
    T0 = mix(B0, E, .42) + [S[0] * .1, 0, -.03 * g]
    add("f*0", L([row(T0, .05 * m, .09 * m, .09 * m), row(mix(T0, E, .5) + [.004, 0, -.02], .06 * m, .10 * m, .09 * m), row(E, .05 * m, .062 * m, .062 * m)]), .07 * m)
    add("f*0", L([row(S, .066 * m, .075 * m, .08 * m), row(mix(S, E, .55), .064 * m, .078 * m, .078 * m), row(E, .055 * m, .07 * m, .066 * m)]), .07 * m)
    s = m * slim
    add("f*1", L([row(mix(E, C, -.07), .054 * m, .072 * m, .078 * m), row(mix(E, C, .25), .062 * m, .076 * m, .08 * m), row(mix(E, C, .62), .046 * s, .054 * s, .056 * s), row(mix(E, C, .9), .037 * s, .039 * s, .041 * s), row(C, .041 * s, .044 * s, .044 * s)]), .04 * m)
    add("f*1", Ball(C + [0, .005, .022 * s], (.034 * s, .045 * s, .026 * s)), .02)
    add("f*2", L([row(C, .038 * s, .040 * s, .043 * s), row(mix(C, K, .35), .032 * s, .031 * s, .037 * s), row(mix(C, K, .8), .034 * s, .034 * s, .037 * s), row(K, .037 * s, .038 * s, .04 * s)]), .025)


def hind(a, J, m, rump, slim=1.0):
    """Haunch: gluteal, thigh, hamstrings from the seat bone `rump` to the shank, calf, tendon, cannon."""
    H, S, C, K = [A(j) for j in J[:4]]; add = a.add; g = np.linalg.norm(H - S) / .40; rump = A(rump)
    add("body", Ball(H * [.85, 1, 1] + [0, .06 * g, .02], (.115 * m, .16 * g, .23 * g), .15), .09 * m)
    add("h*0", L([row(H + [-.005, .02 * g, 0], .088 * m, .165 * m, .165 * m), row(mix(H, S, .5) + [.02 * m, 0, -.03 * g], .092 * m, .165 * m, .15 * m), row(S + [0, .02, -.01], .068 * m, .095 * m, .095 * m)]), .09 * m)
    q = mix(S, C, .42)                                      # where the hamstrings tie in, behind the shank
    add("h*0", L([row(rump, .068 * m, .10 * m, .085 * m), row(mix(rump, q, .42) + [.02 * m, 0, -.012 * g], .068 * m, .092 * m, .082 * m), row(mix(rump, q, .78) + [.006, 0, 0], .05 * m, .072 * m, .06 * m), row(q, .032 * m, .042 * m, .038 * m)]), .08 * m)
    add("h*0", Ball(mix(S, rump, .42) + [.006, -.03, 0], (.056 * m, .12 * g, .12 * g)), .07 * m)
    add("h*0", Ball(S + [.003, .012, .025], (.042 * m, .052 * m, .042 * m)), .04)
    s = m * slim
    add("h*1", L([row(mix(S, C, -.04), .06 * m, .088 * m, .092 * m), row(mix(S, C, .32), .057 * m, .072 * m, .08 * m), row(mix(S, C, .68), .04 * s, .046 * s, .052 * s), row(mix(S, C, .92), .035 * s, .04 * s, .041 * s), row(C, .037 * s, .043 * s, .044 * s)]), .045 * m)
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
    n, spread, ln, tr = {"paw": (4, .030, .085, .031), "talon": (3, .34, .20, .024), "claw": (4, .26, .15, .029)}[kind]
    add(ft, L([row(K, .038 * r, .040 * r, .042 * r), row(mix(K, F, .6), .046 * r, .036 * r, .040 * r), row(F, .055 * r, .036 * r, .034 * r)]), .03)
    if kind == "paw": add(ft, Ball((F[0], .035 * r, F[2] - .01), (.05 * r, .036 * r, .045 * r)), .03, floor=True)
    for i in range(n):
        c = i - (n - 1) / 2
        if kind == "paw": d = A([c * .10, 0, 1]); base = F + [c * spread * r, 0, .0]; l_ = ln * r * (1.1 if abs(c) < 1 else .9)
        else: d = A([np.sin(c * spread * 1.35), 0, np.cos(c * spread * 1.35)]); base = F + d * .02; l_ = ln * r
        d = d / np.linalg.norm(d); q = lambda k, y: tuple(base * [1, 0, 1] + d * l_ * k + [0, y, 0])
        R = tr * r
        add(hf, L([q(0, F[1] * .9) + (R * .9, R, R), q(.5, max(F[1] * .72, R * 1.15)) + (R, R * 1.02, R), q(1., R * .72) + (R * .85, R * .82, R * .75)]), .014, floor=True)
        for sd in "lr":
            k0 = {"paw": (.95, 1.22, 1.45), "talon": (.95, 1.28, 1.5), "claw": (.95, 1.2, 1.42)}[kind]
            cw = [q(k0[0], R * 1.0) + (R * .42,), q(k0[1], R * 1.05) + (R * .33,), q(k0[2], .004) + (.0015,)]
            horn.append((cw if sd == "r" else flipx(cw), {hf.replace("*", sd): 1}, .32, dict(sides=6, n=7)))
    if kind != "paw":                                          # a toe behind
        q = lambda k, y: (F[0] - .01, y, F[2] - .02 - k * .10 * r)
        add(hf, L([q(0, F[1] * .8) + (.022 * r,) * 3, q(1, .02 * r) + (.018 * r,) * 3]), .015, floor=True)
        for sd in "lr":
            cw = [q(.95, .02 * r) + (.010 * r,), q(1.35, .024 * r) + (.008 * r,), q(1.7, .003) + (.0012,)]
            horn.append((cw if sd == "r" else flipx(cw), {hf.replace("*", sd): 1}, .32, dict(sides=6, n=6)))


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


def make(kind, out):
    a = Animal(kind); add = a.add; piv = a.pivot; hair, horn = [], []; M = dict(gait="paw", saddle=.0)
    def both(lst, rows, bones, shade, **kw): lst.append((rows, bones, shade, kw)); lst.append((flipx(rows), bones, shade, kw))

    # ---------------------------------------------------------------- each animal
    if kind == "wolf":
        trunk = [(0, 1.14, -.70, .07, .08, .09), (0, 1.14, -.60, .125, .145, .15), (0, 1.14, -.44, .165, .175, .18), (0, 1.13, -.24, .165, .165, .175), (0, 1.09, 0, .195, .205, .235),
                 (0, 1.06, .20, .215, .255, .295), (0, 1.06, .37, .19, .275, .275), (0, 1.06, .49, .145, .215, .20), (0, 1.07, .57, .09, .13, .12)]
        FL = [(.145, 1.02, .47), (.16, .80, .32), (.15, .36, .36), (.15, .125, .38), (.15, .062, .42)]
        HL = [(.125, 1.13, -.47), (.17, .82, -.27), (.15, .42, -.63), (.15, .125, -.57), (.15, .06, -.53)]
        nk = [(0, 1.10, .32, .155, .20, .24), (0, 1.22, .50, .135, .175, .20), (0, 1.36, .66, .115, .145, .155), (0, 1.44, .76, .10, .12, .125)]
        piv0 = [(0, 1.18, .42), (0, 1.33, .63), (0, 1.46, .78)]
        T = [(0, 1.20, -.68), (0, 1.10, -.87), (0, .95, -1.02), (0, .79, -1.13), (0, .64, -1.20)]; tr = (.055, .02)
        H = Head((0, 1.47, .76), -.22, 1.12); mf, mh, slim, ft = 1.0, 1.0, 1.05, ("paw", "paw", 1.15); rump = (.07, 1.10, -.655)
    elif kind == "ram":
        trunk = [(0, 1.05, -.64, .09, .10, .11), (0, 1.05, -.55, .17, .18, .19), (0, 1.06, -.40, .215, .225, .235), (0, 1.05, -.20, .235, .235, .27), (0, 1.03, .02, .25, .26, .305),
                 (0, 1.03, .22, .245, .29, .31), (0, 1.05, .37, .205, .285, .27), (0, 1.06, .48, .15, .20, .19), (0, 1.07, .55, .09, .12, .11)]
        FL = [(.165, .96, .42), (.175, .76, .28), (.16, .38, .31), (.155, .15, .29), (.155, .08, .335)]
        HL = [(.15, 1.05, -.42), (.185, .77, -.24), (.165, .45, -.54), (.16, .155, -.52), (.16, .08, -.475)]
        nk = [(0, 1.13, .32, .165, .20, .23), (0, 1.27, .46, .14, .175, .19), (0, 1.42, .58, .115, .14, .145), (0, 1.50, .66, .095, .11, .11)]
        piv0 = [(0, 1.20, .40), (0, 1.38, .54), (0, 1.52, .67)]
        T = [(0, 1.13, -.62), (0, 1.09, -.69), (0, 1.03, -.735), (0, .97, -.76), (0, .92, -.77)]; tr = (.05, .035)
        H = Head((0, 1.53, .65), -.72, 1.0); mf, mh, slim, ft = .95, 1.0, .88, ("hoof", "hoof", 1.0); rump = (.085, 1.01, -.58)
    elif kind == "griffin":
        trunk = [(0, 1.27, -.80, .08, .10, .11), (0, 1.27, -.69, .15, .175, .18), (0, 1.29, -.50, .20, .22, .22), (0, 1.28, -.26, .20, .20, .20), (0, 1.24, 0, .235, .25, .28),
                 (0, 1.20, .22, .26, .31, .345), (0, 1.21, .40, .23, .33, .325), (0, 1.23, .54, .18, .255, .235), (0, 1.25, .63, .11, .16, .14)]
        FL = [(.18, 1.13, .52), (.195, .89, .36), (.18, .42, .41), (.18, .14, .42), (.18, .065, .45)]
        HL = [(.15, 1.28, -.52), (.20, .93, -.28), (.175, .49, -.71), (.175, .14, -.64), (.175, .065, -.59)]
        nk = [(0, 1.28, .36, .18, .24, .27), (0, 1.48, .54, .15, .205, .215), (0, 1.70, .67, .122, .155, .155), (0, 1.87, .75, .105, .125, .12)]
        piv0 = [(0, 1.38, .45), (0, 1.66, .65), (0, 1.90, .76)]
        T = [(0, 1.36, -.78), (0, 1.27, -1.02), (0, 1.10, -1.20), (0, .92, -1.33), (0, .80, -1.50)]; tr = (.05, .022)
        H = Head((0, 1.92, .74), -.12, 1.12); mf, mh, slim, ft = 1.15, 1.15, 1.05, ("talon", "paw", 1.3); rump = (.085, 1.22, -.75)
    elif kind == "drake":
        trunk = [(0, 1.27, -1.02, .10, .12, .12), (0, 1.27, -.88, .165, .185, .19), (0, 1.29, -.64, .225, .235, .24), (0, 1.28, -.34, .235, .235, .24), (0, 1.25, 0, .275, .28, .315),
                 (0, 1.22, .30, .30, .34, .375), (0, 1.23, .54, .265, .35, .35), (0, 1.26, .71, .20, .27, .25), (0, 1.29, .82, .12, .17, .15)]
        FL = [(.21, 1.14, .68), (.225, .88, .50), (.205, .43, .56), (.20, .15, .56), (.20, .07, .60)]
        HL = [(.17, 1.26, -.66), (.23, .93, -.38), (.20, .50, -.86), (.20, .15, -.78), (.20, .07, -.73)]
        nk = [(0, 1.32, .50, .20, .25, .28), (0, 1.52, .74, .165, .205, .22), (0, 1.80, .94, .135, .16, .165), (0, 2.08, 1.08, .115, .13, .13), (0, 2.22, 1.16, .105, .115, .115)]
        piv0 = [(0, 1.44, .64), (0, 1.80, .94), (0, 2.24, 1.17)]
        T = [(0, 1.31, -.98), (0, 1.18, -1.55), (0, 1.02, -2.15), (0, .95, -2.75), (0, 1.02, -3.35)]; tr = (.175, .022)
        H = Head((0, 2.27, 1.14), -.30, 1.35); mf, mh, slim, ft = 1.3, 1.35, 1.1, ("claw", "claw", 1.45); rump = (.115, 1.20, -.94)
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
        for t, J, m in (("f", FL, .95), ("h", HL, 1.12)):
            S, E, C, K = [A(j) for j in J[:4]]
            add("body", Ball(S * [.9, 1.03, 1], (.15 * m, .13 * m, .19 * m)), .12)
            add(t + "*0", L([row(S * [.8, 1, 1], .13 * m, .12 * m, .12 * m), row(mix(S, E, .5), .105 * m, .098 * m, .10 * m), row(E, .072 * m, .072 * m, .072 * m)]), .10)
            add(t + "*1", L([row(E, .07 * m, .07 * m, .07 * m), row(mix(E, C, .35), .074 * m, .078 * m, .078 * m), row(C, .046 * m, .048 * m, .048 * m)]), .05)
            add(t + "*2", L([row(C, .047 * m, .048 * m, .048 * m), row(K, .043 * m, .045 * m, .045 * m)]), .03)
    foot(a, "f", FL, ft[0], ft[2], horn); foot(a, "h", HL, ft[1], ft[2] * (.98 if ft[0] == ft[1] else .9), horn)

    # ---------------------------------------------------------------- heads (H.r: t, u, half width, up, down, x)
    R = H.r
    if kind == "wolf":
        add("head", L([R(-.05, -.01, .075, .085, .09), R(.05, .005, .098, .092, .10), R(.14, -.002, .090, .080, .088), R(.21, -.018, .062, .056, .060), R(.32, -.030, .047, .043, .040), R(.42, -.036, .040, .037, .030), R(.455, -.036, .030, .028, .024)]), .04)
        add("jaw", L([R(.10, -.075, .052, .03, .03), R(.24, -.078, .036, .022, .022), R(.36, -.075, .029, .018, .017), R(.42, -.072, .022, .014, .012)]), .015)
        add("head", H.ball(.075, -.045, .068, (.040, .066, .070)), .035)
        add("head", L([R(.09, .062, .024, .018, .02, .045), R(.15, .052, .022, .016, .018, .055), R(.185, .028, .012, .010, .012, .058)]), .02)
        add("head", H.ball(.452, -.020, 0, (.026, .020, .022)), .008)
        add("head", H.ball(.160, .020, .074, (.016, .017, .024)), .012, cut=True)
        add("head", L([R(.22, -.058, .10, .003, .003), R(.33, -.058, .10, .0035, .0035), R(.50, -.056, .10, .004, .004)]), .006, cut=True)
        a.eyes = [(H(.158, .020, .0575), .0225)]
        ears(a, H, [(-.005, .070, .058, .036, .026), (-.022, .118, .068, .040, .024), (-.036, .165, .074, .027, .016), (-.046, .205, .076, .004, .004)])
    elif kind == "ram":
        add("head", L([R(-.04, -.005, .075, .08, .085), R(.06, .005, .083, .088, .095), R(.16, .004, .072, .080, .090), R(.27, .002, .054, .068, .068), R(.37, -.010, .046, .050, .050), R(.43, -.022, .036, .034, .034)]), .035)
        add("jaw", L([R(.12, -.075, .042, .03, .03), R(.26, -.070, .032, .024, .022), R(.39, -.062, .026, .018, .016)]), .016)
        add("head", H.ball(.10, -.045, .048, (.032, .06, .065)), .03)
        add("head", L([R(.075, .066, .024, .018, .02, .055), R(.14, .056, .022, .016, .018, .064), R(.18, .03, .012, .010, .012, .06)]), .016)
        add("head", H.ball(.150, .026, .078, (.016, .020, .026)), .012, cut=True)
        add("head", H.ball(.405, .004, .034, (.010, .008, .014)), .006, cut=True)
        add("head", L([R(.27, -.045, .10, .003, .003), R(.36, -.043, .10, .0035, .0035), R(.50, -.046, .10, .004, .004)]), .006, cut=True)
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
    elif kind == "griffin":
        add("head", L([R(-.06, -.01, .085, .09, .095), R(.04, .012, .100, .098, .105), R(.13, .010, .090, .085, .092), R(.20, .0, .062, .064, .070)]), .05)
        add("head", L([R(.17, .0, .056, .056, .045), R(.25, .006, .044, .052, .038), R(.33, -.004, .031, .044, .030), R(.385, -.034, .019, .030, .026), R(.40, -.075, .008, .013, .016), R(.392, -.10, .003, .004, .004)]), .012)
        add("jaw", L([R(.15, -.062, .042, .022, .024), R(.25, -.058, .032, .017, .018), R(.33, -.056, .018, .010, .010)]), .012)
        add("head", L([R(.06, .075, .022, .016, .018, .058), R(.13, .064, .022, .014, .016, .070), R(.20, .036, .014, .009, .012, .058)]), .012)
        add("head", H.ball(.125, .026, .092, (.016, .021, .028)), .010, cut=True)
        add("head", H.ball(.235, .028, .047, (.010, .006, .012)), .005, cut=True)
        add("head", L([R(.12, -.040, .10, .0035, .0035), R(.24, -.038, .10, .004, .004), R(.36, -.044, .10, .004, .004)]), .005, cut=True)
        a.eyes = [(H(.125, .026, .0740), .0255)]
        ears(a, H, [(-.02, .075, .058, .022, .018), (-.05, .115, .070, .026, .016), (-.085, .155, .080, .018, .011), (-.12, .185, .085, .003, .003)])
        ring = [r for r in round_neck(nk, 270, .30, .93) if r[0] > .47 or r[3][1] > -.55]; base = surface(a, [q for _, q, _, _ in ring], [d for *_, d in ring])
        for (t, _, e, dr), p in reversed(list(zip(ring, base))):     # neck feathers in rows, lying back over the shoulders
            p = p + dr * .034 * (1 - ss(.2, .5, t)); ln = rng.uniform(.14, .18) * (1.4 - .6 * t); r = .040 * (1.3 - .5 * t)
            rows = [tuple(p + e * .02 - dr * .004) + (r * .5,), tuple(p - e * ln * .4 + dr * .020) + (r,), tuple(p - e * ln * .75 + dr * .030) + (r * .8,), tuple(p - e * ln + dr * .030) + (.002,)]
            hair.append((rows, {"neck": 1 - ss(.55, .75, t) + 1e-3, "neck1": ss(.55, .75, t) + 1e-3}, rng.uniform(.85, 1.1), dict(sides=6, n=6, up=tuple(dr), flat=.22)))
        for k in range(9):                                       # crest
            x_ = (k - 4) / 4; ln = .20 * (1.1 - .4 * abs(x_)); rows = [H(.05, .085, x_ * .04) + (.012,), H(-.03, .125, x_ * .055) + (.022,), H(-.03 - ln * .6, .15, x_ * .08) + (.018,), H(-.03 - ln, .165, x_ * .09) + (.001,)]
            hair.append((rows, {"head": 1}, rng.uniform(.8, 1.05), dict(sides=6, n=8, up=(0, 1, 0), flat=.25)))
    elif kind == "drake":
        add("head", L([R(-.06, -.005, .080, .085, .085), R(.05, .005, .098, .085, .085), R(.15, .0, .088, .072, .075), R(.26, -.015, .062, .050, .050), R(.38, -.022, .052, .042, .040), R(.46, -.026, .045, .038, .032), R(.50, -.030, .030, .024, .022)]), .04)
        add("jaw", L([R(.08, -.078, .066, .03, .03), R(.24, -.080, .048, .022, .022), R(.38, -.078, .040, .019, .018), R(.46, -.076, .028, .015, .013)]), .015)
        add("head", L([R(.04, .070, .024, .018, .02, .062), R(.12, .062, .024, .018, .018, .076), R(.19, .030, .014, .010, .012, .068)]), .014)
        add("head", H.ball(.07, -.045, .075, (.035, .055, .070)), .03); add("head", H.ball(.455, .006, .024, (.016, .014, .024)), .012)
        add("head", H.ball(.130, .026, .088, (.018, .018, .028)), .010, cut=True); add("head", H.ball(.475, .008, .034, (.009, .007, .011)), .005, cut=True)
        add("head", L([R(.14, -.056, .12, .0035, .0035), R(.30, -.060, .12, .004, .004), R(.56, -.060, .12, .004, .004)]), .005, cut=True)
        a.eyes = [(H(.130, .026, .0700), .0220)]
        both(horn, [H(-.01, .055, .055) + (.044,), H(-.10, .10, .075) + (.037,), H(-.22, .125, .105) + (.027,), H(-.34, .175, .115) + (.015,), H(-.42, .24, .105) + (.001,)], {"head": 1}, 1., sides=9, n=22)
        both(horn, [H(.0, -.03, .085) + (.026,), H(-.07, -.035, .125) + (.019,), H(-.16, -.02, .155) + (.001,)], {"head": 1}, 1., sides=8, n=10)
        both(horn, [H(.03, -.075, .070) + (.018,), H(-.03, -.105, .095) + (.012,), H(-.09, -.12, .11) + (.001,)], {"head": 1}, 1., sides=7, n=8)
    else:
        add("head", L([R(-.06, .0, .135, .095, .085), R(.06, .005, .145, .088, .080), R(.18, -.005, .115, .068, .062), R(.30, -.020, .083, .046, .042), R(.40, -.030, .062, .034, .030), R(.45, -.034, .040, .022, .020)]), .05)
        add("jaw", L([R(.05, -.070, .105, .028, .030), R(.20, -.070, .080, .022, .022), R(.34, -.066, .055, .017, .016), R(.42, -.062, .034, .013, .011)]), .015)
        add("head", H.ball(.02, -.03, .115, (.045, .055, .085)), .04)
        add("head", H.ball(.135, .055, .080, (.034, .030, .044)), .02); add("head", H.ball(.140, .058, .108, (.014, .018, .026)), .010, cut=True)
        add("head", H.ball(.425, -.014, .030, (.008, .007, .010)), .004, cut=True)
        add("head", L([R(.08, -.050, .17, .0035, .0035), R(.25, -.052, .17, .004, .004), R(.52, -.050, .17, .004, .004)]), .005, cut=True)
        a.eyes = [(H(.138, .058, .0950), .0250)]
        for k in range(5):
            an = -.15 + k * .38; p = lambda o, bk: H(-.05 - bk, .0 + np.sin(an) * (.085 + o * .8), np.cos(an) * (.135 + o))
            both(horn, [p(-.01, 0) + (.020,), p(.035, .06) + (.015,), p(.07, .15) + (.001,)], {"head": 1}, 1., sides=7, n=8)
    if kind in ("drake", "lizard"):                              # spines from the neck to the tail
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
            s_ += h * (1.15 if kind == "drake" else 1.0)
    dockl = spline(T, 60)
    if kind == "wolf":                                           # a full brush, a ruff and breeches
        for k in range(150):
            s0 = rng.random() ** .85; i0 = int(s0 * 57); p = dockl[i0]; d = dockl[i0 + 1] - p; d /= np.linalg.norm(d); a_ = rng.uniform(0, 2 * np.pi); side = A([np.cos(a_), 0, 0]) + np.cross([1, 0, 0], d) * np.sin(a_)
            ln = .20 * rng.uniform(.8, 1.15); r = rng.uniform(.020, .028); fat = .075 * np.sin(np.pi * min(.12 + s0 * .8, 1)) ** .7
            hair.append(([tuple(p + side * .012) + (r * .6,), tuple(p + d * ln * .3 + side * fat * .8) + (r * 1.1,), tuple(p + d * ln * .7 + side * fat) + (r * .9,), tuple(p + d * ln * 1.15 + side * fat * .75) + (.001,)], {"tail%d" % min(int(s0 * 4), 3): 1}, rng.uniform(.8, 1.1), dict(sides=5, n=6, up=tuple(side), flat=.5)))
        ring = round_neck(nk, 280, .05, .97) + [r for r in round_neck(nk, 420, .05, .60) if r[3][1] < -.25]; base = surface(a, [q for _, q, _, _ in ring], [d for *_, d in ring])
        for (t, _, e, dr), p in zip(ring, base):
            p = p + dr * .030 * (1 - ss(.2, .5, t)); ln = rng.uniform(.14, .21) * (1.15 - .4 * t); r = rng.uniform(.024, .032); fall = -e + A([0, -.45, 0])
            hair.append(([tuple(p + e * .02 - dr * .008) + (r * .6,), tuple(p + fall * ln * .35 + dr * .026) + (r,), tuple(p + fall * ln * .75 + dr * .040) + (r * .7,), tuple(p + fall * ln * 1.1 + dr * .036) + (.001,)], {"neck": 1 - ss(.5, .8, t) + 1e-3, "neck1": ss(.5, .8, t) + 1e-3}, rng.uniform(.8, 1.12) * (1.35 if dr[1] < -.2 else 1.), dict(sides=5, n=6, up=tuple(dr), flat=.4)))
    if kind == "griffin":                                        # lion's tuft
        p = A(T[4]); d = A([0, -.35, -.94])
        for k in range(26):
            a_ = rng.uniform(0, 6.28); side = A([np.cos(a_), np.sin(a_), 0]); ln = rng.uniform(.18, .27); hair.append(([tuple(p - d * .05 + side * .012) + (.013,), tuple(p + d * ln * .4 + side * .045) + (.022,), tuple(p + d * ln + side * .02 + A([0, -.05, 0])) + (.001,)], {"tail3": 1}, rng.uniform(.35, .5), dict(sides=5, n=7)))

    # ---------------------------------------------------------------- skin and masks
    allp = A([p[1].tolist() for p in a.pivots.values()]); hi = (max(.45, allp[:, 0].max() + .2), 2.75 if kind == "drake" else H(0, .3)[1], H(.6, 0)[2] + .08)
    P, N, I, cav = a.build(h=.0125 if kind == "drake" else .010, lo=(-.02, -.04, T[4][2] - .12), hi=hi); B, W = a.weights(P)
    x, y, f = np.abs(P[:, 0]), P[:, 1], P[:, 2]; keys = list(a.pivots); dom = np.array(keys)[B[:, 0]]
    isin = lambda *p: np.array([k.startswith(p) for k in dom]); leg = isin("fl", "fr", "hl", "hr"); fleg = isin("fl", "fr"); head = isin("head", "jaw", "ear"); neck = isin("neck"); tail = isin("tail"); body = isin("body")
    ht, hu = (P - H.P) @ H.fd / H.k, (P - H.P) @ H.up / H.k
    ax = spline([t[1:3] for t in T[::-1]] + [t[1:3] for t in trunk[1:-2]] + [t[1:3] for t in nk[1:]], 160)
    di = np.concatenate([((q[:, None, 1:] - ax[None]) ** 2).sum(2).argmin(1) for q in np.array_split(P, 40)])
    tn = np.gradient(ax, axis=0); tn /= np.linalg.norm(tn, axis=1)[:, None]; al = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ax, axis=0), axis=1))])
    ns = (y - ax[di, 0]) * tn[di, 1] - (f - ax[di, 1]) * tn[di, 0]; lat = ns / (np.hypot(ns, x) + 1e-6)      # 1 = along the back, -1 = underneath
    belly = np.where(~leg & ~head, ss(-.45, -.80, lat), 0); belly = np.maximum(belly, np.where(leg, ss(.10, .03, x) , 0))
    if kind == "lizard": belly = np.maximum(belly, np.where(leg, ss(-.2, -.6, N[:, 1]) * .8, 0))
    knee = HL[2][1]; legs = np.where(leg | body, ss(knee * 1.45, knee * .8, y), 0); muz = 0 * y; hoof = 0 * y; sc = 0 * y
    eye = np.linalg.norm(np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - A(a.eyes[0][0]), axis=1); rim = ss(a.eyes[0][1] * 2., a.eyes[0][1] * 1.35, eye)
    if kind == "wolf":
        belly = np.maximum(belly, np.where(head, np.maximum(ss(-.01, -.045, hu) , ss(.20, .30, ht) * ss(.012, -.012, hu)), 0)); belly = np.maximum(belly, legs * ss(.0, 1., legs) * .8); legs = 0 * y
        hoof = np.maximum(np.where(isin("head"), ss(.434, .444, ht) * ss(-.050, -.040, hu), 0), rim); sc = np.where(body | tail, ss(.35, .85, lat), 0) + np.where(neck, ss(.3, .8, lat), 0) + np.where(head, ss(.04, .07, hu) * ss(.14, .04, ht) * .8, 0) + np.where(isin("tail3"), ss(T[3][1], T[4][1], y), 0)
        ruff = np.where(neck | (body & (f > .36) & (y > .84)), 1., 0); belly *= 1 - ruff; sc = np.maximum(sc, ruff * .8)      # dark skin under the ruff
    elif kind == "ram":
        belly *= .5; muz = np.maximum(np.where(isin("head", "jaw"), ss(-.02, .05, ht + rng.normal(0, .003, len(y))), 0), isin("ear") * 1.); hoof = np.where(isin("fl_hoof", "fr_hoof", "hl_hoof", "hr_hoof"), ss(.088, .074, y), 0); legs = np.where(leg, ss(knee * 1.35, knee * 1.15, y), 0)
    elif kind == "griffin":
        legs = np.where(fleg, ss(.68, .58, y), 0); muz = np.where(head, 1., 0); muz = np.maximum(muz, np.where(neck, ss(1.55, 1.8, y), 0)); hoof = np.where(isin("head", "jaw"), ss(.185, .20, ht + np.abs(hu) * .15), 0)
    else:
        sc = np.where(leg, ss(.30, .55, y) if kind == "lizard" else ss(.55, .85, y), np.where(head, ss(-.02, .03, hu), 1 - belly)); belly = np.maximum(belly, np.where(head, ss(-.06, -.085, hu), 0)); legs *= .9
    U = np.where(head, al[-1] + ht * H.k, np.where(leg, y * .9, al[di])); V = np.where(head, hu * 1.2 + x * .4, np.where(leg, f + x * .4, np.arctan2(x, ns) * (.16 if kind != "lizard" else .19)))
    hide = dict(P=P, N=N, I=I, C=np.stack([np.clip(belly, 0, 1), np.clip(legs, 0, 1), np.clip(muz, 0, 1), cav], 1), UV=np.stack([U, V], 1), UV2=np.stack([np.clip(sc, 0, 1), np.clip(hoof, 0, 1)], 1), B=B, W=W)

    # ---------------------------------------------------------------- fit the saddle to the finished body
    LL = trunk[-1][2] - trunk[0][2]; m = body & (np.abs(f - M["saddle"]) < .07); H_, lowy = y[m].max(), y[m].min(); g = body & (np.abs(f - M["saddle"] + .08 * LL) < .05)
    D = (H_ - lowy) / 2; W_ = x[m].max(); a.pivots["body"] = ("", A([0, H_ - D, 0]))
    nb, bb = {"wolf": ((.29, -.045, .060, .062), (.03, 0, .112, .115)), "ram": ((.31, -.012, .060, .080), (.055, 0, .096, .105)), "griffin": ((.17, -.01, .070, .076), (.03, 0, .115, .118)),
              "drake": ((.33, -.040, .070, .070), (.03, 0, .112, .104)), "lizard": ((.29, -.030, .098, .066), (-.03, 0, .165, .108))}[kind]
    band = lambda b: [list(A(H(b[0], b[1])) * [1, 1, -1]), b[2] * H.k, b[3] * H.k]
    a.meta = {"eyes": [[e[0][0], e[0][1], -e[0][2], e[1] * H.k] for e in a.eyes], "eye_out": [.90, .15, -.40], "saddle_z": -M["saddle"], "hdir": [0, H.fd[1], -H.fd[2]], "noseband": band(nb), "browband": band(bb),
              "plan": {"H": H_, "L": LL, "W": W_, "D": D, "belly": H_ - D - y[g].min()}, "sprawl": kind == "lizard"}
    print({k: round(float(v), 3) for k, v in a.meta["plan"].items()})
    S = {"hide": hide}
    if hair: S["hair"] = strands(a, hair)
    S["horn"] = strands(a, horn); save(out, a, S)


if __name__ == "__main__": make(sys.argv[1], sys.argv[2])
