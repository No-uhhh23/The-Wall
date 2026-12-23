"""The flesh of the bosses. Their regalia (iron, crowns, shrines, chains, the pieces that break off
stage by stage) still comes from scripts/bosses/boss_look_*.gd and hangs on the same pivots."""
from beast import *
from beasts_quad import Quad, spine_row, TOOTH, NOSE, MOUTH
from beasts_soft import Blob, Worm
from beasts_biped import Man, lerp, chain

L = Loft


def scars(s, n, where, col, ln=(.10, .22), w=.010):
    """Old cuts healed pale: bare welts that follow the skin."""
    m = np.where(where(s.P, s.N))[0]
    for i in s.rng.choice(m, n):
        d = unit(np.cross(s.N[i], s.rng.normal(size=3))); l = s.rng.uniform(*ln); q = s.P - s.P[i]; t = q @ d; bow = .25 * l * (1 - (2 * t / l) ** 2)
        e = np.linalg.norm(q - d * np.clip(t, -l / 2, l / 2)[:, None] - np.cross(s.N[i], d) * (bow * (np.abs(t) < l / 2))[:, None], axis=1); s.shade(col, ss(w * 1.9, w * .7, e))


def girth(s, part, o, n, w, col, bone, lift=.012, nk=40, kind=SKIN, a0=0., a1=6.283, thick=.010, C=None, sag=0., rows=3):
    """A strap round the body where the plane through o with normal n cuts it, lying on the skin."""
    o, n = A(o), unit(n); x = unit(np.cross([0, 1, 0], n)) if abs(n[1]) < .9 else V3(1, 0, 0); y = np.cross(n, x); y = y if y[1] > 0 or abs(n[1]) > .9 else -y; Q = s.P[s.isin(*part)]; D = Q - o; G = []
    for v in np.linspace(-.5, .5, rows):
        rr = []
        for a in np.linspace(a0, a1, nk):
            e = x * np.sin(a) + y * np.cos(a); f = np.cross(n, e); near = (np.abs(D @ n - v * w) < max(w * .5, .022)) & (np.abs(D @ f) < .035) & (D @ e > 0); rr.append(np.percentile(D[near] @ e, 92) if near.any() else np.nan)
        rr = A(rr); bad = np.isnan(rr); k = np.arange(nk)
        if bad.any() and not bad.all(): rr[bad] = np.interp(k[bad], k[~bad], rr[~bad])
        rr = np.convolve(np.r_[rr[-3:-1], rr, rr[1:3]], [.1, .2, .4, .2, .1], "valid") if a1 - a0 > 6.2 else rr
        G.append([o + n * v * w + (x * np.sin(a) + y * np.cos(a)) * (r_ + lift + sag * max(0, -np.cos(a))) for a, r_ in zip(np.linspace(a0, a1, nk), rr)])
    s.shell(A(G), bone, col, kind, edge=dark(col, .2), thick=thick); return A(G)[rows // 2]


def visage(s, at, n, up, size, bone, col, open_=(0, 0), hood=0., wear=.35, res=(38, 30), kind=SKIN):
    """A carved stone face standing out of whatever it is set in: n looks out, up is its brow."""
    n = unit(n); x = unit(np.cross(up, n)); u = np.cross(n, x); V, K = np.linspace(1.12, -1.05, res[0]), np.linspace(-1, 1, res[1]); g = lambda a, m, w: np.exp(-((a - m) / w) ** 2); G, C = [], []
    for v in V:
        for k in K:
            a = abs(k); w = .74 * (1 - .10 * max(v, 0) ** 2 - .34 * max(-v, 0) ** 2.0); X = k * w; h = .62 * np.sqrt(max(0, 1 - (.94 * k) ** 2)) * (1 - .25 * v * v)
            brow = .075 * g(v, .36 + .06 * a, .085) * (a < .8); sock = -.13 * g(v, .19, .11) * g(a * w, .29, .15); side = 0 if k < 0 else 1; lid = (.075 if not open_[side] else .055) * g(v, .175, .070) * g(a * w, .29, .105)
            nose = (.17 * ss(.42, -.13, v) + .02) * g(X, 0, .055 + .05 * ss(.3, -.12, v)) * ss(-.24, -.16, v); lips = (.070 * g(v, -.40, .040) + .080 * g(v, -.52, .050) - .05 * g(v, -.46, .016)) * g(X, 0, .19); chin = .09 * g(v, -.82, .13) * g(X, 0, .20); cheek = .05 * g(v, -.10, .18) * g(a * w, .36, .14); groove = -.03 * g(v, -.02, .06) * g(a * w, .14, .05)
            z = h + brow + sock + lid + nose + lips + chin + cheek + groove; cr = ss(.01, .10, -sock * 1.0 + .05 * g(v, -.46, .03) * g(X, 0, .2)); G.append(A(at) + (x * X + u * v + n * (z - .30)) * size); C.append(A(col)[:3] * (1 - .55 * cr) * (1 - .25 * a ** 4) * s.rng.uniform(1 - wear * .2, 1.0))
            if open_[side] and g(v, .175, .055) * g(a * w, .29, .085) > .45: C[-1] = A((.05, .045, .04))
    s.shell(A(G).reshape(res[0], res[1], 3), bone, col, kind, thick=.02 * size, C=np.clip(A(C), 0, 1)); return x, u


def finger(s, pts, w, bone, col, kind=STONE):
    """A carved finger: joints cut square, a nail."""
    pts = [A(p) for p in pts]
    for a, b in zip(pts[:-1], pts[1:]): s.tube([tuple(a - (b - a) * .06) + (w * .92,), tuple(lerp(a, b, .25)) + (w * .86,), tuple(lerp(a, b, .75)) + (w * .82,), tuple(b + (b - a) * .05) + (w * .92,)], bone, dark(col, .1), col, kind, sides=8, n=7); w *= .90


# ---------------------------------------------------------------- Old Gnasher
def old_gnasher(d):
    s = Quad("old_gnasher", d, hoof=True, nod=-.34, stance=.60, neck_y=.35, limb=1.); hide = V3(.185, .14, .115); bris = V3(.085, .068, .062); s.c["skin"] = hide; s.cr = .0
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
    pink = V3(.20, .115, .10); s.use(pink, SKIN); a = .62 * hz + sn; s.add("head", L([R(a - .02, -.15 * hy, .46 * hx, .42 * hy, .35 * hy), R(a + .14 * sn, -.13 * hy, .50 * hx, .45 * hy, .36 * hy)]), .010)
    s.use(NOSE, SKIN); s.add("head", Ball(H(a + .32 * sn, -.10 * hy, .20 * hx), (.125 * hx, .19 * hy, .18 * hx), s.ang), .007, cut=True); s.use(hide, FUR)
    s.eye_at(.46 * hz, .40 * hy, .54 * hx, .105 * hx, (.55, .20, .82), 1.25, "round"); s.ears(-.38 * hz, .74 * hy, .66 * hx, hy * .95, hx * .32, .75, .2, .15); iv = V3(.80, .72, .54); t = .62 * hz + .62 * sn; q = H
    tusk = [tuple(q(t - .03, -.68 * hy, .32 * hx)) + (.050,), tuple(q(t + .03, -.60 * hy, .72 * hx)) + (.056,), tuple(q(t + .13, -.22 * hy, 1.16 * hx)) + (.050,), tuple(q(t + .20, .38 * hy, 1.32 * hx)) + (.036,), tuple(q(t + .17, 1.02 * hy, 1.20 * hx)) + (.018,), tuple(q(t + .08, 1.42 * hy, .96 * hx)) + (.001,)]
    s.tube(tusk, "jaw", dark(iv, .55), iv, sides=10, n=24, ridge=.035)
    s.tube([tuple(A(p[:3]) * MIR) + (p[3],) for p in tusk[:3]] + [tuple((A(tusk[2][:3]) * .45 + A(tusk[3][:3]) * .55) * MIR) + (.043,)], "jaw", dark(iv, .55), dark(iv, .1), sides=10, n=13, ridge=.035)      # the left one snapped long ago
    s.tube([tuple(q(t - .10, -.48 * hy, .40 * hx)) + (.030,), tuple(q(t - .07, -.40 * hy, .78 * hx)) + (.031,), tuple(q(t - .03, -.05 * hy, 1.00 * hx)) + (.020,), tuple(q(t - .05, .30 * hy, 1.00 * hx)) + (.001,)], "head", dark(iv, .35), iv, sides=8, n=12, ridge=.06, mirror=True)
    for i in range(6): tt = .30 * hz + i * .062; s.spike(H(tt, -.60 * hy, (.52 - i * .035) * hx), s.up + V3(.1, 0, 0), .014, .055, "jaw", dark(iv, .25), mirror=True); s.spike(H(tt + .03, -.50 * hy, (.54 - i * .035) * hx), -s.up + V3(.1, 0, 0), .013, .045, "head", dark(iv, .25), mirror=True)
    s.at_mouth = H(a, -.5 * hy); s.tail(3, .045, .5, .9); s.go(.0125, 15000); P, N = s.P, s.N
    s.stripes(dark(hide, .4), 9, .35); s.shade((.30, .24, .16), ss(s.y0 * .55, .02, P[:, 1]) * .6); s.shade((.42, .30, .26), s.isin("head") * ss(.35 * hz, .9 * hz, (P - s.P0) @ s.fd) * .5)
    # the crown of Caer Vel, bent open where the tusk went through it; nobody has come back for it
    c0 = A(tusk[3][:3]) * .62 + A(tusk[2][:3]) * .38; ax = unit(A(tusk[3][:3]) - A(tusk[2][:3]) + V3(.35, 0, -.2)); e1 = unit(np.cross(ax, [0, 0, 1])); e2 = np.cross(ax, e1); gold = V3(.50, .385, .19); R0 = .118; c0 = c0 - V3(0, .5 * (R0 - .045), 0)
    ringp = lambda a, k=1., h=0.: c0 + (e1 * np.cos(a) + e2 * np.sin(a) * .92) * R0 * k + ax * h
    s.shell([[ringp(a, 1 + .03 * np.sin(a * 5), h) for a in np.linspace(.2, 6.15, 25)] for h in (-.030, 0, .030)], "jaw", gold, METAL, edge=light(gold, .25), thick=.007)
    for i in range(9): a = .35 + i * .70; s.spike(ringp(a, 1.02, .028), ax + (ringp(a) - c0) / R0 * (.25 + .5 * (i == 3)), .015, .085 if i % 2 == 0 else .05, "jaw", gold, light(gold, .3), kind=METAL, sides=4, n=3); s.ball(ringp(a + .35, 1.05), .012, "jaw", (.32, .05, .06), SLIME, seg=6, rings=4)
    scars(s, 15, lambda P, N: s.isin("body", "neck", "head", "fl_u", "fr_u") & (np.abs(N[:, 0]) > .4), (.40, .27, .23), (.14, .34), .012)
    s.tufts(720, lambda P, N, b: s.isin("body", "neck") * ss(.30, .80, N[:, 1]) * ss(-1.0, .2, P[:, 2] / bz + .35), .33, .015, bris, (.27, .20, .155), lift=.95, seg=4)
    s.tufts(120, lambda P, N, b: s.isin("head") * ss(.45, .9, N[:, 1]) * (P[:, 2] < s.P0[2] + .06), .17, .013, bris, (.25, .185, .145), lift=.8)
    s.tufts(520, lambda P, N, b: s.isin("body", "neck", "fl_u", "fr_u", "hl_u", "hr_u") * ss(.5, .0, N[:, 1]), .13, .014, None, dark(hide, .15), lift=.18)
    s.tufts(300, lambda P, N, b: s.isin("head") * ss(.35, -.2, N[:, 1]) * ss(.62 * hz + .9 * sn, .62 * hz + .55 * sn, (P - s.P0) @ s.fd), .085, .012, dark(hide, .25), (.25, .185, .145), lift=.22, flow=lambda p, n: (0, -.6, -1)); s.tufts(26, lambda P, N, b: s.isin("head", "jaw") * ss(.62 * hz + .3 * sn, .62 * hz + .7 * sn, (P - s.P0) @ s.fd) * (np.abs(N[:, 1]) < .6), .15, .0028, (.55, .48, .38), lift=.9)      # cheeks and chin are hairy too, with whiskers
    s.tufts(150, lambda P, N, b: s.isin("jaw", "neck") * ss(-.1, -.7, N[:, 1]), .19, .013, bris, (.25, .185, .145), lift=.2, flow=lambda p, n: (0, -1, -.3)); s.tufts(40, lambda P, N, b: s.isin("tail2"), .20, .012, bris, lift=.3); return s


# ---------------------------------------------------------------- the Bog Mother
def bog_mother(d):
    s = Blob("bog_mother", d, SLIME); mud, sl, pale = V3(.115, .118, .075), V3(.205, .215, .115), V3(.44, .43, .29); s.c["skin"] = mud * 1.15; s.c["belly"] = sl; R = s.R; r = s.rng; s.cr = 0.; row = s.row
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
    weed = V3(.125, .17, .075); s.tufts(420, lambda P, N, b: s.isin("body") * ss(.45, .0, N[:, 1]) * (P[:, 1] > .35 * R) * (P[:, 2] < .62 * R), .36, .017, weed, (.25, .28, .13), lift=.10, flow=lambda p, n: (0, -1, 0), kind=SKIN, seg=5, flat=.3)
    s.tufts(260, lambda P, N, b: s.isin("body", "face") * ss(.35, .9, N[:, 1]), .11, .030, (.145, .20, .08), (.28, .33, .14), lift=.5, flat=.25, kind=SKIN); s.tufts(60, lambda P, N, b: s.isin("mouth") * ss(.0, -.6, N[:, 1]), .22, .010, (.27, .29, .15), (.42, .43, .25), lift=.05, flow=lambda p, n: (0, -1, 0), kind=SLIME, seg=5)
    # the shrine that went down with her: two leaning posts of stone, the lintel slipped between them, steps the moss has eaten
    st = V3(.255, .26, .225); O = s.q(.08, 1.06, -.34); yw = turn(roll=.16, pitch=-.12); W = lambda x, y, z: O + V3(x, y, z) @ yw
    def moss(p, k, n=10):
        for j in range(n): s.leaf(p + V3(r.normal() * k, r.uniform(-.2, .3) * k, r.normal() * k), (r.normal(), .35, r.normal()), (0, 1, 0), r.uniform(.05, .10), r.uniform(.03, .05), "body", mix(weed, (.24, .28, .12), r.random()))
    for j, (w, dz) in enumerate(((.46, .40), (.38, .32), (.30, .25))):
        for x in (-1, 0, 1): s.box(W(x * w * .66, .06 + .085 * j, r.normal() * .01), (w * .32, .05, dz), "body", st * r.uniform(.75, 1.05), basis=turn(yaw=r.normal() * .05) @ yw, chip=.16)
    for sg, n_, lean in ((-1, 6, .05), (1, 4, -.10)):
        for j in range(n_):
            q = W(sg * .24 + lean * j * .10 * sg, .32 + j * .125, .02 * np.sin(j * 2)); s.box(q, (.075 - .004 * j, .060, .070), "body", st * r.uniform(.75, 1.1), basis=turn(yaw=r.normal() * .16, roll=lean) @ yw, chip=.18)
            if j % 2 == 0: moss(q + V3(0, .05, 0), .06, 5)
    top = W(-.05, 1.02, .0); s.box(top, (.33, .050, .085), "body", st * .95, basis=turn(roll=.30) @ yw, chip=.12); s.box(W(-.27, 1.11, .0), (.13, .035, .11), "body", st * .8, basis=turn(roll=-.12) @ yw, chip=.2); moss(top + V3(0, .06, 0), .16, 16)
    for j in range(9): u_ = -.30 + .075 * j; s.tube([tuple(top + V3(u_, -.03, .09)) + (.007,), tuple(top + V3(u_ + .01, -.03 - r.uniform(.08, .15), .10)) + (.006,), tuple(top + V3(u_, -.05 - r.uniform(.18, .42), .09)) + (.001,)], "body", weed, dark(weed, .2), SKIN, sides=4, n=6)
    for i in range(13): a = r.uniform(0, 6.28); o = s.q(np.sin(a) * 1.02, .12, np.cos(a) * 1.02); e = s.q(np.sin(a + .3) * 1.55, .03, np.cos(a + .3) * 1.55); s.tube([tuple(o + V3(0, .08, 0)) + (.055,), tuple((o + e) / 2 + V3(0, .05, 0)) + (.036,), tuple(e) + (.004,)], "body", (.22, .155, .10), (.34, .26, .17), BARK, sides=7, n=9, ridge=.12)
    return s


# ---------------------------------------------------------------- Sandmaw
def sandmaw(d):
    s = Worm("sandmaw", d, SKIN, .95, .13); hide, bel, ch, tooth = V3(.36, .235, .155), V3(.56, .44, .30), V3(.185, .115, .085), V3(.80, .72, .56); s.c.update(skin=hide, belly=bel); r = s.rng; R_ = s.r; s.tube_(-.09)
    for key, z in s.keys:                                                                           # soft folds between the rings, pads to grip with
        rr, y = s.rad(z), s.yc(z); s.use(dark(hide, .12), SKIN)
        for q in (.28, .40): s.add(key, L([(0, y, z - s.sp * q - .016, rr * .94, rr * .90, rr * .84), (0, y, z - s.sp * q + .016, rr * .94, rr * .90, rr * .84)]), .02)
        s.use(bel, SKIN)
        for q in (.18, -.16): s.add(key, Chain([(x * rr * .60, y - rr * (.93 - .30 * x * x), z + s.sp * q, rr * (.17 - .06 * x * x)) for x in np.linspace(-1, 1, 7)]), .03)
    s.use(hide, SKIN); s.headed((-.9, .0, .92, .90, .88), (-.3, .0, 1.10, 1.06, 1.02), (.25, .0, 1.12, 1.08, 1.05), (.55, .0, .98, .96, .94)); gul = lambda t: .30 + .56 * ss(-.75, 1.05, t)
    s.use((.25, .062, .055), SKIN); s.add("head", L([s.R(t, 0, gul(t) * (1.06 if k % 2 else .94), gul(t) * (1.06 if k % 2 else .94)) for k, t in enumerate(np.linspace(-.75, 1.75, 11))]), .02, cut=True)      # a gullet one could walk down, ringed like a windpipe
    for k in range(8): a = 6.283 * (k + .5) / 8; s.use(dark(hide, .15), SKIN); s.add("head", Ball(s.H(.20, np.sin(a) * 1.05, np.cos(a) * 1.05), (.17 * R_,) * 3), .05, mirror=False)                                  # a knuckle round every eye
    s.go(.0145, 13000); s.ventral(); z = s.P[:, 2]; s.shade(dark(hide, .5), ss(.3, .8, np.sin(z * 15 + 2 * np.sin(s.P[:, 0] * 14))) * ss(-.2, .4, s.N[:, 1]) * .45); t_ = (z - s.P0[2]) / R_; ax_ = np.linalg.norm(s.P[:, :2] - s.P0[:2], axis=1) / R_; into = s.isin("head", "f2") * (np.einsum("ij,ij->i", s.N[:, :2], s.P[:, :2] - s.P0[:2]) < .10 * R_) * (ax_ < gul(t_) * 1.12) * (t_ > -1.4)
    s.shade((.80, .68, .46), ss(.35, .1, s.open) * .5 * (1 - into)); s.shade((.30, .075, .06), into * 1.); s.shade((.012, .008, .010), into * ss(.95, -.15, t_))
    for k in range(8): a = 6.283 * (k + .5) / 8; o = V3(np.cos(a), np.sin(a), .35); s.eye(s.H(.26, np.sin(a) * 1.15, np.cos(a) * 1.15), .095 * R_, o, pupil="round", mirror=False)
    for ring in range(6):                                                                            # teeth all the way down it, each ring further into the dark
        n = 20 - ring * 2; t0 = .98 - ring * .24; g_ = gul(t0); dim = .85 ** ring * (1 - .10 * ring)
        for k in range(n): a = 6.283 * (k + .5 * (ring % 2)) / n + r.normal() * .04; u = V3(np.cos(a), np.sin(a), 0); s.spike(s.H(t0, 0) + u * R_ * g_ * 1.05, -u + V3(0, 0, -.25), R_ * .070 * (1 - .07 * ring), R_ * (.42 - ring * .035) * r.uniform(.75, 1.1), "head", dark(tooth, .35) * dim, light(tooth, .2) * dim, bend=(0, 0, -.10 * R_), sides=6)
    # the colossus's other hand has come all the way up, and holds on to the lip
    stone = V3(.46, .385, .28); q = R_ * .30; w0 = s.H(-.55, -.02, .05); w1 = s.H(.35, -.25, -.12); pl = s.H(.78, -.42, -.18); fwd = unit(V3(-.15, -.35, 1)); xh = unit(np.cross([0, 1, 0], fwd)); up_ = np.cross(fwd, xh)
    s.tube([tuple(w0) + (q * .62,), tuple(lerp(w0, w1, .5)) + (q * .60,), tuple(w1) + (q * .50,), tuple(pl - fwd * q * .45) + (q * .72,)], "head", stone * .12, stone * .72, STONE, sides=10, n=9, flat=.72, up=tuple(up_))
    s.tube([tuple(pl - fwd * q * .55) + (q * .72,), tuple(pl) + (q * .92,), tuple(pl + fwd * q * .55) + (q * .86,)], "head", stone * .72, stone * .95, STONE, sides=10, n=6, flat=.45, up=tuple(up_))
    for j in range(4): b = pl + fwd * q * .55 + xh * (j - 1.5) * q * .46; ln = q * (.82, 1.0, .95, .70)[j]; e1 = b + unit(fwd + xh * (j - 1.5) * .14 + up_ * .15) * ln; e2 = e1 + unit(fwd * .55 - up_ * .9) * ln * .85; finger(s, [b, e1, e2, e2 + unit(-fwd * .45 - up_) * ln * .62], q * .19, "head", stone * r.uniform(.9, 1.1))
    b = pl - fwd * q * .1 - xh * q * .85; finger(s, [b, b + unit(-xh + fwd * .5) * q * .7, b + unit(-xh * .6 + fwd) * q * 1.35], q * .22, "head", stone)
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
    sand = V3(.46, .385, .28)
    def rubble(c, k, bone, n=9):
        for j in range(n): q = r.uniform(.018, .05) * k; s.box(c + r.normal(size=3) * [.12, .03, .12] * k, (q, q * .7, q * .9), bone, sand * r.uniform(.7, 1.05), basis=turn(yaw=r.uniform(0, 3), roll=r.normal() * .5), chip=.3)
    def out(z, a, k=1.): return V3(np.sin(a) * s.rad(z) * k, s.yc(z) + np.cos(a) * s.rad(z) * k, z)
    z = -.62; a_ = 1.02; n = V3(np.sin(a_), np.cos(a_), .16); visage(s, out(z, a_, 1.24), n, (0, 1, .22), .285, "b0", sand, open_=(1, 0))                                                     # the colossus' face, one eye still open
    for j in range(16): g_ = 6.283 * j / 16; t1 = unit(np.cross(n, [0, 0, 1])); t2 = np.cross(n, t1); q = out(z, a_, .98) + (t1 * np.cos(g_) * .25 + t2 * np.sin(g_) * .30); s.spike(q, n + (q - out(z, a_)) * .8, .035, r.uniform(.05, .11), "b0", dark(hide, .2), hide, kind=SKIN, sides=5, n=3)       # skin stretched back round it
    rubble(out(z + .30, a_, 1.05), 1., "b0")
    z = .42; a_ = -.62; n = V3(np.sin(a_), np.cos(a_), .22); n = unit(n); x = unit(np.cross([0, 0, 1], n)); f = np.cross(n, x); w0 = out(z, a_, .80); k = .30                                  # and its hand, reaching out of the neck for the light
    s.tube([tuple(w0) + (.135 * k * 3,), tuple(w0 + n * .22) + (.30 * k,), tuple(w0 + n * .34) + (.36 * k,)], "f0", dark(sand, .15), sand, STONE, sides=9, n=7, flat=.72, up=tuple(f)); pl = w0 + n * .42; s.tube([tuple(pl - n * .10) + (.34 * k,), tuple(pl + n * .06) + (.42 * k,), tuple(pl + n * .17) + (.40 * k,)], "f0", sand, None, STONE, sides=10, n=6, flat=.48, up=tuple(f))
    for j in range(4): u_ = (j - 1.5) * .175 * k * 1.35; b = pl + n * .17 + x * u_; c = (.55, .22, .36, .8)[j]; ln = (.13, .155, .145, .115)[j]; e1 = b + unit(n + f * .15 * c + x * u_ * 1.4) * ln; e2 = e1 + unit(n * (1 - c) + f * (.4 + c)) * ln * .85; finger(s, [b, e1, e2, e2 + unit(n * (.4 - c) + f * 1.0) * ln * .62], .030, "f0", sand * r.uniform(.9, 1.05))
    t_ = pl - n * .02 + x * .40 * k; finger(s, [t_, t_ + unit(x + n * .5 + f * .3) * .12, t_ + unit(x * .7 + n * .9 + f * .6) * .21], .034, "f0", sand); rubble(out(z - .1, a_, 1.05), .9, "f0")
    for key, z, a_, l in (("b2", -1.72, -.50, 4), ("b4", -2.62, .55, 2)):                             # two drums of its columns, still fluted
        n = unit(V3(np.sin(a_), np.cos(a_), -.45)); o = out(z, a_, .70); q0 = .20 if key == "b2" else .15
        for j in range(l):
            c = o + n * j * q0 * .92 + r.normal(size=3) * .010; s.tube([tuple(c) + (q0 * .60,), tuple(c + n * q0 * .42) + (q0 * .56,), tuple(c + n * q0 * .84) + (q0 * .58,)], key, dark(sand, .12), sand, STONE, sides=16, n=5, ridge=.0)
            for i in range(12): g_ = 6.283 * i / 12; t1 = unit(np.cross(n, [0, 0, 1])); t2 = np.cross(n, t1); d0 = t1 * np.cos(g_) + t2 * np.sin(g_); s.tube([tuple(c + d0 * q0 * .56) + (q0 * .075,), tuple(c + n * q0 * .82 + d0 * q0 * .54) + (q0 * .075,)], key, dark(sand, .05), light(sand, .05), STONE, sides=5, n=2)
        t1 = unit(np.cross(n, [0, 0, 1])); s.ball(o + n * (l * .92 - .06) * q0, (q0 * .59, q0 * .10, q0 * .59), key, dark(sand, .12), STONE, seg=11, rings=5, basis=A([t1, unit(n + t1 * .22), np.cross(t1, n)])); rubble(out(z + .2, a_, 1.05), .8, key, 6)
    e = V3(0, s.yc(s.z0), s.z0 + .05); s.tube([tuple(e) + (.05,), tuple(e + V3(.10, .05, -.20)) + (.040,), tuple(e + V3(.13, .12, -.42)) + (.022,), tuple(e + V3(.06, .20, -.60)) + (.001,)], s.keys[0][0], ch, tooth, CHITIN, sides=7, n=12, mirror=True)      # forked tail
    s.tufts(240, lambda P, N, b: ss(-.55, .1, N[:, 1]) * ~s.isin("head", "jaw"), .12, .006, dark(ch, .2), (.7, .55, .36), lift=.7, flow=lambda p, n: (0, -.3, -1), kind=HORN); return s


# ---------------------------------------------------------------- Rimecoil
def rimecoil(d):
    """The river that froze as it fell. Slate back, a belly like the underside of ice, water still hanging off it."""
    s = Worm("rimecoil", d, SCALE, 1.0, .10); hide, bel, deep, fro = V3(.165, .20, .235), V3(.50, .54, .55), V3(.075, .098, .125), V3(.70, .745, .76); s.c.update(skin=hide, belly=bel); r = s.rng; R_ = s.r; H = s.H; s.tube_(-.04); s.use(hide, SCALE)
    s.headed((-.8, .05, .80, .78, .76), (0., .20, 1.02, .82, .70), (.7, .20, .88, .66, .50), (1.4, .04, .60, .46, .34), (2.15, -.04, .50, .38, .28), (2.6, -.10, .36, .26, .18)); s.headed((-.1, -.12, .30, .46, .44, .72), (.6, -.16, .22, .30, .30, .66)); s.headed((2.05, .34, .15, .13, .14, .26), (2.42, .28, .17, .13, .14, .28)); s.headed((.55, .78, .12, .12, .2, .34), (1.3, .46, .09, .08, .14, .24), (1.95, .34, .06, .06, .1, .16))
    s.jawed((-.2, -.50, .74, .28, .32), (.8, -.60, .60, .20, .26), (1.7, -.56, .44, .16, .20), (2.35, -.46, .30, .13, .15)); s.gape(.25, 3.0, -.36, 1.5, .03); s.look(.86, .44, .62, .135, 1.35); s.use(NOSE, SKIN); s.add("head", Ball(H(2.52, .24, .26), (.07 * R_, .07 * R_, .10 * R_)), .005, cut=True)
    s.go(.0155, 9500); s.ventral(); P, N = s.P, s.N; up = N[:, 1]; s.shade(deep, ss(.05, .8, up) * .8); s.mottle((.30, .36, .39), 4., .50, .64, .55, ss(-.3, .5, up), 2, (1, 1, .5)); s.shade(fro, ss(.55, .95, up) * ss(.52, .75, np.sin(P[:, 2] * 7) * np.sin(P[:, 0] * 21 + P[:, 2] * 5)) * .65); s.shade((.36, .15, .16), s.isin("head", "jaw") * ss(.25, .05, s.open) * .35)
    s.teeth(.45, 2.45, .58, .34, -.26, -.48, .26, 9, 2.0); H = s.H
    s.fan((-.35, .20, .76), 2.0, -.8, 1.15, mix(hide, fro, .35), fro, 7, .75, .72, .35)
    for k in range(9):                                                                              # the shell on its nape, lapped like broken river ice
        z = s.z1 - .10 - k * .12; rr = s.rad(z); G = [[(np.sin(a) * rr * (1.03 + .10 * v), s.yc(z) + rr * np.cos(a) * (1.0 + .10 * v), z + .07 - (.17 + .05 * np.sin(a * 6 + k * 2)) * v) for a in np.linspace(-.85, .85, 9)] for v in (0, .3, .65, 1)]; s.shell(G, s.bone_at(z), dark(deep, .1), CHITIN, edge=mix(deep, fro, .7), thick=.010)
    s.tube([tuple(H(2.3, .0, .42)) + (.020,), tuple(H(2.9, -.05, 1.2)) + (.015,), tuple(H(2.3, .35, 2.4)) + (.009,), tuple(H(1.0, .2, 3.1)) + (.001,)], "head", hide, fro, SKIN, sides=6, n=16, mirror=True)
    return s


# ---------------------------------------------------------------- the Glasswarden
def ashlar(s, a, b, ra, rb, bone, col, n, k=7, mirror=True, flat=1., chip=.14, moss=None):
    """Courses of dressed stone round a limb, no two rings quite in line."""
    a, b = A(a), A(b); d = unit(b - a); x = unit(np.cross(d, V3(0, .05, 1))); z = np.cross(x, d); ln = np.linalg.norm(b - a) / n
    for i in range(n):
        R_ = ra + (rb - ra) * (i + .5) / n; tw = s.rng.uniform(0, 6.28); sh_ = s.rng.normal(size=3) * R_ * .035
        for j in range(k):
            q = tw + 6.283 * j / k + s.rng.normal() * .05; e = x * np.cos(q) + z * np.sin(q) * flat; e = unit(e); t = np.cross(d, e); c = a + d * ln * (i + .5) + (x * np.cos(q) + z * np.sin(q) * flat) * R_ * .80 + sh_
            s.box(c, (R_ * 3.0 / k * s.rng.uniform(.84, .97), ln * .46, R_ * .30 * s.rng.uniform(.85, 1.2)), bone, A(col) * s.rng.uniform(.74, 1.12), basis=A([t, d, e]), chip=chip, mirror=mirror)


def glasswarden(d):
    """The chapel of Thornwatch got up to look for its people. It took its saint along, and his window."""
    s = Lord("glasswarden", d, surf=STONE, flatpaint=True, cracks=.0, wide=1.0); st, dk, ld = V3(.355, .335, .355), V3(.175, .16, .185), V3(.10, .095, .105); s.c["skin"] = dk; r = s.rng; B = s.tr; tx, ty, tz, ar, lr, hr = s.tx, s.ty, s.tz, s.ar, s.lr, s.hr; H = s.hd
    s.trunk(belly=-.10, chest=.92, waist=.80, neck=.9); s.arms(.80, forearm=.80); s.shanks(.85, toes=0, claw=False, foot=1.0, flat=True); s.go(.016, 6000)
    S, E, W, T_, K, A_ = s.S, s.E, s.W_, s.T, s.K, s.A; q = s.fi
    ashlar(s, lerp(S, E, .18), lerp(S, E, .98), ar * 1.22, ar * .96, "arm_*", st, 4); ashlar(s, lerp(E, W, .04), lerp(E, W, 1.0), ar * 1.12, ar * 1.42, "elbow_*", st, 4, 8)
    ashlar(s, lerp(T_, K, .05), lerp(T_, K, .98), lr * 1.25, lr * 1.0, "thigh_*", st, 3); ashlar(s, lerp(K, A_, .02), lerp(K, A_, .92), lr * 1.02, lr * 1.22, "knee_*", st, 3)
    for w_, h_, y_, z_ in ((1.65, .26, .26, .55), (1.38, .24, .72, .42)): s.box(V3(A_[0], y_ * lr, z_ * lr), (w_ * lr, h_ * lr, w_ * lr * 1.30), "foot_*", dark(st, .22), chip=.10, mirror=True)           # it walks on its own plinths
    # hands: five stones each and the mortar between them
    x_, d_ = s.xh, s.dw; bk = unit(np.cross(d_, x_)); bk = bk if bk[2] > 0 else -bk; M = A([x_, d_, bk]); s.box(W + d_ * q * .62, (.86 * q, .62 * q, .56 * q), "hand_*", st, basis=M, chip=.14, mirror=True)
    for j in range(4):
        u_ = (j - 1.5) * .43 * q; a = W + d_ * q * 1.38 + x_ * u_; s.box(a, (.19 * q, .24 * q, .22 * q), "hand_*", st * r.uniform(.8, 1.1), basis=M, chip=.16, mirror=True); s.box(a + d_ * .40 * q - bk * .10 * q, (.175 * q, .20 * q, .20 * q), "hand_*", st * r.uniform(.8, 1.1), basis=turn(pitch=0) @ M, chip=.18, mirror=True); s.box(a + d_ * .70 * q - bk * .30 * q, (.16 * q, .17 * q, .18 * q), "hand_*", dark(st, .15), basis=M, chip=.22, mirror=True)
    for j in range(2): s.box(W + d_ * q * (.66 + .38 * j) - x_ * q * (1.05 + .12 * j), (.22 * q, .22 * q, .22 * q), "hand_*", st * r.uniform(.8, 1.05), basis=M, chip=.18, mirror=True)
    # the west front: two piers, a pointed arch with its mouldings, a gable, courses down the flanks and back
    for sg in (-1, 1):
        for j in range(8): u = .02 + j * .215; s.box(B(u, .56, sg * tx * (.80 + .012 * j)), (tx * .20 * r.uniform(.9, 1.06), ty * .103, tz * .46), "torso", st * r.uniform(.76, 1.12), basis=turn(yaw=r.normal() * .05), chip=.10); s.box(B(u, -.35, sg * tx * (.90 + .012 * j)), (tx * .15, ty * .103, tz * .46), "torso", st * r.uniform(.72, 1.0), basis=turn(yaw=r.normal() * .05), chip=.12)
    for j in range(8):
        for i in range(5): u = .02 + j * .215; s.box(B(u, -.86, (i - 2 + .5 * (j % 2) - .25) * tx * .38), (tx * .18, ty * .103, tz * .12), "torso", st * r.uniform(.68, .98), basis=turn(roll=r.normal() * .02), chip=.12)
    for lay, (R_, f_, w, c) in enumerate(((.80, 1.10, .080, st), (.66, 1.02, .055, dark(st, .2)))):
        pts = [B(.98 + .80 * (1 - (abs(t)) ** 1.7) * (R_ / .80), f_, t * tx * R_) for t in np.linspace(-1, 1, 15)]
        for j in range(14): a, b = pts[j], pts[j + 1]; m = (a + b) / 2; e = unit(b - a); s.box(m, (np.linalg.norm(b - a) * .47, tx * w * 1.25, tz * .15), "torso", A(c) * r.uniform(.85, 1.12), basis=A([e, np.cross([0, 0, 1], e), [0, 0, 1]]), chip=.08)
    for sg in (-1, 1):                                                                              # slim shafts either side with little capitals
        a, b = B(.04, 1.10, sg * tx * .73), B(1.0, 1.12, sg * tx * .73); s.tube([tuple(a) + (.036,), tuple(lerp(a, b, .06)) + (.024,), tuple(lerp(a, b, .92)) + (.023,), tuple(b) + (.042,)], "torso", st, light(st, .1), STONE, sides=9, n=14)
    s.box(B(.02, .62), (tx * .92, ty * .085, tz * .52), "torso", dark(st, .1), chip=.08); s.box(B(-.18, .40), (tx * .82, ty * .10, tz * .62), "hips", dark(st, .25), chip=.08)
    # shoulders: buttresses, one still with its pinnacles, one with only half of a flying arch
    s.box(S + V3(.12 * ar, .25 * ar, 0), (1.55 * ar, .62 * ar, 1.35 * ar), "arm_*", st * .95, basis=turn(roll=-.10), chip=.10, mirror=True); s.box(S + V3(.10 * ar, .98 * ar, 0), (1.72 * ar, .16 * ar, 1.52 * ar), "arm_*", dark(st, .25), basis=turn(roll=-.10), chip=.06, mirror=True)
    def pinnacle(o, h, w, bone, lean=0.):
        d0 = unit(V3(lean, 1, 0)); s.box(o + d0 * h * .22, (w, h * .24, w), bone, st * r.uniform(.85, 1.05), basis=turn(yaw=.05), chip=.06); s.box(o + d0 * h * .48, (w * 1.28, h * .035, w * 1.28), bone, dark(st, .2), chip=.05)
        s.tube([tuple(o + d0 * h * .48) + (w * 1.25,), tuple(o + d0 * h * .80) + (w * .55,), tuple(o + d0 * h * 1.05) + (w * .12,)], bone, st, light(st, .08), STONE, sides=4, n=5); s.ball(o + d0 * h * 1.07, w * .30, bone, light(st, .1), STONE, seg=6, rings=4)
        for j in range(4):
            for g_ in range(4): e = V3(np.cos(g_ * 1.571 + .785), 0, np.sin(g_ * 1.571 + .785)); t = .56 + .11 * j; s.spike(o + d0 * h * t + e * w * 1.2 * (1.05 - t) * 1.9, e + V3(0, .7, 0), w * .16, w * .5, bone, st, light(st, .12), kind=STONE, sides=4, n=3)
    Sl = S * MIR
    for x, z, h, w in ((.1, .0, 1.05, .070), (-1.1, .85, .55, .046), (-1.15, -.85, .62, .046), (.95, .85, .42, .040)): pinnacle(Sl + V3(x * ar, 1.10 * ar, z * ar), h, w, "arm_l", -.03)
    for j in range(7): g_ = .20 + j * .215; o = S + V3(.45 * ar, 1.0 * ar, -.1 * ar); R_ = 3.0 * ar; c = o + V3(-R_ * .95 + R_ * np.cos(g_) , R_ * np.sin(g_) * .95, 0); s.box(c, (.52 * ar * (1 - .04 * j), R_ * .125, .62 * ar), "arm_r", st * r.uniform(.78, 1.1), basis=turn(roll=g_), chip=.12 + .02 * j)
    pinnacle(S + V3(1.0 * ar, 1.05 * ar, .8 * ar), .40, .042, "arm_r", .10)
    # the saint's head in its niche, eyes shut
    s.tube([tuple(H(-.35, .0)) + (.95 * hr,), tuple(H(-.30, .8)) + (1.12 * hr,), tuple(H(-.35, 1.45)) + (.98 * hr,), tuple(H(-.45, 1.95)) + (.35 * hr,)], "head", dark(st, .25), dark(st, .1), STONE, sides=12, n=9); visage(s, H(.72, .78), s.fd + V3(0, -.10, 0), s.up, 1.05 * hr, "head", light(st, .12), (0, 0), wear=.8, res=(46, 36))
    s.tube([tuple(H(.20 - .20 * abs(np.cos(a)), .80 + 1.18 * np.cos(a), .94 * np.sin(a))) + (.17 * hr,) for a in np.linspace(-2.5, 2.5, 13)], "head", st, light(st, .1), STONE, sides=7, n=25)      # the hood's hem
    s.box(H(-.20, -.25), (1.15 * hr, .22 * hr, .95 * hr), "head", dark(st, .2), chip=.10)
    for eye_ in (-1, 1): s.eye(H(1.17, .965, .29 * 1.05 * eye_), .055 * hr, s.fd, pupil=None, mirror=False)
    for j in range(60): i = s.spot(ss(.2, .9, s.N[:, 1])); s.leaf(s.P[i] + V3(0, .03, 0), r.normal(size=3) + V3(0, .4, 0), (0, 1, 0), r.uniform(.04, .07), .035, s.dom[i], (.17, .20, .10))
    return s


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
    s = Lord("kharzul", d, surf=STONE, cracks=.75, flatpaint=True, wide=1.); slag, iron = V3(.155, .125, .108), V3(.185, .175, .17); s.c["skin"] = slag; s.c["belly"] = light(slag, .05); r = s.rng; B = s.tr; tx, ty, tz = s.tx, s.ty, s.tz
    s.trunk(belly=.20, chest=1.12, waist=.98, neck=1.35); s.arms(1.30, forearm=1.45); s.hands(4, iron, ln=1., grip=("r",)); s.shanks(1.25, toes=3, claw=iron, foot=1.25)
    s.use(dark(slag, .1), STONE, .9)                                                                 # burnt muscle bunched under a crust
    s.add("torso", L([s.r(1.05, -.5, .5, .5, x=.0), s.r(1.5, -.55, .8, .55, x=.0), s.r(1.75, -.30, .5, .4, x=.0)]), .06); s.add("arm_*", Ball(lerp(s.S, s.E, .25) + V3(.45 * s.ar, 0, .1 * s.ar), (1.0 * s.ar, 1.5 * s.ar, 1.15 * s.ar)), .04); s.add("elbow_*", Ball(lerp(s.E, s.W_, .30) + V3(.45 * s.ar, 0, 0), (.85 * s.ar, 1.4 * s.ar, 1.0 * s.ar)), .035)
    for k in range(2): s.add("torso", L([s.r(.30 + k * .28, .50, .10, .16, x=.84), s.r(.36 + k * .28, .10, .10, .16, x=1.0)]), .04)
    s.skull(.12, 1.3, 1.2, 1.1, 1.1); s.lips(1.0, .40, .16, 4, .14)
    s.go(.0135, 14000, s.fi * 1.3); P, N = s.P, s.N; s.shade((.10, .085, .08), ss(.2, .9, N[:, 1]) * .55); s.shade((.55, .16, .05), ss(.45, .1, s.open) * .55)
    s.rocks(95, lambda P, N, b: (s.isin("torso") * ss(.35, -.2, N[:, 2]) * (P[:, 1] > s.H + .1) + s.isin("arm") * .9 + s.isin("elbow") * .5 + s.isin("thigh") * .5) * ss(-.7, -.1, N[:, 1]), (.05, .13), slag, -.12)
    s.rocks(26, lambda P, N, b: s.isin("hand", "foot", "knee") * ss(-.2, .4, N[:, 2]) * ss(-.4, .2, N[:, 1]), (.03, .06), dark(slag, .15), .05); return s


def hrimgar(d):
    s = Lord("hrimgar", d, surf=SKIN, cracks=.18, claws=1.2); sk, ice = V3(.29, .325, .365), V3(.47, .62, .72); s.c["skin"] = sk; s.c["belly"] = light(sk, .18); r = s.rng; B = s.tr; tx, ty, tz, hr = s.tx, s.ty, s.tz, s.hr
    s.trunk(belly=.04, chest=1.08, waist=.80, neck=1.25); s.arms(1.18, low=dark(sk, .25), forearm=1.25); s.hands(4, ice, low=dark(sk, .3)); s.shanks(1.18, low=dark(sk, .25), toes=4, claw=ice, foot=1.15)
    s.use(sk, SKIN)
    for k in range(3): s.add("arm_*", L([tuple(lerp(s.S, s.E, .1) + V3((k - 1) * .7, .3, .75) * s.ar) + (.10 * s.ar,) * 3, tuple(lerp(s.S, s.E, .75) + V3((k - 1) * .5, 0, .95) * s.ar) + (.12 * s.ar,) * 3]), .03)                 # sinews
    s.add("elbow_*", L([tuple(lerp(s.E, s.W_, .1) + V3(.2, 0, .85) * s.ar) + (.13 * s.ar,) * 3, tuple(lerp(s.E, s.W_, .9) + V3(-.1, 0, .55) * s.ar) + (.10 * s.ar,) * 3]), .03)
    s.skull(.20, 1.5, 1.15, 1.02, 1.25); s.use(dark(sk, .2), SKIN)
    s.add("head", Ball(s.hd(.72, .40, .62), (.24 * hr, .20 * hr, .22 * hr)), .05, cut=True)                                                       # starved cheeks
    for k in range(3): s.add("head", Chain([tuple(s.hd(.80 - .10 * k - .25 * x * x, 1.12 + .13 * k, x * .55)) + (.018 * hr / .24,) for x in np.linspace(-1, 1, 7)]), .012, cut=True)
    s.use(sk, SKIN); s.nose(1.10, .50, .16, .13); s.look(.72, .74, .34, .135, 1.25, None, (.03, .04, .07)); s.lips(1.12, .40, .16, 5, .17, tusk=.55)
    s.go(.0125, 14000, s.fi * 1.7); P, N = s.P, s.N; s.shade((.62, .68, .72), ss(.35, .95, N[:, 1]) * .55); s.shade((.13, .15, .19), s.isin("hand", "foot") * .6 + ss(.45, .1, s.open) * .4)
    vein = np.abs(np.sin(P[:, 1] * 13 + 3 * np.sin(P[:, 0] * 9)) + .6 * np.sin(P[:, 2] * 17 + P[:, 1] * 7)); s.shade((.17, .23, .32), ss(.10, .02, vein) * s.isin("arm", "elbow", "torso", "thigh", "knee") * .6)
    fur = V3(.56, .555, .55); win = lambda P: (P[:, 2] > .45 * tz) & (np.abs(P[:, 0]) < .62 * tx) & (P[:, 1] < s.t0[1] + 1.62 * ty)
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


# ---------------------------------------------------------------- the armoured lords
def trimmed(s, G, bone, col, gold, rim=.010, thick=.014, sides=True, mirror=False):
    """A plate from rows of points with a rolled rim laid round its edge."""
    G = A(G); s.shell(G, bone, col, METAL, edge=col, thick=thick, mirror=mirror); E = [G[0], G[-1]] + ([G[:, 0], G[:, -1]] if sides else [])
    for e in E: s.tube([tuple(q) + (rim,) for q in e], bone, gold, None, METAL, sides=6, n=len(e) * 2 - 1, mirror=mirror)


def two_hands(s, claw, col_r, col_l, kind=SKIN, thin=1., ln=1.2):
    """The left hand open and clawed, the right one shut round a grip. The sculpt is mirrored, so only the
    palms are in it; the fingers are laid on side by side."""
    q = s.fi; W, d, x = s.W_, s.dw, s.xh; bk = unit(np.cross(d, x)); bk = bk if bk[2] > 0 else -bk; T = lambda p, w, u: tuple(p) + (w * q, u * q, u * q)
    s.add("hand_*", L([T(W - d * .15 * q, .50, .42), T(W + d * .45 * q, .72, .40), T(W + d * .95 * q, .80, .34)]), .025)
    for bone, m, col, shut in (("hand_r", V3(1, 1, 1), col_r, True), ("hand_l", MIR, col_l, False)):
        def finger(pts, w, tip):
            for a, b in zip(pts[:-1], pts[1:]): a, b = A(a), A(b); s.tube([tuple((a - (b - a) * .06) * m) + (w * q,), tuple(lerp(a, b, .3) * m) + (w * .80 * thin * q,), tuple(lerp(a, b, .7) * m) + (w * .76 * thin * q,), tuple((b + (b - a) * .04) * m) + (w * .92 * q,)], bone, dark(col, .08), None, kind, sides=8, n=7); w *= .88
            if tip: e = unit(pts[-1] - pts[-2]); s.spike((pts[-1] - e * .05 * q) * m, (e - bk * .25) * m, w * .85 * q, .62 * q, bone, claw, dark(claw, .4), bend=tuple(-bk * .14 * q * m), sides=6)
        for k in range(4):
            u = (k - 1.5) * .39; a = W + d * .92 * q + x * u * q; sp = x * u * .5
            if shut: e1 = a + d * .30 * q + bk * .06 * q; e2 = e1 + (-bk * .58 + d * .02) * q; e3 = e2 - d * .42 * q + bk * .10 * q
            else: e1 = a + (d + sp * .6 + bk * .12) * .58 * q * ln; e2 = e1 + unit(d + sp * .5 - bk * .55) * .50 * q * ln; e3 = e2 + unit(d - bk * 1.2) * .34 * q * ln
            finger([a, e1, e2, e3], .20, not shut)
        t = W + d * .35 * q - x * .60 * q; e1 = t + unit(d * .8 - x * .6 - bk * .3) * .55 * q; e2 = e1 + (unit(x * .9 - bk * .8) * .5 if shut else unit(d - bk * .5 + x * .1) * .45) * q; finger([t, e1, e2], .22, not shut)
    s.palm = W + d * .85 * q - bk * .28 * q


def harness(s, m, gold, bare=False):
    """Rounded plate for the limbs: rolled gold rims, a keel down every shin and forearm."""
    def cuff(a, b, ra, rb, bone, col, flare=1.12):
        a, b = A(a), A(b); d = unit(b - a); x = unit(np.cross(d, V3(0, 0, 1))); z = np.cross(x, d); Q = np.linspace(0, 6.283, 19); at = lambda t, q, k=0.: a + (b - a) * t + (x * np.cos(q) + z * np.sin(q)) * (q * 0 + 1) * k
        rad = lambda t: (ra + (rb - ra) * t) * (1 + (flare - 1) * max(0, 1 - t * 7) + (flare - 1) * .6 * max(0, t * 7 - 6))
        trimmed(s, [[at(t, q, rad(t)) for q in Q] for t in (0, .07, .15, .5, .86, .94, 1)], bone, col, gold, .0085 * s.ar / .09, .012, sides=False, mirror=True)
        s.tube([tuple(at(.17, q, rad(.17) + .003)) + (.005,) for q in Q], bone, dark(gold, .3), None, METAL, sides=5, n=37, mirror=True)
    S, E, W, T_, K, A_, ar, lr = s.S, s.E, s.W_, s.T, s.K, s.A, s.ar, s.lr; mm = lambda t=.2: mix(m, dark(m, .45), s.rng.uniform(0, t)); X = s.xh; bk = V3(0, 0, 1)
    cuff(lerp(E, W, .16), lerp(E, W, .96), ar * 1.26, ar * .98, "elbow_*", mm(), flare=1.10)
    if not bare: cuff(lerp(S, E, .42), lerp(S, E, .90), ar * 1.36, ar * 1.16, "arm_*", mm(.5))
    s.tube([tuple(lerp(E, W, .10) + X * ar * 1.32) + (ar * .13,), tuple(lerp(E, W, .45) + X * ar * 1.24) + (ar * .22,), tuple(lerp(E, W, .96) + X * ar * 1.06) + (ar * .08,)], "elbow_*", gold, None, METAL, sides=6, n=9, mirror=True)
    s.plate(E - bk * .05 * ar, (ar * 1.35, ar * 1.35, ar * 1.35), "elbow_*", mm(), turn(pitch=1.75), edge=gold, cut=.5, rivets=8); s.spike(E - bk * ar * 1.1, (.2, .55, -1), ar * .42, ar * 1.5, "elbow_*", dark(m, .1), gold, kind=METAL, sides=6, mirror=True)
    if not bare: cuff(lerp(T_, K, .22), lerp(T_, K, .88), lr * 1.50, lr * 1.22, "thigh_*", mm(.5))
    cuff(lerp(K, A_, .14), lerp(K, A_, .95), lr * 1.22, lr * .95, "knee_*", mm(), flare=1.10)
    s.tube([tuple(lerp(K, A_, .10) + bk * lr * 1.25) + (lr * .13,), tuple(lerp(K, A_, .45) + bk * lr * 1.20) + (lr * .20,), tuple(lerp(K, A_, .97) + bk * lr * 1.04) + (lr * .08,)], "knee_*", gold, None, METAL, sides=6, n=9, mirror=True)
    s.plate(K + bk * .10 * lr, (lr * 1.26, lr * 1.32, lr * 1.12), "knee_*", mm(), turn(pitch=-1.40), edge=gold, cut=.5, rivets=9); s.spike(K + bk * lr * 1.38, (0, .5, 1), lr * .34, lr * .75, "knee_*", gold, light(gold, .3), kind=METAL, sides=6, mirror=True)
    g = V3(A_[0], 0, A_[2]); [s.plate(g + V3(.004, .0, lr * (2.05 - .62 * i)), (lr * (1.02 + .08 * i), lr * (.74 + .26 * i), lr * 1.25), "foot_*", mm(.4), edge=gold, cut=.50) for i in range(4)]
    s.spike(g + V3(0, .35 * lr, 3.05 * lr), (0, .12, 1), lr * .32, lr * .8, "foot_*", gold, light(gold, .3), kind=METAL, mirror=True); return mm


def bare_skull(s, col, w=1.):
    hr = s.hr; s.use(col, HORN, 0, 0); s.add("head", L([s.R(-.42, .88, .60 * w, .62), s.R(-.05, .95, .82 * w, .74, .70), s.R(.48, .90, .68 * w, .54, .48)]), .02); s.add("head", L([s.R(.30, .58, .34, .13, x=.42), s.R(.62, .58, .24, .13, x=.42), s.R(.80, .42, .20, .22, x=.14)]), .02)
    s.add("head", L([s.R(.72, .98, .12, .09, x=.10), s.R(.70, 1.06, .16, .10, x=.36), s.R(.40, 1.0, .10, .12, x=.64)]), .02); s.add("jaw", L([s.R(-.05, .20, .60, .13), s.R(.42, .0, .54, .12, .18), s.R(.72, -.02, .36, .13, .22)]), .015)
    s.use(dark(col, .8), SKIN); s.add("head", Ball(s.hd(.72, .82, .33), (.19 * hr, .17 * hr, .28 * hr)), .012, cut=True); s.add("head", L([s.R(.97, .62, .035, .05), s.R(.97, .50, .07, .04)]), .008, cut=True); s.at_mouth = s.hd(.95, .2)
    for i in range(8): a = -1.15 + 2.3 * i / 7; s.spike(s.hd(.27 + .50 * np.cos(a), .32, .44 * np.sin(a)), -s.up, .055 * hr, .17 * hr, "head", light(col, .3), light(col, .45)); s.spike(s.hd(.25 + .48 * np.cos(a), .08, .42 * np.sin(a)), s.up, .05 * hr, .14 * hr, "jaw", light(col, .3), light(col, .45))


def hollow_king(d):
    s = Lord("hollow_king", d, surf=HORN, flatpaint=True, claws=.7); s.hr *= 1.22; bone, steel, gold = V3(.52, .49, .40), V3(.17, .18, .185), V3(.46, .37, .20); s.c["skin"] = bone; r = s.rng; B = s.tr; tx, ty, tz, ar, lr = s.tx, s.ty, s.tz, s.ar, s.lr; s.use(bone, HORN, 0, 1)
    s.add("hips", L([(tx * .12, s.H - .02, -tz * .35, .10 * tx, .16 * tz, .22 * tz), (tx * .52, s.H + .10 * ty, -tz * .10, .16 * tx, .20 * tz, .34 * tz), (tx * .66, s.H + .02 * ty, tz * .25, .12 * tx, .14 * tz, .20 * tz)]), .03); s.add("hips", L([tuple(s.T + V3(.05, .02, 0)) + (lr * .8,) * 3, (tx * .22, s.H - .14 * ty, tz * .30, .09 * tx, .12 * tz, .12 * tz), (0, s.H - .16 * ty, tz * .38, .08 * tx, .1 * tz, .1 * tz)]), .025)
    for k in range(11): u = -.12 + k * .17; s.add("torso", Ball(B(u, -.52 + .16 * np.sin(u * 2.2)), (.15 * tx, .062 * ty, .20 * tz)), .012); s.add("torso", L([tuple(B(u, -.66)) + (.035 * tx, .05 * tz, .05 * tz), tuple(B(u - .10, -.98)) + (.022 * tx, .04 * tz, .04 * tz)]), .012)      # a spine with its thorns
    for k in range(8):                                                                              # ribs, each its own bow
        u = 1.56 - k * .155; w = .62 + .36 * np.sin(min(k + 1.6, 6) / 6 * 2.2); q = [(-.45, .10, .05), (-.62, .55, .0), (-.10, 1.0, -.10), (.50, .80, -.22), (.84, .30, -.28), (.88, .05, -.20)][:6 if k < 6 else 4]; s.add("torso", Chain([tuple(B(u + dy * (1 + k * .08), f, x * w * tx)) + (tx * (.068 - .004 * k),) for f, x, dy in q]), .010)
    s.add("torso", L([tuple(B(1.52, .92)) + (.12 * tx, .10 * tz, .10 * tz), tuple(B(1.05, .95)) + (.10 * tx, .08 * tz, .08 * tz), tuple(B(.72, .93)) + (.05 * tx, .06 * tz, .06 * tz)]), .02)
    s.add("torso", Chain([tuple(B(1.62, .80, .12 * tx)) + (.07 * tx,), tuple(B(1.72, .50, .55 * tx)) + (.055 * tx,), tuple(B(1.66, .05, 1.0 * tx)) + (.08 * tx,)]), .02); s.add("torso", L([s.r(1.60, -.60, .30, .12, x=.60), s.r(1.25, -.74, .26, .10, x=.50), s.r(.92, -.72, .08, .08, x=.42)]), .02)       # collar bone, shoulder blade
    s.add("torso", L([tuple(B(1.60, -.35)) + (.16 * tx,) * 3, tuple(s.hd(-.15, .25)) + (.17 * tx,) * 3]), .02)
    Z = V3(0, 0, 1)
    def shaft(bn, a, b, R, off=V3(0, 0, 0)): s.add(bn, Chain([tuple(a + off * .6) + (R,), tuple(lerp(a, b, .14) + off) + (R * .62,), tuple(lerp(a, b, .5) + off * 1.15) + (R * .46,), tuple(lerp(a, b, .86) + off) + (R * .60,), tuple(b + off * .6) + (R * .90,)]), .014)
    shaft("arm_*", s.S, s.E, ar * .95); s.add("arm_*", Ball(s.E + s.xh * .5 * ar, (.45 * ar,) * 3), .02); shaft("elbow_*", s.E, s.W_, ar * .62, s.xh * .40 * ar); shaft("elbow_*", s.E, s.W_, ar * .55, -s.xh * .36 * ar - Z * .15 * ar)
    shaft("thigh_*", s.T, s.K, lr * .98); s.add("thigh_*", Ball(s.K + V3(.42 * lr, 0, .1 * lr), (.5 * lr,) * 3), .02); s.add("knee_*", Ball(s.K + Z * .75 * lr, (.42 * lr, .5 * lr, .30 * lr)), .01); shaft("knee_*", s.K, s.A, lr * .82, V3(-.15 * lr, 0, .15 * lr)); shaft("knee_*", s.K, s.A, lr * .45, V3(.55 * lr, 0, -.25 * lr))
    two_hands(s, V3(.17, .15, .13), bone, bone, HORN, .72, 1.3); g = V3(s.A[0], 0, s.A[2]); s.add("foot_*", L([tuple(s.A) + (.7 * lr,) * 3, tuple(g + V3(0, .4 * lr, 1.2 * lr)) + (.8 * lr, .4 * lr, .4 * lr), tuple(g + V3(0, .3 * lr, 2.4 * lr)) + (.7 * lr, .3 * lr, .3 * lr)]), .02, floor=True)
    s.at_mouth = s.hd(.95, .2); s.go(.0098, 11000); P, N = s.P, s.N; s.shade((.17, .19, .15), ss(.6, .12, s.open) * .85); s.shade((.24, .33, .24), ss(.45, .8, np.sin(P[:, 1] * 27 + P[:, 0] * 19) * np.sin(P[:, 2] * 23)) * .45); s.shade((.30, .24, .17), s.isin("hand", "hips") * .4)
    mm = harness(s, steel, gold, True); H_ = s.hd; ringh = lambda u, q, a: H_(np.cos(a) * q - .06, u, np.sin(a) * q * .94)                                   # the great helm: closed round, open on nothing
    trimmed(s, [[ringh(u, q, a) for a in np.linspace(.74, 5.543, 21)] for u, q in ((1.60, .50), (1.46, .78), (1.2, .92), (.6, .97), (.1, .98), (-.22, 1.08))], "head", mm(.3), gold, .045 * s.hr, .05 * s.hr)
    trimmed(s, [[ringh(u - .22 * np.cos(a * 2.2) ** 4 * (u < 1), q + .06 * np.cos(a) ** 12, a) for a in np.linspace(-.95, .95, 13)] for u, q in ((1.60, .52), (1.45, .82), (1.2, .97), (.98, 1.04))], "head", mm(.2), gold, .045 * s.hr, .05 * s.hr)
    for sg in (-1, 1): trimmed(s, [[ringh(u, q, sg * a) for a in np.linspace(a0, 1.0, 7)] for u, q, a0 in ((.52, 1.04, .30), (.25, 1.06, .16), (-.05, 1.08, .12), (-.38, 1.12, .34))], "head", mm(.3), gold, .045 * s.hr, .05 * s.hr)
    s.tube([tuple(H_(1.02, 1.05)) + (.10 * s.hr,), tuple(H_(1.06, .74)) + (.085 * s.hr,), tuple(H_(1.04, .42)) + (.02 * s.hr,)], "head", gold, None, METAL, sides=6, n=6, flat=.5, up=(0, 0, 1))
    for a in np.linspace(.9, 5.38, 13): s.ball(ringh(.12, 1.04, a), .035 * s.hr, "head", gold, METAL, seg=6, rings=4)
    for k in range(4): trimmed(s, [[B(1.72 - k * .085 + .0 * v, np.cos(a) * (.70 + .10 * k + .05 * v), np.sin(a) * tx * (.66 + .11 * k + .05 * v)) - V3(0, .10 * ty * v, 0) for a in np.linspace(0, 6.283, 25)] for v in (0, .5, 1)], "torso", mm(.4), gold if k == 3 else dark(steel, .3), .007, .012, sides=False)                 # a collar of lames
    s.tufts(130, lambda P, N, b: s.isin("arm", "elbow", "hips", "thigh"), .16, .016, (.13, .19, .15), (.24, .31, .25), lift=.05, flow=lambda p, n: (0, -1, 0), kind=SKIN, seg=4, flat=.3); return s


def sun_scorned(d):
    s = Lord("sun_scorned", d, surf=SKIN, flatpaint=True, cracks=.0, claws=.8); s.hr *= 1.22; skin, ash, linen, bronze, gold = V3(.36, .245, .165), V3(.125, .10, .095), V3(.56, .475, .345), V3(.36, .25, .145), V3(.62, .45, .20); s.c["skin"] = skin; r = s.rng; B = s.tr; tx, ty, tz, ar, lr = s.tx, s.ty, s.tz, s.ar, s.lr
    s.trunk(belly=-.02, chest=1.0, waist=.74, neck=.95); s.arms(1.0, forearm=1.12); two_hands(s, V3(.16, .12, .10), skin, ash, SKIN, 1.); s.shanks(1.08, toes=4, claw=(.2, .15, .11), foot=1.05)
    for k in range(3): s.add("arm_*", L([tuple(lerp(s.S, s.E, .15) + V3((k - 1) * .6, .2, .8) * ar) + (.10 * ar,) * 3, tuple(lerp(s.S, s.E, .8) + V3((k - 1) * .4, 0, .85) * ar) + (.09 * ar,) * 3]), .025)
    bare_skull(s, V3(.23, .18, .16)); s.go(.0112, 13000); P, N = s.P, s.N; hr = s.hr
    burn = ss(.06, -.06, P[:, 0] / tx + .16 * np.sin(P[:, 1] * 17) * np.sin(P[:, 2] * 13 + 1) - .02 + .25 * s.isin("knee", "foot")) * ~s.isin("head", "jaw"); s.shade(ash, burn); s.code = np.where(burn > .5, STONE * 16 + 14, s.code); s.shade((.62, .22, .07), burn * ss(.5, .1, s.open) * .5); s.shade(dark(skin, .45), (1 - burn) * ss(.55, .15, s.open) * .8)
    s.shade((.30, .13, .08), ss(.2, .5, burn) * ss(.9, .6, burn) * .9)                                   # a raw edge where the fire stopped
    s.eye(s.hd(.66, .82, -.33), .11 * hr, s.fd, pupil=None, mirror=False)
    def wrap(a, b, ra, rb, n, bone, rz=1., gap=.0, col=linen):                                       # linen bands, no two at the same slant
        a, b = A(a), A(b); d_ = unit(b - a); x = unit(np.cross(d_, V3(0, 0, 1))); z = np.cross(x, d_); ln = np.linalg.norm(b - a)
        for k in range(n):
            if r.random() < gap: continue
            t = (k + .5) / n; sl, ph, w = r.uniform(.10, .26) / n * 2.2, r.uniform(0, 6.28), r.uniform(.60, .80) / n; R_ = ra + (rb - ra) * t; c = dark(col, r.uniform(0, .28))
            s.shell([[a + d_ * ln * (t + sl * np.sin(q + ph) + v * w) + (x * np.cos(q) + z * np.sin(q) * rz) * (R_ * (1.02 + .05 * (k % 2)) + .004 * np.sin(q * 5 + k)) for q in np.linspace(0, 6.283, 19)] for v in (-1, 0, 1)], bone, c, SKIN, edge=dark(c, .25), thick=.007)
    S, E, W, T_, K, A_ = s.S, s.E, s.W_, s.T, s.K, s.A
    wrap(lerp(S, E, .12), lerp(S, E, .98), ar * 1.62, ar * 1.12, 7, "arm_r"); wrap(lerp(W, E, -.05), lerp(E, W, .10), ar * .92, ar * 1.2, 7, "elbow_r"); wrap(W + s.dw * .30 * s.fi, W + s.dw * .85 * s.fi, s.fi * .86, s.fi * .95, 3, "hand_r", .72)
    wrap(lerp(T_, K, .10), lerp(T_, K, 1.), lr * 1.72, lr * 1.18, 6, "thigh_r"); wrap(lerp(K, A_, .05), A_, lr * 1.30, lr * .92, 7, "knee_r"); wrap(V3(A_[0], lr * .5, lr * .5), V3(A_[0], lr * .42, lr * 2.0), lr * 1.12, lr * 1.32, 3, "foot_r", .62)
    wrap(lerp(T_, K, .15) * MIR, lerp(T_, K, 1.) * MIR, lr * 1.66, lr * 1.18, 6, "thigh_l", gap=.45, col=dark(linen, .45)); wrap(lerp(E, W, .5) * MIR, W * MIR, ar * 1.12, ar * .86, 4, "elbow_l", gap=.4, col=dark(linen, .5))
    wrap(B(.0, 0), B(1.25, 0), tx * .86, tx * 1.02, 9, "torso", tz / tx * 1.0); wrap(B(1.58, .1), s.hd(-.05, .15), tx * .46, hr * .62, 4, "torso", gap=.0)
    wrap(s.hd(-.05, 1.10), s.hd(-.12, 1.80), hr * .95, hr * .52, 6, "head", 1.05)
    mm = harness(s, bronze, gold)
    s.tufts(46, lambda P, N, b: (s.isin("arm_r", "elbow_r", "thigh", "knee_r") + s.isin("elbow_l") * .4), .24, .020, dark(linen, .1), dark(linen, .35), lift=.12, flow=lambda p, n: (0, -1, -.2), kind=SKIN, seg=5, flat=.22); return s


def varkhul(d):
    """The last of an order. What is left of the man is coal in his own armour."""
    s = Lord("varkhul", d, surf=STONE, flatpaint=True, cracks=.55, claws=.7); s.hr *= 1.22; coal, black, brass = V3(.115, .095, .09), V3(.105, .10, .108), V3(.36, .25, .15); s.c["skin"] = coal; B = s.tr; tx, ty, tz, ar, lr = s.tx, s.ty, s.tz, s.ar, s.lr
    s.trunk(belly=-.02, chest=1.04, waist=.76, neck=1.15); s.arms(1.10, forearm=1.10); two_hands(s, V3(.09, .08, .08), coal, coal, STONE, 1.05); s.shanks(1.10, toes=3, claw=(.09, .08, .08), foot=1.0)
    s.add("arm_*", Ball(lerp(s.S, s.E, .35) + V3(.35 * ar, 0, .25 * ar), (.85 * ar, 1.3 * ar, .95 * ar)), .03); s.skull(.10, 1.1, 1.05, 1.0, 1.0)
    s.go(.0112, 11000); P, N = s.P, s.N; s.shade((.055, .05, .05), ss(.1, .9, N[:, 1]) * .5); s.shade((.42, .11, .035), ss(.40, .1, s.open) * .5)
    mm = harness(s, black, brass)
    for k in range(3): trimmed(s, [[B(1.70 - k * .10, np.cos(a) * (.62 + .11 * k + .04 * v), np.sin(a) * tx * (.60 + .13 * k + .04 * v)) - V3(0, .12 * ty * v, 0) for a in np.linspace(0, 6.283, 25)] for v in (0, .5, 1)], "torso", mm(.4), brass if k == 2 else dark(black, .3), .007, .012, sides=False)
    for k in range(4):                                                                              # lames over the belly, so the breastplate has something to end on
        y = .86 - .20 * k; trimmed(s, [[B(y - v * .24, np.cos(a) * (1.02 - .06 * k + .05 * v), np.sin(a) * tx * (.98 - .055 * k + .03 * v)) for a in np.linspace(-1.75, 1.75, 17)] for v in (0, .5, 1)], "torso", mm(.5), dark(brass, .25), .006, .012)
    return s


# ---------------------------------------------------------------- Ashmaw
def ashmaw(d):
    s = Quad("ashmaw", d, surf=SCALE, nod=-.06, neck_y=.35, stance=.72, cracks=.45, claws=1.3); hide, plate, bel, horn = V3(.135, .092, .082), V3(.092, .086, .086), V3(.27, .165, .115), V3(.13, .108, .10); s.c.update(skin=hide, belly=bel); r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; hx, hy, hz, sn, R, H = s.hx, s.hy, s.hz, s.sn, s.R, s.H; ember = V3(.36, .205, .125)
    s.trunk(hump=.10, tuck=.30, rump=.94, chest=1.06); s.neckline(1.16, 1.15, 1.15); s.limbs(1.12, low=dark(hide, .35), claw=(.10, .085, .085), paw=1.12); s.use(hide, SCALE, .45)
    s.add("body", L([(bx * .50, y + .60 * by, .52 * bz, .10, .12, .12), (bx * .78, y + .52 * by, .22 * bz, .10, .13, .13), (bx * .60, y + .55 * by, -.15 * bz, .06, .07, .07)]), .06)                                    # the muscle that drives the wings
    for i in range(6): z = (.60 - i * .21) * bz; s.use(mix(hide, bel, .55), SCALE, .25); s.add("body", Chain([(x * bx * .66, y - by * (1.02 - .34 * x * x) + (.10 if i > 3 else 0) * by, z - .03 * x * x, .068 - .024 * x * x) for x in np.linspace(-1, 1, 7)]), .020)              # belly bands
    a0, a1 = V3(0, s.y0 + .10 * by, .62 * bz), s.P0
    for i in range(5): c = lerp(a0, a1, .22 + .17 * i); w = lerp(bx * .55, hx * .92, .2 + .18 * i); s.add("neck", Chain([(x * w * .75, c[1] - w * (.92 - .35 * x * x), c[2] + .03, .040 - .014 * x * x) for x in np.linspace(-1, 1, 7)]), .018)                          # throat rings
    s.use(hide, SCALE, .15); a = .7 * hz
    s.add("head", L([R(-.80 * hz, .0, .80 * hx, .80 * hy, .78 * hy), R(-.15 * hz, .14 * hy, 1.05 * hx, .92 * hy, .78 * hy), R(.40 * hz, .10 * hy, .80 * hx, .72 * hy, .52 * hy), R(a + .35 * sn, -.06 * hy, .58 * hx, .46 * hy, .40 * hy), R(a + .85 * sn, -.08 * hy, .54 * hx, .46 * hy, .36 * hy), R(a + 1.18 * sn, -.18 * hy, .36 * hx, .32 * hy, .26 * hy)]), .022)
    s.add("head", L([R(-.05 * hz, .80 * hy, .12 * hx, .12 * hy, .2 * hy, .68 * hx), R(.35 * hz, .68 * hy, .16 * hx, .15 * hy, .2 * hy, .66 * hx), R(.75 * hz, .36 * hy, .09 * hx, .08 * hy, .12 * hy, .42 * hx)]), .018); s.add("head", L([R(.50 * hz, .52 * hy, .13 * hx, .10 * hy, .2 * hy), R(a + 1.0 * sn, .34 * hy, .14 * hx, .10 * hy, .2 * hy)]), .015)     # brow, the ridge of the nose
    s.add("head", Ball(H(-.05 * hz, -.25 * hy, .72 * hx), (.34 * hx, .46 * hy, .44 * hz), s.ang), .03); s.add("head", Ball(H(a + 1.0 * sn, .16 * hy, .26 * hx), (.16 * hx, .15 * hy, .17 * hx), s.ang), .012)
    s.add("jaw", L([R(-.20 * hz, -.66 * hy, .72 * hx, .30 * hy, .30 * hy), R(.35 * hz, -.78 * hy, .58 * hx, .20 * hy, .24 * hy), R(a + .55 * sn, -.72 * hy, .42 * hx, .16 * hy, .20 * hy), R(a + 1.05 * sn, -.66 * hy, .34 * hx, .16 * hy, .20 * hy)]), .015); s.mouth(.0, a + 1.6 * sn, -.48 * hy, 1.4 * hx, .022, .05 * hy)
    s.use(dark(ember, .5), SKIN, .9); s.add("head", Ball(H(a + 1.10 * sn, .18 * hy, .30 * hx), (.07 * hx, .08 * hy, .09 * hx)), .006, cut=True); s.use(hide, SCALE)
    s.eye_at(.30 * hz, .42 * hy, .70 * hx, .15 * hx, (.80, .22, .56), 1.2); s.fangs(a + 1.02 * sn, -.40 * hy, -.56 * hy, .36 * hx, .34 * hy, 9, 1.15, .1 * hz); s.tongue(.1 * hz, a + .95 * sn, -.54 * hy, .22 * hx); s.at_mouth = H(a + sn, -.4 * hy)
    span = bz * 2.4; w0 = V3(bx * .65, y + by * .75, bz * .3); el = w0 + V3(span * .5, .05, span * .08); s.meta["bend"] = {}             # the wings are built in the game; these are their joints
    for sd, sg in (("l", -1), ("r", 1)): m = V3(sg, 1, 1); s.pivot("wing_" + sd, "body", w0 * m); s.pivot("wing_%s_tip" % sd, "wing_" + sd, el * m); s.meta["bend"]["wing_" + sd] = [.15, 0, sg * .5]; s.meta["bend"]["wing_%s_tip" % sd] = [0, sg * .2, -sg * .25]
    s.tail(4, bx * .52, .22, .20); s.go(.0135, 19000); P, N = s.P, s.N; s.shade(plate, ss(.15, .8, N[:, 1]) * .75 * (s.code // 16 == SCALE)); s.shade((.75, .30, .08), ss(.42, .1, s.open) * s.isin("body", "neck") * ss(.1, -.5, N[:, 1]) * .6); s.shade(dark(hide, .55), ss(.4, .1, s.open) * .5 * (N[:, 1] > -.1))
    def crown(t, u, x, d0, ln, w, up_, n=16): o = H(t * hz, u * hy, x * hx); d0 = unit(d0); s.tube([tuple(o - d0 * w) + (w,), tuple(o + d0 * ln * .35) + (w * .82,), tuple(o + d0 * ln * .72 + V3(0, up_ * .35, 0)) + (w * .50,), tuple(o + d0 * ln + V3(0, up_, 0)) + (.002,)], "head", dark(horn, .25), light(ember, .1), sides=9, n=n, ridge=.10, mirror=True)
    crown(-.35, .68, .52, (.38, .55, -1), .74, .062, .20, 20); crown(-.35, .30, .84, (.72, .18, -1), .50, .050, .16); crown(-.25, -.12, .90, (.85, -.10, -.9), .34, .036, .08); crown(-.05, -.50, .82, (.8, -.45, -.8), .24, .028, .04)
    for k in range(5): s.spike(H((.62 - .24 * k) * hz, -.92 * hy, (.36 + .05 * k) * hx), (.45, -1, -.7), .022, .10 + .012 * k, "jaw", horn, ember, mirror=True)
    s.spike(H(a + .85 * sn, .34 * hy), s.up - s.fd * .3, .036, .15, "head", horn, ember); s.spike(H(a + .45 * sn, .38 * hy), s.up - s.fd * .4, .028, .10, "head", horn, ember)
    def scute(p, n, f, ln, w, bone, c):                                                              # an overlapping plate, keeled and burnt at the tip
        n = unit(n); f = unit(f - n * (f @ n)); x = np.cross(n, f); G = [[p + f * ln * (v - .25) * (1 - .30 * abs(u) ** 2 * v) + x * u * w * (1 - .45 * v * v) + n * (-.012 + (.024 + .30 * w * (1 - u * u)) * ss(0, .45, v) + .08 * ln * v) for u in np.linspace(-1, 1, 5)] for v in np.linspace(0, 1, 5)]; C = np.clip([mix(c * (.75 + .4 * v), ember, ss(.72, 1.05, v) * .55) for v in np.linspace(0, 1, 5) for u in range(5)], 0, 1); s.shell(G, bone, c, CHITIN, thick=.012, C=C)
    for part, n_, w in (("neck", 60, lambda P, N: (N[:, 1] > .05)), ("body", 90, lambda P, N: (N[:, 1] > .25)), ("tail", 110, lambda P, N: (N[:, 1] > -.05))):
        idx = np.where(s.isin(part) * w(P, N))[0]; idx = r.permutation(idx); got = []; dm = {"neck": .105, "body": .125, "tail": .085}[part]
        for i in idx:
            if len(got) >= n_: break
            if got and np.min(np.linalg.norm(A(got) - P[i], axis=1)) < dm: continue
            got.append(P[i]); q = 1. if part != "tail" else ss(-bz * 1.0 - s.tl, -bz, P[i][2]) * .6 + .4; scute(P[i], N[i], V3(0, -.05, -1) + V3(P[i][0], 0, 0) * .3, dm * 1.75 * q, dm * .78 * q, s.dom[i], plate * r.uniform(.8, 1.3))
    m = np.where(s.isin("body", "neck") & (np.abs(P[:, 0]) < .03) & (N[:, 1] > .4))[0]
    for k, z in enumerate(np.linspace(s.P0[2] - .12, -bz * .92, 15)):                               # slag chimneys down the spine
        i = m[np.argmin(np.abs(P[m, 2] - z))]; l = by * (.42 + .50 * np.sin((k + 1.5) * .21)) * (1.12 if k % 2 == 0 else .72); s.spike(P[i] - V3(0, .02, 0), (0, 1, -.55), l * .17, l, s.dom[i], dark(plate, .1), ember, bend=(0, 0, -l * .35), kind=STONE, sides=6, n=7)
        if k % 2: s.spike(P[i] + V3(bx * .30, -.05 * by, 0), (.55, 1, -.7), l * .13, l * .6, s.dom[i], dark(plate, .1), ember, bend=(0, 0, -l * .2), kind=STONE, sides=5, mirror=True)
    for i in range(s.tn):
        for j in range(3): t = i + j / 3; p = s.T[i] * (1 - j / 3) + s.T[i + 1] * j / 3; l = .20 * (1 - t / 5.2); s.spike(p + V3(0, bx * .50 * (1 - t / 5.1), 0), (0, 1, -.9), l * .20, l, "tail%d" % i, dark(plate, .1), ember, bend=(0, 0, -l * .3), kind=STONE, sides=5)
    e = s.T[-1]; dt = unit(s.T[-1] - s.T[-2])
    for k in range(8): an = 6.283 * k / 8; u = V3(np.cos(an), np.sin(an), 0); s.spike(e - dt * .10 + u * .03, u + dt * (.5 + .5 * (k % 2)), .034, .20 + .08 * (k % 2), "tail%d" % (s.tn - 1), dark(plate, .1), ember, bend=tuple(dt * .06), kind=STONE, sides=6)
    # what is left of the queen's harness of Caer Vel: straps burnt into the scales, a neck of gilded lames, the bridle he bit through
    lea, gilt = V3(.185, .108, .068), V3(.47, .345, .165); studs = lambda L_, bone, every=3, k=.013: [s.ball(q, k, bone, gilt, METAL, seg=6, rings=4) for q in L_[::every]]
    for z, tilt, w in ((.12 * bz, .14, .075), (-.22 * bz, -.10, .060)): L_ = girth(s, ("body",), (0, y, z), (0, tilt, 1), w, lea, "body", lift=.030); studs(L_, "body")
    L_ = girth(s, ("body",), (0, y, .60 * bz), (0, .75, 1), .085, lea, "body", lift=.022, a0=1.35, a1=4.93, nk=26); studs(L_, "body", 2)                                                              # across the chest, with the queen's device
    m0 = L_[len(L_) // 2]; s.ball(m0 + V3(0, 0, .015), (.085, .10, .030), "body", gilt, METAL, seg=16, rings=8); s.tube([tuple(m0 + V3(np.cos(a) * .09, np.sin(a) * .105, .018)) + (.010,) for a in np.linspace(0, 6.283, 17)], "body", light(gilt, .25), None, METAL, sides=5, n=33)
    for k in range(5): a = 1.571 + (k - 2) * .50; s.spike(m0 + V3(np.cos(a) * .015, -.028 + np.sin(a) * .02, .044), (np.cos(a), np.sin(a), .0), .013, .070 - .010 * abs(k - 2), "body", light(gilt, .2), kind=METAL, sides=4, n=3)
    for i in range(6):                                                                              # the crinet: lapped lames down the back of the neck, the last ones run in the heat
        c = lerp(a0, a1, .18 + .135 * i); dn = unit(a1 - a0); wd = .105 * (1 - .05 * i); melt = max(0, 3 - i) / 3.
        near = s.P[s.isin("neck", "head") & (np.abs((s.P - c) @ dn) < .05) & (np.abs(s.P[:, 0]) < .05)]; up_ = np.percentile((near - c)[:, 1], 97) if len(near) else hy
        G = [[c + dn * (.075 - .150 * v) + V3(np.sin(q) * hx * (1.22 + .10 * v - .06 * i), np.cos(q) * (up_ + .030 + .035 * v) - (.05 * melt * r.random() * (v == 1)), 0) for q in np.linspace(-1.25, 1.25, 13)] for v in (0, .35, .7, 1)]
        s.shell(G, "neck", mix(dark(gilt, .55), gilt, .25 + .10 * i), METAL, edge=gilt, thick=.012)
    zs = .06 * bz; ty_ = y + by * .92                                                               # the saddle: only the bows and a tongue of leather
    for z, h_, w in ((zs + .26, .30, .20), (zs - .20, .36, .23)): s.tube([tuple(V3(x * w, ty_ - .10 + h_ * (1 - abs(x) ** 2.2), z - .05 * (1 - abs(x)) * (1 if z < zs else -1))) + (.026 + .012 * (1 - abs(x)),) for x in np.linspace(-1.05, 1.05, 9)], "body", dark(lea, .3), None, BARK, sides=7, n=21, flat=1.5, up=(0, 0, 1)); s.tube([tuple(V3(x * w, ty_ - .07 + h_ * (1 - abs(x) ** 2.2), z - .05 * (1 - abs(x)) * (1 if z < zs else -1))) + (.013,) for x in np.linspace(-.85, .85, 9)], "body", gilt, None, METAL, sides=5, n=17)
    s.shell([[(x * .19, ty_ + .035 - .30 * x * x * .5 + .10 * abs(v - .5) ** 1.5, zs + .24 - .44 * v) for x in np.linspace(-1, 1, 9)] for v in np.linspace(0, 1, 6)], "body", lea, SKIN, edge=dark(lea, .4), thick=.02)
    for sg in (-1, 1):
        for z, ln, c in ((zs + .16, .46, (.20, .045, .045)), (zs - .02, .62, (.17, .040, .042)), (zs - .22, .38, (.20, .05, .045))): s.rag(V3(sg * bx * .93, y + .42 * by, z), (0, 0, 1), (sg * .10, -1, 0), .19, ln, "body", c, (.04, .03, .03), torn=.95, nk=9, nr=8, curl=.03)       # her trapper, burnt to strips
    for t_, w in ((.88 * hz, .040), (.02 * hz, .046)): L_ = girth(s, ("head",) if t_ > .5 * hz else ("head", "jaw"), H(t_, -.12 * hy), s.fd + s.up * (.0 if t_ > .5 * hz else .25), w, lea, "head", lift=.012, nk=30, a0=-2.0, a1=2.0); studs(L_, "head", 4, .009)
    rg = H(.88 * hz, -.42 * hy, .72 * hx); s.tube([tuple(rg + V3(.012, np.sin(a) * .045, np.cos(a) * .045)) + (.009,) for a in np.linspace(0, 6.283, 13)], "head", gilt, None, METAL, sides=5, n=21, mirror=True)
    chain(s, [rg + V3(.01, -.04, 0), rg + V3(.05, -.20, -.04), rg + V3(.04, -.38, -.02), rg + V3(.05, -.52, .01)], "head", (.16, .14, .13), .022, .006); chain(s, [(rg + V3(.01, -.04, 0)) * MIR, (rg + V3(.03, -.16, -.03)) * MIR], "head", (.16, .14, .13), .022, .006)
    s.ball(e, .055, "tail%d" % (s.tn - 1), (1, 1, 1), surf="glow"); return s


RECIPES = {f.__name__: f for f in (old_gnasher, bog_mother, sandmaw, kharzul, hrimgar, rootwarden, hollow_king, sun_scorned, varkhul, ashmaw, rimecoil, glasswarden)}
