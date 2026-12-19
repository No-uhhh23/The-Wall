"""The Heart Tree's trunk and roots (scripts/outpost/town/heart_roots.gd): one
skin from three wound strands, the buttresses that flare out of them and the
roots those become, down to where they dive under the paving and break up again.

  bash tools/sculpt/bake_heart_tree.sh

Space: the game's (x right, y up, z south), metres, the paving at y = 0, the
tree's middle at the origin. Besides the mesh it writes
  heart_tree_map.png   what the paving does about it (cobbles.gdshader):
                       R how far it is lifted, G = 1 where no stone is left
  a collision mesh     low roots have sides you can walk up, buttresses do not
To tune: ROOTS (where, how long, how it dips), then the constants above it.
"""
import json, sys
import numpy as np
from scipy import ndimage as nd
from PIL import Image
from sculpt import spline, nets, adjacency, A
from monuments import noise

H = .046                 # grid step
R = 7.9                  # half width of the piece
LOW, HIGH = -.5, 9.1
BED = -.055              # nothing is kept below this: the land covers it
MAP = 256                # pixels of the paving map, R * 2 metres wide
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


def strands():
    out = []
    for k in range(3):
        t = np.linspace(0, 1, 12); a = TAU * k / 3 + t * 2.4; c = 1.1 - t * .6
        C = np.stack([np.cos(a) * c, -.6 + t * 9.3, np.sin(a) * c], 1); r = 1.0 - .5 * t + .10 * np.exp(-t * 14)
        face = np.repeat(np.stack([np.cos(a), 0 * a, np.sin(a)], 1), 4, 0)
        n = len(face); f = np.stack([np.interp(np.linspace(0, 1, n), np.linspace(0, 1, 12), [np.cos(a), 0 * a, np.sin(a)][i]) for i in range(3)], 1)
        out.append(Limb(np.column_stack([C, r, r]), n, .5, f))
    return out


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
        run = ground_run((2.7 * np.cos(a), 2.7 * np.sin(a)), a - b * .35, length - 1.9, b, thick * .86, .10, f)
        rows = []
        for h, rad, w, tall in ((top * 1.15, 1.02, .18, .24), (top * .74, 1.46, thick * .55, thick * .95), (top * .42, 1.98, thick * .72, thick * 1.45)):
            s = a + .26 * h * (1 if deg % 4 else .5)                 # it unwinds from the strands as it comes down
            rows.append([rad * np.cos(s), h, rad * np.sin(s), w, tall])
        rows[-1][1] = max(rows[-1][1], .86)
        rows += [r[:5] for r in run]
        out.append(Limb(rows, 74, .22))
        # it forks, and the bigger forks fork again
        todo = [(run, length - 1.9, thick * .8, 0, b)]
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
    for i in range(12):
        a = TAU * (i + rng.uniform(.1, .9)) / 12; y = rng.uniform(.06, .14)
        g = lambda t, y=y: np.interp(t, [0, .5, .8, 1], [y + .05, .03, -.01, -.2])
        kid = ground_run((2.0 * np.cos(a), 2.0 * np.sin(a)), a + rng.uniform(-.5, .5), rng.uniform(1.2, 2.4), rng.uniform(-.8, .8), rng.uniform(.07, .12), .025, g, 9, .5)
        out.append(Limb([k[:5] for k in kid], 26, .08))
    return out


def smin(a, b, k):
    g = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - g * g * k * .25


def build():
    limbs = strands() + roots()
    ax = [np.arange(-R, R + H, H), np.arange(LOW, HIGH + H, H), np.arange(-R, R + H, H)]
    F = np.full([len(a) for a in ax], .5, np.float32)
    for l in limbs:
        sl = tuple(slice(*np.searchsorted(ax[i], (l.lo[i] - l.k - .05, l.hi[i] + l.k + .05))) for i in range(3))
        sub = np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
        F[sl] = smin(F[sl], l(sub).reshape(F[sl].shape), l.k)
    # a hollow where two buttresses part, burls higher up
    for c, r, cut in (((1.05, .75, 1.75), (.34, .62, .42), True), ((-1.35, 3.7, .55), (.42, .36, .40), False), ((.9, 5.3, -.75), (.34, .30, .32), False), ((-.1, 4.6, 1.35), (.26, .24, .25), False)):
        g = np.meshgrid(*[ax[i] - c[i] for i in range(3)], indexing='ij', sparse=True)
        d = (np.sqrt(sum((g[i] / r[i]) ** 2 for i in range(3))) - 1) * min(r)
        F = -smin(-F, d, .16) if cut else smin(F, d, .22)
    F += noise(ax, 1.5, 5, 2) * .045 + noise(ax, 4.6, 6, 2) * .016           # swellings, lumps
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
    lift = np.maximum(.125 * np.exp(-(away / .42) ** 2) * (1 + .5 * n2), heave) + .07 * np.exp(-(np.maximum(mid - 2.2, 0) / .9) ** 2)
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
    V, I = nets(F); samp = lambda X_, v: nd.map_coordinates(X_, v.T, order=1, mode='nearest')
    nb = adjacency(I, len(V)); V = V * .5 + .5 * nb(V)
    N = np.stack([samp(nd.sobel(F, i), V) for i in range(3)], 1); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    P = V * H + A([ax[0][0], ax[1][0], ax[2][0]])
    cav = np.clip(samp(F, V + N * 3) / (3 * H), 0, 1) * .5 + np.clip(samp(F, V + N * 8) / (8 * H), 0, 1) * .5
    dirt = np.clip(.5 + (samp(root, V) - .018) / .05, 0, 1)
    # out of sight: below the land, under the paving, the cut at the top
    keep = (P[I][:, :, 1].max(1) > BED) & (P[I][:, :, 1].min(1) < HIGH - .15)
    I = I[keep]
    # bark: each corner knows the two nearest limbs and where it sits on them
    best = np.full((len(P), 2), 9.); who = np.zeros((len(P), 2), int)
    coord = np.zeros((len(limbs), len(P), 2), np.float32); turn = np.zeros(len(limbs)); dist = np.full((len(limbs), len(P)), 9., np.float32)
    for n, l in enumerate(limbs):
        m = np.all((P > l.lo - .5) & (P < l.hi + .5), 1)
        d, u, v, turn[n] = l(P[m], True); dist[n, m] = d; coord[n, m] = np.stack([v + n * 3.7, u + n * 11.3], 1)
    td = dist[:, I].mean(2); order = np.argsort(td, 0)[:2]; a, b = order[0], order[1]
    b = np.where(np.take_along_axis(td, order, 0)[1] > 8, a, b)
    keyed = {}
    uva = coord[a[:, None], I].copy(); uvb = coord[b[:, None], I].copy()
    for uv, w in ((uva, a), (uvb, b)):              # across the seam at the back
        t = turn[w][:, None]; uv[:, :, 0] -= np.round((uv[:, :, 0] - uv[:, :1, 0]) / t) * t
    wa = np.clip(.5 + (dist[b[:, None], I] - dist[a[:, None], I]) / (2 * SOFT), 0, 1); wa[a == b] = 1
    flat = np.column_stack([I.reshape(-1), np.repeat(a, 3), np.repeat(b, 3), np.round(uva.reshape(-1, 2) * 50), np.round(uvb[:, :, 0].reshape(-1) * 50)]).astype(np.int64)
    _, first, J = np.unique(flat, axis=0, return_index=True, return_inverse=True); v = flat[first, 0]
    C = np.column_stack([cav[v], wa.reshape(-1)[first], dirt[v], np.ones(len(v))])
    mesh = (P[v], N[v], C, uva.reshape(-1, 2)[first], uvb.reshape(-1, 2)[first], J.reshape(-1, 3))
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
    for _ in range(4000):
        i, j = rng.integers(20, len(ax[0]) - 20, 2); d = away[i, j]
        if not (.12 < d < .20) or mid[i, j] < 2.3 or mid[i, j] > R - 1.2 or len(slabs) >= 20: continue
        p = A([ax[0][i], ax[2][j]])
        if any(np.hypot(*(p - A([s_[0], s_[2]]))) < 1.0 for s_ in slabs): continue
        slabs.append([round(float(x), 3) for x in (p[0], lift[i, j], p[1], rng.uniform(.34, .58), np.arctan2(-gz_[i, j], -gx_[i, j]), rng.uniform(14, 44), rng.uniform())])
    print("stones tipped", len(slabs), "lift", lift.max().round(3), "reach", np.abs(P[v][(P[v][:, 1] > 0)])[:, [0, 2]].max(0).round(2))
    return mesh, pts[tri].reshape(-1, 3), img, slabs


samp2 = lambda x, g: nd.map_coordinates(x, g, order=1, mode='nearest')

if __name__ == "__main__":
    (P, N, C, U1, U2, I), coll, img, slabs = build()
    img.save(sys.argv[2])
    a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
    g = np.einsum('ij,ij->i', np.cross(b - a, c - a), N[I].sum(1)); I = np.where((g > 0)[:, None], I[:, ::-1], I)
    a, b, c = coll[::3], coll[1::3], coll[2::3]; bad = np.cross(b - a, c - a)[:, 1] > 0
    coll = coll.reshape(-1, 3, 3); coll[bad] = coll[bad][:, ::-1]
    head = {"v": len(P), "i": len(I), "c": len(coll), "slabs": slabs}; blob = b''
    for x in (P, N, C, U1, U2): blob += np.asarray(x, '<f4').tobytes()
    blob += np.asarray(I, '<i4').tobytes() + np.asarray(coll, '<f4').tobytes()
    j = json.dumps(head).encode(); open(sys.argv[1], 'wb').write(len(j).to_bytes(4, 'little') + j + blob); print(len(P), len(I), len(coll))
