"""The designs: what each class wears at the start (garb_*) and every armour set
in ItemCatalog.ARMOR_SETS. One function per outfit, filling the five slots.
Slim cuts, long coats, high collars, pointed plates with gilded edges; every set
has its own silhouette. Bake: bash tools/sculpt/bake_people.sh <name>."""
from garments import *

SILVER = "#cdd6e6"




# --- what each class owns at the start ------------------------------------------------

def garb_shadow(o):
    """Voidborn: a long black duelling coat lined in violet, buckled asymmetrically; ink hair over one eye."""
    K, V, M = "#322a52", "#8a5ad8", "#9c8fc4"
    o.mane("#2c2148", "#7a58c0", sides=.07 if o.girl else .02, back=.34 if o.girl else .07, fringe=1.1, part=26, fall=.12 if o.girl else 0)
    for a, l in ((-34, .115), (-20, .10)): o.lock(10, .93, a, .78, tip=(-.018, -l, .004), w=.017, col="#2c2148", col2="#7a58c0", lift=.016, off=.014)
    o.shirt("#211b36", pat="quilt", kind="leather"); o.sleeves(K, v1=1.9, puff=.006, kind="cloth")
    o.chest.panel(o.T, [(-6, .94, 1), (20, .95, 1), (48, .88), (74, .66), (80, .46), (70, .22, 1), (26, .17, 1), (6, .34), (-16, .58), (-22, .80)], off=.009, col=K, tc=M, tw=.004, kind="cloth")
    o.chest.wrap(o.T, .16, .95, 70, 322, off=.0095 if o.girl else .0075, nu=26, nv=9, col=K, kind="cloth", edges="")
    o.chest.panel(o.T, [(-38, .94, 1), (-60, .84), (-76, .62), (-78, .40), (-60, .22, 1), (-26, .20, 1), (-32, .50), (-42, .72)], off=.009, col=K, tc=M, tw=.004, kind="cloth")
    for v, x in ((.40, -8), (.52, -16), (.64, -22)):
        o.chest.wrap(o.T, lambda a, v=v: v - .016 + a * .0006, lambda a, v=v: v + .016 + a * .0006, x - 24, x + 26, off=.0135, nu=10, nv=2, col="#4a3f6a", kind="leather"); o.chest.buckle(o.T, x, v + x * .0006, off=.017, w=.017, h=.020, col="#cfc6e6")
    o.coat(K, length=.80, a0=26, flare=.15, tc=V, tw=.008, kind="cloth", hem=lambda a: .70 + .30 * peaks(a, 46, 10) * ss(30, 120, np.abs(a)) + .05)
    C = o.collar(K, h=.125, gap=34, lean=.42, back=.15, tc=V, kind="cloth", peak=.22, low=.90); o.belt("#3a2f4e", tilt=.03, v=.20, buckle="#cfc6e6"); o.belt("#3a2f4e", tilt=-.05, v=.13, w=.018, buckle=None)
    o.chest.gem_on(o.T, -4, .90, off=.016, r=.010, col="#a45cff", setting="#cfc6e6", glow=1.)
    o.pauldron("#443a68", M, r=(.058, .056, .050), n=2, side=-1, tip=.42, pat="none"); o.gloves("#261f3c", cuff=K, tc=V, cuffkind="cloth", v0=1.48)
    o.trousers("#241e3a", kind="leather")
    with both(o.legs): o.legs.wrap(o.G, .46, .51, off=.006, nu=16, nv=2, col="#4a3f6a", kind="leather"); o.legs.buckle(o.G, 60, .485, off=.010, col="#cfc6e6")
    o.boots("#2c2148", top=1.02, tc=V, strap="#4a3f6a", dip=.14)


def garb_life(o):
    """Verdant: a leaf-cut tunic over moss-dyed linen, bark bracers, a laurel and green-gold hair."""
    L, D, T = "#5d9a3a", "#2f5a2c", "#7f8757"   # T: moss-dyed linen (pale linen read as bare skin)
    o.mane("#3f5a26", "#c0c85a", sides=.05, back=.05 if not o.girl else .12, fringe=.8, part=-18, w=.021, lift=.012, seed=5)
    if o.girl: o.tail(o.hd(0, -.05, -.095), [(.02, -.10, -.03), (.05, -.22, .01), (.07, -.34, .04)], n=5, w=.018, spread=.012, col="#3f5a26", col2="#c0c85a", sway=.12)
    with both(o.head):
        for i in range(7): a = 24 + i * 19; q, n = o.Hd.at(a, .80 - .03 * i, .020); o.head.blade([tuple(q[0]) + (.003, .002), tuple(q[0] + n[0] * .012 + A([.0, .016, -.010])) + (.010, .003), tuple(q[0] + n[0] * .022 + A([0, .036, -.026])) + (.0008, .0006)], n[0], n=7, col=D, col2="#a8cc4a", kind="satin")
        o.head.tube([o.hd(.060, .075, -.005) + (.006,), o.hd(.082, .115, -.020) + (.005,), o.hd(.086, .150, -.048) + (.0035,), o.hd(.100, .178, -.052) + (.001,)], 6, 12, col="#6b4a2c", col2="#c0a062", kind="bone")
        o.head.tube([o.hd(.084, .128, -.030) + (.0035,), o.hd(.104, .142, -.020) + (.0026,), o.hd(.116, .160, -.022) + (.001,)], 5, 8, col="#8a6a3c", col2="#c0a062", kind="bone")
    o.shirt(T, kind="cloth"); o.sleeves(T, v1=1.5, puff=.014, cuff=.006, kind="cloth", tc=D, tw=.006)
    o.breast(L, GOLD, low=.12, high=.82, kind="satin", pat="none", ridge=.004, waist=.30)
    with both(o.chest):
        for v in (.30, .42, .54, .66): o.chest.line(o.T, [(1, v - .05), (22, v + .02), (44, v + .07)], off=.0165, r=.0016, r1=.0006, col=GOLD, kind="metal")
    o.chest.line(o.T, [(0, .16), (0, .44), (0, .74)], off=.0185, r=.0022, col=GOLD, kind="metal")
    S = o.c.skirt(top=.17, length=.40, flare=.10, off=.013); SS = o.SK
    for k, (ln, c, c2) in enumerate(((.36, "#24462a", "#3f7030"), (.27, D, L), (.17, "#467a30", "#a8cc4a"))):
        S = o.c.skirt(top=.17, length=ln, flare=.09 + .02 * k, off=.013 + .004 * k, back=.2); m = 11
        for i in range(m):
            a = (i + (k % 2) * .5) * 360 / m + 16; o.chest.panel(S, [(a - 13, 0, 1), (a + 13, 0, 1), (a + 17, .45), (a + 9, .78), (a, 1., 1), (a - 9, .78), (a - 17, .45)], off=.002, ridge=0, res=.03, thick=.002, col=c, col2=c2, kind="satin", tc=GOLD if k == 2 else None, tw=.0028 if k == 2 else 0, back=True, bone=SS, sway=.16)
    o.belt("#6b4a2c", v=.185, w=.026, off=.028, buckle=None, pat="bark", kind="bone"); o.chest.gem_on(o.T, 0, .185, off=.034, r=.011, col="#b8ff6a", setting=GOLD)
    with both(o.chest, SH): o.shingle(o.chest, o.A, [.0, .10, .20], 34, -95, 95, .075, .020, D, "#8fbf44", off=.014, flare=.018, kind="satin", bone=SH)
    o.shingle(o.chest, o.c.collar(low=.92, h=.07, lean=.7, back=.5), [0., -.001], 24, 40, 320, -.085, .019, D, "#a8cc4a", off=.002, flare=.006, kind="satin", bone={"chest": .8, "neck": .2})
    o.gloves("#8a6a44", cuff="#6b4a2c", tc="#a8cc4a", pat="bark", cuffkind="bone", v0=1.36, point_=.26)
    o.trousers("#4a4a2c", kind="cloth"); o.boots("#6b4a30", top=1.2, tc=GOLD, cuff=D, kind="leather", sole="#3a2618")


def garb_apothecary(o):
    """Lily: long honey hair with side locks, a thick braid over one shoulder and daisies in it; an open-necked
    linen blouse with puffed sleeves, a laced moss-green bodice, a full lavender skirt over a petticoat, an apron."""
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
    o.coat("#fff8ea", length=.70, flare=.17, folds=18, amp=.012, hem=lambda a: 1 + .012 * np.cos(np.radians(a) * 36), tc="#ffffff", tw=.010, off=.010, **K)
    Z = o.coat(W, length=.62, flare=.19, folds=12, amp=.014, hem=lambda a: 1 + 0 * a, tc="#e9dcf6", tw=.012, **K)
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
    """Argent: an ivory officer's coat over navy, one silver pauldron, swept silver hair."""
    W, N = "#e8e4ee", "#27345f"
    o.mane("#a9b3ca", "#e8eef8", sides=.03, back=.30 if o.girl else .03, fringe=.75, part=18, lift=.010, fall=.1 if o.girl else 0)
    o.shirt(N, kind="cloth", pat="brocade", tc="#4a5c96"); o.sleeves(W, v1=1.9, puff=.004, kind="cloth", tc=GOLD, tw=.006)
    o.chest.panel(o.T, [(0, .93, 1), (24, .95), (50, .86), (74, .66), (80, .48), (66, .30), (40, .20, 1), (8, .16, 1), (-10, .30), (-20, .56), (-26, .80), (-18, .93, 1)], off=.008, col=W, tc=GOLD, tw=.006, kind="cloth")
    o.chest.wrap(o.T, .16, .95, 72, 300, off=.007, nu=24, nv=9, col=W, kind="cloth", edges="")
    o.chest.panel(o.T, [(-24, .80, 1), (-30, .93), (-52, .86), (-74, .66), (-80, .48), (-66, .30), (-40, .20, 1), (-12, .30), (-20, .56)], off=.007, col=W, tc=GOLD, tw=.004, kind="cloth")
    o.chest.studs(o.T, [(x, v) for v in (.34, .46, .58, .70) for x in (12, 34)], off=.012, r=.0055, col=GOLD)
    o.coat(W, length=.62, a0=34, tc=GOLD, kind="cloth", flare=.09, back=.1, hem=lambda a: .62 + .38 * ss(40, 170, np.abs(a)))
    o.collar(N, h=.092, gap=20, tc=GOLD, kind="cloth"); o.belt("#3a2a2a", tilt=.01, gem="#7fd0ff")
    o.pauldron(SILVER, GOLD, n=3, side=-1, gem="#7fd0ff"); o.pauldron(SILVER, GOLD, n=1, side=1, r=(.054, .052, .044), tip=.4)
    o.chest.tube([tuple(o.H.sh * [-1, 1, 1] + [.02, .035, .045]) + (.0028,), tuple(o.T.at(-30, .70, .02)[0][0]) + (.0028,), tuple(o.T.at(-4, .84, .016)[0][0]) + (.0028,)], 5, 14, col=GOLD, kind="metal")
    o.gloves("#f1eef4", cuff=SILVER, tc=GOLD, pat="filigree", v0=1.42)
    o.trousers(N, stripe=GOLD, kind="cloth")
    o.boots("#20263f", tc=GOLD, plate=SILVER, ptc=GOLD, top=1.14)


def garb_water(o):
    """Tidebound: layered sea-silk over a pearl-buttoned bodice, shell shoulder, a high falling tail of hair."""
    P, T, A1 = "#e4f2f4", "#2a7f96", "#7fd3dc"
    o.mane("#4fa3b4", "#d8f6f6", sides=.10 if o.girl else .05, back=.02, fringe=.95, part=-24, w=.017, lift=.010, seed=8)
    o.tail(o.hd(0, .075, -.085), [(0, .030, -.055), (.01, -.07, -.105), (.0, -.22, -.10), (.02, -.40 if o.girl else -.28, -.07)], n=7, w=.022, spread=.018, col="#4fa3b4", col2="#d8f6f6", sway=.22)
    o.head.gem(o.hd(0, .085, -.100), (0, .4, -1), r=.013, col="#8ff0ff", setting=SILVER)
    o.shirt(T, kind="satin"); o.sleeves(P, v1=1.2, puff=.010, cuff=.030, kind="satin", tc=A1, tw=.008)
    with both(o.chest): o.chest.wrap(o.A, 1.12, lambda a: 1.62 + .34 * point(a, 180, 110), off=lambda a, v: .012 + .050 * ss(1.1, 1.8, v) * (1.2 - .9 * np.cos(np.radians(a))), nu=18, nv=8, col=P, col2=A1, kind="satin", tc=SILVER, tw=.005, back=True, edges="b", bone={"elbow_*": 1.})
    o.breast(T, SILVER, low=.12, high=.86, kind="satin", pat="wave", ridge=0., waist=.30, tw=.005); o.chest.studs(o.T, [(0, v) for v in (.28, .38, .48, .58, .68)], off=.016, r=.0048, col="#f6f4ee")
    o.coat(P, col2=A1, gp=2.2, length=.84, a0=16, flare=.17, split=False, folds=13, amp=.012, kind="satin", tc=SILVER, tw=.006, hem=lambda a: .60 + .40 * ss(20, 170, np.abs((a + 180) % 360 - 180)))
    o.coat(T, length=.46, a0=40, flare=.13, split=False, folds=11, amp=.010, off=.020, kind="satin", tc=A1, tw=.005, hem=lambda a: .74 + .2 * peaks(a, 40))
    o.collar(T, h=.08, gap=30, lean=.5, tc=SILVER, kind="satin", pat="wave"); o.belt(SILVER, v=.20, w=.020, off=.026, kind="metal", buckle=None, gem="#8ff0ff", tc=None)
    def shell():
        for i in range(7): t = np.radians(-70 + i * 23); c = o.H.sh + A([.0, .030, 0]); e = A([np.cos(t) * .105 * .8 + .02, .010 - .055 * np.cos(t), np.sin(t) * .095]); o.chest.blade([tuple(c) + (.004, .004), tuple(c + e * .55 + [0, .030, 0]) + (.020, .008), tuple(c + e) + (.015, .004), tuple(c + e * 1.1 - [0, .01, 0]) + (.002, .001)], (.5, 1, 0), n=9, col="#f2dfe0", col2="#8ad8de", kind="gem", glow=.02, bone=SH)
    o.one_side(o.chest, shell, 1)
    o.gloves("#d8ecee", cuff=T, tc=SILVER, pat="wave", v0=1.55, cuffkind="satin"); o.trousers("#1d4c60", kind="cloth", pat="wave", tc="#2a7f96", tm=0)
    o.boots("#e0eef0", top=1.30, tc=SILVER, sole="#2a7f96", pat="none", toe=SILVER)


def garb_dragon(o):
    """Wyrmkin: crimson war coat, horns, a burning mane, scale at the throat and hips."""
    R, K = "#a3202a", "#2a1518"
    o.mane("#5a0f14", "#ff6a2a", sides=.05, back=.10 if not o.girl else .26, fringe=.85, part=10, w=.021, lift=.016, spike=.030, seed=11, fall=.08 if o.girl else 0)
    o.horns([(.052, .066, .012, .015), (.082, .104, -.012, .0135), (.096, .140, -.058, .010), (.088, .176, -.092, .006), (.070, .208, -.098, .0012)], "#2a1a18", "#e0a860")
    o.shirt(K, kind="leather", pat="scale", tc="#7a2a20", tm=0); o.sleeves(K, v1=1.9, kind="leather", pat="scale", tc="#7a2a20", tw=.0)
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 6, .18, 1), (sg * 10, .50), (sg * 26, .78), (sg * 34, .95, 1), (sg * 58, .88), (sg * 76, .64), (sg * 80, .42), (sg * 66, .20, 1)], off=.009, col=R, tc=GOLD, tw=.006, kind="cloth", pat="brocade")
    o.chest.wrap(o.T, .16, .94, 72, 288, off=.008, nu=24, nv=9, col=R, kind="cloth", edges="")
    for v in (.34, .46, .58): o.chest.line(o.T, [(-9 - 22 * (v - .3), v), (0, v - .03), (9 + 22 * (v - .3), v)], off=.015, r=.0022, col=GOLD, kind="metal")
    o.coat(R, length=.78, a0=24, flare=.17, tc=GOLD, tw=.008, kind="cloth", pat="brocade", hem=lambda a: .66 + .34 * peaks(a, 40, 14))
    o.collar(R, h=.115, gap=40, lean=.45, tc=GOLD, kind="cloth", peak=.3, pat="none"); o.belt(K, v=.20, w=.036, gem="#ff7a2a", tc=GOLD, tilt=.015)
    o.shingle(o.chest, o.c.skirt(top=.16, length=.2, flare=.05, off=.020), [.0, .30], 26, 60, 300, .10, .022, "#4a1416", "#c8402a", off=.004, flare=.010, kind="metal", bone=o.SK)
    with both(o.chest, SH): o.shingle(o.chest, o.A, [-.04, .08, .20, .32], 38, -90, 90, .070, .021, "#4a1416", "#d8502e", off=.010, flare=.020, kind="metal", bone=SH, tc=GOLD)
    o.gloves(K, cuff="#4a1416", tc=GOLD, pat="scale", v0=1.36, plates="#3a1c1c"); o.trousers("#221416", kind="leather"); o.knee("#4a1416", GOLD, r=.044)
    o.boots("#2a1518", top=1.16, tc=GOLD, plate="#5a1a1c", ptc=GOLD, pat="scale", toe=GOLD)


# --- the armour sets -------------------------------------------------------------------

def traveler(o):
    """Climbing clothes: a hood with a long liripipe, crossed straps, rolled cuffs, one leather shoulder."""
    L, C, D = "#7a4f30", "#8a6f4e", "#4a3020"
    o.hood("#6a5038", open_=46, peak=.055, tc="#c9a86a", pat="quilt", kind="cloth")
    o.head.blade([o.hd(0, .085, -.125) + (.030, .022), o.hd(.004, .03, -.185) + (.022, .016), o.hd(.012, -.07, -.195) + (.015, .010), o.hd(.02, -.17, -.17) + (.002, .002)], (0, .3, -1), n=14, col="#6a5038", col2="#4d3928", kind="cloth", sway=np.tile(.2 * np.linspace(0, 1, 14) ** 2, 8))
    o.shirt("#d8c8a4", kind="cloth"); o.sleeves("#d8c8a4", v1=1.5, puff=.012, kind="cloth"); o.breast(L, "#c9a86a", low=.14, high=.80, kind="leather", pat="none", tm=0, ridge=0., tw=.004)
    with both(o.chest): o.chest.line(o.T, [(6, .24), (7, .44), (8, .72)], off=.014, r=.0012, col="#e8d8b0", kind="cloth")
    for v in (.28, .38, .48, .58, .68): o.chest.line(o.T, [(-7, v), (7, v + .05)], off=.0145, r=.0016, col="#e8d8b0"); o.chest.line(o.T, [(7, v), (-7, v + .05)], off=.015, r=.0016, col="#e8d8b0")
    for sg, off in ((1, .016), (-1, .019)): o.chest.panel(o.T, [(sg * -56, .86, 1), (sg * -48, .90, 1), (sg * 12, .46), (sg * 62, .20, 1), (sg * 66, .13, 1), (sg * 6, .40)], off=off, col=D, kind="leather", res=.02)
    o.chest.buckle(o.T, 0, .50, off=.025, w=.026, h=.026, col="#c9a86a")
    o.chest.wrap(o.c.collar(low=.89, h=.075, lean=.55, r0=.074, rz=.070), -.2, 1.05, off=lambda a, v: .010 + .010 * np.sin(v * 9 + np.radians(a)), nu=26, nv=8, col="#9a3a2c", kind="cloth", back=True, bone={"chest": .8, "neck": .2})
    o.chest.blade([tuple(o.T.at(-24, .88, .03)[0][0]) + (.020, .008), tuple(o.T.at(-22, .70, .026)[0][0]) + (.026, .006), tuple(o.T.at(-24, .52, .022)[0][0]) + (.024, .004), tuple(o.T.at(-25, .50, .022)[0][0]) + (.018, .003)], (0, 0, 1), col="#9a3a2c", kind="cloth")
    o.coat(L, length=.42, a0=30, flare=.10, kind="leather", tc="#c9a86a", tw=.004, tm=0); o.belt(D, v=.20, w=.034, buckle="#c9a86a"); o.belt(D, v=.12, w=.020, tilt=-.06, buckle=None); o.pouch(64); o.pouch(-70, .12)
    o.pauldron(L, "#c9a86a", n=2, side=1, kind="leather", pat="none", r=(.060, .060, .052))
    o.gloves(L, cuff=D, tc="#c9a86a", pat="quilt", cuffkind="leather", v0=1.45); o.trousers("#5c5440", loose=.010, kind="cloth"); o.boots("#5a3a24", top=1.22, cuff="#a08860", strap=D, sole="#2c1c12")


def outrider(o):
    """Scouts: silvered mail to the hip, a long split riding coat, a feathered sallet with a nasal."""
    L, M, F = "#6b4630", "#98a2b4", "#3f5a5c"
    Hm = o.Hm; o.head.wrap(Hm, lambda a: .62 - .50 * ss(50, 150, np.abs((a + 180) % 360 - 180)), .985, off=lambda a, v: .014 + .020 * ss(.45, .1, v), nu=32, nv=10, col=M, tc="#c08a4a", tw=.006, kind="metal", edges="t", back=True, pat="hammer")
    o.close(Hm, .985, .014, col=M, kind="metal", pat="hammer")
    o.m = (.018, .010, 30); o.head.panel(Hm, [(0, .84, 1), (7, .70), (5, .50), (6, .36), (0, .30, 1)], sym=True, off=.018, ridge=.008, rw=12, col=M, tc="#c08a4a", tw=.003, kind="metal", res=.01); [o.head.line(Hm, q, off=.018, r=.0045, col="#c08a4a", kind="metal") for q in ([(0, .76), (0, .88), (0, .985)], [(180, .985), (180, .80), (180, .55)])]
    o.head.wrap(Hm, -.30, lambda a: .40 + 0 * a, 62, 298, off=.010, nu=24, nv=6, col="#7a8496", pat="mail", kind="metal", back=True)
    with both(o.head): o.head.gem(tuple(Hm.at(84, .60, .022)[0][0]), (1, .1, .2), r=.012, col="#c08a4a", glow=0., setting="#6b4630")
    for i in range(3): o.head.blade([o.hd(-.086, .030 + i * .010, -.01) + (.004, .002), o.hd(-.108 - i * .008, .105 + i * .012, -.07 - i * .02) + (.014, .003), o.hd(-.104 - i * .010, .150 + i * .022, -.17 - i * .03) + (.010, .002), o.hd(-.09, .15 + i * .02, -.21 - i * .03) + (.001, .001)], (-1, .2, 0), col=F, col2="#c8d8d0", kind="hair", sway=np.tile(.15 * np.linspace(0, 1, 13) ** 2, 8))
    o.shirt(M, kind="metal", pat="mail", v0=-.18); o.sleeves(M, v1=1.35, kind="metal", pat="mail", tc="#c08a4a", tw=.004); o.chest.wrap(o.c.skirt(top=.18, length=.24, flare=.03, off=.008), 0, lambda a: .78 + .22 * peaks(a, 30), off=0, nu=48, nv=5, col=M, pat="mail", kind="metal", back=True, bone=o.SK)
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 22, .18, 1), (sg * 20, .50), (sg * 28, .80), (sg * 40, .95, 1), (sg * 62, .86), (sg * 78, .62), (sg * 80, .40), (sg * 70, .18, 1)], off=.011, col=L, tc="#c08a4a", tw=.005, kind="leather", pat="none")
    o.chest.wrap(o.T, .16, .94, 74, 286, off=lambda a, v: .010 + .012 * ss(.55, .75, v), nu=24, nv=9, col=L, kind="leather", edges=""); o.coat(L, length=.80, a0=30, flare=.17, tc="#c08a4a", tw=.006, kind="leather", hem=lambda a: .88 + .12 * point(a, 178, 70))
    o.collar(L, h=.10, gap=38, lean=.40, tc="#c08a4a", kind="leather", peak=.2); o.belt("#3a261a", v=.20, w=.034, buckle="#c08a4a"); o.belt("#3a261a", v=.12, w=.018, tilt=.06, buckle=None); o.pouch(-64, .11, "#4a2e1c", "#c08a4a")
    o.pauldron("#5a3826", "#c08a4a", n=4, kind="leather", pat="none", drop=.12, r=(.060, .058, .050)); o.gloves("#5a3826", cuff=L, tc="#c08a4a", cuffkind="leather", v0=1.34, pat="quilt", plates=M)
    o.trousers("#453a38", kind="leather"); o.cuisse("#5a3826", "#c08a4a", kind="leather", pat="quilt"); o.boots("#4a3020", top=1.05, tc="#c08a4a", strap="#2c1c14", dip=.16)


def wallwarden(o):
    """The gate wardens: slim gilded plate, crimson sash and half cape, a plumed, visored helm."""
    R, S, Hm, h = "#8e1f2c", "#a9b3c8", o.Hm, o.head
    h.wrap(Hm, lambda a: .50 - .50 * ss(60, 120, np.abs((a + 180) % 360 - 180)), .985, off=.010, nu=30, nv=10, col=S, tc=GOLD, tw=.005, kind="metal", edges="t", back=True)
    o.close(Hm, .985, .010, col=S, kind="metal")
    o.mask([(0, .88, 1), (30, .76), (80, .70, 1), (74, .46), (54, .16), (26, -.02), (0, -.10, 1)], S, pat="filigree", ridge=.018, rw=40)
    o.slit([(6, .54, 1), (30, .60), (54, .62, 1), (44, .54), (10, .47, 1)])
    for i in range(4): o.slit([(8 + i * 9, .32 + .01 * i, 1), (11 + i * 9, .33 + .01 * i, 1), (10 + i * 7, .14, 1), (8 + i * 7, .12, 1)])
    with both(h): h.blade([o.hd(.090, .012, .012) + (.016, .005), o.hd(.104, .055, -.030) + (.017, .004), o.hd(.108, .115, -.085) + (.001, .001)], (1, 0, .1), col=GOLD, kind="metal")
    h.line(Hm, [(0, .86), (0, .97)], off=.018, r=.005, col=GOLD, kind="metal")
    for i in range(9): q = i / 8; h.blade([o.hd(0, .130 - .02 * q, .02 - .05 * q) + (.008, .006), o.hd((i % 3 - 1) * .012, .195 - .05 * q, -.04 - .05 * q) + (.018, .010), o.hd((i % 3 - 1) * .02, .17 - .10 * q, -.14 - .03 * q) + (.016, .008), o.hd((i % 3 - 1) * .03, .05 - .16 * q, -.21) + (.001, .001)], (1, 0, 0), col="#a3202f", col2="#d94a4a", kind="hair", sway=np.tile(.22 * np.linspace(0, 1, 13) ** 2, 8))
    o.shirt("#3a3346", kind="metal", pat="mail", v0=-.18); o.sleeves("#3a3346", pat="mail", kind="metal")
    o.breast(S, GOLD); o.collar(S, h=.09, gap=14, tc=GOLD, kind="metal", pat="none", lean=.35); o.chest.gem_on(o.T, 0, .80, off=.020, r=.011, col="#ff4a4a", setting=GOLD)
    for i in (2, 1, 0): o.chest.wrap(o.T, lambda a, i=i: .30 - .085 * i, lambda a, i=i: .20 - .085 * i - .05 * point(a, 0, 60) - .03 * point(a, 180, 60), off=.0125 + .003 * i, nu=34, nv=3, col=S, tc=GOLD, tw=.004, kind="metal", edges="b")
    o.coat(R, length=.64, a0=58, tc=GOLD, tw=.007, kind="cloth", pat="brocade", top=.04, hem=lambda a: .72 + .28 * point(a, 120, 80)); o.tabard(R, GOLD, .42, pat="brocade")
    o.belt(R, v=.215, w=.05, buckle=None, kind="satin", off=.020, tilt=.02); o.chest.gem_on(o.T, 0, .215, off=.026, r=.013, col="#ff4a4a", setting=GOLD)
    o.pauldron(S, GOLD, n=4, r=(.074, .070, .068), side=1, gem="#ff4a4a"); o.pauldron(S, GOLD, n=2, side=-1)
    o.cape(R, tc=GOLD, kind="cloth", shift=-.07, width=.13, length=.86, hem=lambda a: 1 - .25 * ss(-60, 90, a), depth=.115, top=.93)
    o.gloves("#2c2533", cuff=S, tc=GOLD, pat="filigree", plates=S, knuckle="#ff4a4a"); o.elbow(S, GOLD)
    o.trousers("#2c2533", kind="cloth", pat="quilt"); o.cuisse(S, GOLD); o.knee(S, GOLD, gem="#ff4a4a", wing=1.)
    o.boots("#2c2533", tc=GOLD, plate=S, top=1.16)


def voidweave(o):
    """Obsidian shards sewn with violet light; a cowl crowned by splinters that do not quite touch it."""
    K, P, V, E = "#272238", "#1a1626", "#5a35a0", "#a45cff"
    o.hood(P, open_=44, peak=.070, tc=V, kind="cloth", off=.016)
    o.mask([(0, .70, 1), (26, .66), (50, .70, 1), (44, .44), (24, .18), (0, -.08, 1)], K, tc=V, ridge=.018, off=.008, rw=30); o.slit([(7, .56, 1), (36, .66, 1), (30, .54), (12, .48, 1)], col=E, glow=1.)
    for i, (x, y, f, l) in enumerate(((0, .16, -.02, .085), (.05, .145, -.03, .07), (-.05, .145, -.03, .07), (.092, .10, -.045, .06), (-.092, .10, -.045, .06))): o.head.blade([o.hd(x, y, f) + (.001, .001), o.hd(x * 1.12, y + l * .35, f - .012) + (.011, .007), o.hd(x * 1.35, y + l, f - .03) + (.0006, .0006)], (x * 4, .2, 1), n=7, col=K, col2=E, gp=3., glow=0., glow2=.7, kind="gem")
    o.shirt(P, kind="leather", pat="quilt"); o.sleeves(P, kind="leather", pat="quilt")
    for i, v in enumerate((.20, .36, .52)): 
        with both(o.chest): o.chest.panel(o.T, [(1, v + .02, 1), (34, v + .12), (74, v + .15, 1), (78, v + .28, 1), (40, v + .30), (1, v + .24, 1)], off=.009 + .002 * i, col=K, col2="#3d3458", kind="metal", tc=V, tw=.0035, res=.018, ridge=.004, rw=20)
    o.chest.panel(o.T, [(0, .74, 1), (26, .80), (50, .94, 1), (30, .97), (0, .92, 1)], sym=True, off=.014, col=K, kind="metal", tc=V, tw=.0035); o.chest.wrap(o.T, .20, .93, 78, 282, off=.008, nu=20, nv=8, col=K, kind="metal", tc=V, tw=.004)
    for q in ([(0, .22), (0, .40), (0, .72)], [(2, .40), (30, .50), (60, .53)], [(-2, .40), (-30, .50), (-60, .53)], [(180, .25), (180, .55), (180, .88)]): o.chest.line(o.T, q, off=.013, r=.0022, col=E, kind="glow", glow=.8)
    o.chest.gem_on(o.T, 0, .72, off=.022, r=.015, col=E, setting=V, glow=1.2, sides=6, long=1.6)
    o.coat(P, length=.84, a0=30, flare=.17, tc=V, tw=.006, kind="cloth", hem=lambda a: .52 + .48 * peaks(a, 34, 8)); o.coat(K, length=.34, a0=20, flare=.10, off=.020, tc=V, tw=.004, kind="metal", hem=lambda a: .50 + .5 * peaks(a, 30), sway=.1, nv=5)
    o.collar(K, h=.13, gap=44, lean=.55, tc=V, kind="metal", peak=.35, back=-.1); o.belt(P, v=.20, w=.022, buckle=None, off=.024, tc=V)
    def shards():
        for i, (u, z, l) in enumerate(((.02, .03, .10), (.035, -.01, .15), (.02, -.05, .11))): c = o.H.sh + A([u, .045, z]); o.chest.blade([tuple(c) + (.010, .006), tuple(c + A([.35, .55, -.1]) * l) + (.020, .009), tuple(c + A([.75, 1.0, -.35]) * l) + (.001, .001)], (.8, -.5, .4), col=K, col2=E, gp=4., kind="gem", glow=0., glow2=.5, bone=SH)
    with both(o.chest): shards()
    o.pauldron(K, V, n=3, r=(.062, .060, .054), tip=.5, pat="none"); o.gloves(P, cuff=K, tc=V, v0=1.30, point_=.34, plates=K, knuckle=E, pat="none"); o.elbow(K, V, spike=.06)
    o.trousers(P, kind="leather", pat="quilt"); o.cuisse(K, V, pat="none"); o.knee(K, V, gem=E); o.boots(P, top=1.10, tc=V, plate=K, ptc=V, sole="#120f1a")


def thornbark(o):
    """Living bark in long plates, a tall antler crown, moss at the throat, blossoms where it healed."""
    B, D, L, M, Y = "#7a5a3a", "#4a3422", "#5f9a3a", "#a8cc4a", "#b8ff6a"
    o.head.wrap(o.Hm, lambda a: .74 - .30 * ss(40, 120, np.abs((a + 180) % 360 - 180)), lambda a: .86 - .18 * ss(40, 160, np.abs((a + 180) % 360 - 180)) + .05 * peaks(a, 30), off=.027, nu=48, nv=3, col=B, tc=L, tw=.003, tm=0, kind="bone", pat="bark", back=True)
    o.horns([(.066, .070, .022, .012), (.098, .120, .010, .011), (.150, .170, -.015, .009), (.165, .235, -.030, .007), (.140, .300, -.030, .0016)], D, "#d8c08a", n=20)
    for a, b, c in (((.104, .128, .006), (.108, .170, .045), (.098, .205, .060)), ((.146, .166, -.012), (.196, .186, -.005), (.226, .222, .010)), ((.163, .225, -.028), (.200, .265, -.040), (.208, .305, -.035)), ((.120, .142, .0), (.135, .150, -.06), (.150, .175, -.095))): o.horns([a + (.007,), b + (.0045,), c + (.001,)], B, "#e8d8a8", n=9, sides=5)
    with both(o.head):
        for i in range(8): a = 12 + i * 20; q, n = o.Hm.at(a, .82 - .02 * i, .026); o.head.blade([tuple(q[0]) + (.003, .002), tuple(q[0] + n[0] * .014 + A([0, .012, 0])) + (.012, .003), tuple(q[0] + n[0] * .030 + A([0, .030, -.012])) + (.001, .001)], n[0], n=6, col=L, col2=M, kind="satin")
    o.head.gem(o.hd(0, .080, .105), (0, .3, 1), r=.011, col=Y, setting=B, long=1.5)
    o.shirt("#2f3a22", kind="cloth", pat="feather"); o.sleeves("#2f3a22", kind="cloth")
    o.breast(B, M, pat="bark", kind="bone", tm=0, tw=.004, ridge=.009); o.chest.gem_on(o.T, 0, .66, off=.022, r=.018, col=Y, setting="#c0a062", glow=1., long=1.3)
    with both(o.chest):
        for pts in ([(4, .62), (22, .54), (40, .60), (60, .50)], [(4, .70), (24, .78), (44, .74)], [(3, .56), (14, .40), (20, .26)]): o.chest.line(o.T, pts, off=.019, r=.004, r1=.0012, col=D, col2=L, kind="bone")
    for k, (ln, c, c2) in enumerate(((.50, "#2c4a26", "#4a7a30"), (.36, "#3a6a2c", "#7aa83a"), (.20, L, M))):
        S = o.c.skirt(top=.17, length=ln, flare=.10 + .02 * k, off=.014 + .004 * k, back=.4); m = 10
        for i in range(m):
            a = (i + (k % 2) * .5) * 300 / m + 48; o.chest.panel(S, [(a - 13, 0, 1), (a + 13, 0, 1), (a + 19, .5), (a + 10, .80), (a, 1., 1), (a - 10, .80), (a - 19, .5)], off=.002, res=.034, thick=.002, col=c, col2=c2, kind="satin", back=True, bone=o.SK, sway=.2)
    o.belt(D, v=.185, w=.030, off=.030, buckle=None, pat="bark", kind="bone", gem=Y)
    with both(o.chest, SH):
        for i, (v, l, a) in enumerate(((.02, .10, 20), (.0, .12, -22), (-.06, .13, 60), (-.04, .10, -60), (.12, .09, 0))): q, n = o.A.at(a, v, .010); q, n = q[0], n[0]; o.chest.blade([tuple(q - o.H.down * .035) + (.026, .012), tuple(q + n * .022 + o.H.down * l * .3) + (.034, .012), tuple(q + n * .040 + o.H.down * l) + (.003, .002)], n, n=9, col=B, col2=D, kind="bone", pat="bark", tc=M, tw=.003, tm=0)
        for a, z in ((10, 0), (-40, 0), (70, .03)):
            q, n = o.A.at(a, -.02 + z, .032); q, n = q[0], n[0]; u = np.cross(n, [0, 0, 1]); u /= np.linalg.norm(u); w = np.cross(n, u)
            for i in range(5): t = i * 1.2566; e = u * np.cos(t) + w * np.sin(t); o.chest.blade([tuple(q) + (.003, .002), tuple(q + e * .012 + n * .005) + (.008, .002), tuple(q + e * .022 + n * .004) + (.002, .001)], n, n=4, col="#ffd0dc", col2="#f48aa8", kind="satin")
            o.chest.stud(q, n, .005, col="#ffd860", kind="glow", glow=.4)
    o.shingle(o.chest, o.c.collar(low=.90, h=.09, lean=.7, back=.6), [0., -.001], 20, 36, 324, -.11, .020, "#3a6a2c", M, off=.002, flare=.008, kind="satin", bone={"chest": .8, "neck": .2})
    o.gloves("#4a4a2c", cuff=B, tc=M, pat="bark", cuffkind="bone", v0=1.24, point_=.3, plates=B); o.elbow(B, M, pat="bark", spike=.05)
    o.trousers("#3a3a24", kind="cloth"); o.cuisse(B, M, pat="bark", kind="bone", tm=0); o.knee(B, M, pat="bark", gem=Y); o.boots(D, top=1.10, tc=M, plate=B, ptc=M, pat="bark", sole="#2c1e14", kind="bone", tm=0)


def argent_bastion(o):
    """Mirror silver and gold: a winged diadem, feathered steel shoulders, midnight coat tails."""
    S, N, B = "#dbe3f0", "#232f5c", "#7fd0ff"
    o.head.wrap(o.Hm, lambda a: .62 - .18 * ss(30, 90, np.abs(a)), lambda a: .74 + .20 * point(a, 0, 34) - .10 * ss(30, 110, np.abs(a)), -112, 112, off=.018, nu=36, nv=4, col=S, tc=GOLD, tw=.004, kind="metal", pat="filigree", back=True); o.head.gem(o.hd(0, .070, .108), (0, .25, 1), r=.011, col=B, setting=GOLD, long=1.6)
    with both(o.head):
        for i in range(6): t = i / 5; o.head.blade([o.hd(.088, .030 - .012 * i, .000) + (.007, .003), o.hd(.112 + .012 * t, .075 - .012 * i + .03 * (1 - t), -.050 - .010 * i) + (.014 - .004 * t, .003), o.hd(.128 - .01 * t, .175 - .135 * t ** .8, -.135 + .010 * i) + (.0012, .001)], (1, 0, .25), n=8, col=S, col2="#ffffff", kind="metal", tc=GOLD, tw=.002)
        o.head.gem(tuple(o.Hm.at(88, .52, .022)[0][0]), (1, 0, .2), r=.012, col=B, setting=GOLD); o.head.panel(o.Hm, [(58, .52, 1), (92, .50, 1), (84, .20), (66, -.02, 1), (60, .22)], off=.014, col=S, tc=GOLD, tw=.004, kind="metal", res=.012, back=True)
    o.shirt(N, kind="cloth", pat="brocade", tc="#4a5c96"); o.sleeves(N, kind="cloth"); o.breast(S, GOLD, ridge=.010, high=.86)
    with both(o.chest): o.shingle(o.chest, o.T, [.56, .66], 18, 8, 62, .060, .018, "#f2f6fc", S, off=.018, flare=.004, kind="metal", tc=GOLD)
    o.chest.gem_on(o.T, 0, .60, off=.026, r=.014, col=B, setting=GOLD, long=1.5); o.collar(S, h=.11, gap=24, lean=.38, tc=GOLD, kind="metal", pat="filigree", back=.4, peak=.15)
    o.coat(N, length=.80, a0=40, flare=.16, tc=GOLD, tw=.009, kind="cloth", pat="brocade", hem=lambda a: .74 + .26 * point(a, 150, 90)); o.tassets(S, GOLD, [(14, .24), (50, .28), (92, .30)]); o.belt(GOLD, v=.20, w=.022, kind="metal", buckle=None, gem=B, off=.024)
    with both(o.chest, SH): o.shingle(o.chest, o.A, [-.06, .08, .22, .36], 30, -100, 100, .085, .020, "#f2f6fc", S, off=.012, flare=.026, kind="metal", tc=GOLD, bone=SH, grow=.006)
    o.pauldron(S, GOLD, n=0, r=(.066, .064, .058), gem=B, tip=.2)
    o.gloves(N, cuff=S, tc=GOLD, v0=1.26, pat="filigree", plates=S, knuckle=B); o.elbow(S, GOLD); o.trousers(N, kind="cloth"); o.cuisse(S, GOLD); o.knee(S, GOLD, gem=B, wing=1.4); o.boots(N, top=1.10, tc=GOLD, plate=S, ptc=GOLD)


def tidescale(o):
    """Shoaling scale cut close as a swimmer, with clear fins at brow, forearm and calf."""
    T, D, A1, F = "#2f8f9c", "#164a5c", "#a8f0ee", "#8fe8e6"
    o.mane("#1f6a7c", "#a8f0ee", sides=.06, back=.16, fringe=.0, part=0, w=.018, seed=9, fall=.1)
    def fin(p, root, dirs, w, up, **kw):
        for q, d in zip(root, dirs): q, d = A(q), A(d); p.blade([tuple(q) + (w * .6, .003), tuple(q + d * .5) + (w, .0022), tuple(q + d) + (.001, .0008)], up, n=7, col=T, col2=F, gp=.8, kind="gem", glow=0., glow2=.22, **kw)
    o.head.wrap(o.Hm, lambda a: .62 - .16 * ss(30, 100, np.abs(a)), lambda a: .78 + .14 * point(a, 0, 30), -116, 116, off=.018, nu=32, nv=4, col=D, tc=SILVER, tw=.004, kind="metal", pat="wave", back=True); o.head.gem(o.hd(0, .072, .108), (0, .25, 1), r=.012, col="#8ff0ff", setting=SILVER)
    with both(o.head): fin(o.head, [o.hd(.090, .045 - i * .016, -.004 - i * .004) for i in range(5)], [(.052 - i * .004, .085 - i * .036, -.070 - i * .004) for i in range(5)], .013, (.5, 0, 1))
    fin(o.head, [o.hd(0, .118 - .012 * i, .05 - i * .035) for i in range(5)], [(0, .075 - i * .010, -.045 - i * .012) for i in range(5)], .018, (1, 0, 0))
    o.shirt(T, kind="metal", pat="scale", tc=A1); o.sleeves(T, kind="metal", pat="scale", tc=A1); o.breast(D, SILVER, pat="wave", low=.10, high=.76, ridge=.006, waist=.32); o.chest.gem_on(o.T, 0, .70, off=.020, r=.014, col="#8ff0ff", setting=SILVER, long=1.3)
    o.coat(D, col2=F, gp=2., length=.74, a0=44, flare=.16, folds=9, amp=.010, kind="satin", tc=SILVER, tw=.005, hem=lambda a: .70 + .3 * peaks(a, 50, 20)); o.shingle(o.chest, o.c.skirt(top=.16, length=.2, flare=.06, off=.018), [.0, .28, .56], 22, 10, 350, .085, .022, D, T, off=.003, flare=.008, kind="metal", tc=A1, bone=o.SK)
    o.collar(D, h=.09, gap=30, lean=.5, tc=SILVER, kind="metal", pat="wave"); o.belt(SILVER, v=.19, w=.018, off=.026, kind="metal", buckle=None, gem="#8ff0ff")
    with both(o.chest, SH): fin(o.chest, [o.H.sh + A([.01, .045, .03 - i * .025]) for i in range(4)], [(.085 - .01 * i, .050 + .01 * i, -.02 - .025 * i) for i in range(4)], .019, (-.4, 1, .3))
    o.pauldron(D, SILVER, n=3, pat="wave", r=(.060, .058, .050)); o.gloves(D, cuff=T, tc=SILVER, pat="scale", v0=1.28, plates=T)
    with both(o.hands, "elbow_*"): fin(o.hands, [o.A.at(180 + 70, 1.25 + .14 * i, .012)[0][0] for i in range(4)], [o.H.fwd * -.060 + o.H.down * -.045 + o.H.out * .02 for i in range(4)], .014, o.H.out)
    o.trousers(T, kind="metal", pat="scale", tc=A1); o.knee(D, SILVER, r=.044); o.boots(D, top=1.14, tc=SILVER, plate=T, ptc=SILVER, pat="scale")
    with both(o.feet, "knee_*"): fin(o.feet, [o.G.at(172, 1.30 + .12 * i, .010)[0][0] for i in range(4)], [(.012, .040, -.075 + .006 * i) for i in range(4)], .014, (1, 0, 0))


def wyrmscale(o):
    """Shed scale riveted to black steel: raked horns, spined shoulders, tails cut like wing membrane."""
    R, K, E, B = "#8a1f20", "#2a2024", "#ff7a2a", "#c98a3c"
    o.head.wrap(o.Hm, lambda a: .56 - .50 * ss(60, 120, np.abs((a + 180) % 360 - 180)), .985, off=.012, nu=30, nv=10, col=R, tc=B, tw=.005, kind="metal", pat="scale", edges="t", back=True)
    o.close(o.Hm, .985, .012, col=R, kind="metal", pat="scale")
    o.mask([(0, .92, 1), (22, .78), (60, .72, 1), (44, .60), (14, .52), (0, .36, 1)], K, tc=B, ridge=.016, off=.018); 
    with both(o.head): o.head.panel(o.Hm, [(52, .50, 1), (94, .46, 1), (84, .16), (58, -.06, 1), (46, .10), (56, .28)], off=.016, col=K, tc=B, tw=.004, kind="metal", res=.012, back=True)
    o.horns([(.060, .082, .030, .019), (.094, .128, .000, .017), (.118, .168, -.065, .013), (.116, .196, -.135, .008), (.098, .230, -.180, .0014)], "#1c1416", "#e0a860", n=20, sides=8); o.horns([(.084, .020, .000, .011), (.112, .026, -.030, .009), (.122, .050, -.075, .001)], "#1c1416", "#c98a3c", n=9)
    for i in range(4): o.head.blade([o.hd(0, .128 - .02 * i, .03 - .045 * i) + (.010, .008), o.hd(0, .160 - .02 * i, -.01 - .05 * i) + (.006, .005), o.hd(0, .178 - .025 * i, -.05 - .055 * i) + (.001, .001)], (1, 0, 0), n=7, col=K, col2=E, gp=2, kind="bone")
    o.shirt(K, kind="metal", pat="mail"); o.sleeves(K, kind="metal", pat="scale", tc="#5a2420", tm=0); o.breast(R, B, pat="scale", ridge=.012, low=.10)
    for q in ([(0, .24), (0, .46), (0, .74)], [(3, .46), (26, .56), (46, .70)], [(-3, .46), (-26, .56), (-46, .70)]): o.chest.line(o.T, q, off=.022, r=.0022, r1=.001, col=E, kind="glow", glow=.7)
    o.chest.gem_on(o.T, 0, .78, off=.024, r=.014, col=E, setting=B, glow=1.2)
    o.coat("#5a1518", length=.86, a0=40, flare=.20, col2="#b03a22", gp=2., tc=K, tw=.010, tm=1, kind="leather", hem=lambda a: 1 - .34 * np.sin(np.pi * ((np.asarray(a) - 40) / 46.2 % 1))); o.tassets(R, B, [(12, .20), (46, .26), (84, .30), (128, .26)], pat="scale"); o.belt(K, v=.20, w=.034, tc=B, gem=E, off=.022)
    o.collar(K, h=.10, gap=36, lean=.5, tc=B, kind="metal", peak=.45, back=.1); o.pauldron(R, B, n=3, pat="scale", r=(.068, .066, .060), tip=.45)
    with both(o.chest, SH):
        for i, (z, l) in enumerate(((.045, .07), (.010, .11), (-.030, .09))): c = o.H.sh + A([.030, .040, z]); o.chest.blade([tuple(c) + (.013, .011), tuple(c + A([.45, .55, -.15]) * l) + (.009, .008), tuple(c + A([.7, 1.1, -.6]) * l) + (.001, .001)], (0, 0, 1), n=8, col=K, col2="#e0a860", kind="bone")
    o.gloves(K, cuff=R, tc=B, pat="scale", v0=1.26, plates=K, knuckle=E); o.elbow(K, B, spike=.07); o.trousers(K, kind="leather"); o.cuisse(R, B, pat="scale"); o.knee(K, B, gem=E, wing=1.2); o.boots(K, top=1.10, tc=B, plate=R, ptc=B, pat="scale", toe=B)


def sunforged(o):
    """Dawn-gold plate over ivory silk, a ray crown with a floating sun disc behind it."""
    G, W, H = "#f0bc4e", "#f4ecdc", "#ffdf80"
    o.head.wrap(o.Hm, lambda a: .62 - .12 * ss(30, 110, np.abs((a + 180) % 360 - 180)), lambda a: .76 - .10 * ss(30, 120, np.abs((a + 180) % 360 - 180)) + .16 * point(a, 0, 26), off=.018, nu=44, nv=4, col=G, tc=W, tw=.003, tm=0, kind="metal", pat="filigree", back=True); o.head.gem(o.hd(0, .078, .108), (0, .25, 1), r=.013, col=H, setting=W, glow=1.4, long=1.5)
    for i in range(9): a = np.radians(-84 + 21 * i); l = .080 if i % 2 == 0 else .048; q, n = o.Hm.at(np.degrees(a), .72, .022); q = q[0]; o.head.blade([tuple(q) + (.009, .004), tuple(q + A([np.sin(a) * .3, 1, np.cos(a) * .15]) * l * .5) + (.008, .004), tuple(q + A([np.sin(a) * .45, 1, np.cos(a) * .1]) * l) + (.0008, .0008)], (np.sin(a), 0, np.cos(a)), n=7, col=G, col2="#fff2c0", kind="metal")
    c = A(o.hd(0, .035, -.125)); t = np.linspace(0, 2 * np.pi, 33); o.head.tube([(c[0] + np.cos(x) * .150, c[1] + np.sin(x) * .150, c[2], .0042) for x in t], 6, 48, up=(0, 0, 1), col=G, kind="metal"); o.head.tube([(c[0] + np.cos(x) * .134, c[1] + np.sin(x) * .134, c[2], .0018) for x in t], 4, 40, up=(0, 0, 1), col=H, kind="glow", glow=.9)
    for i in range(16): x = i * np.pi / 8 + .2; d = A([np.cos(x), np.sin(x), 0]); l = .075 if i % 2 else .040; o.head.blade([tuple(c + d * .152) + (.008, .003), tuple(c + d * (.152 + l * .35)) + (.007, .003), tuple(c + d * (.152 + l)) + (.0006, .0006)], (0, 0, 1), n=5, col=G, col2="#fff2c0", kind="metal")
    o.mane("#e8c878", "#fff4d8", sides=.05, back=.30 if o.girl else .10, fringe=.5, part=0, w=.018, seed=13, fall=.08)
    o.shirt(W, kind="cloth", pat="brocade", tc=G); o.sleeves(W, kind="satin", puff=.006); o.breast(G, W, tm=0, ridge=.010, tw=.005, high=.86)
    for i in range(7): a = np.radians(-60 + 20 * i); o.chest.line(o.T, [(np.sin(a) * 8, .62 + np.cos(a) * .04), (np.sin(a) * 30, .62 + np.cos(a) * .17)], off=.021, r=.0026, r1=.0008, col="#fff2c0", kind="metal")
    o.chest.gem_on(o.T, 0, .62, off=.024, r=.018, col=H, setting=W, glow=1.5, sides=10); o.collar(G, h=.12, gap=30, lean=.45, tc=W, tm=0, kind="metal", pat="filigree", back=.35, peak=.2)
    o.coat(W, length=.88, a0=44, flare=.18, tc=G, tw=.011, kind="cloth", pat="brocade", folds=7, amp=.008, hem=lambda a: .80 + .20 * point(a, 170, 100)); o.tabard(W, G, .40, pat="brocade", w=17); o.tassets(G, W, [(34, .22), (72, .28), (112, .26)], tm=0); o.belt(G, v=.20, w=.026, kind="metal", buckle=None, gem=H, off=.026, tc=W, tm=0)
    o.pauldron(G, W, n=3, r=(.072, .070, .066), gem=H, tm=0, tip=.4)
    with both(o.chest, SH):
        for i in range(5): t = np.radians(-60 + 30 * i); c = o.H.sh + A([.020, .050, 0]); d = A([.55 * np.cos(t) + .2, .75, np.sin(t) * .9]); d /= np.linalg.norm(d); o.chest.blade([tuple(c + d * .012) + (.009, .004), tuple(c + d * .055) + (.008, .004), tuple(c + d * (.115 if i % 2 == 0 else .085)) + (.0008, .0008)], (d[2], 0, -d[0] + .3), n=7, col=G, col2="#fff2c0", kind="metal")
    o.gloves(W, cuff=G, tc=W, v0=1.26, plates=G, knuckle=H, pat="filigree"); o.elbow(G, W, tm=0); o.trousers(W, kind="cloth"); o.cuisse(G, W, tm=0); o.knee(G, W, gem=H, wing=1.3, tm=0); o.boots(W, top=1.10, tc=G, plate=G, ptc=W, sole="#b0823a")


def pilgrim(o):
    """Ash-grey wrappings, a long stole, a veil hung from a ring so the Wall cannot learn the face."""
    Gy, D, I, Rr = "#8c857e", "#5c5652", "#d8d0c0", "#b8a070"
    o.hood(Gy, open_=56, peak=.030, off=.014, tc=I, tm=0, low=-.4); o.head.wrap(o.Hm, .70, .79, off=.030, nu=32, nv=2, col=Rr, kind="metal", pat="hammer")
    # the veil: smooth over the brow, pleated at the sides and below; a closed eye is stitched on it, so that it reads as a face from afar
    side = lambda a, v: np.maximum(ss(30, 44, np.abs(a)) * ss(.72, .5, v), ss(.22, -.1, v)); veil = lambda a, v: .026 + .012 * ss(.5, -.3, v) + .0055 * np.cos(np.radians(a) * 26) * side(a, v)
    o.head.wrap(o.Hm, lambda a: .74 + 0 * a, lambda a: -.50 + .16 * np.abs(a) / 62, -62, 62, off=veil, nu=72, nv=12, col=I, col2="#a89a84", kind="cloth", back=True, tc=Rr, tw=.008, sway=lambda u, t: .16 * t ** 2)
    stitch = lambda pts, r: o.head.line(o.Hm, pts, off=lambda a, v: veil(a, v) + .002, r=r, col="#8e1f2c", kind="cloth")
    for sg in (1, -1):
        stitch([(sg * 34, .56), (sg * 25, .475), (sg * 13, .42), (0, .405)], .0032)
        for a, v, b, w in ((6, .41, 7, .33), (17, .435, 21, .355), (27, .49, 34, .425)): stitch([(sg * a, v), (sg * b, w)], .0022)
    stitch([(0, .30), (0, .14), (0, -.02)], .0022)   # no lower: the loose hem sways
    with both(o.head): o.tassel(o.head, o.Hm.at(84, .68, .036)[0][0], ln=.12, col="#8e1f2c", cap=Rr)
    o.shirt(D, kind="cloth"); o.sleeves(Gy, puff=.016, cuff=.022, v1=1.6, kind="cloth", tc=I, tw=.005, tm=0)
    for i, v in enumerate((.24, .34, .44, .54, .64)): o.chest.wrap(o.T, lambda a, v=v, i=i: v + .028 * np.sin(np.radians(a) + i * 1.7), lambda a, v=v, i=i: v + .125 + .028 * np.sin(np.radians(a) + i * 1.7), off=.007 + .0015 * (i % 2), nu=32, nv=2, col="#8f867a" if i % 2 else "#7d756b", kind="cloth")   # near the coat's own grey: pale bands read as a torn picture from behind
    o.chest.wrap(o.c.collar(low=.87, h=.075, lean=.40, r0=.088, rz=.084), -.6, 1.0, off=lambda a, v: .012 + .007 * np.sin(np.radians(a) * 3 + v * 8), nu=32, nv=8, col=Gy, kind="cloth", back=True, tc=I, tw=.005, tm=0, bone={"chest": 1.})
    o.coat(D, length=.86, a0=14, flare=.13, split=False, folds=10, amp=.012, kind="cloth", hem=lambda a: .90 + .10 * peaks(a, 21, 5)); o.coat(Gy, length=.56, a0=34, flare=.12, off=.020, folds=8, amp=.010, kind="cloth", tc=I, tw=.006, tm=0)
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 12, .92, 1), (sg * 26, .93, 1), (sg * 20, .60), (sg * 19, .12, 1), (sg * 6, .10, 1), (sg * 8, .60)], off=.018, col="#8e1f2c", tc=Rr, tw=.004, kind="cloth", pat="brocade")
    S = o.c.skirt(top=.12, length=.52, flare=.10, off=.026)
    with both(o.chest, o.SK): o.chest.panel(S, [(6, 0, 1), (20, 0, 1), (19, .90, 1), (12, 1., 1), (6, .90, 1)], off=.002, col="#8e1f2c", tc=Rr, tw=.004, kind="cloth", pat="brocade", back=True, sway=.18, res=.022)
    o.rope(o.chest, o.T, [(a, .19 + .01 * np.sin(a * .05)) for a in range(-180, 181, 24)], col=Rr, r=.008, off=.026); o.rope(o.chest, o.T, [(a, .155 + .012 * np.sin(a * .04 + 2)) for a in range(-180, 181, 24)], col=Rr, r=.007, off=.028); o.tassel(o.chest, o.T.at(-24, .16, .042)[0][0], ln=.20, col=Rr, cap=Rr, bone=o.SK)
    o.hands.glove(.0026, col="#a1988a", kind="cloth"); 
    with both(o.hands):
        for i in range(7): o.hands.wrap(o.A, lambda a, i=i: 1.24 + .12 * i + .03 * np.sin(np.radians(a) + i), lambda a, i=i: 1.38 + .12 * i + .03 * np.sin(np.radians(a) + i), off=.005 + .0015 * (i % 2), nu=14, nv=2, col="#b5ab9a" if i % 2 else "#a1988a", kind="cloth")
    o.trousers(D, loose=.008, kind="cloth")
    with both(o.feet):
        for i in range(8): o.feet.wrap(o.G, lambda a, i=i: 1.14 + .10 * i + .025 * np.sin(np.radians(a) + i * 2), lambda a, i=i: 1.26 + .10 * i + .025 * np.sin(np.radians(a) + i * 2), off=.006 + .0015 * (i % 2), nu=16, nv=2, col="#b5ab9a" if i % 2 else "#a1988a", kind="cloth")
        for v in (.30, .48, .66): o.feet.wrap(o.F, v, v + .07, -110, 110, off=.0095 if o.girl else .0075, nu=10, nv=2, col="#6b4630", kind="leather", bone="ankle_*")
    o.boots("#a89f90", top=1.80, dip=0, sole="#4a3020", kind="cloth", flare=0.)


def crowfoot(o):
    """Corpse-finders: a long bone beak under a wide brim, a mantle of black feathers, talon toes."""
    K, L, Bn, F, F2 = "#26232c", "#3a3038", "#d8ccb0", "#16141c", "#4a5478"
    o.hood(K, open_=52, peak=.02, off=.012, kind="leather"); o.mask([(0, .74, 1), (30, .74), (54, .62, 1), (50, .34), (30, .06), (0, -.06, 1)], L, tc=Bn, tm=0, kind="leather", ridge=.010, off=.010, tw=.003)
    o.head.blade([o.hd(0, .004, .085) + (.034, .036), o.hd(0, .002, .125) + (.025, .030), o.hd(0, -.018, .185) + (.014, .018), o.hd(0, -.060, .235) + (.0015, .002)], (0, 1, .1), n=14, col=Bn, col2="#8a7a5c", kind="bone", tc=L, tw=.002, tm=0)
    with both(o.head): q, n = o.Hm.at(24, .56, .020); o.head.gem(q[0], n[0], r=.018, col="#ffb040", setting="#8a7a5c", glow=.5, sides=10, h=.006)
    D = o.c.cap(o.hd(0, .062, -.010), (0, 1, .10), (0, 0, 1), (.094, .086, .105)); o.head.wrap(D, .03, 1., off=.004, nu=24, nv=7, col=L, kind="leather", edges=""); o.head.wrap(D, .84, .99, off=.007, nu=24, nv=2, col="#8e1f2c", kind="satin")
    o.head.wrap(Surf(lambda a, v: np.stack([np.sin(a) * (.084 + .100 * v), o.H.head + .105 + .060 + .028 * v * np.cos(2 * a) * -1 - .010 * v, np.cos(a) * (.092 + .105 * v) - .012], 1), lambda a, v: np.stack([np.sin(a) * .1, 0 * a + o.H.head, np.cos(a) * .1], 1), .15, .1), 0, 1., off=0, nu=36, nv=4, col=L, kind="leather", tc=Bn, tw=.004, tm=0, edges="b", back=True)
    for i in range(3): o.head.blade([o.hd(.084, .075, -.02) + (.004, .002), o.hd(.125, .120 + .02 * i, -.07 - .02 * i) + (.016, .003), o.hd(.135, .165 + .035 * i, -.17 - .02 * i) + (.001, .001)], (1, .2, 0), n=9, col=F, col2=F2, kind="hair", sway=np.tile(.12 * np.linspace(0, 1, 9) ** 2, 8))
    o.shirt(K, kind="leather"); o.sleeves(K, kind="leather", v1=1.9); o.chest.wrap(o.T, .16, .94, off=.007, nu=34, nv=10, col=L, kind="leather", edges=""); o.lapels(K, Bn, tm=0, kind="leather", w=14, off=.013); o.chest.studs(o.T, [(x, v) for v in (.30, .40, .50) for x in (-8, 8)], off=.016, r=.005, col=Bn)
    o.coat(K, length=.96, a0=14, flare=.17, tc=Bn, tw=.004, tm=0, kind="leather", hem=lambda a: .78 + .22 * peaks(a, 30, 8)); o.belt("#5a3a28", v=.20, w=.030, buckle=Bn, off=.022); o.pouch(58, .12, "#5a3a28", Bn); o.pouch(-58, .12, "#5a3a28", Bn)
    with both(o.chest): o.shingle(o.chest, o.c.cape(top=.93, length=.50, width=.17, flare=.06, depth=.098, trail=.05, folds=0, amp=0), [.0, .16, .32, .48], 22, 4, 92, .135, .024, F, F2, off=.004, flare=.012, kind="hair", bone={"chest": 1.}, sway=.08)
    with both(o.chest, SH): o.shingle(o.chest, o.A, [-.10, .04, .18, .32], 26, -115, 115, .105, .022, F, F2, off=.012, flare=.030, kind="hair", bone=SH)
    o.shingle(o.chest, o.c.collar(low=.90, h=.08, lean=.9, back=.6), [0., -.001], 17, 24, 336, -.11, .020, F, F2, off=.002, flare=.006, kind="hair", bone={"chest": .8, "neck": .2})
    o.gloves(K, cuff="#5a3a28", tc=Bn, cuffkind="leather", v0=1.36, pat="quilt"); o.trousers("#2c2830", kind="cloth"); o.boots(K, top=1.06, tc=Bn, tm=0, strap="#5a3a28", sole="#14121a")
    with both(o.feet, "ankle_*"):
        for x in (-.018, .004, .026): b = A([o.H.hipj[0] + x, .030, .120]); o.feet.blade([tuple(b) + (.007, .007), tuple(b + [x * .3, .006, .050]) + (.006, .007), tuple(b + [x * .5, -.024, .092]) + (.001, .001)], (0, 1, 0), n=7, col=Bn, col2="#6a5c44", kind="bone")


def gravewatch(o):
    """The night shift: everyone's same blank pale face, mail under a midnight coat, a lantern at the hip."""
    N, M, Bn, Ru, G = "#232a42", "#6a7284", "#e6dfce", "#9a5a38", "#9affd0"
    o.hood(N, open_=50, peak=.060, tc=Ru, off=.018); o.mask([(0, .84, 1), (28, .80), (48, .60), (44, .34), (28, .06), (0, -.04, 1)], Bn, tc=Ru, kind="bone", ridge=.006, off=.008, rw=40, tw=.003); o.slit([(9, .55, 1), (20, .585), (33, .56, 1), (20, .525)]); o.slit([(9, .20, 1), (0, .185), (-9, .20, 1), (0, .205)], sym=False)
    o.head.line(o.Hm, [(21, .50), (22, .30), (20, .12)], off=.016, r=.0016, r1=.0006, col=Ru)
    for i in range(5): a = np.radians(-60 + 30 * i); q, n = o.Hm.at(np.degrees(a), .84, .034); q = q[0]; o.head.blade([tuple(q) + (.007, .004), tuple(q + A([np.sin(a) * .02, .030, 0])) + (.006, .003), tuple(q + A([np.sin(a) * .035, .060 - abs(i - 2) * .010, -.006])) + (.001, .001)], (np.sin(a), 0, np.cos(a)), n=5, col=Ru, kind="metal")
    o.shirt(M, kind="metal", pat="mail"); o.sleeves(M, kind="metal", pat="mail", v1=1.6)
    o.chest.wrap(o.T, .14, .94, 44, 316, off=.010, nu=28, nv=9, col=N, kind="cloth", tc=Ru, tw=.006, edges="s"); o.chest.panel(o.T, [(0, .82, 1), (30, .88), (50, .72), (40, .50), (0, .36, 1)], sym=True, off=.010, ridge=.006, col="#4a5064", tc=Ru, tw=.005, kind="metal", pat="hammer")
    for i in range(4): 
        with both(o.chest): o.chest.line(o.T, [(3, .50 + i * .075), (18, .53 + i * .075), (34, .50 + i * .08)], off=.018, r=.0042, r1=.002, col=Bn, kind="bone")
    o.chest.line(o.T, [(0, .42), (0, .60), (0, .78)], off=.022, r=.005, col=Bn, kind="bone")
    o.coat(N, length=.90, a0=34, flare=.14, tc=Ru, tw=.007, kind="cloth", folds=6, amp=.008, hem=lambda a: .90 + .10 * peaks(a, 26, 4)); o.tabard(M, Ru, .34, pat="mail", kind="metal", w=24, sway=.08); o.belt("#3a2a24", v=.20, w=.032, buckle=Ru, off=.022)
    o.chest.wrap(o.c.collar(low=.87, h=.085, lean=.30, r0=.092, rz=.088), -.6, 1.0, off=lambda a, v: .010 + .005 * np.sin(np.radians(a) * 3 + v * 8), nu=30, nv=7, col=N, kind="cloth", back=True, tc=Ru, tw=.005, bone={"chest": 1.})
    o.cape(N, length=.40, width=.175, flare=.03, depth=.112, top=.95, trail=.04, tc=Ru, kind="cloth", hem=lambda a: .80 + .2 * point(a, 0, 80), sway=.2, nv=7)
    q = o.T.at(-78, .06, .060)[0][0]; b = {"hips": .6, "thigh_l": .4}
    o.chest.tube([tuple(q + [0, .050, 0]) + (.002,), tuple(q + [0, .018, 0]) + (.002,)], 4, 3, col=Ru, kind="metal", bone=b); o.chest.gem(q + [0, -.030, -.0], (0, 1, 0), r=.018, h=.050, col=G, glow=1.3, setting=Ru, sides=6, bone=b, up=(1, 0, 0)); o.chest.gem(q + [0, .020, 0], (0, 1, 0), r=.019, h=.016, col=Ru, glow=0., setting=None, sides=6, bone=b, up=(1, 0, 0))
    for i in range(4): t = i * np.pi / 2; e = A([np.cos(t) * .021, 0, np.sin(t) * .021]); o.chest.tube([tuple(q + e + [0, -.034, 0]) + (.002,), tuple(q + e + [0, .022, 0]) + (.002,)], 4, 2, up=(1, 0, 0), col=Ru, kind="metal", bone=b)
    o.pauldron("#4a5064", Ru, n=3, pat="hammer", r=(.062, .060, .052), side=-1); o.pauldron(N, Ru, n=2, kind="cloth", pat="none", r=(.056, .056, .048), side=1); o.gloves("#2c2830", cuff="#4a5064", tc=Ru, v0=1.40, pat="hammer"); o.trousers("#2a2c38", kind="cloth"); o.cuisse("#4a5064", Ru, pat="hammer"); o.boots("#2c2830", top=1.14, tc=Ru, strap="#4a3228", sole="#181620")


def bogiron(o):
    """Dug out of the fen and hammered straight, mostly: lopsided rust plate, rivets, moss in the joins."""
    R, D, B, G = "#8a5236", "#54382c", "#b88a4a", "#5a6e34"
    o.head.wrap(o.Hm, lambda a: -.10 + .05 * np.sin(np.radians(a) * 2 + 1), .88, off=lambda a, v: .020 + .008 * (1 - v), nu=32, nv=10, col=R, col2=D, kind="metal", pat="hammer", tc=B, tw=.006, back=True); o.head.wrap(o.Hm, .86, .985, off=lambda a, v: .020 + .006 * ss(.98, .86, v), nu=28, nv=4, col=D, kind="metal", pat="hammer", edges=""); o.close(o.Hm, .985, .020, col=D, kind="metal", pat="hammer")
    o.m = (.027, .0, 30); o.slit([(-40, .56, 1), (40, .60, 1), (40, .52, 1), (-40, .48, 1)], sym=False, up=.002); o.head.panel(o.Hm, [(-5, .84, 1), (5, .84, 1), (6, -.06, 1), (-6, -.06, 1)], off=.032, col=B, kind="metal", pat="hammer", res=.02); o.head.studs(o.Hm, [(a, .84) for a in range(0, 360, 36)] + [(0, .70), (0, .40), (0, .12)], off=.036, r=.005, col=B)
    for a in (16, 23, 30): o.slit([(a, .34, 1), (a + 3, .34, 1), (a + 3, .12, 1), (a, .12, 1)], sym=False, up=.002)
    o.head.blade([o.hd(-.092, .085, -.01) + (.014, .012), o.hd(-.130, .125, -.02) + (.010, .009), o.hd(-.135, .180, -.04) + (.001, .001)], (0, 0, 1), n=8, col=D, col2=B, kind="bone")
    o.shirt(G, kind="cloth", pat="quilt"); o.sleeves(G, kind="cloth", pat="quilt", puff=.008)
    o.breast(R, B, pat="hammer", ridge=.004, low=.16); o.chest.panel(o.T, [(-50, .84, 1), (-8, .72), (10, .50), (-6, .36, 1), (-40, .40), (-66, .58, 1)], off=.018, col=D, tc=B, tw=.005, kind="metal", pat="hammer"); o.chest.studs(o.T, [(-48, .80), (-12, .70), (4, .50), (-10, .39), (-40, .43), (-60, .58), (40, .80), (60, .60), (50, .36)], off=.026, r=.005, col=B)
    o.collar(D, h=.10, gap=18, lean=.3, tc=B, kind="metal", pat="hammer", back=.2); o.coat(G, length=.50, a0=26, flare=.10, kind="cloth", hem=lambda a: .75 + .25 * peaks(a, 22, 6), folds=8, amp=.006); o.tassets(R, B, [(16, .22), (52, .30), (92, .24), (136, .28)], pat="hammer"); o.belt("#3a2a1c", v=.20, w=.040, buckle=B, off=.024)
    o.pauldron(R, B, n=3, pat="hammer", r=(.084, .080, .074), side=1, drop=.18, flare=.014); o.pauldron(D, B, n=1, pat="hammer", r=(.058, .056, .050), side=-1)
    def moss():
        for i, (a, v) in enumerate(((20, .10), (-30, .14), (60, .06), (0, .34), (-60, .30))): q, n = o.A.at(a, v, .030); o.chest.blade([tuple(q[0]) + (.010, .006), tuple(q[0] + n[0] * .010 + [0, -.020, 0]) + (.014, .005), tuple(q[0] + n[0] * .008 + [0, -.050, 0]) + (.002, .001)], n[0], n=5, col=G, col2="#9ab04a", kind="satin", bone=SH)
    o.one_side(o.chest, moss, 1)
    o.gloves("#4a3a2c", cuff=R, tc=B, pat="hammer", v0=1.30, plates=D); o.elbow(D, B, pat="hammer"); o.trousers("#4a4a34", kind="cloth", pat="quilt"); o.cuisse(R, B, pat="hammer"); o.knee(D, B, pat="hammer", r=.054); o.boots("#4a3a2c", top=1.12, tc=B, plate=R, ptc=B, pat="hammer")


def listener(o):
    """A tall shroud with silver ear-shells, a bell-sleeved ivory robe, thread running from ear to hand."""
    I, V, S = "#ece4d8", "#5a4684", "#c8d2e4"
    o.hood(I, open_=40, peak=.030, off=.016, tc=S, pat="none", kind="satin", low=-.38); o.mask([(0, .62, 1), (24, .60), (46, .56, 1), (42, .20), (24, -.02), (0, -.10, 1)], V, tc=S, kind="satin", ridge=.004, off=.008, tw=.003, pat="brocade")
    o.head.tube([o.hd(0, .070, -.01) + (.084,), o.hd(0, .13, -.022) + (.064,), o.hd(0, .20, -.05) + (.042,), o.hd(0, .27, -.10) + (.020,), o.hd(0, .30, -.14) + (.003,)], 12, 12, up=(1, 0, 0), col=I, col2="#cfc2dc", kind="satin")
    with both(o.head):
        q, n = o.Hm.at(92, .48, .032); q, n = q[0], A([1, .05, .25]); n /= np.linalg.norm(n); u = A([0, 1, 0]); w = np.cross(u, n); P = []
        for i in range(30): t = i * .42; r = .054 * (1 - i / 34.); P.append(tuple(q + u * np.cos(t) * r + w * np.sin(t) * r + n * (.004 + .018 * i / 30)) + (.0058 * (1 - i / 42.),))
        o.head.tube(P, 6, 60, up=tuple(n), col=S, kind="metal"); o.head.gem(q + n * .020, n, r=.007, col="#c8a0ff", setting=None, glow=1.)
        for k in range(3): o.tassel(o.head, q + A([0, -.056 - .002 * k, .016 * (k - 1)]), ln=.07 + .05 * k, col=V, cap=S)
    o.shirt(V, kind="cloth", pat="brocade", tc="#8a74b8", tm=0); o.sleeves(I, v1=1.2, puff=.008, kind="satin")
    with both(o.chest): o.chest.wrap(o.A, 1.05, lambda a: 1.86 + .44 * point(a, 180, 120), off=lambda a, v: .010 + .085 * ss(1.0, 2.0, v) * (1.15 - .85 * np.cos(np.radians(a))), nu=20, nv=10, col=I, col2="#d4c8e0", kind="satin", tc=S, tw=.008, back=True, edges="b", bone={"elbow_*": 1.})
    for sg in (1, -1): o.chest.panel(o.T, [(sg * 2, .18, 1), (sg * 6, .50), (sg * 22, .80), (sg * 26, .95, 1), (sg * 54, .90), (sg * 76, .64), (sg * 80, .42), (sg * 66, .18, 1)], off=.009 + .002 * (sg > 0), col=I, tc=S, tw=.007, kind="satin")
    o.chest.wrap(o.T, .16, .94, 72, 288, off=.008, nu=24, nv=9, col=I, kind="satin", edges="")
    o.coat(I, col2="#cfc2dc", gp=2., length=.98, a0=12, flare=.17, split=False, folds=15, amp=.011, kind="satin", tc=S, tw=.007, hem=lambda a: .96 + 0 * a); o.coat(V, length=.58, a0=40, flare=.14, split=False, off=.022, folds=12, amp=.010, kind="cloth", tc=S, tw=.005, pat="brocade", hem=lambda a: .70 + .3 * point(a, 180, 130))
    o.belt(V, v=.23, w=.075, buckle=None, off=.018, kind="satin", tc=S); o.chest.gem_on(o.T, 0, .23, off=.026, r=.012, col="#c8a0ff", setting=S); o.collar(V, h=.10, gap=26, lean=.4, tc=S, kind="cloth")
    for a in (-30, -10, 14, 34): q = o.T.at(a, .15, .030)[0][0]; o.tassel(o.chest, q, ln=.16, col=S, cap=S, bone=o.SK)
    o.gloves(V, cuff=S, tc="#c8a0ff", v0=1.62, pat="filigree", point_=.1); o.trousers("#3c3058", kind="cloth"); o.boots("#d8cede", top=1.50, tc=S, sole=V, kind="satin", toe=S)


def tollkeeper(o):
    """A bronze face with no mouth under a spiked halo, and scales like the coins of sixteen doors."""
    B, T, D = "#b8824a", "#1f6a68", "#5a3c28"
    o.hood(T, open_=62, peak=.02, off=.012, kind="cloth", pat="brocade", tc=GOLD); o.mask([(0, .90, 1), (30, .84), (56, .64), (52, .36), (32, .06), (0, -.08, 1)], B, ridge=.010, off=.014, rw=26, pat="none")
    o.slit([(8, .55, 1), (20, .60), (36, .57, 1), (22, .51)]); o.slit([(4, .72, 1), (18, .76), (40, .68, 1), (40, .65, 1), (18, .72), (4, .68, 1)], col=GOLD, kind="metal", up=.003); o.head.gem_on(o.Hm, 0, .78, off=.030, r=.010, col="#5af0d8", setting=GOLD); o.slit([(-10, .19, 1), (10, .19, 1), (10, .172, 1), (-10, .172, 1)], col=GOLD, kind="metal", sym=False, up=.002)
    c = A(o.hd(0, .030, -.070))
    for i in range(16): x = np.radians(-30 + 16 * i); d = A([np.cos(x), np.sin(x), 0]); o.head.blade([tuple(c + d * .100) + (.011, .004), tuple(c + d * .145) + (.012, .004), tuple(c + d * (.205 if i % 3 == 0 else .172)) + (.001, .001)], (0, 0, 1), n=6, col=B, col2=GOLD, kind="metal", tc=GOLD, tw=.002)
    t = np.radians(np.linspace(-34, 214, 25)); o.head.tube([tuple(c + A([np.cos(x), np.sin(x), .03]) * [.128, .128, .2]) + (.005,) for x in t], 6, 36, up=(0, 0, 1), col=GOLD, kind="metal")
    o.shirt(T, kind="cloth", pat="brocade", tc="#3a9a90", tm=0); o.sleeves(T, kind="cloth", pat="brocade", tc="#3a9a90", tm=0)
    o.breast(B, GOLD, pat="scale", low=.12, high=.84, ridge=.002); o.collar(T, h=.11, gap=28, lean=.4, tc=GOLD, kind="cloth", pat="brocade"); o.chest.wrap(o.c.collar(low=.86, h=.05, lean=1.1, r0=.085, rz=.080), 0, lambda a: 1 + .35 * peaks(a, 30), off=.014, nu=48, nv=3, col=GOLD, kind="metal", pat="filigree", tc=B, tw=.004, back=True, bone={"chest": 1.})
    for k, ln in enumerate((.38, .28, .18)):
        S = o.c.skirt(top=.16, length=ln, flare=.045, off=.014 + .004 * k); m = 14
        for i in range(m):
            a = (i + (k % 2) * .5) * 360 / m; P, N = S.at(a, .86, .004); o.chest.panel(S, [(a - 10, 0, 1), (a + 10, 0, 1), (a + 11, 1., 1), (a, 1.08), (a - 11, 1., 1)], off=.002, thick=.0022, res=.04, col=T if k == 0 else B, tc=GOLD, tw=.0035, kind="cloth" if k == 0 else "metal", back=True, bone=o.SK, sway=.06); o.chest.stud(P[0], N[0], .0075 if k else .006, col=GOLD, bone=o.SK)
    o.belt(D, v=.19, w=.036, buckle=None, gem="#5af0d8", tc=GOLD, off=.032); o.coat(T, length=.84, a0=86, flare=.15, kind="cloth", pat="brocade", tc=GOLD, tw=.008, off=.010)
    o.pauldron(B, GOLD, n=4, pat="scale", r=(.064, .062, .054), drop=.13); o.gloves(D, cuff=B, tc=GOLD, v0=1.34, pat="scale", plates=B); o.trousers("#1c3e40", kind="cloth"); o.cuisse(B, GOLD, pat="scale"); o.knee(B, GOLD, gem="#5af0d8"); o.boots(D, top=1.12, tc=GOLD, plate=B, ptc=GOLD, pat="none")


def stormcrag(o):
    """Highland plate in hard crags, great swept ram horns, a wolf mantle, lightning still in the seams."""
    W, N, B, E, F = "#62708c", "#2a3350", "#b8854a", "#9ae0ff", "#8c8a94"
    o.head.wrap(o.Hm, lambda a: .58 - .40 * ss(60, 120, np.abs((a + 180) % 360 - 180)), .985, off=.012, nu=28, nv=8, col=W, tc=B, tw=.005, kind="metal", edges="t", back=True); o.mask([(0, .94, 1), (26, .80), (64, .74, 1), (46, .58, 1), (14, .54), (8, .30), (0, .24, 1)], W, tc=B, ridge=.018, off=.016)
    o.close(o.Hm, .985, .012, col=W, kind="metal")
    o.head.line(o.Hm, [(0, .86), (4, .74), (-3, .66), (0, .52)], off=.038, r=.0025, col=E, kind="glow", glow=1.)
    o.horns([(.074, .060, .000, .022), (.122, .086, -.030, .021), (.158, .060, -.080, .018), (.160, -.005, -.092, .014), (.146, -.045, -.048, .010), (.150, -.035, .005, .0055), (.170, -.005, .030, .001)], "#4a4048", "#d8c8a8", n=28, sides=8, gp=1.); o.horns([(.052, .104, .020, .012), (.070, .155, -.010, .009), (.066, .210, -.050, .001)], "#4a4048", "#d8c8a8", n=10)
    o.shirt(N, kind="cloth", pat="quilt"); o.sleeves(N, kind="cloth", pat="quilt"); o.breast(W, B, pat="hammer", ridge=.016, low=.10, bulge=.002)
    with both(o.chest): o.chest.panel(o.T, [(2, .74, 1), (34, .86, 1), (70, .66, 1), (54, .58, 1), (22, .62, 1), (2, .56, 1)], off=.019, ridge=.010, col="#7c8aa8", tc=B, tw=.004, kind="metal")
    for q in ([(0, .54), (6, .46), (-4, .38), (3, .30), (0, .18)], [(6, .52), (24, .50), (30, .42), (52, .44)], [(-6, .52), (-24, .50), (-30, .42), (-52, .44)]): o.chest.line(o.T, q, off=.0225, r=.0024, r1=.001, n=24, col=E, kind="glow", glow=1.)
    o.chest.gem_on(o.T, 0, .66, off=.034, r=.014, col=E, setting=B, glow=1.4, sides=6, long=1.4); o.collar(W, h=.09, gap=30, lean=.4, tc=B, kind="metal")
    o.shingle(o.chest, o.c.collar(low=.88, h=.08, lean=1.0, back=.4), [0., -.001], 13, 34, 326, -.10, .016, "#5c5a66", "#d8d8e0", off=.014, flare=.006, kind="hair", bone={"chest": .85, "neck": .15}); 
    with both(o.chest): o.shingle(o.chest, o.c.cape(top=.94, length=.30, width=.17, flare=.04, depth=.105, trail=.03, folds=0, amp=0), [.0, .22, .44], 17, 4, 92, .10, .018, "#5c5a66", "#d8d8e0", off=.004, flare=.016, kind="hair", bone={"chest": 1.})
    o.cape(N, tc=B, kind="cloth", pat="brocade", length=.92, width=.15, flare=.10, depth=.104, top=.90, folds=4, hem=lambda a: .84 + .16 * peaks(a, 45)); o.tassets(W, B, [(16, .24), (52, .30), (92, .30), (134, .24)], pat="hammer"); o.coat(N, length=.50, a0=34, flare=.10, kind="cloth", tc=B, tw=.006); o.belt("#3a2c2a", v=.20, w=.040, buckle=None, gem=E, tc=B, off=.024)
    o.pauldron(W, B, n=3, pat="hammer", r=(.074, .072, .064), tip=.5, gem=E)
    with both(o.chest, SH):
        for z, l in ((.030, .060), (-.012, .095)): c = o.H.sh + A([.030, .050, z]); o.chest.blade([tuple(c) + (.018, .012), tuple(c + A([.5, .6, -.1]) * l) + (.013, .009), tuple(c + A([.6, 1.15, -.3]) * l) + (.002, .002)], (0, 0, 1), n=6, col=W, col2="#b8c8e0", kind="metal")
    o.gloves("#2c2c3a", cuff=W, tc=B, v0=1.26, pat="hammer", plates=W, knuckle=E); o.elbow(W, B, spike=.05); o.trousers(N, kind="cloth", pat="quilt"); o.cuisse(W, B, pat="hammer"); o.knee(W, B, gem=E, r=.054); o.boots("#2c2c3a", top=1.12, tc=B, cuff=F, plate=W, ptc=B, pat="hammer")


def hollow_choir(o):
    """One of thirteen singers: a porcelain face with an open mouth, organ pipes for a halo, surplice over black glass."""
    K, I, S, E, Po = "#1c1a24", "#efe8dc", "#c8d0e0", "#ffb8d8", "#f4efe8"
    o.head.wrap(o.Hm, lambda a: .70 - .70 * ss(40, 80, np.abs((a + 180) % 360 - 180)), .985, off=.010, nu=30, nv=10, col=K, kind="metal", tc=S, tw=.004, edges="t", back=True); o.mask([(0, .90, 1), (32, .82), (54, .60), (48, .34), (30, .06), (0, -.06, 1)], Po, tc=S, kind="bone", ridge=.005, off=.012, rw=44, tw=.0035)
    o.slit([(9, .55, 1), (21, .57), (35, .52, 1), (21, .525)]); o.slit([(0, .26), (9, .20), (6, .09), (0, .06), (-6, .09), (-9, .20)], sym=False)
    with both(o.head): o.head.line(o.Hm, [(21, .51), (22, .34), (19, .20), (17, .06)], off=.0185, r=.0022, r1=.0008, col="#c84a7a", kind="glow", glow=.25)
    for i in range(11):
        k = i - 5; x = k * .030; hgt = .125 + .105 * (1 - abs(k) / 5.) ** .8; z = -.115 + .0016 * k * k; o.head.tube([o.hd(x * .85, -.03, z) + (.0085,), o.hd(x, .04, z) + (.0098,), o.hd(x * 1.12, .04 + hgt, z - .012) + (.0098,)], 8, 4, up=(0, 0, 1), col=S, col2="#eef2fa", kind="metal"); o.head.gem(o.hd(x * 1.12, .04 + hgt, z - .012), (0, 1, 0), r=.0075, h=.001, col=E, setting=None, glow=1.2, up=(0, 0, 1))
    o.head.tube([o.hd(x, .050 - .9 * x * x, -.100 + .9 * x * x) + (.005,) for x in np.linspace(-.165, .165, 11)], 6, 24, up=(0, 1, 0), col=GOLD, kind="metal")
    o.shirt(K, kind="metal", pat="scale", tc=S); o.sleeves(K, kind="leather", pat="quilt"); o.breast(K, S, pat="filigree", ridge=.010, low=.10)
    with both(o.chest):
        for i in range(5): o.chest.line(o.T, [(4 + i * .5, .30 + i * .085), (22, .34 + i * .085), (44 - i * 2, .28 + i * .095)], off=.020, r=.0046, r1=.0018, col=I, kind="bone")
    o.chest.gem_on(o.T, 0, .80, off=.022, r=.013, col=E, setting=S, glow=1.3); o.collar(I, h=.12, gap=30, lean=.6, tc=S, kind="cloth", back=.2, pat="brocade")
    o.coat(K, length=.94, a0=30, flare=.15, tc=S, tw=.005, kind="cloth", hem=lambda a: .74 + .26 * peaks(a, 36, 12)); o.coat(I, length=.66, a0=46, flare=.16, off=.022, folds=10, amp=.012, kind="cloth", tc=S, tw=.010, pat="brocade", hem=lambda a: .84 + .16 * point(a, 170, 100)); o.tabard(I, S, .40, pat="brocade", w=15); o.belt(S, v=.20, w=.022, kind="metal", buckle=None, gem=E, off=.030)
    with both(o.chest): o.chest.wrap(o.A, .42, lambda a: 1.10 + .34 * point(a, 180, 120), off=lambda a, v: .010 + .060 * ss(.4, 1.3, v) * (1.15 - .85 * np.cos(np.radians(a))), nu=18, nv=8, col=I, kind="cloth", tc=S, tw=.008, back=True, edges="b", bone={"shoulder_*": .85, "elbow_*": .15})
    o.pauldron(K, S, n=3, tip=.5, r=(.064, .062, .056), gem=E); o.gloves(K, cuff=K, tc=S, v0=1.28, plates=I, pat="filigree", point_=.3); o.trousers(K, kind="leather"); o.cuisse(K, S); o.knee(I, S, r=.046, gem=E); o.boots(K, top=1.10, tc=S, plate=K, ptc=S, toe=S)


def hushweave(o):
    """Stillreed: a wide sedge hat under its own hat-band of moss, eel-trap baskets for shoulders, a quilted felt
    coat laid with willow leaves, wrapped felt soles. Nothing on it can ring: no metal at all."""
    R, R2, F, F2, M, W, G = "#cfb26a", "#96793e", "#9aa890", "#6d7f6c", "#7f9a48", "#8fa06a", "#8dffb4"
    # the hat: a low cone, wider behind, its rim bound with rope and weighted with small stones
    c = o.H.head + .105; Y = lambda v: c + .150 - .148 * np.maximum(v, 0) ** 1.12
    hat = Surf(lambda a, v: np.stack([np.sin(a) * (.006 + .214 * v), Y(v) + (.006 * np.cos(2 * a) + .022 * np.cos(a)) * v, np.cos(a) * (.006 + .206 * v) - .014 - .020 * v], 1), lambda a, v: np.stack([np.sin(a) * .02, 0 * a + c - .02, np.cos(a) * .02], 1), .16, .26)
    o.head.wrap(hat, 0, 1., off=0, nu=56, nv=12, col=R, col2=R2, gp=1.6, kind="cloth", pat="feather", tc=R2, tw=.010, tm=0, edges="b", back=True)
    for v in (.30, .52, .74): o.head.tube([tuple(hat.at(a, v, .003)[0][0]) + (.0026,) for a in range(-180, 181, 10)], 5, 72, col=R2, kind="cloth")
    for a in range(-180, 180, 20): o.head.tube([tuple(hat.at(a, v, .002)[0][0]) + (.0019,) for v in (.06, .3, .55, .8, 1.)], 4, 9, col="#d8bf7c", kind="cloth")
    o.head.tube([tuple(hat.at(a, 1., .0)[0][0]) + (.0062,) for a in range(-180, 181, 8)], 6, 90, col="#9c8448", kind="cloth")
    r = np.random.default_rng(7)
    for i in range(26):                                                     # moss and two marsh reeds in the band
        a = -180 + i * 14 + r.random() * 8; q, n = hat.at(a, .26 + .10 * r.random(), .004); q, n = q[0], n[0]; o.head.blade([tuple(q) + (.010, .006), tuple(q + n * .012 + A([np.sin(np.radians(a)) * .012, -.004, np.cos(np.radians(a)) * .012])) + (.012, .006), tuple(q + n * .010 + A([np.sin(np.radians(a)) * .030, -.018, np.cos(np.radians(a)) * .030])) + (.002, .001)], n, n=5, col="#4f6a34", col2=M, kind="satin")
    for x, h, l in ((.050, .190, .16), (.064, .150, .13)):
        q = hat.at(118, .32, .004)[0][0]; o.head.tube([tuple(q) + (.0022,), tuple(q + [x * .5, h * .5, -.03]) + (.0018,), tuple(q + [x, h, -.075]) + (.0014,)], 5, 10, col="#8a9a52", kind="cloth", sway=.06); e = q + A([x, h, -.075]); o.head.tube([tuple(e - [0, .034, -.012]) + (.0065,), tuple(e - [0, .010, -.004]) + (.0078,), tuple(e + [.002, .012, -.004]) + (.003,)], 7, 7, col="#5a3a22", kind="cloth", sway=.06)
    with both(o.head): o.head.tube([o.hd(.088, .040, -.012) + (.0026,), o.hd(.084, -.040, .002) + (.0024,), o.hd(.056, -.112, .034) + (.0022,), o.hd(.0, -.142, .046) + (.0022,)], 5, 16, col=F2, kind="leather")
    # felt, quilted and lapped to one side, closed with wooden toggles
    o.shirt(F2, kind="cloth", pat="quilt"); o.sleeves(F, kind="cloth", v1=1.7, puff=.012, cuff=.006, pat="quilt")
    o.chest.panel(o.T, [(-12, .94, 1), (22, .95, 1), (50, .88), (76, .64), (80, .42), (70, .18, 1), (-20, .16, 1), (-34, .40), (-30, .72)], off=.010, col=F, tc=R, tw=.006, tm=0, kind="cloth", pat="quilt"); o.chest.wrap(o.T, .16, .95, 72, 306, off=.0085, nu=26, nv=9, col=F, kind="cloth", pat="quilt", edges="")
    for v in (.34, .48, .62, .76):
        q, n = o.T.at(-27 + 10 * (v > .7), v, .021); q, n = q[0], n[0]; o.chest.tube([tuple(q - [.017, .004, 0]) + (.0030,), tuple(q) + (.0052,), tuple(q + [.017, .004, 0]) + (.0030,)], 7, 8, up=tuple(n), col="#8a6238", col2="#c09a62", kind="bone"); o.chest.line(o.T, [(-18, v), (-30 + 10 * (v > .7), v + .004)], off=.018, r=.0018, col=R2, kind="cloth")
    # willow leaves, three rows, soft as feathers
    for k, (ln, cl, c2) in enumerate(((.52, "#5f7446", W), (.38, "#7f9258", "#bcc78c"), (.24, "#a3b06c", "#dde0b0"))):
        S = o.c.skirt(top=.17, length=ln, flare=.11 + .015 * k, off=.014 + .005 * k, back=.35); m = 17
        for i in range(m): a = (i + (k % 2) * .5) * 332 / m + 20; o.chest.panel(S, [(a - 7, 0, 1), (a + 7, 0, 1), (a + 10, .42), (a + 6, .78), (a, 1., 1), (a - 6, .78), (a - 10, .42)], off=.002, res=.030, thick=.002, ridge=.0014, rw=5, col=cl, col2=c2, kind="satin", back=True, bone=o.SK, sway=.20)
    o.belt(R2, v=.185, w=.050, off=.030, kind="cloth", pat="feather", buckle=None, tc=R, tm=0); o.chest.line(o.T, [(a, .185 + .02 * np.sin(a * .12)) for a in range(-180, 181, 12)], off=.037, r=.0038, col=R, kind="cloth", n=80)
    for a, ln in ((-24, .22), (-17, .17)): o.chest.tube([tuple(o.T.at(a, .18, .036)[0][0]) + (.0036,), tuple(o.T.at(a + 3, .18, .044)[0][0] - [0, ln * .5, 0]) + (.0034,), tuple(o.T.at(a - 2, .18, .042)[0][0] - [0, ln, 0]) + (.0058,)], 6, 12, col=R, kind="cloth", bone=o.SK, sway=.15)
    # shoulders: open-mouthed eel traps woven from withies
    def trap(side_len):
        H = o.H; c0 = H.sh + A([.002, .010, 0]); D = o.c.cap(c0, (.55, .83, 0), (.83, -.55, 0), (.082, .080, .074)); o.chest.wrap(D, .03, 1.06, off=0, nu=26, nv=8, col=R2, col2="#5a4826", kind="cloth", pat="feather", bone=SH, edges="b", back=True)
        for v in (.24, .46, .68, .90, 1.06): o.chest.tube([tuple(D.at(a, v, .003)[0][0]) + (.0034 if v < 1 else .0058,) for a in range(-180, 181, 15)], 5, 48, col=R if v < 1 else "#d8bf7c", kind="cloth", bone=SH)
        for a in range(-180, 180, 24): o.chest.tube([tuple(D.at(a, v, .004)[0][0]) + (.0030,) for v in (.05, .3, .6, .9)] + [tuple(D.at(a, 1.22, .010 + side_len)[0][0]) + (.0018,)], 5, 12, col="#d8bf7c", col2=R2, kind="cloth", bone=SH)
    with both(o.chest, SH): trap(.012)
    with both(o.chest, SH): o.shingle(o.chest, o.A, [.22, .36, .50], 34, -90, 90, .085, .017, "#5f7446", "#b9c48c", off=.014, flare=.016, kind="satin", bone=SH)
    o.chest.wrap(o.c.collar(low=.87, h=.070, lean=.45, r0=.088, rz=.084), -.5, 1.0, off=lambda a, v: .010 + .004 * np.sin(np.radians(a) * 4 + v * 7), nu=36, nv=7, col="#8b9d70", col2=F2, kind="cloth", pat="quilt", back=True, bone={"chest": 1.})
    q = o.T.at(52, .12, .062)[0][0]; o.chest.gem(q, (0, .1, 1), r=.017, h=.012, col=G, setting="#8a7038", glow=1.1, sides=10, bone={"hips": 1.}); o.chest.tube([tuple(q + [0, .046, -.016]) + (.0022,), tuple(q + [0, .020, 0]) + (.0022,)], 4, 4, col=R, kind="cloth", bone={"hips": 1.})
    o.gloves("#6a5a3a", cuff=R2, tc=R, tm=0, pat="feather", cuffkind="cloth", v0=1.34, point_=.10, kind="cloth"); 
    with both(o.hands):
        for v in (1.42, 1.56, 1.70): o.hands.tube([tuple(o.A.at(a, v, .017 - .004 * (v - 1.4) / .3)[0][0]) + (.0026,) for a in range(-180, 181, 20)], 5, 30, col=R, kind="cloth", bone={"elbow_*": 1.})
    o.trousers("#7b8a78", kind="cloth", loose=.014, pat="quilt")
    with both(o.legs):
        for i in range(5): o.legs.panel(o.G, [(-44, .30 + .10 * i, 1), (44, .30 + .10 * i, 1), (52, .37 + .10 * i), (0, .47 + .10 * i, 1), (-52, .37 + .10 * i)], off=.018 - .001 * i, thick=.003, res=.022, col="#7f9258", col2="#c4cd94", kind="satin", back=True)
    o.boots("#8f947e", top=1.20, tc=R, tm=0, cuff="#6d7f6c", sole="#c2bba4", wedge=True, kind="cloth", pat="quilt", flare=.012)
    with both(o.feet):
        for i in range(7): v = 1.34 + .085 * i; o.feet.tube([tuple(o.G.at(a, v + .030 * np.sin(np.radians(a)), .013)[0][0]) + (.0040,) for a in range(-180, 181, 24)], 5, 26, col="#cfc4a0" if i % 2 else R, kind="cloth")


def wakeglass(o):
    """Candlewake: black plates out of the kiln, amber glaze run over every shoulder and set in drips, a tall
    bottle-necked collar with the fire showing in its throat, and a crown of nine candles that never burn down."""
    K, K2, Am, Hot, Wx, I = "#8c6456", "#947a68", "#e8932a", "#ffc45a", "#f0dfb4", "#6a5446"
    Gl = dict(kind="metal", col2="#96482a", gp=2.6, glow=.030)      # smoked glass: dark, glossy, a warm light somewhere behind it
    # crown: an iron band, wax run down over it, nine candles, the middle one tall
    o.head.wrap(o.Hm, lambda a: .62 - .10 * ss(30, 120, np.abs((a + 180) % 360 - 180)), lambda a: .74 - .08 * ss(30, 120, np.abs((a + 180) % 360 - 180)), off=.020, nu=44, nv=3, col=K2, tc=Am, tw=.004, kind="metal", pat="hammer", back=True)
    r = np.random.default_rng(5)
    for i in range(9):
        a = (i - 4) * 38; b = np.radians(a); near = 1 - abs(i - 4) / 4.; q = o.Hm.at(a, .70 - .07 * float(ss(30, 120, abs(a))), .030)[0][0]; h = .040 + .055 * near ** 1.5; lean = A([np.sin(b) * .010, 0, np.cos(b) * .006])
        o.head.tube([tuple(q - [0, .016, 0]) + (.0125,), tuple(q) + (.0135,), tuple(q + lean * .5 + [0, h * .6, 0]) + (.0100,), tuple(q + lean + [0, h, 0]) + (.0092,), tuple(q + lean + [0, h - .003, 0]) + (.0050,)], 9, 12, up=(0, 0, 1), col=Wx, col2="#ffe9b8", kind="satin", glow=.03, glow2=.22)
        for k in range(2): g = b + (k - .5) * 1.7; e = A([np.sin(g), 0, np.cos(g)]); l = .022 + .030 * r.random(); o.head.tube([tuple(q + lean * .6 + e * .0095 + [0, h * .72, 0]) + (.0022,), tuple(q + e * .0125 + [0, h * .35, 0]) + (.0024,), tuple(q + e * .0135 + [0, h * .35 - l * .8, 0]) + (.0038,)], 6, 9, col=Wx, kind="satin")
        t = q + lean + A([0, h, 0]); f = .020 + .020 * near; o.head.tube([tuple(t) + (.0008,), tuple(t + [0, .006, 0]) + (.0010,)], 4, 3, col="#1a1010", kind="cloth"); o.head.tube([tuple(t + [0, .004, 0]) + (.0022,), tuple(t + [0, .004 + f * .30, 0]) + (.0074 + .003 * near,), tuple(t + [.001, .004 + f * .62, 0]) + (.0050,), tuple(t + [.002, .004 + f * 1.25, -.002]) + (.0004,)], 8, 12, up=(0, 0, 1), col="#ff8a1e", col2="#fff2b0", kind="glow", glow=1.6, glow2=2.4, sway=np.repeat(.012 * np.linspace(0, 1, 12), 8))
    def run(p, surf, a, v0, v1, w, off, bone=None, top=.7):
        """One tongue of amber glaze: thick, bright and round at the end."""
        t = np.linspace(0, 1, 6); P, N = surf.at(a + 3 * np.sin(t * 5 + a), v0 + (v1 - v0) * t, off); kw = {} if bone is None else {"bone": bone}; p.blade([tuple(q) + (w * f, .0045 * g) for q, f, g in zip(P, (1.3, 1.1, .8, .7, .95, .10), (.7, .8, .9, 1.1, 1.8, .5))], N[2], n=13, col=Hot, col2=Am, kind="gem", glow=.10, glow2=.42, gp=.9, **kw)
    o.shirt("#7a5648", kind="leather", pat="quilt"); o.sleeves("#7a5648", kind="leather", pat="quilt")
    o.breast(K, Am, pat="hammer", ridge=.006, bulge=.010, low=.10, high=.88, waist=.32, tw=.004, **Gl)
    with both(o.chest):
        for a, v1, w in ((8, .52, .010), (17, .40, .012), (27, .56, .009), (37, .46, .012), (48, .60, .009)): run(o.chest, o.T, a, .86 - .001 * abs(a - 25), v1, w, .020)
        # the bottle neck
    C = o.c.collar(low=.88, h=.122, lean=.06, r0=.098, rz=.096, back=.25); o.chest.wrap(C, -.25, lambda a: .84 + .16 * ss(40, 150, np.abs((a + 180) % 360 - 180)), 26, 334, off=lambda a, v: .006 + .022 * ss(.5, -.2, v) + .012 * ss(.8, 1., v), nu=44, nv=10, col=K, tc=Am, tw=.006, kind="metal", pat="hammer", back=True, bone={"chest": 1.})
    o.chest.wrap(C, .0, .78, 24, 336, off=-.004, nu=36, nv=5, col="#ff7a1e", col2="#5a1c08", kind="glow", glow=.55, edges="", lip=False, back=True, bone={"chest": 1.})
    for a in (44, 70, 98, 130, 160, 196, 226, 258, 288, 314): run(o.chest, C, a, .95, .45 - .3 * ((a * 7) % 10) / 10., .010, .026, bone={"chest": 1.})
    # shoulders: domes like kiln tops, glaze running off them
    def kiln():
        H = o.H; D = o.c.cap(H.sh + A([.004, .000, 0]), (.50, .87, 0), (.87, -.50, 0), (.096, .092, .084))
        for i, v in ((2, .40), (1, .24), (0, .08)): o.chest.wrap(o.A, v, lambda a, v=v: v + .20 + .02 * np.sin(np.radians(a) * 3), -124, 124, off=lambda a, vv, i=i, v=v: .014 + .005 * (2 - i) + .012 * ss(v, v + .24, vv), nu=22, nv=4, col=K if i % 2 == 0 else K2, tc=Am, tw=.0035, pat="hammer", bone=SH, back=True, **Gl)
        o.chest.wrap(D, .03, 1.02, off=0, nu=30, nv=8, col=K, tc=Am, tw=.005, pat="hammer", bone=SH, back=True, **Gl)
        q, n = D.at(0, .02, .0); q, n = q[0], n[0]; o.chest.tube([tuple(q - n * .010) + (.030,), tuple(q + n * .014) + (.021,), tuple(q + n * .034) + (.018,), tuple(q + n * .040) + (.022,), tuple(q + n * .038) + (.013,)], 14, 14, up=(0, 0, 1), col=K2, kind="metal", bone=SH); o.chest.gem(q + n * .036, n, r=.014, h=.004, col=Hot, setting=None, glow=1.8, sides=12, bone=SH)
        for a, v1, w in ((-150, .80, .011), (-104, 1.0, .013), (-62, .84, .010), (-20, 1.06, .014), (24, .88, .011), (66, 1.04, .013), (112, .82, .010), (158, .96, .012)): run(o.chest, D, a, .22, v1, w, .0035, bone=SH)
    with both(o.chest, SH): kiln()
    o.coat("#6e4a3c", length=.72, a0=34, flare=.13, tc=Am, tw=.006, kind="leather", col2="#a04c22", gp=2.4, hem=lambda a: .80 + .20 * peaks(a, 24, 6)); o.tassets(K, Am, [(20, .24), (56, .29), (94, .30), (134, .26)], pat="hammer")
    SKT = o.c.skirt(top=.15, length=.29, flare=.055, off=.030)
    with both(o.chest, o.SK):
        for a in (16, 25, 52, 62, 90, 99, 130): run(o.chest, SKT, a, .02, .40 + .04 * (a % 7), .008, .004, bone=o.SK)
    o.belt(I, v=.20, w=.036, tc=Am, buckle=None, off=.024); o.chest.gem_on(o.T, 0, .20, off=.034, r=.017, col=Hot, setting=K2, glow=1.5, sides=12)
    o.gloves("#7a5648", cuff=K, tc=Am, v0=1.24, pat="hammer", plates=K, knuckle=Hot, flare=.020); o.elbow(K, Am, pat="hammer")
    with both(o.hands, {"elbow_*": 1.}):
        for a, v1 in ((-70, 1.56), (-24, 1.68), (22, 1.52), (70, 1.64)): run(o.hands, o.A, a, 1.27, v1, .0075, .023, bone={"elbow_*": 1.})
    o.trousers("#7a5648", kind="leather"); o.cuisse(K, Am, pat="hammer", **Gl); o.knee(K, Am, gem=Hot, r=.056)
    with both(o.legs):
        for a, v1 in ((-14, .52), (10, .62), (34, .50), (56, .58)): run(o.legs, o.G, a, .27, v1, .010, .017)
    o.boots("#3c3030", top=1.08, tc=Am, plate=K, ptc=Am, pat="hammer", sole="#120e10", toe=K2)
    with both(o.feet):
        for a, v1 in ((-30, 1.44), (-6, 1.58), (20, 1.40), (42, 1.52)): run(o.feet, o.G, a, 1.10, v1, .0085, .020)


def reefbound(o):
    """Nevertide: a captain's coat cut from a sail, a breastplate that was a ship (clinker planks on curved ribs),
    a tricorne gone to reef, and one whole shoulder of living coral."""
    S, S2, T, Co, Co2, Wd, Wd2, Br, Bl = "#efe4cc", "#c9b896", "#2b8f92", "#f2705a", "#ffc2a0", "#8a5a38", "#c08a56", "#c9a04a", "#7be8ff"
    r = np.random.default_rng(12)
    def coral(p, at, d, size, col=Co, col2=Co2, bone=None, depth=3, w=.0095):
        """A branching head of coral: every branch forks, thins, and ends in a pale round tip."""
        at, d = A(at), A(d) / np.linalg.norm(d); kw = {} if bone is None else {"bone": bone}
        side = np.cross(d, A([.3, .2, 1.])); side /= np.linalg.norm(side); m = at + d * size * .5 + side * size * .10 * (r.random() - .5) * 2; e = at + d * size
        p.tube([tuple(at) + (w,), tuple(m) + (w * .84,), tuple(e) + (w * .72 if depth else w * .62,)] + ([] if depth else [tuple(e + d * w * .5) + (w * .25,)]), 7, 7, col=col, col2=col2 if depth < 2 else col, kind="bone", glow2=.10 if depth == 0 else 0., **kw)
        if depth:
            for k in range(3 if depth == 3 else 2):
                g = r.random() * 6.28 + k * 2.4; up = np.cross(side, d); n = d + (side * np.cos(g) + up * np.sin(g)) * (.75 + .25 * r.random()); coral(p, e - d * size * .1 * k, n, size * (.66 + .16 * r.random()), col, col2, bone, depth - 1, w * .74)
    def barnacle(p, q, n, s, bone=None):
        kw = {} if bone is None else {"bone": bone}; q, n = A(q), A(n); p.tube([tuple(q - n * .002) + (s,), tuple(q + n * s * .7) + (s * .72,), tuple(q + n * s * .95) + (s * .52,), tuple(q + n * s * .55) + (s * .30,)], 8, 7, up=(0, 0, 1) if abs(n[2]) < .8 else (0, 1, 0), col="#d9d2c0", col2="#8a8474", kind="bone", **kw)
    # tricorne: crown, brim turned up on three sides, gold lace, reef
    c = o.H.head + .105; o.hatc = c; D = o.c.cap(o.hd(0, .020, -.010), (0, 1, 0), (0, 0, 1), (.094, .078, .104)); o.head.wrap(D, .03, 1.02, off=.003, nu=30, nv=8, col=T, col2="#1c5a62", kind="cloth", edges="")
    up = lambda a: np.clip(np.cos(3 * a) * -.5 + .5, 0, 1)            # turned up between the three points (one of them in front)
    brim = Surf(lambda a, v: np.stack([np.sin(a) * (.090 + v * (.112 - .070 * up(a))), c + .026 + v * (-.012 + .092 * up(a)) , np.cos(a) * (.098 + v * (.112 - .070 * up(a))) - .012], 1), lambda a, v: np.stack([np.sin(a) * .06, 0 * a + c - .05, np.cos(a) * .06], 1), .15, .1)
    o.head.wrap(brim, 0, 1., off=0, nu=66, nv=6, col=T, kind="cloth", tc=Br, tw=.009, edges="b", back=True); o.head.wrap(D, .90, 1.0, off=.007, nu=30, nv=2, col=S, kind="cloth", tc=Br, tw=.003, edges="tb")
    q = brim.at(-62, .72, .006)[0][0]; coral(o.head, q, (-.55, .95, .10), .046, depth=3, w=.0085); coral(o.head, q + [.010, -.004, -.034], (-.45, .85, -.55), .038, col="#ffb45a", col2="#ffe6b0", depth=2, w=.0075); coral(o.head, q + [.012, -.006, .030], (-.40, .75, .55), .030, col="#d85a8a", col2="#ffc0d8", depth=2, w=.0070)
    for a, v, z in ((52, .80, .0085), (60, .66, .0065), (47, .62, .0055), (70, .84, .0060), (-20, .30, .0060), (178, .5, .008), (168, .7, .006)): p0, n0 = brim.at(a, v, .003); barnacle(o.head, p0[0], n0[0] if n0[0][1] > -.3 else -n0[0], z)
    # shirt, planked breastplate on ribs, keel down the middle
    o.shirt(S, kind="cloth"); o.sleeves(S, kind="cloth", v1=1.86, puff=.016, cuff=.014, tc=T, tw=.006)
    for k in range(6):
        v = .74 - .095 * k; L = lambda s, v=v: [(s * 0, v + .072 - .03, 1), (s * 24, v + .098 - .03), (s * 52, v + .080 - .02), (s * (80 - 1.5 * abs(k - 1)), v + .036, 1), (s * (80 - 1.5 * abs(k - 1)), v - .062, 1), (s * 52, v - .030), (s * 24, v - .020), (0, v - .052, 1)]
        with both(o.chest): o.chest.panel(o.T, L(1), off=.010 + .0012 * (k % 2) + .002 * (5 - k) / 5, thick=.005, res=.018, col=T if k in (1,) else (S if k == 3 else Wd), col2=Wd2 if k not in (1, 3) else None, tc="#5c3a22", tw=.0025, tm=0, kind="cloth")
    for k in range(6): o.chest.wrap(o.T, .17 + .105 * k, .285 + .105 * k, 82, 278, off=lambda a, v, k=k: .015 + .003 * (k % 2) + .004 * ss(.17 + .105 * k, .285 + .105 * k, v), nu=30, nv=3, col=T if k == 4 else (S2 if k == 2 else Wd), col2=Wd2 if k not in (2, 4) else None, tc="#5c3a22", tw=.0025, tm=0, kind="cloth", edges="tb")
    for a in (110, 145, 180, 215, 250): o.chest.line(o.T, [(a, .19), (a, .50), (a, .80)], off=.024, r=.0062, r1=.0048, col="#d9c49a", col2="#a88a58", kind="bone")
    with both(o.chest):
        for a, v0, v1 in ((14, .20, .80), (34, .20, .86), (54, .22, .80), (72, .26, .70)): o.chest.line(o.T, [(a + 3, v0), (a - 1, (v0 + v1) / 2), (a + 2, v1)], off=.0235, r=.0064, r1=.0050, col="#d9c49a", col2="#a88a58", kind="bone")
        for a, v in ((14, .30), (14, .50), (14, .70), (34, .34), (34, .54), (34, .74), (54, .40), (54, .62)): q, n = o.T.at(a, v, .030); o.chest.stud(q[0], n[0], .0042, col=Br)
    o.chest.line(o.T, [(0, .12), (0, .30), (0, .56), (0, .84)], off=.026, r=.0100, r1=.0060, col="#d9c49a", kind="bone"); o.chest.gem_on(o.T, 0, .84, off=.036, r=.014, col=Bl, setting=Br, glow=1.1, sides=12)
    # the sail coat, reef points and all
    o.coat(S, length=.92, a0=38, flare=.19, folds=11, amp=.013, tc=T, tw=.013, kind="cloth", hem=lambda a: .86 + .14 * point(a, 160, 90)); SK2 = o.c.skirt(top=.20, length=.92, flare=.19, off=.012, folds=11, amp=.013, pw=1.25, back=.35)
    with both(o.chest, o.SK):
        for v in (.34, .60):
            for a in range(50, 178, 14): q = SK2.at(a, v, .006)[0][0]; o.chest.tube([tuple(q) + (.0026,), tuple(q + [.002, -.030, .004]) + (.0022,), tuple(q + [.004, -.052, .006]) + (.0032,)], 5, 6, col="#b08d56", kind="cloth", bone=o.SK, sway=.2)
        o.chest.panel(SK2, [(84, .66, 1), (112, .70, 1), (108, .90, 1), (82, .84, 1)], off=.013, thick=.002, res=.03, col="#d9836a", tc=S2, tw=.004, tm=0, kind="cloth", bone=o.SK, sway=.3)
    o.collar(T, h=.085, gap=30, lean=.55, tc=Br, kind="cloth"); o.belt("#5c3a22", v=.20, w=.036, tc=Br, buckle=Br, off=.030)
    H = o.H; t = np.linspace(0, 1, 9); o.chest.tube([tuple(o.T.at(-46 + 92 * x, .205 - .055 * np.sin(np.pi * x), .040)[0][0]) + (.0048,) for x in t], 6, 40, col="#c9a86a", kind="cloth")
    # one shoulder a block and brass plate, the other all reef
    o.pauldron(T, Br, n=3, pat="none", side=1, r=(.074, .072, .064), gem=Bl)
    def reef():
        D2 = o.c.cap(H.sh + A([.004, .002, 0]), (.50, .87, 0), (.87, -.50, 0), (.086, .084, .078)); o.chest.wrap(D2, .03, lambda a: 1. + .10 * np.sin(np.radians(a) * 5), off=lambda a, v: .004 * np.sin(np.radians(a) * 7 + v * 9), nu=34, nv=9, col="#c4554c", col2="#8a3a48", kind="bone", pat="hammer", bone=SH, back=True)
        for a, v, l, cc in ((0, .10, .050, 0), (70, .34, .042, 1), (-80, .36, .044, 2), (150, .30, .046, 0), (-150, .34, .038, 1), (20, .62, .034, 2), (-30, .66, .032, 1)): q, n = D2.at(a, v, .0); coral(o.chest, q[0], n[0] + A([.12, .45, 0]), l, *((Co, Co2), ("#ffb45a", "#ffe6b0"), ("#d85a8a", "#ffc0d8"))[cc], bone=SH, depth=2 if v > .2 else 3, w=.0100 if v < .2 else .0080)
        for a, v, z in ((40, .80, .010), (-55, .84, .009), (100, .72, .008), (-110, .76, .009), (0, .92, .008)): q, n = D2.at(a, v, .002); barnacle(o.chest, q[0], n[0], z, SH)
        o.shingle(o.chest, o.A, [.26, .40, .54], 40, -100, 100, .070, .020, "#e9dcc4", "#f2a58c", off=.014, flare=.018, kind="bone", bone=SH)
    o.one_side(o.chest, reef, -1)
    o.gloves("#5c3a22", cuff=S, tc=T, v0=1.40, cuffkind="cloth", pat="none", flare=.022, plates=Wd)
    with both(o.hands, {"elbow_*": 1.}):
        for v in (1.50, 1.62, 1.74): o.hands.tube([tuple(o.A.at(a, v + .03 * np.sin(np.radians(a)), .016)[0][0]) + (.0032,) for a in range(-180, 181, 20)], 5, 30, col="#c9a86a", kind="cloth", bone={"elbow_*": 1.})
    o.trousers("#23606a", kind="cloth", loose=.010, stripe=Br); 
    with both(o.legs):
        for i in range(4): o.legs.panel(o.G, [(-40, .28 + .12 * i, 1), (46, .28 + .12 * i, 1), (50, .39 + .12 * i, 1), (-44, .39 + .12 * i, 1)], off=.013 + .001 * (i % 2), thick=.0045, res=.022, col=Wd if i != 1 else T, col2=Wd2 if i != 1 else None, tc="#5c3a22", tw=.002, tm=0, kind="cloth")
        for a in (-24, 28): o.legs.line(o.G, [(a, .26), (a, .50), (a, .76)], off=.022, r=.0048, col="#d9c49a", kind="bone")
    o.boots("#6b4428", top=1.10, tc=Br, cuff=S, sole="#2a1a12", strap="#c9a86a", plate=None, toe=Br)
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
