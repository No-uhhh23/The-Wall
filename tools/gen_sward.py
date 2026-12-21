"""Paints art/textures/turf/sward.png: lawn seen from above, for the ground
between the real blades (turf_paint.gdshaderinc, tp_sward).

Thousands of curved, tapered blades laid over each other from the soil up, on
a tile that wraps. R = light (dark gaps, lit tips, one half of each blade
lighter), G = height, B = a random number per blade, which the shader turns
into that blade's own green or straw. Run: python3 tools/gen_sward.py
"""
import math
import os
import random

from PIL import Image, ImageDraw

SIZE = 1024         # pixels; the shader spreads them over 2.3 m
SS = 2              # drawn this much larger, then shrunk
N = SIZE * SS
M = N / 1.7         # pixels per metre as painted (a little small, see TP_SWARD_SIZE)
OUT = os.path.join(os.path.dirname(__file__), "..", "art", "textures", "turf", "sward.png")

rng = random.Random(41)
img = Image.new("RGB", (N, N), (30, 0, 128))
draw = ImageDraw.Draw(img)


def blade(x, y, yaw, length, half, bend, level, tone, fold):
    """One blade: quads along a bent spine, a light and a dark half."""
    rows = 7
    pts = []
    for i in range(rows + 1):
        t = i / rows
        a = yaw + bend * t
        if i:
            x += math.cos(a) * length / rows
            y += math.sin(a) * length / rows
        w = half * (0.75 + 0.6 * t - 1.35 * t ** 3) if t < 1 else 0.0
        pts.append((x, y, -math.sin(a) * w, math.cos(a) * w, t))
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    for ox in (-N, 0, N):
        if max(xs) + ox < -40 or min(xs) + ox > N + 40:
            continue
        for oy in (-N, 0, N):
            if max(ys) + oy < -40 or min(ys) + oy > N + 40:
                continue
            # its shade on what lies below
            if level > 0.25:
                d = half * 0.7
                spine = [(p[0] + ox + p[2] + d, p[1] + oy + p[3] + d) for p in pts]
                spine += [(p[0] + ox - p[2] + d, p[1] + oy - p[3] + d) for p in reversed(pts)]
                draw.polygon(spine, fill=(int(18 + 70 * level), int(200 * level), int(tone * 255)))
            for a, b in zip(pts, pts[1:]):
                for s in (-1, 1):
                    lit = (0.24 + 0.52 * level) * (0.72 + 0.42 * a[4]) * (1.0 + s * fold)
                    c = (int(min(lit, 1.0) * 255), int((0.15 + 0.8 * level) * (0.75 + 0.25 * a[4]) * 255), int(tone * 255))
                    draw.polygon([(a[0] + ox, a[1] + oy), (a[0] + ox + s * a[2], a[1] + oy + s * a[3]),
                                  (b[0] + ox + s * b[2], b[1] + oy + s * b[3]), (b[0] + ox, b[1] + oy)], fill=c)


COUNT = 10500
# Tufts give a direction to the blades round them, so it lies in swirls.
tufts = [(rng.random() * N, rng.random() * N, rng.random() * math.tau) for _ in range(90)]
for k in range(COUNT):
    level = k / COUNT
    x, y = rng.random() * N, rng.random() * N
    if rng.random() < 0.55:
        def off(t):
            return ((x - t[0] + N / 2) % N - N / 2, (y - t[1] + N / 2) % N - N / 2)
        tuft = min(tufts, key=lambda t: math.hypot(*off(t)))
        o = off(tuft)
        yaw = math.atan2(o[1], o[0]) + rng.gauss(0, 0.55)
    else:
        yaw = rng.random() * math.tau
    kind = rng.random()
    if kind < 0.58:      # fine
        length, half = rng.uniform(0.07, 0.17), rng.uniform(0.0016, 0.0030)
    elif kind < 0.93:    # broad
        length, half = rng.uniform(0.08, 0.20), rng.uniform(0.0030, 0.0050)
    else:                # short and stubby
        length, half = rng.uniform(0.03, 0.07), rng.uniform(0.0035, 0.0060)
    blade(x, y, yaw, length * M, half * M, rng.gauss(0, 0.75), level, rng.random(), rng.uniform(0.04, 0.2))

img = img.resize((SIZE, SIZE), Image.LANCZOS)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT)
print("saved", os.path.normpath(OUT))
