# Procedural tileable leaf-canopy and pine-needle textures (albedo neutral, mean ~0.5,
# meant to be multiplied by a tint), with height, normal and roughness.
import sys, math, random
from PIL import Image, ImageDraw, ImageFilter
N = 1024
out = sys.argv[1]

def wrap_draw(fn, x, y, r):
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            if -r < x + ox < N + r and -r < y + oy < N + r:
                fn(x + ox, y + oy)

def normals(h, strength):
    px = h.load(); w = N
    nimg = Image.new("RGB", (N, N)); npx = nimg.load()
    for y in range(N):
        for x in range(N):
            dx = (px[(x + 1) % w, y] - px[(x - 1) % w, y]) / 255.0 * strength
            dy = (px[x, (y + 1) % w] - px[x, (y - 1) % w]) / 255.0 * strength
            # OpenGL: green = up in image (-y)
            nx, ny, nz = -dx, dy, 1.0
            l = math.sqrt(nx * nx + ny * ny + nz * nz)
            npx[x, y] = (int((nx / l * 0.5 + 0.5) * 255), int((ny / l * 0.5 + 0.5) * 255), int((nz / l * 0.5 + 0.5) * 255))
    return nimg

def leaves(seed, count, lmin, lmax, round_ness):
    rnd = random.Random(seed)
    col = Image.new("RGB", (N, N), (38, 40, 34)); hgt = Image.new("L", (N, N), 0)
    dc = ImageDraw.Draw(col); dh = ImageDraw.Draw(hgt)
    for i in range(count):
        x, y = rnd.uniform(0, N), rnd.uniform(0, N)
        L = rnd.uniform(lmin, lmax); W = L * rnd.uniform(round_ness * 0.8, round_ness * 1.2)
        a = rnd.uniform(0, math.tau)
        ca, sa = math.cos(a), math.sin(a)
        base_h = 40 + 200 * i / count
        lum = rnd.uniform(0.38, 0.72)
        hue = rnd.uniform(-1, 1)
        # neutral grey with a slight warm (yellow) or cool (blue-green) cast
        r = lum * (1 + 0.10 * hue); g = lum * (1 + 0.03 * hue); b = lum * (1 - 0.14 * hue)
        pts = []
        for k in range(14):
            t = k / 13 * math.pi
            u = -math.cos(t) * L * 0.5
            v = math.sin(t) * W * 0.5 * (math.sin(t) ** 0.3)
            pts.append((u, v))
        pts += [(u, -v) for (u, v) in reversed(pts[1:-1])]
        def draw(cx, cy):
            poly = [(cx + u * ca - v * sa, cy + u * sa + v * ca) for (u, v) in pts]
            # two-tone: darker half toward the base
            dc.polygon(poly, fill=(int(255 * r), int(255 * g), int(255 * b)))
            dh.polygon(poly, fill=int(base_h))
            # lighter tip half
            tip = [(cx + u * ca - v * sa, cy + u * sa + v * ca) for (u, v) in pts if u > 0]
            if len(tip) > 2:
                dc.polygon(tip, fill=(int(255 * min(r * 1.12, 1)), int(255 * min(g * 1.12, 1)), int(255 * min(b * 1.1, 1))))
            # midrib
            dc.line([(cx - L * 0.45 * ca, cy - L * 0.45 * sa), (cx + L * 0.45 * ca, cy + L * 0.45 * sa)],
                    fill=(int(255 * r * 0.78), int(255 * g * 0.8), int(255 * b * 0.8)), width=1)
            dh.line([(cx - L * 0.45 * ca, cy - L * 0.45 * sa), (cx + L * 0.45 * ca, cy + L * 0.45 * sa)], fill=int(min(base_h + 14, 255)), width=2)
        wrap_draw(draw, x, y, L)
    hgt = hgt.filter(ImageFilter.GaussianBlur(1.2))
    return col, hgt

def needles(seed, clumps):
    rnd = random.Random(seed)
    col = Image.new("RGB", (N, N), (30, 32, 30)); hgt = Image.new("L", (N, N), 0)
    dc = ImageDraw.Draw(col); dh = ImageDraw.Draw(hgt)
    for i in range(clumps):
        x, y = rnd.uniform(0, N), rnd.uniform(0, N)
        base_h = 40 + 200 * i / clumps
        a0 = math.pi * 0.5 + rnd.uniform(-0.9, 0.9)   # mostly hanging down
        lum = rnd.uniform(0.35, 0.65); hue = rnd.uniform(-1, 1)
        for k in range(rnd.randint(16, 28)):
            a = a0 + rnd.uniform(-0.8, 0.8); L = rnd.uniform(18, 34)
            l2 = lum * rnd.uniform(0.85, 1.2)
            r = l2 * (1 + 0.06 * hue); g = l2 * (1 + 0.04 * hue); b = l2 * (1 - 0.1 * hue)
            sx, sy = x + rnd.uniform(-4, 4), y + rnd.uniform(-4, 4)
            def draw(cx, cy):
                e = (cx + math.cos(a) * L, cy + math.sin(a) * L)
                dc.line([(cx, cy), e], fill=(int(255 * min(r, 1)), int(255 * min(g, 1)), int(255 * min(b, 1))), width=2)
                dh.line([(cx, cy), e], fill=int(base_h), width=3)
            wrap_draw(draw, sx, sy, 40)
    hgt = hgt.filter(ImageFilter.GaussianBlur(0.8))
    return col, hgt

for name, (col, hgt) in {"broadleaf": leaves(5, 5200, 22, 44, 0.5), "needles": needles(9, 2600)}.items():
    n = normals(hgt, 6.0)
    rough = hgt.point(lambda v: int(255 * (0.95 - 0.35 * v / 255)))
    col.save(f"{out}/{name}_albedo.png"); hgt.save(f"{out}/{name}_height.png")
    n.save(f"{out}/{name}_normal.png"); rough.save(f"{out}/{name}_rough.png")
    print(name, "done")
