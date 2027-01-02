#!/usr/bin/env python3
"""Carves broken rock for the foot of the Wall on the outpost's side: buttresses, leaning slabs, joints, beds that
stand out as ledges, fallen blocks along the ground. Eight pieces side by side, from the ground to about 130 m.

  tools/wall/bake_all.sh        (dump_face.gd, this, pack_foot.gd, bake_wings.gd, side by side; about 5 min)

The rock stands before the plain face (WallShape) and sinks back into it at its upper edge, its ends and round the
great fissure, whose own rock belongs to the cave (tools/cave)."""
import os, sys
os.environ["OMP_NUM_THREADS"] = os.environ["OPENBLAS_NUM_THREADS"] = "1"      # or the four workers wait for each other for ever
import multiprocessing as mp
import numpy as np
from scipy import ndimage as nd
from skimage.measure import marching_cubes

src = sys.argv[1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import maw
MAW = 'maw' in sys.argv[2:]                  # the great columns and splinters round the fissure (maw.py)
W, H = 801, 161
WING = 'wing' in sys.argv[2:]                # the long wings, out to the ends of the mountain: coarser
HIGH = 'high' in sys.argv[2:]                # the great face over the foot, in pieces two and a half times as big
if HIGH:
    GX, GY, G, PRE, Q = 680., -60., 2., 'h_', 2.5
    STEP, X0, X1, TILES = 2.4, -604.8, 604.8, 6
    Y0, Y1, D0, D1 = 84., 756., -42., 46.
else:
    GX, GY, G, PRE, Q = 400., 10., 1., '', 1.
    STEP, X0, X1, TILES = 0.775, -372., 372., 8
    Y0, Y1, D0, D1 = -8., 138., -6., 15.
if MAW: STEP, X0, X1, TILES, Y0, Y1, D0, D1 = 1.15, -156.4, 156.4, 4, -6., 262., -4., 52.
STARTS = [X0 + k * (X1 - X0) / TILES for k in range(TILES)]
if WING:
    wide, STEP, mid, n = (403.2, 3.6, 604.8, 4) if HIGH else (186., 1.55, 372., 10)
    STARTS = [-mid - wide * (k + 1) for k in range(n)][::-1] + [mid + wide * k for k in range(n)]
    X0, X1, TILES = 0., wide * 2 * n, 2 * n
    GX, G, PRE = (2400., 4., 'H') if HIGH else (2320., 2., 'w')
W, H = int(2 * GX / G) + 1, int((720 if HIGH else 160) / G) + 1
def grid(name, *more):
    if WING:
        w = (W - 1) // 4 + 1
        q = [np.fromfile(f'{src}/{PRE}{k}_{name}.bin', 'f4').reshape(H, w, *more) for k in range(4)]
        return np.concatenate([a[:, :-1] for a in q[:3]] + [q[3]], 1)
    return np.fromfile(f'{src}/{PRE}{name}.bin', 'f4').reshape(H, W, *more)
F, EDGE, SUNK, CLAW, COL = grid('z').astype('f8'), grid('edge'), grid('sunk'), grid('claw'), grid('col', 3)
S = nd.gaussian_filter(F + CLAW, tuple(q / (2 if WING else 1) for q in ((15, 11) if HIGH else (7, 9))))            # what the rock is carved on

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def rnd(n, k):
    return np.modf(np.abs(np.sin(n * (12.9898 + k * 3.7) + k * 4.1)) * 43758.5453)[0]

rng = np.random.default_rng(11)
N2 = rng.random((128, 128))

def noise(x, y, size, k=0):                  # -1..1, smooth
    q = np.stack([x / size + 7.3 * k, y / size + 3.1 * k]); f = np.floor(q); t = q - f
    return nd.map_coordinates(N2, f + t * t * (3 - 2 * t), order=1, mode='grid-wrap') * 2 - 1

def at(f, x, y):
    return nd.map_coordinates(f, [(y + GY) / G, (x + GX) / G], order=1, mode='nearest')

def broken(x, y, wide, tall, seed, tilt, soft):
    """Rock split into pieces, each with a flat face of its own that leans its own way: (how far out, joint 0..1)."""
    row = np.floor(y / tall)
    best = [np.full(x.shape, 9e9), np.full(x.shape, 9e9)]; val = [np.zeros(x.shape), np.zeros(x.shape)]
    i, j = np.floor(x / wide), row
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            n = (i + a) * 57. + (j + b) * 131. + seed * 17.
            px, py = i + a + .12 + .76 * rnd(n, 1), j + b + .12 + .76 * rnd(n, 2)
            dx, dy = (x / wide - px), (y / tall - py)
            # rock splits along straight lines: a mixed norm keeps the pieces angular
            d = np.maximum(np.abs(dx + dy * (rnd(n, 6) - .5) * .5), np.abs(dy)) * .65 + np.hypot(dx, dy) * .35
            v = rnd(n, 3) * 2 - 1 + dx * (rnd(n, 4) - .5) * 2 * tilt + dy * (rnd(n, 5) - .5) * 2 * tilt
            near = d < best[0]
            best[1] = np.where(near, best[0], np.minimum(best[1], d)); val[1] = np.where(near, val[0], np.where(d <= best[1], v, val[1]))
            best[0] = np.where(near, d, best[0]); val[0] = np.where(near, v, val[0])
    gap = (best[1] - best[0]) * min(wide, tall)
    k = .5 + .5 * ss(0., soft, gap)
    return val[0] * k + val[1] * (1 - k), 1 - ss(0., soft * 1.4, gap)

def out(x, y, tone=False):
    if HIGH:
        o = piece(x / Q + 900., y / Q + 300., tone)
        return o if tone else o * Q * .95 - 8. - at(CLAW, x, y)
    return piece(x, y, tone)

def piece(x, y, tone):
    n1, n2 = noise(x, y * .5, 61., 1), noise(x, y, 19., 2)
    wx, wy = x + n1 * 7 + n2 * 1.6 + y * .10, y + n1 * 9 + n2 * 1.8 + x * .06
    a, ja = broken(wx, wy + 40, 37., 104., 1, 1.5, 1.0)
    b, jb = broken(wx, wy, 13.5, 27., 2, 2.0, .8)
    c, jc = broken(wx * 1.0 + wy * .12, wy, 5.4, 9.0, 3, 2.0, .7)
    e, je = broken(wx, wy - wx * .1, 2.6, 3.4, 4, 1.8, .7)
    # beds: they dip along the Wall, no two as thick, each comes and goes
    l = (wy + noise(x, y, 80., 12) * 13. + np.sin(wy * .11 + x * .008) * 8.) / 19.
    i, f = np.floor(l), l - np.floor(l)
    there = ss(.0, .45, noise(x + i * 911., i * 37., 38., 5))      # none runs far
    ledge = (rnd(i, 1) ** 2 * 3.4 + .5) * there * ss(0., .09, f) * (1 - ss(.55, 1., f) * .8)
    rough = .45 + .55 * ss(-.4, .5, noise(x, y, 33., 6))        # smooth sheets here, shattered rock there
    o = 3.0 + a * 2.9 + b * 1.6 + (c * .85 + e * .34) * rough + ledge + n1 * .8
    o -= ja * 1.5 + jb * .75 + jc * .3 * rough
    # round the fissure the rock stands in square columns, broken across into blocks
    pillar = 1 - ss(150., 330., np.abs(x) + 30. * n1) if not HIGH else 0.
    if HIGH:
        X = (x - 900.) * Q
        pillar = 1 - ss(170., 430., np.abs(X) + 50. * n1)
    if np.any(pillar > 0):
        p, jp, own = maw.columns(*((X / 2., (y - 300.) * Q / 2.) if HIGH else (x, y)))
        o = o * (1 - pillar) + pillar * (3.6 + p * 3.6 + b * .5 + (c * .55 + e * .3) * rough - jp * 1.7 - jc * .3 * rough)
    if not tone: return o
    # every piece broke off at another time and lies in its own bed: its own shade, and damp in the joints between
    if np.any(pillar > 0):
        a = a * (1 - pillar) + pillar * (rnd(own, 41) * 2 - 1); ja = ja * (1 - pillar) + pillar * jp; jb = jb * (1 - .7 * pillar)
    shade = 1 + a * .10 + b * .13 + c * .07 * rough + (rnd(i, 2) - .5) * .22 * there
    return shade * (1 - .42 * ja) * (1 - .34 * jb) * (1 - .16 * jc * rough), np.clip(b * .5 + rnd(i, 3) - .5, -1, 1)

def great(x, y, d):
    """The maw, below 0: rock."""
    m = maw.mass(x, y)
    into = np.sign(x) * d * .8                      # its sides show the same broken blocks as its front
    front = m + piece(x + into, y, False) * ss(0., 9., m) - 3.6 * ss(0., 9., m) - 2.5 * (1 - ss(0., 5., m))
    cl, jl, _ = maw.columns(x + into * .5, y, 15., 36., 9)                # the tall square columns, stacked block on block
    front = front + (cl * 4.6 - jl * 2.6) * ss(4., 16., m)
    v = (d - front) * .7
    dd = d - np.clip(at(F, x, y) + .6, 0., 14.)      # before the plain face as it really lies
    b, jb, _ = maw.columns(d * 1.1 + 400. + 50. * np.sign(x), y, 9., 15., 3)
    b2, _, _ = maw.columns(x * 1.0 + 700., y, 8., 13., 4)
    # A funnel: it narrows to the cave's own mouth all the way in, down broken steps no two of which are as deep.
    u = (dd + b * 3.2 + b2 * 2.6) / 6.5
    # Behind the brim it is hollow at once, so that the splinters stand free before the dark.
    deep = np.clip(6.5 * (np.floor(u) + ss(.45, .95, u - np.floor(u))) / 20., 0., 1.1)
    deep = np.maximum(deep * .7 + .3 * np.clip(dd / 20., 0., 1.1), 1e-6) ** .4 * ss(.3, 3.5, dd)
    shut = -7. * (1 - ss(2., 9., dd)) * ss(88., 97., y)              # over the cave's mouth it closes at the back
    half = (maw.cave_half(y) + .9) * (1 - np.minimum(deep, 1.)) + maw.hole_half(y) * deep + shut
    mid = maw.cave_mid(np.minimum(y, 95.)) * (1 - np.minimum(deep, 1.)) + maw.hole_mid(y) * np.minimum(deep, 1.)
    torn = ss(3., 12., d) * ss(-2., 16., y)
    e = np.abs(x - mid) - half + (b * 1.6 + b2 * 1.4 - jb * 1.2) * torn
    v = np.maximum(v, -e * .6)
    v = np.maximum(v, -(maw.cleft(x, y) + b * 2.2 + b2 * 1.4 - jb * .8) * .8 - 30. * (dd < 3.2))
    fade = ss(6., 12., d)
    c, jc = broken(x + d, y, 5., 8., 9, 1.6, .7)
    return v + jc * .12 * fade                       # (the splinters: shards.py)

def solid(x, y, d):
    """Below 0: rock. d: metres before the smooth face."""
    if MAW: return great(x, y, d)
    o = out(x, y + .32 * d)
    f = at(F, x, y) - at(S, x, y)
    sunk = at(SUNK, x, y)
    if HIGH:
        keep = ss(.03, .55, sunk)
        return (d - (o * keep + (f - 1.6) * (1 - keep))) * .8
    edge = at(EDGE, x, y)
    top = 110. + 30. * noise(x, y * .25, 58., 7) + 13. * noise(x, y * .4, 15., 8)    # ends in tongues, never along a line
    buried = 1 - ss(13., 18., maw.mass(x, y, False))              # behind the maw nobody sees it
    keep = buried * (1 - ss(0, 1, (y - np.minimum(top - 14., 108.)) / 26.)) * ss(4., 17., edge + 3. * noise(x, y, 9., 9)) * ss(2228., 2170., np.abs(x) + 6. * noise(x, y, 15., 10))
    o = np.maximum(o, f + .35) * keep + (f - 1.6 - 50 * sunk) * (1 - keep)
    return (d - o) * .8

def boxes(x0, x1):
    r = np.random.default_rng(int(x0) + 9000); made = []
    if HIGH or MAW: return made
    for _ in range(int((x1 - x0) * .42)):
        big = r.random() ** 3
        s = (.5 + 1.9 * big) * np.array([1., r.uniform(.55, .95), r.uniform(.6, 1.)])
        c = np.array([r.uniform(x0, x1), s[1] * r.uniform(-.25, .45), 2.6 + r.random() ** 1.6 * (3.6 + 2.6 * big)])
        if abs(c[0]) < 60 + 2 * s.max(): continue
        q, _ = np.linalg.qr(np.eye(3) + r.normal(0, .33, (3, 3)))
        made.append((c, s, q))
    return made

def tile(k):
    w = (X1 - X0) / TILES
    x0 = STARTS[k]; x1 = x0 + w
    xs = np.arange(round(x0 / STEP) - 1, round(x1 / STEP) + 2) * STEP          # one row over: the pieces meet on the same corners
    ys, ds = np.arange(Y0, Y1 + STEP, STEP), np.arange(D0, D1 + STEP, STEP)
    pad = 14
    xp = np.arange(-pad, len(xs) + pad) * STEP + xs[0]
    x, y, d = np.meshgrid(xp, ys, ds, indexing='ij')
    v = solid(x, y, d)
    if MAW:      # behind the blocks that line the hole it lies well back, so that none of it pushes through between them
        v = v + 3.8 * ss(17., 25., y) * ss(5., 11., d) * ss(3., 9., np.abs(x - maw.hole_mid(y)) - maw.hole_half(y))      # (and behind the pillars beside it)
        v = v + 3.6 * ss(7., 15., d) * (1 - ss(5., 12., np.abs(x - maw.hole_mid(y)) - maw.hole_half(y))) * ss(-4., 0., maw.hole_half(y) + 3.)
    base = at(S, xp, np.zeros(len(xp)))[:, None, None]
    # what broke off lies at the foot
    for c, s, q in [b for j in (-1, 0, 1) for b in boxes(x0 + j * w, x0 + (j + 1) * w)]:
        i0, i1 = np.searchsorted(xp, [c[0] - s.max() * 1.8, c[0] + s.max() * 1.8]); j1 = np.searchsorted(ys, c[1] + s.max() * 1.8)
        if i1 <= i0: continue
        sl = (slice(i0, i1), slice(0, j1), slice(None))
        p = np.stack([x[sl] - c[0], y[sl] - c[1], d[sl] - c[2]], -1) @ q
        g = np.abs(p) - s
        r = np.linalg.norm(np.maximum(g, 0), axis=-1) + np.minimum(g.max(-1), 0)
        cut = (np.abs(p / s).sum(-1) - 2.15) * s.min() * .55                    # corners knocked off
        v[sl] = np.minimum(v[sl], np.maximum(r, cut))
    if MAW:      # no chip hangs in the air
        lab, n = nd.label(v < 0)
        size = np.bincount(lab.ravel(), minlength=n + 1); loose = size < 2400; loose[0] = False
        for e in (lab[0], lab[-1], lab[:, 0], lab[:, -1], lab[:, :, 0], lab[:, :, -1]): loose[np.unique(e)] = False
        v[loose[lab]] = STEP
    occ = 1 - ss(-.8 * STEP, .8 * STEP, v)
    pos, tri, _, _ = marching_cubes(v[pad:-pad], 0., allow_degenerate=False)
    dark = (nd.gaussian_filter(occ, 2.4) + nd.gaussian_filter(occ, 6.5)) * .5
    o = nd.map_coordinates(dark, (pos + [pad, 0, 0]).T, order=1)
    o = np.clip(.62 - (o - .5) * 2.1, 0, 1)
    if MAW: edge = np.clip(.5 - nd.map_coordinates(nd.gaussian_filter(occ, 1.3), (pos + [pad, 0, 0]).T, order=1), -.3, .3) * 3.3      # 1 on a sharp edge, -1 in a split
    pos = pos * STEP + [xs[0], ys[0], ds[0]]
    # only this piece's own strip, and nothing that lies inside the plain face
    mid = pos[tri].mean(1)
    base2 = at(F if MAW else S, pos[:, 0], pos[:, 1])
    f = at(F, pos[:, 0], pos[:, 1]) - base2
    hid = pos[:, 2] < f - .9 - 50 * at(SUNK, pos[:, 0], pos[:, 1])
    tri = tri[(mid[:, 0] >= xs[1]) & (mid[:, 0] < xs[-2]) & ~hid[tri].all(1)]
    pos[:, 2] += at(S, pos[:, 0], pos[:, 1]) * (0. if MAW else 1.)
    used = np.unique(tri); back = np.full(len(pos), -1); back[used] = np.arange(len(used))
    face = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    n = np.stack([np.bincount(tri.ravel(), np.repeat(face[:, a], 3), len(pos)) for a in range(3)], 1)
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
    if (n[used, 2].mean()) < 0: n = -n; 
    outward = (face[:, 2].mean() > 0)
    pos, n, o, tri = pos[used], n[used], o[used], back[tri]
    if MAW: edge = edge[used]
    c = np.stack([at(COL[:, :, a], pos[:, 0], pos[:, 1]) for a in range(3)], 1)
    d = pos[:, 2] - at(S, pos[:, 0], pos[:, 1]) * (0. if MAW else 1.)
    shade, warm = out(pos[:, 0], pos[:, 1] + .32 * d, True)
    x, y = pos[:, 0], pos[:, 1]
    keep = ss(0., .5, at(SUNK, x, y))[:, None] if HIGH else 1 - ss(62., 126., y + 34. * noise(x, y * .4, 41., 17) + 9. * noise(x, y, 12., 18))[:, None]
    o = .63 + (o - .63) * (.45 + .55 * keep[:, 0])
    if MAW:      # it keeps its own dark at any hour: the deeper in, the blacker
        keep[:] = 1.
        o = np.clip(.60 + (o - .63) * 1.35, 0, 1)
        side = np.abs(x - maw.hole_mid(y)) - maw.hole_half(y)
        ring = np.clip((np.abs(x - maw.hole_mid(y)) - 5.) / np.maximum(maw.hole_half(y) - 3., 3.), 0, 1)      # 0 at the way in, 1 at the brim
        black = (1 - ss(10., 25., d)) * (1 - ss(-1., 6., side)) * (1 - ss(210., 262., y))      # no line anywhere: it goes darker with every step in
        throat = (1 - ss(.55, .95, ring)) * (1 - ss(-1., 6., side)) * (1 - ss(140., 158., y)) * (1 - ss(8., 20., d))      # round the way in the rock is lost in the dark, so that the cave's own edge never shows
        dim = ((1 - .90 * black) * (1 - throat) + .03 + .13 * (1 - throat) * ss(.45, 1., ring))
        c = c * dim[:, None] * (.58 + .42 * ss(50., 160., np.abs(x) + .3 * y))[:, None] * (1.12 - .22 * ss(30., 4., np.abs(side)))[:, None]
        c = c * (1 + black[:, None] * np.array([-.30, .22, .30]))      # what one sees of the dark is cold
        near = maw.steps(x, y) ** 1.3                                            # every step toward it is darker than the last
        # (the splinters and the blocks are cut stone now, shards.py: what is left here lies behind them)
        c = c * (1 - .70 * near)[:, None]
        c = c * (1 + .75 * np.clip(edge, 0, 1) - .55 * np.clip(-edge, 0, 1))[:, None]      # worn pale along its edges, dark in its splits
        o = o * (1 - .6 * black) * (1 - .8 * throat)
        # Between the blocks that line the hole (shards.py): the same dim stone, darker, and black only where they end.
        lt = (.10 + .86 * ss(3., 30., d) ** 1.25)[:, None]; of = ((1 - ss(6., 14., side)) * (1 - ss(34., 44., d)) * ss(-4., 1., maw.hole_half(y) + 3.))[:, None]
        c = c * (1 - of) + of * np.stack([at(COL[:, :, a], x, y) for a in range(3)], 1) * .36 * lt * [.76, .88, .78]
        o = np.maximum(o, .36 * of[:, 0])
    # Round the maw the rock is grey rather than blue, with rust in it; it loses that little by little along the Wall.
    tone = 1 - ss(70., 430., np.hypot(x, .8 * y) + 40. * noise(x, y, 70., 23))
    rust = ss(.05, .6, noise(x, y * .7, 31., 21) + .5 * noise(x, y, 9., 22)) * tone * ((.25 + .75 * ss(4., 34., y)) if MAW else 1.)
    c = c * (1 - .47 * tone[:, None]) * (1 + tone[:, None] * np.array([-.05, .06, -.10])) * (1 + rust[:, None] * np.array([.42, .20, -.20]))
    c = c * (1 + (shade[:, None] * (1 + warm[:, None] * np.array([.07, .015, -.07])) - 1) * keep)
    if not WING:      # only seen in the clefts between the pillars: dark and cool there
        cover = (1 - ss(520., 600., np.abs(x))) * (1 - ss(560., 700., y)) if HIGH else 1 - ss(330., 372., np.abs(x))
        if MAW: cover = cover * ss(14., 44., side)
        c = c * (1 - .66 * cover)[:, None] * (1 + cover[:, None] * np.array([-.10, 0., .12]))
    if outward: tri = tri[:, ::-1]                                            # Godot winds clockwise
    with open(f'{src}/{'wing_' if WING else ''}{'high' if HIGH else 'maw' if MAW else 'foot'}_{k}.bin', 'wb') as h:
        np.array([len(pos), len(tri)], 'i4').tofile(h)
        for a, t in ((pos, 'f4'), (n, 'f4'), (np.concatenate([c, o[:, None]], 1), 'f4'), (tri, 'i4')): np.ascontiguousarray(a).astype(t).tofile(h)
    return len(tri), round(float(pos[:, 2].max()), 1)

def stone(c, x, y):
    """The blocks' own colour: dark and plain beside the maw, by and by that of the Wall as it always was."""
    tone = (1 - ss(70., 430., np.hypot(x, .8 * y) + 40. * noise(x, y, 70., 23)))[:, None]
    rust = (ss(.1, .7, noise(x, y * .7, 31., 21) + .5 * noise(x, y, 9., 22)) * (.25 + .75 * ss(4., 34., y)))[:, None]
    far = (1 - .40 * ss(100., 210., np.abs(x)) * (1 - ss(230., 420., np.abs(x))))[:, None]      # the eye belongs to the hole
    return c * far * (1 - .18 - .82 * tone + tone * .58 * np.array([.90, .92, .80])) * (1 + (.35 + .65 * tone) * rust * np.array([.24, .12, -.12]))

def tall():
    import shards as sh
    def front(x, y):
        keep = ss(.03, .55, at(SUNK, x, y)); f = at(F, x, y) - at(S, x, y)
        return at(S, x, y) + out(x, y) * keep + (f - 1.6) * (1 - keep)
    P, N, W_, UV = sh.build_tall(front); x, y, d = P.T
    c = np.stack([at(COL[:, :, a], x, y) for a in range(3)], 1) * np.where(W_ > .5, 1.5, .88 + .24 * rnd(np.repeat(np.floor(UV[::3, 0] * .05), 3) + np.round(N[:, 0] * 7.), 3))[:, None]
    c = stone(c, x, y); o = .40 + .28 * np.clip(N[:, 2], 0, 1)
    for k, s in enumerate((-1, 1)):
        on = np.repeat(np.sign(P.reshape(-1, 3, 3)[:, :, 0].mean(1) + 1e-6) == s, 3)
        q = np.concatenate([P, N, c, o[:, None], UV], 1)[on].astype('f4')
        u, back = np.unique(np.round(q, 3), axis=0, return_inverse=True); tri = back.ravel().reshape(-1, 3)[:, ::-1]
        with open(f'{src}/tall_{k}.bin', 'wb') as h:
            np.array([len(u), len(tri), 0], 'i4').tofile(h)
            for a, t in ((u[:, :3], 'f4'), (u[:, 3:6], 'f4'), (u[:, 6:10], 'f4'), (u[:, 10:], 'f4'), (tri, 'i4')): np.ascontiguousarray(a).astype(t).tofile(h)
        print('tall', k, len(u), 'points', len(tri), 'triangles')

def shards():
    """The splinters (shards.py), painted like the rock they stand in; how open they lie is read from a coarse block of it all."""
    import shards as sh
    def front(x, y):
        d = np.arange(-4, 56, .7); v = great(np.repeat(x[..., None], len(d), -1), np.repeat(y[..., None], len(d), -1), np.broadcast_to(d, x.shape + d.shape))
        v = np.where(v < 0, d, -9.).max(-1)
        return np.where(np.abs(x) > 148., np.maximum(out(x, y) + at(S, x, y), at(F, x, y)), v)
    (P, N, W, L, UV), solid = sh.build(front)
    for cx, cy, cd, hx, hy in ((-49.8, 27.7, 13.6, 1.3, 1.6), (-91.4, 33.4, 1.8, 3.8, 4.0), (26., 10.2, .2, 1.1, 1.7), (30., 7., 0., 3.2, 5.2), (1.2, 74., -3.2, 3.8, 5.2), (1., 75.5, 2.2, 3.4, 5.6)):                # a gap between blocks that one could drop into and not leave (way_out_test)
        q = np.array([[cx + a * hx, cy + b * hy, cd + e * hx] for a in (-1, 1) for b in (-1, 1) for e in (-1, 1)])
        solid = np.concatenate([solid, q[np.array([[2, 3, 7], [2, 7, 6], [0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [1, 5, 7], [1, 7, 3], [0, 2, 6], [0, 6, 4]])]])
        for h in np.arange(cy - hy, cy + hy, .9): solid = np.concatenate([solid, [[[cx - hx, h, cd - hx], [cx + hx, h, cd - hx], [cx + hx, h, cd + hx]], [[cx - hx, h, cd - hx], [cx + hx, h, cd + hx], [cx - hx, h, cd + hx]]]])      # nobody fits in it from below either
    # Over all that is solid lies a steep roof (never seen): whoever comes down from above slides off it and into no cranny.
    V = solid.reshape(-1, 3); V = V[(V[:, 1] > 20.) & (V[:, 1] < 42.)]; xs = np.arange(-168., 169., 4.)
    f = np.array([max([V[np.abs(V[:, 0] - q) < 7., 2].max(initial=4.), 4.]) for q in xs]) + .5
    lo = np.stack([xs, np.full(len(xs), 31.), f], 1); hi = np.stack([xs, 31. + 1.5 * (f + 6.), np.full(len(xs), -6.)], 1)
    roof = np.concatenate([np.stack([lo[:-1], lo[1:], hi[1:]], 1), np.stack([lo[:-1], hi[1:], hi[:-1]], 1)]); solid = np.concatenate([solid, roof, roof[:, ::-1]])      # (solid from both sides)
    g = 1.7; x, y, d = np.meshgrid(np.arange(-154, 154, g), np.arange(-12, 240, g), np.arange(-6, 62, g), indexing='ij')
    occ = (great(x, y, d) < 0).astype('f4')
    # the slabs themselves, by points strewn inside them
    r = np.random.default_rng(5); T = P.reshape(-1, 3, 3); m = T.mean(1) - N[::3] * r.uniform(.3, 1.6, (len(T), 1))
    near = np.abs(m[:, 0]) < 152; m = m[near]
    i = np.round((m - [-154, -12, -6]) / g).astype(int); ok = ((i >= 0) & (i < occ.shape)).all(1); i = i[ok]; occ[i[:, 0], i[:, 1], i[:, 2]] = 1
    at3 = lambda f, q: nd.map_coordinates(f, ((q - [-154, -12, -6]) / g).T, order=1, mode='nearest')
    out_ = P + N * 2.2; wide = P + N * 6.
    o = 1 - .62 * at3(nd.gaussian_filter(occ, .9), out_) - .85 * at3(nd.gaussian_filter(occ, 2.6), wide)
    o = np.clip(.12 + .85 * o, .04, .95)
    x, y, d = P.T
    base = np.stack([at(COL[:, :, a], x, y) for a in range(3)], 1)
    lit = ss(-3., 12., d - maw.mass(x, y))                                    # out of the Wall's shade into the light
    near = maw.steps(x, y) ** 1.3
    front = np.where(L >= 1, .42 + .58 * lit, L)
    c = base * .58 * front[:, None] * (1 + np.array([.95, .90, .78]) * (.35 + .65 * ss(4., 34., y))[:, None])
    big = L > 1.5                                                             # the Wall's own blocks: darker with every step in
    side = np.abs(x - maw.hole_mid(y)) - maw.hole_half(y)
    c = np.where(big[:, None], base * ((1 - .70 * near) * (1.12 - .22 * ss(30., 4., np.abs(side))) * (.62 + .38 * ss(50., 160., np.abs(x) + .3 * y)))[:, None] * .92, c * 1.0)
    inner = (L < 1) & (d < 24.); o = np.where(inner, np.maximum(o, .42), o); c = np.where(inner[:, None], c * np.array([.76, .90, .80]), c)      # deep in, a cold green
    c = c * np.where(W > .5, np.where(inner, 1.5, np.where(big, 1.5, 2.0)), .90 + .20 * rnd(np.floor(UV[:, 0] * .11) + np.round(N[:, 0] * 7.), 3))[:, None]
    rust = ss(.1, .7, noise(x, y * .7, 31., 21) + .5 * noise(x, y, 9., 22)) * (.25 + .75 * ss(4., 34., y))
    c = np.where(big[:, None], stone(c, x, y), c * .45 * np.array([.90, .92, .80]) * (1 + rust[:, None] * np.array([.34, .17, -.18])))
    for k in range(6):
        p, n, w, uv = sh.loose(k); cc = np.median(base[big & (y < 40)], axis=0) * .36 * np.where(w > .5, 1.6, 1.)[:, None] * [1.12, 1.06, .82]
        oo = .22 + .50 * ss(-1., .9, p[:, 1])
        with open(f'{src}/chunk_{k}.bin', 'wb') as h:
            np.array([len(p), len(p) // 3, 0], 'i4').tofile(h)
            for a, t in ((p, 'f4'), (n, 'f4'), (np.concatenate([cc, oo[:, None]], 1), 'f4'), (uv, 'f4'), (np.arange(len(p)).reshape(-1, 3)[:, ::-1], 'i4')): np.ascontiguousarray(a).astype(t).tofile(h)
    for k, s in enumerate((-1, 1)):
        on = np.repeat(np.sign(T[:, :, 0].mean(1) + 1e-6) == s, 3)
        q = np.concatenate([P, N, c, o[:, None], UV], 1)[on].astype('f4')
        u, back = np.unique(np.round(q, 3), axis=0, return_inverse=True); tri = back.ravel().reshape(-1, 3)[:, ::-1]
        S_ = solid[np.sign(solid[:, :, 0].mean(1) + 1e-6) == s]
        with open(f'{src}/shard_{k}.bin', 'wb') as h:
            np.array([len(u), len(tri), len(S_)], 'i4').tofile(h)
            for a, t in ((u[:, :3], 'f4'), (u[:, 3:6], 'f4'), (u[:, 6:10], 'f4'), (u[:, 10:], 'f4'), (tri, 'i4'), (S_, 'f4')): np.ascontiguousarray(a).astype(t).tofile(h)
        print('shard', k, len(u), 'points', len(tri), 'triangles', len(S_), 'solid')

if __name__ == '__main__':
    if 'tall' in sys.argv[2:]: tall(); sys.exit()
    if 'shards' in sys.argv[2:]: MAW = True; shards(); sys.exit()
    with mp.Pool(4) as pool:
        print(pool.map(tile, range(TILES), 1))
