"""What cloth, leather and plate are made of (finery.gdshader `fabrics`): weave, grain, folds and wear.
Each a seamless 512 px tile: red and green the slope across and down (metres per metre, 0.5 = level),
blue how high it stands, alpha its tone (0.5 = as dyed). Every tone averages 0.5, so far off, where
the mipmaps have smoothed it all away, a coat has exactly the colour it was given.
  python3 tools/sculpt/fabrics.py /tmp/fabrics.raw [/tmp/look.png]
  godot --headless --path . --script res://tools/sculpt/bake_fabrics.gd -- /tmp/fabrics.raw"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
N = 512
blur = lambda a, s: nd.gaussian_filter(a, s, mode="wrap")
yy, xx = np.mgrid[0:N, 0:N] / N
L = []


def noise(fx, fy, seed, oc=4, keep=.5):
    """Seamless noise, 0..1, fx by fy lumps to the tile."""
    o = np.zeros((N, N))
    for k in range(oc):
        g = np.random.default_rng(seed + k).random((fy << k, fx << k))
        py, px = (np.arange(N) + .5) / N * (fy << k), (np.arange(N) + .5) / N * (fx << k)
        o += nd.map_coordinates(g, np.meshgrid(py - .5, px - .5, indexing="ij"), order=3, mode="grid-wrap") * keep ** k
    return (o - o.min()) / (o.max() - o.min())


def bend(a, dx, dy):
    """The picture a, pulled about by dx, dy (tiles)."""
    return nd.map_coordinates(a, [(yy + dy) * N - 0, (xx + dx) * N - 0], order=1, mode="grid-wrap")


def creases(count, seed, a0, spread, long, wide):
    """Pressed lines that run a way, bow a little and die out at both ends, 0..1."""
    r = np.random.default_rng(seed); o = np.zeros((N, N))
    for _ in range(count):
        x, y, a = r.random(), r.random(), a0 * r.choice([-1, 1]) + r.normal(0, spread); ln, w, bow = r.uniform(*long), r.uniform(*wide), r.normal(0, .12)
        dx, dy = (xx - x + .5) % 1 - .5, (yy - y + .5) % 1 - .5; u = (dx * np.cos(a) + dy * np.sin(a)) / ln; v = -dx * np.sin(a) + dy * np.cos(a) - bow * ln * (u * u)
        t = np.clip(1 - u * u, 0, 1); o = np.maximum(o, np.exp(-(v / (w * (.4 + .6 * t))) ** 2) * t * r.uniform(.4, 1))
    return o


def layer(h, depth, tile, tone, most):
    """h 0..1 stands `depth` metres high over a tile of `tile` metres; tone moves at most `most` from 0.5."""
    k = depth / (tile / N) * .5
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    t = tone - tone.mean(); t = t / (np.percentile(np.abs(t), 98) + 1e-9) * most
    L.append(np.stack([.5 + .5 * np.clip(gx, -1, 1), .5 + .5 * np.clip(gy, -1, 1), h, np.clip(.5 + t, 0, 1)], -1))


def weave(n, m, seed, slub):
    """n yarns each way, each over m and under m, one step aside from its neighbour. Yarns differ in thickness and dye."""
    r = np.random.default_rng(seed)
    wx, wy = (noise(5, 5, seed + 10) - .5) * .022, (noise(5, 5, seed + 20) - .5) * .022
    X, Y = (xx + wx) * n, (yy + wy) * n
    i, j = np.floor(X).astype(int) % n, np.floor(Y).astype(int) % n; u, v = X % 1 * 2 - 1, Y % 1 * 2 - 1
    fat = lambda s, a, b: .80 + slub * (noise(a, b, s, 2) - .3)
    fa, fb = fat(seed + 30, n, 5), fat(seed + 40, 5, n)
    k = (i + j) % (2 * m); up = np.where(k < m, 1., 0.); al, bl = ((k % m) + Y % 1) / m * 2 - 1, ((k % m) + X % 1) / m * 2 - 1
    a = np.sqrt(np.clip(1 - (u / fa) ** 2, 0, 1)) * (.35 + .65 * up * np.clip(1.25 - al * al, 0, 1))
    b = np.sqrt(np.clip(1 - (v / fb) ** 2, 0, 1)) * (.35 + .65 * (1 - up) * np.clip(1.25 - bl * bl, 0, 1))
    top = a > b; h = np.maximum(a, b)
    ply = np.where(top, np.sin((v * 1.5 + u * 1.2) * np.pi * 2), np.sin((u * 1.5 + v * 1.2) * np.pi * 2))
    dye = np.where(top, r.normal(0, 1, n)[i], r.normal(0, 1, n)[j])
    return np.clip(blur(h, .8), 0, 1), h * 1.0 + dye * .07 + ply * .05 * h


# 0 wool: a two by two twill, the diagonal rib of a good coat (0.128 m)
h, t = weave(32, 2, 1, .25); layer(h, .0011, .128, t + .3 * noise(24, 24, 60, 3), .30)
# 1 linen: plain weave, uneven hand-spun yarn (0.11 m)
h, t = weave(26, 1, 2, .75); layer(h, .0009, .11, t + .3 * noise(3, 26, 70, 2) + .3 * noise(26, 3, 72, 2), .24)
# 2 leather: pebbled grain parted by fine creases (0.12 m)
p = np.random.default_rng(3).random((900, 2)); T = np.concatenate([p + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)])
q = np.stack([yy + (noise(9, 9, 80) - .5) * .05, xx + (noise(9, 9, 90) - .5) * .05], -1).reshape(-1, 2)
d = cKDTree(T).query(q, k=2, workers=-1)[0].reshape(N, N, 2); peb = np.clip((d[..., 1] - d[..., 0]) / .016, 0, 1) ** .6
cr = 1 - np.clip(np.abs(noise(5, 5, 100, 4) - .5) / .022, 0, 1); h = np.clip(blur(peb * (.7 + .3 * noise(20, 20, 95, 2)) - .5 * cr, .8), 0, 1)
layer(h, .0009, .12, h + .5 * noise(6, 6, 110), .26)
# 3 plate: shallow dents, polish and long fine scratches (0.30 m)
s = np.zeros((N, N)); r = np.random.default_rng(4)
for _ in range(90):
    x, y, a, ln = r.random(), r.random(), r.normal(.5, .5), r.uniform(.05, .3); k = np.linspace(0, ln, int(ln * N * 2))
    np.maximum.at(s, (((y + np.sin(a) * k) * N).astype(int) % N, ((x + np.cos(a) * k) * N).astype(int) % N), r.uniform(.3, 1) * np.sin(np.pi * k / ln))
s = blur(s, .6); de = noise(9, 9, 120, 2); layer(np.clip(de - .12 * s, 0, 1), .0022, .30, noise(4, 4, 130, 5) * .9 + s * .9, .20)
# 4 hanging cloth: long soft folds that wander, fork and die out, faded on their crests (0.80 m)
w = bend(noise(9, 1, 140, 2, .45), (noise(2, 2, 150, 2) - .5) * .10, 0 * xx); w = .5 - .5 * np.cos(w * 2 * np.pi * 1.5)
w = blur(w, 3) * (.45 + .55 * noise(3, 2, 160, 2)); fade = noise(5, 3, 170, 5, .6)
layer(w, .034, .80, w * 1.4 + fade * .8, .32)
# 5 worn cloth: rumples and pressed creases, uneven dye (0.60 m)
c = creases(26, 6, .45, .30, (.10, .28), (.008, .022)); ru = np.clip(.45 * noise(4, 5, 180, 3, .45) + .55 * c, 0, 1)
layer(ru, .011, .60, c * .55 + noise(6, 6, 200, 5, .6) * 1.1, .24)
# 6 worn leather: creased where it bends, scuffs rubbed pale, dark where hands and rain have been (0.55 m)
ck = creases(70, 8, .35, .45, (.03, .13), (.002, .0045)); bl = noise(5, 5, 260, 5, .6)
sc = blur(np.clip((noise(26, 10, 240, 4, .6) - .60) * 5, 0, 1), .8) * np.clip(noise(4, 4, 250, 2) * 2.2 - .9, 0, 1)
layer(np.clip(.4 + .5 * noise(5, 4, 270, 3) - .3 * ck, 0, 1), .009, .55, bl * 1.1 + sc * .5 - ck * .30, .30)

(np.concatenate(L) * 255).round().astype(np.uint8).tofile(sys.argv[1])
if len(sys.argv) > 2:
    def pic(a):
        lit = .75 - (a[..., 0] - .5) * 1.1 - (a[..., 1] - .5) * 1.1; return np.clip(lit * (.4 + 1.2 * (a[..., 3] - .2)), 0, 1)
    Image.fromarray((np.concatenate([np.concatenate([pic(a) for a in L[:4]], 1), np.concatenate([pic(a) for a in L[4:]] + [np.zeros((N, N))], 1)]) * 255).astype(np.uint8)).save(sys.argv[2])
