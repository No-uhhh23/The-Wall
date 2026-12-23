"""Lily's fountain: tiers of open lilies carved from one white marble, three cranes with lifted
wings on the rocks under them, in an eight-lobed basin with a carved frieze.

    python3 tools/garden/fountain.py [out dir] [quick]
    godot --headless --path . --script res://tools/garden/bake.gd -- <out dir>/fountain.bin fountain
"""
import os, sys, time
import numpy as np
from carve import *

R = np.random.default_rng(19)
POOL = .44          # where the water stands in the basin
RIM = .59
BOWL1, BOWL2 = 1.50, 2.43      # ... and in the two flowers


def cum(f, du):
    return np.concatenate([[0], np.cumsum((f[1:] + f[:-1]) * .5 * du)])


def petal(name, az, r0, y0, L, W, th, curl=0., cup=(.35, .1), T=.022, ripple=.012, veins=11, wide=.56, tip=.72, curl_at=.6, lean=0., waves=2.5,
          low=(13, 14), density=1., groove=1., gild=0., seed=0, tilt=0., base=.3, wet=1.):
    """A petal or a leaf: from (r0, y0) out along az. th: its angle to the ground at the root and further out,
    degrees; curl: how far the last part turns down again."""
    n = 401; U = np.linspace(0, 1, n); du = U[1]
    t = np.radians(th[0]) + np.radians(th[1] - th[0]) * smooth(0, 1, U) ** .8 - np.radians(curl) * np.clip((U - curl_at) / (1 - curl_at), 0, 1) ** 1.5
    r = r0 + L * cum(np.cos(t), du); y = y0 + L * cum(np.sin(t), du)
    side = lean * L * U ** 1.7
    ph = np.random.default_rng(seed).random(4) * TAU
    ca, sa = np.cos(az), np.sin(az)
    q = np.log(.5) / np.log(wide)

    def fn(u, s):
        i = lambda a: np.interp(u, U, a)
        phi = TAU * s; v = -np.cos(phi); up = np.sin(phi)
        shape = np.maximum(np.sin(np.pi * np.clip(u, 0, 1) ** q), 0) ** tip
        shape = np.maximum(shape, base * (1 - smooth(0, .35, u)))
        w = W * .5 * shape
        tt = i(t); tr, ty = np.cos(tt), np.sin(tt); nr, ny = -ty, tr             # the petal's face looks up / inward
        c = (cup[0] + (cup[1] - cup[0]) * smooth(.1, .95, u)) * w
        wave = ripple * np.abs(v) ** 2.2 * np.sin(TAU * waves * u + np.where(v > 0, ph[0], ph[1])) * smooth(.12, .5, u) * (1 - .7 * smooth(.88, 1, u))
        thick = T * (.35 + .65 * shape ** .5) * (1 - .45 * u)
        off = np.sign(up) * np.abs(up) ** .75 * thick * .5
        # the carving: veins that run together at root and tip, a midrib, tool marks almost worn away
        k = np.abs(((v * veins * .5) % 1) - .5) * 2
        fade = smooth(.03, .16, u) * (1 - smooth(.86, .99, u)) * (1 - np.abs(v) ** 5)
        carve = -.0026 * groove * np.exp(-((1 - k) / .30) ** 2) * fade - .0050 * groove * np.exp(-(v / .05) ** 2) * smooth(0, .1, u) * (1 - smooth(.8, .97, u)) * np.sign(up)
        carve = carve + .0016 * groove * np.cos(v * veins * .5 * TAU) * fade
        off = off + np.sign(up) * carve * np.clip(np.abs(up) * 3, 0, 1)
        d = c * v * v + wave + off
        x_r = i(r) + nr * d; x_y = i(y) + ny * d; x_s = i(side) + v * w * np.cos(tilt) ; x_y = x_y + v * w * np.sin(tilt)
        P = np.stack([x_r * ca - x_s * sa, x_y, x_r * sa + x_s * ca], -1)
        N = np.stack([nr * ca, ny, nr * sa], -1) * np.sign(up)[..., None]
        return P + N * (noise(P + seed, 16., 2) * .0011)[..., None] * np.clip(np.abs(up) * 3, 0, 1)[..., None]

    def mask(u, s, P):
        v = np.abs(np.cos(TAU * s))
        edge = smooth(.93, .985, np.maximum(v, smooth(.7, 1, u) * .0 + v)) * smooth(.25, .5, u)
        g = gild * np.maximum(edge, smooth(.965, .985, u))
        return np.clip(g, 0, 1), np.clip(.25 + .75 * smooth(.2, .9, u) * (.45 + .55 * v), 0, 1), wet * np.clip(1.15 - v * .9, 0, 1) * smooth(.05, .2, u)
    g = Grid(name, fn, low, mask, density)
    g.spine = lambda us: fn(A(us), 0 * A(us) + .25)          # down the middle of the upper face
    return g


def tube(name, pts, rad, low=(16, 9), flutes=0, depth=.1, spin=0., density=1., nodes=(), gild=None, wet=0., bumps=None, dirt=1.):
    """A stalk along pts, radius rad(u) or a row of radii."""
    from scipy.interpolate import CubicSpline
    pts = A(pts); k = np.linspace(0, 1, len(pts)); cs = CubicSpline(k, pts)
    n = 201; U = np.linspace(0, 1, n); C = cs(U)
    rr = rad(U) if callable(rad) else CubicSpline(np.linspace(0, 1, len(rad)), rad)(U)
    T = unit(np.gradient(C, axis=0)); X = np.zeros((n, 3)); x = unit(np.cross(T[0], [.31, .2, .93]))
    for i in range(n): x = unit(x - T[i] * (x @ T[i])); X[i] = x
    Y = np.cross(T, X)

    def fn(u, s):
        i = lambda a: np.stack([np.interp(u, U, a[:, j]) for j in range(3)], -1)
        a = TAU * s + spin * u
        r = np.interp(u, U, rr)
        if flutes: r = r * (1 - depth * np.exp(-((np.abs(((s * flutes) % 1) - .5) * 2 - 1) / .35) ** 2))
        for at, w, h in nodes: r = r * (1 + h * np.exp(-((u - at) / w) ** 2))
        if bumps: r = r * (1 + bumps(u, s))
        P = i(C) + (i(X) * np.cos(a)[..., None] + i(Y) * np.sin(a)[..., None]) * r[..., None]
        return P
    return Grid(name, fn, low, lambda u, s, P: (0 * u if gild is None else gild(u, s), 0 * u + .15, 0 * u + wet), density, dirt=dirt)


def ball(name, c, r, low=(7, 9), squash=(1, 1, 1), gild=0., relief=None, axis=None, density=1.):
    ax = unit(A(axis if axis is not None else [0, 1, 0])); x = unit(np.cross(ax, [.3, .1, .95])); z = np.cross(ax, x)

    def fn(u, s):
        a, b = TAU * s, np.pi * u
        q = r * (1 + (relief(u, s) if relief else 0))
        return A(c) + (x * (np.sin(b) * np.cos(a) * squash[0])[..., None] + z * (np.sin(b) * np.sin(a) * squash[2])[..., None] - ax * (np.cos(b) * squash[1])[..., None]) * (q if np.isscalar(q) else q[..., None])
    return Grid(name, fn, low, lambda u, s, P: (0 * u + gild, 0 * u + .4, 0 * u), density)


# ------------------------------------------------------------------ the basin

def lobes(a):
    """How far out the basin's inner edge is at angle a: eight soft lobes with a nick between."""
    t = np.abs(((a / TAU * 8) % 1) * 2 - 1)              # 0 in a lobe's middle, 1 at the nick
    return 2.34 + .20 * np.sqrt(np.clip(1.04 - t ** 2.0, 0, None))


def leaf2(X, Y, x, y, ang, L, W, bend=0., rib=1., tipw=.6, sharp=1.):
    """Height (0..1) of a leaf or petal lying on a face, root at (x, y), going along ang."""
    dx, dy = X - x, Y - y; c, s = np.cos(ang), np.sin(ang)
    u = (dx * c + dy * s) / L; v = (-dx * s + dy * c) / L - bend * (np.clip(u, 0, 1) ** 2)
    uu = np.clip(u, 0, 1); w = W / L * np.sin(np.pi * uu ** tipw) ** .8 * .5 + 1e-4
    k = np.clip(1 - (v / w) ** 2, 0, 1) * ((u > 0) & (u < 1))
    h = np.sqrt(k) * (.55 + .45 * np.sin(np.pi * uu))
    side = np.cos((v / w) * 9.4 + uu * 14 * np.sign(v)) * .06 * rib
    return np.where(k > 0, h * (1 - .32 * rib * np.exp(-(v / w / .10) ** 2)) + side * k, 0)


def stroke(X, Y, pts, rad):
    """Height of a round stalk along pts (x, y), radius rad at each end."""
    P = A(pts); from_ = P[:-1]; to = P[1:]; best = np.zeros_like(X); n = len(from_)
    for i in range(n):
        a, b = from_[i], to[i]; ab = b - a; t = np.clip(((X - a[0]) * ab[0] + (Y - a[1]) * ab[1]) / (ab @ ab), 0, 1)
        d = np.hypot(X - a[0] - t * ab[0], Y - a[1] - t * ab[1]); r = rad[0] + (rad[1] - rad[0]) * (i + t) / n
        best = np.maximum(best, np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1)) * (r / max(rad)))
    return best


def lily2(X, Y, x, y, s, ang=0., n=6, face=1.):
    """A lily looking at you: three petals over three, stamens in the middle."""
    h = np.zeros_like(X)
    for ring, (l, w, up) in enumerate([(1., .5, .62), (.92, .46, .86)]):
        for k in range(3):
            a = ang + TAU * (k / 3 + ring / 6)
            sq = 1 - .25 * abs(np.sin(a)) * (1 - face)
            h = np.maximum(h, leaf2(X, Y, x, y, a, s * l * sq, s * w, 0, .8, .8) * up)
    for k in range(6):
        a = ang + TAU * (k + .5) / 6; e = (x + np.cos(a) * s * .33, y + np.sin(a) * s * .33)
        h = np.maximum(h, stroke(X, Y, [(x, y), e], (s * .022, s * .022)) * .95); h = np.maximum(h, np.sqrt(np.clip(1 - ((X - e[0]) ** 2 + (Y - e[1]) ** 2) / (s * .055) ** 2, 0, 1)) * 1.05)
    return np.maximum(h, np.sqrt(np.clip(1 - ((X - x) ** 2 + (Y - y) ** 2) / (s * .12) ** 2, 0, 1)) * 1.1)


def curl_line(x, y, ang, L, turn, n=22, tight=1.6):
    pts = [(x, y)]
    for k in range(n):
        a = ang + turn * (k / n) ** tight; pts.append((pts[-1][0] + np.cos(a) * L / n, pts[-1][1] + np.sin(a) * L / n))
    return pts


def frieze(X, Y, kind):
    """The band round the basin, one lobe wide: X -1..1 (metres along), Y 0..0.21. Height 0..1 and gilding."""
    h = np.zeros_like(X); g = np.zeros_like(X); m = .105
    if kind == 0:
        for s in (-1, 1):
            vine = [(s * x, m + .040 * np.sin(x * 7.2 + .4) * smooth(.08, .3, x)) for x in np.linspace(.06, .93, 40)]
            h = np.maximum(h, stroke(X, Y, vine, (.012, .007)) * .5)
            for x, up, L in ((.24, 1, .13), (.36, -1, .14), (.50, 1, .13), (.62, -1, .13), (.75, 1, .11), (.85, -1, .10)):
                y = m + .040 * np.sin(x * 7.2 + .4)
                h = np.maximum(h, leaf2(X, Y, s * x, y, (0 if s > 0 else np.pi) + s * up * .72, L, .052, up * s * .22, 1.) * .74)
            for x, up in ((.31, -1), (.56, 1), (.70, 1)):
                y = m + .040 * np.sin(x * 7.2 + .4)
                sp = curl_line(s * x, y, (0 if s > 0 else np.pi) + s * up * .9, .16, s * up * 5.2)
                h = np.maximum(h, stroke(X, Y, sp, (.0065, .004)) * .42)
                bud = sp[-1]; k = np.sqrt(np.clip(1 - ((X - bud[0]) ** 2 + (Y - bud[1]) ** 2) / .011 ** 2, 0, 1)); h = np.maximum(h, k * .55); g = np.maximum(g, k > .15)
        f = lily2(X, Y, 0, m, .118, np.pi / 2); h = np.maximum(h, f)
        g = np.maximum(g, ((X ** 2 + (Y - m) ** 2) < (.046) ** 2) & (f > .5))
    else:
        for s in (-1, 1):
            for j, (y0, ph) in enumerate(((.035, 0), (.072, 1.3), (.150, 2.2))):      # water, running in lines
                w = [(s * x, y0 + .011 * np.sin(x * 15 + ph)) for x in np.linspace(.12, .96, 60)]
                h = np.maximum(h, stroke(X, Y, w, (.0052, .0045)) * .30)
            # a koi, bent in its turn
            for x0, y0, a0, L in ((.42, .118, .25, .27),):
                t = np.linspace(0, 1, 26); a = a0 + .9 * (t - .4) ** 2 * 2 - .3
                px = s * (x0 + np.concatenate([[0], np.cumsum(np.cos(a[1:]) * L / 25)]) - L / 2); py = y0 - .03 + np.concatenate([[0], np.cumsum(np.sin(a[1:]) * L / 25)])
                body = np.zeros_like(X)
                for i in range(26):
                    r = .034 * np.sin(np.pi * np.clip(t[i] * .86 + .10, 0, 1)) ** .8 + .003
                    body = np.maximum(body, np.sqrt(np.clip(1 - ((X - px[i]) ** 2 + (Y - py[i]) ** 2) / r ** 2, 0, 1)) * (r / .034) ** .5)
                sc = np.cos((X * 1.0 + Y) * 330) * np.cos((X - Y) * 330) * .035
                h = np.maximum(h, np.where(body > .1, body * .95 + sc * (body > .3), 0))
                e = (px[-1], py[-1]); d = np.arctan2(py[-1] - py[-3], px[-1] - px[-3])
                for q in (-.5, .5): h = np.maximum(h, leaf2(X, Y, e[0], e[1], d + q, .085, .05, 0, 1.4, .5) * .62)
                mid = (px[10], py[10])
                h = np.maximum(h, leaf2(X, Y, mid[0], mid[1] + .022, d + s * .9, .07, .05, 0, 1.4, .5) * .62); h = np.maximum(h, leaf2(X, Y, px[8], py[8] - .022, d - s * 1.1, .06, .04, 0, 1.4, .5) * .62)
                eye = ((X - px[2]) ** 2 + (Y - py[2] - .006) ** 2) < .0045 ** 2; g = np.maximum(g, eye)
            h = np.maximum(h, lily2(X, Y, s * .80, .075, .075, .3 * s, face=.4) * .9)
            pad = np.clip(1 - ((X - s * .66) / .085) ** 2 - ((Y - .045) / .030) ** 2, 0, 1) ** .4; h = np.maximum(h, pad * .40)
        # an open water lily in the middle, from the side
        for ring, (n, l, w, up) in enumerate(((7, .150, .062, .62), (6, .135, .060, .80), (3, .115, .058, 1.0))):
            for k in range(n):
                a = np.pi / 2 + (k - (n - 1) / 2) * (2.7 - ring * .55) / max(n - 1, 1)
                h = np.maximum(h, leaf2(X, Y, 0, .035, a, l, w, 0, .7, .85) * up)
        c = np.sqrt(np.clip(1 - (X / .034) ** 2 - ((Y - .055) / .030) ** 2, 0, 1)); h = np.maximum(h, c * 1.05); g = np.maximum(g, c > .1)
    return h, g


def basin_profile():
    """(out from the inner edge, height) all the way over the wall, as short straight steps."""
    p = [(.40, -.12), (.40, .050)]
    arc = lambda c, r, a0, a1, n: [(c[0] + r * np.cos(np.radians(a)), c[1] + r * np.sin(np.radians(a))) for a in np.linspace(a0, a1, n)]
    p += arc((.388, .050), .012, 10, 90, 4) + [(.345, .063)]
    p += arc((.340, .097), .034, -80, 80, 9) + [(.325, .134), (.325, .146)]
    p += [(.325 - .105 * np.sin(t) ** 1.2, .146 + .062 * (1 - np.cos(t))) for t in np.linspace(.15, np.pi / 2, 8)] + [(.212, .216)]
    p += [(.206, .222), (.200, .32), (.206, .424)]
    p += [(.216, .430)] + arc((.212, .447), .017, -80, 80, 7) + [(.214, .466)]
    p += [(.214 + .150 * smooth(0, 1, t), .466 + .062 * t) for t in np.linspace(.08, 1, 8)]
    p += arc((.366, .557), .030, -80, 95, 8) + [(.340, .586)]
    p += [(.330, .583), (.322, .586), (.20, .597), (.075, .588), (.066, .585), (.056, .588)]
    p += arc((.030, .560), .029, 80, 175, 7) + [(.004, .50), (.010, .30), (.004, .12)]
    p += arc((-.05, .110), .052, 0, -90, 5) + [(-.16, .056)]
    return A(p)


def basin():
    pr = basin_profile(); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]); total = d[-1]; k = d / total
    band = (pr[:, 1] > .2165) & (pr[:, 1] < .4245) & (pr[:, 0] > .19) & (pr[:, 0] < .22) ; f0, f1 = k[band].min(), k[band].max()
    bead = d[np.argmin(np.hypot(pr[:, 0] - .229, pr[:, 1] - .447))] / total
    top0, top1 = k[np.argmin(np.hypot(pr[:, 0] - .322, pr[:, 1] - .586))], k[np.argmin(np.hypot(pr[:, 0] - .075, pr[:, 1] - .588))]

    def face(u, s):
        a = s * TAU / 4; out = np.interp(u, k, pr[:, 0]); y = np.interp(u, k, pr[:, 1])
        return a, out, y

    def rel(u, s):
        """Relief in metres and gilding."""
        a = s * TAU / 4; lobe = (s * 2) % 1; kind = np.floor(s * 2 - 1e-9).astype(int) % 2
        X = (lobe * 2 - 1) * 1.0; Y = (u - f0) / (f1 - f0) * .208
        h = np.zeros_like(u); g = np.zeros_like(u)
        on = (u > f0 - .002) & (u < f1 + .002)
        for q in (0, 1):
            m = on & (kind == q)
            if m.any(): hh, gg = frieze(X[m], Y[m], q); h[m] = hh * .024; g[m] = gg
        # the upright bud where two lobes meet
        e = (1 - np.abs(lobe * 2 - 1)) * 1.0; w = .034
        bud = np.sqrt(np.clip(1 - (e / w) ** 2, 0, 1)) * on * smooth(f0, f0 + .02, u) * (1 - smooth(f1 - .012, f1, u))
        h = np.maximum(h, bud * .020 * (1 - .25 * np.cos(e * 380)))
        # a string of pearls under the lip
        n = 38; b = np.sqrt(np.clip(1 - ((((s * 2 * n) % 1) - .5) * 2) ** 2, 0, 1)); near = np.exp(-((u - bead) / (.020 / total)) ** 4)
        h = h + near * (b - .75) * .012
        # the top: two cut lines, a garland of leaves between them
        T = (u - top0) / (top1 - top0); ok = (T > 0) & (T < 1)
        if ok.any():
            q = (s * 2 * 13) % 1; w2 = (T[ok] - .5) * .247; x2 = (q[ok] - .5) * .165
            l = np.zeros(ok.sum())
            for sg in (-1, 1): l = np.maximum(l, leaf2(x2, w2, -.080, 0., sg * .52, .150, .055, sg * -.12, 1.))
            l = np.maximum(l, stroke(x2, w2, [(-.09, 0), (.09, 0)], (.007, .007)) * .8)
            by = np.sqrt(np.clip(1 - ((x2 - .055) ** 2 + (np.abs(w2) - .078) ** 2) / .010 ** 2, 0, 1)); l = np.maximum(l, by)
            line = np.exp(-((np.abs(w2) - .110) / .0042) ** 2)
            t = h[ok]; t += l * .0125 - line * .0045; h[ok] = t; gg = g[ok]; gg = np.maximum(gg, np.maximum(line > .35, by > .2)); g[ok] = gg
        return h, g

    def fn(u, s):
        a, out, y = face(u, s)
        h, _ = rel(u, s)
        e = 1e-3; po = np.interp(np.clip(u + e, 0, 1), k, pr[:, 0]) - np.interp(np.clip(u - e, 0, 1), k, pr[:, 0]); py = np.interp(np.clip(u + e, 0, 1), k, pr[:, 1]) - np.interp(np.clip(u - e, 0, 1), k, pr[:, 1])
        l = np.hypot(po, py) + 1e-9; no, ny = py / l, -po / l
        r = lobes(a) + out + no * h; y = y + ny * h
        P = np.stack([r * np.cos(a), y, r * np.sin(a)], -1)
        return P * (1 + (noise(P, 7., 2) * .0009 * np.sin(np.pi * np.clip(s, 0, 1)) ** .5)[..., None])     # (nothing at the ends: four of these meet there)
    rows = np.unique(np.concatenate([k[(np.arange(len(k)) % 2 == 0) | np.isin(np.arange(len(k)), [0, 1, len(k) - 1])], np.linspace(f0, f1, 5)]))
    t = np.linspace(0, 1, 17); cols = np.concatenate([(t * .5 + .5 * np.sin(np.pi * (t - .5)) * .25 + .25) * .5]); cols = np.linspace(0, .5, 19)
    cols = np.concatenate([cols, cols[1:] + .5])
    return Grid('basin', fn, (rows, cols), lambda u, s, P: (rel(u, s)[1].astype(float), 0 * u, (P[..., 1] < POOL + .03) * (u > .6) * 1.), 1.18, periodic=False, flip=False, dirt=1.1)


# ------------------------------------------------------------------ the flowers and their stalks

def twisted(name, n, r0, y0, y1, thick, turns, waist, low=(22, 8), phase=0., **kw):
    out = []
    for k in range(n):
        a = phase + TAU * k / n; t = np.linspace(0, 1, 9)
        rad = r0 * (1 - (1 - waist) * np.sin(np.pi * np.clip(t * .94 + .03, 0, 1)) ** 1.2)
        ang = a + turns * TAU * t + .12 * np.sin(t * 7 + k)
        pts = np.stack([rad * np.cos(ang), y0 + (y1 - y0) * t, rad * np.sin(ang)], 1)
        out.append(tube(f'{name}{k}', pts, [thick * (1.18 - .25 * np.sin(np.pi * x)) * R.uniform(.93, 1.07) for x in t], low, flutes=7, depth=.10, density=.8, nodes=((R.uniform(.25, .7), .018, .16),), **kw))
    return out


def stamens(n, r, y, h, lean, seed):
    q = np.random.default_rng(seed); out = []
    for k in range(n):
        a = TAU * (k + q.uniform(-.2, .2)) / n; o = A([np.cos(a), 0, np.sin(a)]); hh = h * q.uniform(.85, 1.12); l = lean * q.uniform(.8, 1.2)
        top = o * (r + l) + [0, y + hh, 0]
        out.append(tube(f'st{k}', [o * r + [0, y - .05, 0], o * (r + l * .3) + [0, y + hh * .55, 0], top], [.0075, .006, .005], (5, 6), density=.4, gild=lambda u, s: 0 * u + 1))
        d = unit(np.cross(o, [0, 1, 0]) * q.choice([-1, 1]) + [0, .25, 0] + o * .3)
        out.append(ball(f'an{k}', top + [0, .004, 0], .011, (5, 6), (1, 2.3, 1), 1., axis=d, density=.5))
    return out


def bud(name, at, axis, L, r, n=5, low=(10, 8), seed=0, gild=0.):
    """A closed lily bud: n lapped petals shown as ribs and seams."""
    def rel(u, s):
        q = (s * n + u * .35) % 1
        return -.13 * np.exp(-(np.minimum(q, 1 - q) / .06) ** 2) * smooth(.05, .3, u) + .05 * np.cos(q * TAU * 2) * smooth(.1, .4, u)
    ax = unit(A(axis)); x = unit(np.cross(ax, [.3, .1, .95])); z = np.cross(ax, x)

    def fn(u, s):
        a = TAU * s; w = r * (np.sin(np.pi * np.clip(u, 0, 1) ** .72) ** .75) * (1 - .25 * u) * (1 + rel(u, s))
        return A(at) + ax * (u * L)[..., None] + (x * np.cos(a)[..., None] + z * np.sin(a)[..., None]) * w[..., None]
    return Grid(name, fn, low, lambda u, s, P: (gild * smooth(.80, .84, u), 0 * u + .35, 0 * u + .6), .8)


def flowers():
    out = []
    # the lower stalks: five, wound round each other out of the pool
    out += twisted('stem', 5, .21, .02, 1.24, .092, .46, .56, low=(22, 9), wet=.9, dirt=.45)
    out += [tube('heart', [(0, 0, 0), (0, .6, 0), (.0, 1.3, 0)], [.13, .08, .13], (6, 8), density=.25)]
    for k in range(11):       # broad leaves at the waterline, big and small by turns
        big = k % 2 == 0; az = TAU * k / 11 + R.uniform(-.07, .07)
        out.append(petal(f'foot{k}', az, .16, .10 if big else .16, .82 if big else .60, .40 if big else .28, (74 + R.uniform(-4, 4), 30 if big else 48), 95 if big else 70,
                         (.5, -.05), .026, .016, 9, .52, .66, .5, R.uniform(-.10, .10), 2.2, (13, 12), .8, 1.25, seed=k, wet=.8))
    for k in range(5):        # and leaves climbing the stalks
        az = TAU * k / 5 + .5 + .9 * k; y = .50 + .105 * k
        out.append(petal(f'climb{k}', az, .135, y, .34, .15, (68, 28), 90, (.5, .1), .016, .010, 7, .5, .7, .5, R.uniform(-.2, .2), 2, (11, 10), .8, 1.1, seed=20 + k, wet=.7))
    # the great flower: nine petals that spill the water, nine that stand
    for k in range(9):
        az = TAU * k / 9 + R.uniform(-.02, .02)
        out.append(petal(f'a{k}', az, .13, 1.14, 1.18, .62, (30 + R.uniform(-2, 2), 24), 88 + R.uniform(-9, 9), (.42, -.10), .030, .020, 13, .60, .70, .52, R.uniform(-.04, .04), 2.5, (17, 14), 1., gild=.0, seed=40 + k))
    for k in range(9):
        az = TAU * (k + .5) / 9 + R.uniform(-.03, .03)
        out.append(petal(f'b{k}', az, .12, 1.18, .92, .48, (30, 56 + R.uniform(-4, 4)), 62 + R.uniform(-12, 12), (.50, .06), .026, .015, 11, .60, .74, .66, R.uniform(-.05, .05), 2.5, (15, 14), 1., gild=1., seed=60 + k, wet=.5))
    out += stamens(17, .27, BOWL1 - .02, .24, .11, 3)
    # the upper stalks, with tendrils that end in buds
    out += twisted('up', 3, .074, 1.24, 2.26, .045, .75, .62, low=(20, 8), wet=.8, dirt=.5)
    for k in range(3):
        a = TAU * k / 3 + .4; o = lambda q, r, y: (np.cos(a + q) * r, y, np.sin(a + q) * r)
        y = 1.70 + .13 * k
        P = [o(0, .05, y - .10), o(.25, .14, y + .04), o(.55, .25, y + .10), o(.85, .30, y + .02), o(1.05, .27, y - .07)]
        out.append(tube(f'ten{k}', P, [.021, .018, .015, .012, .010], (13, 7), flutes=4, density=.7))
        out.append(bud(f'tbud{k}', P[-1], A(P[-1]) - A(P[-2]) + [0, -.02, 0], .135, .036, 5, (9, 9), gild=1.))
        out.append(petal(f'tl{k}', a + .25, .12, y + .02, .21, .085, (60, 10), 80, (.5, .1), .011, .006, 7, .5, .7, .5, .2, 2, (9, 9), .7, 1., seed=80 + k))
        out.append(petal(f'tl2{k}', a + 2.1, .055, y + .22, .24, .095, (70, 20), 95, (.5, .1), .011, .006, 7, .5, .7, .5, -.15, 2, (9, 9), .7, 1., seed=90 + k))
    # the upper flower
    for k in range(7):
        az = TAU * k / 7 + .2 + R.uniform(-.03, .03)
        out.append(petal(f'c{k}', az, .07, 2.22, .68, .36, (34, 24), 96 + R.uniform(-10, 10), (.45, -.08), .020, .013, 11, .60, .70, .52, R.uniform(-.05, .05), 2.5, (15, 12), 1., seed=100 + k))
    for k in range(7):
        az = TAU * (k + .5) / 7 + .2 + R.uniform(-.03, .03)
        out.append(petal(f'd{k}', az, .06, 2.24, .54, .28, (34, 64), 58 + R.uniform(-10, 10), (.52, .08), .018, .010, 9, .60, .74, .66, R.uniform(-.05, .05), 2.5, (13, 12), 1., gild=1., seed=120 + k, wet=.6))
    out += stamens(11, .135, BOWL2 - .02, .15, .07, 5)
    # the bud on top the water springs from
    out += [tube('neck', [(0, 2.20, 0), (.012, 2.50, .008), (0, 2.76, 0)], [.050, .034, .040], (9, 9), flutes=6, density=.7, wet=1.)]
    for k in range(6):
        az = TAU * k / 6; inn = k % 2
        out.append(petal(f'e{k}', az, .012, 2.71, .43 if inn else .40, .185, (24 if inn else 8, 128 if inn else 122), 118 if inn else 150, (.62, .30), .013, .006, 9, .46, .62, .60, R.uniform(-.03, .03), 2, (15, 12), 1.05, 1., gild=1., seed=140 + k))
    return out


# ------------------------------------------------------------------ cranes

def crane(i, az, r, turn=0., lift=1., neck=0.):
    """A crane on its rock, wings half lifted, spouting from its bill. Built looking along +x, then turned to az."""
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sculpt'))
    import sculpt as S
    q = np.random.default_rng(200 + i)
    an = S.Animal('crane')                                  # x side, y up, f forward
    F = .47                                                 # where the hips are above the ground
    an.add('b', S.Loft([(0, F + .02, -.30, .018, .016, .016), (0, F + .05, -.20, .055, .045, .05), (0, F + .09, -.06, .095, .085, .09), (0, F + .145, .08, .088, .088, .095), (0, F + .205, .17, .058, .062, .066), (0, F + .25, .215, .036, .038, .042)]), .04, mirror=False)
    n0 = F + .235
    path = [(0, n0, .20, .040, .040, .042), (0, n0 + .085, .262, .029, .030, .031), (0, n0 + .185, .258 - neck * .03, .0235, .024, .024), (0, n0 + .285, .218 - neck * .04, .0215, .0215, .022), (0, n0 + .375, .212, .0215, .022, .022), (0, n0 + .425, .243, .026, .027, .025), (0, n0 + .447, .285, .024, .024, .022), (0, n0 + .456, .318, .012, .012, .011)]
    an.add('b', S.Loft(path), .03, mirror=False)
    head = A(path[-1][:3])
    an.add('b', S.Loft([(0, head[1] + .001, head[2] - .02, .011, .012, .004), (0, head[1] + .030, head[2] + .070, .0065, .0065, .003), (0, head[1] + .062, head[2] + .165, .0030, .0032, .002)]), .006, mirror=False)      # the bill, open
    an.add('b', S.Loft([(0, head[1] - .006, head[2] - .02, .010, .004, .010), (0, head[1] + .010, head[2] + .070, .0055, .003, .0055), (0, head[1] + .030, head[2] + .150, .0028, .002, .0028)]), .006, mirror=False)
    an.add('b', S.Ball((.0205, n0 + .449, .292), (.0055, .0065, .0065)), .003)
    # legs, one a step ahead, and the rock with reeds that holds them up
    for sx, f0, f1 in ((1, .01, .055), (-1, -.03, -.075)):
        an.add('b', S.Loft([(sx * .045, F + .06, f0 - .01, .040, .034, .034), (sx * .046, F - .04, f0 + .012, .023, .021, .021), (sx * .044, F * .53, f0 - .022 + (f1 - f0) * .2, .0135, .0135, .0135), (sx * .042, F * .5, f0 - .024 + (f1 - f0) * .25, .0165, .0165, .0165), (sx * .040, .16, f1, .0115, .0115, .0115), (sx * .040, .115, f1 + .004, .015, .015, .015)]), .018, mirror=False)
        for t in (-.45, 0, .45, np.pi):
            L = .085 if t != np.pi else .04
            an.add('b', S.Loft([(sx * .040, .122, f1 + .002, .010, .010, .010), (sx * .040 + np.sin(t) * L, .106, f1 + np.cos(t) * L, .0062, .006, .008)]), .010, mirror=False)
    an.add('b', S.Ball((0, -.03, 0.), (.17, .145, .20)), .03, mirror=False)
    an.add('b', S.Ball((-.09, -.05, .13), (.10, .115, .11)), .03, mirror=False); an.add('b', S.Ball((.10, -.05, -.12), (.11, .125, .12)), .03, mirror=False)
    h = .0042; lo, hi = (-.24, -.17, -.36), (.24, n0 + .56, .52)
    ax, D = an.field(h, lo, hi)
    X, Y, Z = np.meshgrid(*ax, indexing='ij', sparse=True)
    pts = lambda f: noise(np.stack(np.broadcast_arrays(X, Y, Z), -1), f, 2)
    near = np.abs(D) < .03; rock = 1 - smooth(.10, .16, np.broadcast_to(Y, D.shape)); idx = np.nonzero(near)
    P = np.stack([ax[0][idx[0]], ax[1][idx[1]], ax[2][idx[2]]], 1); rk = rock[idx]
    d = rk * (noise(P, 11., 3) * .020 + np.abs(noise(P + 5, 24., 2)) * .008)
    # small feathers down the breast and back: rows of scallops
    body = (1 - rk) * smooth(F - .02, F + .03, P[:, 1]) * (1 - smooth(n0 + .02, n0 + .12, P[:, 1]))
    row = (P[:, 2] * .8 - P[:, 1] * .55) * 34; ang = np.arctan2(P[:, 0], P[:, 1] - F - .1) * 5.5 + np.floor(row) * .5
    d += body * (-.0042 * (row % 1) + .003 * np.cos((ang % 1 - .5) * np.pi)) * 1.0
    d += (1 - rk) * smooth(n0 + .08, n0 + .16, P[:, 1]) * (1 - smooth(n0 + .38, n0 + .42, P[:, 1])) * .0010 * np.cos(np.arctan2(P[:, 0], P[:, 2] - .22) * 9 + P[:, 1] * 40)
    D[idx] -= d
    from scipy import ndimage as nd
    G = nd.gaussian_filter(D, .7); V, I = S.nets(G)
    adj = S.adjacency(I, len(V))
    for _ in range(2): V = V * .5 + adj(V) * .5
    V = V * h + A([ax[0][0], ax[1][0], ax[2][0]])
    # keep only what shows (nothing below the rock's foot)
    V = np.stack([V[:, 2], V[:, 1], V[:, 0]], 1)            # f -> x, side -> z (a mirror: turn the faces)
    I = I[:, ::-1]
    parts = []; ca, sa = np.cos(az + turn), np.sin(az + turn); base = A([np.cos(az) * r, .385, np.sin(az) * r])
    put = lambda p: np.stack([p[..., 0] * ca - p[..., 2] * sa, p[..., 1], p[..., 0] * sa + p[..., 2] * ca], -1) + base
    W = put(V)
    hd = put(A([[head[2] + .16, head[1] + .046, 0.]]))[0]
    gold = lambda P, N: (smooth(.135, .115, np.linalg.norm(P - hd, axis=-1)) * (np.linalg.norm(P - hd, axis=-1) < .133), 0 * P[..., 0] + .2, np.clip(1 - (P[..., 1] - POOL - .02) / .10, 0, 1))
    sol = Solid(f'crane{i}', W, I, 5200, gold, 1.05)
    lap = adj(W) - W; sol.cav = np.clip(np.einsum('ij,ij->i', lap, np.asarray(sol.fine.vertex_normals)) / .0009, -.5, 1.4)
    parts.append(sol)

    def feather(name, root, along, face, L, w, bend, low=(7, 8), vane=1., dens=.8, cup=.25):
        """A long feather from root along `along`, its flat side to `face`."""
        a = unit(A(along)); f = unit(A(face) - a * (A(face) @ a)); sd = np.cross(a, f); root = A(root)

        def fn(u, s):
            phi = TAU * s; v = -np.cos(phi); up = np.sin(phi)
            sh = np.clip(smooth(-.10, .16, u) * (1 - np.clip((u - .72) / .28, 0, 1) ** 2.6), 0, 1) ** .7
            ww = w * .5 * sh * (.8 + .2 * u)
            t = .0052 * (1 - .4 * u) * sh ** .5
            barb = .0011 * np.sin((u * L * 170 + np.abs(v) * 3.2)) * (np.abs(v) > .10) * (1 - np.abs(v) ** 6)
            shaft = .0030 * np.exp(-(v / .10) ** 2) * (1 - u * .7)
            off = np.sign(up) * np.abs(up) ** .8 * (t + (barb + shaft) * vane)
            c = -bend * L * u * u + cup * ww * v * v + off
            p = root + a * (u * L)[..., None] + sd * (v * ww)[..., None] + f * c[..., None]
            return put(p)
        return Grid(name, fn, low, lambda u, s, P: (0 * u, .3 + .7 * smooth(.1, .9, u), 0 * u), dens)

    for sg in (-1, 1):                                      # the wings (z is the side)
        sh = A([.075, F + .175, sg * .070]); up = np.radians(48 + 10 * lift + q.uniform(-4, 4)); spread = np.radians(38)
        el = sh + A([-.105, np.sin(up) * .20, sg * np.cos(up) * .20]); wr = el + A([.115, np.sin(up) * .215, sg * np.cos(up) * .215])
        out_ = unit(A([0, np.sin(up), sg * np.cos(up)])); flat = unit(np.cross(A([1, 0, 0]), out_)) * -sg            # the wing's upper side
        if flat[1] < 0: flat = -flat
        parts.append(tube(f'w{i}{sg}', [put(sh - out_ * .05), put(sh * .5 + el * .5 + [0, .008, 0]), put(el), put(el * .5 + wr * .5), put(wr), put(wr + out_ * .06 + [-.03, 0, 0])], [.034, .032, .024, .022, .019, .007], (13, 8), density=.8,
                          bumps=lambda u, s: .07 * np.cos(((s * 9 + np.floor(u * 16) * .5) % 1 - .5) * np.pi) - .10 * ((u * 16) % 1)))
        n1 = 9
        for k in range(n1):                                 # the long hand feathers, a fan
            t = k / (n1 - 1); a = spread * (1 - t) * 1.0 + np.radians(24)
            d = -A([1, 0, 0]) * np.cos(a * (1 - t * .25) - .3 * (1 - t)) * (.35 + .65 * t) + out_ * (1.15 * (1 - t) ** .8 + .12)
            ro = wr + (el - wr) * t * .55 + out_ * .035 * (1 - t) - flat * .002 * k
            parts.append(feather(f'p{i}{sg}{k}', ro, d, flat, .40 - .09 * t ** 1.4, .060, .10 + .08 * (1 - t), (8, 8), cup=.2))
        for k in range(8):                                  # the arm feathers
            t = k / 7; ro = wr + (el - wr) * (.55 + .45 * t) if t < .5 else el + (sh - el) * (t - .5) * 1.7
            d = -A([1, 0, 0]) + out_ * (.10 - .18 * t); parts.append(feather(f's{i}{sg}{k}', ro - flat * (.004 + .001 * k), d, flat, .285 - .03 * t, .062, .12, (7, 8), cup=.2))
        for row, (n2, L, w, h0) in enumerate(((10, .150, .050, .010), (9, .085, .042, .019))):      # short ones laid over them
            for k in range(n2):
                t = (k + .3) / n2; ro = wr + (el - wr) * t / .5 if t < .5 else el + (sh - el) * (t - .5) / .5 * .9
                d = -A([1, 0, 0]) * (.55 + .45 * min(1, t * 2)) + out_ * (.75 * max(0, 1 - t * 2.2) - .05)
                parts.append(feather(f'k{i}{sg}{row}{k}', ro + flat * h0 + A([.012, 0, 0]), d, flat, L, w, .22, (5, 6), dens=.7, cup=.25))
    for k in range(9):                                      # the plumes that hang over the tail
        t = (k - 4) / 4; d = A([-1, -.30 - .32 * (1 - abs(t)), t * .42])
        parts.append(feather(f't{i}{k}', A([-.10 - .05 * (1 - abs(t)), F + .150 - .02 * abs(t), t * .048]), d, A([-.35, 1, t * .8]), .30 - .05 * abs(t), .058, .42, (9, 8), cup=.35))
    for k in range(7):                                      # reeds between the legs
        a = q.random() * TAU; b = A([np.cos(a) * .10, .05, np.sin(a) * .09]); l = q.uniform(.26, .42)
        g = b + A([q.uniform(-.07, .07), l, q.uniform(-.05, .05)])
        parts.append(tube(f'r{i}{k}', [put(b), put(b * .5 + g * .5 + A([.012, .02, .01])), put(g)], [.012, .009, .002], (6, 5), flutes=2, depth=.2, density=.5, wet=.4))
    bill = put(A([[head[2] + .168, head[1] + .050, 0.]]))[0]; way = put(A([[head[2] + 1.16, head[1] + .43, 0.]]))[0] - put(A([[head[2] + .16, head[1] + .0, 0.]]))[0]
    return parts, bill, unit(way)


def frog(a):
    """A frog on the rim, looking at whoever comes."""
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sculpt'))
    import sculpt as S
    an = S.Animal('frog')
    an.add('b', S.Loft([(0, .020, -.058, .012, .010, .012), (0, .032, -.035, .034, .022, .026), (0, .046, .0, .038, .026, .036), (0, .062, .030, .031, .021, .026), (0, .064, .055, .021, .012, .014), (0, .062, .066, .010, .007, .007)]), .012, mirror=False)
    an.add('b', S.Ball((.019, .080, .034), (.0105, .0110, .0115)), .006)
    an.add('b', S.Ball((.0245, .083, .037), (.0065, .0068, .0070)), .001)
    an.add('b', S.Loft([(.028, .030, -.035, .012, .012, .013), (.045, .034, -.006, .014, .013, .014), (.053, .028, .016, .010, .010, .010)]), .008)      # thigh
    an.add('b', S.Loft([(.053, .027, .016, .009, .009, .009), (.052, .014, -.014, .008, .007, .007), (.050, .006, -.026, .006, .005, .005)]), .004)
    an.add('b', S.Loft([(.050, .006, -.026, .006, .005, .005), (.057, .004, .002, .008, .004, .004), (.062, .003, .026, .009, .003, .003)]), .004)
    for t in (-.5, 0., .5): an.add('b', S.Loft([(.060, .004, .018, .003, .003, .003), (.062 + .024 * np.sin(t), .003, .022 + .024 * np.cos(t), .0032, .003, .003)]), .004)
    an.add('b', S.Loft([(.025, .045, .026, .010, .010, .010), (.034, .026, .034, .0072, .007, .007), (.031, .006, .042, .0062, .006, .006)]), .008)
    for t in (-.7, 0., .7): an.add('b', S.Loft([(.031, .005, .042, .003, .003, .003), (.031 + .017 * np.sin(t), .003, .044 + .017 * np.cos(t), .003, .003, .003)]), .003)
    h = .0017; ax, D = an.field(h, (-.10, -.008, -.085), (.10, .11, .095))
    X, Y, Z = np.meshgrid(*ax, indexing='ij'); P = np.stack([X, Y, Z], -1); m = np.abs(D) < .01
    D[m] -= np.maximum(noise(P[m], 95., 1) - .25, 0) * .0035 * smooth(.03, .06, P[m][:, 1])      # warts
    from scipy import ndimage as nd
    V, I = S.nets(nd.gaussian_filter(D, .6)); V = V * h + A([ax[0][0], ax[1][0], ax[2][0]]); V = np.stack([V[:, 2], V[:, 1], V[:, 0]], 1); I = I[:, ::-1]
    r = lobes(a) + .20; ca, sa = np.cos(a + .35), np.sin(a + .35)
    W = np.stack([V[:, 0] * ca - V[:, 2] * sa + np.cos(a) * r, V[:, 1] + .594, V[:, 0] * sa + V[:, 2] * ca + np.sin(a) * r], 1)
    return Solid('frog', W, I, 1500, lambda P, N: (0 * P[..., 0], 0 * P[..., 0], 0 * P[..., 0] + .3), 1.6)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp/garden_bake'; quick = 'quick' in sys.argv
    os.makedirs(out, exist_ok=True); t0 = time.time()
    fl = flowers(); print('flowers', len(fl), round(time.time() - t0, 1))
    marks = {'jet': [0, 3.08, 0], 'pool': POOL, 'rim': RIM, 'bowl1': BOWL1, 'bowl2': BOWL2}; birds = []
    for ring, key in (('a', 'lip1'), ('c', 'lip2')):        # where the water runs over the petals
        marks[key] = [np.round(p.spine(np.linspace(.42, .985, 12)), 4).tolist() for p in fl if p.name[0] == ring and p.name[1:].isdigit()]
    marks['edge'] = [round(float(lobes(a)), 4) for a in np.linspace(0, TAU / 8, 13)]
    if 'nobirds' not in sys.argv:
        for i, (az, tn, lift, nk) in enumerate(((TAU / 9 * .5, .10, 1., 0.), (TAU / 9 * 3.5, -.12, .5, 1.), (TAU / 9 * 6.5, .05, .15, .5))):
            p, bill, way = crane(i, az, 1.40, tn, lift, nk); birds += p; marks[f'bill{i}'] = bill.tolist(); marks[f'way{i}'] = way.tolist()
            print('crane', i, len(p), round(time.time() - t0, 1))
    birds.append(frog(1.05))
    if 'marks' in sys.argv: import json as js; js.dump(marks, open(out + '/marks.json', 'w')); return
    b = basin()
    s = np.linspace(0, TAU, 65); floor = np.concatenate([[[0, .05, 0]], np.stack([np.cos(s) * 5, 0 * s + .05, np.sin(s) * 5], 1)]); ff = np.stack([0 * s[:-1].astype(int), np.arange(2, 66), np.arange(1, 65)], 1)
    import json as js
    V, N, _, F, _ = b.mesh(True); turns = [(np.stack([V[:, 0] * np.cos(k * np.pi / 2) - V[:, 2] * np.sin(k * np.pi / 2), V[:, 1], V[:, 0] * np.sin(k * np.pi / 2) + V[:, 2] * np.cos(k * np.pi / 2)], 1), F) for k in range(4)]
    ground = [(floor, ff)]
    m = bake({'fountain': fl + birds, 'basin': [b]}, 4096 if not quick else 1024, 3072 if not quick else 1280, out + '/fountain', 460 if not quick else 200, 3,
             {'fountain': ground, 'basin': ground + turns[1:]}, 32 if not quick else 12, 2)
    write(out + '/fountain.bin', m); js.dump(marks, open(out + '/marks.json', 'w'))
    print(marks, 'done', round(time.time() - t0, 1))


if __name__ == "__main__":
    main()
