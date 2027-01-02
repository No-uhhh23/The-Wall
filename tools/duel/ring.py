"""The floor of the Duel Ring as relief: the great seal (two dragons, one of dark stone and one of pale, going for each
other over the vow stone, each coiled round the floor of its own fighter), and the worn ring and steps round it.

  python ring.py <out dir> [pixels]      seal and ring: height, paint, light, flow (ring.npz), pictures of them

x, z are the game's, the middle of the ring at 0, metres. The fighters stand at z = +5.4 and -5.4 (RingDuel.CIRCLE).
Height 0 is where one walks; nothing stands more than a few centimetres over it.
"""
import sys, numpy as np, numba as nb, cv2
from scipy import ndimage as nd
from dragon import *

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp"; N = int(sys.argv[2]) if len(sys.argv) > 2 else 1024
S = 8.6; STAND = 5.4; PI = np.pi
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def field(shape, size, seed, octaves=1, wrap=False):
    """Soft noise, -1..1; size: how many pixels to a hill."""
    out = np.zeros(shape, np.float32); g = np.random.default_rng(seed); amp = 1.
    for o in range(octaves):
        q = max(size / 2 ** o, 2.); n = [max(int(np.ceil(k / q)), 1) for k in shape]; G = g.uniform(-1, 1, (n[0] + 3, n[1] + (0 if wrap else 3))).astype(np.float32)
        if wrap: G = np.concatenate([G[:, -1:], G, G[:, :2]], 1)
        big = cv2.resize(G, None, fx=q, fy=q if not wrap else q, interpolation=cv2.INTER_CUBIC) if not wrap else cv2.resize(G, (int(round(G.shape[1] * shape[1] / n[1])), int(G.shape[0] * q)), interpolation=cv2.INTER_CUBIC)
        k = int(round(shape[1] / n[1])) if wrap else int(q); out += amp * big[int(q):int(q) + shape[0], k:k + shape[1]]; amp *= .5
    return out / 1.4


@nb.njit(cache=True)
def _near2(C, R, x0, px, D, T, Q):
    n, m = D.shape
    for i in range(len(C) - 1):
        ax, az = C[i, 0], C[i, 1]; bx, bz = C[i + 1, 0] - ax, C[i + 1, 1] - az; L2 = bx * bx + bz * bz + 1e-12; r = R[i]
        j0 = max(0, int((min(ax, ax + bx) - r - x0) / px)); j1 = min(m, int((max(ax, ax + bx) + r - x0) / px) + 2); i0 = max(0, int((min(az, az + bz) - r - x0) / px)); i1 = min(n, int((max(az, az + bz) + r - x0) / px) + 2)
        for a in range(i0, i1):
            z = x0 + (a + .5) * px - az
            for b in range(j0, j1):
                x = x0 + (b + .5) * px - ax; t = min(1., max(0., (x * bx + z * bz) / L2)); dx = x - t * bx; dz = z - t * bz; d = dx * dx + dz * dz
                if d < D[a, b]: D[a, b] = d; T[a, b] = i + t; Q[a, b] = (bx * z - bz * x)      # > 0: to the left hand of the way (its back)


class Ribbon:
    """What lies along a drawn line: run (metres from its start), side (-1 belly .. 1 back), wide."""
    def __init__(s, rows, px, reach=1.35, n=500, more=.03):
        s.C, run = even(np.c_[spline(rows, n)], .01); w = s.C[:, 2]; D = np.full((N, N), 1e9); T = np.zeros((N, N)); Q = np.zeros((N, N)); _near2(s.C[:, :2], w * reach + more, -S, px, D, T, Q)
        s.on = D < 1e8; i = T[s.on]; s.len = run[-1]; s.run = np.interp(i, np.arange(len(run)), run); s.wide = np.interp(i, np.arange(len(run)), w); s.off = np.sqrt(D[s.on]) * np.where(Q[s.on] > 0, -1, 1); s.side = s.off / s.wide; s.R = run
        T_ = np.gradient(s.C[:, :2], axis=0); s.T = T_ / np.linalg.norm(T_, axis=1)[:, None]; s.B = np.stack([-s.T[:, 1], s.T[:, 0]], 1)
        s.back = s.off * 0
    def full(s, v, fill=0.): o = np.full((N, N), fill, np.float32); o[s.on] = v; return o


px = 2 * S / N; X, Z = np.meshgrid((np.arange(N) + .5) * px - S, (np.arange(N) + .5) * px - S); R = np.hypot(X, Z); TH = np.arctan2(Z, X)
M = lambda m: m / px                                                             # metres in pixels


def turned(A): return A[::-1, ::-1]


# ------------------------------------------------------------------ one dragon, lying on its side
def dragon():
    H = np.zeros((N, N), np.float32); kind = np.zeros((N, N), np.uint8); flow = np.zeros((N, N), np.float32)
    P = lambda r, a: (r * np.cos(np.radians(a)), r * np.sin(np.radians(a)))
    rows = [(*P(8.02, 212), .02), (*P(7.98, 198), .07), (*P(7.86, 178), .15), (*P(7.74, 155), .25), (*P(7.66, 128), .36), (*P(7.62, 100), .44), (*P(7.60, 72), .49), (*P(7.56, 46), .51), (*P(7.42, 22), .52), (*P(7.10, 4), .53), (6.55, -1.15, .54), (5.72, -1.86, .55), (4.82, -1.80, .50), (4.15, -1.18, .42), (3.62, -.55, .36), (3.0, -.22, .33), (2.55, -.12, .30)]
    b = Ribbon(rows, px, 1.0, more=.02); L = b.len
    def lay(h, mask, k, fl=None):
        nonlocal H
        up = mask & (h > H); H = np.where(up, h, H); kind[up] = k
        if fl is not None: flow[up] = (fl if np.ndim(fl) == 0 else fl[up])
    # wing first, it lies behind: an arm, four long fingers, skin hung between them
    sh = np.array([5.35, -2.15]); wrist = np.array([5.55, -3.95]); tips = [np.array(q) for q in [(1.95, -2.55), (2.12, -3.98), (2.62, -5.55), (3.62, -6.15), (4.72, -6.20)]]
    hull = [sh]; hub = wrist
    poly = [tuple(sh), (4.1, -2.35), (3.1, -2.10)]
    for i, tp in enumerate(tips):
        poly.append(tuple(tp))
        if i < len(tips) - 1:
            nx = tips[i + 1]; mid = (tp + nx) / 2; mid = mid + (hub - mid) * .24
            for q in np.linspace(.12, .88, 9): e = (1 - q) ** 2 * tp + 2 * q * (1 - q) * (mid * 2 - (tp + nx) / 2) * 1. + q * q * nx; poly.append(tuple(e))
    poly.append(tuple(wrist)); img = np.zeros((N, N), np.uint8); cv2.fillPoly(img, [np.round((np.array(poly) + S) / px * 16).astype(np.int32)], 1, shift=4); inside = img > 0
    edge = nd.distance_transform_edt(inside) * px; skin_ = np.zeros((N, N), np.float32); sag = np.full((N, N), 9., np.float32); bones = []
    for k, tp in enumerate(tips + [np.array([3.1, -2.10])]):
        bow = np.array([-(tp - hub)[1], (tp - hub)[0]]) * (-.07 if k < 5 else .05); m = (hub + tp) / 2 + bow; f = Ribbon([(*hub, .075), (*((hub * 2 + m) / 3), .060), (*m, .050), (*((m + tp * 2) / 3), .034), (*tp, .012)], px, 1.0, more=.75, n=120); bones.append(f); sag = np.minimum(sag, f.full(np.abs(f.off), 9.))
    vein = np.abs(field((N, N), M(.34), 61, 3)); skin_ = .016 + .020 * np.exp(-sag / .10) - .012 * sm(0, .5, sag) + .004 * sm(.10, .0, vein) + .009 * np.sin(np.arctan2(Z - wrist[1], X - wrist[0]) * 46 + 1.5 * field((N, N), M(.5), 62, 2)) * sm(.02, .16, sag) * sm(.3, 1.6, np.hypot(X - wrist[0], Z - wrist[1]))
    skin_ += .010 * sm(.05, .0, edge); lay(np.where(inside, skin_ * sm(0, .012, edge), 0), inside, 3, .55)
    for f in bones: lay(f.full(np.sqrt(np.clip(1 - f.side ** 2, 0, 1)) * (.030 + .38 * f.wide) * (np.abs(f.side) < 1)), f.full(np.abs(f.side) < 1, 0) > 0, 2, .5)
    arm = Ribbon([(*sh, .19), (5.95, -2.85, .15), (*wrist, .11)], px, 1.0); lay(arm.full(np.sqrt(np.clip(1 - arm.side ** 2, 0, 1)) * .075 + .6 * scales(arm.run, arm.side * arm.wide, .11, .10, .012) * (np.abs(arm.side) < .95)), arm.full(np.abs(arm.side) < 1, 0) > 0, 1, .45)
    c = Ribbon([(*wrist, .07), (5.95, -4.15, .05), (6.22, -3.98, .01)], px, 1.0); lay(c.full(np.sqrt(np.clip(1 - c.side ** 2, 0, 1)) * .05), c.full(np.abs(c.side) < 1, 0) > 0, 2, .5)
    # the crest on its back
    m = .9
    while m < L - 1.2:
        i = np.searchsorted(b.R, m); p, w, t, u = b.C[i, :2], b.C[i, 2], b.T[i], b.B[i]; l = .10 + .46 * w; q = p + u * w * .90
        c = Ribbon([(*q, .30 * l + .02), (*(q + u * l * .5 - t * l * .25), .19 * l + .012), (*(q + u * l * .98 - t * l * .85), .006)], px, 1.0, n=40, more=.0); ok = np.abs(c.side) < 1; f = 1 - m / L
        lay(c.full((.018 + .035 * (1 - np.abs(c.side))) * ok), c.full(ok, 0) > 0, 2, .15 + .7 * f); m += .11 + .44 * w
    # the long body: scales down to the belly, plates below
    an = (1 - np.clip(b.side, -1, 1)) * .5 * PI; W = b.wide; size = np.clip(W / .45, .22, 1.1); belly = sm(2.05, 2.25, an)
    s1 = scales(L - b.run, (an - .35) * W * .95, .215, .195, .046); q = b.run / .165; f = q - np.floor(q); plate = .036 * (.2 + .8 * f) * np.clip((1 - f) * 8, 0, 1) ** .7
    round_ = np.sqrt(np.clip(1 - b.side ** 2, 0, 1)); hb = (.012 + .135 * np.minimum(W / .45, 1.1) * round_ + size * np.where(W > .1, s1 * (1 - belly) + plate * belly, 0) * sm(1., .88, np.abs(b.side)) - .010 * np.exp(-((an - 2.15) / .05) ** 2)) * (np.abs(b.side) < 1)
    lay(b.full(hb), b.full(np.abs(b.side) < 1, 0) > 0, 1, b.full(.15 + .7 * (1 - b.run / L)))
    # two legs, with their claws in the stone
    for (a0, a1, a2, a3), k in ((((6.15, -1.1), (5.35, .55), (4.30, .95), (3.35, 1.30)), 1.), (((6.90, 1.9), (5.95, 2.75), (4.95, 2.65), (4.05, 2.95)), .92)):
        for dz, l in ((-.32, .62), (0., .72), (.32, .64), (.62, .36)):
            d = np.array([-np.cos(dz * 1.15 - .15), np.sin(dz * 1.15 + .25)]); o = np.array(a3) + np.array([.05, dz * .22]); c = Ribbon([(*o, .085 * k), (*(o + d * l * .55), .070 * k), (*(o + d * l * .95), .060 * k)], px, 1., n=40, more=0); ok = np.abs(c.side) < 1
            lay(c.full((.02 + .055 * np.sqrt(np.clip(1 - c.side ** 2, 0, 1)) - .008 * (np.sin(c.run * 60) > .6)) * ok), c.full(ok, 0) > 0, 1, .5)
            e = o + d * l * .92; c = Ribbon([(*e, .062 * k), (*(e + d * .17 * k + [0, .03]), .042 * k), (*(e + d * .34 * k + [0, .10]), .005)], px, 1., n=40, more=0); ok = np.abs(c.side) < 1; lay(c.full((.03 + .05 * np.sqrt(np.clip(1 - c.side ** 2, 0, 1))) * ok), c.full(ok, 0) > 0, 2, .5)
        c = Ribbon([(*a0, .34 * k), (*a1, .25 * k), (*a2, .155 * k), (*a3, .135 * k)], px, 1., more=0); ok = np.abs(c.side) < 1
        lay(c.full((.03 + .085 * np.sqrt(np.clip(1 - c.side ** 2, 0, 1)) + scales(c.run, c.side * c.wide, .13, .12, .016) * sm(1, .8, np.abs(c.side))) * ok), c.full(ok, 0) > 0, 1, .45)
    # the head, pressed flat from the same clay as the posts'
    k = 1.95; h = max(px / k * .9, .0045); cl = Clay((-1.2, -.66, -.02), (.78, .62, .44), h); head(cl, gape=.50); I = (cl.D < 0); top = I.shape[2] - 1 - np.argmax(I[:, :, ::-1], axis=2); has = I.any(2)
    ii, jj = np.nonzero(has); t = top[ii, jj]; d0 = cl.D[ii, jj, t]; d1 = cl.D[ii, jj, np.minimum(t + 1, I.shape[2] - 1)]; dep = np.zeros(has.shape, np.float32); dep[ii, jj] = (t + d0 / (d0 - d1 + 1e-9)) * h; K = np.zeros(has.shape, np.uint8); K[ii, jj] = cl.K[ii, jj, t]
    u = (2.62 - X) / k; v = -(Z + .16) / k; ci = (u + 1.2) / h; cj = (v + .66) / h; ins = (ci > 0) & (ci < has.shape[0] - 1) & (cj > 0) & (cj < has.shape[1] - 1)
    dd = nd.map_coordinates(dep, [ci[ins], cj[ins]], order=1); hh = nd.map_coordinates(has.astype(np.float32), [ci[ins], cj[ins]], order=1); kk = K[np.round(ci[ins]).astype(int), np.round(cj[ins]).astype(int)]
    A = np.zeros((N, N), np.float32); G = np.zeros((N, N), bool); KK = np.zeros((N, N), np.uint8); hh = nd.gaussian_filter(nd.map_coordinates(nd.gaussian_filter(has.astype(np.float32), .010 / h), [ci[ins], cj[ins]], order=1), 0); G[ins] = hh > .5; A[ins] = dd; KK[ins] = kk
    low = cv2.GaussianBlur(A, (0, 0), M(.16)); A = .040 + .30 * low + 1.0 * (A - low); A = np.clip(A, .012, None); kk = np.select([KK == HORN, KK == TOOTH, KK == EYE, KK == MOUTH], [2, 4, 5, 6], 1)
    A = np.where(KK == MOUTH, .004 + .25 * A, A); up = G; H = np.where(up, A + .012, H); kind[up] = kk[up]; flow[up] = .12
    return H, kind, flow


def joints(seed, courses, gap=.011):
    """Great fitted slabs in rings round the middle. Returns how deep the joint is, each slab's own number, its tilt."""
    g = np.random.default_rng(seed); J = np.zeros((N, N), np.float32); I = np.zeros((N, N), np.float32); T = np.zeros((N, N), np.float32); wob = field((N, N), M(.5), seed + 1, 3) * .016
    for c in range(len(courses) - 1):
        r0, r1 = courses[c], courses[c + 1]; on = (R >= r0) & (R < r1); n = max(3, int(round(PI * (r0 + r1) / ((r1 - r0) * 1.35)))); a = (np.arange(n) + g.uniform(-.24, .24, n)) / n * 2 * PI - PI + g.uniform(0, .5); a = np.sort((a + PI) % (2 * PI) - PI)
        k = np.searchsorted(a, TH[on]) % n; near = np.minimum(np.abs((TH[on] - a[k] + PI) % (2 * PI) - PI), np.abs((TH[on] - a[k - 1] + PI) % (2 * PI) - PI)) * R[on]; d = np.minimum(near + wob[on], np.minimum(R[on] - r0, r1 - R[on]) + wob[on]); J[on] = d; num = g.uniform(0, 1, n); I[on] = num[k]
        mid = a[k] - .5 * ((a[k] - a[k - 1]) % (2 * PI)); T[on] = (g.normal(0, .012, n)[k] * np.sin((TH[on] - mid) * n * .4) + g.normal(0, .016, n)[k] * ((R[on] - r0) / (r1 - r0) - .5) + g.normal(0, .0055, n)[k])
    return J, I, T


def stroke(rows, cut=None):
    c = Ribbon(rows, px, 1., n=60, more=0); return c.full(np.sqrt(np.clip(1 - c.side ** 2, 0, 1)) if cut is None else cut(c)), c


def crack(a, b, wide, seed, wander=.16):
    g = np.random.default_rng(seed); a, b = np.array(a, float), np.array(b, float); n = max(int(np.linalg.norm(b - a) / .13), 3); t = np.linspace(0, 1, n); nrm = np.array([-(b - a)[1], (b - a)[0]]) / np.linalg.norm(b - a); walk = np.cumsum(g.normal(0, 1, n)); walk -= np.linspace(walk[0], walk[-1], n); off = walk * wander * .45 + g.normal(0, .035, n)
    p = a + (b - a) * t[:, None] + nrm * off[:, None]; w = wide * (np.sin(t * PI) * .6 + .35) * g.uniform(.45, 1.25, n); w[-1] = .002; w[0] = .002 if wide < .03 else w[0]
    c = Ribbon([(p[0][0], p[0][1], w[0]), *[(q[0], q[1], e) for q, e in zip(p[1:], w[1:])]], px, 1., n=n * 2, more=.0); return c, p


RUNES = ["0,0 0,1|0,.75 .5,1|0,.45 .5,.7", "0,0 0,1|0,1 .55,.75|.55,.75 .55,0", "0,0 0,1|0,.8 .45,.55|.45,.55 0,.3", "0,0 0,1|0,1 .5,.7|0,.72 .5,.42", "0,0 0,1|0,1 .5,.8|.5,.8 0,.52|0,.52 .5,0", "0,.5 .5,1|0,.5 .5,0", "0,0 .55,1|0,1 .55,0", "0,0 0,1|0,1 .5,.74|.5,.74 0,.5", "0,0 0,1|.55,0 .55,1|0,.65 .55,.35", "0,0 0,1|-.22,.65 .22,.35", "0,0 0,1", "0,0 0,1|0,1 .3,.78|0,0 -.3,.22", ".25,0 .25,1|.25,.6 0,.95|.25,.6 .5,.95", "0,0 0,1|0,.5 -.3,.85|0,.5 .3,.85", "0,0 0,1|0,1 -.3,.72|0,1 .3,.72", "0,0 0,1|0,1 .45,.78|.45,.78 0,.52|0,.52 .45,.24|.45,.24 0,0", "0,0 0,1|.6,0 .6,1|0,1 .6,.55|.6,1 0,.55", "0,0 0,1|0,1 .42,.68", ".3,1 0,.68|0,.68 .3,.36|.3,.36 .6,.68|.6,.68 .3,1|.3,.36 0,0|.3,.36 .6,0", "0,.1 0,.9|0,.9 .7,.1|.7,.1 .7,.9|.7,.9 0,.1"]


def seal():
    g = np.random.default_rng(12); D, K, F = dragon(); Da, Ka = D, K; D2, K2, F2 = turned(D), turned(K), turned(F); who = np.where(D >= D2, 1, 2); dr = np.maximum(D, D2); K = np.where(who == 1, K, K2); F = np.where(who == 1, F, F2); on = dr > 0
    J, I, T = joints(3, [.82, 2.15, 3.55, 5.0, 6.65, 8.36], .01); wid = np.clip(1 + 1.1 * field((N, N), M(.7), 9, 2), .45, 2.3); Jw = 1 - sm(.004 * wid, .024 * wid, J); H_chip = .020 * sm(.085, .0, J) * sm(.22, .42, field((N, N), M(.16), 10, 3))
    bed = -.034 + T + .004 * field((N, N), M(.9), 4, 4) + .0022 * field((N, N), M(.10), 5, 3); bed = bed - H_chip; H = np.where(on, bed * .35 + dr * .92, bed)
    out = nd.distance_transform_edt(~on) * px; H -= .012 * np.exp(-((out - .03) / .022) ** 2) * (~on)                         # a cut all along its edge
    glow = np.exp(-((out - .030) / .016) ** 2) * (~on) * 1.; flow = F.copy(); idx = nd.distance_transform_edt(~on, return_distances=False, return_indices=True); flow = F[idx[0], idx[1]]; own = who[idx[0], idx[1]] == 2; q = np.hypot(X, Z - STAND) < 1.74; own[q] = False; own[q[::-1, ::-1]] = True; q = (np.abs(X) < .31) & (np.abs(Z) < 3.75); own[q] = Z[q] < 0; np.save(OUT + "/who.npy", own)
    fine = lambda A, a, b: sm(a, b, A)
    groove = cv2.GaussianBlur(dr, (0, 0), M(.018)) - dr; glow = np.maximum(glow, .55 * sm(.0045, .013, groove) * on * ((K == 1) | (K == 3)))      # thin light between the scales
    glow = np.maximum(glow, (K == 5) * 1.6 * 1.); glow = np.maximum(glow, .5 * (K == 6) * sm(.03, .0, dr))
    # ---- the floors of the two
    paint_kind = np.where(on, np.where(who == 1, 1, 2), 0)                              # 0 grey bed, 1 pale, 2 dark, 3 bronze
    for s in (1, -1):
        r = np.hypot(X, Z - s * STAND); a = np.arctan2(X, (Z - s * STAND) * s); f = r < 1.72; on &= ~f; side = 1 if s > 0 else 2
        h = -.004 + .003 * field((N, N), M(.6), 20 + s, 4) + .0016 * field((N, N), M(.08), 22, 3); paint_kind[f] = side
        ringj = np.minimum(np.abs(r - 1.02), np.abs(((a * 10 / (2 * PI)) % 1) - .5) * 2 * PI * r / 10 + np.where((r > 1.02) & (r < 1.42), 0, 9)); h -= .016 * np.exp(-(ringj / .008) ** 2)
        w1, w2 = [(r - 1.22 - q * .088 * np.sin(a * 12)) / .046 for q in (1, -1)]; over = np.cos(a * 12) > 0; b1, b2 = [np.sqrt(np.clip(1 - w ** 2, 0, 1)) for w in (w1, w2)]; near = np.abs(np.sin(a * 12)) < .62
        braid = np.maximum(b1 * np.where(near & ~over & (np.abs(w2) < 1.35), 0, 1), b2 * np.where(near & over & (np.abs(w1) < 1.35), 0, 1)) * .024; b = (r > 1.04) & (r < 1.40); h = np.where(b, h - .012 + braid, h)
        gr = np.exp(-((r - 1.475) / .020) ** 2); h -= .022 * gr; bz = (r > 1.53) & (r < 1.66); h = np.where(bz, .006 + .010 * np.sqrt(np.clip(1 - ((r - 1.595) / .065) ** 2, 0, 1)) + .002 * field((N, N), M(.05), 31, 2), h); paint_kind[bz] = 3; h -= .02 * np.exp(-((r - 1.70) / .016) ** 2)
        sp = 1e9 * np.ones_like(r)
        for k in range(3):                                                                # three claws in a whirl, where the feet go
            q = np.linspace(0, 1, 30); ang = k * 2 * PI / 3 + q * 2.1; rr = .10 + .78 * q; c = Ribbon([(rr_ * np.sin(an_), s * STAND + s * rr_ * np.cos(an_), .020 + .085 * np.sin(PI * min(q_ * 1.05, 1)) ** .8) for q_, an_, rr_ in zip(q, ang, rr)], px, 1., n=80, more=0); cut = c.full(np.sqrt(np.clip(1 - c.side ** 2, 0, 1)) * c.wide); h -= .17 * cut; gr = np.maximum(gr, .5 * sm(.045, .085, cut))
        for sx in (-1, 1):                                                                # ten thousand boots have stood here
            fx, fz = X - sx * .25, (Z - s * STAND) * s + .05 - sx * .13; h -= .016 * np.exp(-((fx - .1 * sx * fz) / .17) ** 2 - (fz / .33) ** 2)
        H = np.where(f, h, H); glow = np.where(f, gr, glow); flow = np.where(f, .02 * r / 1.7, flow); K = np.where(f, 0, K)
        # the line one looks along at the other: small carved points in a shallow channel, from one's feet to the vow
        zz = (Z * s); ch = (np.abs(X) < .30) & (zz > .86) & (zz < 3.70) & ~on; u = sm(.86, 1.0, zz) * sm(3.70, 3.5, zz); pt = zz / .40 - np.floor(zz / .40); arrow = np.abs(np.abs(X) * .9 + (pt - .5) * .40 * .8 - .0); ar = np.exp(-(arrow / .020) ** 2) * (np.abs(X) < .155)
        edge = np.exp(-((np.abs(X) - .225) / .014) ** 2); H = np.where(ch, H - u * (.016 * edge + .020 * ar), H); glow = np.where(ch, np.maximum(ar, edge * .9) * u, glow); flow = np.where(ch, .03 + .07 * (1 - (zz - .86) / 2.9), flow)
    # ---- the vow stone: a slot for the blade that both lay a hand on; rays, runes
    f = R < .84; h = .016 * sm(.80, .74, R) + .002 * field((N, N), M(.3), 41, 4); h -= .020 * np.exp(-((R - .70) / .014) ** 2) + .020 * np.exp(-((R - .43) / .013) ** 2); gr = np.maximum(np.exp(-((R - .70) / .014) ** 2), np.exp(-((R - .43) / .013) ** 2))
    ray = np.abs(((TH * 8 / (2 * PI) + .5) % 1) - .5) * 2 * PI * R / 8; tip_ = np.clip((.40 - R) / .32, 0, 1); rr = (ray < .050 * tip_) & (R > .10); h -= .020 * np.where(rr, 1 - ray / (.050 * tip_ + 1e-6), 0); slot = (np.abs(X) < .15) & (np.abs(Z) < .026); h = np.where(slot, -.09, h); gr = np.maximum(gr, np.where(rr, .55, 0)); gr = np.where(slot, 1.5, gr)
    H = np.where(f, h, H); glow = np.where(f, gr, glow); flow = np.where(f, .10, flow); paint_kind[f] = 3 * ((R[f] > .44) & (R[f] < .69)); K = np.where(f, 0, K)
    for i in range(12):
        a = i / 12 * 2 * PI; rune(RUNES[(i * 7) % 20], lambda x, y: ((.475 + y * .17) * np.cos(a + (x - .25) * .30), (.475 + y * .17) * np.sin(a + (x - .25) * .30)), .011, H, glow)
    H = np.where(on, H, H); joint_on = np.where(R < .84, 0, 1) * (np.hypot(X, np.abs(Z) - STAND) > 1.72); H -= Jw * joint_on * np.where(on, .016, .024); glow *= 1 - .8 * Jw * joint_on
    # a rope of stone closes it
    f = (R > 8.36); tw = (R - 8.48) / .115; rope = .030 * np.sqrt(np.clip(1 - tw ** 2, 0, 1)) * (.72 + .28 * np.abs(np.sin(TH * 62 + tw * 1.3))); H = np.where(f, rope - .018, H); glow = np.where(f, 0, glow); paint_kind[f] = 0; K[f] = 0
    return H, glow, flow, paint_kind, K, I, Jw * joint_on, on


def rune(txt, at, w, H, glow, depth=.016, f=None, v=None):
    for st in txt.split("|"):
        p = [tuple(float(q) for q in e.split(",")) for e in st.split()]; q = np.linspace(0, 1, 8); pts = [at(p[0][0] + (p[1][0] - p[0][0]) * t, p[0][1] + (p[1][1] - p[0][1]) * t) for t in q]
        c = Ribbon([(a, b, w) for a, b in pts], px, 1.3, n=24, more=0); g = c.full(np.exp(-(c.off / (w * .62)) ** 2)); H -= depth * g; np.maximum(glow, g, out=glow)


def scars(H, glow, J, on):
    """What has been fought here. Returns how burnt, how stained, how worn each spot is."""
    g = np.random.default_rng(77); burn = np.zeros((N, N), np.float32); stain = np.zeros((N, N), np.float32); cuts = np.zeros((N, N), np.float32)
    # the blow nobody forgets: the floor split from the vow stone's side to the rim, one lip higher than the other
    c, p = crack((-.95, .95), (-5.7, 6.1), .034, 4, .20); lip = c.full(np.exp(-np.abs(c.off) / .02))
    deep = c.full(sm(1, .5, np.abs(c.side))); big = Ribbon([(a, b, .4) for a, b in p], px, 1., n=200, more=0); off = big.full(big.off); H += .016 * sm(0, .02, off) * np.exp(-np.abs(off) / .30) * (off != 0); H[:] = H - .085 * deep; cuts = np.maximum(cuts, deep); glow[:] = np.maximum(glow * (1 - deep), deep * .9)
    for i in range(3, len(p) - 2, 3):
        d = g.uniform(-1, 1, 2); d /= np.linalg.norm(d); cc, _ = crack(p[i], p[i] + d * g.uniform(.4, 1.3), .010, 50 + i, .10); q = cc.full(sm(1, .4, np.abs(cc.side))); H -= .022 * q; cuts = np.maximum(cuts, q)
    for k, (a, b) in enumerate([((3.3, -7.4), (1.6, -3.4)), ((6.9, 3.6), (4.7, 3.9)), ((-7.2, -2.3), (-3.6, -3.0)), ((1.9, 3.1), (3.9, 6.2)), ((-2.2, -6.9), (-3.9, -4.9)), ((5.2, -5.6), (6.9, -3.6))]):
        cc, _ = crack(a, b, .011, 90 + k, .14); q = cc.full(sm(1, .4, np.abs(cc.side))); H -= .024 * q; cuts = np.maximum(cuts, q)
    for k in range(95):                                                                       # blades that missed: in bunches, where men stood and turned
        r = abs(g.normal(3.3, 1.9)); a = g.uniform(-PI, PI); o = np.array([r * np.cos(a), r * np.sin(a)]); d = g.uniform(0, PI)
        for j in range(g.integers(1, 4)):
            l = g.uniform(.25, .95); dd = d + g.normal(0, .25); q = o + g.normal(0, .16, 2); v = np.array([np.cos(dd), np.sin(dd)]) * l / 2; n_ = np.array([-v[1], v[0]]) * g.uniform(-.2, .2)
            if np.hypot(*q) > 7.9: continue
            c = Ribbon([(*(q - v), .002), (*(q + n_), g.uniform(.006, .013)), (*(q + v), .002)], px, 1., n=30, more=0); w = c.full(np.sqrt(np.clip(1 - c.side ** 2, 0, 1))); H -= .011 * w; cuts = np.maximum(cuts, w * .55)
    for (x, z, r) in [(4.4, 4.9, .55), (-3.2, -1.4, .42), (1.2, -3.0, .30), (-5.9, .9, .36)]:       # where a maul came down
        d = np.hypot(X - x, Z - z); q = d / r * (1 + .18 * field((N, N), M(.25), int(x * 10) + 99, 2)); H -= .030 * np.clip(1 - q, 0, 1) ** .7 * (1 + .5 * field((N, N), M(.07), 7, 2)); cuts = np.maximum(cuts, .6 * sm(1.05, .8, q))
        for j in range(7):
            a = j * .9 + g.uniform(-.2, .2); cc, _ = crack((x + r * .5 * np.cos(a), z + r * .5 * np.sin(a)), (x + r * g.uniform(1.6, 3.) * np.cos(a), z + r * g.uniform(1.6, 3.) * np.sin(a)), .008, 200 + j + int(r * 100), .07); w = cc.full(sm(1, .4, np.abs(cc.side))); H -= .018 * w; cuts = np.maximum(cuts, w)
    for (x, z, r, d) in [(3.1, 3.3, 1.5, .5), (-4.6, -3.3, 1.3, 2.2), (-1.9, 2.2, .9, -.4), (5.9, -1.9, 1.0, 1.5)]:      # dragon fire, or something like it
        u = (X - x) * np.cos(d) + (Z - z) * np.sin(d); v = -(X - x) * np.sin(d) + (Z - z) * np.cos(d); q = np.hypot(u / (r * 1.5), v / r) + .30 * field((N, N), M(.6), int(x * 7) + 300, 4); ray_ = .5 + .5 * np.sin(np.arctan2(v, u) * 23 + 3 * field((N, N), M(.5), int(x * 9) + 320, 2)); burn = np.maximum(burn, sm(1.05, .15, q + .16 * ray_ * np.clip(np.hypot(u / (r * 1.5), v / r), 0, 1)) * (.62 + .30 * field((N, N), M(.10), int(x * 5) + 340, 3)))
    for k in range(16): a = g.uniform(-PI, PI); r = g.uniform(1., 7.5); q = np.hypot(X - r * np.cos(a), Z - r * np.sin(a)) / g.uniform(.10, .45) + .5 * field((N, N), M(.18), 400 + k, 3); stain = np.maximum(stain, sm(1, .7, q) * g.uniform(.4, 1))
    return burn, stain, cuts


def finish(H, glow, flow, kind, K, I, Jw, on, burn, stain, cuts, wrap=False, pxx=None, feet=0.):
    """Weather and paint. Returns normal (x, z), paint (linear-ish sRGB), light."""
    shape = H.shape; q = 1 / (pxx or px); n1 = field(shape, .55 * q, 501, 5, wrap); n2 = field(shape, .16 * q, 502, 4, wrap); n3 = field(shape, .035 * q, 503, 3, wrap); big = field(shape, 2.6 * q, 504, 3, wrap)
    pit = np.clip(field(shape, .028 * q, 505, 2, wrap) - .52, 0, 1); flake = sm(.22, .30, n1 + .35 * n2); raw = 1 - .8 * feet; H = H - (.010 * pit + .0035 * flake) * raw + .0011 * n3 * raw + .0016 * n2
    blur = lambda A, s: cv2.GaussianBlur(A.astype(np.float32), (0, 0), s * q)
    H = H.astype(np.float32); cav = blur(H, .030) - H; cav2 = blur(H, .11) - H; open_ = np.clip(1 - sm(.0, .024, cav) * .60 - sm(.005, .055, cav2) * .45, .16, 1); edge = sm(.002, .010, -cav)
    c = np.empty((*shape, 3), np.float32); BED, PALE, DARK, BRONZE = V(.335, .315, .290), V(.500, .445, .355), V(.140, .147, .172), V(.36, .245, .115)
    for k, col in enumerate((BED, PALE, DARK, BRONZE)): c[kind == k] = col
    c *= (1 + .16 * big + .13 * n1 + .10 * n2 + .07 * n3)[..., None]; c *= (1 + .26 * (I - .5) * (kind != 3))[..., None]; c *= (1 + .05 * np.sin(I * 40))[..., None] * 1 ** 0
    warm = sm(.0, .5, field(shape, .9 * q, 506, 4, wrap)); c *= 1 + warm[..., None] * V(.07, .01, -.07)
    c *= (1 + .13 * feet * (kind != 3))[..., None] if np.ndim(feet) else 1; c[K == 2] = c[K == 2] * 1.18; c[K == 4] = np.clip(c[K == 4] * 1.2, .34, .46); c[(K == 3) & (kind == 2)] *= V(1.25, .95, .9); c[(K == 3) & (kind == 1)] *= V(.66, .58, .52); c[K == 5] = V(.55, .30, .08); c[K == 6] *= V(.55, .42, .40)
    grn = (kind == 3) * sm(.35, .8, sm(.0, .02, cav) + .5 * n1); c = c * (1 - grn[..., None] * .8) + grn[..., None] * .8 * V(.22, .36, .30)
    c += (edge * (.07 + .10 * (kind == 2)) * (kind != 3))[..., None] * V(1., .97, .9)                                 # worn bright where boots and blades go
    dirt = np.clip(sm(.002, .020, cav) * .8 + .9 * Jw, 0, 1) * sm(-.7, .1, n1 + .5 * big + .4); c = c * (1 - .72 * dirt[..., None]) + .72 * dirt[..., None] * V(.150, .115, .080)
    moss = sm(.10, .45, big + .6 * n1 - .15) * np.clip(Jw * 1.1 + sm(.004, .018, cav), 0, 1) * (.35 + .65 * sm(-.2, .3, n2)); c = c * (1 - .85 * moss[..., None]) + .85 * moss[..., None] * (V(.150, .205, .070) * (1 + .5 * n3[..., None])); H = H + .006 * moss
    b_ = np.clip(burn * (1 + .25 * n2), 0, 1); c *= (1 - .56 * b_)[..., None]; ash = np.clip(4 * b_ * (1 - b_), 0, 1) * sm(.1, .6, n2 + n3) * .35; c = c * (1 - ash[..., None]) + ash[..., None] * V(.40, .39, .37); c = c * (1 - .55 * stain[..., None]) + .55 * stain[..., None] * c * V(.62, .36, .30); fresh = cuts * (1 - sm(.3, .7, cuts)) ; c += (.10 * np.clip(cuts, 0, .5))[..., None]; c *= (1 - .6 * sm(.7, 1., cuts))[..., None]
    bare = (K == 3) * sm(.22, .42, n1 + .7 * n2 + .25 * big); c = c * (1 - .75 * bare[..., None]) + .75 * bare[..., None] * BED * (1 + .2 * n2[..., None]) * (.9 + .35 * open_[..., None])
    lich = sm(.52, .60, field(shape, .13 * q, 507, 5, wrap) + .30 * big) * (kind != 3) * np.where(kind == 2, .25, .8) * (1 - burn) * sm(.0, -.3, glow * 0 - .1); c = c * (1 - .5 * lich[..., None]) + .5 * lich[..., None] * V(.56, .57, .44)
    deep = ((kind == 1) | (kind == 2)) * (K > 0); hollow = deep * np.clip(sm(.0, .012, cav) * .55 + sm(.0, .05, cav2) * .5, 0, .85); c = c * (1 - hollow[..., None]) + hollow[..., None] * c * V(.42, .34, .26); c *= (1 + .16 * deep * sm(.0, -.05, cav2))[..., None]      # grime sits low, hands and boots polish what stands proud
    c *= open_[..., None]; gx = nd.sobel(H, 1, mode='wrap' if wrap else 'nearest') / 8 * q; gz = nd.sobel(H, 0) / 8 * q; return H, gx, gz, np.clip(c, 0, 1), np.clip(glow * (1 - .9 * moss), 0, 1.6) / 1.6


def shade(c, gx, gz, glow, power=0.):
    n = np.dstack([-gx * 1.3, np.ones_like(gx), -gz * 1.3]); n /= np.linalg.norm(n, axis=2)[..., None]; l = V(-.55, .62, -.45); l /= np.linalg.norm(l); lit = np.clip((n * l).sum(2), 0, 1); o = c ** 1. * (.35 + .95 * lit[..., None]) + power * (glow ** 1.3)[..., None] * V(1.9, .75, .18); return (np.clip(o, 0, 1)[..., ::-1] ** (1 / 1.25) * 255).astype(np.uint8)


# ------------------------------------------------------------------ the ring and its steps: a quarter, four times round
STEPS = ((11.0, .2), (11.65, .2), (12.3, .2))


def line(P, soft=.022):
    """Evenly along a profile, its corners a little round: how far along, places, normals, where its corners are."""
    P = np.array(P, float); L = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; s = np.linspace(0, L[-1], int(L[-1] / .004)); Q = np.stack([np.interp(s, L, P[:, k]) for k in (0, 1)], 1); Q = nd.gaussian_filter1d(Q, soft / .004, axis=0, mode="nearest"); T = np.gradient(Q, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    return s, Q, np.stack([-T[:, 1], T[:, 0]], 1), L


R0, R1 = S, 13.45; SR, QR, NR, LR = line([(S, 0), (11, 0), (11, .2), (11.65, .2), (11.65, .4), (12.3, .4), (12.3, .6), (R1, .6), (R1 + .06, .25)]); PU, PV = N, int(N * LR[-1] / 17.3)


def ring():
    global px
    v = (np.arange(PV) + .5) / PV * LR[-1]; r = np.interp(v, LR, [S, 11, 11, 11.65, 11.65, 12.3, 12.3, R1, R1]); th = (np.arange(PU) + .5) / PU * PI / 2; RR, TT = np.meshgrid(r, th, indexing="ij"); SS = np.repeat(v[:, None], PU, 1).astype(np.float32); p = 17.3 / PU; f = lambda m, seed, o=1: field((PV, PU), m / p, seed, o, True); g = np.random.default_rng(31)
    J = np.full((PV, PU), 9., np.float32); I = np.zeros((PV, PU), np.float32); T = np.zeros((PV, PU), np.float32); wob = f(.5, 800, 3) * .015
    edges = [0, .96, 1.68, LR[1], LR[3], LR[5], LR[7] - .42, LR[8]]; per = [10, 17, 15, 13, 15, 12, 14]
    for c in range(len(per)):
        on = (SS >= edges[c]) & (SS < edges[c + 1]); n = per[c]; a = np.sort((np.arange(n) + g.uniform(-.27, .27, n) + .5 * (c % 2)) / n % 1) * PI / 2; t = TT[on]; k = np.searchsorted(a, t) % n; dl = lambda q: np.abs((t - q + PI / 4) % (PI / 2) - PI / 4) * RR[on]
        J[on] = np.minimum(np.minimum(dl(a[k]), dl(a[k - 1])), np.minimum(SS[on] - edges[c], edges[c + 1] - SS[on])) + wob[on]; I[on] = g.uniform(0, 1, n)[k]; T[on] = g.normal(0, .013, n)[k] + g.normal(0, .022, n)[k] * ((SS[on] - edges[c]) / (edges[c + 1] - edges[c]) - .5)
    wid = np.clip(1 + 1.1 * f(.7, 820, 2), .45, 2.3); Jw = 1 - sm(.004 * wid, .026 * wid, J); H = T - .022 * sm(.085, .0, J) * sm(.22, .42, f(.16, 821, 3)) + .005 * f(.9, 801, 4) + .0025 * f(.10, 802, 3) - .006; glow = np.zeros((PV, PU), np.float32); kind = np.zeros((PV, PU), int); K = np.zeros((PV, PU), np.uint8); on = np.zeros((PV, PU), bool)
    H *= sm(8.6, 8.66, RR); H -= .018 * sm(8.68, 8.6, RR)
    for c in (2, 4, 6, 7):                                                     # the edges rubbed round by feet, and broken
        e = SS - LR[c]; H -= .012 * np.exp(-((e - .05) / .10) ** 2) + .030 * np.exp(-((e - .01) / .055) ** 2) * sm(.10, .55, f(.33, 803 + c, 3)) + .016 * np.exp(-((e + .05) / .06) ** 2) * sm(.25, .5, f(.12, 833 + c, 2))
    # the band of words: what both swear
    for q in (8.74, 9.44): e = np.exp(-((RR - q) / .016) ** 2); H -= .020 * e; glow = np.maximum(glow, e * .9)
    sunk = sm(8.78, 8.81, RR) * sm(9.40, 9.37, RR); H -= .014 * sunk; kind[(sunk > .5)] = 2
    n = 36; words = g.integers(0, 20, n)
    for i in range(n):
        u0 = (i + .5) / n
        for st in RUNES[words[i]].split("|"):
            a, b = [np.array([float(v) for v in e.split(",")]) for e in st.split()]; c0 = a[0] - .25, b[0] - .25; du = (((TT / (PI / 2) - u0 + .5) % 1) - .5) * PI / 2 * 9.1; dv = RR - 8.90; near = (np.abs(du) < .30) & (dv > -.08) & (dv < .5); x, y = du[near], dv[near]
            A = np.array([c0[0] * .36, a[1] * .38]); B = np.array([c0[1] * .36, b[1] * .38]); D = B - A; t = np.clip(((x - A[0]) * D[0] + (y - A[1]) * D[1]) / (D @ D), 0, 1); d = np.hypot(x - A[0] - t * D[0], y - A[1] - t * D[1]); q = np.exp(-(d / .015) ** 2); H[near] -= .020 * q; glow[near] = np.maximum(glow[near], q)
        if i % 9 == 4: pass
    # from the words up the steps to each dragon
    for a0 in (22.5, 67.5):
        dx = ((TT - np.radians(a0))) * RR; up = sm(9.47, 9.52, RR) * (RR < 13.3); e = np.exp(-((np.abs(dx) - .17) / .016) ** 2) * up; z = (RR - 9.5) / .36; pt = np.abs(np.abs(dx) * .95 + ((z - np.floor(z)) - .35) * .36 * .8); ar = np.exp(-(pt / .019) ** 2) * (np.abs(dx) < .115) * up; q = np.maximum(e, ar); H -= .020 * q; glow = np.maximum(glow, q)
    cuts = np.zeros((PV, PU), np.float32); stain = sm(.25, .8, f(.5, 810, 5)) * .5 * (RR < 11.2); burn = sm(.35, .95, f(1.1, 811, 5)) * .9
    for k in range(46):
        o = np.array([g.uniform(.4, 16.9), g.uniform(8.7, 12.6)]); d = g.uniform(0, PI); l = g.uniform(.2, .8); v = np.array([np.cos(d), np.sin(d)]); x = TT * RR * 1. - o[0] * RR / 11.; y = RR - o[1]; t = np.clip(x * v[0] + y * v[1], -l / 2, l / 2); dd = np.hypot(x - t * v[0], y - t * v[1]); w = g.uniform(.005, .010) * (1 - (2 * t / l) ** 2) + 1e-4; q = np.clip(1 - dd / w, 0, 1); H -= .010 * q; cuts = np.maximum(cuts, q * .55)
    H -= .024 * Jw * (1 - .5 * sunk); glow *= 1 - .8 * Jw
    H, gx, gz, c, glow = finish(H, glow, H * 0, kind, K, I, Jw, on, burn, stain, cuts, True, p, sm(-.5, .5, f(1.5, 822, 3) + .6 * sm(10.4, 9.6, RR)) * .8); gx[:, [0, -1]] = gx[:, [1, -2]]
    for k in (1, 3, 5): c *= (1 - .60 * np.exp(-np.abs(SS - LR[k]) / .09))[..., None]       # dusk where a front meets the tread below
    c *= (1 - .5 * sm(LR[7], LR[8], SS))[..., None]
    for k in (1, 3, 5): q = sm(.006, .030, np.abs(SS - LR[k])); gx *= q; gz *= q       # no glints in the very corner
    return H, gx, gz, c, glow


if __name__ == "__main__":
  import time; t = time.time(); again = "--again" in sys.argv
  if not again:
    H, glow, flow, kind, K, I, Jw, on = seal(); print("seal", round(time.time() - t, 1)); burn, stain, cuts = scars(H, glow, Jw, on)
    trod = np.exp(-((R - 3.2) / 2.3) ** 2) * (.5 + .5 * sm(-.3, .4, field((N, N), M(1.6), 700, 3))) * on; H = H * (1 - .22 * trod)
    H, gx, gz, c, glow = finish(H, glow, flow, kind, K, I, Jw, on, burn, stain, cuts, feet=np.clip(np.exp(-((R - 3.4) / 2.2) ** 2) * (.75 + .5 * field((N, N), M(1.4), 701, 3)), 0, 1)); print("done", round(time.time() - t, 1))
    h, x_, z_, c_, g_ = ring(); cv2.imwrite(OUT + "/ring_day.png", shade(c_, x_, z_, g_)); cv2.imwrite(OUT + "/ring_lit.png", shade(c_ * .25, x_, z_, g_, 1.)); np.savez(OUT + "/ring.npz", H=h, gx=x_.astype(np.float32), gz=z_.astype(np.float32), c=c_, glow=g_.astype(np.float32)); print("ring", round(time.time() - t, 1))
    np.savez(OUT + "/seal.npz", H=H, gx=gx.astype(np.float32), gz=gz.astype(np.float32), c=c, glow=glow.astype(np.float32), flow=flow.astype(np.float32)); cv2.imwrite(OUT + "/seal_day.png", shade(c, gx, gz, glow)); cv2.imwrite(OUT + "/seal_lit.png", shade(c * .25, gx, gz, glow, 1.))
  if 1:
    if again: q = np.load(OUT + "/seal.npz"); H, gx, gz, c, glow, flow = [q[k] for k in ("H", "gx", "gz", "c", "glow", "flow")]; q = np.load(OUT + "/ring.npz"); h, x_, z_, c_, g_ = [q[k] for k in ("H", "gx", "gz", "c", "glow")]
    # ---- for the game
    from PIL import Image
    pic = lambda name, a, qual: Image.fromarray(a).save(OUT + "/" + name + ".webp", quality=qual, method=4, exact=True)
    enc = lambda a, b: np.clip(.5 + .5 * np.vstack([a, b]) / 1.6, 0, 1)      # the lean along x over the lean along z: as two colours of one picture, webp would blur them
    for name, a, b, col, gl in (("seal", gx, gz, c, glow), ("ring", x_, z_, c_, g_)):
        pic(name + "_lean", (enc(a, b) * 255 + .5).astype(np.uint8), 88); pic(name + "_look", (np.dstack([col, gl]) * 255 + .5).astype(np.uint8), 88)
    small = lambda a, s: (np.clip(cv2.resize(cv2.GaussianBlur(a.astype(np.float32), (0, 0), s), (512, 512), interpolation=cv2.INTER_AREA), 0, 1) * 255).astype(np.uint8)
    dark = np.load(OUT + "/who.npy")                                       # whose fire it is: red when it comes, green 1 for the black dragon's
    Image.fromarray(np.dstack([small(flow, 2.), small(dark, 5.), small(flow * 0, 2.)])).save(OUT + "/seal_flow.png")
    def mesh(name, P, N, U, rows, cols, loop):
        i = np.arange(rows - 1)[:, None] * cols + np.arange(cols - 1)[None]; q = np.stack([i, i + cols, i + 1, i + 1, i + cols, i + cols + 1], -1).reshape(-1).astype(np.int32)
        with open(OUT + "/" + name + ".bin", "wb") as o: np.array([len(P), q.size], np.int32).tofile(o); P.astype(np.float32).tofile(o); N.astype(np.float32).tofile(o); U.astype(np.float32).tofile(o); q.tofile(o)
        print(name, q.size // 3, "triangles")
    HB = cv2.GaussianBlur(H, (0, 0), .018 / px); rad = np.r_[np.linspace(0, 8.34, 112), 8.40, 8.48, 8.56, 8.6]; an = np.linspace(0, 2 * PI, 321); RR, AA = np.meshgrid(rad, an, indexing="ij"); x, z = (RR * np.cos(AA)).ravel(), (RR * np.sin(AA)).ravel()
    y = nd.map_coordinates(HB, [(z + S) / px - .5, (x + S) / px - .5], order=1, mode="nearest"); y = np.where(RR.ravel() > 8.59, -.018, y); mesh("seal", np.stack([x, y, z], 1), np.tile([0., 1, 0], (len(x), 1)), np.stack([(x + S) / (2 * S), (z + S) / (2 * S)], 1), len(rad), 321, True)
    hb = cv2.GaussianBlur(h, (0, 0), 3.); rows = np.unique(np.round(np.r_[0, .06, .18, .45, .78, .90, 1.3, 1.7, 2.05, np.concatenate([[LR[k] - .03, LR[k] + .03, LR[k + 1] - .06, LR[k + 1] - .02, LR[k + 1] + .015, LR[k + 1] + .05, LR[k + 1] + .12, LR[k + 1] + .33] for k in (1, 3, 5)]), LR[7] - .4, LR[7] - .06, LR[7] - .01, LR[7] + .04, LR[8]], 4))
    i = np.clip(np.round(rows / SR[-1] * (len(SR) - 1)).astype(int), 0, len(SR) - 1); an = np.linspace(0, 2 * PI, 321); I_, AA = np.meshgrid(np.arange(len(rows)), an, indexing="ij"); I_, AA = I_.ravel(), AA.ravel(); u = AA / (PI / 2); v = rows[I_] / LR[-1]
    d = nd.map_coordinates(np.pad(hb, ((0, 0), (2, 2)), mode="wrap"), [v * PV - .5, (u % 1) * PU - .5 + 2], order=1, mode="nearest"); d = np.where(I_ == 0, -.018, d); q = QR[i][I_] + NR[i][I_] * d[:, None]; n_ = NR[i][I_]; W = lambda r, y: np.stack([r * np.cos(AA), y, r * np.sin(AA)], 1)
    mesh("ring", W(q[:, 0], q[:, 1]), W(n_[:, 0], n_[:, 1]), np.stack([u, v], 1), len(rows), 321, True)
