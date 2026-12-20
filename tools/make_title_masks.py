"""Builds art/title/title_masks.png from art/loading/lantern_night.jpg.

Channels (half resolution of the painting):
  R  depth: 0 = sky, ~0.1 far valley, ~0.35 the Wall, ~0.55 cliff + outpost, ~0.9 foreground rocks
  G  stars (twinkle)
  B  lit windows (flicker + glow)
  A  mist zones (drifting fog)
Run:  python3 -I tools/make_title_masks.py
"""
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import numpy as np

SRC = "art/loading/lantern_night.jpg"
OUT = "art/title/title_masks.png"
W, H = 1360, 765          # mask size; polygons are in these coordinates

img = Image.open(SRC).convert("RGB").resize((W, H), Image.LANCZOS)
a = np.asarray(img).astype(np.int16)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
lum = (0.3 * r + 0.59 * g + 0.11 * b)

def poly(points, fill, size=(W, H), base=0):
    m = Image.new("L", size, base)
    ImageDraw.Draw(m).polygon(points, fill=fill)
    return m

# --- depth --------------------------------------------------------------
depth = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(depth)
# far valley, mountains and sea of clouds (bottom left)
d.polygon([(0, 575), (120, 585), (330, 590), (340, 765), (0, 765)], fill=28)
# the Wall
d.polygon([(878, 0), (1360, 0), (1360, 530), (782, 520), (790, 470), (812, 400),
           (835, 300), (848, 200), (862, 100)], fill=90)
# cliff top + outpost + cliff face
d.polygon([(404, 498), (760, 482), (1360, 488), (1360, 765), (250, 765), (268, 700),
           (300, 620), (330, 560), (346, 535), (404, 525)], fill=140)
# foreground rocks (bottom right), ramped nearer toward the corner
fg = Image.new("L", (W, H), 0)
ImageDraw.Draw(fg).polygon([(470, 765), (560, 730), (700, 690), (820, 665), (960, 650),
                            (1100, 620), (1170, 585), (1250, 555), (1360, 535), (1360, 765)], fill=255)
ramp = np.tile(np.linspace(0.75, 1.0, W), (H, 1)) * np.linspace(0.85, 1.0, H)[:, None]
fg_np = np.asarray(fg) / 255.0 * ramp * 235
dep = np.maximum(np.asarray(depth).astype(float), fg_np)
depth = Image.fromarray(dep.astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.5))

# --- stars --------------------------------------------------------------
sky = poly([(0, 0), (878, 0), (862, 100), (848, 200), (835, 300), (812, 400), (790, 470),
            (775, 480), (404, 490), (330, 530), (0, 560)], 255)
lum_img = Image.fromarray(np.clip(lum, 0, 255).astype(np.uint8))
local = np.asarray(lum_img.filter(ImageFilter.GaussianBlur(4))).astype(float)
star = np.clip((lum - local - 10) * 7.0, 0, 255)
star *= np.asarray(sky.filter(ImageFilter.GaussianBlur(6))) / 255.0
star *= np.clip((440 - np.arange(H)) / 120.0, 0, 1)[:, None]   # none in the low glow
stars = Image.fromarray(star.astype(np.uint8))

# --- lit windows ----------------------------------------------------------
local_w = np.asarray(lum_img.filter(ImageFilter.GaussianBlur(3))).astype(float)
warm = (r > 170) & (g > 135) & (r - b > 40) & (lum - local_w > 18)
band = np.zeros((H, W), bool)
band[470:560, 395:] = True
warm &= ~((np.arange(W)[None, :] < 520) & (lum < 215))   # sunset sky behind the west houses
win = np.where(warm & band, 255, 0).astype(np.uint8)
windows = Image.fromarray(win).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.8))

# --- mist zones -----------------------------------------------------------
mist = Image.new("L", (W, H), 0)
md = ImageDraw.Draw(mist)
md.polygon([(0, 560), (340, 560), (330, 765), (0, 765)], fill=255)        # sea of clouds
md.polygon([(250, 640), (700, 690), (700, 765), (240, 765)], fill=200)    # cliff foot
md.polygon([(1080, 380), (1360, 360), (1360, 530), (1100, 520)], fill=150)  # Wall foot (right)
md.polygon([(0, 420), (420, 440), (330, 560), (0, 560)], fill=70)         # low sunset haze
mist = mist.filter(ImageFilter.GaussianBlur(40))

out = Image.merge("RGBA", (depth, stars, windows, mist))
out.save(OUT)
print("wrote", OUT, "windows px:", int((win > 0).sum()), "star px:", int((star > 60).sum()))
