"""Paints the surfaces of Lily's house: wood, bark, plaster, cloth, stone, metal...

One square per material, every one tiles. Written as two sheets (colour, and
relief) that Godot cuts into texture arrays: art/lily/surfaces.webp and
surfaces_relief.webp. LAYERS gives each layer's name and how many metres one
tile covers (0: the UVs run 0..1 over the piece, like a leaf or a rug).

    python3 tools/lily_house/textures.py [layer ...]     (about 2 minutes)
"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd
from scipy.spatial import cKDTree

N = 1024
COLS = 4
LAYERS = [('wood', 1.0), ('walnut', 1.0), ('bark', 1.2), ('plaster', 2.4), ('paint', 1.0), ('linen', .3), ('quilt', 1.7), ('knit', .36),
          ('leather', .5), ('parchment', .5), ('stone', .8), ('metal', .45), ('leaf', 0), ('petal', 0), ('runner', 0), ('roundrug', 0),
          ('moss', .5), ('glaze', .5), ('wicker', .3), ('wax', .4), ('spines', 0), ('wallpaper', 1.15), ('damask', .5), ('slice', 0),
          ('fleece', .45), ('tiles', .9), ('embroidery', .6), ('starcloth', .7),
          ('leftpage', 0), ('rightpage', 0), ('cutstone', 1.15), ('oldwood', 1.25)]      # the last two are the stores' own: worn, calm from afar, crisp up close
INDEX = {n: i for i, (n, _) in enumerate(LAYERS)}
SCALE = {n: s for n, s in LAYERS}
Y, X = np.mgrid[0:N, 0:N] / N
C = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


# ------------------------------------------------------------------ brushes

def noise(seed, beta=2.2, lo=0, hi=1e9, sx=1., sy=1.):
    """Smooth random field that tiles: mean 0, deviation 1. sx/sy > 1 stretch it that way."""
    w = np.fft.rfft2(np.random.default_rng(seed).normal(size=(N, N)))
    fy = np.fft.fftfreq(N)[:, None] * N * sy
    fx = np.fft.rfftfreq(N)[None] * N * sx
    f = np.hypot(fx, fy); f[0, 0] = 1
    a = f ** (-beta / 2) * (f >= lo) * np.exp(-(f / hi) ** 2); a[0, 0] = 0
    g = np.fft.irfft2(w * a, s=(N, N))
    return (g / (g.std() + 1e-12)).astype(np.float32)


def cells(seed, n, jitter=.9, sx=1., sy=1.):
    """Tiling Voronoi on a loose grid: nearest and second distance (in cells), and which cell."""
    r = np.random.default_rng(seed)
    nx, ny = max(1, round(n / sx)), max(1, round(n / sy))
    gy, gx = np.mgrid[0:ny, 0:nx]
    p = np.stack([(gx + .5 + (r.random((ny, nx)) - .5) * jitter + .5 * (gy % 2) * (ny % 2 == 0)) / nx, (gy + .5 + (r.random((ny, nx)) - .5) * jitter) / ny], -1).reshape(-1, 2)
    k = np.arange(len(p))
    P = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); K = np.tile(k, 9)
    s = np.array([nx, ny])
    d, i = cKDTree(P * s).query(np.stack([X, Y], -1).reshape(-1, 2) * s, k=2, workers=1)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), K[i[:, 0]].reshape(N, N), (P[i[:, 0]]).reshape(N, N, 2)


def warp(img, dx, dy):
    c = np.stack([(Y + dy) * N, (X + dx) * N])
    if img.ndim == 2:
        return nd.map_coordinates(img, c, order=1, mode='grid-wrap')
    return np.stack([nd.map_coordinates(img[..., k], c, order=1, mode='grid-wrap') for k in range(img.shape[2])], -1)


def ramp(t, *stops):
    """Colour along stops: (position, 'rrggbb')."""
    ps = [s[0] for s in stops]; cs = np.stack([C(s[1]) for s in stops])
    return np.stack([np.interp(t, ps, cs[:, k]) for k in range(3)], -1)


def mix(a, b, t):
    a, b = [C(v) if isinstance(v, str) else v for v in (a, b)]
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def oil(img, r=3):
    """Kuwahara: the calmest of four neighbouring patches, which reads as brush dabs."""
    k = 2 * r + 1; lum = img.mean(-1)
    m = nd.uniform_filter(img, (k, k, 0), mode='wrap'); lm = nd.uniform_filter(lum, k, mode='wrap')
    v = nd.uniform_filter(lum * lum, k, mode='wrap') - lm * lm
    best, out = None, None
    for sy, sx in ((r, r), (r, -r), (-r, r), (-r, -r)):
        vv, mm = np.roll(v, (sy, sx), (0, 1)), np.roll(m, (sy, sx), (0, 1))
        if best is None: best, out = vv.copy(), mm.copy()
        else:
            q = vv < best; best[q] = vv[q]; out[q] = mm[q]
    return out


S = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
N01 = lambda x: (x - x.min()) / (np.ptp(x) + 1e-9)
blur = lambda x, s: nd.gaussian_filter(x, s, mode='wrap')
dabs = lambda seed, amt=.05, s=1.: 1 + amt * noise(seed, 1.6, 3, 60 * s)[..., None]


def finish(col, h, gloss=.2, depth=1., oils=2, wrap=True):
    """Colour and relief of one layer. h: height, about 0..1. gloss: number or map."""
    if oils: col = .35 * col + .65 * oil(col, oils)
    cav = h - blur(h, 14)
    col = col * (1 + np.clip(cav, -.5, .5) * .55)[..., None]        # dirt in the hollows, wear on the ridges
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 26 * depth
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 26 * depth
    n = 1 / np.sqrt(1 + gx * gx + gy * gy)
    rel = np.stack([.5 - .5 * gx * n, .5 - .5 * gy * n, np.clip(.5 + cav, 0, 1) if h.std() else h * 0 + .5], -1)
    g = np.broadcast_to(np.asarray(gloss, float), (N, N))
    return np.clip(col, 0, 1), np.clip(np.dstack([rel, g]), 0, 1)


# ------------------------------------------------------------------ surfaces

def grain(seed, rings=7, wander=.55, knots=5, sy=7.):
    """Growth rings of a sawn board, running up V, bending round knots."""
    r = np.random.default_rng(seed)
    v = X * rings + wander * noise(seed + 1, 2.6, 0, 24, 1, sy) + .10 * noise(seed + 2, 2, 4, 60, 1, sy)
    kn = np.zeros((N, N))
    for _ in range(knots):
        cx, cy, s = r.random(), r.random(), r.uniform(.018, .034)
        dx = (X - cx + .5) % 1 - .5; dy = ((Y - cy + .5) % 1 - .5)
        d = np.hypot(dx, dy * .55) / s
        v = v + np.sign(dx) * 1.1 * np.exp(-d * .45) * np.minimum(d, 1)
        kn = np.maximum(kn, np.exp(-(d * .9) ** 2))
    s = v % 1.0
    late = np.clip(S(.35, .97, s) * (1 - S(.97, 1., s)), 0, 1)
    fib = noise(seed + 3, 1.2, 8, 400, 1, 26.)
    return late, fib, kn


def wood():
    late, fib, kn = grain(11)
    tone = .55 + .11 * noise(12, 2.4, 0, 8, 1, 4) - .30 * late + .055 * fib
    col = ramp(tone, (0, '6d4a2d'), (.25, '9a6d45'), (.5, 'c2925f'), (.72, 'dcb17e'), (1, 'f1d7a8'))
    col = mix(col, '4a2911', kn * .85) * dabs(14, .035)
    h = .55 - .22 * late + .06 * fib - .2 * kn - .35 * S(1.6, 3.2, noise(15, 1.4, 6, 300, 1, 30))
    return finish(col, h, .30 - .1 * late, .7)


def walnut():
    late, fib, kn = grain(21, 9, .8, 4, 5)
    fig = noise(22, 2, 3, 30, 5, 1)                                    # chatoyance across the grain
    tone = .5 + .10 * noise(23, 2.4, 0, 8, 1, 4) - .28 * late + .05 * fib + .045 * fig
    col = ramp(tone, (0, '38231a'), (.3, '5b3a28'), (.55, '81563b'), (.8, 'a67850'), (1, 'caa173'))
    col = mix(col, '1f0f08', kn * .8) * dabs(24, .04)
    h = .55 - .2 * late + .05 * fib - .2 * kn - .3 * S(1.7, 3.2, noise(25, 1.4, 6, 300, 1, 30))
    return finish(col, h, .38 - .1 * late, .6)


def bark():
    w = .012 * noise(31, 2.4, 1, 10, 1, 2)
    f1, f2, k, _ = cells(32, 15, .95, 1, 4.6)
    f1, f2 = warp(f1, w, w * .4), warp(f2, w, w * .4)
    g1, g2, _, _ = cells(39, 34, .95, 1, 3.); minor = S(.02, .4, warp(g2 - g1, w, w * .3))
    ridge = S(.02, .5, f2 - f1)
    fine = noise(33, 1.5, 6, 260, 1, 9)
    h = .12 + .55 * ridge + .16 * minor * ridge + .07 * fine + .06 * noise(34, 2, 2, 20, 1, 3)
    tone = .16 + .42 * ridge + .14 * minor + .07 * fine + .06 * noise(35, 2.2, 0, 10)
    col = ramp(tone, (0, '2c1c16'), (.3, '553b2d'), (.55, '7f5f49'), (.78, 'a58667'), (1, 'cdb48f'))
    col = mix(col, 'b3b98f', S(1.2, 2.4, noise(36, 1.9, 3, 60)) * ridge * .4)
    col = mix(col, '6f8a45', S(1.3, 2.4, noise(37, 2, 2, 30)) * (1 - ridge) * .7)
    return finish(col * dabs(38, .05), h, .08, 1.5)


def plaster():
    big, mid = noise(41, 2.6, 0, 9), noise(42, 2, 4, 40)
    sw = 6 * noise(47, 2.8, 0, 6); trow = noise(43, 1.9, 4, 90, 3, 1) * np.cos(sw) * .6 + noise(44, 1.9, 4, 90, 1, 3) * np.sin(sw) * .6 + noise(48, 2, 4, 60) * .4
    sand = noise(49, .7, 60, 420); pit = S(1.9, 3.0, noise(50, 1.2, 40, 220))                 # grit and pinholes, so that it stays crisp up close
    tone = .60 + .06 * big + .03 * mid + .012 * trow + .020 * sand - .06 * pit
    col = ramp(tone, (0, 'c3997f'), (.35, 'dfbfa2'), (.6, 'f1dcc2'), (.85, 'faeedb'), (1, 'fff8ec'))
    f1, f2, k, _ = cells(45, 5, .95)
    crack = (1 - S(.0, .018, warp(f2 - f1, .02 * mid, .02 * big))) * S(.5, 1.5, noise(46, 2.2, 1, 8))
    col = mix(col, 'a77f66', crack * .55)
    return finish(col, .5 + .045 * trow + .04 * mid + .006 * sand - .03 * pit - .25 * crack, .12, .7, 1)


def paint():
    """Old limewash paint over boards, nearly white, to be tinted."""
    late, fib, kn = grain(51, 6, .5, 3)
    brush = noise(52, 1.4, 6, 260, 1, 18)
    col = ramp(.62 + .05 * brush + .05 * noise(53, 2.4, 0, 8) - .06 * late, (0, 'a59c93'), (.4, 'ddd6cc'), (.7, 'f6f1e8'), (1, 'ffffff'))
    chip = S(2.35, 2.6, noise(54, 1.9, 3, 60, 1, 2.4) + .2 * fib)
    rim = np.clip(blur(chip, 2.2) * 1.5, 0, 1) - chip
    col = mix(col, '8f6a45', chip * .9); col = mix(col, 'ffffff', np.clip(rim, 0, 1) * .5)
    return finish(col, .6 + .05 * brush - .10 * late - .28 * chip, .34 - .2 * chip, .6)


def weave(n, seed, slub=.25):
    u = X * n + .06 * noise(seed, 2, 3, 40); v = Y * n + .06 * noise(seed + 1, 2, 3, 40)
    over = (np.floor(u) + np.floor(v)) % 2
    a, b = np.abs(np.sin(np.pi * u)), np.abs(np.sin(np.pi * v))
    h = np.where(over > 0, a ** .6 * (.55 + .45 * b), b ** .6 * (.55 + .45 * a))
    return h * (1 + slub * .25 * np.where(over > 0, noise(seed + 2, 1.6, 4, 200, 1, 30), noise(seed + 3, 1.6, 4, 200, 30, 1)))


def linen():
    h = weave(56, 61)
    col = ramp(.35 + .45 * h + .05 * noise(64, 2.2, 0, 12), (0, 'b9ab98'), (.5, 'e6dccb'), (1, 'fffaf0'))
    return finish(col, .3 + .5 * h, .05, .5, 0)


def tile_mask(draw, size=N, ss=2):
    """Draws vector shapes that wrap round the edges. draw(d, ox, oy, s) paints one copy."""
    im = Image.new('L', (size * ss, size * ss), 0); d = ImageDraw.Draw(im)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1): draw(d, ox * size * ss, oy * size * ss, size * ss)
    return np.asarray(im.resize((size, size), Image.LANCZOS), float) / 255


def blossom(d, x, y, r, rot, n=5, fill=255, w=.62):
    for k in range(n):
        a = rot + 2 * np.pi * k / n
        px, py = x + np.cos(a) * r * .58, y + np.sin(a) * r * .58
        pts = [(px + np.cos(t) * r * .5 * np.cos(a) - np.sin(t) * r * .5 * w * np.sin(a),
                py + np.cos(t) * r * .5 * np.sin(a) + np.sin(t) * r * .5 * w * np.cos(a)) for t in np.linspace(0, 6.283, 18)]
        d.polygon(pts, fill=fill)


def leafy(d, x, y, l, a, w=.36, fill=255):
    t = np.linspace(0, 1, 12); s = np.sin(np.pi * t ** .8) * w * l * .5
    c, q = np.cos(a), np.sin(a)
    up = [(x + c * l * u - q * v, y + q * l * u + c * v) for u, v in zip(t, s)]
    dn = [(x + c * l * u + q * v, y + q * l * u - c * v) for u, v in zip(t[::-1], s[::-1])]
    d.polygon(up + dn, fill=fill)


def star(d, x, y, r, rot=0., n=5, k=.42, fill=255):
    d.polygon([(x + np.cos(rot + np.pi * i / n - np.pi / 2) * r * (1 if i % 2 == 0 else k), y + np.sin(rot + np.pi * i / n - np.pi / 2) * r * (1 if i % 2 == 0 else k)) for i in range(2 * n)], fill=fill)


def moon(d, x, y, r, rot=0., fill=255, phase=.55):
    t = np.linspace(-np.pi / 2, np.pi / 2, 24)
    out = np.stack([np.cos(t) * r, np.sin(t) * r], 1); inn = np.stack([np.cos(t) * r * phase, np.sin(t) * r], 1)[::-1]
    p = np.concatenate([out, inn]); c, s = np.cos(rot), np.sin(rot)
    d.polygon([(x + a * c - b * s, y + a * s + b * c) for a, b in p], fill=fill)


def quilt():
    """Eight by eight patches of flowered, checked, spotted and starred cotton, hand sewn."""
    G = 8; r = np.random.default_rng(71)
    pal = ['e9b7b4', 'f3e3cc', 'b9cba7', 'd98f94', '9db9c4', 'f0cf95', 'cdb7d6', 'fbf3e4', '7f9f86', 'e8a58a']
    ids = np.zeros((G, G), int)
    for j in range(G):
        for i in range(G):
            ids[j, i] = r.choice([k for k in range(10) if k not in (ids[j, i - 1], ids[j - 1, i], ids[j - 1, i - 1])])
    gu, gv = X * G + .035 * noise(72, 2.4, 1, 10), Y * G + .035 * noise(73, 2.4, 1, 10)
    iu, iv = np.floor(gu).astype(int) % G, np.floor(gv).astype(int) % G
    base = np.stack([C(c) for c in pal])[ids[iv, iu]]
    im = Image.new('RGB', (N * 2, N * 2)); acc = Image.new('L', (N * 2, N * 2), 0); d = ImageDraw.Draw(acc)
    s = N * 2 / G
    for j in range(G):
        for i in range(G):
            kind = r.integers(0, 6); x0, y0 = i * s, j * s
            if kind == 0:
                for a in range(4):
                    for b in range(4): blossom(d, x0 + (a + .5 + .5 * (b % 2)) * s / 4 % s, y0 + (b + .5) * s / 4, s * .075, a + b * 1.7)
            elif kind == 1:
                for a in range(6):
                    for b in range(6): d.ellipse([x0 + (a + .35) * s / 6, y0 + (b + .35) * s / 6, x0 + (a + .65) * s / 6, y0 + (b + .65) * s / 6], fill=255)
            elif kind == 2:
                for a in range(6): d.rectangle([x0 + a * s / 6, y0, x0 + (a + .45) * s / 6, y0 + s], fill=130)
                for b in range(6):
                    d.rectangle([x0, y0 + b * s / 6, x0 + s, y0 + (b + .22) * s / 6], fill=170)
            elif kind == 3: star(d, x0 + s / 2, y0 + s / 2, s * .36, .1); star(d, x0 + s / 2, y0 + s / 2, s * .16, .1, fill=0)
            elif kind == 4:
                blossom(d, x0 + s / 2, y0 + s / 2, s * .3, .4, 6); d.ellipse([x0 + s * .43, y0 + s * .43, x0 + s * .57, y0 + s * .57], fill=0)
                for q in range(4): leafy(d, x0 + s / 2 + np.cos(q * 1.571 + .8) * s * .3, y0 + s / 2 + np.sin(q * 1.571 + .8) * s * .3, s * .2, q * 1.571 + .8)
            else:
                for a in range(5): d.line([(x0 + a * s / 4, y0), (x0, y0 + a * s / 4)], fill=150, width=5); d.line([(x0 + s, y0 + a * s / 4), (x0 + a * s / 4, y0 + s)], fill=150, width=5)
    pat = np.asarray(acc.resize((N, N), Image.LANCZOS), float) / 255
    pat = warp(pat, -.035 * noise(72, 2.4, 1, 10) / G * 0, 0 * X)
    ink = np.stack([C(c) for c in ['b5545c', 'c78a5a', '5f8059', 'fbeee0', 'fdf6ea', 'b7683f', '7d6496', 'd4787c', 'f2ead2', 'fdf3e2']])[ids[iv, iu]]
    col = mix(base, ink, pat * .85)
    eu, ev = np.abs((gu + .5) % 1 - .5), np.abs((gv + .5) % 1 - .5); e = np.minimum(eu, ev)
    puff = S(0, .3, e) * (1 - .3 * S(.3, .5, e))
    along = np.where(eu < ev, gv, gu) * 13
    stitch = np.exp(-((e - .085) / .012) ** 2) * (np.sin(along * 2 * np.pi) > -.2)
    col = mix(col, 'fffaf0', stitch * .9) * (.78 + .22 * S(0, .06, e))[..., None]
    th = weave(150, 75, .2)
    crease = noise(76, 1.9, 5, 60)
    return finish(col * (.93 + .1 * th)[..., None], .15 + .55 * puff + .06 * crease + .05 * th - .15 * stitch, .06, .9, 0)


def knit():
    n = 14; u, v = X * n, Y * n * 1.25
    v = np.round(n * 1.25) * Y
    fu = u % 1; side = np.where(fu < .5, 1, -1)
    q = (v + side * (np.abs(fu - .5)) * 1.1) % 1
    a = np.sin(np.pi * np.clip(np.abs(fu - .5) * 2, 0, 1)) ** .55
    h = a * np.sin(np.pi * q) ** .5
    ply = np.sin((q * 2 + fu * side * 3) * 2 * np.pi * 1.5) * .06
    col = ramp(.25 + .6 * h + ply + .04 * noise(81, 1.5, 6, 200), (0, '9c8d80'), (.5, 'e2d8ca'), (1, 'fffaf2'))
    return finish(col, .1 + .8 * h + ply, .04, .9, 0)


def leather():
    f1, f2, k, _ = cells(91, 70, .95)
    crack = S(.02, .3, f2 - f1)
    wear = noise(92, 2.3, 1, 14)
    col = ramp(.5 + .1 * wear + .10 * crack, (0, 'a08a78'), (.5, 'd8c4b0'), (.8, 'f5e6d2'), (1, 'fff6e8'))
    return finish(col, .4 + .25 * crack + .08 * wear, .42 - .08 * wear, .35)


def parchment():
    fib = noise(101, 1.3, 5, 200)
    col = ramp(.6 + .09 * noise(102, 2.4, 0, 12) + .03 * fib, (0, 'b98f58'), (.4, 'dcbd88'), (.7, 'f3e2b9'), (1, 'fff7df'))
    col = mix(col, '9b6f3f', S(1.5, 2.4, noise(103, 2.2, 1, 12)) * .5)
    return finish(col, .5 + .06 * fib, .12, .4)


def page(side):
    """One page of her recipe book in her own hand, 17 by 25 cm."""
    W, H = 1224, 1800; mm = W / 170; im = Image.new('L', (W, H), 0); d = ImageDraw.Draw(im); r = np.random.default_rng(301 + side)
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fonts/LaBelleAurore.ttf'); font = lambda h: ImageFont.truetype(path, int(h * mm))

    def write(x, y, text, h, lean=0.):                                          # word by word, never quite on the line
        for w in text.split(' '):
            t = Image.new('L', (int(font(h).getlength(w) + 6 * mm), int(h * 2.6 * mm)), 0); ImageDraw.Draw(t).text((2 * mm, h * .4 * mm), w, font=font(h * r.uniform(.96, 1.05)), fill=int(r.uniform(205, 255)), stroke_width=1)
            t = t.rotate(r.normal(0, .9) + lean, Image.BICUBIC); im.paste(255, (int((x - 2) * mm), int((y - h * .4 + r.normal(0, .35)) * mm)), t); x += font(h).getlength(w) / mm + h * .34

    def line(p, w=.55): d.line([(x * mm, y * mm) for x, y in spline(p)], fill=235, width=max(2, int(w * mm)), joint='curve')

    def spline(p, n=14):
        p = np.asarray(p, float); q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); o = []
        for i in range(1, len(q) - 2):
            for t in np.linspace(0, 1, n, endpoint=False): a, b, c, e = q[i - 1:i + 3]; o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3))
        return np.array(o + [p[-1]])
    if side == 0:
        write(50, 15, 'For every brew', 13); line([(48, 33), (78, 35), (112, 33), (142, 35.5)], .5)   # clear of the clip that holds the page
        for i, t in enumerate(('Pick the leaves before the dew is', 'gone, and always say thank you.', 'Grind them slow, round and round,', 'until the whole room smells green.', 'Drop them in as the light comes in.', 'Keep the fire gold. If it spits, you', 'have been impatient, so breathe.', 'Pour to the line, then wax, ribbon', 'and a kind word.')): write(17 + r.uniform(-.8, .8), 43 + i * 17, t, 9.6)
        for x, s in ((112, 1.), (130, .72), (98, .6)):                          # toadstools along the foot
            y = 234; line([(x - 2 * s, y), (x - 2.6 * s, y - 9 * s), (x - 2 * s, y - 17 * s)]); line([(x + 2.6 * s, y), (x + 2.2 * s, y - 9 * s), (x + 2 * s, y - 17 * s)]); line([(x - 12 * s, y - 16 * s), (x - 9 * s, y - 25 * s), (x, y - 30 * s), (x + 9 * s, y - 25 * s), (x + 12 * s, y - 16 * s), (x, y - 18.5 * s), (x - 12 * s, y - 16 * s)], .7)
            for a, b in ((-4, -23), (3, -25), (6, -20), (-1, -20.5)): d.ellipse([((x + a * s) - 1.1 * s) * mm, ((y + b * s) - 1.0 * s) * mm, ((x + a * s) + 1.1 * s) * mm, ((y + b * s) + 1.0 * s) * mm], outline=235, width=3)
        line([(84, 236), (100, 234.5), (120, 236), (142, 234)], .4)
    else:
        write(30, 14, 'Threeleaf', 14); line([(28, 34), (60, 32), (98, 34.5)], .5)
        for i, t in enumerate(('Grows by the stream, in the soft', 'dark earth under the old willow.')): write(18, 43 + i * 17, t, 9.6)
        for i, t in enumerate(('silver under-', 'neath, and it', 'closes up when', 'it is sleepy')): write(97 + r.uniform(-.6, .6), 80 + i * 16, t, 9.0)
        for i, t in enumerate(('Good for scrapes, sore feet and', 'sad mornings. Dry it upside down', 'by the window for three nights.')): write(18 + r.uniform(-.8, .8), 154 + i * 17, t, 9.6)
        write(70, 210, 'not for cats!', 8.5, 5); line([(66, 224), (90, 221.5), (122, 219)], .5)
        for x, y, s in ((36, 214, 5), (48, 226, 3.4), (142, 24, 4.6), (130, 30, 3)):
            for a in np.arange(4) * np.pi / 4: line([(x - np.cos(a) * s, y - np.sin(a) * s), (x, y), (x + np.cos(a) * s, y + np.sin(a) * s)], .4)
    ink = np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255; ink = ink * np.clip(.80 + .12 * noise(311 + side, 1.8, 3, 90), 0, 1)       # drier here, wetter there
    fib = noise(312 + side, 1.2, 10, 300); old = noise(313 + side, 2.6, 0, 8); edge = np.minimum(np.minimum(X, 1 - X) * 1.0, np.minimum(Y, 1 - Y) * 1.4)
    col = ramp(.66 + .06 * old + .02 * fib, (0, 'cfa974'), (.4, 'e6cc9c'), (.7, 'f6e8c6'), (1, 'fff8e4')); col = mix(col, 'c79a62', np.exp(-edge / .030) * .45)
    gutter = X if side else 1 - X; col = col * (1 - .22 * np.exp(-gutter / .05))[..., None]
    return finish(mix(col, '3a2620', ink), .5 + .008 * fib + .03 * old, .10, .5, 0)


def leftpage(): return page(0)


def rightpage(): return page(1)


def stone():
    big, mid, fin = noise(111, 2.4, 0, 9), noise(112, 1.9, 4, 50), noise(113, 1.1, 20, 400)
    tone = .5 + .11 * big + .07 * mid + .035 * fin
    col = ramp(tone, (0, '4f4a4c'), (.3, '7d7672'), (.55, 'a69c90'), (.8, 'cabfae'), (1, 'e9e0cf'))
    vein = np.exp(-(warp(noise(114, 2.4, 1, 10), .03 * mid, 0 * X) / .035) ** 2)
    col = mix(col, 'ded6c8', vein * .35)
    col = mix(col, '7f9458', S(1.1, 2.2, noise(115, 2, 2, 40)) * .5)
    pit = S(1.6, 2.6, noise(116, 1.3, 10, 160))
    return finish(col, .5 + .12 * big + .13 * mid + .04 * fin - .3 * pit, .14, 1.1)


def metal():
    r = np.random.default_rng(121); at = np.stack(np.meshgrid(np.arange(13), np.arange(13)), -1).reshape(-1, 2) + .5 + r.uniform(-.34, .34, (169, 2)); at[:, 0] += .5 * (at[:, 1].astype(int) % 2)
    dent = np.zeros((N, N), np.float32); np.add.at(dent, tuple((at[:, ::-1] / 13 * N).astype(int).T % N), 1); dent = blur(dent, N * .026); dent = np.clip(dent / np.percentile(dent, 97), 0, 1.15)      # round hammer marks that melt into each other
    pat = noise(122, 2.2, 1, 20)
    col = ramp(.62 - .12 * dent + .06 * pat + .02 * noise(123, 1, 30, 400), (0, '6f6a66'), (.4, 'b8b2ac'), (.7, 'ece7e0'), (1, 'ffffff'))
    col = mix(col, '7a6a58', S(.9, 2.2, noise(124, 1.8, 2, 50)) * (1 - dent) * .7)
    return finish(col, .7 - .22 * dent + .015 * pat, .85 - .25 * S(.6, 2, noise(125, 1.8, 2, 50)), .8, 1)


def leaf():
    """A leaf seen flat: stalk at v = 1, tip at v = 0, midrib up the middle."""
    x = (X - .5) * 2; y = 1 - Y
    rib = np.exp(-(x / (.035 * (1.2 - .8 * y))) ** 2)
    k = (y * 9 - np.abs(x) * 3.4)
    vein = np.exp(-(((k + .5) % 1 - .5) / .10) ** 2) * (1 - S(.75, 1, np.abs(x)))
    f1, f2, _, _ = cells(131, 40, .9); net = 1 - S(.0, .12, f2 - f1)
    puff = np.abs(np.sin(np.pi * k)) ** .7
    tone = .46 + .16 * puff - .1 * np.abs(x) + .10 * y + .05 * noise(132, 2.2, 1, 20)
    col = ramp(tone, (0, '2e4a22'), (.35, '55793a'), (.6, '86a856'), (.85, 'bcd07f'), (1, 'e2ecab'))
    col = mix(col, 'dbe8a6', np.clip(rib + .5 * vein, 0, 1) * .75); col = mix(col, '3f5f2e', net * .18)
    col = mix(col, 'c98f52', S(.8, 1.05, np.abs(x) + .1 * noise(133, 2, 2, 30)) * .35)
    return finish(col, .3 + .4 * puff - .3 * rib - .12 * net, .32, .5, 2)


def petal():
    """Nearly white, to be tinted: throat at v = 1, edge at v = 0."""
    x = (X - .5) * 2; y = 1 - Y
    fan = np.abs(np.sin((x / (.25 + .75 * y)) * 13 + .5 * noise(141, 2.2, 1, 8)))
    tone = .52 + .42 * y - .08 * fan * (1 - y) + .03 * noise(142, 2, 2, 30)
    col = ramp(tone, (0, 'd79aa0'), (.4, 'f2c9c9'), (.7, 'fdebe6'), (1, 'ffffff'))
    col = mix(col, 'e8a24a', S(.80, .98, Y) * .8)
    return finish(col, .5 + .16 * fan * (1 - y * .6), .18, .4, 2)


def field(draw):
    """An uncropped drawing (0..1 UVs) as a mask."""
    im = Image.new('L', (N * 2, N * 2), 0); draw(ImageDraw.Draw(im), N * 2)
    return np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255


def wool(col, seed):
    knots = weave(150, seed, .35)
    return finish(col * (.80 + .26 * knots)[..., None] * dabs(seed + 5, .035), .3 + .5 * knots, .03, .5, 0)


def runner():
    """A stair runner: vines, moons and moths on deep teal, bordered in rose. V repeats."""
    x = X * 2 - 1
    col = np.broadcast_to(C('24494c'), (N, N, 3)).copy()
    edge = np.abs(x)
    vine = lambda s: .42 * np.sin(2 * np.pi * (Y + s)) * .55
    v = np.exp(-((x - vine(0)) / .018) ** 2) + np.exp(-((x + vine(0)) / .018) ** 2)
    col = mix(col, '8fae6f', v)
    r = np.random.default_rng(151)

    def leaves(d, s):
        for k in range(40):
            y = (k + .5) / 40; q = 1 if k % 2 else -1
            for sgn in (1, -1):
                xx = sgn * .42 * .55 * np.sin(2 * np.pi * y)
                leafy(d, (xx * .5 + .5) * s, y * s, s * .05, (0 if q > 0 else np.pi) + r.uniform(-.7, .7), .42)
    col = mix(col, 'a9c284', field(leaves))

    def flowers(d, s):
        for y in (0, .25, .5, .75, 1): blossom(d, .5 * s + (0 if y in (0, .5, 1) else 0), y * s, s * (.075 if y in (.25, .75) else .05), .3 + y * 3, 6)
        for y in (.125, .375, .625, .875):
            blossom(d, (.5 + .19) * s, y * s, s * .035, y); blossom(d, (.5 - .19) * s, y * s, s * .035, y)
    col = mix(col, 'eaa5a0', field(flowers))
    col = mix(col, 'f6dc9a', field(lambda d, s: [d.ellipse([.5 * s - s * .017, y * s - s * .017, .5 * s + s * .017, y * s + s * .017], fill=255) for y in (0, .25, .5, .75, 1)]))
    col = mix(col, 'f3e2b4', field(lambda d, s: [star(d, x * s, y * s, .014 * s, y * 9) for x in (.33, .67) for y in (.02, .25, .5, .75, .98)]))
    col = mix(col, 'a8505a', S(.72, .725, edge)); col = mix(col, 'f0d9a8', S(.72, .725, edge) - S(.745, .75, edge))
    zig = np.abs(((Y * 26) % 1) - .5) * 2
    col = mix(col, 'f0c9a0', (np.abs(edge - .85 - .05 * (zig - .5)) < .018) * 1.); col = mix(col, 'f0d9a8', S(.955, .96, edge))
    return wool(col, 152)


def roundrug():
    """A round hearth rug: a night sky with the moon's phases, a ring of wildflowers."""
    x, y = X * 2 - 1, Y * 2 - 1; r = np.hypot(x, y); a = np.arctan2(y, x)
    col = mix('2b3a63', '4a4377', S(0, .55, r) + .1 * noise(161, 2.3, 1, 10))
    g = np.random.default_rng(162)

    def sky(d, s):
        c = s / 2
        for k in range(16): star(d, c, c, .15 * s * (1 if k % 2 else .7), k * np.pi / 8, 1, .001) if False else None
        star(d, c, c, .17 * s, 0, 8, .5); star(d, c, c, .11 * s, .2, 8, .55, 0); d.ellipse([c - .062 * s, c - .062 * s, c + .062 * s, c + .062 * s], fill=255)
        for k in range(8):
            t = k * np.pi / 4; px, py = c + np.cos(t) * .235 * s, c + np.sin(t) * .235 * s; R = .036 * s
            if k in (0,): d.ellipse([px - R, py - R, px + R, py + R], fill=255)
            elif k == 4: d.ellipse([px - R, py - R, px + R, py + R], outline=255, width=6)
            else: moon(d, px, py, R, t + (np.pi if k > 4 else 0), 255, {1: -.45, 2: 0, 3: .5, 5: .5, 6: 0, 7: -.45}[k])
        for _ in range(70):
            q, t = g.uniform(.13, .29), g.uniform(0, 6.283)
            if min(abs((t / (np.pi / 4)) % 1), 1 - abs((t / (np.pi / 4)) % 1)) * q > .035 or abs(q - .235) > .045: star(d, c + np.cos(t) * q * s, c + np.sin(t) * q * s, g.uniform(.004, .009) * s, t, 4, .3)
    col = mix(col, 'f3d793', field(sky))
    ring = S(.63, .64, r); col = mix(col, 'f4e6cb', ring); col = mix(col, 'e0b264', ring - S(.655, .665, r))

    def wreath(d, s, what):
        q = np.random.default_rng(163)
        for k in range(120):
            t = k * 2 * np.pi / 120 + q.uniform(-.02, .02); R = (.405 + q.uniform(-.045, .045)) * s; px, py = s / 2 + np.cos(t) * R, s / 2 + np.sin(t) * R; kk = k % 4
            if what == 'leaf': leafy(d, px, py, s * .045, t + q.uniform(-1.5, 1.5) + 1.57, .4)
            elif kk == what: blossom(d, px, py, s * q.uniform(.014, .026), t * 3, 5)
    col = mix(col, '7c9a66', field(lambda d, s: wreath(d, s, 'leaf')))
    for k, c in enumerate(('d9787f', 'e9b04f', '7c86c4', 'f1b9b5')): col = mix(col, c, field(lambda d, s, k=k: wreath(d, s, k)))
    col = mix(col, 'e0b264', S(.955, .965, r)); col = mix(col, '8f434f', S(.965, .97, r))
    return wool(col, 164)


def moss():
    f1, f2, k, _ = cells(171, 34, .95); tuft = np.clip(1 - f1, 0, 1)
    fin = noise(172, 1.2, 20, 400)
    h = .3 + .4 * tuft + .1 * fin + .1 * noise(173, 2, 2, 20)
    col = ramp(.1 + h * .85 + .05 * noise(174, 2.3, 1, 10), (0, '22341a'), (.35, '47652b'), (.6, '7a9a41'), (.85, 'b3c564'), (1, 'dfe59a'))
    return finish(col, h, .05, 1.2, 1)


def glaze():
    pool = noise(181, 2.4, 1, 14)
    f1, f2, k, _ = cells(182, 16, .9); craze = 1 - S(0, .03, f2 - f1)
    col = ramp(.68 + .06 * pool, (0, 'bdb2a6'), (.5, 'eae2d8'), (.8, 'fbf7ef'), (1, 'ffffff'))
    col = mix(col, 'a89a8a', craze * .14)
    return finish(col, .5 + .03 * pool, .8, .4, 2)


def wicker():
    n = 10; u, v = X * n, Y * n * 2
    over = (np.floor(u) + np.floor(v)) % 2
    a = np.sin(np.pi * (v % 1)) ** .5; b = np.where(over > 0, np.sin(np.pi * (u % 1)) ** .4, .35 * np.abs(np.cos(np.pi * (u % 1))))
    h = a * b; id_ = np.random.default_rng(191).random((n * 2, n + 1))[np.floor(v).astype(int) % (n * 2), 0 * X.astype(int)]
    col = ramp(.12 + .55 * h + .2 * id_ + .04 * noise(192, 1.4, 5, 200, 12, 1), (0, '3f2612'), (.35, '8a5a2c'), (.65, 'c69350'), (1, 'f0cf92'))
    return finish(col, .1 + .8 * h, .22, 1.3, 1)


def wax():
    m = noise(201, 2.3, 1, 16)
    col = ramp(.62 + .08 * m, (0, 'd9b98a'), (.5, 'f5e4c4'), (1, 'fffaf0'))
    return finish(col, .5 + .05 * m, .5, .4, 2)


def spines():
    """Eight book spines in a 4 x 2 grid (white, to be tinted; gilding stays gold)."""
    base = ramp(.6 + .07 * noise(211, 2, 2, 40) + .03 * noise(212, 1.1, 20, 400), (0, '8d8178'), (.5, 'cfc4b8'), (1, 'f7efe6'))
    ribs = np.zeros((N, N)); r = np.random.default_rng(213)

    def draw(d, s):
        for j in range(2):
            for i in range(4):
                x0, y0, w, h = i * s / 4, j * s / 2, s / 4, s / 2; q = i + 4 * j
                for y in ((.07, .10, .90, .93) if q % 2 == 0 else (.05, .16, .18, .82, .84, .95)): d.rectangle([x0, y0 + y * h, x0 + w, y0 + (y + .012) * h], fill=255)
                cx, cy = x0 + w / 2, y0 + h / 2
                [lambda: moon(d, cx, y0 + .3 * h, w * .22, .4), lambda: star(d, cx, y0 + .3 * h, w * .26), lambda: blossom(d, cx, y0 + .32 * h, w * .3, .3, 6),
                 lambda: [leafy(d, cx, y0 + (.72 - k * .1) * h, w * .34, (-.7 if k % 2 else np.pi + .7), .4) for k in range(5)],
                 lambda: [d.ellipse([cx - w * k, y0 + .35 * h - w * k, cx + w * k, y0 + .35 * h + w * k], outline=255, width=8) for k in (.3, .2, .08)],
                 lambda: [star(d, cx, y0 + k * h, w * .12, k) for k in (.28, .5, .72)], lambda: [d.line([(x0 + w * .2, y0 + k * h), (x0 + w * .8, y0 + (k + .08) * h)], fill=255, width=8) for k in (.3, .4, .5, .6)],
                 lambda: (moon(d, cx, cy, w * .3, -.5), star(d, cx + w * .12, cy, w * .1))][q]()
                if q % 2 == 0: [d.rectangle([x0 + w * .25, y0 + k * h, x0 + w * (.75 - .1 * (z % 2)), y0 + (k + .012) * h], fill=255) for z, k in enumerate((.56, .6, .64))]
    g = field(draw)
    wear = S(-.6, .6, noise(214, 1.6, 5, 120)); g = g * (.45 + .55 * wear)
    col = mix(base, 'e2b65a', g)
    yy = (Y * 2) % 1
    for c in (.24, .48, .76): ribs += np.exp(-((yy - c) / .016) ** 2)
    e = np.minimum((X * 4) % 1, 1 - (X * 4) % 1); round_ = np.sqrt(np.clip(1 - (1 - np.clip(e * 2, 0, 1)) ** 2, 0, 1))
    return finish(col * (.62 + .38 * round_)[..., None], .4 + .25 * ribs + .1 * g + .02 * noise(215, 1.2, 20, 400), .25 + .5 * g, .7, 1)


def wallpaper():
    """Hand-blocked paper: climbing roses, bluebells and small moths on warm cream."""
    col = ramp(.6 + .06 * noise(221, 2.3, 0, 12) + .02 * noise(222, 1.2, 10, 200), (0, 'e2cdb4'), (.5, 'f5e6d2'), (1, 'fff6e6'))
    paths = [lambda t: (.25 + .11 * np.sin(2 * np.pi * t), t), lambda t: (.75 + .11 * np.sin(2 * np.pi * t + 2.4), t)]
    stem = np.minimum(np.abs(X - .25 - .11 * np.sin(2 * np.pi * Y)), np.abs(X - .75 - .11 * np.sin(2 * np.pi * Y + 2.4)))
    col = mix(col, '88a07a', np.exp(-(stem / .0045) ** 2))

    def each(kind):
        r = np.random.default_rng(223)

        def draw(d, ox, oy, s):
            q = np.random.default_rng(224)
            for pi, p in enumerate(paths):
                for k in range(16):
                    t = (k + .5) / 16; x, y = p(t); side = 1 if (k + pi) % 2 else -1; L = q.uniform(.05, .075); an = (0 if side > 0 else np.pi) + q.uniform(-.6, .6)
                    if kind == 'leaf':
                        leafy(d, ox + x * s, oy + y * s, L * s, an, .5); leafy(d, ox + x * s, oy + (y + .015) * s, L * .7 * s, an + .7, .5)
                    ex, ey = x + np.cos(an) * L * 1.25, y + np.sin(an) * L * 1.25
                    if k % 4 == 1 and kind in ('rose', 'heart'):
                        R = .034; blossom(d, ox + ex * s, oy + ey * s, (R if kind == 'rose' else R * .55) * s, k, 5, 255, .9)
                    if k % 4 == 3 and kind == 'bell':
                        for z in range(3): leafy(d, ox + (ex + z * .012 * side) * s, oy + (ey + z * .016) * s, .026 * s, 1.57 + side * .2, .75)
                    if k % 8 == 6 and kind == 'moth':
                        for sg in (1, -1): leafy(d, ox + ex * s, oy + (ey) * s, .03 * s, -1.57 + sg * .8, .8); leafy(d, ox + ex * s, oy + ey * s, .02 * s, 1.57 - sg * .7, .8)
        return tile_mask(draw)
    for kind, c in (('leaf', '9db38a'), ('rose', 'e4a49f'), ('heart', 'c8696f'), ('bell', '8b9bc9'), ('moth', 'd9b069')): col = mix(col, c, each(kind) * (.86 + .1 * noise(225, 2, 3, 60)))
    return finish(col, .5 + .03 * noise(226, 1.4, 8, 200), .08, .4, 2)


def damask():
    def draw(d, ox, oy, s):
        for cx, cy in ((.25, .25), (.75, .75), (.75, .25), (.25, .75)):
            f = 1 if (cx + cy) == .5 or (cx + cy) == 1.5 else .72
            for k in range(6): leafy(d, ox + cx * s, oy + cy * s, .17 * f * s, k * np.pi / 3 - np.pi / 2, .42)
            blossom(d, ox + cx * s, oy + cy * s, .06 * f * s, .5, 6, 0)
            for sg in (1, -1):
                for q in (1, -1): leafy(d, ox + (cx + sg * .02) * s, oy + (cy + q * .17 * f) * s, .1 * f * s, (0 if sg > 0 else np.pi) + q * sg * .8, .4)
    p = tile_mask(draw); th = weave(110, 231, .3)
    col = mix(ramp(.55 + .05 * noise(232, 2.2, 1, 12), (0, 'b9ab9b'), (1, 'f6ecdf')), 'fffaf0', p * .8)
    col = mix(col, 'c9b08c', np.clip(blur(p, 3) - p, 0, 1) * .8)
    return finish(col * (.9 + .12 * th)[..., None], .3 + .3 * p + .2 * th, .12 + .2 * p, .5, 0)


def slice_():
    """The sawn end of a log (0..1 over the disc): rings, rays, checks, a rim of bark."""
    x, y = X * 2 - 1, Y * 2 - 1; w = noise(241, 2.6, 0, 8)
    a = np.arctan2(y, x); r = np.hypot(x + .06, y - .04) * (1 + .03 * np.sin(3 * a + 1) + .02 * w)
    s = (r * 17 + .3 * np.sin(5 * a)) % 1; late = S(.45, .95, s) * (1 - S(.95, 1, s))
    ray = np.abs(np.sin(a * 60 + w)) ** 10
    col = ramp(.72 - .33 * late - .2 * S(.0, .5, .5 - r) + .05 * ray + .04 * noise(242, 1.5, 6, 200), (0, '5f3a1d'), (.35, '9b683a'), (.65, 'd3a267'), (1, 'f3d8a4'))
    ck = np.zeros((N, N))
    for t, l in ((.4, .75), (2.3, .55), (4.4, .9), (5.6, .4)):
        da = np.abs((a - t - .06 * np.sin(r * 9) + np.pi) % (2 * np.pi) - np.pi); ck = np.maximum(ck, (1 - S(.006, .03, da * r + .004)) * (r < l) * (r > .05))
    col = mix(col, '3a2212', ck * .9); rim = S(.9, .93, r); col = mix(col, '4a3224', rim)
    return finish(col, .6 - .15 * late - .5 * ck + .1 * rim, .2, .7)


def fleece():
    f1, f2, k, p = cells(251, 20, .95); c = p - np.stack([X, Y], -1); a = np.arctan2(c[..., 1], c[..., 0])
    curl = np.sin(a * 2 + f1 * 14 + k * 2.1)
    h = np.clip(1 - f1 * .9, 0, 1) * .6 + .16 * curl + .05 * noise(252, 1.2, 20, 400)
    col = ramp(.35 + .6 * h, (0, 'b7a58f'), (.45, 'e8dcc8'), (1, 'fffdf6'))
    return finish(col, h, .03, 1., 1)


def tiles():
    """Encaustic floor tiles, four by four: moons, stars, mushrooms, sprigs, worn by feet."""
    G = 4; s = N * 2 / G; im = Image.new('L', (N * 2, N * 2), 0); d = ImageDraw.Draw(im); r = np.random.default_rng(261)
    for j in range(G):
        for i in range(G):
            cx, cy = (i + .5) * s, (j + .5) * s; k = (i + 2 * j) % 4
            d.ellipse([cx - .42 * s, cy - .42 * s, cx + .42 * s, cy + .42 * s], outline=255, width=9)
            for q in range(4): leafy(d, cx + (.47 if q in (0, 3) else -.47) * s, cy + (.47 if q < 2 else -.47) * s, .16 * s, [np.pi * 1.25, np.pi * 1.75, np.pi * .25, np.pi * .75][q], .5)
            if k == 0: moon(d, cx - .06 * s, cy, .27 * s, 0); star(d, cx + .02 * s, cy, .1 * s)
            elif k == 1: star(d, cx, cy, .33 * s, 0, 8, .5); star(d, cx, cy, .16 * s, .2, 8, .5, 0)
            elif k == 2:
                d.pieslice([cx - .27 * s, cy - .3 * s, cx + .27 * s, cy + .16 * s], 180, 360, fill=255); d.polygon([(cx - .06 * s, cy - .08 * s), (cx + .06 * s, cy - .08 * s), (cx + .1 * s, cy + .27 * s), (cx - .1 * s, cy + .27 * s)], fill=255)
                [d.ellipse([cx + a * s - 14, cy + b * s - 14, cx + a * s + 14, cy + b * s + 14], fill=0) for a, b in ((-.12, -.16), (.03, -.21), (.15, -.14))]
            else:
                d.line([(cx, cy + .3 * s), (cx, cy - .2 * s)], fill=255, width=8); [leafy(d, cx, cy + (.22 - z * .1) * s, .2 * s, (-.6 if z % 2 else np.pi + .6), .42) for z in range(5)]; leafy(d, cx, cy - .1 * s, .22 * s, -np.pi / 2, .42)
    p = np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255
    gu, gv = X * G + .012 * noise(262, 2, 2, 20), Y * G + .012 * noise(263, 2, 2, 20); iu, iv = np.floor(gu).astype(int) % G, np.floor(gv).astype(int) % G
    base = np.stack([C(c) for c in ('b0604a', '3e6266', 'b0604a', '46587a')])[(iu + 2 * iv) % 4] * (.86 + .28 * r.random((G, G))[iv, iu])[..., None]
    wear = S(-.8, 1.6, noise(264, 1.8, 2, 60))
    col = mix(base, 'f2dfba', p * (.6 + .35 * wear)) * dabs(265, .06)
    e = np.minimum(np.abs((gu + .5) % 1 - .5), np.abs((gv + .5) % 1 - .5)); gr = 1 - S(.012, .03, e)
    chip = S(1.5, 2, noise(266, 1.7, 4, 80)) * (e < .12)
    col = mix(col, '8a7a68', np.clip(gr + chip * .7, 0, 1))
    return finish(col, .3 + .4 * S(.012, .05, e) - .15 * chip + .03 * noise(267, 1.6, 6, 200), .5 * (1 - gr) * wear + .1, .9)


def embroidery():
    th = weave(90, 271)
    col = ramp(.4 + .4 * th, (0, 'c9bba6'), (.5, 'efe5d4'), (1, 'fffaf0'))

    def draw(kind):
        def f(d, ox, oy, s):
            for i, (cx, cy) in enumerate(((.25, .25), (.75, .75), (.75, .25), (.25, .75))):
                if kind == 'leaf': [leafy(d, ox + cx * s, oy + cy * s, .15 * s, k * np.pi / 4 + i, .3) for k in range(8 if i < 2 else 4)]
                elif kind == 'a' and i < 2: blossom(d, ox + cx * s, oy + cy * s, .085 * s, .2, 6)
                elif kind == 'b' and i >= 2: blossom(d, ox + cx * s, oy + cy * s, .06 * s, .2, 5)
                elif kind == 'c': d.ellipse([ox + (cx - .018) * s, oy + (cy - .018) * s, ox + (cx + .018) * s, oy + (cy + .018) * s], fill=255)
        return tile_mask(f)
    H = .3 + .3 * th
    for kind, c in (('leaf', '7f9b6c'), ('a', 'd98084'), ('b', '8b96cc'), ('c', 'eabf62')):
        m = draw(kind); floss = .8 + .2 * np.sin((X + Y) * 2 * np.pi * 90); col = mix(col, C(c) * floss[..., None], m); H = H + m * (.15 + .1 * floss)
    return finish(col, H, .08, .6, 0)


def starcloth():
    th = weave(120, 281)
    col = mix(ramp(.5 + .1 * noise(282, 2.3, 1, 10), (0, '1d2348'), (.5, '2f3769'), (1, '4c4a86')), '20264f', (1 - th) * .4)

    def draw(d, ox, oy, s):
        q = np.random.default_rng(283)
        for k in range(46): x, y = (k * .618) % 1, (k + .5) / 46; star(d, ox + x * s, oy + y * s, q.uniform(.008, .026) * s, q.uniform(0, 1), [4, 5, 8][k % 3], .4)
        for x, y, a in ((.2, .2, .4), (.7, .55, -.6), (.35, .8, 1.)): moon(d, ox + x * s, oy + y * s, .055 * s, a)
    p = tile_mask(draw); g = .8 + .2 * np.sin((X - Y) * 2 * np.pi * 110)
    col = mix(col, C('f0cd7c') * g[..., None], p)
    return finish(col, .3 + .25 * th + .25 * p, .1 + .55 * p, .5, 0)


def strokes(seed, n, l, w, ang, spread=.25):
    """Short cuts of a tool, tiling: how deep each point lies in one, 0..1. l, w in tiles."""
    r = np.random.default_rng(seed); im = Image.new('L', (N, N)); d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = r.random(2) * N; a = ang + r.normal() * spread; q = l * N * r.uniform(.4, 1.5) / 2; c, z = np.cos(a) * q, np.sin(a) * q; k = max(1, int(w * N * r.uniform(.6, 1.5))); v = int(r.uniform(90, 255))
        for i in (-N, 0, N):
            for j in (-N, 0, N):
                if -q - 9 < x + i < N + q + 9 and -q - 9 < y + j < N + q + 9: d.line([(x + i - c, y + j - z), (x + i + c, y + j + z)], fill=v, width=k)
    return blur(np.asarray(im, float) / 255, 1.1)


def cutstone():
    """Building stone dressed with a chisel: broad flat planes, tool marks in patches, chips with sharp rims, a few cracks."""
    big = noise(301, 2.6, 0, 6); w1, w2 = .035 * noise(302, 2.2, 2, 14), .035 * noise(303, 2.2, 2, 14)
    f1, f2, k, _ = cells(304, 5, .95); r = np.random.default_rng(305); tilt = r.normal(size=(k.max() + 1, 3))
    k = nd.map_coordinates(k, np.stack([(Y + w2) * N, (X + w1) * N]), order=0, mode='grid-wrap'); f1, f2 = warp(f1, w1, w2), warp(f2, w1, w2); rim = 1 - S(.0, .10, f2 - f1)
    plane = blur(tilt[k, 0], 5)                                                 # every hewn face a tone and a height of its own
    chis = strokes(306, 520, .055, .0045, .9, .16) * S(-.1, .7, noise(307, 2.2, 1, 7)) + strokes(308, 260, .045, .004, -.5, .2) * S(.1, .8, noise(309, 2.2, 1, 7))
    c1, c2, ck, cp = cells(310, 9, .95); on = np.random.default_rng(311).random(ck.max() + 1)[ck] > .72; chip = on * S(.33, .29, c1 + .10 * noise(312, 1.7, 6, 70)); bite = chip * (1 - .9 * S(0, .33, c1))
    crack = np.exp(-(warp(noise(313, 2.5, 1, 9), .02 * noise(314, 1.8, 5, 80), 0 * X) / .013) ** 2) * S(.5, 1.1, noise(315, 2.3, 1, 5))
    grit = noise(316, .9, 60, 420); pits = S(2.1, 2.9, noise(317, 1.1, 24, 170))
    tone = .54 + .050 * big + .060 * plane + .05 * chis + .012 * grit - .05 * rim
    col = ramp(tone, (0, '5a5452'), (.3, '877f78'), (.5, 'a89f94'), (.7, 'c3b8a8'), (1, 'e2d8c6'))
    col = mix(col, 'd3cabb', chip * .75 * (1 - bite * .5)); col = mix(col, '6b625c', np.clip(crack * .8 + pits * .55, 0, 1)); col = mix(col, '8c7a63', S(.8, 2., noise(318, 2.1, 1, 14)) * .30)
    h = .55 + .10 * plane + .07 * big - .10 * chis - .28 * chip * (.55 + .45 * bite) - .30 * crack - .14 * pits + .0035 * grit - .07 * rim
    return finish(col, h, .16 + .10 * S(.2, 1.4, noise(319, 2.3, 0, 8)) - .08 * chip, 1.0, 2)


def oldwood():
    """A board that has worked for forty years: quiet grain, dark in the pores, dented, cut and polished by hands."""
    late, fib, kn = grain(331, 5, .45, 2, 9); worn = S(-.3, 1.4, noise(332, 2.4, 0, 7, 1, 2.5))
    tone = .50 + .05 * noise(333, 2.4, 0, 7, 1, 4) - .13 * late + .030 * fib + .06 * worn
    col = ramp(tone, (0, '3b281c'), (.3, '674931'), (.5, '8a6646'), (.7, 'ab855c'), (1, 'd3b083'))
    split = S(2.0, 3.0, noise(334, 1.5, 5, 200, 1, 34)); cuts = strokes(335, 70, .11, .0022, .35, .9); r = np.random.default_rng(336); dent = np.zeros((N, N), np.float32); np.add.at(dent, tuple(r.integers(0, N, (2, 13))), 1); dent = blur(dent, 17); dent = np.clip(dent / dent.max() * 1.4, 0, 1)
    stain = S(.9, 1.7, noise(337, 2.4, 1, 9))
    col = mix(col, '2a1a11', np.clip(kn * .7 + split * .75 + cuts * .40 + dent * .12, 0, 1)); col = mix(col, '4a3425', stain * .45)
    h = .55 - .09 * late + .014 * fib - .15 * kn - .30 * split - .14 * cuts - .22 * dent
    return finish(col, h, .26 + .30 * worn - .12 * late - .1 * stain, .7, 2)


FN = {n: globals()['slice_' if n == 'slice' else n] for n, _ in LAYERS}


def one(n):
    c, r = FN[n]()
    return n, (c * 255 + .5).astype(np.uint8), (r * 255 + .5).astype(np.uint8)


if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__)); out = os.path.join(here, '../../art/lily'); os.makedirs(out, exist_ok=True)
    tmp = os.environ.get('LILY_TMP', '/tmp/lily_tex'); os.makedirs(tmp, exist_ok=True)
    todo = sys.argv[1:] or [n for n, _ in LAYERS]
    with ProcessPoolExecutor(4) as ex:
        for n, c, r in ex.map(one, todo):
            Image.fromarray(c).save(f'{tmp}/{n}.png', compress_level=1); Image.fromarray(r, 'RGBA').save(f'{tmp}/{n}_r.png', compress_level=1)
    rows = -(-len(LAYERS) // COLS)
    a, b = Image.new('RGB', (N * COLS, N * rows)), Image.new('RGBA', (N * COLS, N * rows))
    for i, (n, _) in enumerate(LAYERS):
        p = (i % COLS * N, i // COLS * N); a.paste(Image.open(f'{tmp}/{n}.png'), p); b.paste(Image.open(f'{tmp}/{n}_r.png'), p)
    a.save(f'{out}/surfaces.webp', quality=88, method=4); b.save(f'{out}/surfaces_relief.webp', quality=86, method=4, exact=True)
    mean = {n: (np.asarray(Image.open(f'{tmp}/{n}.png'), float).mean((0, 1)) / 255).round(3).tolist() for n, _ in LAYERS}
    import json; json.dump(mean, open(f'{here}/surface_means.json', 'w'))
    a.resize((1024, 256 * rows)).save(f'{tmp}/sheet.jpg'); b.convert('RGB').resize((1024, 256 * rows)).save(f'{tmp}/sheet_r.jpg')
