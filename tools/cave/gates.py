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
import field as F, keepers

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
HW, SPRING = 2.3, 3.7                    # half width of the way, where its round head starts (CarvedDoorway)
WIDE, HIGH, LOW = 10.24, 8.96, -.4         # metres in one picture, and its foot
PX, PY = 1280, 1120
IN, OUT_ = .34, 1.62                     # the band the name stands in (metres out from the edge)
NAME_R = HW + .98
DEEP = 11.
NICHE, SUNK = 2.66, .46      # where a niche's round head starts over the feet, and how far it goes into the jamb
STEP = .44      # how far the inner arch stands out into the way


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
    for e0, e1, gap, d in ((.42, .80, .078, .009), (.80, 1.20, .082, .009), (1.20, 1.56, .078, .009)):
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
    W, H = PX * S, PY * S; ppm = W / WIDE; im = Image.new('L', (W, H)); d = ImageDraw.Draw(im); cx, cy = W / 2 + side * (HW + .98) * ppm, H - (.35 + keepers.SIGN_Y - LOW) * ppm; k = .165 * ppm
    for l in SIGNS[key]:
        q = [(cx + x * k, cy - y * k) for x, y in l]; w = int(.036 * ppm); d.line(q, fill=255, width=w, joint='curve')
        for x, y in (q[0], q[-1]): d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)
    return np.asarray(im, np.float32) / 255


def cut(mask, ppm, seed, slope, deepest, ragged):
    """A V cut where the mask is, its edges gone ragged."""
    m = nd.gaussian_filter(mask, .006 * ppm) + ragged * noise(mask.shape, .07 * ppm, seed, 3); m = m > .5; return np.minimum(nd.distance_transform_edt(m) / ppm * slope, deepest), m


BARE = {(1, -1), (1, 1), (8, -1), (8, 1), (13, -1), (13, 1), (4, -1), (14, -1), (17, 1)}      # jambs that never had a keeper (the shader knows them too: BARE)
ROBBED = {(2, -1), (6, 1), (12, -1), (19, 1)}      # only the feet are left: someone carried the rest away


def niches(X, Y, i, ppm, s):
    """Where the niches are in the picture. Who stands in them is a body of its own (keepers.py)."""
    M = np.zeros(X.shape, np.float32)
    for sx in (-1, 1):
        if (i, sx) in BARE: continue
        x, y = X - sx * (HW + .98), Y - .35; edge = .60 + .02 * noise(X.shape, .35 * ppm, s + 58 + sx); M = np.maximum(M, np.clip((edge - np.where(y < NICHE, np.abs(x), np.hypot(x, y - NICHE))) / .035, 0, 1) * np.clip((y + .12) / .05, 0, 1))
    return M


def height(door, i, S=2, niche_=True):
    """The fine relief of one gate in metres, and where dirt lies. Top row = top."""
    W, H = PX * S, PY * S; ppm = W / WIDE; x = (np.arange(W) + .5) / ppm - WIDE / 2; y = HIGH + LOW - (np.arange(H) + .5) / ppm; X, Y = np.meshgrid(x, y); sh = (H, W); s = 1000 + i * 37
    e = np.where(Y < SPRING, np.abs(X), np.hypot(X, Y - SPRING)) - HW; worked = np.clip((2.35 + .35 * noise(sh, 1.1 * ppm, s) - e) / .35, 0, 1) * (e > -1)
    worn = np.clip(.55 + .75 * noise(sh, 1.3 * ppm, s + 1), 0, 1); h = strokes(sh, ppm, dressed(np.random.default_rng(s + 2))) * np.clip(2.3 - 2.2 * worn, .25, 1.7)      # dressed with the chisel, worn since
    wav = e + .022 * noise(sh, .8 * ppm, s + 20) + .008 * noise(sh, .2 * ppm, s + 21)
    for j, (c, w_, d_) in enumerate(((.335, .020, .024), (1.60, .022, .026), (1.93, .018, .018))): h = np.minimum(h, -d_ * np.clip(1 - np.abs(wav - c) / w_, 0, 1) ** .8 * np.clip(.75 + 1.5 * noise(sh, .7 * ppm, s + 22 + j, 3), 0, 1))      # the lines that frame the name, cut with a narrow chisel, gone here and there
    h += .009 * noise(sh, .22 * ppm, s + 3, 5) + .010 * np.minimum(noise(sh, .10 * ppm, s + 4, 3) + .15, 0) * worn      # grain, and pits the ages ate into it
    name = door['title'].removeprefix('The ').upper(); side = [-1, 1][(i * 7 // 3) % 2]
    a, m = cut(letters(name, S), ppm, s + 5, 1.5, .085, .11); b, m2 = cut(sign(door['spawn'], S, side), ppm, s + 6, 1.4, .06, .36)
    fade = np.clip(1.15 - .70 * np.clip(noise(sh, .5 * ppm, s + 7, 3), 0, 1), .66, 1); b *= np.clip(1.1 - 1.7 * np.clip(noise(sh, .30 * ppm, s + 8, 3), 0, 1), .12, 1)      # the name stays readable, the sign has half gone
    g = np.maximum(a * fade, b); keep = 1 - np.clip(nd.gaussian_filter(np.maximum(m, 0).astype(np.float32), .05 * ppm) * 2, 0, .72); h = h * (1 - .7 * np.clip(g / .03, 0, 1)) - g
    sp = np.clip(noise(sh, .55 * ppm, s + 9, 5) - .55, 0, 1) * keep * worked; h -= np.minimum(sp * .10, .03)      # flakes fallen off
    h -= cracks(sh, ppm, s + 10, 5) * (.25 + .75 * keep)
    niche = niches(X, Y, i, ppm, s) if niche_ else np.zeros_like(h); h = h * (1 - .93 * niche) - b * .9 * niche      # (the sign: on the pedestal of the one who stands there)
    dirt = np.clip(.5 + .8 * noise(sh, .5 * ppm, s + 11, 4, (3.2, 1)), 0, 1) * np.clip((e + .3) / .6, 0, 1); foot = np.clip((1.3 + .5 * noise(sh, .5 * ppm, s + 12) - Y) / 1.1, 0, 1)      # runs of soot and lime down the face, mud at its foot
    own = np.random.default_rng(500 + i); dirt = np.clip(dirt * own.uniform(.7, 1.35), 0, 1)
    for sx in ([-1, 1][i % 2], -[-1, 1][i % 2])[:1 if i % 3 == 2 else 2]:      # soot over the candles (model.Things.candles)
        up = np.clip((Y - .35) / 3.6, 0, 1); dirt = np.maximum(dirt, own.uniform(.8, 1.) * np.exp(-((X - sx * 3.45 - .25 * noise(sh, .9 * ppm, s + 14)) / (.22 + .55 * up)) ** 2) * (1 - up) ** .8 * np.clip((Y - .25) / .4, 0, 1) * (1 + .35 * noise(sh, .25 * ppm, s + 15)))
    for _ in range(int(own.integers(2, 6))):      # damp has run down here and there
        x0, y0, w0 = own.uniform(-4.4, 4.4), own.uniform(3., 7.8), own.uniform(.05, .22); dirt = np.maximum(dirt, .85 * np.exp(-((X - x0 - .12 * noise(sh, .8 * ppm, s + 16)) / w0) ** 2) * np.clip((y0 - Y) / .5, 0, 1) * np.clip(Y / y0 + .15, 0, 1) * (.8 + .4 * noise(sh, .3 * ppm, s + 17, 3, (4, 1))))
    dirt = np.clip(dirt, 0, 1)
    return h, np.clip(nd.gaussian_filter(np.maximum(m * fade, m2 * np.clip(b / .02, 0, 1)).astype(np.float32), .008 * ppm), 0, 1), np.clip(dirt * .75 + foot * .7 + .55 * np.clip(g / .05, 0, 1), 0, 1) * (1 - niche) + .4 * niche, ppm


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


def one(q, niches_=True):
    if q is None:      # the passages: only the pick, 4 by 3.5 metres that tile
        S = 1; ppm = PX / 4.; r = np.random.default_rng(5); L = []
        for c in range(8):      # courses round the way, half a metre each: the miner stood and swung, then took a step
            lean = [-1, 1][c % 2] * r.uniform(.35, .7); y = 0.
            while y < 3.5:
                if r.random() < .07: lean = -lean; y += .08
                if r.random() > .10: L.append(((c + .5) * .5 + r.normal() * .03, y, lean + r.normal() * .08, r.uniform(.42, .66), r.uniform(.050, .080), r.uniform(.012, .028)))
                y += r.uniform(.085, .16)
        from scipy.spatial import cKDTree      # and where the adze bit: shallow scoops side by side, each with its own tilt
        C = r.random((170, 2)) * [3.5, 4.]; t3 = np.array([[a, b] for a in (-3.5, 0, 3.5) for b in (-4., 0, 4.)]); CC = (C[None] + t3[:, None]).reshape(-1, 2); Yp, Xp = np.meshgrid((np.arange(PY) + .5) / PY * 3.5, (np.arange(PX) + .5) / PX * 4., indexing='ij'); bend_ = lambda sd: (nd.gaussian_filter(np.random.default_rng(sd).random((PY, PX)), 9, mode='wrap') - .5) * 1.1
        pt = np.stack([Yp + bend_(11), Xp + bend_(12)], -1).reshape(-1, 2); dd, who = cKDTree(CC * [1, .8]).query(pt * [1, .8]); tilt = r.normal(size=(170, 2)) * [.085, .075]; lift_ = r.normal(size=170) * .005; off = pt - CC[who]; who = who % 170
        scoop = (1.1 * dd ** 2 + lift_[who] + (off * tilt[who]).sum(1)).reshape(PY, PX); scoop = nd.gaussian_filter(scoop, 1.4, mode='wrap')
        h = scoop + .10 * strokes((PY, PX), ppm, L, True) * np.clip(.75 + 9 * (nd.gaussian_filter(np.random.default_rng(6).random((PY, PX)), 30, mode='wrap') - .5) * 3, .15, 1); n = nd.gaussian_filter(np.random.default_rng(8).random((PY, PX)), 14, mode='wrap'); h = h * 1.25 + (n - .5) * .4; q = encode(h, 0., np.clip(.5 + (nd.gaussian_filter(np.random.default_rng(9).random((PY, PX)), 40, mode='wrap') - .5) * 40, 0, 1), ppm, S, True); q[..., 2] = 128 + (q[..., 2] - 128.) * .40; return q      # (half as dark as the face's: a little dirt lies in them)
    return encode(*height(*q, niche_=niches_))


def ward():
    """The old ward in a sealed gate (gate_seal.gdshader, worn): two rings of scratched runes, half worn off. R the strokes, G their glow."""
    r = np.random.default_rng(12); S = 1536; im = Image.new('L', (S, S)); d = ImageDraw.Draw(im); at = lambda a, q: (S / 2 + math.sin(a) * q * S / 2, S / 2 - math.cos(a) * q * S / 2)
    for q, w in ((.97, 9), (.935, 4), (.705, 7), (.53, 7), (.30, 5)):      # thin rings, drawn by hand, broken
        a = 0.
        while a < math.tau:
            ln = r.uniform(.15, .7); L = [at(t, q + .004 * math.sin(t * 9 + q * 40) + .002 * r.normal()) for t in np.arange(a, min(a + ln, math.tau), .02)]; d.line(L, fill=255, width=w, joint='curve') if len(L) > 1 else None; a += ln + r.uniform(.0, .05)
    for q, n, h in ((.825, 24, .085), (.41, 13, .075)):      # staves with a twig or two
        for k in range(n):
            a = (k + r.normal() * .10) / n * math.tau; P = lambda u, v: at(a + u * h / q, q + v * h); blade = lambda a_, b_, w0, w1: (lambda A_, B_, N_: d.polygon([tuple(A_ + N_ * w0), tuple((A_ + B_) / 2 + N_ * (w0 * .35 + w1 * .5) + r.normal(size=2)), tuple(B_ + N_ * w1), tuple(B_ - N_ * w1), tuple((A_ + B_) / 2 - N_ * (w0 * .35 + w1 * .5)), tuple(A_ - N_ * w0)], fill=255))(np.array(a_), np.array(b_), (lambda v_: np.array([-v_[1], v_[0]]) / (np.hypot(*v_) + 1e-6))(np.array(b_) - np.array(a_))); blade(P(0, 1 + .15 * r.normal()), P(.10 * r.normal(), -1 + .2 * r.random()), r.uniform(6, 9), r.uniform(.5, 2))
            for _ in range(int(r.integers(1, 4))): v, e, up = r.uniform(-.6, .8), r.choice([-1, 1]), r.choice([-.45, .45, .7]); blade(P(0, v), P(e * r.uniform(.35, .65), v + up * r.uniform(.7, 1.2)), r.uniform(1, 2.5), r.uniform(4, 7))
    m = np.asarray(im, np.float32) / 255; m = nd.gaussian_filter(m, 1.5); wear = noise((S, S), 60, 5, 4); m = np.clip(m * (1.25 - 1.0 * np.clip(wear + .05, 0, 1)) - .35 * np.clip(noise((S, S), 9, 6, 3), 0, 1), 0, 1); glow = nd.gaussian_filter(m, 26) * 2.2 + nd.gaussian_filter(m, 8) * .5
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


WAY = np.linspace(-DEEP - 1, 0, 1600); LONG = np.r_[0, np.cumsum(np.hypot(np.diff(WAY), np.diff(3.5 * ss(-3.6, -9.8, WAY))))] + STEP * (ss(-2.62, -2.48, WAY) + ss(-1.60, -1.44, WAY)) + .28 * (ss(-5.3, -5.05, WAY) + ss(-4.35, -4.1, WAY)); LONG -= LONG[-1]
paced = lambda w: np.where(w < 0, np.interp(w, WAY, LONG), w)      # w along the way as one walks it, round the bend: so the stone isn't drawn out there


def cliff(u, v, k):
    """Broken rock for a gate that stands free of the cave (far_gates.py): beds of unlike hardness, split into blocks, leaning and bulging. How far out it stands."""
    from scipy.spatial import cKDTree
    lay = v + .10 * u * math.sin(k) + .55 * vn(u * .16 + k, v * .10, 71.); rock = .62 * fbm(u * .17 + k, v * .17, 70., 11, 3)
    bed = vn(np.zeros_like(u) + k, lay * .62, 72.) * .8 + vn(u * .07 + k, lay * 1.5, 73.) * .5; rock = rock + .46 * ss(-.16, .12, bed) - .12 * np.abs(vn(u * .05, lay * 3.1, 74. + k))
    r_ = np.random.default_rng(int(k * 10) + 3)
    for wide, high, much, deep in ((2.1, 1.25, .30, .30), (.85, .50, .13, .13), (.36, .25, .05, .05)):      # blocks, and smaller blocks in them, each a little further out or in and tilted its own way
        a, b = np.meshgrid(np.arange(-14, 14, wide), np.arange(-5, 18, high)); a = a + np.where(np.arange(a.shape[0]) % 2, .5, 0)[:, None] * wide; C = np.c_[a.ravel(), b.ravel()] / [wide, high]; C = C + r_.uniform(-.38, .38, C.shape); off, tilt = r_.normal(0, 1, len(C)), r_.normal(0, .8, (len(C), 2))
        q = np.c_[(u + .22 * wide * vn(u * 2. / wide, v * 2. / wide, 75.)).ravel(), (lay + .2 * high * vn(u * 2.3 / wide, v * 2.3 / wide, 76.)).ravel()] / [wide, high]; d, at = cKDTree(C).query(q, k=2); rel = q - C[at[:, 0]]
        rock = rock + (much * (.62 * np.clip(off[at[:, 0]], -1.6, 1.3) + .5 * (rel * tilt[at[:, 0]]).sum(1)) - deep * .8 * ss(.16, .0, d[:, 1] - d[:, 0])).reshape(u.shape)
    return rock


# How the free gates beyond the Wall differ from their twins in the cave: what frames them, how far their head is drawn up, how much larger than in the cave their keepers are.
FRAMES = dict(glasswind_steppe=('steps', .2, 1.85), stonehorn_rise=('pillars', .9, 1.), frostpeak_ledge=('court', -.6, 1.75), verdant_gate=('raw', .5, 1.6), deepwood_hollow=('gable', 1.5, 1.9), cinder_hollow=('pillars', .3, 1.65),
              amber_meadow=('raw', 1.3, 1.75), highcrag_pass=('gable', -.3, 1.7), old_root_grove=('steps', -.1, 1.), sunscar_mesa=('court', 1.7, 1.9), shimmer_glade=('raw', .1, 1.7), redrock_canyon=('pillars', -.7, 1.75), ashen_verge=('steps', 1.2, 1.65),
              mirefen_shallows=('raw', -.4, 1.), sunken_fen=('court', .7, 1.8), southmarch_fields=('gable', .6, 1.6), everfall=('steps', 1.5, 1.8), saltmirror=('pillars', .1, 1.9), nightfold=('gable', 1.7, 1.9), wreckers_shore=('court', 1.0, 1.7))
BROKEN = 1.7       # where a robbed one is broken off beyond the Wall: so large, somebody took only the upper half
BESIDE = 3.25      # how far from the edge of the way the middle of a great keeper stands


def framed(what, u, v, r, k, great, crown):
    """The frame hewn round a free gate, worn: how far it stands out of the cliff, and how much of the cliff's own roughness is dressed away."""
    rag = .10 * vn(u * 1.1 + k, v * 1.1, 81.) + .05 * vn(u * 3.1 + k, v * 3.1, 82.); gone = ss(.10, .34, vn(u * .42 + k, v * .42, 83.) + .35 * vn(u * 1.3, v * 1.3 + k, 84.)); au = np.abs(u); on = ss(1.55, 1.72, r)
    if what == 'steps':
        L = (1.74, 1.98) if great else (1.78, 2.22, 2.70); return on * sum(.42 * ss(c, c + .07, r + .8 * rag) * (1 - .55 * gone) for c in L), .75 * ss(3.4, 2.4, r)
    if what == 'court':
        w_, h_ = (HW + BESIDE + 1.75 if great else HW + 2.6), crown + 2.15; d = np.maximum(au - w_, v - h_) + rag; out = ss(-.05, .10, d)
        return 1.15 * out * (1 - .45 * gone) + .22 * ss(-.62, -.56, d) * (1 - out) * (v > h_ - .7) * (1 - gone), .80 * (1 - out)      # a smooth wall in a sunk field, a ledge left under its lintel
    if what == 'gable':
        w_, top, foot = 6.9, crown + 3.1, crown - .6; line = foot + (top - foot) * (1 - au / w_); d = (v - line) * .8 + rag; rib = ss(-.42, -.34, d) * ss(.34, .24, d) * (au < w_ + .3); under = ss(.0, -.3, d) * (v > foot - .8) * ss(w_, w_ - .5, au)
        return 1.05 * rib * (1 - .85 * gone) - .30 * under * on, .85 * np.maximum(under, rib)
    if what == 'pillars':
        c = HW + (BESIDE + 1.75 if great else 2.55); x = (au - c) / .58; top = crown + 1.95; shaft = np.sqrt(np.clip(1 - x * x, 0, 1)) * ss(top, top - .05, v + rag); cap = (np.abs(x) < 1.35) * ss(top - .55, top - .45, v) * ss(top + .05, top, v); base = (np.abs(x) < 1.35) * ss(.75, .65, v + rag)
        beam = ss(top - .02, top + .05, v + rag) * ss(top + .95, top + .85, v + rag) * ss(c + .95, c + .85, au + rag); broken = np.where(u * math.sin(k * 3 + 1) > 0, ss(.5, .62, v / top + rag), 0.) * .9      # one of the two is broken off
        return np.maximum(np.maximum(1.05 * shaft, 1.15 * np.maximum(cap, base)) * (1 - broken), 1.05 * beam * (1 - .9 * gone)), .85 * ss(c + .9, c + .5, au) * ss(top + 1.3, top + .9, v)
    return .35 * ss(crown + .6, crown + 1.1, v + 3 * rag - .10 * au) * (1 - gone), np.zeros_like(u)      # raw: only a brow of rock that overhangs it


def sheet(i, door, A, loose=False):
    """One gate: points, normals, triangles, picture place (u, v, layer, gloom), how much is worked stone. loose: a coarse one to bump into.
    Without A it stands free of the cave, in a cliff of its own that bends back at its rim; then how open to the sky each point lies comes back too, and where the keepers stand."""
    free = A is None
    o = np.array(door['out'], float); at = np.array(door['p'], float); side = np.array([o[2], 0, -o[0]]); k = i * 13.7; step = 3 if loose else 1
    own = np.random.default_rng(900 + i); tall, lean, hood, sunk = own.uniform(-.55, 1.0), own.uniform(-.05, .05), own.uniform(.38, .58), own.uniform(.30, .42)      # no two alike: one head pointed, one flat, one that leans, a heavy hood or a slight one
    frame, great = 'none', 1.
    if free: frame, tall, great = FRAMES[door['spawn']]
    def drawn(u, v, w): return ss(SPRING - .9, SPRING + HW, v) * tall * np.clip(1 - np.abs(u - bent(i, w)) / (2.9 if free else 3.4), 0, 1)
    def world(u, v, w): t = drawn(u, v, w); return at + (u + lean * np.maximum(v, 0))[..., None] * side + (v + t)[..., None] * [0, 1, 0] + w[..., None] * o
    # across: from the left foot over the head to the right foot
    legs = np.linspace(-1., SPRING, 52)[:-1]; th = np.linspace(math.pi, 0, 169); cx = np.r_[np.full(51, -HW), np.cos(th) * HW, np.full(51, HW)]; cy = np.r_[legs, SPRING + np.sin(th) * HW, legs[::-1]]; nx = np.r_[np.full(51, -1.), np.cos(th), np.full(51, 1.)]; ny = np.r_[np.zeros(51), np.sin(th), np.zeros(51)]
    ci = np.unique(np.r_[np.arange(0, len(cx), step), len(cx) - 1]); cx, cy, nx, ny = cx[ci], cy[ci], nx[ci], ny[ci]
    # outward: up the passage, round the edge, over the face
    deep = -np.r_[np.linspace(DEEP, 5.6, 10), 5.3, 5.18, 5.05, 4.7, 4.35, 4.27, 4.19, 4.1, 3.8, 3.3, 2.9, 2.62, 2.50, 2.30, 2.0, 1.76, 1.64, 1.61, 1.58, 1.55, 1.52, 1.49, 1.46, 1.42, 1.30, np.linspace(1.1, .3, 5)]; face = np.r_[.30, .36, .405, .45, np.arange(.52, 1.50, .07), np.arange(1.52, 1.74, .035), np.arange(1.77, 2.13, .06), np.arange(2.2, 2.65, .12), np.linspace(2.78, 4.6, 9)]; arc = np.linspace(0, math.pi / 2, 7)
    if loose: deep = -np.array([DEEP, 9., 7., 5.4, 4., 2.9, 2.55, 1.9, 1.62, 1.44, .9, .3]); face = face[::4]; arc = arc[::3]
    if free: face = np.r_[face[face < 2.25], [2.6, 3.4, 4.6, 5.6, 7.4] if loose else np.r_[np.arange(2.3, 6.0, .105), np.arange(6.1, 8.5, .18)]]
    e = np.r_[np.zeros(len(deep)), 1 - np.cos(arc), face]; w = np.r_[deep, -1 + np.sin(arc), np.zeros(len(face))]; kind = np.r_[np.zeros(len(deep)), np.ones(len(arc)), np.full(len(face), 2.)]
    E, U, V = np.broadcast_arrays(e[:, None], cx[None], cy[None]); W = np.broadcast_to(w[:, None], E.shape).copy(); K = np.broadcast_to(kind[:, None], E.shape); NX, NY = np.broadcast_to(nx, E.shape), np.broadcast_to(ny, E.shape)
    chip = np.clip(vn(U * 1.7 + k, V * 1.7, k + 5) * 2.6 - .35, 0, 1) * np.where(V < SPRING - .3, ss(.2, .8, V), .38)      # pieces knocked off the edge, fist to head size
    R = .20 + .26 * np.clip(vn(U * .9 + k, V * .9, k) + .1, 0, 1) ** 1.5 + .52 * chip + .07 * vn(U * 3.6 + k, V * 3.6, k + 2.) * np.where(V < SPRING + 9, 1, 0); whole_ = np.zeros(U.shape, bool)
    for sx in (-1, 1):
        if (i, sx) not in BARE and not free: whole_ |= (np.sign(U) == sx) & (V > -.2) & (V < 3.6)
    R = np.where(whole_, np.minimum(R, .24 + .30 * np.clip(R - .24, 0, .5) + .09 * vn(U * 2.1 + k, V * 2.1, 61.)), R); R = np.maximum(R, .10);      # (beside a niche the edge is whole: broken back so far, it took the keeper's side with it)
    E = np.where(K == 1, E * R, E); W = np.where(K == 1, W * R, W); W = np.where(K == 0, np.minimum(W, -R), W); E = np.where(K == 2, np.maximum(E, R + (E - .3) * (4.3 - R) / 4.3), E)      # the edge is worn round, here more, there less
    # nothing here was ever true: the way leans, narrows and swells
    wob = .15 * vn(U * .45 + k, V * .45, W * .25) + .05 * vn(U * 1.3, V * 1.3 + k, W * .7); dug = ss(-.2, -1.2, W); hew = dug * (.13 * vn(U * .8, V * .8 + k, W * .75) + .10 * np.abs(vn(U * 1.7 + k, V * 1.7, W * 1.5)) + .22 * ss(-2., -9., W) * vn(U * .5, V * .5, W * .4 + k))
    out = E + wob - hew * 1.1 + .06 * dug - .75 * ss(-4.5, -9., W); bend = bent(i, W)
    out = out - STEP * ss(-1.44, -1.60, W) * ss(-2.62, -2.48, W) * (1 - .16 * np.abs(vn(U * 3.3 + k, V * 3.3, 47. + W)) - .10 * np.abs(vn(U * 3.9 + k, V * 3.9, 49. + W * 3)) - .22 * np.clip(vn(U * 1.9 + k, V * 1.9, 41.) + .1, 0, 1) - .55 * np.clip(vn(U * .8 + k, V * .8, 43.) - .42, 0, 1)) - .34 * ss(-4.1, -4.35, W) * ss(-5.3, -5.05, W) * (1 - .6 * np.clip(vn(U * 1.1 + k, V * 1.1, 45.) + .2, 0, 1))      # an inner arch left standing in the way: on its front burn the runes of the ward
    u, v = U + NX * out + bend, V + NY * out
    if free: v = v - 2.2 * ss(2.2, 7., E) * ss(.3, -1., V)      # (its foot goes down after the land)
    # the face: a sunk band for the name between two worn rolls, then rough-hewn, then the cave
    r = E; roll = lambda c, s: np.exp(-((r - c) / s) ** 2); gone = ss(.16, .42, vn(U * .7 + NX * r * .7 + k, V * .7 + NY * r * .7, 3. + k)); bite = np.clip(fbm(U * .8 + NX * r * .8 + k, V * .8 + NY * r * .8, 9., 5, 3) - .16, 0, 1)
    ragged = .06 * vn(U * 2.6 + NX * r * 2.6 + k, V * 2.6 + NY * r * 2.6, 21.) + .03 * vn(U * 7 + NX * r * 7, V * 7 + NY * r * 7 + k, 22.); up_ = V + NY * r; rr = r + ragged
    form = (i + i // 4) % 4; round_ = np.abs(np.arctan2(NX, NY)); brim = np.full(r.shape, 2.07)      # what the masons left standing over the name: 0 a round hood, 1 a gable, 2 a square block, 3 only a thin brow
    if form == 1: brim = 2.02 + .85 * np.clip(1 - round_ / .75, 0, 1)
    if form == 2: brim = np.where(V < SPRING, 2.15, np.minimum(2.15 / np.maximum(np.sin(round_), np.cos(round_)) + .55 * (1 / np.maximum(np.sin(round_), np.cos(round_)) - 1), 2.95))
    if form == 3: brim = brim - .22; hood *= .62
    H = .17 * ss(.40, .31, rr) * (1 - gone * .75) + hood * ss(1.56, 1.645, rr) * ss(brim + .17, brim, rr) * (1 - np.clip(gone * 1.15, 0, .92)) * (.78 + .34 * np.maximum(NY, 0)) - .12 * ss(.30, .40, rr) * ss(1.68, 1.57, rr)      # a worn inner edge, the band for the name sunk behind it, and a heavy hood standing out over both
    H = H + .24 * ss(.95, .80, up_ + ragged * 1.5 + .18 * vn(U * .8 + k, r * .8, 23.)) * ss(.2, .36, r) * ss(2.55, 2.38, rr) * (1 - .8 * ss(.1, .5, vn(U * 1.1 + k, r * 1.3, 24.)))      # on feet of thicker stone, what is left of them
    H = H - np.minimum(bite * .8, .22) * np.where((r > .36) & (r < 1.56) & (V + NY * r > SPRING), .22, 1.) + .13 * vn(u * .33 + k, v * .33, 1.) + .05 * vn(u * 1.1 + k, v * 1.1, 2.) - .05 * (v - 3) * .3
    H = H + .20 * ss(.165, .14, np.abs(np.arctan2(NX, NY)) + ragged * .3) * ss(1.50, 1.57, rr) * ss(2.62, 2.50, rr) * (form in (0, 2)) * (V >= SPRING)      # the keystone, where it still hangs
    # and at each gate other pieces of the outer roll have broken away (never of the name)
    lost = np.random.default_rng(700 + i); at_ = np.arctan2(NX, NY)
    for n_ in range(int(lost.integers(2, 5))):
        ang, wide_, far_ = lost.uniform(-1.9, 1.9), lost.uniform(.16, .40), lost.uniform(1.75, 2.15)
        if n_ == 0 and i % 4 == 1: ang, wide_, far_ = [-1, 1][i // 4 % 2] * lost.uniform(.5, 1.1), lost.uniform(.55, .75), 2.15      # here a third of the hood has come down
        d_ = np.hypot(np.where(V < SPRING, np.sign(U) * (math.pi / 2 + (SPRING - V) / 4.), at_) - ang, (r - far_) / 1.5) / wide_
        H = H - lost.uniform(.16, .30) * ss(1.08, .86, d_ + .30 * fbm(u * 1.5 + k, v * 1.5, 13., 7, 3)) * ss(1.38, 1.52, r)
    H = H - sunk * ss(brim + .68, brim + .23, r) + ss(1.9, 2.6, r) * (.22 * fbm(u * .9 + k, v * .9, 4., 9, 3) + .10)
    if r.max() > 2: P0 = world(u, v, np.zeros_like(u)); far = K == 2; far &= r > 1.9; q = np.zeros_like(u); q[far] = cliff(u[far], v[far], k) + .55 * ss(2.6, 4.6, r[far]) - 3.4 * ss(5.2, 8.6, r[far]) ** 1.4 + .3 if free else fronts(P0[far], o, *A); q = q if free else nd.gaussian_filter(q, (0, 1.2), mode='nearest'); H = np.where(far, H + (q - .30 - (0. if free else .7) * ss(3.0, 3.9, r) - H) * ss(brim + .23, brim + 1.23, r), H)
    if free:      # the frame, hewn out of the cliff
        vw = v + drawn(u, v, np.zeros_like(u)); crown = SPRING + HW + tall; out_, dress = framed(frame, u, vw, r, k, great > 1.2 and any((i, s_) not in BARE for s_ in (-1, 1)), crown); on = K == 2; soft = nd.gaussian_filter(H, (0, 9), mode='nearest') * .35 + np.clip(H[on & (r > 2)].mean(), -.2, .6) * .65
        H = np.where(on, H + (soft + .25 * (H - soft) - H) * dress * ss(1.7, 2.3, r) + out_, H)
    W = np.where(K == 0, W + H * ss(-1.2, -.3, W), W + H); W[0] -= .3; mid = u[0].mean(), -.9; u, v = u.copy(), v.copy(); u[0], v[0] = mid      # (the passage ends in the dark)
    deep_ = []      # the niches, half a metre into the jamb, each with a keeper in the round
    side_ = [-1, 1][(i * 7 // 3) % 2]
    for sx in (-1, 1):
        if (i, sx) in BARE or loose: continue
        if free:      # a great one, in an alcove of its own beside the arch
            x_, y_ = (u + lean * np.maximum(v, 0) - sx * (HW + BESIDE)) / great, (v + drawn(u, v, np.zeros_like(u)) - .1) / great; q = np.where(y_ < NICHE + .1, np.abs(x_), np.hypot(x_, y_ - NICHE - .1)) - .05 * vn(u * .9 + k, v * .9, 51.) - .03 * np.clip(vn(u * 3.3 + k, v * 3.3, 53.), 0, 1); on = (K == 2) & (r > 1.66)
            w0 = np.percentile(W[on & (q < .95) & (y_ > .1)], 62); pier = ss(1.02, .80, q) * on * np.clip((y_ + .5) / .4, 0, 1); n_ = ss(.72, .64, q) * np.clip((y_ + .10) / .05, 0, 1) * on; W = W + (w0 + .28 * (W - w0) + .10 * ss(.66, .76, q) - W) * pier
            sw = np.zeros_like(u); m_ = n_ > 0; sw[m_] = keepers.ground(i, sx, side_, x_[m_], y_[m_], (i, sx) in ROBBED and BROKEN - .1) * great; W = W * (1 - n_) + (w0 - SUNK * great + sw) * n_; deep_.append((sx, w0 - SUNK * great, n_)); continue
        x_, y_ = u - sx * (HW + .98), v - .35; q = np.where(y_ < NICHE, np.abs(x_), np.hypot(x_, y_ - NICHE)); q = q - .045 * vn(u * 1.9 + k, v * 1.9, 51.) - .035 * np.clip(vn(u * 5.3 + k, v * 5.3, 53.), 0, 1); n_ = ss(.66, .565, q) * np.clip((y_ + .13) / .06, 0, 1) * (K == 2); w0 = W[(K == 2) & (np.abs(x_) < .75) & (y_ > 0) & (y_ < 2.8)].mean(); sw = np.zeros_like(u); on = n_ > 0; sw[on] = keepers.ground(i, sx, side_, x_[on], y_[on], (i, sx) in ROBBED); W = W * (1 - n_) + (w0 - SUNK + sw) * n_; deep_.append((sx, w0 - SUNK, n_))
    smooth = world(u, v, W)
    # the picture's letters, in the points as well (soft: the picture has the edges)
    if not loose:
        h, _, _, ppm = height(door, i, 1, not free); h = np.clip(h, -.2, .3); low = np.arange(len(h))[:, None] > (HIGH + LOW - 3.55) * ppm; h = np.where(low, nd.gaussian_filter(h, .062 * ppm), nd.gaussian_filter(h, .030 * ppm))
        d = nd.map_coordinates(h, [(HIGH + LOW - v) * ppm - .5, (u + WIDE / 2) * ppm - .5], order=1, mode='nearest'); d = d * np.prod([1 - q[2] for q in deep_], 0) if deep_ else d; W = W + d * (K == 2) * ss(2.4, 2., r)
    P = world(u, v, W); n, m = u.shape; idx = np.arange(n * m).reshape(n, m); a, b, c, d_ = idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, 1:].ravel(), idx[1:, :-1].ravel(); T = np.r_[np.c_[a, b, c], np.c_[a, c, d_]]
    P, sm = P.reshape(-1, 3), smooth.reshape(-1, 3); f = np.cross(sm[T[:, 1]] - sm[T[:, 0]], sm[T[:, 2]] - sm[T[:, 0]]); mid = np.flatnonzero((r[:-1, :-1].ravel() > 1) & (r[:-1, :-1].ravel() < 1.5)); 
    if (f[mid] @ o).mean() < 0: T = T[:, [0, 2, 1]]; f = -f
    N = np.zeros_like(sm); [np.add.at(N, T[:, j], f) for j in range(3)]; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    way = np.r_[0, np.cumsum(np.hypot(np.diff(cx), np.diff(cy)))]; way = np.broadcast_to(way, u.shape); tun = K < 1
    uv = np.stack([np.where(tun, paced(W) / 4., (u + WIDE / 2) / WIDE), np.where(tun, way / 3.5, (HIGH + LOW - v) / HIGH), np.where(tun, len(SIGNS), i), ss(-8.9, -10.8, W)], -1).reshape(-1, 4)
    worked = np.where(K == 2, ss(2.6, 1.7, r + .5 * vn(u * .8 + k, v * .8, 6.)), 1.).ravel()
    if loose: return P, T
    # the passage's own floor, trodden hollow, soil banked against the walls; it runs out under the ground before the gate
    from scipy.spatial import cKDTree
    ground = (lambda x, z: np.zeros(np.shape(x))) if free else np.vectorize(lambda x, z: F.ground(x, z, -5., A[0], A[8], A[7], A[3]), otypes=[float]); steps = -5.5 - .40 * np.arange(9); fw = np.sort(np.r_[np.linspace(-DEEP, -9.3, 5), steps, steps - .05, steps - .09, steps - .27, np.linspace(-5.2, -4, 5), np.linspace(-3.75, 1.1, 27)]); fu = np.linspace(-1, 1, 47); fu = np.sign(fu) * np.abs(fu) ** .8; FU, FW = np.meshgrid(fu * (HW + 1.1), fw); FU = FU + bent(i, FW)
    q = world(FU, np.zeros_like(FU), FW); y = ground(q[..., 0], q[..., 2]); q[..., 1] = y; flat = q.reshape(-1, 3); near = np.flatnonzero((v.ravel() < 1.6) & (np.arange(n * m) >= m)); tree = cKDTree(P[near])
    far_, hit = tree.query(flat + [0, .15, 0]); far_ = np.hypot(*(flat - P[near][hit])[:, [0, 2]].T); wall_ = P[near][hit] - at; clear = np.abs(wall_ @ side - bent(i, wall_ @ o)) > np.abs(FU - bent(i, FW)).ravel()
    gap = np.clip(far_ * (clear | (FW.ravel() > 0)), 0, 3).reshape(FU.shape); lie = vn(FU * 1.1 + k, FW * .8, 11.); bank = (.34 + .26 * lie) * np.clip(1 - gap / (.75 + .35 * vn(FU + k, FW * 1.3, 12.)), 0, 1) ** 1.7 * ss(.55, -.5, FW) * np.where(FW > -.6, ss(1., .74, np.abs(fu)), 1.)
    rise = .185 * np.clip(np.stack([ss(s_ + .012, s_ - .05, FW + .035 * vn(FU * 1.3 + k, s_ * 3., 31.)) for s_ in steps]), 0, 1).sum(0); rise = rise - .05 * np.clip(1 - (fu / .55) ** 2, 0, 1) * ss(-5.4, -5.7, FW) - .16 * np.clip(vn(FU * 1.9 + k, FW * 2.3, 33.) - .22, 0, 1) * ss(-5.4, -5.6, FW)      # worn steps go up into the dark, hollow in the middle, a few broken (nobody walks here: the way beyond begins at 4.5 m)
    q[..., 1] = y + rise + .05 + bank + .05 * vn(FU * 1.1 + k, FW * 1.1, 7.) + .025 * vn(FU * 3 + k, FW * 3, 8.) - .24 * ss(.1, 1.0, FW); idx = np.arange(FU.size).reshape(FU.shape); a, b, c, d_ = idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, 1:].ravel(), idx[1:, :-1].ravel(); T2 = np.r_[np.c_[a, b, c], np.c_[a, c, d_]]; lay = q[..., 1].copy(); q = q.reshape(-1, 3); f = np.cross(q[T2[:, 1]] - q[T2[:, 0]], q[T2[:, 2]] - q[T2[:, 0]])
    # how far it is to the other surface (wall to ground, ground to wall): rides on the picture's number, 2.5 m = .4
    low_ = np.flatnonzero(v.ravel() < 3.); pl = P[low_]; up = ground(pl[:, 0] + o[0] * .25 * (K.ravel()[low_] == 2), pl[:, 2] + o[2] * .25 * (K.ravel()[low_] == 2)); d2, at2 = cKDTree(q[:, [0, 2]]).query(pl[:, [0, 2]]); up = np.where(d2 < .5, np.maximum(up, lay.ravel()[at2]), up); lift = np.ones(n * m); lift[low_] = np.clip((pl[:, 1] - up) / 2.5, 0, 1); uv[:, 2] += lift * .4
    if f[:, 1].mean() < 0: T2 = T2[:, [0, 2, 1]]; f = -f
    N2 = np.zeros_like(q); [np.add.at(N2, T2[:, j], f) for j in range(3)]; N2 /= np.linalg.norm(N2, axis=1, keepdims=True) + 1e-9
    uv2 = np.stack([paced(FW) / 4., FU / 3.5, len(SIGNS) + np.clip(gap / 2.5, 0, 1) * .4, ss(-8.9, -10.8, FW)], -1).reshape(-1, 4)
    if free: return np.vstack([P, q]), np.vstack([N, N2]), np.vstack([T, T2 + len(P)]), np.vstack([uv, uv2]), np.r_[worked, np.full(len(q), 2.)], dict(u=u + lean * np.maximum(v, 0), v=v + drawn(u, v, np.zeros_like(u)) * (K == 2), w=W, k=K, great=great, tall=tall, lean=lean, keepers=[(sx, w0) for sx, w0, _ in deep_], side=side_)
    for sx, w0, _ in deep_:
        Pf, Nf, Tf = keepers.body(i, sx, side_, .62 if (i, sx) in ROBBED else None); u_, v_ = Pf[:, 0] + sx * (HW + .98), Pf[:, 1] + .35; pf = world(u_, v_, w0 + Pf[:, 2]); nf = Nf[:, :1] * side + Nf[:, 1:2] * np.array([0, 1., 0]) + Nf[:, 2:] * o; m_ = len(P); P, N = np.vstack([P, pf]), np.vstack([N, nf / (np.linalg.norm(nf, axis=1, keepdims=True) + 1e-9)]); worked = np.r_[worked, np.ones(len(pf))]
        f = np.cross(pf[Tf[:, 1]] - pf[Tf[:, 0]], pf[Tf[:, 2]] - pf[Tf[:, 0]]); f0 = np.einsum('ij,ij->i', f, nf[Tf[:, 0]]).sum(); t0 = np.einsum('ij,ij->i', np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), N[T[:, 0]]).sum(); Tf = Tf[:, ::-1] if f0 * t0 < 0 else Tf      # (wound the way the rest is)
        T = np.vstack([T, Tf + m_]); uv = np.vstack([uv, np.stack([(u_ + WIDE / 2) / WIDE, (HIGH + LOW - v_) / HIGH, np.full(len(pf), i + .4), -1. - 1.5 * np.clip(Pf[:, 2], 0, .6)], -1)])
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
        if sys.argv[1] == 'ward': ward(); sys.exit()
        if sys.argv[1] == 'keepers': keepers.pictures(ROOT + '/art/cave/keepers.webp'); sys.exit()
        if sys.argv[1] == 'way':      # only the passages' picture, into the sheet that is there
            f = ROOT + '/art/cave/gates.webp'; Image.MAX_IMAGE_PIXELS = None; im = np.array(Image.open(f).convert('RGBA')); im[PY * 6:, PX * 2:] = one(None); Image.fromarray(im, 'RGBA').save(f, quality=93, method=4, exact=True, use_sharp_yuv=True); sys.exit()
        for a in sys.argv[1:]:
            q = one((doors[int(a)], int(a))) / 255.; nx, ny = q[..., 0] * 2 - 1, q[..., 1] * 2 - 1; nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1)); l = np.clip(nx * -.45 + ny * -.5 + nz * .74, 0, 1) * np.clip(.3 + q[..., 2] * 1.4, 0, 1) * (1 - .35 * q[..., 3]); Image.fromarray((l * 230).astype(np.uint8)).save(f'/tmp/cave/gate_{a}.png')
    else: paint(doors); ward(); keepers.pictures(ROOT + '/art/cave/keepers.webp')
