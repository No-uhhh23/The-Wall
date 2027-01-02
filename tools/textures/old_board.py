#!/usr/bin/env python3
"""The face of boards that have stood outside for a lifetime, for art/shaders/weathered_wood.gdshader.

  python3 tools/textures/old_board.py art/textures/wood/old_board.png [preview.jpg]

2.4 m along the grain (x) by 0.6 m across (y), and it repeats both ways. R = light and dark of the wood (0.5 = as the
board's colour), G = splits and checks, B = how the face slopes across the grain (0.5 = flat), A = knots.
The years are the level lines of a slow field, as in a board sawn from the side of a log; a knot lifts the field, so the
years close round it; splits run along the grain and bend with it."""
import sys
import numpy as np
from PIL import Image

N = 2048
L, W = 2.4, 0.6
rng = np.random.default_rng(41)
x = (np.arange(N) + 0.5) * L / N
y = (np.arange(N) + 0.5) * W / N
X, Y = np.meshgrid(x, y)
fx = np.fft.rfftfreq(N, L / N)[None, :]
fy = np.fft.fftfreq(N, W / N)[:, None]


def cloud(lx, ly, seed=None):
    """Repeating noise whose lumps are about lx by ly metres; mean 0, spread 1."""
    f = np.fft.rfft2(rng.standard_normal((N, N)))
    f *= np.exp(-2.0 * ((np.pi * fx * lx / 2.6) ** 2 + (np.pi * fy * ly / 2.6) ** 2))
    f[0, 0] = 0
    n = np.fft.irfft2(f, (N, N))
    return n / n.std()


def near(d, size):
    return d - size * np.round(d / size)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


knots = []
while len(knots) < 9:
    k = (rng.uniform(0, L), rng.uniform(0, W), rng.choice([0.005, 0.008, 0.012, 0.015, 0.019]))
    if all(np.hypot(near(k[0] - o[0], L) * 0.3, near(k[1] - o[1], W)) > 0.10 for o in knots):
        knots.append(k)

years = 7.0 * cloud(1.5, 0.15) + 0.5 * cloud(0.35, 0.035) + 0.10 * cloud(0.10, 0.010)
flow = Y + 0.006 * cloud(0.9, 0.16)          # the run of the fibres
knot = np.zeros((N, N))
halo = np.zeros((N, N))
for kx, ky, r in knots:
    dx, dy = near(X - kx, L), near(Y - ky, W)
    d = np.sqrt((dx * 0.55) ** 2 + dy ** 2 + 1e-9)
    years += 260.0 * r * np.exp(-d / (r * 1.5)) * np.sign(np.sin(kx * 90.0))
    flow -= dy / np.sqrt(dy ** 2 + (0.35 * r) ** 2) * r * 1.0 * np.exp(-((dx * 0.42) ** 2 + dy ** 2) / (2 * (r * 1.35) ** 2))
    wob = 1 + 0.05 * np.sin(np.arctan2(dy, dx * 0.8) * 3 + kx * 40) + 0.035 * np.sin(np.arctan2(dy, dx * 0.8) * 5 + kx * 17)
    e = np.sqrt((dx * 0.8) ** 2 + dy ** 2) / (r * wob)
    inside = 1 - smooth(0.88, 1.0, e)
    knot = np.maximum(knot, inside * (0.60 + 0.16 * smooth(0.2, 0.9, (e * r * 330) % 1.0) + 0.24 * (1 - smooth(0.0, 0.35, e))))
    knot = np.maximum(knot, 0.9 * np.exp(-((e - 1.0) / 0.07) ** 2))      # the black ring the bark left
    halo = np.maximum(halo, np.exp(-(np.maximum(e - 1, 0) / 0.8)))


def along(img):
    """Lay a pattern told in (along, across) onto the bent fibres."""
    v = (flow / W * N - 0.5) % N
    i = np.floor(v).astype(int)
    f = v - i
    c = np.arange(N)[None, :]
    return img[i % N, c] * (1 - f) + img[(i + 1) % N, c] * f


turn = years % 1.0
late = smooth(0.35, 0.90, turn) * (1 - smooth(0.93, 1.0, turn))            # dark hard wood at the end of each year
gy = np.abs(np.roll(years, -1, 0) - np.roll(years, 1, 0)) / 2
late = late * (1 - smooth(0.10, 0.40, gy)) + 0.42 * smooth(0.10, 0.40, gy)
f1 = along(cloud(0.16, 0.0011))
f2 = along(cloud(0.30, 0.0032))
f3 = along(cloud(0.55, 0.012))
broad = along(cloud(0.7, 0.045))

# splits: each a long thin eye, jogging a little from fibre to fibre
split = np.zeros((N, N))
jog = cloud(0.05, 0.02) * 0.00028 + cloud(0.25, 0.03) * 0.0011


def crack(cx, cy, length, width, deep):
    global split
    half = int(0.012 / W * N)
    mid = int(cy / W * N)
    rows = (np.arange(mid - half * 3, mid + half * 3)) % N
    dx = near(x - cx, L)
    cols = np.where(np.abs(dx) < length / 2)[0]
    u = dx[cols] / (length / 2)
    wide = width * (1 - np.abs(u) ** 2.2) ** 0.8 * (0.75 + 0.25 * np.sin(cx * 70 + dx[cols] * 31))
    dy = near(flow[np.ix_(rows, cols)] + jog[np.ix_(rows, cols)] - cy, W)
    px = W / N
    m = np.clip((wide[None, :] / 2 - np.abs(dy)) / px + 0.5, 0, 1) * np.clip(wide / px, 0, 1)[None, :]
    lip = 0.30 * np.exp(-np.maximum(np.abs(dy) - wide[None, :] / 2, 0) / 0.0011) * np.clip(wide / 0.0012, 0, 1)[None, :]
    split[np.ix_(rows, cols)] = np.maximum(split[np.ix_(rows, cols)], np.maximum(m, lip) * deep)


for _ in range(11):
    crack(rng.uniform(0, L), rng.uniform(0, W), rng.uniform(0.5, 1.5), rng.uniform(0.0016, 0.0032), 1.0)
for _ in range(90):
    crack(rng.uniform(0, L), rng.uniform(0, W), rng.uniform(0.12, 0.5), rng.uniform(0.0006, 0.0014), rng.uniform(0.7, 1.0))
for _ in range(1500):
    crack(rng.uniform(0, L), rng.uniform(0, W), rng.uniform(0.03, 0.16), rng.uniform(0.0003, 0.0006), rng.uniform(0.4, 0.8))
split *= 1 - np.clip(knot, 0, 1) * 0.8

height = 0.00085 * late + 0.00016 * f1 + 0.00030 * f2 + 0.0004 * f3
height -= 0.0022 * split
height += 0.0012 * halo * (1 - knot)
slope = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * W / N)

tone = 0.5 - 0.115 * (late - 0.35) + 0.030 * f1 + 0.040 * f2 + 0.030 * f3 + 0.035 * broad
tone -= 0.10 * halo * (1 - knot)
tone -= (tone.mean() - 0.5)
# half as many rows as columns: a texel twice as long as wide is as far as the card's anisotropic filter can be pushed
# before fine cracks fall into dashes
half = lambda a: (a[0::2] + a[1::2]) * 0.5
out = np.stack([half(c) for c in (tone, split, 0.5 + 0.5 * np.clip(slope / 1.2, -1, 1), knot)], -1)
Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(sys.argv[1], optimize=True)

if len(sys.argv) > 2:
    lum = np.clip(tone, 0, 1) * (1 - 0.5 * np.clip(slope / 1.2, -1, 1))
    c = lum[..., None] * np.array([0.98, 0.92, 0.84])
    c = c * (1 - 0.88 * split[..., None]) * (1 - 0.72 * knot[..., None])
    im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))
    im.resize((2000, 500), Image.LANCZOS).save(sys.argv[2], quality=93)
    im.crop((0, 0, 700, 1000)).resize((2000, 714), Image.LANCZOS).save(sys.argv[2].replace('.jpg', '_z.jpg'), quality=93)
