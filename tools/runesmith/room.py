"""The inside of Vell the Runesmith's, middle of the floor at the origin, +Z out
of the front door: a tall blue-grey hall under a painted night sky. A shard of the
Wall hangs over the round table where stones are cut, floor stones laid in rings
about it; the foot of the tower comes through the front right corner; Vell's counter
and the staffs on the right, the stair on the left over shelves of books, and under
the loft the first stone, the jewel cabinets and the small furnace rings are cast in."""
import importlib.util, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, '..', q) for q in ('armory', 'emberforge', 'lily_house')]
from smithing import *
_s = importlib.util.spec_from_file_location('hall', os.path.join(HERE, '..', 'armory', 'room.py')); H = importlib.util.module_from_spec(_s); _s.loader.exec_module(H)      # the Armory's masonry, rails and candles, at this hall's measures

FL, UP = FLOOR, 3.95
W, D, WU, DU, TOP = 4.14, 3.64, 4.59, 4.09, 6.80
WINDOWS = [('front', -2.25), ('front', 1.95), ('back', 2.25), ('back', -2.25), ('right', -2.), ('left', -2.), ('left', 2.)]
UPPER = [('front', -3.3), ('front', 0.), ('back', 3.3), ('back', 0.), ('back', -3.3), ('right', -2.225), ('left', -2.225), ('left', 2.225)]
WW, WY, WH, UY, UH = .95, 1.976, 1.25, 5.51, 1.15
GZ, STX, ST0, ST1 = -1.85, -3.06, 2.95, -1.85       # the loft's edge; the stair's open side, foot and head
TOWER = (4.75, 3.80, 1.75)
TAB = A(-.80, 0, -.35)              # the table, and the middle of the floor's rings
CNT = (2.55, .96, 2.2, .60, 1.02)
STONES = [A(.345, .42, .52), A(.32, .395, .50), A(.38, .44, .52), A(.325, .38, .46), A(.375, .415, .47)]
# four woods, so that nothing looks sawn from one tree: pale ash, silvered driftwood, near-black walnut, red cherry
ASH, DRIFT, WALN, CHERRY = A(.74, .82, .90), A(.50, .62, .82), A(.27, .29, .33), A(.50, .33, .31)
GLOW, SILVER, DEEP = hexc('9fb8ff'), A(.55, .57, .60), A(.12, .13, .26)
H.W, H.D, H.WU, H.DU, H.TOP, H.WINDOWS, H.UPPER, H.GZ, H.STONES, H.OAK, H.R, H.U = W, D, WU, DU, TOP, WINDOWS, UPPER, GZ, STONES, ASH * .62, Room(W, D, 311, FL - .07, UP + .02, bulge=.012, cove=0), Room(WU, DU, 312, UP - .10, TOP, bulge=.014, cove=0)
R, U = H.R, H.U
def grime(V): V = A(V).reshape(-1, 3); low = np.clip(.5 - V[:, 1], 0, .5) * .7; f = np.exp(-(((V - [3.4, 2.2, -3.4]) / [.6, .9, .6]) ** 2).sum(1)); return np.clip(1 - .5 * f - low * (1 + .4 * noise3(V, 55, 1.3)) + .06 * noise3(V, 56, .8), .2, 1.15)[:, None]
H.grime = grime

RUNES = [[[(0, -1), (0, 1)], [(0, 1), (.6, .45), (0, 0)]], [[(-.4, -1), (-.4, 1), (.45, .35), (-.4, 0), (.5, -1)]], [[(0, -1), (0, 1)], [(-.55, .5), (0, 1), (.55, .5)]], [[(-.45, -1), (-.45, 1)], [(.45, -1), (.45, 1)], [(-.45, .3), (.45, -.3)]], [[(.4, 1), (-.4, 0), (.4, -1)]], [[(0, -1), (0, 1)], [(-.5, -.1), (.5, .5)]], [[(-.5, -1), (0, 1), (.5, -1)], [(-.3, -.2), (.5, .25)]], [[(-.5, .9), (.5, -.9)], [(.5, .9), (-.5, -.9)], [(0, 1), (0, -1)]]]


def tome(k, p, w=.035, h=.2, d=.14, tint=RED, spine=0, lean=0., yaw=0.):
    """A book for full shelves: the gilded spine, plain boards, a block of pages; a tenth of props.book."""
    def box(x0, x1, y0, y1, z0, z1, mat, t):
        V = A([(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]); F = [(4, 5, 6), (4, 6, 7), (3, 2, 6), (3, 6, 7), (0, 3, 7), (0, 7, 4), (1, 6, 2), (1, 5, 6)]; T = V[A(F).astype(int)].reshape(-1, 3); k.add(T, np.arange(24).reshape(-1, 3), T[:, [0, 1]] + T[:, 2:3], mat, t, flip=None if False else False, crease=20.)
    with k.at(p, yaw=yaw, roll=lean):
        n = 4; a = np.linspace(-np.pi / 2, np.pi / 2, n); sx = np.sin(a) * w / 2; sz = d / 2 + np.cos(a) * w * .22; P = np.stack([np.c_[sx, np.full(n, y), sz] for y in (0, h)]); su, sv = spine % 4, spine // 4
        uv = np.stack([np.stack(np.broadcast_arrays((su + .02 + .96 * (a / np.pi + .5)) / 4, np.full(n, (sv + (.995 if y == 0 else .005)) / 2)), -1) for y in (0, h)]); k.add(P.reshape(-1, 3), quads(2, n), uv.reshape(-1, 2), 'spines', tint, flip=False)
        for sg in (-1, 1): box(*sorted((sg * w / 2, sg * (w / 2 - .003))), 0, h, -d / 2, d / 2, 'leather', A(tint) * 1.02)
        box(-w / 2 + .003, w / 2 - .003, .006, h - .006, -d / 2, d / 2 - .006, 'parchment', A(.52, .5, .46))
import props; props.book = tome


def rune(k, i, s, mat='metal', tint=BRASS, r=.010, z=0., emit=0.):
    """One rune of rods, s from its middle to its top, standing in XY."""
    for l in RUNES[i % len(RUNES)]: k.tube([(x * s, y * s, z) for x, y in l] if len(l) == 2 else np.vstack([np.linspace(A(l[j]), A(l[j + 1]), 4)[:-1 if j < len(l) - 2 else 4] for j in range(len(l) - 1)]) @ A([[s, 0, 0], [0, s, 0]]) + [0, 0, z], r, mat, 6, tint=tint, emit=emit, flat=.6)


# ------------------------------------------------------------------ walls, floor, sky

def shell(k):
    joint = lambda V: np.clip(A(.20, .215, .235) * grime(V), 0, 1)
    def wash(V): V = A(V).reshape(-1, 3); n = noise3(V, 91, 1.1)[:, None]; m = noise3(V, 92, 3.1)[:, None]; return np.clip(A(.43, .435, .50) * (1 + .09 * n + .07 * m) * (1 - .22 * np.clip(1 - (V[:, 1:2] - UP) / .6, 0, 1)), 0, 1)
    for i, s in enumerate(('front', 'back', 'left', 'right')):
        h = H.holes(s); R.wall(k, s, h, 'plaster', joint, step=.24); H.courses(k, R, s, FL, UP - .02, h, 700 + i, 1.05, tones=STONES)
        U.wall(k, s, H.holes(s, True), 'plaster', wash, step=.24); Wx = U.hd if s in ('left', 'right') else U.hw; o = U.inward(s)
        for y in (UP + .55, TOP - .12): a = U.pt(s, [-Wx, Wx], [y] * 2, .03); k.board(a[0], a[1], .17, .10, 'oldwood', up=o, wear=2.4, tint=WALN * 1.25, cross=2)
        H.courses(k, U, s, UP, UP + .48, [], 740 + i, 1.05, tones=STONES)
        us = {'front': (-4.5, -2.5, -.85, .85, 2.4), 'back': (-4.5, -2.5, -.85, .85, 2.5, 4.5), 'left': (-4.0, -1.45, 1.45, 4.0), 'right': (-4.0, -1.45, 1.0)}[s]
        for u in us: a = U.pt(s, [u, u + k.u(-.02, .02)], [UP + .6, TOP - .15], .025); k.board(a[0], a[1], k.u(.15, .19), .09, 'oldwood', up=o, wear=2.2, tint=WALN * 1.25 * k.u(.9, 1.1), cross=2)
        for a_, b_ in {'left': ((-1.3, -.1), (1.3, .1)), 'right': ((-1.3, -.2),), 'front': ((-2.35, -1.1), (.95, 2.2)), 'back': ((-2.35, -1.0), (2.35, 1.0))}[s]: q = U.pt(s, [a_, b_], [UP + .66, TOP - .22], .025); k.board(q[0], q[1], .12, .07, 'oldwood', up=o, wear=2.2, tint=WALN * 1.25, cross=2)
    for s, L in (('front', W), ('right', D), ('left', D), ('back', W)):         # the ledge where the walls grow thinner
        hd = {'front': (0, 1), 'back': (0, -1), 'left': (-1, 0), 'right': (1, 0)}[s]; u = -L - .4
        while u < L + .35: l = min(k.u(.6, 1.0), L + .4 - u); p = A(u + l / 2, UP - .055, hd[1] * (D + .20)) if hd[1] else A(hd[0] * (W + .20), UP - .055, u + l / 2); k.block(p, (l - .008, .11, .56) if hd[1] else (.56, .11, l - .008), 'cutstone', along=0 if hd[1] else 2, r=.022, cross=3, tint=STONES[int(k.u(0, 5))] * 1.12); u += l
    floor(k); sky(k); tower(k)
    for up, L in ((False, WINDOWS), (True, UPPER)):
        for i, (s, u) in enumerate(L):
            y, h = (UY, UH) if up else (WY, WH); X, Z = (WU + .36, DU + .36) if up else (W + .36, D + .36); c = {'front': (u, y, Z), 'back': (u, y, -Z), 'left': (-X, y, u), 'right': (X, y, u)}[s]
            with k.at(c, yaw=R.yaw(s)):
                window(k, WW, h, i, 'oldwood', tuple(WALN * 1.3)); reveal(k, WW, h, WW + .20, h + .20, .37, 'cutstone', A(.37, .39, .42)); casing(k, WW + .20, h + .20, .385, 'oldwood', ASH * .62 if not up else DRIFT * .8, sill=.17); k.lamp((0, 0, .06), (1, 1, 1), WW * h, kind='sky:%s:%.2f:%.2f' % (s, WW - .1, h - .1))
    with k.at((0, 0, D + .36), yaw=180):
        for sx in (-1, 1):
            y = FL
            while y < DH - .02: h = min(k.u(.26, .42), DH - y); k.block((sx * (DW / 2 + .055), y + h / 2, .20), (.13 + k.u(0, .02), h - .008, .40), 'cutstone', tint=STONES[int(k.u(0, 5))] * k.u(1., 1.12), along=2, r=.018, cross=2); y += h
        k.block((0, DH + .17, .24), (DW + .74, .32, .34), 'cutstone', tint=STONES[2] * 1.1, r=.03, cross=4)
        with k.group('Runes'): [rune_at(k, (u, DH + .175, .425), i, .085) for i, u in enumerate((-.62, -.31, 0, .31, .62))]
        k.block((0, DH + .02, .10), (DW + .1, .04, .20), 'oldwood', tint=WALN); k.block((0, FL - .02, .16), (DW, .06, .42), 'cutstone', tint=(.40, .42, .44), r=.012, cross=3); k.lamp((0, 1.35, .10), (1, 1, 1), DW * 2.4, kind='sky:front:%.2f:2.50' % (DW - .1))


def rune_at(k, p, i, s, yaw=0., r=None, emit=.55):
    with k.at(p, yaw=yaw): rune(k, i, s, 'glaze', GLOW, r or s * .10, .003, emit * .7)


def floor(k):
    """Slate laid in rings about the table, a ring of brass runes let into it, a path worn from the door to the counter."""
    k.block((0, FL - .045, 0), (8.96, .02, 7.96), 'cutstone', wear=0, tint=(.14, .15, .165), step=3., cross=0); r0 = 0.; j = 0; c0 = TAB
    seg = lambda P, a, b: (lambda t: np.hypot(P[:, 0] - a[0] - t * (b[0] - a[0]), P[:, 2] - a[1] - t * (b[1] - a[1])))(np.clip(((P[:, 0] - a[0]) * (b[0] - a[0]) + (P[:, 2] - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2), 0, 1))
    while r0 < 6.4:
        r1 = r0 + (.62 if j == 0 else .34 if j == 1 else .28 if j == 2 else k.u(.50, .66)); n = 6 if j == 0 else 1 if False else max(8, int(2 * np.pi * r1 / (1.0 if j == 2 else .82))); a0 = k.u(0, 1)
        for i in range(n):
            t0, t1 = [(i + q) / n * 2 * np.pi + a0 for q in (0, 1)]; m = 7; e = A([0, .02, .2, .5, .8, .98, 1.]); T, Q = np.meshgrid(t0 + (t1 - t0) * (.006 / max(r1, .3) + (1 - .012 / max(r1, .3)) * e), r0 + .005 + (r1 - r0 - .010) * e)
            X, Z = c0[0] + Q * np.cos(T), c0[2] + Q * np.sin(T); inside = (np.abs(X) < W + .02) & (np.abs(Z) < D + .02)
            if not inside.any(): continue
            rim = np.zeros_like(X); rim[1:-1, 1:-1] = 1; P = np.stack([np.clip(X, -W - .02, W + .02), X * 0, np.clip(Z, -D - .02, D + .02)], -1).reshape(-1, 3); sd = k.seed(); P[:, 1] = (FL - .022 + rim * (.022 + k.u(-.003, .003) + .003 * noise3(P, sd, 4.).reshape(X.shape))).ravel()
            way = np.minimum.reduce([seg(P, (0, 3.6), (0, 1.0)), seg(P, (0, 1.6), (2.4, 1.7)), seg(P, (0, 2.6), (-3.5, 3.0)), seg(P, (0, 1.4), (.6, -2.6))]); worn = np.exp(-(way / .42) ** 2) * (1 + .4 * noise3(P, 19, 2.)); edge = np.clip(1 - np.minimum(W - np.abs(P[:, 0]), D - np.abs(P[:, 2])) / .5, 0, 1)
            base = A(.24, .26, .31) if j == 2 else [A(.37, .39, .42), A(.33, .355, .39), A(.40, .405, .41), A(.35, .36, .37)][int(k.u(0, 4))]
            k.add(P, quads(m, m), P[:, [0, 2]], 'cutstone', np.clip(base * k.u(.9, 1.1) * (1 + .30 * worn - .40 * edge)[:, None], 0, 1), flip=None if False else bool(np.cross(P[1] - P[0], P[m] - P[0])[1] < 0), crease=50., gloss=1.3)
        r0 = r1; j += 1
    for r in (.96, 1.24): k.tube([(c0[0] + r * np.cos(a), FL - .001, c0[2] + r * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 97)], .010, 'metal', 6, n=97, tint=BRASS * .95, caps=False, flat=.5, up=(0, 1, 0), flip=None)
    for i in range(16):
        a = i / 16 * 2 * np.pi
        with k.at((c0[0] + 1.10 * np.cos(a), FL + .001, c0[2] + 1.10 * np.sin(a)), yaw=90 - np.degrees(a) + 180), k.at(pitch=-90): rune(k, i * 3 + i // 5, .085, 'metal', BRASS, .0085)


def sky(k):
    """Boards painted as the night over the Wall, between dark beams; the stars are its own."""
    k.block((0, TOP + .06, 0), (2 * WU + .1, .02, 2 * DU + .1), 'oldwood', tint=(.05, .045, .045), cross=0, step=3., wear=0); z = -DU
    while z < DU: w = min(k.u(.30, .42), DU - z); k.board((-WU - .02, TOP + .025, z + w / 2), (WU + .02, TOP + .025, z + w / 2), w - .005, .04, 'starcloth', up=(0, -1, 0), tint=A(.56, .58, .66) * k.u(.88, 1.1), step=.4, cross=1, back=False); z += w
    for x in (-3.7, -1.85, .25, 2.1, 3.7):
        H.beam(k, (x, TOP - .17, -DU - .05), (x, TOP - .17, DU + .05), .24, .30, 'oldwood', WALN * 1.3)
        for s in (-1, 1):
            if x > 3 and s > 0: continue
            k.board((x, TOP - .32, s * (DU - .16)), (x, TOP - .70, s * (DU - .02)), .22, .28, 'cutstone', up=(0, 0, -s), taper=.6, r=.04, step=.08, cross=3, tint=STONES[2]); brace(k, (x, TOP - .60, s * (DU - .10)), (x, TOP - .30, s * (DU - .95)), (0, -.05, -s * .05), .06, 'oldwood', WALN * 1.3)
    g = np.random.default_rng(12)
    for i in range(34):                                                         # gilded stars nailed on, a moon among them
        x, z, s = g.uniform(-4.2, 4.2), g.uniform(-3.7, 3.7), g.uniform(.03, .075); 
        if min(abs(x - q) for q in (-3.7, -1.85, .25, 2.1, 3.7)) < .2: continue
        p = [(np.cos(a) * s * (1 if j % 2 == 0 else .36), np.sin(a) * s * (1 if j % 2 == 0 else .36)) for j, a in enumerate(np.linspace(0, 2 * np.pi, 9)[:-1] + g.uniform(0, 1))]
        with k.at((x, TOP - .002, z), pitch=90): slabwise(k, p, .012, .003, 'metal', BRASS * 1.1, soft=False)
    t = np.linspace(.6, 2 * np.pi - .6, 26); o = np.c_[np.cos(t), np.sin(t)] * .34; i_ = np.c_[np.cos(t[::-1]) * .30 + .13, np.sin(t[::-1]) * .27]
    with k.at((-1.0, TOP - .004, 1.6), pitch=90, roll=30): k.sweep(np.c_[(o + i_[::-1]) / 2, np.zeros(26)], np.stack([A([(-q, -.004), (q, -.004), (q, .010), (-q, .010)]) for q in np.maximum(np.linalg.norm(o - i_[::-1], axis=1) / 2, .004)]), 'metal', (0, 0, 1), BRASS * 1.1, crease=30., flip=None)


def tower(k):
    """The foot of the tower, curving into the corner on both floors, runes winding up it and a niche for the geode."""
    cx, cz, r = TOWER; g = np.random.default_rng(3); y = FL; j = 0; a0, a1 = np.radians(176), np.radians(276)      # the part inside the house, seen from its middle
    N = A(cx + r * np.cos(np.radians(224)), 1.42, cz + r * np.sin(np.radians(224)))
    while y < TOP - .05:
        h = min(g.uniform(.24, .36), TOP - .02 - y); q = a0 - g.uniform(0, .2)
        while q < a1:
            l = g.uniform(.26, .52) / r; lo, hi = q, min(q + l, a1 + .1); q += l; mid = (lo + hi) / 2; p = A(cx + r * np.cos(mid), y + h / 2, cz + r * np.sin(mid))
            if abs((mid - np.radians(224)) * r) < .34 and 1.02 < y + h / 2 < 1.95: continue
            T, Y = np.meshgrid(lo + (hi - lo) * A([0, .03, .25, .5, .75, .97, 1]), y + .005 + (h - .01) * A([0, .06, .5, .94, 1])); rim = np.zeros_like(T); rim[1:-1, 1:-1] = 1; V0 = np.stack([T * 3, Y, T], -1).reshape(-1, 3); sd = int(g.integers(9999)); q_ = r - .02 + rim * (g.uniform(.015, .04) + .012 * noise3(V0, sd, 5.).reshape(T.shape))
            V = np.stack([cx + q_ * np.cos(T), Y, cz + q_ * np.sin(T)], -1).reshape(-1, 3); F = quads(5, 7); a, b, c = V[F[len(F) // 2]]; out = A(np.cos(mid), 0, np.sin(mid)); k.add(V, F, np.stack([T * r, -Y], -1).reshape(-1, 2), 'cutstone', STONES[int(g.integers(5))] * g.uniform(.95, 1.10) * grime(V), flip=bool(np.cross(b - a, c - a) @ out < 0), crease=50.)
        y += h; j += 1
    T, Y = np.meshgrid(np.linspace(a0 - .1, a1 + .1, 24), A([FL - .05, 1.0, 1.95, TOP])); V = np.stack([cx + (r - .025) * np.cos(T), Y, cz + (r - .025) * np.sin(T)], -1); F = quads(4, 24); f_ = V.reshape(-1, 3)[F]; m = f_.mean(1); ok = ~((np.abs((np.arctan2(m[:, 2] - cz, m[:, 0] - cx) % (2 * np.pi) - np.radians(224)) * r) < .30) & (m[:, 1] > 1.) & (m[:, 1] < 1.95)); k.add(V.reshape(-1, 3), F[ok], np.stack([T * r, -Y], -1).reshape(-1, 2), 'cutstone', A(.19, .205, .225), flip=bool(np.cross(f_[0][1] - f_[0][0], f_[0][2] - f_[0][0]) @ (m[0] - [cx, m[0][1], cz]) < 0))
    yaw = np.degrees(np.arctan2(np.cos(np.radians(224)), np.sin(np.radians(224))))
    with k.at((N[0], 0, N[2]), yaw=yaw):                                          # the niche: a stone box behind a dressed arch
        for sx in (-1, 1): k.block((sx * .33, 1.42, -.19), (.08, .86, .42), 'cutstone', along=1, tint=A(.24, .26, .29), cross=1); k.block((sx * .36, 1.33, .02), (.13, .68, .12), 'cutstone', along=1, r=.02, cross=3, tint=STONES[2] * 1.12)
        k.block((0, 1.42, -.40), (.70, .95, .05), 'cutstone', tint=A(.20, .22, .27), cross=3); k.block((0, 1.90, -.18), (.72, .06, .44), 'cutstone', tint=A(.2, .22, .25)); k.block((0, .975, -.06), (.92, .10, .52), 'cutstone', r=.025, cross=4, tint=STONES[2] * 1.12)
        for j in range(7): a = np.pi * (j + .5) / 7; k.board((.30 * np.cos(a), 1.64 + .24 * np.sin(a), .03), (.46 * np.cos(a), 1.64 + .42 * np.sin(a), .03), .145 + .03 * abs(np.sin(a)), .12, 'cutstone', up=(0, 0, 1), taper=1.35, r=.012, step=.05, cross=2, tint=STONES[j % 5] * 1.12)
        geode(k, (0, 1.03, -.14), .25)
        k.lamp((0, 1.5, .12), (1, 1, 1), 5, kind='magic', size=.08)
    with k.group('Runes'):
        for i in range(17):
            t = i / 16; a = np.radians(lerp(188, 262, (t * 3.2) % 1)); y = lerp(.55, TOP - .5, t)
            if abs(np.degrees(a) - 224) < 17 and .8 < y < 2.2: continue
            rune_at(k, (cx + (r + .035) * np.cos(a), y, cz + (r + .035) * np.sin(a)), i * 5 + i // 3, .13, np.degrees(np.arctan2(np.cos(a), np.sin(a))))
    k.box((3.35, 0, 2.55), (4.2, 3.9, 3.7)); k.box((3.75, 0, 2.2), (4.2, 3.9, 2.6)); k.box((3.05, 0, 3.0), (3.4, 3.9, 3.7))


def geode(k, p, r):
    """A split stone full of violet teeth, its hollow toward +Z."""
    with k.at(p):
        a = np.linspace(0, 2 * np.pi, 33)[:, None]; q = np.linspace(0, np.pi / 2, 7)[None]; V = np.stack([r * np.sin(q) * np.cos(a), r * .95 + r * .95 * np.sin(q) * np.sin(a), -r * .7 * np.cos(q) + .02 + 0 * a], -1); V = V * (1 + .05 * noise3(V.reshape(-1, 3), 5, 9.).reshape(33, 7))[..., None]
        k.add(V.reshape(-1, 3), quads(33, 7), np.stack(np.broadcast_arrays(a * r, q * r), -1).reshape(-1, 2), 'cutstone', A(.26, .24, .25), flip=None, crease=70.); I = V * [.86, .86, .8] + [0, r * .13, .015]; k.sheet(I, 'glaze', tint=hexc('6a4aa8'), thick=0)
        for i in range(70):
            t, u = k.u(0, 6.283), np.sqrt(k.u(.02, .92)); b = A(np.cos(t) * u * r * .80, r * .95 + np.sin(t) * u * r * .80, -r * .55 * np.sqrt(1 - u * u)); d = unit(A(0, r * .95, r * .45) - b); h = k.u(.035, .085) * r / .25; w = h * .24
            k.tube([b, b + d * h * .72, b + d * h], [w, w * .86, .001], 'glaze', 6, n=3, tint=lerp(hexc('7a55c8'), hexc('d9c8ff'), k.u(0, 1)), crease=15., gloss=1.6, emit=.16)


# ------------------------------------------------------------------ loft and stair

def grown(k, p, y1, tint=DRIFT):
    """A post that grew that way: a trunk, its forks holding the beam."""
    x, z = p; k.limb([(x, FL - .02, z), (x + .03, .9, z - .02), (x - .02, 1.9, z + .02), (x, y1 - .75, z)], [.15, .115, .105, .115], 16, tint=tint, mat='bark', ridge=.10)
    for dx, dz in ((-.62, 0), (.62, 0), (0, .10)): k.limb([(x, y1 - .95, z), (x + dx * .45, y1 - .50, z + dz), (x + dx, y1 - .02, z + dz * .6)], [.085, .066, .055], 12, tint=tint, mat='bark', ridge=.10)
    k.ball((x, FL + .05, z), (.24, .11, .24), 'cutstone', 3, STONES[2], lump=.08); k.box((x - .16, 0, z - .16), (x + .16, 3.4, z + .16))


def loft(k):
    z = -DU
    while z < GZ - .01: w = min(k.u(.18, .27), GZ - z); b = k.u(-1.5, .5); [k.board((a, UP - .02, z + w / 2), (c - .005, UP - .02, z + w / 2), w - .006, .045, 'oldwood', wear=1.3, tint=DRIFT * k.u(.90, 1.15), step=.3, cross=1, back=False) for a, c in ((-WU, b), (b, WU))]; z += w
    k.block((0, UP - .07, (GZ - D) / 2), (2 * W, .03, GZ + D), 'oldwood', tint=DRIFT * .62, cross=4, step=.5)
    for x in np.arange(-3.8, 4.0, .62): k.board((x, UP - .16, -D), (x, UP - .16, GZ - .08), .11, .15, 'oldwood', tint=WALN * 1.4, step=.4)
    H.beam(k, (-W, UP - .22, GZ - .02), (W, UP - .22, GZ - .02), .22, .30, 'oldwood', WALN * 1.5, sag=0)
    for x in (-2.62, 1.12): grown(k, (x, GZ - .02), UP - .36)
    H.rail(k, (STX, GZ), (WU - .02, GZ)); [H.newel(k, x, GZ, UP - .30, UP + 1.06) for x in (STX, -.95, 1.12, 3.0)]
    k.box((-WU, UP - .25, -DU), (WU, UP, GZ)); k.box((STX - .07, UP, GZ - .07), (WU, UP + 1.08, GZ + .07))


def stair(k):
    """Up the left wall, its open side one bookcase that climbs with it."""
    n = 20; rise = (UP - FL) / n; run = (ST0 - ST1) / n; w = STX + W; mid = (STX - W) / 2; line = lambda z: FL + (ST0 - z) / (ST0 - ST1) * (UP - FL)
    for i in range(n):
        z = ST0 - (i + .5) * run; y = FL + (i + 1) * rise
        k.board((-W, y - .03, z - .012), (STX + .03, y - .03, z - .012), run + .045, .06, 'oldwood', wear=1.8, tint=ASH * k.u(.52, .66), cross=2, step=.25); k.block((mid, y - rise / 2 - .03, z + run / 2 - .02), (w, rise - .04, .025), 'oldwood', tint=WALN * 1.4, cross=1, step=.4)
    for x in (STX, -W + .03): k.board((x, FL + .02, ST0 + .04), (x, UP - .06, ST1 - .02), .28, .05, 'oldwood', up=(1, 0, 0), wear=1.6, tint=WALN * 1.5, cross=2)
    P = [A(STX, line(z) - .02, z) for z in np.linspace(ST0 - .02, ST1 + .02, 24)]; k.board(P[0] + [0, .98, 0], P[-1] + [0, .98, 0], .11, .07, 'oldwood', up=(0, 1, 0), wear=1.5, tint=CHERRY * 1.1, cross=2); [H.turned(k, p + [0, .05, 0], .90) for p in P[1:-1]]; H.newel(k, STX, ST0 + .06, FL, FL + 1.16)
    for z, y in ((1.1, 2.9), (-.55, 3.1)): k.board((-W, y - .02, z), (-W + .20, y - .02, z), .16, .04, 'oldwood', tint=WALN * 1.5); lantern(k, (-W + .13, y, z), 1.2, BRASS, power=12)
    k.spot('stair', (mid, FL, ST0)); k.spot('stair', (mid, UP, ST1)); k.box((STX - .10, 0, -1.85), (STX + .04, 1.9, 2.05)); k.box((-W, 0, 1.0), (STX, 1.55, 1.12))
    zs = np.linspace(2.02, -1.80, 6); pal = [NIGHT, PLUM, TEAL, INK, CLAY, HONEY, CREAM, A(.30, .13, .12), A(.17, .20, .30)]
    k.block((STX - .32, 1.0, .1), (.03, 1.9, 3.8), 'oldwood', along=2, tint=WALN * .9, cross=4, step=.4)
    for a, b in zip(zs[:-1], zs[1:]):                                            # one bay after another, each taller
        top = min(line(a) - .16, 3.1); m = max(1, int(round((top - FL - .1) / .40))); gap = (top - FL - .10) / m
        k.board((STX - .16, FL, a), (STX - .16, top + .05, a), .30, .04, 'oldwood', up=(0, 0, 1), tint=WALN * 1.5, step=.3)
        for i in range(m + 1): k.board((STX - .16, FL + .08 + i * gap, a), (STX - .16, FL + .08 + i * gap, b), .30, .032, 'oldwood', wear=1.3, tint=WALN * 1.6, step=.3)
        for i in range(m):
            y = FL + .098 + i * gap; L = a - b - .06
            with k.at((STX - .13, y, a - .03), yaw=90):
                if k.r.random() < .72: books(k, (0, 0, 0), L * k.u(.7, 1.), h=(gap * .55, gap * .80), d=(.13, .18), pal=pal)
                else: [k.pick([lambda x: jar(k, (x, 0, 0), .05, .14, k.pick([TEAL, PLUM, CREAM])), lambda x: crystal(k, (x, 0, 0), .16, k.pick([GLOW, LILAC, hexc('9fe0d0')]), 4, .15), lambda x: stack(k, (x, 0, 0), 4, .20), lambda x: scrolls(k, (x, 0, 0))])(x) for x in np.arange(.12, L - .08, .20)]


def scrolls(k, p):
    with k.at(p):
        for i, (x, y) in enumerate(((-.05, .025), (0, .025), (.05, .025), (-.025, .068), (.025, .068), (0, .11))): k.tube([(x, y, -.13), (x, y, .10 + .02 * (i % 3))], .023, 'parchment', 10, n=3, tint=(.52, .48, .40)); k.tube([(x, y, .02), (x, y, .035)], .0245, 'linen', 10, n=2, tint=OX * 1.3)


# ------------------------------------------------------------------ the table and what hangs over it

def shardform(k, p, r, h, seed, tint=GLOW, emit=.4, n=7, flip=False):
    """Raw as it came out of the rock: seven long faces, a tip that broke."""
    g = np.random.default_rng(abs(int(seed))); a = (np.arange(n) + g.uniform(-.25, .25, n)) / n * 2 * np.pi; w = g.uniform(.75, 1.12, n); hs = [g.uniform(*q, n) for q in ((.12, .24), (.42, .56), (.68, .86))]; s = -1 if flip else 1
    rows = [np.c_[np.cos(a) * r * w * f, h * y * s, np.sin(a) * r * w * f] for f, y in zip((.78, 1., .80), hs)]; tip = A(g.uniform(-.3, .3) * r, h * s, g.uniform(-.3, .3) * r); T = [];
    for j in range(n):
        i = (j + 1) % n; T += [[(0, 0, 0), rows[0][i], rows[0][j]], [rows[2][j], rows[2][i], tip]]
        for u, v in ((0, 1), (1, 2)): T += [[rows[u][j], rows[u][i], rows[v][i]], [rows[u][j], rows[v][i], rows[v][j]]]
    V = A([[A(q) for q in t] for t in T]).reshape(-1, 3) + A(p); face = np.repeat(g.uniform(.35, 1.4, len(V) // 3), 3); e = emit * (.55 + .45 * noise3(V, seed, 3.)) * face; t = lerp(A(tint), A(.5, .5, .5), .25 * (1 + noise3(V, seed + 1, 2.))[:, None]) * (.45 + .45 * face)[:, None]; F = np.arange(len(V)).reshape(-1, 3)
    k.add(V, F, V[:, [0, 1]], 'glaze', np.clip(t, 0, 1), flip=None if False else bool(s < 0), crease=8., emit=np.clip(e, 0, 1), gloss=1.7, weld=False)


def table(k):
    """Where stones are cut: a drum of the Wall's own rock, a brass turning plate, a slate propped on it."""
    x, _, z = TAB
    with k.at((x, FL, z)):
        k.lathe([(.50, 0), (.50, .07), (.43, .11), (.36, .18), (.33, .40), (.34, .58), (.42, .72), (.56, .79), (.58, .82), (.58, .90), (.56, .92), (0, .925)], 'cutstone', 40, STONES[1] * 1.05, crease=38.); k.lathe([(.515, .922), (.52, .930), (.50, .934), (.48, .930), (.475, .922)], 'metal', 48, BRASS, flip=None)
        with k.group('Runes'):
            for i in range(9):
                a = i / 9 * 2 * np.pi; rune_at(k, (.350 * np.cos(a), .49, .350 * np.sin(a)), i * 3 + 1, .085, np.degrees(np.arctan2(np.cos(a), np.sin(a))))
        k.box((-.50, 0, -.50), (.50, 1.0, .50))
        k.lathe([(.30, .925), (.305, .94), (.295, .955), (0, .957)], 'metal', 36, SOOT * 1.6)
        for sx in (-1, 1): k.board((sx * .20, .955, -.20), (sx * .20, 1.19, -.115), .045, .03, 'oldwood', up=(0, 0, 1), tint=CHERRY); k.board((sx * .20, .965, -.19), (sx * .20, .965, .19), .045, .025, 'oldwood', tint=CHERRY)
        k.board((-.26, .985, .175), (.26, .985, .175), .045, .035, 'oldwood', tint=CHERRY * 1.1)
        # the slate on its rest: its face is what the station draws on
        c = A(0, 1.10, .03); k.spot('slab', c)
        with k.at(c, pitch=-53):
            q = np.linspace(-1, 1, 25); out = [(-.29, -.20), (.27, -.21), (.30, -.05), (.28, .15), (.20, .205), (-.05, .20), (-.24, .215), (-.305, .06)]
            P = rounded_poly(out, 64); m = len(P); V = np.vstack([np.c_[P, np.zeros(m) - .004], np.c_[P * .985, np.zeros(m)], np.c_[P, np.zeros(m) - .05], [[0, 0, 0]], [[0, 0, -.05]]]); F = []
            for i in range(m): j = (i + 1) % m; F += [[m + i, m + j, 3 * m], [i, j, m + i], [j, m + j, m + i], [2 * m + i, 2 * m + j, i], [2 * m + j, j, i], [2 * m + j, 2 * m + i, 3 * m + 1]]
            k.add(V, F, V[:, :2] + V[:, 2:3], 'cutstone', np.clip(A(.215, .235, .275) * (1 + .10 * noise3(V, 4, 9.))[:, None], 0, 1), flip=None, crease=30., gloss=.7)
        # chisels, a brush, chips
        for i in range(5):
            with k.at((.40 + .012 * i, .945, -.22 + i * .065), yaw=168 + 5 * i, roll=0): burin(k, i)
        with k.at((-.42, .945, .12), yaw=70): k.tube([(-.08, 0, 0), (.06, 0, 0)], .009, 'oldwood', 8, n=4, tint=ASH * .7); k.tube([(.06, 0, 0), (.11, 0, 0)], [.014, .019], 'fleece', 10, n=4, tint=(.42, .36, .28))
        for i in range(46): a, q = k.u(0, 6.283), k.u(.32, .54); k.ball((np.cos(a) * q, .934, np.sin(a) * q), k.u(.003, .011), 'cutstone', 1, A(.27, .29, .33), cut=.4)
        crystal(k, (-.44, .93, -.18), .13, GLOW, 4, .3); candle(k, (-.36, .93, -.34), .12, .024, True, dish=BRASS); k.lamp((-.36, 1.22, -.34), (1., .66, .34), 7, size=.05)
        k.lamp((.25, 1.75, .35), (1., .72, .42), 13, size=.09)
    # the shard, its claws, and the rings that go round it
    with k.group('Shard', (x, 3.55, z)):
        shardform(k, (x, 4.55, z), .235, 1.75, 5, flip=True, emit=.26); shardform(k, (x, 4.50, z), .20, .55, 9, emit=.26); [shardform(k, (x + .26 * np.cos(a), 4.35 - .1 * i, z + .26 * np.sin(a)), .065, .55 + .1 * i, 20 + i, flip=True, emit=.22) for i, a in enumerate((.4, 1.9, 3.2, 4.6, 5.6))]
    k.spot('shard', (x, 3.7, z))
    for i in range(3):                                                          # iron claws from a ring under the beams
        a = i * 2 * np.pi / 3 + .3; c, q = np.cos(a), np.sin(a); k.tube([(x + c * .30, 5.35, z + q * .30), (x + c * .40, 5.0, z + q * .40), (x + c * .36, 4.55, z + q * .36), (x + c * .17, 4.22, z + q * .17)], [.026, .024, .018, .006], 'metal', 10, n=16, tint=SOOT * 1.6); chain(k, (x + c * .30, 5.36, z + q * .30), (x + c * .55, TOP - .30, z + q * .55), .024, .0055)
    k.tube([(x + .30 * np.cos(a), 5.35, z + .30 * np.sin(a)) for a in np.linspace(0, 6.283, 33)], .022, 'metal', 8, n=33, tint=SOOT * 1.6, caps=False, flip=None)
    for name, r, w in (('RingA', .62, .05), ('RingB', .80, .042)):
        with k.group(name, (x, 3.75, z)):
            t = np.linspace(0, 2 * np.pi, 73); k.sweep(np.c_[x + r * np.cos(t), t * 0 + 3.75, z + r * np.sin(t)], A([(-.006, -w), (.006, -w), (.006, w), (-.006, w)]), 'metal', (0, 1, 0), BRASS, caps=False, crease=30., flip=None)
            for i in range(12): a = i / 12 * 2 * np.pi; rune_at(k, (x + (r + .008) * np.cos(a), 3.75, z + (r + .008) * np.sin(a)), i * 5 + int(r * 10), w * .66, np.degrees(np.arctan2(np.cos(a), np.sin(a))), emit=.6)
            for i in range(4): a = i * np.pi / 2; k.ball((x + r * np.cos(a), 3.75 + w + .02, z + r * np.sin(a)), .020, 'glaze', 2, [GLOW, LILAC, HONEY, hexc('9fe0d0')][i], emit=.2, gloss=1.6)
    for dy, e in ((3.35, 46), (4.15, 26), (2.75, 22)): k.lamp((x, dy, z + .02), (1, 1, 1), e, kind='magic', size=.22)


def rounded_poly(p, n):
    P = A(p); P = np.vstack([P, P[:1]]); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; q = np.linspace(0, d[-1], n, endpoint=False); X = np.c_[np.interp(q, d, P[:, 0]), np.interp(q, d, P[:, 1])]; return (np.roll(X, 1, 0) + 2 * X + np.roll(X, -1, 0)) / 4


def burin(k, i=0, l=.15):
    """A cutter: a turned grip, a brass collar, a ground point toward +X at the origin."""
    k.tube([(-l, 0, 0), (-l + .015, 0, 0), (-l * .72, 0, 0), (-l * .5, 0, 0)], [.012, .016, .012, .009], 'oldwood', 10, n=12, tint=[CHERRY, ASH * .7, WALN * 1.6][i % 3], tips=True); k.tube([(-l * .52, 0, 0), (-l * .44, 0, 0)], .0095, 'metal', 10, n=3, tint=BRASS); k.tube([(-l * .46, 0, 0), (-.018, 0, 0), (0, 0, 0)], [.0045, .0045, .0006], 'metal', 8, n=8, tint=STEEL * 1.1, gloss=1.6)


def hand(k):
    """The hand that cuts, as it lies on the slate; the station shows and moves it."""
    c = A(TAB[0], FL + 1.10, TAB[2] + .03)
    with k.group('Hand', c), k.at(c, pitch=-53), k.at((0, 0, .002), yaw=123, roll=23.6), k.at((0, 0, 0), roll=0):
        burin(k, 0, .235)
        with k.at((-.155, 0, 0)): glove(k, x=0., r=.013, arm=(-.40, -.02, .16), tint=A(.30, .25, .24), sleeve=A(.12, .10, .20))


# ------------------------------------------------------------------ the trade

def staff(k, kind, l=1.72):
    """Standing on the origin. Every one from another tree."""
    g = k.r; wood = [ASH * .62, DRIFT * .85, WALN * 1.7, CHERRY * .95, A(.40, .38, .30)][kind % 5]; b = .03
    if kind % 3 == 1: q = np.linspace(0, 1, 40); k.tube(np.c_[.014 * np.sin(q * 26), q * l, .014 * np.cos(q * 26)], .0165, 'oldwood', 9, n=60, tint=wood)
    else: k.limb([(0, 0, 0), (b * g.uniform(-1, 1), l * .35, 0), (b * g.uniform(-1, 1), l * .7, b * .5), (0, l, 0)], [.015, .018, .020, .022], 10, tint=wood * 1.05, mat='bark' if kind % 3 == 2 else 'oldwood', ridge=.08)
    k.tube([(0, -.002, 0), (0, .05, 0)], [.018, .020], 'metal', 9, n=3, tint=BRASS * .8); k.tube([(0, l * .52, 0), (0, l * .63, 0)], .0225, 'leather', 10, n=14, tint=[HIDE, OX, INK, WALN][kind % 4])
    gem = [GLOW, LILAC, hexc('9fe0d0'), hexc('ffb070'), hexc('f0f4ff')][kind % 5]
    with k.at((0, l, 0)):
        if kind % 6 == 0:                                                       # claws round a crystal
            for i in range(4): a = i * np.pi / 2; c, s = np.cos(a), np.sin(a); k.tube([(0, -.03, 0), (c * .055, .04, s * .055), (c * .06, .12, s * .06), (c * .025, .20, s * .025)], [.016, .013, .010, .003], 'oldwood', 7, n=10, tint=wood)
            shardform(k, (0, .01, 0), .036, .19, int(g.integers(999)), gem, .4)
        elif kind % 6 == 1: k.tube([(np.cos(t) * .085, .10 + np.sin(t) * .085, 0) for t in np.linspace(-1.35, 4.4, 26)], np.interp(np.linspace(0, 1, 26), [0, .5, 1], [.016, .013, .004]), 'metal', 8, n=30, tint=SILVER); k.ball((0, .105, 0), .036, 'glaze', 3, gem, emit=.4, gloss=1.7)
        elif kind % 6 == 2: [k.limb([(0, -.02, 0), (c * .05, .07, s * .03), (c * (.10 + .02 * i), .19 + .03 * i, s * .05)], [.016, .011, .004], 8, tint=wood, ridge=.05) for i, (c, s) in enumerate(((1, .3), (-1, .6), (.3, -1), (-.4, 1)))]; k.leaves([(c * .10, .19, s * .06) for c, s in ((1, .3), (-1, .6), (.4, -1), (-.5, 1), (.7, 1), (-.8, -.6))], [(c, .7, s) for c, s in ((1, .3), (-1, .6), (.4, -1), (-.5, 1), (.7, 1), (-.8, -.6))], [(0, 1, 0)] * 6, .055, .028, (.30, .38, .22), sway=.1); k.ball((0, .10, 0), .024, 'glaze', 2, gem, emit=.4, gloss=1.7)
        elif kind % 6 == 3: t = np.linspace(.75, 5.5, 26); k.sweep(np.c_[np.cos(t) * .080, .10 + np.sin(t) * .080, t * 0], np.stack([A([(-.005, -q), (.005, -q), (.005, q), (-.005, q)]) for q in .004 + .022 * np.sin(np.linspace(0, np.pi, 26))]), 'metal', (0, 0, 1), BRASS, crease=30., flip=None); k.ball((.03, .10, 0), .019, 'glaze', 2, gem, emit=.4)
        elif kind % 6 == 4: k.lathe([(.022, -.02), (.034, 0), (.026, .03), (.016, .05)], 'metal', 12, BRASS, flip=None); k.ball((0, .10, 0), .056, 'glaze', 3, gem, emit=.30, gloss=1.8); [k.tube([(np.cos(a) * .03, .03, np.sin(a) * .03), (np.cos(a) * .062, .10, np.sin(a) * .062), (0, .165, 0)], .005, 'metal', 6, n=10, tint=BRASS) for a in (0, 2.09, 4.19)]
        else: q = np.linspace(0, 1, 40); k.tube(np.c_[np.sin(q * 11) * .06 * (1 - q) + .0, q * .02 + .09 + np.cos(q * 11) * -.07 * (1 - q), q * 0], np.linspace(.019, .006, 40), 'oldwood', 9, n=44, tint=wood); shardform(k, (0, .16, 0), .02, .09, 4, gem, .4)
    for i in range(int(g.integers(0, 3))): q = l * (.86 + .04 * i); k.tube([(.018, q, .012), (.03 + .01 * i, q - .08, .02), (.028, q - .16 - .03 * i, .02)], .0016, 'linen', 4, n=5, tint=OX); k.leaves([(.028, q - .16 - .03 * i, .02)], [(.1, -1, 0)], [(0, 0, 1)], .09, .020, k.pick([CREAM, INK, TEAL]), 'petal', sway=.1)


def staffwall(k):
    """The right wall behind Vell: staffs upright in a cradle of ash wood, wands in a rack above them."""
    with k.at((W - .05, 0, .42), yaw=-90):
        L = 3.0
        k.board((-L / 2, FL + .09, .20), (L / 2, FL + .09, .20), .34, .10, 'oldwood', wear=1.7, tint=ASH * .55, cross=2); k.board((-L / 2, 1.18, .13), (L / 2, 1.18, .13), .16, .05, 'oldwood', wear=1.4, tint=ASH * .6); [k.board((s * L / 2, FL, .13), (s * L / 2, 2.62, .11), .20, .06, 'oldwood', up=(1, 0, 0), wear=1.5, tint=ASH * .52) for s in (-1, 1)]
        k.box((-L / 2, 0, 0), (L / 2, 1.9, .34))
        for i in range(11): x = -L / 2 + .20 + i * .26; 
        for i in range(11):
            x = -L / 2 + .20 + i * .26
            with k.at((x, FL + .14, .22), pitch=-3.4, yaw=k.u(-30, 30) * 0): staff(k, i, 1.62 + .10 * ((i * 7) % 4) / 2)
        for y in (2.44, 2.62, 2.80):                                               # wands, lying on brass pins
            for i in range(6):
                x = -L / 2 + .30 + i * .49 + .05 * (y > 2.5); t = [ASH * .7, WALN * 1.8, CHERRY, DRIFT][int(k.u(0, 4))]; k.tube([(x - .17, y, .10), (x - .07, y, .10), (x + .17, y + .004, .10)], [.012, .009, .004], 'oldwood', 8, n=9, tint=t, tips=True); k.ball((x - .175, y, .10), .014, 'glaze', 2, k.pick([GLOW, LILAC, HONEY, hexc('9fe0d0')]), emit=.25); [k.tube([(x + q, y - .008, .03), (x + q, y - .010, .105), (x + q, y + .006, .115)], .0035, 'metal', 5, n=6, tint=BRASS) for q in (-.09, .09)]
        k.block((0, 2.62, .035), (L - .04, .56, .03), 'damask', tint=A(.17, .14, .27), cross=3)
        k.board((-L / 2 - .1, 2.98, .12), (L / 2 + .1, 2.98, .12), .24, .06, 'oldwood', wear=1.5, tint=ASH * .55)
        for x in (-1.25, 0., 1.2): lantern(k, (x, 3.01, .12), 1.05, BRASS, power=11)
        k.lamp((-.75, 2.6, .85), (1., .70, .40), 14, size=.1); k.lamp((.75, 2.6, .85), (1., .70, .40), 14, size=.1)


def ringtray(k, w=.34, d=.22, n=(6, 3), cloth=A(.20, .10, .26)):
    k.block((0, .010, 0), (w, .02, d), 'oldwood', tint=CHERRY * .8, r=.004); k.cushion(w - .03, d - .03, .030, 'damask', cloth, n=9, puff=.2)
    for i in range(n[0]):
        for j in range(n[1]):
            x, z = (i - (n[0] - 1) / 2) * (w - .06) / n[0], (j - (n[1] - 1) / 2) * (d - .05) / n[1]; m = [BRASS, SILVER, COPPER * 1.2][int(k.u(0, 3))]
            with k.at((x, .036, z), yaw=k.u(-15, 15)): k.tube([(np.cos(t) * .011, np.sin(t) * .011 + .004, 0) for t in np.linspace(0, 6.283, 13)], .0022, 'metal', 5, n=13, tint=m, caps=False, flip=None, gloss=1.5); k.ball((0, .017, 0), .0052, 'glaze', 1, k.pick([RED, SKY, HONEY, GLOW, LILAC, hexc('9fe0d0')]), gloss=1.8, emit=.1)


def amulet(k, p, l=.20, i=0):
    """Hanging from p on its cord."""
    with k.at(p):
        k.tube([(-.035, 0, 0), (-.022, -l * .6, .004), (0, -l, .008), (.022, -l * .6, .004), (.035, 0, 0)], .0017, 'leather' if i % 2 else 'metal', 5, n=22, tint=[SOOT, HIDE, BRASS][i % 3], caps=False)
        with k.at((0, -l - .025, .009)):
            if i % 4 == 0: k.lathe([(0, -.004), (.026, -.003), (.028, 0), (.026, .003), (0, .004)], 'metal', 16, SILVER, squash=lambda P: P[..., [0, 2, 1]], flip=None); rune(k, i, .016, 'glaze', GLOW, .0022, .005, .4)
            elif i % 4 == 1: k.ball((0, 0, 0), (.017, .023, .008), 'glaze', 2, k.pick([RED, HONEY, SKY]), gloss=1.8, emit=.1); k.tube([(np.cos(t) * .019, np.sin(t) * .025, 0) for t in np.linspace(0, 6.283, 17)], .003, 'metal', 5, n=17, tint=BRASS, caps=False, flip=None)
            elif i % 4 == 2: shardform(k, (0, .03, 0), .011, .07, i, k.pick([GLOW, LILAC]), .35, flip=True)
            else: t = np.linspace(.7, 5.6, 16); k.tube(np.c_[np.cos(t) * .020, np.sin(t) * .020, t * 0], np.r_[np.linspace(.0012, .0045, 8), np.linspace(.0045, .0012, 8)], 'metal', 6, n=18, tint=BRASS)


def counter(k):
    """Cherry wood, bowed toward the room, seven runes in brass along its front."""
    x, z, L, d, h = CNT
    with k.at((x, FL, z)):
        q = np.linspace(-L / 2, L / 2, 30); bow = lambda u: .14 * np.cos(np.pi * u / L)
        top = lambda u: d / 2 + bow(u); n = len(q); y0 = h - .10
        for (o, a, b, t, m) in ((-.04, .0, y0, CHERRY * .82, 'oldwood'),):
            V = np.stack([np.c_[q, np.full(n, yy), top(q) + o] for yy in np.linspace(a, b, 7)]); k.add(V.reshape(-1, 3), quads(7, n), np.stack([V[..., 1], V[..., 0]], -1).reshape(-1, 2), m, t, flip=None if False else bool(np.cross(V[0, 1] - V[0, 0], V[1, 0] - V[0, 0])[2] < 0), crease=60.)
        k.block((0, h * .45, -.02), (L - .02, h * .86, d - .10), 'oldwood', tint=CHERRY * .6, cross=2)
        for y, w_, t_ in ((.05, .05, .10), (y0 - .02, .035, .06)): k.sweep(np.c_[q, np.full(n, y), top(q) - .035], A([(-w_, -t_ / 2), (w_, -t_ / 2), (w_ * .7, t_ / 2), (-w_, t_ / 2)]), 'oldwood', (0, 1, 0), CHERRY * 1.0, crease=35., flip=None)
        P = np.vstack([np.c_[q, top(q) + .05], np.c_[q[::-1], np.full(n, -d / 2 - .02)]]); m = len(P); V = np.vstack([np.c_[P[:, 0], np.full(m, y), P[:, 1]] for y in (h - .065, h - .055, h - .010, h)]); V[m * 3:, [0, 2]] *= [.996, .99]; F = [f for r in range(3) for i in range(m) for f in ([r * m + i, r * m + (i + 1) % m, (r + 1) * m + i], [r * m + (i + 1) % m, (r + 1) * m + (i + 1) % m, (r + 1) * m + i])] + [[3 * m + i, 3 * m + i + 1, 3 * m + m - 2 - i] for i in range(n - 1)] + [[3 * m + i, 3 * m + m - 2 - i, 3 * m + m - 1 - i] for i in range(n - 1)] ; k.add(V, F, V[:, [2, 0]], 'oldwood', np.clip(ASH * .60 * (1 + .10 * noise3(V, 3, 2.))[:, None], 0, 1), flip=None, crease=40., gloss=1.2)
        for i, u in enumerate(np.linspace(-.86, .86, 7)):
            with k.at((u, h * .47, top(u) - .028), yaw=np.degrees(np.arctan(.14 * np.pi / L * np.sin(np.pi * u / L)))): k.block((0, 0, 0), (.21, .50, .022), 'oldwood', along=1, tint=CHERRY * 1.15, r=.008, cross=1); rune(k, i * 3 + 2, .15, 'metal', BRASS, .011, .014)
        k.box((-L / 2, 0, -d / 2), (L / 2, h, d / 2 + .10)); y = h + .001
        with k.at((.28, y, .12), yaw=-6): ringtray(k, .42, .26, (7, 3))
        with k.at((-.55, y, -.02), yaw=8): openbook(k, (0, 0, 0), s=1.05); 
        lantern(k, (-.96, y, .05), 1.15, BRASS, power=9); crystal(k, (.98, y, -.06), .20, GLOW, 5, .35)
        with k.at((.72, y, -.10)):                                               # a branch hung with amulets
            k.lathe([(.07, 0), (.075, .012), (.03, .03), (0, .03)], 'metal', 16, BRASS * .8); k.limb([(0, .02, 0), (.01, .22, .01), (-.02, .40, 0), (.01, .52, 0)], [.015, .012, .009, .004], 9, tint=DRIFT, ridge=.05)
            for i in range(8): a = i * 2.4; yy = .24 + i * .036; e = A(np.cos(a) * (.17 - .012 * i), yy + .06, np.sin(a) * (.12 - .008 * i)); k.limb([(0, yy, 0), e * [.5, 1, .5] + [0, -.01, 0], e], [.007, .005, .003], 7, tint=DRIFT, ridge=.05); amulet(k, e, .10, i)
        with k.at((-.12, y, .22), yaw=-20): k.cushion(.16, .14, .05, 'damask', A(.36, .10, .13), n=8); k.ball((0, .058 + .02, 0), .032, 'glaze', 3, hexc('ffb070'), emit=.25, gloss=1.8)
        k.lamp((.1, h + .75, .5), (1., .70, .42), 10, size=.08)


def firststone(k):
    """Under the loft, facing the door: the first stone Vell ever read, taller than a man, still awake."""
    with k.at((.02, FL, -D + .42)):
        k.block((0, .08, .05), (1.5, .16, .86), 'cutstone', r=.03, cross=5, tint=STONES[2] * 1.1); P = rounded_poly([(-.44, .12), (.46, .12), (.44, 1.2), (.36, 2.02), (.08, 2.34), (-.20, 2.22), (-.40, 1.75), (-.47, .9)], 72); m = len(P); c = A(0, 1.2); rows = []
        for f, zz in ((.90, -.17), (1., -.13), (1., .10), (.94, .15), (.60, .175), (0., .18)): Q = c + (P - c) * f; rows.append(np.c_[Q, np.full(m, zz)])
        V = np.vstack(rows); V += noise3(V, 8, 3.5)[:, None] * [.02, .012, .016] + noise3(V, 9, 11.)[:, None] * [.006, .004, .007]; F = quads(6, m, True) ; k.add(V, F, V[:, :2] + V[:, 2:3], 'cutstone', np.clip(A(.25, .28, .33) * (1 + .14 * noise3(V, 6, 5.))[:, None], 0, 1), flip=None, crease=45., gloss=.8); f_ = lambda x, yy: .192 + .016 * noise3(A([[x, yy, .17]]), 8, 3.5)[0]
        with k.group('Runes'):
            rune_at(k, (-.01, 1.52, f_(0, 1.5)), 7, .30, emit=.75); [rune_at(k, (u, yy, f_(u, yy)), i * 3, .085, emit=.6) for i, (u, yy) in enumerate([(-.26, 1.0), (-.09, 1.0), (.09, 1.0), (.26, 1.0), (-.26, .74), (-.09, .74), (.09, .74), (.26, .74), (-.18, .48), (0, .48), (.18, .48)])]
        k.box((-.75, 0, -.35), (.75, 2.2, .48)); k.lamp((0, 1.5, .62), (1, 1, 1), 15, kind='magic', size=.18); k.lamp((0, .7, .60), (1, 1, 1), 6, kind='magic', size=.14)
        for i, (u, zz, hh) in enumerate(((-.62, .34, .10), (-.54, .40, .16), (-.66, .24, .20), (.60, .36, .15), (.67, .28, .09), (.55, .28, .22), (.48, .42, .07))): candle(k, (u, .16, zz), hh, .024, True)
        for s in (-1, 1): k.lamp((s * .60, .52, .36), (1., .62, .30), 6, size=.06)


def cabinets(k):
    """Left under the loft: rings and amulets behind glass, in pale ash."""
    with k.at((-2.36, FL, -D + .30)):
        L, d = 1.62, .50; k.block((0, .42, 0), (L, .80, d), 'oldwood', along=0, tint=ASH * .50, wear=1.2, cross=3); k.board((-L / 2 - .04, .85, .02), (L / 2 + .04, .85, .02), d + .10, .05, 'oldwood', wear=1.5, tint=ASH * .62, cross=2); k.box((-L / 2, 0, -.3), (L / 2, 1.2, .30))
        for i in range(3):
            for j in range(2): u, yy = (i - 1) * .52, .26 + j * .36; k.block((u, yy, d / 2 + .008), (.47, .31, .02), 'oldwood', tint=ASH * .66 * k.u(.9, 1.08), r=.007, cross=1); k.ball((u, yy, d / 2 + .034), .017, 'metal', 2, BRASS); k.tube([(u - .15, yy + .08, d / 2 + .02), (u + .15, yy + .08, d / 2 + .02)], .003, 'metal', 5, tint=BRASS)
        for s in (-1, 1): [k.board((s * L / 2 * .97, .87, zz), (s * L / 2 * .97, 1.13, zz * (.2 if zz > 0 else 1) - (.0)), .025, .025, 'metal', up=(0, 0, 1), tint=BRASS * .9, wear=.2) for zz in (-.20, .24)]
        with k.surface('glass'): k.add([(-L / 2, .875, .25), (L / 2, .875, .25), (L / 2, 1.13, .05), (-L / 2, 1.13, .05)], [[0, 1, 2], [0, 2, 3]], [(0, 0), (1, 0), (1, .3), (0, .3)], 'glaze', hexc('eef4ff'), flip=False, gloss=.3)
        for i in range(4):
            with k.at((-.58 + i * .39, .885, .03), pitch=14): ringtray(k, .34, .24, (6, 3), [A(.20, .10, .26), A(.10, .14, .28), A(.30, .09, .12), A(.10, .20, .18)][i])
        k.board((-L / 2, 1.14, -.10), (L / 2, 1.14, -.10), .26, .03, 'oldwood', tint=ASH * .62); lantern(k, (.62, 1.155, -.12), 1.0, BRASS, power=9); crystal(k, (-.62, 1.155, -.12), .15, LILAC, 4, .3)
    # amulets on a rail across the window's foot
    k.tube([(-3.28, 1.30 + 1.45, -D + .20), (-1.40, 1.30 + 1.45, -D + .20)], .010, 'metal', 8, n=5, tint=BRASS); [amulet(k, (-3.18 + i * .155, 2.75, -D + .20), .16 + .07 * ((i * 5) % 3), i) for i in range(12)]


def furnace(k):
    """Right under the loft: the clay furnace no bigger than a barrel, where rings are cast, and its bench."""
    x, z = 3.34, -D + .62
    with k.at((x, FL, z), yaw=-24):
        k.lathe([(.46, 0), (.47, .08), (.42, .12), (.42, .34)], 'cutstone', 26, STONES[0], flip=None); k.lathe([(.40, .32), (.45, .42), (.46, .70), (.40, .98), (.27, 1.20), (.17, 1.32), (.15, 1.5)], 'cutstone', 30, np.clip(A([(.40, .29, .23)] * 5 + [(.30, .24, .21)] * 2), 0, 1), wob=.03, flip=None, gloss=.5)
        for y in (.46, .92): k.tube([(np.cos(t) * (.468 if y < .5 else .425), y, np.sin(t) * (.468 if y < .5 else .425)) for t in np.linspace(0, 6.283, 31)], .014, 'metal', 6, n=31, tint=SOOT * 1.4, caps=False, flat=.6, flip=None)
        k.tube([(0, 1.44, 0), (0, 2.3, 0), (0, 3.0, -.05), (.1, 3.72, -.25)], .125, 'metal', 16, n=18, tint=SOOT * 1.6); [k.tube([(0, y, 0), (0, y + .03, 0)], .135, 'metal', 16, n=2, tint=BRASS * .7) for y in (1.5, 2.3)]
        with k.at((0, .66, .40)):                                                # its mouth
            for j in range(9): a = np.pi * j / 8; k.board((.15 * np.cos(a), .14 * np.sin(a) - .02, .03), (.24 * np.cos(a), .22 * np.sin(a) - .02, .02), .085, .08, 'cutstone', up=(0, 0, 1), taper=1.4, r=.008, step=.05, tint=A(.38, .28, .23) * k.u(.85, 1.1))
            k.block((0, -.05, .06), (.50, .06, .16), 'cutstone', tint=A(.40, .32, .28), r=.012); k.ball((0, .05, .005), (.155, .13, .03), 'cutstone', 2, (.05, .04, .04))
            with k.group('Coals', (0, .0, .06)): coals(k, (0, .0, .06), .13, .05, .05, 60, lambda u: 1., (.010, .022))
        k.spot('coals', (0, .70, .47)); k.lamp((0, .74, .60), (1, 1, 1), 16, kind='brew', size=.07); k.lamp((0, .95, .95), (1, 1, 1), 20, kind='brew', size=.16); k.box((-.46, 0, -.46), (.46, 1.5, .50))
    with k.at((2.05, FL, -D + .30)):                                             # the bench: moulds, wax rings, crucible
        L = 1.35; k.board((-L / 2, .84, 0), (L / 2, .84, 0), .52, .07, 'oldwood', wear=2., tint=DRIFT * .78, cross=4); [k.board((s * .56, 0, zz), (s * .56, .81, zz), .08, .08, 'oldwood', up=(0, 0, 1), wear=1.8, tint=DRIFT * .65) for s in (-1, 1) for zz in (-.18, .18)]; k.board((-.6, .26, 0), (.6, .26, 0), .42, .03, 'oldwood', tint=DRIFT * .65); k.box((-L / 2, 0, -.28), (L / 2, .88, .28)); y = .876
        k.lathe([(.05, 0), (.062, .03), (.066, .10), (.056, .12), (.050, .10), (.04, .02), (0, .02)], 'cutstone', 18, (.20, .18, .18), flip=None); 
        with k.at((-.42, y, .02), yaw=12):
            for i in range(3): k.block((0, .022 + i * .045, 0), (.20, .04, .14), 'cutstone', tint=A(.42, .36, .32) * (1 - .1 * i), r=.006); 
        with k.at((.06, y, .06)): k.lathe([(.05, 0), (.062, .03), (.066, .10), (.056, .12), (.050, .10), (.04, .02), (0, .02)], 'cutstone', 18, (.20, .18, .18), flip=None); k.ball((0, .08, 0), (.048, .01, .048), 'metal', 2, SILVER * 1.1, gloss=1.8)
        with k.at((.30, y, .02), yaw=25): tongs(k, .34, SOOT * 1.5)
        for i in range(9): k.tube([(.10 + .045 * (i % 5) + np.cos(t) * .012, y + .003, .17 + .035 * (i // 5) + np.sin(t) * .012) for t in np.linspace(0, 6.283, 13)], .0026, 'metal', 5, n=13, tint=[BRASS, SILVER][i % 2], caps=False, flip=None)
        ingots(k, (.52, y, -.10), 4, SILVER, 20, .45); cask_ = [jar(k, (-.52 + i * .13, .28, 0), .05, .13, k.pick([CLAY, INK, CREAM])) for i in range(6)]; candle(k, (-.18, y, -.12), .10, .022, True, dish=BRASS); k.lamp((-.18, y + .30, -.10), (1., .64, .32), 6, size=.05)


def front(k):
    """Left of the door the raw wood, a settle and a cloak; right of it a stand of charms in the window."""
    with k.at((-1.62, FL, D - .38)): cask(k, (0, 0, 0), .23, .62, WALN * 1.8, True); [k.limb([(.10 * np.cos(i * 2.4) * (i / 8) ** .5, .05, .10 * np.sin(i * 2.4) * (i / 8) ** .5), (.17 * np.cos(i * 2.4) * (i / 8) ** .5, .8, .15 * np.sin(i * 2.4)), (.20 * np.cos(i * 2.4 + .3), 1.35 + .09 * (i % 4), .17 * np.sin(i * 2.4 + .3))], [.020, .017, .012], 9, tint=[ASH * .6, DRIFT * .8, CHERRY, WALN * 1.8][i % 4], mat='bark', ridge=.1) for i in range(9)]; k.box((-.25, 0, -.25), (.25, 1.2, .25))
    with k.at((-2.52, FL, D - .34), yaw=180):
        L = 1.05; k.board((-L / 2, .42, 0), (L / 2, .42, 0), .42, .05, 'oldwood', wear=1.6, tint=DRIFT * .8, cross=3); [k.board((s * .46, 0, 0), (s * .46, .40, 0), .36, .05, 'oldwood', up=(1, 0, 0), wear=1.5, tint=DRIFT * .7) for s in (-1, 1)]; k.box((-L / 2, 0, -.22), (L / 2, .46, .22))
        with k.at((-.22, .445, 0)): k.cushion(.50, .38, .10, 'damask', A(.22, .13, .30), piping=BRASS)
        stack(k, (.32, .446, -.02), 4, .24, 14)
    with k.at((1.95, FL, D - .34), yaw=180):
        L = 1.3; k.board((-L / 2, .86, 0), (L / 2, .86, 0), .40, .05, 'oldwood', wear=1.5, tint=CHERRY * .95, cross=2); [k.board((s * .55, 0, 0), (s * .55, .84, 0), .32, .06, 'oldwood', up=(1, 0, 0), taper=.7, wear=1.4, tint=CHERRY * .8) for s in (-1, 1)]; k.board((-.55, .34, 0), (.55, .34, 0), .28, .035, 'oldwood', tint=CHERRY * .8); k.box((-L / 2, 0, -.22), (L / 2, .92, .22)); y = .887
        shardform(k, (-.42, y + .01, 0), .055, .30, 77, LILAC, .3); shardform(k, (-.31, y + .01, .04), .035, .19, 78, GLOW, .3); [k.ball((-.40 + .035 * i, y + .01, .10 + .01 * (i % 2)), k.u(.012, .022), 'cutstone', 1, A(.26, .28, .32), cut=.4) for i in range(6)]
        with k.at((.02, y, 0)): k.lathe([(.07, 0), (.075, .02), (.035, .04), (.030, .07)], 'metal', 16, BRASS, flip=None); k.ball((0, .155, 0), .095, 'glaze', 3, hexc('b9c8f4'), emit=.18, gloss=1.9)
        with k.at((.40, y, 0), yaw=12): ringtray(k, .30, .24, (5, 3), A(.10, .20, .18)); 
        for i in range(5): stack(k, (-.40 + i * .2, .358, 0), 2 + i % 3, .19, k.u(-20, 20))
    for i in range(9): amulet(k, (1.40 + i * .135, 2.86, D - .16), .14 + .06 * ((i * 7) % 4), i + 1)
    k.tube([(1.30, 2.86, D - .16), (2.60, 2.86, D - .16)], .009, 'metal', 8, n=4, tint=BRASS)


def hangings(k):
    """High up: a chart of the night on the stair wall, charms turning on threads, lanterns on long chains."""
    n, m = 26, 34; u, v = np.meshgrid(np.linspace(-1, 1, m), np.linspace(0, 1, n)); w = 1.15; X = u * w; Y = 6.42 - v * 1.75 + .03 * np.cos(u * 9) * v; Z = .03 + .025 * np.sin(u * 7 + v * 2) * (.3 + v)
    with k.at((-WU + .06, 0, 0), yaw=90):
        e = (np.abs(u) > .93) | (v > .955) | (v < .04); k.sheet(np.dstack([X, Y, Z]), 'starcloth', tint=np.where(e[..., None], BRASS * .9, A(.52, .52, .60)), thick=.012); k.tube([(-1.28, 6.45, .05), (1.28, 6.45, .05)], .020, 'oldwood', 10, n=5, tint=CHERRY); [k.ball((s * 1.30, 6.45, .05), .036, 'metal', 2, BRASS) for s in (-1, 1)]
        for r in (.62, .44, .26): k.tube([(np.cos(t) * r, 5.56 + np.sin(t) * r, .085) for t in np.linspace(0, 6.283, 49)], .006, 'metal', 5, n=49, tint=BRASS, caps=False, flip=None)
        for i, (r, a) in enumerate(((.62, .5), (.62, 3.4), (.44, 2.0), (.26, 5.0), (.44, 5.6))): k.ball((np.cos(a) * r, 5.56 + np.sin(a) * r, .09), .036 - .003 * i, 'metal', 2, [BRASS, SILVER, COPPER, SILVER, BRASS][i])
        k.ball((0, 5.56, .085), (.10, .10, .02), 'metal', 3, BRASS); [k.board((np.cos(a) * .12, 5.56 + np.sin(a) * .12, .085), (np.cos(a) * .20, 5.56 + np.sin(a) * .20, .085), .025, .008, 'metal', up=(0, 0, 1), taper=.2, tint=BRASS, wear=0) for a in np.arange(12) * np.pi / 6]
    for x, z, y in ((-2.6, 1.9, 3.9), (1.55, 1.75, 3.35), (1.35, -.65, 3.75), (-2.45, -1.0, 4.3)): chain(k, (x, TOP - .30, z), (x, y + .48, z), .014, .0034); lantern(k, (x, y, z), 1.55, SOOT * 1.8, power=17)
    g = np.random.default_rng(4)
    for x, z in ((.75, 2.55), (.35, 2.2), (2.45, 2.35), (-1.7, 2.6), (2.9, -1.0)):   # charms on threads
        y = g.uniform(3.2, 3.8); k.tube([(x, TOP - .02, z), (x, y, z)], .0022, 'linen', 4, n=3, tint=INK); k.tube([(x + np.cos(t) * .14, y - .14 + np.sin(t) * .14, z) for t in np.linspace(0, 6.283, 25)], .008, 'oldwood', 6, n=25, tint=DRIFT, caps=False, flip=None)
        for i in range(8): a = i * np.pi / 4; b = a + 2.2; k.tube([(x + np.cos(a) * .135, y - .14 + np.sin(a) * .135, z), (x + np.cos(b) * .135, y - .14 + np.sin(b) * .135, z)], .0014, 'linen', 4, n=2, tint=CREAM)
        for i in range(3): q = x + (i - 1) * .08; k.tube([(q, y - .26, z), (q, y - .40 - .04 * (i % 2), z)], .0014, 'linen', 4, n=2, tint=CREAM); amulet(k, (q, y - .36, z), .05, i + int(x * 9)); 


def upstairs(k):
    """Vell's loft: books to the ceiling, a desk under the middle window, a bed behind a curtain."""
    pal = [NIGHT, PLUM, TEAL, INK, CLAY, HONEY, CREAM, A(.30, .13, .12)]
    for x0, x1 in ((-2.45, -.95), (.95, 2.45)):
        with k.at((x0, UP, -DU + .10)):
            L = x1 - x0; [k.board((x, 0, .13), (x, 2.45, .13), .28, .045, 'oldwood', up=(1, 0, 0), tint=CHERRY * .8, step=.4) for x in (0, L)]; k.block((L / 2, 1.22, .0), (L, 2.4, .03), 'oldwood', tint=WALN * 1.1, cross=2); k.box((0, 0, 0), (L, 2.4, .30))
            for i in range(7):
                y = .06 + i * .385; k.board((0, y, .13), (L, y, .13), .27, .032, 'oldwood', wear=1.3, tint=CHERRY * .85, step=.4)
                if i < 6: books(k, (.04, y + .016, .12), L - .10, h=(.20, .32), d=(.13, .18), pal=pal)
    with k.at((-.05, UP, -DU + .46)):
        k.board((-.72, .76, 0), (.72, .76, 0), .62, .05, 'oldwood', wear=1.6, tint=CHERRY, cross=3); [k.board((s * .62, 0, zz), (s * .62, .74, zz), .06, .06, 'oldwood', up=(0, 0, 1), tint=CHERRY * .8) for s in (-1, 1) for zz in (-.22, .22)]; k.box((-.72, 0, -.3), (.72, .8, .3)); openbook(k, (-.08, .786, .06), 5, 1.); stack(k, (.46, .786, -.05), 4, .22, 10); lantern(k, (-.52, .786, -.10), 1.0, BRASS, power=9); crystal(k, (.24, .786, -.18), .12, GLOW, 3, .3)
    stool(k, (-.05, UP, -DU + 1.05), cushion=PLUM)
    with k.at((WU - .62, UP, -DU + 1.02)):                                       # the bed
        for x in (-.46, .46): k.board((x, .30, -.95), (x, .30, .95), .20, .06, 'oldwood', up=(1, 0, 0), tint=DRIFT * .8, wear=1.6)
        for z, h in ((-.97, 1.0), (.97, .55)): k.board((-.46, h * .6, z), (.46, h * .6, z), h * .7, .05, 'oldwood', up=(0, 0, 1), tint=DRIFT * .8, wear=1.6, cross=3); [k.board((x, 0, z), (x, h + .06, z), .08, .08, 'oldwood', up=(0, 0, 1), tint=DRIFT * .7) for x in (-.46, .46)]
        with k.at((0, .30, 0)): k.cushion(.86, 1.86, .17, 'linen', A(.50, .46, .39), puff=.2)
        with k.at((0, .45, -.70)): k.cushion(.60, .36, .13, 'linen', CREAM)
        u, v = np.meshgrid(np.linspace(-.50, .50, 18), np.linspace(-.35, .97, 20)); side = np.clip(np.abs(u) - .42, 0, 1); k.sheet(np.dstack([np.clip(u, -.455, .455), .505 + .014 * np.sin(u * 14 + v * 6) - side * 2.2, v]), 'quilt', tint=A(.28, .22, .42), thick=.02); k.box((-.50, 0, -1.0), (.50, .55, 1.0)); k.spot('bed', (0, .55, 0))
    k.tube([(WU - 1.32, UP + 2.18, -DU), (WU - 1.32, UP + 2.18, -DU + 2.1)], .014, 'metal', 8, n=4, tint=BRASS); n, m = 14, 40; u = np.linspace(0, 1, m)[None]; v = np.linspace(0, 1, n)[:, None]; k.sheet(np.dstack([WU - 1.32 + .045 * np.sin(u * 44) * (.6 + .4 * v), UP + 2.17 - v * 2.10 + 0 * u, -DU + .08 + u * .95 + 0 * v]), 'damask', tint=A(.17, .15, .32))
    for x, z in ((-2.9, -3.75), (2.72, -3.75)): lantern(k, (x, UP + 1.5, z), 1.3, BRASS, power=13); k.board((x, UP + 1.48, -DU + .02), (x, UP + 1.48, z + .10), .16, .04, 'oldwood', tint=WALN * 1.5)
    chain(k, (1.9, TOP - .32, -2.75), (1.9, UP + 2.35, -2.75), .014, .0034); lantern(k, (1.9, UP + 1.87, -2.75), 1.5, SOOT * 1.8, power=15); chain(k, (-1.7, TOP - .32, -2.75), (-1.7, UP + 2.35, -2.75), .014, .0034); lantern(k, (-1.7, UP + 1.87, -2.75), 1.5, SOOT * 1.8, power=15)
    k.spot('owner', (3.05, UP, -2.45)); k.spot('upstairs', (-2.4, UP, -2.6)); lantern(k, (WU - .22, UP + .02, -DU + 2.18), 1.1, BRASS, power=8)


def make(k):
    shell(k); loft(k); stair(k); table(k); hand(k); staffwall(k); counter(k); firststone(k); cabinets(k); furnace(k); front(k); hangings(k); upstairs(k); age(k, (((3.34, 1.4, -3.0), 1.0, .5),), ((0, 3.6), (0, 1.2), (2.3, 1.7)))
