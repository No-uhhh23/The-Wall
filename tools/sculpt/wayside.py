"""More sculpts for the wonders beyond the Wall: the ship on dry land, empty boots,
a lost pack, a split oak, a bell, a lantern. Used by wonders.py. One unit = one metre."""
from scipy.ndimage import label
from monuments import *
from feast import Rod, Turned, Slab, bent, maker, cracks2, grid


def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class Raw:
    """A field worked out by hand, for mesh()."""
    def __init__(s, ax, F): s.ax, s.F = ax, F
    def field(s, *_): return s.ax, s.F


LEN = 12.5                                                      # half the ship's length
def lines(Z):
    """Keel height, rail height and half breadth along the ship (f forward = bow)."""
    t = Z / LEN; a = np.abs(t)
    keel = 2.6 * a ** 4.5 + .25 * a; rail = 4.0 + 2.1 * a ** 2.2 + .5 * (t > 0) * a ** 3
    beam = 3.5 * np.clip(1 - a ** np.where(t > 0, 2.3, 3.4), 0, 1) ** .75
    return keel, rail, beam


def ship():
    """A clinker-built ship, twenty-five metres, stove in on one side."""
    h = .062; lo, hi = (-4.0, -.35, -12.9), (4.0, 7.3, 13.1); ax = [np.arange(lo[i], hi[i] + h, h, dtype=np.float32) for i in range(3)]
    X, Y, Z = [g.astype(np.float32) for g in grid(ax)]; keel, rail, beam = lines(Z)
    s = np.clip((Y - keel) / np.maximum(rail - keel, .1), 0, 1.15); half = beam * np.clip(s, 1e-4, 1) ** .46 * (1 + .06 * s)
    n1 = noise(ax, .9, 3, 3).astype(np.float32); n2 = noise(ax, 6, 5, 2, (1, 1, .12)).astype(np.float32)
    row = s * 11; lap = (row - np.floor(row))                                                    # each plank laps the one below
    out = (np.abs(X) - half) * .72 + .055 * (lap - .5) * (s < 1)
    out = np.maximum(out, (keel - Y) * .8)
    skin = np.maximum(out, -(out + .15))
    skin = np.maximum(skin, Y - rail - n1 * .10)
    seams = np.clip(.035 - np.abs((Z * .42 + np.floor(row) * .37) % 1 - .5) / .42, 0, .035) * .8            # butt ends
    skin = skin + seams * (np.abs(out) < .05) + n2 * .012
    rib = np.maximum(np.abs((Z + 40.) % .95 - .475) - .075, np.maximum(out + .10, -(out + .40))); rib = np.maximum(rib, Y - rail - .42 - .3 * np.sin(np.floor(Z / .95) * 2.7))   # ribs stand proud of the rail
    F = np.minimum(skin, rib + n2 * .01)
    wale = np.maximum(np.abs(Y - rail + .12) - .10, np.maximum(out - .10, -(out + .24))); F = np.minimum(F, wale + n2 * .012)      # the rail
    kl = np.maximum(np.maximum(np.abs(X) - .15, keel - Y - .26), Y - keel - .22); kl = np.maximum(kl, np.abs(Z) - LEN + .15); F = np.minimum(F, kl)
    # Half a deck aft and a scrap of one forward, their edges broken off.
    dk = rail - 1.05;                                                           # (so high that one can stand in the hold)
    board = np.clip(.02 - np.abs((X + 20) % .28 - .14 - .13) * .5, 0, .02) * 2
    broken = np.maximum(Z + 3.2 + n1 * 1.9 + 1.2 * np.sin(np.floor((X + 20) / .28) * 2.1), 0) ; fore = np.maximum(7.2 + n1 * 1.4 - Z, 0)
    deck = np.maximum(np.abs(Y - dk) - .06, np.maximum(out + .08, np.minimum(broken, fore))); F = np.minimum(F, deck + board)
    for z in (-10.2, -7.6, -5.0, -2.6, 1.0, 3.6, 7.8, 9.6):        # deck beams; the one at the hole broke with her side
        b = np.maximum(np.maximum(np.abs(Y - dk + (-.16 if z == -2.6 else .18)) - .11, np.abs(Z - z) - .10), out + .1)      # (the bell's lies higher: one walks under it)
        F = np.minimum(F, np.maximum(b, X + 1.3 + n1 * .5) if z == 1.0 else b)
    # Stove in: a way into the hold, planks splintered round it, and lesser holes.
    def hole(c, r, F, ragged): d = np.sqrt(((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2) - 1; return np.maximum(F, -(d * min(r) + ragged * (np.sin(np.floor(row) * 3.3) * .35 + n1 * .5)))
    F = hole((3.2, 1.7, .6), (2.2, 2.0, 1.9), F, .6); F = hole((-3.0, 2.9, 6.0), (1.2, .7, 1.1), F, .5); F = hole((-3.4, 3.6, -5.5), (1.3, .6, .8), F, .4); F = hole((3.0, 4.6, -7.5), (1.0, 1.3, 1.2), F, .5)
    # Stem and stern posts, the stem with its curl.
    p = np.stack([X, Y, Z], -1).reshape(-1, 3)
    def post(F, pts, r):
        for i in range(len(pts) - 1):
            rod = Rod(pts[i], pts[i + 1], r[i], r[i + 1]); m = max(r) + .3
            sl = tuple(slice(max(np.searchsorted(ax[k], min(pts[i][k], pts[i + 1][k]) - m), 0), np.searchsorted(ax[k], max(pts[i][k], pts[i + 1][k]) + m)) for k in range(3))
            q = np.stack([X[sl], Y[sl], Z[sl]], -1).reshape(-1, 3); d = rod(q).reshape(X[sl].shape); f = F[sl]; g = np.maximum(.10 - np.abs(f - d), 0) / .10; F[sl] = np.minimum(f, d) - g * g * .025
        return F
    F = post(F, [(0, .97, 9.5), (0, 1.75, 11.1), (0, 3.2, 12.5), (0, 5.2, 12.65), (0, 6.3, 12.35), (0, 6.75, 11.85), (0, 6.6, 11.45), (0, 6.3, 11.5)], [.20, .20, .19, .18, .17, .15, .13, .10])
    F = post(F, [(0, .97, -9.5), (0, 1.75, -11.1), (0, 3.6, -12.45), (0, 6.3, -12.6)], [.20, .20, .18, .15])
    # The mast, snapped off above the deck.
    F = post(F, [(0, .3, 1.4), (0, 4.9, 1.15)], [.25, .22])
    F = F + noise(ax, 9, 9, 2, (1, 1, .1)).astype(np.float32) * .009
    lab, n = label(F < 0); most = np.argmax(np.bincount(lab.ravel())[1:]) + 1; F[(lab > 0) & (lab != most)] = .05          # no splinter hangs in the air
    return mesh(Raw(ax, F.astype(np.float32)), h, lo, hi, None, soft=.45)


def mast():
    """The rest of the mast with its yard, lying where it fell. Along f, foot at 0."""
    a, add = maker("mast"); rng = np.random.default_rng(3)
    bent(add, [(0, 0, 0), (.03, .04, 4), (0, .02, 9.5)], [.23, .20, .12], .03)
    for i in range(9): t = rng.uniform(0, 6.28); add(Rod((.12 * np.cos(t), .12 * np.sin(t), .2), (.15 * np.cos(t), .15 * np.sin(t), -rng.uniform(.15, .7)), .05, .012), .03)       # splinters
    bent(add, [(-3.6, .18, 7.4), (-1.5, .24, 7.6), (.2, .22, 7.7), (2.9, .10, 7.95)], [.06, .10, .115, .07], .03)
    for d in (-.10, 0, .10): add(Turned((0, 0, 0), [(0, .01), (.01, .01)]), .01) if False else None
    for k in range(5): add(Rod((-.17, -.10 + k * .001, 7.52 + k * .07), (.17, .30, 7.56 + k * .07), .028), .02)           # lashing
    def relief(ax, F): return noise(ax, 7, 5, 3, (1, 1, .08)) * .014 + noise(ax, 2, 6, 2) * .012
    return mesh(a, .030, (-3.8, -.3, -.8), (3.1, .5, 9.75), relief, soft=.5)


def bell():
    a, add = maker("bell"); add(Turned((0, 0, 0), [(0, .172), (.02, .175), (.035, .158), (.08, .135), (.16, .112), (.22, .100), (.25, .085), (.268, .05), (.275, .015)]), .008)
    add(Turned((0, 0, 0), [(-.02, .158), (.03, .145), (.08, .120), (.16, .098), (.22, .084), (.245, .05)]), .006, True)
    bent(add, [(-.035, .265, 0), (-.045, .315, 0), (0, .345, 0), (.045, .315, 0), (.035, .265, 0)], [.014] * 5, .01)
    bent(add, [(0, .24, 0), (.01, .10, 0), (.012, -.005, 0)], [.007, .008, .010], .004); add(Ball((.013, -.012, 0), (.030, .032, .030)), .006)
    def relief(ax, F): X, Y, Z = grid(ax); return -.003 * ((np.abs(Y - .075) < .006) | (np.abs(Y - .205) < .005)) + noise(ax, 30, 4, 2) * .0010
    return mesh(a, .0066, (-.19, -.055, -.19), (.19, .37, .19), relief, soft=.5)


def boot(tall):
    """A worn boot, toe forward, its top gaping."""
    a, add = maker("boot"); up = .36 if tall else .20
    add(L([(0, .035, -.095, .034, .035, .035), (0, .042, -.03, .038, .045, .035), (0, .040, .06, .044, .038, .032), (0, .034, .125, .043, .030, .028), (0, .030, .165, .028, .022, .022)]), .02)
    n = 6; lean = .012
    for i in range(n): t = i / (n - 1); add(Ball((lean * np.sin(t * 5), .06 + (up - .06) * t, -.052 - .012 * t), (.043 + .010 * t, (up / n) * .85, .054 + .010 * t)), .03)
    add(Ball((.008, up + .035, -.060), (.043, .085 if tall else .07, .053)), .010, True)
    add(Slab((0, .006, .035), (.041, .010, .125), .009), .006); add(Slab((0, .012, -.085), (.034, .018, .034), .008), .006)
    if tall: add(Ball((.055, up - .02, -.055), (.012, .035, .020)), .02)                                        # the top has flopped over
    for k in range(4): add(Rod((-.022, .078 + k * .024, .022 - k * .010), (.022, .083 + k * .024, .022 - k * .010), .0042), .004)
    def relief(ax, F):
        X, Y, Z = grid(ax); w = np.exp(-((Y - .10) / .045) ** 2)
        return np.sin((Y + Z * .5) * 150 + noise(ax, 9, 3, 2) * 4) * .0022 * w + noise(ax, 22, 5, 3) * .0022 + cracks2(ax, 14, 8, .05) * .035
    return mesh(a, .0060, (-.075, -.008, -.155), (.08, up + .02, .20), relief, soft=.5)


def lantern():
    """A pilgrim's lantern: ring, hood, four thin bars round nothing, foot."""
    a, add = maker("lantern"); add(Turned((0, 0, 0), [(0, .070), (.010, .078), (.022, .070), (.030, .060)]), .004); add(Turned((0, 0, 0), [(.205, .062), (.212, .088), (.222, .082), (.25, .050), (.275, .030), (.283, .036), (.292, .024), (.30, .008)]), .004)
    for k in range(6): t = k * np.pi / 3; add(Rod((.058 * np.cos(t), .02, .058 * np.sin(t)), (.058 * np.cos(t), .215, .058 * np.sin(t)), .0050), .003)
    for y in (.085, .15): bent(add, [(.059 * np.cos(t), y, .059 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 19)], [.0032] * 19, .002)
    bent(add, [(.034 * np.cos(t), .325 + .034 * np.sin(t), 0) for t in np.linspace(-np.pi / 2, 1.5 * np.pi, 17)], [.0048] * 17, .003)
    def relief(ax, F): return noise(ax, 34, 4, 2) * .0010
    return mesh(a, .0048, (-.095, -.006, -.095), (.095, .37, .095), relief, soft=.45)


def pack():
    """A traveller's canvas pack, stuffed, its flap buckled down; straps behind (+f is its front)."""
    a, add = maker("pack")
    add(Slab((0, .25, 0), (.185, .235, .110), .085), .02); add(Ball((0, .17, .035), (.195, .165, .125)), .06); add(Ball((.02, .40, -.01), (.165, .10, .105)), .05)
    add(Slab((0, .335, .118), (.172, .125, .012), .012), .010); add(Slab((0, .47, .03), (.172, .016, .105), .016), .03)                                   # flap, over the top and down the front
    for s in (-1, 1):
        add(Slab((s * .085, .285, .136), (.016, .165, .006), .005), .003); add(Slab((s * .085, .175, .146), (.024, .020, .005), .004), .002)               # buckled straps
        add(Ball((s * .205, .16, .01), (.050, .105, .075)), .02)                                                                                              # side pockets
        bent(add, [(s * .10, .44, -.105), (s * .125, .33, -.175), (s * .135, .18, -.165), (s * .13, .06, -.10)], [.019, .021, .019, .016], .012)              # shoulder straps
    bent(add, [(-.035, .485, -.06), (-.03, .535, -.065), (.03, .535, -.065), (.035, .485, -.06)], [.010] * 4, .006)
    def relief(ax, F):
        X, Y, Z = grid(ax); return np.sin(Y * 62 + noise(ax, 6, 3, 2) * 7) * .0045 * np.exp(-((Y - .15) / .10) ** 2) + noise(ax, 9, 5, 3) * .011 + noise(ax, 40, 6, 2) * .0014
    return mesh(a, .0078, (-.29, -.02, -.22), (.29, .57, .20), relief, soft=.5)


def bedroll():
    """The blanket strapped on top of it, its end coiled."""
    h = .0070; lo, hi = (-.37, .45, -.13), (.37, .73, .15); ax = [np.arange(lo[i], hi[i] + h, h, dtype=np.float32) for i in range(3)]; X, Y, Z = [g.astype(np.float32) for g in grid(ax)]
    y, z = Y - .59, Z - .01; r = np.hypot(y, z * 1.04); t = np.arctan2(y, z); sag = .004 * np.sin(X * 21) + .006 * noise(ax, 6, 4, 2)
    cord = np.exp(-((np.abs(X) - .16) / .016) ** 2); R = .093 + sag - .016 * cord
    F = np.maximum(r - R, np.abs(X) - .305 - .010 * noise(ax, 9, 2, 2))
    coil = np.cos((r / .0165 - t / (2 * np.pi)) * 2 * np.pi); F += (np.abs(X) > .275) * np.clip(coil, 0, 1) * .009                                          # the rolled end
    F += noise(ax, 30, 8, 2) * .0016
    for s in (-1, 1): q = np.hypot(X - s * .16, (r - .079) * 1.6); F = np.minimum(F, q - .0105)                                                                # cords
    return mesh(Raw(ax, F), h, lo, hi, None, soft=.5)


def split_oak():
    """An oak struck to the root: two halves thrown open, splintered, burnt to scales."""
    a, add = maker("oak"); rng = np.random.default_rng(11)
    for s, top in ((-1, 0.), (1, .8)):
        pts = [(s * .30, -.4, 0), (s * .36, .5, .02), (s * .50, 1.25, .04), (s * .82, 2.05, .0), (s * 1.28, 2.75 + top * .3, -.08), (s * 1.75, 3.25 + top, -.22)]
        bent(add, pts, [.52, .46, .38, .29, .19, .07], .12)
        for i in range(15):                                                                    # torn fibres standing along the break
            t = rng.uniform(.8, 3.6); k = int(min(t, 4)); p = np.array(pts[k]) * (1 - (t - k)) + np.array(pts[k + 1]) * (t - k); z = rng.uniform(-.26, .26) * (1 - t / 5); l = rng.uniform(.25, 1.0)
            q = p + (-s * .16, .05, z); add(Rod(q, q + (rng.uniform(-.10, .16) * -s, l, rng.uniform(-.06, .06)), rng.uniform(.045, .085), .006), .03)
        for i, (t, z) in enumerate(((3, .8), (4, -.7))):                                       # stubs of limbs, snapped
            p = np.array(pts[t]); e = p + (s * .55, .35, z); add(Rod(p, e, .13, .085), .06)
            for k in range(3): add(Rod(e, e + (s * rng.uniform(.02, .2), rng.uniform(.05, .3), z * rng.uniform(.1, .35)), .05, .008), .02)
    for i in range(8):
        t = i / 8 * 2 * np.pi + rng.uniform(-.2, .2); r = rng.uniform(1.3, 2.05); c, s = np.cos(t), np.sin(t); w = rng.uniform(-.3, .3)
        bent(add, [(c * .35, .50, s * .35), (c * .75, .16, s * .75), (c * r * .72 - s * w * .5, -.02, s * r * .72 + c * w * .5), (c * r - s * w, -.28, s * r + c * w)], [.24, .19, .12, .05], .10)
    for y in np.linspace(.35, 1.5, 7): add(Ball((rng.uniform(-.05, .05), y, rng.uniform(-.05, .05)), (.05 + y * .16, .22, .62)), .05, True)       # the split itself, open right through
    def relief(ax, F):
        furrow = np.abs(noise(ax, 7, 21, 3, (1, .16, 1))); scale = np.abs(noise(ax, 6.5, 22, 2, (1, .75, 1)))
        return np.clip(furrow, 0, .4) * .085 - np.clip(.10 - scale, 0, .10) * .34 + noise(ax, 24, 23, 2) * .006
    return mesh(a, .030, (-2.7, -.5, -2.4), (2.7, 5.3, 2.4), relief, soft=.6)


def swing():
    """A swing: a wide worn plank on two fat old ropes, knotted under it. Seat at 0, hung 4.6 m up."""
    a, add = maker("swing"); add(Slab((0, 0, 0), (.47, .034, .155), .02), .012)
    for s in (-1, 1):
        bent(add, [(s * .37, -.05, .0), (s * .369, 1.9, 0), (s * .36, 4.62, 0)], [.036] * 3, .006); add(Ball((s * .37, -.075, 0), (.066, .050, .066)), .012); add(Rod((s * .37, -.10, 0), (s * .385, -.27, .02), .030, .044), .01)
        for k in range(4): add(Ball((s * .36, 4.50 + k * .035, 0), (.062, .024, .062)), .01)
    def relief(ax, F): X, Y, Z = grid(ax); w = np.exp(-(Y / .05) ** 2); return noise(ax, 5, 31, 3, (.25, 1, 5)) * .006 * w + .007 * np.sin(Y * 95 + np.arctan2(Z, np.abs(X) - .367)) * (1 - w) - .012 * w * np.exp(-(X / .22) ** 2 - (Z / .11) ** 2)
    return mesh(a, .0135, (-.54, -.32, -.20), (.54, 4.72, .20), relief, soft=.5)


def bottle():
    """A corked bottle, a little lopsided. Stands on 0, 27 cm."""
    a, add = maker("bottle"); add(Turned((0, 0, 0), [(0, .030), (.004, .037), (.02, .0395), (.10, .0400), (.150, .0385), (.178, .030), (.198, .0185), (.215, .0150), (.248, .0140), (.250, .0180), (.262, .0178), (.264, .0120), (.279, .0128), (.281, .009)]), .003)
    def relief(ax, F): return noise(ax, 9, 41, 2) * .0016
    return mesh(a, .0036, (-.046, -.004, -.046), (.046, .288, .046), relief, soft=.5)


def leviathan():
    """What comes up out of the sea: a back, a neck, a blunt old head, fins like torn sails. One unit is nine metres."""
    a, add = maker("leviathan"); rng = np.random.default_rng(17)
    P = [(0, -4.2, -4.6), (0, -1.6, -3.9), (0, .9, -2.8), (0, 2.5, -1.4), (0, 3.25, .2), (0, 3.45, 1.7), (0, 3.2, 3.0), (0, 2.75, 4.1)]; r = [.62, .98, 1.18, 1.12, .92, .74, .66, .60]
    bent(add, P, r, .45); add(Ball((0, 2.62, 4.75), (.60, .46, .95)), .25); add(Ball((0, 2.28, 4.9), (.50, .24, .86)), .08); add(Ball((0, 2.43, 5.35), (.70, .035, .60)), .05, True)                         # head, jaw, the line of its mouth
    for s in (-1, 1):
        add(Ball((s * .50, 2.85, 4.75), (.13, .10, .16)), .06, True); add(Ball((s * .47, 2.98, 4.70), (.16, .07, .24)), .06)
        for k in range(5): z = -.4 + k * .16; bent(add, [(s * .85, 2.5, -.5 + k * .30), (s * (1.9 + .1 * k), 2.4 - k * .22, -.9 + k * .22), (s * (3.0 - .25 * k), 1.6 - k * .45, -1.9 + k * .10)], [.17, .10, .03], .10)     # fin rays
        for u in np.linspace(.15, .95, 8): add(Ball((s * (.85 + 1.75 * u), 2.35 - .95 * u, -.55 - .6 * u), (.24, .055, .62 * (1 - .45 * u))), .12)                                                            # and the skin between
    for k in range(17):
        t = k / 16 * 6.4; i = int(min(t, 6)); q = np.array(P[i]) * (1 - (t - i)) + np.array(P[i + 1]) * (t - i); d = np.array(P[i + 1]) - np.array(P[i]); d = d / np.linalg.norm(d); up = np.array((0, d[2], -d[1])); R = r[i] * (1 - (t - i)) + r[i + 1] * (t - i)
        l = (.35 + .75 * np.sin(np.pi * min(t / 6.4 * 1.05, 1))) * rng.uniform(.65, 1.15); add(Rod(q + up * R * .85, q + up * (R + l) - d * l * .55, .16, .015), .10)                                             # a crest of broken spines
    for _ in range(46): i = rng.integers(0, 7); u = rng.uniform(); q = np.array(P[i]) * (1 - u) + np.array(P[i + 1]) * u; t = rng.uniform(-2.2, 2.2); R = r[i]; add(Ball(q + np.array((np.sin(t) * R, np.cos(t) * R * .9, 0)), tuple(rng.uniform(.05, .16, 3))), .05)    # barnacles
    def relief(ax, F): X, Y, Z = grid(ax); return np.abs(noise(ax, 1.6, 51, 4, (1, 1, .4))) * .16 + noise(ax, 6, 52, 3) * .035 - np.clip(.05 - np.abs(noise(ax, 3.2, 53, 2)), 0, .05) * .9
    return mesh(a, .058, (-3.4, -4.4, -5.4), (3.4, 5.4, 6.1), relief, soft=.6)


def drumhead():
    """A round stone slab, cracked from the middle and carved in a spiral. 5.4 m across, top at .28."""
    h = .045; lo, hi = (-2.95, -.42, -2.95), (2.95, .52, 2.95); ax = [np.arange(lo[i], hi[i] + h, h, dtype=np.float32) for i in range(3)]; X, Y, Z = grid(ax)
    r = np.hypot(X, Z); t = np.arctan2(Z, X); n = noise(ax, 1.6, 61, 3); edge = 2.68 + .10 * n + .05 * np.sin(t * 7 + 1)
    F = np.maximum(r - edge, np.abs(Y - .02) - .27 - .02 * n); F = np.where(F > -.12, F + .02 * (F + .12), F)
    turn = (r / .46 - t / (2 * np.pi)) % 1; F = F + .055 * np.exp(-((turn - .5) / .13) ** 2) * (r < 2.05) * (r > .30) * (Y > .1)                                       # the spiral, cut deep
    F = F + .05 * np.exp(-((r - 2.28) / .045) ** 2) * (Y > .1)
    for k in range(9): a = k * .72 + .3 * np.sin(k * 5.); w = np.abs(np.sin(t - a - .16 * np.sin(r * 3.1 + k) - .05 * np.sin(r * 9 + k * 2))) * r + 9 * (np.cos(t - a) < 0); F = np.maximum(F, .010 + .020 * (r / 2.7) - w)            # cracked right through
    return mesh(Raw(ax, (F + noise(ax, 7, 62, 3) * .014).astype(np.float32)), h, lo, hi, None, soft=.5)


def sky_stone():
    """A stone that stayed up: a hummocky top about 0, a rim that crumbles, a torn root of rock under it."""
    h = .072; lo, hi = (-4.0, -4.9, -3.8), (4.0, .75, 3.8); ax = [np.arange(lo[i], hi[i] + h, h, dtype=np.float32) for i in range(3)]; X, Y, Z = grid(ax)
    n = noise(ax, .75, 71, 4); m = noise(ax, 2.6, 72, 3, (1, .45, 1)); chunk = noise(ax, 1.3, 74, 2, (1, .2, 1)); down = np.clip(-Y / 4.4, 0, 1); R = 3.1 * (1 - down ** .75) + .12
    r = np.hypot(X * .95 + .5 * down, Z * 1.06 - .3 * down); flat = n[:, 60:61, :]; top = .10 + .26 * flat - .22 * np.clip(r - 2.2, 0, 1) ** 1.5 * 2                                           # low hummocks, sinking to the rim
    bite = .55 * np.clip(chunk, 0, 1) + .35 * np.clip(np.abs(m) - .15, 0, 1); F = np.maximum((r - R + bite * np.clip(1.6 + Y, 0, 1)) * .75, (Y - top) * .8); F = F + n * .55 * np.clip(-Y * 2, 0, 1) + np.abs(m) * .30 * np.clip(-Y * 2, 0, 1)
    F = F + .06 * np.abs(((Y + n * .5) * 1.7) % 1 - .5) * np.clip(-Y * 3, 0, 1)
    return about(mesh(Raw(ax, (F + noise(ax, 7, 73, 2) * .025).astype(np.float32)), h, lo, hi, None, soft=.5))


def about(m): V, N, I, cav = m; flip = np.array((1, 1, -1)); return V * flip, N * flip, I[:, ::-1], cav      # drawn facing -Z, as the game has it, not f


BPATH = [(0, -13.5), (0, -7.5), (.9, -3.5), (-.5, .8), (-.2, 5.4)]
def barrow():
    """A long barrow: turf mound, a front of standing stones, a bent passage walled with slabs, a chamber at the end."""
    h = .095; lo, hi = (-7.3, -1.5, -11.0), (7.3, 5.0, 12.4); ax = [np.arange(lo[i], hi[i] + h, h, dtype=np.float32) for i in range(3)]; X, Y, Z = [g.astype(np.float32) for g in grid(ax)]
    n = noise(ax, .35, 81, 3).astype(np.float32); n2 = noise(ax, 2.2, 82, 3).astype(np.float32)
    q = np.hypot(X / 6.6, (Z - .6) / 11.2); H = 4.3 * np.sqrt(np.clip(1 - q ** 2.4, 0, 1)) - 5 * np.clip(q - 1, 0, 1) - .05; F = np.maximum((Y - H - .28 * n) * .62, -1.25 - Y); F = np.maximum(F, -8.9 - Z)
    best = np.full(X[:, :1, :].shape, 99., np.float32); along = np.zeros_like(best); x, z = X[:, :1, :], Z[:, :1, :]; s0 = 0.
    for (ax0, az0), (bx, bz) in zip(BPATH[:-1], BPATH[1:]):
        L = np.hypot(bx - ax0, bz - az0); t = np.clip(((x - ax0) * (bx - ax0) + (z - az0) * (bz - az0)) / L ** 2, 0, 1); d = np.hypot(x - ax0 - (bx - ax0) * t, z - az0 - (bz - az0) * t); along = np.where(d < best, s0 + t * L, along); best = np.minimum(best, d); s0 += L
    row = along / 1.05 + .37 * (x > np.interp(z, [p[1] for p in BPATH], [p[0] for p in BPATH])); k = np.floor(row); u = row - k; slab = .11 * np.sin(k * 5.1) + .30 * np.exp(-((np.abs(u - .5) - .5) / .085) ** 2) + .05 * np.sin(k * 3.3) * (u - .5)                         # one upright beside the next, dark gaps between
    wide = 1.16 + slab + .05 * n2; cd = np.hypot(x + .2, z - 5.6); wide = np.maximum(wide, 0); cap = np.floor(along / 1.5); tall = 2.42 + .10 * np.sin(cap * 3.7) - .06 * n2 + .26 * np.exp(-((np.abs(along / 1.5 - cap - .5) - .5) / .06) ** 2)
    room = np.maximum(best - wide, Y - tall); cu = (np.arctan2(z - 5.6, x + .2) / 6.2832 * 11) % 1; chamber = np.maximum(cd - 2.15 - .28 * np.exp(-((np.abs(cu - .5) - .5) / .085) ** 2) - .08 * np.sin(np.floor(np.arctan2(z - 5.6, x + .2) / 6.2832 * 11) * 4.) - .04 * n2, Y - 3.15 + .32 * np.floor(np.clip(cd - .6, 0, 1.6) / .4))                          # the chamber's roof steps in, ring by ring
    F = np.maximum(F, -np.maximum(np.minimum(room, chamber), .10 + .04 * n2 - Y))
    p = np.stack([X, Y, Z], -1)
    def put(F, c, half, turn, lean, r=.09):
        m = max(half) + .4; sl = tuple(slice(max(np.searchsorted(ax[i], c[i] - m), 0), np.searchsorted(ax[i], c[i] + m)) for i in range(3)); v = p[sl] - np.array(c, np.float32); ca, sa = np.cos(turn), np.sin(turn); vx = v[..., 0] * ca - v[..., 2] * sa; vz = v[..., 0] * sa + v[..., 2] * ca; vx = vx + lean * v[..., 1]
        a = np.abs(np.stack([vx, v[..., 1], vz], -1)) - (np.array(half) - r); taper = np.clip(v[..., 1] / half[1], -1, 1) * .10; a[..., 0] += taper; a[..., 2] += taper * .5; d = np.linalg.norm(np.maximum(a, 0), axis=-1) + np.minimum(a.max(-1), 0) - r + n2[sl] * .07 + n[sl] * .10; F[sl] = np.minimum(F[sl], d); return F
    for s in (-1, 1):
        F = put(F, (s * 1.62, 1.05, -9.15), (.46, 1.95, .42), s * .15, s * .03)
        for i, (xx, hh) in enumerate(((2.65, 1.28), (3.62, 1.02), (4.55, .74), (5.4, .46))): F = put(F, (s * xx, hh * .8 - .4, -9.0 + .10 * i ** 2), (.44, hh + .4, .28), s * (.14 + .1 * i), s * .05 * (1 - 2 * (i % 2)))
    F = put(F, (.05, 3.02, -9.12), (2.15, .36, .52), .03, 0)
    return about(mesh(Raw(ax, (F + noise(ax, 5.5, 83, 2) * .018).astype(np.float32)), h, lo, hi, None, soft=.5))


def tortoise():
    """The shell and under-shell of a tortoise the size of a cottage. Facing -f, feet at 0, back at 3.6."""
    h = .062; lo, hi = (-3.3, .55, -4.05), (3.3, 4.05, 4.05); ax = [np.arange(lo[i], hi[i] + h, h, dtype=np.float32) for i in range(3)]; X, Y, Z = grid(ax); n = noise(ax, .6, 91, 3)
    q = np.hypot(X / 2.95, Z / 3.65); top = 1.2 + 2.40 * np.clip(1 - q ** 2.8, 0, 1) ** .62; F = np.maximum((Y - top) * .55, (np.hypot(X / 2.95, Z / 3.65) - 1) * 2.4); F = np.maximum(F, -(Y - .98 - .30 * q ** 2) * .8)
    C = [(0, z) for z in (-2.35, -.95, .45, 1.8, 2.95)] + [(s * 1.42, z) for s in (-1, 1) for z in (-1.75, -.25, 1.25, 2.4)] + [(np.cos(a) * 2.75, np.sin(a) * 3.4) for a in np.linspace(0, 2 * np.pi, 23)[:-1]]
    D = np.stack([np.hypot((X - c[0]) * 1.0, (Z - c[1]) * 1.0) for c in C]); D.sort(axis=0); gap = D[1] - D[0]                                                       # the plates of its back
    up = Y > 1.25; F = F + np.where(up, .17 * np.exp(-(gap / .13) ** 2) - .10 * np.clip(1 - D[0] / .8, 0, 1) + .020 * np.sin(D[0] * 26) * np.clip(gap * 2, 0, 1), 0)      # grooves between, growth rings on each
    rim = np.arctan2(Z / 3.65, X / 2.95); F = F - .10 * np.abs(np.sin(rim * 11)) * np.exp(-((q - .98) / .09) ** 2) * (Y < 1.7)
    F = np.minimum(F, np.maximum(np.maximum(np.hypot(X / 2.55, Z / 3.3) - 1, 0) * 2.4, np.abs(Y - 1.02) - .22 - .05 * n))
    return about(mesh(Raw(ax, (F + n * .06 + noise(ax, 5, 92, 3) * .022).astype(np.float32)), h, lo, hi, None, soft=.5))


def tortoise_leg():
    """One leg, elephant-thick, folds at the knee, nails. Foot at 0, toes to -f."""
    a, add = maker("tleg"); bent(add, [(0, 1.72, .12), (0, 1.25, .02), (0, .75, -.10), (0, .26, -.12)], [.44, .50, .47, .50], .16); add(Ball((0, .16, -.16), (.58, .20, .60)), .12)
    for k in range(4): t = (k - 1.5) * .42; add(Ball((np.sin(t) * .56, .12, -.20 - np.cos(t) * .54), (.13, .11, .19)), .03)
    def relief(ax, F): X, Y, Z = grid(ax); return noise(ax, 3.2, 95, 3, (1, 1.7, 1)) * .06 + .022 * np.sin(Y * 15 + 2.4 * np.sin(np.arctan2(Z, X) * 2)) * (Y > .3) + np.abs(noise(ax, 7, 96, 2)) * .035
    return about(mesh(a, .042, (-.95, -.10, -1.05), (.95, 2.75, .95), relief, soft=.5))


def tortoise_head():
    """Neck and head, from the neck's root at 0 out along -f. An old, kind, blunt face."""
    a, add = maker("thead"); bent(add, [(0, -.05, .7), (0, .05, -.2), (0, .30, -.85), (0, .48, -1.30)], [.64, .55, .44, .42], .2)
    add(Ball((0, .56, -1.62), (.47, .42, .60)), .16); add(Ball((0, .46, -2.02), (.34, .28, .34)), .14); add(Ball((0, .24, -1.80), (.33, .15, .48)), .08)                    # skull, beak, jaw
    add(Ball((0, .335, -2.10), (.44, .018, .52)), .03, True)                                                                                          # the mouth, a little pleased with itself
    for s in (-1, 1): add(Ball((s * .43, .60, -1.63), (.105, .085, .125)), .03, True); add(Ball((s * .40, .71, -1.62), (.11, .05, .19)), .05); add(Ball((s * .405, .50, -1.62), (.09, .035, .16)), .04); add(Ball((s * .10, .56, -2.36), (.03, .03, .05)), .02, True)
    def relief(ax, F): X, Y, Z = grid(ax); neck = np.clip((Z + 1.35) * 2, 0, 1); return noise(ax, 3.5, 97, 3) * .035 + neck * (.030 * np.sin(Z * 24 + 2.2 * np.sin(np.arctan2(Y, X) * 2)) + np.abs(noise(ax, 5, 98, 2, (1, 1, .35))) * .06) + np.abs(noise(ax, 9, 99, 2)) * .022
    return about(mesh(a, .036, (-.95, -.95, -2.62), (.95, 1.15, 1.0), relief, soft=.5))


def ninepin():
    """A ninepin taller than a man, turned from one trunk and hit a great many times. Stands on 0, 2.3 m."""
    a, add = maker("ninepin"); add(Turned((0, 0, 0), [(0, .20), (.03, .235), (.35, .295), (.75, .315), (1.05, .285), (1.35, .195), (1.55, .135), (1.62, .150), (1.68, .150), (1.75, .130), (1.88, .185), (2.04, .215), (2.18, .180), (2.27, .085), (2.30, .02)]), .02)
    rng = np.random.default_rng(7)
    for _ in range(22): t, y = rng.uniform(0, 6.28), rng.uniform(.15, 1.25); r = .34; add(Ball((np.cos(t) * r, y, np.sin(t) * r), (rng.uniform(.03, .10), rng.uniform(.03, .11), rng.uniform(.03, .10))), .02, True)       # dents
    def relief(ax, F): X, Y, Z = grid(ax); t = np.arctan2(Z, X); return noise(ax, 6, 101, 3, (1, .10, 1)) * .012 + .012 * np.exp(-((Y - .95) / .012) ** 2) + .012 * np.exp(-((Y - 1.02) / .012) ** 2) + np.clip(.012 - np.abs(np.sin(t - 1 - .1 * np.sin(Y * 4))) * .28, 0, .012) * 2.2
    return mesh(a, .021, (-.36, -.03, -.36), (.36, 2.34, .36), relief, soft=.5)


def bowl():
    """The ball: stone, not quite round, three holes for fingers nobody has. Radius .78."""
    a, add = maker("bowl"); add(Ball((0, 0, 0), (.78, .78, .78)), .01)
    for c in ((.14, .72, .05), (-.14, .72, .05), (0, .70, -.24)): v = np.array(c); add(Rod(tuple(v * .72), tuple(v * 1.2), .085), .03, True)
    def relief(ax, F): return noise(ax, 2.2, 111, 4) * .028 + np.clip(.03 - np.abs(noise(ax, 1.5, 112, 2)), 0, .03) * .7
    return mesh(a, .030, (-.86, -.86, -.86), (.86, .86, .86), relief, soft=.5)


ALL = {"drumhead": (drumhead, 16000, 200), "sky_stone": (sky_stone, 16000, 420), "barrow": (barrow, 60000, 3200), "tortoise": (tortoise, 34000, 700), "tortoise_leg": (tortoise_leg, 7000, 60), "tortoise_head": (tortoise_head, 14000, 100), "ninepin": (ninepin, 5200, 60), "bowl": (bowl, 7000, 60), "swing": (swing, 7000, 40), "bottle": (bottle, 1400, 40), "leviathan": (leviathan, 36000, 200), "split_oak": (split_oak, 26000, 900), "pack": (pack, 7000, 40), "bedroll": (bedroll, 4500, 40), "ship": (ship, 90000, 14000), "mast": (mast, 9000, 300), "bell": (bell, 5000, 60), "boot_tall": (lambda: boot(True), 3200, 40), "boot_low": (lambda: boot(False), 2600, 40),
       "lantern": (lantern, 4500, 40)}
