"""The twenty gates in the cave (Noah, Dec 31): each a round-headed way hewn into the
standing rock, with a worked band round it that has the name of the land it leads to cut
into it, and that land's sign on one foot. Old, dirty, chipped, nowhere flat or true.

sheet() models one gate as one skin of rock: out of the dark of its passage, round the worn
edge, over the band and out until it sinks under the cave's own rock (field.field leaves
room for it). paint() draws what is too fine for the points, one picture for each gate:
slope of the stone (RG), hollow or edge (B), dirt (A). The last picture, for the
passages, is plain pick work and tiles.

    python3 tools/cave/gates.py [door ...]      writes art/cave/gates.webp (needs /tmp/cave/plan.json)
"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from numba import njit, prange
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
import field as F

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
HW, SPRING = 2.3, 3.7                    # half width of the way, where its round head starts (CarvedDoorway)
WIDE, HIGH, LOW = 10.24, 8.96, -.4         # metres in one picture, and its foot
PX, PY = 1280, 1120
IN, OUT_ = .34, 1.62                     # the band the name stands in (metres out from the edge)
NAME_R = HW + .98
DEEP = 11.


# ------------------------------------------------------------------ signs

def circle(x, y, r, a=0, b=360, n=40): t = np.radians(np.linspace(a, b, n)); return [(x + math.cos(q) * r, y + math.sin(q) * r) for q in t]
def flip(L): return L + [[(-x, y) for x, y in l] for l in L]
def eye(y=0, w=.95, h=.5): return [[(-w * math.cos(t), y + s * h * math.sin(t)) for t in np.linspace(0, math.pi, 24)] for s in (1, -1)]
def wave(y, n=3, a=.09): return [(x, y + a * math.sin(x * math.pi * n)) for x in np.linspace(-.9, .9, 50)]
def turn(L, k): return [[(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)) for x, y in l] for a in np.arange(k) / k * 2 * math.pi for l in L]


SIGNS = {      # lines in a square of -1..1, y up
    'glasswind_steppe': eye() + [circle(0, 0, .2), circle(0, 0, .42)] + [[(x, .62), (x * 1.25, .92)] for x in (-.5, 0, .5)],
    'stonehorn_rise': flip([[(.1, -.7), (.12, 0), (.35, .3)] + circle(.5, .05, .38, 110, -200)]) + [[(-.1, -.7), (.1, -.7)]],
    'frostpeak_ledge': [[(-.95, -.7), (-.35, .5), (-.08, .02), (.25, .85), (.95, -.7), (-.95, -.7)], [(-.52, .16), (-.3, .02), (-.18, .2)], [(-.02, .3), (.2, .4), (.42, .28), (.55, .2)]],
    'verdant_gate': [[(0, -.95), (0, .8)]] + flip([[(0, y), (.3, y + .1), (.55, y + .38), (.25, y + .32), (0, y)] for y in (-.6, -.2, .2)]) + [[(0, .5), (.12, .75), (0, .98), (-.12, .75), (0, .5)]],
    'amber_meadow': turn([[(0, .3), (.2, .6), (0, .95), (-.2, .6), (0, .3)]], 6) + [circle(0, 0, .22)],
    'southmarch_fields': [[(0, -.95), (0, .3)]] + flip([[(0, y), (.26, y + .2), (.2, y + .42), (0, y + .22)] for y in (-.3, -.05, .2, .45)]) + [[(-.8, -.95), (.8, -.95)]],
    'deepwood_hollow': [[(0, -.9), (0, .95)]] + flip([[(0, y), (w, y - .32)] for y, w in ((.85, .28), (.5, .45), (.12, .62), (-.25, .8))]),
    'old_root_grove': [[(0, .95), (0, -.1)]] + flip([[(0, .3), (.3, .55), (.6, .6)], [(0, -.1), (.2, -.4), (.15, -.9)], [(0, -.1), (.45, -.35), (.55, -.85)], [(0, -.05), (.65, -.15), (.95, -.55)], [(0, .6), (.25, .9)]]),
    'mirefen_shallows': [[(x, -.9), (x + b, .5)] for x, b in ((-.3, -.15), (.05, .02), (.4, .2))] + [[(x + d, .5), (x + d, .9)] for x in (-.45, .07, .6) for d in (-.06, .06)] + [wave(-.72, 2)],
    'sunken_fen': [circle(0, .2, .5, 200, 520), wave(-.25), wave(-.52), wave(-.8)],
    'sunscar_mesa': [circle(0, 0, .36)] + turn([[(0, .5), (0, .95)]], 12),
    'redrock_canyon': flip([[(.92, -.8), (.8, .15), (.45, .62), (0, .72)], [(.42, -.8), (.45, -.2), (.25, .18), (0, .26)]]) + [[(-.98, -.8), (-.35, -.8)], [(.35, -.8), (.98, -.8)]],
    'ashen_verge': [[(0, -.9), (-.5, -.6), (-.62, -.1), (-.3, .3), (-.28, .75), (.05, .4), (.12, .95), (.42, .45), (.6, 0), (.48, -.6), (0, -.9)], [(0, -.65), (-.2, -.35), (0, .05), (.2, -.35), (0, -.65)]],
    'cinder_hollow': flip([[(0, .55), (.42, .45), (.5, .05), (.3, -.25), (.24, -.75), (0, -.8)], circle(.21, .08, .13), [(.42, .45), (.75, .65), (.8, .98)]]) + [[(0, -.12), (.06, -.28), (-.06, -.28), (0, -.12)]],
    'shimmer_glade': [[(0, .98), (.32, .3), (.2, -.9), (-.2, -.9), (-.32, .3), (0, .98)], [(-.32, .3), (0, .12), (.32, .3)], [(0, .12), (0, -.9)]] + flip([[(.4, -.1), (.7, .3), (.85, -.2), (.6, -.9), (.3, -.9)]]),
    'highcrag_pass': flip([[(.95, -.8), (.55, .5), (.4, .3), (.12, -.8)]]) + [circle(0, .62, .2)],
    'everfall': [[(0, -.98), (0, -.4)], [(0, -.4), (.55, -.5), (.45, -.2), (.95, .1), (.7, .2), (.72, .5), (.38, .35), (.25, .5), (0, .95), (-.25, .5), (-.38, .35), (-.72, .5), (-.7, .2), (-.95, .1), (-.45, -.2), (-.55, -.5), (0, -.4)], [(0, -.4), (0, .5)], [(0, -.2), (.42, .12)], [(0, -.2), (-.42, .12)]],
    'saltmirror': [[(-.95, 0), (.95, 0)], [(-.6, .08), (0, .9), (.6, .08)], [(-.2, .08), (0, .9), (.2, .08)], [(-.6, -.08), (0, -.9), (.6, -.08)], [(-.2, -.08), (0, -.9), (.2, -.08)]],
    'nightfold': [circle(0, 0, .85, 50, 310), [(.55, .65), (.12, .3), (.12, -.3), (.55, -.65)]] + [turn([[(0, .13), (0, -.13)]], 1)[0]] + [[(.6 + x, y), (.6 - x, -y)] for x, y in ((.14, 0), (0, .14), (.1, .1), (-.1, .1))],
    'wreckers_shore': [[(-.8, -.15), (-.55, -.55), (.45, -.55), (.85, 0), (-.8, -.15)], [(-.1, -.1), (.12, .9)], [(-.02, .3), (.5, .15)], [(.12, .9), (.55, .2)], wave(-.8)],
}
SIGNS['nightfold'].pop(2)


# ------------------------------------------------------------------ the fine work, as pictures

def noise(shape, cell, seed, octaves=4, stretch=(1, 1)):
    """Smooth noise about -1..1, cell in pixels."""
    r = np.random.default_rng(seed); out = np.zeros(shape); a = 1.
    for _ in range(octaves):
        n = [max(int(shape[i] / cell / stretch[i]) + 5, 5) for i in (0, 1)]; g = r.random(n) * 2 - 1; y = np.linspace(1, 1 + shape[0] / cell / stretch[0], shape[0]); x = np.linspace(1, 1 + shape[1] / cell / stretch[1], shape[1])
        out += a * nd.map_coordinates(g, np.meshgrid(np.minimum(y, n[0] - 2), np.minimum(x, n[1] - 2), indexing='ij'), order=3, mode='nearest'); a *= .5; cell = max(cell / 2, 1.5)
    return out / 1.6


def picks(shape, ppm, seed, wrap=False):
    """The marks of the pick: short slanting strokes in ragged rows, no two the same."""
    r = np.random.default_rng(seed); h = np.zeros(shape); n = int(shape[0] * shape[1] / ppm ** 2 * 46); lean = r.uniform(.5, .8)
    for _ in range(n):
        x, y = r.random() * shape[1], r.random() * shape[0]; a = lean + r.normal() * .22; ln = r.uniform(.07, .2) * ppm; w = r.uniform(.010, .022) * ppm; d = r.uniform(.004, .013); m = int(ln / 2 + w * 3) + 2; yy, xx = np.mgrid[-m:m + 1, -m:m + 1]
        u = xx * math.cos(a) + yy * math.sin(a); v = -xx * math.sin(a) + yy * math.cos(a); t = np.clip(1 - np.abs(u) / (ln / 2), 0, 1) ** .5; g = d * t * np.clip(1 - np.abs(v) / (w * 1.6), 0, 1); iy, ix = int(y) + yy, int(x) + xx
        if wrap: np.maximum.at(h, (iy % shape[0], ix % shape[1]), g)
        else: ok = (iy >= 0) & (iy < shape[0]) & (ix >= 0) & (ix < shape[1]); np.maximum.at(h, (iy[ok], ix[ok]), g[ok])
    return -h


def strokes(shape, ppm, L, wrap=False):
    """Cuts of a chisel, each (x, y, angle, length, width, depth) in metres but the angle: steep on one side, running out at the end."""
    h = np.zeros(shape, np.float32)
    for x, y, a, ln, w, d in L:
        x, y, ln, w = x * ppm, y * ppm, ln * ppm, w * ppm; m = int(ln / 2 + w * 2) + 2; yy, xx = np.mgrid[-m:m + 1, -m:m + 1]; u = (xx * math.cos(a) + yy * math.sin(a)) / (ln / 2); v = (-xx * math.sin(a) + yy * math.cos(a)) / w - .18 * u * u
        t = np.clip((1 - np.abs(u)) * np.where(u < 0, 6, 1.6), 0, 1); g = (d * t * np.clip(np.where(v < 0, 1 + v / .45, 1 - v), 0, 1)).astype(np.float32); iy, ix = int(y) + yy, int(x) + xx
        if wrap: np.maximum.at(h, (iy % shape[0], ix % shape[1]), g)
        else: ok = (iy >= 0) & (iy < shape[0]) & (ix >= 0) & (ix < shape[1]); np.maximum.at(h, (iy[ok], ix[ok]), g[ok])
    return -h


def dressed(r):
    """How a mason went round the arch: courses of slanting cuts side by side, now one way, now the other. Metres, in the picture."""
    L = []; way = math.pi * HW; total = 2 * (SPRING + .4) + way
    for e0, e1, gap, d in ((.42, .80, .078, .009), (.80, 1.20, .082, .009), (1.20, 1.56, .078, .009), (1.98, 2.45, .11, .016), (2.40, 2.95, .13, .019)):
        t = 0.; lean = r.choice([-1, 1]) * r.uniform(.45, .75); run = 0
        while t < total * (1 + (e0 + e1) / 2 / HW * .62):
            k = t / (1 + (e0 + e1) / 2 / HW * .62); t += gap * r.uniform(.75, 1.35); run -= 1
            if run < 0: run = int(r.integers(7, 22)); lean = math.copysign(r.uniform(.4, .8), -lean); skip = r.random() < .2
            if skip: continue
            e = HW + (e0 + e1) / 2 + r.normal() * .03
            if k < SPRING + .4: x, y, a = -e, k - .4, 0.
            elif k > SPRING + .4 + way: x, y, a = e, total - k - .4, 0.
            else: q = math.pi - (k - SPRING - .4) / HW; x, y, a = math.cos(q) * e, SPRING + math.sin(q) * e, -q
            L.append((x + WIDE / 2, HIGH + LOW - y, a + lean + r.normal() * .09, (e1 - e0) * r.uniform(.9, 1.35), gap * r.uniform(.5, .72), d * r.uniform(.5, 1.3)))
    return L


def cracks(shape, ppm, seed, n):
    """Long splits that wander down the face and branch: their depth."""
    r = np.random.default_rng(seed); im = Image.new('L', shape[::-1]); d = ImageDraw.Draw(im)
    def run(x, y, a, ln, w):
        while ln > 0 and w > .4:
            a += r.normal() * .32; s = r.uniform(.05, .16) * ppm; x2, y2 = x + math.cos(a) * s, y + math.sin(a) * s; d.line([(x, y), (x2, y2)], fill=255, width=max(int(w), 1)); x, y = x2, y2; ln -= s; w *= .985
            if r.random() < .05: run(x, y, a + r.choice([-1, 1]) * r.uniform(.5, 1.1), ln * .45, w * .7)
    for _ in range(n): run(r.uniform(.2, .8) * shape[1], r.uniform(.05, .5) * shape[0], math.pi / 2 + r.normal() * .5, r.uniform(1.5, 5.) * ppm, r.uniform(.012, .03) * ppm)
    m = np.asarray(im) > 127; return np.minimum(nd.distance_transform_edt(m) / ppm * 2.5, .05) + .012 * nd.gaussian_filter(m.astype(float), .02 * ppm)


def letters(name, S):
    """The name bent round the arch, as a mask."""
    W, H = PX * S, PY * S; ppm = W / WIDE; em = 400; font = ImageFont.truetype(ROOT + '/scenes/ui/fonts/Cinzel-Bold.ttf', em); caps = font.getbbox('H'); ch = caps[3] - caps[1]
    adv = [font.getlength(c) if c != ' ' else em * .34 for c in name]; gap = .10 * em; total = sum(adv) + gap * (len(name) - 1)
    cap = min(.66, 2 * math.radians(80) * NAME_R / (total / ch)); k = cap * ppm / ch; out = np.zeros((H, W), np.float32); at = -total / 2; r = np.random.default_rng(sum(map(ord, name)))
    for c, a in zip(name, adv):
        mid = at + a / 2; at += a + gap
        if c == ' ': continue
        th = mid * k / ppm / NAME_R + r.normal() * .006; g = Image.new('L', (em * 2, em * 2)); ImageDraw.Draw(g).text((em, em), c, font=font, fill=255, anchor='mm' if c != "'" else 'mb', stroke_width=15)      # (cut by hand: each a little off)
        q = k * (1 + r.normal() * .025); rr = NAME_R + r.normal() * .012; cx, cy = W / 2 + math.sin(th) * rr * ppm, H - (SPRING - LOW + math.cos(th) * rr) * ppm; t = th + r.normal() * .02; co, si = math.cos(t) / q, math.sin(t) / q; x0, y0, x1, y1 = [int(v) for v in (cx - cap * ppm, cy - cap * ppm, cx + cap * ppm, cy + cap * ppm)]
        bb = font.getbbox(c, anchor='mm'); oy = em + (font.getbbox('H', anchor='mm')[1] + font.getbbox('H', anchor='mm')[3]) / 2
        P = g.transform((x1 - x0, y1 - y0), Image.AFFINE, (co, si, em + co * (x0 - cx) + si * (y0 - cy), -si, co, oy - si * (x0 - cx) + co * (y0 - cy)), Image.BICUBIC); s = out[y0:y1, x0:x1]; np.maximum(s, np.asarray(P, np.float32)[:s.shape[0], :s.shape[1]] / 255, out=s)
    return out


def sign(key, S, side):
    W, H = PX * S, PY * S; ppm = W / WIDE; im = Image.new('L', (W, H)); d = ImageDraw.Draw(im); cx, cy = W / 2 + side * (HW + .98) * ppm, H - (1.80 - LOW) * ppm; k = .37 * ppm
    for l in SIGNS[key]:
        q = [(cx + x * k, cy - y * k) for x, y in l]; w = int(.064 * ppm); d.line(q, fill=255, width=w, joint='curve')
        for x, y in (q[0], q[-1]): d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)
    return np.asarray(im, np.float32) / 255


def cut(mask, ppm, seed, slope, deepest, ragged):
    """A V cut where the mask is, its edges gone ragged."""
    m = nd.gaussian_filter(mask, .006 * ppm) + ragged * noise(mask.shape, .07 * ppm, seed, 3); m = m > .5; return np.minimum(nd.distance_transform_edt(m) / ppm * slope, deepest), m


def keeper(x, y, r, tablet):
    """One of the two who stand in the jambs: height over the ground of their niche, in metres. x, y from the foot of the figure.
    Hooded, crowned, antlered or helmed; on one side with the land's sign on a round tablet, on the other with a sword, staff or lamp."""
    lump = lambda X, Y, rx, ry, z, p=.5: z * np.clip(1 - (X / rx) ** 2 - (Y / ry) ** 2, 0, 1) ** p
    def limb(a, b, ra, rb, z): a, b = np.array(a), np.array(b); d = b - a; t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / (d @ d), 0, 1); q = np.hypot(x - a[0] - t * d[0], y - a[1] - t * d[1]) / (ra + (rb - ra) * t); return np.where(q < 1, z * np.clip(1 - q * q, 0, 1) ** .5 + .05, 0)
    kind = r['kind']; w = .44 - .12 * np.clip(y / 2.1, 0, 1) + .05 * np.clip(.35 - y, 0, .35); fold = .5 + .5 * np.cos(x / w * 9.5 + .7 * np.sin(y * 2.1 + r['ph'])); h = np.where((y > -.05) & (y < 2.2), (.07 + .13 * np.clip(1 - (x / w) ** 2, 0, 1) ** .5) * (np.abs(x) < w) - .035 * fold * np.clip(1.5 - y * .5, 0, 1) * (np.abs(x) < w), 0)
    h = np.maximum(h, lump(x, y - 2.08, .41, .30, .21)); head = y - 2.56 + .03 * r['bow']
    if kind == 0: peak = 1 - .55 * np.clip((head + .05) / .45, 0, 1); h = np.maximum(h, lump(x / peak, head - .02, .30, .47, .27, .4)); h = np.where((x / peak / .165) ** 2 + ((head + .06) / .27) ** 2 < 1, np.minimum(h, .07 + .05 * np.clip(-head / .2, 0, 1)), h)      # an empty hood
    else:
        h = np.maximum(h, lump(x, head, .17, .24, .26)); h = h - .05 * (np.exp(-((np.abs(x) - .065) / .030) ** 2 - ((head - .03) / .022) ** 2) + .6 * np.exp(-(x / .05) ** 2 - ((head + .12) / .014) ** 2)) + .03 * np.exp(-(x / .020) ** 2 - ((head + .03) / .07) ** 2)
        if kind == 1:
            for c in (-.16, -.08, 0, .08, .16): h = np.maximum(h, np.where((head > .12) & (head < .46 - abs(c) * .5) & (np.abs(x - c) < .045 * np.clip((.46 - abs(c) * .5 - head) / .2, 0, 1)), .20, 0))
            h = np.maximum(h, np.where((np.abs(x) < .19) & (np.abs(head - .15) < .045), .25, 0))
        if kind == 2:
            for s in (-1, 1):
                for a, b in (((.07, .18), (.18, .33)), ((.18, .33), (.19, .49)), ((.18, .33), (.31, .38)), ((.13, .27), (.09, .42))): h = np.maximum(h, limb((s * a[0], 2.56 + a[1]), (s * b[0], 2.56 + b[1]), .035, .018, .12))
        if kind == 3: h = np.where((x / .19) ** 2 + ((head - .02) / .27) ** 2 < 1, np.maximum(h, .12 + lump(x, head - .02, .19, .27, .16)), h); h = h - .07 * ((np.abs(head - .03) < .018) & (np.abs(x) < .12)) - .05 * ((np.abs(x) < .012) & (head < .03) & (head > -.18))
        h = np.maximum(h, np.where(np.abs(head + .30) < .14, lump(x, head + .30, .25, .16, .22), 0))
    hand = 1.45 if tablet else 1.55
    for s in (-1, 1): h = np.maximum(h, limb((s * .34, 2.02), (s * .40, 1.50), .11, .09, .17)); h = np.maximum(h, limb((s * .40, 1.50), (s * (.34 if tablet else .05), hand - (.25 if tablet else 0)), .09, .07, .20))
    if tablet: q = np.hypot(x, y - 1.45); h = np.where(q < .46, .235 + .03 * ((q > .40) & (q < .455)), h)
    elif kind in (1, 3): h = np.maximum(h, np.where((np.abs(x) < .05 * np.clip((y - .12) / .25, 0, 1)) & (y < 1.5), .27 - np.abs(x) * .8, 0)); h = np.maximum(h, limb((-.20, 1.42), (.20, 1.42), .035, .035, .22)); h = np.maximum(h, limb((0, 1.45), (0, 1.78), .035, .05, .23))
    elif kind == 2: h = np.maximum(h, limb((.05, .05), (.02, 2.35), .035, .03, .22)); h = np.maximum(h, lump(x - .02, y - 2.35, .09, .09, .27))
    else: h = np.maximum(h, limb((0, 1.50), (0, 1.25), .018, .018, .18)); h = np.maximum(h, np.where((np.abs(x) < .11) & (np.abs(y - 1.05) < .19), .25 - .05 * ((np.abs(x) < .07) & (np.abs(y - 1.04) < .12)), 0)); h = np.maximum(h, lump(x, y - 1.24, .14, .08, .26))
    return h


def keepers(X, Y, i, ppm, side, s):
    """Both of them in their niches, as the ages have left them. Height in metres, and where the niche is."""
    r = np.random.default_rng(1200 + i); H = np.zeros(X.shape, np.float32); M = np.zeros(X.shape, np.float32); base = .35
    for sx in (-1, 1):
        o = dict(kind=(i * 3 + i // 4 + (sx > 0) * (i % 2)) % 4, ph=r.uniform(0, 6), bow=r.uniform(0, 2)); a = (np.abs(X - sx * (HW + .98)) < .62) & (Y > base - .15) & (Y < base + 3.25); iy, ix = np.nonzero(a); b = np.s_[iy.min():iy.max() + 1, ix.min():ix.max() + 1]; x, y = X[b] - sx * (HW + .98), Y[b] - base
        x = x + .008 * noise(x.shape, .18 * ppm, s + 40 + sx); y = y + .010 * noise(x.shape, .20 * ppm, s + 43 + sx); f = keeper(x, y, o, sx == side); old = np.clip(noise(x.shape, .55 * ppm, s + 46 + sx, 4), -1, 1)
        f = nd.gaussian_filter(f, .010 * ppm); f = f * (.80 - .42 * np.clip(old, 0, 1)) - .03 * np.clip(noise(x.shape, .12 * ppm, s + 49 + sx, 4) - .25, 0, 1) * (f > .02)
        if r.random() < .30: cut_ = r.uniform(2.15, 2.45) + .10 * noise(x.shape, .35 * ppm, s + 52 + sx); f = np.where(y > cut_, np.minimum(f, .035 + .02 * noise(x.shape, .12 * ppm, s + 55 + sx)), f)      # one has lost the head
        elif r.random() < .3: cut_ = r.uniform(.35, .8) + .5 * x + .10 * noise(x.shape, .35 * ppm, s + 52 + sx); f = np.where(y < cut_, np.minimum(f, .05 + .02 * noise(x.shape, .12 * ppm, s + 55 + sx)), f)      # one the legs
        edge = .56 + .025 * noise(x.shape, .35 * ppm, s + 58 + sx); q = np.where(y < 2.60, np.abs(x), np.hypot(x, y - 2.60)); n = np.clip((edge - q) / .035, 0, 1) * np.clip((y + .08) / .05, 0, 1)
        H[b] = np.maximum(f, 0) * n - .085 * n; M[b] = n
    return H, M


def height(door, i, S=2):
    """The fine relief of one gate in metres, and where dirt lies. Top row = top."""
    W, H = PX * S, PY * S; ppm = W / WIDE; x = (np.arange(W) + .5) / ppm - WIDE / 2; y = HIGH + LOW - (np.arange(H) + .5) / ppm; X, Y = np.meshgrid(x, y); sh = (H, W); s = 1000 + i * 37
    e = np.where(Y < SPRING, np.abs(X), np.hypot(X, Y - SPRING)) - HW; worked = np.clip((2.35 + .35 * noise(sh, 1.1 * ppm, s) - e) / .35, 0, 1) * (e > -1)
    worn = np.clip(.55 + .75 * noise(sh, 1.3 * ppm, s + 1), 0, 1); h = strokes(sh, ppm, dressed(np.random.default_rng(s + 2))) * np.clip(2.3 - 2.2 * worn, .25, 1.7)      # dressed with the chisel, worn since
    wav = e + .022 * noise(sh, .8 * ppm, s + 20) + .008 * noise(sh, .2 * ppm, s + 21)
    for j, (c, w_, d_) in enumerate(((.335, .020, .024), (1.60, .022, .026), (1.93, .018, .018))): h = np.minimum(h, -d_ * np.clip(1 - np.abs(wav - c) / w_, 0, 1) ** .8 * np.clip(.75 + 1.5 * noise(sh, .7 * ppm, s + 22 + j, 3), 0, 1))      # the lines that frame the name, cut with a narrow chisel, gone here and there
    h += .009 * noise(sh, .22 * ppm, s + 3, 5) + .010 * np.minimum(noise(sh, .10 * ppm, s + 4, 3) + .15, 0) * worn      # grain, and pits the ages ate into it
    name = door['title'].removeprefix('The ').upper(); side = [-1, 1][(i * 7 // 3) % 2]
    a, m = cut(letters(name, S), ppm, s + 5, 1.5, .085, .20); b, m2 = cut(sign(door['spawn'], S, side), ppm, s + 6, 1.4, .06, .36)
    fade = np.clip(1.15 - .95 * np.clip(noise(sh, .5 * ppm, s + 7, 3), 0, 1), .38, 1); b *= np.clip(1.1 - 1.7 * np.clip(noise(sh, .30 * ppm, s + 8, 3), 0, 1), .12, 1)      # the name stays readable, the sign has half gone
    g = np.maximum(a * fade, b); keep = 1 - np.clip(nd.gaussian_filter(np.maximum(m, 0).astype(np.float32), .05 * ppm) * 2, 0, .72); h = h * (1 - .7 * np.clip(g / .03, 0, 1)) - g
    sp = np.clip(noise(sh, .55 * ppm, s + 9, 5) - .55, 0, 1) * keep * worked; h -= np.minimum(sp * .10, .03)      # flakes fallen off
    h -= cracks(sh, ppm, s + 10, 5) * (.25 + .75 * keep)
    stand, niche = keepers(X, Y, i, ppm, side, s); h = h * (1 - .55 * niche) + stand
    dirt = np.clip(.5 + .8 * noise(sh, .5 * ppm, s + 11, 4, (3.2, 1)), 0, 1) * np.clip((e + .3) / .6, 0, 1); foot = np.clip((1.3 + .5 * noise(sh, .5 * ppm, s + 12) - Y) / 1.1, 0, 1)      # runs of soot and lime down the face, mud at its foot
    own = np.random.default_rng(500 + i); dirt = np.clip(dirt * own.uniform(.7, 1.35), 0, 1)
    for sx in ([-1, 1][i % 2], -[-1, 1][i % 2])[:1 if i % 3 == 2 else 2]:      # soot over the candles (model.Things.candles)
        up = np.clip((Y - .35) / 3.6, 0, 1); dirt = np.maximum(dirt, own.uniform(.8, 1.) * np.exp(-((X - sx * 3.45 - .25 * noise(sh, .9 * ppm, s + 14)) / (.22 + .55 * up)) ** 2) * (1 - up) ** .8 * np.clip((Y - .25) / .4, 0, 1) * (1 + .35 * noise(sh, .25 * ppm, s + 15)))
    for _ in range(int(own.integers(2, 6))):      # damp has run down here and there
        x0, y0, w0 = own.uniform(-4.4, 4.4), own.uniform(3., 7.8), own.uniform(.05, .22); dirt = np.maximum(dirt, .85 * np.exp(-((X - x0 - .12 * noise(sh, .8 * ppm, s + 16)) / w0) ** 2) * np.clip((y0 - Y) / .5, 0, 1) * np.clip(Y / y0 + .15, 0, 1) * (.8 + .4 * noise(sh, .3 * ppm, s + 17, 3, (4, 1))))
    dirt = np.clip(dirt, 0, 1)
    return h, np.clip(nd.gaussian_filter(np.maximum(m * fade, m2 * np.clip(b / .02, 0, 1)).astype(np.float32), .008 * ppm), 0, 1), np.clip(dirt * .75 + foot * .7 + .55 * np.clip(g / .05, 0, 1), 0, 1), ppm


def encode(h, inked, dirt, ppm, S=2, wrap=False):
    mode = 'wrap' if wrap else 'nearest'; gy, gx = np.gradient(nd.gaussian_filter(h, .7, mode=mode)); gx, gy = gx * ppm, -gy * ppm
    if wrap: gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * ppm / 2; gy = -(np.roll(h, -1, 0) - np.roll(h, 1, 0)) * ppm / 2
    low = nd.gaussian_filter(h, .045 * ppm, mode=mode); hol = np.clip(.5 + (h - low) * 16 + (h - nd.gaussian_filter(h, .14 * ppm, mode=mode)) * 9, 0, 1); hol = hol * (1 - inked) + np.minimum(hol, .20) * inked; n = 1 / np.sqrt(1 + gx ** 2 + gy ** 2)
    a = np.stack([.5 - .5 * gx * n, .5 - .5 * gy * n, hol, dirt], -1); a = a.reshape(a.shape[0] // S, S, a.shape[1] // S, S, 4).mean((1, 3)); return (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)


def paint(doors, only=None):
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex: L = list(ex.map(one, [(d, i) for i, d in enumerate(doors)] + [None]))
    L += [L[-1]] * (-len(L) % 3); im = np.vstack([np.hstack(L[j:j + 3]) for j in range(0, len(L), 3)])      # three in a row (gates.webp.import): a WebP ends at 16383 points
    Image.fromarray(im, 'RGBA').save(ROOT + '/art/cave/gates.webp', quality=93, method=4, exact=True, use_sharp_yuv=True)


def one(q):
    if q is None:      # the passages: only the pick, 4 by 3.5 metres that tile
        S = 1; ppm = PX / 4.; r = np.random.default_rng(5); L = []
        for c in range(8):      # courses round the way, half a metre each: the miner stood and swung, then took a step
            lean = [-1, 1][c % 2] * r.uniform(.35, .7); y = 0.
            while y < 3.5:
                if r.random() < .07: lean = -lean; y += .08
                if r.random() > .10: L.append(((c + .5) * .5 + r.normal() * .03, y, lean + r.normal() * .08, r.uniform(.42, .66), r.uniform(.050, .080), r.uniform(.012, .028)))
                y += r.uniform(.085, .16)
        h = strokes((PY, PX), ppm, L, True) * np.clip(.75 + 9 * (nd.gaussian_filter(np.random.default_rng(6).random((PY, PX)), 30, mode='wrap') - .5) * 3, .15, 1); n = nd.gaussian_filter(np.random.default_rng(8).random((PY, PX)), 14, mode='wrap'); h = h * 1.25 + (n - .5) * .4; q = encode(h, 0., np.clip(.5 + (nd.gaussian_filter(np.random.default_rng(9).random((PY, PX)), 40, mode='wrap') - .5) * 40, 0, 1), ppm, S, True); q[..., 2] = 128 + (q[..., 2] - 128.) * .65; return q      # (half as dark as the face's: a little dirt lies in them)
    return encode(*height(*q))


def ward():
    """The old ward in a sealed gate (gate_seal.gdshader, worn): two rings of scratched runes, half worn off. R the strokes, G their glow."""
    r = np.random.default_rng(12); S = 1536; im = Image.new('L', (S, S)); d = ImageDraw.Draw(im); at = lambda a, q: (S / 2 + math.sin(a) * q * S / 2, S / 2 - math.cos(a) * q * S / 2)
    for q, w in ((.95, 5), (.70, 4), (.52, 4), (.30, 4)):      # thin rings, drawn by hand, broken
        a = 0.
        while a < math.tau:
            ln = r.uniform(.15, .7); L = [at(t, q + .004 * math.sin(t * 9 + q * 40) + .002 * r.normal()) for t in np.arange(a, min(a + ln, math.tau), .02)]; d.line(L, fill=255, width=w, joint='curve') if len(L) > 1 else None; a += ln + r.uniform(.02, .16)
    for q, n, h in ((.825, 24, .085), (.41, 13, .075)):      # staves with a twig or two
        for k in range(n):
            a = (k + r.normal() * .10) / n * math.tau; P = lambda u, v: at(a + u * h / q, q + v * h); d.line([P(0, -1), P(.05 * r.normal(), 1)], fill=255, width=9)
            for _ in range(int(r.integers(1, 4))): v, e, up = r.uniform(-.6, .8), r.choice([-1, 1]), r.choice([-.45, .45, .7]); d.line([P(0, v), P(e * .5, v + up)], fill=255, width=8)
    m = np.asarray(im, np.float32) / 255; m = nd.gaussian_filter(m, 1.5); wear = noise((S, S), 60, 5, 4); m = np.clip(m * (1.25 - 1.5 * np.clip(wear + .15, 0, 1)) - .35 * np.clip(noise((S, S), 9, 6, 3), 0, 1), 0, 1); glow = nd.gaussian_filter(m, 26) * 2.2 + nd.gaussian_filter(m, 8) * .5
    a = np.stack([m, np.clip(glow, 0, 1), m * 0], -1).reshape(S // 3, 3, S // 3, 3, 3).mean((1, 3)); Image.fromarray((a * 255 + .5).astype(np.uint8)).save(ROOT + '/art/cave/ward.webp', quality=92, method=4)


# ------------------------------------------------------------------ the rock itself

@njit(parallel=True, fastmath=True)
def fronts(P, o, *A):
    """How far out from each point (along o) the cave's rock stands there, 1.4 m at most."""
    R = np.empty(len(P))
    for i in prange(len(P)):
        t = -1.4
        while t < 1.4 and F.field(P[i, 0] + o[0] * t, P[i, 1], P[i, 2] + o[2] * t, *A, True) >= 0: t += .1
        R[i] = t
    return R


ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
_vn = np.vectorize(F.vn, otypes=[float]); vn = lambda x, y, z, s=91: _vn(x, y, z, s); fbm = np.vectorize(F.fbm, otypes=[float])


def bent(i, w):
    """How far the way has turned aside, w deep: nobody at the gate sees its end."""
    return [-1, 1][(i * 5 // 2) % 2] * 3.5 * ss(-3.6, -9.8, w)


WAY = np.linspace(-DEEP - 1, 0, 400); LONG = np.r_[0, np.cumsum(np.hypot(np.diff(WAY), np.diff(3.5 * ss(-3.6, -9.8, WAY))))]; LONG -= LONG[-1]
paced = lambda w: np.where(w < 0, np.interp(w, WAY, LONG), w)      # w along the way as one walks it, round the bend: so the stone isn't drawn out there


def sheet(i, door, A, loose=False):
    """One gate: points, normals, triangles, picture place (u, v, layer, gloom), how much is worked stone. loose: a coarse one to bump into."""
    o = np.array(door['out'], float); at = np.array(door['p'], float); side = np.array([o[2], 0, -o[0]]); k = i * 13.7; step = 3 if loose else 1
    own = np.random.default_rng(900 + i); tall, lean, hood, sunk = own.uniform(-.45, .80), own.uniform(-.05, .05), own.uniform(.38, .58), own.uniform(.30, .42)      # no two alike: one head pointed, one flat, one that leans, a heavy hood or a slight one
    def world(u, v, w): t = ss(SPRING - .9, SPRING + HW, v) * tall * np.clip(1 - np.abs(u - bent(i, w)) / 3.4, 0, 1); return at + (u + lean * np.maximum(v, 0))[..., None] * side + (v + t)[..., None] * [0, 1, 0] + w[..., None] * o
    # across: from the left foot over the head to the right foot
    legs = np.linspace(-1., SPRING, 52)[:-1]; th = np.linspace(math.pi, 0, 169); cx = np.r_[np.full(51, -HW), np.cos(th) * HW, np.full(51, HW)]; cy = np.r_[legs, SPRING + np.sin(th) * HW, legs[::-1]]; nx = np.r_[np.full(51, -1.), np.cos(th), np.full(51, 1.)]; ny = np.r_[np.zeros(51), np.sin(th), np.zeros(51)]
    ci = np.unique(np.r_[np.arange(0, len(cx), step), len(cx) - 1]); cx, cy, nx, ny = cx[ci], cy[ci], nx[ci], ny[ci]
    # outward: up the passage, round the edge, over the face
    deep = -np.r_[np.linspace(DEEP, 2.2, 18), np.linspace(1.9, .3, 9)]; face = np.r_[np.arange(.30, 1.50, .07), np.arange(1.52, 1.74, .035), np.arange(1.77, 2.13, .06), np.arange(2.2, 2.65, .12), np.linspace(2.78, 4.6, 9)]; arc = np.linspace(0, math.pi / 2, 7)
    if loose: deep = deep[::3]; face = face[::4]; arc = arc[::3]
    e = np.r_[np.zeros(len(deep)), 1 - np.cos(arc), face]; w = np.r_[deep, -1 + np.sin(arc), np.zeros(len(face))]; kind = np.r_[np.zeros(len(deep)), np.ones(len(arc)), np.full(len(face), 2.)]
    E, U, V = np.broadcast_arrays(e[:, None], cx[None], cy[None]); W = np.broadcast_to(w[:, None], E.shape).copy(); K = np.broadcast_to(kind[:, None], E.shape); NX, NY = np.broadcast_to(nx, E.shape), np.broadcast_to(ny, E.shape)
    chip = np.clip(vn(U * 1.7 + k, V * 1.7, k + 5) * 2.6 - .35, 0, 1) * np.where(V < SPRING - .3, ss(.2, .8, V), .38)      # pieces knocked off the edge, fist to head size
    R = .20 + .26 * np.clip(vn(U * .9 + k, V * .9, k) + .1, 0, 1) ** 1.5 + .52 * chip + .07 * vn(U * 3.6 + k, V * 3.6, k + 2.) * np.where(V < SPRING + 9, 1, 0); R = np.maximum(R, .10); E = np.where(K == 1, E * R, E); W = np.where(K == 1, W * R, W); W = np.where(K == 0, np.minimum(W, -R), W); E = np.where(K == 2, np.maximum(E, R + (E - .3) * (4.3 - R) / 4.3), E)      # the edge is worn round, here more, there less
    # nothing here was ever true: the way leans, narrows and swells
    wob = .15 * vn(U * .45 + k, V * .45, W * .25) + .05 * vn(U * 1.3, V * 1.3 + k, W * .7); dug = ss(-.2, -1.2, W); hew = dug * (.13 * vn(U * .8, V * .8 + k, W * .75) + .10 * np.abs(vn(U * 1.7 + k, V * 1.7, W * 1.5)) + .22 * ss(-2., -9., W) * vn(U * .5, V * .5, W * .4 + k))
    out = E + wob - hew * 1.1 + .06 * dug - .75 * ss(-4.5, -9., W); bend = bent(i, W)
    u, v = U + NX * out + bend, V + NY * out
    # the face: a sunk band for the name between two worn rolls, then rough-hewn, then the cave
    r = E; roll = lambda c, s: np.exp(-((r - c) / s) ** 2); gone = ss(.16, .42, vn(U * .7 + NX * r * .7 + k, V * .7 + NY * r * .7, 3. + k)); bite = np.clip(fbm(U * .8 + NX * r * .8 + k, V * .8 + NY * r * .8, 9., 5, 3) - .16, 0, 1)
    ragged = .06 * vn(U * 2.6 + NX * r * 2.6 + k, V * 2.6 + NY * r * 2.6, 21.) + .03 * vn(U * 7 + NX * r * 7, V * 7 + NY * r * 7 + k, 22.); up_ = V + NY * r; rr = r + ragged
    H = .17 * ss(.40, .31, rr) * (1 - gone * .75) + hood * ss(1.56, 1.645, rr) * ss(2.24, 2.07, rr) * (1 - np.clip(gone * 1.15, 0, .92)) * (.78 + .34 * np.maximum(NY, 0)) - .12 * ss(.30, .40, rr) * ss(1.68, 1.57, rr)      # a worn inner edge, the band for the name sunk behind it, and a heavy hood standing out over both
    H = H + .24 * ss(.95, .80, up_ + ragged * 1.5 + .18 * vn(U * .8 + k, r * .8, 23.)) * ss(.2, .36, r) * ss(2.55, 2.38, rr) * (1 - .8 * ss(.1, .5, vn(U * 1.1 + k, r * 1.3, 24.)))      # on feet of thicker stone, what is left of them
    H = H - np.minimum(bite * .8, .22) * np.where((r > .36) & (r < 1.56) & (V + NY * r > SPRING), .22, 1.) + .13 * vn(u * .33 + k, v * .33, 1.) + .05 * vn(u * 1.1 + k, v * 1.1, 2.) - .05 * (v - 3) * .3
    H = H + .20 * ss(.165, .14, np.abs(np.arctan2(NX, NY)) + ragged * .3) * ss(1.50, 1.57, rr) * ss(2.62, 2.50, rr) * (i % 3 != 2) * (V >= SPRING)      # the keystone, where it still hangs
    # and at each gate other pieces of the outer roll have broken away (never of the name)
    lost = np.random.default_rng(700 + i); at_ = np.arctan2(NX, NY)
    for n_ in range(int(lost.integers(2, 5))):
        ang, wide_, far_ = lost.uniform(-1.9, 1.9), lost.uniform(.16, .40), lost.uniform(1.75, 2.15)
        if n_ == 0 and i % 4 == 1: ang, wide_, far_ = [-1, 1][i // 4 % 2] * lost.uniform(.5, 1.1), lost.uniform(.55, .75), 2.15      # here a third of the hood has come down
        d_ = np.hypot(np.where(V < SPRING, np.sign(U) * (math.pi / 2 + (SPRING - V) / 4.), at_) - ang, (r - far_) / 1.5) / wide_
        H = H - lost.uniform(.16, .30) * ss(1.08, .86, d_ + .30 * fbm(u * 1.5 + k, v * 1.5, 13., 7, 3)) * ss(1.38, 1.52, r)
    H = H - sunk * ss(2.75, 2.3, r) + ss(1.9, 2.6, r) * (.22 * fbm(u * .9 + k, v * .9, 4., 9, 3) + .10)
    if r.max() > 2: P0 = world(u, v, np.zeros_like(u)); far = K == 2; far &= r > 1.9; q = np.zeros_like(u); q[far] = fronts(P0[far], o, *A); q = nd.gaussian_filter(q, (0, 1.2), mode='nearest'); H = np.where(far, H + (q - .30 - .7 * ss(3.0, 3.9, r) - H) * ss(2.3, 3.3, r), H)
    W = np.where(K == 0, W + H * ss(-1.2, -.3, W), W + H); W[0] -= .3; mid = u[0].mean(), -.9; u, v = u.copy(), v.copy(); u[0], v[0] = mid      # (the passage ends in the dark)
    smooth = world(u, v, W)
    # the picture's letters, in the points as well (soft: the picture has the edges)
    if not loose:
        h, _, _, ppm = height(door, i, 1); h = nd.gaussian_filter(np.clip(h, -.2, .3), .030 * ppm); d = nd.map_coordinates(h, [(HIGH + LOW - v) * ppm - .5, (u + WIDE / 2) * ppm - .5], order=1, mode='nearest'); W = W + d * (K == 2) * ss(2.4, 2., r)
    P = world(u, v, W); n, m = u.shape; idx = np.arange(n * m).reshape(n, m); a, b, c, d_ = idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, 1:].ravel(), idx[1:, :-1].ravel(); T = np.r_[np.c_[a, b, c], np.c_[a, c, d_]]
    P, sm = P.reshape(-1, 3), smooth.reshape(-1, 3); f = np.cross(sm[T[:, 1]] - sm[T[:, 0]], sm[T[:, 2]] - sm[T[:, 0]]); mid = np.flatnonzero((r[:-1, :-1].ravel() > 1) & (r[:-1, :-1].ravel() < 1.5)); 
    if (f[mid] @ o).mean() < 0: T = T[:, [0, 2, 1]]; f = -f
    N = np.zeros_like(sm); [np.add.at(N, T[:, j], f) for j in range(3)]; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    way = np.r_[0, np.cumsum(np.hypot(np.diff(cx), np.diff(cy)))]; way = np.broadcast_to(way, u.shape); tun = K < 1
    uv = np.stack([np.where(tun, paced(W) / 4., (u + WIDE / 2) / WIDE), np.where(tun, way / 3.5, (HIGH + LOW - v) / HIGH), np.where(tun, len(SIGNS), i), ss(-8.4, -10.4, W)], -1).reshape(-1, 4)
    worked = np.where(K == 2, ss(2.6, 1.7, r + .5 * vn(u * .8 + k, v * .8, 6.)), 1.).ravel()
    if loose: return P, T
    # the passage's own floor, trodden hollow, soil banked against the walls; it runs out under the ground before the gate
    from scipy.spatial import cKDTree
    ground = np.vectorize(lambda x, z: F.ground(x, z, -5., A[0], A[8], A[7], A[3]), otypes=[float]); fw = np.r_[np.linspace(-DEEP, -4, 18), np.linspace(-3.75, 1.1, 27)]; fu = np.linspace(-1, 1, 47); fu = np.sign(fu) * np.abs(fu) ** .8; FU, FW = np.meshgrid(fu * (HW + 1.1), fw); FU = FU + bent(i, FW)
    q = world(FU, np.zeros_like(FU), FW); y = ground(q[..., 0], q[..., 2]); q[..., 1] = y; flat = q.reshape(-1, 3); near = np.flatnonzero((v.ravel() < 1.6) & (np.arange(n * m) >= m)); tree = cKDTree(P[near])
    far_, hit = tree.query(flat + [0, .15, 0]); far_ = np.hypot(*(flat - P[near][hit])[:, [0, 2]].T); wall_ = P[near][hit] - at; clear = np.abs(wall_ @ side - bent(i, wall_ @ o)) > np.abs(FU - bent(i, FW)).ravel()
    gap = np.clip(far_ * (clear | (FW.ravel() > 0)), 0, 3).reshape(FU.shape); lie = vn(FU * 1.1 + k, FW * .8, 11.); bank = (.34 + .26 * lie) * np.clip(1 - gap / (.75 + .35 * vn(FU + k, FW * 1.3, 12.)), 0, 1) ** 1.7 * ss(.55, -.5, FW) * np.where(FW > -.6, ss(1., .74, np.abs(fu)), 1.)
    q[..., 1] = y + .05 + bank + .05 * vn(FU * 1.1 + k, FW * 1.1, 7.) + .025 * vn(FU * 3 + k, FW * 3, 8.) - .24 * ss(-.4, .9, FW); idx = np.arange(FU.size).reshape(FU.shape); a, b, c, d_ = idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, 1:].ravel(), idx[1:, :-1].ravel(); T2 = np.r_[np.c_[a, b, c], np.c_[a, c, d_]]; lay = q[..., 1].copy(); q = q.reshape(-1, 3); f = np.cross(q[T2[:, 1]] - q[T2[:, 0]], q[T2[:, 2]] - q[T2[:, 0]])
    # how far it is to the other surface (wall to ground, ground to wall): rides on the picture's number, 2.5 m = .4
    low_ = np.flatnonzero(v.ravel() < 3.); pl = P[low_]; up = ground(pl[:, 0] + o[0] * .25 * (K.ravel()[low_] == 2), pl[:, 2] + o[2] * .25 * (K.ravel()[low_] == 2)); d2, at2 = cKDTree(q[:, [0, 2]]).query(pl[:, [0, 2]]); up = np.where(d2 < .5, np.maximum(up, lay.ravel()[at2]), up); lift = np.ones(n * m); lift[low_] = np.clip((pl[:, 1] - up) / 2.5, 0, 1); uv[:, 2] += lift * .4
    if f[:, 1].mean() < 0: T2 = T2[:, [0, 2, 1]]; f = -f
    N2 = np.zeros_like(q); [np.add.at(N2, T2[:, j], f) for j in range(3)]; N2 /= np.linalg.norm(N2, axis=1, keepdims=True) + 1e-9
    uv2 = np.stack([paced(FW) / 4., FU / 3.5, len(SIGNS) + np.clip(gap / 2.5, 0, 1) * .4, ss(-8.4, -10.4, FW)], -1).reshape(-1, 4)
    return np.vstack([P, q]), np.vstack([N, N2]), np.vstack([T, T2 + len(P)]), np.vstack([uv, uv2]), np.r_[worked, np.full(len(q), 2.)]      # (2: floor)


def _one_sheet(q): A = _one_sheet.A = getattr(_one_sheet, 'A', None) or layout.arrays(*F.load('/tmp/cave')); return sheet(*q[:2], A, q[2])


def sheets(here):
    """Every gate, fine and coarse, four at a time in a run of its own (Blender can't be split)."""
    import subprocess, pickle
    return pickle.loads(subprocess.run([sys.executable, __file__, 'sheets', *[str(i) for i, _ in here]], check=True, stdout=subprocess.PIPE).stdout)


if __name__ == '__main__' and sys.argv[1:2] == ['sheets']:
    import pickle; from concurrent.futures import ProcessPoolExecutor; import layout
    D = json.load(open('/tmp/cave/plan.json'))['doors']; n = [int(a) for a in sys.argv[2:]]
    with ProcessPoolExecutor(4) as ex: L = list(ex.map(_one_sheet, [(i, D[i], c) for c in (False, True) for i in n]))
    sys.stdout.buffer.write(pickle.dumps((L[:len(n)], L[len(n):])))
elif __name__ == '__main__':
    doors = json.load(open('/tmp/cave/plan.json'))['doors']
    if len(sys.argv) > 1:      # one or more alone, lit from the side, to look at
        if sys.argv[1] == 'way':      # only the passages' picture, into the sheet that is there
            f = ROOT + '/art/cave/gates.webp'; Image.MAX_IMAGE_PIXELS = None; im = np.array(Image.open(f).convert('RGBA')); im[PY * 6:, PX * 2:] = one(None); Image.fromarray(im, 'RGBA').save(f, quality=93, method=4, exact=True, use_sharp_yuv=True); sys.exit()
        for a in sys.argv[1:]:
            q = one((doors[int(a)], int(a))) / 255.; nx, ny = q[..., 0] * 2 - 1, q[..., 1] * 2 - 1; nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1)); l = np.clip(nx * -.45 + ny * -.5 + nz * .74, 0, 1) * np.clip(.3 + q[..., 2] * 1.4, 0, 1) * (1 - .35 * q[..., 3]); Image.fromarray((l * 230).astype(np.uint8)).save(f'/tmp/cave/gate_{a}.png')
    else: paint(doors); ward()
