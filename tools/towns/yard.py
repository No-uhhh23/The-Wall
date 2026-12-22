"""What stands about between the houses, and the finding of a free place for it."""
import numpy as np
import props
from tkit import A, unit, lerp, noise3, smooth1, ring, S, TAU, NEUTRAL

WOOD, SOIL, LEAF = (.44, .37, .31), (.20, .15, .11), [(.33, .40, .20), (.28, .37, .24), (.42, .40, .20)]


class Places:
    """Keeps what is set down out of each other's way, off the paths and away from the doors."""
    def __init__(s, k, houses, way, seed=3, doors=()): s.k, s.houses, s.way, s.g, s.taken, s.doors = k, houses, way, np.random.default_rng(seed), [], doors      # houses: x, z, radius

    def free(s, x, z, r): return not s.way(x, z, r) and all(np.hypot(x - a, z - b) > q + r for a, b, q in s.houses) and all(np.hypot(x - a, z - b) > q + r for a, b, q in s.taken) and all(np.hypot(x - a, z - b) > 2.2 + r for a, b in s.doors)
    def take(s, x, z, r): s.taken.append((x, z, r))

    def by(s, r, near=(.15, 1.3), house=None, tries=400):
        """A place of radius r against a house: x, z and the yaw that has its back to the wall."""
        for _ in range(tries):
            a, b, q = s.houses[int(s.g.integers(len(s.houses)))] if house is None else s.houses[house]; t = s.g.uniform(0, TAU); d = q + r + s.g.uniform(*near); x, z = a + np.sin(t) * d, b + np.cos(t) * d
            if s.free(x, z, r): s.take(x, z, r); return x, z, float(np.degrees(t))

    def open(s, r, inside, tries=600):
        for _ in range(tries):
            x, z = inside(s.g)
            if s.free(x, z, r): s.take(x, z, r); return x, z, float(s.g.uniform(0, 360))


def wash(k, a, b, tints, sag=.28, gap=.18, wide=(.45, .95), long=(.5, 1.15), mat='linen'):
    """A line of washing from a to b, each cloth in its own folds."""
    P = k.line(a, b, .014, sag, tint=(.50, .44, .34)); a, b = A(a), A(b); L = np.linalg.norm(b - a); d = unit((b - a) * [1, 0, 1]); o = np.cross(d, [0, 1, 0]); q = .35
    at = lambda v: a + (b - a) * v - A([0, 1, 0]) * sag * 4 * v * (1 - v)
    while q < L - .5:
        w = min(k.u(*wide), L - .3 - q); h = k.u(*long); t = A(k.pick(tints)); sd = k.seed()
        if w < .25: break
        n, m = 9, 8; G = np.zeros((m, n, 3)); u = np.linspace(0, 1, n)
        for i, v in enumerate(np.linspace(0, 1, m)): fold = (.055 * np.sin(u * 9 + sd) + .05 * smooth1(u * 6 + v * 2, sd)) * (.25 + v); G[i] = np.stack([at((q + (.5 + (e - .5) * (1 - .10 * v)) * w) / L) for e in u]) - A([0, 1, 0]) * (v * h * (1 + .05 * np.sin(u * 5 + sd)))[:, None] + o * fold[:, None]
        k.sheet(G, mat, tint=t * k.u(.85, 1.1), thick=.008); [k.board(at((q + e * w) / L) + [0, .045, 0], at((q + e * w) / L) - [0, .05, 0], .02, .02, 'wood', up=o, tint=WOOD) for e in (.06, .94)]; q += w + k.u(.05, gap * 2)


def plant(k, p, kind=0, s=1.):
    """A row plant: a rosette (0), a tall leaf (1), or a pale mushroom (2)."""
    if kind == 2: return props.mushroom(k, p, .16 * s, .10 * s, (.52, .46, .36), .0, k.u(-.1, .1), False)
    n = 9 if kind == 0 else 6
    with k.at(p, k.u(0, 360), scale=s):
        for i in range(n):
            a = i * 2.4; out, up, w = (k.u(.13, .20), k.u(.06, .16), .055) if kind == 0 else (k.u(.05, .14), k.u(.28, .5), .035); d = A([np.cos(a), 0, np.sin(a)]); e = A([-np.sin(a), 0, np.cos(a)]); t = np.linspace(0, 1, 5)
            c = d * (out * t)[:, None] + A([0, 1, 0]) * (up * (np.sin(t * 2.2) if kind == 0 else t - .25 * t ** 3))[:, None]; b = w * np.sin(np.pi * np.clip(t * .9 + .08, 0, 1)) ** .8
            k.sheet(np.stack([c - e * b[:, None], c - [0, .012, 0], c + e * b[:, None]], 1), 'reed', tint=A(k.pick(LEAF)) * k.u(.8, 1.15), thick=.004)


def bed(k, p, yaw, l=2.2, w=1.0, edge=None, kind=0):
    """A kitchen garden the size of a door; edge(k, l, w) lays its border."""
    with k.at(p, yaw):
        (edge or (lambda k, l, w: [k.board(a, b, .22, .05, 'oldwood', up=u, tint=WOOD) for a, b, u in (((-l / 2, .1, -w / 2), (l / 2, .1, -w / 2), (0, 0, 1)), ((-l / 2, .1, w / 2), (l / 2, .1, w / 2), (0, 0, 1)), ((-l / 2, .1, -w / 2), (-l / 2, .1, w / 2), (1, 0, 0)), ((l / 2, .1, -w / 2), (l / 2, .1, w / 2), (1, 0, 0)))]))(k, l, w)
        x, z = np.meshgrid(np.linspace(-l / 2, l / 2, 15), np.linspace(-w / 2, w / 2, 9)); k.sheet(np.stack([x, .12 + .035 * np.cos(z / w * 3 * TAU) + .02 * smooth1(x * 5 + z * 9, k.seed()), z], -1), 'stone', tint=SOIL)
        for z in (-w / 3, 0, w / 3):
            for x in np.arange(-l / 2 + .2, l / 2 - .1, .30): k.u(0, 1) < .9 and plant(k, (x + k.u(-.04, .04), .14, z + k.u(-.03, .03)), kind if k.u(0, 1) < .9 else 1, k.u(.7, 1.15))
        k.box((-l / 2, 0, -w / 2), (l / 2, .3, w / 2))


def heap(k, p, r, h, mat, tints, n=46, size=(.05, .13), core=None):
    """A heap of lumps."""
    with k.at(p, k.u(0, 360)):
        k.lathe([(0, h * .92), (r * .3, h * .76), (r * .65, h * .33), (r * .95, .03), (r, -.03)], mat, tint=A(core or tints[0]) * .8, wob=.12)
        for i in range(n): a, q = k.u(0, TAU), k.u(0, 1) ** .6; b = k.u(*size); k.ball((np.sin(a) * r * q * 1.08, h * max(1 - q * 1.02, 0) ** .9 * .95 + b * .2, np.cos(a) * r * q * 1.08), (b, b * k.u(.6, .9), b * k.u(.7, 1.1)), mat, 1, A(k.pick(tints)) * k.u(.8, 1.15), lump=.3)
        k.box((-r * .7, 0, -r * .7), (r * .7, h * .7, r * .7))


def tool(k, p, yaw, kind=0, tint=WOOD, lean=14.):
    """A long-handled tool leaning back: shovel, rake, broom."""
    with k.at(p, yaw, -lean):
        k.tube([(0, .1, 0), (.01, .9, 0), (0, 1.55, 0)], .019, 'wood', tint=tint)
        if kind == 0: x, y = np.meshgrid(np.linspace(-.11, .11, 5), np.linspace(-.18, .16, 6)); k.sheet(np.stack([x * (1 - .5 * S(.0, -.18, y)), y, .03 * (x / .11) ** 2 - .02], -1), 'iron', tint=(.42, .39, .37), thick=.008)
        elif kind == 1: k.board((-.24, .08, 0), (.24, .08, 0), .05, .04, 'wood', tint=tint); [k.tube([(x, .08, 0), (x, -.02, .05)], .008, 'iron', n=2) for x in np.linspace(-.21, .21, 7)]
        else: [k.tube([(0, .28, 0), (x, .02, z)], (.008, .012), 'reed', n=2, tint=(.48, .40, .24)) for x in np.linspace(-.11, .11, 7) for z in (-.03, .03)]; k.lash((0, .24, 0), (0, 1, 0), .035, .08)


def logs(k, p, yaw, l=1.3, n=(6, 5, 4), r=.085, tint=WOOD):
    """Split wood, stacked."""
    with k.at(p, yaw):
        for y, m in enumerate(n):
            for i in range(m): q = r * k.u(.8, 1.1); k.tube([(-l / 2 + k.u(-.06, .06), r + y * r * 1.75, (i - (m - 1) / 2) * r * 2.05), (l / 2 + k.u(-.06, .06), r + y * r * 1.75, (i - (m - 1) / 2) * r * 2.05 + k.u(-.02, .02))], q, 'bark', 8, n=2, tint=A(tint) * k.u(.8, 1.15))
        k.box((-l / 2, 0, -n[0] * r), (l / 2, len(n) * r * 1.8, n[0] * r))


def pots(k, p, n=4, tints=((.36, .24, .18), (.30, .22, .20)), mat='clinker', s=1.):
    """Jars of a household, one of them on its side."""
    x = 0
    for i in range(n):
        r = k.u(.10, .24) * s; h = r * k.u(1.6, 2.6); a = i * 2.2 + k.u(-.3, .3); q = (.26 + .06 * i) * s * (i > 0); down = i == n - 1
        with k.at(A(p) + [np.cos(a) * q, r * .9 if down else 0, np.sin(a) * q], k.u(0, 360), 86 if down else 0): k.lathe([(0, 0), (r * .6, 0), (r * .95, h * .32), (r, h * .5), (r * .72, h * .82), (r * .55, h * .9), (r * .68, h), (r * .60, h), (r * .46, h * .88), (r * .5, h * .7), (0, h * .55)], mat, tint=A(k.pick(tints)) * k.u(.85, 1.2), wob=.03)


# ------------------------------------------------------------------ places of work: a person stands or sits at each (town_work.gd)

def post(k, kind, p, yaw):
    """Marks where somebody does `kind`, facing local +z."""
    with k.at(p, yaw): k.spot('work_' + kind, (0, 0, 0)); k.spot('work_' + kind, (0, 0, 1))


def along(pl, seg, r, gap=(.05, .9), tries=500):
    """A free place beside the ways, so that whoever works there is seen: x, z and the yaw that looks at the way."""
    L = A([np.linalg.norm(A(b) - A(a)) for a, b, _ in seg])
    for _ in range(tries):
        a, b, w = seg[int(pl.g.choice(len(seg), p=L / L.sum()))]; a, b = A(a), A(b); d = unit(b - a); sg = pl.g.choice([-1, 1]); o = A([-d[1], d[0]]) * sg; c = a + (b - a) * pl.g.uniform(.05, .95) + o * (w * .62 + r + pl.g.uniform(*gap))
        if pl.free(c[0], c[1], r) and all(np.hypot(b_['c'][0] - c[0], b_['c'][2] - c[1]) > r * .85 + min(b_['h'][0], b_['h'][2]) or b_['c'][1] - b_['h'][1] > 2.2 for b_ in pl.k.boxes) and all(np.hypot(p_[0][0] - c[0], p_[0][2] - c[1]) > r * .9 for p_ in getattr(pl.k, 'poles', ())): pl.take(c[0], c[1], r); return float(c[0]), float(c[1]), float(np.degrees(np.arctan2(-o[0], -o[1])))


def bedding(k, p, yaw, cover, straw=(.46, .38, .22), y=0.):
    """A straw mattress, a rolled coat for a pillow, a blanket kicked down; somebody lies on it, head at -z."""
    with k.at(p, yaw):
        u, v = np.meshgrid(np.linspace(-1, 1, 15), np.linspace(-1, 1, 25)); e = np.clip(1 - np.abs(u) ** 6, 0, 1) ** .5 * np.clip(1 - np.abs(v) ** 14, 0, 1) ** .5
        k.sheet(np.stack([u * .46, y + .02 + .10 * e + .012 * smooth1(u * 7 + v * 11, k.seed()) * e, v * 1.02], -1), 'linen', tint=straw, thick=.01)
        k.ball((0, y + .15, -.86), (.27, .075, .15), 'linen', 2, A(cover) * .8, lump=.18); u, v = np.meshgrid(np.linspace(-1, 1, 17), np.linspace(0, 1, 9))
        k.sheet(np.stack([u * .52, y + .125 + .05 * np.abs(np.sin(u * 5 + v * 3)) * (1 - .4 * v) - .11 * np.abs(u) ** 7, .72 + v * .34 + .05 * np.sin(u * 4)], -1), 'linen', tint=cover, thick=.018)
