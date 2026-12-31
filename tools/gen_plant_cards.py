# Leaf-card textures for the plants (art/textures/plants/), drawn from scratch.
# Usage: python gen_plant_cards.py <work dir>   then run tools/pack_plant_cards.gd
# Channels: R = brightness, G = accent mask (twigs, petals, berries), B = depth/AO, A = cut-out.
# Writes <work>/cards.bin: LAYERS x (RGBA8 512 px with all mips; alpha coverage is kept in every mip).
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw
N, SS = 512, 3
S = N * SS
CUT = 0.4
out = sys.argv[1]
NAMES = ["sprig", "round", "spruce", "clump", "conifer", "fern", "shrub", "blossom", "twigs", "moss", "pine"]

class Card:
    def __init__(s, seed):
        s.r = random.Random(seed)
        s.im = [Image.new("L", (S, S), v) for v in (135, 0, 128, 0)]
        s.d = [ImageDraw.Draw(i) for i in s.im]
    def poly(s, pts, lum, acc, dep):
        p = [(x * S, y * S) for x, y in pts]
        for d, v in zip(s.d, (lum, acc, dep, 1.0)):
            d.polygon(p, fill=int(max(0, min(1, v)) * 255))
    def line(s, a, b, w0, w1, lum, acc, dep):
        dx, dy = b[0] - a[0], b[1] - a[1]
        l = math.hypot(dx, dy) or 1e-6
        nx, ny = -dy / l, dx / l
        s.poly([(a[0] + nx * w0, a[1] + ny * w0), (b[0] + nx * w1, b[1] + ny * w1),
                (b[0] - nx * w1, b[1] - ny * w1), (a[0] - nx * w0, a[1] - ny * w0)], lum, acc, dep)
    def leaf(s, x, y, ang, L, W, lum, dep, acc=0.0, sharp=1.0, lobes=0):
        """Leaf with its stem at (x, y), pointing along ang. Two-tone halves and a midrib."""
        ca, sa = math.cos(ang), math.sin(ang)
        for side, k in ((1, 1.1), (-1, 0.86)):
            pts = [(x, y)]
            n = 12 if lobes else 8
            for i in range(1, n):
                t = i / n
                w = W * 0.5 * math.sin(math.pi * t ** 0.75) ** sharp
                if lobes:
                    w *= 0.78 + 0.32 * abs(math.sin(t * math.pi * lobes))
                pts.append((x + ca * L * t - sa * w * side, y + sa * L * t + ca * w * side))
            pts.append((x + ca * L, y + sa * L))
            s.poly(pts, lum * k, acc, dep)
        s.line((x, y), (x + ca * L * 0.9, y + sa * L * 0.9), L * 0.02, L * 0.006, lum * 0.74, acc, dep)
    def needles(s, a, b, length, count, lum, spread=0.9, w=0.0022):
        ang = math.atan2(b[1] - a[1], b[0] - a[0])
        for i in range(count):
            t = i / count
            px, py = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            for side in (-1, 1):
                q = ang + side * spread * s.r.uniform(0.7, 1.15)
                L = length * s.r.uniform(0.75, 1.15) * (1.0 - 0.45 * t)
                v = lum * s.r.uniform(0.78, 1.25)
                s.line((px, py), (px + math.cos(q) * L, py + math.sin(q) * L), w, w * 0.45, v, 0, 0.4 + 0.5 * t)

UP = -math.pi / 2

def sprig(seed, kind):
    c = Card(seed); r = c.r
    n_side = {"sprig": 9, "round": 8, "shrub": 12, "blossom": 10}[kind]
    tw = []
    for k in range(n_side):
        t = 0.12 + 0.8 * k / (n_side - 1)
        side = 1 if k % 2 else -1
        y = 0.985 - 0.68 * t
        x = 0.5 + 0.02 * math.sin(t * 7)
        ang = UP + side * r.uniform(0.75, 1.1) * (1.1 - 0.55 * t)
        L = (0.42 - 0.22 * abs(t - 0.4)) * r.uniform(0.85, 1.08)
        tw.append(((x, y), (x + math.cos(ang) * L, y + math.sin(ang) * L), ang))
    tw.append(((0.5, 0.42), (0.5 + r.uniform(-0.03, 0.03), 0.19), UP))
    leaves = []
    c.line((0.5, 0.995), (0.5, 0.3), 0.009, 0.003, 0.42, 1, 0.3)
    for a, b, ang in tw:
        c.line(a, b, 0.005, 0.002, 0.42, 1, 0.3)
        m = {"sprig": 5, "round": 6, "shrub": 8, "blossom": 6}[kind]
        for j in range(m):
            u = 0.2 + 0.8 * j / (m - 1)
            p = (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u)
            sd = 1 if j % 2 else -1
            leaves.append((p, ang + (sd * r.uniform(0.5, 1.0) if j < m - 1 else r.uniform(-0.2, 0.2))))
    r.shuffle(leaves)
    for i, (p, a) in enumerate(leaves):
        f = i / len(leaves)
        lum = (0.4 + 0.32 * f) * r.uniform(0.88, 1.12)
        dep = 0.35 + 0.6 * f
        if kind == "sprig":
            c.leaf(p[0], p[1], a, r.uniform(0.12, 0.165), r.uniform(0.07, 0.092), lum, dep, lobes=3 if i % 3 else 0)
        elif kind == "round":
            c.leaf(p[0], p[1], a, r.uniform(0.085, 0.115), r.uniform(0.08, 0.1), lum, dep, sharp=0.7)
        elif kind == "shrub":
            c.leaf(p[0], p[1], a, r.uniform(0.07, 0.1), r.uniform(0.036, 0.05), lum, dep)
        else:
            c.leaf(p[0], p[1], a, r.uniform(0.08, 0.11), r.uniform(0.045, 0.06), lum, dep)
    if kind == "blossom":
        for (p, a) in leaves[::2]:
            R = r.uniform(0.026, 0.036); o = r.random() * 6
            for q in range(5):
                c.leaf(p[0], p[1], o + q * math.tau / 5, R, R * 0.85, r.uniform(0.82, 1.0), 0.95, acc=1, sharp=0.6)
            c.poly([(p[0] + math.cos(t) * R * 0.2, p[1] + math.sin(t) * R * 0.2) for t in (0, 1.2, 2.4, 3.6, 4.8)], 0.5, 1, 1)
    return c

def clump(seed):
    c = Card(seed); r = c.r
    n = 620
    pts = []
    for i in range(n):
        a = r.random() * math.tau
        rad = math.sqrt(r.random())
        edge = 0.40 + 0.05 * math.sin(a * 3 + 1) + 0.035 * math.sin(a * 7)
        pts.append((0.5 + math.cos(a) * rad * edge, 0.5 + math.sin(a) * rad * edge, a, rad))
    for i, (x, y, a, rad) in enumerate(pts):
        f = i / n
        # leave sky holes in the middle so a clump is not a disc
        if math.sin(x * 23 + 2) * math.sin(y * 19 + 1) > 0.8:
            continue
        c.leaf(x, y, a + r.uniform(-1.1, 1.1), r.uniform(0.05, 0.085), r.uniform(0.034, 0.05),
               (0.36 + 0.24 * f + 0.2 * (0.5 - y)) * r.uniform(0.85, 1.15), 0.3 + 0.65 * f)
    return c

def spruce(seed, pine=False):
    c = Card(seed); r = c.r
    c.line((0.5, 0.995), (0.5, 0.06), 0.011, 0.003, 0.4, 1, 0.3)
    n = 9 if pine else 13
    tw = []
    for k in range(n):
        t = 0.06 + 0.84 * k / (n - 1)
        for side in (-1, 1):
            y = 0.985 - 0.9 * t
            L = (0.45 * (1 - t) ** 0.7 + 0.06) * r.uniform(0.85, 1.05)
            ang = UP + side * r.uniform(0.85, 1.05)
            tw.append(((0.5, y), (0.5 + math.cos(ang) * L, y + math.sin(ang) * L)))
    tw.append(((0.5, 0.2), (0.5, 0.04)))
    r.shuffle(tw)
    for i, (a, b) in enumerate(tw):
        c.line(a, b, 0.005, 0.002, 0.42, 1, 0.3)
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        lum = 0.42 + 0.3 * i / len(tw)
        if pine:
            c.needles(a, b, 0.085, int(16 + L * 90), lum, 0.75, 0.0023)
        else:
            c.needles(a, b, 0.042, int(14 + L * 150), lum, 0.95, 0.0028)
    c.needles((0.5, 0.97), (0.5, 0.05), 0.05, 90, 0.55)
    return c

def conifer(seed):
    """A whole conifer, for far away."""
    c = Card(seed); r = c.r
    c.line((0.5, 0.999), (0.5, 0.04), 0.012, 0.002, 0.3, 1, 0.3)
    rows = 26
    for k in range(rows):
        t = k / (rows - 1)
        y = 0.93 - 0.89 * t
        w = (0.43 * (1 - t) ** 0.85 + 0.012)
        for q in range(9):
            x = 0.5 + (q / 8 * 2 - 1) * w * r.uniform(0.8, 1.06)
            droop = 0.045 * (1 - t) + 0.012
            lum = (0.36 + 0.28 * t) * r.uniform(0.75, 1.25)
            ww = 0.05 * (1 - t) + 0.013
            c.poly([(x - ww, y + droop * r.uniform(0.6, 1.5)), (x - ww * 0.4, y - droop * 0.7), (x + ww * 0.4, y - droop * 0.7),
                    (x + ww, y + droop * r.uniform(0.6, 1.5)), (x + ww * 0.3, y + droop * 0.4), (x, y + droop * r.uniform(1.0, 1.9)), (x - ww * 0.3, y + droop * 0.4)], lum, 0, 0.4 + 0.5 * r.random())
    return c

def fern(seed):
    """One frond. Its side leaves are whole blades with toothed edges and clear air between them:
    leaflets drawn one by one were two pixels wide in the game and read as a sieve of dots."""
    c = Card(seed); r = c.r
    n = 15
    for k in range(n):
        t = (k + 0.15) / n
        y0 = 0.93 - 0.86 * t ** 0.92
        L = 0.44 * math.sin(math.pi * (0.16 + 0.80 * t) ** 0.85) ** 0.85 * (1 - 0.25 * t) + 0.015
        for side in (-1, 1):
            y = y0 + (0.018 if side > 0 else 0)
            ang = UP + side * (1.32 - 0.55 * t + r.uniform(-0.07, 0.07))
            bend = -side * r.uniform(0.25, 0.5)
            lum = (0.42 + 0.28 * t) * r.uniform(0.85, 1.12)
            W = (0.030 + 0.030 * L / 0.44) * r.uniform(0.9, 1.08)
            m = 26
            mid = []
            x_, y_ = 0.5, y
            for q in range(m + 1):
                a = ang + bend * q / m
                mid.append((x_, y_, a))
                x_ += math.cos(a) * L / m; y_ += math.sin(a) * L / m
            for s2, shade in ((1, 1.12), (-1, 0.84)):
                edge = []
                for q, (px, py, a) in enumerate(mid):
                    u = q / m
                    w = W * 0.5 * (1 - u ** 2.2) * min(1, 0.45 + u * 5) * (1.0 if q % 3 else 0.62)
                    a2 = a + s2 * 1.15
                    edge.append((px + math.cos(a2) * w, py + math.sin(a2) * w))
                c.poly([(p[0], p[1]) for p in mid] + edge[::-1], lum * shade, 0, 0.5 + 0.35 * t)
            for q in range(m):
                c.line(mid[q][:2], mid[q + 1][:2], 0.0022 * (1 - q / m) + 0.0006, 0.0022 * (1 - (q + 1) / m) + 0.0006, lum * 0.72, 0, 0.5)
    c.line((0.5, 0.999), (0.5, 0.07), 0.009, 0.002, 0.46, 0, 0.6)
    return c

def twigs(seed):
    c = Card(seed); r = c.r
    def grow(x, y, a, L, w, d):
        n = 5
        for i in range(n):
            a += r.uniform(-0.16, 0.16) - (a - UP) * 0.06
            x2, y2 = x + math.cos(a) * L / n, y + math.sin(a) * L / n
            w2 = w * 0.86
            c.line((x, y), (x2, y2), w, w2, 0.5 + 0.12 * r.random(), 0, 0.5)
            x, y, w = x2, y2, w2
            if d < 3:
                grow(x, y, a + (1 if i % 2 else -1) * r.uniform(0.5, 0.9), L * r.uniform(0.4, 0.56), max(w * 0.66, 0.0035), d + 1)
    for q in (-0.3, 0.02, 0.33):
        grow(0.5 + q * 0.06, 0.995, UP + q, 0.74, 0.012, 0)
    return c

def moss(seed):
    """Hanging strands: the top edge (v = 0) hangs from the branch. Fine stems
    that wander, slim drooping leaves on alternate sides, thinning to the tip."""
    c = Card(seed); r = c.r
    strands = [(r.uniform(0.03, 0.97), r.random()) for _ in range(40)]
    for x0, back in sorted(strands, key=lambda s: -s[1]):     # the far ones first, and darker
        L = r.uniform(0.35, 0.98) * (1 - 0.6 * abs(x0 - 0.5))
        lum = 0.30 + 0.42 * (1 - back) + r.uniform(-0.05, 0.05)
        w1, w2, sway = r.uniform(0, 6), r.uniform(0, 6), r.uniform(0.006, 0.022)
        def at(t):
            return (x0 + sway * t * (math.sin(t * 5 + w1) + 0.4 * math.sin(t * 13 + w2)), L * t)
        n = int(16 + L * 34)
        for i in range(n):
            t = i / n
            a, b = at(t), at((i + 1) / n)
            c.line(a, b, 0.0026 * (1 - t) + 0.0009, 0.0026 * (1 - t) + 0.0008, lum * 0.8, 0, 0.2 + 0.5 * t)
            if i > 1 and r.random() < 0.9:
                sd = 1 if i % 2 else -1
                size = (0.034 + r.uniform(-0.008, 0.012)) * (0.65 + 0.7 * math.sin(math.pi * min(t * 1.1 + 0.1, 1)))
                c.leaf(b[0], b[1], math.pi / 2 - sd * r.uniform(0.22, 0.75), size, size * r.uniform(0.2, 0.3), lum * r.uniform(0.8, 1.3), 0.25 + 0.75 * t * r.uniform(0.6, 1.0), 0.0, 1.2)
        e = at(1.0)
        c.leaf(e[0], e[1], math.pi / 2 + r.uniform(-0.2, 0.2), 0.03, 0.007, lum * 1.15, 0.95)
    return c

def mips(c):
    a = np.stack([np.asarray(i.resize((N, N), Image.BOX), dtype=np.float32) / 255 for i in c.im], -1)
    # edge texels keep the colour of their neighbours, not the background
    cover = float((a[..., 3] > CUT).mean())
    blob, cur = [], a
    while True:
        m = cur.copy()
        if cur.shape[0] < N:
            lo, hi = 0.5, 8.0
            for _ in range(16):
                k = (lo + hi) / 2
                if float((np.clip(cur[..., 3] * k, 0, 1) > CUT).mean()) < cover: lo = k
                else: hi = k
            m[..., 3] = np.clip(cur[..., 3] * hi, 0, 1)
        blob.append((np.clip(m, 0, 1) * 255 + 0.5).astype(np.uint8).tobytes())
        if cur.shape[0] == 1: break
        h = cur.shape[0] // 2
        cur = cur.reshape(h, 2, h, 2, 4).mean(axis=(1, 3))
    return a, b"".join(blob), cover

cards = [sprig(1, "sprig"), sprig(2, "round"), spruce(3), clump(4), conifer(5), fern(6),
         sprig(7, "shrub"), sprig(8, "blossom"), twigs(9), moss(10), spruce(11, True)]
sheet = np.zeros((N // 2 * 2, N // 2 * 6, 3), np.float32) + 0.1
with open(out + "/cards.bin", "wb") as f:
    for i, c in enumerate(cards):
        a, b, cov = mips(c)
        f.write(b)
        print(NAMES[i], "coverage %.2f" % cov, len(b))
        t = a[::2, ::2]
        m = (t[..., 3:] > CUT)
        rgb = np.concatenate([t[..., :1] * 0.5, t[..., :1], t[..., :1] * 0.35], -1)
        rgb = np.where(t[..., 1:2] > 0.5, t[..., :1] * np.array([1, 0.75, 0.6]), rgb)
        y, x = (i // 6) * 256, (i % 6) * 256
        sheet[y:y + 256, x:x + 256] = np.where(m, rgb, sheet[y:y + 256, x:x + 256])
Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).save(out + "/sheet.png")
