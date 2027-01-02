"""The stands of the Duel Ring and the low kerb between its dragons: one stone skin for both.

  python stand.py <out dir>      stand_look, stand_lean .webp, stand.bin, kerb.bin; 40 s

The skin runs 18.7 m along (u, twice along a bank of seats) and up, over and down the other side across (v): the seats in
the upper part, the kerb, a serpent's back worn by elbows, in the lower.
"""
import sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/duel"; sys.argv = [sys.argv[0], OUT, "256"]
from ring import *
from PIL import Image

LONG, PU, VS, VK, GAP = 18.7, 4096, 1670, 350, 14; p = LONG / PU; R_SEAT, R_KERB = 17.0, 13.0
SEAT = [(14.80, -.15), (14.80, .45), (16.25, .45), (16.25, .90), (17.70, .90), (17.70, 1.35), (18.75, 1.35), (18.75, 1.70), (19.15, 1.70), (19.22, -.30)]
a = np.linspace(0, PI, 15); KERB = [(12.74, -.10)] + [(13 - .26 * np.sign(np.cos(t)) * abs(np.cos(t)) ** .75, .10 + .36 * np.sin(t) ** .8) for t in a] + [(13.26, -.10)]


sS, QS, NS, LS = line(SEAT); sK, QK, NK, LK = line(KERB, .012)


def blocks(shape, edges, per, seed, w):
    """Courses of stones, v between edges, per[i] stones to a length: how near the joint, each stone's number, its lean."""
    g = np.random.default_rng(seed); J = np.full(shape, 9., np.float32); I = np.zeros(shape, np.float32); T = np.zeros(shape, np.float32); v = V_[:, None] + 0 * U_[None]; u = U_[None] + 0 * V_[:, None]; wob = field(shape, .45 / p, seed + 1, 3, True) * .014
    for c, n in enumerate(per):
        on = (v >= edges[c]) & (v < edges[c + 1]); a = np.sort((np.arange(n) + g.uniform(-.3, .3, n) + .5 * (c % 2)) / n % 1) * LONG; t = u[on]; k = np.searchsorted(a, t) % n; dl = lambda q: np.abs((t - q + LONG / 2) % LONG - LONG / 2)
        J[on] = np.minimum(np.minimum(dl(a[k]), dl(a[k - 1])), np.minimum(v[on] - edges[c], edges[c + 1] - v[on])) + wob[on]; I[on] = g.uniform(0, 1, n)[k]; m = dl(a[k]) / (LONG / n); T[on] = g.normal(0, w, n)[k] + g.normal(0, w, n)[k] * (m - .5)
    return J, I, T


U_ = (np.arange(PU) + .5) * p
# ---------------------------------------------------------------- the seats
V_ = (np.arange(VS) + .5) / VS * LS[-1]; sh = (VS, PU); v = V_[:, None]; u = U_[None]; g = np.random.default_rng(8); f = lambda m, seed, o=1: field(sh, m / p, seed, o, True)
J, I, T = blocks(sh, [LS[0], LS[2], LS[4], LS[6], LS[9] - 1.25, LS[9] - .62, LS[9]], [14, 13, 15, 19, 16, 13], 61, .009); Jw = 1 - sm(.004, .034, J)
H = T + .006 * f(.9, 62, 4) + .003 * f(.10, 63, 3); glow = np.zeros(sh, np.float32); kind = np.zeros(sh, int); K = np.zeros(sh, np.uint8)
for c in (1, 3, 5): H -= .026 * np.exp(-((v - LS[c] - .01) / .05) ** 2) * sm(.15, .6, f(.35, 64 + c, 3)) + .012 * np.exp(-((v - LS[c] - .05) / .10) ** 2)      # edges rubbed round and broken
for c, n in ((1, 15), (3, 13), (5, 9)):                                       # where people have sat since before the Wall had a name
    for k in range(n): x = g.uniform(0, LONG); d = (u - x + LONG / 2) % LONG - LONG / 2; H -= g.uniform(.012, .030) * np.exp(-(d / g.uniform(.24, .34)) ** 2 - ((v - LS[c] - .36) / .30) ** 2)
# the lowest front: two cords woven together, in a sunk panel between lines the fire can take
q = v - .375; pan = sm(.165, .150, np.abs(q)); H -= .020 * pan; e = np.exp(-((np.abs(q) - .190) / .011) ** 2); H -= .014 * e; glow = np.maximum(glow, e * .9); m = 2 * PI * 30 / LONG
w1, w2 = [(q - k * .085 * np.sin(u * m)) / .040 for k in (1, -1)]; b1, b2 = [np.sqrt(np.clip(1 - w ** 2, 0, 1)) for w in (w1, w2)]; over = np.cos(u * m) > 0; near = np.abs(np.sin(u * m)) < .55
H += pan * .038 * np.maximum(b1 * np.where(near & ~over & (np.abs(w2) < 1.4), 0, 1), b2 * np.where(near & over & (np.abs(w1) < 1.4), 0, 1)); kind[(pan > .5) & (np.maximum(b1, b2) <= 0)] = 2
# the second front: tallies, five to a bundle; the third: scales, like the back above it
for k in range(17):
    x = .3 + (k + g.uniform(0, .5)) * (LONG - .6) / 17
    for j in range(g.integers(2, 6)):
        d = u - x - j * .065 - .05 * (v - LS[2]) * g.uniform(-.4, .4); l = (np.exp(-(d / .0085) ** 2) if j < 4 else np.exp(-((u - x - .11 + (v - LS[2] - .22) * .9) / .0085) ** 2) * (np.abs(u - x - .11) < .20)) * sm(.085, .10, v - LS[2]) * sm(.37, .35, v - LS[2]); H -= .014 * l
s0 = LS[6] - .0; hide = sm(s0 + .015, s0 + .04, v) * sm(LS[9] - 1.50, LS[9] - 1.54, v) + 0 * u; n_ = 52; sc = scales((u + 0 * v), (v - s0 + 0 * u) * 1.0, LONG / n_, .255, .052); wornS = sm(-.25, .5, f(1.3, 70, 3)); H += hide * (sc * (1 - .55 * wornS) - .02); kind[hide > .5] = 1
e = np.exp(-((v - LS[9] + 1.47) / .014) ** 2); H -= .016 * e
H -= .026 * Jw * (1 - .6 * hide); glow *= 1 - .8 * Jw
cuts = np.zeros(sh, np.float32); stain = sm(.3, .9, f(.5, 71, 5)) * .5; burn = sm(.6, 1.1, f(1.0, 72, 5)) * .6
H, gx, gz, c, glow = finish(H, glow, H * 0, kind, K, I, Jw * (1 - .5 * hide), H > 9, burn, stain, cuts, True, p); c[kind == 1] *= V(.66, .67, .71)
for k, d in ((2, .30), (4, .30), (6, .22)): c *= (1 - .62 * np.exp(-np.abs(v - LS[k]) / (d * .5)))[..., None]       # dusk in the corners
c *= (1 - .55 * sm(.35, .0, v) - .35 * sm(LS[9] - .8, LS[9], v))[..., None]; q = np.prod([sm(.006, .030, np.abs(v - LS[k])) for k in (2, 4, 6)], 0); gx *= q; gz *= q; seat = (H, gx, gz, c, glow)
# ---------------------------------------------------------------- the kerb: a serpent's back
V_ = (np.arange(VK) + .5) / VK * LK[-1]; sh = (VK, PU); v = V_[:, None]; mid = LK[-1] / 2; f = lambda m, seed, o=1: field(sh, m / p, seed, o, True)
J, I, T = blocks(sh, [0, LK[-1]], [13], 81, .010); J = np.abs(J); Jw = 1 - sm(.004, .030, J); n_ = 96; o = np.abs(v - mid)
sc = scales(u + 0 * v, v - mid + 0 * u, LONG / n_, .185, .040); worn = sm(-.2, .5, f(1.0, 82, 3)) * sm(.35, .05, o); H = T + sc * (1 - .7 * worn) + .004 * f(.5, 83, 4)
q = (u / LONG * 62) % 1; fin = np.exp(-(o / .030) ** 2) * (.25 + .75 * np.clip(q * 1.3, 0, 1)) * np.clip((1 - q) * 7, 0, 1); H += .050 * fin * (1 - .6 * worn); H -= .02 * Jw
K = np.zeros(sh, np.uint8); kind = np.ones(sh, int); H, gx, gz, c, gl = finish(H, H * 0, H * 0, kind, K, I, Jw, H > 9, sm(.5, 1., f(.9, 84, 4)) * .6, sm(.3, .9, f(.5, 85, 4)) * .5, H * 0, True, p); c *= V(.60, .62, .66) * (1 - .6 * sm(mid - .22, mid, o))[..., None]; kerb = (H, gx, gz, c, gl)
# ---------------------------------------------------------------- one sheet of both, and the meshes
TALL = 2048; at0, at1 = 0, VS + GAP * 2
def sheet(k):
    A = [seat[k], kerb[k]]; o = np.concatenate([A[0], np.repeat(A[0][-1:], GAP, 0), np.repeat(A[1][:1], GAP, 0), A[1]], 0); return np.concatenate([o, np.repeat(o[-1:], TALL - len(o), 0)], 0)
gx, gz, c, glow = [sheet(k) for k in (1, 2, 3, 4)]; enc = np.clip(.5 + .5 * np.vstack([gx, gz]) / 1.6, 0, 1)
Image.fromarray((enc * 255 + .5).astype(np.uint8)).save(OUT + "/stand_lean.webp", quality=86, method=4); Image.fromarray((np.dstack([c, glow]) * 255 + .5).astype(np.uint8)).save(OUT + "/stand_look.webp", quality=86, method=4, exact=True)
cv2.imwrite(OUT + "/stand_day.png", shade(c, gx, gz, glow))


def write(name, P, Nn, U, q):
    with open(OUT + "/" + name + ".bin", "wb") as o: np.array([len(P), q.size], np.int32).tofile(o); P.astype(np.float32).tofile(o); Nn.astype(np.float32).tofile(o); U.astype(np.float32).tofile(o); q.astype(np.int32).tofile(o)
    print(name, q.size // 3, "triangles")


def skin(Q, Nn, s, H, rows, t, rad, top, tall, shape):
    """Sweeps a profile round the ring. t: angles; shape(Q, t) bends it."""
    H = cv2.GaussianBlur(H, (0, 0), 4.); i = np.clip(np.round(np.interp(rows, s, np.arange(len(s)))).astype(int), 0, len(s) - 1); u = t * rad / LONG; A, B = np.meshgrid(np.arange(len(rows)), np.arange(len(t)), indexing="ij")
    d = nd.map_coordinates(np.pad(H, ((0, 0), (2, 2)), mode="wrap"), [(rows[A] / s[-1] * tall - .5).ravel(), ((u[B] % 1) * PU - .5 + 2).ravel()], order=1, mode="nearest").reshape(A.shape); q = Q[i][A] + Nn[i][A] * d[..., None]; q = shape(q, t[B]); n = Nn[i][A]
    W = lambda r, h: np.stack([r * np.cos(t[B]), h, r * np.sin(t[B])], -1).reshape(-1, 3)
    P = W(q[..., 0], q[..., 1]); Nw = W(n[..., 0], n[..., 1]); U = np.stack([u[B], (top + rows[A] / s[-1] * tall) / TALL], -1).reshape(-1, 2); m = len(t); k = (np.arange(len(rows) - 1)[:, None] * m + np.arange(m - 1)[None]); return P, Nw, U, np.stack([k, k + m, k + 1, k + 1, k + m, k + m + 1], -1).reshape(-1), q


SPAN = 2 * LONG / R_SEAT; t = np.linspace(-SPAN / 2, SPAN / 2, 186)
rows = np.unique(np.round(np.concatenate([[0, .15]] + [[LS[k] - .035, LS[k] - .008, LS[k] + .02, LS[k] + .06] for k in (1, 3, 5, 8)] + [[LS[k] - .03, LS[k] + .03] for k in (2, 4, 6)] + [[LS[k] + .36, LS[k] + .75] for k in (1, 3, 5)] + [[LS[7] - .17, LS[7] - .02, LS[7] + .03, LS[7] + .2, LS[9] - 1.2, LS[9] - .5, LS[9]]]), 4))
gr = np.random.default_rng(5); brk = np.zeros(4000); tt = np.linspace(-SPAN / 2, SPAN / 2, 4000)
for a, w in ((-.62, .085), (.35, .05), (.83, .10)): brk = np.maximum(brk, sm(w, w * .55, np.abs(tt - a + .02 * np.sin(tt * 90))) * 1.)
sag = nd.gaussian_filter1d(gr.normal(0, 1, 4000), 130); sag = sag / np.abs(sag).max() * .035
def bend(q, t):      # one end has come down
    b = np.interp(t, tt, brk); r, h = q[..., 0], q[..., 1]; b0 = np.floor(t / .075); tier = np.floor((r - 14.6) / 1.45); dice = lambda k: (lambda x: x - np.floor(x))(np.sin(b0 * 12.9898 + tier * 78.233 + k) * 43758.5453); fall = np.clip(sm(.74, 1.02, (b0 + .5) * .075) + .35 * (dice(0) - .5) * sm(.72, .85, t), 0, 1); rough = .04 * np.sin(t * 131) + .03 * np.sin(t * 57 + 1); h2 = np.where(h > 1.36, 1.36 + (h - 1.36) * (1 - b * (.72 + rough * 3)), h); h2 = np.where(h2 > .45, .45 + (h2 - .45) * (1 - fall * (.72 + .05 * np.sin(t * 43)) + .10 * (dice(1) - .5) * (fall > .1)), h2); return np.stack([r + np.interp(t, tt, sag) * .8, h2 + np.interp(t, tt, np.roll(sag, 900)) * sm(0, .5, h) * (1 - sm(.7, .8, t))], -1)
P, Nn, U, q, Q2 = skin(QS, NS, sS, seat[0], rows, t, R_SEAT, 0, VS, bend)
for end, j, sgn in ((0, 0, -1), (1, len(t) - 1, 1)):                                       # the ends: masonry, like the back
    r, h = Q2[:, j, 0], Q2[:, j, 1]; a = t[j]; k = len(P); m = len(r); w = lambda r, h: np.stack([r * np.cos(a), h, r * np.sin(a)], 1); back = lambda h: (VS - 4 - np.clip(h + .3, 0, 2) / 2 * (VS * 2.0 / LS[-1])) / TALL
    P = np.r_[P, w(r, h), w(r, h * 0 - .3)]; Nn = np.r_[Nn, np.tile([-np.sin(a) * sgn, 0, np.cos(a) * sgn], (2 * m, 1))]; U = np.r_[U, np.stack([r / LONG, back(h)], 1), np.stack([r / LONG, back(h * 0 - .3)], 1)]
    f_ = np.concatenate([np.array([i, i + 1, i + m, i + 1, i + m + 1, i + m]) for i in range(m - 1)]) + k; q = np.r_[q, f_ if sgn > 0 else f_.reshape(-1, 3)[:, ::-1].reshape(-1)]
write("stand", P, Nn, U, q)
HALF = np.radians(13.6); t = np.linspace(-HALF, HALF, 44); t = HALF * np.sin(t / HALF * PI / 2) * .5 + t * .5
def worm(q, t):
    x = np.clip((HALF - np.abs(t)) / HALF / .09, 0, 1); k = np.sqrt(1 - (1 - x) ** 2); wave = 1 + .10 * np.sin(t * 24 + 1); return np.stack([13 + (q[..., 0] - 13) * (k * .96 + .04) * wave + .05 * np.sin(t * 15), -.1 + (q[..., 1] + .1) * (k * .97 + .03) * wave], -1)
P, Nn, U, q, _ = skin(QK, NK, sK, kerb[0], np.r_[0, .10, np.linspace(.17, LK[-1] - .17, 17), LK[-1] - .1, LK[-1]], t, R_KERB, at1, VK, worm)
e = np.sign(np.arctan2(P[:, 2], P[:, 0])) * sm(.90, 1., np.abs(np.arctan2(P[:, 2], P[:, 0])) / HALF); a = np.arctan2(P[:, 2], P[:, 0]); Nn = Nn * (1 - .9 * np.abs(e))[:, None] + np.stack([-np.sin(a), 0 * a, np.cos(a)], 1) * e[:, None] * .9; Nn /= np.linalg.norm(Nn, axis=1)[:, None]
write("kerb", P, Nn, U, q)
