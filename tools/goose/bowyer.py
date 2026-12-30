"""What a bowyer and fletcher makes: bows, crossbows, spears, arrows, quivers, and
the two geese the shop is called after. Bows stand along Y with their back toward
+X, spears lie along +X, arrows along +X (point first); everything faces +Z."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path += [os.path.join(HERE, '..', 'armory'), os.path.join(HERE, '..', 'emberforge'), os.path.join(HERE, '..', 'lily_house')]
from smithing import *

OAK = OAK * 1.4
YEW, ASH, ELM, HORN, BONE = A(.47, .31, .18), A(.56, .47, .34), A(.36, .25, .17), A(.17, .13, .11), A(.60, .56, .47)
GREEN, DEEP, SLATE, RUST, STRAW, LIME = A(.20, .27, .17), A(.13, .185, .13), A(.27, .32, .37), A(.40, .17, .09), A(.62, .50, .28), A(.50, .465, .40)
GREY, PALE, DOWN = A(.30, .285, .27), A(.52, .50, .47), A(.62, .60, .56)
CHALK = A(.56, .52, .45)
FLETCH = [PALE, GREY, RUST * 1.1, SLATE, GREEN * 1.4, STRAW]


# ------------------------------------------------------------------ bows

def bowline(h, kind, n=33):
    """The bow's back, tip to tip: (x, y)."""
    q = np.linspace(-1, 1, n); a = np.abs(q); d = {'long': .15, 'short': .19, 'recurve': .20, 'horn': .24, 'flat': .13}[kind] * h
    x = d * (1 - a ** 2.1)
    if kind == 'recurve': x = x + .10 * h * np.clip((a - .70) / .30, 0, 1) ** 1.6
    if kind == 'horn': x = x * (1 - .45 * np.exp(-(q / .16) ** 2)) + .17 * h * np.clip((a - .64) / .36, 0, 1) ** 1.5
    return x, q * h / 2


def bow(k, h=1.6, kind='long', tint=YEW, wrap=HIDE, tips=HORN, strung=True, bands=None, r=.0165, string=BONE):
    x, y = bowline(h, kind); q = np.linspace(-1, 1, len(x)); a = np.abs(q); fl = {'long': .82, 'short': .7, 'recurve': .55, 'horn': .6, 'flat': .42}[kind]
    rr = r * (1 - .62 * a ** 1.4) * (1.25 if fl < .6 else 1.); c = np.asarray(tint, float) if np.ndim(tint) > 1 else np.broadcast_to(A(tint), (len(x), 3)); back = np.clip(c * 1.35, 0, 1)
    P = np.c_[x, y, x * 0]
    k.tube(P, rr, 'oldwood', 10, n=44, tint=lerp(k_mean(c), back[0], .25), up=(0, 0, 1), flat=1 / fl if fl < .6 else 1., tips=True, gloss=1.5)
    if kind in ('recurve', 'horn'): k.tube(P + [.008, 0, 0], rr * .72, 'leather', 8, n=44, tint=tips * 1.4, flat=1 / fl, gloss=1.3)      # sinew along the back
    m = a < .085 / h * 1.6; i = np.linspace(-.075, .075, 15); gx = np.interp(i, y, x); k.tube(np.c_[gx, i, i * 0], r * (1.24 + .10 * np.sin(np.arange(15) * 2.3)), 'leather', 12, n=15, tint=wrap)
    for s in (-1, 1): j = 0 if s < 0 else -1; k.tube([P[j] * .97 + P[len(P) // 2 * 0 + j] * .03, P[j] + (P[j] - P[j - s * 0 + (1 if s < 0 else -2)]) * .55], [rr[0] * 1.25, rr[0] * .6], 'horn' if 'horn' in SCALE else 'glaze', 8, n=5, tint=tips, tips=True)
    if bands is not None:
        for s in (-1, 1):
            for t in (.24, .30, .62): yy = s * t * h / 2; k.tube([(np.interp(yy - .012, y, x), yy - .012, 0), (np.interp(yy + .012, y, x), yy + .012, 0)], r * (1 - .62 * t ** 1.4) * 1.18, 'linen', 10, n=4, tint=bands)
    if strung: k.tube([P[1], P[-2]], .0022, 'linen', 5, n=3, tint=string); k.tube([(x[1], -.045, 0), (x[1], .045, 0)], .0034, 'linen', 6, n=3, tint=RUST)
    return P


def k_mean(c): return A(c).reshape(-1, 3).mean(0)


def crossbow(k, l=.86, w=.70, wood=YEW, steel=SOOT * 1.3, fit=BRASS, heavy=False):
    """Seen from above: stock along +X, prod across at the front."""
    x = [-l * .52, -l * .30, -l * .06, l * .20, l * .46]; S = []
    for wd, t in zip((.050, .036, .052, .050, .040), (.085, .045, .060, .056, .044)): u, v = wd / 2, t / 2; S.append([(-u, -v * .7), (-u * .7, -v), (u * .7, -v), (u, -v * .7), (u, v * .6), (u * .75, v), (-u * .75, v), (-u, v * .6)])
    k.sweep(np.c_[x, [0] * 5, [0, .006, 0, 0, 0]], S, 'oldwood', (0, 0, 1), wood, crease=40., gloss=1.4)
    k.tube([(-l * .02, 0, .030), (l * .47, 0, .026)], .008, 'glaze', 8, n=4, tint=BONE, flat=.6)
    q = np.linspace(-1, 1, 25); px = l * .43 - .17 * w * np.abs(q) ** 1.9; k.tube(np.c_[px, q * w / 2, q * 0 + .006], (.017 if heavy else .0135) * (1 - .5 * np.abs(q) ** 1.5), 'metal' if heavy else 'oldwood', 9, n=30, tint=steel if heavy else HORN * 1.3, flat=.7, tips=True, gloss=1.4)
    k.tube([(px[0], -w / 2 * .97, .008), (l * .045, 0, .034), (px[-1], w / 2 * .97, .008)], .0032, 'linen', 6, n=15, tint=BONE); k.lathe([(0, 0), (.017, 0), (.017, .022), (0, .022)], 'glaze', 12, BONE) if False else k.ball((l * .035, 0, .022), (.017, .013, .017), 'glaze', 2, BONE)
    k.tube([(l * .44, -.030, 0), (l * .50, -.036, 0), (l * .56, 0, 0), (l * .50, .036, 0), (l * .44, .030, 0)], .0055, 'metal', 8, n=20, tint=SOOT * 1.5)
    for s in (-1, 1): k.tube([(l * .36, s * .026, .006), (l * .42, s * .040, .012)], .011, 'leather', 8, n=4, tint=HIDE)      # lashed on
    k.tube([(-l * .02, 0, -.030), (-l * .10, 0, -.075), (-l * .26, 0, -.080)], .005, 'metal', 7, n=10, tint=SOOT * 1.5)
    for px_ in (-.36, -.16): k.block((l * px_, 0, .002), (.018, .052, .062), 'metal', tint=fit, r=.004, step=.05)


# ------------------------------------------------------------------ spears

def spear(k, l=2.1, kind='leaf', wood=ASH, steel=STEEL, fit=BRASS, wrap=HIDE):
    n = 9; x = np.linspace(0, l, n); k.tube(np.c_[x, .010 * np.sin(x * 2.1), x * 0], [.013, .0155, .0165, .017, .017, .0165, .016, .015, .0135], 'oldwood', 10, n=22, tint=wood, tips=True)
    k.tube([(l * .40 + i * .011, .010 * np.sin(l * .84), 0) for i in range(24)], .0185 * (1 + .07 * np.sin(np.arange(24) * 2.1)), 'leather', 10, n=24, tint=wrap); k.tube([(-.015, 0, 0), (.06, 0, 0)], [.008, .019], 'metal', 8, n=4, tint=SOOT * 1.4)
    with k.at((l, 0, 0)):
        k.tube([(-.10, 0, 0), (.04, 0, 0), (.09, 0, 0)], [.021, .017, .011], 'metal', 10, n=8, tint=steel * .8); k.tube([(-.104, 0, 0), (-.088, 0, 0)], .0235, 'metal', 10, n=3, tint=fit)
        if kind == 'leaf': blade(k, .30, .085, tip=.55, tint=steel, x0=.05, belly=.45, fuller=False)
        elif kind == 'boar': blade(k, .34, .105, tip=.45, tint=steel, x0=.06, belly=.25); [k.tube([(.0, s * .012, 0), (.030, s * .055, 0), (.060, s * .085, 0)], [.011, .009, .004], 'metal', 8, n=8, tint=steel * .8, tips=True) for s in (-1, 1)]
        elif kind == 'trident':
            for s in (-1, 0, 1): k.tube([(.05, 0, 0), (.08, s * .055, 0), (.13, s * .085, 0), (.34 + .07 * (s == 0), s * .080, 0)], [.012, .012, .011, .003], 'metal', 8, n=16, tint=steel, tips=True); k.tube([(.34 + .07 * (s == 0) - .02, s * .080, 0), (.29 + .07 * (s == 0), s * .080 + (.022 if s >= 0 else -.022), 0)], [.005, .002], 'metal', 6, n=4, tint=steel)
        elif kind == 'glaive': slabwise(k, A([(.04, -.022), (.20, -.045), (.36, -.040), (.50, .045), (.38, .035), (.22, .022), (.10, .036), (.04, .02)]), .013, .002, tint=steel, gloss=1.4)
        elif kind == 'halberd':
            slabwise(k, A([(-.05, .012), (.05, .012), (.07, .07), (.13, .17), (.03, .205), (-.08, .19), (-.07, .08)]), .016, .002, tint=steel, gloss=1.4); slabwise(k, A([(.03, -.012), (-.03, -.012), (-.03, -.06), (-.055, -.14), (.015, -.06)]), .014, .002, tint=steel); blade(k, .36, .040, tip=.4, tint=steel, x0=.05, fuller=False)


# ------------------------------------------------------------------ feathers and arrows

def plume(k, p, to, face, l, w, tint, tip=None, bend=.12, rows=8, mat='parchment', split=0, thick=.0):
    """One feather from p along `to`: a vane either side of a pale quill, seen from both sides."""
    p, to, face = A(p), unit(A(to)), A(face); side = unit(np.cross(to, face)); face = np.cross(side, to); t = np.linspace(0, 1, rows); wd = np.interp(t, [0, .10, .30, .75, .92, 1], [.05, .42, .92, 1., .72, .16]) * w / 2; g = np.random.default_rng(k.seed())
    C = p + to * (t * l)[:, None] - face * (bend * l * t ** 2)[:, None]; s = A([-1, -.52, 0, .52, 1]); wob = 1 + .07 * g.normal(size=(rows, 5)) * (np.abs(s) > .9)
    P = C[:, None] + side * (s * wd[:, None] * np.where(s < 0, .62, 1.) * wob)[..., None] - face * (.16 * w * (np.abs(s) ** 1.5) * np.ones((rows, 1)))[..., None]; tn = np.broadcast_to(A(tint), (rows, 5, 3)).copy()
    if tip is not None: tn = lerp(tn, A(tip), np.clip((t - .72) / .2, 0, 1)[:, None, None])
    tn = tn * (1 - .16 * np.clip(1 - t * 3, 0, 1))[:, None, None] * (1 + .05 * g.normal(size=(rows, 1, 1))); tn[:, 2] = np.clip(tn[:, 2] * 1.3 + .03, 0, 1); F = quads(rows, 5); uv = np.stack([np.broadcast_to(s * w * .5, (rows, 5)), np.broadcast_to((t * l)[:, None], (rows, 5))], -1).reshape(-1, 2)
    k.add(P.reshape(-1, 3), np.vstack([F, F[:, ::-1]]) if not thick else F, uv, mat, np.clip(tn, 0, 1).reshape(-1, 3), flip=False, crease=80., weld=False, gloss=.5)


def arrow(k, l=.78, tint=PALE, cock=None, head=True, wood=ASH, band=None, r=.0043, fine=False):
    """Along +X, its nock at the origin."""
    k.tube([(0, 0, 0), (l, 0, 0)], r, 'oldwood', 5, n=2, tint=wood)
    for i in range(3):
        a = np.radians(90 + i * 120); d = A(0, np.cos(a), np.sin(a)); c = A(cock if cock is not None and i == 0 else tint); h = .021; X = A([.028, .034, .070, .128, .152]); H = A([.3, 1., .86, .42, .02]) * h
        P = np.vstack([np.c_[X, np.outer(X * 0 + r * .8, d[1:])], np.c_[X - .006 * (H > .005), np.outer(r + H, d[1:])]]); F = quads(2, 5); k.add(P, np.vstack([F, F[:, ::-1]]), P[:, [0, 2]], 'parchment', np.vstack([np.tile(c * .85, (5, 1)), np.tile(c * 1.08, (5, 1))]), flip=False, crease=80., weld=False, gloss=.4)
    if band is not None: k.tube([(.165, 0, 0), (.20, 0, 0)], r * 1.35, 'linen', 6, n=2, tint=band)
    if head: k.lathe([(0, 0)], 'metal') if False else k.tube([(l - .012, 0, 0), (l + .004, 0, 0), (l + .018, 0, 0), (l + .050, 0, 0)], [r * 1.15, r * 1.25, r * 1.7, .0005], 'metal', 5, n=6, tint=STEEL)


def standing_arrows(k, p, n, r, tint=None, lean=8., l=.78, up=True, **kw):
    """A sheaf, feathers up."""
    for i in range(n):
        a, q = i * 2.4, r * np.sqrt((i + .5) / n); d = A(np.cos(a) * q, 0, np.sin(a) * q); t = np.radians(lean) * q / max(r, 1e-6)
        with k.at(A(p) + d * .5 + [0, l * np.cos(t) + k.u(-.02, .02), 0] + d * np.sin(t) * 4, yaw=-np.degrees(a)), k.at(roll=-90 + np.degrees(t) * 1.): arrow(k, l, tint if tint is not None else FLETCH[int(k.r.integers(6))], **kw)


def quiver(k, tint=HIDE, arrows=PALE, l=.56, r=.062, strap_=True, fur=False, n=9):
    """Standing on its foot along Y, worn side toward -Z."""
    y = np.linspace(0, l, 7); q = r * A([.72, .80, .86, .92, .97, 1., 1.03]); k.lathe(np.vstack([[0, 0], np.c_[q, y], [r * .96, l - .004], [r * .80, l * .8]]), 'leather', 18, tint, squash=lambda P: P * [1, 1, .8], wob=.03, flip=None)
    for yy, h in ((.03, .030), (l * .52, .018), (l - .03, .036)): rr = np.interp(yy, y, q); k.lathe([(rr * 1.02, yy - h / 2), (rr * 1.07, yy - h / 2), (rr * 1.07, yy + h / 2), (rr * 1.02, yy + h / 2)], 'leather', 18, A(tint) * .55, squash=lambda P: P * [1, 1, .8], flip=None)
    if fur is not False: k.lathe([(r * 1.0, l - .05), (r * 1.22, l - .03), (r * 1.25, l + .02), (r * .95, l + .03)], 'fleece', 18, fur if fur is not True else PALE, squash=lambda P: P * [1, 1, .82], wob=.12, flip=None)
    for i in range(3): a = -.7 + i * .7; k.ball((np.sin(a) * r * .95, l * .3, np.cos(a) * r * .74), .006, 'metal', 1, BRASS)
    standing_arrows(k, (0, l - .62 + .06, 0), n, r * .62, arrows, 5.)
    if strap_: k.sweep(spline([(r * .6, l * .92, -.03), (r * 2.2, l * .75, -.02), (r * 2.3, l * .35, .0), (r * .6, .06, -.02)], 18), A([(-.014, -.002), (.014, -.002), (.014, .002), (-.014, .002)]), 'leather', (0, 0, 1), A(tint) * .7)


def garland(k, a, b, n=9, l=.22, sag=.10, tints=(PALE, GREY, DOWN, SLATE)):
    """Goose feathers drying on a cord."""
    a, b = A(a), A(b); t = np.linspace(0, 1, 15); C = a + (b - a) * t[:, None] - A(0, 1, 0) * (4 * sag * t * (1 - t))[:, None]; k.tube(C, .0035, 'linen', 5, n=15, tint=HIDE); d = unit(b - a)
    for i in range(n):
        q = (i + .5) / n; p = a + (b - a) * q - [0, 4 * sag * q * (1 - q), 0]; f = unit(np.cross(d, [0, 1, 0]) + d * k.u(-.5, .5))
        for j in range(2): plume(k, p + d * .012 * j, [d[0] * k.u(-.2, .2), -1, d[2] * k.u(-.2, .2)], f, l * k.u(.75, 1.1), .045, k.pick(tints), k.pick([None, HORN * 1.6]), bend=k.u(-.1, .2), rows=6)


def feather_fan(k, n=9, l=.22, tint=PALE, spread=70, tip=None):
    for i in range(n): a = np.radians(90 + (i / (n - 1) - .5) * 2 * spread); plume(k, (0, 0, .002 * i), (np.cos(a), np.sin(a), .1), (0, 0, 1), l * (1 - .18 * abs(i / (n - 1) - .5) * 2), .055, tint * k.u(.88, 1.1), tip, rows=6)


# ------------------------------------------------------------------ the target

RINGS = [A(.60, .57, .49), A(.12, .12, .14), A(.17, .27, .40), A(.46, .12, .08), A(.68, .50, .13)]


def butt(k, r=.62, deep=.16, worn=1., mid=GREY):
    """A straw target: a rope of straw wound round and round, a painted cloth over it."""
    n = 9; a = np.linspace(0, 2 * np.pi, 49); sd = k.seed()
    for i in range(3): z = -deep * (i + .5) / 3; k.tube(np.c_[np.cos(a) * r, np.sin(a) * r, a * 0 + z], deep * .19, 'wicker', 8, n=49, tint=STRAW * k.u(.8, 1.), caps=False, flip=None)
    q = np.linspace(0, 1, 15); X, Y = np.outer(q, np.cos(a)) * r, np.outer(q, np.sin(a)) * r; Z = .012 * noise3(np.dstack([X, Y, X * 0]).reshape(-1, 3), sd, 6.).reshape(X.shape) + .02 * np.sqrt(np.clip(1 - q ** 4, 0, 1))[:, None]
    t = np.zeros(X.shape + (3,)); band = np.clip((1 - q) * 5, 0, 4.999)
    P, F, T = [], [], []
    for i in range(5):                                                           # a ring each, so their edges stay sharp
        lo, hi = 1 - (i + 1) * .2, 1 - i * .2; g = np.linspace(lo, hi, 4)[:, None]; x, y = g * np.cos(a) * r, g * np.sin(a) * r; V = np.dstack([x, y, .020 * np.sqrt(np.clip(1 - g ** 6, 0, 1)) + x * 0]).reshape(-1, 3); V[:, 2] += .010 * noise3(V * [1, 1, 0], sd, 6.); nz = noise3(V, sd + 1, 9.)[:, None]
        k.add(V, quads(4, 49), V[:, :2], 'linen', np.clip(lerp(RINGS[i] * (1 + .10 * nz), STRAW * .8, np.clip(nz * 1.6 * worn - .75, 0, .8)), 0, 1), flip=False, crease=80.)
    back = np.vstack([[[0, 0, -deep]], np.c_[np.cos(a) * r, np.sin(a) * r, a * 0 - deep]]); k.add(back, [[0, i + 2, i + 1] for i in range(48)], back[:, :2], 'wicker', STRAW * .7, flip=False)


# ------------------------------------------------------------------ the geese

def carved_goose(k, span=3.4):
    """The sign of the house: a grey goose in flight, every feather a slip of limewood. Flies toward +Z, belly down."""
    s = span / 3.4; L = lambda p: A(p) * s
    z = A([-.62, -.52, -.34, -.10, .14, .34, .50, .64]); r = A([.02, .10, .175, .225, .215, .165, .11, .080]) * s; P = L(np.c_[z * 0, [.03, .015, -.01, -.025, -.02, .0, .03, .055], z]); k.tube(P, r, 'paint', 18, n=30, tint=lerp(GREY, PALE, .55), tips=True, flat=.92, up=(0, 1, 0))
    N = L([(0, .055, .62), (0, .075, .82), (0, .085, 1.02), (0, .095, 1.20), (0, .115, 1.32)]); k.tube(N, A([.080, .058, .050, .050, .056]) * s, 'paint', 14, n=22, tint=GREY * 1.25, tips=True, up=(0, 1, 0)); k.ball(L((0, .125, 1.36)), L((.060, .062, .090)), 'paint', 3, GREY * 1.2)
    k.sweep(L([(0, .118, 1.42), (0, .108, 1.49), (0, .096, 1.555), (0, .090, 1.585)]), A([[(-.036, -.026), (.036, -.026), (.030, .024), (-.030, .024)], [(-.030, -.020), (.030, -.020), (.022, .018), (-.022, .018)], [(-.024, -.012), (.024, -.012), (.018, .010), (-.018, .010)], [(-.010, -.006), (.010, -.006), (.008, .005), (-.008, .005)]]) * s, 'paint', (0, 1, 0), A(.62, .30, .12), crease=60.)
    for sx in (-1, 1): k.ball(L((sx * .052, .140, 1.385)), .010 * s, 'glaze', 2, BLACK * .5, gloss=1.8)
    def slip(p, to, l, w, tint, tip, up=(0, 1, 0), bend=.10, th=.007):
        """A thin carved feather with two faces."""
        n = 7; t = np.linspace(0, 1, n); wd = np.interp(t, [0, .15, .5, .85, 1], [.45, .8, 1., .82, .18]) * w / 2; to = unit(A(to)); side = unit(np.cross(to, A(up))); f = np.cross(side, to); C = A(p) + to * (t * l)[:, None] - f * (bend * l * t ** 2)[:, None]; q = A([-1, 0, 1.])
        top = C[:, None] + side * (q * wd[:, None])[..., None] + f * (th * np.where(np.abs(q) > .5, .25, 1.))[..., None] * 1.; bot = C[:, None] + side * (q * wd[:, None])[..., None] - f * (th * np.where(np.abs(q) > .5, .25, .7))[..., None]; F = quads(n, 3)
        c = np.clip(lerp(np.broadcast_to(A(tint) * k.u(.90, 1.10), (n, 3)), A(tip), np.clip((t - .80) / .15, 0, 1)[:, None] * .8), 0, 1); c = np.repeat(c[:, None], 3, 1).reshape(-1, 3); V = np.vstack([top.reshape(-1, 3), bot.reshape(-1, 3)]); rim = [i * 3 for i in range(n)] + [n * 3 - 2, n * 3 - 1] + [i * 3 + 2 for i in range(n - 2, -1, -1)] + [1]; m = n * 3
        G = np.vstack([F, F[:, ::-1] + m] + [[[rim[i], rim[(i + 1) % len(rim)], rim[i] + m], [rim[(i + 1) % len(rim)], rim[(i + 1) % len(rim)] + m, rim[i] + m]] for i in range(len(rim))]); k.add(V, G, V[:, [2, 0]], 'paint', np.vstack([c, c * .92]), flip=None, crease=40.)
    for sx in (-1, 1):                                                           # the wing: an arm of three bones, feathers in tiers behind it
        J = L([(sx * .14, .06, .26), (sx * .52, .26, .42), (sx * 1.02, .34, .34), (sx * 1.42, .30, .10)]); arm = spline(J, 40); k.tube(J, A([.060, .046, .034, .014]) * s, 'paint', 10, n=26, tint=GREY * 1.05, tips=True, flat=.7, up=(0, 1, 0))
        def tier(n, t0, t1, l0, l1, w, tint, tip, dy, back):
            for i in range(n):
                q = i / (n - 1); t = lerp(t0, t1, q); p = arm[int(t * 39)]; out = np.clip((t - .55) / .45, 0, 1); to = A(sx * (.10 + 1.25 * out ** 1.2), -.02 + .06 * out, -1.); l = lerp(l0, l1, q) * s * (1 + .30 * np.sin(np.pi * np.clip(out * .9, 0, 1))); slip(p + A(0, dy * s, -back * s), to, l, w * s, tint, tip, bend=.10 if out < .5 else -.06)
        tier(19, .06, 1., .50, .56, .105, GREY * 1.05, GREY, -.010, .02); tier(17, .06, .96, .34, .34, .100, GREY * 1.5, PALE, .006, .0); tier(15, .05, .92, .20, .19, .092, PALE * .95, DOWN, .020, -.012); tier(13, .05, .9, .11, .10, .080, DOWN, DOWN, .032, -.022)
    for i in range(9): q = i / 8 - .5; slip(L((q * .14, .05 - abs(q) * .03, -.50)), (q * 1.5, .02, -1), .34 * s, .085 * s, GREY if abs(q) > .1 else GREY * 1.2, DOWN)
    for r_ in range(5):                                                          # the breast's and back's small feathers
        for i in range(9):
            a = np.radians(-150 + i * 37.5); z_ = -.40 + r_ * .20; rr = np.interp(z_, z, r / s); d = A(np.sin(a), np.cos(a), 0); slip(L(A(0, np.interp(z_, z, [.03, .015, -.01, -.025, -.02, .0, .03, .055]), z_ + .10) + d * [rr, rr * .92, 0] * 1.0), A(d[0] * .10, d[1] * .10, -1.), .20 * s, .13 * s, lerp(PALE, GREY, np.clip(d[1] * .6 + .5, 0, 1)) * 1.02, DOWN, up=d, bend=.12)


def sleeping_goose(k):
    """Real, warm, and in the way: neck laid back, bill under a wing. About .62 long, sits at y 0, head end +X."""
    from skimage.measure import marching_cubes
    st = .0085; lo, hi = A(-.42, -.02, -.24), A(.36, .42, .24); g = [np.arange(l, h, st) for l, h in zip(lo, hi)]; G = np.stack(np.meshgrid(*g, indexing='ij'), -1)
    ell = lambda c, r: (np.linalg.norm((G - A(c)) / A(r), axis=-1) - 1) * min(r)
    def bone(p, q, ra, rb): p, q = A(p), A(q); d = q - p; t = np.clip(((G - p) @ d) / (d @ d), 0, 1); return np.linalg.norm(G - p - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
    def melt(a, b, h): t = np.clip(.5 + .5 * (b - a) / h, 0, 1); return b * (1 - t) + a * t - h * t * (1 - t)
    body = melt(ell((0, .135, 0), (.25, .135, .165)), ell((.13, .15, 0), (.13, .13, .135)), .05); body = melt(body, ell((-.27, .165, 0), (.12, .055, .075)), .06)
    N = spline([(.20, .20, .0), (.265, .285, .015), (.20, .345, .035), (.09, .320, .055), (.02, .300, .065)], 9); R_ = np.linspace(.056, .036, 9); neck = None
    for i in range(8): b = bone(N[i], N[i + 1], R_[i], R_[i + 1]); neck = b if neck is None else melt(neck, b, .01)
    f = melt(body, neck, .035); f = melt(f, ell((-.015, .300, .070), (.056, .042, .040)), .012); f = f + .0022 * noise3(G.reshape(-1, 3), 3, 45.).reshape(f.shape)
    V, F, _, _ = marching_cubes(f, 0., spacing=(st,) * 3); V = V + lo; c = lerp(np.tile(GREY * 1.35, (len(V), 1)), PALE * 1.05, np.clip((.12 - V[:, 1]) / .08, 0, 1)[:, None]); d = np.min(np.linalg.norm(V[:, None] - N[None], axis=-1), 1); c = np.where((d < .062)[:, None], A(.24, .205, .18), c); c = np.where((V[:, 0] < -.30)[:, None], DOWN, c) * (1 + .06 * np.sin(V[:, :1] * 260 + 9 * noise3(V, 4, 8.)[:, None]))
    k.add(V, F, V[:, [0, 2]] + V[:, 1:2] * .5, 'paint', np.clip(c, 0, 1), flip=None, crease=80., gloss=.35)
    for i in range(11):                                                          # breast and flanks, small feathers row on row
        for j in range(19):
            x = .25 - i * .030; q = np.radians(-118 + j * 13.1 + (i % 2) * 6.5); h_ = np.sqrt(max(1 - ((x - .06) / .235) ** 2, .02)); p = A(x, .142 + np.cos(q) * .134 * h_, np.sin(q) * .150 * h_); n_ = unit(A((x - .06) * 1.5, np.cos(q), np.sin(q)))
            if p[1] < .03 or np.min(np.linalg.norm(N - p, axis=1)) < .070: continue
            plume(k, p + n_ * .004, (-1, -.18, 0), n_, .062, .042, lerp(GREY, PALE, k.u(.25, .75)), DOWN, bend=.10, rows=4, mat='linen')
    k.ball((-.062, .291, .084), (.052, .020, .021), 'wax', 2, A(.86, .36, .10)); k.tube([(-.030, .312, .104), (-.012, .309, .109), (.004, .312, .106)], .0036, 'wax', 5, n=8, tint=HORN)
    for sz in (-1, 1):                                                           # the folded wing, tier on tier, tips crossed over the tail
        for n, x0, x1, y, l, w, tn, tip, off in ((7, -.02, -.10, .205, .30, .060, HORN * 1.8, GREY, .000), (8, .08, -.08, .185, .20, .060, GREY, PALE, .006), (8, .14, -.05, .165, .14, .060, GREY * 1.25, DOWN, .012), (7, .17, .0, .205, .10, .055, GREY * 1.35, DOWN, .016)):
            for i in range(n):
                q = i / (n - 1); yy = y + .075 * (q - .5) * 1.4; x = lerp(x0, x1, q * .5); zz = .170 * np.sqrt(np.clip(1 - ((yy - .135) / .150) ** 2, .04, 1)) * np.sqrt(np.clip(1 - (x / .30) ** 2, .1, 1)) + off; nrm = A(.0, (yy - .10) * 7, sz); plume(k, (x, yy, sz * zz), (-1, -.05 + .10 * (y - .18), -sz * .20), nrm, l, w, tn * k.u(.92, 1.08), tip, bend=.16, rows=6, mat='linen')
    for i in range(6): q = i / 5 - .5; plume(k, (-.29, .172, q * .09), (-1, .06, q * 1.2), (0, 1, 0), .13, .05, GREY if i % 2 else HORN * 1.9, DOWN, rows=6, mat='linen')
