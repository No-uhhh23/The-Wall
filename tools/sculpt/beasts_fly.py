"""Flying monsters: moths, birds, a bat, wisps. Origin at the middle of the body."""
from beast import *
L = Loft
lerp = lambda a, b, t: a * (1 - t) + b * t


class Fly(Beast):
    def __init__(s, name, d):
        super().__init__(name, d); s.B_ = s.sh["body"]; s.span = s.sh["span"]; s.soft = .02; s.pivot("body", "", (0, 0, 0)); s.at_mouth = V3(0, 0, s.B_[2]); s.meta["mouth_on"] = "head"

    def wings(s, at, elbow):
        for sd, sg in (("l", -1), ("r", 1)): M = V3(sg, 1, 1); s.pivot("wing_" + sd, "body", A(at) * M); s.pivot("wing_%s_tip" % sd, "wing_" + sd, A(elbow) * M)

    def go(s, h=.010, tris=5000, m=.12, ext=None):
        x, y0, y1, z0, z1 = ext; s.sculpt(h, (-.02, y0, z0), (x, y1, z1)); s.tris = tris; return s


def moth(name, d, glass=False):
    s = Fly(name, d); bx, by, bz = s.B_; c, b, dt = s.c["skin"], s.c["belly"], s.c["detail"]; S = s.span; k = bx / .16; q = lambda y, z, w, u=None: (0, y * k, z * k, w * k, (u or w) * k, (u or w) * k)
    s.use(c, FUR); s.add("body", L([q(.01, -.12, .09), q(.02, -.02, .15, .14), q(.02, .12, .155, .15), q(.01, .24, .09)]), .03)
    for i in range(7): t = i / 6; z = -.14 - .42 * t; w = .125 * (1 - .65 * t ** 1.5); s.use(mix(b, c, .5 * (i % 2)), FUR if not glass else CHITIN); s.add("body", L([q(-.01 - .10 * t, z + .035, w * .85), q(-.01 - .10 * t, z, w), q(-.015 - .10 * t, z - .035, w * .8)]), .012)
    h = V3(0, .02 * k, .30 * k); s.pivot("head", "body", h); s.use(c, FUR); s.add("head", Ball(h, (.095 * k, .09 * k, .085 * k)), .02); s.eye(h + V3(.072, .015, .035) * k, .052 * k, (.8, .2, .55), pupil=None); s.use(dark(c, .4), CHITIN)
    s.tube([tuple(h + V3(0, -.05, .06) * k) + (.012 * k,), tuple(h + V3(0, -.12, .12) * k) + (.010 * k,), tuple(h + V3(0, -.15, .06) * k) + (.007 * k,), tuple(h + V3(0, -.11, .05) * k) + (.004 * k,)], "head", dark(c, .5), None, CHITIN, sides=5, n=10); s.at_mouth = h + V3(0, -.05, .1) * k
    a0, a1, a2 = h + V3(.03, .07, .04) * k, h + V3(.14, .24, .16) * k, h + V3(.30, .30, .20) * k; s.tube([tuple(a0) + (.009 * k,), tuple(a1) + (.007 * k,), tuple(a2) + (.002,)], "head", dark(dt, .4), dt, CHITIN, sides=5, n=8, mirror=True)
    for i in range(11):                                                              # feathered antennae
        t = .12 + .85 * i / 10; p = a0 * (1 - t) ** 2 + a1 * 2 * t * (1 - t) + a2 * t * t; ln = .10 * k * np.sin(np.pi * min(t * .9 + .12, 1)) + .015
        for sg in (1, -1): s.tube([tuple(p) + (.0045 * k,), tuple(p + V3(-.10 * sg + .25, .15 + .55 * sg * .2, .75 * sg) * ln) + (.001,)], "head", dt, light(dt, .4), CHITIN, sides=3, n=2, mirror=True)
    for i, z in enumerate((.17, .10, .02)):                                          # thin jointed legs, held under
        p = V3(.07, -.09, z) * k; e = p + V3(.10, -.05, .07 - .06 * i) * k; f = e + V3(-.03, -.16, -.03 - .03 * i) * k; s.tube([tuple(p) + (.014 * k,), tuple(e) + (.012 * k,), tuple(f) + (.007 * k,), tuple(f + V3(.0, -.05, .035) * k) + (.002,)], "body", dark(c, .45), dark(c, .2), CHITIN, sides=5, n=9, mirror=True)
    hz = .14 * k; at = V3(.09, .07, .14) * k; s.wings(at, at + V3(0, -.015, -.15) * k); g = s.c.get("glow", s.c["eye"])
    def wing(bone, o, R0, a0_, a1_, edge, eye_at, lift):                               # rays of veins, scalloped edge
        nr, na = 9, 13; r = np.linspace(0, 1, nr)[:, None]; an = np.linspace(a0_, a1_, na)[None]; u = np.linspace(0, 1, na)[None]; rad = R0 * edge(u) * (1 - .035 * (np.arange(na) % 2)[None])
        X = o[0] + r * rad * np.cos(an); Z = o[2] + r * rad * np.sin(an); Y = o[1] + lift * (r * 1.) + .02 * k * np.sin(r * np.pi) * (1 - (np.arange(na) % 2)[None] * .7)
        G = np.stack([X, Y, Z], 2); rr = np.broadcast_to(r, X.shape).ravel(); vein = np.broadcast_to((np.arange(na) % 2)[None] == 0, X.shape).ravel(); P = G.reshape(-1, 3)
        C = mix(dt, c, .35)[None] * (1 - rr)[:, None] * .9 + dt[None] * rr[:, None]; C = np.where((vein)[:, None], C * .62, C); band = ss(.62, .72, rr) * ss(.92, .84, rr); C = C * (1 - band * .75)[:, None] + light(b, .55)[None] * (band * .75)[:, None]; C = np.where((rr > .93)[:, None], C * .45, C)
        e = V3(o[0] + R0 * eye_at[1] * np.cos(eye_at[0]), 0, o[2] + R0 * eye_at[1] * np.sin(eye_at[0])); s.sheet(G, bone, dt, cols=np.clip(C, 0, 1), mirror=True, open_=1.); y = o[1] + lift * eye_at[1] + .012 * k
        for rad_, col, sf in ((.115, dark(c, .75), "extra"), (.085, g, "glow"), (.042, dark(c, .85), "extra")):
            for sy in (1, -1): s.ball(V3(e[0], y + sy * (.012 * k + .002 * (.12 - rad_) * 40 * k * .1), e[2]), (S * rad_, .006 * k, S * rad_ * .8), bone, (1, 1, 1) if sf == "glow" else col, CHITIN, surf=sf, seg=12, rings=4, mirror=True)
        for i in range(0, na, 2):
            pts = G[:, i]; s.tube([tuple(pts[0]) + (.010 * k,), tuple(pts[4]) + (.006 * k,), tuple(pts[-1]) + (.0012,)], bone, dark(dt, .45), dt, CHITIN, sides=4, n=5, mirror=True, surf="crystal" if glass else "extra")
    wing("wing_*", at, S * 1.02, 1.05, -.42, lambda u: .92 + .14 * np.cos((u - .32) * 4.4), (.35, .60), .05 * k); wing("wing_*_tip", at + V3(0, -.015, -.15) * k, S * .78, -.05, -1.35, lambda u: .86 + .20 * np.sin(u * 3.0), (-.62, .58), .0)
    s.go(.0095 * k, 3800 if not glass else 4200, ext=(.32 * k, -.32 * k, .30 * k, -.72 * k, .48 * k)); s.tufts(260, lambda P, N, bb: s.isin("body") * (P[:, 2] > -.1 * k) * 1. + s.isin("head") * .4, .085 * k, .011 * k, None, light(c, .5), lift=.8, flow=lambda p, n: (0, .1, -1))
    s.tufts(70, lambda P, N, bb: s.isin("body") * (P[:, 2] < -.2 * k), .05 * k, .010 * k, None, light(b, .4), lift=.4, flow=lambda p, n: (0, 0, -1)); return s


def frostwisp(d): return moth("frostwisp", d)


def glassmoth(d):
    s = moth("glassmoth", d, True); r = s.rng; ice = s.c["detail"]; m = np.where(s.isin("body") & (s.N[:, 1] > .35))[0]
    for i in r.choice(m, 20): s.crystal(s.P[i], s.N[i] + V3(0, .3, -.8), r.uniform(.013, .024), r.uniform(.06, .17), "body", mix(ice, (.8, .7, 1), r.uniform(0, .5)))
    for k in range(7): a = .9 - .2 * k; s.crystal(V3(.12, .10, .15) + V3(np.cos(a), .04, np.sin(a)) * s.span * (.97 + .06 * np.cos((k / 6 - .3) * 4)), (np.cos(a), .1, np.sin(a)), .014, r.uniform(.08, .15), "wing_*", ice, mirror=True)
    return s


def feather(s, at, d, up, ln, w, bone, col, tip, mirror=True, bar=.0):
    """One flight feather: a cambered blade with a shaft."""
    d, up = unit(d), unit(up); x = unit(np.cross(d, up)); P, N, I, C = [], [], [], []; n = 6
    for i in range(n):
        t = i / (n - 1); ww = w * (.35 + .65 * min(t * 3.2, 1)) * (1 - max(t - .78, 0) / .22 * .8); c = A(at) + d * ln * t - up * ln * .05 * t * t
        for j, u in enumerate((-1, 0, 1)): P.append(c + x * u * ww - up * abs(u) * ww * .22); N.append(up); cc = mix(col, tip, ss(.45, 1, t)); C.append(cc * (.72 if j == 1 else 1.) * (1 - bar * (int(t * 5.01) % 2)))
    for i in range(n - 1):
        for j in range(2): a = i * 3 + j; I += [[a, a + 1, a + 3], [a + 1, a + 4, a + 3]]
    s.mesh(P, N, I, bone, col, 0, surf="wing", cols=np.clip(C, 0, 1), along=np.repeat(np.linspace(0, 1, n), 3), mirror=mirror)


def bird(name, d, lion=False):
    s = Fly(name, d); bx, by, bz = s.B_; k = bx / .24; c, b, dt = s.c["skin"], s.c["belly"], s.c["detail"]; S = s.span; dk = dark(c, .45); q = lambda x, y, z, w, u=None, dn=None: (x * k, y * k, z * k, w * k, (u or w) * k, (dn or u or w) * k)
    s.use(c, FUR); s.add("body", L([q(0, .02, -.52, .09, .06), q(0, .02, -.34, .17, .13), q(0, 0, -.05, .235, .20, .22), q(0, .03, .20, .24, .19, .24), q(0, .09, .38, .16, .15, .19)]), .04); s.add("body", L([q(.17, .13, .24, .07, .08), q(.22, .10, .06, .06, .09), q(.16, .04, -.12, .03, .05)]), .05)
    nb = V3(0, .11, .36) * k; P0 = nb + (V3(0, .20, .20) if not lion else V3(0, .24, .16)) * k; s.pivot("neck", "body", nb); s.pivot("head", "neck", P0); nw = .085 if not lion else .13; s.use(b, SKIN if not lion else FUR); s.add("neck", L([tuple(nb - V3(0, .02, .05) * k) + (nw * 1.35 * k,) * 3, tuple((nb + P0) / 2 + V3(0, -.02, .05) * k) + (nw * k,) * 3, tuple(P0) + (nw * .92 * k,) * 3]), .03)
    H = lambda x, y, z: P0 + V3(x, y, z) * k; r = lambda *a: tuple(H(*a[:3])) + tuple(v * k for v in (a[3], a[4], a[5] if len(a) > 5 else a[4])); z = 1.25 if lion else 1.
    s.use(b, SKIN if not lion else FUR); s.add("head", L([r(0, .0, -.06 * z, .085 * z, .08 * z), r(0, .03, .03, .108 * z, .092 * z), r(0, .02, .11 * z, .085 * z, .07 * z), r(0, .0, .16 * z, .055 * z, .055 * z)]), .02); s.use(dt, HORN)
    s.add("head", L([r(0, .02, .13 * z, .052 * z, .05 * z, .028 * z), r(0, .02, .22 * z, .043 * z, .045 * z, .026 * z), r(0, -.03, .31 * z, .028 * z, .032 * z, .02), r(0, -.105, .335 * z, .008, .012, .012)]), .012); s.pivot("jaw", "head", H(0, -.03, .09 * z)); s.add("jaw", L([r(0, -.045, .12 * z, .042 * z, .018, .02), r(0, -.05, .21 * z, .032 * z, .014, .016), r(0, -.062, .275 * z, .012, .008, .01)]), .008)
    s.use((.10, .03, .03), SKIN); s.add("head", L([r(0, -.026, .11 * z, .06, .004), r(0, -.03, .24 * z, .06, .005), r(0, -.05, .36 * z, .06, .004)]), .004, cut=True); s.add("head", Ball(H(.030 * z, .035, .20 * z), (.012 * k, .010 * k, .020 * k)), .004, cut=True); s.use(mix(b, c, .4)); s.add("head", L([r(.060 * z, .075, .02, .03, .016), r(.082 * z, .068, .08 * z, .032, .016), r(.05 * z, .045, .14 * z, .02, .012)]), .012); s.eye(H(.083 * z, .036, .078 * z), .026 * z * k, (.85, .1, .5), pupil="round"); s.at_mouth = H(0, -.03, .34 * z)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("talon_" + sd, "body", V3(sg * .11, -.15, .05 if not lion else .24) * k)
    t = V3(.11, -.15, .05 if not lion else .24) * k; f = t + V3(.02, -.20, -.04) * k; s.use(c, FUR, 0, 1); s.add("talon_*", L([tuple(t + V3(0, .06, .01) * k) + (.075 * k, .10 * k, .10 * k), tuple(t + V3(.01, -.08, .0) * k) + (.055 * k, .07 * k, .07 * k), tuple(f + V3(0, .04, .0) * k) + (.024 * k,) * 3]), .02); s.use(dt, SCALE); s.add("talon_*", L([tuple(f + V3(0, .05, 0) * k) + (.022 * k,) * 3, tuple(f + V3(0, -.08, .03) * k) + (.020 * k,) * 3]), .01); g = f + V3(0, -.09, .03) * k
    for x, zz in ((-.055, .09), (.0, .115), (.055, .09), (.0, -.075)):
        e = g + V3(x, -.035, zz) * k; s.add("talon_*", L([tuple(g) + (.018 * k,) * 3, tuple((g + e) / 2 + V3(0, .012, 0) * k) + (.016 * k,) * 3, tuple(e) + (.014 * k,) * 3]), .008); s.spike(e, (x * 2, -.55, np.sign(zz)), .013 * k, .085 * k, "talon_*", (.09, .08, .08), (.30, .27, .25), bend=(0, -.03 * k, 0), mirror=True)
    if lion:                                                                       # a lion's hindquarters, tucked in flight
        o = V3(.13, -.02, -.34) * k; kn = o + V3(.05, -.16, .10) * k; hk = kn + V3(0, -.12, -.20) * k; tt = hk + V3(0, -.13, .06) * k; T = lambda p, w, u=None: tuple(p) + (w * k, (u or w) * k, (u or w) * k); s.pivot("hind_l", "body", o * MIR); s.pivot("hind_r", "body", o); s.use(mix(c, b, .35), FUR, 0, 1); s.add("hind_*", L([T(o, .10, .15), T(kn, .062, .08), T((kn + hk) / 2, .05, .06), T(hk, .035, .04), T(tt, .035, .035), T(tt + V3(0, -.02, .09) * k, .048, .03)]), .03)
        for x in (-.03, 0, .03): s.spike(tt + V3(x, -.03, .13) * k, (0, -.4, 1), .010 * k, .045 * k, "hind_*", (.09, .08, .08), mirror=True)
    s.use(c, FUR, 0, 0); at = V3(.20, .10, .16) * k; el = at + V3(.40, .06, .06) * S / 1.3; w3 = V3(.62, .02, .06) * S / 1.3; s.wings(at, el); s.pivot("tail0", "body", V3(0, .02, -.46) * k)
    T = lambda p, w, u=None: tuple(p) + (w * k, (u or w) * k, (u or w) * k); s.add("wing_*", L([T(at - V3(.04, 0, 0) * k, .10, .075), T((at + el) / 2 + V3(0, .02, .03), .085, .055), T(el, .055, .042)]), .03); s.add("wing_*_tip", L([T(el, .052, .042), T(el + w3 * .55, .038, .032), T(el + w3 * .95, .016, .014)]), .02); up = V3(0, 1, .06)
    for lay, (n, l0, l1, wd, y, cc) in enumerate(((9, .40, .50, .052, -.012, dk), (9, .24, .30, .046, .018, c), (9, .13, .17, .040, .040, light(c, .12)))):
        for i in range(n): u = i / (n - 1); p = at + (el - at) * u + V3(0, y, -.02 + .015 * lay) * k; ln = (l0 + (l1 - l0) * u) * k * S / 1.3; feather(s, p, (.10 + .22 * u, -.03, -1), up, ln, wd * k, "wing_*", cc, dark(cc, .3) if lay == 0 else light(cc, .1), bar=.12 if lay == 0 else 0)
    for lay, (n, l0, l1, wd, y, cc) in enumerate(((10, .50, .78, .050, -.010, dk), (9, .28, .32, .042, .014, c), (8, .15, .16, .034, .030, light(c, .12)))):
        for i in range(n): u = i / (n - 1); a = .30 + 1.12 * u ** 1.25; p = el + w3 * (u * .95) + V3(0, y, -.01) * k; ln = (l0 + (l1 - l0) * np.sin(u * 2.2)) * k * S / 1.3; feather(s, p, (np.sin(a), .02 + .06 * u, -np.cos(a)), up, ln, wd * k * (1 - .18 * u), "wing_*_tip", cc, (.05, .04, .04) if lay == 0 else light(cc, .1), bar=.12 if lay == 0 else 0)
    if not lion:
        for i in range(9): a = (i - 4) * .13; feather(s, V3(np.sin(a) * .08, .03 - abs(i - 4) * .004, -.44) * k, (np.sin(a), -.05, -np.cos(a)), up, (.44 - .015 * abs(i - 4)) * k, .055 * k, "tail0", dk, dark(dk, .3), mirror=False, bar=.15)
    else:
        s.tube([(0, .03 * k, -.44 * k, .035 * k), (0, .02 * k, -.70 * k, .024 * k), (0, .10 * k, -.95 * k, .018 * k)], "tail0", c, None, FUR, sides=7, n=9)
        for i in range(12): a = 6.28 * i / 12; feather(s, V3(np.cos(a) * .012, .10 + np.sin(a) * .012, -.94) * k, (np.cos(a) * .3, np.sin(a) * .3 + .15, -1), (np.cos(a), np.sin(a), .1), .20 * k, .022 * k, "tail0", dk, c, mirror=False)
    s.go(.0105 * k, 5200, ext=(.72 * k * max(S / 1.3 / k, 1), -.56 * k, .62 * k, -.62 * k, 1.0 * k)); r_ = s.rng
    def cover(n, where, ln, w, col, tip, lift=.2):
        w_ = np.clip(where(s.P, s.N, s.dom), 0, 1); keys = list(s.pivots)
        for i in r_.choice(len(w_), n, p=w_ / w_.sum()):
            nn = s.N[i]; dd = V3(0, -.12, -1) + r_.normal(size=3) * .14; dd = unit(dd - nn * (dd @ nn)); cc = (s.C[i] if col is None else A(col)) * r_.uniform(.8, 1.12); feather(s, s.P[i] - nn * .004, dd + nn * lift, nn, ln * r_.uniform(.8, 1.2), w, s.dom[i], np.clip(cc, 0, 1), np.clip(cc * .72 if tip is None else A(tip), 0, 1), mirror=False)
    body = lambda P, N, bb: s.isin("body") * (P[:, 2] > -.5 * k); cover(300, body, .12 * k, .036 * k, None, None); cover(60, lambda P, N, bb: s.isin("talon") * (P[:, 1] > -.30 * k) * 1., .09 * k, .026 * k, None, None)
    if lion: cover(170, lambda P, N, bb: s.isin("neck") + s.isin("head") * (P[:, 2] < P0[2] + .02) * .5, .12 * k, .030 * k, None, light(b, .3)); s.spike(H(.07, .10, -.02), (.5, 1, -.7), .03 * k, .15 * k, "head", c, light(c, .3), bend=(0, .0, -.03), kind=FUR, mirror=True)
    else:                                                                          # the ragged ruff round a bald neck
        for i in range(34): a = r_.uniform(0, 6.28); dv = V3(np.cos(a), np.sin(a) * .8, .25); feather(s, nb + V3(np.cos(a) * .10, np.sin(a) * .09 - .02, -.01) * k, dv + r_.normal(size=3) * .2 + V3(0, -.1, .2), V3(0, 0, 1) + dv * .3, r_.uniform(.11, .17) * k, .030 * k, "neck", light(c, .25), light(c, .55), mirror=False)
        s.shade((.62, .22, .20), s.isin("head", "neck") * ss(.5, .0, s.open) * .8); s.tufts(26, lambda P, N, bb: s.isin("head", "neck") * (N[:, 1] > .1) * (P[:, 2] < P0[2] + .05), .05 * k, .004, dk, lift=1.2)
    return s


def sunscar_vulture(d): return bird("sunscar_vulture", d)
def crag_gryphon(d): return bird("crag_gryphon", d, True)


def duskwing_bat(d):
    s = Fly("duskwing_bat", d); k = s.B_[0] / .14; c, b, m = s.c["skin"], s.c["belly"], s.c["detail"]; S = s.span; q = lambda y, z, w, u=None: (0, y * k, z * k, w * k, (u or w) * k, (u or w) * k); s.use(c, FUR)
    s.add("body", L([q(-.02, -.24, .06), q(-.01, -.12, .115), q(.01, .06, .145, .135), q(.03, .18, .10)]), .03); h = V3(0, .06, .24) * k; s.pivot("head", "body", h); s.pivot("jaw", "head", h + V3(0, -.03, .02) * k); R = lambda y, z, w, u, dn=None, x=0.: (h[0] + x * k, h[1] + y * k, h[2] + z * k, w * k, u * k, (dn or u) * k)
    s.add("head", L([R(0, -.05, .09, .085), R(.01, .02, .105, .095, .08), R(-.01, .09, .075, .06, .05), R(-.02, .14, .05, .042, .035)]), .02); s.use(b, SKIN); s.add("head", L([R(.03, .125, .030, .05, .02), R(.035, .155, .028, .035, .03)]), .012); s.use((.10, .03, .04)); s.add("head", L([R(-.052, .03, .1, .004), R(-.055, .12, .1, .010), R(-.055, .20, .1, .014)]), .004, cut=True); s.add("head", Ball(h + V3(.013, .015, .178) * k, (.008 * k, .012 * k, .014 * k)), .003, cut=True); s.use(c, FUR); s.add("jaw", L([R(-.078, .01, .07, .022), R(-.085, .08, .05, .018), R(-.078, .135, .03, .014)]), .012)
    s.eye(h + V3(.062, .035, .085) * k, .022 * k, (.6, .3, .7), pupil=None); s.at_mouth = h + V3(0, -.05, .17) * k; P0 = h
    for x, l in ((.022, .055), (.045, .025)): s.spike(h + V3(x, -.042, .148 - x) * k, (0, -1, .1), .008 * k, l * k, "head", (.92, .88, .78), mirror=True); s.spike(h + V3(x, -.068, .135 - x) * k, (0, 1, .1), .006 * k, l * .5 * k, "jaw", (.92, .88, .78), mirror=True)
    e = h + V3(.06, .07, .0) * k; f = (.35, .05, 1)
    for w, off, cc in ((.075, 0, c), (.050, .014, mix(b, (.5, .2, .22), .5))): s.tube([tuple(e + V3(0, 0, off) * k) + (w * .55 * k,), tuple(e + V3(.05, .09, off - .01) * k) + (w * k,), tuple(e + V3(.09, .19, off - .03) * k) + (w * .62 * k,), tuple(e + V3(.115, .27, off - .05) * k) + (.002,)], "head", dark(cc, .1), cc, SKIN, sides=8, n=8, flat=.28, up=f, mirror=True, open_=.85)
    at = V3(.10, .05, .08) * k; el = at + V3(.40 * S, .03, .02); s.wings(at, el); T = lambda p, w: tuple(p) + (w * k,); s.use(c, FUR); s.add("wing_*", L([T(at - V3(.03, 0, 0), .05) + (.045 * k, .045 * k), T((at + el) / 2 + V3(0, .01, .03), .026) + (.03 * k, .03 * k), T(el, .020) + (.02 * k, .02 * k)]), .02)
    fin = [el + V3(.52, .03, .06) * S, el + V3(.50, .0, -.24) * S, el + V3(.28, -.02, -.44) * S, el + V3(.0, -.02, -.46) * S]; bone = dark(m, .35)
    for g in fin: s.tube([T(el, .016), T((el + g) / 2 + V3(0, .015, .012), .011), T(g, .003)], "wing_*_tip", bone, m, SKIN, sides=5, n=6, mirror=True)
    s.spike(el, (.1, .5, 1), .014 * k, .09 * k, "wing_*", (.12, .10, .10), mirror=True)
    def web(a, bb, o, bn, sag, nr=8, nk=6):
        G = [[o * (1 - r) + (a * (1 - v) + bb * v - unit((a + bb) / 2 - o) * sag * np.sin(np.pi * v)) * r + V3(0, -.05 * np.sin(np.pi * v) * r * S, 0) for v in np.linspace(0, 1, nk)] for r in np.linspace(0, 1, nr)]; rr = np.repeat(np.linspace(0, 1, nr), nk); vn = .5 + .5 * np.sin(np.tile(np.linspace(0, 1, nk), nr) * 19 + rr * 11); C = m[None] * (.72 + .28 * vn)[:, None] * (1 - .35 * (rr > .95))[:, None] + b[None] * .16 * (1 - rr)[:, None]; s.sheet(np.array(G), bn, m, cols=np.clip(C, 0, 1), mirror=True)
    web(fin[0], fin[1], el, "wing_*_tip", .10 * S); web(fin[1], fin[2], el, "wing_*_tip", .10 * S); web(fin[2], fin[3], el, "wing_*_tip", .07 * S)
    G = []; hip = V3(.07 * k, -.02, -.22 * k)
    for r in np.linspace(0, 1, 9): a, bb = at * (1 - r) + el * r, (hip * (1 - r) + fin[3] * r) + V3(0, 0, .16 * S * np.sin(np.pi * r)); G.append([a * (1 - v) + bb * v + V3(0, -.05 * np.sin(np.pi * v) * S, 0) for v in np.linspace(0, 1, 6)])
    s.sheet(np.array(G).transpose(1, 0, 2), "wing_*", m, edge=dark(m, .3), mirror=True)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("talon_" + sd, "body", V3(sg * .06, -.08, -.18) * k)
    t = V3(.06, -.08, -.18) * k; s.tube([T(t, .026), T(t + V3(.02, -.09, -.02) * k, .016), T(t + V3(.02, -.16, .01) * k, .012)], "talon_*", dark(c, .3), None, SKIN, sides=6, n=6, mirror=True)
    for x in (-.02, 0, .02): s.spike(t + V3(.02 + x, -.16, .01) * k, (x * 8, -1, .5), .007 * k, .06 * k, "talon_*", (.12, .10, .10), bend=(0, 0, .015), mirror=True)
    s.go(.0085 * k, 3600, ext=(.52 * S + .05, -.3 * k, .34 * k, -.42 * k, .5 * k)); s.shade(b, s.isin("body", "head") * ss(-.1, -.7, s.N[:, 1]) * .7); s.tufts(300, lambda P, N, bb: s.isin("body") + s.isin("head") * (P[:, 2] < P0[2] + .03) * .6, .055 * k, .009 * k, None, light(c, .22), lift=.6, flow=lambda p, n: (0, -.1, -1)); return s


def prism_wisp(d):
    s = Fly("prism_wisp", d); r = s.rng; ice, sk, b = s.c["detail"], s.c["skin"], s.c["belly"]; s.meta["mouth_on"] = "body"; S = s.span; X = s.crystal; s.ball((0, 0, 0), .15, "body", (1, 1, 1), surf="glow", seg=14, rings=9); s.at_mouth = V3(0, 0, .34)
    s.use(sk, CHITIN); mask = lambda a: V3(np.sin(a) * .25, 0, np.cos(a) * .25)
    s.add("body", L([(.0, .30, .06, .07, .03, .03), (.0, .20, .185, .13, .03, .03), (.0, .05, .235, .155, .03, .03), (.0, -.10, .215, .10, .03, .03), (.0, -.22, .15, .02, .02, .02)]), .02); s.use((.05, .04, .08), SKIN)                  # a mask with a lit gaze
    s.add("body", L([(.045, .035, .28, .03, .015, .05), (.10, .065, .24, .03, .012, .05)]), .006, cut=True); s.eye((.075, .05, .225), .040, (.3, .1, 1), "body", pupil=None)
    for k in range(9):                                                           # a cage of long petals behind the mask
        a = 1.0 + k * (6.283 - 2.0) / 8; o = V3(np.sin(a), 0, np.cos(a)); X(o * .13 + V3(0, -.18, 0), o * .42 + V3(0, 1, 0), r.uniform(.045, .06), r.uniform(.42, .60), "body", mix(sk, ice, r.uniform(.1, .6)), sides=6); X(o * .12 + V3(0, .02, 0), o * .5 + V3(0, -1, 0), .042, r.uniform(.30, .42), "body", mix(sk, b, r.uniform(0, .5)))
    for x, l in ((.0, .34), (.07, .28), (.13, .20)): X((x, .26, .10), (x * 2.2, 1, -.25), .030, l, "body", ice, mirror=x > 0, sides=6)
    for i in range(3): s.pivot("tail%d" % i, "body" if i == 0 else "tail%d" % (i - 1), (0, -.34 - .17 * i, 0)); X((0, -.32 - .17 * i, 0), (0, -1, 0), .050 - .012 * i, .19 - .03 * i, "tail%d" % i, mix(ice, b, .3 * i), sides=6); [X(V3(np.cos(a), 0, np.sin(a)) * .07 + V3(0, -.34 - .17 * i, 0), (np.cos(a) * .4, -1, np.sin(a) * .4), .018, .11, "tail%d" % i, ice) for a in (.5, 2.6, 4.7)]
    s.pivot("orbit", "body", (0, 0, 0)); s.pivot("orbit2", "body", (0, 0, 0))
    for k in range(8): a = 6.283 * k / 8; o = V3(np.cos(a), 0, np.sin(a)); t = V3(-o[2], 0, o[0]); X(o * S * .82 + V3(0, (k % 2) * .16 - .08, 0) - t * .10, t + V3(0, .25, 0), .040, .24, "orbit", mix(ice, (.85, .7, 1), .5 * (k % 2)), sides=6)
    for k in range(10): a = 6.283 * k / 10; o = V3(np.cos(a), np.sin(a) * .45, np.sin(a) * .9); X(o * S * .74, o + V3(0, .4, 0), .018, .11, "orbit2", light(ice, .3))
    s.sculpt(.0095, (-.02, -.32, .02), (.24, .38, .34)); s.tris = 1600; return s


def cinder_wraith(d):
    """A burnt robe still standing as if someone were in it. There is only the fire that ate them, and it is nearly out."""
    s = Fly("cinder_wraith", d); r = s.rng; g, sk = s.c["glow"], s.c["skin"]; s.meta["mouth_on"] = "head"; S = s.span; ash = V3(.42, .39, .37); char = V3(.07, .055, .05); s.use(char, STONE, .8)
    s.add("body", Ball((0, .02, -.02), (.05, .07, .05)), .02); h = V3(0, .36, .05); s.pivot("head", "body", h); s.add("head", Ball(h + [0, .06, -.11], (.03, .03, .02)), .01); s.pivot("jaw", "head", h + [0, -.06, .02]); s.at_mouth = h + [0, -.08, .2]
    def burnt(w, v): return mix(mix(sk, ash, ss(.50, .95, v) * w), g, ss(.93, 1., v) * .9)
    G, C = [], []                                                             # the hood, open in front, and nothing in it
    prof = ((-.14, .235, .0, .55), (-.05, .205, .0, .62), (.05, .185, .01, .60), (.14, .165, .01, .52), (.22, .115, -.02, .40), (.265, .045, -.06, .20))
    for y, w, z, op in prof: G.append([h + V3(np.sin(a) * w, y + .03 * np.cos(a), np.cos(a) * w * 1.08 + z + (.03 if abs(a - op) < .01 or abs(a - 6.2832 + op) < .01 else 0)) for a in np.linspace(op, 6.2832 - op, 21)]); C += [mix(sk * r.uniform(.8, 1.2), ash, .25 * r.random()) for _ in range(21)]
    s.shell(G[::-1], "head", sk, SKIN, edge=ash, thick=.012, C=np.clip(C[::-1], 0, 1), inner=.25); s.tube([tuple(h + V3(0, .245, -.06)) + (.055,), tuple(h + V3(.01, .28, -.15)) + (.035,), tuple(h + V3(.04, .22, -.25)) + (.004,)], "head", sk, ash, SKIN, sides=7, n=7)
    s.eye(h + [.050, .055, .10], .024, (.3, .1, 1), pupil=None)
    for i in range(16): p = h + V3(r.normal() * .055, r.uniform(-.13, .13), r.uniform(-.06, .07)); s.ball(p, r.uniform(.004, .010), "head", (1, 1, 1), surf="glow", seg=5, rings=4)          # sparks where a face was
    for i in range(18): p = V3(r.normal() * .07, r.uniform(-.25, .22), r.normal() * .05 + .02); s.ball(p, r.uniform(.006, .014), "body", (1, 1, 1), surf="glow", seg=5, rings=4)
    a = V3(.25, .15, -.02); e = a + [.13, -.17, .02]; w = e + [-.02, -.10, .19]
    for sd, sg in (("l", -1), ("r", 1)): M = V3(sg, 1, 1); s.pivot("claw_" + sd, "body", a * M); s.pivot("pincer_" + sd, "claw_" + sd, e * M)
    s.use(char, STONE, .9); s.add("claw_*", L([tuple(a) + (.030,) * 3, tuple(e) + (.022,) * 3]), .015); s.add("pincer_*", L([tuple(e) + (.022,) * 3, tuple(w) + (.020,) * 3, tuple(w + [0, -.02, .05]) + (.030, .016, .016)]), .012)
    for k in range(4): x = (k - 1.5) * .020; s.tube([tuple(w + [x, -.02, .07]) + (.010,), tuple(w + [x * 2.2, .0, .14]) + (.009,), tuple(w + [x * 2.8, -.09, .23]) + (.001,)], "pincer_*", char, g, STONE, sides=5, n=7, mirror=True, crack=.8)
    for M in (V3(1, 1, 1), V3(-1, 1, 1)):                                      # wide sleeves hanging open from the wrist
        sd = "r" if M[0] > 0 else "l"
        for (p0, p1, R0, R1, bn) in ((a + V3(-.06, .03, 0), e, .085, .080, "claw_"), (e, w + V3(0, 0, -.02), .080, .115, "pincer_")):
            u = unit(p1 - p0); x = unit(np.cross(u, [0, 1, 0])); y = np.cross(x, u); drop = (0, .10) if bn == "pincer_" else (0, 0); rows, CC = [], []
            for q in np.linspace(-.12, 1.02, 6):
                for t in np.linspace(0, 6.2832, 13): o = x * np.cos(t) + y * np.sin(t); R_ = lerp(R0, R1, q); rows.append((lerp(p0, p1, q) + o * R_ + V3(0, -max(-np.sin(t), 0) * lerp(drop[0], drop[1], max(q, 0)) * 1.6, 0)) * M); CC.append(burnt(1, q if bn == "pincer_" else .3) * r.uniform(.8, 1.15))
            s.sheet(np.array(rows).reshape(6, 13, 3), bn + sd, sk, cols=np.clip(CC, 0, 1))
    par = "body"; y0 = -.05
    for i in range(3): s.pivot("tail%d" % i, par, (0, y0 - .02 - .26 * i, -.05 - .05 * i)); par = "tail%d" % i
    for lay, (n_, top, R0, R1, l0, l1) in enumerate(((11, .10, .16, .27, .78, 1.02), (10, .22, .20, .30, .55, .86), (9, .27, .17, .33, .26, .46))):          # skirts of it, then a mantle, each hem burning back
        for k in range(n_):
            a_ = 6.283 * (k + .5 * (lay % 2)) / n_ + .2
            if lay == 2 and abs(np.sin(a_)) > .95: continue
            o = V3(np.sin(a_), 0, np.cos(a_) * .80); ln = r.uniform(l0, l1); wd = 3.6 * lerp(R0, R1, .5) / n_; tt = V3(np.cos(a_), 0, -np.sin(a_) * .80); G, C = [], []; bite = r.uniform(0, .5, 5); ph = r.uniform(0, 6)
            for u in np.linspace(0, 1, 9):
                for q, v in enumerate(np.linspace(-1, 1, 5)): uu = min(u, 1 - bite[q] * ss(.5, 1, u) * .5); c0 = V3(0, top - ln * uu, -.03 - .16 * uu * uu) + o * (lerp(R0, R1, uu ** .7) + .018 * np.sin(v * 3 + uu * 5 + ph)); G.append(c0 + tt * wd * v * (1.1 - .45 * uu ** 2)); C.append(burnt(.9, u) * r.uniform(.82, 1.15))
            B = lambda i, ln=ln, top=top: (lambda y: {"body": max(0., 1 - y * 4)} | ({"tail0": min(y * 4, 1) * max(0, min(1, 2 - y * 4))} if y < .5 else {}) | ({"tail1": max(0, 1 - abs(y - .55) * 4)}) | ({"tail2": max(0, min(1, (y - .5) * 4))}))(max((i // 5) / 8 * ln - top + .10, 0))
            s.sheet(np.array(G).reshape(9, 5, 3), lambda i, B=B: {k_: v for k_, v in B(i).items() if v > .01} or {"body": 1}, sk, cols=np.clip(C, 0, 1))
    s.tube([tuple(V3(np.sin(t) * .205, -.04 + .012 * np.sin(t * 3), np.cos(t) * .17)) + (.014,) for t in np.linspace(0, 6.283, 13)], "body", (.30, .22, .13), (.20, .14, .09), SKIN, sides=6, n=24, ridge=.2)          # its rope belt has outlasted it
    s.pivot("orbit", "body", (0, 0, 0)); s.pivot("orbit2", "body", (0, 0, 0))
    for k in range(9): a = 6.283 * k / 9; o = V3(np.cos(a), 0, np.sin(a)) * S * r.uniform(.45, .8) + V3(0, r.uniform(-.35, .3), 0); q = r.uniform(.020, .040); s.leaf(o, r.normal(size=3), r.normal(size=3), q * 2.6, q * 2, "orbit", mix(sk, ash, r.random()))          # flakes of itself
    for k in range(9): a = 6.283 * k / 9; s.ball(V3(np.cos(a), np.sin(a) * .7, np.sin(a) * .85) * S * .50, r.uniform(.006, .012), "orbit2", (1, 1, 1), surf="glow", seg=5, rings=4)
    s.go(.0095, 1800, ext=(.52, -.20, .62, -.30, .40)); return s


RECIPES = {f.__name__: f for f in (frostwisp, glassmoth, sunscar_vulture, crag_gryphon, duskwing_bat, prism_wisp, cinder_wraith)}
