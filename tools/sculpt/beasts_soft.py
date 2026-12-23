"""Things without legs to stand on: moss balls, bog heaps and oozes; serpents, wyrms, centipedes, the salamander.

Blobs squash and stretch round one pivot; their lips hang on "mouth", which
MobRig scales open. Serpents lie straight along f in the rest pose, one pivot a
segment (f0..2 ahead of mid, b0.. behind), and MobRig bends them.
"""
from beast import *

L = Loft
lerp = lambda a, b, t: a * (1 - t) + b * t
MOUTH, TOOTH, NOSE = V3(.13, .035, .04), V3(.90, .86, .74), V3(.07, .055, .06)


# ---------------------------------------------------------------- blobs
class Blob(Beast):
    def __init__(s, name, d, kind):
        super().__init__(name, d); R = s.sh["radius"]; s.R = R; s.surf = kind; s.meta["mouth_on"] = "face"; s.fine = ("mouth",); s.soft = .05 * R
        s.pivot("body", "", (0, .9 * R, 0)); s.pivot("face", "body", (0, R, .82 * R)); s.pivot("mouth", "face", (0, .80 * R, .82 * R)); s.at_mouth = V3(0, .80 * R, 1.02 * R)

    def q(s, x, y, f): return V3(x, y, f) * s.R
    def row(s, x, y, f, w, u=None, d=None): return (x * s.R, y * s.R, f * s.R, w * s.R, (u or w) * s.R, (d or u or w) * s.R)

    def heap(s, skirt=1.10, top=.96, lumps=9, big=(.20, .34), cr=0.):
        R = s.R; c = s.c["skin"]; s.use(c, s.surf, cr); s.add("body", Ball((0, .82 * R, 0), (top * R, .86 * R, top * R)), .1 * R); s.add("body", Ball((0, .26 * R, -.02 * R), (skirt * R, .30 * R, skirt * R)), .22 * R, floor=True)
        for i in range(lumps): a, b = s.rng.uniform(.9, 5.4), s.rng.uniform(-.1, 1.1); n = V3(np.sin(a) * np.cos(b), np.sin(b), np.cos(a) * np.cos(b)); q = s.rng.uniform(*big); s.add("body", Ball(V3(0, .72 * R, 0) + n * R * .84, (q * R, q * .85 * R, q * R)), .14 * R)

    def feet(s, n, r=.16, out=1.06, col=None):
        for i in range(n): a = 6.283 * (i + .5) / n; o = s.q(np.sin(a) * out, .10, np.cos(a) * out); s.use(s.c["skin"] if col is None else col, s.surf); s.add("body", L([tuple(o * [.75, 1.5, .75]) + (r * 1.2 * s.R,) * 3, tuple(o) + (r * s.R, r * .7 * s.R, r * .7 * s.R)]), .06 * s.R, floor=True, mirror=False)

    def maw(s, w=.42, y=.80, n=6, ln=.13, gap=.055, front=.90, tooth=TOOTH, inside=MOUTH, droop=.10):
        """A wide ragged mouth, corners down: the lips ride "mouth", the teeth with them."""
        R = s.R; X = np.linspace(-1, 1, 9); pt = lambda x, dy, z=0.: (x * w * R, (y + dy - droop * x * x) * R, (front - .30 * w * x * x + z) * R)
        s.use(inside, SKIN, 0, 0); s.add("mouth", Chain([pt(x, 0, -.05) + (gap * 1.25 * R * (1 - .55 * x * x),) for x in X]), .03 * R, cut=True); s.add("mouth", Ball(pt(0, 0, -.16), (w * .80 * R, gap * 1.5 * R, .24 * R)), .03 * R, cut=True); s.use(dark(s.c["skin"], .25), s.surf)
        for sg in (1, -1): s.add("mouth", Chain([pt(x, sg * (gap + .035) * (1.15 - .75 * x * x), -.02) + (.042 * R,) for x in X]), .05 * R)
        for k in range(n):
            for sg in (1, -1):
                x = np.clip(-1 + 2 * (k + .5 + sg * .22 + s.rng.uniform(-.15, .15)) / n, -.93, .93); l = ln * s.rng.uniform(.55, 1.5) * R; s.spike(pt(x * .92, sg * gap * (1.35 - .6 * x * x), -.055), (s.rng.normal() * .15, -sg, .05), l * .19, l, "mouth", tooth, light(tooth, .2), bend=(0, 0, -l * .15))

    def peepers(s, x, y, r, pupil="slit", heavy=1., front=.86, ball=1., shy=False):
        """Eyes sunk under a heavy fold of the body."""
        R = s.R; o = s.q(x, y, front); s.use(dark(s.c["skin"], .72), SKIN); s.add("face", Ball(o + s.q(0, 0, .03), (r * 1.7 * R, r * 1.15 * R, r * 1.5 * R)), .03 * R, cut=True); s.use(dark(s.c["skin"], .12), s.surf)
        if shy: s.add("face", Chain([s.row(x - r * 2.0, y + r * 1.75, front + .08, r * .55)[:4], s.row(x - r * .3, y + r * 1.25, front + .13, r * .85)[:4], s.row(x + r * 1.4, y + r * .55, front + .06, r * .80)[:4], s.row(x + r * 2.4, y - r * .5, front - .12, r * .45)[:4]]), .05 * R)          # worried, not cross
        else: s.add("face", Chain([s.row(x - r * 2.2, y - r * .1, front + .10, r * .55)[:4], s.row(x - r * .4, y + r * .85, front + .13, r * .80 * heavy)[:4], s.row(x + r * 1.5, y + r * 1.55, front + .03, r * .70)[:4], s.row(x + r * 2.8, y + r * 1.2, front - .18, r * .35)[:4]]), .06 * R)
        s.eye(o - s.q(0, 0, .02), r * R * ball, (.2, .0, 1), "face", pupil=pupil)

    def go(s, h=.022, tris=5000):
        R = s.R; s.sculpt(h * R, (-.05 * R, -.06 * R, -1.65 * R), (1.65 * R, 2.3 * R, 1.65 * R)); s.tris = tris; s.shade(dark(s.c["skin"], .45), ss(-.1, -.8, s.N[:, 1]) * .6 + ss(.4, .1, s.P[:, 1] / R) * .35); return s

    def bubbles(s, n, r=(.05, .13), col=None, where=None):
        w = where(s.P, s.N) if where else ss(.0, .5, s.N[:, 1]); c = light(s.c["belly"], .15) if col is None else col
        for i in s.rng.choice(len(w), n, p=w / w.sum()): q = s.rng.uniform(*r) * s.R; s.ball(s.P[i] + s.N[i] * q * .25, q, s.dom[i], c, SLIME, seg=10, rings=7)


def mossling(d):
    """A boulder that has been asleep long enough to grow a garden, and is shy about being noticed."""
    from beasts_quad import flower
    s = Blob("mossling", d, STONE); c, m, k = s.c["skin"], s.c["belly"], s.c["detail"]; R = s.R; r = s.rng; s.use(c, STONE); s.heap(1.0, .94, 5, (.22, .34)); s.feet(4, .20, .74, dark(c, .2)); s.maw(.20, .64, 0, .1, .045, .95, droop=.06); s.peepers(.31, .98, .135, "round", 1.6, .82, 1., shy=True); s.go(.021, 5000); P, N = s.P, s.N
    s.mottle((.30, .29, .27), 4., .5, .66, .7); s.mottle((.58, .56, .47), 9., .60, .70, .6, 1., 3); face = ss(.45, .75, P[:, 2] / R) * (P[:, 1] < 1.20 * R) * (np.abs(P[:, 0]) < .62 * R); s.shade(dark(m, .35), ss(-.15, .35, N[:, 1] + (s.noise(7.) - .5)) * (1 - face) * .95)
    s.tufts(720, lambda P, N, bb: s.isin("body", "face") * (1 - face) * ss(-.25, .35, N[:, 1] + (s.noise(7.) - .5) * .9), .062, .016, dark(m, .15), mix(m, (.60, .64, .28), .55), lift=1.2, jitter=1., flow=lambda p, n: (n[0], -.3, n[2]), kind=SKIN, flat=.5)
    top = P[P[:, 1].argmax()]; s.pivot("sprout", "body", top - V3(0, .03, 0)); fern = V3(.25, .38, .13)
    for i in range(9): a = 6.283 * i / 9 + r.normal() * .15; s.frond(top + V3(np.sin(a), 0, np.cos(a)) * .03 - V3(0, .02, 0), (np.sin(a) * .7, 1, np.cos(a) * .7), r.uniform(.30, .44) * R / .55, "sprout", mix(fern, (.42, .48, .16), r.random() * .7), n=8, droop=.55, wd=.30)
    for i in range(3): a = r.uniform(0, 6.28); o = top + V3(np.sin(a), 0, np.cos(a)) * .05; q = [o + V3(0, .20, 0) + V3(np.sin(a) * (np.cos(b) * .035 * (1 - b / 12)), np.sin(b) * .035 * (1 - b / 12), np.cos(a) * np.cos(b) * .035 * (1 - b / 12)) for b in np.linspace(3.1, 10., 8)]; s.tube([tuple(o) + (.010,), tuple(o + V3(0, .10, 0)) + (.009,)] + [tuple(v) + (.008 - .0006 * j,) for j, v in enumerate(q)], "sprout", dark(fern, .2), (.50, .50, .22), SKIN, sides=5, n=24)          # and three still curled
    for i in range(7): x = -.55 + 1.1 * i / 6; p = s.q(x, 1.30 - .20 * x * x, .80 - .30 * x * x); s.frond(p, (x * .5, .35, 1), r.uniform(.20, .28) * R / .55 * (1.15 if abs(x) > .3 else .8), "face", mix(fern, (.42, .48, .16), r.random() * .6), n=6, droop=1.0, wd=.30)          # a fringe to look out from under
    for i in r.choice(len(P), 22, p=(lambda w: w / w.sum())(ss(.1, .6, N[:, 1]) * s.isin("body") * (1 - face))): flower(s, P[i] + N[i] * .045, N[i] + V3(0, .3, 0), r.uniform(.026, .042), "body", k if r.random() < .75 else V3(.62, .60, .80))
    q = s.q(-.62, 1.02, .52); i = np.linalg.norm(P - q, axis=1).argmin(); n = N[i]; q = P[i]; f = unit(np.cross(n, [1, .4, 0])); x = np.cross(f, n); sh = V3(.52, .33, .19)          # a snail, going home
    s.tube([tuple(q - f * .055 + n * .004) + (.004,), tuple(q + n * .010) + (.017,), tuple(q + f * .055 + n * .014) + (.014,), tuple(q + f * .080 + n * .034) + (.011,)], "body", (.55, .50, .38), (.64, .58, .45), SLIME, sides=7, n=10); s.tube([tuple(q + n * .048 - f * .006 + (f * np.cos(b) + n * np.sin(b)) * .036 * (1 - b / 15) + x * .0012 * b) + (.022 * (1 - b / 16),) for b in np.linspace(0, 13.5, 26)], "body", sh, light(sh, .35), HORN, sides=7, n=44, ridge=.05); [s.tube([tuple(q + f * .080 + n * .040) + (.003,), tuple(q + f * .10 + n * .066 + x * sg * .014) + (.004,)], "body", (.64, .58, .45), (.12, .10, .08), SKIN, sides=4, n=3) for sg in (-1, 1)]
    return s


def bog_lurker(d):
    """The bog itself, risen: peat and root and what it has swallowed, with one mouth as wide as it is."""
    s = Blob("bog_lurker", d, FUR); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; R = s.R; r = s.rng; s.heap(1.34, .92, 14, (.16, .38)); s.use(dark(c, .1), FUR)
    for i in range(13): a = r.uniform(.7, 5.6); s.add("body", L([s.row(np.sin(a) * .78, 1.15, np.cos(a) * .78, .10), s.row(np.sin(a) * 1.02, .65, np.cos(a) * 1.02, .13), s.row(np.sin(a) * 1.22, .20, np.cos(a) * 1.22, .17)]), .10 * R, mirror=False)
    s.maw(.86, .68, 11, .13, .060, .98, (.42, .33, .20), (.055, .035, .03), .16)
    for x, y, q in ((.40, 1.12, .150), (-.33, 1.20, .095), (-.60, 1.02, .060)):   # three eyes, no two alike
        o = s.q(x, y, .84 - .25 * x * x); s.use(dark(c, .6), SKIN); s.add("face", Ball(o + s.q(0, 0, .04), (q * 1.6 * R, q * 1.1 * R, q * 1.5 * R)), .03 * R, cut=True, mirror=False); s.use(dark(c, .1), FUR); s.add("face", Chain([s.row(x - q * 2.2, y + q * .3, .90, q * .5)[:4], s.row(x, y + q * 1.35, .97 - .25 * x * x, q * .85)[:4], s.row(x + q * 2.2, y + q * .2, .88, q * .5)[:4]]), .05 * R, mirror=False); s.add("face", Chain([s.row(x - q * 1.5, y - q * .9, .92 - .2 * x * x, q * .4)[:4], s.row(x + q * 1.5, y - q * .9, .92 - .2 * x * x, q * .4)[:4]]), .05 * R, mirror=False); s.eye(o, q * R, (x * .4, .0, 1), "face", pupil="bar", mirror=False)
    s.go(.021, 6500); P, N = s.P, s.N; s.mottle((.095, .075, .06), 4., .48, .64, .8); s.mottle((.34, .25, .15), 7., .60, .70, .5, 1., 2); s.shade(b, ss(.25, .8, N[:, 1] + (s.noise(5.) - .5) * .8) * .85 * ~s.isin("mouth")); s.shade((.05, .05, .045), ss(.30, .05, P[:, 1] / R) * .7)
    s.tufts(420, lambda P, N, bb: s.isin("body") * ss(.3, .9, N[:, 1]), .10, .012, dark(k, .3), mix(k, (.55, .50, .22), .4), lift=1.1, jitter=.7, kind=SKIN)
    s.tufts(150, lambda P, N, bb: s.isin("body", "mouth", "face") * ss(.35, -.2, N[:, 1]) * (P[:, 1] > .45 * R) * ss(.0, .5, P[:, 2] / R + .5), .30, .013, dark(k, .35), mix(k, c, .4), lift=.06, flow=lambda p, n: (0, -1, 0), kind=SLIME, seg=5, flat=.4)          # weed, hanging off its lip
    for i in range(12):                                                       # roots through it, in at one side and out at the other
        j = s.spot(s.isin("body") * ss(-.4, .3, N[:, 1]) * ((P[:, 2] < .5 * R) | (P[:, 1] < .5 * R))); q, n = P[j], N[j]; t = unit(np.cross(n, r.normal(size=3))); l = r.uniform(.14, .34) * R; w = r.uniform(.022, .045) * R; s.tube([tuple(q - t * l - n * w * 2) + (w,), tuple(q - t * l * .3 + n * w * 1.6) + (w * 1.1,), tuple(q + t * l * .5 + n * w * 1.2) + (w * .8,), tuple(q + t * l * 1.1 - n * w * 2) + (w * .5,)], "body", (.20, .145, .10), (.32, .245, .17), BARK, sides=6, n=11)
    wood = V3(.25, .205, .155); keel0, keel1 = s.q(.62, 1.10, -.98), s.q(-.52, 1.46, -.42); u = unit(keel1 - keel0); x = unit(np.cross(u, [0, 1, 0])); y = np.cross(x, u); y = y if y[1] > 0 else -y          # half a rowing boat, ribs up
    s.tube([tuple(keel0 - u * .10) + (.034,), tuple(lerp(keel0, keel1, .5) - y * .05) + (.036,), tuple(keel1) + (.030,), tuple(keel1 + u * .10 + y * .20) + (.022,), tuple(keel1 + u * .13 + y * .30) + (.030,)], "body", dark(wood, .2), wood, BARK, sides=6, n=18)
    for i in range(5):
        q = lerp(keel0, keel1, .1 + .2 * i); w = .20 + .06 * np.sin(i / 4 * 3.14)
        for sg in (-1, 1): h = r.uniform(.6, 1.) if i % 2 else r.uniform(.9, 1.15); s.tube([tuple(q) + (.022,), tuple(q + x * sg * w * .75 + y * .07 * h) + (.021,), tuple(q + x * sg * w * 1.05 + y * .24 * h) + (.018,), tuple(q + x * sg * w * .98 + y * .36 * h) + (.010,)], "body", dark(wood, .25), wood, BARK, sides=5, n=10)
    for i in range(2): q = lerp(keel0, keel1, .45) + x * (.215 + .012 * i) + y * (.10 + .085 * i); s.box(q, (.24, .038, .010), "body", mix(wood, (.30, .34, .33), .4 * i), BARK, A([u, y, x]), chip=.12)
    for i in range(14):                                                       # reeds and a mace or two
        a = r.uniform(1.7, 4.6); p = s.q(np.sin(a) * r.uniform(.3, .75), 1.25, np.cos(a) * .6); l = r.uniform(.40, .85) * R; dd = V3(np.sin(a) * .3, 1, np.cos(a) * .3); s.tube([tuple(p) + (.010,), tuple(p + dd * l * .6) + (.008,), tuple(p + dd * l + V3(np.sin(a), -.2, np.cos(a)) * l * (.3 if i % 5 else 0)) + (.001,)], "body", (.25, .27, .13), (.50, .46, .24), SKIN, sides=4, n=6, flat=.4)
        if i % 5 == 0: s.tube([tuple(p + dd * l * .85) + (.004,), tuple(p + dd * l * .9) + (.024,), tuple(p + dd * l * 1.1) + (.024,), tuple(p + dd * l * 1.14) + (.004,)], "body", (.27, .165, .09), None, FUR, sides=7, n=7)
    return s


def crust(s, seeds, bare, size, gap, th, tint, hot):
    """Cold plates that fit each other: one for each seed, cut where it meets its neighbours, the seams left open on the fire.
    The first `bare` seeds stay without a plate: those are the holes it looks and roars through."""
    from scipy.spatial import cKDTree
    P, N, R, r = s.P, s.N, s.R, s.rng; at = [P[i] for i in seeds]; nn = [N[i] for i in seeds]; tree = cKDTree(P); near = cKDTree(at)
    for k in range(bare, len(at)):
        p, n = at[k], unit(nn[k]); x = unit(np.cross(n, [.2, 1, .1])); y = np.cross(n, x); poly = [V3(np.cos(a), np.sin(a), 0)[:2] * size * 1.25 for a in np.linspace(0, 6.283, 11)[:-1]]
        for o in near.query_ball_point(p, size * 3.2):
            if o == k: continue
            v = at[o] - p; dv = np.array([v @ x, v @ y]); l = np.linalg.norm(dv)
            if l < 1e-4: continue
            dv /= l; lim = np.linalg.norm(v) * (.78 if o < bare else .5) - gap; out = []
            for a, b in zip(poly, poly[1:] + poly[:1]):
                da, db = a @ dv - lim, b @ dv - lim
                if da <= 0: out.append(a)
                if da * db < 0: out.append(a + (b - a) * da / (da - db))
            poly = out
            if len(poly) < 3: break
        if len(poly) < 3: continue
        poly = [q for i, q in enumerate(poly) if np.linalg.norm(q - poly[i - 1]) > size * .10]; m = len(poly)
        if m < 3: continue
        poly = [q * r.uniform(.93, 1.) for q in poly]; c0 = sum(poly) / m; tilt = r.normal(size=2) * .10
        def put(q, h):
            w = p + x * q[0] + y * q[1]; i = tree.query(w)[1]; return w + n * ((P[i] - w) @ n + h * R + (q @ tilt))
        Pp, Nn, I, C = [], [], [], []; cc = tint(p) * r.uniform(.75, 1.3); hh = th * r.uniform(.75, 1.3); bone = s.dom[seeds[k]]; bone = "face" if bone == "mouth" else bone
        def face(v, col, nrm):
            b = len(Pp); Pp.extend(v); Nn.extend([nrm] * len(v)); C.extend(col); f = np.cross(v[1] - v[0], v[2] - v[0]) @ nrm > 0; I.extend([b, b + j, b + j + 1] if f else [b, b + j + 1, b + j] for j in range(1, len(v) - 1))
        for i in range(m):
            a, b = poly[i], poly[(i + 1) % m]; e = unit(x * (a + b)[0] + y * (a + b)[1]); ia, ib = c0 + (a - c0) * .80, c0 + (b - c0) * .80; jc = cc * r.uniform(.8, 1.35)
            face([put(a, -.03), put(b, -.03), put(b, hh * .75), put(a, hh * .75)], [hot, hot, mix(cc, hot, .22), mix(cc, hot, .22)], unit(e + n * .15)); face([put(a, hh * .75), put(b, hh * .75), put(ib, hh), put(ia, hh)], [jc * 1.25] * 2 + [jc] * 2, unit(n + e * .8)); face([put(ia, hh), put(ib, hh), put(c0, hh * r.uniform(.95, 1.15))], [jc, jc, cc * 1.15], unit(n + e * .10))
        s.mesh(Pp, Nn, I, bone, cc, STONE, cols=np.clip(C, 0, 1))


def spread(s, first, size, on):
    """Seeds no closer than `size`, the given places first."""
    from scipy.spatial import cKDTree
    P = s.P; t = cKDTree(P); got = [t.query(q)[1] for q in first]
    for i in s.rng.permutation(np.where(on)[0])[:9000]:
        if min(np.linalg.norm(P[i] - P[g]) for g in got) > size: got.append(i)
    return got


HOT, FIRE = V3(.80, .23, .035), V3(1., .60, .14)


def magma_ooze(d):
    """A small volcano that went for a walk: plates of its own cold skin ride on the fire, it looks out through two holes in them
    and roars through a split, and the crater on its head runs over."""
    s = Blob("magma_ooze", d, SLIME); c = s.c["skin"]; R = s.R; r = s.rng; s.c["skin"] = HOT * .62; s.heap(1.24, .84, 6, (.16, .28), .0)
    s.use(HOT * .62, SLIME); s.add("body", L([(0, 1.2 * R, -.06 * R, .62 * R, .3 * R, .60 * R), (.03 * R, 1.78 * R, -.10 * R, .36 * R, .2 * R, .36 * R)]), .14 * R); s.add("face", Chain([s.row(-.42, 1.22, .72, .14)[:4], s.row(0, 1.16, .86, .16)[:4], s.row(.42, 1.22, .72, .14)[:4]]), .12 * R)
    mw = [(x, .74 + .075 * (-1) ** i - .13 * abs(x) ** 1.5) for i, x in enumerate(np.linspace(-.56, .56, 7))]; pt = lambda x, y, z=0.: tuple(s.q(x, y, .94 - .42 * x * x + z))
    s.use((.98, .50, .10), SKIN, 0, 0); s.add("mouth", Chain([pt(x, y, .0) + (.085 * R * (1.25 - 1.0 * abs(x)),) for x, y in mw]), .02 * R, cut=True); s.add("mouth", Ball(pt(0, .74, -.18), (.40 * R, .12 * R, .24 * R)), .03 * R, cut=True)
    s.go(.021, 5000); P, N = s.P, s.N; low = ss(.40, .10, P[:, 1] / R); s.mottle(HOT, 5. / R * .6, .45, .62, .8); s.mottle(FIRE, 7. / R * .6, .54, .68, .8, None, 2); s.shade((.26, .05, .02), low * .75); s.shade((1., .72, .26), s.isin("mouth") * ss(.62, .30, s.open)); s.shade((.30, .06, .02), s.isin("face", "mouth") * ss(.62, .8, s.open) * .7); s.shade((1., .72, .26), ss(1.62, 1.80, P[:, 1] / R) * .9)
    eyes = [(sg * .34, 1.13, .84) for sg in (-1, 1)]; first = [s.q(*e) for e in eyes] + [A(pt(x, y)) for x, y in mw]
    seeds = spread(s, first, .255 * R, (P[:, 1] > .07 * R) & (N[:, 1] > -.5) & ~((np.linalg.norm((P - s.q(.03, 1.9, -.1))[:, [0, 2]], axis=1) < .33 * R) & (P[:, 1] > 1.6 * R)))
    crust(s, seeds, 9, .30 * R, .017 * R, .085, lambda p: mix(c, V3(.20, .185, .18), .75 * r.random() ** 2), HOT)
    for i, e in enumerate(eyes): q = s.q(*e); i_ = np.linalg.norm(P - q, axis=1).argmin(); o = unit(N[i_] + V3(0, 0, .6)); sg = np.sign(e[0]); y = unit(V3(sg * .42, 1, 0) - o * (V3(sg * .42, 1, 0) @ o)); s.ball(P[i_] - o * .01 * R, (.115 * R, .062 * R, .05 * R), "face", (1, 1, 1), surf="glow", seg=9, rings=5, basis=A([np.cross(y, o), y, o]))          # holes, not eyeballs: a slant of white heat
    top = s.q(.03, 1.80, -.10)                                                  # the crater, its rim broken low on one side, and what runs out of it
    G = [[top + V3(np.sin(a) * rr, y - (.10 if abs((a - .55 + 3.14) % 6.283 - 3.14) < .5 else 0) * (y > 0) + .03 * np.sin(a * 5 + 1), np.cos(a) * rr) * R for a in np.linspace(0, 6.283, 17)] for y, rr in ((-.26, .47), (-.02, .37), (.12, .30), (.10, .22), (-.06, .17))]; s.shell(G, "body", c, STONE, edge=HOT, thick=.03 * R, C=np.clip([mix(c, V3(.22, .20, .19), r.random()) * (1.2 if k_ // 17 == 2 else 1.) for k_ in range(85)], 0, 1)); s.ball(top + V3(0, .02, 0) * R, (.25 * R, .05 * R, .25 * R), "body", (1, 1, 1), surf="glow", seg=12, rings=4)
    for a, l in ((.55, 9), (.30, 6), (3.6, 5)):
        rows = []; q = top + V3(np.sin(a) * .30, .06, np.cos(a) * .30) * R; dv = V3(np.sin(a), 0, np.cos(a))
        for t in range(l): i_ = np.linalg.norm(P - q, axis=1).argmin(); rows.append(tuple(P[i_] + N[i_] * (.10 if t else .16) * R) + (.052 * R * (1 - .45 * t / l) * (1.25 if t == l - 1 else 1),)); q = P[i_] + (dv * .06 + V3(r.normal() * .03, -.15, 0)) * R
        s.tube(rows, "body", FIRE, HOT, SLIME, sides=7, n=l * 3)
    for x, up_, l in ((-.30, 1, .13), (-.06, 1, .19), (.20, 1, .11), (.36, -1, .12), (-.18, -1, .16), (.10, -1, .10)): s.spike(pt(x, .74 + .11 * up_ - .1 * abs(x), -.03), (.1 * r.normal(), -up_, .05), .040 * R, l * R, "mouth", c * .9, mix(c, HOT, .5), kind=STONE, sides=4)      # splinters of crust left hanging in the split
    s.bubbles(5, (.035, .07), FIRE); return s


def ooze_droplet(d):
    """What is left when it bursts: one round coal, white with ash on top, cracked right across, rolling after you."""
    s = Blob("ooze_droplet", d, SLIME); c = s.c["skin"]; R = s.R; r = s.rng; s.c["skin"] = HOT * .7; s.use(HOT * .7, SLIME); s.add("body", Ball((0, .86 * R, 0), (.93 * R, .86 * R, .93 * R)), .05 * R)
    for i in range(5): n = unit(r.normal(size=3) + V3(0, .3, -.3)); s.add("body", Ball(V3(0, .86 * R, 0) + n * R * .72, V3(1, 1, 1) * r.uniform(.26, .38) * R), .10 * R)
    pt = lambda x, y, z=0.: tuple(s.q(x, y, np.sqrt(max(.88 - x * x, .02)) + z)); mw = [(x, .66 + .28 * x + .06 * (-1) ** i) for i, x in enumerate(np.linspace(-.66, .60, 6))]; s.use((1., .58, .14), SKIN, 0, 0); s.add("mouth", Chain([pt(x, y) + (.075 * R * (1.2 - abs(x)),) for x, y in mw]), .02 * R, cut=True)
    s.go(.024, 3200); P, N = s.P, s.N; s.mottle(FIRE, 6., .50, .66, .8); s.shade((1., .76, .30), s.isin("mouth") * ss(.5, .1, s.open)); eyes = [(-.30, 1.16, .84, .125), (.36, 1.22, .80, .085)]; first = [s.q(*e[:3]) for e in eyes] + [A(pt(x, y)) for x, y in mw]
    seeds = spread(s, first, .37 * R, (P[:, 1] > .10 * R)); ash = V3(.44, .41, .39); crust(s, seeds, 8, .46 * R, .020 * R, .10, lambda p: mix(c * .85, ash, ss(.95, 1.6, p[1] / R + r.normal() * .15) * .8), HOT)
    for x, y, z, w in eyes: q = s.q(x, y, z); i_ = np.linalg.norm(P - q, axis=1).argmin(); o = unit(N[i_] + V3(0, 0, .4)); u = unit(V3(0, 1, 0) - o * o[1]); s.ball(P[i_] - o * .01 * R, (w * R, w * .85 * R, .05 * R), "face", (1, 1, 1), surf="glow", seg=9, rings=5, basis=A([np.cross(u, o), u, o]))
    s.tufts(26, lambda P, N, b: ss(.6, .95, N[:, 1]), .10 * R, .035 * R, ash, light(ash, .2), lift=.6, kind=STONE); return s


# ---------------------------------------------------------------- long bodies
class Worm(Beast):
    def __init__(s, name, d, surf=SCALE, flat=1., tail=.15, cr=0.):
        super().__init__(name, d); r, sp, n = s.sh["radius"], s.sh["spacing"], s.sh["segments"]; s.r, s.sp, s.nb = r, sp, n - 4; s.surf = surf; s.flat = flat; s.cr = cr; s.soft = .10 * sp / .4; s.y = r
        s.pivot("mid", "", (0, r, 0)); par = "mid"
        for i in range(3): s.pivot("f%d" % i, par, (0, r, sp * (i + 1))); par = "f%d" % i
        s.P0 = V3(0, r, sp * 3.8); s.pivot("head", par, s.P0); s.pivot("jaw", "head", s.P0 + V3(0, -.35 * r, 0)); par = "mid"
        for i in range(s.nb): s.pivot("b%d" % i, par, (0, r, -sp * (i + 1))); par = "b%d" % i
        s.keys = [("b%d" % i, -sp * (i + 1)) for i in range(s.nb)][::-1] + [("mid", 0.)] + [("f%d" % i, sp * (i + 1)) for i in range(3)]; s.z0, s.z1 = -sp * (s.nb + .9), s.P0[2]; s.tail = tail; s.at_mouth = s.P0 + V3(0, -.2 * r, 2.2 * r)

    def rad(s, z):
        """Half width of the body at z: a slim neck, a full belly, a long tail."""
        t = np.clip(-z / -s.z0, 0, 1); f = np.clip(z / s.z1, 0, 1); return s.r * (1 - (1 - s.tail) * t ** 1.5) * (1 - .22 * f ** 1.5)

    def yc(s, z): return s.r - (s.r - s.rad(z) * s.flat * .9) * float(z < 0) * .9          # the tail lies on the ground

    def tube_(s, ring=0., belly=True):
        for key, z in s.keys:
            a = z + s.sp * .62 if key != "f2" else s.z1; e = z - s.sp * .62 if key != s.keys[0][0] else s.z0; s.use(s.c["skin"], s.surf, s.cr); rows = [(0, s.yc(q), q, s.rad(q) * (1 + ring * np.cos((q - z) / s.sp * 6.283)), s.rad(q) * .92 * s.flat * (1 + ring * np.cos((q - z) / s.sp * 6.283)), s.rad(q) * .86 * s.flat) for q in np.linspace(e, a, 5)]; s.add(key, L(rows), .03)

    def H(s, t, u, x=0.): return s.P0 + V3(x, u, t) * s.r
    def R(s, t, u, w, ru, rd=None, x=0.): return tuple(s.H(t, u, x)) + (w * s.r, ru * s.r, (ru if rd is None else rd) * s.r)
    def jawed(s, *rows, k=.02): s.add("jaw", L([s.R(*q) for q in rows]), k)
    def headed(s, *rows, k=.03, x=0.): s.add("head", L([s.R(*q, x=x) if len(q) < 6 else s.R(*q[:5], x=q[5]) for q in rows]), k)

    def gape(s, t0, t1, u, w, gap=.03): s.use(MOUTH, SKIN, 0, 0); s.add("head", L([s.R(t0 + (t1 - t0) * i / 4, u, w, gap + .015 * i) for i in range(5)]), .005, cut=True); s.use(s.c["skin"], s.surf, 0)

    def look(s, t, u, x, r, brow=1., pupil="slit", out=(.8, .25, .55)):
        s.use(dark(s.c["skin"], .5), SKIN, 0); s.add("head", Ball(s.H(t, u, x * 1.06), (r * 1.3 * s.r, r * 1.25 * s.r, r * 1.5 * s.r)), .01, cut=True); s.use(s.c["skin"], s.surf, 0)
        if brow: s.add("head", L([s.R(t - 2.2 * r, u + 1.5 * r, .6 * r, .6 * r, x=x), s.R(t, u + 1.4 * r, 1.0 * r, .65 * r, x=x * 1.12), s.R(t + 1.9 * r, u + (1.1 - .6 * brow) * r, .6 * r, .45 * r, x=x * .86)]), .012)
        s.eye(s.H(t, u, x), r * s.r, out, pupil=pupil)

    def teeth(s, t0, t1, w0, w1, uu, ul, ln, n, fang=2.4):
        k = s.r
        for i in range(n):
            q = i / (n - 1); t, w = t1 + (t0 - t1) * q, w1 + (w0 - w1) * q ** .7; l = ln * (fang if i == 1 else 1 - .3 * q) * k; s.spike(s.H(t, uu, w), (.06, -1, .02), min(l * .20, ln * .34 * k), l, "head", TOOTH, bend=(0, 0, -l * .22), mirror=True)
            if i != 1: s.spike(s.H(t - .05, ul, w * .92), (.05, 1, .05), ln * .22 * k, ln * .95 * k, "jaw", TOOTH, bend=(0, 0, -l * .1), mirror=True)

    def fan(s, at, ln, a0, a1, col, edge, ribs=6, back=.55, web=.80, torn=0.):
        """The neck frill: bony ribs with skin between."""
        o = s.H(*at); k = s.r
        for sd, sg in (("l", -1), ("r", 1)): s.pivot("frill_" + sd, "head", o * A([sg, 1, 1]))
        tip = [o + V3(np.cos(a) * ln * (1 - .18 * abs(j - ribs / 2.2) / ribs * 2), np.sin(a) * ln, -back * ln) * k for j, a in enumerate(np.linspace(a0, a1, ribs))]
        for t in tip: s.tube([tuple(o + (t - o) * .05) + (.10 * k,), tuple((o + t) / 2 + V3(0, 0, .10 * k)) + (.06 * k,), tuple(t) + (.004,)], "frill_*", dark(s.c["skin"], .15), light(col, .3), HORN, sides=5, n=7, mirror=True)
        for a, b in zip(tip[:-1], tip[1:]):
            web_ = web; web = web - torn * s.rng.random() ** 1.5
            G = [[o * (1 - r) + (a * (1 - v) + b * v) * r * (1 - (1 - web) * 4 * v * (1 - v) * r) * 1.0 + o * r * (1 - web) * 4 * v * (1 - v) * r + V3(0, 0, .07 * k * np.sin(np.pi * v) * r) for v in np.linspace(0, 1, 5)] for r in np.linspace(.04, .96, 7)]; rr = np.repeat(np.linspace(0, 1, 7), 5); C = A(col)[None] * (.55 + .45 * rr)[:, None] * (1 - .35 * (np.sin(rr * 17) > .55))[:, None]; C[rr > .9] = A(edge); s.sheet(G, "frill_*", col, cols=np.clip(C, 0, 1), mirror=True); web = web_

    def bone_at(s, z): return min(s.keys, key=lambda q: abs(q[1] - z))[0]

    def go(s, h=.016, tris=8000):
        s.sculpt(h, (-.02, -.04, s.z0 - .06), (s.r * 2.6, s.r * 4.2, s.z1 + s.r * 4.2)); s.tris = tris; N, P = s.N, s.P; long = ~s.isin("head", "jaw"); s.shade(s.c["belly"], ss(-.15, -.6, N[:, 1]) * .95); s.shade(dark(s.c["skin"], .45), ss(.55, .95, N[:, 1]) * .6 * long); return s

    def ventral(s): s.C *= (1 - .35 * (np.sin(s.P[:, 2] * 85) > .55) * ss(-.35, -.7, s.N[:, 1]) * ~s.isin("head", "jaw"))[:, None]          # broad belly scales

    def crest(s, n, ln, z0, z1, col, tip=None, lean=-.9, w=.22, kind=HORN, x=0., fn=None):
        for i in range(n): z = z1 + (z0 - z1) * i / (n - 1); r = s.rad(z); l = ln * (fn(i / (n - 1)) if fn else 1) * (.35 + .65 * r / s.r); p = V3(x * r, s.yc(z) + r * .88 * s.flat * np.sqrt(max(1 - x * x, .05)), z); s.spike(p, (x * .8, 1, lean), l * w, l, s.bone_at(z), col, tip, kind=kind, mirror=x > 0)


def mire_serpent(d):
    s = Worm("mire_serpent", d, SCALE, .96, .10); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; s.tube_(); s.use(c, SCALE)
    s.headed((-.7, .02, .85, .72, .70), (.2, .12, 1.18, .72, .60), (.95, .10, 1.02, .58, .42), (1.75, -.02, .66, .40, .26), (2.35, -.12, .42, .28, .18)); s.headed((.0, .02, .30, .42, .42, .85), (.55, -.05, .30, .34, .34, .82)); s.jawed((-.1, -.52, .92, .26, .30), (.95, -.58, .80, .18, .22), (1.75, -.54, .52, .14, .16), (2.25, -.50, .28, .10, .12)); s.gape(.1, 3.0, -.38, 1.5, .035)
    s.look(1.02, .40, .62, .17); s.use(NOSE, SKIN); s.add("head", Ball(s.H(2.32, .08, .16), (.05 * s.r, .05 * s.r, .08 * s.r)), .004, cut=True); s.go(.0125, 8500); s.ventral(); z = s.P[:, 2]; long = ~s.isin("jaw")
    up = s.N[:, 1]; w_ = (s.noise(6.) - .5) * 1.6; s.shade((.27, .32, .19), long * ss(-.35, .1, up) * ss(.75, .35, up) * .85); bl = np.sin(z * 8.2 + w_)
    s.shade(dark(c, .65), long * ss(.15, .45, bl) * ss(-.45, -.1, up) * ss(.85, .55, up)); s.shade((.62, .50, .22), long * ss(.10, -.02, np.abs(bl - .08)) * ss(-.45, -.1, up) * ss(.85, .55, up) * .8); s.shade(dark(c, .35), long * ss(.60, .85, up) * .9); s.shade(b, ss(-.25, -.55, up)); s.shade((.44, .17, .13), s.isin("head", "jaw", "f2") * ss(-.35, -.7, up) * .5)          # an eel's back, a python's flank, a pale belly
    s.teeth(.5, 2.15, .72, .30, -.30, -.52, .20, 8, 2.9); s.fan((-.15, .1, .78), 2.3, -1.0, 1.15, k, mix(k, b, .6), 7, .55, .80, .5); s.crest(26, .10, s.z0 * .8, s.z1 * .8, k, light(k, .4), w=.28); s.tube([tuple(s.H(.8, -.40)) + (.03,), tuple(s.H(1.9, -.38)) + (.022,), tuple(s.H(2.9, -.42)) + (.012,)], "jaw", (.40, .08, .12), (.70, .20, .24), SLIME, sides=6, n=8, flat=.4)
    for sg in (-1, 1): s.tube([tuple(s.H(2.88, -.42)) + (.011,), tuple(s.H(3.15, -.40, sg * .12)) + (.007,), tuple(s.H(3.4, -.34, sg * .30)) + (.001,)], "jaw", (.62, .16, .20), None, SLIME, sides=5, n=5)
    s.tube([tuple(s.H(2.2, -.02, .34)) + (.012,), tuple(s.H(2.5, -.25, .95)) + (.009,), tuple(s.H(2.2, -.75, 1.6)) + (.001,)], "head", dark(c, .2), b, SKIN, sides=5, n=9, mirror=True); g = V3(.22, .27, .11); s.tufts(150, lambda P, N, bb: ss(.2, .8, N[:, 1]) * ~s.isin("jaw", "head"), .13, .013, g, light(g, .2), lift=.3, flow=lambda p, n: (n[0], -.4, -.8), kind=SKIN, seg=4); return s


def glacier_wyrm(d):
    s = Worm("glacier_wyrm", d, SCALE, 1.0, .12); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; r = s.rng; s.tube_(); s.use(c, SCALE)
    s.headed((-.7, .05, .82, .78, .74), (.1, .22, 1.05, .82, .66), (.85, .16, .84, .62, .46), (1.6, .0, .58, .44, .30), (2.45, -.06, .52, .40, .24), (2.75, -.14, .34, .24, .16)); s.headed((.2, -.05, .32, .40, .40, .72), (.8, -.12, .24, .30, .30, .66)); s.headed((2.2, .34, .16, .14, .14, .28), (2.55, .30, .18, .14, .14, .30)); s.jawed((-.2, -.55, .80, .28, .32), (.9, -.64, .64, .22, .26), (2.0, -.58, .44, .17, .20), (2.6, -.52, .28, .12, .16)); s.gape(.2, 3.3, -.36, 1.4, .04)
    s.look(.90, .42, .60, .15, 1.3); s.use(NOSE, SKIN); s.add("head", Ball(s.H(2.68, .22, .28), (.07 * s.r, .07 * s.r, .10 * s.r)), .005, cut=True); s.go(.0155, 8500); s.ventral(); up = s.N[:, 1]; s.shade((.17, .24, .33), ss(.0, .7, up) * .75); s.mottle((.62, .74, .80), 3., .46, .62, .7, ss(-.4, .3, up), 2, (1, 1, .45)); s.mottle((.10, .16, .25), 5., .56, .64, .7, ss(-.2, .4, up), 4); s.shade((.88, .91, .93), ss(.55, .95, up) * ss(.45, .62, s.noise(5., 6)) * .85); s.shade(b, ss(-.2, -.6, up))
    s.teeth(.5, 2.6, .60, .36, -.28, -.52, .24, 9, 1.8); s.fan((-.1, .15, .72), 2.2, -.9, 1.1, mix(k, c, .2), light(k, .55), 6, .8); H = s.H; hc = mix(k, (.28, .40, .58), .5)
    for (t, u, x), l, w, (dx, dy, dz), (bx, by, bz) in (((.15, .82, .48), 2.5, .22, (.30, .75, -1), (.25, .55, -.3)), ((-.15, .40, .92), 1.5, .15, (.75, .1, -1), (0, -.2, -.5)), ((.45, .85, .22), .9, .12, (.1, .9, -.6), (0, .2, -.2))): a = H(t, u, x); dd = unit(V3(dx, dy, dz)) * l * s.r; q = V3(bx, by, bz) * l * s.r * .4; s.tube([tuple(a - dd * .06) + (w * s.r,), tuple(a + dd * .4) + (w * .82 * s.r,), tuple(a + dd * .78 + q * .5) + (w * .45 * s.r,), tuple(a + dd + q) + (.002,)], "head", dark(hc, .35), light(k, .4), sides=8, n=16, ridge=.12, mirror=True)
    for i in range(44):                                                                         # a ridge of ice down the whole back
        z = s.z1 * .86 + (s.z0 * .9 - s.z1 * .86) * i / 43; rr = s.rad(z); x = r.normal() * .28; big = (.45 + .75 * rr / s.r) * r.uniform(.5, 1.15) * (1.35 if i % 3 == 0 else .8); s.crystal((x * rr, s.yc(z) + rr * .82, z), (x * .9, 1, -.75 + r.normal() * .15), .055 * big, .40 * big, s.bone_at(z), k)
    for i in range(20): a = r.uniform(-1, 1); s.spike(H(r.uniform(-.2, 2.1), -.78, .45 * a), (a * .2, -1, -.3), .012, r.uniform(.08, .24), "jaw", light(k, .3), light(k, .7), surf="crystal", sides=4)
    s.tube([tuple(H(2.4, .0, .45)) + (.016,), tuple(H(2.8, -.1, 1.1)) + (.012,), tuple(H(2.2, .3, 2.3)) + (.001,)], "head", c, light(k, .4), SKIN, sides=5, n=10, mirror=True); return s


def chitinous(name, d, hot=False):
    s = Worm(name, d, CHITIN, .74, .42, cr=.5 if hot else 0.); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; r = s.rng; R = s.r; s.y = R; s.tube_(-.13); g = s.c.get("glow"); s.use(k, CHITIN); s.headed((-.55, .10, .92, .34, .40), (-.1, .16, 1.20, .40, .42), (.45, .15, 1.24, .36, .36), (.95, .08, 1.02, .28, .28), (1.25, .02, .66, .18, .18)); s.headed((.55, .40, .20, .10, .1, .40), (1.0, .28, .18, .09, .1, .34), k=.05); s.use(dark(c, .1), CHITIN); s.jawed((-.1, -.30, .70, .16, .18), (.55, -.34, .58, .13, .15), (1.0, -.30, .30, .08, .09)); s.use(MOUTH, SKIN, 0, 0); s.add("head", L([s.R(.2 + .3 * i, -.17, 1.1, .035) for i in range(5)]), .01, cut=True); s.use(c, CHITIN)
    s.go(.0125, 7000)                                                                              # a flat shield, a cluster of bead eyes at each corner, and under it the hooks that were once its first legs
    for t_, u, x, w in ((.72, .26, 1.00, .115), (.50, .33, 1.10, .085), (.92, .22, .84, .080), (.66, .40, .92, .062)): s.eye(s.H(t_, u, x), w * R, (.8, .4, .5), pupil=None)
    for x, l in ((.10, .34), (.26, .30), (.40, .22)): s.spike(s.H(1.05, -.14, x), (-.15, -.4, 1), .06 * R, l * R, "head", dark(k, .3), (.60, .48, .34), mirror=True, sides=5, n=4)
    s.tube([tuple(s.H(-.05, -.34, .80)) + (.30 * R,), tuple(s.H(.65, -.52, 1.46)) + (.29 * R,), tuple(s.H(1.45, -.55, 1.42)) + (.20 * R,), tuple(s.H(2.05, -.50, .85)) + (.10 * R,), tuple(s.H(2.18, -.46, .22)) + (.004,)], "head", mix(k, (.42, .14, .06), .55), (.05, .035, .03) if not hot else (1., .45, .12), CHITIN, sides=9, n=18, mirror=True)
    s.spike(s.H(1.1, -.50, 1.30), (-1, 0, .3), .07 * R, .34 * R, "head", k, mirror=True); s.tube([tuple(s.H(1.25, .22, .38)) + (.075 * R,), tuple(s.H(2.6, .95, 1.1)) + (.055 * R,), tuple(s.H(3.7, 1.0, 2.3)) + (.035 * R,), tuple(s.H(4.3, .5, 3.4)) + (.002,)], "head", dark(k, .3), light(k, .25), CHITIN, sides=6, n=24, ridge=.22, mirror=True)
    for n_, (key, z) in enumerate(s.keys):                                                          # overlapping back plates and a pair of legs each
        rr = s.rad(z); y = s.yc(z); cc = np.clip(k * (.86 if n_ % 2 else 1.08), 0, 1); wd = 1.22 + (.10 if n_ % 2 else 0); lobes = .10 * (0 if hot else 1); G = [[(np.sin(a) * rr * wd * (1 + .05 * v), y + rr * (-.10 + .90 * np.cos(a) * (1 + .10 * v * v)) * .92, z + s.sp * (.52 - 1.16 * v) - .06 * np.sin(abs(a)) * rr + lobes * s.sp * np.sin(a * 9 + n_ * 1.7) * v ** 3 - (.16 * s.sp * v ** 2 * (np.cos(a * 5 + n_) > .2) if hot else 0)) for a in np.linspace(-1.62, 1.62, 11)] for v in np.linspace(0, 1, 5)]; C = np.array([cc * (.72 + .36 * v) * (1 - .12 * (abs(j - 5) == 2)) for v in np.linspace(0, 1, 5) for j in range(11)]); C[-11:] = (.62, .20, .05) if hot else mix(k, [(.56, .30, .12), (.50, .42, .16), (.34, .30, .14)][n_ % 3], .8)
        if not hot: C = np.where((np.abs(np.tile(np.linspace(-1.62, 1.62, 11), 5)) < .1)[:, None], C * 1.7, C); C = mix(C, np.tile([(.40, .22, .10), (.36, .31, .12), (.24, .22, .12)][n_ % 3], (55, 1)), .45)      # each one a leaf from another autumn
        s.shell(G, key, cc, CHITIN, C=np.clip(C, 0, 1))
        for x in (.0, .55): s.spike((x * rr, y + rr * .80 * np.cos(x), z - s.sp * .42), (x * .7, .8, -1), .12 * rr, (.36 if not hot else .55) * rr, key, cc, light(k, .3) if not hot else (1., .5, .15), mirror=x > 0)
        if key in ("f2",) or key == s.keys[0][0]: continue
        lr = max(rr, R * .62); hip = V3(rr * .80, y - rr * .10, z)
        for sd, sg in (("l", -1), ("r", 1)): s.pivot("%s_leg%s" % (key, sd), key, hip * A([sg, 1, 1]))
        kn = hip + V3(.95 * lr, .62 * lr, .02); an = V3(hip[0] + 1.85 * lr, .42 * lr, z - .03); ft = V3(hip[0] + 2.15 * lr, .0, z - .05); lc = mix(k, b, .35)
        s.tube([tuple(hip - V3(.1 * lr, 0, 0)) + (.15 * lr,), tuple((hip + kn) / 2 + V3(0, .06 * lr, 0)) + (.17 * lr,), tuple(kn) + (.10 * lr,)], key + "_leg*", lc, dark(lc, .35), CHITIN, sides=6, n=6, mirror=True); s.tube([tuple(kn) + (.12 * lr,), tuple((kn + an) / 2 + V3(.05 * lr, .04 * lr, 0)) + (.10 * lr,), tuple(an) + (.065 * lr,), tuple(ft) + (.004,)], key + "_leg*", dark(lc, .25), (.12, .08, .06), CHITIN, sides=6, n=9, mirror=True)
    z = s.z0; s.tube([(.35 * s.rad(z), s.yc(z), z + .10, .16 * R), (1.0 * R, .75 * R, z - .24, .13 * R), (1.7 * R, .30 * R, z - .62, .003)], s.keys[0][0], k, dark(k, .3), CHITIN, sides=6, n=10, mirror=True); return s


def rotback_centipede(d):
    s = chitinous("rotback_centipede", d); r = s.rng; g = V3(.36, .40, .18)
    for i in range(34): key, z = s.keys[r.integers(0, len(s.keys))]; rr = s.rad(z); a = r.uniform(-1.1, 1.1); p = V3(np.sin(a) * rr * 1.18, s.yc(z) + rr * .84 * np.cos(a), z + r.uniform(-.4, .3) * s.sp); q = r.uniform(.10, .26) * rr; s.ball(p, (q, q * .55, q), key, mix(g, (.74, .70, .46), r.random()), SLIME if i % 3 else SKIN, seg=8, rings=5)
    for i in range(16): key, z = s.keys[r.integers(1, len(s.keys))]; rr = s.rad(z); a = r.uniform(-.9, .9); p = V3(np.sin(a) * rr * 1.1, s.yc(z) + rr * .84 * np.cos(a), z); u = unit(V3(np.sin(a) * .6, 1, -.2)); l = r.uniform(.04, .09); s.tube([tuple(p) + (.010,), tuple(p + u * l) + (.008,)], key, (.78, .74, .60), None, SKIN, sides=5, n=3); s.ball(p + u * l, (.030, .017, .030), key, (.46, .30, .40), SKIN, seg=8, rings=4)
    return s


def cinderback_centipede(d):
    s = chitinous("cinderback_centipede", d, True); r = s.rng
    for x, l in ((.25, 1.1), (.62, .85), (.95, .6)): s.crystal(s.H(-.1, .38 - .2 * x, x), (x * .7, .75, -1.), .17 * s.r, l * s.r, "head", (.10, .09, .11), (.30, .28, .34), sides=5, mirror=True)      # obsidian horns
    for i in range(26): key, z = s.keys[r.integers(1, len(s.keys))]; rr = s.rad(z); a = r.uniform(-1., 1.); s.crystal((np.sin(a) * rr * 1.1, s.yc(z) + rr * .84 * np.cos(a), z), (np.sin(a), 1, -1.), r.uniform(.07, .14) * rr, r.uniform(.3, .65) * rr, key, (.09, .08, .10), (.34, .31, .38), sides=4)
    for key, z in s.keys[1:]: rr = s.rad(z); [s.ball((x * rr, s.yc(z) + rr * (.80 - .32 * x * x), z - s.sp * .60), (.17 * rr, .035 * rr, .09 * rr), key, (1, 1, 1), surf="glow", seg=8, rings=4, mirror=x > 0) for x in (0, .42, .80)]          # embers in the gap between two plates
    return s


def dunecarver(d):
    s = Worm("dunecarver", d, SCALE, .92, .14); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; r = s.rng; R = s.r; s.tube_(-.07); s.use(c, SCALE)
    s.headed((-.7, .02, .92, .80, .78), (.1, .10, 1.12, .80, .72), (.85, .04, .92, .66, .56), (1.45, -.02, .66, .48, .42), (1.75, -.04, .40, .30, .26)); s.use(k, HORN); s.headed((.0, .72, .62, .22, .20), (.9, .62, .52, .20, .18), (1.65, .34, .34, .16, .14), (2.15, .02, .06, .05, .05), k=.012); s.headed((-.2, .30, .22, .34, .34, .98), (.6, .24, .18, .28, .28, .92), (1.25, .08, .10, .16, .16, .70), k=.012)
    s.use(c, SCALE); s.jawed((-.2, -.58, .84, .28, .30), (.8, -.66, .66, .22, .24), (1.6, -.50, .34, .16, .18)); s.gape(.0, 2.6, -.32, 1.5, .06); s.look(.88, .36, .74, .13, 1.2); s.go(.0150, 8000); s.ventral(); s.mottle(mix(c, k, .6), 4., .48, .64, .7, ss(-.2, .4, s.N[:, 1])); s.shade((.90, .80, .60), s.isin('head', 'jaw') * ss(.75, 1., s.open) * .6); s.shade((.40, .16, .11), s.isin('head', 'jaw', 'f2') * ss(-.2, -.7, s.N[:, 1]) * .55)
    for row, (n, ln, w0, rad_) in enumerate(((14, .34, .62, 1.), (12, .28, .50, .7))):                               # rings of teeth in the gullet
        for i in range(n // 2 + 1): a = np.pi * i / (n // 2); up = np.cos(a) > 0; p = s.H(1.35 - row * .45, -.32 + np.cos(a) * .10, np.sin(a) * w0); s.spike(p, (-np.sin(a) * .5, -np.sign(np.cos(a) + 1e-6), .25), .05 * R, ln * R, "head" if up else "jaw", TOOTH, bend=(0, 0, -.06 * R), mirror=True)
    for u, l, x in ((-.25, 1.45, 1.05), (-.62, .95, .75)): s.tube([tuple(s.H(.7, u, x * .85)) + (.17 * R,), tuple(s.H(1.6, u - .06, x * 1.65)) + (.135 * R,), tuple(s.H(1.4 + l * .75, u - .08, x * 1.35)) + (.075 * R,), tuple(s.H(1.55 + l, u - .02, x * .62)) + (.003,)], "head" if u > -.5 else "jaw", dark(k, .2), (.72, .60, .42), HORN, sides=8, n=18, ridge=.16, mirror=True)
    for i in range(26):                                                                       # feelers round the mouth: it hunts by the tremble of the sand
        a = 6.283 * i / 26; at = s.H(1.05 + .25 * abs(np.sin(a)), -.25 + np.cos(a) * .52, np.sin(a) * .86); dv = unit(V3(np.sin(a) * .9, np.cos(a) * .7, .9)); l = r.uniform(.55, 1.05) * R; s.tube([tuple(at) + (.050 * R,), tuple(at + dv * l * .5 + V3(0, .05 * R, 0)) + (.036 * R,), tuple(at + dv * l + V3(0, -.22 * R, .1 * R)) + (.004,)], "head" if np.cos(a) > -.2 else "jaw", mix(c, k, .4), (.74, .36, .22), SKIN, sides=5, n=7)
    s.fan((-.35, .2, .85), 1.9, -.8, 1.1, (.52, .24, .14), light(c, .35), 7, 1.0, .72, .45)
    for key, z in s.keys:                                                                      # a shield on every ring of the body, sand-worn at the edge
        rr = s.rad(z); y = s.yc(z); G = [[(np.sin(a) * rr * (1.05 + .10 * v), y + rr * .92 * np.cos(a) * (1.02 + .13 * v), z + s.sp * (.40 - .92 * v) - .14 * rr * np.cos(a * 1.6) * v) for a in np.linspace(-1.15, 1.15, 11)] for v in np.linspace(0, 1, 5)]; C = np.array([np.clip(mix(k, c, .75 * ss(.35, 1., v)) * (1 - .35 * (abs(np.sin(j * 2.1 + z * 9)) > .8)) * r.uniform(.9, 1.1), 0, 1) for v in np.linspace(0, 1, 5) for j in range(11)]); C[-11:] = light(c, .35)
        if key not in ('f1', 'f2'): s.shell(G, key, k, HORN, C=C)
        for x in (0., .5, .85): p = V3(np.sin(x) * rr * 1.10, y + rr * 1.0 * np.cos(x), z - s.sp * .30); s.spike(p, (np.sin(x), .75, -1), .13 * rr, (.70 - .25 * x) * rr, key, k, light(k, .45), mirror=x > 0)
    return s


def ember_salamander(d):
    s = Worm("ember_salamander", d, SKIN, .84, .10, cr=.55); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; r = s.rng; R = s.r; s.tube_(); s.use(c, SKIN, .3)
    s.headed((-.7, -.02, .88, .66, .64), (.1, .06, 1.22, .66, .56), (.85, .02, 1.15, .52, .42), (1.5, -.08, .84, .36, .28), (1.85, -.14, .50, .22, .18)); s.jawed((-.1, -.46, 1.05, .22, .30), (.9, -.52, 1.0, .16, .24), (1.6, -.46, .62, .12, .16)); s.gape(.0, 2.5, -.34, 1.7, .035); s.headed((.55, .46, .26, .26, .26, .62), (.95, .44, .24, .24, .24, .60)); s.look(.88, .50, .70, .19, .30, "slit", (.7, .4, .6))
    for key, z in (("f1", s.sp * 2), ("b1", -s.sp * 2)):                                                      # four real legs, splayed
        rr = s.rad(z); hip = V3(rr * .75, s.yc(z) - .1 * rr, z)
        for sd, sg in (("l", -1), ("r", 1)): s.pivot("%s_leg%s" % (key, sd), key, hip * A([sg, 1, 1]))
        kn = V3(rr + .20, .26, z + .05); ft = V3(rr + .30, .045, z + .13); T = lambda p, w, u=None: tuple(p) + (w * R, (u or w) * R, (u or w) * R); m = key + "_leg*"; s.use(c, SKIN, .3, 1); s.add(m, L([T(hip - V3(.06, 0, 0), .50, .52), T((hip + kn) / 2 + V3(0, .02, 0), .42, .44), T(kn, .30)]), .04); s.add(m, L([T(kn, .31), T((kn + ft) / 2, .27), T(ft + V3(0, .02, 0), .26, .22)]), .03)
        for i in range(4): a = -.55 + .42 * i; e = ft + V3(np.sin(a) * .15, -.015, np.cos(a) * .15); s.add(m, L([T(ft, .14), T((ft + e) / 2 + V3(0, .02, 0), .10), T(e, .10, .08)]), .012, floor=True); s.ball(e, (.022, .015, .022), m, (.62, .34, .09), SKIN, seg=7, rings=4, mirror=True)
    s.go(.0125, 8000); s.tail_top = None; P = s.P; up = s.N[:, 1]; blot = s.noise(5.2) * .7 + s.noise(12., 2) * .3; on = ss(-.25, .1, up) * (1 - s.isin('head', 'jaw') * ss(.9, 1.3, (P[:, 2] - s.P0[2]) / R)); s.C[:] = s.C * 0 + c; s.shade((.36, .10, .04), on * ss(.555, .575, blot)); s.shade(b, on * ss(.575, .60, blot)); s.shade((.96, .72, .22), on * ss(.63, .70, blot) * .8)          # a real fire salamander's warning
    s.shade((.20, .10, .07), ss(-.1, -.6, up) * .8); s.shade((.80, .34, .08), ss(-.3, -.7, up) * ss(.55, .62, s.noise(8., 4)) * .8)
    s.teeth(.6, 1.75, .92, .42, -.28, -.42, .12, 9, 1.3); fl = lambda t: .55 + .9 * np.sin(np.pi * min(t * 1.25, 1))
    n = 34                                                                                    # a sail of flame-coloured skin from nape to tail
    for key, z in s.keys:
        zz = np.linspace(z + s.sp * .5, z - s.sp * .5, 7); hgt = lambda q: R * (.75 + .5 * np.sin((q - s.z0) / (s.z1 - s.z0) * 3.1)) * (.45 + .55 * s.rad(q) / R) * (1 + .22 * np.sin(q * 44)); G = [[(0, s.yc(q) + s.rad(q) * .72 * s.flat + hgt(q) * v, q - hgt(q) * v * .45) for q in zz] for v in np.linspace(0, 1, 5)]; s.sheet(G, key, (.16, .05, .045), (.86, .34, .08))
    s.crest(30, .085, s.z0 * .7, s.z1 * .7, k, light(b, .4), x=.62, w=.3); s.fan((-.35, .15, .95), .75, -.6, .6, k, b, 4, .9, .4)
    for i in range(5):                                                                        # feathered gills that breathe the fire
        a = -.65 + .42 * i; o_ = s.H(-.25 - .05 * i, .05 + .34 * np.sin(a), .86); dv = unit(V3(.85, np.sin(a) * 1.1 + .25, -.75)); l = (1.25 - .16 * abs(i - 2)) * R; q0, q1, q2 = o_, o_ + dv * l * .5 + V3(0, .12 * R, 0), o_ + dv * l + V3(0, .30 * R, -.15 * R); s.tube([tuple(q0) + (.085 * R,), tuple(q1) + (.055 * R,), tuple(q2) + (.004,)], "frill_*", (.95, .42, .10), (.40, .07, .05), SKIN, sides=5, n=8, mirror=True)
        for j in range(9):
            t_ = .18 + .8 * j / 9; q = q0 * (1 - t_) ** 2 + q1 * 2 * t_ * (1 - t_) + q2 * t_ * t_; x_ = unit(np.cross(dv, [0, 0, 1]))
            for sg in (1, -1): s.tube([tuple(q) + (.016 * R,), tuple(q + (x_ * sg * .8 + dv * .55 + V3(0, -.15, 0)) * R * .30 * (1.1 - t_ * .7)) + (.002,)], "frill_*", (.82, .24, .10), (.42, .06, .06), SKIN, sides=3, n=2, mirror=True)
    for i in r.choice(len(P), 26, p=(lambda w: w / w.sum())(ss(.1, .5, s.N[:, 1]) * ~s.isin("jaw", "head"))): q = r.uniform(.012, .030); s.ball(P[i], q, s.dom[i], (1, 1, 1), surf="glow", seg=7, rings=5)
    return s


RECIPES = {f.__name__: f for f in (mossling, bog_lurker, magma_ooze, ooze_droplet, mire_serpent, glacier_wyrm, rotback_centipede, cinderback_centipede, dunecarver, ember_salamander)}
