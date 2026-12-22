"""Candlewake, the town that never sleeps: bottle kilns of black clinker leaning on
each other round a candle that has burned for three hundred years. docs/BEYOND_TOWNS.md

make(k, only=None): builds the town (or only the named parts) into a TownKit.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from tkit import *          # noqa: F401,F403
from tkit import TownKit, S, TAU, arch, disc
import plan, yard
T = 'candlewake'; GROUND = (.045, .04, .04, 1)
SOLO = set(plan.HOUSES[T]) - {'hives'} | {'long_candle'}
WAX = [(.50, .49, .47), (.51, .46, .37), (.50, .41, .28), (.52, .51, .50)]
AMBER, BURNT, HONEY = hexc('d98a1c'), hexc('7a3a12'), hexc('f0b04a')
SOOT = A(.34, .32, .33); BRICKS = [(.30, .28, .30), (.36, .30, .30), (.24, .23, .26), (.44, .27, .22), (.38, .34, .34), (.28, .25, .27)]
IRON = (.46, .45, .46); OAK = (.40, .33, .26); FIRE = (1, .64, .33)


class Kiln:
    """A bottle of brick, its middle at the origin of k's present frame. prof: (radius, height) from the ground up."""
    def __init__(s, k, prof, lean=(0, 0), thick=.38, wob=.022, power=1.6):
        s.k, s.p = k, A(prof); s.R = s.p[0, 0]; s.H = s.p[-1, 1]; s.lean = A(lean); s.t = thick; s.w = wob; s.sd = k.seed(); s.pw = power; s.rad = PchipInterpolator(s.p[:, 1], s.p[:, 0], extrapolate=True); s.M = k.M.copy()

    def mid(s, y): y = np.asarray(y, float); q = np.clip(y / s.H, 0, 2) ** s.pw; return s.lean[0] * q, s.lean[1] * q
    def shell(s, u, y, off=0., wob=1.):
        u, y = np.broadcast_arrays(np.asarray(u, float), np.asarray(y, float)); c, q = np.sin(u), np.cos(u); n = noise3(np.stack([c * 1.5, y * .45, q * 1.5], -1).reshape(-1, 3), s.sd, 1.1).reshape(u.shape)
        r = s.rad(y) * (1 + s.w * wob * n) + off; x, z = s.mid(y); return np.stack([x + r * c, y, z + r * q], -1)
    def fo(s, u, y): return s.shell(u, y)
    def fi(s, u, y): return s.shell(u, y, -s.t, .4)
    def out(s, off): return lambda u, y: s.shell(u, y, off)

    def body(s, holes=(), bands=(), top=None, inside=None, tone=None, itint=(.80, .70, .60), res=.42, imat='clinker', ledge=True):
        """The brick outside and in. bands: heights of the proud courses, where the brick is laid anew to the smaller round. holes at u 0 = the door."""
        k = s.k; top = top or s.H; Y = [0, *bands, top]; s.holes = list(holes)
        def tn(P, u, y):
            g = .82 + .22 * noise3(P, s.sd + 5, .5) - .30 * (1 - S(0, 1.6, y)) - .22 * S(top * .72, top, y); return np.clip(A([.5, .485, .49]) * g[:, None], 0, 1)
        for a, b in zip(Y[:-1], Y[1:]):
            m = max(1, round(TAU * float(s.rad(a * .6 + b * .4)) / 1.5)) * 1.5 / TAU; H = [h for h in holes if h.y0 < b and h.y0 + h.h > a]
            k.wall(s.fo, (-np.pi, np.pi), (a, b), res, H, 'clinker', s.R, tone=tone or tn, uv=lambda u, y, m=m: np.stack([u * m, y], -1))
        it = inside or top; k.shells.setdefault(k.house, s)
        k.wall(s.fi, (-np.pi, np.pi), (0, it), res * 1.25, holes, imat, s.R, inside=True, tone=lambda P, u, y: np.clip(A(itint) * (1.02 + .14 * noise3(P, s.sd + 9, .7) - .5 * S(it * .45, it, y))[:, None], 0, 1), uv=lambda u, y: np.stack([u * round(TAU * s.R * .85 / 1.5) * 1.5 / TAU, y], -1))
        # inside: a ledge of brick ends all round with candles run together along it, and wax down the wall from there
        if it > 3 and ledge:
            y = min(2.75, it * .5); hit = lambda u, m=.25: any(h.y0 - m < y < h.y0 + h.h + m + .1 and abs((u - h.at / s.R + np.pi) % TAU - np.pi) * s.R < h.w / 2 + m for h in holes); fin = lambda u, yy: s.shell(u, yy, -s.t - .1, .4)
            k.course(fin, y, s.R, d=.3, h=.12, w=.30, out=.10, inward=True, tint=[A(c) * 1.5 for c in BRICKS], skip=hit); k.course(lambda u, yy: s.shell(u, yy, -s.t + .02, .4), y - .12, s.R, d=.22, h=.11, w=.17, out=.13, inward=True, tint=[A(c) * 1.4 for c in BRICKS], skip=hit)
            for u in np.arange(-3., 3.1, .62) + k.r.uniform(-.16, .16, 10 if len(np.arange(-3., 3.1, .62)) == 10 else len(np.arange(-3., 3.1, .62))):
                if hit(u, .5) or k.u(0, 1) < .25: continue
                p = s.shell(np.array([u]), np.array([y]), -s.t - .16, .4)[0]; k.candles((p[0], y + .06, p[2]), int(k.r.integers(2, 6)), .11, (.06, .3), (.022, .04), lit=.75); k.pour(lambda uu, yy: s.shell(uu, yy, -s.t - .20 + .12 * S(0, .25, y - yy), .4), (u - .09 * 3 / s.R - .06, u + .09 * 3 / s.R + .05), y + .06, (.12, k.u(.4, 1.1)), .05, tongues=3, res=.09, metric=s.R, tint=A(k.pick(WAX)))
        for f, ins in ((s.fo, False), (s.fi, True)): k.wall(f, (-np.pi, np.pi), (0, min(top, 4.2)), .8, [h for h in holes if h.h > 1.9], metric=s.R, skin=False, solid=.62)
        for h in holes: k.rim(h, s.fo, s.fi, s.R, 'clinker', A(SOOT) * 1.05, solid=h.h > 1.9)

    def foot(s, n=None, skip=lambda u: False, h=.42):
        """Big fire-blackened stones it stands on, never two alike, soot washed down between them."""
        k = s.k; n = n or int(TAU * s.R / .62); a = np.linspace(-np.pi, np.pi, n, endpoint=False) + k.r.uniform(-.03, .03, n); a = a[[not skip(v) for v in a]]
        p = s.shell(a, np.full(len(a), h * .28), .05); X = np.stack([np.cos(a), 0 * a, -np.sin(a)], 1); Z = np.stack([np.sin(a), 0 * a, np.cos(a)], 1); m = len(a); hh = k.r.uniform(.8, 1.35, m) * h
        k.bricks(p + A([0, 1, 0]) * (hh[:, None] * .5 - h * .42), X, (0, 1, 0), Z, np.stack([k.r.uniform(.45, .66, m), hh, k.r.uniform(.34, .5, m)], 1), 'stone', [(.25, .235, .235), (.30, .28, .27), (.21, .20, .21)], .05)

    def band(s, y, rows=((.09, .15),), skip=None):
        """Courses stepping out, with a row of brick ends on top."""
        for i, (o, h) in enumerate(rows): s.k.course(s.fo, y + i * .115, s.R, d=.2 + o, h=h, w=.32 if i % 2 == 0 else .19, out=o, tint=BRICKS, skip=skip, gap=.012)

    def iron(s, y, w=.10):
        """A flat hoop shrunk on while hot, with its lugs."""
        k = s.k; u = np.linspace(-np.pi, np.pi, 49); a, b = s.shell(u, y - w / 2, .02), s.shell(u, y + w / 2, .02); o = s.shell(u, y, .055) - s.shell(u, y, 0); P = np.stack([a, a + o * .8, b + o * .8, b], 1)
        k.add(P.reshape(-1, 3), quads(49, 4), np.stack(np.broadcast_arrays(A([[0, .03, .13, .16]]), u[:, None] * float(s.rad(y))), -1).reshape(-1, 2), 'iron', IRON, flip=False if np.cross(P[0, 1] - P[0, 0], P[1, 1] - P[0, 1]) @ (P[0, 1] * [1, 0, 1]) < 0 else True)
        g = k.u(0, 6); c = s.shell(np.array([g]), np.array([y]), .09)[0]; X = A([np.cos(g), 0, -np.sin(g)]); Z = A([np.sin(g), 0, np.cos(g)])
        k.bricks([c - X * .05, c + X * .05], X, (0, 1, 0), Z, (.045, w * 1.3, .12), 'iron', IRON, .01)

    def mouth(s, flame=1.6, tint=None, power=60., bowl=True):
        """The top of the neck: a lip of standing bricks, soot, an iron fire-basket and what burns in it."""
        k = s.k; y = s.H; r = float(s.rad(y)); x, z = s.mid(y)
        s.k.course(s.fo, y - .30, s.R, d=.26, h=.11, w=.2, out=.09, tint=BRICKS); s.k.course(s.fo, y - .10, s.R, d=.34, h=.26, w=.13, out=.15, tint=BRICKS, tilt=-.22); s.k.course(s.fo, y + .07, s.R, d=.34, h=.09, w=.26, out=.19, tint=BRICKS[:3])
        with k.at((x, y, z)):
            k.lathe([(0, -.55), (r - .1, -.5), (r - .06, .08)], 'iron', tint=(.10, .09, .09), flip=True)
            if not bowl: return
            for i in range(9): a = TAU * i / 9 + .1; c, q = np.cos(a), np.sin(a); k.tube([(c * r * .55, -.45, q * r * .55), (c * r * .78, .10, q * r * .78), (c * r * .74, .42 + .06 * np.sin(i * 5), q * r * .74), (c * r * .86, .56, q * r * .86)], .028, 'iron', tint=IRON)
            k.tube(np.stack([np.cos(np.linspace(0, TAU, 19)) * r * .78, np.full(19, .14), np.sin(np.linspace(0, TAU, 19)) * r * .78], 1), .03, 'iron', tint=IRON, n=19, caps=False)
            if flame:
                k.ball((0, .02, 0), (r * .66, .2, r * .66), 'wax', tint=WAX[1], lump=.12, emit=.35)
                for i in range(3): a = i * 2.2 + k.u(0, 1); k.flame((np.cos(a) * r * .22, .12, np.sin(a) * r * .22), flame * (1., .72, .55)[i], 'fire')
                k.lamp((0, .7, 0), FIRE, power, size=.25)

    def runs(s, y0, fall, n=3, thick=.09, mat='wax', tints=None, wide=(.5, 1.3), tongues=(3, 6), us=None, off=0.):
        """Wax (or glaze) that came over the shoulder."""
        k = s.k
        for i in range(n):
            u = (us[i] if us is not None else k.u(0, TAU)); w = k.u(*wide); t = A(k.pick(tints or WAX))
            if mat == 'wax':
                y1 = y0 + k.u(-.15, .15); R = float(s.rad(y1)); k.pour(s.out(off + .008 * i), (u - w / 2, u + w / 2), y1, (.06, .30), thick * .8, mat, tongues=int(k.r.integers(6, 10)), res=.10, metric=R, tint=t); k.drips(s.out(off + .01), (u - w * .47, u + w * .47), y1 - .05, (.3, fall[1]), int(w * R / .13) + 3, (.03, .075), R, tint=t); continue
            k.pour(s.out(off + .012 * i), (u - w / 2, u + w / 2), y0 + k.u(-.15, .15), (fall[0], k.u(.6, 1.) * fall[1]), thick * k.u(.8, 1.2), mat, tongues=int(k.r.integers(*tongues)), res=.13, metric=float(s.rad(y0 - fall[1] * .4)), tone=(lambda P, q, t=t: np.clip(t * (1.04 - .16 * q + .06 * noise3(P, 7, 1.5))[:, None], 0, 1)), gloss=1.6 if mat == 'glaze' else 1.)

    def frame(s, u, y, off=0.):
        """Where something fixed to the outside goes: position and the yaw that looks out."""
        p = s.shell(np.array([u]), np.array([y]), off)[0]; return p, np.degrees(u)

    def window(s, u, y, w=.62, h=1.0, kind='arch', bars=True, sill=True, emit=.62, lamp=0.):
        """Cuts nothing by itself: returns the hole; call dress_window once the wall stands."""
        c = u * s.R; f = arch(c, w, h, y) if kind == 'arch' else disc(c, y + w / 2, w / 2); f.u = u; f.kind = kind; f.o = dict(bars=bars, sill=sill, emit=emit, lamp=lamp); return f

    def dress_window(s, f, mid=.55):
        k = s.k; k.voussoirs(f, s.fo, s.R, .19, .10, tints=BRICKS); k.glazing(f, s.fo, s.fi, s.R, mid, tint=(.52, .46, .36), emit=f.o['emit']); u = f.u; w = f.w * float(s.rad(f.y0)) / s.R
        if f.o['bars']:
            p, yw = s.frame(u, f.y0 + f.h * .5, -s.t * .35)
            with k.at(p, yw):
                for x in ((0,) if w < .55 else (-w * .2, w * .2)): k.tube([(x, -f.h * .52, 0), (x, f.h * .47, 0)], .018, 'iron', tint=IRON, n=2)
                k.tube([(-w * .52, .02, .01), (w * .52, .02, .01)], .018, 'iron', tint=IRON, n=2)
        if f.o['sill'] and f.kind == 'arch':
            p, yw = s.frame(u, f.y0 - .05, .07)
            with k.at(p, yw):
                k.board((-w / 2 - .16, 0, 0), (w / 2 + .16, 0, 0), .34, .09, 'stone', tint=(.3, .28, .28))
                if k.u(0, 1) < .8: k.candles((k.u(-.1, .1) * w, .045, .03), int(k.r.integers(3, 6)), .15, (.08, .28), (.025, .045), lit=.6)
                k.pour(lambda uu, yy: np.stack([uu, yy, np.full_like(uu, .172) + .02 * (yy + .05)], -1), (-w * .5, w * .4), .055, (.06, .42), .04, tongues=4, res=.05, tint=A(k.pick(WAX)))
        if f.o['lamp']: p, _ = s.frame(u, f.y0 + f.h * .5, .35); k.lamp(p, FIRE, f.o['lamp'], size=.2)

    def doorway(s, f, name, step=True, sign=None, leaf=0):
        """Brick arch, worn step, hood lamp and the iron door in it. The hole f stands at u f.u."""
        k = s.k; u = f.u; w = f.w; h = f.h; k.voussoirs(f, s.fo, s.R, .30, .15, tints=BRICKS + [A(AMBER) * .75]); p, yw = s.frame(u, 0.)
        with k.at(p, yw):
            if step: k.board((-w * .75, .0, .28), (w * .75, .0, .28), .62, .13, 'stone', tint=(.30, .285, .28), round=(.05, .05)); k.slab((-w * .75, -.3, -.7), (w * .75, .05, .58), 'stone')
            for sx in (-1, 1):
                if k.u(0, 1) < .9: k.candles((sx * (w * .5 + .52), 0, k.u(.12, .3)), int(k.r.integers(4, 8)), .24, (.10, .62), (.03, .075), lit=.7, light=10.)
        q, _ = s.frame(u, 1., -.20); k.hang(name, (q[0], .065, q[2]), yw, w - .03, h - .09, lambda kk, sg: iron_door(kk, sg, w - .03, h - .09, leaf))


def iron_door(k, sg, w, h, style=0):
    """Riveted plates on a frame, an amber eye, a ring to pull. Hinge at x 0."""
    f = arch(0, w, h); L = A(f.line); g = np.linspace(-w / 2, w / 2, 9); top = lambda x: h - w / 2 + np.sqrt(np.maximum((w / 2) ** 2 - x * x, 0)); eye = (h * .66, .19 if style != 2 else .13)
    with k.at((sg * w / 2, 0, 0)):
        for z, fl in ((.035, False), (-.035, True)):
            q = np.linspace(0, 1, 15); X, Q = np.meshgrid(np.linspace(-1, 1, 17), q); X = X * w / 2; Y = Q * top(X); d = np.hypot(X, Y - eye[0]); F = quads(15, 17); P = np.stack([X, Y, z + 0 * X + .006 * smooth1(X * 5 + Y * 3, k.seed())], -1).reshape(-1, 3); near = (d.ravel() < eye[1])[F].any(1)
            k.add(P, F[~near], P[:, :2], 'iron', (.42, .41, .42), flip=fl)
            k.lathe([(0, 0), (.1, 0)], 'iron') if False else None
            th = np.linspace(0, TAU, 25); r2 = eye[1] * 1.45                                     # a riveted collar round the eye
            with k.at((0, eye[0], z), 0, 90 if z > 0 else -90): k.lathe([(eye[1] * .8, .0), (eye[1] * .86, .025), (r2 * .96, .022), (r2, 0)], 'metal', tint=(.40, .30, .18), flip=False); [k.ball((np.cos(a) * r2 * .88, .024, np.sin(a) * r2 * .88), .014, 'metal', 1, (.4, .32, .2)) for a in np.linspace(0, TAU, 10)[:-1]]
            for y in (.16, h * .40, h * .86):
                ww = min(w / 2, np.sqrt(max((w / 2) ** 2 - max(y - (h - w / 2), 0) ** 2, .01))) - .02; k.board((-ww, y, z * 1.25), (ww, y, z * 1.25), .085, .016, 'iron', up=(0, 0, 1), tint=(.34, .33, .34), step=.5)
                for x in np.arange(-ww + .06, ww, .17): k.ball((x, y, z * 1.55), .016, 'iron', 1, (.5, .47, .45))
        e = A([*L, L[0]]); k.tube(np.c_[e, 0 * e[:, 0]], .042, 'iron', tint=(.36, .35, .36), n=40, caps=False, flat=1.)
        t = np.linspace(0, TAU, 17)
        for fl in (False, True): P = np.vstack([[[0, eye[0], 0]], np.stack([np.cos(t) * eye[1] * .9, eye[0] + np.sin(t) * eye[1] * .9, 0 * t], 1)]); k.add(P, np.stack([np.zeros(16, int), np.arange(1, 17), np.arange(2, 18)], 1), P[:, :2], 'pane', (.52, .45, .34), emit=.6, flip=fl, crease=80.)
        for z in (.075, -.075): c = (sg * (w / 2 - .17), h * .45, z); k.tube([(c[0] + np.sin(t) * .065, c[1] - .06 + np.cos(t) * .065, z) for t in np.linspace(0, TAU, 12)], .011, 'metal', tint=(.42, .34, .2), n=14, caps=False); k.ball((c[0], c[1] + .005, z * .8), .022, 'metal', 1, (.42, .34, .2))
        if style == 1: k.pour(lambda u, y: np.stack([u, y, np.full_like(u, .045)], -1), (-w * .42, w * .1), h * .97, (.1, .9), .03, tongues=4, res=.06, tint=WAX[0])


def lantern(k, p, yaw=0., reach=.7, s=1.6, power=16., lit=True):
    """An iron arm from the wall (at p, looking out along yaw) and the caged candle that hangs from it."""
    with k.at(p, yaw):
        k.tube([(0, -.42, .02), (0, .1, .02)], .026, 'iron', tint=IRON, n=2); k.tube([(0, 0, .02), (0, .09, reach * .5), (0, .03, reach), (0, -.05, reach + .04), (0, -.06, reach - .03)], .019, 'iron', tint=IRON, n=9); k.tube([(0, -.38, .02), (0, -.16, reach * .3), (0, .055, reach * .62)], .014, 'iron', tint=IRON, n=6)
        k.line((0, -.03, reach), (0, -.24, reach), .008, mat='iron', n=2, tint=IRON); cage(k, (0, -.24 - .42 * s / 1.6, reach), s / 1.6, power, lit)


def cage(k, p, s=1., power=16., lit=True, wax=True):
    """A caged candle: six ribs, a little hat, run wax under it. Its foot at p, .42 high."""
    with k.at(p, k.u(0, 60), scale=s):
        k.lathe([(0, 0), (.11, 0), (.125, .02), (.10, .04), (0, .04)], 'iron', tint=IRON); k.lathe([(.15, .30), (.14, .315), (.06, .39), (.02, .41), (.02, .44), (0, .45)], 'iron', tint=IRON); k.lathe([(.145, .3), (.02, .37)], 'iron', tint=(.15, .14, .14), flip=True)
        for i in range(6): a = TAU * i / 6; c, q = np.cos(a), np.sin(a); k.tube([(c * .108, .03, q * .108), (c * .135, .16, q * .135), (c * .128, .31, q * .128)], .008, 'iron', 4, tint=IRON, n=4)
        k._stick((0, .04, 0), .055, .15, A(k.pick(WAX)), lit, 1.2)
        if wax: k.lathe([(.05, .035), (.10, .045), (.115, .03), (.11, -.03), (.09, -.06), (.05, -.03), (0, -.02)], 'wax', tint=A(k.pick(WAX)) * .95, wob=.16); k.tube([(.09, .0, .03), (.095, -.08, .03), (.095, -.16, .03)], (.016, .013, .017), 'wax', 5, tint=WAX[1], tips=True)
        if lit: k.lamp((0, .23, 0), FIRE, power, size=.09)


# ------------------------------------------------------------------ the shapes

FAT = [(4.9, 0), (5.35, 1.5), (5.4, 3.0), (4.95, 4.6), (3.7, 6.1), (2.3, 7.2), (1.72, 8.2), (1.6, 9.2), (1.72, 9.9)]
TALL = [(2.9, 0), (3.05, 2.2), (2.95, 5.0), (2.6, 7.8), (1.75, 10.2), (1.12, 12.0), (.98, 13.6), (1.08, 14.6)]
MID = [(3.6, 0), (3.85, 1.6), (3.7, 3.4), (2.95, 5.4), (1.75, 7.2), (1.15, 8.6), (1.05, 9.9), (1.18, 10.7)]
SQUAT = [(4.1, 0), (4.4, 1.2), (4.2, 2.6), (3.2, 4.2), (1.9, 5.4), (1.3, 6.3), (1.2, 7.2), (1.34, 7.8)]
BELL = [(4.4, 0), (4.3, 1.4), (3.9, 3.4), (3.45, 6.0), (3.0, 9.0), (2.2, 12.0), (1.45, 14.2), (1.3, 15.6), (1.5, 16.6)]
WIDE = [(5.3, 0), (5.7, 1.4), (5.6, 3.0), (4.9, 4.8), (3.4, 6.5), (1.9, 7.9), (1.35, 9.2), (1.25, 10.3), (1.4, 11.0)]


def dress(k, b, name, wins, door=(1.35, 2.45), bands=None, hoops=(), flame=1.5, runs=3, glaze=5, leaf=0, itint=(.80, .70, .60), foot=True, power=60., inside=None, mouthful=True, ledge=True):
    """A whole kiln from outside: brick, courses, hoops, openings, run wax, fire on top."""
    d = arch(0, *door); d.u = 0; W = [b.window(*w[:2], **(w[2] if len(w) > 2 else {})) for w in wins]; H = b.H; bands = bands or (H * .30, H * .55, H * .74)
    hits = lambda y, u: any(h.y0 - .35 < y < h.y0 + h.h + .3 and abs((u - h.at / b.R + np.pi) % TAU - np.pi) * b.R < h.w / 2 + .3 for h in [d] + W)
    b.body([d] + W, bands, inside=inside, itint=itint, ledge=ledge); foot and b.foot(skip=lambda u: abs(u) * b.R < door[0] / 2 + .42)
    for y in bands: b.band(y, skip=lambda u, y=y: hits(y, u))
    for y in hoops: b.iron(y)
    for w in W: b.dress_window(w)
    if door[0]: b.doorway(d, name, leaf=leaf)
    if glaze: b.runs(H * .80, (.5, H * .34), glaze, .03, 'glaze', [A(AMBER) * .8, A(BURNT), A(HONEY) * .7], (.7, 1.6), (4, 8))
    if runs: b.runs(H * .74, (.5, H * .30), runs, .11)
    if mouthful:
        b.mouth(flame, power=power, bowl=bool(flame))
        if flame: u = k.u(0, 6); R = float(b.rad(H)); k.pour(b.out(.19), (u - 2.6, u + 1.9), H + .12, (.10, .42), .10, tongues=15, res=.09, metric=R, tint=A(WAX[1])); k.drips(b.out(.19), (u - 2.5, u + 1.8), H + .04, (.3, 2.1), int(R * 26), (.030, .075), R, tint=A(WAX[1])); k.drips(b.out(.03), (u - 2.3, u + 4.), H - .3, (.5, 2.9), int(R * 22), (.030, .08), R, tint=A(WAX[2]))
    return b


def cut_inside(k, before, b, up):
    """Takes away whatever was built since `before` that would stick into kiln b (up: undoes the present frame)."""
    for q, ps in k.groups.items():
        for p in ps[before.get(q, 0):]:
            P = (p.P - up[:3, 3]) @ up[:3, :3]; x, z = b.mid(P[:, 1]); ins = (np.hypot(P[:, 0] - x, P[:, 2] - z) < b.rad(P[:, 1]) - .06) & (P[:, 1] < b.H); p.F = p.F[~ins[p.F].all(1)]


def around(b, r, u): return (r * np.sin(u), 0, r * np.cos(u))


def candlering(k, y, r, n=12, drop=2.5, power=40.):
    """An iron hoop of candles hung on chains, wax grown down from it."""
    a = np.linspace(0, TAU, 33); k.tube(np.stack([np.cos(a) * r, np.full(33, y), np.sin(a) * r], 1), .03, 'iron', tint=IRON, n=33, caps=False)
    for i in range(3): t = TAU * i / 3; k.line((np.cos(t) * r, y, np.sin(t) * r), (0, y + drop, 0), .012, mat='iron', tint=IRON, n=2)
    for i in range(n):
        t = TAU * (i + .5) / n; p = (np.cos(t) * r, y + .02, np.sin(t) * r); k.lathe([(0, 0), (.05, 0), (.085, .03), (.08, .035), (0, .02)], 'iron') if False else None
        k._stick(p, k.u(.028, .04), k.u(.10, .24), A(k.pick(WAX)), True, 1.); L = k.u(.10, .38); k.tube([(p[0], y - .0, p[2]), (p[0], y - L * .6, p[2]), (p[0], y - L, p[2])], (.045, .02, .024), 'wax', 6, tint=k.pick(WAX), tips=True)
    k.lamp((0, y + .25, 0), FIRE, power, size=.5)


def stove(k, p, yaw=0.):
    """A small iron stove with its mouth open and its pipe going up into the brick."""
    with k.at(p, yaw):
        k.lathe([(.0, .16), (.30, .16), (.36, .30), (.36, .78), (.28, .92), (.10, .98), (.09, 1.05)], 'iron', tint=(.36, .35, .36)); k.tube([(0, 1.0, 0), (0, 1.9, 0), (0, 2.5, -.25), (0, 2.9, -.8)], .08, 'iron', 9, tint=(.32, .31, .32))
        for i in range(4): a = TAU * (i + .5) / 4; k.tube([(np.cos(a) * .26, .2, np.sin(a) * .26), (np.cos(a) * .33, 0, np.sin(a) * .33)], .03, 'iron', tint=IRON, n=2)
        k.board((-.17, .48, .35), (.17, .48, .35), .26, .03, 'iron', up=(0, 0, 1), tint=(.05, .04, .04)); k.ball((0, .40, .36), (.13, .05, .03), 'wax', tint=(.5, .25, .08), emit=1.); k.flame((0, .40, .38), .16, 'fire'); k.lamp((0, .5, .62), (1, .45, .16), 45, 'fire', size=.12)
        for y in (.32, .74): a = np.linspace(0, TAU, 25); k.tube(np.stack([np.cos(a) * .37, np.full(25, y), np.sin(a) * .37], 1), .015, 'iron', tint=(.5, .4, .28), n=25, caps=False)
        k.lathe([(0, 0), (.11, .0), (.13, .06), (.10, .17), (.05, .20), (.055, .215), (0, .22)], 'metal', tint=(.45, .3, .18)) if False else None; k.box((-.36, 0, -.36), (.36, 1., .4))


def hanging(k, b, u, y, w, h, tint, edge=None):
    """A woven cloth on the wall, following its curve, on a rod."""
    r = float(b.rad(y)) - b.t; d = w / r / 2; f = lambda U, Y: b.shell(U, Y, -b.t - .10 - .02 * np.sin(U * r * 9 + Y))
    k.wall(f, (u - d, u + d), (y - h, y), .12, mat='quilt', metric=r, inside=True, tint=np.clip(A(tint) * 1.9, 0, .95), skin=True)
    if edge is not None: [k.wall(lambda U, Y: b.shell(U, Y, -b.t - .115 - .02 * np.sin(U * r * 9 + Y)), (u - d, u + d), (y - h * q - .10, y - h * q), .12, mat='linen', metric=r, inside=True, tint=np.clip(A(edge) * 1.1, 0, .95), skin=True) for q in (.08, .5, .86)]
    U = np.linspace(u - d * 1.12, u + d * 1.12, 7); k.tube(b.shell(U, np.full(7, y + .02), -b.t - .11), .022, 'iron', tint=IRON, n=7)


def limewash(k, b, h, tint):
    """The lower wall brushed with coloured lime, as high as an arm reached, rubbed back to the brick in places."""
    R = float(b.rad(1.)) - b.t; sd = k.seed(); n = lambda P, f: noise3(P, sd, f)
    def f(u, y):
        u, y = np.broadcast_arrays(np.asarray(u, float), np.asarray(y, float)); P = np.stack([np.sin(u) * R, y, np.cos(u) * R], -1).reshape(-1, 3)
        up = h + (.16 * n(P * [1, 0, 1], .8) + .07 * n(P * [1, 0, 1], .17)).reshape(u.shape); worn = n(P + 7., .55).reshape(u.shape) > .62
        return b.shell(u, y, np.where((y > up) | worn, -b.t + .035, -b.t - .022), .4)
    tone = lambda P, u, y: np.clip(A(tint) * 1.95 * (.92 + .10 * n(P, .35) - .30 * (1 - S(0, .35, y)) - .16 * S(h * .6, h, y) * (n(P, .2) > 0))[:, None], 0, 1)
    k.wall(f, (-np.pi, np.pi), (0, h + .3), .13, b.holes, 'stone', b.R, inside=True, tone=tone)


def ledge(k, b, u, y, w, what):
    """A short board on the wall with things on it."""
    r = float(b.rad(y)) - b.t; q = b.shell(np.array([u]), np.array([y]), -b.t - .13)[0]; yaw = np.degrees(u) + 180
    with k.at(q, yaw):
        k.board((-w / 2, 0, 0), (w / 2, 0, 0), .24, .04, 'oldwood', tint=OAK)
        for x in np.arange(-w / 2 + .12, w / 2 - .06, .17):
            if what == 'candles': k._stick((x, .02, k.u(-.05, .05)), k.u(.022, .036), k.u(.07, .26), A(k.pick(WAX)), k.r.random() < .7, 1.)
            elif what == 'pots': props.jar(k, (x, .02, 0), k.u(.045, .07), k.u(.10, .18), k.pick([hexc('8a5a34'), hexc('5c6a68'), hexc('9a7a44')]), 'wood')
            else: k.box((x - .05, .02, -.08), (x + .03, .02 + k.u(.14, .2), .08)) if False else k.board((x, .02, 0), (x, .02 + k.u(.15, .21), 0), .17, .055, 'linen', up=(0, 0, 1), tint=k.pick([hexc('7a3a2a'), hexc('4c5a52'), hexc('8a7040')]))
        if what == 'candles': k.lamp((0, .3, .1), FIRE, 14., size=.2)


def family(k, b, who):
    """What tells one home from the next: whose it is, by what is on the walls and the floor."""
    kind = (0, 1, 2, 1, 0, 2)[who]; sg = 1 if kind % 2 else -1; r = float(b.rad(1.)) - b.t; Y = .05
    def spot(u, off): q = around(b, r - off, u); return (q[0], Y, q[2])
    A1, B1 = sg * 1.75, -sg * 1.62                                         # over the bed, and between the crate and the stove
    cloth = [('8a3f2c', 'c09a58'), ('4c6076', 'c8b48a'), ('7c7038', '8a3f2c'), ('5a4a68', 'c09a58'), ('a05a30', '3c4a52'), ('4a6a58', 'c8b48a')][who]
    limewash(k, b, (1.30, 1.15, 1.40, 1.05, 1.35, 1.20)[who], hexc(('d9cfb8', '9fb0b4', 'd8b26a', 'c9c3b6', 'd9b8a0', 'a9b48c')[who]))
    hanging(k, b, A1, 2.15, 1.9, 1.05, hexc(cloth[0]), hexc(cloth[1])); ledge(k, b, sg * .82, 1.62, .9, ('candles', 'books', 'pots')[who % 3]); ledge(k, b, B1, 1.55, .8, ('pots', 'candles', 'books')[who % 3])
    if who == 0:                                                           # a wick-spinner's: sacks of cotton, skeins on pegs
        [k.sack(spot(sg * a, .45), .24, .5, (.50, .46, .38)) for a in (.62, .85)]; [k.coil((q[0], 1.35, q[2]), .10, 4, .02, (.52, .47, .36)) for q in (spot(B1 + d, .12) for d in (-.12, .12))]
    elif who == 1:                                                         # somebody who reads: a second wall of books, a chair by it
        q = around(b, r - .36, sg * .75); k.shelves((q[0], Y, q[2]), np.degrees(sg * .75) + 180, 1.0, 1.9, .28, 5, ('books', 'books', 'candles'), tint=OAK); q = spot(sg * .9, 1.15); k.stool(q, tint=OAK)
    elif who == 2:                                                         # children: a small bed beside the big one, a box of toys
        q = spot(sg * .72, .72); k.bed(q, np.degrees(sg * .72) + 90 * sg, .62, 1.2, tint=OAK, cover=hexc('a06a3a'), pillow=(.46, .43, .38)); [k.ball((q[0] * .55 + k.u(-.4, .4), Y + .07, q[2] * .55 + k.u(-.3, .3)), .07, 'wax', tint=k.pick(WAX)) for _ in range(4)]
    elif who == 3:                                                         # the fire went out last winter: blankets, wood stacked to the shoulder
        yard.logs(k, spot(sg * .75, .55), np.degrees(sg * .75), 1.1, (6, 6, 5, 5, 4)); hanging(k, b, B1, 2.3, 1.5, 1.6, hexc('6a4a34'), hexc('8a7a58')); k.rugged((.4 * sg, Y, -.6), 1.5, 1.1, 40, 'quilt', np.clip(hexc('6a5a7a') * 1.6, 0, .95))
    elif who == 4:                                                         # a beekeeper: skeps, honey pots
        for i, a in enumerate((.58, .86)): q = spot(sg * a, .5); k.crate(q, .55, .4, .5, np.degrees(sg * a), tint=OAK); k.lathe([(.24, 0), (.27, .12), (.24, .28), (.12, .40), (0, .43)], 'matting', 14, (.56, .46, .28), squash=lambda P, q=q: P + [q[0], Y + .42, q[2]])
    else:                                                                  # an old couple: barrel, bench by the door, washing on a line
        k.barrel(spot(sg * .55, .5), .30, .8, tint=OAK); q = spot(sg * .92, .45); k.bench(q, 1.0, np.degrees(sg * .92), 'oldwood', OAK); a_, b_ = b.shell(np.array([sg * .4]), np.array([2.35]), -b.t)[0], b.shell(np.array([-sg * 2.6]), np.array([2.35]), -b.t)[0]; yard.wash(k, a_, b_, [hexc('c8b890'), hexc('a8603c'), hexc('b8a478')], .12, .3, (.35, .6), (.4, .6))


def home(k, b, kind=0):
    """How a family lives in a kiln: a bed in the curve of the wall, a table, a stove, shelves, more candles than anyone needs."""
    r = float(b.rad(1.)) - b.t; k.flagfloor(r + .1, .05, tints=[(.32, .30, .30), (.36, .34, .33), (.29, .27, .28)], size=.55)
    c = np.clip([hexc('9a4a2a'), hexc('5c6a78'), hexc('8a7440')][kind % 3] * 1.6, 0, .95); sg = 1 if kind % 2 else -1
    p = around(b, r - 1.02, sg * 1.75); k.bed((p[0], .05, p[2]), np.degrees(sg * 1.75) + 90 * sg, tint=OAK, cover=c, pillow=(.46, .43, .38))
    with k.at((0, .05, 0)):
        q = around(b, r - .37, np.pi * .98); k.shelves(q, -3.6, 1.2, 1.9, .28, 4, ('jars', 'books', 'candles', 'pots'), tint=OAK)
        t = around(b, r * .30, -sg * 1.0); k.table(t, 1.05, h=.74, tint=OAK, round_=True); [k.stool((t[0] + np.cos(a) * .85, 0, t[2] + np.sin(a) * .85), tint=OAK) for a in (2.4 + kind, 4.6 + kind)]
        k.candles((t[0], .74, t[2]), 5, .14, (.08, .3), (.02, .035), lit=1, light=30.); props.jar(k, (t[0] + .3, .74, t[2] - .1), .06, .13, hexc('b5894a'), 'wood'); props.openbook(k, (t[0] - .25, .745, t[2] + .15), 30)
        s_ = around(b, r - .55, -sg * 2.1); stove(k, s_, np.degrees(-sg * 2.1) + 180); k.rugged((0, 0, .5), 1.7, 1.2, 10, 'quilt', c * .9)
        q = around(b, r - .4, -sg * 1.15); k.crate(q, .7, .5, .45, np.degrees(-sg * 1.15) + 90, tint=OAK); k.candles((q[0], .53, q[2]), 7, .22, (.08, .36), (.025, .05), lit=.9, light=22.)
        for i in range(5): u = sg * (2.35 + i * .16); m = around(b, float(b.rad(1.9)) - b.t - .03, u); k.tube([(m[0] * .985, 1.75, m[2] * .985), (m[0] * .97, 1.72, m[2] * .97)], .014, 'iron', n=2, tint=IRON)
        props.herbs(k, around(b, r - .16, sg * 2.6)[:1] + (1.75,) + around(b, r - .16, sg * 2.6)[2:], .4, 0) if kind != 1 else None
    y = min(b.H * .42, 4.2); candlering(k, y, .55, 8, float(b.H) * .28, 90.)


PARTS = {}


def part(f): PARTS[f.__name__] = f; return f


@part
def home_a(k): b = Kiln(k, A(SQUAT) * [.86, 1.05], (.35, -.2)); dress(k, b, 'home_a', [(1.15, 1.1, dict(lamp=10.)), (-1.25, 1.2), (2.7, 1.3, dict(w=.5, h=.8)), (.2, 4.3, dict(w=.5, kind='disc'))], (1.25, 2.3), hoops=(1.0,), flame=1.2); home(k, b, 0); family(k, b, 0)
@part
def home_b(k): b = Kiln(k, TALL, (-2.3, -.7), power=1.25); dress(k, b, 'home_b', [(.95, 1.3, dict(lamp=9.)), (-1.1, 1.4, dict(w=.5)), (.1, 4.4, dict(w=.55, h=1.1, lamp=8.)), (2.3, 6.2, dict(w=.5, kind='disc'))], (1.2, 2.3), (3.9, 7.2, 10.4), (2.9, 8.8), 1.25, 3, 1); home(k, b, 1); family(k, b, 1)
@part
def home_c(k): b = Kiln(k, A(TALL) * [.95, 1.08], (1.2, -3.0), power=1.2); dress(k, b, 'home_c', [(1.0, 1.4), (-1.0, 1.3, dict(lamp=9.)), (.0, 4.8, dict(w=.55, h=1.1, lamp=8.)), (3.0, 7.5, dict(w=.5, kind='disc'))], (1.2, 2.3), (4.2, 7.9, 11.4), (3.1, 9.6), 1.3, 4, 1); home(k, b, 2); family(k, b, 2)
@part
def home_d(k): b = Kiln(k, MID, (.5, .3)); dress(k, b, 'home_d', [(1.05, 1.2), (-1.1, 1.2, dict(lamp=9.)), (.25, 4.6, dict(w=.5, h=.9))], (1.25, 2.4), hoops=(2.7,), flame=0, runs=2); home(k, b, 1); family(k, b, 3)        # its fire died last winter; they still live there
@part
def home_e(k): b = Kiln(k, A(MID) * [1.02, .92], (-.4, .5)); dress(k, b, 'home_e', [(1.1, 1.2, dict(lamp=9.)), (-1.05, 1.2), (-.3, 4.2, dict(w=.5, kind='disc'))], (1.25, 2.4), hoops=(1.1, 6.3), flame=1.4); home(k, b, 0); family(k, b, 4)
@part
def home_f(k): b = Kiln(k, A(SQUAT) * [.92, .92], (-.4, 0)); dress(k, b, 'home_f', [(1.0, 1.15), (-1.0, 1.15, dict(lamp=9.)), (2.2, 1.2, dict(w=.5))], (1.25, 2.3), hoops=(1.0,), flame=1.1, runs=4); home(k, b, 2); family(k, b, 5)


# ---- the houses with a trade

def tables(k, spots, w=1.1, seats=3, cups=True):
    for x, z, a in spots:
        k.table((x, 0, z), w, h=.75, tint=OAK, round_=True)
        for i in range(seats): t = np.radians(a) + TAU * i / seats; k.stool((x + np.sin(t) * (w * .5 + .34), 0, z + np.cos(t) * (w * .5 + .34)), tint=OAK)
        k.candles((x, .75, z), int(k.r.integers(3, 6)), .12, (.06, .3), (.02, .035), lit=1, light=16.)
        if cups:
            for i in range(seats): t = np.radians(a) + TAU * i / seats; mug(k, (x + np.sin(t) * w * .32, .75, z + np.cos(t) * w * .32))


def mug(k, p, tint=None):
    with k.at(p, k.u(0, 360)): k.lathe([(0, 0), (.042, 0), (.048, .05), (.044, .11), (.038, .11), (.036, .06), (0, .05)], 'glaze', tint=k.pick([hexc('4a3a30'), hexc('a86a24'), hexc('2f2c30')]) if tint is None else tint); k.tube([(.045, .09, 0), (.078, .075, 0), (.075, .04, 0), (.046, .03, 0)], .007, 'glaze', tint=hexc('4a3a30'))


@part
def second_shift(k):
    """The tavern: two necks on one belly, the long bar round the back, stew that has been on for ninety years."""
    b = Kiln(k, WIDE, (-.8, .3)); dress(k, b, 'second_shift', [(.75, 1.15, dict(w=.8, h=1.3, lamp=14.)), (-.75, 1.15, dict(w=.8, h=1.3, lamp=14.)), (1.6, 1.3), (-1.6, 1.3), (.45, 4.3, dict(w=.6, kind='disc')), (-.45, 4.3, dict(w=.6, kind='disc')), (0, 5.0, dict(w=.7, kind='disc'))], (1.6, 2.7), (3.5, 6.2, 8.1), (1.0,), 1.7, 4, 6)
    # the second neck, grown out of the shoulder
    c = (2.15, 1.35); y0 = 4.9; was = {q: len(v) for q, v in k.groups.items()}
    with k.at((c[0], y0 - .4, -c[1] * .4), 0, 0, -9):
        n = Kiln(k, [(2.5, 0), (2.05, 1.0), (1.35, 2.2), (.92, 3.4), (.84, 4.4), (.96, 5.0)], (.3, 0), wob=.03); k.wall(n.fo, (-np.pi, np.pi), (0, 5.0), .3, (), 'clinker', 2.2, tint=(.48, .46, .47), uv=lambda u, y: np.stack([u * 3 * 1.5 / TAU, y], -1)); n.band(2.5); n.band(3.9); n.iron(3.2); n.mouth(1.1, power=40.); n.runs(3.4, (.4, 2.0), 3, .1); k.pour(n.out(.2), (-1, 3.5), 5.1, (.15, 1.3), .10, tongues=8, res=.11, tint=A(WAX[1]))
    cut_inside(k, was, b, k.M); r = 4.9; k.flagfloor(r + .1, .05, tints=[(.32, .30, .30), (.38, .34, .32), (.29, .27, .28)], size=.6)
    with k.at((0, .05, 0)):
        # the bar: a curve of counters
        for i, a in enumerate((-32, 0, 32)): t = np.radians(180 + a); k.counter((np.sin(t) * 2.95, 0, np.cos(t) * 2.95), 1.66, .5, 1.04, a, 'wood', OAK, front='oldwood')
        for a in (-40, -12, 15, 38): t = np.radians(180 + a); mug(k, (np.sin(t) * 2.8, 1.045, np.cos(t) * 2.8))
        for a in (-26, 28): t = np.radians(180 + a); k.candles((np.sin(t) * 3.05, 1.045, np.cos(t) * 3.05), 5, .13, (.08, .34), (.02, .04), lit=1, light=22.)
        for a, h in ((154, 2.1), (180, 2.3), (206, 2.1)): t = np.radians(a); k.shelves((np.sin(t) * 4.45, 0, np.cos(t) * 4.45), a + 180, 1.7, h, .3, 5, ('bottles', 'jars', 'pots', 'bottles'), tint=OAK)
        for a, y in ((126, 0), (131, 0), (128.5, .62)): t = np.radians(a); k.barrel((np.sin(t) * 4.2, y, np.cos(t) * 4.2), .33, .8, tint=OAK)
        tables(k, [(-2.6, .5, 20), (2.7, .3, 70), (-1.9, 2.9, 40), (2.2, 2.9, 10)], 1.15, 4)
        for a in (-20, 0, 21): t = np.radians(180 + a); k.stool((np.sin(t) * 2.35, 0, np.cos(t) * 2.35), .7, .17, tint=OAK)
        with k.at((-4.1, 0, -.6), 95): stewpot(k)
        for sg in (-1, 1): k.bench((sg * 3.95, 0, 1.9), 1.5, -sg * 65, tint=OAK)
        k.rugged((0, 0, 2.6), 1.5, 1.9, 0, 'quilt', hexc('9a5a2a'))
    candlering(k, 3.6, 1.35, 18, 3.4, 220.); candlering(k, 4.9, .7, 9, 2.6, 60.)
    p, yw = b.frame(-.55, 3.35, .1); k.house_sign = None
    with k.at(p, yw): bracket(k, 'The Second Shift', 2.5)
    with k.at((0, 0, 0)):
        for x, z in ((-4.4, 6.1), (3.9, 6.6)): k.table((x, 0, z), .95, h=.74, tint=OAK, round_=True); [k.stool((x + np.cos(a) * .8, 0, z + np.sin(a) * .8), tint=OAK) for a in (.5, 2.6, 4.4)]; k.candles((x, .74, z), 4, .11, (.06, .25), (.02, .035), lit=1, light=12.)
        k.barrel((-6.2, 0, 3.2), .36, .9, tint=OAK); k.barrel((-6.7, 0, 2.4), .33, .85, tint=OAK); k.crate((6.1, 0, 3.4), .8, .6, .55, 60, tint=OAK)


def stewpot(k):
    """Hung over a brick hearth on its own hook."""
    a = np.linspace(0, TAU, 15)[:-1]; k.bricks(np.stack([np.cos(a) * .55, np.full(14, .12), np.sin(a) * .55], 1), np.stack([-np.sin(a), 0 * a, np.cos(a)], 1), (0, 1, 0), np.stack([np.cos(a), 0 * a, np.sin(a)], 1), (.25, .26, .2), 'clinker', BRICKS, .02)
    k.ball((0, .1, 0), (.42, .12, .42), 'wax', tint=(.5, .2, .06), lump=.2, emit=.9); [k.flame((np.cos(t) * .2, .15, np.sin(t) * .2), .3, 'fire') for t in (0, 2, 4)]; k.lamp((0, .45, .6), (1, .45, .16), 60, 'fire', size=.2)
    k.lathe([(0, .5), (.24, .5), (.38, .62), (.40, .82), (.34, .96), (.38, 1.0), (.33, 1.0), (.30, .94), (0, .93)], 'iron', tint=(.34, .33, .34)); k.lathe([(.31, .945), (0, .955)], 'leather', tint=(.45, .3, .14), flip=False)
    for i in range(3): t = TAU * i / 3; k.tube([(np.cos(t) * .85, 0, np.sin(t) * .85), (0, 2.1, 0)], .03, 'iron', tint=IRON, n=2)
    k.line((0, 2.05, 0), (0, 1.3, 0), .012, mat='iron', n=2, tint=IRON); k.tube([(-.36, 1.0, 0), (-.2, 1.26, 0), (.2, 1.26, 0), (.36, 1.0, 0)], .014, 'iron', tint=IRON); k.tube([(.1, .9, .1), (.3, 1.35, .22)], .018, 'wood', tint=OAK, n=2); k.box((-.6, 0, -.6), (.6, 1, .6))


def bracket(k, name, w=2.05):
    """An iron arm and the worn slab that hangs under it, read from the street on both sides."""
    k.tube([(0, .0, 0), (0, .12, .8), (0, .02, w + .35)], .035, 'iron', tint=IRON); k.tube([(0, -.6, 0), (0, -.2, .55), (0, .09, .95)], .025, 'iron', tint=IRON); k.tube([(0, .5, 0), (0, .06, w * .9)], .012, 'iron', tint=IRON, n=2)
    k.sign((0, -.56, w * .5 + .28), 90, w, .68, name, .28); k.candles((0, .07, w * .55), 4, .09, (.06, .2), (.02, .035), lit=1)


@part
def kiln_tongs(k):
    """Petra's: fat, squat, never cold. A great fire-mouth, an anvil, black plate and amber glaze."""
    b = Kiln(k, FAT, (.6, -.2)); dress(k, b, 'kiln_tongs', [(.85, 1.15, dict(w=.8, h=1.2, lamp=14.)), (-.85, 1.15, dict(w=.8, h=1.2, lamp=14.)), (2.2, 1.4), (-2.2, 1.4), (0, 4.6, dict(w=.8, kind='disc'))], (1.6, 2.6), (3.2, 5.6, 7.7), (1.1, 4.4), 2.0, 2, 9, power=90.)
    k.flagfloor(4.7, .05, tints=[(.28, .26, .26), (.33, .30, .29), (.25, .23, .24)], size=.62)
    with k.at((0, .05, 0)):
        with k.at((0, 0, -3.35)):          # the fire-mouth
            f = arch(0, 1.5, 1.35, .35); front = lambda u, y: np.stack([u, y, np.full_like(np.asarray(u, float), .0)], -1); k.wall(front, (-1.6, 1.6), (0, 2.5), .3, [f], 'clinker', 1., tint=(.46, .42, .42)); k.axis = A([k.w((0, 0, -5))[0], 0, k.w((0, 0, -5))[2]]); k.voussoirs(f, front, 1., .26, .14, tints=BRICKS + [AMBER]); k.axis = np.zeros(3)
            k.lathe([(1.0, .2), (.95, 1.0), (.6, 1.7), (0, 1.9)], 'clinker', tint=(.2, .12, .10), flip=True) if False else None
            k.board((-.9, .30, -.35), (.9, .30, -.35), .9, .12, 'stone', tint=(.2, .15, .14)); k.board((-.95, .9, -.85), (.95, .9, -.85), 1.4, .1, 'clinker', up=(0, 0, 1), tint=(.24, .14, .11))
            for i in range(26): k.ball((k.u(-.6, .6), .40 + k.u(0, .08), k.u(-.65, -.1)), k.u(.05, .11), 'stone', 1, (.5, k.u(.12, .28), .05), lump=.2, emit=k.u(.3, 1.))
            for x in (-.35, -.1, .2, .42): k.flame((x, .45, -.4), k.u(.35, .65), 'fire')
            k.lamp((0, .9, .5), (1, .42, .13), 260, 'fire', size=.35); k.box((-1.6, 0, -1), (1.6, 2.5, .05)); k.board((-1.75, 2.52, .05), (1.75, 2.52, .05), .4, .14, 'stone', tint=(.3, .28, .28)); k.candles((-1.1, 2.6, .05), 6, .2, (.08, .35), (.03, .05)); k.candles((1.15, 2.6, .05), 5, .2, (.08, .3), (.03, .05))
        k.post((-.3, 0, -1.3), (-.3, .5, -1.3), .3, 'bark', taper=.95)
        with k.at((-.3, .5, -1.3), 8): k.lathe([(.0, 0), (.16, 0), (.14, .06), (.08, .12), (.09, .18)], 'iron', tint=(.42, .42, .44)); k.board((-.34, .24, 0), (.28, .24, 0), .17, .14, 'iron', tint=(.5, .5, .53), wear=.6); k.tube([(.26, .26, 0), (.42, .275, 0), (.56, .30, 0)], (.075, .05, .012), 'iron', tint=(.5, .5, .53)); k.tube([(-.1, .33, .0), (.18, .36, .25)], .018, 'wood', tint=OAK, n=2); k.board((-.18, .35, -.04), (-.08, .35, .03), .08, .08, 'iron', tint=(.4, .4, .42))
        k.barrel((-1.4, 0, -1.9), .30, .62, tint=OAK, lid=False); k.disk(.24, .52, 'glaze', (.10, .12, .14), skin=True) if False else None
        k.counter((2.1, 0, 1.0), 2.3, .6, 1.0, -68, 'wood', OAK, front='iron')
        for i, u in enumerate((1.35, 1.75, -1.35, -1.8)):         # racks of plate and blades on the wall
            p = around(b, 4.72, u)
            with k.at(p, np.degrees(u) + 180): rack(k, i)
        k.shelves(around(b, 4.55, 2.55), np.degrees(2.55) + 180, 1.4, 2.0, .32, 4, ('pots', 'jars'), tint=OAK, tints=[AMBER, BURNT, hexc('26242a')])
        stand(k, (-2.4, 0, 1.7), 60); stand(k, (-3.2, 0, .6), 80); [k.crate((x, 0, z), .7, .5, .5, a, tint=OAK) for x, z, a in ((3.4, 0, -1.7, ), (-3.4, 0, -1.6)) for a in ()] if False else None
        k.crate((3.2, 0, -1.9), .8, .5, .55, 30, tint=OAK); k.sack((2.3, 0, -2.6)); k.sack((2.75, 0, -2.9))
    candlering(k, 3.5, 1.1, 14, 3.2, 200.)
    p, yw = b.frame(.52, 3.25, .1)
    with k.at(p, yw): bracket(k, 'Kiln & Tongs', 2.3)
    # the yard: a drying rack of glazed plates, stacked brick, clay
    with k.at((-5.4, 0, 4.4), 40):
        for x in (-1.1, 1.1): k.post((x, 0, 0), (x, 1.9, 0), .06, tint=OAK)
        for y in (.6, 1.2, 1.8): k.board((-1.25, y, 0), (1.25, y, 0), .3, .04, 'oldwood', tint=OAK)
        for y in (.63, 1.23):
            for x in np.arange(-.95, 1., .3): k.ball((x, y + .15, 0), (.12, .15, .03), 'glaze', 2, k.pick([hexc('2a272c'), AMBER, BURNT, hexc('2a272c')]))
        k.box((-1.2, 0, -.2), (1.2, 1.9, .2))
    stackbrick(k, (5.6, 0, 3.6), -50); stackbrick(k, (6.3, 0, 2.2), -65, 3)


def stackbrick(k, p, yaw, rows=5):
    with k.at(p, yaw):
        P = [(x * .27 + (y % 2) * .06 + k.u(-.02, .02), .06 + y * .115, z * .14) for y in range(rows) for x in range(6 - y // 2) for z in range(4)]; k.bricks(P, (1, 0, 0), (0, 1, 0), (0, 0, 1), (.25, .108, .125), 'clinker', BRICKS + [AMBER], .012); k.box((-.15, 0, -.1), (1.5, rows * .115, .5))


def rack(k, i):
    """What the wall of a smithy holds: on pegs over a board, facing the room."""
    k.board((-.75, 1.75, .04), (.75, 1.75, .04), .14, .05, 'oldwood', up=(0, 0, 1), tint=OAK); k.board((-.75, 1.1, .04), (.75, 1.1, .04), .14, .05, 'oldwood', up=(0, 0, 1), tint=OAK)
    for j, x in enumerate((-.52, -.17, .17, .52)):
        if (i + j) % 3 == 0: k.ball((x, 1.45, .12), (.17, .24, .05), 'glaze', 2, (.16, .15, .17), power=2.5); k.ball((x, 1.45, .17), (.05, .07, .02), 'glaze', 2, AMBER)
        elif (i + j) % 3 == 1: k.sweep([(x, .72, .11), (x, 1.3, .11), (x, 1.52, .11)], [[(-.035 * q, 0), (0, .008), (.035 * q, 0), (0, -.008)] for q in (.05, .8, 1.)], 'metal', (0, 0, 1), (.42, .43, .46)); k.board((x - .1, 1.53, .11), (x + .1, 1.53, .11), .03, .03, 'iron', tint=AMBER * .9); k.tube([(x, 1.53, .11), (x, 1.73, .11)], .016, 'leather', tint=(.3, .2, .14), n=2); k.ball((x, 1.75, .11), .028, 'glaze', 1, AMBER)
        else: k.tube([(x, .85, .11), (x, 1.72, .11)], .02, 'wood', tint=OAK, n=2); k.board((x - .13, 1.66, .11), (x + .13, 1.66, .11), .11, .10, 'iron', tint=(.4, .4, .42), wear=.6)


def stand(k, p, yaw):
    """Black fired plates on a wooden body, amber run down the seams."""
    with k.at(p, yaw):
        k.post((0, 0, 0), (0, 1.5, 0), .035, tint=OAK, solid=False); [k.board((-.25, .03, 0), (.25, .03, 0), .07, .05, 'wood', tint=OAK) if a == 0 else k.board((0, .03, -.25), (0, .03, .25), .07, .05, 'wood', tint=OAK) for a in (0, 1)]
        flat = lambda P: P * [1.12, 1, .74] + np.stack([0 * P[:, 0], 0 * P[:, 0], .035 * np.exp(-((P[:, 1] - 1.22) / .12) ** 2) * (P[:, 2] > 0) * np.exp(-(P[:, 0] / .09) ** 2)], 1) if P.ndim == 2 else np.stack([P[..., 0] * 1.12, P[..., 1], P[..., 2] * .74 + .04 * np.exp(-((P[..., 1] - 1.22) / .14) ** 2) * (P[..., 2] > 0) * np.exp(-(P[..., 0] / .08) ** 2)], -1)
        k.lathe([(.155, .98), (.165, 1.02), (.185, 1.12), (.205, 1.24), (.20, 1.34), (.165, 1.42), (.105, 1.47), (.095, 1.50)], 'iron', tint=(.20, .19, .21), squash=flat, wob=.01)
        for i, y in enumerate((.97, .89, .81, .73)): w = .165 + i * .016; k.lathe([(w - .012, y + .04), (w + .012, y - .02), (w + .016, y - .055), (w - .004, y - .05)], 'iron', tint=(.22, .21, .23) if i != 1 else A(BURNT) * .8, squash=lambda P: P * [1.1, 1, .8])
        for sg in (-1, 1):
            for j in range(3):
                with k.at((sg * (.215 + .02 * j), 1.40 - .062 * j, 0), 0, 0, -sg * (18 + 22 * j)): t = np.linspace(-1.25, 1.25, 9); g = np.linspace(-.055, .055, 3); k.sheet(np.stack([np.stack([sg * (.075 * np.cos(t) + .02) + 0 * t, np.full(9, q) + .02 * np.cos(t), .115 * np.sin(t)], -1) for q in g]), 'iron', tint=(.21, .20, .22) if j != 1 else A(BURNT) * .9, thick=.008)
        k.pour(lambda u, y: np.stack([.2 * np.sin(u) * 1.12, y, .2 * np.cos(u) * .74 + .05], -1), (-.5, .7), 1.36, (.05, .3), .012, 'glaze', tongues=4, res=.04, metric=.2, tint=AMBER, gloss=1.8); k.lathe([(.07, 1.52), (.085, 1.56), (.098, 1.64), (.092, 1.73), (.06, 1.80), (.02, 1.825), (.0, 1.83)], 'iron', tint=(.20, .19, .21), squash=lambda P: P * [.92, 1, 1.12])
        k.board((-.07, 1.665, .105), (.07, 1.665, .105), .016, .012, 'iron', up=(0, 0, 1), tint=(.03, .03, .03)); k.sweep([(0, 1.56, .10), (0, 1.66, .117), (0, 1.76, .10), (0, 1.84, .02), (0, 1.80, -.08)], [(-.008, 0), (0, .014), (.008, 0)], 'metal', (0, 0, 1), AMBER); k.box((-.25, 0, -.2), (.25, 1.8, .2))


@part
def chandlery(k):
    """Osk's: wax by the vat, candles by the hundred, the long dipping racks out in front."""
    b = Kiln(k, A(FAT) * [.86, 1.12], (-.5, -.6)); dress(k, b, 'chandlery', [(.8, 1.1, dict(w=.9, h=1.4, lamp=14.)), (-.8, 1.1, dict(w=.9, h=1.4, lamp=14.)), (1.9, 1.3), (0, 4.7, dict(w=.7, kind='disc')), (-2.1, 1.3)], (1.5, 2.55), (3.6, 6.3, 8.7), (1.05,), 1.6, 6, 2)
    r = 4.0; k.flagfloor(r + .05, .05, tints=[(.34, .32, .31), (.40, .36, .32), (.31, .29, .28)], size=.55)
    with k.at((0, .05, 0)):
        k.counter((0, 0, -1.3), 2.5, .6, 1.0, 0, 'wood', OAK); [k.candles((x, 1.0, -1.3), 7, .2, (.08, .42), (.02, .045), lit=.8, light=26.) for x in (-.8, .9)]
        for u in (2.55, np.pi, -2.55): k.shelves(around(b, r - .28, u), np.degrees(u) + 180, 1.7, 2.3, .34, 5, ('candles', 'candles', 'jars', 'candles'), tint=OAK)
        vat(k, (-2.5, 0, .2)); vat(k, (2.6, 0, .4), .5); diprack(k, (0, 0, 1.6), 1.3, 2.9, solid=False) if False else None
        for u in (1.3, -1.3): k.crate(around(b, r - .45, u), .8, .5, .5, np.degrees(u) + 90, tint=OAK, lid=False); p = around(b, r - .45, u); [k.tube([(p[0] + k.u(-.25, .25), .3, p[2] + k.u(-.2, .2)), (p[0] + k.u(-.3, .3), .72, p[2] + k.u(-.25, .25))], .03, 'wax', 7, tint=k.pick(WAX), n=2) for _ in range(9)]
    candlering(k, 3.3, 1.0, 14, 3.6, 190.); diprack(k, (0, 3.05, .9), 2.2, 1.)
    p, yw = b.frame(-.55, 3.3, .1)
    with k.at(p, yw): bracket(k, 'The Chandlery', 2.3)
    for x, z, a in ((-4.6, 4.4, 35), (4.7, 4.2, -38)): diprack(k, (x, 0, z), 2.6, 1.95, a, True)
    vat(k, (-3.0, 0, 6.6), .62, True)


def vat(k, p, r=.6, fire=False):
    with k.at(p, k.u(0, 360)):
        k.lathe([(0, .25), (r * .9, .25), (r, .4), (r, .95), (r * 1.08, 1.0), (r * 1.05, 1.04), (r * .92, 1.0), (r * .9, .9)], 'metal', tint=(.42, .28, .17)); k.lathe([(r * .92, .90), (r * .5, .92), (0, .91)], 'wax', tint=WAX[1], emit=.10, flip=False, wob=.02); k.pour(lambda u, y: np.stack([(r + .06) * np.sin(u), y, (r + .06) * np.cos(u)], -1), (0, 4.4), 1.04, (.08, .6), .05, tongues=8, res=.07, tint=WAX[1])
        a = np.linspace(0, TAU, 9)[:-1]; k.bricks(np.stack([np.cos(a) * r * .8, np.full(8, .12), np.sin(a) * r * .8], 1), np.stack([-np.sin(a), 0 * a, np.cos(a)], 1), (0, 1, 0), np.stack([np.cos(a), 0 * a, np.sin(a)], 1), (.24, .24, .2), 'clinker', BRICKS, .02); k.ball((0, .05, 0), (r * .5, .1, r * .5), 'wax', tint=(.5, .18, .05), emit=.8); k.tube([(r * .3, .8, 0), (r * .9, 1.5, .1)], .02, 'wood', tint=OAK, n=2); k.box((-r, 0, -r), (r, 1, r))
        if fire: k.lamp((0, .25, r + .25), FIRE, 25, 'fire', size=.15); k.flame((r * .5, .05, r * .7), .3, 'fire')


def diprack(k, p, w=2.4, h=1.9, yaw=0., legs=False):
    """Candles hung by their wicks to set, row on row."""
    with k.at(p, yaw):
        if legs:
            for x in (-w / 2, w / 2):
                for z in (-.45, .45): k.post((x, 0, z), (x, h, z * .3), .045, tint=OAK)
                k.box((x - .1, 0, -.45), (x + .1, h, .45))
        for z, y in ((-.2, h - .1), (.2, h - .1), (0, h)):
            k.tube([(-w / 2 - .1, y, z), (w / 2 + .1, y, z)], .025, 'oldwood', tint=OAK, n=2); x = -w / 2 + .1
            while x < w / 2 - .06: L = k.u(.28, .5); rr = k.u(.018, .036); k.tube([(x, y, z), (x, y - .1, z)], .004, 'linen', n=2, tint=(.4, .36, .3)); k.tube([(x, y - .1, z), (x, y - .1 - L, z)], (rr * .7, rr), 'wax', 7, tint=k.pick(WAX), n=2); x += k.u(.075, .12)


@part
def wakehouse(k):
    """The watch: one tall neck with a lookout slit all round it, one short, a board of who is awake."""
    b = Kiln(k, A(MID) * [1.22, 1.16], (.3, .9)); dress(k, b, 'wakehouse', [(.85, 1.3, dict(lamp=12.)), (-.85, 1.3, dict(lamp=12.)), (2.1, 1.5, dict(w=.5)), (-2.1, 1.5, dict(w=.5)), (.0, 4.9, dict(w=.6, h=1.2, lamp=10.))], (1.5, 2.6), (3.6, 6.4, 8.7), (1.05, 9.9), 1.8, 3, 5)
    was = {q: len(v) for q, v in k.groups.items()}
    with k.at((-2.3, 3.2, -1.4), 0, -6, 14):
        n = Kiln(k, [(2.4, 0), (1.9, 1.2), (1.1, 2.7), (.82, 3.9), (.95, 4.5)], (-.3, -.2), wob=.03); k.wall(n.fo, (-np.pi, np.pi), (0, 4.5), .3, (), 'clinker', 2.2, tint=(.46, .44, .45), uv=lambda u, y: np.stack([u * 3 * 1.5 / TAU, y], -1)); n.band(2.0); n.band(3.4); n.mouth(0, bowl=False); n.runs(2.8, (.4, 1.5), 3, .1)          # this one is cold: it only lets the smoke out
    cut_inside(k, was, b, k.M); r = 4.05; k.flagfloor(r + .05, .05, tints=[(.32, .30, .30), (.36, .33, .32), (.28, .27, .27)], size=.6)
    with k.at((0, .05, 0)):
        k.table((0, 0, -.6), 2.3, 1.0, .78, 0, tint=OAK); [k.stool((x, 0, z), tint=OAK) for x, z in ((-1.5, -.7), (1.5, -.5), (-.5, .35), (.6, .4))]; k.candles((.75, .78, -.7), 6, .16, (.08, .36), (.022, .04), lit=1, light=34.); props.openbook(k, (-.1, .79, -.5), 8, 1.4); [mug(k, (x, .78, z)) for x, z in ((-.8, -.4), (.3, -.95))]
        g, q = np.meshgrid(np.linspace(-.5, .5, 7), np.linspace(-.33, .33, 6)); k.sheet(np.stack([g - .55, .79 + .006 * np.sin(g * 9), q - .7], -1), 'parchment', tint=(.46, .41, .32), thick=.004)
        with k.at(around(b, r - .12, np.pi), 0): board_of_watch(k)
        for sg in (-1, 1): p = around(b, r - .95, sg * 2.25); k.bed((p[0], 0, p[2]), np.degrees(sg * 2.25) + 90 * sg, tint=OAK, cover=hexc('4a4a52'), pillow=(.42, .4, .36))
        for i, u in enumerate((1.5, -1.5)): p = around(b, r - .08, u); [None for _ in ()]; k.at; polearms(k, p, np.degrees(u) + 180)
        drum(k, around(b, r - .8, .75)); stove(k, around(b, r - .6, -.8), np.degrees(-.8) + 180)
    candlering(k, 3.7, 1.0, 12, 3.4, 170.); p, yw = b.frame(.62, 3.3, .1)
    with k.at(p, yw): bracket(k, 'The Wakehouse', 2.4)
    drum(k, (3.4, 0, 6.2), 1.25)


def board_of_watch(k):
    """Rows of pegs, a candle stub for each soul awake."""
    for i in range(6): k.board((-1.15 + i * .46, .9, .05), (-1.15 + i * .46, 2.5, .05), .44, .05, 'oldwood', up=(0, 0, 1), tint=A(OAK) * k.u(.85, 1.1))
    for y in (1.15, 1.6, 2.05):
        k.board((-1.3, y, .13), (1.3, y, .13), .16, .03, 'wood', tint=OAK)
        for x in np.arange(-1.15, 1.2, .26):
            if k.u(0, 1) < .8: k._stick((x, y + .015, .13), .025, k.u(.05, .22), A(k.pick(WAX)), k.u(0, 1) < .7, 1.)
    k.lamp((0, 1.7, .5), FIRE, 60, size=.4)


def polearms(k, p, yaw):
    with k.at(p, yaw):
        for y in (.5, 1.4): k.board((-.7, y, .1), (.7, y, .1), .08, .06, 'wood', tint=OAK)
        for i, x in enumerate((-.5, -.17, .17, .5)):
            k.tube([(x, 0, .2), (x, 2.0, .14)], .018, 'wood', tint=OAK, n=2); k.lathe([(.02, 0), (.03, .02), (.02, .1)], 'iron') if False else None
            with k.at((x, 2.0, .14)): k.sweep([(0, 0, 0), (0, .12, 0), (0, .36, 0)], [[(-.05 * q, 0), (0, .01), (.05 * q, 0), (0, -.01)] for q in (.4, 1., .05)], 'metal', (0, 0, 1), (.42, .42, .45))


def drum(k, p, s=1.):
    with k.at(p, k.u(0, 360), scale=s):
        k.barrel((0, .15, 0), .36, .55, tint=hexc('6e3a1e'), lid=False); k.lathe([(0, .70), (.30, .70), (.335, .68), (.34, .62)], 'leather', tint=(.46, .38, .26)); k.line((.2, .72, .1), (-.15, .74, -.12), .014, mat='wood', n=2, tint=OAK)
        for i in range(8): a, b_ = TAU * i / 8, TAU * (i + .5) / 8; k.line((np.cos(a) * .37, .66, np.sin(a) * .37), (np.cos(b_) * .37, .2, np.sin(b_) * .37), .008, n=2)
        k.box((-.36, 0, -.36), (.36, .7, .36))


@part
def chapel(k):
    """The Chapel of Names: a bell of brick, dark outside; inside, a flame for everyone the dark took."""
    b = Kiln(k, BELL, (.5, -.7), power=2.); dress(k, b, 'chapel', [(.9, 1.6, dict(w=.5, h=2.3, sill=False)), (-.9, 1.6, dict(w=.5, h=2.3, sill=False)), (1.8, 1.6, dict(w=.5, h=2.3, sill=False)), (-1.8, 1.6, dict(w=.5, h=2.3, sill=False)), (0, 4.6, dict(w=1.5, kind='disc', lamp=20.)), (.7, 8.6, dict(w=.5, kind='disc')), (-.7, 8.6, dict(w=.5, kind='disc'))], (1.7, 3.0), (4.1, 7.3, 11.0, 13.6), (12.2,), 1.8, 6, 4, power=80., ledge=False)
    r = 3.9; k.flagfloor(r + .05, .05, tints=[(.36, .34, .34), (.42, .38, .35), (.30, .29, .30)], size=.5)
    with k.at((0, .05, 0)):
        n = 0                              # shelves of names round the wall, tier on tier
        for y in (.55, 1.15, 1.8, 2.5, 3.25, 4.05):
            for u in np.arange(.62, TAU - .5, .235):
                uu = (u + np.pi) % TAU - np.pi
                if y > 1.2 and any(abs(uu - w) < .22 for w in (.9, -.9, 1.8, -1.8)) and y < 4.: continue
                p = k.r.uniform(-.02, .02); rr = float(b.rad(y)) - b.t - .06; q = b.shell(np.array([uu]), np.array([y]), -b.t - .10, .4)[0]
                with k.at((q[0], y - .05, q[2]), np.degrees(uu) + 180):
                    k.board((-.42, 0, 0), (.42, 0, 0), .24, .06, 'stone', tint=(.36, .34, .33)); 
                    for x in (-.28, -.05, .2): 
                        if k.u(0, 1) < .86: k._stick((x + k.u(-.05, .05), .03, k.u(-.03, .05)), k.u(.022, .036), k.u(.05, .26), A(k.pick(WAX)), k.u(0, 1) < .8, .9); n += 1
                    if k.u(0, 1) < .4: k.tube([(.1, .02, .12), (.1, -.12, .135), (.1, -.25, .13)], (.03, .016, .02), 'wax', 6, tint=k.pick(WAX), tips=True)
        for y, u0 in ((.9, 0), (2.2, .5), (3.6, 0)):
            for i in range(5): u = u0 + 1. + i * .9; k.lamp((np.sin(u) * 3.1, y, np.cos(u) * 3.1), FIRE, 34, size=.4)
        # the altar: a drum of brick with the one empty holder
        k.lathe([(1.15, 0), (1.15, .16), (.85, .18), (.85, .3)], 'stone', tint=(.34, .32, .32)); k.course(lambda u, y: np.stack([.72 * np.sin(u), y, .72 * np.cos(u)], -1), .42, 1., .2, .2, .25, 0, tint=BRICKS); k.course(lambda u, y: np.stack([.72 * np.sin(u), y, .72 * np.cos(u)], -1), .63, 1., .2, .2, .25, 0, tint=BRICKS); k.lathe([(0, .74), (.9, .74), (.93, .80), (.88, .88), (0, .88)], 'stone', tint=(.40, .38, .37)); k.box((-.8, 0, -.8), (.8, .9, .8))
        for i in range(11): a = TAU * i / 12; k._stick((np.sin(a + .26) * .66, .88, np.cos(a + .26) * .66), .035, k.u(.12, .34), A(WAX[0]), True, 1.2)
        k.lathe([(0, 0), (.09, 0), (.1, .03), (.03, .06), (.03, .14), (.10, .18), (.09, .20), (0, .17)], 'metal', tint=(.5, .36, .18)) if False else None
        with k.at((0, .88, 0)): k.lathe([(0, 0), (.12, 0), (.13, .03), (.03, .07), (.03, .26), (.12, .31), (.11, .33), (0, .29)], 'metal', tint=(.5, .37, .2)); k.lamp((0, .7, 0), FIRE, 40, size=.3)
        for sg in (-1, 1):
            for z in (2.2, 2.95): k.bench((sg * 1.55, 0, z), 1.15, 0, tint=OAK)
    candlering(k, 6.4, 1.2, 16, 5.0, 160.); candlering(k, 9.2, .8, 10, 3.4, 90.); print('names', n)


@part
def bricked_a(k):
    """Cracked open from lip to shoulder, the door walled up in a hurry with brick that doesn't match."""
    b = Kiln(k, A(MID) * [1.0, .98], (.9, .6)); g = np.random.default_rng(5); H = b.H
    crack = lambda u: 8.9 - 4.7 * np.exp(-((u - .9) / .55) ** 2) - 1.9 * np.exp(-((u + .5) / .8) ** 2) + .32 * smooth1(u * 6, 3) + .18 * np.sign(np.sin(u * 23)) * np.abs(np.sin(u * 23)) ** .3
    at = lambda f: (lambda u, v: f(u, v * crack(u) / 9.)); d = arch(0, 1.25, 2.4); d.u = 0; w = b.window(-1.1, 1.2); w2 = b.window(1.2, 1.2)
    tn = lambda P, u, y: np.clip(A([.42, .41, .43]) * (.80 + .24 * noise3(P, 4, .5) - .35 * S(.55, 1., y / 9))[:, None], 0, 1)
    for a, c in ((0, 3.4), (3.4, 9.)): m = 1.5 * round(TAU * float(b.rad(a + .5)) / 1.5) / TAU; k.wall(at(b.fo), (-np.pi, np.pi), (a, c), .26, (), 'clinker', b.R, tone=tn, uv=lambda u, y, m=m: np.stack([u * m, y * crack(u) / 9], -1), solid=None)
    k.wall(at(b.fi), (-np.pi, np.pi), (0, 9.), .3, (), 'clinker', b.R, inside=True, tint=(.12, .11, .12)); k.wall(b.fo, (-np.pi, np.pi), (0, 4.), .8, (), metric=b.R, skin=False, solid=.8)
    u = np.linspace(-np.pi, np.pi, 91); o, i = b.fo(u, crack(u)), b.fi(u, crack(u)); k.add(np.stack([o, i], 1).reshape(-1, 3), quads(91, 2), np.stack(np.broadcast_arrays(A([[0, .4]]), u[:, None] * 3), -1).reshape(-1, 2), 'clinker', (.3, .28, .29), flip=False)
    lip = u[::2] + .02; p = (b.fo(lip, crack(lip)) + b.fi(lip, crack(lip))) / 2; X = np.stack([np.cos(lip), 0 * lip, -np.sin(lip)], 1); k.bricks(p + g.normal(0, .05, p.shape) + [0, .03, 0], X, (0, 1, 0), np.stack([np.sin(lip), 0 * lip, np.cos(lip)], 1), np.stack([g.uniform(.16, .3, len(lip)), g.uniform(.08, .2, len(lip)), g.uniform(.2, .44, len(lip))], 1), 'clinker', BRICKS, .03)
    b.foot(skip=lambda v: abs(v) * b.R < 1.0); b.band(2.95); b.iron(1.05); k.voussoirs(d, b.fo, b.R, .30, .15, tints=BRICKS)
    walled(k, b, d); [walled(k, b, q, .16) for q in (w, w2)]; [k.voussoirs(q, b.fo, b.R, .19, .10, tints=BRICKS) for q in (w, w2)]
    for _ in range(46): a = g.normal(.9, .5); r = g.uniform(4.1, 6.3); k.bricks([(np.sin(a) * r, g.uniform(.02, .12), np.cos(a) * r)], unit(g.normal(size=3) * [1, .25, 1]), (0, 1, 0), (0, 0, 1), (.27, .11, .14), 'clinker', BRICKS, .02) if False else rubble(k, g, (np.sin(a) * r, 0, np.cos(a) * r))
    b.runs(5.2, (.4, 1.6), 2, .09, us=[-2.2, 2.6]); stubs(k, (0, 0, 4.35))


def rubble(k, g, p):
    with k.at((p[0], .05, p[2]), g.uniform(0, 360), g.uniform(-25, 25), g.uniform(-25, 25)): k.bricks([(0, 0, 0)], (1, 0, 0), (0, 1, 0), (0, 0, 1), (g.uniform(.12, .28), .11, .14), 'clinker', BRICKS, .02)


def walled(k, b, f, row=.12):
    """An opening filled in from outside, badly, by people in a hurry."""
    y = f.y0 + .06
    while y < f.y0 + f.h - .03:
        hw = f.w / 2 if y < f.y0 + f.h - f.w / 2 else np.sqrt(max((f.w / 2) ** 2 - (y - f.y0 - f.h + f.w / 2) ** 2, 0)); n = max(1, round(2 * hw / .27)); x = (np.arange(n) + .5) / n * 2 * hw - hw + k.r.uniform(-.02, .02, n); u = (f.at + x) / b.R; p = b.shell(u, np.full(n, y), .02) + k.r.uniform(-.02, .03, (n, 1)) * np.stack([np.sin(u), 0 * u, np.cos(u)], 1)
        k.bricks(p, np.stack([np.cos(u), 0 * u, -np.sin(u)], 1), (0, 1, 0), np.stack([np.sin(u), 0 * u, np.cos(u)], 1), (2 * hw / n - .015, .105, .3), 'clinker', [(.46, .28, .22), (.42, .25, .2), (.38, .27, .24)], .018); y += row


def stubs(k, p):
    """What people leave at such a door: candles, none of them lit."""
    for x in (-.8, -.35, .1, .6): k.candles((p[0] + x, 0, p[2] + k.u(-.15, .2)), int(k.r.integers(2, 5)), .14, (.04, .2), (.025, .045), lit=0)


@part
def bricked_b(k):
    """Walled up whole. Behind the hurried brick everything stands as it was left: a story can open it (groups Walled and Waiting)."""
    b = Kiln(k, A(SQUAT) * [.88, 1.15], (-1.1, .5)); d = arch(0, 1.25, 2.3); d.u = 0; W = [b.window(1.1, 1.2, sill=False), b.window(-1.1, 1.2, sill=False)]; hits = lambda y, u: any(h.y0 - .35 < y < h.y0 + h.h + .3 and abs((u - h.at / b.R + np.pi) % TAU - np.pi) * b.R < h.w / 2 + .3 for h in [d] + W)
    b.body([d] + W, (2.7, 5.0, 7.0), tone=lambda P, u, y: np.clip(A([.40, .39, .42]) * (.82 + .22 * noise3(P, 3, .5) - .25 * (1 - S(0, 1.6, y)))[:, None], 0, 1)); b.foot(skip=lambda u: abs(u) * b.R < 1.)
    for y in (2.7, 5.0, 7.0): b.band(y, skip=lambda u, y=y: hits(y, u))
    b.mouth(0, bowl=False); [b.dress_window(w) for w in W]; k.voussoirs(d, b.fo, b.R, .28, .14, tints=BRICKS); q, _ = b.frame(0, 1., -.20); k.hang('bricked_b', (q[0], .065, q[2]), 0, 1.22, 2.21, lambda kk, sg: iron_door(kk, sg, 1.22, 2.21, 1))
    with k.group('Walled', (0, 0, 0)): [walled(k, b, f) for f in [d] + W]; stubs(k, (0, 0, 4.4))
    b.runs(b.H * .74, (.5, 2.2), 3, .1); home(k, b, 1)


@part
def hives(k):
    """Mirren's ember-bees: squat hives of clinker with glowing combs, a warm wall to sit against."""
    for i, (x, z, r) in enumerate(((-3.0, -.6, 1.25), (.2, -2.0, 1.45), (3.1, -.4, 1.1), (-1.5, 2.6, .9), (4.6, 2.2, .85))):
        with k.at((x, 0, z), -x * 12):
            b = Kiln(k, A([(1., 0), (1.10, .5), (1.05, 1.1), (.80, 1.7), (.42, 2.15), (.12, 2.4), (.06, 2.45)]) * [r, r ** .7], thick=.2, wob=.04); mouth = disc(0, .62 * r, .20 * r); b.body([mouth], (.55 * r, 1.15 * r), res=.16, inside=.9, tone=lambda P, u, y: np.clip(A([.5, .42, .36]) * (.95 + .2 * noise3(P, 3, 1.))[:, None], 0, 1))
            for y in np.arange(.3, 2.2 * r ** .7, .30): b.k.course(b.fo, y, b.R, d=.12, h=.10, w=.21, out=.045, tint=BRICKS + [BURNT, AMBER], skip=lambda u, y=y: abs(u) * b.R < .3 * r and abs(y - .62 * r) < .32 * r)
            k.voussoirs(mouth, b.fo, b.R, .12, .10, tints=[BURNT, AMBER, SOOT]); p = b.shell(np.zeros(1), np.array([.62 * r]), -.24)[0]
            with k.at(p): k.ball((0, 0, 0), (.24 * r, .24 * r, .05), 'wax', 2, (.5, .34, .10), emit=.9)
            k.spot('hive', (0, .62 * r, b.R + .4)); k.lamp((0, .62 * r, b.R + .25), (1, .6, .2), 9, size=.15); b.runs(1.9 * r ** .7, (.2, .9), 3, .05, tints=[A(AMBER), A(HONEY)], wide=(.5, 1.2)); k.board((-.3, .62 * r - .24 * r, b.R * 1.02), (.3, .62 * r - .24 * r, b.R * 1.02), .3, .05, 'oldwood', tint=OAK); k.spot('bees', (0, .62 * r, b.R + .4))
    k.bench((-.2, 0, .7), 1.9, 0, tint=OAK); k.table((1.8, 0, 3.4), 1.5, .7, .8, 12, tint=OAK); [props.jar(k, (1.8 + x, .8, 3.4 + z), .075, .16, hexc('d08a24'), 'wood') for x, z in ((-.5, 0), (-.3, .15), (-.1, -.1), (.12, .12), (.35, -.05))]; k.candles((2.3, .8, 3.3), 4, .1, (.06, .2), (.02, .03), lit=1, light=16.)
    with k.at((-3.4, 0, 3.2), 20): k.sign((0, 1.35, 0), 0, 1.7, .5, 'Ember Hives', 0.); [k.post((x, 0, -.06), (x, 1.85, -.06), .06, tint=OAK) for x in (-.75, .75)]; k.tube([(-1, 1.8, -.06), (1, 1.78, -.06)], .05, 'oldwood', tint=OAK)
    k.barrel((5.9, 0, .6), .3, .8, tint=OAK); vat(k, (-5.0, 0, 1.4), .5, True)


# ------------------------------------------------------------------ the Long Candle, and the ground between

LC = (0, 4.)                 # where it stands
LCP = [(6.5, 0), (5.6, .7), (5.2, 2.2), (5.0, 4.6), (4.55, 7.5), (4.2, 10.5), (3.75, 13.5), (3.35, 16.5), (2.95, 19.5), (2.6, 21.), (2.35, 23.2), (2.2, 25.2), (2.32, 26.2)]
STAIR = 21.; W_STAIR = 1.45


@part
def long_candle(k):
    """Three hundred years of wax. A stair climbs round it; a room is melted into its heart, where the wick hangs."""
    with k.at((LC[0], 0, LC[1])):
        b = Kiln(k, LCP, (.5, .3), thick=2.05, wob=.05, power=2.4); d = arch(np.pi * b.R * .999, 1.5, 2.7); u0 = np.pi - .001; turn = lambda f: (lambda u, y: f(u + np.pi, y)); d = arch(0, 1.5, 2.7)
        tn = lambda P, u, y: np.clip(A(WAX[1]) * (1.03 + .10 * noise3(P, 3, .45) - .16 * (1 - S(0, 2.5, y)) - .06 * np.sin(y * 2.1 + noise3(P, 5, .3) * 2))[:, None] * lerp(A([1, .93, .8]), A([1., 1.04, 1.1]), S(0, 22, y)[:, None]), 0, 1)
        runs = lambda u, y: b.shell(u, y, .10 * np.abs(np.sin(u * 9 + 1.3 * np.sin(y * .5) + .6 * np.sin(u * 4))) ** .6 + .05 * np.abs(np.sin(u * 23 + y * .3)))
        k.wall(turn(runs), (-np.pi, np.pi), (0, 26.2), .27, [d], 'wax', 5.6, tone=tn, uv=lambda u, y: np.stack([u * 5 * 1.1 * 5 / TAU, y], -1), solid=None); k.wall(turn(b.fo), (-np.pi, np.pi), (0, 26.2), 1.1, [d], metric=5.6, skin=False, solid=.9)
        over = lambda c: 3.25 if abs((c + np.pi) % TAU - np.pi) < .24 else .12; age = lambda P: A(WAX[1]) * lerp(A([.98, .93, .82]), A([1.03, 1.05, 1.06]), np.clip(P[:, 1:2] / 26, 0, 1)); g = lambda q: (-np.pi, np.pi)        # three hundred years of runs, the young ones pale
        k.pour(turn(b.out(.05)), (-np.pi, np.pi - .02), 26.35, (.15, .8), .16, tongues=27, res=.16, metric=float(b.rad(26)), tint=(.53, .50, .43))
        for y, n, f, w in ((26.2, 54, (1.2, 11.), (.09, .19)), ((20., 25.), 36, (2., 8.), (.09, .19)), ((14., 21.), 56, (2., 8.), (.10, .22)), ((8., 15.), 74, (2., 8.), (.10, .24)), ((3., 9.), 84, (1.5, 7.), (.10, .24)), ((1., 4.), 40, (.8, 3.5), (.09, .20))): k.drips(turn(b.out(.115)), (-np.pi, np.pi), y, f, n, w, float(b.rad(np.mean(y))), tint=age, floor=over, skew=1.6)
        k.spill((0, 0, 0), 6.3, 2.9, .15, tint=WAX[1], lobes=2.6, inner=5., skip=lambda c, q: q < -.93)          # it has flooded the paving round its foot; not before the door
        # the heart: a round room, the wick coming down through its roof
        ri = 3.35; ceil = 4.3; dome = lambda u, y: np.stack([(ri - .55 * S(2.2, 4.3, y) ** 1.5 * ri * .9) * (1 + .035 * np.sin(u * 7 + y)) * np.sin(u), y, (ri - .55 * S(2.2, 4.3, y) ** 1.5 * ri * .9) * (1 + .035 * np.sin(u * 7 + y)) * np.cos(u)], -1)
        k.wall(turn(dome), (-np.pi, np.pi), (0, ceil), .2, [d], 'wax', 5.6, inside=True, tone=lambda P, u, y: np.clip(A([.52, .42, .27]) * (1.02 + .1 * noise3(P, 8, 1.))[:, None], 0, 1), solid=.7, emit=.07); k.rim(d, turn(runs), turn(dome), 5.6, 'wax', WAX[1], n=6)
        q = ring(24, 1.62, ceil); k.lathe([(2.1, ceil - .10), (1.2, ceil + .05), (.7, ceil + .1), (.32, ceil + .5)], 'wax', tint=(.5, .40, .25), flip=True, wob=.06)
        k.flagfloor(ri + .15, .05, tints=[(.34, .31, .30), (.38, .33, .30)], size=.5)
        for i in range(5): a = TAU * i / 5; k.tube([(np.cos(a + y * 1.3) * .10, y, np.sin(a + y * 1.3) * .10) for y in np.linspace(5.2, 2.15, 14)], .085, 'rope', 8, tint=(.46, .40, .32))
        for i in range(16): a = i * 2.4; k.tube([(np.cos(a) * .07, 2.25, np.sin(a) * .07), (np.cos(a) * .12, 1.95, np.sin(a) * .12), (np.cos(a) * k.u(.1, .3), k.u(1.45, 1.8), np.sin(a) * k.u(.1, .3))], (.02, .012, .004), 'rope', 5, tint=(.40, .33, .26))
        k.lathe([(0, .05), (.75, .05), (.72, .3), (.5, .42), (.46, .55), (.62, .62), (.58, .66), (0, .60)], 'stone', tint=(.34, .32, .32)); k.box((-.6, 0, -.6), (.6, .6, .6)); k.ball((0, .62, 0), (.42, .06, .42), 'wax', tint=(.52, .36, .12), emit=.5)          # the bowl under it, for what drips
        for u in np.arange(-2.5, 2.6, .42):
            for y in (.05, 1.0, 1.9):
                if y > .5 and k.u(0, 1) < .75:
                    v = dome(np.array([u]), np.array([y]))[0] * [.955, 1, .955]
                    with k.at((0, 0, 0)): k.ball((v[0], y - .06, v[2]), (.24, .09, .20), 'wax', tint=WAX[1], lump=.2); k.candles((v[0] * .97, y, v[2] * .97), int(k.r.integers(2, 5)), .11, (.06, .26), (.022, .04), lit=.9, puddle=False)
                elif y < .5: v = dome(np.array([u]), np.array([y]))[0] * [.90, 1, .90]; k.candles((v[0], .05, v[2]), int(k.r.integers(3, 7)), .22, (.1, .7), (.03, .06), lit=.85)
        for a in (0, 2.1, 4.2): k.lamp((np.sin(a) * 1.9, 1.5, np.cos(a) * 1.9), FIRE, 60, size=.4)
        k.lamp((0, 3.4, 0), (1, .62, .3), 70, size=.5)
        with k.group('LongWick'): k.tube([(.5, 26.0, .3), (.52, 26.7, .3), (.60, 27.2, .32)], (.22, .20, .10), 'rope', 12, tint=(.08, .06, .05))
        k.lathe([(2.3, 26.1), (1.9, 26.3), (1.2, 25.9), (0, 25.8)], 'wax', tint=(.54, .46, .30), emit=.7, flip=False) if False else None
        with k.at((.5, 0, .3)): k.lathe([(2.35, 26.05), (2.15, 26.45), (1.7, 26.3), (.9, 25.95), (0, 25.9)], 'wax', tint=(.55, .47, .32), wob=.06, emit=np.repeat([.1, .25, .6, .8, .8], 21))
        k.spot('great_flame', (.6, 27.0, .32)); k.lamp((.6, 28.6, .3), (1, .62, .3), 2600, 'great', size=1.); k.lamp((.6, 23.9, -4.), (1, .62, .3), 50, 'great', size=.6)
        stair(k, b)


def puddle(k, p, r):
    with k.at(p, k.u(0, 360)): k.lathe([(0, .13), (r * .4, .115), (r * .75, .07), (r * .95, .03), (r, -.03)], 'wax', tint=A(WAX[1]) * k.u(.93, 1.05), wob=.10)


def stair(k, b):
    """Treads set in the wax on iron, a rope to hold, candles on every third post. Climbs from beside the door, once round and a bit."""
    A0 = np.pi - .42; path = [(A0, 0.)]; y = 0.; a = A0; f = lambda a, y, o: b.shell(np.array([a]), np.array([y]), o)[0]
    while y < STAIR: r = float(b.rad(y)) + .2 + W_STAIR / 2; da = .10 / r; a -= da; y += .10 * .56; path.append((a, y))
    path = A(path); up = lambda s_: (np.interp(s_, np.arange(len(path)), path[:, 0]), np.interp(s_, np.arange(len(path)), path[:, 1])); n = int(STAIR / .19); prev = None
    mid = lambda a, y: b.shell(np.array([a]), np.array([y]), .16 + W_STAIR / 2)[0]
    for i in range(n):
        a, y = up((i + .5) / n * (len(path) - 1)); y = (i + 1) * STAIR / n; c = mid(a, y); R = unit(A([np.sin(a), 0, np.cos(a)])); k.board(c - R * (W_STAIR / 2 + .1), c + R * W_STAIR / 2, .40, .07, 'oldwood', tint=A(OAK) * k.u(.9, 1.25), step=.8, wear=1., cross=0)
        if i % 3 == 0: o = c + R * (W_STAIR / 2 - .12); k.tube([o - [0, .05, 0], o - R * .7 - [0, .42, 0], o - R * (W_STAIR + .1) - [0, 1.0, 0]], .035, 'iron', tint=IRON, n=4)
        if i % 6 == 0:
            o = c + R * (W_STAIR / 2 - .05); q = o + [0, 1.02, 0]; k.tube([o - [0, .1, 0], q], .03, 'iron', tint=IRON, n=2); k.lathe([(0, 0), (.06, 0), (.09, .03), (0, .03)], 'iron') if False else None
            if prev is not None: k.line(prev, q, .022, .10, n=7)
            prev = q
            if i % 12 == 0:
                with k.at(q): k._stick((0, 0, 0), .05, k.u(.1, .26), A(k.pick(WAX)), True, 1.2); k.tube([(.05, .02, 0), (.055, -.1, 0), (.05, -.24, 0)], (.018, .014, .02), 'wax', 5, tint=WAX[1], tips=True)
            if i % 24 == 0: k.lamp(q + [0, .35, 0], FIRE, 26, size=.12)
    t = np.linspace(0, len(path) - 1, 150); P = A([mid(*up(v)) for v in t]); y1 = P[-1, 1]; P[:, 1] += .02
    k.ramp(np.vstack([P[0] + (P[0] - P[1]) * 2, P]), W_STAIR, 'wood')
    Rr = np.stack([[np.sin(up(v)[0]), 0, np.cos(up(v)[0])] for v in t]); o = P + Rr * W_STAIR * .5; k.solid(np.stack([o - [0, .3, 0], o + [0, 1.1, 0]], 1), quads(150, 2)); k.solid(np.stack([o - [0, .3, 0], o + [0, 1.1, 0]], 1), quads(150, 2)[:, ::-1])
    # the gallery round the top
    G = STAIR; aa = path[-1, 0]; g0, g1 = float(b.rad(G)) + .1, float(b.rad(G)) + W_STAIR + .35; cx, cz = b.mid(G); u = np.linspace(path[-1, 0] - TAU + 4.8 / (float(b.rad(G)) + .16 + W_STAIR / 2), path[-1, 0] + .03, 41); op = 4.8 / (float(b.rad(G)) + .16 + W_STAIR / 2)      # left open over the last of the stair, for heads; and a rail along the edge of that
    with k.at((float(cx), G, float(cz))):
        for v in np.arange(aa - TAU + op, aa + .02, .115): c, q = np.sin(v), np.cos(v); k.board((c * (g0 - .2), -.04, q * (g0 - .2)), (c * g1 * k.u(.98, 1.03), -.04, q * g1 * k.u(.98, 1.03)), .40, .06, 'oldwood', tint=A(OAK) * k.u(.95, 1.3), step=.9, cross=0)
        I, O = np.stack([np.sin(u) * (g0 - .4), 0 * u, np.cos(u) * (g0 - .4)], 1), np.stack([np.sin(u) * g1, 0 * u, np.cos(u) * g1], 1); d = A([0, .25, 0]); k.solid(np.stack([I, O, O - d, I - d], 1), quads(41, 4, True), 'wood')
        a0 = u[0] + .03; E_ = [A([np.sin(a0) * q, 0, np.cos(a0) * q]) for q in (g0, g1 - .08)]; [k.line(E_[0] + [0, h, 0], E_[1] + [0, h, 0], .022, .03, n=5) for h in (1.05, .55)]; [k.tube([q - [0, .1, 0], q + [0, 1.05, 0]], .03, 'iron', tint=IRON, n=2) for q in E_]; Q = A([*E_, E_[1] + [0, 1.15, 0], E_[0] + [0, 1.15, 0]]); k.solid(Q, [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]])
        s0 = aa + .0; rail = [v for v in np.linspace(0, TAU, 19)[:-1]]; e = aa + W_STAIR * .9 / g1; prev = None
        for v in np.linspace(u[0] + .03, aa, 17):
            p = A([np.sin(v) * (g1 - .08), 0, np.cos(v) * (g1 - .08)]); k.tube([p - [0, .1, 0], p + [0, 1.05, 0]], .03, 'iron', tint=IRON, n=2)
            if prev is not None: [k.line(prev + [0, h, 0], p + [0, h, 0], .022, .06, n=6) for h in (1.05, .55)]; Q = A([prev, p, p + [0, 1.15, 0], prev + [0, 1.15, 0]]); k.solid(Q, [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]])
            else: first = p
            k._stick(p + [0, 1.05, 0], .05, k.u(.1, .3), A(k.pick(WAX)), k.u(0, 1) < .75, 1.2) ; prev = p
        for v in np.arange(0, TAU, .52): c, q = np.sin(v), np.cos(v); k.tube([(c * (g1 - .15), -.08, q * (g1 - .15)), (c * (g0 + .5), -.6, q * (g0 + .5)), (c * (g0 - .1), -1.6, q * (g0 - .1))], .05, 'iron', tint=IRON, n=5)


@part
def ground(k):
    """Paving run with wax, the way in, the gate, the ring of lamps, and what stands about."""
    H = plan.HOUSES[T]; paths = [((0, -47), (0, -4), 2.7)] + [((h[2]), (h[0], h[1]), 1.5) for n, h in H.items()] + [((0, 4), H[n][2], 1.6) for n in ('chandlery', 'second_shift', 'home_e', 'chapel', 'hives', 'kiln_tongs', 'home_f')] + [((-23.8, 6.6), (-16.4, 7.4), 1.4), ((25.4, 11.5), (22, 10.7), 1.4), ((26, 19.7), (17.2, 23.8), 1.4), ((-16.4, 18.9), (-9, 23.8), 1.4)]
    seg = [(A(a, float), A(b, float), w) for a, b, w in paths] if False else [(A(*a), A(*b), w) for a, b, w in paths]; wob = lambda x, z: .5 * np.sin(x * .9 + 1.3 * np.sin(z * .6)) + .35 * np.sin(z * 1.7 + x)

    def near(x, z, more=0.):
        if np.hypot(x - LC[0], z - LC[1]) < 14.2 + wob(x, z) * 1.6 + more: return True
        for a, b, w in seg:
            d = b - a; t = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / (d @ d), 0, 1)
            if np.hypot(x - a[0] - d[0] * t, z - a[1] - d[1] * t) < w * .8 + wob(x, z) * .55 + more: return True
        return False
    houses = [(h[0], h[1], {'second_shift': 5.3, 'kiln_tongs': 5., 'chandlery': 4.3, 'wakehouse': 4.4, 'chapel': 4.3, 'hives': .1}.get(n, 3.3)) for n, h in H.items()] + [(LC[0], LC[1], 5.2)]
    free = lambda x, z: near(x, z) and all(np.hypot(x - a, z - b) > r for a, b, r in houses)
    k.paving(free, (-40, -48), (40, 40), .72, 'stone', [(.30, .28, .28), (.35, .32, .31), (.26, .25, .26), (.33, .28, .25)], .03, .12, .035, .30, mix=(.50, .33, .21, .125))
    g = np.random.default_rng(11)
    # wax trodden into the joints
    for _ in range(150):
        x, z = g.uniform(-26, 28), g.uniform(-46, 26)
        if near(x, z, -.3) and free(x, z): k.spill((x, .034, z), g.uniform(.05, .16), g.uniform(.05, .22), .022, tint=k.pick(WAX))
    # strays: single stones and bricks where the paving gives out
    for _ in range(420):
        x, z = g.uniform(-38, 38), g.uniform(-47, 40)
        if near(x, z, 1.4) and not near(x, z, .1) and all(np.hypot(x - a, z - b) > r + .7 for a, b, r in houses): rubble(k, g, (x, 0, z))
    for sx, h, r, melt in ((-1, 5.3, .95, 0), (1, 2.7, 1.15, 1)): gatecandle(k, (sx * 3.7, 0, -45.5), h, r, melt)
    with k.at((-3.7, 4.1, -45.6)): k.tube([(.6, .5, 0), (2.2, .62, 0), (4.6, .48, 0)], .05, 'iron', tint=IRON); k.tube([(.7, -.5, 0), (1.8, .2, 0), (2.8, .58, 0)], .035, 'iron', tint=IRON); k.sign((3.0, -.35, 0), 180, 2.6, .66, 'Candlewake', .55)
    # the lamp ring
    n = 24
    for i in range(n):
        a = TAU * (i + .5) / n; r = 47.5 + g.uniform(-1.6, 1.2); lamppost(k, (np.sin(a) * r, 0, np.cos(a) * r), np.degrees(a) + 180 + g.uniform(-20, 20), g.uniform(2.9, 3.7), i % 7 != 5)
    # street lamps along the way in and round the square
    for x, z, a in ((-3.4, -36, 90), (3.6, -30.5, -90), (3.3, -18, -90), (-3.5, -15.5, 90), (-11.5, -2.5, 110), (11.3, 11.5, -110), (-9., 16, 140), (9.0, 16.8, -150), (8.2, -12.0, -60)): lamppost(k, (x, 0, z), a, 3.1, True)
    # what stands about
    for x, z, n_, s_ in ((-7.5, -3.6, 9, .5), (7.4, -2.8, 7, .4), (-9.8, 9.5, 8, .45), (8.6, 12.6, 11, .55), (2.6, -36.6, 6, .35), (-2.9, -19.4, 5, .3), (4.4, 15.6, 9, .5), (-4.9, 15.2, 6, .4)): k.candles((x, 0, z), n_, s_, (.12, .95), (.04, .11), lit=.75, light=20.)
    for x, z, yw in ((-4.6, -11.5, 80), (4.9, -13.2, -80), (11.6, 4.0, -95), (-10.6, .5, 90)): k.bench((x, 0, z), 1.8, yw, 'stone', (.33, .31, .31), .46)
    cart(k, (5.6, 0, -24.5), 25); [k.barrel((x, 0, z), r, h, tint=OAK) for x, z, r, h in ((-6.0, -31.0, .33, .85), (-6.7, -30.5, .3, .8), (12, -11.6, .33, .85))]; [k.crate((x, 0, z), .8, .55, .55, a, tint=OAK) for x, z, a in ((-6.4, -32.2, 10), (13.4, 3.2, 70), (12.6, 4.1, 40))]; stackbrick(k, (-12.5, 0, -16.5), 20)
    diprack(k, (9.8, 0, 7.6), 2.4, 1.95, 60, True); stackbrick(k, (10.8, 0, 21.), 100, 4)
    yards(k, seg, houses)


CLOTHS = [(.52, .49, .42), (.42, .20, .13), (.50, .36, .16), (.30, .27, .28), (.46, .41, .33)]


def yards(k, seg, houses):
    """What a town of brickmakers and candlemakers leaves between its houses."""
    def way(x, z, r):
        for a, b, w in seg:
            d = b - a; t = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / (d @ d), 0, 1)
            if np.hypot(x - a[0] - d[0] * t, z - a[1] - d[1] * t) < w * .55 + r: return True
        return np.hypot(x - LC[0], z - LC[1]) < 8.6 + r
    H = plan.HOUSES[T]; doors = [(h[0] + (h[2][0] - h[0]) / np.hypot(h[2][0] - h[0], h[2][1] - h[1]) * 4.6, h[1] + (h[2][1] - h[1]) / np.hypot(h[2][0] - h[0], h[2][1] - h[1]) * 4.6) for h in H.values()]
    pl = yard.Places(k, [(x, z, r + .55) for x, z, r in houses[:-1] if r > 1], way, 21, doors)
    for x, z, r in ((-9, 23.8, 5.5), (5.6, -24.5, 2.), (-6.4, -31.4, 1.2), (12.6, 3.4, 1.4), (-12.5, -16.5, 1.2), (9.8, 7.6, 1.5), (10.8, 21, 1.2), (-6.6, 9.4, 2.4), (-8.4, 21.9, 1.6), (3.4, -40.5, 1.2), (4.4, 15.6, .9), (8.6, 12.6, .9), (17.4, -13.5, 0), (-3.7, -45.5, 2.6), (3.7, -45.5, 2.8)): pl.take(x, z, r)
    COAL, ASH = [(.13, .12, .13), (.17, .15, .16), (.10, .09, .10)], [(.40, .38, .37), (.34, .32, .32), (.47, .44, .42)]; edge = lambda k, l, w: k.bricks([(x, .08, sz * w / 2) for x in np.arange(-l / 2, l / 2 + .01, .27) for sz in (-1, 1)], (1, 0, 0), (0, 1, 0), (0, 0, 1), (.25, .16, .12), 'clinker', BRICKS, .02) or k.bricks([(sx * l / 2, .08, z) for z in np.arange(-w / 2 + .2, w / 2, .27) for sx in (-1, 1)], (0, 0, 1), (0, 1, 0), (1, 0, 0), (.25, .16, .12), 'clinker', BRICKS, .02)
    def out(x, z, yaw, d): a = np.radians(yaw); return x + np.sin(a) * d, z + np.cos(a) * d
    # people at work, where the ways go by (town_work.gd puts them there)
    here = lambda f, r, n: [f(*q) for q in (yard.along(pl, seg, r) for _ in range(n)) if q]
    def vat(x, z, y):                                                      # tallow over embers, and the rack the candles go to
        with k.at((x, 0, z), y):
            k.bricks([(np.sin(a) * .47, .09 + .15 * j, .30 + np.cos(a) * .47) for j in (0, 1) for a in np.arange(j * .25, TAU, .52)], (1, 0, 0), (0, 1, 0), (0, 0, 1), (.21, .14, .15), 'clinker', BRICKS, .03); k.ball((0, .10, .30), (.36, .10, .36), 'clinker', 1, (.60, .19, .05), emit=.9, lump=.2); k.lamp((0, .25, .75), (1., .55, .25), 14., size=.2)
            with k.at((0, .30, .30)): k.lathe([(0, .02), (.30, .0), (.42, .10), (.45, .30), (.43, .46), (.47, .50), (.43, .49), (.40, .42), (0, .41)], 'iron', 22, tint=IRON, wob=.02); k.disk(.41, .425, 'wax', (.55, .42, .20), n=22); k.spill((.36, .47, .22), .10, .2, .04, tint=WAX[0])
            k.box((-.45, 0, -.12), (.45, .8, .78)); yard.post(k, 'dip', (0, 0, -.42), 0)
        q = (x + np.cos(np.radians(y)) * 1.25, 0, z - np.sin(np.radians(y)) * 1.25); diprack(k, q, 1.25, 1.65, y + 90, True)
    here(vat, 1.45, 4)
    def press(x, z, y): moulds(x, z, y); yard.post(k, 'press', (x - np.sin(np.radians(y)) * .66, 0, z - np.cos(np.radians(y)) * .66), y)
    def rest(x, z, y): k.bench((x, 0, z), 1.7, y, 'oldwood', OAK, .40); [yard.post(k, 'sit', (x + np.cos(np.radians(y)) * e, 0, z - np.sin(np.radians(y)) * e), y + e * 20) for e in (-.42, .42)]; q = out(x, z, y + 62, 1.15); k.crate((q[0], 0, q[1]), .5, .4, .42, y + 12, tint=OAK); k.candles((q[0], .42, q[1]), 3, .09, (.06, .2), (.02, .035), light=9.)
    def doze(x, z, y): yard.bedding(k, (x, 0, z), y + 90, k.pick(CLOTHS)); yard.post(k, 'sleep', (x, .12, z), y + 90); k.candles((x - np.sin(np.radians(y)) * .8, 0, z - np.cos(np.radians(y)) * .8), 3, .1, (.05, .2), (.02, .04), light=8.)
    def moulds(x, z, y): k.table((x, 0, z), 1.6, .7, .72, y, 'oldwood', OAK); [k.bricks([(x + np.cos(np.radians(y)) * q, .80, z - np.sin(np.radians(y)) * q)], (np.cos(np.radians(y)), 0, -np.sin(np.radians(y))), (0, 1, 0), (np.sin(np.radians(y)), 0, np.cos(np.radians(y))), (.32, .15, .24), 'wax', WAX, .03) for q in (-.55, -.15, .25)]; yard.pots(k, (x + .2, 0, z + .1), 2, s=.8)
    here(press, 1.15, 3); here(rest, 1.1, 3); here(doze, 1.15, 1); here(lambda x, z, y: yard.post(k, 'sweep', (x, 0, z), y), .8, 3)
    put = lambda f, r, n, **kw: [f(*q) for q in (pl.by(r, **kw) for _ in range(n)) if q]
    put(lambda x, z, y: yard.bed(k, (x, 0, z), y, 2.4, 1.05, edge, 2 if k.u(0, 1) < .4 else 0), 1.35, 8)
    def coal(x, z, y): yard.heap(k, (x, 0, z), .85, .62, 'clinker', COAL, 60, (.06, .15)); q = out(x, z, y, .75); yard.tool(k, (q[0], .1, q[1]), y, 0)
    def ash(x, z, y): yard.heap(k, (x, 0, z), .95, .48, 'stone', ASH, 34, (.03, .10)); q = out(x, z, y + 40, .95); yard.tool(k, (q[0], 0, q[1]), y, 1); [k.ball((x + k.u(-.4, .4), .30, z + k.u(-.4, .4)), .05, 'clinker', 1, (.55, .16, .04), emit=.7) for _ in range(4)]
    put(coal, .95, 6); put(ash, 1., 8); put(lambda x, z, y: stackbrick(k, (x, 0, z), y + 90, int(k.r.integers(3, 7))), 1., 9); put(lambda x, z, y: yard.logs(k, (x, 0, z), y, 1.5, (7, 6, 5, 3)), .85, 9); put(lambda x, z, y: yard.pots(k, (x, 0, z), 5), .5, 13)
    def butt(x, z, y): k.barrel((x, 0, z), .42, .95, tint=OAK, lid=False); yard.tool(k, (x + .5, 0, z + .1), y, 2); k.barrel((x - .55, 0, z + .35), .26, .6, tint=OAK)
    put(butt, .7, 8)
    def seat(x, z, y):                                                     # somebody was sitting here a moment ago
        k.bench((x, 0, z), 1.6, y, 'oldwood', OAK, .45); q = out(x, z, y, .75); k.crate((q[0], 0, q[1]), .5, .4, .42, y + 12, tint=OAK); k.candles((q[0], .42, q[1]), 3, .09, (.06, .2), (.02, .035), light=9.); k.sack((x + .1, .46, z), .15, .28)
    put(seat, 1.0, 9)
    put(moulds, 1.0, 6)
    # wax that ran down the ways and set
    for a, b, w in seg:
        for t in (.3, .62, .85):
            if k.u(0, 1) < .62: d = unit(b - a); c = a + (b - a) * (t + k.u(-.08, .08)); sg = k.pick([-1, 1]); c = c + A([-d[1], d[0]]) * sg * (w * .55 + k.u(0, .4)); all(np.hypot(c[0] - x, c[1] - z) > r + .3 for x, z, r in houses) and (k.spill((c[0], .035, c[1]), k.u(.2, .45), k.u(.3, .8), .05, tint=k.pick(WAX)), k.u(0, 1) < .6 and k.candles((c[0], .06, c[1]), int(k.r.integers(2, 6)), .22, (.06, .5), (.03, .07), lit=.6, puddle=False))
    # washing between the houses
    h = [(x, z, r) for x, z, r in houses[:-1] if r > 1]
    for i in range(len(h)):
        for j in range(i):
            a, b = A(h[i][:2]), A(h[j][:2]); L = np.linalg.norm(b - a); d = (b - a) / L; gap = L - h[i][2] - h[j][2]
            if 2.4 < gap < 8.5: p, q = a + d * (h[i][2] + .15), b - d * (h[j][2] + .15); yard.wash(k, (p[0], 3.3, p[1]), (q[0], 3.5, q[1]), CLOTHS, .25)
    for _ in range(4):
        q = pl.open(1.9, lambda g: (g.uniform(-30, 32), g.uniform(-34, 34)))
        if q and np.hypot(q[0], q[1]) < 41:
            a = np.radians(q[2]); u, v = (q[0] + np.sin(a) * 1.8, q[1] + np.cos(a) * 1.8), (q[0] - np.sin(a) * 1.8, q[1] - np.cos(a) * 1.8)
            for e in (u, v): k.post((e[0], -.2, e[1]), (e[0], 2.35, e[1]), .06, tint=OAK)
            yard.wash(k, (u[0], 2.25, u[1]), (v[0], 2.25, v[1]), CLOTHS, .12)


def gatecandle(k, p, h, r, melt):
    with k.at(p, k.u(0, 360) if not melt else 200):
        b = Kiln(k, [(r * 1.35, 0), (r * 1.08, .3), (r, h * .4), (r * .93, h * .8), (r * .92, h)], (.0, .0) if not melt else (-.7, .35), wob=.09); f = b.fo if not melt else (lambda u, y: b.shell(u, y * (1 - .42 * S(-.2, 1., np.cos(u - .6)) * S(.2, 1, y / h))))
        k.wall(f, (-np.pi, np.pi), (0, h), .16, (), 'wax', r, tone=lambda P, u, y: np.clip(A(WAX[1]) * (1.02 + .1 * noise3(P, 3, 1.) - .15 * (1 - S(0, .8, y)))[:, None], 0, 1)); u = np.linspace(-np.pi, np.pi, 31); R_ = f(u, np.full(31, h)); c = R_.mean(0) - [0, .16, 0]; k.add(np.vstack([R_, [c]]), np.stack([np.arange(30), np.arange(1, 31), np.full(30, 31)], 1), np.vstack([R_, [c]])[:, [0, 2]], 'wax', (.54, .46, .32), emit=.35, flip=False)
        o = lambda q: (lambda uu, y: f(uu, y) + np.stack([np.sin(uu) * q, 0 * uu, np.cos(uu) * q], -1)); k.pour(o(.0), (-np.pi, np.pi - .02), h - .01, (.06, .28), .10, tongues=19, res=.08, metric=r, tint=WAX[0]); k.drips(o(.025), (-np.pi, np.pi), h - .06, (.3, h * .95), int(r * 44), (.035, .085), r, tint=A(WAX[0]), floor=.05); k.drips(o(.018), (-np.pi, np.pi), (h * .25, h * .8), (.3, h * .6), int(r * 30), (.035, .09), r, tint=A(WAX[1]), floor=.03); k.spill((0, 0, 0), r * 1.35, .95, .10, tint=WAX[1], inner=r * .9)
        k.tube([(c[0], c[1] - .1, c[2]), (c[0] + .02, c[1] + .22, c[2]), (c[0] + .08, c[1] + .36, c[2])], (.05, .045, .02), 'rope', tint=(.08, .06, .05)); k.flame((c[0] + .04, c[1] + .22, c[2]), .95 if not melt else .6, 'fire'); k.lamp((c[0], c[1] + .8, c[2]), FIRE, 70 if not melt else 40, size=.25); k.solid(ring(10, r * 1.1).tolist() + ring(10, r, h).tolist(), quads(2, 10, True))


def lamppost(k, p, yaw, h, lit):
    """A bent iron crook on a clinker foot with a caged candle."""
    with k.at(p, yaw):
        a = np.linspace(0, TAU, 9)[:-1]; [k.bricks(np.stack([np.cos(a + o) * r, np.full(8, y), np.sin(a + o) * r], 1), np.stack([-np.sin(a + o), 0 * a, np.cos(a + o)], 1), (0, 1, 0), np.stack([np.cos(a + o), 0 * a, np.sin(a + o)], 1), (.23, .13, .2), 'clinker', BRICKS, .02) for y, r, o in ((.06, .27, 0), (.19, .22, .4))]
        q = k.u(-.12, .12); k.tube([(0, 0, 0), (q, h * .5, -.03), (0, h * .86, 0), (.0, h, .25), (0, h * .985, .6), (0, h * .93, .72)], (.06, .05, .045, .04, .035, .03), 'iron', tint=IRON, n=11); k.tube([(0, h * .72, 0), (0, h * .80, .22), (0, h * .95, .34)], .02, 'iron', tint=IRON, n=5); k.line((0, h * .94, .7), (0, h * .94 - .22, .7), .01, mat='iron', tint=IRON, n=2); cage(k, (0, h * .94 - .85, .7), 1.4, 34. if lit else 0, lit); k.pole((0, 0, 0), (0, h, 0), .12)
        if k.u(0, 1) < .5: k.candles((k.u(-.3, .3), 0, .42), 4, .2, (.06, .3), (.03, .05), lit=.5 * lit)


def cart(k, p, yaw):
    """A handcart of wax blocks."""
    with k.at(p, yaw):
        for z in np.arange(-.5, .51, .2): k.board((-1.0, .62, z), (1.0, .62, z), .19, .04, 'oldwood', tint=OAK)
        for sg in (-1, 1): k.board((-1.0, .80, sg * .6), (1.0, .80, sg * .6), .26, .035, 'oldwood', up=(0, 0, 1), tint=OAK); k.tube([(1.0, .62, sg * .45), (1.8, .66, sg * .38), (2.3, .5, sg * .36)], .035, 'wood', tint=OAK)
        for sg in (-1, 1):
            with k.at((-.25, .42, sg * .74), 0, 90): k.lathe([(.36, -.04), (.42, -.04), (.42, .04), (.36, .04), (.36, -.04)], 'wood', tint=OAK, flip=None); k.lathe([(0, -.08), (.08, -.08), (.08, .08), (0, .08)], 'iron', tint=IRON); [k.tube([(np.cos(a) * .07, 0, np.sin(a) * .07), (np.cos(a) * .37, 0, np.sin(a) * .37)], .022, 'wood', tint=OAK, n=2) for a in np.arange(0, 6.2, TAU / 8)]
        k.bricks([(x, .74 + y * .22, z) for y in range(2) for x in (-.65, -.2, .25, .66)[:4 - y] for z in (-.3, .1, .4)[:3 - y]], (1, 0, 0), (0, 1, 0), (0, 0, 1), (.38, .21, .28), 'wax', WAX, .035); k.tube([(.9, .6, .3), (.95, 0, .32)], .03, 'wood', tint=OAK, n=2); k.box((-1, 0, -.75), (1.1, 1.1, .75))


def town_frame(k, name): h = plan.at(T, name); return k.at(h['p'], h['yaw'])


def indoors(k, house, P):
    """Which of the world points P are inside a house's shell."""
    b = k.shells.get(house)
    if b is None: return np.hypot(P[:, 0] - LC[0], P[:, 2] - LC[1]) < 4. if house == 'long_candle' else np.zeros(len(P), bool)
    q = (P - b.M[:3, 3]) @ b.M[:3, :3]; x, z = b.mid(q[:, 1]); return (np.hypot(q[:, 0] - x, q[:, 2] - z) < b.rad(np.clip(q[:, 1], 0, b.H)) - b.t * .6) & (q[:, 1] < b.H - 1.)


def make(k, only=None):
    for n, f in PARTS.items():
        if only and n not in only: continue
        k.house = n
        if n in plan.HOUSES[T]:
            with town_frame(k, n), k.rough(.5): f(k)
        else:
            with k.rough(.5): f(k)
