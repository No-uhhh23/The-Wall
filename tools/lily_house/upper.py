"""Upstairs at Moss & Wildflower: Lily's bedroom under the blossoming tree, and
her sitting room, both under one painted night sky."""
from shell import *
import textures as tx
from ground import holes, windows, bay, shelf, drape, STAIR, LIVE, cabinet, bellring

F = UP + .005
R = Room(4.85, 4.10, 57, UP, EAVE, cove=0)
WALL = -.90                                              # the screen between the two rooms
DOOR = (-3.60, -2.40)
BED = dict(x0=-4.72, x1=-2.60, z=.15, w=1.66, top=F + .62)
CHEST = A(-2.26, F, .15)
BARK = A(.57, .53, .475)
vault = lambda z: 6.80 + 2.15 * (1 - np.clip(np.abs(z) / 4.1, 0, 1) ** 1.9)


def shell(k):
    cream = A(.525, .505, .48); blue = A(.44, .475, .47)
    H = lambda s: holes(s, UPPER_WINDOWS, UWY, WIN[1], doors=False)
    for s in ('front', 'back'):
        for x0, x1, m, t in ((-4.85, WALL, 'wallpaper', cream), (WALL, 4.85, 'plaster', blue)): half_wall(k, s, x0, x1, H(s), m, t)
    R.wall(k, 'left', H('left'), 'wallpaper', cream, top=vault); R.wall(k, 'right', H('right'), 'plaster', blue, top=vault)
    k.block((-1.0, UP - .03, 0), (7.9, .02, 8.2), 'walnut', wear=0, tint=(.12, .12, .12), step=3., cross=0)
    st = (STAIR['x0'] - .04, STAIR['x1'] + .0, STAIR['top'] - .02, STAIR['foot'] + .02)
    floorboards(k, -4.88, 4.88, -4.13, 4.13, F, 'wood', holes=[st], tint=(.60, .585, .575), along='x', wmin=.16, wmax=.32)
    windows(k, UPPER_WINDOWS, UWY, WIN[1], R, UW, UD, (.56, .54, .51))
    sky(k); wainscot(k); screen(k)


def half_wall(k, side, x0, x1, H, mat, tint):
    r = Room(R.hw, R.hd, R.seed, R.y0, R.y1, cove=0); u = np.unique(np.r_[np.linspace(x0, x1, int((x1 - x0) / .10) + 2), [q for h in H for q in h[:2] if x0 < q < x1]]); y = np.unique(np.r_[np.linspace(UP, EAVE, 30), [q for h in H for q in h[2:]]])
    U, Y = np.meshgrid(u, y); c = np.clip((np.abs(U) - (r.hw - .10)) / .10, 0, .999); P = r.pt(side, U, Y, .10 * (1 - np.sqrt(1 - c * c))); F_ = quads(len(y), len(u)); cu, cy = (u[1:] + u[:-1]) / 2, (y[1:] + y[:-1]) / 2; keep = np.ones((len(cy), len(cu)), bool)
    for h in H: keep &= ~((cy[:, None] > h[2]) & (cy[:, None] < h[3]) & (cu[None] > h[0]) & (cu[None] < h[1]))
    V = P.reshape(-1, 3); a, b, c3 = V[F_[0]]; k.add(V, F_[np.repeat(keep.ravel(), 2)], np.stack([U, -Y], -1).reshape(-1, 2), mat, tint, flip=bool(np.cross(b - a, c3 - a) @ r.inward(side) < 0), crease=80.)


def sky(k):
    """A boarded vault painted as the hour after sunset, gilded constellations, clouds along its foot."""
    stops = [(0., 'f4b6a0'), (.10, 'eda6ad'), (.22, 'b58bc0'), (.42, '6a68ad'), (.68, '3c4688'), (1., '2a2f66')]; hue = np.stack([hexc(c) for _, c in stops]); at = [s[0] for s in stops]
    tone = lambda y: np.stack([np.interp((y - 6.8) / 2.15, at, hue[:, j]) for j in range(3)], -1)
    n = 30; zs = np.linspace(-4.12, 4.12, n * 2 + 1); L = np.r_[0, np.cumsum(np.hypot(np.diff(zs), np.diff(vault(zs))))]
    for i in range(0, len(zs) - 1, 2):                                             # boards along the room, a hair apart
        x = -4.88
        while x < 4.88:
            l = min(k.u(1.6, 3.4), 4.88 - x); l = 4.88 - x if 4.88 - x - l < .4 else l; m = max(3, int(l / .16)); xs = np.linspace(x + .003, x + l - .003, m); z = np.linspace(zs[i] + .003, zs[i + 2] - .003, 4); d = k.u(-.006, .006)
            P = np.stack([np.stack([xs, np.full(m, vault(q) + d + (.010 if e in (0, 3) else 0)), np.full(m, q)], -1) for e, q in enumerate(z)]); t = np.repeat(tone(vault(z))[:, None], m, 1) * k.u(.93, 1.06)
            k.add(P.reshape(-1, 3), quads(4, m), np.stack(np.broadcast_arrays(z[:, None], xs[None]), -1).reshape(-1, 2), 'paint', np.clip(t, 0, 1).reshape(-1, 3), flip=False, crease=30.); x += l
    def nrm(z): e = .01; t = unit(A(0, vault(z + e) - vault(z - e), 2 * e)); return A(0, -t[2], t[1]) * 1.

    def on(x, z, off=.012): return A(x, vault(z), z) + nrm(z) * off

    def star(x, z, r, n_=5, em=.9, c=hexc('ffe9a8')):
        N = nrm(z); a = A(1, 0, 0); b = np.cross(N, a); t = np.arange(2 * n_) * np.pi / n_ + k.u(0, 1); q = np.where(np.arange(2 * n_) % 2, r * .40, r); o = on(x, z); V = np.vstack([o + N * r * .22, o + (a * np.cos(t)[:, None] + b * np.sin(t)[:, None]) * q[:, None]])
        k.add(V, [[0, i + 1, (i + 1) % (2 * n_) + 1] for i in range(2 * n_)], V[:, [0, 2]], 'wax', c, flip=bool(np.cross(V[1] - V[0], V[2] - V[0]) @ N < 0), emit=em, sway=k.u(.2, 1.), crease=20.)
    g = np.random.default_rng(31)
    for _ in range(230): z = g.uniform(-3.3, 3.3); star(g.uniform(-4.7, 4.7), z, g.uniform(.008, .022), int(g.choice([4, 4, 5])), g.uniform(.35, .9))
    figs = [([(0, 0), (.35, .12), (.62, .02), (.95, .18), (1.02, .55), (1.45, .62), (1.38, .22)], [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 3)], -3.9, -1.9),      # the ladle
            ([(0, 0), (.32, .38), (.70, .52), (1.08, .38), (1.40, 0), (.70, .95), (.70, -.2)], [(0, 1), (1, 2), (2, 3), (3, 4), (2, 5), (1, 6), (3, 6)], -3.5, 1.1),               # the moth
            ([(0, 0), (.3, .45), (.8, .6), (1.3, .5), (1.6, .8), (1.7, .45), (1.35, .05), (.7, .02)], [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 3), (3, 6), (6, 7), (7, 0)], .4, -2.1),   # the fox
            ([(0, 0), (.25, .5), (.75, .72), (1.25, .5), (1.5, 0), (.75, 0), (.62, -.55), (.9, -.55)], [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 0), (5, 6), (5, 7), (6, 7)], .9, 1.3)]     # the mushroom
    for pts, ln, x0, z0 in figs:
        q = [(x0 + p[0], z0 + p[1] * .95) for p in pts]; [star(x, z, k.u(.040, .062), int(k.pick([5, 6, 8])), 1.) for x, z in q]
        for a, b in ln:
            t = np.linspace(.07, .93, 8); k.tube([on(lerp(q[a][0], q[b][0], s), lerp(q[a][1], q[b][1], s), .006) for s in t], .0032, 'metal', 4, n=8, tint=BRASS * 1.4, caps=False, flip=None, emit=.12)
    o = on(-1.4, -.35, .02)                                                       # a gilded moon with a sleeping face, high in the middle
    with k.at(o, yaw=0, pitch=90 - 4): 
        m = blob([(-.10, .42), (-.34, .24), (-.42, 0), (-.34, -.24), (-.10, -.42), (.12, -.44), (-.04, -.28), (-.10, -.10), (-.03, .0), (-.10, .10), (-.04, .28), (.12, .44)], 70); H_ = puff((900, 900), 1., [(mask(1., 1., lambda d, px: poly(d, m * 1.0 + .5, px), 900), .012, .055, .16)])
        P, F_ = None, None; k.relief(1., 1., H_, 'metal', BRASS * 1.7, res=.02, keep=.5, emit=.22) if False else None
        mm = np.vstack([m, m.mean(0) - [.0, 0]]); c = m.mean(0); n_ = len(m); ringin = c + (m - c) * .55; V = np.vstack([np.c_[m, np.zeros(n_)], np.c_[ringin, np.full(n_, .045)], [[*c, .06]]]); i = np.arange(n_); j = (i + 1) % n_
        k.add(V, np.vstack([np.c_[i, j, j + n_], np.c_[i, j + n_, i + n_], np.c_[i + n_, j + n_, np.full(n_, 2 * n_)]]), V[:, :2], 'metal', BRASS * 1.7, flip=None, emit=.30, crease=80.)
    for side in (-1, 1):                                                         # clouds, like cut paper laid along the horizon
        for x in np.arange(-4.6, 4.8, .78):
            x = x + k.u(-.2, .2); z = side * k.u(3.45, 3.86); s = k.u(.8, 1.4)
            for dx, dz, r in ((-.26, .02, .13), (-.08, .09, .19), (.14, .06, .16), (.31, .0, .11)):
                N = nrm(z - side * dz * s); a = np.linspace(0, 6.283, 17)[:-1]; o = on(x + dx * s, z - side * dz * s, .016 + .004 * dx); b = np.cross(N, A(1, 0, 0)); V = np.vstack([o + N * .012, o + (A(1, 0, 0) * np.cos(a)[:, None] * 1.25 + b * np.sin(a)[:, None] * .8) * r * s])
                k.add(V, [[0, i + 1, (i + 1) % 16 + 1] for i in range(16)], V[:, [0, 2]], 'linen', lerp(hexc('fff3e6'), hexc('f7cfc4'), k.u(0, .8)), flip=bool(np.cross(V[1] - V[0], V[2] - V[0]) @ N < 0), emit=.06, crease=80.)
    for x in (-4.80, -2.72, WALL, 1.15, 2.95, 4.80):                               # crooked ribs
        z = np.linspace(-4.08, 4.08, 37); C = np.c_[x + .03 * smooth1(z, int(x * 10) + 90, 1.2), vault(z) - .05 + .02 * smooth1(z * 1.4, int(x * 7) + 80), z]; h = .075 if abs(x) < 4 else .06; S = A([(-h, -.075), (h, -.075), (h, .06), (-h, .06)]); S = np.stack([S * [1 + .10 * smooth1(q, 7 + int(x * 3), 3.), 1 + .10 * smooth1(q, 9 + int(x * 3), 3.5)] for q in z]); k.sweep(C, S, 'walnut', (0, 1, 0), (.58, .55, .52), crease=40.)
    for s in (-1, 1): k.board((-4.86, EAVE - .02, s * 4.0), (4.86, EAVE - .02, s * 4.0), .15, .15, 'walnut', wear=2.4, step=.16, tint=(.58, .55, .52))
    for q, e in ((A(3.9, F + 2.15, 3.35), 7), (A(3.9, F + 2.15, -3.2), 6), (A(1.1, F + 2.15, 3.5), 5), (A(4.2, F + 2.15, 0), 5)): k.lamp(q, (1, .76, .50), e, size=.14)      # the strings of lights
    k.lamp((-2.2, 8.0, 0), (.62, .70, 1.), 14, size=.8); k.lamp((2.0, 8.0, 0), (.62, .70, 1.), 12, size=.8)


def wainscot(k):
    cream = hexc('efe3cf'); blue = hexc('c2d6cf')
    for s, a, b, t in (('front', -4.8, WALL - .07, cream), ('front', WALL + .07, 4.8, blue), ('back', -4.8, WALL - .07, cream), ('back', WALL + .07, 4.8, blue), ('left', -4.05, 4.05, cream), ('right', -4.05, 4.05, blue)):
        u = a; o = R.inward(s)
        while u < b - .02:
            w = min(k.u(.15, .24), b - u); w = b - u if b - u - w < .07 else w; q = R.pt(s, [u + w / 2] * 2, [F, F + .86], .010); k.board(q[0], q[1] - [0, k.u(0, .015), 0], w - .005, .022, 'paint', up=o, wear=1.1, tint=A(t) * k.u(.94, 1.05), step=.4, cross=0, back=False); u += w
        for y, h, th, off in ((F + .88, .07, .05, .022), (F + .06, .12, .034, .030)): q = R.pt(s, [a, b], [y, y], off); k.board(q[0], q[1], h, th, 'wood', up=o, wear=1.4, step=.2, tint=(.56, .53, .50))


def screen(k):
    """Panelling as high as a tall door, open to the sky above, with an arched way through."""
    H = 2.42; runs = [(-4.08, DOOR[0]), (DOOR[1], 4.08)]
    for face, x, t in ((-1, WALL - .045, hexc('efe3cf')), (1, WALL + .045, hexc('c2d6cf'))):
        for a, b in runs:
            u = a
            while u < b - .02: w = min(k.u(.16, .24), b - u); w = b - u if b - u - w < .08 else w; k.board((x, F, u + w / 2), (x, F + H - .05, u + w / 2), w - .005, .026, 'paint', up=(face, 0, 0), wear=1.1, tint=A(t) * k.u(.94, 1.05), step=.3, cross=0, back=False); u += w
            k.board((x + face * .02, F + .06, a), (x + face * .02, F + .06, b), .12, .03, 'wood', up=(face, 0, 0), wear=1.4, tint=LIVE); k.board((x + face * .02, F + .90, a), (x + face * .02, F + .90, b), .065, .035, 'wood', up=(face, 0, 0), wear=1.4, tint=LIVE)
    for a, b in runs: k.board((WALL, F + H - .02, a - .02), (WALL, F + H - .02, b + .02), .20, .09, 'wood', wear=1.8, step=.14, tint=LIVE)
    for z in (*DOOR, 4.06, -4.06): k.limb([(WALL, F, z), (WALL + .02, F + 1.2, z + .02), (WALL, F + H + .06, z)], [.085, .070, .078], 12, tint=BARK, ridge=.10)
    zc = sum(DOOR) / 2; k.limb([(WALL, F + 1.75, DOOR[0]), (WALL, F + 2.42, DOOR[0] + .16), (WALL, F + 2.78, zc - .1), (WALL, F + 2.74, zc + .2), (WALL, F + 2.38, DOOR[1] - .14), (WALL, F + 1.75, DOOR[1])], [.05, .062, .066, .064, .06, .05], 12, tint=BARK, ridge=.10)
    vine(k, [(WALL + .04, F + 1.6, DOOR[0] - .02), (WALL + .05, F + 2.5, DOOR[0] + .14), (WALL + .05, F + 2.86, zc), (WALL + .05, F + 2.45, DOOR[1] - .1), (WALL + .04, F + 1.4, DOOR[1] + .02)], .075, .050, FERN, .030, .005, buds=16)
    vine(k, [(WALL - .05, F + 1.9, DOOR[0] - .02), (WALL - .06, F + 2.6, DOOR[0] + .2), (WALL - .06, F + 2.84, zc), (WALL - .05, F + 2.3, DOOR[1] - .05)], .075, .050, MOSS, .034, .005, buds=9)
    with k.at((WALL, 0, DOOR[1]), yaw=90): curtain(k, .02, .62, F + .06, F + 2.35, .06, 'starcloth', (.56, .54, .58), tie=F + 1.05, side=-1, folds=5, trim=GOLD)
    for z in (-1.9, .2, 2.3): vine(k, [(WALL + .02, F + H + .06, z), (WALL + .06, F + H + .09, z + .6), (WALL - .04, F + H + .08, z + 1.2), (WALL + .02, F + H + .06, z + 1.7)], .07, .048, k.pick([FERN, SAGE]), .034, .005, buds=5)


def tree(k):
    """The same tree, one floor up: headboard, bedposts and a roof of blossom."""
    g = np.random.default_rng(44); zc = BED['z']
    for i, z in enumerate(np.linspace(-1.02, 1.32, 9)):
        s = z - zc; e = s * .55 + g.uniform(-.06, .06); r0 = g.uniform(.075, .115)
        k.limb([(-4.70 + .12 * abs(s), F - .12, z), (-4.72, F + .55, zc + s * .90), (-4.72, F + 1.15, zc + e * 1.1 + .1 * np.sin(i)), (-4.66, F + 1.75, zc + e * .55), (-4.50, F + 2.30, zc + e * .40 + .06), (-4.28, F + 2.75, zc + e * .9)], [r0 * 1.25, r0, r0 * .95, r0, r0 * 1.05, r0 * .8], 15, tint=BARK * g.uniform(.92, 1.08))
    for s in (-1, 1): k.limb([(-4.60, F - .05, zc + s * 1.2), (-4.45, F + .04, zc + s * 1.65), (-4.25, F - .01, zc + s * 2.1)], [.085, .055, .02], 11, tint=BARK); mossy(k, [(-4.62, F + .02, zc + s * 1.1), (-4.35, F + .03, zc + s * 1.9)], .06, 7)
    crown = A(-4.45, F + 2.35, zc)
    B = [[crown, (-3.9, F + 2.85, -.5), (-3.2, F + 3.25, -1.3), (-2.3, F + 3.45, -2.0), (-1.4, F + 3.35, -2.6)], [crown, (-3.7, F + 3.0, .1), (-2.8, F + 3.55, .0), (-1.8, F + 3.75, -.3), (-.7, F + 3.65, -.4), (.5, F + 3.75, -.8)], [crown, (-3.9, F + 2.9, .9), (-3.2, F + 3.25, 1.6), (-2.3, F + 3.40, 2.2), (-1.3, F + 3.35, 2.5), (-.3, F + 3.45, 2.4)],
         [crown, (-4.1, F + 2.8, -1.0), (-3.9, F + 3.05, -2.0), (-3.4, F + 3.05, -2.9)], [crown, (-4.1, F + 2.8, 1.3), (-3.95, F + 3.0, 2.2), (-3.5, F + 2.95, 3.0)], [crown, (-3.6, F + 2.65, .55), (-2.9, F + 2.85, .75), (-2.2, F + 2.85, .5)]]
    R0 = [.105, .125, .105, .085, .085, .070]; clusters = []
    for b, r0 in zip(B, R0):
        n = len(b); k.limb(b, np.linspace(r0, .016, n), 13, tint=BARK); C = spline(b, 50)
        for i in range(13, 50, 4):
            d = unit(k.r.normal(size=3) * [1, .55, 1] + [0, .12, 0]); l = k.u(.35, .75) * (1 - .35 * i / 50); e = C[i] + d * l; lim = vault(e[2]) - .22; e[1] = min(e[1], lim); k.limb([C[i], lerp(C[i], e, .5) + k.r.normal(size=3) * .04, e], [.024, .015, .006], 6, tint=BARK, ridge=.08); clusters += [lerp(C[i], e, .62), e]
        clusters += [C[j] for j in range(18, 50, 6)]
    tints = [hexc('fbd3da'), hexc('f7bccb'), hexc('fde6e6'), hexc('f3a9bf'), hexc('fff3ee')]
    P, D, U_, Ls, Ts = [], [], [], [], []
    for c in clusters:                                                           # blossom in clouds round the twigs
        m = int(k.r.integers(26, 40)); r = k.u(.14, .27); q = k.r.normal(size=(m, 3)); q = unit(q) * (k.r.random((m, 1)) ** .4) * r * [1.15, .62, 1.15]; pos = c + q; pos[:, 1] = np.minimum(pos[:, 1], vault(pos[:, 2]) - .06)
        for p, o in zip(pos, unit(q + [0, -.05, 0])):
            t = tints[int(k.r.integers(5))]; a = unit(np.cross(o, A(.3, .8, .2))); b_ = np.cross(o, a); rr = k.u(.026, .040); ph = k.u(0, 6.28)
            for j in range(5): an = ph + j * 1.2566; d = a * np.cos(an) + b_ * np.sin(an); P.append(p); D.append(d + o * .45); U_.append(o - d * .45); Ls.append(rr); Ts.append(t)
    P, D, U_, Ls, Ts = map(A, (P, D, U_, Ls, Ts)); lum = np.clip((P[:, 1] - (F + 2.2)) / 1.6, 0, 1); em = .16 + .22 * (1 - lum) * k.r.random(len(P)) ** .5
    k.leaves(P, D, U_, Ls, Ls * .95, Ts, 'petal', .10, -.20, .8, 2, em); print('blossoms', len(P) // 5)
    for c in clusters[::2]: m = 7; k.leaves(c + k.r.normal(size=(m, 3)) * [.12, .06, .12], k.r.normal(size=(m, 3)) + [0, -.4, 0], np.tile([0, 1., 0], (m, 1)), k.r.uniform(.06, .10, m), .042, k.pick([FERN, MOSS, SAGE]))
    for _ in range(26):                                                          # wisteria of light hanging round the bed
        c = clusters[int(k.r.integers(len(clusters)))]
        if not (-4.6 < c[0] < -1.4) or c[1] < F + 2.35: continue
        l = k.u(.35, .85); 
        if abs(c[2] - zc) < .8 and c[0] < -2.7: l *= .55
        k.tube([c, c - [0, l * .5, 0] + k.r.normal(size=3) * .01, c - [0, l, 0]], .0022, 'leaf', 3, n=5, tint=SAGE, caps=False, flip=None); m = int(l / .018); y = np.linspace(.15, 1, m); a = np.arange(m) * 2.4; rr = .030 * (1 - .55 * y); k.leaves(c + np.c_[np.cos(a) * rr * .3, -y * l, np.sin(a) * rr * .3], np.c_[np.cos(a), np.full(m, -.7), np.sin(a)], np.c_[np.cos(a) * .3, np.ones(m), np.sin(a) * .3], .030 * (1.2 - .6 * y), .022, k.pick([LILAC, hexc('d9c8f2'), hexc('f3c4d6')]), 'petal', rows=2, sway=1., emit=.10 + .55 * y ** 3)
    for p, e in ((A(-3.5, F + 2.35, zc), 9), (A(-2.3, F + 2.8, 1.7), 6), (A(-2.4, F + 2.8, -1.6), 6), (A(-.3, F + 3.1, 0), 6), (A(-3.5, F + 2.4, -2.6), 4)): k.lamp(p, (1, .78, .82), e, kind='magic', size=.28)
    for c in clusters[::6]: k.spot('petals', c)


def bed(k):
    """Deep mattress, too many pillows, a patchwork quilt; a hare asleep under the moon on the footboard."""
    x0, x1, z, w, top = BED['x0'], BED['x1'], BED['z'], BED['w'], BED['top']; h = w / 2
    for s in (-1, 1): k.board((x0, F + .30, z + s * (h + .02)), (x1 + .02, F + .30, z + s * (h + .02)), .24, .055, 'wood', up=(0, 0, s), wear=1.7, tint=LIVE, step=.14)
    k.block(((x0 + x1) / 2, F + .24, z), (x1 - x0, .05, w), 'walnut', wear=.5, cross=2)
    hare = blob([(0, .22), (.10, .10), (.26, .05), (.42, .09), (.50, .20), (.46, .28), (.10, .29)]); head = blob([(-.10, .26), (-.08, .17), (.0, .13), (.08, .17), (.08, .26), (0, .29)]); ears = [blob([(.02, .15), (.12, .06), (.24, .04), (.22, .10), (.10, .17)], 24), blob([(-.01, .13), (.05, .01), (.14, -.04), (.13, .04), (.05, .14)], 24)]
    W, Hh = w - .20, .44
    m = {'moon': lambda d, px: tx.moon(d, .72 * px, .19 * px, .12 * px, 2.8), 'stars': lambda d, px: [tx.star(d, x * px, y * px, r * px, x) for x, y, r in ((.18, .12, .03), (.36, .22, .02), (.95, .10, .026), (1.16, .20, .03), (1.34, .10, .02), (.52, .08, .018), (.08, .28, .018), (1.40, .30, .018))],
         'grass': lambda d, px: [tx.leafy(d, x * px, .45 * px, l * px, -1.57 + a, .22) for x, l, a in [(i * .062 + .02, .10 + .07 * abs(np.sin(i * 1.9)), .35 * np.sin(i * 2.3)) for i in range(24)]], 'hare': lambda d, px: (poly(d, hare, px, .62, .15), [poly(d, e, px, .60, .16) for e in ears]), 'head': lambda d, px: poly(d, head, px, .62, .16)}
    M = {n: mask(W, Hh, f, 500) for n, f in m.items()}; S_ = puff(M['moon'].shape, W, [(M['moon'], .006, .010, .05), (M['stars'], .006, .007, .02), (M['grass'], .006, .008, .012), (M['hare'], .012, .024, .08), (M['head'], .030, .018, .05)]); pal = [('moon', hexc('f6da8a')), ('stars', hexc('f6da8a')), ('grass', hexc('9dbb86')), ('hare', hexc('f1e4d2')), ('head', hexc('f7ecdc'))]

    def tone(P):
        i, j = np.clip(((Hh / 2 - P[:, 1]) * 500).astype(int), 0, S_.shape[0] - 1), np.clip(((P[:, 0] + W / 2) * 500).astype(int), 0, S_.shape[1] - 1); t = np.tile(hexc('64719f'), (len(P), 1))
        for n_, c_ in pal: t = np.where((nd.gaussian_filter(M[n_], 2)[i, j] > .5)[:, None], c_, t)
        return t
    with k.at((x1 + .045, F + .47, z), yaw=90):
        k.relief(W, Hh, S_, 'paint', res=.009, keep=.35, tone=tone); k.block((0, 0, -.03), (W, Hh, .04), 'walnut', along=0, wear=.4)
        k.board((-h - .02, -.25, -.01), (h + .02, -.25, -.01), .11, .085, 'wood', up=(0, 0, 1), wear=1.6, tint=LIVE); xs = np.linspace(-h - .04, h + .04, 21); C = np.c_[xs, .235 + .05 * np.cos(xs * 3.4), np.full(21, -.01)]; k.sweep(C, A([(-.05, -.045), (.05, -.045), (.055, .02), (.02, .05), (-.05, .045)]), 'wood', (0, 0, 1), LIVE, crease=40.)
    for s in (-1, 1): k.limb([(x1 + .04, F, z + s * (h + .02)), (x1 + .05, F + .5, z + s * (h + .03)), (x1 + .04, F + .95, z + s * (h + .02))], [.065, .052, .050], 12, tint=BARK, ridge=.10); mushroom(k, (x1 + .04, F + .97, z + s * (h + .02)), .12, .085, tint=[ROSE, TEAL][(s + 1) // 2], glow=.35)
    with k.at(((x0 + x1) / 2 + .02, F + .36, z), yaw=0): k.cushion(x1 - x0 - .06, w - .04, .27, 'linen', CREAM, 22, puff=.16)
    for s, yw in ((-1, 4), (1, -5)):                                             # pillows
        with k.at((x0 + .42, top - .005, z + s * .40), yaw=90 + yw, pitch=-14): k.cushion(.74, .50, .20, 'embroidery', (.54, .52, .50), 18, piping=ROSE, puff=.55)
    quilt(k)
    with k.group('BedCushions', (x0 + .75, top, z)):
        for dz, dx, sz, mt, t, yw, pt in ((-.42, .78, .44, 'damask', ROSE, 84, 58), (.42, .76, .44, 'damask', SAGE, 97, 58), (0, .88, .40, 'starcloth', NEUTRAL, 90, 54), (.10, 1.02, .28, 'embroidery', BLUSH, 95, 50)):
            with k.at((x0 + dx, top + sz * .40, z + dz), yaw=yw, pitch=pt): 
                with k.at((0, -.06, 0)): k.cushion(sz, sz, .16, mt, t, 14, piping=GOLD)
    k.box((x0 - .1, UP, z - h - .05), (x1 + .10, UP + .60, z + h + .05))
    for s in (-1, 1):                                                            # starred drapes gathered back beside the pillows
        with k.at((x0 + .12, 0, z + s * (h + .10)), yaw=90 if s < 0 else 90): curtain(k, *((-.42, .10) if s > 0 else (-.10, .42)), F + .10, F + 2.42, 0, 'starcloth', (.54, .52, .56), tie=F + 1.15, side=1 if s > 0 else -1, folds=5, trim=GOLD)


def quilt(k):
    """Two of them: the bed made, and drawn up over someone asleep."""
    x0, x1, z, w, top = BED['x0'], BED['x1'], BED['z'], BED['w'], BED['top']; h = w / 2 + .015
    for name, start, body in (('Quilt', x0 + .86, 0), ('QuiltTucked', x0 + .60, 1)):
        n, m = 40, 46; X = np.linspace(start, x1 - .015, n)[:, None]; s = np.linspace(-1, 1, m)[None]; hang = .34; a = s * (h + hang); f = np.clip((np.abs(a) - h) / hang, 0, 1); flat_ = np.clip(np.abs(a), 0, h) * np.sign(a); fold = .5 + .5 * np.sin(X * 11 + 2.2 * np.sign(s) + 1.1 * smooth1(X[:, 0] * 3, 5)[:, None])
        round_ = .05 * (1 - np.sqrt(np.clip(1 - np.clip((np.abs(a) - h + .10) / .10, 0, 1) ** 2, 0, 1))); Y = top + .035 - round_ - f * hang - .010 * np.sin(X * 11) * f; Zz = z + flat_ + np.sign(s) * (.012 + f ** .8 * (.022 + .050 * fold))
        V = np.stack([np.broadcast_to(X, (n, m)), Y * 0, np.broadcast_to(a, (n, m))], -1).reshape(-1, 3); Y = Y + (.014 * noise3(V, 8, 6.) + .010 * noise3(V, 9, 13.)).reshape(n, m) * (1 - f)
        if body:
            u = (X - start) / (x1 - start); wid = np.interp(u, [0, .2, .45, .8, 1.], [.25, .23, .22, .15, .17]); hi = np.interp(u, [0, .10, .35, .5, .85, .93, 1.], [.17, .185, .150, .150, .105, .165, .05]); Y = Y + hi * np.exp(-(np.abs(a) / wid) ** 2.6) * (1 - f)
        Y[:1] += .012; P = np.stack(np.broadcast_arrays(X, Y, Zz), -1); uv = np.stack(np.broadcast_arrays(a * .92, X * .92), -1)
        with k.group(name, (x1, top, z)):
            k.sheet(P, 'quilt', uv=uv, thick=.030, tint=(.53, .52, .51))
            r = [P[0] + [-.0, .0, 0], P[0] + [.02, .038, 0], P[0] + [.16, .036, 0], P[0] + [.22, .030, 0]]; T = np.stack([lerp(np.minimum(q, 9), q, 1) for q in r]); T[1:, :, 1] = np.maximum(T[1:, :, 1], 0); k.sheet(T, 'embroidery', thick=.012, tint=(.56, .54, .52))              # the sheet turned down
            if not body: 
                j0, j1 = 0, m; K_ = P[-15:-3].copy(); K_[..., 1] += .030 + .010 * np.sin(np.linspace(0, 9, 12))[:, None]; K_[..., 2] = z + (K_[..., 2] - z) * 1.02; k.sheet(K_, 'knit', thick=.022, tint=(.52, .42, .42))


def chest(k):
    """Hers since she was small: painted front, brass corners, a lid that opens."""
    W, D, H = .98, .52, .40; c = CHEST
    with k.at(c, yaw=90):                                                        # front looks to +X of the room
        k.block((0, .05, 0), (W + .04, .10, D + .04), 'wood', wear=1.5, tint=LIVE, cross=1); 
        for sx in (-1, 1): k.board((sx * (W / 2 - .018), .10, 0), (sx * (W / 2 - .018), H, 0), D - .02, .036, 'walnut', up=(sx, 0, 0), wear=1.2, cross=3)
        for y in (.20, .33): k.board((-W / 2, y, -D / 2 + .018), (W / 2, y, -D / 2 + .018), .13, .034, 'walnut', up=(0, 0, 1), wear=1.2)
        k.block((0, .12, 0), (W - .06, .02, D - .06), 'walnut', wear=.3); k.block((0, (H + .10) / 2, D / 2 - .025), (W, H - .10, .03), 'walnut', along=0, wear=.4, cross=2)
        f = {'vine': lambda d, px: [tx.leafy(d, (.08 + i * .058) * px, (.15 + .045 * np.sin(i * .9)) * px, .055 * px, (-1.1 if i % 2 else 1.1) + .3 * np.cos(i), .5) for i in range(15)] + [d.line([((.05 + t * .058) * px, (.15 + .045 * np.sin(t * .9)) * px) for t in np.linspace(0, 15, 60)], fill=255, width=6)], 'moon': lambda d, px: tx.moon(d, .46 * px, .14 * px, .075 * px, .4), 'fl': lambda d, px: [tx.blossom(d, x * px, y * px, .040 * px, x * 5, 6) for x, y in ((.14, .10), (.28, .20), (.64, .20), (.78, .09), (.88, .20), (.06, .22))]}
        Wp, Hp = .92, .29; M = {n: mask(Wp, Hp, q, 600) for n, q in f.items()}; M['vine'] = M['vine'] * (nd.gaussian_filter(M['moon'], 30) < .02); S_ = puff(M['vine'].shape, Wp, [(M['vine'], .005, .006, .012), (M['moon'], .010, .014, .035), (M['fl'], .008, .008, .015)])
        def tone(P):
            i, j = np.clip(((Hp / 2 - P[:, 1]) * 600).astype(int), 0, S_.shape[0] - 1), np.clip(((P[:, 0] + Wp / 2) * 600).astype(int), 0, S_.shape[1] - 1); t = np.tile(hexc('5e8f8b'), (len(P), 1))
            for n_, c_ in (('vine', hexc('cfe0ae')), ('moon', hexc('f6d67e')), ('fl', hexc('f0a9a6'))): t = np.where((nd.gaussian_filter(M[n_], 2)[i, j] > .5)[:, None], c_, t)
            return t
        with k.at((0, .25, D / 2 - .008)): k.relief(Wp, Hp, S_, 'paint', res=.0075, keep=.35, tone=tone)
        for sx in (-1, 1):
            for sz in (-1, 1): k.block((sx * (W / 2 - .02), .25, sz * (D / 2 - .012)), (.075, .30, .035), 'metal', along=1, wear=.8, tint=BRASS, r=.006, cross=0); k.ball((sx * (W / 2 - .02), .30, sz * (D / 2 + .008)), .012, 'metal', 1, BRASS)
            k.tube([(sx * (W / 2 + .012), .30, -.09), (sx * (W / 2 + .045), .25, -.07), (sx * (W / 2 + .05), .235, 0), (sx * (W / 2 + .045), .25, .07), (sx * (W / 2 + .012), .30, .09)], .012, 'linen', 7, n=16, tint=(.44, .32, .20))
        k.cushion(W - .10, D - .10, .16, 'embroidery', ROSE, 14, puff=.3) if False else None                     # things inside
        with k.at((-.22, .13, 0)): k.cushion(.44, .40, .20, 'quilt', NEUTRAL, 12)
        with k.at((.24, .13, .06)): k.cushion(.38, .26, .17, 'starcloth', NEUTRAL, 12)
        for i in range(3): bottle(k, (.10 + .12 * i, .15, -.14), None, .17, glow=.2)
        stackp = stack(k, (.30, .28, .06), 2, .20); crystal(k, (-.05, .30, .12), .10, LILAC, glow=.7)
        k.spot('chest', (0, .30, 0))
        with k.group('ChestLid', (0, H + .01, -D / 2 + .01)):
            a = np.linspace(0, np.pi, 13); hh = .20; prof = lambda r: np.c_[-np.cos(a) * (D / 2 + .015) * r, H + .035 + np.sin(a) * hh * r]
            P = np.stack([np.stack([np.full(13, x), prof(1.)[:, 1] + .004 * smooth1(a * 2 + x * 3, 6), prof(1.)[:, 0]], -1) for x in np.linspace(-W / 2 - .015, W / 2 + .015, 12)]); k.add(P.reshape(-1, 3), quads(12, 13), np.stack([np.broadcast_to(a * .3, (12, 13)), P[..., 0]], -1).reshape(-1, 2), 'walnut', (.60, .56, .52), flip=None, crease=30.)
            P2 = P.copy(); c2 = A(0, H + .035, 0); P2[..., 1] = c2[1] + (P[..., 1] - c2[1]) * .86; P2[..., 2] *= .92; k.add(P2.reshape(-1, 3), quads(12, 13), np.stack([np.broadcast_to(a * .3, (12, 13)), P2[..., 0]], -1).reshape(-1, 2), 'damask', ROSE, flip=bool(np.cross(P2[0, 1] - P2[0, 0], P2[1, 0] - P2[0, 0])[1] > 0), crease=60.)
            for sx in (-1, 1): e = np.vstack([np.c_[np.full(13, sx * (W / 2 + .012)), prof(1.)[:, 1], prof(1.)[:, 0]], [[sx * (W / 2 + .012), H + .035, 0]]]); k.add(e, [[13, i, i + 1] for i in range(12)], e[:, [2, 1]], 'walnut', (.58, .54, .5), flip=bool(np.cross(e[3] - e[13], e[4] - e[13])[0] * sx < 0))
            for sz in (-1, 1): k.board((-W / 2 - .02, H + .025, sz * (D / 2 + .005)), (W / 2 + .02, H + .025, sz * (D / 2 + .005)), .045, .04, 'wood', up=(0, 0, 1), wear=1.4, tint=LIVE)
            for x in (-.34, 0, .34):
                q = prof(1.03); k.sweep(np.c_[np.full(13, x), q[:, 1] + .004, q[:, 0]], A([(-.028, 0), (.028, 0), (.026, .007), (-.026, .007)]), 'metal', (0, 1, .001), BRASS, crease=40.); [k.ball((x, q[j, 1] + .012, q[j, 0]), .010, 'metal', 1, BRASS) for j in (2, 6, 10)]
            k.block((0, H - .01, D / 2 + .035), (.10, .11, .02), 'metal', wear=.6, tint=BRASS, r=.006, cross=0); k.bloom((0, H - .005, D / 2 + .046), (0, 0, 1), .032, BRASS * 1.2, 6, ROSE, cup=.1, sway=0)
        k.box((-W / 2, UP * 0, -D / 2), (W / 2, .62, D / 2))


def bedroom(k):
    zc = BED['z']
    for s, z in ((1, zc + 1.33), (-1, zc - 1.33)):                                 # stump tables either side
        with k.at((-4.36, F, z)):
            k.lathe([(0, 0), (.25, 0), (.21, .08), (.185, .28), (.20, .46), (.215, .50)], 'bark', 26, BARK, wob=.08); a = np.linspace(0, 2 * np.pi, 27); a[-1] = 0; rr = np.linspace(0, 1, 4); V = np.stack([np.outer(rr, np.cos(a) * .213), np.full((4, 27), .503), np.outer(rr, np.sin(a) * .213)], -1); k.add(V.reshape(-1, 3), quads(4, 27), np.stack([.5 + .44 * np.outer(rr, np.cos(a)), .5 + .44 * np.outer(rr, np.sin(a))], -1).reshape(-1, 2), 'slice', (.58, .55, .5), flip=True)
            [mushroom(k, (np.cos(t) * .23, .02, np.sin(t) * .23), k.u(.05, .09), tint=TEAL, glow=.6) for t in (.2, .7, 5.9)]
            if s > 0: mushroom(k, (-.02, .50, .03), .30, .15, tint=hexc('ffd9a8'), glow=.95, spots=False); k.lamp((-.02, .62, .03), (1, .70, .42), 13, size=.10); openbook(k, (.10, .505, -.09), 70, .55)
            else: h_ = stack(k, (-.04, .503, .02), 3, .20); candle(k, (-.04, .503 + h_, .02), .10, .026, dish=BRASS); teacup(k, (.11, .503, -.08), BLUSH, GOLD); k.lamp((-.04, .75, .02), (1, .70, .42), 7, size=.05)
            k.box((-.2, 0, -.2), (.2, .55, .2))
    rug(k, (-2.35, F, .15), 1.5, 3.2, 'runner', yaw=0, tint=(.56, .5, .53)); rug(k, (-3.05, F, 2.45), 1.9, 0, 'roundrug', round_=True)
    chest(k)
    # window seat under the front window
    y = F + .44; k.board((-4.72, y - .03, 3.80), (-2.10, y - .03, 3.80), .56, .06, 'wood', wear=1.5, cross=3, round=(0, .13)); n = 13; [k.board((-4.70 + (i + .5) * 2.58 / n, F, 3.54), (-4.70 + (i + .5) * 2.58 / n, y - .06, 3.54), 2.58 / n - .005, .026, 'paint', up=(0, 0, -1), tint=hexc('efe3cf') * k.u(.94, 1.04), step=.4, back=False) for i in range(n)]
    k.block((-2.12, y - .23, 3.80), (.05, .44, .54), 'walnut', along=1, cross=2)
    with k.at((-3.42, y, 3.80)): k.cushion(2.48, .52, .11, 'damask', ROSE, 18, piping=GOLD, puff=.2)
    for x, s, t, m, yw in ((-4.45, .44, NEUTRAL, 'quilt', 150), (-4.02, .38, SAGE, 'embroidery', 176), (-2.52, .42, NEUTRAL, 'starcloth', 200), (-2.92, .34, ROSE, 'embroidery', 184)):
        with k.at((x, y + .30, 3.93), yaw=yw, pitch=62):
            with k.at((0, -.07, 0)): k.cushion(s, s, .15, m, t, 14, piping=GOLD)
    stack(k, (-3.35, y + .10, 3.78), 2, .22, 30); k.box((-4.85, UP, 3.52), (-2.10, UP + .5, 4.10)); drape(k, [(-2.75, y + .13, 3.86), (-2.74, y + .115, 3.62), (-2.73, y + .02, 3.50), (-2.72, y - .28, 3.48)], .0 + .55, 'knit', SAGE) if False else None
    # dressing table against the screen
    with k.at((WALL - .06, F, 2.00), yaw=-90):
        W = 1.10; k.board((-W / 2 - .03, .74, .24), (W / 2 + .03, .74, .24), .48, .045, 'wood', wear=1.5, tint=LIVE, round=(.12, .12)); 
        for sx in (-1, 1):
            for r_ in range(3): k.board((sx * .38 - .13, .62 - r_ * .16, .45), (sx * .38 + .13, .62 - r_ * .16, .45), .145, .028, 'paint', up=(0, 0, 1), tint=hexc('f2d3cc'), wear=1.1, step=.08); k.ball((sx * .38, .62 - r_ * .16, .475), .014, 'metal', 1, BRASS)
            k.block((sx * .38, .46, .22), (.29, .50, .42), 'paint', along=1, wear=.8, tint=hexc('ecc4bd'), cross=1)
            for z_ in (.06, .42): k.tube([(sx * .40, .22, z_), (sx * .44, .12, z_ + .01), (sx * .42, .0, z_)], [.026, .020, .014], 'wood', 8, tint=LIVE)
        a = np.linspace(0, 2 * np.pi, 41); a[-1] = 0; C = np.c_[np.cos(a) * .29, 1.28 + np.sin(a) * .42, np.full(41, .05)]; V = np.vstack([[0, 1.28, .055], C[:-1] * [1, 1, 1.1]]); k.add(V, [[0, i + 1, (i + 1) % 40 + 1] for i in range(40)], V[:, :2], 'metal', (.62, .66, .70), flip=False, N=np.tile([0, 0, 1.], (41, 1)), gloss=2.); k.block((0, 1.28, .025), (.5, .78, .02), 'walnut', along=1, wear=0)
        for j in range(3): k.limb([A(np.cos(t + j * 2.1) * (.30 + .018 * np.sin(3 * t + j * 2)), 1.28 + np.sin(t + j * 2.1) * (.43 + .018 * np.sin(3 * t + j * 2)), .06 + .016 * np.cos(3 * t + j * 2)) for t in np.linspace(0, 6.4, 22)], np.r_[.008, np.full(20, .017), .008], 7, n=60, tint=(.60, .56, .5))
        vine(k, [(-.30, 1.05, .09), (-.31, 1.45, .10), (-.10, 1.74, .10), (.18, 1.70, .10)], .05, .034, FERN, .03, .003, buds=6); bottle(k, (-.42, .765, .16), 5, .16, LIQUIDS[8], glow=.1); bottle(k, (-.32, .765, .12), 2, .12, LIQUIDS[4]); bottle(k, (.44, .765, .14), 0, .13, LIQUIDS[1]); pot(k, (.38, .765, .30), .045, .06, CREAM, 'succulent', size=.6)
        candle(k, (-.46, .765, .34), .12, .02, dish=BRASS); candle(k, (.24, .765, .10), .09, .02, dish=BRASS); k.lamp((0, 1.0, .30), (1, .72, .45), 5, size=.08); k.ball((.06, .785, .34), (.05, .012, .022), 'walnut', 1); [k.ball((-.14 + .013 * i, .772 + .004 * np.sin(i), .36 + .010 * np.sin(i * .9)), .0065, 'glaze', 1, CREAM) for i in range(16)]
        k.box((-W / 2, 0, 0), (W / 2, .8, .50)); 
    stool(k, (WALL - .70, F, 2.00), .45, .19, ROSE)
    # wardrobe, one door open on her dresses
    with k.at((WALL - .06, F, 3.20), yaw=-90):
        W, H, D = 1.20, 2.14, .52
        k.board((-W / 2, .05, D / 2), (W / 2, .05, D / 2), D, .10, 'wood', tint=LIVE); [k.board((sx * W / 2, .05, D / 2), (sx * W / 2, H - .22, D / 2), D, .05, 'paint', up=(sx, 0, 0), tint=hexc('8fae9f'), cross=3) for sx in (-1, 1)]; k.block((0, 1.0, .02), (W, 1.9, .02), 'walnut', along=1, wear=.3, cross=3)
        xs = np.linspace(-W / 2 - .06, W / 2 + .06, 21); C = np.c_[xs, H - .20 + .20 * np.cos(xs / (W / 2 + .06) * np.pi / 2), np.full(21, D - .02)]; k.sweep(C, A([(-.07, -.04), (.06, -.04), (.08, .02), (.03, .05), (-.05, .03)]), 'wood', (0, 0, 1), LIVE, crease=40.); T = np.stack([C * [1, 1, 0], C]); [k.add(T.reshape(-1, 3), quads(2, 21), T[..., [2, 0]].reshape(-1, 2), 'walnut', flip=q) for q in (True, False)]
        lt = lambda x: H - .24 + .20 * np.cos(x / (W / 2 + .06) * np.pi / 2)
        for sx, open_ in ((-1, 0), (1, 1)):
            with k.at((sx * (W / 2 - .02), .11, D), yaw=(112 if open_ else 0) * sx):
                for i in range(3): w = .575 / 3; x = -sx * (i + .5) * w; k.board((x, 0, 0), (x, lt(sx * (W / 2 - .02) + x) - .13, 0), w - .004, .03, 'paint', up=(0, 0, 1), tint=hexc('9dbcac') * k.u(.96, 1.04), step=.3)
                for y_ in (.10, 1.0, 1.55): k.board((-sx * .02, y_, .018), (-sx * .555, y_, .018), .07, .02, 'paint', up=(0, 0, 1), tint=hexc('86a797'))
                for y_ in (.32, .75, 1.28): k.bloom((-sx * .29, y_, .03), (0, 0, 1), .06, ROSE, 6, HONEY, cup=.1, sway=0, layers=2); k.leaves([(-sx * .29, y_, .024)] * 4, [(1, .5, 0), (-1, .5, 0), (1, -.5, 0), (-1, -.5, 0)], [(0, 0, 1)] * 4, .13, .05, SAGE, sway=0, bend=0)
                k.ball((-sx * .54, .85, .045), .018, 'metal', 1, BRASS)
        for i, (t, m) in enumerate(((ROSE, 'embroidery'), (NEUTRAL, 'starcloth'), (SAGE, 'damask'), (CREAM, 'linen'))):
            x = .10 + i * .125; nn, mm = 12, 11; v = np.linspace(0, 1, nn)[:, None]; u = np.linspace(-1, 1, mm)[None]; ww = np.interp(v[:, 0], [0, .06, .32, .40, 1], [.05, .16, .12, .12, .20])[:, None]; P = np.stack(np.broadcast_arrays(x + .028 * np.sin(u * 9 + i) * v + u * .02, 1.72 - v * 1.25, .26 + u * ww), -1); k.sheet(P, m, tint=t)
        k.tube([(-W / 2, 1.76, .26), (W / 2, 1.76, .26)], .013, 'metal', 8, n=2, tint=BRASS); basket(k, (-.2, H - .02, .24) if False else (-.25, .12, .25), .15, .16, 'wool'); k.box((-W / 2, 0, 0), (W / 2, 2.1, D))
    moonseat(k); washstand(k)
    for s, u, y_, w, h, p_, st_ in (('left', -1.18, F + 1.55, .0, 0, 0, 0), ('left', 3.42, F + 1.75, .44, .56, 1, 1), ('left', -3.42, F + 1.80, .46, .34, 9, 3), ('back', -1.75, F + 1.75, .58, .40, 11, 1), ('back', -2.35 + .0, F + 2.35, .30, .24, 4, 2), ('front', -1.55, F + 1.9, .0, .0, 7, 0)):
        if w: picture(k, R.pt(s, u, y_, .02), w, h, p_, yaw=R.yaw(s), style=st_)


def moonseat(k):
    """A crescent moon to swing in, hung from the tree."""
    c = A(-3.25, F + 1.18, -2.85); a = np.linspace(-.62 * np.pi, .62 * np.pi, 40)
    with k.at(c, yaw=38):
        with k.group('MoonSeat', (0, 2.0, 0)):
            for dz in (-.27, .27):
                k.tube([(-np.cos(t) * .80 * .0 + np.sin(t) * .80, -np.cos(t) * .80 + .05, dz * (1 - (abs(t) / 2.2) ** 3 * .8)) for t in a], np.interp(np.abs(a), [0, 1.9], [.030, .010]), 'wood', 9, n=54, tint=(.60, .57, .50), rough=.05)
                b = np.linspace(-.60 * np.pi, .60 * np.pi, 34); k.tube([(np.sin(t) * .62 * 1.02, -np.cos(t) * .50 + .16, dz * (1 - (abs(t) / 2.2) ** 3 * .8)) for t in b], np.interp(np.abs(b), [0, 1.9], [.022, .009]), 'wood', 8, n=44, tint=(.60, .57, .50))
            for t in np.linspace(-.46 * np.pi, .46 * np.pi, 17): z_ = .27 * (1 - (abs(t) / 2.2) ** 3 * .8); k.board((np.sin(t) * .79, -np.cos(t) * .79 + .05, -z_), (np.sin(t) * .79, -np.cos(t) * .79 + .05, z_), .085, .016, 'wood', up=(-np.sin(t), np.cos(t), 0), wear=1., tint=(.62, .58, .52), step=.2, cross=0)
            with k.at((0, -.72, 0)): k.cushion(.80, .50, .16, 'fleece', CREAM, 16, puff=.4)
            with k.at((.42, -.36, 0), roll=56): k.cushion(.42, .42, .15, 'starcloth', NEUTRAL, 13, piping=GOLD)
            with k.at((-.44, -.38, .02), roll=-56): k.cushion(.38, .38, .14, 'embroidery', ROSE, 13, piping=GOLD)
            for sx, t in ((-1, -.60 * np.pi), (1, .60 * np.pi)): p = A(np.sin(t) * .76, -np.cos(t) * .76 + .07, 0); k.tube([p, (sx * .10, 2.0, 0)], .009, 'linen', 6, n=9, tint=(.46, .36, .22)); vine(k, [p + [0, .02, 0], lerp(p, A(sx * .10, 2., 0), .35) + [.02, 0, .02], lerp(p, A(sx * .10, 2., 0), .7) - [.02, 0, .02]], .045, .030, FERN, .035, .002, buds=5)
            for sx, t in ((-1, -.63 * np.pi), (1, .63 * np.pi)): k.ball((np.sin(t) * .78, -np.cos(t) * .78 + .05, 0), .035, 'metal', 2, BRASS * 1.2, emit=.2)
        k.limb([(-.2, 2.02, .1), (0, 2.02, 0), (.2, 2.05, -.1)], [.03, .04, .03], 8, tint=BARK)
    k.box(c - [.35, .9, .35], c + [.35, -.3, .35])


def washstand(k):
    with k.at((-1.62, F, -3.78)):
        k.board((-.42, .72, .02), (.42, .72, .02), .46, .045, 'wood', wear=1.5, tint=LIVE, round=(.12, .12)); k.board((-.40, .22, .02), (.40, .22, .02), .40, .035, 'wood', wear=1.5, tint=LIVE); [k.tube([(sx * .37, .72, sz), (sx * .39, .36, sz * 1.02), (sx * .37, 0, sz)], [.024, .020, .024], 'wood', 8, tint=LIVE, rough=.05) for sx in (-1, 1) for sz in (-.15, .17)]
        with k.at((-.08, .743, .03)): k.lathe([(0, 0), (.08, 0), (.085, .012), (.17, .075), (.205, .10), (.200, .106), (.16, .078), (.07, .018), (0, .016)], 'glaze', 26, np.vstack([np.tile(CREAM, (3, 1)), [ROSE], np.tile(CREAM, (5, 1))])); k.lathe([(.155, .074), (0, .075)], 'glaze', 18, (.30, .44, .46), flip=None, gloss=1.6)
        with k.at((.25, .743, -.02)): k.lathe([(0, 0), (.05, 0), (.075, .05), (.078, .10), (.045, .18), (.042, .22), (.056, .25), (.050, .25), (.036, .21), (0, .16)], 'glaze', 20, np.vstack([np.tile(CREAM, (3, 1)), [ROSE], np.tile(CREAM, (6, 1))])); k.tube([(.05, .22, 0), (.11, .20, 0), (.11, .11, 0), (.07, .07, 0)], .008, 'glaze', 7, n=12, tint=CREAM)
        [k.lathe([(0, .24), (.07, .24), (.075, .28), (.07, .32), (0, .32)], 'embroidery', 14, t, squash=lambda P: P * [1.3, 1, 1]) if False else None for t in (ROSE,)]; basket(k, (-.17, .24, .02), .14, .14, 'wool', handle=False); pot(k, (.2, .24, .02), .07, .10, SKY, 'trail', size=.6)
        k.box((-.42, 0, -.22), (.42, .75, .26))
    pot(k, (-4.38, F, -3.62), .20, .34, TEAL, 'broad', size=2.6, band=GOLD); pot(k, (-3.86, F, -3.80), .13, .22, CREAM, 'fern', size=1.6, band=ROSE); pot(k, (-4.52, F, -2.95), .12, .20, CLAY, 'moonflower', size=1.7)


def sitting(k):
    """Bookcases, two deep chairs by the tea things, an easel, a telescope, a desk full of letters."""
    with k.at((WALL + .06, F, -.45), yaw=90):                                          # the great bookcase on the screen
        for i, x in enumerate((-1.10, 0, 1.10)):
            ys = [.06, .46, .84, 1.20, 1.54, 1.86]
            with k.at((x, 0, 0)):
                bay(k, 1.10, 2.36, ys, .30, .22, tint=(.54, .5, .46))
                for j, y in enumerate(ys):
                    if (i + j) % 5 == 2:
                        [lambda: (crystal(k, (-.30, y, .15), .16, SKY), jar(k, (-.05, y, .15), .06, .18, SAGE), pot(k, (.26, y, .15), .06, .10, CREAM, 'trail', size=.7)), lambda: (stack(k, (-.25, y, .15), 4, .20), mushroom(k, (.05, y, .15), .16, glow=.5, tint=TEAL), candle(k, (.28, y, .16), .14, .026, dish=BRASS))][(i + j) % 2](); continue
                    q = k.u(.35, .60); books(k, (-.49, y, .13), .98 * q, (.18, min(.30, (ys + [2.16])[j + 1] - y - .05)), (.13, .19), gap=.05); x_ = -.49 + .98 * q + .06; k.r.random() < .5 and pot(k, (x_ + .05, y, .15), .05, .08, k.pick([CLAY, SKY, ROSE]), k.pick(['succulent', 'fern', 'daisies']), size=.6)
                    if x_ < .20: books(k, (x_ + .16, y, .13), .49 - x_ - .16, (.18, min(.29, (ys + [2.16])[j + 1] - y - .05)), (.13, .19), gap=.05)
        k.box((-1.66, 0, 0), (1.66, 2.3, .33)); [k.lamp((x, y, .62), (1, .77, .50), e, size=.12) for x, y, e in ((-1.1, 1.75, 4), (0, 1.0, 4), (1.1, 1.75, 4))]
        for x in (.36, .76): k.board((x, .02, .78), (x, 2.24, .36), .06, .035, 'wood', up=(1, 0, 0), tint=LIVE)              # a ladder
        for i in range(7): t = (i + .6) / 7.4; k.board((.36, lerp(.02, 2.24, t), lerp(.78, .36, t)), (.76, lerp(.02, 2.24, t), lerp(.78, .36, t)), .07, .028, 'wood', tint=LIVE, step=.2)
    c = A(1.05, F, .75); rug(k, c, 2.9, 0, 'roundrug', round_=True, tint=(.54, .52, .54))
    armchair(k, (.28, F, 1.45), 128, ROSE); armchair(k, (1.95, F, .10), -52, SAGE)
    with k.at(c + [.08, 0, .06]):                                                    # tea on a tray-topped table
        k.lathe([(0, .46), (.34, .46), (.37, .47), (.375, .50), (.35, .495), (0, .49)], 'wood', 30, (.60, .56, .5), wob=.02); [k.limb([(np.cos(t) * .28, 0, np.sin(t) * .28), (np.cos(t) * .10, .16, np.sin(t) * .10), (np.cos(t + 1.) * .08, .30, np.sin(t + 1.) * .08), (np.cos(t + 1.6) * .24, .46, np.sin(t + 1.6) * .24)], [.022, .032, .030, .024], 9, tint=BARK) for t in (0, 2.09, 4.19)]
        k.lathe([(0, .496), (.24, .497), (.25, .498), (0, .50)], 'embroidery', 28, (.56, .54, .52), flip=None)
        with k.group('Teapot2', (.0, .50, .0)): teapot(k, (0, .50, 0), hexc('b7d3c9'), CREAM, 1.1, yaw=-30)
        teacup(k, (.20, .50, .14), BLUSH, GOLD, 1.05); teacup(k, (-.20, .50, -.10), CREAM, TEAL, 1.05); k.spot('steam', (.20, .57, .14)); bottle(k, (-.10, .50, .22), 4, .10, LIQUIDS[3]); candle(k, (.14, .50, -.19), .09, .022, dish=BRASS); k.lamp((.14, .68, -.19), (1, .7, .42), 5, size=.05); k.box((-.32, 0, -.32), (.32, .5, .32))
    desk(k); easel(k); telescope(k); rail(k)
    with k.at((3.70, F, 3.62)): pass
    m = A(1.05, F + 2.95, .75)                                                      # the moon over the tea table, with her small planets
    k.tube([m + [0, .20, 0], (m[0], vault(m[2]) - .05, m[2])], .005, 'linen', 5, n=5, tint=(.5, .4, .22))
    with k.group('Mobile', m):
        k.ball(m, .20, 'plaster', 3, hexc('fff0cf'), lump=.02, f=7., emit=.95); [k.lathe([(0, 0)] * 2, 'metal') if False else None]
        a = np.linspace(0, 2 * np.pi, 49)
        for r_, y_, inc in ((.42, 0, .10), (.62, -.03, -.14)): k.tube([m + A(np.cos(t) * r_, y_ + np.sin(t + 1) * inc, np.sin(t) * r_) for t in a], .005, 'metal', 5, n=60, tint=BRASS * 1.2, caps=False, flip=None)
        for r_, inc, t, s, col in ((.42, .10, .8, .045, SKY), (.42, .10, 3.6, .035, ROSE), (.62, -.14, 2.2, .055, HONEY), (.62, -.14, 5.0, .040, TEAL), (.62, -.14, 0.2, .030, LILAC)): k.ball(m + A(np.cos(t) * r_, (0 if r_ < .5 else -.03) + np.sin(t + 1) * inc, np.sin(t) * r_), s, 'glaze', 2, col, emit=.15)
        for t in np.arange(8) * .785: p = m + A(np.cos(t) * .62, -.03 + np.sin(t + 1) * -.14, np.sin(t) * .62); l = .16 + .10 * (int(t * 10) % 3); k.tube([p, p - [0, l, 0]], .0014, 'metal', 3, n=2, tint=BRASS, caps=False, flip=None); k.ball(p - [0, l + .02, 0], (.018, .026, .010), 'glaze', 1, hexc('fff0b8'), power=1.1, emit=.8)
    k.lamp(m, (1, .84, .62), 34, size=.22)
    lantern(k, (3.70, F + 1.95, 3.3), 1.15, power=8, chain=.95); lantern(k, (2.0, F + 2.05, -3.2), 1.15, power=11, chain=.80); lantern(k, (-2.0, F + 2.05, -3.0), 1.1, power=9, chain=.85); lantern(k, (-2.15, F + 2.1, 2.9), 1.1, power=9, chain=.80)
    for s, u, y_, w, h, p_, st_ in (('back', 1.35, F + 1.72, .78, .50, 7, 1), ('back', 2.25, F + 1.55, .40, .52, 1, 2), ('back', 2.12 + .0, F + 2.25, .34, .26, 5, 0), ('front', 1.55, F + 1.78, .70, .48, 2, 1), ('front', 2.32, F + 1.60, .36, .46, 9, 3), ('right', -.3, F + 2.35, 1.10, .66, 11, 1), ('right', -1.75, F + 2.15, .56, .42, 3, 2), ('right', .95, F + 2.15, .44, .56, 0, 3)): picture(k, R.pt(s, u, y_, .02), w, h, p_, yaw=R.yaw(s), style=st_)
    for side, pts, fl, sd in (('back', [(-.78, F + 1.0), (-.72, F + 1.9), (-.60, F + 2.6), (0, F + 2.78), (.62, F + 2.6), (.74, F + 1.9), (.72, F + 1.0)], ((.2, .05, ROSE, 5), (.5, .065, BLUSH, 6), (.75, .05, HONEY, 5)), 21), ('front', [(-.78, F + 1.0), (-.74, F + 1.9), (-.6, F + 2.6), (0, F + 2.78), (.62, F + 2.6), (.76, F + 1.9)], ((.25, .05, LILAC, 6), (.55, .065, ROSE, 5), (.8, .05, HONEY, 5)), 22), ('right', [(1.42, F + 1.0), (1.45, F + 1.9), (1.6, F + 2.6), (2.225, F + 2.82), (2.85, F + 2.6), (3.0, F + 1.9), (2.98, F + 1.0)], ((.3, .05, ROSE, 5), (.5, .06, BLUSH, 6), (.72, .05, LILAC, 6)), 23)): mural_leafline(k, R, side, pts, .085, .045, hexc('e9efdc'), .055, .009, fl, sd)


def armchair(k, p, yaw, tint):
    """A deep wing chair; its lap toward +Z."""
    with k.at(p, yaw=yaw):
        for sx in (-1, 1):
            for z_, l in ((.28, .17), (-.26, .17)): k.lathe([(0, 0)] * 2, 'wood') if False else k.tube([(sx * .28, l, z_), (sx * .31, .08, z_ + .015), (sx * .29, 0, z_)], [.034, .024, .018], 'wood', 9, tint=LIVE)
        soft = lambda c, r, m='damask', t=tint, **q: k.ball(c, r, m, 3, t, power=3.4, lump=.03, f=3., **q)
        soft((0, .27, .02), (.36, .13, .36)); soft((0, .425, .06), (.27, .085, .31), t=A(tint) * 1.08)
        n, m_ = 16, 17; v = np.linspace(0, 1, n); u = np.linspace(-1, 1, m_)                                                            # buttoned back with wings
        for q, th in ((1, .0), (-1, .13)):
            hw = np.interp(v, [0, .25, .8, 1], [.33, .35, .38, .30])[:, None]; X = u[None] * hw; Y = .30 + v[:, None] * .82 + .05 * np.cos(u[None] * 1.4) * v[:, None]; Z = -.22 - .16 * v[:, None] + .20 * np.abs(u[None]) ** 3.2 * np.interp(v, [0, .3, .85, 1], [.4, 1, .9, .3])[:, None] - th * (1 - .75 * np.abs(u[None]) ** 6) * np.sin(np.pi * np.clip(v[:, None] * .9 + .1, 0, 1)) ** .3
            if q > 0: Z = Z + .022 * np.abs(np.sin(X * 14)) * np.abs(np.sin((Y - .3) * 12)) - .0
            P = np.stack(np.broadcast_arrays(X, Y, Z), -1); k.add(P.reshape(-1, 3), quads(n, m_), np.stack(np.broadcast_arrays(X, Y), -1).reshape(-1, 2), 'damask', tint, flip=q < 0, crease=85.)
        top_ = [(u_ * np.interp(abs(u_), [0, 1], [.30, .30]), 1.12 + .05 * np.cos(u_ * 1.4), -.39 + .06 * abs(u_) ** 3) for u_ in np.linspace(-1, 1, 11)]; k.tube([(-.36, .55, -.12)] + [(-.385, .95, -.18)] + top_ + [(.385, .95, -.18), (.36, .55, -.12)], .045, 'damask', 10, n=34, tint=tint)
        for sx in (-1, 1): k.tube([(sx * .36, .30, -.24), (sx * .37, .58, -.16), (sx * .38, .62, .10), (sx * .38, .58, .33), (sx * .37, .42, .365), (sx * .36, .22, .35)], [.06, .075, .078, .072, .062, .05], 'damask', 12, n=22, tint=tint); k.ball((sx * .385, .585, .365), (.045, .045, .02), 'wood', 1, LIVE)
        with k.at((.05, .50, -.08), yaw=8, pitch=66): k.cushion(.36, .36, .13, 'starcloth' if tint is ROSE else 'quilt', NEUTRAL, 13, piping=GOLD)
        drape(k, [(-.30, 1.17, -.52), (-.30, 1.19, -.40), (-.28, 1.02, -.27), (-.26, .72, -.20)], .0 + .30, 'knit', CREAM) if tint is SAGE else None
        k.box((-.38, 0, -.40), (.38, .55, .36))


def desk(k):
    with k.at((.05, F, 3.72), yaw=180):                                              # she faces the window
        W = 1.35; k.board((-W / 2 - .04, .745, 0), (W / 2 + .04, .745, 0), .62, .05, 'wood', wear=1.7, tint=LIVE, cross=4, round=(.16, .16))
        for sx in (-1, 1): k.block((sx * .48, .40, 0), (.34, .62, .52), 'walnut', along=1, wear=.9, cross=2); [k.board((sx * .48 - .15, .60 - r_ * .19, .265), (sx * .48 + .15, .60 - r_ * .19, .265), .17, .03, 'wood', up=(0, 0, 1), wear=1.3, step=.09) for r_ in range(3)]; [k.ball((sx * .48, .60 - r_ * .19, .29), .015, 'metal', 1, BRASS) for r_ in range(3)]; k.block((sx * .48, .05, 0), (.36, .10, .54), 'wood', wear=1.3, tint=LIVE)
        y = .772; openbook(k, (.02, y, .10), 180 + 180, .9); stack(k, (-.52, y, -.10), 4, .22); jar(k, (.55, y, -.16), .05, .11, TEAL, 'open'); a_ = np.arange(7) * 2.4
        for i in range(6): t = i * 1.05; k.leaves([(.55, y + .10, -.16)], [(np.cos(t) * .35, 1, np.sin(t) * .35)], [(np.cos(t), -.35, np.sin(t))], .24, .045, [CREAM, SKY, ROSE, SAGE, LILAC, HONEY][i], 'petal', bend=.12, rows=4, sway=.05)
        with k.at((.10, y + .045, .12), yaw=20):
            with k.group('Quill2', (0, 0, 0)): quill(k, ROSE)
        candle(k, (.34, y, -.18), .15, .026, dish=BRASS); mushroom(k, (-.34, y, -.20), .22, .10, tint=hexc('ffdfae'), glow=.55, spots=False); k.lamp((-.34, y + .18, -.12), (1, .74, .45), 4, size=.08)
        for i in range(5): k.board((-.28 + .02 * i, y + .002 + .002 * i, .12 + .01 * i), (-.14 + .02 * i, y + .002 + .002 * i, .14 - .01 * i), .19, .0025, 'parchment', wear=.3, r=.001, step=.05, cross=1)
        k.box((-W / 2, 0, -.30), (W / 2, .78, .32))
    with k.at((.02, F, 2.98), yaw=6):                                                # chair of bent branches
        k.lathe([(0, .43), (.20, .43), (.215, .45), (.20, .465), (0, .465)], 'wood', 20, LIVE, wob=.03); k.lathe([(0, .465), (.19, .467), (.20, .49), (.15, .515), (0, .52)], 'embroidery', 18, SKY, crease=80.); [k.tube([(np.cos(t) * .15, .44, np.sin(t) * .15), (np.cos(t) * .22, 0, np.sin(t) * .22)], [.020, .015], 'wood', 8, tint=LIVE, rough=.06) for t in (.8, 2.35, 3.95, 5.5)]
        k.limb([(-.19, .45, -.06), (-.23, .75, -.12), (-.16, 1.0, -.16), (0, 1.06, -.18), (.16, 1.0, -.16), (.23, .75, -.12), (.19, .45, -.06)], .021, 8, tint=BARK, n=34); [k.tube([(x, .46, -.13), (x * 1.15, .78, -.15), (x * .8, 1.03, -.17)], .010, 'wood', 6, tint=LIVE) for x in (-.09, 0, .09)]


def easel(k):
    """She paints, too: this one still wet."""
    with k.at((2.30, F, -1.55), yaw=-128):
        for a, b in (((-.30, 0, .10), (-.05, 1.72, -.12)), ((.30, 0, .10), (.05, 1.72, -.12)), ((0, 0, -.50), (0, 1.60, -.15))): k.board(a, b, .045, .028, 'wood', up=(0, 0, 1), tint=LIVE)
        k.board((-.34, .72, .045), (.34, .72, .045), .07, .03, 'wood', tint=LIVE)
        with k.at((0, 1.05, .035), pitch=-8): picture(k, (0, 0, 0), .66, .50, 11, style=2, tint=CREAM, deep=.02, tilt=0)
        for i in range(5): k.ball((-.2 + i * .085, .745, .05), (.017, .010, .017), 'glaze', 1, [ROSE, HONEY, SKY, SAGE, LILAC][i])
        k.box((-.25, 0, -.35), (.25, 1.2, .1))
    with k.at((2.42, F, -2.12)):
        stool(k, (0, 0, 0), .50, .15, None); k.lathe([(0, .50), (.045, .50), (.05, .60), (.045, .602), (0, .52)], 'glaze', 14, SKY); [k.tube([(0, .52, 0), (np.cos(t) * .05, .74, np.sin(t) * .05)], .0035, 'wood', 5, n=2) for t in (0, 1.4, 2.9, 4.1)]; [k.ball((np.cos(t) * .054, .757, np.sin(t) * .054), (.007, .016, .007), 'fleece', 1, c_) for t, c_ in ((0, ROSE), (1.4, SKY), (2.9, HONEY), (4.1, FERN))]


def telescope(k):
    with k.at((2.42, F, 3.35), yaw=20):
        for t in (0, 2.09, 4.19): k.tube([(np.cos(t) * .05, .98, np.sin(t) * .05), (np.cos(t) * .32, 0, np.sin(t) * .32)], [.020, .014], 'walnut', 8, tint=(.55, .5, .46))
        k.lathe([(0, .94), (.06, .94), (.065, .98), (.03, 1.02), (.025, 1.10), (0, 1.12)], 'metal', 14, BRASS)
        with k.at((0, 1.14, 0), pitch=-28): k.tube([(0, 0, -.42), (0, 0, -.40), (0, 0, -.12), (0, 0, -.10), (0, 0, .30), (0, 0, .32), (0, 0, .56), (0, 0, .58)], .05, 'metal', 16, n=9, tint=BRASS) if False else k.sweep([(0, 0, z) for z in (-.46, -.44, -.40, -.39, -.16, -.15, .22, .23, .52, .54, .56)], np.stack([np.stack([np.cos(np.linspace(0, 6.283, 17)[:-1]) * r_, np.sin(np.linspace(0, 6.283, 17)[:-1]) * r_], -1) for r_ in (.030, .034, .034, .024, .024, .038, .038, .050, .050, .058, .056)]), 'metal', tint=np.stack([BRASS * 1.15] * 4 + [COPPER] * 2 + [BRASS] * 2 + [COPPER * 1.1] * 3), crease=35.)
        k.box((-.2, 0, -.2), (.2, 1.2, .2))


def rail(k):
    """Living branches guard the stairwell."""
    x, z0, z1 = STAIR['x0'] - .05, STAIR['top'] + .02, STAIR['foot'] + .05
    top = [(x + .02 * np.sin(t * 7), F + .95 + .035 * np.sin(t * 11), lerp(z0, z1, t)) for t in np.linspace(0, 1, 11)]; k.limb(top, .045, 12, tint=BARK, ridge=.10); end = [(q, F + .95 + .03 * np.sin(q * 5), z1 + .015 * np.sin(q * 6)) for q in np.linspace(x, 4.80, 6)]; k.limb(end, .043, 12, tint=BARK, ridge=.10)
    for p in ((x, z0), (x, z1), (x, (z0 + z1) / 2), (4.72, z1)): k.limb([(p[0], F - .1, p[1]), (p[0] + .01, F + .5, p[1]), (p[0], F + 1.08, p[1])], [.075, .058, .062], 12, tint=BARK, ridge=.12); mushroom(k, (p[0], F + 1.09, p[1]), .09, .07, tint=TEAL, glow=.6)
    C = np.vstack([spline(top, 40), spline(end, 16)])
    for i in range(1, 55, 2): p = C[i]; w = .05 * np.sin(i * 1.7); d = A(0, 0, 1) if i < 40 else A(1, 0, 0); k.limb([p * [1, 0, 1] + [0, F - .02, 0], p * [1, 0, 1] + [0, F + .33, 0] + d * w, p * [1, 0, 1] + [0, F + .66, 0] - d * w * .7, p], [.022, .016, .015, .021], 7, tint=BARK, ridge=.10)
    vine(k, [C[0] + [0, .04, 0]] + [C[i] + [.03 * np.sin(i), .05 + .02 * np.cos(i * 2), 0] for i in range(5, 38, 6)], .065, .042, FERN, .032, .004, buds=12); vine(k, [C[41] + [0, .04, 0], C[46] + [0, .06, .02], C[54] + [0, .04, 0]], .065, .042, MOSS, .034, .004, buds=5)
    for i in (8, 30): k.lamp(C[i] + [-.14, .15, 0], (1, .82, .76), 1.8, kind='magic', size=.08)
    for s, u in (): pass
    k.box((x - .06, UP, z0), (x + .06, UP + 1.2, z1 + .05)); k.box((x, UP, z1 - .05), (4.85, UP + 1.2, z1 + .07))


def dress(k):
    """Curtains, garlands of lights, window sills."""
    for i, (s, u) in enumerate(UPPER_WINDOWS):
        c = {'front': (u, UWY, R.hd), 'back': (u, UWY, -R.hd), 'left': (-R.hw, UWY, u), 'right': (R.hw, UWY, u)}[s]; bedroom_ = u < WALL if s in ('front', 'back') else s == 'left'
        with k.at(c, yaw=R.yaw(s)):
            k.tube([(-.74, .86, .13), (0, .866, .13), (.74, .86, .13)], .012, 'metal', 8, n=7, tint=BRASS); [k.ball((q * .76, .86, .13), .022, 'metal', 1, BRASS) for q in (-1, 1)]
            for sd in (-1, 1): curtain(k, *((-.72, -.04) if sd < 0 else (.04, .72)), -.62 if not (s == 'left' and False) else -.62, .85, .12, 'linen' if bedroom_ else 'embroidery', (.56, .53, .52) if bedroom_ else NEUTRAL, tie=-.10, side=sd, trim=ROSE if bedroom_ else SAGE)
            x = -.34
            for kd in [('moonflower', 'candle', 'succulent'), ('daisies', 'crystal', 'trail'), ('lavender', 'candle', 'fern')][i % 3]:
                p = (x, -.575 - .115 + .0, .10)
                if kd == 'candle': candle(k, p, .09, .024, dish=BRASS)
                elif kd == 'crystal': crystal(k, p, .13, LILAC)
                else: pot(k, p, .055, .09, k.pick([CLAY, CREAM, SKY, ROSE]), kd, size=.65)
                x += .33
            for j in range(3): l = .20 + .10 * j; q = A(-.18 + .18 * j, .52, .20); k.tube([q, q - [0, l, 0]], .0012, 'metal', 3, n=2, tint=BRASS, caps=False, flip=None); [k.ball(q - [0, l + .02, 0], (.016, .024, .016), 'glaze', 1, k.pick([LILAC, SKY, ROSE]), power=1.2, emit=.4)]
    for a, b, d in ((A(-4.7, 6.72, 4.0), A(-1.0, 6.72, 4.0), .28), (A(-4.7, 6.72, -4.0), A(-1.0, 6.72, -4.0), .28), (A(-.8, 6.72, 4.0), A(4.7, 6.72, 4.0), .34), (A(-.8, 6.72, -4.0), A(4.7, 6.72, -4.0), .34)):   # strings of little lights
        n = 26; t = np.linspace(0, 1, n); sag = d * (1 - (np.abs((t * 2) % 1 - .5) * 2) ** 2); C = lerp(a, b, t[:, None]) - np.c_[t * 0, sag, t * 0] - A(0, 0, .10 * np.sign(a[2])); k.tube(C, .003, 'linen', 4, n=60, tint=(.32, .36, .26), caps=False, flip=None); [k.ball(q - [0, .030, 0], (.015, .022, .015), 'wax', 1, k.pick([hexc('ffe2a0'), hexc('ffc9b0'), hexc('ffd0dc'), hexc('d9f0d0')]), emit=.95, sway=.5) for q in C[1:-1]]


def afloat(k):
    """What the house keeps in the air by itself."""
    floats(k, 'FloatsC', (1.05, 6.42, 1.35), 6, 1.0); floats(k, 'FloatsD', (-3.1, 6.75, -1.9), 4, .7)
    with k.at((3.05, F + 1.75, 3.05), yaw=-140, pitch=-20):
        with k.group('HoverBook2', (0, 0, 0)): openbook(k, (0, 0, 0), s=1.05)


def phases(k):
    """The moon's month in beaten brass, strung across the gable over the pictures."""
    at = lambda z: F + 3.06 + .62 * (1 - (z / 2.6) ** 2)
    for z, t in zip(np.linspace(-2.45, 2.45, 7), (.62, .10, -.45, -1., -.45, .10, .62)):
        r = .235 if t == -1. else .185 - .012 * abs(z); y = np.linspace(-1, 1, 21) * .999; limb = np.sqrt(1 - y * y); X = lerp((t * limb)[:, None], limb[:, None], np.linspace(0, 1, 9)[None]) * (1 if z >= 0 else -1); Y = np.repeat(y[:, None], 9, 1)
        V = np.stack([X * r, Y * r, .010 + .045 * r / .2 * np.sqrt(np.clip(1 - (X ** 2 + Y ** 2) * .97, 0, 1))], -1); Q = quads(21, 9); a, b, c = V.reshape(-1, 3)[Q[len(Q) // 2]]
        with k.at(R.pt('right', z, at(z), .035), yaw=R.yaw('right')):
            k.add(V.reshape(-1, 3), Q, V[..., :2].reshape(-1, 2), 'metal', BRASS * 1.5, flip=bool(np.cross(b - a, c - a)[2] < 0), emit=.16, crease=85.)
            k.tube([(0, r + .01, .01), (.004, r + .09, .012)], .004, 'metal', 6, n=3, tint=BRASS, flip=None)
            for j in range(3): q = A(k.u(-.03, .03), -r - .07 - .075 * j, .02); k.ball(q, (.012 - .002 * j,) * 3, 'metal', 1, BRASS * 1.4, emit=.35)
    zs = np.linspace(-2.95, 2.95, 40); k.tube([R.pt('right', z, at(z) + .30 + .035 * np.cos(z * 7.7), .045) for z in zs], .0055, 'linen', 6, n=80, tint=(.60, .54, .48))
    for z in np.linspace(-2.7, 2.7, 13): p = R.pt('right', z, at(z) + .30 + .035 * np.cos(z * 7.7), .055); k.leaves([p, p], [(0, -.5, .8), (0, -.5, -.8)], [(-1, 0, 0)] * 2, .095, .04, SAGE, sway=0, bend=0)


def make(k):
    shell(k); tree(k); phases(k); bed(k); bedroom(k); sitting(k); dress(k); afloat(k)
