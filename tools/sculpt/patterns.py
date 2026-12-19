"""The ten surface patterns clothes and armour wear (finery.gdshader): height in
red, inlay in green, each a seamless 512 px tile. Writes one tall raw RG file."""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
N, Q = 512, 4
blur = lambda a, s: nd.gaussian_filter(a, s, mode='wrap')
yy, xx = np.mgrid[0:N, 0:N] / N
rng = np.random.default_rng(3)


def ink(draw, mirror=True):
    """Draw at 4x on a 3x3 of tiles, so strokes wrap; optionally mirrored about the middle."""
    S = N * Q; im = Image.new("L", (S, S), 0); d = ImageDraw.Draw(im)
    def dot(x, y, r):
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                for xx_ in ((x, 1 - x) if mirror else (x,)):
                    cx, cy, rr = (xx_ + ox) * S, (y + oy) * S, r * S
                    if -rr < cx < S + rr and -rr < cy < S + rr: d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=255)
    def stroke(pts, r0, r1=None, n=160):
        P = np.array(pts, float); t = np.linspace(0, len(P) - 1, n); k = np.minimum(t.astype(int), len(P) - 2); f = (t - k)[:, None]
        g = lambda i: P[np.clip(i, 0, len(P) - 1)]
        a, b, c, e = g(k - 1), g(k), g(k + 1), g(k + 2); C = .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - e) * f ** 2 + (3 * b - a - 3 * c + e) * f ** 3)
        for i, (x, y) in enumerate(C): u = i / (n - 1); dot(x, y, r0 + ((r0 if r1 is None else r1) - r0) * u)
    def curl(x, y, r, a0, turns, w0, w1, s=1):
        n = 220
        for i in range(n): u = i / (n - 1); a = a0 + s * turns * 2 * np.pi * u; q = r * (1 - u) ** .8; dot(x + np.cos(a) * q, y + np.sin(a) * q, w0 + (w1 - w0) * u)
        dot(x, y, w1 * 2.1)
    def leaf(x, y, a, ln, w):
        for i in range(40): u = i / 39; dot(x + np.cos(a + u * .5) * ln * u, y + np.sin(a + u * .5) * ln * u, w * np.sin(np.pi * (u * .92 + .08)) ** .8 + .0015)
    draw(stroke, curl, leaf, dot)
    return np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255


def filigree(stroke, curl, leaf, dot):
    for oy, s in ((0., 1), (.5, 1)):
        stroke([(.5, .02 + oy), (.40, .10 + oy), (.26, .12 + oy), (.17, .22 + oy)], .011, .007)
        curl(.245, .245 + oy, .085, np.pi * .95, 1.6, .0095, .005, -1)
        stroke([(.40, .10 + oy), (.395, .20 + oy), (.44, .28 + oy)], .008, .006); curl(.425, .325 + oy, .045, -np.pi * .5, 1.35, .0075, .0042, 1)
        stroke([(.26, .12 + oy), (.14, .07 + oy), (.06, .10 + oy)], .008, .005); curl(.075, .145 + oy, .045, -np.pi * .6, 1.3, .007, .004, -1)
        for x, y, a, l, w in ((.34, .115, -1.2, .075, .014), (.20, .165, 2.6, .07, .013), (.335, .335, .9, .08, .015), (.30, .345, 2.0, .07, .013), (.44, .20, -.3, .05, .010), (.12, .30, 1.3, .08, .014)): leaf(x, y + oy, a, l, w)
        stroke([(.5, .40 + oy), (.5, .46 + oy)], .010, .013); dot(.5, .385 + oy, .014); leaf(.5, .43 + oy, -2.4, .06, .011)


def damask(stroke, curl, leaf, dot):
    """A lily in every cell of an ogee trellis."""
    for ox, oy in ((0., 0.), (.5, 0.), (.25, .5), (.75, .5)):
        for sg in (1, -1):
            stroke([(ox, oy - .5), (ox + sg * .09, oy - .40), (ox + sg * .215, oy - .22), (ox + sg * .25, oy), (ox + sg * .215, oy + .22), (ox + sg * .09, oy + .40), (ox, oy + .5)], .0045)
            stroke([(ox, oy + .09), (ox + sg * .045, oy + .0), (ox + sg * .105, oy - .085), (ox + sg * .145, oy - .06), (ox + sg * .135, oy - .010), (ox + sg * .108, oy - .022)], .013, .006)
            stroke([(ox, oy + .12), (ox + sg * .035, oy + .18), (ox + sg * .080, oy + .20)], .011, .004)
        for i in range(60): u = i / 59; dot(ox, oy + .20 - .42 * u, .006 + .026 * np.sin(np.pi * np.clip((u - .30) / .70, 0, 1)) ** .9 * (u > .3))
        stroke([(ox - .048, oy + .105), (ox + .048, oy + .105)], .011); dot(ox, oy + .25, .010)


L = []
L.append((np.zeros((N, N)), np.zeros((N, N))))
f = ink(filigree); L.append((np.clip(blur(f, 1.6) * .75 + blur(f, 4) * .4, 0, 1), f))


def shingle(rows, cols, shape, aspect):
    """Overlapping tiles, each row over the one below it. shape(u, w) -> inside?, height."""
    H, M, I = np.zeros((N, N)), np.zeros((N, N)), np.full((N, N), -1.)
    for r in range(-1, rows * 2 + 2):
        off = .5 * (r % 2); u = (xx * cols - off) % 1 - .5; w = yy * rows * 2 / 1. - r       # w 0 at the root, about 2 at the tip
        ins, h, rim = shape(u, w / 2 * aspect); new = ins & (M == 0); H[new] = h[new]; I[new] = rim[new]; M[new] = 1
    return H, np.clip(I, 0, 1)


def scale(u, w):
    tip = np.sqrt(np.maximum((np.abs(u) / .52) ** 2.2 + np.maximum(w - .35, 0) ** 2 / .42, 0)); ins = (tip < 1) & (w > -.02) & (np.abs(u) <= .5)
    return ins, .25 + .75 * np.clip(w, 0, 1) * (1 - tip ** 3 * .5) - .22 * (np.abs(u) < .03), np.clip((tip - .80) / .12, 0, 1)


def vane(u, w):
    tip = (np.abs(u) / .5) ** 2 + np.maximum(w - .45, 0) ** 2 / .55; ins = (tip < 1) & (w > -.02)
    barb = .5 + .5 * np.sin((w * 34 - np.abs(u) * 40)); return ins, .3 + .45 * np.clip(w, 0, 1) + .2 * barb * (np.abs(u) > .04) + .25 * (np.abs(u) < .035), np.clip((tip - .84) / .1, 0, 1) * .8


L.append(shingle(5, 5, scale, 1.))
r2 = lambda cx, cy, r, w, sq=1.: np.clip(1 - np.abs(np.hypot((xx * 4 - cx + 2) % 4 - 2, ((yy * 4 - cy + 2) % 4 - 2) * sq) - r) / w, 0, 1)
m = np.zeros((N, N))
for i in range(4):
    for j in range(8): b = r2(i + .5 * (j % 2), j * .5, .40, .12); m = np.maximum(m, np.sqrt(b) * (.8 + .2 * np.sin((np.arctan2(yy * 4 - j * .5, xx * 4 - i - .5 * (j % 2))) + j)))
L.append((m, np.zeros((N, N))))
f = ink(damask, False); thread = .5 + .5 * np.sin(xx * 2 * np.pi * 96) * np.sin(yy * 2 * np.pi * 96); L.append((blur(f, 1.2) * .8 + thread * .2, f * .9))
a, b = (xx * 3 + yy * 3) % 1, (xx * 3 - yy * 3) % 1; da, db = np.minimum(a, 1 - a), np.minimum(b, 1 - b); e = np.minimum(da, db)
stitch = (e < .022) * (np.sin((np.where(da < db, b, a)) * 2 * np.pi * 7) > -.2); st = np.clip(1 - np.hypot(da, db) / .085, 0, 1)
L.append((np.clip(np.clip(e / .35, 0, 1) ** .5 * .85 + st ** .5 * .5, 0, 1), np.clip(st * 4, 0, 1)))
L.append(shingle(3, 4, vane, 1.))


def tn(fx, fy, seed, oc=4):
    o, t = np.zeros((N, N)), 0
    for k in range(oc):
        r = np.random.default_rng(seed + k); g = r.random((fy * 2 ** k, fx * 2 ** k)); g = nd.zoom(np.pad(g, 2, mode='wrap'), (N / g.shape[0], N / g.shape[1]), order=3, mode='grid-wrap', grid_mode=True)
        py, px = 2 * N // (fy * 2 ** k), 2 * N // (fx * 2 ** k); o += g[py:py + N, px:px + N] * .5 ** k; t += .5 ** k
    o = o / t; return (o - o.min()) / (o.max() - o.min())


w = (xx * 8 + (tn(4, 4, 5) - .5) * 2.4) ; w = np.abs(w % 1 - .5) * 2; bark = np.clip(w * 1.5, 0, 1) ** .6 * (.65 + .35 * tn(16, 4, 9)); L.append((bark, np.zeros((N, N))))
p = rng.random((190, 2)); T = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); from scipy.spatial import cKDTree
dd, _ = cKDTree(T).query(np.stack([yy, xx], -1).reshape(-1, 2), k=2); dm = dd.reshape(N, N, 2); L.append((np.clip(dm[..., 0] / .055, 0, 1) ** 2, np.zeros((N, N))))


def sea(u, w):
    r = np.hypot(u / .5, (w - 0) * 1.0); ins = (r < 1) & (w >= -.02); k = .5 + .5 * np.cos(r * 2 * np.pi * 3.5); return ins, .35 + .55 * k, np.clip((k - .6) * 4, 0, 1) * .8


L.append(shingle(4, 4, sea, 1.2))
out = np.concatenate([np.stack([np.clip(blur(h, .6), 0, 1), np.clip(blur(g, .5), 0, 1)], -1) for h, g in L])
(out * 255).round().astype(np.uint8).tofile(sys.argv[1])
if len(sys.argv) > 2: Image.fromarray((np.concatenate([np.concatenate([np.concatenate([np.stack([h, np.maximum(h, g), h], -1)]) for h, g in L[i:i + 5]], 1) for i in (0, 5)]).clip(0, 1) * 255).astype(np.uint8)).resize((1600, 640)).save(sys.argv[2])
