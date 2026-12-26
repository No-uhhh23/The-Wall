#!/usr/bin/env python3
"""The Wall's grain in one picture: scenes/wall/materials/wall_grain.webp

  python3 tools/wall/bake_grain.py

Two by two of the land's mountain rock (layer 10 of art/textures/terrain), with a second,
mirrored lay of the same photo let in where a wandering mask says so, so the four do not
look alike and the picture still repeats without a seam.
  r, g  lean of the surface (as in a normal map)
  b     lightness, 0.4 = the photo's own mean (linear), 1 = two and a half times that
  a     height
wall_stone.gdshader reads it once for each size of rock. Imported uncompressed (22 MB on the card):
four pictures that have nothing to do with each other come out of BC7 in blocks.
"""
import os
import numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
LAYER, N = 10, 1024


def layer(name):
    box = (0, LAYER * N, N, (LAYER + 1) * N)
    return np.asarray(Image.open(os.path.join(HERE, "art/textures/terrain", name)).crop(box)).astype(np.float32) / 255.0


def waves(n, seed, lo, hi):
    """Smooth noise from 0 to 1 that repeats at the sheet's edge."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n) * n
    r = np.hypot(*np.meshgrid(f, f))
    s = np.fft.fft2(rng.standard_normal((n, n))) * ((r >= lo) & (r <= hi)) / np.maximum(r, 1.0)
    v = np.fft.ifft2(s).real
    return np.argsort(np.argsort(v.ravel())).reshape(n, n).astype(np.float32) / (n * n)


alb = layer("terrain_albedo_height.webp")
nrm = layer("terrain_normal_rough.webp")
light = (alb[..., :3] ** 2.2) @ np.array([0.299, 0.587, 0.114], np.float32)
light = light / light.mean() * 0.4
one = np.dstack([nrm[..., 0] * 2 - 1, nrm[..., 1] * 2 - 1, light, alb[..., 3]])
two = np.roll(one[:, ::-1], (283, 517), (0, 1)).copy()
two[..., 0] *= -1.0
a = np.tile(one, (2, 2, 1))
b = np.tile(two, (2, 2, 1))
mask = np.kron(waves(256, 3, 1, 5), np.ones((8, 8), np.float32))
k = 17      # the mask is coarse: smoothed over two of its cells
for axis in (0, 1):
    mask = sum(np.roll(mask, i, axis) for i in range(-(k // 2), k // 2 + 1)) / k
# the taller stone wins at a border, as where two layers of ground meet
t = np.clip((mask - 0.5) * 5.0 + (b[..., 3] - a[..., 3]) * 0.9 + 0.5, 0.0, 1.0)[..., None]
m = a * (1 - t) + b * t
m[..., 0] = m[..., 0] * 0.5 + 0.5
m[..., 1] = m[..., 1] * 0.5 + 0.5
Image.fromarray((np.clip(m, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(HERE, "scenes/wall/materials/wall_grain.webp"), lossless=True, exact=True)
print("mean light", m[..., 2].mean(), "height", m[..., 3].mean())
