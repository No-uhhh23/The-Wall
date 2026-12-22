"""Draws art/textures/turf/litter.png: 64 small things that lie on the ground,
eight by eight, for tp_scatter() in turf_paint.gdshaderinc.

Rows 0-2: 24 fallen leaves. Row 3: twigs, needles, an acorn, keys.
Rows 4-5: 16 clovers, single, four-leaved and in bunches. Row 6: flowers.
Row 7: pebbles. R = light, G = accent (ribs, stalks, a flower's eye), A = shape.
Run: python3 tools/gen_litter.py
"""
import math
import os
import random

from PIL import Image, ImageDraw

CELL, SS = 128, 4
C = CELL * SS
OUT = os.path.join(os.path.dirname(__file__), "..", "art", "textures", "turf", "litter.png")
rng = random.Random(77)


class Cell:
    """One drawing. Coordinates: -1..1 with the middle at 0; keep inside 0.92."""

    def __init__(self):
        self.im = [Image.new("L", (C, C), v) for v in (128, 0, 0)]
        self.d = [ImageDraw.Draw(i) for i in self.im]

    def poly(self, pts, light, accent=0.0):
        p = [((x * 0.5 + 0.5) * C, (y * 0.5 + 0.5) * C) for x, y in pts]
        for d, v in zip(self.d, (light, accent, 1.0)):
            d.polygon(p, fill=int(max(0.0, min(1.0, v)) * 255))

    def line(self, pts, w, light, accent=0.0):
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = math.hypot(bx - ax, by - ay) or 1e-6
            nx, ny = -(by - ay) / n * w, (bx - ax) / n * w
            self.poly([(ax + nx, ay + ny), (bx + nx, by + ny), (bx - nx, by - ny), (ax - nx, ay - ny)], light, accent)

    def done(self):
        r, g, a = [i.resize((CELL, CELL), Image.LANCZOS) for i in self.im]
        # colour runs on past the edge, so no pale fringe when it shrinks
        soft = Image.merge("RGB", (r, g, g))
        return Image.merge("RGBA", (soft.getchannel(0), soft.getchannel(1), Image.new("L", (CELL, CELL)), a))


def leaf(kind):
    """A leaf along x from its stalk. Each half is its own strip of quads."""
    c = Cell()
    n = 60
    bow = rng.uniform(-0.28, 0.28)
    fat = {"oval": 0.36, "birch": 0.46, "willow": 0.15, "heart": 0.60, "oak": 0.44, "maple": 0.80, "curl": 0.24, "torn": 0.42}[kind] * rng.uniform(0.86, 1.14)
    long_ = 0.80 if kind != "maple" else 0.72
    bite = [(rng.uniform(0.25, 0.85), rng.uniform(0.05, 0.12), rng.choice((-1, 1))) for _ in range(3 if kind == "torn" else (1 if rng.random() < 0.35 else 0))]
    phase = rng.uniform(0, 6)

    def half(t, side):
        if kind == "heart":
            w = (math.sin(math.pi * t ** 0.55)) ** 0.75
        elif kind == "birch":
            w = math.sin(math.pi * t ** 0.62) * (1 + 0.09 * ((t * 13) % 1.0))
        elif kind == "oak":
            w = math.sin(math.pi * t ** 1.15) ** 0.7 * (0.66 + 0.34 * math.cos(t * math.tau * 3.6 + 2.4 + side * 0.4))
        elif kind == "maple":
            lobes = max(math.exp(-((t - 0.36) / 0.055) ** 2) * 1.0, math.exp(-((t - 0.16) / 0.06) ** 2) * 0.62, math.exp(-((t - 0.62) / 0.06) ** 2) * 0.55)
            w = 0.30 * math.sin(math.pi * t ** 0.8) + 0.72 * lobes
        else:
            w = math.sin(math.pi * t ** 0.85)
        w = max(w, 0.0) * fat * (1 + 0.05 * math.sin(t * 17 + phase + side))
        for bt, bs, bd in bite:
            if bd == side:
                w *= 1 - 0.75 * math.exp(-((t - bt) / bs) ** 2)
        return w

    def spine(t):
        return -long_ + 2 * long_ * t, bow * (4 * t * (1 - t)) - bow * 0.5

    c.line([(-long_ - 0.12, -bow * 0.5 - bow * 0.3), spine(0.0), spine(0.05)], 0.018, 0.45, 1.0)
    for side, lit in ((1, 0.66), (-1, 0.50)):
        if kind == "curl" and side < 0:
            lit = 0.30
        for i in range(n):
            a, b = i / n, (i + 1) / n
            (ax, ay), (bx, by) = spine(a), spine(b)
            wa, wb = half(a, side) * side, half(b, side) * side
            v = lit * (0.92 + 0.16 * a)
            c.poly([(ax, ay), (bx, by), (bx, by + wb), (ax, ay + wa)], v)
            c.poly([(ax, ay + wa * 0.72), (bx, by + wb * 0.72), (bx, by + wb), (ax, ay + wa)], v * 0.84)   # dry rim
        for k in range(1, 7):      # side ribs
            t = 0.10 + k * 0.12
            x, y = spine(t)
            tip = min(t + 0.13, 0.98)
            tx, _ = spine(tip)
            c.line([(x, y), (tx, spine(tip)[1] + half(tip, side) * side * 0.72)], 0.008, lit * 0.62, 0.5)
    c.line([spine(k / 12) for k in range(13)], 0.014, 0.36, 1.0)
    for _ in range(rng.randint(0, 5)):   # spots
        t = rng.uniform(0.2, 0.8)
        x, y = spine(t)
        y += rng.uniform(-0.6, 0.6) * half(t, 1)
        r = rng.uniform(0.02, 0.045)
        c.poly([(x + math.cos(q) * r, y + math.sin(q) * r) for q in [j * math.tau / 9 for j in range(9)]], 0.24, 0.3)
    return c.done()


def twig(k):
    c = Cell()
    if k < 3:
        p = [(-0.85, rng.uniform(-0.2, 0.2))]
        for i in range(6):
            p.append((p[-1][0] + 0.28, p[-1][1] + rng.uniform(-0.12, 0.12)))
        for i in range(rng.randint(1, 3)):
            q = p[rng.randint(1, 4)]
            s = rng.choice((-1, 1))
            c.line([q, (q[0] + 0.22, q[1] + s * 0.18), (q[0] + 0.34, q[1] + s * 0.36)], 0.022, 0.40, 1)
        c.line(p, 0.036, 0.46, 1)
        c.line([(x, y - 0.014) for x, y in p], 0.010, 0.72, 1)
    elif k < 6:     # fir needles, dropped in a loose sheaf
        for _ in range(7 + 5 * (k - 3)):
            x, y, a = rng.uniform(-0.45, 0.45), rng.uniform(-0.45, 0.45), rng.gauss(0, 0.9)
            c.line([(x - math.cos(a) * 0.38, y - math.sin(a) * 0.38), (x + math.cos(a) * 0.38, y + math.sin(a) * 0.38)], 0.014, rng.uniform(0.35, 0.65), 0.6)
    elif k == 6:    # acorn
        ring = [j * math.tau / 40 for j in range(40)]
        c.poly([(0.12 + math.cos(q) * 0.50, math.sin(q) * 0.31) for q in ring], 0.60)
        c.poly([(0.16 + math.cos(q) * 0.36, -0.08 + math.sin(q) * 0.10) for q in ring], 0.80)
        c.poly([(-0.32 + math.cos(q) * 0.24, math.sin(q) * 0.37) for q in ring], 0.38, 1)
        c.line([(-0.54, 0), (-0.76, 0.08)], 0.04, 0.35, 1)
    else:           # maple key
        for s in (-1, 1):
            c.poly([(0, 0), (s * 0.35, -0.30), (s * 0.78, -0.36), (s * 0.86, -0.14), (s * 0.45, 0.02)], 0.60 + 0.08 * s)
            c.line([(0, 0), (s * 0.4, -0.26), (s * 0.8, -0.34)], 0.02, 0.4, 1)
        c.poly([(math.cos(j) * 0.13, math.sin(j) * 0.11) for j in range(7)], 0.4, 1)
    return c.done()


def trefoil(c, x, y, size, turn, leaves=3):
    c.line([(x, y), (x + math.cos(turn + 0.6) * size * 1.0, y + math.sin(turn + 0.6) * size * 1.0)], 0.014, 0.35, 0.2)
    for i in range(leaves):
        a = turn + i * math.tau / leaves + rng.gauss(0, 0.13)
        s = size * rng.uniform(0.82, 1.1)
        fold = rng.uniform(0.70, 1.0)
        for half, lit in ((1, 0.68), (-1, 0.52)):
            pts, inner = [], []
            for j in range(15):
                t = j / 14
                w = 0.43 * math.sin(math.pi * t ** 1.25) ** 0.62 * fold
                r = t * 0.96 - (0.09 * max(0.0, 1 - w / 0.16) if t > 0.9 else 0)
                pts.append((x + (math.cos(a) * r - math.sin(a) * w * half) * s, y + (math.sin(a) * r + math.cos(a) * w * half) * s))
            c.poly(pts + [(x, y)], lit * rng.uniform(0.92, 1.08))
            # the pale mark across each leaf
            for r0, r1, w in ((0.44, 0.54, 0.30),):
                m = [(r0 - 0.08, 0), (r1 - 0.08, 0), (r1 - 0.20, w * fold), (r0 - 0.20, w * fold)]
                c.poly([(x + (math.cos(a) * r - math.sin(a) * q * half) * s, y + (math.sin(a) * r + math.cos(a) * q * half) * s) for r, q in m], lit * 1.30, 0.35)


def clover(k):
    c = Cell()
    if k < 6:
        trefoil(c, 0, 0, rng.uniform(0.72, 0.86), rng.uniform(0, 6.28))
    elif k == 6:
        trefoil(c, 0, 0, 0.80, 0.3, 4)
    elif k == 7:
        trefoil(c, 0.05, 0, 0.50, 1.0)
    else:
        for i in range(2 + (k - 8) // 2):
            a = rng.uniform(0, 6.28)
            r = rng.uniform(0.18, 0.44)
            trefoil(c, math.cos(a) * r, math.sin(a) * r, rng.uniform(0.26, 0.46), rng.uniform(0, 6.28))
    return c.done()


def flower(k):
    c = Cell()
    petals, width, reach, eye = [(13, 0.16, 0.86, 0.25), (17, 0.12, 0.84, 0.22), (11, 0.18, 0.66, 0.24), (5, 0.38, 0.72, 0.17), (5, 0.42, 0.62, 0.15), (5, 0.30, 0.74, 0.12), (6, 0.26, 0.80, 0.13), (0, 0, 0.6, 0)][k]
    if petals == 0:    # clover head
        for ring in range(6, 0, -1):
            for i in range(ring * 5):
                a = i * math.tau / (ring * 5) + ring
                r = ring * 0.11
                x, y = math.cos(a) * r, math.sin(a) * r
                c.line([(x * 0.6, y * 0.6), (x * 1.12, y * 1.12)], 0.05, rng.uniform(0.55, 0.95) - ring * 0.03)
        return c.done()
    order = list(range(petals))
    rng.shuffle(order)
    for i in order:
        a = i * math.tau / petals + rng.gauss(0, 0.05)
        r = reach * rng.uniform(0.86, 1.05)
        lit = rng.uniform(0.78, 1.0)
        pts = []
        for s in (1, -1):
            for j in range(11):
                t = j / 10 if s > 0 else 1 - j / 10
                w = width * math.sin(math.pi * min(t ** 1.3, 1.0) * 0.93 + 0.12) ** 0.8 * s
                pts.append((math.cos(a) * r * t - math.sin(a) * w, math.sin(a) * r * t + math.cos(a) * w))
        c.poly(pts, lit)
        c.line([(math.cos(a) * 0.2, math.sin(a) * 0.2), (math.cos(a) * r * 0.8, math.sin(a) * r * 0.8)], 0.012, lit * 0.8)
    q = [j * math.tau / 18 for j in range(18)]
    c.poly([(math.cos(j) * eye, math.sin(j) * eye) for j in q], 0.55, 1)
    c.poly([(-0.02 + math.cos(j) * eye * 0.6, -0.03 + math.sin(j) * eye * 0.6) for j in q], 0.78, 1)
    return c.done()


def pebble(k):
    """A lump cut by a few planes, lit from the upper left."""
    c = Cell()
    n = 48
    ph = [rng.uniform(0, 6.28) for _ in range(3)]
    sx, sy = rng.uniform(0.72, 0.88), rng.uniform(0.48, 0.80)

    def edge(a, s):
        r = 1 + 0.10 * math.sin(2 * a + ph[0]) + 0.07 * math.sin(3 * a + ph[1]) + 0.03 * math.sin(5 * a + ph[2])
        return math.cos(a) * sx * r * s, math.sin(a) * sy * r * s

    for i in range(12):     # shells from the rim to the crown
        t = i / 12
        s = 1 - t * 0.92
        ox, oy = -0.10 * t, -0.12 * t
        ring = []
        for j in range(n):
            x, y = edge(j * math.tau / n, s)
            ring.append((x * 0.98 + ox, y * 0.98 + oy))
        c.poly(ring, 0.26 + 0.50 * t ** 0.8)
    for _ in range(rng.randint(0, 1)):     # a vein or a crack
        a = rng.uniform(0, 6.28)
        x, y = edge(a, 0.7)
        u, v = edge(a + rng.uniform(2.2, 3.8), 0.6)
        c.line([(x, y), ((x + u) / 2 + rng.uniform(-0.1, 0.1), (y + v) / 2), (u, v)], 0.008, rng.choice((0.40, 0.76)), 0.5)
    return c.done()


KINDS = ["maple", "oak", "birch", "oval", "willow", "heart", "curl", "torn"]
cells = [leaf(KINDS[i % 8]) for i in range(24)] + [twig(i) for i in range(8)]
cells += [clover(i) for i in range(16)] + [flower(i) for i in range(8)] + [pebble(i) for i in range(8)]
sheet = Image.new("RGBA", (CELL * 8, CELL * 8), (128, 0, 0, 0))
for i, im in enumerate(cells):
    sheet.paste(im, (i % 8 * CELL, i // 8 * CELL))
sheet.save(OUT)
print("saved", os.path.normpath(OUT))
