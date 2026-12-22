"""Hand-carved stone as relief textures for scenes/outpost/materials/town_surface.gdshader.

  python tools/sculpt/stonework.py [wall face pave cobble]     writes art/textures/stone/<name>_{relief,paint}.png

wall:   12 by 12 units of coursed stone, it repeats. One unit is one tile_size.
pave:   8 by 8 units of fitted floor slabs, large and small, some of them broken.
cobble: 12 by 12 units of street setts, worn round.
face:   the dressed face of one large block, no joints, repeats too. The other
        three borrow its grain up close.
Every stone is cut on its own: crooked joints, pitched faces, flakes sprung off,
the dents of the point, pores the rain opened. Never rows of chisel strokes:
Noah finds those lines tacky.
relief = normal x, normal y, height, openness. paint = stone id, ridge/hollow, stain, joint.
"""
import os, sys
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


def stamp(H, n, U, count, size, depth, seed, dense=None):
    """Dents of a pick or pores in the stone: small bowls, each its own shape. Repeats."""
    g = np.random.default_rng(seed); D = np.zeros((n, n))
    for _ in range(count):
        px, py = g.uniform(0, n, 2)
        if dense is not None and g.random() > dense[int(py) % n, int(px) % n]: continue
        r = size[0] * (size[1] / size[0]) ** (g.random() ** 1.7) / U * n; el = g.uniform(.55, 1.); a = g.uniform(0, np.pi); k = int(r * 1.5) + 2
        ix = np.arange(int(px) - k, int(px) + k + 1); iy = np.arange(int(py) - k, int(py) + k + 1)
        dx = (ix - px)[None]; dy = (iy - py)[:, None]; u = (dx * np.cos(a) + dy * np.sin(a)) / r; v = (-dx * np.sin(a) + dy * np.cos(a)) / (r * el)
        q = np.hypot(u, v) * (1 + .10 * np.sin(np.arctan2(v, u) * 2 + a * 7) + .08 * np.sin(np.arctan2(v, u) * 5 + a * 13)); bowl = np.clip(1 - q ** 2, 0, 1) ** .8
        S = np.ix_(iy % n, ix % n); D[S] = np.maximum(D[S], bowl * depth * g.uniform(.35, 1.) * min(1, .4 + r * U / n / size[1]))
    return H - D


def skin(n, U, seed):
    """What a mason and then centuries of weather leave on U units of stone, about 0:
    layers flaked off with ragged edges, dents, pores, grain."""
    q = lambda per_unit: max(2, int(round(per_unit * U)))
    warp = fbm(n, q(9), seed + 1, 4) * .11
    f1 = fbm(n, q(1.6), seed + 2, 5) + warp; f2 = fbm(n, q(3.1), seed + 9, 5) + warp
    H = fbm(n, q(1.2), seed + 20, 3) * .10
    some = sm(-.28, .22, fbm(n, q(2.4), seed + 70, 3)); other = sm(-.15, .3, fbm(n, q(2.4), seed + 75, 3))     # the step runs out here and there
    H -= .080 * some * sm(.16, .23, f1) + .06 * other * sm(.34, .39, f1) + .055 * other * sm(.26, .32, f2)      # flakes sprung off
    H = stamp(H, n, U, int(260 * U * U), (.012, .050), .085, seed + 30, np.clip(.45 + fbm(n, q(1.5), seed + 31, 3) * 1.3, .05, 1))
    H = stamp(H, n, U, int(420 * U * U), (.005, .013), .11, seed + 40, np.clip(fbm(n, q(2.2), seed + 41, 3) * 2.6 - .25, 0, 1))
    return H + fbm(n, q(45), seed + 50, 3) * .042 + fbm(n, q(13), seed + 60, 3) * .038


def hewn(X, Y, w, h, r, asp=1.75, facets=15, boss=.34):
    """Height (0..1) of a face w x h units about the origin, as a mason leaves it:
    flats struck off with the pitching tool, steeper toward the edges."""
    H = np.full(X.shape, 1.)                               # a unit is asp times as wide as high
    for _ in range(facets):
        px, py = r.uniform(-.5, .5) * w, r.uniform(-.5, .5) * h; a = r.uniform(0, 2 * np.pi)
        far = np.hypot(px / w, py / h) * 2
        if r.random() < .7: a = np.arctan2(py / h, px / w) + r.normal(0, .5)
        s = r.uniform(.12, .55) * (.35 + far)
        H = np.minimum(H, .90 + r.uniform(-.05, .12) - s * boss * 1.5 * (((X - px) * np.cos(a)) * asp + (Y - py) * np.sin(a)))
    return H


def finish(H, joint, ids, name, kx, ky, n, seed, paint_n=None):
    """Normals, openness and paint masks from a height field."""
    sm1 = lambda s: nd.gaussian_filter(H, s, mode='wrap')
    gx = nd.sobel(H, 1, mode='wrap') / 8 * n * kx; gy = -nd.sobel(H, 0, mode='wrap') / 8 * n * ky
    L = np.sqrt(gx ** 2 + gy ** 2 + 1); b1, b2, b3 = sm1(n / 512), sm1(n / 160), sm1(n / 60)
    ao = np.clip(1 - np.clip(b2 - H, 0, 1) * 1.9 - np.clip(b3 - H, 0, 1) * 1.1, 0, 1)
    ridge = np.clip(.5 + (H - b1) * 5.5 + (b1 - b2) * 2.2, 0, 1)
    stain = np.clip(.5 + fbm(n, 5, seed + 70, 7) * .5 + fbm(n, 60, seed + 80, 3) * .2, 0, 1)
    rel = np.stack([.5 - gx / L * .5, .5 - gy / L * .5, np.clip(H, 0, 1), ao], -1); pai = np.stack([ids, ridge, stain, 1 - joint], -1)
    if paint_n and paint_n < n: pai = pai.reshape(paint_n, n // paint_n, paint_n, n // paint_n, 4).mean((1, 3))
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
    H, J, ID = lay(stones, n, U, 1.75, 500, seed=0, gap=(.002, .034))
    finish(H, J, ID, "wall", .082 / U, .14 / U, n, 1, 1024)


def lay(stones, n, U, asp, first, seed, worn=False, gap=(.012, .05), bevel=(.07, .13), round_=(.05, .13), proud=.28, boss=(.34, .6)):
    """Cuts every stone (x0, x1, y0, y1) and beds it in mortar. Units are asp times
    as wide as high. worn: trodden floors, flat on top, some slabs cracked through."""
    q = U / 12.; c = lambda k: max(2, int(round(k * q)))
    wx = tile_noise(n, c(22), seed + 1) * .030 + tile_noise(n, c(60), seed + 2) * .014; wy = (tile_noise(n, c(22), seed + 3) * .030 + tile_noise(n, c(60), seed + 4) * .013) * (1.5 if asp > 1 else 1)
    bite = fbm(n, c(40), seed + 11, 3); soft = fbm(n, c(12), seed + 31, 3); rough = skin(n, U, seed + 100)
    H = .17 + .09 * fbm(n, c(70), seed + 41, 3) + .05 * soft; J = np.zeros((n, n)); ID = np.full((n, n), .5); best = np.full((n, n), -9.)
    for i, (x0, x1, y0, y1) in enumerate(stones):
        r = np.random.default_rng(first + i); cx, cy, w, h = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0; pad = .12
        ix = np.arange(int(np.floor((x0 - pad) / U * n)), int(np.ceil((x1 + pad) / U * n))); iy = np.arange(int(np.floor((y0 - pad) / U * n)), int(np.ceil((y1 + pad) / U * n)))
        S = np.ix_(iy % n, ix % n); X = (ix + .5)[None] / n * U - cx + wx[S]; Y = (iy + .5)[:, None] / n * U - cy + wy[S]
        g = r.uniform(*gap, 4); t = r.normal(0, .035, 4)                                                 # each side its own gap and slant
        e = [(w / 2 - g[0] - X + t[0] * Y) * asp, (w / 2 - g[1] + X + t[1] * Y) * asp, h / 2 - g[2] - Y + t[2] * X, h / 2 - g[3] + Y + t[3] * X]
        k = r.uniform(*round_); d = -k * np.log(sum(np.exp(-np.clip(v, -1, 1) / k) for v in e)) + k * .25
        for _ in range(r.integers(1, 4)):                                                                # a corner or arris knocked off
            sx, sy = r.choice([-1, 1]), r.choice([-1, 1]); a = r.uniform(.25, 1.3); rr = r.uniform(.02, .13)
            d = np.minimum(d, (w / 2 - sx * X) * asp * np.cos(a) + (h / 2 - sy * Y) * np.sin(a) - rr + bite[S] * .06)
        sx, sy = r.uniform(-.4, .4) * w, r.choice([-1, 1]) * h / 2; ln = r.uniform(.12, .3)                 # a long shallow spall
        d = np.minimum(d, d - .10 * np.exp(-((X - sx) / ln) ** 2 * 2 - ((Y - sy) / .13) ** 2) * (1 + bite[S])) if r.random() < .6 else d
        d = d - np.clip(bite[S] - .25, 0, 1) * .10
        if worn and w * h > 1.2 and r.random() < .3:                                                     # broken across, both halves still in place
            a = r.uniform(0, np.pi); line = X * np.cos(a) + Y * np.sin(a) + r.uniform(-.2, .2) + bite[S] * .10 + soft[S] * .16
            d = np.minimum(d, np.abs(line) - .006); tip = np.sign(line) * r.uniform(.01, .035)
        else: tip = 0
        F = hewn(X, Y, w, h, r, asp, facets=6 if worn else 15, boss=r.uniform(*boss)); bev = r.uniform(*bevel)
        lo = np.percentile(F[d > 0], 1.5) if (d > 0).any() else 1; F = 1 - (1 - F) * min(1, .40 / max(1 - lo, 1e-3)); F = np.maximum(F, .5)   # no facet may sink under the mortar
        v = np.clip(d / bev, 0, 1); prof = np.sqrt(v * (2 - v)); out = 1 - proud + proud * r.random()       # some stand proud of their neighbours
        K = np.ix_((iy + r.integers(n)) % n, (ix + r.integers(n)) % n)                                   # its own piece of skin
        Z = .10 + (F * out - .10) * prof + (rough[K] * r.uniform(.55, 1.05) * (.7 if worn else 1) + soft[S] * .04 + tip) * prof
        m = d > 0; H[S] = np.where(m, np.maximum(H[S], Z), H[S]); J[S] = np.maximum(J[S], sm(0, .05, d))
        own = d > best[S]; best[S] = np.where(own, d, best[S]); ID[S] = np.where(own, r.random(), ID[S])
    H = nd.gaussian_filter(H, n / U * .0035, mode='wrap'); print(len(stones), "stones", H.min().round(2), H.max().round(2))
    return H / max(H.max(), 1), J, ID


def pave(n=1536, U=8):
    """Slabs sawn to no common size and fitted like a puzzle: rectangles on a half-unit grid."""
    m = U * 2; full = np.zeros((m, m), bool); g = np.random.default_rng(77); stones = []
    for want in ([(3, 4), (4, 3), (3, 3)], [(2, 3), (3, 2)], [(2, 2)], [(1, 2), (2, 1)], [(1, 1)]):
        cells = [(y, x) for y in range(m) for x in range(m)]; g.shuffle(cells); left = {12: 5, 6: 16}.get(want[0][0] * want[0][1], 999)
        for y, x in cells:
            h, w = want[g.integers(len(want))]; S = np.ix_(np.arange(y, y + h) % m, np.arange(x, x + w) % m)
            if left > 0 and not full[S].any():
                full[S] = True; left -= 1; stones.append((x / 2, (x + w) / 2, y / 2, (y + h) / 2))
    H, J, ID = lay(stones, n, U, 1., 900, 200, worn=True, gap=(.012, .035), bevel=(.05, .10), round_=(.03, .08), proud=.12, boss=(.06, .16))
    finish(H, J, ID, "pave", .040 / U, .040 / U, n, 3, 768)


def cobble(n=1024, U=12):
    """Setts in rough courses, their crowns worn round by boots and wheels."""
    g = np.random.default_rng(78); hs = g.uniform(.8, 1.25, U); hs *= U / hs.sum(); ys = np.concatenate([[0], np.cumsum(hs)]); stones = []
    for j in range(U):
        ws = []
        while sum(ws) < U - .5: ws.append(g.uniform(.75, 1.55))
        xs = np.cumsum([0] + ws) * U / sum(ws) + g.uniform(0, 1); stones += [(xs[i], xs[i + 1], ys[j], ys[j + 1]) for i in range(len(ws))]
    H, J, ID = lay(stones, n, U, 1., 1500, 300, gap=(.02, .05), bevel=(.24, .38), round_=(.12, .22), proud=.22, boss=(.10, .25))
    finish(H, J, ID, "cobble", .115 / U, .115 / U, n, 4, 512)


def face(n=1024):
    """2 x 2 units, about a metre: broad flats meeting in soft ridges, and the skin on them."""
    U = 2.; yy, xx = np.meshgrid((np.arange(n) + .5) / n * U, (np.arange(n) + .5) / n * U, indexing='ij'); H = np.full((n, n), 1.)
    pts = rng.uniform(0, U, (26, 2)); hs = rng.uniform(-.05, .05, 26); sl = rng.normal(0, .20, (26, 2)); best = np.full((n, n), 9.)
    wob = tile_noise(n, 9, 51) * .05 + fbm(n, 24, 55, 3) * .03
    for (px, py), z, s in zip(pts, hs, sl):
        dx = np.mod(xx - px + U / 2, U) - U / 2; dy = np.mod(yy - py + U / 2, U) - U / 2; d = np.hypot(dx, dy) + wob
        m = d < best; best = np.where(m, d, best); H = np.where(m, .80 + z + dx * s[0] + dy * s[1], H)
    H = nd.gaussian_filter(H, n / 130, mode='wrap') + skin(n, U, 61)
    finish(np.clip(H, 0, 1), np.ones((n, n)), np.full((n, n), .5), "face", .14 / U, .14 / U, n, 2)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or ["wall", "face", "pave", "cobble"]: globals()[name]()
