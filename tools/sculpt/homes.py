"""Where the creatures of the round land live (scripts/beyond/rim/rim_homes.gd): dens, nests,
roosts and the marks they leave. Same tools and paint as the creatures themselves.

  bash tools/sculpt/bake_homes.sh             all of them
  bash tools/sculpt/bake_homes.sh lynx_den    only this one

x right, y up, z forward (the game's -Z), metres, the ground at y = 0. Written to models/homes/<id>.res.
"""
import sys, time, traceback
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from beast import *
from sculpt import nets, adjacency, nd
from beasts_fly import feather

L = lambda rows: Loft([tuple(q) + (q[-1],) * (6 - len(q)) for q in rows])
BONE, OLD, MOSS, IRON, ROPE = V3(.80, .75, .62), V3(.56, .50, .38), V3(.23, .30, .13), V3(.16, .15, .15), V3(.45, .36, .23)
SNOW, OAK, SAND = V3(.86, .90, .96), V3(.27, .225, .185), V3(.66, .38, .22)
lerp = lambda a, b, t: a * (1 - t) + b * t
rot = lambda a, r=1., y=0.: V3(np.sin(a) * r, y, np.cos(a) * r)


class Home(Beast):
    """A thing with no joints. Unlike an animal it is not the same on both sides."""
    def __init__(s, name, glow=(1, .7, .3)):
        super().__init__(name, {"plan": "home", "shape": {}, "colors": {"skin": (.4, .4, .4), "glow": glow}}); s.pivot("root", "root", (0, 0, 0)); s.fine = (); s.use(None, STONE); s.meta["light"] = "%02x%02x%02x" % tuple(int(255 * v) for v in glow)

    def mass(s, rows, k=.12, **kw): s.add("root", L(rows) if isinstance(rows, list) else rows, k, mirror=False, **kw)

    def dig(s, rows, k=.10): s.add("root", L(rows) if isinstance(rows, list) else rows, k, mirror=False, cut=True)

    def build(s, h, lo, hi):
        ax, F = s.field(h, lo, hi); F = nd.gaussian_filter(F, .7); V, I = nets(F); G = [nd.sobel(F, i) / (8 * 4 * h) for i in range(3)]; nb = adjacency(I, len(V))
        samp = lambda X, v: nd.map_coordinates(X, v.T, order=1, mode='nearest'); grad = lambda v: np.stack([samp(g, v) for g in G], 1)
        for it in range(6): V = V * .5 + .5 * nb(V); g = grad(V); V -= (samp(F, V) / h / (np.einsum('ij,ij->i', g, g) + 1e-6))[:, None] * g
        g = grad(V); N = g / (np.linalg.norm(g, axis=1)[:, None] + 1e-9); P = A(lo) + V * h
        return P, N, I, np.clip(samp(F, V + N * (.10 / h)) / .10, 0, 1) * .6 + np.clip(samp(F, V + N * (.30 / h)) / .30, 0, 1) * .4

    def weights(s, P, soft=.03): return np.zeros((len(P), 1), int), np.ones((len(P), 1))

    def go(s, h, lo, hi, tris): s.sculpt(h, A(lo), A(hi)); s.tris = tris; s.at_mouth = V3(0, 0, 0); return s

    def halo(s, at): s.meta["halo"] = ["root", float(at[0]), float(at[1]), -float(at[2])]

    # -- things that turn up in more than one home
    def bone(s, a, b, w, col=BONE, knob=1.7):
        a, b = A(a), A(b); d = b - a; m = (a + b) / 2 + s.rng.normal(size=3) * np.linalg.norm(d) * .05; c = col * s.rng.uniform(.8, 1.08)
        s.tube([tuple(a) + (w * knob * .8,), tuple(a + d * .08) + (w * knob,), tuple(a + d * .2) + (w,), tuple(m) + (w * .85,), tuple(a + d * .8) + (w,), tuple(b - d * .08) + (w * knob,), tuple(b) + (w * knob * .7,)], "root", c, light(c, .1), HORN, sides=7, n=13)

    def rib(s, a, top, b, w, col=BONE, tip=None, sides=7): s.tube([tuple(a) + (w,), tuple(lerp(A(a), A(top), .6) + (A(a) - A(b)) * .10) + (w * .95,), tuple(top) + (w * .75,), tuple(b) + (w * .12,)], "root", col, tip if tip is not None else light(col, .2), HORN, sides=sides, n=14, flat=1.2)

    def skull(s, at, f, r, col=BONE, horn=None):
        """A beast's skull, long in the jaw, resting on its teeth."""
        at, f = A(at), unit(f); x = unit(np.cross((0, 1, 0), f)); u = np.cross(f, x); M = A([x, u, f]); T = lambda a, b, c: at + (x * a + u * b + f * c) * r
        s.ball(T(0, .55, -.35), A([.62, .52, .72]) * r, "root", col, HORN, seg=14, rings=9, basis=M); s.tube([tuple(T(0, .50, 0)) + (.46 * r,), tuple(T(0, .36, .8)) + (.34 * r,), tuple(T(0, .24, 1.45)) + (.24 * r,), tuple(T(0, .20, 1.62)) + (.10 * r,)], "root", col, light(col, .1), HORN, sides=10, n=10, up=tuple(u))
        for sg in (1, -1):
            s.ball(T(sg * .40, .62, .12), .20 * r, "root", (.05, .04, .035), SKIN, seg=9, rings=6); s.ball(T(sg * .10, .40, 1.42), .075 * r, "root", (.06, .05, .04), SKIN, seg=6, rings=4)
            for i in range(5): s.spike(T(sg * (.27 - .03 * i), .12, .45 + i * .23), -u, .05 * r, .20 * r, "root", light(col, .2), sides=5, n=3)
            if horn: s.tube([tuple(T(sg * .45, .85, -.45)) + (.17 * r,), tuple(T(sg * 1.0, 1.15, -.65)) + (.14 * r,), tuple(T(sg * 1.35, 1.0, -.10)) + (.08 * r,), tuple(T(sg * 1.25, .85, .45)) + (.01 * r,)], "root", horn, dark(horn, .3), HORN, sides=8, n=12, ridge=.06)

    def rope(s, a, b, w=.018, sag=.2, col=ROPE): a, b = A(a), A(b); s.tube([tuple(lerp(a, b, t) - V3(0, 4 * sag * t * (1 - t), 0)) + (w,) for t in np.linspace(0, 1, 7)], "root", dark(col, .15), col, SKIN, sides=5, n=14)

    def plank(s, a, b, w, th=.03, col=OAK, up=(0, 1, 0), snap=.0):
        a, b = A(a), A(b); d = unit(b - a); x = unit(np.cross(A(up), d)); u = np.cross(d, x); s.box((a + b) / 2, (w / 2, th / 2, np.linalg.norm(b - a) / 2), "root", col * s.rng.uniform(.75, 1.15), BARK, basis=A([x, u, d]), chip=.10)
        if snap: [s.spike(b + x * w * k * .8, d + x * s.rng.normal() * .15, w * .13, snap * s.rng.uniform(.5, 1.2), "root", light(col, .15), light(col, .35), kind=BARK, sides=4, n=3) for k in (-.4, -.1, .2, .45)]

    def egg(s, at, r, col, speck=None, tall=1.35, lean=(0, 1, 0)):
        l = unit(lean); x = unit(np.cross(l, (.3, .1, 1))); s.ball(at, (r, r * tall, r), "root", col, HORN, seg=12, rings=9, basis=A([x, l, np.cross(x, l)]))
        if speck is not None:
            for i in range(9): d = unit(s.rng.normal(size=3) + V3(0, .4, 0)); p = A(at) + (x * d[0] + l * d[1] * tall + np.cross(x, l) * d[2]) * r; s.ball(p, r * s.rng.uniform(.07, .15), "root", speck, HORN, seg=5, rings=3)

    def turf(s, n, col, tip, ln, r=.02, where=None): s.tufts(n, where or (lambda P, N, b: (N[:, 1] > .5) * (P[:, 1] < .5) * 1.), ln, r, col, tip, lift=1.4, jitter=.6, flow=lambda p, n: (.4, .2, .1), flat=.4)


# ---------------------------------------------------------------- the Pale Reach
def tusk_ring():
    """The herd puts its dead away here: tusks stood on end, and in the middle the skull each one stops to touch."""
    s = Home("tusk_ring"); r = s.rng; ivory = V3(.80, .72, .54)
    s.use(SNOW, SKIN); s.mass([(0, -.30, -3.4, .9, .35), (0, -.12, -1.5, 3.1, .42), (0, -.12, 1.5, 3.1, .42), (0, -.30, 3.4, .9, .35)], .5); tops = []
    for i in range(9):
        a = i / 9 * 6.283 + r.normal() * .06
        if i == 4: continue                                                                      # the way in
        R, hgt = 2.55 + r.normal() * .1, (3.9, 3.2, 3.6, 2.7)[i % 4]; s.mass(Ball(rot(a, R, .10), (.55, .34, .55)), .3); o = rot(a, R, -.1); side = rot(a + 1.57); w = .185 + .02 * (hgt - 3)
        P = [o, o + rot(a, .62, hgt * .28), o + rot(a, .50, hgt * .62) + side * .12, o + rot(a, -.28, hgt * .92) + side * .22, o + rot(a, -1.05, hgt) + side * .30]; c = mix(ivory, OLD, r.random() * .5)
        s.tube([tuple(p) + (q,) for p, q in zip(P, (w, w, w * .82, w * .55, .015))], "root", dark(c, .25), light(c, .3), HORN, sides=12, n=22, ridge=.012); tops.append(P[3])
        for y in (.33, .37, .41): s.tube([tuple(o + rot(a, .60 * min(y * 3, 1), hgt * y) + (rot(a) * np.cos(q) + side * np.sin(q)) * w * 1.05) + (.018,) for q in np.linspace(0, 6.283, 11)], "root", ROPE, None, SKIN, sides=5, n=20)
        for k in range(5): q = r.uniform(-1, 1); s.tube([tuple(o + rot(a, .62, hgt * .36) + side * q * w) + (.022,), tuple(o + rot(a, .78, hgt * .30) + side * (q * w + .05)) + (.03,), tuple(o + rot(a, .74, hgt * .16) + side * (q * w + .10)) + (.002,)], "root", (.30, .17, .10), (.62, .58, .54), FUR, sides=4, n=7, surf="hair")      # wool, tied on
    for a, b in ((0, 1), (2, 3), (5, 6)): s.rope(tops[a], tops[b], .022, .35); m = (tops[a] + tops[b]) / 2 - V3(0, .35, 0); [s.bone(m + V3(k * .16, -.02, 0), m + V3(k * .17, -.36 - .1 * (k == 0), r.normal() * .04), .018) for k in (-1, 0, 1)]
    s.mass(Ball((0, .12, .1), (.95, .42, .95)), .3); s.skull((0, .42, -.10), (0, -.12, 1), .78, mix(BONE, SNOW, .3)); [s.tube([tuple(V3(sg * .34, .62, .72)) + (.13,), tuple(V3(sg * .66, .34, 1.5)) + (.12,), tuple(V3(sg * .72, .60, 2.2)) + (.07,), tuple(V3(sg * .40, 1.02, 2.4)) + (.01,)], "root", ivory, light(ivory, .3), HORN, sides=10, n=16) for sg in (1, -1)]
    s.go(.075, (-3.7, -.35, -3.9), (3.7, 1.1, 3.9), 5200); s.shade((.62, .70, .84), ss(.45, .75, s.noise(1.3)) * .55); s.shade((.40, .36, .33), ss(1.5, .9, np.hypot(s.P[:, 0], s.P[:, 2])) * ss(.5, .7, s.noise(3.)) * .6); return s            # trodden round the skull


def lynx_den():
    """A snow lip over a black mouth. What it did not finish is under the roof; the boots are a warning or a boast."""
    s = Home("lynx_den"); r = s.rng; s.use((.36, .38, .42), STONE)
    for c, q in (((-1.5, .55, -.3), (1.0, 1.0, 1.2)), ((1.45, .45, -.2), (.95, .85, 1.1)), ((0, .7, -1.6), (1.7, 1.2, 1.0)), ((1.9, .2, .9), (.5, .45, .5)), ((-2.1, .2, .8), (.45, .4, .55))): s.mass(Crag(c, q, r, 11, 2.4), .10)
    s.use(SNOW, SKIN); s.mass([(-.3, -.55, -5.2, 1.7, .40), (-.25, .05, -4.2, 2.5, .60), (-.2, .85, -3.0, 2.6, .80), (-.1, 1.62, -1.6, 2.45, .70), (.05, 1.98, -.1, 2.35, .46), (.25, 1.92, .85, 2.05, .30), (.42, 1.60, 1.50, 1.45, .13)], .28); s.mass([(-2.0, -.4, -3.8, .9, .5), (-2.35, .15, -1.9, .95, .75), (-2.3, .05, -.2, .75, .55), (-2.4, -.3, 1.2, .5, .4)], .4); s.mass([(1.8, -.4, -3.9, .9, .5), (2.15, .1, -2.0, .9, .7), (2.2, .0, -.4, .7, .5), (2.4, -.3, 1.0, .5, .4)], .4); s.mass([(0, -.25, -2.6, 2.6, .35), (0, -.18, 0, 3.1, .36), (0, -.28, 2.3, 2.0, .34)], .4)
    s.dig([(.05, .58, -1.5, .55, .35), (.05, .62, -.4, .92, .62), (.05, .55, .8, 1.02, .75), (.05, .55, 1.6, 1.1, .7)], .12); s.go(.066, (-3.5, -.4, -5.6), (3.5, 2.8, 3.0), 7000); N, P = s.N, s.P
    ins = ss(.35, -.4, P[:, 2]) * (np.abs(P[:, 0]) < .95) * (P[:, 1] < 1.35) * (P[:, 1] > .05) * ss(-1.7, -1.4, P[:, 2]); s.shade((.025, .03, .045), ins); s.shade((.60, .69, .85), ss(.0, -.5, N[:, 1]) * (P[:, 1] > 1.) * .8); s.shade(SNOW, ss(.35, .75, N[:, 1]) * (1 - ins))
    for i in range(23): x = lerp(-1.75, 2.05, i / 22) + r.normal() * .03; ln = r.uniform(.12, .62) * (1.2 - .5 * abs(i / 11 - 1)); z = 1.38 - .24 * (x - .3) ** 2 * .5; s.spike((x, 1.58 + .02 * r.normal(), z), (0, -1, .02), .035 + ln * .05, ln, "root", (.62, .78, .92), (.93, .98, 1.), sides=6, n=5, kind=SLIME)      # icicles: teeth of the lip
    for i in range(15): a = r.uniform(0, 6.28); p = V3(-.55 + r.normal() * .30, .16 + .02 * i, .75 + r.normal() * .25); s.bone(p, p + rot(a, r.uniform(.22, .55), r.uniform(-.02, .12)), r.uniform(.016, .034))
    s.skull((-.62, .36, .82), (.5, -.1, 1), .24, horn=(.30, .25, .20)); s.skull((-.15, .16, 1.15), (-.3, 0, 1), .15); [s.rib((.35 + .13 * k, .10, .62), (.42 + .13 * k, .62 - .05 * k, .78), (.40 + .13 * k, .34, 1.12), .024) for k in range(5)]
    for sg, z in ((0, 1.42), (1, 1.62)):                                                          # a pair of boots, side by side
        b = V3(.98 + .26 * sg, .12, z); s.tube([tuple(b + V3(0, .40, -.08)) + (.088,), tuple(b + V3(.01, .20, -.08)) + (.075,), tuple(b + V3(0, .07, -.05)) + (.070,), tuple(b + V3(0, .05, .10)) + (.060,), tuple(b + V3(0, .045, .21)) + (.020,)], "root", (.30, .185, .11), (.36, .23, .14), SKIN, sides=9, n=14); s.ball(b + V3(0, .40, -.08), (.076, .012, .076), "root", (.04, .03, .03), SKIN); s.wrap(b + V3(0, .30, -.08), b + V3(0, .36, -.08), .088, .088, "root", ROPE, 2, .02)
    [s.ball((-1.4 + 2.6 * i / 9 + r.normal() * .05, .17, 1.9 + .28 * (i % 2) + .3 * np.sin(i * .5)), (.075, .02, .085), "root", (.50, .58, .72), STONE, seg=7, rings=4) for i in range(10)]; return s                       # broad tracks


def owl_roost():
    """A dead larch with its bark gone, hung with down. Under it lies what the owls could not keep down. Something in the hole is awake."""
    s = Home("owl_roost", glow=(1., .80, .35)); r = s.rng; wood = V3(.34, .335, .34); s.use(wood, BARK)
    T = [(0, -.3, 0, .55, .55), (.02, .3, .02, .46, .46), (.09, 1.4, 0, .37, .37), (-.10, 2.7, .05, .33, .33), (.16, 3.9, -.05, .24, .24), (.02, 5.0, .12, .15, .15), (.22, 5.75, .02, .08, .08)]
    s.mass(Chain([(x, y, z, w) for x, y, z, w, _ in T]), .06); [s.mass(Chain([tuple(rot(a, .25, .32)) + (.17,), tuple(rot(a + .1, .75, .10)) + (.12,), tuple(rot(a + .25, 1.35, -.12)) + (.05,)]), .12) for a in np.linspace(0, 5.4, 6) + r.normal(size=6) * .15]
    arms = []
    for a, y, ln, up in ((.9, 2.5, 2.3, 1.0), (2.9, 2.9, 2.5, .8), (4.6, 3.3, 2.1, 1.0), (1.8, 3.8, 1.9, 1.1), (3.7, 4.4, 1.5, 1.3), (5.7, 4.2, 1.7, 1.1), (.2, 5.0, 1.0, 1.6)):
        o = V3(.02, y, 0); m = o + rot(a, ln * .5, ln * up * .25); e = o + rot(a + .25, ln * .85, ln * up * .35); t = e + rot(a + .5, ln * .25, ln * .35); s.mass(Chain([tuple(o) + (.15,), tuple(m) + (.095,), tuple(e) + (.06,), tuple(t) + (.018,)]), .08); q = lerp(m, e, .4); s.mass(Chain([tuple(q) + (.055,), tuple(q + rot(a - .7, ln * .28, ln * .12)) + (.035,), tuple(q + rot(a - .5, ln * .50, ln * .42)) + (.014,)]), .04); arms.append((m, e, t))
    s.dig(Ball((.03, 2.05, .42), (.19, .25, .26)), .05); s.use((.20, .165, .10), SKIN); s.mass([(0, -.30, -1.6, 1.0, .3), (0, -.20, 0, 1.7, .30), (0, -.30, 1.6, 1.0, .3)], .25); s.go(.052, (-3.0, -.35, -3.0), (3.0, 7.2, 3.0), 8500); P, N = s.P, s.N
    tr = (P[:, 1] > .22) * 1.; s.shade((.27, .27, .30), tr * ss(.5, .75, s.noise(3.2, 2, (4, .5, 4))) * .8); s.shade((.93, .94, .95), tr * ss(.55, .75, s.noise(1.6, 5, (5, .35, 5))) * ss(1.5, 3., P[:, 1]) * .85); s.shade(MOSS, (1 - tr) * ss(.45, .65, s.noise(2.5, 8)) * .8); s.shade((.60, .62, .58), tr * ss(.45, .8, N[:, 1]) * .8); s.shade((.02, .02, .03), ss(.36, .27, np.linalg.norm((P - V3(.03, 2.05, .34)) / [1, 1.2, 1], axis=1)))
    for x in (-.055, .075): s.ball((.02 + x * 1.2, 2.03, .23), .044, "root", (1, 1, 1), surf="glow", seg=10, rings=7); s.ball((.02 + x * 1.2, 2.03, .272), .018, "root", (.01, .01, .01), HORN, seg=6, rings=4)                                             # it is awake
    s.halo((.03, 2.03, .4))
    for m, e, t in arms:
        for k in range(8): p = lerp(m, e, r.random()) if k % 3 else lerp(e, t, r.random() * .7); l = r.uniform(.15, .95); q = p - V3(0, l, 0); s.tube([tuple(p) + (.004,), tuple(q) + (.003,)], "root", (.75, .75, .75), None, SKIN, sides=3, n=3, surf="hair"); feather(s, q + V3(0, .02, 0), (r.normal() * .3, -1, r.normal() * .3), rot(r.uniform(0, 6.28)), r.uniform(.34, .62), r.uniform(.055, .09), "root", (.93, .95, .97), (.60, .65, .72), mirror=False)
    for i in range(26): a = r.uniform(0, 6.28); d = r.uniform(.55, 1.5); p = rot(a, d, .13 - .05 * d); s.ball(p, (.045, .035, .085) * A(r.uniform(.8, 1.4)), "root", mix((.34, .32, .31), (.20, .18, .17), r.random()), FUR, seg=7, rings=5, basis=turn(r.uniform(0, 6))); i % 3 == 0 and s.bone(p + V3(-.05, .03, 0), p + rot(a, .10, .05), .007)
    s.nest = None; return s


# ---------------------------------------------------------------- the Black Headlands
def skua_ledge():
    """Black steps white with droppings, and on every step a nest made of other people's things."""
    s = Home("skua_ledge"); r = s.rng; s.use((.085, .09, .11), STONE); tops = []
    for i, (x, z, w, d, h) in enumerate(((0, -.9, 1.15, .85, 2.7), (-1.25, .0, .8, .75, 1.75), (1.2, .1, .85, .8, 2.05), (.0, .75, .85, .7, 1.15), (-1.0, 1.4, .6, .55, .55), (1.45, 1.35, .55, .5, .75))):
        for k in range(5): a = k * 1.2566 + i; o = V3(x + np.sin(a) * w * .52, h / 2 - .3, z + np.cos(a) * d * .52); s.mass(Slab(o, (w * .34, h / 2 + .3 - r.uniform(0, .16), d * .36), turn(a + r.normal() * .2), .03), .035)               # basalt, column by column
        s.mass(Slab((x, h / 2 - .35, z), (w * .5, h / 2 + .3, d * .5), turn(i), .03), .03); tops.append(V3(x, h - .06, z))
    s.go(.05, (-2.5, -.4, -2.2), (2.6, 3.1, 2.3), 6500); P, N = s.P, s.N; s.shade((.17, .18, .21), ss(.4, .8, s.noise(2.5, 3)) * .5)
    for t in tops: q = P - t; down = ss(.02, -.1, q[:, 1]) * ss(-1.0, -.2, q[:, 1]) * ss(.95, .6, np.hypot(q[:, 0], q[:, 2])) * ss(.55, .62, s.noise(5.5, 7, (3.4, .22, 3.4))); s.shade((.56, .56, .50), np.maximum(down, ss(.5, .2, np.hypot(q[:, 0], q[:, 2])) * (np.abs(q[:, 1]) < .3) * (N[:, 1] > .5) * .7))
    weed = [V3(.24, .25, .12), V3(.36, .28, .15), V3(.42, .37, .24), V3(.17, .18, .10)]
    for n, t in enumerate(tops[:5]):
        R = .40 if n < 3 else .32; t = t + V3(0, .10, 0)
        for k in range(46): a = r.uniform(0, 6.28); d = R * r.uniform(.72, 1.12); y = r.uniform(-.06, .13); s.tube([tuple(t + rot(a, d, y)) + (.016,), tuple(t + rot(a + .45, d * 1.05, y + r.normal() * .05)) + (.018,), tuple(t + rot(a + .9 + r.random() * .3, d * r.uniform(.95, 1.45), y + r.normal() * .10)) + (.004,)], "root", weed[k % 4], light(weed[k % 4], .2), BARK, sides=4, n=5)
        for k in range(3 - n % 2): s.egg(t + rot(k * 2.2 + n, .125, .045), .078, (.52, .56, .42), (.16, .12, .08), 1.3, r.normal(size=3) * .6 + V3(0, .7, 0))
    g = V3(.78, .58, .22); t = tops[2] + V3(.28, .28, .26); s.tube([tuple(t + (rot(a, .13)) @ turn(0, .5)) + (.020,) for a in np.linspace(0, 6.283, 14)], "root", g, None, METAL, sides=6, n=24); [s.spike(t + rot(a, .13) @ turn(0, .5), V3(0, 1, .5), .028, .11, "root", g, light(g, .4), kind=METAL) for a in np.linspace(0, 5.23, 6)]                                    # somebody's crown
    t = tops[1] + V3(-.30, .20, .25); [s.tube([tuple(t + V3(.04 * k, 0, 0)) + (.012,), tuple(t + V3(.06 * k, .16, .10)) + (.010,), tuple(t + V3(.08 * k, .30, .16)) + (.034,), tuple(t + V3(.085 * k, .38, .18)) + (.004,)], "root", (.60, .62, .65), (.80, .82, .85), METAL, sides=7, n=10, flat=.4) for k in (-1, 1, 2)]                                     # spoons
    t = tops[3] + V3(.30, .16, .20); s.rope(t, t + V3(.35, -.75, .25), .02, -.1); s.ball(t + V3(.35, -.85, .27), (.10, .12, .10), "root", (.35, .55, .50), SLIME, seg=12, rings=9)                                  # a glass float, still in its net
    for k in range(16): a = r.uniform(0, 6.28); feather(s, V3(r.uniform(-1.8, 1.8), .06, r.uniform(1.2, 2.2)), rot(a), (0, 1, 0), .26, .035, "root", (.36, .28, .20), (.88, .86, .80), mirror=False)
    return s


def false_beacon():
    """The wreckers' lamp. The mast still leans the way they hauled it, and it is lit every night. By whom?"""
    s = Home("false_beacon", glow=(1., .58, .22)); r = s.rng; s.use((.17, .18, .20), STONE)
    for i in range(9): a = i * .7 + r.normal() * .1; s.mass(Rock(rot(a, .62, .12), (.34, .30, .34), r), .05)
    s.mass([(0, -.2, -.9, .5, .3), (0, -.05, 0, .9, .32), (0, -.2, .9, .5, .3)], .15); top = V3(.95, 6.1, .35); ft = V3(-.25, -.1, 0); s.use(OAK, BARK); s.mass(Chain([tuple(ft) + (.17,), tuple(lerp(ft, top, .5) + V3(.06, 0, 0)) + (.135,), tuple(top) + (.10,)]), .05); s.go(.042, (-1.4, -.4, -1.4), (1.7, 6.4, 1.4), 4200)
    s.shade((.10, .09, .08), ss(.5, .7, s.noise(3., 1, (3, .4, 3))) * .7); s.shade(MOSS, ss(.55, .75, s.noise(2.)) * (s.P[:, 1] < .9) * .7); B = top + V3(.34, -.55, .12); s.tube([tuple(top - V3(.55, .15, .2)) + (.05,), tuple(top + V3(0, .02, 0)) + (.055,), tuple(B + V3(.02, .60, 0)) + (.045,)], "root", IRON, None, METAL, sides=6, n=8)                                 # arm, basket, fire
    s.rope(B + V3(0, .58, 0), B + V3(0, .42, 0), .02, 0, IRON); bk = lambda a, t: B + rot(a, .30 * np.sin(.55 + t * 1.35), -.42 + .74 * t)
    for i in range(9): a = i / 9 * 6.283; s.tube([tuple(bk(a, t)) + (.017,) for t in np.linspace(0, 1, 6)] + [tuple(B + V3(0, .46, 0)) + (.012,)] * (i % 3 == 0), "root", IRON, (.30, .17, .10), METAL, sides=5, n=11)
    for t in (.12, .52, .98): s.tube([tuple(bk(a, t)) + (.020,) for a in np.linspace(0, 6.283, 17)], "root", IRON, None, METAL, sides=5, n=26)
    for i in range(9): a = r.uniform(0, 6.28); p = B + rot(a, .11, -.30 + .02 * i); s.tube([tuple(p) + (.045,), tuple(p + rot(a + 2, .20, .16)) + (.035,)], "root", (.09, .06, .05), (.30, .12, .05), BARK, sides=6, n=3)
    for i in range(7): a = i * 2.4; o = B + rot(a, .09, -.22); h_ = r.uniform(.30, .62); s.tube([tuple(o) + (.07,), tuple(o + rot(a, .05, h_ * .4)) + (.085,), tuple(o + rot(a + 1, .04, h_ * .75)) + (.04,), tuple(o + rot(a + 2, .05, h_)) + (.002,)], "root", (1, 1, 1), None, surf="glow", sides=6, n=9)
    s.halo(B + V3(0, .1, 0)); [s.rope(top - V3(0, .2, 0), e, .024, -.12) for e in (V3(-2.3, .02, 1.2), V3(-2.0, .02, -1.6))]; [s.spike(V3(*e) + V3(0, .35, 0), (.25, -1, 0), .05, .55, "root", OAK, dark(OAK, .3), kind=BARK) for e in ((-2.35, .1, 1.2), (-2.05, .1, -1.6))]
    for k in range(11): t = .13 + k * .062; p = lerp(ft, top, t) + V3(.03, 0, 0); s.tube([tuple(p + V3(-.02, 0, -.26)) + (.022,), tuple(p + V3(-.02, 0, .26)) + (.022,)], "root", light(OAK, .1), None, BARK, sides=5, n=3)                                   # rungs
    b = lerp(ft, top, .42) + V3(.02, 0, .2); s.tube([tuple(b + V3(0, .0, 0)) + (.03,), tuple(b + V3(0, -.05, .02)) + (.10,), tuple(b + V3(0, -.24, .02)) + (.125,), tuple(b + V3(0, -.33, .02)) + (.175,), tuple(b + V3(0, -.34, .02)) + (.15,)], "root", (.42, .32, .15), (.28, .42, .34), METAL, sides=14, n=14)                               # and a ship's bell, to be polite
    for i in range(7): a = r.uniform(-1.2, 1.6); p = rot(a + 1.6, r.uniform(1.2, 2.2), .05); s.plank(p, p + rot(r.uniform(0, 6.28), r.uniform(.7, 1.5), r.uniform(.0, .35)), .20, .045, mix(OAK, (.36, .38, .36), r.random()), snap=.14)
    c = V3(1.45, .30, -.75); d = unit(V3(1, .12, .5)); x = unit(np.cross(d, (0, 1, 0))); u = np.cross(x, d)
    for k in range(12): a = k / 12 * 6.283; q = lambda t: tuple(c + d * t * .42 + (x * np.cos(a) + u * np.sin(a)) * (.27 - .07 * t * t)); k != 3 and s.tube([q(t) + (.075,) for t in (-1, -.5, 0, .5, 1)], "root", OAK * r.uniform(.8, 1.2), None, BARK, sides=5, n=7, flat=.35, up=tuple(x * np.cos(a) + u * np.sin(a)))
    for t in (-.75, -.3, .3, .75): s.tube([tuple(c + d * t * .42 + (x * np.cos(a) + u * np.sin(a)) * (.305 - .07 * t * t)) + (.017,) for a in np.linspace(0, 6.283, 17)], "root", IRON, None, METAL, sides=4, n=26)                    # a cask, stove in
    return s


def tide_heap():
    """Broken shells knee deep, the ribs of a hull, and one bow standing empty, about the size of a crab's back."""
    s = Home("tide_heap"); r = s.rng; s.use((.17, .145, .115), SKIN); s.mass([(-.4, -.35, -2.6, 1.4, .45), (-.2, .0, -1.2, 2.3, .55), (.1, .02, .4, 2.5, .52), (.2, -.3, 2.4, 1.5, .4)], .3); s.mass(Ball((-1.2, .25, -.6), (1.1, .55, 1.0)), .4); s.go(.07, (-3.1, -.5, -3.3), (3.1, 1.4, 3.1), 3200); s.shade((.27, .23, .18), ss(.45, .7, s.noise(5.)) * .7)
    I = np.where((s.N[:, 1] > .45) & (np.hypot(s.P[:, 0], s.P[:, 2]) < 2.7) & (s.P[:, 1] > -.05))[0]; cols = [V3(.50, .20, .13), V3(.33, .15, .13), V3(.62, .45, .36), V3(.28, .33, .36)]
    for i in r.choice(I, 85):                                                                       # curved pieces of shell and claw
        p, n = s.P[i], s.N[i]; q = r.uniform(.12, .34); d = unit(rot(r.uniform(0, 6.28)) + n * r.uniform(-.1, .7)); x = unit(np.cross(d, n)); u = np.cross(x, d); c = cols[r.integers(4)]
        s.shell([[p + (d * a * q + x * b * q * (1 - .3 * a * a) * r.uniform(.85, 1.1) + u * q * .55 * (1 - .8 * (a * a + b * b))) for b in np.linspace(-.8, .8, 5)] for a in np.linspace(-.9, .9, 5)], "root", c, CHITIN, edge=light(c, .45), thick=.02, inner=1.5)
    for k in range(5): p = s.P[r.choice(I)]; a = r.uniform(0, 6.28); w = r.uniform(.07, .11); [s.tube([tuple(p + V3(0, .06, 0)) + (w,), tuple(p + rot(a, .28, .22)) + (w * 1.35,), tuple(p + rot(a + sg * .55, .62, .20)) + (w * .7,), tuple(p + rot(a + sg * .15, .85, .10)) + (.006,)], "root", cols[0], (.86, .80, .70), CHITIN, sides=8, n=12) for sg in (.8, -.8)]
    C = V3(.75, 0, .15); keel = [C + V3(.0, .05, -2.6), C + V3(0, .02, -.6), C + V3(0, .12, .9), C + V3(0, .85, 1.75), C + V3(0, 2.1, 2.15), C + V3(0, 2.75, 2.2)]; s.tube([tuple(p) + (w,) for p, w in zip(keel, (.11, .13, .14, .13, .11, .08))], "root", dark(OAK, .2), OAK, BARK, sides=6, n=22)
    for k in range(7):
        z = lerp(-2.3, 1.45, k / 6); w = 1.15 - .75 * ss(.2, 1.6, z); h_ = 1.35 + .45 * ss(0, 1.5, z)
        for sg in (1, -1): cut_ = (.55, 1., .8, 1., 1., 1., 1.)[k] if sg > 0 else (1., .45, 1., .7, 1., 1., 1.)[k]; Q = [C + V3(sg * w * (np.sin(t * 1.35 * 1.15) / .999), .06 + h_ * t ** 1.6, z + .18 * t) for t in np.linspace(0, cut_, 6)]; s.tube([tuple(p) + (.065 - .02 * i / 5,) for i, p in enumerate(Q)], "root", OAK * r.uniform(.8, 1.15), light(OAK, .12), BARK, sides=6, n=12)
    for sg in (1, -1):                                                                               # planks left only at the bow
        for j in range(6): t = .28 + j * .135; Q = [C + V3(sg * (1.15 - .75 * ss(.2, 1.6, z)) * np.sin(t * 1.55), .06 + (1.35 + .45 * ss(0, 1.5, z)) * t ** 1.6 + .55 * ss(1.1, 2.1, z) * t, z + .18 * t) for z in np.linspace(.55 + .35 * r.random(), 1.95, 6)]; Q[-1] = Q[-1] * [1, 1, 1]; Q[-1][0] = C[0] + sg * .06; s.tube([tuple(p) + (.115,) for p in Q], "root", mix(OAK, (.30, .37, .36), r.random() * .8), None, BARK, sides=6, n=10, flat=.30, up=(sg, .25, .2))
    s.rope(keel[4], C + V3(-1.0, .15, -.6), .03, .1); a0 = V3(-1.65, .55, 1.0); s.tube([tuple(a0 + V3(-.3, .75, -.55)) + (.05,), tuple(a0 + V3(.0, .1, .0)) + (.065,), tuple(a0 + V3(.16, -.24, .28)) + (.07,)], "root", IRON, (.34, .20, .12), METAL, sides=7, n=10); s.tube([tuple(a0 + V3(.16, -.24, .28) + V3(np.sin(t) * .62, .20 * abs(t) ** 2, .12 * abs(t))) + (.055 * (1.1 - abs(t) * .5),) for t in np.linspace(-1.25, 1.25, 9)], "root", IRON, (.34, .20, .12), METAL, sides=7, n=18)               # an anchor
    for k in range(9): p = s.P[r.choice(I)]; s.rag(p + V3(0, .08, 0), rot(r.uniform(0, 6)), V3(r.normal() * .5, -.2, 1), .16, r.uniform(.5, 1.1), "root", (.16, .20, .09), (.32, .34, .14), curl=.04)
    return s


# ---------------------------------------------------------------- the Red Dunes
def scarab_mound():
    """Towers of spat sand, holes breathing out heat, and the day's work rolled up to the door and left there, shining."""
    s = Home("scarab_mound", glow=(1., .62, .20)); r = s.rng; s.use(SAND, SKIN); s.mass([(0, -.3, -2.2, 1.2, .4), (0, -.02, -.6, 2.4, .5), (0, -.05, .8, 2.3, .42), (0, -.3, 2.4, 1.2, .35)], .3); mouths = []
    for x, z, h, w in ((-.35, -.7, 3.5, .62), (.95, -.35, 2.35, .50), (-1.35, -.1, 1.7, .46), (.35, .45, 1.15, .40), (1.75, .6, .85, .30)):
        lean = V3(r.normal() * .12, 1, r.normal() * .10); q = [V3(x, 0, z) + lean * h * t for t in (0, .3, .6, .85, 1.)]; s.mass(Chain([tuple(p) + (w * k,) for p, k in zip(q, (1.25, .95, .72, .42, .20))]), .20)
        for k in range(6): a = k * 1.05 + x; s.mass(Chain([tuple(q[0] + rot(a, w * 1.45, -.1)) + (w * .42,), tuple(q[1] + rot(a + .2, w * .72)) + (w * .30,), tuple(q[2] + rot(a + .5, w * .52)) + (w * .22,), tuple(q[3] + rot(a + .8, w * .16)) + (w * .14,)]), .08)       # buttresses, twisting
        for t, a in ((.22, .1), (.52, 1.9), (.60, -1.3)): m = V3(x, 0, z) + lean * h * t + rot(a, w * (1.12 - .55 * t)); mouths.append((m, w * (.34 - .14 * t))); s.dig(Ball(m, A([1, 1.2, 1]) * w * (.44 - .12 * t)), .05)
    s.go(.055, (-2.8, -.4, -2.7), (2.8, 3.95, 2.9), 7500); P, N = s.P, s.N; s.shade((.42, .20, .12), ss(.45, .7, s.noise(3., 1, (1, 3.5, 1))) * .65); s.shade((.80, .55, .36), ss(.3, .8, N[:, 1]) * .5)
    for m, w in mouths: s.shade((.05, .025, .02), ss(1.62, 1.30, np.linalg.norm(P - m, axis=1) / w)); s.shade((.88, .66, .44), ss(.22, .05, np.abs(np.linalg.norm(P - m, axis=1) / w - 1.85)) * .5)
    z0 = V3(.1, .30, 1.35)
    for i, (x, z, q) in enumerate(((-.55, 1.35, .26), (.02, 1.62, .33), (.62, 1.48, .22), (1.05, 1.75, .15), (-1.0, 1.75, .17), (-.18, 2.15, .13))): y = q * .82 + .30 * max(0, 1 - (z / 2.6) ** 2); s.ball((x, y, z), q, "root", (1, 1, 1), surf="glow", seg=20, rings=14); [s.tube([tuple(V3(x, y, z) + (rot(a, 1., 0) @ turn(0, k * 1.1 + i, .4)) * q * 1.01) + (q * .05,) for a in np.linspace(0, 6.283, 13)], "root", (.42, .20, .10), None, STONE, sides=4, n=22) for k in range(3)]                             # sun, rolled up in glass, with sand still on it
    s.halo((0, .5, 1.6)); [s.ball((.02 + .10 * np.sin(k * .5) + .62 * sg * .3, .235 - .055 * k * .55, 1.95 + k * .12), (.035, .012, .05), "root", dark(SAND, .35), STONE, seg=6, rings=3) for k in range(8) for sg in (1, -1)]
    for a in (.7, 2.2, 3.9): p = rot(a, 2.0, .1); s.shell([[p + V3(x_ * .16 * (1 - .5 * abs(z_)), .12 * (1 - x_ * x_) * (1 - z_ * z_), z_ * .26) @ turn(a, .3, .4) * 1. for x_ in np.linspace(-1, 1, 6)] for z_ in np.linspace(-.95, .95, 6)], "root", (.13, .34, .28), CHITIN, edge=(.70, .50, .18), thick=.012)
    return s


def cobra_nest():
    """Flat stones that hold the noon all night. Four skins have been hung out to dry, each a size larger than the last."""
    s = Home("cobra_nest"); r = s.rng; red = V3(.52, .25, .15); s.use(red, STONE)
    for i in range(8): a = i / 8 * 6.283 + .2; i != 0 and s.mass(Crag(rot(a, 1.75 + r.normal() * .1, .28 + .22 * (i % 3)), (.62, .45 + .30 * (i % 3), .50), r, 10, 3.), .05)
    s.mass(Crag((.1, .55, -1.55), (1.15, 1.25, .60), r, 12, 2.2), .06); s.use(SAND, SKIN); s.mass([(0, -.3, -2.3, 1.3, .35), (0, -.12, 0, 2.6, .36), (0, -.3, 2.3, 1.3, .35)], .2); s.dig(Ball((0, .42, .05), (.95, .34, .95)), .15); s.go(.055, (-2.9, -.4, -2.7), (2.9, 2.2, 2.6), 5500); s.shade((.80, .52, .34), ss(.5, .9, s.N[:, 1]) * .45); s.shade(dark(red, .5), ss(.55, .8, s.noise(4., 2)) * .5)
    hide = V3(.83, .72, .55)
    for k, (x, y, w, ln) in enumerate(((-.62, 1.52, .20, 3.2), (.05, 1.72, .26, 4.0), (.66, 1.42, .16, 2.4))):               # sloughed skins, over the great stone and down
        Q = [V3(x - .1, .25, -2.15), V3(x - .02, y * .8, -1.95), V3(x, y + .06, -1.55), V3(x + .05, y * .72, -1.02), V3(x + .10, .34, -.62), V3(x * 1.3 + .2, .20, -.10 + .2 * k)]; s.tube([tuple(p) + (w * q,) for p, q in zip(Q, (.15, .8, 1., 1.0, .85, .45))], "root", hide * r.uniform(.85, 1.05), light(hide, .3), SCALE, sides=10, n=30, flat=.30, up=(1, 0, 0), ridge=.05)
    Q = [V3(np.cos(t) * (1.15 - .06 * t) - .1, .32 + .035 * t, np.sin(t) * (.95 - .05 * t) + .45) for t in np.linspace(0, 6.9, 14)]; s.tube([tuple(p) + (w,) for p, w in zip(Q, np.linspace(.03, .17, 14))], "root", dark(hide, .1), light(hide, .2), SCALE, sides=10, n=54, flat=.55, ridge=.05); e = Q[-1]; up_ = lambda v: e + V3(0, 1.05 * v, -.05 + .10 * np.sin(v * 3.1) - .16 * v); w_ = lambda v: .09 + .34 * np.sin(np.pi * min(1., .06 + v * .98) ** 1.5) ** .8; nu, nv = 25, 27                                        # raised, hood open, looking at whoever comes in
    G = A([[up_(v) + V3(u * w_(v), 0, -.02 + .13 * u * u) for u in np.linspace(-1, 1, nu)] for v in np.linspace(0, 1, nv)]); pat = lambda u, v: max(1. if .13 < np.hypot((abs(u) - .40) * .30, (v - .62) * .62) < .20 * 1.0 else 0., .85 * (abs(u) < .40) * (abs(v - .73 + .12 * (abs(u) / .4) ** 2) < .028), .45 * (abs(u) < .30) * (int(v * 22) % 3 == 0) * (v < .5))
    s.sheet(G, "root", hide, cols=np.array([mix(hide * (1.05 - .30 * abs(u) ** 3), (.30, .13, .07), pat(u, v)) for v in np.linspace(0, 1, nv) for u in np.linspace(-1, 1, nu)])); s.tube([tuple(up_(v) + V3(0, 0, .03)) + (lerp(.15, .075, v),) for v in np.linspace(0, .96, 7)], "root", hide, None, SCALE, sides=9, n=16, flat=.6, up=(0, 0, 1)); T_ = up_(1.); s.tube([tuple(T_ + V3(0, -.05, .02)) + (.07,), tuple(T_ + V3(0, .05, -.02)) + (.115,), tuple(T_ + V3(0, .06, -.14)) + (.12,), tuple(T_ + V3(0, .02, -.29)) + (.075,), tuple(T_ + V3(0, .0, -.36)) + (.02,)], "root", hide, light(hide, .25), SCALE, sides=11, n=16, flat=.62); [s.ball(T_ + V3(sg * .085, .075, -.19), .018, "root", (.05, .035, .03), SLIME, seg=7, rings=5) for sg in (1, -1)]     # the last one still has its hood up
    for i in range(9): p = V3(r.normal() * .26, .20 + .05 * (i > 5) + .02 * r.random(), .15 + r.normal() * .22); s.egg(p, .125, mix((.86, .80, .68), (.72, .60, .44), r.random()), None, 1.45, r.normal(size=3) * [1, .3, 1])
    p = V3(.42, .32, .46); s.shell([[p + V3(np.sin(a) * .13 * np.sin(v), -np.cos(v) * .17, np.cos(a) * .13 * np.sin(v)) for a in np.linspace(0, 6.283, 11)] for v in np.linspace(.1, 1.5 + .0, 6)], "root", (.88, .82, .70), HORN, thick=.01, inner=.55); s.tube([tuple(p + V3(0, -.05, 0)) + (.045,), tuple(p + V3(.03, .12, .03)) + (.042,), tuple(p + V3(-.02, .26, .09)) + (.050,), tuple(p + V3(-.02, .30, .20)) + (.036,), tuple(p + V3(-.02, .28, .26)) + (.008,)], "root", (.50, .24, .12), (.62, .30, .15), SCALE, sides=8, n=16, flat=1.2); [s.ball(p + V3(-.02 + sg * .034, .315, .19), .011, "root", (.95, .75, .2), SLIME, seg=6, rings=4) for sg in (1, -1)]    # and one has just looked out
    return s


# ---------------------------------------------------------------- the East Cape
def quill_wallow():
    """It rolls here until the old quills come out. The rim bristles with years of them, and with a hunter's shield."""
    s = Home("quill_wallow"); r = s.rng; mud = V3(.17, .135, .095); s.use(mud, SKIN)
    for i in range(16): a = i / 16 * 6.283; s.mass(Ball(rot(a, 2.30 + .12 * np.sin(i * 2.1), -.30), (1.25, .58 + .12 * np.sin(i * 1.7), 1.25)), .40)
    s.mass([(0, -.25, -2.2, 1.7, .36), (0, -.25, 0, 2.6, .36), (0, -.25, 2.2, 1.7, .36)], .2); s.go(.075, (-3.9, -.5, -3.9), (3.9, .95, 3.9), 5000); P, N = s.P, s.N; R = np.hypot(P[:, 0], P[:, 2]); s.shade((.20, .20, .09), ss(2.5, 3.1, R) * .9); s.shade((.075, .055, .04), ss(1.7, 1.0, R)); s.code = np.where(R < 1.5, SLIME * 16, s.code); s.turf(330, MOSS, (.46, .50, .22), .42, .014, lambda P, N, b: (np.hypot(P[:, 0], P[:, 2]) > 2.7) * (N[:, 1] > .3) * 1.)
    I = np.where((R > 1.75) & (R < 2.55) & (P[:, 1] > .08))[0]
    for i in r.choice(I, 120): p = P[i]; o = unit(p * [1, 0, 1]); d = unit(o * r.uniform(-.2, .75) + V3(0, 1, 0) + r.normal(size=3) * .22); ln = r.uniform(.40, 1.25); w = ln * .016 + .004; Q = [p - d * .08 + (d + o * .10 * t) * ln * t for t in np.linspace(0, 1, 6)]; [s.tube([tuple(Q[k]) + (w * (.8 + .5 * np.sin(k * .7)),), tuple(Q[k + 1]) + (w * (.8 + .5 * np.sin(k * .7 + .7)) if k < 4 else .001,)], "root", (.88, .84, .74) if k % 2 == 0 else (.07, .055, .05), None, HORN, sides=5, n=2) for k in range(5)]
    c = V3(.35, .16, -.25); M = turn(.4, .28, .12); disc = lambda q, a, y=0.: c + V3(np.cos(a) * q, y, np.sin(a) * q) @ M; s.shell([[disc(q, a, .10 * (1 - (q / .55) ** 2)) for a in np.linspace(0, 6.283, 21)] for q in (.02, .2, .4, .55)], "root", (.34, .12, .10), BARK, edge=(.50, .44, .30), thick=.03, out=(0, 1, 0)); s.tube([tuple(disc(.56, a)) + (.028,) for a in np.linspace(0, 6.283, 17)], "root", (.40, .36, .30), None, METAL, sides=6, n=30); s.ball(disc(0, 0, .12), (.13, .08, .13), "root", (.42, .39, .34), METAL)
    for a, q in ((.4, .3), (1.9, .22), (3.4, .38), (5.0, .25), (5.7, .42)): p = disc(q, a, .06); d = unit(V3(r.normal() * .3, 1, r.normal() * .3)); [s.tube([tuple(p + d * .16 * k) + (.020,), tuple(p + d * .16 * (k + 1)) + (.020 if k < 4 else .001,)], "root", (.88, .84, .74) if k % 2 == 0 else (.07, .055, .05), None, HORN, sides=5, n=2) for k in range(5)]
    s.tube([(-1.1, .10, .7, .024), (-.35, .16, .1, .024), (.0, .19, -.2, .022)], "root", (.40, .29, .18), None, BARK, sides=6, n=6); s.spike((.0, .19, -.2), (.35, .03, -.3), .05, .32, "root", (.52, .53, .55), (.7, .72, .75), kind=METAL, sides=4)
    for i in range(14): a = r.uniform(0, 6.28); s.tube([tuple(rot(a, r.uniform(.2, 1.3), .055)) + (.012,), tuple(rot(a + .5, r.uniform(.4, 1.4), .06)) + (.002,)], "root", (.88, .84, .74), (.10, .08, .07), HORN, sides=5, n=5)
    return s


# ---------------------------------------------------------------- the Cinder Horn
def horn_stone():
    """Every rhinoceros on the mountain has leaned on this. One side is worn to black glass, and you can see yourself in it."""
    s = Home("horn_stone", glow=(1., .35, .08)); r = s.rng; ash = V3(.20, .185, .18); s.use(ash, STONE); s.mass(Crag((0, 1.45, -.15), (1.55, 2.1, 1.25), r, 13, 1.3, .09), .05); s.mass(Crag((.55, 2.6, -.25), (.95, 1.15, .85), r, 11, 1.3, .08), .08); [s.mass(Rock(rot(a, 1.7 + r.random() * .5, .15), (.42, .30, .36), r), .06) for a in (.9, 2.1, 3.6, 5.2)]; s.use(ash * .8, SKIN); s.mass([(0, -.35, -2.0, 1.2, .35), (0, -.18, 0, 2.2, .34), (0, -.35, 2.0, 1.2, .35)], .2)
    s.dig(Ball((-.10, 1.45, 1.75), (1.35, 1.50, .95)), .05); G = []
    for i in range(9): x = -.95 + i * .23; y0, y1 = r.uniform(.45, .8), r.uniform(1.7, 2.7); g = [(x + .25 * t + .05 * np.sin(t * 5 + i), lerp(y0, y1, t), .78 + .30 * (2 * t - 1) ** 2 * .6 + .12 * abs(x) ** 2, .062 * (1 - .5 * abs(2 * t - 1))) for t in np.linspace(0, 1, 6)]; s.dig(Chain(g), .02); G.append(g)
    s.go(.042, (-2.4, -.4, -2.3), (2.4, 3.95, 2.3), 8500); P, N = s.P, s.N; face = ss(.35, .65, N[:, 2]) * ss(1.5, 1.2, np.abs(P[:, 0] + .1)) * ss(.25, .45, P[:, 1]) * ss(3.0, 2.7, P[:, 1]) * (P[:, 2] > .3); s.shade((.012, .010, .016), face); s.shade((.03, .025, .045), face * ss(.55, .75, s.noise(2.2, 4)) * .6); s.shade((.34, .33, .33), ss(.6, .9, N[:, 1]) * (1 - face) * .7); s.code = np.where(face > .5, SLIME * 16, s.code)
    for g in G[1::2]: s.tube([(x, y, z - .045, w * (.05 if k in (0, 3) else .42)) for k, (x, y, z, w) in enumerate(g[1:-1])], "root", (1, 1, 1), None, surf="glow", sides=5, n=10)                                                                                             # the newest marks have not cooled
    for i in range(26): a = r.uniform(-1.1, .9); p = rot(a, r.uniform(1.2, 2.1), .06); s.crystal(p, unit(rot(r.uniform(0, 6.28)) + V3(0, .4, 0)), r.uniform(.03, .09), r.uniform(.12, .42), "root", (.025, .02, .032), (.13, .11, .18), sides=4)
    b = V3(1.15, .12, 1.45); s.tube([tuple(b) + (.17,), tuple(b + V3(.22, .20, .10)) + (.13,), tuple(b + V3(.36, .46, .05)) + (.07,), tuple(b + V3(.36, .70, -.08)) + (.004,)], "root", (.03, .024, .035), (.14, .12, .19), SLIME, sides=8, n=12); s.halo((-.1, 1.4, .95)); return s                               # half a horn, broken off


def crawler_cone():
    """The mountain has pimples. Three of them are lit. The empty shells round about were each somebody's skin last week."""
    s = Home("crawler_cone", glow=(1., .42, .10)); r = s.rng; bas = V3(.055, .048, .05); s.use(bas, STONE); V = []
    for x, z, h, w in ((0, -.35, 2.5, 1.55), (1.45, .55, 1.25, .85), (-1.35, .65, .85, .65)):
        s.mass(Chain([(x, -.1, z, w), (x, h * .35, z, w * .72), (x, h * .75, z, w * .43), (x, h * .98, z, w * .30)]), .25); [s.mass(Chain([tuple(V3(x, 0, z) + rot(a, w * .30, h)) + (w * .10,), tuple(V3(x, 0, z) + rot(a + .25, w * .62, h * .55)) + (w * .13,), tuple(V3(x, 0, z) + rot(a + .1, w * 1.05, h * .18)) + (w * .16,), tuple(V3(x, 0, z) + rot(a, w * 1.45, -.08)) + (w * .20,)]), .05) for a in np.linspace(0, 5.6, 8) + r.normal(size=8) * .15]          # runs of clinker
        s.dig(Ball((x, h * 1.10, z), (w * .25, h * .24, w * .25)), .06); V.append((V3(x, h, z), w))
    s.use(bas, SKIN); s.mass([(0, -.35, -2.2, 1.2, .3), (0, -.22, 0, 2.6, .32), (0, -.35, 2.2, 1.2, .3)], .25); s.go(.055, (-3.0, -.4, -2.6), (3.0, 3.1, 2.7), 7000); P, N = s.P, s.N; s.shade((.15, .14, .14), ss(.55, .9, N[:, 1]) * .7); s.shade((.20, .07, .04), ss(.55, .75, s.noise(3.)) * .5)
    for o, w in V:
        s.shade((.62, .50, .20), ss(w * .62, w * .32, np.linalg.norm((P - o) * [1, .6, 1], axis=1)) * ss(.45, .65, s.noise(6., 3)) * .9); s.ball(o - V3(0, w * .16, 0), (w * .235, w * .07, w * .235), "root", (1, 1, 1), surf="glow", seg=14, rings=6)          # sulphur, and what is under it
        for a in (r.uniform(-.5, .5), r.uniform(1.2, 2.4), r.uniform(3.4, 4.8)): Q = [o + rot(a, w * .24, -.02), o + rot(a, w * .36, -.10), o + rot(a + .12, w * .55, -o[1] * .40), o + rot(a + .05, w * .82, -o[1] * .70)]; s.tube([tuple(q) + (g,) for q, g in zip(Q, (w * .05, w * .055, w * .045, w * .008))], "root", (1, 1, 1), None, surf="glow", sides=6, n=14, flat=.6)
    s.halo(V[0][0] + V3(0, .1, 0))
    for c, a in ((V3(.5, .22, 1.75), .3), (V3(-1.9, .18, -.9), 2.2)):                                                        # moults: a split back, and legs like empty gloves
        M = turn(a, .1, .15 * (1 if a < 1 else -1))
        for sg in (1, -1):
            s.shell([[c + V3(sg * (.03 + .40 * np.sin(v)), .30 * np.cos(v) * (1 - u * u * .6) + .02, u * .52) @ M for v in np.linspace(.05, 1.6, 7)] for u in np.linspace(-1, 1, 8)], "root", (.12, .10, .10), STONE, edge=(.24, .19, .17), thick=.03, inner=.6)
            for k in range(4): o = c + V3(sg * .36, .06, -.36 + k * .25) @ M; d = V3(sg, 0, (k - 1.5) * .35) @ M; s.tube([tuple(o) + (.075,), tuple(o + d * .24 + V3(0, .20, 0)) + (.085,), tuple(o + d * .50 + V3(0, .06, 0)) + (.062,), tuple(o + d * .62 - V3(0, .10, 0)) + (.012,)], "root", (.10, .088, .085), (.20, .16, .14), STONE, sides=7, n=10)
    for k in range(18): a = r.uniform(0, 6.28); s.ball(rot(a, r.uniform(1.9, 2.6), .08), A([.10, .08, .10]) * r.uniform(.6, 1.8), "root", bas * r.uniform(.9, 1.6), STONE, seg=6, rings=4, flat=True)
    return s


# ---------------------------------------------------------------- the lakes
def mud_slide():
    """A chute into the water, polished by bellies. Half a boat. The other half was not interesting, only in the way."""
    s = Home("mud_slide"); r = s.rng; mud = V3(.25, .215, .15); s.use(mud, SLIME); s.mass([(0, -.75, -4.4, 1.6, .40), (0, -.10, -3.5, 2.3, .50), (0, .38, -2.3, 2.6, .55), (0, .46, -1.2, 2.7, .55), (0, .24, .2, 2.6, .46), (0, -.08, 1.7, 2.3, .36), (0, -.45, 3.1, 1.6, .3)], .3); s.dig([(.35, 1.16, -2.5, .55, .30), (.35, 1.02, -1.2, .62, .42), (.32, .74, .1, .66, .42), (.30, .34, 1.6, .75, .36), (.3, .0, 3.0, 1.0, .3)], .10)
    s.go(.075, (-3.3, -.6, -4.4), (3.3, 1.5, 3.5), 5500); P, N = s.P, s.N; ch = ss(1.0, .6, np.abs(P[:, 0] - .33)) * (P[:, 2] > -2.5); s.shade((.07, .055, .04), ch * .9); s.shade((.42, .36, .24), (1 - ch) * ss(.45, .7, s.noise(3.)) * .5); s.shade((.33, .29, .23), ss(.35, .05, P[:, 1] + (s.noise(4., 9) - .5) * .35) * .9); s.shade((.33, .28, .20), ch * ss(.55, .7, s.noise(2., 3, (7, 1, .35))) * .45)
    s.turf(210, (.20, .28, .10), (.48, .52, .20), .55, .014, lambda P, N, b: (np.abs(P[:, 0] - .33) > 1.1) * (N[:, 1] > .4) * (P[:, 2] < 1.5) * 1.)
    C, M = V3(-1.35, .92, .10), turn(2.5, .16, .42); T = lambda x, y, z: C + V3(x, y, z) @ M; hw = lambda z: .56 * np.sqrt(max(0., 1 - ((z + .1) / 1.55) ** 2)) + .02                                            # the boat, from the stern to where it stops
    for sg in (1, -1):
        for j in range(4): u0 = .15 + j * .22; end = 1.0 - .28 * abs(np.sin(j * 2.3 + sg)); Q = [T(sg * hw(-z) * np.sin(u0 * 1.65) ** .8, -.40 + .46 * u0 ** 1.3 + .10 * z * z * .3, z * -1.) for z in np.linspace(-.55 + (1 - end), 1.42, 7)]; s.tube([tuple(q) + (.085,) for q in Q], "root", mix((.42, .20, .13), OAK, .3 + .2 * j), None, BARK, sides=6, n=12, flat=.28, up=tuple(unit(V3(sg, .5 - u0, 0)) @ M)); s.spike(Q[0], unit(Q[0] - Q[1]) + r.normal(size=3) * .2, .05, r.uniform(.15, .35), "root", (.60, .46, .30), kind=BARK, sides=4)
    s.tube([tuple(T(0, -.40, .60)) + (.05,), tuple(T(0, -.40, -.8)) + (.05,), tuple(T(0, -.18, -1.42)) + (.05,), tuple(T(0, .20, -1.56)) + (.035,)], "root", OAK, None, BARK, sides=6, n=10); [s.plank(T(-hw(z) * .95, .02, -z), T(hw(z) * .95, .02, -z), .20, .035, light(OAK, .15), up=tuple(V3(0, 1, 0) @ M)) for z in (.95, .25)]
    for k in range(9): a = np.pi * (k / 8 - .5); q = T(np.sin(a) * .50, -.10 + .1 * np.cos(a), .60); s.ball(q, .035, "root", (.05, .04, .035), BARK, seg=6, rings=4)
    s.tube([(-2.2, .55, 1.0, .022), (-1.4, .62, 1.25, .022), (-.75, .55, 1.6, .022)], "root", OAK, None, BARK, sides=6, n=6); s.tube([(-.75, .55, 1.6, .03), (-.55, .54, 1.68, .09), (-.25, .50, 1.80, .085), (-.15, .49, 1.84, .02)], "root", light(OAK, .1), None, BARK, sides=6, n=8, flat=.25)          # an oar, and a hat
    h = V3(1.75, .62, .30); s.shell([[h + V3(np.cos(a) * q, y + .02 * np.sin(a * 2), np.sin(a) * q) for a in np.linspace(0, 6.283, 17)] for q, y in ((.02, .17), (.10, .165), (.125, .02), (.27, .0))], "root", (.62, .50, .28), BARK, edge=(.45, .34, .18), thick=.012, out=(0, 1, 0)); s.tube([tuple(h + V3(np.cos(a) * .128, .035, np.sin(a) * .128)) + (.016,) for a in np.linspace(0, 6.283, 13)], "root", (.45, .12, .10), None, SKIN, sides=4, n=20)
    for i in range(12): p = V3(1.35 + r.normal() * .22, .72, -.9 + r.normal() * .5); s.bone(p, p + rot(r.uniform(0, 6.28), r.uniform(.2, .5), r.uniform(-.03, .1)), r.uniform(.015, .03), mix(BONE, mud, .25))
    s.skull((1.45, .78, -.35), (.6, 0, 1), .26, mix(BONE, mud, .2), horn=(.35, .30, .24)); [s.rib((1.0 + .02 * k, .70, -1.6 + .15 * k), (1.35, 1.22 - .05 * abs(k - 2), -1.55 + .15 * k), (1.62, .95, -1.5 + .15 * k), .022, mix(BONE, mud, .2)) for k in range(6)]; return s


def otter_holt():
    """Under the roots, a round door. They sort the shells by colour, and by the door they keep the moons that did not work."""
    s = Home("otter_holt", glow=(.86, .92, 1.)); r = s.rng; earth, bark = V3(.24, .19, .13), V3(.30, .25, .20); s.use(earth, SKIN); s.mass([(0, -.2, -2.1, 1.3, .5), (0, .35, -1.0, 1.9, .85), (0, .28, .0, 1.75, .62), (0, -.18, 1.4, 1.9, .34), (0, -.4, 2.3, 1.2, .3)], .35); s.dig(Ball((-.12, .62, .62), (.36, .36, .75)), .08)
    s.use(bark, BARK); s.mass(Chain([(.15, .9, -.55, .60), (.18, 1.5, -.6, .47), (.24, 2.15, -.62, .42)]), .15); s.dig(Rock((.25, 2.55, -.6), (.42, .42, .42), r), .04)
    for a, l, w in ((.45, 1.7, .15), (-.55, 1.75, .17), (1.25, 1.9, .14), (-1.35, 2.0, .15), (2.3, 1.7, .14), (3.4, 1.7, .15), (4.2, 1.6, .13), (-.05, 1.25, .10)): o = V3(.15, 1.05, -.55); s.mass(Chain([tuple(o + rot(a, .35, .12)) + (w * 1.3,), tuple(o + rot(a + .1, l * .5, .02 - .1 * (l > 1.5))) + (w,), tuple(o + rot(a - .1, l * .85, -.62)) + (w * .75,), tuple(o + rot(a + .1, l * 1.05, -1.15)) + (w * .4,)]), .07)
    s.go(.048, (-2.4, -.5, -2.7), (2.5, 2.6, 2.6), 8000); P, N = s.P, s.N; wood = (s.code // 16 == BARK) * 1.; s.shade((.17, .135, .11), wood * ss(.5, .7, s.noise(3., 2, (4, .7, 4))) * .8); s.shade(MOSS, ss(.2, .75, N[:, 1]) * ss(.35, .6, s.noise(1.8, 6)) * .95); s.shade((.33, .29, .23), (1 - wood) * ss(.34, .10, P[:, 1] + (s.noise(4., 9) - .5) * .30) * .92); s.shade((.02, .017, .014), ss(.60, .44, np.linalg.norm((P - V3(-.12, .60, .45)) / [1, 1, 1.6], axis=1))); q = (np.hypot(P[:, 0] - .24, P[:, 2] + .62) < .40) * (P[:, 1] > 1.95); s.shade((.56, .44, .28), q * .9)
    s.turf(260, (.17, .26, .08), (.45, .52, .20), .34, .012, lambda P, N, b: (N[:, 1] > .45) * (np.linalg.norm(P - V3(-.12, .5, 1.1), axis=1) > .8) * (P[:, 1] < 1.2) * (wood < .5)); [s.frond((x, .45, z), (x * .5, 1, .4), r.uniform(.5, .8), "root", (.16, .30, .10), 8) for x, z in ((-1.3, .1), (1.25, .2), (-1.1, -1.2), (1.4, -1.0), (.75, .55))]
    for x0, z0, ca in ((-.95, 1.25, V3(.10, .12, .22)), (-.45, 1.55, V3(.72, .66, .72)), (.95, 1.30, V3(.60, .34, .30))):                                                            # shells, sorted
        for k in range(26): a = r.uniform(0, 6.28); d = .24 * np.sqrt(r.random()); p = V3(x0, .17 + .12 * (1 - d / .24), z0) + rot(a, d); u = unit(rot(r.uniform(0, 6.28)) + V3(0, .5, 0)); c = ca * r.uniform(.8, 1.2); x = unit(np.cross(u, (0, 1, .1))); n_ = np.cross(x, u); w = r.uniform(.05, .08); s.shell([[p + u * w * 1.5 * v + x * w * h_ * np.sin(min(v * 2.6, 1.57 + v)) + n_ * w * .45 * (1 - h_ * h_) * np.sin(v * 3.) for h_ in np.linspace(-1, 1, 4)] for v in np.linspace(.05, 1, 4)], "root", c, SLIME, edge=light(c, .5), thick=.006, inner=2.2)
    for k, q in enumerate((.055, .075, .095, .12, .10, .08, .06)): a = lerp(-.25, 1.15, k / 6); p = V3(-.12, .10 + q * .8, .85) + rot(a, .78, .04); lit = k == 3; s.ball(p, q, "root", (1, 1, 1) if lit else mix((.62, .65, .72), (.45, .47, .52), r.random()), HORN, seg=13, rings=9, surf="glow" if lit else "extra"); lit and s.halo(p)                                                                              # moons that did not work, and one that nearly does
    return s


# ---------------------------------------------------------------- the raiders of the Red Dunes
def raider_camp():
    """A sail stolen from a dry lake, propped on spears. The pot has been stirred lately. The sign says somebody was here first."""
    s = Home("raider_camp", glow=(1., .55, .18)); r = s.rng; s.use(SAND, SKIN); s.mass([(0, -.35, -3.0, 1.8, .34), (0, -.26, 0, 3.4, .34), (0, -.35, 3.0, 1.8, .34)], .2); [s.mass(Rock(rot(a, .72, .06) + V3(0, 0, .9), (.20, .17, .20), r), .02) for a in np.linspace(0, 5.6, 9)]; s.go(.075, (-3.7, -.45, -3.5), (3.7, .6, 3.5), 2400); s.shade((.42, .22, .14), ss(.5, .7, s.noise(1.5)) * .45); s.shade((.05, .045, .045), ss(.75, .5, np.linalg.norm(s.P * [1, 0, 1] - V3(0, 0, .9), axis=1)))
    F = V3(0, 0, .9); [s.tube([tuple(F + rot(a, .42, .06)) + (.055,), tuple(F + rot(a + .3, .06, .20)) + (.04,)], "root", (.10, .07, .06), (.40, .15, .06), BARK, sides=6, n=4) for a in np.linspace(0, 5.4, 7)]
    for i in range(7): a = i * 2.4; o = F + rot(a, .13, .10); h_ = r.uniform(.25, .50); s.tube([tuple(o) + (.08,), tuple(o + rot(a, .03, h_ * .45)) + (.08,), tuple(o + rot(a + 2, .04, h_)) + (.002,)], "root", (1, 1, 1), None, surf="glow", sides=6, n=7)
    s.halo(F + V3(0, .4, 0)); ap = F + V3(.03, 1.45, 0); [s.tube([tuple(F + rot(a, .85, 0)) + (.028,), tuple(ap) + (.024,), tuple(ap + unit(ap - F - rot(a, .85)) * .22) + (.018,)], "root", OAK, None, BARK, sides=6, n=6) for a in (.5, 2.6, 4.7)]; s.rope(ap, F + V3(0, .92, 0), .012, 0, IRON)
    pot = F + V3(0, .72, 0); s.shell([[pot + rot(a, q, y) for a in np.linspace(0, 6.283, 17)] for q, y in ((.05, -.20), (.20, -.17), (.27, -.02), (.24, .14), (.27, .19))], "root", IRON, METAL, edge=(.30, .28, .27), thick=.02, out=(0, -1, 0)); s.ball(pot + V3(0, .10, 0), (.235, .03, .235), "root", (.42, .20, .08), SLIME); s.bone(pot + V3(.02, .08, 0), pot + V3(.22, .42, .10), .022); s.tube([tuple(pot + V3(-.27, .17, 0)) + (.012,), tuple(pot + V3(0, .30, 0)) + (.012,), tuple(pot + V3(.27, .17, 0)) + (.012,)], "root", IRON, None, METAL, sides=5, n=10)
    sail = V3(.56, .44, .31); cor = lambda u, v: V3(lerp(-2.0, 2.0, u), lerp(2.05, .15, v) - .28 * np.sin(np.pi * u) * (1 - v * .6) - .16 * np.sin(v * np.pi), lerp(-.75, -2.9, v) + .10 * np.sin(u * 9)); G = A([[cor(u, v) for u in np.linspace(0, 1, 15)] for v in np.linspace(0, 1, 9)]); C = np.array([mix(sail, (.45, .13, .10), 1. if int(u * 14.9) % 5 == 2 else 0.) * r.uniform(.88, 1.05) for v in range(9) for u in np.linspace(0, 1, 15)]); ho = np.zeros((9, 15), bool); ho[3, 9] = ho[5, 4] = True; s.sheet(G, "root", sail, cols=C, holes=ho)
    for u in (0, .5, 1): p = cor(u, 0); s.tube([tuple(p * [1.02, 0, 1] - V3(0, .05, 0)) + (.032,), tuple(p + V3(0, .25, 0)) + (.026,)], "root", OAK, None, BARK, sides=6, n=4); s.spike(p + V3(0, .22, 0), (0, 1, 0), .055, .38, "root", (.45, .44, .43), (.7, .7, .7), kind=METAL, sides=4)
    [s.rope(cor(u, 0), V3(u * 5.4 - 2.7, .02, .15), .014, .05) for u in (0, 1)]
    for i, (x, z) in enumerate(((-1.15, -1.75), (.1, -1.95), (1.2, -1.7))): c = (V3(.36, .16, .12), V3(.30, .27, .22), V3(.20, .22, .27))[i]; s.shell([[V3(x + a * .36 + .03 * np.sin(b * 9), .10 + .06 * (1 - a * a), z + b * .8) for a in np.linspace(-1, 1, 6)] for b in np.linspace(-1, 1, 8)], "root", c, SKIN, edge=light(c, .2), thick=.03, out=(0, 1, 0)); s.tube([(x - .28, .20, z - .72, .10), (x + .28, .20, z - .72, .10)], "root", light(c, .15), None, SKIN, sides=8, n=5)
    k = V3(2.35, .0, .55); s.box(k + V3(0, .28, 0), (.42, .26, .28), "root", OAK, BARK, basis=turn(.5), chip=.05); s.box(k + V3(.05, .64, -.03), (.30, .10, .22), "root", light(OAK, .1), BARK, basis=turn(1.1), chip=.05); g = V3(.80, .60, .22); s.tube([tuple(k + V3(.02, .74, 0)) + (.05,), tuple(k + V3(.02, .80, 0)) + (.015,), tuple(k + V3(.02, .90, 0)) + (.02,), tuple(k + V3(.02, .95, 0)) + (.075,), tuple(k + V3(.02, 1.08, 0)) + (.085,)], "root", g, None, METAL, sides=12, n=14); [s.ball(k + V3(r.normal() * .16, .56, r.normal() * .10 + .18), (.03, .01, .03), "root", g, METAL, seg=8, rings=4) for _ in range(12)]
    w = V3(-2.55, .55, .9); wh = lambda a, q: w + V3(.16 * np.sin(a) * q, np.sin(a) * q, np.cos(a) * q) @ turn(.4); s.tube([tuple(wh(a, .52)) + (.055,) for a in np.linspace(0, 6.283, 17)], "root", OAK, None, BARK, sides=6, n=30); [s.tube([tuple(wh(a, .08)) + (.028,), tuple(wh(a, .50)) + (.024,)], "root", light(OAK, .1), None, BARK, sides=5, n=3) for a in np.linspace(0, 5.5, 8)]; s.ball(w, .10, "root", IRON, METAL)                                                             # a wheel off somebody's wagon
    p = V3(2.75, 0, -1.2); s.tube([tuple(p) + (.05,), tuple(p + V3(.04, 1.75, 0)) + (.04,)], "root", OAK, None, BARK, sides=6, n=5); [s.plank(p + V3(-.45, 1.35 - .32 * j, .06), p + V3(.42, 1.42 - .34 * j, .06), .22, .035, light(OAK, .12 + .1 * j), up=(0, 0, 1)) for j in range(2)]; s.skull(p + V3(.05, 1.75, .02), (0, -.1, 1), .20, horn=(.25, .2, .16))
    return s


ALL = {f.__name__: f for f in (tusk_ring, lynx_den, owl_roost, skua_ledge, false_beacon, tide_heap, scarab_mound, cobra_nest, quill_wallow, horn_stone, crawler_cone, mud_slide, otter_holt, raider_camp)}


def one(a):
    name, out = a; t = time.time()
    try: s = ALL[name](); s.write("%s/%s.bin" % (out, name), s.tris)
    except Exception: return name + " FAILED\n" + traceback.format_exc()
    return "%s %.1fs" % (name, time.time() - t)


if __name__ == "__main__":
    out = sys.argv[1]; Path(out).mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for q in ex.map(one, [(n, out) for n in sys.argv[2:] or ALL]): print(q, flush=True)
