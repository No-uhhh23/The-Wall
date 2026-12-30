"""What an armourer makes and hangs up. Suits come from suits.py (the game's own
sets); shields, mail, stands and the house's mark are made here."""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path += [os.path.join(HERE, '..', 'emberforge'), os.path.join(HERE, '..', 'lily_house')]
from smithing import *
import fast_simplification      # pip
from scipy.spatial import cKDTree
from kit import decimate

BLUE, OCHRE, CHALK, WINE, MOSSY, TAR = A(.13, .19, .31), A(.60, .40, .13), A(.56, .52, .45), A(.31, .10, .10), A(.19, .25, .15), A(.10, .10, .12)
SUITS = ['wallwarden', 'argent_bastion', 'sunforged', 'outrider', 'gravewatch', 'bogiron', 'stormcrag']
MAIL = A(.37, .37, .385)
MATS = {0: 'metal', 1: 'linen', 2: 'leather', 3: 'glaze', 4: 'linen', 5: 'glaze', 6: 'wax', 7: 'damask'}      # tailor.KIND
_book = None


def suits():
    global _book
    if _book is None:
        p = os.path.join(tempfile.gettempdir(), 'the_wall_suits.npz')
        if not os.path.exists(p): subprocess.check_call([sys.executable, os.path.join(HERE, 'suits.py'), p, ','.join(SUITS)])
        _book = np.load(p)
    return _book


def suit(k, name, parts=('head', 'chest', 'hands', 'legs', 'feet'), keep=.6, bright=1., spread=0., thin=.42):
    """A set as it is worn, standing at the origin, looking along +Z."""
    b = suits()
    for part in parts:
        g = lambda q: b[f'{name}/{part}/{q}'].astype(float); P, F, C, UV, D, T, X = g('P'), b[f'{name}/{part}/F'], g('C'), g('UV'), g('D'), g('T'), g('X'); kind = np.round(C[:, 3] * 8).astype(int)[F[:, 0]]
        w = np.clip(1 - D[:, 0] / np.maximum(T[:, 3] * .02, 1e-4), 0, 1)[:, None] * (T[:, 3:] > 0); col = C[:, :3] * (1 - w) + T[:, :3] * w      # the piping round the edges
        for kd in np.unique(kind):
            f = F[kind == kd]; u, j = np.unique(f, return_inverse=True); f = j.reshape(-1, 3); V = P[u]; o = np.einsum('ij,ij->i', np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]]), g('N')[u][f].sum(1)) < 0; f = np.where(o[:, None], f[:, ::-1], f); c = col[u] ** 1.15; mat = MATS[int(kd)]
            if kd == 0: c = c * .80
            else: g_ = c.mean(1, keepdims=True); c = g_ + (c - g_) * .72; c = c * np.minimum(1, .34 / np.maximum(c.max(1, keepdims=True), 1e-4))      # cloth and hide that have hung in a shop, not on a stage
            n_, uv, x = g('N')[u], UV[u], X[u, 2]
            if thin < 1 and len(f) > 60:      # fewer, larger faces where the plate is smooth; every point keeps the look of the nearest old one
                V2, f = fast_simplification.simplify(V.astype(np.float32), f.astype(np.int32), target_reduction=1 - thin, agg=4); near = cKDTree(V).query(V2)[1]; V, c, n_, uv, x = V2.astype(float), c[near], n_[near], uv[near], x[near]
            k.add(V, f, uv, mat, np.clip(c * bright * (1. if kd == 0 else 1.05), .02, .85), N=n_, flip=False, emit=np.clip(x, 0, 1) * .5, gloss={0: 1.5, 5: 1.6, 2: .6}.get(int(kd), .5))


def dummy(k, h=1.45, base=True, tint=None):
    """The turned wooden figure inside a suit."""
    t = OAK * .9 if tint is None else tint
    k.lathe([(.0, .02), (.09, .02), (.07, .3), (.055, .8), (.10, .92), (.115, 1.05), (.10, 1.2), (.12, 1.38), (.06, 1.47), (.045, 1.52), (.075, 1.62), (.08, 1.70), (.05, 1.78), (0, 1.79)], 'oldwood', 14, t * .7)
    if base: k.block((0, -.03, .02), (.62, .07, .56), 'oldwood', wear=2., tint=t * .85, r=.02, cross=3)


# ------------------------------------------------------------------ shields

def heater(q): return np.sqrt(np.clip(1 - (np.clip(q - .40, 0, 1) / .60) ** 1.75, 0, 1))
def kite(q): return np.where(q < .22, np.sqrt(np.clip(1 - ((.22 - q) / .22) ** 2 * .96, .03, 1)), np.clip(1 - (np.clip(q - .22, 0, 1) / .78) ** 1.6, 0, 1))
def tower_(q): return 1 - .10 * np.abs(q * 2 - 1) ** 8


def charge(kind, x, y):
    """Whether (x, y), -1..1 across and down, belongs to the charge."""
    r = np.hypot(x, y); a = np.arctan2(y, x)
    if kind == 'sun': return (r < .30) | ((r < .62) & (np.abs(((a / (np.pi / 6)) % 1) - .5) < .30 * (1 - (r - .3) / .34)) & (r > .36))
    if kind == 'tower': return ((np.abs(x) < .24) & (np.abs(y + .02) < .40)) | ((np.abs(x) < .34) & (y > -.52) & (y < -.30) & ((np.abs(x) < .09) | (np.abs(x) > .20) | (y > -.40))) | ((np.abs(x) < .36) & (y > .36) & (y < .48))
    if kind == 'chevron': return np.abs(y - np.abs(x) * .9 + .15) < .17
    if kind == 'bend': return np.abs(x - y * .8) < .20
    if kind == 'cross': return (np.abs(x) < .13) | (np.abs(y + .12) < .12)
    if kind == 'quarter': return (x * (y + .1)) > 0
    if kind == 'pale': return np.abs(((x + 1) * 2.5) % 2 - 1) < .5
    if kind == 'wave': return np.abs(((y + .10 * np.sin(x * 7)) * 3) % 2 - 1) < .45
    if kind == 'tree': return ((np.abs(x) < .055) & (y > -.1) & (y < .55)) | (np.hypot(x, y + .22) < .36 * (1 + .13 * np.sin(a * 0 + 7 * np.arctan2(y + .22, x))))
    if kind == 'eye': return ((np.abs(y) < .34 * (1 - (x / .72) ** 2)) & (r > .22)) | (r < .11)
    if kind == 'gyron': return ((a + np.pi) / (np.pi / 4)) % 2 < 1
    return x * 0 > 1


def shield(k, w, h, form=heater, field=BLUE, mark=OCHRE, kind='tower', mat='paint', rim=SOOT, boss=False, curve=.10, wear=1., res=.017, seed=None, back=True, gloss=.8):
    """A painted shield in XY facing +Z, its middle at the origin. Paint is worn through at the edges and where it was struck."""
    sd = k.seed() if seed is None else seed; n = max(16, int(h / res)); m = max(12, int(w / res)); u = np.linspace(-1, 1, m + 1); q = np.linspace(0, 1, n + 1)
    rnd = form == 'round'; e = np.linspace(0, 1, n // 2 + 1); th = np.linspace(0, 2 * np.pi, 3 * m + 1)
    if rnd: X = np.outer(e, np.cos(th)); Y = np.outer(e, np.sin(th)); lip = e[:, None] * np.ones_like(X); S = np.sqrt(np.clip(1 - .55 * lip ** 2, 0, 1)); Z = curve * (S - S.min())
    else: g = form(q); X = np.outer(g, u); Y = np.outer(1 - 2 * q, np.ones(m + 1)) + (.10 * (1 - np.abs(X) ** 2 * 1.) * np.clip(1 - q * 6, 0, 1)[:, None] if form is heater else 0); lip = np.maximum(np.abs(u)[None] * np.ones_like(X), np.where(q > .5, 0, 1 - q * 9)[:, None]); Z = curve * (1 - X ** 2) * (1 - .25 * np.abs(Y))
    P = np.stack([X * w / 2, Y * h / 2, Z], -1); fl = P.reshape(-1, 3); nz = noise3(fl + sd, sd, 6.).reshape(X.shape); fine = noise3(fl + sd, sd + 1, 23.).reshape(X.shape)
    on = charge(kind, X * (w / h if rnd else 1) * 1.05, -Y); t = np.where(on[..., None], A(mark), A(field)) * (1 + .10 * nz + .07 * fine)[..., None]
    bare = np.clip((nz * .55 + fine * .6 + 1.1 * np.clip(lip - .80, 0, 1) * 4 - 1.05 + .16 * wear) * 4, 0, 1); g_ = np.random.default_rng(sd + 3)
    for _ in range(int(4 * wear)):                                               # old cuts
        c = g_.uniform(-.6, .6, 2); a = g_.uniform(0, np.pi); d = A(np.cos(a), np.sin(a)); v = np.stack([X, Y], -1) - c; al = v @ d; ac = np.abs(v @ A(-d[1], d[0])); hit = (np.abs(al) < g_.uniform(.12, .35)) & (ac < .035); bare = np.where(hit, 1., bare); P[..., 2] -= .004 * hit
    t = lerp(t, A(.42, .33, .24) if mat == 'paint' else STEEL * 1.1, bare[..., None] * .85); F = quads(*X.shape); UV = P[..., :2].reshape(-1, 2)
    a, b, c = fl[F[len(F) // 2]]; k.add(P.reshape(-1, 3), F, UV, mat, np.clip(t.reshape(-1, 3), 0, 1), flip=bool(np.cross(b - a, c - a)[2] < 0), crease=60., gloss=gloss)
    if back: Q = P - [0, 0, .014]; k.add(Q.reshape(-1, 3), F, UV, 'oldwood', OAK * .8, flip=not bool(np.cross(b - a, c - a)[2] < 0), crease=60.)
    if rnd: E = P[-1]
    else: E = np.vstack([P[0], P[1:, -1], P[-2:0:-1, 0], P[0, :1]])
    E = E[np.r_[True, np.linalg.norm(np.diff(E, axis=0), axis=1) > 1e-4]]; k.tube(E - [0, 0, .006], .0115, 'metal', 7, n=min(len(E), 90), tint=rim, caps=False, flip=None)
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(E, axis=0), axis=1))]; N_ = int(L[-1] / .13); mid = E.mean(0)
    for s in np.linspace(0, 1, N_, endpoint=False): p = A([np.interp(s * L[-1], L, E[:, j]) for j in range(3)]); d = unit((mid - p) * [1, 1, 0]); k.ball(p + d * .026 + [0, 0, .006 + .02 * curve], .0075, 'metal', 1, A(rim) * 1.8)
    if boss:
        with k.at((0, 0, curve * .42 if rnd else curve), pitch=90): k.lathe([(0, .062), (.03, .058), (.055, .040), (.070, .012), (.095, .006), (.098, 0), (0, 0)], 'metal', 24, A(rim) * 1.7, gloss=1.4); [k.ball((.084 * np.cos(q_), .008, .084 * np.sin(q_)), .007, 'metal', 1, BRASS) for q_ in np.linspace(0, 6.28, 7)[:-1]]


def wallmark(w, h, px=260):
    """The house's mark: a warden's shield with the Wall's tower on it, two spears behind."""
    def sh(d, p, g=0.): q = np.linspace(0, 1, 60); x = heater(q) * (.36 - g); y = .06 + g + q * (.88 - 2 * g); d.polygon([((.5 + a) * w * p, b * h * p) for a, b in zip(x, y)] + [((.5 - a) * w * p, b * h * p) for a, b in zip(x[::-1], y[::-1])], fill=255)
    def tw(d, p): d.polygon([(x * w * p, y * h * p) for x, y in ((.34, .22), (.41, .22), (.41, .28), (.465, .28), (.465, .22), (.535, .22), (.535, .28), (.59, .28), (.59, .22), (.66, .22), (.66, .37), (.60, .42), (.60, .66), (.66, .72), (.34, .72), (.40, .66), (.40, .42), (.34, .37))], fill=255)
    def gate(d, p): d.polygon([(x * w * p, y * h * p) for x, y in ((.465, .72), (.465, .58), (.48, .54), (.50, .525), (.52, .54), (.535, .58), (.535, .72))], fill=255)
    def sp(d, p):
        for s in (1, -1): X = lambda x: (.5 + s * (x - .5)) * w * p; d.line([(X(.08), .98 * h * p), (X(.92), .06 * h * p)], fill=255, width=int(.035 * w * p)); d.polygon([(X(.92), .0), (X(.985), .03 * h * p), (X(.88), .13 * h * p), (X(.85), .09 * h * p)], fill=255)
    m = [mask(w, h, f, px) for f in (sh, lambda d, p: sh(d, p, .05), tw, gate, sp)]
    return puff(m[0].shape, w, [(m[4] * (m[0] < .5), .006, .010, .02), (m[0], .010, .012, .02), (m[1] * (m[0] > .5), -.004, .004, .01), (m[2] * (m[3] < .5), .010, .014, .03)])


# ------------------------------------------------------------------ mail and small things

def hauberk(k, w=.50, h=.92, sleeve=.30, tint=STEEL * .85, trim=BRASS):
    """A mail shirt hanging from a cross bar: shoulders at the origin, front toward +Z."""
    n, m = 26, 41; th = np.linspace(0, 2 * np.pi, m); q = np.linspace(0, 1, n)[:, None]; fold = .012 * np.sin(th * 7 + q * 2) * q
    rx = w / 2 * (.86 + .22 * q ** 1.4) * np.clip(.42 + q * 9, 0, 1) + fold; rz = .10 * (1 + .25 * q) * np.clip(.5 + q * 6, 0, 1) + fold; P = np.dstack([rx * np.cos(th), -q * h * np.ones(m) + .012 * np.cos(th * 9) * (q > .96), rz * np.sin(th)])
    k.sheet(P, 'knit', tint=tint, thick=0, gloss=1.7); E = P[-1]; k.tube(np.vstack([E, E[:1]]), .006, 'metal', 6, n=60, tint=trim, caps=False, flip=None)
    for s in (-1, 1):
        t = np.linspace(0, 1, 12)[:, None]; a = np.linspace(0, 2 * np.pi, 19); c = A(s * w * .36, -.06, 0) + t[..., None] * A(s * sleeve * .72, -sleeve * .86, 0); r = .078 - .012 * t; d = unit(A(s * .72, -.86, 0)); u = A(-d[1], d[0], 0)
        P = c + (r * np.cos(a))[..., None] * u + (r * np.sin(a))[..., None] * A(0, 0, 1); k.sheet(P, 'knit', tint=tint * .95, gloss=1.7); k.tube(P[-1], .0055, 'metal', 6, n=24, tint=trim, caps=False, flip=None)
    k.board((-w * .52, .0, 0), (w * .52, .0, 0), .05, .035, 'oldwood', tint=OAK, round=(.02, .02))


def rings(k, c, n, spread, tint=STEEL):
    for i in range(n):
        with k.at(A(c) + [k.r.normal() * spread, .002 * (i % 3), k.r.normal() * spread], yaw=k.u(0, 360), pitch=k.u(-14, 14)): a = np.linspace(0, 6.283, 8); k.tube(np.c_[np.cos(a) * .008, a * 0, np.sin(a) * .008], .0016, 'metal', 4, n=8, tint=tint * k.u(.8, 1.3), caps=False, flip=None)


def helmpost(k, p, name, h=.30, keep=.7, yaw=0.):
    """A helm on a turned post."""
    with k.at(p, yaw=yaw):
        k.lathe([(0, 0), (.085, 0), (.088, .015), (.04, .035), (.022, .07), (.020, h - .10), (.05, h - .06), (.072, h - .02), (.074, h + .05), (.05, h + .11), (0, h + .12)], 'oldwood', 18, OAK)
        b = suits()[name + '/head/P']; mid = (b.max(0) + b.min(0)) / 2; lo = 1.60
        with k.at((0, h - lo + .02, 0)): suit(k, name, ('head',), keep)


def banner(k, w, h, field, mark, size=.62, seed=0, tail=.18, wind=.02, pole=True):
    """Hanging in XY from the origin down, its face toward +Z."""
    n, m = 74, 47; u, v = np.meshgrid(np.linspace(-w / 2, w / 2, m), np.linspace(0, 1, n)); y = -v * (h - tail * np.abs(u) / (w / 2)); z = wind * np.sin(u * 9 / w + v * 3 + seed) * v; edge = (np.abs(u) > w / 2 - w / 15) | (v > .955)
    X, Y = u / size * 2, (-y - h * .43) / size * 2; q = (Y + 1.12) / 2.3; hw = np.where((q > 0) & (q < 1), heater(np.clip(q, 0, 1)), 0) * .92; inside = np.abs(X) < hw - .10; line = (np.abs(X) < hw) & ~inside; on = edge | (inside & charge('tower', X * 1.15, Y * 1.1)) | line      # woven in: the tower in its shield
    k.sheet(np.dstack([u, y, z]), 'damask', tint=np.where(on[..., None], A(mark) * 1.15, np.where(inside[..., None], A(field) * .62, A(field))), thick=0)
    if pole: k.tube([(-w / 2 - .07, .012, 0), (w / 2 + .07, .012, 0)], .016, 'oldwood', 8, n=5, tint=OAK * .8); [k.ball((s * (w / 2 + .09), .012, 0), .026, 'metal', 2, BRASS) for s in (-1, 1)]
