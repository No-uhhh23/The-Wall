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

def mass(x, y, bent=True):
    """How far the great columns stand out before the face: each column its own depth and its own broken top. They
    stand farthest out some hundred metres to either side, and from there each block lies deeper than the last."""
    i = np.floor((x + .035 * y) / 15.)
    top = 196. + 70. * (rnd(i, 21) * 2 - 1) - .4 * np.abs(x)
    side = 1 - ss(90., 146., np.abs(x) + 12. * (rnd(i, 22) - .5))
    own = 1 - .20 * rnd(i, 23)
    return 42. * side * own * (1 - .56 * steps(x, y) * bent) * (1 - ss(-34., 30., y - top)) * (1 - .22 * ss(60., 190., y))

def steps(x, y):
    """sink(), block by block, so that it goes down in steps."""
    i = np.floor((x + .035 * y) / 15.); j = np.floor(y / 31. + rnd(i, 24))
    return .7 * sink((i + .5) * 15. - .035 * y, (j + .5 - rnd(i, 24)) * 31.) + .3 * sink(x, y)

def cleft(x, y):
    """Below 0: the gully that leads in to the crack with the altar (Secrets, whispering_crack), at x -95."""
    return np.maximum(np.abs(x + 95. - .12 * np.maximum(y - 8., 0.)) - 10. + .24 * np.maximum(y, 0.), y - 34.)

def hole_mid(y): return -1. + 5.5 * np.sin(y * .031 + .4) * ss(20., 90., y) + 2.2 * np.abs(((y / 17.) % 2) - 1) * 2 - 2.2
def hole_half(y):
    """Where the funnel begins at the front: widest a third of the way up, drawn together slowly into the crack above."""
    q = np.interp(y, [-10, 0, 14, 32, 54, 76, 98, 118, 134, 148, 158, 262], [38, 42, 49, 51, 47, 41, 33, 23, 12, 2, -6, -8])
    return q + 1.5 * (np.abs((y / 7.3) % 2 - 1) - .5) * ss(0., 20., y)

def sink(x, y):
    """The face itself bends inward over some ninety metres before the funnel: 0 far off, 1 at its brim."""
    return 1 - np.clip((np.hypot(np.maximum(np.abs(x - hole_mid(y)) - np.maximum(hole_half(y), 0.), 0), .8 * np.maximum(y - 150., 0)) + 2.) / 88., 0, 1)

# The giants. Base (inside the rock beside the opening), tip, thickness, how flat, how much of it still stands.
SPIKES = [                                   # in pairs down both sides of the hole, every one of them pointing into it
    ((-34., 150., 12.), (-8., 100., 40.), 10.5, .62, 1.),
    ((29., 154., 12.), (7., 108., 38.), 9.5, .62, 1.),
    ((-66., 114., 13.), (-21., 88., 46.), 12., .6, 1.),
    ((66., 107., 13.), (9., 74., 52.), 19.5, .6, 1.),
    ((-76., 47., 13.), (-13., 57., 53.), 21., .6, 1.),
    ((73., 41., 13.), (21., 40., 49.), 13.5, .6, 1.),
    ((-66., 2., 18.), (-27., 27., 49.), 11., .62, 1.),
    ((66., -4., 18.), (24., 25., 51.), 14.5, .62, 1.),
    ((-47., -18., 28.), (-31., 18., 42.), 8.5, .65, 1.),
    ((50., -18., 28.), (35., 15., 42.), 8., .65, .95),
    ((-27., 72., 12.), (-9., 30., 28.), 8., .62, 1.),        # further in: these hang over whoever walks in
    ((31., 64., 12.), (13., 26., 28.), 7.5, .62, 1.),
]

KIND = []                                    # what each splinter is (shards.py)
def _splinters():
    """Every giant is a sheaf of slabs split off one another, one longer than the next; small ones bristle round the rim."""
    r = np.random.default_rng(77); made = []; KIND.clear()
    for a, b, th, flat, cut in SPIKES:
        th = th * .88      # slim: the dark stands between them
        a, b = np.array(a), np.array(b); ax = b - a; L = np.linalg.norm(ax); ax = ax / L
        v = np.cross(ax, [0, 0, 1.]); v /= np.linalg.norm(v); u = np.cross(v, ax)
        made.append((a, ax, L, th * .7, th * flat * .7, cut, r.uniform(-.25, .25))); KIND.extend(['giant'] + ['sheaf'] * 8)
        for j in range(8):
            off = v * th * r.uniform(-.95, .95) + u * th * flat * r.uniform(-.8, .6)
            q = ax + (v * r.normal(0, .07) + u * r.normal(0, .06)) - off / L * .5
            made.append((a + off, q / np.linalg.norm(q), L * cut * r.uniform(.42, .9), th * r.uniform(.24, .46), th * flat * r.uniform(.25, .5), 1. if r.random() < .6 else r.uniform(.6, .85), r.uniform(-.4, .4)))
    for j in range(2):
        side = 1 if j % 2 else -1
        y = r.uniform(0., 132.); h = float(hole_half(np.array([y]))[0])
        if y < 14. and h < 20.: continue
        a = np.array([side * (h + r.uniform(5., 12.)) + float(hole_mid(np.array([y]))[0]), y + r.uniform(-4., 4.), r.uniform(12., 30.)])
        up = np.interp(y, [0, 40, 70, 130], [.9, .25, -.35, -1.2]) + r.normal(0, .3)
        q = np.array([-side, up, r.uniform(.05, .7)]); q /= np.linalg.norm(q)
        th = r.uniform(3.0, 6.6)
        made.append((a, q, th * r.uniform(3.6, 5.8), th, th * r.uniform(.4, .75), 1. if r.random() < .6 else r.uniform(.5, .8), r.uniform(-.4, .4))); KIND.append('small')
    # Where a giant leaves the Wall the rock round it is cracked into slabs that lean the way it points.
    for a, b, th, flat, cut in SPIKES[:8]:
        a, b = np.array(a), np.array(b); ax = (b - a) / np.linalg.norm(b - a)
        for j in range(2):
            up = np.array([0., 1. if j % 2 else -1., 0.])
            q = ax + up * r.uniform(.0, .32) + np.array([0., 0., r.uniform(.0, .2)]); q /= np.linalg.norm(q)
            L = r.uniform(22., 36.); w = r.uniform(5.6, 8.0)
            made.append((a + ax * r.uniform(-4., 10.) + up * th * r.uniform(.3, .9) + np.array([0., 0., r.uniform(-4., 3.)]), q, L, w, w * r.uniform(.4, .6), 1. if r.random() < .5 else r.uniform(.6, .8), r.uniform(-.5, .5))); KIND.append('root')
    # Low down, on both sides of the way in, they stand up out of the ground like broken teeth.
    for j in range(30):                      # (in tufts of six, one tall, the rest leaning away from it)
        side = 1 if (j // 6) % 2 else -1
        if j % 6 == 0: far = (j // 12 + r.uniform(.2, .8)) / 2.5; hub = np.array([side * (20. + 44. * far), -7., r.uniform(26., 40.) + 6. * far])
        turn = r.uniform(0, 6.28); tall = j % 6 == 0
        if j % 6 > 3: continue
        a = hub + (0. if tall else 1.) * np.array([np.cos(turn) * 4.5, r.uniform(-3., 0.), np.sin(turn) * 4.5])
        q = np.array([-side * .3 + (0. if tall else .55) * np.cos(turn), 1., .15 + (0. if tall else .5) * np.sin(turn)]); q /= np.linalg.norm(q)
        th = r.uniform(4.2, 6.2) + 1.0 * far if tall else r.uniform(2.6, 3.8)
        made.append((a, q, 9. + th * r.uniform(3.6, 5.6), th * .85, th * r.uniform(.4, .6), 1., r.uniform(-.6, .6))); KIND.append('tooth')
    return made

def _rows():
    """The second and the third row behind the giants, smaller and deeper in: they fill the gaps between the first ones."""
    r = np.random.default_rng(131); made = []; light = []
    for row, (n, d0, d1, reach, thick, shine) in enumerate([(7, 15., 27., .68, .115, .46), (9, 5., 15., .86, .085, .20)]):
        for side in (-1, 1):
            for j in range(n):
                y = np.interp((j + .5 + r.uniform(-.3, .3)) / n, [0, 1], [2., 90.])
                h = float(hole_half(np.array([y]))[0]); m = float(hole_mid(np.array([y]))[0])
                up = np.interp(y, [0, 40, 66, 134], [1.15, .35, -.3, -1.5]) + r.normal(0, .16)
                a = np.array([m + side * (h + 5.), y - 4. * up, d0])
                L = max(h, 20.) * reach * r.uniform(.78, 1.15) + 5.
                q = np.array([-side, up, 0.]); q /= np.linalg.norm(q)
                q = q * L + np.array([0., 0., d1 - d0]); L = np.linalg.norm(q); q /= L
                th = L * thick * r.uniform(1.1, 1.6) + .8
                cut = 1. if r.random() < .75 else r.uniform(.62, .85)
                made.append((a, q, L, th, th * r.uniform(.5, .75), cut, r.uniform(-.3, .3))); light.append(shine)
                if r.random() < .6:                               # a slab split off it
                    made.append((a + np.array([0., r.choice([-1, 1]) * th * .9, -1.5]), q + np.array([0., r.normal(0, .08), 0.]), L * r.uniform(.5, .8), th * .6, th * .4, 1., r.uniform(-.4, .4))); light.append(shine * .85)
    # The arch ends above in hanging splinters, not in the flat undersides of blocks.
    for j in range(13):
        s = -1 if j % 2 else 1; y = 92. + 4.1 * j + r.uniform(-2., 2.); h = max(float(hole_half(np.array([y]))[0]), 2.); m = float(hole_mid(np.array([y]))[0])
        q = np.array([-s * r.uniform(.12, .4), -1., r.uniform(.05, .3)]); q /= np.linalg.norm(q); L = r.uniform(17., 30.)
        made.append((np.array([m + s * h * r.uniform(.45, .95), y + 9., r.uniform(12., 24.)]), q, L, L * .17, L * .11, 1., r.uniform(-.4, .4))); light.append(.5)
    return made, light
SPLINTERS = _splinters()
FIRST = len(SPLINTERS)
ROWS, SHINE = _rows()
SPLINTERS += ROWS
KIND += ['row'] * len(ROWS)
