"""The things a smith makes and works with. Every function takes the Kit first;
weapons lie along +X (point outward) in XY with their face toward +Z, the
middle of the grip at the origin."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'lily_house'))
from shell import *

from textures import INDEX
STEEL, BLUED, SOOT, BLACK = A(.50, .51, .54), A(.31, .37, .48), A(.27, .26, .26), A(.12, .12, .13)
OAK, CHAR, HIDE, OX = A(.50, .45, .40), A(.24, .21, .20), A(.38, .27, .18), A(.36, .13, .10)
EMBER = A(1., .42, .12)
WRAPS = [HIDE, OX, A(.20, .23, .30), A(.17, .16, .16), A(.27, .30, .20)]


def slabwise(k, outline, t, edge, mat='metal', tint=STEEL, z=0., ridge=0., **kw):
    """A flat forged piece from its outline (x, y; counter-clockwise), thickest inside, thin at its edges."""
    P = blob(outline, max(36, len(outline) * 7)) if kw.pop('soft', True) else A(outline); c = P.mean(0); n = len(P); rows = []
    for f, h in ((1., edge), (.86, t * .8), (.5, t), (0., t + ridge)): rows.append(np.c_[c + (P - c) * f, np.full(n, h / 2)])
    up = np.vstack(rows); F = []
    for r in range(3):
        for i in range(n): j = (i + 1) % n; a, b, c_, d = r * n + i, r * n + j, (r + 1) * n + i, (r + 1) * n + j; F += [[a, b, c_], [b, d, c_]]
    F = np.array(F); dn = up * [1, 1, -1]; m = len(up); G = np.vstack([F, F[:, ::-1] + m, [[i, i + m, (i + 1) % n] for i in range(n)], [[(i + 1) % n, i + m, (i + 1) % n + m] for i in range(n)]])
    V = np.vstack([up, dn]) + [0, 0, z]; return k.add(V, G, V[:, :2], mat, tint, flip=None, crease=35., **kw)


def blade(k, l, w, tip=.16, t=.011, tint=STEEL, curve=0., fuller=True, x0=0., belly=0., emit=0.):
    """A ground blade with a fuller, from x0 along +X. emit may be a function of 0..1 along it."""
    n = 26; q = np.r_[np.linspace(0, 1 - tip, 16), 1 - tip + tip * np.sin(np.linspace(0, np.pi / 2, n - 15)[1:])]; n = len(q)
    s = np.where(q < 1 - tip, 1 - .22 * q + belly * np.sin(np.pi * q), 0); s0 = 1 - .22 * (1 - tip) + belly * np.sin(np.pi * (1 - tip)); s = np.where(q >= 1 - tip, s0 * np.clip((1 - q) / tip, 0, 1) ** .8, s) + .004
    rows = A([(-1, 0), (-.72, .55), (-.34, 1.), (-.18, .45 if fuller else 1.), (.18, .45 if fuller else 1.), (.34, 1.), (.72, .55), (1, 0)]); m = len(rows)
    y = curve * l * (q ** 2 - .2 * q)[:, None]; X = np.broadcast_to((x0 + q * l)[:, None], (n, m)); Y = y + rows[None, :, 0] * s[:, None] * w / 2; Z = rows[None, :, 1] * t / 2 * np.sqrt(s)[:, None]
    up = np.stack([X, Y, Z], -1).reshape(-1, 3); F = quads(n, m); V = np.vstack([up, up * [1, 1, -1]]); e = np.zeros(len(V)) if not callable(emit) else np.tile(np.repeat(emit(q), m), 2)
    return k.add(V, np.vstack([F, F[:, ::-1] + len(up)]), V[:, :2] * 1.0, 'metal', tint, flip=None, crease=28., emit=e, gloss=1.5)


def grip(k, x0, x1, r, tint, guard=BRASS):
    """A leather-wound grip."""
    n = int((x1 - x0) / .012); x = np.linspace(x0, x1, n); k.tube(np.c_[x, x * 0, x * 0], r * (1.02 + .10 * np.sin(np.arange(n) * 2.1) - .12 * np.abs(np.linspace(-1, 1, n)) ** 2), 'leather', 12, n=n, tint=tint, flat=.72)
    for q in (x0, x1): k.tube([(q - .006, 0, 0), (q + .006, 0, 0)], r * 1.22, 'metal', 12, n=3, tint=guard, flat=.8)


def sword(k, l=.92, w=.052, style=0, tint=STEEL, fit=BRASS, wrap=HIDE, curve=0.):
    h = .20 if style != 2 else .30; grip(k, -h / 2, h / 2, .0165, wrap, fit); blade(k, l, w, tint=tint, x0=h / 2 + .02, curve=curve, belly=.12 if style == 3 else 0., tip=.10 if style == 1 else .2)
    g = {0: [(0, -.105, 0), (.012, -.05, 0), (0, 0, 0), (.012, .05, 0), (0, .105, 0)], 1: [(.055, -.115, 0), (.012, -.075, 0), (0, 0, 0), (.012, .075, 0), (.055, .115, 0)], 2: [(.05, -.15, 0), (.0, -.09, 0), (.008, 0, 0), (0, .09, 0), (.05, .15, 0)], 3: [(-.05, -.075, 0), (.01, -.05, 0), (0, 0, 0), (.01, .05, 0), (.05, .075, 0)]}[style]
    k.tube([A(q) + [h / 2 + .012, 0, 0] for q in g], [.013, .010, .0145, .010, .013], 'metal', 10, n=26, tint=fit, tips=True, flat=.8)
    if style == 2: k.tube([(h / 2 + .10, -.05, 0), (h / 2 + .10, .05, 0)], .009, 'metal', 8, n=5, tint=fit, tips=True)
    k.ball((h / 2 + .012, 0, .010), (.013, .017, .009), 'glaze', 2, k.pick([RED, SKY, HONEY, FERN]), gloss=1.6)
    if style in (0, 3): k.ball((-h / 2 - .022, 0, 0), (.024, .024, .014), 'metal', 2, fit)
    else: k.ball((-h / 2 - .026, 0, 0), (.026, .019, .016), 'metal', 2, fit); k.ball((-h / 2 - .050, 0, 0), .007, 'metal', 1, fit)


def haft(k, l, r=.017, tint=OAK, wrap=HIDE, x0=-.12):
    n = 14; x = np.linspace(x0, x0 + l, n); k.tube(np.c_[x, .012 * np.sin(np.linspace(0, 3, n)), x * 0], r * (1 + .14 * np.cos(np.linspace(0, 6.28, n))), 'wood', 12, n=20, tint=tint, tips=True, flat=.8)
    q = np.arange(int(l * .30 / .011)); k.tube(np.c_[x0 + .03 + q * .011, q * 0, q * 0], r * (1.18 + .10 * np.sin(q * 2.2)), 'leather', 12, n=len(q), tint=wrap, flat=.8)


def axe(k, l=.80, s=1., double=False, tint=STEEL, wrap=HIDE):
    haft(k, l, wrap=wrap); x = l - .20
    for sg in ((1, -1) if double else (1,)):
        with k.at((x, 0, 0), roll=0 if sg > 0 else 180):
            slabwise(k, A([(-.030, .01), (.030, .01), (.048, .07), (.105, .150), (.085, .185), (0, .200), (-.085, .185), (-.105, .150), (-.048, .07)]) * s, .026 * s, .002, tint=tint, gloss=1.4)
    k.block((x, 0, 0), (.085 * s, .055 * s, .040 * s), 'metal', tint=tint * .7, r=.008, cross=2, step=.03)
    if not double: k.block((x, -.045 * s, 0), (.05 * s, .06 * s, .034 * s), 'metal', tint=tint * .75, r=.009, cross=2, step=.03)
    k.ball((l - .115, 0, 0), .019, 'metal', 2, BRASS)


def hammer(k, l=.42, s=1., tint=SOOT, wrap=HIDE, face=True):
    haft(k, l, .014 * s ** .5, wrap=wrap, x0=-l * .32); x = l * .66
    prof = A([(.0, -.075), (.024, -.075), (.028, -.068), (.024, -.045), (.026, -.02), (.026, .02), (.022, .045), (.015, .065), (.006, .078), (0, .079)]) * s
    with k.at((x, 0, 0)): k.lathe(prof, 'metal', 8, tint, crease=32., gloss=1.2)


def sledge(k, l=.44, s=1.25, tint=STEEL, wrap=OX):
    """The forging hammer: a squared head with a wide face, drawn in to a blunt peen."""
    haft(k, l, .016, wrap=wrap, x0=-l * .32); x = l * .66; h = .095
    with k.at((x, 0, 0)):
        k.block((0, -.012, 0), (.056, .085, .056), 'metal', tint=tint * .62, along=1, r=.008, cross=3, step=.03, gloss=1.1)
        k.block((0, -.072, 0), (.066, .046, .066), 'metal', tint=tint * .95, along=1, r=.010, cross=3, step=.02, gloss=1.6)
        k.board((0, .028, 0), (0, h, 0), .056, .050, 'metal', up=(0, 0, 1), tint=tint * .62, taper=.55, r=.008, cross=3, step=.02, gloss=1.1)
        k.block((.031, .002, 0), (.012, .026, .022), 'wood', tint=OAK)


def glove(k, x=-.07, r=.017, arm=(-.42, -.13, .10), tint=A(.36, .29, .22), worn=1.5, sleeve=True):
    """A smith's gauntlet shut round a haft along X (right hand at +Z, fingers under it, thumb over it), modelled as one
    skin: rounded bones melted together, the wrist strapped, a stiff flared cuff, the sleeve going back to `arm`."""
    from skimage.measure import marching_cubes
    from scipy.ndimage import laplace, gaussian_filter, map_coordinates
    st = .0027; lo = A(x - .20, -.105, -.075); hi = A(x + .085, .085, .135); g = [np.arange(l, h, st) for l, h in zip(lo, hi)]; G = np.stack(np.meshgrid(*g, indexing='ij'), -1)
    def bone(p, q, ra, rb):
        p, q = A(p), A(q); d = q - p; t = np.clip(((G - p) @ d) / (d @ d), 0, 1); return np.linalg.norm(G - p - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
    def melt(a, b, h): t = np.clip(.5 + .5 * (b - a) / h, 0, 1); return b * (1 - t) + a * t - h * t * (1 - t)
    def run(P, R, h=.004):
        f = None
        for i in range(len(P) - 1): e = bone(P[i], P[i + 1], R[i], R[i + 1]); f = e if f is None else melt(f, e, h)
        return f
    q = r + .013; hand = None
    for i in range(4):
        px = x + .040 - i * .0235; w = [.0128, .0136, .0132, .0118][i]; out = [.000, .004, .002, -.004][i]
        f = run([(px - .008, .010, q + .012), (px, -.012, q + .010 + out), (px, -q - .004, q * .45), (px, -q - .002, -q * .5), (px, -.006, -q - .002), (px - .001, .014, -q * .72)], [w * 1.12, w * 1.10, w, w * .97, w * .98, w * .86])
        hand = f if hand is None else melt(hand, f, .0028)      # joined, with a groove left between them
    wrist = A(x - .066, .002, q + .006)
    back = melt(run([(x + .034, .010, q + .008), (x - .020, .010, q + .010), wrist], [.0165, .021, .026], .01), run([(x + .012, -.012, q + .010), (x - .030, -.012, q + .008), wrist], [.017, .020, .026], .01), .014)
    hand = melt(hand, back, .007)
    hand = melt(hand, run([(x - .050, .016, q + .004), (x - .022, .034, q - .010), (x + .010, q + .010, .004), (x + .034, q + .004, -.013), (x + .048, q - .010, -.024)], [.020, .0172, .0148, .0138, .0108]), .006)
    a, b = wrist, A(arm); d = unit(b - a); u = (G - a) @ d; rad = np.linalg.norm((G - a) - u[..., None] * d, axis=-1)
    hand = melt(hand, np.maximum(rad - .029, np.maximum(-u, u - .05)), .012)
    hand += .0011 * noise3(G.reshape(-1, 3), 7, 60.).reshape(u.shape) + .0009 * np.sin(u * 330) * np.exp(-((u - .012) / .016) ** 2)      # creases at the wrist
    bell = np.interp(u, [.018, .040, .085, .125], [.032, .036, .056, .064]); cuff = np.maximum(np.abs(rad - bell) - .0032, np.maximum(.020 - u, u - .118)); lip = np.hypot(rad - .0625, u - .117) - .0058
    band = np.maximum(np.abs(rad - .0345) - .0042, np.abs(u - .026) - .0085)
    f = np.minimum(np.minimum(hand, melt(cuff, lip, .003)), band); cav = gaussian_filter(laplace(gaussian_filter(f, 1.2)), 1.) / st
    V, F, N, _ = marching_cubes(f, 0., spacing=(st,) * 3); c = np.clip(map_coordinates(cav, (V / st).T, order=1), -.4, .4)[:, None]; V = V + lo; u_ = (V - a) @ d
    t = A(tint) * (1 + worn * np.clip(-c, -.45, .30)) * np.where(np.abs(u_ - .026) < .0095, .55, 1.)[:, None] * np.where(u_ > .108, 1.35, 1.)[:, None]
    n = np.abs(N); ax = n.argmax(1); uv = np.where((ax == 0)[:, None], V[:, [2, 1]], np.where((ax == 1)[:, None], V[:, [0, 2]], V[:, [0, 1]]))
    k.add(V, F, uv, 'wax', np.clip(t, 0, 1), flip=None, crease=70., gloss=.30)
    k.ball(a + d * .026 + [0, .036, .010], (.010, .006, .010), 'metal', 2, BRASS)
    if sleeve is False: return a, b, d
    if sleeve is True: k.tube([a + d * .085, a + d * .16, b], [.046, .050, .056], 'linen', 16, n=14, tint=(.50, .455, .39), rough=.05)
    else:                                                                       # full cloth, pushed up in folds
        L = np.linalg.norm(b - a); q = np.linspace(.080, L, 46); g_ = np.linspace(0, 6.283, 33)[:-1]; f_ = .047 + .022 * (q - .08) / L; w_ = np.sin(q[:, None] * 118 + 1.5 * np.sin(g_ + 1) + .9 * np.sin(2 * g_ + q[:, None] * 20)); rr = f_[:, None] + (.0050 * w_ + .0028 * np.sin(q[:, None] * 47 + 3 * np.sin(g_))) * np.exp(-((q[:, None] - .17) / .16) ** 2)
        k.sweep(a + d * q[:, None], np.stack([rr * np.cos(g_), rr * np.sin(g_)], -1), 'linen', (0, 1, 0), tint=sleeve, crease=80., flip=None)


def maul(k, l=1.0, s=1., tint=BLUED, fit=BRASS):
    haft(k, l, .021, wrap=OX); x = l - .19
    k.block((x, 0, 0), (.13 * s, .25 * s, .13 * s), 'metal', tint=tint, along=1, r=.022, cross=3, step=.05, gloss=1.2)
    for sg in (-1, 1):
        k.block((x, sg * .125 * s, 0), (.155 * s, .036 * s, .155 * s), 'metal', tint=fit, along=1, r=.010, cross=3, step=.05)
        with k.at((x, 0, sg * .068 * s), yaw=0 if sg > 0 else 180): k.ball((0, 0, 0), (.032 * s, .032 * s, .012 * s), 'glaze', 2, hexc('ff8a3c'), emit=.55, gloss=1.5)
    k.ball((l - .10, 0, 0), .026, 'metal', 2, fit)


def mace(k, l=.70, tint=STEEL):
    haft(k, l, .015, wrap=A(.2, .2, .24)); x = l - .18
    k.ball((x, 0, 0), (.055, .038, .038), 'metal', 2, tint * .8)
    for i in range(7): a = i * 2 * np.pi / 7; d = A(0, np.cos(a), np.sin(a)); k.sweep([A(x - .06, 0, 0) + d * .030, A(x - .01, 0, 0) + d * .075, A(x + .06, 0, 0) + d * .030], A([(-.004, -.012), (.004, -.012), (.003, .014), (-.003, .014)]), 'metal', d, tint)
    k.ball((x + .075, 0, 0), .014, 'metal', 1, BRASS)


def tongs(k, l=.55, tint=SOOT, spread=.035, jaw=0):
    for s in (-1, 1): k.tube([(-l * .62, s * spread * 1.5, 0), (-l * .3, s * spread * 1.15, 0), (0, s * .004, .004 * s), (l * .10, -s * .024, .004 * s), (l * .20, -s * (.028 if jaw else .012), 0), (l * .30, -s * .006, 0)], [.006, .0065, .010, .008, .007, .006], 'metal', 8, n=22, tint=tint, tips=True, flat=.8)
    k.ball((0, 0, .008), (.013, .013, .008), 'metal', 1, tint * 1.5)


def horseshoe(k, r=.062, tint=SOOT):
    a = np.linspace(np.radians(128), np.radians(412), 22); k.sweep(np.c_[np.cos(a) * r * .92, -np.sin(a) * r * 1.12, a * 0], A([(-.013, -.005), (.013, -.005), (.013, .004), (.009, .005), (-.009, .005), (-.013, .004)]), 'metal', (0, 0, 1), tint, crease=35.)


def ingot(k, p, tint, yaw=0., s=1.):
    with k.at(p, yaw=yaw, scale=s):
        o = A([(-.10, -.032, 0), (.10, -.032, 0), (.10, .032, 0), (-.10, .032, 0)]); V = []
        for y, g in ((0, .96), (.005, 1.), (.034, .82), (.039, .74)): V.append(np.c_[o[:, 0] * (g + (1 - g) * .55), np.full(4, y), o[:, 1] * g])
        V = np.vstack(V + [[[0, .0385, 0]], [[0, 0, 0]]]); F = [[r * 4 + i, r * 4 + (i + 1) % 4, r * 4 + 4 + i] for r in range(3) for i in range(4)] + [[r * 4 + (i + 1) % 4, r * 4 + 4 + (i + 1) % 4, r * 4 + 4 + i] for r in range(3) for i in range(4)] + [[12 + i, 12 + (i + 1) % 4, 16] for i in range(4)] + [[(i + 1) % 4, i, 17] for i in range(4)]
        k.add(V, F, (V[:, [0, 2]] + V[:, 1:2]) * .35, 'metal', tint, flip=None, crease=20., gloss=1.2)


def ingots(k, p, n, tint, yaw=0., s=1.):
    """A stack, criss-cross, three to a layer."""
    with k.at(p, yaw=yaw, scale=s):
        for i in range(n): r, c = divmod(i, 3); ingot(k, ((c - 1) * .072, r * .043, k.u(-.006, .006)) if r % 2 else (k.u(-.006, .006), r * .043, (c - 1) * .072), tint * k.u(.88, 1.1), 90 * (r % 2) + k.u(-4, 4))


def chain(k, a, b, r=.016, wire=.0042, tint=SOOT, slack=0.):
    a, b = A(a), A(b); L = np.linalg.norm(b - a); n = max(2, int(L / (r * 2.6))); t = np.linspace(0, 1, n + 1); C = a + (b - a) * t[:, None] - A(0, 1, 0) * (4 * slack * t * (1 - t))[:, None]
    for i in range(n):
        m = (C[i] + C[i + 1]) / 2; d = unit(C[i + 1] - C[i]); s = unit(np.cross(d, (.3, .1, 1) if i % 2 else (1, .1, .2))); th = np.linspace(0, 2 * np.pi, 9)
        k.tube([m + d * np.cos(q) * r * 1.65 + s * np.sin(q) * r * .85 for q in th], wire, 'metal', 5, n=11, tint=tint, caps=False, flip=None)


def strap(k, pts, w=.045, t=.006, tint=BLACK, rivets=0, up=(0, 0, 1)):
    """An iron band along pts, lying with its face toward `up`, with rivets."""
    k.sweep(A(pts), A([(-w / 2, 0), (w / 2, 0), (w / 2, t * .7), (w / 2 - t, t), (-w / 2 + t, t), (-w / 2, t * .7)]), 'metal', up, tint, crease=40.)
    if rivets:
        P = A(pts); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        for q in np.linspace(.04, .96, rivets): c = A([np.interp(q * L[-1], L, P[:, j]) for j in range(3)]); k.ball(c + unit(A(up)) * t, .0085, 'metal', 1, A(tint) * 1.7)


def cask(k, p, r=.24, h=.72, tint=OAK, open_=True, bands=4):
    with k.at(p, yaw=k.u(0, 360)):
        n = 15
        for i in range(n):
            a = (i + .5) * 2 * np.pi / n; w = 2 * np.pi * r / n; d = A(np.cos(a), 0, np.sin(a)); s = A(-d[2], 0, d[0]); y = np.linspace(0, h, 8); q = r * (.84 + .16 * np.sin(np.pi * y / h)); g = (q / r) * w * .5; tn = tint * k.u(.85, 1.12)
            C = d * q[:, None] + A(0, 1, 0) * y[:, None]; S = np.stack([A([(-u, -.011), (u, -.011), (u, .008), (u * .8, .011), (-u * .8, .011), (-u, .008)]) for u in g]); k.sweep(C, S, 'wood', d, tn, crease=40., uv=None)
        for y in np.linspace(.09, .91, bands) * h: q = r * (.84 + .16 * np.sin(np.pi * y / h)) + .012; k.lathe([(q, y - .017), (q + .004, y - .015), (q + .004, y + .015), (q, y + .017), (q - .012, y + .016), (q - .012, y - .016), (q, y - .017)], 'metal', 24, SOOT, flip=None)
        k.lathe([(0, h * (.93 if not open_ else .10)), (r * .87, h * (.93 if not open_ else .10))], 'walnut', 18, tint * .6, flip=False)


def coals(k, c, rx, rz, h, n, glow, r=(.022, .048), tint=A(.10, .09, .09)):
    """A heap of burning coal: lumps under a crust of ash, alight in their cracks and white where the air gets in.
    glow(u): how hot a piece at u (0 middle, 1 rim) is."""
    ash = A(.27, .25, .24); n = int(n * .62)
    for i in range(n):
        a, u = k.u(0, 6.283), np.sqrt(k.u(0, 1)); big = i % 3 == 0; q = k.u(*r) * (1.45 if big else .95); y = h * (1 - u ** 2) + k.u(-.012, .012); heat = float(np.clip(glow(u) * k.u(.55, 1.15), 0, 1))
        P, F = ico(2 if big else 1); sd = k.seed(); g = np.random.default_rng(sd)
        for _ in range(9): d = unit(g.normal(size=3)); P = P - d * (np.maximum(P @ d - g.uniform(.66, .92), 0))[:, None] * .9
        P = P * (1 + .16 * noise3(P + sd % 31, sd, 2.4))[:, None]; m = noise3(P * 1. + sd % 17, sd + 1, 2.2 if big else 1.6); top = np.clip(P[:, 1] * .9 + .25 + .5 * m, 0, 1)
        crack = np.clip(np.exp(-(m / .30) ** 2) * 1.1 + np.clip(-P[:, 1] * 1.2, 0, 1) * .8, 0, 1.2); e = np.clip(heat * (.10 + 1.05 * crack) * (1 - .55 * top * (1 - heat)), 0, 1)
        t = lerp(np.broadcast_to(tint, (len(P), 3)), ash, np.clip(top * (.25 + .6 * heat), 0, .75)[:, None]); t = lerp(t, A(.80, .24, .06), np.clip(e * 1.3, 0, 1)[:, None])
        k.add(P * A(q * k.u(.8, 1.3), q * k.u(.55, .85), q * k.u(.7, 1.15)) + A(c) + [np.cos(a) * rx * u, y, np.sin(a) * rz * u], F, P[:, [0, 2]] * q, 'cutstone', np.clip(t, 0, 1), flip=None, crease=28., emit=e, gloss=.4, sway=k.u(.2, 1.) if heat > .05 else 0.)
    ang = np.linspace(0, 6.283, 41)[:-1]                                         # the bed of ash they lie in
    V = np.vstack([[[0, h * .45, 0]]] + [np.c_[np.cos(ang) * rx * s, np.full(40, h * .45 * (1 - s) - .004), np.sin(ang) * rz * s] for s in (.5, 1.0, 1.25)]) + A(c); V[1:] += noise3(V[1:], 5, 9.)[:, None] * [0, .010, 0]
    F = [[0, 1 + (i + 1) % 40, 1 + i] for i in range(40)] + [f for b in (0, 1) for i in range(40) for f in ([1 + b * 40 + i, 1 + b * 40 + (i + 1) % 40, 41 + b * 40 + i], [1 + b * 40 + (i + 1) % 40, 41 + b * 40 + (i + 1) % 40, 41 + b * 40 + i])]
    k.add(V, F, V[:, [0, 2]], 'cutstone', A(.30, .27, .26), flip=False, crease=80., gloss=.3)


def ore(k, p, r, kind=0):
    k.ball(p, (r, r * .75, r * .9), 'stone', 2, (A(.34, .24, .19), A(.26, .30, .30), A(.30, .27, .24))[kind], lump=.2, cut=.5)
    for _ in range(4): d = unit(k.r.normal(size=3) + [0, .8, 0]); k.ball(A(p) + d * r * .78, r * k.u(.16, .30), 'metal', 1, (COPPER * 1.3, A(.45, .52, .60), BRASS * 1.3)[kind], cut=.4, gloss=1.5)


def age(k, soot=(), path=None, wall=.26):
    """Years on what stands still: stains in broad patches, dirt gathered along the floor, soot round every fire.
    soot: (place, reach, how much) each, rising; path: ((x, z), ...) trodden pale through the dirt."""
    old = {INDEX[m]: a for m, a in (('cutstone', 1.), ('plaster', .8), ('oldwood', .75))}
    for (cur, surf), parts in k.groups.items():
        if cur != 'main': continue
        for q in parts:
            if q.mat not in old: continue
            P = q.P; d = np.clip(noise3(P * [1., .55, 1.], 91, 1.5) * .9 + .25 * noise3(P, 92, 6.) - .05, 0, 1) * wall
            up = np.abs(q.N[:, 1]) < .6; d = d + np.where(up, .34 * np.exp(-np.maximum(P[:, 1], 0) / .22), 0) * (.7 + .5 * noise3(P, 93, 3.))
            if path is not None:      # the floor: dark where nobody walks
                low = (P[:, 1] < .10) & (q.N[:, 1] > .5)
                if low.any():
                    L = A(path); r = np.min([np.linalg.norm(P[:, [0, 2]] - a - np.clip(((P[:, [0, 2]] - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)[:, None] * (b - a), axis=1) for a, b in zip(L[:-1], L[1:])], 0)
                    d = np.where(low, d * .6 + .20 * np.clip((r - .45) / 1.1, 0, 1) - .10 * np.exp(-(r / .4) ** 2), d)
            for c, reach, much in soot:
                v = (P - A(c)) * [1, .55, 1]; v[:, 1] = np.where(P[:, 1] < c[1], v[:, 1] * 3, v[:, 1]); d = d + much * np.exp(-(np.linalg.norm(v, axis=1) / reach) ** 2) * (.85 + .35 * noise3(P, 94, 4.))
            d = np.clip(d * old[q.mat], -.12, .82)[:, None]; q.tint = np.clip(q.tint * (1 - d) * (1 - d * A(0, .05, .10)), 0, 1)
