"""The cutting table: lays plates, cloth, piping, gems and hair over the sculpted
body (human.py) and writes them out for the game. armory.py holds the designs.

Everything is cut on a `Surf`: angle a (degrees) and height v -> a point. The
fitted ones come from the body's own fields, so a plate follows the ribs and a
boot follows the calf:
  torso  a 0 front, 90 right side, 180 back;  v 0 hips, 1 base of the neck
  arm    a 0 outside, 90 front, 180 inside;   v 0 shoulder, 1 elbow, 2 wrist
  leg    a 0 front, 90 outside, 180 back;     v 0 hip, 1 knee, 2 ankle
  foot   a 0 top, 90 outside, 180 sole;       v 0 heel, 1 toe
  head   a 0 front, 90 right side;            v 0 chin, 1 crown
arm, leg and foot pieces are cut for the right side and mirrored.

Per vertex: COLOR rgb colour, a what it is (KIND / 8); UV metres across the
piece; UV2 x metres to the nearest edge, y pattern (PAT); CUSTOM0 edge trim
colour, a its width (/ 2 cm); CUSTOM1 r sway (metres hanging free), g 1 = trim is metal, b glow,
a openness (0 = deep crease). art: scenes/characters/materials/finery.gdshader.
"""
import hashlib, json, os, pickle, tempfile
from scipy.spatial import Delaunay, cKDTree
from human import *

KIND = dict(metal=0, cloth=1, leather=2, glow=3, hair=4, gem=5, bone=6, satin=7)
PAT = dict(none=0, filigree=1, scale=2, mail=3, brocade=4, quilt=5, feather=6, bark=7, hammer=8, wave=9, twill=11, knot=13, ivy=14, stars=15)   # 10, 12: the shader's own wear and grain (11 is also its plain weave)


def kept(name, fn):
    """Slow results, kept between runs until human.py or sculpt.py changes."""
    here = os.path.dirname(os.path.abspath(__file__)); h = hashlib.sha1(name.encode())
    for f in ("human.py", "sculpt.py"): h.update(open(os.path.join(here, f), "rb").read())
    p = os.path.join(tempfile.gettempdir(), "the_wall_cut_%s.pkl" % h.hexdigest()[:20])
    if os.path.exists(p):
        with open(p, "rb") as f: return pickle.load(f)
    r = fn(); t = p + str(os.getpid())
    with open(t, "wb") as f: pickle.dump(r, f)
    os.replace(t, p); return r


def rgb(c):
    if isinstance(c, str): c = [int(c.lstrip('#')[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return A(c)


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class Surf:
    """fn(a radians, v) -> points; inner(a, v) -> a point behind the surface (tells outside from inside)."""
    up = False      # v climbs the body (patterns are laid the right way up)
    shade = None    # fn(a radians, v): how dark the valleys of its folds are

    def __init__(s, fn, inner, ma, mv, two=False):
        s.fn, s.inner, s.ma, s.mv, s.two = fn, inner, ma, mv, two

    def raw(s, a, v):
        e, g = .03, .006 / s.mv
        P = s.fn(a, v); N = np.cross(s.fn(a + e, v) - s.fn(a - e, v), s.fn(a, v + g) - s.fn(a, v - g))
        N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12
        N[np.einsum('ij,ij->i', N, P - s.inner(a, v)) < 0] *= -1
        return P, N

    def at(s, a, v, off=0.):
        """a in degrees, off metres or fn(a deg, v)."""
        a, v = np.atleast_1d(np.asarray(a, float)), np.atleast_1d(np.asarray(v, float)); a, v = np.broadcast_arrays(a, v)
        o = lambda aa, vv: np.broadcast_to(np.asarray(off(aa, vv) if callable(off) else off, float), (len(aa),))
        def P(aa, vv): p, n = s.raw(np.radians(aa), vv); return p + n * o(aa, vv)[:, None]
        p = P(a, v)
        if not callable(off): return p, s.raw(np.radians(a), v)[1]
        ea, ev = np.degrees(.004 / s.ma), .004 / s.mv
        n = np.cross(P(a + ea, v) - P(a - ea, v), P(a, v + ev) - P(a, v - ev)); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12
        n[np.einsum('ij,ij->i', n, p - s.inner(np.radians(a), v)) < 0] *= -1
        return p, n


class Folds:
    """How cloth hangs: rounded ridges, narrow valleys, no two alike."""
    def __init__(s, n, seed, gather=.15, spread=2 * np.pi):
        r = np.random.default_rng(seed); w = .55 + r.random(n); c = np.cumsum(w); s.e = np.concatenate([[0], c / c[-1]]) * spread; s.spread = spread; s.d = .45 + .55 * r.random(n); s.d[r.integers(n)] = 1.; s.t = r.random(n) * .40; s.g = gather

    def _at(s, a):
        x = (np.asarray(a, float) + np.pi / 2) if s.spread < 6 else np.asarray(a, float) % (2 * np.pi)
        x = np.clip(x, 0, s.spread - 1e-6); i = np.clip(np.searchsorted(s.e, x, side="right") - 1, 0, len(s.d) - 1); f = (x - s.e[i]) / (s.e[i + 1] - s.e[i]); return i, np.sqrt(np.sin(np.pi * f) ** 2 + .03) - .17

    def _deep(s, i, v): return s.g + (1 - s.g) * ss(s.t[i] - .25, .95, np.clip(v, 0, 1))

    def lift(s, a, v):
        i, h = s._at(a); f = s.d[i]; return (h * f - .45) * s._deep(i, v)

    def shade(s, a, v):
        i, h = s._at(a); return 1 - .58 * np.clip(1 - h * 1.45, 0, 1) * s.d[i] * s._deep(i, v)


class Fit(Surf):
    """The body's own radius around an axis, smoothed like cloth over it."""
    def __init__(s, animal, pre, axis, e0, e1, v0, v1, rmax, ma, mv, soft=(1.2, 1.6), nv=72, na=72, sym=False, grow=0., fill=0):
        parts = [p for p in animal.parts if p[0].startswith(pre)]
        s.axis, s.e0, s.e1 = axis, A(e0), A(e1); V = np.linspace(v0, v1, nv)
        def radii():
            sub = Animal("fit"); sub.parts = parts; h = .004
            lo = np.min([p[1].lo for p in parts], 0) - .03; hi = np.max([p[1].hi for p in parts], 0) + .03
            if sym: lo[0] = -.02
            ax, F = sub.field(h, lo, hi)
            T = np.linspace(-np.pi, np.pi, na, endpoint=False); r = np.arange(rmax, .0, -.002)
            d = np.cos(T)[:, None] * s.e0 + np.sin(T)[:, None] * s.e1
            P = axis(V)[:, None, None] + d[None, :, None] * r[None, None, :, None]
            if sym: P[..., 0] = np.abs(P[..., 0])
            f = nd.map_coordinates(F, ((P - lo) / h).reshape(-1, 3).T, order=1, mode='nearest').reshape(nv, na, -1) - grow
            hit = f < 0; i = np.argmax(hit, 2); R = np.where(hit.any(2), r[i], .004)
            return R
        shape = hashlib.sha1(b"".join(np.ascontiguousarray(np.asarray(getattr(p[1], "C", getattr(p[1], "c", 0)), float)).tobytes() for p in parts) + axis(V).tobytes()).hexdigest()
        R = kept("%s %s %s" % (shape, (v0, v1, rmax, nv, na, sym, grow), animal.name if hasattr(animal, "name") else ""), radii)
        if fill: R = nd.grey_dilation(R, (fill, fill), mode='wrap')      # over the hollows: a helm, not a face
        s.R = nd.gaussian_filter(R, soft, mode=('nearest', 'wrap'))
        if fill: k = np.clip((V - .52) / .50, 0, 1); s.R = np.minimum(s.R, s.R[np.argmin(np.abs(V - .52))][None] * np.sqrt(1 - .97 * k ** 2.3)[:, None])      # domed, never flat on top
        s.v0, s.v1, s.nv, s.na = v0, v1, nv, na
        def rad(a, v):
            i = np.clip((v - v0) / (v1 - v0), 0, 1) * (nv - 1); j = ((a + np.pi) / (2 * np.pi) * na) % na
            return nd.map_coordinates(s.R, [i, j], order=1, mode='grid-wrap')
        s.rad = rad
        super().__init__(lambda a, v: axis(v) + (np.cos(a)[:, None] * s.e0 + np.sin(a)[:, None] * s.e1) * rad(a, v)[:, None], lambda a, v: axis(v), ma, mv)


class Cut:
    """One body to dress: its surfaces, its skin weights, and the parts of it worth copying (hands)."""
    def __init__(s, sex, log=True):
        s.H = H = Human(sex); s.sex = sex; B = H.body; k = H.d
        col = lambda f: (lambda v: np.stack([np.broadcast_to(np.asarray(c, float), np.shape(v)) for c in f(np.asarray(v, float))], -1))
        s.L = L = H.neck - H.hip
        s.torso = Fit(B, ("hips", "spine", "chest"), col(lambda v: (0., H.hip + v * L, 0.)), (0, 0, 1), (1, 0, 0), -.20, 1.02, .26, .115, L, sym=True)
        arm = lambda v: H.sh + H.down * np.where(v < 1, v * k["upper"], k["upper"] + (v - 1) * k["fore"])[..., None]
        s.arm = Fit(B, ("shoulder", "elbow", "hand"), arm, H.out, H.fwd, -.12, 2.15, .09, .036, k["fore"])
        leg = col(lambda v: (H.hipj[0], np.where(v < 1, H.hipj[1] - v * k["thigh"], H.knee[1] - (v - 1) * k["shin"]), 0.))
        s.leg = Fit(B, ("thigh", "knee", "ankle"), leg, (0, 0, 1), (1, 0, 0), -.05, 2.02, .14, .05, k["shin"], nv=90)
        # a boot last: the foot raised on a heel, long and fine at the toe
        x = H.hipj[0]; last = Animal("last"); q = .94 if sex == "female" else 1.
        last.add("a", Loft([(x, .060, -.052, .024 * q, .030, .040), (x, .062, -.02, .030 * q, .034, .046), (x + .002, .058, .03, .034 * q, .030, .050), (x + .006, .038, .085, .041 * q, .022, .036), (x + .004, .028, .135, .035 * q, .016, .026), (x - .001, .022, .172, .022 * q, .011, .020), (x - .004, .019, .200, .008, .006, .014)]), .02, floor=True)
        last.add("a", Loft([(x, .16, -.004, .034, .036, .038), (x, .10, -.008, .033, .040, .040), (x, .06, -.012, .030, .05, .038)]), .03)
        s.foot = Fit(last, ("a",), col(lambda v: (x + .004 * np.sin(v * 3), .040 - .012 * v, -.058 + v * .255)), (0, 1, 0), (1, 0, 0), 0, 1, .14, .038, .255, soft=(.8, 1.0), nv=48)
        c = H.head + .105; hk = H.hk
        s.head = Fit(H.skull, ("head",), col(lambda v: (0., H.head + .004 + v * (.214 * hk), np.where(v < .35, .030 * np.clip(1 - v / .35, 0, 1) ** 1.2, 0) - .004)), (0, 0, 1), (1, 0, 0), 0, .985, .16, .085, .214 * hk, soft=(1.0, 1.6), sym=True)
        s.helm = Fit(H.skull, ("head",), col(lambda v: (0., H.head + .004 + v * (.214 * hk), np.where(v < .35, .030 * np.clip(1 - v / .35, 0, 1) ** 1.2, 0) - .004)), (0, 0, 1), (1, 0, 0), 0, .985, .16, .085, .214 * hk, soft=(4.5, 6.5), sym=True, fill=9)
        for q in (s.torso, s.head, s.helm): q.up = True
        s.surfs = dict(torso=s.torso, arm=s.arm, leg=s.leg, foot=s.foot, head=s.head)
        s.P = None

    def skin(s, h=.0034):
        """The body mesh and its weights (slow; also what clothes borrow their weights from)."""
        if s.P is None:
            def build(): r = s.H.body.build(h=h, lo=(-.02, -.01, -.16), hi=(.56, s.H.head + .06, .20)); return (*r, *s.H.body.weights(r[0], soft=.018))
            s.P, s.N, s.I, s.cav, s.B, s.W = kept("skin %s %s" % (s.sex, h), build); s.tree = cKDTree(s.P[::3])
        return s

    def borrow(s, P):
        s.skin(.0045); d, i = s.tree.query(P, k=4); i = i * 3; W = np.zeros((len(P), len(s.H.keys))); g = 1 / (d + .004)
        for q in range(4):
            for b in range(4): np.add.at(W, (np.arange(len(P)), s.B[i[:, q], b]), s.W[i[:, q], b] * g[:, q])
        return W / W.sum(1)[:, None]

    def glove(s, grow=.003, h=.0074):
        """The hand, a little larger, as a closed skin."""
        a = Animal("glove"); a.parts = [p for p in s.H.body.parts if p[0] == "hand_*"]
        lo = np.min([p[1].lo for p in a.parts], 0) - .02; hi = np.max([p[1].hi for p in a.parts], 0) + .02
        ax, F = a.field(h, lo, hi); F = nd.gaussian_filter(F, .55) - grow; V, I = nets(F); nb = adjacency(I, len(V))
        G = [nd.sobel(F, i) / (32 * h) for i in range(3)]; S = lambda X, v: nd.map_coordinates(X, v.T, order=1, mode='nearest')
        for it in range(4):
            V = V * .5 + .5 * nb(V); g = np.stack([S(x, V) for x in G], 1); V -= (S(F, V) / h / ((g * g).sum(1) + 1e-6))[:, None] * g
        g = np.stack([S(x, V) for x in G], 1); N = g / (np.linalg.norm(g, axis=1)[:, None] + 1e-9); return lo + V * h, N, I

    def shell(s, pre, inside, grow=.0052, h=.0155, hi_y=9.):
        """A skin of cloth over part of the body (right half, x >= 0): it sinks under the rest where inside(P) falls to 0."""
        a = Animal("shell"); a.parts = [p for p in s.H.body.parts if p[0].startswith(pre)]
        def build():
            lo = np.min([p[1].lo for p in a.parts], 0) - .03; hi = np.max([p[1].hi for p in a.parts], 0) + .03; lo[0] = -2.5 * h
            ax, F = a.field(h, lo, hi); V, I = nets(F); nb = adjacency(I, len(V)); G = [nd.sobel(F, i) / (32 * h) for i in range(3)]; S = lambda X, v: nd.map_coordinates(X, v.T, order=1, mode='nearest')
            for it in range(4): V = V * .5 + .5 * nb(V); g = np.stack([S(x, V) for x in G], 1); V -= (S(F, V) / h / ((g * g).sum(1) + 1e-6))[:, None] * g
            g = np.stack([S(x, V) for x in G], 1); return lo + V * h, g / (np.linalg.norm(g, axis=1)[:, None] + 1e-9), I
        P, N, I = kept("shell %s %s %s" % (s.sex, pre, h), build); m = inside(P); P = P + N * (grow - .011 * (1 - m))[:, None]
        I = I[(m[I].max(1) > .02) & (P[I][:, :, 0].max(1) > 0)]; P = P * 1.; P[:, 0] = np.maximum(P[:, 0], 0); u, j = np.unique(I, return_inverse=True); return P[u], N[u], j.reshape(-1, 3)

    # free-standing surfaces ---------------------------------------------------
    def cap(s, c, up, front, r, tilt=0.):
        """A dome: v 0 at the crown, 1 at its equator; a 0 toward `front`. r = (front, side, height)."""
        u = A(up) / np.linalg.norm(up); f = A(front) - u * (A(front) @ u); f /= np.linalg.norm(f); w = np.cross(u, f); c = A(c)
        if w[0] < 0: w = -w
        def fn(a, v):
            t = v * np.pi / 2; st = np.sin(t)
            return c + f * (np.cos(a) * st * r[0])[:, None] + w * (np.sin(a) * st * r[1])[:, None] + u * (np.cos(t) * r[2])[:, None]
        return Surf(fn, lambda a, v: np.broadcast_to(c, (len(a), 3)) - u * .02, max(r[0], r[1]), np.pi / 2 * np.mean(r))

    def skirt(s, top=.13, length=.5, flare=.16, off=.014, folds=0, amp=.0, pw=1.0, back=0., side=1.):
        """Cloth hanging from the waist at height `top` (torso v): v 0 at the waist, 1 at `length` metres below."""
        T = s.torso; y0 = s.H.hip + top * s.L
        def fn(a, v):
            vt = top - np.clip(v, -.2, 9) * length / s.L; r = T.rad(a, np.maximum(vt, -.02)); rt = np.maximum(r, T.rad(a, np.full(len(a), top)))
            b = .5 - .5 * np.cos(a); vv = np.clip(v, 0, 2)
            R = rt + off + flare * vv ** pw * (1 + back * b) * (np.abs(np.sin(a)) * (side - 1) + 1) + amp * np.sin(a * folds) * ss(.1, .9, vv)
            return np.stack([np.sin(a) * R, y0 - v * length, np.cos(a) * R], 1)
        return Surf(fn, lambda a, v: np.stack([0 * a, y0 - v * length, 0 * a], 1), .15, length)

    def drape(s, top=.20, length=.6, flare=.14, off=.012, folds=11, amp=.034, seed=1, vent=0., open_=0., back=.35, pw=1.25, gather=.15, side=1.):
        """Heavy cloth from the belt: every fold its own width, depth and starting height, valleys sharp and dark.
        vent: how far the cloth tucks in at the middle of the back (radians, 3.14); open_: the front edge (degrees) turns outward."""
        T = s.torso; y0 = s.H.hip + top * s.L; F = Folds(folds, seed, gather=gather)
        def fn(a, v):
            vt = top - np.clip(v, -.2, 9) * length / s.L; r = T.rad(a, np.maximum(vt, -.02)); rt = np.maximum(r, T.rad(a, np.full(len(a), top)))
            b = .5 - .5 * np.cos(a); vv = np.clip(v, 0, 2); q = np.abs((a + np.pi) % (2 * np.pi) - np.pi)
            R = rt + off + flare * vv ** pw * (1 + back * b) * (np.abs(np.sin(a)) * (side - 1) + 1) + amp * F.lift(a, vv) + .004 * ss(.93, 1., vv)
            if vent: R = R - vent * ss(.18, .60, vv) * np.exp(-((np.pi - q) / .13) ** 2)
            if open_: R = R + .014 * ss(.1, .9, vv) * np.exp(-((q - np.radians(open_)) / .10) ** 2)
            return np.stack([np.sin(a) * R, y0 - v * length, np.cos(a) * R], 1)
        S = Surf(fn, lambda a, v: np.stack([0 * a, y0 - v * length, 0 * a], 1), .15, length); S.shade = F.shade; return S

    def collar(s, low=.93, h=.09, lean=.25, r0=.066, rz=.062, back=0.):
        """A standing collar: v 0 at the neck base, 1 at its lip; leans outward, taller behind by `back`."""
        H = s.H; y0 = H.hip + low * s.L; q = .88 if H.F else 1.
        def fn(a, v):
            b = .5 - .5 * np.cos(a); hh = h * (1 + back * b); g = np.clip(v, -.5, 1.5); flare = lean * h * np.sign(g) * np.abs(g) ** 1.6 + .022 * np.clip(-g, 0, 1) * 2
            return np.stack([np.sin(a) * (r0 * q + flare), y0 + g * hh, np.cos(a) * (rz * q + flare) - .012 + .010 * g], 1)
        srf = Surf(fn, lambda a, v: np.stack([0 * a, y0 + v * h, 0 * a - .012], 1), .07, h); srf.up = True; return srf

    def cape(s, top=.90, length=1.0, width=.20, flare=.12, depth=.10, trail=.16, folds=5, amp=.014, shift=0., seed=0):
        """A sheet down the back: a -90..90 across it (0 the middle), v 0 at the shoulders."""
        H = s.H; y0 = H.hip + top * s.L
        F = Folds(folds, seed, spread=np.pi) if seed else None
        def fn(a, v):
            u = a / (np.pi / 2); vv = np.clip(v, 0, 2); w = width + flare * vv
            if F:                                         # it hangs in folds that start at the shoulders and deepen, not in one sheet
                x = shift + u * w; z = -(depth + .02 * ss(0, .25, vv) + trail * vv ** 1.4) + .075 * np.abs(u) ** 2.2 * (1 - .4 * vv) - amp * F.lift(a, vv)
                return np.stack([x, y0 - length * v + .028 * (1 - np.abs(u) ** 2) * (1 - ss(0, .2, vv)), z], 1)
            x = shift + u * w; z = -(depth + .02 * ss(0, .25, vv) + trail * vv ** 1.4) + .075 * np.abs(u) ** 2.2 * (1 - .4 * vv) + amp * np.sin(u * folds * np.pi) * ss(.05, .6, vv)
            return np.stack([x, y0 - length * v + .028 * (1 - np.abs(u) ** 2) * (1 - ss(0, .2, vv)), z], 1)
        S = Surf(fn, lambda a, v: np.stack([shift + a * width / 1.6, y0 - length * v, 0 * a + .2], 1), width / (np.pi / 2), length, two=True)
        if F: S.shade = F.shade
        return S


class Piece:
    """One slot of one outfit, growing as things are laid on it."""
    def __init__(s, cut, name, rigid=None):
        s.cut, s.name, s.rigid = cut, name, rigid; s.q = []; s.n = 0; s.mir = False; s.bone = None
        s.worn, s.mud, s.tone = 0., 0., 0.     # 0 new .. 1 old (weave, grain, scratches, fading); road dust below the knee

    def add(s, P, N, I, col="#888888", kind="cloth", uv=None, d=None, pat="none", tc=None, tw=0., tm=1, glow=0., sway=0., bone=None, one=False, drape=0, worn=None):
        n = len(P); P, N, I = A(P), A(N), np.asarray(I, int)
        g = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); I = I[(g * g).sum(1) > 1e-16]
        arr = lambda x, m=None: np.broadcast_to(np.asarray(x, float), (n,) if m is None else (n, m)).copy()
        bone = bone or s.bone
        if getattr(bone, "skirt", False): drape = 1; sway = bone.free(P) * STIFF.get(kind, 1.)
        C = np.concatenate([arr(rgb(col) if isinstance(col, str) else col, 3), arr(KIND[kind] / 8.)[:, None]], 1)
        w = (s.worn if worn is None else worn) * (.35 if kind in ("glow", "gem", "hair") else 1.); mu = 0. if not s.mud or s.rigid else s.mud * ss(.44, .06, P[:, 1] + .035 * np.sin(P[:, 0] * 31 + P[:, 2] * 23) + .02 * np.sin(P[:, 0] * 77)) * (kind not in ("glow", "gem"))
        if s.tone and kind not in ("glow", "gem"): lum = C[:, :3] @ A([.3, .6, .1]); C[:, :3] = (lum[:, None] + (C[:, :3] - lum[:, None]) * (1 - .26 * s.tone)) * (1 - .16 * s.tone)     # dyes that have seen weather
        if s.mud and not s.rigid:
            wool = np.linalg.norm(C[:, :3] / (C[:, :3].max(1)[:, None] + 1e-6) - [1., .607, .443], axis=1) < .05      # cloth that is dyed per person keeps its hue, or the dye would miss it
            C[:, :3] += (np.where(wool[:, None], C[:, :3] * .62, C[:, :3] * .42 + rgb("#6e5c48") * .30) - C[:, :3]) * mu[:, None]
        T = np.concatenate([arr(rgb(tc) if tc is not None else [0, 0, 0], 3), arr(min(tw / .02, 1))[:, None]], 1)
        X = np.stack([arr(sway), np.where(arr(tm) > .5, 1 - .39 * w, .39 * w), arr(glow), np.ones(n)], 1)
        U = arr(0, 2) if uv is None else A(uv); U2 = np.stack([arr(1. if d is None else d), arr(PAT[pat] + 16 * drape)], 1)
        for side in ((1, -1) if s.mir and not one else (1,)):
            p, nn = P * [side, 1, 1], N * [side, 1, 1]
            if s.rigid: W = None
            elif bone is None: W = s.cut.borrow(p)
            else:
                W = np.zeros((n, len(s.cut.H.keys))); b = bone(P) if callable(bone) else ({bone: 1.} if isinstance(bone, str) else bone)
                for k, w in b.items():
                    if side < 0: k = k[:-2] + {"_r": "_l", "_l": "_r"}.get(k[-2:], k[-2:])
                    W[:, s.cut.H.keys.index(k.replace('*', 'r' if side > 0 else 'l'))] += w
            s.q.append([p, nn, I + s.n, C, U, U2, T, X, W]); s.n += n
        return s

    # cloth and plate -------------------------------------------------------------
    def wrap(s, surf, v0, v1, a0=-180, a1=180, off=.004, nu=28, nv=8, col="#888888", col2=None, tc=None, tw=0., thick=.003, back=False, edges="tb", lip=True, sway=0., gp=1., inside=None, **kw):
        """A fitted band from v0 to v1 (numbers or fn(a)), a0..a1 round. col2 fades in toward v1."""
        f0 = v0 if callable(v0) else (lambda a: 0 * a + v0); f1 = v1 if callable(v1) else (lambda a: 0 * a + v1)
        full = abs(a1 - a0) >= 359.9; ln = max(abs(np.mean(f1(np.linspace(a0, a1, 9)) - f0(np.linspace(a0, a1, 9)))) * surf.mv, .004); e = min(max(tw, .003) / ln, .3)
        t = np.unique(np.concatenate([[0, e], np.linspace(e, 1 - e, max(nv - 1, 2)), [1 - e, 1]])); w = abs(np.radians(a1 - a0)) * surf.ma
        eu = 0 if full else min(max(tw, .003) / w, .25) if "s" in edges else 0
        u = np.linspace(0, 1, nu + 1) if not eu else np.unique(np.concatenate([[0, eu], np.linspace(eu, 1 - eu, nu - 1), [1 - eu, 1]]))
        a = a0 + (a1 - a0) * u; rows, m = [], len(a)
        o = off if callable(off) else (lambda aa, vv: np.full(len(aa), float(off)))
        def ring(tt, sink=0., tilt=0.):
            v = f0(a) + (f1(a) - f0(a)) * tt; p, n = surf.at(a, v, o if not sink else (lambda aa, vv: o(aa, vv) - sink))
            if tilt: p2 = surf.at(a, v + (.004 / surf.mv) * tilt * np.sign(f1(a) - f0(a) + 1e-9), o)[0]; g = p2 - p; g /= np.linalg.norm(g, axis=1)[:, None] + 1e-9; n = n * .5 + g; n /= np.linalg.norm(n, axis=1)[:, None]
            return p, n, tt
        if lip: rows.append(ring(0, thick, -1))
        rows += [ring(x) for x in t]
        if lip: rows.append(ring(1, thick, 1))
        P = np.concatenate([r[0] for r in rows]); N = np.concatenate([r[1] for r in rows]); tt = np.repeat([r[2] for r in rows], m); uu = np.tile(u, len(rows))
        d = np.full(len(P), 1.)
        if "t" in edges: d = np.minimum(d, tt * ln)
        if "b" in edges: d = np.minimum(d, (1 - tt) * ln)
        if "s" in edges and not full: d = np.minimum(d, np.minimum(uu, 1 - uu) * w)
        I = [[i * m + j, i * m + j + 1, (i + 1) * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j] for i in range(len(rows) - 1) for j in range(m - 1)]; I = np.array(I).reshape(-1, 3)
        c = rgb(col) if col2 is None else rgb(col) + (rgb(col2) - rgb(col)) * (tt ** gp)[:, None]
        if surf.shade is not None: ab = np.tile(a, len(rows)); c = c * surf.shade(np.radians(ab), f0(ab) + (f1(ab) - f0(ab)) * tt)[:, None]
        uv = np.stack([(uu - .5) * w, tt * ln * (-1 if surf.up else 1)], 1); sw = sway(uu, tt) if callable(sway) else sway
        s.add(P, N, I, c, uv=uv, d=d, tc=tc, tw=tw, sway=sw, **kw)
        if back or surf.two:
            kw2 = {**kw, "pat": "none"}; s.add(P - N * .0022, -N, I, c * .55 if inside is None else np.broadcast_to(rgb(inside), (len(P), 3)) * .8, uv=uv, d=d, tc=tc, tw=tw, sway=sw, **kw2)
        return s

    def panel(s, surf, pts, off=.007, thick=.0035, bulge=0., ridge=0., rw=14., res=.013, sym=False, col="#888888", col2=None, tc=None, tw=0., back=False, lift=None, uv0=None, gp=1., **kw):
        """A cut plate. pts: (a, v) or (a, v, 1) for a sharp corner; sym: give the right half from top to bottom, both ends on a = 0."""
        pts = [tuple(p) + (0,) * (3 - len(p)) for p in pts]
        if sym: pts = pts + [(-p[0], p[1], p[2]) for p in reversed(pts) if abs(p[0]) > 1e-6]
        M = A([np.radians(1) * surf.ma, surf.mv]); out = []; cs = [i for i, p in enumerate(pts) if p[2]]; Q = A([p[:2] for p in pts]) * M; n = len(Q)
        runs = [(cs[i], cs[(i + 1) % len(cs)]) for i in range(len(cs))] if cs else [(0, 0)]
        for i, j in runs:
            run = Q[np.arange(i, (j if j > i else j + n) + 1) % n]
            ln = np.linalg.norm(np.diff(run, axis=0), axis=1).sum()
            fine = spline(run, 80) if cs else spline(np.concatenate([run[-3:-1], run, run[1:3]]), 60 * 4)
            if not cs: L4 = len(run) + 3; k0, k1 = 2 / L4, (len(run) + 1) / L4; fine = fine[int(k0 * 239):int(k1 * 239) + 1]
            cum = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))]); k = max(int(round(cum[-1] / (res * .62))), 2)
            g = np.linspace(0, cum[-1], k + 1)[:-1]; out.append(np.stack([np.interp(g, cum, fine[:, 0]), np.interp(g, cum, fine[:, 1])], 1))
        E = np.concatenate(out); ar = np.sum(E[:, 0] * np.roll(E[:, 1], -1) - np.roll(E[:, 0], -1) * E[:, 1])
        if ar < 0: E = E[::-1]
        E2 = np.roll(E, -1, 0); seg = E2 - E; L2 = (seg ** 2).sum(1) + 1e-12
        def dist(X):
            t = np.clip(((X[:, None] - E) * seg).sum(2) / L2, 0, 1); return np.sqrt((((E + t[..., None] * seg) - X[:, None]) ** 2).sum(2)).min(1)
        def inside(X):
            y, yy = E[:, 1], E2[:, 1]; c = (y > X[:, None, 1]) != (yy > X[:, None, 1])
            return (c & (X[:, None, 0] < seg[:, 0] * (X[:, None, 1] - y) / (yy - y + 1e-15) + E[:, 0])).sum(1) % 2 == 1
        nrm = np.stack([-seg[:, 1], seg[:, 0]], 1) / np.sqrt(L2)[:, None]; nv = nrm + np.roll(nrm, 1, 0); nv /= np.maximum((nv * nv).sum(1), .35)[:, None] / 2 + 1e-9
        w = max(tw, .0032); ring = E + nv * w; ring = ring[inside(ring)]; ring = ring[dist(ring) > w * .9] if len(ring) else ring
        lo, hi = E.min(0), E.max(0); gx, gy = np.arange(lo[0], hi[0], res), np.arange(lo[1], hi[1], res * .87)
        G = np.array([(x + (res * .5 if j % 2 else 0), y) for j, y in enumerate(gy) for x in gx]).reshape(-1, 2)
        if ridge: G = np.concatenate([G[np.abs(G[:, 0]) > res * .45], np.stack([0 * gy, gy], 1)])
        if len(G): G = G[inside(G)]
        if len(G): G = G[dist(G) > w + res * .4]
        X = np.concatenate([E, ring, G]); D = np.concatenate([np.zeros(len(E)), dist(X[len(E):]) if len(X) > len(E) else []])
        tri = Delaunay(X).simplices; tri = tri[inside(X[tri].mean(1))]
        dm = max(D.max(), 1e-4)
        a, v = X[:, 0] / M[0], X[:, 1] / M[1]; top = off + thick
        bul = bulge * (1 - (1 - np.clip(D / dm, 0, 1)) ** 2)
        def O(extra):
            def f(aa, vv):
                o = np.full(len(aa), float(extra)) if not callable(off) else off(aa, vv) + extra - (0 if not callable(off) else 0)
                if ridge: o = o + ridge * (1 - np.minimum(np.abs(aa) / rw, 1))
                if lift: o = o + lift(aa, vv)
                return o
            return f
        base = 0. if callable(off) else off
        P, N = surf.at(a, v, O(base + thick)); P = P + N * bul[:, None]
        if bulge:                                            # lean the normals with the swell
            gr = np.zeros((len(X), 2)); e = .003
            for q in range(2): dx = np.eye(2)[q] * e; f = lambda Y: np.where(inside(Y), dist(Y), 0); gr[:, q] = bulge * (-(1 - np.clip(f(X + dx) / dm, 0, 1)) ** 2 + (1 - np.clip(f(X - dx) / dm, 0, 1)) ** 2) / (2 * e)
            ta = surf.at(a + .5, v, O(base + thick))[0] - surf.at(a - .5, v, O(base + thick))[0]; tv = surf.at(a, v + .003, O(base + thick))[0] - surf.at(a, v - .003, O(base + thick))[0]
            ta /= np.linalg.norm(ta, axis=1)[:, None] + 1e-9; tv /= np.linalg.norm(tv, axis=1)[:, None] + 1e-9
            N = N - (ta * gr[:, :1] + tv * gr[:, 1:]).clip(-1.2, 1.2); N /= np.linalg.norm(N, axis=1)[:, None]
        m = len(E); ta = surf.at(a[:m] - nrm[:, 0] * .003 / M[0], v[:m] - nrm[:, 1] * .003 / M[1], O(base + thick))[0] - surf.at(a[:m], v[:m], O(base + thick))[0]; ta /= np.linalg.norm(ta, axis=1)[:, None] + 1e-9
        side = N[:m] * .45 + ta; side /= np.linalg.norm(side, axis=1)[:, None]; low = ta * .97 + N[:m] * .1
        c = rgb(col)
        if col2 is not None: tv = (X[:, 1] - lo[1]) / (hi[1] - lo[1] + 1e-9); c = c + (rgb(col2) - c) * (tv ** gp)[:, None]
        else: c = np.broadcast_to(c, (len(X), 3))
        ctr = (lo + hi) / 2 if uv0 is None else A(uv0) * M; uv = (X - ctr) * [1, -1 if surf.up else 1]
        j = np.arange(m); j1 = (j + 1) % m; k = len(X)
        wall = np.concatenate([np.stack([k + j, k + j1, k + m + j], 1), np.stack([k + j1, k + m + j1, k + m + j], 1)])
        # rim: its own vertices, so the edge catches light as a bevel
        P = np.concatenate([P, P[:m], P[:m] - N[:m] * (thick + .002)]); N2 = np.concatenate([N, side, low]); c = np.concatenate([c, c[:m], c[:m]]); uv = np.concatenate([uv, uv[:m], uv[:m]]); D = np.concatenate([D, np.zeros(2 * m)])
        s.add(P, N2, np.concatenate([tri, wall]), c, uv=uv, d=D, tc=tc, tw=tw, **kw)
        if back: s.add(P[:k] - N * thick, -N, tri, c[:k] * .5, uv=uv[:k], d=D[:k], tc=tc, tw=tw, **{**kw, "pat": "none"})
        return s

    # cords, spikes, hair, stones ---------------------------------------------------
    def tube(s, rows, sides=6, n=12, up=(0, 1, 0), flat=1., col="#888888", col2=None, glow=0., glow2=None, gp=1., **kw):
        P, N, I, l = tube([tuple(r) for r in rows], sides, n, up, flat); l = l ** gp
        c = rgb(col) if col2 is None else rgb(col) + (rgb(col2) - rgb(col)) * l[:, None]
        g = glow if glow2 is None else glow + (glow2 - glow) * l
        th = np.tile(np.arange(sides) / sides, n); return s.add(P, N, I, c, uv=np.stack([th * .04, l * .25], 1), glow=g, **kw)

    def line(s, surf, pts, off=.006, r=.002, r1=None, n=0, sides=5, flat=1., **kw):
        """A cord or inlay lying on a surface through (a, v) points."""
        n = n or len(pts) * 5; Q = spline([p[:2] for p in pts], n); P, N = surf.at(Q[:, 0], Q[:, 1], off); rr = np.linspace(r, r if r1 is None else r1, n)
        return s.tube(np.concatenate([P, rr[:, None]], 1), sides, n, up=tuple(N[0]), flat=flat, **kw)

    def blade(s, rows, up, **kw):
        """A crisp four-sided spike, leaf, feather or horn. rows: x, y, f, half width, half thickness; up: the way its face looks."""
        soft = kw.pop("soft", 0.); n = kw.pop("n", (len(rows) - 1) * 4 + 1); R = spline(rows, n); C, w, h = R[:, :3], np.maximum(R[:, 3], .0004), np.maximum(R[:, 4], .0004)
        T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9; up = A(up); up = spline(up, n) if up.ndim > 1 else np.tile(up, (n, 1)); U = up - T * (T * up).sum(1)[:, None]; U /= np.linalg.norm(U, axis=1)[:, None] + 1e-9; S = np.cross(T, U)
        ring = [C + S * w[:, None], C + U * h[:, None], C - S * w[:, None], C - U * h[:, None]]; P, N, I, D, V = [], [], [], [], []; t = np.linspace(0, 1, n); o = 0
        for q in range(4):
            a, b = ring[q], ring[(q + 1) % 4]; nn = np.cross(np.gradient(a, axis=0) + np.gradient(b, axis=0), b - a); nn /= np.linalg.norm(nn, axis=1)[:, None] + 1e-9
            mid = (a + b) / 2 - C; nn[np.einsum('ij,ij->i', nn, mid) < 0] *= -1
            if soft: nn = nn * (1 - soft) + U * soft * (1 if q < 2 and q % 4 in (0, 1) else -1); nn /= np.linalg.norm(nn, axis=1)[:, None] + 1e-9   # rounder: both faces look more alike
            P += [a, b]; N += [nn, nn]; edge = (0., 1.) if q % 2 == 0 else (1., 0.); D += [w * edge[0], w * edge[1]]; V += [np.stack([w * (1 - edge[0]), t * .2], 1), np.stack([w * (1 - edge[1]), t * .2], 1)]
            I += [[o + i, o + i + 1, o + n + i] for i in range(n - 1)] + [[o + i + 1, o + n + i + 1, o + n + i] for i in range(n - 1)]; o += 2 * n
        col2 = kw.pop("col2", None); c = rgb(kw.pop("col", "#888888")); gp = kw.pop("gp", 1.)
        if col2 is not None: c = np.tile(c + (rgb(col2) - c) * (t ** gp)[:, None], (8, 1))
        g2 = kw.pop("glow2", None); g = kw.pop("glow", 0.)
        if g2 is not None: g = np.tile(g + (g2 - g) * t ** 2, 8)
        return s.add(np.concatenate(P), np.concatenate(N), I, c, uv=np.concatenate(V), d=np.concatenate(D), glow=g, **kw)

    def gem(s, at, n, r=.008, h=None, col="#66ccff", glow=.8, setting="#d9a84d", sides=8, long=1., up=(0, 1, 0), **kw):
        """A cut stone in a raised setting."""
        n = A(n) / np.linalg.norm(n); u = A(up) - n * (A(up) @ n); u = u / np.linalg.norm(u) if np.linalg.norm(u) > 1e-3 else np.cross(n, [1, 0, 0]); w = np.cross(u, n); h = h or r * .55; at = A(at); t = np.arange(sides) * 2 * np.pi / sides + np.pi / sides
        ring = lambda q, z: at + (w[None] * np.cos(t)[:, None] + u[None] * np.sin(t)[:, None] * long) * r * q + n * z
        def facet(rings, **k2):
            P, N, I = [], [], []
            for a, b in zip(rings[:-1], rings[1:]):
                for i in range(sides):
                    j = (i + 1) % sides; f = [a[i], a[j], b[j], b[i]]; m = np.cross(f[1] - f[0], f[3] - f[0]) + np.cross(f[2] - f[1], f[3] - f[2]); m /= np.linalg.norm(m) + 1e-12
                    if m @ (np.mean(f, 0) - at + n * .0005) < 0: m = -m
                    o = len(P); P += f; N += [m] * 4; I += [[o, o + 1, o + 2], [o, o + 2, o + 3]]
            s.add(P, N, I, **k2, **kw)
        if setting: facet([ring(1.42, -.001), ring(1.34, h * .35), ring(1.02, h * .42)], col=setting, kind="metal")
        facet([ring(1.02, h * .2), ring(.95, h * .55), ring(.55, h), np.broadcast_to(at + n * h, (sides, 3))], col=col, kind="gem", glow=glow)
        return s

    def stud(s, at, n, r=.004, col="#d9a84d", **kw):
        n = A(n) / np.linalg.norm(n); u = np.cross(n, [0, 1, .2]); u /= np.linalg.norm(u); w = np.cross(n, u); P, N = [A(at) + n * r * .8], [n]; m = 7
        for q, z in ((.72, .55), (1., -.1)):
            for i in range(m): t = 2 * np.pi * i / m; e = u * np.cos(t) + w * np.sin(t); P.append(A(at) + e * r * q + n * r * z); N.append((e * q + n * .5) / np.linalg.norm(e * q + n * .5))
        I = [[0, 1 + i, 1 + (i + 1) % m] for i in range(m)] + [x for i in range(m) for x in ([1 + i, 1 + m + i, 1 + (i + 1) % m], [1 + (i + 1) % m, 1 + m + i, 1 + m + (i + 1) % m])]
        return s.add(P, N, I, col, **{"kind": "metal", **kw})

    def studs(s, surf, pts, off=.006, r=.0035, **kw):
        for a, v in pts: p, n = surf.at(a, v, off); s.stud(p[0], n[0], r, **kw)
        return s

    def gem_on(s, surf, a, v, off=.010, **kw):
        p, n = surf.at(a, v, off); return s.gem(p[0], n[0], **kw)

    def buckle(s, surf, a, v, off=.008, w=.020, h=.017, col="#d9a84d", r=.0022, **kw):
        """A little square frame and its pin."""
        p, n = surf.at(a, v, off); p, n = p[0], n[0]; u = A([0, 1, 0]) - n * n[1]; u /= np.linalg.norm(u); e = np.cross(u, n); c = [p + e * x * w / 2 + u * y * h / 2 for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4): a_, b_ = c[i], c[(i + 1) % 4]; s.tube([tuple(a_) + (r,), tuple(b_) + (r,)], 4, 2, up=tuple(n), col=col, kind="metal", **kw)
        return s.tube([tuple(p - e * w * .5 + n * .002) + (r * .7,), tuple(p + e * w * .45 + n * .003) + (r * .6,)], 4, 2, up=tuple(n), col=col, kind="metal", **kw)

    def glove(s, grow=.003, **kw):
        P, N, I = s.cut.glove(grow); old = s.mir; s.mir = True; u = P @ A([0, 0, 1]); s.add(P, N, I, uv=np.stack([u, P @ s.cut.H.down], 1), bone="hand_*", **kw); s.mir = old; return s

    # -------------------------------------------------------------------------------
    def arrays(s):
        c = [np.concatenate([q[i] for q in s.q]) for i in range(8)]; W = None if s.rigid else np.concatenate([q[8] for q in s.q]); return c, W


STIFF = {"metal": .30, "bone": .45, "leather": .75}   # how much of the swing a hanging plate takes


def free(d):
    """Metres of cloth hanging below where it is held, easing in at the top."""
    d = np.maximum(d, 0); return d * d / (d + .12)


def skirt_weights(H):
    """Skirts and coat tails hang from the hips alone: cloth_flow.gdshaderinc lays them over the legs."""
    def f(P): return {"hips": 1. + 0 * P[:, 1]}
    f.skirt = True; f.free = lambda P: free(H.hip + .10 - P[:, 1]); return f


def openness(pieces, body=None):
    """Creases between layers, read off a blurred grid of everything worn."""
    allP = np.concatenate([q[0] + 0 for p in pieces for q in p.q] + ([body] if body is not None else [])); lo = allP.min(0) - .1; h = .011
    G = np.zeros(np.ceil((allP.max(0) + .1 - lo) / h).astype(int), np.float32); G[tuple(((allP - lo) / h).astype(int).T)] = 1; G = nd.gaussian_filter(G, 1.25)
    for p in pieces:
        for q in p.q:
            x = (q[0] + q[1] * .020 - lo) / h - .5; y = (q[0] + q[1] * .042 - lo) / h - .5
            d = nd.map_coordinates(G, x.T, order=1) * .65 + nd.map_coordinates(G, y.T, order=1) * .55; q[7][:, 3] = np.clip(1.06 - d * 1.75, .12, 1)


class Book:
    """Meshes on their way to Godot (bake_people.gd reads this)."""
    def __init__(s): s.head, s.blob = [], []

    def mesh(s, path, surfaces, pivots=None):
        e = {"path": path, "surfaces": [], "pivots": pivots or []}
        for name, most, arr in surfaces:
            flip = A([1, 1, -1]); P, N, I = arr["P"] * flip, arr["N"] * flip, arr["I"]
            g = np.einsum('ij,ij->i', np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]), N[I[:, 0]] + N[I[:, 1]] + N[I[:, 2]]); I = np.where((g > 0)[:, None], I[:, ::-1], I)
            keys = []; arr = {**arr, "P": P, "N": N, "I": I}
            for k, v in arr.items():
                t = {"I": "<i4", "B": "<i4", "T": "u1", "X": "u1"}.get(k, "<f4")
                if t == "u1": v = np.clip(np.round(v * 255), 0, 255)
                v = np.ascontiguousarray(v).astype(t); keys.append([k, v.shape[1], v.nbytes]); s.blob.append(v.tobytes())
            e["surfaces"].append({"name": name, "most": most, "n": len(P), "keys": keys})
        s.head.append(e)

    def piece(s, path, p):
        (P, N, I, C, U, U2, T, X), W = p.arrays(); H = p.cut.H; arr = dict(P=P, N=N, I=I, C=C, U=U, U2=U2, T=T, X=X)
        if p.rigid: arr["P"] = P - H.body.pivots[p.rigid][1]
        else:
            b = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, b, 1); w[w < .03] = 0; arr["B"] = b; arr["W"] = w / w.sum(1)[:, None]
        s.mesh(path, [("finery", 0, arr)], []); return len(I)

    def save(s, path):
        j = json.dumps(s.head).encode(); open(path, "wb").write(len(j).to_bytes(4, "little") + j + b"".join(s.blob))
