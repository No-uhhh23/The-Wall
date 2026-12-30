"""The inside of the Wallstone Armory, middle of the floor at the origin, +Z out
of the front door: a keep's hall two floors high with a gallery along the back and
the left. Brannoc's counter and the wall of shields left, the first warden's harness
in the middle of the back between the mail bench and the fire, suits under the stair
on the right, and out on the floor the practice arm one can hold a shield against."""
from armouring import *
OAK = OAK * 1.4

FL, UP = FLOOR, 3.95                 # the hall's floor and the gallery's
W, D, WU, DU, TOP = 4.64, 3.64, 5.09, 4.09, 6.80       # inner faces below and above (the upper walls stand further out)
WINDOWS = [('front', -3.333), ('front', 3.333), ('back', 3.333), ('back', 0.), ('back', -3.333), ('right', 2.), ('right', -2.), ('left', -2.), ('left', 2.)]
UPPER = [('front', -3.633), ('front', 3.633), ('back', 3.633), ('back', 0.), ('back', -3.633), ('right', 2.225), ('right', -2.225), ('left', -2.225), ('left', 2.225)]
WW, WY, WH, UY, UH = .95, 1.976, 1.25, 5.51, 1.15
R, U = Room(W, D, 211, FL - .07, UP + .02, bulge=.012, cove=0), Room(WU, DU, 212, UP - .10, TOP, bulge=.014, cove=0)
GZ, GX = -1.85, -3.05                # the gallery's edges: along the back, along the left
STX, ST0, ST1 = 3.56, 2.95, GZ       # the stair: its open side, foot and head
ARM = A(2.0, 0, .62)                # the practice arm
CNT = (-2.72, 1.30, 2.5, .62, 1.02)  # the counter: middle x, z, length, depth, height
STONES = [A(.445, .425, .40), A(.425, .41, .392), A(.46, .437, .405), A(.41, .40, .388), A(.435, .418, .39)]


def holes(side, up=False):
    y, h = (UY, UH) if up else (WY, WH); return [(u - WW / 2 - .10, u + WW / 2 + .10, y - h / 2 - .10, y + h / 2 + .10) for s, u in (UPPER if up else WINDOWS) if s == side] + ([(-DW / 2 - .02, DW / 2 + .02, FL, DH + .02)] if side == 'front' and not up else [])
def grime(V):
    V = A(V).reshape(-1, 3); fire = np.exp(-(((V - [1.75, 2.0, -3.4]) / [.75, 1.0, .7]) ** 2).sum(1)); low = np.clip(.5 - V[:, 1], 0, .5) * .7
    return np.clip(1 - .62 * fire - low * (1 + .4 * noise3(V, 55, 1.3)), .2, 1)[:, None]


def courses(k, room, side, y0, y1, hs, seed, big=1., keep=None, tones=STONES):
    """Cut stones in courses, each a little proud of its mortar."""
    g = np.random.default_rng(seed); W_ = room.hd if side in ('left', 'right') else room.hw; y = y0; o = room.inward(side)
    while y < y1 - .05:
        h = min(g.uniform(.22, .36) * big * (1 if g.random() > .25 else .72), y1 - y); h = y1 - y if y1 - y - h < .12 else h; u = -W_ + .02 - g.uniform(0, .4); spans = [(-W_ + .02, W_ - .02)]
        for a, b, c, d in hs:
            if y + h > c + .02 and y < d - .02: spans = [q for s in spans for q in ((s[0], min(s[1], a)), (max(s[0], b), s[1])) if q[1] - q[0] > .04]
        while u < W_:
            l = g.uniform(.30, .85) * (1.3 if h > .30 else 1.) * big ** .5; lo, hi = u, u + l; u += l
            for a, b in spans:
                p, q = max(lo, a), min(hi, b)
                if q - p < .035 or keep and not keep((p + q) / 2, y + h / 2, g): continue
                n, m = max(4, int((q - p) / .19) + 3), 4; e = lambda n_, L: np.r_[0, .016 / L, np.linspace(.12, .88, n_ - 4) if n_ > 4 else [.5], 1 - .016 / L, 1]
                X, Y = np.meshgrid(p + .006 + (q - p - .012) * np.clip(e(n + 1, q - p), 0, 1), y + .006 + (h - .012) * np.clip(e(m + 1, h), 0, 1)); rim = np.zeros_like(X); rim[1:-1, 1:-1] = 1.; sd = int(g.integers(9999)); V0 = np.stack([X, Y, X * 0], -1).reshape(-1, 3)
                off = rim * (g.uniform(.014, .042) + .016 * noise3(V0 + [sd % 97, 0, 0], sd, 5.).reshape(X.shape) + .007 * noise3(V0, sd + 1, 13.).reshape(X.shape)); V = room.pt(side, X, Y, off - .004).reshape(-1, 3)
                F = quads(*X.shape); a_, b_, c_ = V[F[len(F) // 2]]; k.add(V, F, np.stack([X, -Y], -1).reshape(-1, 2), 'cutstone', tones[int(g.integers(5))] * g.uniform(.93, 1.06) * grime(V), flip=bool(np.cross(b_ - a_, c_ - a_) @ o < 0), crease=50.)
        y += h


def glazing(k, i, h, badge=False):
    """Iron bars and small thick panes in a deep stone opening; the hall's own blue and amber here and there."""
    iw, ih = WW - .10, h - .10; z = .12; nx, ny = 4, 5; X, Y = np.linspace(-iw / 2, iw / 2, nx + 1), np.linspace(-ih / 2, ih / 2, ny + 1)
    for sx in (-1, 1): k.board((sx * (WW / 2 - .03), -h / 2, z), (sx * (WW / 2 - .03), h / 2, z), .07, .07, 'oldwood', up=(0, 0, 1), tint=CHAR * 1.8, step=.3, cross=1)
    for sy in (-1, 1): k.board((-WW / 2, sy * (h / 2 - .03), z), (WW / 2, sy * (h / 2 - .03), z), .07, .075, 'oldwood', up=(0, 0, 1), tint=CHAR * 1.8, step=.3, cross=1)
    for x in X[1:-1]: k.block((x, 0, z), (.014, ih, .024), 'metal', tint=SOOT, along=1, step=.4, cross=0)
    for y in Y[1:-1]: k.block((0, y, z), (iw, .014, .024), 'metal', tint=SOOT, step=.4, cross=0)
    for a in range(nx):
        for b in range(ny):
            q = A([(X[a], Y[b]), (X[a + 1], Y[b]), (X[a + 1], Y[b + 1]), (X[a], Y[b + 1])]); n = unit(np.r_[k.r.normal(size=2) * .05, 1]); j = (a * 3 + b * 5 + i) % 9
            c = hexc('4f7fd0') if (badge and abs(a - 1.5) < 1 and 0 < b < 4) or j == 0 else hexc('f2b04c') if badge or j == 4 else k.pick([hexc('e3e8dc'), hexc('efe6cc'), hexc('dfe6e6')])
            with k.surface('glass'): k.add(np.c_[q, np.full(4, z)], [[0, 1, 2], [0, 2, 3]], q, 'glaze', c, N=np.repeat(n[None], 4, 0), flip=False, gloss=.45)
    reveal(k, WW, h, WW + .20, h + .20, .37, 'cutstone', A(.42, .41, .40)); k.block((0, -h / 2 - .13, .40), (WW + .40, .10, .26), 'cutstone', tint=(.47, .45, .43), r=.018, cross=3)
    n = 7                                                                        # a flat arch of cut stones over it
    for j in range(n): t = (j - (n - 1) / 2) / ((n - 1) / 2); k.board((t * .52, h / 2 + .11, .40), (t * .64, h / 2 + .37 + .03 * (j == 3), .40), .180, .10, 'cutstone', taper=1.2, up=(0, 0, 1), tint=STONES[(i + j) % 5] * k.u(.95, 1.12), r=.016, step=.1, cross=2)


def shell(k):
    joint = lambda V: np.clip(A(.27, .25, .235) * grime(V), 0, 1)
    def wash(V):
        V = A(V).reshape(-1, 3); n = noise3(V, 91, 1.1)[:, None]; m = noise3(V, 92, 3.1)[:, None]; return np.clip(A(.46, .43, .38) * (1 + .10 * n + .07 * m) * (1 - .25 * np.clip(1 - (V[:, 1:2] - UP) / .6, 0, 1)), 0, 1)
    for i, s in enumerate(('front', 'back', 'left', 'right')):
        R.wall(k, s, holes(s), 'plaster', joint, step=.24); courses(k, R, s, FL, UP - .02, holes(s), 400 + i, 1.12)
        U.wall(k, s, holes(s, True), 'plaster', wash, step=.24); Wx = U.hd if s in ('left', 'right') else U.hw
        ends = lambda u, y, g, Wx=Wx: abs(u) > Wx - .50 - .22 * g.random() or y < UP + .62 or min(abs(u - q) for s_, q in UPPER if s_ == s) < .82 and abs(y - UY) < 1.0 and g.random() < .8 or y > TOP - .35      # dressed stone at the corners, round the windows and along the foot
        courses(k, U, s, UP, TOP - .02, holes(s, True), 440 + i, 1.05, ends)
        a = U.pt(s, [-Wx, Wx], [TOP - .10] * 2, .06); k.board(a[0], a[1], .20, .14, 'oldwood', up=U.inward(s), wear=2.4, tint=CHAR * 1.9, cross=2)
    # the ledge where the walls grow thinner, on a row of carved corbels
    for s, L in (('front', W), ('right', D), ('left', D), ('back', W)):
        hd = {'front': (0, 1), 'back': (0, -1), 'left': (-1, 0), 'right': (1, 0)}[s]; u = -L - .4
        while u < L + .4 - .05:
            l = min(k.u(.6, 1.0), L + .4 - u); c = A(u + l / 2, UP - .055, 0); p = A(c[0], c[1], hd[1] * (D + .20)) if hd[1] else A(hd[0] * (W + .20), c[1], c[0]); k.block(p, (l - .008, .11, .56) if hd[1] else (.56, .11, l - .008), 'cutstone', along=0 if hd[1] else 2, r=.022, cross=3, tint=STONES[int(k.u(0, 5))] * 1.08); u += l
        if s in ('front', 'right'):
            for u in np.arange(-L + .35, L, .72):
                if s == 'right' and u < -1.2: continue
                p = A(u, UP - .20, hd[1] * (D - .06)) if hd[1] else A(hd[0] * (W - .06), UP - .20, u)
                with k.at(p, yaw=R.yaw(s)): k.board((0, .09, -.02), (0, -.13, -.02), .17, .20, 'cutstone', up=(0, 0, 1), taper=.62, r=.03, step=.06, cross=2, tint=STONES[1] * 1.05)
    floor(k); ceiling(k)
    for up, L in ((False, WINDOWS), (True, UPPER)):
        for i, (s, u) in enumerate(L):
            y, h = (UY, UH) if up else (WY, WH); X, Z = (WU + .36, DU + .36) if up else (W + .36, D + .36); c = {'front': (u, y, Z), 'back': (u, y, -Z), 'left': (-X, y, u), 'right': (X, y, u)}[s]
            with k.at(c, yaw=R.yaw(s)): glazing(k, i + 9 * up, h, s == 'back' and u == 0); k.lamp((0, 0, .06), (1, 1, 1), WW * h, kind='sky:%s:%.2f:%.2f' % (s, WW - .1, h - .1))
    with k.at((0, 0, D + .36), yaw=180):
        for sx in (-1, 1):
            y = FL
            while y < DH - .02: h = min(k.u(.26, .42), DH - y); k.block((sx * (DW / 2 + .055), y + h / 2, .20), (.13 + k.u(0, .02), h - .008, .40), 'cutstone', tint=STONES[int(k.u(0, 5))] * k.u(.95, 1.12), along=2, r=.018, cross=2); y += h
        for j in range(9): t = (j - 4) / 4; k.board((t * 1.02, DH + .02, .30), (t * 1.20, DH + .40 + .05 * (j == 4), .30), .262, .24, 'cutstone', taper=1.16, up=(0, 0, 1), tint=STONES[j % 5] * 1.08, r=.02, step=.1, cross=2)
        k.block((0, DH + .02, .10), (DW + .1, .04, .20), 'oldwood', tint=CHAR); k.block((0, FL - .02, .16), (DW, .06, .42), 'cutstone', tint=(.44, .42, .40), r=.012, cross=3); k.lamp((0, 1.35, .10), (1, 1, 1), DW * 2.4, kind='sky:front:%.2f:2.50' % (DW - .1))


def floor(k):
    """Big worn flags in two tones, laid cornerwise like a board for a game, with a path worn to the counter and the stair."""
    k.block((0, FL - .045, 0), (9.96, .02, 7.96), 'cutstone', wear=0, tint=(.17, .155, .14), step=3., cross=0); s = .74; c, q = np.cos(np.pi / 4), np.sin(np.pi / 4)
    seg = lambda P, a, b: (lambda t: np.hypot(P[:, 0] - a[0] - t * (b[0] - a[0]), P[:, 2] - a[1] - t * (b[1] - a[1])))(np.clip(((P[:, 0] - a[0]) * (b[0] - a[0]) + (P[:, 2] - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2), 0, 1))
    for i in range(-9, 10):
        for j in range(-9, 10):
            m = A((i * c - j * q) * s, 0, (i * q + j * c) * s)
            if abs(m[0]) > W + .5 or abs(m[2]) > D + .5: continue
            e = A([0, .024, .25, .5, .75, .976, 1.]) - .5; a, b = np.meshgrid(e, e); rim = np.zeros_like(a); rim[1:-1, 1:-1] = 1; g = .988 * s; X, Z = (a * c - b * q) * g + m[0], (a * q + b * c) * g + m[2]; P = np.stack([np.clip(X, -W - .02, W + .02), X * 0, np.clip(Z, -D - .02, D + .02)], -1).reshape(-1, 3); sd = k.seed()
            P[:, 1] = (FL - .022 + rim * (.022 + k.u(-.003, .003) + .003 * noise3(P, sd, 4.).reshape(a.shape))).ravel(); way = np.minimum.reduce([seg(P, (0, 3.6), (0, -1.6)), seg(P, (0, 2.6), (-2.4, 2.2)), seg(P, (.3, 2.8), (3.9, 2.9))]); worn = np.exp(-(way / .42) ** 2) * (1 + .4 * noise3(P, 19, 2.)); edge = np.clip(1 - np.minimum(W - np.abs(P[:, 0]), D - np.abs(P[:, 2])) / .45, 0, 1)
            base = A(.42, .405, .38) if (i + j) % 2 else A(.31, .325, .36); arm = np.exp(-((np.hypot(P[:, 0] - ARM[0], P[:, 2] - ARM[2]) - .95) / .30) ** 2)
            k.add(P, quads(7, 7), np.stack([a, b], -1).reshape(-1, 2) * g, 'cutstone', np.clip(base * k.u(.92, 1.08) * (1 + .30 * worn - .16 * arm - .38 * edge)[:, None], 0, 1), flip=True, crease=50., gloss=1.4)


def ceiling(k):
    """Boards over five great beams on stone corbels."""
    k.block((0, TOP + .06, 0), (2 * WU + .1, .02, 2 * DU + .1), 'oldwood', tint=(.05, .045, .045), cross=0, step=3., wear=0); z = -DU
    while z < DU: w = min(k.u(.22, .32), DU - z); k.board((-WU - .02, TOP + .025, z + w / 2), (WU + .02, TOP + .025, z + w / 2), w - .006, .04, 'oldwood', up=(0, -1, 0), tint=CHAR * k.u(1.3, 1.9), step=.4, cross=1, back=False); z += w
    for x in (-4.0, -2.0, 0, 2.0, 4.0):
        beam(k, (x, TOP - .17, -DU - .05), (x, TOP - .17, DU + .05), .26, .32, 'oldwood', CHAR * 2.1)
        for s in (-1, 1): k.board((x, TOP - .34, s * (DU - .16)), (x, TOP - .74, s * (DU - .02)), .24, .30, 'cutstone', up=(0, 0, -s), taper=.6, r=.04, step=.08, cross=3, tint=STONES[2]); brace(k, (x, TOP - .62, s * (DU - .10)), (x, TOP - .30, s * (DU - .95)), (0, -.05, -s * .05), .06, 'oldwood', CHAR * 2.)


# ------------------------------------------------------------------ gallery and stair

def turned(k, p, h, r=.026, tint=None):
    with k.at(p): k.lathe([(r * 1.1, 0), (r * 1.1, h * .10), (r * .6, h * .13), (r * 1.05, h * .28), (r * .75, h * .5), (r * .45, h * .78), (r * .7, h * .84), (r * .95, h * .88), (r * .95, h)], 'oldwood', 9, OAK * .95 if tint is None else tint, crease=40.)


def rail(k, a, b, y=UP, h=.98):
    a, b = A(a[0], y, a[1]), A(b[0], y, b[1]); L = np.linalg.norm(b - a); d = (b - a) / L; n = int(L / .19); up = A(0, 1, 0)
    k.board(a + up * h, b + up * h, .13, .075, 'oldwood', wear=1.6, tint=OAK * .95, cross=2); k.board(a + up * .07, b + up * .07, .09, .06, 'oldwood', tint=OAK * .85)
    for i in range(1, n): turned(k, a + d * L * i / n + up * .09, h - .12)


def newel(k, x, z, y0, y1, cap=True):
    k.block((x, (y0 + y1) / 2, z), (.15, y1 - y0, .15), 'oldwood', along=1, wear=1.8, tint=OAK * .85, cross=2, r=.016)
    if cap: k.block((x, y1 + .02, z), (.20, .05, .20), 'oldwood', tint=OAK, r=.014); k.ball((x, y1 + .105, z), .068, 'metal', 2, BRASS * .9)


def gallery(k):
    n = 0
    for x0, x1, z0, z1, al in ((-WU, WU, -DU, GZ, 'x'), (-WU, GX, GZ, DU, 'z')):     # boards above, joists and boards under
        if al == 'x':
            z = z0
            while z < z1 - .01: w = min(k.u(.18, .27), z1 - z); [k.board((a, UP - .02, z + w / 2), (b - .005, UP - .02, z + w / 2), w - .006, .045, 'oldwood', wear=1.3, tint=OAK * k.u(.72, .92), step=.3, cross=1, back=False) for a, b in ((x0, k.u(-1.5, 0)), ) for a, b in ((x0, b), (b, x1))]; z += w
        else:
            x = x0
            while x < x1 - .01: w = min(k.u(.18, .27), x1 - x); k.board((x + w / 2, UP - .02, z0), (x + w / 2, UP - .02, z1), w - .006, .045, 'oldwood', wear=1.3, tint=OAK * k.u(.72, .92), step=.3, cross=1, back=False); x += w
    k.block((0, UP - .07, (GZ - D) / 2), (2 * W, .03, GZ + D), 'oldwood', tint=CHAR * 1.6, cross=4, step=.5); k.block(((GX - W) / 2, UP - .07, (GZ + D) / 2), (GX + W, .03, D - GZ), 'oldwood', along=2, tint=CHAR * 1.6, cross=4, step=.5)
    for x in np.arange(-4.3, 4.5, .62): k.board((x, UP - .16, -D), (x, UP - .16, GZ - .08), .11, .15, 'oldwood', tint=CHAR * 2., step=.4)
    for z in np.arange(-1.4, 3.6, .62): k.board((-W, UP - .16, z), (GX - .08, UP - .16, z), .11, .15, 'oldwood', tint=CHAR * 2., step=.4)
    beam(k, (-W, UP - .22, GZ - .02), (W, UP - .22, GZ - .02), .22, .30, 'oldwood', OAK * .62, sag=0); beam(k, (GX, UP - .22, GZ), (GX, UP - .22, D + .02), .22, .30, 'oldwood', OAK * .62, sag=0)
    for x, z in ((-1.05, GZ - .02), (1.05, GZ - .02), (GX, GZ - .02)):                # stone pillars with a spreading head
        with k.at((x, FL, z)):
            y = .22; k.block((0, .11, 0), (.46, .22, .46), 'cutstone', r=.03, cross=3, tint=STONES[0] * 1.05); k.block((0, .27, 0), (.38, .10, .38), 'cutstone', r=.035, cross=3, tint=STONES[2])
            while y < 3.10: h = min(k.u(.34, .55), 3.12 - y); k.lathe([(.148, y), (.158, y + .012), (.158, y + h - .012), (.148, y + h)], 'cutstone', 12, STONES[int(k.u(0, 5))] * k.u(.98, 1.12), crease=35.); y += h
            k.block((0, 3.15, 0), (.36, .08, .36), 'cutstone', r=.03, cross=3, tint=STONES[2] * 1.05); k.board((0, 3.19, 0), (0, 3.48, 0), .36, .36, 'cutstone', up=(0, 0, 1), taper=1.45, r=.03, cross=3, step=.08, tint=STONES[0] * 1.08)
            for s in (-1, 1):
                if not (x == GX and s < 0): brace(k, (s * .15, 2.75, 0), (s * .80, 3.52, 0), (s * .10, -.10, 0), .075, 'oldwood', OAK * .62)
            k.box((-.2, 0, -.2), (.2, 3.4, .2))
    with k.at((GX, 0, D - .10)): k.block((0, 1.85, 0), (.20, 3.55, .20), 'oldwood', along=1, tint=OAK * .62, wear=2., cross=2); k.box((-.12, 0, -.12), (.12, 3.4, .12))
    rail(k, (GX, GZ), (STX, GZ)); rail(k, (GX, GZ), (GX, DU - .05)); [newel(k, x, z, UP - .30, UP + 1.06) for x, z in ((GX, GZ), (STX, GZ), (GX, DU - .12), (-1.05, GZ), (1.05, GZ), (GX, 1.1))]
    k.box((-WU, UP - .25, -DU), (WU, UP, GZ)); k.box((-WU, UP - .25, GZ), (GX, UP, DU)); k.box((GX - .07, UP, GZ - .07), (STX + .07, UP + 1.08, GZ + .07)); k.box((GX - .07, UP, GZ), (GX + .07, UP + 1.08, DU))


def stair(k):
    """Up the right wall: heavy oak treads between boards, its foot walled in stone, suits standing under its head."""
    n = 20; rise = (UP - FL) / n; run = (ST0 - ST1) / n; w = W - STX; mid = (W + STX) / 2; line = lambda z: FL + (ST0 - z) / (ST0 - ST1) * (UP - FL)
    for i in range(n):
        z = ST0 - (i + .5) * run; y = FL + (i + 1) * rise
        k.board((STX - .02, y - .03, z - .012), (W, y - .03, z - .012), run + .045, .06, 'oldwood', wear=1.8, tint=OAK * k.u(.80, .98), cross=2, step=.25); k.block((mid, y - rise / 2 - .03, z + run / 2 - .02), (w, rise - .04, .025), 'oldwood', tint=OAK * .6, cross=1, step=.4)
    for x in (STX - .01, W - .03): a, b = A(x, FL + .02, ST0 + .04), A(x, UP - .06, ST1 - .02); k.board(a, b, .30, .06, 'oldwood', up=(1, 0, 0), wear=1.6, tint=OAK * .72, cross=2)
    z = ST0
    while z > .75:                                                               # the stone foot
        l = min(k.u(.34, .60), z - .72); y = FL; top = line(z) - .10
        while y < top - .05: h = min(k.u(.22, .32), top - y); k.block((STX + .10, y + h / 2, z - l / 2), (.16 + k.u(0, .02), h - .008, l - .008), 'cutstone', along=2, r=.018, cross=2, tint=STONES[int(k.u(0, 5))]); y += h
        z -= l
    k.block((mid, 1.0, .74), (w, 1.86, .10), 'cutstone', tint=STONES[1] * .8, cross=3)
    P = [A(STX, line(z) - .02, z) for z in np.linspace(ST0 - .02, ST1 + .02, 26)]; a, b = P[0] + [0, .98, 0], P[-1] + [0, .98, 0]; k.board(a, b, .12, .075, 'oldwood', up=(0, 1, 0), wear=1.5, tint=OAK * .95, cross=2); [turned(k, p + [0, .05, 0], .90) for p in P[1:-1]]; newel(k, STX, ST0 + .06, FL, FL + 1.16)
    k.box((STX - .06, 0, .70), (STX + .10, 1.9, ST0 + .12)); k.box((STX, 0, .69), (W, 1.62, .82)); k.spot('stair', (mid, FL, ST0)); k.spot('stair', (mid, UP, ST1))


# ------------------------------------------------------------------ under the gallery

def harness(k):
    """The first warden's own, in the alcove at the end of the hall, the stone in its breast still awake."""
    with k.at((0, FL, -2.92)):
        k.block((0, .09, 0), (1.62, .18, 1.10), 'cutstone', r=.03, cross=5, tint=STONES[2] * 1.05); k.block((0, .25, -.05), (1.22, .15, .84), 'cutstone', r=.03, cross=4, tint=A(.30, .32, .37))
        with k.at((0, .33, -.02), scale=1.12): dummy(k, base=False); suit(k, 'wallwarden', keep=.8, bright=.80)
        with k.group('Heart', (0, 1.80, .2)): k.ball((0, 1.83, .165), (.042, .052, .020), 'glaze', 3, hexc('7fb4ff'), emit=.9, gloss=1.8)
        k.tube([(.086, 1.83, .150), (.06, 1.90, .158), (0, 1.925, .160), (-.06, 1.90, .158), (-.086, 1.83, .150), (-.055, 1.755, .160), (0, 1.735, .163), (.055, 1.755, .160), (.086, 1.83, .150)], .009, 'metal', 8, n=40, tint=BRASS, caps=False, flip=None)
        with k.at((-.74, .18, .20), yaw=16, pitch=-9): k.tube([(0, 0, 0), (0, 2.12, 0)], .019, 'oldwood', 10, n=10, tint=OAK * .8); k.lathe([(.021, 1.98), (.027, 2.0), (.024, 2.14), (0, 2.16)], 'metal', 12, BRASS)
        with k.at((-.74, .18, .20), yaw=16, pitch=-9), k.at((0, 2.10, 0), roll=90): blade(k, .46, .10, tip=.5, tint=STEEL, belly=.4, fuller=False)
        with k.at((.66, .62, .30), yaw=-20, pitch=-14): shield(k, .62, .84, heater, BLUE, OCHRE, 'tower', 'paint', BRASS, wear=.7, seed=9, res=.009)
        for sx in (-1, 1):                                                       # chain across the front
            with k.at((sx * .74, 0, .78)): k.lathe([(0, 0), (.085, 0), (.088, .02), (.035, .05), (.022, .10), (.018, .70), (.032, .74), (.036, .78), (.022, .82), (0, .835)], 'metal', 14, BRASS * .8)
        chain(k, (-.74, .74, .78), (.74, .74, .78), .020, .0048, BRASS * .8, .16); k.box((-.82, 0, -.60), (.82, 1.9, .84)); k.spot('harness', (0, 1.5, .8))
        for x, y, z, e in ((0, 1.85, .62, 9), (0, 1.1, .7, 5), (.0, 2.6, .25, 4)): k.lamp((x, y, z), (1, 1, 1), e, kind='magic', size=.12)
    for s in (-1, 1): candlestand(k, (s * 1.02, FL, -2.30))


def candlestand(k, p, h=1.25):
    with k.at(p):
        for a in (30, 150, 270): q = np.radians(a); k.tube([(0, .20, 0), (.12 * np.cos(q), .10, .12 * np.sin(q)), (.17 * np.cos(q), .0, .17 * np.sin(q))], .010, 'metal', 6, n=8, tint=SOOT * 1.5)
        k.tube([(0, .16, 0), (0, h, 0)], .013, 'metal', 8, n=5, tint=SOOT * 1.5); k.lathe([(0, h), (.055, h + .01), (.075, h + .03), (.07, h + .03), (.05, h + .018), (0, h + .015)], 'metal', 16, BRASS, flip=None)
        for dx, dz, t in ((0, 0, .16), (.036, .018, .10), (-.03, .028, .07)): k.tube([(dx, h + .015, dz), (dx, h + .015 + t, dz)], .014, 'wax', 10, n=4, tint=(.60, .55, .44), tips=False); k.flame((dx, h + .015 + t + .028, dz), .05)
        k.lamp((0, h + .28, .03), (1., .62, .30), 9, size=.05)


def fire(k):
    """A stone fireplace with the house's arms over it, its breast going up through the gallery."""
    x, z = 1.98, -D + .02
    with k.at((x, FL, z)):
        for s in (-1, 1):
            y = 0
            while y < 1.12: h = min(k.u(.24, .34), 1.12 - y); k.block((s * .66, y + h / 2, .26), (.25 + k.u(0, .02), h - .008, .54), 'cutstone', along=2, r=.024, cross=3, tint=STONES[int(k.u(0, 5))] * 1.02); y += h
            k.board((s * .66, 1.12, .28), (s * .66, 1.32, .34), .27, .52, 'cutstone', up=(0, 0, 1), r=.03, cross=3, step=.08, tint=STONES[2] * 1.05)
        k.block((0, .60, -.02), (1.2, 1.3, .10), 'cutstone', tint=(.13, .115, .11), cross=3); k.block((0, .015, .34), (1.62, .07, .74), 'cutstone', r=.02, cross=4, tint=STONES[1]); [k.block((s * .50, .6, .2), (.05, 1.1, .40), 'cutstone', tint=(.16, .14, .13), along=1, cross=2) for s in (-1, 1)]
        k.board((-.98, 1.42, .34), (.98, 1.42, .34), .68, .20, 'cutstone', wear=1.7, r=.035, cross=5, step=.12, tint=STONES[2] * 1.08)
        y = 1.52; i = 0
        while y < TOP - .06 - FL:                                                # the breast: one stone or two to a course, drawing in as it climbs
            h = min(k.u(.28, .40), TOP - .05 - FL - y); g = lerp(.74, .48, np.clip((y - 1.5) / 2.0, 0, 1)); d = lerp(.52, .34, np.clip((y - 1.5) / 2.0, 0, 1)) + (0 if y < UP - FL - .1 else -.45); c = k.u(-.25, .25) * g
            for a, b in ((-g, c), (c, g)): k.block(((a + b) / 2, y + h / 2, d / 2 - (.45 if y > UP - FL - .1 else 0) / 1), (b - a - .008, h - .008, d + (.0 if y < UP - FL - .1 else .45)), 'cutstone', r=.022, cross=3, tint=STONES[int(k.u(0, 5))] * k.u(.95, 1.05) * (.80 if y < 1.9 else 1.)); 
            y += h
        with k.at((0, 2.24, .52)): shield(k, .62, .80, heater, WINE, CHALK, 'tower', 'paint', BRASS, wear=2., seed=31, back=False)
        for s in (-1, 1):
            with k.at((-s * .46, 1.88, .485), roll=90 - s * 40): sword(k, .80, .056, 0, STEEL, BRASS, OX)
        # logs on dogs, embers under them
        for s in (-1, 1): k.tube([(s * .26, .05, .52), (s * .26, .28, .50), (s * .26, .32, .53)], .014, 'metal', 8, n=10, tint=SOOT * 1.4); k.ball((s * .26, .35, .53), .028, 'metal', 2, BRASS); k.tube([(s * .26, .11, .50), (s * .26, .11, .12)], .012, 'metal', 6, tint=SOOT)
        for i, (y, zz, r, a) in enumerate(((.17, .24, .066, 3), (.17, .38, .058, -4), (.28, .30, .056, 7))): q = np.radians(a); k.limb([(-.42, y, zz - .1 * q * 4), (0, y + .012, zz), (.42, y, zz + .1 * q * 4)], r, 11, tint=(.20, .16, .14) if i < 2 else (.34, .28, .23))
        with k.group('Coals', (0, .06, .3)): coals(k, (0, .05, .30), .40, .20, .07, 260, lambda u: float(np.clip(1.3 - 1.2 * u, 0, 1)), (.014, .040))
        k.spot('coals', (0, .22, .30)); [k.lamp((dx, .42, .36), (1, 1, 1), 26, kind='brew', size=.14) for dx in (-.2, .2)]; k.lamp((0, .95, .95), (1, 1, 1), 46, kind='brew', size=.25)
        k.box((-.98, 0, -.05), (.98, 3.4, .66)); y = 1.52 + .005
        for i, (dx, n) in enumerate(((-.78, 0), (.80, 1))): lantern(k, (dx, y, .44), 1.0, BRASS if i else SOOT * 1.6, power=7)
        for i in range(4): jar(k, (-.52 + i * .13, y, .52 + .02 * (i % 2)), .036, .09 + .03 * (i % 3), k.pick([CLAY, A(.34, .38, .42), OX * 1.7]), 'cork')
    with k.at((3.06, FL, -2.95), yaw=-32): chair(k)
    with k.at((1.05, FL, -2.72)): pass


def chair(k):
    """A low settle with a fleece on it."""
    for sx in (-1, 1):
        k.board((sx * .30, 0, .22), (sx * .30, .66, .22), .07, .07, 'oldwood', up=(0, 0, 1), wear=1.6, tint=OAK * .85); k.board((sx * .30, 0, -.22), (sx * .28, 1.18, -.30), .07, .07, 'oldwood', up=(0, 0, 1), wear=1.6, tint=OAK * .85); k.board((sx * .30, .66, -.27), (sx * .30, .66, .28), .10, .045, 'oldwood', tint=OAK)
    k.board((-.32, .42, 0), (.32, .42, 0), .50, .05, 'oldwood', wear=1.5, tint=OAK * .9, cross=3)
    for y in (.72, .98): k.board((-.29, y, -.27), (.29, y, -.28), .16, .03, 'oldwood', up=(0, 0, 1), tint=OAK * .95)
    with k.at((0, .445, .0)): k.cushion(.56, .46, .09, 'damask', BLUE * 1.3, piping=OCHRE)
    k.box((-.36, 0, -.32), (.36, .9, .30))


def mailbench(k):
    """Back left: the bench where rings become shirts, finished ones hanging over it."""
    with k.at((-2.62, FL, -D + .40)):
        L, h = 2.7, .90; k.board((-L / 2, h - .045, 0), (L / 2, h - .045, 0), .70, .09, 'oldwood', wear=2., tint=OAK * .85, cross=5, step=.11)
        for x in (-L / 2 + .14, L / 2 - .14): [k.board((x, 0, z), (x, h - .08, z), .11, .11, 'oldwood', up=(0, 0, 1), wear=1.9, tint=OAK * .75) for z in (-.24, .24)]
        k.board((-L / 2 + .1, .30, 0), (L / 2 - .1, .30, 0), .54, .035, 'oldwood', tint=OAK * .7, cross=3); k.box((-L / 2, 0, -.36), (L / 2, h, .37))
        # a shirt half made, laid over the bench and off its edge
        u, v = np.meshgrid(np.linspace(-.34, .34, 26), np.linspace(0, .84, 34)); lay = np.clip(v - .46, 0, 9); y = h + .010 + .010 * np.sin(u * 23) * np.sin(v * 17) - lay * (lay > 0); z = np.minimum(v, .46) - .10 + .014 * np.sin(u * 26) * (lay > .02); k.sheet(np.dstack([u + .10 + .05 * np.sin(v * 7) * (np.abs(u) / .34), y, z]), 'knit', tint=MAIL, gloss=2.0)
        for x, t in ((-.55, STEEL), (-.82, BRASS * 1.2), (.72, STEEL * .8)):
            with k.at((x, h, .12 if t is not STEEL else -.02)): k.lathe([(0, 0), (.055, 0), (.095, .03), (.105, .055), (.098, .056), (.088, .034), (.05, .010), (0, .010)], 'oldwood', 20, OAK * 1.1, flip=None); rings(k, (0, .022, 0), 26, .030, t)
        rings(k, (-.25, h + .004, .20), 20, .07); [k.tube([(x_, h + .02, .16), (x_ + .16, h + .02, .20 + .02 * i)], .011, 'oldwood', 7, n=4, tint=[OX * 1.6, OAK][i % 2]) for i, x_ in enumerate((-1.20, -1.16, -1.12))]
        with k.at((-1.08, h + .012, -.02), yaw=25, pitch=-90): tongs(k, .34)
        with k.at((.98, h + .012, .14), yaw=80, pitch=-90): hammer(k, .30, .9, STEEL * .8, OX)
        # coils of wire, a mandrel with a spring of it wound on
        for i in range(4): a = np.linspace(0, 6.283 * 3, 60); k.tube(np.c_[np.cos(a) * .12, .04 + .010 * i * 3 + a * .0016, np.sin(a) * .12] + [(-.9 + .5 * i), .30, .05], .0045, 'metal', 5, n=60, tint=[STEEL, BRASS, SOOT * 1.6, COPPER][i])
        a = np.linspace(0, 6.283 * 26, 320); k.tube(np.c_[.55 + a * .0021, h + .17 + .018 * np.cos(a), -.18 + .018 * np.sin(a)], .0035, 'metal', 4, n=320, tint=STEEL); k.tube([(.46, h + .17, -.18), (1.0, h + .17, -.18)], .013, 'metal', 8, n=3, tint=SOOT * 1.5); [k.block((x_, h + .09, -.18), (.05, .18, .07), 'oldwood', along=1, tint=OAK) for x_ in (.48, .98)]
        lantern(k, (-1.18, h, -.20), 1.3, SOOT * 1.6, power=13); lantern(k, (.20, h, -.24), 1.1, BRASS, power=9)
        z = -.40 + .10; k.board((-1.30, 3.02, z + .20), (1.30, 3.02, z + .20), .09, .07, 'oldwood', tint=OAK * .8); [k.board((x_, 3.02, z - .06), (x_, 3.02, z + .24), .06, .06, 'oldwood', tint=OAK * .8) for x_ in (-1.2, 1.2)]
        for i, (x_, t, tr) in enumerate(((.12, MAIL, BRASS), (.92, MAIL * .62, BRASS))):
            with k.at((x_, 2.74, z + .22), yaw=[-10, 14][i]): hauberk(k, .50, [.98, .84][i], tint=t, trim=tr); k.tube([(0, .02, 0), (0, .26, 0)], .006, 'metal', 6, n=3, tint=SOOT * 1.4)
    with k.at((-4.12, FL, -1.72), yaw=62): barrel(k)


def barrel(k):
    """The scouring barrel: sand and mail go round in it until both shine."""
    for sx in (-1, 1): [k.board((sx * .42, 0, s * .24), (sx * .42, .60, 0), .08, .06, 'oldwood', up=(1, 0, 0), wear=1.8, tint=OAK * .8) for s in (-1, 1)]; k.board((sx * .42, .12, -.20), (sx * .42, .12, .20), .06, .05, 'oldwood', tint=OAK * .7)
    with k.at((-.33, .62, 0), roll=-90): cask(k, (0, 0, 0), .25, .66, OAK, False, 4)
    k.tube([(-.50, .62, 0), (.52, .62, 0), (.52, .46, .0), (.62, .46, 0)], .014, 'metal', 8, n=16, tint=SOOT * 1.5); k.box((-.48, 0, -.28), (.48, .88, .28))


def counter(k):
    """Brannoc's counter: oak behind three iron-bound shields."""
    cx, cz, L, dp, h = CNT
    with k.at((cx, FL, cz)):
        n = 9
        for i in range(n): x = -L / 2 + .06 + (i + .5) * (L - .12) / n; k.board((x, .05, dp / 2 - .05), (x, h - .10, dp / 2 - .05), (L - .12) / n - .006, .045, 'oldwood', up=(0, 0, 1), tint=OAK * k.u(.62, .85), wear=1.4, step=.16, cross=2)
        for sx in (-1, 1):
            for j in range(3): k.board((sx * (L / 2 - .05), .05, -dp / 2 + .10 + j * .19), (sx * (L / 2 - .05), h - .10, -dp / 2 + .10 + j * .19), .185, .045, 'oldwood', up=(sx, 0, 0), tint=OAK * k.u(.62, .82), step=.2, cross=1)
            k.board((sx * (L / 2 - .05), 0, dp / 2 - .04), (sx * (L / 2 - .05), h - .06, dp / 2 - .04), .13, .13, 'oldwood', up=(0, 0, 1), wear=2., tint=OAK * .7)
        for y in (.12, .82): strap(k, [(-L / 2 - .02, y, dp / 2 - .020), (L / 2 + .02, y, dp / 2 - .020)], .06, .009, BLACK * 1.4, 17)
        k.board((-L / 2 + .02, .45, -dp / 2 + .16), (L / 2 - .02, .45, -dp / 2 + .16), .34, .035, 'oldwood', tint=OAK * .8); k.board((-L / 2 - .10, h - .03, 0), (L / 2 + .10, h - .03, 0), dp + .12, .085, 'oldwood', tint=OAK * .78, wear=1.8, r=.022, step=.09, cross=6, gloss=1.6, round=(.08, .08))
        for i, (x, f, m_, q) in enumerate(((-.78, OCHRE, BLUE, 'gyron'), (0, BLUE, OCHRE, 'tower'), (.78, WINE, CHALK, 'chevron'))):
            with k.at((x, .475, dp / 2 + .0)): shield(k, .48 if i != 1 else .54, .60 if i != 1 else .68, heater, f, m_, q, 'paint', SOOT * 1.4, curve=.05, wear=2.2, back=False, seed=50 + i)
        k.box((-L / 2 - .1, 0, -dp / 2 - .06), (L / 2 + .1, h + .02, dp / 2 + .08)); y = h + .015; k.spot('counter', (.1, y, 0))
        with k.at((-.80, y, .02), yaw=-14): k.cushion(.40, .34, .07, 'damask', WINE * 1.4, piping=BRASS); 
        with k.at((-.80, y + .055 - 1.52 * 1.0, .02), yaw=-14): suit(k, 'argent_bastion', ('head',), .9)
        with k.at((.02, y, .06), yaw=8): openbook(k, (0, 0, 0), s=.85)
        with k.at((.52, y + .01, .05), yaw=34, pitch=-90): hammer(k, .30, .9, STEEL, HIDE)
        with k.at((.74, y + .006, -.06), yaw=-20):                                # a breastplate's buckles and a strap being fitted
            q = np.linspace(0, 1, 24); k.sweep(np.c_[-.20 + .40 * q, .004 + .018 * np.sin(q * 9) ** 2, .03 * np.sin(q * 5)], A([(-.016, -.002), (.016, -.002), (.016, .002), (-.016, .002)]), 'leather', (0, 1, 0), HIDE * 1.2); [k.tube([(-.24 - .05 * i, .006, -.05), (-.20 - .05 * i, .006, -.05), (-.20 - .05 * i, .006, -.01), (-.24 - .05 * i, .006, -.01), (-.24 - .05 * i, .006, -.05)], .004, 'metal', 5, n=14, tint=BRASS, caps=False) for i in range(3)]
        lantern(k, (1.10, y, -.12), 1.25, SOOT * 1.6, power=14)
        for i in range(4): k.lathe([(0, .47), (.07, .47), (.08, .50 + .02 * i), (.07, .60), (.0, .60)], 'metal', 12, STEEL) if False else None
        ingots(k, (-.4, .468, -.17), 6, STEEL * .8, 10); [k.tube([(.1 + i * .16, .50, -.24), (.1 + i * .16, .50, -.02)], .055, 'leather', 12, n=4, tint=WRAPS[i % 5]) for i in range(5)]


def shieldwall(k):
    """Left, behind the counter and as high as the gallery: every shield they are proud of."""
    x = -W + .07
    for y in (1.02, 2.12, 3.18): k.board((x, y, -1.46), (x, y, 1.46), .11, .06, 'oldwood', up=(1, 0, 0), wear=1.6, tint=OAK * .7)
    rows = [(2.66, [(-1.12, .50, .64, heater, BLUE, OCHRE, 'sun'), (-.38, .62, .62, 'round', WINE, CHALK, 'gyron'), (.38, .62, .62, 'round', OCHRE * .95, BLUE, 'wave'), (1.12, .50, .64, heater, MOSSY, CHALK, 'tree')]),
            (1.60, [(-1.14, .60, .60, 'round', CHALK, WINE, 'cross'), (-.44, .52, 1.02, kite, BLUE * 1.1, CHALK, 'bend'), (.28, .54, 1.02, tower_, MOSSY, OCHRE, 'tower'), (1.02, .52, .98, kite, WINE, OCHRE, 'eye')])]
    for y, row in rows:
        for i, (z, w, h, f, a, b, q) in enumerate(row):
            with k.at((x + .075, y, z), yaw=90, roll=k.u(-2.5, 2.5)): shield(k, w, h, f, a, b, q, 'paint', [SOOT * 1.3, BRASS, STEEL * .8][(i + int(y)) % 3], boss=f == 'round', wear=1.4 + .3 * (i % 3), res=.019, back=False)
    for i, (z, t) in enumerate(((-1.05, STEEL), (-.35, STEEL * .9), (.36, BLUED * 1.2), (1.05, STEEL * 1.05))):                                                    # steel ones along the floor, leaning
        with k.at((x + .20, FL + .40, z), yaw=90, pitch=-13): shield(k, .56, .72, [heater, 'round', heater, kite][i] if i != 1 else 'round', t, t * .6, ['cross', 'gyron', 'bend', 'pale'][i], 'metal', BRASS if i % 2 else SOOT * 1.6, boss=i == 1, gloss=1.5, wear=.5, back=False)
    k.box((-W, 0, -1.46), (-W + .34, 1.2, 1.46))
    for z in (-1.75, 1.72):                                                      # lanterns on brackets either side
        k.tube([(-W + .03, 2.95, z), (-W + .34, 3.00, z), (-W + .36, 2.92, z)], .012, 'metal', 8, n=10, tint=SOOT * 1.5); lantern(k, (-W + .36, 2.54, z), 1.35, SOOT * 1.6, power=15)
    for z in (-.8, .8): lantern(k, (-3.72, 3.02, z), 1.0, BRASS, power=11); chain(k, (-3.72, 3.30, z), (-3.72, 3.78, z), .012, .003)


def standing(k):
    """Suits to walk round: two under the stair, two by the door."""
    for name, x, z, yaw, h in (('stormcrag', 4.02, -1.28, -90, .16), ('outrider', 4.02, -.22, -90, .16), ('bogiron', -1.72, 3.10, 180, .12), ('gravewatch', 1.72, 3.10, 180, .12)):
        with k.at((x, FL, z), yaw=yaw):
            k.block((0, h / 2, .0), (.78, h, .70), 'oldwood', wear=2., tint=OAK * .75, r=.02, cross=4); strap(k, [(-.40, h * .5, .352), (.40, h * .5, .352)], .05, .007, BLACK * 1.4, 7)
            with k.at((0, h, 0)): dummy(k, base=False); suit(k, name, keep=.55, bright=1.12)
            with k.at((0, h + .0, .30)): k.block((0, .05, .02), (.26, .09, .012), 'metal', tint=BRASS, along=0, r=.003)
            k.box((-.42, 0, -.36), (.42, 1.9, .36))
    lantern(k, (STX + .40, 2.62, -.75), 1.2, SOOT * 1.6, power=16); chain(k, (STX + .40, 2.95, -.75), (STX + .40, 3.05, -.75), .012, .003)


def practice(k):
    """The practice arm: a post with a beam that swings from either side and a flail that falls from above, and the shield to meet them with."""
    with k.at(ARM + [0, FL, 0]):
        for a in range(4):
            with k.at(yaw=45 + a * 90): k.board((.08, .06, 0), (.74, .05, 0), .15, .12, 'oldwood', wear=2., tint=OAK * .75, taper=.8, cross=2); brace(k, (.55, .10, 0), (.08, .62, 0), (.04, .02, 0), .042, 'oldwood', OAK * .8); k.lathe([(0, .11), (.10, .11), (.13, .14), (.14, .24), (.11, .30), (.04, .32), (0, .32)], 'linen', 14, A(.36, .30, .23), wob=.06, flip=None) if False else k.ball((.58, .19, 0), (.13, .09, .15), 'linen', 3, A(.36, .30, .23), lump=.08)
        k.lathe([(.115, .02), (.105, .4), (.10, 1.12), (.12, 1.14), (.12, 1.22), (0, 1.22)], 'oldwood', 16, OAK * .8); k.lathe([(.06, 1.50), (.075, 1.52), (.075, 2.02), (.05, 2.10), (0, 2.12)], 'oldwood', 14, OAK * .8)
        for y in (.30, 1.10): k.lathe([(.118, y - .03), (.126, y - .026), (.126, y + .026), (.118, y + .03)], 'metal', 24, BLACK * 1.5, flip=None)
        with k.group('Beam', (0, 1.36, 0)):
            k.lathe([(0, 1.22), (.13, 1.22), (.135, 1.25), (.135, 1.47), (.13, 1.50), (0, 1.50)], 'metal', 24, SOOT * 1.3, crease=35.); [k.ball((.135 * np.cos(q), 1.36, .135 * np.sin(q)), .014, 'metal', 1, BRASS) for q in np.linspace(0, 6.28, 9)[:-1]]
            for s in (-1, 1):
                k.board((s * .10, 1.36, 0), (s * .92, 1.36, 0), .11, .10, 'oldwood', wear=1.8, tint=OAK * .9, taper=.8, cross=2); strap(k, [(s * .80, 1.36, .052), (s * .80, 1.415, .0), (s * .80, 1.36, -.052)], .05, .006, BLACK * 1.5, 0, (s, 0, 0)) if False else None
                with k.at((s * 1.06, 1.36, 0), roll=90): k.lathe([(0, -.19), (.07, -.185), (.125, -.13), (.14, 0), (.125, .13), (.07, .185), (0, .19)], 'leather', 20, [WINE * 1.25, BLUE * 1.25][s > 0], wob=.03, gloss=.7); [k.lathe([(.128, y - .014), (.141, y - .012), (.141, y + .012), (.128, y + .014)], 'leather', 20, HIDE, flip=None) for y in (-.09, .09)]
        with k.group('Flail', (0, 2.0, 0)):
            k.tube([(-.13, 2.0, 0), (.13, 2.0, 0)], .022, 'metal', 10, n=3, tint=SOOT * 1.5); k.board((.0, 1.96, -.02), (0, 2.96, -.02), .10, .08, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .9, taper=.8, cross=2)
            with k.at((0, 3.08, -.02)): k.lathe([(0, -.17), (.07, -.165), (.12, -.11), (.135, 0), (.12, .11), (.07, .165), (0, .17)], 'leather', 20, OCHRE * 1.1, wob=.03, gloss=.7); [k.lathe([(.122, y - .014), (.136, y - .012), (.136, y + .012), (.122, y + .014)], 'leather', 20, HIDE, flip=None) for y in (-.08, .08)]
        k.spot('arm', (0, 1.36, 0)); k.box((-.32, 0, -.32), (.32, 2.1, .32))
        # the shield one holds, only there while somebody holds it: face away from its bearer (-Z), arm behind
        with k.group('Guard', (0, 1.25, 1.30)), k.at((0, 1.25, 1.30)):      # modelled where it is held, so that it is lit as it will be
            with k.at((0, 0, -.05), yaw=180): shield(k, .64, .64, 'round', BLUE, OCHRE, 'tower', 'paint', SOOT * 1.5, boss=True, wear=2.6, seed=77, res=.018)
            for y in (-.17, .17): k.board((-.27, y, .015), (.27, y, .015), .055, .022, 'oldwood', up=(0, 0, 1), tint=OAK * .95, r=.006)      # battens, and the bar one holds it by
            for x in (-.11, .15): k.board((x, -.20, .040), (x, .20, .040), .040, .030, 'oldwood', up=(0, 0, 1), tint=OAK * .8, r=.006)
            k.tube([(-.13, 0, .066), (.17, 0, .066)], .015, 'oldwood', 10, n=4, tint=OAK * 1.1, rough=.05)
            with k.at((.02, 0, .066)): glove(k, 0., .016, (-.50, -.72, .68), HIDE * 1.15)
        k.spot('guard', (0, 1.36, 1.25))
    # a rack beside it with the shields they lend
    with k.at((2.72, FL, 1.92), yaw=-128):
        k.board((-.42, .10, 0), (.42, .10, 0), .30, .05, 'oldwood', tint=OAK * .8, wear=1.7); [k.board((s * .38, 0, -.10), (s * .38, .95, -.16), .07, .06, 'oldwood', up=(0, 0, 1), tint=OAK * .8) for s in (-1, 1)]; k.board((-.42, .92, -.15), (.42, .92, -.15), .07, .06, 'oldwood', tint=OAK * .8)
        for i, (f, m_, q) in enumerate(((WINE, CHALK, 'pale'), (MOSSY, OCHRE, 'cross'))):
            with k.at((-.12 + .22 * i, .46, -.02 + .11 * i), pitch=-10, yaw=8 * i): shield(k, .60, .60, 'round', f, m_, q, 'paint', SOOT * 1.4, boss=True, wear=2.6, res=.022)
        k.box((-.44, 0, -.20), (.44, .95, .24))


def hangings(k):
    """What fills the height: a ring of lamps with shields round it, banners, the great arms over the door."""
    with k.at((.35, 5.05, .75)):
        a = np.linspace(0, 2 * np.pi, 61); [k.sweep(np.c_[np.cos(a) * r, a * 0 + y, np.sin(a) * r], A([(-.009, -.04), (.009, -.04), (.009, .04), (-.009, .04)]), 'metal', (0, 1, 0), BLACK * 1.6, crease=40.) for r, y in ((.95, 0), (.42, .30))]
        for i in range(8):
            q = i * np.pi / 4; d = A(np.cos(q), 0, np.sin(q)); lantern(k, d * .95 + [0, .04, 0], 1.15, SOOT * 1.8, power=15); k.tube([d * .95, d * .68 + [0, .05, 0], d * .42 + [0, .30, 0]], .010, 'metal', 6, n=9, tint=BLACK * 1.6)
            q += np.pi / 8; d = A(np.cos(q), 0, np.sin(q))
            with k.at(d * .975 + [0, -.10, 0], yaw=90 - np.degrees(q)): shield(k, .24, .30, heater, [BLUE, OCHRE, WINE, MOSSY][i % 4], [OCHRE, BLUE, CHALK, OCHRE][i % 4], ['tower', 'chevron', 'cross', 'bend'][i % 4], 'paint', BRASS, curve=.03, wear=.6, res=.022)
            if i % 2 == 0: chain(k, d * .42 + [0, .32, 0], (0, 1.35, 0), .015, .0036)
        k.ball((0, 1.36, 0), .05, 'metal', 2, BRASS); chain(k, (0, 1.38, 0), (-.30, 1.62, 0), .02, .0045)
    for x, z, f, m_ in ((-2.0, 1.2, WINE, OCHRE), (2.0, -.6, BLUE, OCHRE)):         # hung from the beams, seen from the door and from the gallery
        with k.at((x, TOP - .36, z)): banner(k, .92, 1.75, f, m_, .58, seed=x); 
        with k.at((x, TOP - .36, z - .012), yaw=180): banner(k, .92, 1.75, f, m_, .58, seed=x, pole=False)
    # the great arms over the door
    with k.at((0, 5.42, DU - .10), yaw=180):
        for s in (-1, 1):
            for j in range(2):
                with k.at((-s * (.92 + .10 * j), -.80 + .10 * j, .02 + .03 * j), roll=90 - s * (40 + 14 * j)): k.tube([(-.3, 0, 0), (1.95, 0, 0)], .018, 'oldwood', 9, n=6, tint=OAK * .85); 
                with k.at((-s * (.92 + .10 * j) + s * np.sin(np.radians(40 + 14 * j)) * 1.95, -.80 + .10 * j + np.cos(np.radians(40 + 14 * j)) * 1.95, .02 + .03 * j), roll=90 - s * (40 + 14 * j)): blade(k, .40, .10, tip=.55, tint=STEEL, belly=.4, fuller=False)
        with k.at((0, 0, .07)): shield(k, 1.30, 1.62, heater, BLUE, OCHRE, 'tower', 'paint', BRASS, curve=.16, wear=1.6, res=.026, back=False, seed=5)
    # a tapestry up the stair wall, round shields between the high windows
    with k.at((WU - .09, 6.30, 0), yaw=-90): banner(k, 2.3, 1.95, BLUE * .95, OCHRE, 1.15, seed=3, tail=.12, wind=.03)
    for s, x, z, yaw, f, m_, q in ((0, -1.85, -DU + .09, 0, OCHRE, WINE, 'sun'), (1, 1.05, -DU + .09, 0, WINE, OCHRE, 'gyron'), (2, -WU + .09, 0, 90, BLUE, CHALK, 'cross')):
        with k.at((x, 5.62, z), yaw=yaw):
            for r in (45, 135):
                with k.at((-.42 * np.cos(np.radians(r)), -.42 * np.sin(np.radians(r)), .02), roll=r): sword(k, .74, .055, 2, STEEL, BRASS, OX)
            with k.at((0, 0, .05)): shield(k, .74, .74, 'round', f, m_, q, 'paint', SOOT * 1.4, boss=True, wear=1.8, res=.022, back=False)


def upstairs(k):
    """The gallery: helms on their posts, the dawn suit, a bench for the padding, and in the far corner where Brannoc sleeps."""
    with k.at((-1.3, UP, -DU + .34)):                                            # the helm table along the back
        k.board((-1.35, .78, 0), (1.35, .78, 0), .52, .07, 'oldwood', wear=1.8, tint=OAK * .85, cross=4); [k.board((s * 1.2, 0, z), (s * 1.2, .75, z), .09, .09, 'oldwood', up=(0, 0, 1), tint=OAK * .75) for s in (-1, 1) for z in (-.18, .18)]; k.box((-1.36, 0, -.28), (1.36, .80, .28)); k.board((-1.2, .22, 0), (1.2, .22, 0), .40, .035, 'oldwood', tint=OAK * .7)
        for i, n in enumerate(('outrider', 'sunforged', 'gravewatch', 'argent_bastion', 'bogiron')): helmpost(k, (-1.08 + i * .54, .815, -.02 + .05 * (i % 2)), n, .24 + .06 * (i % 2), yaw=k.u(-22, 22))
        lantern(k, (.0, .815, .20), 1.0, BRASS, power=9); [k.block((x, .33, 0), (.36, .18, .30), 'oldwood', tint=OAK * k.u(.7, 1.)) for x in (-.8, -.3, .35, .85)]
    for name, x, z, yaw in (('sunforged', 1.85, -DU + .52, 0), ('argent_bastion', -WU + .52, 2.75 + .5, 118)):
        with k.at((x + (.72 if name == 'sunforged' else 0), UP, z), yaw=yaw): k.block((0, .07, 0), (.78, .14, .70), 'oldwood', wear=2., tint=OAK * .75, r=.02, cross=4); k.box((-.40, 0, -.35), (.40, 1.9, .35))
        with k.at((x + (.72 if name == 'sunforged' else 0), UP + .14, z), yaw=yaw): dummy(k, base=False); suit(k, name, keep=.5, bright=.72 if name == 'sunforged' else 1.)
    # chests with quilted coats folded on them
    for x, z, yaw, t in ((3.62, -DU + .36, 0, OAK * .8), (-WU + .36, 1.35, 90, OAK * .9)):
        with k.at((x, UP, z), yaw=yaw):
            k.block((0, .23, 0), (.92, .42, .50), 'oldwood', wear=1.7, tint=t, r=.02, cross=4); k.board((-.47, .47, 0), (.47, .47, 0), .54, .08, 'oldwood', wear=1.7, tint=t * 1.1, r=.03, cross=4); [strap(k, [(sx * .32, .05, .252), (sx * .32, .44, .252)], .05, .007, BLACK * 1.5, 5) for sx in (-1, 1)]; k.block((0, .40, .262), (.10, .12, .02), 'metal', tint=BRASS); k.box((-.47, 0, -.27), (.47, .52, .27))
            for i, c in enumerate((WINE, CHALK, BLUE)):
                with k.at((-.12 + .02 * i, .51 + i * .062, .0), yaw=k.u(-5, 5)): k.cushion(.46, .34, .066, 'quilt', c * 1.2, puff=.25)
    # his bed behind a curtain
    with k.at((-WU + .62, UP, -DU + 1.02)):
        for x in (-.46, .46): k.board((x, .30, -.95), (x, .30, .95), .20, .06, 'oldwood', up=(1, 0, 0), tint=OAK * .8, wear=1.6); 
        for z, h in ((-.97, 1.0), (.97, .55)): k.board((-.46, h * .6, z), (.46, h * .6, z), h * .7, .05, 'oldwood', up=(0, 0, 1), tint=OAK * .8, wear=1.6, cross=3); [k.board((x, 0, z), (x, h + .06, z), .08, .08, 'oldwood', up=(0, 0, 1), tint=OAK * .75) for x in (-.46, .46)]
        with k.at((0, .30, 0)): k.cushion(.86, 1.86, .17, 'linen', A(.50, .46, .39), puff=.2)
        with k.at((0, .45, -.70)): k.cushion(.60, .36, .13, 'linen', CHALK * 1.1)
        u, v = np.meshgrid(np.linspace(-.50, .50, 18), np.linspace(-.35, .97, 20)); side = np.clip(np.abs(u) - .42, 0, 1); k.sheet(np.dstack([np.clip(u, -.455, .455), .505 + .014 * np.sin(u * 14 + v * 6) - side * 2.2, v]), 'quilt', tint=BLUE * 1.35, thick=.02); k.box((-.50, 0, -1.0), (.50, .55, 1.0)); k.spot('bed', (0, .55, .0)); k.spot('bed', (0, .55, -.75))
    k.tube([(-WU + 1.32, UP + 2.18, -DU), (-WU + 1.32, UP + 2.18, -DU + 2.1)], .014, 'metal', 8, n=4, tint=BRASS)
    n, m = 14, 40; u = np.linspace(0, 1, m)[None]; v = np.linspace(0, 1, n)[:, None]; k.sheet(np.dstack([-WU + 1.32 + .045 * np.sin(u * 44) * (.6 + .4 * v), UP + 2.17 - v * 2.10 + 0 * u, -DU + .08 + u * 1.05 + 0 * v]), 'damask', tint=WINE * 1.2)
    k.spot('owner', (-3.62, UP, -1.95 - .55)); k.spot('upstairs', (3.0, UP, -2.6)); lantern(k, (-WU + .25, UP + .02 + .0, -DU + 2.20), 1.2, SOOT * 1.6, power=8)
    for x, z in ((2.9, -3.0), (-4.05, .2), (-1.3, -2.6)): chain(k, (x, TOP - .32, z), (x, TOP - .95, z), .014, .0034); lantern(k, (x, TOP - 1.33, z), 1.4, SOOT * 1.7, power=15)


def clutter(k):
    """What a day leaves: crates of plate, a stake with a shoulder being beaten out, straps, straw."""
    with k.at((.42, FL, -1.02 - .0)): pass
    with k.at((2.75, FL, -1.70), yaw=20):                                        # the stake in its stump
        k.lathe([(.23, 0), (.22, .05), (.205, .24), (.20, .46), (0, .46)], 'oldwood', 24, OAK * .8, wob=.05, flip=None); k.tube([(0, .44, 0), (0, .82, 0)], .024, 'metal', 10, n=4, tint=SOOT * 1.5); k.ball((0, .86, 0), (.085, .045, .085), 'metal', 3, STEEL * .8)
        t = np.linspace(.12, 1.25, 10)[:, None]; a = np.linspace(-1.5, 1.5, 17)[None]; k.sheet(np.dstack([.155 * np.sin(t) * np.cos(a) * 1. + .0, .80 + .125 * np.cos(t) + 0 * a, .155 * np.sin(t) * np.sin(a)]), 'metal', tint=STEEL * 1.05, thick=.004, gloss=1.5)
        with k.at((.02, .475, .13), yaw=30, pitch=-90): hammer(k, .30, 1., STEEL * .9, OX)
        k.box((-.23, 0, -.23), (.23, .95, .23))
    for x, z, yaw, s in ((-4.12, 3.12, 6, 1.), (-3.42, 3.22, -10, .85)):
        with k.at((x, FL, z), yaw=yaw, scale=s):
            for y in (.09, .26, .43): [k.board((-.33, y, q * .25), (.33, y, q * .25), .155, .025, 'oldwood', up=(0, 0, 1), wear=2., tint=OAK * k.u(.7, .95)) for q in (-1, 1)]; [k.board((q * .33, y, -.25), (q * .33, y, .25), .155, .025, 'oldwood', up=(1, 0, 0), wear=2., tint=OAK * k.u(.7, .95)) for q in (-1, 1)]
            k.block((0, .30, 0), (.64, .05, .48), 'wicker', tint=(.55, .45, .28)); k.box((-.35, 0, -.28), (.35, .55, .28))
            with k.at((-.08, .58 - 1.30, -.02), pitch=0): suit(k, ['bogiron', 'outrider'][s < 1], ('hands',), .5) if False else None
            for i in range(3):
                with k.at((-.16 + i * .16, .44, .02), pitch=-60, yaw=i * 40): shield(k, .34, .34, 'round', STEEL * (.8 + .1 * i), STEEL * .5, 'gyron', 'metal', SOOT * 1.5, boss=True, res=.022, wear=.6)
    for i in range(70):
        a = k.u(0, 6.283); q = 1.0 + abs(k.r.normal()) * .35; p = (ARM[0] + np.cos(a) * q, FL + .004, ARM[2] + np.sin(a) * q)
        with k.at(p, yaw=k.u(0, 360)): k.block((0, 0, 0), (k.u(.04, .11), .003, .004), 'oldwood', tint=(.60, .48, .27), cross=0, step=1., r=.001)
    # a runner from the door to the harness, trodden thin along its middle
    n, m = 56, 13; u, v = np.meshgrid(np.linspace(-.56, .56, m), np.linspace(2.55, -2.25, n)); P = np.dstack([u + .012 * np.sin(v * 3), FL + .010 + .006 * noise3(np.dstack([u, u * 0, v]).reshape(-1, 3), 5, 2.).reshape(u.shape) + .004, v]); e = np.abs(u) > .44; t = np.where(e[..., None], OCHRE * .85, BLUE * 1.15); t = lerp(t, A(.36, .37, .40), (.38 * np.exp(-(u / .22) ** 2) * (1 + .5 * np.sin(v * 5)))[..., None]); k.sheet(P, 'damask', tint=t, thick=.008)


def k_fire(k): return A(k.spots['coals'][0]) + [0, .9, 0]


def make(k):
    shell(k); gallery(k); stair(k); harness(k); fire(k); mailbench(k); counter(k); shieldwall(k); standing(k); practice(k); hangings(k); upstairs(k); clutter(k)
    f = k_fire(k); age(k, soot=[(f, 1.0, .65)], path=((0, 3.6), (0, -1.2), (-1.5, -1.2), (-1.4, .6), (.2, 1.2), (2.0, 2.2), (4.1, 3.2)), wall=.22)