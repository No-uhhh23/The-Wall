"""The giants before the other gates beyond, one to a land, none like another (gate_sights.gd OWN).
Two units tall or so, x right, y up, f forward. Baked with bake_monuments.sh --wonders NAME.
"""
from weeper import *


def forge_king(h=.0085):
    """Stonehorn: a ram-headed smith king, sitting. His ribs are the bars of a furnace; his hand lies on a hammer as tall as he sits."""
    a = Animal("forge_king"); add = lambda s, k=.04, cut=False: a.add("b", s, k, mirror=False, cut=cut)
    V = lambda s, x, y, f: A((s * x, y, f))
    add(Loft([(0, .52, -.06, .27, .17, .17), (0, .74, -.06, .235, .16, .16), (0, .98, -.05, .285, .19, .19), (0, 1.18, -.04, .345, .20, .20), (0, 1.32, -.05, .27, .15, .15)]), .06)      # trunk
    for s in (-1, 1):
        add(Ball(V(s, .355, 1.285, -.02), (.140, .125, .135)), .06)                                    # shoulders like boulders
        add(Ball(V(s, .150, 1.215, .10), (.150, .085, .085)), .035)                                    # breast, over the furnace's mouth
        add(Loft([(*V(s, .13, .58, .00), .150, .140, .140), (*V(s, .22, .64, .26), .125, .115, .115), (*V(s, .285, .66, .47), .098, .100, .090)]), .05)
        add(Ball(V(s, .290, .665, .515), (.094, .090, .070)), .03)                                     # knees
        add(Loft([(*V(s, .290, .62, .49), .085, .085, .090), (*V(s, .300, .42, .455), .100, .10, .105), (*V(s, .295, .20, .48), .066, .07, .070), (*V(s, .295, .06, .50), .085, .08, .095)]), .03)
        for k in range(3): add(Ball(V(s, .295, .52 - k * .13, .535 - k * .012), (.080 - k * .006, .075, .050)), .010)      # greaves, plate over plate
        add(Loft([(*V(s, .295, .035, .46), .092, .055, .10), (*V(s, .305, .030, .62), .098, .048, .08), (*V(s, .310, .020, .74), .075, .034, .05)]), .03)
    # The furnace: a hole through his breast, and the ribs that cross it.
    add(Ball((0, .985, .155), (.180, .205, .170)), .020, True)
    for s in (-1, 1):
        for k in range(4):
            y = 1.125 - k * .088
            p = [V(s, .205, y + .035, .060), V(s, .165, y + .012, .150), V(s, .090, y - .012, .190), V(s, .018, y - .030, .188)]
            for i in range(3): add(Rod(p[i], p[i + 1], .0230 - i * .0025, .0205 - i * .0025), .006)
    add(Loft([(0, 1.18, .160, .036, .03, .026), (0, .97, .192, .024, .03, .018), (0, .80, .170, .034, .03, .022)]), .010)
    # Right arm: down to the hammer's end. Left arm: over his knee, the hand hanging, tired.
    S, E, W = V(1, .39, 1.27, .0), V(1, .565, 1.005, .105), V(1, .455, 1.065, .400)
    S2, E2, W2 = V(-1, .39, 1.27, .0), V(-1, .520, .930, .175), V(-1, .330, .775, .500)
    for p, e, w in ((S, E, W), (S2, E2, W2)):
        m = (p + e) / 2; d = (w - e) / np.linalg.norm(w - e)
        add(Rod(p, e, .102, .078), .03); add(Ball(m + A((0, .0, .035)), (.092, .105, .080)), .03)
        add(Loft([(*(e - d * .02), .084, .084, .084), (*(e + (w - e) * .30), .092, .088, .088), (*(e + (w - e) * .72), .064, .062, .062), (*w, .052, .050, .050)]), .02)
        for t in (.34, .60, .84): add(Rod(e + (w - e) * t - d * .020, e + (w - e) * t + d * .020, .098 - t * .036), .006)      # iron bands
    add(Ball(W + A((0, .005, .055)), (.076, .044, .074)), .015)
    for i in range(4):
        o = W + A((-.052 + i * .035, .018, .105)); m = o + A((0, .004, .040)); add(Rod(o, m, .0215, .020), .008); add(Rod(m, m + A((0, -.066, .012)), .0200, .0165), .004); add(Ball(m, (.0225,) * 3), .003)
    add(Rod(W + A((-.066, .0, .045)), W + A((-.092, -.060, .085)), .0225, .018), .008)
    add(Loft([(*W2, .052, .045, .045), (*(W2 + A((.020, -.030, .080))), .070, .040, .045), (*(W2 + A((.030, -.075, .120))), .062, .038, .035)]), .015)
    for i in range(4):
        o = W2 + A((-.030 + i * .036, -.090, .128)); m = o + A((.004, -.062, .012)); add(Rod(o, m, .0215, .019), .008); add(Rod(m, m + A((.004, -.052, -.020)), .0190, .0150), .004); add(Ball(m, (.0215,) * 3), .003)
    # The hammer stands on its head.
    hx, hf = .470, .470
    add(Rod((hx, .20, hf), (hx, 1.050, hf), .030, .027), .004); add(Ball((hx, 1.055, hf), (.050, .032, .050)), .004)
    for y in (.46, .52, .80, .86): add(Rod((hx, y, hf), (hx, y + .022, hf), .037), .003)
    # Neck and mantle: heavy hair laid over the shoulders.
    add(Loft([(0, 1.28, -.06, .20, .13, .13), (0, 1.44, .0, .145, .125, .125), (0, 1.56, .055, .112, .11, .11)]), .05)
    rng = np.random.default_rng(5)
    for k in range(120):
        th = -2.6 + 5.2 * ((k * .618) % 1); r = .16 + .16 * ((k * .382) % 1); y = 1.44 - r * .55
        if abs(th) < .42: continue
        b = A((np.sin(th) * r * 1.35, y, np.cos(th) * r * .72 - .03)); d = A((np.sin(th) * .75, -1.0, np.cos(th) * .42)); d /= np.linalg.norm(d); ln = rng.uniform(.13, .24)
        add(Loft([(*b, .032, .028, .028), (*(b + d * ln * .55 + A((np.sin(th), .0, np.cos(th))) * .026), .026, .022, .022), (*(b + d * ln + A((np.sin(th), .0, np.cos(th))) * .012), .005, .005, .005)]), .007)
    # The ram's head, chin sunk toward his breast.
    add(Ball((0, 1.605, .085), (.112, .112, .125)), .04)
    add(Loft([(0, 1.625, .120, .104, .092, .090), (0, 1.590, .215, .090, .080, .074), (0, 1.520, .310, .078, .064, .062), (0, 1.455, .372, .070, .050, .050), (0, 1.425, .392, .056, .038, .034)]), .025)
    add(Loft([(0, 1.530, .140, .076, .055, .06), (0, 1.450, .245, .060, .038, .045), (0, 1.388, .328, .046, .024, .028)]), .016)      # lower jaw
    for s in (-1, 1):
        add(Loft([(*V(s, .030, 1.690, .185), .026, .022, .024), (*V(s, .072, 1.665, .200), .026, .020, .022), (*V(s, .102, 1.625, .150), .018, .018, .020)]), .012)      # brow
        add(Ball(V(s, .088, 1.622, .226), (.030, .026, .034)), .007, True); add(Ball(V(s, .070, 1.618, .208), (.019, .017, .019)), .003)
        add(Ball(V(s, .062, 1.555, .225), (.026, .034, .046)), .015)                                   # cheekbone
        add(Ball(V(s, .034, 1.446, .418), (.015, .021, .016)), .005, True)                             # nostril
        add(Loft([(*V(s, .100, 1.610, .040), .024, .02, .024), (*V(s, .185, 1.560, .045), .036, .018, .03), (*V(s, .255, 1.500, .060), .006, .006, .008)]), .010)      # ear
        # Horn: out, back, down and forward again round the ear, ringed all the way.
        q = []
        for i in range(47):
            t = i / 46; th = 1.75 - t * 6.9; r = .200 * (1 - t * .52)
            q.append(V(s, .085 + .20 * t ** .8 + .045 * np.sin(t * 3.1), 1.600 + r * np.sin(th) + .015 * t, -.015 + r * np.cos(th) + .045 * t))
        for i in range(46):
            t = i / 46; add(Rod(q[i], q[i + 1], (.074 * (1 - t) ** .62 + .010) * (1.07 if i % 2 else .95)), .006)
    for k in range(7):                                                                                 # a smith's crown, spikes of iron
        th = (k - 3) * .36; b = A((np.sin(th) * .080, 1.690 - .010 * abs(k - 3), .085 + np.cos(th) * .070)); add(Rod(b, b + A((np.sin(th) * .028, (.13, .085, .15, .19, .10, .15, .07)[k], .012)), .0150, .0055), .005)
        th2 = th + .36
        if k < 6: add(Rod(b, A((np.sin(th2) * .080, 1.690 - .010 * abs(k - 2), .085 + np.cos(th2) * .070)), .0160), .005)
    for k in range(7):                                                                                 # beard, in locks
        x = (k - 3) * .017; ln = (.10, .17, .14, .21, .16, .18, .09)[k]
        add(Loft([(x, 1.415, .285 + .01 * (k % 2), .018, .018, .018), (x * 1.5, 1.415 - ln * .5, .270, .016, .016, .016), (x * 1.3, 1.415 - ln, .245, .004, .004, .004)]), .007)
    # Apron: hide, slung from his belt over both thighs and hanging between them.
    add(Loft([(0, .70, .130, .20, .035, .05), (0, .665, .34, .19, .028, .10), (0, .58, .500, .165, .06, .028), (0, .36, .515, .150, .06, .022), (0, .12, .500, .165, .06, .020)]), .030)
    def relief(ax, F):
        X, Y, Z = grid(ax); n = noise(ax, 2.2, 41, 3); fine = noise(ax, 7., 47, 2)
        def box(c, b, rr=.012, tilt=0.):
            x, y, z = X - c[0], Y - c[1], Z - c[2]
            if tilt: x, y = x * np.cos(tilt) - y * np.sin(tilt), x * np.sin(tilt) + y * np.cos(tilt)
            q = [np.abs(x) - b[0], np.abs(y) - b[1], np.abs(z) - b[2]]
            return np.sqrt(sum(np.maximum(v + rr, 0) ** 2 for v in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]) + rr, 0) - rr
        horn = ss(.115, .15, np.abs(X)) * ss(1.36, 1.42, Y); head = np.maximum(ss(1.44, 1.52, Y), ss(1.36, 1.42, Y) * ss(.17, .22, Z))
        hide = ss(.19, .15, np.abs(X)) * ss(.72, .66, Y) * ss(.40, .46, Z)
        folds = (np.abs(np.sin(X * 34 + n * 1.6)) ** .6 - .6) * .022 * hide
        skin = noise(ax, 4.0, 51, 3) * .012 * (1 - head)
        G = F - folds + skin - (np.abs(np.sin(Y * 95 + n * 5)) - .5) * .0025 * head * (1 - horn)
        # Horns ringed like a ram's; the rest of him is plates of iron, beaten to shape and riveted.
        ring = np.abs(np.sin(np.arctan2(Y - 1.600, Z + .015) * 15 + n * .8)) ** .6
        G = G - (ring - .55) * .016 * horn
        body = (1 - horn) * (1 - head) * (1 - hide)
        a_, b_ = Y * 9.0 + n * .9 + X * 1.2, np.arctan2(np.abs(X) - .16, Z + .02) * 3.0 + n * .7
        ra, rb = np.abs(a_ - np.round(a_)) / 9.0, np.abs(b_ - np.round(b_)) / 9.0
        G = G + (np.clip(.0075 - ra, 0, .0075) + np.clip(.0060 - rb, 0, .0060) * .8) * 1.5 * body
        G = G - .006 * np.sin(np.pi * np.clip(ra * 9.0, 0, .5) * 1.0) * body                               # each plate a little hollow at its rim
        rv = np.hypot(np.minimum(np.abs(ra - .018), 1.), (b_ * 5 - np.round(b_ * 5)) / 45.0)
        G = G - np.clip(.0085 - rv, 0, .0085) * .9 * body
        # The hammer's head: a block with bevelled faces, cracked, a band round it.
        hm = box((hx, .175, hf), (.150, .165, .275), .022); hm = np.maximum(hm, (np.abs(X - hx) + np.abs(Y - .175) * .9) - .245)
        hm = np.minimum(hm, box((hx, .175, hf), (.162, .177, .060), .010)); hm = np.maximum(hm, -(np.abs(np.abs(Z - hf) - .200) - .008 + (np.maximum(np.abs(X - hx) - .132, np.abs(Y - .175) - .146) < 0) * .1))
        G = np.minimum(G, hm)
        # His seat: an anvil hewn out of the hill, steps before it, a back of broken slabs.
        seat = np.minimum(box((0, .435, -.11), (.44, .105, .26)), box((0, .22, -.13), (.27, .16, .20), .05))
        seat = np.minimum(seat, box((0, .03, .06), (.62, .10, .56), .02)); seat = np.minimum(seat, box((0, -.09, .16), (.82, .08, .78), .02))
        for x, top, w, z, t in ((-.36, 1.02, .085, -.36, .05), (-.18, 1.34, .092, -.38, .0), (.02, 1.18, .098, -.375, -.02), (.21, 1.42, .088, -.385, .02), (.39, .86, .085, -.36, -.07)):
            seat = np.minimum(seat, box((x, top / 2, z), (w, top / 2, .055), .012, t) + np.maximum(0, Y - top + .10 + noise(ax, 5, 91, 2) * .12) * .7)
        seat = seat + n * .010 + np.clip(noise(ax, 3.6, 57, 2) - .35, 0, .3) * .09
        G = np.minimum(G, seat)
        beds = noise(ax, 1.3, 63, 2, (.4, 6, .4)) * .006 * (1 - head * .7)
        crack = np.clip(.042 - np.abs(noise(ax, 2.1, 71, 3)), 0, .042) * .40 * (1 - head * .8)
        chip = np.clip(noise(ax, 4.4, 77, 2) - .50, 0, .25) * .10 * (1 - head)
        return G + beds + crack + chip + fine * .0016 - F
    return mesh(a, h, (-.86, -.18, -.52), (.86, 1.98, .96), relief, soft=.45)


def crag(seed, h=.034):
    """A block come down from a cliff: broken along flat faces, its edges chipped, cracks running in. Radius about one."""
    rng = np.random.default_rng(seed); ax = [np.arange(-1.3, 1.3 + h, h)] * 3
    X, Y, Z = grid(ax); F = np.full(X.shape, -9.); n = noise(ax, 1.6, seed, 3); fine = noise(ax, 6., seed + 1, 2)
    for i in range(13):
        d = rng.normal(size=3) * (1., .8, 1.); d /= np.linalg.norm(d); r = rng.uniform(.62, .98) * (.72 if abs(d[1]) > .6 else 1.)
        F = np.maximum(F, X * d[0] + Y * d[1] + Z * d[2] - r + n * .05)
    t = rng.normal(size=3) * (1., .3, 1.); t /= np.linalg.norm(t); q = X * t[0] + Y * t[1] + Z * t[2]
    F = F + np.clip(.05 - np.abs(q * .7 + n * .16 - .1), 0, .05) * 2.4                                    # split nearly through
    F = F + np.clip(.035 - np.abs(noise(ax, 1.5, seed + 3, 3)), 0, .035) * 1.6 + np.maximum(np.abs(np.sin((Y + X * .25) * 11 + n * 5)) - .80, 0) * .10 + fine * .016
    F = F + np.clip(noise(ax, 3.0, seed + 5, 2) - .35, 0, .3) * .30
    F = nd.gaussian_filter(F, .5); V, I = nets(F)
    G = [nd.sobel(F, i) for i in range(3)]; N = np.stack([nd.map_coordinates(g, V.T, order=1) for g in G], 1); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    P = V * h - 1.3; blur = nd.gaussian_filter(F, 3.0); cav = np.clip(.62 + (nd.map_coordinates(F, V.T, order=1) - nd.map_coordinates(blur, V.T, order=1)) * -4.5, 0, 1)
    return P, N, I, cav


ALL.update({"crag%d" % k: ((lambda k: lambda: crag(31 + k * 7))(k), 6000, 160) for k in range(3)})
ALL.update({"forge_king": (forge_king, 95000, 5200)})
