#!/usr/bin/env python3
"""Carves the loose rocks of the outpost: blocks that broke out of a cliff along its joints, each face with the steps
and hollows of a real break, arrises chipped and worn by weather, beds that stand out a little, a crack or two.
Each is about 1 from the middle outward, its lower third meant for the ground. Shade (what lies in a hollow or a
crack) goes along as a colour.

  python3 tools/rocks/carve.py /tmp/rocks          (2 minutes; a second word: only these, as 1,4; needs numpy, scipy, scikit-image)
  godot --headless --path . --script res://tools/rocks/pack.gd -- /tmp/rocks"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy import ndimage as nd
from skimage.measure import marching_cubes

# what it is, half sizes, how worn (0 fresh, 1 rounded), faces knocked off, strength of its beds, blocks in the heap
ROCKS = [
    ('ledge', (1.55, .80, 1.05), .30, 5, 1.0, 3), ('block', (1.05, .85, .90), .25, 7, .5, 1),
    ('ledge', (1.35, .95, 1.10), .45, 6, .7, 3), ('slab', (1.20, .50, .95), .30, 6, .9, 1),
    ('ledge', (1.60, .70, .95), .20, 5, 1.0, 4), ('block', (.95, 1.0, .85), .40, 9, .4, 1),
    ('ledge', (1.30, .85, 1.15), .60, 7, .6, 2), ('block', (1.05, .80, .95), .70, 9, .5, 1),
    ('small', (1.1, .8, .9), .35, 6, .0, 1), ('small', (1.0, .6, 1.0), .25, 6, .0, 1), ('small', (.9, .9, .9), .65, 8, .0, 1),
    ('small', (1.2, .7, .8), .45, 7, .0, 1), ('small', (1.0, .8, .75), .15, 5, .0, 1)]

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def unit(v): return v / np.linalg.norm(v)

def smax(a, b, k):
    h = np.clip(.5 + .5 * (a - b) / k, 0, 1)
    return b + (a - b) * h + k * h * (1 - h)

class Noise:
    def __init__(s, r): s.g = r.random((32, 32, 32)).astype('f4')
    def __call__(s, p, size, k=0):
        q = p / size + np.array([7.3, 3.1, 5.7])[:, None, None, None] * (k + 1)
        f = np.floor(q); t = q - f
        return nd.map_coordinates(s.g, f + t * t * (3 - 2 * t), order=1, mode='grid-wrap') * 2 - 1

def plates(r, u, w, size):
    """A broken face: pieces that stand out by different amounts and lean, sharp steps between."""
    i, j = np.floor(u / size), np.floor(w / size)
    best = np.full(u.shape, 9e9); val = np.zeros(u.shape)
    o = r.random(4) * 50
    h = lambda a, b, k: np.modf(np.abs(np.sin((a + o[0]) * (12.99 + k * 3.7) + (b + o[1]) * (78.2 - k * 2.3))) * 43758.5)[0]
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            m, n = i + a, j + b
            dx, dy = u / size - m - .1 - .8 * h(m, n, 1), w / size - n - .1 - .8 * h(m, n, 2)
            d = np.maximum(np.abs(dx + .4 * dy), np.abs(dy)) * .6 + np.hypot(dx, dy) * .4
            v = h(m, n, 3) * 2 - 1 + dx * (h(m, n, 4) - .5) * 1.8 + dy * (h(m, n, 5) - .5) * 1.8
            near = d < best
            best = np.where(near, d, best); val = np.where(near, v, val)
    return val

def block(r, N, p, half, worn, chips, beds):
    """Signed distance, nearly: three sets of joints, none square to another, and corners knocked off."""
    wp = p + .05 * np.stack([N(p, .8, k) for k in range(3)])
    d = np.full(p.shape[1:], -9., 'f4')
    faces = []
    for a in range(3):
        for s in (-1, 1):
            n = np.zeros(3); n[a] = s
            faces.append((unit(n + r.normal(0, .20, 3)), half[a] * r.uniform(.82, 1.08), 1.))
    for k in range(chips):
        n = unit(r.normal(0, 1, 3) + np.array([0, .35, 0]))
        reach = np.abs(n * half).sum()
        faces.append((n, reach * r.uniform(.60, .78), .7))
    for n, far, big in faces:
        u = unit(np.cross(n, [.3, 1., .2])); w = np.cross(n, u)
        U, W = np.tensordot(u, wp, 1), np.tensordot(w, wp, 1)
        step = plates(r, U, W, .62) * .050 + plates(r, U, W, .25) * .020
        face = np.tensordot(n, wp, 1) - far + step * big * (1.15 - worn)
        d = smax(d, face, .02 + .20 * worn * r.uniform(.6, 1.3))
    if beds:      # harder and softer layers
        lie = unit(np.array([.16, 1., -.10]) + r.normal(0, .06, 3))
        y = np.tensordot(lie, wp, 1) * 5.2 + N(p, 1.3, 5) * .5
        i, f = np.floor(y), y - np.floor(y)
        out = np.modf(np.abs(np.sin(i * 12.99 + r.random() * 9)) * 43758.5)[0]
        d += (.055 * (.5 - out) + .030 * ss(.80, 1., f) * (out > .45)) * beds * ss(-.5, .3, N(p, .9, 6))
    return d

def carve(a):
    k, (kind, half, worn, chips, beds, many), out = a
    STEP = .07 if kind == 'small' else .042
    r = np.random.default_rng(4100 + k); N = Noise(r)
    half = np.array(half); R = half.max() * (1.55 if many > 1 else 1.3)
    ax = [np.arange(-R, R, STEP), np.arange(-half[1] * 1.5, half[1] * 1.5, STEP), np.arange(-R, R, STEP)]
    p = np.stack(np.meshgrid(*ax, indexing='ij')).astype('f4')
    if many == 1:
        d = block(r, N, p, half, worn, chips, beds)
    else:          # bedrock that has split where it stands: pieces still side by side, each a little lower and turned
        d = np.full(p.shape[1:], 9., 'f4'); x = -half[0]
        w = r.dirichlet(np.ones(many) * 5) * 2 * half[0]
        for j in range(many):
            t = np.linalg.qr(np.eye(3) + r.normal(0, .07, (3, 3)))[0]; t *= np.sign(np.diag(t))[None]
            drop = r.uniform(.0, .55) * half[1] * (j != many // 2)
            c = np.array([x + w[j] / 2, -drop, r.uniform(-.22, .22) * half[2]]); x += w[j]
            q = np.tensordot(t, p - c[:, None, None, None], 1)
            d = np.minimum(d, block(r, N, q, np.array([w[j] / 2 * 1.06, half[1], half[2] * r.uniform(.75, 1.05)]), worn, chips, beds))
    for j in range(2 if kind != 'small' else 0):      # cracks that ran partway through
        n = unit(r.normal(0, 1, 3) * [1, .35, 1]); at = np.tensordot(n, p, 1) - r.uniform(-.4, .4) + .10 * N(p, .55, 8 + j) + .03 * N(p, .16, 9 + j)
        d = np.maximum(d, (.075 * ss(-.35, .25, N(p, 1.1, 11 + j))) * ss(.045, .0, np.abs(at)) + d)
    d += .030 * N(p, .42, 13) + .014 * N(p, .17, 14) * (.4 + worn) + .006 * N(p, .085, 15)
    lab, n = nd.label(d < 0)
    d = np.where((d < 0) & (lab != np.argmax(np.bincount(lab.ravel())[1:]) + 1), .01, d)
    d[[0, -1]] = np.maximum(d[[0, -1]], .01); d[:, [0, -1]] = np.maximum(d[:, [0, -1]], .01); d[:, :, [0, -1]] = np.maximum(d[:, :, [0, -1]], .01)
    pos, tri, _, _ = marching_cubes(d, 0., allow_degenerate=False)
    occ = 1 - ss(-.8 * STEP, .8 * STEP, d)
    dark = nd.gaussian_filter(occ, 2.2) * .55 + nd.gaussian_filter(occ, 6.) * .45
    shade = np.clip(1.0 - (nd.map_coordinates(dark, pos.T, order=1) - .47) * 2.6, .18, 1)
    pos = pos * STEP + [b[0] for b in ax]
    fc = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    nm = np.stack([np.bincount(tri.ravel(), np.repeat(fc[:, b], 3), len(pos)) for b in range(3)], 1)
    nm /= np.linalg.norm(nm, axis=1)[:, None] + 1e-9
    if (np.einsum('ij,ij->i', pos[tri[:, 0]], fc)).sum() < 0: nm = -nm
    else: tri = tri[:, ::-1]             # Godot winds clockwise
    pos[:, 1] += .32 * half[1] + (.0 if kind != 'small' else 0)
    with open(f'{out}/rock_{k}.bin', 'wb') as h:
        np.array([len(pos), len(tri)], 'i4').tofile(h)
        for b, t in ((pos, 'f4'), (nm, 'f4'), (np.repeat(shade[:, None], 4, 1), 'f4'), (tri, 'i4')): np.ascontiguousarray(b).astype(t).tofile(h)
    return f'{k} {kind} {len(tri)} triangles {pos.min(0).round(2)} {pos.max(0).round(2)}'

if __name__ == '__main__':
    os.makedirs(sys.argv[1], exist_ok=True)
    with ProcessPoolExecutor(3) as ex:
        for l in ex.map(carve, [(k, v, sys.argv[1]) for k, v in enumerate(ROCKS) if len(sys.argv) < 3 or str(k) in sys.argv[2].split(',')]): print(l)
