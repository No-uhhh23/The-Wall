"""The shop floor of Moss & Wildflower: a cauldron in the hollow of a living tree,
potion wall, counter, customers' nook, stair."""
from shell import *

R = Room(4.4, 3.65, 41, FLOOR, CEIL)
STAIR = dict(x0=3.0, x1=4.4, foot=2.75, top=-3.05)
BREW = A(-3.70, .92, -1.05)          # middle of the brew's surface
LIVE = (.5, .47, .42)


def rounder(p, n=2):
    """The same outline with its corners cut n times over."""
    p = A(p)
    for _ in range(n): p = np.vstack([p[:1], np.stack([.75 * p[:-1] + .25 * p[1:], .25 * p[:-1] + .75 * p[1:]], 1).reshape(-1, 2), p[-1:]])
    return p



def holes(side, windows=GROUND_WINDOWS, wy=GWY, size=WIN[0], doors=True, grow=(.09, .08)):
    H = [(u - size[0] / 2 - grow[0], u + size[0] / 2 + grow[0], wy - size[1] / 2 - grow[1], wy + size[1] / 2 + grow[1]) for s, u in windows if s == side]
    if doors and side in ('front', 'back'): H.append((-DW / 2, DW / 2, FLOOR, DH))
    return H


def shell(k):
    blush = A(.515, .478, .455)
    tone = lambda V: np.clip(blush * (1 - .10 * np.clip(1.1 - V[:, 1:2], 0, 1)) * (1 + .03 * noise3(V, 4, 1.5)[:, None]), 0, 1)
    for s in ('front', 'back', 'left', 'right'): R.wall(k, s, holes(s), 'plaster', tone)
    k.block((0, FLOOR - .035, 0), (8.9, .02, 7.4), 'walnut', wear=0, tint=(.12, .12, .12), step=2., cross=0)
    apron = (-4.40, -2.95, -2.02, -.10)
    floorboards(k, -4.42, 4.42, -3.68, 3.68, FLOOR, 'wood', holes=[apron], tint=(.55, .53, .52))
    X, Z = np.meshgrid(np.linspace(apron[0], apron[1], 16), np.linspace(apron[2], apron[3], 21)); V = np.stack([X, X * 0 + FLOOR - .004 + .004 * noise3(np.stack([X, X * 0, Z], -1).reshape(-1, 3), 9, 5.).reshape(X.shape), Z], -1)
    k.add(V.reshape(-1, 3), quads(21, 16), V[..., [0, 2]].reshape(-1, 2), 'tiles', flip=True)
    k.board((apron[1], FLOOR - .008, apron[2] - .03), (apron[1], FLOOR - .008, apron[3] + .03), .075, .036, 'walnut'); [k.board((apron[0], FLOOR - .008, z), (apron[1] + .03, FLOOR - .008, z), .075, .036, 'walnut') for z in (apron[2] - .03, apron[3] + .03)]
    for x, z0, z1 in ((0, 3.62, 4.02), (0, -4.02, -3.62)):                       # worn sills through the doorways
        k.board((-DW / 2, FLOOR - .02, (z0 + z1) / 2), (DW / 2, FLOOR - .02, (z0 + z1) / 2), z1 - z0, .06, 'walnut', wear=1.6)
    windows(k, GROUND_WINDOWS, GWY, WIN[0], R, HW, HD)
    wainscot(k)
    doors(k)


def windows(k, spec, wy, size, room, hw, hd, tint=(.52, .5, .47)):
    for i, (s, u) in enumerate(spec):
        c = {'front': (u, wy, hd), 'back': (u, wy, -hd), 'left': (-hw, wy, u), 'right': (hw, wy, u)}[s]
        with k.at(c, yaw=room.yaw(s)):
            d = (hd - room.hd) if s in ('front', 'back') else (hw - room.hw)
            window(k, *size, motif=i); reveal(k, *size, size[0] + .19, size[1] + .17, d + .03, tint=(.54, .52, .49)); casing(k, size[0] + .16, size[1] + .14, d + .055, 'wood', tint)
            k.lamp((0, 0, .02), (1, 1, 1), size[0] * size[1], kind='sky:%s:%.2f:%.2f' % (s, *size))


def wainscot(k, sage=A(.40, .46, .39)):
    """Painted boards round the lower walls, each cut by hand, under a carved rail."""
    runs = {'front': [(-4.36, -DW / 2 - .14), (DW / 2 + .14, 4.36)], 'back': [(-4.36, -2.62), (DW / 2 + .14, 2.95)], 'left': [(1.0, 3.62), (-3.62, -2.95)], 'right': [(2.85, 3.62)]}
    for s, rr in runs.items():
        o = R.inward(s)
        for a, b in rr:
            u = a
            while u < b - .02:
                w = min(k.u(.13, .21), b - u); w = b - u if b - u - w < .06 else w; q = R.pt(s, [u + w / 2] * 2, [FLOOR, FLOOR + 1.0], .012)
                k.board(q[0], q[1] - [0, k.u(0, .02), 0], w - .005, .024, 'paint', up=o, wear=1.2, tint=sage * k.u(.9, 1.1), step=.32, cross=0, back=False); u += w
            for y, h, t, off in ((FLOOR + 1.02, .075, .05, .024), (FLOOR + .06, .13, .035, .034)):
                q = R.pt(s, [a, b], [y, y], off); k.board(q[0], q[1], h, t, 'wood', up=o, wear=1.5, step=.16, tint=(.5, .46, .42))


def doors(k):
    """Round-shouldered doorways and their carved leaves, folded back out of the way."""
    for side, z, out in (('front', HD, 1), ('back', -HD, -1)):
        with k.at((0, 0, z), yaw=180 if side == 'front' else 0):                      # +Z into the room
            for sx in (-1, 1): k.board((sx * (DW / 2 + .07), FLOOR, .40), (sx * (DW / 2 + .07), DH - .35, .40), .16, .06, 'wood', up=(0, 0, 1), wear=2., tint=LIVE); k.board((sx * (DW / 2 - .03), FLOOR, .18), (sx * (DW / 2 - .03), DH, .18), .40, .05, 'walnut', up=(sx, 0, 0), wear=1.2)
            x = np.linspace(-DW / 2 - .15, DW / 2 + .15, 25); y = DH - .35 + .55 * np.sqrt(np.clip(1 - (x / (DW / 2 + .16)) ** 2, 0, 1)); C = np.c_[x, y, np.full(25, .405)]
            k.sweep(C, A([(-.085, -.03), (.085, -.03), (.085, .028), (0, .042), (-.085, .028)]), 'wood', (0, 0, 1), LIVE, crease=40.)
            xi = np.linspace(-DW / 2, DW / 2, 21); lo = DH - .42 + .50 * np.sqrt(np.clip(1 - (xi / (DW / 2)) ** 2, 0, 1)) - .10; lo = np.minimum(lo, DH - .02)       # soffit in the corners
            for zz, fl in ((.36, False), (.06, True)): P = np.stack([np.c_[xi, lo, np.full(21, zz)], np.c_[xi, np.full(21, DH + .02), np.full(21, zz)]]); k.add(P.reshape(-1, 3), quads(2, 21), P[..., :2].reshape(-1, 2), 'plaster', (.5, .47, .45), flip=fl)
            P = np.stack([np.c_[xi, lo, np.full(21, .06)], np.c_[xi, lo, np.full(21, .36)]]); k.add(P.reshape(-1, 3), quads(2, 21), P[..., [0, 2]].reshape(-1, 2), 'walnut', flip=False)
            k.lamp((0, 1.35, .1), (1, 1, 1), DW * 2.4, kind='sky:%s:%.2f:%.2f' % (side, DW - .1, 2.5))
    leaf = lambda d, px: None
    for sx in (-1, 1):
        with k.at((sx * (DW / 2 + .02), FLOOR + .018, 3.585), yaw=180 + sx * 4), k.group('DoorFront' + 'L R'[sx + 1], (0, 0, 0)): door_leaf(k, .966, 2.67, -sx, lip=sx > 0)
        with k.at((sx * (DW / 2 + .02), FLOOR + .018, -HD - .07), yaw=180 - sx * 6), k.group('DoorBack' + 'L R'[sx + 1], (0, 0, 0)): door_leaf(k, .966, 2.67, -sx, lip=sx > 0)


def door_leaf(k, w, h, sx, lip=False):
    """Hinge at the origin, reaching out along sx; half of a round-headed pair, painted on both faces.
    lip: carries the rounded strip that covers the gap between the two."""
    rise = .44; top = lambda x: h - rise * (1 - np.sqrt(np.clip(1 - ((w - x) / w) ** 2, 0, 1))); e = [.02, .10, .22, .40, .59, .78, w]; n = len(e) - 1
    for i in range(n):                                                          # boards that overlap a little, so that no light shows between
        a, b = e[i], e[i + 1]; m = (a + b) / 2; hh = float(top(a) + top(b)) / 2 - .032
        k.board((sx * m, 0, 0), (sx * m, hh, 0), b - a - .003, .042, 'paint', up=(0, 0, 1), wear=1.0, tint=A(TEAL) * k.u(.96, 1.1), step=.25)
        if i: k.board((sx * a, .05, 0), (sx * a, float(top(a)) - .06, 0), .05, .012, 'paint', up=(0, 0, 1), tint=A(TEAL) * .45, step=.5)
    t = np.linspace(0, np.pi / 2, 25); C = np.r_[[[sx * .038, h - rise - .22, 0]], np.c_[sx * (.038 + (w - .038) * (1 - np.cos(t))), h - rise - .02 + (rise - .025) * np.sin(t), np.zeros(25)]]      # one bent rib from the hinge post over the shoulder
    k.sweep(C, A([(-.040, -.041), (-.032, -.047), (.032, -.047), (.040, -.041), (.040, .041), (.032, .047), (-.032, .047), (-.040, .041)]), 'wood', (0, 0, 1), LIVE, crease=50.)
    for a_, y_, t_ in ((.038, h - rise - .06, .076), (w - .038, h - .05, .076)): k.board((sx * a_, 0, 0), (sx * a_, y_, 0), t_, .088, 'wood', up=(0, 0, 1), wear=1.2, tint=LIVE)
    for y, t_ in ((.075, .14), (.96, .09)): k.board((sx * .03, y, 0), (sx * (w - .02), y, 0), t_, .080, 'wood', up=(0, 0, 1), wear=1.2, tint=LIVE)
    if lip:
        for f in (1, -1): k.board((sx * (w + .003), .02, .049 * f), (sx * (w + .003), h - .10, .049 * f), .046, .018, 'wood', up=(0, 0, 1), wear=.9, r=.008, tint=A(LIVE) * 1.12, step=.12)
    import textures as tx
    cx = .36; way = lambda u: (cx + .060 * np.sin(u * 5.2 + .6), 1.16 - u * .62)

    def sky(d, px):
        tx.moon(d, cx * px, .27 * px, .155 * px, 2.6, phase=.35); [tx.star(d, x * px, y * px, r * px, q) for x, y, r, q in ((.42, .25, .042, .2), (.17, .13, .034, 0), (.56, .15, .028, .4), (.60, .38, .022, .1), (.13, .40, .022, .3))]

    def green(d, px):
        P = [way(u) for u in np.linspace(0, 1, 40)]; d.line([(x * px, y * px) for x, y in P], fill=255, width=int(.017 * px), joint='curve')
        for i, u in enumerate(np.linspace(.06, .86, 9)): x, y = way(u); tx.leafy(d, x * px, y * px, (.15 - .05 * u) * px, -.45 if i % 2 else np.pi + .45, .5)

    def rose(d, px): x, y = way(1.); tx.blossom(d, x * px, y * px, .088 * px, .3, 6, w=.8); [tx.blossom(d, q * px, r * px, .036 * px, .2, 5, w=.8) for q, r in ((.19, .72), (.54, .86), (.17, 1.0), (.55, 1.10))]

    def eye(d, px): x, y = way(1.); d.ellipse([(x - .026) * px, (y - .026) * px, (x + .026) * px, (y + .026) * px], fill=255)

    def low(d, px): [tx.leafy(d, (cx + .06 * np.cos(q)) * px, (.30 + .06 * np.sin(q)) * px, .20 * px, q, .42) for q in np.arange(8) * np.pi / 4 + .39]

    def bloom(d, px): tx.blossom(d, cx * px, .30 * px, .135 * px, 0, 8, w=.8)

    def heart(d, px): d.ellipse([(cx - .042) * px, .258 * px, (cx + .042) * px, .342 * px], fill=255)
    for W, Hh, y, draw, tint, up in ((.72, 1.22, 1.62, sky, hexc('f2cd6c'), .013), (.72, 1.22, 1.62, green, hexc('b9cf9a'), .009), (.72, 1.22, 1.62, rose, hexc('f2b9b4'), .013), (.72, 1.22, 1.62, eye, hexc('f2cd6c'), .019),
                                     (.72, .60, .52, low, hexc('b9cf9a'), .009), (.72, .60, .52, bloom, hexc('f5e4cf'), .014), (.72, .60, .52, heart, hexc('f2cd6c'), .021)):
        H = puff((int(Hh * 300), int(W * 300)), W, [(mask(W, Hh, draw, 300), up, .016, .03)])
        for f in (1, -1):
            with k.at((sx * w * .5, y, .0165 * f), yaw=0 if f > 0 else 180): k.relief(W, Hh, H, 'paint', tint, res=.0078, keep=.5, cut=.002)
    for f in (1, -1):                                                           # hinges like curled ferns, a ring to pull
        for y in (.36, 1.86): k.tube([(0, y, .046 * f), (sx * .16, y + .004, .050 * f), (sx * .24, y + .03, .042 * f), (sx * .255, y + .075, .036 * f), (sx * .215, y + .092, .035 * f), (sx * .19, y + .066, .035 * f), (sx * .21, y + .052, .035 * f)], [.016, .013, .010, .008, .007, .006, .006], 'metal', 8, n=34, tint=IRON * 1.4, flat=.5)
        q = sx * (w - .038); k.ball((q, 1.135, .052 * f), .020, 'metal', 2, BRASS); k.tube([(q + np.cos(t) * .045, 1.085 + np.sin(t) * .045, (.062 + .008 * np.sin(t)) * f) for t in np.linspace(0, 6.283, 25)], .0075, 'metal', 9, n=36, tint=BRASS)


def ceiling(k):
    """Limewashed boards over joists and three great crooked beams."""
    st = (STAIR['x0'], 4.42, STAIR['top'], STAIR['foot'])
    flat(k, -4.42, 4.42, -3.67, 3.67, CEIL, 'plaster', -1, (.53, .505, .475), hole=st, amp=.02)
    k.board((4.425, CEIL + .085, STAIR['top'] - .12), (4.425, CEIL + .085, STAIR['foot'] + .12), .30, .07, 'wood', up=(-1, 0, 0), wear=1.6, tint=LIVE)      # where the wider floor above meets this wall
    for i, z in enumerate((-2.45, .02, 2.48)):
        a, b = A(-4.42, CEIL - .17, z), A(4.42 if z > 2.7 else (STAIR['x0'] - .02 if z < 2.75 else 4.4), CEIL - .17, z); beam(k, a, b, .23, .27, 'walnut', (.56, .53, .50), sag=.025)
        for x, sg in ((-4.34, 1),): 
            if abs(z + .9) > 1.6: brace(k, (x + .02, 2.62, z), (x + .80, CEIL - .30, z), (.10, -.16, 0))
    x = -3.95
    while x < 4.3:
        for z0, z1 in ((-3.66, -2.55), (-2.35, -.09), (.13, 2.38), (2.58, 3.66)):
            if x > STAIR['x0'] - .12 and z0 < 2.5: continue
            k.board((x + k.u(-.02, .02), CEIL - .055, z0), (x + k.u(-.02, .02), CEIL - .055, z1), k.u(.085, .115), .11, 'walnut', wear=2.2, step=.22, cross=0, tint=(.58, .55, .52))
        x += .56
    for z0, z1, x in ((STAIR['top'], STAIR['foot'], STAIR['x0']),):                # trimmer round the stairwell
        k.board((x - .02, CEIL + .085, z0 - .1), (x - .02, CEIL + .085, z1 + .1), .27, .07, 'walnut', up=(1, 0, 0), wear=1.8); k.board((x, CEIL + .085, z1 + .02), (4.42, CEIL + .085, z1 + .02), .27, .07, 'walnut', up=(0, 0, 1), wear=1.8); k.board((x, CEIL + .085, z0 - .02), (4.42, CEIL + .085, z0 - .02), .27, .07, 'walnut', up=(0, 0, 1), wear=1.8)


# ------------------------------------------------------------------ the brewing station

def cabinet(k, L, D=.78, top=.96, rows=3, cols=4, tint=NEUTRAL, live=1):
    """Little labelled drawers under a thick slab. Local: along X from the middle, front at z D."""
    k.block((0, .06, D * .47), (L - .10, .12, D - .14), 'walnut', tint=(.36, .34, .33), cross=1)
    k.block((0, .12 + (top - .20) / 2, .04), (L - .05, top - .20, .03), 'walnut', along=0, cross=2)
    for sx in (-1, 1): k.block((sx * (L / 2 - .03), .12 + (top - .20) / 2, D * .5), (.045, top - .19, D - .06), 'walnut', along=1, wear=1.3, cross=3, tint=tint)
    y0, h = .16, (top - .10 - .16) / rows; w = (L - .10) / cols
    for r_ in range(rows + 1): k.block((0, y0 + r_ * h, D * .5), (L - .08, .022, D - .05), 'walnut', wear=1., cross=0, step=.3)
    for r_ in range(rows):
        for c in range(cols):
            x = -L / 2 + .05 + (c + .5) * w; y = y0 + (r_ + .5) * h; o = k.u(0, .012) if k.r.random() < .88 else .075
            k.board((x - w / 2 + .008, y, D - .035 + o), (x + w / 2 - .008, y, D - .035 + o), h - .030, .034, 'wood', up=(0, 0, 1), wear=1.4, tint=A(tint) * k.u(.88, 1.12) * [1, .97, .94], step=.08, r=.010)
            if o > .05: k.block((x, y - .02, D - .10), (w - .04, h - .06, .10), 'walnut', wear=.3, step=1., cross=0, tint=(.4, .4, .4)); [k.leaves(np.c_[k.r.uniform(-.4, .4, 7) * w + x, np.full(7, y + h * .28), np.full(7, D - .07)], k.r.normal(size=(7, 3)) + [0, .9, .5], np.tile([0, 0, 1.], (7, 1)), .055, .024, t) for t in (SAGE, LILAC)]
            k.board((x - w * .20, y + h * .10, D - .015 + o), (x + w * .20, y + h * .10, D - .015 + o), h * .30, .006, 'parchment', up=(0, 0, 1), wear=.6, r=.002, step=.05, cross=0)
            [k.board((x - w * (.14 - .02 * q), y + h * (.13 - .07 * q), D - .0115 + o), (x + w * k.u(.04, .13), y + h * (.13 - .07 * q), D - .0115 + o), .003, .001, 'leather', up=(0, 0, 1), wear=0, r=.0003, tint=(.16, .11, .10), step=.2, cross=0) for q in (0, 1)]
            k.lathe([(0, 0), (.007, 0), (.006, .010), (.015, .018), (.012, .028), (0, .031)], 'metal', 9, BRASS) if False else k.ball((x, y - h * .24, D + .004 + o), (.013, .013, .015), 'metal', 1, BRASS)
    for sx in (-1, 1):
        with k.at((sx * (L / 2 - .035), 0, D - .035)): k.lathe([(0, 0), (.035, 0), (.045, .03), (.026, .08), (.034, .13), (.022, .30), (.028, .48), (.020, .62), (.034, .76), (.028, .80), (.038, top - .09)], 'wood', 12, LIVE, wob=.03)
    k.board((-L / 2 - .05, top - .035, D / 2 + .01), (L / 2 + .05, top - .035, D / 2 + .01), D + .06, .075, 'wood', wear=1.9, step=.09, cross=5, tint=(.53, .49, .44), round=(.09, .09))


def station(k):
    c = BREW
    # --- a hearth of river stones, open to the room, on the tiles
    with k.at((c[0], FLOOR, c[2])):
        k.lathe([(0, 0), (.60, 0), (.60, .03), (0, .045)], 'stone', 24, (.30, .26, .25))
        t = np.linspace(.62, 2 * np.pi - .62, 26); k.sweep(np.c_[np.cos(t) * .53, t * 0 + .17, np.sin(t) * .53], A([(-.06, -.15), (.06, -.15), (.06, .15), (-.06, .15)]), 'stone', (0, 1, 0), (.33, .29, .27), crease=40.)
        for row, (y, rr, n, s) in enumerate(((.075, .66, 15, .15), (.205, .645, 14, .145), (.325, .60, 13, .125))):
            for i in range(n):
                a = 2 * np.pi * (i + .5 * (row % 2) + k.u(-.08, .08)) / n; a = (a + np.pi) % (2 * np.pi) - np.pi
                if abs(a) < (.50 if row < 2 else .30): continue
                with k.at((np.cos(a) * rr, y, np.sin(a) * rr), yaw=-np.degrees(a)): k.ball((0, 0, 0), (.115, s * .54, s * k.u(.95, 1.12)), 'stone', 2, A(k.pick([(.52, .49, .46), (.44, .44, .47), (.56, .50, .44), (.40, .42, .43), (.50, .45, .44)])) * k.u(.9, 1.1), lump=.07, f=3.5, power=2.7)
        for sg in (-1, 1): k.ball((.60, .10, sg * .42), (.13, .13, .11), 'stone', 2, lump=.08, power=2.6); mossy(k, [(.68, .02, sg * .52), (.45, .03, sg * .70)], .045, 5)
        with k.at((.50, .425, 0)): k.board((0, 0, -.42), (0, 0, .42), .19, .11, 'stone', wear=2.5, r=.035, tint=(.5, .47, .45))     # lintel over the fire
        for i, (x, z, yw) in enumerate(((.26, -.10, 62), (.24, .12, -58), (.34, .02, 84), (.08, 0, 5), (.20, -.02, -78))):                                 # logs in the fire
            with k.at((x, .11 + .045 * i, z), yaw=yw): k.limb([(-.20, 0, 0), (0, .01, 0), (.20, 0, 0)], [.040, .045, .036], 9, tint=(.22, .18, .18), emit=0.)
        for i in range(90):                                                                                                            # a bed of embers, brightest in the middle
            a, q = i * 2.4, .42 * np.sqrt(i / 90); hot = np.clip(1.15 - q / .42 + k.u(-.25, .25), 0, 1)
            k.ball((np.cos(a) * q * .95 + .14, .052 + .02 * (1 - q / .42), np.sin(a) * q * .85), (k.u(.018, .036), k.u(.012, .020), k.u(.016, .030)), 'stone', 1, lerp(A(.16, .13, .13), A(.95, .34, .10), hot), lump=.25, f=9., emit=.55 * hot ** 1.5)
        k.spot('fire', (.06, .10, 0)); k.lamp((.14, .20, 0), (1, .52, .26), 26, kind='fire', size=.06); k.lamp((.74, .25, 0), (1, .55, .28), 9, kind='fire', size=.08)
    # --- the cauldron: black iron outside, copper within, a band of moons and runes
    r = .40; y0 = BREW[1] - .575
    prof = A([(0, 0), (.16, .004), (.32, .05), (.44, .16), (.485, .29), (.475, .41), (.435, .50), (.418, .545), (.44, .57), (.472, .59), (.478, .615), (.455, .632), (.425, .628), (.405, .60), (.398, .56), (.405, .50), (.40, .40), (.32, .30), (0, .27)])
    T = np.vstack([np.tile(A(.20, .19, .23), (8, 1)), np.tile(COPPER * 1.15, (4, 1)), np.tile(COPPER * .85, (7, 1))])
    with k.at((c[0], y0, c[2])):
        k.lathe(prof, 'metal', 40, T, wob=.010, crease=60.)
        a = np.linspace(0, 2 * np.pi, 49); k.tube(np.c_[np.cos(a) * .478, .418 + 0 * a, np.sin(a) * .478], .008, 'metal', 6, n=49, tint=BRASS, caps=False, flip=None); k.tube(np.c_[np.cos(a) * .489, .245 + 0 * a, np.sin(a) * .489], .008, 'metal', 6, n=49, tint=BRASS, caps=False, flip=None)
        for i in range(24):                                                     # signs that glow with the brew
            t = 2 * np.pi * i / 24; rr = .492
            with k.at((np.cos(t) * rr, .332, np.sin(t) * rr), yaw=90 - np.degrees(t)):
                with k.group('runes', (0, 0, 0) if not k.origin.get('runes') is not None else None): rune(k, i, .052)
        for sg in (-1, 1):
            k.ball((0, .50, sg * .455), .028, 'metal', 2, IRON * 1.6); k.tube([(np.sin(t) * .075, .44 + np.cos(t) * .075 - .0, sg * (.485 + .012 * np.cos(t))) for t in np.linspace(0, 6.283, 17)], .011, 'metal', 7, n=22, tint=IRON * 1.6)
        for i in range(3): t = i * 2.094 + .5; k.tube([(np.cos(t) * .34, .07, np.sin(t) * .34), (np.cos(t) * .42, .0, np.sin(t) * .42), (np.cos(t) * .44, -.02, np.sin(t) * .44)], [.045, .036, .042], 'metal', 8, tint=IRON * 1.6)
    for q, e in ((A(-3.25, 2.42, -1.05), 9), (A(-3.1, 2.35, .45), 8), (A(-3.1, 2.35, -2.35), 8)): k.lamp(q, (1, .76, .50), e, size=.16)      # what the hood, the shelves and the garlands throw down on the bench
    k.spot('cauldron', BREW); k.lamp(BREW + [0, .16, 0], (1, 1, 1), 20, kind='brew', size=.30)
    # --- river stones climbing the wall behind, and the copper hood
    g = np.random.default_rng(7); pts = []
    for _ in range(4000):
        z, y = g.uniform(-1.80, -.30), g.uniform(.38, 2.62); w = .72 * np.sqrt(np.clip(1 - ((y - .4) / 2.35) ** 4, 0, 1))
        if abs(z + 1.05) > w: continue
        if all((z - q[0]) ** 2 + (y - q[1]) ** 2 > (.074 + .5 * q[2]) ** 2 for q in pts): pts.append((z, y, g.uniform(.055, .10)))
    k.add(R.pt('left', [-1.80, -.30, -.30, -1.80], [.3, .3, 2.7, 2.7], .012), [[0, 1, 2], [0, 2, 3]], [(0, 0), (1.5, 0), (1.5, 2.4), (0, 2.4)], 'stone', (.16, .14, .14), flip=True) if False else None
    with k.at((0, 0, 0)):
        gz, gy = np.meshgrid(np.linspace(-1.80, -.30, 16), np.linspace(.30, 2.66, 22)); V = R.pt('left', gz, gy, .012); k.add(V.reshape(-1, 3), quads(22, 16), np.stack([gz, gy], -1).reshape(-1, 2), 'stone', (.20, .18, .17), flip=bool(np.cross(V[0, 1] - V[0, 0], V[1, 0] - V[0, 0])[0] < 0))
    for z, y, s in pts:
        d = min([np.hypot(z - q[0], y - q[1]) for q in pts if q[0] != z] + [.2]); p = R.pt('left', z, y, .03)
        with k.at(p, roll=0): k.ball((0, 0, 0), (.075, max(.06, d * .66), max(.06, d * .72) * k.u(.95, 1.15)), 'stone', 2, A(k.pick([(.54, .50, .46), (.46, .45, .47), (.58, .51, .44), (.42, .43, .44), (.53, .46, .44)])) * k.u(.88, 1.12), lump=.10, power=2.9)
    with k.at((-4.02, 0, c[2])):
        el = lambda P: P * np.stack([np.interp(P[:, :, 1], [2.45, 3.05], [1., 1.]), np.ones(P.shape[:2]), np.interp(P[:, :, 1], [2.45, 3.05], [1.12, 1.])], -1)
        k.lathe([(.66, 2.47), (.70, 2.455), (.715, 2.49), (.70, 2.53), (.62, 2.60), (.46, 2.74), (.31, 2.90), (.20, 3.05), (.155, 3.16), (.17, 3.18), (.17, 3.23), (.15, 3.25), (.148, 3.85)], 'metal', 36, COPPER * 1.25, squash=el, wob=.012, flip=None, crease=50.)
        k.lathe([(.66, 2.47), (.60, 2.60), (.44, 2.74), (.29, 2.90), (.12, 3.05)], 'metal', 30, COPPER * .7, squash=el, flip=True)
        a = np.linspace(-1.9, 1.9, 21); [k.ball((np.cos(t) * .712, 2.492, np.sin(t) * .712 * 1.12), .014, 'metal', 1, BRASS) for t in a]
    # --- grinding side: drawers, mortar, her recipe book on its stand
    with k.at((-4.40, FLOOR, -2.265), yaw=90): cabinet(k, 1.22, cols=4)
    with k.at((-4.40, FLOOR, .34), yaw=90): cabinet(k, 1.62, cols=5, tint=(.52, .50, .46))
    top = FLOOR + .962
    m = A(-3.86, top, -2.42)
    with k.at(m): k.lathe([(0, 0), (.062, 0), (.078, .012), (.070, .026), (.088, .060), (.108, .118), (.112, .134), (.098, .138), (.080, .115), (.066, .070), (.040, .046), (0, .040)], 'stone', 22, (.60, .58, .57), wob=.02, crease=60.); k.lathe([(.066, .062), (.03, .066), (0, .070)], 'moss', 12, (.55, .5, .4), flip=None)
    k.spot('mortar', m + [0, .066, 0])
    with k.at(m + [.012, .052, .010], yaw=25, roll=-24, pitch=8):
        with k.group('Pestle', (0, 0, 0)): k.lathe([(0, 0), (.020, .004), (.029, .018), (.027, .040), (.015, .075), (.013, .13), (.018, .165), (.016, .185), (0, .192)], 'stone', 14, (.62, .60, .58))
    b = A(-3.98, top, -1.90)                                                    # the stand: two carved cheeks and a sloping board
    with k.at(b, yaw=90):
        for sx in (-1, 1): k.sweep([(sx * .15, 0, -.10), (sx * .15, .06, -.07), (sx * .15, .13, -.08), (sx * .15, .19, -.10)], A([(-.012, -.05), (.012, -.05), (.012, .05), (-.012, .05)]), 'walnut', (0, 0, 1), crease=40.); 
        k.board((-.19, .012, .09), (.19, .012, .09), .05, .035, 'walnut'); k.spot('book', (0, .105, 0))
        with k.at((0, .090, 0), pitch=42):
            k.board((-.20, 0, 0), (.20, 0, 0), .27, .018, 'wood', wear=1.2)
            with k.group('RecipeBook', (0, .012, 0)): openbook(k, (0, .012, -.002), s=1.02)
    jars(k, -4.21, top, [(-2.74, 'cloth'), (-2.58, 'wood'), (-2.40, 'cloth'), (-2.22, 'open')]); pot(k, (-4.17, top, -2.03 + .02), .06, .10, CREAM, 'lavender', band=ROSE, size=.8)
    candle(k, (-3.74, top, -2.78), .15, .026, dish=BRASS); candle(k, (-3.68, top, -2.69), .08, .022)
    k.ball((-3.72, top + .022, -2.60), (.035, .024, .030), 'fleece', 2, (.5, .4, .3)); [k.leaves(np.tile(A(-3.68, top + .006, -2.20) + k.r.normal(size=3) * [.03, 0, .05], (4, 1)), np.c_[k.r.normal(size=(4, 1)), np.full(4, .12), k.r.normal(size=(4, 1))], np.tile([0, 1., 0], (4, 1)), .06, .025, t) for t in (SAGE, FERN, LILAC)]
    # --- bottling side: tray of four hollows, the slate a bottle stands on, empties and a funnel
    with k.at((-3.74, top, -.13), yaw=90):
        k.board((-.40, .016, 0), (.40, .016, 0), .20, .030, 'walnut', wear=1.6, tint=(.55, .5, .46))
        for i in range(4):
            x = .27 - i * .18; k.lathe([(.064, .031), (.070, .036), (.060, .036), (.040, .026), (0, .022)], 'wood', 16, (.45, .40, .36), flip=None) if False else None
            with k.at((x, .030, 0)): k.lathe([(.058, 0), (.070, .008), (.074, .016), (.066, .017), (.050, .008), (0, .005)], 'glaze', 18, [CREAM, ROSE, SAGE, SKY][i], flip=None)
            k.spot('tray', (x, .040, 0))
    s = A(-3.84, top, .52)
    with k.at(s): k.lathe([(0, 0), (.115, 0), (.125, .010), (.120, .022), (.10, .026), (0, .026)], 'slice', 24, (.62, .6, .56), wob=.03) if False else k.lathe([(0, 0), (.112, 0), (.122, .008), (.118, .022), (0, .024)], 'stone', 24, (.36, .37, .42), wob=.025, crease=30.)
    k.spot('bottling', s + [0, .024, 0])
    for i in range(6): bottle(k, (-4.23 + .02 * (i % 2), top, .22 + i * .135), None, k.u(.16, .22), fill=0)
    with k.at((-4.02, top, .98)):                                                # copper still
        k.lathe(rounder([(0, .10), (.09, .105), (.125, .16), (.12, .22), (.06, .27), (.045, .31), (.06, .34), (.04, .37), (0, .38)]), 'metal', 44, COPPER * 1.25); k.lathe([(0, 0), (.11, 0), (.10, .02), (.085, .10), (.07, .10), (.07, .02), (0, .02)], 'metal', 16, IRON * 1.6); candle(k, (0, .02, 0), .04, .018)
        k.tube([(0, .36, 0), (.02, .42, -.06), (.03, .40, -.17), (.03, .30, -.21)] + [(.03 + .042 * np.cos(t), .275 - t * .0068, -.21 + .042 * np.sin(t)) for t in np.linspace(.3, 32.5, 110)] + [(.095, .046, -.17), (.112, .040, -.145)], .0078, 'metal', 10, n=300, tips=True, tint=COPPER * 1.25)
    k.box((-4.42, 0, -2.93), (-3.58, 1.5, -1.62)); k.box((-4.42, 0, -1.75), (-3.05, 1.5, -.42)); k.box((-4.42, 0, -.50), (-3.58, 1.5, 1.18))
    # --- shelves low on the wall, out of the way of her hands
    shelf(k, 'left', -1.30 + 1.05, 1.05 - .02, 1.58, .20, [('jar', 7)]); shelf(k, 'left', -.18, 1.02, 1.98, .20, [('bottle', 9)])
    # --- the loose tools
    sp = A(c[0] + .10, BREW[1] - .36, c[2] + .10); d = unit(A(c[0] + .30, BREW[1] + .056, c[2] + .30) + A(.05, .10, .05) - sp)
    with k.at(sp, yaw=np.degrees(np.arctan2(d[0], d[2])), pitch=np.degrees(np.arccos(d[1]))):
        with k.group('Spoon', (0, 0, 0)):
            k.ball((0, .035, 0), (.036, .052, .016), 'walnut', 2, (.62, .58, .54)); k.tube([(0, .07, 0), (.004, .3, .002), (-.003, .6, 0), (0, .84, 0)], [.011, .0125, .012, .015], 'walnut', 9, rough=.05, tint=(.62, .58, .54), n=14); k.tube([(np.cos(t) * .015, .74 + t * .004, np.sin(t) * .015) for t in np.linspace(0, 25, 40)], .0035, 'linen', 4, n=70, tint=ROSE)
    bellows(k)


def rune(k, i, s):
    """A small sign in strokes, standing in XY."""
    S = [[(0, -1), (0, 1)], [(-.6, .6), (0, 1), (.6, .6)], [(-.6, -.4), (.6, .4)], [(.7, .9), (-.2, .5), (-.3, -.5), (.7, -.9)], [(-.6, -.9), (0, .9), (.6, -.9)], [(-.6, 0), (0, .8), (.6, 0), (0, -.8), (-.6, 0)], [(-.5, .9), (-.5, -.9), (.5, -.2)], [(0, .3), (.6, .9)], [(0, .3), (-.6, .9)]]
    for q in {0: (3,), 1: (0, 1), 2: (5,), 3: (4, 2), 4: (0, 7, 8), 5: (6,), 6: (0, 2), 7: (3, 2)}[i % 8]:
        P = A(S[q]) * [s * .32, s * .5]; k.tube(np.c_[P, np.zeros(len(P))], .0042, 'wax', 5, n=max(4, len(P) * 3), tint=(.55, .55, .55), emit=1., flat=.7)


def bellows(k):
    noz = A(-2.93, .27, -.74); d = unit(A(-3.70, .22, -1.05) - noz)
    with k.at(noz, yaw=np.degrees(np.arctan2(d[0], d[2]))):                        # +Z points into the fire
        with k.group('Bellows', (0, 0, 0)):
            k.tube([(0, 0, 0), (0, 0, -.10), (0, 0, -.16)], [.011, .014, .022], 'metal', 9, tint=BRASS)
            shape = lambda y, s=1.: [(s * w, y, -z) for w, z in ((.026, .15), (.075, .22), (.112, .31), (.105, .39), (.060, .455), (.022, .47))]
            def leafboard(y, t, mat, tn):
                half = A(shape(0)); o = np.vstack([half, half[::-1] * [-1, 1, 1]]); o = blob(o[:, [0, 2]], 40); n = len(o); V = np.vstack([np.c_[o[:, 0], np.full(n, y), o[:, 1]], np.c_[o[:, 0], np.full(n, y + t), o[:, 1]], [[0, y, -.31], [0, y + t, -.31]]]); i = np.arange(n); j = (i + 1) % n
                F = np.vstack([np.c_[i, j, j + n], np.c_[i, j + n, i + n], np.c_[j, i, np.full(n, 2 * n)], np.c_[i + n, j + n, np.full(n, 2 * n + 1)]]); k.add(V, F, V[:, [0, 2]], mat, tn, crease=40.); return o
            o = leafboard(-.035, .016, 'walnut', NEUTRAL)
            for q, (y, s) in enumerate(((-.016, .97), (-.002, 1.02), (.012, .96), (.026, 1.0))):
                P = np.stack([np.c_[o[:, 0] * ss, np.full(len(o), yy), (o[:, 1] + .31) * ss - .31] for yy, ss in ((y - .008, .92), (y, s * 1.02), (y + .008, .92))]); k.add(P.reshape(-1, 3), quads(3, len(o), True), np.stack([np.broadcast_to(np.arange(len(o)) * .02, (3, len(o))), P[..., 1]], -1).reshape(-1, 2), 'leather', (.36, .20, .15), flip=None)
            k.tube([(0, -.027, -.44), (0, -.027, -.60)], [.013, .016], 'walnut', 8)
            with k.group('BellowsTop', (0, .036, -.16)):
                leafboard(.034, .016, 'walnut', (.55, .5, .46)); k.tube([(0, .042, -.44), (0, .046, -.60)], [.013, .016], 'walnut', 8); k.bloom((0, .052, -.31), (0, 1, 0), .06, BRASS, 6, BRASS, cup=.05, sway=0)
    with k.at((noz - d * .30) * [1, 0, 1] + [0, FLOOR, 0]):                          # a three-legged rest
        for i in range(3): t = i * 2.094; k.tube([(0, .165, 0), (np.cos(t) * .11, 0, np.sin(t) * .11)], [.014, .011], 'walnut', 7, rough=.06)
        k.lathe([(0, .16), (.05, .16), (.055, .175), (0, .18)], 'walnut', 12)


def jars(k, x, y, row, along='z', r=.055, h=.13):
    for u, lid in row: jar(k, (x, y, u) if along == 'z' else (u, y, x), r * k.u(.9, 1.1), h * k.u(.9, 1.2), k.pick([CREAM, SAGE, ROSE, SKY, HONEY, LILAC, CLAY]), lid, band=k.pick([None, TEAL, CREAM, GOLD]))


def shelf(k, side, u0, u1, y, depth, fill, room=None, tint=None):
    """A live-edge shelf on a wall with things on it. fill: list of (kind, how many)."""
    room = room or R; o = room.inward(side); q = room.pt(side, [u0, u1], [y, y], .0); T = unit(q[1] - q[0]); fl = np.cross(T, [0, 1, 0]) @ o < 0; a, b = (q[1], q[0]) if fl else (q[0], q[1])
    shelfboard(k, a, b, depth, .034, 'wood', brackets=2, tint=tint); L = abs(u1 - u0); n = sum(f[1] for f in fill); kinds = [f[0] for f in fill for _ in range(f[1])]
    ax = unit(b - a); u = .07
    step = (L - .14) / max(1, n - 1)
    for i, kd in enumerate(kinds):
        p = a + ax * (.07 + i * step) + o * depth * k.u(.42, .56) + [0, .018, 0]
        if kd == 'jar': jar(k, p, k.u(.045, .062), k.u(.11, .17), k.pick([CREAM, SAGE, ROSE, SKY, HONEY, LILAC, CLAY]), k.pick(['cloth', 'wood', 'cloth']), band=k.pick([None, TEAL, CREAM, GOLD]))
        elif kd == 'bottle': bottle(k, p, None, k.u(.13, .22), glow=.03, label=k.r.random() < .5)
        elif kd == 'candle': candle(k, p, k.u(.07, .15), .022)
        elif kd == 'crystal': crystal(k, p, k.u(.08, .14), k.pick([LILAC, SKY, ROSE, TEAL]))
        elif kd == 'mushroom': mushroom(k, p, k.u(.07, .12), tint=k.pick([RED, TEAL, HONEY]), glow=.35)
        elif kd == 'book': 
            with k.at(p - o * .02, yaw=room.yaw(side)): books(k, (-.12, 0, 0), .26, (.13, .20), (.09, .12))
        elif kd in ('fern', 'trail', 'daisies', 'succulent', 'lavender', 'moonflower', 'broad'): pot(k, p, k.u(.05, .065), k.u(.08, .11), k.pick([CLAY, CREAM, SAGE, SKY, ROSE]), kd, size=.75, band=k.pick([None, CREAM, GOLD]))


# ------------------------------------------------------------------ the living tree

def tree(k):
    """Its roots hold the hearth, its strands twist up round the flue and go on through the ceiling."""
    g = np.random.default_rng(12); n = 7
    for i in range(n):
        f = i / (n - 1); side = -1 if f < .5 else 1; z0 = lerp(-2.02, -.08, f) + (-.10 if side < 0 else .10); a = f * 2 * np.pi; tw = lambda y: a + 2.4 * (y - 2.3)
        zt = lambda y: -1.05 + .26 * np.cos(tw(y)) * (1 if y > 2.9 else 1); xt = lambda y: -4.13 + .20 * np.sin(tw(y))
        edge = -1.05 + side * (.78 + .05 * g.random()) + (f - .5) * .15
        pts = [(-4.30, 1.02 + .1 * g.random(), z0), (-4.33, 1.6, lerp(z0, edge, .6)), (-4.33, 2.1, edge), (-4.26, 2.62, -1.05 + (edge + 1.05) * .92), (lerp(-4.2, xt(3.05), .7), 3.05, lerp(edge, zt(3.05), .75)), (xt(3.4), 3.4, zt(3.4) + .08), (xt(3.8), 3.86, zt(3.8) + .22)]
        r0 = g.uniform(.085, .120); k.limb(pts, [r0 * .75, r0 * .95, r0, r0 * 1.1, r0 * 1.1, r0 * 1.0, r0 * 1.05], 15, tint=A(.56, .52, .47) * g.uniform(.9, 1.1))
    for side in (-1, 1):                                                        # roots creeping along the wall
        z = -1.05 + side * .95
        k.limb([(-4.34, 1.04, z), (-4.35, 1.10, z + side * .5), (-4.34, 1.05, z + side * 1.0), (-4.36, 1.10, z + side * 1.5)], [.07, .05, .036, .014], 10, tint=(.56, .52, .47))
        k.limb([(-4.33, 2.35, z - side * .1), (-4.32, 2.95, z + side * .45), (-4.30, 3.25, z + side * 1.1), (-4.25, 3.35, z + side * 1.9)], [.075, .055, .04, .016], 10, tint=(.56, .52, .47))
        mossy(k, [(-4.30, 1.12, z + side * .2), (-4.31, 1.13, z + side * 1.2)], .035, 7)
        for j in range(5): mushroom(k, R.pt('left', z + side * (.25 + .16 * j), 1.12 + .02 * (j % 2), .07), k.u(.05, .10), tint=[TEAL, hexc('8fd6d0')][j % 2], glow=.55, lean=k.u(-12, 12))
    # boughs reaching out under the ceiling, in leaf and in flower
    B = [[(-4.1, 3.2, -1.2), (-3.4, 3.42, -1.7), (-2.5, 3.40, -1.9), (-1.6, 3.46, -1.6), (-.9, 3.42, -1.75)], [(-4.05, 3.15, -.8), (-3.3, 3.40, -.5), (-2.4, 3.36, -.75), (-1.4, 3.44, -.6), (-.5, 3.40, -.9), (.3, 3.46, -.8)],
         [(-4.15, 3.2, -.7), (-3.9, 3.38, .3), (-3.3, 3.40, 1.1), (-2.6, 3.36, 1.6), (-1.8, 3.44, 1.5)], [(-4.15, 3.2, -1.4), (-3.95, 3.36, -2.2), (-3.5, 3.38, -2.85), (-2.7, 3.40, -3.1), (-1.7, 3.42, -3.0)]]
    for b in B:
        k.limb(b, np.linspace(.055, .010, len(b)), 9, tint=(.58, .54, .48)); C = spline(b, 60)
        for i in range(9, 60, 3):
            d = unit(k.r.normal(size=3) * [1, .35, 1] + [0, -.15, 0]); l = k.u(.18, .42) * (1 - .3 * i / 60); e = C[i] + d * l; e[1] = min(e[1], 3.60)
            if e[1] < 2.55 or (C[i][0] < -1.9 and e[1] < 3.0): e[1] = 3.05
            k.sprig([C[i], lerp(C[i], e, .5) + [0, .03, 0], e], .072, .044, k.pick([FERN, MOSS, SAGE]), .038, .0035, stem=(.5, .46, .42), droop=.25)
            for _ in range(int(k.r.integers(1, 4))): q = lerp(C[i], e, k.u(.45, 1.05)) + k.r.normal(size=3) * .02; k.bloom(q, unit(d + [0, -.5, 0] + k.r.normal(size=3) * .5), k.u(.026, .040), k.pick([BLUSH, BLUSH, hexc('f7dfe2'), ROSE]), 5, HONEY, emit=.32, rows=2, layers=1)
        k.spot('petals', C[34]); k.lamp(C[24] - [0, .10, 0], (1, .80, .78), 5, kind='magic', size=.18); k.lamp(C[48] - [0, .10, 0], (1, .80, .78), 5, kind='magic', size=.18)


# ------------------------------------------------------------------ counter, shelves, hutch

def counter(k):
    """One thick slab with its bark still on, over a carved wood at night."""
    x0, x1 = -2.08, .52; c, L = (x0 + x1) / 2, x1 - x0; H = .955

    def scene(kind):
        import textures as tx
        def f(d, px):
            q = lambda x, y, r: d.ellipse([(x - r) * px, (y - r) * px, (x + r) * px, (y + r) * px], fill=255)
            if kind == 'far':
                for x, w, h in ((.18, .05, .7), (.62, .035, .62), (.98, .05, .7), (1.55, .04, .66), (1.86, .05, .7), (2.28, .045, .7)):
                    poly(d, blob([(x - w, .72), (x - w * .5, .4), (x - w * .55, .72 - h), (x + w * .55, .72 - h), (x + w * .5, .4), (x + w, .72)], 40), px)
                    [poly(d, blob([(x, .25 + .07 * j), (x + s * .14, .16 + .06 * j), (x + s * .15, .14 + .06 * j), (x, .21 + .07 * j)], 24), px) for j, s in enumerate((1, -1, 1))]
            elif kind == 'sky': tx.moon(d, 1.28 * px, .20 * px, .115 * px, 2.7); [tx.star(d, x * px, y * px, r * px, x) for x, y, r in ((.38, .14, .03), (.80, .20, .022), (1.12, .10, .02), (1.42, .30, .018), (1.70, .13, .028), (2.08, .22, .024), (.46, .32, .016), (2.42, .12, .02))]
            elif kind == 'caps':
                for x, h, w in ((.30, .34, .15), (.46, .22, .10), (.13, .18, .085), (1.98, .38, .17), (2.18, .24, .11), (1.80, .19, .09), (2.38, .30, .12), (.86, .17, .075)):
                    poly(d, blob([(x - w * .2, .70), (x - w * .14, .70 - h * .8), (x + w * .14, .70 - h * .8), (x + w * .2, .70)], 30), px); poly(d, blob([(x - w, .70 - h * .62), (x - w * .7, .70 - h * .95), (x, .70 - h * 1.12), (x + w * .7, .70 - h * .95), (x + w, .70 - h * .62), (x, .70 - h * .56)], 40), px)
            elif kind == 'spots':
                for x, h, w in ((.30, .34, .15), (.46, .22, .10), (1.98, .38, .17), (2.18, .24, .11), (2.38, .30, .12)): [q(x + a * w, .70 - h * b, w * r) for a, b, r in ((-.45, .80, .13), (.05, .94, .15), (.5, .80, .11), (.15, .72, .09))]
            elif kind == 'fox': poly(d, FOX, px, 1.02, .32); poly(d, FOX_TAIL, px, 1.02, .32)
            elif kind == 'head': poly(d, FOX_HEAD, px, 1.06, .335)
            elif kind == 'fern':
                for x, y, a, l in ((.62, .70, -1.9, .36), (.70, .70, -1.3, .40), (.76, .70, -.9, .30), (1.64, .70, -2.2, .30), (1.70, .70, -1.7, .38), (2.48, .70, -1.9, .34), (.02, .70, -1.2, .36), (1.02, .71, -2.4, .16)):
                    for t in np.linspace(.12, 1, 11): cx, cy = x + np.cos(a) * l * t, y + np.sin(a) * l * t; [tx.leafy(d, cx * px, cy * px, .10 * (1.1 - t) * px + 6, a + s * 1.1, .4) for s in (1, -1)]
                    d.line([(x * px, y * px), ((x + np.cos(a) * l) * px, (y + np.sin(a) * l) * px)], fill=255, width=6)
        return f
    W, Hh = L - .16, .72; m = {n: mask(W, Hh, scene(n)) for n in ('far', 'sky', 'caps', 'spots', 'fox', 'head', 'fern')}
    S = puff(m['far'].shape, W, [(m['far'], .004, .010, .05), (m['sky'], .007, .008, .05), (m['fern'], .010, .008, .012), (m['caps'], .012, .022, .08), (m['spots'], .034, .006, .02), (m['fox'], .014, .030, .10), (m['head'], .036, .022, .05)])
    pal = [('far', hexc('7d9c86')), ('sky', hexc('f2cf72')), ('fern', hexc('8fae74')), ('caps', hexc('d4736c')), ('spots', hexc('fbf0dc')), ('fox', hexc('e29a5c')), ('head', hexc('eba96c'))]

    def tone(P):
        i, j = np.clip(((Hh / 2 - P[:, 1]) * 420).astype(int), 0, S.shape[0] - 1), np.clip(((P[:, 0] + W / 2) * 420).astype(int), 0, S.shape[1] - 1); t = np.tile(hexc('6a8d95'), (len(P), 1))
        for n_, c_ in pal: t = np.where((nd.gaussian_filter(m[n_], 3)[i, j] > .5)[:, None], A(c_), t)
        return t
    with k.at((c, FLOOR, .335)):
        with k.at((0, .50, 0)): k.relief(W, Hh, S, 'paint', res=.0095, keep=.32, tone=tone)
        k.block((0, .06, -.02), (L - .06, .13, .10), 'walnut', wear=1.4); k.block((0, .895, .0), (L - .04, .055, .07), 'wood', wear=1.4, tint=LIVE)
        for sx in (-1, 1): k.block((sx * (L / 2 - .045), .47, -.005), (.10, .84, .085), 'wood', along=1, wear=1.8, tint=LIVE)
    for sx in (x0 + .03, x1 - .03): k.block((sx, FLOOR + .46, 0), (.05, .90, .62), 'walnut', along=1, wear=1.2, cross=3)
    k.block((c, FLOOR + .16, -.05), (L - .08, .03, .58), 'wood', wear=1.); k.block((c, FLOOR + .52, -.05), (L - .08, .03, .58), 'wood', wear=1.); k.block((c, FLOOR + .47, .28), (L - .1, .86, .02), 'walnut', along=0, wear=.5)
    n = 40; x = np.linspace(x0 - .16, x1 + .18, n); sd = 77; f = .43 + .035 * smooth1(x, sd, 3.) + .012 * smooth1(x, sd + 1, 11.); b = -.41 - .02 * smooth1(x, sd + 2, 2.)      # the slab
    f[0] -= .05; f[-1] -= .06; f[1] -= .015; f[-2] -= .02; th = .085; y = FLOOR + H; cols = []
    zz = np.linspace(0, 1, 9); topz = b[:, None] + (f - .022 - b)[:, None] * zz[None]; P = np.stack(np.broadcast_arrays(x[:, None], y + .003 * noise3(np.stack([np.broadcast_to(x[:, None], topz.shape), topz * 0, topz], -1).reshape(-1, 3), 5, 6.).reshape(topz.shape), topz), -1)
    k.add(P.reshape(-1, 3), quads(n, 9), np.stack([P[..., 2], P[..., 0]], -1).reshape(-1, 2), 'wood', (.56, .52, .47), flip=False, gloss=1.3)
    prof = [(-.022, 0), (-.004, -.008), (.010, -.030), (.006, -.058), (-.014, -.082), (-.03, -.085)]; E = np.stack([np.c_[x, y + dy + .004 * smooth1(x + dy, sd + 5, 14.), f + dz + .008 * smooth1(x + 7 * dy, sd + 6, 18.) * (0 < i < 5)] for i, (dz, dy) in enumerate(prof)], 1)
    k.add(E.reshape(-1, 3), quads(n, 6), np.stack([E[..., 1] * 2, E[..., 0]], -1).reshape(-1, 2), 'bark', (.60, .56, .50), flip=False, crease=70.)
    B = np.stack([np.c_[x, np.full(n, y), b], np.c_[x, np.full(n, y - .01), b - .008], np.c_[x, np.full(n, y - th), b - .006]], 1); k.add(B.reshape(-1, 3), quads(n, 3), np.stack([B[..., 1], B[..., 0]], -1).reshape(-1, 2), 'wood', (.5, .46, .4), flip=True)
    U = np.stack([np.c_[x, np.full(n, y - th), b], np.c_[x, np.full(n, y - th), f - .02]], 1); k.add(U.reshape(-1, 3), quads(n, 2), U[..., [2, 0]].reshape(-1, 2), 'wood', (.4, .37, .33), flip=True)
    for e, q in ((0, True), (-1, False)):
        z = np.linspace(b[e], f[e] - .02, 7); V = np.stack([np.c_[np.full(7, x[e]), np.full(7, y), z], np.c_[np.full(7, x[e] + (-.004 if e == 0 else .004)), np.full(7, y - .04), z], np.c_[np.full(7, x[e]), np.full(7, y - th), z]]); uv = np.stack([.5 + V[..., 2] * .9, .75 - (V[..., 1] - y) * .9], -1); k.add(V.reshape(-1, 3), quads(3, 7), uv.reshape(-1, 2), 'slice', (.56, .52, .47), flip=q)
    y = FLOOR + H + .002
    # what stands on it
    with k.at((-1.62, y, .10), yaw=8): scales(k)
    openbook(k, (-.98, y, -.10), 176, .95); k.lathe([(0, 0), (.026, 0), (.030, .02), (.022, .038), (.014, .042), (.016, .050), (.011, .049), (0, .02)], 'glaze', 12, INK) if False else None
    with k.at((-.66, y, -.14)): k.lathe([(0, 0), (.028, 0), (.032, .018), (.026, .036), (.013, .042), (.016, .050), (.010, .048), (0, .03)], 'glaze', 14, NIGHT)
    with k.at((-.86, y + .045, -.08), yaw=150):
        with k.group('Quill', (0, 0, 0)): quill(k, SKY)
    bellring(k, (-.42, y, .24))
    with k.at((.34, y, -.14)): k.lathe([(0, 0), (.045, 0), (.062, .03), (.058, .09), (.036, .135), (.040, .16), (.034, .158), (0, .10)], 'glaze', 18, SKY); bouquet(k, (0, .12, 0), .12, .30, 15)
    with k.at((-1.98, y, -.18)): candle(k, (0, 0, 0), .20, .030, dish=BRASS); candle(k, (.09, 0, .03), .11, .024)
    crystal(k, (-1.30, y, .27), .11, LILAC, 5, .35); mushroom(k, (.55, y, .22), .09, tint=TEAL, glow=.5); mushroom(k, (.49, y, .28), .06, tint=TEAL, glow=.5)
    k.spot('counter', (.05, y, .12))
    for i in range(7): jar(k, (x0 + .22 + i * .36, FLOOR + .535, -.10), .07, .17, k.pick([CREAM, SAGE, ROSE, SKY]), 'cloth')
    basket(k, (x0 + .35, FLOOR + .175, -.1), .15, .16, 'wool', handle=False); basket(k, (x0 + 1.0, FLOOR + .175, -.1), .15, .16, 'apples', handle=False); stack(k, (x0 + 1.6, FLOOR + .175, -.1), 4); basket(k, (x0 + 2.2, FLOOR + .175, -.1), .15, .16, 'mushrooms', handle=False)
    k.box((x0 - .12, 0, -.42), (x1 + .14, 1.05, .46))


def scales(k):
    k.lathe([(0, 0), (.08, 0), (.085, .012), (.04, .03), (.016, .05), (.012, .12), (.020, .15), (.010, .18), (.010, .33), (.022, .345), (.014, .365), (.024, .385), (0, .40)], 'metal', 16, BRASS); k.tube([(-.17, .335, 0), (-.09, .362, 0), (0, .345, 0), (.09, .362, 0), (.17, .335, 0)], [.004, .007, .009, .007, .004], 'metal', 7, n=18, tint=BRASS)
    for sx, y in ((-1, .10), (1, .115)):
        c = A(sx * .17, y, 0); [k.tube([(sx * .17, .332, 0), c + A(np.cos(t), .1, np.sin(t)) * .062], .0014, 'metal', 3, n=2, tint=BRASS, caps=False, flip=None) for t in (0, 2.09, 4.19)]
        with k.at(c): k.lathe([(0, 0), (.04, .004), (.066, .016), (.064, .019), (.038, .008), (0, .005)], 'metal', 18, BRASS, flip=None)
    [k.leaves([A(-.17 + k.u(-.03, .03), .112, k.u(-.03, .03))], [k.r.normal(size=3) + [0, .3, 0]], [(0, 1, 0)], .04, .02, SAGE) for _ in range(6)]; [k.ball((.17 + .025 * np.cos(i * 2), .130, .025 * np.sin(i * 2)), .011, 'metal', 1, BRASS) for i in range(3)]


def bellring(k, p):
    with k.at(p): k.lathe([(0, 0), (.055, 0), (.058, .010), (.045, .016), (0, .016)], 'walnut', 16); k.lathe([(.050, .018), (.048, .024), (.040, .045), (.022, .058), (.006, .062), (.006, .072), (.010, .078), (0, .082)], 'metal', 18, BRASS * 1.1, flip=None)


def bay(k, w, h, shelves, depth=.30, arch=.28, tint=LIVE, back=hexc('a3bfb8')):
    """A shelf unit in a carved frame. Local: middle of its foot, back at z 0, front at +Z. shelves: heights."""
    for sx in (-1, 1): k.board((sx * (w / 2 - .035), 0, depth * .5), (sx * (w / 2 - .035), h - arch * .6, depth * .5), depth, .055, 'walnut', up=(sx, 0, 0), wear=1.5, tint=tint); k.board((sx * (w / 2 - .035), 0, depth), (sx * (w / 2 - .035), h - arch * .8, depth), .10, .04, 'wood', up=(0, 0, 1), wear=1.8, tint=tint)
    n = max(3, int(w / .2)); [k.board((-w / 2 + (i + .5) * w / n, .02, .012), (-w / 2 + (i + .5) * w / n, h - .10, .012), w / n - .004, .02, 'paint', up=(0, 0, 1), tint=A(back) * k.u(.93, 1.05), step=.3, back=False) for i in range(n)]
    for y in shelves: k.board((-w / 2 + .05, y - .016, depth * .5), (w / 2 - .05, y - .016, depth * .5), depth - .02, .032, 'wood', wear=1.5, step=.10, cross=2, tint=(.54, .50, .45))
    x = np.linspace(-w / 2 - .02, w / 2 + .02, 21); C = np.c_[x, h - arch + arch * np.sqrt(np.clip(1 - (x / (w / 2 + .03)) ** 2, 0, 1)), np.full(21, depth)]; k.sweep(C, A([(-.07, -.025), (.05, -.025), (.07, .012), (.05, .032), (-.05, .022), (-.07, 0)]), 'wood', (0, 0, 1), tint, crease=40.)
    top = np.stack([np.c_[C[:, :2], np.full(21, .0)], np.c_[C[:, :2], np.full(21, depth)]]); k.add(top.reshape(-1, 3), quads(2, 21), top[..., [2, 0]].reshape(-1, 2), 'walnut', tint, flip=None if False else True); k.add(top.reshape(-1, 3), quads(2, 21), top[..., [2, 0]].reshape(-1, 2), 'walnut', (.45, .43, .41), flip=False)
    k.bloom((0, h + .03, depth + .035), (0, 0, 1), .075, GOLD, 6, HONEY, cup=.15, sway=0, layers=2); k.leaves([(s_ * .06, h + .025, depth + .03) for s_ in (-1, 1)] * 2, [(-1, .1, 0), (1, .1, 0), (-1, -.35, 0), (1, -.35, 0)], [(0, 0, 1)] * 4, .16, .06, SAGE, sway=0, bend=0)


def potions(k):
    """Shelves of bottled light beside the garden door."""
    with k.at((-1.83, FLOOR, -3.63)):
        ys = [.10, .52, .92, 1.30, 1.72, 2.12, 2.48]; bay(k, 1.42, 3.02, ys, .30)
        for y in ys:
            if y in (1.30, 1.72):                                                # kept for what Lily brews
                for i in range(4): k.spot('shelf', (-.45 + i * .30, y, .16)); k.lathe([(0, 0)] * 2, 'wax') if False else None
                continue
            x = -.60
            while x < .60:
                q = k.r.random(); w = .10
                if y < .5: jar(k, (x + .07, y, .15), .075, k.u(.22, .30), k.pick([CREAM, SAGE, CLAY, SKY, ROSE]), k.pick(['cloth', 'wood']), band=k.pick([TEAL, GOLD, None])); w = .19
                elif q < .72: h = k.u(.17, .27); bottle(k, (x + .05, y, .13 + k.u(-.04, .07)), None, h, glow=.10, label=k.r.random() < .45); w = k.u(.10, .135)
                elif q < .84: jar(k, (x + .055, y, .15), .055, k.u(.12, .20), k.pick([CREAM, SAGE, ROSE, SKY, LILAC])); w = .135
                elif q < .92: crystal(k, (x + .04, y, .15), .13, k.pick([LILAC, SKY, TEAL])); w = .11
                else: mushroom(k, (x + .04, y, .16), .10, tint=TEAL, glow=.6); w = .10
                x += w
        k.lamp((0, 2.35, .36), (1, .72, .42), 3.2, size=.05); k.lamp((0, 1.05, .40), (.75, .85, 1), 1.2, size=.10)
    k.box((-2.56, 0, -3.65), (-1.10, 2, -3.28))
    # a stone sink under the corner window, with the pump and the washing-up of a witch
    with k.at((-3.42, FLOOR, -3.62)):
        for sx in (-1, 1): k.block((sx * .52, .38, .27), (.12, .76, .46), 'stone', along=1, wear=2., r=.03)
        k.lathe([(0, 0)], 'stone') if False else None
        for a_, b_ in (((-.72, .84, .05), (.72, .84, .05)), ((-.72, .84, .55), (.72, .84, .55))): k.board(a_, b_, .10, .16, 'stone', wear=1.6, r=.025, tint=(.55, .53, .5))
        for sx in (-1, 1): k.board((sx * .70, .84, .02), (sx * .70, .84, .58), .12, .16, 'stone', wear=1.6, r=.025, tint=(.55, .53, .5))
        k.block((0, .77, .30), (1.36, .04, .5), 'stone', wear=.8); P = np.stack(np.meshgrid(np.linspace(-.65, .65, 14), np.linspace(.09, .51, 6)), -1); V = np.stack([P[..., 0], np.full(P.shape[:2], .868), P[..., 1]], -1); k.add(V.reshape(-1, 3), quads(6, 14), P.reshape(-1, 2), 'glaze', (.18, .30, .32), flip=True, gloss=1.6)
        k.tube([(0, .90, .06), (0, 1.16, .06), (0, 1.22, .12), (0, 1.17, .22), (0, 1.12, .235)], [.03, .028, .026, .022, .024], 'metal', 10, n=22, tint=COPPER * 1.2); k.tube([(0, 1.10, .05), (.05, 1.16, .05), (.13, 1.14, .05)], [.012, .010, .014], 'metal', 7, tint=COPPER * 1.2)
        for i in range(3): bottle(k, (.42 + .10 * i, .92, .055), None, .16, fill=0)
        k.bloom((.12, .872, .33), (0, 1, 0), .05, BLUSH, 7, HONEY, layers=2); k.leaves([(-.2, .871, .3), (-.1, .871, .4), (.25, .871, .42)], [(1, 0, .2), (-.5, 0, 1), (0, 0, -1)], [(0, 1, 0)] * 3, .08, .07, FERN, bend=0, sway=.1); basket(k, (0, .0, .30), .20, .22, 'flowers')
    k.box((-4.4, 0, -3.65), (-2.66, 1, -3.0))


def nook(k):
    """Where customers wait: a cushioned window seat round the corner, a table for tea."""
    seat = FLOOR + .46; pal = [ROSE, SAGE, LILAC, HONEY, SKY, BLUSH]
    k.board((-4.13, seat - .03, 1.24), (-4.13, seat - .03, 3.62), .54, .06, 'wood', wear=1.5, cross=3, round=(.13, 0)); k.board((-3.86, seat - .03, 3.37), (-2.02, seat - .03, 3.37), .54, .06, 'wood', wear=1.5, cross=3, round=(0, .13))
    n = 9; [k.board((-3.90, FLOOR, 1.30 + (i + .5) * (1.82 / n)), (-3.90, seat - .06, 1.30 + (i + .5) * (1.82 / n)), 1.82 / n - .005, .028, 'paint', up=(1, 0, 0), tint=A(.355, .405, .345) * k.u(.9, 1.1), step=.3, back=False) for i in range(n)]
    n = 9; [k.board((-3.88 + (i + .5) * (1.84 / n), FLOOR, 3.14), (-3.88 + (i + .5) * (1.84 / n), seat - .06, 3.14), 1.84 / n - .005, .028, 'paint', up=(0, 0, -1), tint=A(.355, .405, .345) * k.u(.9, 1.1), step=.3, back=False) for i in range(n)]
    for p, r_ in (((-4.13, seat, 1.24), 0), ((-2.04, seat, 3.37), 0)): k.block(A(p) - [0, .23, 0], (.54 if r_ == 0 and p[2] < 2 else .05, .46, .05 if p[2] < 2 else .54), 'walnut', along=1, wear=1.4, cross=2)
    with k.at((-4.12, seat, 2.20)): k.cushion(.52, 1.84, .10, 'damask', ROSE, 16, piping=GOLD, puff=.22)
    with k.at((-3.10, seat, 3.37)): k.cushion(1.46, .50, .10, 'damask', ROSE, 16, piping=GOLD, puff=.22)
    with k.at((-4.12, seat, 3.37)): k.cushion(.52, .50, .10, 'damask', ROSE, 14, piping=GOLD, puff=.25)
    for (x, z, yw, pt, s), t, m in zip(((-4.24, 1.52, 90, 62, .40), (-4.23, 2.0, 80, 64, .36), (-4.22, 3.42, 135, 62, .42), (-2.95, 3.50, 180, 64, .40), (-2.50, 3.49, 172, 62, .36)), pal, ('embroidery', 'starcloth', 'quilt', 'embroidery', 'starcloth')):
        with k.at((x, seat + .30, z), yaw=yw, pitch=pt):
            with k.at((0, -.07, 0)): k.cushion(s, s, .15, m, NEUTRAL if m != 'embroidery' else t, 14, piping=k.pick([GOLD, CREAM]))
    drape(k, [(-4.36, seat + .52, 2.70), (-4.05, seat + .13, 2.72), (-3.84, seat + .10, 2.74), (-3.80, seat - .28, 2.76)], .52, 'knit', CREAM)
    with k.at((-3.05, FLOOR, 2.28)):                                                   # the tea table: a slice of a great log on a forked root
        k.lathe([(0, .60), (.33, .60), (.36, .618), (.355, .652), (.335, .662)], 'bark', 30, (.58, .54, .48), wob=.05); a = np.linspace(0, 2 * np.pi, 31); a[-1] = 0; rr = np.linspace(0, 1, 6)
        w_ = .337 * (1 + .05 * np.sin(3 * a)); V = np.stack([np.outer(rr, np.cos(a) * w_), np.full((6, 31), .662), np.outer(rr, np.sin(a) * w_)], -1); k.add(V.reshape(-1, 3), quads(6, 31), np.stack([.5 + .43 * np.outer(rr, np.cos(a)), .5 + .43 * np.outer(rr, np.sin(a))], -1).reshape(-1, 2), 'slice', (.58, .55, .5), flip=True, gloss=1.4)
        for i in range(4): t = i * 1.571 + .4; k.limb([(np.cos(t) * .30, 0, np.sin(t) * .30), (np.cos(t) * .13, .10, np.sin(t) * .13), (np.cos(t + .8) * .05, .32, np.sin(t + .8) * .05), (np.cos(t + 1.3) * .20, .61, np.sin(t + 1.3) * .20)], [.028, .038, .042, .030], 9)
        k.lathe([(0, .664), (.19, .664), (.20, .666), (0, .667)], 'embroidery', 26, flip=None); 
        with k.group('Teapot', (0, .668, 0)): teapot(k, (0, .668, 0), ROSE, CREAM, yaw=30)
        teacup(k, (.20, .664, .10)); teacup(k, (-.10, .664, -.20), SKY, GOLD); k.spot('steam', (.20, .73, .10))
        with k.at((-.17, .664, .14)): k.lathe([(0, 0), (.05, .002), (.095, .014), (.093, .018), (.05, .006), (0, .006)], 'glaze', 18, CREAM); [k.ball((np.cos(t) * .045, .022, np.sin(t) * .045), (.028, .011, .028), 'fleece', 1, (.46, .33, .18), lump=.1) for t in (0, 1.6, 3.1, 4.7)]
        k.box((-.30, 0, -.30), (.30, .7, .30))
    stool(k, (-2.42, FLOOR, 2.02), .44, .17, SAGE); stool(k, (-3.28, FLOOR, 1.55), .42, .17, LILAC)
    rug(k, (-2.95, FLOOR, 2.20), 1.95, 0, 'roundrug', round_=True)
    k.box((-4.4, 0, 1.22), (-3.86, .5, 3.65)); k.box((-3.86, 0, 3.10), (-2.0, .5, 3.65))
    shelf(k, 'left', 2.72, 3.52, 1.86, .19, [('book', 2), ('succulent', 1), ('book', 1)]); shelf(k, 'left', 2.76, 3.46, 2.32, .17, [('jar', 1), ('candle', 2), ('trail', 1)])
    k.box((-4.4, 0, 1.22), (-4.0, 1.2, 3.65))


def drape(k, pts, w, mat, tint, folds=3):
    """A blanket thrown over something."""
    C = spline(pts, 26); n, m = 26, 22; T_ = unit(np.gradient(C, axis=0)); S = A(0, 0, 1); N = unit(np.cross(S, T_)); u = np.linspace(-.5, .5, m); sd = k.seed(); v = np.linspace(0, 1, n)
    P = C[:, None] + S * (u * w)[None, :, None] * (1 - .12 * np.sin(np.pi * v))[:, None, None] + N[:, None] * (.012 + .016 * (1 + np.sin(u[None] * 2 * np.pi * folds + 2 * smooth1(v * 3, sd)[:, None])))[..., None] * np.sign(N[13] @ A(1, 1.2, 0)); k.sheet(P, mat, tint=tint, thick=.014)


def stairs(k):
    """Seventeen thick treads up the wall, a runner, and a banister that is still alive."""
    x0, x1, foot, top = STAIR['x0'], STAIR['x1'], STAIR['foot'], STAIR['top']; n = 17; run = foot - top; rise = UP; slope = rise / run; yat = lambda z: (foot - z) * slope
    pal = [ROSE, SAGE, HONEY, SKY, LILAC, BLUSH, TEAL]
    for i in range(n):
        y = (i + 1) * rise / n; z = foot - (i + .5) * run / n; d = run / n
        k.board((x0 - .045, y - .028, z + .012), (x1 + .02, y - .028, z + .012), d + .055, .056, 'wood', wear=1.7, step=.13, cross=1, tint=(.54, .50, .45), r=.016)
        zf = z + d / 2 - .012; k.board((x0 + .01, y - rise / n / 2 - .02, zf), (x1, y - rise / n / 2 - .02, zf), rise / n - .035, .018, 'paint', up=(0, 0, 1), tint=lerp(A(CREAM), A(pal[i % 7]), .55), step=.3, back=False)
        t = pal[(i + 3) % 7]                                                       # a painted flower border on each riser
        for j in range(5):
            c = A(x0 + .20 + j * .25, y - rise / n / 2 - .012, zf + .0105)
            for q in range(6): a = q * np.pi / 3 + j; e = A(np.cos(a), np.sin(a), 0); f = A(-e[1], e[0], 0); r_ = .036 if j % 2 == 0 else .022; k.add([c + e * .005, c + e * r_ * .6 + f * r_ * .32, c + e * r_, c + e * r_ * .6 - f * r_ * .32], [[0, 1, 2], [0, 2, 3]], [[0, 0]] * 4, 'linen', t if j % 2 == 0 else CREAM, N=[[0, 0, 1]] * 4, flip=False if np.cross(e, f)[2] < 0 else True)
    # runner carpet down the middle
    P = []; v = 0; V_ = []; xs = np.linspace(x0 + .30, x1 - .32, 11)
    for i in range(n - 1, -1, -1):
        y = (i + 1) * rise / n; z = foot - (i + .5) * run / n; d = run / n
        for yy, zz in ((y + .006, z - d / 2 + .02), (y + .008, z + d / 2 - .01), (y + .002, z + d / 2 + .036), (y - .03, z + d / 2 + .045), (y - .055, z + d / 2 + .010), (y - rise / n + .02, z + d / 2 + .004)): P.append((yy, zz))
    P = A(P); L_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; G = np.stack([np.stack([xs + .008 * smooth1(yy * 3 + xs, 3), np.full(11, yy), np.full(11, zz)], -1) for yy, zz in P]); uv = np.stack(np.broadcast_arrays(np.linspace(0, 1, 11)[None], (L_ / 1.15)[:, None]), -1)
    k.add(G.reshape(-1, 3), quads(len(P), 11), uv.reshape(-1, 2), 'runner', flip=False, shift=False)
    for i in range(n): z = foot - i * run / n - .006; k.tube([(xs[0] - .05, i * rise / n + .016, z + .016), (xs[-1] + .05, i * rise / n + .016, z + .016)], .006, 'metal', 6, n=2, tint=BRASS)
    # the string board, and shelves let in under it
    nb = 14
    for i in range(nb):
        z1, z0 = foot - i * run / nb, foot - (i + 1) * run / nb; zc = (z0 + z1) / 2; h = yat(zc) - .10
        if h < .2 or 1.0 < i < 0: continue
        if any(a < zc < b for a, b, _ in ((.62, 1.42, 0), (-.42, .42, 0), (-1.55, -.62, 0))): 
            lo = {0: 1.02, 1: 1.55, 2: 2.05}[0 if zc > .6 else (1 if zc > -.5 else 2)]
            if h > lo + .1: k.board((x0, FLOOR + lo, zc), (x0, FLOOR + h, zc), (z1 - z0) - .005, .03, 'paint', up=(-1, 0, 0), tint=A(CREAM) * .96 * k.u(.95, 1.03), step=.3, back=False)
            continue
        k.board((x0, FLOOR, zc), (x0, FLOOR + h, zc), (z1 - z0) - .005, .03, 'paint', up=(-1, 0, 0), tint=A(CREAM) * .96 * k.u(.95, 1.03), step=.3, back=False)
    s = A(0, slope, -1) / np.hypot(1, slope); k.board((x0 - .01, yat(foot) - .02 + .0, foot + .02), (x0 - .01, yat(top) - .06, top), .26, .05, 'walnut', up=(-1, 0, 0), wear=1.8, step=.16)
    for z0, z1, H, rows in ((.62, 1.42, 1.02, 2), (-.42, .42, 1.55, 3), (-1.55, -.62, 2.05, 4)):
        with k.at((x0 + .30, FLOOR, (z0 + z1) / 2), yaw=-90):
            w = z1 - z0; ys = [.06 + (H - .15) * j / rows for j in range(rows)]; bay(k, w, H, ys, .30, .16)
            for j, y in enumerate(ys):
                if z0 == .62 and j == 0: basket(k, (-.18, y, .15), .13, .14, 'bread', handle=False, squash=.9); basket(k, (.17, y, .15), .13, .14, 'apples', handle=False, squash=.9); continue
                kd = k.pick(['jars', 'soap', 'books', 'pots', 'candles']) if j else 'jars'; x = -w / 2 + .10
                while x < w / 2 - .08:
                    if kd == 'jars': jar(k, (x + .03, y, .15), .055, k.u(.12, .20), k.pick([CREAM, SAGE, ROSE, SKY, HONEY])); x += .135
                    elif kd == 'soap': stackcakes(k, (x + .03, y, .16)); x += .15
                    elif kd == 'books': books(k, (-w / 2 + .07, y, .12), w - .14); break
                    elif kd == 'pots': pot(k, (x + .05, y, .16), .055, .09, k.pick([CLAY, CREAM, TEAL]), k.pick(['succulent', 'fern', 'daisies']), size=.6); x += .19
                    else: candle(k, (x + .02, y, k.u(.10, .20)), k.u(.08, .18), k.u(.020, .03), lit=False, tint=k.pick([CREAM, ROSE, SAGE, LILAC])); x += .075
    k.lamp((2.55, 1.2, .9), (1, .74, .45), 2.6, size=.06)
    # banister
    rail = [(x0 - .07, FLOOR + .30, foot + .24), (x0 - .06, FLOOR + .95, foot + .13), (x0 - .06, yat(foot) + 1.02, foot - .12)] + [(x0 - .06 + .025 * np.sin(t * 5), yat(lerp(foot, top, t)) + .96 + .03 * np.sin(t * 9), lerp(foot, top, t)) for t in np.linspace(.12, .80, 9)]
    k.limb(rail, np.r_[.085, .066, .052, np.full(9, .042)], 12, tint=(.60, .56, .50), ridge=.10); k.limb([(x0 - .20, 0, foot + .42), (x0 - .11, .14, foot + .29), (x0 - .07, .42, foot + .22)], [.04, .07, .085], 10, tint=(.6, .56, .5)); k.limb([(x0 + .10, 0, foot + .40), (x0 - .02, .12, foot + .29), (x0 - .07, .40, foot + .22)], [.035, .06, .08], 10, tint=(.6, .56, .5)); k.limb([(x0 - .26, 0, foot + .14), (x0 - .14, .11, foot + .21), (x0 - .07, .36, foot + .22)], [.035, .05, .07], 9, tint=(.6, .56, .5))
    C = spline(rail, 90)
    for i in range(14):
        t = .07 + i * .055; z = lerp(foot, top, t); y = yat(z); j = int(np.argmin(np.abs(C[8:, 2] - z))) + 8; wv = .05 * np.sin(i * 2.1); k.limb([(x0 - .035, y - .04, z), (x0 - .05 + wv * .3, y + .32, z + wv), (x0 - .06 - wv * .2, y + .64, z - wv * .8), C[j]], [.024, .017, .016, .024], 7, tint=(.6, .56, .5), ridge=.10)
    for i in range(12, 86, 4): d = unit(k.r.normal(size=3) + [-.4, .5, 0]); k.sprig([C[i], C[i] + d * .09, C[i] + d * .17 - [0, .03, 0]], .055, .034, k.pick([FERN, MOSS, SAGE]), .03, .003, stem=(.5, .46, .42)); 
    for i in range(14, 86, 9): k.bloom(C[i] + [-.05, .03, 0], (-1, .4, k.u(-.4, .4)), .034, BLUSH, 5, HONEY, emit=.45); 
    for i in (22, 50, 78): k.lamp(C[i] + [-.14, .10, 0], (1, .82, .74), 1.6, kind='magic', size=.08)
    k.spot('newel', C[7] + [0, .16, 0]); lantern(k, C[8] + [0, .045, .0], 1.05, power=7)
    k.box((x0 - .02, 0, top), (x0 + .30, 1.0, foot - 1.2))
    for i, (z, y, w_, h_, p_) in enumerate(((1.18, 2.30, .0, 0, 0), (.15, 3.02, .52, .40, 11), (-.75, 3.05, .34, .44, 9))):
        if w_: picture(k, R.pt('right', z, y, .02), w_, h_, p_, yaw=-90, style=i)


def stackcakes(k, p):
    for i in range(3):
        with k.at(A(p) + [0, .021 + i * .043, 0], yaw=k.u(-12, 12)): k.block((0, 0, 0), (.075, .040, .055), 'wax', wear=.6, tint=k.pick([ROSE, SAGE, LILAC, HONEY, BLUSH]), r=.010, cross=0); k.block((0, 0, 0), (.022, .0415, .057), 'parchment', wear=0, r=.002, cross=0)


def hutch(k):
    """A dresser of teas and gifts between the garden door and the stair."""
    with k.at((1.98, FLOOR, -3.62)):
        cab = lambda: cabinet(k, 1.62, .50, .92, 3, 4, (.50, .47, .44)); cab()
        with k.at((0, .925, 0)): bay(k, 1.56, 1.86, [.02, .46, .86, 1.24], .27, .34)
        for y, kd in ((.945, 'plates'), (1.385, 'jars'), (1.785, 'books'), (2.165, 'mix')):
            x = -.66
            if kd == 'books': books(k, (x, y, .11), .84, (.18, .28)); pot(k, (.38, y, .15), .06, .10, CREAM, 'trail', size=.8); continue
            while x < .66:
                if kd == 'plates':
                    if x < -.1: teacup(k, (x + .08, y, .17), k.pick([CREAM, SKY, BLUSH]), k.pick([ROSE, GOLD, TEAL])); x += .17
                    else: jar(k, (x + .06, y, .15), .06, .16, k.pick([CREAM, SKY, ROSE]), 'wood', band=GOLD); x += .16
                elif kd == 'jars': jar(k, (x + .06, y, .15), .062, k.u(.15, .24), k.pick([CREAM, SAGE, ROSE, SKY, HONEY, LILAC]), k.pick(['wood', 'cloth']), band=k.pick([TEAL, GOLD, CREAM])); x += .155
                else: [lambda: crystal(k, (x + .06, y, .15), .16, k.pick([LILAC, SKY, ROSE])), lambda: mushroom(k, (x + .06, y, .15), .13, glow=.3), lambda: candle(k, (x + .06, y, .15), .14, .026), lambda: bottle(k, (x + .06, y, .15), 0, .22, glow=.12)][int(k.r.integers(4))](); x += .19
        top = .945
        with k.at((-.45, top, .40)): basket(k, (0, 0, 0), .13, .12, 'bread')
        teapot(k, (.02, top, .38), SKY, CREAM); jar(k, (.30, top, .40), .055, .12, ROSE); lantern(k, (.62, top, .36), 1.1, power=6); k.box((-.82, 0, 0), (.82, 2.4, .50))


def hangings(k):
    """Overhead: a candle wheel of branches, bunches of herbs, a mobile of moons; on the walls: paintings and painted vines."""
    c = A(.62, 2.86, 1.72)                                                          # the wheel, over the customers' floor
    a = np.linspace(0, 2 * np.pi, 13)[:-1]; ringp = np.c_[np.cos(a) * .50, .02 * np.sin(a * 3), np.sin(a) * .50]
    for j in range(3): k.limb([c + A(np.cos(t + j * 2) * (.48 + .035 * np.sin(t * 3 + j * 2)), .035 * np.sin(t * 2.5 + j * 2.1), np.sin(t + j * 2) * (.48 + .035 * np.cos(t * 3 + j))) for t in np.linspace(0, 6.45, 22)], np.r_[.012, np.full(20, .024), .010], 8, n=64, tint=(.60, .56, .5))
    for t in (0, 2.09, 4.19): k.tube([c + A(np.cos(t) * .48, .02, np.sin(t) * .48), c + [0, .62, 0]], .006, 'linen', 5, n=5, tint=(.40, .30, .18))
    k.tube([c + [0, .60, 0], c + [0, .82, 0]], .010, 'linen', 6, n=3, tint=(.40, .30, .18))
    for i in range(8): p = c + A(np.cos(i * .785) * .50, .035, np.sin(i * .785) * .50); candle(k, p, k.u(.09, .16), .022, dish=BRASS)
    for i in range(20): t = i * .3142; p = c + A(np.cos(t) * .49, -.01, np.sin(t) * .49); d = A(np.cos(t), -.6, np.sin(t)); k.sprig([p, p + d * .06, p + d * .10 - [0, k.u(.06, .16), 0]], .06, .036, k.pick([FERN, SAGE, MOSS]), .032, .003, stem=(.5, .46, .42)); (k.bloom(p + d * .05, d, .030, BLUSH, 5, HONEY, emit=.3) if i % 3 == 0 else None)
    k.lamp(c + [0, .20, 0], (1, .70, .40), 46, size=.22)
    for i, (x, z) in enumerate(((-1.55, -2.45), (-1.2, -2.45), (-.85, -2.45), (.6, -2.45), (.95, -2.45), (1.3, -2.45), (1.65, -2.45), (1.0, .02), (1.36, .02), (1.72, .02), (2.08, .02), (2.44, .02))): herbs(k, (x, 3.33, z + k.u(-.03, .03)), k.u(.30, .44), i)
    lantern(k, (-3.05, 2.42, 2.28), 1.25, power=16, chain=.72); lantern(k, (-.75, 2.52, -.45), 1.15, power=14, chain=.70); lantern(k, (2.05, 2.50, -1.6), 1.15, power=13, chain=.70); lantern(k, (2.35, 2.45, 3.0), 1.0, power=9, chain=.75)
    for y, u, side, w, h, p_, st_ in ((2.28, -1.55, 'front', .0, 0, 0, 0), (1.72, .0, 'left', 0, 0, 0, 0), (2.95, -1.75, 'front', .62, .38, 4, 1), (2.95, 1.75, 'front', .50, .38, 1, 2), (2.45, 3.05, 'left', 0, 0, 0, 0), (3.15, 1.75, 'back', .60, .34, 7, 1), (3.12, 1.25, 'left', .0, 0, 0, 0)):
        if w: picture(k, R.pt(side, u, y, .02), w, h, p_, yaw=R.yaw(side), style=st_)
    f = lambda n, *q: tuple((t, r, c_, m) for t, r, c_, m in q)
    P5, P6, P8 = (ROSE, 5), (LILAC, 6), (CREAM, 8)
    for side, pts, fl, sd in (
        ('front', [(-1.12, 1.15), (-1.20, 1.9), (-1.08, 2.6), (-.55, 3.08), (0, 3.20)], ((.2, .05, ROSE, 5), (.42, .036, HONEY, 6), (.62, .055, BLUSH, 5), (.8, .04, LILAC, 6), (.98, .065, ROSE, 6)), 1), ('front', [(1.12, 1.15), (1.20, 1.9), (1.08, 2.6), (.55, 3.08), (0, 3.20)], ((.25, .05, LILAC, 6), (.5, .055, ROSE, 5), (.72, .036, HONEY, 5)), 2),
        ('front', [(2.42, 1.12), (2.52, 1.9), (2.45, 2.7), (2.9, 3.05), (3.5, 3.0), (3.95, 2.6), (3.98, 1.7)], ((.15, .045, HONEY, 6), (.4, .06, ROSE, 5), (.55, .04, LILAC, 6), (.75, .05, BLUSH, 5)), 3), ('front', [(-3.95, 1.4), (-3.92, 2.4), (-3.5, 2.98), (-2.9, 3.02), (-2.45, 2.6), (-2.40, 1.5)], ((.2, .05, LILAC, 6), (.45, .06, ROSE, 5), (.7, .04, HONEY, 5)), 4),
        ('back', [(1.12, 1.2), (1.10, 2.2), (.95, 2.9), (.4, 3.12), (-.3, 3.12), (-.9, 2.9), (-1.02, 2.2), (-1.02, 1.2)], ((.12, .045, ROSE, 5), (.3, .05, LILAC, 6), (.5, .07, BLUSH, 6), (.7, .045, HONEY, 5), (.88, .05, ROSE, 5)), 5), ('left', [(1.35, 1.2), (1.32, 2.0), (1.42, 2.75), (2.0, 3.0), (2.55, 2.75), (2.62, 2.0)], ((.2, .05, HONEY, 5), (.5, .06, ROSE, 5), (.8, .045, LILAC, 6)), 6),
        ('right', [(2.7, 1.15), (2.62, 2.1), (2.55, 2.8), (2.0, 3.05), (1.45, 2.8), (1.35, 2.3)], ((.25, .05, ROSE, 5), (.55, .06, HONEY, 6), (.8, .045, LILAC, 5)), 7), ('back', [(-3.85, 1.2), (-3.80, 2.3), (-3.45, 2.95), (-2.85, 2.95), (-2.64, 2.4)], ((.3, .05, LILAC, 6), (.6, .06, ROSE, 5)), 8)): mural_leafline(k, R, side, pts, .085, .045, lerp(A(SAGE), A(.5, .47, .42), .15), .055, .009, fl, sd)
    for x0_, x1_, s_ in ((-3.70, -3.30, -1),): pass
    for (s, u) in GROUND_WINDOWS:
        if (s, u) in (('left', -2.0), ('right', 2.0)): continue
        c_ = {'front': (u, GWY, R.hd), 'back': (u, GWY, -R.hd), 'left': (-R.hw, GWY, u), 'right': (R.hw, GWY, u)}[s]
        with k.at(c_, yaw=R.yaw(s)):
            k.tube([(-.72, .86, .13), (0, .865, .13), (.72, .86, .13)], .012, 'metal', 8, n=7, tint=BRASS); [k.ball((q * .74, .86, .13), .022, 'metal', 1, BRASS) for q in (-1, 1)]
            for sd_ in (-1, 1): curtain(k, *((-.70, -.05) if sd_ < 0 else (.05, .70)), -.66, .85, .12, 'embroidery', NEUTRAL, tie=-.12, side=sd_, trim=ROSE)
            x = -.36
            for kd in k.pick([('fern', 'daisies', 'candle'), ('succulent', 'moonflower', 'candle'), ('daisies', 'trail', 'crystal')]):
                p = (x, -.625 - .06, .10)
                if kd == 'candle': candle(k, p, .09, .024, dish=BRASS)
                elif kd == 'crystal': crystal(k, p, .12, SKY)
                else: pot(k, p, .055, .09, k.pick([CLAY, CREAM, SKY, ROSE]), kd, size=.65)
                x += .34
    # things by the doors: a broom, a mat, a barrel of walking sticks, boots
    rug(k, (0, FLOOR, 2.85), 1.35, .85, 'runner', yaw=90, tint=(.5, .47, .5)); rug(k, (1.35, FLOOR, -1.35), 1.5, 2.3, 'runner', yaw=0)
    with k.at((2.62, FLOOR, 3.48), pitch=0, roll=-7):
        k.tube([(0, .30, 0), (.01, .9, 0), (0, 1.55, 0)], [.014, .015, .013], 'walnut', 8, rough=.08); a_ = np.arange(70) * 2.4; q_ = .05 * np.sqrt(np.arange(70) / 70); k.leaves(np.c_[np.cos(a_) * q_ * .5, np.full(70, .42), np.sin(a_) * q_ * .5], np.c_[np.cos(a_) * q_ * 3.5, np.full(70, -1), np.sin(a_) * q_ * 2.], np.tile([0, 0, 1.], (70, 1)), k.r.uniform(.34, .42, 70), .012, A(.58, .46, .24), 'fleece' if False else 'petal', sway=0, bend=.02, rows=2)
        for y in (.36, .40): k.lathe([(.040, y), (.046, y + .006), (.040, y + .012)], 'linen', 10, ROSE, flip=None)
    pot(k, (2.12, FLOOR, 3.42), .17, .30, TEAL, 'broad', size=2.0, band=GOLD); pot(k, (1.35, FLOOR, 3.45) if False else (4.18, FLOOR, 3.42), .13, .24, CLAY, 'fern', size=1.6, band=CREAM)


def afloat(k):
    """What the house keeps in the air by itself."""
    floats(k, 'FloatsA', (1.15, 2.78, 2.35), 5, .75); floats(k, 'FloatsB', (-1.55, 2.72, 2.55), 4, .55)
    with k.at((-2.55, 2.02, 2.72), yaw=205, pitch=-22):
        with k.group('HoverBook', (0, 0, 0)): openbook(k, (0, 0, 0), s=1.05)


def make(k):
    shell(k); ceiling(k); station(k); tree(k); counter(k); potions(k); nook(k); stairs(k); hutch(k); hangings(k); afloat(k)
