"""The Duel Ring's dragon, sculpted in Python: one head, one scaled body, used twice. The posts round the ring
are whole dragons cut from one old trunk (post()); the seal in its floor is the same dragon pressed flat (ring.py).

Space here: x ahead (the way it looks), y up, z to its side, metres. Distances are kept in a grid and melted together.
"""
import numpy as np, numba as nb
from scipy import ndimage as nd
from skimage import measure
PI = np.pi
V = lambda *v: np.array(v, float)


def spline(pts, n):
    P = np.asarray(pts, float); k = len(P) - 1; out = np.empty((n, P.shape[1]))
    for j, s in enumerate(np.linspace(0, k, n)):
        i = min(int(s), k - 1); t = s - i; a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, k)]
        out[j] = .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
    return out


def even(C, step):
    """The same path in steps of one length; also the metres run so far."""
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C[:, :3], axis=0), axis=1))]; n = max(int(L[-1] / step), 2); q = np.linspace(0, L[-1], n + 1)
    return np.stack([np.interp(q, L, C[:, j]) for j in range(C.shape[1])], 1), q


@nb.njit(cache=True)
def _near(C, R, lo, h, D, S):
    """For every voxel near the path: how far to it, and where along it."""
    nx, ny, nz = D.shape
    for i in range(len(C) - 1):
        a = C[i]; ab = C[i + 1] - a; L2 = (ab * ab).sum() + 1e-12; m = R[i]
        i0 = max(0, int((min(a[0], a[0] + ab[0]) - m - lo[0]) / h)); i1 = min(nx, int((max(a[0], a[0] + ab[0]) + m - lo[0]) / h) + 2)
        j0 = max(0, int((min(a[1], a[1] + ab[1]) - m - lo[1]) / h)); j1 = min(ny, int((max(a[1], a[1] + ab[1]) + m - lo[1]) / h) + 2)
        k0 = max(0, int((min(a[2], a[2] + ab[2]) - m - lo[2]) / h)); k1 = min(nz, int((max(a[2], a[2] + ab[2]) + m - lo[2]) / h) + 2)
        for x in range(i0, i1):
            px = lo[0] + x * h - a[0]
            for y in range(j0, j1):
                py = lo[1] + y * h - a[1]
                for z in range(k0, k1):
                    pz = lo[2] + z * h - a[2]
                    t = (px * ab[0] + py * ab[1] + pz * ab[2]) / L2; t = min(1., max(0., t))
                    dx = px - t * ab[0]; dy = py - t * ab[1]; dz = pz - t * ab[2]; d = dx * dx + dy * dy + dz * dz
                    if d < D[x, y, z]: D[x, y, z] = d; S[x, y, z] = i + t


class Clay:
    def __init__(s, lo, hi, h):
        s.h = h; s.lo = V(*lo); n = np.ceil((V(*hi) - s.lo) / h).astype(int) + 1; s.D = np.full(n, 1., np.float32); s.K = np.zeros(n, np.uint8)

    def box(s, lo, hi):
        a = np.clip(((np.asarray(lo) - s.lo) / s.h).astype(int), 0, s.D.shape); b = np.clip(np.ceil((np.asarray(hi) - s.lo) / s.h).astype(int) + 1, 0, s.D.shape)
        sl = tuple(slice(i, j) for i, j in zip(a, b)); g = np.meshgrid(*[s.lo[i] + np.arange(a[i], b[i]) * s.h for i in range(3)], indexing='ij', sparse=True)
        return sl, g

    def put(s, sl, d, k=.02, kind=None):
        A = s.D[sl]; d = d.astype(np.float32)
        if kind is not None: s.K[sl] = np.where(d < A, kind, s.K[sl])
        q = np.maximum(k - np.abs(A - d), 0) / max(k, 1e-6); s.D[sl] = np.minimum(A, d) - q * q * k * .25

    def cut(s, sl, d, k=.01, kind=None):
        A = s.D[sl]; d = -d.astype(np.float32)
        if kind is not None: s.K[sl] = np.where((d > A) & (np.abs(d) < .03), kind, s.K[sl])
        q = np.maximum(k - np.abs(A - d), 0) / max(k, 1e-6); s.D[sl] = np.maximum(A, d) + q * q * k * .25

    def ball(s, c, r, k=.03, M=None, kind=None, cut=False, pw=2.):
        c = np.asarray(c, float); r = np.ones(3) * r; m = r.max() * (1. if M is None else 1.) + k + .03; sl, (x, y, z) = s.box(c - m, c + m)
        q = [x - c[0], y - c[1], z - c[2]]
        if M is not None: q = [q[0] * M[i, 0] + q[1] * M[i, 1] + q[2] * M[i, 2] for i in range(3)]
        k0 = (np.abs(q[0] / r[0]) ** pw + np.abs(q[1] / r[1]) ** pw + np.abs(q[2] / r[2]) ** pw) ** (1 / pw)
        d = (k0 - 1) * r.min() * np.where(k0 < 1, 1, np.minimum(1.6, 1))
        (s.cut if cut else s.put)(sl, np.broadcast_to(d, s.D[sl].shape), k, kind)

    def tube(s, rows, k=.02, up=(0, 1, 0), skin=None, kind=None, pw=2., cut=False, step=.012, rings=0., ringed=1.):
        """rows: x y z, half width (across), half height (towards up). skin(run, across, above, angle) -> metres added."""
        C, run = even(spline(rows, max(24, 14 * len(rows))), step); P = C[:, :3]; w = np.maximum(C[:, 3], .0015); t = np.maximum(C[:, 4] if C.shape[1] > 4 else C[:, 3], .0015)
        m = np.maximum(w, t) + k + .035; sl, _ = s.box((P - m[:, None]).min(0), (P + m[:, None]).max(0)); sh = s.D[sl].shape
        D = np.full(sh, 1e9); S = np.zeros(sh); lo = s.lo + np.array([q.start for q in sl]) * s.h; _near(P, m, lo, s.h, D, S)
        at = np.nonzero(D < 1e8); i = S[at]; a = i.astype(int); f = i - a; b = np.minimum(a + 1, len(P) - 1); mix = lambda A: A[a] * (1 - f) + A[b] * f
        p = lo + np.stack(at, 1) * s.h; T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        U = np.asarray(up(run) if callable(up) else np.tile(np.asarray(up, float), (len(P), 1)), float); U = U - T * (U * T).sum(1)[:, None]; U /= np.linalg.norm(U, axis=1)[:, None] + 1e-9; X = np.cross(T, U)
        M3 = lambda A: np.stack([mix(A[:, j]) for j in range(3)], 1); q = p - M3(P); u = (q * M3(U)).sum(1); x = (q * M3(X)).sum(1); W, H = mix(w), mix(t)
        al = np.maximum(np.linalg.norm(q, axis=1) ** 2 - u * u - x * x, 0) ** .5
        k0 = (np.abs(x / W) ** pw + np.abs(u / H) ** pw) ** (1 / pw); e = np.minimum(W, H); d = np.where(al > .004, np.hypot(np.maximum((k0 - 1) * e, 0), al), (k0 - 1) * e)
        R = mix(run)
        if rings: d = d - rings * e * (np.abs(np.sin(R * 62. / ringed)) - .5)
        if skin is not None: d = d - skin(R, x / W, u / H, np.arctan2(x / W, u / H), W)
        o = np.full(sh, 1., np.float32); o[at] = d; (s.cut if cut else s.put)(sl, o, k, kind)

    def mesh(s):
        v, f, n, _ = measure.marching_cubes(np.pad(s.D, 1, constant_values=1.), 0.)
        K = s.K[tuple(np.clip(np.round(v - 1).astype(int), 0, np.array(s.D.shape) - 1).T)]
        v = (v - 1) * s.h + s.lo; a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
        return v, (f if (np.cross(a, b) * c).sum() > 0 else f[:, ::-1]), K      # the right side out


def scales(run, turn, long, wide, high):
    """Lapping scales, each thickest at its free end, every one a little different. run, turn in metres; the free ends point to less run."""
    best = np.zeros_like(run); r = run / long
    for di in (0, 1):
        i = np.floor(r) + di
        for dj in (0, 1):
            j = np.floor(turn / wide + .5 * (i % 2)) + dj; c = (j - .5 * (i % 2)) * wide; rnd = np.sin(i * 127.1 + j * 311.7) * 43758.5453; rnd -= np.floor(rnd)
            a = (i + .35 - r) / 1.55 + .05 * (rnd - .5); b = np.abs(turn - c) / (wide * .60)             # a: 0 under the next one .. 1 at its tip
            tip = a + .62 * b ** 1.9; ok = (b < 1) & (a > -.3) & (tip < 1)
            h = (.30 + .70 * np.clip(a, 0, 1)) * np.clip((1 - tip) * 9, 0, 1) ** .6 * (1 - .28 * b * b) + .13 * np.exp(-(b * 5) ** 2) * (a > .1)
            best = np.maximum(best, np.where(ok, h * (.85 + .3 * rnd), 0))
    return best * high


SKIN, HORN, TOOTH, EYE, MOUTH, WOOD, STONE = 1, 2, 3, 4, 5, 6, 7


def head(c, at=lambda p: np.asarray(p, float), s=1., gape=.55, fine=1.):
    """Its head: origin at the skull, nose ahead. `at` lays a point of the head in the clay; s is its size."""
    M = np.stack([(at(V(*e)) - at(V(0, 0, 0))) / s for e in np.eye(3)])
    up = M[1]; R = lambda rows: [[*at(V(*r[:3]) * s), *[q * s for q in r[3:]]] for r in rows]
    B = lambda p, r, k=.03, tip=0., **o: c.ball(at(V(*p) * s), np.ones(3) * r * s, k * s, (turnz(tip) @ M), **o)
    T = lambda rows, k=.02, **o: c.tube(R(rows), k * s, up=o.pop('up', up), **o)
    two = lambda f: (f(1.), f(-1.))
    pebble = lambda hi, size: (lambda run, x, u, a, W: scales(run, a * W, size * s, size * .9 * s, hi * s))
    # ---- skull and muzzle
    B((-.10, .045, 0), (.25, .165, .165), kind=SKIN); B((-.27, .02, 0), (.20, .15, .15), .06, kind=SKIN)
    T([(-.02, .05, 0, .155, .125), (.16, .065, 0, .135, .105), (.34, .035, 0, .105, .078), (.50, .012, 0, .092, .066), (.605, -.01, 0, .070, .052)], .05, pw=2.7, kind=SKIN, skin=pebble(.010, .062))
    B((.575, .035, 0), (.075, .052, .085), .04, kind=SKIN)
    T([(.02, .185, 0, .022, .026), (.18, .172, 0, .020, .026), (.34, .118, 0, .018, .024), (.50, .083, 0, .016, .020), (.56, .09, 0, .012, .03)], .025, kind=SKIN, rings=.5)
    for q, h in ((.60, .075), (.545, .05), (.49, .035)): T([(q - .03, .07, 0, .016, .016), (q - .035, .07 + h * .7, 0, .011, .012), (q - .07, .07 + h * 1.25, 0, .003, .003)], .012, kind=HORN)
    T([(-.40, .03, 0, .135, .135), (-.25, .05, 0, .150, .140), (-.08, .07, 0, .150, .135), (.02, .07, 0, .12, .11)], .03, kind=SKIN, skin=pebble(.013, .075))
    def side(z):
        Z = lambda rows: [(r[0], r[1], r[2] * z, *r[3:]) for r in rows]
        B((-.05, -.035, .115 * z), (.15, .10, .065), .05, kind=SKIN)                                                             # cheek
        B((.595, .055, .056 * z), (.045, .034, .030), .03, kind=SKIN); B((.618, .060, .066 * z), (.022, .014, .018), .008, cut=True, kind=MOUTH, tip=-.5)
        T(Z([(.47, .05, .085, .014, .016), (.38, .085, .098, .018, .02), (.27, .10, .115, .016, .018), (.2, .085, .13, .008, .01)]), .03, kind=SKIN)       # the fold behind the nostril
        # brow: a heavy overhang, low in front
        T(Z([(.27, .085, .095, .018, .016), (.19, .135, .125, .036, .030), (.08, .185, .150, .046, .036), (-.05, .205, .160, .044, .038), (-.17, .19, .165, .03, .03)]), .03, kind=SKIN, rings=.22)
        for q, y, zz, h in ((.16, .165, .135, .05), (.07, .205, .155, .075), (-.03, .225, .165, .10), (-.13, .215, .17, .12)):
            T(Z([(q, y - .02, zz, .019, .019), (q - h * .55, y + h * .42, zz + h * .28, .012, .012), (q - h * 1.35, y + h * .62, zz + h * .46, .002, .002)]), .014, kind=HORN)
        B((.125, .100, .140 * z), (.072, .044, .050), .018, cut=True, tip=-.30); B((.118, .100, .118 * z), (.046, .040, .038), .004, kind=EYE)
        T(Z([(.20, .085, .118, .010, .011), (.13, .055, .150, .014, .013), (.05, .068, .158, .014, .013), (.02, .10, .155, .009, .009)]), .014, kind=SKIN)
        B((.143, .104, .153 * z), (.008, .030, .012), .003, cut=True, kind=MOUTH)                                            # a slit of a pupil
        # lips, a little wave in them, drawn back
        T(Z([(.60, -.045, .040, .018, .018), (.52, -.040, .082, .021, .022), (.40, -.055, .098, .020, .022), (.26, -.040, .122, .020, .022), (.12, -.055, .142, .020, .022), (-.02, -.085, .150, .020, .022), (-.10, -.12, .14, .016, .02)]), .018, kind=SKIN)
        # horns: two great ones, a smaller pair under them, spines at the corner of the jaw
        T(Z([(-.16, .15, .105, .070, .066), (-.33, .255, .165, .062, .058), (-.55, .300, .215, .050, .047), (-.78, .285, .225, .036, .034), (-.97, .33, .200, .021, .020), (-1.08, .43, .17, .004, .004)]), .03, kind=HORN, rings=.20, ringed=s * 1.15)
        T(Z([(-.20, .055, .150, .042, .042), (-.36, .075, .225, .034, .033), (-.54, .065, .275, .022, .021), (-.69, .10, .285, .004, .004)]), .025, kind=HORN, rings=.18, ringed=s)
        for q, y, l, dn in ((-.13, -.075, .27, -.10), (-.10, -.135, .22, -.15), (-.03, -.19, .15, -.14)):
            T(Z([(q, y, .125, .028, .016), (q - l * .5, y + dn * .35, .185, .021, .012), (q - l, y + dn * .55 + .03, .215, .003, .003)]), .018, kind=HORN)
    two(side)
    # ---- the lower jaw, swung open at its hinge
    hx, hy = -.07, -.075; ca, sa = np.cos(gape), np.sin(gape)
    J = lambda p: (hx + (p[0] - hx) * ca + (p[1] - hy) * sa, hy - (p[0] - hx) * sa + (p[1] - hy) * ca, p[2])
    JR = lambda rows: [(*J(r[:3]), *r[3:]) for r in rows]; jup = M.T @ V(sa, ca, 0) if False else (sa * M[0] + ca * M[1])
    T(JR([(-.10, -.115, 0, .125, .055), (.08, -.125, 0, .118, .050), (.26, -.122, 0, .092, .042), (.42, -.112, 0, .072, .038), (.52, -.095, 0, .050, .034)]), .045, pw=2.6, kind=SKIN, up=jup, skin=pebble(.009, .060))
    T(JR([(.02, -.075, 0, .088, .030), (.22, -.080, 0, .068, .030), (.40, -.074, 0, .048, .024), (.47, -.065, 0, .03, .016)]), .012, pw=2.6, kind=MOUTH, up=jup, cut=True)
    T([(-.18, -.05, 0, .07, .05), (-.02, -.085, 0, .085, .045), (.14, -.075 - .10 * gape, 0, .08, .05 + .05 * gape), (.34, -.07 - .22 * gape, 0, .055, .035)], .015, kind=MOUTH, cut=True)
    T([*JR([(-.04, -.085, 0, .050, .020), (.14, -.080, 0, .050, .019), (.28, -.055, 0, .043, .015)]), (.385, -.175 - .18 * (gape - .55), 0, .030, .010), (.47, -.17 - .18 * (gape - .55), 0, .006, .004)], .012, kind=MOUTH, up=jup)                          # the tongue
    def jaw(z):
        Z = lambda rows: [(r[0], r[1], r[2] * z, *r[3:]) for r in JR(rows)]
        T(Z([(.535, -.070, .018, .016, .018), (.48, -.066, .055, .019, .021), (.34, -.082, .080, .018, .021), (.18, -.082, .104, .019, .022), (.02, -.095, .124, .019, .022)]), .015, kind=SKIN)
        B((-.055, -.135, .105 * z), (.10, .095, .052), .05, kind=SKIN)
        for q, h in ((.47, .07), (.36, .085), (.24, .07)): T(Z([(q, -.135, .035, .018, .014), (q - .03, -.135 - h * .6, .045, .012, .010), (q - .085, -.135 - h, .05, .002, .002)]), .014, kind=HORN)
        for n, (q, zz, h) in enumerate(((.505, .040, .085), (.455, .062, .055), (.40, .073, .048), (.345, .080, .060), (.285, .088, .045), (.225, .097, .052), (.165, .105, .040), (.11, .112, .034))):
            T(Z([(q, -.072, zz, .0185, .0185), (q - .004, -.072 + h * .5, zz + .004, .0125, .0125), (q - .018, -.072 + h, zz - .002, .0015, .0015)]), .006, kind=TOOTH)
    two(jaw)
    def teeth(z):
        for q, y, zz, h in ((.585, -.050, .050, .07), (.535, -.050, .078, .125), (.475, -.055, .090, .060), (.42, -.060, .096, .052), (.365, -.060, .103, .078), (.305, -.055, .112, .052), (.245, -.050, .120, .060), (.185, -.055, .130, .046), (.125, -.065, .137, .040)):
            T([(q, y + .005, zz * z, .0205, .0205), (q + .002, y - h * .55, (zz + .004) * z, .0140, .0140), (q - .020, y - h, (zz - .004) * z, .0015, .0015)], .006, kind=TOOTH)
    two(teeth)


def turnz(a): return np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1.]])


def post(h=.009, turn=0., gape=.62, hurt=False, fallen=False):
    """One old trunk, its foot still in its bark. A dragon is cut out of it: the tail winds up round the wood, the body
    frees itself at the top, and the neck bends out over the ring. Stands on y = 0, looks along x."""
    c = Clay((-1.5, -1.02, -.84), (1.75, 4.25, .84), h); g = np.random.default_rng(5)
    # ---- the stone it is let into: eight sides, a moulding, a band of knots between two lines
    sl, (x, y, z) = c.box((-.83, -1.02, -.83), (.83, .12, .83)); a = np.arctan2(z, x); oct_ = np.hypot(x, z) * np.cos((a + PI / 8) % (PI / 4) - PI / 8); wob = .008 * np.sin(x * 9 + y * 5) * np.sin(z * 8 - y * 7) + .004 * np.sin(x * 31 + z * 17) * np.sin(y * 29)
    half = .655 + .055 * np.clip((y + .10) / .03, 0, 1) * (y < .0) + .050 * np.clip((-.68 - y) / .05, 0, 1) - .03 * np.clip((y + .03) / .03, 0, 1); face = np.abs((a + PI / 8) % (PI / 4) - PI / 8); along = np.tan((a + PI / 8) % (PI / 4) - PI / 8) * oct_
    band = (y > -.56) & (y < -.20); kn = np.minimum(np.abs((y + .38) - .085 * np.sin(along * 23.2)), np.abs((y + .38) + .085 * np.sin(along * 23.2))); half = half - band * .030 + band * .030 * np.clip((.034 - kn) / .012, 0, 1) - .018 * np.exp(-((y + .60) / .010) ** 2) - .018 * np.exp(-((y + .16) / .010) ** 2)
    chip = .05 * np.clip(np.sin(a * 5 + 1) * np.sin(a * 11 + 4) - .45, 0, 1) * np.exp(-((y + .02) / .09) ** 2)
    c.put(sl, np.maximum(oct_ - half - wob + chip, y + .0 - wob) * .9, .001, STONE); c.cut(sl, np.maximum(np.hypot(x, z) - .60, -.035 - y) * 1., .01, STONE)
    sl, (x, y, z) = c.box((-1.0, -.25, -.79), (1.0, 2.30, .79)); a = np.arctan2(z, x); r = np.hypot(x - .03 * np.sin(y * 1.3), z - .03 * np.cos(y * 1.7))
    roots = .5 + .5 * np.cos(a * 6 + .8 * np.sin(a * 2 + 1)); R = .40 - .030 * y + .10 * np.exp(-np.maximum(y, 0) / .24) * (.45 + .9 * roots) + .012 * np.sin(a * 3 + y) + .008 * np.sin(a * 7 + 2 * y)
    barky = 1 / (1 + np.exp((y - .52 - .13 * np.sin(a * 2 + .7) - .05 * np.sin(a * 5)) * 60)); fur = np.abs(np.sin(a * 13 + 1.1 * np.sin(y * 7 + a * 3) + .6 * np.sin(y * 17)))
    R = R + barky * (.022 + .030 * (fur ** .6 - .5))
    for k in range(7):                                                     # the long checks a drying trunk splits into
        a0, y0, l = g.uniform(-3.1, 3.1), g.uniform(.7, 1.9), g.uniform(.3, .75); off = np.angle(np.exp(1j * (a - a0 - .10 * np.sin(y * 6 + k)))) * R
        R = R - .045 * np.exp(-(off / .013) ** 2) * np.clip(1 - ((y - y0) / l) ** 2, 0, 1) * (1 - barky)
    top = 2.06 + .10 * np.sin(a * 2 + 1) * np.minimum(r / .3, 1) + .05 * np.sin(x * 23) * np.sin(z * 19)
    c.put(sl, np.maximum((r - R) * .8, (y - top) * .7), .001, WOOD)
    # ---- the body: up round the trunk, then free
    n = 46; t = np.linspace(0, 1, n); wind = -2 * np.pi * 1.62 * (1 - t) + np.pi; rad = .40 + .055 * np.minimum(t * 3, 1) - .02 * t; rows = []
    for i in range(n):
        w = np.interp(t[i], [0, .12, .5, 1], [.022, .075, .150, .185]); q = rad[i] + w * .25
        rows.append((np.cos(wind[i]) * q, .36 + 1.62 * t[i] ** 1.05, np.sin(wind[i]) * q, w, w * .92))
    e = rows[-1]; rows = rows[:-1] + [(-.38, 2.10, -.10, .200, .195), (-.34, 2.36, -.04, .215, .215), (-.33, 2.62, 0, .215, .215), (-.36, 2.88, 0, .200, .205), (-.30, 3.14, 0, .180, .190), (-.10, 3.33, 0, .165, .175), (.12, 3.37, 0, .155, .160), (.27, 3.31, 0, .15, .15)]
    C = spline(rows, 400)
    P, run = even(C, .012); Tn = np.gradient(P[:, :3], axis=0); Tn /= np.linalg.norm(Tn, axis=1)[:, None]
    wrap = np.clip((2.25 - P[:, 1]) / .45, 0, 1); free = V(-1, .25, 0)      # its back: away from the trunk while it winds, backwards once it is free
    rim = np.stack([P[:, 0], 0 * P[:, 0] + .35, P[:, 2]], 1); rim /= np.linalg.norm(rim, axis=1)[:, None]
    bend = np.stack([-Tn[:, 1], Tn[:, 0], 0 * run], 1); back = rim * wrap[:, None] + (bend + .0 * free) * (1 - wrap)[:, None]
    for q in range(40): back[1:-1] = (back[:-2] + back[1:-1] * 2 + back[2:]) / 4
    U = back - Tn * (back * Tn).sum(1)[:, None]; U /= np.linalg.norm(U, axis=1)[:, None]
    L = run[-1]
    def hide(R_, x_, u_, an, W):
        size = np.clip(W / .2, .25, 1.05); belly = np.exp(-((np.abs(an) - np.pi) / .62) ** 6)
        s1 = scales(L - R_, an * W, .115, .105, .046)
        q = R_ / .088; f = q - np.floor(q); plate = .020 * (.25 + .75 * f) * np.clip((1 - f) * 9, 0, 1) ** .7 + .004 * np.cos(an * 3)
        return size * (s1 * (1 - belly) + plate * belly)
    c.tube(rows, .030, up=lambda r_: np.stack([np.interp(r_, run, U[:, j]) for j in range(3)], 1), skin=hide, kind=SKIN)
    # ---- the crest along its back
    at = lambda m: (np.array([np.interp(m, run, P[:, j]) for j in range(3)]), np.array([np.interp(m, run, U[:, j]) for j in range(3)]), np.array([np.interp(m, run, Tn[:, j]) for j in range(3)]), np.interp(m, run, P[:, 3]))
    m = .55
    while m < L - .16:
        p, u, tt, w = at(m); big = np.interp(m, [.55, 2.2, L - 1.3, L - .5, L], [.05, .12, .20, .22, .12]); q = p + u * w * .80
        c.tube([(*q, .020 + .05 * big, .24 * big), (*(q + u * big * .55 - tt * big * .30), .012 + .03 * big, .15 * big), (*(q + u * big * 1.02 - tt * big * .85), .003, .004)], .018, up=tt, kind=HORN)
        m += .085 + .33 * big
    # ---- its arms: they hold on to the wood
    for s in (-1, 1):
        z0 = .17 * s; W_ = [(-.27, 2.26, z0 * 1.1, .100, .115), (-.13, 2.27, s * .285, .112, .118), (.02, 2.23, s * .345, .080, .082), (.17, 2.17, s * .365, .082, .086), (.27, 2.08, s * .325, .070, .074), (.36, 1.97, s * .27, .050, .054), (.40, 1.86, s * .23, .066, .052)]
        c.tube(W_, .05, up=(-.3, 1, 0), kind=SKIN, skin=lambda R_, x_, u_, an, W: scales(R_, an * W, .085, .078, .034) * np.clip(u_ + 1.1, 0, 1))
        c.tube([(.13, 2.20, s * .42, .034, .034), (.06, 2.25, s * .49, .022, .022), (-.04, 2.33, s * .535, .003, .003)], .03, kind=HORN)                # a spur at the elbow
        for k, (dz, l) in enumerate(((-.085, .22), (-.005, .26), (.075, .21))):
            f = [(.395, 1.87, s * (.23 + dz * .5), .034, .036), (.445, 1.79, s * (.23 + dz), .034, .036), (.43, 1.70 - l * .1, s * (.23 + dz * 1.25), .028, .030), (.405, 1.64 - l * .3, s * (.23 + dz * 1.3), .024, .026)]
            c.tube(f, .018, up=(1, 0, 0), kind=SKIN, rings=.16, ringed=1.6); e = f[-1]
            c.tube([(e[0] + .012, e[1] + .02, e[2], .024, .028), (e[0] + .040, e[1] - .06, e[2], .018, .022), (e[0] - .030, e[1] - .155, e[2], .003, .003)], .006, up=(1, 0, 0), kind=HORN)
    # ---- the head, tipped down at whoever stands there
    tip = -.30; M = turnz(tip).T @ np.eye(3); yaw = np.array([[np.cos(turn), 0, -np.sin(turn)], [0, 1, 0], [np.sin(turn), 0, np.cos(turn)]]); o = V(.50, 3.27, 0)
    head(c, lambda p: o + yaw @ (turnz(tip).T @ np.asarray(p, float)), 1.12, gape)
    if fallen:                                                             # its neck is broken through: what is above lies beside it (post.py lays it there)
        sl, (x, y, z) = c.box((-1.4, 2.5, -.84), (1.7, 4.2, .84)); w = y - 2.88 - .10 * x - .030 * np.sin(x * 31 + 2 * np.sin(z * 19)) - .030 * np.sin(z * 37 + x * 11) - .012 * np.sin(x * 83) * np.sin(z * 71); c.cut(sl, np.maximum(np.abs(w) * .7 - .022, x - .12), .002, WOOD)
        c.ball((-.35, 2.80, 0), (.10, .14, .10), .01, kind=MOUTH, cut=True)
    if hurt:                                                               # one horn snapped off, a bite out of its crest, a split down the neck
        R_ = lambda p: o + yaw @ (turnz(tip).T @ (V(*p) * 1.12)); sl, (x, y, z) = c.box((-1.4, 2.9, -.84), (1.7, 4.2, .84)); at_ = R_((-.52, .30, .215)); d_ = R_((-1., .30, .215)) - at_; d_ /= np.linalg.norm(d_); w = (x - at_[0]) * d_[0] + (y - at_[1]) * d_[1] + (z - at_[2]) * d_[2]; side_ = (z - o[2]) - .07; c.cut(sl, np.maximum(-w + .02 * np.sin(y * 90) + .015 * np.sin(z * 120), -side_), .004, WOOD)
        for q, r in (((-.50, 2.95, .05), .12), ((-.52, 2.55, -.06), .10), ((.28, 2.05, .38), .05)): c.ball(q, np.ones(3) * r, .01, kind=WOOD, cut=True)
        c.tube([(-.42, 2.45, .17, .010, .05), (-.24, 2.80, .215, .016, .07), (-.20, 3.05, .19, .010, .05)], .004, up=(0, 0, 1), cut=True, kind=WOOD)
    return c
