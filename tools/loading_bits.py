#!/usr/bin/env python3
"""Makes the small painted things and the soft notes of the loading screens' toys:
  art/loading/bits.png          atlas, 4 x 4 cells of 256 px (see LoadingVignette.Bit)
  audio/ui/loading/*.wav        bell, drop, breath, hum
  python3 tools/loading_bits.py [--preview out.png]
"""
import sys, os, wave
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N, SS = 256, 3
S = N * SS
yy, xx = np.mgrid[0:S, 0:S]
X = (xx + .5) / S * 2 - 1          # -1..1, y down
Y = (yy + .5) / S * 2 - 1
AA = 2.5 / S
rs = np.random.RandomState(7)


def sm(a, b, v):
    k = np.clip((v - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def cover(d):                       # signed distance -> coverage
    return sm(AA, -AA, d)


def noise(f, seed):
    r = np.random.RandomState(seed).rand(f + 2, f + 2)
    u, v = (X + 1) / 2 * f, (Y + 1) / 2 * f
    i, j = u.astype(int), v.astype(int)
    a, b = u - i, v - j
    a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    return (r[j, i] * (1 - a) + r[j, i + 1] * a) * (1 - b) + (r[j + 1, i] * (1 - a) + r[j + 1, i + 1] * a) * b


class Cell:
    def __init__(s):
        s.c = np.zeros((S, S, 3)); s.a = np.zeros((S, S))

    def put(s, col, a):             # col: (3,) or (S,S,3)
        a = np.clip(a, 0, 1)
        col = np.broadcast_to(np.asarray(col, float), (S, S, 3))
        out = a + s.a * (1 - a)
        s.c = (col * a[..., None] + s.c * (s.a * (1 - a))[..., None]) / np.maximum(out, 1e-5)[..., None]
        s.a = out

    def image(s):
        im = np.dstack([np.clip(s.c, 0, 1), np.clip(s.a, 0, 1)])
        pm = im.copy(); pm[..., :3] *= im[..., 3:]
        pm = pm.reshape(N, SS, N, SS, 4).mean((1, 3))
        pm[..., :3] /= np.maximum(pm[..., 3:], 1e-4)
        return Image.fromarray((np.clip(pm, 0, 1) * 255 + .5).astype('uint8'), 'RGBA')


def mix(a, b, k):
    a, b = np.broadcast_to(np.asarray(a, float), (S, S, 3)), np.broadcast_to(np.asarray(b, float), (S, S, 3))
    return a + (b - a) * np.clip(k, 0, 1)[..., None]


def petal(cx, cy, ang, L, W, tip=1.0):
    """a petal from (cx, cy) along ang: (coverage, along 0..1, across -1..1)"""
    dx, dy = X - cx, Y - cy
    u = (dx * np.cos(ang) + dy * np.sin(ang)) / L
    v = -dx * np.sin(ang) + dy * np.cos(ang)
    k = np.clip(u, 0, 1)
    w = W * np.power(np.sin(np.pi * np.power(k, .75)), .7 * tip) + 1e-4
    d = np.maximum(np.abs(v) - w, np.maximum(-u, u - 1) * L)
    return cover(d), k, np.clip(v / w, -1, 1)


def lantern():
    c = Cell()
    k = (Y + .78) / 1.42                        # 0 top .. 1 mouth
    w = .30 + .27 * np.sin(np.pi * np.clip(k * .80 + .10, 0, 1)) ** .8
    d = np.maximum(np.abs(X) - w, np.maximum(-k, k - 1) * 1.42)
    d = np.maximum(d, -(Y + .78) - 0.0) - .03
    u = np.clip(X / w, -1, 1)
    flame = np.exp(-((X * 1.5) ** 2 + ((Y - .46) * .95) ** 2) * 2.2)
    col = mix((.80, .26, .10), (1, .60, .22), flame * 1.25)
    col = mix(col, (1, .90, .58), flame ** 2.2)
    col = col * (1 - .34 * np.abs(u) ** 3)[..., None]
    for r in (-.66, 0, .66):                    # paper folds over the ribs
        rib = np.exp(-((u - r - .03 * np.sin(k * 5)) * 15) ** 2)
        col = col * (1 - .22 * rib)[..., None]
    col *= (.90 + .2 * noise(26, 3) * noise(7, 4) * 2)[..., None]
    c.put(col, cover(d))
    for y0, h in ((-.78, .035), (.64, .045)):    # bamboo hoops, curved
        ww = np.interp(y0, [-.78, .64], [.37, .43])
        yc = y0 + .055 * (1 - (X / ww) ** 2)
        c.put(mix((.34, .15, .07), (.78, .42, .18), .5 + .5 * np.sin(X * 3)), cover(np.maximum(np.abs(Y - yc) - h, np.abs(X) - ww)))
    f, kk, _ = petal(0, .80, -np.pi / 2, .30, .07)
    c.put(mix((1, .72, .25), (1, 1, .86), 1 - kk), f)
    return c


def lotus(openk):
    c = Cell()
    rows = [(9, .86, 1.28, .17), (7, .74, .98, .17), (5, .62, .60, .16), (3, .52, .26, .14)]
    for ri, (n, L, spread, W) in enumerate(rows):
        for o in sorted(range(n), key=lambda i: -abs(i - (n - 1) / 2)):
            q = (o - (n - 1) / 2) / ((n - 1) / 2)
            ang = -np.pi / 2 + q * spread * openk
            LL = L * (1 - .18 * abs(q)) * (.84 + .16 * openk)
            a, k, v = petal(0, .55 - ri * .012, ang, LL, W * (.8 + .2 * openk))
            col = mix((1, .93, .84), (.97, .52, .70), sm(.25, 1.0, k))
            col = mix(col, (1, .97, .97), (.5 + .5 * v * np.sign(-q + .01)) * .35)
            col = col * (1 - .30 * np.abs(v) ** 4 - .10 * (3 - ri) * (1 - k))[..., None]
            col *= (.96 + .05 * np.sin(v * 16))[..., None]
            c.put(col, a)
    return c


def flower(n, L, W, inner, outer, eye, tip=1.0, rings=1, seed=1):
    c = Cell()
    r = np.random.RandomState(seed)
    for ring in range(rings):
        for i in range(n):
            ang = 2 * np.pi * (i + ring * .5) / n + r.uniform(-.07, .07)
            a, k, v = petal(0, 0, ang, L * (1 - .25 * ring) * r.uniform(.93, 1.05), W * (1 - .1 * ring), tip)
            col = mix(inner, outer, sm(.1, .8, k)) * r.uniform(.94, 1.04)
            col = col * (1 - .28 * np.abs(v) ** 5 - .16 * np.exp(-(v * 7) ** 2) * (1 - k))[..., None]
            c.put((.12, .09, .14), np.roll(a, 9, 0) * .16 * c.a)
            c.put(col, a)
    R = np.hypot(X, Y)
    c.put(mix(eye, np.array(eye) * .55, sm(.05, .19, R) + noise(60, 9) * .35), cover(R - .17))
    return c


def one_petal():
    c = Cell()
    a, k, v = petal(0, .86, -np.pi / 2, 1.72, .56)
    d = np.hypot(X, (Y + .95) * .8) - .20       # the notch at the tip
    col = mix((.98, .60, .74), (1, .90, .94), sm(0, .7, k))
    col = col * (1 - .18 * np.abs(v) ** 3)[..., None]
    col = mix(col, (1, 1, 1), np.clip(-v, 0, 1) * .35)
    c.put(col, a * (1 - cover(d)))
    return c


def relic():
    """a cut crystal: facets lit from the upper left"""
    c = Cell()
    P = {'t': (0, -.94), 'a': (-.34, -.42), 'b': (-.08, -.34), 'c': (.24, -.40), 'd': (.38, -.50),
         'e': (-.38, .30), 'f': (-.10, .42), 'g': (.24, .34), 'h': (.40, .22), 'u': (0, .94)}
    F = [('t', 'a', 'b', .98), ('t', 'b', 'c', .74), ('t', 'c', 'd', .46), ('a', 'b', 'f', .86), ('a', 'f', 'e', .78),
         ('b', 'c', 'g', .60), ('b', 'g', 'f', .66), ('c', 'd', 'h', .34), ('c', 'h', 'g', .38),
         ('e', 'f', 'u', .55), ('f', 'g', 'u', .40), ('g', 'h', 'u', .22)]
    for a, b, d, l in F:
        p = [np.array(P[q]) for q in (a, b, d)]
        s = [(p[(i + 1) % 3] - p[i])[0] * (Y - p[i][1]) - (p[(i + 1) % 3] - p[i])[1] * (X - p[i][0]) for i in range(3)]
        sgn = np.sign(np.cross(*(np.append(p[1] - p[0], 0), np.append(p[2] - p[0], 0)))[2])
        e = [s[i] * sgn / np.linalg.norm(p[(i + 1) % 3] - p[i]) for i in range(3)]
        m = np.minimum(np.minimum(e[0], e[1]), e[2])
        col = mix((.42, .22, .12), (1, .90, .66), l + .22 * (noise(5, int(l * 100)) - .5) - .12 * (Y + .2))
        col = mix(col, (1, .98, .9), np.exp(-(m * 46) ** 2) * .55)
        c.put(col, sm(-AA * 2, AA, m))
    core = np.exp(-((X + .03) ** 2 * 16 + (Y - .05) ** 2 * 5))
    c.c = mix(c.c, (1, .86, .48), core * .6)
    return c


def grass_tuft():
    c = Cell()
    r = np.random.RandomState(5)
    for i in range(26):
        x0 = r.uniform(-.25, .25); ang = -np.pi / 2 + x0 * 2.2 + r.uniform(-.25, .25)
        a, k, v = petal(x0, .95, ang, r.uniform(.5, 1.25), .035)
        c.put(mix((.10, .24, .07), (.50, .68, .22), k) * r.uniform(.8, 1.1), a)
    return c


def ring_soft():                     # a soft ring: pointer, touched things
    c = Cell()
    R = np.hypot(X, Y)
    c.put((1, 1, 1), np.exp(-((R - .74) * 22) ** 2) * .95 + np.exp(-((R - .74) * 7) ** 2) * .25)
    return c


def curtain():                       # one fold of northern light: sharp foot, long fading top
    c = Cell()
    up = (1 - Y) / 2                 # 0 bottom .. 1 top
    a = sm(.0, .10, up) * np.exp(-np.maximum(up - .10, 0) * 3.6) * sm(1, .8, up)
    a *= np.exp(-(X * 2.3) ** 2) * sm(1, .75, np.abs(X))
    c.put(mix((.35, 1, .62), (.72, .42, .95), sm(.15, .75, up)), a)
    return c


def leaf_shadow_bell():              # a hanging bell flower, for the vale
    return flower(5, .92, .30, (.55, .48, .95), (.80, .74, 1), (1, .88, .45), .7, 1, 4)


CELLS = [lantern(), lotus(.12), lotus(.60), lotus(1.0),
         flower(14, .90, .11, (1, .98, .92), (1, 1, 1), (1, .76, .2), 1, 1, 2),
         flower(6, .92, .34, (.78, .10, .12), (1, .38, .26), (.16, .10, .14), .55, 1, 3),
         leaf_shadow_bell(), one_petal(),
         relic(), grass_tuft(), ring_soft(), curtain(),
         flower(8, .9, .2, (1, .68, .30), (1, .88, .50), (.55, .28, .10), .8, 2, 6)]


def wav(name, data):
    p = os.path.join(ROOT, 'audio/ui/loading', name + '.wav')
    os.makedirs(os.path.dirname(p), exist_ok=True)
    data = data / np.abs(data).max() * .82
    n = len(data); data[-800:] *= np.linspace(1, 0, 800)
    with wave.open(p, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(32000)
        w.writeframes((data * 32767).astype('<i2').tobytes())


def sounds():
    sr = 32000
    def tt(s): return np.arange(int(s * sr)) / sr
    f0 = 392.0                       # G4; the game pitches it over a five-note scale
    t = tt(2.6)
    b = np.zeros_like(t)
    for m, a, d in ((1, 1, 1.5), (2.0, .32, 2.3), (3.01, .13, 4.0), (4.9, .05, 7), (.5, .22, 1.2)):
        b += a * np.sin(2 * np.pi * f0 * m * t) * np.exp(-t * d)
        b += a * .35 * np.sin(2 * np.pi * f0 * m * 1.0025 * t + 1) * np.exp(-t * d)
    b *= 1 - np.exp(-t * 110)
    for dl, g in ((.137, .22), (.211, .16), (.331, .11)):       # a little room
        k = int(dl * sr); e = np.zeros_like(b); e[k:] = b[:-k]; b = b + e * g
    wav('bell', b)
    t = tt(.9)                       # a drop falling into water
    f = 520 + 420 * (1 - np.exp(-t * 24))
    d = np.sin(2 * np.pi * np.cumsum(f) / sr) * np.exp(-t * 9) * (1 - np.exp(-t * 300))
    k = int(.11 * sr); e = np.zeros_like(d); e[k:] = d[:-k]
    wav('drop', d + .25 * e)
    def soft(n, lo, hi, seed):
        r = np.random.RandomState(seed).randn(n)
        F = np.fft.rfft(r); q = np.fft.rfftfreq(n, 1 / sr)
        F *= np.exp(-((np.log2(np.maximum(q, 1)) - np.log2((lo * hi) ** .5)) / (np.log2(hi / lo) / 2)) ** 2)
        return np.fft.irfft(F, n)
    t = tt(2.2)
    wav('breath', soft(len(t), 260, 1100, 3) * np.sin(np.pi * np.clip(t / 2.2, 0, 1)) ** 1.6)
    t = tt(3.0)
    hum = soft(len(t), 45, 150, 4); hum /= np.abs(hum).max()
    wav('hum', (hum + .35 * np.sin(2 * np.pi * 98 * t) * np.exp(-t)) * np.sin(np.pi * np.clip(t / 3, 0, 1) ** .6) ** 1.5)


if __name__ == '__main__':
    at = Image.new('RGBA', (N * 4, N * 4))
    for i, c in enumerate(CELLS):
        at.paste(c.image(), ((i % 4) * N, (i // 4) * N))
    at.save(os.path.join(ROOT, 'art/loading/bits.png'), optimize=True)
    sounds()
    if '--preview' in sys.argv:
        bg = Image.new('RGBA', at.size, (60, 62, 84, 255)); bg.alpha_composite(at)
        bg.convert('RGB').save(sys.argv[sys.argv.index('--preview') + 1])
