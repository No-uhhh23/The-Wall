"""Step 2 of the map's drawings: turns what tools/map/shoot_places.gd saw of each castle, town and place into a small
drawing in ink and thin colour, art/map/places/<name>.webp, and writes art/map/places.json (where each stands).
Run: python3 tools/map/draw_places.py DIR_OF_SHOTS [name ...]     (needs numpy, scipy, pillow)
"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

SRC = sys.argv[1]; ONLY = sys.argv[2:]
OUT = "art/map/places"; os.makedirs(OUT, exist_ok=True)
PAPER = np.array([.855, .775, .615]); INK = np.array([.16, .105, .08])
DOT = {"art": 8.0, "most": 1000, "least": 260}      # pixels a metre in the drawing, and its size


def noise(shape, size, seed):
    r = np.random.default_rng(seed)
    g = r.random((int(shape[0] / size) + 3, int(shape[1] / size) + 3))
    y, x = np.mgrid[:shape[0], :shape[1]] / size
    return nd.map_coordinates(g, [y, x], order=3)


def soft(v, a, b): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def draw(name, info):
    rd = lambda w: np.asarray(Image.open(f"{SRC}/{name}_{w}.png").convert("RGBA")).astype(float) / 255
    col, fac, dep = rd("colour"), rd("facing"), rd("depth")
    H, W = col.shape[:2]
    k = info["k"]
    size = np.clip(max(H, W) / k * DOT["art"], DOT["least"], DOT["most"])
    s = size / max(H, W)      # from the shot to the drawing
    u = 1 / s                 # a pixel of the drawing, in pixels of the shot
    solid = fac[..., 3] > .5
    n = fac[..., :3] * 2 - 1
    d = (np.round(dep[..., 0] * 255) + dep[..., 1]) / 255 * 400
    d = np.where(solid, d, 420.)
    # the hand trembles: everything is looked up a little beside where it is
    sx, sy = (noise((H, W), 26 * u, 1) - .5) * 1.7 * u, (noise((H, W), 26 * u, 2) - .5) * 1.7 * u
    yy, xx = np.mgrid[:H, :W]
    at = [yy + sy, xx + sx]
    d2 = nd.map_coordinates(d, at, order=0, mode="nearest"); m = nd.map_coordinates(solid.astype(float), at, order=0) > .5
    n2 = np.stack([nd.map_coordinates(n[..., i], at, order=0, mode="nearest") for i in range(3)], -1)
    # lines: where something stands in front of something else, and where two faces meet
    o = max(1, int(round(.55 * u)))
    def jump(v, ax): return np.abs(np.roll(v, o, ax) + np.roll(v, -o, ax) - 2 * v)
    deep = np.maximum(jump(d2, 0), jump(d2, 1))
    step = soft(deep, .55, 1.3)
    turn = np.maximum(1 - (np.roll(n2, o, 0) * np.roll(n2, -o, 0)).sum(-1), 1 - (np.roll(n2, o, 1) * np.roll(n2, -o, 1)).sum(-1))
    fold = soft(turn, .28, .8) * m
    lum = col[..., :3] @ [.3, .59, .11]
    fine = nd.gaussian_filter(lum, .6 * u) - nd.gaussian_filter(lum, 2.2 * u)
    etch = soft(-fine, .035, .10) * m
    busy = nd.gaussian_filter(np.maximum(step, fold), 7 * u)      # where lines crowd, the pen lifts
    press = .62 + .6 * noise((H, W), 34 * u, 3)
    line = np.maximum(nd.gaussian_filter(step, .45 * u) * 1.5, nd.gaussian_filter(fold, .35 * u) * 1.15 * np.clip(1.15 - 1.1 * busy, .25, 1))
    line = np.maximum(line, etch * .55 * np.clip(1.1 - 1.6 * busy, 0, 1)) * press
    rim = m & ~nd.binary_erosion(m, iterations=max(1, int(round(1.1 * u))))
    line = np.maximum(line, nd.gaussian_filter(rim.astype(float), .4 * u) * 1.35)
    # light from the north-west, high: three tones and hatching
    sun = np.array([-.55, .62, .10]); sun = sun / np.linalg.norm(sun)
    lit = (n2 * sun).sum(-1)
    lit = nd.gaussian_filter(np.where(m, lit, .5), .8 * u)
    low = nd.gaussian_filter(d, 5 * u); cast = soft(d - low, .6, 5) * m      # what lies behind and below is darker
    dark = np.clip(.62 - lit * .75 + cast * .45, 0, 1)
    def hatch(ang, gap, seed):
        c, t = np.cos(ang), np.sin(ang)
        q = (xx * c + yy * t) / u + (noise((H, W), 22 * u, seed) - .5) * 3
        return np.abs((q / gap) % 1 - .5) * gap      # drawing pixels from the stroke's middle
    gaps = noise((H, W), 15 * u, 9)
    h1 = (1 - soft(hatch(.75, 4.6, 4), .35, 1.1)) * soft(dark, .50, .70) * soft(gaps, .22, .38)
    h2 = (1 - soft(hatch(-.55, 5.2, 5), .35, 1.1)) * soft(dark, .80, .95)
    line = np.maximum(line, np.maximum(h1 * .55, h2 * .55) * m)
    # thin colour: the thing's own, half drowned in the paper's
    own = np.stack([nd.gaussian_filter(np.where(m, col[..., i], 0), 1.6 * u) for i in range(3)], -1)
    wt = nd.gaussian_filter(m.astype(float), 1.6 * u)[..., None]; own = own / np.maximum(wt, .05)
    l = (own @ [.3, .59, .11])[..., None]
    tint = np.clip(own / np.maximum(l, .07), .35, 2.1)
    wash = PAPER * (1 + (tint - 1) * .32) * (.66 + .46 * soft(l, .02, .62))
    tone = 1.16 - .22 * soft(dark, .38, .50) - .20 * soft(dark, .62, .74) - .12 * soft(dark, .84, .95)
    wash = wash * tone[..., None] * (.95 + .1 * noise((H, W), 40 * u, 6))[..., None]
    # leaves: soft heaps of foliage, lit from above, with curls of ink
    if os.path.exists(f"{SRC}/{name}_bare.png"):
        bare = rd("bare")
        leaf = (np.abs(col - bare).max(-1) > .02) & (col[..., 3] > .3)
        b = max(1, int(1.6 * u))
        leaf = nd.gaussian_filter(nd.binary_opening(leaf, iterations=max(1, int(.5 * u))).astype(float), b) > .33
        if leaf.sum() > 400 * u * u:
            g = np.where(leaf, lum, 0); w8 = leaf.astype(float)
            big = nd.gaussian_filter(g, 7 * u) / np.maximum(nd.gaussian_filter(w8, 7 * u), .05)
            hills = noise((H, W), 15 * u, 11) * .6 + noise((H, W), 34 * u, 12) * .4
            gy, gx = np.gradient(nd.gaussian_filter(hills, 2 * u)); slope = (-gx * .6 - gy) * 15 * u      # lit from above and the left
            inner = nd.gaussian_filter(w8, 9 * u); iy, ix = np.gradient(inner); slope = slope + (ix * .6 + iy) * 22 * u
            tone = np.where(slope > .35, 1.12, np.where(slope > -.5, .98, .80))
            lw = np.stack([nd.gaussian_filter(np.where(leaf, col[..., i], 0), 9 * u) for i in range(3)], -1); ll = (lw @ [.3, .59, .11])[..., None]
            green = PAPER * (1 + (np.clip(lw / np.maximum(ll, .03), .4, 1.9) - 1) * .42) * .84 * tone[..., None]
            curl = np.abs((hills * 9 + noise((H, W), 5 * u, 13) * 1.1) % 1 - .5) < .055
            curl = curl & (slope < .25) & (noise((H, W), 9 * u, 14) > .42)
            edge = leaf & ~nd.binary_erosion(leaf, iterations=max(1, int(1.2 * u)))
            wash = np.where(leaf[..., None], green, wash)
            line = np.where(leaf, np.maximum(nd.gaussian_filter(curl.astype(float), .4 * u) * 1.1, nd.gaussian_filter(edge.astype(float), .4 * u) * 1.3) * press, line)
            m = m | leaf
    a = nd.gaussian_filter(m.astype(float), .35 * u)
    ln = np.clip(line, 0, 1)[..., None] * .93
    rgb = wash * (1 - ln) + INK * ln
    alpha = np.maximum(a, np.clip(line, 0, 1) * nd.gaussian_filter(nd.binary_dilation(m, iterations=max(1, int(u))).astype(float), .4 * u))
    # its foot melts into the paper instead of ending in a cut
    rgb = np.where((alpha > .02)[..., None], rgb, INK)
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)])
    small = Image.fromarray((im * 255).astype("uint8"), "RGBA").resize((max(8, int(W * s)), max(8, int(H * s))), Image.LANCZOS)
    small.save(f"{OUT}/{name}.webp", quality=86, method=6, exact=True)
    return small.size


if __name__ == "__main__":
    from multiprocessing import Pool
    index = json.load(open(f"{SRC}/index.json"))
    todo = [(n, i) for n, i in index.items() if not ONLY or n in ONLY]
    book = json.load(open("art/map/places.json")) if os.path.exists("art/map/places.json") else {}
    with Pool(3) as pool:
        print(pool.starmap(draw, todo, 1))
    for name, info in todo:
        book[info["name"]] = {"file": name} | {k: round(info[k], 2) for k in ("x", "z", "left", "top", "wide", "high")}
    json.dump(dict(sorted(book.items())), open("art/map/places.json", "w"), indent=1)
