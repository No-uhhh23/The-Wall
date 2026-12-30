"""The inside of the Emberforge, middle of the floor at the origin, +Z out of the
front door: a great hearth under a copper hood on the right, the anvil in front
of it, Holt's counter and the weapon wall on the left, benches along the back,
and the stone of the Wall that was split here in the corner by the door."""
from smithing import *
OAK = OAK * 1.4                      # the furniture here is sawn from 'oldwood', a darker board

HX, HZ = 5.5, 4.5                    # the house's outer half sizes
W, D, EAVES, TOP = 5.14, 4.14, 4.42, 5.95      # inner faces, where the slope starts, the flat above it
WINDOWS = [('front', -3.667), ('front', 3.667), ('back', 3.667), ('back', 0.), ('back', -3.667), ('right', 2.25), ('right', -2.25), ('left', -2.25), ('left', 2.25)]
WY, WW, WH = 2.392, .95, 1.25
HEARTH = A(4.02, .98, .30)           # middle of the coals
ANVIL = A(1.95, 0, .10)
R = Room(W, D, 141, FLOOR - .07, TOP, bulge=.012, cove=0)
SLOPE = 1.95                         # how far in from the side the slope runs


def roofline(z): return np.interp(np.abs(z), [D - SLOPE, D], [TOP, EAVES])
def openings(side): return [(u - WW / 2 - .10, u + WW / 2 + .10, WY - WH / 2 - .10, WY + WH / 2 + .10) for s, u in WINDOWS if s == side] + ([(-DW / 2 - .02, DW / 2 + .02, FLOOR, DH + .02)] if side == 'front' else [])
def soot(V):
    """How black things are, nearest the hearth and up under the roof."""
    V = A(V).reshape(-1, 3); n = noise3(V, 61, 1.4) + .5 * noise3(V, 62, 3.7); lick = np.exp(-((V[:, 2] - .3) / (1.0 + .30 * V[:, 1])) ** 2) * np.clip((V[:, 0] - 3.2) / 1.6, 0, 1) * np.clip((V[:, 1] - .8) / .8, 0, 1) * (1 + .5 * n); q = np.maximum(np.exp(-(((V - [4.6, 2.6, .3]) / [1.5, 2.2, 1.6]) ** 2).sum(1)), lick); return np.clip(1 - .72 * np.clip(q, 0, 1) - .06 * n - .26 * np.clip((V[:, 1] - 3.4) / 2.4, 0, 1), .25, 1)[:, None]


RAIL = 1.62                          # stone below it, limewash and timber above
BARE = {'back': [(1.05, 2.35, 3.05, 4.1), (-4.9, -4.35, 1.7, 2.5)], 'left': [(-.62, .5, 3.5, 4.15), (3.0, 4.0, 1.68, 2.35)], 'front': [(-2.2, -1.2, 2.9, 3.75), (1.2, 2.5, 1.68, 2.3)]}


def studs(k, side):
    """The rail on top of the stones, posts up to the plate, and a brace here and there."""
    o = R.inward(side); L = D if side == 'left' else W; H = openings(side); T_ = CHAR * 1.9
    cuts = sorted((a, b) for a, b, c, d in H if c < RAIL < d); u = -L
    for a, b in cuts + [(L, L)]:
        if a - u > .1: q = R.pt(side, [u, a], [RAIL, RAIL], .035); k.board(q[0], q[1], .17, .11, 'oldwood', up=o, wear=2.2, tint=T_, cross=2)
        u = b
    posts = {'back': (-4.98, -2.55, -.88, .92, 2.62, 4.72), 'left': (-3.98, -1.35, 1.35, 3.98), 'front': (-4.98, -2.58, -1.12, 1.12, 2.58, 4.98)}[side]
    for i, p in enumerate(posts): q = R.pt(side, [p, p + k.u(-.02, .02)], [RAIL + .08, 4.20], .03); k.board(q[0], q[1], k.u(.15, .19), .10, 'oldwood', up=o, wear=2.2, tint=T_ * k.u(.9, 1.1), cross=2)
    for a, b in {'back': ((-2.5, -1.9),), 'left': ((1.4, 1.25 + .7),), 'front': ((2.64, 3.05),)}[side]: q = R.pt(side, [a, b], [3.35, 4.18], .03); k.board(q[0], q[1], .13, .08, 'oldwood', up=o, wear=2.2, tint=T_, cross=2)


def masonry(k, side, y0, y1, holes, seed, big=1., ragged=False):
    """Cut stones laid in courses, each a little proud of its mortar and dressed by hand."""
    g = np.random.default_rng(seed); W_ = R.hd if side in ('left', 'right') else R.hw; y = y0; i = 0; o = R.inward(side)
    tones = [A(.455, .425, .39), A(.43, .405, .38), A(.475, .44, .40), A(.44, .405, .37), A(.425, .40, .385)]
    while y < y1 - .05:
        h = min(g.uniform(.20, .34) * big * (1 if g.random() > .25 else .72), y1 - y); h = y1 - y if y1 - y - h < .12 else h; i += 1; u = -W_ + .02 - g.uniform(0, .4)
        spans = [(-W_ + .02, W_ - .02)]
        for a, b, c, d in holes:
            if y + h > c + .02 and y < d - .02: spans = [q for s in spans for q in ((s[0], min(s[1], a)), (max(s[0], b), s[1])) if q[1] - q[0] > .04]
        while u < W_:
            l = g.uniform(.26, .78) * (1.3 if h > .30 else 1.) * big ** .5; lo, hi = u, u + l; u += l
            for a, b in spans:
                p, q = max(lo, a), min(hi, b)
                if q - p < .035: continue
                if ragged:                                             # an uneven hole in the limewash, no two edges alike
                    c_ = holes[-2:]; u0, u1 = c_[0][1], c_[1][0]; r_ = np.hypot(((p + q) / 2 - (u0 + u1) / 2) / (u1 - u0) * 2, (y + h / 2 - (y0 + y1) / 2) / (y1 - y0) * 2)
                    if r_ > g.uniform(.72, 1.12): continue
                n, m = max(4, int((q - p) / .17) + 3), 4; e = lambda n_, L: np.r_[0, .016 / L, np.linspace(.12, .88, n_ - 4) if n_ > 4 else [.5], 1 - .016 / L, 1]
                X, Y = np.meshgrid(p + .006 + (q - p - .012) * np.clip(e(n + 1, q - p), 0, 1), y + .006 + (h - .012) * np.clip(e(m + 1, h), 0, 1)); nx, ny = X.shape[1], X.shape[0]
                rim = np.zeros_like(X); rim[1:-1, 1:-1] = 1.; sd = int(g.integers(9999)); lift = g.uniform(.014, .042); V0 = np.stack([X, Y, X * 0], -1).reshape(-1, 3)
                off = rim * (lift + .016 * noise3(V0 + [sd % 97, 0, 0], sd, 5.).reshape(X.shape) + .007 * noise3(V0, sd + 1, 13.).reshape(X.shape)); V = R.pt(side, X, Y, off - .004).reshape(-1, 3)
                F = quads(ny, nx); a_, b_, c_ = V[F[len(F) // 2]]; t = tones[int(g.integers(5))] * g.uniform(.93, 1.06) * soot(V) * (1 - .60 * np.clip(.75 - V[:, 1:2], 0, 1) * (1 + .5 * noise3(V, 55, 1.3)[:, None]))
                k.add(V, F, np.stack([X, -Y], -1).reshape(-1, 2), 'cutstone', t, flip=bool(np.cross(b_ - a_, c_ - a_) @ o < 0), crease=50.)
        y += h


def shell(k):
    def mortar(V):
        V = A(V).reshape(-1, 3); lime = np.clip((V[:, 1:2] - RAIL + .1) * 9, 0, 1) * (V[:, 0:1] < W - .3); n = noise3(V, 91, 1.1)[:, None]; m = noise3(V, 92, 3.1)[:, None]
        wash = A(.44, .405, .355) * (1 + .10 * n + .07 * m) * (1 - .22 * np.clip(1 - (V[:, 1:2] - RAIL) / .5, 0, 1)); return np.clip(lerp(A(.27, .245, .23), wash, lime) * soot(V), 0, 1)
    for i, s in enumerate(('front', 'back', 'left', 'right')):
        gable = s in ('left', 'right'); R.wall(k, s, openings(s), 'plaster', mortar, step=.22, top=roofline if gable else (lambda u: np.full_like(u, EAVES)))
        if s == 'right': masonry(k, s, FLOOR, 4.18, openings(s), 300 + i)
        else:
            masonry(k, s, FLOOR, RAIL - .06, openings(s), 300 + i, 1.45)
            for j, (u0, u1, y0, y1) in enumerate(BARE.get(s, [])): masonry(k, s, y0, y1, openings(s) + [(-9, u0, 0, 9), (u1, 9, 0, 9)], 330 + i * 7 + j, 1., True)      # where the limewash has come away
            studs(k, s)
        q = R.pt(s, [-D if gable else -W, D if gable else W], [4.27, 4.27], .05); k.board(q[0], q[1], .20, .13, 'oldwood', up=R.inward(s), wear=2.4, tint=CHAR * 1.5, cross=2)      # the wall plate
        if gable:                                                               # boards up into the gable
            u = -D + .03
            while u < D - .04:
                w = min(k.u(.20, .32), D - .03 - u); t = float(min(roofline(u), roofline(u + w))) + .03; q = R.pt(s, [u + w / 2] * 2, [4.34, t], .012)
                if t > 4.44: k.board(q[0], q[1], w - .006, .03, 'oldwood', up=R.inward(s), tint=CHAR * k.u(1.0, 1.4), step=.3, cross=1, back=False)
                u += w
    floor(k); roof(k)
    for i, (s, u) in enumerate(WINDOWS):
        c = {'front': (u, WY, HZ), 'back': (u, WY, -HZ), 'left': (-HX, WY, u), 'right': (HX, WY, u)}[s]
        with k.at(c, yaw=R.yaw(s)): window_(k, i)
        k_ = R.inward(s)
        with k.at(c, yaw=R.yaw(s)): k.lamp((0, 0, .06), (1, 1, 1), WW * WH, kind='sky:%s:%.2f:%.2f' % (s, WW - .1, WH - .1))
    with k.at((0, 0, HZ), yaw=180):                                              # the doorway: stone cheeks, a great lintel
        for sx in (-1, 1):
            y = FLOOR
            while y < DH - .02: h = min(k.u(.24, .38), DH - y); k.block((sx * (DW / 2 + .055), y + h / 2, .20), (.13 + k.u(0, .02), h - .008, .40), 'cutstone', tint=A(.45, .43, .43) * k.u(.85, 1.1), along=2, r=.018, cross=2); y += h
        k.board((-DW / 2 - .34, DH + .13, .30), (DW / 2 + .34, DH + .13, .30), .30, .24, 'oldwood', wear=2.4, tint=CHAR * 1.7, up=(0, 0, 1), cross=2); k.block((0, DH + .02, .10), (DW + .1, .04, .20), 'oldwood', tint=CHAR)
        k.block((0, FLOOR - .02, .16), (DW, .06, .42), 'cutstone', tint=(.42, .40, .40), r=.012, cross=3)
        for u in (-.42, 0, .42):
            with k.at((u, DH + .125, .425)): horseshoe(k, .058, BRASS if u == 0 else SOOT * 1.5)
        k.lamp((0, 1.35, .10), (1, 1, 1), DW * 2.4, kind='sky:front:%.2f:2.50' % (DW - .1))


def window_(k, i):
    """Iron bars and thick old glass, smoked amber here and there, in a deep stone opening."""
    iw, ih = WW - .10, WH - .10; z = .12; nx, ny = 3, 4
    for sx in (-1, 1): k.board((sx * (WW / 2 - .03), -WH / 2, z), (sx * (WW / 2 - .03), WH / 2, z), .07, .07, 'oldwood', up=(0, 0, 1), tint=CHAR * 1.4)
    for sy in (-1, 1): k.board((-WW / 2, sy * (WH / 2 - .03), z), (WW / 2, sy * (WH / 2 - .03), z), .07, .075, 'oldwood', up=(0, 0, 1), tint=CHAR * 1.4)
    X, Y = np.linspace(-iw / 2, iw / 2, nx + 1), np.linspace(-ih / 2, ih / 2, ny + 1)
    for x in X[1:-1]: k.block((x, 0, z), (.020, ih, .026), 'metal', tint=SOOT, along=1, step=.3, cross=0)
    for y in Y[1:-1]: k.block((0, y, z), (iw, .020, .026), 'metal', tint=SOOT, step=.3, cross=0); [k.ball((x, y, z + .014), .014, 'metal', 1, SOOT * 1.5) for x in X[1:-1]]
    for a in range(nx):
        for b in range(ny):
            q = A([(X[a], Y[b]), (X[a + 1], Y[b]), (X[a + 1], Y[b + 1]), (X[a], Y[b + 1])]); n = unit(np.r_[k.r.normal(size=2) * .05, 1]); hot = (a * 3 + b * 5 + i) % 7 == 0
            with k.surface('glass'): k.add(np.c_[q, np.full(4, z)], [[0, 1, 2], [0, 2, 3]], q, 'glaze', hexc('f2a850') if hot else k.pick([hexc('e3e8dc'), hexc('efe6cc'), hexc('dfe6e6')]), N=np.repeat(n[None], 4, 0), flip=False, gloss=.45)
    reveal(k, WW, WH, WW + .20, WH + .20, .37, 'cutstone', A(.40, .38, .38))
    k.block((0, -WH / 2 - .13, .40), (WW + .46, .10, .30), 'cutstone', tint=(.47, .45, .45), r=.018, cross=3); k.board((-WW / 2 - .26, WH / 2 + .19, .40), (WW / 2 + .26, WH / 2 + .19, .40), .20, .16, 'oldwood', up=(0, 0, 1), wear=2.4, tint=CHAR * 1.6, cross=2)


def floor(k):
    """Flagstones, worn hollow between the door and the counter, black round the hearth."""
    k.block((0, FLOOR - .045, 0), (10.98, .02, 8.98), 'cutstone', wear=0, tint=(.17, .155, .14), step=3., cross=0); z = -D; i = 0
    while z < D - .02:
        d = min(k.u(.48, .78), D - z); d = D - z if D - z - d < .25 else d; x = -W - k.u(0, .5); i += 1
        while x < W:
            l = k.u(.50, 1.05); a, b = max(x, -W), min(x + l, W); x += l
            if b - a < .06: continue
            n, m = max(4, int((b - a) / .14) + 2), max(4, int(d / .14) + 2); e = lambda n_, L: np.r_[0, .014 / L, np.linspace(0, 1, n_)[1:-1], 1 - .014 / L, 1]
            X, Z = np.meshgrid(a + .006 + (b - a - .012) * e(n, b - a), z + .006 + (d - .012) * e(m, d)); rim = np.zeros_like(X); rim[1:-1, 1:-1] = 1; P = np.stack([X, X * 0, Z], -1).reshape(-1, 3); sd = k.seed()
            y = FLOOR - .022 + rim * (.022 + k.u(-.003, .003) + .0035 * noise3(P, sd, 4.).reshape(X.shape)); P[:, 1] = y.ravel(); black = np.exp(-(((P - [3.3, 0, .3]) / [1.5, 9, 1.8]) ** 2).sum(1))[:, None]; a_ = np.exp(-((np.hypot(P[:, 0] - 1.95, P[:, 2] - .15) - .55) / .38) ** 2)[:, None]; black = np.clip(black + a_ * (.95 + .55 * noise3(P, 17, 5.)[:, None]), 0, 1); way = lambda ax, az, bx, bz, w: (lambda t: np.exp(-(np.hypot(P[:, 0] - ax - (bx - ax) * t, P[:, 2] - az - (bz - az) * t) / w) ** 2))(np.clip(((P[:, 0] - ax) * (bx - ax) + (P[:, 2] - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1)); n_ = noise3(P, 23, 2.2)[:, None]; path = np.clip((np.maximum(way(0, 4.1, -.5, 1.2, .62), way(-.5, 1.2, 1.7, .9, .55)) [:, None]) * (1.05 + .35 * n_), 0, 1); wet = np.exp(-(np.hypot((P[:, 0] - 2.1) / 1.3, (P[:, 2] + 1.25) / .75)) ** 2)[:, None] * (1 + .4 * n_); edge = np.clip(1 - np.minimum(W - np.abs(P[:, 0]), D - np.abs(P[:, 2])) / .8, 0, 1)[:, None] * (1 + .5 * n_)
            k.add(P, quads(*X.shape), P[:, [0, 2]], 'cutstone', A([(.44, .41, .385), (.40, .38, .37), (.48, .44, .40)][int(k.u(0, 3))]) * k.u(.92, 1.07) * np.clip(1 - .40 * black, .45, 1) * (1 + .55 * path) * (1 - .42 * np.clip(wet, 0, 1)) * (1 - .38 * np.clip(edge, 0, 1)), flip=True, crease=50., gloss=1.4 + 1.2 * float(np.clip(wet, 0, 1).mean()))
        z += d


def roof(k):
    """Charred boards up two slopes to a flat, over four trusses."""
    xs = np.linspace(-W - .02, W + .02, 2); L = [(-D, EAVES), (-D + SLOPE, TOP), (D - SLOPE, TOP), (D, EAVES)]
    for (z0, y0), (z1, y1) in zip(L[:-1], L[1:]):
        k.add([(-W - .1, y0 + .06, z0 - .02), (W + .1, y0 + .06, z0 - .02), (W + .1, y1 + .06, z1 + .02), (-W - .1, y1 + .06, z1 + .02)], [[0, 1, 2], [0, 2, 3]], [(0, 0), (1, 0), (1, 1), (0, 1)], 'oldwood', (.06, .05, .05), flip=False)
        ln = np.hypot(z1 - z0, y1 - y0); n = int(ln / .30); dn = A(0, -(z1 - z0), (y1 - y0)) / ln
        for i in range(n):
            a = lambda t: A(0, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t); m = a((i + .5) / n); x = -W - .02
            while x < W:
                l = min(k.u(2.2, 3.8), W + .02 - x); k.board(m + [x, 0, 0], m + [x + l - .005, 0, 0], ln / n + .012, .035, 'oldwood', up=dn, tint=CHAR * k.u(.95, 1.45) * float(soot(m + [x + l / 2, 0, 0])[0, 0]) * 1.2, step=.32, cross=1, back=False); x += l
    for x in (-3.55, -1.2, 1.2, 3.35):
        T_ = CHAR * 1.75; beam(k, (x, 4.20, -D - .05), (x, 4.20, D + .05), .24, .28, 'oldwood', T_)
        for s in (-1, 1): beam(k, (x, 4.40, s * (D - .06)), (x, TOP - .10, s * (D - SLOPE - .02)), .17, .20, 'oldwood', T_, sag=0); brace(k, (x, 3.25, s * (D - .04)), (x, 4.10, s * (D - .95)), (0, -.10, -s * .10), .075, 'oldwood', T_); k.block((x, 3.20, s * (D - .06)), (.24, .22, .22), 'cutstone', tint=(.46, .44, .44), r=.03, cross=3)
        beam(k, (x, TOP - .13, -D + SLOPE - .1), (x, TOP - .13, D - SLOPE + .1), .17, .20, 'oldwood', T_, sag=0); k.board((x, 4.30, 0), (x, TOP - .2, 0), .16, .15, 'oldwood', up=(1, 0, 0), wear=2., tint=T_)
        for s in (-1, 1): brace(k, (x, 4.62, s * .06), (x, TOP - .25, s * 1.15), (0, .05, s * .02), .06, 'oldwood', T_); strap(k, [(x - .125, 4.02, s * .16), (x - .125, 4.62, s * .02)], .05, .008, BLACK, 4, (-1, 0, 0)); strap(k, [(x + .125, 4.02, s * .16), (x + .125, 4.62, s * .02)], .05, .008, BLACK, 4, (1, 0, 0))


# ------------------------------------------------------------------ the hearth

def flamemark(w, h, px=300):
    """The house's mark, a tongue of fire over an anvil, as a carved height image."""
    def fire(d, p): d.polygon([(x * p, y * p) for x, y in blob(A([(.50, .02), (.60, .20), (.78, .34), (.74, .56), (.60, .68), (.40, .68), (.25, .56), (.24, .38), (.36, .40), (.38, .22)]) * [w, h], 70)], fill=255)
    def core(d, p): d.polygon([(x * p, y * p) for x, y in blob(A([(.52, .30), (.60, .46), (.57, .62), (.44, .62), (.40, .50), (.47, .46)]) * [w, h], 50)], fill=255)
    def anv(d, p): d.polygon([(x * w * p, y * h * p) for x, y in ((.12, .72), (.88, .72), (.86, .79), (.66, .83), (.62, .89), (.74, .95), (.74, .98), (.26, .98), (.26, .95), (.38, .89), (.35, .83), (.20, .80))], fill=255)
    m = [mask(w, h, f, px) for f in (fire, core, anv)]; return puff(m[0].shape, w, [(m[0] * (m[1] < .5), .012, .022, .05), (m[1], .006, .010, .03), (m[2], .012, .018, .04)])


def hearth(k):
    x, y, z = HEARTH; x0, x1, z0, z1 = 3.10, W - .02, z - 1.28, z + 1.28; top = .86
    # the body: cut stones round an arched mouth where the logs are kept
    arch = lambda q: .50 * np.sqrt(np.clip(1 - (np.asarray(q, float) / .46) ** 2, 0, 1)) + .08; yy = FLOOR; course = 0
    while yy < top - .02:
        h = (top - FLOOR) / 3; u = z0 - k.u(0, .25); course += 1
        while u < z1:
            l = k.u(.30, .55); a, b = max(u, z0), min(u + l, z1); u += l
            for p, q in ((a, min(b, z - .47)), (max(a, z + .47), b)) if yy < .55 else ((a, b),):
                if q - p > .04: k.block((x0 + .11, yy + h / 2, (p + q) / 2), (.24 + k.u(0, .03), h - .008, q - p - .008), 'cutstone', tint=A(.38, .36, .37) * k.u(.82, 1.14), along=2, r=.022, cross=3, step=.10)
        for zz, s in ((z0, 1), (z1, -1)):
            u = x0 + .24
            while u < x1: l = min(k.u(.34, .6), x1 - u); k.block((u + l / 2, yy + h / 2, zz + s * .10), (l - .008, h - .008, .22 + k.u(0, .03)), 'cutstone', tint=A(.38, .36, .37) * k.u(.8, 1.12), along=0, r=.022, cross=3, step=.10); u += l
        yy += h
    for i in range(9):                                                          # the ring of the arch, proud of the rest
        a = np.pi * (i + .5) / 9; c = A(x0 - .02, FLOOR + .10 + .47 * np.sin(a), z + .53 * np.cos(a))
        with k.at(c, yaw=90): k.board((-.085 * np.cos(a) * -1, -.085 * np.sin(a), -.05), (.085 * np.cos(a) * -1, .085 * np.sin(a), -.05), .165, .16, 'cutstone', up=(0, 0, 1), tint=A(.47, .43, .40) * k.u(.88, 1.1), r=.018, step=.06, cross=3)
    k.block((x0 + .6, FLOOR + .30, z), (.03, .62, 1.0), 'cutstone', tint=(.07, .06, .06), along=2, cross=0); k.block((x0 + .30, FLOOR + .012, z), (.62, .03, .94), 'cutstone', tint=(.12, .10, .10), along=2)
    for s in (-1, 1): k.block((x0 + .34, FLOOR + .28, z + s * .52), (.52, .56, .06), 'cutstone', tint=(.13, .11, .11), along=0, cross=0)
    for i, (dy, dz) in enumerate(((.10, -.27), (.10, -.05), (.10, .18), (.27, -.15), (.27, .08), (.42, -.03))): r = k.u(.075, .095); k.limb([(x0 + .10 + k.u(0, .06), FLOOR + dy, z + dz), (x0 + .56, FLOOR + dy, z + dz + k.u(-.02, .02))], r, 12, tint=(.42, .37, .33)); k.lathe([(0, 0), (r * .93, 0)], 'slice', 14, tint=(.55, .5, .45), uvround=None) if False else None
    # the rim: great dressed slabs with an iron lip
    for a, b in ((z0 - .06, z - .42), (z - .42, z + .46), (z + .46, z1 + .06)): k.block((x0 + .10, top + .06, (a + b) / 2), (.40, .14, b - a - .008), 'cutstone', tint=A(.44, .41, .40) * k.u(.92, 1.08), along=2, r=.030, cross=4, step=.09, gloss=1.3)
    for s, zz in ((1, z0), (-1, z1)): k.block(((x0 + x1) / 2 + .15, top + .06, zz + s * .13), (x1 - x0 - .3, .14, .38), 'cutstone', tint=(.42, .39, .38), along=0, r=.030, cross=4, step=.09)
    k.block((x1 - .10, top + .16, z), (.22, .52, 2.3), 'cutstone', tint=(.16, .14, .14), along=2, cross=2); strap(k, [(x0 - .103, top + .06, z0 - .07), (x0 - .103, top + .06, z1 + .07)], .06, .009, BLACK, 15, (-1, 0, 0))
    k.block((x, top - .02, z), (1.7, .05, 2.2), 'cutstone', tint=(.09, .08, .08), cross=0)
    hot = lambda u: float(np.clip(1.25 - 1.35 * u, 0, 1)); 
    with k.group('Coals', (x, top, z)): coals(k, (x, top + .015, z), .62, .92, .135, 620, hot, (.014, .046)); coals(k, (x, top + .10, z), .30, .42, .07, 90, lambda u: 1., (.018, .034))
    k.spot('coals', (x, top + .13, z)); k.box((x0 - .12, 0, z0 - .06), (x1, 1.0, z1 + .06))
    for dx, dz, e in ((-.1, -.3, 30), (-.12, .3, 30), (.12, 0, 38)): k.lamp((x + dx, top + .34, z + dz), (1, 1, 1), e * 1.5, kind='brew', size=.16)
    k.lamp((x0 - .55, 1.30, z), (1, 1, 1), 105, kind='brew', size=.3)      # what the fire throws out over the floor
    # what is in the fire: a blade, a bar
    with k.at((x - .10, top + .165, z - .26), yaw=188, pitch=0, roll=4): blade(k, .70, .058, x0=-.42, fuller=True, tint=lerp(STEEL, hexc('ff8a30'), .6), emit=lambda q: np.clip(1.1 - np.abs(q - .25) * 1.8, 0, 1)); k.block((.36, 0, 0), (.16, .022, .012), 'metal', tint=SOOT)
    with k.at((x - .22, top + .19, z + .34), yaw=172, roll=-3): k.block((.12, 0, 0), (.95, .024, .024), 'metal', tint=SOOT, step=.05, emit=None or .0); k.block((-.30, .002, 0), (.26, .027, .027), 'metal', tint=hexc('ffa040'), emit=.95)
    hood(k, z, x0, x1)
    # a rail along the lip with the irons that go with a fire
    k.tube([(x0 - .19, .70, z0 + .1), (x0 - .19, .70, z1 - .1)], .011, 'metal', 8, tint=SOOT)
    for zz in (z0 + .12, z, z1 - .12): k.tube([(x0 - .09, .74, zz), (x0 - .19, .74, zz), (x0 - .19, .70, zz)], .010, 'metal', 8, n=10, tint=SOOT)
    for zz, f in ((z - .95, 0), (z - .78, 1), (z + .76, 0), (z + .92, 2)):
        with k.at((x0 - .205, .58, zz), yaw=90, roll=-90):
            if f == 0: tongs(k, .62, jaw=1)
            else: k.tube([(-.13, 0, 0), (-.10, .02, 0), (-.13, .035, 0)], .005, 'metal', 6, n=9, tint=SOOT * 1.3); k.tube([(-.10, 0, 0), (.36, 0, 0)], .006, 'metal', 8, tint=SOOT * 1.3); (k.block((.40, 0, 0), (.10, .085, .008), 'metal', tint=SOOT * 1.3) if f == 1 else k.tube([(.36, 0, 0), (.40, .01, 0), (.41, .05, 0)], .006, 'metal', 6, n=8, tint=SOOT * 1.3, tips=True))


def hood(k, z, x0, x1):
    """Beaten copper, flaring from the stack in the wall down over the coals, on two iron pillars."""
    y = A([1.98, 2.03, 2.12, 2.30, 2.55, 2.85, 3.20, 3.60, 4.00, 4.40, 4.75]); t = np.clip((y - 2.03) / 2.2, 0, 1); q = (1 - t) ** 2.3
    fx = x1 - (.50 + 1.50 * q); hz = .40 + .98 * q; fx[0] += .015; hz[0] -= .015; rows = []
    s = np.linspace(-1, 1, 41)                                                  # along the lip: wall, corner, front, corner, wall
    for i in range(len(y)):
        d = x1 - fx[i]; per = 2 * d + 2 * hz[i]; u = (s + 1) / 2 * per; r = min(.16, d * .4); P = []
        for v in u:
            if v < d: p = [x1 - v, hz[i]]
            elif v < d + 2 * hz[i]: p = [fx[i], hz[i] - (v - d)]
            else: p = [fx[i] + (v - d - 2 * hz[i]), -hz[i]]
            P.append(p)
        P = A(P); P = .25 * np.vstack([P[:1], P[:-1]]) + .5 * P + .25 * np.vstack([P[1:], P[-1:]]); rows.append(np.c_[P[:, 0], np.full(41, y[i]), z + P[:, 1]])
    V = A(rows); n, m = V.shape[:2]; V = V + (.010 * noise3(V.reshape(-1, 3), 77, 4.).reshape(n, m) * np.minimum(1, np.arange(n) / 2)[:, None])[..., None] * A(-1, 0, 0); F = quads(n, m); a, b, c = V.reshape(-1, 3)[F[m]]; out = np.cross(b - a, c - a)
    per = np.linspace(0, 4.6, m); UV = np.stack(np.broadcast_arrays(per[None], -y[:, None]), -1).reshape(-1, 2); cu = lerp(COPPER * 1.25, A(.17, .13, .12), np.clip((y - 2.4) / 1.8, 0, .85)[:, None]); tn = np.repeat(cu, m, 0) * (1 + .22 * noise3(V.reshape(-1, 3), 9, 3.)[:, None])
    fl = bool((out @ A(-1, .2, 0)) < 0) if abs(out[0]) > 1e-9 else False; k.add(V.reshape(-1, 3), F, UV, 'metal', np.clip(tn, 0, 1), flip=fl, crease=60.); V2 = V.copy(); V2[..., 0] += .02; k.add(V2.reshape(-1, 3), F, UV, 'metal', (.10, .08, .08), flip=not fl, crease=60.)
    lip = V[0] + [0, .02, 0]; k.sweep(lip, A([(-.012, -.045), (.022, -.045), (.030, -.02), (.030, .02), (.022, .045), (-.012, .045)]), 'metal', (0, 1, 0), BLACK * 1.3, crease=45.)
    for i in range(1, m - 1, 2): d = unit(A(V[0, i, 0] - x1, 0, V[0, i, 2] - z)); k.ball(V[0, i] + d * .032 + [0, .02, 0], .012, 'metal', 1, BRASS)
    for j in (5, 8):                                                            # bands round the neck
        k.sweep(V[j], A([(-.006, -.03), (.014, -.03), (.014, .03), (-.006, .03)]), 'metal', (0, 1, 0), BLACK * 1.3, crease=45.); [k.ball(V[j, i] + unit(A(V[j, i, 0] - x1, 0, V[j, i, 2] - z)) * .016, .011, 'metal', 1, BRASS) for i in range(1, m - 1, 4)]
    H = flamemark(.62, .62); mid = V[3, 20]; slope = np.degrees(np.arctan2(V[4, 20, 0] - V[2, 20, 0], V[4, 20, 1] - V[2, 20, 1]))
    with k.at(mid + A(-.012, 0, 0), yaw=-90, pitch=-slope): k.relief(.62, .62, H, 'metal', BRASS * .95, res=.008, keep=.5, cut=.002, gloss=1.4)
    for s in (-1, 1):                                                           # twisted iron pillars
        c = A(x0 + .09, 0, z + s * 1.20); a = np.linspace(0, 1, 60); C = np.c_[np.full(60, c[0]), .98 + a * 1.05, np.full(60, c[2])]; tw = a * 9; S = np.stack([np.stack([.030 * (np.cos(tw) * u - np.sin(tw) * v), .030 * (np.sin(tw) * u + np.cos(tw) * v)], -1) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], 1)
        k.sweep(C, S, 'metal', (0, 0, 1), BLACK * 1.5, crease=30.); [k.lathe([(0, h), (.055, h), (.060, h + .015), (.045, h + .05), (.034, h + .07), (0, h + .07)] if h < 1.2 else [(0, h), (.034, h), (.045, h + .02), (.060, h + .055), (.055, h + .07), (0, h + .07)], 'metal', 14, BLACK * 1.5) if False else None for h in (.94,)]
        for h in (.945, 1.95): k.ball((c[0], h, c[2]), (.058, .035, .058), 'metal', 2, BLACK * 1.5)
        k.ball((c[0], 1.48, c[2]), .044, 'metal', 2, BRASS)


def bellows(k):
    """A bellows as long as a man, beside the hearth, worked by a chain and a pole overhead."""
    with k.at((4.12, 0, -1.98), yaw=-90):                                       # nozzle toward +X local -> the hearth (+Z)
        Xs = np.linspace(-.62, .55, 15); wide = .10 + .33 * np.clip(np.cos((Xs + .22) / .80 * 1.35), 0, 1) ** .6; deck = np.vstack([np.c_[Xs, wide], np.c_[Xs[::-1], -wide[::-1]]])

        def lid(y, t, tint):
            P = blob(deck[::2], 60); n = len(P); V = np.vstack([np.c_[P[:, 0], np.full(n, y), P[:, 1]], np.c_[P[:, 0], np.full(n, y + t), P[:, 1]], [[-.05, y, 0], [-.05, y + t, 0]]]); F = []
            for i in range(n): j = (i + 1) % n; F += [[i, j, n + i], [j, n + j, n + i], [i, 2 * n, j], [n + i, n + j, 2 * n + 1]]
            k.add(V, F, V[:, [2, 0]], 'oldwood', tint, flip=None, crease=35.)
        lid(.62, .05, OAK * .95)
        for sx, zz in ((-.45, .20), (-.45, -.20), (.30, .13), (.30, -.13)): k.board((sx, FLOOR, zz * 1.25), (sx, .63, zz), .08, .08, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .9)
        k.board((-.45, .26, -.24), (-.45, .26, .24), .06, .05, 'oldwood', tint=OAK * .8); k.board((-.45, .20, 0), (.30, .20, 0), .06, .05, 'oldwood', tint=OAK * .8)
        k.tube([(.50, .66, 0), (.72, .66, 0), (.92, .74, 0)], [.075, .05, .032], 'metal', 14, tint=SOOT)
        with k.group('Bellows', (0, .665, 0)):
            P = blob(deck[::2], 60); n = len(P); rows = []; folds = 5
            for i in range(folds * 4 + 1): v = i / (folds * 4); s = 1 - .10 * (.5 + .5 * np.cos(v * folds * 2 * np.pi)) ; rows.append(np.c_[(P[:, 0] + .05) * s - .05, np.full(n, .665 + v * .40 * 1.0), P[:, 1] * s])
            V = A(rows); V = np.concatenate([V, V[:, :1]], 1); r_, m = V.shape[:2]; k.add(V.reshape(-1, 3), quads(r_, m), np.stack(np.meshgrid(np.linspace(0, 3, m), np.linspace(0, .9, r_)), -1).reshape(-1, 2), 'leather', HIDE * 1.15, flip=None, crease=60.)
            lid(1.065, .05, OAK * .95); H = flamemark(.36, .36)
            with k.at((-.18, 1.115, 0), yaw=90, pitch=-90): k.relief(.34, .34, H * .6, 'metal', BRASS * .9, res=.008, keep=.5, cut=.001)
            strap(k, [(-.60, 1.118, 0), (-.42, 1.118, 0)], .05, .008, SOOT, 3, (0, 1, 0)); k.tube([(-.60 + .03 * np.cos(q), 1.15 + .03 * np.sin(q), 0) for q in np.linspace(0, 6.28, 13)], .007, 'metal', 6, tint=SOOT, caps=False)
            for q in np.linspace(0, 1, 26, endpoint=False): p = P[int(q * n)]; k.ball((p[0] * 1.0, 1.09, p[1]), .009, 'metal', 1, BRASS)
        chain(k, (-.60, 1.22, 0), (-.60, 3.02, 0)); k.limb([(-.95, 2.92, 0), (-.60, 3.05, 0), (.10, 3.20, 0), (.75, 3.24, 0)], [.035, .042, .045, .035], 12, tint=(.44, .39, .34)); chain(k, (.10, 3.22, 0), (.10, 4.2, 0), .02)
    k.box((3.72, 0, -2.62), (4.56, 1.2, -1.30))


# ------------------------------------------------------------------ the anvil

def anvil(k):
    ax, _, az = ANVIL
    with k.at((ax, FLOOR, az), yaw=0):
        g = np.linspace(0, 2 * np.pi, 40, endpoint=False); k.lathe([(.345, 0), (.335, .06), (.318, .28), (.312, .47)], 'oldwood', 30, OAK * .80, wob=.05, flip=None)
        q = np.linspace(0, 2 * np.pi, 37); C = np.r_[[[0, .505, 0]], np.c_[np.cos(q) * .296, q * 0 + .503, np.sin(q) * .296], np.c_[np.cos(q) * .312, q * 0 + .47, np.sin(q) * .312]]; k.add(C, [[0, j + 2, j + 1] for j in range(36)] + [[1 + j, 2 + j, 38 + j] for j in range(36)] + [[2 + j, 39 + j, 38 + j] for j in range(36)], .5 + C[:, [0, 2]] * 1.5, 'slice', (.62, .54, .46), flip=None, crease=40.)
        for y in (.10, .40): k.lathe([(.322, y - .022), (.330, y - .018), (.330, y + .018), (.322, y + .022), (.29, y + .02), (.29, y - .02), (.322, y - .022)], 'metal', 36, SOOT, flip=None); k.ball((.33, y, 0), (.02, .03, .03), 'metal', 1, SOOT * 1.4)
        with k.at((0, .505, 0), yaw=8):                                        # face along X, horn toward -X... the smith stands at +Z
            def loft(rows, mat='metal', tint=SOOT * 1.15, **kw):
                V = []
                for y, x0, x1, w, r in rows:
                    c = [(x0 + r, -w), (x1 - r, -w), (x1, -w + r), (x1, w - r), (x1 - r, w), (x0 + r, w), (x0, w - r), (x0, -w + r)]; V.append([(p[0], y, p[1]) for p in c])
                V = A(V); V = np.concatenate([V, V[:, :1]], 1); n, m = V.shape[:2]; per = np.linspace(0, 1.1, m); k.add(V.reshape(-1, 3), quads(n, m), np.stack(np.broadcast_arrays(per[None], np.cumsum(np.r_[0, np.linalg.norm(np.diff(V, axis=0), axis=2).mean(1)])[:, None]), -1).reshape(-1, 2), mat, tint, flip=None, crease=38., gloss=.55, **kw)
                T_ = np.vstack([V[-1, :8], [V[-1, :8].mean(0)]]); return k.add(T_, [[i, 8, (i + 1) % 8] for i in range(8)], T_[:, [0, 2]], mat, lerp(A(tint), STEEL, .75), flip=True if False else None, N=np.repeat([[0, 1., 0]], 9, 0), gloss=1.7)
            loft([(0, -.17, .17, .13, .02), (.035, -.17, .17, .13, .02), (.055, -.14, .14, .105, .03), (.10, -.105, .105, .07, .03), (.14, -.10, .10, .062, .03), (.18, -.125, .13, .07, .025), (.215, -.20, .20, .078, .012), (.300, -.215, .235, .080, .010), (.306, -.21, .23, .075, .010)])
            q = np.linspace(0, 1, 16); k.tube(np.c_[-.205 - q * .27, .262 + .022 * q ** 1.6, q * 0], .066 * np.sqrt(np.clip(1 - q ** 1.7, .015, 1)), 'metal', 18, n=20, tint=SOOT * 1.4, gloss=.7)
            k.block((.262, .288, 0), (.09, .030, .13), 'metal', tint=SOOT * 1.7, r=.006); k.block((.265, .3035, .03), (.022, .003, .022), 'metal', tint=(.03, .03, .03))
            H = flamemark(.10, .10); 
            with k.at((0, .255, .079)): k.relief(.085, .085, H * .35, 'metal', SOOT * 2.0, res=.004, keep=.6, cut=.001)
        for sg in (-1, 1): strap(k, [(sg * .15, .52, .15), (sg * .18, .515, .26), (sg * .185, .30, .325)], .04, .007, SOOT, 0, (0, .4, 1))
        k.spot('anvil', (0, .505 + .309, 0)); k.box((-.36, 0, -.32), (.36, .82, .32))
        with k.group('Hammer', (.13, .845, .02)), k.at((.13, .845, .02), yaw=62, pitch=90): sledge(k)
        with k.group('Hand', (.13, .845, .02)), k.at((.13, .845, .02), yaw=62, pitch=90): glove(k)
        # the piece being worked on, only there while somebody works it
        with k.group('Hot', (0, .826, 0)), k.at((.02, .826, 0), yaw=4, pitch=90): blade(k, .62, .060, x0=-.22, t=.016, tint=hexc('ffb060'), emit=lambda q: np.clip(.10 + 2.6 * q, 0, 1) * np.clip(1.25 - .55 * q, 0, 1), fuller=False); k.block((-.30, 0, 0), (.20, .024, .012), 'metal', tint=SOOT)
        with k.group('Hot', (0, .826, 0)), k.at((-.56, .826, .004), roll=-3): tongs(k, .72, SOOT * 1.5); glove(k, -.30, .030, (-.60, -.10, .30))
    # hammers in a rail round the stump, a swage block and tongs on the floor
    for i, a in enumerate((205, 235, 268, 300)):
        d = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a))); p = A(ax, FLOOR + .34, az) + d * .37
        k.tube([p - d * .05 + [0, .08, 0], p + d * .03 + [0, .08, 0]], .006, 'metal', 6, tint=SOOT)
        with k.at(p, yaw=-a + 90, roll=90): hammer(k, .30 + .04 * (i % 3), .9 + .25 * (i % 2), SOOT * (1.2 + .3 * (i % 2)), k.pick(WRAPS))


def trough(k):
    """A quenching trough cut from one stone, and what waits beside it."""
    with k.at((2.20, FLOOR, -1.62), yaw=6):
        for z in (-.26, .26): k.block((0, .24, z), (1.20, .48, .10), 'plaster', tint=(.30, .29, .29), r=.035, cross=4, step=.06, gloss=.5); k.block((0, .485, z), (1.21, .035, .108), 'plaster', tint=(.215, .21, .215), r=.017, cross=3, step=.06, gloss=2.2)
        for x in (-.56, .56): k.block((x, .24, 0), (.11, .48, .50), 'plaster', tint=(.31, .30, .30), along=2, r=.035, cross=4, step=.06, gloss=.5); k.block((x, .485, 0), (.118, .035, .50), 'plaster', tint=(.215, .21, .215), along=2, r=.017, cross=3, step=.06, gloss=2.2)
        k.block((0, .09, 0), (1.1, .1, .46), 'cutstone', tint=(.2, .2, .22), cross=0)      # (the water is the game's: EmberforgeRooms)
        for x in (-.35, .35): k.block((x, .02, 0), (.14, .10, .66), 'oldwood', tint=OAK * .7, along=2)
        k.spot('steam', (.1, .42, 0)); k.spot('water', (0, .40, 0)); k.box((-.62, 0, -.32), (.62, .55, .32)); strap(k, [(-.40, .10, .312), (-.40, .505, .312)], .05, .008, BLACK, 3); strap(k, [(.40, .10, .312), (.40, .505, .312)], .05, .008, BLACK, 3)
        with k.at((-.50, .50, .02), yaw=70, roll=0, pitch=0), k.at(roll=-32): tongs(k, .70, SOOT * 1.3)
    with k.at((1.25, FLOOR, -1.75)): cask(k, (0, 0, 0), .21, .52); k.box((-.22, 0, -.22), (.22, .55, .22))
    for i in range(7):                                                          # bar stock standing in the cask
        a = i * 2.4; d = A(np.cos(a), 0, np.sin(a)) * .11; k.tube([A(1.25, FLOOR + .08, -1.75) + d * .6, A(1.25, FLOOR + k.u(.95, 1.35), -1.75) + d * 1.7], k.u(.008, .013), 'metal', 6, tint=SOOT * k.u(1., 1.8))


# ------------------------------------------------------------------ the shop

def counter(k):
    """Holt's counter: oak worn dark by a thousand hands, and iron."""
    cx, cz, L, dp, h = -2.05, 1.72, 2.9, .66, 1.00
    with k.at((cx, FLOOR, cz)):
        n = 11
        for i in range(n): x = -L / 2 + .06 + (i + .5) * (L - .12) / n; k.board((x, .05, dp / 2 - .05), (x, h - .10, dp / 2 - .05), (L - .12) / n - .006, .045, 'oldwood', up=(0, 0, 1), tint=OAK * k.u(.72, .95), wear=1.4, step=.16, cross=2)
        for sx in (-1, 1):
            for j in range(3): k.board((sx * (L / 2 - .05), .05, -dp / 2 + .10 + j * .19), (sx * (L / 2 - .05), h - .10, -dp / 2 + .10 + j * .19), .185, .045, 'oldwood', up=(sx, 0, 0), tint=OAK * k.u(.72, .92), step=.2, cross=1)
            k.board((sx * (L / 2 - .05), 0, dp / 2 - .04), (sx * (L / 2 - .05), h - .06, dp / 2 - .04), .13, .13, 'oldwood', up=(0, 0, 1), wear=2., tint=OAK * .8)
        for y in (.13, .80): strap(k, [(-L / 2 - .02, y, dp / 2 - .020), (L / 2 + .02, y, dp / 2 - .020)], .065, .009, BLACK * 1.2, 21)
        k.board((-L / 2 + .02, .45, -dp / 2 + .16), (L / 2 - .02, .45, -dp / 2 + .16), .34, .035, 'oldwood', tint=OAK * .8)
        k.board((-L / 2 - .10, h - .03, 0), (L / 2 + .10, h - .03, 0), dp + .12, .085, 'oldwood', tint=OAK * .88, wear=2.4, r=.022, step=.09, cross=6, gloss=1.5, round=(.05, .05))
        H = flamemark(.46, .46)
        with k.at((0, .465, dp / 2 - .026)): k.lathe([(0, 0), (.275, 0), (.285, .012), (.275, .022), (.25, .022), (.245, .016), (0, .016)], 'metal', 40, SOOT * 1.2, flip=None) if False else None; k.relief(.52, .52, H, 'metal', BRASS * 1.25, res=.007, keep=.5, cut=.002, gloss=1.4)
        for sx in (-1, 1):
            for q in (48, 132):
                with k.at((sx * .86, .46, dp / 2 - .01), roll=q), k.at((-.10, 0, 0)): hammer(k, .50, 1.4, BRASS * 1.1, OX)
        k.box((-L / 2 - .1, 0, -dp / 2 - .06), (L / 2 + .1, h + .02, dp / 2 + .06)); y = h + .015; k.spot('counter', (.1, y, 0))
        # on it: a sword on a cushion, scales, the ledger, a stack of coins, a lantern
        with k.at((-.62, y, .04), yaw=7): k.cushion(.95, .26, .07, 'damask', OX * 1.5, piping=BRASS)
        with k.at((-.90, y + .082, .05), yaw=5, pitch=-90): sword(k, .74, .058, 1, STEEL * 1.1, BRASS * 1.2, OX)
        with k.at((.62, y, -.02), yaw=-12):
            k.lathe([(0, 0), (.085, 0), (.09, .012), (.06, .03), (.016, .05), (.012, .10), (.017, .20), (.011, .30), (.016, .37), (0, .39)], 'metal', 18, BRASS); k.tube([(-.17, .345, 0), (-.08, .375, 0), (0, .37, 0), (.08, .365, 0), (.17, .325, 0)], [.005, .007, .010, .007, .005], 'metal', 8, tint=BRASS)
            for sx, yy in ((-1, .345), (1, .325)):
                for a in (0, 2.1, 4.2): k.tube([(sx * .17, yy, 0), (sx * .17 + .06 * np.cos(a), yy - .19, .06 * np.sin(a))], .0015, 'metal', 4, n=2, tint=BRASS)
                with k.at((sx * .17, yy - .205, 0)): k.lathe([(0, 0), (.04, .003), (.066, .018), (.068, .020), (.063, .021), (.04, .008), (0, .005)], 'metal', 18, BRASS, flip=None); (ore(k, (0, .03, 0), .028, 0) if sx < 0 else [k.lathe([(0, .006 + j * .022), (.016 - j * .003, .006 + j * .022), (.016 - j * .003, .026 + j * .022), (0, .026 + j * .022)], 'metal', 12, BRASS) for j in range(2)])
        with k.at((.08, y, .04), yaw=14): openbook(k, (0, 0, 0), s=.85)
        for i, (a, b, n_) in enumerate(((1.02, .14, 6), (1.07, .19, 3), (.98, .20, 2))):
            for j in range(n_): k.lathe([(0, 0), (.013, 0), (.014, .001), (.014, .003), (0, .003)], 'metal', 12, BRASS * 1.5) if False else k.tube([(a + k.u(-.001, .001), y + j * .0042, b), (a + k.u(-.001, .001), y + j * .0042 + .0036, b)], .0145, 'metal', 12, n=2, tint=BRASS * 1.5)
        lantern(k, (1.28, y, -.14), 1.25, SOOT * 1.6, power=13)
        for i, (kk, x) in enumerate(((0, -1.2), (1, -.95), (2, -.70))): ore(k, (x + .05, .50, -.13), .07, kk); ore(k, (x - .06, .49, -.17), .05, kk)
        ingots(k, (.2, .468, -.17), 7, STEEL * .8, 10); ingots(k, (.62, .468, -.17), 6, COPPER * 1.2, -8); basket(k, (1.05, .47, -.16), .13, .14, None, handle=False) if False else None


def weaponwall(k):
    """Everything they are proud of, on boards along the left wall."""
    x = -W + .05
    for z0, z1, y0, y1 in ((-1.52, 1.52, .62, 3.55),):                           # the great board between the windows
        n = 11
        for i in range(n): z = z0 + (i + .5) * (z1 - z0) / n; k.board((x + .02, y0 + k.u(0, .03), z), (x + .02, y1 - k.u(0, .05) - .30 * abs(i - 5) / 5, z), (z1 - z0) / n - .006, .035, 'oldwood', up=(1, 0, 0), tint=OAK * k.u(.62, .82), step=.25, cross=1)
        for y in (y0 + .16, 1.95, y1 - .52): strap(k, [(x + .038, y, z0 - .03), (x + .038, y, z1 + .03)], .075, .010, BLACK * 1.2, 15, (1, 0, 0))
    X = x + .085; peg = lambda y, z: k.tube([(x + .03, y, z), (X + .015, y + .012, z), (X + .03, y + .03, z)], .008, 'metal', 6, n=8, tint=BRASS, tips=True)
    def hung(y, z, roll, f):
        with k.at((X, y, z), yaw=90, roll=roll): f()
    H = flamemark(.62, .62)
    with k.at((x + .042, 2.42, 0), yaw=90): k.relief(.60, .60, H * 1.2, 'metal', BRASS * .95, res=.007, keep=.5, cut=.002, gloss=1.4)
    for i, a in enumerate((-64, -42, -20, 20, 42, 64)):                          # a fan of swords over the mark
        d = A(0, np.cos(np.radians(a)), -np.sin(np.radians(a))); p = A(X, 2.42, 0) + d * .46; hung(p[1], p[2], 90 + a, lambda: sword(k, .62 + .05 * (i % 3), .046 + .006 * (i % 2), i % 4, [STEEL, BLUED, STEEL * 1.1][i % 3], [BRASS, SILVER, COPPER][i % 3], WRAPS[i % 5]))
    rows = [(-1.28, lambda: sword(k, 1.08, .064, 2, STEEL, BRASS, OX)), (-.98, lambda: sword(k, .86, .058, 3, BLUED * 1.1, COPPER * 1.2, HIDE, curve=.10)), (1.0, lambda: sword(k, .92, .070, 0, STEEL * 1.05, SILVER, WRAPS[2])), (1.30, lambda: sword(k, 1.10, .060, 2, BLUED, BRASS, WRAPS[3]))]
    for z, f in rows: hung(1.98, z, -90, f); [peg(2.10, z + s * .06) for s in (-1, 1)]
    for z, f in ((-.62, lambda: axe(k, .78, 1.1, tint=STEEL)), (.62, lambda: axe(k, .78, 1.0, True, BLUED * 1.15, OX))): hung(1.02, z, 90, f); [peg(1.58, z + s * .05) for s in (-1, 1)]
    for z, f in ((-.26, lambda: mace(k, .70)), (.0, lambda: maul(k, .98, 1.)), (.30, lambda: mace(k, .66, BLUED * 1.2))): hung(.98, z, 90, f); [peg(1.40, z + s * .045) for s in (-1, 1)]
    # low chests of drawers under it and the windows, with ingots and ore on their tops
    with k.at((-W + .27, FLOOR, 0), yaw=90):
        L = 7.3; h = .60; k.board((-L / 2, h - .025, 0), (L / 2, h - .025, 0), .56, .055, 'oldwood', wear=1.7, tint=OAK * .85, cross=4); k.block((0, .05, -.03), (L - .06, .10, .42), 'oldwood', tint=OAK * .4); m = 9
        for i in range(m):
            x_ = -L / 2 + (i + .5) * L / m; w = L / m; k.block((x_ - w / 2 + .02, .32, 0), (.045, .50, .48), 'oldwood', along=1, tint=OAK * .7)
            if i % 3 == 1:                                                      # an open bin with ore
                k.block((x_, .19, .22), (w - .06, .22, .035), 'oldwood', tint=OAK * .8); k.block((x_, .30, -.22), (w - .04, .5, .03), 'oldwood', tint=OAK * .3); k.block((x_, .16, 0), (w - .06, .20, .40), 'oldwood', tint=OAK * .3, cross=0)
                for _ in range(16): ore(k, (x_ + k.u(-.28, .28), .29 + k.u(0, .06), k.u(-.14, .17)), k.u(.045, .075), (i // 3) % 3)
            else:
                for j in range(2): y = .20 + j * .23; k.block((x_, y, .235), (w - .065, .215, .035), 'oldwood', tint=OAK * k.u(.75, .95), wear=1.4, cross=2); strap(k, [(x_ - .27, y, .255), (x_ - .19, y, .255)], .20, .006, BLACK * 1.2, 0); strap(k, [(x_ + .19, y, .255), (x_ + .27, y, .255)], .20, .006, BLACK * 1.2, 0); k.tube([(x_ + .035 * np.cos(q), y - .01 + .035 * np.sin(q), .272) for q in np.linspace(0, 6.28, 15)], .006, 'metal', 6, tint=BRASS, caps=False)
        k.box((-L / 2, 0, -.28), (L / 2, h, .28))
        for x_, n_, t in ((-3.3, 14, STEEL * .8), (-2.95, 8, COPPER * 1.25), (-2.55, 5, BRASS * 1.5), (-2.05, 11, BLUED * 1.1), (2.0, 12, COPPER * 1.2), (2.45, 17, STEEL * .75), (3.3, 8, BLUED * 1.2)): ingots(k, (x_, h + .005, -.04), n_, t, k.u(-12, 12), 1.15)
        lantern(k, (2.90, h, -.02), 1.5, SOOT * 1.6, power=14); lantern(k, (-1.62, h, .02), 1.3, SOOT * 1.6, power=8)
        for i, x_ in enumerate((-.55, -.2, .2, .55)):                            # daggers on a stand
            with k.at((x_, h + .10, .02), yaw=0, pitch=-62, roll=90): sword(k, .30, .036, (i * 3) % 4, STEEL if i % 2 else BLUED * 1.2, BRASS, WRAPS[i], 0)
        for yy, zz in ((h + .05, .06), (h + .12, -.06)): k.block((0, yy, zz), (1.5, .10, .03), 'oldwood', tint=OAK * .8)


def backbench(k):
    """Along the back: a bench with the finishing work, tools over it, plans on the wall."""
    with k.at((-2.35, FLOOR, -D + .36)):
        L, h = 4.2, .92; k.board((-L / 2, h - .045, 0), (L / 2, h - .045, 0), .70, .09, 'oldwood', wear=2., tint=OAK * .85, cross=5, step=.10)
        for x in (-L / 2 + .16, 0, L / 2 - .16):
            for z in (-.24, .24): k.board((x, 0, z), (x, h - .08, z), .12, .12, 'oldwood', up=(0, 0, 1), wear=1.9, tint=OAK * .75)
            k.board((x, .30, -.28), (x, .30, .28), .08, .07, 'oldwood', tint=OAK * .7)
        k.board((-L / 2 + .1, .36, 0), (L / 2 - .1, .36, 0), .54, .035, 'oldwood', tint=OAK * .7, cross=3); k.box((-L / 2, 0, -.35), (L / 2, h, .36))
        for i, x in enumerate((-1.75, -1.25, -.55)): cask(k, (x, .38, -.02), .17, .36, OAK * k.u(.8, 1.), False, 3)
        with k.at((.55, .38, 0), yaw=5): [k.block((0, .02 + .20 * (q > 1), (.20 if q % 2 else -.20)) if q < 2 else (0, .28, (.20 if q % 2 else -.20)), (.7, .16, .025), 'oldwood', tint=OAK * .8) for q in range(4)]; [k.block((s * .34, .17, 0), (.03, .34, .42), 'oldwood', tint=OAK * .75, along=1) for s in (-1, 1)]; coals(k, (0, .12, 0), .30, .17, .16, 90, lambda u: 0., (.03, .055))
        ingots(k, (1.45, .38, .02), 21, SOOT * 1.8, 4, 1.2)
        # a vise with a hilt in it
        with k.at((1.55, h, .24)):
            k.block((0, .03, -.02), (.17, .06, .20), 'metal', tint=SOOT * 1.3, along=2, r=.012, cross=2); k.block((0, .12, -.035), (.18, .15, .055), 'metal', tint=SOOT * 1.5, along=1, r=.014, cross=2); k.block((0, .12, .055), (.18, .15, .050), 'metal', tint=SOOT * 1.5, along=1, r=.014, cross=2); k.tube([(0, .07, .06), (0, .07, .22)], .016, 'metal', 10, tint=SOOT * 1.8); k.tube([(-.10, .03, .21), (.08, .11, .21)], .007, 'metal', 8, tint=STEEL, tips=True); [k.ball((a, b, .21), .013, 'metal', 1, STEEL) for a, b in ((-.10, .03), (.08, .11))]
            with k.at((0, .24, .010), roll=90): blade(k, .62, .055, x0=-.06, tint=STEEL * 1.1); 
        # a finished blade among shavings, files, jars, a lamp, a half-made hilt
        with k.at((.40, h + .012, .10), yaw=5, pitch=-90): sword(k, .80, .062, 1, STEEL * 1.15, BRASS * 1.2, WRAPS[2])
        for i in range(6):
            with k.at((-.62 + i * .055, h + .01, .12 + .01 * (i % 2)), yaw=88 + k.u(-5, 5)): k.tube([(-.10, 0, 0), (0, 0, 0)], [.013, .010], 'oldwood', 8, tint=k.pick([OAK, OX * 1.5, HIDE * 1.4]), tips=True); k.block((.09, 0, 0), (.18, .005, .016 + .004 * (i % 3)), 'metal', tint=STEEL * .8, r=.001)
        for i in range(5): jar(k, (-1.95 + i * .15, h, -.20 + .03 * (i % 2)), .052, .11 + .03 * (i % 3), k.pick([CLAY, A(.34, .38, .42), CREAM * .8, OX * 1.7]), 'cloth')
        with k.at((-1.55, h, .12), yaw=-9):                                     # drawings under a hammer
            for i in range(3): V = np.stack(np.meshgrid(np.linspace(-.24, .24, 9), np.linspace(-.17, .17, 7)), -1); q = np.dstack([V[..., 0], .004 + i * .003 + .030 * np.clip((V[..., 0] - .12) / .12, 0, 1) ** 2 * (i + 1) * .6, V[..., 1]]); [k.at((i * .03, 0, i * .02), yaw=i * 11).__enter__() for _ in ()]; k.sheet(q + [i * .05, 0, i * .02], 'parchment', tint=(.5, .46, .40), thick=.001)
            for a, b, c, d in ((-.16, -.02, .14, -.02), (-.16, .01, .14, .01), (.14, -.02, .18, -.005), (.14, .01, .18, -.005), (-.10, -.07, -.10, .06), (-.18, -.02, -.18, .01)): k.block(((a + c) / 2 + .1, .0125, (b + d) / 2 + .04), (max(abs(c - a), .004), .001, max(abs(d - b), .004)), 'oldwood', tint=(.12, .08, .08), r=.0003, cross=0)
            with k.at((-.12, .035, .10), yaw=30, pitch=90): hammer(k, .26, .8, STEEL)
        lantern(k, (-.98, h, -.17), 1.4, SOOT * 1.6, power=14); lantern(k, (1.92, h, -.15), 1.2, SOOT * 1.6, power=7)
        # tools over the bench, on rails between the windows
        zz = -.36 + .115
        for cx in (.50,):
            for j in range(7): x = cx - .72 + (j + .5) * 1.44 / 7; k.board((x, 1.34 + k.u(0, .03), zz - .03), (x, 2.72 - k.u(0, .04), zz - .03), .20, .035, 'oldwood', up=(0, 0, 1), tint=OAK * k.u(.70, .92), step=.25, cross=1)
            for y in (1.62, 2.60): strap(k, [(cx - .75, y, zz - .012), (cx + .75, y, zz - .012)], .06, .009, BLACK * 1.2, 13)
            lantern(k, (cx + .02, 1.055 - .135, .20), .9, BRASS, power=8)
            for i in range(9):
                x = cx - .62 + i * .155; k.tube([(x, 2.55, zz), (x, 2.555, zz + .045), (x, 2.58, zz + .055)], .006, 'metal', 6, n=7, tint=SOOT * 1.5)
                with k.at((x, 2.36 if i % 3 else 2.28, zz + .04), roll=-90):
                    if i % 3 == 0: tongs(k, .58 + .04 * (i % 2), SOOT * (1.2 + .2 * (i % 2)), .030, i % 2)
                    else: hammer(k, .36 + .05 * (i % 4 == 1), 1. + .3 * (i % 2), SOOT * (1.3 + .4 * (i % 2)), WRAPS[i % 5])
            for i in range(6):
                with k.at((cx - .56 + i * .225, 1.50, zz + .03)): horseshoe(k, .058, SOOT * (1.2 + .25 * (i % 3)))
    # drawings of blades pinned up right of the middle window
    for i, (x, y, w, h, r) in enumerate(((1.42, 2.35, .50, .66, -3), (1.98, 2.55, .42, .30, 4), (2.02, 2.12, .40, .34, -5))):
        with k.at((x, y, -D + .075), roll=r):
            V = np.stack(np.meshgrid(np.linspace(-w / 2, w / 2, 9), np.linspace(h / 2, -h / 2, 9)), -1); k.sheet(np.dstack([V, .006 + .030 * np.clip((-V[..., 1] - h * .28) / h, 0, 1) + .006 * np.sin(V[..., 0] * 9)]), 'parchment', tint=(.50, .45, .39), thick=.001)
            ink = (.10, .07, .07); line = lambda a, b, c, d, t=.004: k.board((a * w, b * h, .0115), (c * w, d * h, .0115), t, .001, 'oldwood', up=(0, 0, 1), tint=ink, r=.0003, cross=0)
            if i == 0: [line(*q) for q in ((-.10, -.18, -.10, .28), (.10, -.18, .10, .28), (-.10, .28, 0, .42), (.10, .28, 0, .42), (-.28, -.18, .28, -.18), (-.03, -.18, -.03, -.36), (.03, -.18, .03, -.36), (0, -.12, 0, .30), (.30, -.18, .30, .42), (.26, .42, .34, .42))]
            else: [line(-.3, q, .3 - .2 * (j % 2), q, .003) for j, q in enumerate((.3, .18, .06, -.06, -.18))]
            for sx in (-1, 1): k.ball((sx * w * .42, h * .44, .012), .009, 'metal', 1, BRASS)
    # Juno's shelf in the back corner: glass blown in the same fire
    with k.at((3.66, 0, -D + .24)):
        k.board((-.72, 1.50, 0), (.72, 1.50, 0), .30, .045, 'oldwood', wear=1.7, tint=OAK * .85); [brace(k, (sx * .55, 1.22, -.12), (sx * .55, 1.47, .10), (0, -.02, -.01), .022, 'oldwood', OAK * .8) for sx in (-1, 1)]; hues = [hexc(c) for c in ('ffb45c', '7fd0c0', 'e2747a', '8fb0ee', 'f3dc8a', 'b48ae0')]
        for i in range(8):
            x = -.60 + i * .17; r = k.u(.045, .070)
            with k.at((x, 1.523, .02 * (i % 2))), k.surface('glass'): k.lathe([(0, .0), (r * .5, .002), (r * .96, r * .55), (r, r), (r * .8, r * 1.6), (r * .34, r * 1.95), (r * .24, r * 2.5), (r * .42, r * 2.75)], 'glaze', 20, hues[i % 6], flip=None, gloss=1.4, emit=.3)
        for i, (x, l) in enumerate(((-.56, .55), (-.18, .85), (.22, .62), (.58, .95))):
            k.tube([(x, 3.3, .22), (x, 3.3 - l + .06, .22)], .002, 'linen', 4, n=2, tint=(.4, .33, .25))
            with k.at((x, 3.3 - l, .22)), k.surface('glass'): k.ball((0, 0, 0), .062 + .012 * (i % 2), 'glaze', 3, hues[(i * 2 + 1) % 6], gloss=1.6, emit=.35)
        k.board((-.75, 3.32, .22), (.75, 3.32, .22), .05, .05, 'oldwood', tint=OAK * .7)
        for i, x in enumerate((-.88, -.96, -1.05)): k.tube([(x, FLOOR + .01, .40 + .04 * i), (x + .05, 1.55, -.06)], .010, 'metal', 8, tint=SOOT * 1.8); k.tube([(x + .034, 1.05, .10), (x + .044, 1.38, 0)], .015, 'oldwood', 8, tint=OAK)
        k.spot('glass', (0, 1.6, .1)); lantern(k, (.62, 1.523, .06), 1.0, BRASS, power=8)


def grindstone(k):
    with k.at((.42, FLOOR, -2.95), yaw=90):
        for sz in (-1, 1): k.board((-.48, .02, sz * .17), (.0, .62, sz * .12), .09, .07, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .8); k.board((.48, .02, sz * .17), (.0, .62, sz * .12), .09, .07, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .8); k.board((-.36, .20, sz * .16), (.36, .20, sz * .16), .06, .05, 'oldwood', tint=OAK * .7); k.ball((0, .64, sz * .165), (.04, .04, .025), 'metal', 1, SOOT * 1.5)
        with k.group('Wheel', (0, .64, 0)), k.at((0, .64, 0), pitch=90): k.lathe([(0, -.055), (.30, -.055), (.328, -.048), (.335, 0), (.328, .048), (.30, .055), (0, .055)], 'stone', 40, (.50, .46, .42)); k.block((0, 0, 0), (.09, .16, .09), 'walnut', along=1, tint=OAK * .7); [k.ball((q * .20, .058, 0), (.012, .004, .012), 'metal', 1, SOOT) for q in (-1, 1)]
        k.board((-.55, .08, .02), (.25, .10, .02), .11, .03, 'oldwood', tint=OAK * .8, round=(.03, .03)); k.box((-.50, 0, -.22), (.50, .95, .22))
        with k.at((0, 1.42, 0)): k.lathe([(.0, -.10), (.035, -.10), (.05, -.05), (.05, .05), (.053, .055), (.044, .05), (.042, -.045), (0, -.085)], 'metal', 16, COPPER * 1.2, flip=None); k.tube([(-.05, .04, 0), (0, .16, 0), (.05, .04, 0)], .003, 'metal', 5, tint=COPPER)
        chain(k, (0, 1.58, 0), (0, 4.10, 0), .013, .003)


def halves(k, dark):
    """Two halves of one boulder leaning apart."""
    for sx in (-1, 1):
        P, F = ico(4); r = A(.50, .72, .46); g = 1 + .14 * noise3(P, 71, 1.6) + .06 * noise3(P, 72, 4.) + .02 * noise3(P, 73, 11.)
        for q in range(1, 9): d = unit(np.random.default_rng(q + 5).normal(size=3)); g = np.minimum(g, .93 / np.maximum(P @ d, .2))
        V = P * g[:, None] * r; jag = .035 * noise3(V, 74, 4.) + .015 * noise3(V, 75, 12.); inner = sx * V[:, 0] < jag; V[:, 0] = np.where(inner, sx * np.abs(jag), V[:, 0]); V[:, 1] = np.maximum(V[:, 1], -.60)
        glow = np.where(inner, np.clip(.35 + .65 * np.clip(noise3(V, 76, 5.) + .2, 0, 1), 0, 1) * np.clip(1.15 - np.linalg.norm(V[:, 1:] / [.75, .50], axis=1), .15, 1), 0); vein = np.exp(-(noise3(V, 77, 2.6) / .045) ** 2) * (~inner); em = np.clip(glow + vein * .55, 0, 1)
        t = lerp(dark * (1 + .25 * noise3(V, 78, 3.)[:, None]), hexc('9a7bff'), np.clip(em * 1.2, 0, 1)[:, None]); uv = np.where(inner[:, None], V[:, [2, 1]], np.c_[np.arctan2(V[:, 2], sx * V[:, 0] + .3) * .5, V[:, 1]])
        with k.at((sx * .16, .82, 0), roll=-sx * 9): k.add(V, F, uv, 'stone', np.clip(t, 0, 1), flip=None, crease=40., emit=em, sway=.5 * em, gloss=1.3)


def splitstone(k):
    """The stone of the Wall that the great crescent split, still alight inside."""
    c = A(4.12, 0, 3.02); dark = A(.23, .22, .27)
    with k.at((c[0], FLOOR, c[2]), yaw=-135):                                     # its open side looks at the door and the room
        k.lathe([(0, 0), (.72, 0), (.74, .05), (.70, .12), (.62, .14), (0, .14)], 'stone', 11, (.46, .44, .45), crease=25., wob=.03); k.lathe([(.60, .14), (.62, .17), (.55, .24), (0, .24)], 'stone', 11, (.42, .41, .43), crease=25., wob=.03)
        with k.group('Stone', (0, .8, 0)): halves(k, dark)
        with k.at((.0, .62, .10), yaw=0, roll=90): k.block((0, 0, 0), (.1, .05, .05), 'metal', tint=SOOT, cross=0)
        with k.at((0, .36, .06), yaw=90, roll=90): axe(k, 1.55, 1.75, True, BLUED * 1.35, OX)                 # the axe that did it, standing in the gap
        for i in range(9): a = k.u(0, 6.28); k.ball((np.cos(a) * k.u(.42, .62), .16, np.sin(a) * k.u(.40, .60)), k.u(.02, .05), 'stone', 1, lerp(dark, hexc('9a7bff'), .35 * (i % 2)), cut=.6, emit=.35 * (i % 2))
        k.spot('stone', (0, .9, .2)); k.box((-.62, 0, -.62), (.62, 1.4, .62)); [k.lamp((dx, y, dz), (1, 1, 1), e, kind='magic', size=.12) for dx, y, dz, e in ((0, 1.0, .42, 9), (0, .55, .40, 9), (0, 1.55, .0, 6))]
        Q = [A(np.cos(q), 0, np.sin(q)) * .92 for q in np.radians([15, 62, 118, 165])]
        for p in Q: k.lathe([(0, 0), (.07, 0), (.075, .02), (.03, .05), (.02, .10), (.018, .70), (.03, .74), (0, .80)], 'metal', 12, BLACK * 1.6) if False else None
        for p in Q:
            with k.at(p): k.lathe([(0, 0), (.075, 0), (.078, .02), (.032, .05), (.020, .10), (.017, .66), (.030, .70), (.034, .735), (.022, .77), (0, .785)], 'metal', 12, BLACK * 1.8)
        for a, b in zip(Q[:-1], Q[1:]): chain(k, a + [0, .68, 0], b + [0, .68, 0], .018, .0045, SOOT * 1.3, .13)


def corner(k):
    """Front left: casks of plain blades, a bench to wait on."""
    for (x, z), n in (((-4.55, 3.55), 8), ((-1.62, 3.72), 7)):
        cask(k, (x, FLOOR, z), .25, .66); k.box((x - .26, 0, z - .26), (x + .26, .8, z + .26))
        for i in range(n):
            a = i * 2.4; d = A(np.cos(a), 0, np.sin(a)); tilt = k.u(5, 12)
            with k.at(A(x, FLOOR + .92 + k.u(-.05, .08), z) + d * .13, yaw=-np.degrees(a)), k.at(roll=-90 - tilt): (sword(k, .72, .050, i % 4, [STEEL, STEEL * .9, BLUED * 1.1][i % 3], [BRASS, SILVER * .8, COPPER][i % 3], WRAPS[i % 5]) if i % 4 != 3 else haft(k, .95))
    with k.at((-3.05, FLOOR, 3.80)):
        k.board((-.68, .44, 0), (.68, .44, 0), .36, .06, 'oldwood', wear=2., tint=OAK * .85, cross=4, round=(.06, .06)); [k.board((sx * .52, 0, dz), (sx * .48, .42, dz * .6), .07, .07, 'oldwood', up=(0, 0, 1), tint=OAK * .7) for sx in (-1, 1) for dz in (-.14, .14)]; k.box((-.68, 0, -.18), (.68, .5, .18))
    with k.at((-2.62, FLOOR + .475, 3.80), yaw=20): k.cushion(.36, .32, .08, 'damask', OX * 1.4, piping=BRASS)


def polearms(k):
    """By the door, on the front wall: spears and halberds in a rack, two blades over each side window."""
    with k.at((-2.42, 0, D - .10), yaw=180):
        for y in (.62, 1.98): k.board((-.62, y, .03), (.62, y, .03), .12, .10, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .8)
        for i in range(6):
            x = -.50 + i * .20; l = 2.45 + .14 * (i % 3)
            with k.at((x, .55, .10), roll=90 + k.u(-1, 1)): k.tube([(-.42, 0, 0), (l * .5, .008, 0), (l - .3, 0, 0)], .016, 'oldwood', 10, n=12, tint=OAK * k.u(.85, 1.1)); k.tube([(l - .42, 0, 0), (l - .24, 0, 0)], .021, 'metal', 10, n=3, tint=[BRASS, SOOT, SILVER][i % 3])
            with k.at((x, .55 + l - .26, .10), roll=90): blade(k, .34, .085, tip=.55, tint=STEEL if i % 2 else BLUED * 1.2, belly=.4, fuller=False)
            if i % 3 == 1:
                with k.at((x, .55 + l - .42, .10)): slabwise(k, A([(.0, -.05), (.10, -.12), (.19, -.05), (.20, .06), (.10, .10), (0, .05)]), .02, .002, tint=STEEL, gloss=1.4); slabwise(k, A([(0, -.03), (0, .03), (-.13, .0)]), .02, .003, tint=STEEL, soft=False)
        k.box((-.66, 0, -.05), (.66, 2.0, .16))
    for z in (-2.25, 2.25):                                                      # shields with crossed blades high on the left wall
        with k.at((-W + .07, 3.62, z), yaw=90):
            for s in (-1, 1):
                with k.at((-s * .30, -.13, .03), roll=90 - s * 66 + 0): sword(k, .66, .052, 0 if z < 0 else 2, STEEL, BRASS, OX)


def overhead(k):
    """An iron ring of lamps, banners, chains with work hanging from them."""
    with k.at((-1.35, 3.02, .35)):
        a = np.linspace(0, 2 * np.pi, 49); k.sweep(np.c_[np.cos(a) * .62, a * 0, np.sin(a) * .62], A([(-.008, -.035), (.008, -.035), (.008, .035), (-.008, .035)]), 'metal', (0, 1, 0), BLACK * 1.5, crease=40.)
        for i in range(6):
            q = i * np.pi / 3; d = A(np.cos(q), 0, np.sin(q)); lantern(k, d * .62 + [0, .035, 0], 1.15, SOOT * 1.8, power=12); k.tube([d * .62, d * .30 + [0, -.03, 0], [0, 0, 0]], .009, 'metal', 6, n=8, tint=BLACK * 1.5)
            if i % 2 == 0: chain(k, d * .62 + [0, .03, 0] - d * .06, (0, .98, 0), .014, .0034)
        k.ball((0, 0, 0), .05, 'metal', 2, BRASS); chain(k, (0, .98, 0), (.15, 1.12, -.35), .018, .004)
    for x, z in ((1.2, 2.2), (1.2, -2.6), (-3.55, -1.7)): chain(k, (x, 4.08, z), (x, 3.62, z), .014, .0034); lantern(k, (x, 3.24, z), 1.5, SOOT * 1.7, power=16)
    # shoes along the beam nearest the door, a hook with a finished pair of blades
    for i in range(9):
        with k.at((-1.2 + .135, 4.18, 1.35 + i * .27), yaw=90): horseshoe(k, .060, SOOT * (1.1 + .3 * (i % 3)))
    for i, z in enumerate((-.95, -.45, .85, 1.35)):
        k.tube([(1.2, 4.06, z), (1.2, 3.86, z), (1.24, 3.82, z), (1.2, 3.79, z)], .008, 'metal', 6, n=14, tint=SOOT * 1.4)
        with k.at((1.2, 3.62, z), yaw=k.u(-25, 25) + 90, roll=-90): (sword(k, .72, .052, i % 4, STEEL if i % 2 else BLUED * 1.1, BRASS, WRAPS[i]) if i != 2 else tongs(k, .7))
    for z, col in ((-1.95, OX * 1.7),):                                          # the house's banner, back wall
        with k.at((-1.83 + .0, 3.62, -D + .10)): pass
    for x in (-1.83,):
        n, m = 22, 13; u, v = np.meshgrid(np.linspace(-.42, .42, m), np.linspace(0, 1, n)); y = 4.02 - v * (1.42 - .30 * np.abs(u) / .42); P = np.dstack([x + u, y - .0, -D + .115 + .018 * np.sin(u * 17 + v * 2) * v]); k.sheet(P, 'damask', tint=OX * 1.55, thick=.002); k.tube([(x - .50, 4.03, -D + .115), (x + .50, 4.03, -D + .115)], .014, 'metal', 8, tint=BRASS); [k.ball((x + s * .51, 4.03, -D + .115), .024, 'metal', 2, BRASS) for s in (-1, 1)]
        with k.at((x, 3.42, -D + .142)): k.relief(.56, .56, flamemark(.56, .56) * .35, 'linen', hexc('e8b04c'), res=.008, keep=.5, cut=.0008)


def litter(k):
    """What a day's work leaves: scale round the stump, sacks of coal, a crate of scrap, blades waiting their turn."""
    ax, _, az = ANVIL
    for i in range(90):
        a = k.u(0, 6.283); q = .42 + abs(k.r.normal()) * .30; p = (ax + np.cos(a) * q, FLOOR + .004, az + np.sin(a) * q)
        with k.at(p, yaw=k.u(0, 360)): k.block((0, 0, 0), (k.u(.012, .034), .003, k.u(.008, .018)), 'metal', tint=SOOT * k.u(.7, 1.3), cross=0, step=1.)
    for x, z, h, y in ((2.72, 1.98, .46, 20), (2.36, 2.22, .38, -35)):
        with k.at((x, FLOOR, z), yaw=y):
            k.lathe([(0, 0), (.17, .0), (.215, .06), (.225, h * .5), (.20, h * .82), (.185, h * .93), (.215, h), (.205, h + .012), (.17, h * .95), (.10, h * .92), (0, h * .92)], 'linen', 26, (.27, .235, .20), wob=.09)
            for i in range(26): a = i * 2.4; q = .155 * np.sqrt(i / 26); k.ball((np.cos(a) * q, h * .99 + .07 * (1 - q / .16), np.sin(a) * q), (k.u(.022, .04),) * 3, 'stone', 1, A(.17, .165, .17) * k.u(.8, 1.4), lump=.2, f=9., gloss=1.6)
            k.box((-.2, 0, -.2), (.2, h, .2))
    for i in range(22): k.ball((2.5 + k.r.normal() * .26, FLOOR + .015, 1.72 + k.r.normal() * .16), (k.u(.012, .03),) * 3, 'stone', 1, A(.10, .09, .09) * k.u(.8, 1.4), lump=.2, f=9.)
    with k.at((.62, FLOOR, -1.62), yaw=-12):                                     # the scrap crate: offcuts, shoes, a snapped blade
        for y in (.07, .20):
            for s_ in (-1, 1): k.board((-.29, y, s_ * .20), (.29, y, s_ * .20), .115, .022, 'oldwood', up=(0, 0, 1), wear=2., tint=OAK * k.u(.7, .95)); k.board((s_ * .29, y, -.20), (s_ * .29, y, .20), .115, .022, 'oldwood', up=(1, 0, 0), wear=2., tint=OAK * k.u(.7, .95))
        k.block((0, .03, 0), (.56, .03, .38), 'oldwood', tint=OAK * .5)
        for i in range(14):
            with k.at((k.u(-.2, .2), .10 + .012 * i, k.u(-.12, .12)), yaw=k.u(0, 360), pitch=k.u(60, 120), roll=k.u(-14, 14)): [lambda: horseshoe(k, .062, SOOT * 1.6), lambda: k.block((0, 0, 0), (k.u(.12, .3), .022, .022), 'metal', tint=SOOT * k.u(1.2, 2.)), lambda: blade(k, .30, .05, tint=STEEL * .6, tip=.4)][i % 3]()
        k.box((-.31, 0, -.22), (.31, .34, .22))
    for i in range(3):                                                          # rough blades leaning on the hearth's end, still black
        with k.at((2.98 - .02 * i, FLOOR + .02, 1.02 + .17 * i), roll=77 + 2 * i): blade(k, .74, .058, tint=SOOT * (1.5 + .4 * i), fuller=False)


def heap(k, things, y=.014):
    """Work laid down side by side and half over itself: (kind, x, z, turn) each."""
    for i, (j, x, z, a) in enumerate(things):
        with k.at((x, y + .009 * i, z), yaw=a, pitch=-90):
            if j == 'blank': blade(k, .62, .078, t=.016, tint=SOOT * 1.7, x0=-.30, fuller=False, tip=.2); k.block((-.36, 0, 0), (.14, .026, .013), 'metal', tint=SOOT * 1.3)
            elif j == 'sword': sword(k, .74, .064, i % 4, STEEL * 1.05, [BRASS, COPPER][i % 2], WRAPS[i % 5])
            elif j == 'axe': axe(k, .46, .95, False, STEEL * .95, WRAPS[i % 5])
            elif j == 'tongs': tongs(k, .52)
            elif j == 'hammer': hammer(k, .36, 1.05, SOOT * 1.7, WRAPS[i % 5])
            else: k.block((0, 0, 0), (.42, .030, .030), 'metal', tint=SOOT * 1.7, r=.004)


def finishing(k):
    """A heavy bench out on the floor where blades get their edge and their grip, never cleared; heaps on the other benches."""
    with k.at((-1.05, FLOOR, -1.72), yaw=-7):
        for i in range(3): k.board((-.80, .80, -.25 + i * .25), (.80, .80, -.25 + i * .25), .245, .10, 'oldwood', wear=2.6, tint=OAK * k.u(.72, .95), cross=4, step=.10)
        for x in (-.66, .66):
            for z in (-.26, .26): k.limb([(x * 1.06, 0, z * 1.1), (x, .40, z), (x, .76, z * .95)], [.075, .064, .068], 12, tint=OAK * .8, ridge=.05, mat='oldwood')
            k.board((x, .22, -.30), (x, .22, .30), .09, .07, 'oldwood', tint=OAK * .7)
        k.board((-.74, .28, 0), (.74, .28, 0), .42, .04, 'oldwood', wear=2., tint=OAK * .65, cross=3); k.box((-.82, 0, -.40), (.82, .86, .40))
        with k.at((-.25, .855, -.02)): heap(k, [('blank', .02, -.17, 3), ('blank', .05, -.06, -4), ('sword', .0, .07, 5), ('tongs', -.02, -.02, -38)])
        with k.at((.46, .855, .06)): heap(k, [('hammer', .0, .06, 62), ('axe', -.06, -.10, 12)])
        with k.at((0, .30, 0)): heap(k, [('bar', -.35, -.08, 2), ('bar', -.34, .0, -3), ('bar', -.36, .08, 1), ('blank', .28, .02, 8)])
        # a rag thrown over the corner, a whetstone in its puddle, a horn cup of oil
        u, v = np.meshgrid(np.linspace(-.17, .17, 14), np.linspace(0, .46, 16)); y = np.where(v < .16, .858 + .012 * np.sin(u * 40 + v * 30), .858 - (v - .16)); z = np.where(v < .16, .24 + v, .40 + .018 * np.sin(u * 32) * (v - .1) * 5)
        k.sheet(np.dstack([u - .56, y, z]), 'linen', tint=OX * 1.1, thick=.004)
        with k.at((.18, .858, .24), yaw=14): k.block((0, .02, 0), (.21, .04, .065), 'cutstone', tint=(.42, .44, .46), r=.008, cross=2)
        with k.at((.66, .858, -.20)): k.lathe([(0, 0), (.040, 0), (.046, .07), (.044, .10), (.037, .10), (.036, .06), (0, .05)], 'wax', 18, HIDE * 1.2, flip=None, gloss=.8)
        lantern(k, (.68, .858, .14), .95, SOOT * 1.7, power=8)
    with k.at((-3.15, FLOOR + .925, -D + .34)): heap(k, [('blank', 0, -.10, -6), ('sword', .02, .08, 4), ('hammer', .05, .0, 50)])
    with k.at((-1.45, FLOOR + .925, -D + .22)): heap(k, [('axe', -.05, .0, 20), ('tongs', .1, .05, -12)])
    # shavings and offcuts under it all
    for i in range(46):
        with k.at((-1.05 + k.r.normal() * .75, FLOOR + .004, -1.6 + k.r.normal() * .55), yaw=k.u(0, 360)): k.block((0, 0, 0), (k.u(.02, .06), .004, k.u(.006, .016)), 'metal' if i % 3 else 'oldwood', tint=SOOT * k.u(1., 2.) if i % 3 else OAK * 1.3, cross=0, step=1.)


def make(k):
    shell(k); hearth(k); bellows(k); anvil(k); trough(k); counter(k); weaponwall(k); backbench(k); grindstone(k); splitstone(k); corner(k); polearms(k); overhead(k); litter(k); finishing(k)
    age(k, soot=[((4.4, 1.2, .1), 1.7, .60), ((3.2, .05, .1), 1.4, .12), ((2.2, .5, -1.62), .8, .25)], path=((0, 4.1), (0, 2.6), (-.4, 1.0), (1.4, 1.0), (1.2, -1.0), (-1.6, -2.6)))
    k.spot('keeper', (-2.05, FLOOR, 1.02)); k.spot('smith', (ANVIL[0], FLOOR, ANVIL[2] + .72))
