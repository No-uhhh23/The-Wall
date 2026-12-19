"""The bands painted and cut on the town's pots (scripts/outpost/town/pottery.gd).

  python tools/sculpt/pottery_motifs.py    writes art/textures/stone/pottery_motifs.png

One strip per motif, 512 x 128, each repeats sideways; 16 strips, in the order
of MOTIFS (the same order as Pottery.MOTIFS). Red: the main figure. Green: the
second colour (inner lines, filling). Edges are blurred a little on purpose:
the shader cuts them at one half and takes the slope for carved work.

A new motif: write a function m_name(a, b) that draws with the helpers below
(x 0..512 wraps, y 0..128 down; a = figure, b = second colour), put its name in
place of a free one in MOTIFS here and in pottery.gd, run this, then --import.
"""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H, K = 512, 128, 4


class Pen:
    """Draws three times side by side, so every figure wraps."""
    def __init__(self): self.im = Image.new("L", (W * K, H * K), 0); self.d = ImageDraw.Draw(self.im)
    def _each(self, pts):
        for o in (-W, 0, W): yield [((x + o) * K, y * K) for x, y in pts]
    def poly(self, pts, f=255):
        for q in self._each(pts): self.d.polygon(q, fill=f)
    def line(self, pts, w=5, f=255):
        for q in self._each(pts):
            self.d.line(q, fill=f, width=int(w * K), joint="curve")
            for x, y in (q[0], q[-1]): self.d.ellipse([x - w * K / 2, y - w * K / 2, x + w * K / 2, y + w * K / 2], fill=f)
    def dot(self, x, y, r, f=255, ry=None):
        ry = ry or r
        for (q,) in self._each([(x, y)]): self.d.ellipse([q[0] - r * K, q[1] - ry * K, q[0] + r * K, q[1] + ry * K], fill=f)
    def done(self): return np.asarray(self.im.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.1)))


def spiral(x, y, r, turns, start, way=1, n=60):
    return [(x + r * (1 - t / n) * math.cos(start + way * turns * 2 * math.pi * t / n), y + r * (1 - t / n) * math.sin(start + way * turns * 2 * math.pi * t / n)) for t in range(n)]


def rails(p, w=4): p.line([(-9, 5), (W + 9, 5)], w); p.line([(-9, H - 5), (W + 9, H - 5)], w)


def m_plain(a, b): pass


def m_wall(a, b):                          # the Wall: courses, and a lit gate at its foot
    for j in range(5):
        for i in range(-1, 9): x = i * 64 + (j % 2) * 32; a.poly([(x + 3, 12 + j * 21), (x + 61, 12 + j * 21), (x + 60, 29 + j * 21), (x + 4, 30 + j * 21)])
    for x in (128, 384):
        g = [(x - 36, H)] + [(x + 36 * math.cos(t), 62 - 44 * math.sin(t)) for t in np.linspace(math.pi, 0, 20)] + [(x + 36, H)]
        a.poly(g, 0); a.line(g, 7); b.poly([(x - 16, H), (x - 14, 70), (x, 48), (x + 14, 70), (x + 16, H)])


def m_shafts(a, b):                        # the sixteen shafts, with rungs
    for i in range(8):
        x = i * 64 + 32; a.line([(x - 17, 120), (x - 17, 40), (x, 10), (x + 17, 40), (x + 17, 120)], 6)
        for y in range(48, 120, 17): b.line([(x - 9, y), (x + 9, y)], 5)
        a.dot(x + 32, 20, 5)


def m_eyes(a, b):
    for i in range(4):
        x = i * 128 + 64; up = [(x + 50 * t, 64 - 36 * (1 - t * t)) for t in np.linspace(-1, 1, 30)]; dn = [(x + 50 * t, 64 + 30 * (1 - t * t)) for t in np.linspace(1, -1, 30)]
        a.line(up + dn + up[:2], 7); b.dot(x, 63, 22); a.dot(x, 63, 11); a.line([(x - 34, 22), (x, 10), (x + 34, 22)], 5)
        for k in (-1, 0, 1): a.line([(x + k * 18, 102), (x + k * 24, 118)], 5)
        a.dot(x + 64, 64, 7); a.dot(x + 64, 36, 4); a.dot(x + 64, 92, 4)


def m_waves(a, b):
    for i in range(4):
        x = i * 128; a.line([(x - 12, 112), (x + 22, 108), (x + 46, 88), (x + 50, 60)] + spiral(x + 80, 58, 32, 1.35, math.pi), 10)
        a.poly([(x - 4, 118), (x + 40, 100), (x + 90, 108), (x + 128, 118)]); b.line([(x + 6, 86), (x + 28, 72), (x + 34, 46)], 5); b.dot(x + 80, 58, 6)
    rails(a, 5)


def m_leaves(a, b):
    vine = [(x, 64 + 22 * math.sin(x / W * 4 * 2 * math.pi)) for x in range(-8, W + 9, 4)]; a.line(vine, 6)
    for i in range(16):
        x = i * 32 + 8; y = 64 + 22 * math.sin(x / W * 8 * math.pi); s = 1 if i % 2 else -1; ang = s * 1.0; L = 42
        ax, ay = math.cos(ang), math.sin(ang); px, py = -ay, ax
        leaf = [(x + ax * L * t + px * 11 * math.sin(math.pi * t ** .8), y + ay * L * t + py * 11 * math.sin(math.pi * t ** .8)) for t in np.linspace(0, 1, 14)]
        leaf += [(x + ax * L * t - px * 11 * math.sin(math.pi * t ** .8), y + ay * L * t - py * 11 * math.sin(math.pi * t ** .8)) for t in np.linspace(1, 0, 14)]
        a.poly(leaf); a.line([(x + ax * 6, y + ay * 6), (x + ax * 34, y + ay * 34)], 2.5, 0)
    for i in range(8): b.dot(i * 64 + 54, 112 if i % 2 else 16, 6)


def m_runes(a, b):
    R = [[(0, 0, 0, 1), (0, .1, .6, .35), (0, .5, .6, .25)], [(0, 0, 0, 1), (0, 0, .55, .25), (.55, .25, 0, .5)], [(.3, 0, .3, 1), (0, .3, .3, 0), (.6, .3, .3, 0)],
         [(0, 0, .6, 1), (.6, 0, 0, 1)], [(0, 0, 0, 1), (.6, 0, .6, 1), (0, .35, .6, .65)], [(.3, 0, 0, .5), (0, .5, .3, 1), (.3, 1, .6, .5), (.6, .5, .3, 0)],
         [(0, 0, 0, 1), (0, 0, .5, .3), (.5, .3, 0, .55), (0, .55, .6, 1)], [(.3, 0, .3, 1), (0, .65, .6, .35)]]
    for i in range(12):
        x = i * W / 12 + 8
        for x0, y0, x1, y1 in R[(i * 5 + i // 8) % 8]: a.line([(x + x0 * 42, 22 + y0 * 84), (x + x1 * 42, 22 + y1 * 84)], 7)
        if i % 3 == 2: b.dot(x + 35, 64, 4)
    rails(a, 3)


def m_meander(a, b):
    for i in range(6):
        x = i * W / 6; s = W / 6; a.line([(x, 108), (x, 20), (x + s * .80, 20), (x + s * .80, 84), (x + s * .36, 84), (x + s * .36, 52), (x + s * .55, 52)], 9); a.line([(x, 108), (x + s, 108)], 9)


def m_zigzag(a, b):
    for k, w in ((0, 9), (26, 4)): a.line([(i * 32 - 32, (24 if i % 2 else 84) + k) for i in range(19)], w)
    for i in range(8): b.dot(i * 64, 28, 8); b.dot(i * 64 + 32, 110 if i % 2 else 112, 5)


def m_rosettes(a, b):
    for i in range(4):
        x = i * 128 + 64
        for k in range(8): t = k * math.pi / 4; a.dot(x + 30 * math.cos(t), 64 + 30 * math.sin(t), 11)
        b.dot(x, 64, 13); a.line([(x + 52 * math.cos(t), 64 + 52 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 50)], 3)
        for y in (30, 64, 98): a.dot(x + 64, y, 6)


def m_peaks(a, b):                         # the mountains under the moon
    for i, (h, w) in enumerate([(84, 74), (54, 52), (96, 80), (62, 56), (76, 66), (48, 46)]):
        x = i * W / 6 + 40; a.poly([(x - w, 120), (x - w * .3, 120 - h * .62), (x, 120 - h), (x + w * .42, 120 - h * .5), (x + w, 120)]); a.line([(x, 120 - h), (x + 6, 120 - h * .6), (x - 4, 120 - h * .3)], 4, 0)
    b.dot(210, 26, 15); b.dot(217, 22, 13, 0)
    for x, y in ((20, 18), (110, 14), (300, 20), (380, 12), (470, 24)): b.dot(x, y, 3.5)


def m_crystals(a, b):
    for i in range(8):
        x = i * 64 + 32; h = 54 if i % 2 else 40; a.poly([(x, 64 - h), (x + 18, 64 - h * .4), (x + 18, 64 + h * .4), (x, 64 + h), (x - 18, 64 + h * .4), (x - 18, 64 - h * .4)])
        a.line([(x - 4, 64 - h * .9), (x - 4, 64 + h * .9)], 3, 0); a.line([(x - 18, 64 - h * .4), (x - 4, 64 - h * .3), (x + 18, 64 - h * .4)], 3, 0); b.dot(x + 32, 64, 6); b.dot(x + 32, 24, 4); b.dot(x + 32, 104, 4)


def m_climbers(a, b):                      # people on a rope, going up
    a.line([(x, 112 - 12 * math.sin(x / W * 4 * math.pi)) for x in range(-8, W + 9, 6)], 4)
    for i in range(6):
        x = i * W / 6 + 40; y = 8 * math.sin(i * 2.1); a.dot(x, 26 + y, 9); a.poly([(x - 12, 38 + y), (x + 12, 38 + y), (x + 5, 76 + y), (x - 6, 76 + y)])
        a.line([(x + 10, 42 + y), (x + 24, 30 + y), (x + 30, 12 + y)], 5); a.line([(x - 10, 42 + y), (x - 24, 56 + y), (x - 18, 70 + y)], 5)
        a.line([(x + 2, 74 + y), (x + 14, 88 + y), (x + 10, 104 + y)], 6); a.line([(x - 3, 74 + y), (x - 10, 92 + y), (x - 20, 102 + y)], 6); b.line([(x + 30, 12 + y), (x + 42, 20)], 3); b.dot(x - 8, 50 + y, 6)


def m_scales(a, b):
    for j in range(4):
        for i in range(-1, 12):
            x = i * W / 10 + (j % 2) * W / 20; y = 6 + j * 30; a.line([(x + 25 * math.cos(t), y + 28 * math.sin(t)) for t in np.linspace(0, math.pi, 18)], 5); b.dot(x, y + 12, 5)


def m_cord(a, b):
    for i in range(16):
        x = i * 32; a.poly([(x, 98), (x + 8, 100), (x + 40, 44), (x + 44, 30), (x + 34, 28), (x + 24, 34)])
    rails(a, 6)


def m_flames(a, b):
    for i in range(6):
        x = i * W / 6 + 42; f = lambda s: [(x - 30 * s, 120), (x - 34 * s, 92), (x - 14 * s, 64), (x - 18 * s, 120 - 84 * s), (x + 6 * s, 120 - 108 * s), (x + 10 * s, 70), (x + 24 * s, 120 - 70 * s), (x + 34 * s, 96), (x + 28 * s, 120)]
        a.poly(f(1)); a.poly(f(.62), 0); b.poly(f(.5))


MOTIFS = ["plain", "wall", "shafts", "eyes", "waves", "leaves", "runes", "meander", "zigzag", "rosettes", "peaks", "crystals", "climbers", "scales", "cord", "flames"]

if __name__ == "__main__":
    out = np.zeros((H * 16, W, 3), np.uint8)
    for i, n in enumerate(MOTIFS):
        a, b = Pen(), Pen(); globals()["m_" + n](a, b); out[i * H:(i + 1) * H, :, 0] = a.done(); out[i * H:(i + 1) * H, :, 1] = b.done()
    Image.fromarray(out).save("art/textures/stone/pottery_motifs.png")
