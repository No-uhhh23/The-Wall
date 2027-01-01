"""Giants made from museum scans of real statues: carved robes, faces and wings that no formula gives.
The scans are free ones (CC BY or CC0) out of the Objaverse collection; models/beyond/CREDITS.md names their makers.
Each comes from here: cut from its plinth, set two units tall like the other sculpts (x right, y up, f forward), changed, darkened in its hollows.

  bash tools/sculpt/bake_monuments.sh --wonders weeper        (fetches the scan once, into $SCANS or /tmp/scans)
  python tools/sculpt/statues.py weeper /tmp/w.png             a quick picture
"""
import gzip, json, os, struct, sys, urllib.request
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage as nd

HOME = "https://huggingface.co/datasets/allenai/objaverse/resolve/main/"
KEEP = os.environ.get("SCANS", "/tmp/scans")


def fetch(uid):
    os.makedirs(KEEP, exist_ok=True)
    f = os.path.join(KEEP, uid + ".glb")
    if not os.path.exists(f):
        paths = os.path.join(KEEP, "paths.json.gz")
        if not os.path.exists(paths): urllib.request.urlretrieve(HOME + "object-paths.json.gz", paths)
        urllib.request.urlretrieve(HOME + json.load(gzip.open(paths))[uid], f)
    return f


def read(f):
    """All triangles of a .glb, its nodes' transforms applied."""
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); data = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
        t = {5126: 'f4', 5125: 'u4', 5123: 'u2', 5121: 'u1'}[a['componentType']]; m = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(data, '<' + t, a['count'] * m, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, m)
    P, I, base = [], [], 0
    def walk(i, T):
        nonlocal base
        d = j['nodes'][i]; L = np.eye(4)
        if 'matrix' in d: L = np.array(d['matrix']).reshape(4, 4).T
        else:
            if 'scale' in d: L = np.diag(d['scale'] + [1.])
            if 'rotation' in d:
                x, y, z, w = d['rotation']; R = np.eye(4)
                R[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
                L = R @ L
            if 'translation' in d: Q = np.eye(4); Q[:3, 3] = d['translation']; L = Q @ L
        T = T @ L
        if 'mesh' in d:
            for p in j['meshes'][d['mesh']]['primitives']:
                if p.get('mode', 4) != 4: continue
                v = acc(p['attributes']['POSITION']).astype(float); q = acc(p['indices']).reshape(-1, 3).astype(int) if 'indices' in p else np.arange(len(v)).reshape(-1, 3)
                P.append(v @ T[:3, :3].T + T[:3, 3]); I.append(q + base); base += len(v)
        for c in d.get('children', []): walk(c, T)
    for r in j['scenes'][j.get('scene', 0)]['nodes']: walk(r, np.eye(4))
    return np.concatenate(P), np.concatenate(I)


def weld(P, I):
    """Points that a scan's texture seams doubled become one again."""
    k = np.round(P / (np.ptp(P, 0).max() * 2e-6)).astype(np.int64)
    _, first, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
    I = inv[I]; I = I[(I[:, 0] != I[:, 1]) & (I[:, 1] != I[:, 2]) & (I[:, 0] != I[:, 2])]
    return tidy(P[first], I)


def tidy(P, I):
    used = np.unique(I); m = np.zeros(len(P), int); m[used] = np.arange(len(used)); return P[used], m[I]


def normals(P, I):
    a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]; w = np.cross(b - a, c - a); N = np.zeros_like(P)
    for k in range(3): np.add.at(N, I[:, k], w)
    return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)


def hollows(P, I, N, n=300):
    """1 out in the open, toward 0 deep in a fold: how much of the space before each point is stone."""
    lo = P.min(0); h = np.ptp(P, 0).max() / n; size = np.ceil(np.ptp(P, 0) / h).astype(int) + 9
    G = np.zeros(size, bool)
    for a, b in ((0, 0), (1, 0), (0, 1), (.5, .5), (.5, 0), (0, .5), (.33, .33)):
        q = P[I[:, 0]] * (1 - a - b) + P[I[:, 1]] * a + P[I[:, 2]] * b; k = ((q - lo) / h).astype(int) + 4; G[k[:, 0], k[:, 1], k[:, 2]] = True
    G = nd.binary_dilation(G); G[:, 3] |= nd.binary_fill_holes(G[:, 4]); G = nd.binary_fill_holes(G); G = nd.binary_erosion(G)
    out = 0
    for s, far, part in ((1.4, 2.6, .5), (4., 7., .5)):
        F = nd.gaussian_filter(G.astype(np.float32), s); v = nd.map_coordinates(F, ((P + N * h * far - lo) / h + 4).T, order=1)
        out = out + part * np.clip(1.25 - v * 1.7, 0, 1)
    return out


def stand(uid, foot, turn=0., tall=1.93, up='y'):
    """The scan without its plinth (`foot`: the share of its height that is cut away), feet at 0, turned to face forward."""
    P, I = weld(*read(fetch(uid)))
    if up == 'z': P = P[:, [0, 2, 1]] * [1, 1, -1]
    lo, hi = P.min(0), P.max(0); cut = lo[1] + (hi[1] - lo[1]) * foot
    P, I = tidy(P, I[(P[I][:, :, 1] > cut).all(1)])
    c, s = np.cos(turn), np.sin(turn); mid = (np.percentile(P, 1, 0) + np.percentile(P, 99, 0)) / 2
    P = (P - [mid[0], cut, mid[2]]) @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]).T
    return P * (tall / P[:, 1].max()), I


def eyes(P, *pts):
    """Where points given on the scan have gone to (nearest corner), for the lights in the game."""
    return [P[np.argmin(((P - np.array(q)) ** 2).sum(1))] for q in pts]


def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def crown(at, lean=0., big=1.):
    """A crown like a broken sun behind the head: long rays, some snapped off short."""
    from monuments import Animal, mesh, A
    from feast import Rod
    a = Animal("sun"); add = lambda s, k: a.add("b", s, k, mirror=False)
    for k in range(13):
        th = (k - 6) * .235; ln = (.10, .22, .15, .27, .09, .31, .36, .30, .33, .12, .25, .17, .20)[k]
        d = A((np.sin(th), np.cos(th), -.10)); b = d * .150; add(Rod(b, b + d * (.03 + ln), .0170, .0075 if ln > .13 else .012), .010)
    for k in range(24):
        q = lambda t: A((np.sin(t), np.cos(t), -.10)) * .198
        add(Rod(q(-1.62 + k * .135), q(-1.62 + (k + 1) * .135), .0120), .006)
    P, N, I, cav = mesh(a, .0055, (-.60, -.14, -.14), (.60, .60, .06), None, soft=.45)
    c, s = np.cos(lean), np.sin(lean); R = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    return P @ R.T * big + np.array(at), I


def join(*parts):
    P, I, n = [], [], 0
    for p, i in parts: P.append(p); I.append(i + n); n += len(p)
    return np.concatenate(P), np.concatenate(I)


def smooth(P, I, times):
    from scipy.sparse import coo_matrix, diags
    e = np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]]); M = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(P),) * 2).tocsr(); M = M + M.T
    M = diags(1 / np.maximum(np.asarray(M.sum(1)).ravel(), 1)) @ M; Q = P.copy()
    for _ in range(times): Q = Q * .4 + (M @ Q) * .6
    return Q


def crisp(P, I, much=.9, times=14, where=None):
    """Scans of small bronzes are soft: what stands out stands out more, what lies deep lies deeper (broad forms and fine ones)."""
    D = (P - smooth(P, I, times)) * much + (P - smooth(P, I, times * 5)) * much * .35
    far = np.linalg.norm(D, axis=1)[:, None]; D *= np.minimum(1, .022 / np.maximum(far, 1e-9))
    return P + (D if where is None else D * where(P)[:, None])


def done(P, I):
    N = normals(P, I); return P, N, I, hollows(P, I, N)


def feather(root, along, side, up, long, wide, rng, cut=1.):
    """One feather of stone: a cupped blade with a quill down its middle, closed all round. `cut` below 1: its end is broken off."""
    ts = np.linspace(0, 1, 11) ** .85 * cut; us = np.array([-1., -.55, -.09, 0., .09, .55, 1.]); V = []
    for back in (0, 1):
        for t in ts:
            w = wide * min(1., (t / .16) ** .5 if t < .16 else 1.) * max(.10, (1 - max(0., (t - .58) / .42) ** 2.4)) ** .62
            for u in us:
                h = wide * (.34 * (1 - u * u) + (.20 if u == 0 else 0)) * (1 - .4 * t) * float(ss(.02, .46, t)) - long * .05 * t * t - back * wide * .16      # flat at the root, so that the row above covers it
                notch = .012 * np.sin(u * 9 + t * 23) * (abs(u) == 1)
                V.append(root + along * (t * long) + side * (u * w * (1 + notch * 6)) + up * h)
    V = np.array(V); n = len(us); m = len(ts); J = []
    for i in range(m - 1):
        for j in range(n - 1):
            q = i * n + j; J += [(q, q + n, q + 1), (q + 1, q + n, q + n + 1)]; q += n * m; J += [(q, q + 1, q + n), (q + 1, q + n + 1, q + n)]
    rim = [i * n for i in range(m)] + [(m - 1) * n + j for j in range(1, n)] + [i * n + n - 1 for i in range(m - 2, -1, -1)] + list(range(n - 2, 0, -1))
    for k, q in enumerate(rim): r = rim[(k + 1) % len(rim)]; J += [(q, q + n * m, r), (r, q + n * m, r + n * m)]
    return V, np.array(J)


def feathers(P, wing):
    """Rows of them over the front of both wings, small ones above, long quills below that reach past the wing's edge. Some are gone, some broken."""
    rng = np.random.default_rng(3); W = P[wing > .5]; out = []
    edge = {1: ([.20, .34, .50, .62, .74, .80], [1.50, 1.80, 2.10, 2.16, 1.98, 1.70]), -1: ([.20, .34, .50, .68, .80, .86], [1.50, 1.66, 1.88, 1.98, 1.88, 1.66])}
    def face(x, y):
        d = np.hypot(W[:, 0] - x, W[:, 1] - y); k = d < .07
        return np.percentile(W[k, 2], 90) if k.any() else W[d.argmin(), 2]
    for s in (1, -1):
        for row, (down, long, wide, count) in enumerate(((1.02, .64, .078, 8), (.72, .58, .066, 9), (.45, .40, .048, 13), (.27, .23, .034, 18), (.15, .16, .027, 23), (.06, .12, .022, 28), (-.02, .10, .019, 32))):
            for i in range(count):
                t = (i + .5 * (row % 2) + .25) / count; x = .23 + t * .57; top = np.interp(x, *edge[s])
                if rng.random() < (.09 if row < 2 else .03): continue
                a = -.10 + .46 * t ** 1.4 + rng.normal(0, .034 if row < 2 else .020); y = top - down * (.62 + .38 * (top - .55) / 1.5) + rng.normal(0, .004)
                L = long * (.72 + .42 * t) * rng.uniform(.86, 1.10); d = np.array([s * np.sin(a), -np.cos(a), 0.])
                z0 = face(s * x, y) + .002 + .0110 * row; e = np.array([s * x, y, 0]) + d * L * .8; z1 = face(e[0], e[1]) + .006 + .0105 * row
                d[2] = np.clip((z1 - z0) / (L * .8), -.5, .5); d /= np.linalg.norm(d); side = np.cross([0, 0, 1.], d); side /= np.linalg.norm(side); up = np.cross(d, side); up *= np.sign(up[2])
                out.append(feather(np.array([s * x, y, z0]), d, side, up, L, wide * 1.42, rng, rng.uniform(.50, .88) if rng.random() < .13 else 1.))
    return join(*out)


def weeper():
    """The mourner before the first gate: her wings drawn out wide, the broken sun behind her head. (Tomb angel, scanned by noe-3d.at.)"""
    P, I = stand("15edd1e0e422482586dd4dd4aebe8d55", .298)
    side = np.sign(P[:, 0]); x = np.abs(P[:, 0])
    wing = ss(.17, .33, x) * ss(.02, -.10, P[:, 2] + .10 * ss(1.3, .8, P[:, 1])) * ss(.44, .62, P[:, 1])
    P[:, 2] += (P[:, 2] - smooth(P, I, 40)[:, 2]) * .6 * wing                                          # her feathers carved deeper, since they are drawn wide
    P[:, 0] += side * (x - .17) * .85 * wing
    up = P[:, 1] - 1.25; P[:, 1] += np.where(up > 0, up * .45, up * .30) * wing
    P[:, 2] -= .07 * wing * ss(1.05, .75, P[:, 1])
    plumes = feathers(P, wing)
    # Her head turned to whoever comes from the gate, and bowed lower.
    w = ss(1.46, 1.66, P[:, 1]) * ss(.27, .20, np.abs(P[:, 0] + .02)) * ss(-.02, .06, P[:, 2] + .25 * ss(1.55, 1.75, P[:, 1])); mid = np.array([-.015, 1.60, .13])
    a, b = .40 * w, .40 * w; Q = P - mid
    Q[:, 1], Q[:, 2] = Q[:, 1] * np.cos(b) - Q[:, 2] * np.sin(b), Q[:, 1] * np.sin(b) + Q[:, 2] * np.cos(b)
    Q[:, 0], Q[:, 2] = Q[:, 0] * np.cos(a) + Q[:, 2] * np.sin(a), -Q[:, 0] * np.sin(a) + Q[:, 2] * np.cos(a)
    P = Q + mid
    return done(*join((P, I), crown((-.02, 1.76, .02), .16, 1.), plumes))


def king_iron(h=.0075):
    """What the smith king wears and sits on: ram's horns, a throne of swords he made and never gave away, his hammer, the steps."""
    from monuments import Animal, mesh, noise, A
    from feast import Rod
    from weeper import Loft, Ball, grid
    out = []
    def cast(name, lo, hi, step, make=None, boxes=(), broken=0.):
        a = Animal("king_" + name)
        if make: make(lambda s, k=.01: a.add("b", s, k, mirror=False))
        else: a.add("b", Ball((0, -3., 0), (.01,) * 3), .01, mirror=False)
        def relief(ax, F):
            X, Y, Z = grid(ax); G = F
            for c, b, r in boxes:
                q = [np.abs(X - c[0]) - b[0], np.abs(Y - c[1]) - b[1], np.abs(Z - c[2]) - b[2]]
                G = np.minimum(G, np.sqrt(sum(np.maximum(v + r, 0) ** 2 for v in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]) + r, 0) - r)
            if broken: G = G + broken * np.clip((np.abs(X - .03) - .16) / .12, 0, 1) * (np.clip(noise(ax, 1.9, 61, 4) - .16, 0, 1) + .5 * np.clip(noise(ax, 5.2, 67, 3) - .30, 0, 1))      # corners fallen off, edges bitten
            return G + noise(ax, 2.6, 41, 3) * .012 + noise(ax, 9., 47, 2) * .004 - F
        P, _, I, _ = mesh(a, step, lo, hi, relief, soft=.45); out.append((P, I))
    hc = A((-.075, 1.790, -.215)); yaw = .40; c, s_ = np.cos(yaw), np.sin(yaw)
    H = lambda x, y, f: hc + A((x * c + f * s_, y, -x * s_ + f * c))
    def horns(add):
        for s in (-1, 1):                                                                                  # a wild ox's horns: out from the temples, forward, and up over the swords
            q = [H(s * (.155 + .50 * np.sin(t * 1.75) ** .9), .045 - .07 * np.sin(t * 2.6) + .66 * t ** 2.1, -.02 + .26 * np.sin(t * 2.4) - .10 * t * t) for t in np.linspace(0, 1, 90)]
            for i in range(89): t = i / 89; add(Rod(q[i], q[i + 1], (.066 * (1 - t) ** .70 + .005) * (1.10, 1.0, .93, 1.0)[i % 4 if t < .55 else 1]), .003)
    cast("horns", (-.92, 1.60, -.72), (.78, 2.66, .22), h, horns)
    def swords(add):
        rng = np.random.default_rng(9)
        for k in range(37):                                                                                # swords, points up, fused behind him
            x = (k - 18) * .038; ln = 1.70 - .0095 * abs(k - 18) ** 1.62 + rng.uniform(-.20, .20); f = -.640 - .035 * (k % 3); lean = (k - 18) * .0145 + rng.uniform(-.03, .03)
            b, e = A((x, -.02, f)), A((x + lean * ln, .1 + ln + .30, f - .05)); w = .030 + .014 * (k % 2)
            add(Loft([(*b, w, .014, .014), (*(b + (e - b) * .82), w * .80, .011, .011), (*(b + (e - b) * .93), w * .52, .008, .008), (*e, .003, .003, .003)]), .004)
        for y, r in ((.62, .030), (1.10, .026), (1.46, .022)):                                             # bands that hold them
            add(Rod((-.70, y - .02, -.655), (0, y + .02, -.620), r), .01); add(Rod((0, y + .02, -.620), (.70, y - .02, -.655), r), .01)
    cast("swords", (-1.15, .0, -.84), (1.15, 2.30, -.55), h * .9, swords)
    hx, hf = .640, .250
    def hammer(add):
        add(Rod((hx, .15, hf), (hx, 1.130, hf - .03), .030, .025), .004); add(Ball((hx, 1.140, hf - .03), (.048, .034, .048)), .004)
        for y in (.50, .56, .88, .94): add(Rod((hx, y, hf - .012), (hx, y + .022, hf - .012), .037), .003)
    cast("hammer", (.46, -.05, .0), (.82, 1.22, .50), h, hammer, [((hx, .105, hf), (.115, .125, .190), .014), ((hx, .105, hf), (.128, .035, .203), .014)])
    seat = [((0, .30, -.45), (.52, .32, .16), .014)]
    for s in (-1, 1): seat += [((s * .545, .36, -.30), (.055, .400, .330), .014), ((s * .545, .775, -.27), (.078, .030, .380), .014)]
    cast("seat", (-.70, -.05, -.72), (.70, .86, .16), h * 1.3, None, seat)
    def crag(ax, F):                                                                                       # living rock under the steps, torn on every side
        X, Y, Z = grid(ax); n = noise(ax, 1.7, 53, 4); d = np.maximum(np.abs(X) - 1.52, np.abs(Z) - 1.46) * .72 + np.hypot(X, Z) * .10 - .14
        return np.maximum(np.maximum(d - .16 * (-.6 - Y) + n * .13 + np.abs(noise(ax, 4.4, 57, 3)) * .06, Y + .66), -Y - 1.45) - F
    a_ = Animal("king_crag"); a_.add("b", Ball((0, -4., 0), (.01,) * 3), .01, mirror=False)
    P, _, I, _ = mesh(a_, h * 3.2, (-2.1, -1.5, -2.1), (2.1, -.50, 2.1), crag, soft=.45); out.append((P, I))
    return out


TIERS = ((.010, .88, .82), (-.095, 1.06, 1.00), (-.200, 1.26, 1.20), (-.305, 1.37, 1.32), (-.410, 1.47, 1.42), (-.515, 1.57, 1.52), (-.620, 1.67, 1.62))      # top, half width, how far it comes forward


def masonry():
    """The steps under the smith king's throne, stone by stone: courses of great blocks with bitten edges, arches with a glow in
    them, a stair up the front for whoever came to ask for a sword. Every face has its own corners, so the edges stay sharp."""
    rng = np.random.default_rng(12); V, J, K = [], [], []; at = [0]
    def face(q, c):
        q = np.asarray(q); m = len(q); V.append(q); J.append([(at[0], at[0] + i, at[0] + i + 1) for i in range(1, m - 1)]); K.append(np.full(m, c)); at[0] += m
    def prism(poly, o, right, up, out, deep, c, bevel=.0045, closed=False):      # a stone: its face a convex polygon, anticlockwise as one looks at it
        poly = np.asarray(poly, float); mid = poly.mean(0); k = 1 - bevel / np.maximum(np.abs(poly - mid).max(0), bevel * 1.5)
        small = mid + (poly - mid) * k + rng.normal(0, bevel * .22, poly.shape)
        put = lambda q, d: o + np.outer(q[:, 0], right) + np.outer(q[:, 1], up) + np.multiply.outer(np.broadcast_to(d, len(q)), out)
        tilt = rng.normal(0, .0016, len(poly)); f, b, r = put(small, tilt), put(poly, tilt - bevel), put(poly, -deep); face(f, c)
        for i in range(len(poly)):
            n = (i + 1) % len(poly); face([f[i], b[i], b[n], f[n]], min(1, c * 1.12)); face([b[i], r[i], r[n], b[n]], c * .9)
        if closed: face(r[::-1], c * .8)
    Y = np.array([0, 1., 0]); H = .035; BAY = .300
    for t, (top, w, d) in enumerate(TIERS):
        beds = np.concatenate([[0], np.cumsum(rng.permutation([.47, .31, .22]))]) * 3 * H      # no two courses are as high
        back = .86 + .10 * t; mid = (d - back) / 2; deep = (d + back) / 2
        for out, right, half, far in (((0, 0, 1), (1, 0, 0), w, deep), ((1, 0, 0), (0, 0, -1), deep, w), ((0, 0, -1), (-1, 0, 0), w, deep), ((-1, 0, 0), (0, 0, 1), deep, w)):
            out, right = np.array(out, float), np.array(right, float); o = np.array([0, top - 3 * H, mid]) + out * far
            bays = [] if t in (0, 6) else [x for x in (np.arange(-12, 13) + .5 * (t % 2)) * BAY if abs(x) < half - .14 and not (out[2] > 0 and (abs(x - .04) < .19 or abs(x - .48) < .28)) and rng.random() > .12]
            for row in range(3):
                x = -half
                while x < half - 1e-6:
                    e = min(x + rng.uniform(.9, 2.6) * (beds[row + 1] - beds[row]) + .028, half); e = half if half - e < .045 else e
                    hole = [b for b in bays if x < b + .078 and e > b - .078]
                    if hole:
                        b = hole[0]
                        if x < b - .078 - .02: e = b - .078
                        else: x = b + .078; continue
                    edge = min(abs(x + half), abs(half - e)); gone = (.16 if row == 2 else .03) + (.30 if edge < .16 and row == 2 else 0) + .25 * (np.sin(x * 2.3 + t * 1.9 + out[0]) > .80) * (row > 0)
                    if rng.random() > gone:
                        y0, y1 = beds[row], beds[row + 1]; drop = rng.uniform(0, .012) if row == 2 else 0; g = .0011; wry = lambda: rng.uniform(0, .0042)
                        poly = [(x + g + wry(), y0 + g), (e - g - wry(), y0 + g), (e - g - wry(), y1 - g - wry() - drop * rng.random()), (x + g + wry(), y1 - g - wry() - drop)]
                        bite = rng.uniform(.005, .5 * (y1 - y0)) if rng.random() < (.7 if row == 2 else .4) else 0      # corners struck off
                        if bite: poly[2:3] = [(e - g - wry(), y1 - bite), (e - g - bite * rng.uniform(.3, .6), y1 - bite * .28 - g), (e - g - bite * rng.uniform(.9, 1.5), y1 - g - drop)]
                        if rng.random() < .35: k = rng.uniform(.005, .018); poly[0:1] = [(x + g, y0 + k), (x + k * 1.4, y0 + g)]
                        prism(poly, o + out * rng.normal(0, .0062), right, Y, out, .26 if row == 2 else .085, rng.uniform(.42, 1.), .0075)
                    x = e
            for b in bays:      # an arch of seven stones on two posts
                a = np.linspace(0, np.pi, 8); q = np.stack([np.cos(a) * .048, .040 + np.sin(a) * .042], -1); r = np.stack([np.clip(np.cos(a) * 1.55, -1, 1) * .077, np.clip(.040 + np.sin(a) * .10, .040, 3 * H - .001)], -1)
                r[2:6, 1] = 3 * H - .001; r[[1, 6], 1] = 3 * H - .014
                for i in range(7): prism([(q[i][0] + b, q[i][1]), (r[i][0] + b, r[i][1]), (r[i + 1][0] + b, r[i + 1][1]), (q[i + 1][0] + b, q[i + 1][1])], o + out * (.007 if i == 3 else .003), right, Y, out, .085, rng.uniform(.6, 1.), .003)
                for s_ in (-1, 1): prism([(b + min(s_ * .048, s_ * .077), .001), (b + max(s_ * .048, s_ * .077), .001), (b + max(s_ * .048, s_ * .077), .039), (b + min(s_ * .048, s_ * .077), .039)], o + out * .002, right, Y, out, .085, rng.uniform(.6, 1.), .003)
            # what lies behind the gaps: a dark wall (the shader lets it glow)
            x = half - .075; q = o - out * .078; face([q - right * x, q + right * x, q + right * x + Y * (3 * H - .012), q - right * x + Y * (3 * H - .012)], .03)
        q = np.array([0, top - .012, mid]); a, b = w - .07, deep - .07; face([q + [-a, 0, b], q + [a, 0, b], q + [a, 0, -b], q + [-a, 0, -b]], .55)
    # The stair: narrow treads between two walls of blocks, each with a post at every landing
    X0, X1, Z0, FALL = .33, .63, .80, .55
    for i in range(70):
        y = .012 - i * .011; z = Z0 + i * .011 / FALL; cut = (X0 + X1) / 2 + rng.normal(0, .03)
        for a, b in ((X0, cut - .001), (cut + .001, X1)): prism([(a, -.05), (b, -.05), (b, rng.normal(0, .0009)), (a, rng.normal(0, .0009))], np.array([0, y, z + .02]), np.array([1., 0, 0]), Y, np.array([0, 0, 1.]), .05, rng.uniform(.6, 1.), .002)
    for side in (X0 - .032, X1 + .032):
        for i in range(9):
            z = Z0 + .03 + i * .155; y = .030 - (z - Z0) * FALL
            if rng.random() > .10: prism([(-.030, -.20), (.030, -.20), (.030, .012), (-.030, .012)], np.array([side, y, z + .080]), np.array([1., 0, 0]), Y, np.array([0, 0, 1.]), .160, rng.uniform(.5, .95), .004, True)
            if i % 2 == 0: prism([(-.038, -.1), (.038, -.1), (.038, .058), (-.038, .058)], np.array([side, y, z + .112]), np.array([1., 0, 0]), Y, np.array([0, 0, 1.]), .076, rng.uniform(.7, 1.), .005, True)
    for i in range(70):      # and what has fallen lies on the treads and at the foot
        t = rng.integers(1, 7); top, w, d = TIERS[t]; s_ = rng.choice([-1, 1]); x = s_ * rng.uniform(.10, w - .05)
        if abs(x - .48) < .24: continue
        o = np.array([x, top + .012, d - rng.uniform(.02, .09)]); R = np.linalg.qr(rng.normal(size=(3, 3)))[0]; R = R if np.linalg.det(R) > 0 else -R; a, b = rng.uniform(.016, .042), rng.uniform(.012, .020)
        prism([(-a, -b), (a, -b), (a * .8, b), (-a, b * .8)], o, R[0], R[1], R[2], rng.uniform(.02, .05), rng.uniform(.5, 1.), .004, True)
    return np.concatenate(V), np.array([t for f in J for t in f]), np.concatenate(K)


def forge_king():
    """Stonehorn: the smith king, horned, on a throne of swords. His beard is molten metal (monument.gdshader `molten`).
    (Moses, cast in bronze after Michelangelo at Augustana University, scanned by Jerry Fisher.)"""
    P, I = stand("0285f6b21ed545918511f4ee0fcd40ff", .078); P, I = tidy(P, I[~((P[I][:, :, 1] > 1.60) & (np.abs(P[I][:, :, 0] + .08) < .22)).all(1)])
    # His head is a helmet with a furnace in it: one sees the fire through its bars. (Maximilian helmet, Livrustkammaren, scanned by Erik Lernestal.)
    import fast_simplification
    V, J = weld(*read(fetch("030abbcd9cf548968ae5b5204210ab6b"))); V = V - (V.min(0) + V.max(0)) / 2; V = V / np.ptp(V, 0)[1]; V, J = fast_simplification.simplify(V.astype(np.float32), J.astype(np.int32), target_count=60000); V = V.astype(float)
    a = -.16; V = np.stack([V[:, 0] * np.cos(a) - V[:, 1] * np.sin(a), V[:, 1] * np.cos(a) + V[:, 0] * np.sin(a), V[:, 2]], -1) * .56; c, s_ = np.cos(.40), np.sin(.40)      # bent down toward whoever comes
    V = np.stack([s_ * V[:, 0] - c * V[:, 2], V[:, 1], c * V[:, 0] + s_ * V[:, 2]], -1) + [-.075, 1.790, -.215]
    Q, L, shade = masonry(); P, N, I, cav = done(*join((P, I), (V, J.astype(int)), *king_iron(), (Q, L))); k = cav[-len(Q):]
    cav[-len(Q):] = np.where(shade < .04, .03, np.clip(shade * (.45 + .55 * k), .12, 1.))      # by this the shader knows each block, and the dark behind them
    return P, N, I, cav


def icicles(P, I, count, seed, least, most, thick=.055, where=None, face=-.55):
    """Ice hanging from whatever looks down: cones of seven sides, a little crooked, in clusters."""
    a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]; n = np.cross(b - a, c - a); area = np.linalg.norm(n, axis=1); n /= area[:, None] + 1e-12
    mid = (a + b + c) / 3; w = area * (n[:, 1] < face)
    if where is not None: w = w * where(mid)
    rng = np.random.default_rng(seed); at = mid[rng.choice(len(mid), count, p=w / w.sum())]; out = []
    for k, q in enumerate(at):
        long = rng.uniform(least, most) * (.35 + .65 * rng.random() ** 2); r = long * thick * rng.uniform(.8, 1.3) + .004; sway = rng.uniform(-.05, .05, 2) * long
        rings = [(0., 1.25), (.10, .95), (.35, .70), (.65, .42), (.90, .16)]; th = np.arange(7) / 7 * 2 * np.pi
        V = np.concatenate([np.stack([q[0] + sway[0] * t + np.cos(th) * r * g, np.full(7, q[1] + .02 - long * t), q[2] + sway[1] * t + np.sin(th) * r * g], 1) for t, g in rings] + [[[q[0] + sway[0], q[1] + .02 - long, q[2] + sway[1]]]])
        J = [(i * 7 + j, i * 7 + (j + 1) % 7, i * 7 + 7 + j) for i in range(4) for j in range(7)] + [(i * 7 + (j + 1) % 7, i * 7 + 7 + (j + 1) % 7, i * 7 + 7 + j) for i in range(4) for j in range(7)] + [(28 + j, 28 + (j + 1) % 7, 35) for j in range(7)]
        out.append((V, np.array(J)))
    return join(*out)


def frost_mammoth():
    """Frostpeak: a mammoth's bones, tall as a hill, standing where it froze; the trail goes between its legs. Ice hangs from every rib.
    (Woolly mammoth, Smithsonian Institution, CC0.)"""
    P, I = stand("229976b3db4646b39c44e57a7e3d8744", .0, tall=2.0)
    return done(*join((P, I), icicles(P, I, 420, 4, .05, .30, .055, lambda m: m[:, 1] > .42)))


def old_head(V, J):
    """The head and the beard alone, the middle of the skull at the origin."""
    mid = np.array([-.088, 1.78, -.190]); a = V[J].mean(1) - mid
    t = np.clip((-.12 - a[:, 1]) / .36, 0, 1); mids = .035 - .01 * t
    skull = (a[:, 1] > -.16) & (np.hypot(a[:, 0], a[:, 2]) < .24) | (a[:, 1] > -.27) & (np.hypot(a[:, 0], a[:, 2]) < .165)
    locks = (a[:, 1] > -.48) & (a[:, 1] < -.10) & (np.abs(a[:, 0] - mids) < .145 * (1 - .75 * t ** 1.6)) & (a[:, 2] > .055)
    V = V - mid; A, K = tidy(V, J[skull | locks]); B, L = tidy(V, J[locks]); B[:, 2] = .055 - .45 * (B[:, 2] - .055)      # (the beard was never seen from behind)
    return join((A, K), (B, L[:, ::-1]))


def moss_troll():
    """Deepwood: a troll as tall as the oaks, stooped, feeling its way toward the light. Moss and roots hang from it like a torn coat.
    (Trold der vejrer kristenblod, N. H. Jacobsen 1896, scanned by Rigsters.)"""
    P, I = stand("beadbdd81d454c02b8876230f6665f06", .372); P = crisp(P, I, 1.1)
    # His own head was a goblin's out of a picture book: he has an old god's instead. (Moses after Michelangelo at Augustana, scanned by Jerry Fisher.)
    import fast_simplification
    V, J = stand("4e82f1a4501f4ccd8f3d50d040548771", .078); V, J = old_head(V, J); V, J = V * [-1, 1, 1], J[:, ::-1]
    V = crisp(V, J, .5)
    a = P[I].mean(1); P, I = tidy(P, I[~((a[:, 0] < -.14) & (a[:, 0] > -.82) & (a[:, 1] > 1.36))])
    a = -.38; c, s_ = np.cos(a), np.sin(a); V = np.stack([V[:, 0] * c + V[:, 2] * s_, V[:, 1], V[:, 2] * c - V[:, 0] * s_], -1) * 1.75      # turned the way he walks, and a little to whoever comes
    a = .20; c, s_ = np.cos(a), np.sin(a); V = np.stack([V[:, 0] * c - V[:, 1] * s_, V[:, 1] * c + V[:, 0] * s_, V[:, 2]], -1) + [-.37, 1.67, .10]      # bowed
    P, I = join((P, I), (V, J))
    hips = lambda m: ss(.80, .86, m[:, 1]) * ss(1.12, 1.02, m[:, 1]) * (np.abs(m[:, 0] - np.median(m[(m[:, 1] > .85) & (m[:, 1] < 1.05), 0])) < .30)
    all_over = lambda m: ss(.55, .8, m[:, 1]) * ss(1.80, 1.70, m[:, 1]) * ~((m[:, 1] > 1.40) & (m[:, 0] > -.66) & (m[:, 0] < -.18))      # its face stays bare
    return done(*join((P, I), icicles(P, I, 340, 7, .10, .42, .045, hips, face=-.05), icicles(P, I, 420, 8, .06, .36, .035, all_over)))


def harness(reach=((-.285, .045, .190), (-.275, -.050, .225)), twist=(1.35, 1.15)):
    """A king's whole suit of plate, in metres, standing, front at +x; the forearms come up and both hands close over the breastbone.
    (Parade armour of Erik XIV of Sweden, 1562, Livrustkammaren, scanned by Erik Lernestal. Its left gauntlet is lost: the right one stands in.)"""
    P, I = weld(*read(fetch("bd189bba7d9e4924b12826a6d68200d9"))); P = P - P.min(0); P[:, 2] -= .346
    hand = P[(P[:, 1] > .58) & (P[:, 1] < .70) & (abs(P[:, 2]) > .17)][:, 2].mean(); P[:, 2] *= np.sign(hand); I = I if hand > 0 else I[:, ::-1]      # the arm that has its hand: at +z
    x, y, z = P.T; low = (y < 1.050) & (y > .50) & (abs(z) > np.interp(y, [.60, .80, .96, .985, 1.05], [.165, .178, .190, .212, .214]) + .030 * (z < 0))
    whole = low[I].all(1); rest = ~low[I].any(1); body = tidy(P, I[rest]); A, J = tidy(P, I[whole & (P[I][:, :, 2] > 0).all(1)])
    parts = [body]; E = np.array([.185, 1.085, .288])
    for side, d, tw in zip((1, -1), reach, twist):
        b = np.array([d[2], d[1], d[0]]); b /= np.linalg.norm(b); a = np.array([0, -1., 0]); v = np.cross(a, b); K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); R = np.eye(3) + K + K @ K / (1 + a @ b)
        c, s = np.cos(tw), np.sin(tw); T = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])      # first round its own length, then up
        Q = (A - E) @ T.T @ R.T + E; parts.append((Q * [1, 1, side], J if side > 0 else J[:, ::-1]))
        u = np.linspace(0, 2 * np.pi, 33)[:-1]; w = np.linspace(-1, 1, 17) * 1.5; B = np.array([[np.cos(f) * np.cos(t), np.sin(f), np.cos(f) * np.sin(t)] for f in w for t in u]) * [.030, .034, .030] + E      # the elbow between them
        k = np.arange(16 * 32); n_ = k // 32 * 32 + (k + 1) % 32; C = np.concatenate([np.stack([k, k + 32, n_], -1), np.stack([n_, k + 32, n_ + 32], -1)]); parts.append((B * [1, 1, side], C if side > 0 else C[:, ::-1]))
    return join(*parts)


def kneel():
    """The same suit on one knee, as in a vigil: the other leg set before him, his back bent, his visor sunk on his breast, both hands at the height of a sword's hilt. In metres, front at +x."""
    P, I = harness(reach=((-.215, .115, .290), (-.205, .045, .300))); y, z = P[:, 1].copy(), P[:, 2].copy()
    def rot(P, at, a):
        c, n = np.cos(a), np.sin(a); u, v = P[:, 0] - at[0], P[:, 1] - at[1]; return np.stack([at[0] + u * c - v * n, at[1] + v * c + u * n, P[:, 2]], -1)
    for side, hip, knee in ((-1, .12, -1.75), (1, 1.50, -1.42)):      # each leg bends at its knee, then at the hip, a little more with every hoop
        leg = (np.sign(z) == side) & (y < 1.0); P = rot(P, (.20, .52), knee * ss(.60, .44, y) * leg); P = rot(P, (.17, .93), hip * ss(1.0, .74, y) * leg)
    lean = -.30; P = rot(P, (.15, .98), lean * ss(.95, 1.10, y))
    return rot(P, (.15 + .005 * np.cos(lean) - .44 * np.sin(lean), .98 + .44 * np.cos(lean) + .005 * np.sin(lean)), -.42 * ss(1.40, 1.46, y)), I


def sleeper():
    """Verdant vale: a knight who knelt down on a hill to keep watch, in all his plate, over his sword, and has been grown over. He is still there."""
    import fast_simplification      # (pip install fast-simplification: Godot's own thinning gives up on so many plates with open edges)
    P, I = kneel(); k = 7.0; at = np.array([-3.6, 0., .2]); a = .66      # his face a little to whoever comes (at -z)
    full, deep = P, hollows(P, I, normals(P, I), 520)
    P, I = fast_simplification.simplify(P.astype(np.float32), I.astype(np.int32), target_count=170000); P = P.astype(float); I = I.astype(int)
    deep = deep[cKDTree(full).query(P)[1]]; man = len(P)
    c, s_ = np.cos(a), np.sin(a); x, y, z = P[:, 0] - .25, P[:, 1] - .43, P[:, 2]; P = np.stack([x * c + z * s_, y, z * c - x * s_], -1) * k
    h = .13; lo = np.array([-18., -11.]); n = (np.array([36., 21.]) / h).astype(int); rng = np.random.default_rng(3)
    lump = sum(nd.gaussian_filter(rng.standard_normal(n), q, mode='wrap') * q * m for q, m in ((3, .35), (8, .8), (18, 1.3)))
    X = (lo[0] + np.arange(n[0]) * h)[:, None]; Z = (lo[1] + np.arange(n[1]) * h)[None]
    H = 1.15 - 8.6 * (1 - np.exp(-.9 * ((X / 16) ** 2 + (Z / np.where(Z < 0, 8.5, 9.5)) ** 2))) + .9 * np.exp(-((X - 6.5) / 3.) ** 2 - ((Z - 1.5) / 3.) ** 2) + .5 * np.exp(-((X + 10.) / 2.5) ** 2 - ((Z - 1.) / 3.) ** 2)
    near = np.exp(-((X - at[0]) / 4.5) ** 2 - ((Z - at[2]) / 3.5) ** 2); H = H + lump * (.34 - .22 * near); g = float(H[int((at[0] - lo[0]) / h), int((at[2] - lo[1]) / h)])
    H = H + (g - H) * np.exp(-((X - at[0]) / 4.) ** 4 - ((Z - at[2]) / 2.6) ** 4)      # level where he kneels
    P = P + at + [0, g, 0]
    low = P[P[:, 1] < g + .55]; q = ((low[:, [0, 2]] - lo) / h).astype(int); here = np.zeros(n, bool); here[q[:, 0], q[:, 1]] = True; out = nd.distance_transform_edt(~nd.binary_closing(here, iterations=2)) * h
    H = H + np.exp(-(out / .7) ** 2) * np.clip(.20 + .35 * lump, .03, .45)      # the soil has banked up against him
    gx, gz = np.meshgrid(np.arange(n[0]), np.arange(n[1]), indexing='ij'); Q = np.stack([lo[0] + (gx + .5) * h, H, lo[1] + (gz + .5) * h], -1).reshape(-1, 3); m = np.arange(len(Q)).reshape(n)
    a_, b_, c_, d_ = (t.ravel() for t in (m[:-1, :-1], m[:-1, 1:], m[1:, :-1], m[1:, 1:])); J = np.concatenate([np.stack([a_, b_, c_], -1), np.stack([b_, d_, c_], -1)])
    Q, J = tidy(Q, J[(Q[J][:, :, 1] > -5.).any(1)])
    P, I = join((P, I), (Q, J)); P = P / 9.6
    P, N, I, cav = done(P, I); cav = np.minimum(cav, .92); cav[:man] = np.minimum(cav[:man], deep); cav[-len(Q):] = 1.      # by this the shader (monument.gdshader, `knoll`) knows the hill from the man
    return P * [1, 1, -1], N * [1, 1, -1], I[:, ::-1], cav      # (the bake turns z about: what was made toward -z is seen from the gate)


def sand_lion(turn=1.2):
    """Sunscar: a lion as tall as a mountain keep, set there to watch the road before there was a desert, sunk to its paws in the dunes that climb it.
    (Lion of the Palace of Justice, Vienna, by Emanuel Pendl, about 1880, scanned by www.noe-3d.at.)"""
    import fast_simplification
    P, I = weld(*read(fetch("3396c1f61742469ea956b1320d22eb95"))); P = P - (P.min(0) + P.max(0)) / 2; a = P[I].mean(1)
    P, I = tidy(P, I[a[:, 1] > -.628])                                                                      # without its plinth
    P, I = fast_simplification.simplify(P.astype(np.float32), I.astype(np.int32), target_count=230000); P = crisp(P.astype(float), I.astype(int), .5)
    c, s_ = np.cos(turn), np.sin(turn); P = np.stack([P[:, 0] * c + P[:, 2] * s_, P[:, 1], P[:, 2] * c - P[:, 0] * s_], -1)
    P = P * [-1.12, 1.12, -1.12] + [0., .42, -.15]                                                            # it looks into the setting sun
    return done(P, I)


def fire_horse():
    """Ashen lands: whoever burned this land, leaping out of the lava on his horse, sword in the air, black crust with the fire still in it.
    (Vercingetorix by Auguste Bartholdi, died 1904, scanned by mosheca.)"""
    import fast_simplification
    P, I = weld(*read(fetch("18ff0691cb15495787e81cafc6f06092"))); a = P[I].mean(1); x, y = a[:, 0], a[:, 1]
    foot = (x > 2.15) & (x < 3.15) & (y > -2.8) & (a[:, 2] > 7.3)
    P, I = tidy(P, I[~((y < -3.15) & (x > -.6) & (x < 6.6)) & ~((y < -2.12) & (x > .55) & (x < 4.) & ~foot) & ~((y < -4.02) & (x > -3.4))])      # without the man he rides down, and the stump that carried him
    mid = np.array([1.5, 0, 7.25]); hand = P[P[:, 1] > 4.95].mean(0)
    def ball(at, r, n=40):
        u, v = np.meshgrid(np.linspace(0, 2 * np.pi, n), np.linspace(0, np.pi, n // 2)); k = (np.arange(n // 2 - 1)[:, None] * n + np.arange(n - 1)).ravel()
        return np.stack([np.sin(v) * np.cos(u), np.cos(v), np.sin(v) * np.sin(u)], -1).reshape(-1, 3) * r + at, np.concatenate([np.stack([k, k + 1, k + n + 1], -1), np.stack([k, k + n + 1, k + n], -1)])
    parts = [(P, I), ball(np.array([1.9, -1.72, 7.25]), np.array([1.95, .62, .88]))]                              # its belly closed again
    up = np.array([.30, .95, .05]); up /= np.linalg.norm(up); side = np.array([.95, -.30, 0.]); side /= np.linalg.norm(side); flat = np.cross(side, up)
    def bar(a, b, w0, w1, t0, t1, along, across, n=14):      # a blade: a diamond in section
        V = []; c = np.array([[1, 0], [0, 1], [-1, 0], [0, -1]])
        for q in np.linspace(0, 1, n):
            for e in c: V.append(a + (b - a) * q + along * e[0] * (w0 + (w1 - w0) * q) + across * e[1] * (t0 + (t1 - t0) * q))
        J = []
        for r in range(n - 1):
            for e in range(4): i, j = r * 4 + e, r * 4 + (e + 1) % 4; J += [[i, i + 4, j], [j, i + 4, j + 4]]
        J += [[0, 1, 2], [0, 2, 3]]; m = (n - 1) * 4; J += [[m, m + 2, m + 1], [m, m + 3, m + 2]]
        return np.array(V), np.array(J)
    parts += [bar(hand + up * .45, hand + up * 4.5, .52, .12, .15, .06, side, flat), bar(hand - up * .55, hand + up * .5, .13, .13, .13, .13, side, flat, 4),
              bar(hand + up * .45 - side * 1.15, hand + up * .45 + side * 1.15, .15, .15, .15, .15, up, flat, 4), ball(hand - up * .62, np.full(3, .20), 16)]
    P, I = join(*parts); P = np.concatenate([P, [hand + up * 6.4]]) - mid      # (the last point only for its measure)
    a = .40; c, s_ = np.cos(a), np.sin(a); P = np.stack([P[:, 0] * c - P[:, 1] * s_, P[:, 1] * c + P[:, 0] * s_, P[:, 2]], -1)      # it climbs
    a = .62; c, s_ = np.cos(a), np.sin(a); P = np.stack([P[:, 0] * c - P[:, 2] * s_, P[:, 1], P[:, 2] * c + P[:, 0] * s_], -1)      # and comes at whoever stands at the gate
    P[:, 1] -= P[:, 1].min(); P = (P * (1.93 / P[:, 1].max()))[:-1]
    leg = (P[:, 0] > .40) & (P[:, 1] < .90) & (P[:, 2] > .05); k = 1.35 * ss(.47, .60, P[:, 0]) * leg; x, y = P[:, 0] - .545, P[:, 1] - .755      # its far foreleg, stretched out like a trunk, bent at the knee
    P[:, 0], P[:, 1] = .545 + x * np.cos(k) + y * np.sin(k), .755 + y * np.cos(k) - x * np.sin(k); P = crisp(P, I, .5)
    # The rider himself half as large again, so that he stands over his horse's head
    seat = np.array([-.19, .74, .03]); w = ss(.74, .98, P[:, 1]) * ss(.02, -.10, P[:, 0] + .18 * ss(1.02, .80, P[:, 1])); P = P + (P - seat) * (.42 * w)[:, None]
    top = np.array([-.172, 1.305, -.112]); a = P[I].mean(1)
    P, I = tidy(P, I[~((a[:, 1] > 1.305) & (np.abs(a[:, 0] + .172) < .15) & (np.abs(a[:, 2] + .112) < .19) & ~((a[:, 0] < -.27) & (a[:, 2] > -.07)))]); P, I = join((P, I), ball(top - [0, .035, 0], np.array([.098, .095, .120])))      # (without the wings on his helmet)
    return rider_dress(P, I, top)


def rider_dress(P, I, top):
    """An iron crown on his brow, and a torn cloak that the gallop blows out behind him."""
    rng = np.random.default_rng(5); parts = [(P, I)]; at = top + [0, -.030, 0]
    for i in range(11):      # the crown: a ring of bent spikes
        a = i * 2 * np.pi / 11; out = np.array([np.cos(a), 0, np.sin(a)]); side = np.array([-np.sin(a), 0, np.cos(a)]); tall = .21 if i % 2 else .12; V = []
        for t in np.linspace(0, 1, 6):
            for e in ((1, 0), (0, 1), (-1, 0), (0, -1)): V.append(at + out * [1, 1, 1.2] * (.094 + .040 * t * t) + np.array([0, t * tall, 0]) + (side * e[0] * .019 + out * e[1] * .009) * (1 - t) ** .8)
        J = [q for r in range(5) for e in range(4) for q in ((r * 4 + e, r * 4 + e + 4, r * 4 + (e + 1) % 4), (r * 4 + (e + 1) % 4, r * 4 + e + 4, r * 4 + (e + 1) % 4 + 4))]
        parts.append((np.array(V), np.array(J)))
    U, T = np.meshgrid(np.linspace(-1, 1, 70), np.linspace(0, 1, 90)); u, t = U.ravel(), T.ravel()      # the cloak
    root = top + [-.06, -.15, .02]; wide = .10 + .24 * t ** .8
    fold = np.sin(u * 9 + t * 3.5) * .030 * t ** .5 + np.sin(u * 17 - t * 5 + 1) * .011 * t ** .5
    X = root[0] - t * .72 - .05 * np.sin(t * 7); Y = root[1] + .05 * np.sin(t * 6.5) - .16 * t + u * wide * .78 + fold * .3; Z = root[2] + .04 + t * .22 + fold + u * wide * .35
    long = 1 - .34 * np.abs(np.sin(u * 7.3 + 1.1)) * (.5 + .5 * np.sin(u * 23)) - .22 * np.abs(u) ** 3
    hole = ss(.55, .9, t) * (np.sin(u * 13 + t * 9) * np.sin(t * 21 - u * 4) > .55)
    V = np.stack([X, Y, Z], -1); n = 70; q = (np.arange(89)[:, None] * n + np.arange(69)).ravel(); q = q[(t[q] < long[q]) & ~(hole[q] > .5)]
    J = np.concatenate([np.stack([q, q + n, q + 1], -1), np.stack([q + 1, q + n, q + n + 1], -1)]); m = len(V)
    parts.append(tidy(np.concatenate([V, V + [.004, .004, -.010]]), np.concatenate([J, J[:, ::-1] + m])))
    return done(*join(*parts))


def fen_toad():
    """Mirefen: what everyone took for an island. It has not opened its eyes for a hundred years, they say, and it is not asleep.
    (Fowler's toad, Model 11, Digital Life.)"""
    P, I = weld(*read(fetch("268e8fe5175e49c38b632329337fd002")))
    T = P[P[:, 1] > .08]; lo, hi = T.min(0), T.max(0); mid = (lo + hi) / 2                                  # the beast alone, without the sand it sat on
    near = (np.hypot(P[:, 0] - mid[0], P[:, 2] - mid[2]) < .60 * max(hi[0] - lo[0], hi[2] - lo[2])) & (P[:, 1] > .045)
    P, I = tidy(P, I[near[I].all(1)]); P = P - [mid[0], .022, mid[2]];
    P = P * [-1, 1, -1]
    P = P / P[:, 1].max()
    Q = crisp(P, I, .3)                                                                                    # its eyes are put in by gate_sights.gd (_wake)
    Q[:, 1] -= .30 * ss(.13, .05, Q[:, 1])                                                                  # its belly goes on down into the mud
    a = .40 * ss(-.55, .35, Q[:, 2]); c, s_ = np.cos(a), np.sin(a); z = Q[:, 2] + .45                          # it bends down over whoever comes: both eyes on them, its mouth open at the water
    Q = np.stack([Q[:, 0], Q[:, 1] * c - z * s_, z * c + Q[:, 1] * s_ - .45], -1)
    return done(Q, I)


def fallen_feathers():
    """Feathers off her wings, longer than a man, lying where they fell: a quill, barbs in their hundreds, splits, a broken end."""
    out = []
    for at, turn, tip, roll, long, wide, cut, seed in (((-.55, .10, -.95), .30, .10, .22, 2.3, .30, 1., 1), ((.62, .02, .75), 2.75, .02, -.16, 1.7, .25, .72, 5), ((.15, .06, .95), -1.9, -.06, .1, .8, .17, .9, 9)):
        rng = np.random.default_rng(seed); n, m = 61, 260
        u, t = np.meshgrid(np.linspace(-1, 1, n), np.linspace(0, cut, m)); a = np.abs(u)
        w = wide * np.where(t < .16, (np.maximum(t, 1e-3) / .16) ** .5, 1) * (1 - np.clip((t - .62) / .38, 0, 1) ** 2.2 * .9)
        slant = t * long - a * w * .9                                                     # the barbs sweep toward the tip
        split = sum(np.exp(-((slant - c * long) / (.012 * long)) ** 2) * ss(1. - d, 1., a) * (u * q > 0) for c, d, q in zip(rng.uniform(.2, .9, 9), rng.uniform(.3, .8, 9), rng.choice([-1, 1], 9)))
        edge = 1 - .16 * np.clip(split, 0, 1) - .03 * np.abs(np.sin(slant * 31)) * (a > .97)
        h = wide * (.30 * (1 - u * u) + .15 * np.exp(-(u * w / (.045 * wide + .004)) ** 2) * (1 - .6 * t)) + .0055 * np.abs(np.sin(slant * 62)) * ss(.05, .16, a) - wide * .10 * np.clip(split, 0, 1) - long * .13 * t * t
        if cut < 1: h -= .05 * wide * (t > cut * .985) * rng.random(n)[None]
        end = t * long + (0 if cut == 1 else 1) * ss(cut * .9, cut, t) * .10 * (np.sin(u * 5 + seed) + .5 * np.sin(u * 13)) * wide * 1.2
        F = np.stack([u * w * edge, h, end], -1).reshape(-1, 3); B = F - [0, wide * .17, 0]; k = np.arange(n * m).reshape(m, n)
        a_, b_, c_, d_ = (x.ravel() for x in (k[:-1, :-1], k[:-1, 1:], k[1:, :-1], k[1:, 1:]))
        J = np.concatenate([np.stack([a_, c_, b_], -1), np.stack([b_, c_, d_], -1), np.stack([a_, b_, c_], -1) + n * m, np.stack([b_, d_, c_], -1) + n * m])
        rim = np.concatenate([k[:, 0], k[-1, 1:], k[-2::-1, -1], k[0, -2:0:-1]]); r = np.roll(rim, -1)
        J = np.concatenate([J, np.stack([rim, r, rim + n * m], -1), np.stack([r, r + n * m, rim + n * m], -1)])
        V = np.concatenate([F, B]); c, s_ = np.cos(roll), np.sin(roll); V = np.stack([V[:, 0] * c - V[:, 1] * s_, V[:, 0] * s_ + V[:, 1] * c, V[:, 2]], -1)
        c, s_ = np.cos(tip), np.sin(tip); V = np.stack([V[:, 0], V[:, 1] * c + V[:, 2] * s_, V[:, 2] * c - V[:, 1] * s_], -1)
        c, s_ = np.cos(turn), np.sin(turn); V = np.stack([V[:, 0] * c + V[:, 2] * s_, V[:, 1], V[:, 2] * c - V[:, 0] * s_], -1) + at
        out.append((V, J))
    return done(*join(*out))


def _column(high, drums, seed, torn):
    """A fluted column out of drums that have slipped on each other, its top broken off."""
    rng = np.random.default_rng(seed); n = 96; rows = drums * 9 + 1; u = np.arange(n) * 2 * np.pi / n; V = []
    off = np.cumsum(rng.normal(0, .035, (drums, 2)), 0); off[0] = 0; lean = rng.normal(0, .02, (drums, 2)); edge = np.convolve(rng.standard_normal(n * 3), np.ones(9) / 9, 'same')[n:2 * n] + .8 * np.sin(u + seed)
    chips = [(rng.uniform(0, 2 * np.pi), rng.uniform(0, high), rng.uniform(.18, .45)) for _ in range(drums * 3)]
    for r in range(rows):
        t = r / (rows - 1); k = min(r // 9, drums - 1); q = (r - k * 9) / 9; y = t * high; R = (1 - .16 * t) * np.ones(n)
        R -= .075 * np.clip(abs(np.sin(u * 10)) ** .6 * -1 + 1, 0, 1) * 0 + .070 * np.cos(u * 10) ** 2                       # twenty flutes
        R -= .085 * np.exp(-(min(q, 1 - q) / .07) ** 2)                                                                     # worn at the joints
        for a, h, w in chips: R -= .22 * np.exp(-(((u - a + np.pi) % (2 * np.pi) - np.pi) / w) ** 2 - ((y - h) / (w * 1.3)) ** 2)
        x = R * np.cos(u) + off[k, 0]; z = R * np.sin(u) + off[k, 1]; yy = y + x * lean[k, 0] + z * lean[k, 1]
        if torn: yy = np.minimum(yy, high * .90 + edge * .55 * torn + .5 * torn * np.cos(u - 1))
        V.append(np.stack([x, yy, z], -1))
    for s_ in (.72, .38, 0.): V.append(np.stack([V[rows - 1][:, 0] * s_ + off[-1, 0] * (1 - s_), V[rows - 1][:, 1] * s_ + (V[rows - 1][:, 1].mean() - .22) * (1 - s_), V[rows - 1][:, 2] * s_ + off[-1, 1] * (1 - s_)], -1))
    V = np.concatenate(V); J = []
    for r in range(rows + 2):
        a = r * n + np.arange(n); b = r * n + (np.arange(n) + 1) % n; J += [np.stack([a, a + n, b], -1), np.stack([b, a + n, b + n], -1)]
    return V, np.concatenate(J)


def _slab(w, h, y):
    c = np.array([[x, yy, z] for yy in (y, y + h) for x, z in ((-w, -w), (w, -w), (w, w), (-w, w))], float)
    return c, np.array([[4, 6, 5], [4, 7, 6], [0, 5, 1], [0, 4, 5], [1, 6, 2], [1, 5, 6], [2, 7, 3], [2, 6, 7], [3, 4, 0], [3, 7, 4]])


def pillar():
    """Sunscar: what still stands of the road that led to the lion."""
    V, J = _column(8.2, 5, 4, 1.); B, K = _slab(1.32, .5, -.5); C, L = _slab(1.15, .25, 0.); P, I = join((V, J), (B, K), (C, L)); return done(P / 4., I)


def pillar_fallen():
    """And what does not: drums lying in a row where the column came down."""
    V, J = _column(7.5, 5, 9, .8); parts = []; rng = np.random.default_rng(2)
    a = V[J].mean(1)[:, 1]
    for k in range(5):
        p, j = tidy(V, J[(a > k * 1.5) & (a <= k * 1.5 + 1.5)]); m = p.mean(0)
        lids = []                                                                                                           # closed at both ends
        for end, up in ((p[:, 1] < m[1] - .6, -1), (p[:, 1] > m[1] + .6, 1)):
            t = np.linspace(0, 2 * np.pi, 33)[:-1]; y = m[1] + up * .70; ring = np.stack([m[0] + .82 * np.cos(t), np.full(32, y), m[2] + .82 * np.sin(t)], -1); q = np.concatenate([ring, [[m[0], y, m[2]]]])
            i = np.arange(32); f = np.stack([i, (i + 1) % 32, np.full(32, 32)], -1); lids.append((q, f[:, ::-1] if up > 0 else f))
        p, j = join((p, j), *lids); p = p - m; b = rng.normal(0, .22); c, s_ = np.cos(b), np.sin(b)
        p = np.stack([p[:, 1], -p[:, 0], p[:, 2]], -1); p = np.stack([p[:, 0] * c - p[:, 2] * s_, p[:, 1] + .62, p[:, 2] * c + p[:, 0] * s_], -1); parts.append((p + [k * 1.95 - 3.9, rng.normal(0, .08), rng.normal(0, .3)], j))
    P, I = join(*parts); return done(P / 4., I)


def crag():
    """Every land: a ridge of weathered rock, four times as long as it is high, to break the smooth slopes round a giant.
    ("Rocks" by rodrigogelmi.)"""
    import fast_simplification
    P, I = weld(*read(fetch("630c92c7ad7343a3b04b187f60965856"))); P = P - [*((P.min(0) + P.max(0)) / 2 * [1, 0, 1])]; P[:, 1] -= np.percentile(P[:, 1], 2); P = P / P[:, 1].max() * [1, 1.9, 1]; P = crisp(P / 2., I, .6) * 2.
    P, I = tidy(P, I[(P[I][:, :, 1] > -.02).all(1)])
    a = np.arctan2(P[:, 2], P[:, 0]); r = np.hypot(P[:, 0], P[:, 2]) / (2.16 * (1 + .09 * np.sin(3 * a + 1) + .05 * np.sin(7 * a) + .03 * np.sin(13 * a + 2)))      # no square corner of the scan is left
    P, I = tidy(P - np.stack([0 * r, 1.7 * ss(.62, 1., r) ** 1.3, 0 * r], -1), I[(r[I] < 1.).all(1)])      # its flanks go on down: it stands on slopes
    P, I = fast_simplification.simplify(P.astype(np.float32), I.astype(np.int32), target_count=26000)
    return done(P.astype(float), I.astype(int))


def keep():
    """Every land: what is left of a tower house, its floors gone, its windows blown out.
    (Lordscairnie, built about 1500, scanned by FUD-UJEP.)"""
    import fast_simplification
    P, I = weld(*read(fetch("5822b33e8e4f447eb136150ee0597f8a"))); P = P - [*((P.min(0) + P.max(0)) / 2 * [1, 0, 1])]; P = P / (P[:, 1].max() - P[:, 1].min()); P[:, 1] -= P[:, 1].max() - 1.
    P, I = tidy(P, I[(P[I][:, :, 1] > .09).all(1)]); P, I = fast_simplification.simplify(P.astype(np.float32), I.astype(np.int32), target_count=26000); P = P.astype(float); P[:, 1] -= .9 * ss(.14, .09, P[:, 1])      # founded deep: it stands on slopes
    return done(P, I.astype(int))


ALL = {"crag": (crag, 26000, 700), "keep": (keep, 26000, 700), "pillar": (pillar, 9000, 260), "pillar_fallen": (pillar_fallen, 9000, 300), "fallen_feathers": (fallen_feathers, 24000, 200), "fen_toad": (fen_toad, 170000, 2600), "sleeper": (sleeper, 400000, 3000), "sand_lion": (sand_lion, 200000, 4200), "fire_horse": (fire_horse, 170000, 3000), "moss_troll": (moss_troll, 170000, 3000), "frost_mammoth": (frost_mammoth, 160000, 4000), "forge_king": (forge_king, 210000, 2600), "weeper": (weeper, 150000, 2600)}
if __name__ == "__main__":
    sys.path.insert(0, '/tmp'); import glb
    from PIL import Image
    P, N, I, cav = ALL[sys.argv[1]][0](); print(len(P), len(I), P.min(0), P.max(0))
    S = [glb.shot(P, I, yaw=y, W=620, H=800) for y in (0, .8)]; W = Image.new('L', (1240, 800)); [W.paste(s, (620 * k, 0)) for k, s in enumerate(S)]; W.save(sys.argv[2])
