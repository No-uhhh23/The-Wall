"""The Heart Tree (scripts/outpost/town/heart_roots.gd): six wound strands that
stand round a hollow with a glowing heart in it and part, high up, into six great
limbs, so nothing is stuck on; the buttresses that flare out of them and the roots
those become, down to where they dive under the paving and break up again.

  bash tools/sculpt/bake_heart_tree.sh

Space: the game's (x right, y up, z south), metres, the paving at y = 0, the
tree's middle at the origin. Besides the mesh it writes
  heart_tree_map.png   what the paving does about it (cobbles.gdshader):
                       R how far it is lifted, G = 1 where no stone is left
  a second mesh        everything above SPLIT on a coarser grid, plus the twigs
  pads, hangs          where leaves grow and where things can hang (heart_crown.gd)
  a collision mesh     low roots have sides you can walk up, buttresses do not
To tune: ROOTS (where, how long, how it dips), then the constants above it.
"""
import json, sys
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from PIL import Image
from sculpt import spline, nets, adjacency, A
from monuments import noise

H = .046                 # grid step
R = 10.4                 # half width of the piece
LOW, HIGH = -.5, 9.1
SPLIT = 8.6              # the limbs' own, coarser piece starts here (they overlap a little)
H2, R2, TOP = .09, 25.5, 36.0
BED = -.055              # nothing is kept below this: the land covers it
MAP = 352                # pixels of the paving map, R * 2 metres wide
LIFT = .22               # metres a full red pixel lifts a stone
SOFT = .16               # metres over which one limb's bark runs into the next
TAU = 2 * np.pi
rng = np.random.default_rng(11)


class Limb:
    """Rows: x, y, z, half width, half height. Flattened sideways where height > width."""
    def __init__(s, rows, n, k, face=None):
        q = spline(rows, n); s.C = q[:, :3]; s.w = np.maximum(q[:, 3], .012); s.h = np.maximum(q[:, 4], .012); s.k = k
        T = np.gradient(s.C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
        up = np.tile(A([0, 1., 0]), (len(T), 1)) if face is None else face
        N = up - T * np.einsum('ij,ij->i', up, T)[:, None]; N /= np.linalg.norm(N, axis=1)[:, None]
        s.N, s.S = N, np.cross(T, N)
        s.L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(s.C, axis=0), axis=1))])
        m = np.maximum(s.w, s.h)[:, None]; s.lo, s.hi = (s.C - m).min(0), (s.C + m).max(0)

    def __call__(s, p, uv=False):
        """Distance at each point; far from the limb it only says "far" (9)."""
        near = cKDTree(s.C).query(p, distance_upper_bound=max(s.w.max(), s.h.max()) + s.k + .6, workers=-1)[0] < 1e9
        got = s.at(p[near], uv)
        if not uv:
            out = np.full(len(p), 9.); out[near] = got; return out
        out = [np.full(len(p), 9.), np.zeros(len(p)), np.zeros(len(p))]
        for o, g in zip(out, got): o[near] = g
        return (*out, got[3])

    def at(s, p, uv):
        best = np.full(len(p), 1e9); idx = np.zeros(len(p), int); tt = np.zeros(len(p))
        for i in range(len(s.C) - 1):
            a, ab = s.C[i], s.C[i + 1] - s.C[i]
            t = np.clip((p - a) @ ab / (ab @ ab), 0, 1); q = p - a - t[:, None] * ab
            d = np.sqrt(np.einsum('ij,ij->i', q, q)) - min(s.w[i], s.h[i]) * .5      # thick parts reach further
            m = d < best; best[m] = d[m]; idx[m] = i; tt[m] = t[m]
        mix = lambda v: v[idx] * ((1 - tt) if v.ndim == 1 else (1 - tt)[:, None]) + v[idx + 1] * (tt if v.ndim == 1 else tt[:, None])
        q = p - mix(s.C); n = np.einsum('ij,ij->i', q, mix(s.N)); x = np.einsum('ij,ij->i', q, mix(s.S))
        al = np.sqrt(np.maximum(np.einsum('ij,ij->i', q, q) - n * n - x * x, 0)); w, h = mix(s.w), mix(s.h); e = np.minimum(w, h)
        k0 = np.sqrt((x / w) ** 2 + (n / h) ** 2 + (al / e) ** 2)
        k1 = np.sqrt((x / w ** 2) ** 2 + (n / h ** 2) ** 2 + (al / e ** 2) ** 2)
        d = np.where(k0 < .05, (k0 - 1) * e, k0 * (k0 - 1) / (k1 + 1e-9))
        if not uv: return d
        ref = np.sqrt((s.w * s.h).max()) * .85
        return d, mix(s.L), np.arctan2(x, n) * ref, TAU * ref


HEART = (np.radians(60), 4.75)       # which way the hollow looks (0 = east, 90 = south) and how high it is
HEART_R = A([1.0, 1.75, 1.6])        # its half width, height and depth
# the six great limbs: how far out and how high each ends, how it swings sideways
LIMBS = [(20.0, 20.5, .30), (15.5, 29.0, -.25), (20.5, 19.0, .22), (14.5, 27.5, .35), (20.5, 22.0, -.30), (16.5, 25.5, .25)]


def turned(a, x, y, z):
    """x sideways, y up, z outward for something that looks along angle a."""
    return A([np.cos(a) * z - np.sin(a) * x, y, np.sin(a) * z + np.cos(a) * x])


def strands():
    """The trunk: every strand runs on, unbroken, into the great limb of its own."""
    out = []
    for k, (far, high, swing) in enumerate(LIMBS):
        rows, face = [], []
        for y, c, w in ((-.7, 2.55, 1.75), (.6, 2.2, 1.5), (2.4, 1.85, 1.3), (4.7, 1.72, 1.2), (7.2, 1.5, 1.13), (9.4, 1.5, 1.08), (11.2, 2.0, 1.0)):
            a = TAU * k / 6 + y * .11
            rows.append([np.cos(a) * c, y, np.sin(a) * c, w, w]); face.append([np.cos(a), 0, np.sin(a)])
        a0 = TAU * k / 6 + 11.2 * .11
        for t, w in ((.14, .93), (.32, .80), (.52, .64), (.70, .48), (.86, .31), (1.0, .13)):
            a = a0 + swing * np.sin(t * 2.6) + .16 * np.sin(t * 9 + k * 2)
            c = 2.0 + (far - 2.0) * t; y = 11.2 + (high - 11.2) * (t ** .8 if k % 2 else np.sin(t * np.pi * .56) * 1.02) + .35 * np.sin(t * 11 + k)
            rows.append([np.cos(a) * c, y, np.sin(a) * c, w, w]); face.append([np.cos(a) * (1 - t) ** 2, -min(t * 3, 1), np.sin(a) * (1 - t) ** 2])
        n = 110; at = np.linspace(0, 1, len(face))
        l = Limb(rows, n, .42, np.stack([np.interp(np.linspace(0, 1, n), at, A(face)[:, i]) for i in range(3)], 1)); l.kind = 1; out.append(l)
    # the leader, up through the middle to the top of the crown
    rows = [[0, -.5, 0, 1.3, 1.3], [0, 6, 0, 1.0, 1.0], [.1, 11, -.1, .95, .95], [.6, 15.5, .3, .84, .84], [.1, 20.5, 1.0, .66, .66], [-.7, 26, .6, .44, .44], [-.2, 31.5, -.4, .14, .14]]
    l = Limb(rows, 90, .42, np.tile(A([1., 0, 0]), (90, 1))); l.kind = 1; out.append(l)
    return out


def boughs(great):
    """Limbs of the limbs, the twigs that carry leaves, and where the leaves go."""
    dice = np.random.default_rng(5); out, twigs, pads, hangs = [], [], [], []
    down = lambda n: np.tile(A([0, -1., 0]), (n, 1))
    for k, l in enumerate(great):
        lead = k == 6; side = dice.choice([-1, 1]); T = np.gradient(l.C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
        for at in ((.55, .65, .75, .84, .93) if not lead else (.56, .65, .74, .83, .92)):
            i = int(at * (len(l.C) - 1)); p, t, w = l.C[i], T[i], l.w[i]
            if lead:
                a = at * 40 + .6; go = A([np.cos(a), .45, np.sin(a)])
            else:
                yaw = side * dice.uniform(.65, 1.0); c, s_ = np.cos(yaw), np.sin(yaw)
                go = A([t[0] * c - t[2] * s_, t[1] * .35 + dice.uniform(.05, .38), t[0] * s_ + t[2] * c])
            go = go / np.linalg.norm(go); size = dice.uniform(6.2, 8.4) * (1.25 - at * .55) * (1.0 if not lead else .95)
            across = np.cross(go, [0, 1., 0]); across /= np.linalg.norm(across); ph = dice.uniform(0, TAU)
            f = lambda u: p + go * size * u + across * (np.sin(u * 5 + ph) - np.sin(ph)) * .32 * size * .28 + A([0, 1., 0]) * (np.sin(u * 7 + ph) - np.sin(ph)) * .05 * size
            w0 = w * .66; b = Limb([[*(p - t * w * .8), w0 * .9, w0 * .9], *[[*f(u), max(w0 * (1 - u) ** .8, .05), max(w0 * (1 - u) ** .8, .05)] for u in (.1, .25, .42, .6, .8, 1.0)]], 44, .30, down(44))
            b.kind = 2; out.append(b); tip = f(1.0)
            pads.append([*tip, 3.7]); pads.append([*(f(.56) + A([0, 1.0, 0])), 3.2])
            if tip[1] < 28: hangs.append([*f(.5), 0]); hangs.append([*f(.78), 1])
            for u in (.42, .60, .78):             # twigs, each off its bough's own side
                q = f(u); yaw = dice.choice([-1, 1]) * dice.uniform(.6, 1.1); c, s_ = np.cos(yaw), np.sin(yaw)
                d = A([go[0] * c - go[2] * s_, go[1] + dice.uniform(.1, .7), go[0] * s_ + go[2] * c]); L = size * dice.uniform(.28, .42)
                r0 = max(w0 * (1 - u) ** .8 * .62, .05); bend = A([0, .22, 0])
                twigs.append([[*(q + d * L * v + bend * L * v * v), r0 * (1 - v) + .018] for v in (-.03, .25, .5, .75, 1.0)])
            side = -side
        tip = l.C[-1]; pads.append([*(tip + A([0, .4, 0])), 4.0 if not lead else 4.8])
        if not lead:
            m = l.C[int(.74 * len(l.C))]; pads.append([*(m + A([0, 2.8, 0])), 3.6]); hangs.append([*m, 2]); hangs.append([*l.C[int(.64 * len(l.C))], 2])
    return out, twigs, pads, hangs


def tubes(twigs, first):
    """Twigs as plain tubes, laid out like the skin's corners."""
    P, N, C, U, I = [], [], [], [], []; sides = 7
    for n, tw in enumerate(twigs):
        q = spline(tw, 9); T = np.gradient(q[:, :3], axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
        X = np.cross(T, [0, 1., 0]); X /= np.linalg.norm(X, axis=1)[:, None]; Y = np.cross(X, T)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q[:, :3], axis=0), axis=1))]); base = sum(len(x) for x in P)
        for i in range(9):
            a = np.linspace(0, TAU, sides + 1); d = np.cos(a)[:, None] * Y[i] + np.sin(a)[:, None] * X[i]
            P.append(q[i, :3] + d * q[i, 3]); N.append(d); C.append(np.tile([.85, 1, 1, 0], (sides + 1, 1)))
            U.append(np.column_stack([L[i] + np.zeros(sides + 1) + 5.1 * n, a * .12 + 2.3 * n])[:, ::-1])
        for i in range(8):
            for j in range(sides):
                c = base + i * (sides + 1) + j; e = c + sides + 1; I += [[c, c + 1, e], [c + 1, e + 1, e]]
    return np.concatenate(P), np.concatenate(N), np.concatenate(C), np.concatenate(U), np.concatenate(U), A(I).astype(int) + first


# angle (degrees, 0 = east, 90 = south), how high it leaves the trunk, length
# over ground, thickness, bend (degrees over its length), and its height at
# 0.3, 0.45, 0.6, 0.75, 0.9, 1 of its length (below -0.2 it is gone from sight)
ROOTS = [
    (8, 3.3, 7.0, .54, 60, (.24, .20, .14, -.44, .06, -.30)),
    (46, 2.2, 5.0, .42, -56, (.20, .15, .10, .02, -.30, -.4)),
    (84, 3.7, 6.6, .58, -44, (.28, .20, .15, .10, -.42, -.05)),
    (128, 2.0, 4.8, .40, 66, (.16, .14, -.40, .05, -.05, -.4)),
    (166, 3.0, 7.0, .55, 40, (.26, .21, .16, .10, -.38, -.05)),
    (208, 2.5, 5.4, .44, -58, (.18, .12, -.42, .06, -.02, -.4)),
    (246, 3.6, 7.2, .58, 50, (.28, .22, .16, -.44, .08, -.28)),
    (284, 1.9, 4.8, .40, -62, (.18, .14, .09, .00, -.30, -.5)),
    (322, 3.1, 6.6, .52, -48, (.24, .18, .10, -.42, .07, -.30)),
]


def ground_run(start, head, length, bend, r0, r1, hs, n=13, wiggle=.46):
    """A path over the ground from `start` (x, z), heading in radians."""
    ph = rng.uniform(0, TAU, 2); t = np.linspace(0, 1, n); step = length / (n - 1); p = A(start); rows = []
    for i in range(n):
        a = head + bend * t[i] + wiggle * (np.sin(t[i] * 8 + ph[0]) * .6 + np.sin(t[i] * 15 + ph[1]) * .5)
        if i: p = p + step * A([np.cos(a), np.sin(a)])
        r = (r0 + (r1 - r0) * t[i] ** .62) * (1 + .13 * np.sin(t[i] * 21 + ph[0]))
        rows.append([p[0], hs(t[i]), p[1], r, r * .9, a])
    return rows


def roots():
    out = []
    for deg, top, length, thick, bend, dips in ROOTS:
        a = np.radians(deg) + rng.uniform(-.06, .06); b = np.radians(bend)
        f = lambda t, d=dips: np.interp(t, [0, .12, .3, .45, .6, .75, .9, 1], [.62, .38, *d])
        thick *= 1.35; length = (length - 1.9) * 1.08
        run = ground_run((4.4 * np.cos(a), 4.4 * np.sin(a)), a - b * .35, length, b, thick * .86, .12, f)
        rows = []
        for h, rad, w, tall in ((top * 1.75, 2.30, .22, .30), (top * 1.12, 2.72, thick * .55, thick * .95), (top * .60, 3.35, thick * .72, thick * 1.35)):
            s = a + .11 * h * (1 if deg % 4 else .5)                 # it unwinds from the strands as it comes down
            rows.append([rad * np.cos(s), h, rad * np.sin(s), w, tall])
        rows[-1][1] = max(rows[-1][1], .86)
        rows += [r[:5] for r in run]
        out.append(Limb(rows, 74, .22))
        # it forks, and the bigger forks fork again
        todo = [(run, length, thick * .8, 0, b)]
        while todo:
            r, l, w, deep, turn = todo.pop(0); side = rng.choice([-1, 1])
            for at in ((.18, .40, .62) if deep == 0 else (.42,)):
                i = int(at * (len(r) - 1)); q = r[i]; left = l * (1 - at)
                if left < .9: continue
                w2 = q[3] * rng.uniform(.72, .92); L2 = left * rng.uniform(.85, 1.15); y0 = q[1]
                dive, up2 = rng.uniform(.5, .72), rng.uniform(.02, .07)
                g = lambda t, y0=y0, w2=w2, dive=dive, up2=up2: np.interp(t, [0, .2, dive - .14, dive, dive + .15, .9, 1], [y0 - w2 * .1, max(y0 * .75, .09), .05, -.28 - w2 * .5, up2 + .03, up2, -.3])
                kid = ground_run((q[0], q[2]), q[5] + side * rng.uniform(.7, 1.05), L2, -side * rng.uniform(.2, .6), w2, .055, g, 11, .5)
                out.append(Limb([k[:5] for k in kid], 36, .13))
                if deep == 0 and w2 > .17: todo.append((kid, L2, w2, 1, 0))
                side = -side
    # rootlets creeping over the paving close to the trunk
    for i in range(18):
        a = TAU * (i + rng.uniform(.1, .9)) / 18; y = rng.uniform(.06, .14)
        g = lambda t, y=y: np.interp(t, [0, .5, .8, 1], [y + .05, .03, -.01, -.2])
        kid = ground_run((3.6 * np.cos(a), 3.6 * np.sin(a)), a + rng.uniform(-.5, .5), rng.uniform(1.4, 2.8), rng.uniform(-.8, .8), rng.uniform(.07, .12), .025, g, 9, .5)
        out.append(Limb([k[:5] for k in kid], 26, .08))
    return out


def smin(a, b, k):
    g = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - g * g * k * .25


def field(limbs, ax):
    F = np.full([len(a) for a in ax], .5, np.float32)
    for l in limbs:
        sl = tuple(slice(*np.searchsorted(ax[i], (l.lo[i] - l.k - .05, l.hi[i] + l.k + .05))) for i in range(3))
        if min(x.stop - x.start for x in sl) < 1: continue
        sub = np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
        F[sl] = smin(F[sl], l(sub).reshape(F[sl].shape), l.k)
    return F


def hollow(P):
    """Distance to the wall of the heart's hollow (below 0 inside it)."""
    a, y = HEART; c = turned(a, 0, y, 3.0); q = P - c
    x = -np.sin(a) * q[..., 0] + np.cos(a) * q[..., 2]; z = np.cos(a) * q[..., 0] + np.sin(a) * q[..., 2]
    w = 1 - .32 * np.clip(q[..., 1] / HEART_R[1], -1, 1)          # pointed at the top, round below
    return (np.sqrt((x / (HEART_R[0] * w)) ** 2 + (q[..., 1] / HEART_R[1]) ** 2 + (z / HEART_R[2]) ** 2) - 1) * .95


def bars():
    """Living wood that has grown across the hollow, thin enough to see the heart behind."""
    a, y = HEART; out = []
    for pts in (((-.95, -1.5, .55), (-.62, -.7, 1.05), (-.50, .2, 1.05), (-.10, 1.1, .75), (.15, 1.9, .30)),
                ((1.0, -1.2, .55), (.72, -.5, .98), (.80, .3, .90), (.45, 1.2, .62), (.35, 1.9, .30)),
                ((-1.1, -.9, .60), (-.55, -1.25, 1.10), (.15, -1.20, 1.18), (.75, -1.5, .95), (1.1, -1.9, .60))):
        out.append(Limb([[*turned(a, p[0], y + p[1], 1.95 + p[2]), .13 + .05 * abs(i - 2), .13 + .05 * abs(i - 2)] for i, p in enumerate(pts)], 40, .16))
    return out


def skin(limbs, ax, F, h, span, root=None):
    """Surface of F between two heights, with everything the bark shader wants to know."""
    V, I = nets(F); samp = lambda X_, v: nd.map_coordinates(X_, v.T, order=1, mode='nearest')
    nb = adjacency(I, len(V)); V = V * .5 + .5 * nb(V)
    N = np.stack([samp(nd.sobel(F, i), V) for i in range(3)], 1); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    P = V * h + A([ax[0][0], ax[1][0], ax[2][0]])
    cav = np.clip(samp(F, V + N * .138 / h) / .138, 0, 1) * .5 + np.clip(samp(F, V + N * .368 / h) / .368, 0, 1) * .5
    dirt = np.clip(.5 + (samp(root, V) - .018) / .05, 0, 1) if root is not None else np.zeros(len(V))
    shine = np.exp(-np.maximum(hollow(P), 0) / .30)            # lit by the heart: the hollow and its lips
    # out of sight: below the land, under the paving, past the cut
    keep = (P[I][:, :, 1].max(1) > span[0]) & (P[I][:, :, 1].min(1) < span[1])
    I = I[keep]
    # bark: each corner knows the two nearest limbs and where it sits on them
    coord = np.zeros((len(limbs), len(P), 2), np.float32); turn = np.zeros(len(limbs)); dist = np.full((len(limbs), len(P)), 9., np.float32)
    for n, l in enumerate(limbs):
        m = np.all((P > l.lo - .5) & (P < l.hi + .5), 1)
        if not m.any(): continue
        d, u, v, turn[n] = l(P[m], True); dist[n, m] = d; coord[n, m] = np.stack([v + n * 3.7, u + n * 11.3], 1)
    td = np.stack([d[I].mean(1) for d in dist]); order = np.argsort(td, 0)[:2]; a, b = order[0], order[1]
    b = np.where(np.take_along_axis(td, order, 0)[1] > 8, a, b); turn[turn == 0] = 1
    uva = coord[a[:, None], I].copy(); uvb = coord[b[:, None], I].copy()
    for uv, w in ((uva, a), (uvb, b)):              # across the seam at the back
        t = turn[w][:, None]; uv[:, :, 0] -= np.round((uv[:, :, 0] - uv[:, :1, 0]) / t) * t
    wa = np.clip(.5 + (dist[b[:, None], I] - dist[a[:, None], I]) / (2 * SOFT), 0, 1); wa[a == b] = 1
    flat = np.column_stack([I.reshape(-1), np.repeat(a, 3), np.repeat(b, 3), np.round(uva.reshape(-1, 2) * 50), np.round(uvb[:, :, 0].reshape(-1) * 50)]).astype(np.int64)
    _, first, J = np.unique(flat, axis=0, return_index=True, return_inverse=True); v = flat[first, 0]
    C = np.column_stack([cav[v], wa.reshape(-1)[first], dirt[v], shine[v]])
    return P[v], N[v], C, uva.reshape(-1, 2)[first], uvb.reshape(-1, 2)[first], J.reshape(-1, 3)


def build_high(limbs, twigs):
    ax = [np.arange(-R2, R2 + H2, H2), np.arange(SPLIT - .6, TOP, H2), np.arange(-R2, R2 + H2, H2)]
    F = field(limbs, ax)
    for i in range(0, len(ax[0]), 60):          # in slices: the whole grid's noise would fill the memory
        f = F[i:i + 60]
        if f.min() < .5: f += noise([ax[0][i:i + 60], *ax[1:]], 1.5, 5, 2).astype(np.float32) * .045 * np.clip((.5 - f) * 2, 0, 1)
    F = nd.gaussian_filter(F, .5)
    P, N, C, U1, U2, I = skin(limbs, ax, F, H2, (SPLIT - .12, TOP - .1))
    t = tubes(twigs, len(P))
    return [np.concatenate([x, y]) for x, y in zip((P, N, C, U1, U2, I), t)]


def build_low(limbs):
    ax = [np.arange(-R, R + H, H), np.arange(LOW, HIGH + H, H), np.arange(-R, R + H, H)]
    F = field(limbs, ax)
    # burls, and the hollow the heart sits in
    for c, r in (((-1.9, 6.3, 1.9), (.75, .62, .7)), ((1.9, 7.4, -1.5), (.6, .55, .58)), ((-2.5, 3.6, -1.0), (.62, .56, .6))):
        g = np.meshgrid(*[ax[i] - c[i] for i in range(3)], indexing='ij', sparse=True)
        F = smin(F, ((np.sqrt(sum((g[i] / r[i]) ** 2 for i in range(3))) - 1) * min(r)).astype(np.float32), .35)
    sl = tuple(slice(*np.searchsorted(ax[i], (turned(HEART[0], 0, HEART[1], 3.0)[i] - 3, turned(HEART[0], 0, HEART[1], 3.0)[i] + 3))) for i in range(3))
    sub = np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)], indexing='ij'), -1)
    F[sl] = -smin(-F[sl], hollow(sub), .30)
    grown = bars(); F = np.minimum(F, 9)
    for l in grown: F[sl] = smin(F[sl], l(sub.reshape(-1, 3)).reshape(F[sl].shape), l.k)
    limbs = limbs + grown
    F += (noise(ax, 1.5, 5, 2) * .055 + noise(ax, 4.6, 6, 2) * .016).astype(np.float32)           # swellings, lumps
    X, Z = np.meshgrid(ax[0], ax[2], indexing='ij')
    # the highest bit of root over each spot of ground
    y0 = np.searchsorted(ax[1], -.46); inside = F < 0
    top = np.where(inside.any(1), ax[1][len(ax[1]) - 1 - np.argmax(inside[:, ::-1], 1)], -9.)
    seen = top > -.015; away = nd.distance_transform_edt(~seen) * H
    n2 = noise([ax[0], np.zeros(1), ax[2]], .9, 21, 3)[:, 0]
    # roots just under the paving heave it up
    heave = np.clip(1 - (-top) / .42, 0, 1) * (top > -.42) * .13
    heave = nd.gaussian_filter(np.where(seen, .13, heave), .20 / H)
    mid = np.hypot(X, Z)
    lift = np.maximum(.125 * np.exp(-(away / .42) ** 2) * (1 + .5 * n2), heave) + .07 * np.exp(-(np.maximum(mid - 4.0, 0) / .9) ** 2)
    edge = np.clip((R - .5 - np.maximum(np.abs(X), np.abs(Z))) / .8, 0, 1)
    lift = np.clip(nd.gaussian_filter(lift, 2) * edge, 0, LIFT)
    # earth pushed up against them: a skin of its own melted onto the roots
    soil = (lift - .05 + .045 * np.exp(-(away / .16) ** 2)) * np.clip(1.6 - away / .34, 0, 1) - .14 * (1 - np.clip(1.6 - away / .34, 0, 1))
    soil = soil + noise([ax[0], np.zeros(1), ax[2]], 5, 23, 3)[:, 0] * .012
    root = F.copy()
    earth = (ax[1][None, :, None] - soil[:, None, :]) * .85
    F = smin(F, earth.astype(np.float32), .05)
    F = nd.gaussian_filter(F, .6)
    for i in range(3):
        s = [slice(None)] * 3
        for e in (0, -1): s[i] = e; F[tuple(s)] = np.maximum(F[tuple(s)], .01)
    mesh = skin(limbs, ax, F, H, (BED, SPLIT + .12), root)
    # ---- what the feet meet
    s = 3; hc = np.maximum(np.where(seen, top, -1), np.maximum(lift * .85, soil))
    low = np.where(hc < .62, hc, -1); cone = int(.9 / H); reach = low.copy(); slope = np.tan(np.radians(36)) * H
    for dx in range(-cone, cone + 1, 1):
        for dz in range(-cone, cone + 1, 1):
            r_ = np.hypot(dx, dz)
            if 0 < r_ <= cone: reach = np.maximum(reach, np.roll(low, (dx, dz), (0, 1)) - r_ * slope)
    # under the arms of the trunk: what stands above head height is the cylinder's business
    hc = np.minimum(np.maximum(hc, reach), 2.6); hc = nd.gaussian_filter(hc, 1.2)[::s, ::s]; hc = np.where(hc < .012, -.05, hc)
    gx, gz = ax[0][::s], ax[2][::s]; nx, nz = hc.shape; q = np.arange(nx * nz).reshape(nx, nz)
    pts = np.stack([np.repeat(gx, nz), hc.ravel(), np.tile(gz, nx)], 1)
    c0, c1, c2, c3 = q[:-1, :-1].ravel(), q[1:, :-1].ravel(), q[1:, 1:].ravel(), q[:-1, 1:].ravel()
    tri = np.concatenate([np.stack([c0, c1, c2], 1), np.stack([c0, c2, c3], 1)]); tri = tri[(pts[tri][:, :, 1] > 0).any(1)]
    # ---- the paving's map
    px = (np.arange(MAP) + .5) / MAP * 2 * R / H; g = np.meshgrid(px, px, indexing='ij')
    gone = (soil > lift - .006) | (away < .15)      # a stone is judged by its middle
    gone = nd.gaussian_filter(gone.astype(float), 1.2)
    out = np.stack([samp2(lift / LIFT, g), samp2(gone, g), samp2(np.clip(away / 1.0, 0, 1), g)], -1)
    img = Image.fromarray((np.clip(out, 0, 1) * 255).round().astype(np.uint8).transpose(1, 0, 2))
    # stones tipped up against the roots: x, y, z, size, way the root lies, how steep
    slabs = []; gx_, gz_ = np.gradient(nd.gaussian_filter(away, 2))
    for _ in range(9000):
        i, j = rng.integers(20, len(ax[0]) - 20, 2); d = away[i, j]
        if not (.12 < d < .20) or mid[i, j] < 4.2 or mid[i, j] > R - 1.2 or len(slabs) >= 18: continue
        p = A([ax[0][i], ax[2][j]])
        if any(np.hypot(*(p - A([s_[0], s_[2]]))) < 1.0 for s_ in slabs): continue
        slabs.append([round(float(x), 3) for x in (p[0], lift[i, j], p[1], rng.uniform(.34, .58), np.arctan2(-gz_[i, j], -gx_[i, j]), rng.uniform(14, 44), rng.uniform())])
    print("stones tipped", len(slabs), "lift", lift.max().round(3), "triangles", len(mesh[5]))
    return mesh, pts[tri].reshape(-1, 3), img, slabs


samp2 = lambda x, g: nd.map_coordinates(x, g, order=1, mode='nearest')

def save(path, mesh, head, coll=np.zeros((0, 3))):
    P, N, C, U1, U2, I = mesh
    a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
    g = np.einsum('ij,ij->i', np.cross(b - a, c - a), N[I].sum(1)); I = np.where((g > 0)[:, None], I[:, ::-1], I)
    head |= {"v": len(P), "i": len(I), "c": len(coll) // 3}; blob = b''
    for x in (P, N, C, U1, U2): blob += np.asarray(x, '<f4').tobytes()
    blob += np.asarray(I, '<i4').tobytes() + np.asarray(coll, '<f4').tobytes()
    j = json.dumps(head).encode(); open(path, 'wb').write(len(j).to_bytes(4, 'little') + j + blob); print(path, len(P), len(I), len(coll) // 3)


if __name__ == "__main__":
    great = strands(); small, twigs, pads, hangs = boughs(great)
    mesh, coll, img, slabs = build_low(great + roots()); img.save(sys.argv[2])
    coll = coll.reshape(-1, 3, 3); bad = np.cross(coll[:, 1] - coll[:, 0], coll[:, 2] - coll[:, 0])[:, 1] > 0
    coll[bad] = coll[bad][:, ::-1]
    save(sys.argv[1], mesh, {"slabs": slabs}, coll.reshape(-1, 3))
    r3 = lambda rows: [[round(float(x), 3) for x in row] for row in rows]
    save(sys.argv[3], build_high(great + small, twigs), {"pads": r3(pads), "hangs": r3(hangs), "heart": r3([turned(HEART[0], 0, HEART[1], 2.45)])[0], "looks": float(HEART[0])})
