#!/usr/bin/env python3
"""Gives the mountains outside the two squares what running water gives real ones: long branching ridges, gullies
that meet, and peaks where ridges meet. Keeps where the ranges stand and about how high they are. About 40 s.

  godot --headless --path . --script res://tools/rim/dump_heights.gd -- /tmp/rh
  python3 tools/rim/wear.py /tmp/rh [picture.png]        writes scripts/beyond/beyond_rim_worn.bin (BeyondRim.worn_at)

It works from shape.bin (the drawn shape), never from its own result, so it can be run again and again."""
import ctypes, os, subprocess, sys, zlib
import numpy as np
from scipy import ndimage as nd

SP, X0, Z0, W = 8.0, -5632.0, -7680.0, 1409
here = os.path.dirname(os.path.abspath(__file__))
subprocess.run(['gcc', '-O3', '-ffast-math', '-shared', '-fPIC', here + '/wear.c', '-o', '/tmp/wear.so', '-lm'], check=True)
lib = ctypes.CDLL('/tmp/wear.so')
src = sys.argv[1]
H = np.fromfile(src + '/shape.bin', 'f4').reshape(-1, W)
IN = np.fromfile(src + '/inside.bin', 'f4').reshape(-1, W)
ROWS = H.shape[0]
XX, ZZ = np.meshgrid(X0 + SP * np.arange(W), Z0 + SP * np.arange(ROWS))

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def noise(size, octaves, seed):          # about -1..1
    out, a = np.zeros(H.shape, 'f4'), 1.0
    for o in range(octaves):
        s = size / 2 ** o / SP
        g = np.random.default_rng(seed + o).standard_normal((int(ROWS / s) + 5, int(W / s) + 5)).astype('f4')
        out += a * nd.map_coordinates(g, np.meshgrid(np.arange(ROWS) / s + 1, np.arange(W) / s + 1, indexing='ij'), order=2, mode='nearest')
        a *= .5
    return out * .55

# Where mountains stand, and how high. The volcano, the dunes, the castle and the squares keep their ground.
old = nd.gaussian_filter(np.maximum(H, 0), 9)
own = ss(2048 + 130, 2048 + 20, np.abs(XX)) * ss(-6144 - 130, -6144 - 20, ZZ) * ss(2048 + 130, 2048 + 20, ZZ)
wild = np.maximum(ss(900, 740, np.hypot(XX - 3250, ZZ - 230)), ss(1050, 900, np.hypot(XX - 2850, ZZ + 4480)))      # volcano, dunes
keep = np.maximum.reduce([own, wild,
                          ss(270, 170, np.hypot(XX - 4418, ZZ + 1376)), ss(1980, 2030, ZZ)])
for x, z in ((-3468, 927), (-4878, -1310), (-4285, -3527), (-1926, -6318), (1547, -6370), (4791, -3219), (4226, -1089), (3275, 1367)):     # where rivers fall
    keep = np.maximum(keep, ss(190, 90, np.hypot(XX - x, ZZ - z)))
share = ss(36, 80, old) * (1 - keep) * (IN > 0) * (H > 6)
share = np.minimum(share, ss(0, 60, nd.distance_transform_edt(H > 2) * SP))
move = (share > .01).astype('u1'); move[[0, -1]] = 0; move[:, [0, -1]] = 0
# Peaks of uneven height, so that the skyline has a leader, seconds and saddles between them.
goal = old * np.clip(1.10 + .46 * noise(1000, 2, 11) + .24 * noise(360, 2, 21), .45, 1.75)
# The Pale Reach keeps a broad open valley between its mountains (the great ice stands there).
vale = np.hypot((XX + 3330) / 640, (ZZ + 170 - 70 * np.sin(XX / 210)) / 215) + .42 * noise(330, 3, 71)
goal = goal + (24 - goal) * ss(1.9, .8, vale)
goal = np.maximum(goal, 12)
hard = np.clip(1.75 * np.exp(.40 * noise(420, 2, 31) + .35 * noise(150, 2, 33) + .60 * noise(44, 2, 35)), .7, 2.7).astype('f4')          # soft slopes here, sheer ones there
h = np.where(move, H * .35 + noise(130, 4, 41) * 14 + 5, H).astype('f4')
h[(IN <= 0) & (move == 0)] = 10         # valleys may run out over the rim, no lower than this
low = np.where(H > 6, 9 + 5 * noise(200, 2, 51) + np.clip(IN, 0, 500) * .02, -1e4).astype('f4')
rise = goal / 90.0
area = np.zeros(H.shape, 'f4')
P = lambda a: a.ctypes.data_as(ctypes.c_void_p)
def run(rounds, k):
    u = rise.astype('f4')
    lib.wear(P(h), P(u), P(hard), P(move), P(area), W, ROWS, ctypes.c_float(SP), ctypes.c_float(k), ctypes.c_float(.45), rounds)
for i in range(26):
    run(12, .20)
    h = np.where(move, np.maximum(h, low), h).astype('f4')
    now = nd.gaussian_filter(np.maximum(h, 0), 9)
    rise = np.clip(rise * np.clip(goal / np.maximum(now, 5), .8, 1.25), goal / 900, goal / 8)
# Scree: a little creep rounds the gully floors but not the ridges.
hollow = np.clip(nd.gaussian_filter(h, 1.2) - h, 0, None)
h += hollow * .6
h = np.minimum(h, nd.gaussian_filter(h, 2) + 17)       # no needles
open_ = ss(1.25, .75, vale)      # it rolls gently
h = h + (np.maximum(12 + .25 * old + .45 * (H - old) + 9 * noise(170, 3, 73), 8) - h) * open_ * .85
worn = (h - H) * share
# The cliffs below the rim follow the ground above them.
j, i = nd.distance_transform_edt(IN < 4, return_distances=False, return_indices=True)
worn = np.where(IN < 4, worn[j, i] * ss(-170, 0, IN), worn)
# Moon Lake's two islands: a bent ridge each, broken off on one side, instead of a dome.
shore = nd.distance_transform_edt(H > 0) * SP
for cx, cz, half, tall, turn in ((3650, -3075, 225, 34, .15), (3611, -3352, 245, 46, -.2)):
    u, v = (XX - cx) * np.cos(turn) + (ZZ - cz) * np.sin(turn), (ZZ - cz) * np.cos(turn) - (XX - cx) * np.sin(turn)
    t = v - 34 * np.sin(u / 75 + cx)
    ridge = tall * np.clip(1 - (u / half) ** 2, 0, 1) * (.8 + .45 * noise(90, 2, 61)) * np.where(t < 0, np.clip(1 + t / 26, .22, 1), np.clip(1 - t / 105, .12, 1))
    on = ss(1.25, 1.05, np.hypot(u / half, v / 145)) * (H > 0)
    isle = np.minimum(H, 1.2 + shore * .12) + ridge * ss(8, 40, shore)
    worn = np.where(on > 0, (isle - H) * on * ss(0, 24, shore), worn)
print('higher by', worn.max().round(), 'lower by', worn.min().round(), 'mean on mountains', worn[share > .9].mean().round(1), 'top', (H + worn).max().round())
raw = np.clip(np.round(worn * 40), -32767, 32767).astype('<i2')
data = zlib.compress(raw.tobytes(), 9)
open(here + '/../../scripts/beyond/beyond_rim_worn.bin', 'wb').write(data)
print('bytes', len(data))

# What the shader (rim_range.gdshaderinc) must know of the lie of the land: gullies, crests, how much of it is mountain,
# and how much sky each spot sees.
a = H + np.round(worn * 40) / 40
flow = ss(4.2, 7.5, np.log10(np.maximum(area, 1)) * 1.6)
gully = np.clip((nd.gaussian_filter(a, 2.2) - a) / 7, 0, 1) * .75 + np.clip((nd.gaussian_filter(a, 6) - a) / 26, 0, 1) * .55 + flow * .25
crest = np.clip((a - nd.gaussian_filter(a, 2.2)) / 7, 0, 1) * .7 + np.clip((a - nd.gaussian_filter(a, 6)) / 26, 0, 1) * .5
sky = np.zeros_like(a)
for q in range(16):
    dx, dz = np.cos(q * np.pi / 8), np.sin(q * np.pi / 8)
    up = np.zeros_like(a)
    for r in (1.5, 3, 5, 8, 13, 21, 34, 55):
        up = np.maximum(up, (nd.shift(a, (dz * r, dx * r), order=1, mode='nearest') - a) / (r * SP))
    sky += (1 - up / np.sqrt(1 + up * up)) / 16
from PIL import Image
mountain = np.maximum.reduce([share, ss(30, -10, IN) * ss(-300, -200, a), ss(7, 24, a) * (1 - wild) * ss(-40, 24, IN)])
lie = np.stack([np.clip(gully, 0, 1), np.clip(crest, 0, 1), mountain, sky], -1)
Image.fromarray((lie * 255).round().astype('u1')).save(here + '/../../art/textures/terrain/rim_lie.png')
if len(sys.argv) > 2:
    out = []
    for f in (H, a):
        gz, gx = np.gradient(f, SP); n = np.stack([-gx, np.ones_like(gx), -gz], -1); n /= np.linalg.norm(n, axis=-1)[..., None]
        out.append(np.clip((n @ np.array([-.6, .55, -.58])) * 220 + 25, 0, 255) * np.where(f < 0, .4, 1))
    Image.fromarray(np.hstack(out).astype('u1')).save(sys.argv[2])
