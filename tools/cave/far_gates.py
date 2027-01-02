"""The gates beyond the Wall: the twins of the cave's own (gates.py), same carving, same keepers, twice the size, each in a cliff
of broken rock that bends back at its rim under the crag of its land (scripts/beyond/beyond_arch.gd). The stone itself is the land's
own: art/shaders/terrain_pbr.gdshader with GATE defined. Needs /tmp/cave/plan.json (build.py) and /tmp/keepers (keepers.py).

python3 tools/cave/far_gates.py [spawn ...]  -> /tmp/far/*.bin, art/beyond/gates/*.webp; then
godot --headless --path . --script res://tools/cave/pack_far.gd -- /tmp/far  -> models/gates/*.res"""
import json, os, sys
import numpy as np, scipy.ndimage as nd
from PIL import Image
import gates, keepers
from gates import ss, HW, WIDE, HIGH, LOW, PX, PY, ROOT

OUT = '/tmp/far'; SIZE = 2.15      # the cave's gates are 4.6 m wide


def openness(g, kinds):
    """How much of the sky each point of the face sees: looked for round it in the face drawn as heights, its keepers in it."""
    h = .05; us, vs = np.arange(-11.4, 11.4, h), np.arange(-3.2, 15, h); on = g['k'] == 2; Z = np.full((len(vs), len(us)), np.nan); z = g['w'][on]
    a, b = ((g['v'][on] - vs[0]) / h).round().astype(int), ((g['u'][on] - us[0]) / h).round().astype(int); ok = (a >= 0) & (a < len(vs)) & (b >= 0) & (b < len(us)); Z[a[ok], b[ok]] = z[ok]
    idx = nd.distance_transform_edt(np.isnan(Z), return_distances=False, return_indices=True); Z = nd.gaussian_filter(Z[tuple(idx)], .8)
    X, Y = np.meshgrid(us, vs); X0 = X - g['lean'] * np.maximum(Y, 0); Y0 = Y.copy()
    for _ in range(6): Y0 = Y - ss(gates.SPRING - .9, gates.SPRING + HW, Y0) * g['tall'] * np.clip(1 - np.abs(X0) / 2.9, 0, 1)
    way = (np.abs(X0) < HW - .05) & (Y0 < gates.SPRING) | (np.hypot(X0, Y0 - gates.SPRING) < HW - .05); q_ = g['great']; Z[way] = -4.
    for (sx, w0), (kind, mir) in kinds:
        q = np.load(f'{keepers.OUT}/{kind}.npz'); d = q['img'][..., 3] / 255. * (keepers.FRONT - keepers.BACK) + keepers.BACK; d = np.where(q['sil'], d, -9); d = d[:, ::-1] if mir else d
        x, y = (X - sx * (HW + gates.BESIDE)) / q_, (Y - .1) / q_; m = (np.abs(x) < keepers.HALF - .02) & (y > keepers.LOW + .02) & (y < keepers.HIGH - .02); s = nd.map_coordinates(d, [(keepers.HIGH - y[m]) * keepers.PH / (keepers.HIGH - keepers.LOW), (x[m] + keepers.HALF) * keepers.PW / (2 * keepers.HALF)], order=0, mode='nearest'); Z[m] = np.maximum(Z[m], w0 + s * q_)
    sky = np.zeros_like(Z); all_ = 0.
    for t in np.arange(12) / 12 * 2 * np.pi:
        up = np.zeros_like(Z)
        for d in (.08, .16, .28, .45, .7, 1.1, 1.7, 2.6, 3.8): up = np.maximum(up, (nd.shift(Z, (-np.sin(t) * d / h, -np.cos(t) * d / h), order=0, mode='nearest') - Z) / d)
        w = 1. + .8 * np.sin(t); sky += w * (1 - up / np.sqrt(1 + up * up)); all_ += w
    sky /= all_; return nd.map_coordinates(nd.gaussian_filter(sky, .8), [(g['v'] - vs[0]) / h, (g['u'] - us[0]) / h], order=1, mode='nearest')


def make(i, name):
    door = dict(D[i], p=[0, 0, 0], out=[0, 0, 1]); P, N, T, uv, worked, g = gates.sheet(i, door, None); side = g['side']; who = [(keepers.KIND(i, sx, side), keepers.TURNED(i, sx)) for sx, _ in g['keepers']]; n = g['u'].size
    sky = np.ones(len(P)); tun = (g['k'] < 1).ravel(); sky[:n] = np.where(tun, 1., openness(g, list(zip(g['keepers'], who))).ravel()); deep = P[:, 2]; sky *= np.where(np.r_[g['k'].ravel(), np.zeros(len(P) - n)] < 2, .10 + .90 * np.exp(np.minimum(deep + .2, 0) / 1.9), 1.)
    within = uv[:, 2] >= len(gates.SIGNS) if i < len(gates.SIGNS) else None; lift = uv[:, 2] - np.where(within, len(gates.SIGNS), i); floor = np.arange(len(P)) >= n
    col = np.stack([np.clip(sky, 0, 1), np.clip(worked, 0, 1), np.clip(lift / .4, 0, 1), np.where(floor, 0., 1.)], 1)
    inner = within[T].all(1); keep = ~inner
    L = gates.sheet(i, door, None, True); flat = L[0][L[1]].reshape(-1, 3) * SIZE
    with open(f'{OUT}/{name}.bin', 'wb') as f:
        for a, t in ((P * SIZE, 'f4'), (N, 'f4'), (uv[:, :2], 'f4'), (np.stack([np.where(within, 1., 0.), uv[:, 3]], 1), 'f4'), ((col * 255 + .5), 'u1'), (T[keep][:, ::-1], 'i4'), (T[inner][:, ::-1], 'i4'), (flat, 'f4')): f.write(np.ascontiguousarray(a).astype(t).tobytes())
    im = gates.one((D[i], i), False); Image.fromarray(im, 'RGBA').save(f'{ROOT}/art/beyond/gates/{name}.webp', quality=93, method=4, exact=True, use_sharp_yuv=True)
    from scipy.interpolate import griddata      # how far out the face stands, every metre: what grows on it needs that
    on = (g['k'] == 2); gu, gv = np.meshgrid(np.arange(-16, 17), np.arange(0, 25)); front = griddata((g['u'][on] * SIZE, g['v'][on] * SIZE), g['w'][on] * SIZE, (gu, gv), method='linear', fill_value=-9.); front[(np.hypot(gu, np.maximum(gv - gates.SPRING * SIZE, 0)) < (HW + .1) * SIZE)] = -9.
    head = dict(name=name, front=front.round(2).ravel().tolist(), v=len(P), i=int(keep.sum() * 3), way=int(inner.sum() * 3), solid=len(flat), keepers=[dict(kind=int(k) if (i, sx) not in gates.ROBBED else 100 + i, body=int(k), turned=bool(m), great=g['great'], at=[sx * (HW + gates.BESIDE) * SIZE, .1 * SIZE, w0 * SIZE]) for (sx, w0), (k, m) in zip(g['keepers'], who)], sky=[round(float(sky[:n][g['k'].ravel() == 2].mean()), 2)])
    print(name, len(P), 'points', len(T), 'faces', flush=True); return head


def bodies():
    L = []
    for what in [*range(8), *[100 + i for i, _ in sorted(gates.ROBBED)]]:
        if what < 8: q = np.load(f'{keepers.OUT}/{what}.npz'); P, N, T = q['P'].astype(float), q['N'].astype(float), q['T']; kind = what
        else:
            i = what - 100; sx = dict(gates.ROBBED)[i]; side = [-1, 1][(i * 7 // 3) % 2]; kind = keepers.KIND(i, sx, side); P, N, T = keepers.body(i, sx, side, gates.BROKEN)
            if keepers.TURNED(i, sx): P, N, T = P * [-1, 1, 1], N * [-1, 1, 1], T[:, ::-1]      # (as all are kept: unturned)
        uv = np.stack([(P[:, 0] + keepers.HALF) / (2 * keepers.HALF), (keepers.HIGH - P[:, 1]) / (keepers.HIGH - keepers.LOW)], 1); uv2 = np.stack([np.full(len(P), 2. + kind), P[:, 2]], 1); col = np.full((len(P), 4), 255.); col[:, 0] = 255 * (.45 + .55 * ss(.0, .25, P[:, 2]))
        with open(f'{OUT}/keeper_{what}.bin', 'wb') as f:
            for a, t in ((P * SIZE, 'f4'), (N, 'f4'), (uv, 'f4'), (uv2, 'f4'), (col, 'u1'), (T[:, ::-1], 'i4')): f.write(np.ascontiguousarray(a).astype(t).tobytes())
        L.append(dict(name=f'keeper_{what}', v=len(P), i=int(T.size), solid=0))
    return L


if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    D = json.load(open('/tmp/cave/plan.json'))['doors']; os.makedirs(OUT, exist_ok=True); os.makedirs(ROOT + '/art/beyond/gates', exist_ok=True); Image.MAX_IMAGE_PIXELS = None; SHEET = np.array(Image.open(ROOT + '/art/cave/gates.webp').convert('RGBA'))
    want = [(i, d['spawn']) for i, d in enumerate(D) if len(sys.argv) < 2 or d['spawn'] in sys.argv[1:]]
    with ProcessPoolExecutor(4) as ex: L = list(ex.map(make, *zip(*want)))
    Image.fromarray(SHEET[PY * 6:, PX * 2:], 'RGBA').save(ROOT + '/art/beyond/gates/way.webp', quality=93, method=4, exact=True, use_sharp_yuv=True); json.dump(L + bodies(), open(OUT + '/head.json', 'w'))
