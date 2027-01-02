"""A body grown by a generator (TripoSG, MIT, from a picture) put on the joints of one of our animals.
grown/<name>.npz holds its skin: points and normals, x ahead, y up, z to its near side. Only the near half is used, then mirrored like all our animals.
Every point of our space is carried back into the grown body by the bones near it, so the legs stand where ours stand and every tool (paint, hair, tack, gait) works as before."""
import os
import numpy as np
from scipy.spatial import cKDTree
A = lambda x: np.asarray(x, float)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


class Skin:
    def __init__(s, name):
        d = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "grown", name + ".npz")); s.d = d; s.V, s.N = d["V"].astype(float), d["N"] / 127.; s.T = cKDTree(s.V)

    def calm(s, m, r):
        """Smooth flesh under the fur at the points m: the locks the picture had there are ours to grow."""
        i = np.where(m)[0]; near = s.T.query_ball_point(s.V[i], r, workers=-1); V, N = s.V.copy(), s.N.copy()
        for j, k in zip(i, near): w = np.maximum(s.N[k] @ s.N[k].mean(0), 0) + 1e-3; V[j] = (s.V[k] * w[:, None]).sum(0) / w.sum(); n = s.N[k].mean(0); N[j] = n / (np.linalg.norm(n) + 1e-9)
        s.V, s.N = V, N; s.T = cKDTree(V); return s

    def __call__(s, p, reach=.16):
        """Signed distance, negative inside."""
        d, i = s.T.query(p, 4, distance_upper_bound=reach, workers=-1); ok = i[:, 0] < len(s.V); out = np.full(len(p), reach); i, d, q = i[ok], d[ok], p[ok]; i = np.where(i < len(s.V), i, i[:, :1])
        pl = np.einsum('ijk,ijk->ij', q[:, None] - s.V[i], s.N[i]); w = 1 / (d + 1e-4) ** 2; w[~np.isfinite(d)] = 0; f = (pl * w).sum(1) / w.sum(1); far = d[:, 0] > .02; f[far] = np.sign(f[far]) * np.maximum(np.abs(f[far]), d[far, 0] * .9); out[ok] = f; return out


class Bones:
    """rows: (ours from, ours to, grown from, grown to, radius, scale across). ours (x, y, f); grown (x, y, z)."""
    def __init__(s, rows): s.rows = [(A(a), A(b), A(c), A(d), r, k) for a, b, c, d, r, k in rows]

    loose = 1.75; low = (1.02, .90)      # below this height the thick rows (the trunk) let go, or a leg would hang there twice

    def back(s, q):
        """Our points into the grown body, the scale there, and how far each lies beyond every limb (> 0: some other limb's skin)."""
        W, X, K = [], [], []; free = np.full(len(q), 9.)
        for a, b, c, d, r, k in s.rows:
            u = (b - a)[1:]; L = np.linalg.norm(u); u = u / L; n = A([-u[1], u[0]]); v = (d - c)[[1, 0]]; M = np.linalg.norm(v); v = v / M; m = A([-v[1], v[0]])
            e = q[:, 1:] - a[1:]; t = e @ u; o = e @ n; tc = np.clip(t / L, 0, 1); dist = np.sqrt((t - tc * L) ** 2 + o ** 2 + (q[:, 0] - (a[0] + (b[0] - a[0]) * tc)) ** 2)
            free = np.minimum(free, dist - r * s.loose + (ss(*s.low, q[:, 1]) * .5 if r >= .28 else 0)); p = c[[1, 0]] + np.outer(t / L * M, v) + np.outer(o / k, m); W.append(-5. * dist / r); X.append(np.stack([p[:, 1], p[:, 0], c[2] + (d[2] - c[2]) * tc + (q[:, 0] - (a[0] + (b[0] - a[0]) * tc)) / k], 1)); K.append(k)
        W = np.stack(W, 1); W = np.exp(W - W.max(1)[:, None]); W /= W.sum(1)[:, None]; return np.einsum('ij,jik->ik', W, np.stack(X)), W @ A(K), free


def dress(s, skin, bones, H, own=(), keep=lambda q: np.zeros(len(q)), head=None):
    """The animal's field becomes the grown body. own: bones still modelled by us (hooves, tail); keep(q): > 0 cuts the grown skin away there."""
    old = s.field
    def field(h, lo, hi):
        whole, s.parts = s.parts, [p for p in s.parts if p[0].startswith(own)]; ax, F = old(h, lo, hi); s.parts = whole
        for i, x in enumerate(ax[0]):
            g = np.stack(np.meshgrid([abs(x)], ax[1], ax[2], indexing='ij'), -1).reshape(-1, 3); p, k, free = bones.back(g); d = np.maximum(skin(p) * k, free)
            d = np.maximum(d, keep(g)); d = (d if head is None else head(g, d)).reshape(F.shape[1:]); f = F[i]; w = np.maximum(.03 - np.abs(f - d), 0) / .03; F[i] = np.minimum(f, d) - w * w * .03 * .25
        return ax, F
    s.field = field


class Head:
    """A head grown on its own, finer than the one on the body. a: where our head frame has its zero, b: the nose (t = .56); both x ahead, y up in the grown head."""
    def __init__(s, name, H, a, b):
        s.skin, s.H = Skin(name), H; a, b = A(a), A(b); L = np.linalg.norm(b - a); s.a, s.f, s.k = a, (b - a) / L, .56 * H.k / L; s.u = A([-s.f[1], s.f[0]])

    def into(s, q):
        r = q - s.H.P; t, u = r @ s.H.fd / s.k, r @ s.H.up / s.k; p = s.a + np.outer(t, s.f) + np.outer(u, s.u); return np.stack([p[:, 0], p[:, 1], np.abs(q[:, 0]) / s.k], 1)

    def out(s, p, grow=1., about=None):
        """Points of the grown head in our space; grown larger about one of them."""
        p = A(p); p = p if about is None else A(about) + (p - A(about)) * grow; e = p[:, :2] - s.a; return s.H.P + np.outer(e @ s.f * s.k, s.H.fd) + np.outer(e @ s.u * s.k, s.H.up) + np.outer(p[:, 2] * s.k, [1, 0, 0])

    at, slope, top, wide, holes, swell, slit = 0., 1.5, .11, .212, (), (), None      # where the necks meet (in t), how fast that runs forward under the jaw; no skin above top or outside wide; balls taken out for the eyes (x, y, z, r); swell: flesh added there (x, y, z, r, how much); slit(p): < 0 in the mouth

    def __call__(s, q, d):
        """Our field with this head on it: the two necks melt into each other behind the jaw."""
        H = s.H; t, u = (q - H.P) @ H.fd / H.k, (q - H.P) @ H.up / H.k; w = ss(s.at - .10, s.at + .10, t - s.slope * np.maximum(-.10 - u, 0)); m = w > 0
        if m.any():
            p = s.into(q[m]); e = s.skin(p) * s.k
            if s.top is not None: e = np.maximum(e, np.maximum(p[:, 1] - s.top, p[:, 2] - s.wide - .5 * ss(.0, -.25, p[:, 1] + .10)) * s.k)
            for x, y, z, r, b in s.swell: e = e - b * s.k * np.exp(-((p - A([x, y, z])) ** 2).sum(1) / (r * r))
            for x, y, z, r in s.holes: e = np.maximum(e, (r - np.linalg.norm(p - A([x, y, z]), axis=1)) * s.k)
            if s.slit: e = np.maximum(e, -s.slit(p) * s.k)
            d = d.copy(); d[m] = d[m] * (1 - w[m]) + e * w[m]
        return d
