"""Things and creatures of the three towns' stories, into models/quest/<id>.res.

    bash tools/sculpt/bake_town_things.sh [id ...]

Uses the monster sculptor (beast.py): turned, cut and woven parts straight into
triangles, and for living things a sculpted skin on bones. Same space: x right,
y up, f forward, metres, feet on 0. `glow` is the light one of them gives off.
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from beast import *

PI = np.pi
RECIPES = {}
WOOD, DARKWOOD, REED, ROPE = V3(.40, .27, .17), V3(.22, .15, .11), V3(.62, .52, .30), V3(.70, .60, .42)
IRON, BRASS, BRICK, WAX = V3(.25, .26, .29), V3(.72, .53, .24), V3(.17, .15, .16), V3(.93, .84, .62)
MOSS, WEED, PAPER, RED = V3(.27, .35, .17), V3(.20, .30, .21), V3(.88, .82, .68), V3(.62, .16, .13)
BLUE, CREAM, LEATHER, GLASS = V3(.18, .38, .60), V3(.90, .85, .74), V3(.36, .23, .15), V3(.62, .80, .74)
MARSH, FLAME, SEA = [.42, 1., .62], [1., .70, .32], [.38, .78, 1.]


def recipe(f): RECIPES[f.__name__] = f; return f


def basis(yaw=0., pitch=0., roll=0.): return turn(yaw, pitch, roll)


class Thing(Beast):
    """A thing at rest: one bone, hard parts, and a skin only where something was sculpted."""
    def __init__(s, name, glow=None, lamp=None):
        super().__init__(name, {"shape": {}, "colors": {"skin": (.5, .5, .5)}, "plan": "thing"}); s.pivot("root_", "", (0, 0, 0)); s.at_mouth = V3(0, 0, 0)
        if glow is not None: s.meta["glow"] = list(glow)
        if lamp is not None: s.meta["lamp"] = lamp                              # [x, y, f, metres]

    def write(s, path, tris=7000):
        if not s.parts:                                                        # nothing sculpted: a speck inside the thing
            s.P, s.N, s.I, s.open = V3(0, .05, 0) + np.eye(3) * 1e-4, np.eye(3), np.array([[0, 1, 2]]), np.ones(3)
            s.C, s.code, s.lim, s.B, s.W = np.zeros((3, 3)), np.zeros(3), np.zeros(3), np.zeros((3, 4), int), np.tile([1., 0, 0, 0], (3, 1))
        lift = lambda c: np.clip(A(c), 0, 1) ** .72                             # paint is made for daylight; these are seen by lamp and at night
        if not isinstance(s, Living):
            for items in s.solid.values():
                for i in items: i["C"] = lift(i["C"])
        super().write(path, tris)

    def lathe(s, rows, at=(0, 0, 0), col=WOOD, kind=HORN, seg=20, M=None, cols=None, wob=0., surf="extra", bone="root_", squash=1.):
        """Turned on a wheel. rows: radius, height. A sharp edge is two equal rows."""
        rows = A(rows); n = len(rows); M = np.eye(3) if M is None else M; P, N, C, I = [], [], [], []; T = np.zeros((n, 2))
        for i in range(n):
            a, b = rows[max(i - 1, 0)], rows[min(i + 1, n - 1)]
            if i and np.allclose(rows[i], rows[i - 1]): a = rows[i]
            if i < n - 1 and np.allclose(rows[i], rows[i + 1]): b = rows[i]
            T[i] = b - a
        for i in range(n):
            nr, ny = T[i][1], -T[i][0]; ln = np.hypot(nr, ny) + 1e-9; w = s.rng.normal(size=2) * wob
            for k in range(seg):
                a = 2 * PI * k / seg; q = V3(np.cos(a) * rows[i][0] + w[0], rows[i][1], np.sin(a) * rows[i][0] * squash + w[1]); P.append(A(at) + q @ M); N.append(V3(np.cos(a) * nr / ln, ny / ln, np.sin(a) * nr / ln) @ M)
                C.append(A(col if cols is None else cols[i])[:3])
        for i in range(n - 1):
            if np.allclose(rows[i], rows[i + 1]): continue
            for k in range(seg): a, b = i * seg + k, i * seg + (k + 1) % seg; I += [[a, b, a + seg], [b, b + seg, a + seg]]
        s.mesh(P, N, I, bone, col, kind, cols=C, surf=surf)

    def block(s, c, h, col=WOOD, kind=BARK, M=None, e=.008, wear=.0, surf="extra", bone="root_", shade=.10):
        """A sawn or cast piece: half sizes h, edges rounded by e, corners worn a little out of true."""
        h = A(h); M = np.eye(3) if M is None else M; e = min(e, h.min() * .9); P, N, C, I = [], [], [], []; g = [-1., -1., 1., 1.]
        off = {(i, j, k): s.rng.normal(size=3) * wear for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)}
        for ax in range(3):
            for sg in (-1, 1):
                b = len(P); u, v = (ax + 1) % 3, (ax + 2) % 3
                for i in range(4):
                    for j in range(4):
                        q = np.zeros(3); q[ax] = sg; q[u], q[v] = g[i], g[j]; core = q * (h - e); n = np.zeros(3); n[ax] = sg
                        if i in (0, 3): n[u] = g[i]
                        if j in (0, 3): n[v] = g[j]
                        n = unit(n); p = core + n * e + off[tuple(int(x) for x in np.sign(q))]; P.append(A(c) + p @ M); N.append(n @ M); C.append(A(col)[:3] * (1 + shade * (1 if n[1] > .5 else (-.6 if n[1] < -.5 else 0)) + s.rng.normal() * .02))
                for i in range(3):
                    for j in range(3): a = b + i * 4 + j; I += [[a, a + 1, a + 4], [a + 1, a + 5, a + 4]]
        s.mesh(P, N, I, bone, col, kind, cols=np.clip(C, 0, 1), surf=surf)

    def rope(s, pts, r, col=ROPE, turns=26., bone="root_", strands=3, n=0):
        """Laid rope: strands wound round one another."""
        L = np.linalg.norm(np.diff(A(pts), axis=0), axis=1).sum(); n = n or int(max(10, min(L / r * 1.1, 90))); C = spline(A(pts), n); T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        up = V3(0, 1, 0) if abs(T[0][1]) < .9 else V3(1, 0, 0); X = np.cross(T, up); X /= np.linalg.norm(X, axis=1)[:, None] + 1e-9; Y = np.cross(T, X)
        for k in range(strands):
            a = 2 * PI * k / strands + np.linspace(0, L / (r * 5) * 2 * PI, n); q = C + (X * np.cos(a)[:, None] + Y * np.sin(a)[:, None]) * r * .52; s.tube([tuple(p) + (r * .60,) for p in q], bone, A(col) * (1 - .10 * k), None, FUR, sides=5, n=n)

    def flame(s, at, h, r, bone="root_"):
        s.lathe([(.0, -.02 * h), (r * .62, .06 * h), (r, .24 * h), (r * .82, .45 * h), (r * .42, .72 * h), (.0008, h)], at, (1, 1, 1), surf="glow", seg=10, squash=.8, bone=bone)

    def candle(s, at, h, r, lit=False, col=WAX, drips=5):
        at = A(at); w = [(r * 1.04, 0), (r, .1 * h), (r * .98, h * .93), (r * 1.06, h * .985), (r * .86, h), (r * .5, h * .975), (0, h * .97)]; s.lathe(w, at, col, SLIME, seg=14, cols=[A(col) * .86, A(col) * .95, A(col), light(col, .3), light(col, .4), light(col, .3), light(col, .2)])
        for i in range(drips):
            a = s.rng.uniform(0, 2 * PI); d = V3(np.cos(a), 0, np.sin(a)); l = h * s.rng.uniform(.2, .75); b = at + d * r * 1.0
            s.tube([tuple(b + V3(0, h * .985, 0)) + (r * .10,), tuple(b + V3(0, h * .985 - l * .6, 0)) + (r * .10,), tuple(b + V3(0, h * .985 - l, 0) + d * r * .05) + (r * .17,), tuple(b + V3(0, h * .985 - l - r * .2, 0)) + (r * .04,)], "root_", light(col, .15), None, SLIME, sides=6, n=8)
        s.tube([tuple(at + V3(0, h * .96, 0)) + (r * .07,), tuple(at + V3(r * .06, h + r * .5, 0)) + (r * .06,)], "root_", (.08, .06, .05), None, HORN, sides=5, n=3)
        if lit: s.flame(at + V3(r * .06, h + r * .30, 0), r * 3.0, r * .62)

    def weave(s, rows, at=(0, 0, 0), col=REED, seg=22, r=.012):
        """Basketwork over a turned shape: upright stakes and weavers going in and out."""
        R = spline(A(rows), 24); at = A(at); L = R[:, 1].max() - R[:, 1].min(); H = np.arange(R[:, 1].min() + r, R[:, 1].max(), r * 2.0); rad = lambda y: np.interp(y, R[:, 1], R[:, 0])
        for k in range(seg):
            a = 2 * PI * k / seg; ys = np.linspace(R[0, 1], R[-1, 1], 7); s.tube([tuple(at + V3(np.cos(a) * rad(y), y, np.sin(a) * rad(y))) + (r * .7,) for y in ys], "root_", A(col) * .78, None, BARK, sides=4, n=8)
        for j, y in enumerate(H):
            n = seg * 2 + 1; an = np.linspace(0, 2 * PI, n); q = rad(y) + r * .75 * np.cos(an * seg + PI * (j % 2)); c = A(col) * (1 + s.rng.normal() * .07)
            s.tube([tuple(at + V3(np.cos(a) * w, y, np.sin(a) * w)) + (r,) for a, w in zip(an, q)], "root_", c, None, BARK, sides=4, n=n)

    def doll(s, at, h=.22, yaw=0., plait=True, boots=False, wave=False):
        """An eelgrass doll, woven by something with no hands."""
        at = A(at); M = basis(yaw); k = h / .22; q = lambda *p: at + (A(p) * k) @ M; T = lambda pts, r, c=WEED, **kw: s.tube([tuple(q(*p[:3])) + (p[3] * k if len(p) > 3 else r * k,) for p in pts], "root_", c, None, BARK, sides=6, n=len(pts) * 3, **kw); lt = light(WEED, .25)
        for i in range(7):                                                     # a skirt of loops
            a = 2 * PI * i / 7; T([(0, .10, 0), (np.cos(a) * .035, .06, np.sin(a) * .035), (np.cos(a) * .055, .004, np.sin(a) * .05)], .011, mix(WEED, REED, .2 * (i % 3)))
        T([(0, .06, 0, .024), (0, .12, 0, .030), (0, .15, 0, .016)], .02, lt); s.ball(q(0, .182, 0), A([.030, .034, .030]) * k, "root_", light(WEED, .32), BARK, seg=9, rings=6)
        for i in range(5): a = -.9 + i * .45; T([(np.sin(a) * .031, .175, np.cos(a) * -.012), (np.sin(a) * .024, .214, -.004), (np.sin(a) * -.01, .212, -.026)], .006, WEED * .7)
        T([(.028, .140, 0), (.065, .150 if wave else .115, .012), (.085, .205 if wave else .075, .02)], .009, lt); T([(-.028, .140, 0), (-.060, .112, .012), (-.070, .070, .03)], .009, lt)
        if wave: s.ball(q(.088, .214, .02), .012 * k, "root_", lt, BARK, seg=7, rings=5)
        if plait:
            for j in range(3): T([(np.sin(i * 1.3 + j * 2.1) * .009, .205 - i * .016, -.034 - np.cos(i * 1.3 + j * 2.1) * .006) for i in range(7)], .007, WEED * (.55 + .1 * j))
        if boots:
            for x in (-.022, .022): T([(x, .035, 0), (x, .010, 0), (x, .010, .035)], .014, LEATHER)
        for x in (-.011, .011): s.ball(q(x, .186, .029), .0045 * k, "root_", (.04, .05, .05), HORN, seg=6, rings=4)

    def shoe(s, at, l, col, yaw=0., boot=False):
        at = A(at); M = basis(yaw); q = lambda *p: at + (A(p) * l) @ M; R = lambda y, z, w, u: tuple(q(0, y, z)) + (w * l,)
        s.block(q(0, .035, .0), A([.17, .035, .50]) * l, A(col) * .45, HORN, M, e=.03 * l); s.ball(q(0, .13, .24), A([.17, .12, .27]) * l, "root_", col, SKIN, seg=12, rings=8, basis=M)
        s.ball(q(0, .15, -.12), A([.155, .15, .36]) * l, "root_", col, SKIN, seg=12, rings=8, basis=M); hh = .62 if boot else .36
        s.lathe([(.15 * l, 0), (.145 * l, hh * .5 * l), (.165 * l, hh * l), (.150 * l, hh * l), (.12 * l, hh * .55 * l), (.0, hh * .5 * l)], q(0, .10, -.26), col, SKIN, seg=12, cols=[A(col), A(col), light(col, .15), A(col) * .5, A(col) * .25, A(col) * .2])
        for i in range(3): s.tube([tuple(q(-.09, .25 + .03 * i, .10 - .09 * i)) + (.014 * l,), tuple(q(0, .285 + .035 * i, .10 - .09 * i)) + (.014 * l,), tuple(q(.09, .25 + .03 * i, .10 - .09 * i)) + (.014 * l,)], "root_", CREAM, None, FUR, sides=4, n=5)

    def moss(s, n, box, r=.03, col=MOSS):
        lo, hi = A(box[0]), A(box[1])
        for _ in range(n): p = s.rng.uniform(lo, hi); s.ball(p, A([1, .5, 1]) * r * s.rng.uniform(.6, 1.5), "root_", A(col) * s.rng.uniform(.75, 1.25), FUR, seg=7, rings=5)

    def done(s, path, tris=6000): s.tris = tris; super().done(path)


# ------------------------------------------------------------------- Stillreed

@recipe
def glow_jar():
    s = Thing("glow_jar", MARSH, [0, .95, 0, 4.0])
    for i in range(3):
        a = 2 * PI * i / 3 + .3; d = V3(np.cos(a), 0, np.sin(a)); s.tube([tuple(d * .34 + V3(0, -.25, 0)) + (.026,), tuple(d * .20 + V3(0, .45, 0)) + (.022,), tuple(-d * .10 + V3(0, 1.02, 0)) + (.016,)], "root_", WOOD * .8, WOOD, BARK, sides=6, n=8)
    s.rope([V3(np.cos(a) * .165, .62 + .01 * np.sin(a * 3), np.sin(a) * .165) for a in np.linspace(0, 6.6, 16)], .016); s.weave([(.10, .64), (.19, .69), (.215, .78), (.20, .84)], r=.011, seg=18)
    s.lathe([(.12, .70), (.175, .76), (.185, .90), (.155, 1.05), (.10, 1.13), (.095, 1.17), (.115, 1.20), (.098, 1.205)], (0, 0, 0), GLASS, HORN, surf="crystal", seg=22)
    for i in range(16): a, h, r = s.rng.uniform(0, 6.28), s.rng.uniform(.80, 1.06), s.rng.uniform(.02, .10); s.ball((np.cos(a) * r, h, np.sin(a) * r), s.rng.uniform(.018, .045), "root_", (1, 1, 1), surf="glow", seg=8, rings=5)
    s.lathe([(.0, 1.27), (.06, 1.262), (.115, 1.225), (.125, 1.195), (.11, 1.19), (0, 1.19)], (0, 0, 0), REED * .8, BARK); s.ball((0, 1.28, 0), .024, "root_", WOOD, BARK, seg=8, rings=5)
    s.moss(9, ((-.2, .62, -.2), (.2, .68, .2)), .026)
    for i in range(7): a = s.rng.uniform(0, 6.28); r = s.rng.uniform(.3, .45); x, z = np.cos(a) * r, np.sin(a) * r; h = s.rng.uniform(.7, 1.3); s.tube([(x, -.2, z, .012), (x + .03, h * .6, z, .009), (x + .10 * np.cos(a), h, z + .10 * np.sin(a), .001)], "root_", MOSS, REED, BARK, sides=4, n=8, flat=.4)
    return s


@recipe
def clapper():
    s = Thing("clapper"); M = basis(.35, .12, 0); q = lambda *p: V3(0, .24, 0) + A(p) @ M
    s.tube([tuple(q(0, 0, -.62)) + (.030,), tuple(q(0, 0, -.2)) + (.036,), tuple(q(0, 0, .22)) + (.045,)], "root_", IRON, IRON * .8, METAL, sides=12, n=8); s.ball(q(0, 0, .36), (.135, .135, .165), "root_", IRON * .85, METAL, seg=18, rings=12, basis=M); s.ball(q(0, 0, .53), (.055, .055, .07), "root_", IRON * .7, METAL, seg=12, rings=8, basis=M)
    s.tube([tuple(q(np.sin(a) * .07, np.cos(a) * .07, -.68)) + (.018,) for a in np.linspace(0, 6.28, 12)], "root_", IRON, None, METAL, sides=7, n=18)
    for i, c in enumerate([(.42, .30, .30), (.34, .38, .30), (.52, .46, .34), (.30, .32, .42)]):              # blankets, folded back
        P = []; w = .40 + .07 * i; y = .02 + .030 * (3 - i)
        for a in np.linspace(-1.5, 1.5, 12): P.append([V3(np.sin(a) * w * (1 + .03 * np.sin(z * 14 + i)), y + .13 * (abs(np.sin(a)) ** 3) + .014 * np.sin(z * 23 + a * 4 + i), z * (.95 - .06 * i)) for z in np.linspace(-.85, .80, 14)])
        s.shell(P, "root_", V3(*c), FUR, edge=light(V3(*c), .2), thick=.006)
    s.rope([tuple(q(.05, .02, -.5)), tuple(q(.16, -.02, -.44)), tuple(q(.26, -.10, -.40))], .006); s.block(q(.34, -.125, -.38), (.10, .003, .06), PAPER, SKIN, basis(.6, .1, .1), e=.002)
    for i in range(4): s.tube([tuple(q(.27 + .04 * i * .5, -.117, -.41 + .02 * i)) + (.0022,), tuple(q(.34 + .03 * (i % 2), -.117, -.36 + .02 * i)) + (.0022,)], "root_", (.25, .14, .08), None, HORN, sides=4, n=3)
    return s


@recipe
def drowned_door():
    s = Thing("drowned_door")
    for j, (x, z, yaw, lean, c) in enumerate(((-1.15, -.10, .10, -.05, (.24, .38, .40)), (0, 0, -.06, .04, (.48, .24, .19)), (1.2, .05, .02, -.02, (.44, .40, .24)))):
        M = basis(yaw, lean, .03 * (j - 1)); q = lambda *p: V3(x, 0, z) + A(p) @ M; c = V3(*c)
        for sx in (-.50, .50): s.block(q(sx, .95, 0), (.055, 1.15, .06), DARKWOOD, BARK, M, .012, .004)
        s.block(q(0, 2.06, 0), (.62, .06, .075), DARKWOOD, BARK, M, .012, .005); s.block(q(0, .02, .02), (.56, .05, .10), DARKWOOD * .8, BARK, M, .014, .005)
        for k in range(5): s.block(q(-.352 + .176 * k, 1.03, .0), (.084, .97, .026), c * s.rng.uniform(.88, 1.12), BARK, M, .007, .002)
        for y in (.42, 1.62): s.block(q(0, y, .034), (.42, .055, .014), c * .7, BARK, M, .006); s.block(q(-.33, y, .050), (.12, .022, .006), IRON, METAL, M, .004)
        s.block(q(.33, 1.02, .034), (.035, .09, .008), BRASS * .8, METAL, M, .004); s.ball(q(.33, 1.03, .075), (.034, .034, .030), "root_", light(BRASS, .35), METAL, seg=12, rings=8, basis=M)     # somebody polishes them
        s.moss(16, (q(-.52, .0, -.08), q(.52, .20, .10)), .035, WEED)
        for k in range(6): xx = s.rng.uniform(-.5, .5); s.tube([tuple(q(xx, .30 + .2 * s.rng.random(), .05)) + (.008,), tuple(q(xx + .03, .1, .08)) + (.010,), tuple(q(xx + .06, -.02, .16)) + (.002,)], "root_", WEED, MOSS, SLIME, sides=4, n=6, flat=.4)
    # what is left of the street they stood on: one long sill, a worn step, slabs going under the sand
    SILL = V3(.50, .49, .44)
    s.block((0, -.10, .02), (1.86, .10, .24), SILL * .82, STONE, basis(.02, 0, .008), .03, .012)
    for j, (x, z, w, l, yaw) in enumerate(((-1.18, .44, .46, .20, .06), (.02, .47, .50, .22, -.04), (1.22, .43, .44, .19, .09))):
        s.block((x, -.17, z), (w, .10, l), SILL * (.74 + .06 * j), STONE, basis(yaw, .03, .02), .035, .014)
        s.block((x + .1 * (j - 1), -.27, z + .42), (w * .9, .09, l), SILL * .66, STONE, basis(-yaw * 2, .06, .03), .035, .014)
    s.block((0, -.55, 0), (1.80, .38, .20), SILL * .6, STONE, e=.04, wear=.014)     # goes on down, for a bank that slopes
    return s


@recipe
def shoe_row():
    s = Thing("shoe_row"); x = -1.25; cs = [(.42, .26, .16), (.25, .32, .30), (.50, .20, .16), (.30, .24, .20), (.46, .38, .22), (.20, .22, .30), (.36, .20, .13), (.24, .19, .16)]
    s.block((0, .02, 0), (1.42, .03, .24), WOOD * .8, BARK, e=.01, wear=.006)
    for i in range(8):
        l = .13 + .022 * i
        for sx in (-1, 1): s.shoe((x + sx * l * .20, .05, .01 * sx), l, V3(*cs[i]), s.rng.uniform(-.05, .05) , boot=i in (3, 6, 7))
        x += .27 + .022 * i
    s.moss(10, ((-1.4, .0, -.26), (1.4, .03, .26)), .03, WEED); return s


@recipe
def laid_table():
    s = Thing("laid_table"); H = .74
    for k in range(5): s.block((-.40 + .20 * k, H, 0), (.097, .022, .78), WOOD * s.rng.uniform(.85, 1.1), BARK, e=.006, wear=.003)
    for sx in (-1, 1):
        s.block((sx * .42, H - .07, 0), (.02, .045, .68), DARKWOOD, BARK, e=.006)
        for sz in (-1, 1): s.tube([(sx * .42, H - .03, sz * .66, .034), (sx * .43, .4, sz * .67, .028), (sx * .45, -.05, sz * .69, .036)], "root_", DARKWOOD, None, BARK, sides=8, n=9)
    pl = [(.03, .0), (.085, .004), (.125, .022), (.122, .027), (.08, .011), (0, .010)]
    for i, (x, z) in enumerate(((-.27, -.38), (.27, -.34), (-.27, .36), (.27, .38))):
        at = V3(x, H + .022, z)
        if i == 2:                                                             # the shell that tries to be a plate
            G = [[at + V3(np.sin(a) * r * .12 * (1 + .04 * np.cos(a * 8)), .030 * r * r + .003 * np.cos(a * 16) * r, -np.cos(a) * r * .10 + .02) for a in np.linspace(-2.6, 2.6, 26)] for r in np.linspace(.05, 1, 8)]
            col = np.array([mix((.12, .15, .30), (.62, .70, .78), ss(.2, 1., r) * (.6 + .4 * np.cos(r * 28))) for r in np.linspace(.05, 1, 8) for _ in range(26)]); s.shell(G, "root_", BLUE, HORN, thick=.006, C=col)
            for k in range(8): a = 2 * PI * k / 8; s.ball(at + V3(np.cos(a) * .085, .026, np.sin(a) * .072 + .02), (.008, .003, .005), "root_", BLUE, HORN, seg=6, rings=4)
        else:
            s.lathe(pl, at, CREAM, HORN, seg=28)
            for k in range(12): a = 2 * PI * k / 12; s.ball(at + V3(np.cos(a) * .108, .0195, np.sin(a) * .108), (.010, .003, .006), "root_", BLUE, HORN, seg=6, rings=4)
        s.lathe([(.022, 0), (.032, .01), (.036, .06), (.040, .085), (.035, .085), (.030, .02), (0, .015)], at + V3(.16 * -np.sign(x), 0, .06), light(LEATHER, .25), HORN, seg=16)
        for t, dx in ((1, .155), (0, -.155)): s.tube([tuple(at + V3(dx, .004, .07)) + (.005,), tuple(at + V3(dx, .005, -.02)) + (.004,), tuple(at + V3(dx, .008, -.07)) + (.010 if t else .006,), tuple(at + V3(dx, .006, -.10)) + (.002,)], "root_", V3(.62, .60, .56), None, METAL, sides=6, n=8, flat=.4)
    s.lathe([(.05, 0), (.075, .03), (.07, .10), (.045, .15), (.055, .17), (.048, .17), (.03, .12), (0, .1)], (0, H + .022, 0), V3(.35, .45, .42), HORN, seg=20)
    for i in range(5): a = 1.3 * i; s.tube([(0, H + .13, 0, .004), (.03 * np.cos(a), H + .26, .03 * np.sin(a), .004), (.09 * np.cos(a), H + .36, .09 * np.sin(a), .001)], "root_", MOSS, None, BARK, sides=4, n=6); s.ball((.09 * np.cos(a), H + .36, .09 * np.sin(a)), (.018, .012, .018), "root_", (.82, .80, .92), FUR, seg=7, rings=5)
    s.moss(12, ((-.5, -.05, -.75), (.5, .05, .75)), .04, WEED); return s


@recipe
def bell_rope():
    s = Thing("bell_rope"); pts = [V3(np.cos(a) * (.10 + .045 * a), .05 + .006 * a, np.sin(a) * (.10 + .045 * a)) for a in np.linspace(0, 9.5, 26)]; e = pts[-1]
    pts += [e + V3(.12, .06, .16), e + V3(.05, .02, .42), e + V3(-.12, .02, .66)]; s.rope(pts, .034, RED, n=110); f = pts[-1]
    for i in range(22): d = unit(V3(-.6 + s.rng.normal() * .35, .02 + abs(s.rng.normal()) * .12, 1 + s.rng.normal() * .2)); s.tube([tuple(f) + (.012,), tuple(f + d * .10) + (.011,), tuple(f + d * .24 + V3(0, -.04, 0)) + (.002,)], "root_", RED * s.rng.uniform(.8, 1.15), light(RED, .2), FUR, sides=4, n=6)
    s.block((-.02, .03, 0), (.55, .03, .42), WOOD * .75, BARK, e=.01, wear=.008); s.doll((-.36, .06, .44), .34, .3, True, False, True); return s


@recipe
def eel_doll():
    s = Thing("eel_doll"); s.doll((0, 0, 0), .30, 0, True, False, True); return s


@recipe
def blow_reed():
    s = Thing("blow_reed", (1, 1, 1)); R = lambda h: .055 - .006 * np.sin(h * 9)
    s.tube([(0, -.3, 0, .062), (0, .3, 0, .058), (.01, .8, .01, .052), (.0, 1.28, .0, .048)], "root_", REED * .75, REED * 1.1, BARK, sides=12, n=14)
    for y in (.12, .52, .90): s.lathe([(.056, y - .02), (.068, y), (.056, y + .02)], (0, 0, 0), REED * .7, BARK, seg=14)
    s.lathe([(.049, 1.20), (.060, 1.25), (.072, 1.34), (.064, 1.345), (.038, 1.24), (0, 1.22)], (0, 0, 0), light(REED, .2), HORN, seg=18, cols=[REED, REED, light(REED, .3), light(REED, .1), DARKWOOD, DARKWOOD * .5])
    for y in (1.02, 1.09): s.lathe([(.050, y - .024), (.063, y - .018), (.063, y + .018), (.050, y + .024)], (0, 0, 0), (1, 1, 1), surf="glow", seg=18)
    s.rope([V3(np.cos(a) * .062, .66 + .008 * a, np.sin(a) * .062) for a in np.linspace(0, 19, 60)], .010, n=90)
    for i in range(6): a = 1.05 * i + .4; h = s.rng.uniform(.6, 1.15); x, z = np.cos(a) * .13, np.sin(a) * .13; s.tube([(x * .6, -.2, z * .6, .013), (x, h * .5, z, .011), (x * 2.0, h, z * 2.0, .001)], "root_", MOSS, REED, BARK, sides=4, n=9, flat=.35)
    s.moss(8, ((-.12, -.02, -.12), (.12, .05, .12)), .04); return s


@recipe
def bell_pull():
    s = Thing("bell_pull", (1, 1, 1)); s.tube([(0, -.1, -.30, .06), (.01, 1.2, -.30, .052), (-.01, 2.25, -.28, .046)], "root_", WOOD * .8, WOOD, BARK, sides=9, n=10); s.tube([(0, 2.12, -.34, .038), (0, 2.18, -.1, .036), (0, 2.14, .10, .030)], "root_", WOOD, None, BARK, sides=8, n=8)
    s.tube([(0, 1.72, -.28, .024), (0, 1.95, -.14, .022), (0, 2.13, -.04, .022)], "root_", WOOD * .9, None, BARK, sides=7, n=6); M = basis(PI / 2); s.lathe([(.0, -.02), (.055, -.02), (.045, 0), (.055, .02), (0, .02)], (0, 2.08, .04), IRON, METAL, seg=18, M=basis(0, 0, PI / 2))
    s.rope([(0, 2.06, .095), (.01, 1.6, .10), (0, 1.05, .095)], .018); s.tube([(0, 1.55, .10, .030), (0, 1.40, .10, .046), (0, 1.15, .097, .046), (0, 1.0, .095, .028)], "root_", RED, RED * .85, FUR, sides=10, n=12, ridge=.10)
    for y in (1.62, .93): s.lathe([(.022, y - .03), (.040, y - .02), (.040, y + .02), (.022, y + .03)], (0, 0, .097), (1, 1, 1), surf="glow", seg=14)
    s.lathe([(0, .74), (.030, .76), (.042, .80), (.030, .85), (.020, .90)], (0, 0, .095), WOOD * 1.2, BARK, seg=14); s.block((0, .04, -.28), (.20, .05, .20), WOOD * .6, BARK, e=.02, wear=.008); return s


# ------------------------------------------------------------------- Candlewake

def _ring_lamp(lit):
    s = Thing("ring_lamp_lit" if lit else "ring_lamp", FLAME, [0, 1.95, .34, 9.0] if lit else None)
    s.lathe([(.24, -.1), (.22, .10), (.16, .16), (.12, .30), (.075, .36), (.075, .36)], (0, 0, 0), BRICK, STONE, seg=9, wob=.004)
    s.tube([(0, .3, 0, .052), (0, 1.2, 0, .040), (0, 2.15, 0, .034), (0, 2.42, .10, .030), (0, 2.46, .28, .026), (0, 2.34, .36, .020)], "root_", IRON, None, METAL, sides=8, n=22)
    for a in (-1, 1): s.tube([(0, 1.75, .02, .016), (.02 * a, 1.98, .22, .014), (0, 2.25, .10, .012)], "root_", IRON, None, METAL, sides=6, n=9)
    s.lathe([(.13, 1.66), (.15, 1.70), (.13, 1.74), (.05, 1.74)], (0, 0, .34), IRON, METAL, seg=12); s.lathe([(.035, 2.33), (.05, 2.28), (.10, 2.22), (.18, 2.13), (.165, 2.11), (.05, 2.14)], (0, 0, .34), IRON, METAL, seg=12)
    for i in range(6): a = 2 * PI * i / 6; x, z = np.cos(a), np.sin(a); s.tube([(x * .125, 1.72, .34 + z * .125, .009), (x * .155, 1.93, .34 + z * .155, .008), (x * .135, 2.14, .34 + z * .135, .009)], "root_", IRON, None, METAL, sides=5, n=7)
    s.candle((0, 1.74, .34), .17 if lit else .15, .055, lit, drips=7)
    for i in range(9): a = s.rng.uniform(0, 6.28); l = s.rng.uniform(.06, .22); s.tube([(np.cos(a) * .135, 1.70, .34 + np.sin(a) * .135, .016), (np.cos(a) * .14, 1.70 - l * .6, .34 + np.sin(a) * .14, .013), (np.cos(a) * .14, 1.70 - l, .34 + np.sin(a) * .14, .004)], "root_", WAX * .95, WAX, SLIME, sides=6, n=6)
    if not lit: s.ball((.055, 1.86, .37), (.022, .016, .008), "root_", WAX * .8, SLIME, seg=8, rings=5)
    return s


@recipe
def ring_lamp(): return _ring_lamp(False)
@recipe
def ring_lamp_lit(): return _ring_lamp(True)


@recipe
def name_candle():
    s = Thing("name_candle", FLAME, [0, .75, .1, 4.0]); r = s.rng
    for i in range(3): s.block((0, .06 + .115 * i, -.02 * i), (.42 - .05 * i, .055, .24 - .03 * i), BRICK * r.uniform(.9, 1.2), STONE, basis(r.uniform(-.03, .03)), e=.012, wear=.006)
    s.block((0, .60, -.17), (.27, .25, .022), BRICK * 1.5, STONE, basis(0, -.10), e=.02, wear=.004)
    for k in range(5):
        x = -.17
        while x < .15: w = r.uniform(.012, .035); s.block((x + w, .74 - .065 * k, -.135 + .0065 * k), (w, .006, .003), (.80, .66, .36), METAL, e=.002); x += 2 * w + .014
    s.candle((0, .35, .02), .19, .042, True); s.candle((.20, .35, .06), .09, .034, True); s.candle((-.21, .35, .04), .13, .036, True); s.candle((-.12, .35, .11), .05, .030, True)
    for i in range(12): x = r.uniform(-.34, .34); s.tube([(x, .345, .16, .016), (x + .01, .24, .20, .014), (x, .24 - r.uniform(.03, .12), .205, .005)], "root_", WAX * .92, WAX, SLIME, sides=6, n=6)
    return s


@recipe
def candle_lit():
    s = Thing("candle_lit", FLAME, [0, .55, 0, 6.0]); s.lathe([(.0, .004), (.165, .004), (.165, .004), (.17, .010), (.16, .018), (.10, .028), (.05, .03)], (0, 0, 0), WAX * .92, SLIME, seg=24); s.candle((0, .01, 0), .32, .042, True, drips=9); s.candle((.10, .01, .05), .12, .030, True); s.candle((-.07, .01, .09), .19, .034, True); return s


@recipe
def soot_wall():
    s = Thing("soot_wall"); r = s.rng; soot = V3(.075, .068, .072)
    for row in range(13):
        x = -1.05 + .13 * (row % 2); y = .07 + .135 * row; top = 1.72 + .10 * np.sin(row)
        while x < 1.0:
            w = r.uniform(.105, .13); k = np.exp(-((x) ** 2 + ((y - 1.0) * 1.2) ** 2) * 1.6)
            if y < 1.5 or r.random() < .75 - (y - 1.5): s.block((x + w * .5, y, r.uniform(-.012, .012)), (w * .93, .060, .10), mix(V3(.36, .22, .17), soot, min(k * 1.5 + .25, 1)) * r.uniform(.8, 1.2), STONE, e=.012, wear=.004)
            x += 2 * w
    pale = V3(.62, .53, .45)                                                    # what a finger left
    for line in range(6):
        x, y = -.72 + r.uniform(0, .08), 1.46 - .155 * line; end = .72 if line < 5 else .1
        while x < end:
            n = r.integers(3, 6); w = r.uniform(.035, .055) * n; xs = np.linspace(0, w, n * 3); s.tube([(x + u, y + .030 * np.sin(u * 95 + line * 2) * (1 + .7 * np.sin(u * 31 + x * 9)) - .008 * line * u, .110, .0065) for u in xs], "root_", pale * r.uniform(.8, 1.05), None, STONE, sides=5, n=n * 6, flat=.5); x += w + .05
    return s


@recipe
def child_chair():
    s = Thing("child_chair"); c = V3(.36, .22, .13); s.block((0, .30, 0), (.17, .016, .16), c, BARK, e=.008, wear=.003)
    for sx in (-1, 1):
        s.tube([(sx * .145, -.01, .13, .016), (sx * .14, .30, .125, .019)], "root_", c * .8, None, BARK, sides=8, n=5); s.tube([(sx * .150, -.01, -.15, .016), (sx * .145, .30, -.135, .020), (sx * .150, .66, -.18, .015)], "root_", c * .8, None, BARK, sides=8, n=9)
        s.ball((sx * .150, .67, -.182), .022, "root_", c, BARK, seg=9, rings=6); s.tube([(sx * .145, .12, .13, .010), (sx * .148, .12, -.145, .010)], "root_", c * .7, None, BARK, sides=6, n=3)
    for y, h, k in ((.42, .022, 1), (.585, .050, 1.55)): s.block((0, y, -.158 - (y - .42) * .10), (.135, h, .009), c * k, BARK, basis(0, -.1), e=.005)       # the top slat has been planed
    for x, pts in ((-.055, [(.012, .03), (.012, -.012), (0, -.022), (-.012, -.012)]), (.0, [(np.sin(a) * .015, np.cos(a) * .022) for a in np.linspace(0, 6.28, 9)]), (.055, [(-.014, -.024), (-.014, .024), (.014, -.024), (.014, .024)])): s.tube([(-x - u, .585 + v, -.164, .0032) for u, v in pts], "root_", c * .35, None, BARK, sides=4, n=16)
    s.block((0, .33, .0), (.12, .010, .11), V3(.45, .16, .16), FUR, basis(.2), e=.009); return s


# ------------------------------------------------------------------- Nevertide

@recipe
def pitch_barrel():
    s = Thing("pitch_barrel"); H = 1.02; prof = lambda t: .315 + .075 * np.sin(PI * t)
    for k in range(18):
        a, n = 2 * PI * k / 18, 7; G = [[V3(np.cos(b) * prof(t), t * H, np.sin(b) * prof(t)) for t in np.linspace(0, 1, n)] for b in (a, a + .165, a + .33)]; c = WOOD * s.rng.uniform(.8, 1.15); s.shell(G, "root_", c, BARK, edge=c * .75, thick=.020)
    for t in (.06, .26, .74, .94): s.lathe([(prof(t) + .002, t * H - .026), (prof(t) + .013, t * H - .024), (prof(t) + .013, t * H + .024), (prof(t) + .002, t * H + .026)], (0, 0, 0), IRON, METAL, seg=30)
    M = basis(.3, .16, .10); s.lathe([(0, -.012), (.30, -.012), (.305, 0), (.30, .014), (0, .014)], (.10, H + .045, .05), WOOD * 1.05, BARK, seg=28, M=M); s.block(V3(.10, H + .07, .05), (.27, .012, .03), DARKWOOD, BARK, M, .005); s.lathe([(0, .86), (.33, .86)], (0, 0, 0), (.03, .025, .025), SLIME, seg=20)
    for i in range(7): a = s.rng.uniform(0, 6.28); l = s.rng.uniform(.15, .5); q = lambda y: (np.cos(a) * (prof(y / H) + .012), y, np.sin(a) * (prof(y / H) + .012)); s.tube([q(H) + (.022,), q(H - l * .6) + (.018,), q(H - l) + (.024,), q(H - l - .02) + (.004,)], "root_", (.05, .042, .045), None, SLIME, sides=7, n=9, flat=.5)
    for i in range(9): a = s.rng.uniform(0, 6.28); y = s.rng.uniform(.05, .3); s.lathe([(.022, 0), (.014, .018), (.009, .016), (0, .008)], V3(np.cos(a) * prof(y / H), y, np.sin(a) * prof(y / H)), CREAM, HORN, seg=8, M=basis(0, 0, -PI / 2) @ basis(PI / 2 - a) if False else None)
    return s


@recipe
def drift_cup():
    s = Thing("drift_cup", SEA, [0, .3, 0, 3.0]); k = 2.2; f = lambda R: [(a * k, b * k) for a, b in R]
    s.lathe(f([(0, .0), (.045, .004), (.082, .018), (.080, .023), (.04, .010), (0, .009)]), (0, 0, 0), CREAM, HORN, seg=30); cup = [(.022, .010), (.030, .014), (.050, .045), (.058, .080), (.054, .080), (.045, .045), (.02, .022), (0, .02)]; s.lathe(f(cup), (0, 0, 0), CREAM, HORN, seg=30, cols=[CREAM, CREAM, CREAM, BLUE, BLUE, CREAM * .9, CREAM * .7, CREAM * .6])
    s.tube([tuple(V3(.052 + .030 * np.sin(a), .048 + .024 * np.cos(a), 0) * k) + (.0055 * k,) for a in np.linspace(.2, 2.95, 9)], "root_", CREAM, BLUE, HORN, sides=7, n=14)
    for i in range(9): a = 2 * PI * i / 9; s.ball(V3(np.cos(a) * .0515, .052, np.sin(a) * .0515) * k, A([.006, .010, .006]) * k, "root_", BLUE, HORN, seg=7, rings=5)
    for i in range(3): s.tube([tuple(V3(.01 * np.sin(i * 2 + h * 40), .085 + h, .012 * np.cos(i * 2.1 + h * 33)) * k) + (.004 * k * (1 - h * 5),) for h in np.linspace(0, .12, 8)], "root_", (1, 1, 1), surf="glow", sides=5, n=12)
    return s


@recipe
def drift_letter():
    s = Thing("drift_letter", SEA, [0, .3, 0, 3.0]); G = lambda o, w, h, c, b: s.shell([[V3(x * w, .25 + y * h + .02 * np.sin(x * 3 + 1), o + b * x * x + .05 * np.sin(y * 4)) for x in np.linspace(-1, 1, 9)] for y in np.linspace(-1, 1, 12)], "root_", c, SKIN, edge=c * .85, thick=.004, inner=.92)
    G(0, .20, .27, PAPER, .10); z = lambda x, y: .10 * x * x + .05 * np.sin(y * 4) + .006
    for i in range(9):
        y = -.78 + .19 * i; e = .75 if i < 8 else .1
        s.tube([(x * .20, .25 + y * .27 + .02 * np.sin(x * 3 + 1) + .006 * np.sin(x * 40 + i), z(x, y), .0034) for x in np.linspace(-.78, e, 24)], "root_", (.12, .20, .36), None, HORN, sides=4, n=40)
        for j in range(2): x = s.rng.uniform(-.7, .6); s.tube([(x * .2, .25 + y * .27, z(x, y), .0026), (x * .2 + .004, .25 + y * .27 + s.rng.uniform(.02, .055), z(x, y) + .003, .0008)], "root_", (.12, .20, .36), None, HORN, sides=4, n=4)     # ink that runs up
    s.lathe([(0, -.006), (.030, -.006), (.034, 0), (.026, .008), (0, .010)], (.09, .06, .045), RED, SLIME, seg=12, M=basis(0, PI / 2)); s.ball((.16, .47, .06), .012, "root_", (1, 1, 1), surf="glow", seg=7, rings=5); return s


@recipe
def drift_plate():
    s = Thing("drift_plate", SEA, [0, .3, 0, 3.0]); M = basis(.0, .12); s.block((0, .25, 0), (.36, .12, .012), BRASS, METAL, M, e=.010, wear=.002); q = lambda x, y: V3(0, .25, 0) + V3(x, y, .015) @ M
    for a, b in (((-.33, .095), (.33, .095)), ((-.33, -.095), (.33, -.095)), ((-.335, -.09), (-.335, .09)), ((.335, -.09), (.335, .09))): s.tube([tuple(q(*a)) + (.006,), tuple(q(*b)) + (.006,)], "root_", light(BRASS, .3), None, METAL, sides=6, n=3)
    for x in (-.31, .31):
        for y in (-.07, .07): s.ball(q(x, y), (.012, .012, .006), "root_", BRASS * .6, METAL, seg=8, rings=5)
    F = {"P": [(0, 0, 0, 1), (0, 1, .6, .95), (.6, .95, .6, .5), (.6, .5, 0, .5)], "A": [(0, 0, .3, 1), (.3, 1, .6, 0), (.12, .4, .48, .4)], "T": [(0, 1, .6, 1), (.3, 1, .3, 0)], "I": [(.3, 0, .3, 1)], "E": [(0, 0, 0, 1), (0, 1, .6, 1), (0, .5, .5, .5), (0, 0, .6, 0)], "N": [(0, 0, 0, 1), (0, 1, .6, 0), (.6, 0, .6, 1)], "C": [(.6, .85, .3, 1), (.3, 1, 0, .6), (0, .6, 0, .3), (0, .3, .3, 0), (.3, 0, .6, .15)]}
    for i, ch in enumerate("PATIENCE"):
        for x0, y0, x1, y1 in F[ch]: k = .075; ox = -.275 + .071 * i; s.tube([tuple(q(-ox - x0 * k, -.045 + y0 * .09)) + (.0062,), tuple(q(-ox - x1 * k, -.045 + y1 * .09)) + (.0062,)], "root_", V3(.22, .15, .08), None, METAL, sides=6, n=3)
    for i in range(8): s.ball(q(s.rng.uniform(-.36, .36), s.rng.choice([-.11, .11])), (.018, .012, .012), "root_", (.30, .55, .48), STONE, seg=7, rings=5)
    s.ball(q(.37, .13), .012, "root_", (1, 1, 1), surf="glow", seg=7, rings=5); return s


@recipe
def drift_lens():
    s = Thing("drift_lens", SEA, [0, .4, 0, 4.0]); M = basis(0, PI / 2); rows = [(0, .070), (.09, .062), (.12, .040)]
    for i in range(5): a = .12 + .052 * i; rows += [(a, .062 - .006 * i), (a, .062 - .006 * i), (a + .050, .022), (a + .050, .022)]
    s.lathe(rows, (0, .42, 0), V3(.72, .92, .95), HORN, surf="crystal", seg=36, M=M); s.lathe([(.38, .02), (.0, -.035)][::-1], (0, .42, 0), V3(.55, .80, .88), HORN, surf="crystal", seg=36, M=M)
    s.lathe([(.375, -.05), (.415, -.045), (.42, 0), (.415, .045), (.375, .05), (.37, 0), (.375, -.05)], (0, .42, 0), BRASS, METAL, seg=36, M=M)
    for i in range(8): a = 2 * PI * i / 8; s.ball((np.cos(a) * .40, .42 + np.sin(a) * .40, .05), .015, "root_", BRASS * .7, METAL, seg=8, rings=5)
    s.ball((0, .42, -.03), .05, "root_", (1, 1, 1), surf="glow", seg=10, rings=6); return s


@recipe
def drift_net():
    s = Thing("drift_net", SEA, [0, .4, 0, 3.0]); n, m = 9, 8; P = [[V3((i - (n - 1) / 2) * .095 * (1 - .75 * (j / (m - 1)) ** 1.5), .95 - .085 * j + .02 * np.sin(i * 1.7), .06 * np.sin(i * .9 + j * .8)) for i in range(n)] for j in range(m)]
    for j in range(m - 1):
        for i in range(n):
            for d in (-1, 1):
                k = i + (d if j % 2 else -d) * (1 if d > 0 else 1)
                if 0 <= k < n: a, b = P[j][i], P[j + 1][k]; c = (a + b) / 2 - V3(0, .014, 0); s.tube([tuple(a) + (.0055,), tuple(c) + (.005,), tuple(b) + (.0055,)], "root_", ROPE * .8, None, FUR, sides=4, n=4)
            s.ball(P[j][i], .010, "root_", ROPE * .7, FUR, seg=6, rings=4)
    c = V3(0, .32, .03); B = V3(.20, .45, .85); s.ball(c, (.05, .04, .045), "root_", B, SKIN, seg=10, rings=7)
    for sx in (-1, 1): s.tube([tuple(c) + (.018,), tuple(c + V3(sx * .10, .085, .02)) + (.045,), tuple(c + V3(sx * .19, .03, .03)) + (.050,), tuple(c + V3(sx * .12, -.045, .02)) + (.030,), tuple(c) + (.014,)], "root_", B, light(B, .15), SKIN, sides=8, n=18, flat=.28); s.tube([tuple(c) + (.016,), tuple(c + V3(sx * .06, -.13, .03)) + (.030,), tuple(c + V3(sx * .11, -.25, .0)) + (.036,)], "root_", B * .9, B, SKIN, sides=8, n=10, flat=.25)
    for i in range(3): s.ball(c + V3(.13 * i - .13, .35, .05), .013, "root_", (1, 1, 1), surf="glow", seg=7, rings=5)
    for i in range(0, n, 2): s.lathe([(0, -.03), (.022, -.018), (.026, 0), (.022, .018), (0, .03)], P[0][i] + V3(0, .02, 0), V3(.60, .42, .26), BARK, seg=10)
    return s


# ------------------------------------------------------------------- big things

@recipe
def great_flame():
    s = Thing("great_flame", FLAME); n, seg = 16, 20; P, N, I = [], [], []
    for i in range(n):
        t = i / (n - 1); r = np.sin(PI * min(t * .75 + .16, 1)) ** 1.2 * (1 - t ** 2.2) ** .8 + .002
        for k in range(seg): a = 2 * PI * k / seg + t * 1.9; w = r * (1 + .16 * np.sin(a * 5 + t * 6) * (1 - abs(2 * t - .8) * .6)); P.append(V3(np.cos(a) * w + .10 * np.sin(t * 5), t, np.sin(a) * w + .08 * np.sin(t * 4 + 1))); N.append(V3(np.cos(a), .2, np.sin(a)))
    for i in range(n - 1):
        for k in range(seg): a, b = i * seg + k, i * seg + (k + 1) % seg; I += [[a, b, a + seg], [b, b + seg, a + seg]]
    s.mesh(P, N, I, "root_", (1, 1, 1), surf="glow"); return s


class Living(Thing):
    def __init__(s, name, glow, skin): super().__init__(name, glow); s.pivots.clear(); s.c["skin"] = A(skin); s.soft = .12

    def finish(s, h, ext, tris): x, y0, y1, z0, z1 = ext; s.sculpt(h, (-.02, y0, z0), (x, y1, z1)); s.big = tris; return s
    def done(s, path): Thing.done(s, path, s.big)


@recipe
def hark():
    """As big as a hill, and sorry. A long neck, a broad soft head like an axolotl's, gills like reeds, eelgrass for a mane."""
    pale, belly, back = V3(.60, .66, .58), V3(.80, .80, .68), V3(.30, .38, .28); s = Living("hark", MARSH, pale); s.soft = .5; s.fine = (); r = s.rng
    s.pivot("body", "", (0, 0, -1.2)); s.pivot("neck1", "body", (0, 1.2, -.9)); s.pivot("neck2", "neck1", (0, 5.0, -.8)); s.pivot("head", "neck2", (0, 8.6, .2)); s.pivot("jaw", "head", (0, 8.35, 1.0))
    s.use(pale, SKIN); s.add("body", Ball((0, -1.9, -2.6), (5.2, 3.2, 5.6)), 1.6); s.add("body", Chain([(0, -1.6, -1.4, 3.0), (0, 1.4, -1.0, 2.25)]), 1.4)
    s.add("neck1", Chain([(0, 1.0, -1.0, 2.25), (0, 3.2, -1.1, 1.75), (0, 5.2, -.75, 1.42)]), 1.0); s.add("neck2", Chain([(0, 5.0, -.8, 1.45), (0, 7.0, -.25, 1.22), (0, 8.4, .35, 1.25)]), .8)
    s.add("head", L_([(0, 8.7, -.9, .9, .7, .8), (0, 8.95, .4, 1.75, 1.0, .9), (0, 8.85, 1.9, 2.15, .98, .62), (0, 8.6, 3.3, 1.95, .78, .40), (0, 8.45, 4.4, 1.25, .52, .22), (0, 8.42, 4.95, .55, .26, .10)]), .55)
    s.use(mix(pale, belly, .7)); s.add("jaw", L_([(0, 8.2, .6, 1.4, .3, .62), (0, 8.13, 1.9, 1.95, .24, .60), (0, 8.12, 3.2, 1.75, .20, .46), (0, 8.18, 4.2, 1.05, .16, .30), (0, 8.24, 4.7, .45, .10, .14)]), .16)
    s.use((.20, .16, .17)); s.add("head", L_([(0, 8.30, 1.2, 2.4, .035, .035), (0, 8.24, 2.9, 2.2, .035, .035), (0, 8.31, 4.3, 1.5, .03, .03), (0, 8.40, 5.3, 1.0, .03, .03)]), .10, cut=True)
    s.use(pale); s.add("head", Ball((1.30, 9.50, 2.10), (.62, .52, .62)), .35)                 # brows over big kind eyes
    s.finish(.095, (6.0, -5.8, 10.6, -9.0, 5.8), 15000); P, N = s.P, s.N; up = ss(.1, .8, N[:, 1]); n = lambda f, k=1.: sum(np.sin(P @ d * w + o) for d, w, o in [(unit(r.normal(size=3)), f * r.uniform(.7, 1.5), r.uniform(0, 6)) for _ in range(6)]) / 6 * k
    s.shade(back, up * .8 * ss(-.2, .3, n(1.6) + .25) * (s.isin("body", "neck") * 1. + s.isin("head") * .55)); s.shade(belly, ss(.15, .9, N[:, 2]) * np.where(P[:, 1] < 8.1, .8, .0)); s.shade(back * .7, ss(.05, .35, n(4.2)) * .35); s.shade((.75, .50, .46), s.isin("head") * ss(3.6, 5.0, P[:, 2]) * .35)
    e = V3(1.46, 9.52, 2.42); o = unit((.62, .22, .75)); s.ball(e, .46, "head", (.03, .035, .035), HORN, seg=20, rings=14, mirror=True); u = np.cross(o, unit(np.cross([0, 1, 0], o)))
    s.ball(e + o * .13, A([.38, .38, .35]), "head", (1, 1, 1), surf="glow", seg=18, rings=12, mirror=True); s.ball(e + o * .235, (.285, .285, .26), "head", (.012, .02, .02), HORN, seg=16, rings=10, mirror=True); s.ball(e + o * .47 + V3(-.02, .13, 0), .07, "head", (1, 1, 1), surf="glow", seg=8, rings=6, mirror=True)
    for i, (y, z, a, ln) in enumerate(((9.35, -.05, .75, 3.0), (8.95, -.35, .25, 3.4), (8.55, -.25, -.25, 2.7))):   # gills: three plumes a side
        b = V3(1.25, y, z); d = unit(V3(np.cos(a), np.sin(a), -.55)); q = [b, b + d * ln * .5 + V3(0, .12, -.1), b + d * ln + V3(0, .45 - .1 * i, -.5)]; rows = [tuple(q[0]) + (.20,), tuple(q[1]) + (.13,), tuple(q[2]) + (.03,)]; s.tube(rows, "head", (.62, .42, .40), (.80, .52, .48), SKIN, sides=8, n=12, mirror=True); C = spline(A(rows)[:, :3], 24)
        for k in range(2, 24):
            t = k / 23; T = unit(C[min(k + 1, 23)] - C[k - 1]); l = .75 * np.sin(PI * min(t * .85 + .12, 1)) + .12
            for sg in (1, -1): w = unit(np.cross(T, V3(0, 0, 1))) * sg; p = C[k]; s.tube([tuple(p) + (.036,), tuple(p + (w + T * .5) * l * .55) + (.028,), tuple(p + (w * .8 + T * 1.0 - V3(0, .35, 0)) * l) + (.006,)], "head", (.72, .44, .42), (.95, .66, .58), SKIN, sides=5, n=6, mirror=True)
    front = np.where((s.isin("neck") | s.isin("head")) & (np.abs(N[:, 2]) < .93))[0]
    for i in r.choice(front, 90): s.ball(P[i], A([1, 1, 1]) * r.uniform(.03, .085), {"neck1": "neck1", "neck2": "neck2", "head": "head"}.get(s.dom[i], "neck1"), (1, 1, 1), surf="glow", seg=7, rings=5)
    s.tufts(420, lambda P, N, b: (s.isin("neck", "body") * ss(.2, -.4, N[:, 2]) + s.isin("head") * (P[:, 2] < .4) * (N[:, 1] > .3)) * 1., 2.3, .055, WEED, light(MOSS, .15), lift=.12, flow=lambda p, n: (0, -1, -.15), sides=4, seg=6, jitter=.12, curl=.5, flat=.35, kind=FUR)
    m = np.where(s.isin("body") & (N[:, 1] > .5))[0]
    for i in r.choice(m, 70): s.ball(P[i] + N[i] * .05, A([1, .55, 1]) * r.uniform(.18, .5), "body", MOSS * r.uniform(.7, 1.2), FUR, seg=8, rings=5)
    return s


L_ = Loft


@recipe
def tideshark():
    """A shark of the sea with no water in it: old, slow, coral on its back and somebody's rope still round it."""
    c, b = V3(.16, .27, .40), V3(.62, .72, .74); s = Living("tideshark", SEA, c); s.soft = .08; r = s.rng
    s.pivot("body", "", (0, 0, .35)); s.pivot("jaw", "body", (0, -.16, 1.05)); s.pivot("spine", "body", (0, 0, -.45)); s.pivot("tail0", "spine", (0, .02, -1.0)); s.pivot("tail1", "tail0", (0, .05, -1.55))
    s.use(c, SKIN); s.add("body", L_([(0, .0, 1.72, .05, .04, .05), (0, .02, 1.45, .22, .14, .12), (0, .02, 1.05, .34, .25, .20), (0, .02, .50, .43, .37, .34), (0, .02, -.10, .42, .38, .36), (0, .02, -.55, .34, .32, .31)]), .08); s.add("spine", L_([(0, .02, -.40, .37, .34, .33), (0, .03, -.80, .27, .25, .24), (0, .04, -1.10, .19, .18, .17)]), .08); s.add("tail0", L_([(0, .04, -1.0, .20, .19, .18), (0, .05, -1.35, .13, .12, .11), (0, .06, -1.62, .08, .085, .08)]), .06)
    s.add("tail1", L_([(0, .02, -1.50, .040, .10, .10), (0, .40, -1.86, .026, .17, .16), (0, .86, -2.24, .010, .06, .06)]), .04); s.add("tail1", L_([(0, .05, -1.52, .036, .09, .09), (0, -.22, -1.76, .022, .11, .12), (0, -.46, -1.96, .010, .04, .04)]), .04)
    s.add("body", L_([(0, .28, .22, .045, .20, .24), (0, .62, -.04, .026, .13, .17), (0, .88, -.24, .010, .05, .05)]), .06); s.add("spine", L_([(0, .22, -.85, .022, .07, .08), (0, .40, -1.02, .010, .03, .04)]), .03)
    s.add("body", L_([(.30, -.14, .55, .17, .045, .045), (.62, -.30, .36, .15, .03, .03), (.98, -.44, .06, .05, .012, .012)]), .06); s.add("spine", L_([(.18, -.18, -.62, .08, .03, .03), (.36, -.30, -.80, .03, .010, .010)]), .04)
    s.use(b); s.add("jaw", L_([(0, -.20, .95, .22, .05, .09), (0, -.17, 1.25, .18, .035, .06), (0, -.12, 1.45, .07, .02, .03)]), .03); s.use((.16, .05, .07)); s.add("body", L_([(0, -.115, .92, .40, .022, .022), (0, -.105, 1.25, .34, .02, .02), (0, -.085, 1.50, .2, .016, .016)]), .015, cut=True)
    s.finish(.022, (1.1, -.6, 1.05, -2.45, 1.85), 6000); P, N = s.P, s.N; s.shade(b, ss(-.05, -.55, N[:, 1]) * .95 * (P[:, 1] < .15)); s.shade(c * .55, ss(.4, 1., N[:, 1]) * .5)
    for i in range(16):
        a = -1.2 + 2.4 * i / 15; p = V3(np.sin(a) * .235, -.115, 1.16 + np.cos(a) * .22); s.spike(p, (0, -1, .1), .016, .062, "body", (.93, .92, .86)); s.spike(p + V3(0, -.05, -.02), (0, 1, 0), .014, .048, "jaw", (.90, .88, .82))
    s.eye(V3(.285, .085, 1.12), .042, (.95, .1, .3), "body", "slit"); s.solid["glow"] = s.solid.pop("eye")
    for i in range(5): z = .72 - .07 * i; s.tube([(.40 - .012 * i, .14, z, .010), (.435, .0, z + .02, .013), (.36, -.16, z, .008)], "body", (1, 1, 1), surf="glow", sides=5, n=7, mirror=True)
    for sg in (0,):                                                             # a lateral line of lights
        for i in range(16): z = .55 - .13 * i; j = np.argmin(np.abs(P[:, 2] - z) + np.abs(P[:, 1] - .05) + (P[:, 0] < 0) * 9); s.ball(P[j], .013, {"body": "body", "spine": "spine", "tail0": "tail0", "tail1": "tail1"}.get(s.dom[j], "body"), (1, 1, 1), surf="glow", seg=6, rings=4, mirror=True)
    top = np.where((N[:, 1] > .55) & s.isin("body", "spine") & (P[:, 1] < .42))[0]
    for i in r.choice(top, 26):
        col = [V3(.85, .40, .36), V3(.90, .62, .40), V3(.60, .34, .52)][r.integers(3)]; p, d = P[i], N[i]
        for _ in range(3): v = unit(d + r.normal(size=3) * .5); l = r.uniform(.06, .17); s.tube([tuple(p) + (.020,), tuple(p + v * l * .6) + (.015,), tuple(p + v * l) + (.018,)], str(s.dom[i]), col * .7, col, STONE, sides=5, n=5)
    s.rope([V3(np.cos(a) * .43, np.sin(a) * .375 + .02, .22 + .05 * np.sin(a * 2)) for a in np.linspace(0, 6.4, 20)], .018, bone="body"); s.rope([(.30, -.24, .2), (.40, -.5, .0), (.34, -.62, -.5), (.44, -.55, -.95)], .015, bone="body"); return s


class Vane:
    """A wing reaching out along x: rows of x, y, f, half chord, up, down. Broad and thin, which a Loft can't be."""
    def __init__(s, rows, x0, x1): R = spline(rows, 60); s.R, s.x0, s.x1 = R, x0, x1; s.lo, s.hi = V3(x0 - .1, -.4, -1.5), V3(x1 + .1, .5, 1.3)

    def __call__(s, p):
        x = np.clip(p[:, 0], s.x0, s.x1); y, f, w, u, d = [np.interp(x, s.R[:, 0], s.R[:, k]) for k in range(1, 6)]; a, b = (p[:, 2] - f) / w, p[:, 1] - y; t = np.where(b > 0, u, d); b = b / t
        r = np.sqrt(a * a + b * b) + 1e-6; e = (r - 1) * r / (np.sqrt((a / w) ** 2 + (b / t) ** 2) + 1e-6); o = np.abs(p[:, 0] - x); return np.where(o > 0, np.sqrt(np.maximum(e, 0) ** 2 + o * o), e)


@recipe
def tideray():
    """The ray that swims through dry air, and lets you up. A high smooth back to sit astride, lamps down its wings, a saddle knotted out of ship's rope and sailcloth."""
    c, b, g = V3(.13, .24, .40), V3(.86, .88, .84), V3(.95, .66, .30); s = Living("tideray", SEA, c); s.soft = .16; s.fine = (); r = s.rng
    s.pivot("body", "", (0, 0, 0)); s.pivot("head", "body", (0, .02, .85)); 
    for e, m in ("r", 1), ("l", -1): s.pivot("w%s0" % e, "body", (.34 * m, -.06, .05)); s.pivot("w%s1" % e, "w%s0" % e, (1.05 * m, -.03, -.08)); s.pivot("w%s2" % e, "w%s1" % e, (1.85 * m, .0, -.42))
    s.pivot("tail0", "body", (0, .02, -1.15)); s.pivot("tail1", "tail0", (0, .03, -1.75)); s.pivot("tail2", "tail1", (0, .04, -2.45)); s.pivot("tail3", "tail2", (0, .05, -3.2))
    s.use(c, SKIN); s.add("body", L_([(0, -.02, 1.10, .26, .07, .07), (0, -.02, .85, .36, .16, .14), (0, -.01, .50, .38, .29, .20), (0, .0, .10, .36, .40, .22), (0, .0, -.35, .32, .37, .20), (0, .01, -.80, .24, .22, .14), (0, .02, -1.20, .11, .10, .08)]), .14)
    s.add("body", Chain([(0, .03, .82, .13), (0, .09, .48, .25), (0, .11, .10, .28), (0, .10, -.35, .26), (0, .07, -.85, .15), (0, .05, -1.15, .07)]), .10)
    W = [(.0, -.05, .09, .95, .17, .14), (.55, -.07, .06, .82, .110, .100), (1.10, -.04, -.06, .62, .072, .066), (1.50, -.01, -.24, .47, .050, .046), (1.92, .02, -.47, .32, .036, .033), (2.28, .06, -.76, .19, .026, .024), (2.60, .11, -1.06, .07, .014, .014)]
    s.add("w*0", Vane(W, .0, 1.10), .16); s.add("w*1", Vane(W, 1.00, 1.92), .04); s.add("w*2", Vane(W, 1.82, 2.60), .04)
    s.add("head", L_([(.20, -.02, .98, .075, .085, .085), (.31, -.05, 1.24, .060, .075, .075), (.30, -.09, 1.50, .036, .055, .055), (.24, -.12, 1.66, .012, .02, .02)]), .06)       # the two horns it steers food in with
    s.add("tail0", L_([(0, .02, -1.10, .125, .11, .09), (0, .03, -1.45, .068, .062, .058), (0, .03, -1.80, .046, .042, .042)]), .06); s.add("tail1", L_([(0, .03, -1.72, .048, .044, .044), (0, .04, -2.50, .030, .028, .028)]), .03)
    s.add("tail2", L_([(0, .04, -2.42, .031, .029, .029), (0, .05, -3.25, .021, .020, .020)]), .02); s.add("tail3", L_([(0, .05, -3.15, .022, .021, .021), (0, .07, -4.10, .011, .010, .010)]), .02)
    s.add("tail0", L_([(0, .10, -1.22, .020, .10, .12), (0, .27, -1.40, .011, .06, .08), (0, .37, -1.54, .005, .02, .02)]), .04)
    s.use((.10, .08, .12)); s.add("body", L_([(0, -.055, .92, .24, .030, .030), (0, -.055, 1.10, .22, .032, .032), (0, -.055, 1.30, .20, .035, .035)]), .025, cut=True)                          # a wide mild mouth
    s.finish(.020, (2.75, -.34, .52, -4.2, 1.78), 11000); P, N = s.P, s.N; up = ss(-.12, .25, N[:, 1]); ax = np.abs(P[:, 0])
    n = lambda f: sum(np.sin(P @ d * w + o) for d, w, o in [(unit(r.normal(size=3)), f * r.uniform(.7, 1.5), r.uniform(0, 6)) for _ in range(6)]) / 6
    s.shade(b, (1 - up) * .95 * ~s.isin("tail1", "tail2", "tail3")); s.shade(c * .45, up * ss(.0, .45, n(5.)) * .55); s.shade((.10, .48, .52), up * ss(.9, 2.3, ax + n(4.) * .25) * .75)
    sh = np.abs(ax * .55 - (P[:, 2] - .35) - .12 + n(6.) * .06); s.shade(b, up * ss(.12, .03, sh) * ss(.30, .42, ax) * ss(1.35, 1.05, ax) * .9)                                                   # the pale chevron mantas wear on their shoulders
    s.shade(b, up * ss(.42, .6, n(9.)) * ss(.6, 1., ax) * .55); s.shade(g, ss(2.2, 2.6, ax) * .8); s.shade(g * .9, s.isin("tail3") * ss(-3.6, -4.1, P[:, 2]))
    q = lambda x, z, y=1: P[np.argmin((P[:, 0] - x) ** 2 + (P[:, 2] - z) ** 2 + (N[:, 1] * y < .1) * 9)]
    bone = lambda x: "w*2" if x > 1.85 else "w*1" if x > 1.05 else "w*0"
    for i in range(20):                                                         # lamps: one line follows the wing's front edge, one its middle
        x = .55 + i * .103; f = np.interp(x, [.1, .55, 1.10, 1.45, 1.92, 2.25, 2.62], [1.0, .88, .56, .25, -.15, -.53, -1.02]); w = np.interp(x, [.1, .55, 1.1, 1.92, 2.62], [.92, .82, .62, .31, .06])
        s.ball(q(x, f - .12 * w - .05), A([1.2, .45, 1]) * (.022 - .0006 * i), bone(x), (1, 1, 1), surf="glow", seg=8, rings=5, mirror=True)
        if i % 2 == 0 and x < 2.3: s.ball(q(x, f - w * 1.15), A([1, .4, 1]) * .017, bone(x), (1, 1, 1), surf="glow", seg=7, rings=5, mirror=True)
    # the night sky on its back: thick along the spine and out over the wings, with one drawn wave of brighter ones
    top = np.where((N[:, 1] > .45) & (P[:, 2] > -1.3) & (P[:, 2] < 1.35) & (P[:, 0] > .02) & ~s.isin("tail1", "tail2", "tail3"))[0]; got = []; w_ = .15 + ss(.40, .10, np.abs(P[top, 2] - .10 - .30 * np.sin(ax[top] * 2.6) + .30 * ax[top]))
    for i in r.choice(top, 900, replace=False, p=w_ / w_.sum()):
        if len(got) >= 150: break
        if got and np.min(np.linalg.norm(A(got) - P[i], axis=1)) < (.15 if len(got) < 14 else .038): continue
        got.append(P[i]); big = len(got) <= 14; k = r.uniform(.013, .018) if big else r.uniform(.0035, .0075)
        for sg in (1, -1): s.ball(P[i] * V3(sg, 1, 1) + N[i] * V3(sg, 1, 1) * .001, (k, k * .4, k), s.dom[i] if sg > 0 else s.dom[i].replace("wr", "wl"), (1, 1, 1) if big else (.80, .90, .96), HORN, seg=6 if big else 5, rings=3 if big else 2, surf="glow")
    # veils: long pale fins that trail from the back of the wings, the shoulders and the tail
    def veil(at, d, ln, wd, bone, c0, c1, k, mirror=True):
        at, d = V3(*at), unit(d); G, C = [], []; sd = unit(np.cross(d, (0, 1, 0)))
        for v in np.linspace(0, 1, 15):
            c_ = at + d * ln * v + V3(0, 1, 0) * (.045 * np.sin(v * 8. + k) * v - .10 * v * v) * ln + sd * .10 * np.sin(v * 5.5 + k * 1.7) * ln * v
            for u in (-1, -.35, .35, 1): G.append(c_ + sd * u * wd * (.45 + .75 * np.sin(np.pi * min(v * 1.05, 1.)) ** .7) * (1 - .72 * v ** 3) + V3(0, .012 * np.sin(v * 21 + u * 2.2) * abs(u), 0)); C.append(A(c0) * (1 - v) + A(c1) * v if abs(u) < .9 else A(c1))
        s.shell(A(G).reshape(15, 4, 3), bone, c0, SKIN, thick=.004, C=A(C), inner=.95, mirror=mirror)
    for x, ln, wd, k in ((2.28, .95, .050, 0.), (1.92, 1.15, .062, 1.3), (1.50, .90, .055, 2.4), (1.10, .70, .050, 3.6), (.72, .52, .045, 4.9)):
        f = np.interp(x, [.1, .55, 1.10, 1.45, 1.92, 2.25, 2.62], [1.0, .88, .56, .25, -.15, -.53, -1.02]) - 1.9 * np.interp(x, [.1, .55, 1.1, 1.92, 2.62], [.92, .82, .62, .31, .06]); p = q(x, f); veil(p + V3(0, .0, .06), (.18, .02, -1), ln, wd, bone(x), (.22, .52, .66), (.90, .93, .90), k)
    veil((.06, .03, -2.5), (.10, .02, -1), 1.15, .060, "tail2", (.13, .24, .40), (.95, .70, .42), .7); veil((.02, .05, -3.6), (.05, .03, -1), 1.05, .075, "tail3", (.22, .52, .66), (.95, .78, .55), 2.)
    for i in range(5): z = .42 - .09 * i; p = q(.30, z, -1); s.tube([(.20, p[1] + .004, z + .02, .006), (.29, p[1] + .001, z, .008), (.40, p[1] + .010, z - .03, .005)], "body", (.46, .52, .58), kind=SKIN, sides=5, n=6, mirror=True)
    e, o = V3(.368, .03, .93), unit((.9, .25, .25)); s.wet_eye(e - o * .024, .052, o, (.62, .40, .11), "round"); ex = unit(np.cross([0, 1, 0], o)); eu = np.cross(o, ex)
    s.tube([tuple(e + (ex * np.cos(a_) * 1.05 + eu * np.sin(a_) * .92) * .050 - o * .002) + (.011 + .018 * max(np.sin(a_), 0),) for a_ in np.linspace(0, 2 * np.pi, 21)], "head", c * .55, c * .55, SKIN, sides=8, n=34, up=tuple(o), mirror=True)
    for i in range(7): t = i / 6; z = -.98 - .5 * t; s.spike((0, float(q(0, z)[1]) + .01, z), (0, 1, -.7), .016, .07 - .03 * t, "tail0", b, g)
    # The saddle: sailcloth over the back, a seat bound in leather, ship's rope round it all.
    def skin(a, z, lift):                                                         # the point of the back at angle a from straight up, and a little off it
        m = np.abs(P[:, 2] - z) < .05; t = np.arctan2(P[m, 0], P[m, 1]); u = np.hypot(P[m, 0], P[m, 1]); k = np.exp(-((t - a) / .07) ** 2) * (np.abs(t - a) < .3) + 1e-9
        l = (k * u).sum() / k.sum() + lift; return (np.sin(a) * l, np.cos(a) * l, z)
    topk = lambda x, z, w: np.exp(-(((P[:, 0] - x) ** 2 + (P[:, 2] - z) ** 2) / w ** 2)) * (N[:, 1] > .15)
    def lay(x, z, l, w=.035): k = topk(x, z, w) + 1e-12; return (x, float((k * P[:, 1]).sum() / k.sum()) + l, z)      # a point lying on its back and wings, seen from above
    def cloth(x1, z0, z1, l, nz, nx, round_, scal=0.):                            # narrower at the corners, its hem in scallops
        return [[lay(x1 * u * (1 - round_ * .5 * abs(v) ** 4), (z0 + z1) / 2 + (z1 - z0) / 2 * v * (1 - round_ * abs(u) ** 3) + scal * np.sin(u * 16) * abs(v) ** 6, l) for u in np.linspace(-1, 1, nx)] for v in np.linspace(-1, 1, nz)]
    s.shell(cloth(.56, -.62, .44, .014, 13, 41, .34, .016), "body", (.80, .74, .60), FUR, edge=(.72, .20, .17), thick=.012, inner=.6)
    s.shell(cloth(.42, -.50, .35, .024, 11, 31, .34), "body", (.20, .42, .46), FUR, edge=(.88, .72, .36), thick=.010, inner=.6)
    s.shell(cloth(.22, -.38, .24, .046, 11, 17, .30), "body", (.36, .20, .12), SKIN, edge=(.55, .34, .18), thick=.030, inner=.5)
    for z, h in ((.24, .055), (-.38, .085)): L = [lay(x, z, .03) for x in (-.21, -.13, 0, .13, .21)]; s.tube([(x, y + h * t, zz, r_) for (x, y, zz), t, r_ in zip(L, (0, .7, 1, .7, 0), (.016, .026, .032, .026, .016))], "body", (.40, .23, .13), kind=SKIN, sides=8, n=20)
    for z in (.33, -.47): s.rope([lay(x, z - .10 * (abs(x) / .6) ** 2 * np.sign(z), .030) for x in np.linspace(-.60, .60, 21)], .014, bone="body", n=70)
    for sg in (1, -1):                                                            # a loop for the foot, and where the ropes are made fast
        s.rope([lay(sg * .20, .02, .055), lay(sg * .32, .05, .045), lay(sg * .44, .10, .055), lay(sg * .47, -.01, .085), lay(sg * .40, -.06, .055), lay(sg * .31, .02, .050)], .012, bone="body")
        for z, col in ((.23, (.90, .52, .40)), (-.37, (.86, .82, .70))): s.ball(lay(sg * .60, z, .022), (.044, .030, .044), "body", col, HORN, seg=10, rings=6)
        s.rope([(sg * .30 + .052 * np.cos(t) * sg, .0 - .030 + .056 * np.sin(t), 1.24 + .012 * np.sin(t)) for t in np.linspace(0, 7.2, 16)], .011, bone="head", n=40)     # made fast to its horns; the reins start here (mount_ray.gd)
    return s


@recipe
def copier():
    """Somebody standing just where the light stops. No face."""
    c = V3(.045, .042, .055); s = Living("copier", (.8, .85, 1.), c); s.soft = .03; s.pivot("body", "", (0, .9, 0)); s.use(c, SKIN)
    s.add("body", Chain([(.11, .02, .02, .05), (.10, .48, .02, .062), (.08, .92, .0, .085)]), .05); s.add("body", L_([(0, .86, 0, .14, .09, .09), (0, 1.12, .0, .12, .08, .08), (0, 1.40, -.01, .19, .10, .10), (0, 1.50, -.02, .10, .07, .07)]), .05); s.add("body", Chain([(0, 1.46, -.01, .055), (0, 1.60, .0, .05)]), .03); s.add("body", Ball((0, 1.73, .01), (.088, .135, .105)), .03)
    s.add("body", Chain([(.20, 1.43, -.01, .055), (.27, 1.12, -.02, .042), (.29, .80, .04, .034), (.30, .55, .07, .022)]), .04)
    for k in range(4): s.add("body", Chain([(.285 + .012 * k, .60, .05 + .02 * k, .014), (.285 + .016 * k, .42, .06 + .024 * k, .009), (.28 + .018 * k, .28, .08 + .024 * k, .004)]), .012)
    s.finish(.014, (.45, -.02, 1.95, -.25, .30), 2600)
    s.tufts(70, lambda P, N, b: (P[:, 1] < 1.45) * 1., .22, .012, c, c * .6, lift=.1, flow=lambda p, n: (0, -1, -.2), jitter=.2); return s


def one(a):
    name, out = a
    try: RECIPES[name]().done("%s/%s.bin" % (out, name)); return name
    except Exception:
        import traceback; return name + " FAILED\n" + traceback.format_exc()


if __name__ == "__main__":
    out = sys.argv[1]; Path(out).mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(3) as ex:
        for r in ex.map(one, [(n, out) for n in sys.argv[2:] or RECIPES]): print(r, flush=True)
