"""The great maw round the fissure: columns of the Wall's rock that stand far out from its face, torn open to the cave,
with a few giant splinters of rock across the opening (Noah's picture, Dec 31). The shape is here, carve_foot.py makes
the mesh (`carve_foot.py <folder> maw`). x, y: metres on the Wall, d: metres before its plain face. The hole narrows
from the opening to the cave's own mouth (WallCavern HW0, TOP), so the cave itself needs no new bake."""
import numpy as np

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def rnd(n, k):
    return np.modf(np.abs(np.sin(n * (12.9898 + k * 3.7) + k * 4.1)) * 43758.5453)[0]

def cave_half(y):                            # WallShape.fissure_half, fissure_centre
    t = np.clip(y / 95., 0, 1)
    return 11. * (1 - t) ** .75 * (1 + .12 * np.sin(np.clip(y, 0, 95) * .31))
def cave_mid(y): return np.sin(y * .045) * 3.2 + np.sin(y * .13 + 1.7) * 1.1

def columns(x, y, wide=13., tall=34., k=0):
    """Upright square columns, each broken across into blocks: (how far out -1..1, joint 0..1, block's own number)."""
    lean = x + .035 * y + 2.2 * np.sin(y * .021 + x * .013)
    i0 = np.floor(lean / wide)
    d1 = np.full(x.shape, 9e9); d2 = d1.copy(); own = np.zeros(x.shape)
    for a in (-1, 0, 1):
        i = i0 + a
        c = np.abs(lean / wide - i - .5 - .34 * (rnd(i + k * 91, 1) * 2 - 1)) * (1.25 - .5 * rnd(i + k * 91, 2))
        near = c < d1
        d2 = np.where(near, d1, np.minimum(d2, c)); own = np.where(near, i, own); d1 = np.where(near, c, d1)
    up = ss(0., .9, (d2 - d1) * wide)
    h = tall * (.6 + .9 * rnd(own + k * 91, 3)); s = y / h + rnd(own + k * 91, 4) * 7 + .010 * (x - own * wide)
    j = np.floor(s); f = (s - j) * h
    n = own * 37. + j * 113. + k * 911.
    cross = ss(0., .8, np.minimum(f, h - f))
    out = (rnd(own + k * 91, 5) * 2 - 1) * .75 + (rnd(n, 6) * 2 - 1) * .38 + (f / h - .5) * (rnd(n, 7) - .35) * .35 + (lean / wide - own - .5) * (rnd(n, 8) - .5) * .5
    return out, 1 - np.minimum(up, .35 + .65 * cross), n

def mass(x, y):
    """How far the great columns stand out before the face."""
    i = np.floor((x + .035 * y) / 15.)
    top = 172. + 56. * (rnd(i, 21) * 2 - 1) - .55 * np.abs(x)
    side = 1 - ss(42., 104., np.abs(x) + 9. * (rnd(i, 22) - .5))
    return 31. * side * (1 - ss(-34., 30., y - top)) * (1 - .22 * ss(60., 190., y))

def hole_mid(y): return -1. + 5.5 * np.sin(y * .031 + .4) * ss(20., 90., y) + 2.2 * np.abs(((y / 17.) % 2) - 1) * 2 - 2.2
def hole_half(y):
    """The opening at the front: broad and low, then drawn up into the crack."""
    q = np.interp(y, [-10, 0, 14, 34, 56, 78, 96, 112, 130, 160, 230], [21, 22, 26, 29, 25, 18.5, 11, 7, 5.2, 4.2, 3.4])
    return q + 1.5 * (np.abs((y / 7.3) % 2 - 1) - .5) * ss(0., 20., y)

# base, tip, thickness, how flat, broken off at (1: whole)
SPIKES = [
    ((-43., 96., 20.), (-5.5, 57., 37.), 12.0, .62, 1.),
    ((45., 80., 20.), (7.5, 50., 40.), 11.0, .58, 1.),
    ((-47., 14., 18.), (-8.5, 43., 40.), 10.5, .60, 1.),
    ((50., 6., 20.), (13.5, 29., 42.), 10.0, .62, 1.),
    ((-38., 66., 20.), (-10., 74., 34.), 7.5, .7, .55),
    ((38., 112., 20.), (6., 88., 33.), 8.0, .6, .62),
    ((40., 40., 18.), (16., 41., 33.), 7.0, .7, .5),
    ((-33., -8., 30.), (-16.5, 19., 45.), 6.2, .7, 1.),
    ((34., -8., 32.), (19.5, 13., 47.), 5.6, .7, .8),
    ((-21., 118., 22.), (-3., 90., 31.), 4.5, .7, 1.),
    ((-52., -6., 34.), (-38., 12., 46.), 6.0, .8, .7),
    ((55., -6., 33.), (45., 15., 44.), 6.5, .8, .8),
]

def spikes(x, y, d, near=6.):
    best = np.full(x.shape, 99.)
    for k, (a, b, r, flat, cut) in enumerate(SPIKES):
        a, b = np.array(a), np.array(b); ax = b - a; L = np.linalg.norm(ax); ax /= L
        box = (x > min(a[0], b[0]) - r - near) & (x < max(a[0], b[0]) + r + near) & (y > min(a[1], b[1]) - r - near) & (y < max(a[1], b[1]) + r + near)
        if not box.any(): continue
        p = np.stack([x[box] - a[0], y[box] - a[1], d[box] - a[2]], -1)
        v = np.cross(ax, [0, 0, 1.]); v /= np.linalg.norm(v); u = np.cross(v, ax)
        t = p @ ax / L; q, w = p @ v, p @ u
        # split along its length into slabs that end one before another
        lay = np.floor(q / (r * .42) + .5 + .6 * t); n = lay * 7. + k * 31.
        end = cut * (1 - .16 * rnd(n, 31) * (np.abs(lay) > 0))
        size = r * np.maximum(1 - t, 0) ** .82 * (1 - .13 * rnd(n, 32)) + .15
        step = .07 * r * (np.abs((t * L / (r * .9) + rnd(n, 33)) % 1 - .5) * 2)      # and broken across
        o = np.maximum(np.maximum(np.abs(q) * 1.0, np.abs(w) / flat), (np.abs(q) + np.abs(w) / flat) * .72) - size + step
        o = np.maximum(o * .75, (t - end) * L * .8 + (q * .5 + w * .3) * (cut < 1))
        o = np.maximum(o, -(t + .35) * L)
        best[box] = np.minimum(best[box], o)
    return best
