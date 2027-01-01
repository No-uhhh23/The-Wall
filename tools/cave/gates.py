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
    W, H = PX * S, PY * S; ppm = W / WIDE; im = Image.new('L', (W, H)); d = ImageDraw.Draw(im); cx, cy = W / 2 + side * (HW + .98) * ppm, H - (1.466 - LOW) * ppm; k = .30 * ppm
    for l in SIGNS[key]:
        q = [(cx + x * k, cy - y * k) for x, y in l]; w = int(.056 * ppm); d.line(q, fill=255, width=w, joint='curve')
        for x, y in (q[0], q[-1]): d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)
    return np.asarray(im, np.float32) / 255


def cut(mask, ppm, seed, slope, deepest, ragged):
    """A V cut where the mask is, its edges gone ragged."""
    m = nd.gaussian_filter(mask, .006 * ppm) + ragged * noise(mask.shape, .07 * ppm, seed, 3); m = m > .5; return np.minimum(nd.distance_transform_edt(m) / ppm * slope, deepest), m


@njit
def _near(a, b, k): h = max(k - abs(a - b), 0.) / k; return min(a, b) - h * h * k * .25      # two shapes melted together
@njit
def _less(a, b, k): h = max(k - abs(a + b), 0.) / k; return max(a, -b) + h * h * k * .25      # one taken out of the other
@njit
def _egg(x, y, z, cx, cy, cz, a, b, c): x = (x - cx) / a; y = (y - cy) / b; z = (z - cz) / c; q = math.sqrt(x * x + y * y + z * z); g = math.sqrt((x / a) ** 2 + (y / b) ** 2 + (z / c) ** 2); return q * (q - 1) / (g + 1e-6)
@njit
def _limb(x, y, z, ax, ay, az, bx, by, bz, r0, r1): dx, dy, dz = bx - ax, by - ay, bz - az; t = ((x - ax) * dx + (y - ay) * dy + (z - az) * dz) / (dx * dx + dy * dy + dz * dz); t = min(max(t, 0.), 1.); return math.sqrt((x - ax - t * dx) ** 2 + (y - ay - t * dy) ** 2 + (z - az - t * dz) ** 2) - r0 - (r1 - r0) * t
@njit
def _box(x, y, z, a, b, c): x, y, z = abs(x) - a, abs(y) - b, abs(z) - c; return math.sqrt(max(x, 0.) ** 2 + max(y, 0.) ** 2 + max(z, 0.) ** 2) + min(max(x, y, z), 0.)


@njit
def _keeper(x, y, z, kind, tablet, ph):
    """One who stands in a jamb, 2.95 m with what is on the head: 0 hooded, 1 crowned, 2 antlered, 3 helmed. Distance; z out of the wall."""
    s = 1. if x > 0 else -1.; X = abs(x); staff = kind == 2 and not tablet
    # the robe: narrow at the belt, wide at the hem, its folds running down from the belt and breaking over the feet
    t = min(max(y / 1.55, 0.), 1.); wx = .41 - .13 * t + (.05 * (y - 1.55) / .5 if y > 1.55 else 0.); wz = .25 - .05 * t; a = math.atan2(x, z + .02); low = min(max((1.62 - y) / .5, 0.), 1.)
    turn_ = a * 3.6 + .9 * math.sin(a * 1.7 + ph * 2) + .55 * math.sin(y * 1.9 + ph + a) + ph; edge = 1 - abs(math.sin(turn_)); part = .35 + .65 * math.sin(turn_ * .5 + ph + .8 * math.sin(y * 1.3)) ** 2; edge2 = 1 - abs(math.sin(turn_ * 2.3 + 1.1 * math.sin(y * 3.1 + ph)))
    d = (math.sqrt((x / wx) ** 2 + (z / wz) ** 2) - 1) * .2 + (.050 - .085 * edge ** 2.2 * part - .022 * edge2 ** 3 * (1 - part)) * low * min(y / .12 + .45, 1.) + .016 * max(math.sin(y * 21 + a * 5 + ph), 0.) ** 3 * min(max((.55 - y) / .3, 0.), 1.); d = max(d, y - 2.1, -y)
    d = _near(d, _egg(x, y, z, 0, 1.86, .06, .30, .30, .20), .08); belt = math.sqrt((x / .285) ** 2 + (z / .205) ** 2) - 1; d = min(d, max(belt * .2 - .012, abs(y - 1.58) - .035))
    d = _near(d, _limb(X, y, z, 0, 2.06, .05, .27, 2.02, .04, .13, .12), .08); d = min(d, _egg(X, y, z, .125, .035, .22, .070, .045, .13))
    if y > 1.6 and z > 0: d = d - .016 * max(math.sin((y * 1.0 + .75 * X + .03 * math.sin(x * 9 + ph)) * 46 + ph), 0.) ** 1.5 * min(max((2.08 - y) / .1, 0.), 1.) * min((y - 1.6) / .06, 1.)      # cloth hanging across the chest
    d = min(d, max(abs(math.sqrt((x / .17) ** 2 + ((z - .03) / .15) ** 2) - 1) * .15 - .020, abs(y - 2.10 + .35 * max(z, 0.)) - .030))      # a collar
    # sleeves, with the cuff hanging, and hands
    if tablet: hx, hy, hz = .33, .98, .28
    elif staff and s > 0: hx, hy, hz = .33, 1.62, .27
    elif staff: hx, hy, hz = .05, 1.78, .26
    else: hx, hy, hz = .055, 1.50 + .05 * s, .30
    arm = _limb(X, y, z, .34, 2.0, .05, .41, 1.60, .10, .105, .09); arm = _near(arm, _limb(X, y, z, .41, 1.60, .10, hx + .07 * (hx < .2), hy, hz - .06, .085, .085), .05); cuff = _limb(X, y, z, hx * .5 + .17, hy - .03, hz - .09, hx * .5 + .20, hy - (.10 if tablet else .30), hz - .12, .075, .035); arm = _near(arm, cuff, .06) + .007 * math.sin(y * 38 + X * 25)
    d = _less(d, arm - .022, .01) if arm > 0 else d; d = min(d, arm)      # (a groove round the arm: it lies on the robe)
    # the head, larger than life as the old masons liked it: a face one can read from below
    d0 = d; BIG = 1.30; x = x / BIG; X = X / BIG; y = 2.33 + (y - 2.33) / BIG; z = .03 + (z - .03) / BIG; d = 1e3; c = 2.53; hd = _egg(x, y, z, 0, c, .10, .135, .195, .155); hd = _near(hd, _egg(x, y, z, 0, c - .095, .130, .096, .112, .115), .05); hd = _near(hd, _egg(X, y, z, .068, c - .032, .190, .044, .032, .038), .03)      # skull, jaw, cheekbones
    hd = _near(hd, _limb(X, y, z, .004, c + .048, .254, .092, c + .034, .204, .024, .018), .014); hd = _less(hd, _egg(X, y, z, .052, c + .004, .258, .040, .027, .038), .010)      # brow and sockets
    lid = _egg(X, y, z, .052, c + .001, .206, .031, .020, .028); lid = _less(lid, _limb(X, y, z, .028, c - .005, .240, .078, c - .003, .226, .003, .002), .004); hd = _near(hd, lid, .006)      # closed eyes
    hd = _near(hd, _limb(x, y, z, 0, c + .034, .248, 0, c - .062, .286, .013, .022), .012); hd = _near(hd, _egg(X, y, z, .022, c - .068, .262, .018, .015, .020), .006)      # nose
    hd = _less(hd, _limb(X, y, z, .034, c - .068, .262, .060, c - .126, .232, .009, .005), .010)      # the line from nose to mouth
    hd = _near(hd, _limb(X, y, z, 0, c - .106, .254, .040, c - .114, .232, .014, .005), .004); hd = _near(hd, _limb(X, y, z, 0, c - .134, .250, .034, c - .124, .232, .015, .005), .004); hd = _near(hd, _egg(x, y, z, 0, c - .178, .214, .044, .030, .038), .02)
    hd = _near(hd, _limb(x, y, z, 0, 2.05, .05, 0, 2.4, .08, .08, .07), .05)
    if kind in (1, 3) and not (kind == 3 and tablet):      # a beard in long locks, and what grows over the lip
        lock = .010 * math.sin(x * 88 + 1.6 * math.sin(y * 17 + X * 9)) + .004 * math.sin(x * 190 + 2 * math.sin(y * 23)); t = min(max((c - .12 - y) / .36, 0.), 1.); b = (math.sqrt((x / (.100 * (1 - .72 * t ** 1.4) + .004)) ** 2 + ((z - .165 - .03 * t) / (.088 * (1 - .55 * t) + .004)) ** 2) - 1) * .045 + lock; b = max(b, y - (c - .118 + .35 * X), c - .49 - y); hd = _near(hd, b, .012)
        hd = _near(hd, _limb(X, y, z, .003, c - .088, .262, .066, c - .150, .226, .014, .006) + .003 * math.sin(X * 210 + y * 60), .006)
    d = hd
    if kind == 0:
        up = min(max((y - c) / .40, 0.), 1.); hood = _egg(x / (1 - .42 * up), y, z, 0, c + .03, .05, .235, .41, .215); hood = _near(hood, _egg(x, y, z, 0, 2.12, .05, .36, .17, .225), .10); hood = _less(hood, _egg(x / (1 - .35 * up), y, z, 0, c - .03, .30, .135, .235, .215), .03); d = min(d, hood + .006 * math.sin(a * 21))
    if kind == 1:
        q = math.sqrt((x / .150) ** 2 + ((z - .10) / .170) ** 2); d = min(d, max((abs(q - 1) * .15 - .016), abs(y - c - .135) - .035))
        for k in range(-3, 4): u = k * .46; d = min(d, _limb(x, y, z, math.sin(u) * .155, c + .15, .10 + math.cos(u) * .172, math.sin(u) * .175, c + .29 - .012 * abs(k), .10 + math.cos(u) * .18, .024, .007))
        for k in range(3): d = _near(d, _limb(X, y, z, .13 + k * .01, c + .05, .11, .165 - k * .03, c - .40 - k * .05, .18 + k * .025, .034, .009) + .004 * math.sin(X * 160 + y * 24 + 2 * math.sin(y * 13)), .02)      # hair to the chest
    if kind == 2:
        for q in ((.07, .15, .18, .31, .030, .024), (.18, .31, .20, .47, .024, .010), (.18, .31, .30, .36, .020, .009), (.12, .22, .09, .38, .020, .009)): d = min(d, _limb(X, y, z, q[0], c + q[1], .12, q[2], c + q[3], .16, q[4], q[5]))
        for k in range(3): d = _near(d, _limb(X, y, z, .125, c + .08 - k * .02, .12, .19 - k * .05, c - .52 + k * .03, .17 + k * .03, .038, .009) + .004 * math.sin(X * 160 + y * 24 + 2 * math.sin(y * 13)), .02)
        d = _near(d, _egg(X, y, z, .22, 2.04, .07, .20, .11, .17) + .016 * math.sin(x * 46 + 2 * math.sin(y * 33)) * math.sin(y * 30), .04)      # a pelt on the shoulders
    if kind == 3:
        h = _egg(x, y, z, 0, c + .03, .09, .172, .245, .195); h = max(h, c - .16 - y); h = _less(h, _box(x, y - c - .030, z - .30, .115, .014, .09), .01); h = _less(h, _box(x, y - c + .09, z - .30, .012, .11, .09), .01); h = min(h, _limb(x, y, z, 0, c + .30, .06, 0, c + .07, .285, .020, .016)); d = min(d, h); d = min(d, _egg(X, y, z, .33, 2.07, .06, .155, .105, .16)); d = min(d, _egg(X, y, z, .35, 1.97, .07, .135, .09, .145))
    x = x * BIG; X = X * BIG; y = 2.33 + (y - 2.33) * BIG; z = .03 + (z - .03) * BIG; d = _near(d0, d * BIG, .03)
    for k in range(4):      # fingers
        hand = _limb(x, y, z, s * (hx + .035), hy - .045 + .030 * k, hz + .035, s * (hx - .040), hy - .050 + .030 * k, hz + .048, .0165, .014); d = _near(d, hand, .008)
    if tablet:
        q = math.sqrt(x * x + (y - 1.20) ** 2); d = min(d, max(q - .400, z - .315, -z)); d = min(d, math.sqrt((q - .380) ** 2 + (z - .315) ** 2) - .026)
        for k in range(4): d = min(d, _limb(X, y, z, .395 - .012 * k, .93 + .036 * k, .29, .325 - .012 * k, .96 + .036 * k, .340, .019, .016))
    elif staff: d = min(d, _limb(x, y, z, .33, .03, .27, .33, 2.30, .27, .026, .022)); d = min(d, abs(math.sqrt((x - .33) ** 2 + (y - 2.42) ** 2) - .085) + abs(z - .27) * .7 - .022)
    elif kind == 0: d = min(d, _limb(x, y, z, 0, 1.45, .32, 0, 1.24, .32, .010, .010)); q = _box(x, y - 1.05, z - .30, .095, .135, .07); q = _less(q, _box(x, y - 1.05, z - .38, .055, .095, .03), .01); d = min(d, q); d = min(d, _egg(x, y, z, 0, 1.19, .30, .125, .055, .10)); d = min(d, _egg(x, y, z, 0, 1.03, .34, .022, .05, .03))
    else: w = .050 * min(max((y - .08) / .22, 0.), 1.); d = min(d, max(abs(x) + max(z - .335, 0.) * .9 - w, y - 1.38, .1 - y, z - .375)); d = min(d, _limb(X, y, z, 0, 1.385, .33, .21, 1.40, .31, .026, .032)); d = min(d, _limb(x, y, z, 0, 1.38, .33, 0, 1.68, .33, .022, .022)); d = min(d, _egg(x, y, z, 0, 1.71, .33, .045, .045, .04))
    return d


@njit(parallel=True)
def keeper(x, y, kind, tablet, ph):
    """Height of the figure over the ground of its niche, in metres, x and y from its feet."""
    out = np.zeros(x.shape)
    for i in prange(x.shape[0]):
        for j in range(x.shape[1]):
            z = .46
            for _ in range(70):
                q = .93 * _keeper(x[i, j] / .93, y[i, j] / .93, z / .93, kind, tablet, ph)
                if q < .0015 or z <= 0: break
                z -= max(q * .7, .0015)
            out[i, j] = max(z, 0.)
    return out


BARE = {(1, -1), (1, 1), (8, -1), (8, 1), (13, -1), (13, 1), (4, -1), (14, -1), (17, 1)}      # jambs that never had a keeper (the shader knows them too: BARE)
ROBBED = {(2, -1), (6, 1), (12, -1), (19, 1)}      # only the feet are left: someone carried the rest away
kind_of = lambda i, sx: (i * 3 + i // 4 + (sx > 0) * (i % 2)) % 4


@njit(parallel=True)
def _block(xs, ys, zs, kind, tablet, ph, cut, seed):
    """Distance to one of them in the round, as worn as its place is old."""
    out = np.empty((len(xs), len(ys), len(zs)), np.float32)
    for a in prange(len(xs)):
        for b in range(len(ys)):
            for c in range(len(zs)):
                x, y, z = xs[a], ys[b], zs[c]
                x1 = x + .010 * F.vn(x * 5, y * 5, z * 5, seed); y1 = y + .010 * F.vn(x * 5, y * 5, z * 5, seed + 1)
                d = .93 * _keeper(x1 / .93, y1 / .93, z / .93, kind, tablet, ph)
                chip = F.vn(x * 9, y * 9, z * 9, seed + 2) * .6 + F.vn(x * 21, y * 21, z * 21, seed + 3) * .4
                d = d + .030 * max(chip - .42, 0.) + .003 * F.vn(x * 30, y * 30, z * 30, seed + 4)      # knocks
                if cut > 0: d = max(d, y - cut - .25 * x - .09 * F.vn(x * 3.5, 1., z * 6, seed + 5) - .03 * F.vn(x * 14, 1., z * 14, seed + 6))
                out[a, b, c] = d
    return out


def figure(i, sx, side, step=.015):
    """One keeper as a body, metres from its feet, x and y as in the picture, z out of the wall: points, normals, triangles."""
    from skimage.measure import marching_cubes
    kind = kind_of(i, sx); ph = kind * 1.7 + (sx == side); xs, ys, zs = np.arange(-.60, .601, step), np.arange(-.04, 3.25, step), np.arange(-.08, .52, step)
    D = _block(xs, ys, zs, kind, sx == side, ph, .62 if (i, sx) in ROBBED else 0., 300 + i * 2 + (sx > 0)); seen = nd.gaussian_filter(D[:, :, zs > 0].min(2), 1.2)[..., None]; wave = .035 * nd.gaussian_filter(np.random.default_rng(i * 2 + (sx > 0)).normal(size=D.shape[:2]), 7)[..., None] * 20; fillet = (.125 + .6 * wave) * np.clip((3.15 - ys) / .6, .25, 1)[None, :, None] * np.clip(1 - zs / .15, 0, 1) ** 2.6; wild = nd.gaussian_filter(np.random.default_rng(90 + i).normal(size=D.shape), 5) * 103 * .035; block = np.maximum(ys[None, :, None] - .07 - .9 * np.abs(wild) - .10 * np.abs(xs[:, None, None]), zs - .38 + .45 * wild); D = np.minimum(np.minimum(D, np.maximum(seen - fillet + .06 * wild, zs - .14)), block).astype(np.float32); D[[0, -1]] = np.maximum(D[[0, -1]], .004); D[:, [0, -1]] = np.maximum(D[:, [0, -1]], .004); D[:, :, -1] = np.maximum(D[:, :, -1], .004)      # (they were never cut free: the stone runs out from behind them, and lies unhewn at their feet)
    P, T, N, _ = marching_cubes(D, 0., spacing=(step,) * 3); P = P + [xs[0], ys[0], zs[0]]
    T = T[(P[T][:, :, 2].max(1) > -.035)]; u, T = np.unique(T, return_inverse=True); T = T.reshape(-1, 3); P, N = P[u], N[u]
    c = D.shape; q = np.clip(np.round((P - [xs[0], ys[0], zs[0]]) / step).astype(int), 1, np.array(c) - 2); N = np.stack([D[q[:, 0] + 1, q[:, 1], q[:, 2]] - D[q[:, 0] - 1, q[:, 1], q[:, 2]], D[q[:, 0], q[:, 1] + 1, q[:, 2]] - D[q[:, 0], q[:, 1] - 1, q[:, 2]], D[q[:, 0], q[:, 1], q[:, 2] + 1] - D[q[:, 0], q[:, 1], q[:, 2] - 1]], 1).astype(float)
    import fast_simplification; from scipy.spatial import cKDTree      # (pip: scikit-image, fast-simplification)
    Q, T = fast_simplification.simplify(P.astype(np.float32), T.astype(np.int32), target_count=min(10000, len(T) // 4)); N = N[cKDTree(P).query(Q)[1]]; P, T = Q.astype(float), T.astype(int); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    return P, N, T


def keepers(X, Y, i, ppm, side, s):
    """Both of them in their niches, as the ages have left them. Height in metres, and where the niche is."""
    r = np.random.default_rng(1200 + i); H = np.zeros(X.shape, np.float32); M = np.zeros(X.shape, np.float32); K = np.zeros(X.shape, np.float32); base = .35
    for sx in (-1, 1):
        if (i, sx) in BARE: continue
        o = dict(kind=kind_of(i, sx), ph=0.);  o['ph'] = o['kind'] * 1.7 + (sx == side); a = (np.abs(X - sx * (HW + .98)) < .62) & (Y > base - .15) & (Y < base + 3.25); iy, ix = np.nonzero(a); b = np.s_[iy.min():iy.max() + 1, ix.min():ix.max() + 1]; x, y = X[b] - sx * (HW + .98), Y[b] - base
        x = x + .005 * noise(x.shape, .18 * ppm, s + 40 + sx); y = y + .006 * noise(x.shape, .20 * ppm, s + 43 + sx); f = .80 * keeper(x, y, o['kind'], sx == side, o['ph']); old = np.clip(noise(x.shape, .55 * ppm, s + 46 + sx, 4), -1, 1); whole = (f > .01).astype(np.float32); flake = np.clip(noise(x.shape, .12 * ppm, s + 49 + sx, 4) - .55, 0, 1); whole *= 1 - np.clip(flake * 3, 0, .8)
        f = nd.gaussian_filter(f, .005 * ppm); f = f * (1 - .15 * np.clip(old, 0, 1)) - .02 * flake * (f > .02)
        cut_ = None
        if False: cut_ = 2.30 + .10 * noise(x.shape, .35 * ppm, s + 52 + sx); f = np.where(y > cut_, np.where((np.abs(x + .02) < .10) & (y < cut_ + .10 + .08 * noise(x.shape, .12 * ppm, s + 56 + sx)), .10 + .03 * noise(x.shape, .10 * ppm, s + 55 + sx), 0), f)      # one has lost the head
        elif (i, sx) in ROBBED: cut_ = .62 + .25 * x + .07 * noise(x.shape, .30 * ppm, s + 52 + sx); f = np.where(y > cut_, .012 * np.clip(noise(x.shape, .2 * ppm, s + 55 + sx), 0, 1), f)      # of these only the feet are left: someone carried the rest away
        if cut_ is not None: whole *= (y < cut_ - .01)
        K[b] = nd.gaussian_filter(whole, .006 * ppm); edge = .56 + .025 * noise(x.shape, .35 * ppm, s + 58 + sx); q = np.where(y < 2.60, np.abs(x), np.hypot(x, y - 2.60)); n = np.clip((edge - q) / .035, 0, 1) * np.clip((y + .08) / .05, 0, 1)
        H[b] = -.10 * n; M[b] = n
    return H, M, K


def height(door, i, S=2):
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
    stand, niche, whole = keepers(X, Y, i, ppm, side, s); h = h * (1 - .93 * niche) + stand - b * .6 * niche      # (the keepers themselves stand there as bodies: figure)
    dirt = np.clip(.5 + .8 * noise(sh, .5 * ppm, s + 11, 4, (3.2, 1)), 0, 1) * np.clip((e + .3) / .6, 0, 1); foot = np.clip((1.3 + .5 * noise(sh, .5 * ppm, s + 12) - Y) / 1.1, 0, 1)      # runs of soot and lime down the face, mud at its foot
    own = np.random.default_rng(500 + i); dirt = np.clip(dirt * own.uniform(.7, 1.35), 0, 1)
    for sx in ([-1, 1][i % 2], -[-1, 1][i % 2])[:1 if i % 3 == 2 else 2]:      # soot over the candles (model.Things.candles)
        up = np.clip((Y - .35) / 3.6, 0, 1); dirt = np.maximum(dirt, own.uniform(.8, 1.) * np.exp(-((X - sx * 3.45 - .25 * noise(sh, .9 * ppm, s + 14)) / (.22 + .55 * up)) ** 2) * (1 - up) ** .8 * np.clip((Y - .25) / .4, 0, 1) * (1 + .35 * noise(sh, .25 * ppm, s + 15)))
    for _ in range(int(own.integers(2, 6))):      # damp has run down here and there
        x0, y0, w0 = own.uniform(-4.4, 4.4), own.uniform(3., 7.8), own.uniform(.05, .22); dirt = np.maximum(dirt, .85 * np.exp(-((X - x0 - .12 * noise(sh, .8 * ppm, s + 16)) / w0) ** 2) * np.clip((y0 - Y) / .5, 0, 1) * np.clip(Y / y0 + .15, 0, 1) * (.8 + .4 * noise(sh, .3 * ppm, s + 17, 3, (4, 1))))
    dirt = np.clip(dirt, 0, 1)
    return h, np.clip(nd.gaussian_filter(np.maximum(m * fade, m2 * np.clip(b / .02, 0, 1)).astype(np.float32), .008 * ppm), 0, 1), np.clip(dirt * .75 + foot * .7 + .55 * np.clip(g / .05, 0, 1), 0, 1) * (1 - niche) + niche * whole * (1 - np.clip(nd.gaussian_filter((m2 > 0).astype(np.float32), .015 * ppm) * 3, 0, 1)), ppm      # (in the niches: how whole the keeper is there; its features are in keepers.webp)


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
        from scipy.spatial import cKDTree      # and where the adze bit: shallow scoops side by side, each with its own tilt
        C = r.random((170, 2)) * [3.5, 4.]; t3 = np.array([[a, b] for a in (-3.5, 0, 3.5) for b in (-4., 0, 4.)]); CC = (C[None] + t3[:, None]).reshape(-1, 2); Yp, Xp = np.meshgrid((np.arange(PY) + .5) / PY * 3.5, (np.arange(PX) + .5) / PX * 4., indexing='ij'); bend_ = lambda sd: (nd.gaussian_filter(np.random.default_rng(sd).random((PY, PX)), 9, mode='wrap') - .5) * 1.1
        pt = np.stack([Yp + bend_(11), Xp + bend_(12)], -1).reshape(-1, 2); dd, who = cKDTree(CC * [1, .8]).query(pt * [1, .8]); tilt = r.normal(size=(170, 2)) * [.085, .075]; lift_ = r.normal(size=170) * .005; off = pt - CC[who]; who = who % 170
        scoop = (1.1 * dd ** 2 + lift_[who] + (off * tilt[who]).sum(1)).reshape(PY, PX); scoop = nd.gaussian_filter(scoop, 1.4, mode='wrap')
        h = scoop + .10 * strokes((PY, PX), ppm, L, True) * np.clip(.75 + 9 * (nd.gaussian_filter(np.random.default_rng(6).random((PY, PX)), 30, mode='wrap') - .5) * 3, .15, 1); n = nd.gaussian_filter(np.random.default_rng(8).random((PY, PX)), 14, mode='wrap'); h = h * 1.25 + (n - .5) * .4; q = encode(h, 0., np.clip(.5 + (nd.gaussian_filter(np.random.default_rng(9).random((PY, PX)), 40, mode='wrap') - .5) * 40, 0, 1), ppm, S, True); q[..., 2] = 128 + (q[..., 2] - 128.) * .40; return q      # (half as dark as the face's: a little dirt lies in them)
    return encode(*height(*q))


def statues():
    """The eight keepers, finer than a gate's picture can hold them: kind across, with the tablet below. 1.2 by 3.4 m each."""
    W_, H_, S = 384, 1088, 2; ppm = 320 * S; x = ((np.arange(W_ * S) + .5) / ppm - .6)[None].repeat(H_ * S, 0); y = (3.25 - (np.arange(H_ * S) + .5) / ppm)[:, None].repeat(W_ * S, 1); L = []
    for tablet in (False, True):
        for kind in range(4):
            r = 60 + kind + 4 * tablet; f = keeper(x, y, kind, tablet, kind * 1.7 + tablet); on = f > .01; q_ = np.random.default_rng(r + 40); C = q_.random((1500, 2)) * [1.2, 3.4] + [-.6, -.15]; pt = np.stack([x + .012 * noise(x.shape, .05 * ppm, r + 50, 2), y + .012 * noise(x.shape, .05 * ppm, r + 51, 2)], -1).reshape(-1, 2); from scipy.spatial import cKDTree; _, who = cKDTree(C * [1, .7]).query(pt * [1, .7]); facet = ((pt - C[who]) * (q_.normal(size=(1500, 2)) * .16)[who]).sum(1).reshape(x.shape) + (q_.normal(size=1500) * .0022)[who].reshape(x.shape)      # struck with a flat chisel: small planes, each its own way
            f = nd.gaussian_filter(.8 * f + .6 * facet * on, .0025 * ppm) + on * (.0035 * noise(x.shape, .07 * ppm, r, 5) - .010 * np.clip(noise(x.shape, .05 * ppm, r + 20, 3) - .45, 0, 1)); q = encode(np.where(on, f - nd.gaussian_filter(f * on, .030 * ppm) / (nd.gaussian_filter(on * 1., .030 * ppm) + 1e-3), 0), 0., on.astype(float), ppm, S)      # (the large shapes are in the body)
            low = nd.gaussian_filter(f, .030 * ppm); hol = np.clip(.55 + (f - low) * 14 + (f - nd.gaussian_filter(f, .010 * ppm)) * 22, 0, 1).reshape(H_, S, W_, S).mean((1, 3)); q[..., 2] = (hol * 255).astype(np.uint8); L.append(q)
    Image.fromarray(np.vstack([np.hstack(L[:4]), np.hstack(L[4:])]), 'RGBA').save(ROOT + '/art/cave/keepers.webp', quality=92, method=4, exact=True, use_sharp_yuv=True)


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


def sheet(i, door, A, loose=False):
    """One gate: points, normals, triangles, picture place (u, v, layer, gloom), how much is worked stone. loose: a coarse one to bump into."""
    o = np.array(door['out'], float); at = np.array(door['p'], float); side = np.array([o[2], 0, -o[0]]); k = i * 13.7; step = 3 if loose else 1
    own = np.random.default_rng(900 + i); tall, lean, hood, sunk = own.uniform(-.55, 1.0), own.uniform(-.05, .05), own.uniform(.38, .58), own.uniform(.30, .42)      # no two alike: one head pointed, one flat, one that leans, a heavy hood or a slight one
    def world(u, v, w): t = ss(SPRING - .9, SPRING + HW, v) * tall * np.clip(1 - np.abs(u - bent(i, w)) / 3.4, 0, 1); return at + (u + lean * np.maximum(v, 0))[..., None] * side + (v + t)[..., None] * [0, 1, 0] + w[..., None] * o
    # across: from the left foot over the head to the right foot
    legs = np.linspace(-1., SPRING, 52)[:-1]; th = np.linspace(math.pi, 0, 169); cx = np.r_[np.full(51, -HW), np.cos(th) * HW, np.full(51, HW)]; cy = np.r_[legs, SPRING + np.sin(th) * HW, legs[::-1]]; nx = np.r_[np.full(51, -1.), np.cos(th), np.full(51, 1.)]; ny = np.r_[np.zeros(51), np.sin(th), np.zeros(51)]
    ci = np.unique(np.r_[np.arange(0, len(cx), step), len(cx) - 1]); cx, cy, nx, ny = cx[ci], cy[ci], nx[ci], ny[ci]
    # outward: up the passage, round the edge, over the face
    deep = -np.r_[np.linspace(DEEP, 5.6, 10), 5.3, 5.18, 5.05, 4.7, 4.35, 4.27, 4.19, 4.1, 3.8, 3.3, 2.9, 2.62, 2.50, 2.30, 2.0, 1.76, 1.64, 1.61, 1.58, 1.55, 1.52, 1.49, 1.46, 1.42, 1.30, np.linspace(1.1, .3, 5)]; face = np.r_[.30, .36, .405, .45, np.arange(.52, 1.50, .07), np.arange(1.52, 1.74, .035), np.arange(1.77, 2.13, .06), np.arange(2.2, 2.65, .12), np.linspace(2.78, 4.6, 9)]; arc = np.linspace(0, math.pi / 2, 7)
    if loose: deep = -np.array([DEEP, 9., 7., 5.4, 4., 2.9, 2.55, 1.9, 1.62, 1.44, .9, .3]); face = face[::4]; arc = arc[::3]
    e = np.r_[np.zeros(len(deep)), 1 - np.cos(arc), face]; w = np.r_[deep, -1 + np.sin(arc), np.zeros(len(face))]; kind = np.r_[np.zeros(len(deep)), np.ones(len(arc)), np.full(len(face), 2.)]
    E, U, V = np.broadcast_arrays(e[:, None], cx[None], cy[None]); W = np.broadcast_to(w[:, None], E.shape).copy(); K = np.broadcast_to(kind[:, None], E.shape); NX, NY = np.broadcast_to(nx, E.shape), np.broadcast_to(ny, E.shape)
    chip = np.clip(vn(U * 1.7 + k, V * 1.7, k + 5) * 2.6 - .35, 0, 1) * np.where(V < SPRING - .3, ss(.2, .8, V), .38)      # pieces knocked off the edge, fist to head size
    R = .20 + .26 * np.clip(vn(U * .9 + k, V * .9, k) + .1, 0, 1) ** 1.5 + .52 * chip + .07 * vn(U * 3.6 + k, V * 3.6, k + 2.) * np.where(V < SPRING + 9, 1, 0); whole_ = np.zeros(U.shape, bool)
    for sx in (-1, 1):
        if (i, sx) not in BARE: whole_ |= (np.sign(U) == sx) & (V > -.2) & (V < 3.6)
    R = np.where(whole_, np.minimum(R, .24 + .22 * np.clip(R - .24, 0, .5)), R); R = np.maximum(R, .10);      # (beside a niche the edge is whole: broken back so far, it took the keeper's side with it)
    E = np.where(K == 1, E * R, E); W = np.where(K == 1, W * R, W); W = np.where(K == 0, np.minimum(W, -R), W); E = np.where(K == 2, np.maximum(E, R + (E - .3) * (4.3 - R) / 4.3), E)      # the edge is worn round, here more, there less
    # nothing here was ever true: the way leans, narrows and swells
    wob = .15 * vn(U * .45 + k, V * .45, W * .25) + .05 * vn(U * 1.3, V * 1.3 + k, W * .7); dug = ss(-.2, -1.2, W); hew = dug * (.13 * vn(U * .8, V * .8 + k, W * .75) + .10 * np.abs(vn(U * 1.7 + k, V * 1.7, W * 1.5)) + .22 * ss(-2., -9., W) * vn(U * .5, V * .5, W * .4 + k))
    out = E + wob - hew * 1.1 + .06 * dug - .75 * ss(-4.5, -9., W); bend = bent(i, W)
    out = out - STEP * ss(-1.44, -1.60, W) * ss(-2.62, -2.48, W) * (1 - .16 * np.abs(vn(U * 3.3 + k, V * 3.3, 47. + W)) - .10 * np.abs(vn(U * 7.1 + k, V * 7.1, 49. + W * 3)) - .22 * np.clip(vn(U * 1.9 + k, V * 1.9, 41.) + .1, 0, 1) - .55 * np.clip(vn(U * .8 + k, V * .8, 43.) - .42, 0, 1)) - .34 * ss(-4.1, -4.35, W) * ss(-5.3, -5.05, W) * (1 - .6 * np.clip(vn(U * 1.1 + k, V * 1.1, 45.) + .2, 0, 1))      # an inner arch left standing in the way: on its front burn the runes of the ward
    u, v = U + NX * out + bend, V + NY * out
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
    if r.max() > 2: P0 = world(u, v, np.zeros_like(u)); far = K == 2; far &= r > 1.9; q = np.zeros_like(u); q[far] = fronts(P0[far], o, *A); q = nd.gaussian_filter(q, (0, 1.2), mode='nearest'); H = np.where(far, H + (q - .30 - .7 * ss(3.0, 3.9, r) - H) * ss(brim + .23, brim + 1.23, r), H)
    W = np.where(K == 0, W + H * ss(-1.2, -.3, W), W + H); W[0] -= .3; mid = u[0].mean(), -.9; u, v = u.copy(), v.copy(); u[0], v[0] = mid      # (the passage ends in the dark)
    deep_ = []      # the niches, half a metre into the jamb, each with a keeper in the round
    side_ = [-1, 1][(i * 7 // 3) % 2]
    for sx in (-1, 1):
        if (i, sx) in BARE or loose: continue
        x_, y_ = u - sx * (HW + .98), v - .35; q = np.where(y_ < 2.60, np.abs(x_), np.hypot(x_, y_ - 2.60)); n_ = np.clip((.57 - q) / .05, 0, 1) * np.clip((y_ + .08) / .06, 0, 1) * (K == 2); w0 = W[(K == 2) & (np.abs(x_) < .75) & (y_ > 0) & (y_ < 2.8)].mean(); W = W * (1 - n_) + (w0 - .40) * n_; deep_.append((sx, w0 - .40, n_))
    smooth = world(u, v, W)
    # the picture's letters, in the points as well (soft: the picture has the edges)
    if not loose:
        h, _, _, ppm = height(door, i, 1); h = np.clip(h, -.2, .3); low = np.arange(len(h))[:, None] > (HIGH + LOW - 3.55) * ppm; h = np.where(low, nd.gaussian_filter(h, .062 * ppm), nd.gaussian_filter(h, .030 * ppm))      # (the keepers only as soft masses: their features are in the picture)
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
    ground = np.vectorize(lambda x, z: F.ground(x, z, -5., A[0], A[8], A[7], A[3]), otypes=[float]); steps = -5.5 - .40 * np.arange(9); fw = np.sort(np.r_[np.linspace(-DEEP, -9.3, 5), steps, steps - .05, steps - .09, steps - .27, np.linspace(-5.2, -4, 5), np.linspace(-3.75, 1.1, 27)]); fu = np.linspace(-1, 1, 47); fu = np.sign(fu) * np.abs(fu) ** .8; FU, FW = np.meshgrid(fu * (HW + 1.1), fw); FU = FU + bent(i, FW)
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
    for sx, w0, _ in deep_:
        Pf, Nf, Tf = figure(i, sx, side_); u_, v_ = Pf[:, 0] + sx * (HW + .98), Pf[:, 1] + .35; pf = world(u_, v_, w0 + Pf[:, 2]); nf = Nf[:, :1] * side + Nf[:, 1:2] * np.array([0, 1., 0]) + Nf[:, 2:] * o; m_ = len(P); P, N = np.vstack([P, pf]), np.vstack([N, nf / np.linalg.norm(nf, axis=1, keepdims=True)]); worked = np.r_[worked, np.ones(len(pf))]
        f = np.cross(pf[Tf[:, 1]] - pf[Tf[:, 0]], pf[Tf[:, 2]] - pf[Tf[:, 0]]); f0 = np.einsum('ij,ij->i', f, nf[Tf[:, 0]]).sum(); t0 = np.einsum('ij,ij->i', np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), N[T[:, 0]]).sum(); Tf = Tf[:, ::-1] if f0 * t0 < 0 else Tf      # (wound the way the rest is)
        T = np.vstack([T, Tf + m_]); uv = np.vstack([uv, np.stack([(u_ + WIDE / 2) / WIDE, (HIGH + LOW - v_) / HIGH, np.full(len(pf), i + .4), -1. - 2 * np.clip(Pf[:, 2], 0, .45)], -1)])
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
        if sys.argv[1] == 'keepers': statues(); sys.exit()
        if sys.argv[1] == 'way':      # only the passages' picture, into the sheet that is there
            f = ROOT + '/art/cave/gates.webp'; Image.MAX_IMAGE_PIXELS = None; im = np.array(Image.open(f).convert('RGBA')); im[PY * 6:, PX * 2:] = one(None); Image.fromarray(im, 'RGBA').save(f, quality=93, method=4, exact=True, use_sharp_yuv=True); sys.exit()
        for a in sys.argv[1:]:
            q = one((doors[int(a)], int(a))) / 255.; nx, ny = q[..., 0] * 2 - 1, q[..., 1] * 2 - 1; nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1)); l = np.clip(nx * -.45 + ny * -.5 + nz * .74, 0, 1) * np.clip(.3 + q[..., 2] * 1.4, 0, 1) * (1 - .35 * q[..., 3]); Image.fromarray((l * 230).astype(np.uint8)).save(f'/tmp/cave/gate_{a}.png')
    else: paint(doors); ward(); statues()
