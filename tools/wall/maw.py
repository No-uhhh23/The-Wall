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
    q = np.interp(y, [-10, 0, 14, 32, 54, 76, 98, 118, 134, 148, 158, 262], [36, 40, 47, 51, 48, 42, 34, 24, 14, 4.5, -3, -8])
    return q + 1.5 * (np.abs((y / 7.3) % 2 - 1) - .5) * ss(0., 20., y)

def sink(x, y):
    """The face itself bends inward over some ninety metres before the funnel: 0 far off, 1 at its brim."""
    return 1 - np.clip((np.hypot(np.maximum(np.abs(x - hole_mid(y)) - np.maximum(hole_half(y), 0.), 0), .8 * np.maximum(y - 150., 0)) + 2.) / 88., 0, 1)

# The giants. Base (inside the rock beside the opening), tip, thickness, how flat, how much of it still stands.
SPIKES = [
    ((-62., 122., 26.), (0., 66., 50.), 21., .6, 1.),
    ((68., 108., 26.), (9., 56., 52.), 21., .6, 1.),
    ((-62., 22., 26.), (-7., 48., 50.), 17., .6, 1.),
    ((74., 8., 26.), (13., 34., 50.), 16., .6, 1.),
    ((68., 70., 24.), (27., 56., 41.), 11., .55, 1.),
    ((-60., 80., 22.), (-25., 70., 40.), 11., .55, 1.),
    ((-28., 146., 24.), (-5., 98., 37.), 9., .65, 1.),
    ((28., 150., 24.), (8., 106., 36.), 8.5, .65, .85),
    ((-48., -16., 30.), (-17., 25., 47.), 10., .65, 1.),
    ((52., -16., 30.), (23., 19., 48.), 9., .65, 1.),
    ((-58., -12., 34.), (-37., 21., 49.), 9., .65, .8),
    ((72., -12., 32.), (47., 25., 48.), 9., .65, .9),
]

def _splinters():
    """Every giant is a sheaf of slabs split off one another, one longer than the next; small ones bristle round the rim."""
    r = np.random.default_rng(77); made = []
    for a, b, th, flat, cut in SPIKES:
        th = th * .88      # slim: the dark stands between them
        a, b = np.array(a), np.array(b); ax = b - a; L = np.linalg.norm(ax); ax = ax / L
        v = np.cross(ax, [0, 0, 1.]); v /= np.linalg.norm(v); u = np.cross(v, ax)
        made.append((a, ax, L, th * .7, th * flat * .7, cut, r.uniform(-.25, .25)))
        for j in range(8):
            off = v * th * r.uniform(-.95, .95) + u * th * flat * r.uniform(-.8, .6)
            q = ax + (v * r.normal(0, .07) + u * r.normal(0, .06)) - off / L * .5
            made.append((a + off, q / np.linalg.norm(q), L * cut * r.uniform(.42, .9), th * r.uniform(.24, .46), th * flat * r.uniform(.25, .5), 1. if r.random() < .6 else r.uniform(.6, .85), r.uniform(-.4, .4)))
    for j in range(104):
        side = 1 if j % 2 else -1
        y = r.uniform(0., 132.); h = float(hole_half(np.array([y]))[0])
        if y < 14. and h < 20.: continue
        a = np.array([side * (h + r.uniform(5., 12.)) + float(hole_mid(np.array([y]))[0]), y + r.uniform(-4., 4.), r.uniform(12., 30.)])
        up = np.interp(y, [0, 40, 70, 130], [.9, .25, -.35, -1.2]) + r.normal(0, .3)
        q = np.array([-side, up, r.uniform(.05, .7)]); q /= np.linalg.norm(q)
        th = r.uniform(1.8, 5.2)
        made.append((a, q, th * r.uniform(3.6, 5.8), th, th * r.uniform(.4, .75), 1. if r.random() < .6 else r.uniform(.5, .8), r.uniform(-.4, .4)))
    # Where a giant leaves the Wall the rock round it is cracked into slabs that lean the way it points.
    for a, b, th, flat, cut in SPIKES[:8]:
        a, b = np.array(a), np.array(b); ax = (b - a) / np.linalg.norm(b - a)
        for j in range(6):
            up = np.array([0., 1. if j % 2 else -1., 0.])
            q = ax * r.uniform(.5, 1.0) + up * r.uniform(.5, 1.1) + np.array([0., 0., r.uniform(.05, .35)]); q /= np.linalg.norm(q)
            L = r.uniform(17., 30.); w = r.uniform(5.6, 8.0)
            made.append((a + ax * r.uniform(-4., 10.) + up * th * r.uniform(.3, .9) + np.array([0., 0., r.uniform(-4., 3.)]), q, L, w, w * r.uniform(.4, .6), 1. if r.random() < .5 else r.uniform(.6, .8), r.uniform(-.5, .5)))
    # Low down, on both sides of the way in, they stand up out of the ground like broken teeth.
    for j in range(84):                      # (in tufts of six, one tall, the rest leaning away from it)
        side = 1 if (j // 6) % 2 else -1
        if j % 6 == 0: far = (j // 12 + r.uniform(.2, .8)) / 7.; hub = np.array([side * (20. + 44. * far), -7., r.uniform(26., 40.) + 6. * far])
        turn = r.uniform(0, 6.28); tall = j % 6 == 0
        a = hub + (0. if tall else 1.) * np.array([np.cos(turn) * 4.5, r.uniform(-3., 0.), np.sin(turn) * 4.5])
        q = np.array([-side * .3 + (0. if tall else .55) * np.cos(turn), 1., .15 + (0. if tall else .5) * np.sin(turn)]); q /= np.linalg.norm(q)
        th = r.uniform(3.0, 4.4) + 1.0 * far if tall else r.uniform(1.7, 2.8)
        made.append((a, q, 8. + th * r.uniform(3.0, 5.2), th, th * r.uniform(.4, .75), 1. if r.random() < .7 else r.uniform(.55, .8), r.uniform(-.6, .6)))
    return made

def _rows():
    """The second and the third row behind the giants, smaller and deeper in: they fill the gaps between the first ones."""
    r = np.random.default_rng(131); made = []; light = []
    for row, (n, d0, d1, reach, thick, shine) in enumerate([(9, 15., 27., .68, .115, .46), (11, 5., 15., .86, .085, .20)]):
        for side in (-1, 1):
            for j in range(n):
                y = np.interp((j + .5 + r.uniform(-.3, .3)) / n, [0, 1], [2., 134.])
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
    return made, light
SPLINTERS = _splinters()
FIRST = len(SPLINTERS)
ROWS, SHINE = _rows()
SPLINTERS += ROWS

def rows_light(pos):
    """How much light the second and third row catch, at points: 0 where there is none of them."""
    best = np.zeros(len(pos))
    for (a, ax, L, th, fl, cut, turn), shine in zip(ROWS, SHINE):
        p = pos - a; t = p @ ax
        off = np.linalg.norm(p - t[:, None] * ax, axis=1)
        t = t / L
        best = np.maximum(best, shine * ((t > .05) & (t < 1.06) & (off < th * 1.45 * np.maximum(1 - t, 0) ** .72 + 1.3)) * (.35 + .65 * ss(.15, .7, t)))
    return best

def spikes(x, y, d, near=5.):
    best = np.full(x.shape, 99.)
    lo = np.array([x.min(), y.min(), d.min()]) - near; hi = np.array([x.max(), y.max(), d.max()]) + near
    for k, (a, ax, L, th, fl, cut, turn) in enumerate(SPLINTERS):
        b = a + ax * L; m0 = np.minimum(a, b) - th; m1 = np.maximum(a, b) + th
        if (m1 < lo).any() or (m0 > hi).any(): continue
        X, Y, Z = x[:, 0, 0], y[0, :, 0], d[0, 0, :]
        sl = tuple(slice(np.searchsorted(g, m0[e] - near), np.searchsorted(g, m1[e] + near)) for e, g in enumerate((X, Y, Z)))
        if min(t.stop - t.start for t in sl) <= 0: continue
        p = np.stack([x[sl] - a[0], y[sl] - a[1], d[sl] - a[2]], -1)
        v = np.cross(ax, [0, 0, 1.]); v /= np.linalg.norm(v); u = np.cross(v, ax)
        v, u = v * np.cos(turn) + u * np.sin(turn), u * np.cos(turn) - v * np.sin(turn)
        t = p @ ax / L; q, w = p @ v, p @ u
        thin = np.maximum(1 - t, 0) ** .72
        # flat faces that meet in edges; the tip lies at one side, as a split stone's does
        q = q - th * .4 * t * (1 if k % 2 else -1)
        notch = .045 * th * (rnd(np.floor(t * L / (th * 1.5) + rnd(k, 5)) + k * 17., 33) - .3) * np.minimum(thin * 1.6, 1.)      # broken across, step by step
        # Split along its length like slate: plate lies on plate, each broken off at its own place, each a little askew.
        lay = np.floor(w / (fl * .42) + .5); lath = np.floor(q / (th * .62) + .5 + .22 * lay)
        n = k * 13. + lay * 7. + lath * 31.
        if th < 5.5: lay = lath = np.zeros(t.shape)      # (small ones are one piece)
        far = np.where((lay == 0) & (lath == 0), 1.2, .38 + .6 * rnd(n, 41))
        thin = np.where(t < far, thin, 0.) * np.where((lay == 0) & (lath == 0), 1., .86 + .26 * rnd(n, 42))
        o = np.maximum(np.abs(q) - th * thin + notch, np.abs(w) - fl * thin + notch * .6)
        o = np.maximum(o, (np.abs(q) * .7 + np.abs(w) * .7) - (th + fl) * .7 * thin * .86)
        o = np.maximum(o * .9, (t - cut) * L * .8 + (q * .5 + w * .35) * (cut < 1))
        o = np.maximum(o, -(t + .1) * L)
        best[sl] = np.minimum(best[sl], o)
    return best
