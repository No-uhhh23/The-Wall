"""The mounts you can buy: each one its own sculpt, painted and saddled.

    bash tools/sculpt/bake_steeds.sh [ids]      -> models/mounts/<id>.res

They are made like the monsters (beast.py: paint, fur and horn are in the mesh,
drawn by mob_hide.gdshader), on the joints MountRig walks (mount_gait.gd).
Saddles, bridles and reins are cut to the finished skin and are part of it.
Space as in sculpt.py: x right, y up, f forward, metres at size 1.
"""
import sys
from beast import *

L_, B_ = Loft, Ball
OAK, HIDE = V3(.165, .095, .055), V3(.23, .14, .085)
IRON, BRASS, SILVER = V3(.40, .40, .42), V3(.50, .36, .15), V3(.58, .60, .64)


class Steed(Beast):
    def __init__(s, name, skin, size):
        super().__init__(name, {"shape": {}, "colors": {"skin": skin}, "plan": "steed"}); s.size = size

    # ------------------------------------------------------------- the skin, felt from inside
    def feel(s, f0, f1, *bones):
        """How far the skin is from the middle of the trunk, from f0 to f1 all the way round."""
        nz, na = 61, 72; m = s.isin(*bones) & (s.P[:, 2] > f0 - .05) & (s.P[:, 2] < f1 + .05); P = s.P[m]; cy = s.cy; R = np.full((nz, na), -1.)
        zi = (P[:, 2] - f0) / (f1 - f0) * (nz - 1); an = np.arctan2(P[:, 0], P[:, 1] - cy) / (2 * np.pi) * na; r = np.hypot(P[:, 0], P[:, 1] - cy)
        for dz in range(-1, 2):
            for da in range(-1, 2):
                i = np.round(zi).astype(int) + dz; k = np.round(an).astype(int) + da; ok = (i >= 0) & (i < nz); np.maximum.at(R, (i[ok], k[ok] % na), r[ok])
        for z in range(nz):
            for a in np.where(R[z] < 0)[0]:
                good = np.where(R[z] > 0)[0]
                if len(good): R[z, a] = R[z, good[np.argmin(np.minimum((good - a) % na, (a - good) % na))]]
        for z in np.where(R.max(1) < 0)[0]: g = np.where(R.max(1) > 0)[0]; R[z] = R[g[np.argmin(np.abs(g - z))]]
        R = np.concatenate([R[:, -8:], R, R[:, :8]], 1); R = nd.gaussian_filter(nd.median_filter(R, 5, mode="nearest"), 1.2, mode="nearest"); return f0, f1, R[:, 8:-8]

    def round(s, M, f, a, lift=0.):
        """The point at angle a from the spine (to the right), `lift` off the skin."""
        f0, f1, R = M; z = np.clip((f - f0) / (f1 - f0) * (R.shape[0] - 1), 0, R.shape[0] - 1.001); q = (a / (2 * np.pi) % 1.) * R.shape[1]; i, k = int(z), int(q) % R.shape[1]; k2 = (k + 1) % R.shape[1]; u, v = z - i, q - int(q)
        d = (R[i, k] * (1 - v) + R[i, k2] * v) * (1 - u) + (R[i + 1, k] * (1 - v) + R[i + 1, k2] * v) * u + lift; return V3(np.sin(a) * d, s.cy + np.cos(a) * d, f)

    def across(s, M, f, x, lift=0., hang=9., flare=.10):
        """`x` metres over the back from the spine. Past `hang` radians a cloth lets go of the body and falls."""
        sg = np.sign(x) or 1.; x = abs(x); a = 0.; last = s.round(M, f, 0.); gone = 0.
        while a < 3.1:
            p = s.round(M, f, sg * (a + .03)); d = np.linalg.norm(p - last)
            if gone + d >= x: a += .03 * (x - gone) / max(d, 1e-6); break
            if a >= hang: q = s.round(M, f, sg * a, lift); r = x - gone; return q + V3(sg * r * flare, -r, 0)
            a += .03; gone += d; last = p
        return s.round(M, f, sg * a, lift)

    def lay(s, pts, col, kind=SKIN, bones="body", **kw):
        """A sheet of points laid on the body: a grid nu x nv x 3, outside up; colours to match."""
        G = A(pts); R, K = G.shape[:2]; P = G.reshape(-1, 3); I = np.array([t for i in range(R - 1) for j in range(K - 1) for t in ([i * K + j, i * K + j + 1, i * K + j + K], [i * K + j + 1, i * K + j + K + 1, i * K + j + K])])
        fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); N = np.zeros_like(P)
        for j in range(3): np.add.at(N, I[:, j], fn)
        N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
        if (N * (P - [0, s.cy, 0]) * [1, 1, 0]).sum() < 0: N, I = -N, I[:, ::-1]
        C = np.clip(A(col).reshape(-1, 3), 0, 1) if np.ndim(col) > 1 else None
        s.mesh(P, N, I, bones, col if C is None else (0, 0, 0), kind, cols=C, **kw); return P, N, I, C

    def lined(s, pts, col, inner, **kw):
        """The same, with a lining: for cloth that hangs free of the body."""
        P, N, I, C = s.lay(pts, col, **kw); s.mesh(P - N * .006, -N, I[:, ::-1], kw.get("bones", "body"), inner, SKIN, open_=.7)

    def strap(s, pts, w, col, up=None, bones="body", kind=LEATHER, thick=.28, **kw):
        """A flat strap along points; `up`: which way its face looks at each."""
        P = A(pts); n = len(P); T_ = np.gradient(P, axis=0); T_ /= np.linalg.norm(T_, axis=1)[:, None] + 1e-9; V, N, I = [], [], []
        for i in range(n):
            u = A(up[i] if up is not None else P[i] * [1, 1, 0] - [0, s.cy, 0]); u = unit(u - T_[i] * (u @ T_[i])); x = np.cross(T_[i], u)
            for a, b_ in ((-1, 0), (-1, 1), (1, 1), (1, 0)): V.append(P[i] + x * a * w + u * (b_ * 2 - 1) * w * thick); N.append(unit(x * a * .5 + u * (b_ * 2 - 1)))
        for i in range(n - 1):
            for j in range(4): a, b_ = i * 4 + j, i * 4 + (j + 1) % 4; I += [[a, b_, a + 4], [b_, b_ + 4, a + 4]]
        c = np.tile(A(col)[:3], (len(V), 1)); s.mesh(V, N, I, bones, col, kind, cols=c, **kw)

    def stitch(s, pts, col, k=1., gap=.021, ln=.0125, r=.0017, bones="body"):
        """A waxed thread, sewn by hand along a line on the leather."""
        P = A(pts); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); at = lambda q: A([np.interp(q, d, P[:, i]) for i in range(3)]); V, N, I = [], [], []
        for q in np.arange(gap * k * .5, d[-1] - ln * k, gap * k * (1 + .0)):
            a, b = at(q), at(q + ln * k); t = unit(b - a); u = unit(a * [1, 1, 0] - [0, s.cy, 0]); u = unit(u - t * (u @ t)); x = np.cross(t, u); m = (a + b) / 2; n = len(V)
            V += [a, m + x * r * k, m + u * r * 1.1 * k, m - x * r * k, b]; N += [unit(u - t), x, u, -x, unit(u + t)]; I += [[n, n + 1, n + 2], [n, n + 2, n + 3], [n + 4, n + 2, n + 1], [n + 4, n + 3, n + 2]]
        V, N, I = A(V), A(N), A(I).astype(int); f = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]]); w = (f * N[I].sum(1)).sum(1) < 0; I[w] = I[w][:, ::-1]; s.mesh(V, N, I, bones, col, SKIN)

    def ringlet(s, at, r, axis, t, bones, col=IRON, n=16, squash=1., kind=METAL):
        """A metal ring."""
        ax = unit(axis); x = unit(np.cross(ax, [.1, 1, .2])); y = np.cross(ax, x); s.tube([tuple(A(at) + (x * np.cos(q) + y * np.sin(q) * squash) * r) + (t,) for q in np.linspace(0, 2 * np.pi, n)], bones, col, light(col, .1), kind, sides=5, n=n, up=tuple(ax))

    def tassel(s, at, ln, r, bones, col, cap=BRASS, n=9):
        at = A(at); s.ball(at, r * .8, bones, cap, METAL, seg=7, rings=4)
        for k in range(n): q = k * 2 * np.pi / n; o = V3(np.cos(q), 0, np.sin(q)) * r * .55; s.tube([tuple(at + o * .6) + (r * .30,), tuple(at + o * 1.3 - [0, ln * .5, 0]) + (r * .34,), tuple(at + o * 1.5 - [0, ln, 0]) + (r * .12,)], bones, dark(col, .2), col, SKIN, sides=4, n=4)

    def bell(s, at, r, bones, col=BRASS):
        at = A(at); s.tube([tuple(at) + (r * .35,), tuple(at - [0, r * .35, 0]) + (r * .75,), tuple(at - [0, r * 1.3, 0]) + (r * .85,), tuple(at - [0, r * 1.9, 0]) + (r * 1.15,)], bones, dark(col, .15), light(col, .05), METAL, sides=10, n=8); s.ball(at - [0, r * 2.05, 0], r * .32, bones, dark(col, .5), METAL, seg=6, rings=4)

    def lock(s, rows, bones, col, tip, sides=5, n=10, up=(1, 0, 0), flat=.8, soft=None, split=True):
        """A lock of mane or tail: a handful of fine ribbons that leave the skin side by side, wave a little each in its own way and run together to the tip.
        steed_hair.gdshader cuts every ribbon into single hairs."""
        R_ = A(rows); w_ = R_[:, 3].max(); K = max(7, n + 3); r = s.rng; S_ = spline(R_, K)[:, :3]; t = np.linspace(0, 1, K); S_[1:-1] = (S_[:-2] + 2 * S_[1:-1] + S_[2:]) / 4
        T = np.gradient(S_, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9; ln = np.linalg.norm(np.diff(S_, axis=0), axis=1).sum(); o_ = unit(A(soft if soft is not None else up)); X = np.cross(T, o_); X /= np.linalg.norm(X, axis=1)[:, None] + 1e-9; Y = np.cross(X, T)
        m = 5 if split and w_ > .009 else 2; turn, beat = r.uniform(0, 6.28), r.uniform(.8, 1.5); ids = np.repeat(np.arange(K), 2); edge = np.tile([0., 1.], K); I = np.array([q for k in range(K - 1) for q in ((2 * k, 2 * k + 1, 2 * k + 2), (2 * k + 1, 2 * k + 3, 2 * k + 2))])
        for j in range(m):
            a = r.uniform(0, 6.28); q = w_ * (r.random() ** .5) * (.95 if m > 2 else .4); stray = 2.2 if r.random() < .12 else 1.; reach = r.uniform(.78, 1.06); ph = turn + r.normal() * .7; amp = (ln * .030 * t ** 1.3 * stray)[:, None]; go = (1 - .62 * t)[:, None] * q
            C = S_[0] + (S_ - S_[0]) * reach + X * (np.cos(a) * go + amp * np.sin(6.28 * beat * t + ph)[:, None]) + Y * (np.sin(a) * go * .7 + amp * .6 * np.cos(6.28 * beat * 1.15 * t + ph)[:, None])
            b = r.normal() * .55; W = X * np.cos(b) + Y * np.sin(b); wide = w_ * (.60 if m > 2 else .85) * r.uniform(.75, 1.2) * (.55 + .45 * np.minimum(t * 5, 1)) * (1 - .66 * t ** 1.4)
            P = C[ids] + W[ids] * ((edge * 2 - 1) * wide[ids])[:, None]; N = Y * np.cos(b) - X * np.sin(b); N = N * np.sign((N * Y).sum(1))[:, None]; N = (N * .35 + o_ * .55)[ids] + W[ids] * ((edge * 2 - 1) * .32)[:, None]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
            sh = r.uniform(.80, 1.14); L = t[ids]; c = np.clip((A(col)[:3] * (1 - L)[:, None] ** 1.2 + A(tip)[:3] * (1 - (1 - L) ** 1.2)[:, None]) * sh, 0, 1)
            bb = (lambda v: bones(int(round(ids[v] / (K - 1) * (n - 1))) * sides)) if callable(bones) else bones
            s.mesh(P, N, I, bb, col, 12, along=L * ln, cols=c, surf="hair"); d = s.solid["hair"][-1]; d["open"] = edge.copy(); d["UV"] = np.column_stack([L, np.full(len(L), np.clip(round(wide.max() * 2 / .0024), 4, 14) + r.uniform(.02, .98))])
        s.meta["strands"] = True

    def on_skin(s, p):
        """The weights of the skin nearest p, so that what lies on it stays on it."""
        i = int(np.argmin(((s.P - A(p)) ** 2).sum(1))); keys = list(s.pivots); return {keys[b]: float(w) for b, w in zip(s.B[i], s.W[i]) if w > .01}

    def plait(s, pts, r, bones, col, tip, tie=None, twists=5, lies=False):
        """Three strands over and under, tied off at the end."""
        C = spline(pts, 8 * twists); T_ = np.gradient(C, axis=0); T_ /= np.linalg.norm(T_, axis=1)[:, None]; n = len(C); b = bones if callable(bones) else (lambda t: bones); q0 = len(s.solid.get("hair", [])); ln = np.linalg.norm(np.diff(C, axis=0), axis=1).sum()
        for k in range(3):
            rows = []
            for i in range(n): t = i / (n - 1); x = unit(np.cross(T_[i], [0, 0, 1]) + 1e-6); y = np.cross(T_[i], x); q = 2 * np.pi * (t * twists * .5 + k / 3); w = r * (1 - .35 * t); rows.append(tuple(C[i] + x * np.sin(q) * w * .85 + y * np.sin(2 * q) * w * .42) + (w * .62,))
            c = col * (.86 + .14 * k); s.tube(rows, (lambda v: b(v // 5 / (n - 1))), c, tip, FUR, sides=5, n=n, surf="hair", open_=.95)
        if tie is not None: e = C[-1]; s.tube([tuple(e + T_[-1] * -r) + (r * .75,), tuple(e + T_[-1] * r * .8) + (r * .75,)], bones if not callable(bones) else b(1.), tie, None, SKIN, sides=7, n=3, surf="hair")
        for k in range(5): o = s.rng.normal(size=3) * r * .5; s.lock([tuple(C[-1]) + (r * .4,), tuple(C[-1] + T_[-1] * r * 2.5 + o) + (r * .4,), tuple(C[-1] + T_[-1] * r * 5 + o * 1.6) + (.001,)], bones if not callable(bones) else b(1.), col, tip, sides=4, n=5)
        for j, i in enumerate(s.solid["hair"][q0:]): i["along"] = np.full(len(i["along"]), .10) if lies else i["along"] * .4 if j < 3 else np.full(len(i["along"]), ln * .4)      # `lies`: sewn down, the wind has no hold of it; tie and tuft go with the end they are on

    # ------------------------------------------------------------- the saddle
    def tack(s, at, cloth, leather=OAK, trim=BRASS, metal=IRON, long=1., pattern=None, skirt=.50, point=.12, high=1., pad=None, lift=0., stirrup=True, horn=True, seam=None):
        """Cloth, saddle, girth and stirrups, laid on the back at f = at. Made for a person: the same size on any animal."""
        k = 1 / s.size; M = s.M = s.feel(at - .62 * k, at + .62 * k, "body", "neck"); up = lambda m, x, l: s.across(M, at - m * k, x * k, (l + lift) * k)
        wide = lambda u: skirt + point * (1 - abs(u)) ** .8; nu, nv = 30, 56; G, C = [], []; sn = lambda n: np.sin((2 * np.arange(n + 1) / n - 1) * np.pi / 2); Lc = .37 * long
        rim = lambda n: [(a, 1.) for a in np.linspace(-.985, .985, n)] + [(1., c) for c in np.linspace(.96, -.96, n)] + [(a, -1.) for a in np.linspace(.985, -.985, n)] + [(-1., c) for c in np.linspace(-.96, .98, n)]
        cl = A(cloth); hem = dark(cl, .45) if seam is None else A(seam)
        for u in sn(nu):
            r = []; c = []
            for v in sn(nv):
                q = 1 - .10 * abs(v) ** 8; e = min(1, 14 * min(1 - abs(u), 1 - abs(v))); r.append(up(u * q * Lc, v * wide(u), .016 * e + .004)); d = min((1 - abs(u)) * Lc, (1 - abs(v)) * wide(u))
                x = cl if pattern is None else A(pattern(u, v, u * Lc, v * wide(u), d)); c.append(hem if d < .022 else dark(x, .12) if d < .030 else x)
            G.append(r); C.append(c)
        s.lay(G, C, kind=CLOTH)
        s.tube([tuple(up(a * .965 * Lc, c * .97 * wide(a), .019)) + (.0062 * k,) for a, c in rim(28)], "body", hem, light(hem, .12), CLOTH, sides=6, n=150)
        if pad is not None:                                                    # a fleece under the saddle
            fw = lambda u: .27 + .22 * np.exp(-((u + .2) / .45) ** 4); G = [[up(u * .335 * long, v * fw(u), .030 * np.sqrt(max(min(1, 7 * min(1 - abs(u), 1 - abs(v))), 0)) + .012) for v in sn(34)] for u in sn(22)]; P, N, I, _ = s.lay(G, pad, kind=FUR)
            for i in s.rng.choice(len(P), 900):                                    # locks of it, lying down and out, where no leather covers them
                a_, c_ = sn(22)[i // 35] * .335, sn(34)[i % 35] * fw(sn(22)[i // 35])
                if abs(a_) < .30 and abs(c_) < .185 + .27 * np.exp(-((a_ / .285 + .22) / .42) ** 4): continue
                o = unit(P[i] * [1, 1, 0] - [0, s.cy, 0]); dn = unit(V3(np.sign(P[i][0] + 1e-6) * .6, -1, s.rng.normal() * .5)); dn = unit(dn - o * (dn @ o)); ln = s.rng.uniform(.045, .075) * k; rr = .010 * k
                s.lock([tuple(P[i] - o * .004 * k) + (rr * .6,), tuple(P[i] + dn * ln * .5 + o * .010 * k) + (rr,), tuple(P[i] + dn * ln + o * .004 * k) + (.001,)], "body", dark(pad, .15), light(pad, .12), n=5, up=tuple(o), flat=.4)
        base = .018 if pad is None else .034
        flap = lambda u: .17 + .27 * np.exp(-((u + .22) / .42) ** 4)
        def body(u, v):
            x = v * flap(u); p = .045 + .085 * high * ss(-.45, -.92, u) + .115 * high * ss(.35, .95, u); e = min(1, 9 * min(1 - abs(u), 1 - abs(v))); return base + (.012 + p * np.exp(-(x / .17) ** 4)) * np.sqrt(max(e, 0))
        lea = A(leather); G, C = [], []
        for u in sn(34):
            r, c = [], []
            for v in sn(52):
                x = abs(v * flap(u)); d = min((1 - abs(u)) * .285 * long, (1 - abs(v)) * flap(u)); r.append(up(u * .285 * long, v * flap(u), body(u, v))); w = lea * (1.12 if x < .15 and abs(u) < .55 else .92); c.append(light(lea, .22) if .012 < d < .019 else dark(lea, .3) if d < .009 or abs(x - .165) < .008 else w)
            G.append(r); C.append(c)
        s.lay(G, C, kind=LEATHER); edge = [(a, c) for a, c in rim(30)]; El = .285 * long
        s.tube([tuple(up(a * .985 * El, c * .985 * flap(a), body(a * .93, c * .93) * .55 + .006)) + (.0068 * k,) for a, c in edge], "body", dark(lea, .42), dark(lea, .2), LEATHER, sides=7, n=170)      # a rolled edge: leather has thickness
        thread = V3(.62, .52, .36) if lea.max() < .5 else V3(.2, .15, .1); inset = lambda d: (lambda a, c: up((abs(a) * El - (d if abs(a) > .9 else 0)) * np.sign(a), (abs(c) * flap(a) - (d if abs(c) > .9 else 0)) * np.sign(c), body(a * (1 - d / El if abs(a) > .9 else 1), c * (1 - d / flap(a) if abs(c) > .9 else 1)) + .0012))
        s.stitch([inset(.024)(a, c) for a, c in edge], thread, k); s.stitch([up(u * El, sg * .168, body(u, .168 / flap(u)) + .0012) for sg in (1,) for u in np.linspace(-.72, .80, 40)], thread, k); s.stitch([up(u * El, -.168, body(u, .168 / flap(u)) + .0012) for u in np.linspace(-.72, .80, 40)], thread, k)
        s.strap([s.round(M, at + .07 * k, q, (.012 + lift) * k) for q in np.linspace(.55, 2 * np.pi - .55, 50)], .032 * k, dark(lea, .15))      # the girth
        if stirrup:
            for sg in (-1, 1):
                pts = [up(-.06 - .17 * ss(.2, .6, x), sg * x, .040) for x in np.linspace(.14, .60, 12)]; s.strap(pts, .015 * k, dark(lea, .1)); e = pts[-1]; q_ = pts[4]; o_ = unit(q_ * [1, 1, 0] - [0, s.cy, 0]); d_ = unit(pts[5] - pts[3]); d_ = unit(d_ - o_ * (d_ @ o_)); x_ = np.cross(d_, o_)
                s.tube([tuple(q_ + (x_ * a * .023 + d_ * c * .020 + o_ * .010) * k) + (.0034 * k,) for a, c in ((-1, -1), (-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1))], "body", metal, light(metal, .1), METAL, sides=6, n=25, up=tuple(o_)); s.tube([tuple(q_ + (d_ * -.020 + o_ * .013) * k) + (.0028 * k,), tuple(q_ + (d_ * .024 + o_ * .015) * k) + (.0020 * k,)], "body", metal, None, METAL, sides=5, n=3); s.strap([p + unit(p * [1, 1, 0] - [0, s.cy, 0]) * .007 * k for p in pts[5:8]], .0165 * k, dark(lea, .25))      # buckle, tongue, keeper
                s.stitch([p + unit(p * [1, 1, 0] - [0, s.cy, 0]) * .0052 * k + x_ * .010 * k for p in pts], thread, k); s.stitch([p + unit(p * [1, 1, 0] - [0, s.cy, 0]) * .0052 * k - x_ * .010 * k for p in pts], thread, k)
                s.tube([tuple(e + V3(0, max(np.cos(q) * .085 - .085, -.150), np.sin(q) * .07) * k) + (.0085 * k,) for q in np.linspace(0, 2 * np.pi, 25)], "body", metal, light(metal, .1), METAL, sides=6, n=25, up=(1, 0, 0)); b0 = e + V3(0, -.150, 0) * k; s.box(b0, V3(.022, .006, .055) * k, "body", metal, METAL)
        s.seat = up(.02, 0, base + .057); s.pommel = up(-.255 * long, 0, base + .012 + .13 * high)
        if horn: g = s.pommel; s.tube([tuple(g - V3(0, .03, 0) * k) + (.017 * k,), tuple(g + V3(0, .04, .006) * k) + (.015 * k,), tuple(g + V3(0, .062, .012) * k) + (.024 * k,), tuple(g + V3(0, .075, .014) * k) + (.004 * k,)], "body", trim, light(trim, .1), METAL if trim is not OAK else HORN, sides=9, n=10)
        for sg in (-1, 1):
            for m, x in ((.20, .13), (-.20, .16)): s.ball(up(m * long, sg * x, base + .05 if m > 0 else base + .035), .012 * k, "body", trim, METAL, seg=8, rings=5)

    def blanket_roll(s, m, r, wide, cols, strap_=OAK):
        """A bedroll tied behind the cantle."""
        k = 1 / s.size; at = (s.M[0] + s.M[1]) / 2; c = s.across(s.M, at - m * k, 0, r * k * .9); n = 25; rows = []
        for q in np.linspace(-1, 1, n): p = s.across(s.M, at - m * k, q * wide * k * .8, r * k * .8); rows.append(tuple(V3(q * wide * k, c[1] * .55 + p[1] * .45, c[2])) + (r * k * (1 if abs(q) < .97 else .82),))
        P, N, I, Lw = tube(rows, sides=14, n=n * 2, up=(0, 1, 0)); C = np.array([A(cols[int(abs(l * 2 - 1) * wide / .045) % len(cols)]) for l in Lw]); s.mesh(P, N, I, "body", cols[0], SKIN, cols=C)
        for q in (-.55, .55): x = q * wide * k; y = np.interp(q, np.linspace(-1, 1, n), [w[1] for w in rows]); s.strap([V3(x, y, c[2]) + V3(0, np.cos(a), np.sin(a)) * (r + .006) * k for a in np.linspace(0, 2 * np.pi, 18)], .013 * k, strap_, up=[V3(0, np.cos(a), np.sin(a)) for a in np.linspace(0, 2 * np.pi, 18)])
        for sg in (-1, 1):                                                       # the rolled end
            e = V3(sg * wide * k, rows[0][1], c[2]); 
            for j, w in enumerate((.72, .46, .2)): s.ringlet(e, r * w * k, (1, 0, 0), .004 * k, "body", dark(cols[j % len(cols)], .3), n=14, kind=SKIN)

    def bag(s, m, x, h, col, flap, buckle=BRASS):
        """A pair of saddlebags."""
        k = 1 / s.size; at = (s.M[0] + s.M[1]) / 2
        for sg in (-1, 1):
            a, b = s.across(s.M, at - m * k, sg * x * k, .0), s.across(s.M, at - m * k, sg * (x + h[1] * 2) * k, .0); up = unit(a - b); out = unit(np.cross(up, [0, 0, 1])) * 1.; out = out * np.sign(out[0] * sg or 1); M = A([[0, 0, 1], up, out]); c = (a + b) / 2 + out * h[2] * k
            nu, nv = 9, 9; V, N, I = [], [], []                              # a full, soft bag
            s.ball(c, V3(h[0], h[1], h[2]) * 1.18 * k, "body", col, SKIN, seg=14, rings=10, basis=M)
            G = [[c + M[0] * h[0] * 1.05 * k * u + up * (h[1] * 1.1 - v * h[1] * 1.15) * k + out * k * h[2] * 1.24 * np.sqrt(max(1 - (u * .82) ** 2 - ((1 - v) * .85) ** 2, .02)) for u in np.linspace(-1, 1, 11)] for v in np.linspace(0, 1, 9)]; s.lay(G, flap)
            for u in (-.45, .45): p = c + M[0] * h[0] * u * k; s.strap([p + up * h[1] * q * k + out * k * h[2] * 1.28 * np.sqrt(max(1 - (u * .82) ** 2 - (q * .85) ** 2, .02)) for q in np.linspace(.95, -.75, 9)], .009 * k, dark(flap, .3), up=[out] * 9); s.ball(p + out * h[2] * 1.24 * k - up * h[1] * .25 * k, (.013 * k, .013 * k, .006 * k), "body", buckle, METAL, seg=7, rings=4, basis=M)

    # ------------------------------------------------------------- the bridle
    def band(s, t, w, col, bones="head", lift=.006, keys=("head", "jaw"), tilt=0., arc=(0, 2 * np.pi), trim=None):
        """A strap round the head, square to the face at t."""
        m = s.isin(*keys); P = s.P[m]; H = s.H; q0 = A(H(t, 0)); fd = unit(H.fd + H.up * tilt); up = unit(np.cross(fd, [1, 0, 0])); up = up * np.sign(up @ H.up); q = P - q0; z = q @ fd; sl = np.abs(z) < .013 * H.k + .004; u, x = q[sl] @ up, q[sl][:, 0]
        cy = (u.max() + u.min()) / 2; an = np.arctan2(x, u - cy); r = np.hypot(x, u - cy); out, nn = [], []
        for a in np.linspace(*arc, 37): d = np.abs((an - a + np.pi) % (2 * np.pi) - np.pi); rr = r[d < .22]; rr = rr.max() if len(rr) else np.median(r); n = V3(np.sin(a), 0, 0) + up * np.cos(a); out.append(q0 + up * cy + n * (rr + lift)); nn.append(n)
        O = A(out); O = nd.gaussian_filter1d(O, 1., axis=0, mode="wrap" if arc[1] - arc[0] > 6 else "nearest"); s.strap(O, w, col, up=nn, bones=bones); return O

    def reins(s, col, ends, w=.0085, sag=.05, slack=.03, bones=None, beads=None):
        """From the bit, along the neck, to the pommel. They bend with every joint on the way."""
        nk = s.isin("neck", "body", "head"); P = s.P[nk]; way = bones or [("head", 0.), ("neck1", .34), ("neck", .62), ("body", 1.)]
        for sg in (-1, 1):
            a, b = A(ends) * [sg, 1, 1], s.pommel + V3(sg * .035, -.012, .012); n = 30; pts = []
            for i in range(n):
                t = i / (n - 1); p = a + (b - a) * t - V3(0, np.sin(np.pi * t) * sag, 0); m = (np.abs(P[:, 1] - p[1]) < .035) & (np.abs(P[:, 2] - p[2]) < .035) & (P[:, 0] * sg > 0); x = np.abs(P[m][:, 0]).max() if m.any() else 0.; p[0] = sg * max(abs(p[0]), (x + slack) if 0 < i < n - 1 else abs(p[0])); pts.append(p)
            Q = A(pts); Q[:, 0] = nd.gaussian_filter1d(Q[:, 0], 1.6, mode="nearest"); Q[0], Q[-1] = a, b; ks = [w_[0] for w_ in way]; ts = [w_[1] for w_ in way]
            def wt(i):
                t = i / (n - 1); o = {}
                for j in range(len(ts) - 1):
                    if ts[j] <= t <= ts[j + 1]: u = (t - ts[j]) / (ts[j + 1] - ts[j]); o[ks[j]] = 1 - u + 1e-3; o[ks[j + 1]] = u + 1e-3
                return o
            if sg < 0: continue
            pts = [[max(wt(i), key=wt(i).get), *map(float, Q[i] * [1, 1, -1])] for i in (0, 9, 18, 25)]           # drawn by scripts/mounts/mount_reins.gd, so they can reach the rider's hands
            s.rein = {"pts": pts, "end": list(map(float, Q[-1] * [1, 1, -1])), "color": list(map(float, col)), "width": w * s.size}
            if beads is not None: s.rein.update(beads=13, bead_a=list(map(float, beads[0])), bead_b=list(map(float, beads[1])))
        s.ringlet(s.pommel + V3(0, -.006, .012), .036, (0, 1, .2), w * .7, "body", col, kind=SKIN)

    def bridle(s, col, nose=.375, brow=.06, bit=(.50, -.048, .050), metal=IRON, w=.011, cheek=True, **kw):
        H = s.H; s.band(nose, w, col); s.band(brow, w, col, tilt=kw.get("tilt", .25))
        for sg in (-1, 1):
            c = A(H(bit[0], bit[1], sg * bit[2])); s.ringlet(c, .021, (1, 0, 0), .0045, "head", metal)
            if cheek:
                m = s.isin("head", "jaw"); P = s.P[m]; pts = []
                for u in np.linspace(0, 1, 14): q = A(H(brow + .02 + (bit[0] - brow - .03) * u, -.045 + (bit[1] + .045) * u)); n = (np.abs((P - q) @ H.fd) < .014) & (np.abs((P - q) @ H.up) < .014) & (P[:, 0] * sg > 0); pts.append(V3(sg * ((np.abs(P[n][:, 0]).max() if n.any() else .05) + .006), q[1], q[2]))
                Q = A(pts); Q[:, 0] = nd.gaussian_filter1d(Q[:, 0], 1.2, mode="nearest"); s.strap(Q, w * .85, col, up=[(sg, 0, 0)] * 14, bones="head")
        return H(bit[0], bit[1], bit[2] + .012)

    def eyes_in(s, iris, pupil="bar", lid=None, white=.12):
        """Wet eyes under heavy lids."""
        for at, r in s.eyes:
            at = A(at); o = unit([.90, .15, .36]); x = unit(np.cross([0, 1, 0], o)); u = np.cross(o, x); s.wet_eye(at, r, o, iris, pupil)
            c = s.c["skin"] * .55 if lid is None else A(lid)
            for a0, a1, th, open_ in ((-.35, np.pi + .30, .26, .70), (np.pi + .1, 2 * np.pi - .1, .13, -.62)):
                rows = [];
                for a in np.linspace(a0, a1, 11): h = np.sin(a) * abs(open_) if open_ > 0 else np.sin(a) * .66; d = unit(o + x * np.cos(a) * 1.25 + u * h); rows.append(tuple(at + d * r * 1.02) + (r * th * (.55 + .45 * abs(np.sin(a))),))
                s.tube(rows, "head", c, c, SKIN, sides=6, n=16, up=tuple(o), mirror=True)

    def fine_face(s, H, at, tall, long):
        """The head in clay twice as fine as the trunk's."""
        c = A([H(t, u) for t in (-.06, long) for u in (-tall, tall)]); s.faces = [((0, c[:, 1].min(), c[:, 2].min()), (.24 * H.k, c[:, 1].max(), c[:, 2].max()), .0046 * H.k, 9000, lambda p: (p - A(at)) @ H.fd + .01)]

    def finish(s, path, tris, at, legs=None):
        m = s.isin("body", "fl", "fr", "hl", "hr", "neck") & (s.code // 16 != HORN); s.C = s.C * (1 - (.18 if s.name == "ram" else .60) * m * ss(.97, .62, s.open))[:, None]      # shade in the furrows between the muscles
        s.last()
        if "wing" in s.solid: s.solid.setdefault("hair", []).extend(s.solid.pop("wing"))       # loose cloth moves like a mane
        s.meta = {"steed": True, "seat": [0., float(s.seat[1]), -float(s.seat[2])], "saddle_z": -at, "plan": s.plan, "rump": s.rump, "sprawl": s.plan.get("sprawl", False)}
        if getattr(s, "rein", None): s.meta["reins"] = s.rein
        s.write(path, tris)

    def measure(s, at):
        """The trunk under the saddle, for the gait and the collision box."""
        x, y, f = np.abs(s.P[:, 0]), s.P[:, 1], s.P[:, 2]; b = s.isin("body"); m = b & (np.abs(f - at) < .07); H, lo = y[m].max(), y[m].min(); D = (H - lo) / 2; s.cy = H - D; s.pivots["body"] = ("", V3(0, s.cy, 0)); s.plan = {"H": H, "L": float(f[b].max() - f[b].min()), "W": x[m].max(), "D": D, "belly": D}; q = b & (f < at - .3); s.rump = float(x[q].max()) if q.any() else x[m].max()


class HeadOn:
    """The frame of a face: t toward the nose, u up, x to the side, times k."""
    def __init__(s, at, ang, k): s.P, s.a, s.k = A(at), ang, k; s.fd, s.up = V3(0, np.sin(ang), np.cos(ang)), V3(0, np.cos(ang), -np.sin(ang))
    def __call__(s, t, u, x=0.): return tuple(s.P + (s.fd * t + s.up * u + V3(x, 0, 0)) * s.k)


# ------------------------------------------------------------------------------ the kirin
def kirin_body(s, leg=1., wide=1., deep=1., long=1., neck=1., reach=1., lift=0., limb=1., shin=1., head=1., nod=0., grown=None):
    """A deer-dragon. The numbers make it a pony, a racer or a war horse.
    leg, long, reach: lengths; wide, deep: the trunk; neck, limb, shin: thickness; lift: how upright the neck."""
    hk = head
    def W(p, on):
        x, y, f = p[:3]
        if on.startswith("neck"):
            r = V3(0, y - 1.30, f - .42); t = float(ss(.0, .40, y - 1.22)); a = lift * t; c, q = np.cos(a), np.sin(a); r = V3(0, r[1] * c + r[2] * q, r[2] * c - r[1] * q) * (1 + (reach - 1) * t); return (x * (neck * t + wide * (1 - t)), 1.30 + (leg - 1) + r[1] + (deep - 1) * .10, .42 * long + r[2])
        g = y * leg if y < 1. else y + leg - 1.
        if on == "body": g = 1.17 + leg - 1 + (y - 1.17) * deep
        return (x * wide, g, f * long)
    s.warp = W; s.inv = lambda P: (np.abs(P[:, 0]) / wide, np.where(P[:, 1] < leg, P[:, 1] / leg, P[:, 1] - leg + 1), P[:, 2] / long)
    P0 = A(W((0, 2.02, .90), "neck")); ang = -.66 + nod; H = s.H = HeadOn(P0, ang, hk); fd, up = H.fd, H.up
    R = lambda t, u, w, ru, rd, x=0.: H(t, u, x) + (w, ru, rd)
    L = lambda rows: ("L", rows); Ball = lambda c, r, a=0.: ("B", c, r, a)
    def add(on, sh, k=.04, **kw):
        low = on[0] in "fh" and on[1] in "*" and on[2:] in ("1", "2", "_foot", "_hoof")
        if on in ("head", "jaw"): kw_, kh = lambda p: tuple(p[:3]), (hk, hk, hk)
        else: kw_ = lambda p: W(p, on); kh = {"b": (wide, deep, deep), "n": (neck, neck, neck), "t": (1, 1, 1)}.get(on[0], (shin,) * 3 if low else (limb * wide ** .5, limb, limb))
        if sh[0] == "L": o = L_([kw_(r) + tuple(v * q for v, q in zip(r[3:], kh)) for r in sh[1]])
        else: o = B_(kw_(sh[1]), A(sh[2]) * (kh if len(kh) == 3 else 1), sh[3])
        s.use(limb=1. if on[0] in "fh" and on != "head" else 0.); s.add(on, o, k, **kw)
    def piv(k, par, at):
        if k in ("head", "jaw"): at = {"head": P0 + V3(0, -.02, 0) * hk, "jaw": A(H(.12, -.075))}[k]
        else: at = W(at, "neck" if k.startswith("neck") else "body" if k == "body" or k.startswith("tail") else "leg")
        s.pivot(k, par, at)
    # ---- joints (right side; the left is mirrored) --------------------------
    piv("body", "", (0, 1.11, 0))
    piv("neck", "body", (0, 1.30, .42)); piv("neck1", "neck", (0, 1.68, .72)); piv("head", "neck1", (0, 2.00, .90))
    piv("jaw", "head", (0, 1.89, .95))
    FL = [(.175, 1.08, .47), (.18, .90, .31), (.165, .47, .345), (.16, .17, .325), (.16, .085, .375)]
    HL = [(.15, 1.20, -.49), (.185, .91, -.30), (.165, .56, -.665), (.16, .18, -.645), (.16, .085, -.595)]
    for sd, sg in (("l", -1), ("r", 1)):
        for tag, J in (("f", FL), ("h", HL)):
            par = "body"
            for i, key in enumerate(["0", "1", "2", "_foot", "_hoof"]):
                k = tag + sd + key; piv(k, par, (sg * J[i][0], J[i][1], J[i][2])); par = k
    T = [(0, 1.37, -.74), (0, 1.27, -.93), (0, 1.08, -1.05), (0, .86, -1.10)]
    par = "body"
    for i, t in enumerate(T): piv("tail%d" % i, par, t); par = "tail%d" % i

    # ---- trunk: rows are x, y, f, half width, up, down -----------------------
    add("body", L([(0, 1.17, -.80, .07, .10, .12), (0, 1.17, -.70, .155, .205, .21), (0, 1.21, -.52, .205, .26, .24), (0, 1.20, -.30, .205, .235, .22),
                   (0, 1.15, -.05, .235, .25, .29), (0, 1.13, .15, .24, .295, .335), (0, 1.15, .32, .205, .345, .36), (0, 1.15, .46, .165, .29, .28), (0, 1.14, .57, .10, .18, .17)]), .05)
    add("body", L([(.03, 1.40, -.55, .05, .05, .04), (.045, 1.395, -.25, .055, .035, .05), (.04, 1.395, .05, .05, .035, .05), (.03, 1.45, .28, .04, .05, .05)]), .020)   # back muscle
    add("body", Ball((.115, 1.27, -.47), (.115, .165, .235), .15), .024)       # gluteal
    add("body", Ball((.055, 1.02, .50), (.08, .12, .12), -.4), .020)            # breast
    add("body", Ball((.13, 1.10, .02), (.125, .24, .30)), .040)                 # rib cage
    # ---- neck: deep at the chest, fine at the throat, arched -----------------
    add("neck", L([(0, 1.22, .34, .15, .235, .26), (0, 1.40, .52, .122, .205, .215), (0, 1.60, .675, .096, .158, .155), (0, 1.80, .79, .08, .128, .12)]), .07)
    add("neck1", L([(0, 1.70, .735, .087, .142, .135), (0, 1.88, .83, .077, .118, .112), (0, 2.00, .90, .073, .10, .10)]), .020)
    add("neck", L([(.075, 1.10, .50, .03, .04, .04), (.072, 1.40, .62, .028, .035, .035), (.055, 1.70, .80, .02, .03, .03)]), .016)   # neck strap muscle
    # ---- shoulder and fore limb ----------------------------------------------
    add("body", L([(.115, 1.42, .235, .035, .07, .07), (.155, 1.27, .33, .05, .105, .10), (.175, 1.09, .465, .055, .075, .075)]), .020)   # blade
    add("f*0", L([(.15, 1.25, .25, .045, .08, .09), (.175, 1.08, .275, .058, .10, .09), (.18, .93, .285, .05, .06, .06)]), .020)            # triceps
    add("f*0", L([(.175, 1.08, .47, .065, .07, .075), (.183, .97, .38, .062, .075, .075), (.18, .90, .31, .055, .07, .065)]), .020)        # upper arm
    add("f*1", L([(.178, .94, .31, .055, .075, .08), (.18, .80, .325, .062, .077, .08), (.173, .64, .338, .047, .056, .057), (.166, .52, .345, .035, .037, .039), (.165, .47, .345, .040, .043, .043)]), .018)
    add("f*1", Ball((.165, .475, .368), (.034, .045, .026)), .02)               # knee cap
    add("f*1", Ball((.166, .478, .305), (.02, .032, .02)), .02)                 # pisiform
    add("f*2", L([(.165, .46, .343, .036, .038, .040), (.163, .40, .338, .027, .027, .034), (.161, .28, .33, .026, .026, .034), (.16, .205, .325, .031, .032, .038), (.16, .17, .325, .033, .036, .04)]), .02)
    # ---- hind limb -------------------------------------------------------------
    add("h*0", L([(.135, 1.24, -.50, .085, .17, .17), (.165, 1.07, -.42, .088, .165, .15), (.183, .93, -.315, .068, .095, .095)]), .024)  # thigh
    add("h*0", L([(.095, 1.22, -.70, .065, .10, .09), (.14, 1.02, -.66, .065, .09, .085), (.165, .87, -.57, .048, .07, .06), (.17, .78, -.52, .03, .04, .035)]), .020)   # hamstrings
    add("h*0", Ball((.165, .90, -.46), (.05, .11, .11)), .020)
    add("h*0", Ball((.188, .925, -.275), (.04, .05, .04)), .03)                # stifle
    add("h*1", L([(.182, .92, -.32, .06, .09, .095), (.18, .80, -.43, .056, .07, .078), (.171, .68, -.555, .038, .043, .048), (.166, .59, -.645, .035, .04, .04), (.165, .56, -.665, .036, .043, .043)]), .018)
    add("h*1", L([(.168, .80, -.55, .014, .018, .018), (.165, .67, -.67, .012, .013, .013), (.165, .615, -.715, .02, .022, .022)]), .02)  # Achilles tendon
    add("h*1", L([(.172, .82, -.50, .022, .05, .05), (.167, .70, -.61, .017, .045, .045), (.165, .62, -.68, .016, .03, .03)]), .02)
    add("h*2", L([(.165, .62, -.715, .024, .026, .03), (.165, .56, -.685, .035, .045, .045), (.163, .48, -.665, .031, .036, .036), (.161, .34, -.655, .027, .028, .034), (.16, .22, -.648, .031, .032, .038), (.16, .18, -.645, .034, .037, .041)]), .02)
    add("f*0", L([(.168, 1.30, .335, .030, .05, .05), (.196, 1.14, .405, .038, .075, .07), (.204, 1.00, .385, .034, .05, .05)]), .012)      # deltoid
    add("f*1", L([(.196, .93, .345, .026, .03, .03), (.198, .82, .362, .032, .044, .046), (.180, .64, .362, .018, .02, .02)]), .010)
    add("h*0", L([(.170, 1.28, -.38, .045, .06, .07), (.208, 1.12, -.335, .056, .10, .09), (.204, .96, -.29, .034, .04, .04)]), .014)
    add("h*1", L([(.198, .88, -.34, .026, .03, .03), (.196, .79, -.415, .030, .044, .046), (.178, .66, -.56, .016, .018, .018)]), .010)
    # ---- pasterns and cloven hooves ---------------------------------------------
    for t, f in (("f", .325), ("h", -.645)):
        foot = t + "*_foot"
        add(foot, L([(.16, .17, f, .030, .032, .034), (.16, .12, f + .032, .029, .028, .030), (.16, .08, f + .055, .034, .033, .035)]), .015)
        add(foot, Ball((.135, .155, f - .042), (.011, .022, .012)), .01); add(foot, Ball((.185, .155, f - .042), (.011, .022, .012)), .01)   # dew claws
        for x in (-1, 1):
            add(t + "*_hoof", L([(.16 + x * .019, .078, f + .052, .021, .040, .038), (.16 + x * .024, .035, f + .066, .026, .052, .046), (.16 + x * .027, -.012, f + .08, .029, .066, .052)]), .006, floor=True)
    # ---- head --------------------------------------------------------------------
    add("head", L([R(-.03, .0, .062, .07, .075), R(.07, .005, .078, .085, .10), R(.17, .0, .078, .082, .105), R(.29, -.005, .056, .066, .078), R(.41, -.012, .045, .050, .050), R(.50, -.018, .046, .046, .044), R(.555, -.024, .036, .034, .034)]), .03)
    add("jaw", L([R(.15, -.075, .045, .03, .03), R(.30, -.072, .034, .026, .022), R(.43, -.066, .030, .022, .018), R(.515, -.062, .027, .02, .016)]), .016)
    add("head", Ball(H(.115, -.05, .052), (.030, .068, .072), ang), .025)         # cheek
    add("head", L([R(.085, .075, .022, .018, .02, .058), R(.14, .072, .026, .018, .02, .069), R(.19, .054, .02, .014, .016, .066), R(.225, .03, .012, .010, .012, .06)]), .014)   # brow
    add("head", L([R(.18, .062, .022, .018, .02), R(.32, .050, .019, .016, .02), R(.45, .030, .020, .014, .02)]), .025)    # bridge of the nose
    add("head", L([R(.205, .0, .014, .012, .014, .062), R(.30, .004, .010, .010, .012, .050)]), .02)                       # cheekbone
    add("head", L([R(.44, .004, .016, .020, .022, .030), R(.505, .012, .020, .024, .026, .034), R(.535, .004, .016, .018, .020, .030)]), .010)        # nostril wing
    add("head", L([R(.34, -.030, .016, .014, .012, .034), R(.45, -.036, .020, .018, .014, .030), R(.53, -.038, .020, .018, .014, .016)]), .008)        # the upper lip, soft over the lower
    add("jaw", L([R(.42, -.072, .016, .014, .014, .014), R(.505, -.070, .017, .016, .016, .010)]), .008)        # and the lower
    add("head", L([R(.13, -.030, .012, .016, .020, .070), R(.22, -.018, .010, .012, .014, .062), R(.33, -.006, .008, .009, .010, .048)]), .008)        # the ridge of the cheek down to the mouth
    add("head", Ball(H(.158, .034, .080), (.018, .024, .031), ang), .012, cut=True)                                        # eye socket
    add("head", L([R(.512, .024, .010, .006, .006, .046), R(.528, .012, .014, .009, .009, .044), R(.520, -.002, .012, .006, .006, .046)]), .004, cut=True)                                        # nostril, a comma
    add("head", L([R(.27, -.046, .10, .0042, .0042), R(.42, -.054, .10, .0048, .0048), R(.60, -.056, .10, .005, .005)]), .004, cut=True)   # mouth
    s.eyes = [(H(.160, .034, .0620), .0262 * hk)]
    T = [W(t, "body") for t in T]; T.append(W((0, .74, -1.10), "body")); s.dock = T
    for i in range(4):
        r0, r1 = .052 - i * .009, .052 - (i + 1) * .009; s.use(limb=0.); s.add("tail%d" % i, L_([tuple(A(T[i]) + ([0, -.01, .04] if i == 0 else 0)) + (r0,) * 3, tuple(T[i + 1]) + (r1,) * 3]), .03)
    s.crest = spline([W((0,) + c, "neck") for c in ((1.50, .30), (1.575, .41), (1.70, .535), (1.85, .655), (1.985, .77), (2.085, .865), (2.11, .95))], 80)
    s.fine_face(H, P0, .26, .68)
    if grown: grown(W, P0)
    s.sculpt(.0095 if not grown else .0085, (-.02, -.03, T[4][2] - .2), (max(.42, .36 * wide), float(H(0, .30)[1]), float(H(.66, 0)[2]) + .05))
    P, N = s.P, s.N; x, y, f = s.inv(P); neck_ = s.isin("neck"); head_ = s.isin("head", "jaw"); leg_ = s.isin("fl", "fr", "hl", "hr"); s.leg_ = leg_
    ax = spline([W((0,) + c, "neck") for c in ((1.22, .34), (1.40, .52), (1.60, .675), (1.80, .79), (2.0, .90))], 60)[:, 1:]; di = ((P[:, None, 1:] - ax[None]) ** 2).sum(2).argmin(1); tn = np.gradient(ax, axis=0); tn /= np.linalg.norm(tn, axis=1)[:, None]
    ns = ((P[:, 1] - ax[di, 0]) * tn[di, 1] - (P[:, 2] - ax[di, 1]) * tn[di, 0]) / neck; hu = (P - P0) @ up / hk; ht = (P - P0) @ fd / hk
    be = ss(1.04, .86, y) * ~leg_ * ~head_ * ~s.isin("tail") + np.where(neck_, ss(.0, -.13, ns), 0); be = np.maximum(be, s.isin("body") * ss(.42, .53, f) * ss(.15, .07, x) * ss(1.42, 1.30, y)); be = np.maximum(be, np.where(head_, ss(-.035, -.085, hu), 0)); s.m_belly = np.maximum(be, np.where(leg_, ss(.165, .10, x) * ss(.6, .85, y), 0))
    s.m_low = np.where(leg_ | s.isin("body"), ss(.80, .42, y), 0); e = np.linalg.norm(np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - A(s.eyes[0][0]), axis=1) / hk; s.m_muz = np.maximum(np.where(head_, ss(.36, .50, ht), 0), ss(.050, .034, e)); s.m_hoof = np.where(s.isin("fl_hoof", "fr_hoof", "hl_hoof", "hr_hoof"), ss(.092, .078, y), 0)
    s.m_back = np.where(neck_, ss(.02, .10, ns), np.where(head_, ss(.03, .06, hu), np.where(leg_, 0, ss(1.26, 1.40, y)))); s.m_neck = neck_ * 1.; s.ns, s.hu, s.ht, s.y, s.f = ns, hu, ht, y, f
    s.code[s.m_hoof > .5] = HORN * 16


def coat(s, belly, low, muzzle, hoof, k=(1, 1, 1)):
    s.shade(low, s.m_low * k[1]); s.shade(belly, s.m_belly * k[0]); s.shade(muzzle, s.m_muz * k[2]); s.shade(hoof, s.m_hoof)


def scaled(s, where, col, edge=None):
    """Scales among the hair: a clean but broken border."""
    m = where + (s.noise(26.) - .5) * .5 > .5; m &= s.m_hoof < .5; s.code[m] = SCALE * 16; s.shade(col, m * .85)
    if edge is not None: s.mottle(edge, 14., .45, .65, .5, on=m)


def ears(s, col, inner, long=1., out=1.):
    H = s.H; piv = A(H(.035, .06, .062))
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("ear_" + sd, "head", piv * [sg, 1, 1])
    rows = [H(.035, .06, .062) + (.018,), H(.005, .062 + .035 * long, .062 + .040 * out) + (.034,), H(-.02 - .025 * long, .06 + .068 * long, .062 + .09 * out) + (.034,), H(-.02 - .10 * long, .06 + .080 * long, .062 + .14 * out) + (.019,), H(-.02 - .15 * long, .06 + .072 * long, .062 + .17 * out) + (.002,)]
    R_ = spline(rows, 12); C = R_[:, :3]; w = R_[:, 3] * H.k; t_ = np.gradient(C, axis=0); t_ /= np.linalg.norm(t_, axis=1)[:, None]; open_ = H.fd * .75 + V3(.55, 0, 0) + H.up * .1; G = []
    for i in range(12):
        o = unit(open_ - t_[i] * (open_ @ t_[i])); q = np.cross(t_[i], o); G.append([C[i] + (q * np.sin(a) + o * (np.cos(a) * .8 + .35)) * w[i] for a in np.linspace(-1.35, 1.35, 9) + np.pi])
    G = A(G); P = G.reshape(-1, 3); I = np.array([t for i in range(11) for j in range(8) for t in ([i * 9 + j, i * 9 + j + 1, i * 9 + j + 9], [i * 9 + j + 1, i * 9 + j + 10, i * 9 + j + 9])]); N = np.concatenate([[unit(g - C[i] - unit(open_) * w[i] * .35) for g in G[i]] for i in range(12)])
    tip = np.repeat(np.linspace(0, 1, 12) ** 2, 9)[:, None]; s.mesh(P, N, I, "ear_*", col, FUR, cols=light(col, .06) * (1 - tip * .25), mirror=True); s.mesh(P - N * .004, -N, I[:, ::-1], "ear_*", inner, SKIN, cols=A(inner) * (1 - tip * .4), mirror=True, open_=.75)
    for k in range(7): t = s.rng.uniform(.05, .35); i = int(t * 11); c = C[i] - open_ * 0; s.tube([tuple(c) + (.005,), tuple(c + open_ * .02 + t_[i] * .03) + (.005,), tuple(c + open_ * .012 + t_[i] * .06 + s.rng.normal(size=3) * .006) + (.0008,)], "ear_*", light(inner, .2), light(inner, .5), FUR, sides=3, n=4, mirror=True)


def antler(s, rows, col, tip, r=1., n=16, sides=8, kind=BARK, bones="head"):
    s.tube([s.H(*q[:3]) + (q[3] * r * s.H.k,) for q in rows], bones, col, tip, kind, sides=sides, n=n, mirror=True, ridge=.05 if kind == BARK else 0.)


def feather(s, bone, at, ln, r, n, col, tip, back=.75, spread=.016):
    """Long hair behind a joint."""
    for sd, sg in (("r", 1), ("l", -1)):
        c = A(s.warp(at, "leg"))
        for k in range(n):
            o = s.rng.uniform(-1, 1); q = ln * s.rng.uniform(.7, 1.15); p = c + V3(o * spread, s.rng.uniform(-.05, .05), -.004); rows = [tuple(p) + (r * .8,), tuple(p + V3(o * .012, -.12, -.32 * back) * q) + (r,), tuple(p + V3(o * .10, -.5, -.62 * back) * q) + (r * .7,), tuple(p + V3(o * .16, -.95, -.62 * back) * q) + (.0008,)]
            s.lock([(v[0] * sg,) + v[1:] for v in rows], bone.replace("*", sd), col * s.rng.uniform(.8, 1.1), tip * s.rng.uniform(.85, 1.1), n=7)


def boots(s, col, tip, n=26, ln=.20, r=.016):
    """Feathered feet: hair all round the fetlock, falling over the hoof."""
    for t, f in (("f", .325), ("h", -.645)):
        for sd, sg in (("r", 1), ("l", -1)):
            c = A(s.warp((.16, .215, f), "leg"))
            for k in range(n):
                a = 2 * np.pi * (k + s.rng.random()) / n; o = V3(np.sin(a), 0, np.cos(a)); q = ln * s.rng.uniform(.75, 1.15); p = c + o * .030 + V3(0, s.rng.uniform(-.03, .06), 0); s.lock([tuple((p - o * .008) * [sg, 1, 1]) + (r * .7,), tuple((p + o * .022 - [0, q * .3, 0]) * [sg, 1, 1]) + (r * 1.1,), tuple((p + o * .048 - [0, q * .72, 0]) * [sg, 1, 1]) + (r * .8,), tuple((p + o * .058 - [0, q, 0]) * [sg, 1, 1]) + (.001,)], t + sd + "_foot", col * s.rng.uniform(.8, 1.08), tip * s.rng.uniform(.9, 1.1), n=7, up=tuple(o * [sg, 1, 1]), flat=.6)


def on_crest(s, t):
    b = {"neck": max(0, 1 - t * 1.9), "neck1": min(t * 1.9, max(0, (1.02 - t) * 3), 1), "head": max(0, (t - .82) * 5)}; return {k: v for k, v in b.items() if v > 0} or {"head": 1}


def mane(s, cols, tips, n=110, ln=(.24, .27), side=0., r=1., up=.05, wave=1., t0=0., t1=1., fall=0.):
    """Locks from the crest of the neck. side -1..1: which way it falls; fall: how close it hangs to the neck."""
    cr = s.crest; ct = np.gradient(cr, axis=0); ct /= np.linalg.norm(ct, axis=1)[:, None]
    for k in range(n):
        t = t0 + (t1 - t0) * (k + s.rng.random()) / n; i = int(min(t, 1) * 79); c, d = cr[i], ct[i]; out = V3(0, d[2], -d[1]); out = out * np.sign(out[1] - out[2]); q = (ln[0] + ln[1] * np.sin(np.pi * min(t * 1.02, 1)) ** .8) * s.rng.uniform(.8, 1.2); sg = np.sign(s.rng.uniform(-1, 1) + side * 1.2) or 1; sx = sg * s.rng.uniform(.3, 1.); wv = s.rng.uniform(.6, 1.2) * wave
        dn = -d * (1 - fall) + V3(0, -1, 0) * fall; dn = unit(dn); w = .060 + fall * .055
        at = lambda o, l, x: c + out * o + dn * q * l + V3(x, 0, 0); j = s.rng.integers(len(cols)); m = s.rng.uniform(.82, 1.12)
        rows = [tuple(at(-.03, 0, sx * .012)) + (.020 * r,), tuple(at(up * wv, .06, sx * w * .5)) + (.027 * r,), tuple(at(up * 1.5 * wv - fall * .06, .36, sx * w * 1.15)) + (.025 * r,), tuple(at(up * .9 * wv - fall * .09, .68, sx * w * 1.7)) + (.017 * r,), tuple(at(up * 1.6 * wv - fall * .10, 1.05, sx * w * 1.85)) + (.001,)]
        s.lock(rows, on_crest(s, t), A(cols[j]) * m, A(tips[j % len(tips)]) * m, n=9, flat=1.9 - fall * .9, soft=unit(out + V3(sx * .8, 0, 0)))


def forelock(s, cols, tips, n=13, ln=1., down=False):
    H = s.H
    for k in range(n):
        x = s.rng.uniform(-1, 1); q = ln * s.rng.uniform(.8, 1.2); j = s.rng.integers(len(cols)); m = s.rng.uniform(.85, 1.1)
        rows = [H(.04 - abs(x) * .02, .085, x * .025) + (.013,), H(.09, .115, x * .045) + (.018,), H(.09 + .10 * q, .095 - .01 * q, x * .062) + (.014,), H(.09 + .19 * q, .065 - .02 * q, x * .066) + (.001,)] if down else [H(.075 - abs(x) * .03, .07, x * .03) + (.014,), H(.085, .115 + .02 * q, x * .045) + (.019,), H(.02, .15 * q, x * .07) + (.015,), H(-.10 * q, .15 * q, x * .10) + (.001,)]
        s.lock(rows, "head", A(cols[j]) * m, A(tips[j % len(tips)]) * m, n=9, flat=.6, soft=H.up)


def beard(s, cols, tips, n=30, ln=1.):
    H = s.H
    for k in range(n):
        u = s.rng.random(); q = (.10 + .13 * u) * s.rng.uniform(.75, 1.2) * ln; x = s.rng.uniform(-1, 1); p = A(H(.16 + u * .33, -.075, x * .02)); w = s.rng.uniform(.6, 1.2); j = s.rng.integers(len(cols)); s.lock([tuple(p) + (.010,), tuple(p + V3(x * .012, -.38 * q, -.10 * q)) + (.0125,), tuple(p + V3(x * .018, -.75 * q, -.34 * q * w)) + (.009,), tuple(p + V3(x * .012, -1.1 * q, -.42 * q * w)) + (.0008,)], "jaw", A(cols[j]) * .9, tips[j % len(tips)], n=8, flat=.7)


def barbel(s, col, tip):
    H = s.H; s.tube([H(.485, -.012, .040) + (.0060,), H(.50, -.030, .058) + (.0055,), H(.47, -.085, .072) + (.0045,), H(.42, -.15, .070) + (.0034,), H(.38, -.21, .060) + (.0022,), H(.33, -.255, .068) + (.0006,)], "head", col, tip, SKIN, sides=6, n=16, mirror=True)


def brush(s, cols, tips, n=100, ln=(.30, .24), r=1., fall=1., s0=0.):
    """The tail: a short dock clothed in long hair."""
    dock = spline(s.dock, 60)
    for k in range(n):
        u = s0 + (1 - s0) * s.rng.random() ** .8; i = int(u * 58); p = dock[i]; d = unit(dock[i + 1] - p); j = min(int(u * 4), 3); a = s.rng.uniform(0, 2 * np.pi); side = V3(np.cos(a), 0, 0) + np.cross([1, 0, 0], d) * np.sin(a); q = (ln[0] + ln[1] * u) * s.rng.uniform(.75, 1.1); w = s.rng.uniform(.015, .023) * r; z = s.rng.uniform(-1, 1); c = s.rng.integers(len(cols)); m = s.rng.uniform(.8, 1.1)
        s.lock([tuple(p + side * .01) + (w * .7,), tuple(p + d * q * .25 + side * .05 - [0, .02, 0]) + (w * 1.15,), tuple(p + d * q * .5 + side * .07 + V3(z * .02, -q * .18 * fall, 0)) + (w * 1.1,), tuple(p + d * q * .66 + side * .06 + V3(z * .04, -q * .36 * fall, -.02)) + (w * .7,), tuple(p + d * q * .74 + side * .05 + V3(z * .06, -q * .52 * fall, -.10 - .05 * z)) + (.0008,)], "tail%d" % j, A(cols[c]) * m, A(tips[c % len(tips)]) * m, up=tuple(side), flat=.7, n=8)


# ---------------------------------------------------------------------------- the four kirins
def pony():
    """A moor pony in its winter coat: short, round, feathered, heather caught in its mane."""
    c, cream, tan = V3(.215, .118, .062), V3(.45, .39, .31), V3(.40, .27, .16)
    s = Steed("pony", c, .88); r = s.rng; kirin_body(s, leg=.86, wide=1.16, deep=1.10, long=.98, neck=1.30, reach=.86, lift=-.10, limb=1.12, shin=1.18, head=1.04, nod=.04)
    coat(s, tan, V3(.12, .070, .045), V3(.34, .22, .14), V3(.13, .11, .10), k=(.75, .8, .7)); s.mottle(dark(c, .35), 4., amt=.45); s.mottle(tan, 7., .55, .7, .35, on=s.isin("body")); s.shade(cream, s.isin("jaw") * .25)
    s.shade(cream, np.where(s.isin("head"), ss(.030, .012, np.abs(s.P[:, 0]) + .10 * np.abs(s.ht - .22)) * ss(.05, .08, s.ht) * ss(.0, .03, s.hu), 0) * .9)                     # a star and a stripe
    s.measure(.0); s.rng = np.random.default_rng(5)
    fl = lambda p, n: (0, -.55, -.8)
    s.tufts(260, lambda P, N, b: s.isin("body") * ss(1.35, .95, s.y) * ss(-.7, .3, N[:, 1] + .9), .115, .019, None, light(c, .16), lift=.18, flow=lambda p, n: (0, -1, -.45), seg=3)
    s.tufts(105, lambda P, N, b: s.isin("neck", "jaw") * ss(.05, -.06, s.ns) + s.isin("jaw") * .5, .135, .018, None, light(tan, .15), lift=.14, flow=lambda p, n: (0, -1, -.25))
    s.tufts(95, lambda P, N, b: s.isin("fl0", "fr0", "fl1", "fr1", "hl0", "hr0", "hl1", "hr1") * 1., .090, .016, None, None, lift=.15, flow=lambda p, n: (0, -1, -.35))
    ears(s, c, tan, long=.80); vel, old = V3(.30, .20, .125), V3(.52, .40, .27)
    antler(s, [(.075, .07, .043, .026), (.045, .15, .066, .024), (-.02, .24, .115, .022), (-.05, .33, .150, .019), (-.03, .40, .150, .010)], vel, old, kind=FUR); antler(s, [(.040, .16, .070, .019), (.095, .215, .095, .017), (.115, .275, .098, .008)], vel, old, n=9, kind=FUR)
    M = [cream, V3(.50, .37, .23), V3(.66, .54, .38)]; Tp = [V3(.72, .61, .45), V3(.62, .49, .32)]
    mane(s, M, Tp, n=110, ln=(.26, .22), side=.55, r=1.12, fall=.85, wave=1.); mane(s, M, Tp, n=40, ln=(.10, .05), r=1., t0=.1, up=.07, wave=.8); forelock(s, M, Tp, n=22, ln=1.25, down=True); beard(s, M, Tp, n=16, ln=.6); brush(s, M, Tp, n=85, ln=(.36, .26), r=1.45, fall=1.15); boots(s, cream, light(cream, .15), n=20, ln=.21, r=.022)
    for k in range(11):                                                      # heather
        t = r.uniform(.25, .95); i = int(t * 79); at = s.crest[i] + V3(r.uniform(.03, .10) * (1 if r.random() < .75 else -1), r.uniform(-.07, .04), -.02); d = unit(r.normal(size=3) * .5 + V3(0, .3, -.6)); b = on_crest(s, t); s.tube([tuple(at) + (.004,), tuple(at + d * .09) + (.002,)], b, (.16, .14, .07), None, BARK, sides=4, n=3)
        for j in range(7): s.ball(at + d * (.03 + .010 * j) + r.normal(size=3) * .007, .0085, b, mix((.40, .20, .42), (.56, .34, .52), r.random()), SKIN, seg=6, rings=4)
    red, wool, moss = V3(.36, .085, .060), V3(.56, .47, .34), V3(.20, .225, .105)
    def pat(u, v, a, x, d): q = abs(x); return wool if .23 < q < .245 or .36 < q < .375 else moss if .245 < q < .36 and int((a + 1) / .045 + (q - .245) / .030) % 2 else red if q < .23 or q > .375 else wool
    s.tack(.0, red, V3(.20, .115, .065), trim=V3(.40,.30,.19), pattern=pat, pad=V3(.60, .53, .42), skirt=.44, lift=.010); s.blanket_roll(.385, .068, .30, (moss, moss, wool, moss, red)); s.bag(.43, .29, (.115, .10, .058), V3(.27, .17, .10), V3(.21, .125, .07))
    e = s.bridle(V3(.17, .095, .05), w=.012); s.reins(V3(.19, .11, .06), e, w=.009, beads=(V3(.55, .42, .25), V3(.36, .085, .06), V3(.20, .225, .105)))
    s.tassel(s.H(.18, -.115, 0), .07, .022, "jaw", red); s.finish(sys.argv[1] + "/pony.bin", 22000, 0.); return s


def courser():
    """A dappled racer with a plaited mane and lyre horns. Everything on it that could be left off was."""
    c, pale, slate = V3(.42, .45, .47), V3(.70, .71, .70), V3(.115, .135, .160); jade, jl = V3(.10, .235, .215), V3(.38, .53, .46)
    s = Steed("courser", c, 1.); r = s.rng; kirin_body(s, leg=1.10, wide=.88, deep=.90, long=1.03, neck=1.0, reach=1.02, lift=-.16, limb=1.0, shin=.95, head=1.10, nod=.10)
    coat(s, pale, slate, slate, V3(.10, .11, .12), k=(.7, 1., .85)); D = s.noise(13., 2) * .75 + s.noise(27., 4) * .25; on = (s.isin("body", "hl0", "hr0", "fl0", "fr0") * 1.); s.shade(slate, on * ss(.62, .40, D) * .50 * ss(.75, 1.1, s.y)); s.shade(pale, on * ss(.52, .70, D) * .75); s.shade(slate, s.isin("neck", "head") * ss(-.05, .05, s.ns + s.hu * s.isin("head")) * .35)
    scaled(s, s.m_back * np.where(s.isin("neck"), 1., .0) + np.where(s.isin("body"), ss(1.33, 1.42, s.y) * 1., 0) + np.where(s.isin("head"), s.m_back * ss(.34, .20, s.ht), 0), jade, jl); s.measure(.0); s.rng = np.random.default_rng(6); r = s.rng
    ears(s, slate, V3(.45, .40, .38), long=1.15); horn, tip = V3(.20, .175, .15), V3(.66, .62, .54)
    antler(s, [(.075, .07, .043, .021), (.02, .16, .070, .019), (-.10, .25, .125, .017), (-.26, .31, .150, .014), (-.42, .40, .125, .010), (-.52, .52, .085, .002)], horn, tip, n=26, kind=HORN); antler(s, [(-.07, .235, .115, .013), (-.10, .33, .150, .010), (-.17, .41, .155, .002)], horn, tip, n=10, kind=HORN)
    ink, sea = V3(.075, .115, .125), V3(.36, .50, .48); band_ = V3(.60, .47, .22); cr = s.crest; ct = np.gradient(cr, axis=0); ct /= np.linalg.norm(ct, axis=1)[:, None]
    for k in range(10):                                                    # ten plaits, hung on the off side
        t = .06 + .085 * k; i = int(t * 79); a = cr[i]; ln = .20 + .10 * np.sin(np.pi * t); n0 = V3(.80, .25, -.1); b = s.on_skin(a); w = .086 * .86; nw = np.interp(t, [0, 1], [.120, .062])
        s.plait([tuple(a + V3(.0, .012, 0)), tuple(a + V3(nw * .85, -.012, -.004)), tuple(a + V3(nw * 1.12, -ln * .45, -.012)), tuple(a + V3(nw * 1.16, -ln, .0))], .0150, b, ink, mix(ink, sea, .55), tie=band_, twists=6)
    P0 = [tuple(cr[i] + V3(0, .016, 0)) for i in range(2, 78, 6)]; s.plait(P0, .021, lambda t: s.on_skin(cr[int(round(2 + 72 * t))]), ink, ink * 1.4, twists=13, lies=True); q = s.solid["hair"]                       # and one that runs the length of the crest
    for part in q[-9:]: part["B"] = [on_crest(s, float(np.clip((p[1] - cr[0][1]) / (cr[-1][1] - cr[0][1]), 0, 1))) for p in part["P"]]
    forelock(s, [ink], [sea], n=9, ln=1.); brush(s, [ink, ink * 1.3], [sea, mix(ink, sea, .6)], n=85, ln=(.34, .36), r=.95, fall=1.1); feather(s, "f*2", (.16, .20, .292), .10, .009, 7, slate, slate * 1.4); feather(s, "h*2", (.16, .21, -.678), .10, .009, 7, slate, slate * 1.4); barbel(s, slate, jl)
    blue, cr_ = V3(.085, .130, .235), V3(.62, .57, .45)
    def pat(u, v, a, x, d): z = abs(x); return cr_ if .034 < d < .041 else jl * .8 if z > .30 and abs(((a + 1) % .09) - .045) + abs(z - .41) * .9 < .028 else blue
    s.tack(.0, blue, V3(.135, .085, .060), trim=SILVER, metal=SILVER * .8, pattern=pat, long=.88, skirt=.40, point=.16, high=.72, seam=band_ * .8, horn=False)
    M = s.feel(.18, .62, "body", "neck", "fl0", "fr0"); k = 1.                                       # a breast strap, light as a ribbon
    e = s.bridle(V3(.12, .075, .055), w=.008, metal=SILVER * .8); s.reins(V3(.14, .085, .06), e, w=.0075, sag=.04)
    for sg in (-1, 1):                                                       # ribbons at the browband
        for j in range(2): p = A(s.H(.06, .02, sg * .092)); s.tube([tuple(p) + (.011,), tuple(p + V3(sg * .02, -.07, -.03 - .02 * j)) + (.012,), tuple(p + V3(sg * .012, -.15 - .03 * j, -.05 - .03 * j)) + (.010,)], "head", (blue * 1.5, jl)[j], None, SKIN, sides=4, n=7, flat=.15, up=(1, 0, 0), surf="hair")
    s.finish(sys.argv[1] + "/courser.bin", 24000, 0.); return s


def quilt(col, line, gold):
    """Quilted linen: lozenges, darker in the seams."""
    def f(a, x, d):
        p, q = (a + x) / .15 % 1, (a - x) / .15 % 1; e = min(p, 1 - p, q, 1 - q); return gold if d < .022 else dark(col, .45) if d < .032 else mix(line, light(col, .10), float(ss(.02, .22, e)))
    return f


def destrier():
    """A war kirin: broad as a door, broken horns capped in iron, in the barding it came home in."""
    c, ash, iron = V3(.050, .044, .045), V3(.17, .135, .120), V3(.44, .43, .42); wine, dun = V3(.27, .055, .050), V3(.40, .33, .22)
    s = Steed("destrier", c, 1.13); r = s.rng; kirin_body(s, leg=.98, wide=1.14, deep=1.08, long=1.02, neck=1.32, reach=.98, lift=.10, limb=1.12, shin=1.16, head=1.05, nod=-.08)
    coat(s, ash, c * .7, V3(.16, .125, .12), V3(.115, .105, .10), k=(.55, .8, .8)); s.mottle(ash, 5., .55, .7, .35); scaled(s, np.where(s.isin("body"), ss(1.05, 1.25, s.y), 0) + np.where(s.isin("neck"), ss(-.04, .03, s.ns), 0) + s.isin("head") * s.m_back * .9, V3(.090, .085, .095), iron); s.measure(.0); s.rng = np.random.default_rng(8); r = s.rng
    for k in range(7):                                                     # old cuts
        i = s.spot(s.isin("neck", "fl0", "fr0", "hl0", "hr0") * 1.); at = s.P[i]; d = unit(np.cross(s.N[i], r.normal(size=3))); m = np.abs((s.P - at) @ np.cross(s.N[i], d)) + .25 * np.maximum(np.abs((s.P - at) @ d) - .05, 0); s.shade(V3(.34, .24, .22), ss(.011, .004, m) * (np.linalg.norm(s.P - at, axis=1) < .11) * .8)
    ears(s, c, V3(.30, .20, .18), long=.85); horn, tip = V3(.115, .095, .085), V3(.36, .30, .235)
    antler(s, [(.075, .07, .046, .034), (.030, .17, .085, .031), (-.06, .27, .150, .028), (-.13, .37, .200, .022), (-.14, .47, .210, .015)], horn, tip, n=18, sides=9, kind=HORN); antler(s, [(.045, .15, .070, .023), (.115, .215, .105, .019), (.185, .285, .110, .004)], horn, tip, n=9, kind=HORN); antler(s, [(-.10, .325, .180, .019), (-.20, .38, .245, .015), (-.27, .47, .265, .003)], horn, tip, n=9, kind=HORN)
    for q, rr, u in (((-.13, .46, .209), .021, (-.10, 1., .1)),): s.tube([s.H(*q) + (rr,), s.H(q[0] - .001, q[1] + .055, q[2] + .004) + (rr * .92,), s.H(q[0] - .001, q[1] + .062, q[2] + .004) + (.002,)], "head", iron, light(iron, .15), METAL, sides=9, n=6, mirror=True)
    s.tube([s.H(-.01, .215, .115) + (.036,), s.H(-.030, .240, .130) + (.036,)], "head", iron, iron, METAL, sides=9, n=3, mirror=True)
    ember, coal = V3(.40, .115, .050), V3(.095, .045, .040)                        # hogged: cut short, stood on end
    mane(s, [coal, V3(.13, .055, .045)], [ember, V3(.30, .075, .045)], n=150, ln=(.07, .05), r=1.05, up=.115, wave=.75); forelock(s, [coal], [ember], n=8, ln=.7); brush(s, [coal, V3(.14, .06, .05)], [ember, V3(.27, .07, .045)], n=100, ln=(.28, .22), r=1.1, fall=1.1); boots(s, coal, V3(.20, .10, .08), n=26, ln=.17, r=.017);
    k = 1 / s.size; Q = quilt(wine, V3(.10, .018, .02), dun)
    s.M = s.feel(-.86, .30, "body", "neck", "hl0", "hr0", "tail0"); G, C = [], []                                       # the rump cloth
    fs = np.linspace(-.70, -.19, 34); half = .66
    for i, f in enumerate(fs):
        gr, cr = [], []
        for x in np.linspace(-1, 1, 81):
            tear = .035 * np.sin(x * 23) * np.sin(x * 9 + 2) * (abs(x) > .6); q = x * (half + tear); p = s.across(s.M, f, q * k, .016 * k, hang=1.35, flare=.16); fold = ss(.45, 1., abs(x)) * .016 * np.sin(f * 34 + np.sign(x)); p = p + V3(np.sign(x) * fold, 0, 0); gr.append(p); cr.append(Q(f / k, q, min((half - abs(q)), (f - fs[0]) / k + .001, (fs[-1] - f) / k + .001)))
        G.append(gr); C.append(cr)
    s.lined(G, C, V3(.20, .15, .10))
    m_ = s.isin("body", "neck", "fl0", "fr0"); P = s.P[m_]; G, C = [], []; at0 = .16                                # and the breast cloth, round the front
    ya, yb = 1.36, .80; ys = np.linspace(ya, yb, 16); yw = np.linspace(-1.75, 1.75, 57); az = np.arctan2(P[:, 0], P[:, 2] - at0); rd = np.hypot(P[:, 0], P[:, 2] - at0); RR = np.zeros((16, 57))
    for i, y in enumerate(ys):
        for j, a in enumerate(yw): m = (np.abs(P[:, 1] - max(y, .92)) < .03) & (np.abs(az - a) < .07); RR[i, j] = rd[m].max() if m.any() else np.nan
    for i in range(16): v = RR[i]; g = ~np.isnan(v); RR[i] = np.interp(np.arange(57), np.where(g)[0], v[g]) if g.any() else RR[i - 1]
    RR = nd.gaussian_filter(np.maximum.accumulate(nd.median_filter(RR, 5), 0) * .25 + RR * .75, 1.3)
    for i, y in enumerate(ys):
        gr, cr = [], []
        for j, a in enumerate(yw): lo = ss(.4, 1., i / 15); d = RR[i, j] + .018 * k + lo * (.008 + .010 * np.sin(a * 13)); yy = y + .10 * ss(.7, 1.75, abs(a)) * (1 - i / 15) - .13 * np.cos(a) ** 3 * lo; gr.append(V3(np.sin(a) * d, yy, at0 + np.cos(a) * d)); cr.append(Q(a * .33, y, min((yb - y) * -1, ya - y + .001, (1.75 - abs(a)) * .33 + .001)))
        G.append(gr); C.append(cr)
    s.lined(G, C, V3(.20, .15, .10))
    for row in range(3):                                                    # three steel lames over it, held by a boss
        g, cc = [], []; y0 = 1.30 - row * .105
        for t in np.linspace(0, 1, 6):
            y = y0 - t * .135; i = np.clip((ya - y) / (ya - yb) * 15, 0, 14.99); q = []
            for a in np.linspace(-1.02 + row * .10, 1.02 - row * .10, 33): j = np.clip((a + 1.75) / 3.5 * 56, 0, 55.99); d = float(nd.map_coordinates(RR, [[i], [j]], order=1)[0]) + (.044 - .014 * t + .012 * (t > .85)) * k; q.append(V3(np.sin(a) * d, y - .055 * np.cos(a) ** 3, at0 + np.cos(a) * d)); cc.append(BRASS * .6 if t > .85 or abs(abs(a) - 1.02 + row * .10) < .04 else iron * (.34 + .16 * t))
            g.append(q)
        s.lined(g, A(cc).reshape(6, 33, 3), dark(iron, .6), kind=METAL)
        for a in (-.80, -.4, .4, .8): j = (a + 1.75) / 3.5 * 56; i = (ya - y0 + .02) / (ya - yb) * 15; d = float(nd.map_coordinates(RR, [[max(i, 0)], [j]], order=1)[0]) + .050 * k; s.ball((np.sin(a) * d, y0 - .022 - .055 * np.cos(a) ** 3, at0 + np.cos(a) * d), .0095, "body", BRASS, METAL, seg=7, rings=4)
    d = float(RR[4, 28]); bo = V3(0, 1.10, at0 + d + .055); s.ball(bo, (.052, .052, .022), "body", BRASS, METAL, seg=14, rings=7); s.spike(bo, (0, 0, 1), .020, .075, "body", iron, light(iron, .3), sides=8, kind=METAL)
    s.tack(.0, wine, V3(.115, .070, .050), long=.92, skirt=.40, high=1.45, pattern=lambda u, v, a, x, d: Q(a, x, d), seam=dun, horn=False, lift=.016)
    H = s.H; P = s.P[s.isin("head")]; G, C = [], []; ts = np.linspace(.085, .44, 15)                                 # the chanfron: beaten plate down the face
    for i, t in enumerate(ts):
        w = np.interp(t, [.085, .15, .22, .32, .44], [.052, .070, .050, .042, .030]); gr = []
        for u in np.linspace(-1, 1, 15): x = u * w; m = (np.abs((P - H.P) @ H.fd / H.k - t) < .015) & (np.abs(P[:, 0] / H.k - x) < .012); h = ((P[m] - H.P) @ H.up / H.k).max() if m.any() else .05; gr.append(A(H(t, h + .011 + .010 * (1 - abs(u)) ** 1.5, x))); C.append(BRASS * .85 if abs(u) > .9 or i in (0, 14) else iron * (.52 if abs(u) < .1 else .40))
        G.append(gr)
    G = nd.gaussian_filter(A(G), (1, 1, 0), mode="nearest"); s.shell(G, "head", iron, METAL, C=np.clip(A(C), 0, 1), thick=.006); s.spike(A(H(.125, .100)), H.up + H.fd * .55, .018, .095, "head", iron, light(iron, .3), sides=8, kind=METAL)
    e = s.bridle(V3(.10, .06, .045), w=.015); s.reins(V3(.105, .065, .05), e, w=.013, sag=.05); s.finish(sys.argv[1] + "/destrier.bin", 22000, 0.); return s


STARS = [((-.46, 1.36), (-.40, 1.27), (-.30, 1.30), (-.24, 1.21)), ((-.52, 1.16), (-.40, 1.27)), ((.16, 1.29), (.25, 1.22), (.36, 1.24), (.33, 1.12), (.23, 1.10), (.25, 1.22)), ((-.60, 1.02), (-.52, 1.16), (-.42, 1.06)), ((.36, 1.24), (.44, 1.38), (.40, 1.50))]


def starfire():
    """Midnight, with the summer sky drawn along its flanks and a mane like slow pale fire."""
    c, deep, dusk, star = V3(.022, .040, .135), V3(.014, .022, .080), V3(.050, .072, .210), V3(.74, .80, .88)
    s = Steed("starfire", c, 1.05)
    def stag(W, P0):                                                        # a red deer grown from a picture, on our joints
        from grown import Skin, Bones, Head, dress
        B = lambda y, f: W((0, y, f), "body"); leg = lambda *q: W(q, "leg"); nk = lambda y, f: W((0, y, f), "neck"); nose = s.H(.56, 0)
        b = Bones([(B(1.17, -.87), B(1.17, -.50), (-.70, -.035, -.095), (-.50, -.035, -.09), .30, 1.12), (B(1.17, -.50), B(1.17, .30), (-.50, -.035, -.09), (.27, -.035, -.065), .30, 1.12), (B(1.17, .30), B(1.17, .57), (.27, -.035, -.065), (.52, -.035, -.06), .28, 1.12),
            (leg(.13, 1.18, -.47), leg(.185, .91, -.30), (-.50, .04, .0), (-.40, -.16, .035), .21, 1.15), (leg(.185, .91, -.30), leg(.165, .56, -.665), (-.40, -.16, .035), (-.76, -.42, .012), .15, 1.18), (leg(.165, .56, -.665), leg(.16, .18, -.645), (-.76, -.42, .012), (-.865, -.80, .035), .07, 1.2), (leg(.16, .18, -.645), leg(.16, .03, -.58), (-.865, -.80, .035), (-.845, -.93, .047), .06, 1.2),
            (leg(.18, .92, .31), leg(.165, .47, .345), (.27, -.20, .055), (.362, -.56, .02), .09, 1.18), (leg(.165, .47, .345), leg(.16, .17, .325), (.362, -.56, .02), (.385, -.83, .025), .07, 1.2), (leg(.16, .17, .325), leg(.16, .03, .39), (.385, -.83, .025), (.435, -.93, .044), .06, 1.2),
            (nk(1.30, .42), nk(1.68, .72), (.46, .02, -.06), (.58, .27, -.03), .17, 1.15), (nk(1.68, .72), tuple(P0), (.58, .27, -.03), (.60, .47, .0), .13, 1.2), (tuple(P0), nose, (.58, .533, .01), (.895, .503, .045), .10, 1.387)])
        H = s.H; dock = W((0, 1.33, -.84), "body")
        def keep(q):
            a = np.abs(q[:, 0]); t, u = (q - H.P) @ H.fd / H.k, (q - H.P) @ H.up / H.k; top = np.maximum(u - np.where(t < .02, .060, .125), a / H.k - np.where(t < .02, .085, .105)) * H.k; top = np.where((t > -.12) & (u > -.06), top, -1.)           # no antlers and ears: ours
            tail = np.where(q[:, 1] > .95, dock[2] - .035 - q[:, 2], -1.); far = np.where((q[:, 1] < .80), .045 - a, -1.); ham = np.interp(q[:, 1], [.58, .66, .72, .80, .86, .94, 1.02, 1.12, 1.22, 1.3], [-1.2, -.68, -.61, -.58, -.60, -.67, -.73, -.785, -.84, -1.2]) - q[:, 2]; flap = np.minimum(.915 - q[:, 1], np.minimum(q[:, 2] + .20, .17 - q[:, 2]))      # no stray skin behind the thigh or under the belly
            ham = np.maximum(np.maximum(ham, flap), np.where((q[:, 1] > 1.18) & (q[:, 1] < 1.34), q[:, 2] - .665, -1.)); return np.maximum(np.maximum(np.maximum(top, tail), far), ham)
        sk = Skin("stag"); v = sk.V; sk.calm((v[:, 1] > -.34) & (v[:, 1] < .47) & (v[:, 0] > .33 + .25 * np.clip(v[:, 1], 0, .4)), .075); hd = Head("stag_head", H, (.12, -.18), (.90, -.51)); dress(s, sk, b, H, own=("tail", "f*_hoof", "h*_hoof"), keep=keep, head=hd); s.hd = hd; eye = hd.out([(.375, -.160, .186)])[0]; s.eyes = [(tuple(eye), .0305)]
    kirin_body(s, leg=1.05, wide=.94, deep=.95, long=1.04, neck=1.02, reach=1., lift=.20, limb=1., shin=.96, head=.80, nod=.22, grown=stag); r = s.rng
    coat(s, dusk, deep, deep, V3(.42, .47, .58), k=(.7, .9, .9)); s.shade(deep, s.m_back * .6); s.mottle(V3(.075, .045, .190), 2.2, .40, .80, .5, on=s.isin("body", "neck", "hl0", "hr0", "fl0", "fr0"), stretch=(1, 1.8, 1))
    s.measure(.0); s.rng = np.random.default_rng(12); r = s.rng; P, N = s.P, s.N; sidev = P[:, 0] > .04
    def skin_at(f, y, sg): m = np.where((P[:, 0] * sg > .04) & ~s.isin("tail"))[0]; i = m[np.argmin((P[m, 2] - f) ** 2 + (P[m, 1] - y) ** 2 - .002 * np.abs(P[m, 0]))]; return i
    bone = lambda i: {list(s.pivots)[s.B[i, j]]: s.W[i, j] for j in range(4) if s.W[i, j] > .05}
    for sg in (-1, 1):
        for line in STARS:                                                  # the constellations a rider steers by
            for (f0, y0), (f1, y1) in zip(line[:-1], line[1:]):
                n = 9; ids = [skin_at(f0 + (f1 - f0) * t, y0 + (y1 - y0) * t, sg) for t in np.linspace(0, 1, n)]; Q = nd.gaussian_filter1d(A([[P[i][0], y0 + (y1 - y0) * t, f0 + (f1 - f0) * t] for i, t in zip(ids, np.linspace(0, 1, n))]), .8, axis=0, mode="nearest"); nn = A([N[i] for i in ids]); s.tube([tuple(q + m * .002) + (.0021,) for q, m in zip(Q, nn)], lambda v, ids=ids: bone(ids[v // 4]), star * .75, None, HORN, sides=4, n=n)
            for f0, y0 in line:
                i = skin_at(f0, y0, sg); nn = N[i]; x = unit(np.cross(nn, [0, 1, 0])); u = np.cross(nn, x); at = P[i] + nn * .003; R1 = r.uniform(.016, .024); V = [at + nn * .004] + [at + (x * np.cos(a) + u * np.sin(a)) * (R1 if j % 2 == 0 else R1 * .28) for j, a in enumerate(np.arange(8) * np.pi / 4)]; I = np.array([[0, j + 1, (j + 1) % 8 + 1] for j in range(8)]); g = np.cross(V[2] - V[1], V[0] - V[1]) @ nn; s.mesh(V, [nn] * 9, I if g > 0 else I[:, ::-1], bone(i), star, HORN)
    pick = r.permutation(np.where(s.isin("body", "neck", "hl0", "hr0", "fl0", "fr0", "hl1", "hr1") & (s.m_belly < .4))[0]); got = []
    for i in pick:
        if len(got) > 420: break
        if got and np.linalg.norm(P[got] - P[i], axis=1).min() < .022: continue
        got.append(i); m = np.linalg.norm(P - P[i], axis=1); s.shade(star, ss(1., .35, m / r.choice([.0075, .0085, .012], p=[.5, .35, .15])) * r.uniform(.45, .95))
    # ears and antlers grew with the head; the ears turn on joints of their own
    hd, H = s.hd, s.H; birch, tip = V3(.50, .50, .50), V3(.84, .85, .84);
    import fast_simplification as fs
    def grown(V, I, k, calm=0, **kw):
        V = V.astype(float); J = np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]]); J = np.concatenate([J, J[:, ::-1]]); cnt = np.bincount(J[:, 0], minlength=len(V))[:, None]
        for it in range(calm * 2): V = V + (.5 if it % 2 == 0 else -.52) * (np.stack([np.bincount(J[:, 0], V[J[:, 1], q], len(V)) for q in range(3)], 1) / cnt - V)      # smooth, without shrinking
        V, I = fs.simplify(V.astype("f4"), I.astype("i4"), target_reduction=k, agg=5); I = I.astype(int); Q = hd.out(V.astype(float), **kw); fn = np.cross(Q[I[:, 1]] - Q[I[:, 0]], Q[I[:, 2]] - Q[I[:, 0]]); N = np.zeros_like(Q)
        for q in range(3): np.add.at(N, I[:, q], fn)
        N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12; return (V, Q, -N, I[:, ::-1]) if (N * (Q - Q.mean(0))).sum() < 0 else (V, Q, N, I)
    d = hd.skin.d; EV, EQ, EN, EI = grown(d["EV"], d["EI"], .70); root_ = hd.out([(.13, -.06, .20)])[0]; t_ = ss(.25, .58, EV[:, 2])[:, None]; hollow = (ss(-.1, .6, EN @ H.fd) * ss(.20, .30, EV[:, 2]))[:, None]
    for sd, sg in (("l", -1), ("r", 1)): s.pivot("ear_" + sd, "head", root_ * [sg, 1, 1])
    s.mesh(EQ, EN, EI, "ear_*", c, FUR, cols=(dusk * (1 - t_) + deep * t_) * (1 - hollow) + V3(.17, .16, .27) * (1 - .5 * t_) * hollow, mirror=True)
    AV = d["AV"].astype(float); low = np.interp(AV[:, 2], [.36, .46, .54, .62, .72], [0, .150, .185, .215, .24]) + np.where(AV[:, 2] > .48, np.minimum(np.abs(AV[:, 0] - .21) * 1.1, .14), 0); palm = AV[:, 0] > -.1; AV[:, 1] = np.where(palm & (AV[:, 0] < .36) & (AV[:, 1] < low), low - (low - AV[:, 1]) * .35, AV[:, 1])      # the palm runs out into its beam instead of ending blunt
    AV, AQ, AN, AI = grown(AV, d["AI"], .90, calm=14, grow=1.35, about=(.22, .085, .20)); up_ = np.clip((AV[:, 1] - .09) / .8, 0, 1)
    s.mesh(AQ - H.up * .022, AN, AI, "head", birch, SKIN, along=up_ * .8, cols=V3(.13, .14, .20) + (V3(.62, .66, .74) - V3(.13, .14, .20)) * ss(.0, .75, up_)[:, None], mirror=True)
    under = AN[:, 1] < -.55
    for o in ((.30, .25), (.45, .40), (.62, .55), (.75, .5)):                       # glass drops on silver thread
        i = np.argmin(np.abs(AV[:, 2] - o[0]) + .5 * np.abs(AV[:, 1] - o[1]) + ~under * 9.); ln = .05 + .06 * r.random()
        for sg in (-1, 1): p = AQ[i] * [sg, 1, 1]; s.tube([tuple(p) + (.0014,), tuple(p - V3(0, ln, 0)) + (.0014,)], "head", SILVER, None, METAL, sides=3, n=2); s.crystal(p - V3(0, ln, 0), (0, -1, 0), .0085, .034, "head", V3(.30, .45, .66), V3(.80, .90, .98), sides=5, surf="extra")
    root, fire = [V3(.20, .23, .33), V3(.27, .30, .38), V3(.14, .16, .25)], [V3(.50, .55, .66), V3(.34, .40, .55), V3(.66, .67, .70)]
    mane(s, root, fire, n=150, ln=(.30, .32), r=1., up=.050, wave=1., fall=.80); forelock(s, [c], [dusk], n=7, ln=.7); brush(s, root, fire, n=110, ln=(.40, .36), r=1.05, fall=.75)
    for b, at in (("f*2", (.16, .20, .292)), ("h*2", (.16, .21, -.678))): feather(s, b, at, .20, .012, 12, root[0], fire[0])
    feather(s, "f*1", (.18, .84, .255), .20, .011, 9, root[2], fire[1]); feather(s, "h*2", (.165, .60, -.725), .22, .011, 10, root[2], fire[1]); barbel(s, dusk, star * .8)
    w = s.isin("neck") * ss(.03, -.04, s.ns) * ss(1.20, 1.34, P[:, 1]) + s.isin("body") * ss(.46, .54, s.f) * ss(1.10, 1.3, P[:, 1]) * .6; w = w * (s.hd.into(P)[:, 1] < -.42); keys = list(s.pivots)
    for k in r.choice(len(P), 620, p=w / w.sum()):                          # the ruff of a stag: long fine locks, one over the next, pale only at the tips
        p0, nn = P[k], N[k]; ln = r.uniform(.15, .25) * (.6 + .4 * min(1, w[k])); d = V3(nn[0] * .25, -1, -.28 + nn[2] * .15) + r.normal(size=3) * .10; d = unit(d - nn * (d @ nn) * .9); m = r.uniform(.8, 1.2); sway = V3(r.normal() * .014, 0, r.normal() * .014)
        s.lock([tuple(p0 - nn * .012) + (.008,), tuple(p0 + nn * .012 + d * ln * .25) + (.0125,), tuple(p0 + nn * .020 + d * ln * .62 + sway) + (.0095,), tuple(p0 + nn * .008 + d * ln + sway * .4) + (.0008,)], {keys[s.B[k, q]]: s.W[k, q] for q in range(4) if s.W[k, q] > .05}, c * m, mix(V3(.060, .070, .24), V3(.16, .17, .36), r.random() ** 2) * m, n=8, soft=nn)
    g = hd.into(P); hm = s.isin("head", "jaw"); ln = lambda a, b: np.linalg.norm(g[:, :2] - a - np.outer(np.clip(((g[:, :2] - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1), b - a), axis=1)
    s.shade(V3(.105, .105, .165), hm * ss(.60, .78, g[:, 0]) * .7); s.shade(V3(.012, .012, .020), hm * ss(.865, .90, g[:, 0]) * ss(-.60, -.56, g[:, 1])); s.shade(V3(.004, .004, .006), hm * ss(.034, .018, np.hypot(g[:, 0] - .858, (g[:, 1] + .492) * 1.2)) * ss(.03, .05, g[:, 2]))       # pale muzzle, wet nose, nostrils
    s.shade(V3(.006, .006, .010), hm * np.maximum(ss(.011, .004, ln(A([.85, -.612]), A([.72, -.60]))), ss(.010, .004, ln(A([.72, -.60]), A([.60, -.548]))))); s.shade(V3(.008, .008, .014), hm * ss(.020, .008, ln(A([.42, -.168]), A([.465, -.20]))) * ss(.10, .14, g[:, 2]))      # lips, and the dark corner of the eye
    s.tufts(150, lambda P, N, b: s.isin("head") * ss(.02, .07, g[:, 1]) * ss(.13, .09, g[:, 2]) * ss(.16, .24, g[:, 0]), .075, .012, c, dusk, lift=.35, flow=lambda p, n: (np.sign(p[0]) * .25, .1, 1))      # the crown between the antlers
    plum, sil = V3(.13, .085, .20), SILVER
    def pat(u, v, a, x, d):
        z = abs(x); moon = np.hypot(a, z - .43); return sil if .036 < d < .044 else V3(.62, .62, .58) if moon < .045 and np.hypot(a - .020, z - .418) > .038 else star * .8 if any(np.hypot(a - p, z - q) < .006 for p, q in ((-.12, .40), (.13, .37), (-.08, .30), (.09, .47), (-.17, .47), (.20, .28))) else plum
    s.tack(.0, plum, V3(.215, .125, .085), trim=SILVER, metal=SILVER * .85, pattern=pat, skirt=.46, point=.15, high=1.05, seam=sil * .9)
    e = s.bridle(V3(.20, .19, .24), w=.009, metal=SILVER * .85); s.reins(V3(.21, .20, .25), e, w=.008, sag=.05); s.ball(A(s.H(.09, .100)), (.011, .016, .011), "head", V3(.42, .56, .74), HORN); s.finish(sys.argv[1] + "/starfire.bin", 36000, 0.); return s


# ------------------------------------------------------------------ ram, wolf and lizard
def other(s, kind, h=.0095):
    """The bodies of beasts.py, with the same masks the kirins have."""
    import beasts
    beasts.rng = np.random.default_rng(11); b = beasts.build(s, kind); H = s.H = b["H"]; T = s.dock = b["T"]; s.eyes = [(e[0], e[1] * H.k) for e in s.eyes]; s.hairs, s.horns = b["hair"], b["horn"]; s.nk = b["nk"]; s.HL = b["HL"]; s.fine_face(H, H.P, .30, .5)
    ap = A([p[1].tolist() for p in s.pivots.values()]); s.sculpt(h, (-.02, -.04, T[4][2] - .12), (max(.45, ap[:, 0].max() + .2), float(H(0, .3)[1]), float(H(.6, 0)[2]) + .08)); P = s.P; x, y, f = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    leg = s.isin("fl", "fr", "hl", "hr"); s.lim = leg * 1.; head_ = s.isin("head", "jaw", "ear"); s.ht, s.hu = (P - H.P) @ H.fd / H.k, (P - H.P) @ H.up / H.k
    ax = spline([t[1:3] for t in T[::-1]] + [t[1:3] for t in b["trunk"][1:-2]] + [t[1:3] for t in s.nk[1:]], 160); di = np.concatenate([((q[:, None, 1:] - ax[None]) ** 2).sum(2).argmin(1) for q in np.array_split(P, 40)]); tn = np.gradient(ax, axis=0); tn /= np.linalg.norm(tn, axis=1)[:, None]
    ns = (y - ax[di, 0]) * tn[di, 1] - (f - ax[di, 1]) * tn[di, 0]; s.lat = ns / (np.hypot(ns, x) + 1e-6); s.al = di / 159.; knee = b["HL"][2][1]
    s.m_belly = np.maximum(np.where(~leg & ~head_, ss(-.45, -.80, s.lat), 0), np.where(leg, ss(.10, .03, x), 0)); s.m_low = np.where(leg | s.isin("body"), ss(knee * 1.45, knee * .8, y), 0); e = np.linalg.norm(np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - A(s.eyes[0][0]), axis=1); s.m_rim = ss(s.eyes[0][1] * 2., s.eyes[0][1] * 1.35, e); s.m_muz = s.m_rim; s.m_hoof = 0 * y; s.y, s.f, s.leg_, s.neck_ = y, f, leg, s.isin("neck")
    return b


def hard(s, rows, bones, kw, col, tip, kind=HORN, **k2):
    kw = dict(kw); s.tube(rows, bones, col, tip, kind, sides=kw.get("sides", 7), n=kw.get("n", 8), flat=kw.get("flat", 1.), up=kw.get("up", (0, 1, 0)), **k2)


def scarf(s, t, r, w, cols, tail=.22, n=48):
    """A cloth knotted round the neck, its ends blowing back."""
    q = min(int(t * 3), 2); c = mix(s.nk[q][:3], s.nk[q + 1][:3], t * 3 - q); ax = unit(A(s.nk[q + 1][:3]) - A(s.nk[q][:3])); up = np.cross(ax, [1, 0, 0]); up = up * np.sign(up[1]); m = s.isin("neck", "body", "neck1"); P = s.P[m] - c; z = P @ ax; sl = np.abs(z) < .03; an = np.arctan2(P[sl][:, 0], P[sl] @ up); rd = np.hypot(P[sl][:, 0], P[sl] @ up)
    for j in range(3):
        rows = []
        for a in np.linspace(0, 2 * np.pi, n): d = np.abs((an - a + np.pi) % (2 * np.pi) - np.pi); rr = rd[d < .25].max() if (d < .25).any() else r; rows.append(tuple(c + ax * (j - 1) * w * .62 + (V3(np.sin(a), 0, 0) + up * np.cos(a)) * (rr + .006 + .006 * np.sin(a * 5 + j * 2)) - V3(0, .03 * (1 - np.cos(a)) * .5, 0)) + (w * .55,))
        s.tube(rows, {"neck": 1.}, cols[j % len(cols)], None, SKIN, sides=6, n=n, up=tuple(ax), flat=.55)
    k = c + up * -1. * (rd[np.abs(np.abs(an) - np.pi) < .4].max() if (np.abs(np.abs(an) - np.pi) < .4).any() else r) + V3(.05, -.035, .02); s.ball(k, (w * .7, w * .6, w * .6), "neck", cols[0], SKIN, seg=10, rings=6)
    for sg in (-1, 1): s.rag(k, (1, 0, .3), (sg * .25, -1, -.25), w * 1.7, tail * (1 + .2 * sg), "neck", cols[0], dark(cols[0], .25), torn=.25, curl=.02)


def ram():
    """A trail ram: packed, belled and in no hurry."""
    c, pale, face = V3(.34, .275, .20), V3(.50, .43, .33), V3(.085, .062, .050); s = Steed("ram", c, 1.08); b = other(s, "ram"); r = s.rng; s.open = .62 + .38 * s.open      # wool: no black pits between the curls
    s.shade(pale, ss(.2, .9, s.N[:, 1]) * .45); s.shade(dark(c, .45), s.m_belly * .6); s.shade(face, np.where(s.isin("head", "jaw"), ss(-.02, .05, s.ht), 0)); s.shade(face, s.isin("ear") * 1.); s.shade(face, np.where(s.leg_, ss(s.HL[2][1] * 1.35, s.HL[2][1] * 1.12, s.y), 0)); s.shade(V3(.10, .09, .08), np.where(s.isin("fl_hoof", "fr_hoof", "hl_hoof", "hr_hoof"), ss(.088, .074, s.y), 0)); s.mottle(dark(c, .3), 6., amt=.4, on=s.isin("body", "neck"))
    s.shade(V3(.42, .34, .26), np.where(s.isin("head"), ss(.30, .36, s.ht) * ss(-.02, .01, s.hu), 0) * .5); s.measure(.0); s.rng = np.random.default_rng(21); r = s.rng
    hc, ht_ = V3(.25, .185, .12), V3(.56, .47, .34)
    for rows, bones, shade, kw in s.horns:
        big = len(rows) > 10
        if big:                                                              # ringed like a tree, darker in every groove
            R_ = spline(rows, 64); P, N, I, Lw = tube([tuple(q) for q in R_], sides=12, n=64); ring = np.repeat(np.arange(64), 12); g = .5 + .5 * np.cos(ring * 2 * np.pi / 2.67); Ctr = R_[ring, :3]; P = Ctr + (P - Ctr) * (1 + .17 * g - .07)[:, None]; C = mix(hc, ht_, 0)[None] * (1 - Lw[:, None]) + ht_[None] * Lw[:, None]; s.mesh(P, N, I, bones, hc, HORN, along=Lw * 1.2, cols=C * (.62 + .45 * g)[:, None])
        else: hard(s, rows, bones, kw, face, light(face, .2))
    for rows, bones, shade, kw in s.hairs: s.lock(rows, bones, pale * shade * .9, light(pale, .2), n=6)
    s.even()
    s.tufts(260, lambda P, N, b_: s.isin("neck") * ss(.3, -.6, s.lat) + s.isin("body") * ss(-.2, -.8, s.lat) * .8, .11, .016, dark(c, .1), light(c, .18), lift=.2, flow=lambda p, n: (0, -1, -.2), curl=.4); s.tufts(60, lambda P, N, b_: s.isin("head") * ss(.05, -.03, s.ht) * ss(.2, .8, N[:, 1]), .06, .016, c, pale, lift=.7, curl=.6)
    del s.__dict__['lay']                                                  # lay() again: even() had put its normals in its place
    ochre, wool, teal = V3(.42, .235, .070), V3(.50, .42, .30), V3(.075, .175, .180)
    def pat(u, v, a, x, d): z = abs(x); st = int(z / .055); return (ochre, ochre, teal, wool)[st % 4] if not (st % 4 == 0 and abs(((a + 1) % .10) - .05) + abs((z % .055) - .0275) * 1.2 < .022) else V3(.30, .07, .05)
    s.tack(.0, ochre, V3(.165, .095, .055), long=.95, skirt=.46, high=1.15, pattern=pat, pad=V3(.46, .39, .29), lift=.012, trim=V3(.36, .28, .18)); s.blanket_roll(.36, .075, .30, (teal, wool, teal, ochre)); s.bag(.40, .30, (.12, .11, .065), V3(.33, .26, .17), V3(.20, .12, .07))
    k = 1 / s.size; e = s.bridle(V3(.20, .12, .07), nose=.29, brow=.045, bit=(.38, -.045, .046), w=.012); s.reins(V3(.21, .13, .08), e, w=.010, beads=(ochre, teal, wool))
    M = s.feel(.12, .50, "body", "neck", "fl0", "fr0"); f = .335                                       # a belled collar
    ring = [s.round(M, f + .05 * np.cos(q), q, .020) for q in np.linspace(0, 2 * np.pi, 60)]; s.strap(ring, .024, V3(.19, .11, .065))
    for j, q in enumerate(np.linspace(np.pi - 1.25, np.pi + 1.25, 7)): p = s.round(M, f + .05 * np.cos(q), q, .042); s.bell(p - V3(0, .02, 0), (.022, .024, .027, .040, .027, .024, .022)[j], "body")
    for sg in (-1, 1):
        for j in range(3): s.tassel(s.across(s.M, -.30 * k + .09 * j, sg * .47 * k, .02), .10, .020, "body", (ochre, V3(.30, .07, .05), teal)[j])
    s.finish(sys.argv[1] + "/ram.bin", 20000, 0.); return s


q0_w = lambda rows: max(q[3] for q in rows)


def swiftfang():
    """An outrider's wolf, built like the wind it runs with: silver as cloud, charcoal streaks blown back along its flanks,
    a mane that never lies down, and long feathers at its heels. The red scarf it was given as a pup."""
    c, pale, black, silver, ink = V3(.47, .455, .435), V3(.72, .70, .66), V3(.060, .058, .064), V3(.80, .79, .77), V3(.105, .105, .120); s = Steed("swiftfang", c, 1.05); other(s, "wolf"); r = s.rng; P, N = s.P, s.N; x_ = np.abs(P[:, 0]) / s.H.k
    s.mottle(V3(.36, .345, .33), 7., .45, .70, .6); s.shade(pale, s.m_belly * .8); s.shade(black, np.where(s.isin("body", "tail", "neck"), ss(.62, .96, s.lat), 0) * .80); s.shade(ink, s.m_low * .88)
    trunk_ = s.isin("body", "neck", "hl0", "hr0", "fl0", "fr0")                                    # the streaks: each starts sharp at the shoulder and thins out behind
    for y0, f0, f1, w in ((1.29, .46, -.40, .024), (1.19, .56, -.56, .032), (1.08, .50, -.24, .024), (.99, .42, .02, .017), (1.32, .0, -.72, .020), (1.15, -.18, -.78, .024), (1.06, -.30, -.74, .018), (.98, -.36, -.66, .012)):
        t = np.clip((f0 - s.f) / (f0 - f1), 0, 1); y_ = y0 + .05 * np.sin(t * 3.0) + .012 * (s.noise(9., 3) - .5); wd = w * np.sin(np.pi * np.clip(t * .9 + .06, 0, 1)) ** .5 * (1 - t * .65); s.shade(ink, trunk_ * (t > 0) * (t < 1) * ss(1.25, .75, np.abs(P[:, 1] - y_) / (wd + 1e-4)) * .92)
    head_ = s.isin("head", "jaw"); on = lambda m: np.where(head_, m, 0)      # dark down the bridge and round the eyes, pale cheeks and lips
    s.shade(c * .9, on(.9)); s.shade(pale * 1.15, on(ss(-.030, -.055, s.hu) * .9)); s.shade(pale * 1.1, on(ss(.10, .02, s.ht) * ss(.045, .065, x_) * ss(.01, -.03, s.hu))); s.shade(black, on(ss(.034, .016, x_) * ss(-.02, .0, s.hu) * .80))
    s.shade(black, on(ss(.040, .026, np.hypot(s.ht - .156, (s.hu - .014) * 1.4)) * (x_ > .025) * .92)); s.shade(black, on(ss(.013, .006, np.abs(s.hu + .008 + (.17 - s.ht) * .30)) * ss(.15, .11, s.ht) * (x_ > .045) * .8)); s.shade(silver, on(ss(.018, .010, np.hypot(s.ht - .118, s.hu - .060)) * (x_ > .03)))
    s.shade(black, np.where(s.isin("ear"), .75, 0)); s.shade(V3(.30, .215, .185), np.where(s.isin("ear") & (N[:, 2] > .35), .8, 0))
    s.shade(black * .45, np.maximum(np.where(s.isin("head"), ss(.338, .350, s.ht) * ss(-.034, -.026, s.hu), 0), s.m_rim * .9)); s.shade(silver, np.where(s.isin("tail3"), .8, 0)); s.measure(.0); s.rng = np.random.default_rng(31); r = s.rng
    for rows, bones, shade, kw in s.horns: hard(s, rows, bones, kw, V3(.10, .09, .085), V3(.24, .22, .20))
    ruffc = [V3(.36, .35, .34), V3(.52, .505, .48), V3(.27, .262, .262), V3(.44, .43, .41)]; tips = [V3(.60, .585, .56), silver, V3(.22, .22, .24), silver * 1.1]
    for i, (rows, bones, shade, kw) in enumerate(s.hairs):
        if len(rows) == 4 and (i % 5 == 4 or r.random() < .25) and "tail" not in str(bones): continue
        b_ = str(bones); j = r.integers(4) if "neck" in b_ else r.integers(3); q0 = A(rows[0][:3])
        rows = [tuple(q[:3]) + (q[3] * (1.55 if "tail" in b_ else .92),) for q in rows]
        if "neck" in b_ and q0[1] > 1.36 - .0: rows = [rows[0]] + [tuple(A(q[:3]) + V3(0, .035, -.05) * k) + (q[3],) for k, q in enumerate(rows[1:], 1)]
        for _ in range(2 if "tail" in b_ or "neck" in b_ else 1):                         # thin locks where one broad one would lie like a feather
            o = r.normal(size=3) * q0_w(rows) * .9; fan = r.normal(size=3) * q0_w(rows) * 1.6; ln_ = r.uniform(.72, 1.15); b0 = A(rows[0][:3])
            thin = [tuple(b0 + (A(q[:3]) - b0) * ln_ + o + fan * (k / (len(rows) - 1)) ** 1.5) + (q[3] * .50,) for k, q in enumerate(rows)]; j = r.integers(4) if "neck" in b_ else r.integers(3)
            s.lock(thin, bones, ruffc[j], silver if "tail3" in b_ else mix(tips[j], ruffc[j], .35), sides=4, n=5, up=kw.get("up", (0, 1, 0)), flat=.55, soft=kw.get("up"), split=False)
    back = lambda p, n: (0, -.12, -1)                                       # everything on it lies the way the wind went
    s.tufts(330, lambda P, N, b: s.isin("body") * ss(-.5, .4, s.lat), .080, .011, None, None, lift=.16, flow=back)
    s.tufts(320, lambda P, N, b: s.leg_ * ss(.2, -.5, N[:, 2]) * ss(s.HL[2][1] * .5, s.HL[2][1] * .9, s.y), .11, .012, None, None, lift=.16, flow=lambda p, n: (0, -1, -.55))
    s.tufts(200, lambda P, N, b: s.isin("body", "neck") * ss(.0, -.6, N[:, 1]) * ss(-.1, .3, s.f), .13, .016, None, None, lift=.18, flow=lambda p, n: (0, -1, -.5))
    s.tufts(70, lambda P, N, b: s.isin("head", "jaw") * ss(.08, .0, s.ht) * ss(.2, -.4, s.hu), .12, .013, None, pale, lift=.35, flow=lambda p, n: (np.sign(p[0]) * .4, -.5, -1))
    line = [p for p in ((0, float(P[(~s.leg_) & s.isin("neck", "body", "neck1") & (np.abs(P[:, 2] - f) < .02) & (np.abs(P[:, 0]) < .03)][:, 1].max()), f) for f in np.linspace(.86, .40, 24))]
    for k, p in enumerate(line):                                             # the crest, blown flat out behind
        for j in range(3): x = r.normal() * .022; ln = r.uniform(.20, .32); a = A(p) + V3(x, -.010, 0); s.lock([tuple(a) + (.011,), tuple(a + V3(x * .5, .045, -ln * .35)) + (.017,), tuple(a + V3(x * 1.2, .050 + r.normal() * .012, -ln * .75)) + (.012,), tuple(a + V3(x * 1.8, .030 + r.normal() * .02, -ln * 1.1)) + (.001,)], s.on_skin(p), (ink, ink * 1.5, V3(.45, .44, .43))[j], (V3(.20, .20, .22), V3(.50, .49, .49), silver * 1.1)[j], sides=4, n=7, up=(1, 0, 0), flat=.45)
    for sg, side in ((-1, "l"), (1, "r")):                                   # feathers at the elbows, heels and wrists: long, layered, trailing like a hawk's
        for bone, n_, ln, y0, y1 in (("f%s1" % side, 34, .17, .74, .44), ("h%s1" % side, 40, .18, .74, .48), ("h%s2" % side, 34, .12, .46, .22), ("f%s2" % side, 20, .08, .36, .20)):
            m = np.where((s.dom == bone) if s.dom.dtype.kind in "UO" else s.isin(bone))[0]; Q = P[m]
            for k in range(n_):
                t = k / (n_ - 1); y = y0 + (y1 - y0) * t; near = np.where(np.abs(Q[:, 1] - y) < .02)[0]
                if not len(near): continue
                j = near[np.argmin(Q[near][:, 2] - .15 * np.abs(Q[near][:, 0]))]; p = Q[j]; L_ = ln * (1 - .45 * t) * r.uniform(.85, 1.1); d = unit(V3(sg * .10 + r.normal() * .16, -.75 - .6 * t + r.normal() * .18, -1)); cc = mix(c * .55, c * .9, r.random())
                s.lock([tuple(p + V3(0, 0, .010)) + (.014,), tuple(p + d * L_ * .35 + V3(0, .004, 0)) + (.021,), tuple(p + d * L_ * .75) + (.019,), tuple(p + d * L_ + V3(0, -.02, 0)) + (.001,)], bone, cc, mix(cc, silver, .25 + .75 * t), sides=4, n=6, up=(1, 0, 0), flat=.35)
    pine, fur = V3(.095, .125, .085), V3(.40, .39, .38)
    s.tack(.0, pine, V3(.155, .092, .055), long=.82, skirt=.34, point=.14, high=.74, seam=V3(.30, .23, .12), pad=fur, lift=.014, horn=False, trim=BRASS); red = V3(.36, .055, .045); scarf(s, .60, .2, .030, (red, red * .85, red * 1.1))
    e = s.bridle(V3(.13, .08, .05), nose=.225, brow=.02, bit=(.275, -.060, .052), w=.010); s.reins(V3(.14, .085, .055), e, w=.009, sag=.03); s.finish(sys.argv[1] + "/swiftfang.bin", 20000, 0.); return s


def crag(s, at, up, size, bone, layers, col, moss, spin=0., tall=1.):
    """An outcrop: slabs of slate one on another, each a little smaller and shoved aside, moss on the ledges. Returns the ledges."""
    r = s.rng; up = unit(up); x = unit(np.cross(up, [np.sin(spin), 0, np.cos(spin)])); y = np.cross(up, x); c = A(at); w = size; out = []
    for l in range(layers):
        h = size * tall * r.uniform(.26, .46); n = r.integers(6, 9); of = r.uniform(0, 6); tilt = r.normal(size=2) * .10; cc = A(col[l % len(col)]) * r.uniform(.88, 1.12); P, N, I, C = [], [], [], []
        an = of + (np.arange(n) + r.uniform(-.28, .28, n)) * 2 * np.pi / n; rr = w * r.uniform(.80, 1.12, n); dirs = [x * np.cos(q) * 1.0 + y * np.sin(q) * .86 for q in an]
        lo = [c + d * q * 1.04 - up * size * .06 for d, q in zip(dirs, rr)]; hi = [c + d * q * .96 + up * (h * .86 + (d @ x * tilt[0] + d @ y * tilt[1]) * q) for d, q in zip(dirs, rr)]; tp = [c + d * q * .84 + up * (h + (d @ x * tilt[0] + d @ y * tilt[1]) * q) for d, q in zip(dirs, rr)]
        def quad(v, cs):
            nn = np.cross(v[1] - v[0], v[2] - v[0]); nn = nn if nn @ (sum(v) / len(v) - c - up * h * .5) > 0 else -nn; b = len(P); P.extend(v); N.extend([unit(nn)] * len(v)); C.extend(cs)
            for q in range(1, len(v) - 1): I.append([b, b + q, b + q + 1])
        for k in range(n):
            m = (k + 1) % n; sh = r.uniform(.84, 1.1); quad([lo[k], lo[m], hi[m], hi[k]], [cc * .55, cc * .55, cc * sh, cc * sh]); quad([hi[k], hi[m], tp[m], tp[k]], [light(cc, .10)] * 4); quad([tp[k], tp[m], c + up * h], [cc * 1.05, cc * 1.05, mix(cc, moss, .75)])
        s.mesh(P, N, I, bone, cc, STONE, cols=np.clip(C, 0, 1))
        for k in range(r.integers(2, 5)): q = r.integers(n); s.ball(tp[q] * .8 + (c + up * h) * .2, (w * r.uniform(.12, .24), w * .07, w * r.uniform(.12, .22)), bone, moss * r.uniform(.8, 1.25), BARK, seg=7, rings=4)
        out.append((c + up * h, w * .84, tp)); c = c + up * h * .96 + (x * r.uniform(-.2, .2) + y * r.uniform(-.2, .2)) * w * .55; w *= r.uniform(.68, .84)
    return out


def cragback():
    """A crag lizard that has stood so long on the cliffs that one grew on its back: an outcrop of slate,
    and on it a pine bent by the wind, ferns, and a swallow's nest somebody has started again this year."""
    c, belly, slate, lich = V3(.235, .205, .155), V3(.50, .41, .27), V3(.30, .295, .285), V3(.44, .43, .19); moss = V3(.135, .185, .060); throat = V3(.66, .27, .060); s = Steed("cragback", c, 1.); s.use(c, SCALE); other(s, "lizard", .011); s.code[:] = SCALE * 16; r = s.rng; P, N = s.P, s.N
    s.shade(belly, np.maximum(s.m_belly, np.where(s.leg_, ss(-.2, -.6, N[:, 1]) * .7, 0))); s.mottle(V3(.115, .105, .085), 4.5, .46, .60, .80, on=1 - s.m_belly); s.mottle(V3(.36, .315, .215), 8., .55, .70, .65, on=1 - s.m_belly, seed=4); band_ = .5 + .5 * np.sin(s.f * 13 + s.noise(4.) * 3); s.shade(V3(.085, .080, .070), (s.isin("tail", "body") * ss(-.3, .3, s.lat) + s.leg_ * .9) * ss(.6, .85, np.where(s.leg_, .5 + .5 * np.sin(P[:, 1] * 34 + s.noise(6.) * 2), band_)) * .7)
    s.shade(throat, np.maximum(np.where(s.isin("jaw", "head"), ss(-.050, -.085, s.hu), 0), s.isin("neck") * ss(-.35, -.8, s.lat)) * .9); s.shade(V3(.105, .098, .085), np.where(s.isin("head"), ss(.05, .09, s.hu), 0) * .6); st = s.isin("body", "neck") & (s.lat > .35); s.code[st] = STONE * 16; s.shade(slate, st * .55); s.shade(moss * 1.25, st * ss(.50, .66, s.noise(9., 5)) * .85); s.shade(lich, st * ss(.66, .74, s.noise(15., 7)) * .8); s.measure(.0); s.rng = np.random.default_rng(41); r = s.rng
    for rows, bones, shade, kw in s.horns:
        if "up" in kw: continue
        hard(s, rows, bones, kw, V3(.19, .165, .13), V3(.52, .45, .34))
    top = lambda f, x=0.: max((p for p in P[(~s.leg_) & (np.abs(P[:, 2] - f) < .04) & (np.abs(P[:, 0] - x) < .04)]), key=lambda p: p[1])
    stone = [slate, slate * 1.28 + V3(.02, .01, 0), slate * .74, V3(.40, .345, .27)]
    big = crag(s, top(-.70) - V3(0, .05, 0), (0, 1, -.22), .25, "body", 4, stone, moss, 0., 1.15); side = crag(s, top(-.52, .16) - V3(.0, .05, 0), (.35, 1, -.1), .115, "body", 2, stone, moss, 1.); crag(s, top(-.60, -.17) - V3(0, .05, 0), (-.4, 1, -.15), .125, "body", 3, stone, moss, 2.); low = crag(s, top(-.92, .03) - V3(0, .04, 0), (0, 1, -.35), .145, "tail0", 2, stone, moss, .6)
    for f, x, h, b in ((.44, .13, .070, "body"), (.46, -.14, .080, "body"), (.55, .03, .085, "body"), (.64, -.09, .060, "body"), (.70, .08, .055, "neck"), (.80, -.02, .055, "neck"), (.92, .02, .040, "neck1"), (-1.12, -.03, .085, "tail0"), (-1.32, .02, .065, "tail0"), (-1.55, -.01, .050, "tail1"), (-1.78, .0, .036, "tail1"), (-2.05, .0, .026, "tail2")):
        crag(s, top(f, x) - V3(0, h * .30, 0), (x * 3.5, 1, -.45), h * 1.25, b, 2 if h > .045 else 1, stone, moss, f * 9, 2.4)
    # the pine: rooted in a crack of the third slab, driven back by the wind
    bark, green, tipc = V3(.215, .135, .080), V3(.085, .165, .085), V3(.27, .37, .15); root = big[2][0] + V3(.05, -.03, .06); T = [root + V3(0, -.05, .02), root + V3(-.05, .10, .06), root + V3(-.01, .22, .03), root + V3(.05, .31, -.12), root + V3(.03, .36, -.30)]
    s.tube([tuple(p) + (w,) for p, w in zip(T, (.036, .029, .023, .016, .006))], "body", bark * .7, bark * 1.25, BARK, sides=8, n=18, ridge=.10)
    for k in range(4): a = 6.28 * k / 4 + .5; s.tube([tuple(root + V3(0, .02, .02)) + (.020,), tuple(root + V3(np.cos(a) * .08, -.005, np.sin(a) * .08)) + (.013,), tuple(root + V3(np.cos(a) * .16, -.09, np.sin(a) * .16)) + (.003,)], "body", bark * .6, bark, BARK, sides=5, n=6)
    def pad(p, w, h):                                                         # a shelf of needles
        for k in range(int(26 * w / .10)):
            a, q = r.uniform(0, 6.28), np.sqrt(r.random()); o = p + V3(np.cos(a) * q * w, (1 - q * q) * h * r.uniform(.3, 1.), np.sin(a) * q * w * 1.15); d = unit(V3(np.cos(a) * q, .85 - q * .5, np.sin(a) * q - .45)); cc = mix(green, tipc, r.random() * .7) * r.uniform(.8, 1.15)
            for j in range(3): dd = unit(d + r.normal(size=3) * .55); s.leaf(o, dd, np.cross(dd, r.normal(size=3)), r.uniform(.045, .070), .020, "body", cc * .75, cc * 1.5, fold=.1)
        s.ball(p + V3(0, h * .25, 0), (w * .86, h * .5, w * .95), "body", green * .55, BARK, seg=9, rings=5)
    for a, b, w in ((T[2], T[2] + V3(-.15, .06, -.06), .095), (T[2], T[2] + V3(.12, .03, .03), .075), (T[3], T[3] + V3(-.10, .07, -.12), .095), (T[3], T[3] + V3(.14, .05, -.10), .10), (T[4], T[4] + V3(.0, .035, -.05), .115)): s.tube([tuple(a) + (.011,), tuple((a + b) / 2 + V3(0, -.012, 0)) + (.008,), tuple(b) + (.004,)], "body", bark * .8, bark, BARK, sides=5, n=7); pad(b, w, w * .55)
    nest = side[-1][0] + V3(.02, .008, -.01); straw = V3(.50, .39, .22)                                                                                  # the nest, with three eggs
    for j in range(26): a = r.uniform(0, 6.28); w = .040 + .010 * r.random(); y = r.uniform(0, .024); s.tube([tuple(nest + V3(np.cos(a + q) * w, y + r.normal() * .003, np.sin(a + q) * w)) + (.0032,) for q in np.linspace(0, 1.7, 4)], "body", straw * r.uniform(.55, .9), straw * r.uniform(.9, 1.2), BARK, sides=3, n=5)
    for q in range(3): s.ball(nest + V3(np.cos(q * 2.1) * .016, .012, np.sin(q * 2.1) * .016), (.012, .015, .012), "body", V3(.62, .74, .76), HORN, seg=8, rings=6)
    for k in range(13):                                                      # ferns and bellflowers in the cracks
        l = (big[0], big[1], low[0], side[0], big[0])[k % 5]; q = l[2][r.integers(len(l[2]))]; b = "tail0" if l is low[0] else "body"; o = unit(q - l[0]); g = mix(V3(.20, .30, .085), V3(.36, .42, .14), r.random())
        if k % 3: 
            for j in range(3): s.frond(q - o * .02, unit(o + V3(0, .9, 0) + r.normal(size=3) * .35), r.uniform(.10, .16), b, g, n=6, droop=.45)
        else:
            for j in range(3): e = q + o * .02 + V3(0, .07, 0) + r.normal(size=3) * .022; s.tube([tuple(q - o * .02) + (.003,), tuple(e) + (.002,)], b, g, g, BARK, sides=3, n=4); s.spike(e + V3(0, .012, 0), (o[0] * .5, -1, o[2] * .5), .013, .030, b, V3(.36, .32, .66), V3(.62, .58, .86), kind=SKIN, sides=6)
    rust, rope = V3(.33, .125, .050), V3(.46, .36, .22)
    s.tack(.0, rust, V3(.170, .098, .055), long=.95, skirt=.42, high=1.55, seam=V3(.44, .34, .18), lift=.012, trim=IRON, pattern=lambda u, v, a, x, d: V3(.12, .10, .085) if .034 < d < .044 or abs(abs(x) - .33) < .008 else rust)
    for sg in (-1, 1):                                                       # straps fore and aft: it will hang from a wall by them
        for f0, f1 in ((.24, .52), (-.24, -.55)): M = s.feel(min(f0, f1) - .05, max(f0, f1) + .05, "body", "neck", "fl0", "fr0", "hl0", "hr0"); s.strap([s.round(M, f0 + (f1 - f0) * t, sg * (.55 + 1.15 * t), .018) for t in np.linspace(0, 1, 16)], .020, V3(.16, .095, .055))
    p = s.across(s.M, -.10, .30, .055); ax = unit(p - [0, s.cy, 0])                              # a coil of rope and four pitons
    for j in range(5): s.tube([tuple(p + ax * (.008 + .004 * j) + (V3(0, 0, 1) * np.cos(q) + np.cross(ax, [0, 0, 1]) * np.sin(q)) * (.105 - .010 * (j % 3)) + r.normal(size=3) * .003) + (.0105,) for q in np.linspace(0, 2 * np.pi, 22)], "body", dark(rope, .15), rope, BARK, sides=6, n=30)
    for j in range(4): q = s.across(s.M, -.17 + .055 * j, -.37, .04); s.spike(q + V3(0, .02, 0), (0, -1, 0), .011, .13, "body", IRON, light(IRON, .2), kind=METAL); s.ringlet(q + V3(0, .035, 0), .016, (0, 0, 1), .004, "body", IRON)
    e = s.bridle(V3(.14, .085, .05), nose=.235, brow=-.03, bit=(.30, -.056, .092), w=.013, cheek=False); s.reins(V3(.15, .09, .055), e, w=.011, sag=.02); s.plan["sprawl"] = True; s.finish(sys.argv[1] + "/cragback.bin", 20000, 0.); return s


EYES = {"pony": (V3(.50, .27, .09), "bar"), "courser": (V3(.66, .50, .14), "bar"), "destrier": (V3(.70, .27, .06), "bar"), "starfire": (V3(.13, .20, .34), "bar"),
        "ram": (V3(.68, .47, .13), "bar"), "swiftfang": (V3(.72, .50, .12), "round"), "cragback": (V3(.76, .52, .08), "slit")}
RECIPES = {"pony": pony, "courser": courser, "destrier": destrier, "starfire": starfire, "ram": ram, "swiftfang": swiftfang, "cragback": cragback}

if __name__ == "__main__":
    want = sys.argv[2:] or list(RECIPES); old = Steed.finish
    def finish(s, *a): iris, pup = EYES[s.name]; s.eyes_in(iris, pup); old(s, *a)
    Steed.finish = finish
    for w in want: RECIPES[w]()
