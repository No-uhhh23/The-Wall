"""Bakes the seamless 3D noise of the Wall's storm (scenes/wall/materials/storm_cloud.gdshader).
    python tools/sculpt/storm_noise.py <out.bin>   then bake_storm_noise.gd turns it into storm_noise.res
64x64x64, two bytes a cell: R = billows (Perlin swollen by Worley cells), G = fine wisps."""
import sys
import numpy as np

N = 64
rng = np.random.default_rng(7)
c = (np.arange(N) + 0.5) / N
P = np.stack(np.meshgrid(c, c, c, indexing="ij"), -1)  # z, y, x


def perlin(f):
    g = rng.normal(size=(f, f, f, 3))
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    q = P * f
    i = np.floor(q).astype(int)
    r = q - i
    s = r * r * r * (r * (r * 6 - 15) + 10)
    out = 0
    for k in range(8):
        o = np.array([k >> 2 & 1, k >> 1 & 1, k & 1])
        j = (i + o) % f
        w = np.prod(np.where(o, s, 1 - s), -1)
        out = out + w * np.sum(g[j[..., 0], j[..., 1], j[..., 2]] * (r - o), -1)
    return out


def worley(f):
    """1 at cell centres, 0 far from them."""
    pts = rng.random((f, f, f, 3))
    q = P * f
    i = np.floor(q).astype(int)
    best = np.full(P.shape[:3], 9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for d in (-1, 0, 1):
                j = i + [a, b, d]
                m = j % f
                best = np.minimum(best, np.sum((j + pts[m[..., 0], m[..., 1], m[..., 2]] - q) ** 2, -1))
    return 1 - np.clip(np.sqrt(best), 0, 1)


def norm(a):
    lo, hi = np.percentile(a, [0.5, 99.5])
    return np.clip((a - lo) / (hi - lo), 0, 1)


base = perlin(4) + perlin(8) * 0.5 + perlin(16) * 0.22
cells = worley(4) * 0.6 + worley(8) * 0.3 + worley(16) * 0.1
r = norm(norm(base) * 0.55 + norm(cells) * 0.6)
g = norm(worley(8) * 0.55 + worley(16) * 0.3 + worley(24) * 0.15)
(np.stack([r, g], -1) * 255).astype(np.uint8).tofile(sys.argv[1])
