"""The two that keep the fallen moon shut (scripts/beyond/places/moonfall.gd).

    orrun   huge and slow: dark flesh that grew its own hide out of pieces of the shell
    vael    thin and fast: a needle on four stilts, its arms two slivers of the same shell
"""
from beast import *
from beasts_quad import Quad
from beasts_bug import Bug

L = Loft
lerp = lambda a, b, t: a * (1 - t) + b * t


def frame(n):
    n = unit(n); x = unit(np.cross([0, 1, 0], n)) if abs(n[1]) < .95 else V3(1, 0, 0); return x, np.cross(n, x), n


def shard(s, c, n, R, bone, bulge=.30, thick=.05, mirror=False, squash=1., pits=5, tint=0., rings=9, sides=34, spin=None, col=None):
    """A broken piece of the moon's shell: a curved plate with craters, a raw edge, pale on top and smooth and dark beneath."""
    r = s.rng; x, y, n = frame(n); a0 = r.uniform(0, 6.28) if spin is None else spin; col = s.c["shell"] if col is None else col
    k = int(r.integers(5, 8)); cut = np.sort(r.uniform(-.25, .25, k) + np.arange(k) * 6.283 / k); far = r.uniform(.82, 1.06, k)      # straight breaks: a polygon, not a disc
    th = np.linspace(0, 6.2832, sides + 1); edge = np.full(sides + 1, 9.)
    for q, f in zip(cut, far): d = np.cos(th - q); edge = np.minimum(edge, np.where(d > .05, f * .80 / np.maximum(d, .05), 9.))
    edge = np.minimum(edge, 1.25) * (1 + .03 * np.sin(th * 9 + a0) + r.normal(0, .016, sides + 1)); edge[-1] = edge[0]
    pit = [(r.uniform(.05, .8), r.uniform(0, 6.28), r.uniform(.10, .30)) for _ in range(pits)]; G, C = [], []
    for u in np.linspace(0, 1, rings):
        row = []
        for j, t in enumerate(th):
            w = u * edge[j]; X, Y = np.cos(t) * w, np.sin(t) * w * squash; h = bulge * (1 - w * w); cr = 0.
            for p, q, e in pit:
                d = np.hypot(X - np.cos(q) * p, Y - np.sin(q) * p * squash) / e; h += e * .22 * (-np.clip(1 - d * d, 0, 1) + .55 * np.exp(-((d - 1.05) * 4.5) ** 2)); cr = max(cr, float(np.clip(1.15 - d, 0, 1)))
            g = .035 * np.sin(X * 9 + Y * 5 + a0) * np.sin(Y * 11 - X * 3); row.append(A(c) + (x * (np.cos(a0) * X - np.sin(a0) * Y) + y * (np.sin(a0) * X + np.cos(a0) * Y)) * R + n * (h + g * .5) * R)
            C.append(np.clip(A(col) * (1 - .42 * cr + g * 2.2 - tint) * r.uniform(.95, 1.04) + (.07 if u > .99 else 0), 0, 1))
        G.append(row)
    G = A(G); K = sides + 1; P = G.reshape(-1, 3); I = np.array([t for i in range(rings - 1) for j in range(K - 1) for t in ([i * K + j, i * K + j + K, i * K + j + 1], [i * K + j + 1, i * K + j + K, i * K + j + K + 1])])
    def skin(Q, out):
        fn = np.cross(Q[I[:, 1]] - Q[I[:, 0]], Q[I[:, 2]] - Q[I[:, 0]]); N = np.zeros_like(Q)
        for j in range(3): np.add.at(N, I[:, j], fn)
        N[:K] = N[:K].sum(0); N[::K] += N[K - 1::K]; N[K - 1::K] = N[::K]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
        return (N, I) if (N @ out).sum() > 0 else (-N, I[:, ::-1])
    N, J = skin(P, n); s.mesh(P, N, J, bone, col, STONE, cols=A(C), mirror=mirror); low = P - n * thick; N, J = skin(low, -n); s.mesh(low, N, J, bone, col, STONE, cols=A(C) * .35, mirror=mirror)
    e, f = P[-K:], low[-K:]; W, Nw, Iw, Cw = [], [], [], []      # the broken edge, facet by facet
    for j in range(K - 1):
        q = [e[j], e[j + 1], f[j + 1], f[j]]; m = unit(np.cross(q[1] - q[0], q[3] - q[0]) + 1e-9); m = m if m @ (e[j] - A(c)) > 0 else -m; b = len(W); W += q; Nw += [m] * 4; v = r.uniform(.55, .95); Cw += [A(col) * v] * 2 + [A(col) * v * .5] * 2
        t = [[b, b + 1, b + 2], [b, b + 2, b + 3]]; Iw += t if np.cross(q[1] - q[0], q[2] - q[0]) @ m > 0 else [i[::-1] for i in t]
    s.mesh(W, Nw, Iw, bone, col, STONE, cols=np.clip(A(Cw), 0, 1), mirror=mirror)


def orrun(d):
    """It leans on its fists like a wall leaning on a hill. The face is a plate too; it has forgotten what was under it."""
    s = Quad("orrun", d, nod=-.30, stance=1.02, neck_y=.34, neck_up=.16, neck_out=1.35, surf=SKIN, limb=1.1, claws=.8); r = s.rng; bx, by, bz, y = s.bx, s.by, s.bz, s.y0; c, k, sh, g = s.c["skin"], s.c["detail"], s.c["shell"], s.c["glow"]; hx, hy, hz, H, R = s.hx, s.hy, s.hz, s.H, s.R; F, K_ = s.F, s.K      # kept: go() puts its faces in s.F
    s.use(c, SKIN, .0, 0); s.trunk(hump=.85, tuck=.34, rump=.50, chest=1.12)
    s.add("body", L([(bx * .30, y + 1.10 * by, .50 * bz, .11, .12, .13), (bx * .80, y + .70 * by, .60 * bz, .14, .17, .17), (bx * 1.02, y + .15 * by, .62 * bz, .12, .17, .15)]), .06)      # shoulders like boulders
    for w, q0, q1 in ((.05, (.10, 1.25, .30), (.85, .55, .15)), (.045, (.12, .95, -.05), (.92, .25, -.12)), (.05, (.15, -.55, .72), (.85, -.15, .74)), (.05, (.12, -.72, .50), (.80, -.35, .55))):      # the great muscles that carry them
        s.add("body", L([(q0[0] * bx, y + q0[1] * by, q0[2] * bz) + (w * .8,) * 3, (lerp(q0[0], q1[0], .5) * bx * 1.12, y + lerp(q0[1], q1[1], .5) * by, lerp(q0[2], q1[2], .5) * bz) + (w * 1.35,) * 3, (q1[0] * bx, y + q1[1] * by, q1[2] * bz) + (w,) * 3]), .03)
    for i in range(5): z = (.34 - i * .25) * bz; s.add("body", L([(bx * .46, y + .66 * by, z + .05, .03, .045, .04), (bx * .95, y + .02 * by, z, .034, .05, .045), (bx * .62, y - .68 * by, z - .05, .03, .04, .04)]), .05)      # ribs
    s.neckline(1.5, 1.45, 1.35); s.limbs(1.30, low=dark(c, .2), toes=4, claw=dark(sh, .25), paw=1.25)
    for j in range(7):                                                                                                 # cords down the throat
        t = j / 6 - .5; s.add("neck", L([(t * bx * .9, y - .35 * by, .78 * bz, .022, .03, .03), tuple(H(-.30 * hz, -.80 * hy, t * hx * 1.1)) + (.018, .026, .026)]), .025, mirror=False)
    s.use(c); s.add("head", L([R(-.9 * hz, 0, .86 * hx, .86 * hy, .80 * hy), R(-.2 * hz, .06 * hy, 1.0 * hx, .92 * hy, .80 * hy), R(.45 * hz, -.06 * hy, .86 * hx, .66 * hy, .66 * hy), R(.95 * hz, -.22 * hy, .60 * hx, .46 * hy, .44 * hy)]), .04)
    s.add("jaw", L([R(-.25 * hz, -.72 * hy, .84 * hx, .30 * hy, .34 * hy), R(.45 * hz, -.92 * hy, .74 * hx, .24 * hy, .30 * hy), R(1.02 * hz, -.90 * hy, .46 * hx, .18 * hy, .24 * hy)]), .03); s.mouth(.0, 1.2 * hz, -.62 * hy, 1.3 * hx, .010)
    s.at_mouth = H(hz * 1.1, -.5 * hy); s.tail(5, s.lr * 1.05, .50, .55); T = [A(t) for t in s.T]; s.go(.0135, 15000); s.even(.10); P, N = s.P, s.N
    flesh = s.code // 16 == SKIN; s.shade(dark(c, .45), flesh * (1 - s.open) * 1.2); s.mottle(k, 6., .52, .70, .6, flesh * 1.); s.shade(light(c, .07), flesh * ss(.66, .9, np.sin(P[:, 1] * 60 + s.noise(7.) * 9)) * .35)
    vein = np.exp(-((np.abs(np.sin(s.noise(2.6, 3) * 22))) / .10) ** 2); s.shade(g, flesh * vein * s.isin("body", "neck", "fl_u", "fr_u") * .55)                   # the same cold light that is in the seal
    # the hide of shell: big pieces over the back, overlapping from the rump forward
    top = lambda u, v: V3(np.sin(u) * bx * 1.18, y + np.cos(u) * by * 1.10 + .72 * by * np.exp(-((v - .55) / .55) ** 2), v * bz)
    def on(u, v): p = top(u, v); e = .04; n = unit(np.cross(top(u, v + e) - p, top(u + e, v) - p)); return p, n if n @ (p - V3(0, y, v * bz)) > 0 else -n
    small = dict(rings=5, sides=20)
    for i, v in enumerate((-1.0, -.66, -.30, .08, .44, .76)):                                             # laid like slates, tail to neck
        big = (.25, .32, .36, .38, .37, .28)[i]; us = (0, .86, 1.62) if i % 2 else (.43, 1.24, 1.95)
        for u in us:
            if u > 1.0 and v > .3: continue                                                                      # the shoulders have their own
            for side in ((1, -1) if u else (1,)):
                w = big * (1.12 - .22 * u) * r.uniform(.90, 1.12); p, n = on(u * side + r.normal() * .05, v + r.normal() * .03); n = unit(n + V3(0, .02, -.34)); shard(s, p + n * (.034 + .010 * i), n, w, "body", bulge=.24, thick=.05, squash=r.uniform(.72, .84), spin=(0 if side > 0 else 3.14) + r.normal() * .12, pits=int(r.integers(2, 6)), tint=r.uniform(0, .18), **small)
    for v, Rr, lean in ((-.78, .13, .3), (-.46, .18, -.25), (-.10, .24, .2), (.24, .27, -.15), (.56, .20, .25)):                # pieces that stand on end along the spine, as they came down
        p, n = on(0, v); shard(s, p + V3(lean * .08, Rr * .62, -Rr * .2), V3(1, lean, .15), Rr, "body", bulge=.22, thick=.055, squash=.62, spin=1.15, pits=3, tint=r.uniform(0, .1))
    for i in range(5):                                                                                                # the tail is a mace
        m = lerp(T[i], T[i + 1], .5); d_ = unit(T[i + 1] - T[i]); up = unit(np.cross(d_, V3(1, 0, 0))); up = up if up[1] > 0 else -up; q = s.lr * (1.05 - .11 * i)
        for X in (-1, 0, 1): n = unit(up + V3(X * 1.3, 0, 0) - d_ * -.25); shard(s, m + n * (q + .012), n, .130 - .010 * i, "tail%d" % i, bulge=.55, thick=.035, pits=2, tint=r.uniform(0, .15), **small)
    shard(s, T[5] + unit(T[5] - T[4]) * .125, unit(T[5] - T[4]), .11, "tail4", bulge=.6, pits=2, **small)
    for a_ in np.arange(7) * .898: n = unit(unit(T[5] - T[4]) * .55 + V3(np.cos(a_), np.sin(a_), 0)); shard(s, T[5] + n * .085, n, .105, "tail4", bulge=.7, thick=.04, pits=2, tint=r.uniform(0, .2), **small); s.spike(T[5] + n * .10, n, .045, r.uniform(.16, .24), "tail4", dark(sh, .2), light(sh, .25), sides=4, n=4, kind=STONE)
    for o, h_, R_ in (((.35, .1, -1), -.10, .25), ((.85, .0, -.62), -.18, .25), ((1, .25, .0), .16, .33)):      # over the haunches
        o = unit(V3(*o)); hc = V3(s.x * .72, y + .12 * by, -.58 * bz); shard(s, hc + o * V3(.215, .2, .245) + V3(0, h_ * by, 0), o + V3(0, .22, 0), R_, "body", bulge=.36, thick=.042, mirror=True, pits=4, tint=r.uniform(0, .16), **small)
    lr = s.lr * 1.30
    for J, t, big in ((F, "f", 1.), (K_, "h", .74)):                                                                       # shoulder, elbow, fist
        a, b, e = A(J[0]), A(J[1]), A(J[2]); out = unit(V3(1, .30, .20)); w = lr * (1.35 if t == "f" else 1.5)
        for f, o, R_ in ((.66, (1., -.10, .20), .22), (.34, (1., .0, .10), .27), (.02, (1., .45, .20), .33)):      # one over the other, the largest on top
            o = unit(V3(*o)); shard(s, lerp(a, b, f) + o * (w + .012 + (.05 if f < .1 else 0)), o + V3(0, .25, 0), R_ * big * 1.05, t + "*_u" if t == "f" or f > .1 else "body", bulge=.42, thick=.045, mirror=True, pits=6 if f < .1 else 3, rings=8 if f < .1 else 5, sides=36 if f < .1 else 20, tint=0 if f < .1 else r.uniform(.04, .18))
        o = unit(V3(.8, -.05, .75 if t == "f" else .9)); shard(s, lerp(a, b, .90) + o * (lr * 1.10), o, .145 * big, t + "*_u", bulge=.65, mirror=True, pits=3, tint=.06, **small)
        for f, o, R_ in ((.82, (.35, .25, .95), .19), (.54, (.45, .25, .95), .23), (.24, (.45, .25, 1.0), .26)):
            o = unit(V3(*o)); shard(s, lerp(b, e, f) + o * (lr * 1.02), o + V3(0, .2, 0), R_ * big, t + "*_l", bulge=.5, mirror=True, pits=3, tint=r.uniform(0, .14), **small)
    # the face: one plate with a split down it, and light behind
    f = unit(s.fd + s.up * .35)
    fc = H(1.00 * hz, .66 * hy); shard(s, fc, f, .315, "head", bulge=.26, thick=.06, pits=3, squash=1.0, spin=.3, sides=44, rings=12)
    fx, fy, fn = frame(f)
    for sg in (1, -1):                                                                                                # four holes worn through it, and what looks out of them
        for X, Y, e in ((.118, -.045, .062), (.205, .045, .030)):
            q = fc + fx * X * sg + fy * Y + fn * (.315 * .26 * (1 - (X * X + Y * Y) / .096)); s.ball(q - fn * .006, (e * 1.35, e * .85, e * .55), "head", (.02, .02, .03), surf=CHITIN, seg=12, rings=6); s.ball(q + fn * .010, (e * .62, e * .36, e * .40), "head", (1, 1, 1), surf="eye", seg=10, rings=6)
        q = fc + fx * .115 * sg + fy * .055 + fn * .085; shard(s, q, fn + fy * .9, .125, "head", bulge=.5, thick=.05, squash=.42, spin=-.35 * sg, pits=0, **small)      # a brow of shell over each pair
    for sg in (1, -1):
        for j, (t, u, l) in enumerate(((.1, .55, .34), (-.25, .8, .42), (-.6, .7, .30))): s.spike(H(t * hz, u * hy, (.62 + .1 * j) * hx * sg), unit(s.up * .7 - s.fd * .8 + V3(sg * (.55 + .2 * j), 0, 0)), .055 - .006 * j, l, "head", dark(sh, .2), light(sh, .2), bend=(0, .06, 0), sides=5, n=7, kind=STONE)
    for j in range(5): x = (j - 2) * .30 * hx; s.spike(H(1.02 * hz, -.84 * hy, x), unit(s.up + V3(x, 0, 0) * 1.2), .036, .19 - .025 * abs(j - 2), "jaw", dark(sh, .1), light(sh, .3), sides=4, n=4, kind=STONE)
    shard(s, H(.70 * hz, -1.16 * hy), unit(s.fd * .9 - s.up * .8), .20, "jaw", bulge=.5, thick=.05, squash=.72, spin=0, pits=2, **small)      # a chin of it too
    for sg in (1, -1): s.spike(H(.95 * hz, -.95 * hy, .55 * hx * sg), unit(s.up * .8 + s.fd * .7 + V3(.35 * sg, 0, 0)), .045, .30, "jaw", dark(sh, .15), light(sh, .25), bend=(0, .05, 0), sides=5, n=6, kind=STONE)      # tusks
    return s


def vael(d):
    """Nothing on it is wider than a hand. It stands quite still, and then it is behind you."""
    s = Bug("vael", d); th, O = s.th, s.O; c, k, sh, g = s.c["skin"], s.c["detail"], s.c["shell"], s.c["glow"]; r = s.rng; q = lambda p, w, u=None: tuple(p) + (w, u or w, u or w); s.fine = ("head",)
    s.use(c, CHITIN); N0 = O + [0, .86, .34]; h = O + [0, .98, .46]
    s.add("body", L([q(O + [0, -.05, -.24], .085, .11), q(O + [0, .02, .0], .145, .145), q(O + [0, .24, .12], .100, .10), q(O + [0, .52, .20], .190, .155), q(O + [0, .72, .27], .125, .11), q(N0, .050)]), .03)
    for j in range(9): t = j / 8; p = O + V3(0, .10 + .58 * t, .10 + .14 * t); w = .125 * (1 + .50 * np.sin(t * 3.1)); s.add("body", L([q(p + [.01, .0, -.115], .013), q(p + [w, .01, -.01], .015), q(p + [w * .55, -.02, .135], .012)]), .012)      # every rib shows
    for j in range(9): t = j / 8; p = O + V3(0, .02 + .78 * t, -.02 + .28 * t); s.spike(p - V3(0, 0, .07), V3(0, .5, -1), .022, .08 + .13 * np.sin(t * 3.1), "body", dark(sh, .2), light(sh, .2), sides=4, n=4, kind=STONE)
    s.pivot("head", "body", N0); s.use(c); s.add("head", L([q(N0, .038), q(lerp(N0, h, .6), .040), q(h + [0, .01, -.04], .055, .065), q(h + [0, -.02, .06], .050, .05)]), .02)
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("fang_" + sd, "head", h + [sg * .02, -.09, .08])
    s.at_mouth = h + [0, -.12, .12]
    # the face: a long sliver like a new moon, points up and down, a slit of light where it is thinnest
    G, C = [], []
    for u in np.linspace(-1, 1, 23):
        w = .165 * (1 - abs(u) ** 1.9) + .004; y_ = .60 * u + .08; z = .15 - .17 * u * u; G.append([h + V3(np.sin(a) * w, y_, z + (np.cos(a) - 1) * w * .9 + .018 * max(0, 1 - abs(a) / .35)) for a in np.linspace(-1.5, 1.5, 11)]); C += [A(sh) * (1 - .25 * max(0, np.sin(u * 17 + a * 5)) * r.uniform(.3, 1)) * (.45 if abs(a) < .14 and -.5 < u < .62 else 1.) for a in np.linspace(-1.5, 1.5, 11)]
    G = A(G); s.shell(G, "head", sh, STONE, thick=.014, C=np.clip(A(C), 0, 1), out=(0, 0, 1))
    for sg in (1, -1): s.tube([tuple(h + [sg * .040, .30, .135]) + (.004,), tuple(h + [sg * .072, .11, .158]) + (.019,), tuple(h + [sg * .050, -.10, .156]) + (.004,)], "head", (1, 1, 1), None, 0, sides=6, n=8, surf="eye")
    for j in range(3):
        for sg in (1, -1): s.spike(h + [sg * .02, .02 + .03 * j, -.02], V3(sg * (.75 - .15 * j), .8 + .3 * j, -.8), .030, .52 + .15 * j, "head", dark(sh, .25), light(sh, .25), bend=(0, .10, 0), sides=4, n=7, kind=STONE)
    # a ring of slivers that stands behind it and touches nothing much: what was the crown of something bigger
    X, Y, Z = s.ab; p = O + [0, .02, -.22]; s.pivot("abdomen", "body", p)
    for j in range(8): t = j / 7; b = p + [0, .55 * t * t + .05 * np.sin(t * 5), -.95 * t]; w = X * (.62 - .36 * t); s.use(mix(c, k, .35 * (j % 2))); s.add("abdomen", L([q(b + [0, -.05 * t, .07], w * .8), q(b, w), q(b + [0, .07 * t, -.10], w * .62)]), .008)
    b = p + [0, .51, -.90]; s.spike(b, V3(0, .55, -.6), .050, .56, "abdomen", dark(sh, .1), light(sh, .3), bend=(0, .22, .10), sides=5, n=9, kind=STONE)
    for j in range(5): t = .12 + .17 * j; b = p + [0, .55 * t * t + .05 * np.sin(t * 5) + X * .5, -.95 * t]; shard(s, b, V3(0, 1, -.25), X * (1.02 - .55 * t), "abdomen", bulge=.55, thick=.02, pits=2, sides=18, rings=5)
    shard(s, O + [0, .50, .375], V3(0, .12, 1), .185, "body", bulge=.55, thick=.03, squash=.72, spin=1.57, pits=3, rings=7, sides=26); shard(s, O + [0, .20, .245], V3(0, -.05, 1), .120, "body", bulge=.5, thick=.025, squash=.8, spin=1.57, pits=2, rings=5, sides=20)      # a breastplate, so there is a middle to it
    # arms: thin to the elbow, and then a sickle of shell as long as the rest of it
    a = O + [.11, .60, .20]; el = a + [.26, -.10, -.10]; w = el + [.10, -.18, .42]; tip = w + [-.10, -.34, .98]
    for sd, sg in (("l", -1), ("r", 1)): M = V3(sg, 1, 1); s.pivot("claw_" + sd, "body", a * M); s.pivot("finger_" + sd, "claw_" + sd, el * M); s.pivot("pincer_" + sd, "finger_" + sd, w * M)
    s.use(c); s.add("claw_*", L([q(a, .058), q(lerp(a, el, .5), .044, .050), q(el, .032)]), .012); s.use(k); s.add("claw_*", Ball(el, (.042,) * 3), .01); s.use(c); s.add("finger_*", L([q(el, .034), q(lerp(el, w, .35), .046, .050), q(w, .028)]), .01); s.use(k); s.add("pincer_*", Ball(w, (.040,) * 3), .01)
    shard(s, a + V3(.06, .07, 0), V3(.9, .8, -.1), .115, "claw_*", bulge=.5, thick=.02, mirror=True, pits=3, sides=24, rings=7); shard(s, lerp(el, w, .4) + V3(.045, .02, 0), V3(1, .35, .1), .085, "finger_*", bulge=.5, thick=.016, mirror=True, pits=2, sides=18, rings=5, squash=1.)
    D = tip - w; sd_ = unit(np.cross(D, V3(0, 1, 0))); bk = unit(np.cross(sd_, D)); bk = bk if bk[1] > 0 else -bk; P, N, I, C = [], [], [], []; n0 = 19; rows = []
    for j in range(n0):
        t = j / (n0 - 1); m = w - D * .10 + D * 1.10 * t + bk * .30 * np.sin(np.pi * min(t * 1.02, 1)) ** .9; wd = .165 * (1 - t ** 1.8) * (.35 + .65 * min(t * 4, 1)) + .002; rows.append((m + bk * wd * .7, m - bk * wd, .017 * (1 - t * .8) + .001))
    for sg in (1, -1):
        for j in range(n0 - 1):
            for lo, hi in ((0, 1), (1, 2)):
                pt = lambda R_, z: (R_[0], R_[0] * .62 + R_[1] * .38 + sd_ * sg * R_[2], R_[1])[z]; qd = [pt(rows[j], lo), pt(rows[j], hi), pt(rows[j + 1], hi), pt(rows[j + 1], lo)]; nn = unit(np.cross(qd[2] - qd[0], qd[3] - qd[1])); nn = nn if nn @ sd_ * sg > 0 else -nn; b = len(P); P += qd; N += [nn] * 4; tr = [[b, b + 1, b + 2], [b, b + 2, b + 3]]; I += tr if np.cross(qd[1] - qd[0], qd[2] - qd[0]) @ nn > 0 else [e[::-1] for e in tr]
                v = r.uniform(.82, 1.); C += [mix(dark(sh, .30), g, .05) * v if z == 0 else (A(sh) * v if z == 1 else light(mix(sh, g, .45), .45)) for z in (lo, hi, hi, lo)]
    s.mesh(P, N, I, "pincer_*", sh, STONE, cols=np.clip(C, 0, 1), mirror=True)
    s.legs_(z=(.55, -.80), fan=(.62, -.85), lift=1.02, thick=1., spines=3, foot=sh); s.go(.0105, 9000, -1.4, 2.6, 1.7); P, N = s.P, s.N; fl = s.code // 16 == CHITIN
    s.shade(dark(c, .5), fl * (1 - s.open) * 1.2); s.shade(light(c, .08), fl * ss(.5, .9, N[:, 1]) * .5); s.shade(g, fl * np.exp(-((np.abs(np.sin(s.noise(3.4, 2) * 20))) / .11) ** 2) * s.isin("body", "abdomen", "claw") * .6)
    for i in range(s.P_):
        h_, k_ = A(s.pivots["leg%dr_h" % i][1]), A(s.pivots["leg%dr_k" % i][1]); f = unit(k_ - h_); o = unit(np.cross(np.cross(f, [0, 1, 0]), f)); shard(s, lerp(h_, k_, .62) + o * .045, o, .085, "leg%d*_h" % i, bulge=.5, thick=.014, mirror=True, pits=1, sides=16, rings=5)
    return s


RECIPES = {"orrun": orrun, "vael": vael}
