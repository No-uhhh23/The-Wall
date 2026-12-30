"""The mosaic and the tiles on the bed of the Steamhollow bath (art/shaders/bath_water.gdshader).

Laid as a mosaic is laid: the picture is cut into regions (a fin, a petal, the
water), every region gets its own stones, and the stones settle into rows that
follow its outline (a Voronoi relaxation in a square metric turned to the
drawing's direction). So no stone ever crosses an edge of the drawing.

    pip install numpy scipy pillow
    python3 tools/bath/mosaic.py [--draft]        about 5 min (draft 50 s)

Writes art/textures/bath/: koi_paint (colour, alpha = the round picture),
koi_relief (normal xy, b = stone 1 / joint 0), glaze (32 x 32 hand-cut tiles
that repeat: normal xy, b = stone / joint, a = glaze tone).
"""
import sys
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter, zoom
from scipy.spatial import cKDTree

OUT = "art/textures/bath/"
R = 1.85            # radius of the picture, metres
HALF = 1.88         # half the sheet
rng = np.random.default_rng(7)
DRAFT = "--draft" in sys.argv


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def soft_noise(n, cells, seed):
    g = np.random.default_rng(seed).random((cells + 3, cells + 3))
    z = zoom(g, (n / cells), order=3)
    return np.clip(z[:n, :n], 0, 1)


def mixc(a, b, t):
    return a + (b - a) * np.asarray(t)[..., None]


# ------------------------------------------------------------------ the drawing

def draw(n):
    """Region id, row direction, colour and stone size for every pixel."""
    ax = (np.arange(n) + 0.5) / n * 2 * HALF - HALF
    x, y = np.meshgrid(ax, ax)
    c = np.hypot(x, y)
    a = np.arctan2(y, x)
    reg = np.zeros((n, n), np.int32)
    ang = np.zeros((n, n))
    col = np.zeros((n, n, 3))
    size = np.full((n, n), 0.024)
    count = [1]

    def put(mask, colour, direction, s):
        if mask.sum() < 12:
            return
        reg[mask] = count[0]
        count[0] += 1
        colour = np.broadcast_to(colour, (n, n, 3))
        col[mask] = colour[mask]
        ang[mask] = np.broadcast_to(direction, (n, n))[mask]
        size[mask] = s

    things = np.zeros((n, n), bool)
    later = []

    # -- two carp
    width = PchipInterpolator([0, .012, .04, .10, .19, .29, .43, .58, .70, .80], [0, .052, .094, .142, .176, .186, .162, .105, .056, .046])
    L = 2.12
    base = 0.955
    for k, th0 in enumerate([2.45, 2.45 + np.pi]):
        s = np.mod(th0 - a, 2 * np.pi)
        s = np.where(s > 5.2, s - 2 * np.pi, s) * base / L       # 0 nose .. 1 tail tip
        path = base + 0.075 * np.sin(s * 6.6 + 0.5) - 0.05 * s
        slope = 0.075 * 6.6 * np.cos(s * 6.6 + 0.5) / L
        v = (c - path) / np.sqrt(1 + slope ** 2)
        along = a - np.pi / 2 - np.arctan(slope) + 0.0            # the way back along the fish
        along = np.arctan2(-np.cos(a) + slope * np.sin(a), np.sin(a) + slope * np.cos(a))
        w = np.where((s >= 0) & (s <= .8), width(np.clip(s, 0, .8)), 0)
        body = (np.abs(v) < w) & (s < .775)
        cream, warm = rgb("f1e6cf"), rgb("d9c3a0")
        if k == 0:
            patch, patch2, finc = rgb("d8551f"), rgb("ef8a3a"), rgb("f0c79a")
        else:
            patch, patch2, finc = rgb("e3a92f"), rgb("f3cd62"), rgb("f2dfae")
            cream, warm = rgb("f4e3b4"), rgb("d8b468")
        # tail: two long lobes, their rays spreading
        q = np.clip((s - .74) / .26, 0, 1.2)
        spread = .046 + .155 * q ** 1.25
        u = v / spread
        end = 1.0 - .30 * (1 - np.abs(u) ** 0.9) - .10 * np.clip(np.abs(u) - .82, 0, 1) / .18
        tail = (s >= .775) & (np.abs(u) < 1) & (q < end)
        ray = np.floor((u + 1) * 4.5)
        tcol = mixc(finc, patch if k == 0 else patch2, np.clip(.85 - q * 1.0, 0, 1) * .9) * (1.0 - .13 * (ray % 2))[..., None]
        # side fins: fans swept back
        fins = []
        for sf, vf, rf, lo, hi in [(.20, .150, .30, .25, 1.12), (.475, .125, .17, .2, .95)]:
            for sg in (-1, 1):
                dx = (s - sf) * L
                dy = v * sg - vf
                fr = np.hypot(dx, dy)
                fa = np.arctan2(dy, dx)
                m = (fa - lo) / (hi - lo)
                edge = rf * (.62 + .38 * np.sin(np.clip(m, 0, 1) * 2.2 + .55)) * (1 - .035 * np.cos(m * 6.2832 * 5))
                fan = (m > 0) & (m < 1) & (fr < edge) & (fr > 0.0) & (np.abs(s) < 1)
                fr2 = np.floor(np.clip(m, 0, .999) * 7)
                fcol = mixc(patch2 if k else mixc(patch, finc, .45), mixc(finc, rgb("ffffff"), .35), smooth(.15, .8, fr / rf)) * (1.0 - .12 * (fr2 % 2))[..., None]
                fins.append((fan, fcol, along + sg * fa))
        for fan, fcol, d in fins:
            put(fan & ~body, fcol, d, .0145)
            things |= fan
        put(tail, tcol, along + np.arctan(u * .6), .0145)
        things |= tail | body
        # the back: scales in a net, patches of colour, paler to the sides
        sx, sv = s * L / .058, v / .034
        row = np.floor(sx)
        cell_x, cell_v = sx - row, (sv + .5 * (row % 2)) % 1 - .5
        scale = smooth(.30, .62, np.hypot(1 - cell_x, cell_v * 1.15))
        blot = .26 * np.sin(s * 19.0 + (.6 if k == 0 else 2.0)) + .16 * np.cos(v / .19 * 1.5) + .5 * (soft_noise(n, 22, 31 + k) - .5)
        t = smooth(-.01, .03, blot)
        t = np.where(s < .125, (np.hypot((s - .085) * L, v * 1.05) < .075), t)
        if k:
            t = np.clip(t * .8 + .2, 0, 1)
        side = smooth(.45, 1.0, np.abs(v) / np.maximum(w, 1e-3))
        light = mixc(cream, warm, side * .8)
        paint = mixc(patch2, patch, np.clip(.35 + side * .5 + .45 * scale, 0, 1))
        bc = mixc(light, paint, t)
        on_scales = (s > .165) & (s < .72)
        bc = bc * np.where(on_scales, 1.06 - .34 * (1 - scale), 1.0)[..., None]
        gill = (np.abs(s - .150 - .30 * np.abs(v) ** 1.6) < .0055) & (np.abs(v) > .03)
        bc = np.where(gill[..., None], bc * .74, bc)
        put(body, bc, along, .0145)
        dorsal = (s > .30) & (s < .60) & (np.abs(v) < .021 * np.sin(np.clip((s - .30) / .30, 0, 1) * np.pi) ** .6)
        put(dorsal, mixc(finc, patch, .35 + .35 * (np.floor(s * 75) % 2)), along, .014)
        for sg in (-1, 1):
            e = np.hypot((s - .062) * L, v - sg * .088)
            put(e < .026, mixc(rgb("1a1c22"), rgb("d9a53c"), smooth(.0165, .0175, e)), along, .011)

    # -- the lotus: three rings of petals, the inner ones on top
    lotus = np.zeros((n, n), bool)
    for m, r0, r1, wd, off, c0, c1 in [(8, .10, .50, .125, 0, "c9788a", "f0c3bd"), (8, .08, .385, .105, np.pi / 8, "dd9aa0", "f8ddd0"), (6, .04, .255, .082, .2, "eebfae", "fff3e2")]:
        for i in range(m):
            t0 = off + i * 2 * np.pi / m
            px, py = x * np.cos(t0) + y * np.sin(t0), -x * np.sin(t0) + y * np.cos(t0)
            q = np.clip((px - r0 * .3) / (r1 - r0 * .3), 0, 1)
            ww = wd * np.sin(np.pi * q ** 1.25) ** .75 * (1 - .15 * q)
            pet = (np.abs(py) < ww) & (px > 0) & (q < 1)
            rib = .10 * (np.abs(py) < .008) + .16 * smooth(.6, 1, np.abs(py) / np.maximum(ww, 1e-3))
            pc = mixc(rgb(c0), rgb(c1), smooth(.25, .75, q)) * (1 - rib)[..., None]
            pc = mixc(pc, rgb("d06a80"), .55 * smooth(.84, 1.0, q))
            put(pet, pc, t0 + np.sign(py) * .35 * smooth(0, 1, np.abs(py) / np.maximum(ww, 1e-3)) * (.5 - q) * 2, .015)
            lotus |= pet
    put(c < .083, mixc(rgb("e8b53a"), rgb("a8691e"), smooth(.03, .083, c)), a, .013)
    things |= lotus | (c < .083)

    # -- two lily pads where each carp's nose meets the other's tail
    for k in range(2):
        t0 = 2.93 + k * np.pi
        for rr, tt, sz in [(1.10, t0, .175), (.80, t0 + .16, .105)]:
            dx, dy = x - rr * np.cos(tt), y - rr * np.sin(tt)
            pr, pa = np.hypot(dx, dy), np.arctan2(dy, dx)
            cut = np.abs(np.angle(np.exp(1j * (pa - tt - 2.4)))) < .24
            pad = (pr < sz * (1 + .03 * np.cos(pa * 5))) & ~cut & ~things
            vein = np.abs(np.angle(np.exp(1j * pa * 9))) / 9 * pr < .006
            pcx = mixc(rgb("3f8f5a"), rgb("8cc06a"), smooth(.3, 1, pr / sz))
            pcx = np.where(vein[..., None], rgb("b9d98c"), pcx)
            pcx = np.where((pr > sz - .018)[..., None], rgb("2f7050"), pcx)
            put(pad, pcx, pa, .0145)
            things |= pad

    # -- the water round them: rows that follow every outline
    inner = 1.42
    water = (c < inner) & ~things
    px = 2 * HALF / n
    dist = np.minimum(distance_transform_edt(~things) * px, np.maximum(inner - c, 0))
    g = gaussian_filter(dist, .012 / px)
    gy, gx = np.gradient(g)
    fl = soft_noise(n, 9, 3)
    wc = mixc(rgb("123f73"), rgb("1f6a93"), smooth(.25, .75, fl))
    wave = .5 + .5 * np.cos((dist + .05 * soft_noise(n, 14, 8)) / .115 * 2 * np.pi)
    wc = mixc(wc, rgb("3f9fb0"), .75 * smooth(.80, .97, wave) * smooth(.3, .55, soft_noise(n, 16, 12)))
    wc = np.where((dist < .021)[..., None], mixc(rgb("4aa7b4"), rgb("2b7ea0"), fl), wc)
    put(water, wc, np.arctan2(gy, gx), .0215)

    # -- the frame
    def ring(r0, r1, colour, s):
        put((c >= r0) & (c < r1), colour, a, s)
    ring(1.42, 1.444, rgb("d9a441"), .024)
    ring(1.444, 1.490, rgb("f0e7d3"), .023)
    # a running wave
    P = 26
    r0, r1 = 1.49, 1.71
    u = np.mod(a / (2 * np.pi) * P, 1.0)
    h = (c - r0) / (r1 - r0)
    asp = (2 * np.pi * 1.6 / P) / (r1 - r0)
    uu = u * asp
    wid = asp
    back = h < .10 + .80 * np.clip(uu / (.62 * wid), 0, 1) ** 1.35
    back &= uu < .62 * wid
    d1 = np.hypot(uu - .60 * wid, h - .54)
    crest = d1 < .38
    hole = np.hypot(uu - .66 * wid, h - .46) < .205
    lip = np.hypot(uu - .74 * wid, h - .52) < .10
    low = h < .10
    wv = ((back | crest) & ~hole) | lip | low
    band = (c >= r0) & (c < r1)
    put(band & wv, mixc(rgb("143f86"), rgb("2a6fb4"), h), a, .0165)
    put(band & ~wv, mixc(rgb("f3ead6"), rgb("dfe9e0"), h), a, .0165)
    ring(1.71, 1.756, rgb("f0e7d3"), .023)
    ring(1.756, 1.780, rgb("d9a441"), .024)
    ring(1.780, R, rgb("123a72"), .0235)
    return reg, ang, col, size, c


# ------------------------------------------------------------------ the laying

def lay(n_work, n_out, turns):
    reg, ang, col, size, c = draw(n_work)
    px = 2 * HALF / n_work
    sites = {}
    for r in range(1, reg.max() + 1):
        iy, ix = np.nonzero(reg == r)
        if len(iy) == 0:
            continue
        P = np.stack([ix, iy], 1).astype(float)
        s = size[iy[0], ix[0]] / px
        m = max(1, int(round(len(iy) / s ** 2)))
        S = P[rng.choice(len(P), m, replace=False)] + rng.random((m, 2)) * .5
        for _ in range(turns):
            own = nearest(S, ang, P, 7)[0]
            cnt = np.bincount(own, minlength=m)
            ok = cnt > 0
            cx = np.bincount(own, P[:, 0], m)[ok] / cnt[ok]
            cy = np.bincount(own, P[:, 1], m)[ok] / cnt[ok]
            S[ok] = np.stack([cx, cy], 1)
        sites[r] = (S + .5) * px - HALF
    print("stones", sum(len(s) for s in sites.values()))
    # the finished sheet, finer
    reg2 = draw(n_out)[0]
    q = 2 * HALF / n_out
    paint = np.empty((n_out, n_out, 3))
    grout = np.array(rgb("a9b3ad"))
    paint[:] = grout
    high = np.zeros((n_out, n_out))
    tilt = np.zeros((n_out, n_out, 2))
    glaze = soft_noise(n_out, 260, 77)
    for r, S in sites.items():
        box = np.nonzero(reg2 == r)
        if len(box[0]) == 0:
            continue
        P = np.stack([box[1], box[0]], 1) * q + q / 2 - HALF
        sp = (S + HALF) / px - .5
        own, d1, d2 = nearest(sp, ang, (P + HALF) / px - .5, 9)
        y0, y1, x0, x1 = box[0].min(), box[0].max() + 1, box[1].min(), box[1].max() + 1
        inside = np.pad(reg2[y0:y1, x0:x1] == r, 1)
        e = distance_transform_edt(inside)[1:-1, 1:-1][box[0] - y0, box[1] - x0] * q
        gap = (d2 - d1) * .5 * px
        k = .003
        m = np.clip(.5 + .5 * (gap - e) / k, 0, 1)
        e = gap * (1 - m) + e * m - k * m * (1 - m)
        s = size[np.clip(sp[:, 1].astype(int), 0, n_work - 1), np.clip(sp[:, 0].astype(int), 0, n_work - 1)]
        joint = np.clip(s * .055, .0009, .0014)[own]
        on = smooth(joint - q * .7, joint + q * .7, e)
        iy, ix = np.clip(sp[:, 1].round().astype(int), 0, n_work - 1), np.clip(sp[:, 0].round().astype(int), 0, n_work - 1)
        tone = col[iy, ix]
        tone = tone * (1 + rng.normal(0, .075, (len(S), 1))) + rng.normal(0, .014, (len(S), 3))
        rise = smooth(joint, joint + .0032, e)
        g = glaze[box]
        cc = tone[own] * (.88 + .12 * rise + .10 * (g - .5))[:, None]
        bed = grout * .45 + tone[own] * .36      # the joint takes some of the stones' colour
        paint[box] = bed + (cc - bed) * on[:, None]
        high[box] = rise * .0016
        tilt[box] = rng.normal(0, .055, (len(S), 2))[own] * on[:, None]
    c2 = np.hypot(*np.meshgrid(*[(np.arange(n_out) + .5) * q - HALF] * 2))
    alpha = smooth(R + q, R - q, c2)
    gy, gx = np.gradient(gaussian_filter(high, .7), q)
    nx, ny = -gx + tilt[..., 0], -gy + tilt[..., 1]
    ln = np.sqrt(nx ** 2 + ny ** 2 + 1)
    relief = np.stack([nx / ln * .5 + .5, ny / ln * .5 + .5, high / .0016], -1)
    paint[c2 > R] = rgb("123a72")
    return np.dstack([paint, alpha]), relief


def nearest(S, ang, P, k):
    """Nearest stone in a square metric turned to each stone's own direction."""
    k = min(k, len(S))
    if k == 1:
        return np.zeros(len(P), int), np.zeros(len(P)), np.full(len(P), 1e3)
    n = ang.shape[0]
    th = ang[np.clip(S[:, 1].round().astype(int), 0, n - 1), np.clip(S[:, 0].round().astype(int), 0, n - 1)]
    co, si = np.cos(th), np.sin(th)
    own, a1, a2 = [], [], []
    tree = cKDTree(S)
    for i in range(0, len(P), 400000):
        p = P[i:i + 400000]
        idx = tree.query(p, k=k, workers=-1)[1]
        d = p[:, None] - S[idx]
        d = np.maximum(np.abs(d[..., 0] * co[idx] + d[..., 1] * si[idx]), np.abs(-d[..., 0] * si[idx] + d[..., 1] * co[idx]))
        j = np.argmin(d, 1)
        o = np.arange(len(p))
        best = d[o, j].copy()
        d[o, j] = 1e9
        own.append(idx[o, j])
        a1.append(best)
        a2.append(d.min(1))
    return np.concatenate(own), np.concatenate(a1), np.concatenate(a2)


# ------------------------------------------------------------------ the plain tiles

def tiles(n, cells=32):
    """Hand-cut glazed squares in a grid that repeats: normal, joint, glaze tone."""
    q = cells / n
    ax = (np.arange(n) + .5) * q
    x, y = np.meshgrid(ax, ax)
    i, j = x.astype(int), y.astype(int)
    r = np.random.default_rng(5)
    # each side of each tile sits a little off and a little aslant
    off = r.normal(0, .014, (4, cells, cells))
    sl = r.normal(0, .022, (4, cells, cells))
    u, v = x - i - .5, y - j - .5
    half = .455
    d = np.stack([half + off[0][j, i] + sl[0][j, i] * v - u, half + off[1][j, i] + sl[1][j, i] * v + u,
                  half + off[2][j, i] + sl[2][j, i] * u - v, half + off[3][j, i] + sl[3][j, i] * u + v])
    e = -np.log(np.exp(-d * 34).sum(0)) / 34
    on = smooth(0, .035, e)
    nz = np.zeros((n, n))
    for cells_, amp in [(64, .5), (160, .3), (400, .2)]:      # wraps
        f = np.fft.fft2(r.normal(size=(n, n)))
        k = np.hypot(*np.meshgrid(*[np.fft.fftfreq(n) * n] * 2))
        z = np.fft.ifft2(f * np.exp(-((k - cells_) / (cells_ * .4)) ** 2)).real
        nz += amp * z / z.std()
    high = smooth(0, .11, e) * .055 + nz * .0016 * on
    gy, gx = np.gradient(np.pad(high, 4, mode="wrap"), q)
    gx, gy = gx[4:-4, 4:-4], gy[4:-4, 4:-4]
    t = r.normal(0, .045, (2, cells, cells))
    nx, ny = -gx + t[0][j, i] * on, -gy + t[1][j, i] * on
    ln = np.sqrt(nx ** 2 + ny ** 2 + 1)
    pool = smooth(.0, .22, e)      # glaze runs thin at the arris, lies deep in the middle
    tone = np.clip(.5 + .11 * nz + .30 * (pool - .75), 0, 1)
    return np.stack([nx / ln * .5 + .5, ny / ln * .5 + .5, on, tone], -1)


def save(name, arr, n=None):
    im = Image.fromarray((np.clip(arr, 0, 1) * 255 + .5).astype(np.uint8))
    if n and im.width != n:
        a = None
        if im.mode == "RGBA":
            a = im.getchannel("A").resize((n, n), Image.BOX)
            im = im.convert("RGB")
        im = im.resize((n, n), Image.BOX)
        if a:
            im.putalpha(a)
    im.save(OUT + name + ".png")


if __name__ == "__main__":
    save("glaze", tiles(1024))
    paint, relief = lay(1024, 2048, 6) if DRAFT else lay(2048, 4096, 14)
    save("koi_paint", paint, 2048)
    save("koi_relief", relief, 1024)
