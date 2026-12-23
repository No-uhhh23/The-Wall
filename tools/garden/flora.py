"""The flowers of Lily's garden, petal by petal, in three grades of detail.

    python3 tools/garden/flora.py [out dir] [kind ...]
    godot --headless --path . --script res://tools/garden/bake_flora.gd -- <out dir>

Each kind has VARIANTS bodies and three grades (0: within a few steps, 1: across the bed, 2: beyond).
A point carries: colour (sRGB; alpha 1 = petal, takes the plant's own colour), uv (along, across the
leaf or petal), uv2 (what it is, see K; how much the wind takes it).
Foot at the origin, +Y up, metres. "ramble" and "wisteria" hang or climb, see their own notes.
"""
import json, os, sys, time
import numpy as np
from carve import noise, smooth, unit, A, TAU

VARIANTS = 3
K = dict(leaf=0., petal=1., stem=2., heart=3., spot=4., bell=5.)      # as flora.gdshader reads them
UP = A([0, 1, 0])
GREEN = {'fresh': (.36, .52, .20), 'deep': (.20, .37, .17), 'grey': (.46, .55, .42), 'blue': (.27, .43, .31), 'lime': (.52, .63, .24), 'olive': (.36, .43, .19)}


def C(name, k=1.): return A(GREEN[name]) * k
def rotv(v, ax, a): ax = unit(A(ax)); return v * np.cos(a) + np.cross(ax, v) * np.sin(a) + ax * (v @ ax) * (1 - np.cos(a))
def around(a, rise=0.): return unit(A([np.cos(a), rise, np.sin(a)]))
def frame(d, up=UP):
    d = unit(A(d)); s = np.cross(d, up)
    if np.linalg.norm(s) < .05: s = np.cross(d, A([1., 0, 0]))
    s = unit(s); return d, s, np.cross(s, d)          # along, across, face


class Body:
    """One plant being grown in grade q."""
    def __init__(b, q, seed):
        b.q = q; b.r = np.random.default_rng(seed); b.P, b.N, b.C, b.U, b.V, b.F, b.n = [], [], [], [], [], [], 0
    def u(b, lo, hi): return b.r.uniform(lo, hi)
    def some(b, n, keep=(1, .55, .28)): return max(1, int(round(n * keep[b.q])))
    @property
    def big(b): return (1., 1.22, 1.6)[b.q]            # fewer of them, so each a little larger

    def put(b, P, N, col, alpha, uv, kind, sway, F):
        n = len(P); b.P.append(P); b.N.append(N); b.C.append(np.concatenate([np.broadcast_to(col, (n, 3)), np.full((n, 1), alpha)], 1)); b.U.append(uv)
        b.V.append(np.stack([np.full(n, kind), np.broadcast_to(sway, n)], 1)); b.F.append(F + b.n); b.n += n

    def sheet(b, P, col, alpha, kind, sway):
        """A skin over the points P (rows, columns, 3); colour per row and column or one for all."""
        nu, nv = P.shape[:2]
        a = np.gradient(P, axis=0); c = np.gradient(P, axis=1); n = np.cross(a, c); l = np.linalg.norm(n, axis=-1, keepdims=True); n = n / (l + 1e-12)
        good = l[..., 0] > 1e-10
        if not good.all(): n = np.where(good[..., None], n, unit(n[good].sum(0)))
        U, V = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing='ij')
        i = np.arange((nu - 1) * nv).reshape(nu - 1, nv)[:, :-1].ravel(); F = np.concatenate([np.stack([i, i + nv, i + 1], 1), np.stack([i + 1, i + nv, i + nv + 1], 1)])
        Q = P.reshape(-1, 3); ar = np.linalg.norm(np.cross(Q[F[:, 1]] - Q[F[:, 0]], Q[F[:, 2]] - Q[F[:, 0]]), axis=1); F = F[ar > 1e-10]
        col = np.broadcast_to(col, P.shape).reshape(-1, 3); sw = np.broadcast_to(sway, (nu, nv)).reshape(-1) if np.ndim(sway) else sway
        b.put(Q, n.reshape(-1, 3), col, alpha, np.stack([U, V], -1).reshape(-1, 2), K[kind], sw, F)

    def blade(b, at, d, up, L, W, curl=0., cup=0., wide=.45, tip=1., base=0., rows=5, cols=3, kind='leaf', col=(1, 1, 1), sway=.5, ruffle=0., waves=3, col_tip=None, back=0.):
        """A leaf or petal from `at` along d, facing up. curl: how far its end bends down (radians), cup: how
        far its sides rise (times half its width), wide: where along it it is widest, tip: 0 blunt .. 2 pointed."""
        d, s, f = frame(d, up); t = np.linspace(0, 1, rows); v = np.linspace(-1, 1, cols)
        ang = back - curl * t ** 1.3; step = np.concatenate([[0], (t[1:] - t[:-1])]) * L
        am = np.concatenate([[ang[0]], (ang[1:] + ang[:-1]) / 2]); x = np.cumsum(step * np.cos(am)); y = np.cumsum(step * np.sin(am))
        q = np.log(.5) / np.log(np.clip(wide, .05, .95)); w = np.sin(np.pi * np.clip(t, 0, 1) ** q) ** (.55 + .45 * tip)
        w = np.maximum(w, base * (1 - t) ** .5); w[-1] = 0 if tip > .3 else max(w[-1], .55 if rows > 2 else .4)
        w = w * W * .5; ph = b.u(0, TAU)
        mid = at + d * x[:, None] + f * y[:, None]; nrm = f * np.cos(ang)[:, None] - d * np.sin(ang)[:, None]
        lift = cup * w[:, None] * v[None] ** 2 + ruffle * L * np.sin(t[:, None] * waves * TAU + ph + v[None] * 1.5) * np.abs(v[None]) ** 1.5 * (t[:, None] > .05)
        P = mid[:, None] + s * (w[:, None] * v[None])[..., None] + nrm[:, None] * lift[..., None]
        c0 = A(col); cc = c0 if col_tip is None else c0 + (A(col_tip) - c0) * smooth(0, 1, t)[:, None, None]
        b.sheet(P, cc, 1. if kind != 'leaf' and kind != 'stem' else 0., kind, sway)

    def leaf(b, at, d, L, W, col, curl=.5, up=UP, cup=.35, wide=.42, sway=.5, tip=1.2, back=0., ruffle=0., fine=False):
        r, c = ((7, 5) if fine else (5, 3), (4, 3) if fine else (3, 3), (3, 2))[b.q]
        col = A(col) * b.u(.86, 1.12); b.blade(A(at), d, up, L, W, curl, cup, wide, tip, .12, r, c, 'leaf', col * .80, sway, ruffle, 3, col * 1.10, back)

    def stem(b, pts, r0, r1, col, sway=.6, sides=None):
        pts = A(pts); n = len(pts); sides = sides or (5, 3, 2)[b.q]
        if b.q == 2 and n > 3: pts = pts[[0, n // 2, n - 1]]; n = 3
        t = np.linspace(0, 1, n); T = unit(np.gradient(pts, axis=0)); x = unit(np.cross(T, A([.31, .12, .94]))); y = np.cross(T, x); r = r0 + (r1 - r0) * t
        if sides == 2:
            P = np.stack([pts - x * r[:, None] * 1.3, pts + x * r[:, None] * 1.3], 1)
        else:
            a = np.linspace(0, TAU, sides + 1); P = pts[:, None] + (x[:, None] * np.cos(a)[None, :, None] + y[:, None] * np.sin(a)[None, :, None]) * r[:, None, None]
        b.sheet(P, A(col) * b.u(.9, 1.1), 0., 'stem', (sway * t ** 1.2)[:, None])

    def dome(b, at, up, r, h, col, sway=1., n=(8, 5, 4), kind='heart', rows=(3, 2, 2), alpha=0.):
        d, s, f = frame(up, A([.2, .1, .9])); k = n[b.q]; a = np.linspace(0, TAU, k + 1); m = rows[b.q]; e = np.linspace(1, 0, m + 1)
        P = A(at) + (s * np.cos(a)[None, :, None] + f * np.sin(a)[None, :, None]) * (r * np.sin(e * np.pi / 2))[:, None, None] + d * (h * np.cos(e * np.pi / 2))[:, None, None]
        b.sheet(P[:, ::-1], A(col), alpha, kind, sway)

    def finish(b, heart, round_=.45, shade=.55, tall=None):
        P = np.concatenate(b.P); N = np.concatenate(b.N); C_ = np.concatenate(b.C); U = np.concatenate(b.U); V = np.concatenate(b.V); F = np.concatenate(b.F)
        out = unit(P - A(heart)); N = np.where((np.einsum('ij,ij->i', N, out) < 0)[:, None], -N, N)        # (both sides are drawn: light it from outside)
        N = unit(N * (1 - round_) + out * round_)
        H = tall or np.percentile(P[:, 1], 96); rad = np.percentile(np.hypot(P[:, 0], P[:, 2]), 92)
        open_ = np.clip(np.maximum(P[:, 1] / H, np.hypot(P[:, 0], P[:, 2]) / rad * .8), 0, 1); leafy = V[:, 0] != K['petal']
        C_[:, :3] *= np.where(leafy, shade + (1 - shade) * smooth(0, .85, open_), .80 + .20 * smooth(.1, .7, open_))[:, None]
        return P, N, C_, U, V, F


# ------------------------------------------------------------------ blooms

def bloom(b, at, face, r, n, wide=.6, curl=.3, cup=.2, back=.5, width=1.25, kind='petal', shade=1., tip=.6, grid=((4, 3), (3, 3), (3, 2)), rows=1, ruffle=0., sway=1., off=None, dark=.72, drop=.86):
    """n petals round a middle, `rows` rings of them. back: how far they stand up from the flower's face (radians)."""
    d, s, f = frame(face, A([.2, .1, .9])); g = grid[b.q]; o = b.u(0, TAU) if off is None else off
    for k in range(rows):
        if b.q == 2 and k: break
        for i in range(n):
            a = o + TAU * (i + .5 * k) / n + b.u(-.05, .05); out = s * np.cos(a) + f * np.sin(a)
            sh = shade * b.u(.93, 1.05) * (1 - .10 * k)
            b.blade(at + out * r * .06 - d * .002 * k, out, d, r * b.u(.94, 1.05) * drop ** k, TAU * r / n * width * wide, curl, cup, wide, tip, .25, g[0], g[1], kind, A([1, 1, 1]) * sh * dark, sway, ruffle, 2, A([1, 1, 1]) * sh, back + .22 * k)


def stamens(b, at, face, r, h, n, col, head, sway=1.):
    if b.q: return
    d, s, f = frame(face, A([.2, .1, .9]))
    for k in range(n):
        a = TAU * k / n + b.u(-.2, .2); e = at + (s * np.cos(a) + f * np.sin(a)) * r * b.u(.8, 1.1) + d * h * b.u(.85, 1.1)
        b.stem([at, (at + e) / 2 + d * h * .1, e], r * .035 + .0006, r * .03 + .0005, col, sway, 3); b.dome(e, d, .0035 + r * .05, .005 + r * .05, head, sway, (4, 3, 3), 'heart', (2, 2, 2))


def curve(b, foot, lean, h, n=5, bow=.25):
    """A stalk's line: up from foot, leaning out."""
    t = np.linspace(0, 1, n)[:, None]; return A(foot) + UP * h * t + A(lean) * (t * (1 - bow) + bow * t ** 2.2)


def foot(b, k, n, r):
    a = TAU * (k + b.u(-.3, .3)) / n * 1.0 + k * .7; return A([np.cos(a), 0, np.sin(a)]) * r * b.u(.35, 1.), a


# ------------------------------------------------------------------ the kinds

def lavender(b):
    for k in range(b.some(46, (1, .5, .3))):
        o, a = foot(b, k, 13, .09); b.leaf(o, around(a, b.u(.5, 2.2)), b.u(.16, .26), .012 * b.big, C('grey', 1.02), .25, cup=.2, sway=.4)
    n = b.some(30, (1, .62, .42))
    for k in range(n):
        o, a = foot(b, k, n, .07); h = b.u(.40, .56); l = around(a) * h * b.u(.12, .62); p = curve(b, o, l, h, 4); b.stem(p, .0026, .0018, C('grey', .92), 1.)
        top = p[-1]; d = unit(p[-1] - p[-2]); m = (7, 4, 2)[b.q]; L = b.u(.085, .125)
        if b.q == 2:
            b.blade(top - d * L * .6, d, around(a + 1.5), L * 1.7, .030, 0, 0, .5, .8, .2, 3, 2, 'petal', (.88,) * 3, 1.); b.blade(top - d * L * .6, d, around(a), L * 1.7, .030, 0, 0, .5, .8, .2, 3, 2, 'petal', (.74,) * 3, 1.); continue
        for j in range(m):
            t = j / (m - 1); at = top + d * L * (t - .25) - d * (.035 if j == 0 else 0); w = (1 - .55 * t) * .0150 * b.big; e = (5, 4)[b.q]
            for i in range(e):
                q = TAU * i / e + j * .9; out = unit(frame(d)[1] * np.cos(q) + frame(d)[2] * np.sin(q) + d * .75)
                b.blade(at, out, d, w * 1.25, w * 1.05, .7, .3, .6, .4, .3, 3, 2 if b.q else 3, 'petal', A([1, 1, 1]) * b.u(.60, .86), 1., col_tip=A([1.12, 1.1, 1.08]) * b.u(.95, 1.1))
    return (0, .10, 0), .55


def sage(b):
    for k in range(b.some(13)):                       # leafy shoots
        o, a = foot(b, k, 13, .10); h = b.u(.16, .28); p = curve(b, o, around(a) * h * b.u(.3, .9), h, 4); b.stem(p, .004, .0025, C('olive', .8), .4)
        for j in range((6, 4, 2)[b.q]):
            t = .25 + .75 * j / 5 if b.q == 0 else .35 + .65 * j / 3; at = p[0] + (p[-1] - p[0]) * t
            for s in (0, np.pi): b.leaf(at, around(a + j * 1.57 + s, b.u(.25, .8)), b.u(.085, .125) * b.big, .038 * b.big, C('grey', b.u(.95, 1.15)), .5, cup=.45, wide=.5, tip=.5, sway=.5, fine=b.q == 0 and j > 2)
    for k in range(b.some(9, (1, .7, .5))):
        o, a = foot(b, k, 9, .09); h = b.u(.36, .52); p = curve(b, o, around(a) * h * b.u(.1, .45), h, 4); b.stem(p, .0032, .002, C('olive', .9), 1.)
        d = unit(p[-1] - p[-2]); m = (6, 4, 2)[b.q]
        for j in range(m):
            t = j / max(m - 1, 1); at = p[-1] - d * h * .42 * (1 - t); e = (5, 4, 3)[b.q]
            for i in range(e):
                q = TAU * i / e + j; out = around(q, .35); b.blade(at, out, UP, .024 * (1.2 - .5 * t) * b.big, .015 * b.big, .9, .5, .55, .5, .4, 3, 3 if b.q == 0 else 2, 'petal', (.62, .60, .66), 1., col_tip=(1.05, 1.02, 1.05))
    return (0, .12, 0), .5


def rosebell(b):
    """Foxgloves: a rosette of big soft leaves, spires of hanging bells, open below and shut on top."""
    for k in range(b.some(13)):
        o, a = foot(b, k, 13, .05); b.leaf(o, around(a, b.u(.35, 1.3)), b.u(.24, .36), .10, C('fresh', b.u(.8, 1.)), .9, cup=.3, wide=.45, sway=.35, ruffle=.012, fine=True)
    for k in range((4, 3, 3)[b.q]):
        o, a = foot(b, k, 4, .08); h = b.u(.78, 1.12); p = curve(b, o, around(a) * h * b.u(.04, .20), h, 7, .5); b.stem(p, .0068, .0025, C('fresh', .95), 1.)
        for j in range((5, 3, 0)[b.q]): t = .12 + .07 * j; b.leaf(p[0] + (p[-1] - p[0]) * t, around(a + j * 2.4, .7), .16 - .015 * j, .045, C('fresh'), .6, sway=.5)
        m = (24, 13, 7)[b.q]; ln = np.linspace(0, 1, 7)
        for j in range(m):
            t = j / (m - 1); s = .36 + .62 * t; at = A([np.interp(s, ln, p[:, i]) for i in range(3)]); q = a + j * 2.399; z = (1 - t ** 1.6 * .86) * b.big
            out = unit(around(q, -.35 + .75 * t ** 3)); L, R = .056 * z, .0165 * z
            bell(b, at + around(q) * .006, out, L, R)
    return (0, .35, 0), .55


def bell(b, at, d, L, R, flare=1.35):
    d, s, f = frame(d); k, m = ((7, 5), (5, 4), (3, 3))[b.q]; a = np.linspace(0, TAU, k + 1); t = np.linspace(0, 1, m)
    r = R * np.interp(t, [0, .12, .5, .82, 1], [.18, .62, .92, 1.0, flare]); lip = np.where(np.abs(np.angle(np.exp(1j * (a + np.pi / 2)))) < .9, .30, 0.) if b.q == 0 else 0 * a
    P = at + d * (L * t)[:, None, None] + (s * np.cos(a)[None, :, None] + f * np.sin(a)[None, :, None]) * r[:, None, None] + (d * (lip * L)[None, :, None] - UP * (lip * L * .35)[None, :, None]) * (t[:, None, None] > .95)
    sh = b.u(.9, 1.06); b.sheet(P, (A([1, 1, 1]) * sh) * np.interp(t, [0, .3, 1], [.74, .94, 1.08])[:, None, None], 1., 'bell', 1.)


def sunpetal(b):
    for k in range(b.some(20)):
        o, a = foot(b, k, 20, .10); b.leaf(o, around(a, b.u(.4, 1.6)), b.u(.16, .25), .055, C('fresh', b.u(.72, .95)), .7, sway=.35)
    for k in range((9, 8, 6)[b.q]):
        o, a = foot(b, k, 9, .10); h = b.u(.38, .66); p = curve(b, o, around(a) * h * b.u(.12, .5), h, 5); b.stem(p, .0040, .0028, C('fresh', .85), 1.)
        for j in range((2, 1, 0)[b.q]): b.leaf(p[1 + j], around(a + 1.6 + j * 2.6, .9), .13, .035, C('fresh', .9), .5, sway=.6)
        face = unit(UP + around(a) * b.u(.2, .8)); r = b.u(.052, .070)
        bloom(b, p[-1], face, r, (13, 10, 8)[b.q], .55, .55, .35, .22, 1.35, rows=2, grid=((4, 3), (3, 2), (3, 2)), tip=.5)
        b.dome(p[-1] + face * .001, face, r * .33, r * .30, (.30, .17, .08), 1., (9, 6, 4))
    return (0, .16, 0), .55


def moonbell(b):
    """White lilies: straight leafy stalks, trumpets that open wide and roll their tips back."""
    for k in range((5, 4, 3)[b.q]):
        o, a = foot(b, k, 5, .11); h = b.u(.50, .82); p = curve(b, o, around(a) * h * b.u(.04, .22), h, 6); b.stem(p, .0056, .0036, C('deep', 1.15), .9); ln = np.linspace(0, 1, 6)
        for j in range((20, 10, 5)[b.q]):
            t = .04 + .82 * j / (20, 10, 5)[b.q]; at = A([np.interp(t, ln, p[:, i]) for i in range(3)]); b.leaf(at, around(j * 2.4 + a, 1.0 - .5 * t), b.u(.11, .16) * (1.15 - .5 * t) * b.big, .021 * b.big, C('deep', b.u(1.05, 1.3)), .75, cup=.3, sway=.6)
        for j in range((4, 3, 2)[b.q]):
            q = a + j * 2.2; at = p[-1] - UP * .035 * (j - 1); out = around(q, .30 if j < 3 else 1.2); e = at + out * .055; b.stem([at, at + out * .03 + UP * .012, e], .0026, .0022, C('fresh'), 1., 3 if b.q < 2 else 2)
            r = b.u(.088, .108); face = unit(out + UP * b.u(-.05, .35))
            if j == 3 and b.q == 0: b.blade(e, face, UP, .085, .026, 0, 1.2, .5, .8, .3, 4, 4, 'petal', (.80, .88, .70), 1.); b.blade(e, face, -UP, .085, .026, 0, 1.2, .5, .8, .3, 4, 4, 'petal', (.80, .88, .70), 1.); continue
            g = ((6, 4), (4, 3), (3, 2))
            d, s, f = frame(face, A([.2, .1, .9])); w0 = b.u(0, 1.)
            for i in range(6):
                q2 = w0 + TAU * i / 6; o2 = s * np.cos(q2) + f * np.sin(q2); sh = b.u(.96, 1.04)
                b.blade(e + o2 * .004, unit(o2 * .34 + d), unit(d * .4 - o2), r * 1.18, r * (.52 if i % 2 else .42) * (1.25 if b.q == 2 else 1), -1.55, -.45, .62, .75, .30, g[b.q][0], g[b.q][1], 'spot', A([.86, .92, .74]) * sh, 1., .010 * (b.q == 0), 2, A([1.05, 1.05, 1.03]) * sh)
            stamens(b, e + d * r * .30, d, r * .22, r * .62, 6, (.80, .86, .62), (.72, .36, .10))
    return (0, .32, 0), .55


def violet(b):
    for k in range(b.some(26, (1, .5, .3))):
        o, a = foot(b, k, 26, .11); h = b.u(.05, .12); t = o + around(a) * b.u(.03, .10) + UP * h; b.stem([o, (o + t) / 2 + UP * .01, t], .0016, .0013, C('fresh', .9), .4, 3 if b.q < 2 else 2)
        b.leaf(t - around(a) * .012, around(a, .25), b.u(.055, .080) * b.big, .062 * b.big, C('deep', b.u(1.05, 1.45)), .5, cup=.30, wide=.36, tip=.7, sway=.45, fine=True)
    for k in range(b.some(17, (1, .7, .5))):
        o, a = foot(b, k, 17, .10); h = b.u(.10, .19); t = o + around(a) * b.u(.02, .10) + UP * h; b.stem([o, (o + t) / 2 + UP * .02, t + UP * .012, t], .0014, .0012, C('fresh', .8), .8, 3 if b.q < 2 else 2)
        face = unit(around(a, .45)); d, s, f = frame(face, UP); f = np.cross(s, d) if np.cross(s, d)[1] > 0 else -np.cross(s, d); r = .0235 * b.u(.85, 1.15) * b.big
        for i, (q, l, w) in enumerate(((np.pi / 2 + .42, 1., .95), (np.pi / 2 - .42, 1., .95), (.12, .92, .85), (np.pi - .12, .92, .85), (-np.pi / 2, 1.08, 1.25))):
            o2 = s * np.cos(q) + f * np.sin(q); dk = .62 if i < 2 else .92
            b.blade(t + d * .001 * i, o2, d, r * l, r * w, .35 if i < 4 else .5, .15, .66, .15, .25, (4, 3, 3)[b.q], (3, 3, 2)[b.q], 'petal', A([1.0, .92, .72]) * dk * .8, .9, .02, 2, A([1, 1, 1]) * dk * 1.1, .15)
        if b.q == 0: b.dome(t + d * .003, d, .0032, .004, (.95, .62, .12), .9, (5, 4, 3), 'heart', (2, 2, 2))
    return (0, .02, 0), .6


def poppy(b):
    for k in range(b.some(22, (1, .55, .35))):       # ferny foot
        o, a = foot(b, k, 22, .07); L = b.u(.14, .24); d = around(a, b.u(.4, 1.6)); b.leaf(o, d, L, .020 * b.big, C('grey', .92), .7, sway=.35)
        if b.q == 0:
            for j in range(4):
                for s in (-1, 1): q = .3 + .17 * j; b.leaf(o + d * L * q - UP * L * .22 * q * q, rotv(d, UP, s * .9), L * .24 * (1.2 - q), .009, C('grey', .95), .4, sway=.4)
    for k in range((8, 7, 5)[b.q]):
        o, a = foot(b, k, 8, .09); h = b.u(.40, .68); l = around(a) * h * b.u(.05, .40)
        if k > 5 and b.q < 2:                            # a bud, hanging its head
            p = curve(b, o, l * .6, h * .8, 5); hook = p[-1] + around(a) * .022 + UP * .012; e = hook + around(a) * .014 - UP * .028; b.stem(list(p) + [hook, e], .0024, .0020, C('fresh', .85), 1.); b.dome(e - UP * .004, -UP, .0115, .030, C('fresh', .75), 1., (7, 5, 4), 'stem'); continue
        p = curve(b, o, l, h, 6, .1) + (np.sin(np.linspace(0, 5, 6)) * .010)[:, None] * around(a + 1.6); b.stem(p, .0026, .0020, C('fresh', .85), 1.)
        face = unit(UP + around(a) * b.u(.05, .75)); r = b.u(.052, .072); d, s, f = frame(face, A([.2, .1, .9])); w0 = b.u(0, 1.6)
        for i in range(4):
            q = w0 + TAU * i / 4; o2 = s * np.cos(q) + f * np.sin(q); in_ = i % 2; sh = b.u(.92, 1.06)
            b.blade(p[-1] + d * .002 * in_, o2, d, r * (1. if in_ else 1.08), r * 1.65, -.35, .42, .70, .10, .30, *((6, 6), (4, 4), (3, 3))[b.q], 'petal', A([.34, .16, .16]) * sh, 1., .045 * (b.q < 2), 2.6, A([1.08, 1.04, 1.02]) * sh, .62 + .22 * in_)
        b.dome(p[-1] + d * .003, d, r * .17, r * .34, (.36, .44, .22), 1., (7, 5, 3)); stamens(b, p[-1] + d * .003, d, r * .34, r * .26, 16, (.12, .08, .12), (.10, .07, .12))
    return (0, .18, 0), .55


def flax(b):
    for k in range(b.some(17, (1, .7, .5))):
        o, a = foot(b, k, 17, .08); h = b.u(.30, .50); p = curve(b, o, around(a) * h * b.u(.12, .75), h, 5, .5); b.stem(p, .0018, .0012, C('blue', 1.15), 1.)
        for j in range((9, 4, 2)[b.q]):
            t = .10 + .72 * j / (9, 4, 2)[b.q]; at = p[0] + (p[-1] - p[0]) * t; b.leaf(at, around(a + j * 2.4, 1.3), .038 * b.big, .0075 * b.big, C('blue', 1.2), .3, sway=.7)
        face = unit(p[-1] - p[-2] + UP * .6 + around(a) * .3); r = b.u(.024, .032) * (1 if b.q < 2 else 1.25)
        bloom(b, p[-1], face, r, 5, .70, .35, .10, .55, 1.28, tip=.12, grid=((5, 4), (3, 3), (3, 2)), dark=.60); b.dome(p[-1], face, .0045, .008, (.90, .84, .50), 1., (5, 4, 3), 'heart', (2, 2, 2))
        if k % 3 == 0 and b.q == 0: e = p[-2] + around(a + 1.2, .8) * .05; b.stem([p[-2], e], .0012, .001, C('blue', 1.1), 1., 3); b.dome(e, UP, .0055, .013, (.50, .60, .70), 1., (5, 4, 3), 'petal', (2, 2, 2), 1.)
    return (0, .12, 0), .5


def delphinium(b):
    for k in range(b.some(12)):
        o, a = foot(b, k, 12, .07); t = o + around(a) * b.u(.08, .20) + UP * b.u(.12, .34); b.stem([o, (o + t) / 2 + UP * .03, t], .0034, .0024, C('fresh', .9), .4)
        for i in range((5, 3, 2)[b.q]): b.leaf(t, rotv(around(a, .15), UP, (i - (2, 1, .5)[b.q]) * .62), b.u(.10, .15) * b.big, .042 * b.big, C('fresh', b.u(.85, 1.05)), .55, wide=.6, tip=1.4, sway=.45)
    for k in range((4, 3, 3)[b.q]):
        o, a = foot(b, k, 4, .09); h = b.u(.95, 1.35); p = curve(b, o, around(a) * h * b.u(.03, .14), h, 7, .5); b.stem(p, .0070, .0022, C('fresh', .9), 1.); ln = np.linspace(0, 1, 7); m = (34, 18, 9)[b.q]
        for j in range(m):
            t = j / (m - 1); s = .40 + .59 * t; q = a + j * 2.399; z = (1 - .72 * t ** 1.5) * b.big; at = A([np.interp(s, ln, p[:, i]) for i in range(3)]) + around(q) * .026 * z; face = around(q, .15 + .5 * t); r = .0245 * z
            if t > .86: b.dome(at, face, r * .5, r * .9, (.85, .9, .95), 1., (4, 3, 3), 'petal', (2, 2, 2), 1.); continue
            bloom(b, at, face, r, 5, .62, .15, .25, .25, 1.25, tip=.25, grid=((3, 3), (3, 2), (3, 2)), dark=.66)
            if b.q == 0: b.dome(at + face * .002, face, r * .24, r * .30, (.97, .96, .90), 1., (4, 3, 3), 'heart', (2, 2, 2))
    return (0, .45, 0), .5


def rose_bloom(b, at, face, r, sway=.8, full=1.):
    """A full garden rose: a wound heart, then rounder and rounder petals laying themselves open."""
    d, s, f = frame(face, A([.2, .1, .9])); w0 = b.u(0, TAU)
    if b.q == 2:
        bloom(b, at, face, r, 5, .72, .2, .3, .35, 1.4, tip=.1, dark=.75, sway=sway); b.dome(at, face, r * .55, r * .55, (.86,) * 3, sway, (5, 5, 5), 'petal', (2, 2, 2), 1.); return
    n = int((24, 11)[b.q] * full)
    for i in range(n):
        t = i / (n - 1); q = w0 + i * 2.399; o = s * np.cos(q) + f * np.sin(q); sh = (.70 + .36 * t) * b.u(.95, 1.04); L = r * (.52 + .52 * t); W = r * (.62 + .62 * t); st = 1.45 - 1.25 * t ** 1.15
        b.blade(at + o * r * (.03 + .16 * t) + d * r * .10 * (1 - t), o, d, L, W, .1 + .75 * t, -.55 + .85 * t, .66, .08, .35, *((4, 4), (3, 3))[b.q], 'petal', A([1, 1, 1]) * sh * .78, sway, .015 * t, 1.5, A([1, 1, 1]) * sh, st)


def rose(b):
    """A rose bush, about knee high."""
    for k in range((9, 7, 5)[b.q]):
        o, a = foot(b, k, 9, .05); h = b.u(.42, .72); l = around(a) * h * b.u(.25, .85); p = curve(b, o, l, h, 5, .35); b.stem(p, .0085, .0040, (.33, .36, .18), .5)
        for j in range((9, 6, 3)[b.q]):
            t = .22 + .74 * (j + .5) / (9, 6, 3)[b.q]; at = p[0] + (p[-1] - p[0]) * t + UP * .02 * np.sin(t * 3); d = around(a + j * 2.4, .35); L = b.u(.09, .13)
            b.stem([at, at + d * L], .0018, .0012, C('fresh', .8), .55, 3 if b.q < 2 else 2)
            for i in range((5, 3, 1)[b.q]):
                m = A([0, -1, 1, -1, 1][i]) * .95; u = 1. if i == 0 else (.68 if i < 3 else .34); b.leaf(at + d * L * u, rotv(d, UP, m), b.u(.045, .060) * b.big * (1 if b.q < 2 else 1.4), .036 * b.big * (1 if b.q < 2 else 1.4), C('deep', b.u(1., 1.5)), .45, cup=.4, wide=.45, tip=.8, sway=.6)
        for j in range((2, 2, 1)[b.q]):
            e = p[-1] + (around(a + 2.0 * j, 1.) * .055 if j else 0); face = unit(UP * b.u(.5, 1.2) + around(a) * b.u(.3, .9)); rose_bloom(b, e, face, b.u(.045, .062) * (.80 if j else 1.), .8)
    return (0, .22, 0), .5


def hydrangea(b):
    for k in range((11, 9, 7)[b.q]):
        o, a = foot(b, k, 11, .10); h = b.u(.30, .58); l = around(a) * h * b.u(.2, .95); p = curve(b, o, l, h, 4, .4); b.stem(p, .0065, .0045, (.36, .33, .20), .4)
        for j in range((6, 4, 3)[b.q]):
            t = .30 + .66 * j / (6, 4, 3)[b.q]; b.leaf(p[0] + (p[-1] - p[0]) * t, around(a + j * 1.75 + .4, .30), b.u(.13, .18) * (1.25 if b.q == 2 else 1), .10 * (1.25 if b.q == 2 else 1), C('fresh', b.u(.68, .95)), .6, cup=.35, wide=.45, tip=.9, sway=.45, fine=True)
        c = p[-1]; R = b.u(.082, .112); n = (44, 26, 0)[b.q]; ax = unit(UP + around(a) * .5)
        b.dome(c - ax * R * .1, ax, R * (.86 if b.q < 2 else 1.05), R * (.72 if b.q < 2 else .92), (.55, .56, .60) if b.q < 2 else (.92,) * 3, .6, (8, 6, 7), 'petal', (3, 3, 3), 1.)
        for i in range(n):
            z = 1 - 1.15 * (i + .5) / n; q = i * 2.399; rr = np.sqrt(max(0, 1 - z * z)); X, S, F_ = frame(ax, A([.2, .1, .9])); d = unit(X * z + (S * np.cos(q) + F_ * np.sin(q)) * rr); at = c + d * A([1, .86, 1]) * R
            bloom(b, at, d, .0225 * (1, 1.3)[b.q], 4, .62, .25, .1, .12, 1.12, tip=.2, grid=((3, 3), (3, 2), (3, 2)), dark=.70, sway=.6, shade=b.u(.86, 1.08))
    return (0, .22, 0), .5


def allium(b):
    for k in range(b.some(12)):
        o, a = foot(b, k, 12, .06); b.leaf(o, around(a, b.u(.6, 1.8)), b.u(.24, .36), .028 * b.big, C('blue', 1.1), 1.2, cup=.5, sway=.35)
    for k in range((4, 3, 3)[b.q]):
        o, a = foot(b, k, 4, .09); h = b.u(.62, 1.0); p = curve(b, o, around(a) * h * b.u(.02, .16), h, 5); b.stem(p, .0044, .0036, C('blue', 1.05), 1.); R = b.u(.050, .070); c = p[-1] + UP * R * .8
        n = (84, 40, 0)[b.q]; b.dome(c - UP * R * .55, UP, R * (.5 if b.q < 2 else 1.02), R * (1.15 if b.q < 2 else 1.7), (.52,) * 3 if b.q < 2 else (.92,) * 3, 1., (6, 5, 7), 'petal', (3, 3, 4), 1.)
        for i in range(n):
            z = 1 - 1.9 * (i + .5) / n; q = i * 2.399; rr = np.sqrt(max(0, 1 - z * z)); d = A([np.cos(q) * rr, z, np.sin(q) * rr])
            bloom(b, c + d * R, d, R * (.235, .33)[b.q], (6, 5)[b.q], .4, .1, 0, .1, 1.0, tip=1.2, grid=((3, 2), (3, 2), (3, 2)), dark=.7, shade=b.u(.82, 1.08))
    return (0, .40, 0), .45


def fern(b):
    for k in range((11, 9, 7)[b.q]):
        a = TAU * k / 11 + b.u(-.2, .2); L = b.u(.36, .56); d0 = around(a, b.u(1.1, 2.4)); n = (15, 9, 0)[b.q]; pts = [around(a) * .02]; d = d0
        for i in range(9): d = unit(d - UP * .16); pts.append(pts[-1] + d * L / 9)
        p = A(pts); col = C('fresh', b.u(.85, 1.15))
        if b.q == 2: b.leaf(p[0], unit(p[4] - p[0]), L * .98, .15, col, .95, cup=-.2, wide=.4, sway=.7); continue
        b.stem(p, .0030, .0010, col * .8, .7); ln = np.linspace(0, 1, 10)
        for j in range(n):
            t = .12 + .86 * j / (n - 1); at = A([np.interp(t, ln, p[:, i]) for i in range(3)]); al = unit(A([np.interp(min(t + .05, 1), ln, p[:, i]) for i in range(3)]) - A([np.interp(t - .05, ln, p[:, i]) for i in range(3)])); s = unit(np.cross(al, UP)); up = np.cross(s, al); l = .105 * np.sin(np.pi * np.clip(t * .92 + .06, 0, 1) ** .72) ** .9 + .006
            for g in (-1, 1): b.blade(at, unit(s * g + al * .45), up, l * (1, 1.05)[b.q], .024 * (1, 1.5)[b.q], .35, -.25, .35, 1.3, .4, (4, 3)[b.q], (3, 2)[b.q], 'leaf', col * .85, .6, col_tip=col * 1.12)
    return (0, .06, 0), .6


def thyme(b):
    """A mat of creeping thyme, about half a metre across, a hand's width high."""
    n = b.some(150, (1, .5, .22))
    for k in range(n):
        q = k * 2.399; r = .27 * np.sqrt((k + .5) / n) * b.u(.85, 1.15); o = A([np.cos(q) * r, .006 + .030 * (1 - (r / .3) ** 2) + b.u(0, .012), np.sin(q) * r]); b.leaf(o, around(b.u(0, TAU), b.u(.25, 1.1)), b.u(.022, .036) * b.big ** 1.6, .017 * b.big ** 1.6, C('olive', b.u(.9, 1.35)), .5, cup=.3, wide=.55, tip=.4, sway=.15)
    m = b.some(80, (1, .55, .35))
    for k in range(m):
        q = k * 2.399 + 1; r = .25 * np.sqrt((k + .5) / m) * b.u(.8, 1.15); o = A([np.cos(q) * r, .034 + .030 * (1 - (r / .3) ** 2) + b.u(0, .012), np.sin(q) * r]); f = unit(UP + around(b.u(0, TAU)) * .6)
        if b.q == 0: bloom(b, o, f, .0105, 5, .62, .2, .1, .3, 1.2, tip=.2, grid=((3, 2), (3, 2), (3, 2)), dark=.72, sway=.2)
        else: b.blade(o - A([.012, 0, 0]) * b.big, A([1, 0, 0]), f, .024 * b.big, .024 * b.big, 0, 0, .5, .2, .3, 3, 3 if b.q == 1 else 2, 'petal', (.88,) * 3, .2)
    return (0, -.30, 0), .75


def hosta(b):
    for k in range((17, 13, 10)[b.q]):
        o, a = foot(b, k, 17, .05); L = b.u(.15, .24); t = o + around(a) * b.u(.08, .24) + UP * b.u(.08, .22); b.stem([o, (o + t) / 2 + UP * .03, t], .0040, .0032, C('lime', .8), .3)
        b.leaf(t - around(a) * L * .1, around(a, b.u(.15, .6)), L, L * .72, C('blue', b.u(1.05, 1.4)), 1.0, cup=.35, wide=.42, tip=.9, sway=.4, fine=True, ruffle=.012)
    for k in range((3, 2, 1)[b.q]):
        o, a = foot(b, k, 3, .04); p = curve(b, o, around(a) * .10, b.u(.42, .56), 5); b.stem(p, .003, .002, C('lime', .8), .9)
        for j in range((9, 6, 4)[b.q]): t = j / 8.; bell(b, p[-1] - (p[-1] - p[-2]) * 1.6 * (1 - t), around(j * 2.4, -.5 + t * .6), .034 * (1.1 - .5 * t), .0095 * (1.1 - .4 * t))
    return (0, .06, 0), .6


def ramble(b):
    """A patch of climbing rose, 0.6 m across, on a wall or arch: it lies in XY and faces +Z."""
    b.stem([(-.26, -.30, .012), (-.12, -.10, .03), (.02, .05, .02), (.16, .24, .03)], .008, .004, (.36, .30, .19), .15); b.stem([(.20, -.28, .012), (.08, -.05, .03), (-.10, .12, .02), (-.22, .26, .02)], .006, .003, (.36, .32, .19), .15)
    n = b.some(34, (1, .6, .38))
    for k in range(n):
        q = k * 2.399; r = .30 * np.sqrt((k + .5) / n); at = A([np.cos(q) * r, np.sin(q) * r, b.u(.02, .05)]); d = unit(A([np.cos(q + b.u(-1, 1)), np.sin(q) - .25, .45]))
        for i in range((5, 3, 1)[b.q]): m = [0, -1, 1, -1, 1][i] * .95; u = [.085, .055, .055, .025, .025][i]; b.leaf(at + d * u, rotv(d, A([0, 0, 1]), m), b.u(.045, .060) * b.big * (1 if b.q < 2 else 1.5), .036 * b.big * (1 if b.q < 2 else 1.5), C('deep', b.u(1.05, 1.55)), .4, up=A([0, .3, 1]), cup=.35, wide=.45, tip=.8, sway=.35)
    m = (8, 7, 6)[b.q]
    for k in range(m):
        q = k * 2.399 + .7; r = .25 * np.sqrt((k + .4) / m); at = A([np.cos(q) * r, np.sin(q) * r, b.u(.06, .10)]); rose_bloom(b, at, unit(A([np.cos(q) * .5, np.sin(q) * .4 + .15, 1])), b.u(.034, .046), .4, .8)
    if b.q == 0:
        for k in range(5): q = b.u(0, TAU); at = A([np.cos(q) * .24, np.sin(q) * .24, .08]); b.dome(at, unit(A([np.cos(q), np.sin(q), .8])), .010, .024, (.9, .86, .86), .4, (6, 5, 4), 'petal', (3, 2, 2), 1.)
    return (0, 0, -.35), .7


def wisteria(b):
    """One hanging cluster, 0.45 m long, with a few leaves over it. It hangs down from the origin."""
    L = b.u(.36, .50); n = (64, 30, 10)[b.q]; p = [(0, 0, 0), (.006, -L * .5, .004), (0, -L, 0)]; b.stem(p, .0022, .0010, C('lime', .85), .8, 3 if b.q < 2 else 2)
    for k in range(n):
        t = (k + .5) / n; q = k * 2.399; R = .058 * (1 - t) ** .55 + .006; at = A([np.cos(q) * R, -L * (t * .96 + .04), np.sin(q) * R]); d = around(q, -.15); r = .0215 * (1 - .5 * t) * (1, 1.45, 2.4)[b.q]
        b.blade(at, unit(d + UP * .9), d, r * 1.05, r * 1.25, .5, .3, .6, .2, .3, (4, 3, 3)[b.q], (3, 2, 2)[b.q], 'petal', A([1.16, 1.14, 1.05]) * b.u(.9, 1.05), t * .7 + .2, col_tip=(1.05,) * 3)
        if b.q < 2: b.blade(at, unit(d - UP * .55), d, r * .85, r * .8, .6, -.6, .55, .3, .3, 3, (3, 2)[b.q], 'petal', A([.74, .70, .84]) * b.u(.9, 1.05), t * .7 + .2, col_tip=(.62, .56, .80))
    for k in range((4, 3, 2)[b.q]):
        a = TAU * k / 4 + b.u(-.4, .4); d = around(a, -.10); l = b.u(.18, .26); b.stem([(0, 0, 0), d * l * .5 + UP * .02, d * l - UP * .02], .0016, .001, C('fresh', .8), .4, 3 if b.q < 2 else 2)
        for i in range((9, 7, 3)[b.q]): u = (i // 2 + 1) / (5, 4, 2)[b.q]; g = 1 if i % 2 else -1; b.leaf(d * l * min(u, 1) + UP * .02 * np.sin(u * 3), rotv(d, UP, g * 1.1) if i < (8, 6, 2)[b.q] else d, .062 * (1 if b.q < 2 else 1.7), .024 * (1 if b.q < 2 else 1.7), C('lime', b.u(.75, 1.)), .5, wide=.4, sway=.4)
    return (0, -.12, 0), .7


KINDS = dict(lavender=lavender, sage=sage, rosebell=rosebell, sunpetal=sunpetal, moonbell=moonbell, violet=violet, poppy=poppy, flax=flax, delphinium=delphinium, rose=rose, hydrangea=hydrangea, allium=allium, fern=fern,
             thyme=thyme, hosta=hosta, ramble=ramble, wisteria=wisteria)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp/flora'; want = sys.argv[2:] or list(KINDS); os.makedirs(out, exist_ok=True); t0 = time.time(); total = 0
    for name in want:
        head, blob, tally = [], b'', []
        for v in range(VARIANTS):
            for q in range(3):
                b = Body(q, abs(hash_(name)) % 9973 + v * 31); heart, shade = KINDS[name](b); P, N, Cc, U, V, F = b.finish(heart, .5, shade)
                head.append([v, q, len(P), len(F)]); tally.append(len(F))
                for x in (P, N, Cc, U, V): blob += np.asarray(x, '<f4').tobytes()
                blob += np.asarray(F, '<i4').tobytes()
        j = json.dumps(head).encode(); open(f'{out}/{name}.flora', 'wb').write(len(j).to_bytes(4, 'little') + j + blob); total += len(blob); print(f'{name:11s}', tally)
    print(round(total / 1e6, 1), 'MB raw', round(time.time() - t0, 1), 's')


def hash_(s):
    h = 7
    for c in s: h = (h * 31 + ord(c)) % 1000003
    return h


if __name__ == '__main__':
    main()
