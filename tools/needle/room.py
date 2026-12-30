"""The inside of Needle & Hem, middle of the floor at the origin, +Z out of the front
door: a light workshop of rose limewash over painted boards. Four long dyed cloths hang
from the rafters. The foot of the turret in the front left corner is hung with reels of
thread; on the left the wall of cloth rolls and Mirelle's counter; the cutting table in the
middle with the strap one can sew oneself; the stair on the right over boots and hats;
under the loft Bram's packs and Gideon's harnesses, on the loft the loom."""
import importlib.util
from sewing import *
_s = importlib.util.spec_from_file_location('hall', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'armory', 'room.py')); _p = list(sys.path); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'armory')); H = importlib.util.module_from_spec(_s); _s.loader.exec_module(H); sys.path[:] = _p      # the Armory's rails, at this hall's measures

FL, UP = FLOOR, 3.95
W, D, WU, DU, TOP = 3.64, 3.64, 4.09, 4.09, 6.80
WINDOWS = [('front', -1.45), ('front', 2.), ('back', 2.), ('back', -2.), ('right', 2.), ('right', -2.), ('left', -2.)]
UPPER = [('front', 2.225), ('back', 2.225), ('back', -2.225), ('right', 2.225), ('right', -2.225), ('left', -2.225)]
WW, WY, WH, UY, UH = .95, 1.976, 1.25, 5.51, 1.15
GZ, STX, ST0, ST1 = -1.85, 2.56, 2.95, -1.85
TOWER = (-4.25, 3.80, 1.90)
TAB = A(.75, 0, -.30)
CNT = (-2.02, .42, 1.75, .56, .98)
PINE, HONEYW, DARKW = A(.60, .55, .49), A(.49, .435, .375), A(.44, .40, .36)       # three woods, none of them red
LIME, BOARDS = A(.47, .395, .345), A(.45, .53, .49)          # rose limewash; the boards below, painted a grey green
BRASS = BRASS * A(.85, .85, .9)
STONE = A(.42, .40, .38)
H.W, H.D, H.WU, H.DU, H.TOP, H.WINDOWS, H.UPPER, H.GZ, H.OAK, H.BRASS = W, D, WU, DU, TOP, WINDOWS, UPPER, GZ, HONEYW, BRASS
R, U = Room(W, D, 411, FL - .07, UP + .02, bulge=.018, cove=0), Room(WU, DU, 412, UP - .10, TOP, bulge=.018, cove=0)


# ------------------------------------------------------------------ walls, floor, rafters

def shell(k):
    def wash(V): V = A(V).reshape(-1, 3); n = noise3(V, 91, 1.1)[:, None]; m = noise3(V, 92, 3.1)[:, None]; return np.clip(LIME * (1 + .08 * n + .07 * m) * (1 - .14 * np.clip(1 - (V[:, 1:2] - 1.05) / .5, 0, 1)) * np.where(V[:, 1:2] < .95, .12, 1), 0, 1)
    for i, s in enumerate(('front', 'back', 'left', 'right')):
        h = H.holes(s); R.wall(k, s, h, 'plaster', wash, step=.22); U.wall(k, s, H.holes(s, True), 'plaster', lambda V: wash(V) * 1.04, step=.24); o = R.inward(s); Wx = U.hd if s in ('left', 'right') else U.hw; L = D if s in ('left', 'right') else W
        u = -L                                                                  # painted boards to the window sills, a rail with a groove on them
        while u < L - .01:
            w = min(k.u(.13, .20), L - u); c = u + w / 2; u += w
            if s == 'front' and abs(c) < DW / 2 + .10: continue
            a = R.pt(s, [c, c], [FL - .02, 1.04], .018); k.board(a[0], a[1], w - .002, .028, 'oldwood', up=o, wear=.8, tint=BOARDS * k.u(.90, 1.10), cross=1, step=.35)
        for a_, b_ in (((-L, -DW / 2 - .10), (DW / 2 + .10, L)) if s == 'front' else ((-L, L),)):
            for y, w, t in ((1.06, .075, .06), (.14, .16, .045)): a = R.pt(s, [a_, b_], [y] * 2, .03); k.board(a[0], a[1], w, t, 'oldwood', up=o, wear=1.2, tint=BOARDS * .82, cross=2)
        us = {'front': (-1.02 - 1.0, -.85, .85, 2.62), 'back': (-3.55, -2.68, -1.32, 1.32, 2.68, 3.55), 'left': (-3.5, -2.68, -1.32, 1.6), 'right': (-3.5, -1.32, 1.32, 3.5)}[s]
        for q in us: a = R.pt(s, [q, q + k.u(-.02, .02)], [1.08, UP - .12], .012); k.board(a[0], a[1], k.u(.13, .17), .07, 'oldwood', up=o, wear=2.2, tint=DARKW * k.u(.95, 1.1), cross=2)
        a = R.pt(s, [-L, L], [UP - .16] * 2, .03); k.board(a[0], a[1], .20, .11, 'oldwood', up=o, wear=2.2, tint=DARKW, cross=2)
        for y in (UP + .10, TOP - .12): a = U.pt(s, [-Wx, Wx], [y] * 2, .03); k.board(a[0], a[1], .18, .10, 'oldwood', up=o, wear=2.4, tint=DARKW, cross=2)
        us = {'front': (-1.9, -.3, 1.45, 3.0, 3.98), 'back': (-3.98, -3.0, -1.45, 1.45, 3.0, 3.98), 'left': (-3.98, -3.0, -1.45, .4, 2.0), 'right': (-3.98, -3.0, -1.45, 1.45, 3.0, 3.98)}[s]
        for q in us: a = U.pt(s, [q, q + k.u(-.02, .02)], [UP + .18, TOP - .15], .02); k.board(a[0], a[1], k.u(.13, .17), .08, 'oldwood', up=o, wear=2.2, tint=DARKW * k.u(.95, 1.1), cross=2)
        for a_, b_ in {'left': ((-.35, .35),), 'right': ((-.6, .6),), 'front': ((-1.75, -.45), (.0, 1.3)), 'back': ()}[s]: q = U.pt(s, [a_, b_], [UP + .24, TOP - .22], .018); k.board(q[0], q[1], .11, .06, 'oldwood', up=o, wear=2.2, tint=DARKW, cross=2)
    for s, L in (('front', W), ('right', D), ('left', D), ('back', W)):          # the shelf where the upper walls stand further out
        hd = {'front': (0, 1), 'back': (0, -1), 'left': (-1, 0), 'right': (1, 0)}[s]; a, b = ((-L - .4, L + .4)); p, q = [(u, UP - .03, hd[1] * (D + .22)) if hd[1] else (hd[0] * (W + .22), UP - .03, u) for u in (a, b)]; k.board(p, q, .56, .07, 'oldwood', wear=1.5, tint=HONEYW * .8, cross=2, step=.3)
    floor(k); rafters(k); tower(k)
    for up, L in ((False, WINDOWS), (True, UPPER)):
        for i, (s, u) in enumerate(L):
            y, h = (UY, UH) if up else (WY, WH); X, Z = (WU + .36, DU + .36) if up else (W + .36, D + .36); c = {'front': (u, y, Z), 'back': (u, y, -Z), 'left': (-X, y, u), 'right': (X, y, u)}[s]
            with k.at(c, yaw=R.yaw(s)): window(k, WW, h, i, 'oldwood', tuple(PINE * .8)); reveal(k, WW, h, WW + .20, h + .20, .37, 'plaster', LIME * 1.05); casing(k, WW + .20, h + .20, .385, 'oldwood', PINE * .72, sill=.19); k.lamp((0, 0, .06), (1, 1, 1), WW * h, kind='sky:%s:%.2f:%.2f' % (s, WW - .1, h - .1))
    with k.at((0, 0, D + .36), yaw=180):
        for sx in (-1, 1): k.board((sx * (DW / 2 + .055), FL, .20), (sx * (DW / 2 + .055), DH + .02, .20), .13, .42, 'oldwood', up=(0, 0, 1), wear=1.6, tint=DARKW * 1.1, cross=3); k.board((sx * (DW / 2 + .15), FL, .40), (sx * (DW / 2 + .15), DH + .16, .40), .16, .07, 'oldwood', up=(0, 0, 1), wear=1.5, tint=HONEYW * .8, cross=2)
        k.board((-DW / 2 - .30, DH + .15, .41), (DW / 2 + .30, DH + .15, .41), .24, .10, 'oldwood', up=(0, 0, 1), wear=1.6, tint=HONEYW * .8, cross=3); k.block((0, DH + .02, .10), (DW + .1, .04, .30), 'oldwood', tint=DARKW); k.block((0, FL - .02, .16), (DW, .06, .42), 'cutstone', tint=STONE, r=.012, cross=3); k.lamp((0, 1.35, .10), (1, 1, 1), DW * 2.4, kind='sky:front:%.2f:2.50' % (DW - .1))
        for i in range(9): x = (i - 4) * .155; button(k, (x, DH + .15 + .008 * (i % 2), .468), .040 - .006 * (i % 2), [BRASS * 1.2, dye(i / 8) * 1.3][i % 2], 'metal' if i % 2 == 0 else 'glaze', up=(0, 0, 1)); [k.ball((x + dx, DH + .15 + .008 * (i % 2) + dy, .482), (.0052, .0052, .003), 'linen', 1, (.05, .04, .04)) for dx in (-.010, .010) for dy in (-.010, .010)]      # a lintel of buttons


def floor(k):
    """Broad pale boards, scrubbed, worn where one walks; snips of thread and cloth that escaped the broom."""
    k.block((0, FL - .07, 0), (2 * W + .7, .02, 2 * D + .7), 'oldwood', wear=0, tint=(.10, .09, .08), step=3., cross=0); x = -W - .02
    while x < W:
        w = min(k.u(.17, .27), W + .02 - x); z = -D - .02; c = x + w / 2; x += w
        while z < D: l = min(k.u(1.4, 2.8), D + .02 - z); k.board((c, FL - .024, z + .002), (c, FL - .024, z + l - .002), w - .0015, .045, 'oldwood', wear=1.0, tint=PINE * k.u(.70, .86), step=.28, cross=2, back=False); z += l
    ragrug(k, (TAB[0] - .1, FL + .002, TAB[2] + .35), 1.55); g = k.r
    for i in range(120):
        a, q = g.uniform(0, 6.283), g.uniform(.5, 1.5); p = A(TAB[0] + np.cos(a) * q * 1.1, FL + .024 if q < 1.4 else FL + .004, TAB[2] + .3 + np.sin(a) * q); t = dye(g.random()) * 1.1; b = g.uniform(0, 6.283)
        if i % 3: k.tube([p, p + A(np.cos(b), .05, np.sin(b)) * .02, p + A(np.cos(b + 1), 0, np.sin(b + 1)) * .045], .0014, 'linen', 4, n=6, tint=t)
        else: k.leaves([p], [(np.cos(b), .03, np.sin(b))], [(0, 1, 0)], g.uniform(.03, .06), g.uniform(.015, .03), t, 'linen', sway=0)


def ragrug(k, c, R_):
    """Braided out of everything that was left over: ring round ring, each its own colours."""
    n = 21; w = R_ / n; g = np.random.default_rng(31); a = np.linspace(0, 2 * np.pi, 97); r = np.concatenate([(i + A([.03, .5, .97])) * w for i in range(n)]); h = np.tile(A([.004, .021, .004]), n); T = []
    for i in range(n): p, q = dye(g.random()) * 1.05, [OAT * .9, dye(g.random())][int(g.integers(2))]; m = (np.sin(a * max(6, int(r[i * 3 + 1] / .035))) > 0)[:, None]; T += [np.where(m, p, q) * .6, np.where(m, p, q), np.where(m, q, p) * .6]
    P = np.stack([c[0] + np.outer(r, np.cos(a)), c[1] + np.repeat(h[:, None], 97, 1), c[2] + np.outer(r, np.sin(a))], -1); V = P.reshape(-1, 3); F = quads(len(r), 97); k.add(V, F, V[:, [0, 2]], 'linen', A(T).reshape(-1, 3), flip=bool(np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]])[1] < 0), crease=80.)


def rafters(k):
    """Pale boards over five beams with knees, poles slung under them, and the week's cloth hung over the poles."""
    k.block((0, TOP + .06, 0), (2 * WU + .1, .02, 2 * DU + .1), 'oldwood', tint=(.05, .045, .045), cross=0, step=3., wear=0); x = -WU
    while x < WU: w = min(k.u(.22, .32), WU - x); k.board((x + w / 2, TOP + .025, -DU - .02), (x + w / 2, TOP + .025, DU + .02), w - .006, .04, 'oldwood', up=(0, -1, 0), tint=PINE * k.u(.60, .75), step=.4, cross=1, back=False); x += w
    for z in (-3.0, -1.5, .3, 2.0, 3.6):
        H.beam(k, (-WU - .05, TOP - .16, z), (WU + .05, TOP - .16, z), .22, .28, 'oldwood', DARKW)
        for s in (-1, 1): brace(k, (s * (WU - .06), TOP - 1.0, z), (s * (WU - .95), TOP - .30, z), (s * .05, .10, 0), .055, 'oldwood', DARKW)
    poles = (-1.35, .95, 3.45); py = (5.60, 5.75, 5.50)
    for z, y in zip(poles, py):
        k.tube([(-3.75, y, z), (-1., y - .01, z), (2.15, y, z)], .028, 'oldwood', 10, n=9, tint=HONEYW, rough=.03); [k.tube([(x, y, z), (x, TOP - .02, z)], .009, 'linen', 6, n=3, tint=OAT * .7) for x in (-3.55, -.75, 1.95)]
    for i, (x, w, t, m, sag) in enumerate(((-3.05, .92, WOAD * 1.15, 'linen', (.95, 1.0)), (-1.78, .84, WELD * 1.0, 'linen', (.80, 1.12)), (-.45, .92, MADDER * 1.25, 'linen', (1.02, .92)), (.95, .88, TEALC * 1.25, 'linen', (.86, 1.05)))):
        P = []; tail = (.20 + .12 * (i % 2), .62 - .22 * (i % 2))                 # tail, over a pole, down, over the next, down, over the last, tail
        P += [(py[0] - tail[0] * q, poles[0] - .04) for q in np.linspace(1, .12, 5)]
        for j in range(2): q = np.linspace(0, 1, 17); a, b = poles[j], poles[j + 1]; P += list(zip(lerp(py[j], py[j + 1], q) + .034 - 4 * sag[j] * (q * (1 - q)) ** 1.0, lerp(a, b, q)))[(0 if j == 0 else 1):]
        P += [(py[2] - tail[1] * q, poles[2] + .04) for q in np.linspace(.12, 1, 6)]; P = A(P); n = len(P); u = np.linspace(-1, 1, 21); X = x + u[None] * w / 2 * (1 - .10 * np.clip(5.95 - P[:, :1], 0, 1.3)); free = np.clip((np.interp(P[:, 1], poles, py) + .03 - P[:, 0]) / .5, 0, 1)[:, None]
        Y = P[:, :1] + .045 * free * np.sin(u[None] * 8 + i + P[:, 1:] * 1.3) - .05 * free * (1 - u[None] ** 2); Z = P[:, 1:] + .02 * free * np.cos(u[None] * 9 + i * 2)
        e = np.abs(u)[None] > .90; T = np.where(e[..., None], A(t) * [.62, .62, .66], A(t) * (1 + .10 * noise3(np.stack([X, Y, Z], -1).reshape(-1, 3), 60 + i, 1.6).reshape(X.shape))[..., None]); k.sheet(np.stack([X, Y, Z], -1), m, tint=T, thick=.008, sway=.12)


def tower(k):
    """The foot of the turret, curving into the corner; rail over rail of thread, from madder at the floor's side to plum."""
    cx, cz, r = TOWER; a0, a1 = np.radians(-88), np.radians(10)
    for y0, y1, mat, t, q in ((FL - .05, 1.05, 'oldwood', BOARDS * .9, .0), (1.02, TOP, 'plaster', LIME, .0)): T, Y = np.meshgrid(np.linspace(a0, a1, 30), np.linspace(y0, y1, 3 if y1 < 2 else 12)); V = np.stack([cx + (r + q) * np.cos(T), Y, cz + (r + q) * np.sin(T)], -1); F = quads(*T.shape); f = V.reshape(-1, 3)[F[0]]; k.add(V.reshape(-1, 3), F, np.stack([T * r, -Y], -1).reshape(-1, 2), mat, t, flip=bool(np.cross(f[1] - f[0], f[2] - f[0]) @ (f[0] - [cx, f[0][1], cz]) < 0))
    ring = lambda y, o, q0=a0, q1=a1, n=26: [(cx + (r + o) * np.cos(a), y, cz + (r + o) * np.sin(a)) for a in np.linspace(q0, q1, n)]
    for i in range(16): a = lerp(a0, a1, i / 15); k.board((cx + (r + .012) * np.cos(a), FL, cz + (r + .012) * np.sin(a)), (cx + (r + .012) * np.cos(a), 1.03, cz + (r + .012) * np.sin(a)), .205, .028, 'oldwood', up=(np.cos(a), 0, np.sin(a)), wear=.8, tint=BOARDS * k.u(.9, 1.1), cross=1, step=.35)
    for y, w in ((1.06, .040), (.14, .08), (UP - .16, .09), (UP + .10, .08)): C = A(ring(y, .035)); k.sweep(C, A([(-w, -.03), (w, -.03), (w, .025), (-w, .025)]), 'oldwood', (0, 1, 0), (BOARDS * .82 if y < 2 else DARKW), crease=30., flip=None) if False else k.tube(C, w * .8, 'oldwood', 8, n=26, tint=(BOARDS * .82 if y < 2 else DARKW), flat=.6, up=(0, 1, 0))
    for j in range(17):
        y = 1.26 + j * .142; k.tube(ring(y - .036, .045, np.radians(-74), np.radians(-3), 18), .011, 'oldwood', 6, n=18, tint=HONEYW * .85); n = 17
        for i in range(n):
            a = np.radians(lerp(-71.5, -5.5, (i + .5 * (j % 2) * .6) / (n - .6)))
            if k.r.random() < .05: continue
            t = dye((j / 16 * .86 + .14 * i / n) % 1.) * k.u(.9, 1.2); d = A(np.cos(a) * .42, 1., np.sin(a) * .42); reel_at(k, (cx + (r + .052) * np.cos(a), y - .024, cz + (r + .052) * np.sin(a)), d, l=k.u(.066, .084), r=k.u(.032, .040), tint=t)
    k.box((-W, 0, 2.05), (-2.62, 3.9, D)); k.box((-2.7, 0, 2.6), (-2.38, 3.9, D))


# ------------------------------------------------------------------ loft and stair

def loftfloor(k):
    z = -DU
    while z < GZ - .01: w = min(k.u(.18, .27), GZ - z); b = k.u(-1.5, .5); [k.board((a, UP - .02, z + w / 2), (c - .005, UP - .02, z + w / 2), w - .006, .045, 'oldwood', wear=1.3, tint=PINE * k.u(.66, .82), step=.3, cross=1, back=False) for a, c in ((-WU, b), (b, WU))]; z += w
    k.block((0, UP - .07, (GZ - D) / 2), (2 * W, .03, GZ + D), 'oldwood', tint=PINE * .55, cross=4, step=.5)
    for x in np.arange(-3.3, 3.5, .60): k.board((x, UP - .16, -D), (x, UP - .16, GZ - .08), .11, .15, 'oldwood', tint=DARKW, step=.4)
    H.beam(k, (-W, UP - .22, GZ - .02), (W, UP - .22, GZ - .02), .22, .30, 'oldwood', DARKW * 1.05, sag=0)
    for x in (-1.10, 2.42):                                                     # turned posts, each like a great bobbin
        k.lathe([(.10, FL), (.10, FL + .10), (.075, FL + .16), (.070, .9), (.11, .96), (.11, 1.02), (.066, 1.10), (.060, 2.0), (.066, 2.62), (.11, 2.70), (.11, 2.76), (.075, 2.84), (.095, UP - .40), (.11, UP - .37)], 'oldwood', 16, HONEYW * .85, crease=35., flip=None) if False else None
        with k.at((x, 0, GZ - .02)): k.lathe([(.12, FL - .02), (.12, FL + .10), (.075, FL + .16), (.070, .90), (.11, .96), (.11, 1.02), (.066, 1.10), (.058, 1.9), (.066, 2.62), (.11, 2.70), (.11, 2.76), (.075, 2.84), (.10, UP - .42), (.12, UP - .36)], 'oldwood', 16, HONEYW * .85, crease=35.); k.box((-.12, 0, -.12), (.12, 3.4, .12))
        for s in (-1, 1):
            if x + s * .7 < W - .3: brace(k, (x + s * .06, 2.90, GZ - .02), (x + s * .72, UP - .34, GZ - .02), (s * .10, -.10, 0), .05, 'oldwood', DARKW)
    H.rail(k, (-WU + .02, GZ), (STX, GZ)); [H.newel(k, x, GZ, UP - .30, UP + 1.06) for x in (STX, .72, -1.10, -2.9)]
    k.box((-WU, UP - .25, -DU), (WU, UP, GZ)); k.box((-WU, UP, GZ - .07), (STX + .07, UP + 1.08, GZ + .07))
    for x, w, t, pat in ((-2.0, 1.25, A(.46, .30, .26), 'quilt'), (-.20, 1.15, A(.24, .30, .40), 'quilt')):       # quilts airing over the rail
        v = A([(.50, .05, .10), (.75, .055, .5), (.98, .06, .9), (1.035, 0, 1.), (.98, -.06, 1.), (.62, -.075, 1.), (.25, -.085, 1.), (-.10, -.09, 1.)]); u = np.linspace(-1, 1, 17)
        P = np.stack([x + u[None] * w / 2 + 0 * v[:, :1], UP + .02 + v[:, :1] + .012 * np.sin(u[None] * 9), GZ - v[:, 1:2] * 1.25 + (v[:, 0:1] < .9) * .018 * np.sin(u[None] * 7 + x) * np.sign(-v[:, 1:2])], -1); k.sheet(P, pat, tint=t, thick=.02)


def stair(k):
    """Up the right wall; its open side a shelf that climbs with it: folded clothes, boots, hats."""
    n = 20; rise = (UP - FL) / n; run = (ST0 - ST1) / n; w = W - STX; mid = (STX + W) / 2; line = lambda z: FL + (ST0 - z) / (ST0 - ST1) * (UP - FL)
    for i in range(n):
        z = ST0 - (i + .5) * run; y = FL + (i + 1) * rise
        k.board((STX - .03, y - .03, z - .012), (W, y - .03, z - .012), run + .045, .06, 'oldwood', wear=1.8, tint=HONEYW * k.u(.85, 1.02), cross=2, step=.25); k.block((mid, y - rise / 2 - .03, z + run / 2 - .02), (w, rise - .04, .025), 'oldwood', tint=BOARDS * 1.05, cross=1, step=.4)
    for x in (STX, W - .03): k.board((x, FL + .02, ST0 + .04), (x, UP - .06, ST1 - .02), .28, .05, 'oldwood', up=(1, 0, 0), wear=1.6, tint=DARKW * 1.1, cross=2)
    P = [A(STX, line(z) - .02, z) for z in np.linspace(ST0 - .02, ST1 + .02, 24)]; k.board(P[0] + [0, .98, 0], P[-1] + [0, .98, 0], .11, .07, 'oldwood', up=(0, 1, 0), wear=1.5, tint=HONEYW * .85, cross=2); [H.turned(k, p + [0, .05, 0], .90) for p in P[1:-1]]; H.newel(k, STX, ST0 + .06, FL, FL + 1.16)
    for z, y in ((.9, 3.0),): k.board((W, y - .02, z), (W - .20, y - .02, z), .16, .04, 'oldwood', tint=DARKW * 1.2); lantern(k, (W - .13, y, z), 1.2, BRASS, power=12)
    k.spot('stair', (mid, FL, ST0)); k.spot('stair', (mid, UP, ST1)); k.box((STX - .04, 0, -1.85), (STX + .10, 1.9, 2.05)); k.box((STX, 0, 1.0), (W, 1.55, 1.12))
    zs = np.linspace(2.02, -1.80, 6); k.block((STX + .36, 1.0, .1), (.03, 1.9, 3.8), 'oldwood', along=2, tint=BOARDS * .8, cross=4, step=.4)
    for j, (a, b) in enumerate(zip(zs[:-1], zs[1:])):
        top = min(line(a) - .16, 2.75); m = max(1, int(round((top - FL - .1) / .42))); gap = (top - FL - .10) / m
        k.board((STX + .18, FL, a), (STX + .18, top + .05, a), .34, .04, 'oldwood', up=(0, 0, 1), tint=HONEYW * .8, step=.3)
        for i in range(m + 1): k.board((STX + .18, FL + .08 + i * gap, a), (STX + .18, FL + .08 + i * gap, b), .34, .032, 'oldwood', wear=1.3, tint=HONEYW * .85, step=.3)
        for i in range(m):
            y = FL + .098 + i * gap; L = a - b - .06; kind = (i * 2 + j * 3 + i * j) % 4 if i else 1
            with k.at((STX + .15, y, b + .03), yaw=-90):
                if kind == 1:
                    for x in np.arange(.12, L - .08, .24): t = [TAN, A(.24, .16, .11), PALEHIDE * .8, A(.17, .15, .15)][int(k.u(0, 4))]; [boot_at(k, (x + s * .055, 0, -.02 + k.u(-.01, .01)), k.u(-6, 6), t, min(.32, gap * .78), s) for s in (-1, 1)]
                elif kind == 2:
                    for x in np.arange(.19, L - .12, .37):
                        with k.at((x, .0, .02), yaw=k.u(0, 360), scale=.98): hat(k, [MOSS, A(.30, .20, .14), SLATE, PLUMC, OAT * .8][int(k.u(0, 5))] * 1.2, [MADDER, WELD, OAT, None][int(k.u(0, 4))], .165, min(.13, gap * .5))
                else: [folded(k, (x, 0, .01), .27, .25, int(k.u(3, gap / .052)), [dye(k.u(0, 1)) * 1.15 for _ in range(4)] + [OAT]) for x in np.arange(.17, L - .1, .31)]


def boot_at(k, p, yaw, tint, h, side):
    with k.at(p, yaw=yaw): boot(k, tint, h, side)


# ------------------------------------------------------------------ the cutting table

def table(k):
    """Where it is all cut and sewn: patterns in chalk on woad cloth, shears, irons, and the clamp with a strap to finish."""
    x, _, z = TAB
    with k.at((x, FL, z)):
        L, d, h = 1.95, 1.02, .90
        k.board((-L / 2, h - .035, 0), (L / 2, h - .035, 0), d, .07, 'oldwood', wear=1.8, tint=PINE * .82, cross=6, step=.12); k.board((-L / 2 + .06, h - .15, d / 2 - .07), (L / 2 - .06, h - .15, d / 2 - .07), .16, .035, 'oldwood', up=(0, 0, 1), tint=HONEYW * .8); k.board((-L / 2 + .06, h - .15, -d / 2 + .07), (L / 2 - .06, h - .15, -d / 2 + .07), .16, .035, 'oldwood', up=(0, 0, 1), tint=HONEYW * .8)
        for sx in (-1, 1):
            for sz in (-1, 1):
                with k.at((sx * (L / 2 - .12), 0, sz * (d / 2 - .11))): k.lathe([(.045, 0), (.052, .03), (.036, .06), (.046, .22), (.052, .32), (.034, .37), (.052, .42), (.052, h - .08)], 'oldwood', 12, HONEYW * .8, crease=35.)
            k.board((sx * (L / 2 - .12), .17, -d / 2 + .12), (sx * (L / 2 - .12), .17, d / 2 - .12), .07, .05, 'oldwood', tint=HONEYW * .75)
        k.board((-L / 2 + .12, .18, 0), (L / 2 - .12, .18, 0), .56, .035, 'oldwood', tint=HONEYW * .75, cross=3); k.box((-L / 2, 0, -d / 2), (L / 2, h, d / 2)); y = h + .001
        for i in range(5): 
            with k.at((-.72 + i * .30, .285, -.26), yaw=k.u(-3, 3)): bolt(k, .52, .080, dye(.15 + .17 * i), 'damask' if i % 2 else 'linen')
        with k.at((.80, .20, .02)): basket(k, (0, 0, 0), .15, .17, 'wool')
        # the cloth being cut: from the left edge to the middle, over the front in folds to the floor
        u = np.linspace(-.92, -.04, 60)[None]; v = np.r_[np.linspace(-.44, .47, 12), .50, .515, .52, .52, .522, .53, .56, .62, .70]; yy = np.r_[np.full(12, .006), .002, -.02, -.10, -.30, -.50, -.66, -.76, -.81, -.83]; fold = np.r_[np.zeros(13), .06, .22, .55, .85, 1, 1.1, 1.15, 1.2]
        q = u + .035 * np.sin(u * 9 + 1); wave = .034 * np.sin(q * 31) + .016 * np.sin(q * 57 + 2); sx = 1 - .20 * fold[:, None]; P = np.stack([-.48 + (u + .48) * sx + .010 * fold[:, None] * np.cos(q * 31), h + yy[:, None] * (1 + .03 * np.sin(u * 5 + 1)) + (fold == 0)[:, None] * .005 * noise3(np.stack(np.broadcast_arrays(u, 0 * u, v[:, None]), -1).reshape(-1, 3), 5, 4.).reshape(len(v), 60), v[:, None] + fold[:, None] * (.022 + wave) + 0 * u], -1); k.sheet(P, 'linen', tint=WOAD * 1.25, thick=.007)
        chalk = A(.62, .62, .58)                                                # pattern pieces: a sleeve, a bodice, a collar
        for c, s, pts in (((-.70, -.14), 1., [(-.14, -.20), (.10, -.24), (.17, -.05), (.10, .20), (-.02, .24), (-.12, .18), (-.17, -.04)]), ((-.30, -.02), 1., [(-.12, -.28), (.02, -.24), (.13, -.27), (.15, -.02), (.11, .24), (-.12, .25), (-.10, .0)]), ((-.66, .28), .7, [(-.18, -.06), (.18, -.06), (.24, .05), (0, .10), (-.24, .05)])): q = A(pts + pts[:1]) * s + c; [k.tube([(a_[0], y + .013, a_[1]), (b_[0], y + .013, b_[1])], .0021, 'linen', 4, n=3, tint=chalk) for a_, b_ in zip(q[:-1], q[1:])]
        with k.at((-.30, y + .012, .12), yaw=38): shears(k, .34)
        tape(k, [(-.90, y + .016, -.36), (-.60, y + .016, -.42), (-.30, y + .018, -.36), (-.05, y + .006, -.42), (.12, y + .004, -.30), (.05, y + .004, -.16)]); pincushion(k, (-.12, y + .006, -.24), .048)
        flatiron(k, (.80, y, -.32), 35); [reel_lying(k, (.62 + .07 * i, y + .038, -.42), dye(.1 + .3 * i)) for i in range(3)]; candle(k, (.90, y, .02), .13, .024, True, dish=BRASS); k.lamp((.90, y + .30, .02), (1., .66, .34), 7, size=.05)
        with k.at((.42, y, -.38)): jar(k, (0, 0, 0), .055, .10, OAT, None); [k.tube([(k.u(-.02, .02), .02, k.u(-.02, .02)), (np.cos(a) * .045, .19 + .02 * (i % 3), np.sin(a) * .045)], .006, 'oldwood', 6, n=3, tint=PINE * k.u(.6, 1.)) for i, a in enumerate(np.linspace(0, 6.2, 7))]
        for i in range(16): button(k, (.30 + k.u(-.10, .10), y + .004, -.18 + k.u(-.08, .06)), k.u(.007, .012), k.pick([BRASS * 1.2, OAT, MADDER * 1.3, WOAD * 1.6, BLACK * 2]))
        # the clamp: a padded board on two cheeks, the strap held by a bar at each end
        c = A(.45, h + .20, .13); k.spot('slab', c); 
        for sx in (-1, 1): k.board((.45 + sx * .20, y, -.10), (.45 + sx * .20, h + .29, .015), .05, .035, 'oldwood', up=(0, 0, 1), tint=HONEYW * .7); k.board((.45 + sx * .20, y + .014, -.12), (.45 + sx * .20, y + .014, .30), .055, .028, 'oldwood', tint=HONEYW * .7)
        k.board((.18, y + .035, .285), (.72, y + .035, .285), .05, .04, 'oldwood', tint=HONEYW * .75)
        with k.at(c, pitch=-53):
            k.block((0, 0, -.045), (.60, .40, .030), 'oldwood', tint=HONEYW * .62, r=.008, cross=4); k.block((0, 0, -.022), (.575, .375, .022), 'fleece' if False else 'linen', tint=A(.26, .22, .20), r=.010, cross=4)
            q = np.linspace(-.262, .262, 61); t_ = np.clip((q + .212) / .412, 0, 1); wd = .072 + .003 * np.cos(q * 22); seam = .020 * np.sin(t_ * 2 * np.pi) + .015; o = np.ones(61)      # two hides: the darker one runs on under the lighter, the seam holds them (seam_station.gd, hole)
            for lo, hi, z0, z1, t in ((-wd * .96, wd, -.012, -.0042, A(.17, .115, .080)), (-wd, seam, -.0042, 0., A(.27, .185, .125))): S = lambda y_, z: np.c_[q, y_, z * o]; V = np.concatenate([S(lo, z0), S(lo, z1 - .0016), S(lo + .002, z1), S(hi - .002, z1), S(hi, z1 - .0016), S(hi, z0)]); F = quads(6, 61); k.add(V, F, np.c_[V[:, 0], V[:, 1] + V[:, 2]] * 1.8, 'leather', np.repeat(A([t * .35, t * .45, t, t, t * .45, t * .35]), 61, 0), flip=None, crease=35.)
            for sx in (-1, 1): k.board((sx * .268, -.155, .008), (sx * .268, .155, .008), .030, .024, 'oldwood', up=(0, 0, 1), wear=1.6, tint=DARKW * .8, cross=3); [k.ball((sx * .268, sy * .115, .021), (.012, .012, .006), 'metal', 2, BRASS) for sy in (-1, 1)]
            for s in (-1, 1): k.tube([(a, .062 * s + .002 * np.cos(a * 22), .0003 if s < 0 else -.0039) for a in np.linspace(-.24, .24, 25)], .0012, 'leather', 4, n=25, tint=A(.16, .10, .06), caps=False)      # the creased line along each edge
        for i in range(3):
            with k.at((.80 + .0 * i, y + .015, .10 + i * .05), yaw=168 + 6 * i): awl(k, .06 + .02 * i)


def reel_lying(k, p, tint):
    with k.at(p, yaw=k.u(0, 90)): reel(k, .075, .036, tint)


def hand(k):
    """The hand with the awl, as it lies on the strap; the station shows and moves it."""
    c = A(TAB[0] + .45, FL + 1.10, TAB[2] + .13)
    with k.group('Hand', c), k.at(c, pitch=-53), k.at((0, 0, .002), yaw=142.6, roll=30): awl(k, .12); k.at
    with k.group('Hand', c), k.at(c, pitch=-53), k.at((0, 0, .002), yaw=142.6, roll=30), k.at((-.178, 0, 0)): glove(k, x=0., r=.0165, arm=(-.40, -.02, .16), tint=A(.44, .33, .24), sleeve=A(.30, .13, .12))


# ------------------------------------------------------------------ the trade

def bolts(k):
    """The left wall: cloth in rolls, sorted round the dyer's wheel, ribbons on a rod across the top."""
    with k.at((-W + .03, 0, .17), yaw=90):
        L, n, m, gap, dp = 2.9, 5, 6, .455, .50; col = L / n
        k.block((0, 1.50, .01), (L, 2.8, .02), 'oldwood', tint=BOARDS * .7, cross=3, step=.5); k.box((-L / 2, 0, 0), (L / 2, 2.95, dp + .02))
        for i in range(n + 1): x = -L / 2 + i * col; k.board((x, FL, dp / 2), (x, 2.93, dp / 2), dp, .040, 'oldwood', up=(1, 0, 0), wear=1.3, tint=HONEYW * .85, step=.3)
        for j in range(m + 1): y = FL + .10 + j * gap; k.board((-L / 2, y, dp / 2), (L / 2, y, dp / 2), dp, .036, 'oldwood', wear=1.3, tint=HONEYW * .9, step=.3)
        k.board((-L / 2 - .06, 2.97, dp / 2 + .02), (L / 2 + .06, 2.97, dp / 2 + .02), dp + .10, .06, 'oldwood', wear=1.6, tint=HONEYW * .8, cross=2)
        for i in range(n):
            for j in range(m):
                x0, y0 = -L / 2 + i * col + .03, FL + .118 + j * gap; w = col - .06; t0 = ((n - 1 - i) + .5 * j / m) / n; r = k.u(.078, .092)
                if (i, j) in ((1, 4), (3, 1), (4, 3)): [folded(k, (x0 + q, y0, .27), .24, .34, 6, [dye(t0 + .03 * z) * 1.15 for z in range(3)]) for q in (.13, .39)]; continue
                c = [(r + q * 2.04 * r, r) for q in range(int(w / (2.04 * r)))]; c += [(a[0] + r * 1.02, r + 1.75 * r) for a in c[:-1]]
                for q, (cx, cy) in enumerate(c):
                    if k.r.random() < .10 and q >= len(c) - 1: continue
                    with k.at((x0 + cx, y0 + cy, .015 + k.u(0, .02)), roll=k.u(0, 360) * 0): bolt(k, dp - .05 + k.u(-.02, .05), r * k.u(.93, 1.), dye(t0 + k.u(-.045, .045)) * k.u(.95, 1.25), ['linen', 'linen', 'damask', 'fleece'][int(k.u(0, 4))], tail=.16 if k.r.random() < .06 and cy < r * 1.1 and False else 0)
        k.tube([(-L / 2 + .1, 3.17, .36), (L / 2 - .1, 3.17, .36)], .012, 'metal', 8, n=4, tint=BRASS); [k.tube([(x, 3.0, .36), (x, 3.17, .36)], .010, 'metal', 6, n=3, tint=BRASS) for x in (-L / 2 + .1, 0, L / 2 - .1)]
        for i in range(17):
            x = -L / 2 + .22 + i * .155
            if abs(x) < .05: continue
            with k.at((x - .02, 3.17, .36), yaw=90): k.lathe([(.02, 0), (.075, .0), (.078, .004), (.078, .036), (.075, .04), (.02, .04)], 'damask', 16, dye(i / 16) * 1.35, flip=None) if False else k.tube([(0, 0, 0), (0, 0, .040)], .078, 'damask', 18, n=2, tint=dye(i / 16) * 1.35)


def counter(k):
    """Mirelle's: painted panels with needles and thread carved on them, a brass rule along the edge, cloth being measured."""
    x, z, L, d, h = CNT
    with k.at((x, FL, z)):
        k.block((0, h * .46, 0), (L - .06, h * .88, d - .06), 'oldwood', tint=BOARDS * .85, cross=3); k.board((-L / 2 - .04, h - .03, .02), (L / 2 + .04, h - .03, .02), d + .10, .06, 'oldwood', wear=1.6, tint=PINE * .80, cross=4); k.board((-L / 2, .06, .01), (L / 2, .06, .01), .12, d + .02, 'oldwood', up=(0, 0, 1), tint=BOARDS * .75); f = d / 2 - .025
        for i in range(3):
            c = (i - 1) * .56; [k.board((c + a * .24, h * .47 + b0, f), (c + a1 * .24, h * .47 + b1, f), .06, .035, 'oldwood', up=(0, 0, 1), tint=BOARDS * 1.25) for a, a1, b0, b1 in ((-1, 1, .33, .33), (-1, 1, -.33, -.33), (-1, -1, -.33, .33), (1, 1, -.33, .33))]
            k.tube([(c - .13, h * .47 - .20, f + .012), (c + .10, h * .47 + .16, f + .014), (c + .135, h * .47 + .215, f + .014)], [.003, .008, .010], 'metal', 8, n=8, tint=BRASS * 1.3); q = np.linspace(0, 1, 40); k.tube(np.c_[c + .12 - .24 * q + .07 * np.sin(q * 12.5), h * .47 + .19 - .36 * q + .055 * np.cos(q * 12.5) - .055, np.full(40, f + .013)], .0055, 'linen', 6, n=60, tint=[MADDER * 1.4, WELD * 1.2, ROSEC * 1.2][i])
        k.box((-L / 2, 0, -d / 2), (L / 2, h, d / 2 + .05)); y = h + .001
        k.block((0, y + .003, d / 2 + .035), (L - .2, .006, .028), 'metal', tint=BRASS * 1.1, r=.001); [k.tube([(-L / 2 + .15 + i * .05, y + .0075, d / 2 + .022), (-L / 2 + .15 + i * .05, y + .0075, d / 2 + (.034 if i % 4 else .046))], .0011, 'metal', 4, n=2, tint=BLACK) for i in range(int((L - .3) / .05))]
        u, v = np.meshgrid(np.linspace(-1, 1, 14), np.linspace(0, 1, 26)); s = v * 1.05; Yc = np.where(s < .50, .012 + .008 * np.sin(s * 16) * (s < .4), .012 - np.clip(s - .50, 0, 9) * .98); Zc = np.where(s < .50, -.20 + s, .335 + .018 * np.sin(u * 7 + 1) * np.clip(s - .5, 0, 1) * 2); k.sheet(np.dstack([.42 + u * .25 * (1 - .12 * np.clip(s - .5, 0, 1)), y + Yc, Zc]), 'damask', tint=MADDER * 1.3, thick=.005)
        with k.at((.16, y + .078, -.12), yaw=90): bolt(k, .52, .066, MADDER * 1.3, 'damask')
        for i, (qx, t) in enumerate(((-.74, BRASS * 1.2), (-.61, OAT), (-.48, WOAD * 1.6))):                # jars of buttons
            with k.at((qx, y, -.13 + .03 * (i % 2))):
                with k.surface('glass'): k.lathe([(.048, 0), (.052, .01), (.052, .12), (.040, .135), (.040, .15)], 'glaze', 14, hexc('dfe8e4'), flip=None)
                [button(k, (np.cos(a) * q, .012 + .0135 * (n_ // 7), np.sin(a) * q), .011, A(t) * k.u(.8, 1.2)) for n_ in range(49) for a, q in ((n_ * 2.4, .034 * ((n_ % 7) / 7) ** .5),)]; k.tube([(0, .150, 0), (0, .168, 0)], .043, 'oldwood', 12, n=2, tint=HONEYW * .7)
        openbook(k, (-.56, y, .12), 6, .9); lantern(k, (-.80, y, .14), 1.05, BRASS, power=9); pincushion(k, (-.22, y, .13), .042, WELD * 1.1); [reel_lying(k, (-.30 + .08 * i, y + .038, -.18), dye(.2 + .27 * i) * 1.1) for i in range(3)]


def figures(k):
    """The window's lady by the door, a cloak beside the stair's foot, the harness under the landing."""
    with k.at((-1.62, FL, 2.98), yaw=158): gown(k, 1.42, A(.13, .19, .32), BRASS * 1.1, OAT * 1.05, seed=2); form(k, 1.42, OAT * .9); k.box((-.32, 0, -.32), (.32, 1.6, .32))
    with k.at((-3.02, FL, -1.55 + .0), yaw=70): form(k, 1.46, OAT * .8); cloak(k, 1.46, A(.17, .29, .17), RUST); k.box((-.30, 0, -.30), (.30, 1.6, .30))
    with k.at((3.02, FL, -2.72), yaw=-52): form(k, 1.44, A(.40, .36, .30)); harness(k, 1.44, TAN * 1.05); k.box((-.25, 0, -.25), (.25, 1.6, .25))


def packs(k):
    """The back wall: Bram's packs on their pegs over the bench where hides are cut."""
    with k.at((.0, 0, -D + .04)):
        L = 2.5; k.block((0, 2.02, .012), (L, 1.62, .022), 'oldwood', tint=BOARDS * .8, cross=3, step=.4)
        for y in (2.74, 1.93): k.board((-L / 2, y, .05), (L / 2, y, .05), .12, .05, 'oldwood', up=(0, 0, 1), wear=1.5, tint=HONEYW * .85, cross=2)
        for i, (x, y, s, t, c, r) in enumerate(((-.86, 2.12, .98, TAN, MOSS * 1.15, MADDER), (0, 2.13, 1.06, A(.30, .19, .12), WOAD * 1.1, WELD), (.88, 2.12, .95, PALEHIDE * .85, RUST * 1.05, MOSS), (-.94, 1.36, .86, A(.26, .18, .13), OAT * .85, PLUMC * 1.2), (-.18, 1.35, .84, PALEHIDE * .8, PLUMC * 1.25, OAT), (.60, 1.36, .88, TAN, A(.22, .24, .26), WELD))):
            with k.at((x, y, .07), yaw=k.u(-5, 5)): pack(k, s, t * 1.05, c, A(r) * 1.1); k.tube([(0, .50 * s, .0), (0, .50 * s, .09), (0, .525 * s, .10)], .014, 'oldwood', 7, n=6, tint=HONEYW)
    with k.at((.35, FL, -D + .42)):                                              # the bench
        L = 2.1; k.board((-L / 2, .80, 0), (L / 2, .80, 0), .62, .08, 'oldwood', wear=2., tint=HONEYW * .95, cross=5); [k.board((s * .92, 0, zz), (s * .92, .77, zz), .09, .09, 'oldwood', up=(0, 0, 1), wear=1.8, tint=HONEYW * .75) for s in (-1, 1) for zz in (-.20, .20)]; k.board((-.95, .24, 0), (.95, .24, 0), .50, .035, 'oldwood', tint=HONEYW * .75); k.box((-L / 2, 0, -.32), (L / 2, .84, .32)); y = .841
        n = 14; th = np.linspace(0, 2 * np.pi, 37); q = 1 + .16 * np.sin(th * 4 + .6) + .10 * np.sin(th * 3); rr = np.linspace(0, 1, 7)[:, None]; k.sheet(np.dstack([-.55 + rr * q * np.cos(th) * .36, y + .006 + .004 * np.sin(rr * 9 + th * 3), .02 + rr * q * np.sin(th) * .24]), 'leather', tint=PALEHIDE * .95, thick=.004)
        for i in range(4): belt(k, [(-.05 + i * .055, y + .004, -.24), (-.05 + i * .055, y + .004, 0), (-.05 + i * .055, y + .004, .30), (-.05 + i * .055, y - .03, .325), (-.05 + i * .055, y - .30 - .07 * (i % 3), .33)], .040, .006, [TAN, A(.24, .15, .10), PALEHIDE * .8, TAN * .8][i], out=(0, .55, 1), stitched=i % 2 == 0, buckle=None)
        with k.at((.36, y, -.10), yaw=-20): k.block((0, .05, 0), (.20, .10, .14), 'oldwood', tint=HONEYW * .6, r=.01, cross=2); [k.tube([(-.07 + i * .035, .10, -.03 + .03 * (i % 2)), (-.07 + i * .035, .20, -.03 + .03 * (i % 2))], [.010, .013], 'oldwood', 8, n=3, tint=[HONEYW * .5, PINE * .7, DARKW][i % 3]) for i in range(5)]
        with k.at((.62, y + .02, .05), yaw=200): hammer(k, .30, .8, SOOT * 1.5)
        for i in range(12): k.tube([(.80 + .05 * (i % 4) + np.cos(t) * .019, y + .003 + .002 * (i // 4), -.12 + .055 * (i // 4) + np.sin(t) * .016) for t in np.linspace(0, 6.283, 13)], .0032, 'metal', 5, n=13, tint=[BRASS, STEEL * .8][i % 2], caps=False, flip=None)
        candle(k, (.98, y, .16), .10, .022, True, dish=BRASS); k.lamp((.98, y + .30, .18), (1., .64, .32), 7, size=.05)
        for i in range(5):                                                        # hides rolled under it
            with k.at((-.78 + i * .34, .34 + .01 * (i % 2), -.22)): bolt(k, .46, .085 + .01 * (i % 2), [TAN, PALEHIDE * .9, A(.25, .17, .12), PALEHIDE, TAN * .8][i], 'leather')


def stove(k):
    """In the corner under the loft: a round stove of green tiles, irons warming on its shelf."""
    with k.at((-3.05, FL, -2.98), yaw=42):
        G = A(.13, .27, .22)
        for y0, y1, r in ((.0, .14, .42), (.14, .84, .37), (.84, .93, .43), (.93, 1.50, .30), (1.50, 1.58, .345)): k.lathe([(r - .015, y0), (r, y0 + .012), (r, y1 - .012), (r - .02, y1), (.0, y1)], 'tiles' if y1 - y0 > .2 else 'glaze', 28, G * (1.15 if y1 - y0 > .2 else .85), crease=35., flip=None, gloss=1.3)
        k.lathe([(.30, 1.58), (.22, 1.68), (.13, 1.74), (.09, 1.78)], 'glaze', 24, G, flip=None); k.tube([(0, 1.74, 0), (0, 2.5, 0), (0, UP - .1, 0)], .088, 'metal', 14, n=8, tint=SOOT * 1.5); [k.tube([(0, y, 0), (0, y + .03, 0)], .098, 'metal', 14, n=2, tint=BRASS * .8) for y in (1.8, 2.8)]
        with k.at((0, .46, .355)):                                               # its door stands open on the coals
            k.block((0, 0, -.02), (.34, .30, .05), 'metal', tint=SOOT * 1.3, r=.01, cross=2); k.block((0, .0, .010), (.25, .21, .012), 'metal', tint=(.03, .025, .025), r=.004); [k.board((-.14, y, .022), (.14, y, .022), .022, .016, 'metal', up=(0, 0, 1), tint=SOOT * 1.6, wear=0) for y in (-.12, .12)]
            with k.group('Coals', (0, -.07, .03)): coals(k, (0, -.07, .02), .11, .035, .05, 55, lambda u: 1., (.010, .020))
            with k.at((-.155, 0, .03), yaw=-105): k.block((.13, 0, 0), (.26, .24, .018), 'metal', tint=SOOT * 1.7, r=.006, cross=2); k.ball((.23, 0, .02), .014, 'metal', 1, BRASS)
        k.spot('coals', (0, .42, .40)); k.lamp((0, .46, .50), (1, 1, 1), 15, kind='brew', size=.07); k.lamp((0, .75, .95), (1, 1, 1), 20, kind='brew', size=.16); k.box((-.42, 0, -.42), (.42, 1.6, .42))
        [flatiron(k, (np.sin(a) * .345, .93, np.cos(a) * .345), 90 + np.degrees(a)) for a in (-.75, .1, .9)]


def loftlife(k):
    """On the loft: the loom with a half-made Wall on it, a wheel for thread, Mirelle's bed under the eaves' window."""
    with k.at((0, UP, -DU + .42)):                                               # the loom
        Lw, h = 1.75, 2.25; k.box((-Lw / 2 - .1, 0, -.32), (Lw / 2 + .1, 2.2, .32))
        for s in (-1, 1): k.board((s * Lw / 2, 0, -.10), (s * Lw / 2, h, -.10), .12, .10, 'oldwood', up=(0, 0, 1), wear=1.6, tint=HONEYW * .8, cross=2); k.board((s * Lw / 2, .06, -.32), (s * Lw / 2, .06, .32), .10, .10, 'oldwood', wear=1.5, tint=HONEYW * .75)
        for y, r in ((h - .08, .055), (.55, .060)): k.tube([(-Lw / 2 - .10, y, -.02), (Lw / 2 + .10, y, -.02)], r, 'oldwood', 12, n=6, tint=HONEYW * .95)
        k.board((-Lw / 2, 1.62, .03), (Lw / 2, 1.62, .03), .05, .03, 'oldwood', up=(0, 0, 1), tint=PINE * .9); wv = 1.55; X, Y = np.meshgrid(np.linspace(-wv / 2, wv / 2, 63), np.linspace(.60, 1.30, 29)); f = lambda x: 1.02 + .13 * np.sin(x * 4.3) + .06 * np.sin(x * 11 + 1) + .17 * np.exp(-((x + .28) / .22) ** 2); lit = f(X)
        C = np.where((Y < .68)[..., None], np.where((np.floor(X * 14) % 2 == 0)[..., None], WELD, MADDER * 1.2), np.where((Y < lit)[..., None], np.where((np.sin(X * 23 + Y * 31) + np.sin(X * 9 - Y * 17) > .3)[..., None], A(.25, .29, .38), A(.17, .20, .29)), np.where((np.hypot(X - .42, (Y - 1.18)) < .085)[..., None], WELD * 1.5, A(.44, .33, .30)))); k.sheet(np.dstack([X, Y, .04 + 0 * X]), 'embroidery' if False else 'linen', tint=C, thick=.010)
        for x in np.linspace(-wv / 2, wv / 2, 78): k.tube([(x, 1.29, .040), (x, 1.62, .046), (x, h - .10, .035)], .0021, 'linen', 4, n=3, tint=OAT)
        for i in range(9): x = -.70 + i * .175; k.tube([(x, 1.29, .05), (x + .01, 1.16, .065), (x + .005, 1.02 - .04 * (i % 3), .065)], .003, 'linen', 4, n=6, tint=dye(i / 9) * 1.3); k.ball((x + .005, .99 - .04 * (i % 3), .067), (.013, .040, .013), 'linen', 1, dye(i / 9) * 1.4)
        k.lamp((-.9, 1.95, .75), (1., .70, .42), 10, size=.08)
    stool(k, (.15, UP, -DU + 1.12), cushion=ROSEC)
    with k.at((1.95, UP, -3.42), yaw=-18):                                        # the spinning wheel
        c = A(.12, .62, 0); r = .37; [k.tube([(c[0] + np.cos(t) * r * q, c[1] + np.sin(t) * r * q, 0) for t in np.linspace(0, 6.283, 37)], w, 'oldwood', 8, n=37, tint=HONEYW * .9, caps=False, flip=None) for q, w in ((1., .020), (.97, .012))]; k.tube([c - [0, 0, .06], c + [0, 0, .06]], .035, 'oldwood', 10, n=3, tint=HONEYW * .7)
        for i in range(10): a = i / 10 * 6.283; k.tube([c + A(np.cos(a), np.sin(a), 0) * .03, c + A(np.cos(a), np.sin(a), 0) * r * .5, c + A(np.cos(a), np.sin(a), 0) * r], [.007, .012, .007], 'oldwood', 7, n=8, tint=HONEYW * .9)
        k.board((-.55, .26, 0), (.40, .18, 0), .16, .05, 'oldwood', wear=1.6, tint=HONEYW * .8, cross=2); [k.tube([(x, y, z * .3), (x + dx, 0, z)], [.020, .014], 'oldwood', 8, n=4, tint=HONEYW * .75) for x, y, z, dx in ((-.48, .24, .10, -.06), (-.48, .24, -.10, -.06), (.32, .18, .16, .10), (.32, .18, -.16, .10))]; [k.tube([(.12, .20, s * .07), (.12, .64, s * .07)], .016, 'oldwood', 8, n=3, tint=HONEYW * .8) for s in (-1, 1)]
        k.tube([(-.42, .25, 0), (-.42, .66, 0)], .016, 'oldwood', 8, n=4, tint=HONEYW * .8); k.tube([(-.42, .62, -.09), (-.42, .62, .09)], .010, 'metal', 6, n=3, tint=STEEL); k.lathe([(.02, .66), (.028, .74), (.020, .92), (0, .94)], 'oldwood', 8, HONEYW * .8) if False else k.tube([(-.42, .66, 0), (-.40, .98, .02)], .010, 'oldwood', 6, n=3, tint=HONEYW * .8); k.ball((-.40, .98, .02), (.065, .13, .065), 'fleece', 3, OAT * 1.1, lump=.2); k.tube([(-.42, .60, 0), (c[0], c[1] + r, 0)], .0016, 'linen', 4, n=2, tint=OAT); k.tube([(-.42, .60, 0), (c[0], c[1] - r, 0)], .0016, 'linen', 4, n=2, tint=OAT); k.box((-.55, 0, -.25), (.5, 1.0, .25))
    for i in range(7): k.ball((1.15 + .11 * (i % 4), UP + .055 + .08 * (i // 4), -DU + .30 + .06 * (i % 2)), .060, 'linen', 2, dye(i / 6) * 1.25)
    with k.at((-WU + .62, UP, -DU + 1.02)):                                       # the bed
        for x in (-.46, .46): k.board((x, .30, -.95), (x, .30, .95), .20, .06, 'oldwood', up=(1, 0, 0), tint=HONEYW * .85, wear=1.6)
        for z, h in ((-.97, 1.0), (.97, .55)): k.board((-.46, h * .6, z), (.46, h * .6, z), h * .7, .05, 'oldwood', up=(0, 0, 1), tint=HONEYW * .85, wear=1.6, cross=3); [k.board((x, 0, z), (x, h + .06, z), .08, .08, 'oldwood', up=(0, 0, 1), tint=HONEYW * .75) for x in (-.46, .46)]
        with k.at((0, .30, 0)): k.cushion(.86, 1.86, .17, 'linen', OAT, puff=.2)
        with k.at((0, .45, -.70)): k.cushion(.60, .36, .13, 'linen', CREAM)
        with k.at((.10, .54, -.62), yaw=20, pitch=-14): k.cushion(.34, .30, .11, 'embroidery', ROSEC * 1.2)
        u, v = np.meshgrid(np.linspace(-.50, .50, 18), np.linspace(-.35, .97, 20)); side = np.clip(np.abs(u) - .42, 0, 1); k.sheet(np.dstack([np.clip(u, -.455, .455), .505 + .014 * np.sin(u * 14 + v * 6) - side * 2.2, v]), 'quilt', tint=A(.50, .34, .28), thick=.02); k.box((-.50, 0, -1.0), (.50, .55, 1.0)); k.spot('bed', (0, .55, 0))
    k.tube([(-WU + 1.32, UP + 2.18, -DU), (-WU + 1.32, UP + 2.18, -DU + 2.1)], .014, 'metal', 8, n=4, tint=BRASS); n, m = 14, 40; u = np.linspace(0, 1, m)[None]; v = np.linspace(0, 1, n)[:, None]; k.sheet(np.dstack([-WU + 1.32 + .045 * np.sin(u * 44) * (.6 + .4 * v), UP + 2.17 - v * 2.10 + 0 * u, -DU + .08 + u * .85 + 0 * v]), 'linen', tint=PLUMC * 1.4)
    with k.at((3.45, UP, -DU + .34)): k.block((0, .24, 0), (.95, .44, .50), 'oldwood', wear=1.7, tint=BOARDS * 1.05, r=.02, cross=4); k.board((-.49, .49, 0), (.49, .49, 0), .54, .07, 'oldwood', wear=1.7, tint=BOARDS * 1.2, cross=4); folded(k, (-.18, .525, 0), .34, .28, 4, (ROSEC, OAT, WOAD * 1.3, WELD)); lantern(k, (.24, .525, .02), 1.05, BRASS, power=10); k.box((-.49, 0, -.27), (.49, .55, .27))
    k.spot('owner', (-2.55, UP, -2.45)); k.spot('upstairs', (2.05, UP, -2.75)); chain(k, (-1.75, TOP - .30, -2.6), (-1.75, UP + 2.45, -2.6), .014, .0034); lantern(k, (-1.75, UP + 1.98, -2.6), 1.45, BRASS, power=15)


def overhead(k):
    """Lamps under pleated shades, a patchwork of the outpost on the long wall."""
    for (x, y, z), t, r, p in (((TAB[0] - .25, 2.95, TAB[2] + .15), ROSEC * 1.15, .33, 34), ((-2.05, 2.95, .95), WELD * 1.05, .25, 20), ((.25, 2.75, -2.75), A(.48, .33, .22), .22, 17), ((-.35, 3.35, 2.35), TEALC * 1.7, .24, 17)): shade(k, (x, y, z), r, r * .92, t, p, UP - .2 if z < -2 else 4.95 if False else TOP - .28)
    chain(k, (3.02, UP - .24, -2.45), (3.02, 2.72, -2.45), .014, .0034); lantern(k, (3.02, 2.25, -2.45), 1.4, BRASS, power=13)
    with k.at((-WU + .05, 0, .75), yaw=90):
        n = 7; m = 5; s = .36; g = np.random.default_rng(8)
        for i in range(n):
            for j in range(m):
                x0, y0 = -n * s / 2 + i * s, 6.35 - (j + 1) * s; a, b = dye(g.random()) * 1.15, [OAT, dye(g.random()) * 1.1][int(g.integers(2))]; z = lambda x, y: .03 + .018 * np.sin(x * 5 + y * 2); c = A([(x0, y0), (x0 + s, y0), (x0 + s, y0 + s), (x0, y0 + s)]); mid = c.mean(0); kind = (i * 2 + j) % 3
                P = [np.r_[q, z(*q)] for q in c]; M = np.r_[mid, z(*mid) + .010]
                for e in range(4): k.add(A([P[e], P[(e + 1) % 4], M]), A([[0, 1, 2]]).astype(int), A([P[e], P[(e + 1) % 4], M])[:, :2], 'linen', [a, b][(e if kind == 0 else e // 2 if kind == 1 else e + i) % 2], flip=False)
        w, h_ = n * s / 2 + .05, m * s + .05; [k.board(p, q, .10, .022, 'damask', up=(0, 0, 1), tint=WOAD * 1.1, wear=0, step=.3) for p, q in (((-w, 6.37, .03), (w, 6.37, .03)), ((-w, 6.36 - h_, .03), (w, 6.36 - h_, .03)), ((-w, 6.36, .03), (-w, 6.36 - h_, .03)), ((w, 6.36, .03), (w, 6.36 - h_, .03)))]; k.tube([(-w - .1, 6.45, .05), (w + .1, 6.45, .05)], .022, 'oldwood', 10, n=5, tint=HONEYW)
        k.sheet(np.stack([A([(-w, 6.40, .008), (w, 6.40, .008)]), A([(-w, 6.36 - h_, .008), (w, 6.36 - h_, .008)])]), 'linen', tint=OAT * .6)


def litter(k):
    """By the door and about: umbrellas of cloth rolls in a barrel, a basket of mending, a ladder for the high shelves."""
    with k.at((-.98 - .0, FL, D - .30)): basket(k, (0, 0, 0), .17, .20, 'wool'); k.box((-.18, 0, -.18), (.18, .4, .18))
    with k.at((-1.38, FL, -3.25 + .02)): cask(k, (0, 0, 0), .21, .55, HONEYW * .8, True); [k.tube([(np.cos(i * 2.4) * .08, .05, np.sin(i * 2.4) * .08), (np.cos(i * 2.4) * .16, 1.0 + .09 * (i % 4), np.sin(i * 2.4) * .14)], .048, ['linen', 'damask'][i % 2], 10, n=3, tint=dye(i / 7) * 1.2) for i in range(7)]; k.box((-.22, 0, -.22), (.22, 1.0, .22))
    for s in (-1, 1): k.board((-3.02, FL, 1.05 + s * .19), (-3.14 - .02, 3.02, 1.05 + s * .17), .07, .035, 'oldwood', up=(0, 0, 1), tint=PINE * .8)
    for i in range(8): y = .32 + i * .34; k.tube([(-3.02 - .14 * (y - FL) / 2.96, y, .86), (-3.02 - .14 * (y - FL) / 2.96, y, 1.24)], .016, 'oldwood', 8, n=3, tint=PINE * .85)


def make(k):
    shell(k); loftfloor(k); stair(k); table(k); hand(k); bolts(k); counter(k); figures(k); packs(k); stove(k); loftlife(k); overhead(k); litter(k); age(k, (((-3.05, 2.4, -3.3), .8, .35),), ((0, 3.6), (-.1, 1.6), (-1.9, 1.3)))
