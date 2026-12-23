"""The floor round Lily's fountain: thousands of river pebbles set on edge by hand, a wreath of
water lilies in white, honey and slate between two rings of carved marble. One eighth of the round.

    python3 tools/garden/paving.py [out dir] [quick]
    godot --headless --path . --script res://tools/garden/bake.gd -- <out dir>/paving.bin paving

Its mask sheet is its own: r = openness, g = the stone's colour (see garden_paving.gdshader),
b = how much this pebble differs from its neighbours.
"""
import sys, os, time
import numpy as np
from scipy.spatial import cKDTree
from carve import *
from fountain import leaf2, stroke

R0, R1, R2, R3 = 2.66, 3.10, 4.52, 5.06       # marble ring, pebbles, marble kerb
W = TAU / 8
MARBLE, HONEY, SLATE, BLUE, ROSE = .05, .28, .55, .75, .95


def petal_d(a, r, at, r0, r1, wide):
    """> 0 inside a petal standing on radius r0 at angle `at`, tip at r1."""
    d = (a - at + W / 2) % W - W / 2; u = np.clip((r - r0) / (r1 - r0), 0, 1)
    return wide * np.sin(np.pi * u ** .8) ** .8 - np.abs(d) * r, d


def design(a, r):
    """Which stone lies here, and which way it points."""
    tone = np.full_like(r, SLATE); way = a + np.pi / 2 + .35 * np.sin(r * 9 + a * 8)
    wave = np.sin(r * 21 + 1.1 * np.sin(a * 16)) > .55
    tone = np.where(wave, BLUE, tone)
    for at, r0, r1, wide, t_in, t_edge in ((W / 2, 3.12, 4.44, .40, HONEY, MARBLE), (0., 3.12, 4.18, .34, ROSE, MARBLE), (W / 2, 3.12, 3.92, .24, MARBLE, HONEY), (0., 3.12, 3.66, .17, MARBLE, HONEY)):
        d, off = petal_d(a, r, at, r0, r1, wide)
        tone = np.where(d > 0, t_in, tone); tone = np.where((d > 0) & (d < .045), t_edge, tone)
        way = np.where(d > .045, a - off * 1.2, way); way = np.where((d > -.02) & (d < .045), a - np.sign(off) * .45 * np.cos(np.clip((r - r0) / (r1 - r0), 0, 1) * np.pi), way)
    tone = np.where((r < 3.17) | (r > 4.46), MARBLE, tone); way = np.where((r < 3.17) | (r > 4.46), a + np.pi / 2, way)
    return tone, way


def pebbles(seed=4):
    """Stones packed by pushing each other apart, long side along the pattern. The eighth meets itself."""
    q = np.random.default_rng(seed); area = (R2 ** 2 - R1 ** 2) * W / 2; n = int(area / .00175)
    a = q.random(n) * W; r = np.sqrt(q.random(n) * (R2 ** 2 - R1 ** 2) + R1 ** 2); L = q.uniform(1.25, 1.75, n)
    for it in range(46):
        A3, R33 = np.concatenate([a - W, a, a + W]), np.tile(r, 3)
        X = np.stack([R33 * np.cos(A3), R33 * np.sin(A3)], 1); _, way = design(A3 % W, R33); way = way + np.floor(A3 / W) * W
        D = np.stack([np.cos(way), np.sin(way)], 1); T = cKDTree(X)
        me = np.arange(n, 2 * n); d, j = T.query(X[me], 9); j = j[:, 1:]
        v = X[me][:, None] - X[j]; al = (v * D[me][:, None]).sum(-1); ac = v[..., 0] * -D[me][:, None, 1] + v[..., 1] * D[me][:, None, 0]
        s = .0405; e = np.sqrt((al / 1.45) ** 2 + (ac * 1.12) ** 2) + 1e-6
        push = np.clip(s - e, 0, None) / e * .33
        m = (v * push[..., None]).sum(1); X2 = X[me] + m
        a = np.arctan2(X2[:, 1], X2[:, 0]) % TAU; a = np.where(a > np.pi * 1.5, a - TAU, a) % W; r = np.clip(np.hypot(X2[:, 0], X2[:, 1]), R1 + .016, R2 - .016)
    return a, r, L


def height(a, r, st):
    """Metres above the bed, tone and lot for points of the eighth."""
    sh = a.shape; a, r = a.ravel(), r.ravel(); h = np.full(a.size, -.012); tone = np.full(a.size, SLATE); lot = np.zeros(a.size)
    pa, pr, L = st; n = len(pa); A3 = np.concatenate([pa - W, pa, pa + W]); R3_ = np.tile(pr, 3)
    X = np.stack([R3_ * np.cos(A3), R3_ * np.sin(A3)], 1); t3, w3 = design(A3 % W, R3_); w3 = w3 + np.floor(A3 / W) * W
    q = np.random.default_rng(8); hi = np.tile(q.uniform(-.0035, .0030, n), 3); lots = np.tile(q.random(n), 3); sx = np.tile(q.uniform(.92, 1.10, n), 3); w3 = w3 + np.tile(q.normal(0, .16, n), 3)
    tilt = np.tile(q.normal(0, .10, (n, 2)), (3, 1))
    m = (r > R1) & (r < R2); P = np.stack([r[m] * np.cos(a[m]), r[m] * np.sin(a[m])], 1)
    d, j = cKDTree(X).query(P, 5)
    v = P[:, None] - X[j]; c, s_ = np.cos(w3[j]), np.sin(w3[j]); x = v[..., 0] * c + v[..., 1] * s_; y = -v[..., 0] * s_ + v[..., 1] * c
    bend = .10 * np.sin(lots[j] * 40); y = y - bend * x * x * 14
    e = (np.abs(x) / (.0300 * sx[j])) ** 2.3 + (np.abs(y) / (.0186 * (2 - sx[j]))) ** 2.3
    hh = np.where(e < 1, .0175 * np.sqrt(np.clip(1 - e, 0, 1)) ** .85 + hi[j] + x * tilt[j][..., 0] + y * tilt[j][..., 1], -1)
    k = hh.argmax(1); i = np.arange(len(k)); got = hh[i, k]; ok = got > -.010
    h[m] = np.where(ok, got, -.010 + noise(np.stack([P[:, 0], 0 * P[:, 0], P[:, 1]], 1), 160., 2) * .0016)
    tone[m] = np.where(ok, t3[j][i, k], .42); lot[m] = np.where(ok, lots[j][i, k], .5)
    # the marble rings: cut stones, four to the eighth, a wave of leaves on the outer, a cord on the inner
    ph = a / W
    for lo, hi_, n_, kind in ((R0 - .3, R1, 2, 0), (R2, R3 + .2, 2, 1)):
        m = (r <= R1) if kind == 0 else (r >= R2)
        rr, pp = r[m], ph[m]; mid = 2.90 if kind == 0 else (R2 + R3) / 2
        t = pp * n_ % 1; joint = np.minimum(t, 1 - t) / n_ * W * rr
        lip = np.minimum(R1 - rr, 1.) if kind == 0 else np.minimum(rr - R2, R3 - rr)
        e = np.minimum(joint, np.where(lip < 0, 0, lip) * 1.0)
        base = .010 + .006 * kind - .011 * np.exp(-(e / .006) ** 2) - .006 * np.exp(-(e / .018) ** 1.4)
        x = (pp - .5) * W * mid; y = rr - mid
        v = np.zeros_like(rr)
        if kind == 1:
            n8 = 9; q8 = (pp * n8 % 1 - .5) * W * mid / n8
            wl = [(t_, .030 * np.sin(t_ / (W * mid / n8) * TAU)) for t_ in np.linspace(-.24, .24, 30)]
            v = np.maximum(v, stroke(q8, y, wl, (.011, .011)) * .55)
            for sg, x0 in ((1, -.115), (-1, .095)):
                for o in (-W * mid / n8, 0, W * mid / n8):
                    v = np.maximum(v, leaf2(q8, y, x0 + o, sg * .012, sg * .80, .185, .088, -.18 * sg, 1.))
            v = np.maximum(v, np.sqrt(np.clip(1 - ((np.abs(q8) - .19) ** 2 * 0 + (q8 - .02) ** 2 + (y - .125) ** 2) / .014 ** 2, 0, 1)))
            base = base + v * .013 - .004 * np.exp(-((np.abs(y) - .195) / .006) ** 2)
        else:
            for sg in (0, 1): v = np.maximum(v, np.sqrt(np.clip(1 - ((y - .035 * np.sin(pp * 14 * TAU + sg * np.pi)) / .017) ** 2, 0, 1)) * (.75 + .25 * np.cos(pp * 14 * TAU + sg * np.pi)))
            base = base + v * .010 * smooth(-.16, -.10, y) - .004 * np.exp(-((np.abs(y - .0) - .075) / .005) ** 2)
        h[m] = base; tone[m] = .0; lot[m] = np.floor(pp * n_) / n_ * .5 + .25
    return h.reshape(sh), tone.reshape(sh), lot.reshape(sh)


def main():
    from PIL import Image
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp/garden_bake'; quick = 'quick' in sys.argv
    os.makedirs(out, exist_ok=True); t0 = time.time(); st = pebbles(); print(len(st[0]), 'pebbles an eighth', round(time.time() - t0, 1))
    h, w = (1024, 2048) if not quick else (384, 768)
    # the sheet: across = the angle, down = outward; the last strip is the kerb's outer face
    top = .94; v = (np.arange(h) + .5) / h; s = (np.arange(w) + .5) / w
    S, V = np.meshgrid(s, v); r = R0 + (R3 - R0) * np.clip(V / top, 0, 1); a = S * W
    H, tone, lot = height(a, r, st); print('heights', round(time.time() - t0, 1))
    H = nd.gaussian_filter(H, (.6, .6), mode=('nearest', 'wrap'))
    dr = np.gradient(H, axis=0) / ((R3 - R0) / top / h); da = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / (2 * W / w) / r
    face = V > top
    n = unit(np.stack([-(dr), np.ones_like(H), -(da)], -1)); n = np.where(face[..., None], unit(np.stack([np.ones_like(H), .12 + 0 * H, .08 * np.sin(a * 60)], -1)), n)
    N = np.stack([n[..., 0] * np.cos(a) - n[..., 2] * np.sin(a), n[..., 1], n[..., 0] * np.sin(a) + n[..., 2] * np.cos(a)], -1)
    ao = 1.
    for k in (3, 9): ao = ao * np.clip(1 - np.clip(nd.gaussian_filter(H, (k, k), mode=('nearest', 'wrap')) - H, 0, 1) / (.0045 * k ** .5) * .62, .12, 1)
    im = lambda x: Image.fromarray(np.clip(x * 255 + .5, 0, 255).astype('u1'))
    im(N * .5 + .5).save(out + '/paving_normal.webp', quality=92, method=4); im(np.stack([ao, tone, lot], -1)).save(out + '/paving_mask.webp', quality=92, method=4)
    im(np.stack([tone, tone * ao, lot], -1)).save(out + '/paving_look.png')
    # the mesh: flat but for the rings' edges
    rows = A([R0, 2.9, R1, 3.6, 4.1, R2, 4.8, R3 - .012, R3, R3 + .004]); ys = A([.028, .028, .026, .018, .018, .026, .030, .030, .020, -.12]); vv = np.append((rows[:-1] - R0) / (R3 - R0) * top, 1.)
    vv[-2] = top; c = np.linspace(0, 1, 13); P, NN, UV = [], [], []
    for i in range(len(rows)):
        for t in c: P.append((rows[i] * np.cos(t * W), ys[i], rows[i] * np.sin(t * W))); NN.append((np.cos(t * W), .2, np.sin(t * W)) if i > 7 else (0, 1, 0)); UV.append((np.clip(t, .5 / w, 1 - .5 / w), vv[i]))
    F = []
    for i in range(len(rows) - 1):
        for k in range(12): q = i * 13 + k; F += [(q, q + 1, q + 13), (q + 1, q + 14, q + 13)]
    write(out + '/paving.bin', {'paving': [A(P), unit(A(NN)), A(UV), np.array(F), np.zeros(len(P))]}); print('done', round(time.time() - t0, 1))


main()
