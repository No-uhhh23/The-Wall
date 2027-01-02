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
SKIN, FUR, SCALE, CHITIN, STONE, BARK, HORN, METAL, SLIME, PLATE, WET, FEATHER, HAIR, LEATHER, CLOTH = range(15)
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
V3 = lambda *a: A(a)
unit = lambda v: A(v) / (np.linalg.norm(v) + 1e-9)
MIR = A([-1, 1, 1])


def catalog():
    """MobCatalog.MOBS as Python (it is plain data), and the stable's own bodies."""
    return {**table("scripts/mobs/mob_catalog.gd"), **table("scripts/mounts/mount_bodies.gd")}


def table(path):
    t = (ROOT / path).read_text()
    t = t[t.index("const MOBS := {") + 14:]
    t = re.sub(r"#[^\n\"]*\n", "\n", t)
    d = 0
    for i, c in enumerate(t):
        d += (c == "{") - (c == "}")
        if c == "}" and d == 0: break
    t = re.sub(r"\bfalse\b", "False", re.sub(r"\btrue\b", "True", t[:i + 1].replace("&\"", "\"")))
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


L_ = Loft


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
        s.paints = []; s.solid = {}; s.detail = set(); s.later = []; s.patches = []; s.legs = []; s.soft = .03; s.fine = ("head", "jaw"); s.marks = []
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

    # -- feet ------------------------------------------------------------------
    @property
    def rich(s):
        """Mounts are looked at from a hand away; a pack of wolves is not."""
        import beasts_mount
        return s.name in beasts_mount.RECIPES or s.d.get("plan") == "steed"

    def toe(s, bone, b, d, q, ln, style, fat, low, claw, claws=1., back=False):
        """One toe from its root b (on the ground plan) along d: knuckles that stand up, a pad under it, and a claw that
        grows out of a fold of skin. q: size of the foot. style: 'claw' (a dragon's, long and jointed) or 'paw'."""
        d = unit(d); x = unit(np.cross(V3(0, 1, 0), d)); f = fat * q; at = lambda u, y: V3(b[0], 0, b[2]) + d * u * ln * q + V3(0, y * q, 0)
        if style == "claw": rows = [(-.22, .62, .30, .34), (.12, .76, .35, .36), (.34, .60, .26, .27), (.55, .60, .32, .33), (.74, .40, .24, .26), (.90, .35, .29, .30), (1.06, .27, .20, .20)]
        elif s.rich: rows = [(-.35, .66, .30, .34), (.10, .80, .30, .32), (.34, .62, .25, .28), (.56, .66, .31, .33), (.78, .44, .25, .28), (.98, .36, .28, .30), (1.08, .30, .22, .24)]      # a great cat's: two knuckles each
        else: rows = [(-.35, .66, .34, .36), (.22, .76, .37, .36), (.52, .66, .33, .34), (.78, .46, .37, .38), (1.02, .33, .29, .30)]
        if back: rows = [(u, y * .78, w, r) for u, y, w, r in rows]
        k = (.042 if style == 'paw' and s.rich else .075) * q; kind = s.kind; s.use(low, None, 0., 1); s.add(bone, L_([tuple(at(u, y)) + (w * f / .33, r * q, r * q) for u, y, w, r in rows]), k, floor=True)
        tough = mix(dark(low, .55), (.10, .075, .065), .5); e = rows[-2]; n0 = len(s.parts)
        s.use(tough, SKIN); s.add(bone, Ball(at(e[0] - .04, .13), (.84 * f, .17 * q, .34 * q)), k * .6, floor=True)                     # the pad under its end
        if style == "claw": s.add(bone, Ball(at(.50, .22), (.70 * f, .20 * q, .26 * q)), k, floor=True)
        s.use(low, kind)
        if kind == SCALE and s.rich:                                         # broad plates over the top of it, each tucked under the one before
            C = spline([(u, y, w * f / .33, r * q) for u, y, w, r in rows], 80); us = np.linspace(-.02, rows[-1][0] - .20, 8 if not back else 5); gap = us[1] - us[0]; an = np.radians((-66, -36, 0, 36, 66)); nu = (-.15, .45, 1.0, 1.25)
            def lay(us=us, gap=gap, C=C, at=at, x=x, d=d):                       # once the skin is cut and painted
                from scipy.spatial import cKDTree
                m = np.arange(s.coarse, len(s.P)); T = cKDTree(s.P[m])
                for u in us:
                    G, N_, K = [], [], []; sh = s.rng.uniform(.88, 1.14)
                    for v, up in zip(nu, (-.010, .040, .058, -.015)):
                        for p_ in an:
                            uu = u + gap * (v - .30 * np.sin(p_) ** 2 * (v > 0)); c = C[np.abs(C[:, 0] - uu).argmin()]; o = at(uu, c[1]) + x * np.sin(p_) * c[2] + V3(0, np.cos(p_) * c[3], 0)
                            i = m[T.query(o, 4)[1]]; n_ = unit(s.N[i].mean(0)); o = o + n_ * (((s.P[i] - o) @ n_).mean() + (up if abs(p_) < 1. else min(up, .012)) * q); G.append(o); N_.append(unit(n_ + d * (-.25 if v < .2 else .15 if v < .9 else .35 if v < 1.1 else .8))); K.append(s.C[i].mean(0) * sh * (.60 if v < .1 else 1.02 if v < .9 else 1.45 if v < 1.1 else .40))
                    I = [t for r_ in range(3) for k_ in range(4) for t in ([r_ * 5 + k_, r_ * 5 + k_ + 1, r_ * 5 + k_ + 5], [r_ * 5 + k_ + 1, r_ * 5 + k_ + 6, r_ * 5 + k_ + 5])]; s.mesh(G, N_, I, bone, low, CHITIN, cols=np.clip(K, 0, 1), mirror=True)
            s.later.append(lay)
        a = rows[-1][0] - .10; c0 = at(a, .40 if not back else .33); cl = claws * q
        s.use(dark(low, .35), CHITIN if kind == SCALE else SKIN); s.add(bone, L_([tuple(c0 - d * .16 * q) + (.235 * f / .33, .25 * q, .22 * q), tuple(c0 + d * .10 * q + V3(0, .045 * q, 0)) + (.255 * f / .33, .25 * q, .22 * q), tuple(c0 + d * .20 * q + V3(0, .055 * q, 0)) + (.20 * f / .33, .19 * q, .17 * q)]), .05 * q)      # the fold it grows from
        s.detail.update(range(n0, len(s.parts))); s.use(low, kind)
        y0 = c0[1]; g = lambda u, y: tuple(c0 + d * u * cl + V3(0, y - y0, 0)); w = .62 * f
        s.tube([g(-.10, y0) + (w * .96,), g(.22, y0 + .11 * cl) + (w * .94,), g(.55, y0 + .05 * cl) + (w * .74,), g(.82, y0 * .62) + (w * .46,), g(1.00, .012 * q) + (.0012,)], bone, mix(claw, (.50, .41, .29), .22 if A(claw).mean() < .3 else .15), np.maximum(dark(claw, .35), .085), sides=10 if s.rich else 7, n=12 if s.rich else 8, flat=1.18, mirror=True)

    def talon(s, at, d, down, r, ln, bone, claw, skin, sides=7):
        """A curved claw on a finger or a bird's toe, out of a cuff of skin; down is the way it hooks."""
        at, d, w = A(at), unit(d), unit(down); s.use(dark(skin, .30)); s.add(bone, L_([tuple(at - d * r * .9) + (r * 1.18,) * 3, tuple(at + d * r * .25) + (r * 1.22,) * 3]), r * .5); s.use(skin)
        s.tube([tuple(at - d * r * .5) + (r * .98,), tuple(at + d * ln * .32 - w * ln * .05) + (r * .92,), tuple(at + d * ln * .68 + w * ln * .06) + (r * .62,), tuple(at + d * ln * .94 + w * ln * .34) + (.0010,)], bone, mix(claw, (.50, .41, .29), .15), np.maximum(dark(claw, .4), .05), sides=sides, n=8, flat=1.15, up=tuple(w) if abs(w @ d) < .9 else (1, 0, 0), mirror="*" in bone)

    def patch(s, lo, hi, h, tris, top):
        """Asks sculpt() to cut a small part (right side; the left is its mirror) again, far finer, below the height top."""
        s.patches.append((A(lo), A(hi), h, tris, top))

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
        hair = kind == FUR and kw.get("surf", "extra" if s.d.get("plan") == "steed" else "hair") == "hair" and s.rich and not callable(bones) and "ear" not in str(bones)
        if hair:                                                             # steed_hair.gdshader cuts it into single hairs: it stays broad, and they end one by one
            rows = A(rows).copy(); w = rows[:, 3].max(); rows[1:, 3] = np.maximum(rows[1:, 3], w * .62); rows[:, 3] *= 1.18; sides = 4 if sides < 6 or flat > 1 else 6; kind = HAIR; kw["surf"] = "hair"; s.meta["strands"] = True
        P, N, I, L = tube(rows, sides=sides, n=n, up=up, flat=flat)
        C = spline(A(rows)[:, :3], n); ln = np.linalg.norm(np.diff(C, axis=0), axis=1).sum()
        ring = np.repeat(np.arange(n), sides)
        if ridge: P = C[ring] + (P - C[ring]) * (1 + ridge * (ring % 2))[:, None]
        c = A(col)[:3] * (1 - L)[:, None] + (A(tip)[:3] if tip is not None else A(col)[:3]) * L[:, None]
        if ridge: c = c * (1 - .22 * ((ring + 1) % 2))[:, None]
        s.mesh(P, N, I, bones, col, kind, along=L * ln, cols=c, **kw)
        if hair:
            k = (np.tile(np.arange(sides), n) + (1 if flat > 1 else 0)) % sides; over = np.abs(2 * k / sides - 1); many = np.clip(np.round(w * 2.36 * max(1, flat if sides == 4 else 1) / .0026), 5, 22)
            for q in s.solid["hair"][-2 if kw.get("mirror") else -1:]: q["open"] = over; q["UV"] = np.column_stack([L, np.full(len(L), many + s.rng.uniform(.02, .98))])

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

    def box(s, at, h, bones, col, kind=STONE, basis=None, edge=None, chip=.0, **kw):
        """A brick, a plank, a book: half sizes h along the rows of basis; chip knocks its corners about."""
        M = np.eye(3) if basis is None else A(basis); h = A(h); K = {(x, y, z): (V3(x, y, z) * h * (1 - chip * s.rng.random(3))) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)}; P, N, I, C = [], [], [], []
        for ax in range(3):
            for sg in (-1, 1):
                a, b_ = [j for j in range(3) if j != ax]; q = []
                for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)): e = [0, 0, 0]; e[ax] = sg; e[a] = u; e[b_] = v; q.append(A(at) + K[tuple(e)] @ M)
                n = unit(np.cross(q[1] - q[0], q[2] - q[0])); out = M[ax] * sg; f = n @ out > 0; b0 = len(P); P += q; N += [n if f else -n] * 4; C += [A(col)[:3] * s.rng.uniform(.88, 1.1)] * 4; I += [[b0, b0 + 1, b0 + 2], [b0, b0 + 2, b0 + 3]] if f else [[b0, b0 + 2, b0 + 1], [b0, b0 + 3, b0 + 2]]
        s.mesh(P, N, I, bones, col, kind, cols=np.clip(C, 0, 1), **kw)

    def wrap(s, a, b, ra, rb, bones, col, turns=5, w=None, mirror=False, loose=.0):
        """Linen or cord wound round a limb from a to b."""
        a, b = A(a), A(b); d = unit(b - a); x = unit(np.cross(d, [.2, .1, 1])); y = np.cross(d, x); n = int(turns * 7) + 1; w = np.linalg.norm(b - a) / turns * .62 if w is None else w; rows = []
        for i in range(n): t = i / (n - 1); g = 6.283 * turns * t; R = ra + (rb - ra) * t; rows.append(tuple(a + (b - a) * t + (x * np.cos(g) + y * np.sin(g)) * (R + s.rng.uniform(0, loose))) + (w * .55,))
        s.tube(rows, bones, dark(col, .12), light(col, .08), SKIN, sides=5, n=n, flat=.45, up=tuple(d), mirror=mirror)
        if loose: e = A(rows[-1][:3]); s.tube([tuple(e) + (w * .5,), tuple(e + V3(.01, -w * 3, .01)) + (w * .4,), tuple(e + V3(.02, -w * 6, -.01)) + (w * .1,)], bones, col, dark(col, .3), SKIN, sides=4, n=5, flat=.3, mirror=mirror)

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

    def sheet(s, grid, bones, col, edge=None, surf="wing", holes=None, **kw):
        """A two-sided membrane from rows of points; v runs 0..1 toward the free edge (UV2.y). holes: cells (row, column) left out."""
        G = A(grid); R, K = G.shape[:2]; P = G.reshape(-1, 3); I = []
        for i in range(R - 1):
            for j in range(K - 1):
                if holes is not None and holes[i, j]: continue
                q = i * K + j; I += [[q, q + 1, q + K], [q + 1, q + K + 1, q + K]]
        I = np.array(I); fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); N = np.zeros_like(P)
        for j in range(3): np.add.at(N, I[:, j], fn)
        N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9; v = np.repeat(np.linspace(0, 1, R), K)
        cc = kw.pop("cols", None); C = cc if cc is not None else A(col)[:3] * (1 - v)[:, None] + A(edge if edge is not None else col)[:3] * v[:, None]
        s.mesh(P, N, I, bones, col, 0, along=v, surf=surf, cols=C, **kw)
        for q in s.solid[surf][-2 if kw.get("mirror") else -1:]: q["UV"] = np.column_stack([np.tile(np.linspace(0, 1, K), R), v])      # toon_cloth.gdshader draws the veins along these

    def shell(s, G, bones, col, kind=METAL, edge=None, thick=.012, mirror=False, C=None, inner=.35, out=None):
        """A curved plate from rows of points, with a rim and a dark inside."""
        G = A(G); R, K = G.shape[:2]; P = G.reshape(-1, 3); I = np.array([t for i in range(R - 1) for j in range(K - 1) for t in ([i * K + j, i * K + j + 1, i * K + j + K], [i * K + j + 1, i * K + j + K + 1, i * K + j + K])])
        fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); N = np.zeros_like(P)
        for j in range(3): np.add.at(N, I[:, j], fn)
        N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
        if ((N @ A(out)).sum() if out is not None else (N[:, 1] * 1.0 + N[:, 0] * np.sign(P[:, 0] - P[:, 0].mean())).sum()) < 0: N, I = -N, I[:, ::-1]
        e = np.zeros((R, K)); e[-1] = 1; e[:, [0, -1]] = 1; C = np.where(e.reshape(-1, 1) > 0, light(col, .22) if edge is None else A(edge)[:3], A(col)[:3]) if C is None else C
        s.mesh(P, N, I, bones, col, kind, cols=C, mirror=mirror); s.mesh(P - N * thick, -N, I[:, ::-1], bones, col, kind, cols=C * inner, mirror=mirror)

    def eye(s, at, r, out, bone="head", pupil="slit", mirror=True):
        """A glowing eye with a dark pupil, sunk in its socket."""
        if s.rich and "eye" in s.c: return s.wet_eye(at, r, out, s.c["eye"], pupil, bone, mirror)
        at, o = A(at), unit(out); s.ball(at, r, bone, (1, 1, 1), surf="eye", seg=10, rings=6, mirror=mirror)
        x = unit(np.cross([0, 1, 0], o)); u = np.cross(o, x); shp = dict(slit=(.26, .74, .26), bar=(.7, .26, .26), round=(.42, .42, .26)).get(pupil)
        if pupil: s.ball(at + o * r * .8, A(shp) * r, bone, (.015, .012, .02), HORN, seg=8, rings=5, basis=A([x, u, o]), mirror=mirror)

    def wet_eye(s, at, r, out, iris, pupil="round", bone="head", mirror=True):
        """An eye to look into: fibres in the iris, a dark rim round it, a wet pupil with the sky in it."""
        at, o = A(at), unit(out); x = unit(np.cross([0, 1, 0], o)); u = np.cross(o, x); iris = A(iris)[:3]; g = np.random.default_rng(5); na = 30; th = np.radians([0, 16, 24, 33, 42, 50, 55, 62, 78, 105]); K = [1.9, 1.75, 1.35, 1.05, .85, .55, .16, .30, .22, .15]; fib = g.uniform(.66, 1.30, na); P, N, C, I = [], [], [], []
        for i, (a, k) in enumerate(zip(th, K)):
            for j in range(na):
                b = 2 * np.pi * (j + .5 * (i % 2)) / na; n = o * np.cos(a) + (x * np.cos(b) + u * np.sin(b)) * np.sin(a); P.append(at + n * r * (1.05 if i < 6 else 1.0)); N.append(n); white = mix(iris, (.42, .30, .22), .8) if i > 6 else iris; C.append(mix(white, (1., .72, .30), .22 if i < 3 else 0) * k * (fib[j] if 0 < i < 6 else 1.))
        for i in range(len(th) - 1):
            for j in range(na): a_, b_ = i * na + j, i * na + (j + 1) % na; I += [[a_, a_ + na, b_], [b_, a_ + na, b_ + na]]
        s.mesh(P, N, I, bone, iris, WET, cols=np.clip(C, .004, 1), mirror=mirror); shp = dict(slit=(.17, .70, .16), bar=(.62, .25, .18), round=(.40, .40, .18)).get(pupil)
        if pupil: s.ball(at + o * r * .935, A(shp) * r, bone, (0., 0., 0.), WET, seg=18, rings=8, basis=A([x, u, o]), mirror=mirror)
        s.ball(at + unit(o + u * .42 + x * .24) * r * 1.02, r * .13, bone, (1., 1., .98), WET, seg=8, rings=5, mirror=mirror)

    # -- scatter over the finished skin ------------------------------------------
    def tufts(s, n, where, ln, r, col, tip=None, lift=.35, flow=None, sides=3, seg=3, jitter=.3, curl=.25, flat=.5, kind=FUR):
        """Locks of hair (or leaves, quills) on the skin where `where(P, N, bone)` gives a chance 0..1."""
        w = np.clip(where(s.P, s.N, s.dom), 0, 1)
        area = np.zeros(len(s.P)); I = s.I; a_ = np.linalg.norm(np.cross(s.P[I[:, 1]] - s.P[I[:, 0]], s.P[I[:, 2]] - s.P[I[:, 0]]), axis=1)
        for j in range(3): np.add.at(area, I[:, j], a_)
        w = w * area
        if w.sum() <= 0: return
        if s.rich and kind == FUR: n, r = int(n * 1.8), r * .62
        pick = s.rng.choice(len(w), size=min(n, int((w > 0).sum())), replace=False, p=w / w.sum()); keys = list(s.pivots)
        for i in pick:
            p, nn = s.P[i], s.N[i]; fl = A(flow(p, nn)) if flow else (V3(0, -1, -.1) if s.lim[i] > .5 else V3(0, -.35, -1))
            fl = fl + s.rng.normal(size=3) * jitter; fl = unit(fl - nn * (fl @ nn)); L = ln * s.rng.uniform(.65, 1.25) * (w[i] / area[i]) ** .5; d = unit(nn * lift + fl)
            e = p + d * L * .55 + nn * L * .05; t = p + unit(d + fl * .3 - nn * curl) * L; t = t + V3(0, -.10 * L, 0) if kind == FUR else t; rr = r * s.rng.uniform(.8, 1.3) * (1.35 if kind == FUR else 1.); sh = s.rng.uniform(.82, 1.12)
            b = {keys[s.B[i, j]]: s.W[i, j] for j in range(4) if s.W[i, j] > .05}
            base = s.C[i] if col is None else A(col)[:3]
            s.tube([tuple(p - nn * rr * .6) + (rr,), tuple(e) + (rr * .72,), tuple(t) + (.0008,)], b, np.clip(base * sh * .85, 0, 1), np.clip((A(tip)[:3] if tip is not None else light(base, .18)) * sh, 0, 1), kind, sides=sides, n=seg, flat=flat, up=tuple(nn), open_=.95, surf='hair' if kind == FUR else 'extra')
            if kind == FUR: q = s.solid['hair'][-1]; ns = s.__dict__['lay'][i] if s.__dict__.get('lay') is not None else nn; f_ = .22 if ns is nn else .10; q['N'] = q['N'] * f_ + ns * (1 - f_); q['N'] /= np.linalg.norm(q['N'], axis=1)[:, None] + 1e-9      # a lock takes the light of the coat it lies in

    def even(s, r=.09):
        """Light on the fur follows the body underneath, not every lump of it: no pale dashes where light turns to shade."""
        from scipy.spatial import cKDTree
        i = s.rng.choice(len(s.P), min(len(s.P), 6000), replace=False); T = cKDTree(s.P[i]); near = T.query(s.P, 28, distance_upper_bound=r); k = near[1]; ok = k < len(i); n = (s.N[i][np.where(ok, k, 0)] * ok[..., None]).sum(1) + s.N * .5; s.lay = n / (np.linalg.norm(n, axis=1)[:, None] + 1e-9)

    def regrow(s, keys, at, k, tint=None, amount=.8):
        """Grow or shrink one limb of a finished animal about a point: skin, hard parts and joints. For a crab's one great claw."""
        at = A(at); names = list(s.pivots); own = np.array([n in keys for n in names]); w = (own[s.B[:, :4]] * s.W[:, :4]).sum(1); s.P = s.P + (s.P - at) * (k - 1) * w[:, None]
        if tint is not None: s.C = s.C * (1 - (w * amount)[:, None]) + s.C * 0 + A(tint) * (w * amount)[:, None] * (.6 + .4 * s.C.mean(1) / max(s.C.mean(), .01))[:, None]
        for parts in s.solid.values():
            for m in parts:
                u = np.array([sum(v for b, v in q.items() if b in keys) for q in m["B"]]); m["P"] = m["P"] + (m["P"] - at) * (k - 1) * u[:, None]
        for n in keys: par, q = s.pivots[n][:2]; s.pivots[n] = (par, at + (A(q) - at) * k) + tuple(s.pivots[n][2:])

    # -- finish -----------------------------------------------------------------
    def sculpt(s, h, lo, hi):
        whole = s.parts; s.parts = [p for i, p in enumerate(whole) if i not in s.detail]; s.P, s.N, s.I, s.open = s.build(h, lo, hi); s.parts = whole; s.coarse = len(s.P)
        for plo, phi, ph, tris, top in s.patches:
            q, n, i, o = s.cut_finer(ph, plo, phi, tris, top); a = np.abs(s.P[:, 0]); m = (a > plo[0]) & (a < phi[0]) & (s.P[:, 1] < top - h * .6) & (s.P[:, 2] > plo[2]) & (s.P[:, 2] < phi[2]); s.I = s.I[~m[s.I].all(1)]
            for sg in (A([1, 1, 1]), MIR): s.I = np.concatenate([s.I, i + len(s.P)]); s.P = np.concatenate([s.P, q * sg]); s.N = np.concatenate([s.N, n * sg]); s.open = np.concatenate([s.open, o])
        for lo_, hi_, fh, tris, past in getattr(s, 'faces', []):                      # a face in far finer clay than the trunk; past(points): metres beyond the cut in the neck
            q, n, i, o = s.cut_face(fh, lo_, hi_, tris, lambda p: past(p) > -.010); s.I = s.I[~((past(s.P) > h * .6) & (np.abs(s.P[:, 0]) < hi_[0]) & (s.P[:, 1:] > A(lo_)[1:] + fh * 2).all(1) & (s.P[:, 1:] < A(hi_)[1:] - fh * 2).all(1))[s.I].all(1)]
            s.I = np.concatenate([s.I, i + len(s.P)]); s.P = np.concatenate([s.P, q]); s.N = np.concatenate([s.N, n]); s.open = np.concatenate([s.open, o])
        P = s.P; Q = P * MIR; Dn = {}; best = np.full(len(P), 9.); s.C = np.zeros((len(P), 3)); s.code = np.zeros(len(P)); s.lim = np.zeros(len(P))
        ds = []
        for (bone, sh, k, mirror, cut, floor), pt in zip(s.parts, s.paints):
            d = np.full(len(P), 9.)
            for pts in (P, Q) if ('*' in bone or cut) else (P,):
                m = ~np.any((pts < sh.lo - .25) | (pts > sh.hi + .25), axis=1)
                if m.any(): d[m] = np.minimum(d[m], sh(pts[m]))
            if cut: d = np.where(np.abs(d) < (np.where(np.arange(len(P)) < s.coarse, h * .9, .005) if getattr(s, 'faces', None) else h * .9), -.05, 9.)
            if len(ds) in s.detail: d = np.where(np.arange(len(P)) < s.coarse, 9., d)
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

    # -- markings: what tells one coat from another -------------------------------
    def noise(s, f=4., seed=0, stretch=(1, 1, 1)):
        """Soft lumps of 0..1 over the skin, f to the metre."""
        return lumps(s.P * A(stretch) * f + seed * 7.31)

    def mottle(s, col, f=5., lo=.52, hi=.66, amt=.7, on=None, seed=0, stretch=(1, 1, 1)):
        """Patches with soft, uneven edges."""
        s.shade(col, ss(lo, hi, s.noise(f, seed, stretch) * .72 + s.noise(f * 2.7, seed + 3) * .28) * amt * (1 if on is None else on))

    def frost(s, col, amt=.6, on=None, up=.2):
        """Lies on whatever faces the sky: frost, dust, ash, snow."""
        s.shade(col, ss(up, .95, s.N[:, 1] + (s.noise(9.) - .5) * .8) * amt * (1 if on is None else on))

    def heat(s, where):
        """Keeps the fire under the skin only where(P, N) says, 0..1 times what was sculpted."""
        k = np.floor(s.code / 16); m = s.code - k * 16; s.code = k * 16 + np.round(m * np.clip(where, 0, 1))

    # -- things that grow on or hang from a body -----------------------------------
    def spot(s, w):
        w = np.clip(w, 0, None); return s.rng.choice(len(w), p=w / w.sum())

    def leaf(s, at, d, up, ln, wd, bones, col, tip=None, fold=.25, kind=SKIN):
        """One folded leaf, seen from both sides."""
        d, up = unit(d), A(up); x = unit(np.cross(d, up)); n = np.cross(x, d); a = A(at); r = [(0, .0, 0), (.32, .5, .04), (.68, .38, .02), (1., 0., -.08)]
        P = [a + d * u * ln + n * z * ln for u, w, z in r]; Q = [a + d * u * ln + x * w * wd + n * (z * ln + w * wd * fold) for u, w, z in r[1:3]]; R = [a + d * u * ln - x * w * wd + n * (z * ln + w * wd * fold) for u, w, z in r[1:3]]
        V = P + Q + R; I = [[0, 4, 1], [1, 4, 5], [1, 5, 2], [2, 5, 3], [0, 1, 6], [1, 7, 6], [1, 2, 7], [2, 3, 7]]; tip = light(col, .2) if tip is None else A(tip); c = [A(col)[:3] * .8, A(col)[:3], mix(col, tip, .6), tip, A(col)[:3], mix(col, tip, .5), A(col)[:3], mix(col, tip, .5)]
        I = np.array(I); s.mesh(V + V, [n] * 8 + [-n] * 8, np.concatenate([I, I[:, ::-1] + 8]), bones, col, kind, cols=c + [k * .8 for k in c])

    def frond(s, at, d, ln, bones, col, n=7, droop=.5, wd=.32, tip=None):
        """A fern: an arching rib with leaflets getting shorter to its tip."""
        at, d = A(at), unit(d); out = unit(d * [1, 0, 1] + s.rng.normal(size=3) * [.4, 0, .4]); pt = lambda t: at + d * ln * t * (1 - .35 * t) + out * ln * .55 * t * t - V3(0, 1, 0) * ln * droop * t ** 2.4
        s.tube([tuple(pt(t)) + (ln * .022 * (1 - t) + .0008,) for t in (0, .33, .66, 1.)], bones, dark(col, .35), col, BARK, sides=3, n=6)
        for k in range(1, n + 1):
            t = k / (n + .5); q = pt(t); f = unit(pt(min(t + .05, 1)) - q); x = unit(np.cross(f, [0, 1, 0])); l = ln * wd * np.sin(np.pi * (t * .78 + .2))
            for sg in (1, -1): s.leaf(q, x * sg + f * .55 - V3(0, .25, 0), np.cross(x, f), l, l * .42, bones, mix(col, dark(col, .25), s.rng.random()), tip)

    def cane(s, a, b, r, bones, col, rise=.2, thorns=9, leaves=5, leaf=(.34, .42, .18), turn=(.55, .30, .14), berries=0, berry=(.10, .04, .13), wander=.05):
        """A bramble cane from a over to b (points on the body), thorned, leaved, now and then in fruit."""
        a, b = A(a), A(b); m = (a + b) / 2 + V3(0, rise, 0) + s.rng.normal(size=3) * wander; Q = spline([tuple(a - V3(0, .02, 0)), tuple((a + m) / 2 + s.rng.normal(size=3) * wander + V3(0, rise * .35, 0)), tuple(m), tuple((m + b) / 2 + s.rng.normal(size=3) * wander + V3(0, rise * .35, 0)), tuple(b - V3(0, .02, 0))], 13)
        s.tube([tuple(q) + (r * (1 - .35 * i / 12),) for i, q in enumerate(Q)], bones, dark(col, .2), light(col, .12), BARK, sides=5, n=13)
        for k in range(thorns): i = s.rng.integers(1, 12); d = unit(s.rng.normal(size=3) + V3(0, .3, 0)); s.spike(Q[i] + d * r * .6, d - unit(Q[i] - Q[i - 1]) * .5, r * .5, r * s.rng.uniform(2.2, 3.6), bones, light(col, .2), light(col, .5), sides=4, n=3, kind=BARK)
        for k in range(leaves):
            i = s.rng.integers(1, 12); d = unit(s.rng.normal(size=3) + V3(0, .5, 0)); c = mix(leaf, turn, s.rng.random() ** 2)
            for w in (-.5, 0, .5): s.leaf(Q[i] + d * r, d + np.cross(d, unit(Q[i] - Q[i - 1])) * w * 1.6, (0, 1, .2), r * s.rng.uniform(5, 7.5), r * 4.2, bones, c)
        for k in range(berries):
            i = s.rng.integers(2, 11); c = Q[i] - V3(0, r * 2.4, 0) + s.rng.normal(size=3) * r
            for j in range(6): s.ball(c + s.rng.normal(size=3) * r * .55, r * .72, bones, mix(berry, (.42, .10, .20), s.rng.random() * .6), SLIME, seg=6, rings=4)

    def rag(s, at, x, down, wd, ln, bones, col, edge=None, torn=.5, nk=7, nr=6, curl=.05):
        """A strip of cloth, hide or weed hanging from `at`, its width along x, torn at the end."""
        at, x, down = A(at), unit(x), unit(down); n = np.cross(x, down); u = np.linspace(-.5, .5, nk); ph = s.rng.uniform(0, 6); bite = s.rng.uniform(0, 1, nk) * torn * ln * .5; G = []
        for i in range(nr): t = i / (nr - 1); G.append([at + x * wd * k * (1 + .12 * t) + down * (ln * t - bite[j] * max(t - .55, 0) / .45) + n * curl * np.sin(ph + k * 9 + t * 2.5) * (.3 + t) for j, k in enumerate(u)])
        s.sheet(G, bones, col, edge=dark(col, .3) if edge is None else edge)

    def bracket(s, at, n, r, bones, col, rim=(.80, .72, .56)):
        """A shelf fungus, half a plate with a pale lip."""
        n = unit(A(n) * [1, .25, 1]); x = unit(np.cross([0, 1, 0], n)); P, N, I, C = [], [], [], []; m = 9; a0 = A(at) - n * r * .25
        for j, (k, y, c) in enumerate(((.05, .30, dark(col, .2)), (.62, .22, col), (.95, .06, light(col, .15)), (1., 0., rim), (.9, -.08, dark(rim, .25)), (.1, -.22, dark(rim, .5)))):
            for q in range(m): a = np.pi * (q / (m - 1) - .5); P.append(a0 + (x * np.sin(a) + n * np.cos(a) * .85) * r * k * (1 + .08 * np.sin(q * 2.4)) + V3(0, y * r, 0)); N.append(unit((x * np.sin(a) + n * np.cos(a)) * (.3 + k * .4) + V3(0, 1 if j < 3 else -1, 0))); C.append(A(c)[:3])
        for j in range(5):
            for q in range(m - 1): b = j * m + q; I += [[b, b + 1, b + m], [b + 1, b + m + 1, b + m]]
        I = np.array(I); PP = A(P); f = np.cross(PP[I[:, 1]] - PP[I[:, 0]], PP[I[:, 2]] - PP[I[:, 0]]); w = np.einsum('ij,ij->i', f, A(N)[I].mean(1)) < 0; I[w] = I[w][:, ::-1]; s.mesh(P, N, I, bones, col, SKIN, cols=C)

    def last(s):
        for f in s.later: f()
        s.later = []

    def done(s, path):
        s.last()
        s.meta["mouth"] = [float(s.at_mouth[0]), float(s.at_mouth[1]), -float(s.at_mouth[2])]
        s.write(path, s.tris)

    def write(s, path, tris=7000):
        keys = list(s.pivots); out = {}; lin = lambda c: np.where(c <= .04045, c / 12.92, ((np.clip(c, 0, 1) + .055) / 1.055) ** 2.4)
        n = len(s.P); s.C = s.C * (1 + s.rng.normal(size=(n, 1)) * .015)
        skin = dict(P=s.P, N=s.N, C=np.column_stack([lin(s.C), s.code / 255.]), UV=np.abs(s.N[:, [0, 2]]), UV2=np.stack([s.open, s.lim], 1), B=s.B, W=s.W); nc = getattr(s, 'coarse', n); fine = s.I.min(1) >= nc
        out["hide"] = dict({k: v[:nc] for k, v in skin.items()}, I=s.I[~fine]); feet = dict({k: v[nc:] for k, v in skin.items()}, I=s.I[fine] - nc) if fine.any() else None
        for name, items in s.solid.items():
            off = np.cumsum([0] + [len(i["P"]) for i in items]); cat = lambda k: np.concatenate([A(i[k]) for i in items]); N = cat("N"); m = off[-1]
            B, W = np.zeros((m, 4), int), np.zeros((m, 4))
            for q, b in enumerate(x for i in items for x in i["B"]):
                t = sum(b.values())
                for j, (k, w) in enumerate(list(b.items())[:4]): B[q, j] = keys.index(k); W[q, j] = w / t
            out[name] = dict(P=cat("P"), N=N, I=np.concatenate([i["I"] + o for i, o in zip(items, off)]), C=np.column_stack([lin(cat("C")), cat("code") / 255.]),
                             UV=np.concatenate([i.get("UV", np.abs(A(i["N"])[:, [0, 2]])) for i in items]), UV2=np.stack([cat("open"), cat("along")], 1), B=B, W=W)
        if feet:                                                             # already thinned: they go past the skin's budget, whole
            e = out.get("extra"); out["extra"] = feet if e is None else {k: np.concatenate([e[k], feet[k] + (len(e["P"]) if k == "I" else 0)]) for k in e}
        s.meta["tris"] = tris; s.meta["legs"] = s.legs
        save(path, s, out)


def hash_(t):
    h = 7
    for c in t: h = (h * 131 + ord(c)) % (2 ** 31)
    return h


def lumps(P):
    """Value noise 0..1 at points (one cell is 1)."""
    i = np.floor(P); f = P - i; f = f * f * (3 - 2 * f); out = 0.
    for k in range(8):
        o = A([k & 1, k >> 1 & 1, k >> 2]); c = i + o; h = np.sin(c @ A([12.9898, 78.233, 37.719])) * 43758.5453; out = out + (h - np.floor(h)) * np.prod(np.where(o > 0, f, 1 - f), 1)
    return out
