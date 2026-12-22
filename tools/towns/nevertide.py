"""Nevertide, the fleet that woke up in the desert: real hulls standing in red
sand, one of them upside down, coral that should not be growing, and a
lighthouse for no sea. docs/BEYOND_TOWNS.md

A ship's own space: its length along X, bow toward +X, the way in on its +Z side.
"""
import numpy as np
from tkit import *          # noqa: F401,F403
from tkit import TownKit, S, TAU, disc, arch
import plan, yard
from stillreed import hammock
T = 'nevertide'; GROUND = (.42, .15, .07, 1); SOLO = set(plan.HOUSES[T])
TURQ, CORAL, CREAM, NAVY, OCHRE, WHITE = (.32, .45, .43), (.50, .34, .28), (.53, .49, .41), (.26, .32, .38), (.51, .42, .28), (.52, .51, .48)
OLD, DARK, ROPE = (.47, .42, .36), (.33, .27, .22), (.50, .44, .34); IRON, BRASS = (.42, .38, .36), (.56, .44, .24); AMBER = (1., .62, .28); SAILS = [(.54, .49, .41), (.52, .42, .34), (.40, .47, .46), (.52, .36, .30)]
REEF = [(.62, .34, .32), (.62, .44, .30), (.56, .50, .44), (.50, .34, .48), (.36, .50, .50)]; K0 = -1.35


def rect(c, w, y0, h):
    f = lambda s, y: np.maximum(np.abs(s - c) - w / 2, np.maximum(y0 - y, y - y0 - h)); f.at, f.y0, f.w, f.h = c, y0, w, h; f.line = [(c + w / 2, y0), (c + w / 2, y0 + h * .5), (c + w / 2, y0 + h), (c, y0 + h), (c - w / 2, y0 + h), (c - w / 2, y0 + h * .5), (c - w / 2, y0)]; return f


def upside(h, top):
    """The same opening for a hull that lies on its deck: heights counted down from top."""
    f = lambda s, y: h(s, top - y); f.at, f.y0, f.w, f.h = h.at, top - h.y0 - h.h, h.w, h.h; f.line = [(a, top - b) for a, b in h.line]; return f


def low(h):
    """Openings are given above the sand; a hull counts from its keel."""
    f = lambda s, y: h(s, y + K0); f.at, f.y0, f.w, f.h = h.at, h.y0 - K0, h.w, h.h; f.line = [(a, b - K0) for a, b in h.line]; return f


class Hull:
    """L long, B half as wide, its rail H over the sand amidships, its keel under it. u -1 (stern) .. 1 (bow), v metres up from the keel."""
    def __init__(s, k, L, B, H, bow=1.5, castle=0., cut=-.44, paint=(CORAL, TURQ, CREAM), ends=(-1, 1), strake=.40):
        s.k, s.L, s.B, s.H, s.bow, s.castle, s.cut, s.paint, s.ends, s.st = k, L, B, H, bow, castle, cut, paint, ends, strake; s.V = H - K0; s.half = L / 2; s.sd = k.seed(); s.M = k.M.copy(); s.flip = False

    def width(s, u, v):
        h = np.clip(v / s.V, 0, 1); f, a = np.clip(u, 0, 1), np.clip(-u, 0, 1); q = .47 + 1.25 * f ** 3. + 1.5 * a ** 3; return s.B * (1 - f ** 2.15) ** .76 * (1 - .40 * a ** 2.) * np.sin(np.pi / 2 * np.clip(h / .74, 1e-4, 1)) ** q * (1 - .15 * S(.70, 1, h)) + .13
    def rail(s, u): return 1.3 * s.bow * np.clip(u, 0, 1) ** 2.1 + .75 * np.clip(-u, 0, 1) ** 2 + s.castle * S(s.cut + .02, s.cut - .04, u)
    def x(s, u, v): h = np.clip(v / s.V, 0, 1.2); return u * s.half + np.clip(u, 0, 1) ** 4 * h ** 1.3 * s.L * .10 - np.clip(-u, 0, 1) ** 4 * h * s.L * .045
    def y(s, u, v): h = v / s.V; return K0 + v + s.rail(u) * h ** 1.5 + .9 * np.clip(u - .55, 0, 1) ** 2 * (1 - h) * 3
    def hang(s, h, u):
        """An opening given in heights over the sand, for a place where the rail (and all planks under it) sweeps up."""
        t = np.linspace(0, s.V * 1.05, 200); at = lambda y: float(np.interp(y, s.y(u + 0 * t, t), t)); g = rect(h.at, h.w, at(h.y0), at(h.y0 + h.h) - at(h.y0)); g.raw = 1; return g
    def p(s, u, v, sg=1, off=0.): u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)); return np.stack([s.x(u, v), s.y(u, v), sg * (s.width(u, v) + off)], -1)
    def lap(s, v): f = v / s.st - np.floor(v / s.st + 1e-6); return .05 * (1 - f) + .012 * (f < .02)
    def out(s, sg, off=0.): return lambda u, v: s.p(u, v, sg, off + .02)
    def inside(s, P):
        q = (P - s.M[:3, 3]) @ s.M[:3, :3]; q = q * [1, -1, -1] + [0, s.top, 0] if s.flip else q; u, v = q[:, 0] / s.half, q[:, 1] - K0; return (np.abs(q[:, 2]) < s.width(np.clip(u, -1, 1), np.clip(v, 0, s.V)) - .16) & (u > s.ends[0] * .97) & (u < min(s.ends[1], .9)) & (v < s.lid - .02 if not s.flip else v > .1)

    def skin(s, holes={1: (), -1: ()}, room=True, lid=3.4, wale=.80):
        """Lapped strakes in three paints, chipped; bare timber within."""
        k = s.k; s.lid = lid - K0; ul = np.linspace(*s.ends, int(s.L * (s.ends[1] - s.ends[0]) / 2 / .55) + 1); n = int(np.ceil(s.V / s.st)); e = np.arange(0, n + 1) * s.st; vl = np.clip(np.sort(np.r_[e, e[1:] - .02]), 0, s.V); vl = np.unique(vl); g = np.random.default_rng(s.sd); T_ = g.uniform(.80, 1.12, (n + 2, 40, 1)); bot, side, top = (A(c) for c in s.paint); odd = g.random((n + 2, 40)) < .07
        def tone(P, u, v):
            i = np.clip((v / s.st + 1e-6).astype(int), 0, n + 1); j = np.clip(((u + 1) * 8 + (i % 3) * .33).astype(int), 0, 39); h = v / s.V; c = np.where((h < .36)[:, None], bot, np.where((h < wale)[:, None], side, top)); c = np.where(odd[i, j][:, None], A(OLD) * 1.05, c) * T_[i, j]; rust = noise3(P * [1, .25, 1], s.sd, .9); c = lerp(c, A([.54, .50, .43]), np.clip(.10 + .20 * S(.35, 1., h) + .30 * noise3(P * [.7, .5, .7], s.sd + 3, .55), 0, .55)[:, None]); c = c * (1 - .16 * np.clip(rust, 0, 1.5))[:, None]; sand = S(1.0, 0., P[:, 1] - s.k.M[1, 3]) * .5 if not s.flip else 0 * h; return np.clip(c * (1 - sand[:, None]) + A([.55, .33, .22]) * sand[:, None], 0, 1)
        uv = lambda u, v: np.stack([v * .7, u * s.half * .7], -1)
        for sg in (1, -1):
            H = [low(h) if not getattr(h, 'raw', 0) else h for h in holes.get(sg, ())]; k.wall(lambda u, v: s.p(u, v, sg, s.lap(v)), s.ends, (0, s.V), .3, H, 'paint', s.half, tone=tone, uv=uv, lines=(ul, vl), crease=35.); k.wall(s.out(sg), s.ends, (0, s.V), .9, [h for h in H if h.h > 1.3], metric=s.half, skin=False, solid=1.0, kind='wood')
            if room: k.wall(s.out(sg, -.17), s.ends, (0, s.V), .5, H, 'oldwood', s.half, inside=True, tone=lambda P, u, v: np.clip(A(OLD) * T_[np.clip((v / s.st).astype(int), 0, n + 1), np.clip(((u + 1) * 8).astype(int), 0, 39)] * 1.05, 0, 1), uv=uv)
            for h in H: h.h < 40 and k.rim(h, s.out(sg, .02), s.out(sg, -.17), s.half, 'oldwood', DARK, n=2, solid=False)
            for v, r, c in ((s.V, .10, OLD), (s.V * wale, .085, OLD), (s.V * .36 + .02, .045, DARK)):                             # rail and wales
                u = np.linspace(*s.ends, 50); ok = np.all([h(u * s.half, 0 * u + v) > .02 for h in H if h.h < 90 and v < s.V] + [np.abs(u * s.half - h.at) > h.w / 2 for h in H if v == s.V and h.y0 + h.h > s.V] + [u < 9], 0); j = np.flatnonzero(np.diff(np.r_[0, ok, 0])); P = s.p(u, 0 * u + v, sg, .03)
                for a, b in zip(j[::2], j[1::2]): b - a > 2 and k.sweep(P[a:b], [(-r, -r * .8), (r, -r * .8), (r * 1.05, r * .7), (-r, r * .8)], 'oldwood', (0, 1, 0), tint=A(c) * k.u(.9, 1.1))
        k.shells.setdefault(k.house, s)

    def keel(s, rudder=True, mats=OLD):
        k = s.k; u = np.linspace(max(s.ends[0], -1), s.ends[1] * .93, 26); C = np.stack([s.x(u, 0 * u), s.y(u, 0 * u) - .10, 0 * u], 1)
        if s.ends[1] >= 1: v = np.linspace(0, s.V * 1.06, 12); C = np.vstack([C[:-1], np.stack([s.x(1 + 0 * v, v) + .10, s.y(1 + 0 * v, v), 0 * v], 1)])
        k.sweep(C, [(-.15, -.22), (.15, -.22), (.17, .16), (-.17, .16)], 'oldwood', (0, 0, 1) if False else (0, 1, .01), tint=mats)
        if s.ends[0] <= -1:
            v = np.linspace(0, s.V * .80, 8); C = np.stack([s.x(-1 + 0 * v, v) - .12, s.y(-1 + 0 * v, v), 0 * v], 1); k.tube(C, .17, 'oldwood', 7, tint=mats)
            if rudder:
                for i in range(4): w = lambda t: .22 + .34 * i * (1 - .45 * t); a, b = C[0] + [-w(0), .1, 0], C[-1] + [-w(1) * .8, -.2, 0]; k.board(a, b, .36, .13, 'paint', up=(0, 0, 1), tint=A(s.paint[1 if i < 3 else 0]) * k.u(.85, 1.1), step=.6)
                for t in (.18, .5, .82): q = C[0] + (C[-1] - C[0]) * t; k.board(q + [.1, 0, 0], q - [1.35 - .5 * t, -.06, 0], .12, .19, 'iron', tint=IRON, step=.5)

    def transom(s, wins=(), door=None):
        """The flat of the stern, with its row of windows."""
        k = s.k; f = lambda q, v: np.stack([s.x(-1 + 0 * q, v) - .01, s.y(-1 + 0 * q, v), q * s.width(-1 + 0 * q, v)], -1); W = [s.hang(w, -1.) for w in wins]; M = s.B * .64; k.wall(f, (-1, 1), (0, s.V), .4, W, 'paint', M, tone=lambda P, q, v: np.clip(np.where((v / s.V < .5)[:, None], A(s.paint[1]), A(s.paint[2])) * (.9 + .1 * np.floor(v * 3 % 2))[:, None], 0, 1), uv=lambda q, v: np.stack([v * .7, q * M * .7], -1), solid=1., kind='wood')
        for w in W: k.glazing(w, lambda q, v: f(q, v) - [.03, 0, 0], lambda q, v: f(q, v) + [.1, 0, 0], M, .3, 'pane', (.54, .46, .32), .5, 'oldwood'); line(k, lambda q, v: f(q, v) - [.06, 0, 0], w, M, .07, s.paint[2])

    def port(s, h, sg=1, emit=.45, lid=None):
        """A lit window or port; lid: the paint of the flap that is propped open over it."""
        k = s.k; q = low(h) if not getattr(h, 'raw', 0) else h; k.glazing(q, s.out(sg), s.out(sg, -.15), s.half, .5, 'pane', (.54, .46, .32), emit, None); line(k, s.out(sg, .05), q, s.half, .06, BRASS if lid is None else OLD, 'metal' if lid is None else 'oldwood')
        if lid is not None:
            a, b = (s.p(np.array([(q.at + d * q.w * .55) / s.half]), np.array([q.y0 + q.h + .05]), sg, .06)[0] for d in (-1, 1)); o = A([0, .28, sg * 1.]) * q.h * .9; k.sheet(np.stack([a + (b - a) * t + o * np.linspace(0, 1, 3)[:, None] for t in (0, .5, 1)], 1), 'paint', tint=lid, thick=.06)

    def ribs(s, us, v0=0., v1=None, sgs=(1, -1), r=.12, broken=.0):
        k = s.k
        for u in us:
            for sg in sgs: v = np.linspace(v0, (v1 or s.V) * (1 - broken * k.u(0, 1)), 10); k.tube(s.p(u, v, sg, -.12), np.linspace(r * 1.15, r * .8, 10), 'oldwood', 6, tint=A(OLD) * k.u(.75, 1.05), n=10)

    def flat(s, y, u0, u1, w=.27, kind='wood', tint=OLD, inset=.14, gap=None, skin=True, beams=0.):
        """A deck or a floor, to the shape of the hull."""
        k = s.k; W = lambda x, yy=y: s.width(x / s.half, yy - K0) - inset
        if skin: k.boards(lambda x, z: u0 * s.half < x < u1 * s.half and abs(z) < W(x) and (gap is None or not gap(x, z)), (u0 * s.half, -s.B - .2), (u1 * s.half, s.B + .2), y, w, 'oldwood', tint, 'x', .06, step=2.2)
        x = np.linspace(u0, u1, 15) * s.half; P = np.stack([np.stack([x, 0 * x + y, -W(x) - .05], 1), np.stack([x, 0 * x + y, W(x) + .05], 1)], 1)
        if gap is None: k.solid(np.vstack([P.reshape(-1, 3), P.reshape(-1, 3) - [0, .25, 0]]), np.vstack([quads(15, 2), quads(15, 2)[:, ::-1], quads(15, 2) + 30, quads(15, 2)[:, ::-1] + 30]), kind)
        else:
            zz = np.linspace(-1, 1, 13); Q = np.stack([np.stack([x, 0 * x + y, (W(x) + .05) * z], 1) for z in zz], 1); F = quads(15, 13); m = Q.reshape(-1, 3)[F].mean(1); F = F[[not gap(a[0], a[2]) for a in m]]; k.solid(Q.reshape(-1, 3), np.vstack([F, F[:, ::-1]]), kind)
        if beams:
            for q in np.arange(u0 * s.half + .5, u1 * s.half, beams): b = W(q) + .05; gap is None and k.board((q, y - .16, -b), (q, y - .16, b), .20, .20, 'oldwood', tint=DARK, step=2.)

    def bulkhead(s, u, y0, y1, tint=OLD, face=1, holes=(), mat='oldwood'):
        """A planked wall across the hull."""
        k = s.k; x = u * s.half; w = lambda y: s.width(u, y - K0) - .1; W = float(w((y0 + y1) / 2)); n = int(2 * s.B / .3)
        for i in range(n):
            z = (i + .5) / n * 2 * s.B - s.B; ys = [q for q in np.linspace(y0, y1, 14) if w(q) > abs(z) + .08]
            if len(ys) > 1: k.board((x, ys[0], z), (x, ys[-1], z), 2 * s.B / n - .012, .06, mat, up=(1, 0, 0), tint=A(tint) * k.u(.82, 1.12), step=.9)
        P = A([[x, y, z * w(y)] for y in np.linspace(y0, y1, 5) for z in (-1, 1)]); k.solid(P, np.vstack([quads(5, 2), quads(5, 2)[:, ::-1]]), 'wood')


def line(k, f, h, metric, r, tint, mat='oldwood', n=30):
    """A moulding round an opening."""
    L = A(h.line); L = np.vstack([L, L[:1]]); C = np.vstack([np.linspace(a, b, max(2, int(np.linalg.norm(b - a) / .12)) + 1)[:-1] for a, b in zip(L[:-1], L[1:]) if np.linalg.norm(b - a) > 1e-6] + [L[:1]]); k.tube(f(C[:, 0] / metric, C[:, 1]), r, mat, 6, n=len(C), tint=tint, caps=False)


def lantern(k, p, s=1.5, power=22., chain=.3): props.lantern(k, p, s, tint=BRASS, color=AMBER, power=power, chain=chain)


def leaf(k, sg, w, h, tint, round_=False):
    """A ship's door: painted boards, brass porthole, iron straps, a rope for a handle."""
    n = max(3, int(w / .22))
    for i in range(n):
        x = (i + .5) / n * w; t = h if not round_ else h - w / 2 + np.sqrt(max((w / 2) ** 2 - (x - w / 2) ** 2, .02)); k.board((sg * x, .02, 0), (sg * x, t, 0), w / n - .006, .07, 'paint', up=(0, 0, 1), tint=A(tint) * k.u(.84, 1.12), step=.8)
    for y in (.4, h * .74):
        for z in (-.045, .045): k.board((0, y, z), (sg * w * .86, y, z), .09, .02, 'iron', up=(0, 0, 1), tint=IRON, step=.5)
    a = np.linspace(0, TAU, 21); [k.tube(np.stack([sg * w / 2 + .17 * np.cos(a), h * .60 + .17 * np.sin(a), 0 * a + z], 1), .03, 'metal', 6, n=21, tint=BRASS, caps=False) for z in (-.05, .05)]
    for z, f in ((.045, True), (-.045, False)): k.add(np.vstack([[[sg * w / 2, h * .60, z]], np.stack([sg * w / 2 + .16 * np.cos(a[:-1]), h * .60 + .16 * np.sin(a[:-1]), 0 * a[:-1] + z], 1)]), np.stack([np.zeros(20, int), np.arange(1, 21), np.arange(20) % 20 * 0 + (np.arange(1, 21) % 20) + 1], 1), np.vstack([[[.5, .5]], np.stack([.5 + .3 * np.cos(a[:-1]), .5 + .3 * np.sin(a[:-1])], 1)]), 'glaze', (.30, .46, .46), emit=.25, flip=not f)
    k.tube([(sg * w * .82, h * .50, .06), (sg * w * .84, h * .45, .11), (sg * w * .82, h * .40, .06)], .02, 'rope', tint=ROPE)


def doorway(k, hull, h, name, tint, sg=1, step=True):
    """The hole somebody sawed in the side: a stout frame, a lantern, two steps up out of the sand."""
    q = low(h); line(k, hull.out(sg, .05), q, hull.half, .10, DARK); a = hull.p(np.array([h.at / hull.half]), np.array([q.y0 + 1.0]), sg, -.02)[0]; a[1] = h.y0; k.hang(name, tuple(a), 0 if sg > 0 else 180, h.w - .1, h.h - .05, lambda kk, s_: leaf(kk, s_, h.w - .1, h.h - .05, tint, True), swing=112.); z = a[2]
    if step:
        for i, (y, d) in enumerate(((h.y0 - .02, .45), (h.y0 - .17, .85))): k.board((h.at - h.w * .7, y - .05, z + sg * (d - .1)), (h.at + h.w * .7, y - .05, z + sg * (d - .1)), .42, .12, 'oldwood', tint=OLD)
        k.ramp([(h.at, h.y0, z - sg * .7), (h.at, h.y0, z + sg * .55), (h.at, -.05, z + sg * 1.5)], h.w + .5, 'wood')
    b = hull.p(np.array([(h.at + h.w * .5 + .45) / hull.half]), np.array([q.y0 + h.h + .15]), sg, .0)[0]; k.tube([b, b + [0, .12, sg * .4], b + [0, .02, sg * .62]], .03, 'iron', 6, tint=IRON); lantern(k, tuple(b + [0, -.52, sg * .62]), 1.5, 26.)


def coral(k, p, s=1., n=5):
    """Fresh coral, in sand."""
    p = A(p); kind = int(k.r.integers(4)); c = A(k.pick(REEF)) * k.u(.9, 1.1)
    if kind <= 1:
        def grow(a, d, L, r, m):
            b = a + d * L; k.tube([a, (a + b) / 2 + k.r.normal(0, L * .07, 3), b], (r, r * .85, r * .72), 'coral', 6, n=4, tint=np.clip(c * (1 + .12 * (4 - m)), 0, 1), emit=.05)
            if m > 0:
                for _ in range(2 if m < 3 else 3): e = unit(d + k.r.normal(0, .55, 3) + [0, .35, 0]); grow(b, e, L * k.u(.62, .85), r * .74, m - 1)
            else: k.ball(b, r * .95, 'coral', 1, np.clip(c * 1.4, 0, 1), emit=.12)
        for _ in range(max(1, n // 3)): grow(p + k.r.normal(0, .12 * s, 3) * [1, 0, 1], unit(k.r.normal(0, .35, 3) + [0, 1, 0]), .34 * s, .065 * s, 3)
    elif kind == 2:                                                      # a fan
        a = k.u(0, TAU); X = A([np.cos(a), 0, np.sin(a)]); g, q = np.meshgrid(np.linspace(-1, 1, 11), np.linspace(0, 1, 7)); P = p + (X * (np.sin(g * 1.15) * q)[..., None] + A([0, 1, 0]) * (np.cos(g * 1.15) * q * (1 + .1 * np.sin(g * 14)))[..., None] + A([-X[2], 0, X[0]]) * (.12 * np.sin(g * 4 + q * 2) * q)[..., None]) * s * .9; k.sheet(P, 'coral', tint=c, thick=.04, emit=.06)
    else:                                                                # brains and cushions
        for _ in range(n): r = s * k.u(.12, .34); q = p + k.r.normal(0, .3 * s, 3) * [1, 0, 1]; k.ball(q + [0, r * .3, 0], (r, r * .75, r), 'coral', 2, A(k.pick(REEF)) * k.u(.85, 1.1), lump=.12, emit=.04)


def reef(k, hull, us, sgs=(1, -1), y=0., skip=lambda x, sg: False, s=(.6, 1.3)):
    """What grows along a keel."""
    for u in us:
        for sg in sgs:
            uu = float(np.clip(u + k.u(-.03, .03), -.97, .97)); q = hull.p(np.array([uu]), np.array([y - K0]), sg, k.u(.05, .5))[0]
            if not skip(q[0], sg): coral(k, (q[0], y - .08, q[2]), k.u(*s))
            for _ in range(5):                                           # barnacles on the planks above
                v = y - K0 + abs(k.r.normal(0, .8)); a = float(np.clip(uu + k.u(-.06, .06), -.97, .97)); b = hull.p(np.array([a]), np.array([v]), sg, .05)[0]
                if not skip(b[0], sg): k.ball(b, k.u(.05, .12), 'coral', 1, A((.56, .53, .48)) * k.u(.85, 1.1), lump=.2)


def sail(k, a, b, drop, belly=(0, 0, .8), torn=.4, tint=None, hem=None, patches=3):
    """Old canvas on a yard from a to b: bellied, torn along the foot, holes in it, still working."""
    a, b, belly = A(a), A(b), A(belly); w = np.linalg.norm(b - a); nu, nv = max(9, int(w / .32)), max(8, int(drop / .32)); q, t = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv)); sd = k.seed(); edge = 1 - torn * np.clip(.35 + .55 * smooth1(q[0] * w * 1.1, sd) + .35 * smooth1(q[0] * w * 4., sd + 1), 0, 1); pinch = .10 * np.sin(np.pi * t) * (1 - 2 * q)
    P = a + (b - a) * (q + pinch)[..., None] - A([0, 1, 0]) * (t * edge[None] * drop + .12 * np.sin(q * np.pi * 5) ** 2 * (1 - t) * .3)[..., None] + belly * (np.sin(np.pi * np.clip(t * .8 + .1, 0, 1)) * np.sin(np.pi * np.clip(q * .9 + .05, 0, 1)))[..., None] + belly * (.06 * np.sin(q * 23 + t * 3))[..., None]
    F = quads(nv, nu); m = np.stack([q.ravel()[F].mean(1) * w, t.ravel()[F].mean(1) * drop, 0 * F[:, 0]], 1); F = F[noise3(m, sd + 2, .55) < 1.75 - .75 * m[:, 1] / drop]; tt = A(tint if tint is not None else k.pick(SAILS)); tn = np.clip(tt * (1 - .10 * np.floor(q * w / 1.1 % 2))[..., None], 0, 1).reshape(-1, 3)
    with k.surface('leaf'): k.add(P.reshape(-1, 3), F, np.stack([q * w * .5, t * drop * .5], -1).reshape(-1, 2), 'canvas', tn, sway=(t ** 1.5).ravel(), flip=False, crease=80., weld=False)
    for i in range(int(w / .7)): c = a + (b - a) * (i + .5) / int(w / .7); k.lash(c, b - a, .12, .05, tint=ROPE) if k.coarse >= 1 else k.tube([c + [0, .12, 0], c + [.05, -.12, .05]], .015, 'rope', 4, n=2, tint=ROPE)
    return P


def shade(k, pts, sag=.7, tint=None):
    """A patched sail stretched over a street between four points."""
    a, b, c, d = (A(p) for p in pts); q, t = np.meshgrid(np.linspace(0, 1, 15), np.linspace(0, 1, 15)); P = (a * ((1 - q) * (1 - t))[..., None] + b * (q * (1 - t))[..., None] + c * (q * t)[..., None] + d * ((1 - q) * t)[..., None]); m = P.mean((0, 1)); P = P + (m - P) * (.16 * (4 * q * (1 - q) * (1 - 4 * t * (1 - t)) + 4 * t * (1 - t) * (1 - 4 * q * (1 - q))))[..., None]; P[..., 1] -= sag * 4 * q * (1 - q) * 4 * t * (1 - t) * .5 + sag * .3; w = np.linalg.norm(b - a); sd = k.seed(); F = quads(15, 15); g = P.reshape(-1, 3)[F].mean(1); F = F[noise3(g, sd, .5) < 1.9]
    with k.surface('leaf'): k.add(P.reshape(-1, 3), F, np.stack([q, t], -1).reshape(-1, 2) * w * .4, 'canvas', A(tint if tint is not None else k.pick(SAILS)), sway=(4 * q * (1 - q) * t).ravel(), flip=False, crease=80., weld=False)
    for p, e in zip((a, b, c, d), (P[0, 0], P[0, -1], P[-1, -1], P[-1, 0])): k.line(p, e, .02, .02, n=3, tint=ROPE)


def mast(k, p, h, r=.24, yards=((.62, 6.), (.88, 4.)), sails=(.5,), rake=(0, 0), belly=(.0, 0, 1.), top=None, hull=None, x=0., nest=False, flag=True, across=True):
    """A mast, its yards across the ship, its canvas, its shrouds down to the rail."""
    p = A(p); tip = p + [rake[0], h, rake[1]]; k.tube([p, p + (tip - p) * .5 + k.r.normal(0, .06, 3), tip], (r, r * .85, r * .5), 'wood', 11, tint=(.44, .37, .29), n=9, rough=.03); k.pole(p, tip, r); [k.lash(p + (tip - p) * t, (0, 1, 0), r * (1 - .45 * t), .25, tint=ROPE) for t in (.3, .6, .87)]
    for i, (t, w) in enumerate(yards):
        c = p + (tip - p) * t; tilt = k.u(-.12, .12); d = A([.06 * k.u(-1, 1), tilt, 1.]) if across else A([1., tilt, 0]); d = unit(d); a, b = c - d * w / 2 + [r, 0, 0], c + d * w / 2 + [r, 0, 0]; k.tube([a, c + [r, .06, 0], b], (.06, .12, .06), 'wood', 8, tint=(.42, .36, .29), n=7); [k.line(e, tip, .012, .1, n=5, tint=ROPE) for e in (a, b)]
        if i < len(sails) and sails[i] is not None: sail(k, a, b, h * (t - (yards[i - 1][0] if i else .28)) * .92, belly, sails[i])
    if hull is not None:
        for sg in (1, -1):
            top_ = p + (tip - p) * .78; feet = [hull.p(np.array([(x + dx) / hull.half]), np.array([hull.V]), sg, .02)[0] for dx in (-1.3, -.5, .3, 1.1)]; [k.line(f, top_, .018, .0, n=3, tint=ROPE) for f in feet]
            for t in np.arange(.08, .86, .075): k.tube([f + (top_ - f) * t for f in feet], .010, 'rope', 4, n=4, tint=ROPE, caps=False)
    if nest:
        c = p + (tip - p) * .80; k.lathe([(.35, -.1), (.75, 0), (.92, .5), (.96, .95), (.90, .95), (.72, .1), (0, .08)], 'oldwood', tint=OLD, squash=lambda P: P + c); lantern(k, tuple(c + [.5, 1.0, .5]), 1.6, 26., .0)
    if flag: t = np.linspace(0, 1, 13); L = k.u(1.8, 3.); q = np.stack([np.stack([tip[0] + .05 + t * L, tip[1] - .15 - s_ * .5 * (1 - .75 * t) - .25 * t * t, tip[2] + .18 * np.sin(t * 7) * t], 1) for s_ in (0, .5, 1)], 0); g = quads(3, 13); k.surface; _flag(k, q, g, t)
    return tip


def _flag(k, q, F, t):
    with k.surface('leaf'): k.add(q.reshape(-1, 3), F, np.stack(np.broadcast_arrays(t[None] * 1.4, A([0, .25, .5])[:, None]), -1).reshape(-1, 2), 'linen', k.pick([CORAL, TURQ, OCHRE]), sway=np.tile(t, 3) * 1., flip=False, crease=80., weld=False)


def gang(k, a, b, w=1.2, rope=True, sag=.0):
    """A gangplank, or with sag a rope bridge."""
    a, b = A(a), A(b); L = np.linalg.norm(b - a); n = int(L / .27); t = (np.arange(n) + .5) / n; at = lambda t: a + (b - a) * t - A([0, 1, 0]) * sag * 4 * t * (1 - t); R = unit(np.cross(b - a, [0, 1, 0]))
    for i, q in enumerate(t): c = at(q); k.board(c - R * w / 2 * k.u(.95, 1.08) - [0, .04, 0], c + R * w / 2 * k.u(.95, 1.08) - [0, .04, 0], .235, .05, 'oldwood', up=np.cross(R, unit(b - a)), tint=A(OLD) * k.u(.78, 1.15), step=1.2)
    for sg in (-1, 1):
        q = [at(v) + R * sg * w * .5 for v in np.linspace(0, 1, 13)]; k.tube([p - [0, .1, 0] for p in q], .035 if sag else .07, 'rope' if sag else 'oldwood', 6, n=13, tint=ROPE if sag else OLD)
        if rope:
            m = max(2, int(L / 1.7)); prev = None
            for i in range(m + 1):
                e = at(i / m) + R * sg * w * .54; tp = e + [0, 1.0, 0]; k.tube([e - [0, .1, 0], tp], .014 if sag else .035, 'rope' if sag else 'oldwood', 5, n=2, tint=ROPE); prev is None or k.line(prev, tp, .02, .06, n=5, tint=ROPE); prev = tp
    k.ramp([at(v) for v in np.linspace(-.35 / L, 1 + .35 / L, 12)], w * 1.05, 'bridge')


def anchor(k, p, yaw=0., s=1., roll=0.):
    with k.at(p, yaw, 0, roll, scale=s):
        k.tube([(0, 0, 0), (0, 1.1, 0), (0, 2.2, 0)], (.10, .085, .07), 'iron', 8, tint=IRON); a = np.linspace(-1.15, 1.15, 11); k.tube([(1.15 * np.sin(q), 1.15 - 1.15 * np.cos(q), 0) for q in a], [.05, .07, .08, .09, .10, .11, .10, .09, .08, .07, .05], 'iron', 8, tint=IRON, n=11); k.tube([(0, 1.95, -.75), (0, 1.95, .75)], .06, 'oldwood', 7, tint=OLD); a = np.linspace(0, TAU, 15); k.tube([(.19 * np.cos(q), 2.38 + .19 * np.sin(q), 0) for q in a], .035, 'iron', 6, n=15, tint=IRON, caps=False)
        for sg in (-1, 1): k.block((sg * 1.0, .62, 0), (.36, .08, .40), 'iron', tint=IRON) if False else k.ball((sg * 1.03, .70, 0), (.10, .24, .20), 'iron', 1, IRON)


def chest(k, p, yaw=0., s=1., tint=(.42, .32, .24)):
    with k.at(p, yaw, scale=s): k.crate((0, 0, 0), .95, .42, .55, 0, 'wood', tint, lid=False); a = np.linspace(0, np.pi, 9); k.sweep([(-.49, .42, 0), (.49, .42, 0)], [(-.29 * np.cos(q), .22 * np.sin(q)) for q in a], 'wood', (0, 1, 0), tint=tint); [k.sweep([(x - .04, .42, 0), (x + .04, .42, 0)], [(-.30 * np.cos(q), .235 * np.sin(q)) for q in a], 'metal', (0, 1, 0), tint=BRASS) for x in (-.36, .36)]


def net(k, a, b, drop=1.8, tint=(.42, .44, .38)):
    """A net hung to dry, glass floats caught in it."""
    a, b = A(a), A(b); n, m = max(6, int(np.linalg.norm(b - a) / .30)), int(drop / .28); P = lambda i, j: a + (b - a) * i / n - A([0, 1, 0]) * (j / m * drop + .3 * 4 * (i / n) * (1 - i / n) * (.4 + j / m)) + A([.0, 0, .12]) * np.sin(i * 1.3 + j)
    for j in range(m + 1): k.tube([P(i, j) for i in range(n + 1)], .008 if j else .02, 'rope', 4, n=n + 1, tint=tint, caps=False)
    for i in range(n + 1): k.tube([P(i, j) for j in range(m + 1)], .008, 'rope', 4, n=m + 1, tint=tint, caps=False)
    for _ in range(4): i, j = k.r.integers(1, n), k.r.integers(m // 2, m + 1); k.ball(P(i, j) + [0, 0, .1], .10, 'glaze', 2, k.pick([(.28, .48, .44), (.30, .42, .50)]))


PARTS = {}


def part(f): PARTS[f.__name__] = f; return f


FL = .3


def innards(k, h, u0, u1, ceil, lamps=3, power=80.):
    """What every cabin has: a floor, ribs, ceiling beams, bulkheads, swinging lanterns."""
    h.flat(FL, u0, u1, kind='wood', tint=(.46, .40, .33)); h.ribs(np.arange(u0 + .06, u1, 1.5 / h.half), FL - K0, ceil - K0, r=.10); h.bulkhead(u0, FL, ceil); h.bulkhead(u1, FL, ceil)
    for i in range(lamps): x = (u0 + (i + .5) / lamps * (u1 - u0)) * h.half; lantern(k, (x, ceil - 1.05, 0), 1.7, power * 2.6, .55); k.lamp((x, FL + 1.5, .6 * (-1) ** i), AMBER, power * 1.2, size=.6)


@part
def patience(k):
    """The flagship. Her captain keeps the harbour book for a harbour that has not been seen for a hundred and ten years."""
    h = Hull(k, 34, 4.9, 5.0, 2.0, 2.3, -.46, (CORAL, TURQ, CREAM)); D = 3.75; d = arch(0, 1.5, 2.45, FL); d.h; W = [disc(x, 1.95, .36) for x in (-8.4, -5.6, -2.8, 3.2, 6.0, 8.8)]; way = rect(9.2, 1.3, D, 60); up = [h.hang(rect(x, .55, 4.6, .62), x / h.half) for x in (-14.4, -12.6, -10.8)]
    h.skin({1: [d, *W, way, *up], -1: [*W, *up]}, lid=D); h.keel(); h.transom([rect(z, .62, 4.6, .95) for z in (-2., -1., 0, 1., 2.)] + [rect(z, .55, 2.7, .7) for z in (-1.2, 0, 1.2)]); [h.port(w, sg) for w in W for sg in (1, -1)]; [h.port(w, sg, .5, CORAL) for w in up for sg in (1, -1)]; doorway(k, h, d, 'patience', CORAL)
    innards(k, h, -.62, .62, D, 4, 85.); h.flat(D, -.46, .93, beams=1.6); h.flat(D + 2.3, -1.0, -.46, beams=0); h.bulkhead(-.46, D, D + 2.3, CREAM, mat='paint'); [k.board((-7.9, D + 2.3 + .95, z), (-7.9, D + 2.3 + .95, z + 1.2), .12, .10, 'oldwood', tint=OLD) for z in np.arange(-4.2, 4., 1.2)]; [k.board((-7.9, D + 2.3, z), (-7.9, D + 3.25, z), .10, .10, 'oldwood', up=(1, 0, 0), tint=OLD) for z in np.arange(-4.2, 4.3, .6)]
    ladder(k, (-6.6, D, 2.2), (-7.75, D + 2.3, 2.2)); mast(k, (3.5, D, 0), 16.5, .32, ((.55, 9.5), (.84, 6.5)), (.45, .6), belly=(1.6, 0, 0), hull=h, x=3.5, nest=True); mast(k, (-5.2, D, 0), 13.0, .28, ((.62, 7.5),), (.7,), belly=(1.3, 0, 0), hull=h, x=-5.2); mast(k, (-13.6, D + 2.3, 0), 7.5, .2, ((.75, 4.2),), (None,), hull=None)
    b = h.p(np.array([1.]), np.array([h.V]), 1)[0]; k.tube([b - [2.5, .6, b[2]], b + [2.2, 1.0, -b[2]], b + [6.0, 2.4, -b[2]]], (.24, .2, .09), 'wood', 9, tint=(.44, .37, .29)); [k.line(b + [6.0, 2.4, -b[2]], q, .016, .15, tint=ROPE) for q in ((3.5, D + 14.5, 0), (3.5, D + 9, 0))]; figurehead(k, b + [.6, -.9, -b[2]])
    # the wheel, the hatch, a boat on deck
    with k.at((-10.2, D + 2.3, 0), 90): wheel(k)
    k.crate((1.0, D, 0), 1.9, .35, 1.6, 0, 'oldwood', OLD); k.barrel((5.6, D, 2.8), tint=OLD); k.barrel((6.3, D, 3.0), .28, .7, tint=OLD); k.coil((-2., D, 2.4), .3, 5); k.coil((7.6, D, -2.3), .35, 5); dinghy(k, (-1.4, D + .1, -2.2), 90 - 90, .8, TURQ); lantern(k, tuple(b + [1.6, .1, -b[2]]), 2., 30.); lantern(k, (-17.6, D + 4.6, 0), 2.4, 60., .0)
    k.ramp([(13.8, -.1, 6.6), (9.9, D, 6.6)], 1.3, 'wood'); stairs(k, (14.6, 0, 6.3), (9.9, D, 6.3), 1.25); gang(k, (9.2, D, 6.9), (9.2, D + .02, 4.2), 1.25, False); [k.post((x, 0, z), (x, D - .1, z), .10, tint=OLD) for x, z in ((9.8, 6.8), (8.6, 6.8))]
    reef(k, h, np.linspace(-.9, .92, 13), skip=lambda x, sg: sg > 0 and (abs(x) < 1.6 or 8 < x < 15)); w = float(h.width(.35, FL + .8 - K0))
    with k.at((0, FL, 0)):          # the harbourmaster's cabin
        k.table((6.6, 0, -1.7), 2.4, 1.1, yaw=0, tint=(.42, .32, .24)); props.openbook(k, (6.3, .78, -1.6), 0); chart(k, (7.1, .785, -1.7), 12); props.candle(k, (5.6, .78, -1.9), .16); chair(k, (6.6, 0, -2.7), 0); k.rugged((5.2, 0, .3), 3.2, 2.2, 0, 'quilt', (.46, .36, .34)); k.shelves((9.95, 0, .2), -90, 2.4, 2.1, .34, 4, ('books', 'books', 'ropes'), tint=(.42, .34, .27)); chest(k, (8.8, 0, 2.5), 180)
        k.table((-5.4, 0, 0), 3.2, 1.2, tint=OLD); [k.bench((-5.4, 0, z), 2.8, 0, tint=OLD) for z in (-1.1, 1.1)]; [props.teacup(k, (x, .78, z), TURQ) for x, z in ((-6.4, .3), (-5.2, -.35), (-4.6, .3))]; [hammock(k, (x, 1.75, -3.7), (x + 1.8, 1.75, -4.1), k.pick([TURQ, CORAL, NAVY])) for x in (-9.2, -4.6)] if False else hammock(k, (-9.6, 1.9, -2.6), (-7.3, 1.9, -4.0), NAVY); barometer(k, (-10.3, 1.4, .8), 90); k.barrel((-9.4, 0, 2.6), tint=OLD); k.sack((-8.6, 0, 3.), .26, .5); k.crate((-2.6, 0, -3.7), .9, .6, .6, 5, tint=OLD); chest(k, (2.4, 0, -3.6), 0)
    with k.at((2.0, 0, 6.8)): name_sign(k, 'The Patience', 2.0)


def ladder(k, a, b, w=.7):
    a, b = A(a), A(b); d = b - a; n = max(3, int(d[1] / .23)); s_ = unit(np.cross(d * [1, 0, 1], [0, 1, 0]))
    for sg in (-1, 1): k.board(a + s_ * sg * w / 2, b + s_ * sg * w / 2, .16, .06, 'oldwood', up=s_, tint=OLD, step=.8)
    for i in range(1, n + 1): c = a + d * i / n - [0, .02, 0]; k.board(c - s_ * w / 2, c + s_ * w / 2, .22, .04, 'oldwood', tint=A(OLD) * k.u(.85, 1.1), step=1.)
    e = unit(d * [1, 0, 1]); k.ramp([a - e * .2, b, b + e * .4], w * 1.25, 'wood')


def stairs(k, a, b, w=1.2):
    ladder(k, a, b, w); a, b = A(a), A(b); d = b - a; s_ = unit(np.cross(d * [1, 0, 1], [0, 1, 0]))
    for t in (0, .5, 1.): c = a + d * t + s_ * w * .55; k.post(c - [0, .0, 0], c + [0, 1.05, 0], .045, solid=False, tint=OLD); t and k.post(c - [0, d[1] * t, 0], c, .08, solid=False, tint=OLD)
    k.line(a + s_ * w * .55 + [0, 1, 0], b + s_ * w * .55 + [0, 1, 0], .024, .1, tint=ROPE)


def chair(k, p, yaw):
    with k.at(p, yaw):
        k.board((-.25, .46, 0), (.25, .46, 0), .46, .05, 'wood', tint=(.40, .30, .23)); [k.board((x, 0, z), (x, .46 if z > 0 else 1.15, z - (0 if z > 0 else .08)), .05, .05, 'wood', up=(0, 0, 1), tint=(.38, .29, .22)) for x in (-.22, .22) for z in (-.2, .2)]; [k.board((-.22, y, -.25), (.22, y, -.25), .10, .025, 'wood', up=(0, 0, 1), tint=(.42, .32, .24)) for y in (.72, .90, 1.08)]
        with k.at((0, .485, 0)): k.cushion(.42, .40, .07, 'leather', CORAL, n=7)


def chart(k, p, yaw, s=1.):
    """A chart of a coast nobody knows."""
    with k.at(p, yaw, scale=s): g, q = np.meshgrid(np.linspace(-.45, .45, 11), np.linspace(-.3, .3, 7)); k.sheet(np.stack([g, .008 + .05 * np.clip(np.abs(g) - .36, 0, 1) * 4, q], -1), 'parchment', tint=(.52, .47, .36), thick=.006); [k.tube([(x, .014, z), (x + dx, .014, z + dz), (x + 2 * dx, .014, z + .3 * dz)], .004, 'leather', 4, n=5, tint=(.24, .2, .2)) for x, z, dx, dz in ((-.3, -.2, .1, .12), (-.1, .02, .12, -.1), (.12, .1, .08, .08))]; k.tube([(.2, .02, -.14), (.32, .02, -.2)], .008, 'metal', 5, n=2, tint=BRASS)


def barometer(k, p, yaw):
    with k.at(p, yaw): a = np.linspace(0, TAU, 21); [k.tube(np.stack([r * np.cos(a), r * np.sin(a), 0 * a + .03], 1), .025, 'metal', 6, n=21, tint=BRASS, caps=False) for r in (.22, .26)]; k.ball((0, 0, 0), (.22, .22, .02), 'parchment', 2, (.52, .5, .42)); k.tube([(0, 0, .04), (.12, .12, .04)], .008, 'iron', 4, n=2)


def wheel(k):
    k.post((0, 0, .1), (0, .95, .1), .12, tint=OLD); a = np.linspace(0, TAU, 29)
    with k.at((0, 1.05, .28)): [k.tube(np.stack([r * np.cos(a), r * np.sin(a), 0 * a], 1), q, 'wood', 7, n=29, tint=(.44, .32, .22), caps=False) for r, q in ((.55, .05), (.14, .07))]; [k.tube([(0, 0, 0), (.80 * np.cos(t), .80 * np.sin(t), 0)], (.028, .024), 'wood', 6, n=3, tint=(.44, .32, .22)) for t in np.arange(0, TAU - .1, TAU / 8)]


def figurehead(k, p):
    """A woman of carved wood, her paint nearly gone, looking for the sea."""
    p = A(p); f = unit(A([.62, .78, 0])); C = [p + f * t + A([.10 * np.sin(t * 2.2), 0, 0]) for t in np.linspace(-.7, 1.0, 9)]; k.tube(C, (.16, .25, .30, .30, .24, .26, .27, .17, .09), 'paint', 13, tint=TURQ, n=18, flat=.8); h = C[-1] + f * .19; k.ball(h, (.155, .20, .145), 'paint', 3, (.54, .43, .34))
    for i in range(14): a = -1.9 + 3.8 * i / 13; o = A([-.10, .10 * np.cos(a) + .03, .13 * np.sin(a)]); k.tube([h + o, h + o * 1.5 + [-.25, -.05, 0], h + o * 1.9 + [-.42, -.5, 0], h + o * 1.4 + [-.38, -1.0, .1 * np.sin(i * 2)]], (.05, .06, .045, .012), 'wood', 6, tint=(.52, .36, .18))
    for sg in (-1, 1): k.tube([C[-2] + [0, 0, sg * .22], C[-3] + [.12, -.1, sg * .34], C[-3] + [.34, .02, sg * .12]], (.08, .065, .045), 'paint', 8, tint=(.54, .43, .34)); k.ball(h + [.125, .02, sg * .055], .022, 'iron', 1, (.2, .3, .32))


def dinghy(k, p, yaw, s=1., tint=TURQ, over=False):
    with k.at(p, yaw, 180 if over else 0, scale=s):
        z = np.linspace(-1, 1, 17); w = .78 * (1 - np.clip(z, 0, 1) ** 2.4) ** .7 * (1 - .22 * np.clip(-z, 0, 1) ** 2) + .02; q = np.linspace(-1, 1, 9); P = np.stack([np.stack([z * 2.0 + .25 * np.clip(z, 0, 1) ** 3 * abs(v), .62 * abs(v) ** 1.7 + .22 * np.abs(z) ** 3 * abs(v), np.sign(v) * abs(v) ** .62 * w], 1) for v in q], 1) - ([0, .75, 0] if over else [0, 0, 0]); k.sheet(P, 'paint', uv=np.stack(np.broadcast_arrays(q[None] * .5, z[:, None] * 1.4), -1), tint=tint, thick=.05)
        for i in (0, -1): k.tube(P[:, i], .05, 'oldwood', 6, tint=OLD, n=17)
        k.tube(P[:, 4] - [0, .04, 0], .06, 'oldwood', 6, tint=OLD, n=17); [k.board((x, .40 - (.75 if over else 0), -b), (x, .40 - (.75 if over else 0), b), .22, .04, 'oldwood', tint=OLD) for x, b in ((-.9, .60), (.1, .66), (.9, .48))]; k.box((-1.8, -.8 if over else 0, -.7), (1.8, 0 if over else .65, .7))


def name_sign(k, name, w=1.7, h=.72):
    w *= 1.28
    for x in (-w / 2 - .15, w / 2 + .15): k.post((x, -.5, 0), (x, 2.75, 0), .08, tint=OLD)
    k.tube([(-w / 2 - .35, 2.62, 0), (w / 2 + .35, 2.66, 0)], .055, 'oldwood', 7, tint=OLD); k.sign((0, 2.04, 0), 0, w, h, name, .22); lantern(k, (w / 2 + .15, 2.75, 0), 1.3, 18., 0)


@part
def capsize(k):
    """She lies on her masts with her keel in the sky. The cook sleeps on what was the ceiling."""
    L, B, H = 27, 4.9, 4.7; top = H - .35; YT = top - K0
    with k.at((0, top, 0), 0, 180):
        h = Hull(k, L, B, H, 1.0, 0, paint=(CORAL, CORAL, CREAM), ends=(-1, .56)); h.flip = True; h.top = top; raw = lambda q: (lambda f: (setattr(f, 'raw', 1), f)[1])(upside(q, YT)); d = arch(0, 1.55, 2.5, .1); W = [disc(x, 1.7, .36) for x in (-8.5, -5.8, -3., 3.2, 5.8)]
        # its +Z side is the world's -Z side
        h.skin({-1: [raw(d)] + [raw(w) for w in W], 1: [raw(w) for w in W]}, lid=9); [h.port(raw(w), sg) for w in W for sg in (1, -1)]; h.keel(); h.transom([]); h.ribs(np.linspace(.60, .96, 7), broken=.0, r=.14)
        for sg in (1, -1):                                              # the strakes that still hold on at the bow
            for v, e in ((.55, .97), (1.0, .82), (2.3, .9), (2.7, .76), (4.4, .99), (5.0, .86), (5.4, .72)): u = np.linspace(.55, e, 9); k.sweep(h.p(u, 0 * u + v, sg, .05), [(-.18, -.03), (.18, -.03), (.18, .03), (-.18, .03)], 'paint', (0, 0, sg), tint=A(k.pick([CORAL, CORAL, OLD])) * k.u(.8, 1.1))
        reefy = h
    line(k, lambda u, y: h.p(u, YT - y, -1, .08) * [1, -1, -1] + [0, top, 0], d, h.half, .11, DARK); z = float(h.width(0, YT - 1.2)); k.hang('capsize', (0, .1, z - .06), 0, 1.45, 2.45, lambda kk, sg: leaf(kk, sg, 1.45, 2.45, TURQ, True), swing=112.); k.ramp([(0, .1, z - .8), (0, .1, z + .4), (0, -.05, z + 1.4)], 2.0, 'wood'); k.board((-1., .04, z + .35), (1., .04, z + .35), .5, .1, 'oldwood', tint=OLD)
    for sg in (-1, 1): lantern(k, (sg * 1.35, 2.15, z + .45), 1.7, 30., .3); k.tube([(sg * 1.35, 2.95, z - .1), (sg * 1.35, 3.05, z + .3), (sg * 1.35, 2.9, z + .45)], .03, 'iron', 6, tint=IRON)
    W_ = lambda x: float(h.width(x / h.half, YT - .1)) - .14; k.boards(lambda x, zz: -.72 * h.half < x < .5 * h.half and abs(zz) < W_(x), (-.72 * h.half, -B - .2), (.5 * h.half, B + .2), .1, .28, 'oldwood', (.46, .40, .33), 'x', .05, step=2.2); k.slab((-9.6, -.2, -5), (6.8, .1, 5.), 'wood')
    for x in (-.72 * h.half, .5 * h.half):
        w = lambda y: float(h.width(x / h.half, YT - y)) - .1
        for zz in np.arange(-4.6, 4.7, .31): ys = [y for y in np.linspace(.0, 5.6, 15) if w(y) > abs(zz) + .05]; len(ys) > 1 and k.board((x, ys[0], zz), (x, ys[-1], zz), .30, .06, 'oldwood', up=(1, 0, 0), tint=A(OLD) * k.u(.8, 1.1), step=.9)
        k.slab((x - .1, 0, -5), (x + .1, 5.8, 5), 'wood')
    with k.at((0, .1, 0)):
        for x in np.arange(-8.4, 6.5, 1.55): q = np.linspace(-1, 1, 15); v = YT - .1 - np.linspace(0, 1, 8); y = np.linspace(.0, 5.35, 8); C = np.vstack([np.stack([0 * y + x, y, -(np.array([float(h.width(x / h.half, YT - .1 - a)) for a in y]) - .28)], 1), np.stack([0 * y + x, y, (np.array([float(h.width(x / h.half, YT - .1 - a)) for a in y]) - .28)], 1)[::-1]]); k.tube(C, .11, 'oldwood', 7, n=26, tint=A(OLD) * k.u(.8, 1.))
        k.counter((0, 0, -2.4), 4.2, .65, 1.08, 0, 'wood', (.42, .31, .23)); [props.bottle(k, (x, 1.12, -2.5), h=.24, glow=0.) for x in (-1.6, -1.3, 1.5)]; props.candle(k, (1.0, 1.12, -2.4), .2); stove(k, (3.1, 0, -3.6)); k.shelves((-.4, 0, -4.25), 0, 2.6, 2.0, .32, 4, ('bottles', 'pots', 'jars'), tint=OLD)
        for x, zz in ((-3.6, 1.6), (3.6, 1.8), (-6.4, -.4), (-3.5, -1.6)):
            k.barrel((x, 0, zz), .42, .78, tint=OLD); k.lathe([(0, .80), (.62, .80), (.64, .83), (0, .85)], 'wood', tint=(.44, .34, .25), squash=lambda P, x=x, zz=zz: P + [x, 0, zz]); props.candle(k, (x + .1, .85, zz), .14); [k.stool((x + np.cos(a) * .95, 0, zz + np.sin(a) * .95), tint=OLD) for a in (.4, 2.4, 4.5)]
        with k.at((-6.6, 5.0, 0)): _table_up(k)
        hammock(k, (-8.8, 2.2, -2.4), (-6.8, 2.2, -4.0), CORAL); hammock(k, (-8.8, 2.2, 2.4), (-6.8, 2.2, 4.0), TURQ); k.rugged((0, 0, 1.5), 2.2, 3., 0, 'quilt', (.44, .36, .34)); chest(k, (5.9, 0, 3.0), -90)
    for x, y in ((-6., 3.2), (-1.8, 3.5), (2.4, 3.5), (5.2, 3.2)): lantern(k, (x, y, 0), 1.8, 85., 1.3)
    for _ in range(26):                                                  # coral on her bottom, up in the sun
        u, v, sg = k.u(-.95, .5), abs(k.r.normal(0, 1.3)), k.pick([-1, 1]); q = h.p(np.array([u]), np.array([v]), sg, .0)[0] * [1, -1, -1] + [0, top, 0]; coral(k, q - [0, .05, 0], k.u(.35, .9), 3)
    for x in (-12.6, -9.5, 9.5): coral(k, (x, -.05, 5.4), k.u(.8, 1.3)); coral(k, (x + 1, -.05, -5.3), k.u(.8, 1.3))
    k.tube([(-3.4, .15, 5.2), (-5.5, .35, 8.2), (-7.4, .1, 11.6)], (.3, .26, .12), 'wood', 10, tint=(.44, .37, .29))                     # what was a mast
    with k.at((3.6, 0, 6.9)): name_sign(k, 'The Capsize', 1.9)
    k.shells[k.house] = h


def _table_up(k):
    """The captain's old table, still bolted to what is now the ceiling, the plates still on it."""
    with k.at((0, .35, 0), 0, 180): k.table((0, 0, 0), 1.8, .9, tint=(.40, .30, .23)); [k.lathe([(0, .765), (.13, .77), (.16, .79), (.14, .79), (0, .775)], 'glaze', tint=CREAM, squash=lambda P, x=x: P + [x, 0, .2]) for x in (-.5, .1, .6)]


def stove(k, p):
    with k.at(p): k.lathe([(.42, 0), (.46, .1), (.5, .5), (.42, .95), (.3, 1.05), (.12, 1.1), (.11, 2.6)], 'iron', 14, IRON); k.ball((0, .45, .44), (.16, .13, .06), 'wax', 1, (.6, .32, .1), emit=2.2); k.lamp((0, .5, .75), (1, .45, .15), 24, size=.2); k.lathe([(0, 1.0), (.26, 1.0), (.32, 1.15), (.3, 1.35), (.27, 1.33), (0, 1.2)], 'metal', tint=BRASS, squash=lambda P: P + [.0, .05, .12]); k.box((-.5, 0, -.5), (.5, 1.2, .5))


def small(k, name, L, B, H, paint, castle=1.6, D=3.35, wins=(-4.4, -2.2, 2.4, 4.6), door=TURQ, bow=1.6, lamps=3):
    h = Hull(k, L, B, H, bow, castle, -.50, paint); d = arch(0, 1.5, 2.45, FL); W = [disc(x, 1.9, .34) for x in wins]; h.skin({1: [d, *W], -1: W}, lid=D); h.keel(); h.transom([rect(z, .6, D + .9, .8) for z in (-.95, 0, .95)]); [h.port(w, sg) for w in W for sg in (1, -1)]; doorway(k, h, d, name, door); innards(k, h, -.62, .60, D, lamps, 80.); h.flat(D, -.50, .92, beams=1.5); h.flat(D + castle, -1., -.50); h.bulkhead(-.50, D, D + castle, paint[2], mat='paint'); reef(k, h, np.linspace(-.9, .9, 9), skip=lambda x, sg: sg > 0 and abs(x) < 1.6); return h, D


@part
def good_measure(k):
    """Everything counted twice. The quartermaster weighs the sand, too."""
    h, D = small(k, 'good_measure', 24, 4.3, 4.6, (NAVY, OCHRE, CREAM), door=NAVY); mast(k, (2.6, D, 0), 12.5, .27, ((.62, 7.4), (.90, 4.6)), (.55, None), belly=(1.3, 0, 0), hull=h, x=2.6); mast(k, (-8.5, D + 1.6, 0), 7, .18, ((.7, 4.),), (.6,), belly=(.7, 0, 0))
    k.crate((4.6, D, 1.2), 1.2, .8, .9, 8, tint=OLD); k.crate((4.7, D + .85, 1.2), .8, .6, .7, -14, tint=OLD); k.barrel((6.2, D, -1.), tint=OLD); [k.sack((5.9 + i * .3, D, -1.8 + i * .2)) for i in range(2)]
    with k.at((0, FL, 0)):
        k.counter((0, 0, -1.8), 3.2, .65, 1.05, 0, 'wood', (.44, .33, .24)); scales(k, (.8, 1.07, -1.8)); props.openbook(k, (-.4, 1.08, -1.75), 0); props.candle(k, (-1.2, 1.08, -1.9), .16); [k.shelves((x, 0, -3.35), 0, 1.7, 2.2, .36, 5, ('jars', 'ropes', 'bottles', 'pots', 'cloth'), tint=OLD) for x in (-2.3, 0, 2.3)]
        k.shelves((6.75, 0, 0), -90, 3., 2.2, .36, 5, ('jars', 'ropes', 'pots'), tint=OLD); [k.barrel((x, 0, z), k.u(.28, .36), k.u(.7, .9), tint=OLD, lid=k.u(0, 1) < .6) for x, z in ((-3.6, 2.7), (-4.4, 2.6), (-4., 2.0), (3.6, 2.7))]; [k.crate((x, y, z), .8, .55, .6, k.u(-9, 9), tint=OLD) for x, y, z in ((4.8, 0, 2.5), (4.75, .58, 2.5), (5.6, 0, 2.1), (-6.4, 0, 1.4), (-6.4, 0, -1.4), (-6.4, .58, -1.35))]; [k.sack((x, 0, z)) for x, z in ((-5.4, 2.1), (-5.6, -2.2), (-5., -2.5))]; anchor(k, (-6.9, .1, 0), 90, .7); k.rugged((0, 0, .8), 2.4, 1.6, 0, 'matting', (.5, .46, .4))
    with k.at((3.0, 0, 5.9)): name_sign(k, 'The Good Measure', 2.2)


def scales(k, p):
    with k.at(p, 10): k.lathe([(.14, 0), (.13, .03), (.03, .06), (.02, .5), (.04, .54), (0, .56)], 'metal', tint=BRASS); k.tube([(-.3, .47, 0), (0, .53, 0), (.3, .55, 0)], .012, 'metal', 6, tint=BRASS); [(k.line((x, y, 0), (x + d, y - .25, 0), .004, n=2, mat='metal', tint=BRASS), k.lathe([(0, y - .29), (.08, y - .28), (.12, y - .25)], 'metal', tint=BRASS, squash=lambda P, x=x: P + [x, 0, 0])) for x, y in ((-.3, .47), (.3, .55)) for d in (-.11, .11)]


@part
def second_wife(k):
    """The sailmaker's. She has patched every sail in the fleet so often that not a thread of the first cloth is left."""
    h, D = small(k, 'second_wife', 22, 4.2, 4.5, (TURQ, CREAM, CORAL), door=CORAL); mast(k, (2.4, D, 0), 13.5, .26, ((.5, 8.2), (.80, 6.)), (.30, .45), belly=(1.7, 0, 0), hull=h, x=2.4); mast(k, (-3., D, 0), 11, .24, ((.6, 6.5),), (.5,), belly=(1.4, 0, 0), hull=h, x=-3.)
    shade(k, ((-7.5, 5.8, 4.2), (-1.6, 4.6, 4.3), (-1.9, 3.1, 8.6), (-7.2, 3.0, 8.8)), .5, SAILS[3]); [k.post((x, -.6, z), (x, 3.25, z), .08, tint=OLD) for x, z in ((-1.8, 8.8), (-7.4, 9.0))]
    with k.at((-4.6, 0, 7.2)): k.table((0, 0, 0), 2.4, 1.0, tint=OLD); [k.at and _fold(k, (x, .79, .05), c) for x, c in ((-.8, CORAL), (-.25, TURQ), (.35, CREAM), (.85, OCHRE))]; k.box((-1.2, 0, -.5), (1.2, .8, .5))
    with k.at((0, FL, 0)):
        k.counter((0, 0, -1.8), 2.6, .7, .95, 0, 'wood', (.44, .33, .24)); g, q = np.meshgrid(np.linspace(-.9, .3, 11), np.linspace(0, 1, 9)); k.sheet(np.stack([g, .985 - .75 * np.clip(q - .6, 0, 1) * 2.4 + .012 * np.sin(g * 9), -2.1 + np.minimum(q, .62) * 1.12 + .04 * (q > .62)], -1), 'canvas', tint=SAILS[1], thick=.02); props.candle(k, (.95, .98, -1.9), .16)
        k.shelves((-2.6, 0, -3.3), 0, 2., 2.1, .4, 4, ('cloth',), tint=OLD); k.shelves((2.5, 0, -3.3), 0, 1.8, 2.1, .4, 4, ('cloth', 'ropes'), tint=OLD)
        for i, x in enumerate((-5.6, -4.6, 4.3, 5.4)): coat(k, (x, 0, -2.0 if i % 2 else 1.9), 180 if i % 2 == 0 else 0, (NAVY, CORAL, TURQ, OCHRE)[i])
        for x in np.arange(-5., 5.5, 2.4): q = np.linspace(0, 1, 9); k.sheet(np.stack([np.stack([x + (s_ - .5) * 1.5 + 0 * q, 2.9 - .35 * 4 * q * (1 - q), (q - .5) * 5.], 1) for s_ in np.linspace(0, 1, 5)]), 'canvas', tint=k.pick(SAILS), thick=.02)
        k.stool((-1.6, 0, .4), tint=OLD); k.rugged((0, 0, 1.0), 2.2, 1.8, 0, 'quilt', CORAL); [_fold(k, (x, .0, z), c) for x, z, c in ((3.2, 1.6, CREAM), (-3.3, 2.3, TURQ))]
    with k.at((3.0, 0, 5.8)): name_sign(k, 'The Second Wife', 2.1)


def _fold(k, p, c):
    for i in range(4):
        with k.at((p[0], p[1] + i * .06, p[2]), k.u(-5, 5)): k.cushion(.44, .38, .062, 'linen', A(c) * k.u(.85, 1.1), n=7)


def coat(k, p, yaw, tint):
    """A sailor's coat on a stand."""
    with k.at(p, yaw):
        k.lathe([(.22, 0), (.2, .04), (.03, .08), (.025, 1.6), (0, 1.62)], 'wood', tint=OLD); a = np.linspace(-np.pi * .93, np.pi * .93, 21); y = np.linspace(1.56, .55, 8); r = np.interp(y, [.55, 1.05, 1.35, 1.5, 1.56], [.33, .22, .26, .20, .08]); k.sheet(np.stack([np.stack([rr * 1.2 * np.sin(a) * (1 + .05 * np.sin(a * 7)), 0 * a + q, rr * .75 * np.cos(a + np.pi) * -1], 1) for rr, q in zip(r, y)]), 'fleece', tint=tint, thick=.03)
        for sg in (-1, 1): k.tube([(sg * .22, 1.46, 0), (sg * .33, 1.2, .02), (sg * .34, .92, .08)], (.075, .07, .06), 'fleece', 8, tint=tint)
        for q in (1.3, 1.15, 1.0): k.ball((.05, q, -.22), .02, 'metal', 1, BRASS)


@part
def compass_rose(k):
    """Half a ship: she broke her back coming down. The navigator boarded up the break, hung a door in it and put his compass over that."""
    with k.at((0, 0, 0), -90):
        h = Hull(k, 27, 4.7, 4.9, 0, 2.1, -.52, (OCHRE, NAVY, CREAM), ends=(-1, .32)); D = 3.7; W = [disc(x, 1.95, .36) for x in (-8., -5.4, -2.6, .4)]; h.skin({1: W, -1: W}, lid=D); h.keel(); h.transom([rect(z, .62, D + 1.0, .95) for z in (-1.8, -.9, 0, .9, 1.8)] + [rect(z, .6, 2.4, .8) for z in (-.8, .8)]); [h.port(w, sg) for w in W for sg in (1, -1)]
        h.flat(FL, -.68, .34, tint=(.46, .40, .33)); h.ribs(np.arange(-.62, .3, .11), FL - K0, D - K0, r=.10); h.bulkhead(-.68, FL, D); h.flat(D, -.52, .32, beams=1.5); h.flat(D + 2.1, -1., -.52); h.bulkhead(-.52, D, D + 2.1, CREAM, mat='paint'); h.ribs((.36, .42, .49), broken=.55, r=.15); reef(k, h, np.linspace(-.9, .28, 7))
        for i in range(9): v = .4 + i * .66; sg = 1 if i % 2 else -1; u = np.linspace(.31, .36 + .05 * (i * 7 % 4), 4); k.sweep(h.p(u, 0 * u + v, sg, .04), [(-.17, -.03), (.17, -.03), (.17, .03), (-.17, .03)], 'paint', (0, 0, sg), tint=A(k.pick([NAVY, OCHRE, OLD])) * k.u(.8, 1.1))
        mast(k, (-1.6, D, 0), 12.5, .27, ((.55, 7.6), (.86, 5.)), (.5, .8), belly=(1.4, 0, 0), hull=h, x=-1.6, nest=True); ladder(k, (-5.6, D, 1.8), (-6.95, D + 2.1, 1.8)); [lantern(k, (x, D - 1.05, 0), 1.7, 85., .55) for x in (2.2, -2.4, -6.6)]
        with k.at((-10.8, D + 2.1, 0), 90): astrolabe(k)
    x0 = .32 * h.half; w = lambda y: float(h.width(.32, y - K0)) - .02; dw, dh = 1.6, 2.55                                                    # the boarded break, facing +Z
    for i in range(33):
        x = (i + .5) / 33 * 9.6 - 4.8; ys = [y for y in np.linspace(-.3, 5.2, 23) if w(y) > abs(x)]
        if len(ys) < 2: continue
        lo, hi = (max(ys[0], FL + dh + .05) if abs(x) < dw / 2 + .05 else ys[0]), min(ys[-1], D + 1.1 + .25 * np.sin(i * 2.7)); hi > lo + .1 and k.board((x, lo, x0 + k.u(-.02, .03)), (x, hi, x0), .285, .07, 'paint', up=(0, 0, 1), tint=A(k.pick([CREAM, CREAM, NAVY, OCHRE, OLD])) * k.u(.82, 1.1), step=.9)
    for a, b in ((-4.8, -dw / 2 - .02), (dw / 2 + .02, 4.8)): k.slab((a, -.3, x0 - .08), (b, D + 1.1, x0 + .08), 'wood')
    k.slab((-dw / 2, FL + dh, x0 - .08), (dw / 2, D + 1.1, x0 + .08), 'wood'); [k.post((sg * (dw / 2 + .06), 0, x0 + .06), (sg * (dw / 2 + .04), FL + dh + .1, x0 + .06), .12, tint=DARK) for sg in (-1, 1)]; k.board((-1.3, FL + dh + .12, x0 + .07), (1.3, FL + dh + .16, x0 + .07), .26, .2, 'oldwood', up=(0, 0, 1), tint=DARK); k.hang('compass_rose', (0, FL, x0), 0, dw - .1, dh - .05, lambda kk, sg: leaf(kk, sg, dw - .1, dh - .05, NAVY), swing=112.)
    k.ramp([(0, FL, x0 - .7), (0, FL, x0 + .5), (0, -.05, x0 + 1.5)], 2.1, 'wood'); [k.board((-1.1, y, x0 + z), (1.1, y, x0 + z), .42, .12, 'oldwood', tint=OLD) for y, z in ((FL - .06, .4), (FL - .2, .8))]
    with k.at((0, 4.15, x0 + .16)):                                       # the rose itself
        a = np.linspace(0, TAU, 41); [k.tube(np.stack([r * np.cos(a), r * np.sin(a), 0 * a], 1), q, 'metal', 6, n=41, tint=BRASS, caps=False) for r, q in ((1.0, .05), (.86, .025), (.2, .03))]
        for i in range(16):
            t = TAU * i / 16; R = (.98 if i % 4 == 0 else .74 if i % 2 == 0 else .5); d, n_ = A([np.sin(t), np.cos(t), 0]), A([np.cos(t), -np.sin(t), 0]); b = .11 if i % 2 == 0 else .06
            for sg, c in ((1, CORAL if i % 4 == 0 else TURQ), (-1, CREAM)): P = A([[0, 0, .09], d * R, d * .2 + n_ * b * sg + [0, 0, .015]]); k.add(P, [[0, 1, 2]], P[:, :2], 'paint', c, flip=sg > 0, crease=5.)
    [lantern(k, (sg * 1.45, 2.3, x0 + .5), 1.6, 28., .3) for sg in (-1, 1)]; [k.tube([(sg * 1.45, 3.05, x0), (sg * 1.45, 3.15, x0 + .35), (sg * 1.45, 3.0, x0 + .5)], .03, 'iron', 6, tint=IRON) for sg in (-1, 1)]
    with k.at((0, FL, 0)):
        k.table((0, 0, -1.0), 2.8, 1.5, tint=(.42, .32, .24)); chart(k, (-.55, .785, -1.05), 5, 1.5); chart(k, (.75, .787, -.9), -16, 1.2); props.candle(k, (1.2, .78, -1.5), .18); globe(k, (-2.4, 0, .6)); k.shelves((-3.2, 0, -3.), 72, 2.0, 2.1, .34, 4, ('books', 'books', 'bottles'), tint=(.40, .32, .25)); k.shelves((3.3, 0, -3.), -72, 2.0, 2.1, .34, 4, ('books', 'ropes'), tint=(.40, .32, .25)); k.rugged((0, 0, 1.4), 3., 2.6, 0, 'quilt', NAVY, round_=True); chair(k, (0, 0, -2.2), 0)
        for i in range(7): k.tube([(-3.3 + .1 * i, .02, 2.6 - .12 * i), (-3.4 + .13 * i, k.u(.8, 1.1), 2.6 - .1 * i)], .045, 'parchment', 7, n=2, tint=(.5, .46, .36))
        barometer(k, (2.6, 1.6, 3.9), 180); hammock(k, (-1.4, 2.0, -7.4), (1.6, 2.0, -7.7), OCHRE); chest(k, (2., 0, -5.6), -80); k.table((-2.2, 0, -5.2), 1.0, h=.72, round_=True, tint=OLD); props.lantern(k, (-2.2, .72, -5.2), 1.3, tint=BRASS, color=AMBER, power=20.)
    with k.at((3.9, 0, x0 + 2.2)): name_sign(k, 'The Compass Rose', 2.2)


def globe(k, p):
    with k.at(p): k.lathe([(.3, 0), (.28, .05), (.06, .1), (.05, .5), (.1, .54)], 'wood', tint=(.40, .30, .23)); k.ball((0, .98, 0), .38, 'glaze', 3, (.26, .42, .46)); [k.ball(A([0, .98, 0]) + unit(d) * .33, (.16, .13, .15), 'paint', 2, OCHRE, lump=.3) for d in (A([1, .3, .4]), A([-.6, .6, .7]), A([.2, -.5, 1]), A([-.4, .1, -1]))]; a = np.linspace(0, TAU, 25); k.tube(np.stack([.44 * np.cos(a), .98 + .44 * np.sin(a), 0 * a], 1), .02, 'metal', 6, n=25, tint=BRASS, caps=False); k.box((-.35, 0, -.35), (.35, 1.4, .35))


def astrolabe(k):
    k.lathe([(.4, 0), (.36, .1), (.1, .2), (.08, .9)], 'metal', tint=BRASS)
    for i, r in enumerate((.95, .82, .68)): a = np.linspace(0, TAU, 33); t = .5 + i * .9; k.tube(np.stack([r * np.cos(a), 1.75 + r * np.sin(a) * np.cos(t), r * np.sin(a) * np.sin(t)], 1), .035, 'metal', 6, n=33, tint=BRASS, caps=False)
    k.ball((0, 1.75, 0), .16, 'glaze', 2, (.30, .46, .46), emit=.3)


def hulk(k, L, B, H, paint, lean, D=3.2, masts=(), castle=1.3):
    """A ship people live on but nobody visits: she lies over a little, lamps behind her ports."""
    with k.at((0, -.25, 0), 0, lean[0], lean[1]):
        h = Hull(k, L, B, H, 1.5, castle, -.5, paint); W = [disc(x, 2.0, .32) for x in np.arange(-L * .34, L * .36, 2.1)]; h.skin({1: W, -1: W}, room=False, lid=-9); h.keel(); h.transom([rect(z, .55, D + .7, .75) for z in (-.8, 0, .8)]); [h.port(w, sg, k.pick([.5, .5, .12])) for w in W for sg in (1, -1)]; h.flat(D, -.5, .92); h.flat(D + castle, -1., -.5); h.bulkhead(-.5, D, D + castle, paint[2], mat='paint'); [mast(k, (x, D, 0), hh, .24, y, s_, belly=(1.2, 0, 0), hull=h, x=x) for x, hh, y, s_ in masts]; h.lid = -9; k.lamp((0, 1.8, B + .8), AMBER, 14, size=.4); k.lamp((0, 1.8, -B - .8), AMBER, 14, size=.4)
        lantern(k, (-L * .52, D + castle + 1.7, 0), 2., 40., 0); k.barrel((3.2, D, 1.2), tint=OLD); k.coil((-1.2, D, -1.4), .3, 5); wash = k.line((-L * .2, D + 3.2, 1.5), (L * .22, D + 3.4, -1.), .014, .4, tint=ROPE); [k.sheet(np.stack([np.stack([c + [-.25 + s_ * .5, -t_ * .75, .06 * np.sin(t_ * 3 + s_ * 4)] for s_ in (0, .5, 1)]) for t_ in (0, .35, .7, 1)]), 'linen', tint=k.pick([CREAM, CORAL, TURQ, NAVY]), thick=.015) for c in wash[1:-1:2]]
    reef(k, h, np.linspace(-.85, .88, 9)); return h


@part
def crew_a(k): hulk(k, 21, 3.9, 4.2, (NAVY, CORAL, CREAM), (0, 0), masts=((2.0, 12, ((.6, 7.), (.86, 4.5)), (.75, None)),)) if False else hulk(k, 21, 3.9, 4.2, (NAVY, CORAL, CREAM), (4, 3), masts=((2.0, 12, ((.6, 7.), (.86, 4.5)), (.75, None)),))
@part
def crew_b(k): hulk(k, 18, 3.6, 3.9, (OCHRE, TURQ, WHITE), (-7, -2), D=3.0, masts=((1.0, 10.5, ((.55, 6.5),), (.5,)),))
@part
def crew_c(k): hulk(k, 23, 4.1, 4.4, (TURQ, NAVY, OCHRE), (3, -4), masts=((3.0, 12.5, ((.55, 7.5), (.85, 5.)), (.6, .7)), (-4., 9.5, ((.65, 5.5),), (.85,))))


@part
def slip(k):
    """The Carpenter's Slip: one ship he is building, for the day; her ribs up, her first planks on."""
    with k.at((0, .85, -1.2)):
        h = Hull(k, 17, 3.1, 4.0, 1.3, 0, paint=(OLD, OLD, OLD)); h.lid = -9; h.keel(rudder=False, mats=(.52, .42, .31)); h.ribs(np.linspace(-.92, .92, 17), broken=.12, r=.12)
        for sg in (1, -1):
            for i in range(9 if sg < 0 else 5): v = .45 + i * .42; e = .9 - .1 * (i * 3 % 4); u = np.linspace(-.95, e, 24); k.sweep(h.p(u, 0 * u + v, sg, .05), [(-.2, -.035), (.2, -.035), (.2, .035), (-.2, .035)], 'wood', (0, 0, sg), tint=A((.53, .43, .32)) * k.u(.88, 1.1))
        for sg in (1, -1): k.wall(h.out(sg), (-1, 1), (0, h.V * .75), 1., metric=h.half, skin=False, solid=1.4, kind='wood'); u = np.linspace(-.93, .93, 20); k.tube(h.p(u, 0 * u + h.V * .78, sg, .02), .06, 'wood', 6, tint=(.5, .4, .3), n=20)
    for x in (-6, -2, 2, 6): k.board((x, .0, -4.2), (x, .0, 1.8), .4, .4, 'oldwood', tint=OLD, step=1.); [k.post((x, .1, -1.2 + sg * 2.9), (x, 1.9, -1.2 + sg * 2.1), .11, tint=OLD) for sg in (-1, 1)]
    # scaffold along the near side, the bench, the timber
    for x in (-5, -1.6, 1.8, 5.2): k.post((x, -.5, 3.3), (x, 3.6, 3.3), .09, tint=OLD); k.post((x, 2.0, 3.3), (x, 1.95, 2.0), .06, tint=OLD, solid=False)
    for z in (2.35, 2.65, 2.95): k.board((-5.4, 2.06, z), (5.6, 2.06, z), .28, .06, 'oldwood', tint=A(OLD) * k.u(.85, 1.1), step=1.)
    k.slab((-5.4, 1.9, 2.1), (5.6, 2.1, 3.1), 'wood'); k.line((-5, 3.1, 3.3), (5.2, 3.1, 3.3), .025, .1, tint=ROPE); ladder(k, (7.7, 0, 2.6), (5.7, 2.1, 2.6)); shade(k, ((-5, 3.7, 3.3), (1.8, 3.7, 3.3), (1.6, 3.0, 7.2), (-4.8, 2.9, 7.2)), .4, SAILS[2]); [k.post((x, -.5, 7.3), (x, 3.1, 7.3), .08, tint=OLD) for x in (1.7, -4.9)]
    with k.at((-1.6, 0, 5.4)): k.table((0, 0, 0), 2.8, .85, .84, tint=(.46, .36, .27)); k.board((-.9, .90, .1), (.9, .90, .06), .2, .05, 'wood', tint=(.54, .44, .32)); k.tube([(.5, .92, -.2), (.85, .92, -.24)], .02, 'wood', n=2, tint=OLD); k.block((.92, .93, -.25), (.12, .08, .08), 'iron', tint=IRON); [k.coil((k.u(-1.4, 1.4), .0, k.u(.6, 1.3)), k.u(.03, .06), 2, .006, (.6, .5, .36)) for _ in range(16)]
    for i in range(4):
        for j in range(4 - i): k.board((-7.8 + .34 * j + .17 * i, .14 + .24 * i, 3.4), (-7.8 + .34 * j + .17 * i, .14 + .24 * i, 7.2), .32, .22, 'wood', tint=A((.5, .4, .3)) * k.u(.85, 1.1), step=1.)
    k.box((-8, 0, 3.4), (-6.6, .9, 7.2)); k.lathe([(0, .3), (.42, .32), (.55, .6), (.5, .95), (.46, .93), (.45, .75), (0, .75)], 'iron', tint=IRON, squash=lambda P: P + [4.2, 0, 5.6]); [k.tube([(4.2 + np.cos(a) * .3, .0, 5.6 + np.sin(a) * .3), (4.2 - np.cos(a) * .15, .16, 5.6 - np.sin(a) * .15)], .05, 'bark', 6, tint=(.3, .25, .22)) for a in np.arange(0, 6, 1.2)]; k.ball((4.2, .12, 5.6), (.22, .08, .22), 'wax', 1, (.6, .28, .08), emit=1.6); k.lamp((4.2, .35, 6.3), (1, .45, .15), 20, size=.2); k.box((3.7, 0, 5.1), (4.7, .95, 6.1)); lantern(k, (1.7, 2.3, 7.3), 1.6, 26., .4)
    with k.at((-2.2, 0, 8.6)): name_sign(k, "The Carpenter's Slip", 2.4)



@part
def lighthouse(k):
    """It was here before the ships. Nobody has found out who built it, or for whom."""
    Y = 16.4; rad = lambda y: 2.55 + 1.35 * (1 - np.clip(y / Y, 0, 1)) ** 1.5 + .5 * np.clip(1 - y / 1.4, 0, 1) ** 2; row = .52; sd = k.seed()
    def f(off):
        def g(u, y): i = np.floor(y / row + 1e-6); b = (u * 11 / np.pi + .5 * (i % 2)) % 1; j = np.minimum(np.minimum(b, 1 - b) * 11, np.minimum(y / row - i, 1 - y / row + i) * 7); o = .055 * np.clip(j, 0, 1) ** .5; r = rad(y) + off + (o if off >= 0 else 0) + .03 * noise3(np.stack([np.sin(u) * 3, y, np.cos(u) * 3], -1).reshape(-1, 3), sd, .8).reshape(np.shape(u)); return np.stack([r * np.sin(u), y, r * np.cos(u)], -1)
        return g
    R = 3.0; d = arch(0, 1.35, 2.5, .1); W = [arch(a * R, .55, 1.15, y) for a, y in ((2.2, 4.4), (-1.6, 7.0), (.6, 9.4), (-2.6, 11.4), (2.4, 13.4))]; g = np.random.default_rng(2); sh = g.uniform(.84, 1.1, (40, 24, 1)); yl = np.unique(np.clip(np.r_[np.arange(0, Y, row), np.arange(0, Y, row) + .06, np.arange(0, Y, row) + row - .06, np.arange(0, Y, row) + .001], 0, Y)); ul = np.linspace(-np.pi, np.pi, 133)
    tone = lambda P, u, y: np.clip(np.where((((y / Y * 3.2 + u / TAU) % 1) < .5)[:, None], A(CORAL) * 1.05, A(CREAM) * 1.02) * sh[(y / row).astype(int), (((u + np.pi) * 11 / np.pi + .5 * ((y / row).astype(int) % 2)) % 22).astype(int)] * (1 - .25 * np.clip(noise3(P, sd, .5), 0, 1))[:, None], 0, 1)
    k.wall(f(0.), (-np.pi, np.pi), (0, Y), .3, [d, *W], 'plaster' if False else 'stone', R, tone=lambda P, u, y: np.clip(tone(P, u, y) * 1.25, 0, 1), lines=(ul, yl), solid=.9, kind='stone'); k.wall(f(-.42), (-np.pi, np.pi), (0, Y - .1), .6, [d, *W], 'stone', R, inside=True, tint=(.48, .42, .36), solid=1.2); [k.rim(w, f(0.), f(-.42), R, 'stone', (.50, .44, .38)) for w in (d, *W)]; [k.voussoirs(w, f(0.), R, .3, .10, mat='stone', tints=[A(CREAM), A((.5, .42, .34))]) for w in (d, *W)]; [k.glazing(w, f(0.), f(-.42), R, .6, 'pane', (.5, .48, .4), .12, 'iron') for w in W]
    p, yw = k.door('lighthouse', d, f(0.), R, .22); k.hang('lighthouse', p, yw, 1.3, 2.45, lambda kk, sg: leaf(kk, sg, 1.3, 2.45, TURQ, True), swing=112.); k.flagfloor(rad(0) - .3, .1, tints=[(.46, .38, .32), (.42, .36, .32)], size=.6); k.post((0, 0, 0), (0, Y, 0), .24, tint=(.44, .37, .29))
    A0, turns = .9, 3.1; t = np.linspace(0, 1, 110); ang = A0 + t * turns * TAU; rr = rad(t * Y) - 1.12; path = np.stack([np.sin(ang) * rr, .1 + t * (Y - .1), np.cos(ang) * rr], 1); ns = int(Y / .2)
    for i in range(ns): v = (i + 1) / ns; a = A0 + v * turns * TAU; o = A([np.sin(a), 0, np.cos(a)]); y = .1 + v * (Y - .1) - .035; k.board(o * .18 + [0, y, 0], o * (rad(y) - .44) + [0, y, 0], .40, .07, 'oldwood', tint=A(OLD) * k.u(.8, 1.12), step=1.2)
    k.ramp(path, 1.55, 'wood'); q = np.linspace(0, 1, 90); a = A0 + q * turns * TAU; k.tube(np.stack([np.sin(a) * .42, 1.05 + q * (Y - .3), np.cos(a) * .42], 1), .03, 'rope', 6, n=90, tint=ROPE)
    E = A0 + turns * TAU; hole = lambda x, z: np.hypot(x, z) < 2.1 and (E - np.arctan2(x, z)) % TAU < 2.35 or np.hypot(x, z) < .3; G = 3.75
    k.boards(lambda x, z: np.hypot(x, z) < G and not hole(x, z), (-G, -G), (G, G), Y, .27, 'oldwood', OLD, 'x', .07, step=1.); g_ = np.linspace(-G, G, 25); P = A([[x, Y, z] for x in g_ for z in g_]); F = quads(25, 25); m = P[F].mean(1); F = F[[np.hypot(c[0], c[2]) < G and not hole(c[0], c[2]) for c in m]]; k.solid(P, np.vstack([F, F[:, ::-1]]), 'wood')
    for i in range(16): a = TAU * i / 16; o = A([np.sin(a), 0, np.cos(a)]); k.tube([o * 2.5 + [0, Y - 1.1, 0], o * 3.0 + [0, Y - .5, 0], o * 3.7 + [0, Y - .1, 0]], .09, 'oldwood', 6, tint=OLD); k.tube([o * 3.68 + [0, Y, 0], o * 3.7 + [0, Y + 1.1, 0]], .035, 'iron', 6, n=2, tint=IRON)
    a = np.linspace(0, TAU, 49); [k.tube(np.stack([3.7 * np.sin(a), 0 * a + Y + h_, 3.7 * np.cos(a)], 1), .035, 'iron', 6, n=49, tint=IRON, caps=False) for h_ in (.55, 1.1)]; s_ = ring(20, 3.7, Y); k.solid(np.vstack([s_, s_ + [0, 1.25, 0]]), np.vstack([quads(2, 20, True), quads(2, 20, True)[:, ::-1]]), 'metal')
    for i in range(8): a = TAU * (i + .5) / 8; o = A([np.sin(a), 0, np.cos(a)]); k.tube([o * 2.45 + [0, Y, 0], o * 2.4 + [0, Y + 2.9, 0]], .06, 'iron', 7, n=3, tint=IRON); k.pole(o * 2.45 + [0, Y, 0], o * 2.4 + [0, Y + 2.9, 0], .06)
    k.lathe([(2.9, Y + 2.75), (2.95, Y + 2.85), (2.5, Y + 3.3), (1.7, Y + 4.1), (.8, Y + 4.7), (.32, Y + 5.0), (.34, Y + 5.3), (.12, Y + 5.6), (.05, Y + 7.0), (0, Y + 7.05)], 'metal', 26, (.26, .42, .38), wob=.008); k.lathe([(2.9, Y + 2.8), (1.5, Y + 3.7), (0, Y + 4.2)], 'oldwood', 20, OLD, flip=True); [k.lathe([(r, y - .04), (r + .06, y), (r, y + .04)], 'metal', 26, BRASS) for r, y in ((2.93, Y + 2.86), (1.72, Y + 4.12))]
    # the lens: ring over ring of thick old glass, cold until somebody lights it
    k.lathe([(.6, Y), (.55, Y + .1), (.3, Y + .25), (.28, Y + .75), (.75, Y + .85), (.75, Y + .92)], 'metal', 18, BRASS)
    for i in range(9): y = Y + 1.0 + i * .17; r = .72 * np.sin(np.pi * (.22 + .56 * i / 8)); k.lathe([(r - .06, y - .075), (r + .05, y - .05), (r + .10, y), (r + .05, y + .05), (r - .06, y + .075)], 'glaze', 20, (.44, .54, .50), gloss=1.)
    [k.tube([(np.cos(a) * .55, Y + .9, np.sin(a) * .55), (np.cos(a) * .86, Y + 1.7, np.sin(a) * .86), (np.cos(a) * .55, Y + 2.55, np.sin(a) * .55)], .03, 'metal', 6, tint=BRASS) for a in np.arange(0, 6, TAU / 6)]; k.pole((0, Y, 0), (0, Y + 2.6, 0), .66); k.spot('great_flame', (0, Y + 1.7, 0)); k.lamp((0, Y + 1.7, 0), (1, 1, 1), 5200, 'great', .7)
    lantern(k, (0, 2.6, 1.4), 1.7, 220., 1.2); k.lamp((1.2, 1.7, .6), AMBER, 90., size=.5); lantern(k, (-1.3, 6.4, 0), 1.6, 130., 1.); lantern(k, (1., 11., .8), 1.6, 130., 1.); lantern(k, (0, 2.45, 4.6), 1.7, 34., .4); k.crate((-1.9, .1, -1.6), .8, .6, .6, 40, tint=OLD); k.coil((1.7, .1, -1.6), .3, 5)
    for i in range(26): a = k.u(0, TAU); y = abs(k.r.normal(0, 1.4)); r = float(rad(y)); abs((a + np.pi) % TAU - np.pi) > .45 and coral(k, (np.sin(a) * (r + .1), y - .05, np.cos(a) * (r + .1)), k.u(.4, 1.0), 3)
    class Shell:
        M = k.M.copy()
        def inside(s, P): q = (P - s.M[:3, 3]) @ s.M[:3, :3]; return (np.hypot(q[:, 0], q[:, 2]) < rad(q[:, 1]) - .3) & (q[:, 1] < Y - .15)
    k.shells[k.house] = Shell()
    with k.at((3.1, 0, 6.0)): name_sign(k, 'The Lighthouse', 1.9)


# ------------------------------------------------------------------ between the ships

@part
def ground(k):
    H = plan.HOUSES[T]; Z = -9.; g = np.random.default_rng(5)
    def wp(n, p): h = plan.at(T, n); K = TownKit(); 
    def at(n, p):
        h = plan.at(T, n); a = np.radians(h['yaw']); return A([h['p'][0] + np.cos(a) * p[0] + np.sin(a) * p[2], p[1], h['p'][2] - np.sin(a) * p[0] + np.cos(a) * p[2]])
    # the Sand Ring: a wreck's ribs stood in a circle
    for i in range(26):
        a = TAU * (i + .5) / 26; o = A([np.sin(a), 0, np.cos(a)]); c = A([0, 0, Z]) + o * 8.2; gap = abs((a + np.pi) % TAU - np.pi) < .35 or abs(a - np.pi) < .35
        if not gap: hh = 2.9 + 1.1 * np.sin(i * 1.7); k.tube([c - [0, .8, 0], c + [0, hh * .45, 0] + o * .45, c + [0, hh * .8, 0] + o * .25, c + [0, hh, 0] - o * .35], (.22, .19, .15, .08), 'oldwood', 8, tint=A(OLD) * k.u(.8, 1.1), n=12); k.pole(c - [0, .3, 0], c + [0, hh * .8, 0] + o * .4, .2)
        if not gap and i % 4 == 1: lantern(k, tuple(c + [0, 1.75, 0] - o * .1), 1.6, 34., .3)
    for y in (.7, 1.25):
        for a0, a1 in ((.42, np.pi - .42), (np.pi + .42, TAU - .42)): a = np.linspace(a0, a1, 40); k.tube(np.stack([np.sin(a) * 8.35, y + .06 * np.sin(a * 13), Z + np.cos(a) * 8.35], 1), .045, 'rope', 7, n=40, tint=ROPE, caps=False)
    for i in range(110): a = g.uniform(0, TAU); r = 8.2 + g.normal(0, .35); abs((a + np.pi) % TAU - np.pi) > .3 and abs(a - np.pi) > .3 and k.ball((np.sin(a) * r, .02, Z + np.cos(a) * r), (g.uniform(.1, .26), g.uniform(.08, .16), g.uniform(.1, .26)), 'stone', 1, A((.46, .36, .30)) * g.uniform(.8, 1.1), lump=.2)
    # duckboards from the gate, and from door to door
    def duck(P, w=1.7):
        C = spline(A(P), max(6, int(np.linalg.norm(np.diff(A(P), axis=0), axis=1).sum() / .34))); D_ = np.gradient(C, axis=0)
        for c, d in zip(C, D_):
            if g.random() < .07: continue
            r = unit(np.cross(d, [0, 1, 0])); q = c + r * g.normal(0, .05); y = .035 + g.normal(0, .012); k.board(q - r * w / 2 * g.uniform(.88, 1.1) + [0, y, 0], q + r * w / 2 * g.uniform(.88, 1.1) + [0, y + g.normal(0, .015), 0], .28, .05, 'oldwood', tint=A(OLD) * g.uniform(.75, 1.15), step=1.2)
    duck([(0, 0, -52), (.4, 0, -42), (-.6, 0, -30), (0, 0, -18.2)], 2.3); duck([(0, 0, -.2), (.3, 0, 8), (0, 0, 18.5)], 2.0)
    for n, z, via in (('capsize', 7.6, (13, 0, -1)), ('good_measure', 6.6, (-13, 0, -2)), ('second_wife', 6.6, (-10, 0, 7)), ('compass_rose', 7.4, (12, 0, 10))): e = at(n, (0, 0, z)); duck([(np.sign(via[0]) * 1.5, 0, 3.5), via, tuple(e)])
    duck([(9.5, 0, 1.5), (22, 0, 8.5), (33, 0, 9.5), tuple(at('lighthouse', (0, 0, 5.2)))]); duck([(-.6, 0, -30), (-5, 0, -29.5), tuple(at('slip', (0, 0, 8.4)))])
    # the bridges between the decks
    a, b = at('patience', (-15.2, 6.05, -1.)), at('compass_rose', (-1.0, 3.7, .5)); a = at('patience', (-14.8, 6.05, 0)) if False else a
    # shades over the ways
    P = [(-4.6, 4.6, 2.5), (4.2, 4.9, 2.2), (4.6, 4.2, 9.6), (-4.4, 4.0, 9.2)]; [k.post((p[0] * 1.06, -.7, p[2]), (p[0], p[1] + .15, p[2]), .13, tint=OLD) for p in P]; shade(k, P, .9, SAILS[0]); P = [(5.2, 4.7, 1.2), (12.6, 4.4, .4), (12.9, 3.7, 6.2), (5.6, 4.1, 7.4)]; [k.post((p[0], -.7, p[2]), (p[0], p[1] + .15, p[2]), .12, tint=OLD) for p in P]; shade(k, P, .8, SAILS[3]); P = [(-5.4, 4.6, 1.4), (-12., 4.8, .6), (-12.6, 3.9, 6.8), (-5.8, 4.2, 7.8)]; [k.post((p[0], -.7, p[2]), (p[0], p[1] + .15, p[2]), .12, tint=OLD) for p in P]; shade(k, P, .8, SAILS[2])
    [lantern(k, p, 1.9, 48., .5) for p in ((0, 2.6, 6.2), (9.2, 2.5, 4.), (-9.2, 2.6, 4.2))]
    # under them: nets, a stall of what the tide left, barrels
    with k.at((8.9, 0, 5.6), 200): k.table((0, 0, 0), 2.6, 1.0, tint=OLD); [coral(k, (x, .78, 0), .3, 3) for x in (-.9, -.2, .5)]; [k.ball((x, .84, .3), .09, 'glaze', 2, c) for x, c in ((-1.1, (.28, .48, .44)), (.1, (.30, .42, .5)), (1., (.36, .5, .4)))]
    with k.at((-9., 0, 6.), 160): k.table((0, 0, 0), 2.4, 1., tint=OLD); [k.coil((x, .78, .05), .2, 4) for x in (-.8, .0)]; k.crate((.8, .78, 0), .5, .3, .4, 8, tint=OLD, lid=False)
    for p, y, s_ in (((9, 0, -46.5), 30, 1.), ((-12.5, 0, 12.), 70, .9), ((14.5, 0, 15), 200, .9)): dinghy(k, tuple(A(p) + [0, .02, 0]), y, s_, k.pick([TURQ, CORAL, CREAM]))
    dinghy(k, (-7., .72, -46.), -25, 1., CORAL, over=True); net(k, (5.2, 2.5, -43.5), (10.6, 2.5, -41.6)); [k.post((x, -.6, z), (x, 2.6, z), .08, tint=OLD) for x, z in ((5.2, -43.5), (10.6, -41.6))]; net(k, (-20.5, 2.4, 5), (-16., 2.4, 8.2)); [k.post((x, -.6, z), (x, 2.5, z), .08, tint=OLD) for x, z in ((-20.5, 5), (-16., 8.2))]
    for x, z in ((2.9, 3.4), (3.6, 3.2), (-13.4, 1.), (13.8, 2.4), (-3.2, -41), (4.0, -26.5), (-20, -16.5), (19.5, 12.5)): k.barrel((x, 0, z), k.u(.3, .37), k.u(.75, .92), tint=OLD)
    for x, z, y in ((-3.9, -40.4, 14), (4.8, -26, 40), (-13.6, 1.9, 5), (18.7, 13, 25)): k.crate((x, 0, z), .9, .6, .65, y, tint=OLD)
    # the gate: a ship's two halves of a rib crossing over the way, an anchor at its foot
    for sg in (-1, 1): k.tube([(sg * 3.4, -1., -50), (sg * 4.0, 2.2, -50), (sg * 3.2, 4.6, -50), (sg * .9, 6.4, -50 + sg * .16), (-sg * .8, 7.2, -50 + sg * .16)], (.34, .30, .26, .2, .12), 'oldwood', 9, tint=OLD, n=16); k.pole((sg * 3.7, 0, -50), (sg * 3.9, 3, -50), .32); lantern(k, (sg * 3.1, 2.7, -50.1), 2., 50., .9)
    k.lash((0, 6.8, -50), (0, 0, 1), .3, .5, tint=ROPE); k.sign((0, 4.3, -50.1), 180, 3.0, .72, 'Nevertide', 1.7); anchor(k, (-5.4, -.3, -49.6), 30, 1.5, 14); anchor(k, (15.5, -.25, 7.5), 100, 1.1, -12)
    # lamps on oars along the ways
    for x, z in ((2.2, -43), (-2.6, -36), (2.0, -25), (-2.2, -21.5), (2., 13), (-15.6, 3.6), (16.8, 4.4), (-15., -4.8), (27, 10.6), (20.5, 19.6), (-19., 13.4)): p = A([x, 0, z]); t = p + [k.u(-.2, .2), 3.0, k.u(-.2, .2)]; k.post(p - [0, .6, 0], t, .05, tint=OLD); k.sheet(np.stack([np.stack([t + [q * .11 * np.sin(np.pi * min(v + .22, 1)) , -.1 + v * .75, 0] for q in (-1, 0, 1)]) for v in np.linspace(0, 1, 6)]), 'oldwood', tint=OLD, thick=.03); lantern(k, tuple(t + [.28, -.95, 0]), 1.6, 34., .4); k.tube([t - [0, .1, 0], t + [.28, -.05, 0]], .02, 'iron', 5, n=2, tint=IRON)
    # coral in the open sand, more of it every year
    busy = lambda x, z: any(np.hypot(x - h[0], z - h[1]) < 6.2 for h in H.values()) or (abs(x) < 3 and (z < -17 or z > -1)) or np.hypot(x, z + 9) < 10 or (abs(x) < 15 and -2 < z < 10)
    for _ in range(130):
        r, u = 56 * g.uniform(.2, 1) ** .6, g.uniform(0, TAU); x, z = np.sin(u) * r, np.cos(u) * r
        if not busy(x, z) and noise3(A([[x, 0, z]]), 12, .09)[0] > .1: coral(k, (x, -.06, z), g.uniform(.5, 1.6), int(g.integers(3, 6)))
    for x, z, y in ((-38, -26, 20), (40, -26, 160), (-22, 42, 80), (44, 32, 240)):                # wrecks that did not make it: bare ribs in the dunes
        with k.at((x, -.7, z), y, 6, k.u(-9, 9)): h = Hull(k, k.u(12, 17), 2.9, 3.4, 1.2); h.lid = -9; h.keel(rudder=False); h.ribs(np.linspace(-.85, .9, 11), broken=.75, r=.13)
    yards(k, H, at, g)
    k.shells.pop('ground', None)


FISH = [(.42, .46, .48), (.50, .42, .36), (.38, .42, .40)]


def dryfish(k, p, yaw, w=2.6):
    """Fish of the night tide, split and hung up in the sun."""
    with k.at(p, yaw):
        for x in (-w / 2, w / 2): k.post((x, -.4, -.4), (x * .96, 1.9, 0), .05, tint=OLD); k.post((x, -.4, .4), (x * .96, 1.9, 0), .05, tint=OLD, solid=False)
        for y, z in ((1.85, 0), (1.30, .14), (1.30, -.14)):
            k.tube([(-w / 2 - .15, y, z), (w / 2 + .15, y, z)], .022, 'oldwood', 5, tint=OLD, n=2); x = -w / 2 + .22
            while x < w / 2 - .15:
                l = k.u(.30, .46); b = l * k.u(.16, .22); t = np.linspace(0, 1, 8); q = np.r_[0.02, .5, .9, 1., .82, .5, .16, .75] * b; c = A([x, y - .03, z]) - A([0, 1, 0]) * (t[::-1] * l)[:, None]; e = unit(A([1, 0, k.u(-.5, .5)])); k.sheet(np.stack([c - e * q[:, None], c + np.cross(e, [0, 1, 0]) * .018, c + e * q[:, None]], 1), 'metal', tint=A(k.pick(FISH)) * k.u(.85, 1.1), thick=.006); x += b * 2 + k.u(.05, .12)
        k.box((-w / 2, 0, -.3), (w / 2, 1.9, .3))


def crabpot(k, p, s=1.):
    with k.at(p, k.u(0, 360), scale=s):
        for y, r in ((.03, .34), (.18, .37), (.34, .33), (.46, .20)): a = np.linspace(0, TAU, 14); k.tube(np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1), .012, 'reed', 5, n=14, tint=OLD, caps=False)
        for a in np.arange(0, 6.2, TAU / 14): k.tube([(np.cos(a) * r, y, np.sin(a) * r) for y, r in ((.0, .33), (.18, .375), (.34, .335), (.48, .16))], .009, 'reed', 4, n=6, tint=OLD, caps=False)


def yards(k, H, at, g):
    """What a crew leaves on the sand: between ships that sail tomorrow, as they have for a hundred and ten years."""
    HALF = dict(patience=17, capsize=13.5, good_measure=12, second_wife=11, compass_rose=11, slip=9, crew_a=10.5, crew_b=9, crew_c=11.5, lighthouse=3); W = [((0, -52), (0, -18), 2.4), ((0, 0), (0, 19), 2.4), ((0, 3), (22, -3), 2.), ((0, 3), (-21, -6), 2.), ((0, 5), (-20, 15), 2.), ((0, 6), (21, 21), 2.), ((9.5, 1.5), (40, 6), 2.), ((0, -30), (-13, -30), 2.)]
    def way(x, z, r):
        for a, b, w in W:
            a, b = A(a), A(b); d = b - a; t = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / (d @ d), 0, 1)
            if np.hypot(x - a[0] - d[0] * t, z - a[1] - d[1] * t) < w * .6 + r: return True
        if np.hypot(x, z + 9) < 10.2 + r: return True
        for n, l in HALF.items():                                          # not inside a hull
            q = at(n, (0, 0, 0)); e = unit(at(n, (1, 0, 0)) - q); v = A([x, 0, z]) - q; u = abs(v @ e); o = np.linalg.norm(v - (v @ e) * e)
            if u < l + .4 + r and o < 5.1 * (1 - .4 * (u / l) ** 3) + r: return True
        return np.hypot(x, z) > 58
    pl = yard.Places(k, [], way, 8, [tuple(at(n, (0, 0, 6.6))[[0, 2]]) for n in H])
    for x, z, r in ((9, -46.5, 2.3), (-12.5, 12, 2.2), (14.5, 15, 2.2), (-7, -46, 2.2), (8, -42.5, 2.8), (-18, 6.6, 2.8), (8.9, 5.6, 1.6), (-9, 6, 1.6), (-5.4, -49.6, 1.8), (15.5, 7.5, 1.6), (10, 6, 1.), (-9, -32, 2.), (-6, -48, 1.), (0, 5, 5.), (9, 4, 4.4), (-9, 4, 4.4), (3.3, 3.3, .8), (-3.6, -40.8, 1.), (4.4, -26.3, 1.), (-20, -16.5, .6), (19.2, 12.8, 1.), (2.2, -43, .3), (-2.6, -36, .3), (2.0, -25, .3), (-2.2, -21.5, .3), (2., 13, .3), (-15.6, 3.6, .3), (16.8, 4.4, .3), (-15., -4.8, .3), (20.5, 19.6, .3), (-19., 13.4, .3)): pl.take(x, z, r)
    side = lambda r, n, f: [f(*q) for q in (pl.open(r, lambda g: (lambda n_, sg: tuple((at(n_, (g.uniform(-.8, .8) * HALF[n_], 0, sg * g.uniform(5.4, 8.5)))[[0, 2]])))(list(H)[int(g.integers(len(H)))], 1 if g.random() < .7 else -1)) for _ in range(n)) if q]
    here = lambda r, n, f: [f(*q) for q in (yard.along(pl, W + RIM, r) for _ in range(n)) if q]
    RIM = [((np.sin(a) * 10.6, -9 + np.cos(a) * 10.6), (np.sin(a + .5) * 10.6, -9 + np.cos(a + .5) * 10.6), .6) for a in np.arange(.5, 5.6, .5)]
    def lap(x, z, y):                                                      # on a log, a net over the knees
        k.tube([(x - np.cos(np.radians(y)) * .7, .20, z + np.sin(np.radians(y)) * .7), (x + np.cos(np.radians(y)) * .7, .21, z - np.sin(np.radians(y)) * .7)], .20, 'oldwood', 9, n=4, tint=OLD); yard.post(k, 'lap', (x, 0, z), y); q = (x + np.sin(np.radians(y)) * .75, z + np.cos(np.radians(y)) * .75)
        yard.heap(k, (q[0], 0, q[1]), .42, .20, 'rope', [(.42, .44, .38), (.36, .42, .42)], 20, (.07, .14)); crabpot(k, (x + np.cos(np.radians(y)) * 1.05, 0, z - np.sin(np.radians(y)) * 1.05)); crabpot(k, (x + np.cos(np.radians(y)) * 1.1, .48, z - np.sin(np.radians(y)) * 1.05), .8); [k.ball((q[0] + k.u(-.5, .5), .09, q[1] + k.u(-.5, .5)), .09, 'glaze', 2, k.pick([(.28, .48, .44), (.30, .42, .50)])) for _ in range(3)]
    def bench_(x, z, y):                                                   # a plank on trestles, being made to fit
        with k.at((x, 0, z), y): [k.post((sx * .85, 0, sz * .3), (sx * .85, .78, sz * .08), .04, tint=OLD, solid=False) for sx in (-1, 1) for sz in (-1, 1)]; k.board((-1.25, .82, 0), (1.25, .82, 0), .30, .05, 'oldwood', tint=A(OLD) * 1.2); k.box((-1.2, 0, -.2), (1.2, .85, .2)); [k.tube([(a, .015, .5 + b), (a + .06, .035, .55 + b), (a + .10, .012, .6 + b)], .012, 'wood', 4, tint=(.52, .42, .28)) for a, b in k.r.uniform(-.8, .8, (14, 2)) * [1, .4]]; yard.post(k, 'hammer', (.15, 0, -.55), 0)
    def sew(x, z, y): mend(x, z, y); a = np.radians(y); yard.post(k, 'sew', (x - np.sin(a) * 1.0, 0, z - np.cos(a) * 1.0), y); yard.post(k, 'sew', (x + np.sin(a) * 1.0 + .3 * np.cos(a), 0, z + np.cos(a) * 1.0 - .3 * np.sin(a)), y + 180)
    def nap(x, z, y): yard.bedding(k, (x, 0, z), y + 90, k.pick([CREAM, TURQ, CORAL]), (.50, .46, .38)); yard.post(k, 'sleep', (x, .12, z), y + 90); cargo_ = k.sack((x - np.sin(np.radians(y)) * .8, 0, z - np.cos(np.radians(y)) * .8), .25, .5)
    def watch(x, z, y):
        fire(x, z, y)
        for a, kind in ((2.1, 'sit'), (4.2, 'sit'), (3.15, 'stir')): r_ = 1.45 if kind == 'sit' else .82; yard.post(k, kind, (x + np.sin(a) * r_, 0, z + np.cos(a) * r_), np.degrees(a) + 180)
    def fire(x, z, y):                                                     # where a watch sits: stones, embers, a pot, three seats
        [k.ball((x + np.sin(a) * .55, .05, z + np.cos(a) * .55), (.15, .11, .13), 'stone', 1, A((.44, .38, .34)) * k.u(.8, 1.1), lump=.25) for a in np.arange(0, 6.2, TAU / 9)]; [k.tube([(x + np.sin(a) * .4, .04, z + np.cos(a) * .4), (x, .24, z)], .05, 'bark', 6, n=2, tint=(.20, .16, .14)) for a in (0, 1.3, 2.6, 3.8, 5.)]; k.ball((x, .06, z), (.26, .07, .26), 'clinker', 1, (.55, .18, .05), emit=.8); k.flame((x, .12, z), .42, 'fire'); k.lamp((x, .6, z), AMBER, 34, 'fire', size=.2)
        for a in (0, 2.1, 4.2): q = (x + np.sin(a) * 1.45, 0, z + np.cos(a) * 1.45); k.tube([(q[0] - np.cos(a) * .6, .2, q[2] + np.sin(a) * .6), (q[0] + np.cos(a) * .6, .22, q[2] - np.sin(a) * .6)], .2, 'oldwood', 9, n=3, tint=OLD); k.box((q[0] - .4, 0, q[2] - .4), (q[0] + .4, .4, q[2] + .4))
        for a in (.4, 2.5, 4.6): k.tube([(x + np.sin(a) * .8, 0, z + np.cos(a) * .8), (x, 1.5, z)], .025, 'wood', 5, n=2, tint=OLD)
        k.line((x, 1.48, z), (x, .85, z), .008, mat='iron', n=2)
        with k.at((x, 0, z)): k.lathe([(0, .5), (.17, .52), (.22, .64), (.20, .78), (.22, .80), (.18, .79), (.17, .66), (0, .62)], 'iron', tint=IRON)
        k.box((x - .5, 0, z - .5), (x + .5, .5, z + .5))
    def mend(x, z, y):                                                     # a sail on trestles, half a patch sewn on
        with k.at((x, 0, z), y): [k.post((sx * 1.2, 0, sz * .5), (sx * 1.2, .82, sz * .1), .045, tint=OLD, solid=False) for sx in (-1, 1) for sz in (-1, 1)]; k.tube([(-1.35, .84, 0), (1.35, .84, 0)], .05, 'oldwood', 7, n=2, tint=OLD); u, v = np.meshgrid(np.linspace(-1.2, 1.2, 9), np.linspace(-1, 1, 13)); k.sheet(np.stack([u, .90 - .78 * np.abs(v) ** 1.5 + .02 * np.sin(u * 7), v * .95 + .06 * np.sin(u * 5 + v)], -1), 'canvas', tint=k.pick(SAILS), thick=.012); k.box((-1.3, 0, -.5), (1.3, .9, .5))
    here(1.9, 2, watch); here(1.3, 4, lap); here(1.55, 2, sew); here(1.35, 2, bench_); here(1.2, 1, nap)
    here(.62, 9, lambda x, z, y: [f() for f in ((lambda: k.coil((x, 0, z), .32, 6, .026), lambda: k.tube([(x, .03, z + .3), (x + .5, .03, z + .5), (x + .7, .03, z + 1.), (x + .2, .03, z + 1.3)], .024, 'rope', 6, tint=ROPE)) if k.u(0, 1) < .45 else (lambda: crabpot(k, (x, 0, z)), lambda: crabpot(k, (x + .1, .48, z), .85), lambda: k.ball((x + .5, .09, z + .2), .09, 'glaze', 2, (.28, .48, .44))))])
    for a in (.75, 1.95, 4.35, 4.95): k.spot('work_sit', (np.sin(a) * 9.75, .06, -9 + np.cos(a) * 9.75)); k.spot('work_sit', (np.sin(a) * 8.75, .06, -9 + np.cos(a) * 8.75))
    def sunk(x, z, y):                                                     # half buried, one side up
        with k.at((x, -.30, z), y, k.u(-9, 9), k.u(-24, 24)): dinghy(k, (0, 0, 0), 0, k.u(.95, 1.25), k.pick([TURQ, CORAL, CREAM, NAVY, OCHRE]))
        coral(k, (x + k.u(-1, 1), -.04, z + k.u(-1, 1)), k.u(.4, .8), 3); k.u(0, 1) < .5 and k.tube([(x - .9, .25, z), (x + 1.4, .5, z + .6)], .025, 'wood', 5, n=2, tint=OLD)
    side(2.1, 7, sunk); [sunk(*q) for q in (pl.open(2.2, lambda g: (lambda r, a: (np.sin(a) * r, np.cos(a) * r))(g.uniform(30, 55), g.uniform(0, TAU))) for _ in range(7)) if q]
    def cargo(x, z, y):
        with k.at((x, 0, z), y): k.crate((-.45, 0, 0), .95, .62, .7, 4, tint=OLD); k.crate((.55, 0, .1), .8, .55, .6, -12, tint=A(OLD) * .9); k.crate((-.05, .64, .02), .7, .45, .5, 20, tint=A(OLD) * 1.08, lid=k.u(0, 1) < .5); k.barrel((-.2, 0, .95), .33, .85, tint=OLD); k.barrel((.62, 0, .98), .30, .8, tint=OLD); k.sack((1.2, 0, .5), .25, .5); k.coil((.6, .57, .1), .2, 4)
    side(1.35, 9, cargo)
    def nets(x, z, y): yard.heap(k, (x, 0, z), .8, .42, 'rope', [(.42, .44, .38), (.36, .42, .42)], 26, (.10, .2)); [k.ball((x + k.u(-.8, .8), k.u(.12, .4), z + k.u(-.8, .8)), .09, 'glaze', 2, k.pick([(.28, .48, .44), (.30, .42, .50)])) for _ in range(6)]; crabpot(k, (x + 1.0, 0, z + .5)); k.u(0, 1) < .6 and crabpot(k, (x + 1.05, .48, z + .45), .85)
    side(1.3, 8, nets); side(1.5, 5, lambda x, z, y: dryfish(k, (x, 0, z), y)); side(.8, 7, lambda x, z, y: (k.coil((x, 0, z), .34, 6, .026), k.coil((x + .5, 0, z + .3), .22, 4), k.tube([(x - .3, .03, z), (x - 1., .03, z + .5), (x - 1.3, .03, z - .2), (x - 1.9, .03, z + .1)], .024, 'rope', 6, tint=ROPE)))
    side(1.9, 3, fire)
    side(1.6, 4, mend); side(1.7, 5, lambda x, z, y: [k.post((x + d * np.sin(np.radians(y)), -.5, z + d * np.cos(np.radians(y))), (x + d * np.sin(np.radians(y)), 2.4, z + d * np.cos(np.radians(y))), .065, tint=OLD) for d in (-1.6, 1.6)] and yard.wash(k, (x - 1.6 * np.sin(np.radians(y)), 2.3, z - 1.6 * np.cos(np.radians(y))), (x + 1.6 * np.sin(np.radians(y)), 2.3, z + 1.6 * np.cos(np.radians(y))), [CREAM, WHITE, CORAL, TURQ, NAVY], .14))
    def shells(x, z, y): yard.heap(k, (x, 0, z), .55, .24, 'coral', [(.54, .50, .44), (.52, .42, .38), (.50, .47, .46)], 40, (.04, .09)); yard.tool(k, (x + .55, 0, z), y, 1, OLD)
    side(.8, 6, shells)
    # a star of old deck planks let into the Ring, level with the sand: the fleet's compass, and where a fight begins
    for i in range(16):
        a = TAU * i / 16; l = 3.3 if i % 4 == 0 else 2.3 if i % 2 == 0 else 1.5; c = A([0, 0, -9]); d = A([np.sin(a), 0, np.cos(a)]); e = A([d[2], 0, -d[0]])
        for sg, t in ((-1, CREAM), (1, (CORAL, NAVY, TURQ, NAVY)[i % 4])): q = np.linspace(.35, l, 7); w = .30 * (1 - (q - .35) / (l - .35)) * (1.25 if i % 4 == 0 else 1) + .008; P = np.stack([c + d * q[:, None] + A([0, .016 + .006 * (i % 2), 0]), c + d * q[:, None] + e * (sg * w)[:, None] + A([0, .010, 0])], 1); k.sheet(P, 'paint', tint=A(t) * k.u(.85, 1.05))
    with k.at((0, 0, -9)): k.lathe([(0, .035), (.28, .035), (.36, .025), (.39, -.02)], 'metal', tint=BRASS)
    for i in range(120): a = TAU * i / 120 + g.normal(0, .012); r = 3.75 + g.normal(0, .05); k.ball((np.sin(a) * r, .008, -9 + np.cos(a) * r), (g.uniform(.035, .06), .022, g.uniform(.035, .06)), 'coral', 0, A((.56, .52, .47)) * g.uniform(.85, 1.1))
    # seats round it for those who have bets on
    for a in (.75, 1.35, 1.95, 2.5, 3.8, 4.35, 4.95, 5.5): q = A([np.sin(a), 0, np.cos(a)]) * 9.75 + [0, 0, -9]; e = A([np.cos(a), 0, -np.sin(a)]); k.tube([q - e * 1.1 + [0, .24, 0], q + e * 1.1 + [0, .26, 0]], .22, 'oldwood', 9, n=4, tint=A(OLD) * k.u(.85, 1.1)); k.pole(q - e * 1.1 + [0, .2, 0], q + e * 1.1 + [0, .2, 0], .24)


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
