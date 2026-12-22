"""The small things in Lily's house. Every function takes the Kit first and
puts one thing at p (house metres, standing on p)."""
from kit import *

ROSE, SAGE, CREAM, TEAL, PLUM, GOLD, SKY, MOSS = (hexc(c) for c in ('e0979a', '9fb594', 'f6ead4', '4f8a86', '7f5f8f', 'e2b04a', '8fb3c9', '7c9a4f'))
RED, INK, BLUSH, CLAY, LILAC, HONEY, NIGHT, FERN = (hexc(c) for c in ('b8504a', '3b3f63', 'f3c9c0', 'c97b55', 'b9a2d0', 'e9a94f', '39457a', '5f8f4e'))
BRASS, COPPER, IRON, SILVER = A(.52, .40, .20), A(.50, .28, .18), A(.13, .13, .15), A(.42, .44, .48)
GLASSES = [hexc(c) for c in ('b9e3d8', 'cfe6f2', 'f0d9b4', 'e6c6d8', 'c9e0b4', 'd2cdf0')]
LIQUIDS = [hexc(c) for c in ('e8567a', '4fc79a', '5a8ff0', 'f2b03c', 'a45fe0', '3fd0d8', 'f27a3c', 'd8e05a', 'f0a6d0')]


def candle(k, p, h=.14, r=.022, lit=True, tint=(.5, .48, .42), dish=None):
    sd = k.seed(); g = np.random.default_rng(sd)
    with k.at(p, yaw=g.uniform(0, 360)):
        if dish is not None:
            k.lathe([(0, 0), (r * 2.4, 0), (r * 3.1, r * .7), (r * 2.9, r * .72), (r * 2.2, r * .25), (0, r * .25)], 'metal', 14, dish); y = r * .25
        else: y = 0
        k.lathe([(0, y), (r * 1.06, y), (r * 1.02, y + h * .5), (r, y + h * .93), (r * .9, y + h), (r * .72, y + h * .99), (r * .5, y + h * .955), (0, y + h * .95)], 'wax', 12, tint, wob=.05, emit=np.repeat(np.interp(np.arange(8), [0, 2, 4, 7], [0, .03, .3, .5]) * lit, 13))
        for _ in range(int(g.integers(2, 5))):                                        # drips
            a, l = g.uniform(0, 6.28), h * g.uniform(.2, .7); d = A(np.cos(a), 0, np.sin(a)) * r
            k.tube([d * .84 + [0, y + h * .985, 0], d * .97 + [0, y + h * .975, 0], d * 1.0 + [0, y + h - l * .55, 0], d * 1.0 + [0, y + h - l, 0]], [r * .10, r * .15, r * .14, r * .21], 'wax', 8, tint=tint, n=9, tips=True, emit=.22 * lit, flip=None)
        k.tube([(0, y + h * .95, 0), (r * .08, y + h + r * .45, 0)], r * .07, 'linen', 4, n=2, tint=(.06, .05, .05))
        if lit: k.flame((r * .08, y + h + r * .5, 0), max(.035, r * 2.1))


def cork(k, y, r, tint=(.5, .42, .32)):
    k.lathe([(0, y - r * .9), (r * .86, y - r * .9), (r * 1.05, y + r * .9), (r * .9, y + r * 1.2), (0, y + r * 1.25)], 'fleece', 12, tint, wob=.05)


def stopper(k, y, r, kind, glass, wax):
    """What closes a bottle: 0 cork, 1 cork under sealing wax, 2 a ball of glass, 3 a drop of glass."""
    if kind < 2:
        cork(k, y, r)
        if kind == 1:
            k.lathe([(r * 1.02, y - r * 1.0), (r * 1.30, y - r * .86)] + [(r * 1.44 * np.cos(t) ** .88, y - r * .35 + r * 1.95 * np.sin(t) ** .88) for t in np.linspace(0, np.pi / 2, 12)], 'wax', 20, wax, wob=.05, gloss=.5)
            for a in (k.u(0, 2), k.u(2.4, 4.4), k.u(4.6, 6)): d = A(np.cos(a), 0, np.sin(a)) * r; l = r * k.u(1.2, 2.6); k.tube([d * 1.30 + [0, y - r * .15, 0], d * 1.34 + [0, y - r * .75, 0], d * 1.06 + [0, y - r * 1.25, 0], d * .98 + [0, y - r * .9 - l, 0]], [r * .20, r * .27, r * .20, r * .27], 'wax', 9, n=11, tips=True, tint=wax, flip=None, gloss=.5)
        return
    h = r * (4.4 if kind == 3 else 3.); q = [(0, y - r), (r * .8, y - r), (r * .86, y + r * .5), (r * .5, y + r * .9)]
    q += [(r * .9, y + r * 1.2), (r * 1.5, y + r * 1.9), (r * 1.55, y + r * 2.5), (r * 1.1, y + r * 3.2), (r * .45, y + r * 4.1), (0, y + r * 4.6)] if kind == 3 else [(r * 1.0, y + r * 1.15), (r * 1.55, y + r * 1.8), (r * 1.6, y + r * 2.4), (r * 1.1, y + r * 3.05), (0, y + r * 3.3)]
    k.lathe(q, 'glaze', 16, lerp(A(glass), A(1, 1, 1), .25), gloss=1.2, emit=.05, flip=None)


BOTTLES = [  # outlines, height 1: radius, height. All curves, as blown glass is.
    [(.16, 0), (.24, .012), (.34, .07), (.40, .17), (.41, .27), (.36, .39), (.26, .49), (.15, .57), (.10, .64), (.088, .74), (.092, .86), (.125, .90), (.13, .93), (.10, .955)],      # moon flask
    [(.15, 0), (.21, .012), (.27, .07), (.29, .15), (.26, .27), (.19, .41), (.125, .54), (.085, .68), (.075, .82), (.10, .885), (.108, .915), (.08, .94)],                            # swan neck
    [(.13, 0), (.155, .01), (.11, .04), (.12, .07), (.21, .16), (.31, .30), (.35, .43), (.32, .55), (.22, .645), (.12, .70), (.085, .76), (.085, .87), (.12, .905), (.125, .935), (.09, .955)],      # amphora
    [(.17, 0), (.26, .012), (.325, .08), (.335, .17), (.28, .28), (.175, .36), (.15, .40), (.19, .46), (.235, .53), (.23, .61), (.16, .69), (.09, .76), (.078, .87), (.115, .905), (.12, .935), (.085, .955)],      # gourd
    [(.22, 0), (.33, .01), (.43, .07), (.47, .17), (.44, .29), (.34, .40), (.21, .48), (.145, .55), (.13, .66), (.135, .78), (.18, .83), (.185, .87), (.145, .90)],                    # onion
    [(.17, 0), (.18, .012), (.12, .03), (.05, .06), (.04, .10), (.06, .145), (.17, .20), (.27, .30), (.30, .41), (.26, .53), (.17, .63), (.095, .71), (.078, .80), (.082, .88), (.115, .91), (.118, .935), (.08, .955)],      # on a foot
    [(.18, 0), (.245, .012), (.275, .05), (.25, .13), (.19, .24), (.17, .32), (.20, .42), (.255, .52), (.26, .60), (.20, .70), (.11, .78), (.082, .84), (.085, .90), (.115, .925), (.118, .95), (.08, .97)],      # hourglass
    [(.10, 0), (.145, .012), (.168, .05), (.172, .30), (.165, .54), (.13, .67), (.078, .75), (.068, .87), (.10, .915), (.102, .94), (.07, .96)],                                    # reed
]


def bottle(k, p, kind=None, h=.2, liquid=None, glass=None, fill=.62, glow=.0, label=False, seg=12, flat=1., fat=1.):
    kind = int(k.r.integers(len(BOTTLES))) if kind is None else kind; prof = A(BOTTLES[kind]) * [h * fat * k.u(.95, 1.05), h]
    glass = k.pick(GLASSES) if glass is None else glass; liquid = k.pick(LIQUIDS) if liquid is None else liquid
    sq = (lambda P: P * [1, 1, flat]) if flat != 1. else None
    with k.at(p, yaw=k.u(0, 360)):
        with k.surface('glass'): k.lathe(np.vstack([[0, 0], prof]), 'glaze', seg, glass, squash=sq, flip=None)
        if fill:
            top = h * fill * .8; ys = np.r_[prof[prof[:, 1] < top][:, 1], top]; inner = np.interp(ys, prof[:, 1], prof[:, 0]) * .9
            k.lathe(np.vstack([[0, h * .015], np.c_[inner, np.maximum(ys, h * .015)], [0, top]]), 'glaze', max(8, seg - 2), liquid, squash=sq, emit=.10 + glow, gloss=.4)
        n_ = prof[-1, 0]; stopper(k, h * .955, n_ * .95, 0 if n_ > .024 else int(k.pick([0, 0, 1, 2, 3])), glass, k.pick([RED, PLUM, NIGHT, TEAL, HONEY]))
        if k.r.random() < .4:                                               # a twist of gold thread round the neck
            i = np.argmin(np.where(prof[:, 1] > h * .55, prof[:, 0], 9)); y, r_ = prof[i, 1], prof[i, 0] * 1.10
            for j in range(3): k.tube([(np.cos(t) * r_, y + (j - 1) * h * .014, np.sin(t) * r_ * flat) for t in np.linspace(0, 6.283, 17)], h * .008, 'metal', 6, n=22, tint=BRASS * 1.3, caps=False, flip=None)
        if label:
            r = np.interp(h * .24, prof[:, 1], prof[:, 0]) * 1.03; a = np.linspace(-.75, .75, 7); y = np.linspace(.13, .34, 3) * h
            rr = np.interp(y, prof[:, 1], prof[:, 0]) * 1.03
            P = np.stack([rr[:, None] * np.sin(a), np.broadcast_to(y[:, None], (3, 7)), rr[:, None] * np.cos(a) * flat], -1)
            k.add(P.reshape(-1, 3), quads(3, 7), np.stack(np.broadcast_arrays(a[None] * r, y[:, None]), -1).reshape(-1, 2), 'parchment', flip=False)


def jar(k, p, r=.07, h=.15, tint=CREAM, lid='cloth', band=None, seg=13):
    """A glazed crock: 'cloth' tied over it, 'wood' plug, or 'open' (filled)."""
    with k.at(p, yaw=k.u(0, 360)):
        T = np.tile(A(tint), (9, 1))
        if band is not None: T[4:6] = band
        k.lathe([(0, 0), (r * .8, 0), (r * .98, h * .14), (r * 1.03, h * .45), (r, h * .62), (r * .97, h * .74), (r * .78, h * .9), (r * .84, h), (r * .74, h * .985)], 'glaze', seg, T, wob=.012)
        if lid == 'cloth':
            a = np.linspace(0, 2 * np.pi, 25); fr = 1 + .10 * np.sin(a * 8 + k.u(0, 6)) + .04 * np.sin(a * 3)
            rings = [(0, 1.06, 0), (.6, 1.055, 0), (.88, 1.0, 0), (.86, .93, 0), (1.02, .84, 1), (1.12, .80, 1)]
            P = np.stack([np.stack([r * q * np.where(w, fr, 1) * np.cos(a), np.full(25, h * y) + w * .006 * np.sin(a * 8), r * q * np.where(w, fr, 1) * np.sin(a)], -1) for q, y, w in rings])
            k.add(P.reshape(-1, 3), quads(6, 25), P[..., [0, 2]].reshape(-1, 2) * 1.3, k.pick(['embroidery', 'linen', 'damask']), k.pick([ROSE, SAGE, NEUTRAL, SKY, HONEY]), flip=None, crease=85.)
            k.lathe([(r * .86, h * .925), (r * .90, h * .915), (r * .90, h * .935), (r * .86, h * .945)], 'linen', 14, (.42, .3, .2), flip=None)
        elif lid == 'wood':
            k.lathe([(0, h * .95), (r * .9, h * .96), (r * .95, h * 1.02), (r * .85, h * 1.08), (r * .2, h * 1.1), (r * .16, h * 1.16), (r * .24, h * 1.22), (0, h * 1.26)], 'wood', 14, wob=.02)
        else: k.lathe([(r * .76, h * .9), (r * .5, h * .95), (0, h * .97)], 'moss', 12, k.pick([(.5, .5, .4), ROSE, HONEY, LILAC]), flip=None)


def book(k, p, w=.035, h=.2, d=.14, tint=RED, spine=0, lean=0., yaw=0.):
    """Standing, its spine toward +Z, w along +X."""
    with k.at(p, yaw=yaw, roll=lean):
        c = .0032; n = 6; a = np.linspace(-np.pi / 2, np.pi / 2, n); sx = np.sin(a) * w / 2; sz = d / 2 + np.cos(a) * w * .22
        out = np.r_[[[-w / 2, -d / 2]], np.c_[sx, sz], [[w / 2, -d / 2]]]; inn = np.r_[[[w / 2 - c, -d / 2]], np.c_[sx[::-1] * (1 - 2 * c / w), sz[::-1] - c], [[-w / 2 + c, -d / 2]]]
        # the case: spine from the gilded sheet, boards in cloth
        P = np.stack([np.c_[sx, np.full(n, y), sz] for y in (0, h)]); su, sv = spine % 4, spine // 4
        uv = np.stack([np.stack(np.broadcast_arrays((su + .02 + .96 * (a / np.pi + .5)) / 4, np.full(n, (sv + (.995 if y == 0 else .005)) / 2)), -1) for y in (0, h)])
        k.add(P.reshape(-1, 3), quads(2, n), uv.reshape(-1, 2), 'spines', tint, flip=False)
        for sg in (-1, 1): k.block((sg * (w / 2 - c / 2), h / 2, -w * .02), (c, h, d - .004), 'leather', wear=0, tint=A(tint) * 1.02, r=c * .4, cross=0, step=1.)
        k.block((0, h / 2, -.004), (w - 2 * c, h - .012, d - .012), 'parchment', wear=0, tint=(.52, .5, .46), r=.001, cross=0, step=1.)


def books(k, p, width, h=(.16, .26), d=(.11, .16), pal=None, gap=.12, lean=True):
    """A row along +X from p, spines to +Z, with a gap or a leaning one here and there."""
    pal = pal or [RED, TEAL, PLUM, NIGHT, FERN, HONEY, ROSE, CREAM, CLAY, SAGE, INK]; x = 0
    while True:
        w = k.u(.018, .055)
        if x + w > width: break
        dd, hh = k.u(*d), k.u(*h)
        if lean and k.r.random() < .06 and x + hh * .3 < width:
            book(k, A(p) + [x + hh * .19 + w / 2, 0, dd * .0], w, hh, dd, k.pick(pal), int(k.r.integers(8)), lean=11); x += hh * .25 + w; continue
        book(k, A(p) + [x + w / 2, 0, k.u(-.008, .012)], w, hh, dd, A(k.pick(pal)) * k.u(.85, 1.1), int(k.r.integers(8)), lean=k.u(-.8, .8)); x += w + .0015
        if k.r.random() < gap * .3: x += k.u(.02, .06)


def stack(k, p, n=4, w=.24, yaw=0.):
    """Books lying in a pile."""
    y = 0
    for i in range(n):
        t = k.u(.022, .05); ww = w * (1 - i * .07) * k.u(.9, 1.05)
        with k.at(A(p) + [0, y + t / 2, 0], yaw=yaw + k.u(-18, 18), roll=-90): book(k, (0, -ww / 2, 0), t, ww, ww * .72, k.pick([RED, TEAL, PLUM, NIGHT, FERN, HONEY, ROSE]), int(k.r.integers(8)))
        y += t
    return y


def openbook(k, p, yaw=0., s=1., pitch=0.):
    """A big hand-written book lying open; its foot toward +Z."""
    with k.at(p, yaw=yaw, pitch=pitch, scale=s):
        W, D = .17, .25
        k.block((0, .006, 0), (2 * W + .02, .008, D + .02), 'leather', tint=TEAL, wear=.3, r=.003)
        x = np.linspace(-1, 1, 25); lift = .014 + .030 * np.abs(x) ** .35 * (1 - .75 * np.abs(x) ** 2.2); lift[12] = .013; z = np.linspace(-D / 2, D / 2, 9)
        top = np.stack([np.broadcast_to(x * W, (9, 25)), np.broadcast_to(lift, (9, 25)), np.broadcast_to(z[:, None], (9, 25))], -1)
        k.add(top.reshape(-1, 3), quads(9, 25), top[..., [0, 2]].reshape(-1, 2), 'parchment', (.54, .52, .48), flip=True)
        rim = np.r_[top[0], top[1:, -1], top[-1, -2::-1], top[-2:0:-1, 0]]; low = rim.copy(); low[:, 1] = .010; m = len(rim)
        k.add(np.vstack([rim, low]), quads(2, m, True), np.c_[np.tile(np.arange(m) * .02, 2), np.repeat([0, .02], m)], 'parchment', (.46, .42, .35), flip=None)
        g = np.random.default_rng(k.seed())
        for sg in (-1, 1):                                                   # lines of ink and a drawing
            for i in range(11):
                y0 = -D / 2 + .03 + i * .019; a, b = sg * W * .16, sg * W * (.86 if i % 4 else .6)
                if sg > 0 and 3 <= i <= 6: a = W * .56
                xs = np.linspace(a, b, 7); h = np.interp(xs / W, x, lift) + .0012
                P = np.stack([np.c_[xs, h, np.full(7, y0 - .0022)], np.c_[xs, h, np.full(7, y0 + .0022 * g.uniform(.4, 1))]]); k.add(P.reshape(-1, 3), quads(2, 7), P[..., [0, 2]].reshape(-1, 2), 'leather', (.20, .13, .12), flip=bool(sg > 0))
        k.leaves([(W * .32 + d * .4, .046, -.005) for d in (0, 0, 0)], [(.5, 0, .8), (-.5, 0, .8), (0, 0, -1)], [(0, 1, 0)] * 3, .035, .018, FERN, bend=.0, sway=0)


def quill(k, tint):
    """A long feather standing on its nib (the origin), leaning back."""
    c = spline([(0, 0, 0), (.006, .06, -.012), (.020, .16, -.034), (.052, .27, -.050)], 22); k.tube(c, np.linspace(.0026, .0012, 22), 'parchment', 6, n=22, tint=(.56, .53, .46))
    t = unit(np.gradient(c, axis=0)); i = np.arange(6, 22).repeat(2); sd = np.tile([-1, 1], 16); u = (i - 6) / 15.; side = unit(np.cross(t[i], [0, .2, 1.])) * sd[:, None]
    L = .058 * np.sin(np.pi * np.clip(u * .82 + .16, 0, 1)) ** .6 * np.where(sd < 0, 1., .72) + .006
    k.leaves(c[i], side + t[i] * 1.15, np.cross(side, t[i]) * sd[:, None], L, .021, tint, 'petal', bend=.10, fold=.08, sway=.1, rows=4)


def floats(k, name, at, n, r, tints=None):
    """Candles that hang in the air on nothing at all."""
    with k.group(name, at):
        for i in range(n):
            a = i * 2.4 + k.u(-.3, .3); q = r * np.sqrt((i + .5) / n); c = A(at) + [np.cos(a) * q, k.u(-.28, .28), np.sin(a) * q]; h = k.u(.12, .24)
            candle(k, c, h, k.u(.024, .032)); k.lamp(c + [0, h + .05, 0], (1., .72, .42), 3.2, size=.04)
            for j in range(4): k.ball(c + [np.cos(j * 1.7) * .02, -.012 - .012 * j, np.sin(j * 1.7) * .02], .009 - .0015 * j, 'wax', 1, (.56, .53, .47))


def vine(k, pts, L=.05, W=.042, tint=FERN, gap=.028, r=.004, buds=0, bud=BLUSH, glow=.7, droop=.35, magic=True, n=4):
    """Ivy along a path, with small flowers of light."""
    k.sprig(pts, L, W, tint, gap, r, stem=(.45, .42, .4), droop=droop)
    if buds:
        C = spline(A(pts), buds + 2)[1:-1]
        for c in C:
            d = unit(k.r.normal(size=3) * [1, .5, 1] + [0, .2, .4]); k.bloom(c + d * .02, d, k.u(.016, .026), bud, 5, HONEY, emit=glow, rows=2)


def bouquet(k, p, r=.09, h=.22, n=9, tints=None, leaf=FERN):
    """Stems fanning up from p."""
    tints = tints or [ROSE, BLUSH, HONEY, LILAC, SKY, CREAM]
    for i in range(n):
        a = i * 2.4 + k.u(-.3, .3); q = r * np.sqrt((i + .5) / n); d = A(np.cos(a) * q, 0, np.sin(a) * q); top = A(p) + d + [0, h * k.u(.72, 1.05) * (1 - .2 * q / r), 0]
        k.sprig([A(p) + d * .15, A(p) + d * .5 + [0, h * .5, 0], top], h * .22, h * .07, leaf, h * .16, .0022)
        kind = k.r.random(); t = k.pick(tints); f = unit(d / r * .8 + [0, .9, 0] + k.r.normal(size=3) * .12)
        if kind < .55: k.bloom(top, f, k.u(.022, .036), t, int(k.r.integers(5, 8)), HONEY if k.r.random() < .7 else CREAM, layers=int(k.r.integers(1, 3)))
        elif kind < .8:                                                     # a spike of bells
            m = 14; y = np.linspace(-.075, .01, m); an = np.arange(m) * 2.4; dd = np.c_[np.cos(an), np.full(m, .3), np.sin(an)]; k.leaves(top + np.c_[np.zeros(m), y, np.zeros(m)], dd, np.c_[np.zeros(m), np.ones(m), np.zeros(m)], np.linspace(.02, .010, m), .013, t, 'petal', rows=2)
        else:
            m = 12; pts = top + k.r.normal(size=(m, 3)) * [.018, .010, .018]; k.leaves(pts, k.r.normal(size=(m, 3)) + [0, 1, 0], k.r.normal(size=(m, 3)), .014, .012, t, 'petal', rows=2)


def pot(k, p, r=.08, h=.13, tint=CLAY, plant='fern', mat='glaze', band=None, size=1.):
    """A plant in a pot."""
    with k.at(p, yaw=k.u(0, 360)):
        T = np.tile(A(tint), (8, 1))
        if band is not None: T[2] = band
        k.lathe([(0, 0), (r * .68, 0), (r * .86, h * .45), (r * .96, h * .82), (r * 1.1, h * .84), (r * 1.1, h), (r * .95, h), (r * .92, h * .88)], mat, 16, T, wob=.015)
        k.lathe([(r * .94, h * .86), (r * .5, h * .92), (0, h * .94)], 'moss', 10, (.42, .36, .25), flip=None)
        o = A(0, h * .9, 0); s = size
        if plant == 'fern':
            for i in range(13):
                a = i * 2.4; l = s * k.u(.20, .34); d = A(np.cos(a), 0, np.sin(a)); e = k.u(.45, 1.); k.sprig([o + d * r * .2, o + d * l * .45 + [0, l * .62 * e, 0], o + d * l * .95 + [0, l * .30 * e, 0]], l * .23, l * .075, k.pick([FERN, MOSS, A(FERN) * 1.15]), l * .085, .0022, droop=.1)
        elif plant == 'lavender':
            for i in range(20):
                a = i * 2.4; q = r * .8 * np.sqrt(i / 20); d = A(np.cos(a), 0, np.sin(a)); l = s * k.u(.2, .32); top = o + d * (q + l * .32) + [0, l, 0]
                k.tube([o + d * q, o + d * (q + l * .1) + [0, l * .5, 0], top], .0018, 'leaf', 3, n=4, tint=SAGE, caps=False, flip=None); m = 10; an = np.arange(m) * 2.4
                k.leaves(top + np.c_[np.zeros(m), np.linspace(-.05, .012, m), np.zeros(m)] * s, np.c_[np.cos(an), np.full(m, .6), np.sin(an)], np.tile([0, 1, 0.], (m, 1)), .013, .011, k.pick([LILAC, PLUM * 1.2, LILAC * 1.05]), 'petal', rows=2)
            m = 34; a = np.arange(m) * 2.4; k.leaves(np.tile(o, (m, 1)) + np.c_[np.cos(a), a * 0, np.sin(a)] * r * .5, np.c_[np.cos(a), k.r.uniform(.8, 2.4, m), np.sin(a)], np.c_[-np.cos(a), a * 0 + .5, -np.sin(a)], s * k.r.uniform(.07, .13, m), .009, SAGE)
        elif plant == 'trail':
            for i in range(9):
                a = i * 2.4; d = A(np.cos(a), 0, np.sin(a)); l = s * k.u(.25, .7); k.sprig([o + d * r * .3, o + d * r * 1.15 + [0, .05, 0], o + d * r * 1.35 - [0, l * .4, 0], o + d * r * 1.2 - [0, l, 0]], .045, .040, A(k.pick([FERN, MOSS])) * k.u(.9, 1.2), .034, .002, droop=.5)
            m = 26; a = np.arange(m) * 2.4; k.leaves(o + np.c_[np.cos(a), a * 0, np.sin(a)] * r * .6, np.c_[np.cos(a), k.r.uniform(.4, 1.5, m), np.sin(a)], np.tile([0, 1., 0], (m, 1)), .055, .05, FERN)
        elif plant == 'daisies':
            m = 30; a = np.arange(m) * 2.4; k.leaves(o + np.c_[np.cos(a), a * 0, np.sin(a)] * r * .6, np.c_[np.cos(a), k.r.uniform(.4, 1.8, m), np.sin(a)], np.tile([0, 1., 0], (m, 1)), .08 * s, .028, FERN)
            for i in range(9): a = i * 2.4; l = s * k.u(.13, .22); q = r * np.sqrt(i / 9); top = o + A(np.cos(a) * q * 1.4, l, np.sin(a) * q * 1.4); k.tube([o, top], .002, 'leaf', 3, n=3, tint=FERN, caps=False, flip=None); k.bloom(top, A(np.cos(a) * .6, 1, np.sin(a) * .6), .034, k.pick([CREAM, BLUSH]), 9, HONEY, cup=.1)
        elif plant == 'broad':
            for i in range(10):
                a = i * 2.4; l = s * k.u(.2, .38); d = A(np.cos(a), 0, np.sin(a)); top = o + d * l * .5 + [0, l * .8, 0]; k.tube([o, o + d * l * .2 + [0, l * .5, 0], top], .004, 'leaf', 5, n=5, tint=FERN * .9, caps=False, flip=None)
                k.leaves([top], [d + [0, .1, 0]], [A(0, 1, 0) - d * .2], l * .62, l * .46, FERN * k.u(.85, 1.15), rows=4, bend=.35, fold=.2)
        elif plant == 'succulent':
            for l in range(5):
                m = 5 + 2 * (4 - l); a = np.arange(m) * 2 * np.pi / m + l * .5; k.leaves(np.tile(o + [0, .012 * l, 0], (m, 1)), np.c_[np.cos(a), np.full(m, .25 + l * .5), np.sin(a)], np.tile([0, 1., 0], (m, 1)), r * (1.15 - .17 * l) * s, r * .5 * s, lerp(SAGE, ROSE, l / 6), 'petal', bend=-.2, sway=.05)
        elif plant == 'moonflower':
            for i in range(7):
                a = i * 2.4; l = s * k.u(.2, .42); d = A(np.cos(a), 0, np.sin(a)); top = o + d * l * .35 + [0, l, 0]; k.sprig([o, o + d * l * .1 + [0, l * .5, 0], top], .07 * s, .035 * s, TEAL, .06, .0028); k.bloom(top, d + [0, .7, 0], .05 * s, (.50, .56, .62), 6, HONEY, cup=.7, emit=.55)


def mushroom(k, p, h=.08, r=None, tint=RED, glow=0., lean=0., spots=True):
    r = r or h * .55
    with k.at(p, yaw=k.u(0, 360), roll=lean):
        k.lathe([(0, -h * .1), (r * .34, -h * .1), (r * .26, h * .15), (r * .19, h * .5), (r * .2, h * .74), (0, h * .74)], 'wax', 9, (.52, .49, .44), wob=.05, emit=glow * .25)
        k.lathe([(r * .18, h * .74), (r * .6, h * .69), (r * .97, h * .60), (r * 1.02, h * .635), (r * .93, h * .78), (r * .62, h * .95), (r * .28, h * 1.03), (0, h * 1.04)], 'leather', 15, np.vstack([np.tile(BLUSH, (3, 1)), np.tile(tint, (5, 1))]), wob=.03, emit=np.repeat([glow] * 3 + [glow * .45] * 5, 16))
        if spots:
            for i in range(8):
                a = i * 2.4; q = .25 + .6 * (i / 8); y = np.interp(q, [.28, .62, .93], [1.03, .95, .78]) * h; k.ball((np.cos(a) * r * q, y, np.sin(a) * r * q), (r * .12, r * .05, r * .12), 'wax', 1, (.54, .52, .48), emit=glow * .5)


def mossy(k, pts, r=.05, n=8, tint=(.5, .5, .5), flat=.4):
    """Cushions of moss scattered along a path."""
    for c in spline(A(pts), n): k.ball(c + k.r.normal(size=3) * [r * .5, 0, r * .5], A(1, flat, 1) * r * k.u(.6, 1.3), 'moss', 2, A(tint) * k.u(.85, 1.1), lump=.16, f=5)


def crystal(k, p, h=.12, tint=LILAC, n=4, glow=.45):
    for i in range(n):
        a = i * 2.4; hh = h * (1 - .13 * i) * k.u(.8, 1.1); r = hh * .16
        with k.at(A(p) + A(np.cos(a), 0, np.sin(a)) * h * .10 * i, yaw=k.u(0, 60), pitch=np.sin(a) * 9 * i, roll=-np.cos(a) * 9 * i): k.lathe([(0, -.01), (r * .8, -.01), (r, hh * .12), (r * .94, hh * .74), (0, hh)], 'glaze', 6, tint, crease=12., emit=glow, wob=.05)


def herbs(k, p, l=.34, kind=0):
    """A bundle hung head down from p, tied with twine."""
    t = [LILAC, FERN, ROSE, HONEY, SAGE, CREAM][kind % 6]; g = k.r
    for i in range(12):
        a = i * 2.4; q = l * .28 * np.sqrt(i / 12) + .01; d = A(np.cos(a), 0, np.sin(a)); end = A(p) + d * q - [0, l * g.uniform(.8, 1.05), 0]
        k.sprig([A(p) + d * .008 + [0, .04, 0], A(p) + d * .012 - [0, .05, 0], A(p) + d * q * .6 - [0, l * .5, 0], end], l * .15, l * .06, [SAGE, FERN, MOSS][(i + kind) % 3] * g.uniform(.85, 1.1), l * .10, .0018, droop=.3)
        if kind % 6 != 1:
            m = 9; k.leaves(end + g.normal(size=(m, 3)) * [.010, .022, .010], g.normal(size=(m, 3)) * .5 + [0, -1, 0] + d * .5, g.normal(size=(m, 3)), .018, .015, A(t) * g.uniform(.85, 1.1), 'petal', rows=2)
    k.lathe([(0, .0), (.02, .0), (.021, .012), (.02, .024), (0, .024)], 'linen', 9, (.45, .33, .2)) if False else None
    with k.at(A(p) - [0, .03, 0]): k.lathe([(.014, 0), (.020, .004), (.021, .012), (.020, .020), (.014, .024)], 'linen', 9, (.5, .28, .26), flip=None)
    k.tube([A(p) + [0, .03, 0], A(p) + [0, .10, 0]], .003, 'linen', 4, n=2, tint=(.42, .32, .2))


def lantern(k, p, s=1., tint=BRASS, lit=True, color=(1, .66, .32), power=5., chain=0.):
    """A little glass house for a candle, standing on p."""
    with k.at(p, scale=s, yaw=k.u(0, 60)):
        k.lathe([(0, 0), (.07, 0), (.078, .012), (.066, .024), (.056, .03), (0, .03)], 'metal', 12, tint)
        with k.surface('glass'): k.lathe([(.050, .03), (.062, .07), (.062, .14), (.046, .185)], 'glaze', 12, hexc('f7e2b8'), flip=None)
        k.lathe([(.05, .18), (.072, .184), (.074, .194), (.05, .218), (.026, .245), (.012, .252), (.012, .268), (0, .272)], 'metal', 12, tint, flip=None)
        for i in range(6): a = i * np.pi / 3; c, q = np.cos(a), np.sin(a); k.tube([(c * .054, .025, q * .054), (c * .066, .07, q * .066), (c * .066, .14, q * .066), (c * .050, .188, q * .050)], .0032, 'metal', 4, tint=tint, n=6)
        k.tube([(np.cos(t) * .022, .29 + np.sin(t) * .022, 0) for t in np.linspace(0, 6.283, 11)], .003, 'metal', 4, tint=tint, n=12)
        if chain:
            for i in range(int(chain / s / .035)): y = .315 + i * .035; f = i % 2; k.tube([(np.cos(t) * .009 * (1 - f), y + np.sin(t) * .02, np.cos(t) * .009 * f) for t in np.linspace(0, 6.283, 9)], .0026, 'metal', 4, tint=tint, n=9, caps=False, flip=None)
        candle(k, (0, .03, 0), .06, .018, lit)
        if lit: k.lamp((0, .13, 0), color, power, size=.04 * s)


def picture(k, c, w, h, idx, yaw=0., mat='walnut', tint=None, style=0, crop=.5, deep=.03, tilt=2.):
    """A framed painting hung flat on a wall that faces +Z (turn with yaw). idx: which painting (0..11)."""
    with k.at(c, yaw=yaw, pitch=-0., roll=k.u(-tilt, tilt) * .4):
        f = .055 + .012 * (style % 2); tn = tint if tint is not None else [NEUTRAL, GOLD, CREAM, ROSE][style % 4]; m = mat if tint is None else 'paint'
        sec = A([(-f * .5, 0), (-f * .5, deep * .55), (-f * .32, deep * .95), (-f * .12, deep * .7), (f * .08, deep * .75), (f * .28, deep), (f * .5, deep * .72), (f * .5, 0)])
        W, H = w / 2 + f / 2, h / 2 + f / 2; pts = A([(-W, -H), (W, -H), (W, H), (-W, H)])
        for i in range(4):
            a, b = pts[i], pts[(i + 1) % 4]; t = unit(b - a); o = A(t[1], -t[0]); n = 8; ln = np.linspace(0, 1, n)
            P = np.zeros((n, len(sec), 3)); wo = 1 + .10 * smooth1(ln * 4 + i, k.seed(), 2.)
            for j, (u, z) in enumerate(sec):
                p = a + (b - a) * ln[:, None] + o * u + t * (u * lerp(-1, 1, ln))[:, None]; P[:, j] = np.c_[p, z * wo]
            per = np.r_[0, np.cumsum(np.linalg.norm(np.diff(sec, axis=0), axis=1))]; UV = np.stack(np.broadcast_arrays(per[None], ln[:, None] * np.linalg.norm(b - a)), -1)
            k.add(P.reshape(-1, 3), quads(n, len(sec)), UV.reshape(-1, 2), m, tn, flip=False, crease=35.)
        for q in pts: k.ball((q[0], q[1], deep * .9), (.017, .017, .010), 'metal' if style % 2 == 0 else m, 1, BRASS if style % 2 == 0 else tn)
        ar = w / h; cu, cv = 1 / 3, 1 / 4; full = 16 / 9; du, dv = (cu * .96 * ar / full, cv * .96) if ar < full else (cu * .96, cv * .96 * full / ar)
        u0 = (idx % 3) * cu + cu * .02 + (cu * .96 - du) * crop; v0 = (idx // 3) * cv + cv * .02 + (cv * .96 - dv) * .5; g = np.linspace(0, 1, 7)
        P = np.stack([np.stack([(g - .5) * w, np.full(7, (.5 - y) * h), np.full(7, .008)], -1) for y in g]); UV = np.stack([np.stack([u0 + g * du, np.full(7, v0 + y * dv)], -1) for y in g])
        with k.surface('picture'): k.add(P.reshape(-1, 3), quads(7, 7), UV.reshape(-1, 2), 'petal', flip=True)


def basket(k, p, r=.14, h=.16, fill='flowers', handle=True, squash=1.):
    with k.at(p, yaw=k.u(0, 180)):
        k.lathe([(0, .004), (r * .78, 0), (r * .92, h * .4), (r, h * .95), (r * .93, h * .95), (r * .84, h * .4), (r * .7, .03), (0, .03)], 'wicker', 20, wob=.02, squash=lambda P: P * [1, 1, squash])
        a = np.linspace(0, 6.283, 25); k.tube(np.c_[np.cos(a) * r * .97, h * .95 + .004 * np.sin(a * 12), np.sin(a) * r * .97 * squash], .011, 'wicker', 6, n=36, tint=(.44, .4, .36), caps=False, flip=None)
        if handle: k.tube([(-r * .97, h * .9, 0), (-r * .8, h * 1.7, 0), (0, h * 2.2, 0), (r * .8, h * 1.7, 0), (r * .97, h * .9, 0)], .009, 'wicker', 6, n=18, tint=(.44, .4, .36))
        if fill == 'flowers': bouquet(k, (0, h * .5, 0), r * .9, h * 1.2, 14)
        elif fill == 'apples':
            for i in range(12): a = i * 2.4; q = r * .72 * np.sqrt(i / 12); k.ball((np.cos(a) * q, h * (.98 - .25 * q / r), np.sin(a) * q * squash), r * .24, 'glaze', 2, k.pick([RED, A(RED) * 1.1, HONEY, FERN]), lump=.05)
        elif fill == 'mushrooms':
            for i in range(11): a = i * 2.4; q = r * .7 * np.sqrt(i / 11); mushroom(k, (np.cos(a) * q, h * .7, np.sin(a) * q * squash), k.u(.06, .10), tint=k.pick([RED, CLAY, HONEY, BLUSH]), lean=k.u(-25, 25))
        elif fill == 'wool':
            for i in range(7): a = i * 2.4; q = r * .58 * np.sqrt(i / 7); k.ball((np.cos(a) * q, h * .82 + .02 * (i % 2), np.sin(a) * q * squash), r * .34, 'knit', 2, k.pick([ROSE, SAGE, LILAC, HONEY, SKY]), lump=.04)
        elif fill == 'bread':
            for i in range(4):
                with k.at((k.u(-.3, .3) * r, h * (.85 + .1 * i / 4), k.u(-.3, .3) * r), yaw=i * 50): k.ball((0, 0, 0), (r * .72, r * .28, r * .3), 'fleece', 2, (.44, .30, .16), lump=.06)


def rug(k, c, w, l, mat='runner', yaw=0., th=.012, round_=False, tint=NEUTRAL, fringe=True, ground=None):
    """Lies on the floor with a soft ripple. round_: w is its diameter."""
    sd = k.seed()
    with k.at(c, yaw=yaw):
        if round_:
            R, a = np.linspace(0, 1, 13), np.linspace(0, 2 * np.pi, 49); q = 1 + .012 * smooth1(np.cos(a) * 3, sd, 2) + .012 * smooth1(np.sin(a) * 3, sd + 1, 2)
            X, Z = np.outer(R, np.cos(a) * q) * w / 2, np.outer(R, np.sin(a) * q) * w / 2; UV = np.stack([.5 + .49 * np.outer(R, np.cos(a)), .5 + .49 * np.outer(R, np.sin(a))], -1)
        else:
            nx, nz = max(4, int(w / .09)), max(4, int(l / .10)); x, z = np.linspace(-.5, .5, nx), np.linspace(-.5, .5, nz); X, Z = np.meshgrid(x, z)
            UV = np.stack([X + .5, Z * round(l / w * .55 + .5) if mat == 'runner' else Z + .5], -1); X = X * w * (1 + .015 * smooth1(Z * l, sd, 2)); Z = Z * l + .010 * smooth1(X * 5, sd + 1)
        yy = th + .5 * th * (noise3(np.stack([X, X * 0, Z], -1).reshape(-1, 3), sd, 5.).reshape(X.shape) + 1); P = np.stack([X, yy, Z], -1); s0 = SCALE[mat]
        n, m = X.shape; k.add(P.reshape(-1, 3), quads(n, m), UV.reshape(-1, 2), mat, tint, flip=not round_, shift=False)
        rim = P[-1] if round_ else np.r_[P[0], P[1:, -1], P[-1, -2::-1], P[-2::-1, 0]]; low = rim * [1.004, 0, 1.004]
        k.add(np.vstack([rim, low]), quads(2, len(rim)), np.vstack([np.c_[np.full(len(rim), .02), np.linspace(0, 1, len(rim))]] * 2), 'linen', (.36, .28, .24), flip=None if False else (not round_)); 
        if fringe:
            if round_: E = [(P[-1, i % 48 if False else i], A(np.cos(a[i]), 0, np.sin(a[i]))) for i in range(48)]
            else: E = [(P[e, j] * (1 - f) + P[e, j + 1] * f, A(0, 0, -1 if e == 0 else 1)) for e in (0, -1) for j in range(m - 1) for f in (.1, .45, .8)]
            c0 = A([e[0] for e in E]); d = A([e[1] for e in E]) + k.r.normal(size=(len(E), 3)) * [.25, 0, .25]; c0[:, 1] = th * .8; k.leaves(c0, d, np.tile([0, 1., 0], (len(E), 1)), .055, .016, (.46, .40, .32), 'petal', bend=.18, fold=0, sway=0)


def stool(k, p, h=.45, r=.17, cushion=ROSE, legs=3):
    with k.at(p, yaw=k.u(0, 360)):
        k.lathe([(0, h - .05), (r * .92, h - .05), (r * 1.02, h - .03), (r, h - .008), (r * .9, h), (0, h)], 'wood', 20, wob=.03)
        for i in range(legs):
            a = i * 2 * np.pi / legs; d = A(np.cos(a), 0, np.sin(a)); k.tube([d * r * .62 + [0, h - .04, 0], d * r * .84 + [0, h * .5, 0], d * r * 1.05], [.019, .024, .017], 'walnut', 8, rough=.05)
            e = A(np.cos(a + 2 * np.pi / legs), 0, np.sin(a + 2 * np.pi / legs)); k.tube([d * r * .92 + [0, h * .33, 0], e * r * .92 + [0, h * .33, 0]], .010, 'walnut', 6, rough=.05)
        if cushion is not None: k.lathe([(0, h), (r * .9, h + .002), (r * 1.0, h + .025), (r * .86, h + .048), (r * .4, h + .056), (.012, h + .046), (0, h + .046)], 'embroidery', 20, cushion, wob=.03, crease=80.)


def teacup(k, p, tint=CREAM, band=ROSE, s=1.):
    with k.at(p, yaw=k.u(0, 360), scale=s):
        T = np.tile(A(tint), (8, 1)); T[4] = band
        k.lathe([(0, 0), (.04, .002), (.068, .012), (.066, .016), (.04, .008), (0, .008)], 'glaze', 18, tint, wob=.01)
        k.lathe([(0, .010), (.02, .010), (.022, .016), (.034, .030), (.041, .058), (.043, .064), (.039, .062), (.030, .030)], 'glaze', 18, T); k.lathe([(.038, .053), (0, .054)], 'glaze', 12, (.34, .16, .06), flip=None)
        k.tube([(.040, .054, 0), (.060, .054, 0), (.062, .034, 0), (.036, .026, 0)], .0042, 'glaze', 6, n=9, tint=tint)


def teapot(k, p, tint=SKY, band=CREAM, s=1., yaw=0.):
    """Spout toward +X."""
    with k.at(p, yaw=yaw, scale=s):
        T = np.tile(A(tint), (9, 1)); T[3:5] = lerp(A(tint), A(band), .85)
        k.lathe([(0, 0), (.05, 0), (.054, .008), (.082, .035), (.092, .068), (.084, .100), (.056, .124), (.044, .130), (0, .130)], 'glaze', 22, T, wob=.01)
        k.lathe([(0, .130), (.046, .130), (.046, .136), (.028, .148), (.008, .152), (.008, .158), (.015, .168), (.010, .178), (0, .180)], 'glaze', 16, tint)
        k.tube([(.078, .048, 0), (.115, .062, 0), (.128, .10, 0), (.150, .128, 0)], [.022, .015, .011, .009], 'glaze', 9, n=11, tint=tint); k.tube([(-.070, .108, 0), (-.125, .116, 0), (-.132, .070, 0), (-.082, .044, 0)], .0075, 'glaze', 7, n=12, tint=tint)
        for i in range(5): a = -.9 + i * .45; k.bloom((np.sin(a) * .093, .068, np.cos(a) * .093), (np.sin(a), 0, np.cos(a)), .015, ROSE if i % 2 else HONEY, 5, CREAM, cup=.05, sway=0, rows=2)


def shelfboard(k, a, b, depth, t=.035, mat='wood', brackets=2, up=(0, 1, 0), live=True, tint=None):
    """A wall shelf from a to b (left to right seen from the room), its back at a..b, coming out `depth` along their right hand."""
    a, b = A(a), A(b); T = unit(b - a); out = np.cross(T, [0, 1, 0]); m = out * depth / 2
    k.board(a + m, b + m, depth, t, mat, wear=1.6 if live else 1., tint=tint)
    for i in range(brackets):
        q = a + (b - a) * ((i + .5) / brackets if brackets > 1 else .5) - [0, t / 2, 0]; h = depth * .95
        k.tube([q - [0, h, 0] + out * .012, q - [0, h * .55, 0] + out * depth * .10, q - [0, h * .18, 0] + out * depth * .45, q + out * depth * .86 - [0, .004, 0]], [.014, .017, .015, .011], 'walnut', 7, rough=.08, n=9)
