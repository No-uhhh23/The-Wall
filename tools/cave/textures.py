"""The cave's surfaces, one square each, every one tiles: broken rock, pale
rock and grit from the photo scans the land beyond already uses (CC0, see
art/textures/terrain/CREDITS.md), regraded; flowstone, rubble, old wood and
iron painted here with the brushes of Lily's house.
Writes art/cave/rock.webp (colour, height) and rock_relief.webp (normal xy, rough, hollow).

    python3 tools/cave/textures.py      (under a minute)
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = HERE + '/../..'
sys.path.insert(0, HERE + '/../lily_house')
import importlib.util
import numpy as np
from PIL import Image
from scipy import ndimage as nd
q = importlib.util.spec_from_file_location('paint', HERE + '/../lily_house/textures.py'); T = importlib.util.module_from_spec(q); sys.modules['paint'] = T; q.loader.exec_module(T)
N = 1024; X, Y = T.X, T.Y
LAYERS = ['rock', 'pale', 'flow', 'grit', 'rubble', 'mossy', 'wood', 'iron']


def scan(layer, tint, sat=.35, gain=1., contrast=1.):
    a = np.asarray(Image.open(ROOT + '/art/textures/terrain/terrain_albedo_height.webp').crop((0, layer * N, N, layer * N + N)), float) / 255
    n = np.asarray(Image.open(ROOT + '/art/textures/terrain/terrain_normal_rough.webp').crop((0, layer * N, N, layer * N + N)), float) / 255
    c = a[..., :3]; g = c.mean(-1, keepdims=True); c = g + (c - g) * sat; m = c.mean((0, 1)); lo = nd.gaussian_filter(g, (90, 90, 0), mode='wrap')
    c = (c / m) * (g.mean() / lo) ** .7; c = 1 + (c - 1) * contrast; c = np.clip(c, 0.05, 3) * np.array(tint) * gain
    h = a[..., 3]; cav = np.clip(.5 + (h - T.blur(h, 12)) * 2.2, 0, 1)
    return np.dstack([np.clip(c, 0, 1), h]), np.dstack([n[..., 0], n[..., 1], n[..., 2], cav])


def made(col, h, rough, depth=1., pit=2.2):
    h = T.N01(h); c, r = T.finish(col, h, 0, depth, oils=1); h8 = h
    return np.dstack([c, h8]), np.dstack([r[..., 0], 1 - r[..., 1], np.broadcast_to(np.asarray(rough, float), (N, N)), np.clip(.5 + (h - T.blur(h, 12)) * pit, 0, 1)])


def flow():
    """Flowstone: the pale scan drawn out into upright streaks, creamy, with dark runs of water and old stains."""
    c, r = scan(14, (.60, .54, .46), .55, contrast=1.5); c2, r2 = scan(10, (1, 1, 1), 0., contrast=.9)
    thin = lambda a: np.tile(np.asarray(Image.fromarray((a * 255).clip(0, 255).astype(np.uint8), 'RGBA').resize((N // 2, N), Image.LANCZOS), float) / 255, (1, 2, 1))
    c, r = thin(c), thin(r); grain = c2[..., :3].mean(-1); d, _, _, _ = T.cells(7, 13, 1.); run = T.S(.9, 2.3, T.noise(5, 1.7, 3, 120, 1., 14.)); stain = T.S(.6, 1.9, T.noise(6, 2.2, 1, 40))
    col = c[..., :3] * (.55 + .45 * grain / grain.mean())[..., None]; col = T.mix(col, col * np.array([1., .74, .52]), stain * .3); col = col * (1 - .42 * run)[..., None]
    n = (r[..., :2] - .5) * [1.2, .8] + (r2[..., :2] - .5) * .5 + .5; return np.dstack([np.clip(col, 0, 1), c[..., 3]]), np.dstack([np.clip(n, 0, 1), np.clip(r[..., 2] * .55, 0, 1), np.clip(.6 * r[..., 3] + .4 * r2[..., 3], 0, 1)])


def rubble():
    """Broken stones lying in grit: three sizes, each its own shade."""
    h = .10 * T.N01(T.noise(11, 1.5, 20, 300)); c = T.ramp(T.N01(T.noise(12, 1.4, 8, 400)), (0, '37322d'), (.5, '4f4840'), (1, '655c51'))
    for sd, n, big in ((21, 34, .28), (22, 17, .5), (23, 9, .85)):
        d1, d2, k, _ = T.cells(sd, n, .95); r = np.random.default_rng(sd); keep = r.random(k.max() + 1)[k] < {34: .55, 17: .3, 9: .14}[n]; wob = T.noise(sd + 9, 2., 6, 90) * .045
        e = (d2 - d1) + wob; dome = T.S(.05, .34, e); tilt = (r.random(k.max() + 1)[k] - .5) * .2; hs = big * (dome * .8 + tilt * dome + .06 * T.noise(sd + 5, 1.8, 12, 200)); on = keep & (hs > h) & (e > .06)
        t = r.random(k.max() + 1)[k]; s = T.ramp(t, (0, '4a423a'), (.4, '635a4e'), (.75, '7a7062'), (1, '5c5957')) * (1 + .10 * T.noise(sd + 6, 1.5, 6, 300)[..., None])
        c = np.where(on[..., None], s, c * np.where(keep & (e > 0), .8, 1)[..., None]); h = np.where(on, hs, h)
    return made(c, h, .85, .9)


def wood():
    g = T.noise(31, 1.7, 5, 300, 1., 12.); s = T.noise(32, 1.4, 20, 500, 1., 20.); cr = T.S(.9, 1.7, np.abs(T.noise(33, 1.9, 8, 120, 1., 16.)))
    return made(T.ramp(T.N01(g + .4 * s), (0, '2b1d13'), (.5, '5c4430'), (1, '8a6d4f')) * (1 - .6 * cr[..., None]), .5 + .16 * g + .08 * s - .5 * cr, .8, .8)


def iron():
    p = T.noise(41, 1.6, 6, 200); d, _, _, _ = T.cells(42, 22, 1.); r = T.S(.3, 1.6, T.noise(43, 2.1, 3, 80))
    return made(T.mix(T.ramp(T.N01(p), (0, '1d1c1e'), (1, '46434a')), '6d3a1e', r * .7), .5 + .05 * p - .2 * T.S(.5, .1, d), .5 + .35 * r, .6)


def main():
    S = {'rock': lambda: scan(10, (.40, .355, .325), .4, contrast=1.25), 'pale': lambda: scan(14, (.50, .47, .45), .5, contrast=1.3), 'flow': flow, 'grit': lambda: scan(8, (.29, .27, .25), .4, contrast=1.6),
         'rubble': rubble, 'mossy': lambda: scan(12, (.27, .285, .235), .55, contrast=1.2), 'wood': wood, 'iron': iron}
    P = [S[n]() for n in LAYERS]; os.makedirs(ROOT + '/art/cave', exist_ok=True)
    for i, nm in enumerate(('rock', 'rock_relief')): Image.fromarray((np.vstack([p[i] for p in P]) * 255 + .5).clip(0, 255).astype(np.uint8), 'RGBA').save(f'{ROOT}/art/cave/{nm}.webp', quality=82, exact=True, method=4)
    sh = np.vstack([np.hstack([P[r * 4 + k][0][::2, ::2, :3] for k in range(4)]) for r in range(2)]); Image.fromarray((sh * 255).astype(np.uint8)).save('/tmp/cave/tex.png')


if __name__ == '__main__': main()
