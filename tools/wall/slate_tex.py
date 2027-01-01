"""The face of split stone, seamless: flat chipped facets, long along the grain (up the picture), with open cracks between some.
python3 tools/wall/slate_tex.py -> art/textures/wall_slate.png. R how light, G crack (1 none), B, A the facets' tilt across and along."""
import numpy as np, scipy.ndimage as nd
from scipy.spatial import cKDTree
from PIL import Image
N = 1024; r = np.random.default_rng(12)
def smooth(s, seed):                                           # seamless noise, 0..1
    f = nd.gaussian_filter(np.random.default_rng(seed).random((N, N)), s, mode='wrap'); f -= f.min(); return f / f.max()
yy, xx = np.mgrid[0:N, 0:N] / N
def facets(n, long, seed, ragged):
    """Cells `long` times as tall as wide: (which, metres-like distance to the next)."""
    q = np.random.default_rng(seed); k = max(1, int(np.sqrt(n * long))); m = max(1, int(round(n / k)))
    p = np.stack(np.meshgrid(np.arange(k), np.arange(m)), -1).reshape(-1, 2).astype(float)
    p[:, 0] += .5; p[:, 1] += q.random(k)[p[:, 0].astype(int)]
    p = (p + q.uniform(-.42, .42, p.shape)) / [k, m]
    x = (xx + (smooth(14, seed + 1) - .5) * ragged + (smooth(3, seed + 2) - .5) * ragged * .45) % 1
    y = (yy + (smooth(14, seed + 3) - .5) * ragged * 2) % 1
    s = np.array([1., 1. / long]); all_ = np.concatenate([p + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)]); own = np.tile(np.arange(len(p)), 9)
    d, i = cKDTree(all_ * s).query(np.stack([x, y], -1).reshape(-1, 2) * s, k=2)
    a, b = all_[i[:, 0]] * s, all_[i[:, 1]] * s; w = np.linalg.norm(a - b, axis=1) + 1e-9
    gap = (d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * w)
    off = (np.stack([x, y], -1).reshape(-1, 2) - all_[i[:, 0]])
    return own[i[:, 0]].reshape(N, N), gap.reshape(N, N) * N, off.reshape(N, N, 2) * N, own[i[:, 1]].reshape(N, N)
h = np.zeros((N, N)); crack = np.ones((N, N)); tone = np.zeros((N, N))
for n, long, seed, ragged, lift, tilt, open_, wide in [(22, 2.0, 5, .007, 30., .42, .55, 3.2), (150, 1.7, 15, .004, 9., .34, .16, 1.6), (420, 2.6, 25, .003, 1.0, .10, .0, 1.)]:
    i, gap, off, j = facets(n, long, seed, ragged); q = np.random.default_rng(seed + 9); k = i.max() + 1
    t = np.clip(q.normal(0, tilt, (k, 2)), -1.5 * tilt, 1.5 * tilt) * [1., .55]
    h += q.random(k)[i] * lift + off[:, :, 0] * t[i, 0] + off[:, :, 1] * t[i, 1]
    tone += (q.random(k)[i] - .5) * {22: .34, 150: .22, 420: .07}[n]
    if open_: 
        pair = np.modf(np.abs(np.sin((i + 1.) * (j + 1.) * 12.9 + (i + j) * 4.7)) * 4375.5)[0] < open_
        crack = np.minimum(crack, np.where(pair, np.clip((gap - wide * smooth(20, seed + 30) * .9) / (wide * .9), 0, 1), 1.))
h += nd.gaussian_filter(r.random((N, N)), (4., 2.), mode="wrap") * 5. + smooth(40, 90) * 14.
h = nd.gaussian_filter(h, .8, mode='wrap')
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
edge = np.clip((h - nd.gaussian_filter(h, 5., mode='wrap')) / 9., -1, 1)     # worn pale on an edge, dirty in a corner
tone = .5 + tone + edge * .30 + (smooth(40, 77) - .5) * .25 + (nd.gaussian_filter(r.random((N, N)), (4., .8), mode='wrap') - .5) * .5
out = np.stack([np.clip(tone, 0, 1), crack, np.clip(.5 - gx * .28, 0, 1), np.clip(.5 - gy * .28, 0, 1)], -1)
Image.fromarray((out * 255).astype('u1'), 'RGBA').save('art/textures/wall_slate.png')
p = out; L = np.array([-.5, -.6, .62]); nx, ny = (p[:, :, 2] - .5) * 2.4, (p[:, :, 3] - .5) * 2.4
li = np.clip((nx * L[0] + ny * L[1] + L[2]) / np.sqrt(1 + nx ** 2 + ny ** 2), 0, 1)
Image.fromarray((np.clip(li * (.35 + p[:, :, 0]) * (.25 + .75 * p[:, :, 1]), 0, 1) * 255).astype('u1')).resize((700, 700)).save('/tmp/slate.png')
