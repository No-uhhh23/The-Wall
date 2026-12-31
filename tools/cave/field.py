"""The cave as solid rock: a signed distance field (air < 0) carved finely
enough to hold ledges, broken beds, flowstone curtains, columns, scree slopes
and pools, meshed with surface nets.

The plan (halls, tunnels, doorways, walkable floor) comes from the game itself
(export_plan.gd), so everything the game places in the cave still fits.
Same space as WallCavern: metres, y up, the Wall's face at z = -300.
"""
import json, math
import numpy as np
from numba import njit, prange

VOX = 0.5
F32 = np.float32


# ------------------------------------------------------------------ noise

@njit(fastmath=True, inline='always')
def _h(i, j, k, s):
    n = (i * 374761393 + j * 668265263 + k * 2147483647 + s * 1274126177) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    n = ((n ^ (n >> 16)) * 2246822519) & 0xffffffff
    return ((n ^ (n >> 13)) & 0xffffff) / 16777215.0


@njit(fastmath=True)
def vn(x, y, z, s):
    """Smooth value noise, about -1..1."""
    i = math.floor(x); j = math.floor(y); k = math.floor(z)
    u = x - i; v = y - j; w = z - k
    u = u * u * u * (u * (u * 6 - 15) + 10); v = v * v * v * (v * (v * 6 - 15) + 10); w = w * w * w * (w * (w * 6 - 15) + 10)
    i = int(i); j = int(j); k = int(k); r = 0.0
    for a in range(2):
        wa = u if a else 1 - u
        for b in range(2):
            wb = v if b else 1 - v
            for c in range(2):
                r += wa * wb * (w if c else 1 - w) * _h(i + a, j + b, k + c, s)
    return r * 2 - 1


@njit(fastmath=True)
def fbm(x, y, z, s, n):
    r = 0.0; a = 0.55
    for o in range(n):
        r += a * vn(x, y, z, s + o * 17); x = x * 2.03 + 5.1; y = y * 2.03 + 1.7; z = z * 2.03 + 9.2; a *= 0.5
    return r


@njit(fastmath=True)
def blocks(x, y, z, s):
    """Broken rock: which block a point is in (its height and tilt, -1..1) and how near a joint."""
    i0 = int(math.floor(x)); j0 = int(math.floor(y)); k0 = int(math.floor(z)); d1 = 9.0; d2 = 9.0; best = 0.0
    for i in range(i0 - 1, i0 + 2):
        for j in range(j0 - 1, j0 + 2):
            for k in range(k0 - 1, k0 + 2):
                dx = i + _h(i, j, k, s) - x; dy = j + _h(i, j, k, s + 1) - y; dz = k + _h(i, j, k, s + 2) - z
                d = dx * dx + dy * dy + dz * dz
                if d < d1:
                    d2 = d1; d1 = d
                    best = (_h(i, j, k, s + 3) * 2 - 1) + 1.1 * (dx * (_h(i, j, k, s + 4) - .5) + dy * (_h(i, j, k, s + 5) - .5) + dz * (_h(i, j, k, s + 6) - .5))
                elif d < d2: d2 = d
    return best, math.sqrt(d2) - math.sqrt(d1)


@njit(fastmath=True, inline='always')
def ss(a, b, x):
    t = (x - a) / (b - a)
    t = 0.0 if t < 0 else (1.0 if t > 1 else t)
    return t * t * (3 - 2 * t)


@njit(fastmath=True, inline='always')
def smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k * 0.25


@njit(fastmath=True, inline='always')
def smax(a, b, k):
    return -smin(-a, -b, k)


@njit(fastmath=True)
def seg2(px, pz, ax, az, bx, bz):
    dx = bx - ax; dz = bz - az; t = ((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz + 1e-9)
    t = min(max(t, 0.0), 1.0); return math.hypot(px - ax - dx * t, pz - az - dz * t)


# ------------------------------------------------------------------ the field
# rooms: cx cy cz rx ry rz top      caps: ax ay az bx by bz r
# doors: x y z ox oz                cols: x z r foot roof
# hang:  x top z length r0          pools: x z rx rz level depth turn
# routes: ax az bx bz half_width

@njit(fastmath=True)
def floor_at(fl, x, z):
    u = (x + 145.0) * 2; v = (z + 665.0) * 2
    u = min(max(u, 0.0), fl.shape[1] - 1.001); v = min(max(v, 0.0), fl.shape[0] - 1.001)
    i = int(u); j = int(v); u -= i; v -= j
    return (fl[j, i] * (1 - u) + fl[j, i + 1] * u) * (1 - v) + (fl[j + 1, i] * (1 - u) + fl[j + 1, i + 1] * u) * v


@njit(fastmath=True)
def lip(x, y, e):
    """How far out the cave's rock comes round the edge of the crack (z), e metres from it:
    it wells up over the edge of the Wall's face and sinks back into it, here near, there far."""
    reach = 4.2 + 3.4 * vn(x * .16, y * .11, 0.0, 61)
    out = 1.9 + 1.3 * vn(x * .23, y * .19, 3.0, 62) - 2.6 * (max(e, 0.0) / reach) ** 1.5 + 1.0 * ss(3.2, .8, e)      # (well clear of the jagged edge of the face's own mesh)
    return -299.75 + max(out, -1.6)


@njit(fastmath=True)
def hollow(x, y, z, rooms, caps, crack):
    """The bare shape of the air: halls, tunnels and the crack, melted together."""
    d = 60.0
    for r in rooms:
        ry = r[4] if y < r[1] else r[6] - r[1]
        a = (x - r[0]) / r[3]; b = (y - r[1]) / ry; c = (z - r[2]) / r[5]
        k0 = math.sqrt(a * a + b * b + c * c)
        a /= r[3]; b /= ry; c /= r[5]; k1 = math.sqrt(a * a + b * b + c * c) + 1e-9
        e = k0 * (k0 - 1) / k1 if k0 > .2 else -min(r[3], ry, r[5]) * (1 - k0)
        d = smin(d, e, 4.0)
    for c in caps:
        dx = c[3] - c[0]; dy = c[4] - c[1]; dz = c[5] - c[2]
        t = ((x - c[0]) * dx + (y - c[1]) * dy + (z - c[2]) * dz) / (dx * dx + dy * dy + dz * dz)
        t = min(max(t, 0.0), 1.0)
        a = x - c[0] - dx * t; b = y - c[1] - dy * t; e = z - c[2] - dz * t
        d = smin(d, math.sqrt(a * a + b * b + e * e) - c[6], 2.5)
    if z > -379.0:
        t = min(max((-300.0 - z) / 72.0, 0.0), 1.0); top = 95.0 + (26.0 - 95.0) * t ** .8
        yf = min(max(y, 0.0), top) * 95.0 / top
        yf = min(yf, 94.99)
        half = 11.0 * (1 - yf / 95.0) ** .75 * (1 + .12 * math.sin(yf * .31)) + 1.0 - 2.3 * ss(-307.0, -300.5, z)
        cx = crack + math.sin(yf * .045) * 3.2 + math.sin(yf * .13 + 1.7) * 1.1
        e = max(max(abs(x - cx) - half, y - top), -378.0 - z)
        d = smin(d, e, 3.0)
        if z > -308.0: d = smin(d, lip(x, y, max(abs(x - cx) - half, y - top)) - z, 2.4)
    return d


@njit(fastmath=True)
def path_near(x, z, routes):
    """How far off the walked way a point is (0 on it), in metres."""
    d = 1e9
    for r in routes: d = min(d, seg2(x, z, r[0], r[1], r[2], r[3]) - r[4])
    return max(d, 0.0)


@njit(fastmath=True)
def ground(x, z, b, fl, routes, pools, doors):
    """Height of the floor. b: the bare shape's distance here (-: how far from the walls)."""
    y = floor_at(fl, x, z); off = path_near(x, z, routes); dd = 1e9
    for q in doors: dd = min(dd, seg2(x, z, q[0], q[2], q[0] - q[3] * 16, q[2] - q[4] * 16))      # (the passage behind it too)
    calm = ss(4.5, 9.0, dd); inn = ss(-299.0, -306.0, z)
    # scree against the walls, never on the way or before a doorway
    t = ss(-6.0, 0.5, b) * calm * ss(0.3, 4.0, off) * inn
    y += t * (1.3 + 1.2 * vn(x * .17, 3.3, z * .17, 71)) + t * .5 * vn(x * .7, 0.0, z * .7, 72)
    y += (.11 * vn(x * .33, 0.0, z * .33, 73) + .05 * vn(x * 1.1, 0.0, z * 1.1, 74)) * calm * inn * (.35 + .65 * ss(0.0, 2.5, off))
    y -= 2.5 * ss(-299.0, -295.5, z)      # under the ground outside
    for q in pools:
        c = math.cos(q[6]); s = math.sin(q[6]); a = (x - q[0]) * c + (z - q[1]) * s; e = -(x - q[0]) * s + (z - q[1]) * c
        wob = 1 + .16 * vn(x * .35, 7.0, z * .35, 75) + .05 * vn(x * 1.2, 7.0, z * 1.2, 76)
        r = math.hypot(a / q[2], e / q[3]) * wob
        if r < 1.7:
            y = y + (q[4] - y) * ss(1.65, 1.1, r)
            m = min(q[2], q[3]); u = (r - 1.05) * m
            y += .30 * math.exp(-(u / .38) ** 2) - q[5] * ss(1.0, .45, r)
    return y


@njit(fastmath=True)
def carve(x, y, z, b, cream):
    """How far the rock stands out (+) or is eaten away (-) from the bare shape."""
    wx = x + 1.7 * vn(x * .13, y * .13, z * .13, 1); wy = y + 1.3 * vn(x * .11, y * .11, z * .11, 2); wz = z + 1.7 * vn(x * .13, y * .13, z * .13, 3)
    big = 1.5 * vn(x * .062, y * .07, z * .062, 4) + .9 * vn(x * .15, y * .17, z * .15, 5)
    m = ss(-.12, .16, fbm(x * .05, y * .022, z * .05, 6, 2) + cream)
    r = 0.0
    if m < 1:                         # broken beds: hard ones stand out as ledges
        t = (wy + .09 * x - .05 * z) / 2.7; i = math.floor(t); f = t - i; i = int(i)
        bed = _h(i, 0, 0, 8) + (_h(i + 1, 0, 0, 8) - _h(i, 0, 0, 8)) * ss(.72, .98, f)
        t = (wy * 1.02 + .09 * x - .05 * z) / .9 + 3.3; j = math.floor(t); f = t - j; j = int(j)
        thin = _h(j, 1, 0, 8) + (_h(j + 1, 1, 0, 8) - _h(j, 1, 0, 8)) * ss(.6, 1.0, f)
        q, e = blocks(wx / 3.4, wy / 1.7, wz / 3.4, 20)
        r = 1.9 * (bed - .45) + .32 * (thin - .5) + .5 * q - .32 * (1 - ss(0., .13, e))
    if m > 0:                         # flowstone: curtains and organ pipes
        ux = x + 1.1 * vn(x * .3, y * .05, z * .3, 40); uz = z + 1.1 * vn(x * .3, y * .05, z * .3, 41)
        a = 1 - abs(vn(ux * .42, y * .035, uz * .42, 42)) * 2.2; c = 1 - abs(vn(ux * 1.15, y * .06, uz * 1.15, 43)) * 2.2
        tier = y / 5.5 + 1.2 * vn(x * .12, 0.0, z * .12, 44); tier -= math.floor(tier)
        s = 1.35 * max(a, -.4) + .42 * max(c, -.5) + .7 * (1 - tier) ** 2 * ss(0., .2, tier) + .05 * math.sin(y * 7 + 5 * vn(x, y * .3, z, 45)) - .55
        r = r * (1 - m) + s * m
    if y > 9:                         # the roof hangs in lobes
        p = vn(x * .2, y * .04, z * .2, 46); r += ss(9., 16., y) * ss(-322.0, -345.0, z) * (2.6 * ss(.1, .8, p) + .8 * ss(.1, .8, vn(x * .55, y * .08, z * .55, 47)))
    return big + r, m


@njit(fastmath=True)
def cone(x, y, z, x0, ytop, z0, ln, r0, up):
    """A dripstone tooth, root flared, hanging (or standing when up)."""
    t = ((y - ytop) if up else (ytop - y)) / ln; q = math.hypot(x - x0, z - z0)
    fl = 1 + .13 * vn(x * 1.4 / max(r0, .4), y * .12, z * 1.4 / max(r0, .4), 50)
    if t > 1: return math.hypot(q, (t - 1) * ln)
    t2 = max(t, 0.0); r = r0 * ((1 - t2) ** .85 * (1 + .9 * math.exp(-t2 * 7)) + .05) * fl
    return (q - r) * .93


@njit(fastmath=True)
def field(x, y, z, fl, rooms, caps, doors, cols, hang, stand, pools, routes, cream, roots, crack, full):
    """Signed distance to the rock. full False: a quick answer far from any surface."""
    b = hollow(x, y, z, rooms, caps, crack)
    if not full and b > 7.0: return b - 4
    d = b
    if not full and b < -9.0 and y > 9.0 and b < -y * .0 - 9.0: d = b + 6
    else:
        c = cream
        for r in rooms:
            if r[7] != 0: c += r[7] * ss(1.6, .8, math.hypot((x - r[0]) / r[3], (z - r[2]) / r[5]))
        d = b + (1 - .55 * ss(-314.0, -301.0, z)) * (carve(x, y, z, b, c)[0] + .25)      # calmer at the mouth, to meet the Wall's face
    for q in roots:                   # where the fangs grow out of the rock
        if abs(x - q[0]) < 6 and abs(y - q[1]) < 6 and abs(z - q[2]) < 6: d = smax(d, q[3] * (1 + .5 * vn(x * .7, y * .5, z * .7, 66)) + .25 * vn(x * 1.9, y * 1.5, z * 1.9, 67) - math.sqrt((x - q[0]) ** 2 + ((y - q[1]) * .75) ** 2 + (z - q[2]) ** 2), 2.4)
    # doorways: a niche hewn into standing rock; the gate's own skin (gates.sheet) lies in it and sinks under this rock all round
    hall = 1e9; dk = 1.0
    for q in doors:
        rx = x - q[0]; ry = y - q[1]; rz = z - q[2]
        if abs(rx) > 20 or abs(rz) > 20: continue
        al = rx * q[3] + rz * q[4]; ac = abs(rx * q[4] - rz * q[3])
        e = (ac if ry < 3.7 else math.hypot(ac, ry - 3.7)) - 4.35 + .75 * vn(x * .33, y * .33, z * .33, 57) + .35 * vn(x * .9, y * .9, z * .9, 58)
        o = ss(0.2, 2.6, e); rough = carve(x, y, z, b, -.5)[0] if al > -3 and al < 3.5 and abs(e) < 5 else 0.0
        f = -1.1 + .75 * ss(-.1, .9, e) + 1.15 * o + .42 * rough * ss(.05, 1.6, e)
        solid = max(max(al - f, math.hypot(ac / 7.4, max(ry, 0.0) / (11.0 + 1.5 * vn(x * .2, y * .2, z * .2, 53))) * 7.4 - 7.4), -al - 9.0)      # rock all round it
        d = smax(d, -solid, 2.6)
        air = max(max(ac - 6.2 + .35 * max(ry - 5.0, 0.0), ry - 10.0), max(f - al, al - 6.5))
        d = smin(d, air, .8)
        hall = min(hall, max((ac if ry < 3.7 else math.hypot(ac, ry - 3.7)) - 3.35 - 3.2 * ss(-3.5, -9.0, al), max(-13.5 - al, al - .1)))
        dk = min(dk, max(.12, ss(5.0, 11.0, math.hypot(rx, rz))))
    for c in cols:
        q = math.hypot(x - c[0], z - c[1])
        if q > c[2] * 3 + 4: continue
        w = 1 + .16 * vn(x * .9, y * .07, z * .9, 51) * 2 + .08 * math.sin(y * .9 + c[0]) + .10 * vn(x * 2.2, y * .1, z * 2.2, 52)
        r = c[2] * (.72 + .75 * math.exp(-max(y - c[3], 0.0) / 1.6) + 1.5 * math.exp(-max(c[4] - y, 0.0) / 3.2)) * w
        d = smax(d, (r - q) * .9, 1.2)
    for h in hang: 
        if abs(x - h[0]) < 6 and abs(z - h[2]) < 6: d = smax(d, -cone(x, y, z, h[0], h[1], h[2], h[3], h[4], False), .9)
    for h in stand:
        if abs(x - h[0]) < 6 and abs(z - h[2]) < 6: d = smax(d, -cone(x, y, z, h[0], h[1], h[2], h[3], h[4], True), .7)
    g = ground(x, z, b, fl, routes, pools, doors) if y < 9.0 else -9.0
    if y < 9.0:         # nothing ever stands across the way
        s = 1e9
        for r in routes: s = min(s, seg2(x, z, r[0], r[1], r[2], r[3]) - r[4])
        if s < 3.0: d = smin(d, max(s - .2, y - g - 3.8 + .35 * max(s + 1.0, 0.0)), .9)
    d = min(d, hall)
    return smax(d, (g - y) * .95, dk)


# ------------------------------------------------------------------ meshing

@njit(parallel=True, fastmath=True)
def sample(o, n, vox, *A):
    f = np.empty((n[2], n[1], n[0]), F32); B = 8
    nk = (n[2] + B - 1) // B
    for kb in prange(nk):
        for jb in range((n[1] + B - 1) // B):
            for ib in range((n[0] + B - 1) // B):
                c = hollow(o[0] + (ib * B + B / 2) * vox, o[1] + (jb * B + B / 2) * vox, o[2] + (kb * B + B / 2) * vox, A[1], A[2], A[11])
                far = c > 9.5 + B * vox; near_door = False      # (a doorway's passage runs on through deep rock)
                for q in A[3]: near_door = near_door or (abs(o[0] + (ib + .5) * B * vox - q[0]) < 19 and abs(o[2] + (kb + .5) * B * vox - q[2]) < 19 and o[1] + jb * B * vox < q[1] + 12)
                far = far and not near_door
                for k in range(kb * B, min(kb * B + B, n[2])):
                    for j in range(jb * B, min(jb * B + B, n[1])):
                        for i in range(ib * B, min(ib * B + B, n[0])):
                            f[k, j, i] = 5.0 if far else field(o[0] + i * vox, o[1] + j * vox, o[2] + k * vox, *A, near_door)
    return f


@njit
def nets(f, o, vox):
    nz, ny, nx = f.shape; vid = np.full((nz - 1, ny - 1, nx - 1), -1, np.int32); cnt = 0
    for ps in range(2):
        if ps: V = np.empty((cnt, 3)); cnt = 0
        for k in range(nz - 1):
            for j in range(ny - 1):
                for i in range(nx - 1):
                    neg = 0
                    for c in range(8): neg += f[k + (c >> 2), j + ((c >> 1) & 1), i + (c & 1)] < 0
                    if neg == 0 or neg == 8: continue
                    if ps:
                        s0 = s1 = s2 = 0.0; m = 0
                        for c in range(8):
                            for ax in range(3):
                                if (c >> ax) & 1: continue
                                e = c | (1 << ax); a = f[k + (c >> 2), j + ((c >> 1) & 1), i + (c & 1)]; b = f[k + (e >> 2), j + ((e >> 1) & 1), i + (e & 1)]
                                if (a < 0) != (b < 0):
                                    t = a / (a - b); s0 += (c & 1) + (t if ax == 0 else 0); s1 += ((c >> 1) & 1) + (t if ax == 1 else 0); s2 += (c >> 2) + (t if ax == 2 else 0); m += 1
                        V[cnt] = (o[0] + (i + s0 / m) * vox, o[1] + (j + s1 / m) * vox, o[2] + (k + s2 / m) * vox); vid[k, j, i] = cnt
                    cnt += 1
    Q = []
    for k in range(1, nz - 1):
        for j in range(1, ny - 1):
            for i in range(1, nx - 1):
                a = f[k, j, i]
                for ax in range(3):
                    b = f[k + (ax == 2), j + (ax == 1), i + (ax == 0)]
                    if (a < 0) == (b < 0): continue
                    if ax == 0: q = (vid[k - 1, j - 1, i], vid[k - 1, j, i], vid[k, j, i], vid[k, j - 1, i])
                    elif ax == 1: q = (vid[k - 1, j, i - 1], vid[k, j, i - 1], vid[k, j, i], vid[k - 1, j, i])
                    else: q = (vid[k, j - 1, i - 1], vid[k, j - 1, i], vid[k, j, i], vid[k, j, i - 1])
                    Q.append(q if a < 0 else (q[3], q[2], q[1], q[0]))
    return V, Q


@njit(parallel=True, fastmath=True)
def gradient(P, h, *A):
    N = np.empty_like(P); D = np.empty(len(P))
    for i in prange(len(P)):
        x, y, z = P[i]
        D[i] = field(x, y, z, *A, True)
        N[i, 0] = field(x + h, y, z, *A, True) - field(x - h, y, z, *A, True)
        N[i, 1] = field(x, y + h, z, *A, True) - field(x, y - h, z, *A, True)
        N[i, 2] = field(x, y, z + h, *A, True) - field(x, y, z - h, *A, True)
    return N / (2 * h), D


@njit(parallel=True, fastmath=True)
def ask(P, *A):
    D = np.empty(len(P))
    for i in prange(len(P)): D[i] = field(P[i, 0], P[i, 1], P[i, 2], *A, True)
    return D


@njit(parallel=True, fastmath=True)
def drop(P, step, *A):
    """From each point straight down (step < 0) or up to the rock: the height where it starts."""
    Y = np.empty(len(P))
    for i in prange(len(P)):
        x, y, z = P[i]
        if field(x, y, z, *A, True) >= 0: Y[i] = np.nan; continue
        n = 0
        while field(x, y + step, z, *A, True) < 0 and n < 400: y += step; n += 1
        a = 0.0; b = step
        for _ in range(6):
            m = (a + b) / 2
            if field(x, y + m, z, *A, True) < 0: a = m
            else: b = m
        Y[i] = y + a
    return Y


@njit(parallel=True, fastmath=True)
def about(P, *A):
    """Per point: off the way (m), bare distance, flowstone share, door distance."""
    R = np.empty((len(P), 4))
    for i in prange(len(P)):
        x, y, z = P[i]; b = hollow(x, y, z, A[1], A[2], A[11]); c = A[9]
        for r in A[1]:
            if r[7] != 0: c += r[7] * ss(1.6, .8, math.hypot((x - r[0]) / r[3], (z - r[2]) / r[5]))
        dd = 1e9
        for q in A[3]: dd = min(dd, math.sqrt((x - q[0]) ** 2 + (y - q[1] - 3) ** 2 + (z - q[2]) ** 2))
        R[i] = (path_near(x, z, A[8]), b, carve(x, y, z, b, c)[1], dd)
    return R


def mesh(o, hi, A, vox=VOX):
    """Points, normals (into the air) and triangles of the rock in a box."""
    o = np.array(o, float); n = np.ceil((np.array(hi) - o) / vox).astype(int) + 1
    f = sample(o, tuple(int(v) for v in n), vox, *A); V, Q = nets(f, o, vox); del f
    Q = np.array(Q)
    N, D = gradient(V, .12, *A); g2 = (N * N).sum(1) + 1e-6
    V = V - np.clip(D / np.maximum(g2, .3), -.3, .3)[:, None] * N      # pull onto the true surface
    N, _ = gradient(V, .16, *A); N = -N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9)
    # split each quad along the diagonal that bends least
    a, b, c, d = (V[Q[:, i]] for i in range(4)); s = ((N[Q[:, 0]] * N[Q[:, 2]]).sum(1) >= (N[Q[:, 1]] * N[Q[:, 3]]).sum(1))[:, None]
    T = np.vstack([np.where(s, Q[:, [0, 1, 2]], Q[:, [0, 1, 3]]), np.where(s, Q[:, [0, 2, 3]], Q[:, [1, 2, 3]])])
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); w = (fn * N[T].sum(1)).sum(1) < 0
    if w.mean() > .5: T = T[:, ::-1]           # counter-clockwise seen from the air
    return V, N, T


def load(path):
    p = json.load(open(path + '/plan.json')); x0, z0, st, nx, nz = p['floor']
    return p, np.fromfile(path + '/floor.f32', F32).reshape(nz, nx).astype(float)
