"""Things without legs to stand on: moss balls, bog heaps and oozes; serpents, wyrms, centipedes, the salamander.

Blobs squash and stretch round one pivot; their lips hang on "mouth", which
MobRig scales open. Serpents lie straight along f in the rest pose, one pivot a
segment (f0..2 ahead of mid, b0.. behind), and MobRig bends them.
"""
from beast import *

L = Loft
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

    def peepers(s, x, y, r, pupil="slit", heavy=1., front=.86, ball=1.):
        """Eyes sunk under a heavy fold of the body."""
        R = s.R; o = s.q(x, y, front); s.use(dark(s.c["skin"], .72), SKIN); s.add("face", Ball(o + s.q(0, 0, .03), (r * 1.7 * R, r * 1.15 * R, r * 1.5 * R)), .03 * R, cut=True); s.use(dark(s.c["skin"], .12), s.surf)
        s.add("face", Chain([s.row(x - r * 2.2, y - r * .1, front + .10, r * .55)[:4], s.row(x - r * .4, y + r * .85, front + .13, r * .80 * heavy)[:4], s.row(x + r * 1.5, y + r * 1.55, front + .03, r * .70)[:4], s.row(x + r * 2.8, y + r * 1.2, front - .18, r * .35)[:4]]), .06 * R); s.eye(o - s.q(0, 0, .02), r * R * ball, (.2, .0, 1), "face", pupil=pupil)

    def go(s, h=.022, tris=5000):
        R = s.R; s.sculpt(h * R, (-.05 * R, -.06 * R, -1.65 * R), (1.65 * R, 2.3 * R, 1.65 * R)); s.tris = tris; s.shade(dark(s.c["skin"], .45), ss(-.1, -.8, s.N[:, 1]) * .6 + ss(.4, .1, s.P[:, 1] / R) * .35); return s

    def bubbles(s, n, r=(.05, .13), col=None, where=None):
        w = where(s.P, s.N) if where else ss(.0, .5, s.N[:, 1]); c = light(s.c["belly"], .15) if col is None else col
        for i in s.rng.choice(len(w), n, p=w / w.sum()): q = s.rng.uniform(*r) * s.R; s.ball(s.P[i] + s.N[i] * q * .25, q, s.dom[i], c, SLIME, seg=10, rings=7)


def mossling(d):
    from beasts_quad import flower
    s = Blob("mossling", d, FUR); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; R = s.R; r = s.rng; s.heap(.98, .92, 7, (.18, .28)); s.feet(4, .17, .72, (.34, .26, .18)); s.maw(.40, .66, 6, .12, .045, .87, (.70, .62, .42)); s.peepers(.33, .98, .115, None, 1.1, .84, .8); s.go(.021, 5000)
    s.tufts(900, lambda P, N, bb: s.isin("body", "face") * (1 - ss(.55, .8, P[:, 2] / R) * (P[:, 1] < 1.18 * R) * (np.abs(P[:, 0]) < .55 * R)) * ss(-.6, .1, N[:, 1]), .115, .017, None, light(c, .35), lift=.8, jitter=.7, flow=lambda p, n: (n[0], -.6, n[2]), kind=SKIN, flat=.35)
    for i in r.choice(len(s.P), 60, p=(lambda w: w / w.sum())(ss(.1, .6, s.N[:, 1]) * s.isin("body"))):
        if r.random() < .22: flower(s, s.P[i] + s.N[i] * .07, s.N[i], .055, "body", k if r.random() < .7 else V3(.95, .85, .55))
        elif r.random() < .4: l = r.uniform(.06, .12); p = s.P[i]; u = unit(s.N[i] + V3(0, .8, 0)); s.tube([tuple(p) + (.010,), tuple(p + u * l) + (.008,)], "body", (.86, .80, .66), None, SKIN, sides=5, n=3); s.ball(p + u * l, (.036, .022, .036), "body", (.72, .32, .24), SKIN, seg=8, rings=5)
    top = s.P[s.P[:, 1].argmax()]; s.pivot("sprout", "body", top - V3(0, .03, 0)); e = top + V3(.02, .34, .02); s.tube([tuple(top - V3(0, .04, 0)) + (.026,), tuple(top + V3(.035, .17, 0)) + (.018,), tuple(e) + (.012,)], "sprout", dark(b, .3), b, SKIN, sides=7, n=8)
    for a, l in ((.3, .30), (2.5, .26), (4.4, .22)):                                                    # broad cupped leaves with a pale rib
        u = V3(np.sin(a), 0, np.cos(a)); x = np.cross(u, [0, 1, 0]); G = [[e + u * l * t + V3(0, .16 * np.sin(t * 2.6) * l / .3, 0) + x * v * .085 * np.sin(np.pi * min(t * .92 + .06, 1)) - V3(0, .03 * (1 - v * v), 0) for v in np.linspace(-1, 1, 5)] for t in np.linspace(0, 1, 7)]
        g = V3(.42, .62, .24); C = np.array([light(g, .28) if j == 2 else g * (1 - .1 * (j % 2)) for i in range(7) for j in range(5)]); s.sheet(G, "sprout", g, cols=C)
    for i in range(6): a = r.uniform(0, 6.28); o = s.q(np.sin(a) * .72, .10, np.cos(a) * .72); s.tube([tuple(o + V3(0, .06, 0)) + (.022,), tuple(o * [1.35, .5, 1.35]) + (.016,), tuple(o * [1.7, .1, 1.7]) + (.003,)], "body", (.34, .25, .17), (.45, .34, .24), BARK, sides=5, n=6)
    return s


def bog_lurker(d):
    s = Blob("bog_lurker", d, SLIME); c, b, k = s.c["skin"], s.c["belly"], s.c["detail"]; R = s.R; r = s.rng; s.heap(1.28, .88, 12, (.18, .36)); s.use(dark(c, .12), SLIME)
    for i in range(11): a = r.uniform(0, 6.28); s.add("body", L([s.row(np.sin(a) * .80, 1.15, np.cos(a) * .80, .09), s.row(np.sin(a) * 1.02, .65, np.cos(a) * 1.02, .11), s.row(np.sin(a) * 1.18, .22, np.cos(a) * 1.18, .15)]), .10 * R, mirror=False)               # mud sliding down
    s.maw(.66, .70, 10, .24, .085, .94, (.72, .68, .46)); s.peepers(.36, 1.20, .12, "bar", 1.1, .80); s.go(.021, 6000)
    w = s.isin("body") * ss(-.1, .5, s.N[:, 1]) * (s.P[:, 1] > .8 * R)
    for i in r.choice(len(s.P), 6, replace=False, p=w / w.sum()):                                        # stalks, each with its own eye
        p, n = s.P[i], unit(s.N[i] + V3(0, 1.2, .2)); l = r.uniform(.22, .48) * R; e = p + n * l + V3(0, .03, .04); q = r.uniform(.055, .095) * R; s.tube([tuple(p - n * .03) + (q * 1.0,), tuple(p + n * l * .5 + r.normal(size=3) * .02) + (q * .55,), tuple(e) + (q * .7,)], "body", dark(c, .15), mix(c, b, .5), SLIME, sides=7, n=7); s.ball(e, q * 1.18, "body", dark(c, .25), SLIME, seg=9, rings=6); s.eye(e + unit(V3(n[0], .15, max(n[2], .2) + .5)) * q * .45, q * .85, (n[0], .1, 1), "body", pupil="round", mirror=False)
    s.bubbles(20, (.05, .14), light(b, .1)); s.shade(b, ss(.2, .9, np.sin(s.P[:, 0] * 11 + 2 * np.sin(s.P[:, 1] * 9)) * np.sin(s.P[:, 2] * 12)) * .5)
    for i in range(16):                                                                             # reeds and a drowned branch on its back
        a = r.uniform(1.5, 4.8); p = s.q(np.sin(a) * r.uniform(.2, .65), 1.35, np.cos(a) * .55); l = r.uniform(.45, .95) * R; dd = V3(np.sin(a) * .3, 1, np.cos(a) * .3); s.tube([tuple(p) + (.011,), tuple(p + dd * l * .6) + (.009,), tuple(p + dd * l + V3(np.sin(a), -.2, np.cos(a)) * l * .3) + (.001,)], "body", (.32, .36, .16), (.58, .58, .28), SKIN, sides=4, n=6, flat=.4)
        if i % 4 == 0: s.tube([tuple(p + dd * l * .85) + (.004,), tuple(p + dd * l * .9) + (.024,), tuple(p + dd * l * 1.1) + (.024,), tuple(p + dd * l * 1.14) + (.004,)], "body", (.32, .20, .11), None, FUR, sides=7, n=7)
    s.tufts(70, lambda P, N, bb: s.isin("body", "mouth") * ss(.1, -.4, N[:, 1]) * (P[:, 1] > .4 * R), .24, .012, dark(k, .3), k, lift=.05, flow=lambda p, n: (0, -1, 0), kind=SKIN, seg=4)
    for o in ((.75, .95, -.55), (-.85, .7, -.2)): p = s.q(*o); s.tube([tuple(p - s.q(o[0], .2, o[2]) * .25) + (.03,), tuple(p + s.q(o[0] * .3, .2, o[2] * .3)) + (.022,), tuple(p + s.q(o[0] * .5, .55, o[2] * .4)) + (.004,)], "body", (.26, .20, .14), None, BARK, sides=6, n=7)
    return s


def ooze(name, d, plates, big):
    s = Blob(name, d, SLIME); c, b = s.c["skin"], s.c["belly"]; R = s.R; r = s.rng; hot = mix(b, (.75, .16, .03), .45); s.c["skin"] = hot * .80; s.heap(1.18, .90, 8, (.18, .32), .35); s.maw(.56, .70, 7, .20, .075, .92, dark(c, .55), (1., .62, .16)); s.peepers(.34, 1.10, .11, None, 1.3, .80); s.go(.021, 5000); s.C = s.C * (.55 + .6 * ss(.2, 1.1, s.P[:, 1] / R))[:, None]; s.shade((1., .72, .22), ss(.45, .1, s.open) * .8)
    w = s.isin("body", "face") * (np.linalg.norm((np.abs(s.P) - s.q(.34, 1.10, .9)) * [1, 1, .6], axis=1) > .24 * R) * ss(-.35, .4, s.N[:, 1]) * (1 - ss(.6, .75, s.P[:, 2] / R) * (s.P[:, 1] < 1.3 * R)); taken = []                               # cooled crust, broken into drifting plates
    for i in r.choice(len(s.P), 1500, replace=False, p=w / w.sum()):
        if len(taken) >= plates: break
        if all(np.linalg.norm(s.P[i] - t) > .19 * R for t in taken): taken.append(s.P[i])
    for p in taken:
        i = np.linalg.norm(s.P - p, axis=1).argmin(); n = s.N[i]; x = unit(np.cross(n, r.normal(size=3))); y = np.cross(n, x); m = r.integers(5, 8); q = r.uniform(.12, .17) * R; ring = [(x * np.cos(6.283 * j / m) + y * np.sin(6.283 * j / m)) * q * r.uniform(.8, 1.15) for j in range(m)]; P, N, I, C = [], [], [], []; cc = dark(c, r.uniform(.25, .55)); curve = lambda v: -n * (v @ v) / (R * 1.9)
        def face(v, col, nn): k = len(P); P.extend(v); N.extend([nn] * len(v)); C.extend([col] * len(v)); I.extend([k, k + j, k + j + 1] if np.cross(v[1] - v[0], v[2] - v[0]) @ nn > 0 else [k, k + j + 1, k + j] for j in range(1, len(v) - 1))
        for j in range(m):
            a, e = ring[j], ring[(j + 1) % m]; f = lambda v, h, z: p + v * z + curve(v * z) + n * h * R; face([f(a, .0, 1.), f(e, .0, 1.), f(e, .045, .92), f(a, .045, .92)], mix(cc, (.75, .20, .04), .45), unit(a + e)); face([f(a, .045, .92), f(e, .045, .92), p + n * .062 * R], np.clip(cc * r.uniform(.9, 1.3), 0, 1), unit(n + (a + e) * .3 / R))
        s.mesh(P, N, I, "body", cc, STONE, cols=C)
    s.bubbles(12 if big else 6, (.05, .12), (1., .55, .14)); top = ss(.55, .9, s.N[:, 1]) * s.isin("body")
    for i in r.choice(len(s.P), 7 if big else 3, p=top / top.sum()): s.ball(s.P[i], r.uniform(.05, .09) * R, "body", (1, 1, 1), surf="glow", seg=8, rings=5)
    if big:
        for i in range(5): a = 1.8 + i * .7; p = s.q(np.sin(a) * .55, 1.42, np.cos(a) * .55); u = unit(V3(np.sin(a) * .5, 1, np.cos(a) * .5)); s.tube([tuple(p - u * .1) + (.10 * R,), tuple(p + u * .12) + (.075 * R,), tuple(p + u * .22) + (.055 * R,)], "body", dark(c, .4), dark(c, .1), STONE, sides=6, n=5, ridge=.1); s.ball(p + u * .215, (.045 * R, .02 * R, .045 * R), "body", (1, 1, 1), surf="glow", seg=8, rings=4)
    return s


def magma_ooze(d): return ooze("magma_ooze", d, 80, True)
def ooze_droplet(d): return ooze("ooze_droplet", d, 46, False)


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
    for u, l, x in ((-.25, 1.45, 1.05), (-.62, .95, .75)): s.tube([tuple(s.H(.7, u, x * .85)) + (.24 * R,), tuple(s.H(1.6, u - .06, x * 1.45)) + (.21 * R,), tuple(s.H(1.4 + l * .75, u - .08, x * 1.1)) + (.12 * R,), tuple(s.H(1.55 + l, u - .05, x * .30)) + (.003,)], "head" if u > -.5 else "jaw", dark(k, .2), (.72, .60, .42), HORN, sides=8, n=18, ridge=.16, mirror=True)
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
    s.headed((-.7, -.02, .88, .66, .64), (.1, .06, 1.22, .66, .56), (.85, .02, 1.15, .52, .42), (1.5, -.08, .84, .36, .28), (1.85, -.14, .50, .22, .18)); s.jawed((-.1, -.46, 1.05, .22, .30), (.9, -.52, 1.0, .16, .24), (1.6, -.46, .62, .12, .16)); s.gape(.0, 2.5, -.34, 1.7, .035); s.headed((.55, .46, .26, .26, .26, .62), (.95, .44, .24, .24, .24, .60)); s.look(.88, .50, .70, .19, .8, "slit", (.7, .4, .6))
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
