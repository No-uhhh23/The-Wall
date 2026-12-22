"""Where a hundred and ten years of feet and keels have gone over Nevertide's sand:
a picture of how much darker (or, on a ridge, lighter) the sand is, laid over the
ground by town_tracks.gdshader.

    python3 tools/towns/tracks.py        writes art/textures/towns/nevertide_tracks.png
"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import plan
N, WIDE = 2048, 120.; PX = N / WIDE; T = 'nevertide'; A = lambda v: np.array(v, float); g = np.random.default_rng(12)
dark = np.zeros((N, N), np.float32)                                          # + trodden, - thrown up
soft = lambda n, s: gaussian_filter(np.pad(zoom(g.normal(0, 1, (n, n)).astype(np.float32), N / n, order=1)[:N, :N], 0), s)


def stamp(x, z, d, l, w, k, rim=.0):
    """One dent, l long the way d and w across, its rim a little raised."""
    r = int((l + .12) * PX) + 2; i, j = (z / WIDE + .5) * N, (x / WIDE + .5) * N; a, b = int(i), int(j)
    if not (r < a < N - r - 1 and r < b < N - r - 1): return
    y, q = np.mgrid[-r:r + 1, -r:r + 1]; q = (q - (j - b)) / PX; y = (y - (i - a)) / PX; e = np.sqrt(((q * d[0] + y * d[1]) / l) ** 2 + ((-q * d[1] + y * d[0]) / w) ** 2)
    s = dark[a - r:a + r + 1, b - r:b + r + 1]; s += k * np.clip(1.5 - e * 1.1, 0, 1) - rim * np.exp(-((e - 1.55) / .3) ** 2)


def path(pts, w, feet, worn):
    """A way: worn dark along its middle, with single steps at its edges."""
    pts = [A(p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        L = np.linalg.norm(b - a); d = (b - a) / L; o = A([-d[1], d[0]]); ph = g.uniform(0, 6)
        bend = lambda t: a + d * t + o * (.45 * np.sin(t * .33 + ph) * np.sin(np.pi * np.clip(t / L, 0, 1)))
        for t in np.arange(0, L, .22): c = bend(t) + o * g.normal(0, w * .16); stamp(c[0], c[1], d, .5, w * g.uniform(.30, .55), worn * g.uniform(.05, .11))
        for _ in range(feet):
            t, off, back = g.uniform(0, .8), g.normal(0, w * .55), g.choice([-1, 1])
            i = 0
            while t < L: c = bend(t) + o * (off + (.10 if i % 2 else -.10) + g.normal(0, .02)); e = d + o * g.normal(0, .12); e /= np.linalg.norm(e); stamp(c[0], c[1], e * back, .135, .055, .30, .10); t += .70 * g.uniform(.9, 1.1); i += 1


def drag(a, b, w=.9):
    """A boat hauled over the sand: the groove of its keel, the flat of its side, and the feet of those who pulled."""
    a, b = A(a), A(b); L = np.linalg.norm(b - a); d = (b - a) / L; o = A([-d[1], d[0]]); ph = g.uniform(0, 6); bend = lambda t: a + d * t + o * (.5 * np.sin(t * .25 + ph))
    for t in np.arange(0, L, .10):
        c = bend(t); f = min(1, t / 2, (L - t) / 2 + .2); stamp(c[0], c[1], d, .2, .075, .17 * f, .07 * f); stamp(c[0], c[1], d, .3, w * .5, .035 * f)
        for s in (-1, 1): q = c + o * s * w * .55; stamp(q[0], q[1], d, .2, .06, -.05 * f)
    for off in (-.75, .75, -.5):
        t = g.uniform(0, .6); i = 0
        while t < L: c = bend(t) + o * (off + (.12 if i % 2 else -.12)); stamp(c[0], c[1], d, .15, .06, .30, .12); t += .5 * g.uniform(.85, 1.15); i += 1


if __name__ == '__main__':
    H = plan.HOUSES[T]
    door = lambda n, q=6.: A(H[n][:2]) + (A(H[n][2]) - A(H[n][:2])) / np.linalg.norm(A(H[n][2]) - A(H[n][:2])) * q
    path([(0, -60), (0, -34), (0, -18)], 3.4, 9, 1.); path([(0, 1.5), (0, 20)], 3., 7, 1.); path([(1, 3), door('capsize')], 2.2, 5, .9); path([(-1, 3), door('good_measure')], 2.2, 5, .9); path([(-1, 5), door('second_wife')], 2.2, 5, .9)
    path([(1, 6), door('compass_rose')], 2.2, 5, .9); path([door('capsize'), (30, 3), (40, 5.4)], 1.8, 4, .8); path([(0, -30), (-9, -31)], 2., 4, .8); path([(-7, 9), (-30, 5)], 1.6, 3, .7); path([(2, 14), door('crew_c', 7)], 1.5, 3, .7); path([(2, -31), (12, -32)], 1.5, 3, .7)
    path([door('good_measure', 7), (-17, -20), (-13, -30)], 1.3, 3, .6); path([door('compass_rose', 7), (18, 8), door('capsize', 7)], 1.3, 3, .6); path([door('second_wife', 7), (-19, 4), door('good_measure', 7)], 1.3, 3, .6)
    for r, k in ((11.6, .8), (12.6, .5)):                                       # those who watch a fight walk round it
        a = np.linspace(0, 2 * np.pi, 19) + r; path([(np.sin(v) * r, -9 + np.cos(v) * r) for v in a], 1.6, 2, k)
    for _ in range(46): a = g.uniform(0, 6.28); r = 3.4 * g.uniform(0, 1) ** .5 + .4; d = g.normal(0, 1, 2); d /= np.linalg.norm(d); [stamp(np.sin(a) * r + d[0] * t, -9 + np.cos(a) * r + d[1] * t, d, .14, .06, .26, .10) for t in np.arange(0, g.uniform(.6, 2.4), .55)]      # and those who fought
    for a, b in (((-26, 4), (-12, 14)), ((9, -46), (4, -56)), ((20, 14), (8, 9)), ((-14, -27), (-6, -52)), ((33, -2), (17, 1.5)), ((-20, 12), (-8, 24)), ((24, -20), (14, -9.5)), ((-34, -16), (-19, -20))): drag(a, b)
    for _ in range(60): a, r = g.uniform(0, 6.28), g.uniform(14, 54); d = g.normal(0, 1, 2); d /= np.linalg.norm(d); p = A([np.sin(a) * r, np.cos(a) * r]); [stamp(*(p + d * t + A([-d[1], d[0]]) * (.1 if i % 2 else -.1)), d, .135, .055, .22, .08) for i, t in enumerate(np.arange(0, g.uniform(3, 11), .68))]
    v = np.clip(dark, -.16, .52); v += .035 * np.clip(soft(256, 2.), -2, 2) * np.clip(gaussian_filter(np.abs(v), 6) * 6, 0, 1); rr = np.hypot(*np.mgrid[-1:1:N * 1j, -1:1:N * 1j]); v *= np.clip((.98 - rr) / .12, 0, 1)
    out = f'{HERE}/../../art/textures/towns'; os.makedirs(out, exist_ok=True); Image.fromarray(np.clip((1 - v) / 1.25 * 255, 0, 255).astype(np.uint8)).save(f'{out}/nevertide_tracks.png'); print('dark', v.max(), v.min(), v.mean())
