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
LANTERNS = [(4.6, -346.0, 180, 1), (-4.8, -373.5, 20, 1), (5.2, -391.0, 150, 1), (-20.5, -392.5, 60, 1), (-51.5, -414.0, 200, 1), (-64.0, -423.5, 20, 1), (56.5, -430.0, 160, 1),
            (-34.5, -496.0, 0, 0), (-93.5, -500.5, 200, 1), (73.5, -510.5, 90, 0), (62.0, -531.0, 0, 0), (6.5, -588.0, 0, 0)]
# ... and along these tunnels, one every so many metres (hall, hall, metres)
LIT_WAYS = [(0, 1, 17.), (0, 2, 17.), (1, 4, 30.), (1, 3, 30.)]
# where day falls through the roof: x, z on the floor, how wide (deg), strength, from (dx, dz) at the roof
SHAFTS = [(6.5, -399.0, 17, .55, 3.0, 2.0), (56.0, -446.5, 16, .5, -2.5, 2.0), (79.0, -533.0, 15, .6, -3.0, 2.0), (-31.0, -497.0, 14, .35, 0.5, .5), (11.0, -595.0, 14, .5, 0., 3.)]
# great crystals in the deep halls: x, z, size, how many, colour
VIOLET, RED, ICE = (.60, .28, 1.), (1., .13, .07), (.30, .66, 1.)
CRYSTALS = [(-100., -517.5, 2.6, 13, VIOLET), (-104.5, -495., 1.9, 10, VIOLET), (-85., -507.5, 2.2, 11, VIOLET), (-93., -492., 1.4, 8, VIOLET),
            (55.5, -516.5, 2.6, 13, RED), (87.5, -520., 3.2, 15, RED), (53.5, -535., 2.0, 10, RED), (80., -540., 2.3, 11, RED), (61., -537.5, 1.6, 9, RED),
            (-3.5, -588.5, 2.2, 11, ICE), (25.5, -589., 2.4, 12, ICE), (20.5, -600.5, 1.7, 9, VIOLET), (-1., -581., 1.4, 8, ICE)]
# glowing fungus: x, z, how many, spread, colour
TEAL, BLUE, LIME = (.16, .95, .78), (.25, .55, 1.), (.55, 1., .35)
FUNGUS = [(17.5, -397.8, 26, 1.7, TEAL), (4.3, -405.6, 18, 1.4, TEAL), (-9.6, -401.0, 24, 1.5, TEAL), (-18.2, -381.2, 16, 1.2, BLUE), (15.8, -382.6, 14, 1.1, TEAL),
          (-7.6, -362.0, 16, 1.3, TEAL), (8.2, -356.0, 12, 1.1, BLUE), (7.0, -409.0, 14, 1.2, TEAL)]

# and more of it grown along the foot of the walls: hall -> how many patches, colour; tunnels: one patch every so many metres
PATCHES = {1: (7, LIME), 2: (8, BLUE), 3: (13, TEAL), 4: (2, BLUE), 5: (3, LIME), 6: (6, BLUE)}
WAY_PATCH = 12.
WAY_COLOURS = {(0, 1): TEAL, (0, 2): TEAL, (1, 3): LIME, (1, 4): BLUE, (2, 5): BLUE, (3, 6): TEAL, (5, 6): BLUE, (3, 2): TEAL}


def grown(p, A):
    """Lanterns and fungus along the tunnels and round the halls."""
    r = np.random.default_rng(77); L, G = [(*aside(x, z, .35, A[8], A[1]), a, on) for x, z, a, on in LANTERNS], list(FUNGUS); bare = lambda x, z: F.hollow(x, F.floor_at(A[0], x, z) + .8, z, A[1], A[2], A[11])

    def wall(x, z, dx, dz, gap):
        for _ in range(120):
            if bare(x, z) > -gap: break
            x += dx * .25; z += dz * .25
        return x, z
    for a, b, q in p['tunnels']:
        q = np.array(q); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q[:, [0, 2]], axis=0), axis=1))]; at = lambda t: (np.interp(t, s, q[:, 0]), np.interp(t, s, q[:, 2])); side = 1
        for step, t0, lamp in [(WAY_PATCH, 9., 0)] + [(m, 21., 1) for u, v, m in LIT_WAYS if (u, v) == (a, b)]:
            for t in np.arange(t0, s[-1] - 8, step):
                x, z = at(t); x2, z2 = at(t + 1); d = np.array([x2 - x, z2 - z]); d /= np.linalg.norm(d) + 1e-9; side = -side; n = np.array([-d[1], d[0]]) * side
                if lamp: L.append((x + n[0] * 2.3, z + n[1] * 2.3, math.degrees(math.atan2(-n[1], -n[0])), 1))
                else: w = wall(x, z, n[0], n[1], 1.5); G.append((w[0], w[1], int(r.integers(9, 20)), r.uniform(.9, 1.5), WAY_COLOURS[a, b]))
    for i, (n, c) in PATCHES.items():
        for a in np.arange(n) / n * 2 * math.pi + r.random() * 6:
            a += r.normal() * .15; x, z = wall(A[1][i][0], A[1][i][2], math.cos(a), math.sin(a), 1.9)
            if near(A[3], x, z) > 4.5 and dry(A[7], x, z) > 1.3: G.append((x, z, int(r.integers(14, 30)), r.uniform(1.1, 1.9), c))
    for a, b, rad in p['caps']:                     # the dead ends: a little, to tempt people in
        if rad < 5.4 and math.hypot(b[0] - a[0], b[2] - a[2]) > 9: x, z = wall((a[0] + b[0]) / 2, (a[2] + b[2]) / 2, .7, .7, 1.4); G.append((x, z, 9, .9, BLUE))
    return L, G


def arrays(p, fl):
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
        if d['spur']: way(q + o * 6, d['spur'][-1], 1.3); continue      # at the back of a dead end, which is a way already
        s = [np.array([r[0] + (r[2] - r[0]) * t, 0, r[1] + (r[3] - r[1]) * t]) for r in R[:2 + sum(len(q[2]) - 1 for q in p['tunnels'])] for t in np.linspace(0, 1, 9)]
        e = q + o * 6; n = min(s, key=lambda v: math.hypot(v[0] - e[0], v[2] - e[2])); way(e, n, 1.5)
        if i: way(e, c, 1.3)                                  # and straight across its hall: doorways are found along that line
    routes = np.array(R)
    top = lambda x, z: roof(x, z, rooms, caps, crack)
    shove = lambda x, z, r: aside(x, z, r, routes, rooms)
    cols = np.array([[x, z, r, F.floor_at(fl, x, z), top(x, z) - .5] for x, z, r in [(*shove(x, z, r * 1.6 + .6), r) for x, z, r in COLS]], float)
    pools = np.array([[x, z, a, b, F.floor_at(fl, x, z) - .12, d, t] for x, z, a, b, d, t in [(*shove(x, z, max(a, b) * 1.1), a, b, d, t) for x, z, a, b, d, t in POOLS]], float)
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
    return [fl, rooms, caps, doors, cols, np.array(hang), np.array(stand), pools, routes, -.05, np.array([[*(np.array(f['base']) - np.array(f['dir']) * f['r0'] * .5), f['r0'] * 1.05] for f in p['fangs']]), crack]


def aside(x, z, room, routes, halls):
    """The nearest spot to x, z that leaves the way free by `room` metres, inside the same hall."""
    h = min(halls, key=lambda q: math.hypot((x - q[0]) / q[3], (z - q[2]) / q[5]))
    for r in np.arange(0, 26, .5):
        for a in np.arange(0, 2 * math.pi, .4 if r else 9):
            u, v = x + math.cos(a) * r, z + math.sin(a) * r
            if F.path_near(u, v, routes) >= room and math.hypot((u - h[0]) / h[3], (v - h[2]) / h[5]) < .93: return u, v
    print('no free spot for', x, z); return x, z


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
