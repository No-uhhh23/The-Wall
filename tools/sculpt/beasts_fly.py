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
    h = V3(0, .02 * k, .30 * k); s.pivot("head", "body", h); s.use(c, FUR); s.add("head", Ball(h, (.095 * k, .09 * k, .085 * k)), .02); s.ball(h + V3(.070, .015, .035) * k, .050 * k, "head", (.05, .045, .06), SLIME, seg=12, rings=8, mirror=True); s.eye(h + V3(.084, .030, .066) * k, .013 * k, (.8, .2, .55), pupil=None); s.use(dark(c, .4), CHITIN)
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
    def lace(bone, o, R0, a0_, a1_, edge, lift):                              # frost grown into a wing: feathered veins, the gaps left open
        nr, na = 15, 33; r = np.linspace(0, 1, nr)[:, None]; an = np.linspace(a0_, a1_, na)[None]; u = np.linspace(0, 1, na)[None]; j = np.arange(na)[None]; sc = 1 - .11 * (np.abs((j % 4) - 2) == 0) - .035 * (j % 2); rad = R0 * edge(u) * (1 - (1 - sc) * r ** 3)
        X = o[0] + r * rad * np.cos(an); Z = o[2] + r * rad * np.sin(an); Y = o[1] + lift * r + .018 * k * np.sin(r * np.pi) * np.cos(j * np.pi / 2); Y = np.broadcast_to(Y, X.shape); G = np.stack([X, Y, Z], 2); rr = np.broadcast_to(r, X.shape); vv = np.broadcast_to(np.abs((j % 4) - 2) / 2, X.shape); W_ = V3(.93, .96, .98); I_ = V3(.56, .66, .72)
        w = np.clip(vv * .75 + .35 * (np.sin(rr * 26 + vv * 3) > .2), 0, 1); C = I_[None, None] * (1 - w[..., None]) + W_[None, None] * w[..., None]; C = C * (.62 + .38 * ss(.0, .5, rr))[..., None]; dot = np.exp(-(((rr - .64) / .07) ** 2 + ((np.broadcast_to(u, rr.shape) - .42) / .055) ** 2)); C = C * (1 - .82 * dot)[..., None]
        ho = np.zeros((nr - 1, na - 1), bool)
        for i in range(5, nr - 1):
            for q in range(na - 1): ho[i, q] = (q % 4 in (1, 2)) and i % 3 == 1 and abs((q + .5) / na - .42) > .10 or (i >= nr - 3 and q % 4 in (1, 2) and i % 2)
        s.sheet(G, bone, dt, cols=np.clip(C.reshape(-1, 3), 0, 1), mirror=True, holes=ho)
        for q in range(0, na, 4): s.tube([tuple(G[0, q]) + (.009 * k,), tuple(G[7, q]) + (.0055 * k,), tuple(G[-1, q]) + (.0012,)], bone, (.66, .76, .83), (.95, .97, .98), CHITIN, sides=4, n=5, mirror=True)
    def panes(bone, o, R0, a0_, a1_, edge, lift):                             # a church window that learned to fly
        rows, na = (.10, .34, .56, .76, .97), 7; lead = V3(.10, .085, .08); pal = (V3(.70, .42, .13), V3(.44, .12, .09), V3(.12, .30, .33), V3(.12, .16, .33), V3(.80, .62, .30), V3(.60, .32, .11), V3(.17, .33, .30)); an = np.linspace(a0_, a1_, na + 1); at_ = lambda rr, a: V3(o[0] + rr * R0 * edge((a - a0_) / (a1_ - a0_)) * np.cos(a), o[1] + lift * rr + .02 * k * np.sin(rr * np.pi), o[2] + rr * R0 * edge((a - a0_) / (a1_ - a0_)) * np.sin(a)); T_ = lambda a, b, w: s.tube([tuple(a) + (w,), tuple(b) + (w * .8,)], bone, lead, light(lead, .1), METAL, sides=4, n=2, mirror=True)
        for i in range(len(rows) - 1):
            for q in range(na):
                sh = .5 * (an[1] - an[0]) * (i % 2); a, b = an[q] + sh * (q > 0), an[q + 1] + sh * (q < na - 1); c4 = [at_(rows[i], a), at_(rows[i], b), at_(rows[i + 1], b), at_(rows[i + 1], a)]; cc = pal[(q * 3 + i * 2 + (q * i) % 3) % 7] if i else pal[4 if q % 2 else 0]; cc = cc * s.rng.uniform(.85, 1.2); m = sum(c4) / 4; G = [[c4[0], c4[1]], [lerp(c4[0], c4[3], .5), lerp(c4[1], c4[2], .5)], [c4[3], c4[2]]]; s.sheet(G, bone, cc, cols=np.clip([cc * .7, cc * .85, light(cc, .25), cc, cc * .9, cc * .7], 0, 1), mirror=True); T_(c4[0], c4[3], .0055 * k * (1.3 - .5 * rows[i])); T_(c4[3], c4[2], .0050 * k)
                if q == na - 1: T_(c4[1], c4[2], .0055 * k)
    (panes if glass else lace)("wing_*", at, S * 1.02, 1.05, -.42, lambda u: .92 + .14 * np.cos((u - .32) * 4.4), .05 * k); (panes if glass else lace)("wing_*_tip", at + V3(0, -.015, -.15) * k, S * .78, -.05, -1.35, lambda u: .86 + .20 * np.sin(u * 3.0), .0)
    s.go(.0095 * k, 3800 if not glass else 4200, ext=(.32 * k, -.32 * k, .30 * k, -.72 * k, .48 * k)); s.tufts(330, lambda P, N, bb: s.isin("body") * (P[:, 2] > .02 * k) * 1. + s.isin("head") * .2, .15 * k, .013 * k, None, (.97, .97, .95) if not glass else (.86, .66, .34), lift=.9, flow=lambda p, n: (n[0] * .5, .2, -1)); s.tufts(200, lambda P, N, bb: s.isin("body") * (P[:, 2] > -.1 * k) * 1. + s.isin("head") * .4, .085 * k, .011 * k, None, light(c, .5), lift=.8, flow=lambda p, n: (0, .1, -1))
    s.tufts(70, lambda P, N, bb: s.isin("body") * (P[:, 2] < -.2 * k), .05 * k, .010 * k, None, light(b, .4), lift=.4, flow=lambda p, n: (0, 0, -1)); return s


def frostwisp(d): return moth("frostwisp", d)


def glassmoth(d): return moth("glassmoth", d, True)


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
    s = Fly(name, d); bx, by, bz = s.B_; k = bx / .24; c, b, dt = s.c["skin"], s.c["belly"], s.c["detail"]; S = s.span; dk = dark(c, .45); b = V3(.40, .255, .120) if lion else b; q = lambda x, y, z, w, u=None, dn=None: (x * k, y * k, z * k, w * k, (u or w) * k, (dn or u or w) * k)
    s.use(c, FUR); s.add("body", L([q(0, .02, -.52, .09, .06), q(0, .02, -.34, .17, .13), q(0, 0, -.05, .235, .20, .22), q(0, .03, .20, .24, .19, .24), q(0, .09, .38, .16, .15, .19)]), .04); s.add("body", L([q(.17, .13, .24, .07, .08), q(.22, .10, .06, .06, .09), q(.16, .04, -.12, .03, .05)]), .05)
    nb = V3(0, .11, .36) * k; P0 = nb + (V3(0, .13, .30) if not lion else V3(0, .24, .16)) * k; s.pivot("neck", "body", nb); s.pivot("head", "neck", P0); nw = .070 if not lion else .13; s.use(b, SKIN if not lion else FUR); s.add("neck", L([tuple(nb - V3(0, .02, .05) * k) + (nw * 1.35 * k,) * 3, tuple((nb + P0) / 2 + V3(0, -.02, .05) * k) + (nw * k,) * 3, tuple(P0) + (nw * .92 * k,) * 3]), .03)
    H = lambda x, y, z: P0 + V3(x, y, z) * k; r = lambda *a: tuple(H(*a[:3])) + tuple(v * k for v in (a[3], a[4], a[5] if len(a) > 5 else a[4])); z = 1.25 if lion else 1.
    s.use(b, SKIN if not lion else FUR); s.add("head", L([r(0, .0, -.06 * z, .085 * z, .08 * z), r(0, .03, .03, .108 * z, .092 * z), r(0, .02, .11 * z, .085 * z, .07 * z), r(0, .0, .16 * z, .055 * z, .055 * z)]), .02); s.use(dt, HORN)
    s.add("head", L([r(0, .02, .13 * z, .052 * z, .05 * z, .028 * z), r(0, .02, .22 * z, .043 * z, .045 * z, .026 * z), r(0, -.03, .31 * z, .028 * z, .032 * z, .02), r(0, -.105, .335 * z, .008, .012, .012)]), .012); s.pivot("jaw", "head", H(0, -.03, .09 * z)); s.add("jaw", L([r(0, -.045, .12 * z, .042 * z, .018, .02), r(0, -.05, .21 * z, .032 * z, .014, .016), r(0, -.062, .275 * z, .012, .008, .01)]), .008)
    s.use((.10, .03, .03), SKIN); s.add("head", L([r(0, -.026, .11 * z, .06, .004), r(0, -.03, .24 * z, .06, .005), r(0, -.05, .36 * z, .06, .004)]), .004, cut=True); s.add("head", Ball(H(.030 * z, .035, .20 * z), (.012 * k, .010 * k, .020 * k)), .004, cut=True); s.use(mix(b, c, .4)); s.add("head", L([r(.060 * z, .075, .02, .03, .016), r(.082 * z, .068, .08 * z, .032, .016), r(.05 * z, .045, .14 * z, .02, .012)]), .012); s.add("head", L([r(.074 * z, .060, .03 * z, .024, .013), r(.086 * z, .052, .085 * z, .026, .012), r(.060 * z, .036, .135 * z, .018, .010)]), .008) if lion else None; s.eye(H(.083 * z, .034, .078 * z), (.022 if lion else .026) * z * k, (.85, .1, .5), pupil="round")          # the gryphon looks out from under a brow; s.at_mouth = H(0, -.03, .34 * z)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("talon_" + sd, "body", V3(sg * .11, -.15, .05 if not lion else .24) * k)
    t = V3(.11, -.15, .05 if not lion else .24) * k; f = t + V3(.02, -.20, -.04) * k; s.use(c, FUR, 0, 1); s.add("talon_*", L([tuple(t + V3(0, .06, .01) * k) + (.075 * k, .10 * k, .10 * k), tuple(t + V3(.01, -.08, .0) * k) + (.055 * k, .07 * k, .07 * k), tuple(f + V3(0, .04, .0) * k) + (.024 * k,) * 3]), .02); s.use(dt, SCALE); s.add("talon_*", L([tuple(f + V3(0, .05, 0) * k) + (.022 * k,) * 3, tuple(f + V3(0, -.08, .03) * k) + (.020 * k,) * 3]), .01); g = f + V3(0, -.09, .03) * k
    for x, zz in ((-.055, .09), (.0, .115), (.055, .09), (.0, -.075)):
        e = g + V3(x, -.035, zz) * k; s.add("talon_*", L([tuple(g) + (.018 * k,) * 3, tuple((g + e) / 2 + V3(0, .012, 0) * k) + (.016 * k,) * 3, tuple(e) + (.014 * k,) * 3]), .008); s.spike(e, (x * 2, -.55, np.sign(zz)), .013 * k, .085 * k, "talon_*", (.09, .08, .08), (.30, .27, .25), bend=(0, -.03 * k, 0), mirror=True)
    if lion:                                                                       # a lion's hindquarters, tucked in flight
        o = V3(.13, -.02, -.34) * k; kn = o + V3(.05, -.16, .10) * k; hk = kn + V3(0, -.12, -.20) * k; tt = hk + V3(0, -.13, .06) * k; T = lambda p, w, u=None: tuple(p) + (w * k, (u or w) * k, (u or w) * k); s.pivot("hind_l", "body", o * MIR); s.pivot("hind_r", "body", o); s.use(c, FUR, 0, 1); s.add("hind_*", L([T(o + V3(0, .03, .02), .125, .20), T(lerp(o, kn, .6), .105, .15), T(kn, .075, .095), T((kn + hk) / 2, .055, .075), T(hk, .042, .052), T(lerp(hk, tt, .6), .040, .044), T(tt, .050, .044), T(tt + V3(0, -.02, .10) * k, .066, .040)]), .03)
        for x in (-.03, 0, .03): s.spike(tt + V3(x, -.03, .13) * k, (0, -.4, 1), .010 * k, .045 * k, "hind_*", (.09, .08, .08), mirror=True)
    s.use(c, FUR, 0, 0); at = V3(.20, .10, .16) * k; el = at + V3(.40, .06, .06) * S / 1.3; tawny = c; c, dk = (V3(.42, .27, .145), V3(.25, .165, .10)) if lion else (c, dk); w3 = V3(.62, .02, .06) * S / 1.3; s.wings(at, el); s.pivot("tail0", "body", V3(0, .02, -.46) * k)
    T = lambda p, w, u=None: tuple(p) + (w * k, (u or w) * k, (u or w) * k); s.add("wing_*", L([T(at - V3(.04, 0, 0) * k, .12, .10), T((at + el) / 2 + V3(0, .01, .02), .11, .080), T(el, .080, .060)]), .03); s.add("wing_*_tip", L([T(el, .076, .060), T(el + w3 * .55, .056, .044), T(el + w3 * .95, .022, .018)]), .02); up = V3(0, 1, .06)
    wild = lambda: 1. if lion else s.rng.uniform(.62, 1.12); br = .34 if lion else .12
    for lay, (n, l0, l1, wd, y, cc) in enumerate(((9, .40, .50, .052, -.012, dk), (9, .24, .30, .046, .018, c), (9, .13, .17, .040, .040, light(c, .12)))):
        for i in range(n): u = i / (n - 1); p = at + (el - at) * u + V3(0, y, -.02 + .015 * lay) * k; ln = (l0 + (l1 - l0) * u) * k * S / 1.3 * wild(); feather(s, p, (.10 + .22 * u + (wild() - 1) * .3, -.03, -1), up, ln, wd * k, "wing_*", cc, dark(cc, .3) if lay == 0 else light(cc, .1), bar=br if lay < 2 else 0)
    for lay, (n, l0, l1, wd, y, cc) in enumerate(((10, .50, .78, .050, -.010, dk), (9, .28, .32, .042, .014, c), (8, .15, .16, .034, .030, light(c, .12)))):
        for i in range(n): u = i / (n - 1); a = .30 + 1.12 * u ** 1.25; p = el + w3 * (u * .95) + V3(0, y, -.01) * k; ln = (l0 + (l1 - l0) * np.sin(u * 2.2)) * k * S / 1.3 * wild(); feather(s, p, (np.sin(a), .02 + .06 * u, -np.cos(a)), up, ln, wd * k * (1 - .18 * u), "wing_*_tip", cc, (.05, .04, .04) if lay == 0 else light(cc, .1), bar=br if lay < 2 else 0)
    if not lion:
        for i in range(9): a = (i - 4) * .13; feather(s, V3(np.sin(a) * .08, .03 - abs(i - 4) * .004, -.44) * k, (np.sin(a), -.05, -np.cos(a)), up, (.44 - .015 * abs(i - 4)) * k, .055 * k, "tail0", dk, dark(dk, .3), mirror=False, bar=.15)
    else:
        s.tube([(0, .03 * k, -.44 * k, .035 * k), (0, .02 * k, -.70 * k, .024 * k), (0, .10 * k, -.95 * k, .018 * k)], "tail0", tawny, None, FUR, sides=7, n=9)
        for i in range(12): a = 6.28 * i / 12; feather(s, V3(np.cos(a) * .012, .10 + np.sin(a) * .012, -.94) * k, (np.cos(a) * .3, np.sin(a) * .3 + .15, -1), (np.cos(a), np.sin(a), .1), .20 * k, .022 * k, "tail0", dk, tawny, mirror=False)
    c = tawny; s.go(.0105 * k, 5200, ext=(1.25 * k * max(S / 1.3 / k, 1), -.56 * k, .62 * k, -.62 * k, 1.0 * k)); r_ = s.rng
    def cover(n, where, ln, w, col, tip, lift=.2, way=(0, -.12, -1)):
        w_ = np.clip(where(s.P, s.N, s.dom), 0, 1); keys = list(s.pivots)
        for i in r_.choice(len(w_), n, p=w_ / w_.sum()):
            nn = s.N[i]; dd = V3(way[0] * np.sign(s.P[i][0]), way[1], way[2]) + r_.normal(size=3) * .14; dd = unit(dd - nn * (dd @ nn)); cc = (s.C[i] if col is None else A(col)) * r_.uniform(.8, 1.12); feather(s, s.P[i] - nn * .004, dd + nn * lift, nn, ln * r_.uniform(.8, 1.2), w, s.dom[i], np.clip(cc, 0, 1), np.clip(cc * .72 if tip is None else A(tip), 0, 1), mirror=False)
    body = lambda P, N, bb: s.isin("body") * (P[:, 2] > (.02 if lion else -.5) * k)
    if lion: golden = V3(.30, .19, .105); s.shade(golden, s.isin("body", "wing", "neck") * ss(-.10, .16, s.P[:, 2] / k) * (1 - s.isin("neck") * ss(.30, .42, s.P[:, 2] / k) * ss(.12, .22, s.P[:, 1] / k)) * .95); s.shade(light(c, .3), s.isin("body", "hind") * ss(-.3, -.8, s.N[:, 1]) * .6); s.tufts(260, lambda P, N, bb: s.isin("body", "hind") * (P[:, 2] < .0) * 1., .055 * k, .008 * k, None, light(c, .2), lift=.35, flow=lambda p, n: (0, -.25, -1))
    cover(300 if not lion else 230, body, .12 * k, .036 * k, None, None); cover(60, lambda P, N, bb: s.isin("talon") * (P[:, 1] > -.30 * k) * 1., .09 * k, .026 * k, None, None)
    cover(230, lambda P, N, bb: s.isin("wing") * ss(.0, .5, N[:, 1]) * ss(.65, .3, N[:, 2]), .15 * k, .036 * k, None, None, .0); cover(110, lambda P, N, bb: s.isin("wing") * ss(.0, -.5, N[:, 1]) * ss(.65, .3, N[:, 2]), .13 * k, .036 * k, None, None, .0); cover(300, lambda P, N, bb: s.isin("wing") * ss(.05, .5, N[:, 2]), .085 * k, .028 * k, None, None, .03, (.9, -.75, -.3))          # and small ones laid over the leading edge
    if lion:                                                                       # a golden eagle's hackles, long and pointed, running from the brow down into the chest: no collar, no seam
        s.shade((.62, .43, .21), s.isin("head", "neck") * ss(.1, .8, N[:, 1] * .7 - N[:, 2] * .5) * .6) if False else None; s.shade((.13, .080, .045), s.isin("head") * np.exp(-((s.P[:, 1] - H(0, .036, 0)[1]) / (.020 * k)) ** 2) * ss(P0[2] - .02 * k, P0[2] + .06 * k, s.P[:, 2]) * .8)
        cover(330, lambda P, N, bb: s.isin("neck") + s.isin("body") * ss(.20 * k, .34 * k, P[:, 2]) * .8 + s.isin("head") * ss(P0[2] + .05 * k, P0[2] - .01 * k, P[:, 2]) * .9, .15 * k, .024 * k, None, (.66, .47, .23), .12)
        for i in range(5): u = i / 4; feather(s, H(.055 + .018 * u, .092 - .012 * u, -.03 + .025 * u), (.28 + .25 * u, .62 - .30 * u, -1.), (.2, 1, .5), (.19 - .055 * u) * k, .017 * k, "head", mix(dk, b, .3 * u), (.09, .055, .035))          # ear tufts, laid back in flight
    else:                                                                          # the ragged ruff round a bald neck
        for i in range(64): a = r_.uniform(0, 6.28); dv = V3(np.cos(a), np.sin(a) * .8, .25); feather(s, nb + V3(np.cos(a) * .10, np.sin(a) * .09 - .02, -.01) * k, dv + r_.normal(size=3) * .2 + V3(0, -.1, .2), V3(0, 0, 1) + dv * .3, r_.uniform(.10, .21) * k, .026 * k, "neck", mix((.52, .46, .37), (.30, .24, .19), r_.random()), mix((.70, .64, .53), (.34, .28, .22), r_.random()), mirror=False)
        s.shade((.52, .19, .16), s.isin("head", "neck") * ss(.5, .0, s.open) * .8); s.mottle((.46, .20, .18), 16., .50, .64, .7, s.isin("head", "neck")); s.mottle((.30, .25, .24), 11., .56, .68, .6, s.isin("head", "neck") * ss(.0, .6, s.N[:, 1]), 2)
        for i in range(7): t_ = i / 6; p = lerp(nb, P0, t_) + V3(0, .055, -.01) * k; s.tube([tuple(p + V3(-.05, -.02, 0) * k) + (.011 * k,), tuple(p + V3(0, .014, 0) * k) + (.013 * k,), tuple(p + V3(.05, -.02, 0) * k) + (.011 * k,)], "neck", (.55, .30, .26), (.62, .36, .30), SKIN, sides=5, n=5)          # folds of bare neck
        cord = [tuple(nb + V3(np.cos(a) * .088, .03 + np.sin(a) * .080 - .05 * (np.sin(a) < 0) * abs(np.sin(a)), .07) * k) + (.0055 * k,) for a in np.linspace(0, 6.283, 15)]; s.tube(cord, "neck", (.20, .13, .09), None, SKIN, sides=4, n=22); q_ = nb + V3(0, -.125, .085) * k; s.ball(q_, (.034 * k, .036 * k, .008 * k), "neck", (.62, .47, .20), METAL, seg=12, rings=6); s.ball(q_ + V3(0, 0, .008 * k), (.011 * k, .012 * k, .006 * k), "neck", (.40, .10, .08), SLIME, seg=8, rings=5)          # somebody's keepsake, caught there while it ate
        s.tufts(26, lambda P, N, bb: s.isin("head", "neck") * (N[:, 1] > .1) * (P[:, 2] < P0[2] + .05), .05 * k, .004, dk, lift=1.2)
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
    vein = lambda A_, nk, nr, rr: np.clip(np.exp(-(np.abs(((np.tile(np.linspace(0, 1, nk), nr) + .10 * np.sin(rr * 9)) * 4) % 1 - .5) / .16) ** 2) + .6 * np.exp(-(np.abs((rr * 5 + np.tile(np.linspace(0, 1, nk), nr) * 1.6) % 1 - .5) / .12) ** 2), 0, 1)
    def web(a, bb, o, bn, sag, nr=13, nk=13, tear=.0):
        rg = s.rng; bite = rg.uniform(0, 1, nk) ** 3 * tear; bite[0] = bite[-1] = 0; G = [[o * (1 - r) + (a * (1 - v) + bb * v - unit((a + bb) / 2 - o) * (sag * np.sin(np.pi * v) + bite[j] * r ** 3)) * r + V3(0, -.05 * np.sin(np.pi * v) * r * S, 0) for j, v in enumerate(np.linspace(0, 1, nk))] for r in np.linspace(0, 1, nr)]; rr = np.repeat(np.linspace(0, 1, nr), nk); vn = vein(None, nk, nr, rr); C = mix(m, (.44, .22, .15), .35)[None] * (1.05 - .25 * rr)[:, None]; C = C * (1 - .55 * vn)[:, None] * (1 - .4 * (rr > .95))[:, None]
        ho = np.zeros((nr - 1, nk - 1), bool)
        if tear: i, j = rg.integers(5, nr - 3), rg.integers(3, nk - 4); ho[i, j] = ho[i, j + 1] = ho[i + 1, j] = True
        s.sheet(np.array(G), bn, m, cols=np.clip(C, 0, 1), mirror=True, holes=ho)
    web(fin[0], fin[1], el, "wing_*_tip", .10 * S, tear=.16 * S); web(fin[1], fin[2], el, "wing_*_tip", .10 * S, tear=.12 * S); web(fin[2], fin[3], el, "wing_*_tip", .07 * S, tear=.14 * S)
    G = []; hip = V3(.07 * k, -.02, -.22 * k)
    for r in np.linspace(0, 1, 13): a, bb = at * (1 - r) + el * r, (hip * (1 - r) + fin[3] * r) + V3(0, 0, .16 * S * np.sin(np.pi * r) + .03 * S * s.rng.random()); G.append([a * (1 - v) + bb * v + V3(0, -.05 * np.sin(np.pi * v) * S, 0) for v in np.linspace(0, 1, 11)])
    rr = np.repeat(np.linspace(0, 1, 11), 13); C = mix(m, (.44, .22, .15), .3)[None] * (1.05 - .25 * rr)[:, None] * (1 - .5 * vein(None, 13, 11, rr))[:, None]; s.sheet(np.array(G).transpose(1, 0, 2), "wing_*", m, cols=np.clip(C, 0, 1), mirror=True)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("talon_" + sd, "body", V3(sg * .06, -.08, -.18) * k)
    t = V3(.06, -.08, -.18) * k; s.tube([T(t, .026), T(t + V3(.02, -.09, -.02) * k, .016), T(t + V3(.02, -.16, .01) * k, .012)], "talon_*", dark(c, .3), None, SKIN, sides=6, n=6, mirror=True)
    for x in (-.02, 0, .02): s.spike(t + V3(.02 + x, -.16, .01) * k, (x * 8, -1, .5), .007 * k, .06 * k, "talon_*", (.12, .10, .10), bend=(0, 0, .015), mirror=True)
    s.go(.0085 * k, 3600, ext=(.52 * S + .05, -.3 * k, .34 * k, -.42 * k, .5 * k)); s.shade(b, s.isin("body", "head") * ss(-.1, -.7, s.N[:, 1]) * .7); s.tufts(420, lambda P, N, bb: s.isin("body") + s.isin("head") * (P[:, 2] < P0[2] + .03) * .6, .070 * k, .008 * k, None, (.62, .60, .60), lift=.6, flow=lambda p, n: (0, -.1, -1)); return s


def prism_wisp(d):
    """A jewel cut like an eye, open a hand's breadth, with one calm light inside, and the rings it bends that light through."""
    s = Fly("prism_wisp", d); r = s.rng; ice, sk, b = s.c["detail"], s.c["skin"], s.c["belly"]; s.meta["mouth_on"] = "body"; S = s.span; X = s.crystal; s.at_mouth = V3(0, 0, .30); s.use((.10, .11, .14), CHITIN); s.add("body", Ball((0, 0, -.03), (.10, .10, .06)), .01)
    s.eye((0, 0, .02), .082, (0, 0, 1), "body", pupil=None, mirror=False)
    spec = (V3(.72, .30, .26), V3(.80, .55, .24), V3(.74, .74, .34), V3(.34, .62, .42), V3(.26, .50, .68), V3(.40, .34, .66)); prism = lambda t: mix(spec[int(t * 5.999)], spec[min(int(t * 5.999) + 1, 5)], t * 5.999 % 1); n = 12
    def facet(q, cc):
        q = [A(p) for p in q]; nn = unit(np.cross(q[1] - q[0], q[2] - q[0])); m = sum(q) / len(q); nn = nn if nn @ (m - V3(0, .0, 0)) > 0 else -nn; I = [[0, j, j + 1] for j in range(1, len(q) - 1)]; C = [np.clip(cc * k_, 0, 1) for k_ in ([1.12, .92, .72, 1.0])[:len(q)]]; s.mesh(q, [nn] * len(q), I, "body", cc, 0, cols=C, surf="crystal"); s.mesh([p * .97 for p in q], [-nn] * len(q), [i[::-1] for i in I], "body", cc, 0, cols=[c * .55 for c in C], surf="crystal")
    for sg in (1, -1):                                                        # two cut halves, table, crown and girdle, parted in the middle
        ring = lambda y, w, off=0., dz=.66: [V3(np.cos(6.283 * (i + off) / n) * w, sg * y, np.sin(6.283 * (i + off) / n) * w * dz) for i in range(n)]; lift = lambda P_: [p + V3(0, sg * .075 * max(1 - (p[0] / .30) ** 2, 0) * (.4 + .6 * (p[2] > -.05)), 0) for p in P_]
        g0, g1, g2, g3 = lift(ring(.012, .31)), lift(ring(.055, .315, .5)), ring(.20 if sg > 0 else .24, .215, .0), ring(.265 if sg > 0 else .36, .13 if sg > 0 else .085, .5); tp = V3(0, sg * (.275 if sg > 0 else .52), 0)
        for i in range(n):
            j = (i + 1) % n; cc = lambda t_: mix(mix(sk, b, r.random()), prism((i / n + t_) % 1), .38 * r.random() ** .7) * r.uniform(.72, 1.12); facet([g0[i], g0[j], g1[i]], cc(0)); facet([g1[i], g1[j], g0[j]], cc(.1)); facet([g1[i], g1[j], g2[j]], cc(.2)); facet([g2[i], g2[j], g1[i]], cc(.3)); facet([g2[i], g2[j], g3[i]], cc(.4)); facet([g3[i], g3[j], g2[j]], cc(.5)); facet([g3[i], g3[j], tp], cc(.6))
    for i in range(3): s.pivot("tail%d" % i, "body" if i == 0 else "tail%d" % (i - 1), (0, -.52 - .13 * i, 0)); X((0, -.555 - .13 * i, 0), (0, -1, 0), .024 - .006 * i, .10 - .02 * i, "tail%d" % i, mix(ice, spec[(i * 2 + 1) % 6], .35), sides=6)
    s.pivot("orbit", "body", (0, 0, 0)); s.pivot("orbit2", "body", (0, 0, 0))
    def ring_(bone, R_, w, tilt, gap):                                        # a hoop of thin glass, the light laid out along it
        m = 56; P, N, I, C = [], [], [], []; ct, st = np.cos(tilt), np.sin(tilt)
        for i in range(m + 1):
            a = gap + (6.2832 - 2 * gap) * i / m; o = V3(np.cos(a), 0, np.sin(a)); cc = mix(mix(ice, (1, 1, 1), .3), prism(i / m * .999), .55)
            for (dx, dy, nx, ny) in ((w, .0, 1, 0), (0, w * .35, 0, 1), (-w, .0, -1, 0), (0, -w * .35, 0, -1)): p = o * (R_ + dx) + V3(0, dy, 0); q = o * nx + V3(0, ny, 0); f = lambda v: V3(v[0], v[1] * ct - v[2] * st, v[1] * st + v[2] * ct); P.append(f(p)); N.append(f(q)); C.append(cc * (1.05 if ny > 0 else .8))
        for i in range(m):
            for q in range(4): a, b_ = i * 4 + q, i * 4 + (q + 1) % 4; I += [[a, b_, a + 4], [b_, b_ + 4, a + 4]]
        P_, I = A(P), np.array(I); f = np.cross(P_[I[:, 1]] - P_[I[:, 0]], P_[I[:, 2]] - P_[I[:, 0]]); w_ = np.einsum('ij,ij->i', f, A(N)[I].mean(1)) < 0; I[w_] = I[w_][:, ::-1]; s.mesh(P, N, I, bone, ice, 0, cols=np.clip(C, 0, 1), surf="crystal")
    ring_("orbit", S * .66, .016, .12, .25); ring_("orbit2", S * .54, .011, -.10, .7); ring_("orbit", S * .80, .007, .12, 1.3)
    for k in range(5): a = 6.283 * k / 5; o = V3(np.cos(a), .12 * np.sin(a), np.sin(a)); X(o * S * .73, V3(0, 1, 0), .014, .075, "orbit", mix(ice, spec[k], .4), sides=6)
    s.sculpt(.0095, (-.02, -.15, -.15), (.16, .15, .10)); s.tris = 400; return s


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
            o = V3(np.sin(a_), 0, np.cos(a_) * 1.12); ln = r.uniform(l0, l1); wd = 3.6 * lerp(R0, R1, .5) / n_; tt = V3(np.cos(a_), 0, -np.sin(a_) * 1.12); G, C = [], []; bite = r.uniform(0, .5, 5); ph = r.uniform(0, 6)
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
