#!/usr/bin/env python3
"""Carves real rock onto every steep face near the rim of the world: beds that stand out as ledges and
overhang the softer ones below, upright joints, buttresses, clefts. One mesh for each block of 512 m.

  godot --headless --path . --script res://tools/rim/dump_heights.gd -- /tmp/rh
  python3 tools/rim/carve_cliffs.py /tmp/rh /tmp/rock [only blocks: 20_9 21_9 ...]
  godot --headless --path . --script res://tools/rim/pack_cliffs.gd -- /tmp/rock

The rock is a solid described by a number for every point (above 0: air). It is the ground's own height field,
swollen outward on steep places by out(): so it always lies in front of the ground, never on a place one can walk."""
import os, sys
import multiprocessing as mp
import numpy as np
from scipy import ndimage as nd
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components

SP, X0, Z0, W = 8.0, -5632.0, -7680.0, 1409
BLOCK = 512.0
DX, DY = 6.4, 5.6             # how fine the rock is, across and upright
LOW = -352.0                  # just under the cloud
LIPS = [(-3468.4, 926.6, -.995, .101), (-4878.2, -1310.3, -.931, .366), (-4284.6, -3526.8, -.936, -.353), (-1926.2, -6317.7, -.586, -.810),
        (1547.2, -6370.3, .094, -.996), (4791.3, -3218.9, .964, -.267), (4226.2, -1088.9, .986, -.167), (3275.3, 1366.6, .860, .510)]
src, dst = sys.argv[1], sys.argv[2]
H = np.fromfile(src + '/heights.bin', 'f4').reshape(-1, W)
IN = np.fromfile(src + '/inside.bin', 'f4').reshape(-1, W)
REG = np.fromfile(src + '/region.bin', 'u1').reshape(-1, W)
ROWS = H.shape[0]
gz, gx = np.gradient(H, SP)
G = np.hypot(gx, gz)
XS, ZS = X0 + SP * np.arange(W), Z0 + SP * np.arange(ROWS)
XX, ZZ = np.meshgrid(XS, ZS)
own = (np.abs(XX) <= 2048 + 24) & (ZZ >= -6144 - 24) & (ZZ <= 2048 + 24)

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

# Not on the very top of a needle, or its tip would swell into a club.
CREST = ss(-14., -3., H - nd.maximum_filter(H, 5)) * ss(6., 20., H - nd.uniform_filter(H, 7))
STEEP = ss(0.95, 1.7, G) * (1 - CREST) * ~own * ss(2040, 1980, ZZ) * ss(900, 1080, np.hypot(XX - 2850, ZZ + 4480))     # the Red Dunes are sand all through
# Inside the rim the mountains have their shape from water (wear.py): only sheer walls carry rock of their own.
STEEP *= np.maximum(ss(110, 50, IN), 0)
FREE = np.ones_like(H)          # 0 where the rivers fall
for x, z, dx, dz in LIPS:
    along, side = (XX - x) * dx + (ZZ - z) * dz, np.abs((XX - x) * dz - (ZZ - z) * dx)
    FREE = np.minimum(FREE, np.maximum(ss(56, 84, side), ss(-30, -60, along)))
EDGE = nd.gaussian_filter(np.minimum(1.0 / np.sqrt(1 + G * G), 1.0), 0.6)
TOP = nd.maximum_filter(H, 5)    # rock never rises above the brink it hangs from
LEVEL = nd.minimum_filter(np.where((G < 1.1) & (H > -8), H, 9e3), 7)      # the nearest ground one can stand on
LEVEL[LEVEL > 8e3] = -9e3
rng = np.random.default_rng(7)
N3 = rng.random((64, 64, 64)).astype('f4')

def noise(x, y, z, size, k=0):          # 0..1, smooth, repeats after 64 sizes
    q = np.stack([x / size + 7.3 * k, y / size + 3.1 * k, z / size + 11.7 * k])
    f = np.floor(q); q = q - f; q = f + q * q * (3 - 2 * q)
    return nd.map_coordinates(N3, q, order=1, mode='grid-wrap')

def rnd(i, k):                            # one number 0..1 for each whole number
    return np.modf(np.abs(np.sin(i * (12.9898 + k * 3.7) + k * 4.1)) * 43758.5453)[0]

def at(f, x, z):
    return nd.map_coordinates(f, [(z - Z0) / SP, (x - X0) / SP], order=1, mode='nearest')

def level(x, y, z):                       # the same lines as in rim_cliff.gdshaderinc
    # Folded: level here, tilted by a third there, so no two ranges are laid alike.
    return y + 64. * np.sin(x * .0047 + 1.3 * np.sin(z * .0031)) + 40. * np.sin(z * .0059 + x * .0026 + 1.)

def kind_of(x, z):                        # (massive smooth walls, sharp ribs and gullies), 0..1 each, by range
    a = noise(x, z * 0, z, 1150., 6); b = noise(x, z * 0, z, 950., 7)
    return ss(.64, .78, a), ss(.55, .70, b) * (1 - .8 * ss(.64, .78, a))

def bed_of(l):
    return (l + np.sin(l * .043) * 9. + np.sin(l * .017 + 2.) * 12.) / 27.

def columns(x, z, size, seed):            # distance to the joint between the nearest two columns, and the column's number
    ci, cj = np.floor(x / size), np.floor(z / size)
    d1 = np.full(x.shape, 9e9); d2 = d1.copy(); who = np.zeros(x.shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            n = (ci + a) * 57.0 + (cj + b) * 131.0 + seed * 17.0
            px, pz = (ci + a + .15 + .7 * rnd(n, 1)) * size, (cj + b + .15 + .7 * rnd(n, 2)) * size
            d = np.hypot(x - px, z - pz)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d)); who = np.where(near, n, who); d1 = np.where(near, d, d1)
    return d2 - d1, who

def out(x, y, z):
    """How far the rock stands out before the ground there, in metres."""
    big = noise(x, y * .45, z, 150., 1) * 2 - 1
    mid = noise(x, y, z, 58., 2) * 2 - 1
    wx, wz = x + mid * 9, z + big * 12
    massive, ribs = kind_of(x, z)
    b = bed_of(level(x, y, z) + mid * 3.)
    i, f = np.floor(b), b - np.floor(b)
    r0 = rnd(i, 9)
    here = noise(x, i * 41., z, 70. + 150. * r0, 3) * 2 - 1         # a ledge comes and goes along the face
    r = rnd(i, 1)
    ledge = (r * r * 30. - 7. + here * 6.) * (ss(0., .10, f) * (1 - .55 * ss(.86, 1., f)))
    gap, who = columns(wx, wz, 78., np.floor((b + 40) / 4.))
    block = (rnd(who, 3) - .5) * 19. - 9. * ss(8., 0., gap)
    gap2, who2 = columns(wx + 31, wz, 33., np.floor(i / 2.))
    block += (rnd(who2, 4) - .5) * 7. - 3. * ss(6., 0., gap2)
    # A few great breaks: buttresses as wide as a castle, some fallen away, a deep cleft between two.
    gap0, who0 = columns(x + mid * 7 + big * 20, z - mid * 7, 235., np.floor((y + big * 60) / 420.))
    fell = rnd(who0, 7)
    block += (fell - .5) * 26. - 30. * ss(17., 2., gap0) - 14. * (fell < .3) * ss(-30., 40., y - 330. * rnd(who0, 8) + 60.)
    # Thick beds are made of thinner ones.
    i3 = np.floor(b * 3.)
    ledge += (rnd(i3, 5) - .5) * 12. * noise(x, i3 * 23., z, 44., 4) * ss(0., .2, b * 3. - i3)
    ledge *= (1 - .45 * massive) * (1 - .4 * ribs)
    # The western brink faces the evening sun: flat light, so it needs deeper ledges and joints to show any.
    west = ss(900., 450., np.hypot(x + 4900., z + 1450.))
    ledge *= 1. + .6 * west; block *= 1. + .35 * west
    # Ribs: knife edges that run down the face, with a gully between two.
    fold = noise(x + mid * 10., y * .16, z, 74., 8)
    rib = (1. - np.abs(fold * 2. - 1.) * 2.6) * 17. * ribs + big * 12. * massive
    block *= (1 - .5 * ribs) * (1 - .2 * massive)
    return 7. + 6. * west + rib + big * 13. + mid * 2. + (noise(x, y * 1.3, z, 24., 5) - .5) * 1.5 + ledge + block

def solid(x, y, z):
    s, free, top, h, e = at(STEEP * ss(0., .25, FREE), x, z), at(FREE, x, z), at(TOP, x, z), at(H, x, z), at(EDGE, x, z)
    f = np.clip((y - h) * e, -60., 60.)
    o = np.full(x.shape, -14., 'f8')
    k = (s > .02) & (np.abs(f) < 45.)
    if k.any():
        # Its crown thins out toward the brink, so nothing stands up over ground one walks on.
        o[k] = -14. + (np.maximum(out(x[k], y[k], z[k]) * (.3 + .7 * free[k]) - 2. * (1 - free[k]), -2.) + 14.) * s[k]
    o = np.where(o > 18., 18. + 24. * (1 - np.exp(-(np.maximum(o, 18.) - 18.) / 24.)), o)      # never cut off flat
    return np.maximum(f - o, y - top - 3. * s)

def block(key):
    bx, bz = key
    x0, z0 = X0 + bx * BLOCK, Z0 + bz * BLOCK
    j, i = int(bz * 64), int(bx * 64)
    st, hh = STEEP[j:j + 65, i:i + 65], H[j:j + 65, i:i + 65]
    pick = (st > .3) & (hh > LOW - 40)
    if pick.sum() < 12:
        return None
    xs = x0 + DX * np.arange(-1, int(BLOCK / DX) + 2)
    lo = max(LOW, hh[pick].min() - 60); hi = hh[pick].max() + 45
    ys = np.arange(np.floor(lo / DY), np.ceil(hi / DY) + 1) * DY
    zs = z0 + DX * np.arange(-1, int(BLOCK / DX) + 2)
    x, y, z = np.meshgrid(xs, ys, zs, indexing='ij')
    d = solid(x, y, z)
    # Surface nets: a corner in every cell the surface crosses, a square over every edge it crosses.
    s = d < 0
    c = np.zeros(tuple(n - 1 for n in d.shape), int)
    for a in (0, 1):
        for b in (0, 1):
            for e in (0, 1):
                c += s[a:a + c.shape[0], b:b + c.shape[1], e:e + c.shape[2]]
    cells = np.argwhere((c > 0) & (c < 8))
    if len(cells) < 20:
        return None
    num = np.full(c.shape, -1); num[tuple(cells.T)] = np.arange(len(cells))
    pos, cnt = np.zeros((len(cells), 3)), np.zeros(len(cells))
    corner = [(a, b, e) for a in (0, 1) for b in (0, 1) for e in (0, 1)]
    for p in corner:
        for ax in range(3):
            if p[ax]: continue
            q = list(p); q[ax] = 1
            da, db = d[tuple((cells + p).T)], d[tuple((cells + q).T)]
            m = (da < 0) != (db < 0)
            t = np.where(m, da / np.where(m, da - db, 1), 0)
            v = np.array(p, float)[None, :].repeat(len(cells), 0); v[:, ax] = t
            pos += v * m[:, None]; cnt += m
    pos = (cells + pos / cnt[:, None]) * [DX, DY, DX] + [xs[0], ys[0], zs[0]]
    quads = []
    for ax in range(3):
        a1, a2 = (ax + 1) % 3, (ax + 2) % 3
        sl = [slice(None)] * 3; sl[ax] = slice(0, -1); s0 = s[tuple(sl)]
        sl[ax] = slice(1, None); s1 = s[tuple(sl)]
        e = np.argwhere(s0 != s1)
        ok = (e[:, a1] > 0) & (e[:, a2] > 0) & (e[:, a1] < c.shape[a1]) & (e[:, a2] < c.shape[a2])
        for k in (0, 2):         # each square belongs to one block only
            ok &= (e[:, k] >= 1) & (e[:, k] < c.shape[k] - (0 if k == ax else 0))
        e = e[ok]
        o1, o2 = np.zeros(3, int), np.zeros(3, int); o1[a1] = 1; o2[a2] = 1
        q = np.stack([num[tuple((e - o1 - o2).T)], num[tuple((e - o2).T)], num[tuple(e.T)], num[tuple((e - o1).T)]], 1)
        flip = s0[tuple(e.T)]
        q[flip] = q[flip][:, ::-1]
        quads.append(q)
    q = np.concatenate(quads); q = q[(q >= 0).all(1)]
    # Nothing that lies under the ground.
    buried = pos[:, 1] < at(H, pos[:, 0], pos[:, 2]) - 3.0
    q = q[~buried[q].all(1)]
    # Loose crumbs in the air go; a boulder that touches the block's edge may go on next door.
    link = csr_matrix((np.ones(len(q) * 3), (np.repeat(q[:, 0], 3), q[:, 1:].ravel())), (len(pos), len(pos)))
    _, part = connected_components(link, False)
    size = np.bincount(part[q[:, 0]], minlength=part.max() + 1)
    q = q[size[part[q[:, 0]]] > 90]
    if len(q) < 20:
        return None
    used = np.unique(q); back = np.full(len(pos), -1); back[used] = np.arange(len(used))
    pos, q = pos[used], back[q]
    # Shade and light at every corner from the solid itself, finer than its triangles.
    e = 1.6; X, Y, Z = pos.T
    n = np.stack([solid(X + e, Y, Z) - solid(X - e, Y, Z), solid(X, Y + e, Z) - solid(X, Y - e, Z), solid(X, Y, Z + e) - solid(X, Y, Z - e)], 1)
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-6
    # The finer light leans no further from the triangles than the photo laid on them can bear.
    tt = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    face = np.cross(pos[tt[:, 2]] - pos[tt[:, 0]], pos[tt[:, 1]] - pos[tt[:, 0]])
    own_n = np.stack([np.bincount(tt.ravel(), np.repeat(face[:, a], 3), len(pos)) for a in range(3)], 1)
    own_n /= np.linalg.norm(own_n, axis=1)[:, None] + 1e-6
    print('agree', round(float((own_n * n).sum(1).mean()), 2)) if key == (20, 8) else None
    n = n * .4 + own_n * .6; n /= np.linalg.norm(n, axis=1)[:, None] + 1e-6
    open_ = np.zeros(len(pos))
    for reach, up in ((7., .3), (16., .8), (34., 1.4)):
        w = n + [0, up, 0]; w /= np.linalg.norm(w, axis=1)[:, None] + 1e-6
        v = pos + w * reach
        open_ += np.clip(solid(*v.T) / (reach * .75), 0, 1) / 3
    # Edges are worn pale, corners stay dark; every block broke off at another time, so each has its own tone.
    bend = sum(solid(*(pos + n * a).T) for a in (-6., 6.)) / 6.
    tone = (rnd(columns(X, Z, 78., np.floor((Y + 40) / 108.))[1], 6) - .5) * .22
    open_ = np.clip(open_ * .82 + np.clip(bend, -1., .8) * .30 + tone, 0, 1)
    t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    jj, ii = np.clip(((Z - Z0) / SP).round().astype(int), 0, ROWS - 1), np.clip(((X - X0) / SP).round().astype(int), 0, W - 1)
    # What somebody could bump into: near walkable ground, within the rim, up to 16 m over it.
    low = pos[t].min(1)[:, 1]; mid = pos[t].mean(1)
    solid_ = (at(LEVEL, mid[:, 0], mid[:, 2]) + 16. > low) & (at(IN, mid[:, 0], mid[:, 2]) > -2.) & (low > at(H, mid[:, 0], mid[:, 2]) - 12.)
    name = f'{dst}/{bx}_{bz}'
    with open(name + '.bin', 'wb') as f:
        np.array([len(pos), len(t)], 'i4').tofile(f)
        (pos - [x0, 0, z0]).astype('f4').tofile(f); n.astype('f4').tofile(f)
        open_.astype('f4').tofile(f); np.maximum(*kind_of(X, Z)).astype('f4').tofile(f); REG[jj, ii].tofile(f); t.astype('i4').tofile(f); solid_.astype('u1').tofile(f)
    return len(t), int(solid_.sum())

if __name__ == '__main__':
    os.makedirs(dst, exist_ok=True)
    keys = [tuple(map(int, a.split('_'))) for a in sys.argv[3:]] or [(a, b) for a in range(22) for b in range(20)]
    with mp.Pool(4) as pool:
        n = pool.map(block, keys, 1)
    print('blocks', sum(k is not None for k in n), 'triangles', sum(k[0] for k in n if k), 'solid', sum(k[1] for k in n if k), 'most in one', max(k[1] for k in n if k))
