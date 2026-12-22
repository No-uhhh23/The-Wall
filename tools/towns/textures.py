"""Paints the surfaces of the three towns beyond the Wall (docs/BEYOND_TOWNS.md):
woven willow, reed, clinker brick, run wax, sailcloth, chipped ship's paint...

One square per material, every one tiles. Same brushes as Lily's house
(tools/lily_house/textures.py), written as two sheets that Godot cuts into
texture arrays: art/towns/surfaces.webp and surfaces_relief.webp. LAYERS gives
each layer's name and how many metres one tile covers (0: UVs run 0..1).

    python3 tools/towns/textures.py [layer ...]     (about a minute)

A new layer goes at the end of LAYERS; when a row is added, raise slices/vertical
in both .webp.import files.
"""
import importlib.util, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
_s = importlib.util.spec_from_file_location('lily_textures', os.path.join(HERE, '../lily_house/textures.py'))
L = importlib.util.module_from_spec(_s); _s.loader.exec_module(L)
N, X, Y = L.N, L.X, L.Y
noise, cells, warp, ramp, mix, S, N01, blur, dabs, finish, grain, weave, C = (getattr(L, n) for n in
    ('noise', 'cells', 'warp', 'ramp', 'mix', 'S', 'N01', 'blur', 'dabs', 'finish', 'grain', 'weave', 'C'))
COLS = 4
LAYERS = [('wood', 1.0), ('walnut', 1.0), ('bark', 1.2), ('paint', 1.4),
          ('linen', .3), ('canvas', 2.4), ('rope', .16), ('basket', 1.0),
          ('reed', .9), ('matting', .7), ('moss', .6), ('stone', 1.2),
          ('metal', .6), ('wax', 1.1), ('clinker', 1.5), ('glaze', .7),
          ('leather', .6), ('parchment', .5), ('leaf', 0), ('petal', 0),
          ('slice', 0), ('spines', 0), ('coral', .5), ('pane', .55),
          ('fleece', .45), ('quilt', 1.7), ('oldwood', 1.3), ('iron', 1.1)]


class _Names(dict):
    """Lily's props ask for some surfaces that only her house has: they get the nearest one here."""
    ALIAS = {'embroidery': 'linen', 'damask': 'linen', 'velvet': 'linen', 'silk': 'linen', 'runner': 'quilt', 'plaster': 'stone', 'tiles': 'glaze', 'gilt': 'metal', 'crystal': 'glaze'}
    def __missing__(s, k): return s[_Names.ALIAS.get(k, 'parchment' if 'page' in k else 'linen')]


INDEX = _Names({n: i for i, (n, _) in enumerate(LAYERS)})
SCALE = _Names({n: s for n, s in LAYERS})


def paint():
    """Ship's paint: thick coats over boards, sun-bleached, flaking along the grain. Nearly white, to be tinted."""
    late, fib, kn = grain(551, 9, .5, 3)
    brush = noise(552, 1.4, 6, 260, 1, 18); sun = noise(553, 2.4, 0, 8)
    col = ramp(.66 + .05 * brush + .08 * sun - .05 * late, (0, 'a89f94'), (.4, 'd9d1c5'), (.7, 'f6f1e8'), (1, 'ffffff'))
    big = noise(554, 2.0, 2, 60, 1, 3.) + .25 * fib + .35 * noise(555, 1.5, 12, 220, 1, 5)
    chip = S(1.35, 1.55, big); under = S(1.05, 1.2, big) - chip                              # bare wood, and an older coat round it
    col = mix(col, 'c9b48e', np.clip(under, 0, 1) * .8)
    col = mix(col, ramp(.5 + .1 * fib - .2 * late, (0, '5a4533'), (.5, '8f7355'), (1, 'b89c78')), chip)
    craze = 1 - S(0, .035, (lambda a: a[1] - a[0])(cells(556, 42, .95, 1, 2.6)))
    col = mix(col, '9c8f7d', craze * .35 * (1 - chip))
    return finish(col, .62 + .04 * brush - .07 * late - .30 * chip - .10 * np.clip(under, 0, 1) - .08 * craze, .34 - .24 * chip, .8)


def canvas():
    """Sailcloth: cloths joined by double seams, patched, salted, creased."""
    th = weave(150, 561, .35); G = 4
    crease = noise(562, 2.0, 2, 26); stain = noise(563, 2.3, 1, 9)
    col = ramp(.62 + .10 * stain + .05 * crease + .10 * (th - .5), (0, 'a5957b'), (.4, 'd6c8ab'), (.7, 'f0e6cd'), (1, 'fffaea'))
    u = (X * G + .012 * noise(564, 2.2, 1, 12)) % 1; e = np.minimum(u, 1 - u) / G
    lap = np.exp(-(e / .0075) ** 4); run = Y * 120
    st = (np.exp(-((e - .0055) / .0011) ** 2)) * (np.sin(run * 2 * np.pi) > -.1)
    col = mix(col, 'c3b393', lap * .35); col = mix(col, '6e5a40', st * .75)
    r = np.random.default_rng(565); H = lap * .22
    for _ in range(4):                                                                       # patches sewn on
        cx, cy, w, h, a = r.random(), r.random(), r.uniform(.05, .10), r.uniform(.05, .12), r.normal(0, .12)
        dx, dy = (X - cx + .5) % 1 - .5, (Y - cy + .5) % 1 - .5
        p, q = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a); d = np.maximum(np.abs(p) - w, np.abs(q) - h)
        m = S(.002, -.002, d); t = [C('d9c49a'), C('b9ab90'), C('e6dcc6'), C('c9a98a')][int(r.integers(4))]
        col = mix(col, t * (.85 + .2 * th)[..., None], m * .85); ed = np.exp(-((d + .007) / .0016) ** 2) * (np.sin((np.where(np.abs(p) - w > np.abs(q) - h, q, p)) * 2 * np.pi * 95) > -.2)
        col = mix(col, '5f4a34', ed * .8); H = np.maximum(H, m * .28)
    return finish(col, .3 + .22 * th + .12 * crease + H, .05, .7, 0)


def rope():
    """Three-strand laid rope, running up V."""
    u, v = X, Y; a = (u * 3 + v * 3) % 1; st = np.sin(np.pi * a) ** .6
    y = (u * 21 - v * 9 + .3 * noise(571, 2, 3, 30)) % 1; yarn = np.abs(np.sin(np.pi * y)) ** .7
    fz = noise(572, 1.1, 20, 400)
    h = .75 * st + .18 * yarn * st + .03 * fz
    col = ramp(.12 + .72 * h + .05 * noise(573, 2.2, 1, 12), (0, '3e2e1d'), (.35, '836743'), (.65, 'bfa070'), (1, 'ead7ac'))
    return finish(col, h, .06, 1.0, 0)


def basket():
    """Willow rods woven round upright stakes, two and two; V runs up the wall."""
    n, m = 9, 30                                                                              # stakes, rods in a tile
    wx = X + .004 * noise(581, 2.2, 1, 14); wy = Y + .0045 * noise(582, 2.3, 1, 12, 1, 1)
    row = np.floor(wy * m); fy = wy * m - row; phase = (np.floor(row / 1) % 2)
    u = wx * n + phase; s = np.sin(np.pi * u)                                                 # +1: in front, -1: behind
    rid = (row % m).astype(int); r = np.random.default_rng(583); tone = r.uniform(-.13, .13, m)[rid]; hue = r.random(m)[rid]
    rod = np.sqrt(np.clip(1 - ((fy - .5) / .52) ** 2, 0, 1))
    front = S(-.55, .75, s)
    hr = rod * (.30 + .62 * front)
    k = (wx * n) % 1; stake = np.sqrt(np.clip(1 - ((k - .0) / .16) ** 2, 0, 1)) + np.sqrt(np.clip(1 - ((k - 1.) / .16) ** 2, 0, 1)); hs = .52 * stake
    fib = noise(584, 1.3, 8, 300, 26., 1)
    isrod = hr > hs; h = np.maximum(hr, hs)
    t = .30 + .42 * rod * (.45 + .55 * front) + tone + .05 * fib
    col = ramp(t, (0, '2c2114'), (.25, '6a5130'), (.5, 'a5854f'), (.75, 'd2b377'), (1, 'f0dcaa'))
    col = mix(col, ramp(t, (0, '26281a'), (.4, '6d7447'), (.8, 'b2b47c'), (1, 'dad7a4')), (hue > .74) * .75)      # green willow
    col = mix(col, ramp(t, (0, '2a1812'), (.4, '7c4a31'), (.8, 'b98058'), (1, 'e0b48a')), (hue < .16) * .7)       # brown
    col = np.where(isrod[..., None], col, ramp(.25 + .5 * stake + .04 * fib, (0, '2a1d12'), (.5, '7a5c39'), (1, 'b3925f')))
    knot = S(2.2, 2.8, noise(585, 1.8, 6, 80)); col = mix(col, '4b351f', knot * .7)
    return finish(col, .05 + .85 * h + .02 * fib, .16, 1.35, 1)


def reed():
    """Bundled reed standing upright (V), as thatch or lashed walls."""
    n = 46; w = .006 * noise(591, 2.4, 1, 10, 1, 3); u = (X + w) * n; k = np.floor(u).astype(int) % n; f = u % 1
    r = np.random.default_rng(592); t = r.uniform(-.16, .16, n)[k]; g = r.random(n)[k]; d = r.uniform(.5, 1, n)[k]
    round_ = np.sqrt(np.clip(1 - ((f - .5) / .53) ** 2, 0, 1)); node = np.exp(-((((Y + r.random(n)[k]) * (2 + g)) % 1 - .5) / .010) ** 2)
    fib = noise(593, 1.2, 10, 400, 1, 26)
    tone = .20 + .52 * round_ * d + t + .05 * fib + .05 * noise(594, 2.2, 1, 9)
    col = ramp(tone, (0, '2f2616'), (.3, '7b6438'), (.55, 'b59a5c'), (.8, 'dcc487'), (1, 'f4e6b8'))
    col = mix(col, ramp(tone, (0, '232819'), (.5, '7d8653'), (1, 'c9cc94')), (g > .78) * .7); col = mix(col, '5d4526', node * .6)
    lash = 0 * X
    for y0 in (.5,):
        dd = np.abs(((Y - y0 + .004 * noise(595, 2, 2, 20)) + .5) % 1 - .5); m = S(.014, .009, dd); lash = np.maximum(lash, m)
    tw = .5 + .5 * np.sin((X * 80 + Y * 300) * 2 * np.pi / 2.); col = mix(col, ramp(.4 + .5 * tw, (0, '3c2c1c'), (1, 'a88b5c')), lash)
    return finish(col, .1 + .6 * round_ * d + .1 * node + lash * (.3 + .15 * tw), .10, 1.1, 1)


def matting():
    """Plaited rush, a flat herringbone, softened with moss."""
    n = 14; u, v = X * n, Y * n; d = (np.floor(u) + np.floor(v)) % 4; hor = d < 2
    a, b = u % 1, v % 1; w = np.where(hor, np.abs(b - .5), np.abs(a - .5)) * 2; h = np.sqrt(np.clip(1 - w ** 2 * .9, 0, 1))
    fibre = np.where(hor, noise(601, 1.3, 10, 300, 20, 1), noise(602, 1.3, 10, 300, 1, 20))
    r = np.random.default_rng(603).uniform(-.1, .1, (n, n)); t = r[np.floor(v).astype(int) % n, np.floor(u).astype(int) % n]
    tone = .22 + .5 * h + t + .06 * fibre
    col = ramp(tone, (0, '2e2817'), (.35, '726238'), (.65, 'ab975c'), (1, 'ddcd95'))
    m = S(.5, 1.6, noise(604, 1.9, 2, 40)); col = mix(col, ramp(.4 + .3 * h, (0, '2f3d1f'), (1, '7f9350')), m * .7)
    return finish(col, .15 + .55 * h + .05 * fibre + .18 * m * noise(605, 1.2, 20, 300) * .3, .04, .9, 0)


def clinker():
    """Overburnt brick, black to plum, the joints thick with ash; glass ran on some of them in the fire."""
    m = 20; n = 6; w = .0035 * noise(611, 2.2, 1, 16); v = (Y + w) * m; row = np.floor(v); r = np.random.default_rng(612)
    off = r.uniform(-.08, .08, m)[(row % m).astype(int)] + .5 * (row % 2); u = (X + w) * n + off; col_ = np.floor(u)
    ids = ((row % m) * 31 + (col_ % n) * 7).astype(int) % 997; T = np.random.default_rng(613); tone, hue, bulge, tilt = (T.random(997)[ids] for _ in range(4))
    fu, fv = u % 1, v % 1; e = np.minimum(np.minimum(fu, 1 - fu) / n, np.minimum(fv, 1 - fv) / m)
    e = e + .0011 * noise(614, 1.6, 6, 160); b = S(.0012, .0065, e)
    rough = noise(615, 1.5, 6, 260); pit = S(1.5, 2.4, noise(616, 1.3, 14, 200))
    t = .26 + .34 * tone + .06 * rough - .15 * pit
    col = ramp(t, (0, '141013'), (.25, '2a2226'), (.5, '463a3c'), (.75, '655150'), (1, '86706a'))
    col = mix(col, ramp(t, (0, '1b0d0b'), (.5, '6b3427'), (1, 'a45f45')), (hue > .80) * .75)
    gl = (hue < .16) * b; col = mix(col, ramp(.5 + .12 * rough, (0, '3b1c08'), (.5, '9a5514'), (1, 'e09a32')), gl * .75)
    ash = ramp(.5 + .12 * rough, (0, '4b4644'), (1, '8f8781')); col = mix(ash, col, b)
    return finish(col, .12 + .55 * b * (.8 + .25 * bulge) + .05 * rough * b - .14 * pit * b + .04 * rough, .10 + .62 * gl + .06 * tone * b, 1.25, 1)


def wax():
    """Old beeswax, run and set: soft swells, a pale bloom over it, a few tears, dust where it lies. No lines: lines read as wood."""
    a, b = noise(621, 2.9, 1, 9, 1, 1.8), noise(622, 2.6, 2, 16, 1, 2.6); r = np.random.default_rng(627); drop = np.zeros_like(X)
    for _ in range(26):                                                  # tears: a soft bead at the end of a fading trail
        x, y, w, l = r.random(), r.random(), r.uniform(.008, .020), r.uniform(.08, .28); dx = (X - x + .5) % 1 - .5; dy = (Y - y + .5) % 1 - .5
        bead = np.exp(-(dx / w) ** 2 - (dy / (w * 1.5)) ** 2); trail = np.exp(-(dx / (w * .62)) ** 2) * S(-l, 0, dy) * (dy < 0); drop = np.maximum(drop, np.maximum(bead, trail * .55))
    h = .45 + .07 * a + .05 * b + .26 * drop; t = .60 + .075 * a + .05 * b + .12 * drop + .012 * noise(626, 1.2, 20, 300)
    col = ramp(t, (0, 'b98f58'), (.3, 'e2c591'), (.55, 'f3dfb6'), (.78, 'fbeed0'), (1, 'fffaea')); col = mix(col, 'fffdf6', S(.3, 1.9, noise(628, 2.3, 2, 40)) * .45)
    col = mix(col, '8a7a64', S(1.6, 2.7, noise(624, 1.8, 3, 60)) * .28)
    return finish(col, h, .55, .9, 3)


def coral():
    f1, f2, k, p = cells(631, 17, .85); r = np.random.default_rng(632).random(4000); cup = S(.05, .42, f1); rim = np.exp(-((f1 - .40) / .11) ** 2)
    a = np.arctan2(*(p - np.stack([X, Y], -1)).transpose(2, 0, 1)); sept = .5 + .5 * np.sin(a * 11)
    h = .25 + .5 * rim + .15 * cup * sept * (f1 < .4) + .04 * noise(633, 1.3, 10, 300); t = .25 + .6 * h + .1 * (r[k % 4000] - .5)
    col = ramp(t, (0, '8d5a52'), (.4, 'd59a8a'), (.7, 'f7d3c2'), (1, 'fff6ee'))
    return finish(col, h, .22, 1.2, 1)


def pane():
    """Small round panes of thick old glass in lead: bullseyes. Nearly white, tinted and lit by the point."""
    G = 4; m = 1.1547; j = np.floor(Y * G); u = X * G + .5 * (j % 2); fu, fv = u % 1 - .5, (Y * G) % 1 - .5; d = np.hypot(fu, fv)
    ring = .5 + .5 * np.sin(d * 46 + noise(641, 2.2, 1, 20) * .5); boss = np.exp(-(d / .07) ** 2)
    id_ = ((np.floor(u) % G) * 5 + (j % G) * 3).astype(int) % 16; t = np.random.default_rng(642).random(16)[id_]
    glass = ramp(.55 + .13 * ring + .16 * t - .30 * boss + .25 * S(.1, .46, d) * 0, (0, 'b8863c'), (.5, 'f0cd86'), (1, 'fff3cf'))
    lead = S(.455, .478, d); col = mix(glass, ramp(.5 + .1 * noise(643, 1.4, 6, 200), (0, '1a1716'), (1, '4b4542')), lead)
    return finish(col, .45 + .08 * ring * (1 - lead) + .28 * boss + .35 * np.exp(-((d - .49) / .02) ** 2), .85 - .55 * lead, .9, 0)


def oldwood():
    """Silvered planks that have stood in sun and wet: open grain, checks, a bloom of green."""
    late, fib, kn = grain(651, 10, .6, 5); chk = S(1.5, 2.6, noise(652, 1.4, 6, 300, 1, 34))
    t = .52 + .10 * noise(653, 2.4, 0, 9, 1, 4) - .26 * late + .08 * fib
    col = ramp(t, (0, '3b342d'), (.3, '6c6156'), (.55, '978a7a'), (.78, 'bdb09c'), (1, 'ded4c0'))
    col = mix(col, '6d5438', S(.4, 1.8, noise(654, 2.2, 1, 16, 1, 3)) * .5); col = mix(col, '2b211a', np.clip(kn * .85 + chk * .8, 0, 1))
    col = mix(col, '6f7c4b', S(1.2, 2.3, noise(655, 1.9, 2, 50)) * .4)
    return finish(col * dabs(656, .04), .6 - .26 * late + .07 * fib - .2 * kn - .45 * chk, .08, 1.0)


def iron():
    """Black forged plate, hammered, rust weeping from it."""
    r = noise(661, 1.8, 3, 70); d1, d2, _, _ = cells(662, 13, .9); ham = np.clip(1 - d1 * 1.2, 0, 1)
    col = ramp(.42 + .14 * ham + .05 * r, (0, '1e1b1b'), (.4, '3d3938'), (.7, '5d5855'), (1, '8b847d'))
    rust = S(.7, 2.0, noise(663, 1.8, 2, 80, 1, 2.2)); col = mix(col, ramp(.5 + .15 * r, (0, '4a2412'), (.5, '8a4a22'), (1, 'bd7a3e')), rust * .7)
    return finish(col, .5 + .16 * ham + .05 * r + .06 * rust, .5 - .4 * rust, .9)


OWN = {n: globals()[n] for n in ('paint', 'canvas', 'rope', 'basket', 'reed', 'matting', 'clinker', 'wax', 'coral', 'pane', 'oldwood', 'iron')}


def one(n):
    c, r = OWN[n]() if n in OWN else L.FN[n]()
    return n, (c * 255 + .5).astype(np.uint8), (r * 255 + .5).astype(np.uint8)


if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    out = os.path.join(HERE, '../../art/towns'); os.makedirs(out, exist_ok=True)
    tmp = os.environ.get('TOWN_TMP', '/tmp/town_tex'); os.makedirs(tmp, exist_ok=True)
    todo = sys.argv[1:] or [n for n, _ in LAYERS]
    with ProcessPoolExecutor(4) as ex:
        for n, c, r in ex.map(one, todo):
            Image.fromarray(c).save(f'{tmp}/{n}.png', compress_level=1); Image.fromarray(r, 'RGBA').save(f'{tmp}/{n}_r.png', compress_level=1)
    rows = -(-len(LAYERS) // COLS); a, b = Image.new('RGB', (N * COLS, N * rows)), Image.new('RGBA', (N * COLS, N * rows))
    for i, (n, _) in enumerate(LAYERS):
        p = (i % COLS * N, i // COLS * N); a.paste(Image.open(f'{tmp}/{n}.png'), p); b.paste(Image.open(f'{tmp}/{n}_r.png'), p)
    a.save(f'{out}/surfaces.webp', quality=86, method=4); b.save(f'{out}/surfaces_relief.webp', quality=80, method=4, exact=True)
    a.resize((1600, 400 * rows)).save(f'{tmp}/sheet.jpg')
