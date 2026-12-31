"""Whoever sat down against a rock beyond the Wall and never got up (scripts/wonders/small/sat_down.gd),
and their pack. The skeleton is built bone by bone; every piece of clothing is then a sheet of cloth that is
let fall on it, so it hangs from what is really there and sinks in where the body used to be.

  bash tools/sculpt/bake_sat_down.sh [sitter] [sitter_pack] [loose_skull]

x right, y up, f forward (the game's -Z), metres, the ground at y = 0. The rock is behind, at f = -.30.
A piece is (P, N, I, C, mat, tone, budget, UV, keep). keep < 0 is torn away, pixel by pixel, in the shader.
"""
import json, sys
from remains import *
from feast import Slab, Rod

SKULL, CLOAK, COAT, TROUSERS, LEATHER, CANVAS, METAL, DRIFT = range(8)
ROCK = -.300


# --- cloth ---------------------------------------------------------------------------------------
class Space:
    """What cloth lies on: a distance field on a grid that every finished layer is added to."""
    def __init__(s, lo, hi, h=.008):
        s.lo, s.h = A(lo), h; s.ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]; s.F = np.full([len(a) for a in s.ax], .2)

    def add(s, sh, grow=0.):
        pad = .06 + grow; sl = [slice(max(np.searchsorted(s.ax[i], sh.lo[i] - pad), 0), np.searchsorted(s.ax[i], sh.hi[i] + pad)) for i in range(3)]
        g = np.stack(np.meshgrid(*[s.ax[i][sl[i]] for i in range(3)], indexing='ij'), -1); f = s.F[tuple(sl)]; s.F[tuple(sl)] = np.minimum(f, sh(g.reshape(-1, 3)).reshape(f.shape) - grow)

    def layer(s, P, thick):
        from scipy.spatial import cKDTree
        lo, hi = P.min(0) - .04, P.max(0) + .04; sl = [slice(max(np.searchsorted(s.ax[i], lo[i]), 0), np.searchsorted(s.ax[i], hi[i])) for i in range(3)]
        g = np.stack(np.meshgrid(*[s.ax[i][sl[i]] for i in range(3)], indexing='ij'), -1); d, _ = cKDTree(P).query(g.reshape(-1, 3), distance_upper_bound=.05, workers=-1)
        f = s.F[tuple(sl)]; s.F[tuple(sl)] = np.minimum(f, np.minimum(d, .2).reshape(f.shape) - thick)

    def ready(s): s.G = [nd.gaussian_filter1d(np.gradient(s.F, s.h, axis=i), .7, axis=i) for i in range(3)]

    def out(s, P, gap):
        """Out of what is solid; returns which points touch."""
        q = ((P - s.lo) / s.h).T; d = nd.map_coordinates(s.F, q, order=1, mode='nearest') - gap; m = d < 0
        if m.any():
            n = np.stack([nd.map_coordinates(g, q[:, m], order=1, mode='nearest') for g in s.G], 1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-6; P[m] -= n * np.maximum(d[m], -.02)[:, None]; s.n = n
        return m


def pairs(n, m, ring):
    """Rest-length pairs of an n x m sheet in groups no point is in twice."""
    ids = np.arange(n * m).reshape(n, m); out = []
    def group(a, b, w, along):
        for k in (0, 1):
            s = [slice(None), slice(None)]; s[along] = slice(k, None, 2); out.append((a[tuple(s)].ravel(), b[tuple(s)].ravel(), w))
    R = lambda k: np.roll(ids, -k, 0)
    if ring:
        assert n % 4 == 0
        group(ids, R(1), 1., 0); group(ids[:, :-1], R(1)[:, 1:], .5, 0); group(R(1)[:, :-1], ids[:, 1:], .5, 0)
        for k in (0, 1): s = np.arange(n) % 4 // 2 == k; out.append((ids[s].ravel(), R(2)[s].ravel(), .22))
    else:
        group(ids[:-1], ids[1:], 1., 0); group(ids[:-1, :-1], ids[1:, 1:], .5, 0); group(ids[1:, :-1], ids[:-1, 1:], .5, 0)
        for k in (0, 1): s = np.arange(n - 2) % 4 // 2 == k; out.append((ids[:-2][s].ravel(), ids[2:][s].ravel(), .22))
    group(ids[:, :-1], ids[:, 1:], 1., 1)
    for k in (0, 1): s = np.arange(m - 2) % 4 // 2 == k; out.append((ids[:, :-2][:, s].ravel(), ids[:, 2:][:, s].ravel(), .22))
    return out


def fall(G, space, ring=False, pin=None, gap=.006, slack=1.02, steps=170, seed=1, stiff=1., rock=True, sew=None, still=.9, floor=.006, inner=7, along=0.):
    """Lets the sheet G [n, m, 3] fall on what is in `space`. pin: how firmly a point is held where it starts, 0..1."""
    n, m = G.shape[:2]; P = G.reshape(-1, 3).copy(); P0 = P.copy(); V = np.zeros_like(P); rs = np.random.default_rng(seed); space.ready(); C = []
    grain = nd.gaussian_filter(rs.normal(size=(n, m)), (3, 5), mode='wrap'); grain = (1 + .05 * grain / grain.std()).ravel()
    for a, b, w in pairs(n, m, ring): C.append((a, b, np.linalg.norm(P[a] - P[b], axis=1) * slack * (grain[a] if w == 1. else 1.), w * (stiff if w < .3 else 1.)))
    hold = np.zeros(len(P)) if pin is None else pin.ravel(); dt = 1 / 60.; P += rs.normal(size=P.shape) * .0012
    T0 = np.gradient(G.mean(0), axis=0); T0 = np.repeat((T0 / np.linalg.norm(T0, axis=1)[:, None])[None], n, 0).reshape(-1, 3)      # along the limb: `along` keeps a sleeve from sliding off it
    for it in range(steps):
        old = P.copy(); V *= .965; V[:, 1] -= 9.8 * dt; P = P + V * dt
        for _ in range(inner):
            for a, b, L0, w in C:
                d = P[b] - P[a]; l = np.linalg.norm(d, axis=1) + 1e-9; k = (l - L0) / l * .5 * w
                if w < .3: k = np.minimum(k, 0)                    # it bends, but never folds flat
                P[a] += d * k[:, None]; P[b] -= d * k[:, None]
            if sew is not None: mid = (P[sew[0]] + P[sew[1]]) / 2; P[sew[0]] = mid; P[sew[1]] = mid
            P += (P0 - P) * hold[:, None]
            if along: P -= T0 * (np.einsum('ij,ij->i', P - P0, T0) * along)[:, None]
            space.out(P, gap)
            if rock: P[:, 2] = np.maximum(P[:, 2], ROCK + gap)
        touch = space.out(P, gap)
        if touch.any(): w = (P - old)[touch]; P[touch] -= (w - space.n * np.einsum('ij,ij->i', w, space.n)[:, None]) * still      # wool on bone: it catches, it does not slip off
        low = P[:, 1] < floor; P[low, 1] = floor; P[low] -= (P - old)[low] * [.8, 0, .8]
        if rock: back = P[:, 2] < ROCK + gap; P[back, 2] = ROCK + gap; P[back] -= (P - old)[back] * [.5, .3, 0]
        V = (P - old) / dt; s = np.linalg.norm(V, axis=1); V *= np.minimum(1, .55 / (s + 1e-9))[:, None]
    space.out(P, gap)
    if sew is not None: mid = (P[sew[0]] + P[sew[1]]) / 2; P[sew[0]] = mid; P[sew[1]] = mid
    return P.reshape(n, m, 3)


def tears(n, m, seed, size=(7, 9)):
    """Weather over a sheet, about -1..1."""
    rs = np.random.default_rng(seed); f = lambda a, b: nd.zoom(rs.normal(size=(a, b)), (n / a, m / b), order=3, mode='nearest')[:n, :m]; q = f(*size) + .5 * f(size[0] * 2, size[1] * 2) + .25 * f(size[0] * 4, size[1] * 4); return q / (np.abs(q).max() + 1e-9)


def cloth(s, G, keep, mat, tone, budget, ring=False):
    """The fallen sheet as a piece: its creases, its threads (UV in metres), what is torn away."""
    n, m = G.shape[:2]
    if ring: G = np.concatenate([G, G[:1]], 0); keep = np.concatenate([keep, keep[:1]], 0); n += 1
    pad = lambda X: np.concatenate([X[-2:-1], X, X[1:2]], 0) if ring else X
    Q = pad(G); du = np.gradient(Q, axis=0); dv = np.gradient(Q, axis=1); N = np.cross(du, dv); N /= np.linalg.norm(N, axis=2)[..., None] + 1e-9
    soft = nd.gaussian_filter(Q, (2.4, 2.4, 0), mode='nearest'); out = np.einsum('ijk,ijk->ij', Q - soft, N)
    if ring: N, out = N[1:-1], out[1:-1]
    if s.outward(G, N) < 0: N, out = -N, -out
    ln = lambda X, ax: np.concatenate([np.zeros_like(np.take(X, [0], ax)[..., 0]), np.cumsum(np.linalg.norm(np.diff(X, axis=ax), axis=2), ax)], ax)
    u, v = np.median(ln(G, 0), 1)[:, None] * np.ones((1, m)), np.median(ln(G, 1), 0)[None] * np.ones((n, 1)); ids = np.arange(n * m).reshape(n, m); q = [ids[:-1, :-1], ids[1:, :-1], ids[1:, 1:], ids[:-1, 1:]]; I = np.concatenate([np.stack([q[k].ravel() for k in t], 1) for t in ((0, 1, 2), (0, 2, 3))])
    I = I[keep.ravel()[I].max(1) > -.05]; cav = np.clip(.72 + out * 55, .12, 1.)
    s.pieces.append((G.reshape(-1, 3), N.reshape(-1, 3), I, cav.ravel(), mat, tone, budget, np.stack([u, v], 2).reshape(-1, 2), keep.ravel()))


def sweep(line, radii, n, m, flat=1., up=(0, 1, .2), phase=0.):
    """A tube of cloth along a bent line: [n round, m along]."""
    R = spline([(*p, r) for p, r in zip(line, radii)], 200); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(R[:, :3], axis=0), axis=1))]; at = np.linspace(0, d[-1], m); R = np.stack([np.interp(at, d, R[:, i]) for i in range(4)], 1)
    T = np.gradient(R[:, :3], axis=0); T = nd.gaussian_filter1d(T, 2.5, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; U = A(up); a = np.arange(n) / n * 2 * np.pi + phase; G = np.zeros((n, m, 3))
    for j in range(m):
        U = unit(U - T[j] * (U @ T[j])); S = np.cross(T[j], U); G[:, j] = R[j, :3] + (np.cos(a)[:, None] * U + np.sin(a)[:, None] * S * flat) * R[j, 3]
    return G


class Dead(Body):
    def __init__(s, name, seed): super().__init__(name, seed); s.pieces = []; s.mid = A((0, .3, 0))
    def outward(s, G, N):
        c = G.mean(0, keepdims=True); return np.einsum('ijk,ijk->ij', G - c, N).sum()
    def raw(s, piece, mat, budget=0, tone=None):
        P, N, I, C = piece; s.pieces.append((P, N, I, C, mat, s.rng.uniform(.35, .85) if tone is None else tone, budget, np.zeros((len(P), 2)), np.ones(len(P)))); return P
    def rod(s, a, b, r, ends=1.45, mat=SKULL, sides=6, tone=None):
        """A small bone: a waist and two knuckles."""
        a, b = A(a), A(b); at = lambda t: tuple(a + (b - a) * t); w = r * ends; s.horn([(*at(-.02), r * .4), (*at(.03), w * .85), (*at(.12), w), (*at(.3), r), (*at(.65), r * .92), (*at(.88), w * .92), (*at(.97), w * .85), (*at(1.02), r * .4)], 9, sides, mat, tone=tone)
    def hand(s, wrist, fwd, up, side, size=1., bend=.3, spread=1.):
        """side: +1 the thumb is on +S. The fingers curl towards -up."""
        T = unit(fwd); S = unit(np.cross(up, T)) * side; U = np.cross(T, S) * side; w = A(wrist)
        for k in range(7): s.put(knob(), np.eye(3) * .0098 * size * s.rng.uniform(.85, 1.2), w + S * ((k % 4) - 1.5) * .0125 * size + T * (.006 + .014 * (k // 4)) * size + U * s.rng.uniform(-.003, .003), tone=.5, budget=60)
        for k in range(4):
            x = (1.5 - k) * .0165; a = w + (S * x * .85 + T * .026) * size; d = unit(T + S * x * 5.5 * spread + s.rng.normal(size=3) * .04); ln = (.066, .066, .061, .055)[k] * size; b = a + d * ln; s.rod(a, b, .0040 * size); c = bend * s.rng.uniform(.65, 1.35)
            for q, l in enumerate((A((.042, .047, .043, .034)) * size)[k] * A((1, .64, .46))):
                d = unit(d * np.cos(c) - U * np.sin(c)); U2 = unit(U * np.cos(c) + d * np.sin(c)); e = b + d * l; s.rod(b + d * .0015, e, (.0036, .0031, .0024)[q] * size, 1.4 if q < 2 else 1.2, tone=.55 - .1 * q); b = e; c = bend * s.rng.uniform(.6, 1.2) + (q == 0) * .12
        a = w + (S * .024 + T * .012) * size; d = unit(T * .75 + S * .75 - U * .35)
        for l, r in ((.044, .0045), (.032, .0040), (.025, .0030)): b = a + d * l * size; s.rod(a, b, r * size); a = b; d = unit(d + T * .28 - U * .12)


@lru_cache(None)
def knob(): P, N, I, C = sculpt([(Ball((0, 0, 0), (1, .8, 1.1)), .1)], .28, (-1.6,) * 3, (1.6,) * 3, False, lambda ax, F: noise(ax, .7, 5, 2) * .18); return P, N, I, np.full(len(P), .78)


# --- the skull, in metres: ear height at 0, the face towards +f -----------------------------------
@lru_cache(None)
def man_skull():
    p = [(Ball((0, .040, -.028), (.071, .064, .091)), .02), (Ball((0, .044, .026), (.055, .052, .052)), .03), (Ball((.034, .052, -.050), (.040, .044, .050)), .03), (Ball((0, .012, -.082), (.050, .042, .040)), .03),
         (Ball((0, -.012, .040), (.038, .044, .032)), .025), (Ball((.075, .004, .024), (.016, .030, .024)), .016, True), (Ball((.058, -.036, .014), (.018, .030, .030)), .016, True),
         (Rope([(0, .019, .076, .0085), (.020, .025, .079, .0090), (.040, .020, .068, .0082), (.0505, .004, .054, .0070)]), .010), (Rope([(.0505, .006, .054, .0066), (.0500, -.018, .052, .0085), (.036, -.033, .061, .0090), (.024, -.036, .066, .0080)]), .010),
         (Rope([(.048, -.021, .048, .0070), (.0635, -.022, .026, .0050), (.0680, -.019, .004, .0046), (.0610, -.012, -.014, .0060)]), .007), (Ball((.055, -.030, -.022), (.0105, .020, .013)), .010),
         (Ball((0, -.046, .050), (.027, .020, .030)), .012), (L([(0, .014, .079, .0085, .006, .006), (0, -.004, .087, .0070, .005, .006)]), .008),
         (Ball((.0235, -.003, .080), (.0185, .0160, .024)), .006, True), (Ball((.0205, -.004, .056), (.0120, .0125, .026)), .006, True),
         (Ball((.0045, -.031, .084), (.0080, .0105, .026)), .004, True), (Ball((0, -.018, .086), (.0062, .0125, .022)), .004, True), (Rope([(0, -.022, .066, .0012), (0, -.040, .072, .0014)]), .002),
         (Ball((0, -.066, .018), (.022, .024, .040)), .010, True), (Ball((0, -.052, -.035), (.040, .016, .040)), .015, True)]
    for a in np.radians(np.linspace(6, 78, 7)): p.append((Rope([(.0268 * np.sin(a), -.046, .046 + .0335 * np.cos(a), .0034), (.0262 * np.sin(a), -.060, .046 + .0330 * np.cos(a), .0040)]), .004))      # the roots show
    def r(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij'); seam = np.minimum(np.abs(Z - .012 + noise(ax, 90, 4, 2) * .004), np.abs(X + noise(ax, 90, 6, 2) * .003) + 9 * (Z > .0)) * (Y > .055) + 9 * (Y <= .055)
        hurt = np.sqrt((X + .046) ** 2 + (Y - .076) ** 2 + (Z - .006) ** 2) - .017 + noise(ax, 60, 8, 3) * .008; hole = np.maximum(-hurt * .9, 0)
        return noise(ax, 34, 3, 4) * .0016 + np.clip(.0022 - seam, 0, .0022) * .45 + np.where(hurt < 0, np.minimum(hole * 1.6, .016), 0)
    return sculpt(p, .0024, (-.004, -.075, -.130), (.086, .125, .104), relief=r, soft=.55)


@lru_cache(None)
def man_jaw():
    p = [(Rope([(.0575, -.014, -.006, .0055), (.0560, -.030, -.002, .0062), (.0530, -.052, .002, .0082), (.0490, -.072, .009, .0085)]), .008), (Rope([(.050, -.024, .022, .0030), (.0515, -.044, .016, .0055), (.049, -.062, .016, .0070)]), .010),
         (Rope([(.0490, -.070, .010, .0082), (.0385, -.079, .036, .0074), (.0240, -.086, .062, .0076), (.0100, -.090, .075, .0078), (0, -.090, .077, .0080)]), .008), (Rope([(.0420, -.066, .024, .0060), (.0300, -.070, .052, .0056), (.0150, -.073, .069, .0052), (0, -.074, .0735, .0050)]), .008), (Ball((.007, -.092, .080), (.011, .0065, .0060)), .006)]
    return sculpt(p, .0024, (-.004, -.108, -.022), (.074, .0, .096), relief=lambda ax, F: noise(ax, 40, 9, 3) * .0012, soft=.5)


def teeth_of(s, at, M, lower, budget=0):
    gone = (2, 9, 12) if lower else (4, 11); B = np.linspace(-80, 80, 13 if lower else 14)
    for i, a in enumerate(np.radians(B)):
        if i in gone: continue
        rx, rf = (.0238, .0305) if lower else (.0255, .0330); back = abs(np.degrees(a)) > 48; x, f = rx * np.sin(a), (.0445 if lower else .046) + rf * np.cos(a); y0, y1 = (-.0755, -.0635) if lower else (-.058, -.0705); y1 += s.rng.uniform(-.0008, .0008)
        w = .0043 if back else (.0030 if lower else .0037); d = A((np.sin(a), 0, np.cos(a))); c = [A((x, y, f)) for y in (y0, y0 * .55 + y1 * .45, y1)]; c[2] = c[2] - d * (.0004 if back else .0014)
        P, N, I, l = tube([(*c[0], w * .75), (*c[1], w), (*(c[1] * .3 + c[2] * .7), w * .98), (*c[2], w * .72)], 7, 7, up=tuple(d), flat=1. if back else .72); s.raw((at + P @ M.T, N @ M.T, I, np.where(l > .4, .95, .40)), SKULL, budget, .93 - .22 * s.rng.random())


def boot(s, ankle, toe_dir, side, up=(0, 1, 0)):
    """Old boots: the foot in them is bones, so the shaft has caved in and the sole has come away at the toe."""
    p = [(L([(0, .034, -.070, .032, .034, .030), (0, .036, -.02, .034, .040, .030), (0, .034, .06, .040, .030, .026), (0, .028, .125, .041, .022, .022), (0, .022, .170, .028, .014, .014)]), .012), (Rope([(0, .05, -.035, .036), (.003, .11, -.036, .036), (-.004, .165, -.040, .042), (0, .205, -.045, .047)]), .022),
         (Rope([(0, .125, -.036, .026), (0, .24, -.046, .038)]), .006, True), (L([(0, .004, -.090, .031, .007, .007), (0, .004, .0, .031, .006, .006), (0, .005, .09, .044, .006, .006), (0, .011, .185, .026, .005, .005)]), .003), (Slab((0, .006, -.070), (.030, .014, .030), .008), .003),
         (L([(0, .0165, .10, .06, .0035, .0035), (0, .021, .20, .06, .0035, .0035)]), .002, True), (Ball((.030, .062, .115), (.012, .018, .024)), .006, True)]
    for k in range(4): p.append((Rope([(-.022, .078 + k * .014, .030 - k * .010, .0030), (0, .083 + k * .014, .038 - k * .010, .0032), (.022, .078 + k * .014, .030 - k * .010, .0030)]), .002))
    def r(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing='ij'); return np.sin(Y * 150 + noise(ax, 16, 3, 2) * 5) * .0030 * np.exp(-((Y - .11) / .05) ** 2) + np.sin(Z * 230 + noise(ax, 18, 5, 2) * 4) * .0014 * np.exp(-((Z - .075) / .025) ** 2) * (Y > .03) + noise(ax, 26, 7, 3) * .0036
    s.put(sculpt(p, .0052, (-.075, -.02, -.125), (.075, .25, .225), False, r, .5), basis(toe_dir, up) * [side, 1, 1], ankle, LEATHER, 2300, tone=.5)


def sitter():
    s = Dead("sitter", 41); X = Space((-.62, -.06, -.42), (.62, 1.02, 1.0)); hard = lambda *sh: [X.add(q) for q in sh]
    # --- who it was
    spine = [(0, .11, -.10, .058, 0), (0, .24, -.165, .056, 0), (.005, .41, -.185, .050, 0), (.02, .55, -.150, .042, 0)]; fr = s.spine(spine, 15); s.bones(fr, lambda t: "lumb" if t < .35 else "thor", .6, budget=90)
    neck = s.spine([(.02, .555, -.148, .036, 0), (.032, .605, -.118, .034, 0), (.045, .645, -.095, .034, 0)], 5); s.bones(neck, "neck", budget=90); s.put(pelvis(), basis((0, -.75, .5), (0, .5, .75)) * .30, (0, .11, -.07), budget=500)
    cage = fr[5:15]; form = lambda t: .58 + .42 * np.sin(np.pi * min(t * .85 + .10, 1.)) if t < .8 else .80 - (t - .8) * 1.5; W, H = .150, .125
    for i, f in enumerate(cage):
        q = form(i / 9)
        for sd in (-1, 1):
            C = s.ribline(f, sd, W * q, H * q, -14, 12, 1. if i > 1 else .62); s.ribbon(C, f[1][:, 2], .0085, False, .5, SKULL); X.add(Rope([(*c, .0085) for c in np.r_[C[::2], C[-1:]]], 14))
    hard(Rope([(*r[:3], .032) for r in spine], 12), Rope([(.02, .55, -.15, .03), (.045, .65, -.095, .028)], 4), Ball((0, .12, -.07), (.115, .075, .075)))
    hips, knees, ankles = [(-.085, .10, -.03), (.085, .10, -.03)], [(-.125, .425, .245), (.185, .275, .345)], [(-.110, .095, .435), (.235, .090, .690)]; toes = [(-.12, .02, 1), (.42, .10, 1)]
    for h, k, a in zip(hips, knees, ankles):
        s.bone(h, k, "thigh", .60, budget=300); s.bone(k, a, "shin", .62, budget=260); s.put(knob(), np.eye(3) * .021, A(k) + (0, .016, .026), tone=.6, budget=90); hard(Rope([(*h, .030), (*(A(h) * .5 + A(k) * .5), .019), (*k, .033)]), Rope([(*k, .031), (*(A(k) * .5 + A(a) * .5), .019), (*a, .026)]))
    sho, elb, wri = [(-.178, .478, -.140), (.188, .470, -.135)], [(-.262, .245, .010), (.285, .235, .005)], [(-.315, .052, .165), (.200, .318, .195)]
    for q, (a, b, c) in enumerate(zip(sho, elb, wri)):
        s.bone(a, b, "thigh", .52, budget=200); off = A((.010, .004, .006)) * (1 if q else -1); s.bone(A(b) + off, A(c) + off, "toe", .42, budget=140); s.bone(A(b) - off, A(c) - off, "shin", .36, budget=140); s.bone((.02 + .02 * (q * 2 - 1), .535, -.075), A(a) + (0, .025, .012), "toe", .36, budget=110)
        s.put(blade(), basis((.25 * (q * 2 - 1), 1, .05), (q * 2 - 1, 0, -.5)) * .15, A(a) + (-.055 * (q * 2 - 1), -.075, -.035), budget=160); hard(Rope([(*a, .034), (*b, .024), (*c, .016)], 9), Rope([(.02, .54, -.09, .010), (*(A(a) + (0, .022, .01)), .017)], 4))
    s.hand(wri[1], (-.42, -.12, 1), (-.25, 1, .1), -1, 1.05, .30, .8); s.hand(wri[0], (-.22, -.10, 1), (.18, -1, .05), -1, 1.05, .42, 1.2)
    at = A((.052, .742, -.062)); M = basis((-.16, -.40, 1), (.24, 1, .34)) * 1.05; s.put(man_skull(), M, at, budget=6200, tone=.74, mat=SKULL)
    hinge = A((0, -.014, -.006)); J = turn((1, 0, 0), 15) @ turn((0, 1, 0), 4); JM, JA = M @ J, at + M @ (hinge - J @ hinge + A((.002, -.002, -.001))); s.put(man_jaw(), JM, JA, budget=1900, tone=.66, mat=SKULL); teeth_of(s, at, M, False); teeth_of(s, JA, JM, True)
    B = A((.0, .043, -.027)); X.add(Ball(at + M @ B, (.083, .080, .104), -.36)); X.add(Ball(at + M @ A((0, -.03, .045)), (.045, .050, .040), -.36))
    # --- what they wore, from the skin out
    boot(s, A(ankles[0]) - A((0, .078, 0)) * 1. + (0, -.012, .036), toes[0], 1); boot(s, A(ankles[1]) - (0, .078, 0) + (.012, -.010, .030), toes[1], -1, (.45, 1, .0))
    for a, t in zip(ankles, toes): hard(Rope([(a[0], .10, a[2], .045), (a[0], .215, a[2] - .015, .046)], 4))
    for q, (h, k, a) in enumerate(zip(hips, knees, ankles)):
        h, k, a = map(A, (h, k, a)); G = sweep([h - (k - h) * .10, h * .6 + k * .4, k + (0, .008, .008), k * .5 + a * .5, a * .92 + k * .08], [.098, .086, .072, .068, .062], 40, 64, phase=.4); pin = np.zeros((40, 64)); pin[:, :4] = .5; pin[:, -2:] = .3; G = fall(G, X, True, pin, gap=.005, slack=1.0, seed=3 + q, steps=130, stiff=.8, rock=False, along=.12); K = tears(40, 64, 5 + q) * .55 + .62; v = np.linspace(0, 1, 64)[None]; K = K - 2.6 * np.maximum(v - .90, 0) / .10 * .8
        if q == 0:                                                 # through at the knee, the bone looks out
            d = np.linalg.norm(G - (k + (0, .035, .035)), axis=2); K = np.minimum(K, (d - .040) * 14 + tears(40, 64, 9) * .35)
        cloth(s, G, K, TROUSERS, .5, 3000, True); X.layer(G.reshape(-1, 3), .004)
    for q, (a, b, c) in enumerate(zip(sho, elb, wri)):
        a, b, c = map(A, (a, b, c)); G = sweep([a + (-.02 * (q * 2 - 1), .02, 0), a * .5 + b * .5, b, b * .45 + c * .55, b * .10 + c * .90], [.078, .070, .064, .058, .060], 36, 46); pin = np.zeros((36, 46)); pin[:, 0] = .6; G = fall(G, X, True, pin, .006, seed=11 + q, steps=120, stiff=.8, along=.10); K = tears(36, 46, 15 + q) * .6 + .60; v = np.linspace(0, 1, 46)[None]; K = K - 2. * np.maximum(v - .84, 0) / .16
        cloth(s, G, K, COAT, .42, 1900, True); X.layer(G.reshape(-1, 3), .004)
    n, m = 84, 52; rows = [(.02, .575, -.125, .062, .058), (.018, .545, -.135, .105, .085), (.012, .49, -.130, .190, .130), (0, .38, -.105, .205, .158), (0, .27, -.075, .205, .165), (0, .175, -.045, .215, .175), (0, .105, -.02, .235, .195)]; R = spline(rows, m); a = np.linspace(0, 2 * np.pi, n, endpoint=False) + np.pi / 2
    G = np.stack([R[:, 0][None] + np.cos(a)[:, None] * R[:, 3][None], np.repeat(R[:, 1][None], n, 0), R[:, 2][None] + np.sin(a)[:, None] * R[:, 4][None]], 2); pin = np.zeros((n, m)); pin[:, :2] = .5; G = fall(G, X, True, pin, .008, seed=21, steps=150, stiff=.9); v = np.linspace(0, 1, m)[None]; th = np.minimum(a - np.pi / 2, 2.5 * np.pi - a)[:, None]
    K = tears(n, m, 23, (9, 7)) * .66 + .58 - 1.7 * np.maximum(v - .86, 0) / .14; cut = np.abs(np.where(th > np.pi, th - 2 * np.pi, th)) * .19 - .006 - .048 * np.clip((v - .10) / .55, 0, 1) * np.clip((1.05 - v) * 3, 0, 1); K = np.minimum(K, cut * 26 + tears(n, m, 27, (16, 12)) * .5); c = A((-.085, .375, .03)); K = np.minimum(K, (np.linalg.norm(G - c, axis=2) - .055) * 13 + tears(n, m, 25, (12, 10)) * .5)
    cloth(s, G, K, COAT, .55, 5200, True); X.layer(G.reshape(-1, 3), .004)
    # --- the cloak and its hood: one cloth, sewn along the crown
    n, m = 97, 92; cx, cf = at[0], at[2]
    #        x    y     f     half across  back   front  how far round (deg)
    rows = [(cx, .872, cf - .01, .004, .135, .118, 178), (cx, .868, cf - .01, .055, .148, .118, 150), (cx, .828, cf - .015, .105, .165, .118, 128), (cx, .755, cf - .02, .122, .170, .112, 122), (cx, .675, cf - .035, .118, .150, .110, 128), (.030, .600, -.120, .135, .135, .135, 150), (.012, .545, -.120, .215, .140, .150, 152), (.0, .455, -.105, .290, .155, .175, 134), (.0, .32, -.085, .345, .175, .210, 118), (.0, .17, -.06, .395, .200, .25, 112), (.0, .03, -.03, .450, .23, .29, 108)]
    R = spline(rows, 260); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(R[:, [1, 3]], axis=0), axis=1) + .0004)]; at_v = np.linspace(0, d[-1], m); R = np.stack([np.interp(at_v, d, R[:, i]) for i in range(7)], 1); u = np.linspace(-1, 1, n)[:, None]; th = u * np.radians(R[:, 6])[None]
    G = np.stack([R[:, 0] + np.sin(th) * R[:, 3], np.repeat(R[:, 1][None], n, 0), R[:, 2] - np.where(np.cos(th) > 0, np.cos(th) * R[:, 4], np.cos(th) * R[:, 5])], 2); wave = np.linspace(0, 1, m)[None]; G += np.stack([np.sin(th) * 1., 0 * th, -np.cos(th)], 2) * (np.sin(th * 13 + 1.1) * .024 * np.clip((wave - .42) * 3, 0, 1))[..., None]
    pin = np.zeros((n, m)); y = R[:, 1]; neck_row = int(np.argmin(np.abs(y - .575))); pin[:3, neck_row - 1:neck_row + 2] = .7; pin[-3:, neck_row - 1:neck_row + 2] = .7; pin[:, :2] = np.where(G[:, :2, 2] > cf - .05, .25, .0); pin[:4, 6:16] = .02; pin[-4:, 6:16] = .02
    ids = np.arange(n * m).reshape(n, m); half = n // 2; sew = (ids[:half, 0], ids[::-1][:half, 0]); G = fall(G, X, False, pin, .010, 1.02, 190, 31, .9, sew=sew, still=.9)
    K = tears(n, m, 33, (9, 9)) * .80 + .56; v = np.linspace(0, 1, m)[None]; K = K - 1.9 * np.maximum(v - .88, 0) / .12 * (1 + .8 * tears(n, m, 35, (24, 3))); K = np.minimum(K, (1 - np.abs(u)) * n * .16 + .10 + tears(n, m, 37, (8, 16)) * .45)
    c = A((-.27, .43, .0)); K = np.minimum(K, (np.linalg.norm(G - c, axis=2) - .040) * 12 + tears(n, m, 39, (12, 10)) * .55); K[:, :26] = np.maximum(K[:, :26], .12 + .3 * (1 - np.abs(u)))
    cloth(s, G, K, CLOAK, .5, 9000); X.layer(G.reshape(-1, 3), .004); P = G[1, neck_row]; Q = G[-2, neck_row]
    s.horn([(*(P + (0, 0, .004)), .006), (*((P + Q) / 2 + (0, -.012, .010)), .006), (*(Q + (0, 0, .004)), .006)], 9, 6, LEATHER); s.put(sculpt([(Ball((0, 0, 0), (1, 1, .3)), .1), (Ball((0, 0, .3), (.6, .6, .25)), .1, True)], .16, (-1.4, -1.4, -.8), (1.4, 1.4, .8), False), np.eye(3) * .013, P + (0, -.002, .012), METAL, 160, tone=.6)
    drift(s, X, (-.62, -.40), (.66, .92), 41, lambda x, f: .060 * np.exp(-(((x) / .40) ** 2 + ((f - .02) / .30) ** 2) ** 1.5) + .030 * np.exp(-((x + .11) / .16) ** 2 - ((f - .47) / .2) ** 2) + .034 * np.exp(-((x - .26) / .17) ** 2 - ((f - .72) / .2) ** 2))
    return s


def drift(s, X, lo, hi, seed, heap):
    """What the years have blown up against it: snow, sand or leaves, whatever the land has."""
    n, m = 58, 58; x, f = np.meshgrid(np.linspace(lo[0], hi[0], n), np.linspace(lo[1], hi[1], m), indexing='ij'); h = heap(x, f); h = h * (1 + .5 * tears(n, m, seed, (8, 8))) + .006 * tears(n, m, seed + 1, (14, 14)); e = np.minimum.reduce([x - lo[0], hi[0] - x, f - lo[1], hi[1] - f]); h = h - .012 - .06 * np.clip(1 - e / .16, 0, 1) ** 2
    G = np.stack([x, h, f], 2); N = np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0)); N /= np.linalg.norm(N, axis=2)[..., None]; N = N * np.sign(N[..., 1:2]); ids = np.arange(n * m).reshape(n, m); q = [ids[:-1, :-1], ids[1:, :-1], ids[1:, 1:], ids[:-1, 1:]]; I = np.concatenate([np.stack([q[k].ravel() for k in t], 1) for t in ((0, 1, 2), (0, 2, 3))]); I = I[h.ravel()[I].max(1) > -.055]
    s.pieces.append((G.reshape(-1, 3), N.reshape(-1, 3), I, np.full(n * m, .9), DRIFT, .5, 1500, np.stack([x, f], 2).reshape(-1, 2), np.clip((h + .006) / .016, -1, 1).ravel()))


# --- the pack ----------------------------------------------------------------------------------------
def pack():
    """Canvas sagging over what is still in it, its flap half open, a blanket strapped on top. Its front is +f."""
    s = Dead("sitter_pack", 61); X = Space((-.40, -.06, -.32), (.40, .72, .40), .007); hard = lambda *q: [X.add(k) for k in q]
    hard(Slab((-.045, .085, .0), (.095, .075, .070), .02), Ball((.095, .095, .015), (.065, .085, .070)), Ball((-.01, .225, .0), (.120, .080, .072)), Slab((.045, .335, -.01), (.060, .070, .050), .02), Ball((-.075, .325, .0), (.050, .065, .050)), Ball((0, .405, -.01), (.120, .062, .078)))
    n, m = 88, 66; rows = [(.0, .012, 0, .02, .02), (0, .006, 0, .11, .075), (0, .012, 0, .172, .112), (0, .06, 0, .192, .128), (0, .20, .0, .196, .130), (0, .34, .0, .186, .120), (0, .435, -.005, .160, .100), (.004, .475, -.01, .110, .066), (.006, .500, -.012, .085, .050), (.006, .530, -.014, .120, .070)]
    R = spline(rows, 300); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(R[:, [1, 3]], axis=0), axis=1) + 1e-5)]; at = np.linspace(0, d[-1], m); R = np.stack([np.interp(at, d, R[:, i]) for i in range(5)], 1); a = np.arange(n) / n * 2 * np.pi; ex = lambda c: np.sign(c) * np.abs(c) ** .72
    G = np.stack([R[:, 0] + ex(np.cos(a))[:, None] * R[:, 3], np.repeat(R[:, 1][None], n, 0), R[:, 2] + ex(np.sin(a))[:, None] * R[:, 4]], 2); pin = np.zeros((n, m)); pin[:, R[:, 1] > .47] = .012; pin[a > np.pi, :] = np.maximum(pin[a > np.pi, :], (.02 * (R[:, 1] > .40))[None]); G = fall(G, X, True, pin, .006, 1.03, 130, 5, 1.4, rock=False)
    K = tears(n, m, 7, (10, 8)) * .5 + .72; c = A((.135, .115, .10)); K = np.minimum(K, (np.linalg.norm(G - c, axis=2) - .030) * 16 + tears(n, m, 9, (14, 12)) * .5); K[:, -3:] -= .5; cloth(s, G, K, CANVAS, .5, 5200, True); X.layer(G.reshape(-1, 3), .004)
    n, m = 52, 58; x = np.linspace(-.165, .165, n)[:, None]; L0 = spline([(0, .440, -.125), (0, .520, -.110), (0, .560, -.02), (0, .545, .09), (0, .47, .165), (0, .33, .185), (0, .245, .185)], m); G = np.stack([np.repeat(x, m, 1) * (1 + .06 * np.linspace(0, 1, m)), np.repeat(L0[:, 1][None], n, 0), np.repeat(L0[:, 2][None], n, 0)], 2); pin = np.zeros((n, m)); pin[:, :3] = .8; G = fall(G, X, False, pin, .007, 1.02, 130, 15, 1.4, rock=False)
    u, v = np.linspace(-1, 1, n)[:, None], np.linspace(0, 1, m)[None]; K = np.minimum(tears(n, m, 17, (8, 9)) * .5 + .75, np.minimum((1 - np.abs(u)) * 5, (1 - v) * 8) + .12 + tears(n, m, 19, (14, 14)) * .4); K = np.minimum(K, (np.hypot(u - 1, (v - 1) * 1.2) - .30) * 3 + tears(n, m, 18, (12, 12)) * .3); cloth(s, G, K, CANVAS, .66, 3000); X.layer(G.reshape(-1, 3), .004); X.ready()
    def lie(pts, w, k=40, gap=.006, mat=LEATHER, t=.0032):
        """A strap laid on the cloth."""
        C = spline(pts, k)
        for _ in range(3): X.out(C, gap)
        C = nd.gaussian_filter1d(C, 1.0, axis=0, mode='nearest'); X.out(C, gap); q = ((C - X.lo) / X.h).T; Nn = np.stack([nd.map_coordinates(g, q, order=1, mode='nearest') for g in X.G], 1); Nn = nd.gaussian_filter1d(Nn, 2, axis=0); Nn /= np.linalg.norm(Nn, axis=1)[:, None] + 1e-9; T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; S = np.cross(T, Nn); S /= np.linalg.norm(S, axis=1)[:, None]; P, N, I = [], [], []
        for i in range(k):
            for a, b, nn in ((-1, 0, -S[i]), (-.86, 1, Nn[i]), (.86, 1, Nn[i]), (1, 0, S[i]), (0, -1, -Nn[i])): P.append(C[i] + S[i] * a * w + Nn[i] * b * t); N.append(nn)
        for i in range(k - 1):
            for j in range(5): a, b = i * 5 + j, i * 5 + (j + 1) % 5; I += [[a, b, a + 5], [b, b + 5, a + 5]]
        s.raw((A(P), A(N), np.array(I), np.tile([.6, .9, .9, .6, .3], k)), mat, 0, .5); return C, Nn, T, S
    for sd in (-1, 1):
        C, Nn, T, S = lie([(sd * .088, .50, .09), (sd * .092, .43, .165), (sd * .090, .33, .185), (sd * .094, .22, .180), (sd * (.090 if sd < 0 else .125), .15, .170)], .012); i = 24; c = C[i] + Nn[i] * .0085; r = [c + S[i] * x * .019 + T[i] * y * .015 for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]
        s.horn([(*(p * (1 - t) + q * t), .0026) for p, q in zip(r[:-1], r[1:]) for t in (.08, .5, .92)] + [(*(r[0] * .92 + r[1] * .08), .0026)], 26, 6, METAL)
        s.horn([(*r[0], .002), (*((r[1] + r[2]) / 2 + Nn[i] * .003), .002)], 3, 5, METAL)
        side = [(sd * .10, .43, -.125), (sd * .155, .34, -.150), (sd * .200, .17, -.135), (sd * .235, .025, -.075), (sd * .262, .010, .03), (sd * .235, .010, .13), (sd * .17, .012, .20)]; lie(side, .019, 50, .004, LEATHER, .0045)
    # the blanket, rolled and strapped on top, sagging at its ends
    def roll(ax, F):
        X_, Y, Z = np.meshgrid(*ax, indexing='ij'); r, t = np.hypot(Y, Z), np.arctan2(Y, Z); end = np.abs(X_) > .205; coil = np.abs(np.mod(r / .0165 - t / 6.2832, 1) - .5); return np.where(end, np.clip(coil - .30, 0, .2) * .05, 0) + noise(ax, 14, 3, 3, (.4, 1, 1)) * .009 - np.clip(.004 - np.abs(np.sin(t * .5 - .9)) * .05, 0, .004)
    s.put(sculpt([(L([(0, 0, -.056, .225, .030, .030), (0, 0, 0, .225, .058, .055), (0, 0, .056, .225, .030, .030)]), .01), (Rope([(-.225, 0, 0, .057), (-.08, .004, 0, .060), (.09, .004, 0, .060), (.225, 0, 0, .057)]), .01), (Slab((.29, 0, 0), (.06, .1, .1), .01), .004, True), (Slab((-.29, 0, 0), (.06, .1, .1), .01), .004, True)], .0062, (-.27, -.09, -.10), (.27, .09, .10), False, roll, .5), turn((0, 0, 1), -4), (.004, .530, -.035), CLOAK, 2300, tone=.8)
    for sd in (-1, 1): s.horn([(sd * .10 + .004, .530 - sd * .007 + np.cos(t) * .0625, -.035 + np.sin(t) * .0625, .0048) for t in np.linspace(0, 6.2832, 13)], 26, 6, LEATHER, flat=1.)
    drift(s, X, (-.40, -.32), (.40, .40), 71, lambda x, f: .050 * np.exp(-((x / .27) ** 2 + (f / .22) ** 2) ** 2))
    return s


def loose_skull():
    """Only a skull, its jaw long gone, for every place one lies about (TownWares.skull). Rests on teeth and occiput."""
    s = Dead("loose_skull", 81); M = basis((0, .20, 1)) * .88; at = A((0, .052, -.006)); P, N, I, C = man_skull(); x, y, f = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    dark = (((x - .0225) / .0168) ** 2 + ((y + .0035) / .0142) ** 2 < 1) & (f < .064 - x * .25) & (f > .0) | ((x / .0078) ** 2 + ((y + .025) / .0165) ** 2 < 1) & (f < .076) & (f > .0)      # no light in the sockets
    s.put((P, N, I, np.where(dark, 0., 1.)), M, at, budget=2200, tone=.7, mat=SKULL); teeth_of(s, at, M, False, 30); return s


ALL = {"sitter": sitter, "sitter_pack": pack, "loose_skull": loose_skull}

if __name__ == "__main__":
    for n in sys.argv[2:] or list(ALL):
        b = ALL[n](); head, blob = [], []
        for P, N, I, C, mat, tone, budget, UV, keep in b.pieces:
            P, N, I = P * [1, 1, -1], N * [1, 1, -1], np.asarray(I); p, q, r = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
            g = np.einsum('ij,ij->i', np.cross(q - p, r - p), N[I[:, 0]] + N[I[:, 1]] + N[I[:, 2]]); I = np.where((g > 0)[:, None], I[:, ::-1], I)
            blob += [np.asarray(x, '<f4').tobytes() for x in (P, N, C, UV, np.clip(keep * .5 + .5, 0, 1))] + [np.asarray(I, '<i4').tobytes()]; head.append([len(P), len(I), mat, round(float(tone), 3), budget])
        Q = np.concatenate([i[0] for i in b.pieces]); j = json.dumps({"name": n, "pieces": head}).encode(); open(f"{sys.argv[1]}/{n}.bin", 'wb').write(len(j).to_bytes(4, 'little') + j + b''.join(blob)); print(n, len(head), "pieces", Q.min(0).round(2), Q.max(0).round(2), flush=True)
