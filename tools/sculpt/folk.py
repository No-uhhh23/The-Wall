"""What people wear who don't fight: ten everyday outfits, the wool in them dyed per person
(CharacterLook.set_garb), and the few things only one person owns (who_*, CharacterLook.own)."""
from garments import *

# "cloth" of this hue takes the wearer's dye, darker or lighter as it is here
LINEN, WOOL, DARK, HIDE = "#a0957d", "#7a4a36", "#583527", "#54412e"
EDGE = "#352d25"
BRASS, IRON, HORN = "#8a6c3a", "#5e5f60", "#8f8064"


def folk(o):
    """Everybody's trousers and work boots."""
    o.wear(.7, .8, tone=0); o.trousers("#5c5244", v1=1.33, loose=.012, kind="cloth"); o.boots("#5d442e", top=1.26, sole="#2a1d14", kind="leather", cuff="#4e3c2a", strap="#3a2a1c")


RUCK = lambda a, v: .0048 * np.maximum(creases(a, v * 8.5 + .4 * np.sin(np.radians(a) * 3), .6), 0) * np.exp(-((v - .33) / .13) ** 2)      # cloth gathers above the belt


def sark(o, col=LINEN, v1=1.99, **kw):
    """A plain shirt, full in the sleeve, turned back at the wrist, its collar lying open."""
    o.shirt(col, v0=.02, kind="cloth"); o.sleeves(col, v1=v1, puff=.008, cuff=.004, off=.0095 if o.girl else .0075, fold=.0060, kind="cloth", **kw)
    with both(o.chest): o.chest.wrap(o.A, v1 - .19, v1 - .005, off=lambda a, v: .0150 + .002 * np.sin(np.radians(a) * 5), nu=16, nv=3, col=col, kind="cloth", back=True)
    o.chest.wrap(o.c.collar(low=.905, h=.046, lean=.75), -.35, 1.0, 20, 340, off=lambda a, v: .003 + .002 * np.sin(np.radians(a) * 3), nu=32, nv=5, col=col, kind="cloth", back=True, edges="bs", bone={"chest": .8, "neck": .2})


def folk_smith(o):
    """Shirt sleeves and a long leather apron on crossed straps: scorched at the hem, mended twice."""
    o.wear(.8, .6, tone=0); sark(o); H2 = "#6d5539"
    o.chest.wrap(o.T, .10, .93, off=.0135, nu=40, nv=14, col=WOOL, kind="cloth", edges="")                       # a dyed jerkin under it
    o.chest.panel(o.T, [(0, .80, 1), (26, .80, 1), (34, .62), (52, .40), (62, .22, 1), (0, .16, 1)], sym=True, off=.0185, bulge=.004, col=HIDE, tc=H2, tw=.005, tm=0, kind="leather", back=True)
    S = o.c.drape(top=.19, length=.54, flare=.06, off=.022, folds=9, amp=.020, seed=3, gather=.1)
    o.chest.wrap(S, 0, lambda a: .97 - .12 * (np.abs(a) / 62) ** 4 + .02 * np.sin(np.radians(a) * 9), -62, 62, off=.003, nu=34, nv=14, edges="bs", col=HIDE, col2="#2e2118", gp=3.5, tc=H2, tw=.005, tm=0, kind="leather", back=True, bone=o.SK)
    with both(o.chest):
        o.chest.panel(o.T, [(21, .77, 1), (27, .77, 1), (40, .95, 1), (33, .96, 1)], off=.0175, col=HIDE, kind="leather", res=.010); o.chest.line(o.T, [(36, .955), (90, .985), (140, .93), (180, .70), (222, .24)], off=.018, r=.0070, col=HIDE, kind="leather")
        o.chest.stud(*[x[0] for x in o.T.at(24, .775, .022)], .006, col=BRASS)
    o.belt("#4a3626", v=.20, w=.026, buckle=IRON, off=.026); o.chest.panel(S, [(16, .10, 1), (44, .10, 1), (42, .36, 1), (18, .36, 1)], off=.010, bulge=.006, col="#5c4430", tc=H2, tw=.003, tm=0, kind="leather", bone=o.SK)
    o.patch(o.chest, S, -24, .56, 11, .10, "#7c6042", tilt=5, off=.006, bone=o.SK, kind="leather"); o.patch(o.chest, o.T, -20, .50, 9, .055, "#59422e", tilt=-4, off=.019, kind="leather"); o.slope()


def folk_vest(o):
    """An open-necked shirt, a wool waistcoat laid over double, horn buttons, a leather belt."""
    o.wear(.65, .5, tone=0); sark(o)
    o.chest.wrap(o.T, .10, .93, 58, 302, off=lambda a, v: .0105 + .012 * ss(.55, .85, v) + RUCK(a, v), nu=36, nv=30, col=WOOL, kind="cloth", edges="b", tc=EDGE, tw=.004, tm=0)
    for sg, off in ((-1, .0110), (1, .0140)): o.chest.panel(o.T, [(sg * -14, .30, 1), (sg * -8, .62, 1), (sg * 26, .95, 1), (sg * 64, .95), (sg * 72, .74), (sg * 78, .54), (sg * 70, .12, 1), (sg * 6, .02, 1), (sg * -12, .10, 1)], off=off, col=WOOL, tc=EDGE, tw=.004, tm=0, kind="cloth")
    with both(o.chest): o.chest.panel(o.T, [(8, .60, 1), (22, .70), (34, .90, 1), (24, .955, 1)], off=.0175, thick=.0022, col=DARK, kind="cloth", res=.013)
    for v in (.20, .31, .42, .53): o.chest.studs(o.T, [(-5, v), (12, v)], off=.019, r=.0055, col=HORN, kind="bone")
    o.coat(WOOL, length=.17, a0=8, flare=.06, off=.014, folds=7, amp=.012, kind="cloth", tc=EDGE, tw=.004, tm=0, hem=lambda a: .92 + .08 * point(a, 30, 40)); o.belt("#4a3626", v=.17, w=.030, tilt=.03, buckle=BRASS, off=.021); o.slope()


def _gown(o, sleeve=WOOL, turned=True):
    F = dict(folds=15, amp=.040, seed=211, kind="cloth", split=False, edges="b")
    o.shirt(WOOL, kind="cloth"); o.sleeves(sleeve, v1=1.99, off=.0095 if o.girl else .0075, puff=.010, cuff=.010, fold=.0060, kind="cloth")
    if turned:
        with both(o.chest): o.chest.wrap(o.A, 1.76, 1.99, off=lambda a, v: .0165 + .003 * ss(1.99, 1.80, v), nu=18, nv=3, col=LINEN, kind="cloth", back=True)
    o.coat(WOOL, length=.86, a0=0, flare=.17, hem=lambda a: .985 + .012 * np.sin(np.radians(a) * 7), **F)
    o.chest.wrap(o.c.collar(low=.945, h=.036, lean=.30, r0=.073, rz=.066), -.45, 1.0, off=.003, nu=32, nv=6, col=LINEN, kind="cloth", back=True, edges="t", bone={"chest": .7, "neck": .3})


def _apron(o, col=LINEN, w=44, length=.62, seed=5):
    S = o.c.drape(top=.20, length=length, flare=.13, off=.032, folds=13, amp=.030, seed=seed, gather=.2)
    o.chest.wrap(S, 0, lambda a: .985 - .10 * (np.abs(a) / w) ** 4, -w, w, off=.004, nu=32, nv=14, edges="bs", col=col, tc="#8d8168", tw=.004, tm=0, kind="cloth", back=True, bone=o.SK)
    o.belt(col, v=.20, w=.024, buckle=None, off=.024, kind="cloth"); q = o.T.at(176, .20, .032)[0][0]
    for x, l in ((-.018, .20), (.020, .25)): o.chest.blade([tuple(q) + (.010, .003), tuple(q + [x, -l * .4, -.012]) + (.015, .0016), tuple(q + [x * 1.7, -l, -.022]) + (.014, .0012)], (0, 0, -1), n=10, col=col, kind="cloth", bone=o.SK)
    return S


def folk_gown(o):
    """A long wool gown with a laced bodice and a linen apron, its bow hanging behind."""
    o.wear(.6, .6, tone=0); _gown(o)
    with both(o.chest): o.chest.panel(o.T, [(9, .20, 1), (8, .60, 1), (30, .74), (62, .70, 1), (90, .60), (92, .22, 1)], off=.0125, bulge=.002, col=DARK, tc=EDGE, tw=.004, tm=0, kind="cloth"); o.chest.panel(o.T, [(176, .22, 1), (172, .64, 1), (140, .70), (90, .60, 1), (92, .22, 1)], off=.0118, col=DARK, tc=EDGE, tw=.004, tm=0, kind="cloth")
    for i in range(5): v = .27 + .07 * i; o.chest.line(o.T, [(-10, v), (0, v + .03), (10, v + .06)], off=.018, r=.0019, col=LINEN, kind="cloth"); o.chest.line(o.T, [(10, v), (0, v + .03), (-10, v + .06)], off=.0185, r=.0019, col=LINEN, kind="cloth")
    _apron(o); o.slope()


def folk_shawl(o):
    """The same gown under a wide knitted shawl, crossed over the breast and tucked in at the back, with a fringe."""
    o.wear(.6, .6, tone=0); _gown(o, turned=False); _apron(o, col="#7d745f", w=36)
    def f(P):
        H = o.H; v = (P[:, 1] - H.hip) / o.c.L; t = (P - H.sh) @ H.down / H.d["upper"]; x = np.abs(P[:, 0]); front = P[:, 2] > 0
        low = np.where(front, .50 + 1.3 * x, .30 + 1.9 * x); high = np.where(front, .985 - .9 * np.clip(.055 - x, 0, 1), 1.0)
        return ss(low, low + .03, v) * ss(high + .012, high - .012, v) * ss(.52, .46, t)
    P, N, I = o.c.shell(("chest", "shoulder", "spine", "neck"), f, grow=.0185, h=.012); P = P + N * (.003 * np.sin(P[:, 1] * 160 + 60 * np.abs(P[:, 0])))[:, None]
    with both(o.chest): o.chest.add(P, N, I, DARK, uv=np.stack([P[:, 0], P[:, 1] + P[:, 2] * .7], 1), kind="cloth", pat="twill")
    for sg, off in ((-1, .023), (1, .027)): o.chest.panel(o.T, [(sg * 44, .93, 1), (sg * 62, .84, 1), (sg * 20, .52), (sg * -34, .30, 1), (sg * -40, .40, 1), (sg * 8, .66)], off=off, bulge=.004, col=DARK, kind="cloth", pat="twill", res=.018)
    r = np.random.default_rng(3)
    for i in range(23):
        a = 118 + 124 * i / 22.; x = abs(np.sin(np.radians(a))) * .13; v = .305 + 1.9 * x * .9; q, n = o.T.at(a, v, .024); q, n = q[0], n[0]
        if v < .62: o.chest.tube([tuple(q) + (.0030,), tuple(q + n * .004 + [0, -.022, 0]) + (.0036,), tuple(q + n * .003 + [0, -.044 - .012 * r.random(), 0]) + (.0022,)], 5, 6, col=DARK, kind="cloth")
    o.slope()


def folk_kirtle(o):
    """A sleeveless overgown pinned at the shoulders over a full linen shift, its skirt kilted up on one side."""
    o.wear(.6, .6, tone=0); L2 = "#8d826c"
    sark(o); o.coat(L2, length=.88, a0=0, flare=.16, folds=15, amp=.036, seed=221, kind="cloth", split=False, edges="b", hem=lambda a: .98 + 0 * a)
    o.chest.wrap(o.T, .12, lambda a: .80 + .10 * np.abs(np.sin(np.radians(a))) ** 6, off=lambda a, v: .0115 + .6 * RUCK(a, v), nu=48, nv=16, col=WOOL, kind="cloth", edges="t", tc=EDGE, tw=.006, tm=0)
    with both(o.chest):
        o.chest.panel(o.T, [(24, .76, 1), (40, .78, 1), (50, .97, 1), (36, .98, 1)], off=.0135, col=WOOL, tc=EDGE, tw=.003, tm=0, kind="cloth", res=.012); o.chest.panel(o.T, [(150, .78, 1), (134, .80, 1), (128, .97, 1), (144, .98, 1)], off=.0135, col=WOOL, tc=EDGE, tw=.003, tm=0, kind="cloth", res=.012)
        q, n = o.T.at(33, .775, .019); o.chest.gem(q[0], n[0], r=.0105, h=.005, col=HORN, setting=BRASS, glow=0.)
    S = o.coat(WOOL, length=.80, a0=0, flare=.18, off=.024, folds=13, amp=.042, seed=222, kind="cloth", split=False, edges="b", tc=EDGE, tw=.008, tm=0, hem=lambda a: .96 - .34 * np.exp(-((np.asarray(a, float) % 360 - 52) / 34) ** 2)); q = S.at(52, .10, .010)[0][0]; o.chest.blade([tuple(q + [0, .03, 0]) + (.012, .010), tuple(q) + (.030, .018), tuple(q - [0, .05, 0]) + (.016, .012), tuple(q - [0, .085, 0]) + (.003, .003)], (.7, 0, .7), n=9, col=WOOL, kind="cloth", bone=o.SK)
    o.belt("#4a3626", v=.21, w=.022, buckle=BRASS, off=.026); o.slope()


def folk_coat(o):
    """A trader's coat worn open over a waistcoat of its own darker wool, collar soft, pockets deep, one button missing."""
    o.wear(.65, .6, tone=0); V = "#5d5342"
    o.shirt(LINEN, kind="cloth"); o.sleeves(WOOL, v1=1.99, off=.0095 if o.girl else .0075, puff=.006, cuff=.012, fold=.0062, kind="cloth")
    with both(o.chest): o.chest.wrap(o.A, 1.72, 1.99, off=lambda a, v: .0165 + .004 * ss(1.99, 1.8, v), nu=18, nv=3, col=DARK, kind="cloth", back=True)
    o.chest.panel(o.T, [(0, .74, 1), (26, .92, 1), (44, .60), (40, .10, 1), (0, .04, 1)], sym=True, off=.0085, col=V, tc="#443c30", tw=.003, tm=0, kind="cloth", pat="twill"); o.chest.studs(o.T, [(0, v) for v in (.14, .24, .34, .54, .64)], off=.013, r=.0052, col=HORN, kind="bone")
    o.chest.wrap(o.T, .12, .96, 34, 326, off=lambda a, v: .0140 + RUCK(a, v), nu=36, nv=30, col=WOOL, kind="cloth", edges="s", tc=EDGE, tw=.004, tm=0); o.lapels(DARK, None, w=14, v0=.34, at=22, off=.0185, kind="cloth")
    S = o.coat(WOOL, length=.72, a0=30, flare=.12, folds=11, amp=.036, seed=231, kind="cloth", tc=EDGE, tw=.004, tm=0, lining="#4a4234", hem=lambda a: .95 + .05 * point(a, 150, 90)); o.collar(WOOL, h=.060, gap=34, lean=.95, tc=EDGE, tm=0, kind="cloth", back=.2, peak=.25)
    o.belt("#4a3323", v=.20, w=.028, buckle=BRASS, off=.022)
    with both(o.chest): F = o.c.skirt(top=.16, length=.30, flare=.10, off=.030); o.chest.panel(F, [(50, .24, 1), (84, .22, 1), (85, .40, 1), (68, .45), (50, .42, 1)], off=.004, bulge=.003, col=DARK, kind="cloth", bone=o.SK, res=.02)
    o.slope()


def folk_greatcoat(o):
    """A heavy double-breasted coat to the calf, a short cape over the shoulders, deep cuffs, a half belt behind."""
    o.wear(.7, .7, tone=0); o.shirt(LINEN, kind="cloth"); o.sleeves(WOOL, v1=1.99, off=.0105 if o.girl else .0085, puff=.006, fold=.0060, kind="cloth")
    with both(o.chest): o.chest.wrap(o.A, 1.62, 1.98, off=lambda a, v: .0165 + .006 * ss(1.98, 1.64, v), nu=20, nv=4, col=DARK, tc=BRASS, tw=.0022, kind="cloth", back=True); o.chest.studs(o.A, [(150, 1.72), (150, 1.86)], off=.024, r=.005, col=BRASS)
    o.chest.wrap(o.T, .12, .96, 58, 302, off=lambda a, v: .0125 + .5 * RUCK(a, v), nu=34, nv=26, col=WOOL, kind="cloth", edges="")
    for sg, off in ((-1, .0120), (1, .0155)): o.chest.panel(o.T, [(sg * -27, .14, 1), (sg * -27, .60), (sg * -17, .84, 1), (sg * 14, .96, 1), (sg * 62, .93), (sg * 74, .66), (sg * 78, .44), (sg * 70, .12, 1)], off=off, col=WOOL, tc=EDGE, tw=.004, tm=0, kind="cloth")
    for v in (.24, .38, .52, .66): o.chest.studs(o.T, [(-19, v), (21, v)], off=.0205, r=.0068, col=BRASS)
    o.coat(WOOL, length=.92, a0=9, flare=.16, folds=12, amp=.042, seed=241, kind="cloth", tc=EDGE, tw=.005, tm=0, vent=.08, lining="#3d362c", hem=lambda a: .96 + .04 * point(a, 178, 90))
    C = o.c.cape(top=.965, length=.29, width=.190, flare=.050, depth=.112, trail=.02, folds=8, amp=.010, seed=6); o.chest.wrap(C, 0, lambda a: .95 + .05 * np.cos(np.radians(a) * 2), -90, 90, off=0, nu=44, nv=8, edges="bs", col=WOOL, tc=EDGE, tw=.005, tm=0, kind="cloth", back=True, drape=2, sway=lambda u, t: .05 * t, bone={"chest": 1.})
    with both(o.chest): o.chest.wrap(o.A, -.14, .34, -118, 118, off=lambda a, v: .013 + .014 * ss(-.1, .34, v) + .003 * np.sin(np.radians(a) * 5) * ss(0, .3, v), nu=28, nv=7, col=WOOL, tc=EDGE, tw=.005, tm=0, kind="cloth", edges="b", back=True, bone=SH)
    o.collar(DARK, h=.074, gap=28, lean=.72, kind="cloth", back=.25, peak=.2); o.chest.wrap(o.T, .22, .28, 128, 232, off=.020, nu=18, nv=2, col=DARK, kind="cloth", edges="bst"); o.chest.studs(o.T, [(134, .25), (226, .25)], off=.026, r=.0065, col=BRASS); o.belt("#3f2d20", v=.18, w=.030, buckle=BRASS, off=.024); o.slope()


def folk_robe(o):
    """A scholar's robe: lapped over, wide in the sleeve, a woven sash, a hood lying down the back."""
    o.wear(.6, .5, tone=0); o.shirt(WOOL, kind="cloth"); o.sleeves(LINEN, v0=.75, v1=1.95, puff=.004, fold=.005, kind="cloth"); o.chest.panel(o.T, [(0, .62, 1), (14, .80), (34, .97, 1), (0, .97, 1)], sym=True, off=.0062, col=LINEN, kind="cloth", res=.016)
    for sg, off in ((-1, .0100), (1, .0130)): o.chest.panel(o.T, [(sg * -22, .16, 1), (sg * -10, .50), (sg * 10, .76), (sg * 25, .95, 1), (sg * 56, .91), (sg * 76, .66), (sg * 82, .44), (sg * 70, .14, 1)], off=off, col=WOOL, tc=EDGE, tw=.012, tm=0, kind="cloth")
    o.chest.wrap(o.T, .14, .95, 70, 290, off=lambda a, v: .0095 + .5 * RUCK(a, v), nu=32, nv=22, col=WOOL, kind="cloth", edges="")
    with both(o.chest): o.chest.wrap(o.A, -.12, lambda a: 1.50 + .30 * point(a, 180, 120), off=lambda a, v: .0155 + .044 * ss(.6, 1.7, v) * (1.10 - .80 * np.cos(np.radians(a))) + .005 * np.sin(np.radians(a) * 5 + 2 * v) * ss(.3, 1.3, v), nu=36, nv=16, col=WOOL, tc=EDGE, tw=.014, tm=0, kind="cloth", back=True, inside="#5a5040", edges="b", bone=lambda P: (lambda t: {"shoulder_*": 1 - t, "elbow_*": t})(ss(.55, 1.05, ((np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - o.H.sh) @ o.H.down) / o.H.d["upper"])))
    o.coat(WOOL, length=.93, a0=14, flare=.162, folds=14, amp=.040, seed=251, nu=52, split=False, kind="cloth", tc=EDGE, tw=.012, tm=0, hem=lambda a: .97 + 0 * a)
    for v, t, c in ((.225, .010, "#6d6048"), (.185, -.012, "#5a4e3a")): o.chest.wrap(o.T, lambda a, v=v, t=t: v - .024 + t * np.sin(np.radians(a)), lambda a, v=v, t=t: v + .024 + t * np.sin(np.radians(a)), off=.024, nu=40, nv=3, col=c, kind="cloth", pat="twill")
    # the hood, empty, a soft bag between the shoulder blades
    o.chest.wrap(o.c.collar(low=.875, h=.070, lean=.80, back=.4, r0=.084, rz=.080), -.35, 1.0, 26, 334, off=lambda a, v: .008 + .005 * np.sin(np.radians(a) * 4 + v * 5), nu=36, nv=7, col=WOOL, kind="cloth", back=True, edges="s", bone={"chest": .95, "neck": .05})
    a_ = o.T.at(180, .93, .020)[0][0]; o.chest.blade([tuple(a_ + [0, .012, .02]) + (.075, .016), tuple(a_ + [0, -.02, -.026]) + (.088, .026), tuple(a_ + [0, -.09, -.040]) + (.070, .026), tuple(a_ + [0, -.160, -.030]) + (.030, .016), tuple(a_ + [0, -.205, -.018]) + (.003, .004)], (0, .2, -1), soft=.5, n=16, col=WOOL, kind="cloth", bone="chest"); o.slope()


def folk_jacket(o):
    """A short hard-worn jacket, more pockets than a coat has room for, elbows and collar in leather."""
    o.wear(.95, .7, tone=0); V = "#6d6048"; Lt = "#4a3626"
    sark(o); o.sleeves(WOOL, v1=1.74, off=.012 if o.girl else .0105, puff=.006, cuff=.003, fold=.0060, kind="cloth")
    with both(o.chest): o.chest.panel(o.A, [(150, .80, 1), (212, .80, 1), (214, 1.10), (181, 1.22), (148, 1.10)], off=.022, bulge=.002, col=Lt, kind="leather", res=.015, bone=lambda P: (lambda t: {"shoulder_*": 1 - t, "elbow_*": t})(ss(.75, 1.2, ((np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - o.H.sh) @ o.H.down) / o.H.d["upper"])))
    o.chest.wrap(o.T, .08, .96, 40, 320, off=lambda a, v: .0135 + .7 * RUCK(a, v), nu=36, nv=28, col=WOOL, kind="cloth", edges="bs", tc=EDGE, tw=.005, tm=0)
    for sg, off in ((-1, .0125), (1, .0160)): o.chest.panel(o.T, [(sg * -6, .10, 1), (sg * -4, .56), (sg * 12, .80), (sg * 26, .955, 1), (sg * 46, .95, 1), (sg * 60, .70), (sg * 60, .30), (sg * 52, .07, 1)], off=off, col=WOOL, tc=EDGE, tw=.004, tm=0, kind="cloth")
    for v in (.16, .30, .44, .58): q, n = o.T.at(4, v, .023); o.chest.tube([tuple(q[0] - [.011, 0, 0]) + (.0024,), tuple(q[0]) + (.0044,), tuple(q[0] + [.011, 0, 0]) + (.0024,)], 6, 7, up=tuple(n[0]), col=HORN, kind="bone")
    for a, v, w, h in ((34, .34, 12, .070), (-36, .33, 12, .070), (36, .64, 11, .055), (-60, .55, 9, .050)): o.chest.panel(o.T, [(a - w, v + h, 1), (a + w, v + h, 1), (a + w * .95, v - h, 1), (a - w * .95, v - h, 1)], off=.0205, bulge=.005, col=DARK, kind="cloth", res=.016); o.chest.panel(o.T, [(a - w * 1.05, v + h * 1.1, 1), (a + w * 1.05, v + h * 1.1, 1), (a + w, v + h * .4, 1), (a, v + h * .15), (a - w, v + h * .4, 1)], off=.0265, thick=.002, col=Lt, kind="leather", res=.014); o.chest.studs(o.T, [(a, v + h * .42)], off=.031, r=.0038, col=BRASS)
    o.collar(Lt, h=.066, gap=30, lean=.80, kind="leather", back=.25, peak=.35); o.patch(o.chest, o.T, 150, .46, 12, .07, "#6a5f48", tilt=5, off=.0165); o.belt(Lt, v=.12, w=.034, tilt=.03, buckle=BRASS, off=.026); o.belt("#5d442e", v=.19, w=.018, tilt=-.05, buckle=None, off=.025); o.slope()


def folk_smock(o):
    """A countryman's smock: linen gathered into a stitched yoke, a dyed waistcoat over it hanging open, hem to the thigh."""
    o.wear(.8, 1., tone=0); C = "#8d8168"
    o.shirt(C, v0=.02, kind="cloth"); o.sleeves(C, v1=1.90, puff=.014, cuff=.004, off=.0095, fold=.0070, kind="cloth")
    o.chest.wrap(o.T, .10, .95, off=lambda a, v: .0100 + .0035 * np.sin(np.radians(a) * 26) * ss(.74, .56, v) + .012 * ss(.6, .2, v), nu=110, nv=14, col=C, kind="cloth", edges=""); o.coat(C, length=.40, a0=0, flare=.10, folds=17, amp=.026, seed=261, split=False, off=.020, kind="cloth", hem=lambda a: .95 + .03 * np.sin(np.radians(a) * 5))
    for v in (.76, .71, .66): o.chest.line(o.T, [(a, v + .008 * (-1) ** i) for i, a in enumerate(range(-44, 45, 8))], off=.0155, r=.0014, col="#5a4e3a", kind="cloth", n=44, sides=3)
    o.chest.wrap(o.T, .12, .94, 44, 316, off=lambda a, v: .0185 + RUCK(a, v), nu=36, nv=24, col=WOOL, kind="cloth", edges="bs", tc=EDGE, tw=.005, tm=0)
    with both(o.chest): o.chest.panel(o.T, [(32, .10, 1), (30, .55), (30, .94, 1), (62, .94), (74, .72), (72, .10, 1)], off=.0195, col=WOOL, tc=EDGE, tw=.005, tm=0, kind="cloth")
    o.chest.wrap(o.c.collar(low=.905, h=.050, lean=.85), -.35, 1.0, 14, 346, off=.004, nu=32, nv=5, col=C, kind="cloth", back=True, edges="bs", bone={"chest": .8, "neck": .2})
    o.chest.line(o.T, [(a, .19 + .010 * np.sin(a * .05)) for a in range(-180, 181, 18)], off=.032, r=.0070, n=110, col="#7a6644", kind="cloth"); q = o.hung(18, .17, .046)
    for x, l in ((0, .13), (.016, .10)): o.chest.tube([tuple(q) + (.0062,), tuple(q + [x, -l * .5, .006]) + (.0058,), tuple(q + [x * 1.6, -l, .004]) + (.0075,)], 6, 8, col="#7a6644", kind="cloth", bone=o.SK, sway=.06)
    o.slope()


def folk_brigandine(o):
    """A fighter at home: a padded wool coat, the old breastplate still buckled on over it, dented and gone brown at the edges."""
    o.wear(1., .7, tone=0); I2 = "#4a4744"
    o.shirt(WOOL, kind="cloth", pat="quilt"); o.sleeves(WOOL, v1=1.95, puff=.010, cuff=.006, fold=.0052, kind="cloth", pat="quilt")
    o.chest.wrap(o.T, .12, .95, off=.0095, nu=40, nv=12, col=WOOL, kind="cloth", pat="quilt", edges="")
    o.breast(I2, "#5e4a38", off=.0135, pat="hammer", tw=.004, back=False); o.back(I2, "#5e4a38", "yoke", off=.0135, pat="hammer"); o.chest.line(o.T, [(-30, .66), (-22, .52), (-8, .44)], off=.029, r=.0020, r1=.0008, col="#26221f", kind="metal"); o.chest.line(o.T, [(24, .40), (36, .34)], off=.026, r=.0018, r1=.0006, col="#26221f", kind="metal")
    with both(o.chest):
        o.chest.panel(o.T, [(34, .84, 1), (44, .83, 1), (58, .98, 1), (46, .99, 1)], off=.0235, col="#4a3323", kind="leather", res=.012); o.chest.wrap(o.T, .38, .43, 74, 112, off=.0215, nu=8, nv=2, col="#4a3323", kind="leather"); o.chest.buckle(o.T, 88, .405, off=.0255, w=.016, h=.018, col=BRASS)
    o.coat(WOOL, length=.46, a0=14, flare=.12, folds=10, amp=.030, seed=271, kind="cloth", pat="quilt", tc=EDGE, tw=.006, tm=0, lining="#3d362c", hem=lambda a: .95 + 0 * a); o.collar(DARK, h=.062, gap=26, lean=.55, kind="cloth", pat="quilt", back=.3); o.belt("#3f2d20", v=.18, w=.038, buckle=BRASS, off=.027); o.bracer("#4a3626", "#7a6a50", "laced", v0=1.40); o.slope()


# --- what only one person owns --------------------------------------------------
# Laid over one of the outfits above (CharacterLook.own), so everything sits a little off the body.
HIP = {"hips": 1.}


def _strap(o, col="#4a3626", side=1, w=11, off=.031, buckle=BRASS):
    """A strap from one shoulder across to the other hip, round the back too."""
    s_ = side; o.chest.panel(o.T, [(s_ * 48, .93, 1), (s_ * (48 + w), .89, 1), (s_ * 2, .46), (s_ * -64, .19, 1), (s_ * -68, .26, 1), (s_ * -8, .54)], off=off, col=col, kind="leather", res=.018); o.chest.panel(o.T, [(s_ * 128, .95, 1), (s_ * 140, .92, 1), (s_ * 184, .52), (s_ * 244, .19, 1), (s_ * 248, .26, 1), (s_ * 194, .60)], off=off, col=col, kind="leather", res=.018)
    o.chest.line(o.T, [(s_ * 52, .915), (s_ * 90, 1.0), (s_ * 134, .94)], off=off + .002, r=.006, n=14, col=col, kind="leather")
    if buckle: o.chest.buckle(o.T, s_ * 0, .505, off=off + .006, w=.020, h=.022, col=buckle)


def _scarf(o, col, tails=(.20, .15), side=1, off=.0, pat="twill"):
    """Wool wound twice round the neck, the ends hanging as they fell."""
    for k, (lo, h, le, r0) in enumerate(((.880, .052, .30, .083), (.918, .050, .10, .071))): o.chest.wrap(o.c.collar(low=lo, h=h, lean=le, r0=r0 + off, rz=r0 - .004 + off), -.35, 1.1, off=lambda a, v, k=k: .002 + .013 * np.sin(np.pi * np.clip((v + .35) / 1.45, 0, 1)) + .0040 * np.sin(v * 9 + 2.5 * np.sin(np.radians(a) + k)), nu=36, nv=10, col=col, kind="cloth", pat=pat, back=True, bone={"chest": .75 - .2 * k, "neck": .25 + .2 * k})
    q = o.T.at(side * 14, .88, .036)[0][0]
    for i, l in enumerate(tails): a = side * (12 + 11 * i); P = [o.T.at(a + side * 2 * j, .88 - l * j / 3. / o.T.mv, .032 + .004 * i + .004 * (j > 0))[0][0] for j in range(4)]; o.chest.blade([tuple(p) + (w, .0035) for p, w in zip(P, (.012, .021, .023, .022))], (side * .25, .1, 1), n=14, col=col, kind="cloth", pat=pat); [o.chest.tube([tuple(P[-1] + [x, 0, 0]) + (.0018,), tuple(P[-1] + [x * 1.1, -.022, .001]) + (.0014,)], 4, 3, col=col, kind="cloth") for x in np.linspace(-.018, .018, 6)]


def _satchel(o, a=-66, v=.02, col="#6a4c30", w=.055, h=.045, off=.080, papers=None):
    """A flat bag at the hip, its flap buckled over."""
    q = o.hung(a, v, off); y = np.radians(a); n = A([np.sin(y), 0, np.cos(y)]); u = A([np.cos(y), 0, -np.sin(y)]); k = dict(kind="leather", bone=HIP)
    if papers: [o.chest.blade([tuple(q + u * x + [0, 0, 0]) + (.020, .002), tuple(q + u * (x * 1.2) + [0, h + .022 + .008 * i, 0]) + (.020, .002)], n, n=3, col=papers, kind="cloth", bone=HIP) for i, x in enumerate((-.018, .014))]
    o.chest.blade([tuple(q - [0, h, 0]) + (w * .92, .014), tuple(q - [0, h * .8, 0]) + (w, .020), tuple(q + [0, h * .8, 0]) + (w * .96, .016), tuple(q + [0, h, 0]) + (w * .9, .010)], n, soft=.6, n=8, col=col, **k)
    o.chest.blade([tuple(q + [0, h * 1.02, 0]) + (w * .98, .014), tuple(q + n * .016 + [0, h * .7, 0]) + (w, .007), tuple(q + n * .022 - [0, h * .1, 0]) + (w * .96, .004), tuple(q + n * .021 - [0, h * .35, 0]) + (w * .55, .003)], n, soft=.4, n=8, col="#573d28", **k)
    for x in (-.5, .5): o.chest.blade([tuple(q + u * w * x + n * .025 + [0, h * .4, 0]) + (.006, .002), tuple(q + u * w * x + n * .026 - [0, h * .62, 0]) + (.006, .002)], n, n=4, col="#3f2d20", **k); o.chest.stud(q + u * w * x + n * .029 - [0, h * .25, 0], n, .005, col=BRASS, bone=HIP)
    return q, n, u


def _tubes(o, m=3, col="#6a4c30", seed=1):
    """Map cases slung across the back."""
    r = np.random.default_rng(seed)
    for i in range(m): a, b = o.T.at(212 - 5 * i, .96 + .05 * i, .072 + .030 * (i % 2))[0][0], o.T.at(146 - 5 * i, .22 + .03 * i, .078 + .030 * (i % 2))[0][0]; d = (b - a) / np.linalg.norm(b - a); a = a - d * .05 * r.random(); w = .020 + .005 * r.random(); o.chest.tube([tuple(a - d * .046) + (.005,), tuple(a - d * .042) + (w * 1.1,), tuple(a) + (w * 1.12,), tuple(a + d * .003) + (w,), tuple(b) + (w,), tuple(b + d * .004) + (w * 1.1,), tuple(b + d * .03) + (w * 1.08,), tuple(b + d * .033) + (.005,)], 11, 22, up=(0, 0, -1), col=[col, "#4f3a28", "#7c6442"][i % 3], kind="leather", bone="chest")
    o.chest.wrap(o.T, .52, .56, 122, 238, off=.108, nu=14, nv=2, col="#3f2d20", kind="leather", edges="bt")


def _coil(o, a, col="#7c6a4a", r=.058, m=5, off=.070, v=.02):
    c0 = o.hung(a, v, off); y = np.radians(a); n = A([np.sin(y), 0, np.cos(y)]); u = A([np.cos(y), 0, -np.sin(y)])
    for k in range(m): o.chest.tube([tuple(c0 + n * (.007 * (k - m / 2.) + .004 * np.sin(3 * t + k)) + u * np.sin(t) * (r * .72 + .003 * np.sin(k * 2.)) + A([0, np.cos(t) * (r + .004 * np.cos(k * 3.)), 0])) + (.0046,) for t in np.linspace(0, 6.283, 21)], 5, 26, up=tuple(n), col=col, kind="cloth", bone=HIP)
    for x in (-.35, 0, .35): o.chest.tube([tuple(c0 + n * (np.cos(t) * .027) + A([x * .02, r + np.sin(t) * .013 + x * .014, 0])) + (.0040,) for t in np.linspace(0, 6.283, 13)], 5, 14, up=tuple(u), col=col, kind="cloth", bone=HIP)


def _bottle(o, at, r=.012, h=.042, col="#4a5c4a", p=None, bone=HIP, cork="#6d5238"):
    p = p or o.chest; at = A(at); p.tube([tuple(at + [0, y * h, 0]) + (w * r,) for y, w in ((-.52, .1), (-.5, .85), (-.36, 1.), (.02, 1.), (.16, .72), (.24, .40), (.40, .38), (.42, .5), (.46, .48))], 9, 14, up=(0, 0, 1), col=col, kind="gem", glow=0., bone=bone); p.tube([tuple(at + [0, h * .44, 0]) + (r * .36,), tuple(at + [0, h * .60, 0]) + (r * .40,), tuple(at + [0, h * .605, 0]) + (.0005,)], 7, 4, up=(0, 0, 1), col=cork, kind="cloth", bone=bone)


def _roll(o, a, v, col, tools, w=.058, off=.050):
    """A leather roll at the belt with tool ends standing out of it."""
    q = o.hung(a, v, off); y = np.radians(a); n = A([np.sin(y), 0, np.cos(y)]); u = A([np.cos(y), 0, -np.sin(y)])
    o.chest.blade([tuple(q - [0, .070, 0]) + (w * .86, .005), tuple(q - [0, .064, 0]) + (w * .95, .009), tuple(q + [0, .020, 0]) + (w, .010), tuple(q + [0, .026, 0]) + (w * .96, .005)], n, n=6, col=col, kind="leather", bone=HIP)
    m = len(tools)
    for i, (h, c, k) in enumerate(tools): x = u * w * 1.55 * ((i + .5) / m - .5); o.chest.tube([tuple(q + x - [0, .05, 0]) + (.0050,), tuple(q + x + [0, h * .6, 0]) + (.0050,), tuple(q + x + [0, h * .62, 0]) + (.0072,), tuple(q + x + [0, h, 0]) + (.0066,), tuple(q + x + [0, h * 1.03, 0]) + (.001,)], 7, 10, col=c, kind=k, bone=HIP); o.chest.blade([tuple(q + x + n * .010 - [0, .058, 0]) + (.0016, .0010), tuple(q + x + n * .0115 + [0, .018, 0]) + (.0016, .0010)], n, n=3, col="#2c1f16", kind="cloth", bone=HIP)


def _keys(o, a=-40, v=.13, m=5, big=1., col="#6a665e", off=.052):
    q = o.hung(a, v, off); R = .022 * big; o.chest.tube([tuple(q + [np.sin(t) * R, np.cos(t) * R - R, 0]) + (.0022,) for t in np.linspace(0, 6.283, 17)], 5, 18, up=(0, 0, 1), col=IRON, kind="metal", bone=HIP)
    for i in range(m):
        t = (i - (m - 1) / 2.) * .34; d = A([np.sin(t), -np.cos(t), .12 * (-1) ** i]); u = A([np.cos(t), np.sin(t), 0]); c = q + A([np.sin(t) * R, -np.cos(t) * R - R, 0]); l = (.050 + .012 * ((i * 7) % 3)) * big; cc = [col, BRASS, "#57483a"][i % 3]; k = dict(col=cc, kind="metal", bone=HIP)
        o.chest.tube([tuple(c + d * .008 + (d * np.cos(s_) + u * np.sin(s_)) * .0085 * big) + (.0020 * big,) for s_ in np.linspace(0, 6.283, 11)], 5, 12, up=(0, 0, 1), **k); o.chest.tube([tuple(c + d * .016 * big) + (.0022 * big,), tuple(c + d * l) + (.0022 * big,)], 5, 4, up=(0, 0, 1), **k); [o.chest.blade([tuple(c + d * l * f) + (.0028 * big, .0014), tuple(c + d * l * f + u * .012 * big) + (.0028 * big, .0014)], (0, 0, 1), n=3, **k) for f in (.82, .96)]


def _medal(o, a, v, ribbon="#5a2a2a", col=BRASS, star=True, off=.026):
    q, n = o.T.at(a, v, off); q, n = q[0], n[0]; o.chest.blade([tuple(q + [0, .016, 0]) + (.010, .0016), tuple(q - [0, .012, 0]) + (.009, .0016)], n, n=3, col=ribbon, kind="cloth"); u = np.cross([0, 1, 0], n); u /= np.linalg.norm(u); c = q - A([0, .027, 0]) + n * .002
    if star: [o.chest.blade([tuple(c) + (.0040, .0022), tuple(c + (u * np.sin(t) + A([0, 1, 0]) * np.cos(t)) * .0145) + (.0006, .0006)], n, n=4, col=col, kind="metal") for t in np.arange(5) * 1.2566]
    o.chest.stud(c + n * .001, n, .0078 if not star else .0058, col=col)


def _fur(o, seed, col, col2, rows=4, collar=True, arms=0, l0=.06):
    """A collar of fleece or fur in clumps; arms: rows running down on the shoulders."""
    r = np.random.default_rng(seed)
    def tuft(surf, a, v, l, w, off, bone, down=1.): P, N = surf.at(np.full(4, a) + r.normal() * 6 * np.array([0, .3, .7, 1.]), v + down * l * np.array([0, .35, .75, 1.]) / surf.mv, lambda aa, vv: off + .016 * np.array([0, .7, .9, .5])); o.chest.blade([tuple(q) + (w * f, .004 * f + .0008) for q, f in zip(P, (.5, 1., .7, .06))], N[1] + r.normal(size=3) * .25, n=6, soft=.4, col=col if r.random() > .35 else col2, col2=col2, kind="hair", bone=bone)
    if collar:
        C = o.c.collar(low=.87, h=.07, lean=.95, back=.5, r0=.090, rz=.084)
        o.chest.wrap(C, .0, 1.02, a0=20, a1=340, off=lambda a, v: .008 + .008 * np.sin(np.pi * np.clip(v, 0, 1)) + .002 * np.sin(a * .9) * np.sin(v * 19), nu=60, nv=9, col=col, kind="cloth", back=True, bone={"chest": .9, "neck": .1})
        for k in range(rows):
            for i in range(46): tuft(C, 24 + 312 * (i + .5 * (k % 2)) / 45.5 + r.normal() * 1.5, .92 - .26 * k + r.normal() * .05, l0 * (.7 + .5 * r.random()), .0074, .010 - .0015 * k + .003 * r.random(), {"chest": .9, "neck": .1}, -1.)
    if arms:
        with both(o.chest):
            for k in range(arms):
                for i in range(9): tuft(o.A, -112 + 224 * (i + .5 * (k % 2)) / 8.5 + r.normal() * 4, -.14 + .10 * k, l0 * 1.4 * (.8 + .4 * r.random()), .0165, .026 + .001 * (arms - k), SH)


def _hat(o, col, band, brim=.075, crown=.022, droop=.012, wob=.010, kind="cloth", pat="none", v=.635, tall=0., seed=1):
    """A hat with a real crown and an uneven brim, sitting where ArmorBuilder.HATS cuts the hair."""
    r = np.random.default_rng(seed).random(3) * 6.28; f = lambda a, u: crown + .012 * ss(v + .10, v, u) + .003 * np.sin(np.radians(a) * 3 + r[0]) * ss(.99, .85, u) + tall * 0 * u; o.head.wrap(o.Hm, v, .985, off=f, nu=34, nv=9, col=col, kind=kind, pat=pat, edges="", back=True); o.close(o.Hm, .985, f, rise=-.004, col=col, kind=kind, pat=pat)
    B = Surf(lambda a, u: (lambda P, N: P + (N * [1, 0, 1] / (np.linalg.norm(N * [1, 0, 1], axis=1)[:, None] + 1e-9)) * (brim * u * (1 + .10 * np.sin(2 * a + r[1])))[:, None] + A([0, 1., 0]) * (-droop * np.abs(u) ** 1.4 + wob * u * np.sin(2 * a + r[2]) + .5 * wob * u * np.sin(3 * a))[:, None])(*o.Hm.at(np.degrees(a), np.full(np.shape(a), v), crown + .010)), lambda a, u: np.stack([np.sin(a) * .02, 0 * a + o.H.head + 1.0, np.cos(a) * .02], 1), .14, brim)
    o.head.wrap(B, -.05, 1., off=0, nu=52, nv=6, col=col, kind=kind, pat=pat, edges="b", back=True); o.head.tube([tuple(B.at(a, 1., 0.)[0][0]) + (.0036,) for a in range(-180, 181, 10)], 5, 72, col=col, kind=kind)
    if band: o.head.wrap(o.Hm, v + .015, v + .115, off=lambda a, u: f(a, u) + .0035, nu=36, nv=3, col=band, kind="cloth", edges="bt")
    return B


def _flower(p, at, n, col, r=.011, heart="#7c6236", petals=6, bone=None):
    n = A(n) / np.linalg.norm(n); u = np.cross(n, [.1, 1, .2]); u /= np.linalg.norm(u); w = np.cross(n, u); k = {} if bone is None else {"bone": bone}
    for t in np.arange(petals) * 2 * np.pi / petals: d = u * np.cos(t) + w * np.sin(t); p.blade([tuple(A(at) + d * r * .15) + (r * .16, .0010), tuple(A(at) + d * r * .7 + n * r * .25) + (r * .34, .0012), tuple(A(at) + d * r * 1.15 + n * r * .10) + (r * .08, .0008)], n, n=5, col=col, kind="cloth", **k)
    p.stud(A(at) + n * r * .12, n, r * .36, col=heart, kind="cloth", **k)


def _sprig(p, at, d, l=.09, col="#4a5634", bone=None, m=7, w=.006, tip=None):
    at, d = A(at), A(d) / np.linalg.norm(d); s_ = np.cross(d, (0, 0, 1)); s_ /= np.linalg.norm(s_) + 1e-9; k = {} if bone is None else {"bone": bone}; p.tube([tuple(at) + (.0016,), tuple(at + d * l) + (.0008,)], 4, 6, col="#5a4a30", kind="cloth", **k)
    for i in range(m): c = at + d * l * (i + 1.) / m; e = (s_ * (-1) ** i + d * .8); e /= np.linalg.norm(e); p.blade([tuple(c) + (w * .3, .0008), tuple(c + e * w * 1.6 + [0, 0, .003]) + (w, .0010), tuple(c + e * w * 3.2) + (.0006, .0006)], (0, .2, 1), n=5, col=col if tip is None or i < m - 3 else tip, kind="cloth", **k)


def _beads(o, v0=.93, v1=.60, a=30, col="#6a4a30", r=.0062, m=22, off=.030, drop=None):
    for i in range(m + 1): t = -1 + 2. * i / m; q, n = o.T.at(a * t * (1.15 - .15 * abs(t)), v1 + (v0 - v1) * abs(t) ** 1.7, off); o.chest.tube([tuple(q[0] - [0, r, 0]) + (.0006,), tuple(q[0]) + (r,), tuple(q[0] + [0, r, 0]) + (.0006,)], 7, 6, up=(0, 0, 1), col=col if i % 4 else HORN, kind="bone")
    return o.T.at(0, v1, off)[0][0], o.T.at(0, v1, off)[1][0]


def _sash(o, col, side=1, w=16, off=.030, knot=True, pat="none"):
    """A broad cloth sash from shoulder to hip, knotted there with its ends hanging."""
    s_ = side; W = o.T; [o.chest.panel(W, [(s_ * a, v, k) for a, v, k in pts], off=off + .002 * j, bulge=.004, col=col, kind="cloth", pat=pat, res=.017) for j, pts in enumerate(([(40, .95, 1), (40 + w * 1.4, .88, 1), (6, .42, 0), (-62, .13, 1), (-70, .26, 1), (-12, .58, 0)], [(130, .95, 1), (148, .90, 1), (190, .46, 0), (246, .13, 1), (252, .26, 1), (200, .62, 0)]))]; o.chest.line(W, [(s_ * 48, .925), (s_ * 90, 1.0), (s_ * 138, .935)], off=off + .001, r=.010, n=14, col=col, kind="cloth")
    if knot:
        q = o.hung(s_ * -64, .18, .056); d = np.sign(-s_); o.chest.blade([tuple(q + [0, .026, 0]) + (.008, .008), tuple(q) + (.024, .018), tuple(q - [0, .026, 0]) + (.008, .008)], (d, 0, .4), n=7, col=col, kind="cloth", bone=HIP)
        for x, l in ((-.012, .24), (.016, .17)): o.chest.blade([tuple(q) + (.010, .004), tuple(q + [d * .010, -l * .4, x * 1.4]) + (.024, .0022), tuple(q + [d * .016, -l, x * 2.6]) + (.026, .0014)], (d, 0, .3), n=12, col=col, kind="cloth", bone=o.SK, sway=np.tile(.10 * np.linspace(0, 1, 12) ** 2, 8))


def who_odric(o):
    """82, the old warden: a plaid thrown round the neck, three medals he forgets he has on, a watch chain."""
    o.wear(.7, .3); _scarf(o, "#6a3a2e", (.17, .12)); [_medal(o, 34 + 9 * i, .70 - .012 * i, r_, c, star=i == 1) for i, (r_, c) in enumerate((("#5a2a2a", BRASS), ("#33465a", "#8d8f90"), ("#4f5a38", BRASS)))]; o.chain(o.chest, [o.T.at(a, v, .030)[0][0] for a, v in ((-24, .30), (-10, .24), (6, .23), (18, .29))], col=BRASS, r=.0024, every=.010); q = o.hung(-30, .14, .050); o.chest.stud(q, (-.5, 0, .9), .016, col=BRASS, bone=HIP)


def who_hask(o):
    """The keys of the Wall on a ring as big as a plate, a warden's gorget, a steel shoulder that has stopped things."""
    o.wear(.8, .3); _keys(o, -42, .16, m=7, big=1.7); o.chest.wrap(o.c.collar(low=.875, h=.055, lean=.75, r0=.086, rz=.082), -.5, .9, 0, 360, off=.010, nu=36, nv=5, col="#6d7072", tc=BRASS, tw=.004, kind="metal", pat="hammer", back=True, bone={"chest": 1.}); D = o.spaulder("#6d7072", BRASS, r=.080, side=-1, lames=3, pat="hammer"); q, n = o.T.at(0, .80, .030); o.chest.gem(q[0], n[0], r=.018, h=.004, col="#4a4c50", setting=BRASS, glow=0., sides=6); _strap(o, "#3f2d20", side=-1)


def who_dorran(o):
    """A retired captain: a faded crimson sash, one careful medal, and a folded warrant he still carries."""
    o.wear(.5, .1); _sash(o, "#5e2a28", side=1); _medal(o, 40, .66, "#33465a", BRASS); q = o.hung(-20, .16, .044); [o.chest.blade([tuple(q + [x, .034, 0]) + (.017, .0024), tuple(q + [x, -.020, .003]) + (.017, .0024)], (-.3, 0, 1), n=3, col="#a89a78", kind="cloth", bone=HIP) for x in (0, .006)]; o.chest.stud(q + [0, .010, .006], (-.3, 0, 1), .008, col="#6a2424", kind="satin", bone=HIP)
    with both(o.chest): D = o.c.cap(o.H.sh + A([.002, .006, 0]), (.50, .87, 0), (.87, -.50, 0), (.080, .078, .072)); o.chest.wrap(D, .10, .62, off=.004, nu=24, nv=4, col="#33424f", tc=BRASS, tw=.006, kind="cloth", bone=SH, edges="b"); [o.chest.tube([tuple(D.at(a, .62, .004)[0][0]) + (.0030,), tuple(D.at(a, .95, .010)[0][0]) + (.0032,), tuple(D.at(a, .98, .010)[0][0] - [0, .018, 0]) + (.0024,)], 5, 7, col=BRASS, kind="cloth", bone=SH) for a in range(-100, 101, 10)]


def who_seraphine(o):
    """A duellist: lace at the throat and wrists, a half cape off the left shoulder, a hanger with no sword in it while she is in town."""
    o.wear(.35, .1); Lc = "#b5ac98"
    for k in range(3): q0 = o.T.at(0, .90 - .075 * k, .030)[0][0]; [o.chest.blade([tuple(q0) + (.006, .004), tuple(q0 + [x * .6, -.022, .010]) + (.013, .003), tuple(q0 + [x, -.052, .005]) + (.012, .001)], (x * 6, 0, 1), n=7, col=Lc, kind="cloth") for x in np.linspace(-.030, .030, 5) * (1 - .15 * k)]
    with both(o.chest, {"elbow_*": 1.}): o.chest.wrap(o.A, 1.90, 2.10, off=lambda a, v: .014 + (.016 + .006 * np.sin(np.radians(a) * 11)) * ss(1.90, 2.10, v), nu=66, nv=4, col=Lc, kind="cloth", back=True, edges="b")
    o.chest.wrap(o.c.cape(top=.965, length=.46, width=.200, flare=.060, depth=.122, trail=.05, folds=8, amp=.026, seed=8, shift=0.), 0, lambda a: 1 - .22 * ss(-90, -10, a), 6, 96, off=.004, nu=34, nv=10, col="#43232a", tc=BRASS, tw=.004, kind="cloth", back=True, edges="bs", inside="#7c6a54", drape=2, sway=lambda u, t: .08 * t, bone={"chest": 1.}); o.chain(o.chest, [o.T.at(a, v, .034)[0][0] for a, v in ((-30, .93), (0, .86), (30, .93))], col=BRASS, r=.003)
    q = o.hung(66, .13, .054); o.chest.blade([tuple(q + [0, .030, 0]) + (.010, .003), tuple(q - [0, .070, .02]) + (.016, .004), tuple(q - [0, .130, .05]) + (.018, .006)], (1, 0, .3), n=7, col="#3f2d20", kind="leather", bone=HIP); o.chest.tube([tuple(q - A([0, .120, .045]) + A([np.sin(t) * .006, np.cos(t) * .018, np.sin(t) * .018])) + (.0030,) for t in np.linspace(0, 6.283, 13)], 5, 14, up=(1, 0, 0), col=BRASS, kind="metal", bone=HIP)


def who_aurel(o):
    """The custodian of the Relic Vault: a chain of office, plaque by plaque, a reliquary with something asleep in it, long keys."""
    o.wear(.4, 0.)
    for i in range(13): t = -1 + i / 6.; q, n = o.T.at(46 * t * (1.1 - .1 * abs(t)), .60 + .30 * abs(t) ** 1.6, .029); q, n = q[0], n[0]; o.chest.blade([tuple(q + [0, .013, 0]) + (.006, .0022), tuple(q) + (.0105, .0030), tuple(q - [0, .013, 0]) + (.006, .0022)], n, n=6, col=BRASS, kind="metal"); (i % 2 == 0) and o.chest.stud(q + n * .003, n, .0040, col="#4a2a30", kind="gem")
    q, n = o.T.at(0, .52, .036); q, n = q[0], n[0]; o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((-.040, .002), (-.034, .014), (-.026, .018), (.020, .018), (.028, .013), (.042, .003))], 6, 12, up=(0, 0, 1), col=BRASS, kind="metal"); o.chest.blade([tuple(q + n * .016 - [0, .020, 0]) + (.008, .003), tuple(q + n * .017 + [0, .014, 0]) + (.008, .003)], n, soft=.3, n=5, col="#6d5a80", kind="gem", glow=.12); _keys(o, -44, .15, m=3, big=1.9, col=BRASS)
    with both(o.chest): o.chest.panel(o.T, [(16, .93, 1), (30, .955, 1), (34, .60), (26, .22, 1), (12, .20, 1), (15, .56)], off=.0245, col="#8d7c52", tc="#5a4a2c", tw=.003, tm=0, kind="cloth", pat="knot")


def who_corin(o):
    """A guard whose luck ran out: buttoned one hole wrong, elbow through, one glove, a dice cup where the sword was."""
    o.wear(1., .9); o.patch(o.chest, o.T, 38, .48, 12, .07, "#6a5c44", tilt=6, off=.026); o.patch(o.chest, o.A, 170, 1.0, 34, .16, "#4f4a3e", tilt=6, off=.030, bone=lambda P: (lambda t: {"shoulder_*": 1 - t, "elbow_*": t})(ss(.75, 1.2, ((np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - o.H.sh) @ o.H.down) / o.H.d["upper"]))); _strap(o, "#4a3626", side=-1, buckle=None); q = o.hung(60, .10, .060); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((-.034, .002), (-.033, .017), (.026, .021), (.030, .022), (.028, .017), (-.02, .014))], 11, 12, up=(0, 0, 1), col="#5a3f28", kind="leather", bone=HIP); q = o.hung(-52, .16, .046); o.chest.blade([tuple(q) + (.012, .004), tuple(q - [0, .06, -.004]) + (.024, .009), tuple(q - [0, .10, 0]) + (.030, .009), tuple(q - [0, .16, 0]) + (.026, .004)], (-.8, 0, .6), n=9, col="#4a3a2a", kind="leather", bone=HIP)
    o.chest.line(o.T, [(-34, .30), (-28, .27), (-30, .22)], off=.024, r=.0012, col="#a59a82", kind="cloth")


def who_ardan(o):
    """Forty crossings: a strap with forty notches cut in it, a shoulder plate the Ashmaw breathed on, linen round the forearm."""
    o.wear(1., .6); _strap(o, "#5c3f2a", side=1, w=14, buckle=IRON)
    for i in range(20): t = i / 19.; a, v = 48 - 104 * t ** 1.05, .87 - .60 * t; [o.chest.line(o.T, [(a - 2.6 + d, v + .012), (a + 1.6 + d, v - .012)], off=.0345, r=.0013, n=3, sides=3, col="#c0a884", kind="cloth") for d in ((0,) if i % 5 == 4 else (-1.6, 1.6))]
    D = o.spaulder("#3a3230", "#241c1a", r=.086, side=1, lames=3, pat="hammer", col2="#6d5a50")
    for a, l in ((-40, .7), (0, .5), (34, .75), (70, .55)): o.chest.line(D, [(a, .95), (a + 6, .95 - l * .4), (a - 4, .95 - l * .8)], off=.003, r=.0022, r1=.0006, col="#6d2f1c", kind="leather", bone=SH)
    with o.c.left(o.hands) if hasattr(o.c, "left") else both(o.hands): [o.hands.wrap(o.A, lambda a, f=f: f + .03 * np.sin(np.radians(a) + f * 9), lambda a, f=f: f + .10 + .03 * np.sin(np.radians(a) + f * 9), off=.013 + .0016 * (i % 2), nu=14, nv=2, col="#9a8d74" if i % 2 else "#85785f", kind="cloth", bone={"elbow_*": 1.}) for i, f in enumerate(np.linspace(1.40, 1.78, 6))]


def who_grenn(o):
    """The Butcher: a bear on his shoulders, its claws on a cord, and on the hip somebody else's scabbard."""
    o.wear(1., .9); _fur(o, 41, "#4a3424", "#70583c", rows=4, arms=5, l0=.075); r = np.random.default_rng(3)
    for i in range(9): t = -1 + i / 4.; q, n = o.T.at(34 * t, .62 + .24 * abs(t) ** 1.6, .034); q, n = q[0], n[0]; o.chest.tube([tuple(q) + (.0052,), tuple(q + n * .008 - [0, .018, 0]) + (.0048,), tuple(q + n * .004 - [0, .042 + .008 * r.random(), 0]) + (.0006,)], 6, 8, col="#8a7c62", col2="#3a3026", kind="bone"); o.chest.stud(q, n, .0050, col="#5c3a28", kind="bone")
    o.chest.line(o.T, [(34 * t, .625 + .24 * abs(t) ** 1.6) for t in np.linspace(-1, 1, 13)], off=.032, r=.0022, n=30, col="#3a2a1c", kind="leather")
    q = o.hung(62, .14, .058); d = A([.16, -1, -.42]); d /= np.linalg.norm(d); o.chest.tube([tuple(q - d * .06) + (.015,), tuple(q - d * .056) + (.019,), tuple(q) + (.0165,), tuple(q + d * .40) + (.0125,), tuple(q + d * .44) + (.0140,), tuple(q + d * .47) + (.002,)], 8, 18, up=(1, 0, 0), flat=.45, col="#33405a", kind="leather", bone=HIP); [o.chest.tube([tuple(q + d * y) + (w,) for w, y in ((.019, y0), (.0195, y0 + .012), (.018, y0 + .024))], 8, 5, up=(1, 0, 0), flat=.5, col="#9a9486", kind="metal", bone=HIP) for y0 in (-.05, .10, .40)]


def who_isolde(o):
    """She used to steal for the Vault and now takes things back: an ember sash, a grapnel, a small locked box."""
    o.wear(.9, .3); _sash(o, "#8a4a26", side=1); _coil(o, 72, "#5a5044"); q = o.hung(72, -.09, .085); o.chest.tube([tuple(q + [0, .04, 0]) + (.004,), tuple(q - [0, .03, 0]) + (.004,)], 6, 4, col=IRON, kind="metal", bone=HIP); [o.chest.tube([tuple(q - [0, .028, 0]) + (.0042,), tuple(q + [np.sin(t) * .022, -.040, np.cos(t) * .022]) + (.0040,), tuple(q + [np.sin(t) * .034, -.020, np.cos(t) * .034]) + (.0034,), tuple(q + [np.sin(t) * .036, .004, np.cos(t) * .036]) + (.0006,)], 6, 12, col=IRON, kind="metal", bone=HIP) for t in (0, 2.09, 4.19)]
    q = o.hung(-34, .10, .066); y = np.radians(-34); n = A([np.sin(y), 0, np.cos(y)]); o.chest.blade([tuple(q - [0, .026, 0]) + (.030, .018), tuple(q + [0, .024, 0]) + (.030, .018)], n, n=3, col="#3a2a20", kind="bone", bone=HIP); [o.chest.blade([tuple(q + n * .0185 + [0, yy - .004, 0]) + (.031, .0016), tuple(q + n * .0185 + [0, yy + .004, 0]) + (.031, .0016)], n, n=3, col=BRASS, kind="metal", bone=HIP) for yy in (-.018, .016)]; o.chest.stud(q + n * .021, n, .008, col=BRASS, bone=HIP)


def who_juno(o):
    """A glassblower: goggles pushed up into her hair, a half apron the furnace has kissed, what she blew yesterday on a strap."""
    o.wear(.9, .2); _strap(o, "#5c4430", side=1)
    for i, c in enumerate(("#4f6a4a", "#7a4a26", "#3f5a66", "#6a6238", "#5a3a4a")): t = i / 4.; q, n = o.T.at(36 - 78 * t, .78 - .44 * t, .043); _bottle(o, q[0], r=.0095, h=.046, col=c, bone="chest"); o.chest.wrap(o.T, .775 - .44 * t - .012, .775 - .44 * t + .014, 36 - 78 * t - 5, 36 - 78 * t + 5, off=.050, nu=4, nv=2, col="#4a3323", kind="leather")
    S = o.c.drape(top=.17, length=.36, flare=.07, off=.036, folds=8, amp=.016, seed=9); o.chest.wrap(S, 0, lambda a: .96 - .10 * (np.abs(a) / 56) ** 4, -56, 56, off=.002, nu=26, nv=9, edges="bs", col="#5c4430", col2="#231914", gp=3., tc="#7a5e40", tw=.004, tm=0, kind="leather", back=True, bone=o.SK)
    v = .76; o.head.wrap(o.Hm, v - .035, v + .035, off=.026, nu=36, nv=2, col="#3f2d20", kind="leather", edges="bt")
    with both(o.head): q, n = o.Hm.at(17, v, .034); q, n = q[0], n[0]; u = np.cross([0, 1, 0], n); u /= np.linalg.norm(u); w = np.cross(n, u); o.head.tube([tuple(q - n * .008) + (.019,), tuple(q + n * .010) + (.021,), tuple(q + n * .013) + (.021,), tuple(q + n * .013) + (.0165,), tuple(q + n * .008) + (.0162,)], 14, 9, up=tuple(w), col=BRASS, kind="metal"); o.head.stud(q + n * .006, n, .0162, col="#3a4a44", kind="gem")


def who_bastian(o):
    """He walks out past the Wall for the lost: a fleece collar somebody made him, a bell so they hear him coming, rope, a light."""
    o.wear(.9, .7); _fur(o, 51, "#7c725c", "#8d836b", rows=5, l0=.034); q, n = o.T.at(0, .74, .046); q = q[0]; o.chest.line(o.T, [(-22, .90), (-10, .80), (0, .76), (10, .80), (22, .90)], off=.040, r=.0026, n=18, col="#4a3323", kind="leather"); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((.012, .001), (.010, .007), (-.004, .012), (-.018, .015), (-.026, .019), (-.024, .014))], 11, 12, up=(0, 0, 1), col=BRASS, kind="metal"); _coil(o, -70); o.lantern(o.hung(58, .02, .078), r=.022, h=.066, glow=.35); _strap(o, "#4a3626", side=-1)


def who_cass(o):
    """He writes by candle and it shows: wax on the cuffs, folded poems in every pocket, stubs at the belt, a moth on the lapel."""
    o.wear(.7, .1); _scarf(o, "#3c3648", (.34, .26), side=-1, pat="none"); r = np.random.default_rng(6)
    for a, v in ((34, .42), (-36, .41), (36, .70)): q, n = o.T.at(a, v, .026); q, n = q[0], n[0]; [o.chest.blade([tuple(q + [x, -.02, 0]) + (.010, .0012), tuple(q + [x * 1.3, .028 + .008 * i, .002]) + (.010, .0012)], tuple(n + A([.2 * i, 0, 0])), n=3, col="#a89c80", kind="cloth") for i, x in enumerate((-.007, .005))]
    for i, (a, l) in enumerate(((44, .040), (52, .058), (60, .030))): q = o.hung(a, .10, .048); o.chest.tube([tuple(q - [0, l, 0]) + (.001,), tuple(q - [0, l * .98, 0]) + (.0075,), tuple(q) + (.0070,), tuple(q + [0, .001, 0]) + (.001,), tuple(q + [0, .010, .002]) + (.0008,)], 8, 8, up=(0, 0, 1), col="#a59878", kind="satin", bone=HIP)
    with both(o.hands, {"elbow_*": 1.}): [o.hands.tube([tuple(o.A.at(a, 1.80, .0165)[0][0]) + (.0044,), tuple(o.A.at(a + 3, 1.80 + l, .0168)[0][0]) + (.0034,), tuple(o.A.at(a + 2, 1.80 + l * 1.25, .0162)[0][0]) + (.0046,)], 6, 7, col="#a59878", kind="satin") for a, l in ((40, .10), (72, .05), (120, .13), (150, .06), (-30, .08))]
    q, n = o.T.at(-30, .84, .034); q, n = q[0], n[0]; [o.chest.blade([tuple(q) + (.003, .0016), tuple(q + [s_ * .012, .006 * k, .004]) + (.008, .0012), tuple(q + [s_ * .022, .011 * k, .001]) + (.003, .0008)], n, n=6, col="#8f8a7c", col2="#5a5448", kind="cloth") for s_ in (-1, 1) for k in (1, -.6)]


def who_thessaly(o):
    """First voice of the Players' Stand: a brass collar like a sunrise, tuning forks at the belt, a train of ribbons down one side."""
    o.wear(.3, 0.); C = o.c.collar(low=.865, h=.085, lean=.98, back=.3, r0=.090, rz=.086)
    for i in range(23): a = -100 + 200 * i / 22.; l = .72 + .40 * np.cos(np.radians(a)) ** 2 + .12 * (i % 2); P, N = C.at(np.full(3, a), np.array([.95, .40, .95 - 1.75 * l]), .016); o.chest.blade([tuple(q) + (w, .0020) for q, w in zip(P, (.0050, .0075, .0010))], N[1], n=6, col=BRASS, col2="#6a4a2a", kind="metal")
    for i, (a, l) in enumerate(((-34, .060), (-42, .078), (-50, .050))): q = o.hung(a, .12, .054); [o.chest.tube([tuple(q + [0, .020, 0]) + (.0024,), tuple(q) + (.0026,), tuple(q + [s_ * .008, -.010, 0]) + (.0030,), tuple(q + [s_ * .008, -l, 0]) + (.0030,)], 5, 10, col=BRASS, kind="metal", bone=HIP) for s_ in (-1, 1)]
    q = o.hung(58, .20, .050)
    for i, c in enumerate(("#6a3346", "#8a6a3a", "#4a2a4a", "#7a4a50")): x = .010 * (i - 1.5); l = .34 + .07 * (i % 3); o.chest.blade([tuple(q) + (.006, .003), tuple(q + [.014, -l * .4, x * 2]) + (.0095, .0012), tuple(q + [.024, -l * .75, x * 3]) + (.0095, .0012), tuple(q + [.020, -l, x * 3.4]) + (.0085, .001)], (1, 0, .3), n=12, col=c, kind="satin", bone=o.SK, sway=np.tile(.16 * np.linspace(0, 1, 12) ** 2, 8))


def who_kes(o):
    """Quick hands: a duke's silver spoon on a cord, pockets sewn on pockets, odds and ends that were yours a minute ago."""
    o.wear(.8, .3); [o.patch(o.chest, o.T, a, v, w, .06, c, tilt=t, off=.0235, thread="#a59a82") for a, v, w, c, t in ((-20, .56, 9, "#6d4a3a", 5), (18, .24, 9, "#3f5450", -4), (74, .44, 10, "#7a6a3e", 3), (-80, .36, 11, "#5a4a5c", -5), (196, .62, 13, "#6d4a3a", 6), (160, .30, 12, "#3f5450", -6))]; o.chest.line(o.T, [(-20, .90), (-9, .80), (0, .745), (9, .80), (20, .90)], off=.032, r=.0016, n=18, col="#3a2a1c", kind="leather"); q, n = o.T.at(0, .73, .036); q, n = q[0], n[0]; o.chest.tube([tuple(q) + (.0022,), tuple(q - [0, .040, 0]) + (.0020,)], 5, 5, col="#a8a498", kind="metal"); o.chest.blade([tuple(q - [0, .038, 0]) + (.003, .0016), tuple(q - [0, .054, -.002]) + (.0095, .0026), tuple(q - [0, .070, 0]) + (.004, .0014)], n, soft=.5, n=7, col="#a8a498", kind="metal")
    _roll(o, 46, .10, "#3a2c22", [(.05 + .008 * (i % 3), IRON, "metal") for i in range(6)], w=.040); [o.chest.tube([tuple(o.hung(a, .085, .050) + [np.cos(t) * .008, np.sin(t) * .008 - .012, 0]) + (.0018,) for t in np.linspace(0, 6.283, 11)], 5, 12, up=(0, 0, 1), col=BRASS, kind="metal", bone=HIP) for a in (-20, -27, -34)]; _scarf(o, "#6d4a3a", (.12, .09), side=-1)


def who_ottoline(o):
    """A field healer who keeps the Cathedral: a white coif, bandages rolled and ready, a worn little sun on a cord."""
    o.wear(.4, .1); W = "#b0a894"; o.head.wrap(o.Hm, lambda a: .74 - .84 * ss(48, 92, np.abs((a + 180) % 360 - 180)), .985, off=lambda a, v: .013 + .010 * ss(.4, -.1, v) + .003 * np.sin(np.radians(a) * 7) * ss(.6, .1, v), nu=48, nv=14, col=W, kind="cloth", edges="b", back=True); o.close(o.Hm, .985, .013, col=W, kind="cloth"); o.head.wrap(o.Hm, lambda a: .73 - .36 * ss(48, 92, np.abs(a)), lambda a: .83 - .33 * ss(48, 92, np.abs(a)), -100, 100, off=.0185, nu=30, nv=3, col="#c0b8a4", kind="cloth", edges="bt")
    q, n, u = _satchel(o, -62, .03, "#8d8168"); [o.chest.blade([tuple(q + n * .029 + (u * np.cos(t) + A([0, 1, 0]) * np.sin(t)) * .001) + (.004, .001), tuple(q + n * .029 + (u * np.cos(t) + A([0, 1, 0]) * np.sin(t)) * .016) + (.004, .001)], n, n=3, col="#7a2f2a", kind="cloth", bone=HIP) for t in (0, 1.571, 3.142, 4.712)]
    for a in (34, 44, 54): q = o.hung(a, .13, .054); y = np.radians(a); d = A([np.sin(y), 0, np.cos(y)]); o.chest.tube([tuple(q - d * .017) + (.002,), tuple(q - d * .016) + (.0135,), tuple(q + d * .016) + (.0135,), tuple(q + d * .017) + (.004,), tuple(q + d * .013) + (.002,)], 11, 8, col=W, kind="cloth", bone=HIP)
    o.chest.line(o.T, [(-20, .90), (0, .70), (20, .90)], off=.028, r=.0016, n=18, col="#3a2a1c", kind="leather"); q, n = o.T.at(0, .685, .032); q, n = q[0], n[0]; o.chest.stud(q, n, .010, col=BRASS); [o.chest.blade([tuple(q + A([np.sin(t), np.cos(t), 0]) * .009) + (.0030, .0012), tuple(q + A([np.sin(t), np.cos(t), 0]) * .021) + (.0005, .0006)], n, n=3, col=BRASS, kind="metal") for t in np.arange(8) * .7854]


def who_mordecai(o):
    """He buys what comes out of graves: small round spectacles, rings on a chain, a stoppered urn, black silk at the throat."""
    o.wear(.3, 0.); B = "#28232a"; q0 = o.T.at(0, .88, .030)[0][0]; o.chest.wrap(o.c.collar(low=.905, h=.052, lean=.12, r0=.080, rz=.075), -.3, 1., off=lambda a, v: .003 + .008 * np.sin(np.pi * np.clip((v + .3) / 1.3, 0, 1)), nu=30, nv=8, col=B, kind="satin", back=True, bone={"chest": .55, "neck": .45}); [o.chest.blade([tuple(q0) + (.007, .006), tuple(q0 + [x * .02, -.03, .008]) + (.018, .005), tuple(q0 + [x * .016, -.085, .004]) + (.016, .002)], (x * .3, 0, 1), n=8, col=B, kind="satin") for x in (-1, 1)]; o.chest.stud(q0 + [0, -.012, .012], (0, 0, 1), .0062, col="#5a2430", kind="gem")
    P = [o.T.at(a, v, .032)[0][0] for a, v in ((-34, .34), (-16, .25), (4, .24), (24, .33))]; o.chain(o.chest, P, col=BRASS, r=.0022, every=.011); S = spline(A(P), 9)
    for i in range(1, 8): c = A(S[i]) - [0, .011, 0]; o.chest.tube([tuple(c + [np.cos(t) * .0085, np.sin(t) * .0085, .002 * np.sin(t)]) + (.0018,) for t in np.linspace(0, 6.283, 13)], 5, 14, up=(0, 0, 1), col=[BRASS, "#8d8f88", "#6d5a34"][i % 3], kind="metal"); (i % 2) and o.chest.stud(c - [0, .009, -.002], (0, -.4, 1), .0035, col=["#4a2430", "#2f4a44"][(i // 2) % 2], kind="gem")
    q = o.hung(-56, .06, .070); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((-.050, .002), (-.049, .014), (-.040, .012), (-.012, .026), (.010, .027), (.026, .016), (.032, .018), (.040, .012), (.050, .004), (.054, .006), (.058, .001))], 12, 20, up=(0, 0, 1), col="#3a3436", col2="#6d5f4c", kind="bone", bone=HIP)
    with both(o.head): c = o.hd(.030, -.0305, .096); o.head.tube([tuple(A(c) + [np.cos(t) * .0135, np.sin(t) * .0125, -.004 * np.cos(t)]) + (.0014,) for t in np.linspace(0, 6.283, 19)], 5, 22, up=(0, 0, 1), col=BRASS, kind="metal"); o.head.tube([tuple(A(c) + [.0135, .002, -.004]) + (.0012,), tuple(A(c) + [.036, .008, -.028]) + (.0012,), tuple(A(c) + [.044, .010, -.085]) + (.0012,)], 4, 8, col=BRASS, kind="metal"); o.head.tube([tuple(A(c) + [-.0135, .002, .004]) + (.0012,), (0., A(c)[1] + .007, A(c)[2] + .008, .0012)], 4, 5, col=BRASS, kind="metal")


def who_pell(o):
    """He sings too loud: a wide striped sash of a scarf, shells down the front, a mug that has never been put away."""
    o.wear(.5, .2); _scarf(o, "#8a5a34", (.24, .19)); [o.chest.blade([tuple(o.T.at(4, v, .023)[0][0] - A([0, .010, 0])) + (.002, .002)] + [tuple(o.T.at(4, v, .025)[0][0]) + (.0090, .0034), tuple(o.T.at(4, v, .023)[0][0] + A([0, .010, 0])) + (.0050, .002)], (0, 0, 1), n=6, col="#a59682", col2="#8a6a5a", kind="bone") for v in (.20, .31, .42, .53)]
    q = o.hung(-54, .07, .072); y = np.radians(-54); u = A([np.cos(y), 0, -np.sin(y)]); o.chest.tube([tuple(q + [0, yy, 0]) + (w,) for yy, w in ((-.042, .002), (-.041, .029), (-.02, .031), (.034, .027), (.036, .023), (-.02, .022))], 12, 14, up=(0, 0, 1), col="#5a4430", col2="#7a6040", kind="bone", bone=HIP); [o.chest.tube([tuple(q + [np.cos(t) * .031, yy, np.sin(t) * .031]) + (.0030,) for t in np.linspace(0, 6.283, 17)], 5, 18, up=(0, 1, 0), col=IRON, kind="metal", bone=HIP) for yy in (-.028, .022)]; o.chest.tube([tuple(q - u * .028 + [0, .024, 0]) + (.004,), tuple(q - u * .050 + [0, .018, 0]) + (.004,), tuple(q - u * .050 - [0, .016, 0]) + (.004,), tuple(q - u * .029 - [0, .024, 0]) + (.004,)], 6, 14, up=(0, 0, 1), col="#5a4430", kind="bone", bone=HIP)


def who_wren(o):
    """Mapping what nobody has mapped: cases of charts on the back, a satchel that does not close, ink wherever she put her hand."""
    o.wear(.5, .4); _tubes(o, 3, seed=4); _satchel(o, -64, .02, papers="#a89a78"); _strap(o, side=1); _bottle(o, o.hung(38, .11, .050), r=.012, h=.040, col="#26303f"); q = o.hung(30, .14, .046); [o.chest.blade([tuple(q + [x, -.05, 0]) + (.0010, .0008), tuple(q + [x, .02, .002]) + (.0050, .0010), tuple(q + [x * 1.4, .064, 0]) + (.001, .0006)], (.3, 0, 1), n=7, col="#8d8878", col2="#5a5a58", kind="hair", bone=HIP) for x in (-.006, .006)]; _scarf(o, "#7a6236", (.13, .10))


def who_tam(o):
    """Seventeen and ready: a climbing rope he can't quite carry, wooden wedges, his brother's compass, a scarf that trips him."""
    o.wear(.6, .5); r_ = .0062
    for k in range(4): o.chest.line(o.T, [(50 - 2 * k, .95 - .02 * k), (20, .70 - .02 * k), (-20, .40 - .02 * k), (-60, .22 - .02 * k), (-90, .22 - .02 * k), (-130, .34), (-168, .60), (-205, .88), (-250, 1.0), (-290, 1.0), (-310, .95 - .02 * k)], off=.030 + .006 * (k % 2) + .002 * k, r=r_, n=80, col=["#7c6a4a", "#8a7856"][k % 2], kind="cloth")
    for i, a in enumerate((34, 42, 50, 58)): q = o.hung(a, .10, .050); l = .055 + .010 * (i % 2); o.chest.blade([tuple(q + [0, .012, 0]) + (.010, .008), tuple(q - [0, l, 0]) + (.010, .0014)], (np.sin(np.radians(a)), 0, np.cos(np.radians(a))), n=4, col=["#7a5e3c", "#6a4e30"][i % 2], kind="bone", bone=HIP)
    q, n = o.T.at(-14, .62, .040); o.chest.line(o.T, [(-24, .90), (-20, .74), (-14, .645)], off=.034, r=.0014, n=10, col="#3a2a1c", kind="leather"); o.chest.stud(q[0], n[0], .014, col=BRASS); o.chest.stud(q[0] + n[0] * .006, n[0], .009, col="#8d8f88", kind="gem"); _scarf(o, "#7a3a2c", (.36, .28), side=-1)


def who_madge(o):
    """She crosses for the margins: a tally book, counting beads, three purses that don't look like purses."""
    o.wear(.6, .3); o.book(o.hung(-48, .06, .066), w=.036, h=.048, t=.017, col="#5a2f26", yaw=np.radians(-48)); q = o.hung(-40, .14, .050); o.chest.tube([tuple(q + [0, .03, 0]) + (.0030,), tuple(q - [0, .05, 0]) + (.0030,), tuple(q - [0, .060, 0]) + (.0004,)], 6, 5, col="#6d5a3a", kind="bone", bone=HIP)
    q = o.hung(40, .06, .062); y = np.radians(40); u, n = A([np.cos(y), 0, -np.sin(y)]), A([np.sin(y), 0, np.cos(y)]); k = dict(bone=HIP); [o.chest.tube([tuple(q + u * x * .034 - [0, .034, 0]) + (.0035,), tuple(q + u * x * .034 + [0, .034, 0]) + (.0035,)], 5, 3, col="#4a3323", kind="bone", **k) for x in (-1, 1)]; [o.chest.tube([tuple(q - u * .036 + [0, yy, 0]) + (.0032,), tuple(q + u * .036 + [0, yy, 0]) + (.0032,)], 5, 3, col="#4a3323", kind="bone", **k) for yy in (-.034, .034)]
    for j in range(4): yy = -.022 + .0147 * j; o.chest.tube([tuple(q - u * .034 + [0, yy, 0]) + (.0010,), tuple(q + u * .034 + [0, yy, 0]) + (.0010,)], 4, 3, col=BRASS, kind="metal", **k); [o.chest.tube([tuple(q + u * (x - .0045) + [0, yy, 0]) + (.001,), tuple(q + u * x + [0, yy, 0]) + (.0060,), tuple(q + u * (x + .0045) + [0, yy, 0]) + (.001,)], 7, 5, col=["#7a3a2c", "#8f8064"][j % 2], kind="bone", **k) for x in [(-.026 + .010 * i + (.014 if i > (j * 2) % 4 else 0)) for i in range(5)]]
    [o.pouch(a, .10, c, BRASS) for a, c in ((74, "#5a3a28"), (-82, "#4a4030"), (12, "#6a4c30"))]; _scarf(o, "#5a5f4a", (.07, .05))


def who_jory(o):
    """71, a trapper who knows every trail and likes none of them: a hat with last summer's flowers in the band, snares, two rabbit skins."""
    o.wear(1., .8); B = _hat(o, "#7d6d48", "#4a3a28", brim=.080, droop=.020, wob=.014, pat="feather", seed=5); r = np.random.default_rng(2)
    for i in range(6): a = 60 + 13 * i; q, n = o.Hm.at(a, .705, .034); [_flower(o.head, q[0] + n[0] * .004, n[0] + A([0, .4, 0]), ["#8a5a44", "#8a7844", "#6d5a70"][i % 3], r=.010 + .003 * r.random()), _sprig(o.head, q[0], n[0] * .5 + A([r.normal() * .4, .8, -.3]), .045 + .02 * r.random(), "#6a6440", m=5)]
    for a, c in ((60, "#7a6a54"), (74, "#8d8474")): q = o.hung(a, .13, .058); d = np.sin(np.radians(a)); o.chest.blade([tuple(q + [0, .01, 0]) + (.006, .004), tuple(q - [0, .04, 0]) + (.022, .009), tuple(q - [0, .12, .005]) + (.030, .010), tuple(q - [0, .19, .005]) + (.018, .006), tuple(q - [0, .235, .002]) + (.003, .002)], (d, 0, .4), soft=.4, n=12, col=c, col2="#5a4c3a", kind="hair", bone=HIP)
    for i in range(3): q = o.hung(-46 - 9 * i, .07, .056); o.chest.tube([tuple(q + [np.cos(t) * .026, np.sin(t) * .032, .004 * np.sin(2 * t) + .004 * i]) + (.0013,) for t in np.linspace(0, 6.283, 17)] + [tuple(q + [.02, .06, 0]) + (.0013,)], 4, 24, up=(0, 0, 1), col="#6d5a3c", kind="metal", bone=HIP)
    o.patch(o.chest, o.T, -48, .50, 11, .07, "#6d5a42", tilt=5, off=.027)


def who_ilsabet(o):
    """An apron of seed pockets, each one labelled by what she embroidered on it, and herbs hung head down to dry."""
    o.wear(.5, .4); S = o.c.drape(top=.20, length=.34, flare=.14, off=.044, folds=9, amp=.014, seed=4); o.chest.wrap(S, 0, lambda a: .97 + 0 * a, -52, 52, off=.002, nu=28, nv=8, edges="bs", col="#857a62", kind="cloth", back=True, bone=o.SK); C = ("#54382e", "#5a4e30", "#443c4c", "#3f4a38")
    for j, v in enumerate((.32, .70)):
        for i, a in enumerate((-38, -13, 13, 38)): o.chest.panel(S, [(a - 10, v + -.14, 1), (a + 10, v - .14, 1), (a + 10, v + .13), (a, v + .16), (a - 10, v + .13)], off=.008, bulge=.007, col=C[(i + j) % 4], kind="cloth", bone=o.SK, res=.016); q, n = S.at(a, v, .019); _flower(o.chest, q[0], n[0], ["#a59a82", "#9a7a4a"][(i + j) % 2], r=.0085, petals=5, bone=o.SK); (i + j) % 3 == 0 and _sprig(o.chest, S.at(a + 4, v - .12, .012)[0][0], (.1, 1, .1), .05, "#56663c", bone=o.SK, m=5)
    for i, (a, c, t) in enumerate(((64, "#4a5634", "#6d5a80"), (76, "#5f6a40", "#8a7844"), (-66, "#4f5a3a", "#8a5a4a"))): q = o.hung(a, .16, .056); [_sprig(o.chest, q + [.004 * k, 0, .004 * k], (.12 * k, -1, .10 * k), .12 + .012 * (k % 2), c, bone=HIP, m=8, tip=t) for k in range(-2, 3)]; o.chest.tube([tuple(q + [0, -.012, 0]) + (.0085,), tuple(q + [0, -.022, 0]) + (.0085,)], 7, 3, col="#a59a82", kind="cloth", bone=HIP)


def who_quillon(o):
    """The assessor: a cream stole, an eyeglass on a ribbon, a folding balance, ink on the cuffs of a man who never spills."""
    o.wear(.2, 0.)
    with both(o.chest): o.chest.panel(o.T, [(9, .22, 1), (12, .56), (20, .80), (27, .95, 1), (44, .94, 1), (34, .74), (28, .50), (26, .22, 1)], off=.024, col="#a0957c", tc="#28262a", tw=.004, tm=0, kind="cloth", pat="twill"); S = o.c.skirt(top=.17, length=.42, flare=.09, off=.034); o.chest.panel(S, [(8, 0, 1), (25, 0, 1), (24, .92, 1), (9, .92, 1)], off=.004, col="#a0957c", tc="#28262a", tw=.004, tm=0, kind="cloth", pat="twill", bone=o.SK, res=.02)
    o.chest.line(o.T, [(-22, .92), (-15, .70), (-9, .565)], off=.036, r=.0016, n=14, col="#1c1a1e", kind="satin"); q, n = o.T.at(-8, .53, .040); q, n = q[0], n[0]; o.chest.tube([tuple(q + [np.cos(t) * .0155, np.sin(t) * .0155, 0]) + (.0022,) for t in np.linspace(0, 6.283, 19)], 5, 22, up=(0, 0, 1), col=BRASS, kind="metal"); o.chest.stud(q - n * .003, n, .0150, col="#7a8a8a", kind="gem")
    q = o.hung(46, .13, .060); [o.chest.tube(P, 4, 6, col=BRASS, kind="metal", bone=HIP) for P in ([tuple(q + [-.034, 0, 0]) + (.0018,), tuple(q + [.034, .004, 0]) + (.0018,)], [tuple(q + [0, .03, 0]) + (.0020,), tuple(q) + (.0020,)])]
    for x, y in ((-.032, 0), (.032, .004)): c = q + A([x, y - .050, 0]); [o.chest.tube([tuple(q + [x, y, 0]) + (.0008,), tuple(c + [np.cos(t) * .015, 0, np.sin(t) * .015]) + (.0008,)], 3, 2, col=BRASS, kind="metal", bone=HIP) for t in (0, 2.1, 4.2)]; o.chest.tube([tuple(c - [0, .006, 0]) + (.001,), tuple(c - [0, .005, 0]) + (.010,), tuple(c) + (.0165,), tuple(c - [0, .002, 0]) + (.012,)], 12, 7, up=(0, 0, 1), col=BRASS, kind="metal", bone=HIP)
    o.book(o.hung(-52, .07, .066), w=.030, h=.044, t=.014, col="#28262a", yaw=np.radians(-52))


def who_maren(o):
    """66, from the shore: three rows of wooden beads, a mussel-shell brooch, spectacles never where she left them, knitting."""
    o.wear(.5, .2); [_beads(o, .92, v1, a, "#6a4a30", r_, m, off=.034) for v1, a, r_, m in ((.72, 24, .0066, 18), (.63, 30, .0072, 22), (.54, 35, .0062, 28))]; q, n = o.T.at(20, .80, .038); q, n = q[0], n[0]; [o.chest.blade([tuple(q + [0, .014, 0]) + (.004, .003), tuple(q + [s_ * .006, 0, .003]) + (.0085, .004), tuple(q + [s_ * .010, -.022, 0]) + (.002, .001)], n, soft=.4, n=8, col="#33404a", col2="#7a8488", kind="gem", glow=0.) for s_ in (-1, 1)]
    q = o.hung(-54, .06, .074); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((-.032, .004), (-.024, .022), (0, .031), (.022, .022), (.030, .006))], 11, 12, up=(0, 0, 1), col="#5a6a70", kind="cloth", pat="twill", bone=HIP); [o.chest.tube([tuple(q + [np.cos(t) * .031, np.sin(t) * .030, .012 * np.sin(2 * t + k) + .004 * k]) + (.0024,) for t in np.linspace(k, k + 6.283, 15)], 4, 18, up=(0, 0, 1), col="#6a7a80", kind="cloth", bone=HIP) for k in range(4)]; [o.chest.tube([tuple(q + [-.03 * s_, -.06, .01]) + (.0018,), tuple(q + [.04 * s_, .07, .012]) + (.0018,), tuple(q + [.041 * s_, .072, .012]) + (.0045,)], 5, 6, col="#7a6040", kind="bone", bone=HIP) for s_ in (-1, 1)]


def who_ilse(o):
    """The cartographer: brass dividers as long as her forearm, a measuring cord, rolled charts, a compass rose pinned at the shoulder."""
    o.wear(.4, .2); _tubes(o, 2, "#5c4a30", seed=9); _strap(o, side=1); q, n = o.T.at(34, .82, .034); q, n = q[0], n[0]; [o.chest.blade([tuple(q) + (.0034, .002), tuple(q + (A([0, 1, 0]) * np.cos(t) + A([1, 0, 0]) * np.sin(t)) * (.024 if i % 2 == 0 else .014)) + (.0005, .0008)], n, n=4, col=BRASS if i % 2 == 0 else "#8d8f88", kind="metal") for i, t in enumerate(np.arange(8) * .7854)]; o.chest.stud(q + n * .003, n, .0055, col="#5a2a2a", kind="gem")
    q = o.hung(-44, .16, .056); [o.chest.tube([tuple(q) + (.0044,), tuple(q + [s_ * .014, -.08, 0]) + (.0036,), tuple(q + [s_ * .022, -.165, 0]) + (.0005,)], 6, 9, col=BRASS, kind="metal", bone=HIP) for s_ in (-1, 1)]; o.chest.stud(q, (-.6, 0, .8), .0095, col=BRASS, bone=HIP); o.chest.tube([tuple(q + [-.009, -.055, .003]) + (.0016,), tuple(q + [0, -.064, .004]) + (.0016,), tuple(q + [.009, -.055, .003]) + (.0016,)], 4, 8, col=IRON, kind="metal", bone=HIP)
    _coil(o, 62, "#8a7e64", r=.034, m=4, off=.060, v=.08); q = o.hung(38, .15, .048); [o.chest.tube([tuple(q + [x, -.055, 0]) + (.010,), tuple(q + [x, .045, .002]) + (.010,), tuple(q + [x, .044, .002]) + (.006,)], 9, 4, col="#a0927a", kind="cloth", bone=HIP) for x in (0, .017)]


def who_vesper(o):
    """A seer who would rather not: the moon through one night round her brow, a collar of tarnished stars, a deck wrapped in silk."""
    o.wear(.2, 0.); Sv = "#7c7f88"; o.head.line(o.Hm, [(-100, .66), (-50, .675), (0, .66), (50, .675), (100, .66)], off=.008, r=.0022, n=40, col=Sv, kind="metal")
    for i, a in enumerate((-46, -24, 0, 24, 46)): q, n = o.Hm.at(a, .655 if a else .640, .012); q, n = q[0], n[0]; u = np.cross([0, 1, 0], n); u /= np.linalg.norm(u); R = .0125 if a == 0 else .0085; f = (0 if a == 0 else np.sign(a) * (.5 if abs(a) < 30 else .9)); o.head.stud(q, n, R, col="#a8a698", kind="gem") if a == 0 else o.head.tube([tuple(q + (u * np.cos(t) + A([0, 1, 0]) * np.sin(t)) * R) + (.0030 * np.sin((t - (0 if a < 0 else np.pi) + np.pi / 2) % (2 * np.pi) / 2) ** 2 + .0004,) for t in np.linspace((0 if a < 0 else np.pi) - np.pi / 2, (0 if a < 0 else np.pi) + 1.5 * np.pi, 19)], 5, 24, up=tuple(n), col=Sv, kind="metal")
    o.chest.wrap(o.c.collar(low=.870, h=.075, lean=.85, r0=.088, rz=.084), -.35, 1.05, 18, 342, off=.013, nu=36, nv=6, col="#23243a", tc=Sv, tw=.003, kind="cloth", pat="stars", back=True, edges="bs", bone={"chest": .95, "neck": .05}); [o.chest.stud(*[x[0] for x in o.T.at(a, v, .032)], .0055, col=Sv) for a, v in ((-20, .80), (-10, .70), (0, .655), (10, .70), (20, .80))]; o.chain(o.chest, [o.T.at(a, v, .031)[0][0] for a, v in ((-28, .90), (-10, .705), (0, .66), (10, .705), (28, .90))], col=Sv, r=.0018, every=.009)
    o.book(o.hung(-46, .10, .062), w=.020, h=.032, t=.014, col="#4a2f4a", page="#a59a82", yaw=np.radians(-46)); q = o.hung(48, .18, .050); [o.chest.blade([tuple(q) + (.008, .003), tuple(q + [.010, -l * .5, x]) + (.017, .0014), tuple(q + [.016, -l, x * 1.6]) + (.014, .001)], (.8, 0, .5), n=10, col="#33304e", col2="#6a6480", kind="satin", bone=o.SK, sway=np.tile(.14 * np.linspace(0, 1, 10) ** 2, 8)) for x, l in ((-.012, .30), (.010, .22))]


def who_edda(o):
    """A marsh guide: oiled hat with an eel-skin band and a heron's feather, a reed creel on the back, waders' knots, a float on a line."""
    o.wear(1., 1.); B = _hat(o, "#4a4434", "#2c3430", brim=.085, droop=.030, wob=.012, kind="leather", seed=8); q, n = o.Hm.at(74, .70, .036); q = q[0]; o.head.blade([tuple(q) + (.0016, .001), tuple(q + [.018, .070, -.050]) + (.0085, .0014), tuple(q + [.030, .120, -.115]) + (.006, .001), tuple(q + [.028, .135, -.165]) + (.0006, .0006)], (1, .2, 0), n=12, col="#5a646a", col2="#a59f90", kind="hair")
    c0 = o.T.at(180, .52, .086)[0][0]; C2 = Surf(lambda a, v: np.stack([np.sin(a) * .105 * (1 - .12 * v), c0[1] + .115 - .24 * v, c0[2] + np.cos(a) * .062 * (1 - .10 * v)], 1), lambda a, v: np.stack([0 * a + c0[0], c0[1] + .115 - .24 * v, 0 * a + c0[2]], 1), .09, .24); o.chest.wrap(C2, 0, 1, off=lambda a, v: .0022 * np.sin(np.radians(a) * 22) * np.sign(np.sin(v * 44)), nu=88, nv=22, col="#75633e", col2="#54472c", kind="cloth", pat="feather", edges="bt", bone="chest", back=True)
    for v in (0., .5, 1.): o.chest.tube([tuple(C2.at(a, v, .003)[0][0]) + (.0052,) for a in range(-180, 181, 15)], 5, 40, col="#4a3a24", kind="cloth", bone="chest")
    L = C2.at(0, 0., 0)[0][0]; o.chest.blade([(-.092, c0[1] + .122, c0[2], .060, .006), (.092, c0[1] + .122, c0[2], .060, .006)], (0, 1, 0), n=6, col="#6a5836", kind="cloth", bone="chest"); [o.chest.tube([(x, c0[1] + .12, c0[2] + .01, .0036), (x * 1.3, c0[1] + .15, c0[2] - .02, .003), (x * 1.5, c0[1] + .19 + .02 * k, c0[2] - .03, .001)], 4, 8, col="#5a5f3a", kind="cloth", bone="chest") for k, x in enumerate((-.05, -.01, .035, .06))]
    with both(o.chest): o.chest.panel(o.T, [(38, .93, 1), (50, .92, 1), (62, .60), (92, .42, 1), (92, .36, 1), (50, .54)], off=.030, col="#3f2d20", kind="leather", res=.016)
    q = o.hung(-50, .10, .058); o.chest.tube([tuple(q + [0, .06, 0]) + (.0010,), tuple(q) + (.0010,)], 3, 3, col="#8d8168", kind="cloth", bone=HIP); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((.030, .002), (.024, .008), (0, .015), (-.024, .008), (-.05, .002))], 9, 10, up=(0, 0, 1), col="#7a3a2c", col2="#a59a82", kind="bone", bone=HIP); _scarf(o, "#4f5a4c", (.08, .06))


def who_little_hob(o):
    """Nineteen, and somebody told him to be ready for anything: a pack higher than his head with a pan, a kettle, a bedroll and the list."""
    o.wear(.2, .1); b = o.T.at(180, .55, .100)[0][0]; k = dict(bone="chest"); o.chest.blade([tuple(b - [0, .165, 0]) + (.105, .050), tuple(b - [0, .150, 0]) + (.118, .064), tuple(b + [0, .13, -.004]) + (.112, .060), tuple(b + [0, .165, -.004]) + (.085, .040)], (0, 0, -1), soft=.6, n=10, col="#7a5c38", kind="leather", **k); o.chest.blade([tuple(b + [0, .168, -.004]) + (.096, .056), tuple(b + [0, .165, -.030]) + (.108, .050), tuple(b + [0, .06, -.050]) + (.104, .022), tuple(b + [0, .01, -.050]) + (.080, .014)], (0, .3, -1), soft=.5, n=9, col="#8a6a42", kind="leather", **k)
    for y, w, c in ((.205, .037, "#6a5a70"), (-.196, .030, "#5a6448")): P = b + A([0, y, -.012]); o.chest.tube([(-.150, P[1], P[2], .004), (-.149, P[1], P[2], w), (.149, P[1], P[2], w), (.150, P[1], P[2], w * .6), (.146, P[1], P[2], w * .3)], 12, 10, up=(0, 1, 0), col=c, kind="cloth", pat="twill", **k); [o.chest.tube([(x, P[1] + np.cos(t) * w * 1.06, P[2] + np.sin(t) * w * 1.06, .0040) for t in np.linspace(0, 6.283, 15)], 5, 16, up=(1, 0, 0), col="#3f2d20", kind="leather", **k) for x in (-.08, .08)]
    p = b + A([-.135, -.02, -.02]); o.chest.tube([tuple(p + [.012, 0, 0]) + (.002,), tuple(p + [.010, 0, 0]) + (.046,), tuple(p + [-.010, 0, 0]) + (.053,), tuple(p + [-.008, 0, 0]) + (.046,), tuple(p + [.004, 0, 0]) + (.04,)], 16, 10, up=(0, 1, 0), col="#3a3836", kind="metal", **k); o.chest.tube([tuple(p + [0, .050, 0]) + (.005,), tuple(p + [0, .145, .004]) + (.0065,)], 6, 5, col="#3a3836", kind="metal", **k)
    p = b + A([.150, -.06, -.01]); o.chest.tube([tuple(p + [0, y, 0]) + (w,) for y, w in ((-.036, .002), (-.034, .028), (-.01, .036), (.020, .028), (.026, .016), (.034, .013), (.038, .004), (.044, .006), (.048, .001))], 12, 16, up=(0, 0, 1), col="#8a5e3a", kind="metal", **k); o.chest.tube([tuple(p + [np.cos(t) * .030, .020 + np.sin(t) * .038, 0]) + (.0026,) for t in np.linspace(0, 3.14, 11)], 5, 14, up=(0, 0, 1), col="#8a5e3a", kind="metal", **k)
    with both(o.chest): o.chest.panel(o.T, [(36, .93, 1), (50, .92, 1), (62, .60), (94, .42, 1), (94, .34, 1), (48, .54)], off=.028, col="#5c4430", kind="leather", res=.016)
    q, n = o.T.at(-24, .56, .034); q, n = q[0], n[0]; o.chest.blade([tuple(q + [0, .034, 0]) + (.020, .0012), tuple(q - [0, .044, -.004]) + (.019, .0012)], n, n=4, col="#a89a78", kind="cloth"); [o.chest.blade([tuple(q + n * .002 + [-.012, .024 - .012 * i, 0]) + (.0008, .0006), tuple(q + n * .002 + [.004 + .007 * (i % 2), .024 - .012 * i, 0]) + (.0008, .0006)], n, n=2, col="#33291f", kind="cloth") for i in range(5)]; _hat(o, "#6a665e", None, brim=.050, droop=.016, wob=.003, kind="metal", pat="hammer", crown=.030, seed=2)


def who_anwen(o):
    """She tends the graves nobody visits: a grey kerchief, heather and white asters in the crook of the belt, a small bell, a trowel."""
    o.wear(.6, .6); G = "#7c7870"; o.head.wrap(o.Hm, lambda a: .70 - .74 * ss(44, 96, np.abs((a + 180) % 360 - 180)), .985, off=lambda a, v: .014 + .020 * ss(.45, -.05, v) * ss(60, 150, np.abs((a + 180) % 360 - 180)) + .003 * np.sin(np.radians(a) * 6) * ss(.6, .1, v), nu=48, nv=14, col=G, kind="cloth", edges="b", back=True); o.close(o.Hm, .985, .014, col=G, kind="cloth")
    for i in range(6): q = o.hung(38 + 5 * i, .14, .054); _sprig(o.chest, q, (.10 * (i - 2.5), 1, .16), .12 + .014 * (i % 3), "#56603c", bone=HIP, m=9, tip="#7a6480"); t = q + A([.10 * (i - 2.5), 1, .16]) / 1.03 * (.125 + .014 * (i % 3)); i % 2 == 0 and _flower(o.chest, t, (.2 * (i - 2), .5, 1), "#b0aa9a", r=.015, petals=9, bone=HIP)
    q = o.hung(-40, .10, .058); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((.020, .001), (.018, .006), (.004, .011), (-.012, .014), (-.020, .018), (-.018, .013))], 10, 11, up=(0, 0, 1), col=BRASS, kind="metal", bone=HIP); q = o.hung(-56, .15, .056); o.chest.tube([tuple(q + [0, .05, 0]) + (.007,), tuple(q) + (.0065,), tuple(q - [0, .004, 0]) + (.004,), tuple(q - [0, .03, 0]) + (.004,)], 7, 7, col="#6a4e30", kind="bone", bone=HIP); o.chest.blade([tuple(q - [0, .026, 0]) + (.006, .003), tuple(q - [0, .044, 0]) + (.017, .002), tuple(q - [0, .10, 0]) + (.001, .001)], (-.8, 0, .6), n=8, col=IRON, kind="metal", bone=HIP)


def who_rusk(o):
    """He digs at night and says it is honest work: a spade across the back, a shuttered lamp, sacking at the neck, earth to the elbow."""
    o.wear(1., 1.); a, b = o.T.at(150, -.04, .075)[0][0], o.T.at(208, 1.10, .080)[0][0]; d = (b - a) / np.linalg.norm(b - a); u = np.cross(d, (0, 0, -1)); u /= np.linalg.norm(u); k = dict(bone="chest"); o.chest.tube([tuple(a) + (.011,), tuple(b) + (.011,)], 8, 6, col="#5f4a32", kind="bone", **k); o.chest.tube([tuple(b - u * .045) + (.009,), tuple(b + u * .045) + (.009,)], 7, 4, col="#6a5236", kind="bone", **k); o.chest.blade([tuple(a + d * .02) + (.020, .008), tuple(a - d * .02) + (.066, .007), tuple(a - d * .14) + (.062, .004), tuple(a - d * .20) + (.030, .002), tuple(a - d * .215) + (.004, .001)], (0, 0, -1), n=12, col="#57524a", col2="#3f2f20", kind="metal", **k); _strap(o, "#3a2a1c", side=1); _strap(o, "#3a2a1c", side=-1, off=.034, buckle=None)
    _scarf(o, "#6d6048", (.10, .06), off=.010, pat="none"); o.lantern(o.hung(-58, .02, .080), r=.024, h=.070, frame="#332f2a", light="#c89a4a", glow=.22)


def who_marta(o):
    """She is always in the middle of a sentence: a quill through the hair, a manuscript tied up with string, ink on the scarf."""
    o.wear(.4, .1); q = A(o.hd(.092, .012, .000)); o.head.blade([tuple(q + [-.016, -.014, .060]) + (.0014, .0014), tuple(q) + (.0020, .0014), tuple(q + [.006, .012, -.040]) + (.0085, .0014), tuple(q + [.010, .030, -.085]) + (.0095, .0012), tuple(q + [.012, .046, -.125]) + (.001, .0006)], (1, .1, 0), n=14, col="#a59d8a", col2="#5a5650", kind="hair"); p, n, u = _satchel(o, -60, .03, "#573d2a"); _bottle(o, o.hung(40, .11, .050), r=.012, h=.038, col="#232c3c"); q = o.hung(62, .09, .074); y = np.radians(62); n = A([np.sin(y), 0, np.cos(y)]); w = A([np.cos(y), 0, -np.sin(y)]); r = np.random.default_rng(1)
    for i in range(6): o.chest.blade([tuple(q + n * (.0048 * (i - 2.5)) + w * .004 * r.normal() - [0, .046 + .003 * r.random(), 0]) + (.034, .0020), tuple(q + n * (.0048 * (i - 2.5)) + w * .003 * r.normal() + [0, .046 + .003 * r.random(), 0]) + (.034, .0020)], n, n=3, col=["#a89a78", "#94876a"][i % 2], kind="cloth", bone=HIP)
    for h_ in (0,): o.chest.tube([tuple(q + n * np.cos(t) * .017 + w * np.sin(t) * .036) + (.0018,) for t in np.linspace(0, 6.283, 17)], 4, 20, up=(0, 1, 0), col="#6a2f28", kind="cloth", bone=HIP); o.chest.tube([tuple(q + n * np.cos(t) * .017 + A([0, 1, 0]) * np.sin(t) * .049) + (.0018,) for t in np.linspace(0, 6.283, 17)], 4, 20, up=tuple(w), col="#6a2f28", kind="cloth", bone=HIP)
    _scarf(o, "#37435a", (.20, .14), side=-1)


def who_garrick(o):
    """76, sixty years of stone in his hands: his wife's red scarf, a mallet in its loop, a plumb line, chisels worn to stubs."""
    o.wear(1., 1.); _scarf(o, "#6d2f28", (.18, .13)); _roll(o, 44, .12, "#5a4430", [(.050 + .010 * (i % 2), IRON if i % 2 else "#6a5236", "metal" if i % 2 else "bone") for i in range(4)], w=.046); q = o.hung(-58, .15, .062); o.chest.tube([tuple(q + [0, .050, 0]) + (.022,), tuple(q + [0, .048, 0]) + (.027,), tuple(q + [0, -.006, 0]) + (.030,), tuple(q - [0, .008, 0]) + (.024,)], 11, 7, up=(0, 0, 1), col="#7a6446", kind="bone", bone=HIP); o.chest.tube([tuple(q) + (.0085,), tuple(q - [0, .17, .0]) + (.0095,), tuple(q - [0, .172, 0]) + (.001,)], 7, 5, col="#5f4a32", kind="bone", bone=HIP)
    q = o.hung(-28, .16, .052); o.chest.tube([tuple(q) + (.0010,), tuple(q - [0, .075, 0]) + (.0010,)], 3, 3, col="#a59a82", kind="cloth", bone=HIP); o.chest.tube([tuple(q - [0, y, 0]) + (w,) for y, w in ((.074, .002), (.078, .0085), (.094, .0100), (.128, .0005))], 9, 8, up=(0, 0, 1), col=BRASS, kind="metal", bone=HIP); o.patch(o.chest, o.T, 42, .36, 10, .06, "#6d6250", tilt=4, off=.026)


def who_wim(o):
    """A farm boy who says sorry to doors: a horseshoe on a cord, wheat in his belt, his mother's darning."""
    o.wear(.8, .5); q, n = o.T.at(0, .60, .034); q, n = q[0], n[0]; o.chest.line(o.T, [(-20, .92), (-6, .72), (0, .665), (6, .72), (20, .92)], off=.032, r=.0018, n=18, col="#4a3323", kind="leather"); o.chest.tube([tuple(q + [np.sin(t) * .024, -np.cos(t) * .028 + .004, 0]) + (.0055 if abs(t) < 2.2 else .0045,) for t in np.linspace(-2.6, 2.6, 17)], 6, 24, up=tuple(n), flat=.5, col="#57524c", kind="metal")
    for i in range(7): a = -34 - 3.5 * i; q = o.hung(a, .13, .050); t = q + A([-.012 * (i - 3), .10 + .012 * (i % 3), .008]); o.chest.tube([tuple(q - [0, .03, 0]) + (.0014,), tuple(t) + (.0012,)], 4, 4, col="#8a7a48", kind="cloth", bone=HIP); [o.chest.blade([tuple(t + [0, .007 * j, 0]) + (.0010, .001), tuple(t + [s_ * .0055, .007 * j + .007, .002]) + (.0032, .0022), tuple(t + [s_ * .007, .007 * j + .017, 0]) + (.0005, .0005)], (0, 0, 1), n=4, col="#94804a", kind="cloth", bone=HIP) for j in range(6) for s_ in (-1, 1)]
    o.patch(o.chest, o.T, 50, .44, 11, .065, "#5a6470", tilt=5, off=.027); o.patch(o.chest, o.T, -54, .62, 9, .05, "#7a5a40", tilt=-5, off=.027); _scarf(o, "#5f6a4a", (.08, .06))


def who_brigid(o):
    """She works next to a hammer: hair up in a dusty kerchief, chisels in a roll, a stone she is not finished with."""
    o.wear(1., 1.); K = "#5f3f36"; o.head.wrap(o.Hm, lambda a: .74 - .50 * ss(70, 150, np.abs((a + 180) % 360 - 180)), .985, off=lambda a, v: .015 + .004 * np.sin(np.radians(a) * 5 + 3 * v), nu=44, nv=10, col=K, kind="cloth", edges="b", back=True, tc="#8a7a5c", tw=.004, tm=0); o.close(o.Hm, .985, .015, col=K, kind="cloth"); q = o.Hm.at(180, .24, .030)[0][0]; o.head.blade([tuple(q + [0, .016, 0]) + (.006, .006), tuple(q) + (.016, .013), tuple(q - [0, .016, 0]) + (.006, .006)], (0, 0, -1), n=7, col=K, kind="cloth"); [o.head.blade([tuple(q) + (.006, .004), tuple(q + [x * .6, -.03, -.014]) + (.014, .003), tuple(q + [x, -.075, -.010]) + (.003, .001)], (0, 0, -1), n=8, col=K, kind="cloth") for x in (-.030, .036)]
    _roll(o, 48, .12, "#4f3a28", [(.055 + .010 * (i % 3), IRON, "metal") for i in range(6)], w=.056); q = o.hung(-52, .08, .078); r = np.random.default_rng(7); P = [q + A([np.sin(t) * .030, y, np.cos(t) * .024]) * 1. for y in (0,) for t in (0,)]; o.chest.tube([tuple(q + [.002, y, 0]) + (w,) for y, w in ((-.036, .004), (-.030, .024), (.004, .032), (.026, .026), (.034, .006))], 6, 9, up=(.3, 0, 1), flat=.8, col="#7d7a72", kind="bone", pat="hammer", bone=HIP); o.chest.wrap(o.T, .60, .64, 86, 274, off=.024, nu=20, nv=2, col="#4a3626", kind="leather")
    with both(o.hands, {"elbow_*": 1.}): o.hands.wrap(o.A, 1.62, 1.92, off=lambda a, v: .014 + .006 * ss(1.72, 1.62, v), nu=18, nv=4, col="#6a5236", tc="#8a6c48", tw=.003, tm=0, kind="leather", back=True)


# --- behind the counters
def who_oswin(o):
    """The scribe: sleeve guards, three pens behind the pocket, a ruler, a blotter that has seen everything."""
    o.wear(.5, 0.)
    with both(o.hands, {"elbow_*": 1.}): o.hands.wrap(o.A, 1.30, 1.92, off=lambda a, v: .020 + .004 * np.sin(np.radians(a) * 7) * ss(1.45, 1.32, v), nu=24, nv=7, col="#2f2c2c", kind="satin", back=True, edges="bt")
    q, n = o.T.at(36, .60, .024); q, n = q[0], n[0]; o.chest.panel(o.T, [(26, .62, 1), (48, .62, 1), (47, .50, 1), (27, .50, 1)], off=.0215, bulge=.003, col="#4a5038", kind="cloth", res=.014); [o.chest.blade([tuple(q + [x, -.02, .003]) + (.0014, .001), tuple(q + [x * 1.2, .028, .004]) + (.0045, .001), tuple(q + [x * 1.5, .068 + .006 * i, 0]) + (.0008, .0006)], n, n=8, col=["#9a937f", "#5a5f60", "#7a6040"][i], kind="hair") for i, x in enumerate((-.009, 0, .009))]; _bottle(o, o.hung(-36, .11, .050), r=.013, h=.036, col="#232c3c"); o.book(o.hung(-54, .06, .066), w=.032, h=.044, t=.016, col="#4a2f26", yaw=np.radians(-54)); q = o.hung(56, .10, .052); o.chest.blade([tuple(q - [0, .13, 0]) + (.010, .0018), tuple(q + [0, .04, 0]) + (.010, .0018)], (.8, 0, .5), n=3, col="#7a6040", kind="bone", bone=HIP)


def who_dunstan(o):
    """The Ledge's keeper: a cloth over the shoulder, a bunch of cellar keys, a corkscrew, somebody's unpaid slate."""
    o.wear(.6, 0.); T = "#a39a86"; o.one_side(o.chest, lambda: (o.chest.panel(o.T, [(30, .94, 1), (62, .92, 1), (56, .60), (52, .52, 1), (30, .54, 1), (32, .72)], off=.030, bulge=.006, col=T, tc="#6a3a34", tw=.006, tm=0, kind="cloth", res=.016), o.chest.panel(o.T, [(150, .95, 1), (118, .92, 1), (124, .66), (128, .56, 1), (152, .58, 1), (150, .74)], off=.030, bulge=.006, col=T, tc="#6a3a34", tw=.006, tm=0, kind="cloth", res=.016), o.chest.wrap(Surf(lambda a, v: o.T.at(30 + 34 * v + (np.degrees(a)) * 0, .94 + 0 * v, .030)[0], lambda a, v: o.T.at(30 + 34 * v, .94 + 0 * v, 0)[0] * [.5, .9, .5], .1, .1), 0, 1, 0, 1, off=0, nu=2, nv=2, col=T, kind="cloth") if False else o.chest.line(o.T, [(46, .93), (90, 1.0), (134, .94)], off=.030, r=.020, n=14, col=T, kind="cloth")), 1); _keys(o, -44, .15, m=4, big=1.3); q = o.hung(-24, .13, .052); o.chest.tube([tuple(q + [-.018, .012, 0]) + (.005,), tuple(q + [.018, .012, 0]) + (.005,)], 7, 4, col="#5a4430", kind="bone", bone=HIP); o.chest.tube([tuple(q + [np.cos(t) * .005, .010 - .0065 * t / 1.6, np.sin(t) * .005]) + (.0014,) for t in np.linspace(0, 16, 40)], 4, 60, col=IRON, kind="metal", bone=HIP); q = o.hung(56, .06, .070); y = np.radians(56); n = A([np.sin(y), 0, np.cos(y)]); o.chest.blade([tuple(q - [0, .046, 0]) + (.034, .004), tuple(q + [0, .046, 0]) + (.034, .004)], n, n=3, col="#5a4430", kind="bone", bone=HIP); o.chest.blade([tuple(q + n * .004 - [0, .040, 0]) + (.029, .001), tuple(q + n * .004 + [0, .040, 0]) + (.029, .001)], n, n=3, col="#2c2f30", kind="cloth", bone=HIP); u = A([np.cos(y), 0, -np.sin(y)]); [o.chest.blade([tuple(q + n * .0055 + u * (-.022 + .006 * i) + [0, .010 - .028 * (j), 0]) + (.0008, .0005), tuple(q + n * .0055 + u * (-.022 + .006 * i) + [0, .026 - .028 * j, 0]) + (.0008, .0005)], n, n=2, col="#a8a596", kind="cloth", bone=HIP) for j in range(2) for i in range(7 - 2 * j)]


def who_hollis(o):
    """She sells plate and wears the samples: one shoulder of each, rivets on a ring, a rag, a small hammer."""
    o.wear(.5, 0.); o.spaulder("#7a7c7e", BRASS, r=.078, side=1, lames=2, pat="hammer"); o.spaulder("#5a4a3c", "#3a3230", r=.078, side=-1, lames=3, pat="none"); q = o.hung(-50, .12, .056); o.chest.tube([tuple(q + [0, .03, 0]) + (.0065,), tuple(q - [0, .11, 0]) + (.0075,)], 7, 4, col="#6a5236", kind="bone", bone=HIP); o.chest.tube([tuple(q + [-.030, .034, .008]) + (.001,), tuple(q + [-.028, .034, .008]) + (.010,), tuple(q + [.016, .034, -.004]) + (.010,), tuple(q + [.034, .034, -.008]) + (.002,)], 7, 8, up=(0, 1, 0), col=IRON, kind="metal", bone=HIP); q = o.hung(50, .15, .050); [o.chest.blade([tuple(q) + (.010, .006), tuple(q + [.004 + x, -.05, .006]) + (.020, .004), tuple(q + [.008 + x * 2, -l, .002]) + (.022, .002)], (.7, 0, .7), n=8, col="#8a7c64", col2="#4a4238", kind="cloth", bone=HIP) for x, l in ((0, .14), (.014, .11))]


def who_saffi(o):
    """Keen Edge Blades: hair tied in a dark scarf, a strop from the belt, whetstones in a row, two fingers bandaged."""
    o.wear(.7, .1); _scarf(o, "#4a2f38", (.10, .07)); q = o.hung(-50, .15, .056); o.chest.blade([tuple(q + [0, .01, 0]) + (.016, .004), tuple(q - [0, .20, -.004]) + (.018, .004)], (-.8, 0, .6), n=6, col="#6a4e34", kind="leather", bone=o.SK); o.chest.tube([tuple(q - [.020, .20, 0]) + (.004,), tuple(q + [.020, -.20, 0]) + (.004,)], 6, 3, col=IRON, kind="metal", bone=o.SK)
    for i, (a, c) in enumerate(((36, "#6a6c68"), (46, "#7a6e5a"), (56, "#4a5054"))): q = o.hung(a, .10, .054); y = np.radians(a); o.chest.blade([tuple(q - [0, .036, 0]) + (.010, .007), tuple(q + [0, .036, 0]) + (.010, .007)], (np.sin(y), 0, np.cos(y)), n=3, col=c, kind="bone", bone=HIP); o.chest.blade([tuple(q - [0, .040, 0]) + (.013, .010), tuple(q + [0, .004, 0]) + (.013, .010)], (np.sin(y), 0, np.cos(y)), n=3, col="#4a3323", kind="leather", bone=HIP)


def who_opaline(o):
    """Gems of the Deep: a cutter's loupe on a cord, a tray of small velvet wells, one good stone she won't sell."""
    o.wear(.3, 0.); o.chest.line(o.T, [(-20, .92), (-10, .72), (-5, .60)], off=.032, r=.0016, n=14, col="#3a2a1c", kind="leather"); q, n = o.T.at(-4, .565, .040); q, n = q[0], n[0]; o.chest.tube([tuple(q - n * .010) + (.011,), tuple(q + n * .008) + (.015,), tuple(q + n * .010) + (.015,), tuple(q + n * .009) + (.012,)], 13, 7, up=(0, 1, 0), col=BRASS, kind="metal"); o.chest.stud(q + n * .006, n, .012, col="#6a7a7a", kind="gem"); q, n = o.T.at(0, .82, .034); o.chest.gem(q[0], n[0], r=.013, h=.008, col="#3f6a6a", setting=BRASS, glow=.05)
    q = o.hung(-54, .07, .074); y = np.radians(-54); n, u = A([np.sin(y), 0, np.cos(y)]), A([np.cos(y), 0, -np.sin(y)]); o.chest.blade([tuple(q - [0, .034, 0]) + (.046, .012), tuple(q + [0, .034, 0]) + (.046, .012)], n, n=3, col="#4a3323", kind="bone", bone=HIP); o.chest.blade([tuple(q + n * .012 - [0, .029, 0]) + (.041, .0016), tuple(q + n * .012 + [0, .029, 0]) + (.041, .0016)], n, n=3, col="#33262e", kind="cloth", bone=HIP); [o.chest.stud(q + n * .0145 + u * (-.030 + .020 * i) + A([0, -.017 + .017 * j, 0]), n, .0052 + .0012 * ((i * 3 + j) % 3), col=["#6a2f34", "#3a5a4a", "#6a5a2e", "#3a4a66", "#7c7c80"][(i * 2 + j) % 5], kind="gem", bone=HIP) for i in range(4) for j in range(3)]; _scarf(o, "#5a5468", (.12, .08), pat="none")


def who_corwin(o):
    """Map data, mostly honest: four chart cases, a string of tags, a spyglass he will let you hold."""
    o.wear(.6, .3); _tubes(o, 4, seed=12); _strap(o, side=1); q = o.hung(-48, .10, .062); d = A([-.2, -1, .15]); d /= np.linalg.norm(d); o.chest.tube([tuple(q + d * y) + (w,) for y, w in ((-.050, .002), (-.049, .016), (-.02, .016), (-.018, .014), (.03, .014), (.032, .012), (.080, .012), (.084, .015), (.092, .015), (.093, .002))], 11, 20, up=(0, 0, 1), col=BRASS, col2="#5a3f26", kind="metal", bone=HIP); r = np.random.default_rng(4)
    for i in range(6): a = 26 + 7 * i; q = o.hung(a, .15, .046); l = .03 + .012 * r.random(); o.chest.blade([tuple(q) + (.0005, .0005), tuple(q - [0, .012, 0]) + (.008, .0010), tuple(q - [0, .012 + l, -.002]) + (.008, .0010)], (np.sin(np.radians(a)), 0, np.cos(np.radians(a))), n=5, col=["#a89a78", "#94805a"][i % 2], kind="cloth", bone=HIP)


def who_linnet(o):
    """Brews and tonics: bottles on a baker's belt, flour on everything, a spoon she stirs with and points with."""
    o.wear(.5, 0.); o.chest.wrap(o.T, .125, .165, off=.034, nu=40, nv=2, col="#5a4430", kind="leather", edges="bt"); [_bottle(o, o.hung(a, .07, .062), r=.0125 + .002 * (i % 2), h=.050 + .010 * (i % 3), col=c) for i, (a, c) in enumerate(((28, "#6a4a26"), (40, "#4a5c3c"), (52, "#6a3a34"), (64, "#3f5458"), (-30, "#6a5c30"), (-42, "#4a3a50")))]; q = o.hung(-60, .13, .058); o.chest.tube([tuple(q + [0, .05, 0]) + (.0050,), tuple(q - [0, .10, 0]) + (.0045,)], 6, 4, col="#7a6040", kind="bone", bone=HIP); o.chest.blade([tuple(q + [0, .046, 0]) + (.005, .004), tuple(q + [0, .068, 0]) + (.017, .006), tuple(q + [0, .096, 0]) + (.006, .003)], (-.8, 0, .6), soft=.5, n=8, col="#7a6040", kind="bone", bone=HIP); _scarf(o, "#8a6a34", (.06, .05))


GARB = (folk, folk_smith, folk_vest, folk_gown, folk_shawl, folk_kirtle, folk_coat, folk_greatcoat, folk_robe, folk_jacket, folk_smock, folk_brigandine)
WHO = {"male": "odric hask dorran aurel corin ardan grenn bastian cass mordecai pell tam jory quillon little_hob rusk garrick wim oswin dunstan corwin".split(),
       "female": "seraphine isolde juno thessaly kes ottoline wren madge ilsabet maren ilse vesper edda anwen marta brigid saffi opaline linnet hollis".split()}
SETS = {f.__name__: f for f in GARB}; SETS.update({"who_" + n: globals()["who_" + n] for x in WHO.values() for n in x})
ONLY = {**{"who_" + n: x for x, l in WHO.items() for n in l}, "folk_gown": "female", "folk_shawl": "female", "folk_kirtle": "female"}      # sets cut for one sex
