"""Hand-hewn stone as relief textures for scenes/outpost/materials/town_surface.gdshader.

  python tools/sculpt/stonework.py     writes art/textures/stone/{wall,face}_{relief,paint}.png

wall: 12 by 12 units of coursed stone, it repeats. One unit is one tile_size.
      Every stone is cut on its own: crooked joints, pitched faces, chisel
      strokes, broken arrises.
face: the dressed face of one large block, no joints, repeats too.
relief = normal x, normal y, height, openness. paint = stone id, ridge/hollow, stain, joint.
"""
import os
import numpy as np, scipy.ndimage as nd
from PIL import Image

OUT = "art/textures/stone/"; rng = np.random.default_rng(8)


def tile_noise(n, cells, seed, aspect=1):
    """Smooth noise that repeats over an n x n image, about -1..1."""
    g = np.random.default_rng(seed).uniform(-1, 1, (max(2, int(cells * aspect)), cells))
    y = (np.arange(n) + .5) / n * g.shape[0] - .5; x = (np.arange(n) + .5) / n * g.shape[1] - .5
    return nd.map_coordinates(g, np.meshgrid(y, x, indexing='ij'), order=3, mode='grid-wrap')


def fbm(n, cells, seed, octaves=4, aspect=1):
    return sum(tile_noise(n, cells * 2 ** o, seed + o, aspect) * .5 ** o for o in range(octaves)) / 1.4


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def hewn(X, Y, w, h, r, facets=15, gouges=26, boss=.34):
    """Height (0..1) of a face w x h units about the origin, as a mason leaves it:
    flats struck off with the pitching tool, then furrows of the point chisel."""
    H = np.full(X.shape, 1.); asp = 1.75                   # a unit is 1.75 times as wide as high
    ang0 = r.uniform(.5, 1.1) * r.choice([-1, 1])
    for _ in range(facets):
        px, py = r.uniform(-.5, .5) * w, r.uniform(-.5, .5) * h; a = r.uniform(0, 2 * np.pi)
        far = np.hypot(px / w, py / h) * 2
        if r.random() < .7: a = np.arctan2(py / h, px / w) + r.normal(0, .5)
        s = r.uniform(.12, .55) * (.35 + far)
        H = np.minimum(H, .90 + r.uniform(-.05, .12) - s * boss * 1.5 * (((X - px) * np.cos(a)) * asp + (Y - py) * np.sin(a)))
    cut = np.zeros(X.shape)
    for _ in range(int(gouges * max(w * h, .5))):          # single strokes, side by side, in little runs
        px, py = r.uniform(-.5, .5) * w, r.uniform(-.5, .5) * h; a = ang0 + r.normal(0, .22); ln = r.uniform(.12, .34); wd = r.uniform(.022, .042); dp = r.uniform(.05, .13)
        for k in range(r.integers(2, 6)):
            qx, qy = px + k * wd * 2.1 * -np.sin(a) / asp, py + k * wd * 2.1 * np.cos(a)
            u = (X - qx) * asp * np.cos(a) + (Y - qy) * np.sin(a); v = -(X - qx) * asp * np.sin(a) + (Y - qy) * np.cos(a)
            t = np.clip(1 - (u / ln) ** 2, 0, 1) * np.clip(1 - (v / wd) ** 2, 0, 1)
            cut = np.maximum(cut, dp * t * (1 + .6 * u / ln))
    return H - cut


def finish(H, joint, ids, name, kx, ky, n, seed):
    """Normals, openness and paint masks from a height field."""
    sm1 = lambda s: nd.gaussian_filter(H, s, mode='wrap')
    gx = nd.sobel(H, 1, mode='wrap') / 8 * n * kx; gy = -nd.sobel(H, 0, mode='wrap') / 8 * n * ky
    L = np.sqrt(gx ** 2 + gy ** 2 + 1); b1, b2, b3 = sm1(n / 512), sm1(n / 160), sm1(n / 60)
    ao = np.clip(1 - np.clip(b2 - H, 0, 1) * 1.9 - np.clip(b3 - H, 0, 1) * 1.1, 0, 1)
    ridge = np.clip(.5 + (H - b1) * 5.5 + (b1 - b2) * 2.2, 0, 1)
    stain = np.clip(.5 + fbm(n, 5, seed + 70, 5) * .6, 0, 1)
    rel = np.stack([.5 - gx / L * .5, .5 - gy / L * .5, np.clip(H, 0, 1), ao], -1); pai = np.stack([ids, ridge, stain, 1 - joint], -1)
    for a, s in ((rel, "relief"), (pai, "paint")): Image.fromarray((a * 255 + .5).astype(np.uint8)).save(OUT + name + "_" + s + ".png")


def wall(n=2048, U=12):
    yy, xx = np.meshgrid((np.arange(n) + .5) / n * U, (np.arange(n) + .5) / n * U, indexing='ij')
    hs = rng.uniform(.62, 1.35, U); hs *= U / hs.sum(); ys = np.concatenate([[0], np.cumsum(hs)])
    rows, jump = [], {}                                     # joints of each course; some stones rise through two
    for j in range(U):
        ws = []
        while sum(ws) < U - .5: ws.append(rng.choice([rng.uniform(.5, .8), rng.uniform(.85, 1.3), rng.uniform(1.3, 1.75)], p=[.28, .5, .22]))
        ws = np.array(ws) * U / sum(ws); rows.append(np.cumsum(ws) + rng.uniform(0, 1.))
    for j in range(0, U - 1, 2):
        for c in range(2):
            a = rng.uniform(0, U); w = rng.uniform(.6, .85); ok = all(min(abs(a - p), U - abs(a - p)) > 2.2 for p, _ in jump.get(j, []))
            if ok: jump.setdefault(j, []).append((a, w))
    for j, js in jump.items():
        for a, w in js:
            for k in (j, j + 1):
                q = np.mod(rows[k] - a, U); rows[k] = np.concatenate([rows[k][(q > w + .38) & (q < U - .38)], [a, a + w]])
    stones = []
    for j in range(U):
        q = np.sort(np.mod(rows[j], U)); js = [(a % U, w) for a, w in jump.get(j, [])]; below = [(a % U, w) for a, w in jump.get(j - 1, [])]
        for i in range(len(q)):
            x0, x1 = q[i], q[(i + 1) % len(q)] + (U if i == len(q) - 1 else 0)
            if any(abs(x0 - a) < 1e-6 for a, _ in below): continue
            tall = any(abs(x0 - a) < 1e-6 for a, _ in js); stones.append((x0, x1, ys[j], ys[j + 2] if tall else ys[j + 1]))
    wx = tile_noise(n, 22, 1) * .030 + tile_noise(n, 60, 2) * .014; wy = tile_noise(n, 22, 3) * .045 + tile_noise(n, 60, 4) * .020
    bite = fbm(n, 40, 11, 3); grain = fbm(n, 90, 21, 4); soft = fbm(n, 12, 31, 3)
    H = .17 + .09 * fbm(n, 70, 41, 3) + .05 * soft; J = np.zeros((n, n)); ID = np.full((n, n), .5); best = np.full((n, n), -9.)
    for i, (x0, x1, y0, y1) in enumerate(stones):
        r = np.random.default_rng(500 + i); cx, cy, w, h = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0; pad = .12
        ix = np.arange(int(np.floor((x0 - pad) / U * n)), int(np.ceil((x1 + pad) / U * n))); iy = np.arange(int(np.floor((y0 - pad) / U * n)), int(np.ceil((y1 + pad) / U * n)))
        S = np.ix_(iy % n, ix % n); X = (ix + .5)[None] / n * U - cx + wx[S]; Y = (iy + .5)[:, None] / n * U - cy + wy[S]
        g = r.uniform(.012, .05, 4); t = r.normal(0, .035, 4)                                            # each side its own gap and slant
        e = [(w / 2 - g[0] - X + t[0] * Y) * 1.75, (w / 2 - g[1] + X + t[1] * Y) * 1.75, h / 2 - g[2] - Y + t[2] * X, h / 2 - g[3] + Y + t[3] * X]
        k = r.uniform(.05, .13); d = -k * np.log(sum(np.exp(-np.clip(q, -1, 1) / k) for q in e)) + k * .25
        for _ in range(r.integers(1, 4)):                                                                # a corner or arris knocked off
            sx, sy = r.choice([-1, 1]), r.choice([-1, 1]); a = r.uniform(.25, 1.3); rr = r.uniform(.02, .13)
            d = np.minimum(d, (w / 2 - sx * X) * 1.75 * np.cos(a) + (h / 2 - sy * Y) * np.sin(a) - rr + bite[S] * .06)
        sx, sy = r.uniform(-.4, .4) * w, r.choice([-1, 1]) * h / 2; ln = r.uniform(.12, .3)                 # a long shallow spall
        d = np.minimum(d, d - .10 * np.exp(-((X - sx) / ln) ** 2 * 2 - ((Y - sy) / .13) ** 2) * (1 + bite[S])) if r.random() < .6 else d
        d = d - np.clip(bite[S] - .25, 0, 1) * .10
        F = hewn(X, Y, w, h, r, gouges=26 * r.choice([.15, .5, .9]), boss=r.uniform(.34, .6)); bev = r.uniform(.07, .13)
        lo = np.percentile(F[d > 0], 1.5) if (d > 0).any() else 1; F = 1 - (1 - F) * min(1, .40 / max(1 - lo, 1e-3)); F = np.maximum(F, .5)   # no facet may sink under the mortar
        e = np.clip(d / bev, 0, 1); prof = np.sqrt(e * (2 - e)); out = .72 + .28 * r.random()             # some stand proud of their neighbours
        Z = .10 + (F * out - .10) * prof + grain[S] * .030 * prof + soft[S] * .05 * prof - np.clip(.10 - np.abs(soft[S] + r.uniform(-.3, .3)), 0, .1) * (r.random() < .3) * .5
        m = d > 0; new = np.where(m, np.maximum(H[S], Z), H[S]); H[S] = new; J[S] = np.maximum(J[S], sm(0, .05, d))
        own = d > best[S]; best[S] = np.where(own, d, best[S]); ID[S] = np.where(own, r.random(), ID[S])
    print(len(stones), "stones", H.min().round(2), H.max().round(2))
    H = nd.gaussian_filter(H, .8, mode='wrap'); finish(H / max(H.max(), 1), J, ID, "wall", .082 / U, .14 / U, n, 1)


def face(n=1024):
    """2 x 2 units; strokes wrap round the edges."""
    U = 2.; yy, xx = np.meshgrid((np.arange(n) + .5) / n * U, (np.arange(n) + .5) / n * U, indexing='ij'); H = np.full((n, n), 1.)
    pts = rng.uniform(0, U, (34, 2)); hs = rng.uniform(-.06, .06, 34); sl = rng.normal(0, .26, (34, 2)); best = np.full((n, n), 9.)
    wob = tile_noise(n, 9, 51) * .05
    for (px, py), z, s in zip(pts, hs, sl):                 # flats meeting in soft ridges
        dx = np.mod(xx - px + U / 2, U) - U / 2; dy = np.mod(yy - py + U / 2, U) - U / 2; d = np.hypot(dx, dy) + wob
        m = d < best; best = np.where(m, d, best); H = np.where(m, .78 + z + dx * s[0] + dy * s[1], H)
    H = nd.gaussian_filter(H, n / 170, mode='wrap'); cut = np.zeros((n, n))
    for _ in range(105):
        px, py = rng.uniform(0, U, 2); a = .85 + rng.normal(0, .3); ln, wd, dp = rng.uniform(.10, .30), rng.uniform(.02, .038), rng.uniform(.04, .12)
        for k in range(rng.integers(2, 6)):
            dx = np.mod(xx - px + k * wd * 2.1 * np.sin(a) + U / 2, U) - U / 2; dy = np.mod(yy - py - k * wd * 2.1 * np.cos(a) + U / 2, U) - U / 2
            u, v = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
            cut = np.maximum(cut, dp * np.clip(1 - (u / ln) ** 2, 0, 1) * np.clip(1 - (v / wd) ** 2, 0, 1))
    H = H - cut + fbm(n, 16, 61, 5) * .05 - np.clip(fbm(n, 12, 66, 3) - .4, 0, 1) * .35
    finish(np.clip(H, 0, 1), np.ones((n, n)), np.full((n, n), .5), "face", .14 / U, .14 / U, n, 2)


os.makedirs(OUT, exist_ok=True); wall(); face()
