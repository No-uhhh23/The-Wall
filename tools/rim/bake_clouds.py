#!/usr/bin/env python3
"""Sculpts the cloud round the world: balls set on balls set on balls, the way a cumulus grows.
  art/textures/clouds/heap.png   the cloud sea from above, repeats: slope x, slope z, hollows (white = open), height
  art/textures/clouds/puffs.png  four clouds from the side (2 x 2): slope right, slope up, hollows, thickness
  art/textures/clouds/wet.png    where rock beside a waterfall is dark with spray (a decal), and wet_orm.png how it shines
Run from the project folder: python3 tools/rim/bake_clouds.py (about a minute; needs numpy, scipy, pillow)."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

OUT = 'art/textures/clouds/'
rng = np.random.default_rng(11)


def ball(h, x, y, z, r, wrap):
    """Raises h to a ball of radius r round (x, y, z)."""
    n = h.shape[0]
    x0, x1, y0, y1 = int(x - r) - 1, int(x + r) + 2, int(y - r) - 1, int(y + r) + 2
    if not wrap:
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, n), min(y1, n)
        if x0 >= x1 or y0 >= y1:
            return
    xs, ys = np.arange(x0, x1), np.arange(y0, y1)
    d = r * r - (xs[None, :] - x) ** 2 - (ys[:, None] - y) ** 2
    top = np.where(d > 0, z + np.sqrt(np.maximum(d, 0)), -1e9)
    if wrap:
        at = np.ix_(ys % n, xs % n)
        h[at] = np.maximum(h[at], top)
    else:
        h[y0:y1, x0:x1] = np.maximum(h[y0:y1, x0:x1], top)


def noise(n, cells, seed):
    g = np.random.default_rng(seed).random((cells, cells))
    g = np.pad(g, 4, mode='wrap')
    k = n // cells
    return zoom(g, k, order=3)[4 * k:4 * k + n, 4 * k:4 * k + n]


def tear(h, seed, mode, much=1.0):
    """Balls are too round for a cloud: bends and frays them, softly."""
    n = h.shape[0]
    bend = [sum((noise(n, c, seed + 10 * i + c) - 0.5) * a * much for c, a in ((16, 26), (64, 8), (128, 3))) for i in (0, 1)]
    y, x = np.mgrid[0:n, 0:n].astype(float)
    return map_coordinates(h, [y + bend[0], x + bend[1]], order=1, mode=mode)


def finish(slope_x, slope_y, open_, last, path):
    img = np.stack([slope_x * 0.5 + 0.5, slope_y * 0.5 + 0.5, open_, last], -1)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(OUT + path)


def hollows(h, sizes, mode):
    """1 in the open, less the deeper a spot lies among what is round it."""
    o = np.ones_like(h)
    for s, k in sizes:
        o -= k * np.clip((gaussian_filter(h, s, mode=mode) - h) / s, 0, 1)
    return np.clip(o, 0, 1)


def heap(n=1024):
    h = (noise(n, 4, 1) - 0.5) * 60
    for count, r0, r1, sink in [(95, 60, 130, 0.55), (420, 24, 56, 0.5), (1500, 11, 24, 0.5), (3500, 6, 11, 0.55)]:
        base = h.copy()
        lo, hi = np.percentile(base, [8, 70])
        for _ in range(count):
            x, y = rng.random(2) * n
            b = base[int(y), int(x)]
            if r0 < 60 and rng.random() > np.clip((b - lo) / (hi - lo), 0, 1):
                continue        # few heads down in the troughs: soft cloud there
            r = rng.uniform(r0, r1) * (0.7 + 0.3 * np.clip((b - lo) / (hi - lo), 0, 1))
            ball(h, x, y, b - r * sink, r, True)
    h = tear(h, 50, 'grid-wrap')
    h = 0.55 * gaussian_filter(h, 1.6, mode='wrap') + 0.45 * gaussian_filter(h, 5, mode='wrap')
    soft = gaussian_filter(h, 9, mode='wrap')
    low = np.clip((np.percentile(h, 45) - h) / 50, 0, 1)       # troughs are misty
    h = h * (1 - low) + soft * low
    gy, gx = np.gradient(np.pad(h, 1, mode='wrap'))
    gx, gy = gx[1:-1, 1:-1], gy[1:-1, 1:-1]
    k = 1 / np.sqrt(1 + gx * gx + gy * gy)
    lo, hi = np.percentile(h, [0.2, 99.8])
    print('heap: %.0f px between its lowest and highest point' % (hi - lo))
    finish(-gx * k, -gy * k, hollows(h, [(3, .5), (10, .6), (34, .55)], 'wrap'), (h - lo) / (hi - lo), 'heap.png')


def puff(n, seed, wide, tall, heads):
    """One cloud seen from the side; y up while it is built."""
    r_ = np.random.default_rng(seed)
    d = np.full((n, n), -1e9)
    balls = []
    for k in range(heads):
        u = r_.uniform(-1, 1)
        up = r_.random() ** 1.5 * (1 - abs(u) ** 1.6)
        r = n * r_.uniform(0.085, 0.15) * (1 - 0.35 * abs(u))
        balls.append((n / 2 + u * wide * n, n * 0.2 + up * tall * n, r_.uniform(-0.08, 0.08) * n, r))
    for generation, (count, small, big) in enumerate([(10, .42, .66), (8, .42, .6), (0, .4, .5)]):
        more = []
        for x, y, z, r in balls:
            ball(d, x, y, z, r, False)
            for _ in range(count):
                v = r_.normal(size=3)
                v /= np.linalg.norm(v)
                v[2] = abs(v[2])
                if v[1] < -0.35:
                    continue
                more.append((x + v[0] * r * .86, y + v[1] * r * .86, z + v[2] * r * .86, r * r_.uniform(small, big)))
        balls = more
    for x, y, z, r in balls:
        if r > 1.2:
            ball(d, x, y, z, r, False)
    there = (d > -1e8).astype(float)
    floor = d[there > 0].min()
    d = tear(np.where(there > 0, d, floor), seed, 'nearest', 0.4)
    there = np.clip(tear(there, seed, 'nearest', 0.4), 0, 1)
    s = 0.5 * gaussian_filter(d, 1.5) + 0.5 * gaussian_filter(d, 4.5)
    gy, gx = np.gradient(s)
    k = 1 / np.sqrt(1 + gx * gx + gy * gy)
    y = np.arange(n)[:, None] / n
    open_ = hollows(s, [(3, .4), (9, .5), (24, .5)], 'nearest') * np.clip(0.45 + 1.3 * y, 0, 1)
    # thickness: soft at the edge, thick inside, dissolving at the foot
    a = np.clip(gaussian_filter(there, 3.0) * 1.7 - 0.55, 0, 1) * (0.5 + 0.5 * np.clip(gaussian_filter(there, 9) * 2 - 1, 0, 1))
    foot = noise(n, 8, seed)
    a *= np.clip((y - 0.10 - 0.10 * foot) / 0.16, 0, 1)
    return [m[::-1] for m in (-gx * k, -gy * k, open_, a)]


def puffs(n=512):
    four = [puff(n, 3, .30, .30, 15), puff(n, 8, .27, .46, 17), puff(n, 21, .33, .20, 15), puff(n, 30, .24, .38, 13)]
    both = [np.vstack([np.hstack([four[0][c], four[1][c]]), np.hstack([four[2][c], four[3][c]])]) for c in range(4)]
    finish(*both, 'puffs.png')


def wet(w=256, h=512):
    x = np.abs(np.linspace(-1, 1, w))[None, :]
    y = np.linspace(0, 1, h)[:, None]
    n = noise(512, 8, 70)[:h, :w] * 0.6 + noise(512, 32, 71)[:h, :w] * 0.4
    runs = np.repeat(noise(512, 64, 72)[:1, :w], h, 0) * 0.6 + noise(512, 16, 73)[:h, :w] * 0.4      # it runs down in streaks
    edge = 0.80 + 0.22 * y + (n - 0.5) * 0.5 + (runs - 0.5) * 0.35
    a = np.clip((edge - x) / 0.5, 0, 1) * np.clip(y / 0.04, 0, 1) * np.clip((1 - y) / 0.12, 0, 1)
    a *= 0.45 + 0.35 * runs
    dark = np.stack([0.20 + 0.06 * n, 0.215 + 0.07 * n, 0.23 + 0.06 * n], -1)
    img = np.concatenate([dark, a[..., None]], -1)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(OUT + 'wet.png')
    Image.new('RGB', (4, 4), (255, 70, 0)).save(OUT + 'wet_orm.png')


if __name__ == '__main__':
    heap()
    puffs()
    wet()
