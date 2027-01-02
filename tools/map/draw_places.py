"""Step 2 of the map's drawings: turns what tools/map/shoot_places.gd saw of each castle, town and place into a small
drawing in ink and thin colour, art/map/places/<name>.webp, and writes art/map/places.json (where each stands).
Run: python3 tools/map/draw_places.py DIR_OF_SHOTS [--town] [name ...]     (needs numpy, scipy, pillow)
With --town: the Outpost's houses, all on one sheet, art/map/town.webp, and where each lies on it, art/map/town.json.
"""
import json, math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

TOWN = "--town" in sys.argv; SRC = sys.argv[1]; ONLY = [a for a in sys.argv[2:] if a != "--town"]
OUT = "art/map/places"; os.makedirs(OUT, exist_ok=True)
PAPER = np.array([.855, .775, .615]); INK = np.array([.16, .105, .08])
DOT = {"art": 8.0, "most": 1000, "least": 260, "dye": .32} if not TOWN else {"art": 18.0, "most": 760, "least": 40, "dye": .5}      # pixels a metre in the drawing, and its size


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
    solid = (fac[..., 3] > .5) & (col[..., 3] > .35)      # the holes of leaves and nets are holes
    n = fac[..., :3] * 2 - 1
    d = (np.round(dep[..., 0] * 63) + dep[..., 1]) / 64 * 400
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
    tint = np.clip(own / np.maximum(l, .07), .4, 1.6)
    wash = PAPER * (1 + (tint - 1) * DOT["dye"]) * (.66 + .46 * soft(l, .02, .62))
    tone = 1.16 - .22 * soft(dark, .38, .50) - .20 * soft(dark, .62, .74) - .12 * soft(dark, .84, .95)
    wash = wash * tone[..., None] * (.95 + .1 * noise((H, W), 40 * u, 6))[..., None]
    # leaves: soft heaps of foliage, lit from above, with curls of ink
    if os.path.exists(f"{SRC}/{name}_bare.png"):
        bare = rd("bare")
        leaf = (np.abs(col - bare).max(-1) > .02) & (col[..., 3] > .3)
        b = max(1, int(1.6 * u))
        leaf = nd.gaussian_filter(nd.binary_opening(leaf, iterations=max(1, int(.5 * u))).astype(float), b) > .33
        if leaf.sum() > 400 * u * u:
            # one clump over the other from the back to the front, each round, lit from above and inked beneath
            own = np.stack([nd.gaussian_filter(np.where(leaf, col[..., i], 0), 14 * u) + 1e-6 for i in range(3)], -1)
            ll = (own @ [.3, .59, .11])[..., None]; near = nd.gaussian_filter(leaf.astype(float), 14 * u) + 1e-5; body = nd.gaussian_filter(leaf.astype(float), 30 * u); by, bx = np.gradient(body); round_ = np.clip(1 - 26 * u * (-by - .5 * bx), .84, 1.1)
            green = PAPER * (1 + (np.clip(own / np.maximum(ll, 1e-5), .5, 1.55) - 1) * .25) * .76
            bright = np.clip((ll[..., 0] / np.maximum(near, .1)) / max(np.median(ll[leaf]), .01), .88, 1.12)
            r0 = np.clip(np.sqrt(nd.label(leaf)[1] and leaf.sum() / max(1, sum(x > 300 * u * u for x in np.bincount(nd.label(leaf)[0].ravel())[1:]))) / 8.5, 5 * u, 26 * u)
            dice = np.random.default_rng(7); deepin = nd.distance_transform_edt(leaf)
            spots = [(y, x) for y in np.arange(0, H, r0 * .62) for x in np.arange(0, W, r0 * .95)]
            spots = [(y + dice.normal() * r0 * .2, x + dice.normal() * r0 * .3 + (int(y / (r0 * .62)) % 2) * r0 * .47) for y, x in spots]
            crown = np.zeros((H, W), bool)
            ly, lx = np.nonzero(leaf); cy, cx, hy, hx = ly.mean(), lx.mean(), np.ptp(ly) / 2, np.ptp(lx) / 2
            crown_light = lambda y, x: np.clip(1.0 - .24 * ((x - cx) / hx * .6 + (y - cy) / hy), .74, 1.18)      # one sun on the whole crown
            for y, x in sorted(spots):
                iy, ix = int(y), int(x)
                if not (0 <= iy < H and 0 <= ix < W) or deepin[iy, ix] < r0 * .35: continue
                r = r0 * dice.uniform(.85, 1.25); R = int(r * 1.35) + 2
                y0, y1, x0, x1 = max(iy - R, 0), min(iy + R, H), max(ix - R, 0), min(ix + R, W); q = np.s_[y0:y1, x0:x1]
                dy, dx = (yy[q] - y) / r, (xx[q] - x) / r
                ang = np.arctan2(dy, dx); far = np.hypot(dx, dy * 1.12)
                edge = 1 + .085 * np.abs(np.sin(ang * dice.integers(4, 6) + dice.uniform(0, 6))) * 1.6 - .07 + .03 * np.sin(ang * 13 + x)
                inn = far < edge; up = (-dy * .8 - dx * .45)
                lit_ = np.hypot(dx + .30, dy + .42) + .10 * np.sin(ang * 7 + x)      # crescents, not stripes
                t = np.where(lit_ < .42, 1.10, np.where(lit_ < .86, 1.0, np.where(lit_ < 1.16, .87, .76)))
                wash[q] = np.where(inn[..., None], (green[iy, ix] * (1 + (bright[iy, ix] - 1) * .5) * crown_light(y, x)) * t[..., None], wash[q])
                rimmed = np.clip(1 - np.abs(far - edge) * r / (1.35 * u), 0, 1) * (.45 + .7 * soft(-up, -.25, .5))
                leafs = (np.abs(np.hypot((dx * 3.1 + dy) % 1 - .5, (dy * 4.2) % 1 - .25) - .34) < .075 * 1.0) & ((dy * 4.2) % 1 > .38) & (up < .05) & (noise(far.shape, 7 * u, iy) > .30) & (far < .86)
                line[q] = np.where(inn, np.maximum(rimmed, leafs * .6), line[q] * (far > edge) + rimmed * (far <= edge + .1))
                crown[q] |= inn
            outer = crown & ~nd.binary_erosion(crown, iterations=max(1, int(1.0 * u)))
            line = np.maximum(line, nd.gaussian_filter(outer.astype(float), .35 * u) * 1.3)
            leaf = crown
            m = m | leaf
    a = nd.gaussian_filter(m.astype(float), .35 * u)
    ln = np.clip(line, 0, 1)[..., None] * .93
    rgb = wash * (1 - ln) + INK * ln
    alpha = np.maximum(a, np.clip(line, 0, 1) * nd.gaussian_filter(nd.binary_dilation(m, iterations=max(1, int(u))).astype(float), .4 * u))
    # its foot melts into the paper instead of ending in a cut
    rgb = np.where((alpha > .02)[..., None], rgb, INK)
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)])
    small = Image.fromarray((im * 255).astype("uint8"), "RGBA").resize((max(8, int(W * s)), max(8, int(H * s))), Image.LANCZOS)
    if TOWN:
        return small
    small.save(f"{OUT}/{name}.webp", quality=86, method=6, exact=True)
    return small.size


def heart_tree(W, H):
    """The Heart Tree the way a mapmaker draws the one tree everyone knows: trunk, boughs and heaps of blossom.
    Seen from above as it stands it is one shapeless heap. Its foot stays where it is: 49 % across, 74 % down."""
    k = 2; W, H = W * k, H * k; u = k * 1.0
    yy, xx = np.mgrid[:H, :W].astype(float); dice = np.random.default_rng(11)
    wash = np.ones((H, W, 3)) * PAPER; line = np.zeros((H, W)); m = np.zeros((H, W), bool)
    X, Y = .49 * W, .735 * H
    BARK = PAPER * [.66, .53, .43]
    grain = noise((H, W), 14 * u, 21)

    near, side, wide, way, along = np.full((H, W), 1e9), np.zeros((H, W)), np.ones((H, W)), np.zeros((H, W)), np.zeros((H, W))

    def limb(pts, r0, r1):      # one bough, thick to thin; where they meet they are one piece of wood
        n = 90; t = np.linspace(0, 1, n); q = np.array(pts, float); deg = len(q) - 1
        c = sum(math.comb(deg, i) * (t ** i * (1 - t) ** (deg - i))[:, None] * q[i] for i in range(deg + 1))
        for i in range(n):
            r = r1 + (r0 - r1) * (1 - t[i]) ** 1.5
            d = c[min(i + 1, n - 1)] - c[max(i - 1, 0)]; d /= np.hypot(*d) + 1e-9
            x0, x1, y0, y1 = (int(np.clip(v, 0, w)) for v, w in ((c[i, 0] - r * 1.3 - 4, W), (c[i, 0] + r * 1.3 + 5, W), (c[i, 1] - r * 1.3 - 4, H), (c[i, 1] + r * 1.3 + 5, H)))
            b = np.s_[y0:y1, x0:x1]; dx, dy = xx[b] - c[i, 0], yy[b] - c[i, 1]
            f = np.hypot(dx, dy) / r; hit = f < near[b]
            for to, v in ((near, f), (side, (dx * .8 + dy * .25) / r), (wide, r), (way, (dx * -d[1] + dy * d[0]) / r), (along, t[i] * n)): to[b] = np.where(hit, v, to[b])

    w, h = W / 100, H / 100
    for dx, dy, r in ((-19, 2.5, 0), (18, 3.5, 0), (-11, 7.5, 0), (11, 8, 0), (-2, 9, 0)):      # roots over the paving
        limb([(X + dx * .1 * w, Y - 5 * h), (X + dx * .45 * w, Y + dy * .5 * h), (X + dx * w, Y + dy * h)], 4.6 * w, .5 * w)
    for to, via, r in (((-31, -27), (-7, -22), 3.2), ((31, -28), (8, -21), 3.2), ((-17, -40), (-5, -24), 3.4), ((18, -42), (5, -25), 3.4), ((1, -50), (-2, -26), 4.0)):
        limb([(X, Y - 10 * h), (X + via[0] * w, Y + via[1] * h), (X + to[0] * w, Y + to[1] * h)], r * w, 1.0 * w)
    limb([(X - .5 * w, Y + 1 * h), (X + 1.6 * w, Y - 9 * h), (X - .6 * w, Y - 24 * h)], 7.0 * w, 4.0 * w)
    m = near < 1
    wash[m] = (BARK * (1.14 - .22 * soft(side, -.15, .25) - .24 * soft(side, .3, .7))[..., None])[m]
    furrow = np.clip(1.2 - np.abs((way * 3.2 + grain * 1.3) % 1 - .5) * wide / 3.2 / (.9 * u), 0, 1) * (wide > 5 * u) * soft(noise((H, W), 9 * u, 22), .42, .6)
    line[m] = (furrow * .7)[m]
    line = np.maximum(line, np.clip(1.4 - np.abs(near - 1) * wide / (1.5 * u), 0, 1) * (near < 1.25))

    # heaps of blossom, the back ones first; the low middle is left open, so that the trunk and its boughs show
    heaps = [(0, -62, 15), (-17, -58, 14), (17, -59, 14), (-30, -48, 13.5), (31, -49, 13.5), (-8, -50, 15), (11, -49, 15), (-40, -37, 10.5), (41, -38, 10.5),
             (-23, -40, 13), (24, -41, 13), (1, -40, 13), (-33, -29, 10), (34, -30, 10), (-15, -32, 8.5), (17, -32, 8.5)]
    heapy = np.zeros((H, W), bool)
    ROSE = PAPER * [.99, .80, .79]
    for n, (hx, hy, hr) in enumerate(heaps):
        cx, cy, R = X + hx * .96 * w, Y + (hy * .93 + 1) * h, hr * w * .98
        r0 = R * .30; bits = []
        for a in range(60):
            g = a * 2.39996; f = np.sqrt((a + .5) / 60) * .93
            bits.append((cy + f * np.sin(g) * R * .84 + dice.normal() * r0 * .12, cx + f * np.cos(g) * R + dice.normal() * r0 * .12))
        for y, x in sorted(bits):
            nx, ny = (x - cx) / R, (y - cy) / (R * .84)
            light = .97 - .30 * (nx * .62 + ny * .78) - .05 * (hy + 45) / 20 * 1      # the whole heap is a ball in the sun
            r = r0 * dice.uniform(.85, 1.2); Q = int(r * 1.4) + 2; iy, ix = int(y), int(x)
            b = np.s_[max(iy - Q, 0):min(iy + Q, H), max(ix - Q, 0):min(ix + Q, W)]
            dy, dx = (yy[b] - y) / r, (xx[b] - x) / r; ang = np.arctan2(dy, dx); far = np.hypot(dx, dy * 1.1)
            edge = .95 + .13 * np.abs(np.sin(ang * 3.5 + x)); inn = far < edge
            lit = np.hypot(dx + .3, dy + .42); t = np.where(lit < .5, 1.05, np.where(lit < .95, 1.0, .90))
            c = ROSE * light; c = c * (1 - .35 * max(0, .92 - light) * np.array([.2, .9, .3]))
            wash[b] = np.where(inn[..., None], c * t[..., None], wash[b])
            low = soft(dx * .5 + dy, -.1, .7); outer = soft(np.hypot(nx, ny), .62, .9)      # ink where it turns from the sun, and round the heap
            shut = .20 + .55 * low * (1.1 - light) * 2.0 + .45 * outer
            rim = np.clip(1.25 - np.abs(far - edge) * r / (1.15 * u), 0, 1) * np.clip(shut, 0, 1)
            line[b] = np.where(inn, rim, np.maximum(line[b] * (far > edge), rim * (far < edge + .12)))
            m[b] |= inn; heapy[b] |= inn
    lum = (wash @ [.3, .59, .11]); dark = np.median(lum[heapy]) - lum if heapy.any() else lum * 0      # fine hatching in the shade
    h1 = np.abs(((xx + yy * .55 + grain * 14 * u) / (5.2 * u)) % 1 - .5) * 5.2 * u < .55 * u
    line = np.where(heapy & h1, np.maximum(line, .55 * soft(nd.gaussian_filter(dark, 3 * u), .03, .12) * soft(noise((H, W), 7 * u, 31), .25, .5)), line)
    for i in range(70):      # petals on the paving
        a = dice.uniform(0, 6.28); f = np.sqrt(dice.random()); x, y = X + np.cos(a) * f * 30 * w, Y + 5 * h + np.sin(a) * f * 9 * h
        b = np.hypot(xx - x, (yy - y) * 1.5) < dice.uniform(1.6, 3.0) * u; b &= ~m
        wash[b] = ROSE * 1.02; m |= b
    hull = m & ~nd.binary_erosion(m, iterations=max(1, int(u)))
    line = np.maximum(line, nd.gaussian_filter((hull & (line > .05)).astype(float), .5 * u) * 1.2)
    ln = np.clip(line, 0, 1)[..., None] * .93
    a = np.maximum(nd.gaussian_filter(m.astype(float), .4 * u), np.clip(line, 0, 1))
    rgb = (wash * (.96 + .08 * noise((H, W), 40 * u, 6))[..., None]) * (1 - ln) + INK * ln
    rgb = np.where((a > .02)[..., None], rgb, INK)
    return Image.fromarray((np.clip(np.dstack([rgb, a]), 0, 1) * 255).astype("uint8"), "RGBA").resize((W // k, H // k), Image.LANCZOS)


if __name__ == "__main__":
    from multiprocessing import Pool
    index = json.load(open(f"{SRC}/index.json"))
    todo = [(n, i) for n, i in index.items() if not ONLY or n in ONLY]
    if TOWN:      # one sheet: rows of houses, the tallest first
        with Pool(3) as pool:
            made = zip(todo, pool.starmap(draw, todo, 1))
        made = sorted([(e, heart_tree(*im.size) if e[1]["name"] == "HeartTree" else im) for e, im in made], key=lambda e: -e[1].height)
        sheet = Image.new("RGBA", (4096, 4096)); x = y = row = 0; book = {}
        for (name, info), im in made:
            if x + im.width + 8 > sheet.width: x, y, row = 0, y + row, 0
            row = max(row, im.height + 8)
            sheet.paste(im, (x + 4, y + 4))
            book[info["name"]] = {"on": [x + 4, y + 4, im.width, im.height]} | {k: round(info[k], 2) for k in ("left", "top", "wide", "high")} | {"as": info.get("as")}
            x += im.width + 8
        sheet = sheet.crop((0, 0, 4096, -(-(y + row) // 64) * 64)); print(len(book), "houses on", sheet.size)
        sheet.save("art/map/town.webp", quality=86, method=6, exact=True)
        if "HeartTree" in book:      # a little smaller than it is, or it hides its neighbours
            book["HeartTree"] |= {k: round(book["HeartTree"][k] * .84, 2) for k in ("left", "top", "wide", "high")}
        book["sheet"] = sheet.size
        json.dump(dict(sorted(book.items())), open("art/map/town.json", "w"), indent=1)
        sys.exit()
    book = json.load(open("art/map/places.json")) if os.path.exists("art/map/places.json") else {}
    with Pool(3) as pool:
        print(pool.starmap(draw, todo, 1))
    for name, info in todo:
        book[info["name"]] = {"file": name} | {k: round(info[k], 2) for k in ("x", "z", "left", "top", "wide", "high")}
    json.dump(dict(sorted(book.items())), open("art/map/places.json", "w"), indent=1)
