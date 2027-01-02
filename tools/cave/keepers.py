"""The eight who keep the gates: free scans of real carved statues (models/cave/CREDITS.md), cut, dressed, worn and set into a niche.

  python3 tools/cave/keepers.py [kinds]       makes /tmp/keepers/<kind>.npz: body, and its picture (normal, hollows, depth) seen from the front
  python3 tools/cave/keepers.py look          a quick picture of all, /tmp/keepers/look.png

Metres, x right, y up from the feet, z out of the niche's back wall. 0 to 3 bear no sign: the lantern bearer, the crowned, the antlered, the helmed.
4 to 7 stand on a pedestal with the land's sign, which the gate's own picture cuts into it (gates.sign, SIGN_Y): a veiled one, a king, an antlered one, one with a lion.
"""
import os, sys
import numpy as np
from numba import njit, prange
from scipy import ndimage as nd
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../sculpt')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import statues as S

OUT = '/tmp/keepers'; HALF, LOW, HIGH = .60, -.15, 3.25; PW, PH = 640, 1792; BACK, FRONT = -.06, .60      # what a picture shows, and the depth it holds
SIGN_Y, STAND = .185, .46      # where the land's sign is cut, and how high the pedestal is that bears it
SCAN = dict(simeon='51f06415321d42f0817097c3d8bcd792', paul='2195c3c0b9a140628e938ddb146d00ca', florian='560a27e105a04925a2eb4d822feeb3d7',
            bridget='fb3bf3a0a75448aa9044123a12405f0f', louis='28e0d713def04474916b0f4114acc5ed', peter='9e6b4da152f64fa1b4b0613a57318751', leopold='1dfd25d79de543b487b52af2135691b9', mark='7ef3494277264f0399723eee0e89b7ab', antlers='b83d1360c99147d9b7f2c4afa66674c7')


def turned(P, yaw): c, s = np.cos(yaw), np.sin(yaw); return P @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]).T


def worn(P, I, times):
    """Smoothed without shrinking: what the scan trembles with goes, and the chisel's sharpest edges, as after a thousand years of hands and damp."""
    from scipy.sparse import coo_matrix
    e = np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); n = len(P)
    A = coo_matrix((np.ones(len(e), np.float32), (e[:, 0], e[:, 1])), (n, n)).tocsr(); A.data[:] = 1; w = np.maximum(np.asarray(A.sum(1)).ravel(), 1)[:, None]
    for k in range(times):
        for lam in (.5, -.52): P = P + lam * ((A @ P) / w - P)
    return P


def scan(name, foot, tall, yaw=0., wide=1., deep=1., front=.46, times=4, mid=None):
    """One scan, its plinth cut away below `foot` of its height, `tall` metres, as far into the wall as leaves `front` metres of it standing out."""
    P, I = S.weld(*S.read(S.fetch(SCAN[name]))); P = turned(P, yaw); lo, hi = P.min(0), P.max(0); cut = lo[1] + (hi[1] - lo[1]) * foot
    P, I = S.tidy(P, I[(P[I][:, :, 1] > cut).all(1)]); k = tall / (P[:, 1].max() - cut); P = worn(P, I, times)
    x = (np.percentile(P[:, 0], 1) + np.percentile(P[:, 0], 99)) / 2 if mid is None else lo[0] + (hi[0] - lo[0]) * mid
    P = (P - [x, cut, 0]) * k * [wide, 1, deep]; P[:, 2] += front - np.percentile(P[:, 2], 99.7); return P, I


# ------------------------------------------------------------------ what is made by hand: rounded shapes, so that their edges are worn too

def solid(f, lo, hi, h=.0045):
    from skimage.measure import marching_cubes
    ax = [np.arange(a - 3 * h, b + 3 * h, h) for a, b in zip(lo, hi)]; X, Y, Z = np.meshgrid(*ax, indexing='ij'); D = f(X, Y, Z).astype(np.float32)
    r = np.random.default_rng(5); D += .0035 * nd.gaussian_filter(r.normal(size=D.shape), 5) * 60 + .010 * np.maximum(nd.gaussian_filter(r.normal(size=D.shape), 3.5) * 40 - 1.1, 0)
    P, T, _, _ = marching_cubes(nd.gaussian_filter(D, .8), 0., spacing=(h,) * 3); P = P + [a[0] for a in ax]; N = S.normals(P, T); g = np.array(np.gradient(D)).reshape(3, -1).T
    q = np.ravel_multi_index(np.clip(np.round((P - [a[0] for a in ax]) / h).astype(int), 0, np.array(D.shape) - 1).T, D.shape)
    return P, (T if (np.einsum('ij,ij->i', N, g[q])).mean() > 0 else T[:, ::-1])


def near(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def box(x, y, z, a, b, c, r=.006): q = [np.abs(x) - a + r, np.abs(y) - b + r, np.abs(z) - c + r]; return np.sqrt(sum(np.maximum(v, 0) ** 2 for v in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r


def lantern(at, h=.40):
    """Six posts on a foot, a stone flame between them, a roof with its finial, and the ring one carries it by. `at`: where the hand holds the ring."""
    k = h / .40
    def f(X, Y, Z):
        x, y, z = (X - at[0]) / k, (Y - at[1]) / k, (Z - at[2]) / k; a = np.arctan2(x, z); q = np.hypot(x, z); b = (a + np.pi / 6) % (np.pi / 3) - np.pi / 6; six = q * np.cos(b); d = np.full(x.shape, 9., np.float32)
        for c, r0, r1, t in ((-.375, .098, .104, .014), (-.345, .090, .084, .016), (-.155, .088, .096, .014)): d = np.minimum(d, np.maximum(six - (r0 + (r1 - r0) * np.clip((y - c + t) / (2 * t), 0, 1)), np.abs(y - c) - t))
        u = np.clip((y + .142) / .085, 0, 1); d = np.minimum(d, np.maximum((six - (.104 - .078 * u ** .75)) * .8, np.abs(y + .100) - .044)); d = near(d, np.sqrt(x * x + (y + .046) ** 2 + z * z) - .021, .010)      # roof and finial
        px, pz = q * np.sin(b), six - .079; far = np.hypot(q * np.sin(np.abs(b) - np.pi / 6), q * np.cos(np.abs(b) - np.pi / 6) - .089); d = np.minimum(d, np.maximum(far - .0115, np.abs(y + .250) - .095))
        d = np.minimum(d, np.maximum(six - .060, np.abs(y + .250) - .095)); d = np.minimum(d, np.maximum(np.hypot(px, pz) - .006, np.abs(y + .250) - .095)); d = np.minimum(d, np.maximum(np.maximum(six - .080, np.abs(px) - .06), np.abs(y + .250) - .006))      # panes, their bars
        ring = np.hypot(np.hypot(x, y + .008) - .030, z) - .0075; return np.minimum(d, ring) * k
    return solid(f, np.array(at) - [.115 * k, .395 * k, .115 * k], np.array(at) + [.115 * k, .04 * k, .115 * k], .0035)


def antlered(body, span=.72, lean=-.30):
    """A stag's, cut above the bone they grew from, rooted in the crown of the head."""
    B = body[0]; B = B[B[:, 1] > B[:, 1].max() - .20]; x0, x1 = np.percentile(B[:, 0], [8, 92]); at = np.array([(x0 + x1) / 2, B[:, 1].max() - .085, np.percentile(B[:, 2], 55)])
    P, I = S.weld(*S.read(S.fetch(SCAN['antlers']))); P = turned(P, 1.5 * np.pi); lo, hi = P.min(0), P.max(0); P, I = S.tidy(P, I[(P[I][:, :, 1] > lo[1] + .13 * (hi[1] - lo[1])).all(1)]); P = worn(P, I, 6)
    k = span / np.ptp(P[:, 0]); root = P[P[:, 1] < P[:, 1].min() + .05 * np.ptp(P[:, 1])].mean(0); P = (P - root) * k; c, s = np.cos(lean), np.sin(lean); P = P @ np.array([[1, 0, 0], [0, c, -s], [0, s, c]]).T
    P = P * [1, 1, .8]; apart = np.abs(P[P[:, 1] < .03][:, 0]).mean(); P[:, 0] -= np.sign(P[:, 0]) * (apart - (x1 - x0) * .36); return S.join(body, (P + at, I))


def slab(seed):
    """What they stand on: a flat stone, left rough, trodden round."""
    return solid(lambda X, Y, Z: box(X, Y + .055, Z - .20, .50 - .03 * (seed % 3), .062, .315, .03) + .020 * np.sin(X * 9 + seed) * np.sin(Z * 13 + seed * 2), (-.56, -.14, -.12), (.56, .03, .55), .008)


def pedestal(seed):
    """A block hewn square once: a foot, a field for the sign, a brim. Its corners have long gone."""
    def f(X, Y, Z):
        w = .016 * np.sin(X * 7 + seed) * np.sin(Y * 9 + seed * 2) + .010 * np.sin(Z * 11 + Y * 5 + seed); z = Z - .18
        body_ = box(X, Y - .17, z, .440, .30, .290, .05); foot = box(X, Y + .045, z, .505, .075, .335, .04); brim = box(X, Y - STAND + .045, z, .490, .047, .325, .03); d = near(near(body_, foot, .05), brim, .04)
        for k, (a, b) in enumerate(((.5, .46), (-.5, .10), (.48, -.05))): d = np.maximum(d, (.11 + .03 * ((seed + k) % 3)) - np.sqrt((X - a * (1 if (seed + k) % 2 else -1)) ** 2 + (Y - b) ** 2 + (Z - .50) ** 2))      # corners knocked off
        return d + w
    return solid(f, (-.56, -.15, -.13), (.56, STAND + .03, .56), .007)


def raised(body): return body[0] + [0, STAND - .005, 0], body[1]


def make(kind):
    if kind == 0: body = S.join(scan('simeon', .0, 2.80, front=.42), lantern((-.268, 1.300, .385)), slab(0))
    if kind == 1: body = S.join(scan('leopold', .462, 2.80, deep=.9, front=.44), slab(1))
    if kind == 2: body = S.join(antlered(scan('paul', .034, 2.46, deep=.80, front=.47)), slab(2))
    if kind == 3: body = S.join(scan('florian', .05, 2.95, deep=.9, front=.45), slab(3))
    if kind == 4:
        P, I = scan('bridget', .073, 2.50, front=.42, wide=1.08); B = P[(np.abs(P[:, 0] - .06) < .2) & (np.abs(P[:, 1] - 1.68) < .25) & (P[:, 2] > .2)]; q = np.flatnonzero((P[:, 0] > .010) & (P[:, 0] < .112) & (P[:, 1] > 1.52) & (P[:, 1] < 1.84) & (P[:, 2] > .30)); near_ = cKDTree(B[:, :2]).query_ball_point(P[q, :2], .045)      # the book's cover is plain here
        P[q, 2] = np.minimum(P[q, 2], [np.percentile(B[n, 2], 30) + .001 for n in near_]); body = P, I
    if kind == 5: body = scan('louis', .10, 2.62, deep=.9, front=.45)
    if kind == 6: body = antlered(scan('peter', .035, 2.20, yaw=-.75, deep=.84, front=.47), span=.66)
    if kind == 7: body = scan('mark', .075, 2.42, deep=.9, front=.47)
    return body if kind < 4 else S.join(raised(body), pedestal(kind))


# ------------------------------------------------------------------ seen from the front

@njit(cache=True)
def drawn(P, I, V, w, h):
    """Nearest first: depth, the values V of the corners, which triangle. P already in pixels, z toward the eye."""
    Z = np.full((h, w), -1e9); O = np.zeros((h, w, V.shape[1])); K = np.full((h, w), -1)
    for t in range(len(I)):
        a, b, c = P[I[t, 0]], P[I[t, 1]], P[I[t, 2]]; area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9: continue
        for y in range(max(int(np.ceil(min(a[1], b[1], c[1]))), 0), min(int(max(a[1], b[1], c[1])), h - 1) + 1):
            for x in range(max(int(np.ceil(min(a[0], b[0], c[0]))), 0), min(int(max(a[0], b[0], c[0])), w - 1) + 1):
                u = ((b[0] - x) * (c[1] - y) - (b[1] - y) * (c[0] - x)) / area; v = ((c[0] - x) * (a[1] - y) - (c[1] - y) * (a[0] - x)) / area; q = 1 - u - v
                if u < -1e-6 or v < -1e-6 or q < -1e-6: continue
                z = u * a[2] + v * b[2] + q * c[2]
                if z > Z[y, x]: Z[y, x] = z; O[y, x] = u * V[I[t, 0]] + v * V[I[t, 1]] + q * V[I[t, 2]]; K[y, x] = t
    return Z, O, K


def seen(P, I):
    """Without what nobody can see who stands before the niche."""
    keep = np.zeros(len(I), bool); wall = np.array([[-3, -1, 0.], [3, -1, 0], [3, 5, 0], [-3, 5, 0]]); Q = np.concatenate([P, wall]); J = np.concatenate([I, np.array([[0, 1, 2], [0, 2, 3]]) + len(P)]); k = 420
    for yaw in (-1.25, -.8, -.4, 0, .4, .8, 1.25):
        for pitch in (-.5, 0, .35):
            A = turned(Q, yaw); c, s = np.cos(pitch), np.sin(pitch); A = A @ np.array([[1, 0, 0], [0, c, -s], [0, s, c]]).T
            K = drawn(np.stack([A[:, 0] * k + 450, 1500 - A[:, 1] * k, A[:, 2]], 1), J, np.zeros((len(Q), 1)), 900, 1900)[2]; K = np.unique(K); keep[K[(K >= 0) & (K < len(I))]] = True
    V = np.zeros(len(P), bool); V[I[keep]] = True; keep |= V[I].any(1); return I[keep]


def smooth_noise(shape, size, seed): a = nd.gaussian_filter(np.random.default_rng(seed).normal(size=shape).astype(np.float32), size); return a / a.std()


def build(kind):
    import fast_simplification
    P, I = make(kind); P = P.astype(float); I = I[(P[I][:, :, 2].max(1) > -.03) & (P[I][:, :, 1].max(1) > -.13) & (np.abs(P[I][:, :, 0]).min(1) < .66)]; P, I = S.tidy(P, I); N = S.normals(P, I)
    k = PW / (2 * HALF); Z, V, K = drawn(np.stack([(P[:, 0] + HALF) * k - .5, (HIGH - P[:, 1]) * k * (PH / (HIGH - LOW)) / k - .5, P[:, 2]], 1), I, N, PW, PH); there = K >= 0; Z = np.where(there, np.clip(Z, BACK, FRONT), 0.).astype(np.float32)
    n = np.where(there[..., None], V, [0, 0, 1.]).astype(np.float32); n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-9
    m = PW / (2 * HALF); pits = np.minimum(smooth_noise(Z.shape, .006 * m, kind) + 1.5, 0) * .0016 + np.minimum(smooth_noise(Z.shape, .016 * m, kind + 20) + 1.7, 0) * .004 + .00030 * smooth_noise(Z.shape, .0022 * m, kind + 40); gy, gx = np.gradient(pits * m)
    flat = np.clip(n[..., 2], 0, 1); n[..., 0] -= gx * flat; n[..., 1] += gy * flat; n /= np.linalg.norm(n, axis=2, keepdims=True)
    hollow = sum(w * np.clip((nd.gaussian_filter(Z, s * m) - Z) / (s * 1.1), -.5, 1) for s, w in ((.006, .30), (.016, .40), (.05, .45))); ao = np.clip(.62 - hollow * .9, 0, 1)
    img = np.stack([n[..., 0] * .5 + .5, n[..., 1] * .5 + .5, ao, (Z - BACK) / (FRONT - BACK)], 2)
    J = seen(P, I); P, J = S.tidy(P, J); Q, T = fast_simplification.simplify(P.astype(np.float32), J.astype(np.int32), target_count=TRIS, agg=3); T = T.astype(int); full = S.normals(P, J); n2 = full[cKDTree(P).query(Q, k=6)[1]].mean(1); n2 /= np.linalg.norm(n2, axis=1, keepdims=True) + 1e-9
    os.makedirs(OUT, exist_ok=True); np.savez(f'{OUT}/{kind}.npz', P=Q, N=n2, T=T, img=(np.clip(img, 0, 1) * 255 + .5).astype(np.uint8), sil=there); print(kind, len(I), '->', len(J), '->', len(T), 'reach', Q.min(0).round(2), Q.max(0).round(2), flush=True)


TRIS = 16000


KIND = lambda i, sx, side: (i * 3 + i // 4 + (sx > 0) * (i % 2)) % 4 + 4 * (sx == side)      # which of them stands at gate i, left (-1) or right (1); `side` has the sign. (The shader knows both: cave_rock)
TURNED = lambda i, sx: (i // 2 + (sx > 0)) % 2 == 1      # and whether it is the mirrored one


def body(i, sx, side, cut=None):
    """Points, normals, triangles. `cut`: only what is below that height is left, broken off, its stump rough."""
    q = np.load(f'{OUT}/{KIND(i, sx, side)}.npz'); P, N, T = q['P'].astype(float), q['N'].astype(float), q['T']
    if TURNED(i, sx): P, N, T = P * [-1, 1, 1], N * [-1, 1, 1], T[:, ::-1]
    if cut is not None:      # what stands over the break is gone, and the break is closed with rough stone
        import field as F
        brk = lambda x, z: cut + .25 * x + .05 * F.vn(x * 4, 1., z * 6, 305 + i) + .025 * F.vn(x * 14, 1., z * 14, 306 + i)
        top = np.array([brk(x, z) for x, _, z in P]); over = P[:, 1] > top; n = over[T].sum(1); rim = T[(n > 0) & (n < 3)]; T = T[n < 3]; E = []
        for t in rim:
            q = []
            for a, b in ((0, 1), (1, 2), (2, 0)):
                a, b = t[a], t[b]; da, db = P[a, 1] - top[a], P[b, 1] - top[b]
                if (da > 0) != (db > 0): w = da / (da - db); q.append(P[a] + (P[b] - P[a]) * w)
            if len(q) == 2: E.append([q[0][[0, 2]], q[1][[0, 2]]])
        E = np.array(E); u = np.unique(T[over[T]]); P[u, 1] = top[u]; h = .014; xs, zs = np.arange(-.62, .62, h), np.arange(-.03, .58, h); X, Z = np.meshgrid(xs, zs, indexing='ij'); inside = np.zeros(X.shape, int)
        for (x0, z0), (x1, z1) in E:      # from the front inward: every line of the outline one crosses changes in to out
            on = (xs + 1e-5 > min(x0, x1)) & (xs + 1e-5 < max(x0, x1))
            if on.any(): zc = z0 + (xs[on] + 1e-5 - x0) / (x1 - x0) * (z1 - z0); inside[on] += zs[None] < zc[:, None]
        ok = nd.binary_dilation(nd.binary_closing(np.pad(inside % 2 == 1, 3), iterations=2)[3:-3, 3:-3]); idx = np.full(X.shape, -1); idx[ok] = np.arange(ok.sum()) + len(P); c = np.stack([X[ok], [brk(x, z) - .003 for x, z in zip(X[ok], Z[ok])], Z[ok]], 1)
        quad = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1)[ok[:-1, :-1]]; quad = quad[(quad >= 0).all(1)]; cap = np.r_[quad[:, [0, 1, 2]], quad[:, [0, 2, 3]]]; n2 = S.normals(np.vstack([P, c]), cap)[len(P):]; n2 *= np.sign(n2[:, 1:2] + 1e-9); P, N, T = np.vstack([P, c]), np.vstack([N, n2]), np.vstack([T, cap])
    return P, N, T


def ground(i, sx, side, x, y, robbed=False):
    """How far the stone of the niche swells up to who stands in it, at x, y from the feet: they were never cut free, so there is no gap behind them."""
    q = np.load(f'{OUT}/{KIND(i, sx, side)}.npz'); z = q['img'][..., 3] / 255. * (FRONT - BACK) + BACK; z = np.where(q['sil'], z, 0.); m = PW / (2 * HALF)
    if TURNED(i, sx): z = z[:, ::-1]
    low = np.clip(z, 0, .24) * .75; low = np.minimum(nd.gaussian_filter(nd.grey_dilation(low, size=(25, 25)), .035 * m), np.where(nd.binary_erosion(q['sil'][:, ::-1] if TURNED(i, sx) else q['sil'], iterations=4), np.maximum(nd.grey_erosion(z, size=(31, 31)) - .03, 0), 9))
    if robbed: low[:int((HIGH - (.55 if robbed is True else robbed)) * PH / (HIGH - LOW))] *= .15
    return nd.map_coordinates(low, [(HIGH - y) * PH / (HIGH - LOW) - .5, (x + HALF) * m - .5], order=1, mode='nearest')


def pictures(out):
    from PIL import Image
    L = [np.load(f'{OUT}/{k}.npz')['img'] for k in range(8)]; Image.fromarray(np.vstack([np.hstack(L[:4]), np.hstack(L[4:])]), 'RGBA').save(out, quality=94, method=4, exact=True, use_sharp_yuv=True)


def look(out=OUT + '/look.png', w=300):
    """Lit by the picture's own normals (left) and by the thinned body (right)."""
    from PIL import Image
    rows = []
    for kind in range(8):
        if not os.path.exists(f'{OUT}/{kind}.npz'): continue
        q = np.load(f'{OUT}/{kind}.npz'); im = q['img'] / 255.; x, y = im[..., 0] * 2 - 1, im[..., 1] * 2 - 1; z = np.sqrt(np.clip(1 - x * x - y * y, 0, 1)); L = np.array([-.62, .25, .74]); a = (np.clip(x * L[0] + y * L[1] + z * L[2], 0, 1) * .85 + .1) * (.3 + .9 * im[..., 2]) * (.35 + .65 * q['sil'])
        P = turned(q['P'].astype(float), -.55); k = PH / 3.4; Z, V, K = drawn(np.stack([P[:, 0] * k + PW / 2, (HIGH - P[:, 1]) * k, P[:, 2]], 1), q['T'], turned(q['N'].astype(float), -.55), PW, PH); b = np.clip(V @ L, 0, 1) * .85 * (K >= 0) + .1
        rows.append(np.concatenate([a, b], 1))
    im = np.concatenate([np.concatenate(rows[:4], 1), np.concatenate((rows[4:] + [rows[0] * 0] * 4)[:4], 1)]) if len(rows) > 4 else np.concatenate(rows, 1)
    im = Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)); im.resize((im.width * w // PW, im.height * w // PW), Image.LANCZOS).save(out)


if __name__ == '__main__':
    import multiprocessing as mp
    a = sys.argv[1:]
    if a != ['look']:
        with mp.get_context('spawn').Pool(3) as p: p.map(build, [int(x) for x in a] or range(8), 1)
    look()
