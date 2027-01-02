"""The name stones of the outpost's west side (Noah, Jan 1: "actual rock texture ... the letters carved out of the
stone ... old, worn, high quality"): each one slab split from a bigger rock, broken round its edge, the words cut into
it with a chisel, a V in section, worn and chipped since.

    python3 tools/reach/name_stones.py [name ...]     writes /tmp/stones/<name>.bin and art/stones/<name>.webp
    godot --headless --path . --script res://tools/reach/pack_name_stones.gd     then --import

The picture (one texel 1.7 mm) lies on the front: RG slope of the stone, B how open it lies (0.5 level, less in a
hollow, more on an edge), A how deep in a letter or a crack. The mesh has the same cuts for real.
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
from skimage import measure
import meshoptimizer as mo

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
W, H, Y0 = 3.6, 2.7, -.35            # metres in the picture, and its foot
PX = 2048; PPM = PX / W; PY = int(round(H * PPM / 4)) * 4
SLOPE = 2.5                          # slopes of up to this fit in the picture

# outline (x, y), the words, and the sign over them, as strokes in metres
STONES = {
    # a low broad slab whose top has split away down one side
    'cairns': dict(seed=11, words=[('THOSE WHO', .25, 1.16), ('NEARLY MADE IT', .225, .79)], room=2.12,
        edge=[(-1.66, -.4), (-1.72, .22), (-1.58, .70), (-1.70, 1.18), (-1.50, 1.66), (-1.14, 1.98), (-.66, 2.12), (-.26, 2.06), (.06, 1.88), (.52, 1.84), (.84, 1.62), (1.20, 1.58), (1.44, 1.34), (1.38, 1.04), (1.60, .70), (1.56, .26), (1.72, -.4)],
        sign=[[(-.92, 1.52), (-.62, 1.84), (-.52, 1.71), (-.36, 1.88), (-.08, 1.52)], [(-.68, 1.52), (-.59, 1.61), (-.49, 1.58), (-.43, 1.67)]]),
    # a tall finger, one shoulder gone
    'kindled': dict(seed=23, chips=0., frill=.45, words=[("KINDLED'S", .24, 1.14), ('ROW', .27, .73)], room=1.56,
        edge=[(-1.06, -.4), (-1.16, .30), (-1.02, .80), (-1.10, 1.32), (-.96, 1.80), (-.72, 2.06), (-.30, 2.24), (.14, 2.20), (.36, 2.00), (.46, 1.66), (.86, 1.58), (1.08, 1.36), (1.00, .92), (1.14, .46), (1.04, -.4)],
        sign=[[(-.24 + a, .08 + b) for a, b in [(0, 1.50), (-.13, 1.58), (-.17, 1.71), (-.07, 1.84), (-.06, 1.94), (.02, 1.86), (.05, 1.99), (.13, 1.83), (.17, 1.69), (.12, 1.57), (0, 1.50)]], [(-.24 + a, .08 + b) for a, b in [(0, 1.56), (-.05, 1.65), (.01, 1.75), (.05, 1.65), (0, 1.56)]]]),
    'crowns': dict(seed=37, gone=.92, words=[('THE', .15, 1.49), ('FIVE CROWNS', .27, 1.13)], room=2.30,
        edge=[(-1.50, -.4), (-1.44, .20), (-1.56, .66), (-1.42, 1.10), (-1.50, 1.44), (-1.12, 1.74), (-.66, 1.70), (-.30, 1.93), (.18, 1.98), (.62, 1.86), (.90, 1.94), (1.28, 1.66), (1.34, 1.30), (1.52, 1.02), (1.42, .46), (1.56, -.4)],
        sign=[[(x - .15 * w, .55 + d), (x - .18 * w, .55 + d + a * .9), (x - .07 * w, .55 + d + a * .5), (x + t, .55 + d + a), (x + .07 * w, .55 + d + a * .55), (x + .17 * w, .55 + d + a * b), (x + .15 * w, .55 + d), (x - .15 * w, .55 + d)] for x, w, a, b, d, t in ((-.94, 1., .27, .85, .0, .0), (-.48, .85, .33, .9, .02, .02), (-.03, 1.12, .25, 1.1, -.01, -.02), (.47, .95, .30, .7, .01, .0), (.92, 1., .28, .9, -.01, .01))]),
}


def grid(shape, at, seed, octaves=4, gain=.5):
    """Smooth noise about -1..1 at points (a list of coordinate arrays, in cells)."""
    out = 0.; a = 1.; k = 1.
    for o in range(octaves):
        r = np.random.default_rng(seed * 100 + o); g = r.random((64,) * len(at)).astype(np.float32) * 2 - 1
        out = out + a * nd.map_coordinates(g, [(c * k + 7.3 * o) for c in at], order=2, mode='grid-wrap'); a *= gain; k *= 2.03
    return out * 1.25


def segments(shape, ppm, lines, origin):
    """Distance in metres to broken lines."""
    im = Image.new('L', shape[::-1], 255); d = ImageDraw.Draw(im)
    for L in lines: d.line([((x - origin[0]) * ppm, (origin[1] - y) * ppm) for x, y in L], fill=0, width=1)
    return nd.distance_transform_edt(np.asarray(im) > 0) / ppm


def letters(s, X, Y):
    """Inside the letters: metres to their edge (0 outside). Each is set by hand, so no two sit alike."""
    r = np.random.default_rng(s['seed']); em = 500; f = ImageFont.truetype(ROOT + '/scenes/ui/fonts/Cinzel-Bold.ttf', em)
    b = f.getbbox('H', anchor='ls'); ch = -b[1]; big = Image.new('L', (PX * 2, PY * 2)); ppm = PPM * 2
    for text, cap, base in s['words']:
        adv = [f.getlength(c) if c != ' ' else em * .36 for c in text]; gap = .085 * em; tot = sum(adv) + gap * (len(text) - 1)
        k = min(cap / ch, s['room'] / tot); at = -tot * k / 2; drift = r.normal() * .004
        for c, a in zip(text, adv):
            if c != ' ':
                g = Image.new('L', (em * 2, em * 2)); ImageDraw.Draw(g).text((em - a / 2, em * 1.4), c, font=f, fill=255, anchor='ls', stroke_width=13)
                q = k * (1 + r.normal() * .022) * ppm; t = r.normal() * .016; co, si = math.cos(t) / q, math.sin(t) / q
                cx = (at + a * k / 2 + W / 2) * ppm; cy = (Y0 + H - base - drift - r.normal() * .005) * ppm; R = int(em * 1.5 * q); x0, y0 = int(cx - R), int(cy - R)
                p = g.transform((2 * R, 2 * R), Image.AFFINE, (co, si, em + co * (x0 - cx) + si * (y0 - cy), -si, co, em * 1.4 - si * (x0 - cx) + co * (y0 - cy)), Image.BICUBIC)
                big.paste(255, (x0, y0), p)
            at += (a + gap) * k
    m = np.asarray(big, np.float32) / 255
    return nd.distance_transform_edt(m > .5).astype(np.float32)[::2, ::2] / ppm


def chisel(shape, r, n, lo, hi, deep):
    """Marks of the tooth chisel that once dressed the field: short slanting grooves, mostly worn away."""
    h = np.zeros(shape, np.float32)
    for _ in range(n):
        x, y = r.random() * shape[1], r.random() * shape[0]; a = .9 + r.normal() * .16 + .5 * math.sin(y / 260.); ln = r.uniform(lo, hi) * PPM; w = r.uniform(.006, .012) * PPM; m = int(ln / 2 + w * 2) + 2
        yy, xx = np.mgrid[-m:m + 1, -m:m + 1]; u = (xx * math.cos(a) + yy * math.sin(a)) / (ln / 2); v = (-xx * math.sin(a) + yy * math.cos(a)) / w
        g = (deep * r.uniform(.4, 1) * np.clip(1 - np.abs(u), 0, 1) ** .5 * np.clip(1 - v * v, 0, 1)).astype(np.float32); iy, ix = int(y) + yy, int(x) + xx; ok = (iy >= 0) & (iy < shape[0]) & (ix >= 0) & (ix < shape[1]); np.maximum.at(h, (iy[ok], ix[ok]), g[ok])
    return h


def crack(shape, r, x, y, a, ln, w):
    """One long split that wanders and forks: its depth."""
    im = Image.new('L', shape[::-1]); d = ImageDraw.Draw(im)
    def run(x, y, a, ln, w):
        a0 = a
        while ln > 0 and w > 1:
            a += r.normal() * .30 + (a0 - a) * .2; s = r.uniform(.02, .07); x2, y2 = x + math.cos(a) * s, y + math.sin(a) * s; d.line([((x + W / 2) * PPM, (Y0 + H - y) * PPM), ((x2 + W / 2) * PPM, (Y0 + H - y2) * PPM)], fill=255, width=int(w)); x, y = x2, y2; ln -= s; w *= .975
            if r.random() < .09: run(x, y, a + r.choice([-1, 1]) * r.uniform(.5, 1.), ln * .4, w * .6)
    run(x, y, a, ln, w * PPM)
    m = np.asarray(im) > 127; return np.minimum(nd.distance_transform_edt(m) / PPM * 2.6, .028) + .010 * nd.gaussian_filter(m.astype(np.float32), .012 * PPM)


def front(s):
    """Height of the front of the stone over its middle plane, and what is in the cuts."""
    r = np.random.default_rng(s['seed']); shape = (PY, PX)
    X, Y = np.meshgrid((np.arange(PX) + .5) / PPM - W / 2, Y0 + H - (np.arange(PY) + .5) / PPM); X = X.astype(np.float32); Y = Y.astype(np.float32); sd = s['seed']
    broad = grid(shape, [Y * .9, X * .9], sd, 3); mid = grid(shape, [Y * 3.1, X * 3.1], sd + 1, 4); fine = grid(shape, [Y * 19, X * 19], sd + 2, 4, .6)
    # split along the bedding: low steps with ragged edges run across the face, where a sheet has come away
    beds = np.zeros(shape, np.float32)
    for k in range(4):
        q = r.uniform(0, 2 * math.pi); off = r.uniform(.75, 1.25); v = X * math.cos(q) * .8 + (Y - .95) * math.sin(q) * 1.25 - off + mid * .10 + broad * .22 + fine * .012
        beds -= r.uniform(.014, .034) * np.clip(v / .022 + .5, 0, 1)
    h = .17 + broad * .022 + mid * .010 + beds
    # the field for the words: dressed once, so nearly level, toothed by the chisel
    fx, fy, fw, fh = 0., 1.02, s['room'] / 2 + .05, .62
    e = np.maximum(np.abs(X - fx) / fw, np.abs(Y - fy) / fh) + mid * .07 + broad * .10
    field = np.clip((1.10 - e) / .16, 0, 1); field = field * field * (3 - 2 * field)
    wear = np.clip(.55 + .6 * grid(shape, [Y * 2.2, X * 2.2], sd + 5, 3), 0, 1)
    h = h * (1 - field) + (.158 + broad * .008 + mid * .0035) * field
    h -= chisel(shape, r, 2600, .05, .13, .0042) * field * wear
    h += fine * .0016 * (1 - .45 * field) + grid(shape, [Y * 70, X * 70], sd + 7, 2, .7) * .0006
    pits = grid(shape, [Y * 34, X * 34], sd + 8, 2); h -= np.clip(pits - .95, 0, 1) * .010 * (1 - .8 * field)
    # the cuts
    edt = letters(s, X, Y); ragged = 1 + .22 * grid(shape, [Y * 24, X * 24], sd + 9, 2)
    tired = np.clip(1.0 + .40 * grid(shape, [Y * 2.9, X * 2.9], sd + 14, 3), .66, 1)          # shallower where the weather comes from
    deep = np.minimum(edt * 1.5 * ragged, .044) * tired
    wd = np.clip(.95 + .75 * grid(shape, [Y * 2.6, X * 2.6], sd + 15, 3), .30, 1.5)      # cut by eye, and worn since
    if 'gone' in s: wd *= 1 - .80 * np.exp(-((X - s['gone']) / .17) ** 2)
    sign = np.maximum(.019 * wd - segments(shape, PPM, s['sign'], (-W / 2, Y0 + H)) + fine * .0016, 0) * 1.35 * (.75 + .25 * wear)
    cut = np.maximum(deep, sign)
    # the rims of the letters have chipped where the stone is brittle
    out = nd.distance_transform_edt(edt <= 0) / PPM; chips = np.clip(grid(shape, [Y * 15, X * 15], sd + 12, 3) - .84, 0, 1) * s.get('chips', 1.)
    cut = np.maximum(cut, np.clip(1 - out / .032, 0, 1) * chips * .05 * (edt <= 0))
    cut = nd.gaussian_filter(cut, .0024 * PPM)                                          # a century of rain
    c = s['seed'] % 3
    split = crack(shape, r, *[(.88, 1.85, -2.05, 1.25, .010), (-.75, 1.80, -1.25, 1.1, .010), (1.05, 1.75, -1.95, 1.0, .010)][c]) * np.clip(out / .05, .35, 1)
    h -= np.maximum(cut, split)
    h = np.where(cut + split > 0, h, h)
    return X, Y, h.astype(np.float32), np.maximum(cut, split * .8)


def stone(name):
    s = STONES[name]; X, Y, h, cut = front(s); sd = s['seed']
    # outline, as metres in from it, at a centimetre
    st = .0105; nx, ny, nz = int(W / st), int(H / st), int(.56 / st); im = Image.new('L', (nx * 4, ny * 4)); ImageDraw.Draw(im).polygon([((x + W / 2) / st * 4, (Y0 + H - y) / st * 4) for x, y in s['edge']], fill=255)
    m = np.asarray(im) > 127; sdf = ((nd.distance_transform_edt(m) - nd.distance_transform_edt(~m))[2::4, 2::4] * st / 4).astype(np.float32)
    xs = (np.arange(nx) + .5) * st - W / 2; ys = Y0 + H - (np.arange(ny) + .5) * st; zs = (np.arange(nz) + .5) * st - .27
    XX, YY = np.meshgrid(xs, ys); F = nd.map_coordinates(h, [(Y0 + H - YY) * PPM - .5, (XX + W / 2) * PPM - .5], order=1, mode='nearest')
    B = .15 + .035 * grid(0, [YY * 1.1, XX * 1.1], sd + 20, 3) + .05 * np.clip(1 - YY, 0, 1.3)
    for k in range(5):
        r = np.random.default_rng(sd * 7 + k); q = r.uniform(0, 6.283); v = XX * math.cos(q) + (YY - .9) * math.sin(q) - r.uniform(.1, .9) + .2 * grid(0, [YY * 2.4, XX * 2.4], sd + 30 + k, 3); B -= r.uniform(.012, .035) * np.clip(v / .03 + .5, 0, 1)
    rag = .055 * grid(0, [YY * 2.3, XX * 2.3], sd + 40, 3) + .020 * s.get('frill', .8) * grid(0, [YY * 9, XX * 9], sd + 41, 3)
    f = np.empty((ny, nx, nz), np.float32); ledge = np.random.default_rng(sd + 50)
    # the edge is broken bed by bed: each sheet of the slab ends somewhere else
    bed = np.cumsum(ledge.uniform(.018, .065, 40)) - .30; far = ledge.uniform(0, .075, 41)
    for k, z in enumerate(zs):
        zz = z + .03 * grid(0, [YY * 1.3, XX * 1.3], sd + 60, 2) + .1 * XX * .25; i = np.searchsorted(bed, zz); lo = np.where(i > 0, bed[np.clip(i - 1, 0, 39)], -1); t = np.clip((zz - lo) / .008, 0, 1); own = far[i] * t + far[np.clip(i - 1, 0, 40)] * (1 - t)
        own = own * (.35 + .9 * np.clip(.5 + grid(0, [YY * 1.7 + 9 * 0, XX * 1.7 + .21 * i], sd + 61, 2), 0, 1))
        d = sdf + rag + .012 * grid(0, [YY * 11, XX * 11, np.full_like(XX, z * 11)], sd + 62, 2) - own
        over = np.maximum(np.abs(z) - .06, 0) ; d = d - over ** 2 * 1.6                    # drawn in toward both faces
        f[:, :, k] = np.minimum(np.minimum(F - z, z + B), d * .8)
    # worn round: the sharpest edges of the body (not the cuts) have gone
    soft = nd.gaussian_filter(f, 1.15); near = np.clip((.045 - np.abs(F[:, :, None] - zs)) / .02, 0, 1) * np.clip((sdf[:, :, None] - .11) / .04, 0, 1); f = soft * (1 - near) + f * near
    lab, n = nd.label(f > 0)
    if n > 1: keep = np.argmax(np.bincount(lab.ravel())[1:]) + 1; f = np.where((f > 0) & (lab != keep), -.01, f)
    f = np.pad(f, 1, constant_values=-.1); v, t, nrm, _ = measure.marching_cubes(f, 0.); v = v - 1
    P = np.stack([(v[:, 1] + .5) * st - W / 2, Y0 + H - (v[:, 0] + .5) * st, (v[:, 2] + .5) * st - .27], 1).astype(np.float32)
    a, b, c = P[t[:, 0]], P[t[:, 1]], P[t[:, 2]]; nn = np.cross(b - a, c - a); vol = (a * np.cross(b, c)).sum() / 6
    if vol < 0: t = t[:, ::-1]; nn = -nn
    N = np.zeros_like(P); [np.add.at(N, t[:, k], nn) for k in range(3)]; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    idx = t.astype(np.uint32).ravel().copy(); out = np.zeros_like(idx); want = 34000 * 3
    k = mo.simplify(out, idx, P, target_index_count=want, target_error=.02); idx = out[:k]
    used = np.unique(idx); back = np.zeros(len(P), np.int64); back[used] = np.arange(len(used)); idx = back[idx].astype(np.int32); P, N = P[used], N[used]
    # how closed in each point lies (the side and the back have no picture)
    g = np.clip((nd.map_coordinates(nd.gaussian_filter((f > 0).astype(np.float32), 5), [(Y0 + H - P[:, 1]) / st + .5, (P[:, 0] + W / 2) / st + .5, (P[:, 2] + .27) / st + .5], order=1) - .5) * 2.2, -1, 1); open_ = (.5 - .5 * g).astype(np.float32)
    uv = np.stack([(P[:, 0] + W / 2) / W, (Y0 + H - P[:, 1]) / H], 1).astype(np.float32)
    os.makedirs('/tmp/stones', exist_ok=True)
    with open(f'/tmp/stones/{name}.bin', 'wb') as o: np.array([len(P), len(idx)], np.int32).tofile(o); P.astype(np.float32).tofile(o); N.astype(np.float32).tofile(o); uv.tofile(o); open_.tofile(o); idx.tofile(o)
    # the picture
    sx = nd.sobel(h, 1) / 8 * PPM; sy = -nd.sobel(h, 0) / 8 * PPM
    hollow = sum(w * np.clip((h - nd.gaussian_filter(h, r * PPM)) / r * 3.2, -1, 1) for w, r in ((.5, .008), (.5, .025)))
    enc = lambda q: np.clip(q / SLOPE * .5 + .5, 0, 1)
    pic = np.stack([enc(sx), enc(sy), np.clip(.5 + .5 * hollow, 0, 1), np.clip(cut / .044, 0, 1)], 2); os.makedirs(ROOT + '/art/stones', exist_ok=True)
    Image.fromarray((pic * 255 + .5).astype(np.uint8), 'RGBA').save(f'{ROOT}/art/stones/{name}.webp', quality=88, method=5, exact=True, alpha_quality=90)
    print(name, len(P), 'points', len(idx) // 3, 'triangles', os.path.getsize(f'{ROOT}/art/stones/{name}.webp') // 1024, 'KB')


if __name__ == '__main__':
    for n in sys.argv[1:] or STONES: stone(n)
