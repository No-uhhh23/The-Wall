"""Sculpts the Unfallen: the frozen wave of light over the Hushback Mountains.

    python3 tools/unfallen/wave.py            -> /tmp/unfallen/*.glb, then pack.gd (see README.md there)

Local frame: x east, y world height, z south (the way the wave was going).
The node stands at Unfallen.AT with y = 0. Written with numpy only; bpy is used
for its ray tree (how much wave the light has to cross).

Vertex colour: r = how thin the wave is here (1 = light comes straight through),
g = foam, b = sheltered (1 = open to the sky), a = 1.
UV: x metres along the crest / 100, y metres along the flow / 100.
"""
import json, os, struct, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = "/tmp/unfallen"      # pack.gd turns these into models/beyond/unfallen/*.res
RNG = np.random.default_rng(300)

# --- noise -----------------------------------------------------------------


def _lattice(seed, n=256):
    return np.random.default_rng(seed).random((n, n)).astype(np.float32) * 2 - 1


def noise2(x, y, seed):
    """Smooth lattice noise, -1..1."""
    g = _lattice(seed)
    n = g.shape[0]
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    fx = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    fy = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a = g[yi % n, xi % n]; b = g[yi % n, (xi + 1) % n]
    c = g[(yi + 1) % n, xi % n]; d = g[(yi + 1) % n, (xi + 1) % n]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(x, y, seed, octaves=4, gain=0.5):
    v = 0.0; a = 1.0; s = 0.0
    for o in range(octaves):
        v = v + a * noise2(x * 2 ** o + 17.3 * o, y * 2 ** o - 9.1 * o, seed + o)
        s += a; a *= gain
    return v / s


def smooth(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- the wave's outline --------------------------------------------------------

# (z, y) from the back toe, over the crest, round the lip and down the face.
# Both lists have the same knots, so one eases into the other along the crest.
CURL = np.array([
    [-640, -60], [-540, 40], [-440, 150], [-340, 300], [-245, 490], [-160, 690], [-80, 855], [0, 960],
    [80, 1000], [160, 975], [225, 900], [262, 800], [270, 705],                       # the lip, falling
    [252, 700], [226, 778], [178, 845], [112, 868], [40, 830], [-24, 745], [-68, 625],  # under it
    [-88, 480], [-84, 340], [-56, 210], [-4, 105], [70, 40], [170, -60]], float)
SWELL = np.array([
    [-700, -60], [-590, 30], [-480, 130], [-370, 265], [-270, 430], [-180, 600], [-105, 760], [-50, 880],
    [-15, 950], [8, 985], [22, 1000], [34, 996], [42, 975],
    [44, 955], [40, 925], [30, 880], [16, 825], [2, 755], [-10, 670], [-18, 570],
    [-18, 455], [-8, 340], [16, 225], [58, 120], [110, 40], [190, -60]], float)
TIP = 12          # knot of the lip's edge


def spline(knots, t):
    """Catmull-Rom through knots at parameter t (0..len-1)."""
    n = len(knots)
    i = np.clip(np.floor(t).astype(int), 0, n - 2)
    f = (t - i)[..., None]
    p0 = knots[np.clip(i - 1, 0, n - 1)]; p1 = knots[i]
    p2 = knots[i + 1]; p3 = knots[np.clip(i + 2, 0, n - 1)]
    return 0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3)


TALL = 1.28       # the outlines above are drawn 1000 m tall


def height(x):
    """How tall the wave stands along the crest (1 = full). It peaks over the
    road and falls off steeply east of it; westward it runs down in one long
    open shoulder, so that from the south too it is a wave and no hill."""
    k = np.array([[-2120, .0], [-1960, .02], [-1760, .11], [-1560, .24], [-1280, .39], [-960, .54], [-640, .69], [-340, .84], [-120, .95], [40, 1.0], [170, .99],
                  [270, .93], [350, .72], [430, .40], [520, .16], [640, .06], [900, .02]])
    h = sum(np.interp(x + o, k[:, 0], k[:, 1]) for o in np.linspace(-45, 45, 9)) / 9
    return h * (1 + 0.035 * noise2(x / 190, x * 0, 5) + 0.012 * noise2(x / 60, x * 0, 6))


def breaking(x):
    """0 = still a swell, 1 = thrown right over."""
    b = smooth(-1500, -260, x) ** 1.3 * (1 - smooth(440, 640, x))
    return np.clip(b * 1.04 + 0.10 * noise2(x / 210, x * 0, 8) * b, 0, 1.12)


TWIST = 0.80      # radians: the top is thrown south-east, not straight ahead

LEAN = 330.0      # metres the crest has run out east of its own foot (by height alone, so it never cuts itself)


def lean(y):
    return LEAN * smooth(330, 1380, y) ** 1.5


def droop(x, y):
    return np.minimum(0.0030 * np.maximum(x - 470, 0) ** 2, 260) * smooth(350, 750, y)


def crest_line(x):
    """The crest runs slantwise over the land: the shoulder trails far behind."""
    return 95 * np.exp(-((x - 60) / 520) ** 2) - 55 - 300 * smooth(-250, -1500, x) + 30 * noise2(x / 290, x * 0, 11) + 8 * noise2(x / 80, x * 0, 12)


def tongue(x):
    """How far the lip has reached down, metres: a few broad tongues of water,
    their edges a little torn, with thin sheets hanging between them."""
    a = smooth(-0.15, 0.55, noise2(x / 118, x * 0, 20))
    b = smooth(0.0, 0.6, noise2(x / 47, x * 0, 21))
    c = noise2(x / 15, x * 0, 23)
    return 150 * a * (0.7 + 0.5 * noise2(x / 260, x * 0, 24)) + 42 * b * (0.4 + 0.6 * a) + 7 * c - 45


CREST = (-30.0, 26.0, 44.0)   # x, level radius, radius where the wave is itself again


def hollow(w):
    """A shallow bowl in the very top, level enough to stand on (Unfallen's highest house)."""
    outer = w["T"] < TIP - 1.5
    col = int(np.argmin(np.abs(w["X"][0] - CREST[0])))        # the bottom row is not turned
    k = int(np.argmax(np.where(outer[:, col], w["Y"][:, col], -1e9)))
    cx, cz = float(w["X"][k, col]), float(w["Z"][k, col]) - 6.0
    r = np.hypot(w["X"] - cx, w["Z"] - cz)
    m = outer & (w["Y"] > 700)
    y0 = float(np.median(w["Y"][m & (r < 16)])) - 2.0
    ease = 1 - smooth(CREST[1], CREST[2], r)
    bowl = y0 + 2.6 * smooth(12, CREST[1], r) ** 2 + 0.25 * fbm(w["X"] / 9, w["Z"] / 9, 91, 3)
    w["Y"] = np.where(m, w["Y"] * (1 - ease) + bowl * ease, w["Y"])
    P = np.stack([w["X"], w["Y"], w["Z"]], -1)
    n = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
    n *= np.sign((n * w["N"]).sum(-1, keepdims=True))
    w["N"] = np.where((m & (r < CREST[2] + 10))[..., None], n, w["N"])
    w["foam"] = np.where(m, np.maximum(w["foam"] * (1 - 0.6 * ease), 0.35 * ease * (r > 18)), w["foam"])
    return [cx, y0, cz]


# --- the road's way through ----------------------------------------------------
# An arch along the road (x = 0). inside.py lines it; here it is cut out of the
# wave's skin, and a rolled lip of water is laid round each mouth.
ARCH = (13.0, 17.0)         # half width, height over the road
ROAD = ((-900.0, 40.0), (-510.0, 40.0), (-242.0, 100.0), (-138.0, 100.0), (-90.0, 98.0), (30.0, 90.0), (400.0, 90.0))   # z, height: BeyondPlaces.WAVE_*


def road_y(z):
    k = np.array(ROAD)
    return sum(np.interp(z + o, k[:, 0], k[:, 1]) for o in (-8, -4, 0, 4, 8)) / 5


def in_arch(v, grow=1.0):
    return (v[:, 0] / (ARCH[0] * grow)) ** 2 + ((v[:, 1] - road_y(v[:, 2]) + 1.0) / (ARCH[1] * grow)) ** 2 - 1


def cut_mouths(v, n, f, col, uv):
    """Finer triangles round the two mouths, then those inside the arch go."""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    tree = BVHTree.FromPolygons([tuple(a) for a in v], [tuple(a) for a in f])
    A5 = np.concatenate([v, n, col, uv], 1)
    c = v[f].mean(1)
    near = in_arch(c, 2.0) < 0
    keep, sub = f[~near], f[near]
    for _ in range(3):
        a, b, d = A5[sub[:, 0]], A5[sub[:, 1]], A5[sub[:, 2]]
        k = len(A5); m = len(sub); i = np.arange(m)
        A5 = np.concatenate([A5, (a + b) / 2, (b + d) / 2, (d + a) / 2])
        ab, bd, da = k + i, k + m + i, k + 2 * m + i
        sub = np.concatenate([np.stack(q, 1) for q in ([sub[:, 0], ab, da], [sub[:, 1], bd, ab], [sub[:, 2], da, bd], [ab, bd, da])])
    sub = sub[in_arch(A5[sub][:, :, :3].mean(1)) > 0]
    f = np.concatenate([keep, sub])
    used, inv = np.unique(f, return_inverse=True)
    A5 = A5[used]; f = inv.reshape(-1, 3)
    rims = []
    for start, way in ((330.0, -1.0), (-800.0, 1.0)):
        ang = np.radians(np.linspace(-14, 194, 90)); path = []
        z = start
        for _ in range(3):
            q = []
            for a in ang:
                y0 = 95.0 if not len(path) else float(road_y(np.array([path[len(q)][2]]))[0])
                h = tree.ray_cast(Vector((np.cos(a) * ARCH[0], y0 - 1 + np.sin(a) * ARCH[1], start)), Vector((0, 0, way)), 900)
                q.append(list(h[0]) if h[0] else (q[-1] if q else [0, 95, 0]))
            path = q
        path = np.array(path)
        for i in (2,):
            g = np.pad(path[:, i], 3, mode="edge"); path[:, i] = np.convolve(g, np.ones(7) / 7, "valid")
        s = np.arange(len(ang)) / 5.0
        rad = 1.9 + 0.55 * noise2(s * 1.3, s * 0, 77) + 0.35 * noise2(s * 3.7, s * 0, 78)
        tv, tn, tf = tube(path, rad, 9)
        rims.append((tv, tn, tf, path))
    return A5[:, :3], A5[:, 3:6], f, A5[:, 6:10], A5[:, 10:12], rims


def arclen_table(knots, m=1200):
    t = np.linspace(0, len(knots) - 1, m)
    p = spline(knots, t)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    return t, d


def build(step_x=6.0, step_v=6.0, x0=-2120.0, x1=900.0, detail=True):
    nx = int((x1 - x0) / step_x) + 1
    xs = np.linspace(x0, x1, nx)
    t, d = arclen_table(CURL)
    # More rows round the lip, where it bends hardest.
    dens = 1.0 + 1.6 * np.exp(-((t - TIP - 0.5) / 1.6) ** 2) + 0.35 * (t > TIP)
    c = np.concatenate([[0], np.cumsum(np.diff(d) * 0.5 * (dens[1:] + dens[:-1]))])
    nv = int(c[-1] / step_v) + 1
    tv = np.interp(np.linspace(0, c[-1], nv), c, t)
    flow = np.interp(tv, t, d)

    X = np.repeat(xs[None, :], nv, 0)
    T = np.repeat(tv[:, None], nx, 1)
    V = np.repeat(flow[:, None], nx, 1)
    B = breaking(X); Hh = height(X)
    # The flow swings sideways a little on its way up, so no streak is ruled.
    Xw = X + 34 * fbm(X / 420, V / 520, 31, 3) + 9 * fbm(X / 110, V / 190, 32, 2)
    P = spline(CURL, T) * B[..., None] + spline(SWELL, T) * (1 - B[..., None])
    z = P[..., 0] * (0.45 + 0.55 * Hh); y = P[..., 1]
    y = np.where(y > 0, y * Hh * TALL, y)
    z = np.where(z > 0, z * (1 + 0.22 * B), z)
    z = z + crest_line(Xw) * smooth(-60, 700, y)
    # The lip, torn into tongues that hang and swing under.
    near = np.exp(-((T - TIP - 0.5) / 1.7) ** 2)
    ton = tongue(Xw) * B
    y = y - near * ton * 0.95
    z = z + near * (ton * 0.12 - 10 * B)
    # Turned as it was thrown: the higher, the more toward the south-east.
    turn = TWIST * smooth(330, 900, y / np.maximum(Hh, 0.45)) * smooth(0.25, 0.8, B)
    rel_z = z - crest_line(Xw) * smooth(-60, 700, y) + 60
    X = X + rel_z * np.sin(turn) + lean(y); z = z - rel_z * (1 - np.cos(turn))
    y = y - droop(X, y)                # and the far end hangs
    y = y - 45 * smooth(760, 850, X)   # east of the hills it is over: no thin end of it lies on the low meadow before the fen
    # A tongue is thinnest at its edge and between tongues.
    # normals of the smooth form
    def normals(X, y, z):
        Pp = np.stack([X, y, z], -1)
        du = np.gradient(Pp, axis=1); dv = np.gradient(Pp, axis=0)
        n = np.cross(du, dv)
        return n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9)
    N = normals(X, y, z)
    if N[nv // 6, nx // 2, 1] < 0:
        N = -N
    front = smooth(TIP - 0.2, TIP + 1.5, T)
    back = 1 - front
    # Sheets and ropes of water drawn up the face and over the back: long ridges
    # along the flow, at several widths, that part and join.
    if detail:
        warp = 0.55 * fbm(X / 140, V / 300, 41, 3)
        def ropes(w, l, seed, sharp):
            n = noise2(Xw / w + warp * 60 / w, V / l, seed) * 0.7 + 0.3 * noise2(Xw / w * 2.1 + warp * 40 / w, V / l * 1.7, seed + 1)
            return (1 - np.abs(n)) ** sharp
        amp = smooth(0, 90, y) * (0.35 + 0.65 * smooth(60, 500, y))
        rel = 15 * (ropes(74, 700, 51, 2.0) - 0.45) + 7.5 * (ropes(29, 420, 53, 2.2) - 0.45) + 3.4 * (ropes(12.5, 240, 55, 2.0) - 0.45)
        # Slow heave across the flow: the back is not a slide.
        rel = rel + 13 * fbm(X / 210, V / 170, 61, 3) + 4.5 * fbm(X / 60, V / 38, 62, 3) * back
        thin_edge = 1 - 0.72 * near * B
        rel = rel * amp * thin_edge
        # Under the lip the water is pulled smooth and glassy.
        rel *= 1 - 0.45 * front
        X = X + N[..., 0] * rel; y = y + N[..., 1] * rel; z = z + N[..., 2] * rel
        N2 = normals(X, y, z)
        N = N2 * np.sign((N2 * N).sum(-1, keepdims=True))
    # Foam: along the lip, streaming back over the crest, and up from the foot.
    fr = fbm(Xw / 26, V / 95, 71, 4) * 0.5 + 0.5
    fs = (1 - np.abs(noise2(Xw / 9, V / 160, 75))) ** 3
    lipd = np.abs(T - TIP - 0.3)
    foam = np.clip(1.25 * np.exp(-(lipd / 1.5) ** 2) * B + smooth(6.2, 9.5, T) * back * 0.65 * (0.4 + 0.6 * B), 0, 1)
    foam = np.clip(foam * (0.55 + 0.9 * fr) + 0.35 * fs * smooth(5, 9, T) * back, 0, 1)
    return dict(X=X, Y=y, Z=z, N=N, V=V, Xw=Xw, foam=foam, front=front, T=T, B=B, H=Hh)


def grid_faces(nv, nx):
    i = np.arange((nv - 1) * nx).reshape(nv - 1, nx)[:, :-1].ravel()
    a, b, c, d = i, i + 1, i + nx, i + nx + 1
    return np.stack([a, c, b, b, c, d], 1).reshape(-1, 3)


# --- ligaments and drops off the lip ---------------------------------------------


def tube(path, radii, sides=7):
    path = np.asarray(path, float); radii = np.asarray(radii, float)
    tan = np.gradient(path, axis=0); tan /= np.linalg.norm(tan, axis=1, keepdims=True) + 1e-9
    ref = np.array([1.0, 0, 0])
    u = np.cross(tan, ref); u /= np.linalg.norm(u, axis=1, keepdims=True) + 1e-9
    w = np.cross(tan, u)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    dirs = u[:, None] * np.cos(a)[None, :, None] + w[:, None] * np.sin(a)[None, :, None]
    p = path[:, None] + dirs * radii[:, None, None]
    n = len(path)
    f = []
    for k in range(n - 1):
        for s in range(sides):
            a0 = k * sides + s; a1 = k * sides + (s + 1) % sides
            f += [[a0, a1, a0 + sides], [a1, a1 + sides, a0 + sides]]
    return p.reshape(-1, 3), dirs.reshape(-1, 3), np.array(f)


def crown(w, clear):
    """Strands the lip threw ahead of itself, thinning into beads and drops."""
    nv, nx = w["X"].shape
    tipk = int(np.argmin(np.abs(w["T"][:, 0] - TIP - 0.25)))
    vs, ns, fs, cs, uvs = [], [], [], [], []
    drops = []
    count = 0
    ix = np.where(w["B"][tipk] > 0.45)[0]
    for _ in range(26):
        i = int(RNG.choice(ix))
        b = float(w["B"][tipk, i])
        p = np.array([w["X"][tipk, i], w["Y"][tipk, i] + 3, w["Z"][tipk, i]])
        big = RNG.random() ** 2.0
        L = (16 + 62 * big) * (0.4 + 0.6 * b)
        r0 = 3.0 + 15.0 * big
        n = int(7 + L / 9)
        s = np.linspace(0, 1, n)
        side = RNG.normal(0, 0.10); fwd = RNG.uniform(0.0, 0.22)
        bend = RNG.normal(0, 0.05)
        path = p + np.stack([L * (side * s + bend * np.sin(s * 3.0)),
                             -L * (0.72 * s + 0.24 * s * s),
                             L * (fwd * s - 0.22 * s * s)], 1)
        path[0, 1] += 6
        # Beading, as a thread of water does before it parts.
        # and gathers in a round drop at its end.
        rad = r0 * (0.26 + 0.74 * (1 - s) ** 1.8 + 0.42 * np.exp(-((s - 0.88) / 0.085) ** 2)) * (1 + 0.16 * np.sin(s * L / (r0 * 1.7) + RNG.random() * 6))
        rad[-2] *= 0.6
        rad[-1] = 0.03
        v, nn, f = tube(path, rad, 6)
        vs.append(v); ns.append(nn); fs.append(f + count); count += len(v)
        cs.append(np.tile([0.92, 0.75, 1, 1], (len(v), 1)))
        uvs.append(np.stack([v[:, 0] / 100, v[:, 1] / 100], 1))
        # Drops let go below it.
        q = path[-1].copy(); r = r0 * 0.5
        for k in range(RNG.integers(1, 5)):
            q = q + np.array([side * 10 + RNG.normal(0, 3), -RNG.uniform(6, 22), RNG.normal(1, 4)])
            drops.append([*q, max(0.5, r * RNG.uniform(0.5, 1.2))]); r *= 0.75
    # Spray thrown forward and hanging in front of the face.
    for _ in range(210):
        i = int(RNG.choice(ix))
        q = np.array([w["X"][tipk, i] + RNG.normal(0, 20), w["Y"][tipk, i] - RNG.exponential(110), w["Z"][tipk, i] + RNG.normal(10, 34)])
        if q[1] > 180:
            drops.append([*q, 0.7 + 15.0 * RNG.random() ** 5])
    # ...and streaming back off the crest.
    ck = int(np.argmin(np.abs(w["T"][:, 0] - 8.6)))
    for _ in range(260):
        i = int(RNG.choice(ix)); a = RNG.exponential(1.0)
        q = np.array([w["X"][ck, i] + RNG.normal(0, 14), w["Y"][ck, i] + 5 + 24 * a * RNG.random() + 8 * a, w["Z"][ck, i] - 45 * a])
        drops.append([*q, 0.5 + 2.6 * RNG.random() ** 3])
    ico = [icosphere(0), icosphere(1), icosphere(2)]
    for x, y, z, r in drops:
        if np.hypot(x - clear[0], z - clear[2]) < 50 + r and y < clear[1] + 26:
            continue           # nothing hangs in the way of the highest house
        st = 1 + 0.5 * RNG.random()
        ico_v, ico_f = ico[2 if r > 7.0 else 1 if r > 2.0 else 0]
        v = ico_v * [r, r * st, r] + [x, y, z]
        vs.append(v); ns.append(ico_v); fs.append(ico_f + count); count += len(v)
        cs.append(np.tile([0.95, 0.35, 1, 0], (len(v), 1)))
        uvs.append(np.stack([v[:, 0] / 100, v[:, 1] / 100], 1))
    return np.concatenate(vs), np.concatenate(ns), np.concatenate(fs), np.concatenate(cs), np.concatenate(uvs)


def spray(w, clear):
    """What the wind tears off it, for unfallen_spray.gdshader: three veils that
    stand up from the crest and lean back, and a torn fringe along the lip.
    UV.x runs along the crest in hundreds of metres, UV.y 0 at the root .. 1 at
    the end; COLOR = (0 veil / 1 fringe, which veil, 0, how thick)."""
    nv, nx = w["X"].shape
    P = np.stack([w["X"], w["Y"], w["Z"]], -1)
    out_v, out_f, out_c, out_uv = [], [], [], []
    count = 0

    def sheet(rows, kind, layer, strength):
        nonlocal count
        k = len(rows); g = np.stack(rows)
        out_v.append(g.reshape(-1, 3)); out_f.append(grid_faces(k, g.shape[1]) + count); count += k * g.shape[1]
        out_c.append(np.stack([np.full(k * g.shape[1], kind), np.full(k * g.shape[1], layer), np.zeros(k * g.shape[1]), np.tile(strength, k)], 1))
        u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(g[0], axis=0), axis=1))]) / 100
        out_uv.append(np.stack([np.tile(u, k), np.repeat(np.linspace(0, 1, k), g.shape[1])], 1))

    def even(line, width):
        n = len(line); a = np.arange(n)
        q = np.exp(-0.5 * ((a[:, None] - a[None]) / width) ** 2); q /= q.sum(1, keepdims=True)
        return q @ line

    ix = np.arange(0, nx, 2)
    b = smooth(0.12, 0.75, w["B"][0, ix])
    top = np.argmax(w["Y"], axis=0)[ix]
    ridge = even(P[top, ix], 3.0)
    free = smooth(70, 150, np.hypot(ridge[:, 0] - clear[0], ridge[:, 2] - clear[2]))   # none blows through the house
    for layer, (behind, tall, back) in enumerate([(6, 130, 90), (34, 185, 150), (70, 120, 190)]):
        size = tall * (0.45 + 0.55 * b) * (1 + 0.35 * noise2(ridge[:, 0] / 130, ridge[:, 0] * 0, 91 + layer))
        rows = [ridge + np.stack([-0.25 * back * s * b, -16 - behind * 0.12 + (size + 16) * s ** 0.8, -behind - back * s * s * (0.5 + 0.5 * b)], 1) for s in np.linspace(0, 1, 7)]
        sheet(rows, 0.0, layer / 2.0, b * (0.35 + 0.65 * free))
    # The fringe: from a little way up the lip's outside to below its edge.
    tip = int(np.argmin(np.abs(w["T"][:, 0] - TIP - 0.1)))
    up = int(np.argmin(np.abs(w["T"][:, 0] - TIP + 1.0)))
    edge = P[tip]; above = P[up]
    fall = edge - above; fall /= np.linalg.norm(fall, axis=1, keepdims=True) + 1e-9
    bb = smooth(0.35, 0.8, w["B"][0])
    rows = [P[r] + w["N"][r] * 2.5 for r in np.linspace(up, tip, 5).astype(int)]
    drop = 30 * (0.6 + 0.4 * bb)[:, None]
    rows += [rows[-1] + fall * drop * s + np.array([0, -1.0, 0.25]) * drop * s * s * 0.5 for s in (0.35, 0.7, 1.0)]
    sheet(rows, 1.0, 0.0, bb)
    v = np.concatenate(out_v)
    n = np.tile([0.0, 0.0, 1.0], (len(v), 1))
    return v, n, np.concatenate(out_f), np.concatenate(out_c), np.concatenate(out_uv)


def icosphere(sub):
    g = (1 + 5 ** 0.5) / 2
    v = [[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1]]
    f = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
         [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
    v = [np.array(p, float) / np.linalg.norm(p) for p in v]
    for _ in range(sub):
        mid = {}; nf = []
        def m(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                p = v[a] + v[b]; v.append(p / np.linalg.norm(p)); mid[k] = len(v) - 1
            return mid[k]
        for a, b, c in f:
            ab, bc, ca = m(a, b), m(b, c), m(c, a)
            nf += [[a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]]
        f = nf
    return np.array(v), np.array(f)


# --- baking and writing ----------------------------------------------------------


def thinness(verts, normals, faces):
    """Mean way out through the wave from just under each point -> 0 thick, 1 thin;
    and how open each point is to the sky."""
    import bpy  # noqa: brings mathutils
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    tree = BVHTree.FromPolygons([tuple(v) for v in verts], [tuple(f) for f in faces])
    rays = np.array([[0, 0.15, -1], [0.45, 0.35, -0.8], [-0.45, 0.35, -0.8], [0, 0.8, -0.6], [0, -0.35, -0.9]], float)
    rays /= np.linalg.norm(rays, axis=1, keepdims=True)
    thin = np.zeros(len(verts)); sky = np.zeros(len(verts))
    for i, (v, n) in enumerate(zip(verts, normals)):
        # Turn the fan so it looks into the wave.
        zz = -n; up = np.array([0, 1, 0]) if abs(n[1]) < 0.9 else np.array([0, 0, 1])
        xx = np.cross(up, zz); xx /= np.linalg.norm(xx); yy = np.cross(zz, xx)
        s = 0.0
        o = Vector(v - n * 0.8)
        for r in rays:
            d = xx * r[0] + yy * r[1] - zz * r[2]
            hit = tree.ray_cast(o, Vector(d), 700)
            s += np.exp(-(hit[3] if hit[3] is not None else 700) / 62.0)
        thin[i] = s / len(rays)
        o = Vector(v + n * 1.5)
        k = 0
        for d in ((0, 1, 0), (0, 0.6, 0.8), (0.6, 0.6, 0.5), (-0.6, 0.6, 0.5), (0, 0.6, -0.8)):
            if tree.ray_cast(o, Vector(d).normalized(), 900)[0] is None:
                k += 1
        sky[i] = k / 5
    return thin, sky


def write_glb(path, meshes):
    """meshes: [(name, verts, normals, faces, colours 0..1, uv)]"""
    blob = b""; views = []; acc = []; gm = []; nodes = []
    def add(data, target, comp, typ, count, lo=None, hi=None, norm=False):
        nonlocal blob
        while len(blob) % 4: blob += b"\0"
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": target})
        a = {"bufferView": len(views) - 1, "componentType": comp, "count": count, "type": typ}
        if lo is not None: a["min"] = lo; a["max"] = hi
        if norm: a["normalized"] = True
        acc.append(a); blob += data
        return len(acc) - 1
    for name, v, n, f, c, uv in meshes:
        v = v.astype("<f4"); n = n.astype("<f4")
        prim = {"attributes": {
            "POSITION": add(v.tobytes(), 34962, 5126, "VEC3", len(v), v.min(0).tolist(), v.max(0).tolist()),
            "NORMAL": add(n.tobytes(), 34962, 5126, "VEC3", len(v))}}
        if uv is not None:
            prim["attributes"]["TEXCOORD_0"] = add(uv.astype("<f4").tobytes(), 34962, 5126, "VEC2", len(v))
        if c is not None:
            prim["attributes"]["COLOR_0"] = add((np.clip(c, 0, 1) * 255 + 0.5).astype("u1").tobytes(), 34962, 5121, "VEC4", len(v), norm=True)
        prim["indices"] = add(f.astype("<u4").tobytes(), 34963, 5125, "SCALAR", f.size)
        gm.append({"name": name, "primitives": [prim]}); nodes.append({"name": name, "mesh": len(gm) - 1})
    while len(blob) % 4: blob += b"\0"
    js = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes,
                     "meshes": gm, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob)))
        fh.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def flat(w):
    v = np.stack([w["X"], w["Y"], w["Z"]], -1).reshape(-1, 3)
    return v, w["N"].reshape(-1, 3)


def main():
    os.makedirs(OUT, exist_ok=True)
    quick = "--quick" in sys.argv
    w = build(*((12, 12) if quick else (8.0, 8.0)))
    spot = hollow(w)
    v, n = flat(w)
    f = grid_faces(*w["X"].shape)
    # Faces wound so their normal agrees with the vertex normal.
    g = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (g * n[f[:, 0]]).sum(-1).mean() < 0:
        f = f[:, ::-1]
    coarse = build(16, 16)
    cv, cn = flat(coarse); cf = grid_faces(*coarse["X"].shape)
    thin, sky = thinness(cv, cn, cf)
    from scipy.interpolate import RegularGridInterpolator
    shp = coarse["X"].shape
    pu = np.linspace(0, 1, shp[0]); pv = np.linspace(0, 1, shp[1])
    a, b = np.meshgrid(np.linspace(0, 1, w["X"].shape[0]), np.linspace(0, 1, w["X"].shape[1]), indexing="ij")
    pts = np.stack([a.ravel(), b.ravel()], 1)
    up = lambda q: RegularGridInterpolator((pu, pv), q.reshape(shp))(pts)
    thin, sky = up(thin), up(sky)
    col = np.stack([thin, w["foam"].ravel(), sky, np.ones(len(v))], 1)
    uv = np.stack([w["Xw"].ravel() / 100, w["V"].ravel() / 100], 1)
    v, n, f, col, uv, rims = cut_mouths(v, n, f, col, uv)
    k = 0; rv, rn, rf = [], [], []
    for tv, tn, tf, _ in rims:
        rv.append(tv); rn.append(tn); rf.append(tf + k); k += len(tv)
    rv, rn, rf = np.concatenate(rv), np.concatenate(rn), np.concatenate(rf)
    write_glb(os.path.join(OUT, "mouths.glb"), [("Mouths", rv, rn, rf, np.tile([0.40, 0.16, 0.6, 1.0], (len(rv), 1)), rv[:, [0, 1]] / 100)])
    # What one can stand on or walk into: coarse all over, fine at the crest and the mouths.
    c = v[f].mean(1)
    fine = (np.hypot(c[:, 0] - spot[0], c[:, 2] - spot[2]) < 62) & (c[:, 1] > spot[1] - 60)
    fine |= (np.abs(c[:, 0]) < 44) & (c[:, 1] < 160)
    co = build(28, 28); hollow(co); hv, hn = flat(co); hf = grid_faces(*co["X"].shape); hc = hv[hf].mean(1)
    rough = ~((np.hypot(hc[:, 0] - spot[0], hc[:, 2] - spot[2]) < 48) & (hc[:, 1] > spot[1] - 60)) & ~((np.abs(hc[:, 0]) < 30) & (hc[:, 1] < 140)) & (hc[:, 1] > 0)
    hvv = np.concatenate([hv, v]); hff = np.concatenate([hf[rough], f[fine] + len(hv)])
    write_glb(os.path.join(OUT, "wave_hull.glb"), [("WaveHull", hvv, np.concatenate([hn, n]), hff, None, None)])
    print("wave hull", len(hff))
    np.savez(os.path.join(OUT, "wave.npz"), v=v, f=f, spot=spot, south=rims[0][3], north=rims[1][3])
    json.dump({"crest": spot, "south": float(rims[0][3][:, 2].mean()), "north": float(rims[1][3][:, 2].mean())}, open(os.path.join(OUT, "spots.json"), "w"))
    print(open(os.path.join(OUT, "spots.json")).read())
    write_glb(os.path.join(OUT, "wave.glb"), [("Wave", v, n, f, col, uv)])
    cr = crown(w, spot)
    write_glb(os.path.join(OUT, "crown.glb"), [("Crown", cr[0], cr[1], cr[2], cr[3], cr[4])])
    sp = spray(w, spot)
    write_glb(os.path.join(OUT, "spray.glb"), [("Spray", *sp)])
    print("spray", len(sp[2]), "tris")
    print("wave", len(v), "verts", len(f), "tris; crown", len(cr[2]), "tris; thin", thin.min(), thin.mean(), thin.max())
    print("top", v[:, 1].max(), "lip z", v[:, 2].max())


if __name__ == "__main__":
    main()
