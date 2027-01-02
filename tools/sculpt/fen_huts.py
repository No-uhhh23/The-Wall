"""The huts of the fen folk: on the back of the great toad and up the hill by Mirefen's gate (gate_sights.gd `_village`).

    python3 tools/sculpt/fen_huts.py /tmp/huts
    godot --headless --path . --script res://tools/sculpt/fen_huts.gd -- /tmp/huts

Every board, bundle of reed, rung and mesh of net is a piece of its own. Metres, the deck at y 0, the front at +z.
COLOR = tint, COLOR.a = what it is (WOOD, REED, ROPE, LIGHT, IRON, CLAY: art/shaders/fen_hut.gdshader);
UV = along and across the piece in metres; for a pane of light, -1..1 over the window.
"""
import json, os, sys
import numpy as np
WOOD, REED, ROPE, LIGHT, IRON, CLAY = 0., .2, .4, .6, .8, 1.
A = np.array
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Hut:
    def __init__(s, seed): s.g = np.random.default_rng(seed); s.V, s.N, s.C, s.T, s.F, s.n = [], [], [], [], [], 0; s.lights = []; s.smoke = None

    def u(s, a, b): return s.g.uniform(a, b)

    def quad(s, P, uv, c, m, n=None):
        """P (4,3) round the rim."""
        P = A(P, float); n = unit(np.cross(P[1] - P[0], P[2] - P[0])) if n is None else n
        s.mesh(P, np.broadcast_to(n, (4, 3)), uv, c, m, [[0, 1, 2], [0, 2, 3]])

    def mesh(s, P, N, uv, c, m, F):
        P = A(P, float); k = len(P); c = np.broadcast_to(A(c, float), (k, 3))
        s.V.append(P); s.N.append(np.broadcast_to(N, (k, 3))); s.T.append(np.broadcast_to(A(uv, float), (k, 2))); s.C.append(np.c_[c, np.full(k, m)]); s.F.append(A(F) + s.n); s.n += k

    def beam(s, a, b, w, t, up=(0, 1, 0), c=(.1, .08, .06), m=WOOD, bow=0., taper=1., cuts=2, worn=.16):
        """A board or a hewn beam from a to b, w across, t along `up`; its long edges are broken, its ends not quite square."""
        a, b = A(a, float), A(b, float); d = unit(b - a); up = A(up, float); up = unit(up - d * (up @ d)); x = np.cross(d, up); L = np.linalg.norm(b - a); e = min(w, t) * worn
        ring = A([(-w / 2 + e, t / 2), (w / 2 - e, t / 2), (w / 2, t / 2 - e), (w / 2, -t / 2 + e), (w / 2 - e, -t / 2), (-w / 2 + e, -t / 2), (-w / 2, -t / 2 + e), (-w / 2, t / 2 - e)]); rn = unit(A([(-.3, 1), (.3, 1), (1, .3), (1, -.3), (.3, -1), (-.3, -1), (-1, -.3), (-1, .3)], float))
        o = s.u(0, 40); q = s.g.normal(0, 1, (cuts + 1, 2)) * [w * .035, t * .05]; P, N, T = [], [], []; edge = np.cumsum(np.r_[0, np.linalg.norm(np.diff(ring, axis=0), axis=1)]); skew = s.u(-.12, .12) * w
        for i in range(cuts + 1):
            f = i / cuts; k = 1 + (taper - 1) * f; h = a + (b - a) * f + up * (bow * 4 * f * (1 - f)) + x * q[i, 0] + up * q[i, 1]
            P.append(h + (ring[:, :1] * k) * x + (ring[:, 1:] * k) * up + d * (ring[:, :1] / w * skew * (1 if i in (0, cuts) else 0))); N.append(rn[:, :1] * x + rn[:, 1:] * up); T.append(np.c_[np.full(8, o + f * L), edge + o * .37])
        F = [[i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) * 8 + (j + 1) % 8] for i in range(cuts) for j in range(8)] + [[i * 8 + j, (i + 1) * 8 + (j + 1) % 8, (i + 1) * 8 + j] for i in range(cuts) for j in range(8)]
        c = A(c) * s.u(.72, 1.28); s.mesh(np.vstack(P), np.vstack(N), np.vstack(T), c, m, F)
        for i, n in ((0, -d), (cuts, d)):
            f = [[0, j, j + 1] for j in range(1, 7)]; f = f if i == 0 else [[x_, z_, y_] for x_, y_, z_ in f]
            s.mesh(P[i], n, np.c_[ring[:, 0] + o, ring[:, 1] * 6], c * .75, m, [q_[::-1] for q_ in f] if 0 else f)

    def tube(s, pts, r, c=(.1, .08, .06), m=WOOD, sides=7, taper=1., rough=.06, cap=True):
        pts = A(pts, float); n = len(pts); d = unit(np.gradient(pts, axis=0)); ref = A([0, 0, 1.]) if abs(d[:, 2]).max() < .9 else A([1., 0, 0]); x = unit(np.cross(d, ref)); y = np.cross(d, x); a = np.arange(sides + 1) / sides * 2 * np.pi; o = s.u(0, 40)
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]; lob = 1 + rough * (np.cos(a * 2 + o) + np.cos(a * 3 + o * 2)); R = (r * (1 + (taper - 1) * np.linspace(0, 1, n)) * (1 + s.g.normal(0, rough * .6, n)))[:, None]
        D = np.cos(a)[None, :, None] * x[:, None] + np.sin(a)[None, :, None] * y[:, None]; P = pts[:, None] + D * (R * lob)[..., None]; k = sides + 1
        F = [[i * k + j, i * k + j + 1, (i + 1) * k + j + 1] for i in range(n - 1) for j in range(sides)] + [[i * k + j, (i + 1) * k + j + 1, (i + 1) * k + j] for i in range(n - 1) for j in range(sides)]
        uv = np.stack([np.broadcast_to(L[:, None] + o, (n, k)), np.broadcast_to(a * r, (n, k))], -1); c = A(c) * s.u(.8, 1.2); s.mesh(P.reshape(-1, 3), D.reshape(-1, 3), uv.reshape(-1, 2), c, m, F)
        if cap:
            for i, q in ((0, -1), (n - 1, 1)): s.mesh(P[i], d[i] * q, np.c_[np.cos(a) * r + o, np.sin(a) * r], c * .8, m, [[0, j, j + 1] if q < 0 else [0, j + 1, j] for j in range(1, sides)])

    def rope(s, a, b, sag=.1, r=.013, c=(.16, .13, .085), n=8):
        f = np.linspace(0, 1, n)[:, None]; s.tube(A(a) + (A(b) - A(a)) * f - A([0, 1, 0]) * sag * 4 * f * (1 - f), r, c, ROPE, 5, rough=.02, cap=False)

    def lash(s, p, axis, r, n=3):
        ax = unit(A(axis, float)); x = unit(np.cross(ax, [.3, .2, 1.])); y = np.cross(ax, x); a = np.linspace(0, 2 * np.pi * n, 9 * n); s.tube(A(p) + np.cos(a)[:, None] * x * r + np.sin(a)[:, None] * y * r + ax * (a[:, None] / (2 * np.pi) - n / 2) * .03, .016, (.17, .135, .09), ROPE, 4, rough=.02, cap=False)

    # ---- what a hut is made of
    def stilts(s, spots, deep, lean=.10):
        feet = []
        for x, z in spots:
            f = A([x * (1 + lean) + s.u(-.1, .1), -deep, z * (1 + lean) + s.u(-.1, .1)]); t = A([x, .12, z]); m = (f + t) / 2 + s.g.normal(0, .05, 3); s.tube([t, t * .7 + m * .3 + s.g.normal(0, .015, 3), m, f * .6 + m * .4, f], .105, (.075, .062, .046), taper=1.25, sides=9); feet.append((t, f)); s.lash(t - [0, .22, 0], f - t, .13)
        for i in range(len(feet)):
            (a, b), (c, d) = feet[i], feet[(i + 1) % len(feet)]; h = [.25, .80] if i % 2 else [.72, .18]
            s.tube([a + (b - a) * h[0], (a + (b - a) * h[0] + c + (d - c) * h[1]) / 2 + s.g.normal(0, .03, 3), c + (d - c) * h[1]], .05, (.085, .07, .05), sides=6)

    def deck(s, x0, x1, z0, z1, cut=None):
        z = z0
        for x in np.linspace(x0 + .25, x1 - .25, 4): s.beam((x, -.14, z0 + .05), (x, -.14, z1 - .05), .13, .16, c=(.075, .062, .046))
        while z < z1:
            w = s.u(.15, .25)
            if s.u(0, 1) > .03: s.beam((x0 - s.u(-.05, .22), s.u(-.012, .012), z + w / 2), (x1 + s.u(-.05, .22), s.u(-.012, .012), z + w / 2), w - .018, .05, c=(.135, .113, .085), bow=s.u(-.02, .02), cuts=3)
            z += w

    def wall(s, a, b, h, top=None, holes=(), c=(.125, .098, .070)):
        """Upright boards from a to b (on the deck), no two alike; top(t) adds to the height (a gable). holes: (t0, t1, y0, y1)."""
        a, b = A([a[0], 0, a[1]], float), A([b[0], 0, b[1]], float); L = np.linalg.norm(b - a); d = (b - a) / L; out = A([d[2], 0, -d[0]]) * -1; x = 0.
        while x < L - .02:
            w = min(s.u(.14, .27), L - x); t = (x + w / 2) / L; y1 = h + (top(t) if top else 0.); p = a + d * (x + w / 2) + out * s.u(-.014, .02); tilt = d * s.u(-.02, .02); runs = [(0., y1)]
            for t0, t1, q0, q1 in holes:
                if t0 * L - w * .35 < x + w / 2 < t1 * L + w * .35: runs = [r for lo, hi in runs for r in ((lo, min(hi, q0)), (max(lo, q1), hi)) if r[1] - r[0] > .04]
            for lo, hi in runs: s.beam(p + [0, lo - (s.u(0, .10) if lo == 0 else 0), 0], p + [0, hi, 0] + tilt, w - .008, .042, up=out, c=A(c) * ((1.25, 1.2, 1.15) if s.u(0, 1) > .85 else (1, 1, 1)), cuts=3, bow=s.u(-.012, .012))
            x += w
        # Nothing shines through the cracks but a little lamplight: a dark skin close behind the boards.
        t = np.linspace(0, 1, 9); lo = a - out * .05; cols = [lo + (b - a) * q for q in t]; hh = [h + (top(q) if top else 0.) - .02 for q in t]
        for i in range(8):
            mid = (t[i] + t[i + 1]) / 2; cut = [q for q in holes if q[0] < t[i + 1] and q[1] > t[i]]
            if not cut: s.quad([cols[i], cols[i + 1], cols[i + 1] + [0, hh[i + 1], 0], cols[i] + [0, hh[i], 0]], A([(0, 0)] * 4), (.012, .009, .007), WOOD, out)
        for y in (.35, h - .25):      # the rails the boards are pegged to, where no hole is
            e = [0.] + sorted(sum([[q[0] - .01, q[1] + .01] for q in holes if q[2] < y < q[3]], [])) + [1.]
            for t0, t1 in zip(e[::2], e[1::2]): s.beam(a + d * t0 * L + out * .05 + [0, y, 0], a + d * t1 * L + out * .05 + [0, y + s.u(-.04, .04), 0], .10, .045, up=out, c=(.095, .076, .055))
        return a, d, out, L

    def window(s, at, t, y, w=.62, h=.70, shut=True, light=1., bars=(1, 1)):
        """at = what wall() gave back. The frame stands proud, the pane sits back behind crossed bars, the light is the candle's on the sill."""
        a, d, out, L = at; p = a + d * (t * L) + [0, y, 0]; up = A([0, 1., 0]); W, H = w / 2, h / 2; fr = (.155, .118, .078)
        pane = [p - d * W - up * H, p + d * W - up * H, p + d * W + up * H, p - d * W + up * H]; s.quad([q - out * .035 for q in pane], A([(-1, -1), (1, -1), (1, 1), (-1, 1)], float), (light, s.u(0, 1), s.u(-.5, .5) * .5 + .5), LIGHT, out)
        for q in (-1, 1): s.beam(p + d * q * (W + .035) - up * (H + .05) + out * .035, p + d * q * (W + .035) + up * (H + .05) + out * .035, .09, .11, up=out, c=fr)
        s.beam(p - d * (W + .14) + up * (H + .05) + out * .045, p + d * (W + .12) + up * (H + .05 + s.u(-.02, .02)) + out * .045, .11, .13, up=out, c=fr); s.beam(p - d * (W + .16) - up * (H + .05) + out * .08, p + d * (W + .15) - up * (H + .05) + out * .08, .07, .22, up=out, c=fr)
        for i in range(bars[0]): x = ((i + 1) / (bars[0] + 1) * 2 - 1) * W; s.beam(p + d * x - up * H, p + d * x + up * H, .032, .035, up=out, c=(.07, .054, .038), cuts=1)
        for i in range(bars[1]): x = ((i + 1) / (bars[1] + 1) * 2 - 1) * H; s.beam(p - d * W + up * x, p + d * W + up * (x + s.u(-.01, .01)), .032, .035, up=out, c=(.07, .054, .038), cuts=1)
        if shut:
            for q in (-1, 1):
                if s.u(0, 1) < .25: continue
                hinge = p + d * q * (W + .09) + out * .07; sw = unit(d * q * np.cos(k := s.u(.15, .9)) + out * np.sin(k)); sag = s.u(-.05, .02); n = np.cross(sw, up)
                for i in range(3): s.beam(hinge + sw * (.07 + i * W * .31) - up * (H - sag * i), hinge + sw * (.07 + i * W * .31) + up * (H + sag * i), W * .30, .03, up=n, c=(.10, .105, .075), cuts=1)
                for y_ in (-.55, .55): s.beam(hinge + up * y_ * H - n * .025 * q, hinge + sw * W * .92 + up * (y_ * H + sag) - n * .025 * q, .07, .03, up=n, c=(.085, .08, .058), cuts=1)
        s.lights.append([*(p + out * .25).round(3).tolist(), .55 * light])

    def door(s, at, t, w=.86, h=1.85):
        a, d, out, L = at; p = a + d * t * L; up = A([0, 1., 0]); n = 4; fr = (.145, .110, .074)
        for i in range(n): x = ((i + .5) / n - .5) * w; s.beam(p + d * x + [0, .03, 0] - out * .03, p + d * x + [0, h - .05 * abs(x), 0] - out * .03, w / n - .01, .04, up=out, c=(.105, .072, .046))
        for y in (.35, 1.45): s.beam(p - d * w * .45 + up * y, p + d * w * .45 + up * (y + .03), .10, .04, up=out, c=(.09, .062, .04)); s.beam(p - d * w * .5 + up * y + out * .025, p - d * w * .05 + up * y + out * .025, .045, .012, up=out, c=(.05, .05, .052), m=IRON, cuts=1)
        for q in (-1, 1): s.beam(p + d * q * (w / 2 + .05), p + d * q * (w / 2 + .05) + up * (h + .05), .11, .14, up=out, c=fr)
        s.beam(p - d * (w / 2 + .18) + up * (h + .09), p + d * (w / 2 + .18) + up * (h + .07), .15, .17, up=out, c=fr); q = p + d * w * .34 + up * .95 + out * .03; a_ = np.linspace(0, 2 * np.pi, 10); s.tube(q + np.cos(a_)[:, None] * d * .05 + np.sin(a_)[:, None] * up * .05, .011, (.05, .05, .052), IRON, 5, cap=False)

    def thatch(s, f, n_u, rows, lap=.62, c=(.150, .118, .066), ragged=.75, size=.15):
        """Reed in courses, each a row of bundles lying over the one below. f(u 0..1, v 0 eave .. 1 ridge) -> the point, and the way out."""
        for j in range(rows):
            v0 = j / rows; k = max(3, int(n_u(v0))); old = s.u(.72, 1.1)
            for i in range(k):
                u = (i + .5 + s.u(-.25, .25)) / k; lo, n = f(u, v0); hi, _ = f(u, min(v0 + 1.55 / rows, 1.)); down = unit(lo - hi); drop = s.u(0, ragged) * .30 + (.18 if j == 0 else .06); side, _ = f(min(u + .5 / k, 1), v0); side2, _ = f(max(u - .5 / k, 0), v0); w = np.linalg.norm(side - side2) * .80 + .03; x = unit(side - side2); n = unit(np.cross(down, x)); n = n if n @ f(u, v0)[1] > 0 else -n
                th = size * s.u(.75, 1.2); tip = lo + down * drop; P, N, T = [], [], []; prof = A([(-1, -.5), (-.72, .18), (-.25, .42), (.25, .42), (.72, .18), (1, -.5)]); bend = s.g.normal(0, .035, 2); o = s.u(0, 30)
                for q, (g, kw, kt) in enumerate(((0., 1.10, .95), (.35, 1.02, 1.), (1., .80, .55))):
                    m = tip + (hi - tip) * g + x * bend[0] * (1 - g) + n * (.03 + (0 if g else -.02)); J = s.g.normal(0, .10, 6) if q == 0 else np.zeros(6); P.append(m + prof[:, :1] * x * w * .5 * kw + prof[:, 1:] * n * th * kt - down * J[:, None] * -1); N.append(unit(prof[:, :1] * x * .9 + n * (.55 + prof[:, 1:]))); T.append(np.c_[np.full(6, o + g * np.linalg.norm(hi - tip)), prof[:, 0] * w * .5 + o * .3])
                P, N, T = np.vstack(P), np.vstack(N), np.vstack(T); F = []
                for r in range(2):
                    for q in range(5): a, b = r * 6 + q, (r + 1) * 6 + q; F += [[a, a + 1, b + 1], [a, b + 1, b]]
                g_ = np.cross(P[F[4][1]] - P[F[4][0]], P[F[4][2]] - P[F[4][0]]) @ n; F = F if g_ > 0 else [[q[0], q[2], q[1]] for q in F]; tint = A(c) * old * s.u(.66, 1.30) * ((.80, .95, .72) if s.u(0, 1) > .72 else (1, 1, 1)); shade = np.repeat([1.10, .95, .70], 6)[:, None]; s.mesh(P, N, T, tint * shade, REED, F)
                cut = P[:6]; s.mesh(cut, down, np.c_[prof[:, 0] * w * 9, prof[:, 1] * 2 + o], tint * .42, REED, [[0, q, q + 1] if g_ < 0 else [0, q + 1, q] for q in range(1, 5)])

    def gable_roof(s, hx, hz, y, rise, over=.45, sag=.14, rows=7, c=(.150, .118, .066), break_=0.):
        """Ridge along z. It sags in the middle and the eaves hang low."""
        for q in (-1, 1):
            def f(u, v, q=q):
                z = (u * 2 - 1) * (hz + over * (1 - .25 * v)); run = hx + over; dip = sag * np.cos(np.clip(z / hz, -1, 1) * np.pi / 2) * (.4 + .6 * v); x = run * (1 - v); h = y - over * rise / hx * .8 + (rise + over * rise / hx * .8) * (v ** (1.12 + break_)) - dip; n = unit(A([rise, hx * 1.1, 0.])); return A([x * q, h, z]), A([n[0] * q, n[1], 0])
            s.thatch(f, lambda v: (hz + over) * 2 / .155, rows, c=c); P = [[f(u, v)[0] - f(u, v)[1] * .05 for u in np.linspace(.03, .97, 5)] for v in np.linspace(.04, 1, 5)]
            for i in range(4):
                for j in range(4): R = [P[i][j], P[i][j + 1], P[i + 1][j + 1], P[i + 1][j]]; n = f(.5, .5)[1]; R = R if np.cross(R[1] - R[0], R[2] - R[0]) @ n > 0 else R[::-1]; s.quad(R, A([(0, 0)] * 4), A(c) * .3, REED, n); s.quad([r - n * .03 for r in R[::-1]], A([(0, 0)] * 4), A(c) * .18, REED, -n)
            for z in np.linspace(-hz - over * .5, hz + over * .5, 5): s.tube([(q * (hx + over * .8), f(.5, .06)[0][1] - .10 + .0 * z, z), (0, f((z / (hz + over) + 1) / 2, 1)[0][1] - .12, z)], .045, (.085, .068, .048), sides=6)      # rafters under the eaves
        top = lambda z: y + rise - sag * np.cos(np.clip(z / hz, -1, 1) * np.pi / 2) + .05
        zz = np.linspace(-hz - over * .85, hz + over * .85, 9)      # the ridge: a fat roll of reed, sewn down, and crossed sticks along it
        for i in range(len(zz) - 1):
            a, b = zz[i] - .05, zz[i + 1] + .05; s.tube([(s.u(-.03, .03), top(a), a), (0, top((a + b) / 2) + .04, (a + b) / 2), (s.u(-.03, .03), top(b), b)], .17 * s.u(.9, 1.1), A(c) * .85, REED, 9, rough=.08)
            for q in (-1, 1): s.tube([(q * .52, top(zz[i]) - .52 * rise / hx - .02 + .12, zz[i] + .08), (-q * .20, top(zz[i]) + .34, zz[i] + .08 + q * .05)], .028, (.105, .085, .06), sides=5)
        return top

    def cone_roof(s, r, y, rise, over=.55, rows=8, c=(.150, .118, .066), lean=(0., 0.)):
        def f(u, v):
            a = u * 2 * np.pi; R = (r + over) * (1 - v) ** .92 + .05; h = y - over * .55 + (rise + over * .55) * v ** 1.08; return A([np.sin(a) * R + lean[0] * v ** 2, h, np.cos(a) * R + lean[1] * v ** 2]), unit(A([np.sin(a) * rise, r, np.cos(a) * rise]))
        s.thatch(f, lambda v: 2 * np.pi * (r + over) * (1 - v) / .165 + 4, rows, c=c); a = np.linspace(0, 1, 19)
        for v0, v1 in ((.03, .5), (.5, .98)):
            for i in range(18):
                R = [f(a[i], v0)[0], f(a[i + 1], v0)[0], f(a[i + 1], v1)[0], f(a[i], v1)[0]]; n = f((a[i] + a[i + 1]) / 2, .5)[1]; s.quad([q - n * .05 for q in R], A([(0, 0)] * 4), A(c) * .3, REED, n); s.quad([q - n * .08 for q in R[::-1]], A([(0, 0)] * 4), A(c) * .18, REED, -n)
        p = f(0, 1)[0] * [0, 1, 0] + [lean[0], 0, lean[1]]; s.tube([p - [0, .35, 0], p + [0, .05, 0], p + [.03, .38, 0]], .20, A(c) * .9, REED, 9, taper=.35, rough=.08); s.lash(p + [0, .05, 0], (0, 1, 0), .22); s.tube([p + [0, .3, 0], p + [.05, .95, .02]], .025, sides=5); return p

    def ladder(s, x, z, deep, out=.9, side=0.):
        for q in (-.24, .24): s.tube([(x + q, .55, z + .04), (x + q * 1.1 + side * .5, -deep * .5, z + out * .5 + .05), (x + q * 1.15 + side, -deep, z + out)], .042, (.12, .096, .066), sides=6)
        n = int(deep / .30)
        for i in range(n): f = (i + .5) / n; p = A([x + side * f, .05 - (deep + .05) * f, z + .05 + out * f]); s.tube([p - [.31, s.u(-.02, .02), 0], p + [.31, s.u(-.02, .02), 0]], .028, (.135, .11, .078), sides=5)

    def rail(s, pts, h=.85):
        pts = [A([p[0], 0, p[1]], float) for p in pts]
        for p in pts: s.tube([p - [0, .1, 0], p + [s.u(-.03, .03), h * .5, s.u(-.03, .03)], p + [s.u(-.05, .05), h + s.u(0, .12), s.u(-.05, .05)]], .045, (.115, .092, .064), sides=6)
        for a, b in zip(pts, pts[1:]): s.tube([a + [0, h - .02, 0], (a + b) / 2 + [0, h - s.u(.03, .10), 0], b + [0, h - .02, 0]], .034, (.12, .096, .066), sides=6); s.rope(a + [0, h * .5, 0], b + [0, h * .5, 0], .05)

    def net(s, a, b, drop, cells=(15, 8), belly=.25, out=(0, 0, 1)):
        """Hung to dry between two points: knotted twine, really open. Corks along the top, a few weights below."""
        a, b, out = A(a, float), A(b, float), A(out, float); nu, nv = cells; U, V = np.meshgrid(np.linspace(0, 1, nu * 2 + 1), np.linspace(0, 1, nv * 2 + 1)); ph = s.u(0, 6)
        P = a + (b - a) * U[..., None] - A([0, 1., 0]) * (.35 * np.sin(np.pi * U) ** 2 * (1 - .4 * V) + V * drop * (.75 + .25 * np.cos(U * 7 + ph)))[..., None] + out * (belly * V * np.sin(U * 9 + ph) * .5 + .05)[..., None]
        for i in range(nv * 2):
            for j in range(nu * 2):
                if (i + j) % 2 == 0: p, q = P[i, j], P[i + 1, j + 1]
                else: p, q = P[i, j + 1], P[i + 1, j]
                s.tri(p, q, .0075)
        s.tube(P[0, ::2], .014, (.17, .135, .09), ROPE, 5, cap=False)
        for j in range(1, nu * 2, 4): s.tube([P[0, j] - (b - a) * .012, P[0, j] + (b - a) * .012], .042, (.28, .17, .09), WOOD, 7)
        for j in range(0, nu * 2, 6): s.tube([P[-1, j], P[-1, j] - [0, .09, 0]], .024, (.14, .14, .135), CLAY, 6)

    def tri(s, p, q, r):
        d = unit(q - p); x = unit(np.cross(d, [.2, .3, 1.])) * r; y = np.cross(d, x); D = [x, -x * .5 + y * .87, -x * .5 - y * .87]; P = [p + k for k in D] + [q + k for k in D]; s.mesh(P, unit(A(D + D)), A([(0, 0)] * 6), (.19, .165, .12), ROPE, [[i, (i + 1) % 3, 3 + (i + 1) % 3] for i in range(3)] + [[i, 3 + (i + 1) % 3, 3 + i] for i in range(3)])

    def lantern(s, p, size=1.):
        """Hanging from p: an iron cage, a roof of tin, four panes with a flame between them."""
        p = A(p, float); k = size; ir = (.045, .042, .040); s.tube([p, p - [0, .10 * k, 0]], .008 * k, ir, IRON, 4, cap=False); c = p - [0, .34 * k, 0]; w, h = .085 * k, .125 * k
        for i in range(4):
            a = i * np.pi / 2 + np.pi / 4; b = a + np.pi / 2; e = lambda q, r, y: c + [np.sin(q) * r * 1.414, y, np.cos(q) * r * 1.414]
            s.tube([e(a, w, -h), e(a, w, h)], .010 * k, ir, IRON, 4, cap=False); n = A([np.sin((a + b) / 2), 0, np.cos((a + b) / 2)]); s.quad([e(a, w * .93, -h), e(b, w * .93, -h), e(b, w * .93, h), e(a, w * .93, h)], A([(-1, -1), (1, -1), (1, 1), (-1, 1)], float), (1.25, .5, .5), LIGHT, n); s.quad([e(a, w * 1.45, h), e(b, w * 1.45, h), e(b, w * .30, h + .11 * k), e(a, w * .30, h + .11 * k)], A([(0, 0), (.2, 0), (.15, .1), (.05, .1)]), ir, IRON, unit(n + [0, 1, 0]))
            for y in (-h, h): s.tube([e(a, w * 1.05, y), e(b, w * 1.05, y)], .012 * k, ir, IRON, 4, cap=False)
            s.quad([e(a, w * 1.1, -h - .02 * k)] * 2 + [e(b, w * 1.1, -h - .02 * k), c - [0, h + .02 * k, 0]], A([(0, 0)] * 4), ir, IRON, A([0, -1., 0])); s.quad([e(b, w * 1.45, h), e(a, w * 1.45, h), c + [0, h, 0], c + [0, h, 0]], A([(0, 0)] * 4), ir, IRON, A([0, -1., 0]))
        s.lights.append([*c.round(3).tolist(), 1.])

    def chimney(s, p, h):
        """Field stones set in clay, a pot on top, a little crooked."""
        p = A(p, float); y = 0.; lean = s.g.normal(0, .05, 2)
        while y < h:
            d = s.u(.13, .20); r = .25 - .05 * y / h; k = 6; o = s.u(0, 1)
            for i in range(k): a = (i + o) / k * 2 * np.pi; x = A([np.sin(a), 0, np.cos(a)]); t = A([x[2], 0, -x[0]]); c = p + x * r + [lean[0] * y, y + d / 2, lean[1] * y]; s.beam(c - t * r * .52, c + t * r * .52, .15, d * .92, c=A([.145, .14, .125]) * s.u(.6, 1.2), m=CLAY, cuts=2, worn=.34)
            y += d * .96
        q = p + [lean[0] * h, h, lean[1] * h]; s.tube([q - [0, .1, 0], q + [0, .12, 0], q + [0, .34, 0]], .15, (.20, .105, .062), CLAY, 10, taper=.8, cap=False); s.smoke = (q + [0, .34, 0]).round(3).tolist()

    def barrel(s, p, r=.24, h=.6):
        p = A(p, float); a = np.arange(11) / 11 * 2 * np.pi
        for q in a: x = A([np.sin(q), 0, np.cos(q)]); s.beam(p + x * r * .9, p + x * r * .9 + [0, h, 0], r * .56, .03, up=x, c=(.13, .095, .06), bow=.035, cuts=4)
        for y in (.2, .8): t = np.linspace(0, 2 * np.pi, 14); s.tube(p + np.c_[np.sin(t) * (r * .9 + .045), np.full(14, h * y), np.cos(t) * (r * .9 + .045)], .016, (.05, .048, .045), IRON, 4, cap=False)
        s.mesh(p + np.c_[np.sin(a) * r * .88, np.full(11, h * .9), np.cos(a) * r * .88], A([0, 1., 0]), np.c_[np.sin(a), np.cos(a)], (.03, .03, .03), IRON, [[0, i, i + 1] for i in range(1, 10)])

    def basket(s, p, r=.22, h=.3):
        p = A(p, float)
        for i in range(7): y = i / 6 * h; R = r * (.72 + .28 * np.sin(1.2 * (i + 1) / 6)); t = np.linspace(0, 2 * np.pi, 13); s.tube(p + np.c_[np.sin(t) * R, y + .012 * np.sin(t * 6 + i * np.pi), np.cos(t) * R], .027, (.20, .145, .08), REED, 5, cap=False)

    def fish(s, a, b, n=7):
        a, b = A(a, float), A(b, float); s.rope(a, b, .06)
        for i in range(n):
            f = (i + .7) / (n + .4); p = a + (b - a) * f - [0, .06 * 4 * f * (1 - f), 0]; L = s.u(.26, .42); tw = s.u(-.5, .5); d = A([np.cos(tw), 0, np.sin(tw)]); k = np.linspace(0, 1, 7); w = .005 + .055 * np.sin(np.pi * k ** .75) ** .8 * (L / .34)
            P = np.vstack([np.vstack([p - [0, L * q, 0] + d * ww, p - [0, L * q, 0] + np.cross(d, [0, 1, 0]) * ww * .35, p - [0, L * q, 0] - d * ww, p - [0, L * q, 0] - np.cross(d, [0, 1, 0]) * ww * .35]) for q, ww in zip(k, w)]); F = sum([[[r * 4 + j, r * 4 + (j + 1) % 4, r * 4 + 4 + (j + 1) % 4], [r * 4 + j, r * 4 + 4 + (j + 1) % 4, r * 4 + 4 + j]] for r in range(6) for j in range(4)], [])
            N = unit(P - np.repeat(A([p - [0, L * q, 0] for q in k]), 4, 0)); s.mesh(P, N, np.c_[P[:, 1], P[:, 0]], (.22, .20, .17), CLAY, F + [[q[0], q[2], q[1]] for q in F]); e = p - [0, L, 0]; s.mesh([e, e - [0, .09, 0] + d * .05, e - [0, .05, 0], e - [0, .09, 0] - d * .05], np.cross(d, [0, 1, 0]), A([(0, 0)] * 4), (.17, .15, .125), CLAY, [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]])


# ---- the huts. Each has its own plan, roof and trade.
def fisher():
    """Long, low, its ridge gone soft; nets along the porch."""
    h = Hut(3); X, Z = 1.75, 1.45; h.stilts([(1.9, 2.1), (-1.9, 2.1), (-1.9, -1.5), (1.9, -1.5)], 3.0); h.deck(-2.1, 2.1, -1.7, 2.5); rise = 1.75; g = lambda t: rise * (1 - abs(2 * t - 1)) - .12
    w = h.wall((-X, Z), (X, Z), 1.95, g, [(.18, .43, 0, 1.95), (.60, .80, .78, 1.52), (.43, .57, 2.38, 2.86)]); h.door(w, .305); h.window(w, .70, 1.15); b = h.wall((X, -Z), (-X, -Z), 1.95, g, [(.40, .60, .8, 1.5)]); h.window(b, .5, 1.15, light=.8); r = h.wall((X, Z), (X, -Z), 1.95, None, [(.36, .62, .8, 1.5)]); h.window(r, .49, 1.15); h.wall((-X, -Z), (-X, Z), 1.95)
    w2 = (w[0] + [0, 0, .0], w[1], w[2], w[3]); h.window(w2, .5, 2.62, w=.40, h=.44, shut=False, light=.7); h.gable_roof(X, Z, 1.98, rise, sag=.20); h.chimney((.95, 1.9, -.75), 2.1)
    h.rail([(2.0, 2.4), (.6, 2.45), (-.35, 2.4)]); h.rail([(-1.25, 2.4), (-2.0, 2.4)]); h.ladder(-.8, 2.5, 3.0); h.tube([(-2.02, 0, 2.38), (-2.05, 1.2, 2.40), (-2.0, 2.45, 2.44)], .05); h.tube([(2.02, 0, 2.38), (2.06, 1.2, 2.40), (2.0, 2.3, 2.44)], .05); h.net((.15, 2.15, 2.46), (2.02, 2.25, 2.46), 1.15); h.rope((-2.0, 2.4, 2.44), (2.0, 2.28, 2.44), .12); h.lantern((-1.05, 2.14, 2.44), 1.25); h.barrel((1.55, .03, 1.85)); h.basket((1.05, .03, 2.0)); return h


def eeler():
    """Round, woven tight, a hat of reed that comes down over its ears; eels drying."""
    h = Hut(11); R = 1.65; a = np.linspace(0, 2 * np.pi, 9)[:-1] + np.pi / 8; h.stilts([(np.sin(q) * 1.75, np.cos(q) * 1.75) for q in a[::2]] + [], 3.0, .16); h.deck(-1.9, 1.9, -1.8, 2.45); n = 8
    for i in range(n):
        p, q = -a[i] + np.pi / 4, -a[(i + 1) % n] + np.pi / 4; p, q = (i - .5) / n * 2 * np.pi, (i + .5) / n * 2 * np.pi; P, Q = (np.sin(p) * R, np.cos(p) * R), (np.sin(q) * R, np.cos(q) * R); hole = {0: [(.13, .87, 0, 1.95)], 1: [(.24, .76, .75, 1.40)], 3: [(.24, .76, .75, 1.40)], 7: [(.24, .76, .75, 1.40)], 5: [(.24, .76, .75, 1.40)]}.get(i, []); w = h.wall(P, Q, 2.0, None, hole, c=(.118, .098, .066))
        if i == 0: h.door(w, .5, w=.84)
        elif hole: h.window(w, .5, 1.075, w=.56, h=.58, shut=i != 7, bars=(1, 1) if i != 1 else (2, 1))
        h.tube([(P[0] * 1.03, 0, P[1] * 1.03), (P[0] * 1.03, 2.05, P[1] * 1.03)], .07, (.09, .072, .05), sides=7)
    h.cone_roof(R, 2.0, 2.3, lean=(.25, -.1)); h.chimney((-.85, 2.2, -.55), 1.7); h.ladder(.75, 2.45, 3.0, side=.3); h.tube([(-1.75, 0, 2.3), (-1.78, 1, 2.34), (-1.72, 1.9, 2.3)], .05); h.tube([(-.25, 0, 2.3), (-.2, 1, 2.34), (-.25, 1.85, 2.3)], .05); h.fish((-1.74, 1.75, 2.3), (-.24, 1.72, 2.3), 8); h.rail([(1.75, 2.3), (1.3, 2.35)]); h.basket((-1.35, .03, 2.0)); h.basket((-.85, .03, 2.15), .17, .24); h.lantern((.62, 1.66, 2.02), 1.2); return h


def tower():
    """Two rooms, one on the other, and the upper one a little out of true: whoever keeps watch over the fen."""
    h = Hut(23); X, Z = 1.25, 1.2; h.stilts([(1.4, 1.9), (-1.4, 1.9), (-1.4, -1.25), (1.4, -1.25)], 3.0, .14); h.deck(-1.6, 1.6, -1.4, 2.2); w = h.wall((-X, Z), (X, Z), 2.05, None, [(.12, .50, 0, 1.95), (.64, .88, .80, 1.45)]); h.door(w, .31, w=.84); h.window(w, .76, 1.12, w=.52, h=.58); r = h.wall((X, Z), (X, -Z), 2.05, None, [(.36, .64, .8, 1.5)]); h.window(r, .5, 1.15); h.wall((X, -Z), (-X, -Z), 2.05); l = h.wall((-X, -Z), (-X, Z), 2.05, None, [(.36, .64, .8, 1.5)]); h.window(l, .5, 1.15)
    V, n0 = len(h.V), h.n; X2, Z2, rise = 1.5, 1.45, 1.75; g = lambda t: rise * (1 - abs(2 * t - 1)) - .12
    for z in np.linspace(-Z2, Z2, 5): h.beam((-X2 - .12, 0, z), (X2 + .12, 0, z), .12, .15, c=(.08, .065, .047))
    w = h.wall((-X2, Z2), (X2, Z2), 1.55, g, [(.14, .40, .45, 1.15), (.58, .86, .45, 1.15)]); h.window(w, .27, .80); h.window(w, .72, .80, light=.85); r = h.wall((X2, Z2), (X2, -Z2), 1.55, None, [(.36, .64, .45, 1.15)]); h.window(r, .5, .80); b = h.wall((X2, -Z2), (-X2, -Z2), 1.55, g, [(.36, .64, .45, 1.15)]); h.window(b, .5, .80); h.wall((-X2, -Z2), (-X2, Z2), 1.55); h.gable_roof(X2, Z2, 1.58, rise, over=.40, sag=.10, rows=7, c=(.135, .116, .072)); h.chimney((-.7, 1.7, -.5), 1.95)
    t = .045; M = A([[np.cos(t), -np.sin(t), 0], [np.sin(t), np.cos(t), 0], [0, 0, 1]])      # the upper room leans
    for i in range(V, len(h.V)): h.V[i] = h.V[i] @ M.T + [.10, 2.15, .06]; h.N[i] = h.N[i] @ M.T
    h.lights = [[*(M @ q[:3] + [.10, 2.15, .06]).round(3).tolist(), q[3]] if k >= 4 else q for k, q in enumerate(h.lights)]; h.smoke = (M @ h.smoke + [.10, 2.15, .06]).round(3).tolist()
    for q in (-1, 1): h.beam((q * X, 1.35, Z + .05), (q * (X2 - .05), 2.05, Z2 + .05), .11, .11, c=(.10, .08, .056))
    h.ladder(.55, 2.2, 3.0, side=-.25); h.rail([(-1.5, 2.1), (-.4, 2.12), (.15, 2.1)]); h.rail([(.95, 2.1), (1.5, 2.1)]); h.beam((1.3, 3.05, 1.45), (1.35, 3.0, 2.35), .08, .09); h.lantern((1.35, 2.95, 2.28), 1.35); h.net((-1.5, .85, 2.16), (-.1, .85, 2.16), .8, (11, 5)); h.barrel((-1.2, .03, 1.65), .22, .55); return h


def netmaker():
    """Half hut, half open porch under one long roof; the nets hang where the wind comes through."""
    h = Hut(37); X, Z = 1.55, 2.3; h.stilts([(1.7, 2.3), (-1.7, 2.3), (-1.7, -2.2), (1.7, -2.2)], 3.0); h.deck(-1.9, 1.9, -2.5, 2.7); rise = 1.55; g = lambda t: rise * (1 - abs(2 * t - 1)) - .12
    w = h.wall((-X, .35), (X, .35), 1.9, g, [(.52, .80, 0, 1.9), (.14, .36, .78, 1.45)], c=(.115, .098, .078)); h.door(w, .66); h.window(w, .25, 1.12, w=.58, h=.62); h.wall((X, -Z), (-X, -Z), 1.9, g, c=(.115, .098, .078)); r = h.wall((X, .35), (X, -Z), 1.9, None, [(.38, .60, .8, 1.5)], c=(.115, .098, .078)); h.window(r, .49, 1.15); l = h.wall((-X, -Z), (-X, .35), 1.9, None, [(.38, .60, .8, 1.5)], c=(.115, .098, .078)); h.window(l, .49, 1.15)
    for q in (-1, 1): h.tube([(q * X, 0, Z), (q * X + h.u(-.05, .05), 1, Z), (q * X, 2.0, Z)], .085, sides=8); h.beam((q * X, 1.92, -Z), (q * X, 1.9, Z + .1), .13, .13); h.beam((q * X, 1.25, Z), (q * (X - .6), 1.85, Z), .08, .08)
    h.beam((-X - .1, 1.92, Z), (X + .1, 1.86, Z), .13, .14); h.gable_roof(X, Z, 1.95, rise, over=.42, sag=.24, rows=6, c=(.140, .106, .060)); h.chimney((.75, 1.9, -1.3), 1.9); h.net((-1.5, 1.72, 2.36), (.25, 1.72, 2.36), 1.35, (15, 9)); h.net((-1.5, 1.75, 2.2), (-1.5, 1.75, .5), 1.1, (13, 7), out=(-1, 0, 0)); h.lantern((.95, 1.78, 2.3), 1.25); h.ladder(1.0, 2.7, 3.0, side=-.2); h.rail([(-1.8, 2.6), (-.7, 2.62), (.45, 2.6)]); h.basket((1.3, .03, 1.5)); h.basket((-1.1, .03, .75), .26, .34); h.barrel((-.55, .03, .8), .2, .5); return h


def post():
    """A lantern by the path, on whatever branch was bent the right way."""
    h = Hut(41); h.tube([(0, -1.2, 0), (.03, .2, .02), (-.05, 1.3, 0), (.04, 2.3, .03), (.22, 2.85, .02), (.52, 3.02, 0), (.74, 2.92, 0)], .075, (.085, .07, .05), taper=.45, sides=8); h.tube([(-.03, 1.9, 0), (.2, 2.3, .03), (.42, 2.95, .02)], .03, sides=5); h.lash((.0, 2.0, .02), (0, 1, 0), .085); h.lash((.68, 2.95, 0), (1, 0, 0), .05, 2); h.lantern((.68, 2.93, 0), 1.7); h.tube([(-.18, .25, .1), (0, .32, .08), (.16, .30, .12)], .02, c=(.17, .135, .09), m=ROPE); return h


if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); head = {}
    for f in (fisher, eeler, tower, netmaker, post):
        h = f(); V, N, T, C = (np.vstack(q) for q in (h.V, h.N, h.T, h.C)); F = np.vstack(h.F); n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); m = N[F].mean(1); ok = np.linalg.norm(n, axis=1) > 1e-9; F, n, m = F[ok], n[ok], m[ok]; back = (n * m).sum(1) < 0; F[back] = F[back][:, ::-1]      # every face looks the way its normals do
        open(f'{out}/{f.__name__}.bin', 'wb').write(b''.join([V.astype('<f4').tobytes(), unit(N).astype('<f4').tobytes(), T.astype('<f4').tobytes(), C.astype('<f4').tobytes(), F[:, ::-1].astype('<i4').tobytes()])); head[f.__name__] = dict(v=len(V), f=len(F), lights=h.lights, smoke=h.smoke); print(f.__name__, len(V), 'points', len(F), 'triangles', V.min(0).round(2), V.max(0).round(2))
    json.dump(head, open(f'{out}/huts.json', 'w'))
