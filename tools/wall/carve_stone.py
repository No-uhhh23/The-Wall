#!/usr/bin/env python3
"""Carves the stone by the gate that fell off the Wall: a block two and a half metres high that broke the way the
Wall breaks (carve_foot.py: pieces with faces of their own, joints, beds that stand out). +Z was the Wall's face,
weathered; every other side is the fresh break. Hands have worn one place smooth.

  python3 tools/wall/carve_stone.py /tmp/wf
  godot --headless --path . --script res://tools/wall/pack_stone.gd -- /tmp/wf"""
import os, sys
import numpy as np
from scipy import ndimage as nd
from skimage.measure import marching_cubes

out_dir = sys.argv[1]
STEP = .03
PALM = np.array([.03, 1.41])              # where a hand comes to rest (tour_props.gd PALM), and how wide it is worn
WORN = .17
COL = np.array([.234, .220, .241])                   # the foot's own mean colour
rng = np.random.default_rng(23)
N2 = rng.random((128, 128))

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def rnd(n, k):
    return np.modf(np.abs(np.sin(n * (12.9898 + k * 3.7) + k * 4.1)) * 43758.5453)[0]

def noise(x, y, size, k=0):
    q = np.stack([x / size + 7.3 * k, y / size + 3.1 * k]); f = np.floor(q); t = q - f
    return nd.map_coordinates(N2, f + t * t * (3 - 2 * t), order=1, mode='grid-wrap') * 2 - 1

def broken(x, y, wide, tall, seed, tilt, soft):
    """carve_foot.py's: pieces that each lean their own way, and the joints between."""
    best = [np.full(x.shape, 9e9), np.full(x.shape, 9e9)]; val = [np.zeros(x.shape), np.zeros(x.shape)]
    i, j = np.floor(x / wide), np.floor(y / tall)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            n = (i + a) * 57. + (j + b) * 131. + seed * 17.
            px, py = i + a + .12 + .76 * rnd(n, 1), j + b + .12 + .76 * rnd(n, 2)
            dx, dy = x / wide - px, y / tall - py
            d = np.maximum(np.abs(dx + dy * (rnd(n, 6) - .5) * .5), np.abs(dy)) * .65 + np.hypot(dx, dy) * .35
            v = rnd(n, 3) * 2 - 1 + dx * (rnd(n, 4) - .5) * 2 * tilt + dy * (rnd(n, 5) - .5) * 2 * tilt
            near = d < best[0]
            best[1] = np.where(near, best[0], np.minimum(best[1], d)); val[1] = np.where(near, val[0], np.where(d <= best[1], v, val[1]))
            best[0] = np.where(near, d, best[0]); val[0] = np.where(near, v, val[0])
    gap = (best[1] - best[0]) * min(wide, tall)
    k = .5 + .5 * ss(0., soft, gap)
    return val[0] * k + val[1] * (1 - k), 1 - ss(0., soft * 1.4, gap)

def worn(x, y):
    d = np.hypot((x - PALM[0]) * .95, y - PALM[1]) + .025 * noise(x, y, .11, 9)
    return ss(WORN * 1.9, WORN * .75, d)

def face(x, y):
    """How far the old face stands out, and its shade."""
    wx, wy = x + noise(x, y, .9, 1) * .10 + y * .13, y + noise(x, y, .8, 2) * .09 - x * .12
    a, ja = broken(wx + 9, wy + 9, .95, 1.25, 1, 1.5, .05)
    b, jb = broken(wx + 9, wy + 9, .40, .52, 2, 1.9, .035)
    c, jc = broken(wx + 9, wy + 9, .17, .20, 3, 1.8, .025)
    l = (wy + noise(x, y, 1.6, 4) * .16) / .46                # the beds
    i, f = np.floor(l), l - np.floor(l)
    there = ss(-.25, .25, noise(x + i * 11., i * 3.7, 1.1, 5))
    ledge = (rnd(i, 1) * .085 + .012) * there * ss(0., .10, f) * (1 - ss(.5, 1., f) * .85)
    rough = .4 + .6 * ss(-.3, .4, noise(x, y, .9, 6))
    o = a * .095 + b * .034 * (.5 + .5 * rough) + c * .015 * rough + ledge - ja * .045 - jb * .022 - jc * .010 * rough
    shade = (1 + a * .10 + b * .13 + c * .06 * rough + (rnd(i, 2) - .5) * .18 * there) * (1 - .38 * ja) * (1 - .30 * jb) * (1 - .12 * jc)
    w = worn(x, y)
    return o * (1 - w) + .035 * w, shade * (1 - w) + 1.6 * w

# the block: planes it broke along (normal, distance from the middle), none of them square to another
PLANES = [((.98, -.04, .10), 1.02, 21), ((-.97, .06, -.14), 1.02, 22), ((-.70, .68, .10), 1.24, 23), ((.10, .06, -1.), .60, 24),
    ((.72, .04, -.70), .96, 25), ((-.30, .95, -.10), 1.16, 26), ((.52, .82, -.24), 1.52, 27), ((-.66, .04, -.75), .92, 28), ((.05, .74, .67), 1.42, 29)]

def solid(x, y, z):
    o, _ = face(x, y)
    v = z - (.66 + o - .05 * (y - 1.2))
    for n, d, s in PLANES:
        n = np.array(n) / np.linalg.norm(n)
        u = np.cross(n, [.1, 1., .2]); u /= np.linalg.norm(u); w = np.cross(n, u)
        p, q = x * u[0] + (y - 1.1) * u[1] + z * u[2], x * w[0] + (y - 1.1) * w[1] + z * w[2]
        b, jb = broken(p + 9, q + 9, .55, .42, s, 2.2, .02)          # fresh: fewer, sharper steps, no beds washed out
        c, jc = broken(p + 9, q + 9, .16, .13, s + 40, 2.0, .015)
        v = np.maximum(v, x * n[0] + (y - 1.1) * n[1] + z * n[2] - (d + b * .045 + c * .013 - jb * .015))
    return v * .8

xs, ys, zs = np.arange(-1.5, 1.5, STEP), np.arange(-.55, 2.9, STEP), np.arange(-1.1, 1.2, STEP)
x, y, z = np.meshgrid(xs, ys, zs, indexing='ij')
v = solid(x, y, z)
lab, n = nd.label(v < 0)                 # one block, no crumbs in the air
v = np.where((v < 0) & (lab != np.argmax(np.bincount(lab.ravel())[1:]) + 1), .01, v)
pos, tri, _, _ = marching_cubes(v, 0., allow_degenerate=False)
occ = 1 - ss(-.8 * STEP, .8 * STEP, v)
dark = (nd.gaussian_filter(occ, 2.4) + nd.gaussian_filter(occ, 6.5)) * .5
o = np.clip(.62 - (nd.map_coordinates(dark, pos.T, order=1) - .5) * 2.1, 0, 1)
pos = pos * STEP + [xs[0], ys[0], zs[0]]
fc = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
nm = np.stack([np.bincount(tri.ravel(), np.repeat(fc[:, a], 3), len(pos)) for a in range(3)], 1)
nm /= np.linalg.norm(nm, axis=1)[:, None] + 1e-9
if ((pos - pos.mean(0)) * nm).sum() < 0: nm = -nm
else: tri = tri[:, ::-1]                 # Godot winds clockwise
f, shade = face(pos[:, 0], pos[:, 1])
old = ss(-.06, -.01, pos[:, 2] - (.66 + f - .05 * (pos[:, 1] - 1.2)))      # the weathered side; the breaks are a little paler
w = worn(pos[:, 0], pos[:, 1]) * old
fresh = .98 + .10 * noise(pos[:, 0] + pos[:, 2], pos[:, 1], .5, 14)
c = COL * (shade * old + fresh * (1 - old))[:, None]
o = o * (1 - w) + .70 * w
c = c * (1 + (np.array([.46, .42, .36]) - 1) * (1 - ss(.22, .62, pos[:, 1] + .10 * noise(pos[:, 0] + pos[:, 2], pos[:, 1], .35, 15)))[:, None])      # damp and soil over the ground (y .2)
with open(f'{out_dir}/stone.bin', 'wb') as h:
    np.array([len(pos), len(tri)], 'i4').tofile(h)
    for a, t in ((pos, 'f4'), (nm, 'f4'), (np.concatenate([c, o[:, None]], 1), 'f4'), (tri, 'i4')): np.ascontiguousarray(a).astype(t).tofile(h)
near = np.hypot(pos[:, 0] - PALM[0], pos[:, 1] - PALM[1]) < .08
print(len(tri), 'triangles', pos.min(0).round(2), pos.max(0).round(2), 'palm at z', pos[near & (pos[:, 2] > 0), 2].mean().round(3))
