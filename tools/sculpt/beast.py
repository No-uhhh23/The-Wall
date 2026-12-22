"""Monsters on the sculptor: one closed skin per animal, painted and weighted.

Beast adds to sculpt.Animal: paint (every volume brings its colour and what it
is made of), hard parts (horn, claw, tooth, crystal, plate, feather, hair),
and the file for bake_mob.gd. Recipes: beasts_*.py. Bake: bake_mobs.sh.

Space as in sculpt.py: x right, y up, f forward, metres at size 1, feet on 0.
"""
import re, json
from sculpt import *
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SKIN, FUR, SCALE, CHITIN, STONE, BARK, HORN, METAL, SLIME = range(9)
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
V3 = lambda *a: A(a)
unit = lambda v: A(v) / (np.linalg.norm(v) + 1e-9)
MIR = A([-1, 1, 1])


def catalog():
    """MobCatalog.MOBS as Python (it is plain data)."""
    t = (ROOT / "scripts/mobs/mob_catalog.gd").read_text()
    t = t[t.index("const MOBS := {") + 14:]
    t = re.sub(r"#[^\n\"]*\n", "\n", t)
    d = 0
    for i, c in enumerate(t):
        d += (c == "{") - (c == "}")
        if c == "}" and d == 0: break
    t = t[:i + 1].replace("&\"", "\"").replace("true", "True").replace("false", "False")
    t = re.sub(r"(Color|Vector3|Vector2)\(", "(", t)
    return eval(t, {"__builtins__": {}, "INF": 9e9, "PI": 3.14159})


def mix(a, b, t): return A(a) * (1 - t) + A(b) * t
def dark(c, k): return A(c)[:3] * (1 - k)
def light(c, k): return A(c)[:3] + (1 - A(c)[:3]) * k


class Rock:
    """A boulder: a lump cut by random flat faces."""
    def __init__(s, c, r, rng, n=16, soft=.012):
        s.c, s.r, s.soft = A(c), A(r), soft
        s.n = rng.normal(size=(n, 3)); s.n /= np.linalg.norm(s.n, axis=1)[:, None]
        s.d = rng.uniform(.74, .98, n); m = max(r); s.lo, s.hi = s.c - m, s.c + m

    def __call__(s, p):
        q = (p - s.c) / s.r
        d = np.maximum((q @ s.n.T - s.d).max(1), np.linalg.norm(q, axis=1) - 1)
        return d * s.r.min()


class Crag(Rock):
    """A block broken off a cliff: few faces, cut deep, hard corners.
    beds > 0: laid down in beds that many to the metre, the soft ones worn back."""
    def __init__(s, c, r, rng, n=11, beds=0., worn=.055):
        super().__init__(c, r, rng, n); s.beds, s.worn = beds, worn; s.ph = rng.uniform(0, 6.28, 3)
        s.n[0] = [.15, .97, .1]; s.n[1] = [-.1, -.98, .12]              # it always has a top and a bottom
        s.n[2:] = s.n[2:] * [1, .55, 1]; s.n /= np.linalg.norm(s.n, axis=1)[:, None]; s.d = rng.uniform(.62, .90, n)
        s.lo, s.hi = s.c - max(r) * 1.15, s.c + max(r) * 1.15

    def __call__(s, p):
        q = (p - s.c) / s.r; d = np.maximum((q @ s.n.T - s.d).max(1), np.linalg.norm(q, axis=1) - 1.14) * s.r.min()
        if s.beds:
            y = p[:, 1] * s.beds + .22 * np.sin(p[:, 0] * 5 + s.ph[0]) + .22 * np.sin(p[:, 2] * 6 + s.ph[1]); k = np.floor(y); f = y - k
            soft = .5 + .5 * np.sin(k * 12.9898 + 1.); d = d + s.worn * soft * np.clip(np.minimum(f, 1 - f) * 7, 0, 1)
        return d


class Slab:
    """A rounded block: centre, half sizes, turn (3x3 rows = its own axes), edge radius."""
    def __init__(s, c, h, R=np.eye(3), e=.01):
        s.c, s.h, s.R, s.e = A(c), A(h) - e, A(R), e; m = np.linalg.norm(h); s.lo, s.hi = s.c - m, s.c + m

    def __call__(s, p):
        q = np.abs((p - s.c) @ s.R.T) - s.h
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - s.e


class Chain:
    """Beads run together: rows of x, y, f, radius. For lips and brows, which cross the body (a Loft can't)."""
    def __init__(s, rows, squash=1.): R = spline(rows, len(rows) * 4); s.C, s.r, s.q = R[:, :3], R[:, 3], A([1, 1 / squash, 1]); m = s.r.max() * max(squash, 1); s.lo, s.hi = s.C.min(0) - m, s.C.max(0) + m

    def __call__(s, p):
        best = np.full(len(p), 9.)
        for a, b, ra, rb in zip(s.C[:-1], s.C[1:], s.r[:-1], s.r[1:]):
            ab = b - a; t = np.clip((p - a) @ ab / (ab @ ab), 0, 1); best = np.minimum(best, np.linalg.norm((p - a - t[:, None] * ab) * s.q, axis=1) - (ra + (rb - ra) * t))
        return best


def turn(yaw=0, pitch=0, roll=0):
    """Rows = the axes of a block turned nose-up by pitch, to its right by yaw, tilted by roll."""
    cy, sy, cp, sp, cr, sr = np.cos(yaw), np.sin(yaw), np.cos(pitch), np.sin(pitch), np.cos(roll), np.sin(roll)
    f = V3(sy * cp, sp, cy * cp); r = V3(cy, 0, -sy); u = np.cross(f, r)
    return A([r * cr + u * sr, u * cr - r * sr, f])


class Beast(Animal):
    def __init__(s, name, d):
        super().__init__(name); s.d = d; s.sh = d["shape"]; s.f = d.get("features", []); s.c = {k: A(v)[:3] for k, v in d["colors"].items()}
        s.paints = []; s.solid = {}; s.legs = []; s.soft = .03; s.fine = ("head", "jaw"); s.marks = []
        s.rng = np.random.default_rng(abs(hash_(name)) % 2 ** 31); s.meta = {"plan": d["plan"]}
        s.col, s.kind, s.crack, s.limb = s.c["skin"], FUR, 0., 0.

    # -- soft volumes ---------------------------------------------------------
    def use(s, col=None, kind=None, crack=None, limb=None):
        if col is not None: s.col = A(col)[:3]
        if kind is not None: s.kind = kind
        if crack is not None: s.crack = crack
        if limb is not None: s.limb = limb

    def add(s, bone, shape, k=.04, mirror=True, cut=False, floor=False):
        super().add(bone, shape, k, mirror, cut, floor); s.paints.append((s.col, s.kind, s.crack, s.limb))

    # -- hard parts: straight into triangles ----------------------------------
    def mesh(s, P, N, I, bones, col, kind=HORN, along=None, surf="extra", crack=0., mirror=False, open_=1., cols=None):
        """bones: name, {name: w}, or fn(vertex index) -> {name: w}. '*' + mirror makes both sides."""
        for side in (("r", 1), ("l", -1)) if mirror else ((None, 1),):
            p, n = A(P).copy(), A(N).copy()
            if side[1] < 0: p *= MIR; n *= MIR
            fix = lambda b: b.replace("*", side[0]) if side[0] else b
            bb = bones if callable(bones) else (lambda i, b=bones: b if isinstance(b, dict) else {b: 1})
            C = np.tile(A(col)[:3], (len(p), 1)) if cols is None else A(cols)
            s.solid.setdefault(surf, []).append(dict(P=p, N=n, I=np.array(I), C=C, code=np.full(len(p), kind * 16 + round(crack * 15)),
                along=np.zeros(len(p)) if along is None else A(along), open=np.broadcast_to(A(open_), (len(p),)), B=[{fix(k): v for k, v in bb(i).items()} for i in range(len(p))]))

    def tube(s, rows, bones, col, tip=None, kind=HORN, sides=7, n=10, flat=1., up=(0, 1, 0), ridge=0., **kw):
        P, N, I, L = tube(rows, sides=sides, n=n, up=up, flat=flat)
        C = spline(A(rows)[:, :3], n); ln = np.linalg.norm(np.diff(C, axis=0), axis=1).sum()
        ring = np.repeat(np.arange(n), sides)
        if ridge: P = C[ring] + (P - C[ring]) * (1 + ridge * (ring % 2))[:, None]
        c = A(col)[:3] * (1 - L)[:, None] + (A(tip)[:3] if tip is not None else A(col)[:3]) * L[:, None]
        if ridge: c = c * (1 - .22 * ((ring + 1) % 2))[:, None]
        s.mesh(P, N, I, bones, col, kind, along=L * ln, cols=c, **kw)

    def spike(s, at, d, r, ln, bones, col, tip=None, bend=(0, 0, 0), sides=5, n=5, **kw):
        at, d, b = A(at), unit(d), A(bend)
        s.tube([tuple(at - d * r * .4) + (r,), tuple(at + d * ln * .5 + b * .25) + (r * .68,), tuple(at + d * ln + b) + (.0008,)], bones, col, tip if tip is not None else light(col, .25), sides=sides, n=n,
               up=(0, 1, 0) if abs(d[1]) < .9 else (0, 0, 1), **kw)

    def crystal(s, at, d, r, ln, bones, col, tip=None, sides=5, **kw):
        """A flat-faced shard with a slanted point."""
        at, d = A(at), unit(d); x = unit(np.cross(d, [.3, .2, .9])); y = np.cross(d, x); P, N, I, C = [], [], [], []
        off = s.rng.uniform(0, 6); tp = at + d * ln + x * s.rng.uniform(-.4, .4) * r + y * s.rng.uniform(-.4, .4) * r
        tip = light(col, .45) if tip is None else tip
        ring = [(x * np.cos(off + 6.28318 * k / sides) + y * np.sin(off + 6.28318 * k / sides)) * s.rng.uniform(.82, 1.12) for k in range(sides)]
        ys = [ln * s.rng.uniform(.58, .8) for k in range(sides)]
        def face(q, cc):
            nn = np.cross(q[1] - q[0], q[2] - q[0]); m = sum(q) / len(q) - at - d * ln * .4; nn = nn if nn @ m > 0 else -nn; b = len(P)
            P.extend(q); N.extend([unit(nn)] * len(q)); C.extend(cc)
            for j in range(1, len(q) - 1): I.append([b, b + j, b + j + 1])
        for k in range(sides):
            a, b = ring[k], ring[(k + 1) % sides]; ya, yb = ys[k], ys[(k + 1) % sides]; sh = .82 + .3 * (k % 2)
            lo = A(col)[:3] * sh * .75; hi = mix(col, tip, .45) * sh
            face([at + a * r * .7 - d * r * .5, at + b * r * .7 - d * r * .5, at + b * r + d * yb, at + a * r + d * ya], [lo, lo, hi, hi])
            face([at + a * r + d * ya, at + b * r + d * yb, tp], [hi, hi, A(tip)[:3]])
        s.mesh(P, N, I, bones, col, 0, cols=np.clip(C, 0, 1), surf=kw.pop("surf", "crystal"), **kw)

    def ball(s, at, r, bones, col, kind=HORN, seg=10, rings=6, basis=None, flat=False, **kw):
        r = np.broadcast_to(A(r), 3); P, N, I = [], [], []; M = np.eye(3) if basis is None else A(basis)
        for j in range(rings + 1):
            for k in range(seg):
                v, a = np.pi * j / rings, 2 * np.pi * k / seg; n = V3(np.sin(v) * np.cos(a), np.cos(v), np.sin(v) * np.sin(a))
                P.append(A(at) + (n * r) @ M); N.append(unit((n / r) @ M))
        for j in range(rings):
            for k in range(seg): a, b = j * seg + k, j * seg + (k + 1) % seg; I += [[a, b, a + seg], [b, b + seg, a + seg]]
        if flat:                                                             # cut like an insect's eye
            P = A(P); I = np.array(I); F = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); ok = np.linalg.norm(F, axis=1) > 1e-9; I, F = I[ok], F[ok]; F /= np.linalg.norm(F, axis=1)[:, None]
            Q = P[I]; F *= np.sign(np.einsum('ij,ij->i', F, Q.mean(1) - A(at)))[:, None]; P, N, I = Q.reshape(-1, 3), np.repeat(F, 3, 0), np.arange(len(Q) * 3).reshape(-1, 3)
        s.mesh(P, N, I, bones, col, kind, **kw)

    def sheet(s, grid, bones, col, edge=None, surf="wing", **kw):
        """A two-sided membrane from rows of points; v runs 0..1 toward the free edge (UV2.y)."""
        G = A(grid); R, K = G.shape[:2]; P = G.reshape(-1, 3); I = []
        for i in range(R - 1):
            for j in range(K - 1): q = i * K + j; I += [[q, q + 1, q + K], [q + 1, q + K + 1, q + K]]
        I = np.array(I); fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); N = np.zeros_like(P)
        for j in range(3): np.add.at(N, I[:, j], fn)
        N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9; v = np.repeat(np.linspace(0, 1, R), K)
        cc = kw.pop("cols", None); C = cc if cc is not None else A(col)[:3] * (1 - v)[:, None] + A(edge if edge is not None else col)[:3] * v[:, None]
        s.mesh(P, N, I, bones, col, 0, along=v, surf=surf, cols=C, **kw)

    def shell(s, G, bones, col, kind=METAL, edge=None, thick=.012, mirror=False, C=None, inner=.35):
        """A curved plate from rows of points, with a rim and a dark inside."""
        G = A(G); R, K = G.shape[:2]; P = G.reshape(-1, 3); I = np.array([t for i in range(R - 1) for j in range(K - 1) for t in ([i * K + j, i * K + j + 1, i * K + j + K], [i * K + j + 1, i * K + j + K + 1, i * K + j + K])])
        fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); N = np.zeros_like(P)
        for j in range(3): np.add.at(N, I[:, j], fn)
        N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
        if (N[:, 1] * 1.0 + N[:, 0] * np.sign(P[:, 0] - P[:, 0].mean())).sum() < 0: N, I = -N, I[:, ::-1]
        e = np.zeros((R, K)); e[-1] = 1; e[:, [0, -1]] = 1; C = np.where(e.reshape(-1, 1) > 0, light(col, .22) if edge is None else A(edge)[:3], A(col)[:3]) if C is None else C
        s.mesh(P, N, I, bones, col, kind, cols=C, mirror=mirror); s.mesh(P - N * thick, -N, I[:, ::-1], bones, col, kind, cols=C * inner, mirror=mirror)

    def eye(s, at, r, out, bone="head", pupil="slit", mirror=True):
        """A glowing eye with a dark pupil, sunk in its socket."""
        at, o = A(at), unit(out); s.ball(at, r, bone, (1, 1, 1), surf="eye", seg=10, rings=6, mirror=mirror)
        x = unit(np.cross([0, 1, 0], o)); u = np.cross(o, x); shp = dict(slit=(.26, .74, .26), bar=(.7, .26, .26), round=(.42, .42, .26)).get(pupil)
        if pupil: s.ball(at + o * r * .8, A(shp) * r, bone, (.015, .012, .02), HORN, seg=8, rings=5, basis=A([x, u, o]), mirror=mirror)

    # -- scatter over the finished skin ------------------------------------------
    def tufts(s, n, where, ln, r, col, tip=None, lift=.35, flow=None, sides=3, seg=3, jitter=.3, curl=.25, flat=.5, kind=FUR):
        """Locks of hair (or leaves, quills) on the skin where `where(P, N, bone)` gives a chance 0..1."""
        w = np.clip(where(s.P, s.N, s.dom), 0, 1)
        area = np.zeros(len(s.P)); I = s.I; a_ = np.linalg.norm(np.cross(s.P[I[:, 1]] - s.P[I[:, 0]], s.P[I[:, 2]] - s.P[I[:, 0]]), axis=1)
        for j in range(3): np.add.at(area, I[:, j], a_)
        w = w * area
        if w.sum() <= 0: return
        pick = s.rng.choice(len(w), size=min(n, int((w > 0).sum())), replace=False, p=w / w.sum()); keys = list(s.pivots)
        for i in pick:
            p, nn = s.P[i], s.N[i]; fl = A(flow(p, nn)) if flow else (V3(0, -1, -.1) if s.lim[i] > .5 else V3(0, -.35, -1))
            fl = fl + s.rng.normal(size=3) * jitter; fl = unit(fl - nn * (fl @ nn)); L = ln * s.rng.uniform(.65, 1.25) * (w[i] / area[i]) ** .5; d = unit(nn * lift + fl)
            e = p + d * L * .55 + nn * L * .05; t = p + unit(d + fl * .3 - nn * curl) * L; rr = r * s.rng.uniform(.8, 1.3) * (1.35 if kind == FUR else 1.); sh = s.rng.uniform(.82, 1.12)
            b = {keys[s.B[i, j]]: s.W[i, j] for j in range(4) if s.W[i, j] > .05}
            base = s.C[i] if col is None else A(col)[:3]
            s.tube([tuple(p - nn * rr * .6) + (rr,), tuple(e) + (rr * .72,), tuple(t) + (.0008,)], b, np.clip(base * sh * .85, 0, 1), np.clip((A(tip)[:3] if tip is not None else light(base, .18)) * sh, 0, 1), kind, sides=sides, n=seg, flat=flat, up=tuple(nn), open_=.95, surf='hair' if kind == FUR else 'extra')

    # -- finish -----------------------------------------------------------------
    def sculpt(s, h, lo, hi):
        s.P, s.N, s.I, s.open = s.build(h, lo, hi); P = s.P; Q = P * MIR; Dn = {}; best = np.full(len(P), 9.); s.C = np.zeros((len(P), 3)); s.code = np.zeros(len(P)); s.lim = np.zeros(len(P))
        ds = []
        for (bone, sh, k, mirror, cut, floor), pt in zip(s.parts, s.paints):
            d = np.full(len(P), 9.)
            for pts in (P, Q) if ('*' in bone or cut) else (P,):
                m = ~np.any((pts < sh.lo - .25) | (pts > sh.hi + .25), axis=1)
                if m.any(): d[m] = np.minimum(d[m], sh(pts[m]))
            if cut: d = np.where(np.abs(d) < h * .9, -.05, 9.)
            ds.append(d)
        D = np.stack(ds, 1); W = np.exp(-(D - D.min(1)[:, None]) / .014); W /= W.sum(1)[:, None]
        s.C = W @ np.stack([p[0] for p in s.paints]); i = D.argmin(1)
        s.code = A([p[1] * 16 + round(p[2] * 15) for p in s.paints])[i]; s.lim = A([p[3] for p in s.paints])[i]
        s.B, s.W = s.weights(P, s.soft); keys = list(s.pivots); s.dom = np.array(keys)[s.B[:, 0]]
        if s.B.shape[1] < 4: s.B, s.W = [np.pad(x, ((0, 0), (0, 4 - x.shape[1]))) for x in (s.B, s.W)]
        if s.fine and len({p[0] for p in s.parts}) > 3:                      # lips and lids part cleanly
            b2, w2 = s.weights(P, s.soft * .3); m = np.array([k.startswith(s.fine) for k in s.dom]); s.B[m] = b2[m]; s.W[m] = w2[m]
        return s

    def isin(s, *pre): return np.array([k.startswith(pre) for k in s.dom])

    def shade(s, col, m):
        m = np.clip(m, 0, 1)[:, None]; s.C = s.C * (1 - m) + A(col)[:3] * m

    def done(s, path):
        s.meta["mouth"] = [float(s.at_mouth[0]), float(s.at_mouth[1]), -float(s.at_mouth[2])]
        s.write(path, s.tris)

    def write(s, path, tris=7000):
        keys = list(s.pivots); out = {}; lin = lambda c: np.where(c <= .04045, c / 12.92, ((np.clip(c, 0, 1) + .055) / 1.055) ** 2.4)
        n = len(s.P); s.C = s.C * (1 + s.rng.normal(size=(n, 1)) * .015)
        out["hide"] = dict(P=s.P, N=s.N, I=s.I, C=np.column_stack([lin(s.C), s.code / 255.]), UV=np.abs(s.N[:, [0, 2]]), UV2=np.stack([s.open, s.lim], 1), B=s.B, W=s.W)
        for name, items in s.solid.items():
            off = np.cumsum([0] + [len(i["P"]) for i in items]); cat = lambda k: np.concatenate([A(i[k]) for i in items]); N = cat("N"); m = off[-1]
            B, W = np.zeros((m, 4), int), np.zeros((m, 4))
            for q, b in enumerate(x for i in items for x in i["B"]):
                t = sum(b.values())
                for j, (k, w) in enumerate(list(b.items())[:4]): B[q, j] = keys.index(k); W[q, j] = w / t
            out[name] = dict(P=cat("P"), N=N, I=np.concatenate([i["I"] + o for i, o in zip(items, off)]), C=np.column_stack([lin(cat("C")), cat("code") / 255.]),
                             UV=np.abs(N[:, [0, 2]]), UV2=np.stack([cat("open"), cat("along")], 1), B=B, W=W)
        s.meta["tris"] = tris; s.meta["legs"] = s.legs
        save(path, s, out)


def hash_(t):
    h = 7
    for c in t: h = (h * 131 + ord(c)) % (2 ** 31)
    return h
