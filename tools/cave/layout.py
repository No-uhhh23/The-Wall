"""What stands where in the cave: how high each hall is, its columns, pools,
dripstone, lanterns and glowing things. Everything here is by hand or grown
from fixed seeds; the halls, tunnels and doorways themselves come from the game.
"""
import math
import numpy as np
import field as F

# hall: roof height, how much flowstone (-.5 broken rock .. +.5 all flowstone)
HALLS = [(37, .10), (21, .35), (30, .05), (13.5, .30), (27, -.35), (43, -.25), (25, .0)]
# x, z, radius of the standing columns (the first of each hall are WallCavern.COLUMNS)
COLS = [(-6, -398, 2.7), (13.5, -380.5, 1.5), (58, -446, 3.0), (74, -520, 3.0), (-62, -414, 2.2),
        (-15.5, -400.5, 1.2), (-69, -429, 1.3), (-47.5, -427.5, 1.1), (38, -431, 1.5), (66, -431, 1.7),
        (-25, -489, 1.1), (-39.5, -491, 1.3), (-42, -503, 1.0), (-22.5, -508.5, 1.0), (-31.5, -508, .8), (-37, -484, .8),
        (-88.5, -511, 1.5), (-104, -513, 1.2), (84, -529, 2.0), (57.5, -530, 1.5), (19, -583, 1.4), (1.5, -600.5, 1.7), (22, -597, 1.0)]
# x, z, half width, half depth, how deep, turn
POOLS = [(11.0, -402.0, 6.6, 4.6, .75, .35), (-15.0, -379.5, 3.4, 2.2, .5, -.3),
         (57.0, -439.0, 5.2, 3.6, .8, .3), (-66.0, -407.5, 4.4, 2.6, .6, .1), (-93.0, -514.0, 5.0, 2.8, .7, .1),
         (80.5, -536.0, 6.0, 4.0, .9, .5), (0.0, -584.5, 4.5, 3.0, .8, -.6)]
# lanterns someone hung for the way back: x, z, which way the arm points (deg), lit
LANTERNS = [(4.6, -346.0, 180, 1), (-4.8, -373.5, 20, 1), (5.2, -391.0, 150, 1), (-20.5, -392.5, 60, 1)]
# where day falls through the roof: x, z on the floor, how wide (deg), strength, from (dx, dz) at the roof
SHAFTS = [(6.5, -399.0, 17, 1., 3.0, 2.0)]
# glowing fungus: x, z, how many, spread, colour
TEAL, BLUE, LIME = (.16, .95, .78), (.25, .55, 1.), (.55, 1., .35)
FUNGUS = [(17.5, -397.8, 26, 1.7, TEAL), (4.3, -405.6, 18, 1.4, TEAL), (-9.6, -401.0, 24, 1.5, TEAL), (-18.2, -381.2, 16, 1.2, BLUE), (15.8, -382.6, 14, 1.1, TEAL),
          (-7.6, -362.0, 16, 1.3, TEAL), (8.2, -356.0, 12, 1.1, BLUE), (7.0, -409.0, 14, 1.2, TEAL)]


def arrays(p, fl, ns, scale=1.):
    rooms = np.array([[*c, *r, HALLS[i][0], HALLS[i][1]] for i, (c, r) in enumerate(p['rooms'])], float)
    caps = np.array([[*a, *b, r] for a, b, r in p['caps']], float)
    doors = np.array([[*d['p'], d['out'][0], d['out'][2]] for d in p['doors']], float)
    crack = float(p['fx'])
    R = []                                                    # the ways people walk
    way = lambda a, b, w: R.append([a[0], a[-1], b[0], b[-1], w])
    way((crack, -296.), (crack + 1.5, -340.), 3.); way((crack + 1.5, -340.), (0, -392.), 2.6)
    for a, b, q in p['tunnels']:
        for u, v in zip(q, q[1:]): way(u, v, 1.9)
    for a, b, r in p['caps']:
        if r < 5.4: way(a, b, 1.3)
    for i, d in enumerate(p['doors']):
        q = np.array(d['p']); o = np.array(d['out']); c = np.array(p['rooms'][d['room']][0]) if i else np.array([1., 0, -338.])
        way(q, q + o * 6, 2.0)
        s = [np.array([r[0] + (r[2] - r[0]) * t, 0, r[1] + (r[3] - r[1]) * t]) for r in R[:2 + sum(len(q[2]) - 1 for q in p['tunnels'])] for t in np.linspace(0, 1, 9)]
        e = q + o * 6; n = min(s, key=lambda v: math.hypot(v[0] - e[0], v[2] - e[2])); way(e, n, 1.5)
    routes = np.array(R)
    top = lambda x, z: roof(x, z, rooms, caps, crack)
    cols = np.array([[x, z, r, F.floor_at(fl, x, z), top(x, z) - .5] for x, z, r in COLS], float)
    pools = np.array([[x, z, a, b, F.floor_at(fl, x, z) - .12, d, t] for x, z, a, b, d, t in POOLS], float)
    rng = np.random.default_rng(12); hang, stand = [], []
    for i, r in enumerate(rooms):                             # great teeth under the roofs, in families
        for _ in range(int(r[3] * r[5] / 46)):
            a, q = rng.random() * 2 * math.pi, math.sqrt(rng.random()) * .95; cx, cz = r[0] + math.cos(a) * q * r[3], r[2] + math.sin(a) * q * r[5]
            for _ in range(rng.integers(2, 6)):
                x, z = cx + rng.normal() * 1.9, cz + rng.normal() * 1.9; t = top(x, z)
                if t < 7 or near(doors, x, z) < 6: continue
                ln = min((t - 6.) * rng.uniform(.15, .55), 13.) * rng.uniform(.5, 1.); hang.append([x, t + .8, z, ln + 1, max(ln * rng.uniform(.075, .13), .38)])
                if rng.random() < .55 and F.path_near(x, z, routes) > 1.2 and near(doors, x, z) > 7 and dry(pools, x, z) > 1.25:
                    h = min(ln * rng.uniform(.25, .6), 4.5); stand.append([x, F.floor_at(fl, x, z) - .3, z, h + .5, max(h * rng.uniform(.17, .3), .35)])
    return [fl, rooms, caps, doors, cols, np.array(hang), np.array(stand), pools, routes, -.05, ns, crack]


def near(doors, x, z): return min(math.hypot(x - d[0], z - d[2]) for d in doors)


def dry(pools, x, z):
    """How far out a point is from the nearest pool (1 = its rim)."""
    r = 9.
    for q in pools:
        c, s = math.cos(q[6]), math.sin(q[6]); a, e = (x - q[0]) * c + (z - q[1]) * s, -(x - q[0]) * s + (z - q[1]) * c; r = min(r, math.hypot(a / q[2], e / q[3]))
    return r


def roof(x, z, rooms, caps, crack):
    y = 4.
    while y < 95 and F.hollow(x, y, z, rooms, caps, crack) < 0: y += .5
    return y
