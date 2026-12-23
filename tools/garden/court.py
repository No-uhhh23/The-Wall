"""What stands round Lily's fountain, carved from the same marble: the round gate, the curved
benches, the lily lamps and the stepping stones.

    python3 tools/garden/court.py [out dir] [quick]
    godot --headless --path . --script res://tools/garden/bake.gd -- <out dir>/court.bin court
"""
import os, sys, time
import numpy as np
from carve import *
from fountain import leaf2, stroke, lily2, curl_line, frieze, petal, tube, ball, stamens, bud, cum

R = np.random.default_rng(5)
IN, UP = 1.38, 1.42            # the gate's opening: a round of this radius, its middle this high
FOOT = .62                     # below this its sides stand straight


# ------------------------------------------------------------------ helpers

def moved(g, M, t=(0, 0, 0)):
    """The same piece turned by M (3x3, columns = where x, y, z go) and carried to t."""
    f = g.fn; M = A(M); t = A(t)
    n = Grid(g.name, lambda u, s: f(u, s) @ M.T + t, (g.u, g.s), g.mask, g.density, g.periodic, g.flip, g.dirt)
    return n


def rot(axis, a):
    c, s = np.cos(a), np.sin(a)
    return A({'x': [[1, 0, 0], [0, c, -s], [0, s, c]], 'y': [[c, 0, s], [0, 1, 0], [-s, 0, c]], 'z': [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])


def loop(pts):
    """A closed outline as f(s) -> (a, b), by length, and where each point lies."""
    p = A(pts); q = np.vstack([p, p[:1]]); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]); k = d / d[-1]
    f = lambda s: (np.interp(s % 1, k, q[:, 0]), np.interp(s % 1, k, q[:, 1]))
    def nrm(s, e=2e-3):
        a, b = f(s + e), f(s - e); x, y = a[0] - b[0], a[1] - b[1]; l = np.hypot(x, y) + 1e-9
        return y / l, -x / l
    return f, nrm, k[:-1], d[-1]


def cols(k, extra=()):
    """The game's columns for an outline: its own corners, thinned where they crowd."""
    out = [0.]
    for x in sorted(list(k) + list(extra) + [1.]):
        if x - out[-1] > .010: out.append(float(x))
    out[-1] = 1.
    return A(out)


def arc(c, r, a0, a1, n):
    return [(c[0] + r * np.cos(np.radians(a)), c[1] + r * np.sin(np.radians(a))) for a in np.linspace(a0, a1, n)]


def turned(name, profile, low, at=(0, 0, 0), relief=None, gild=None, density=1., wet=0., dirt=1.):
    """Something turned: profile of (radius, height); relief(u, s) in metres."""
    p = A(profile); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); k = d / d[-1]

    def fn(u, s):
        a = TAU * s; r = np.interp(u, k, p[:, 0]); y = np.interp(u, k, p[:, 1])
        if relief is not None: r = r + relief(u, s, y) * smooth(0, .02, r)
        P = np.stack([r * np.cos(a), y, r * np.sin(a)], -1) + A(at)
        return P * (1 + (noise(P + 3.3, 8., 2) * .0009)[..., None])
    rows = [0.]
    for x in k[1:]:
        if x - rows[-1] > .012: rows.append(x)
    rows[-1] = 1.
    return Grid(name, fn, (rows, low), lambda u, s, P: ((gild(u, s, P[..., 1]) if gild else 0 * u) * 1., 0 * u, 0 * u + wet), density, dirt=dirt)


# ------------------------------------------------------------------ the gate

def gate():
    a0 = np.arcsin((FOOT - UP) / IN); wide = IN * np.cos(a0)
    leg, turn = FOOT + .30, IN * (np.pi - 2 * a0); total = 2 * leg + turn

    def way(u):
        """middle line of the opening's edge: x, y, and which way is out."""
        d = u * total
        a = np.clip((d - leg) / IN + a0, a0, np.pi - a0)
        x, y, nx, ny = IN * np.cos(a), UP + IN * np.sin(a), np.cos(a), np.sin(a)
        first, last = d < leg, d > leg + turn
        k = smooth(leg - .30, leg, d) * first + smooth(total - leg + .30, total - leg, d) * last      # the legs turn into the round
        lx = np.where(first, wide, -wide); ly = np.where(first, -.30 + d, FOOT - (d - leg - turn))
        fl = first | last
        cx, cy = np.where(first, np.cos(a0), -np.cos(a0)), np.sin(a0)
        nx = np.where(fl, np.sign(lx) * (1 - k) + cx * k, nx); ny = np.where(fl, cy * k, ny); l = np.hypot(nx, ny)
        return np.where(fl, lx, x), np.where(fl, ly, y), nx / l, ny / l

    # the stone's section, (out from the opening, towards you): front half, then the same behind
    half = [(.000, .0), (.000, .205)] + arc((.022, .228), .022, 180, 100, 4) + [(.034, .252), (.046, .270)] + arc((.066, .276), .020, 160, 20, 5) + \
           [(.092, .262), (.098, .256), (.104, .254), (.180, .256), (.262, .254), (.268, .256), (.274, .264)] + arc((.300, .280), .026, 170, 20, 6) + \
           [(.330, .262), (.345, .240)] + arc((.352, .200), .024, 80, 0, 4) + [(.376, .0)]
    prof = half + [(a, -b) for a, b in half[-2:0:-1]]
    f, nrm, k, girth = loop(prof)
    band = lambda n, z: (n > .1035) & (n < .2625) & (np.abs(z) > .24)

    def rel(u, s):
        n, z = f(s); d = u * total
        h = np.zeros_like(u); g = np.zeros_like(u); on = band(n, z)
        if on.any():
            q = (d[on] - total / 2); q = q + np.where(z[on] > 0, 0, .52)
            X = (q / .86 + 1) % 2 - 1; Y = (n[on] - .183) * 1.06 + .105
            hh, gg = frieze(X * .985, Y, 0); h[on] = hh * .021; g[on] = gg
        # pearls along the inner edge, a cord along the outer one
        m = np.exp(-(((n - .066) ** 2 + (np.abs(z) - .294) ** 2) / .020 ** 2) ** 2)
        pearl = np.sqrt(np.clip(1 - (((d * 26) % 1 - .5) * 2) ** 2, 0, 1)); h = h + m * (pearl - .8) * .013
        m2 = np.exp(-(((n - .300) ** 2 + (np.abs(z) - .304) ** 2) / .026 ** 2) ** 2)
        h = h + m2 * np.abs(np.sin((d * 9.5 + np.arctan2(np.abs(z) - .28, n - .30) * .32) * np.pi)) ** .6 * .008 - m2 * .004
        # long leaves hollowed into the inside of the round
        inn = (n < .004) & (np.abs(z) < .200)
        lx = ((d * 2.9 + .5) % 1 - .5) / 2.9
        lf = np.maximum(leaf2(lx, z, -.17, 0 * z, .0, .34, .15, 0, 1.), 0) * inn
        h = h + lf * .010
        g = np.maximum(g, (m > .5) * 0.)
        return h, g

    def fn(u, s):
        x, y, nx, ny = way(u); n, z = f(s); a, b = nrm(s); h, _ = rel(u, s)
        n = n + a * h; z = z + b * h
        P = np.stack([x + nx * n, y + ny * n, z], -1)
        # five hundred winters: edges a little gone, faces not quite true
        return P + np.stack([nx * a, ny * a, b], -1) * (noise(P, 5., 3) * .0032 + np.minimum(noise(P + 9., 2.6, 2) + .35, 0) * .010)[..., None]

    rows = np.concatenate([np.linspace(0, leg, 5)[:-1], np.linspace(leg, leg + turn, 41), np.linspace(leg + turn, total, 5)[1:]]) / total
    g = Grid('gate', fn, (rows, cols(k)), lambda u, s, P: (rel(u, s)[1], 0 * u, 0 * u), 1., dirt=1.1)
    out = [g]
    # plinths
    for i, sg in enumerate((-1, 1)):
        prof = [(0.0, -.25), (1.0, -.25), (1.0, .10), (.985, .13), (.965, .145), (.955, .19), (.955, .285), (.965, .30), (.985, .312), (.995, .33), (.985, .35), (.95, .365), (.90, .375), (0.0, .378)]
        p = A(prof); d = np.concatenate([[0], np.cumsum(np.hypot(np.diff(p[:, 0]) * .3, np.diff(p[:, 1])))]); kk = d / d[-1]

        def foot(u, s, sg=sg, p=p, kk=kk):
            q = np.interp(u, kk, p[:, 0]); y = np.interp(u, kk, p[:, 1]); a = TAU * s; ca, sa = np.cos(a), np.sin(a)
            e = (np.abs(ca) ** 9 + np.abs(sa) ** 9) ** (-1 / 9)
            hx, hz = .30 - .055 * (1 - q) * 0, .40
            x, z = ca * e * hx, sa * e * hz
            # an acanthus leaf on each face of the band
            fx = np.where(np.abs(z) > .36, x, z); b = (y > .16) & (y < .285) & (q > .9)
            lf = np.maximum(leaf2(fx, y, 0 * y - .0, 0 * y + .165, np.pi / 2, .125, .10, 0, 1.), np.maximum(leaf2(fx, y, 0 * y, 0 * y + .165, .55, .16, .055, .15), leaf2(fx, y, 0 * y, 0 * y + .165, np.pi - .55, .16, .055, -.15))) * b
            k2 = q + lf * .035
            P = np.stack([x * k2 + sg * (wide + .185), y, z * k2], -1)
            return P * (1 + (noise(P, 5., 3) * .004)[..., None])
        rr = [0.]
        for x in kk[1:]:
            if x - rr[-1] > .02: rr.append(x)
        rr[-1] = 1.
        out.append(Grid(f'foot{i}', foot, (rr, A([0, .055, .125 - .02, .125 + .02, .195, .25, .305, .375 - .02, .375 + .02, .445, .5, .555, .625 - .02, .625 + .02, .695, .75, .805, .875 - .02, .875 + .02, .945, 1.])), None, .9))
    # an open lily on the keystone, on both sides, with leaves to hold it
    top = UP + IN + .19
    for side in (1, -1):
        M = rot('y', 0 if side > 0 else np.pi) @ rot('x', np.pi / 2 - .16)        # +Y of the flower now looks out of the arch
        t = (0, top, side * .235)
        parts = []
        for k in range(5):
            parts.append(petal(f'kl{side}{k}', TAU * k / 5 + np.pi / 2 + .628, .05, -.01, .36 - .05 * (k % 2), .17, (16, 4), 26, (.25, -.05), .022, .012, 9, .5, .7, .6, 0, 2, (11, 9), .8, 1.2, seed=200 + k, wet=0.))
        for k in range(6):
            a = TAU * k / 6 + np.pi / 6
            parts.append(petal(f'k{side}{k}', a, .035, .02, .27 if k % 2 else .25, .135, (38 if k % 2 else 52, 14 if k % 2 else 26), 46, (.45, .05), .020, .012, 9, .58, .72, .62, 0, 2.5, (12, 11), 1., 1., gild=1., seed=210 + k, wet=0.))
        parts += stamens(6, .030, .06, .11, .055, 9 + side)
        for p in parts:
            p.name = f'{p.name}_{side}'; out.append(moved(p, M, t))
        out.append(moved(ball(f'kc{side}', (0, .045, 0), .040, (6, 9), gild=1.), M, t))
    return out


# ------------------------------------------------------------------ a bench (the fountain is its origin; it stands along +X and looks back at it)

SEAT_IN, SEAT_OUT, HALF = 3.98, 4.50, .270      # radii, and half its angle


def sweep(name, prof, a0, a1, low, rel=None, gild=None, top=None, cap=.03, density=1., dirt=1.):
    """A section (r, y) carried round the fountain from angle a0 to a1, its ends rounded off."""
    f, nrm, k, girth = loop(prof); m = A(prof).mean(0); mid_r = m[0]

    def fn(u, s):
        L = (a1 - a0) * mid_r; d = u * L
        e = np.minimum(d, L - d) / cap; sc = np.sqrt(np.clip(1 - (1 - np.clip(e, 0, 1)) ** 2, 0, 1))
        r, y = f(s); nr, ny = nrm(s); a = a0 + (a1 - a0) * u
        if top is not None: r, y = top(a, r, y)
        h = rel(a, s, r, y) * np.clip(e, 0, 1) if rel is not None else 0
        mr, my = (top(a, 0 * a + m[0], 0 * a + m[1]) if top is not None else (m[0], m[1]))
        r = mr + (r - mr) * (.80 + .20 * sc) * (sc > 0) + nr * h; y = my + (y - my) * (.86 + .14 * sc) * (sc > 0) + ny * h
        P = np.stack([r * np.cos(a), y, r * np.sin(a)], -1)
        return P + (np.stack([nr * np.cos(a), ny, nr * np.sin(a)], -1) * (noise(P, 6., 3) * .0022)[..., None])
    c = cap / ((a1 - a0) * mid_r)
    rows = np.unique(np.concatenate([[0, c * .02, c * .3, c], np.linspace(c, 1 - c, low + 1), [1 - c * .3, 1 - c * .02, 1]]))
    return Grid(name, fn, (rows, cols(k)), lambda u, s, P: ((gild(a0 + (a1 - a0) * u, s, *f(s)) if gild else 0 * u) * 1., 0 * u, 0 * u), density, dirt=dirt)


def bench():
    out = []
    # the seat: a slab with a rolled front edge, a little hollow where people sit
    ri, ro = SEAT_IN, SEAT_OUT
    prof = [(ri + .055, .375), (ri + .030, .384), (ri + .020, .392)] + arc((ri + .020, .424), .032, -100, -260, 8)[0:0] + [(ri + .004, .400), (ri - .008, .416), (ri - .010, .432), (ri - .002, .448), (ri + .016, .458), (ri + .04, .461)] + \
           [(ri + .12, .454), (ri + .26, .448), (ri + .40, .453), (ro, .462), (ro + .03, .455), (ro + .035, .42), (ro + .02, .385), (ro - .02, .375)]

    def seat(a, s, r, y):
        x = a * ri; on = np.exp(-((r - ri + .006) / .020) ** 4) * (y > .395) * (y < .462)
        egg = np.abs(np.sin(x * 34)) ** .7                                       # cut leaves along its edge
        return on * (egg - .7) * .010 - .0035 * np.exp(-((r - ri - .060) / .0045) ** 2) * (y > .44)
    out.append(sweep('seat', prof, -HALF, HALF, 26, seat, lambda a, s, r, y: np.exp(-((r - ri - .060) / .0052) ** 2) * (y > .44), cap=.035, density=1.))
    # its back: three soft arches, leaning away; lilies and long leaves carved in the side you lean on
    b0 = ro - .025; tk = .040
    tall = lambda a: .335 + .150 * np.exp(-(a / .105) ** 2) + .060 * np.exp(-((np.abs(a) - .19) / .050) ** 2) - .10 * smooth(.225, HALF + .01, np.abs(a))
    y0 = .440
    prof = [(-tk, 0.), (-tk, .25), (-tk, .5), (-tk, .75), (-tk, .885), (-tk - .010, .905), (-tk - .016, .930), (-tk - .010, .962), (-tk * .5, .990), (0, 1.), (tk * .5, .990), (tk + .010, .962), (tk + .016, .930), (tk + .010, .905), (tk, .885), (tk, .5), (tk, 0.)]
    prof = [(b0 + a, b) for a, b in prof]

    def lean(a, r, y):
        t = np.clip(y, 0, 1); hh = tall(a); d = r - b0
        # the rim keeps its thickness however tall the back is
        yy = np.where(t < .885, t / .885 * (hh - .058), hh - .058 + (t - .885) * .50)
        return b0 + d + .115 * (yy / .45) ** 1.3 * .9, y0 + yy

    def back(a, s, r, y):
        x = a * b0; hh = y - y0; f_ = (s < .47); T = tall(a) - .058
        h = np.zeros_like(a); inside = (hh > .010) & (hh < T - .004)
        X, Y = np.where(f_, x, -x), hh
        v = np.zeros_like(a)
        # the great lily in the middle, one on either side of it, buds and leaves between
        v = np.maximum(v, lily2(X, Y, 0, .255, .150, np.pi / 2, face=1.))
        for sg in (-1, 1):
            v = np.maximum(v, lily2(X, Y, sg * .80, .185, .100, np.pi / 2 + sg * .3, face=.8) * .95)
            st = [(sg * t, .055 + .075 * np.sin(t * 5.2) + .05 * t) for t in np.linspace(.03, .80, 40)]
            v = np.maximum(v, stroke(X, Y, st, (.013, .008)) * .5)
            for t, up, L, w in ((.12, 1, .16, .055), (.22, -1, .12, .045), (.30, 1, .19, .062), (.42, -1, .15, .050), (.50, 1, .18, .058), (.62, -1, .15, .050), (.68, 1, .13, .045), (1.0, 1, .13, .045)):
                yy = .055 + .075 * np.sin(min(t, .8) * 5.2) + .05 * min(t, .8)
                v = np.maximum(v, leaf2(X, Y, sg * min(t, .82), yy, (0 if sg > 0 else np.pi) + sg * up * (.80 if t < .9 else .25), L, w, up * sg * .28, 1.) * .72)
            for t, up in ((.36, 1), (.56, 1)):
                yy = .055 + .075 * np.sin(t * 5.2) + .05 * t
                sp = curl_line(sg * t, yy, (0 if sg > 0 else np.pi) + sg * 1.25, .26, sg * 4.6)
                v = np.maximum(v, stroke(X, Y, sp, (.008, .005)) * .45); e = sp[-1]; v = np.maximum(v, np.sqrt(np.clip(1 - ((X - e[0]) ** 2 + (Y - e[1]) ** 2) / .015 ** 2, 0, 1)) * .6)
        h = v * .022 * inside * np.where(f_, 1., .75)
        return h - .004 * np.exp(-((hh - T + .012) / .006) ** 2) * (hh < T)

    def gb(a, s, r, y):
        r2, y2 = lean(a, r, y); hh = y2 - y0; x = a * b0
        g = (((x ** 2 + (hh - .255) ** 2) < .056 ** 2) | (((np.abs(x) - .80) ** 2 + (hh - .185) ** 2) < .036 ** 2)) & (s < .47)
        return g | (np.abs(y - .962) < .012)
    out.append(sweep('back', prof, -HALF + .012, HALF - .012, 40, back, gb, lean, cap=.030, density=1.05))
    # arms: a scroll that grows out of the back and rolls up over the front of the seat
    for i, sg in enumerate((-1, 1)):
        a = sg * (HALF - .020); o = A([np.cos(a), 0, np.sin(a)]); sd = A([-np.sin(a), 0, np.cos(a)]) * sg
        P = lambda r, y, t=0.: o * r + A([0, y, 0]) + sd * t
        c = A([ri + .085, .612]); spiral = [P(c[0] + np.cos(q) * w, c[1] + np.sin(q) * w, .012 * j / 9) for j, (q, w) in enumerate(zip(np.linspace(np.pi * .62, np.pi * 2.9, 10), np.linspace(.088, .022, 10)))]
        path = [P(ro + .02, .60), P(ro - .10, .690), P(ro - .24, .705), P(ri + .17, .694)] + spiral
        out.append(tube(f'arm{i}', path, [.030, .040, .043, .043, .041, .038, .034, .030, .027, .024, .021, .019, .017, .016], (44, 10), flutes=8, depth=.16, density=.85))
        out.append(ball(f'eye{i}', P(c[0], c[1], .012), .026, (6, 9), (1, 1, 1), 1., axis=sd, relief=lambda u, s: .10 * np.cos(s * TAU * 6)))
        out.append(petal(f'al{i}', 0, 0, 0, .30, .115, (4, -4), 40, (-.4, -.2), .016, .008, 9, .5, .7, .55, 0, 2, (11, 9), .8, 1.2, seed=300 + i, wet=0.))
        g = out.pop(); M = np.stack([-o, A([0, 1, 0]), np.cross(-o, A([0, 1, 0]))], 1); out.append(moved(g, M, P(ro - .05, .725)))
        post = [(0, .455), (.044, .456), (.046, .466), (.036, .474), (.024, .482), (.020, .500), (.026, .530), (.034, .556), (.030, .580), (.018, .598), (.022, .608), (.0, .610)]
        out.append(turned(f'post{i}', post, 11, P(ri + .10, 0), lambda u, s, y: .0045 * np.abs(np.sin(s * np.pi * 7)) * smooth(.49, .53, y) * (1 - smooth(.565, .585, y)) - .0, density=.8))
    # four squat legs, each a closed lily standing on its rounded foot
    leg = [(0, -.10), (.105, -.10), (.108, .018), (.100, .034), (.082, .044), (.078, .056), (.088, .066), (.086, .078), (.064, .088), (.054, .102), (.060, .130), (.084, .180), (.100, .235), (.098, .290), (.082, .328), (.072, .342), (.084, .352), (.098, .362), (.100, .380), (0, .384)]
    lob = lambda u, s, y: (.012 * (np.abs(np.cos(s * np.pi * 8)) ** .5 - .6) + .005 * np.abs(np.cos(s * np.pi * 8 + np.pi / 2)) ** 6) * smooth(.105, .15, y) * (1 - smooth(.31, .335, y))
    n = 0
    for a in (-HALF * .80, -HALF * .27, HALF * .27, HALF * .80):
        for r in (ri + .115, ro - .115):
            out.append(turned(f'leg{n}', leg, 17, (np.cos(a) * r, 0, np.sin(a) * r), lob, density=.62 if n % 2 else .8)); n += 1
    return out


# ------------------------------------------------------------------ a lamp: a tall lily with a light in it

def lamp():
    out = []
    base = [(0, -.10), (.170, -.10), (.172, .030), (.160, .052), (.140, .060), (.136, .074), (.146, .088), (.140, .104), (.110, .118), (.088, .140), (.074, .185), (.060, .225), (.052, .245), (.060, .256), (.058, .268), (.046, .276)]
    shaft = [(.043, .30), (.040, .60), (.036, .92), (.034, 1.10), (.036, 1.14), (.050, 1.152), (.052, 1.166), (.040, 1.178), (.040, 1.20), (.062, 1.235), (.080, 1.262), (0, 1.268)]

    def rel(u, s, y):
        fl = -.0065 * np.abs(np.cos((s * 9 + y * .55) * np.pi)) ** 5 * smooth(.285, .33, y) * (1 - smooth(1.09, 1.125, y))
        gad = .012 * (np.abs(np.cos(s * np.pi * 9)) ** .5 - .5) * smooth(.120, .145, y) * (1 - smooth(.215, .240, y))
        return fl + gad
    out.append(turned('stem', base + shaft, 20, (0, 0, 0), rel, lambda u, s, y: np.exp(-((y - 1.160) / .010) ** 4)))
    for k in range(4):              # leaves up the shaft
        a = TAU * k / 4 + .4; out.append(petal(f'lf{k}', a, .030, .26 + .17 * (k % 2), .36, .13, (84, 62), 60, (.5, .1), .013, .010, 7, .5, .7, .5, .1, 2, (12, 9), .8, 1.1, seed=400 + k, wet=0.))
    for k in range(5):              # sepals under it
        out.append(petal(f'sp{k}', TAU * (k + .5) / 5, .045, 1.235, .235, .11, (18, -6), 70, (.4, .1), .013, .008, 7, .5, .7, .55, 0, 2, (10, 9), .8, 1.1, seed=410 + k, wet=0.))
    for k in range(6):              # the petals round the light
        out.append(petal(f'pt{k}', TAU * k / 6, .050, 1.245, .37 if k % 2 else .34, .20, (22 if k % 2 else 30, 96), 74, (.62, .16), .014, .012, 9, .56, .74, .62, 0, 2.5, (14, 12), 1., 1., gild=1., seed=420 + k, wet=0.))
    return out


# ------------------------------------------------------------------ stepping stones, each carved with something

def slab(i, hx, hz):
    ph = R.random(6) * TAU

    def edge(a):
        c, s = np.cos(a), np.sin(a); e = (np.abs(c / hx) ** 3.4 + np.abs(s / hz) ** 3.4) ** (-1 / 3.4)
        return e * (1 + .022 * np.sin(a * 3 + ph[0]) + .016 * np.sin(a * 5 + ph[1]) + .010 * np.sin(a * 9 + ph[2]))

    def pattern(x, z):
        if i == 0:
            h = lily2(x, z, 0, 0, .23, .3) * .9
            for k in range(6): h = np.maximum(h, leaf2(x, z, .02 * np.cos(TAU * k / 6 + .82), .02 * np.sin(TAU * k / 6 + .82), TAU * k / 6 + .82, .34 if k % 3 else .43, .085, .12, 1.) * .55)
        elif i == 1:
            h = np.zeros_like(x)
            st = [(t, .06 * np.sin(t * 6)) for t in np.linspace(-.42, .42, 30)]; h = np.maximum(h, stroke(x, z, st, (.012, .007)) * .5)
            for n, t in enumerate(np.linspace(-.34, .36, 8)): h = np.maximum(h, leaf2(x, z, t, .06 * np.sin(t * 6), (1 if n % 2 else -1) * .85, .20, .075, .15 * (1 if n % 2 else -1), 1.) * .7)
        else:                         # two koi turning after each other
            h = np.zeros_like(x)
            for q in (0, np.pi):
                t = np.linspace(0, 1, 26); a = q + t * 2.3; r = .175 + .02 * np.sin(t * 6)
                px, py = np.cos(a) * r * 1.25, np.sin(a) * r
                for j in range(26):
                    rr = .046 * np.sin(np.pi * np.clip(t[j] * .86 + .10, 0, 1)) ** .8 + .004; h = np.maximum(h, np.sqrt(np.clip(1 - ((x - px[j]) ** 2 + (z - py[j]) ** 2) / rr ** 2, 0, 1)) * (rr / .046) ** .5 * .9)
                d = np.arctan2(py[-1] - py[-3], px[-1] - px[-3])
                for w in (-.55, .55): h = np.maximum(h, leaf2(x, z, px[-1], py[-1], d + w, .12, .07, 0, 1.4, .5) * .6)
                d = np.arctan2(py[9] - py[7], px[9] - px[7])
                for w in (-1., 1.): h = np.maximum(h, leaf2(x, z, px[8], py[8], d + w, .10, .055, 0, 1.4, .5) * .6)
        return h

    def fn(u, s):
        a = TAU * s; e = edge(a); q = np.clip(u / .80, 0, 1) ** .8
        r = e * (q - .035 * smooth(.78, .86, u)); r = np.where(u > .80, e * (1 - .035 * smooth(.80, .84, u) * 0 + .0) , e * q)
        y = np.where(u > .80, .060 - .16 * ((u - .80) / .20), .060)
        rn = smooth(.90, 1., q); y = y - .020 * rn ** 2 * (u <= .80) - .020 * (u > .80); r = r * (1 - .0 * rn)
        x, z = r * np.cos(a), r * np.sin(a)
        inn = (1 - smooth(.90, .97, q)) * (u <= .80)
        ring = np.exp(-((q - .88) / .012) ** 2) * (u < .8)
        y = y + pattern(x, z) * .013 * inn * (1 - smooth(.80, .85, q)) - .005 * ring - .006 * (1 - smooth(.80, .86, q)) * (u < .8)
        P = np.stack([x, y, z], -1)
        P[..., 1] += noise(P + 5 * i, 3.4, 3) * .007 * (u < .82) + np.minimum(noise(P + 7 * i, 9., 2) + .2, 0) * .005
        return P
    rows = [0, .10, .22, .36, .50, .62, .70, .755, .80, .86, 1.]
    return Grid('stone', fn, (rows, 26), None, .95, dirt=1.4)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp/garden_bake'; quick = 'quick' in sys.argv
    os.makedirs(out, exist_ok=True); t0 = time.time()
    s = np.linspace(0, TAU, 65); floor = np.concatenate([[[0, 0, 0]], np.stack([np.cos(s) * 9, 0 * s, np.sin(s) * 9], 1)]); ff = np.stack([0 * s[:-1].astype(int), np.arange(2, 66), np.arange(1, 65)], 1)
    groups = {'gate': gate(), 'bench': bench(), 'lamp': lamp(), 'slab0': [slab(0, .56, .36)], 'slab1': [slab(1, .60, .33)], 'slab2': [slab(2, .52, .38)]}
    print({k: len(v) for k, v in groups.items()}, round(time.time() - t0, 1))
    m = bake(groups, 4096 if not quick else 1024, 4096 if not quick else 1664, out + '/court', 470 if not quick else 200, 3,
             {k: [(floor, ff)] for k in groups if k[:4] != 'slab'}, 32 if not quick else 12, 2)
    write(out + '/court.bin', m); print('done', round(time.time() - t0, 1))


if __name__ == '__main__':
    main()
