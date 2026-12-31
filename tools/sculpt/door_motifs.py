"""The carvings on the town's doors: art/textures/doors/motifs.png (8 x 6 cells,
one picture each, as a height map) and bands.png (8 running borders, tiling in x).

    python tools/sculpt/door_motifs.py <icons.json of the npm package @iconify-json/game-icons>

The silhouettes, all but the planet, are from game-icons.net (CC BY 3.0, see art/textures/doors/CREDITS.md);
this turns each into something a chisel would leave: a rounded relief with a
cut trench round it, on a tooled ground. The bands are drawn here.
Needs numpy, scipy, pillow, cairosvg. The order must match MOTIFS in
scripts/outpost/town/doors/door_designs.gd.
"""
import io
import json
import os
import re
import sys

import cairosvg
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "textures", "doors")
CELL, COLS, ROWS = 384, 8, 6
MOTIFS = """wheat scissors sunflower quill-ink pocket-bow scales campfire rune-stone
anvil griffin-shield skeleton-key windmill shirt night-sleep beer-stein lotus
compass all-seeing-eye heraldic-sun horse-head guarded-tower old-lantern circling-fish flowers
wood-axe mushrooms bee amphora sewing-string planet dove candle-light
shiny-apple mountaintop harp palette gargoyle stag-head cat cuckoo-clock
acorn oak-leaf owl fruit-tree crossed-swords butterfly star-formation pine-tree""".split()
rng = np.random.default_rng(11)


def noise(h, w, s, wrap=False):
    n = gaussian_filter(rng.standard_normal((h, w)), s, mode="wrap" if wrap else "reflect")
    return n / np.abs(n).max()


def relief(solid, soft, trench, wrap=False):
    """0..1 height of a carving from its silhouette (True = left standing)."""
    pad = solid.shape[1] if wrap else 0
    s = np.hstack([solid] * 3) if wrap else solid
    inside = distance_transform_edt(s)
    outside = distance_transform_edt(~s)
    if wrap:
        inside, outside = inside[:, pad:2 * pad], outside[:, pad:2 * pad]
    k = np.clip(inside / soft, 0, 1)
    up = np.sqrt(np.clip(1 - (1 - k) ** 2, 0, 1))
    ground = 0.12 + 0.14 * np.clip(outside / trench, 0, 1)
    h, w = solid.shape
    tool = noise(h, w, soft * 0.35, wrap) * 0.035
    return np.where(solid, 0.42 + 0.5 * up + tool, ground + tool * 1.4)


def _span(q):
    n = [float(v) for v in re.findall(r"-?\d*\.?\d+", q)]
    return max(n) - min(n)


def drawn(body, n):
    svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">' + body.replace("currentColor", "#000") + "</svg>"
    pic = Image.open(io.BytesIO(cairosvg.svg2png(svg.encode(), output_width=int(n * 0.82))))
    a = np.zeros((n, n))
    o = (n - pic.height) // 2
    a[o:o + pic.height, o:o + pic.width] = np.asarray(pic)[..., 3] / 255.0
    return a


def planet(n):
    """Ours: a globe low in a wide, tilted ring. The ring goes behind it above and
    over it below, with nothing on the line (game-icons' "moon-orbit" has a moon
    there, and Noah took it for a Poke Ball)."""
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    c, s = np.cos(0.42), np.sin(0.42)
    u, v = x * c - y * s, x * s + y * c
    globe = np.hypot(x, y)
    out, gap = np.hypot(u / 0.86, v / 0.34), np.hypot(u / 0.66, v / 0.185)
    ring = (out < 1) & (gap > 1)
    front = v > 0
    near = (np.hypot(u / 0.91, v / 0.39) < 1) & (np.hypot(u / 0.61, v / 0.135) > 1) & front
    return ((globe < 0.5) & ~near) | (ring & (front | (globe > 0.55)))


def motif(body, moon_only=False):
    n = CELL * 2
    if moon_only:      # the crescent without its Zs: the longest outline
        d = max(re.findall(r'd="([^"]+)"', body), key=len)
        body = '<path d="%s"/>' % max(re.findall(r"M[^Mm]+", d), key=lambda q: _span(q))
    if body == "planet":
        a = planet(n).astype(float)
    else:
        a = drawn(body, n)
    # a knife doesn't draw a perfect curve
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    xx = np.clip(xx + noise(n, n, 26) * 5, 0, n - 1).astype(int)
    yy = np.clip(yy + noise(n, n, 26) * 5, 0, n - 1).astype(int)
    a = gaussian_filter(a[yy, xx], 1.6) > 0.5
    h = gaussian_filter(relief(a, 17.0, 15.0), 1.3)
    return h.reshape(CELL, 2, CELL, 2).mean((1, 3))


def bands():
    H, W = 256, 1024      # drawn at 2x height detail, one row = 128 px
    y, x = np.mgrid[0:H, 0:W].astype(float)
    v = (y / H - 0.5) * 2          # -1..1 across
    u = x / W                      # one tile
    t = 2 * np.pi
    edge = np.abs(v) > 0.86
    out = []
    # 0 three-strand plait
    b = np.zeros((H, W), bool)
    lay = np.zeros((H, W))
    for k in range(3):
        c = 0.5 * np.sin(t * (u * 4 + k / 3))
        over = np.cos(t * (u * 8 + 2 * k / 3))
        d = np.abs(v - c)
        z = np.sqrt(np.clip(1 - (d / 0.21) ** 2, 0, 1)) * (0.62 + 0.3 * over)
        lay = np.maximum(lay, z * (d < 0.21))
        b |= d < 0.21
    out.append(np.where(edge, 0.8, np.where(b, 0.3 + 0.62 * lay, 0.14)))
    # 1 vine with leaves
    c = 0.32 * np.sin(t * u * 3)
    b = np.abs(v - c) < 0.075
    for i in range(12):
        uc = (i + 0.5) / 12
        s = 1 if i % 2 else -1
        cy = 0.32 * np.sin(t * uc * 3) + s * 0.36
        dx = ((u - uc - s * 0.004 + 0.5) % 1 - 0.5) * W / (H / 2)
        dy = v - cy
        a = 0.6 * s
        p, q = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        leaf = np.abs(q) < 0.17 * np.clip(1 - (p / 0.33) ** 2, 0, 1)
        b |= leaf & (np.abs(q) > 0.012)
    out.append(relief(b | edge, 13, 12, True))
    # 2 breaking waves
    b = np.zeros((H, W), bool)
    n = 8
    for i in range(n):
        dx = ((u - (i + 0.5) / n + 0.5) % 1 - 0.5) * W / (H / 2)
        r = np.hypot(dx, v + 0.05)
        th = np.arctan2(v + 0.05, dx)
        for turn in range(3):
            b |= (np.abs(r - 0.07 * (th / t + 0.5 + turn) * 2.6) < 0.05) & (r < 0.47)
    b |= (v > 0.52) & (v < 0.7)
    out.append(relief(b | edge, 12, 12, True))
    # 3 lozenges with a boss in each
    p = np.abs(((u * 10) % 1) - 0.5) * 2
    d = p + np.abs(v) / 0.78
    out.append(relief(((d < 0.98) & (d > 0.72)) | (d < 0.36) | edge, 12, 12, True))
    # 4 rope
    s = (u * 22 + v * 0.55) % 1
    r = np.sqrt(np.clip(1 - (v / 0.62) ** 2, 0, 1))
    out.append(np.where(np.abs(v) < 0.62, 0.25 + 0.7 * r * np.sqrt(np.clip(1 - (2 * s - 1) ** 2, 0, 1)) ** 0.6, np.where(edge, 0.7, 0.14)))
    # 5 chip-carved triangles
    p = np.abs(((u * 12) % 1) - 0.5) * 2
    a1 = np.clip((0.78 - v) / 1.56 - p, 0, 1)
    out.append(np.where(edge, 0.85, 0.85 - 0.72 * np.clip(a1 * 2.2, 0, 1)))
    # 6 scallops / fish scales
    h = np.zeros((H, W))
    for row in range(3, -1, -1):
        cx = ((u * 9 + 0.5 * (row % 2)) % 1 - 0.5) * 2
        cy = (v + 0.95 - row * 0.5) / 0.75
        r = np.hypot(cx, cy)
        m = (r < 1) & (cy > 0)
        h = np.where(m, 0.3 + 0.5 * (1 - r) + 0.25 * (r < 0.93), h)
    out.append(np.where(edge, 0.8, h))
    # 7 ears of wheat, head to tail
    b = np.abs(v) < 0.045
    for i in range(24):
        uc = i / 24
        for s in (-1, 1):
            dx = ((u - uc + 0.5) % 1 - 0.5) * W / (H / 2)
            dy = v - s * 0.3
            a = 0.75 * s
            p, q = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
            b |= (p / 0.3) ** 2 + (q / 0.105) ** 2 < 1
    out.append(relief(b | edge, 14, 12, True))
    rows = []
    for a in out:
        a = np.clip(a + noise(H, W, 5, True) * 0.03, 0, 1)
        a = gaussian_filter(a, 1.4, mode=("nearest", "wrap"))
        rows.append(a.reshape(H // 2, 2, W).mean(1))
    return np.vstack(rows)


def save(a, name):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name), optimize=True)


icons = json.load(open(sys.argv[1]))["icons"]
sheet = np.full((CELL * ROWS, CELL * COLS), 0.26)
for i, name in enumerate(MOTIFS):
    r, c = divmod(i, COLS)
    sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = motif(name if name == "planet" else icons[name]["body"], name == "night-sleep")
save(sheet, "motifs.png")
save(bands(), "bands.png")
