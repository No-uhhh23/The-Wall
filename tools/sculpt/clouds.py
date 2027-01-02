"""Great clouds for the far sky behind the giants beyond the Wall, grown puff on puff in a block of air and lit from
three sides: red = light from the right, green = from the left, blue = from above, alpha = how thick.
art/shaders/great_cloud.gdshader mixes them for each land's own sun.   python3 tools/sculpt/clouds.py [name] [scale]"""
import sys
import numpy as np
from scipy import ndimage as nd
from PIL import Image

def noise(shape, size, rng):
    n = rng.standard_normal([int(np.ceil(s / size)) + 4 for s in shape]).astype(np.float32)
    z = nd.zoom(n, [size] * 3, order=2)[tuple(slice(int(size), int(size) + s) for s in shape)]
    return z / z.std()

def puffs(seeds, rng, grow=((9, .52), (8, .50), (6, .48)), up=.25):
    """Cauliflower: every ball carries smaller ones on its outside, more of them above."""
    out = list(seeds); level = list(seeds)
    for count, part in grow:
        new = []
        for x, y, z, r in level:
            for _ in range(count):
                d = rng.standard_normal(3); d[1] += up; d /= np.linalg.norm(d)
                if d[1] < -.45: continue
                q = r * part * rng.uniform(.65, 1.2); new.append((x + d[0] * r * .86, y + d[1] * r * .86, z + d[2] * r * .86, q))
        out += new; level = new
    return out

def field(balls, W, H, D, s, floor=None):
    f = np.full((H, W, D), -.35, np.float32)      # (row 0 = the ground)
    for x, y, z, r in balls:
        R = r * 1.35; i = [max(int((c - R) * s), 0) for c in (y, x, z)]; j = [min(int((c + R) * s) + 1, m) for c, m in zip((y, x, z), (H, W, D))]
        if any(a >= b for a, b in zip(i, j)): continue
        g = np.ogrid[i[0]:j[0], i[1]:j[1], i[2]:j[2]]; d = 1 - np.sqrt((g[0] / s - y) ** 2 + (g[1] / s - x) ** 2 + (g[2] / s - z) ** 2) / r
        box = f[i[0]:j[0], i[1]:j[1], i[2]:j[2]]; np.maximum(box, (d * min(r * 7., 1.)).astype(np.float32), out=box)
    return f

def light(f, axis, back, s, dense):
    c = np.cumsum(np.flip(f, axis) if back else f, axis, dtype=np.float32); c = np.flip(c, axis) if back else c
    c *= -.16 * dense / s; np.exp(c, out=c); return c

def gather(c, w):      # (c ** 6.25 is the straight light; what has gone astray inside, c itself, fills the shade)
    return np.stack([((.72 * c[i] ** 6.25 + .28 * c[i]) * w[i]).sum(1) for i in range(len(c))])

SHAPES = {}
def shape(f): SHAPES[f.__name__] = f; return f

@shape
def tower(rng):      # a thunderhead: a boiling stem, and the anvil it has spread against the roof of the sky
    b = [(1.0 + rng.normal(0, .10) + .05 * t * 4, .12 + .62 * t, .16 + rng.normal(0, .02), .235 - .28 * t * (1 - t) - .05 * t + rng.uniform(-.03, .03)) for t in np.linspace(0, 1, 13)]
    b += [(x, .13 + rng.uniform(0, .10), .16, rng.uniform(.09, .17)) for x in np.linspace(.18, 1.85, 13)]
    b += [(.62, .36, .15, .13), (1.42, .30, .15, .13), (1.36, .46, .14, .10)]
    b += [(1.02 + .62 * u, .80 + .05 * abs(u) + rng.normal(0, .012), .16 + rng.normal(0, .03), (.120 if u < 0 else .125) * (1.08 - abs(u)) + .022) for u in np.linspace(-.9, 1, 34)]
    return puffs(b, rng), []

@shape
def bank(rng):      # a range of heaped cloud
    top = lambda x: .30 + .17 * np.sin(x * 3.1 + .6) + .10 * np.sin(x * 7.3 + 2)
    b = [(x + rng.normal(0, .02), y, .16 + rng.normal(0, .02), rng.uniform(.10, .17) * (1.1 - .5 * y)) for x in np.linspace(.12, 1.88, 17) for y in np.arange(.08, top(x), .11)]
    return puffs(b, rng), []

@shape
def wall(rng):      # blown sand or smoke: lobe rolling over lobe, higher to one side
    b = [(x + rng.normal(0, .03), y, .10 + .10 * (1 - y) + rng.normal(0, .02), rng.uniform(.09, .15)) for x in np.linspace(.05, 1.95, 21) for y in np.arange(.05, .80 - .30 * abs(x - .8) ** 1.3 + .06 * np.sin(x * 9), .10)]
    return puffs(b, rng, ((8, .58), (8, .52), (6, .5)), .05), []

def bake(name, k=1.0):
    rng = np.random.default_rng({'tower': 4, 'bank': 9, 'wall': 2}[name]); s = 640 * k; W, H, D = int(2 * s), int(s), int(.66 * s)
    balls, thin = ([(x, y * .93, z + .17, r) for x, y, z, r in b] for b in SHAPES[name](rng)); f = field(balls, W, H, D, s)
    if thin: f = np.maximum(f, field(thin, W, H, D, s) * .55)
    
    for size, much in ((26, .050), (11, .036), (5, .026)):      # one after the other: these blocks are large
        n = noise(f.shape, size * k, rng); f -= much * (n if size == 26 else np.abs(n, out=n)); del n
    f += .015; f *= 9; np.clip(f, 0, 1, out=f)
    y = np.arange(H) / s; f *= np.clip(y / .07, 0, 1)[:, None, None] ** .7      # it thins out below, into the haze
    w = np.cumsum(f, 2, dtype=np.float32); w *= -46 / s; np.exp(w, out=w); a = 1 - w[:, :, -1]; w *= f; w /= w.sum(2, keepdims=True) + 1e-6
    out = [gather(light(f, ax, back, s, 20), w) for ax, back in ((1, True), (1, False), (0, True))]
    out = np.stack(out + [a], -1)[::-1]
    edge = np.minimum(np.arange(W), np.arange(W)[::-1]) / W; out[..., 3] *= np.clip(edge / .06, 0, 1) ** 1.5
    good = out[..., 3] > .02      # (no dark seam where it ends)
    for c in range(3): out[..., c] = np.where(good, out[..., c], nd.gaussian_filter(out[..., c] * good, 6) / (nd.gaussian_filter(good.astype(np.float32), 6) + 1e-3))
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(f'art/textures/clouds/great_{name}.png' if k >= .8 else f'/tmp/cl/{name}.png')

if __name__ == '__main__':
    k = float(sys.argv[2]) if len(sys.argv) > 2 else .8
    for n in ([sys.argv[1]] if len(sys.argv) > 1 and sys.argv[1] != 'all' else SHAPES): bake(n, k)
