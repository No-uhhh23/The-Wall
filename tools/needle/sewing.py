"""What tailors, harness makers and pack sewers make and work with. Every function takes the Kit first and
stands its thing on the origin, facing +Z, unless it says otherwise."""
import os, sys
sys.path[:0] = [os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), q) for q in ('emberforge', 'lily_house')]
from smithing import *

MADDER, WOAD, WELD, PLUMC, MOSS, OAT, RUST, TEALC, ROSEC, SLATE = A(.40, .10, .09), A(.10, .17, .32), A(.50, .36, .10), A(.25, .11, .24), A(.18, .27, .14), A(.52, .47, .37), A(.42, .20, .08), A(.10, .27, .28), A(.48, .24, .24), A(.21, .23, .27)
MADDER, WOAD, WELD, PLUMC, MOSS, OAT, RUST, TEALC, ROSEC, SLATE = [(c * .66 + c.mean() * .34) * .92 for c in (MADDER, WOAD, WELD, PLUMC, MOSS, OAT, RUST, TEALC, ROSEC, SLATE)]      # wool and plants, not paint
# the shelf of cloth goes round the dyer's wheel: madder to rose to weld to moss to teal to woad to plum
WHEEL = [A(.30, .06, .07), MADDER, A(.46, .16, .12), ROSEC, RUST, A(.50, .28, .10), WELD, A(.40, .36, .13), MOSS, A(.13, .28, .19), TEALC, A(.12, .25, .36), WOAD, A(.12, .12, .28), PLUMC, A(.36, .16, .30)]
WHEEL = [(c * .84 + c.mean() * .16) * 1.12 for c in WHEEL]
def dye(t): t = np.clip(t, 0, 1) * (len(WHEEL) - 1); i = int(min(t, len(WHEEL) - 2)); return lerp(WHEEL[i], WHEEL[i + 1], t - i)
TAN, PALEHIDE = A(.42, .27, .15), A(.52, .40, .27)


def loft(k, rows, mat, tint, m=30, n=0, folds=0, deep=None, phase=0., arc=None, **kw):
    """A body through rows of (y, half width, half depth[, z]): torsos, skirts, sacks. deep(t) 0..1: how deep `folds` pleats run there."""
    Rw = A([(tuple(r) + (0,))[:4] for r in rows]); n = n or len(rows) * 4; t = np.linspace(0, len(rows) - 1, n); S = spline(Rw, n) if len(rows) > 2 else np.stack([np.interp(t, range(len(rows)), Rw[:, j]) for j in range(4)], 1)
    a = np.linspace(0, 2 * np.pi, m + 1) if arc is None else np.linspace(arc[0], arc[1], m + 1); q = np.linspace(0, 1, n)[:, None]
    f = 1 + (0 if deep is None else deep(q) * (np.cos(a * folds + phase + 1.2 * np.sin(a * 2 + q * 2.5)) + .35 * np.cos(a * folds * 2.3 + q * 3)))
    P = np.stack([S[:, 1:2] * np.sin(a) * f, S[:, :1] + 0 * a, S[:, 2:3] * np.cos(a) * f + S[:, 3:4]], -1); uv = np.stack(np.broadcast_arrays(a * S[:, 1:3].mean(), S[:, :1]), -1)
    T = tint(P.reshape(-1, 3)) if callable(tint) else tint; kw.setdefault('crease', 70.); V = P.reshape(-1, 3); F = quads(n, m + 1); w = F[len(F) // 2]; c = V[w].mean(0)
    k.add(V, F, uv.reshape(-1, 2), mat, T, flip=bool(np.cross(V[w[1]] - V[w[0]], V[w[2]] - V[w[0]]) @ (c - [0, c[1], S[:, 3].mean()]) < 0), **kw); return P


def bolt(k, l=.5, r=.08, tint=MADDER, mat='linen', tail=0.):
    """A roll of cloth along Z from the origin, its wound end toward +Z; tail lets that much hang from it."""
    a = np.linspace(0, 2 * np.pi, 15); rr = r * (1 + .03 * np.sin(a * 3 + l * 40)); V = np.stack([np.stack([rr * np.cos(a), rr * np.sin(a) , a * 0 + z], -1) for z in (0, l)]); k.add(V.reshape(-1, 3), quads(2, 15), np.stack(np.broadcast_arrays(a * r, A([[0], [l]])), -1).reshape(-1, 2), mat, tint, flip=None, crease=60.)
    R_ = A([1., .72, .70, .44, .42, .20]); E = np.stack([np.c_[rr * q * np.cos(a), rr * q * np.sin(a), a * 0 + l + z] for q, z in zip(R_, (0, .002, -.006, -.004, -.010, -.008))]); t = np.repeat(A(tint)[None] * A([.95, .8, .5, .85, .5, .8])[:, None], 15, 0); k.add(E.reshape(-1, 3), quads(6, 15), E.reshape(-1, 3)[:, :2], mat, t, flip=None, crease=30.)
    k.tube([(0, 0, l - .02), (0, 0, l + .012)], r * .21, 'oldwood', 8, n=2, tint=OAK * .8)
    if tail: s = np.linspace(0, 1, 7)[:, None]; x = np.linspace(.01, l - .01, 6)[None]; k.sheet(np.dstack([r + .004 + .012 * np.sin(s * 5 + x * 9) * s, -s * tail + 0 * x, x + 0 * s]), mat, tint=A(tint) * 1.05, thick=.004)


def reel(k, l=.075, r=.030, tint=MADDER, out=True):
    """Thread on its reel along Z from the origin."""
    m = 9; a = np.linspace(0, 2 * np.pi, m); wood, th = OAK * .9, A(tint)
    for mat, t, prof in (('oldwood', wood, [(0, 0), (r * 1.12, 0), (r * 1.12, .008), (r * .5, .010)]), ('linen', th, [(r * .5, .010), (r * .95, .013), (r * 1.02, l * .5), (r * .95, l - .013), (r * .5, l - .010)]), ('oldwood', wood, [(r * .5, l - .010), (r * 1.12, l - .008), (r * 1.12, l), (0, l)])):
        P = np.stack([np.c_[q * np.cos(a), q * np.sin(a), a * 0 + z] for q, z in prof]); V = P.reshape(-1, 3); F = quads(len(prof), m); k.add(V, F, np.stack(np.broadcast_arrays(a * r, A(prof)[:, 1:]), -1).reshape(-1, 2) + A(prof)[:, :1].repeat(m, 1).reshape(-1, 1), mat, t, flip=None, crease=40.)


def reel_at(k, p, d, **kw):
    """The same with its axis along d."""
    d = unit(A(d)); yaw = np.degrees(np.arctan2(d[0], d[2]))
    with k.at(p, yaw=yaw), k.at((0, 0, 0), pitch=-np.degrees(np.arcsin(d[1]))): reel(k, **kw)


def folded(k, p, w=.30, d=.24, n=3, tints=(OAT,), h=.045, yaw=0.):
    """A pile of folded cloth or clothes."""
    with k.at(p, yaw=yaw):
        for i in range(n):
            with k.at((k.u(-.01, .01), i * h * .93, k.u(-.01, .01)), yaw=k.u(-4, 4)): k.cushion(w * k.u(.93, 1.), d * k.u(.93, 1.), h, 'linen', A(tints[i % len(tints)]) * k.u(.9, 1.1), n=6, puff=.16)


def form(k, h=1.40, cover=OAT, stand=True, post=1.0):
    """A dressmaker's figure: the padded torso, a turned knob for a head, an iron or wooden foot. Its shoulders are at h."""
    b = h - .52
    if stand:
        for i in range(3): a = i * 2.094 + .5; k.tube([(0, .20, 0), (np.sin(a) * .13, .10, np.cos(a) * .13), (np.sin(a) * .23, .018, np.cos(a) * .23)], [.018, .016, .013], 'oldwood', 8, n=8, tint=OAK * .6)
        k.lathe([(.022, .14), (.030, .22), (.018, .30), (.020, b * .8), (.030, b - .04), (.020, b + .02)], 'oldwood', 10, OAK * .6)
    torso = [(b, .135, .10), (b + .06, .165, .125), (b + .16, .130, .105), (b + .22, .122, .098), (b + .34, .155, .122, .01), (b + .44, .168, .108), (b + .50, .150, .082), (b + .545, .075, .060), (b + .60, .055, .052), (b + .625, .050, .048)]
    loft(k, torso, 'linen', cover, 26, 30); k.lathe([(0, h + .10), (.052, h + .10), (.054, h + .115), (.030, h + .125), (.018, h + .14), (.030, h + .165), (.022, h + .195), (0, h + .20)], 'oldwood', 12, OAK * .7, flip=None)
    k.tube([(0, b + .0, .101), (0, b + .06, .127), (0, b + .20, .101), (0, b + .34, .134), (0, b + .44, .11), (0, b + .54, .062)], .0022, 'linen', 4, n=14, tint=A(cover) * .5); return torso


def gown(k, h=1.40, tint=WOAD, trim=BRASS, under=OAT, sleeve=True, hem=.03, seed=0):
    """A long dress on the figure: bodice laced over a shift, wide pleated skirt, a girdle, sleeves with turned cuffs."""
    b = h - .52; g = np.random.default_rng(seed)
    loft(k, [(b + .185, .134, .112), (b + .26, .142, .118), (b + .35, .170, .136, .008), (b + .44, .184, .121), (b + .495, .166, .094), (b + .515, .140, .080)], 'damask', tint, 30, 22); w = b + .20
    band = lambda P: np.where((P[:, 1:2] < hem + .10) & (P[:, 1:2] > hem + .02), A(trim) * .8, np.where(P[:, 1:2] < hem + .021, A(tint) * .7, A(tint)))
    loft(k, [(w, .136, .114), (w - .08, .190, .165), (w - .30, .255, .235), (w - .60, .32, .30), (hem + .12, .385, .365), (hem + .06, .395, .375), (hem, .40, .38)], 'damask', band, 96, 26, folds=11, deep=lambda q: .02 + .085 * np.clip(q * 1.4, 0, 1), phase=seed)
    k.tube([(np.sin(a) * .148, w + .012 - .03 * np.cos(a), np.cos(a) * .126) for a in np.linspace(0, 6.283, 33)], .012, 'metal', 7, n=33, tint=trim, caps=False, flat=.5, flip=None); k.tube([(.02, w - .02, .135), (.03, w - .16, .185), (.035, w - .34, .25), (.05, w - .52, .30)], .008, 'metal', 6, n=14, tint=trim)
    V = A([(-.052, b + .505), (.052, b + .505), (.030, b + .30), (.0, b + .20), (-.030, b + .30)]); z = lambda y: np.interp(y, [b + .20, b + .30, b + .40, b + .505], [.118, .136, .138, .100]) + .003
    s = np.linspace(0, 1, 9); L, R_ = [np.stack([sg * np.interp(s, [0, .33, 1], [.004, .030, .052]), b + .20 + s * .305, z(b + .20 + s * .305)], 1) for sg in (-1, 1)]; q = np.linspace(0, 1, 5)[None, :, None]; k.sheet(L[:, None] * (1 - q) + R_[:, None] * q, 'linen', tint=under)
    for i in range(1, 8): k.tube([L[i] + [0, 0, .004], (L[i] + R_[i]) / 2 + [0, .012, .008], R_[min(i + 1, 8)] + [0, 0, .004]], .0022, 'linen', 4, n=6, tint=trim)
    for e in (L, R_): k.tube(e + [0, 0, .002], .006, 'metal', 6, n=12, tint=trim)
    if sleeve:
        for sg in (-1, 1): k.tube([(sg * .150, b + .47, 0), (sg * .205, b + .40, .01), (sg * .235, b + .22, .02), (sg * .240, b + .02, .05), (sg * .235, b - .12, .07)], [.050, .058, .050, .058, .082], 'damask', 14, n=20, tint=tint, rough=.03); k.tube([(sg * .236, b - .10, .067), (sg * .235, b - .135, .073)], [.082, .089], 'metal', 14, n=3, tint=trim, caps=False)


def cloak(k, h=1.40, tint=MOSS, lining=RUST, fur=True, hem=.10):
    """A travelling cloak over the figure's shoulders, open in front, a clasp at the neck."""
    b = h - .52
    for r, t, e in ((1., tint, 0.), (.972, lining, .0)): loft(k, [(b + .53, .080, .070), (b + .47, .185, .115), (b + .36, .215, .165), (b + .10, .245, .21), (b - .30, .285, .25), (hem, .33, .29)], 'fleece' if False else 'linen', t if r == 1. else A(t) * .8, 60, 22, folds=9, deep=lambda q: .015 + .06 * np.clip(q * 1.3, 0, 1), arc=(.42, 2 * np.pi - .42)) if r == 1. else loft(k, [(b + .53, .077, .067), (b + .47, .180, .111), (b + .36, .209, .160), (b + .10, .239, .204), (b - .30, .278, .243), (hem + .002, .322, .283)], 'linen', A(t) * .8, 60, 22, folds=9, deep=lambda q: .015 + .06 * np.clip(q * 1.3, 0, 1), arc=(2 * np.pi - .42, .42))
    if fur: [k.ball((np.sin(a) * .118, b + .515 + .02 * np.cos(a) * -1, np.cos(a) * .092), (.050, .036, .046), 'fleece', 2, A(.36, .28, .20) * k.u(.85, 1.1), lump=.25) for a in np.linspace(.35, 5.93, 13)]
    k.lathe([(0, 0), (.026, 0), (.030, .006), (.022, .012), (.010, .014), (0, .014)], 'metal', 14, BRASS, flip=None) if False else k.ball((0, b + .49, .125), (.026, .026, .010), 'metal', 2, BRASS); k.tube([(-.09, b + .50, .095), (0, b + .487, .122), (.09, b + .50, .095)], .006, 'metal', 6, n=9, tint=BRASS)


def around(rx, rz, y0, tilt=0., a0=0., a1=6.283, z=0., n=30, grow=1.03):
    a = np.linspace(a0, a1, n); return np.stack([np.sin(a) * rx * grow, y0 + tilt * np.sin(a), np.cos(a) * rz * grow + z], 1)


def belt(k, pts, w=.045, t=.007, tint=TAN, stitched=True, holes=0, buckle=None, mat='leather', out=None):
    """A leather strap along pts with its face outward (away from the axis x=z=0, or toward `out`), sewn along both edges."""
    P = A(pts); C = P.mean(0) if out is None else None; T = unit(np.gradient(P, axis=0)); N = np.broadcast_to(A(out), P.shape) if out is not None else unit(P * [1, 0, 1] - 0 * C); N = unit(N - T * (N * T).sum(1)[:, None]); B = np.cross(N, T); sec = A([(-w / 2, 0), (w / 2, 0), (w / 2, t * .7), (w / 2 - .004, t), (-w / 2 + .004, t), (-w / 2, t * .7)]); n = len(P); m = 6
    V = P[:, None] + B[:, None] * sec[None, :, :1] + N[:, None] * sec[None, :, 1:]; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; F = []
    for i in range(n - 1):
        for j in range(m): a_, b_, c_, d_ = i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j; F += [[a_, b_, c_], [a_, c_, d_]]
    F += [[0, j, j + 1] for j in range(1, m - 1)] + [[(n - 1) * m, (n - 1) * m + j + 1, (n - 1) * m + j] for j in range(1, m - 1)]
    k.add(V.reshape(-1, 3), A(F).astype(int), np.stack(np.broadcast_arrays(L[:, None], sec[None, :, 0]), -1).reshape(-1, 2), mat, tint, flip=None, crease=40.)
    if stitched:
        for e in (-1, 1):
            for q in np.arange(.012, L[-1] - .01, .030): c, d, u, o = [A([np.interp(q, L, X[:, j]) for j in range(3)]) for X in (P, T, B, N)]; k.tube([c + u * e * (w / 2 - .007) + o * (t + .0005) - d * .0075, c + u * e * (w / 2 - .007) + o * (t + .0025), c + u * e * (w / 2 - .007) + o * (t + .0005) + d * .0075], .0017, 'linen', 4, n=4, tint=OAT * 1.05)
    if buckle is not None:
        q = buckle * L[-1]; c, d, u, o = [A([np.interp(q, L, X[:, j]) for j in range(3)]) for X in (P, T, B, N)]; r = w * .72; k.tube([c + o * (t + .004) + d * x * r * .8 + u * y * r for x, y in ((-1, -.8), (-.8, -1), (.8, -1), (1, -.8), (1, .8), (.8, 1), (-.8, 1), (-1, .8), (-1, -.8))], .0052, 'metal', 6, n=30, tint=BRASS, caps=False, flip=None); k.tube([c + o * (t + .005) - d * r * .8, c + o * (t + .009) + d * r * .85], .0036, 'metal', 6, n=4, tint=BRASS)


def harness(k, h=1.40, tint=TAN):
    """Gideon's best: crossed straps, a broad belt with loops and sheaths, buckles, on the padded figure."""
    b = h - .52; X = [(b + .10, .150, .118), (b + .20, .128, .104), (b + .34, .160, .128), (b + .44, .174, .114), (b + .515, .146, .078)]
    belt(k, around(.150, .121, b + .105, 0), .085, .009, tint * .75, buckle=None); belt(k, around(.158, .129, b + .105, 0), .040, .007, tint * 1.05, buckle=.02)
    for sg in (-1, 1):
        s = np.linspace(0, 1, 18); y = b + .13 + s * .40; rx = np.interp(y, [q[0] for q in X], [q[1] for q in X]); rz = np.interp(y, [q[0] for q in X], [q[2] for q in X]); a = lerp(sg * .75, -sg * .72, s) ; belt(k, np.stack([np.sin(a) * rx * 1.05, y, np.cos(a) * rz * 1.07 + .006 * (1 + sg)], 1), .046, .007, tint, buckle=.30 if sg > 0 else None)
        a = np.pi + lerp(-sg * .75, sg * .55, s); belt(k, np.stack([np.sin(a) * rx * 1.05, y, np.cos(a) * rz * 1.07 - .006 * (1 + sg)], 1), .046, .007, tint, stitched=False)
        belt(k, np.stack([np.interp(np.linspace(0, 1, 9), [0, .5, 1], [sg * .105, sg * .118, sg * .110]), b + .515 + .028 * np.sin(np.linspace(0, np.pi, 9)), np.linspace(.085, -.085, 9)], 1), .046, .007, tint, stitched=False, out=(0, 1, 0))
    k.tube(around(.10, .10, 0, n=2)[:1].repeat(2, 0), .001, 'metal', 3, n=2) if False else k.tube([(np.cos(t) * .036, b + .335 + np.sin(t) * .036, .152) for t in np.linspace(0, 6.283, 21)], .006, 'metal', 7, n=21, tint=BRASS, caps=False, flip=None)
    for i, a in enumerate((-1.15, -.62, .75, 1.25)):                            # sheaths and pouches on the belt
        with k.at((np.sin(a) * .172, b + .10, np.cos(a) * .142), yaw=np.degrees(a)):
            if i % 2: k.block((0, -.06, .022), (.085, .11, .045), 'leather', tint=tint * .9, r=.012, cross=3); k.block((0, -.025, .047), (.092, .055, .010), 'leather', tint=tint * .75, r=.005); k.ball((0, -.048, .055), .007, 'metal', 1, BRASS)
            else: k.board((0, .03, .012), (0, -.22, .012), .050, .018, 'leather', up=(0, 0, 1), taper=.45, tint=tint * .8, r=.007, wear=0); k.tube([(0, .03, .012), (0, .11, .012)], [.012, .015], 'oldwood', 8, n=4, tint=OAK * .5); k.ball((0, .118, .012), .016, 'metal', 1, STEEL)


def pack(k, s=1., tint=TAN, cloth=MOSS, roll=MADDER, open_=False):
    """One of Bram's: a deep sack of waxed cloth, a leather lid and pockets, straps with buckles, a blanket rolled on top. Its back against z 0."""
    with k.at(scale=s):
        loft(k, [(0, .10, .055, .12), (.02, .165, .105, .12), (.14, .190, .130, .125), (.30, .182, .122, .12), (.42, .150, .095, .115), (.47, .10, .06, .11)], 'linen', lambda P: A(cloth) * (1 + .15 * noise3(P, 7, 9.))[:, None], 34, 22, folds=7, deep=lambda q: .035 * np.sin(q * 3.1))
        u, v = np.meshgrid(np.linspace(-1, 1, 15), np.linspace(0, 1, 13)); a = v * 1.9; k.sheet(np.dstack([u * (.185 - .02 * v), .455 + .055 * np.sin(np.clip(a, 0, 1.57)) * (1 - .25 * u * u) - np.clip(a - 1.2, 0, 9) * .27, .02 + np.sin(np.clip(a, 0, 1.45)) * .245 + .012 * np.cos(u * 1.4) - .02 * u * u]), 'leather', tint=tint, thick=.010)
        for x in (-.085, .085): belt(k, [(x, .47, .262), (x, .36, .270), (x, .26, .268), (x, .16, .266)], .030, .006, A(tint) * .7, buckle=.55, stitched=False, out=(0, 0, 1))
        for sg in (-1, 1): k.block((sg * .185, .13, .125), (.075, .17, .14), 'leather', tint=A(tint) * .9, r=.022, cross=3); k.block((sg * .195, .205, .125), (.082, .05, .15), 'leather', tint=A(tint) * .75, r=.012); k.ball((sg * .238, .185, .125), .008, 'metal', 1, BRASS)
        k.block((0, .10, .255), (.19, .13, .055), 'leather', tint=A(tint) * .95, r=.016, cross=3); k.block((0, .155, .262), (.20, .05, .060), 'leather', tint=A(tint) * .75, r=.010); k.ball((0, .135, .295), .008, 'metal', 1, BRASS)
        with k.at((-.23, .575, .12), yaw=90): bolt(k, .46, .062, roll, 'fleece' if False else 'quilt')
        for x in (-.12, .12): k.tube([(x, .575 + np.sin(t) * .068, .12 + np.cos(t) * .068) for t in np.linspace(0, 6.283, 17)], .008, 'leather', 6, n=17, tint=A(tint) * .65, caps=False, flat=.6, flip=None)
        k.tube([(0, .49, .02), (-.02, .56, -.0), (.02, .56, -.0), (0, .49, .02)], .007, 'leather', 6, n=10, tint=A(tint) * .7)


def boot(k, tint=TAN, h=.34, side=1):
    """One boot, toe toward +Z."""
    s = side; loft(k, [(.03, .043, .055, 0), (.10, .044, .054, .002), (.20, .050, .056, -.004), (h - .05, .056, .062, -.006), (h, .060, .066, -.004)], 'leather', tint, 11, 6); k.tube([(0, .060, -.032), (s * .002, .062, .03), (s * .006, .052, .09), (s * .008, .040, .145), (s * .006, .034, .180)], [.047, .050, .044, .041, .026], 'leather', 10, n=8, tint=tint)
    k.board((0, .010, -.062), (s * .008, .010, .205), .088, .018, 'leather', tint=BLACK * 1.2, r=.006, wear=0, step=.3, cross=1); k.block((0, .012, -.032), (.075, .036, .06), 'leather', tint=BLACK * 1.2, r=.006); k.tube(around(.062, .067, h - .015, n=11, grow=1.), .011, 'fleece', 5, n=11, tint=A(.48, .42, .33), caps=False, flip=None)
    for y in (.13, .22): k.tube(around(.052, .060, y, n=11, grow=1.02), .006, 'leather', 4, n=11, tint=A(tint) * .6, caps=False, flat=.5, flip=None)


def hat(k, tint=MOSS, feather=MADDER, r=.17, tall=.12, tip=0.):
    """A felt hat with a ribbon and a feather."""
    k.lathe([(0, tall), (r * .34, tall * .99), (r * .47, tall * .86), (r * .54, .03), (r * .62, .010), (r * .85, .006), (r, .018), (r * .995, .026), (r * .85, .013), (r * .60, .018)], 'fleece', 24, tint, squash=None, flip=None, wob=.03); k.lathe([(r * .555, .022), (r * .565, .030), (r * .535, .052), (r * .52, .052)], 'damask', 24, A(tint) * .4, flip=None)
    if feather is not None: q = np.linspace(0, 1, 9); C = np.stack([r * .52 + .02 * q, .04 + .16 * q - .05 * q * q, .02 - .20 * q], 1); w = .030 * np.sin(np.pi * np.clip(q * .9 + .08, 0, 1)); k.sheet(np.stack([C + np.outer(w * s_, A(.25, .35, .3)) for s_ in (-1, 0, 1)], 1), 'parchment', tint=feather); k.tube(C, .0022, 'parchment', 4, n=9, tint=OAT)


def shears(k, l=.30, gape=14):
    """Tailor's shears lying in XZ, points toward +X."""
    for s in (-1, 1):
        with k.at((0, .008 + .004 * s, 0), yaw=s * gape / 2):
            k.board((-.02, 0, 0), (l * .62, 0, s * .002), .026, .005, 'metal', tint=STEEL * 1.05, taper=.18, r=.001, wear=0); k.tube([(0, 0, 0), (-l * .10, 0, -s * .012)], [.010, .008], 'metal', 8, n=4, tint=SOOT * 1.6)
            k.tube([(-l * .24 + np.cos(t) * l * .135, 0, -s * .034 + np.sin(t) * l * (.085 if s > 0 else .072)) for t in np.linspace(0, 6.283, 21)], .0068, 'metal', 7, n=21, tint=SOOT * 1.6, caps=False, flip=None)
    k.ball((0, .017, 0), (.008, .004, .008), 'metal', 1, BRASS)


def pincushion(k, p, r=.045, tint=MADDER):
    with k.at(p):
        k.lathe([(0, 0), (r * .7, 0), (r, r * .5), (r * .85, r * 1.1), (r * .3, r * 1.35), (0, r * 1.25)], 'damask', 16, tint, spiral=0., wob=.05, flip=None); g = k.r
        for i in range(12): a, q = g.uniform(0, 6.283), g.uniform(.1, .8); d = unit(A(np.cos(a) * q, 1, np.sin(a) * q)); c = A(np.cos(a) * q * r * .8, r * 1.0, np.sin(a) * q * r * .8); k.tube([c, c + d * .028], .0009, 'metal', 4, n=2, tint=STEEL * 1.2); k.ball(c + d * .029, .0036, 'glaze', 1, dye(g.random()) * 1.4)


def tape(k, pts, w=.018):
    """A marked linen tape lying along pts (a line on a table)."""
    P = spline(A(pts), 40); t = unit(np.gradient(P, axis=0)); s = np.cross(t, (0, 1, 0)); k.sheet(np.stack([P - s * w / 2, P + s * w / 2], 1), 'parchment', tint=WELD * 1.05); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    for i, q in enumerate(np.arange(.02, L[-1], .025)): c, d = [A([np.interp(q, L, X[:, j]) for j in range(3)]) for X in (P, s)]; k.tube([c + d * w * .5 + [0, .0012, 0], c + d * w * (-.35 if i % 4 == 0 else .1) + [0, .0012, 0]], .0010, 'linen', 4, n=2, tint=INK * .5)


def flatiron(k, p, yaw=0.):
    with k.at(p, yaw=yaw): k.board((-.07, .022, 0), (.08, .022, 0), .085, .042, 'metal', tint=SOOT * 1.1, taper=.25, r=.006, wear=.5); k.tube([(-.055, .04, 0), (-.05, .095, 0), (0, .108, 0), (.045, .09, 0), (.05, .04, 0)], [.006, .007, .012, .007, .006], 'metal', 8, n=20, tint=SOOT * 1.5); k.tube([(-.032, .106, 0), (.030, .106, 0)], .0155, 'oldwood', 9, n=3, tint=OAK * .6)


def button(k, p, r=.012, tint=BRASS, mat='glaze', up=(0, 1, 0)):
    k.ball(p, (r, r * .32, r) if up[1] else (r, r, r * .32), mat, 1, tint)


def shade(k, p, r=.24, h=.24, tint=ROSEC, power=16, chain_to=None):
    """A lamp under a pleated cloth shade, hanging at p (the shade's middle)."""
    with k.at(p):
        loft(k, [(h / 2, r * .42, r * .42), (h * .2, r * .66, r * .66), (-h * .3, r * .95, r * .95), (-h / 2, r, r)], 'linen', A(tint) * 1.25, 48, 10, folds=16, deep=lambda q: .022 + 0 * q, emit=.17); loft(k, [(-h / 2, r * .985, r * .985), (h / 2, r * .40, r * .40)], 'linen', A(tint) * 1.6, 48, 2, arc=(6.283, 0), emit=.26)
        for y, q in ((h / 2, .42), (-h / 2, 1.)): k.tube(around(r * q, r * q, y, n=33, grow=1.01), .007, 'metal', 6, n=33, tint=BRASS, caps=False, flip=None)
        for i in range(24): a = i / 24 * 6.283; k.ball((np.sin(a) * r, -h / 2 - .022, np.cos(a) * r), (.007, .015, .007), 'linen', 1, WELD)
        for a in (0, 2.094, 4.189): k.tube([(np.sin(a) * r * .42, h / 2, np.cos(a) * r * .42), (0, h / 2 + .06, 0)], .004, 'metal', 5, n=3, tint=BRASS)
        candle(k, (0, -.10, 0), .09, .020, True); k.lathe([(0, -.115), (.055, -.112), (.062, -.10), (.05, -.10), (0, -.103)], 'metal', 12, BRASS, flip=None); [k.tube([(np.sin(a) * .05, -.108, np.cos(a) * .05), (np.sin(a) * r * .72, -h * .02, np.cos(a) * r * .72)], .003, 'metal', 4, n=2, tint=BRASS) for a in (1, 3.1, 5.2)]
        k.lamp((0, -h / 2 - .05, 0), (1., .70, .42), power, size=.12)
    if chain_to: k.tube([A(p) + [0, h / 2 + .06, 0], (p[0], chain_to, p[2])], .006, 'linen', 6, n=4, tint=OAT * .6)


def awl(k, l=.12):
    """A stitching awl: its point at the origin, the grip toward -X."""
    k.tube([(-l - .115, 0, 0), (-l - .105, 0, 0), (-l - .06, 0, 0), (-l - .015, 0, 0), (-l, 0, 0)], [.010, .0175, .0195, .0125, .010], 'oldwood', 12, n=16, tint=OAK * .55, tips=True); k.tube([(-l, 0, 0), (-l + .016, 0, 0)], .0095, 'metal', 10, n=3, tint=BRASS); k.tube([(-l + .01, 0, 0), (-.03, 0, 0), (0, 0, 0)], [.0032, .0028, .0005], 'metal', 8, n=8, tint=STEEL * 1.2, gloss=1.6)
