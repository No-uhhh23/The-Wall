"""Stillreed, the town that makes no sound: baskets on stilts over black water,
nests hung from bent willows, moss on every plank, light in jars. docs/BEYOND_TOWNS.md

The water is the land's own (local y WATER); the walks stand DECK high.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from tkit import *          # noqa: F401,F403
from tkit import TownKit, S, TAU, disc
import plan, yard
T = 'stillreed'; DECK = plan.DECK; WATER = -3.6; BED = WATER; GROUND = (.010, .016, .013, 1); FLOOR = DECK + .06
SOLO = set(plan.HOUSES[T])
REED, GREY, GREEN, RUST, PALE = (.58, .53, .45), (.50, .50, .50), (.47, .51, .40), (.55, .41, .31), (.66, .62, .53)
STRAWS = [REED, REED, GREY, PALE, GREEN]; OLD = (.44, .42, .38); GLOW = (.42, 1., .62); WARM = (.85, 1., .55); ROPE = (.48, .45, .38); BRONZE = (.24, .36, .30)


class Basket:
    """A woven shell, its middle at the origin of k's frame. prof: (radius, height). Weavers really pass in front of and behind the stakes."""
    def __init__(s, k, prof, n=36, lean=(0, 0), row=.24, amp=.055, wob=.03, y0=0., tight=1.):
        s.k, s.p = k, A(prof, ); s.n = n + n % 2; s.R = float(s.p[:, 0].max()); s.H = s.p[-1, 1]; s.lean = A(lean); s.row, s.amp, s.w, s.y0, s.t = row, amp, wob, y0, .16; s.sd = k.seed(); s.rad = PchipInterpolator(s.p[:, 1], s.p[:, 0], extrapolate=True); s.M = k.M.copy()

    def mid(s, y): q = np.clip(np.asarray(y, float) / s.H, 0, 2) ** 1.5; return s.lean[0] * q, s.lean[1] * q
    def shell(s, u, y, off=0.):
        u, y = np.broadcast_arrays(np.asarray(u, float), np.asarray(y, float)); c, q = np.sin(u), np.cos(u); n = noise3(np.stack([c * 1.3, y * .4, q * 1.3], -1).reshape(-1, 3), s.sd, 1.2).reshape(u.shape); r = np.maximum(s.rad(np.clip(y, s.p[0, 1], s.H)), .02) * (1 + s.w * n) + off; x, z = s.mid(y); return np.stack([x + r * c, y + s.y0, z + r * q], -1)
    def wv(s, u, y):
        i = np.floor(y / s.row + 1e-6); f = y / s.row - i; return s.amp * (np.sin(s.n / 2 * u + np.pi * i) * np.sin(np.pi * np.clip(f, 0, 1)) ** .6 + .55 * np.sin(np.pi * np.clip(f, 0, 1)) - .3)
    def fo(s, u, y): return s.shell(u, y, s.wv(u, y))
    def fi(s, u, y): return s.shell(u, y, -s.t - .5 * s.wv(u, y))
    def out(s, off): return lambda u, y: s.shell(u, y, off)
    def inside(s, P): q = (P - s.M[:3, 3]) @ s.M[:3, :3] - [0, s.y0, 0]; x, z = s.mid(q[:, 1]); return (np.hypot(q[:, 0] - x, q[:, 2] - z) < s.rad(np.clip(q[:, 1], 0, s.H)) - .09) & (q[:, 1] > -.05) & (q[:, 1] < s.H - .1)

    def weave(s, holes=(), tints=STRAWS, room=True, top=None, stakes=True, bands=((0, RUST),)):
        k = s.k; top = top or s.H; rows = np.arange(0, top + 1e-6, s.row); yl = np.sort(np.r_[rows, rows[:-1] + s.row * .34, rows[:-1] + s.row * .66]); ul = np.linspace(-np.pi, np.pi, s.n * 2 + 1); g = np.random.default_rng(s.sd); T_ = A([tints[g.integers(len(tints))] for _ in range(len(rows) + 1)]) * g.uniform(.80, 1.14, (len(rows) + 1, 1))
        for b, t in bands: T_[int(b * (len(rows) - 1)):int(b * (len(rows) - 1)) + 3] = A(t) * g.uniform(.9, 1.1, (len(T_[int(b * (len(rows) - 1)):int(b * (len(rows) - 1)) + 3]), 1))
        tone = lambda P, u, y: np.clip(T_[np.clip((y / s.row - .02).astype(int), 0, len(rows))] * (.92 + .16 * noise3(P, s.sd, .8) - .30 * (1 - S(0, .9, y)))[:, None], 0, 1); uv = lambda u, y: np.stack([y * 1.4, u * s.R], -1)
        H = [h for h in holes]; k.wall(s.fo, (-np.pi, np.pi), (0, top), .2, H, 'reed', s.R, tone=tone, uv=uv, lines=(ul, yl), solid=None)
        if room: k.wall(s.fi, (-np.pi, np.pi), (0, top), .2, H, 'reed', s.R, inside=True, tone=lambda P, u, y: np.clip(tone(P, u, y) * 1.12, 0, 1), uv=uv, lines=(ul[::1], rows)); [k.rim(h, s.out(.02), s.out(-s.t), s.R, 'reed', RUST, n=2, solid=False) for h in H]; k.shells.setdefault(k.house, s)
        k.wall(s.out(-.05), (-np.pi, np.pi), (0, min(top, 4.)), .9, [h for h in H if h.h > 1.7], metric=s.R, skin=False, solid=.7, kind='straw')
        if stakes:
            for i in range(s.n):
                u = TAU * (i + .5) / s.n - np.pi + np.pi / s.n * 0; y = np.linspace(-.1, top, max(5, int(top / .55)))
                if any(abs((u - h.at / s.R + np.pi) % TAU - np.pi) * s.R < h.w / 2 + .05 for h in H):
                    for h in H:
                        if abs((u - h.at / s.R + np.pi) % TAU - np.pi) * s.R < h.w / 2 + .05: y = y[y > h.y0 + h.h] if h.y0 < .2 else y[(y > h.y0 + h.h) | (y < h.y0)]
                    if len(y) < 2 or np.diff(y).max() > 1.2: y = y[np.argmax(np.diff(y)) + 1:] if len(y) > 2 else y
                if len(y) > 1: k.tube(s.shell(np.full(len(y), u), y, .02), .030, 'bark', 5, n=len(y), tint=A(OLD) * k.u(.8, 1.2), caps=False)

    def plait(s, y, r=.09, tint=PALE, u=(-np.pi, np.pi), off=.06):
        """A three-strand braid run round the shell."""
        a = np.linspace(*u, int(abs(u[1] - u[0]) * float(s.rad(y)) / .11) + 8); w = round(float(s.rad(y)) * abs(u[1] - u[0]) / TAU * TAU / .62) * TAU / abs(u[1] - u[0])
        for j in range(3): p = a * w + j * TAU / 3; k = s.k; k.tube(s.shell(a, y + r * .62 * np.sin(p), off + r * .5 * np.sin(2 * p)), r * .52, 'reed', 6, n=len(a), tint=A(tint) * k.u(.86, 1.1), caps=False)

    def ringdoor(s, f, name, leaf=True, tint=RUST):
        """A round doorway: a fat plaited hoop, a woven lid on rope hinges."""
        k = s.k; hoop(k, lambda sx, y: s.shell(sx / s.R, y, .05), f, .10, tint); p = s.shell(np.array([f.at / s.R]), np.array([f.y0 + .6]), -.10)[0]; yaw = np.degrees(f.at / s.R)
        if leaf: k.hang(name, (p[0], s.y0 + f.y0 + .02, p[2]), yaw, f.w - .16, f.h - .06, lambda kk, sg: lid(kk, sg, f.w - .16, f.h - .06), swing=112.)

    def pane(s, f, emit=.35):
        """A window of oiled parchment on a woven hoop."""
        k = s.k; hoop(k, lambda sx, y: s.shell(sx / s.R, y, .05), f, .055, PALE); k.glazing(f, s.out(-.02), s.out(-.1), s.R, .5, 'parchment', (.50, .56, .42), emit, None); u = f.at / s.R
        for a, b in ((-1, 1), (1, 1)): q = np.linspace(-.92, .92, 5); k.tube(s.shell((f.at + a * q * f.w * .36) / s.R, f.y0 + f.h / 2 + q * f.w * .36, .01), .018, 'reed', 5, tint=REED)

    def topknot(s, h=1.2, spread=.45, jar_=True, tint=REED):
        """Where the stakes come together: bound with cord, their ends let fly."""
        k = s.k; x, z = s.mid(s.H); y = s.H + s.y0; r = float(s.rad(s.H)); k.lash((x, y + .1, z), (0, 1, 0), r + .05, .5, tint=ROPE)
        for i in range(22): a = i * 2.4; q = r * (.3 + .7 * (i % 5) / 5); L = h * k.u(.6, 1.15); k.tube([(x + np.cos(a) * r, y - .15, z + np.sin(a) * r), (x + np.cos(a) * q, y + .25, z + np.sin(a) * q), (x + np.cos(a) * (q + spread * .5), y + .25 + L * .6, z + np.sin(a) * (q + spread * .5)), (x + np.cos(a) * (q + spread * 1.2), y + .2 + L, z + np.sin(a) * (q + spread * 1.2))], (.035, .03, .02, .006), 'reed', 5, tint=A(k.pick(STRAWS)))


def hoop(k, f, h, r, tint):
    """Osiers wound round an opening."""
    L = A(h.line); L = np.vstack([L, L[:1]]) if np.linalg.norm(L[0] - L[-1]) > 1e-6 else L; C = spline(np.c_[L, 0 * L[:, 0]], 60)[:, :2]; P = f(C[:, 0], C[:, 1]); k.tube(P, r, 'bark', 7, n=60, tint=A(OLD) * .9, caps=False); t = np.linspace(0, 1, 420); q = np.stack([np.interp(t, np.linspace(0, 1, 60), P[:, i]) for i in range(3)], 1); T_ = unit(np.gradient(q, axis=0)); o = unit(q - P.mean(0)); n = unit(np.cross(T_, o)); a = t * TAU * int(L.shape[0] * 1.6)
    k.tube(q + (o * np.cos(a)[:, None] + n * np.sin(a)[:, None]) * r * 1.05, r * .26, 'reed', 5, n=420, tint=tint, caps=False)


def lid(k, sg, w, h):
    """A round woven door: spokes and rings, moss-felt behind so that it shuts without a sound. Hinge at x 0."""
    r = w / 2; c = h - r
    with k.at((sg * r, c, 0)):
        for z, fl in ((.045, True), (-.045, False)):
            nr, na = 11, 48; q = np.linspace(.05, 1, nr); a = np.linspace(0, TAU, na + 1); Q, X = np.meshgrid(q, a, indexing='ij'); amp = .016 * np.sin(X * 12 + np.pi * np.arange(nr)[:, None]) * (Q < .99); P = np.stack([Q * r * np.cos(X), np.maximum(Q * r * np.sin(X), -c), z + (amp if z > 0 else -amp)], -1); tn = A([k.pick([RUST, REED, GREEN, REED, PALE]) for _ in range(nr)])[:, None].repeat(na + 1, 1)
            k.add(P.reshape(-1, 3), quads(nr, na + 1), np.stack([Q * r, X * r * .7], -1).reshape(-1, 2), 'reed' if z > 0 else 'moss', tn.reshape(-1, 3) if z > 0 else (.42, .44, .36), flip=fl)
        a = np.linspace(0, TAU, 49); k.tube(np.stack([r * np.cos(a), np.maximum(r * np.sin(a), -c), 0 * a], 1), .055, 'bark', 7, n=49, tint=OLD, caps=False)
        for i in range(12): b = TAU * i / 12; e = A([np.cos(b) * r, max(np.sin(b) * r, -c), .055]); k.tube([(0, 0, .06), e], .017, 'reed', 5, tint=PALE, n=2)
        k.ball((0, 0, .06), (.09, .09, .04), 'reed', 2, RUST); k.tube([(sg * r * .62, .08, .07), (sg * r * .66, -.02, .13), (sg * r * .62, -.12, .07)], .02, 'rope', tint=ROPE); [k.lash((-sg * r * .985, y, 0), (0, 1, 0), .06, .12, tint=ROPE) for y in (-.45, .45)]


def jar(k, p, s=1., hang_=.5, power=10., tint=None, lit=True):
    """Marsh-glow in a jar: thick green glass, a cloth cap, a cord. Its foot at p."""
    c = A(tint if tint is not None else k.pick([(.44, .60, .42), (.50, .60, .34), (.36, .60, .50)]))
    with k.at(p, k.u(0, 360), scale=s):
        k.lathe([(0, 0), (.07, 0), (.105, .03), (.115, .10), (.105, .18), (.07, .23), (.065, .25)], 'glaze', 16, c, emit=.85 if lit else .06, wob=.03); k.lathe([(.075, .235), (.085, .25), (.082, .275), (.04, .30), (0, .305)], 'linen', 9, (.36, .32, .24), wob=.08); k.lash((0, .242, 0), (0, 1, 0), .072, .03, tint=ROPE) if k.coarse >= 1 else None
        if hang_: k.tube([(0, .29, 0), (0, .29 + hang_ / s, 0)], .008, 'rope', 4, n=2, tint=ROPE)
        if lit and power: k.lamp((0, .12, 0), GLOW, power, size=.10)


def around(r, u): return (r * np.sin(u), 0, r * np.cos(u))


# ------------------------------------------------------------------ walks

def walk(k, pts, w=2.0, rope=(1, 1), jars=.35, moss=True, posts=3.2, loop=False, solid=True, seed=None):
    """A boardwalk along pts (its top): planks across it, no two alike, moss laid down the middle, posts lashed in pairs, a rope to follow in the dark."""
    P = A(pts); L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum(); C = spline(P, max(8, int(L / .16))); l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]; at = lambda d: A([np.interp(d, l, C[:, i]) for i in range(3)])
    d = .1; seams = []
    while d < l[-1]:
        c, e = at(d), at(min(d + .1, l[-1])) - at(max(d - .1, 0)); T_ = unit(e); R = unit(np.cross(T_, [0, 1, 0])); ww = k.u(.2, .3); a, b = w / 2 * k.u(.93, 1.12), w / 2 * k.u(.93, 1.12); k.board(c - R * a - [0, .035, 0], c + R * b - [0, .035 + k.u(-.008, .01), 0], ww - .025, .06, 'oldwood', up=np.cross(R, T_), tint=A(OLD) * k.u(.72, 1.18), wear=1., cross=0, step=1.1, back=True); d += ww; seams.append(d - ww / 2)
    if moss:
        d = .4
        while d < l[-1] - .3:
            c, e = at(d), at(min(d + .1, l[-1])) - at(max(d - .1, 0)); creep(k, c + unit(np.cross(unit(e), [0, 1, 0])) * k.u(-.42, .42) * w, unit(e), [(at(g_), g_ - d) for g_ in seams if abs(g_ - d) < .95], w, k.u(.12, .40)); d += k.u(.5, 2.3)
    n = max(2, int(l[-1] / posts) + 1); tops = {-1: None, 1: None}
    for i in range(n if not loop else n - 1):
        dd = l[-1] * i / (n - 1); c, e = at(dd), at(min(dd + .2, l[-1])) - at(max(dd - .2, 0)); T_ = unit(e * [1, 0, 1]); R = unit(np.cross(T_, [0, 1, 0])); k.post(c - R * w * .56 - [0, .14, 0], c + R * w * .56 - [0, .14, 0], .065, solid=False, tint=OLD)
        for sg, rp in zip((-1, 1), rope):
            o = c + R * sg * (w / 2 + .02); h = k.u(.95, 1.2) if rp else k.u(.12, .35); tp = o + [k.u(-.06, .06), h, k.u(-.06, .06)]; k.post(A([o[0], min(WATER - 1.1, c[1] - 1), o[2]]) + [k.u(-.1, .1), 0, k.u(-.1, .1)], tp, .075, tint=A(OLD) * k.u(.8, 1.1)); k.lash(o - [0, .12, 0], (0, 1, 0), .085, .16, tint=ROPE); k.u(0, 1) < .55 and clump(k, o - R * sg * .05 + [0, .0, 0], k.u(.08, .17))
            if rp:
                if tops[sg] is not None and np.linalg.norm(tops[sg] - tp) < posts * 1.8: k.line(tops[sg] - [0, .08, 0], tp - [0, .08, 0], .02, .13, tint=ROPE)
                if k.u(0, 1) < jars: a = tp + [0, .02, 0]; k.tube([tp - [0, .1, 0], tp + [0, .35, 0], tp + R * sg * .12 + [0, .52, 0], tp + R * sg * .3 + [0, .46, 0]], .02, 'bark', 5, tint=OLD); jar(k, tp + R * sg * .3 + [0, .02, 0], 1.05, .14, 13.)
            tops[sg] = tp if rp else None
    if loop and rope[0]: pass
    if solid: q = spline(P, max(4, int(L / .8))); e = unit(q[-1] - q[-2]) * .35; q = np.vstack([q[0] - unit(q[1] - q[0]) * .35, q, q[-1] + e]) if not loop else q; k.ramp(q, w * 1.06, 'bridge')
    return C


MOSS = (.27, .28, .19)


def creep(k, c, T_, seams, w, r):
    """Moss as it takes a boardwalk: a ragged cushion where the damp stays, and threads of it running out along the gaps between the planks."""
    R = unit(np.cross(T_, [0, 1, 0])); n, m = 26, 5; a = np.linspace(0, TAU, n, endpoint=False); C = np.stack([np.cos(a), 0 * a, np.sin(a)], 1); o = np.clip(.62 + .55 * noise3(C * 1.5, k.seed(), 1.) + .38 * noise3(C * 5., k.seed(), 1.), .14, 1.5); t = np.linspace(0, 1, m)
    X, Z = (np.cos(a) * o)[:, None] * t * r * 1.5, (np.sin(a) * o)[:, None] * t * r * .85; P = c + X[..., None] * R + Z[..., None] * T_ + A([0, 1, 0]) * ((.034 + .1 * r * .2) * (1 - t ** 2.2) * (1 + .5 * smooth1(X * 9 + Z * 7, k.seed())) - .004)[..., None]; tn = A(MOSS) * k.u(.75, 1.25)
    i, j = (v.ravel() for v in np.meshgrid(np.arange(n), np.arange(m - 1), indexing='ij')); q = (i + 1) % n; F = np.vstack([np.stack([i * m + j, q * m + j + 1, i * m + j + 1], 1), np.stack([i * m + j, q * m + j, q * m + j + 1], 1)]); V = P.reshape(-1, 3); f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1] < 0; F[f] = F[f][:, ::-1]
    k.add(V, F, np.stack([X.ravel(), Z.ravel()], 1), 'moss', tn * lerp(1.08, .72, np.tile(t, n))[:, None], flip=False, crease=88.); x0 = (c - seams[0][0]) @ R if seams else 0
    for s_, d in seams:
        if k.u(0, 1) < .25 + .5 * abs(d): continue
        L = k.u(.18, .75) * (1.2 - abs(d)); u = np.linspace(-1, 1, max(5, int(L / .10))); b = k.u(.014, .034) * np.clip(1 - u ** 2, 0, 1) ** .4 * (1 + .6 * smooth1(u * 6, k.seed())) + .002; m_ = np.clip(x0 + k.u(-.2, .2) * r * 3 + u * L, -w * .47, w * .47)
        P = np.stack([s_ + R * m_[:, None] + T_ * (e_ * b + .010 * smooth1(u * 5, 3))[:, None] + A([0, h_, 0]) for e_, h_ in ((-1, -.006), (0, .016), (1, -.006))], 1); V = P.reshape(-1, 3); F = quads(len(u), 3); f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1] < 0; F[f] = F[f][:, ::-1]; k.add(V, F, np.stack([np.repeat(m_, 3), np.tile([-.03, 0, .03], len(u))], 1), 'moss', tn * k.u(.8, 1.1), flip=False, crease=88.)


def clutter(k, p, yaw, i):
    """What the people of a quiet town keep by the door."""
    with k.at(p, yaw):
        i %= 7
        if i == 0: [trap(k, (x, y, z), a, .8) for x, y, z, a in ((-.25, .02, 0, 10), (.3, .02, .1, -8))]; k.coil((.05, .0, .45), .17, 5)
        elif i == 1: [bundle(k, (x, 0, z), 1.5, .11, up_=True, tint=k.pick([REED, PALE, GREEN])) for x, z in ((-.25, -.05), (0, .05), (.27, -.08), (.12, -.22))]
        elif i == 2: [pot(k, (x, 0, z), r, h, q) for x, z, r, h, q in ((-.28, 0, .22, .42, True), (.12, -.1, .17, .3, False), (.32, .16, .13, .2, True), (0, .24, .10, .15, False))]
        elif i == 3: k.stool((0, 0, 0), .42, .18, tint=OLD); pot(k, (.42, 0, .05), .2, .22); bundle(k, (.42, .20, .05), .7, .07, 30, tint=REED); jar(k, (-.36, .05, .1), 1., 0, 9.)
        elif i == 4: k.crate((0, 0, 0), .75, .4, .5, 5, tint=OLD, lid=False); [k.ball((x, .40, z), (.11, .07, .11), 'moss', 1, MOSS, lump=.2) for x in (-.2, .02, .23) for z in (-.1, .1)]; broom(k, (.52, 0, -.1))
        elif i == 5: yard.bed(k, (0, 0, 0), 0, 1.1, .5)
        else: k.sack((-.18, 0, 0), .2, .42, (.40, .40, .32)); k.sack((.2, 0, .08), .18, .36, (.44, .40, .30)); k.coil((.05, 0, .36), .15, 4)


def deck(k, r, y=DECK, inner=0., posts=9, cut=None, moss=.5):
    """A round platform of planks under a house."""
    k.boards(lambda x, z: inner < np.hypot(x, z) < r + .18 * np.sin(x * 3 + z * 2) and (cut is None or cut(x, z)), (-r - .3, -r - .3), (r + .3, r + .3), y, .27, 'oldwood', OLD, 'x', .06, step=1.2); k.disk(r + .1, y, None, kind='bridge', skin=False)
    for i in range(posts): u = TAU * (i + .5) / posts; p = A(around(r * .88, u)); k.post(p + [k.u(-.2, .2), WATER - 1.2, k.u(-.2, .2)], p + [0, y - .06, 0], k.u(.10, .15), tint=A(OLD) * k.u(.75, 1.05)); q = A(around(r * .88, TAU * (i + 1.5) / posts)); k.post(p + [0, y - .16, 0], q + [0, y - .16, 0], .08, solid=False, tint=OLD); k.tube([p + [0, y - .3, 0], q + [0, WATER + .3, 0]], .045, 'oldwood', 6, tint=OLD, n=2) if i % 2 else None
    for _ in range(int(r * moss * 3)): u, q = k.u(0, TAU), r * k.u(.80, .98); clump(k, (np.sin(u) * q, y, np.cos(u) * q), k.u(.15, .4))
    if r > 2.6 and cut is None:
        u = .75
        while u < TAU - .75: q = r - .42; k.u(0, 1) < .55 and clutter(k, (np.sin(u) * q, y, np.cos(u) * q), np.degrees(u) + 180, int(k.r.integers(7))); u += 1.5 / r


def clump(k, p, r, tint=(.29, .30, .21)): k.ball(p, (r, r * .22, r * k.u(.6, 1.)), 'moss', 2, A(tint) * k.u(.8, 1.15), lump=.25)


def reeds(k, p, n=26, r=.8, h=(1.4, 2.6)):
    """A stand of reeds out of the water, some with their brown heads on."""
    g = np.random.default_rng(k.seed()); a, q = g.uniform(0, TAU, n), r * g.uniform(0, 1, n) ** .6; b = np.stack([p[0] + np.cos(a) * q, np.full(n, WATER - .4), p[2] + np.sin(a) * q], 1); L = g.uniform(*h, n); to = unit(np.stack([np.cos(a) * .16 + g.normal(0, .10, n), np.ones(n), np.sin(a) * .16 + g.normal(0, .10, n)], 1)); up = np.stack([np.cos(a + 1), 0 * a, np.sin(a + 1)], 1)
    with k.surface('leaf'):
        rows = 4; t = np.linspace(0, 1, rows); w = A([.032, .034, .022, .002]); side = unit(np.cross(to, up)); C = b[:, None] + to[:, None] * (L[:, None] * t)[..., None] + np.stack([np.cos(a), 0 * a - .4, np.sin(a)], 1)[:, None] * (L[:, None] * .20 * t ** 2.4)[..., None]; P = np.stack([C - side[:, None] * w[None, :, None], C + side[:, None] * w[None, :, None]], 2); F = (np.arange(n)[:, None, None] * rows * 2 + quads(rows, 2)[None]).reshape(-1, 3); tn = np.repeat(A([(.40, .47, .26), (.46, .46, .28), (.34, .42, .26)])[g.integers(3, size=n)] * g.uniform(.8, 1.15, (n, 1)), rows * 2, 0)
        k.add(P.reshape(-1, 3), F, np.stack([np.broadcast_to([[0, .05]], (n * rows, 2)).ravel(), np.repeat(np.tile(t * 1.5, n), 2)], 1), 'reed', tn, sway=np.repeat(np.tile(t, n), 2), flip=False, crease=80., weld=False)
    for i in range(n // 6): c = C[i, 2]; k.tube([C[i, 0], C[i, 1], c], .008, 'reed', 4, tint=GREEN, n=3); k.tube([c, c + to[i] * .22], .028, 'bark', 6, tint=(.36, .24, .16), n=2)


def pads(k, p, n=7, r=1.6):
    for i in range(n):
        a, q = i * 2.4 + k.u(-.3, .3), r * (i / n) ** .6; s = k.u(.16, .34); t = np.linspace(.25, TAU - .25, 15) + k.u(0, 6); c = A([p[0] + np.cos(a) * q, WATER + .025, p[2] + np.sin(a) * q]); R_ = np.stack([np.cos(t) * s, .02 + .012 * np.sin(t * 5), np.sin(t) * s], 1) + c
        with k.surface('leaf'): k.add(np.vstack([[c], R_]), np.stack([np.zeros(14, int), np.arange(2, 16), np.arange(1, 15)], 1), np.vstack([[[.5, .5]], np.stack([.5 + .4 * np.cos(t), .5 + .4 * np.sin(t)], 1)]), 'leaf', (.40, .50, .34), flip=False, crease=80.)
        if i % 4 == 1: k.bloom(c + [0, .05, 0], (0, 1, .1), .12, (.62, .64, .52), 7, (.6, .55, .2), .5, 2, emit=.12)


PARTS = {}


def part(f): PARTS[f.__name__] = f; return f


# ------------------------------------------------------------------ rooms

def floor(k, r, tint=(.52, .50, .44)):
    """Woven matting over planks: no foot has made a noise here for sixty years."""
    k.boards(lambda x, z: np.hypot(x, z) < r, (-r, -r), (r, r), FLOOR - .02, .3, 'oldwood', OLD, 'z', .04, step=2.); k.disk(r + .1, FLOOR, None, kind='carpet', skin=False)
    P = ring(40, r * .97, FLOOR + .002, wob=.01, seed=4); k.add(np.vstack([P, [[0, FLOOR + .006, 0]]]), np.stack([(np.arange(40) + 1) % 40, np.arange(40), np.full(40, 40)], 1)[:, ::-1], np.vstack([P, [[0, 0, 0]]])[:, [0, 2]], 'matting', tint, flip=False) if False else k.lathe([(0, FLOOR + .008), (r * .5, FLOOR + .008), (r * .96, FLOOR + .006)], 'matting', tint=tint, flip=False, squash=None)


def hammock(k, a, b, cover=GREEN):
    """Hung, so that it cannot creak."""
    a, b = A(a), A(b); t = np.linspace(0, 1, 13); C = a + (b - a) * t[:, None] - A([0, 1, 0]) * (.75 * 4 * t * (1 - t))[:, None] ** .9; d = unit((b - a) * [1, 0, 1]); R = np.cross(d, [0, 1, 0]); w = .42 * np.sin(np.pi * t) ** .45; x = np.linspace(-1, 1, 7); k.sheet(np.stack([C + R * (w * v)[:, None] + [0, 1, 0] * (.20 * np.sin(np.pi * t) * v * v)[:, None] for v in x], 1), 'quilt', tint=cover, thick=.03)
    m = (a + b) / 2 - [0, .66, 0]
    with k.at(m + d * .55, np.degrees(np.arctan2(-d[2], d[0]))): k.cushion(.34, .5, .14, 'linen', (.48, .47, .42), n=8)
    for e, q in ((a, 0), (b, -1)): k.lash(e, d, .05, .16, tint=ROPE)


def loom(k, p, yaw, w=1.6, h=1.9, tints=(RUST, GREEN, PALE)):
    """An upright loom with work on it."""
    with k.at(p, yaw):
        for x in (-w / 2, w / 2): k.post((x, 0, 0), (x, h, -.12), .05, tint=OLD); k.post((x, 0, .3), (x, .5, -.02), .035, solid=False, tint=OLD)
        for y in (.35, h - .08): k.tube([(-w / 2 - .12, y, -.04), (w / 2 + .12, y, -.04)], .045, 'bark', 8, tint=OLD, n=2)
        n = int(w / .07)
        for i in range(n): x = -w / 2 + .08 + i * (w - .16) / (n - 1); k.tube([(x, .35, .01), (x, h - .08, -.08)], .004, 'linen', 4, n=2, tint=(.5, .48, .4))
        top = .35 + (h - .5) * k.u(.35, .7); g, q = np.meshgrid(np.linspace(-w / 2 + .07, w / 2 - .07, 9), np.linspace(.36, top, 9)); k.sheet(np.stack([g, q + .03 * np.sin(g * 5) * (q > top - .06), .012 - (q - .35) * .055], -1), 'quilt', tint=k.pick(tints), thick=.02); k.tube([(-w * .3, top + .05, .02), (w * .1, top + .06, .02)], .012, 'wood', tint=RUST, n=2); k.box((-w / 2, 0, -.15), (w / 2, h, .15))


def bundle(k, p, L=1.6, r=.16, yaw=0., up_=False, tint=None):
    """Cut willow, tied and waiting."""
    with k.at(p, yaw, 0 if up_ else 90):
        for i in range(19): a = i * 2.4; q = r * (i / 19) ** .5; k.tube([(np.cos(a) * q * 1.1, 0, np.sin(a) * q * 1.1), (np.cos(a) * q * .8, L * .4, np.sin(a) * q * .8), (np.cos(a) * q * 1.5, L * k.u(.9, 1.1), np.sin(a) * q * 1.5)], (.018, .015, .006), 'reed', 5, tint=A(tint if tint is not None else k.pick(STRAWS)), n=4)
        for y in (.3, .62): k.lash((0, L * y, 0), (0, 1, 0), r * .9, .06, tint=ROPE)


def pot(k, p, r=.2, h=.3, lidded=False, tint=None):
    """A basket for things."""
    with k.at(p, k.u(0, 360)):
        n = 12; a = np.linspace(0, TAU, n * 2 + 1); y = np.linspace(0, 1, 8); q = r * (.75 + .3 * np.sin(np.pi * (.1 + .75 * y))); P = np.stack([np.stack([(q[j] + .012 * np.sin(n / 1 * a / 1 + np.pi * j)) * np.cos(a), np.full(len(a), y[j] * h), (q[j] + .012 * np.sin(n * a + np.pi * j)) * np.sin(a)], 1) for j in range(8)]); t = A([k.pick(STRAWS if tint is None else [tint, REED]) for _ in range(8)])[:, None].repeat(len(a), 1); k.add(P.reshape(-1, 3), quads(8, len(a)), np.stack(np.broadcast_arrays(y[:, None] * h * 2, a[None] * r), -1).reshape(-1, 2), 'reed', t.reshape(-1, 3), flip=None, crease=80.); k.add((P * [.9, 1, .9]).reshape(-1, 3), quads(8, len(a)), np.stack(np.broadcast_arrays(y[:, None] * h * 2, a[None] * r), -1).reshape(-1, 2), 'reed', t.reshape(-1, 3) * .7, flip=True, crease=80.) if not lidded else k.lathe([(q[-1] * 1.08, h * .97), (q[-1] * .9, h * 1.10), (q[-1] * .3, h * 1.2), (.03, h * 1.24), (.03, h * 1.3), (0, h * 1.31)], 'reed', tint=RUST)
        k.tube([(q[-1] * np.cos(t), h, q[-1] * np.sin(t)) for t in np.linspace(0, TAU, 17)], .018, 'reed', 5, n=17, tint=PALE, caps=False)


def roomlight(k, y, n=3, r=.5, power=60., drop=1.):
    """Jars hung in a bunch."""
    for i in range(n): a = TAU * i / n + .4; jar(k, (np.cos(a) * r, y + .22 * (i % 3), np.sin(a) * r), 1.5, drop + .3, 0)
    k.lamp((0, y - .05, 0), GLOW, power, size=.5); k.lamp((0, y + .5, 0), WARM, power * .8, size=.6)


def home_in(k, r, kind):
    floor(k, r - .1)
    with k.at((0, FLOOR, 0)):
        sg = 1 if kind % 2 else -1; c = [A((.40, .50, .38)), A((.54, .38, .28)), A((.42, .44, .54))][kind % 3]; a, b = A(around(r - .2, sg * 1.35)) + [0, 1.45, 0], A(around(r - .2, sg * 2.75)) + [0, 1.45, 0]; hammock(k, a, b, c)
        k.rugged((0, 0, .1), 1.6, 1.6, 0, 'quilt', c, round_=True); k.table(around(r * .42, -sg * 1.9), .9, h=.42, tint=OLD, round_=True); t = around(r * .42, -sg * 1.9); jar(k, (t[0], .42, t[2]), 1.2, 0, 26.); mugs = [k.lathe([(0, 0), (.04, 0), (.045, .06), (.036, .06), (.03, .02), (0, .015)], 'wood', tint=OLD) for _ in ()]
        for d in (0, 2.2, 4.2):
            with k.at((t[0] + np.cos(d) * .78, 0, t[2] + np.sin(d) * .78), k.u(0, 90)): k.cushion(.46, .46, .13, 'quilt', k.pick([c, RUST, GREEN]), n=8)
        for u, h in ((-sg * 2.75, .5), (-sg * 2.35, .32), (-sg * 3.05, .28)): pot(k, around(r - .42, u), .2, h, k.u(0, 1) < .6)
        bundle(k, around(r - .35, -sg * .95), 1.7, .13, up_=True)
        for i in range(4): u = -sg * (1.45 + .22 * i); q = A(around(r - .28, u)); [None for _ in ()]; jarshelf(k, q, np.degrees(u) + 180) if i == 1 else None
    roomlight(k, FLOOR + 2.15, 3, .3, 40.)


def jarshelf(k, p, yaw, w=1.0, ys=(1.0, 1.5), n=5, lit=.0, d=.2):
    with k.at(p, yaw):
        for y in ys:
            k.board((-w / 2, y, 0), (w / 2, y, 0), d, .035, 'oldwood', tint=OLD); [k.line((x, y + .75, -.05), (x, y, d * .4), .008, n=2, tint=ROPE) for x in (-w / 2 + .05, w / 2 - .05)]
            for x in np.linspace(-w / 2 + .12, w / 2 - .12, n):
                if k.u(0, 1) < lit: jar(k, (x, y + .02, 0), k.u(.7, .95), 0, 0)
                elif k.u(0, 1) < .5: props.jar(k, (x, y + .02, 0), k.u(.045, .065), k.u(.1, .17), k.pick([hexc('6b7a5a'), hexc('8a6a44'), hexc('50605c')]), 'wood')
                else: pot(k, (x, y + .02, 0), .07, .13)


# ------------------------------------------------------------------ houses

NEST = [(1.1, 0), (2.0, .25), (2.45, .9), (2.55, 1.6), (2.25, 2.6), (1.6, 3.7), (.95, 4.7), (.45, 5.7), (.22, 6.6)]
BUN = [(3.5, 0), (4.0, .6), (4.15, 1.4), (3.85, 2.4), (3.0, 3.4), (1.8, 4.2), (.7, 4.7), (.35, 5.0)]


def willow(k, p, H, reach, r=.42, back=1.):
    """A living willow trained over since it was a sapling. Returns where its tip hangs."""
    x, z = reach; C = A([(p[0], WATER - 1.4, p[2]), (p[0] - x * .10 * back, DECK + H * .10, p[2] - z * .10 * back), (p[0] - x * .13 * back, DECK + H * .45, p[2] - z * .13 * back), (p[0] + x * .05, DECK + H * .80, p[2] + z * .05), (p[0] + x * .42, DECK + H * 1.0, p[2] + z * .42), (p[0] + x * .80, DECK + H * .98, p[2] + z * .80), (p[0] + x, DECK + H * .86, p[2] + z)]); k.limb(C, (r * 1.5, r * 1.1, r * .95, r * .8, r * .6, r * .38, r * .16), 12, tint=(.44, .42, .38)); k.pole(C[0], C[2], r)
    for i in range(7): a = TAU * i / 7 + k.u(-.2, .2); k.limb([C[0] + [0, 1.6, 0], C[0] + [np.cos(a) * r * 2.2, 1.1, np.sin(a) * r * 2.2], C[0] + [np.cos(a) * r * 4.2, .2, np.sin(a) * r * 4.2]], (r * .5, r * .34, r * .12), 7, tint=(.42, .40, .36))
    q = spline(C, 60); g = np.random.default_rng(k.seed())
    for i in range(int(H * 4.2)):                     # hanging withes with their leaves
        c = q[int(g.uniform(26, 58))]; a = g.uniform(0, TAU); o = g.uniform(.2, 1.5); L = g.uniform(1.6, H * .42); s_ = A([np.cos(a) * o, 0, np.sin(a) * o]); W = A([c, c + s_ * .5 + [0, .25, 0], c + s_ * .9 - [0, L * .3, 0], c + s_ - [0, L, 0]]); k.tube(W, (.018, .014, .009, .004), 'bark', 4, n=5, tint=(.44, .48, .30)); m = int(L / .17); T_ = spline(W, m + 2)[1:-1]; b = g.uniform(0, TAU, m); k.leaves(T_, np.stack([np.cos(b) * .55, np.full(m, -.8), np.sin(b) * .55], 1), np.stack([np.cos(b), np.full(m, .6), np.sin(b)], 1), g.uniform(.16, .28, m), .038, (.44, .52, .34), rows=3, sway=1.)
    for _ in range(int(H * .5)): c = q[int(g.uniform(8, 34))]; clump(k, c + g.normal(0, r * .5, 3) + [0, r * .4, 0], k.u(.15, .35))
    return C[-1]


def nest(k, name, kind, H, off, prof=NEST, scale=1.):
    """A house hung from a bent willow, its floor level with the walk and clear of it by a hand."""
    tip = willow(k, (off[0], 0, off[1]), H, (-off[0], -off[1])); b = Basket(k, A(prof) * scale, 30, (0, 0), y0=DECK, amp=.05); d = disc(0, 1.12, 1.16, .06); w = [disc(a * b.R, 1.75, .36) for a in (1.5, -1.5, 2.7)]; b.weave([d] + w, bands=((.18, RUST), (.55, GREEN))); b.ringdoor(d, name); [b.pane(v) for v in w]; top = A([b.mid(b.H)[0], DECK + b.H, b.mid(b.H)[1]]); b.plait(.10); b.plait(2.55, .07, RUST)
    k.lathe([(0, DECK - .5), (.5, DECK - .48), (1.0, DECK - .2), (1.15, DECK + .05)], 'reed', tint=REED, wob=.03); k.lash(top - [0, .1, 0], (0, 1, 0), .24, .5, tint=ROPE)
    for a in (0, 2.1, 4.2): k.line(top + [np.cos(a) * .1, 0, np.sin(a) * .1], tip, .045, n=3, tint=ROPE)
    k.lash(tip, (0, 1, 0), .16, .4, tint=ROPE); [k.tube([(np.cos(a) * .3, DECK - .4, np.sin(a) * .3), (np.cos(a) * .35, DECK - .9, np.sin(a) * .35)], (.02, .008), 'reed', 5, tint=REED, n=2) for a in np.arange(0, 6, .6)]
    k.board((-.6, DECK + .02, b.R + .3), (.6, DECK + .02, b.R + .3), 1.1, .05, 'oldwood', tint=OLD); k.slab((-.7, DECK - .15, b.R - .5), (.7, DECK + .04, b.R + 1.2), 'bridge'); home_in(k, float(b.rad(1.)) - .1, kind); jar(k, (.95, DECK + 2.45, b.R * .9), 1.2, 0, 18.); k.tube([(.75, DECK + 2.6, b.R * .78), (.95, DECK + 2.95, b.R * .92), (.95, DECK + 2.75, b.R * .92)], .02, 'bark', tint=OLD)
    return b


def stack(k, tiers, n=34):
    """Baskets piled one on another; each sits in the plaited rim of the one below."""
    y = 0.; B = []
    for i, (prof, lean) in enumerate(tiers): x, z = (B[-1][1] if B else (0, 0)); b = [Basket(k, prof, n - i * 6, lean, y0=DECK + y), None, (x, z)]; B.append(b); y += prof[-1][1] - .15; b[1] = (x + lean[0], z + lean[1])
    return B


def tier(k, prof, y, at, n, lean=(0, 0), wins=(), emit=.5, bands=((.2, RUST),), plaits=(.08,)):
    """An upper basket nobody but its owner climbs to: woven outside, lit windows."""
    with k.at((at[0], 0, at[1])):
        b = Basket(k, prof, n, lean, y0=y); w = [disc(a * b.R, h, r) for a, h, r in wins]; b.weave(w, room=False, bands=bands); [b.pane(v, emit) for v in w]; [b.plait(q, .08) for q in plaits]
    return b


@part
def home_a(k): b = nest(k, 'home_a', 0, 15.5, (-4.6, -3.0), scale=1.08)
@part
def home_b(k): b = nest(k, 'home_b', 1, 10.5, (3.4, -3.0), scale=.98)
@part
def home_d(k): b = nest(k, 'home_d', 2, 12.0, (3.8, -2.2))


def ground_basket(k, name, prof, n, wins, r_deck, lean=(0, 0), door=1.2, bands=((.2, RUST), (.6, GREEN)), front=1.9):
    deck(k, r_deck); b = Basket(k, prof, n, lean, y0=DECK); d = disc(0, door - .06, door, .06); w = [disc(a * b.R, h, r) for a, h, r in wins]; b.weave([d] + w, bands=bands); b.ringdoor(d, name); [b.pane(v) for v in w]; b.plait(.10, .11); return b


@part
def home_c(k):
    """Three on top of each other, for three sisters who do not speak even with their hands."""
    b = ground_basket(k, 'home_c', [(2.7, 0), (3.1, .7), (3.15, 1.6), (2.7, 2.6), (1.9, 3.2), (1.7, 3.4)], 30, [(1.2, 1.7, .34), (-1.3, 1.6, .36)], 4.4); y = DECK + 3.3
    tier(k, [(1.75, 0), (2.4, .7), (2.35, 1.6), (1.6, 2.6), (1.25, 2.9)], y, (.2, 0), 24, (.25, .1), [(.3, 1.3, .32), (-1.6, 1.2, .3)]); t = tier(k, [(1.3, 0), (1.85, .7), (1.75, 1.5), (1.0, 2.7), (.45, 3.6), (.25, 4.)], y + 2.8, (.45, .1), 18, (.5, -.1), [(-.3, 1.1, .3), (1.7, 1.2, .26)])
    with k.at((.45, 0, .1)): t.topknot(1.3)
    ladder(k, (-2.9, DECK, 1.6), (-2.0, y + .8, 1.0)); home_in(k, 2.85, 1)


def ladder(k, a, b, w=.5):
    a, b = A(a), A(b); d = unit(b - a); s_ = unit(np.cross(d, [d[2], 0, -d[0]] if abs(d[1]) < .99 else [1, 0, 0])); s_ = unit(np.cross([0, 1, 0], (b - a) * [1, 0, 1])) if np.linalg.norm((b - a) * [1, 0, 1]) > .1 else A([1., 0, 0])
    for q in (-1, 1): k.post(a + s_ * q * w / 2, b + s_ * q * w / 2 + d * .5, .04, solid=False, tint=OLD)
    for i in range(1, int(np.linalg.norm(b - a) / .32)): c = a + d * i * .32; k.tube([c - s_ * w * .62, c + s_ * w * .62], .028, 'bark', 6, tint=OLD, n=2)


@part
def home_e(k):
    b = ground_basket(k, 'home_e', A(BUN) * [.80, .92], 30, [(1.2, 1.5, .34), (-1.2, 1.5, .34), (2.6, 1.6, .3)], 4.6, (.3, .2)); b.topknot(1.4); y = DECK + 2.6
    t = tier(k, [(1.0, 0), (1.5, .6), (1.45, 1.3), (.8, 2.2), (.3, 3.0)], y, (-2.4, -1.3), 18, (-.3, -.2), [(-1.4, .9, .28)])
    with k.at((-2.4, 0, -1.3)): t.topknot(.9, .3); [k.post((x, WATER - 1, z), (x * .5, y + .1, z * .5), .1, tint=OLD) for x, z in ((-1.4, 0), (.2, -1.6), (.4, 1.4))]
    home_in(k, 3.0, 0)


@part
def loom_hall(k):
    """The great dome, where the town meets: woven once a generation, on the ribs of the one before."""
    prof = [(8.0, 0), (9.0, .9), (9.3, 2.2), (8.9, 4.0), (7.6, 6.2), (5.6, 8.2), (3.4, 9.7), (1.8, 10.5), (1.4, 10.9)]; deck(k, 11.2, posts=16); b = Basket(k, prof, 60, (.4, .3), .30, .075, .02, DECK); d = disc(0, 1.5, 1.65, .06); w = [disc(a * b.R, h, r) for a, h, r in ((.55, 2.0, .55), (-.55, 2.0, .55), (1.25, 2.0, .55), (-1.25, 2.0, .55), (2.0, 2.0, .5), (-2.0, 2.0, .5), (.3, 5.6, .6), (-.35, 5.5, .6), (1.1, 5.4, .55), (-1.1, 5.4, .55))]; b.weave([d] + w, bands=((.12, RUST), (.36, GREEN), (.62, RUST), (.8, PALE)))
    b.ringdoor(d, 'loom_hall'); [b.pane(v) for v in w]; b.plait(.1, .16); b.plait(3.6, .14, RUST); b.plait(7.4, .12); b.plait(10.85, .14, RUST)
    # the lantern on top: a small open basket with a hundred lights in it
    x, z = b.mid(b.H)
    with k.at((x, 0, z)):
        for i in range(16): u = TAU * i / 16; k.tube([around(1.35, u)[:1] + (DECK + 10.8,) + around(1.35, u)[2:], (1.75 * np.sin(u + .3), DECK + 11.8, 1.75 * np.cos(u + .3)), (1.0 * np.sin(u + .7), DECK + 13.2, 1.0 * np.cos(u + .7)), (.15 * np.sin(u + 1.), DECK + 14.4, .15 * np.cos(u + 1.))], .05, 'bark', 6, tint=OLD); k.tube([around(1.35, u)[:1] + (DECK + 10.8,) + around(1.35, u)[2:], (1.75 * np.sin(u - .3), DECK + 11.8, 1.75 * np.cos(u - .3)), (1.0 * np.sin(u - .7), DECK + 13.2, 1.0 * np.cos(u - .7)), (.15 * np.sin(u - 1.), DECK + 14.4, .15 * np.cos(u - 1.))], .035, 'reed', 5, tint=RUST)
        for i in range(9): a = i * 2.4; jar(k, (np.cos(a) * .8 * (i / 9) ** .5, DECK + 11.5 + .2 * (i % 4), np.sin(a) * .8 * (i / 9) ** .5), 2.0, .6, 0)
        k.lamp((0, DECK + 11.9, 0), GLOW, 260, size=.8); k.lash((0, DECK + 14.3, 0), (0, 1, 0), .16, .4, tint=ROPE); [k.tube([(0, DECK + 14.3, 0), (np.cos(a) * .3, DECK + 15.1, np.sin(a) * .3), (np.cos(a) * .7, DECK + 15.7 + .3 * np.sin(a * 5), np.sin(a) * .7)], (.03, .02, .006), 'reed', 5, tint=REED) for a in np.arange(0, 6.2, .5)]
    # eaves: a skirt of thatch over the windows
    skirt(k, b, 3.55, 1.0, 90)
    r = 8.7; floor(k, r)
    with k.at((0, FLOOR, 0)):
        # the great web: a standing loom as wide as a house, the town's own story half woven on it
        with k.at((0, 0, -3.2)):
            for sx in (-1, 1): k.post((sx * 2.9, 0, 0), (sx * 2.7, 4.9, -.2), .16, tint=OLD); k.post((sx * 2.9, 0, 1.2), (sx * 2.8, 1.9, 0), .09, tint=OLD, solid=False)
            for y, rr in ((.45, .13), (4.7, .13), (2.6, .05)): k.tube([(-3.2, y, -.05), (3.2, y, -.05)], rr, 'bark', 9, tint=OLD)
            for x in np.linspace(-2.5, 2.5, 64): k.tube([(x, .5, .08), (x * .985, 4.7, -.04)], .007, 'linen', 4, n=2, tint=(.52, .49, .4))
            for i, (x0, x1, t) in enumerate(((-2.5, -1.1, RUST), (-1.1, .5, (.36, .42, .48)), (.5, 1.6, GREEN), (1.6, 2.5, PALE))): top = 1.9 + .9 * np.sin(i * 1.9 + .6); g, q = np.meshgrid(np.linspace(x0, x1, 9), np.linspace(.5, top, 13)); k.sheet(np.stack([g, q + (q > top - .2) * .14 * np.sin(g * 6), .10 - (q - .5) * .028], -1), 'quilt', tint=t, thick=.03)
            k.box((-3, 0, -.4), (3, 4.9, .3)); [bundle(k, (x, 0, .7), .9, .10, up_=True, tint=t) for x, t in ((-3.5, RUST), (-3.2, GREEN), (3.5, PALE))]
        loom(k, (5.4, 0, -2.2), -60); loom(k, (-5.5, 0, -2.0), 62); loom(k, (6.6, 0, 1.6), -100, 1.3); loom(k, (-6.5, 0, 1.8), 100, 1.3)
        k.rugged((0, 0, 1.6), 4.6, 4.6, 0, 'quilt', (.46, .42, .36), round_=True)
        for i in range(10):
            a = TAU * i / 10 + .3; p = (np.sin(a) * 2.7, 0, 1.6 + np.cos(a) * 2.7)
            if p[2] > 3.6: continue
            with k.at(p, np.degrees(a)): k.cushion(.55, .55, .16, 'quilt', k.pick([RUST, GREEN, PALE, (.4, .42, .5)]), n=9)
            if i % 2: pot(k, (np.sin(a) * 2.1, 0, 1.6 + np.cos(a) * 2.1), .18, .24)
        for u in (2.2, 2.45, -2.3, -2.55, np.pi, 1.85, -1.9): pot(k, around(7.6, u), k.u(.3, .5), k.u(.4, .9), k.u(0, 1) < .5); 
        for i in range(12): a = TAU * i / 12; rr = 4.3; p = A(around(rr, a)); k.line(p + [0, 6.1 + .2 * (i % 3), 0], p * .5 + [0, 9., 0], .012, n=2, tint=ROPE); jar(k, p + [0, 5.2 + .5 * (i % 3), 0], 2.1, .4, 34.)
    roomlight(k, FLOOR + 3.9, 7, 1.0, 185., 4.); [k.lamp((np.sin(a) * 6, FLOOR + 1.9, np.cos(a) * 6), WARM, 52, size=.5) for a in (.9, 2.4, 3.9, 5.4)]
    with k.at((-4.0, 0, 9.4)): post_sign(k, 'The Loom Hall', 1.9)


def skirt(k, b, y, L, n):
    """Thatch: bundles laid over one another, hanging from a braid."""
    for row, (dy, ln) in enumerate(((-.12, L), (.18, L * .9))):
        for i in range(n):
            u = TAU * (i + .5 * row + k.u(-.3, .3)) / n; p = b.shell(np.array([u]), np.array([y + dy]), .04)[0]; o = A([np.sin(u), 0, np.cos(u)]); q = A([o[2], 0, -o[0]]); l = ln * k.u(.75, 1.15); W = TAU * float(b.rad(y)) / n * .72; C = np.vstack([b.shell(np.array([u]), np.array([max(y + dy - l * t, .1)]), .05 + .30 * t + .05 * row) for t in (0, .5, 1)])
            k.sweep(C, [[(-W * a, -.02), (-W * .5 * a, .05), (0, .075), (W * .5 * a, .05), (W * a, -.02)] for a in (.75, .95, 1.05)], 'reed', o, tint=A(k.pick([REED, REED, GREY, PALE])) * k.u(.72, 1.1), caps=False, closed=False, flip=None)


def post_sign(k, name, w=1.6, h=.68):
    """Hung low between two stakes, at the height of the eyes."""
    w *= 1.25
    for x in (-w / 2 - .12, w / 2 + .12): k.post((x, WATER - .6, 0), (x, DECK + 2.0, 0), .06, tint=OLD)
    k.tube([(-w / 2 - .3, DECK + 1.95, 0), (w / 2 + .3, DECK + 1.92, 0)], .045, 'bark', 7, tint=OLD); k.sign((0, DECK + 1.45, 0), 0, w, h, name, .22); jar(k, (w / 2 + .12, DECK + 2.02, 0), 1.2, 0, 14.)


@part
def eel_house(k):
    """An eel trap, long as three boats: you go in at the mouth, and the best table is at the far end, as it is for the eels."""
    Z = 9.; prof = PchipInterpolator([-Z, -8.2, -6.5, -3, 1.5, 4.5, 6.2, 7.2], [.5, 1.7, 2.45, 2.75, 2.9, 2.5, 2.2, 2.75]); n, row, amp = 40, .26, .06; cy = DECK + 1.75; sd = k.seed(); lift = lambda z: .35 * S(3, 7.2, z) + .7 * S(-6, -9, z)
    def f(off, wv=1.):
        def g(u, z):
            i = np.floor(z / row + 1e-6); q = z / row - i; w = amp * (np.sin(n / 2 * u + np.pi * i) * np.sin(np.pi * np.clip(q, 0, 1)) ** .6 + .5 * np.sin(np.pi * np.clip(q, 0, 1)) - .3); r = prof(z) * (1 + .02 * noise3(np.stack([np.sin(u), z * .3, np.cos(u)], -1).reshape(-1, 3), sd, 1.2).reshape(np.shape(u))) + off + w * wv; return np.stack([r * np.sin(u), cy + lift(z) + r * np.cos(u) * .95, z], -1)
        return g
    rows = np.arange(-Z, 7.2, row); zl = np.sort(np.r_[rows, rows[:-1] + row * .34, rows[:-1] + row * .66]); g = np.random.default_rng(4); T_ = A([STRAWS[g.integers(5)] if i % 9 else RUST for i in range(len(rows) + 1)]) * g.uniform(.8, 1.12, (len(rows) + 1, 1)); tone = lambda P, u, z: np.clip(T_[np.clip(((z + Z) / row - .02).astype(int), 0, len(rows))] * (.95 + .15 * noise3(P, 2, .7))[:, None], 0, 1); ul = np.linspace(-np.pi, np.pi, n * 2 + 1)
    wins = [disc(a * 2.7, z, .36) for a, z in ((1.25, 2.6), (-1.25, 2.6), (1.25, -.6), (-1.25, -.6), (1.25, -4.), (-1.25, -4.))]
    k.axis = A([0, 0, 0]); uv = lambda u, z: np.stack([z * 1.4, u * 2.7], -1)
    for fn, ins, rowsl in ((f(0.), False, zl), (f(-.16, -.5), True, rows)):
        q, z = np.meshgrid(ul, rowsl); P = fn(q, z).reshape(-1, 3); F = quads(len(rowsl), len(ul)); s_ = q * 2.7; alive = np.ones(len(F), bool)
        for w in wins: alive &= (w(s_, z).ravel()[F].mean(1) > 0)
        F = F[alive]; N = P[F].mean(1) - np.stack([0 * F[:, 0], np.full(len(F), cy), P[F].mean(1)[:, 2]], 1); a = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); fl = (a * N).sum() < 0
        k.add(P, F, uv(q, z).reshape(-1, 2), 'reed', tone(P, q.ravel(), z.ravel()) * (1.1 if ins else 1.), flip=bool(fl != ins), crease=60., shift=False)
    P = f(0., 0.)(*np.meshgrid(np.linspace(-np.pi, np.pi, 17), np.linspace(-Z, 7.2, 12))); 
    for w in wins: hoop(k, lambda s_, z: f(.05, 0.)(s_ / 2.7, z), w, .055, PALE); L = A(w.line); c = L[:-1].mean(0); Q = np.vstack([[c], L]); R_ = f(-.05, 0.)(Q[:, 0] / 2.7, Q[:, 1]); [k.add(R_, np.stack([np.zeros(24, int), np.arange(1, 25), np.arange(2, 26)], 1), Q, 'parchment', (.5, .56, .42), emit=.35, flip=fl, crease=80.) for fl in (False, True)]; V = np.vstack([c + (L - c) * .90, c + (L - c) * 1.35, c + (L - c) * 1.8]); m = len(L); O_ = np.vstack([f(o_, -.5)(q_[:, 0] / 2.7, q_[:, 1]) for o_, q_ in zip((-.17, -.27, -.20), np.split(V, 3))]); [k.add(O_, np.array([t for j in range(2) for i in range(m) for q_ in [(i + j * m, (i + 1) % m + j * m, (i + 1) % m + (j + 1) * m, i + (j + 1) * m)] for t in (q_[:3], (q_[0], q_[2], q_[3]))]), V, 'reed', PALE, flip=fl, crease=80.) for fl in (False, True)]      # a plaited collar over the cut ends
    for z in (-7.4, -4.8, -2.2, .4, 3.0, 5.4):                                                  # hoops, and the legs it stands on
        u = np.linspace(0, TAU, 41); k.tube(f(.07, 0.)(u, np.full(41, z)), .075, 'bark', 7, n=41, tint=A(OLD) * .9, caps=False)
        for sg in (-1, 1): k.post((sg * 2.2, WATER - 1.2, z), (sg * float(prof(z)) * .98, cy + float(lift(z)) + .2, z), .13, tint=OLD)
    u = np.linspace(0, TAU, 61); [k.tube(f(.0 + .05 * np.sin(j * 2.1), 0.)(u, np.full(61, 7.2 + .05 * np.cos(j * 2.1))), .07, 'reed', 6, n=61, tint=t, caps=False) for j, t in enumerate((RUST, PALE, REED))]
    # the mouth: a funnel of bent osiers leading in
    for i in range(34):
        a = TAU * i / 34; o = A([np.sin(a), np.cos(a) * .95, 0]); c = A([0, cy, 0]); r0 = float(prof(7.2))
        if np.cos(a) < -.35: continue
        k.tube([c + [0, .35, 0] + o * r0 + [0, 0, 7.2], c + [0, .15, 0] + o * 1.95 + [0, 0, 6.0], c + [0, .1, 0] + o * 1.80 + [0, 0, 5.0]], (.035, .03, .012), 'reed', 5, tint=A(k.pick(STRAWS)))
    class Shell:
        M = k.M.copy()
        def inside(s, P): q = (P - s.M[:3, 3]) @ s.M[:3, :3]; return (np.hypot(q[:, 0], (q[:, 1] - cy - lift(q[:, 2])) / .95) < prof(np.clip(q[:, 2], -Z, 7.2)) - .08) & (np.abs(q[:, 2]) < 7.)
    k.shells[k.house] = Shell(); y = FLOOR
    k.boards(lambda x, z: abs(x) < np.sqrt(max((prof(z) - .15) ** 2 - ((cy + lift(z) - y) / .95) ** 2, 0)), (-3, -8.4), (3, 7.6), y, .3, 'oldwood', OLD, 'z', .05, step=2.); k.slab((-2.3, y - .3, -8.6), (2.3, y, 8.), 'carpet'); [k.rugged((0, y, z), 1.3, 2.5, 0, 'matting', (.52, .5, .44)) for z in (4.6, 1.9)]
    for sg in (-1, 1): k.solid([(sg * 2.35, y - .2, -8.4), (sg * 2.35, y - .2, 6.8), (sg * 2.75, y + 1.6, 6.8), (sg * 2.75, y + 1.6, -8.4)], [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]], 'straw')
    k.solid([(-2.4, y, -8.3), (2.4, y, -8.3), (2.4, y + 3, -8.3), (-2.4, y + 3, -8.3)], [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]], 'straw')
    with k.at((0, y, 0)):
        k.counter((0, 0, -.55), 2.6, .55, 1.0, 0, 'oldwood', OLD, front='reed')
        for x in (-.8, .75): eelplate(k, (x, 1.03, -.5)); jar(k, (0, 1.03, -.6), 1.4, 0, 40.)
        for z, sg in ((3.2, 1), (3.5, -1), (1.2, 1)): k.table((sg * 1.35, 0, z), .85, h=.72, tint=OLD, round_=True); k.stool((sg * 1.35, 0, z + .75), tint=OLD); k.stool((sg * .75, 0, z - .45), tint=OLD); jar(k, (sg * 1.35 + .2, .72, z), 1.0, 0, 22.); eelplate(k, (sg * 1.35 - .12, .72, z + .1), .7)
        for i, z in enumerate(np.arange(-7., -1.4, .62)): k.tube([(-1.6, 2.55, z), (1.6, 2.55, z)], .03, 'bark', 6, tint=OLD, n=2); [k.tube([(x, 2.53, z), (x + .02, 2.2, z + .02), (x - .02, 1.75, z - .03), (x + .02, 1.55, z)], (.012, .035, .03, .008), 'leather', 6, tint=(.30, .32, .30)) for x in np.arange(-1.3, 1.35, .33) + k.u(-.08, .08) if abs(x) > .45]
        for x, z in ((-1.7, -3.4), (1.7, -3.), (-1.6, -5.6), (1.6, -5.2), (1.5, -6.6)): k.barrel((x, 0, z), .32, .8, tint=OLD, hoop='reed')
        [trap(k, (x, .1, z), k.u(0, 360)) for x, z in ((-1.2, -6.9), (.7, -7.3))]
    for z, p in ((4.2, 45.), (1.4, 60.), (-2.4, 50.), (-5.6, 34.)): jar(k, (.0, y + 2.35, z), 1.8, .9, p); k.lamp((0, y + 2., z + .3), WARM, p * .7, size=.4)
    walk(k, [(0, DECK, 7.2), (0, DECK, 9.6)], 3.4, (0, 0), 0)
    with k.at((-3.4, 0, 8.6)): post_sign(k, 'The Eel House', 1.7)


def eelplate(k, p, s=1.):
    with k.at(p, k.u(0, 360), scale=s): k.lathe([(0, 0), (.13, .005), (.17, .025), (.15, .025), (0, .015)], 'glaze', tint=hexc('5d6a5c')); a = np.linspace(0, 9, 14); k.tube(np.stack([np.cos(a) * (.10 - a * .008), np.full(14, .04), np.sin(a) * (.10 - a * .008)], 1), .018, 'leather', 6, tint=(.42, .34, .26))


def trap(k, p, yaw=0., s=1.):
    """An eel trap for eels: a long bottle of osier."""
    with k.at(p, yaw, 90, scale=s):
        for i in range(12): a = TAU * i / 12; k.tube([(np.cos(a) * r, y, np.sin(a) * r) for r, y in ((.05, 0), (.17, .25), (.20, .7), (.12, 1.05), (.2, 1.25))], .010, 'reed', 4, tint=k.pick(STRAWS), n=6)
        for y, r in ((.2, .16), (.45, .195), (.72, .2), (1.02, .13), (1.24, .2)): k.tube([(np.cos(t) * r, y, np.sin(t) * r) for t in np.linspace(0, TAU, 13)], .014, 'reed', 5, n=13, tint=RUST, caps=False)


@part
def soft_landing(k):
    """The inn: three gourds piled up, a stair of rope and plank winding up outside them to the balcony where nobody has ever dropped a cup."""
    prof = [(4.6, 0), (5.3, .8), (5.4, 2.0), (4.8, 3.4), (3.4, 4.5), (2.7, 4.9)]; b = ground_basket(k, 'soft_landing', prof, 44, [(.75, 1.7, .42), (-.75, 1.7, .42), (1.5, 1.7, .42), (-1.5, 1.7, .42), (2.4, 1.8, .4)], 7.3, door=1.25); y = DECK + 4.75; b.plait(4.3, .12, RUST)
    t1 = tier(k, [(2.7, 0), (3.6, .8), (3.55, 1.9), (2.5, 3.2), (1.8, 3.7)], y, (.3, -.2), 34, (.3, 0), [(.2, 1.6, .5), (-1., 1.5, .4), (1.4, 1.5, .4), (2.6, 1.6, .4)], plaits=(.08, 3.55)); t2 = tier(k, [(1.8, 0), (2.5, .8), (2.4, 1.7), (1.5, 3.0), (.7, 4.0), (.35, 4.6)], y + 3.55, (.6, -.2), 24, (.6, -.3), [(-.2, 1.3, .38), (1.3, 1.3, .34), (-1.7, 1.3, .34)])
    with k.at((.6, 0, -.2)): t2.topknot(1.7, .5)
    # the winding walk up to the balcony round the middle gourd
    a = np.linspace(.55, .55 + 3.9, 26); r = np.linspace(6.1, 4.7, 26); walk(k, np.stack([np.sin(a) * r, np.linspace(DECK, y - .1, 26), np.cos(a) * r], 1), 1.35, (1, 0) if False else (0, 1), .5, posts=2.6, moss=False)
    g = np.linspace(.55 + 3.9 - .1, .55 + 3.9 + 3.1, 20); walk(k, np.stack([.3 + np.sin(g) * 4.6, np.full(20, y - .1), -.2 + np.cos(g) * 4.6], 1), 1.5, (0, 1), .5, posts=2.4)
    floor(k, 4.9)
    with k.at((0, FLOOR, 0)):
        k.counter((0, 0, -1.0), 2.6, .55, 1.0, 0, 'oldwood', OLD, front='reed'); jar(k, (.9, 1.03, -1.), 1.4, 0, 40.); props.openbook(k, (-.3, 1.035, -.95), 180)
        for u, v in ((1.15, 1.95), (2.15, 2.95), (-1.2, -2.0), (-2.2, -3.0)): hammock(k, A(around(4.7, u)) + [0, 1.6, 0], A(around(4.7, v)) + [0, 1.6, 0], k.pick([GREEN, RUST, (.42, .44, .54), PALE]))
        for x, z in ((2.0, 1.9), (-2.1, 1.8)): k.table((x, 0, z), 1.0, h=.42, tint=OLD, round_=True); jar(k, (x, .42, z), 1.2, 0, 26.); [cush(k, (x + np.cos(d) * .85, 0, z + np.sin(d) * .85)) for d in (0.3, 1.9, 3.5, 5.)]
        k.rugged((0, 0, 2.2), 1.4, 2.2, 0, 'quilt', RUST); [pot(k, around(4.3, u), .25, .4, True) for u in (np.pi, 2.9, -2.9)]; jarshelf(k, A(around(4.45, np.pi)) * [1, 0, 1], 0, 1.6, (1.1, 1.6), 7, .4)
    roomlight(k, FLOOR + 2.7, 6, .8, 130., 1.7)
    with k.at((3.4, 0, 6.5)): post_sign(k, 'The Soft Landing', 1.9)


def cush(k, p):
    with k.at(p, k.u(0, 90)): k.cushion(.46, .46, .13, 'quilt', k.pick([RUST, GREEN, PALE, (.42, .44, .54)]), n=8)


@part
def rush_sole(k):
    """Soft boots and cloaks. A low bun under a hat of thatch, felt drying all round it like washing."""
    b = ground_basket(k, 'rush_sole', A(BUN) * [.98, 1.], 38, [(1.0, 1.6, .38), (-1.0, 1.6, .38), (2.2, 1.6, .34)], 5.8); skirt(k, b, 3.0, 1.15, 44); skirt(k, b, 4.0, 1.1, 26); b.topknot(1.2, .4); floor(k, 3.75)
    with k.at((0, FLOOR, 0)):
        k.counter((0, 0, -.8), 2.0, .5, .9, 0, 'oldwood', OLD, front='reed'); jar(k, (.7, .93, -.8), 1.3, 0, 36.)
        for u in (2.4, np.pi, -2.4): bootrack(k, around(3.45, u), np.degrees(u) + 180)
        for u in (1.45, -1.45): cloak(k, A(around(3.3, u)), np.degrees(u) + 180, k.pick([GREEN, (.36, .38, .36)])); cloak(k, A(around(3.3, u * 1.22)), np.degrees(u * 1.22) + 180, k.pick([RUST, (.44, .42, .36)]))
        k.bench((1.7, 0, 1.4), 1.2, 60, tint=OLD); k.rugged((0, 0, 1.4), 1.3, 1.8, 0, 'quilt', GREEN); pot(k, (-1.9, 0, 1.5), .26, .4); bundle(k, (-2.4, 0, .8), 1.4, .12, up_=True)
    roomlight(k, FLOOR + 2.3, 5, .6, 90., 1.2)
    for u in (.95, -1.05):                              # felt soles pegged out
        p = A(around(5.3, u)); q = A(around(5.3, u * 1.55)); [k.post(v + [0, WATER - 1, 0], v + [0, DECK + 1.9, 0], .05, tint=OLD) for v in (p, q)]; L = k.line(p + [0, DECK + 1.8, 0], q + [0, DECK + 1.8, 0], .014, .15, n=12, tint=ROPE)
        for c in L[1:-1:2]: k.sheet(np.stack([np.stack([c + [x * .5 * unit(q - p)[0], -y, x * .5 * unit(q - p)[2]] for x in (-.16, 0, .16)]) for y in (0, .2, .42)]), 'fleece', tint=k.pick([(.36, .38, .32), (.42, .36, .28), (.30, .32, .32)]), thick=.02)
    with k.at((-2.6, 0, 5.2)): post_sign(k, 'Rush & Sole', 1.5)


def bootrack(k, p, yaw):
    with k.at(p, yaw):
        for x in (-.7, .7): k.post((x, 0, 0), (x, 1.75, 0), .04, tint=OLD)
        for y in (.25, .75, 1.25):
            k.board((-.8, y, 0), (.8, y, 0), .28, .03, 'oldwood', tint=OLD)
            for x in np.arange(-.6, .65, .3):
                t = k.pick([(.34, .36, .30), (.42, .34, .26), (.30, .30, .32), (.44, .40, .32)])
                for d in (-.055, .055): k.tube([(x + d, y + .06, .13), (x + d, y + .075, .02), (x + d, y + .10, -.06), (x + d, y + .24, -.07), (x + d, y + .34, -.07)], (.035, .045, .05, .045, .052), 'fleece', 8, tint=t, up=(1, 0, 0))
        k.box((-.8, 0, -.15), (.8, 1.6, .15))


def cloak(k, p, yaw, tint):
    with k.at(p, yaw):
        k.tube([(-.24, 1.72, 0), (0, 1.82, 0), (.24, 1.72, 0)], .018, 'bark', 5, tint=OLD); k.line((0, 1.82, 0), (0, 2.5, -.1), .008, n=2, tint=ROPE); a = np.linspace(-np.pi * .95, np.pi * .95, 21); y = np.linspace(1.74, .35, 8); r = np.interp(y, [.35, 1.2, 1.6, 1.74], [.36, .29, .24, .10]); k.sheet(np.stack([np.stack([rr * np.sin(a) * (1 + .07 * np.sin(a * 6)) * 1.15, np.full(21, q), rr * -np.cos(a) * .6 * (1 + .09 * np.sin(a * 6 + 1)) * -1], 1) for rr, q in zip(r, y)]), 'reed' if tint[0] > .4 else 'fleece', tint=tint, thick=.02)


@part
def glow_jars(k):
    """Dob's: a tall gourd pricked all over with holes, and a light in every one."""
    holes = [(u + (j % 2) * .22, 3.1 + j * .72, .16) for j in range(7) for u in np.arange(-2.9, 3.0, .45)]; prof = [(3.0, 0), (3.6, .8), (3.7, 1.9), (3.3, 3.2), (2.5, 4.6), (1.75, 6.2), (1.35, 7.8), (.95, 9.2), (.4, 10.2)]; b = ground_basket(k, 'glow_jars', prof, 36, [(1.1, 1.7, .4), (-1.1, 1.7, .4)], 5.3, (-1.0, .4), bands=((.2, GREEN), (.42, GREEN), (.7, GREEN))); b.topknot(1.1, .3); floor(k, 3.4)
    for u, y, r in holes:
        q = b.shell(np.array([u]), np.array([y]), .05)[0]
        if y < 8.2:
            with k.at(q, np.degrees(u)): k.lathe([(.11, -.02), (.135, .02), (.11, .05)], 'reed', tint=RUST, squash=lambda P: P[..., [0, 2, 1]]); k.ball((0, 0, .0), (.105, .105, .06), 'glaze', 2, k.pick([(.44, .60, .42), (.50, .60, .34), (.36, .60, .50)]), emit=.85)
    for y in (3.6, 5.4, 7.2): [k.lamp(b.shell(np.array([u]), np.array([y]), .5)[0], GLOW, 13, size=.3) for u in (0, 2.1, 4.2)]
    with k.at((0, FLOOR, 0)):
        k.counter((0, 0, -.6), 1.8, .5, .95, 0, 'oldwood', OLD, front='reed'); [jar(k, (x, .98, -.6), k.u(1., 1.5), 0, 14.) for x in (-.6, -.25, .15, .6)]
        for u in (2.2, 2.75, -2.75, -2.2, 1.7, -1.7): jarshelf(k, around(3.15, u), np.degrees(u) + 180, 1.2, (.6, 1.1, 1.6, 2.1), 6, .75); k.lamp(A(around(2.6, u)) + [0, 1.4, 0], GLOW, 16, size=.4)
        k.lathe([(0, 0), (.5, 0), (.62, .3), (.6, .65), (.5, .72), (.46, .66)], 'glaze', tint=hexc('3a4a44'), squash=lambda P: P + [1.8, 0, .9]); k.lathe([(0, .62), (.5, .62)], 'wax', tint=(.4, .62, .44), emit=.8, squash=lambda P: P + [1.8, 0, .9], flip=False); k.box((1.2, 0, .3), (2.4, .7, 1.5))
    roomlight(k, FLOOR + 2.5, 5, .55, 70., 3.)
    with k.at((2.8, 0, 4.7)): post_sign(k, 'The Glow Jars', 1.6)


@part
def belfry(k):
    """The Empty Belfry: a tall cage of lashed poles with the sky showing through, leaning since the night it lost its bell. A stair winds up inside."""
    H = 17.5; lean = A([3.6, 0, -1.0]); c = lambda y: lean * (np.clip(y / H, 0, 1.2) ** 1.25); rad = PchipInterpolator([0, 4, 9, 13.5, 15.4, 17.5, 20.], [3.6, 2.9, 2.45, 2.55, 2.9, 2.6, .2]); deck(k, 6.2, posts=12); n = 15; P = lambda u, y, o=0.: c(y) + A([np.sin(u) * (rad(y) + o), DECK + y, np.cos(u) * (rad(y) + o)])
    for i in range(n):
        u0 = TAU * (i + .5) / n
        for sg, r in ((1, .085), (-1, .07)):
            y = np.linspace(-.3, 20., 17); a = u0 + sg * y * .115; q = A([P(v, w, .04 * sg) for v, w in zip(a, y)]); ok = [not (w < 2.6 and abs((v + np.pi) % TAU - np.pi) * 3.4 < 1.15) for v, w in zip(a, y)]; q = q[np.argmin(ok) if False else int(np.max(np.r_[-1, np.flatnonzero(~A(ok).astype(bool))])) + 1:]; k.tube(q, np.linspace(r, r * .55, len(q)), 'oldwood', 7, tint=A(OLD) * k.u(.75, 1.1), n=len(q)) if len(q) > 1 else None
    for y in (3.0, 5.6, 8.2, 10.8, 13.2, 15.3, 17.3): u = np.linspace(0, TAU, 33); [k.tube(A([P(v, y + .05 * np.sin(v * 9 + j * 2), .08) for v in u]), .06, 'reed', 6, n=33, tint=t, caps=False) for j, t in enumerate((RUST, REED))]; [k.lash(P(TAU * i / 5, y, .05), (0, 1, 0), .13, .22, tint=ROPE) for i in range(5)]
    for i in range(26):                              # what is left of its weaving: tatters
        u, y = k.u(0, TAU), k.u(2.8, 13.); w = k.u(.5, 1.3); h = k.u(.5, 1.6); nu, nv = 9, 5; k.sheet(np.stack([np.stack([P(u + w * a / 2.6, y + h * b * (1 + .3 * np.sin(a * 9 + i)), .05 + .03 * np.sin(a * 20 + b * np.pi * 4)) for a in np.linspace(0, 1, nu)]) for b in np.linspace(0, 1, nv)]), 'basket', tint=A(k.pick([REED, GREY, GREY])) * .9, thick=.03)
    # the cap: the thatch hat with its hole
    for row, (y, L) in enumerate(((17.4, 1.5), (18.4, 1.3), (19.2, 1.2))):
        for i in range(26 - row * 6): u = TAU * (i + .5 * row) / (26 - row * 6); a = P(u, y + .3, .1); o = A([np.sin(u), 0, np.cos(u)]); W = .3; k.sweep([a, a + o * .4 - [0, .5, 0], a + o * .75 - [0, L, 0]], [[(-W * q, -.02), (0, .08), (W * q, -.02)] for q in (.7, 1, 1.1)], 'reed', o, tint=A(k.pick([REED, GREY, PALE])) * k.u(.7, 1.05), caps=False, closed=False, flip=None) if not (row == 0 and 5 < i < 9) else None
    # the yoke that held Old Merrow, and nothing in it
    a, b = P(1.2, 17.8), P(1.2 + np.pi, 17.8); k.post(a, b, .17, solid=False, tint=(.36, .33, .30)); m = (a + b) / 2; [k.tube([m + d, m + d - [0, .5, 0], m + d * 1.6 - [0, .75, 0]], .05, 'iron', 6, tint=(.40, .34, .28)) for d in (unit(b - a) * .35, unit(a - b) * .35)]; k.line(m - [0, .1, 0], m - [0, 1.7, 0], .035, n=4, tint=ROPE); k.spot('yoke', m - [0, .2, 0])
    # the stair
    A0 = -.9; turns = 2.12; Y1 = 11.4 - DECK - .05; t = np.linspace(0, 1, 90); path = A([c(v * Y1) + A([np.sin(A0 + v * turns * TAU) * (rad(v * Y1) - .85), DECK + v * Y1, np.cos(A0 + v * turns * TAU) * (rad(v * Y1) - .85)]) for v in t]); ns = int(Y1 / .20)
    for i in range(ns): v = (i + 1) / ns; y = v * Y1; a = A0 + v * turns * TAU; o = A([np.sin(a), 0, np.cos(a)]); p = c(y) + [0, DECK + y - .03, 0]; k.board(p + o * (rad(y) - 1.5), p + o * (rad(y) - .1), .36, .055, 'oldwood', tint=A(OLD) * k.u(.8, 1.15), step=1., cross=0); 
    for i in range(0, ns, 4): v = (i + 1) / ns; y = v * Y1; a = A0 + v * turns * TAU; o = A([np.sin(a), 0, np.cos(a)]); p = c(y) + [0, DECK + y, 0] + o * (rad(y) - 1.45); k.tube([p, p + [0, 1., 0]], .028, 'bark', 5, tint=OLD, n=2); q = p + [0, .95, 0]; k.line(prev, q, .018, .08, n=6, tint=ROPE) if i else None; prev = q
    k.ramp(path, 1.35, 'bridge'); y = Y1 + .02; k.solid(np.stack([path + [0, 0, 0], path + [0, 1.1, 0]], 1) + np.stack([A([c(v * Y1)[0] - p[0], 0, c(v * Y1)[2] - p[2]]) for v, p in zip(t, path)])[:, None] * .42, np.vstack([quads(90, 2), quads(90, 2)[:, ::-1]]), 'wood')
    lx, lz = c(Y1)[[0, 2]]; end = A0 + turns * TAU; gap = lambda x, z: not (abs((np.arctan2(x, z) - end + 1.0 + np.pi) % TAU - np.pi) < 1.0 and np.hypot(x, z) > .8)
    with k.at((lx, 0, lz)):
        k.boards(lambda x, z: np.hypot(x, z) < 2.5 and gap(x, z), (-2.6, -2.6), (2.6, 2.6), 11.4, .26, 'oldwood', OLD, 'x', .06, step=1.2); q = ring(24, 2.5, 11.4); an = np.arctan2(q[:, 0], q[:, 2]); F = [[i, 24, (i + 1) % 24] for i in range(24) if gap(*(q[i, [0, 2]] * .98 + q[(i + 1) % 24, [0, 2]] * .02))]; k.solid(np.vstack([q, [[0, 11.4, 0]]]), F + [f[::-1] for f in F], 'bridge'); jar(k, (.5, 11.4, -1.5), 1.3, 0, 22.)
        for i in range(24): a_, b_ = q[i], q[(i + 1) % 24]; k.solid([a_, b_, b_ + [0, 1.2, 0], a_ + [0, 1.2, 0]], [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]], 'wood')
    broom(k, A([1.9, DECK, 2.9])); [jar(k, P(u, y, -.3), 1.4, .5, 18.) for u, y in ((0.6, 2.7), (-.6, 2.7), (2, 6), (4, 9), (1, 11.5))]
    with k.at((-3.0, 0, 5.3)): post_sign(k, 'The Belfry', 1.4)


def broom(k, p):
    with k.at(p, 20, 0, 8): k.tube([(0, .3, 0), (0, 1.5, 0)], .016, 'bark', 5, tint=OLD, n=2); [k.tube([(0, .42, 0), (np.cos(a) * .09, .02, np.sin(a) * .09)], (.012, .006), 'reed', 4, tint=REED, n=2) for a in np.arange(0, 6.2, .3)]


# ------------------------------------------------------------------ pool, walks, water

@part
def water(k):
    """The walks, the Bell Pool, the ferry, and everything that grows."""
    ringr = 12.6; a = np.linspace(0, TAU, 73); wav = lambda t: DECK + 0 * t; C = np.stack([np.sin(a) * ringr, wav(a), np.cos(a) * ringr], 1); walk(k, C, 2.5, (1, 0), .30, loop=True, posts=3.3)
    walk(k, [(0, -.02, -49.5), (0, -.05, -46.5), (.3, DECK + 1.0, -42.), (.2, DECK, -38), (-1.0, DECK, -31), (.8, DECK, -23), (0, DECK, -13.6)], 2.8, (1, 1), .45)
    H = plan.HOUSES[T]
    def spoke(name, r_in, w=2., via=(), jars=.4, y1=DECK):
        x, z, _ = H[name]; e = A(plan.at(T, name)['p']); yw = np.radians(plan.yaw(T, name)); d = e + A([np.sin(yw), 0, np.cos(yw)]) * r_in; u = np.arctan2(d[0], d[2]) if not via else np.arctan2(via[0][0], via[0][1]); s_ = A([np.sin(u) * (ringr + .8), DECK, np.cos(u) * (ringr + .8)]); mids = [A([v[0], v[2] if len(v) > 2 else DECK, v[1]]) for v in via]; walk(k, [s_, *mids, [d[0], y1, d[2]]], w, (1, 1), jars)
    spoke('loom_hall', 11.0, 2.8); spoke('eel_house', 9.4, 2.4); spoke('soft_landing', 7.1, 2.4); spoke('rush_sole', 5.6); spoke('glow_jars', 5.2); spoke('belfry', 6.0); spoke('home_a', 3.8, 1.8, [(-16., -7.5), (-23., -5.)]); spoke('home_b', 3.6, 1.8, [(15., -3.), (22., -4.5)]); spoke('home_c', 4.3, 1.8, [(8., -21.5), (15., -21)]) if False else walk(k, [(1.6, DECK, -26.), (9, DECK, -25.), (16, DECK + .5, -24), (23.5, DECK, -22.6)], 1.8, (1, 1), .4)
    e = A(plan.at(T, 'home_d')['p']); walk(k, [(9.8, DECK, 9.8), (13.5, DECK + 1.3, 15.), (16.5, DECK + 1.2, 20.5), (19.6, DECK, 24.6)], 1.8, (1, 1), .4); walk(k, [(-12., DECK, 7.6), (-17., DECK + .6, 14.8), (-24, DECK + .5, 18.), (-30.6, DECK, 18.6)], 1.8, (1, 1), .4)
    # the high walk: over everybody's heads, from the belfry's side to the hall's
    walk(k, [(-14.8, DECK, 24.5), (-13., DECK + 1.6, 29.5), (-11.8, DECK + 3.4, 34.5), (-8., DECK + 4.4, 39.), (-1., DECK + 4.6, 41.), (7, DECK + 4.0, 40.6), (13., DECK + 2.4, 37.6), (16.5, DECK + .9, 33.), (18.6, DECK + .1, 29.6)], 1.7, (1, 1), .55, moss=False)
    # ferry stage
    walk(k, [(31.2, DECK, 9.), (34., DECK, 9.), (37.6, DECK, 8.6)], 2.6, (0, 0), .0); 
    with k.at((36.4, 0, 9.)): k.boards(lambda x, z: abs(x) < 2.3 and abs(z) < 3.2, (-2.4, -3.3), (2.4, 3.3), DECK, .28, 'oldwood', OLD, 'x', .06, step=1.2); k.slab((-2.4, DECK - .3, -3.3), (2.4, DECK, 3.3), 'bridge'); [k.post((x, WATER - 1.3, z), (x, DECK + h, z), .13, tint=OLD) for x, z, h in ((-2.2, -3.1, .3), (2.3, -3.1, 1.4), (-2.2, 3.1, .3), (2.3, 3.1, 1.4), (2.3, 0, .4))]; jar(k, (2.3, DECK + 1.42, -3.1), 1.4, 0, 22.); jar(k, (2.3, DECK + 1.42, 3.1), 1.4, 0, 22.); [trap(k, (x, DECK + .2, z), y) for x, z, y in ((-1.5, -2.4, 20), (-1.1, -2.2, 35), (-1.4, 2.5, 110))]; k.coil((1.4, DECK, 2.3), .28, 5)
    punt(k, (40.2, 0, 7.2), 100); punt(k, (39.9, 0, 12.4), 75, .85); punt(k, (-31.5, 0, 1.2), 20, .8); punt(k, (9., 0, -19.), -60, .8)
    k.sign((0, 1.55, -47.2), 180, 2.3, .6, 'Stillreed', .3); [k.post((x, -1.0, -47.2), (x * .97, 2.5, -47.2), .1, tint=OLD) for x in (-1.95, 1.95)]; k.tube([(-2.4, 2.35, -47.2), (0, 2.45, -47.2), (2.4, 2.35, -47.2)], .08, 'bark', 8, tint=OLD); jar(k, (-1.95, 2.52, -47.2), 1.5, 0, 26.); jar(k, (1.95, 2.52, -47.2), 1.5, 0, 26.)
    oldmerrow(k)
    # listening post: Tilly's long reed
    with k.at((-13.6, 0, 4.)): k.stool((0, DECK, .0), .42, .2, tint=OLD); k.tube([(-.5, DECK + 1.15, 0), (-1.6, DECK - .2, .1), (-2.9, WATER - .5, .1)], .028, 'reed', 7, tint=PALE); k.tube([(-.5, DECK + 1.15, 0), (-.3, DECK + 1.3, 0)], (.03, .10), 'reed', 9, tint=RUST, n=4); k.post((-1.1, WATER - 1, .1), (-1.1, DECK + .5, .06), .05, tint=OLD)
    # a shrine of small quiet things
    with k.at((-10.7, DECK, 10.3), 135):
        k.table((0, 0, 0), 1.2, .5, .55, tint=OLD); [pot(k, (x, .55, z), .09, .13, True) for x, z in ((-.4, .05), (-.15, -.1), (.42, 0))]; jar(k, (.12, .55, .08), 1., 0, 14.); [k.ball((k.u(-.5, .5), .57, k.u(-.2, .2)), .035, 'stone', 1, (.4, .42, .4)) for _ in range(9)]
    g = np.random.default_rng(6); busy = lambda x, z: np.hypot(x, z) < 14.4 or (abs(x) < 2.8 and z < -10) or any(np.hypot(x - h[0], z - h[1]) < 6.4 + 5.4 * (n == 'loom_hall') + 3. * (n == 'eel_house') + 1.4 * (n == 'soft_landing') for n, h in H.items())
    for _ in range(150):
        r, u = 50 * g.uniform(.3, 1) ** .55, g.uniform(0, TAU); x, z = np.sin(u) * r, np.cos(u) * r
        if not busy(x, z) and noise3(A([[x, 0, z]]), 9, .12)[0] > -.12: reeds(k, (x, 0, z), int(g.integers(16, 38)), g.uniform(.5, 1.5))
    for _ in range(60):
        u, r = g.uniform(0, TAU), 47.5 + g.uniform(-2.5, 2.); x, z = np.sin(u) * r, np.cos(u) * r
        if abs(x) > 3.4 or z > 0: reeds(k, (x, 0, z), int(g.integers(20, 40)), g.uniform(.7, 1.7), (1.8, 3.4))
    for _ in range(34):
        r, u = g.uniform(15, 44), g.uniform(0, TAU); x, z = np.sin(u) * r, np.cos(u) * r
        if not busy(x, z): pads(k, (x, 0, z), int(g.integers(4, 11)))
    [pads(k, (np.sin(u) * 9.6, 0, np.cos(u) * 9.6), 6, 1.1) for u in (.8, 2.9, 4.6)]
    # stages off the ring where work is done, and gardens that float beside the walks
    away = [np.arctan2(h[0], h[1]) for h in H.values()] + [np.pi, np.arctan2(-16., -7.5), np.arctan2(15., -3.), np.arctan2(9.8, 9.8), np.arctan2(-12., 7.6), np.arctan2(-13.6, 4.), np.arctan2(-10.7, 10.3)]; i = 0
    def stage(x_, z_, yaw_, i):
        """A platform off a walk where one person works; local +z looks out over the water."""
        with k.at((x_, 0, z_), yaw_):
            k.boards(lambda x, z: abs(x) < 1.5 and abs(z) < 1.05, (-1.5, -1.1), (1.5, 1.1), DECK, .26, 'oldwood', OLD, 'x', .06, step=1.2); k.slab((-1.5, DECK - .25, -1.3), (1.5, DECK, 1.05), 'bridge'); [k.post((x, WATER - 1.2, z), (x, DECK + h_, z), .09, tint=OLD) for x, z, h_ in ((-1.42, .95, 2.1), (1.42, .95, 2.1), (-1.42, -.9, .1), (1.42, -.9, .1))]
            i % 2 and yard.wash(k, (-1.42, DECK + 2.0, .95), (1.42, DECK + 2.0, .95), [GREEN, RUST, PALE, (.40, .42, .46)], .10, long=(.4, .8)); i % 2 or [bundle(k, (x, DECK + 1.95, .95), 1.0, .07, 90, tint=k.pick([REED, PALE])) for x in (-.9, 0, .9)]
            kind = ('weave', 'lap', 'fish', 'weave', 'lap', 'sleep')[i % 6]
            if kind == 'weave':                                            # a standing loom, a cloth half done, a stool before it
                with k.at((-.72, DECK, .05), 90):
                    [k.post((x, 0, 0), (x * .96, 1.55, -.10), .035, tint=OLD, solid=False) for x in (-.62, .62)]; [k.tube([(-.72, y, -.06 * y), (.72, y, -.06 * y)], .03, 'bark', 6, n=2, tint=OLD) for y in (.32, 1.48)]; [k.line((x, .32, .0), (x, 1.48, -.08), .005, n=2, tint=PALE) for x in np.linspace(-.54, .54, 22)]
                    u, v = np.meshgrid(np.linspace(-1, 1, 15), np.linspace(0, 1, 8))
                    for q in range(5): t = k.pick([GREEN, RUST, PALE, (.26, .36, .42), (.45, .33, .16)]); k.sheet(np.stack([u * .55, .34 + (q + v) * .115 + (q == 4) * v * .03 * np.sin(u * 6), .012 * np.sin(u * 30 + q) - .02], -1), 'linen', tint=A(t) * k.u(.85, 1.1), thick=.012)
                k.stool((.02, DECK, .05), .40, .18, tint=OLD); yard.post(k, 'weave', (.0, DECK, .05), -90); pot(k, (.2, DECK, .72), .2, .24); [k.ball((.2 + a, DECK + .25, .72 + b), .075, 'linen', 1, t) for a, b, t in ((-.07, 0, RUST), (.07, .03, GREEN), (0, -.08, (.26, .36, .42)))]; clutter(k, (1.05, DECK, .5), 180, 2)
            elif kind == 'lap':
                k.stool((0, DECK, -.05), .40, .19, tint=OLD); yard.post(k, 'lap', (0, DECK, -.05), 180 + k.u(-25, 25)); [bundle(k, (x, DECK, .55), 1.5, .11, up_=True, tint=k.pick([REED, PALE, GREEN])) for x in (.62, .86, 1.1)]; trap(k, (-.85, DECK + .02, .3), 20, .8); trap(k, (-.7, DECK + .02, -.45), 70, .7)
            elif kind == 'fish': yard.post(k, 'fish', (.1, DECK, .55), 0); pot(k, (.75, DECK, .5), .2, .3, True); trap(k, (-.85, DECK + .02, .4), 10, .8); k.coil((.7, DECK, -.1), .16, 4)
            else: yard.bedding(k, (0, DECK, .15), 90, GREEN, y=.0); yard.post(k, 'sleep', (0, DECK + .12, .15), 90); clutter(k, (-1.1, DECK, .75), 180, 3)
            k.box((-1.3, DECK, .75), (1.3, DECK + .5, 1.0))
    for u in np.arange(.12, TAU, .11):
        if min(abs((u - v + np.pi) % TAU - np.pi) for v in away) < .155 or (i and u - last < .34): continue
        last = u; stage(np.sin(u) * 15.0, np.cos(u) * 15.0, np.degrees(u), i); i += 1
    print('stages on the ring', i)
    for x, z, y, q in ((2.75, -29.5, 90, 0), (-3.55, -26.5, -90, 1), (3.0, -23., 90, 4), (-3.0, -33.8, -90, 2)): stage(x, z, y, q)
    for x, z, y in ((-4.6, -20.5, 15), (4.6, -35.5, -10), (-5.6, -38.6, 8), (5.2, -18.6, 70), (20.5, -1.5, 25), (-20, -8.5, -30), (-9., 19.8, 60), (12.6, 20, -40), (27.5, 2.6, 5)):
        with k.at((x, WATER + .10, z), y, k.u(-2, 2), k.u(-2, 2)): [k.tube([(-1.5, .0, q), (1.5, .0, q)], .13, 'reed', 8, n=2, tint=REED) for q in np.linspace(-.75, .75, 6)]; [k.lash((q, 0, e_), (1, 0, 0), .14, .16, tint=ROPE) for q in (-1.2, 1.2) for e_ in (-.75, .75)]; yard.bed(k, (0, .10, 0), 0, 2.5, 1.25, kind=2 if k.u(0, 1) < .3 else 0)


def punt(k, p, yaw, s=1.):
    """A long flat boat of sewn planks and hide."""
    with k.at((p[0], WATER, p[2]), yaw, scale=s):
        z = np.linspace(-2.3, 2.3, 15); w = .52 * (1 - np.abs(z / 2.42) ** 3.2); y = .10 * np.abs(z / 2.3) ** 3 * 3; sec = np.stack([np.stack([q * w * (1 if abs(q) < 1 else 1.18), np.full(15, h) + y, z], 1) for q, h in ((-1, .34), (-.92, .08), (-.6, -.08), (0, -.10), (.6, -.08), (.92, .08), (1, .34))], 1); k.sheet(sec, 'oldwood', uv=np.stack(np.broadcast_arrays(np.arange(7)[None] * .22, z[:, None]), -1), tint=A(OLD) * .85, thick=.045)
        for sg in (-1, 1): k.tube(sec[:, 0 if sg < 0 else -1], .035, 'bark', 6, tint=OLD, n=15)
        for q in (-1.1, .9): k.board((-.5, .24, q), (.5, .24, q), .26, .04, 'oldwood', tint=OLD)
        k.tube([(-.3, .3, -1.8), (.2, .36, 1.9)], .022, 'bark', 6, tint=PALE, n=2); pot(k, (0, -.02, 1.5), .2, .28)
        k.solid(np.vstack([sec[:, 0], sec[:, -1]]), quads(2, 15), 'wood')


def oldmerrow(k):
    """The great bell, mouth-up in the pool where it fell, its lip just breaking the water. Group OldMerrow: a story may lift it out."""
    prof = [(0, -2.9), (.7, -2.88), (1.05, -2.6), (1.15, -2.0), (1.25, -1.2), (1.5, -.5), (1.95, .02), (2.02, .10), (1.9, .12), (1.72, .0), (1.35, -.55), (1.1, -1.2), (.95, -2.2), (0, -2.5)]
    with k.group('OldMerrow', (0, WATER, 0)):
        with k.at((0, WATER + .30, 0), 20, 9, 5):
            k.lathe(prof, 'metal', tint=A(BRONZE) * 1.15, wob=.004); [k.lathe([(r, y - .04), (r + .05, y), (r, y + .04)], 'metal', tint=A(BRONZE) * 1.4) for r, y in ((1.86, -.12), (1.6, -.36), (1.24, -1.4))]
            for u in np.arange(0, TAU, .7): clump(k, (np.sin(u) * 1.95, .08, np.cos(u) * 1.95), k.u(.12, .4), (.38, .46, .36))
            for u in (1.1, 3.9): k.tube([(np.sin(u) * 2., .1, np.cos(u) * 2.), (np.sin(u) * 2.6, -.4, np.cos(u) * 2.6), (np.sin(u) * 3.6, -1.6, np.cos(u) * 3.6)], .06, 'iron', 6, tint=(.40, .32, .24))
    k.spot('hark', (0, WATER, 0))


def indoors(k, house, P):
    b = k.shells.get(house); return b.inside(P) if b is not None else np.zeros(len(P), bool)


def make(k, only=None):
    for n, f in PARTS.items():
        if only and n not in only: continue
        k.house = n
        if n in plan.HOUSES[T]:
            h = plan.at(T, n)
            with k.at(h['p'], h['yaw']), k.rough(.5): f(k)
        else:
            with k.rough(.5): f(k)
