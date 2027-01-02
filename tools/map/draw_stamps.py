"""Draws art/map/stamps.png: the small ink drawings of trees and ground that the map of the land beyond is strewn with
(scenes/ui/menus/ink_land.gdshader). One row a region, in BeyondWorldGen.Biome's order: four trees, four marks for open
ground. Red = ink, green = where it covers the paper, blue = how lit it is. Run: python3 tools/map/draw_stamps.py
"""
import math, random, sys
from PIL import Image, ImageDraw, ImageFilter
CELL, SS = 160, 4
S = CELL * SS
R = random.Random(7)


class Pen:
    def __init__(s):
        s.ink, s.cov, s.lit = (Image.new("L", (S, S), v) for v in (0, 0, 150))
        s.i, s.c, s.l = ImageDraw.Draw(s.ink), ImageDraw.Draw(s.cov), ImageDraw.Draw(s.lit)

    def p(s, x, y): return (x * S, y * S)      # 0..1, y down, the foot at y .94

    def line(s, pts, w=.016, taper=True, dark=255):
        """A pen stroke: pressed in the middle, thin at its ends, never quite steady."""
        out = []
        for a, b in zip(pts, pts[1:]):
            n = max(2, int(math.dist(a, b) * 260))
            out += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
        out.append(pts[-1])
        ph = R.random() * 9
        for k, (x, y) in enumerate(out):
            t = k / max(1, len(out) - 1)
            r = w * .5 * ((.35 + .65 * math.sin(math.pi * min(1, max(0, t)))) if taper else 1) * (.9 + .2 * math.sin(k * .11 + ph))
            j = .0022 * math.sin(k * .08 + ph * 2)
            X, Y = s.p(x + j, y - j)
            s.i.ellipse((X - r * S, Y - r * S, X + r * S, Y + r * S), fill=dark)

    def fill(s, pts, lit=170, edge=.016):
        q = [s.p(*a) for a in pts]
        s.c.polygon(q, fill=255); s.l.polygon(q, fill=lit); s.i.polygon(q, fill=0)
        if edge: s.line(list(pts) + [pts[0]], edge, False)

    def shade(s, pts, lit):
        s.l.polygon([s.p(*a) for a in pts], fill=lit)

    def done(s):
        o = [im.resize((CELL, CELL), Image.LANCZOS) for im in (s.ink, s.cov, s.lit)]
        return Image.merge("RGB", o)


def blob(cx, cy, rx, ry, lumps, deep=.10):
    """A leafy outline: lumps of foliage round an ellipse."""
    pts, ph = [], R.random() * 6
    for k in range(lumps * 12):
        a = math.tau * k / (lumps * 12)
        u = abs(math.sin(a * lumps / 2 + ph))
        r = 1 - deep + deep * 1.6 * u + .03 * math.sin(a * 3 + ph)
        pts.append((cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r))
    return pts


def leaves(p, cx, cy, rx, ry, n, w=.011):
    """Little curls of foliage, thickest away from the sun (it stands up on the left)."""
    for _ in range(n * 5):
        a, d = R.random() * math.tau, math.sqrt(R.random()) * .86
        x, y = cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d
        sh = (math.cos(a) * .75 + math.sin(a) * .65) * d
        if R.random() > .12 + max(0, sh) * 1.1: continue
        r = R.uniform(.018, .034)
        p.line([(x + math.cos(t) * r, y + math.sin(t) * r * .8) for t in [.2, .9, 1.6, 2.3, 2.9]], w)


def crown(p, cx, cy, rx, ry, lumps, curls, lit=205):
    o = blob(cx, cy, rx, ry, lumps)
    p.fill(o, lit, 0)
    for k in range(5):
        f = k / 5
        p.shade([(cx + (x - cx) * (1 - f * .55) + rx * .24 * (1 - f) * .9, cy + (y - cy) * (1 - f * .55) + ry * .26 * (1 - f) * .9) for x, y in o] if 0 else
                [(cx + rx * .30 + (x - cx) * (.95 - f * .25), cy + ry * .34 + (y - cy) * (.92 - f * .25)) for x, y in o], int(lit - 26 - f * 62))
    m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).polygon([p.p(*a) for a in o], fill=255)
    base = Image.new("L", (S, S), 150); base.paste(p.lit.filter(ImageFilter.GaussianBlur(S * .02)), (0, 0), m)
    p.lit = base; p.l = ImageDraw.Draw(p.lit)
    leaves(p, cx, cy, rx, ry, curls)
    p.line(o + [o[0]], .017, False)


def trunk(p, x, top, w=.03, lean=0., foot=.94):
    p.fill([(x - w, foot), (x - w * .6 + lean, top), (x + w * .6 + lean, top), (x + w * 1.1, foot)], 110, .013)
    for k in range(3): p.line([(x + w * (.2 + .25 * k), foot - .01), (x + w * (.1 + .2 * k) + lean * .6, top + .05)], .008)
    for d in (-1, 1): p.line([(x + d * w, foot), (x + d * w * 2.2, foot + .014)], .012)


def ground(p, x=.5, w=.16, y=.945):
    for k in range(5): p.line([(x + w * R.uniform(-.2, .5), y + k * .010), (x + w * R.uniform(.7, 1.3), y + k * .010 - .004)], .008, dark=170)


def oak(p, k):
    trunk(p, .5, .58, .032)
    if k % 2: crown(p, .5, .40, .36, .30, 9, 52)
    else:
        crown(p, .36, .47, .22, .18, 6, 20, 195); crown(p, .65, .46, .23, .19, 6, 26, 175); crown(p, .49, .32, .28, .22, 8, 34, 215)
    ground(p)


def conifer(p, k, snow=False, lean=0., tiers=5, wide=.30):
    trunk(p, .5, .78, .022)
    for t in range(tiers):
        f = t / (tiers - 1)
        y1 = .84 - f * .50; y0 = y1 - .26 + f * .05; w = wide * (1 - f * .68)
        cx = .5 + lean * f
        n = 6; low = []
        for i in range(n * 2 + 1):
            u = i / (n * 2)
            low.append((cx - w + 2 * w * u, y1 + (.035 if i % 2 else 0) - .03 * abs(u - .5) * 2 + R.uniform(-.006, .006)))
        top = (cx + lean * .2, y0)
        p.fill([top] + low, 235 if snow else 195, .014)
        p.shade([top, (cx + w * .1, y1)] + low[n + 1:], 165 if snow else 110)
        for i in range(5 if snow else 9):
            u = R.uniform(.12 if not snow else .45, 1)
            x = cx - w + 2 * w * u
            p.line([(x, y1 - .005), (cx + (x - cx) * .45, y1 - (y1 - y0) * R.uniform(.35, .6))], .010)
    ground(p)


def branches(p, x, y, a, l, w, depth, cov=True):
    x2, y2 = x + math.cos(a) * l, y + math.sin(a) * l
    if cov:
        n = (math.sin(a) * w * .6, -math.cos(a) * w * .6)
        p.c.line([p.p(x, y), p.p(x2, y2)], fill=255, width=int(w * S * 1.3))
    p.line([(x, y), ((x + x2) / 2 + R.uniform(-.01, .01), (y + y2) / 2), (x2, y2)], w, depth == 0)
    if depth:
        for d in ([-.55, .5] if R.random() < .7 else [-.7, -.05, .6]):
            branches(p, x2, y2, a + d * R.uniform(.7, 1.2), l * R.uniform(.62, .8), w * .6, depth - 1, cov)


def dead(p, k):
    branches(p, .5, .94, -math.pi / 2 + R.uniform(-.1, .1), .26, .052, 4)
    for d in (-1, 1): p.line([(.5, .92), (.5 + d * .08, .955)], .022)
    ground(p)


def cactus(p, k):
    def limb(pts, w):
        for a, b in zip(pts, pts[1:]): p.c.line([p.p(*a), p.p(*b)], fill=255, width=int(w * S)); p.l.line([p.p(*a), p.p(*b)], fill=190, width=int(w * S))
        for x, y in pts: X, Y = p.p(x, y); r = w * S / 2; p.c.ellipse((X - r, Y - r, X + r, Y + r), fill=255); p.l.ellipse((X - r, Y - r, X + r, Y + r), fill=190)
    arms = [[(.5, .94), (.5, .22)], [(.5, .62), (.30, .60), (.29, .38)], [(.5, .54), (.70, .52), (.71, .32)]][:3 if k % 2 == 0 else 2]
    for a in arms: limb(a, .115 if a is arms[0] else .085)
    edge = p.cov.filter(ImageFilter.GaussianBlur(3)); big = p.cov.filter(ImageFilter.MaxFilter(9)); small = p.cov.filter(ImageFilter.MinFilter(9))
    from PIL import ImageChops
    p.ink.paste(ImageChops.subtract(big, small)); p.i = ImageDraw.Draw(p.ink)
    for a in arms:
        for o in (.012, .03):
            p.line([(x + o, y) for x, y in a], .009)
    ground(p)


def hoodoo(p, k):
    w = .11; pts_l, pts_r = [], []
    for i in range(9):
        y = .94 - i * .085; ww = w * (1.5 - i * .10) * (1 + .22 * math.sin(i * 1.9 + k)) + (.05 if i >= 7 else 0)
        pts_l.append((.5 - ww, y)); pts_r.append((.5 + ww, y))
    p.fill(pts_l + pts_r[::-1], 205, .018)
    p.shade([(.53, .94)] + [(a[0], a[1]) for a in pts_r] + [(.53, .26)], 125)
    for i in range(1, 8): p.line([pts_l[i], (.5, pts_l[i][1] + .012), pts_r[i]], .010)
    for _ in range(16): y = R.uniform(.3, .9); p.line([(R.uniform(.52, .58), y), (R.uniform(.55, .6), y + .05)], .009)
    ground(p)


def willow(p, k):
    trunk(p, .5, .50, .036, .01)
    crown(p, .5, .38, .33, .22, 8, 24, 185)
    for i in range(24):
        x = .18 + .64 * i / 23 + R.uniform(-.01, .01); y = .38 + .10 * math.cos((x - .5) * 3); l = R.uniform(.22, .40)
        pts = [(x, y), (x + (x - .5) * .10, y + l * .5), (x + (x - .5) * .08, min(.9, y + l))]
        p.c.line([p.p(*a) for a in pts], fill=255, width=int(.024 * S)); p.line(pts, .013)
    ground(p)


def crystal(p, k):
    for dx, h, lean, w in [(-.19, .34, -.12, .06), (.20, .40, .13, .065), (-.07, .58, -.05, .07), (.08, .72, .04, .08)][(k % 2):]:
        b = .5 + dx; t = b + lean; y = .94 - h
        p.fill([(b - w, .94), (t - w * .9, y + .09), (t - w * .1, y), (t + w * .9, y + .12), (b + w, .94)], 235, .015)
        p.shade([(b + w * .1, .94), (t - w * .1, y), (t + w * .9, y + .12), (b + w, .94)], 140)
        p.line([(t - w * .1, y), (t + w * .05, y + .14), (b + w * .1, .94)], .012)
        for q in range(4): yy = y + .2 + q * .05; p.line([(t + w * .2, yy), (t + w * .75, yy - .03)], .008)
    ground(p)


def pine(p, k):
    l = [.10, -.08, .16, .04][k]
    p.line([(.5, .94), (.5 + l * .4, .6), (.5 + l, .24)], .036, False); p.c.line([p.p(.5, .94), p.p(.5 + l * .4, .6), p.p(.5 + l, .24)], fill=255, width=int(.05 * S))
    for f, w in [(.35, .20), (.62, .25), (.88, .22), (1.05, .15)]:
        x, y = .5 + l * f + (.06 if int(f * 100) % 2 else -.03), .94 - .70 * f
        crown(p, x, y, w, .075, 7, 10, 195)
    ground(p)


def birch(p, k):
    for x, h in ([(.36, .5), (.62, .42), (.49, .56)] if k % 2 else [(.5, .6)]):
        trunk(p, x, .94 - h, .016)
        for q in range(5): y = .90 - q * .07; p.line([(x - .012, y), (x + .006, y)], .010)
        s = .8 if k % 2 else 1.25
        crown(p, x, .94 - h - .05 * s, .17 * s, .22 * s, 8, 22, 205)
    ground(p)


def salt(p, k):
    for dx, h, w in [(-.2, .28, .10), (.2, .36, .11), (0, .62, .13)][k % 2:]:
        b = .5 + dx
        p.fill([(b - w, .94), (b - w * .6, .94 - h * .5), (b - w * .2, .94 - h), (b + w * .25, .94 - h * .9), (b + w * .6, .94 - h * .4), (b + w, .94)], 245, .014)
        p.shade([(b + w * .1, .94), (b, .94 - h * .7), (b + w * .25, .94 - h * .9), (b + w * .6, .94 - h * .4), (b + w, .94)], 170)
        for q in range(5): y = .9 - q * h * .15; p.line([(b + w * .1, y), (b + w * .6, y - .03)], .008)
    ground(p)


def mushroom(p, k):
    for x, h, w in ([(.34, .38, .17), (.62, .62, .27)] if k % 2 else [(.5, .64, .36)]):
        y = .94 - h
        p.fill([(x - .035, .94), (x - .025, y), (x + .025, y), (x + .045, .94)], 210, .014)
        for q in range(3): p.line([(x + .005 + q * .01, .92), (x + .005 + q * .008, y + .06)], .008)
        cap = [(x + math.cos(a) * w, y + .03 + math.sin(a) * w * (.78 if math.sin(a) < 0 else .18)) for a in [math.tau * i / 48 for i in range(48)]]
        p.fill(cap, 190, .018)
        p.shade([(x + w * .25 + (a - x) * .7, y + .02 + (b - y) * .72) for a, b in cap], 120)
        for q in range(9): u = -0.85 + q * .21; p.line([(x + u * w, y + .05), (x + u * w * .5, y + .075)], .009)
        for _ in range(6): a = R.uniform(3.5, 5.9); d = R.uniform(.3, .75); r = .018; cx, cy = x + math.cos(a) * w * d, y + math.sin(a) * w * d * .75; p.line([(cx + math.cos(t) * r, cy + math.sin(t) * r * .7) for t in [i * .7 for i in range(10)]], .009, False)
    ground(p)


def bush(p, k):
    crown(p, .5, .76, .30 + .03 * k, .17, 9, 30, 190); ground(p)


def boulders(p, k, n=3):
    for dx, w, h in [(-.2, .15, .2), (.18, .18, .26), (0, .2, .36)][-n:]:
        b = .5 + dx
        p.fill([(b - w, .93), (b - w * .9, .93 - h * .5), (b - w * .3, .93 - h), (b + w * .35, .93 - h * .85), (b + w * .95, .93 - h * .4), (b + w, .93)], 215, .016)
        p.shade([(b + w * .05, .93), (b + w * .1, .93 - h * .6), (b + w * .35, .93 - h * .85), (b + w * .95, .93 - h * .4), (b + w, .93)], 130)
        for q in range(6): x = b + w * R.uniform(.15, .8); p.line([(x, .92), (x - .03, .92 - h * R.uniform(.2, .45))], .009)
    ground(p)


# --- open ground ---
def tuft(p, k, tall=.2, n=9, cx=.5):
    for i in range(n):
        u = (i / (n - 1) - .5) * 2
        p.line([(cx + u * .10, .9), (cx + u * .16, .9 - tall * .6), (cx + u * .26, .9 - tall * (1 - abs(u) * .45))], .016)


def tufts(p, k, tall=.2):
    for cx, n in [(.3, 6), (.68, 8)][k % 2:]: tuft(p, k, tall * R.uniform(.8, 1.2), n, cx)


def stones(p, k):
    for _ in range(4):
        x, y, r = R.uniform(.2, .8), R.uniform(.6, .9), R.uniform(.035, .075)
        p.fill([(x + math.cos(a) * r * (1 + .15 * math.sin(a * 3)), y + math.sin(a) * r * .65) for a in [i * .5 for i in range(13)]], 215, .014)
        for q in range(3): p.line([(x + r * (.1 + q * .25), y + r * .5), (x + r * (.3 + q * .2), y - r * .1)], .008)


def flowers(p, k):
    for _ in range(6):
        x, y = R.uniform(.2, .8), R.uniform(.45, .7)
        p.line([(x, .92 - R.uniform(0, .15)), (x + .01, y)], .010)
        for a in range(5): p.line([(x, y), (x + math.cos(a * 1.257) * .035, y + math.sin(a * 1.257) * .03)], .015)


def reeds(p, k):
    for _ in range(11):
        x = R.uniform(.25, .75); h = R.uniform(.3, .6); b = R.uniform(-.06, .06)
        p.line([(x, .92), (x + b * .4, .92 - h * .6), (x + b, .92 - h)], .012)
        if R.random() < .45: p.line([(x + b, .92 - h), (x + b * 1.05, .92 - h - .07)], .034, False)


def dunes(p, k):
    for q in range(3):
        y = .55 + q * .14; x = R.uniform(.1, .25)
        p.line([(x, y), (x + .18, y - .05), (x + .36, y - .035), (x + .55, y + .02)], .013)


def cracks(p, k):
    branches(p, .2, .75, -.1, .22, .018, 2, False); branches(p, .55, .62, .6, .15, .014, 1, False)


def bones(p, k):
    for q in range(5): x = .3 + q * .09; p.line([(x, .88), (x - .02, .74), (x + .03, .64 - .03 * math.sin(q))], .016)
    p.line([(.25, .88), (.75, .86)], .018)


def fern(p, k):
    for a in (-2.5, -2.0, -1.57, -1.1, -.6):
        pts = [(.5 + math.cos(a) * .3 * t, .9 + math.sin(a) * .34 * t + .10 * t * t) for t in (0, .33, .66, 1)]
        p.line(pts, .012)
        for x, y in pts[1:3]: p.line([(x - .025, y - .01), (x, y), (x + .025, y - .01)], .010)


ROWS = [
    ([oak] * 4, [tufts, flowers, tufts, stones]),
    ([conifer, oak, conifer, conifer], [fern, tufts, fern, stones]),
    ([lambda p, k: conifer(p, k, True)] * 4, [stones, tufts, stones, cracks]),
    ([cactus, hoodoo, cactus, hoodoo], [dunes, stones, bones, tufts]),
    ([willow, dead, willow, willow], [reeds, reeds, tufts, reeds]),
    ([dead, dead, lambda p, k: boulders(p, k), dead], [cracks, stones, cracks, bones]),
    ([crystal] * 4, [tufts, stones, flowers, stones]),
    ([pine, pine, pine, lambda p, k: boulders(p, k)], [stones, tufts, stones, tufts]),
    ([birch] * 4, [fern, tufts, flowers, stones]),
    ([salt] * 4, [cracks, dunes, cracks, stones]),
    ([mushroom] * 4, [fern, stones, flowers, tufts]),
    ([bush, pine, bush, lambda p, k: boulders(p, k)], [reeds, tufts, stones, tufts]),
]
sheet = Image.new("RGB", (CELL * 8, CELL * 12), (0, 0, 150))
for j, (trees, marks) in enumerate(ROWS):
    for i, f in enumerate(trees + marks):
        p = Pen(); f(p, i % 4); sheet.paste(p.done(), (i * CELL, j * CELL))
sheet.save("art/map/stamps.png", optimize=True)
if len(sys.argv) > 1:      # a look at them on paper
    import numpy as np
    a = np.asarray(sheet).astype(float) / 255
    paper = np.array([.86, .78, .62]); c = paper * (.45 + .75 * a[..., 2:3])
    c = paper * (1 - a[..., 1:2]) + c * a[..., 1:2]; c = c * (1 - a[..., :1]) + np.array([.2, .13, .1]) * a[..., :1]
    Image.fromarray((c.clip(0, 1) * 255).astype("uint8")).save(sys.argv[1])
