"""The bones of the house: walls that bulge and lean, floors, beams, windows, doors."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from props import *

HW, HD, T = 4.75, 4.0, .35          # the shop's outer half sizes, wall thickness
UW, UD = 5.2, 4.45                  # upstairs, which juts out
FLOOR, CEIL, UP, EAVE = .06, 3.76, 3.95, 6.85
WIN = (.95, 1.25), (.95, 1.15)      # window openings, shop and upstairs
GROUND_WINDOWS = [('front', -3.167), ('front', 3.167), ('back', -3.167), ('back', 3.167), ('right', 2.0), ('left', -2.0), ('left', 2.0)]
UPPER_WINDOWS = [('front', -3.467), ('front', 0), ('front', 3.467), ('back', -3.467), ('back', 0), ('back', 3.467), ('right', 2.225), ('left', -2.225), ('left', 2.225)]
GWY, UWY = 1.976, 5.458             # their middles
DW, DH = 1.9, 2.75


class Room:
    """The inside faces of four walls. side/u: which wall, how far along it (x or z)."""
    def __init__(s, hw, hd, seed, y0, y1, bulge=.022, cove=.14):
        s.hw, s.hd, s.seed, s.y0, s.y1, s.bulge, s.cove = hw, hd, seed, y0, y1, bulge, cove

    def pt(s, side, u, y, off=0.):
        u, y = np.broadcast_arrays(A(u), A(y)); o = np.zeros_like(u)
        P = {'front': (u, y, o + s.hd), 'back': (u, y, o - s.hd), 'left': (o - s.hw, y, u), 'right': (o + s.hw, y, u)}[side]; P = np.stack(P, -1)
        return P + s.inward(side) * (s.dis(P) + off)[..., None]

    def dis(s, P):
        d = .010 + s.bulge * (1 + noise3(P.reshape(-1, 3), s.seed, 1.3).reshape(P.shape[:-1])) + .35 * s.bulge * noise3(P.reshape(-1, 3), s.seed + 1, 5.).reshape(P.shape[:-1])
        if s.cove: q = np.clip((P[..., 1] - (s.y1 - s.cove * 1.6)) / (s.cove * 1.6), 0, 1); d = d + s.cove * (1 - np.sqrt(1 - q ** 2 * .98))
        return d

    def inward(s, side): return {'front': A(0, 0, -1), 'back': A(0, 0, 1), 'left': A(1, 0, 0), 'right': A(-1, 0, 0)}[side]
    def yaw(s, side): return {'front': 180, 'back': 0, 'left': 90, 'right': -90}[side]

    def wall(s, k, side, holes, mat, tint=NEUTRAL, step=.10, top=None, uvmat=None):
        """One wall with rectangular holes (u0, u1, y0, y1). tint may be a function of the points. top(u): height of the wall there."""
        W = s.hd if side in ('left', 'right') else s.hw; R = .10
        us = set(np.linspace(-W, W, int(2 * W / step) + 1).tolist()); ys = set(np.linspace(s.y0, s.y1, int((s.y1 - s.y0) / step) + 1).tolist())
        for h in holes: us |= {h[0], h[1]}; ys |= {h[2], h[3]}

        def tidy(v, keep):
            v = sorted(v); out = [v[0]]
            for q in v[1:]:
                if q - out[-1] > step * .35: out.append(q)
                elif q in keep and out[-1] not in keep: out[-1] = q
                elif q in keep: out.append(q)
            return A(out)
        us = tidy(us, {q for h in holes for q in h[:2]} | {-W, W}); ys = tidy(ys, {q for h in holes for q in h[2:]} | {s.y0, s.y1})
        U, Y = np.meshgrid(us, ys); YY = Y if top is None else s.y0 + (Y - s.y0) * ((top(U) - s.y0) / (s.y1 - s.y0) if True else 1)
        if top is not None: YY = np.where(Y <= max([h[3] for h in holes], default=s.y0) + 1e-6, Y, 0) + np.where(Y > max([h[3] for h in holes], default=s.y0) + 1e-6, 1, 0) * s._stretch(Y, U, max([h[3] for h in holes], default=s.y0), top)
        c = np.clip((np.abs(U) - (W - R)) / R, 0, 1); P = s.pt(side, U, YY, R * (1 - np.sqrt(1 - np.minimum(c, .999) ** 2)))      # rounded corners
        F = quads(len(ys), len(us)); cu, cy = (us[:-1] + us[1:]) / 2, (ys[:-1] + ys[1:]) / 2; keep = np.ones((len(cy), len(cu)), bool)
        for h in holes: keep &= ~((cy[:, None] > h[2]) & (cy[:, None] < h[3]) & (cu[None] > h[0]) & (cu[None] < h[1]))
        F = F[np.repeat(keep.ravel(), 2)]; V = P.reshape(-1, 3); a, b, c3 = V[F[0]]; fl = np.cross(b - a, c3 - a) @ s.inward(side) < 0
        return k.add(V, F, np.stack([U, -YY], -1).reshape(-1, 2), mat, tint(V) if callable(tint) else tint, flip=bool(fl), crease=80.)

    def _stretch(s, Y, U, y1, top): return y1 + (Y - y1) * (np.maximum(top(U), y1 + .02) - y1) / (s.y1 - y1)


def flat(k, x0, x1, z0, z1, y, mat, face=1, tint=NEUTRAL, step=.14, hole=None, seed=5, amp=.012, uvrot=False):
    """A level skin (ceilings, bare floors), facing up (1) or down (-1)."""
    xs, zs = np.linspace(x0, x1, int((x1 - x0) / step) + 2), np.linspace(z0, z1, int((z1 - z0) / step) + 2)
    if hole: xs, zs = np.unique(np.r_[xs, hole[0], hole[1]]), np.unique(np.r_[zs, hole[2], hole[3]])
    X, Z = np.meshgrid(xs, zs); V = np.stack([X, X * 0 + y, Z], -1).reshape(-1, 3); V[:, 1] += amp * noise3(V, seed, 2.)
    F = quads(len(zs), len(xs)); c = V[F].mean(1)
    if hole: F = F[~((c[:, 0] > hole[0]) & (c[:, 0] < hole[1]) & (c[:, 2] > hole[2]) & (c[:, 2] < hole[3]))]
    return k.add(V, F, V[:, [0, 2]], mat, tint, flip=face > 0, crease=80.)


def floorboards(k, x0, x1, z0, z1, top, mat='wood', holes=(), tint=NEUTRAL, th=.03, along='z', wmin=.15, wmax=.30):
    """Wide old boards, each hewn by hand, laid along z (or x), round any holes."""
    a0, a1, b0, b1 = (x0, x1, z0, z1) if along == 'z' else (z0, z1, x0, x1); a = a0
    while a < a1 - .03:
        w = min(k.u(wmin, wmax), a1 - a); w = a1 - a if a1 - a - w < .08 else w; b = b0 - k.u(0, 1.6)
        while b < b1:
            l = k.u(1.3, 3.2); lo, hi = max(b, b0), min(b + l, b1); b += l
            segs = [(lo, hi)]
            for h in holes:
                ha0, ha1, hb0, hb1 = (h[0], h[1], h[2], h[3]) if along == 'z' else (h[2], h[3], h[0], h[1])
                if a + w > ha0 + .01 and a < ha1 - .01: segs = [t for q in segs for t in ((q[0], min(q[1], hb0)), (max(q[0], hb1), q[1])) if t[1] - t[0] > .03]
            for lo, hi in segs:
                if hi - lo < .06: continue
                p = (lambda t: A(a + w / 2, top - th / 2 + k.u(-.0025, .0025), t)) if along == 'z' else (lambda t: A(t, top - th / 2 + k.u(-.0025, .0025), a + w / 2))
                k.board(p(lo + .0025), p(hi - .0025), w - .006, th, mat, r=.006, step=.15, cross=1 if w < .22 else 2, back=False, tint=A(tint) * k.u(.84, 1.12))
        a += w


def lattice(w, h, arch):
    """Outline of a window with a round shoulder: height of its top edge at x (from the middle)."""
    return lambda x: h / 2 - arch * (1 - np.sqrt(np.clip(1 - (np.abs(x) / (w / 2)) ** 2, 0, 1)))


def window(k, w, h, motif=0, wood='walnut', tint=None):
    """Leaded lights in a timber frame. Local space: the outer wall face at z 0, the room toward +Z, its middle at the origin."""
    f = .075; iw, ih = w - 2 * f, h - 2 * f; arch = .30; top = lattice(iw, ih, arch); tint = tint or NEUTRAL; z = .13
    for sx in (-1, 1): k.board((sx * (w / 2 - f / 2), -h / 2, z), (sx * (w / 2 - f / 2), h / 2, z), f + .01, .07, wood, up=(0, 0, 1), wear=.8, tint=tint)
    k.board((-w / 2, -h / 2 + f / 2, z), (w / 2, -h / 2 + f / 2, z), f + .01, .08, wood, up=(0, 0, 1), wear=.8, tint=tint)
    x = np.linspace(-iw / 2, iw / 2, 25); lo = top(x); hi = np.full(25, h / 2)                                # the shaped head
    P = np.concatenate([np.stack([np.c_[x, lo, np.full(25, z - .035)], np.c_[x, lo, np.full(25, z + .032)], np.c_[x, lo + .012, np.full(25, z + .040)], np.c_[x, hi, np.full(25, z + .040)]])])
    k.add(P.reshape(-1, 3), quads(4, 25), np.stack([P[..., 1] * 0 + np.array([0, .07, .08, .2])[:, None], P[..., 0]], -1).reshape(-1, 2), wood, tint, flip=False, crease=40.)
    P2 = np.stack([np.c_[x, lo, np.full(25, z - .035)], np.c_[x, hi, np.full(25, z - .035)]]); k.add(P2.reshape(-1, 3), quads(2, 25), P2[..., :2].reshape(-1, 2), wood, tint, flip=True)
    k.board((0, -ih / 2, z), (0, ih / 2, z), .032, .045, wood, up=(0, 0, 1), wear=.6, tint=tint)               # mullion
    # diamonds of old glass, no two at quite the same angle, coloured in the head
    s = .118; dx, dy = s, s * 1.32; cs = []
    for j in range(-9, 10):
        for i in range(-6, 7): cs.append(((i + .5 * (j % 2)) * dx, j * dy / 2))
    hues = [hexc(c) for c in ('f3b6b0', 'f6d58c', 'a9d6c2', 'b9b7ea', 'f0c0d8')]
    for cx, cy in cs:
        q = A([(cx, cy - dy / 2), (cx + dx / 2, cy), (cx, cy + dy / 2), (cx - dx / 2, cy)]); q[:, 0] = np.clip(q[:, 0], -iw / 2, iw / 2); q[:, 1] = np.clip(q[:, 1], -ih / 2, top(q[:, 0]))
        e, g = q[2] - q[0], q[3] - q[1]
        if abs(e[0] * g[1] - e[1] * g[0]) < 1e-3: continue
        c = q.mean(0); up = cy > ih / 2 - arch * 1.15; col = hues[int(abs(cx * 31 + cy * 17 + motif * 3) * 10) % 5] if up else k.pick([hexc('eaf4ee'), hexc('f4f1e2'), hexc('e6eff6')])
        tilt = k.r.normal(size=2) * .07; n = unit(A(tilt[0], tilt[1], 1))
        with k.surface('glass'): k.add(np.c_[q, np.full(4, z)], [[0, 1, 2], [0, 2, 3]], q, 'glaze', col, N=np.repeat(n[None], 4, 0), flip=False, gloss=.6 if up else .35)
        for e in (0, 1):                                                       # lead, two sides of each
            a, b = q[e], q[e + 1]
            if np.linalg.norm(b - a) > .02: k.tube([(a[0], a[1], z), (b[0], b[1], z)], .0042, 'metal', 4, n=2, tint=(.17, .17, .19), caps=False, flip=None)
    k.ball((.055, -.05, z + .035), (.012, .03, .012), 'metal', 1, BRASS)


def reveal(k, w, h, w2, h2, depth, mat='plaster', tint=NEUTRAL, sill=True):
    """The splayed sides of a window opening: from w x h outside to w2 x h2 at `depth` in the room."""
    a, b = A([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]), A([(-w2 / 2, -h2 / 2), (w2 / 2, -h2 / 2), (w2 / 2, h2 / 2), (-w2 / 2, h2 / 2)])
    for i in range(4):
        j = (i + 1) % 4; n, m = 5, 12; t = np.linspace(0, 1, n)[:, None, None]; q = np.linspace(0, 1, m)[None, :, None]
        P = lerp(lerp(a[i], a[j], q), lerp(b[i], b[j], q), t); P = np.concatenate([P, np.broadcast_to(.09 + t * (depth - .09 + .02), (n, m, 1))], 2)
        k.add(P.reshape(-1, 3), quads(n, m), np.stack([P[..., 0] + P[..., 1], P[..., 2]], -1).reshape(-1, 2), mat, tint, flip=False)


def casing(k, w, h, z, mat='wood', tint=NEUTRAL, sill=.16, wide=.085, arch=.09):
    """Carved boards round the room side of a window, bowed at the head, and a sill to stand things on."""
    for sx in (-1, 1): k.board((sx * (w / 2 + wide * .35), -h / 2 - .02, z), (sx * (w / 2 + wide * .35), h / 2 + .03, z), wide, .034, mat, up=(0, 0, 1), wear=1.4, tint=tint)
    x = np.linspace(-w / 2 - wide * 1.1, w / 2 + wide * 1.1, 17); C = np.c_[x, h / 2 + wide * .35 + arch * (1 - (x / x[-1]) ** 2), np.full(17, z + .006)]
    q = A([(-.5, -.5), (.5, -.5), (.5, .5), (0, .5), (-.5, .5)]); sw = np.interp(np.abs(x), [0, x[-1] * .8, x[-1]], [1.5, 1., .8])
    S = np.stack([np.array([(u * wide * g, v * .040) for u, v in q]) for g in sw]); k.sweep(C, S, mat, (0, 0, 1), tint, crease=40.)
    k.leaves([(sg * .02, h / 2 + wide * .4 + arch, z + .03) for sg in (-1, 1, -1, 1)], [(sg, d, 0) for sg, d in ((-1, .25), (1, .25), (-1, -.2), (1, -.2))], [(0, 0, 1)] * 4, .10, .045, (.45, .36, .25), sway=0, bend=.05); k.ball((0, h / 2 + wide * .4 + arch, z + .03), .02, 'metal', 1, BRASS)
    k.board((-w / 2 - .13, -h / 2 - .035, z + sill / 2 - .06), (w / 2 + .13, -h / 2 - .035, z + sill / 2 - .06), sill + .10, .045, mat, wear=1.6, tint=tint)


def curtain(k, x0, x1, y0, y1, z, mat='linen', tint=NEUTRAL, tie=None, side=-1, folds=7, trim=None, sheer=False):
    """Hangs from y1 in soft folds, gathered at `tie` (a height) toward its side."""
    n, m = 22, folds * 6 + 1; sd = k.seed(); v = np.linspace(0, 1, n)[:, None]; u = np.linspace(0, 1, m)[None]; w = x1 - x0; y = y1 + (y0 - y1) * v
    edge = x0 if side < 0 else x1; t = 0 if tie is None else (y1 - tie) / (y1 - y0)
    if tie is None: gath = np.ones_like(v); pull = np.zeros_like(v)
    else: gath = np.where(v < t, 1 - .74 * np.sin(np.pi / 2 * np.clip(v / t, 0, 1)) ** 2.2, .26 + .34 * np.clip((v - t) / (1 - t), 0, 1) ** .6)
    X = (edge + (u if side < 0 else -(1 - u)) * w * gath) if tie is not None else x0 + u * w
    ph = 2 * np.pi * folds * u + .8 * smooth1(v[:, 0] * 2, sd)[:, None] + 1.1 * smooth1(u[0] * 5, sd + 1)[None]; amp = .016 + .030 * v ** .7 * (1 if tie is None else 1) + (0 if tie is None else .012 * (1 - gath))
    Z = z + amp * np.sin(ph) + .012 * np.sin(ph * 2.1 + 1) * v; Y = y - .012 * np.cos(ph) * v
    P = np.stack(np.broadcast_arrays(X, Y, Z), -1); UV = np.stack(np.broadcast_arrays(u * w * 1.7, y), -1); tn = np.broadcast_to(A(tint), (n, m, 3)).copy()
    if trim is not None: tn[-3:] = trim
    with k.surface('leaf'): k.add(P.reshape(-1, 3), quads(n, m), UV.reshape(-1, 2), mat, tn.reshape(-1, 3), flip=False, crease=85., sway=(np.broadcast_to(v ** 1.5, (n, m)) * .25).ravel())
    if tie is not None:
        c = edge + (.13 if side < 0 else -.13) * w; k.tube([(edge, tie + .05, z - .03), (c, tie, z + .055), (c + (.13 if side < 0 else -.13) * w, tie + .015, z - .01)], .010, 'linen', 6, n=9, tint=trim if trim is not None else GOLD, flip=None)


def beam(k, a, b, w, h, mat='walnut', tint=NEUTRAL, sag=.03, up=(0, 1, 0), adze=True):
    """A squared trunk: wavering edges, axe marks."""
    return k.board(a, b, w, h, mat, up, wear=2.6, tint=tint, r=min(w, h) * .20, step=.12, bow=-sag, cross=2)


def brace(k, a, b, bend, r=.055, mat='walnut', tint=NEUTRAL):
    """A crooked knee of timber from a (post) to b (beam)."""
    a, b = A(a), A(b); m = (a + b) / 2 + A(bend); k.sweep(spline([a, m, b], 12), A([(-r, -r * .8), (r, -r * .8), (r, r * .8), (-r, r * .8)]) * 1., mat, (.3, .1, 1), tint, crease=40.)


def puff(shape, w, layers):
    """Height image from masks: each (mask 0..1, base, swell, metres of roundness) stands proud like a carved shape."""
    H = np.zeros(shape); px = shape[1] / w
    for m, base, swell, rnd in layers:
        d = nd.distance_transform_edt(m > .5) / px; q = np.clip(d / rnd, 0, 1); H = np.maximum(H, np.where(m > .5, base * np.clip(d / .006, 0, 1) + swell * np.sqrt(1 - (1 - q) ** 2), 0))
    return H


def mask(w, h, draw, px=420):
    im = Image.new('L', (int(w * px), int(h * px)), 0); draw(ImageDraw.Draw(im), px); return np.asarray(im, float) / 255


def poly(d, pts, px, x=0, y=0, s=1., flip=1): d.polygon([((x + p[0] * s * flip) * px, (y + p[1] * s) * px) for p in pts], fill=255)


def blob(pts, n=60):
    P = A(pts); P = np.vstack([P, P[:1]]); k = len(P) - 1; s = np.linspace(0, k, n, endpoint=False); i = s.astype(int); t = (s - i)[:, None]; g = lambda j: P[(i + j) % k]
    return .5 * (2 * g(0) + (g(1) - g(-1)) * t + (2 * g(-1) - 5 * g(0) + 4 * g(1) - g(2)) * t * t + (3 * g(0) - g(-1) - 3 * g(1) + g(2)) * t ** 3)


FOX = blob([(0, .18), (.10, .06), (.28, .02), (.46, .08), (.55, .20), (.52, .30), (.36, .34), (.16, .33), (.02, .30)])
FOX_TAIL = blob([(.05, .30), (.20, .25), (.42, .24), (.56, .30), (.48, .37), (.28, .385), (.10, .37)])
FOX_HEAD = [(-.02, .33), (.02, .20), (.03, .11), (.075, .175), (.12, .17), (.165, .10), (.175, .20), (.15, .28), (.08, .345)]


def mural_leafline(k, room, side, pts, L=.055, W=.030, tint=SAGE, gap=.05, stem=.006, flowers=(), seed=1, off=.0035):
    """Painted straight on the plaster: a stem with leaves, flowers at chosen places along it (0..1)."""
    g = np.random.default_rng(seed); C = spline(A(pts), max(8, int(np.linalg.norm(np.diff(A(pts), axis=0), axis=1).sum() / .03))); Tn = unit(np.gradient(C, axis=0)); Nn = np.stack([-Tn[:, 1], Tn[:, 0]], 1); n = len(C)

    def paint(P2, F, t, lift=0.):
        V = room.pt(side, P2[:, 0], P2[:, 1], off + lift); f = np.asarray(F); a, b, c = V[f[0]]; fl = np.cross(b - a, c - a) @ room.inward(side) < 0
        k.add(V, f, P2, 'linen', t, flip=bool(fl), N=np.repeat(room.inward(side)[None], len(V), 0), gloss=.1)
    w = stem * np.linspace(1, .4, n)[:, None]; paint(np.vstack([C - Nn * w / 2, C + Nn * w / 2]), quads(2, n), A(tint) * .8)
    step = max(1, int(gap / .03)); shape = A([(0, 0), (.30, .5), (.68, .42), (1, 0), (.68, -.42), (.30, -.5)]); fan = [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5]]
    for i in range(1, n - 1, step):
        for sg in ((1, -1) if g.random() < .35 else ((1,) if (i // step) % 2 else (-1,))):
            d = unit(Tn[i] * .75 + Nn[i] * sg * g.uniform(.6, 1.1)); e = A(-d[1], d[0]); l = L * g.uniform(.7, 1.2) * (1 - .4 * i / n); paint(C[i] + shape[:, :1] * d * l + shape[:, 1:] * e * W * l / L, fan, np.clip(A(tint) * g.uniform(.82, 1.15) * g.uniform(.96, 1.04, 3), 0, 1), .0004)
    d0 = A([(0, 0), (.35, .32), (.75, .40), (1, .12), (1, -.12), (.75, -.40), (.35, -.32)]); fan5 = [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5], [0, 5, 6]]
    for q, r, t, np_ in flowers:
        c = C[min(n - 1, int(q * n))] + g.normal(size=2) * .01
        for j in range(np_): a = 2 * np.pi * j / np_ + g.uniform(-.1, .1); d = A(np.cos(a), np.sin(a)); e = A(-d[1], d[0]); paint(c + d0[:, :1] * d * r + d0[:, 1:] * e * r * 5 / np_, fan5, np.clip(A(t) * g.uniform(.92, 1.08), 0, 1), .0009)
        a = np.linspace(0, 2 * np.pi, 9)[:-1]; paint(np.vstack([c, c + np.c_[np.cos(a), np.sin(a)] * r * .24]), [[0, i + 1, (i + 1) % 8 + 1] for i in range(8)], HONEY, .0014)
