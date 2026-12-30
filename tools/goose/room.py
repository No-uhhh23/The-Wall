"""The inside of the Grey Goose, middle of the floor at the origin, +Z out of the
front door: a fletcher's hall open to its rafters. The whole back stands open over a
sill to shoot from (the lane behind it: goose_yard.gd). Wenna's counter and the green
wall of bows right; hearth, steam box and tiller left; feathers under the back window;
a carved goose flying overhead, and over the sill a bow whose string still glows."""
from bowyer import *
OAK = OAK * 1.32                     # a light hall: limewood, ash and elm

FL, HX, HZ, W, D = FLOOR, 4.5, 4.75, 4.14, 4.39
WINDOWS = [('front', -2.25), ('front', 2.25), ('left', -3.167), ('left', 3.167)]
WY, WW, WH = 1.976, .95, 1.25
OW, O0, O1 = 2.35, .98, 3.05         # the open back: half its width, sill, head
TOP, EAVES = 6.35, 3.72
R = Room(W, D, 331, FL - .07, TOP, bulge=.012, cove=0)
HEARTH = -.234                       # under the house's chimney
CNT = (2.10, -.05, 2.9, .62, 1.0)    # the counter: middle x, z, length, depth, height
TIES = (-2.35, 2.35)
STONES = [A(.51, .475, .42), A(.47, .445, .40), A(.54, .50, .44), A(.48, .445, .39), A(.45, .43, .395)]


def roofline(x):
    """The underside of the house's own roof there (TownMesh.gable_roof), less its thickness."""
    t = np.clip(1 - np.abs(x) / 5.1, 0, 1); return np.minimum(3.24 + 6.88 * (t * t * .35 + t * .65) - .46, TOP)
def holes(s): return [(u - WW / 2 - .10, u + WW / 2 + .10, WY - WH / 2 - .10, WY + WH / 2 + .10) for q, u in WINDOWS if q == s] + ([(-DW / 2 - .02, DW / 2 + .02, FL, DH + .02)] if s == 'front' else [(-OW - .05, OW + .05, O0 - .06, O1 + .06)] if s == 'back' else [])
def grime(V):
    V = A(V).reshape(-1, 3); fire = np.exp(-(((V - [-3.8, 1.9, HEARTH]) / [.9, .9, .6]) ** 2).sum(1)); return np.clip((1 - .55 * fire - .45 * np.clip(.45 - V[:, 1], 0, .45) - .10 * np.clip((V[:, 1] - 3.6) / 2.6, 0, 1)) * (1 + .05 * noise3(V, 55, 1.3)), .25, 1)[:, None]


# ------------------------------------------------------------------ the hall

def footing(k, s, y1, hs, seed):
    """Low walls of cut stone, two courses and a bit, under the limewash."""
    g = np.random.default_rng(seed); L = D if s == 'left' or s == 'right' else W; y = FL; o = R.inward(s)
    while y < y1 - .05:
        h = min(g.uniform(.24, .36), y1 - y); h = y1 - y if y1 - y - h < .12 else h; u = -L + .02 - g.uniform(0, .4); spans = [(-L + .02, L - .02)]
        for a, b, c, d in hs:
            if y + h > c + .02 and y < d - .02: spans = [q for t in spans for q in ((t[0], min(t[1], a)), (max(t[0], b), t[1])) if q[1] - q[0] > .04]
        while u < L:
            l = g.uniform(.34, .85); lo, hi = u, u + l; u += l
            for a, b in spans:
                p, q = max(lo, a), min(hi, b)
                if q - p < .035: continue
                c = R.pt(s, (p + q) / 2, y + h / 2, .012); size = (q - p - .008, h - .008, .09) if s in ('front', 'back') else (.09, h - .008, q - p - .008); k.block(c, size, 'cutstone', along=0 if s in ('front', 'back') else 2, r=.018, cross=3, step=.18, back=True, tint=STONES[int(g.integers(5))] * g.uniform(.95, 1.08) * grime(c)[0])
        y += h


def shell(k):
    def lime(V):
        V = A(V).reshape(-1, 3); n = noise3(V, 91, 1.1)[:, None]; m = noise3(V, 92, 3.1)[:, None]; return np.clip(LIME * (1 + .08 * n + .06 * m) * grime(V) * np.where(V[:, 1:2] < .66, .55, 1), 0, 1)
    TB = OAK * .62
    for i, s in enumerate(('front', 'back', 'left', 'right')):
        gable = s in ('front', 'back'); L = W if gable else D; H = holes(s); o = R.inward(s); R.wall(k, s, H, 'plaster', lime, step=.22, top=roofline if gable else (lambda u: np.full_like(u, EAVES))); footing(k, s, .66, H, 500 + i)
        cuts = sorted((a, b) for a, b, c, d in H if c < .72 < d); u = -L                        # the sill beam on the stones, posts, a plate, and struts bent like bows
        for a, b in cuts + [(L, L)]:
            if a - u > .1: q = R.pt(s, [u, a], [.72, .72], .035); k.board(q[0], q[1], .16, .12, 'oldwood', up=o, wear=2.2, tint=TB, cross=2)
            u = b
        posts = {'front': (-3.98, -3.05, -1.25, 1.25, 3.05, 3.98), 'back': (-3.98, -2.62, 2.62, 3.98), 'left': (-4.22, -2.35, -1.15, .75, 2.35, 4.22), 'right': (-4.22, -3.0, 2.1, 4.22)}[s]
        for p in posts: q = R.pt(s, [p, p + k.u(-.02, .02)], [.80, EAVES - .05], .03); k.board(q[0], q[1], k.u(.15, .19), .10, 'oldwood', up=o, wear=2.2, tint=TB * k.u(.92, 1.1), cross=2)
        q = R.pt(s, [-L, L], [EAVES - .08] * 2, .05); k.board(q[0], q[1], .22, .14, 'oldwood', up=o, wear=2.4, tint=TB * .95, cross=2)
        if gable:
            for x in ((-2.35, 0, 2.35) if s == 'front' else (-2.45, 2.45)): q = R.pt(s, [x, x * .97], [EAVES, float(roofline(x)) - .05], .03); k.board(q[0], q[1], .16, .09, 'oldwood', up=o, wear=2.2, tint=TB, cross=2)
            for sx in (-1, 1): q = R.pt(s, sx * A(3.75, 3.0, 2.2), A(3.80, 4.45, float(roofline(2.2)) - .5), .03); k.sweep(spline(q, 14), A([(-.06, -.03), (.06, -.03), (.06, .04), (-.06, .04)]), 'oldwood', o, TB, crease=40.)
    floor(k); roof(k)
    for i, (s, u) in enumerate(WINDOWS):
        c = {'front': (u, WY, HZ), 'left': (-HX, WY, u)}[s]
        with k.at(c, yaw=R.yaw(s)): glazing(k, i); k.lamp((0, 0, .06), (1, 1, 1), WW * WH, kind='sky:%s:%.2f:%.2f' % (s, WW - .1, WH - .1))
    with k.at((0, 0, HZ), yaw=180):                                              # the doorway
        for sx in (-1, 1): k.board((sx * (DW / 2 + .06), FL, .20), (sx * (DW / 2 + .05), DH, .20), .16, .42, 'oldwood', up=(0, 0, 1), wear=2., tint=TB * 1.15, cross=3)
        x = np.linspace(-1.35, 1.35, 21); C = np.c_[x, DH + .16 + .22 * (1 - (x / 1.35) ** 2) + .10 * np.clip((np.abs(x) - 1.0) / .35, 0, 1) ** 2, x * 0 + .33]; w = .17 * (1 - .55 * (np.abs(x) / 1.35) ** 2); k.sweep(C, np.stack([A([(-a, -.09), (a, -.09), (a, .07), (a * .7, .10), (-a * .7, .10), (-a, .07)]) for a in w]), 'oldwood', (0, 0, 1), OAK * .8, crease=40.)      # a lintel shaped like a bow
        k.tube([(-1.30, DH + .28, .45), (1.30, DH + .28, .45)], .006, 'linen', 6, n=3, tint=BONE); k.board((-DW / 2 - .1, DH + .05, .20), (DW / 2 + .1, DH + .05, .20), .12, .40, 'oldwood', up=(0, 0, 1), tint=TB)
        k.block((0, FL - .02, .16), (DW, .06, .42), 'cutstone', tint=(.44, .42, .40), r=.012, cross=3); k.lamp((0, 1.35, .10), (1, 1, 1), DW * 2.4, kind='sky:front:%.2f:2.50' % (DW - .1))
    k.lamp((0, (O0 + O1) / 2, -HZ + .06), (1, 1, 1), OW * 2 * (O1 - O0) * .62, kind='sky:back:%.2f:%.2f' % (2 * OW - .1, O1 - O0 - .1))


def glazing(k, i):
    """Small panes set cornerwise in lead, a green one and an amber one among them."""
    iw, ih = WW - .10, WH - .10; z = .12
    for sx in (-1, 1): k.board((sx * (WW / 2 - .03), -WH / 2, z), (sx * (WW / 2 - .03), WH / 2, z), .07, .07, 'oldwood', up=(0, 0, 1), tint=OAK * .6)
    for sy in (-1, 1): k.board((-WW / 2, sy * (WH / 2 - .03), z), (WW / 2, sy * (WH / 2 - .03), z), .07, .075, 'oldwood', up=(0, 0, 1), tint=OAK * .6)
    k.board((0, -WH / 2, z), (0, WH / 2, z), .045, .05, 'oldwood', up=(0, 0, 1), tint=OAK * .6)
    X, Y = np.linspace(-iw / 2, iw / 2, 5), np.linspace(-ih / 2, ih / 2, 6)
    for x in (X[1], X[3]): k.block((x, 0, z), (.010, ih, .016), 'metal', tint=SOOT * 1.3, along=1, step=.4, cross=0)
    for y in Y[1:-1]: k.block((0, y, z), (iw, .010, .016), 'metal', tint=SOOT * 1.3, step=.4, cross=0)
    for a in range(4):
        for b in range(5):
            q = A([(X[a], Y[b]), (X[a + 1], Y[b]), (X[a + 1], Y[b + 1]), (X[a], Y[b + 1])]); n = unit(np.r_[k.r.normal(size=2) * .05, 1]); j = (a * 3 + b * 5 + i) % 11
            with k.surface('glass'): k.add(np.c_[q, np.full(4, z)], [[0, 1, 2], [0, 2, 3]], q, 'glaze', hexc('a9c98a') if j == 0 else hexc('f0c26a') if j == 5 else k.pick([hexc('e3e8dc'), hexc('efe6cc'), hexc('dfe6e6')]), N=np.repeat(n[None], 4, 0), flip=False, gloss=.45)
    reveal(k, WW, WH, WW + .20, WH + .20, .37, 'plaster', LIME * .95)
    for sx in (-1, 1): k.board((sx * (WW / 2 + .15), -WH / 2 - .10, .40), (sx * (WW / 2 + .15), WH / 2 + .16, .40), .12, .07, 'oldwood', up=(0, 0, 1), wear=2., tint=OAK * .62)
    k.board((-WW / 2 - .28, WH / 2 + .18, .41), (WW / 2 + .28, WH / 2 + .18, .41), .15, .10, 'oldwood', up=(0, 0, 1), wear=2.2, tint=OAK * .62, cross=2); k.board((-WW / 2 - .26, -WH / 2 - .10, .42), (WW / 2 + .26, -WH / 2 - .10, .42), .26, .06, 'oldwood', wear=1.8, tint=OAK * .75, cross=2)


def floor(k):
    """Wide boards from the door to the sill, worn pale where people walk, and a long arrow let into them."""
    k.block((0, FL - .06, 0), (8.96, .02, 9.46), 'oldwood', wear=0, tint=(.08, .07, .06), step=3., cross=0); x = -W - .02
    def tone(P): way = np.minimum(np.abs(P[:, 0] + .05) / .62, np.hypot((P[:, 0] - 1.35) / .45, (P[:, 2] + .1) / 1.6)); worn = np.exp(-way ** 2) * (1 + .4 * noise3(P, 19, 2.)); edge = np.clip(1 - np.minimum(W - np.abs(P[:, 0]), D - np.abs(P[:, 2])) / .5, 0, 1); hearth = np.exp(-(np.hypot(P[:, 0] + 3.6, P[:, 2] - HEARTH) / .8) ** 2); return (1 + .26 * worn - .36 * edge - .45 * hearth)[:, None]
    while x < W:
        w = min(k.u(.19, .30), W + .02 - x); z = -D - .02 - k.u(0, 1.5)
        while z < D + .02:
            l = k.u(1.6, 3.2); a, b = max(z, -D - .02), min(z + l, D + .02); z += l
            if b - a < .12: continue
            c = x + w / 2; dark = abs(c) < .02 + 0; P = A([[c, 0, q] for q in np.linspace(a, b, max(3, int((b - a) / .3)))]); base = A(.40, .365, .325) * k.u(.88, 1.12); g = tone(P)
            p = k.board((c, FL - .022, a + .002), (c, FL - .022, b - .002), w - .005, .044, 'wood', wear=1.0, tint=base, step=.30, cross=2, back=False, gloss=1.1); p.tint = np.clip(p.tint * tone(p.P), 0, 1)
            for zz in (a + .05, b - .05): [k.lathe([(.008, FL + .0005), (.005, FL + .003), (0, FL + .0035)], 'metal', 6, SOOT, flip=None) if False else k.ball((c + s * w * .30, FL + .001, zz), (.007, .003, .007), 'metal', 1, SOOT) for s in (-1, 1)]
        x += w
    # the arrow: horn and brass, pointing down the range
    y = FL + .004; lay = lambda P, tint, mat='oldwood', h=.003: k.add(np.vstack([np.c_[P[:, 0], np.full(len(P), y + h), P[:, 1]], [[P[:, 0].mean(), y + h, P[:, 1].mean()]]]), [[i, (i + 1) % len(P), len(P)] for i in range(len(P))], np.vstack([P, P.mean(0)]), mat, tint, flip=True, crease=30., gloss=1.4)
    ob = lambda pts: A(pts, )
    lay(A([(-.028, 2.35), (.028, 2.35), (.028, -2.3), (-.028, -2.3)]), HORN * 1.2); lay(A([(-.16, -2.25), (.16, -2.25), (0, -2.85)]), BRASS * .9, 'metal'); lay(A([(-.012, 2.3), (.012, 2.3), (.012, -2.2), (-.012, -2.2)]), BRASS * .9, 'metal', .0045)
    for s in (-1, 1):
        for i in range(6): z = 1.55 + i * .13; lay(A([(s * .03, z), (s * .17, z + .13), (s * .17, z + .24), (s * .03, z + .11)]), lerp(PALE, GREY, (i % 2) * .8))


def roof(k):
    OAK = globals()['OAK'] * .82
    """Boards on rafters; two great ties with staves laid up to season on them."""
    zs = np.linspace(-D, D, 2); xs = [W + .02]
    while xs[-1] > .02: xs.append(xs[-1] - k.u(.20, .28))
    xs = A([x for x in xs if x > .02] + [0.]); up = roofline(xs)
    for s in (-1, 1):
        for a, b, p, q in zip(xs[:-1], xs[1:], up[:-1], up[1:]): m = A(s * (a + b) / 2, (p + q) / 2 + .02, 0); n = unit(A(s * (q - p), -(a - b), 0) * [-1 if False else 1, 1, 0]); n = unit(A(-s * (q - p), -(a - b), 0)); w = np.hypot(a - b, p - q); k.board(m + [0, 0, -D - .04], m + [0, 0, D + .04], w + .004, .035, 'oldwood', up=n, tint=OAK * k.u(.56, .74), step=.5, cross=1, back=False)
    X = np.linspace(W - .02, 1.95, 9); Y_ = roofline(X) - .07
    for z in (-4.25, -3.30, -2.35, -1.18, 0, 1.18, 2.35, 3.30, 4.25):
        big = z in TIES; r = .075 if big else .055
        for s in (-1, 1): k.sweep(np.c_[s * X, Y_ - (r - .05), X * 0 + z], A([(-r, -r), (r, -r), (r, r), (-r, r)]), 'oldwood', (0, 0, 1), OAK * k.u(.60, .72), crease=40.)
        beam(k, (-2.15, TOP - .16, z), (2.15, TOP - .16, z), .13, .17, 'oldwood', OAK * .62, sag=0)
    for s in (-1, 1): beam(k, (s * 2.12, TOP - .36, -D), (s * 2.12, TOP - .36, D), .18, .20, 'oldwood', OAK * .60, sag=0)
    for z in TIES:
        beam(k, (-W, 3.66, z), (W, 3.66, z), .24, .30, 'oldwood', OAK * .70, sag=-.05)
        for s in (-1, 1): beam(k, (s * 2.12, 3.78, z), (s * 2.12, TOP - .40, z), .17, .17, 'oldwood', OAK * .66, sag=0) if False else k.board((s * 2.12, 3.78, z), (s * 2.12, TOP - .42, z), .17, .17, 'oldwood', up=(0, 0, 1), wear=2., tint=OAK * .66); brace(k, (s * (W - .06), 2.75, z), (s * (W - 1.05), 3.54, z), (-s * -.10, -.12, 0) if False else (s * .14, .10, 0), .065, 'oldwood', OAK * .66); brace(k, (s * 2.12, 5.0, z), (s * 1.2, TOP - .24, z), (s * .10, .12, 0), .05, 'oldwood', OAK * .64)
    for s, n in ((-1, 11), (1, 9)):                                              # staves, bark still on some
        for i in range(n): x = s * (2.45 + (i % 6) * .17 + k.u(-.02, .02)); y = 3.86 + .075 * (i // 6); a, b = -k.u(2.75, 3.5), k.u(2.75, 3.4); k.limb([(x, y, a), (x + k.u(-.05, .05), y + .02, 0), (x, y, b)], .034, 8, n=12, tint=A(.30, .24, .18) * k.u(.8, 1.2)) if i % 3 == 0 else k.board((x, y, a), (x + k.u(-.04, .04), y, b), .065, .045, 'oldwood', wear=2.4, tint=k.pick([YEW, ASH, ELM * 1.3]) * k.u(.8, 1.05), step=.4)


# ------------------------------------------------------------------ the open back

def gallery(k):
    """The sill one shoots over, and what lies ready on it."""
    TB = OAK * .72; z = -D - .02
    for s in (-1, 1):
        k.board((s * (OW + .10), FL, z + .02), (s * (OW + .10), O1 + .1, z + .02), .24, .44, 'oldwood', up=(0, 0, 1), wear=2.2, tint=TB * .9, cross=3, r=.02); brace(k, (s * (OW - .02), 2.35, z + .02), (s * (OW - .68), O1 - .02, z + .02), (s * .12, .12, 0), .070, 'oldwood', TB)
    k.board((-OW - .30, O1 + .13, z + .06), (OW + .30, O1 + .13, z + .06), .30, .46, 'oldwood', up=(0, 0, 1), wear=2.2, tint=TB, cross=3, r=.02)
    for i in range(12):                                                          # boards under the sill
        x = -OW + (i + .5) * 2 * OW / 12; k.board((x, FL, -D + .13), (x, O0 - .06, -D + .13), 2 * OW / 12 - .006, .04, 'oldwood', up=(0, 0, 1), tint=OAK * k.u(.60, .82), wear=1.4, step=.2, cross=2)
    p = k.board((-OW - .02, O0 - .035, -D + .02), (OW + .02, O0 - .035, -D + .02), .78, .075, 'oldwood', wear=1.7, tint=OAK * .84, step=.10, cross=8, r=.020, gloss=1.5); p.tint = np.clip(p.tint * (1 + .22 * np.exp(-((p.P[:, 2:] - (-D + .30)) / .12) ** 2) * (1 + .5 * noise3(p.P, 4, 5.)[:, None])), 0, 1)
    k.box((-OW - .2, 0, -HZ), (OW + .2, O0, -D + .42)); y = O0 + .005
    for x in (-.52, .62):                                                      # leather to rest an elbow on
        with k.at((x, y, -D + .22)): k.cushion(.62, .24, .035, 'leather', HIDE * 1.15, puff=.3); [k.ball((sx * .27, .022, sz * .085), .009, 'metal', 1, BRASS) for sx in (-1, 0, 1) for sz in (-1, 1)]
    with k.at((-1.42, y, -D + .10)):                                              # the block the ten arrows stand in
        k.block((0, .045, 0), (.52, .09, .13), 'oldwood', wear=1.6, tint=OAK * .7, r=.012, cross=3)
        for i in range(10):
            with k.group('Arrow%d' % i, ((i - 4.5) * .048, .06, 0)), k.at(((i - 4.5) * .048, .84, k.u(-.01, .01)), roll=-90 + k.u(-2, 2), pitch=k.u(-2, 2)): arrow(k, .78, PALE, RUST * 1.2, head=False, band=RUST)
    for s in (-1, 1):                                                            # bows to borrow, on the posts
        with k.at((s * (OW + .10) - s * .02, 1.95, z + .27), yaw=0): k.tube([(0, .34, .0), (0, .36, .10), (0, .40, .12)], .009, 'oldwood', 8, n=8, tint=OAK * .8); k.tube([(0, -.34, .0), (0, -.36, .10), (0, -.32, .12)], .009, 'oldwood', 8, n=8, tint=OAK * .8)
        with k.at((s * (OW + .10) + .10, 1.95, z + .33), yaw=180 if s < 0 else 0, roll=2): bow(k, 1.55, 'flat', ASH if s < 0 else YEW, GREEN * 1.2)
    with k.at((1.92, y, -D + .14)):                                              # a bell for a gold
        k.tube([(0, 0, 0), (0, .30, 0), (.03, .34, 0), (.10, .34, 0)], .009, 'metal', 8, n=14, tint=SOOT * 1.6); k.lathe([(0, 0), (.055, 0), (.058, .010), (.02, .02), (0, .02)], 'metal', 16, SOOT * 1.6)
        with k.group('Bell', (.10, .335, 0)), k.at((.10, .22, 0)): k.lathe([(.062, 0), (.066, .004), (.052, .020), (.040, .060), (.030, .088), (.010, .102), (0, .104)], 'metal', 20, BRASS * 1.15, flip=None, gloss=1.7); k.lathe([(.060, .001), (.047, .020), (.035, .060), (.0, .085)], 'metal', 20, BRASS * .5, flip=None); k.ball((0, .004, 0), .013, 'metal', 2, SOOT); k.tube([(0, .10, 0), (0, .118, 0)], .005, 'metal', 6, tint=BRASS)
    with k.at((-1.95, y, -D + .12), yaw=12):                                     # a tally slate and chalk
        k.block((0, .13, 0), (.26, .24, .018), 'oldwood', tint=OAK * .8, r=.005); k.block((0, .13, .010), (.215, .195, .008), 'cutstone', tint=(.13, .14, .16), r=.002)
        for r_ in range(3):
            for i in range([5, 3, 4][r_]): x = -.085 + i * .022 + .03 * (i > 3); k.tube([(x, .19 - r_ * .055, .016), (x + .003, .155 - r_ * .055, .016)] if i != 4 else [(-.090, .160 - r_ * .055, .017), (-.010, .188 - r_ * .055, .017)], .0018, 'plaster', 4, n=3, tint=CHALK)
    # over it all, the first bow of the house
    with k.at((0, 4.48, -D + .20)):
        n = 61; q = np.linspace(-1, 1, n); a = np.abs(q); x = q * 1.86; yy = .56 * (1 - a ** 2.2) * (1 - .30 * np.exp(-(q / .10) ** 2)) + .22 * np.clip((a - .74) / .26, 0, 1) ** 1.5; P = np.c_[x, yy, .03 * np.sin(q * 9)]; rr = .052 * (1 - .68 * a ** 1.3)
        k.tube(P, rr, 'oldwood', 14, n=90, tint=A(.60, .57, .50), up=(0, 0, 1), flat=.8, tips=True, rough=.05, gloss=1.6)
        for s in (-1, 1):                                                        # vines cut along the limbs, feathers bound at the ends
            t = np.linspace(.14, .80, 40); cx, cy = np.interp(s * t, q, x), np.interp(s * t, q, yy); rad = np.interp(t, np.linspace(0, 1, 31), rr[30:]); k.tube(np.c_[cx, cy + rad * .55 * np.sin(t * 38), .03 * np.sin(s * t * 9) + rad * .82 * np.sqrt(1 - .30 * np.sin(t * 38) ** 2)], .0055, 'metal', 6, n=90, tint=BRASS * 1.1)
            for i in range(5): plume(k, (x[0 if s < 0 else -1] - s * .06, yy[0] - .02, .03), (s * (.25 - .16 * i), -1, .1 * i - .15), (0, .1, 1), .34 - .03 * abs(i - 2), .06, [PALE, GREY, DOWN][i % 3], HORN * 1.6 if i % 2 else None)
            k.tube([(s * .95, .30, -.2), (s * .95, .33, .02), (s * .95, .40, .055)], .013, 'metal', 8, n=10, tint=SOOT * 1.5)
        k.tube([(i, .39 + .0 * i, 0) for i in np.linspace(-.13, .13, 20)], .058 * (1 + .05 * np.sin(np.arange(20) * 2.2)), 'leather', 16, n=20, tint=RUST * .9)
        with k.group('String', (0, .2, .03)): k.tube([(x[1], yy[1], .03), (0, yy[1] - .02, .035), (x[-2], yy[-2], .03)], .0075, 'glaze', 8, n=24, tint=hexc('dff7e6'), emit=1., gloss=1.5)
        for x_ in (-1.2, -.4, .4, 1.2): k.lamp((x_, .12, .28), (1, 1, 1), 5, kind='magic', size=.10)


def hands(k):
    """One's own, only there while one shoots (range_station.gd): the left round the bow, the right on the string.
    Modelled where they are held, so that they are lit as they will be."""
    from smithing import glove
    def arm(x, r, to, tint, bracer):
        a, b, d = glove(k, x, r, to, tint, .95, False); L = np.linalg.norm(b - a); u_, v_ = unit(np.cross(d, A(0, 1, .2))), None; v_ = np.cross(d, u_); q = np.linspace(0, 2 * np.pi, 41)
        def skin(t0, t1, n, grow, fold, mat, t, sc=2.4):
            T, Q = np.meshgrid(np.linspace(t0, t1, n), q, indexing='ij'); f = np.sin(T * 95 + 1.6 * np.sin(Q * 2 + T * 20)) * (.55 + .45 * np.cos(Q - 1.2)) + .7 * np.sin(T * 47 + Q * 2.); R_ = .043 + .062 * T / L * .8 + grow + fold * f * np.interp(T, [t0, t0 + .02, t1], [.3, 1, 1.2]); P = a + d * T[..., None] + (u_ * np.cos(Q)[..., None] + v_ * np.sin(Q)[..., None]) * R_[..., None]
            k.sheet(P, mat, uv=np.dstack([Q * .05 * sc, T * sc]), tint=np.clip(A(t) * (1 + .22 * f)[..., None], 0, 1), thick=.002)
        skin(.075, L, 90, .004, .0042, 'linen', A(.225, .235, .205))
        if bracer:
            skin(.13, .33, 40, .0115, .0006, 'leather', A(.21, .145, .10), 1.5)
            for t in (.165, .23, .295): c = a + d * t; R_ = .043 + .0496 * t / L + .0135; k.tube([c + (u_ * np.cos(w) + v_ * np.sin(w)) * R_ for w in q], .0042, 'leather', 6, n=40, tint=A(.20, .12, .08), caps=False)
    p = (.12, 1.50, -4.31)
    with k.group('BowHand', p), k.at(p, roll=90, scale=(1, -1, 1)): arm(0., .015, (-.24, -.30, .52), A(.40, .33, .25), True)
    p = (.12, 1.50, -3.86)
    with k.group('PullHand', p), k.at(p, roll=90): arm(0., .006, (-.12, -.30, .36), A(.40, .30, .22), False)
    k.spot('bow', (.12, 1.50, -4.31))


# ------------------------------------------------------------------ right: what is for sale

def bowwall(k):
    """Green boards from end to end, nine bows on them, drawers under."""
    x = W - .03; z0, z1 = -2.95, 2.02; n = 22; w = (z1 - z0) / n
    for i in range(n): z = z0 + (i + .5) * w; p = k.board((x, .92, z), (x, 3.52, z), w - .005, .045, 'oldwood', up=(-1, 0, 0), wear=1.2, tint=A(.36, .41, .34) * k.u(.90, 1.10), step=.2, cross=2); q = noise3(p.P, 7, 5.)[:, None]; p.tint = np.clip(lerp(p.tint, OAK * .8, np.clip(q * 2.2 - 1.25, 0, .8)), 0, 1)      # the paint has worn off its edges
    for y, t in ((3.50, .13), (.95, .10)): k.board((x - .04, y, z0 - .05), (x - .04, y, z1 + .05), t, .07, 'oldwood', up=(-1, 0, 0), wear=1.7, tint=OAK * .78, cross=2)
    for z in (z0 - .03, z1 + .03): k.board((x - .04, .92, z), (x - .04, 3.55, z), .12, .07, 'oldwood', up=(-1, 0, 0), wear=1.7, tint=OAK * .78)
    show = [(1.50, 'short', YEW, HIDE, None), (1.86, 'long', YEW, OX, None), (1.55, 'recurve', ELM * 1.2, HIDE, BONE), (1.90, 'long', ELM, A(.20, .23, .30), RUST), (1.40, 'horn', A(.30, .13, .08), HIDE, None), (1.72, 'flat', ASH, GREEN * 1.4, None), (1.55, 'recurve', HORN * 1.7, OX, BRASS), (1.90, 'long', A(.50, .36, .22), HIDE, SLATE), (1.45, 'horn', A(.42, .36, .25), OX, None), (1.62, 'recurve', YEW * 1.1, A(.17, .16, .16), None)]
    for i, (h, kind, t, wr, bd) in enumerate(show):
        z = z0 + .32 + i * .485; y = 2.22 + .03 * (i % 2)
        for s in (-1, 1): xx, yy = bowline(h, kind); py = s * h * .20; px = np.interp(py, yy, xx); k.tube([(x - .02, y + py + .02, z - .10 + px), (x - .12, y + py + .02, z - .10 + px), (x - .135, y + py + .05, z - .10 + px)], .0085, 'oldwood', 8, n=8, tint=OAK * .95) if s > 0 else None
        with k.at((x - .095, y, z - .10), yaw=-90, roll=k.u(-1.2, 1.2)): bow(k, h, kind, np.clip(A(t) * 1.55, 0, .95), wr, bands=bd, r=.028)
        with k.at((x - .035, 1.10, z), yaw=-90, roll=k.u(-6, 6)): k.block((0, 0, 0), (.13, .075, .006), 'parchment', tint=A(.58, .52, .40), r=.002); [k.tube([(-.04, yy, .005), (.02 + .02 * (j % 2), yy, .005)], .0013, 'wax', 4, n=2, tint=HORN) for j, yy in enumerate((.018, 0, -.018))]; k.ball((0, .030, .004), .004, 'metal', 1, BRASS)
    # drawers, brass cups, labels of feather
    cx, dp = W - .26, .46
    k.board((cx, .885, z0 - .02), (cx, .885, z1 + .02), dp + .06, .06, 'oldwood', wear=1.6, tint=OAK * .82, cross=4, step=.12, gloss=1.4); k.block((cx + .02, .47, (z0 + z1) / 2), (dp - .05, .78, z1 - z0 - .06), 'oldwood', along=2, tint=OAK * .42, cross=2, step=.6)
    m = 8
    for i in range(m):
        z = z0 + (i + .5) * (z1 - z0) / m; w = (z1 - z0) / m - .035; hs = (.20, .20, .28) if i % 2 else (.34, .34)
        y = .115
        for h in reversed(hs):
            k.block((cx - dp / 2 + .015, y + h / 2, z), (.035, h - .012, w), 'oldwood', along=2, wear=1.4, tint=OAK * k.u(.62, .82), r=.008, cross=3, step=.15); k.lathe([(0, 0), (.030, 0), (.034, .010), (.022, .024), (0, .026)], 'metal', 12, BRASS) if False else None
            with k.at((cx - dp / 2 - .004, y + h * .55, z), yaw=-90): k.ball((0, 0, .008), (.034, .015, .017), 'metal', 2, BRASS * .95); plume(k, (-.045, .045, .004), (1, .12, 0), (0, 0, 1), .10, .024, FLETCH[(i * 2 + int(h * 9)) % 6], rows=5)
            y += h
    k.block((cx, .055, (z0 + z1) / 2), (dp - .10, .11, z1 - z0 - .04), 'oldwood', along=2, tint=OAK * .5, cross=1, step=.6); k.box((cx - dp / 2, 0, z0), (W, 2.6, z1))
    y = .92
    for i, (z, t, a) in enumerate(((-2.62, HIDE, PALE), (-2.30, OX * 1.1, GREY), (1.72, GREEN * 1.1, RUST))):
        with k.at((cx + .04, y, z), yaw=-90 + k.u(-25, 25), roll=0): quiver(k, t, a, .54, .056, strap_=False, fur=i == 1)
    for i in range(7): z = -1.75 + i * .085; k.lathe([(0, 0), (.030, 0), (.030, .006), (.014, .010), (.014, .058), (.030, .062), (.030, .068), (0, .068)], 'oldwood', 14, OAK) if False else spool(k, (cx - .06 + .05 * (i % 2), y, z), [BONE, RUST, GREEN * 1.4, SLATE, STRAW, OX * 1.3, PALE][i])
    lantern(k, (cx, y, -.98), 1.25, BRASS * .9, power=12); lantern(k, (cx, y, 1.36), 1.25, BRASS * .9, power=12)
    for i in range(3): jar(k, (cx + .05, y, .72 + i * .14), .045, .12 + .03 * (i % 2), [CLAY, A(.34, .38, .34), OX * 1.7][i], 'cork')
    with k.at((cx - .02, y + .012, -.42), yaw=80): [k.tube(np.c_[np.cos(np.linspace(0, 18.8, 60)) * .055, np.linspace(0, .02, 60), np.sin(np.linspace(0, 18.8, 60)) * .055] + [.13 * j, 0, .02 * j], .0030, 'linen', 5, n=60, tint=[BONE, RUST, BONE * .8][j]) for j in range(3)]


def spool(k, p, tint, s=1.):
    with k.at(p, scale=s): k.lathe([(0, 0), (.026, 0), (.026, .007), (.012, .011), (.012, .056), (.026, .060), (.026, .067), (0, .067)], 'oldwood', 14, OAK, flip=None); k.lathe([(.012, .011), (.022, .014), (.024, .034), (.022, .053), (.012, .056)], 'linen', 14, tint, flip=None)


def counter(k):
    """Wenna's: a slab of elm with its bark edge toward you, on two trestles boarded with old butts' ends."""
    cx, cz, L, dp, h = CNT
    with k.at((cx, FL, cz), yaw=-90):
        n = 10
        for i in range(n): x = -L / 2 + .08 + (i + .5) * (L - .16) / n; k.board((x, .10, dp / 2 - .07), (x, h - .09, dp / 2 - .07), (L - .16) / n - .006, .04, 'oldwood', up=(0, 0, 1), tint=OAK * k.u(.58, .80), wear=1.5, step=.16, cross=2)
        for sx in (-1, 1): k.board((sx * (L / 2 - .07), 0, 0), (sx * (L / 2 - .07), h - .08, 0), dp - .10, .10, 'oldwood', up=(sx, 0, 0), wear=1.8, tint=OAK * .62, cross=4)
        k.board((-L / 2 + .04, .07, dp / 2 - .055), (L / 2 - .04, .07, dp / 2 - .055), .13, .06, 'oldwood', up=(0, 0, 1), tint=OAK * .55); k.board((-L / 2 + .04, h - .14, dp / 2 - .045), (L / 2 - .04, h - .14, dp / 2 - .045), .09, .04, 'oldwood', up=(0, 0, 1), tint=OAK * .60)
        with k.at((0, .50, dp / 2 - .030)): feather_panel(k)
        for sx in (-1, 1):
            with k.at((sx * .98, .50, dp / 2 + .02), scale=1.): butt_small(k, .235)
        k.board((-L / 2 + .06, .45, -dp / 2 + .20), (L / 2 - .06, .45, -dp / 2 + .20), .34, .035, 'oldwood', tint=OAK * .7)
        m = 48; x = np.linspace(-L / 2 - .12, L / 2 + .12, m); f = dp / 2 + .055 + .035 * smooth1(x, 5, 2.4); b = np.full(m, -dp / 2 - .05); S = np.stack([A([(-b_, -.045), (-f_ + .02, -.045), (-f_, -.012), (-f_ + .012, .036), (-f_ + .03, .044), (-(f_ + b_) / 2, .045), (-b_ - .01, .044), (-b_, .034)]) * [1, 1] for f_, b_ in zip(f, b)]); C = np.c_[x, np.full(m, h - .035), x * 0]
        P = k.sweep(C, S, 'oldwood', (0, 1, 0), OAK * .82, crease=45., gloss=1.7)
        k.box((-L / 2 - .12, 0, -dp / 2 - .05), (L / 2 + .12, h + .02, dp / 2 + .07)); y = h + .012; k.spot('counter', (0, y, 0))
        # a bow being strung, a sheaf tied for somebody, the book, a scale of gold
        with k.at((-.45, y + .035, .02), pitch=-90, roll=96): bow(k, 1.45, 'recurve', YEW * 1.1, OX, strung=False, bands=BONE)
        with k.at((.62, y + .040, .10), yaw=14):
            for i in range(14): a = i * 2.4; q = .026 * np.sqrt(i / 14.) * 1.5; 
            for i in range(12):
                a = i * 2.4; q = .034 * np.sqrt(i / 12.)
                with k.at((-.38, np.cos(a) * q, np.sin(a) * q)): arrow(k, .78, RUST * 1.1 if i % 3 else PALE)
            for x_ in (-.12, .20): k.tube([(x_ - .012, 0, 0), (x_ + .012, 0, 0)], .041, 'leather', 12, n=3, tint=HIDE)
        with k.at((1.18, y, .04), yaw=-12): openbook(k, (0, 0, 0), s=.80)
        with k.at((1.30, y, -.20)): k.lathe([(0, 0), (.035, 0), (.038, .02), (.030, .055), (.018, .062), (.0, .05)], 'glaze', 14, A(.13, .15, .20), flip=None); 
        with k.at((1.30, y + .04, -.20), roll=-8): plume(k, (0, 0, 0), (.25, 1, -.2), (0, 0, 1), .30, .055, DOWN, GREY)
        lantern(k, (-1.22, y, -.12), 1.35, BRASS * .9, power=15)
        with k.at((.18, y, -.16)): k.lathe([(0, 0), (.07, 0), (.085, .025), (.082, .028), (.066, .008), (0, .008)], 'metal', 18, BRASS, flip=None); [k.lathe([(0, 0), (.013, 0), (.013, .003), (0, .003)], 'metal', 10, BRASS * 1.5) if False else k.ball((np.cos(i * 2.4) * .028 * (i ** .5) * .6, .013 + .004 * (i % 3), np.sin(i * 2.4) * .028 * (i ** .5) * .6), (.013, .0022, .013), 'metal', 1, BRASS * 1.4, gloss=1.8) for i in range(12)]


def butt_small(k, r):
    """An old target's face, nailed up."""
    a = np.linspace(0, 2 * np.pi, 33)
    for i in range(5): lo, hi = 1 - (i + 1) * .2, 1 - i * .2; g = A([lo, hi])[:, None]; V = np.dstack([g * np.cos(a) * r, g * np.sin(a) * r, .012 + .010 * (1 - g ** 4) + a * 0]).reshape(-1, 3); nz = noise3(V, 21, 14.)[:, None]; k.add(V, quads(2, 33), V[:, :2], 'linen', np.clip(lerp(RINGS[i], STRAW * .8, np.clip(nz * 1.4 - .55, 0, .75)), 0, 1), flip=False, crease=80.)
    k.tube(np.c_[np.cos(a) * r, np.sin(a) * r, a * 0 + .006], .013, 'wicker', 7, n=33, tint=STRAW * .8, caps=False, flip=None)
    for i in range(5): q = k.u(0, 6.283); s = r * k.u(.1, .8); k.ball((np.cos(q) * s, np.sin(q) * s, .022), (.006, .006, .002), 'wax', 1, BLACK)


def feather_panel(k):
    """The house's mark on the counter's middle: one long goose feather, cut and limed."""
    n = 26; t = np.linspace(0, 1, n); c = np.c_[-.52 + 1.04 * t, -.06 + .16 * t ** 1.6, t * 0 + .020]; k.tube(c, np.interp(t, [0, .15, 1], [.009, .010, .003]), 'paint', 8, n=n, tint=PALE * 1.15, flat=.8)
    for s in (-1, 1):
        for i in range(27):
            q = .17 + .81 * i / 26; p = A([np.interp(q, t, c[:, j]) for j in range(3)]); l = (.125 if s > 0 else .085) * np.interp(q, [.17, .30, .75, 1], [.45, 1., .9, .25]) * k.u(.95, 1.05)
            if s < 0 and i in (9, 10) or s > 0 and i in (17,): continue            # where it has parted
            d = unit(A(.95, s * .75, 0)); k.board(p + d * .004, p + d * l + [.02, 0, 0], .030, .013, 'paint', up=(0, 0, 1), wear=.6, tint=lerp(PALE, GREY, .15 + .7 * (q > .78)) * 1.12, taper=.45, step=.04, r=.004)


def corner(k):
    """Back right: quivers on their pegs, arrows by the barrel."""
    for i, (z, t, a, f) in enumerate(((-3.30, OX * 1.15, PALE, False), (-3.72, HIDE, GREY, PALE), (-4.10, SLATE * .9, RUST * 1.1, False))):
        k.tube([(W - .02, 2.42, z), (W - .14, 2.44, z), (W - .15, 2.48, z)], .010, 'oldwood', 8, n=8, tint=OAK)
        with k.at((W - .11, 1.76, z), yaw=-90, roll=k.u(-6, 6)): quiver(k, t, a, .58, .062, fur=f)
    for p, r, h, n, t in (((3.72, FL, -3.95), .20, .56, 34, PALE), ((3.30, FL, -4.02), .16, .46, 22, RUST * 1.1), ((3.78, FL, -3.42), .17, .50, 24, SLATE)):
        cask(k, p, r, h, OAK * .8, True, 3); standing_arrows(k, A(p) + [0, h * .28, 0], n, r * .66, t, 9., band=k.pick([RUST, GREEN * 1.3, None])); k.box(A(p) - [r, 0, r], A(p) + [r, h + .3, r])
    garland(k, (W - .05, 3.30, -3.05), (W - .3, 3.35, -4.33), 8, .20, .12)


# ------------------------------------------------------------------ left: where they are made

def hearth(k):
    with k.at((-W + .02, FL, HEARTH), yaw=90):
        for s in (-1, 1):
            y = 0
            while y < 1.10: h = min(k.u(.22, .32), 1.10 - y); k.block((s * .60, y + h / 2, .26), (.26 + k.u(0, .02), h - .008, .54), 'cutstone', along=2, r=.024, cross=3, tint=STONES[int(k.u(0, 5))] * k.u(.95, 1.05)); y += h
        k.block((0, .60, -.0), (1.1, 1.3, .10), 'cutstone', tint=(.13, .115, .11), cross=3); [k.block((s * .46, .56, .2), (.04, 1.1, .40), 'cutstone', tint=(.16, .14, .13), along=1, cross=2) for s in (-1, 1)]; k.block((0, .02, .36), (1.70, .08, .80), 'cutstone', r=.022, cross=5, tint=STONES[1])
        n = 7
        for j in range(n): t = (j - 3) / 3; k.board((t * .56, 1.06 + .07 * (1 - t * t), .30), (t * .68, 1.38 + .09 * (1 - t * t), .30), .20, .50, 'cutstone', up=(0, 0, 1), tint=STONES[j % 5] * 1.04, r=.018, step=.1, cross=3)
        k.board((-.92, 1.52, .32), (.92, 1.52, .32), .62, .11, 'oldwood', wear=2.4, tint=OAK * .72, cross=5, step=.1, r=.02)
        y = 1.58; tp = EAVES - .02 - FL
        while tp - y > .02:                                                      # small stones, no two alike, blackened over the fire
            h = min(k.u(.13, .23), tp - y); g = lerp(.66, .46, (y - 1.58) / 2.1); d = lerp(.44, .30, (y - 1.58) / 2.1); c = np.sort(np.r_[-g, g, k.r.permutation(np.linspace(-g, g, 6)[1:-1])[:int(k.u(2, 4))] + k.r.normal() * .04]); sm = 1 - .34 * np.exp(-((y - 1.58) / .7) ** 2)
            for a, b in zip(c[:-1], c[1:]): e = k.u(-.008, .022); k.block(((a + b) / 2, y + h / 2, (d + e) / 2), (b - a - .010, h - .010, d + e), 'cutstone', r=.026, cross=3, tint=STONES[int(k.u(0, 5))] * k.u(.82, 1.12) * sm)
            y += h
        for i, (yy, zz, r, a) in enumerate(((.15, .22, .052, 4), (.15, .35, .048, -5), (.24, .28, .045, 9))): q = np.radians(a); k.limb([(-.34, yy, zz - .4 * q), (0, yy + .01, zz), (.34, yy, zz + .4 * q)], r, 10, tint=(.20, .16, .14) if i < 2 else (.34, .28, .23))
        with k.group('Coals', (0, .07, .28)): coals(k, (0, .06, .28), .34, .19, .06, 200, lambda u: float(np.clip(1.3 - 1.2 * u, 0, 1)), (.013, .036))
        k.spot('coals', (0, .20, .28)); [k.lamp((dx, .42, .34), (1, 1, 1), 24, kind='brew', size=.14) for dx in (-.18, .18)]; k.lamp((0, .85, 1.0), (1, 1, 1), 44, kind='brew', size=.25)
        # the glue pot on its crane, a kettle feeding the steam box
        k.tube([(-.44, .15, .30), (-.44, .98, .30), (-.10, .98, .36), (.10, .96, .38)], .012, 'metal', 8, n=20, tint=SOOT * 1.4); chain(k, (.06, .95, .375), (.06, .68, .375), .012, .003)
        with k.at((.06, .44, .375)): k.lathe([(0, 0), (.08, .01), (.115, .07), (.110, .14), (.092, .175), (.100, .188), (.088, .186), (.084, .15), (0, .15)], 'metal', 20, SOOT * 1.3, flip=None); k.tube([(-.10, .165, 0), (-.08, .25, 0), (0, .285, 0), (.08, .25, 0), (.10, .165, 0)], .005, 'metal', 6, n=14, tint=SOOT * 1.4); k.lathe([(0, .152), (.083, .152)], 'glaze', 18, A(.40, .22, .08), flip=False, gloss=1.8); k.tube([(.03, .10, .02), (.075, .34, .05)], .007, 'oldwood', 7, n=4, tint=OAK)
        k.box((-.80, 0, -.05), (.80, 3.4, .62)); yy = 1.58
        lantern(k, (-.74, yy, .40), 1.05, SOOT * 1.6, power=7)
        for i, (x, w) in enumerate(((-.36, .036), (-.22, .042), (.46, .040))): jar(k, (x, yy, .46), w, .11 + .03 * (i % 2), [CLAY, SLATE * 1.3, OX * 1.7][i], 'cork')
        with k.at((.05, yy, .44), yaw=-20): wooden_decoy(k)
        with k.at((.72, yy, .42)): k.lathe([(0, 0), (.042, 0), (.052, .06), (.046, .12), (.05, .125), (.04, .12), (0, .10)], 'glaze', 16, SLATE * 1.2, flip=None); feather_fan_at(k)


def feather_fan_at(k):
    for i in range(7): a = np.radians(60 + i * 10); plume(k, (0, .10, 0), (np.cos(a), np.sin(a), .12 * (i % 3 - 1)), (0, 0, 1), .26 + .04 * (i % 2), .05, [PALE, GREY, DOWN][i % 3], HORN * 1.7 if i % 2 else None, rows=6)


def wooden_decoy(k, s=.62):
    """A decoy, half painted."""
    with k.at(scale=s):
        k.ball((0, .085, 0), (.21, .090, .105), 'oldwood', 3, PALE); k.tube([(.13, .11, 0), (.20, .20, 0), (.19, .28, 0), (.23, .305, 0)], [.050, .034, .030, .036], 'oldwood', 12, n=20, tint=GREY * 1.2, tips=True); k.tube([(.255, .305, 0), (.325, .290, 0)], [.018, .008], 'oldwood', 8, n=4, tint=A(.58, .30, .12), tips=True); k.tube([(-.16, .11, 0), (-.28, .15, 0)], [.055, .012], 'oldwood', 10, n=8, tint=GREY, tips=True, flat=.5)
        for sz in (-1, 1): k.ball((-.03, .105, sz * .075), (.15, .055, .035), 'oldwood', 2, GREY * .95)


def steambox(k):
    """Staves go in straight at one end; between the hearth and the window they are bent."""
    x = -W + .40
    with k.at((x, FL, 1.52)):
        for y0, y1, z, up in ((.94, .94, 0, (0, 1, 0)),):
            wet = lambda q: setattr(q, 'tint', np.clip(q.tint * (1 - .50 * np.exp(-((q.P[:, 2:] - q.P[:, 2].max()) / .22) ** 2) - .22 * (1 + noise3(q.P, 57, 5.)[:, None])), 0, 1))
            for h_ in (-.070, .070):
                for sx in (-1, 1): wet(k.board((sx * .135, y0 + h_, -.80 - k.u(0, .03)), (sx * .135, y0 + h_, .86), .128, .036, 'oldwood', up=(sx, 0, 0), wear=2.2, tint=OAK * k.u(.58, .74), cross=2, step=.12))
                for sy in (-1, 1): wet(k.board((h_ * 1.1, y0 + sy * .137, -.80 - k.u(0, .03)), (h_ * 1.1, y0 + sy * .137, .86), .146, .036, 'oldwood', wear=2.2, tint=OAK * k.u(.60, .78), cross=2, step=.12))
        for z in (-.62, 0, .66): [k.tube([(-.165, .80, z), (.165, .80, z), (.165, 1.10, z), (-.165, 1.10, z), (-.165, .80, z)], .015, 'metal', 6, n=22, tint=BLACK * 1.5, caps=False) for _ in (0,)]
        k.block((0, .94, .872), (.25, .25, .03), 'linen', tint=A(.36, .30, .23), r=.012, cross=2)
        for i in range(3): k.board((-.06 + i * .06, .90 + .04 * (i % 2), .70), (-.06 + i * .07, .90 + .05 * (i % 2), 1.18 + .1 * i), .034, .022, 'oldwood', tint=ASH, wear=1.6)
        for z in (-.5, .55): [k.board((sx * .22, 0, z), (sx * .10, .80, z), .07, .06, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .66) for sx in (-1, 1)]; k.board((-.18, .30, z), (.18, .30, z), .06, .045, 'oldwood', tint=OAK * .66)
        k.tube([(0, .94, -.80), (0, .94, -.98), (.05, .86, -1.12)], .028, 'metal', 10, n=16, tint=COPPER * 1.1); k.spot('steam', (.02, 1.10, .95)); k.box((-.26, 0, -.9), (.26, 1.1, .95))
        for i in range(5): k.limb([(-.10 + .055 * i, .10 + .04 * (i % 2), -.7), (-.08 + .05 * i, .12, 0), (-.10 + .055 * i, .10 + .04 * (i % 2), .75 - .1 * (i % 3))], .026, 8, n=8, tint=A(.30, .24, .18) * k.u(.8, 1.2))
    # the tiller over it: a bow being taught to bend, pulled down notch by notch
    with k.at((-W + .10, 2.32, 1.55), yaw=90):
        k.board((0, -.72, .0), (0, .62, .0), .13, .06, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .82, cross=2); k.block((0, .60, .06), (.20, .07, .12), 'oldwood', tint=OAK * .7)
        for i in range(8): k.block((.0, .32 - i * .125, .034), (.085, .010, .014), 'wax', tint=BLACK, r=.002); k.block((.052, .32 - i * .125, .032), (.012 + .012 * (i % 2 == 0), .003, .004), 'plaster', tint=CHALK, r=.001)
        q = np.linspace(-1, 1, 41); xx = q * .70; yy = .66 - .42 * np.abs(q) ** 2.1; k.tube(np.c_[xx, yy, q * 0 + .07], .019 * (1 - .5 * np.abs(q) ** 1.5), 'oldwood', 10, n=50, tint=ASH * 1.05, up=(0, 0, 1), flat=.7); k.tube([(xx[1], yy[1], .07), (0, -.20, .065), (xx[-2], yy[-2], .07)], .0028, 'linen', 5, n=11, tint=BONE); k.tube([(0, -.20, .065), (0, -.62, .06)], .004, 'linen', 6, n=3, tint=HIDE); k.ball((0, -.70, .07), (.05, .07, .05), 'cutstone', 2, STONES[1], lump=.08)
        for s in (-1, 1): k.tube([(s * .40, .28, 0), (s * .40, .28, .05)], .008, 'metal', 6, n=3, tint=SOOT) if False else None


def bench(k):
    """Under the back window: where feathers meet shafts."""
    x = -W + .42; L = 2.95
    with k.at((x, FL, -2.80), yaw=90):
        h = .86; k.board((-L / 2, h - .04, 0), (L / 2, h - .04, 0), .74, .08, 'oldwood', wear=2., tint=OAK * .84, cross=6, step=.11, gloss=1.3)
        for sx in (-1, 0, 1): [k.board((sx * (L / 2 - .12), 0, z), (sx * (L / 2 - .12), h - .07, z), .10, .10, 'oldwood', up=(0, 0, 1), wear=1.9, tint=OAK * .66) for z in (-.26, .26)]
        k.board((-L / 2 + .1, .26, 0), (L / 2 - .1, .26, 0), .56, .035, 'oldwood', tint=OAK * .62, cross=3); k.box((-L / 2, 0, -.38), (L / 2, h, .38)); y = h + .002
        # local +X runs toward the back wall (-z of the room)
        for i in range(3):                                                       # arrows in their clamps, one feather on, two to go
            with k.at((.62, y, .20 - i * .075)): [k.block((sx * .30, .03, 0), (.03, .06, .045), 'oldwood', tint=OAK * .9) for sx in (-1, 1)]
            with k.at((.25, y + .068, .20 - i * .075)): arrow(k, .78, [PALE, RUST * 1.1, GREY][i], head=False)
        for j, (cx_, t) in enumerate(((-.18, PALE), (.02, RUST * 1.1), (-.36, GREY))):
            for i in range(11): a = k.u(0, 6.283); q = abs(k.r.normal()) * .05; plume(k, (cx_ + np.cos(a) * q, y + .006 + i * .0035, .16 + np.sin(a) * q), (np.cos(a * 3), .04, np.sin(a * 3)), (0, 1, 0), k.u(.14, .20), .034, t * k.u(.9, 1.1), rows=5, bend=.05)
        for i in range(5): spool(k, (.98 + .065 * i, y, -.18 + .03 * (i % 2)), [RUST, GREEN * 1.4, BONE, SLATE, STRAW][i], 1.05)
        with k.at((-.62, y, .14), yaw=30, pitch=-90): k.tube([(-.10, 0, 0), (.0, 0, 0)], .011, 'oldwood', 8, n=6, tint=RUST); blade(k, .13, .022, tip=.5, x0=.0, fuller=False)
        jar(k, (-.62, y, -.12), .055, .11, CLAY, 'none'); [k.tube([(-.62, y + .06, -.12), (-.62 + .05 * (i - 1), y + .24, -.10 + .02 * i)], .004, 'oldwood', 6, n=3, tint=OAK) for i in range(3)]; lantern(k, (1.28, y, .14), 1.2, SOOT * 1.6, power=12); lantern(k, (-1.30, y, .16), 1.15, BRASS * .9, power=9)
        for i in range(26): k.block((k.u(-1.2, 1.3), y + .003, k.u(-.25, .32)), (k.u(.02, .06), .002, .005), 'oldwood', yaw=k.u(0, 360), tint=ASH * 1.1, cross=0, step=1., r=.0008)
        for i in range(4): k.block((-.95 + .60 * i, .36, 0), (.42, .17, .38), 'wicker', tint=STRAW * k.u(.65, .85), cross=3); standing_arrows(k, (-.95 + .60 * i, .28, 0), 0, .1)
    # pigeonholes of sorted feathers, between window and hearth
    with k.at((-W + .17, 0, -1.78), yaw=90):
        cols, rows, cw, rh = 5, 6, .215, .235; x0, y0 = -cols * cw / 2, 1.22
        k.block((0, y0 + rows * rh / 2, -.13), (cols * cw, rows * rh, .02), 'oldwood', tint=OAK * .62, cross=2, step=.5)
        for i in range(cols + 1): k.board((x0 + i * cw, y0, 0), (x0 + i * cw, y0 + rows * rh, 0), .27, .022, 'oldwood', up=(1, 0, 0), wear=1.2, tint=OAK * .78, step=.3)
        for j in range(rows + 1): k.board((x0 - .015, y0 + j * rh, 0), (-x0 + .015, y0 + j * rh, 0), .28, .022, 'oldwood', wear=1.2, tint=OAK * .80, step=.3)
        for i in range(cols):
            for j in range(rows):
                c = FLETCH[(i + j * 2) % 6] if j < 5 else [DOWN, GREY, PALE][i % 3]; px, py = x0 + (i + .5) * cw, y0 + j * rh + .018
                for q in range(13): plume(k, (px + k.u(-.075, .075), py + k.u(.0, .10), -.10), (k.u(-.12, .12), k.u(.0, .22), 1), (0, 1, 0), k.u(.23, .31), .050, np.clip(c * k.u(1.2, 1.5), 0, .95), HORN * 1.7 if q % 4 == 0 else None, rows=5)
    garland(k, (-W + .05, 3.42, -1.15), (-W + .1, 3.42, -2.45), 9, .20, .10)


def goose_bed(k):
    """The real goose, asleep in a basket as near the fire as it can get."""
    with k.at((-2.72, FL, .72), yaw=28):
        a = np.linspace(0, 2 * np.pi, 49)
        for i in range(5): r = .36 + .018 * i; k.tube(np.c_[np.cos(a) * r * 1.12, .03 + .036 * i + .008 * np.sin(a * 9 + i * np.pi), np.sin(a) * r * .86], .021, 'wicker', 8, n=49, tint=STRAW * k.u(.70, .92), caps=False, flip=None)
        with k.at((0, .03, 0)): k.cushion(.70, .52, .11, 'linen', A(.27, .31, .22), puff=.35)
        for i in range(60): q = k.u(0, 6.283); r = k.u(.2, .38); k.block((np.cos(q) * r, .11 + k.u(0, .03), np.sin(q) * r * .75), (k.u(.08, .16), .004, .005), 'oldwood', yaw=k.u(0, 360), tint=STRAW * k.u(.9, 1.15), cross=0, step=1., r=.001)
        with k.group('Goose', (0, .10, 0)), k.at((0, .095, 0), scale=1.05): sleeping_goose(k)
        k.box((-.42, 0, -.33), (.42, .35, .33)); k.spot('goose', (0, .4, 0))


# ------------------------------------------------------------------ the middle and the front

def horse(k):
    """The shaving horse, a stave under its foot half way to being a bow."""
    with k.at((-1.42, FL, -1.55), yaw=-12):
        k.board((0, .46, -.78), (0, .46, .80), .23, .07, 'oldwood', wear=2.2, tint=OAK * .78, cross=3, round=(.09, .09), gloss=1.5)
        for z in (-.60, .60): [k.board((sx * .24, 0, z * 1.12), (sx * .07, .44, z), .06, .055, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .64) for sx in (-1, 1)]
        k.board((0, .52, -.62), (0, .76, .06), .17, .045, 'oldwood', wear=1.8, tint=OAK * .82, cross=2); k.block((0, .60, -.12), (.10, .22, .06), 'oldwood', along=1, tint=OAK * .66)
        k.board((0, .12, -.02), (0, .92, -.24), .055, .045, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .70); k.block((0, .90, -.23), (.23, .11, .10), 'oldwood', wear=2., tint=OAK * .74, r=.02); k.tube([(-.17, .14, -.02), (.17, .14, -.02)], .017, 'oldwood', 9, n=3, tint=OAK * .8)
        k.sweep(np.c_[np.zeros(9), .60 + np.linspace(0, .42, 9) * .85 + .028, np.linspace(-.80, .62, 9)], np.stack([A([(-a, -.012), (a, -.012), (a * .7, .016), (-a * .7, .016)]) for a in np.linspace(.020, .030, 9)]), 'oldwood', (0, 1, 0), ASH * 1.5, crease=30.)
        with k.at((.02, .535, .50), yaw=70):                                     # the drawknife, put down
            k.board((-.15, 0, 0), (.15, 0, 0), .035, .006, 'metal', wear=.3, tint=STEEL * 1.1, r=.001); [k.tube([(s * .15, 0, 0), (s * .165, .0, .05), (s * .165, .01, .14)], [.006, .011, .013], 'oldwood', 8, n=8, tint=RUST, tips=True) for s in (-1, 1)]
        k.box((-.24, 0, -.85), (.24, .7, .85))
        for i in range(60):
            t = np.linspace(0, k.u(3, 9), 9); r = k.u(.010, .020)
            with k.at((k.r.normal() * .32, r + .002, -.1 + k.r.normal() * .5), yaw=k.u(0, 360)): k.sheet(np.stack([np.stack([np.cos(t) * r, np.sin(t) * r, t * 0 + w_ + t * .004], -1) for w_ in (0., k.u(.012, .022))]), 'oldwood', tint=ASH * k.u(1.3, 1.6))


def runner(k):
    """Along the counter, felted wool, trodden thin where people stand and haggle."""
    n, m = 34, 13; u, v = np.meshgrid(np.linspace(-.50, .50, m), np.linspace(-1.55, 1.45, n)); P = np.dstack([1.13 + u + .014 * np.sin(v * 3), FL + .010 + .006 * noise3(np.dstack([u, u * 0, v]).reshape(-1, 3), 5, 2.).reshape(u.shape) + .004, v]); e = (np.abs(u) > .40) | (np.abs(v + .05) > 1.38); band = (np.abs(np.abs(u) - .33) < .045) | (np.abs(np.abs(v + .05) - 1.27) < .05)
    t = lerp(np.broadcast_to(A(.29, .33, .26), P.shape), A(.42, .41, .36), (.30 * np.exp(-(u / .25) ** 2) * (1 + .5 * np.sin(v * 5)))[..., None]); k.sheet(P, 'damask', tint=np.clip(t, 0, 1), thick=.008)
    def band(x0, x1, z0, z1, tint, up=.004): nn, mm = max(2, int((z1 - z0) / .08)), max(2, int((x1 - x0) / .08)); U, V_ = np.meshgrid(np.linspace(x0, x1, mm), np.linspace(z0, z1, nn)); k.sheet(np.dstack([1.13 + U + .014 * np.sin(V_ * 3), FL + .015 + up + .006 * noise3(np.dstack([U, U * 0, V_]).reshape(-1, 3), 5, 2.).reshape(U.shape), V_]), 'damask', tint=tint)
    for g, w_, tn in ((.0, .07, A(.27, .30, .33)), (.085, .018, A(.60, .55, .45)), (.115, .008, A(.60, .55, .45))):
        a_, b_, c_, d_ = -.50 + g, .50 - g, -1.55 + g, 1.45 - g
        band(a_, a_ + w_, c_, d_, tn); band(b_ - w_, b_, c_, d_, tn); band(a_ + w_, b_ - w_, c_, c_ + w_, tn, .0042); band(a_ + w_, b_ - w_, d_ - w_, d_, tn, .0042)
    for q in range(7):                                                           # arrowheads down the middle
        zc = -1.15 + q * .37
        for s_ in (-1, 1): k.sheet(np.stack([A([(1.13 + s_ * t_ * .17 + .014 * np.sin(zc * 3), FL + .021, zc + t_ * .16 + o_) for t_ in np.linspace(0, 1, 5)]) for o_ in (0, .035)]), 'damask', tint=A(.55, .33, .22))
    for s in (-1.56, 1.46): [k.tube([(1.13 + x, FL + .012, s), (1.13 + x + k.u(-.01, .01), FL + .006, s + np.sign(s) * .06)], .004, 'linen', 4, n=3, tint=DOWN) for x in np.linspace(-.48, .48, 25)]


def speartree(k):
    """Spears and halberds in a ring round a post, heads up."""
    with k.at((-2.58, FL, 3.52)):
        k.lathe([(0, 0), (.42, 0), (.43, .02), (.42, .08), (.36, .10), (0, .10)], 'oldwood', 32, OAK * .74); k.lathe([(.055, .1), (.05, 1.2), (.06, 1.24), (.03, 1.34), (0, 1.36)], 'oldwood', 14, OAK * .7); a = np.linspace(0, 6.283, 41); k.sweep(np.c_[np.cos(a) * .27, a * 0 + 1.12, np.sin(a) * .27], A([(-.05, -.018), (.05, -.018), (.05, .018), (-.05, .018)]), 'oldwood', (0, 1, 0), OAK * .80, crease=40.); [k.board((0, 1.12, 0), (np.cos(q) * .24, 1.12, np.sin(q) * .24), .05, .03, 'oldwood', tint=OAK * .7) for q in np.linspace(0, 6.283, 5)[:-1]]
        for i, (kd, l, t) in enumerate((('leaf', 1.95, ASH), ('halberd', 1.80, ELM * 1.2), ('boar', 1.85, OAK * .9), ('trident', 1.80, YEW), ('leaf', 2.05, ELM), ('glaive', 1.70, ASH * .9), ('boar', 1.80, YEW), ('halberd', 1.90, OAK), ('leaf', 1.90, HORN * 2))):
            q = i * 2 * np.pi / 9 + .2; d = A(np.cos(q), 0, np.sin(q)); k.tube([d * .30 + [0, 1.10, 0], d * .345 + [0, 1.10, 0]], .010, 'leather', 6, n=3, tint=HIDE)
            with k.at(d * .325 + [0, .09, 0], yaw=-np.degrees(q)), k.at(roll=90 - 1.0): spear(k, l, kd, t, [STEEL, BLUED * 1.15, STEEL * .9][i % 3], [BRASS, SOOT * 1.6][i % 2], WRAPS[i % 5])
        k.box((-.38, 0, -.38), (.38, 1.8, .38))


def arrowstand(k):
    """Right of the door: a stepped drum of arrows, a dozen kinds."""
    with k.at((1.72, FL, 2.95)):
        for r, y, h in ((.36, 0, .34), (.235, .34, .24)): k.lathe([(0, y), (r, y), (r * 1.03, y + .02), (r, y + .04), (r, y + h - .05), (r * 1.05, y + h - .03), (r * 1.05, y + h - .008), (r * .96, y + h), (0, y + h)], 'oldwood', 36, OAK * .74); k.lathe([(r * 1.012, y + h * .40), (r * 1.03, y + h * .42), (r * 1.03, y + h * .56), (r * 1.012, y + h * .58)], 'oldwood', 36, GREEN * 1.05, flip=None)
        for n, r, y in ((26, .305, .17), (15, .185, .42)):
            for i in range(n):
                q = i * 2 * np.pi / n; c = FLETCH[(i * 6 // n + (n < 20) * 2) % 6]
                with k.at((np.cos(q) * r, y + .78, np.sin(q) * r), yaw=-np.degrees(q)), k.at(roll=-90 + k.u(-2, 2)): arrow(k, .78, c, PALE if i % 2 else None, head=False, band=[None, RUST, GREEN * 1.3][i % 3])
        with k.at((0, .58, 0)): standing_arrows(k, (0, -.08, 0), 7, .05, RUST * 1.1, 6., head=False)
        k.box((-.34, 0, -.34), (.34, 1.2, .34))


def arbalest(k):
    """Front right: crossbows on the wall, the great one on its stand."""
    x = W - .06
    for i, (y, z, l, w, hv, t) in enumerate(((2.92, 3.12, .84, .72, True, YEW), (2.36, 3.12, .78, .66, False, ELM * 1.2), (1.80, 3.12, .86, .74, True, OAK * .8))):
        for s in (-1, 1): k.tube([(x + .03, y - .05, 3.12 + s * .16), (x - .06, y - .05, 3.12 + s * .16), (x - .07, y - .02, 3.12 + s * .16)], .009, 'oldwood', 8, n=8, tint=OAK)
        with k.at((x - .06, y, 3.05), yaw=-90): crossbow(k, l, w, t, [SOOT * 1.4, STEEL, BLUED][i], BRASS if i != 1 else SOOT * 1.6, hv)
    k.board((x + .02, 3.26, 2.45), (x + .02, 3.26, 3.85), .09, .05, 'oldwood', up=(-1, 0, 0), tint=OAK * .8)
    with k.at((3.30, FL, 3.52), yaw=140):
        for q in (90, 210, 330): a = np.radians(q); k.board((0, .92, 0), (np.cos(a) * .42, 0, np.sin(a) * .42), .07, .06, 'oldwood', up=(0, 0, 1), wear=1.8, tint=OAK * .72, taper=.8)
        k.lathe([(0, .88), (.09, .88), (.095, .94), (.05, .97), (.045, 1.06), (0, 1.06)], 'metal', 16, SOOT * 1.6)
        with k.at((0, 1.13, 0), roll=9), k.at(pitch=-90): crossbow(k, 1.35, 1.30, OAK * .74, SOOT * 1.6, BRASS, True)
        with k.at((-.05, 1.185, 0), roll=9): k.tube([(.10, 0, 0), (.66, 0, 0)], .010, 'oldwood', 7, n=3, tint=ASH); k.tube([(.66, 0, 0), (.70, 0, 0), (.80, 0, 0)], [.012, .018, .002], 'metal', 6, n=6, tint=STEEL)
        k.box((-.36, 0, -.36), (.36, 1.2, .36))
    with k.at((3.86, FL, 2.62), yaw=-90): k.block((0, .19, 0), (.62, .36, .40), 'oldwood', wear=2., tint=OAK * .66, r=.02, cross=4); strap(k, [(-.32, .19, .205), (.32, .19, .205)], .05, .007, BLACK * 1.4, 7); k.box((-.32, 0, -.21), (.32, .5, .21)); [k.tube([(-.24 + i * .035, .40 + .02 * (i % 2), -.16), (-.22 + i * .035, .40 + .02 * (i % 2), .20)], .008, 'oldwood', 6, n=2, tint=ASH * k.u(.8, 1.1)) for i in range(14)]


def front(k):
    """Over the door the straw face with the split arrow; coats and a bench beside it."""
    with k.at((0, 4.62, D - .10), yaw=180):
        butt(k, .74, .14, 1.2)
        with k.at((.03, -.02, .36), yaw=90 + 8, roll=4): arrow(k, .60, PALE, RUST, head=False, r=.007)
        with k.at((-.02, .02, .42), yaw=90 - 4, roll=-3): arrow(k, .62, RUST * 1.2, PALE, head=False, r=.007)
        for s in (-1, 1): k.tube([(s * .5, .55, -.02), (s * .3, 1.35, .0)], .010, 'linen', 6, n=4, tint=HIDE)
        for s in (-1, 1):
            with k.at((s * 1.42, -.10, .05), roll=s * 14): feather_fan(k, 11, .52, PALE, 62, HORN * 1.7)
    for i, (x, l, kd) in enumerate(((-3.92, 1.95, 'leaf'), (-3.72, 1.85, 'glaive'), (-3.52, 2.05, 'boar'), (-3.32, 1.95, 'trident'))):
        with k.at((x, FL + .06, D - .30), yaw=0), k.at(pitch=5), k.at(roll=90): spear(k, l, kd, [ASH, ELM * 1.2, YEW, OAK][i], [STEEL, STEEL * .9, BLUED * 1.2, STEEL][i], BRASS, WRAPS[(i + 2) % 5])
    k.board((-4.08, 1.42, D - .16), (-3.14, 1.42, D - .16), .09, .06, 'oldwood', tint=OAK * .72); k.board((-4.08, .05 + FL, D - .28), (-3.14, .05 + FL, D - .28), .16, .10, 'oldwood', tint=OAK * .66); k.box((-4.14, 0, D - .42), (-3.1, 1.8, D))
    # somewhere to sit and wait, a bow case and hood left on it
    with k.at((-3.72, FL, 3.05), yaw=90):
        k.board((-.62, .43, 0), (.62, .43, 0), .34, .055, 'oldwood', wear=1.9, tint=OAK * .84, cross=3); [k.board((s * .50, 0, z * 1.3), (s * .47, .41, z), .06, .05, 'oldwood', up=(0, 0, 1), tint=OAK * .7) for s in (-1, 1) for z in (-.11, .11)]; k.box((-.62, 0, -.18), (.62, .45, .18))
        with k.at((-.22, .46, 0)): k.cushion(.42, .32, .08, 'quilt', A(.27, .31, .22), puff=.3)
        with k.at((.32, .46, .0), yaw=20): quiver(k, HIDE * .9, PALE, .30, .05, strap_=False) if False else k.cushion(.30, .26, .10, 'linen', RUST * .95, puff=.5)


def overhead(k):
    """The house's goose, and lamps in wheels of arrows."""
    with k.at((0, 4.42, .10), yaw=-14, roll=-7, pitch=-6): carved_goose(k, 3.3)
    k.lamp((.2, 3.45, .5), (1, .66, .32), 12, size=.12)
    for x, z, y in ((-.55, .5, .03), (.55, .35, .20), (0, -.4, .10)): k.tube([(x, 4.55 + y, z), (x * .6, TOP - .12, z * .8)], .006, 'linen', 6, n=3, tint=HIDE)
    for z, y in ((-2.35, 2.92), (3.05, 3.12)):
        with k.at((0, y, z)):
            a = np.linspace(0, 6.283, 49); k.sweep(np.c_[np.cos(a) * .46, a * 0, np.sin(a) * .46], A([(-.035, -.022), (.035, -.022), (.035, .022), (-.035, .022)]), 'oldwood', (0, 1, 0), OAK * .72, crease=40.); k.lathe([(0, -.05), (.05, -.04), (.07, 0), (.05, .04), (0, .05)], 'oldwood', 14, OAK * .7)
            for i in range(18): q = i * 2 * np.pi / 18; c = [PALE, RUST * 1.1, GREY][i % 3]; 
            for i in range(18):
                q = i * 2 * np.pi / 18
                with k.at((np.cos(q) * .84, .0, np.sin(q) * .84), yaw=-np.degrees(q) + 180): arrow(k, .78, [PALE, RUST * 1.1, GREY][i % 3], r=.006)
            for i in range(6): q = i * np.pi / 3 + .26; lantern(k, (np.cos(q) * .46, .022, np.sin(q) * .46), 1.0, BRASS * .9, power=9)
            for i in range(3): q = i * 2.094; chain(k, (np.cos(q) * .46, .02, np.sin(q) * .46), (0, .62, 0), .011, .0028)
            chain(k, (0, .62, 0), (0, .70, 0), .011, .003)
    for s in (-1, 1): chain(k, (s * 2.12, TOP - .46, 0), (s * 2.12, 3.72, 0), .012, .003); lantern(k, (s * 2.12, 3.34, 0), 1.45, BRASS * .9, power=26)      # and two to see it by
    for a, b, n in (((-W + .3, 3.42, 2.35), (-1.0, 3.40, 2.35), 9), ((W - .4, 3.42, -2.35), (1.2, 3.42, -2.35), 9)): garland(k, a, b, n, .22, .14)


def litter(k):
    """Shavings under the tiller, straw, a feather or two that got away."""
    for i in range(110):
        x, z = -2.9 + k.r.normal() * .42, 1.6 + k.r.normal() * .75
        if abs(x) > W - .1 or z > D: continue
        t = np.linspace(0, k.u(3, 9), 9); r = k.u(.010, .020); 
        with k.at((x, FL + r, z), yaw=k.u(0, 360)): k.sheet(np.stack([np.stack([np.cos(t) * r, np.sin(t) * r, t * 0 + w_ + t * .004], -1) for w_ in (0., k.u(.012, .022))]), 'oldwood', tint=ASH * k.u(.95, 1.2))
    for i in range(16): a = k.u(0, 6.283); plume(k, (k.u(-3.2, 1.5), FL + .006, k.u(-3.6, 3.6)), (np.cos(a), .02, np.sin(a)), (0, 1, 0), k.u(.10, .18), .035, k.pick([PALE, GREY, DOWN]), rows=5, bend=-.1)


def make(k):
    global OAK
    lantern_ = globals()['lantern']; globals()['lantern'] = lambda k, *a, power=9, **kw: lantern_(k, *a, power=power * (.62 if power < 20 else .9), **kw)
    base = OAK; woods = dict(shell=(.66, .70, .74), gallery=(.80, .80, .80), counter=(1.02, .96, .84), bowwall=(.86, .82, .74), bench=(1.02, 1.04, 1.02), hearth=(.62, .60, .60), speartree=(.70, .62, .56), arrowstand=(.80, .70, .60), overhead=(.62, .64, .66), steambox=(.78, .80, .80), front=(.80, .74, .66))      # smoke-dark over one's head, silvered posts, honey where hands go
    for f in (shell, gallery, bowwall, counter, corner, hearth, steambox, bench, goose_bed, horse, runner, speartree, arrowstand, arbalest, front, overhead, litter): OAK = base * A(woods.get(f.__name__, (1, 1, 1))); f(k)
    OAK = base
    if False: shell(k); gallery(k); bowwall(k); counter(k); corner(k); hearth(k); steambox(k); bench(k); goose_bed(k); horse(k); runner(k); speartree(k); arrowstand(k); arbalest(k); front(k); overhead(k); litter(k)
    from smithing import age
    age(k, soot=[((-3.9, 1.35, HEARTH), .7, .30), ((-3.2, .05, HEARTH), 1.0, .10)], path=((0, 4.4), (0, 1.6), (.75, .2), (.3, -1.6), (0, -3.6)), wall=.20)
    hands(k); k.spot('keeper', (3.05, FL, -.05)); k.spot('range', (0, FL, -D + .80))
