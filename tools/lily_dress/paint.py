"""Paints the cloth of Lily's skirt (scripts/characters/lily_skirt.gd): three square tiles, each going
round her four times (moss skirt, petal overskirt) or eight (petticoat lace). Left meets right.
  python3 tools/lily_dress/paint.py [out dir]        (needs pillow and numpy)
"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../../art/lily/dress")
S, K = 1024, 2                 # size of a tile, painted K times larger
N = S * K
MOSS, SAGE, DEEP = (112, 122, 64), (140, 150, 90), (66, 82, 42)
CREAM, GOLD, BARK = (240, 231, 208), (206, 176, 104), (112, 80, 54)
ROSE, WHITE, YOLK = (196, 122, 104), (250, 246, 234), (226, 176, 74)


def noise(cells, seed):
    """Soft cloudy noise 0..1 that tiles."""
    r = np.random.default_rng(seed).random((cells, cells))
    im = Image.fromarray((np.tile(r, (3, 3)) * 255).astype("uint8")).resize((N * 3, N * 3) if N * 3 < 7000 else (6144, 6144), Image.BICUBIC)
    a = np.asarray(im, float) / 255
    k = a.shape[0] // 3
    return a[k:2 * k, k:2 * k]


def cloth(col, seed, fold=0.05):
    y, x = np.mgrid[0:N, 0:N] / N
    v = 1 + 0.09 * (noise(5, seed) - 0.5) + 0.08 * (noise(17, seed + 1) - 0.5)
    v += fold * np.cos(x * 2 * math.pi * 6 + 1.5 * np.sin(y * 3)) * (0.3 + y)
    v += 0.035 * np.sign(np.sin(x * N * math.pi / 3)) * np.sign(np.sin(y * N * math.pi / 3))      # the weave
    a = np.asarray(col, float)[None, None] * v[..., None]
    warm = (noise(4, seed + 2) - 0.5)[..., None] * np.array([8, 2, -5])
    return Image.fromarray(np.clip(a + warm, 0, 255).astype("uint8")).convert("RGBA")


class Pen:
    """Draws on a tile that wraps left to right; sizes are shares of the tile."""
    def __init__(s, im): s.im = im; s.d = ImageDraw.Draw(im)

    def poly(s, pts, col):
        for o in (-1, 0, 1): s.d.polygon([((x + o) * N, y * N) for x, y in pts], fill=col)

    def line(s, pts, col, w):
        for o in (-1, 0, 1):
            q = [((x + o) * N, y * N) for x, y in pts]
            s.d.line(q, fill=col, width=int(w * N), joint="curve")
            for p in (q[0], q[-1]): r = w * N / 2; s.d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=col)

    def dot(s, x, y, r, col, ry=None):
        ry = ry or r
        for o in (-1, 0, 1): s.d.ellipse([(x + o - r) * N, (y - ry) * N, (x + o + r) * N, (y + ry) * N], fill=col)

    def leaf(s, x, y, a, l, w, col, rib):
        c, t = math.cos(a), math.sin(a)
        side = [(k / 12, w * math.sin(math.pi * (k / 12) ** 0.75)) for k in range(13)]
        pts = [(u * l, h) for u, h in side] + [(u * l, -h) for u, h in reversed(side)]
        s.poly([(x + u * c - h * t, y + u * t + h * c) for u, h in pts], col)
        s.line([(x, y), (x + l * .86 * c, y + l * .86 * t)], rib, .0022)

    def daisy(s, x, y, r, turn=0.0, petals=11):
        for k in range(petals):
            a = turn + k * 2 * math.pi / petals
            s.leaf(x, y, a, r, r * .2, WHITE if k % 2 else (236, 230, 214), (214, 206, 188))
        s.dot(x, y, r * .32, (176, 128, 48)); s.dot(x - r * .04, y - r * .05, r * .26, YOLK)

    def mushroom(s, x, y, h, lean=0.0):
        s.poly([(x - h * .13, y), (x + h * .13, y), (x + h * .1 + lean, y - h * .7), (x - h * .1 + lean, y - h * .7)], CREAM)
        cap = [(x + lean + h * .5 * math.cos(a), y - h * .62 - h * .46 * math.sin(a)) for a in np.linspace(0, math.pi, 20)]
        s.poly(cap, ROSE); s.line([cap[0], cap[-1]], (150, 84, 72), h * .06)
        for dx, dy, r in ((-.2, .78, .06), (.08, .9, .07), (.28, .74, .045)): s.dot(x + lean + h * dx, y - h * dy, h * r, CREAM)

    def fern(s, x, y, h, bend):
        top = []
        for k in range(15):
            u = k / 14; px, py = x + bend * u * u, y - h * u; top.append((px, py))
            if 0 < k < 14:
                l = h * .3 * (1 - u) ** .8 + .004
                for side in (-1, 1): s.leaf(px, py, -math.pi / 2 + side * 1.05 + bend * 3 * u, l, l * .16, SAGE if side > 0 else (150, 164, 100), DEEP)
        s.line(top, (156, 168, 104), .003)


def finish(im, name):
    im = im.resize((S, S), Image.LANCZOS)
    im.save(os.path.join(OUT, name), optimize=True); print(name, im.size)


def raised(base, draw):
    """Embroidery: painted on its own sheet and laid down with a soft shadow, so the thread stands up."""
    lay = Image.new("RGBA", (N, N), (0, 0, 0, 0)); draw(Pen(lay))
    a = lay.getchannel("A"); sh = Image.new("L", (N, N), 0); sh.paste(a.point(lambda v: v * 0.55), (4 * K // 2, 5 * K // 2))
    base.paste((30, 36, 18), (0, 0), sh.filter(ImageFilter.GaussianBlur(3 * K)))
    thread = np.asarray(lay, float).copy(); y, x = np.mgrid[0:N, 0:N]
    thread[..., :3] *= (0.94 + 0.09 * np.sin((x + y * 1.7) * math.pi / (2.2 * K)))[..., None]
    base.alpha_composite(Image.fromarray(np.clip(thread, 0, 255).astype("uint8"), "RGBA"))
    return base


def skirt():
    im = cloth(MOSS, 3)
    a = np.asarray(im, float).copy(); y = np.linspace(0, 1, N)[:, None, None]
    a[..., :3] *= 1.06 - 0.24 * y ** 2                                      # deeper toward the hem
    im = Image.fromarray(np.clip(a, 0, 255).astype("uint8"), "RGBA")

    def work(p):
        rnd = random.Random(5)
        vine = [(k / 60, .80 + .022 * math.sin(k / 60 * 4 * math.pi)) for k in range(61)]
        p.line(vine, GOLD, .0048)
        for k in range(1, 60, 3):
            x, y = vine[k]; up = -1 if (k // 3) % 2 else 1
            p.leaf(x, y, up * (1.0 + rnd.random() * .3), .042, .0095, SAGE if up < 0 else (156, 168, 104), GOLD)
        for x, y, r in ((.125, .772, .034), (.375, .828, .026), (.625, .772, .03), (.875, .828, .026)): p.daisy(x, y, r, x * 9)
        for x, h, b in ((.03, .13, .02), (.25, .16, -.025), (.47, .12, .02), (.55, .15, -.02), (.76, .14, .025), (.95, .15, -.02)): p.fern(x, .955, h * .72, b)
        for x, h, l in ((.15, .058, .004), (.185, .04, -.003), (.66, .062, -.005), (.695, .042, .004), (.40, .046, .002)): p.mushroom(x, .955, h, l)
        for k in range(34):                                                  # seed stitches scattered up the cloth
            x, y = rnd.random(), .12 + .6 * rnd.random() ** .7
            if k % 4 == 0: p.daisy(x, y, .0125, x * 7, 8)
            else: p.leaf(x, y, rnd.random() * 6.28, .017, .0042, (150, 164, 100), GOLD)
        p.line([(0, .958), (1, .958)], GOLD, .005); p.line([(0, .985), (1, .985)], CREAM, .012)
        for k in range(64): p.dot((k + .5) / 64, .971, .0036, CREAM)
    finish(raised(im, work).convert("RGB"), "skirt.png")


def petals():
    """Overskirt: leaves side by side, a lower row showing between them, cut out along their edges."""
    cut = Image.new("L", (N, N), 0); col = cloth(SAGE, 21, 0.03); pc = Pen(cut)
    def shape(cx, w, top, tip):
        r = []
        for k in range(41):
            u = k / 40; h = w * (1 - max(0.0, (u - .45) / .55) ** 1.7) if u > .45 else w
            r.append((h, top + (tip - top) * u))
        return [(cx - h, y) for h, y in r] + [(cx + h, y) for h, y in reversed(r)]
    def leafy(cx, w, tip, tone):
        pts = shape(cx, w, -.02, tip)
        m = Image.new("L", (N, N), 0); Pen(m).poly(pts, 255); cut.paste(255, (0, 0), m)
        sh = m.filter(ImageFilter.GaussianBlur(14 * K)); col.paste((52, 64, 32), (0, 0), sh.point(lambda v: int(v * .5)))
        g = np.asarray(cloth(tone, int(cx * 100) + 7, .02), float).copy(); y = np.linspace(0, 1, N)[:, None, None]; g[..., :3] *= .9 + .22 * y
        col.paste(Image.fromarray(np.clip(g, 0, 255).astype("uint8"), "RGBA"), (0, 0), m)
        p = Pen(col); p.line([(cx, 0), (cx, tip - .03)], GOLD, .006)
        for k in range(9):
            y0 = .10 + k * (tip - .2) / 9
            for side in (-1, 1): p.line([(cx + side * w * t * .86, y0 + .10 * t ** 1.4) for t in np.linspace(0, 1 - max(0, (y0 - tip * .55)) * 1.5, 9)], (172, 184, 122), .0032)
        q = pts[:41] + pts[41:]; p.line(q, GOLD, .009); p.line([(x * .985 + cx * .015, y) for x, y in q], (228, 206, 146), .0025)
    for cx in (.0, .5): leafy(cx + .25, .20, .80, (112, 128, 68))
    for cx in (.0, .5): leafy(cx, .235, .965, SAGE)
    p = Pen(col)
    for cx in (.0, .5): p.daisy(cx, .80, .035, .3); p.leaf(cx + .03, .82, .7, .05, .012, (112, 128, 68), GOLD); p.leaf(cx - .03, .82, 2.44, .05, .012, (112, 128, 68), GOLD)
    col.putalpha(cut)
    rgb = Image.new("RGBA", (N, N), SAGE + (0,)); rgb.paste(col, (0, 0)); finish(rgb, "petals.png")


def lace():
    im = cloth(CREAM, 41, .07); cut = Image.new("L", (N, N), 255); c = Pen(cut); p = Pen(im)
    c.poly([(-.1, .93), (1.1, .93), (1.1, 1.1), (-.1, 1.1)], 0)
    for k in range(8): c.dot((k + .5) / 8, .925, .0615, 255)
    for k in range(8):
        x = (k + .5) / 8
        for j in range(5): a = math.pi * (.1 + .2 * j); c.dot(x + .040 * math.cos(a), .93 + .040 * math.sin(a), .0085, 0)
        for j in range(6): a = j * math.pi / 3; c.dot(x + .016 * math.cos(a), .912 + .016 * math.sin(a), .0062, 0)
        c.dot(k / 8, .885, .010, 0, .015)
    p.line([(0, .855), (1, .855)], (206, 192, 160), .004); p.line([(0, .84), (1, .84)], MOSS, .009)
    im.putalpha(cut); finish(im, "lace.png")


os.makedirs(OUT, exist_ok=True)
skirt(); petals(); lace()
