"""The designs: what each class wears at the start (garb_*) and every armour set
in ItemCatalog.ARMOR_SETS. One function per outfit, filling the five slots.
Slim cuts, long coats, high collars, pointed plates with gilded edges; every set
has its own silhouette. Bake: bash tools/sculpt/bake_people.sh <name>."""
from garments import *

SILVER = "#cdd6e6"




# --- what each class owns at the start ------------------------------------------------

def garb_shadow(o):
    """Voidborn: black leather and charcoal wraps, everything buckled shut, and one line of violet silk that never lies still."""
    K, C, V, M = "#1d1b1d", "#3a3737", "#5a3a80", "#85817c"
    o.wear(.8, .45)
    o.mane("#211d2a", "#4a4058", sides=.07 if o.girl else .02, back=.34 if o.girl else .07, fringe=1.1, part=26, fall=.12 if o.girl else 0)
    for a, l in ((-34, .115), (-20, .10)): o.lock(10, .93, a, .78, tip=(-.018, -l, .004), w=.017, col="#211d2a", col2="#4a4058", lift=.016, off=.014)
    o.shirt("#2a2829", kind="cloth"); o.sleeves("#2a2829", v1=1.9, puff=.004, fold=.0035, kind="cloth")
    # a short leather jerkin lapped far over, three straps across it
    o.chest.panel(o.T, [(-10, .92, 1), (20, .95, 1), (48, .88), (74, .66), (80, .46), (70, .20, 1), (20, .15, 1), (-4, .30), (-24, .56), (-28, .78)], off=.009, col=K, tc=C, tw=.0035, tm=0, kind="leather")
    o.chest.wrap(o.T, .16, .95, 70, 322, off=.0095 if o.girl else .0075, nu=26, nv=9, col=K, kind="leather", edges=""); o.back(K, C, "laced", kind="leather", tm=0, off=.011)
    for v, x in ((.36, -12), (.50, -22), (.64, -28)):
        o.chest.wrap(o.T, lambda a, v=v: v - .017 + a * .0006, lambda a, v=v: v + .017 + a * .0006, x - 24, x + 28, off=.0140, nu=10, nv=2, col="#4a3f3a", kind="leather"); o.chest.buckle(o.T, x, v + x * .0006, off=.0175, w=.017, h=.020, col=M)
    # charcoal cloth wound round the neck and left hanging
    o.chest.wrap(o.c.collar(low=.875, h=.10, lean=.34, r0=.078, rz=.074), -.25, 1.05, off=lambda a, v: .008 + .007 * np.sin(v * 12 + 2.4 * np.sin(np.radians(a))) + .003 * np.sin(np.radians(a) * 4 + 1), nu=40, nv=14, col=C, kind="cloth", back=True, bone={"chest": .8, "neck": .2})
    o.coat(K, length=.80, a0=24, flare=.15, folds=10, amp=.038, seed=8, tc=C, tw=.004, tm=0, kind="leather", lining="#2e2338", turn=.7, vent=.08, hem=lambda a: .80 + .20 * ss(30, 170, np.abs((np.asarray(a) + 180) % 360 - 180)))
    # the one line of silk: from the throat, across, round the hip and away
    o.chest.line(o.T, [(24, .90), (6, .74), (-20, .50), (-58, .28), (-90, .21)], off=.0205, r=.0085, r1=.0085, flat=.35, col=V, kind="satin", n=30); o.chest.wrap(o.T, .185, .235, off=lambda a, v: .020 + .0015 * np.sin(v * 200 + np.radians(a) * 2), nu=36, nv=4, col=V, kind="satin")
    q = o.hung(-86, .20, .040); o.chest.gem(q, (-1, 0, 0), r=.014, h=.012, col=V, setting=None, glow=0., sides=8, bone={"hips": 1.})
    for k, (dx, l) in enumerate(((-.03, .46), (.02, .34))): t = np.linspace(0, 1, 6); o.chest.blade([tuple(q + [-.012 - .05 * x - .01 * np.sin(5 * x + k), -l * x, dx * x - .03 * x * k + .012 * np.sin(6 * x + 2 * k)]) + (.017 + .006 * np.sin(4 * x + k), .0012) for x in t], (-1, 0, .3), n=18, col=V, col2="#3f2a5e", kind="satin", bone=o.SK)
    o.belt("#3a3230", tilt=.03, v=.155, w=.024, buckle=M, off=.018)
    o.flaps(K, C, side=-1, n=3, stud=M, col2="#2a2828"); o.gloves("#242122", v0=1.6); o.bracer(K, C, "wound", v0=1.22); o.trousers("#262425", kind="leather")
    with both(o.legs):
        for i in range(4): o.legs.wrap(o.G, lambda a, i=i: .36 + .09 * i + .03 * np.sin(np.radians(a) + i), lambda a, i=i: .43 + .09 * i + .03 * np.sin(np.radians(a) + i), off=.006 + .001 * (i % 2), nu=16, nv=2, col=C, kind="cloth")
    o.boots("#221f20", top=1.02, tc=C, tm=0, strap="#4a3f3a", dip=.14)


def garb_life(o):
    """Verdant: a druid's undyed linen under a bark-brown jerkin, ivy sewn up the hem by hand, one shoulder grown over."""
    Li, B, D, G, Th = "#a39a78", "#523c28", "#35291c", "#46572e", "#8a9a4c"
    o.wear(.8, .8)
    o.mane("#3f3a26", "#7a7a48", sides=.05, back=.05 if not o.girl else .12, fringe=.8, part=-18, w=.021, lift=.012, seed=5)
    if o.girl: o.tail(o.hd(0, -.05, -.095), [(.02, -.10, -.03), (.05, -.22, .01), (.07, -.34, .04)], n=5, w=.018, spread=.012, col="#3f3a26", col2="#7a7a48", sway=.12)
    with both(o.head):
        for i in range(7): a = 24 + i * 19; q, n = o.Hd.at(a, .80 - .03 * i, .020); o.head.blade([tuple(q[0]) + (.003, .002), tuple(q[0] + n[0] * .012 + A([.0, .016, -.010])) + (.010, .003), tuple(q[0] + n[0] * .022 + A([0, .036, -.026])) + (.0008, .0006)], n[0], n=7, col=G, col2="#8a9a4c", kind="satin")
        o.head.tube([o.hd(.060, .075, -.005) + (.006,), o.hd(.082, .115, -.020) + (.005,), o.hd(.086, .150, -.048) + (.0035,), o.hd(.100, .178, -.052) + (.001,)], 6, 12, col="#5a4028", col2="#a08a5a", kind="bone")
    o.shirt(Li, kind="cloth"); o.sleeves(Li, v1=1.80, puff=.014, cuff=.010, fold=.0055, kind="cloth")
    # a long linen tunic, the ivy climbing it from the hem; over it a hide jerkin with bark ribs pressed in
    o.coat(Li, length=.54, a0=0, split=False, flare=.12, folds=13, amp=.030, seed=3, kind="cloth", pat="ivy", tc=G, tw=.010, tm=0, edges="b", hem=lambda a: .95 + .05 * np.sin(np.radians(a) * 2 + 1))
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 7, .20, 1), (sg * 9, .50), (sg * 20, .76), (sg * 30, .93, 1), (sg * 56, .90), (sg * 74, .66), (sg * 80, .44), (sg * 68, .18, 1)], off=.009, bulge=.004, col=B, tc=D, tw=.005, tm=0, kind="leather", pat="bark")
    o.chest.wrap(o.T, .16, .93, 72, 288, off=.0085, nu=24, nv=9, col=B, kind="leather", edges=""); o.back(B, D, "laced", kind="leather", pat="bark", tm=0, off=.010)
    for v in (.28, .40, .52, .64): o.chest.line(o.T, [(-13 - 8 * v, v), (0, v - .012), (13 + 8 * v, v)], off=.0165, r=.0024, col="#8a7650", kind="cloth"); [o.chest.stud(*[x[0] for x in o.T.at(sg * (13 + 8 * v), v, .018)], .0052, col="#a08a5a", kind="bone") for sg in (1, -1)]
    S = o.c.skirt(top=.17, length=.34, flare=.075, off=.030)
    with both(o.chest, o.SK): o.chest.panel(S, [(22, 0, 1), (84, 0, 1), (92, .60), (70, 1.), (40, .84), (26, .50)], off=.002, bulge=.004, res=.022, col=B, tc=D, tw=.005, tm=0, kind="leather", pat="bark", back=True)
    o.belt(D, v=.185, w=.032, buckle=None, off=.030); o.rope(o.chest, o.T, [(a, .185 + .012 * np.sin(a * .10)) for a in range(-180, 181, 15)], col="#8a7650", r=.0045, off=.040)
    for a, c in ((-34, "#6a7a3a"), (-28, "#7a5a7a"), (-40, "#8a7a4a")):                                             # herbs drying at the belt, heads down
        q = o.hung(a, .17, .056)
        for k in range(3): e = A([(k - 1) * .008, 0, .004 * k]); o.chest.blade([tuple(q + e) + (.0016, .0014), tuple(q + e * 1.6 - [0, .045, 0]) + (.0035, .003), tuple(q + e * 2.2 - [0, .075, 0]) + (.0085, .007), tuple(q + e * 2.4 - [0, .100, 0]) + (.002, .002)], (0, 0, 1), n=8, col="#6a6a3a", col2=c, gp=.5, kind="cloth", bone={"hips": 1.})
    o.pouch(48, .10, B, "#a08a5a")
    # the shoulder where the forest took hold: a hide cap, a branch along it, leaves of every size
    o.flaps(B, D, side=0, n=2, w=50, off=.011)
    def grown():
        H = o.H; r = np.random.default_rng(6); base = [H.sh + A([-.055, .052, .040]), H.sh + A([.0, .066, .010]), H.sh + A([.050, .048, -.012]), H.sh + A([.082, .000, -.004]), H.sh + A([.088, -.060, .012])]
        o.chest.tube([tuple(q) + (w,) for q, w in zip(base, (.006, .008, .0075, .006, .002))], 7, 22, col="#5a4028", col2="#7a6040", kind="bone", pat="bark", bone=SH); P = spline(A(base), 40)
        for i in range(34):
            q = P[r.integers(2, 39)] + (r.random(3) - .5) * .012; d = A([r.random() * .8 + .1, r.random() * .9 - .15, r.random() * 1.6 - .8]); d /= np.linalg.norm(d); l = .016 + .030 * r.random(); c = [("#35461f", "#5f7434"), ("#4a5c2a", "#8a9a4c"), ("#5c6a30", "#a8a058"), ("#6a5a2a", "#a88a48")][r.integers(4) if i % 5 == 0 else r.integers(3)]
            o.chest.blade([tuple(q) + (.0018, .0012), tuple(q + d * l * .5 + [0, .006, 0]) + (l * .30, .0014), tuple(q + d * l) + (.0008, .0006)], (d[0] * .2, 1, d[2] * .2), n=6, col=c[0], col2=c[1], kind="satin", bone=SH)
    o.one_side(o.chest, grown, -1)
    o.chest.wrap(o.c.collar(low=.885, h=.06, lean=.7, r0=.080, rz=.076), -.3, 1.0, off=lambda a, v: .008 + .006 * np.sin(np.radians(a) * 3 + v * 6), nu=34, nv=8, col=G, kind="cloth", back=True, bone={"chest": .9, "neck": .1})
    o.gloves("#5a4630", v0=1.6); o.bracer(B, D, "laced", v0=1.36, pat="bark"); o.trousers("#3f3a28", loose=.008, kind="cloth"); o.boots("#46311f", top=1.24, sole="#2a1d14", cuff="#6a5638", kind="leather")
    with both(o.feet):
        for i in range(4): v = 1.40 + .11 * i; o.feet.line(o.G, [(-60, v), (0, v + .05), (60, v), (120, v + .05), (180, v), (240, v + .05), (300, v)], off=.0105, r=.0022, col="#8a7650", kind="cloth", n=26)


def garb_apothecary(o):
    """Lily: long honey hair with side locks, a thick braid over one shoulder and daisies in it; an open-necked
    linen blouse with puffed sleeves, a laced moss-green bodice, a full lavender skirt over a petticoat, an apron."""
    o.wear(0.)   # new and clean, and nothing here changes: Noah settled her look
    B, B2, S, L, W, G = "#f0ab52", "#ffd98c", "#4f7d4a", "#fbf1e2", "#b78cc6", "#d9b25f"
    o.lily_hair(B, B2)
    o.shirt(L, v1=.69, off=.004, kind="cloth")
    def top(P):                                                                             # one smooth piece over chest and shoulders
        H = o.H; v = (P[:, 1] - H.hip) / o.c.L; t = (P - H.sh) @ H.down; low = .985 - .105 * np.exp(-(P[:, 0] / .062) ** 4) * (P[:, 2] > 0)
        return ss(.30, .20, t / H.d["upper"]) * ss(.63, .68, v) * ss(low + .012, low - .012, v)
    P, N, I = o.c.shell(("chest", "shoulder", "spine", "neck"), top, h=.0085, grow=.0045)
    H = o.H; v = (P[:, 1] - H.hip) / o.c.L; e = np.abs(v - (.985 - .105 * np.exp(-(P[:, 0] / .062) ** 4) * (P[:, 2] > 0))) < .02     # a frill round the neckline
    E = P[e] + N[e] * .004; g = np.degrees(np.arctan2(E[:, 0], E[:, 2] + .01)); G0 = np.linspace(0, 180, 31); K = np.exp(-((G0[:, None] - g) / 8) ** 2); Q = K @ E / K.sum(1)[:, None]; Q[[0, -1], 0] = 0
    Q = np.concatenate([Q, Q[-2::-1] * [-1, 1, 1]]); r = .0042 + .0016 * np.abs(np.sin(np.arange(61) * 1.57))
    o.chest.tube(np.concatenate([Q, r[:, None]], 1), 7, 181, col="#ffffff", bone={"chest": .8, "neck": .2})
    with both(o.chest): o.chest.add(P, N, I, L, uv=np.stack([P[:, 0], P[:, 2] - P[:, 1] * .7], 1))
    o.sleeves(L, v0=-.11, v1=.80, puff=.022, over=False, kind="cloth", tc=S, tw=.006)
    with both(o.chest): o.chest.wrap(o.A, .74, lambda a: .92 + .03 * np.sin(np.radians(a) * 9), off=lambda a, v: .006 + .015 * ss(.76, .95, v), nu=40, nv=3, col=L, tc="#ffffff", tw=.003, kind="cloth", back=True)
    top = lambda a: .655 + .075 * np.exp(-((np.abs(a) - 30) / 22) ** 2) - .02 * ss(80, 170, np.abs(a))
    o.chest.wrap(o.T, .172, top, 7, 353, off=.0115, nu=44, nv=12, edges="tbs", col=S, tc=G, tw=.0045, kind="satin")
    o.chest.wrap(o.T, .15, lambda a: .655 + 0 * a, -9, 9, off=.0085, nu=6, nv=10, edges="", col="#fffaf0", kind="cloth")
    for v in np.linspace(.22, .60, 6):
        for q in (-1, 1): o.chest.line(o.T, [(-8 * q, v), (0, v + .035), (8 * q, v + .07)], off=.0145, r=.0012, col="#f2dfae", kind="satin")
    K = dict(split=False, a0=0, edges="b", kind="cloth")
    o.bell("#fff8ea", length=.70, flare=.17, folds=18, amp=.012, hem=lambda a: 1 + .012 * np.cos(np.radians(a) * 36), tc="#ffffff", tw=.010, off=.010, **K)
    Z = o.bell(W, length=.62, flare=.19, folds=12, amp=.014, hem=lambda a: 1 + 0 * a, tc="#e9dcf6", tw=.012, **K)
    o.chest.wrap(Z, .0, lambda a: .78 - .22 * (np.abs(a) / 34) ** 4, -34, 34, off=lambda a, v: .012 + .030 * ss(0, .6, v), nu=16, nv=17, edges="bs", col="#fff6e2", tc=S, tw=.006, kind="cloth", back=True, bone=o.SK)
    o.belt(S, v=.185, w=.030, buckle=None, kind="satin", tc=G)
    bow = lambda q: o.T.at(180 + q, .185, .024)[0][0]
    for q in (-1, 1):                                                    # the apron's bow behind
        c = bow(0); o.chest.blade([tuple(c) + (.006, .006), tuple(c + [q * .045, .022, -.012]) + (.024, .007), tuple(c + [q * .085, .004, -.010]) + (.012, .004)], (0, .2, -1), n=9, col="#fff6e2", kind="cloth")
        o.chest.blade([tuple(c) + (.006, .004), tuple(c + [q * .020, -.10, -.030]) + (.014, .003), tuple(c + [q * .035, -.22, -.055]) + (.017, .002)], (0, .1, -1), n=9, col="#fff6e2", kind="cloth", sway=.2)
    o.trousers("#f3e8da", kind="cloth")
    o.gloves("#ffd3bd", cuff=None, kind="cloth", grow=.0012, glow=.04)                              # bare hands (the body has none)
    H = o.H; t = np.linspace(0, 2 * np.pi, 25); n = A([0, H.neck + .034, -.005])            # a ribbon at her throat
    o.chest.tube([tuple(n + [np.sin(x) * .0418, .003 * np.cos(x), np.cos(x) * .0428]) + (.0052,) for x in t], 6, 49, up=(0, 1, 0), flat=1., col=S, kind="satin", bone={"neck": 1.})
    o.chest.gem(n + [0, -.006, .047], (0, -.1, 1), r=.0065, col="#9fd8ff", setting=G, glow=.25, bone={"neck": 1.})
    o.boots("#8a5a38", top=1.30, tc=G, cuff="#a9774c", sole="#4a2f20", kind="leather")


def garb_metal(o):
    """Argent: a smith-knight. Plate they beat out themselves, every hammer mark left in, over deep blue wool and a hide apron-skirt."""
    S, N, H, B = "#8b9098", "#26334d", "#4f3826", "#93774a"
    o.wear(.85, .5)
    o.mane("#7d7f86", "#c4c6ca", sides=.03, back=.30 if o.girl else .03, fringe=.75, part=18, lift=.010, fall=.1 if o.girl else 0)
    o.shirt(N, kind="cloth"); o.sleeves(N, v1=1.7, puff=.010, fold=.0045, kind="cloth")
    o.coat(N, length=.60, a0=30, flare=.13, folds=12, amp=.034, seed=9, tc=B, tw=.007, tm=0, kind="cloth", lining="#5a2a24", pat="none", hem=lambda a: 1 + 0 * a)
    # the breast is two plates riveted at a waist seam, the anvil mark struck low on the left
    o.breast(S, B, high=.82, low=.30, waist=.42, pat="hammer", back=False, off=.012, ridge=.006, bulge=.010); o.chest.panel(o.T, [(0, .34, 1), (40, .37), (72, .42, 1), (70, .24, 1), (36, .17), (0, .15, 1)], sym=True, off=.010, col=S, tc=B, tw=.004, kind="metal", pat="hammer"); o.back(S, B, "blades", off=.011, pat="hammer")
    o.chest.studs(o.T, [(sg * a, .355 + .0006 * a) for a in (8, 24, 40, 56) for sg in (1, -1)], off=.021, r=.0052, col=B)
    q = lambda x, y: (30 + x * 13, .60 + y * .060)
    o.chest.panel(o.T, [(*q(-1.1, .55), 1), (*q(.9, .55), 1), (*q(1.0, .15), 1), (*q(.35, .0), 1), (*q(.30, -.45), 1), (*q(.75, -.75), 1), (*q(-.65, -.75), 1), (*q(-.25, -.45), 1), (*q(-.30, .0), 1)], off=.024, thick=.0022, res=.008, col=B, kind="metal")
    o.collar(S, h=.075, gap=0, lean=.35, tc=B, kind="metal", pat="hammer")
    # hide skirt of the forge, scorched at its lower edge, tools in its loops
    SK2 = o.c.skirt(top=.17, length=.40, flare=.085, off=.030)
    for a0, a1 in ((14, 70), (-70, -14)): o.chest.wrap(SK2, 0, lambda a: .94 + .05 * np.sin(np.radians(a) * 7), a0, a1, off=lambda a, v: .003 + .004 * np.sin(np.radians(a) * 5) * v, nu=18, nv=10, col=H, col2="#241a14", gp=3., tc="#7a5c3c", tw=.005, tm=0, kind="leather", edges="bs", back=True, bone=o.SK)
    o.belt("#33241a", v=.19, w=.044, buckle=B, off=.034, tilt=.01)
    q0 = o.hung(-52, .16, .072); o.chest.tube([tuple(q0 + [0, .040, 0]) + (.0055,), tuple(q0 - [0, .13, 0]) + (.0062,)], 7, 5, col="#6b5034", kind="bone", bone={"hips": 1.}); o.chest.tube([tuple(q0 + [-.034, .046, 0]) + (.002,), tuple(q0 + [-.032, .046, 0]) + (.012,), tuple(q0 + [.022, .046, 0]) + (.013,), tuple(q0 + [.036, .046, 0]) + (.004,)], 8, 7, up=(0, 1, 0), col="#6d7076", kind="metal", bone={"hips": 1.})
    q0 = o.hung(54, .15, .070)
    for x in (-1, 1): o.chest.tube([tuple(q0 + [x * .003, .035, 0]) + (.0032,), tuple(q0 + [x * .012, -.02, 0]) + (.0034,), tuple(q0 + [x * .002, -.075, 0]) + (.0036,), tuple(q0 + [x * .010, -.100, 0]) + (.0038,), tuple(q0 + [x * .003, -.125, 0]) + (.0028,)], 5, 12, col="#5a5c60", kind="metal", bone={"hips": 1.})
    o.spaulder(S, B, r=.080, side=-1, lames=3, pat="hammer", rim=.007); o.spaulder(S, B, r=.070, side=1, lames=1, pat="hammer")
    o.gloves("#46321f", cuff=S, tc=B, pat="hammer", v0=1.38, plates=S, point_=.0, flare=.018); o.elbow(S, B, pat="hammer")
    o.trousers("#2b2f3a", kind="cloth"); o.knee(S, B, r=.050); o.boots("#33251c", tc=B, plate=S, ptc=B, top=1.14, pat="hammer")


def garb_water(o):
    """Tidebound: silks poured over each other from ink at the shoulder to foam at the hem, held with pearls."""
    Ink, D, T, F, Pe, Si = "#14263a", "#1f4656", "#4c7f84", "#b4c4bc", "#d8d2c2", "#8f979c"
    o.wear(.55, .25, tone=.4)
    o.mane("#3c5a66", "#93aeb0", sides=.10 if o.girl else .05, back=.02, fringe=.95, part=-24, w=.017, lift=.010, seed=8)
    o.tail(o.hd(0, .075, -.085), [(0, .030, -.055), (.01, -.07, -.105), (.0, -.22, -.10), (.02, -.40 if o.girl else -.28, -.07)], n=7, w=.022, spread=.018, col="#3c5a66", col2="#93aeb0", sway=.22)
    o.head.gem(o.hd(0, .085, -.100), (0, .4, -1), r=.013, col=Pe, glow=0., setting=Si)
    pearl = lambda p, q, n, r=.006, **k: p.tube([tuple(A(q) + A(n) * r * y) + (r * w,) for y, w in ((-.6, .8), (0, 1.), (.55, .82), (.9, .42), (1., .05))], 8, 7, up=(0, 0, 1) if abs(n[2]) < .8 else (0, 1, 0), col=Pe, kind="gem", glow=.015, **k)
    o.shirt(D, kind="satin"); o.sleeves(Ink, v1=1.86, fold=.003, kind="satin", col2=D)
    # the bodice crosses over like two waves, one lapping the other
    for sg, off in ((-1, .0085), (1, .0115)): o.chest.panel(o.T, [(sg * -26, .20, 1), (sg * -12, .50), (sg * 14, .78), (sg * 26, .95, 1), (sg * 56, .90), (sg * 76, .66), (sg * 80, .44), (sg * 70, .17, 1)], off=off, col=Ink, col2=D, tc=Si, tw=.0035, kind="satin", bulge=.003)
    o.chest.wrap(o.T, .16, .94, 72, 288, off=.0085, nu=26, nv=9, col=D, kind="satin", edges="")
    for i in range(6): v = .30 + .085 * i; q, n = o.T.at(-14 + 32 * (v - .30) / .43 - 6, v, .017); pearl(o.chest, q[0], n[0], .0052)
    # three skirts, each longer and paler, the last one breaking into foam
    foam = lambda a, k: .90 + .055 * np.sin(np.radians(a) * 5 + k) + .045 * np.abs(np.sin(np.radians(a) * 11 + 2 * k))
    o.coat(T, col2=F, gp=4.5, length=.90, a0=20, flare=.20, folds=15, amp=.042, seed=21, kind="satin", tc=Pe, tw=.004, tm=0, back=.45, hem=lambda a: (.62 + .38 * ss(20, 150, np.abs((np.asarray(a) + 180) % 360 - 180))) * foam(a, 0), split=False)
    o.coat(D, col2=T, gp=3., length=.60, a0=34, flare=.155, off=.024, folds=13, amp=.034, seed=22, kind="satin", split=False, hem=lambda a: (.70 + .30 * ss(30, 150, np.abs((np.asarray(a) + 180) % 360 - 180))) * foam(a, 1.7)); o.coat(Ink, col2=D, gp=2., length=.32, a0=48, flare=.105, off=.034, folds=11, amp=.026, seed=23, kind="satin", split=False, hem=lambda a: foam(a, 3.1))
    o.belt(Ink, v=.20, w=.050, off=.030, kind="satin", buckle=None, tilt=.015)
    for i in range(3): o.chest.tube([tuple(o.T.at(-150 + 300 * x, .200 - (.030 + .022 * i) * np.sin(np.pi * ((x * 5) % 1)), .044)[0][0]) + (.0011,) for x in np.linspace(0, 1, 61)], 4, 90, col=Si, kind="metal", bone={"hips": 1.}) if i < 1 else None
    for x in np.linspace(0, 1, 46): q, n = o.T.at(-150 + 300 * x, .200 - .030 * np.sin(np.pi * ((x * 5) % 1)), .045); pearl(o.chest, q[0], n[0], .0036, bone={"hips": 1.})
    # bell sleeves split to the elbow, foam at the lip
    with both(o.chest): o.chest.wrap(o.A, .98, lambda a: 1.62 + .50 * point(a, 180, 120), off=lambda a, v: .012 + (.062 * ss(1.0, 1.95, v) * (1.15 - .85 * np.cos(np.radians(a)))) + .006 * np.sin(np.radians(a) * 6) * ss(1.2, 1.8, v), nu=34, nv=11, col=D, col2=F, gp=3.5, kind="satin", tc=Pe, tw=.003, tm=0, back=True, edges="b", bone={"elbow_*": 1.})
    # one great shell, ribbed and weathered, on the right shoulder
    def shell():
        c = o.H.sh + A([-.030, .046, .0])
        for i in range(11):
            t = np.radians(-88 + i * 17.6); e = A([.080 + .040 * np.cos(t), -.020 - .062 * np.cos(t) ** 2, np.sin(t) * .084]); w = .0125
            o.chest.blade([tuple(c + e * .04) + (.004, .004), tuple(c + e * .42 + [0, .034, 0]) + (w * .80, .0065), tuple(c + e * .80 + [0, .022, 0]) + (w, .0060), tuple(c + e * 1.02) + (w * .92, .0034)], (.45, 1, .3 * np.sin(t)), n=10, col="#5c5a58", col2="#c8b8a4", kind="bone", bone=SH)
        for i in range(4): q = c + A([.02 + .02 * i, .036 - .012 * i, .012 * (i % 2)]); pearl(o.chest, q + [0, .010, 0], A([.3, 1, 0]) / 1.05, .0062 - .0008 * i, bone=SH)
    o.one_side(o.chest, shell, 1)
    o.collar(Ink, h=.070, gap=34, lean=.75, tc=Si, kind="satin"); o.gloves("#26303a", v0=1.6, kind="satin"); o.trousers(Ink, kind="cloth"); o.boots("#1f2f3c", top=1.26, tc=Si, sole="#141a22", dip=.16, kind="leather")
    with both(o.feet):
        for i in range(5): q, n = o.G.at(62, 1.38 + .11 * i, .009); pearl(o.feet, q[0], n[0], .0045)


def garb_dragon(o):
    """Wyrmkin: a war coat of red hide the fire has been at, scale grown over the shoulders, bronze at every clasp."""
    R, Ch, Sc, B, K = "#5f2019", "#231816", "#33211e", "#8f6a3a", "#241a18"
    o.wear(.95, .6)
    o.mane("#3a1512", "#8a3a22", sides=.05, back=.10 if not o.girl else .26, fringe=.85, part=10, w=.021, lift=.016, spike=.030, seed=11, fall=.08 if o.girl else 0)
    o.horns([(.052, .066, .012, .015), (.082, .104, -.012, .0135), (.096, .140, -.058, .010), (.088, .176, -.092, .006), (.070, .208, -.098, .0012)], "#231816", "#a07a4a")
    o.shirt(K, kind="leather"); o.sleeves(K, v1=1.9, kind="leather", puff=.004, fold=.003)
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 5, .18, 1), (sg * 8, .50), (sg * 22, .78), (sg * 34, .95, 1), (sg * 58, .88), (sg * 76, .64), (sg * 80, .42), (sg * 66, .18, 1)], off=.010, bulge=.004, col=R, col2="#4a1814", tc=B, tw=.004, kind="leather")
    o.chest.wrap(o.T, .16, .94, 72, 288, off=.008, nu=24, nv=9, col=R, kind="leather", edges=""); o.back(R, B, "yoke", kind="leather", off=.010)
    for v in (.30, .42, .54, .66):                                                             # claw clasps
        for sg in (1, -1): q = [o.T.at(sg * a, v + y, .019)[0][0] for a, y in ((15 + 20 * max(v - .5, 0), .012), (7 + 8 * max(v - .5, 0), .010), (-2, -.010))]; o.chest.blade([tuple(q[0]) + (.0072, .004), tuple(q[1]) + (.0055, .004), tuple(q[2]) + (.0008, .0008)], (0, 0, 1), n=8, col=B, col2="#c0a070", kind="metal")
    # skirts: hide that burned from the hem up and went on being worn
    r = np.random.default_rng(4); ph = r.random(6) * 6.28; burnt = lambda a: .86 + .05 * np.sin(np.radians(a) * 3 + ph[0]) + .045 * np.sin(np.radians(a) * 7 + ph[1]) + .035 * np.abs(np.sin(np.radians(a) * 13 + ph[2])) + .02 * np.sin(np.radians(a) * 31 + ph[3])
    o.coat(R, col2="#0f0b0a", gp=3.4, length=.86, a0=22, flare=.18, folds=11, amp=.038, seed=14, nu=60, kind="leather", hem=burnt, vent=.07, lining="#3a1512")
    S = o.c.drape(top=.20, length=.86, flare=.18, off=.012, folds=11, amp=.038, seed=14, vent=.07, open_=22, back=.35)
    with both(o.chest, o.SK): o.chest.line(S, [(a, float(burnt(a)) - .012) for a in range(26, 176, 5)], off=.003, r=.0016, col="#ff6a24", kind="glow", glow=.30, n=90, sides=4)   # the edge still smoulders
    o.belt(K, v=.20, w=.040, tc=B, tw=.004, buckle=None, tilt=.015, off=.018) if False else o.belt(K, v=.20, w=.040, tc=B, buckle=B, tilt=.015, off=.018); o.belt(K, v=.13, w=.018, tilt=-.05, buckle=None)
    with both(o.chest, o.SK): o.shingle(o.chest, o.c.skirt(top=.16, length=.2, flare=.05, off=.022), [.0, .28, .56], 15, 46, 112, .080, .0155, Sc, "#5f2a20", off=.004, flare=.012, kind="bone", bone=o.SK)
    with both(o.chest, SH):
        o.shingle(o.chest, o.A, [-.10, -.01, .08, .17, .26, .35], 25, -104, 104, .062, .0165, Sc, "#6a2c20", off=.012, flare=.017, kind="bone", bone=SH)
        for i in range(4): q, n = o.A.at(6 - 4 * i, -.09 + .085 * i, .030); o.chest.blade([tuple(q[0]) + (.010, .008), tuple(q[0] + n[0] * (.030 - .004 * i) + [0, .012, 0]) + (.005, .005), tuple(q[0] + n[0] * (.052 - .008 * i) + [0, .030, -.008]) + (.0006, .0006)], (0, 0, 1), n=7, col=Ch, col2="#a07a4a", gp=2., kind="bone", bone=SH)
    o.collar(R, h=.105, gap=42, lean=.60, tc=B, kind="leather", peak=.25, back=.15); o.gloves(Ch, cuff=None, v0=1.6, plates="#33211e"); o.bracer(Sc, B, "strapped", v0=1.30, kind="bone", pat="scale")
    o.trousers("#2a1f1c", kind="leather"); o.knee(Sc, B, r=.048); o.boots("#2a1c18", top=1.12, tc=B, strap="#4a2a20", sole="#15100e", toe=B)


# --- the armour sets -------------------------------------------------------------------

def traveler(o):
    """Honest road clothes: a mended wool coat, a hood with a long tail, a bedroll and a tin cup across the back."""
    W, H, D, Oat, Br = "#5d5a44", "#4c4434", "#463122", "#b9a884", "#a88a52"
    o.wear(.95, .9)
    o.hood(H, open_=46, peak=.055, tc="#7d6a48", tm=0, pat="none", kind="cloth")
    o.head.blade([o.hd(0, .085, -.125) + (.030, .022), o.hd(.004, .03, -.185) + (.022, .016), o.hd(.012, -.07, -.195) + (.015, .010), o.hd(.02, -.17, -.17) + (.002, .002)], (0, .3, -1), n=14, col=H, col2="#3a3428", kind="cloth", sway=np.tile(.2 * np.linspace(0, 1, 14) ** 2, 8))
    o.shirt(Oat, kind="cloth"); o.sleeves(Oat, v1=1.72, puff=.010, cuff=.004, fold=.0045, kind="cloth")
    # the coat: lapped to one side, wooden toggles, one shoulder and an elbow mended with whatever there was
    o.chest.panel(o.T, [(-14, .90, 1), (18, .95, 1), (48, .90), (74, .66), (80, .44), (70, .18, 1), (-20, .16, 1), (-30, .40), (-28, .70)], off=.009, col=W, tc="#7d7350", tw=.004, tm=0, kind="cloth"); o.chest.wrap(o.T, .16, .94, 70, 306, off=.0075, nu=28, nv=9, col=W, kind="cloth", edges="")
    for v in (.30, .44, .58, .72):
        q, n = o.T.at(-23, v, .020); q, n = q[0], n[0]; o.chest.tube([tuple(q - [.015, .003, 0]) + (.0028,), tuple(q) + (.0048,), tuple(q + [.015, .003, 0]) + (.0028,)], 7, 8, up=tuple(n), col="#6b4a2c", col2="#94744a", kind="bone"); o.chest.line(o.T, [(-12, v + .004), (-24, v)], off=.016, r=.0015, col="#8a7a54", kind="cloth")
    o.patch(o.chest, o.T, 44, .58, 15, .085, "#7a4a34", tilt=.12, off=.0125); o.patch(o.chest, o.T, 208, .52, 18, .11, "#6a6650", tilt=-.1, off=.0105); o.patch(o.chest, o.A, 40, 1.02, 34, .11, "#7a6a48", off=.010)
    S = o.coat(W, length=.46, a0=22, flare=.10, folds=9, amp=.028, seed=5, tc="#7d7350", tw=.004, tm=0, lining="#7a5a3c", kind="cloth", hem=lambda a: .93 + .04 * np.sin(np.radians(a) * 3 + 1))
    o.patch(o.chest, S, 62, .62, 9, .16, "#8a5638", off=.006, bone=o.SK); o.patch(o.chest, S, 152, .74, 8, .12, "#4c5648", off=.006, bone=o.SK, tilt=.2)
    # scarf, twice round, its end thrown over the shoulder
    R = "#7e3026"; o.chest.wrap(o.c.collar(low=.89, h=.075, lean=.55, r0=.074, rz=.070), -.2, 1.05, off=lambda a, v: .010 + .008 * np.sin(v * 9 + 2.2 * np.sin(np.radians(a))) + .003 * np.sin(np.radians(a) * 5 + v * 4), nu=36, nv=12, col=R, kind="cloth", back=True, bone={"chest": .8, "neck": .2})
    o.chest.blade([tuple(o.T.at(-24, .88, .03)[0][0]) + (.020, .008), tuple(o.T.at(-24, .70, .026)[0][0]) + (.026, .006), tuple(o.T.at(-28, .48, .024)[0][0]) + (.024, .004), tuple(o.T.at(-29, .455, .024)[0][0]) + (.022, .003)], (0, 0, 1), col=R, col2="#5c241e", kind="cloth")
    for x in (-.016, -.008, 0, .008, .016): q = o.T.at(-29, .455, .025)[0][0] + [x, 0, 0]; o.chest.tube([tuple(q) + (.0016,), tuple(q + [x * .2, -.020, .001]) + (.0011,)], 4, 3, col=R, kind="cloth")
    # bedroll on one strap, tin cup, a coil of cord
    a, b = o.T.at(236, .78, .062)[0][0], o.T.at(132, .40, .058)[0][0]; d = (b - a) / np.linalg.norm(b - a); up = (0, 0, -1)
    o.chest.tube([tuple(a - d * .062) + (.010,), tuple(a - d * .058) + (.040,), tuple(a) + (.047,), tuple((a + b) / 2) + (.049,), tuple(b) + (.047,), tuple(b + d * .058) + (.040,), tuple(b + d * .062) + (.010,)], 14, 20, up=up, col="#6d6250", col2="#5c5444", kind="cloth", bone="chest")
    for x in (a - d * .061, b + d * .061):
        g = 1 if np.dot(x - a, d) > 0 else -1; u = np.cross(d, up); u /= np.linalg.norm(u); w = np.cross(d, u); o.chest.tube([tuple(x + d * g * .003 + (u * np.cos(t) + w * np.sin(t)) * (.034 - .0042 * t / 1.6)) + (.0024,) for t in np.linspace(0, 12, 34)], 4, 44, up=tuple(d), col="#8a7c62", kind="cloth", bone="chest")
    for x in (.22, .78): c = a + (b - a) * x; u = np.cross(d, up); u /= np.linalg.norm(u); w = np.cross(d, u); o.chest.tube([tuple(c + (u * np.cos(t) + w * np.sin(t)) * .0505) + (.0048,) for t in np.linspace(0, 2 * np.pi, 21)], 5, 24, up=tuple(d), col=D, kind="leather", bone="chest")
    o.chest.panel(o.T, [(-60, .84, 1), (-48, .90, 1), (12, .52), (64, .26, 1), (68, .18, 1), (4, .44)], off=.017, col=D, kind="leather", res=.02); o.chest.buckle(o.T, 4, .485, off=.024, w=.024, h=.026, col=Br)
    q = b + d * .040 + A([0, -.052, -.030]); o.chest.tube([tuple(q + [0, y, 0]) + (r,) for y, r in ((-.022, .004), (-.021, .021), (.0, .022), (.022, .023), (.023, .020), (-.014, .018))], 12, 12, up=(0, 0, 1), col="#8d8f92", kind="metal", bone="chest"); o.chest.tube([tuple(q + [.022 + .013 * np.sin(t), .012 * np.cos(t), 0]) + (.0022,) for t in np.linspace(0, np.pi, 8)], 5, 10, up=(0, 0, 1), col="#8d8f92", kind="metal", bone="chest")
    o.belt(D, v=.20, w=.034, buckle=Br); o.belt(D, v=.13, w=.018, tilt=-.05, buckle=None); o.pouch(62, .12, "#5a3f2a", Br)
    o.flaps("#4e3826", "#6a5236", side=1, n=2, w=54)
    o.gloves("#5a4634", v0=1.6); o.bracer(D, "#6d5138", "wound"); o.trousers("#4a4638", loose=.012, kind="cloth")
    with both(o.legs): o.patch(o.legs, o.G, 8, 1.0, 26, .085, "#6a5236", off=.017)
    o.boots("#4d3322", top=1.24, cuff="#7a6544", strap="#35251a", sole="#261b13")


def outrider(o):
    """Scouts: a long dust-faded riding coat under a short storm cape, a map case down the back, a hawk-feathered sallet."""
    L, M, F, D, Br = "#6e5a42", "#7f848c", "#8a7a5c", "#3f2d20", "#9a7440"
    o.wear(.95, 1.)
    Hm = o.Hm; o.head.wrap(Hm, lambda a: .60 - .50 * ss(50, 150, np.abs((a + 180) % 360 - 180)), .985, off=lambda a, v: .014 + .022 * ss(.45, .1, v), nu=32, nv=10, col=M, tc=Br, tw=.005, kind="metal", edges="t", back=True, pat="hammer")
    o.close(Hm, .985, .014, col=M, kind="metal", pat="hammer")
    o.m = (.018, .010, 30); o.head.panel(Hm, [(0, .84, 1), (7, .70), (5, .50), (5, .36), (0, .31, 1)], sym=True, off=.018, ridge=.008, rw=12, col=M, tc=Br, tw=.003, kind="metal", res=.01); [o.head.line(Hm, q, off=.018, r=.0045, col=Br, kind="metal") for q in ([(0, .76), (0, .88), (0, .985)], [(180, .985), (180, .80), (180, .55)])]
    o.head.wrap(Hm, -.30, lambda a: .40 + 0 * a, 84, 276, off=.010, nu=24, nv=6, col=D, pat="quilt", kind="leather", back=True)
    with both(o.head): o.head.gem(tuple(Hm.at(84, .60, .022)[0][0]), (1, .1, .2), r=.010, col=Br, glow=0., setting=D)
    for i in range(3): o.head.blade([o.hd(-.086, .030 + i * .010, -.01) + (.004, .002), o.hd(-.108 - i * .008, .095 + i * .012, -.07 - i * .02) + (.013, .003), o.hd(-.104 - i * .010, .130 + i * .020, -.16 - i * .03) + (.010, .002), o.hd(-.09, .125 + i * .02, -.20 - i * .03) + (.001, .001)], (-1, .2, 0), col="#5d4630", col2="#d5c6a4", gp=.6, kind="hair", sway=np.tile(.15 * np.linspace(0, 1, 13) ** 2, 8))
    o.shirt(M, kind="metal", pat="mail", v0=-.18); o.sleeves("#574a3a", v1=1.86, puff=.006, fold=.004, kind="cloth"); o.chest.wrap(o.c.skirt(top=.18, length=.20, flare=.02, off=.004), 0, lambda a: .80 + .20 * peaks(a, 30), -34, 34, off=0, nu=16, nv=5, col=M, pat="mail", kind="metal", back=True, bone=o.SK)
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 20, .18, 1), (sg * 17, .50), (sg * 24, .80), (sg * 38, .95, 1), (sg * 62, .86), (sg * 78, .62), (sg * 80, .40), (sg * 70, .18, 1)], off=.011, col=L, tc="#8f7a58", tw=.005, tm=0, kind="leather")
    o.chest.wrap(o.T, .16, .94, 74, 286, off=.010, nu=24, nv=9, col=L, kind="leather", edges=""); S = o.coat(L, length=.82, a0=26, flare=.18, folds=11, amp=.038, seed=11, tc="#8f7a58", tw=.005, tm=0, lining="#7d4a30", turn=1., kind="leather", vent=.07, hem=lambda a: .93 + .07 * point(a, 178, 90))
    # the storm cape: a half circle over the shoulders, buttoned down at its points
    C = o.c.cape(top=.955, length=.36, width=.185, flare=.055, depth=.106, trail=.03, folds=7, amp=.010, seed=6); o.chest.wrap(C, 0, lambda a: .84 + .16 * peaks(a, 60, 30), -90, 90, off=0, nu=44, nv=9, edges="bs", col="#5d4c38", tc="#8f7a58", tw=.005, tm=0, kind="leather", back=True, drape=2, sway=lambda u, t: .10 * t, bone={"chest": 1.})
    o.collar(L, h=.066, gap=40, lean=.8, tc="#8f7a58", tm=0, kind="leather", peak=.2); o.belt(D, v=.20, w=.034, buckle=Br); o.belt(D, v=.13, w=.018, tilt=.06, buckle=None); o.pouch(-64, .11, D, Br)
    # map case, slung
    a, b = o.T.at(214, .90, .075)[0][0], o.T.at(138, .16, .080)[0][0]; d = (b - a) / np.linalg.norm(b - a); up = (0, 0, -1)
    o.chest.tube([tuple(a - d * .072) + (.006,), tuple(a - d * .068) + (.027,), tuple(a - d * .02) + (.0285,), tuple(a - d * .018) + (.025,), tuple(b) + (.025,), tuple(b + d * .03) + (.024,), tuple(b + d * .032) + (.006,)], 12, 28, up=up, col="#7a4a2a", col2="#5f3a22", kind="leather", bone="chest")
    for x in (.06, .5, .95): c = a + (b - a) * x; u = np.cross(d, up); u /= np.linalg.norm(u); w = np.cross(d, u); o.chest.tube([tuple(c + (u * np.cos(t) + w * np.sin(t)) * .0275) + (.0034,) for t in np.linspace(0, 2 * np.pi, 17)], 5, 18, up=tuple(d), col=Br if x != .5 else D, kind="metal" if x != .5 else "leather", bone="chest")
    o.chest.panel(o.T, [(50, .88, 1), (62, .84, 1), (4, .46), (-64, .20, 1), (-68, .27, 1), (-6, .54)], off=.019, col=D, kind="leather", res=.02); o.chest.buckle(o.T, -2, .50, off=.026, w=.022, h=.024, col=Br)
    o.flaps("#5a3a24", "#6e5236", side=1, n=3, stud=Br, off=.020); o.gloves("#4a3626", v0=1.6); o.bracer("#5a4230", "#8f7a58", "laced", v0=1.30)
    o.trousers("#453d34", kind="cloth", loose=.006); o.cuisse("#5f4630", "#8f7a58", kind="leather", pat="quilt", tm=0); o.boots("#452f20", top=1.02, tc="#8f7a58", tm=0, strap="#2c1f16", dip=.16, cuff="#6b4a30")


def wallwarden(o):
    """The gate wardens: worn steel over a quilted blue-grey coat, a crimson sash, and a helm whose visor is the gate itself."""
    R, S, Q, Hm, h, B = "#7a2027", "#868d99", "#4d5a6b", o.Hm, o.head, "#9a7a44"
    o.wear(.9, .6)
    h.wrap(Hm, lambda a: .58 - .62 * ss(60, 110, np.abs((a + 180) % 360 - 180)), .985, off=.012, nu=34, nv=10, col=S, tc=B, tw=.004, kind="metal", edges="t", back=True, pat="hammer"); o.close(Hm, .985, .012, col=S, kind="metal", pat="hammer")
    h.wrap(Hm, -.12, .60, -78, 78, off=.004, nu=22, nv=6, col="#14141a", kind="cloth", edges="", lip=False)                    # dark behind the bars
    for i in range(9): a = -64 + 16 * i; h.line(Hm, [(a, .66), (a, .36), (a * .92, .10), (a * .86, -.10 - .05 * (1 - abs(a) / 64))], off=.024, r=.0052, r1=.0040, col=S, kind="metal"); q, n = Hm.at(a * .86, -.10 - .05 * (1 - abs(a) / 64), .024); h.blade([tuple(q[0] + [0, .006, 0]) + (.0062, .005), tuple(q[0] - [0, .008, 0]) + (.0058, .0045), tuple(q[0] - [0, .026, 0]) + (.0006, .0006)], n[0], n=5, col=S, kind="metal")
    for v in (.60, .20, .0): h.wrap(Hm, v - .022, v + .022, -70, 70, off=.026, nu=24, nv=2, col=S, kind="metal", tc=B if v == .60 else None, tw=.003 if v == .6 else 0); h.studs(Hm, [(-64 + 16 * i, v) for i in range(9)], off=.033, r=.0040, col=B)
    with both(h): q, n = Hm.at(80, .60, .022); h.gem(q[0], n[0], r=.016, h=.007, col=B, glow=0., setting=S, sides=10)
    # battlements round the crown, and a short stiff crest between them
    for i in range(12): a = i * 30 + 15; q, n = Hm.at(a, .86 - .05 * abs(np.cos(np.radians(a) / 2)), .014); h.blade([tuple(q[0] - [0, .004, 0]) + (.0115, .005), tuple(q[0] + [0, .010, 0]) + (.0115, .005), tuple(q[0] + [0, .021, 0]) + (.0115, .005)], n[0], n=3, col=S, kind="metal")
    for i in range(21): q = i / 20; h.blade([o.hd(0, .128 - .10 * q * q, .045 - .16 * q) + (.008, .008), o.hd(.002 * (-1) ** i, .160 - .105 * q * q, .040 - .185 * q) + (.011, .009), o.hd(.004 * (-1) ** i, .180 + .006 * (i % 3) - .12 * q * q, .030 - .210 * q) + (.003, .006)], (1, 0, 0), n=5, col="#6a1a20", col2="#a03a34", kind="hair")
    o.shirt("#4b4f58", kind="metal", pat="mail", v0=-.18); o.sleeves(Q, v1=1.6, puff=.008, pat="quilt", kind="cloth")
    o.chest.wrap(o.T, .16, .93, off=.007, nu=36, nv=9, col=Q, kind="cloth", pat="quilt", edges="")
    o.breast(S, B, high=.80, low=.20, pat="hammer", back=False, off=.013, ridge=.010); o.back(S, B, "lames", off=.012, pat="hammer")
    # the Wall's gate, beaten into the chest: an arch, its bars, a keystone
    ar = lambda k, n=13: [(np.degrees(np.arcsin(np.clip(np.sin(t) * .56 * k, -1, 1))), .52 + .15 * k * np.cos(t)) for t in np.linspace(-np.pi / 2, np.pi / 2, n)]
    for k, r in ((1., .0042), (.80, .0024)): o.chest.line(o.T, [(ar(k)[0][0], .40)] + ar(k) + [(ar(k)[-1][0], .40)], off=.028, r=r, col=B, kind="metal", n=40)
    for a in (-16, -8, 0, 8, 16): o.chest.line(o.T, [(a, .40), (a, .52 + .11 * np.cos(np.radians(a * 3.6)))], off=.0275, r=.0020, col=B, kind="metal", n=6)
    for v in (.45, .52): o.chest.line(o.T, [(-24, v), (0, v), (24, v)], off=.0275, r=.0018, col=B, kind="metal", n=12)
    o.collar(S, h=.085, gap=0, lean=.32, tc=B, kind="metal", pat="hammer"); o.chest.studs(o.T, [(a, .885) for a in (-50, -30, -10, 10, 30, 50)], off=.018, r=.0045, col=B)
    o.coat(Q, length=.62, a0=20, flare=.13, folds=14, amp=.022, seed=4, gather=.5, tc="#8a8f98", tw=.006, tm=0, kind="cloth", pat="quilt", hem=lambda a: 1 + 0 * a, lining="#3a2a2c")
    # the sash: twice round, knotted at the hip, its fringed ends down the thigh
    for k, (v, t) in enumerate(((.225, .018), (.185, -.014))): o.chest.wrap(o.T, lambda a, v=v, t=t: v - .032 + t * np.sin(np.radians(a)), lambda a, v=v, t=t: v + .034 + t * np.sin(np.radians(a)), off=lambda a, vv, k=k: .021 + .003 * k + .0022 * np.sin(vv * 160 + 3 * np.sin(np.radians(a) * 2)), nu=44, nv=8, col=R, kind="cloth")
    q = o.hung(46, .20, .040); o.chest.gem(q, (np.sin(.8), 0, np.cos(.8)), r=.022, h=.018, col=R, setting=None, glow=0., sides=10, bone={"hips": 1.})
    S2 = o.c.skirt(top=.19, length=.50, flare=.12, off=.034)
    for a, l in ((40, .86), (54, .70)): o.chest.wrap(S2, 0, lambda x, l=l: l + 0 * x, a - 7, a + 7, off=lambda x, v: .004 + .004 * np.sin(np.radians(x) * 30), nu=10, nv=9, col=R, col2="#5c181e", tc=B, tw=.006, kind="cloth", edges="b", back=True, bone=o.SK)
    o.spaulder(S, B, r=.076, side=1, lames=3, pat="hammer"); o.spaulder(S, B, r=.070, side=-1, lames=1, pat="hammer")
    o.gloves("#3a2c26", cuff=S, tc=B, pat="hammer", plates=S, point_=0., v0=1.40, flare=.020); o.trousers("#3a4250", kind="cloth", pat="quilt"); o.cuisse(S, B, pat="hammer"); o.knee(S, B, r=.052)
    o.boots("#33261f", tc=B, plate=S, top=1.16, pat="hammer")


def voidweave(o):
    """Night cloth. By day it is only black; the constellations are woven into the folds and the lining, and splinters of the sky keep company with the hood."""
    K, P, Ob, E, M = "#17161c", "#1f1e27", "#23222c", "#8f86b8", "#4d4a5a"
    o.wear(.6, .2)
    o.hood(P, open_=44, peak=.075, tc=M, tm=0, kind="cloth", off=.016)
    o.mask([(0, .70, 1), (26, .66), (50, .70, 1), (44, .44), (24, .18), (0, -.08, 1)], Ob, tc=M, ridge=.018, off=.008, rw=30, tw=.003); o.slit([(8, .555, 1), (24, .60), (36, .63, 1), (28, .56), (14, .52, 1)], col="#b8aee0", glow=.55)
    r = np.random.default_rng(9)
    # splinters of black glass standing in a broken ring behind the hood, nothing holding them
    for i in range(9):
        t = np.radians(-58 + 37 * i); c = A(o.hd(np.sin(t) * .175, .045 + np.cos(t) * .165, -.085 - .02 * r.random())); d = A([np.sin(t + .25 * r.normal()), np.cos(t + .25 * r.normal()), -.15]); l = .040 + .045 * r.random(); w = .009 + .006 * r.random()
        if np.cos(t) > -.55: o.head.blade([tuple(c - d * l * .55) + (.0008, .0008), tuple(c - d * l * .1) + (w, .005), tuple(c + d * l * .25) + (w * .8, .0045), tuple(c + d * l) + (.0006, .0006)], (.2, .1, 1), n=8, col=Ob, col2=E, gp=3.5, kind="gem", glow=0., glow2=.10)
    o.shirt(P, kind="cloth"); o.sleeves(P, kind="cloth", v1=1.9, puff=.008, fold=.005)
    # the robe wraps over itself; sky shows only where it turns back
    o.chest.panel(o.T, [(-24, .20, 1), (-10, .50), (14, .78), (26, .95, 1), (56, .90), (76, .66), (80, .44), (70, .16, 1)], off=.0125, col=K, tc=M, tw=.0035, tm=0, kind="cloth"); o.chest.panel(o.T, [(26, .20, 1), (12, .50), (-12, .78), (-25, .95, 1), (-56, .90), (-76, .66), (-80, .44), (-70, .16, 1)], off=.0095, col=K, tc=M, tw=.0035, tm=0, kind="cloth")
    o.chest.wrap(o.T, .16, .94, 72, 288, off=.008, nu=26, nv=9, col=K, kind="cloth", edges="")
    for sg, off in ((1, .0165), (-1, .0135)): o.chest.panel(o.T, [(sg * -20, .24, 1), (sg * -7, .52), (sg * 16, .79), (sg * 28, .95, 1), (sg * 44, .93, 1), (sg * 30, .74), (sg * 8, .46), (sg * -8, .23, 1)], off=off, thick=.0022, col="#262338", tc="#9a94b4", tw=0, kind="satin", pat="stars")
    o.coat(K, length=.88, a0=18, flare=.17, folds=13, amp=.044, seed=17, kind="cloth", tc=M, tw=.003, tm=0, lining="#262338", turn=.9, vent=.08, hem=lambda a: .90 + .10 * ss(20, 170, np.abs((np.asarray(a) + 180) % 360 - 180)))
    S = o.c.drape(top=.20, length=.88, flare=.17, off=.012, folds=13, amp=.044, seed=17, vent=.08, open_=18, back=.35); F = Folds(13, 17); mid = np.degrees((F.e[1:] + F.e[:-1]) / 2)
    with both(o.chest, o.SK):                                                                       # and in the valleys: a few woven stars
        for e in np.degrees(F.e[1:7]):
            for k in range(7): v = .30 + .62 * r.random(); a = e + r.normal() * 1.6; q, n = S.at(a, v, .0030); (24 < a < 174) and v < .88 and o.chest.stud(q[0], n[0], .0016 + .0022 * r.random() ** 3, col="#cfc8f0", kind="glow", glow=.35, bone=o.SK)
    o.cape(K, tc=M, tm=0, kind="cloth", length=.62, width=.19, flare=.10, depth=.108, top=.955, folds=10, amp=.034, seed=8, inside="#262338", tw=.003, hem=lambda a: .80 + .20 * point(a, 0, 90))
    o.chest.wrap(o.c.collar(low=.87, h=.085, lean=.42, r0=.086, rz=.082), -.4, 1.0, off=lambda a, v: .008 + .007 * np.sin(np.radians(a) * 3 + v * 7), nu=36, nv=9, col=K, kind="cloth", back=True, bone={"chest": .9, "neck": .1})
    q, n = o.T.at(0, .855, .040); o.chest.tube([tuple(q[0] + [np.sin(t) * .021, np.cos(t) * .021, 0]) + (.0022 + .0012 * (1 - np.cos(t)),) for t in np.linspace(.5, 5.8, 22)], 6, 30, up=(0, 0, 1), col="#9a98a8", kind="metal")   # a sickle moon at the throat
    o.belt(Ob, v=.19, w=.030, buckle=None, off=.024, kind="cloth"); o.belt(Ob, v=.215, w=.014, buckle=None, off=.030, kind="cloth", tilt=.02)
    def shards():
        for i in range(7): u = r.random(); c = o.H.sh + A([.0 + .055 * u, .052 - .035 * u, -.055 + .018 * i]); d = A([.35 + .5 * r.random(), .8, -.3 + .1 * i - .2 * r.random()]); d /= np.linalg.norm(d); l = .045 + .055 * r.random(); w = .010 + .006 * r.random(); o.chest.blade([tuple(c - d * .012) + (w * .8, .006), tuple(c + d * l * .4) + (w, .007), tuple(c + d * l) + (.0008, .0008)], (d[2] + .3, 0, -d[0]), n=6, col=Ob, col2=E, gp=5., kind="gem", glow=0., glow2=.08, bone=SH)
    with both(o.chest): shards()
    o.gloves(P, v0=1.6, plates=Ob); o.bracer(Ob, M, "strapped", v0=1.30, kind="metal"); o.trousers(P, kind="cloth"); o.knee(Ob, M, r=.048); o.boots("#1a191f", top=1.10, tc=M, tm=0, sole="#0f0e12", dip=.16)


def thornbark(o):
    """Living bark in long plates bound with green withies, moss where they meet, and in the antlers a nest nobody had the heart to move."""
    B, D, L, M, W = "#574129", "#33271b", "#3d4c26", "#73803c", "#6d6a3a"
    o.wear(.8, .8)
    o.head.wrap(o.Hm, lambda a: .74 - .30 * ss(40, 120, np.abs((a + 180) % 360 - 180)), lambda a: .86 - .18 * ss(40, 160, np.abs((a + 180) % 360 - 180)) + .05 * peaks(a, 30), off=.027, nu=48, nv=3, col=B, kind="bone", pat="bark", back=True)
    for k in range(2): o.head.tube([tuple(o.Hm.at(a, .80 - .24 * float(ss(40, 140, abs(a))) + .035 * np.sin(np.radians(a) * 6 + np.pi * k), .036)[0][0]) + (.0034,) for a in range(-180, 181, 10)], 5, 72, col=W, col2="#4f5a2c", kind="cloth")
    o.horns([(.066, .070, .022, .012), (.098, .120, .010, .011), (.150, .170, -.015, .009), (.165, .235, -.030, .007), (.140, .300, -.030, .0016)], "#3a2c1e", "#a08a60", n=20)
    for a, b, c in (((.104, .128, .006), (.108, .170, .045), (.098, .205, .060)), ((.146, .166, -.012), (.196, .186, -.005), (.226, .222, .010)), ((.163, .225, -.028), (.200, .265, -.040), (.208, .305, -.035)), ((.120, .142, .0), (.135, .150, -.06), (.150, .175, -.095))): o.horns([a + (.007,), b + (.0045,), c + (.001,)], "#4a3826", "#b09a70", n=9, sides=5)
    r = np.random.default_rng(2); c = A(o.hd(.134, .176, .012))                                      # the nest: a ring of twigs in the fork, three eggs
    for i in range(38): t = r.random() * 6.28; u = t + .9 + r.random() * .7; R1, R2 = .030 + .009 * r.random(), .030 + .009 * r.random(); y = -.012 + .024 * r.random(); o.head.tube([tuple(c + [np.cos(t) * R1, y, np.sin(t) * R1]) + (.0013,), tuple(c + [np.cos((t + u) / 2) * (R1 + .004), y + .003, np.sin((t + u) / 2) * (R1 + .004)]) + (.0015,), tuple(c + [np.cos(u) * R2, y + .004 * r.normal(), np.sin(u) * R2]) + (.0009,)], 4, 5, col=["#6a5638", "#4f3f28", "#857046"][i % 3], kind="cloth")
    o.head.tube([tuple(c + [0, -.016, 0]) + (.006,), tuple(c + [0, -.012, 0]) + (.024,), tuple(c + [0, .000, 0]) + (.029,), tuple(c + [0, -.002, 0]) + (.010,)], 9, 7, up=(0, 0, 1), col="#5a4a30", kind="cloth")
    for i in range(3): t = i * 2.1; e = c + A([np.cos(t) * .011, .006, np.sin(t) * .011]); o.head.tube([tuple(e + [0, y, 0]) + (w,) for y, w in ((-.010, .002), (-.006, .0075), (0, .0092), (.007, .0066), (.012, .001))], 8, 9, up=(0, 0, 1), col="#8fa8a4", kind="bone")
    with both(o.head):
        for i in range(9): a = 14 + i * 18; q, n = o.Hm.at(a, .82 - .02 * i, .030); l = .8 + .7 * r.random(); o.head.blade([tuple(q[0]) + (.003, .002), tuple(q[0] + n[0] * .014 * l + A([0, .012, 0])) + (.010 * l, .003), tuple(q[0] + n[0] * .030 * l + A([0, .030 * l - .01, -.012])) + (.001, .001)], n[0], n=6, col=L, col2=M, kind="satin")
    o.shirt("#3a3826", kind="cloth"); o.sleeves("#3a3826", kind="cloth", puff=.006, fold=.004)
    # plates of bark, split and overlapping like the trunk's own, each tied to the next
    for i, (v, h, w0, w1) in enumerate(((.66, .24, 5, 62), (.44, .27, 3, 74), (.22, .26, 4, 70))):
        with both(o.chest): o.chest.panel(o.T, [(w0, v + h * .95, 1), (w1 * .5, v + h * 1.06), (w1, v + h * .80, 1), (w1 + 3, v + h * .4), (w1 - 4, v - .015, 1), (w1 * .55, v - .055), (w0 + 9, v - .01), (w0 + 1, v - .07, 1)], off=.010 + .0035 * i, thick=.0055, bulge=.010, res=.017, col=B if i % 2 == 0 else "#4b3a26", col2=D, gp=2., kind="bone", pat="bark")
    for i in range(6): v = .84 - .118 * i; o.chest.panel(o.T, [(180 - 72 + 5 * (i % 2), v, 1), (180 - 30, v + .022), (180 + 26, v + .008), (180 + 70, v + .012, 1), (180 + 66, v - .10, 1), (180 + 20, v - .135), (180 - 24, v - .118), (180 - 68, v - .10, 1)], off=.009 + .003 * (i % 2), thick=.005, bulge=.006, res=.020, col=B if i % 2 else "#4b3a26", col2=D, gp=2., kind="bone", pat="bark")
    for v0, v1 in ((.63, .60), (.41, .39)): 
        for k in range(2): o.chest.tube([tuple(o.T.at(a, v0 + (v1 - v0) * abs(a) / 180. + .014 * np.sin(np.radians(a) * 9 + np.pi * k), .027)[0][0]) + (.0034,) for a in range(-180, 181, 8)], 5, 90, col=W, col2="#56602e", kind="cloth")
    for a, v in ((-8, .62), (14, .40), (-38, .61), (52, .41), (150, .60), (205, .40)):
        for k in range(5): q, n = o.T.at(a + r.normal() * 7, v + r.normal() * .02, .028); q, n = q[0], n[0]; o.chest.blade([tuple(q) + (.007, .004), tuple(q + n * .007 + [0, -.008, 0]) + (.009, .004), tuple(q + n * .003 + [0, -.026, 0]) + (.001, .001)], n, n=5, col="#3f4a24", col2="#7c8440", kind="cloth")
    # below the belt: long strips of inner bark over moss-dyed wool, no two the same length
    o.coat(L, length=.56, a0=14, flare=.13, folds=13, amp=.034, seed=31, kind="cloth", hem=lambda a: .90 + .06 * np.sin(np.radians(a) * 5) + .04 * np.sin(np.radians(a) * 17), split=False)
    S = o.c.skirt(top=.18, length=.52, flare=.13, off=.030)
    for i in range(15): a = 26 + i * 22; l = .52 + .46 * r.random(); w = 5.5 + 3.5 * r.random(); o.chest.panel(S, [(a - w, 0, 1), (a + w, 0, 1), (a + w * 1.15, l * .5), (a + w * .7, l * .93, 1), (a + w * .1, l * .84), (a - w * .5, l, 1), (a - w * 1.1, l * .5)], off=.003 + .004 * (i % 2), thick=.004, res=.024, col=[B, "#66502f", "#4b3a26"][i % 3], col2=D, gp=1.6, kind="bone", pat="bark", back=True, bone=o.SK)
    o.rope(o.chest, o.T, [(a, .19 + .014 * np.sin(a * .12)) for a in range(-180, 181, 12)], col=W, r=.0065, off=.042); o.rope(o.chest, o.T, [(a, .185 - .014 * np.sin(a * .12)) for a in range(-180, 181, 12)], col="#565c30", r=.0060, off=.040)
    # shoulders: a slab of bark, and the only leaves
    with both(o.chest, SH):
        for i, (v, l, a) in enumerate(((.02, .12, 20), (.0, .14, -22), (-.06, .12, 62), (-.04, .11, -62), (.12, .10, 0))): q, n = o.A.at(a, v, .010); q, n = q[0], n[0]; o.chest.blade([tuple(q - o.H.down * .035) + (.026, .012), tuple(q + n * .022 + o.H.down * l * .3) + (.034, .012), tuple(q + n * .034 + o.H.down * l) + (.012, .004)], n, n=9, col=B, col2=D, kind="bone", pat="bark")
        for i in range(26): a, v = -90 + 180 * r.random(), -.10 + .16 * r.random(); q, n = o.A.at(a, v, .026); q, n = q[0], n[0]; d = n * .6 + A([r.normal() * .4, .2 + .5 * r.random(), r.normal() * .5]); d /= np.linalg.norm(d); l = .022 + .030 * r.random(); o.chest.blade([tuple(q) + (.002, .0015), tuple(q + d * l * .55) + (l * .30, .0015), tuple(q + d * l + [0, -.008, 0]) + (.0008, .0006)], n + A([0, .8, 0]), n=6, col=[L, "#2f3d20", "#56602a"][i % 3], col2=[M, "#5f7034", "#a08a44"][i % 3], kind="satin", bone=SH)
    o.chest.wrap(o.c.collar(low=.885, h=.055, lean=.8, r0=.082, rz=.078), -.3, 1.0, off=lambda a, v: .010 + .007 * np.sin(np.radians(a) * 7 + v * 9), nu=48, nv=8, col="#3f4a24", col2="#6a7438", kind="cloth", back=True, bone={"chest": .9, "neck": .1})
    o.gloves("#3a3020", v0=1.6); o.bracer(B, W, "strapped", v0=1.26, kind="bone", pat="bark"); o.elbow(B, D, pat="bark")
    o.trousers("#35301f", kind="cloth"); o.cuisse(B, D, pat="bark", kind="bone", tm=0); o.knee(B, D, pat="bark"); o.boots(D, top=1.10, tc=W, tm=0, plate=B, ptc=D, pat="bark", sole="#1f1610", kind="bone")


def argent_bastion(o):
    """A cathedral that walks: buttressed shoulders, tracery cut into brushed silver, and a small rose window lit in the breast."""
    S, N, B, L = "#a3a8b0", "#1c2a4c", "#93794a", "#7d828c"
    o.wear(.6, .4, tone=.8)
    o.head.wrap(o.Hm, lambda a: .62 - .18 * ss(30, 90, np.abs(a)), lambda a: .74 + .20 * point(a, 0, 34) - .10 * ss(30, 110, np.abs(a)), -112, 112, off=.018, nu=36, nv=4, col=S, tc=B, tw=.004, kind="metal", back=True); o.head.gem(o.hd(0, .070, .108), (0, .25, 1), r=.010, col="#3a5a94", glow=.08, setting=B, long=1.6)
    with both(o.head):
        for i in range(8): t = i / 7; o.head.blade([o.hd(.088, .034 - .010 * i, .000) + (.006, .003), o.hd(.108 + .012 * t, .070 - .012 * i + .03 * (1 - t), -.046 - .008 * i) + (.0125 - .004 * t, .0032), o.hd(.122 - .01 * t, .150 - .130 * t ** .8, -.125 + .010 * i) + (.0010, .001)], (1, 0, .25), n=9, col=L, col2="#c4c8cc", kind="metal")
        o.head.gem(tuple(o.Hm.at(88, .52, .022)[0][0]), (1, 0, .2), r=.013, h=.006, col=B, glow=0., setting=S, sides=12); o.head.panel(o.Hm, [(58, .52, 1), (92, .50, 1), (84, .20), (66, -.02, 1), (60, .22)], off=.014, col=S, tc=B, tw=.0035, kind="metal", res=.012, back=True)
    o.shirt(N, kind="cloth"); o.sleeves("#6d727c", kind="metal", pat="mail"); o.breast(S, B, ridge=.004, high=.86, low=.14, pat="none", back=False, bulge=.010, off=.011); o.back(S, B, "blades", off=.011)
    # the rose window: eight petals of old glass in lead, a stone ring round them
    c, n0 = [x[0] for x in o.T.at(0, .60, .026)]; u = A([1., 0, 0]); w = np.cross(n0, u); w /= np.linalg.norm(w)
    P_ = lambda x, y, z=0.: c + u * x + w * y + n0 * z
    o.chest.tube([tuple(P_(0, 0, z)) + (q,) for q, z in ((.002, -.002), (.050, -.002), (.050, .003), (.002, .004))], 24, 8, up=tuple(u), col="#22242c", kind="metal")
    for k in range(8):
        t = k * np.pi / 4 + np.pi / 8; cc = [("#7a2a30", 0), ("#2c4a80", 0)][k % 2][0]; d = lambda x, s, z: P_(np.cos(t) * x - np.sin(t) * s, np.sin(t) * x + np.cos(t) * s, z)
        o.chest.blade([tuple(d(.013, 0, .005)) + (.002, .0010), tuple(d(.028, 0, .006)) + (.0098, .0014), tuple(d(.042, 0, .005)) + (.0060, .0010), tuple(d(.045, 0, .005)) + (.001, .0008)], n0, n=9, col=cc, col2="#c89a4c", gp=2.2, kind="gem", glow=.16)
        o.chest.tube([tuple(P_(np.cos(t + np.pi / 8) * x, np.sin(t + np.pi / 8) * x, .007)) + (.0016,) for x in (.010, .049)], 4, 3, up=tuple(n0), col=S, kind="metal")
    for q, y in ((.050, .0042), (.0115, .0026)): o.chest.tube([tuple(P_(np.cos(t) * q, np.sin(t) * q, .006)) + (y,) for t in np.linspace(0, 2 * np.pi, 33)], 6, 40, up=tuple(n0), col=S if q > .02 else B, kind="metal")
    o.chest.gem(P_(0, 0, .006), n0, r=.0085, col="#d8b060", glow=.35, setting=None, sides=10)
    # lancet arches chased into the belly plate, three a side
    with both(o.chest):
        for i in range(3):
            a0 = 9 + 17 * i; b = .225 + .030 * i; h = .155 - .018 * i
            for g, r_ in ((6.5, .0021), (3.8, .0013)): o.chest.line(o.T, [(a0 - g, b), (a0 - g, b + h * .55), (a0 - g * .45, b + h * .86), (a0, b + h), (a0 + g * .45, b + h * .86), (a0 + g, b + h * .55), (a0 + g, b)], off=.0235, r=r_, col=B, kind="metal", n=22)
    o.collar(S, h=.10, gap=24, lean=.38, tc=B, kind="metal", pat="none", back=.4, peak=.15)
    o.coat(N, length=.84, a0=36, flare=.17, folds=11, amp=.040, seed=12, tc="#8c8f98", tw=.010, kind="cloth", lining="#4a2028", hem=lambda a: .90 + .10 * point(a, 150, 90)); o.tabard(N, "#8c8f98", .46, w=17, pat="none", tm=1)
    S3 = o.c.skirt(top=.10, length=.46, flare=.07, off=.018); o.chest.line(S3, [(0, .10), (0, .45), (0, .80)], off=.012, r=.0022, col="#8c8f98", kind="satin", bone=o.SK); [o.chest.line(S3, [(-7, v), (0, v + .035), (7, v)], off=.012, r=.0018, col="#8c8f98", kind="satin", bone=o.SK) for v in (.22, .36, .50, .64)]
    o.tassets(S, B, [(22, .24), (58, .27), (96, .28)], pat="none"); o.belt("#3a2c22", v=.20, w=.026, buckle=B, off=.030)
    # shoulders like the outside of an apse: a dome, then flying ribs down to the arm
    D = o.spaulder(S, B, r=.076, lames=3, rim=.005)
    with both(o.chest, SH):
        for a in (-72, -36, 0, 36, 72): P, N_ = D.at(np.full(4, a), [.10, .42, .74, .98], .004); q, m = o.A.at(a, .50, .020); o.chest.tube([tuple(x) + (w_,) for x, w_ in zip(P, (.0022, .0034, .0040, .0044))] + [tuple(P[-1] * .45 + q[0] * .55 + m[0] * .022) + (.0042,), tuple(q[0]) + (.0034,)], 6, 20, col=L, col2="#b4b8be", kind="metal", bone=SH)
        q, m = D.at(0, .03, .0); o.chest.tube([tuple(q[0] + m[0] * z) + (w_,) for z, w_ in ((0, .010), (.006, .006), (.012, .0085), (.022, .006), (.046, .0008))], 8, 12, up=(0, 0, 1), col=B, kind="metal", bone=SH)
    o.gloves("#2a3350", cuff=S, tc=B, v0=1.30, pat="none", plates=S, point_=.22); o.elbow(S, B, r=.044); o.trousers(N, kind="cloth"); o.cuisse(S, B, pat="none"); o.knee(S, B, r=.054, wing=1.); o.boots("#23293a", top=1.10, tc=B, plate=S, ptc=B, pat="none")


def tidescale(o):
    """Mail made of a real catch: pewter at the shoulder, sea-green by the knee, roped with net and floats, the backbone of something large down the spine."""
    P, G, D, Bn, Ro, Ne = "#6d7678", "#2f5a55", "#203c42", "#b4a98e", "#8a7650", "#4d5a4c"
    o.wear(.7, .3, tone=.8)
    o.mane("#2b4a50", "#6f9490", sides=.06, back=.16, fringe=.0, part=0, w=.018, seed=9, fall=.1)
    if True: o.head.q, o.head.n = [], 0           # it leaves the wearer's own hair showing
    def spine(p, root, d, l, w, up, bone=None, membrane=True):
        """One bone ray of a fin."""
        root, d = A(root), A(d) / np.linalg.norm(d); kw = {} if bone is None else {"bone": bone}; p.blade([tuple(root) + (w, w * .8), tuple(root + d * l * .5 + [0, .004, 0]) + (w * .7, w * .6), tuple(root + d * l) + (.0006, .0006)], up, n=7, col=Bn, col2="#7d735c", kind="bone", **kw)
    def web(p, roots, dirs, ls, up, bone=None):
        """Skin between the rays, torn at the edge."""
        for (a, da, la), (b, db, lb) in zip(zip(roots, dirs, ls), list(zip(roots, dirs, ls))[1:]):
            a, b = A(a), A(b); m = (a + b) / 2; d = A(da) / np.linalg.norm(da) + A(db) / np.linalg.norm(db); d /= np.linalg.norm(d); l = (la + lb) / 2 * .72; p.blade([tuple(m) + (np.linalg.norm(b - a) * .5, .0010), tuple(m + d * l * .55) + (np.linalg.norm(b - a) * .62, .0009), tuple(m + d * l) + (np.linalg.norm(b - a) * .30, .0007)], up, n=6, col=D, col2="#6a948a", kind="satin", **({} if bone is None else {"bone": bone}))
    o.head.wrap(o.Hm, lambda a: .62 - .16 * ss(30, 100, np.abs(a)), lambda a: .74 + .12 * point(a, 0, 30), -116, 116, off=.018, nu=32, nv=4, col=P, tc=Bn, tw=.003, tm=0, kind="metal", pat="hammer", back=True)
    with both(o.head):
        R = [o.hd(.094, .050 - i * .016, -.004 - i * .004) for i in range(6)]; Dd = [(.050 - i * .004, .070 - i * .034, -.075 - i * .002) for i in range(6)]; Ls = [.075, .098, .105, .098, .080, .055]
        for a, b, l in zip(R, Dd, Ls): spine(o.head, a, b, l, .0040, (.5, 0, 1))
        web(o.head, R, Dd, Ls, (1, .2, .8))
    o.head.gem(o.hd(0, .070, .110), (0, .2, 1), r=.011, h=.007, col="#8aa8a0", glow=.05, setting=Bn, sides=10)
    o.shirt(P, kind="metal", pat="scale", tc=G, col2=P); o.sleeves(P, col2=G, gp=1.6, kind="metal", pat="scale", tc=D, v1=1.8)
    o.coat(P, col2=G, gp=1.1, length=.52, a0=10, flare=.09, folds=9, amp=.016, seed=41, kind="metal", pat="scale", tc=D, tw=0, hem=lambda a: .92 + .08 * peaks(a, 24), vent=.05)
    # half a cuirass: turtle-smooth plates on the left, laced over net
    o.chest.wrap(o.T, .30, .90, off=lambda a, v: .0085, nu=2, nv=2, a0=178, a1=182, col=D, kind="leather")
    for i, v in enumerate((.70, .55, .40, .25)): o.chest.wrap(o.T, v - .02, lambda a, v=v: v + .145 + .012 * np.cos(np.radians(a) * 2), -84, 84, off=lambda a, vv, i=i, v=v: .010 + .0012 * i + .004 * np.sin(np.pi * np.clip((vv - v) / .145, 0, 1)), nu=26, nv=5, col=D, col2="#38605e", tc=Bn, tw=.0035, tm=0, kind="bone", pat="wave", edges="tb")
    for sg in (1, -1):
        for v in (.32, .47, .62, .77): q, n = o.T.at(sg * 74, v, .020); o.chest.stud(q[0], n[0], .0055, col=Bn, kind="bone")
    # the backbone, neck to belt, ribs lying round either side
    for i in range(10):
        v = .88 - .072 * i; q, n = o.T.at(180, v, .018); q, n = q[0], n[0]; z = 1 - .035 * i; o.chest.tube([tuple(q + [0, .017, 0]) + (.0085 * z,), tuple(q + n * .004) + (.0065 * z,), tuple(q - [0, .017, 0]) + (.0092 * z,)], 7, 7, up=tuple(n), col=Bn, col2="#8c8268", kind="bone"); spine(o.chest, q + n * .004, n + A([0, -.7, 0]), .050 * (1.25 - abs(i - 4) * .09), .0042, (1, 0, 0))
        if i < 8: [o.chest.line(o.T, [(180 + sg * 3, v), (180 + sg * 24, v - .012), (180 + sg * (46 + 4 * (i % 2)), v - .055)], off=.015, r=.0040, r1=.0012, col=Bn, col2="#8c8268", kind="bone") for sg in (1, -1)]
    # net over the hips, hung with floats and one last fish
    SN = o.c.skirt(top=.17, length=.44, flare=.105, off=.028)
    for k in range(-1, 9):
        for sg in (1, -1): pts = [(70 + k * 22 + sg * x * 60, x) for x in np.linspace(0, 1, 9)]; pts = [p for p in pts if 46 <= p[0] <= 236]; len(pts) > 2 and o.chest.line(SN, pts, off=.0, r=.0013, col=Ro, kind="cloth", bone=o.SK, n=len(pts) * 3, sides=4)
    o.chest.line(SN, [(a, 1. + .03 * np.sin(np.radians(a) * 7)) for a in range(46, 237, 10)], off=0, r=.0034, col=Ro, kind="cloth", bone=o.SK, n=60)
    for a in range(58, 236, 29): q, n = SN.at(a, 1.0, .010); q, n = q[0], n[0]; o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((-.013, .003), (-.009, .011), (0, .0135), (.009, .011), (.013, .003))], 9, 9, up=(0, 0, 1), col=["#8a5a3a", "#5d7a74", "#a08a5c"][a % 3], kind="bone" if a % 3 else "gem", glow=0., bone=o.SK)
    q = o.hung(40, .15, .050); o.chest.blade([tuple(q) + (.003, .002), tuple(q - [0, .012, 0]) + (.010, .003), tuple(q - [0, .028, 0]) + (.004, .003), tuple(q - [0, .055, 0]) + (.015, .008), tuple(q - [0, .090, 0]) + (.012, .008), tuple(q - [0, .112, 0]) + (.002, .002)], (np.sin(.7), 0, np.cos(.7)), n=16, col="#5f7a7a", col2="#b0b8b0", kind="gem", glow=0., bone={"hips": 1.})
    o.rope(o.chest, o.T, [(a, .19 + .010 * np.sin(a * .06)) for a in range(-180, 181, 18)], col=Ro, r=.0075, off=.030); o.rope(o.chest, o.T, [(a, .150 - .010 * np.sin(a * .06)) for a in range(-180, 181, 18)], col=Ro, r=.0065, off=.030)
    o.chest.line(o.T, [(-46, .92), (-8, .66), (40, .40), (80, .26), (130, .34), (180, .56), (226, .82), (290, .955), (314, .92)], off=.026, r=.0065, col=Ro, kind="cloth", n=60)
    with both(o.chest, SH):
        o.shingle(o.chest, o.A, [-.08, .03, .14, .25, .36], 24, -104, 104, .068, .0165, "#7c8486", "#3f6a64", off=.012, flare=.014, kind="metal", bone=SH)
        R = [o.H.sh + A([.018, .052, .034 - i * .024]) for i in range(5)]; Dd = [(.7, .75 + .1 * i, .25 - .30 * i) for i in range(5)]; Ls = [.050, .072, .085, .078, .055]
        for a, b, l in zip(R, Dd, Ls): spine(o.chest, a, b, l, .0045, (0, 0, 1), SH)
        web(o.chest, R, Dd, Ls, (.8, -.6, .2), SH)
    o.collar(D, h=.075, gap=34, lean=.6, tc=Bn, tm=0, kind="leather"); o.gloves("#2c3a3a", v0=1.6); o.bracer(D, Bn, "strapped", v0=1.30, kind="bone", pat="wave")
    o.trousers("#25393a", kind="leather"); o.knee(D, Bn, r=.046, pat="wave"); o.boots("#24302f", top=1.18, tc=Bn, tm=0, cuff="#4d5a4c", sole="#141a1a")
    with both(o.feet): [o.feet.tube([tuple(o.G.at(a, v + .02 * np.sin(np.radians(a)), .0115)[0][0]) + (.0034,) for a in range(-180, 181, 24)], 5, 22, col=Ro, kind="cloth") for v in (1.42, 1.47, 1.72, 1.77)]


def wyrmscale(o):
    """The wyrm itself, worn: its upper jaw for a helm, teeth over the brow, shed scale laced on hide, embers left in the seams."""
    R, Sc, K, E, B, T = "#4a1c18", "#2c1f1e", "#1c1616", "#ff6a24", "#7d5c34", "#b8a684"
    o.wear(.85, .5)
    Hm = o.Hm; h = o.head
    h.wrap(Hm, lambda a: .60 - .56 * ss(55, 115, np.abs((a + 180) % 360 - 180)), .985, off=.013, nu=32, nv=10, col=Sc, col2="#3f2420", kind="bone", pat="scale", tc="#5a2a20", tm=0, edges="t", back=True); o.close(Hm, .985, .013, col=Sc, kind="bone", pat="scale", tc="#5a2a20", tm=0)
    # the jaw: a wedge of skull over the forehead, nostrils, a row of teeth hanging along each side, its own shut eyes
    snout = Surf(lambda a, v: np.stack([np.sin(a) * (.098 - .046 * np.clip(v, 0, 2) ** 1.3), o.H.head + .105 + .072 - .020 * v + np.cos(a) * (.052 - .024 * v), .020 + .135 * v + 0 * a], 1), lambda a, v: np.stack([0 * a, o.H.head + .105 + .060 + 0 * a, .02 + .13 * v], 1), .07, .135)
    h.wrap(snout, 0, 1., -100, 100, off=lambda a, v: .0035 * np.maximum(np.sin(v * 17), 0) * np.exp(-(a / 40) ** 2) + .007 * np.exp(-((np.abs(a) - 58) / 16) ** 2) * ss(.0, .3, v) * ss(.8, .45, v), nu=34, nv=14, col="#3f2420", col2=Sc, kind="bone", pat="scale", tc="#5a2a20", tm=0, back=True, edges="s")
    q = snout.at(np.linspace(-100, 100, 15), np.full(15, 1.), 0.)[0]; c = q.mean(0) + [0, 0, .012]; h.add(np.concatenate([q, [c]]), np.tile([0, .1, 1.], (16, 1)), [[i, i + 1, 15] for i in range(14)], Sc, kind="bone")
    with both(h):
        for i in range(7): v = .16 + .135 * i; p, n = snout.at(100, v, -.001); l = (.018, .024, .020, .028, .022, .036, .026)[i]; h.blade([tuple(p[0] + [0, .006, 0]) + (.0062, .005), tuple(p[0] + [.002, -l * .45, .001]) + (.0050, .0042), tuple(p[0] + [-.001, -l, .004]) + (.0006, .0006)], (1, 0, 0), n=7, col=T, col2="#dcd0b4", kind="bone")
        p, n = snout.at(56, .34, .010); h.panel(snout, [(44, .26, 1), (56, .40), (70, .50, 1), (62, .32)], off=.0085, thick=.0015, res=.01, col="#0d0908", kind="cloth"); h.line(snout, [(46, .27), (58, .37), (69, .47)], off=.011, r=.0014, col=E, kind="glow", glow=.45)
        p, n = snout.at(24, .93, .002); h.gem(p[0], n[0] + A([0, 0, 1]), r=.0055, h=.001, col="#0d0908", glow=0., setting="#4a2a22", sides=8)
        for i in range(4): p, n = Hm.at(70 + 18 * i, .60 - .09 * i, .014); h.blade([tuple(p[0]) + (.011, .008), tuple(p[0] + n[0] * .018 + [0, .008, -.018]) + (.007, .006), tuple(p[0] + n[0] * .028 + [0, .018, -.052 + .006 * i]) + (.0008, .0008)], n[0], n=7, col=Sc, col2="#8a7450", gp=2., kind="bone")
    o.horns([(.056, .090, .010, .020), (.086, .130, -.030, .018), (.106, .152, -.090, .014), (.104, .176, -.150, .009), (.086, .214, -.186, .0014)], K, "#9a7f52", n=22, sides=9)
    for i in range(5): h.blade([o.hd(0, .132 - .022 * i, -.005 - .036 * i) + (.010, .008), o.hd(0, .156 - .024 * i, -.030 - .042 * i) + (.006, .005), o.hd(0, .168 - .030 * i, -.062 - .046 * i) + (.001, .001)], (1, 0, 0), n=7, col=Sc, col2="#8a7450", gp=2, kind="bone")
    o.shirt("#33211c", kind="leather"); o.sleeves("#33211c", kind="leather", puff=.004, fold=.003)
    # laced hide with the scales left on in great overlapping rows; the light is only in the gaps
    o.chest.wrap(o.T, .16, .93, off=.007, nu=36, nv=10, col="#3a1a14", col2="#5a2a1a", kind="leather", edges="")
    o.chest.wrap(o.T, .24, .82, -70, 70, off=.0085, nu=24, nv=7, col="#c24a18", col2="#6a2410", kind="glow", glow=.10, edges="", lip=False)
    for a0, a1 in ((-84, 84), (96, 264)): o.shingle(o.chest, o.T, [.86, .755, .65, .545, .44, .335, .23], 16.8, a0, a1, .098, .0225, Sc, "#5a2820", off=.013, flare=.010, kind="bone", th=.0045)
    for i in range(6): v = .27 + .10 * i; q, n = o.T.at(0, v, .026); o.chest.blade([tuple(q[0] + [0, .040, -.003]) + (.018, .004), tuple(q[0]) + (.026, .007), tuple(q[0] - [0, .038, -.004]) + (.010, .003)], n[0], n=8, col="#6a4a34", col2="#8a6a48", kind="bone")
    with both(o.chest):
        for i in range(6): v = .26 + .10 * i; o.chest.line(o.T, [(84, v), (90, v + .03), (96, v + .06)], off=.020, r=.0020, col="#a08a64", kind="cloth"); o.chest.line(o.T, [(96, v), (90, v + .03), (84, v + .06)], off=.021, r=.0020, col="#a08a64", kind="cloth")
    # tails: the wing, cut down the bones
    S = o.c.skirt(top=.20, length=.90, flare=.21, off=.014, folds=0, pw=1.2, back=.35); hem = lambda a: 1 - .30 * np.maximum(np.sin(np.pi * ((np.asarray(a) - 34) / 36.2 % 1)), 0) ** .8
    with both(o.chest, o.SK):
        o.chest.wrap(S, 0, hem, 34, 179, off=lambda a, v: .020 * np.sin(np.pi * ((a - 34) / 36.2 % 1)) * -v, nu=44, nv=14, col="#33120f", col2="#6a2c1c", gp=1.7, kind="leather", edges="b", tc=K, tw=.004, tm=0, back=True, bone=o.SK, inside="#5a241a")
        for k in range(5): a = min(34 + 36.2 * k, 178); o.chest.line(S, [(a, 0), (a, .5), (a, .985)], off=.007, r=.0062, r1=.0020, col="#2a1a18", col2="#6a5236", kind="bone", bone=o.SK, n=14, sides=6)
        for k in range(4):                                                                         # veins between them
            for j in range(3): a = 34 + 36.2 * (k + .5); v = .30 + .17 * j; o.chest.line(S, [(a - 16, v - .10), (a - 5, v), (a + 3, v + .07)], off=lambda x, y: .003 - .020 * np.sin(np.pi * ((x - 34) / 36.2 % 1)) * y, r=.0014, r1=.0005, col="#1f0c0a", kind="leather", bone=o.SK, n=9, sides=4)
        o.shingle(o.chest, o.c.skirt(top=.16, length=.2, flare=.06, off=.026), [.0, .30, .60], 18, 12, 150, .092, .020, Sc, "#5a2820", off=.004, flare=.012, kind="bone", bone=o.SK)
    o.belt(K, v=.20, w=.036, tc=B, buckle=B, off=.030)
    o.collar("#33211c", h=.085, gap=38, lean=.6, tc=B, kind="leather", peak=.25)
    with both(o.chest, SH):
        o.shingle(o.chest, o.A, [-.08, .04, .16, .28, .40], 27, -108, 108, .085, .021, Sc, "#5a2820", off=.014, flare=.022, kind="bone", th=.0045, bone=SH)
        for i, z in enumerate((.036, .010, -.016, -.040)): c = o.H.sh + A([.004, .056, z]); l = (.085, .105, .10, .075)[i]; o.chest.blade([tuple(c + [-.020, -.006, 0]) + (.010, .010), tuple(c + [.018, .020, 0]) + (.0105, .010), tuple(c + [.055, .006, .004]) + (.008, .008), tuple(c + [.055 + l * .28, -l * .36, .010]) + (.0012, .0012)], (0, 0, 1), n=13, col="#2a1c1a", col2="#a08a64", gp=1.8, kind="bone", bone=SH)     # a claw laid over each shoulder
    o.gloves(K, v0=1.6, plates="#2c1f1e"); o.bracer(Sc, B, "strapped", v0=1.26, kind="bone", pat="scale"); o.elbow(Sc, B, spike=.05); o.trousers("#2a1a17", kind="leather"); o.cuisse(Sc, B, pat="scale", kind="bone", tm=1); o.knee(Sc, B, r=.054)
    o.boots(K, top=1.10, tc=B, strap="#4a2a20", sole="#120d0c")
    with both(o.feet, "ankle_*"):
        for x in (-.020, .004, .028): b = A([o.H.hipj[0] + x, .034, .118]); o.feet.blade([tuple(b) + (.009, .009), tuple(b + [x * .3, .008, .034]) + (.0075, .008), tuple(b + [x * .4, -.022, .066]) + (.001, .001)], (0, 1, 0), n=7, col="#2a1c1a", col2="#a08a64", kind="bone")


def sunforged(o):
    """Old gold over scorched red: the sun beaten into the breast, its rays running out over the ribs, and behind the head the disc itself, tarnished like a relic."""
    G, G2, R, H, D = "#92733a", "#6d5228", "#5c1f1a", "#f2c468", "#2e211a"
    o.wear(.75, .4, tone=.7)
    o.head.wrap(o.Hm, lambda a: .60 - .10 * ss(30, 110, np.abs((a + 180) % 360 - 180)), lambda a: .73 - .08 * ss(30, 120, np.abs((a + 180) % 360 - 180)) + .10 * point(a, 0, 26), off=.019, nu=44, nv=4, col=G, tc=G2, tw=.003, kind="metal", back=True); o.head.gem(o.hd(0, .072, .110), (0, .25, 1), r=.010, col=H, setting=G2, glow=.35)
    c = A(o.hd(0, .050, -.120)); ring = lambda p, q, r, z, col, n=48, **k: p.tube([(c[0] + np.cos(x) * q, c[1] + np.sin(x) * q, c[2] + z, r) for x in np.linspace(0, 2 * np.pi, 41)], 6, n, up=(0, 0, 1), col=col, kind="metal", **k)
    # a hollow sun: hammered annulus, long and short flames, twelve hour marks
    P = []; I = []; m = 60
    for z, nn in ((.0022, 1), (-.0022, -1)):
        for q in (.108, .140): P += [(c[0] + np.cos(t) * q, c[1] + np.sin(t) * q, c[2] + z) for t in np.linspace(0, 2 * np.pi, m + 1)]
    for s_ in range(2): b = s_ * 2 * (m + 1); I += [[b + i, b + i + 1, b + m + 1 + i] for i in range(m)] + [[b + i + 1, b + m + 2 + i, b + m + 1 + i] for i in range(m)]
    P = A(P); o.head.add(P, np.repeat([[0, 0, 1.], [0, 0, -1.]], 2 * (m + 1), 0), I, G, kind="metal", uv=P[:, :2], pat="hammer")
    ring(o.head, .108, .0036, 0, G2); ring(o.head, .140, .0042, 0, G)
    for i in range(24):
        x = i * np.pi / 12; d = A([np.cos(x), np.sin(x), 0]); s_ = A([-d[1], d[0], 0]); l = (.072, .030, .046, .030)[i % 4]; b = .008 if i % 4 == 0 else .0
        o.head.blade([tuple(c + d * .139) + (.0085, .0028), tuple(c + d * (.139 + l * .35) + s_ * b) + (.0068, .0026), tuple(c + d * (.139 + l * .7) - s_ * b) + (.0040, .002), tuple(c + d * (.139 + l)) + (.0006, .0006)], (0, 0, 1), n=9, col=G, col2="#b89858", kind="metal")
    for i in range(12): x = i * np.pi / 6 + np.pi / 12; q = c + A([np.cos(x), np.sin(x), 0]) * .124; o.head.stud(q + [0, 0, .003], (0, 0, 1), .0042, col=G2)
    for sg in (1, -1): o.head.tube([tuple(o.Hm.at(180 + sg * 40, .58, .020)[0][0]) + (.004,), tuple(c + [sg * .106, -.02, 0]) + (.003,)], 5, 5, col=G2, kind="metal")
    o.shirt(R, kind="cloth"); o.sleeves(R, kind="cloth", puff=.010, fold=.005, v1=1.7)
    o.breast(G, G2, ridge=0, high=.86, low=.14, pat="none", back=False, bulge=.010, off=.012); o.back(G, G2, "lames", off=.011, pat="hammer")
    sun = (0, .60)
    for i in range(20):                                                       # rays: wavering ones and straight ones, following the ribs
        t = np.radians(i * 18 + 9); l = .62 if i % 2 else 1.; f = lambda k, w=0.: (np.sin(t) * (13 + 40 * l * k) + np.cos(t) * w * 5, sun[1] + np.cos(t) * (.075 + .20 * l * k) - np.sin(t) * w * .03); pts = [f(k, (np.sin(k * 9) if i % 2 == 0 else 0)) for k in np.linspace(0, 1, 6)]; pts = [p for p in pts if .20 < p[1] < .86 and abs(p[0]) < 66]
        if len(pts) > 2: o.chest.line(o.T, pts, off=.0245, r=.0042 if i % 2 == 0 else .0028, r1=.0008, col="#b89858", kind="metal", n=16)
    o.chest.gem_on(o.T, 0, sun[1], off=.022, r=.044, h=.013, col=G, setting=G2, glow=0., sides=24); q, n = o.T.at(0, sun[1], .036); o.chest.gem(q[0], n[0], r=.017, h=.004, col=H, setting=G2, glow=.55, sides=16)
    o.collar(G, h=.080, gap=26, lean=.45, tc=G2, kind="metal", pat="hammer", back=.45)
    o.coat(R, col2="#2a100e", gp=3.2, length=.90, a0=26, flare=.18, folds=13, amp=.042, seed=33, tc=G, tw=.012, kind="cloth", lining="#8a6a3a", hem=lambda a: .92 + .08 * point(a, 170, 100)); S = o.c.skirt(top=.18, length=.44, flare=.10, off=.030)
    for i in range(9): a = -64 + 16 * i; l = 1. - .055 * abs(i - 4); o.chest.wrap(S, 0, lambda x, a=a, l=l: l * (.93 + .07 * point(x, a, 7)), a - 7, a + 7, off=.002 + .003 * (i % 2), nu=5, nv=6, col=R if i % 2 else "#4a1815", tc=G, tw=.005, kind="leather", edges="bs", back=True, bone=o.SK); o.chest.studs(S, [(a, v * l) for v in (.18, .40, .62)], off=.010, r=.0058, col=G, bone=o.SK)
    o.belt(D, v=.20, w=.040, buckle=None, off=.034, tc=G); o.chest.gem_on(o.T, 0, .20, off=.040, r=.021, h=.009, col=G, setting=G2, glow=0., sides=16)
    D2 = o.spaulder(G, G2, r=.078, lames=3, pat="none")
    with both(o.chest, SH):
        for i in range(9): t = -96 + 24 * i; o.chest.line(D2, [(t, .22), (t + 4, .5), (t, .90)], off=.0025, r=.0032, r1=.0010, col="#b89858", kind="metal", n=8, bone=SH)
        q, n = D2.at(0, .02, 0); o.chest.gem(q[0], n[0], r=.016, h=.007, col="#b89858", setting=G2, glow=0., sides=16, bone=SH)
    o.gloves("#4a2a1e", cuff=G, tc=G2, v0=1.34, plates=G, pat="hammer", point_=.1); o.elbow(G, G2); o.trousers("#33201b", kind="cloth"); o.cuisse(G, G2, pat="none"); o.knee(G, G2, r=.056); o.boots("#33201b", top=1.10, tc=G2, plate=G, ptc=G2, sole="#1c1310", pat="hammer")


def pilgrim(o):
    """Three greys of travel-worn wool, the hem dark with road; a frame on the back hung with every wish anyone tied to it, and a bell."""
    G1, G2, G3, I, Rr = "#75706a", "#5a5652", "#46433f", "#a39a88", "#8a7650"
    o.wear(1., 1.)
    o.hood(G1, open_=56, peak=.030, off=.014, low=-.4); o.head.wrap(o.Hm, .70, .77, off=.030, nu=32, nv=2, col="#5d5244", kind="cloth")
    # the veil: a square of worn linen, pleated at the sides, one closed eye drawn on it in ash
    side = lambda a, v: np.maximum(ss(30, 44, np.abs(a)) * ss(.72, .5, v), ss(.22, -.1, v)); veil = lambda a, v: .026 + .012 * ss(.5, -.3, v) + .0055 * np.cos(np.radians(a) * 26) * side(a, v)
    o.head.wrap(o.Hm, lambda a: .74 + 0 * a, lambda a: -.44 + .16 * np.abs(a) / 62 + .02 * np.sin(np.asarray(a) * .4), -62, 62, off=veil, nu=72, nv=12, col=I, col2="#6d655a", kind="cloth", back=True, sway=lambda u, t: .16 * t ** 2)
    stitch = lambda pts, r: o.head.line(o.Hm, pts, off=lambda a, v: veil(a, v) + .0012, r=r, r1=r * .5, col="#3a3430", kind="cloth", flat=.4)
    stitch([(-26, .47), (-14, .425), (0, .41), (14, .425), (26, .47)], .0042); [stitch([(a, .425 + .0016 * abs(a) - .006), (a * 1.18, .36 + .0022 * abs(a))], .0026) for a in (-20, -10, 0, 10, 20)]
    o.shirt(G3, kind="cloth"); o.sleeves(G2, puff=.012, cuff=.020, v1=1.72, fold=.006, kind="cloth")
    # a mantle cut from a blanket: two lengths crossed over the breast, darned
    for sg, off, c in ((-1, .0100, G2), (1, .0145, G1)): o.chest.panel(o.T, [(sg * -44, .16, 1), (sg * -26, .46), (sg * 4, .76), (sg * 20, .95, 1), (sg * 56, .92), (sg * 78, .68), (sg * 82, .44), (sg * 72, .15, 1)], off=off, lift=lambda a, v, sg=sg: .0030 * np.sin((np.asarray(a) * sg * .045 + v * 5.2) * 2 * np.pi * .8), col=c, kind="cloth", bulge=.002)
    o.chest.wrap(o.T, .15, .94, 72, 288, off=lambda a, v: .010 + .0035 * np.sin(np.radians(a) * 3 + v * 22), nu=40, nv=18, col=G1, kind="cloth", edges=""); o.patch(o.chest, o.T, 40, .42, 12, .07, G3, tilt=.1, off=.022, thread="#a39a88")
    o.chest.wrap(o.c.collar(low=.87, h=.075, lean=.40, r0=.088, rz=.084), -.6, 1.0, off=lambda a, v: .012 + .007 * np.sin(np.radians(a) * 3 + v * 8), nu=32, nv=8, col=G1, kind="cloth", back=True, bone={"chest": 1.})
    rag = lambda a: .93 + .035 * np.sin(np.radians(a) * 7 + 1) + .025 * np.sin(np.radians(a) * 19)
    o.coat(G3, length=.88, a0=10, flare=.13, split=False, folds=15, amp=.042, seed=51, nu=50, kind="cloth", hem=rag); o.coat(G2, length=.66, a0=22, flare=.13, off=.022, folds=12, amp=.036, seed=52, split=False, kind="cloth", hem=lambda a: rag(a * 1.3 + 40)); S = o.coat(G1, length=.40, a0=38, flare=.10, off=.034, folds=10, amp=.026, seed=53, split=False, kind="cloth", hem=lambda a: rag(a + 90))
    o.patch(o.chest, S, 70, .60, 9, .20, "#5d5244", off=.006, bone=o.SK)
    o.rope(o.chest, o.T, [(a, .19 + .01 * np.sin(a * .05)) for a in range(-180, 181, 24)], col=Rr, r=.0080, off=.040); o.rope(o.chest, o.T, [(a, .155 + .012 * np.sin(a * .04 + 2)) for a in range(-180, 181, 24)], col=Rr, r=.0070, off=.042)
    q = o.hung(-24, .16, .056)
    for k, l in enumerate((.26, .20)): o.chest.tube([tuple(q + [.012 * k, 0, 0]) + (.0060,), tuple(q + [.012 * k + .006, -l * .5, .006]) + (.0058,), tuple(q + [.014 * k, -l * .9, 0]) + (.0060,), tuple(q + [.014 * k, -l * .93, 0]) + (.0105,), tuple(q + [.014 * k, -l, 0]) + (.0085,)], 7, 16, col=Rr, kind="cloth", bone=o.SK, sway=.12)
    # the pack frame: two poles, rungs, a rolled mat, and the wishes: folded tags on threads, all sizes
    b0 = o.T.at(180, .60, .050)[0][0]; Pp = lambda x, y, z=0.: b0 + A([x, y, -z]); kw = dict(col="#5b4630", col2="#7c6446", kind="bone", bone="chest")
    for sg in (1, -1): o.chest.tube([tuple(Pp(sg * .095, -.18, .0)) + (.0062,), tuple(Pp(sg * .092, .08, .010)) + (.0066,), tuple(Pp(sg * .075, .32, .040)) + (.0052,)], 7, 12, **kw)
    for y, z in ((-.13, .002), (.05, .010), (.22, .026), (.30, .037)): o.chest.tube([tuple(Pp(-.108, y, z)) + (.0045,), tuple(Pp(0, y + .004, z + .004)) + (.0050,), tuple(Pp(.108, y, z)) + (.0045,)], 6, 8, **kw)
    o.chest.tube([tuple(Pp(x, .115, .046)) + (r_,) for x, r_ in ((-.150, .004), (-.147, .026), (-.08, .031), (0, .0315), (.08, .031), (.147, .026), (.150, .004))], 12, 14, up=(0, 1, 0), col="#6a5f48", col2="#5c523e", kind="cloth", pat="quilt", bone="chest")
    for x in (-.075, .075): o.chest.tube([tuple(Pp(x, .115 + np.sin(t) * .033, .046 + np.cos(t) * .033)) + (.0028,) for t in np.linspace(0, 6.283, 15)], 5, 16, up=(1, 0, 0), col="#3f3226", kind="leather", bone="chest")
    r = np.random.default_rng(3); cols = ("#a89c80", "#9a8e76", "#b0a488", "#7a3a30", "#54647a", "#8a7a58")
    for i in range(44):
        y, z = ((.30, .042), (.22, .031), (.05, .018), (-.13, .010))[i % 4]; x = -.100 + .200 * ((i // 4 + r.random() * .7) / 11.); l = .025 + .045 * r.random(); h = .020 + .020 * r.random(); w = .0055 + .0045 * r.random(); p0 = Pp(x, y - .004, z + .004 + .010 * r.random()); c = cols[r.integers(6)] if r.random() > .55 else cols[r.integers(3)]
        o.chest.tube([tuple(p0) + (.0008,), tuple(p0 - [0, l, 0]) + (.0008,)], 3, 2, col="#6a5a42", kind="cloth", bone="chest"); o.chest.blade([tuple(p0 - [0, l - .002, 0]) + (w, .0008), tuple(p0 - [r.normal() * .003, l + h * .5, -.002]) + (w, .0009), tuple(p0 - [0, l + h, 0]) + (w * .95, .0007)], (r.normal() * .5, 0, -1), n=3, col=c, kind="cloth", bone="chest", sway=np.tile(np.linspace(.02, .06, 3), 8))
    c = Pp(0, .275, .050); o.chest.tube([tuple(c + [0, y, 0]) + (w,) for y, w in ((.0, .003), (-.004, .010), (-.020, .015), (-.034, .021), (-.037, .021), (-.034, .012))], 12, 12, up=(0, 0, 1), col="#8a6c3c", kind="metal", bone="chest"); o.chest.stud(c - [0, .040, 0], (0, -1, 0), .005, col="#5a4630", bone="chest")
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 40, .92, 1), (sg * 50, .92, 1), (sg * 60, .55), (sg * 76, .30, 1), (sg * 68, .28, 1), (sg * 51, .54)], off=.0205, col="#4a3a2a", kind="leather", res=.014)
    o.hands.glove(.0026, col="#7d756a", kind="cloth"); o.bracer("#8f8778", "#756e62", "wound", v0=1.26, v1=1.92); o.trousers(G3, loose=.008, kind="cloth")
    with both(o.feet):
        for i in range(8): o.feet.wrap(o.G, lambda a, i=i: 1.14 + .10 * i + .03 * np.sin(np.radians(a) + i * 2), lambda a, i=i: 1.27 + .10 * i + .03 * np.sin(np.radians(a) + i * 2), off=.006 + .0018 * (i % 2), nu=16, nv=2, col="#847b6c" if i % 2 else "#6f685c", kind="cloth")
        for v in (.30, .48, .66): o.feet.wrap(o.F, v, v + .07, -110, 110, off=.0095 if o.girl else .0075, nu=10, nv=2, col="#4a3322", kind="leather", bone="ankle_*")
    o.boots("#70685c", top=1.80, dip=0, sole="#33261c", kind="cloth", flare=0.)


def crowfoot(o):
    """Corpse-finders: a long bone beak under a wide brim, a ragged mantle of real feathers, and a crow that has decided the shoulder is its own."""
    K, L, Bn, F, F2, Lt = "#201f22", "#2c2726", "#a89c80", "#131216", "#383d4a", "#4a3526"
    o.wear(.95, .9)
    o.hood(K, open_=52, peak=.02, off=.012, kind="leather"); o.mask([(0, .74, 1), (30, .74), (54, .62, 1), (50, .34), (30, .06), (0, -.06, 1)], L, tc="#5c5242", tm=0, kind="leather", ridge=.010, off=.010, tw=.003)
    o.head.blade([o.hd(0, .004, .085) + (.034, .036), o.hd(0, .002, .125) + (.025, .030), o.hd(0, -.018, .185) + (.014, .018), o.hd(0, -.060, .235) + (.0015, .002)], (0, 1, .1), n=14, col=Bn, col2="#5c5242", kind="bone")
    for z, w in ((.104, .033), (.140, .024)): o.head.tube([o.hd(np.sin(t) * w, .002 - (z - .1) * .15 + np.cos(t) * w * 1.08, z) + (.0022,) for t in np.linspace(0, 6.283, 17)], 5, 20, up=(0, 0, 1), col=Lt, kind="leather")
    with both(o.head): q, n = o.Hm.at(24, .56, .020); o.head.gem(q[0], n[0], r=.018, col="#5d6e62", setting="#6a5836", glow=.05, sides=12, h=.006); o.head.tube([tuple(q[0] + n[0] * .004 + A([np.cos(t) * .0185, np.sin(t) * .0185, -np.cos(t) * .008])) + (.0026,) for t in np.linspace(0, 6.283, 15)], 5, 18, up=tuple(n[0]), col="#6a5836", kind="metal")
    D = o.c.cap(o.hd(0, .062, -.010), (0, 1, .10), (0, 0, 1), (.094, .078, .105)); o.head.wrap(D, .03, 1., off=lambda a, v: .004 - .012 * np.exp(-((a) / 40) ** 2) * ss(.6, .1, v), nu=28, nv=8, col=L, kind="leather", edges=""); o.head.wrap(D, .84, .99, off=.007, nu=24, nv=2, col="#4d2622", kind="cloth")
    o.head.wrap(Surf(lambda a, v: np.stack([np.sin(a) * (.084 + .104 * v), o.H.head + .105 + .060 + .028 * v * np.cos(2 * a) * -1 - .010 * v + .010 * np.sin(3 * a + 1) * v, np.cos(a) * (.092 + .108 * v) - .012], 1), lambda a, v: np.stack([np.sin(a) * .1, 0 * a + o.H.head, np.cos(a) * .1], 1), .15, .1), 0, 1., off=0, nu=48, nv=5, col=L, kind="leather", edges="b", back=True)
    r = np.random.default_rng(13)
    for i in range(4): o.head.blade([o.hd(.084, .070, -.02) + (.004, .002), o.hd(.115 + .006 * i, .095 + .012 * i, -.075 - .018 * i) + (.013, .003), o.hd(.118 + .010 * i, .100 + .028 * i, -.165 - .015 * i) + (.001, .001)], (1, .2, 0), n=9, col=F, col2=F2, kind="hair", sway=np.tile(.12 * np.linspace(0, 1, 9) ** 2, 8))
    o.head.stud(o.hd(.092, .068, -.012), (1, 0, .2), .009, col=Bn, kind="bone")
    o.shirt(K, kind="cloth"); o.sleeves(K, kind="cloth", v1=1.9, fold=.0045, puff=.004)
    o.chest.wrap(o.T, .16, .94, off=.007, nu=34, nv=10, col=L, kind="leather", edges=""); o.chest.panel(o.T, [(-16, .92, 1), (20, .95, 1), (48, .88), (72, .64), (78, .42), (66, .17, 1), (-14, .15, 1), (-24, .45)], off=.011, col=K, tc="#5c5242", tw=.003, tm=0, kind="leather")
    for v in (.28, .41, .54, .67):                                           # knucklebone toggles on cord
        q, n = o.T.at(-20, v, .020); q, n = q[0], n[0]; o.chest.tube([tuple(q + [x, .002 * k, 0]) + (w,) for k, (x, w) in enumerate(((-.016, .0012), (-.014, .0055), (-.008, .0034), (0, .0030), (.008, .0034), (.014, .0055), (.016, .0012)))], 7, 12, up=tuple(n), col=Bn, kind="bone"); o.chest.line(o.T, [(-6, v), (-21, v)], off=.0165, r=.0016, col=Lt, kind="leather")
    o.coat(K, length=.96, a0=16, flare=.17, folds=11, amp=.040, seed=61, nu=54, kind="leather", lining="#33221e", vent=.08, hem=lambda a: .84 + .07 * np.sin(np.radians(a) * 5 + .5) + .05 * np.abs(np.sin(np.radians(a) * 14)) + .03 * np.sin(np.radians(a) * 37))
    o.belt(Lt, v=.20, w=.030, buckle="#7c6a4a", off=.022); o.belt(Lt, v=.135, w=.020, tilt=.05, buckle=None, off=.022); o.pouch(58, .12, Lt, Bn); q = o.hung(-52, .13, .058); o.lantern(q - [0, .055, 0], r=.015, h=.040, frame="#3a3632", light="#c8904a", glow=.35)
    for a, l in ((28, .10), (34, .13), (22, .08)): q = o.hung(a, .17, .044); o.chest.tube([tuple(q) + (.0009,), tuple(q - [0, l, 0]) + (.0009,)], 3, 2, col=Lt, kind="leather", bone=o.SK); o.chest.tube([tuple(q - [0, l + y, 0]) + (w,) for y, w in ((0, .002), (.006, .0065), (.014, .0060), (.020, .0042), (.026, .0035), (.028, .001))], 7, 9, up=(0, 0, 1), col=Bn, kind="bone", bone=o.SK)
    # the mantle: feathers of every length, laid by hand and never evened up
    C = o.c.cape(top=.945, length=.56, width=.185, flare=.07, depth=.100, trail=.06, folds=0, amp=0)
    for k, v in enumerate((.62, .46, .31, .17, .03)):
        for i in range(17):
            a = -84 + 168 * (i + .5 * (k % 2)) / 16.5 + r.normal() * 2.5; l = (.150 + .020 * k) * (.72 + .5 * r.random()); vv = v + r.normal() * .018; t = np.array([0, .35, .75, 1.]); P, N = C.at(np.full(4, a) + r.normal() * 5 * t, np.maximum(vv, 0) + l * t / C.mv, lambda aa, u: .004 + .003 * k + (.010 + .016 * r.random()) * t); w = .015 + .008 * r.random()
            o.chest.blade([tuple(q) + (w * f, .0022) for q, f in zip(P, (.35, .9, 1., .10))], N[1], n=6, col=F if r.random() > .16 else "#2a2422", col2=F2 if r.random() > .4 else "#262830", kind="hair", bone={"chest": 1.}, sway=np.tile(.10 * np.linspace(0, 1, 6), 8))
    with both(o.chest, SH):
        for k in range(5):
            for i in range(8): a = -104 + 208 * (i + .5 * (k % 2)) / 7.5 + r.normal() * 4; v = -.10 + .115 * k + r.normal() * .012; l = .085 + .060 * r.random(); t = np.array([0, .35, .75, 1.]); P, N = o.A.at(np.full(4, a), v + l * t / o.A.mv, lambda aa, u: .011 + (.012 + .024 * r.random()) * t); o.chest.blade([tuple(q) + (.0165 * f, .0024) for q, f in zip(P, (.4, .95, 1., .08))], N[1], n=6, col=F, col2=F2 if r.random() > .4 else "#262830", kind="hair", bone=SH)
    o.shingle(o.chest, o.c.collar(low=.90, h=.07, lean=.9, back=.6), [0., -.001], 15, 30, 330, -.10, .017, F, F2, off=.002, flare=.012, kind="hair", bone={"chest": .8, "neck": .2})
    # the crow
    c = o.H.sh * A([-1, 1, 1]) + A([-.012, .118, -.006]); d = A([-.35, 0, .94]); u = np.cross([0, 1, 0], d); b = {"shoulder_l": .35, "chest": .65}; at = lambda f, y, s_=0.: tuple(c + d * f + u * s_ + [0, y, 0]); k = dict(kind="hair", bone=b)
    o.chest.tube([at(-.060, -.010) + (.004,), at(-.045, .000) + (.017,), at(-.015, .012) + (.0255,), at(.018, .026) + (.0265,), at(.036, .046) + (.0195,), at(.048, .064) + (.0165,), at(.060, .068) + (.0130,), at(.068, .066) + (.004,)], 10, 22, up=(0, 1, 0), col="#17161a", col2="#24262e", **k)
    o.chest.blade([at(.064, .067) + (.0060, .0070), at(.082, .064) + (.0044, .0056), at(.100, .056) + (.0008, .0010)], (0, 1, 0), n=7, col="#23211f", col2="#3c3833", kind="bone", bone=b)
    for sg in (1, -1):
        o.chest.stud(at(.060, .072, sg * .0128), u * sg, .0030, col="#c8c0a8", kind="gem", bone=b)
        for j in range(4): o.chest.blade([at(.022 - .008 * j, .030 - .004 * j, sg * .024) + (.012, .003), at(-.030 - .006 * j, .010 - .004 * j, sg * .024) + (.0125, .003), at(-.080 - .014 * j, -.018 - .003 * j, sg * (.010 - .002 * j)) + (.001, .001)], u * sg + A([0, .3, 0]), n=7, col="#17161a", col2="#2b3040", **k)
        o.chest.tube([at(.002, -.008, sg * .010) + (.0045,), at(.004, -.034, sg * .011) + (.0024,), at(.006, -.050, sg * .012) + (.0026,)], 5, 6, col="#2b2826", kind="bone", bone=b)
        for j in (-1, 0, 1): o.chest.tube([at(.006, -.050, sg * .012) + (.0024,), at(.024, -.053, sg * .012 + j * .009) + (.0020,), at(.032, -.058, sg * .012 + j * .012) + (.0006,)], 4, 5, col="#2b2826", kind="bone", bone=b)
    for j in (-1, 0, 1): o.chest.blade([at(-.050, -.006, j * .004) + (.007, .002), at(-.090, -.026, j * .010) + (.010, .002), at(-.118, -.036, j * .013) + (.006, .001)], (0, 1, .1), n=5, col="#17161a", col2="#24262e", **k)
    o.gloves("#2a2422", v0=1.6); o.bracer(Lt, "#5c5242", "laced", v0=1.34); o.trousers("#262326", kind="cloth"); o.boots(K, top=1.06, strap=Lt, sole="#100f10")
    with both(o.feet, "ankle_*"):
        for x in (-.018, .004, .026): b_ = A([o.H.hipj[0] + x, .030, .120]); o.feet.blade([tuple(b_) + (.007, .007), tuple(b_ + [x * .3, .006, .042]) + (.006, .007), tuple(b_ + [x * .5, -.024, .076]) + (.001, .001)], (0, 1, 0), n=7, col=Bn, col2="#5c5242", kind="bone")


def gravewatch(o):
    """The night shift: a mourning coat with a short cape, tarnished buttons, the same cast death-mask for everybody, and a chain of small lanterns, one for each row of graves."""
    N, M, Ma, Ta, D = "#23262f", "#52565e", "#a79c88", "#4f5f54", "#1a1c22"
    o.wear(.9, .7)
    o.hood(N, open_=50, peak=.060, tc="#3a3e48", tm=0, off=.018)
    # somebody's own face, cast in plaster long ago: brow, nose, lips, shut eyes, a crack that has been mended with wire
    o.mask([(0, .86, 1), (28, .80), (50, .60), (46, .34), (30, .06), (0, -.05, 1)], Ma, tc="#6d6454", tm=0, kind="bone", ridge=.004, off=.008, rw=44, tw=.002); ln = lambda pts, r_, off=.0135, col="#8f8471", **k: o.head.line(o.Hm, pts, off=off, r=r_, col=col, kind="bone", **k)
    o.head.blade([tuple(o.Hm.at(0, .60, .011)[0][0]) + (.006, .004), tuple(o.Hm.at(0, .44, .018)[0][0]) + (.0085, .009), tuple(o.Hm.at(0, .33, .023)[0][0]) + (.0125, .012), tuple(o.Hm.at(0, .29, .013)[0][0]) + (.009, .004)], (0, 0, 1), soft=.5, n=12, col=Ma, kind="bone")
    with both(o.head):
        ln([(5, .600), (16, .645), (30, .632), (40, .585)], .0048, .0115, Ma, r1=.0020); o.head.gem(o.Hm.at(21, .515, .004)[0][0], o.Hm.at(21, .515, 0)[1][0], r=.0165, h=.0095, col=Ma, setting=None, glow=0., sides=12)
        ln([(8, .505), (14, .478), (22, .470), (30, .480), (36, .508)], .0019, .0155, "#4a4238"); [ln([(a, .474), (a * 1.05, .448)], .0010, .0150, "#4a4238") for a in (13, 18, 23, 28)]
    ln([(-13, .172), (-6, .186), (0, .178), (6, .186), (13, .172)], .0038, .0150, "#94836f"); ln([(-10, .160), (0, .140), (10, .160)], .0042, .0145, "#94836f"); ln([(-14, .170), (0, .165), (14, .170)], .0013, .0185, "#4a4238")
    ln([(30, .80), (22, .70), (27, .60), (19, .44), (24, .34), (17, .22)], .0014, .0158, "#3a332b"); [ln([(a - 4, v + .008), (a + 4, v - .008)], .0013, .0175, Ta, r1=.0013) for a, v in ((24, .72), (22, .52), (21, .32))]
    o.shirt(M, kind="metal", pat="mail"); o.sleeves(N, kind="cloth", v1=1.9, puff=.005, fold=.0045)
    # double-breasted, buttoned to the throat
    o.chest.panel(o.T, [(-28, .90, 1), (18, .95, 1), (48, .90), (74, .66), (80, .44), (68, .16, 1), (-22, .14, 1), (-34, .50)], off=.0105, col=N, tc="#3a3e48", tw=.003, tm=0, kind="cloth"); o.chest.wrap(o.T, .14, .94, 70, 304, off=.0085, nu=28, nv=9, col=N, kind="cloth", edges="")
    for sg in (1, -1):
        for i in range(6): v = .24 + .105 * i; q, n = o.T.at(-4 + sg * (13 + 5 * i / 5), v, .015); o.chest.gem(q[0], n[0], r=.0075, h=.0035, col=Ta, setting="#38443c", glow=0., sides=10)
    o.coat(N, length=.94, a0=18, flare=.15, folds=11, amp=.040, seed=71, tc="#3a3e48", tw=.004, tm=0, kind="cloth", lining="#3a2a2c", hem=lambda a: 1 + 0 * a, vent=.09)
    o.chest.wrap(o.T, .175, .225, 120, 240, off=.026, nu=16, nv=2, col=N, tc="#3a3e48", tw=.003, tm=0, kind="cloth"); [o.chest.gem(o.T.at(a, .20, .030)[0][0], o.T.at(a, .20, 0)[1][0], r=.0080, h=.0035, col=Ta, setting="#38443c", glow=0., sides=10) for a in (132, 228)]
    # the short cape, in folds, with the chain of lanterns across it from shoulder to shoulder
    C = o.cape(N, length=.36, width=.215, flare=.045, depth=.112, top=.965, trail=.03, folds=11, amp=.018, seed=7, tc="#3a3e48", tm=0, kind="cloth", hem=lambda a: 1 + 0 * a, sway=.15, nv=9, a0=-90, a1=90)
    for a0, a1, off in ((-90, 90, 0),): pass
    P = [C.at(a, .34 + .26 * (1 - (a / 74.) ** 2), .012)[0][0] for a in np.linspace(-74, 74, 13)]; o.chain(o.chest, P, r=.0026, col="#55584f", every=.0115, bone={"chest": 1.})
    for a, g in ((-56, .30), (-28, .0), (0, .55), (28, .42), (56, .0)): q = C.at(a, .34 + .26 * (1 - (a / 74.) ** 2), .022)[0][0]; o.lantern(q - [0, .034, 0], r=.0125, h=.032, frame=Ta, light="#d8a050" if g else "#3a3834", glow=g, bone={"chest": 1.})      # two of them have gone out
    o.collar(N, h=.085, gap=28, lean=.35, tc="#3a3e48", tm=0, kind="cloth")
    with both(o.chest): o.chest.wrap(o.A, -.10, lambda a: .36 + .06 * np.cos(np.radians(a)), -140, 140, off=lambda a, v: .014 + .020 * ss(-.1, .4, v) + .004 * np.sin(np.radians(a) * 6) * ss(0, .3, v), nu=34, nv=7, col=N, tc="#3a3e48", tw=.004, tm=0, kind="cloth", edges="b", back=True, bone=SH)
    o.belt("#2e2420", v=.20, w=.030, buckle=Ta, off=.022); q = o.hung(-66, .13, .058)
    for k in range(5): o.chest.tube([tuple(q + [.004 * (k - 2), 0, 0]) + (.0016,), tuple(q + [.010 * (k - 2), -.055 - .006 * (k % 2), .003 * k]) + (.0019,)], 5, 3, col=Ta, kind="metal", bone={"hips": 1.}); e = q + A([.010 * (k - 2), -.058 - .006 * (k % 2), .003 * k]); o.chest.blade([tuple(e) + (.0050, .0014), tuple(e - [0, .010, 0]) + (.0050, .0014)], (0, 0, 1), n=3, col=Ta, kind="metal", bone={"hips": 1.})
    o.gloves("#24221f", v0=1.6); o.bracer(N, "#3a3e48", "laced", v0=1.50, kind="cloth", cord=Ta); o.trousers("#22242b", kind="cloth"); o.boots("#241f1d", top=1.14, strap="#33271f", sole="#121012", cuff="#2e2420")


def bogiron(o):
    """Dug out of the fen with the last owner still arguing: riveted black iron gone green in the seams, peat wool, waterweed, somebody's arrow, somebody else's sword."""
    R, D, Pa, W, Rv = "#433b36", "#322d2a", "#4f6656", "#3f3222", "#6a5a44"
    o.wear(1., 1.)
    r = np.random.default_rng(17)
    dent = lambda a, v: .004 * np.sin(np.radians(a) * 3 + 2 * v) - .010 * np.exp(-((a + 50) / 22) ** 2 - ((v - .66) / .12) ** 2)
    o.head.wrap(o.Hm, lambda a: -.10 + .05 * np.sin(np.radians(a) * 2 + 1), .88, off=lambda a, v: .020 + .008 * (1 - v) + dent(a, v), nu=44, nv=13, col=R, col2=D, kind="metal", pat="hammer", back=True); o.head.wrap(o.Hm, .86, .985, off=lambda a, v: .020 + .006 * ss(.98, .86, v), nu=28, nv=4, col=D, kind="metal", pat="hammer", edges=""); o.close(o.Hm, .985, .020, col=D, kind="metal", pat="hammer")
    o.m = (.027, .0, 30); o.slit([(-40, .55, 1), (40, .59, 1), (40, .52, 1), (-40, .48, 1)], sym=False, up=.002); o.head.panel(o.Hm, [(-5, .84, 1), (5, .84, 1), (6, .62, 1), (-6, .62, 1)], off=.030, col=D, kind="metal", pat="hammer", res=.02); o.head.panel(o.Hm, [(-5, .46, 1), (5, .46, 1), (7, -.06, 1), (-6, -.05, 1)], off=.032, col=D, kind="metal", pat="hammer", res=.02)
    o.head.wrap(o.Hm, .83, .875, off=.030, nu=40, nv=2, col=D, kind="metal", pat="hammer"); o.head.studs(o.Hm, [(a, .852) for a in range(0, 360, 24)] + [(0, .72), (0, .38), (0, .12)], off=.036, r=.0052, col=Rv)
    for a in (14, 21, 28, 35): o.slit([(a, .34 - .02 * (a % 3), 1), (a + 3, .34 - .02 * (a % 3), 1), (a + 3, .12, 1), (a, .12, 1)], sym=False, up=.002)
    # the arrow: in at the left of the crown, out behind, fletching still on it
    a_, b_ = A(o.hd(-.215, .185, .085)), A(o.hd(.150, .035, -.080)); d = (b_ - a_) / np.linalg.norm(b_ - a_)
    o.head.tube([tuple(a_) + (.0034,), tuple(b_) + (.0034,)], 6, 4, col="#6d563a", kind="bone"); o.head.blade([tuple(b_ - d * .004) + (.004, .003), tuple(b_ + d * .006) + (.0105, .003), tuple(b_ + d * .038) + (.0006, .0006)], (0, 0, 1), n=6, col="#5c5650", kind="metal")
    for t in (0, 2.09, 4.19): u = np.cross(d, [0, 1, 0]); u /= np.linalg.norm(u); w = np.cross(d, u); e = u * np.cos(t) + w * np.sin(t); o.head.blade([tuple(a_ + d * .006 + e * .006) + (.007, .0008), tuple(a_ + d * .030 + e * .008) + (.0085, .0008), tuple(a_ + d * .058 + e * .003) + (.001, .0006)], np.cross(d, e), n=5, col="#8a7c62", col2="#5c4f3a", kind="hair")
    for a, v in ((-75, .80), (-60, .84), (100, .78), (170, .82), (-130, .80)):                         # weed that dried where it hung
        q = o.Hm.at(a, v, .034)[0][0]; l = .07 + .09 * r.random(); n = o.Hm.at(a, v, 0)[1][0]; o.head.blade([tuple(q) + (.004, .002), tuple(q + n * .012 - [0, l * .4, 0]) + (.0055, .0014), tuple(q + n * .010 - [r.normal() * .01, l, 0]) + (.002, .001)], n, n=8, col="#38442a", col2="#5a6238", kind="satin", sway=np.tile(.05 * np.linspace(0, 1, 8), 8))
    o.shirt(W, kind="cloth", pat="quilt"); o.sleeves(W, kind="cloth", pat="quilt", puff=.010)
    # the breast was three pots and a plough
    plate = lambda pts, off, col, st: (o.chest.panel(o.T, pts, off=off, thick=.0045, bulge=.005, col=col, col2=Pa if st else None, gp=5., kind="metal", pat="hammer", res=.017), None)
    plate([(-78, .44, 1), (-74, .66), (-50, .88, 1), (-14, .80), (10, .76, 1), (14, .48, 1), (-30, .40)], .011, R, 1); plate([(4, .80, 1), (30, .84), (52, .88, 1), (76, .64), (80, .44, 1), (44, .42), (6, .47, 1)], .015, D, 1); plate([(-76, .47, 1), (-20, .52), (46, .50), (78, .47, 1), (72, .20, 1), (20, .15), (-40, .17), (-70, .21, 1)], .019, R, 1)
    o.chest.studs(o.T, [(a, .465 + .014 * np.sin(a * .1)) for a in range(-66, 70, 15)] + [(8, .54), (9, .63), (8, .72), (-46, .82), (46, .82), (66, .60), (-66, .60)], off=.029, r=.0056, col=Rv)
    for i, (v, h) in enumerate(((.88, .17), (.72, .19), (.54, .18), (.37, .20))): o.chest.wrap(o.T, lambda a, v=v, i=i: v + .012 * np.sin(np.radians(a) * 2 + i), lambda a, v=v, h=h, i=i: v - h + .014 * np.sin(np.radians(a) * 3 + 2 * i), 98, 262, off=lambda a, vv, i=i: .010 + .003 * (i % 2) + .003 * np.sin(np.radians(a) * 4 + i), nu=24, nv=4, col=R if i % 2 else D, col2=Pa, gp=4., kind="metal", pat="hammer"); o.chest.studs(o.T, [(a, v - h * .22) for a in (108, 132, 156, 180, 204, 228, 252)], off=.018, r=.0050, col=Rv)
    # the sword, broken off short, that nobody could pull back out
    q, n = o.T.at(152, .60, .012); q, n = q[0], n[0]; d = n * .55 + A([.35, .72, -.1]); d /= np.linalg.norm(d); f = np.cross(d, n); f /= np.linalg.norm(f)
    o.chest.blade([tuple(q - d * .01) + (.0145, .003), tuple(q + d * .10) + (.0150, .003), tuple(q + d * .135) + (.0150, .003)], np.cross(d, f), n=4, col="#5e5a56", col2="#6d5242", kind="metal", bone="chest"); o.chest.tube([tuple(q + d * .137 - f * .052) + (.0055,), tuple(q + d * .140) + (.0060,), tuple(q + d * .137 + f * .052) + (.0055,)], 6, 6, col="#4a3f36", kind="metal", bone="chest"); o.chest.tube([tuple(q + d * .14) + (.0066,), tuple(q + d * .215) + (.0060,)], 7, 5, col="#4a3626", kind="leather", bone="chest"); o.chest.stud(q + d * .222, d, .0125, col="#4a3f36", bone="chest")
    o.collar(D, h=.080, gap=16, lean=.3, kind="metal", pat="hammer", back=.2); mos = lambda a: .84 + .07 * np.sin(np.radians(a) * 5) + .06 * np.abs(np.sin(np.radians(a) * 12))
    o.coat(W, length=.58, a0=16, flare=.12, kind="cloth", folds=12, amp=.034, seed=81, nu=46, col2="#26241a", gp=2., hem=mos, split=False); S = o.c.skirt(top=.16, length=.30, flare=.07, off=.034)
    for i, (a, w, l) in enumerate(((20, 15, .88), (56, 19, 1.02), (98, 18, .80), (140, 19, .96), (184, 17, .84), (224, 19, 1.04), (264, 18, .78), (304, 17, .98), (338, 14, .82))): o.chest.panel(S, [(a - w, .0, 1), (a + w, .0, 1), (a + w * 1.05, l * .9), (a + w * .5, l, 1), (a - w * .6, l * .95, 1), (a - w * 1.05, l * .8)], off=.002 + .004 * (i % 2), thick=.004, bulge=.004, res=.024, col=[R, D, "#4a3a2e"][i % 3], col2=Pa, gp=3.5, kind="metal", pat="hammer", back=True, bone=o.SK); o.chest.studs(S, [(a - w * .6, .10), (a + w * .6, .10)], off=.014, r=.0048, col=Rv, bone=o.SK)
    o.belt("#33271c", v=.20, w=.044, buckle=Rv, off=.036)
    def cauldron():
        D_ = o.c.cap(o.H.sh + A([.008, -.002, 0]), (.50, .87, 0), (.87, -.50, 0), (.092, .088, .080)); o.chest.wrap(D_, .03, 1.04, off=lambda a, v: .003 * np.sin(np.radians(a) * 3 + v * 4), nu=30, nv=9, col=R, col2=Pa, gp=4., kind="metal", pat="hammer", bone=SH, back=True); o.chest.tube([tuple(D_.at(a, 1.04, .001)[0][0]) + (.0066,) for a in range(-180, 181, 15)], 6, 40, col=D, kind="metal", bone=SH)          # somebody's cooking pot
        for a in (-40, 40): q, n = D_.at(a, .74, .002); q, n = q[0], n[0]; o.chest.tube([tuple(q + n * (.018 * np.sin(t)) + o.H.down * (.014 * np.cos(t))) + (.0042,) for t in np.linspace(0, np.pi, 8)], 6, 10, up=(0, 0, 1), col=D, kind="metal", bone=SH)
        for i in range(9): a = -100 + 25 * i + r.normal() * 6; q, n = D_.at(a, .96, .004); q, n = q[0], n[0]; l = .05 + .09 * r.random(); o.chest.blade([tuple(q) + (.005, .0025), tuple(q + n * .012 - [0, l * .45, 0]) + (.0062, .0014), tuple(q + n * .006 - [r.normal() * .01, l, 0]) + (.0015, .001)], n, n=7, col="#38442a", col2="#5a6238", kind="satin", bone=SH)
    o.one_side(o.chest, cauldron, 1); o.spaulder(D, Rv, r=.068, side=-1, lames=2, pat="hammer", rim=.004)
    o.gloves("#33291f", cuff=R, v0=1.30, pat="hammer", plates=D, point_=.0, flare=.018); o.elbow(D, D, pat="hammer"); o.trousers("#33301f", kind="cloth", pat="quilt"); o.cuisse(R, D, pat="hammer"); o.knee(D, D, pat="hammer", r=.056); o.boots("#33291f", top=1.12, plate=R, ptc=D, pat="hammer")


def listener(o):
    """They write down what the Wall says. Undyed robes that have stood in ink to the knee, waves stitched up from the hem, one great shell held to the ear, closed books at the belt."""
    I, Ink, Bl, S, Pg = "#a59c8a", "#1d2838", "#2a3d5c", "#77786f", "#a89a78"
    o.wear(.75, .15)
    o.hood(I, open_=40, peak=.10, off=.016, kind="cloth", low=-.38); dv = -.17 if o.girl else -.10; o.mask([(a_, v_ + dv, c_) for a_, v_, c_ in ((0, .40, 1), (22, .41, 0), (46, .44, 1), (42, .16, 0), (24, -.04, 0), (0, -.12, 1))], Bl, tc=S, tm=0, kind="cloth", ridge=.004, off=.009, tw=.0025, pat="wave")
    # the shell: a whelk as big as a hand over the right ear, bound on with cord, its mouth to the world
    q, n = o.Hm.at(92, .46, .030); q, n = q[0], A([1, .05, .30]); n /= np.linalg.norm(n); u = A([0, 1, 0]); w = np.cross(u, n); P = []
    for i in range(44): t = i * .46; k = i / 43.; r_ = .062 * (1 - k) ** .85; P.append(tuple(q + (u * np.cos(t + 2.4) + w * np.sin(t + 2.4)) * r_ * .62 + n * (.006 + .062 * k ** .8) - u * .010) + (.0245 * (1 - k) ** .9 + .0012,))
    o.head.tube(P, 9, 96, up=tuple(n), col="#7a6a58", col2="#b5a78e", kind="bone"); m = q + (u * np.cos(2.0) + w * np.sin(2.0)) * .050 - u * .010; o.head.tube([tuple(m + n * .004) + (.026,), tuple(m - u * .030 + n * .012) + (.032,), tuple(m - u * .050 + n * .020) + (.030,), tuple(m - u * .044 + n * .018) + (.018,)], 11, 10, up=tuple(n), col="#7a6a58", col2="#c0a894", kind="bone")
    for v0, v1 in ((.70, .60), (.30, .22)): o.head.line(o.Hm, [(88, v0), (140, (v0 + v1) / 2 + .05), (190, v1 + .06), (250, v1 + .04), (310, v0)], off=.032, r=.0030, col="#54606a", kind="cloth", n=30)
    q2, n2 = o.Hm.at(-88, .50, .026); o.head.gem(q2[0], n2[0], r=.017, h=.008, col="#9a8e7a", glow=0., setting="#6a6254", sides=12)
    o.shirt(Bl, kind="cloth"); o.sleeves(Bl, v1=1.92, puff=.004, fold=.004, kind="cloth")
    # the outer robe: one lap across, shell clasps, wide sleeves turned back over the blue
    o.chest.panel(o.T, [(-26, .92, 1), (16, .95, 1), (52, .92), (76, .66), (82, .44), (68, .16, 1), (-34, .14, 1), (-38, .50)], off=.0110, col=I, tc=Ink, tw=.005, tm=0, kind="cloth"); o.chest.wrap(o.T, .14, .95, 70, 300, off=.0085, nu=28, nv=9, col=I, kind="cloth", edges="")
    for v in (.34, .56, .78): q3, n3 = o.T.at(-32 + 6 * (v > .7), v, .018); q3, n3 = q3[0], n3[0]; [o.chest.blade([tuple(q3 - [0, .009, 0]) + (.002, .002), tuple(q3 + [np.sin(t) * .008, .001, 0]) + (.0042, .003), tuple(q3 + [np.sin(t) * .014, .011 * np.cos(t), 0]) + (.0024, .0012)], n3, n=5, col="#8f8270", col2="#c0b49a", kind="bone") for t in np.linspace(-1.2, 1.2, 5)]
    with both(o.chest): o.chest.wrap(o.A, -.14, lambda a: 1.40 + .50 * point(a, 180, 120), off=lambda a, v: .010 + .062 * ss(.5, 1.7, v) * (1.15 - .85 * np.cos(np.radians(a))) + .006 * np.sin(np.radians(a) * 5 + 2 * v) * ss(.4, 1.4, v), nu=36, nv=16, col=I, col2=Ink, gp=5., kind="cloth", back=True, inside=Bl, edges="b", bone=lambda P: (lambda t: {"shoulder_*": 1 - t, "elbow_*": t})(ss(.55, 1.05, ((np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - o.H.sh) @ o.H.down) / o.H.d["upper"])))
    S1 = o.coat(I, col2=Ink, gp=1.7, length=1.0, a0=8, flare=.18, split=False, folds=17, amp=.040, seed=91, nu=54, kind="cloth", hem=lambda a: .97 + 0 * a)
    for k in range(6):                                                                       # waves sewn up from the hem, thinner as they climb
        v = .90 - .085 * k; o.chest.line(S1, [(a, v + (.020 - .001 * k) * np.sin(np.radians(a) * (9 + k) + k * 1.9) - .010 * np.abs(np.sin(np.radians(a) * (4.5 + k * .5)))) for a in range(12, 349, 6)], off=.003, r=.0021 - .0002 * k, col="#7f95a0" if k % 2 == 0 else "#a59c8a", kind="cloth", bone=o.SK, n=190, sides=3)
    o.coat(Bl, length=.40, a0=38, flare=.10, split=False, off=.026, folds=12, amp=.026, seed=92, kind="cloth", tc=S, tw=.004, tm=0, hem=lambda a: .82 + .18 * point(a, 180, 150))
    o.belt(Ink, v=.225, w=.070, buckle=None, off=.024, kind="cloth"); o.rope(o.chest, o.T, [(a, .225 + .012 * np.sin(a * .07)) for a in range(-180, 181, 18)], col="#7d705a", r=.0050, off=.032)
    for i, (a, c, l, y) in enumerate(((-78, "#4a2a22", .05, .3), (-52, "#2f3a32", .075, .1), (-30, "#51402a", .045, -.1), (62, "#332a3c", .06, -.2), (92, "#4a2a22", .085, .2))):
        q3 = o.hung(a, .20, .058); th = np.radians(a); o.chest.tube([tuple(q3) + (.0014,), tuple(q3 - [0, l, 0]) + (.0014,)], 4, 2, col="#7d705a", kind="cloth", bone={"hips": 1.}); o.book(q3 - [0, l + .032, 0], w=.022 + .004 * (i % 2), h=.032 + .004 * (i % 3), t=.014 + .004 * (i % 2), col=c, page=Pg, yaw=th)
    q3 = o.hung(34, .20, .050); o.chest.tube([tuple(q3) + (.0014,), tuple(q3 - [0, .030, 0]) + (.0014,)], 4, 2, col="#7d705a", kind="cloth", bone={"hips": 1.}); o.chest.tube([tuple(q3 - [0, .030 + y, 0]) + (w_,) for y, w_ in ((0, .0075), (.006, .0085), (.008, .013), (.022, .015), (.032, .014), (.033, .002))], 10, 10, up=(0, 0, 1), col="#1a2026", kind="gem", glow=0., bone={"hips": 1.}); o.chest.blade([tuple(q3 + [.014, -.040, .004]) + (.0014, .0014), tuple(q3 + [.017, .010, .006]) + (.006, .0014), tuple(q3 + [.024, .052, .004]) + (.001, .001)], (0, 0, 1), n=8, col="#6a6458", col2="#a59c8a", kind="hair", bone={"hips": 1.})
    o.chest.wrap(o.c.collar(low=.88, h=.07, lean=.6, r0=.082, rz=.078), -.35, 1.0, off=lambda a, v: .008 + .005 * np.sin(np.radians(a) * 3 + v * 7), nu=36, nv=8, col=Bl, kind="cloth", back=True, bone={"chest": .9, "neck": .1})
    o.gloves("#7f786a", v0=1.6, kind="cloth"); o.trousers("#262b38", kind="cloth"); o.boots("#6a6252", top=1.50, sole=Ink, kind="cloth", wedge=True)
    with both(o.hands): 
        for k in range(3): o.hands.line(o.A, [(-90 + 8 * k, 1.94), (-60, 1.99 + .02 * k), (0, 1.96)], off=.006, r=.0016, col=Ink, kind="cloth")


def tollkeeper(o):
    """The ferryman's coat: black-green and long, every fare ever paid sewn along the hem, and on the eyes of the mask the last two coins anybody carries."""
    K, Lt, Br, Go, Gr, Ln = "#1c2421", "#3a2c20", "#8a6636", "#a8854a", "#4f6a5a", "#3b2420"
    o.wear(.95, .55)
    o.hood(K, open_=54, peak=.035, off=.014, tc="#33403c", tm=0, kind="cloth")
    # the mask: a long solemn face in river bronze, green where the water sat, coins for eyes
    o.mask([(0, .88, 1), (30, .82), (54, .60), (50, .34), (30, .02), (0, -.14, 1)], "#5a4c33", tc="#3f3526", ridge=.005, off=.012, rw=40, tw=.003)
    o.head.blade([tuple(o.Hm.at(0, .74, .016)[0][0]) + (.005, .004), tuple(o.Hm.at(0, .52, .022)[0][0]) + (.0085, .010), tuple(o.Hm.at(0, .32, .029)[0][0]) + (.0125, .013), tuple(o.Hm.at(0, .27, .017)[0][0]) + (.009, .004)], (0, 0, 1), soft=.4, n=12, col="#5a4c33", col2="#6d5c3e", kind="metal")
    def coin(p, q, n, r=.0095, col=Go, bone=None, face=True, **k):
        """A worn coin lying flat on n: a rim and a slightly dished face."""
        n = A(n) / np.linalg.norm(n); q = A(q); u = np.cross(n, [.1, 1, .2]); u /= np.linalg.norm(u); w = np.cross(n, u); m = 11; e = [u * np.cos(t) + w * np.sin(t) for t in np.linspace(0, 2 * np.pi, m, endpoint=False)]; R = ((1., 0., .9), (1., .16, .4), (.80, .17, 0.), (.72, .09, -.15)); P = [q + d * r * x + n * r * y for x, y, _ in R for d in e] + [q + n * r * .11]; N = [(lambda v: v / np.linalg.norm(v))(n + d * z * 1.2) for x, y, z in R for d in e] + [n]
        I = [t for k_ in range(3) for i in range(m) for t in ([k_ * m + i, (k_ + 1) * m + i, k_ * m + (i + 1) % m], [k_ * m + (i + 1) % m, (k_ + 1) * m + i, (k_ + 1) * m + (i + 1) % m])] + [[3 * m + i, 4 * m, 3 * m + (i + 1) % m] for i in range(m)]
        p.add(P, N, I, col, kind="metal", **k, **({} if bone is None else {"bone": bone}))
        n = A(n) / np.linalg.norm(n); q = A(q); up = (0, 1, 0) if abs(n[1]) < .8 else (0, 0, 1); kw = dict(k, **({} if bone is None else {"bone": bone})); p.tube([tuple(q) + (r * .2,), tuple(q) + (r,), tuple(q + n * r * .16) + (r,), tuple(q + n * r * .17) + (r * .82,), tuple(q + n * r * .10) + (r * .78,), tuple(q + n * r * .10) + (r * .02,)], 12, 6, up=up, col=col, kind="metal", **kw)
    with both(o.head):
        q, n = o.Hm.at(21, .530, .0165); coin(o.head, q[0], n[0], .0200, col="#b08c4c"); o.head.line(o.Hm, [(4, .53), (11, .505), (20, .455), (30, .475), (37, .53)], off=.0140, r=.0026, col="#46392a", kind="metal")
        o.head.line(o.Hm, [(5, .625), (18, .675), (34, .650), (42, .600)], off=.0150, r=.0042, r1=.0018, col="#4e412c", kind="metal"); o.head.line(o.Hm, [(13, .30), (18, .18), (14, .04)], off=.0165, r=.0018, r1=.0008, col="#5c4426", kind="metal"); o.head.line(o.Hm, [(21, .455), (23, .34), (20, .20), (21, .04)], off=.0150, r=.0030, r1=.0014, col=Gr, kind="cloth")
    o.head.line(o.Hm, [(-15, .165), (-6, .172), (0, .168), (6, .172), (15, .165)], off=.0185, r=.0024, col="#3f2e1a", kind="metal")
    o.shirt(Ln, kind="cloth"); o.sleeves(K, v1=1.9, puff=.007, fold=.005, kind="cloth")
    for sg, off in ((-1, .0100), (1, .0125)): o.chest.panel(o.T, [(sg * -10, .14, 1), (sg * -9, .52), (sg * 10, .78), (sg * 28, .95, 1), (sg * 56, .91), (sg * 76, .66), (sg * 82, .44), (sg * 70, .15, 1)], off=off, col=K, tc="#33403c", tw=.004, tm=0, kind="cloth")
    o.chest.wrap(o.T, .14, .94, 72, 288, off=.0085, nu=26, nv=9, col=K, kind="cloth", edges="")
    with both(o.chest): o.chest.panel(o.T, [(13, .44, 1), (34, .80, 1), (52, .76, 1), (64, .88, 1), (40, .97, 1), (24, .93, 1), (9, .66)], off=.0175, col="#27322f", tc="#4a5a54", tw=.003, tm=0, kind="cloth")
    for i in range(4): v = .20 + .115 * i; q, n = o.T.at(7, v, .017); coin(o.chest, q[0], n[0], .0098, col=Br)
    # the coat, and its hem: a hundred and some coins, no two rows alike
    Hem = lambda a: .97 + 0 * a
    S = o.coat(K, length=.98, a0=14, flare=.17, folds=12, amp=.040, seed=101, nu=52, tc="#33403c", tw=.004, tm=0, kind="cloth", lining=Ln, vent=.08, hem=Hem); r = np.random.default_rng(23)
    with both(o.chest, o.SK):
        for k, v in enumerate((.945, .895, .835)):
            m = (19, 15, 9)[k]
            for i in range(m):
                a = 18 + (176 - 18) * (i + .5 * (k % 2) + (r.random() - .5) * .35) / m; vv = v + r.normal() * .005; q, n = S.at(min(a, 177), vv, .004); c = [Go, Br, "#8d8f88", Go, Gr, "#6d4a2c"][r.integers(6)]; coin(o.chest, q[0], n[0] + A([0, .10, 0]), .0085 + .0045 * r.random(), col=c, bone=o.SK)
    o.chest.panel(o.c.skirt(top=.16, length=.30, flare=.06, off=.026), [(38, .10, 1), (80, .10, 1), (80, .36, 1), (59, .44), (38, .36, 1)], off=.002, col="#27322f", tc="#4a5a54", tw=.004, tm=0, kind="cloth", bone=o.SK, res=.022)
    # a boatman's belt: an ell of rope, the toll box, the pole hook on the back
    o.belt(Lt, v=.20, w=.042, buckle=Br, off=.022); q = o.hung(-46, .11, .066); yaw = np.radians(-46); X = A([np.cos(yaw), 0, -np.sin(yaw)]); Z = A([np.sin(yaw), 0, np.cos(yaw)])
    o.chest.blade([tuple(q - [0, .034, 0]) + (.036, .020), tuple(q + [0, .030, 0]) + (.036, .020)], Z, n=3, col=Lt, kind="leather", bone={"hips": 1.}); o.chest.blade([tuple(q + [0, .029, 0]) + (.040, .023), tuple(q + [0, .040, 0]) + (.036, .020)], Z, n=3, col="#4a3626", kind="leather", bone={"hips": 1.}); o.chest.blade([tuple(q + Z * .021 + [0, .036, 0]) + (.010, .0016), tuple(q + Z * .021 + [0, .000, 0]) + (.010, .0016)], Z, n=3, col=Br, kind="metal", bone={"hips": 1.})
    c0 = o.hung(58, .10, .058)
    for k in range(4): o.chest.tube([tuple(c0 + A([np.sin(np.radians(58)) * .005 * k + np.cos(np.radians(58)) * np.sin(t) * (.034 - .002 * k), np.cos(t) * (.052 - .003 * k), np.cos(np.radians(58)) * .005 * k - np.sin(np.radians(58)) * np.sin(t) * (.034 - .002 * k)])) + (.0044,) for t in np.linspace(0, 6.283, 21)], 5, 28, up=(np.sin(1.), 0, np.cos(1.)), col="#7c6a4a", kind="cloth", bone={"hips": 1.})
    a_, b_ = o.T.at(150, .06, .085)[0][0], o.T.at(208, 1.04, .085)[0][0]; d = (b_ - a_) / np.linalg.norm(b_ - a_); o.chest.tube([tuple(a_ - d * .10) + (.0085,), tuple(b_ + d * .10) + (.0080,)], 8, 6, col="#5a4430", col2="#6d5438", kind="bone", bone="chest"); u = np.cross(d, (0, 0, 1)); o.chest.tube([tuple(b_ + d * .08) + (.0105,), tuple(b_ + d * .13) + (.0085,), tuple(b_ + d * .20) + (.0012,)], 7, 8, col="#4a4e50", kind="metal", bone="chest"); o.chest.tube([tuple(b_ + d * .10) + (.006,), tuple(b_ + d * .135 + u * .030) + (.0060,), tuple(b_ + d * .110 + u * .062) + (.0050,), tuple(b_ + d * .070 + u * .058) + (.0010,)], 7, 14, up=(0, 0, 1), col="#4a4e50", kind="metal", bone="chest")
    o.chest.panel(o.T, [(48, .92, 1), (60, .88, 1), (2, .44), (-66, .20, 1), (-70, .28, 1), (-8, .52)], off=.021, col=Lt, kind="leather", res=.02)
    with both(o.chest): o.chest.wrap(o.A, -.12, .46, -142, 142, off=lambda a, v: .013 + .022 * ss(-.1, .45, v) + .004 * np.sin(np.radians(a) * 5) * ss(0, .4, v), nu=32, nv=8, col="#27322f", tc="#4a5a54", tw=.004, tm=0, kind="cloth", edges="b", back=True, bone=SH)
    o.collar(K, h=.105, gap=30, lean=.5, tc="#33403c", tm=0, kind="cloth", back=.2); o.gloves("#2e251d", v0=1.6); o.bracer(K, "#33403c", "strapped", v0=1.44, kind="leather"); o.trousers("#232a2a", kind="cloth"); o.boots("#2b211a", top=1.06, strap="#4a3626", sole="#14100d", cuff="#3a2c20")


def stormcrag(o):
    """Slate split off the mountain and strapped on over storm-wool; copper rods gone green, one of them bent by the last strike, clay insulators, a wolfskin."""
    W, W2, N, Cu, Ve, F, H = "#55565a", "#3a3b3f", "#3b3730", "#7a5236", "#567a6a", "#6a6458", "#3a2c22"
    o.wear(.95, .6)
    r = np.random.default_rng(29)
    o.head.wrap(o.Hm, lambda a: .62 - .46 * ss(60, 120, np.abs((a + 180) % 360 - 180)), .985, off=.013, nu=30, nv=9, col=W, kind="bone", pat="bark", edges="t", back=True, tc=Ve, tw=.004); o.close(o.Hm, .985, .013, col=W, kind="bone", pat="bark")
    for i, (a, v, w, l) in enumerate(((0, .80, 26, .20), (52, .74, 22, .20), (-52, .74, 22, .20), (100, .60, 22, .26), (-100, .60, 22, .26))): o.head.panel(o.Hm, [(a - w, v + .04, 1), (a - w * .2, v + l * .7), (a + w * .7, v + l * .62, 1), (a + w, v - .02, 1), (a + w * .3, v - .10, 1), (a - w * .7, v - .07, 1)], off=.017 + .002 * (i % 2), thick=.006, res=.012, col=W2 if i % 2 else W, kind="bone", pat="bark")
    o.horns([(.074, .060, .000, .022), (.122, .086, -.030, .021), (.158, .060, -.080, .018), (.160, -.005, -.092, .014), (.146, -.045, -.048, .010), (.150, -.035, .005, .0055), (.170, -.005, .030, .001)], H, "#8a7c62", n=30, sides=9, gp=1.)
    with both(o.head):                                                 # growth rings, and a copper cap on each tip
        for k, (x, y, z, w) in enumerate(((.098, .076, -.014, .0230), (.128, .084, -.040, .0215), (.148, .072, -.064, .0200), (.158, .040, -.084, .0172), (.158, .010, -.092, .0152))): o.head.tube([o.hd(x + np.cos(t) * w * .72, y + np.sin(t) * w * .92, z + np.cos(t) * w * .60) + (.0026,) for t in np.linspace(0, 6.283, 15)], 5, 18, up=(.4, 0, 1), col="#4a4036", kind="bone")
    o.shirt(N, kind="cloth", pat="quilt"); o.sleeves(N, kind="cloth", pat="quilt", puff=.010)
    # slate over the breast: seven split stones, copper-stapled
    def slab(p, surf, a, v, w, h, off, col, **k): j = lambda: 1 + .22 * (r.random() - .5); p.panel(surf, [(a - w * j(), v + h * .9 * j(), 1), (a - w * .1, v + h * 1.05 * j(), 1), (a + w * j(), v + h * .75 * j(), 1), (a + w * 1.08 * j(), v - h * .2), (a + w * .8 * j(), v - h * .9 * j(), 1), (a + w * .1, v - h * 1.05 * j(), 1), (a - w * .95 * j(), v - h * .7 * j(), 1)], off=off, thick=.008, bulge=.002, res=.017, col=col, col2=W2 if col == W else "#2a2d33", kind="bone", pat="bark", **k)
    for a, v, w, h, of_, c in ((34, .30, 32, .13, .010, W2), (-34, .32, 34, .13, .012, W), (0, .22, 20, .09, .017, W), (42, .56, 34, .15, .015, W), (-44, .57, 32, .15, .013, W2), (6, .47, 21, .12, .021, W2), (-20, .76, 28, .09, .019, W), (28, .77, 28, .09, .017, W2)): slab(o.chest, o.T, a, v, w, h, of_, c)
    for a, v, t in ((10, .33, 1), (-12, .61, -1), (22, .66, 1), (-24, .44, 1), (30, .43, -1), (4, .70, -1)): o.chest.line(o.T, [(a - 6, v - .018 * t), (a, v), (a + 6, v + .018 * t)], off=.034, r=.0032, col=Ve, kind="metal", n=8)
    for i, (a, v, w, h) in enumerate(((150, .74, 28, .13), (208, .73, 28, .12), (178, .56, 26, .12), (140, .48, 26, .12), (220, .47, 26, .13), (176, .33, 30, .12))): slab(o.chest, o.T, a, v, w, h, .010 + .004 * (i % 3), [W, W2][i % 2])
    # three rods up from the back, copper turned green, on clay bells; a wire ties them to the belt and the ground
    bs = []
    for i, (x, l, bend) in enumerate(((-.085, .34, .0), (.0, .46, .0), (.085, .38, 1.))):
        q = o.T.at(180, .60, .040)[0][0] + A([x, .02 * (1 - abs(i - 1)), 0]); pts = [q + [0, -.06, 0], q + [0, .10, -.012], q + [x * .25, l * .72, -.050], q + [x * .45 + bend * .040, l, -.070 + bend * .02]] + ([q + [x * .45 + .095, l - .005, -.045]] if bend else []); bs.append(q)
        o.chest.tube([tuple(p) + (w,) for p, w in zip(pts, (.0058, .0056, .0048, .0042, .0010))] if bend else [tuple(p) + (w,) for p, w in zip(pts, (.0058, .0056, .0046, .0008))], 7, 20, up=(1, 0, 0), col=Cu, col2=Ve, gp=.6, kind="metal", bone="chest")
        for y in (.115, .150, .185): o.chest.tube([tuple(q + [x * .02, y + dy, -.014 - (y - .1) * .28]) + (w,) for dy, w in ((-.010, .004), (-.009, .0165), (-.002, .0150), (.006, .0085), (.012, .0070))], 10, 9, up=(0, 0, 1), col="#8a6a50", col2="#a08870", kind="bone", bone="chest")
        o.chest.stud(q + [x * .45 + bend * .040, l * .99 - .004, -.068 + bend * .02], (0, 1, 0), .0072, col=Ve, bone="chest")
    for i in (0, 1): o.chest.tube([tuple(bs[i] + [0, .16, -.030]) + (.0016,), tuple((bs[i] + bs[i + 1]) / 2 + [0, .10, -.040]) + (.0016,), tuple(bs[i + 1] + [0, .16, -.030]) + (.0016,)], 4, 12, col=Cu, kind="metal", bone="chest")
    o.chest.wrap(o.T, .42, .47, 120, 240, off=.031, nu=14, nv=2, col=H, kind="leather"); o.chest.wrap(o.T, .66, .71, 120, 240, off=.031, nu=14, nv=2, col=H, kind="leather")
    with both(o.chest): o.chest.panel(o.T, [(36, .93, 1), (50, .93, 1), (60, .60), (86, .44, 1), (84, .38, 1), (48, .54)], off=.030, col=H, kind="leather", res=.016)
    # wolfskin over one shoulder and round the neck, its fur in clumps
    def fur(surf, a, v, l, w, off, bone, down=1.): P, N = surf.at(np.full(4, a) + r.normal() * 6 * np.array([0, .3, .7, 1.]), v + down * l * np.array([0, .35, .75, 1.]) / surf.mv, lambda aa, vv: off + .018 * np.array([0, .6, .9, .7])); o.chest.blade([tuple(q) + (w * f, .006 * f + .001) for q, f in zip(P, (.5, 1., .7, .05))], N[1], n=6, soft=.35, col=F if r.random() > .3 else "#403d38", col2="#a39a88" if r.random() > .5 else "#7d766a", kind="hair", bone=bone)
    C = o.c.collar(low=.875, h=.07, lean=.95, back=.5, r0=.080, rz=.076)
    for k in range(3):
        for i in range(24): fur(C, 28 + 304 * (i + .5 * (k % 2)) / 23.5, .75 - .35 * k, .075 + .03 * r.random(), .0135, .010 - .002 * k, {"chest": .9, "neck": .1}, -1.)
    def pelt():
        for k in range(6):
            for i in range(9): fur(o.A, -112 + 224 * (i + .5 * (k % 2)) / 8.5 + r.normal() * 4, -.14 + .095 * k, .085 + .035 * r.random(), .0165, .012 + .002 * (6 - k) * .5, SH)
    o.one_side(o.chest, pelt, -1)
    def stones():
        for a, v, w, h, of_, c in ((-40, .10, 40, .16, .014, W2), (44, .12, 40, .17, .016, W), (0, .30, 46, .13, .012, W2), (0, -.02, 44, .13, .022, W)): slab(o.chest, o.A, a, v, w, h, of_, c, bone=SH)
        for a in (-22, 22): o.chest.line(o.A, [(a, .06), (a, .13), (a, .20)], off=.036, r=.0032, col=Ve, kind="metal", bone=SH, n=8)
    o.one_side(o.chest, stones, 1)
    o.coat(N, length=.70, a0=18, flare=.14, folds=12, amp=.038, seed=111, kind="cloth", tc="#4b5058", tw=.006, tm=0, hem=lambda a: .93 + .05 * np.sin(np.radians(a) * 6), lining="#3f2f2a"); S = o.c.skirt(top=.16, length=.30, flare=.07, off=.030)
    for i in range(8): a = 22 + i * 45; slab(o.chest, S, a, .46 + .06 * (i % 2), 18, .44, .003 + .004 * (i % 2), [W, W2][i % 2], bone=o.SK, back=True)
    o.belt(H, v=.20, w=.044, buckle=Cu, off=.034); o.gloves("#2a2522", v0=1.6, plates=W2); o.bracer(H, Ve, "laced", v0=1.28, cord=Cu)
    with both(o.hands): [o.hands.tube([tuple(o.A.at(a, v, .0135)[0][0]) + (.0026,) for a in range(-180, 181, 24)], 5, 20, col=Ve, kind="metal", bone={"elbow_*": 1.}) for v in (1.44, 1.48, 1.74, 1.78)]
    o.trousers("#2a2d33", kind="cloth", pat="quilt"); o.knee(W2, Ve, r=.052, pat="bark"); o.boots("#2a2522", top=1.14, cuff=F, strap=H, sole="#14110f")
    with both(o.feet): slab(o.feet, o.G, 0, 1.50, 44, .22, .012, W)


def hollow_choir(o):
    """Thirteen voices, one breath: robes of ash and wine with the hems burnt, brass plates with the hymn cut into them, tarnished pipes at the back that hum when the wind is right."""
    As, Wi, Ch, Br, Po, D = "#77706a", "#451c26", "#26211f", "#8a6c3a", "#a89e8c", "#5c4a2a"
    o.wear(.85, .3)
    o.head.wrap(o.Hm, lambda a: .70 - .92 * ss(40, 80, np.abs((a + 180) % 360 - 180)), .985, off=lambda a, v: .011 + .012 * ss(.2, -.2, v), nu=34, nv=12, col=Wi, kind="cloth", edges="t", back=True); o.close(o.Hm, .985, .011, col=Wi, kind="cloth")
    # the face is singing: hollow cheeks, brows drawn up in the middle, an open mouth with dark behind it
    o.mask([(0, .90, 1), (32, .82), (54, .60), (47, .32), (28, .00), (0, -.14, 1)], Po, tc="#6a6050", tm=0, kind="bone", ridge=.003, off=.012, rw=44, tw=.002)
    o.head.blade([tuple(o.Hm.at(0, .66, .014)[0][0]) + (.0055, .004), tuple(o.Hm.at(0, .48, .021)[0][0]) + (.0080, .009), tuple(o.Hm.at(0, .36, .026)[0][0]) + (.0115, .011), tuple(o.Hm.at(0, .325, .016)[0][0]) + (.008, .004)], (0, 0, 1), soft=.5, n=12, col=Po, kind="bone")
    o.slit([(0, .245), (9, .215), (12, .13), (8, .035), (0, .005), (-8, .035), (-12, .13), (-9, .215)], sym=False, col="#120d0d"); o.head.tube([tuple(o.Hm.at(np.sin(t) * 12.5, .125 + np.cos(t) * .125, .0165)[0][0]) + (.0036,) for t in np.linspace(0, 6.283, 21)], 6, 28, up=(0, 0, 1), col="#8f8270", kind="bone")
    with both(o.head):
        o.head.line(o.Hm, [(6, .68), (15, .645), (28, .61), (38, .575)], off=.0150, r=.0046, r1=.0018, col=Po, kind="bone"); o.slit([(9, .55, 1), (21, .575), (35, .52, 1), (22, .500)], col="#120d0d", sym=False); o.head.line(o.Hm, [(8, .555), (21, .590), (36, .52)], off=.0170, r=.0022, col="#8f8270", kind="bone")
        o.head.line(o.Hm, [(26, .44), (24, .32), (19, .22)], off=.0150, r=.0024, r1=.0008, col="#8f8270", kind="bone"); o.head.line(o.Hm, [(21, .50), (22, .38), (20, .24), (21, .08)], off=.0165, r=.0018, r1=.0010, col="#4a2028", kind="cloth")
    # the pipes: ranks of different lengths, mouths cut in them, dented, on a windchest slung behind the shoulders
    b0 = o.T.at(180, .72, .050)[0][0]; r = np.random.default_rng(31); k = dict(kind="metal", bone="chest")
    o.chest.blade([tuple(b0 + [-.150, 0, -.012]) + (.030, .026), tuple(b0 + [.150, 0, -.012]) + (.030, .026)], (0, 0, -1), n=3, col="#4a3020", kind="bone", bone="chest"); o.chest.tube([tuple(b0 + [x, .031, -.036]) + (.0030,) for x in (-.15, 0, .15)], 5, 6, up=(0, 1, 0), col=Br, **k)
    for i in range(13):
        q = i - 6; x = q * .0232; h = .20 + .19 * (1 - abs(q) / 6.) ** 1.15 + .02 * r.normal(); w = .0088 + .0022 * (1 - abs(q) / 6.); z = -.014 - .020 * (i % 2); tilt = x * .28; c = b0 + A([x, .028, z]); f = lambda y: tuple(c + [tilt * y / h, y, -.05 * (y / h) ** 2]); cc = [Br, "#7a6236", "#8f7a50"][i % 3]
        o.chest.tube([f(0) + (.0032,), f(.028) + (w,), f(h) + (w,), f(h) + (w * .84,), f(h - .03) + (w * .80,)], 10, 12, up=(0, 0, 1), col=cc, col2="#5f6a50", gp=3., **k); m = A(f(.036)); o.chest.blade([tuple(m + [0, -.004, -w * .92]) + (w * .62, .0012), tuple(m + [0, .008, -w * .95]) + (w * .55, .0012), tuple(m + [0, .017, -w * .92]) + (.0008, .001)], (0, 0, -1), n=6, col="#17110c", kind="cloth", bone="chest")
    with both(o.chest): o.chest.panel(o.T, [(30, .93, 1), (42, .94, 1), (52, .62), (92, .56, 1), (92, .50, 1), (42, .54)], off=.021, col="#33241a", kind="leather", res=.016)
    o.shirt(Ch, kind="cloth"); o.sleeves(Wi, v1=1.9, puff=.008, fold=.005, kind="cloth"); o.chest.wrap(o.T, .14, .95, off=lambda a, v: .008 + .0035 * np.sin(np.radians(a) * 16) * ss(.95, .6, v), nu=100, nv=9, col=As, kind="cloth", edges="")
    # hymn plates: three narrow brass leaves down the front on a stole of wine
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 3, .12, 1), (sg * 8, .52), (sg * 20, .82), (sg * 30, .95, 1), (sg * 46, .93, 1), (sg * 34, .76), (sg * 23, .50), (sg * 20, .12, 1)], off=.014, col=Wi, tc=D, tw=.004, tm=0, kind="cloth")
    for i, v in enumerate((.66, .47, .28)):
        o.chest.panel(o.T, [(-17, v + .080, 1), (17, v + .080, 1), (18, v - .055), (0, v - .085), (-18, v - .055)], off=.021, thick=.003, bulge=.003, res=.013, col=Br, tc=D, tw=.0030, kind="metal")
        for j in range(4): o.chest.line(o.T, [(-13, v + .056 - .026 * j), (13, v + .056 - .026 * j)], off=.0268, r=.00075, col="#3a2c16", kind="cloth", n=5, sides=3); [o.chest.stud(*[x_[0] for x_ in o.T.at(-11 + 22 * (m_ + r.random() * .6) / 5., v + .056 - .026 * j + .010 * (r.random() - .3), .0268)], .0021, col="#3a2c16", kind="cloth") for m_ in range(5)]
        [o.chest.line(o.T, [(a, v + .078), (a * 1.1, v + .108)], off=.022, r=.0014, col=D, kind="metal", n=4) for a in (-12, 12)]
    burn = lambda s_: (lambda a: .87 + .05 * np.sin(np.radians(a) * 4 + s_) + .04 * np.abs(np.sin(np.radians(a) * 11 + s_)) + .025 * np.sin(np.radians(a) * 29 + 2 * s_))
    o.coat(Wi, col2="#0f0a0a", gp=4., length=.97, a0=8, flare=.15, folds=14, amp=.040, seed=121, nu=60, split=False, kind="cloth", hem=burn(.4)); S = o.coat(As, col2="#17120f", gp=4.5, length=.72, a0=26, flare=.15, off=.024, folds=16, amp=.040, seed=122, nu=60, split=False, kind="cloth", hem=burn(2.))
    with both(o.chest):                                                       # surplice sleeves, burnt too
        o.chest.wrap(o.A, .10, lambda a: 1.16 + .34 * point(a, 180, 130) + .03 * np.sin(np.radians(a) * 9), off=lambda a, v: .012 + .062 * ss(.2, 1.3, v) * (1.15 - .85 * np.cos(np.radians(a))) + .007 * np.sin(np.radians(a) * 7) * ss(.3, 1.2, v), nu=44, nv=12, col=As, col2="#17120f", gp=6., kind="cloth", back=True, edges="b", bone=lambda P: (lambda t: {"shoulder_*": 1 - t, "elbow_*": t})(ss(.75, 1.2, ((np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - o.H.sh) @ o.H.down) / o.H.d["upper"])))
    for v, r_ in ((.205, .0085), (.17, .0060)): o.rope(o.chest, o.T, [(a, v + .010 * np.sin(a * .06)) for a in range(-180, 181, 18)], col="#5c4a34", r=r_, off=.034)
    q = o.hung(-30, .17, .052)
    for x, l in ((0, .24), (.014, .18)): o.chest.tube([tuple(q + [x, 0, 0]) + (.0050,), tuple(q + [x * 1.4, -l, .004]) + (.0050,), tuple(q + [x * 1.4, -l - .008, .004]) + (.0085,), tuple(q + [x * 1.4, -l - .034, .004]) + (.0065,)], 7, 12, col="#5c4a34", kind="cloth", bone=o.SK, sway=.1)
    o.chest.wrap(o.c.collar(low=.885, h=.075, lean=.55, r0=.080, rz=.076), -.3, 1.0, off=lambda a, v: .006 + .009 * np.sin(np.radians(a) * 22) * ss(-.1, .8, v), nu=140, nv=5, col="#8d857a", kind="cloth", back=True, bone={"chest": .85, "neck": .15})      # a ruff
    o.gloves("#2a2322", v0=1.6, kind="cloth"); o.bracer(Ch, D, "laced", v0=1.56, kind="cloth"); o.trousers(Ch, kind="cloth"); o.boots("#2a2220", top=1.20, sole="#120e0d", strap="#3f2c20")


def hushweave(o):
    """Stillreed: a wide sedge hat, a reed-cutter's rain cape of a thousand stalks, quilted felt wound round and round in moss dyes. Nothing on it can ring: no metal at all."""
    R, R2, F, F2, M, W, G = "#8c7a4a", "#665636", "#6a7260", "#4c5648", "#4a5632", "#6d7348", "#a8d8a8"
    o.wear(.8, .8)
    c = o.H.head + .105; Y = lambda v: c + .150 - .148 * np.maximum(v, 0) ** 1.12
    hat = Surf(lambda a, v: np.stack([np.sin(a) * (.006 + .214 * v), Y(v) + (.006 * np.cos(2 * a) + .022 * np.cos(a)) * v, np.cos(a) * (.006 + .206 * v) - .014 - .020 * v], 1), lambda a, v: np.stack([np.sin(a) * .02, 0 * a + c - .02, np.cos(a) * .02], 1), .16, .26)
    o.head.wrap(hat, 0, 1., off=0, nu=56, nv=12, col=R, col2=R2, gp=1.6, kind="cloth", pat="feather", edges="b", back=True)
    for v in (.30, .52, .74): o.head.tube([tuple(hat.at(a, v, .003)[0][0]) + (.0026,) for a in range(-180, 181, 10)], 5, 72, col=R2, kind="cloth")
    for a in range(-180, 180, 20): o.head.tube([tuple(hat.at(a, v, .002)[0][0]) + (.0019,) for v in (.06, .3, .55, .8, 1.)], 4, 9, col="#9c8a58", kind="cloth")
    o.head.tube([tuple(hat.at(a, 1., .0)[0][0]) + (.0062,) for a in range(-180, 181, 8)], 6, 90, col="#6d5e3a", kind="cloth")
    r = np.random.default_rng(7)
    for i in range(26): a = -180 + i * 14 + r.random() * 8; q, n = hat.at(a, .26 + .10 * r.random(), .004); q, n = q[0], n[0]; o.head.blade([tuple(q) + (.010, .006), tuple(q + n * .012 + A([np.sin(np.radians(a)) * .012, -.004, np.cos(np.radians(a)) * .012])) + (.012, .006), tuple(q + n * .010 + A([np.sin(np.radians(a)) * .030, -.018, np.cos(np.radians(a)) * .030])) + (.002, .001)], n, n=5, col="#36431f", col2="#66703a", kind="cloth")
    for x, h, l in ((.050, .190, .16), (.064, .150, .13)):
        q = hat.at(118, .32, .004)[0][0]; o.head.tube([tuple(q) + (.0022,), tuple(q + [x * .5, h * .5, -.03]) + (.0018,), tuple(q + [x, h, -.075]) + (.0014,)], 5, 10, col="#666c3c", kind="cloth", sway=.06); e = q + A([x, h, -.075]); o.head.tube([tuple(e - [0, .034, -.012]) + (.0065,), tuple(e - [0, .010, -.004]) + (.0078,), tuple(e + [.002, .012, -.004]) + (.003,)], 7, 7, col="#46301e", kind="cloth", sway=.06)
    with both(o.head): o.head.tube([o.hd(.088, .040, -.012) + (.0026,), o.hd(.084, -.040, .002) + (.0024,), o.hd(.056, -.112, .034) + (.0022,), o.hd(.0, -.142, .046) + (.0022,)], 5, 16, col=F2, kind="cloth")
    o.shirt(F2, kind="cloth"); o.sleeves(F, kind="cloth", v1=1.7, puff=.012, cuff=.006, pat="quilt")
    o.chest.panel(o.T, [(-12, .94, 1), (22, .95, 1), (50, .88), (76, .64), (80, .42), (70, .18, 1), (-20, .16, 1), (-34, .40), (-30, .72)], off=.010, col=F, tc=F2, tw=.006, tm=0, kind="cloth", pat="quilt"); o.chest.wrap(o.T, .16, .95, 72, 306, off=.0085, nu=26, nv=9, col=F, kind="cloth", pat="quilt", edges="")
    for v in (.40, .54, .68): q, n = o.T.at(-27, v, .021); q, n = q[0], n[0]; o.chest.tube([tuple(q - [.017, .004, 0]) + (.0030,), tuple(q) + (.0052,), tuple(q + [.017, .004, 0]) + (.0030,)], 7, 8, up=tuple(n), col="#5f452a", col2="#8a6e48", kind="bone"); o.chest.line(o.T, [(-16, v), (-29, v + .004)], off=.018, r=.0018, col=R2, kind="cloth")
    # wound cloth: long strips, each in its own dye, wrapped from the ribs to the knee and tucked in on itself
    dyes = ("#4a5632", "#6a7260", "#3a4538", "#6d6a48", "#566048"); S = o.c.drape(top=.24, length=.56, flare=.10, off=.012, folds=12, amp=.026, seed=131, back=.2, gather=.2)
    for i in range(7): v = .02 + .125 * i; t = .050 * (1 if i % 2 else -1); o.chest.wrap(S, lambda a, v=v, t=t, i=i: v + t * np.sin(np.radians(a) + i * .9), lambda a, v=v, t=t, i=i: v + .205 + t * np.sin(np.radians(a) + i * .9 + .25) + .012 * np.sin(np.radians(a) * 9 + i), off=lambda a, vv, v=v, i=i: .022 - .0024 * i + .010 * ss(v, v + .2, vv), nu=64, nv=5, col=dyes[i % 5], kind="cloth", back=True, edges="b", bone=o.SK)
    for v, t in ((.215, .02), (.180, -.02)): o.chest.wrap(o.T, lambda a, v=v, t=t: v - .020 + t * np.sin(np.radians(a)), lambda a, v=v, t=t: v + .022 + t * np.sin(np.radians(a)), off=.040, nu=40, nv=3, col="#3a4538" if t > 0 else "#7d7040", kind="cloth")
    q = o.hung(-30, .19, .058)
    for x, l in ((-.012, .30), (.016, .22)): o.chest.blade([tuple(q) + (.010, .003), tuple(q + [x, -l * .4, .010]) + (.016, .0014), tuple(q + [x * 1.6, -l * .8, .004]) + (.018, .0014), tuple(q + [x * 2., -l, .0]) + (.016, .0012)], (0, 0, 1), n=12, col="#7d7040", kind="cloth", bone=o.SK, sway=np.tile(.12 * np.linspace(0, 1, 12) ** 2, 8))
    # the rain cape: stalks tied in four rows on cords, bristling, uneven
    C = o.c.cape(top=.965, length=.62, width=.215, flare=.080, depth=.112, trail=.08, folds=0, amp=0)
    for k, v in enumerate((.56, .38, .20, .02)):
        for i in range(30):
            a = -88 + 176 * (i + r.random() * .8) / 30.; l = (.170 + .012 * k) * (.75 + .5 * r.random()); t = np.array([0, .4, 1.]); P, N = C.at(a + r.normal() * 4 * t, v + l * t / C.mv, lambda aa, u: .004 + .006 * k * .5 + (.016 + .020 * r.random()) * t); w = .0052 + .0030 * r.random()
            o.chest.blade([tuple(q_) + (w * f, .0022) for q_, f in zip(P, (1., 1., .25))], N[1], n=5, col=[R, R2, "#7d7040", "#9c8a58"][r.integers(4)], col2=["#b0a070", "#8c7a4a", "#54482c"][r.integers(3)], kind="cloth", bone={"chest": 1.}, sway=np.tile(.08 * np.linspace(0, 1, 5), 8))
        o.chest.tube([tuple(C.at(a, v + .022, .010 + .003 * k)[0][0]) + (.0040,) for a in range(-88, 89, 11)], 5, 34, col="#54482c", kind="cloth", bone={"chest": 1.})
    with both(o.chest, SH):
        for k in range(4):
            for i in range(17): a = -112 + 224 * (i + r.random() * .8) / 17.; v = -.12 + .13 * k; l = .095 * (.75 + .5 * r.random()); t = np.array([0, .4, 1.]); P, N = o.A.at(a + r.normal() * 5 * t, v + l * t / o.A.mv, lambda aa, u: .012 + (.016 + .020 * r.random()) * t); o.chest.blade([tuple(q_) + ((.0052 + .002 * r.random()) * f, .0020) for q_, f in zip(P, (1., 1., .25))], N[1], n=4, col=[R, R2, "#7d7040", "#9c8a58"][r.integers(4)], col2=["#b0a070", "#8c7a4a", "#54482c"][r.integers(3)], kind="cloth", bone=SH)
    o.chest.wrap(o.c.collar(low=.87, h=.070, lean=.45, r0=.088, rz=.084), -.5, 1.0, off=lambda a, v: .012 + .005 * np.sin(np.radians(a) * 4 + v * 7), nu=36, nv=8, col=M, kind="cloth", back=True, bone={"chest": 1.})
    # a jar of marsh-light and a cutter's gourd
    q = o.hung(52, .10, .078); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((-.030, .004), (-.026, .017), (0, .020), (.018, .016), (.026, .010), (.030, .010))], 11, 11, up=(0, 0, 1), col=G, col2="#5a7a54", kind="glow", glow=.34, bone={"hips": 1.}); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((.028, .012), (.040, .011), (.041, .002))], 9, 5, up=(0, 0, 1), col="#5f452a", kind="bone", bone={"hips": 1.})
    for t in (0, 1.57, 3.14, 4.71): o.chest.tube([tuple(q + [np.cos(t) * w, y, np.sin(t) * w]) + (.0018,) for y, w in ((-.032, .004), (-.026, .019), (0, .022), (.020, .017), (.040, .010))], 4, 9, up=(0, 0, 1), col=R2, kind="cloth", bone={"hips": 1.})
    q = o.hung(-74, .11, .072); o.chest.tube([tuple(q + [0, y, 0]) + (w,) for y, w in ((-.050, .003), (-.046, .020), (-.026, .029), (-.004, .020), (.010, .011), (.026, .015), (.040, .010), (.052, .005))], 11, 18, up=(0, 0, 1), col="#7a5a34", col2="#5c4226", kind="bone", bone={"hips": 1.})
    o.gloves("#4c4634", v0=1.6, kind="cloth"); o.bracer("#6a7260", "#4a5632", "wound", v0=1.30); o.trousers("#565e50", kind="cloth", loose=.014, pat="quilt"); o.boots("#5c5f4e", top=1.20, cuff="#4a5632", sole="#857a5e", wedge=True, kind="cloth", pat="quilt", flare=.012)
    with both(o.feet):
        for i in range(7): v = 1.34 + .085 * i; o.feet.tube([tuple(o.G.at(a, v + .030 * np.sin(np.radians(a)), .013)[0][0]) + (.0040,) for a in range(-180, 181, 24)], 5, 26, col="#8a7d5a" if i % 2 else R2, kind="cloth")


def wakeglass(o):
    """Candlewake: panes of smoked glass leaded together like a chapel window, worn over plain linen, and a crown of nine candles that never burn down."""
    Pb, Pb2, Gd, Ga, Gg, Hot, Wx, Li, Lt = "#3b3d40", "#54575a", "#2a2320", "#6d3a16", "#39422e", "#e0a050", "#a89a78", "#857c68", "#3c2c20"
    o.wear(.8, .35)
    o.head.wrap(o.Hm, lambda a: .62 - .10 * ss(30, 120, np.abs((a + 180) % 360 - 180)), lambda a: .72 - .08 * ss(30, 120, np.abs((a + 180) % 360 - 180)), off=.020, nu=44, nv=3, col=Pb, tc=Pb2, tw=.003, kind="metal", pat="hammer", back=True)
    r = np.random.default_rng(5)
    for i in range(9):
        a = (i - 4) * 38; b = np.radians(a); near = 1 - abs(i - 4) / 4.; q = o.Hm.at(a, .70 - .07 * float(ss(30, 120, abs(a))), .030)[0][0]; h = .030 + .050 * near ** 1.5 + .012 * r.random(); lean = A([np.sin(b) * .010 + .004 * r.normal(), 0, np.cos(b) * .006])
        o.head.tube([tuple(q - [0, .016, 0]) + (.0135,), tuple(q) + (.0145,), tuple(q + lean * .5 + [0, h * .6, 0]) + (.0100,), tuple(q + lean + [0, h, 0]) + (.0088,), tuple(q + lean + [0, h - .003, 0]) + (.0050,)], 9, 12, up=(0, 0, 1), col=Wx, col2="#c8b88a", kind="satin", glow=.0, glow2=.10)
        for k in range(3): g = b + (k - 1) * 1.5 + r.normal() * .3; e = A([np.sin(g), 0, np.cos(g)]); l = .022 + .045 * r.random(); o.head.tube([tuple(q + lean * .6 + e * .0095 + [0, h * .72, 0]) + (.0020,), tuple(q + e * .0135 + [0, h * .30, 0]) + (.0026,), tuple(q + e * .0150 + [0, h * .30 - l * .8, 0]) + (.0042,)], 6, 9, col=Wx, kind="satin")
        t = q + lean + A([0, h, 0]); f = .016 + .014 * near; o.head.tube([tuple(t) + (.0008,), tuple(t + [0, .006, 0]) + (.0010,)], 4, 3, col="#1a1010", kind="cloth"); o.head.tube([tuple(t + [0, .004, 0]) + (.0018,), tuple(t + [0, .004 + f * .30, 0]) + (.0058 + .002 * near,), tuple(t + [.001, .004 + f * .62, 0]) + (.0040,), tuple(t + [.002, .004 + f * 1.25, -.002]) + (.0004,)], 8, 12, up=(0, 0, 1), col="#ff9a3a", col2="#ffe0a0", kind="glow", glow=.9, glow2=1.3, sway=np.repeat(.012 * np.linspace(0, 1, 12), 8))
    o.shirt(Li, kind="cloth"); o.sleeves(Li, kind="cloth", puff=.014, fold=.0060, v1=1.80)
    def pane(p, surf, pts, off, col, lit=0., bone=None, res=.017):
        """One leaded pane: smoked glass between two rounded cames."""
        kw = {} if bone is None else {"bone": bone}; p.panel(surf, [(a, v, 1) for a, v in pts], off=off, thick=.003, bulge=.0015, res=res, col=col, col2=Gd, gp=1.4, kind="gem", glow=lit, **kw)
        q = pts + pts[:1]; d = []
        for (a0, v0), (a1, v1) in zip(q, q[1:]): d += [(a0, v0), ((a0 + a1) / 2, (v0 + v1) / 2)]
        for (a0, v0), (a1, v1) in zip(q, q[1:]): p.line(surf, [(a0, v0), ((a0 + a1) / 2, (v0 + v1) / 2), (a1, v1)], off=off + .0035, r=.0033, n=6, sides=5, col=Pb2, kind="metal", **kw)
    # the breast is a window: a pointed light in the middle, amber where the candle would be, dark quarries round it
    gl = lambda i: [Gd, "#33291f", Gg, "#3f2a1c", "#2e3230"][i % 5]
    ctr = [[(-9, .30), (9, .30), (10, .50), (-10, .50)], [(-10, .50), (10, .50), (9, .66), (0, .78), (-9, .66)]]; pane(o.chest, o.T, ctr[0], .015, "#4f2a14", .03); pane(o.chest, o.T, ctr[1], .015, Ga, .10)
    with both(o.chest):
        k = 0
        for pts in ([(9, .30), (32, .27), (34, .47), (10, .50)], [(32, .27), (62, .30), (64, .47), (34, .47)], [(10, .50), (34, .47), (37, .66), (9, .66)], [(34, .47), (64, .47), (70, .63), (37, .66)], [(9, .66), (37, .66), (33, .86), (0, .78)], [(37, .66), (70, .63), (56, .82), (33, .86)], [(0, .17), (24, .15), (32, .27), (9, .30), (0, .30)], [(24, .15), (58, .17), (62, .30), (32, .27)]): pane(o.chest, o.T, pts, .012 + .001 * (k % 2), gl(k + 1), .06 if k == 5 else 0.); k += 1
        for j, pts in enumerate(([(180, .84), (150, .88), (140, .68), (180, .66)], [(150, .88), (118, .84), (108, .64), (140, .68)], [(180, .66), (140, .68), (142, .46), (180, .46)], [(140, .68), (108, .64), (106, .46), (142, .46)], [(180, .46), (142, .46), (146, .24), (180, .22)], [(142, .46), (106, .46), (110, .26), (146, .24)])): pane(o.chest, o.T, pts, .011, gl(j + 2), .05 if j == 3 else 0.)
    o.chest.wrap(o.c.collar(low=.885, h=.060, lean=.55, r0=.080, rz=.076), -.3, 1.0, off=lambda a, v: .006 + .005 * np.sin(np.radians(a) * 4 + v * 6), nu=40, nv=7, col=Li, kind="cloth", back=True, bone={"chest": .9, "neck": .1})
    # shoulders: a lamp each, eight tall panes round a wick, the warm light only low down inside
    def lamp():
        D = o.c.cap(o.H.sh + A([.004, .002, 0]), (.50, .87, 0), (.87, -.50, 0), (.088, .085, .078))
        for i in range(10): a = -180 + 36 * i; pane(o.chest, D, [(a, .26), (a + 36, .26), (a + 36, .98), (a, .98)], .0, Ga if i % 5 == 2 else gl(i), .10 if i % 5 == 2 else 0., SH)
        o.chest.wrap(D, .02, .27, off=.004, nu=20, nv=4, col=Pb, kind="metal", pat="hammer", bone=SH); q, n = D.at(0, .02, .0); q, n = q[0], n[0]; o.chest.tube([tuple(q - n * .004) + (.020,), tuple(q + n * .012) + (.015,), tuple(q + n * .016) + (.018,), tuple(q + n * .026) + (.004,)], 12, 10, up=(0, 0, 1), col=Pb2, kind="metal", bone=SH); o.chest.tube([tuple(D.at(a, .99, .001)[0][0]) + (.0056,) for a in range(-180, 181, 15)], 6, 36, col=Pb, kind="metal", bone=SH)
        o.chest.wrap(o.A, .22, .42, -115, 115, off=.012, nu=18, nv=3, col=Pb, tc=Pb2, tw=.003, kind="metal", pat="hammer", bone=SH, back=True, edges="b")
    with both(o.chest, SH): lamp()
    o.coat(Li, col2="#5f5746", gp=2., length=.84, a0=14, flare=.15, folds=15, amp=.040, seed=141, kind="cloth", split=False, hem=lambda a: .96 + .03 * np.sin(np.radians(a) * 5)); S = o.c.skirt(top=.17, length=.46, flare=.10, off=.030)
    for i in range(8): a = 22 + 45 * i; w = 15; l = 1. - .10 * (i % 2); [pane(o.chest, S, p_, .002, gl(i + j) if (i + j) % 6 else Ga, 0. if (i + j) % 6 else .07, o.SK, .024) for j, p_ in enumerate(([(a - w, .02), (a + w, .02), (a + w, .38 * l), (a - w, .34 * l)], [(a - w, .34 * l), (a + w, .38 * l), (a + w * .9, .74 * l), (a, l), (a - w * .9, .72 * l)]))]
    for i in range(10): a = -10 + 36 * i + r.normal() * 5; q = o.hung(a, .19, .046); l = .02 + .05 * r.random(); o.chest.tube([tuple(q) + (.0030,), tuple(q - [0, l * .6, 0]) + (.0032,), tuple(q - [0, l, 0]) + (.0048,)], 6, 7, col=Wx, kind="satin", bone={"hips": 1.})
    o.belt(Lt, v=.20, w=.036, buckle=Pb2, off=.036)
    q = o.hung(-58, .14, .062)
    for k in range(3): e = q + A([.012 * (k - 1), 0, .004 * k]); o.chest.tube([tuple(e + [0, .014, 0]) + (.0008,), tuple(e) + (.0010,), tuple(e - [0, .004, 0]) + (.0065,), tuple(e - [0, .075 - .012 * k, 0]) + (.0070,), tuple(e - [0, .076 - .012 * k, 0]) + (.001,)], 7, 8, up=(0, 0, 1), col=Wx, kind="satin", bone={"hips": 1.})
    o.gloves(Lt, v0=1.6)
    with both(o.hands, {"elbow_*": 1.}):
        for j, (v0, v1) in enumerate(((1.30, 1.58), (1.58, 1.86))): [pane(o.hands, o.A, [(a, v0), (a + 58, v0), (a + 54, v1), (a + 4, v1)], .0095, gl(j + m), 0., None, .015) for m, a in enumerate((32, 90))]
        o.hands.wrap(o.A, 1.26, 1.32, off=.0095, nu=16, nv=2, col=Lt, kind="leather"); o.hands.wrap(o.A, 1.84, 1.90, off=.0085, nu=16, nv=2, col=Lt, kind="leather")
    o.trousers("#5a5344", kind="cloth", loose=.006)
    with both(o.legs): [pane(o.legs, o.G, p_, .012, gl(j + 3), .05 if j == 1 else 0.) for j, p_ in enumerate(([(-34, .26), (12, .24), (12, .52), (-36, .52)], [(12, .24), (62, .30), (58, .52), (12, .52)], [(-36, .52), (12, .52), (12, .78), (-28, .74)], [(12, .52), (58, .52), (46, .74), (12, .78)]))]
    o.knee(Pb, Pb2, r=.050, pat="hammer"); o.boots(Lt, top=1.10, sole="#17110e", strap="#54402e")
    with both(o.feet): [pane(o.feet, o.G, p_, .012, gl(j), 0.) for j, p_ in enumerate(([(-38, 1.20), (0, 1.16), (0, 1.46), (-36, 1.46)], [(0, 1.16), (38, 1.20), (36, 1.46), (0, 1.46)], [(-36, 1.46), (0, 1.46), (0, 1.82), (-26, 1.76)], [(0, 1.46), (36, 1.46), (26, 1.76), (0, 1.82)]))]


def reefbound(o):
    """Nevertide: a captain's coat cut from a sail, a breastplate that was a ship (clinker planks on curved ribs),
    a tricorne gone to reef, and one whole shoulder of living coral."""
    S, S2, T, Co, Co2, Wd, Wd2, Br, Bl = "#a0947c", "#847862", "#2f5c5c", "#8f4436", "#c89a7c", "#5a4230", "#7c6044", "#8a6e3a", "#7fb0b0"
    o.wear(.95, .5)
    r = np.random.default_rng(12)
    def coral(p, at, d, size, col=Co, col2=Co2, bone=None, depth=3, w=.0095):
        """A branching head of coral: every branch forks, thins, and ends in a pale round tip."""
        at, d = A(at), A(d) / np.linalg.norm(d); kw = {} if bone is None else {"bone": bone}
        side = np.cross(d, A([.3, .2, 1.])); side /= np.linalg.norm(side); m = at + d * size * .5 + side * size * .10 * (r.random() - .5) * 2; e = at + d * size
        p.tube([tuple(at) + (w,), tuple(m) + (w * .84,), tuple(e) + (w * .72 if depth else w * .62,)] + ([] if depth else [tuple(e + d * w * .5) + (w * .25,)]), 7, 7, col=col, col2=col2 if depth < 2 else col, kind="bone", glow2=.02 if depth == 0 else 0., **kw)
        if depth:
            for k in range(3 if depth == 3 else 2):
                g = r.random() * 6.28 + k * 2.4; up = np.cross(side, d); n = d + (side * np.cos(g) + up * np.sin(g)) * (.75 + .25 * r.random()); coral(p, e - d * size * .1 * k, n, size * (.66 + .16 * r.random()), col, col2, bone, depth - 1, w * .74)
    def barnacle(p, q, n, s, bone=None):
        kw = {} if bone is None else {"bone": bone}; q, n = A(q), A(n); p.tube([tuple(q - n * .002) + (s,), tuple(q + n * s * .7) + (s * .72,), tuple(q + n * s * .95) + (s * .52,), tuple(q + n * s * .55) + (s * .30,)], 8, 7, up=(0, 0, 1) if abs(n[2]) < .8 else (0, 1, 0), col="#9a9282", col2="#5f5a4e", kind="bone", **kw)
    # tricorne: crown, brim turned up on three sides, gold lace, reef
    c = o.H.head + .105; o.hatc = c; D = o.c.cap(o.hd(0, .020, -.010), (0, 1, 0), (0, 0, 1), (.094, .078, .104)); o.head.wrap(D, .03, 1.02, off=.003, nu=30, nv=8, col=T, col2="#1f4044", kind="cloth", edges="")
    up = lambda a: np.clip(np.cos(3 * a) * -.5 + .5, 0, 1)            # turned up between the three points (one of them in front)
    brim = Surf(lambda a, v: np.stack([np.sin(a) * (.090 + v * (.112 - .070 * up(a))), c + .026 + v * (-.012 + .092 * up(a)) , np.cos(a) * (.098 + v * (.112 - .070 * up(a))) - .012], 1), lambda a, v: np.stack([np.sin(a) * .06, 0 * a + c - .05, np.cos(a) * .06], 1), .15, .1)
    o.head.wrap(brim, 0, 1., off=0, nu=66, nv=6, col=T, kind="cloth", tc=Br, tw=.009, edges="b", back=True); o.head.wrap(D, .90, 1.0, off=.007, nu=30, nv=2, col=S, kind="cloth", tc=Br, tw=.003, edges="tb")
    q = brim.at(-62, .72, .006)[0][0]; coral(o.head, q, (-.55, .95, .10), .046, depth=3, w=.0085); coral(o.head, q + [.010, -.004, -.034], (-.45, .85, -.55), .038, col="#a8743a", col2="#cdb488", depth=2, w=.0075); coral(o.head, q + [.012, -.006, .030], (-.40, .75, .55), .030, col="#7d4454", col2="#b8909a", depth=2, w=.0070)
    for a, v, z in ((52, .80, .0085), (60, .66, .0065), (47, .62, .0055), (70, .84, .0060), (-20, .30, .0060), (178, .5, .008), (168, .7, .006)): p0, n0 = brim.at(a, v, .003); barnacle(o.head, p0[0], n0[0] if n0[0][1] > -.3 else -n0[0], z)
    # shirt, planked breastplate on ribs, keel down the middle
    o.shirt(S, kind="cloth"); o.sleeves(S, kind="cloth", v1=1.86, puff=.016, cuff=.014, tc=T, tw=.006)
    for k in range(6):
        v = .74 - .095 * k; L = lambda s, v=v: [(s * 0, v + .072 - .03, 1), (s * 24, v + .098 - .03), (s * 52, v + .080 - .02), (s * (80 - 1.5 * abs(k - 1)), v + .036, 1), (s * (80 - 1.5 * abs(k - 1)), v - .062, 1), (s * 52, v - .030), (s * 24, v - .020), (0, v - .052, 1)]
        with both(o.chest): o.chest.panel(o.T, L(1), off=.010 + .0012 * (k % 2) + .002 * (5 - k) / 5, thick=.005, res=.018, col=T if k in (1,) else (S if k == 3 else Wd), col2=Wd2 if k not in (1, 3) else None, tc="#3c2a1c", tw=.0025, tm=0, kind="cloth")
    for k in range(6): o.chest.wrap(o.T, .17 + .105 * k, .285 + .105 * k, 82, 278, off=lambda a, v, k=k: .015 + .003 * (k % 2) + .004 * ss(.17 + .105 * k, .285 + .105 * k, v), nu=30, nv=3, col=T if k == 4 else (S2 if k == 2 else Wd), col2=Wd2 if k not in (2, 4) else None, tc="#3c2a1c", tw=.0025, tm=0, kind="cloth", edges="tb")
    for a in (110, 145, 180, 215, 250): o.chest.line(o.T, [(a, .19), (a, .50), (a, .80)], off=.024, r=.0062, r1=.0048, col="#9a8a68", col2="#75623f", kind="bone")
    with both(o.chest):
        for a, v0, v1 in ((14, .20, .80), (34, .20, .86), (54, .22, .80), (72, .26, .70)): o.chest.line(o.T, [(a + 3, v0), (a - 1, (v0 + v1) / 2), (a + 2, v1)], off=.0235, r=.0064, r1=.0050, col="#9a8a68", col2="#75623f", kind="bone")
        for a, v in ((14, .30), (14, .50), (14, .70), (34, .34), (34, .54), (34, .74), (54, .40), (54, .62)): q, n = o.T.at(a, v, .030); o.chest.stud(q[0], n[0], .0042, col=Br)
    o.chest.line(o.T, [(0, .12), (0, .30), (0, .56), (0, .84)], off=.026, r=.0100, r1=.0060, col="#9a8a68", kind="bone"); o.chest.gem_on(o.T, 0, .84, off=.036, r=.014, col=Bl, setting=Br, glow=.25, sides=12)
    # the sail coat, reef points and all
    SK2 = o.coat(S, length=.94, a0=30, flare=.19, folds=12, amp=.042, seed=151, tc=T, tw=.010, tm=0, kind="cloth", lining="#2a4446", turn=1., vent=.08, col2="#6d6250", gp=3., hem=lambda a: .92 + .05 * np.sin(np.radians(a) * 4) + .03 * np.sin(np.radians(a) * 13))
    with both(o.chest, o.SK):
        for v in (.34, .60):
            for a in range(50, 178, 14): q = SK2.at(a, v, .006)[0][0]; o.chest.tube([tuple(q) + (.0026,), tuple(q + [.002, -.030, .004]) + (.0022,), tuple(q + [.004, -.052, .006]) + (.0032,)], 5, 6, col="#7d6a46", kind="cloth", bone=o.SK, sway=.2)
        o.chest.panel(SK2, [(84, .66, 1), (112, .70, 1), (108, .90, 1), (82, .84, 1)], off=.013, thick=.002, res=.03, col="#7a4636", tc=S2, tw=.004, tm=0, kind="cloth", bone=o.SK, sway=.3)
    o.collar(T, h=.085, gap=30, lean=.55, tc=Br, kind="cloth"); o.belt("#3c2a1c", v=.20, w=.036, tc=Br, buckle=Br, off=.030)
    H = o.H; t = np.linspace(0, 1, 9); o.chest.tube([tuple(o.T.at(-46 + 92 * x, .205 - .055 * np.sin(np.pi * x), .040)[0][0]) + (.0048,) for x in t], 6, 40, col="#8a7650", kind="cloth")
    # one shoulder a block and brass plate, the other all reef
    o.pauldron(T, Br, n=3, pat="none", side=1, r=(.074, .072, .064), gem=Bl)
    def reef():
        D2 = o.c.cap(H.sh + A([.004, .002, 0]), (.50, .87, 0), (.87, -.50, 0), (.086, .084, .078)); o.chest.wrap(D2, .03, lambda a: 1. + .10 * np.sin(np.radians(a) * 5), off=lambda a, v: .004 * np.sin(np.radians(a) * 7 + v * 9), nu=34, nv=9, col="#6d3a34", col2="#4c2830", kind="bone", pat="hammer", bone=SH, back=True)
        for a, v, l, cc in ((0, .10, .050, 0), (70, .34, .042, 1), (-80, .36, .044, 2), (150, .30, .046, 0), (-150, .34, .038, 1), (20, .62, .034, 2), (-30, .66, .032, 1)): q, n = D2.at(a, v, .0); coral(o.chest, q[0], n[0] + A([.12, .45, 0]), l, *((Co, Co2), ("#a8743a", "#cdb488"), ("#7d4454", "#b8909a"))[cc], bone=SH, depth=2 if v > .2 else 3, w=.0100 if v < .2 else .0080)
        for a, v, z in ((40, .80, .010), (-55, .84, .009), (100, .72, .008), (-110, .76, .009), (0, .92, .008)): q, n = D2.at(a, v, .002); barnacle(o.chest, q[0], n[0], z, SH)
        o.shingle(o.chest, o.A, [.26, .40, .54], 40, -100, 100, .070, .020, "#9a8f7c", "#a8705c", off=.014, flare=.018, kind="bone", bone=SH)
    o.one_side(o.chest, reef, -1)
    o.gloves("#3c2a1c", cuff=S, tc=T, v0=1.40, cuffkind="cloth", pat="none", flare=.022, plates=Wd)
    with both(o.hands, {"elbow_*": 1.}):
        for v in (1.50, 1.62, 1.74): o.hands.tube([tuple(o.A.at(a, v + .03 * np.sin(np.radians(a)), .016)[0][0]) + (.0032,) for a in range(-180, 181, 20)], 5, 30, col="#8a7650", kind="cloth", bone={"elbow_*": 1.})
    o.trousers("#274448", kind="cloth", loose=.010, stripe=Br); 
    with both(o.legs):
        for i in range(4): o.legs.panel(o.G, [(-40, .28 + .12 * i, 1), (46, .28 + .12 * i, 1), (50, .39 + .12 * i, 1), (-44, .39 + .12 * i, 1)], off=.013 + .001 * (i % 2), thick=.0045, res=.022, col=Wd if i != 1 else T, col2=Wd2 if i != 1 else None, tc="#3c2a1c", tw=.002, tm=0, kind="cloth")
        for a in (-24, 28): o.legs.line(o.G, [(a, .26), (a, .50), (a, .76)], off=.022, r=.0048, col="#9a8a68", kind="bone")
    o.boots("#46301f", top=1.10, tc=Br, cuff=S, sole="#2a1a12", strap="#8a7650", plate=None, toe=Br)
    with both(o.feet):
        for a, v, z in ((60, 1.80, .009), (80, 1.72, .007), (48, 1.70, .006), (100, 1.84, .007), (-70, 1.82, .008)): q, n = o.G.at(a, v, .010); barnacle(o.feet, q[0], n[0], z)


# --- people who don't fight ---------------------------------------------------
# Worn through CharacterLook.set_garb(); wool ("cloth" with some colour in it) is dyed per person.
LINEN, WOOL, HIDE = "#e6dcc6", "#7a4a36", "#b08455"


def folk(o):
    """Everybody's trousers and work boots."""
    o.trousers("#8d806b", v1=1.33, loose=.012, kind="cloth"); o.boots("#8f6b49", top=1.26, sole="#4a3322", kind="leather", cuff="#a98259")


RUCK = lambda a, v: .0048 * np.maximum(creases(a, v * 8.5 + .4 * np.sin(np.radians(a) * 3), .6), 0) * np.exp(-((v - .33) / .13) ** 2)      # cloth gathers above the belt


def sark(o, col=LINEN, **kw):
    """A plain shirt, full in the sleeve, turned back at the wrist."""
    o.shirt(col, v0=.02, kind="cloth"); o.sleeves(col, v1=1.99, puff=.007, cuff=.004, off=.0095 if o.girl else .0075, fold=.0056, kind="cloth", **kw)
    with both(o.chest): o.chest.wrap(o.A, 1.80, 1.985, off=lambda a, v: .0150 + .002 * np.sin(np.radians(a) * 5), nu=16, nv=3, col=col, kind="cloth", back=True)
    o.chest.wrap(o.c.collar(low=.915, h=.040, lean=.55), -.35, 1.0, 16, 344, off=.002, nu=28, nv=5, col=col, kind="cloth", back=True, edges="bs", bone={"chest": .7, "neck": .3})


def folk_smith(o):
    """Shirt sleeves and a long leather apron on crossed straps."""
    sark(o); H2 = "#d0a56e"
    o.chest.panel(o.T, [(0, .80, 1), (26, .80, 1), (34, .62), (52, .40), (62, .22, 1), (0, .16, 1)], sym=True, off=.013, bulge=.004, col=HIDE, tc=H2, tw=.006, tm=0, kind="leather", back=True)
    S = o.c.skirt(top=.19, length=.52, flare=.05, off=.020)
    o.chest.wrap(S, 0, lambda a: 1 - .12 * (np.abs(a) / 62) ** 4, -62, 62, off=lambda a, v: .003 + .008 * ss(0, .8, v), nu=22, nv=14, edges="bs", col=HIDE, tc=H2, tw=.007, tm=0, kind="leather", back=True, bone=o.SK)
    with both(o.chest):
        o.chest.panel(o.T, [(21, .77, 1), (27, .77, 1), (40, .95, 1), (33, .96, 1)], off=.0125, col=HIDE, kind="leather", res=.010)
        o.chest.line(o.T, [(36, .955), (90, .985), (140, .93), (180, .70), (222, .24)], off=.013, r=.0075, col=HIDE, kind="leather")
    o.belt(HIDE, v=.20, w=.026, buckle="#8d8a86", off=.024); o.chest.panel(S, [(16, .10, 1), (44, .10, 1), (42, .36, 1), (18, .36, 1)], off=.016, col="#96693f", tc=H2, tw=.004, tm=0, kind="leather", bone=o.SK)
    o.slope()


def folk_vest(o):
    """Shirt, a wool waistcoat with horn buttons, a sash and a knotted neckerchief."""
    sark(o); T = "#c9a878"
    o.chest.wrap(o.T, .10, .93, 58, 302, off=lambda a, v: .0105 + .012 * ss(.55, .85, v) + RUCK(a, v), nu=36, nv=30, col=WOOL, kind="cloth", edges="b", tc=T, tw=.004, tm=0)
    with both(o.chest): o.chest.panel(o.T, [(2, .60, 1), (30, .95, 1), (64, .95), (72, .74), (78, .54), (70, .12, 1), (16, .04, 1), (2, .12, 1)], off=.0115, col=WOOL, tc=T, tw=.004, tm=0, kind="cloth")
    o.chest.studs(o.T, [(0, v) for v in (.22, .32, .42, .52)], off=.016, r=.0058, col="#e6d6b4")
    o.coat(WOOL, length=.17, a0=10, flare=.05, off=.014, kind="cloth", tc=T, tw=.004, tm=0, hem=lambda a: 1 + 0 * a)
    o.belt("#b48a3c", v=.19, w=.048, tilt=.02, buckle=None, off=.019, kind="cloth")
    K = "#a2412f"; o.chest.wrap(o.c.collar(low=.890, h=.046, lean=.20, r0=.074, rz=.070), -.2, 1.05, off=lambda a, v: .003 + .013 * np.sin(np.pi * np.clip((v + .2) / 1.25, 0, 1)) + .0035 * np.sin(v * 11 + 3 * np.sin(np.radians(a))), nu=32, nv=12, col=K, kind="cloth", back=True, bone={"chest": .75, "neck": .25})
    q = o.T.at(0, .86, .026)[0][0]
    for x in (-1, 1): o.chest.blade([tuple(q) + (.009, .008), tuple(q + [x * .022, -.045, .010]) + (.017, .004), tuple(q + [x * .030, -.095, .006]) + (.003, .002)], (0, .1, 1), n=8, col=K, kind="cloth")
    o.slope()


def folk_gown(o):
    """A long wool gown, a linen apron and a shawl knotted over the breast."""
    A1, SHL = "#e9dfc8", "#b9925a"
    o.shirt(WOOL, kind="cloth"); o.sleeves(WOOL, v1=1.99, off=.0095 if o.girl else .0075, puff=.008, cuff=.012, fold=.0050, kind="cloth", tc=A1, tw=.010, tm=0)
    o.coat(WOOL, length=.84 if o.girl else .60, a0=0, flare=.17 if o.girl else .11, split=False, folds=12, amp=.013, kind="cloth", hem=lambda a: 1 + 0 * a, edges="b", tc=A1, tw=.008, tm=0)
    S = o.c.skirt(top=.20, length=.60 if o.girl else .44, flare=.13 if o.girl else .08, off=.030, folds=12, amp=.010)
    o.chest.wrap(S, 0, lambda a: 1 - .10 * (np.abs(a) / 40) ** 4, -40, 40, off=.006, nu=16, nv=14, edges="bs", col=A1, tc="#cbbb98", tw=.006, tm=0, kind="cloth", back=True, bone=o.SK)
    o.belt(A1, v=.20, w=.026, buckle=None, off=.022, kind="cloth")
    def f(P):
        H = o.H; v = (P[:, 1] - H.hip) / o.c.L; t = (P - H.sh) @ H.down / H.d["upper"]; x = np.abs(P[:, 0]); front = P[:, 2] > 0
        low = np.where(front, .56 + 1.5 * x, .40 + 1.6 * x); high = np.where(front, .985 - .9 * np.clip(.055 - x, 0, 1), 1.0)
        return ss(low, low + .03, v) * ss(high + .012, high - .012, v) * ss(.42, .36, t)
    P, N, I = o.c.shell(("chest", "shoulder", "spine", "neck"), f, grow=.0175, h=.012)
    with both(o.chest): o.chest.add(P, N, I, SHL, uv=np.stack([P[:, 0], P[:, 1] + P[:, 2] * .7], 1), kind="cloth", pat="quilt")
    # a band of the gown's own wool round the neck: the shawl and bodice end in cut triangles there
    o.chest.wrap(o.c.collar(low=.955, h=.044, lean=.22, r0=.071, rz=.064), -.45, 1.0, off=.003, nu=32, nv=6, col=WOOL, kind="cloth", back=True, edges="t", tc=A1, tw=.005, tm=0, bone={"chest": .7, "neck": .3})
    q = o.T.at(0, .60, .030)[0][0]; o.chest.ball(q, .016, col=SHL, kind="cloth") if hasattr(o.chest, "ball") else o.chest.gem(q, (0, 0, 1), r=.014, col="#d8c08a", setting="#b08a4a")
    for x in (-1, 1): o.chest.blade([tuple(q) + (.010, .008), tuple(q + [x * .024, -.06, .008]) + (.022, .004), tuple(q + [x * .036, -.13, .004]) + (.004, .002)], (0, .1, 1), n=8, col=SHL, kind="cloth")
    o.slope()


def folk_coat(o):
    """A trader's long plain coat over shirt and waistcoat, purse on the belt."""
    T, V = "#d2b98c", "#c2a56a"
    o.shirt(LINEN, kind="cloth"); o.sleeves(WOOL, v1=1.99, off=.0095 if o.girl else .0075, puff=.004, cuff=.014, fold=.0050, kind="cloth", tc=T, tw=.008, tm=0)
    o.chest.panel(o.T, [(0, .80, 1), (30, .92, 1), (44, .60), (40, .14, 1), (0, .10, 1)], sym=True, off=.0085, col=V, kind="cloth"); o.chest.studs(o.T, [(0, v) for v in (.26, .36, .46, .56, .66)], off=.013, r=.0052, col="#7b5a34")
    o.chest.wrap(o.T, .12, .96, 34, 326, off=lambda a, v: .0140 + RUCK(a, v), nu=36, nv=30, col=WOOL, kind="cloth", edges="s", tc=T, tw=.005, tm=0)
    o.coat(WOOL, length=.72, a0=32, flare=.10, kind="cloth", tc=T, tw=.005, tm=0, hem=lambda a: .96 + .04 * point(a, 150, 90)); o.collar(WOOL, h=.055, gap=30, lean=.6, tc=T, kind="cloth", back=.3)
    o.belt("#5b3f28", v=.20, w=.030, buckle="#c49a4c", off=.020)
    S = o.c.skirt(top=.18, length=.30, flare=.06, off=.034); o.chest.panel(S, [(-62, .06, 1), (-36, .06, 1), (-34, .42), (-49, .52), (-64, .42)], off=.010, bulge=.012, col="#96693f", tc="#c49a4c", tw=.003, kind="leather", bone=o.SK)
    o.slope()


SETS = {f.__name__: f for f in (folk, folk_smith, folk_vest, folk_gown, folk_coat, garb_shadow, garb_apothecary, garb_life, garb_metal, garb_water, garb_dragon, traveler, outrider, wallwarden, voidweave, thornbark, argent_bastion, tidescale, wyrmscale, sunforged,
                                pilgrim, crowfoot, gravewatch, bogiron, listener, tollkeeper, stormcrag, hollow_choir, hushweave, wakeglass, reefbound)}


def make(cut, name): o = Outfit(cut); SETS[name](o); return o.pieces()
