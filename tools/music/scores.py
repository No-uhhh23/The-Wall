"""The score of the land beyond the Wall: every piece, written out by hand.
Original music composed for The Wall (see audio/music/CREDITS.md).
Degrees are scale steps of each piece's mode: 5:2 = fifth for two beats,
1' = an octave up, 5, = an octave down, -:1 = rest, ! = accent.

The WALL MOTIF  5 1' 7 5 6  (a climb, a look back) hides in haven, vault,
castle and boss; each region otherwise has its own tune, mode, metre and band."""
from engine import *
import samples as real
if not real.available():
    raise SystemExit("Recorded instruments not found in %s: see tools/music/samples.py" % real.ROOT)
# Real players wherever there is a recording of one. Choirs, duduk, bagpipes,
# glass, bowls and the big deep drums stay synthesised (engine.py).
for _n in ("HARP PIANO HARPSI KALIMBA MARIMBA PIZZ SPICC FLUTE HORN FIDDLE CELLO CELLI STRINGS SLOWSTR TREM BRASS "
           "LOWBRASS LOWREED LOWFLUTE FRAME DOUM TEK TOM SNARE SHAKER WOOD ANVIL").split():
    globals()[_n] = getattr(real, _n)
WHISTLE, DULCIMER, CELESTA, MUSICBOX = real.SOPREC, real.ZITHER, real.CHIME, real.GLOCK


def arp(s, beat, tones, pat, step, vel=.7, pan=.5, dur=1.0):
    n = len(tones)
    for i, p in enumerate(pat):
        if p is None: continue
        s.at(beat + i * step, tones[p % n] + 12 * (p // n), dur, vel * (1.12 if i == 0 else 1) * s.t.rng.uniform(.82, 1.02),
             pan * (p / max(1, 2 * n - 1) * 2 - 1))


def pads(s, t, prog, bar0=0, bars=1, n=3, lo=55, vel=.6):
    for i, d in enumerate(prog):
        for m in t.chord(d, n, lo):
            s.at((bar0 + i * bars) * t.bpb, m, bars * t.bpb, vel)


def roots(s, t, prog, bar0=0, bars=1, o=-1, pat=((0, 1),), vel=.7):
    """pat: (beat, length) or (beat, length, steps above the root)."""
    for i, d in enumerate(prog):
        for p in pat:
            for b in range(bars):
                s.at((bar0 + i * bars + b) * t.bpb + p[0], t.deg((d - 1 if d < 6 else d - 8) + (p[2] if len(p) > 2 else 0), o), p[1], vel)


# ============================================================ THE VERDANT VALE
VALE_A = "5:2 3 | 2:.5 3:.5 5:2 | 6:2 5:.5 4:.5 | 3:3 | 1':2 7 | 6:1 5:.5 4:.5 3 | 2:2 3:.5 4:.5 | 5:3"
VALE_A2 = "5:2 3 | 2:.5 3:.5 5:2 | 6:1 1' 6 | 5:3 | 4:1.5 5:.5 6 | 5:1 4:.5 3:.5 2 | 1:3 | -:3"
VALE_B = "6:1.5 7:.5 1' | 6:3 | 5:1.5 4:.5 3 | 5:3 | 4:1.5 5:.5 6 | 4:2 2 | 5:3 | -:1 5 6"
VALE_B2 = "6 1' 2' | 3':2 1' | 2':1.5 1':.5 6 | 1':3 | 6 5 4 | 5:1.5 4:.5 2 | 1:3 | -:3"
VP_A, VP_A2 = [1, 3, 4, 1, 6, 4, 2, 5], [1, 3, 4, 1, 4, 5, 1, 1]
VP_B, VP_B2 = [4, 4, 1, 1, 4, 2, 5, 5], [4, 1, 2, 6, 4, 5, 1, 1]


def vale_day():
    """G major waltz: harp, whistle and fiddle over warm strings."""
    t = Track(104, 3, 48, 67, "ionian", 1, rev=2.2)
    harp = t.stem("harp", HARP, -6, .28, .1, 90)
    wh = t.stem("whistle", WHISTLE, -5, .35, .12, 300, pan=.15)
    fid = t.stem("fiddle", FIDDLE, -6.5, .3, .05, 180, pan=-.25)
    st = t.stem("strings", SLOWSTR, -10, .35, 0, 140)
    cel = t.stem("celli", CELLI, -9, .25, 0, 55)
    pz = t.stem("pizz", PIZZ, -11, .25, 0, 60)
    dr = t.stem("frame", FRAME, -13, .2, 0, 50)
    sh = t.stem("shaker", SHAKER, -24, .15, 0, 3000, pan=.35)
    for k, (pr, full) in enumerate([(VP_A, 0), (VP_A2, 1), (VP_B, 1), (VP_B2, 2), (VP_A, 2), (VP_A2, 0)]):
        b = k * 8
        for i, d in enumerate(pr):
            arp(harp, (b + i) * 3, t.chord(d, 3, 55), [0, 1, 2, 3, 2, 1] if i % 2 == 0 else [0, 2, 3, 4, 3, 2], .5, .7)
        pads(st, t, pr, b, 1, 3, 62, .4 + .1 * full)
        roots(cel, t, pr, b, 1, -2, ((0, 2.9),), .6)
        if full:
            roots(pz, t, pr, b, 1, -2, ((0, 1), (1, 1, 4), (2, 1, 4)), .6)
            for i in range(8):
                dr.hits((b + i) * 3, "X..o.o" if i % 2 == 0 else "X.ox.o", .5, .7)
                sh.hits((b + i) * 3, "oxooxo", .5, .6)
    wh.mel(0, VALE_A, 0, .75, orn=.3); wh.mel(24, VALE_A2, 0, .75, orn=.4)
    fid.mel(48, VALE_B, 0, .8); fid.mel(72, VALE_B2, 0, .85)
    wh.mel(72, VALE_B2, 0, .55, shift=2)
    wh.mel(96, VALE_A, 0, .8, orn=.7); fid.mel(96, "3:3 | 7,:3 | 1:2 2 | 1:3 | 3:2 4 | 4:2 1 | 7,:2 6, | 7,:3", 0, .6)
    fid.mel(120, VALE_A2, -1, .6)
    return t


def vale_night():
    """The same tune asleep: music box and low flute in G lydian."""
    t = Track(66, 3, 32, 67, "lydian", 2, rev=3.6, dly=1)
    mb = t.stem("box", MUSICBOX, -7, .4, .3, 250)
    hp = t.stem("harp", HARP, -10, .4, .15, 80)
    st = t.stem("strings", SLOWSTR, -10, .5, 0, 130, 5000)
    lf = t.stem("lowflute", LOWFLUTE, -7, .45, .2, 150, pan=-.2)
    ba = t.stem("bass", CELLI, -13, .3, 0, 45)
    t.bed("grass", -32, 3800, 7000, .5)
    pr = [1, 2, 1, 6, 4, 2, 3, 5, 1, 2, 1, 6, 4, 2, 1, 1]
    for k in (0, 16):
        pads(st, t, pr, k, 1, 4, 57, .5); roots(ba, t, pr, k, 1, -2, ((0, 2.9),), .5)
        for i, d in enumerate(pr): arp(hp, (k + i) * 3, t.chord(d, 4, 52), [0, 2, 3, None, 4, None], .5, .5)
    mb.mel(0, VALE_A, 1, .6); mb.mel(24, VALE_A2, 1, .6)
    lf.mel(48, VALE_B, -1, .8); mb.mel(57, "5:.5 3:.5 2 -:1 | -:9 | 1':.5 7:.5 5:2", 1, .4)
    lf.mel(72, VALE_B2, -1, .75); mb.mel(93, "5 3 2", 1, .4)
    return t


# ================================================================ THE DEEPWOOD
DEEP_M = "1:1.5 2:.5 3 5 | 4:1 3:.5 2:.5 1:2 | 7,:1.5 1:.5 2:1 4 | 3:3 -:1"
DEEP_M2 = "5:1.5 6:.5 7:1 5 | 6:1 5:.5 4:.5 5:2 | 4:1 3 2 7, | 1:3 -:1"


def deepwood_day():
    """E dorian, 4/4: marimba and wood in threes against fours, a reed under the leaves."""
    t = Track(84, 4, 32, 64, "dorian", 3, rev=2.0, dly=.75)
    ma = t.stem("marimba", MARIMBA, -7, .22, .12, 90)
    ka = t.stem("kalimba", KALIMBA, -10, .3, .3, 200, pan=.3)
    lr = t.stem("reed", LOWREED, -4.5, .3, .08, 90, pan=-.2)
    fl = t.stem("flute", FLUTE, -8, .4, .3, 300, pan=.25)
    ce = t.stem("celli", CELLI, -9, .3, 0, 50)
    st = t.stem("strings", SLOWSTR, -13, .4, 0, 150, 6000)
    wd = t.stem("wood", WOOD, -20, .3, .15, 200, pan=.4)
    lw = t.stem("lowwood", LOWWOOD, -16, .25, 0, 150, pan=-.35)
    fr = t.stem("frame", FRAME, -13, .2, 0, 45)
    pr = [1, 1, 4, 1, 1, 7, 4, 1]
    for k in range(4):
        b = k * 8
        for i, d in enumerate(pr):
            c = t.chord(d, 3, 52)
            arp(ma, (b + i) * 4, c, [0, 2, 1, 3, 1, 2, 0, 2] if i % 2 else [0, 2, 3, 0, 2, 3, 1, 2], .5, .72, .4)
            if k in (1, 3): arp(ka, (b + i) * 4, t.chord(d, 4, 69), [0, None, None, 2, None, None, 3, None, None, 1, None, None, 2, None, None, 3], .25, .55)
            lw.hits((b + i) * 4, "x..o..x." if i % 2 == 0 else "x..o.xo.", .5, .7)
            if k: fr.hits((b + i) * 4, "X...o.x.", .5, .65); wd.hits((b + i) * 4, "..x..x.o..x.o..x", .25, .5)
        roots(ce, t, pr, b, 1, -2, ((0, 3.8),), .6)
        if k > 1: pads(st, t, pr, b, 1, 3, 59, .5)
    lr.mel(0, DEEP_M, -1, .8); lr.mel(16, DEEP_M2, -1, .8)
    lr.mel(32, DEEP_M, -1, .85, orn=.4); fl.mel(48, DEEP_M2, 0, .7, orn=.4)
    fl.mel(64, "-:2 5:.5 6:.5 5 | 7:3 6 | -:2 5:.25 6:.25 7:.5 1' | 5:4 | -:2 7:.5 6:.5 5 | 4:3 5 | 6:1.5 5:.5 4 2 | 3:4", 0, .7, orn=.3)
    lr.mel(64, "1:4 | 3:2 2:2 | 4:3 3:.5 2:.5 | 1:4 | 1:2 3:2 | 2:4 | 4:2 6,:2 | 1:4", -1, .6)
    lr.mel(96, DEEP_M, -1, .85); fl.mel(96, DEEP_M, 0, .5, shift=2); lr.mel(112, DEEP_M2, -1, .8)
    return t


def deepwood_night():
    """E aeolian with a flat fifth: owl flute, bowed glass, a heartbeat in the roots."""
    t = Track(58, 4, 20, 52, "aeolian", 4, rev=4.2, dly=1.5)
    gl = t.stem("glass", GLASSPAD, -9, .5, 0, 150)
    ch = t.stem("choir", CHOIR_U, -10, .5, 0, 100)
    ow = t.stem("owl", LOWFLUTE, -5, .55, .35, 200, pan=.35)
    ma = t.stem("marimba", MARIMBA, -11, .35, .35, 80, pan=-.3)
    bo = t.stem("root", BOOM, -13, .3, 0, 35, 900)
    pz = t.stem("pizz", PIZZ, -14, .35, .3, 60, pan=.2)
    t.bed("leaves", -29, 900, 5000, .9)
    pr = [1, 1, 6, 6, 4, 4, 1, 1, 2, 2]
    pads(gl, t, pr, 0, 2, 4, 64, .5); pads(ch, t, pr, 0, 2, 3, 52, .5)
    for b in range(20):
        bo.hits(b * 4, "x.o.....", .5, .6)
        c = t.chord(pr[b // 2], 4, 52)
        if b % 2: arp(ma, b * 4 + 1, c, [0, 3, 2, None, 4, None], .5, .55)
        if b % 4 == 2: arp(pz, b * 4 + 2.5, c, [2, 1, 0], .5, .6)
    for b, m in ((2, "5:.5 5:2.5 -:1 b5:3 -:1"), (24, "5:.5 5:2 4:.5 3:3 -:2"), (40, "1':.5 1':2.5 7:1 b5:3 4:1 3:2"), (62, "5:.5 5:2.5 b5:1 4:3")):
        ow.mel(b, m, 1, .75)
    return t


# ================================================================ THE FROSTPEAKS
FROST_H = "1:3 5 | 4:4 | 3:3 2:.5 1:.5 | 5,:4 | 1:3 5 | 7:4 | 6:2 5:1 3 | 5:4"


def frost_day():
    """B aeolian in open fifths: a horn across the ice, glass bells, high thin strings."""
    t = Track(63, 4, 24, 59, "aeolian", 5, rev=5.0, revdark=7000, dly=1.5)
    gl = t.stem("glass", GLASS, -9, .5, .4, 500)
    hs = t.stem("high", SLOWSTR, -11, .55, 0, 400)
    hn = t.stem("horn", HORN, -4.5, .6, .15, 90, pan=-.15)
    lo = t.stem("low", CELLI, -10, .4, 0, 45)
    ce = t.stem("celesta", CELESTA, -12, .45, .35, 400, pan=.3)
    ta = t.stem("far drum", TAIKO, -15, .6, 0, 35, 1500)
    sv = t.stem("soprano", SOPRANO, -10, .6, .1, 250, pan=.2)
    t.bed("wind", -25, 350, 1600, 1.0); t.bed("ice wind", -33, 2500, 8000, 1.3)
    pr = [1, 4, 6, 5, 1, 3, 4, 5]
    for k in range(3):
        b = k * 8
        for i, d in enumerate(pr):
            r = t.deg(d - 1) % 12
            for m in (83 + (r - 83) % 12, 83 + (r + 7 - 83) % 12): hs.at((b + i) * 4, m, 4, .45 + .1 * k)
            lo.at((b + i) * 4, 35 + (r - 35) % 12, 4, .6); lo.at((b + i) * 4, 47 + (r + 7 - 47) % 12, 4, .4)
            c = t.chord(d, 4, 83)
            for x, p in ((.5, 0), (1.75, 2), (3, 1)) if i % 2 == 0 else ((0, 3), (2.25, 2)):
                if t.rng.random() < .85: gl.at((b + i) * 4 + x, c[p], 1, t.rng.uniform(.35, .65), t.rng.uniform(-.7, .7))
            if k == 1: arp(ce, (b + i) * 4, t.chord(d, 4, 71), [0, 1, 2, 3, 4, 3, 2, 1], .5, .5)
            if k and i % 2 == 0: ta.hits((b + i) * 4, "X.....o.", .5, .7)
    hn.mel(0, FROST_H, -1, .7)
    sv.mel(32, "5:4 | 6:3 5 | 1':4 | 7:2 5:2 | 5:3 1' | 2':4 | 1':2 7:1 6 | 5:4", 0, .6)
    hn.mel(64, FROST_H, -1, .8); sv.mel(80, "-:2 5:2 | 2':4 | 1':2 6:2 | 5:4", 0, .5)
    return t


def frost_night():
    """Aurora: B lydian light over the dark, no pulse, slow choir and celesta rain."""
    t = Track(50, 4, 16, 59, "lydian", 6, rev=6.0, revdark=8000, dly=.75)
    c1 = t.stem("choir", CHOIR_U, -6, .6, 0, 150)
    gp = t.stem("glasspad", GLASSPAD, -9, .6, 0, 300)
    ce = t.stem("celesta", CELESTA, -9, .5, .5, 400)
    lo = t.stem("low", SYNTHPAD, -11, .4, 0, 40, 700)
    sv = t.stem("soprano", SOPRANO, -7, .6, .2, 250)
    t.bed("wind", -29, 300, 1300, 1.2)
    pr = [1, 2, 6, 3, 1, 2, 4, 5]
    pads(c1, t, pr, 0, 2, 3, 59, .6); pads(gp, t, pr, 0, 2, 4, 71, .5); roots(lo, t, pr, 0, 2, -2, ((0, 4),), .6)
    falls = [[4, 2, 3, 1, 2, 0], [0, 3, 1, 4], [6, 5, 4, 3, 2, 1, 0], [2, None, 4]]
    for b in range(16):
        arp(ce, b * 4 + (b % 3) * .25, t.chord(pr[b // 2], 5, 78), falls[int(t.rng.integers(0, 4))], .25, .5)
    sv.mel(8, "5:3 4:1 | 3:4 | -:4 | 2:2 3:2 | 5:4 | -:4 | 6:3 5 | 3:4 | -:4 | 7:3 6 | 5:4", 0, .6)
    return t


# ================================================================ THE SUNSCAR BADLANDS
BAD_A = "1:1 2:.5 3:1 2:.5 3:.5 | 4:1.5 3:.5 2:1.5 | 3:1 2:.5 1:2 | -:3.5"
BAD_B = "5:1.5 6:1 5:1 | 4:.5 5:.5 4:.5 3:2 | 2:1 3:.5 4:.5 3:.5 2:1 | 1:3 -:.5"
BAD_C = "1':2 7:1 6:.5 | 5:3.5 | 6:1 5:.5 4:1 3:1 | 2:1.5 3:2"


def badlands_day():
    """D hijaz in seven: oud, duduk, doumbek, a drone like heat."""
    t = Track(112, 3.5, 40, 62, "hijaz", 7, rev=1.5, dly=.5)
    ou = t.stem("oud", OUD, -5.5, .18, .1, 70, pan=-.2)
    du = t.stem("duduk", DUDUK, -4, .35, .15, 150, pan=.1)
    ds = t.stem("drone", DRONEPIPE, -17, .3, 0, 60, 2500)
    lo = t.stem("low", CELLI, -13, .2, 0, 50)
    dm = t.stem("doum", DOUM, -8.5, .15, 0, 50)
    tk = t.stem("tek", TEK, -14, .2, .08, 200, pan=.25)
    sh = t.stem("shaker", SHAKER, -22, .1, 0, 3000, pan=-.4)
    st = t.stem("strings", STRINGS, -12, .3, 0, 150)
    bar = 3.5
    for b in range(0, 40, 4):
        for m in (38, 45, 50): ds.at(b * bar, m, 14, .6)
    for b in range(40):
        dm.hits(b * bar, "X..x.x." if b % 4 < 3 else "X..x.xx", .5, .8)
        tk.hits(b * bar, ".ox.o.x" if b % 2 else "..x.x.o", .5, .65)
        if b >= 8: sh.hits(b * bar, "xoxoxox", .5, .5)
        if b % 8 == 7: tk.hits(b * bar + 1.75, "ooxxoxX", .25, .6)
    riff = ["1,:.5 1,:.5 5,:.5 1:.5 1:.5 7,:.5 5,:.5", "1,:.5 1,:.5 5,:.5 1:.5 2:.5 1:.5 7,:.5",
            "1,:.5 1,:.5 6,:.5 1:.5 7,:.5 6,:.5 5,:.5", "2,:.5 2,:.5 6,:.5 1:.5 7,:.5 6,:.5 5,:.5"]
    for b in range(40):
        if not 24 <= b < 28: ou.mel(b * bar, riff[b % 4], 0, .62, slide=False)
    ou.mel(0, BAD_A, 0, .8, slide=False)
    for b, m in ((4, BAD_A), (8, BAD_B), (12, BAD_A), (20, BAD_C), (24, BAD_B), (32, BAD_A), (36, BAD_B)):
        du.mel(b * bar, m, 0, .8, orn=.5)
    ou.mel(16 * bar, BAD_B, 1, .85, slide=False); ou.mel(28 * bar, BAD_C, 0, .85, slide=False, orn=.8)
    for b in range(20, 40):
        d = [1, 1, 2, 1, 1, 7, 2, 1][b % 8]
        for m in t.chord(d, 3, 57): st.at(b * bar, m, 1.5, .5); st.at(b * bar + 1.5, m, 2, .6)
        lo.at(b * bar, t.deg(d - 1, -2), 3.4, .7)
    return t


def badlands_night():
    """The duduk alone under stars; the drum has gone to the next canyon."""
    t = Track(60, 4, 20, 62, "hijaz", 8, rev=4.5, dly=1)
    du = t.stem("duduk", DUDUK, -4, .5, .2, 130)
    dr = t.stem("drone", SYNTHPAD, -10, .4, 0, 45, 1800)
    ou = t.stem("oud", OUD, -10, .4, .4, 70, pan=-.35)
    fr = t.stem("frame", FRAME, -14, .5, .2, 45, pan=.3)
    bo = t.stem("bowl", BOWL, -15, .5, 0, 100)
    t.bed("sand", -31, 1200, 5000, 1.2)
    for b in range(0, 20, 4):
        for m in (38, 45, 50 if b % 8 else 51): dr.at(b * 4, m, 16, .6)
        bo.at(b * 4, 62, 1, .5)
    for b in range(20):
        fr.hits(b * 4, ["x.......", "......o.", "x...o...", "........"][b % 4], .5, .6)
        if b % 2: ou.mel(b * 4 + 1, ["1,:.5 5,:.5 1:1", "2:.5 1:.5 7,:.5 5,:.5", "1,:.75 6,:.25 5,:1"][b // 2 % 3], 0, .6, slide=False)
    du.mel(2, "5:3 6:.5 5:.5 | 4:1 3:3 | -:2 3:.5 4:.5 5:2 | 2:1 1:4 | -:3", 0, .8, orn=.5)
    du.mel(34, "1':3 7:.5 6:.5 | 5:4 | -:1 6:1 5:.5 4:.5 3:2 | 4:.5 3:.5 2:3 | 1:5", 0, .85, orn=.6)
    du.mel(62, "3:2 2:.5 3:.5 4:1 | 3:1 2:1 1:5", 0, .65)
    return t


# ================================================================ THE MIREFEN
MIRE = "1:1.5 2:.5 4:1 3:2 | 5:1 4:1 2:3 | 1:.5 2:.5 3:1 5:1 6:2 | 5:1 3:1 1:3"


def mire_day():
    """C# altered, five in a bar: things that bubble, a bassoon that limps."""
    t = Track(88, 5, 24, 61, "altered", 9, rev=2.4, revdark=3000, dly=1.25)
    re = t.stem("bassoon", LOWREED, -4.5, .3, .1, 70, pan=-.15)
    ma = t.stem("marimba", MARIMBA, -8, .25, .25, 70, 5000, pan=.1)
    pz = t.stem("pizz", PIZZ, -10, .25, 0, 45)
    ka = t.stem("bubbles", KALIMBA, -12, .4, .45, 200, 5000)
    ch = t.stem("choir", CHOIR_U, -14, .5, 0, 130)
    cl = t.stem("clarinet", LOWREED, -9, .35, .25, 200, pan=.35)
    lw = t.stem("wood", LOWWOOD, -16, .35, .2, 150, pan=-.4)
    fr = t.stem("frame", DOUM, -14, .3, 0, 45, 1500)
    t.bed("water", -30, 400, 2200, .8)
    pr = [1, 1, 3, 2, 1, 6, 3, 1]
    for k in range(3):
        for i, d in enumerate(pr):
            b = (k * 8 + i) * 5
            arp(ma, b, t.chord(d, 4, 49), [0, None, 2, 1, None, 3, 0, 2, None, 1] if i % 2 else [0, 2, None, 3, 1, None, 2, None, 4, 3], .5, .65)
            pz.at(b, t.deg(d - 1, -2), 1, .8); pz.at(b + 3, t.deg(d + 1, -2), 1, .6)
            if k: fr.hits(b, "X..o..x.o.", .5, .6); lw.hits(b, "..x..o.x.o", .5, .6)
            for _ in range(3):
                x = t.rng.uniform(0, 4.5); m = t.rng.choice(t.chord(d, 4, 73)); p = t.rng.uniform(-.8, .8)
                ka.at(b + x, m, 1, .5, p); ka.at(b + x + .12, m + 2, 1, .35, p)
        if k: pads(ch, t, pr[::2], k * 8, 2, 3, 61, .5)
    re.mel(0, MIRE, -2, .85); re.mel(40, MIRE, -2, .85, orn=.5)
    cl.mel(60, "-:2 5:.5 6:.5 5:2 | 3:1 2:1 4:3 | -:2 6:.5 5:.5 4:1 3:1 | 1:5", 0, .7)
    re.mel(80, MIRE, -2, .9); cl.mel(80, MIRE, 0, .55, shift=4); cl.mel(100, "5:1 4:1 3:1 2:2 | 1:5 | 6,:2 1:3 | 1:5", 0, .6)
    return t


def mire_night():
    """Will-o'-wisps: a detuned box, sliding voices, the fen breathing."""
    t = Track(54, 5, 16, 49, "altered", 10, rev=5.0, revdark=2800, dly=.5)
    mb = t.stem("box", MUSICBOX, -8, .5, .45, 250, 7000)
    sv = t.stem("wisp", SOPRANO, -7, .6, .3, 250, pan=.3)
    ch = t.stem("choir", CHOIR_O, -10, .5, 0, 80)
    lo = t.stem("low", SYNTHPAD, -9, .3, 0, 35, 500)
    re = t.stem("bassoon", LOWREED, -10, .4, .2, 60, pan=-.3)
    t.bed("fen", -25, 250, 1500, 1.0); t.bed("reeds", -33, 3000, 7000, 1.2)
    pr = [1, 3, 2, 1, 6, 3, 2, 1]
    pads(ch, t, pr, 0, 2, 3, 52, .5); roots(lo, t, pr, 0, 2, -1, ((0, 5),), .6)
    for b in range(16):
        mb.mel(b * 5 + [0, 1.5, .5, 2][b % 4], ["1':.5 7:.5 5:1", "3':.25 2':.25 1':1.5", "5:.5 6:.5 4:1.5", "2':.5 7:1"][(b * 3) % 4], 2, .5, tr=.18 * (-1) ** b, slide=False)
    sv.mel(5, "5:3 6:2 | 4:5 | -:5 | 3:2 5:3 | 6:2 5:1 4:2 | 2:5", 1, .65)
    sv.mel(45, "7:3 6:2 | 5:5 | -:5 | 4:2 3:3 | 2:2 3:1 1:2 | 1:5", 1, .65)
    re.mel(10, "1:2 2:1 3:2 | 1:5", -1, .6); re.mel(60, "1:1.5 2:.5 4:1 3:2 | 5:1 4:1 2:3", -1, .6)
    return t


# ================================================================ THE ASHEN REACH
ASH = "1:3 2 | 1:2 7,:2 | 1:3 4 | 3:2 2:2 | 1:3 2 | 5:2 4:2 | 3:1 2:1 7,:2 | 1:4"


def ashen_day():
    """F# phrygian, heavy steps: low brass, men's choir, anvils far down the slope."""
    t = Track(69, 4, 24, 54, "phrygian", 11, rev=3.6, revdark=3200, dly=.75)
    lb = t.stem("lowbrass", LOWBRASS, -5.5, .35, 0, 45)
    ch = t.stem("choir", CHOIR_O, -8, .5, 0, 80)
    ce = t.stem("celli", SPICC, -9, .22, 0, 55)
    tk = t.stem("taiko", TAIKO, -7.5, .3, 0, 38)
    bo = t.stem("boom", BOOM, -12, .3, 0, 28, 800)
    an = t.stem("anvil", ANVIL, -19, .5, .25, 400, pan=.45)
    hn = t.stem("horn", HORN, -7, .45, .1, 100, pan=-.2)
    dr = t.stem("drone", SYNTHPAD, -13, .2, 0, 35, 900)
    t.bed("embers", -27, 120, 700, .8)
    cr = t.stem("crackle", WOOD, -29, .3, .2, 1500)
    pr = [1, 1, 2, 1, 1, 7, 2, 1]
    for k in range(3):
        for i, d in enumerate(pr):
            b = (k * 8 + i) * 4
            r = t.deg(d - 1 if d < 7 else -1, -1)
            arp(ce, b, [r, r + 7, r + 12], [0, 0, 1, 0, 2, 0, 1, 0] if k < 2 else [0, 0, 1, 0, 2, 1, 0, 1], .5, .6, .2)
            tk.hits(b, "X.....x.X...o.o." if i % 4 < 3 else "X.....x.X.x.xxXx", .25, .75 if k else .6)
            if i % 2 == 0: bo.at(b, 60, 1, .8)
            if k: an.hits(b, "....x......o...." if i % 2 else "............x...", .25, .7)
            dr.at(b, r, 4, .6); dr.at(b, r + 7, 4, .4)
            for _ in range(4): cr.at(b + t.rng.uniform(0, 4), 60, 1, t.rng.uniform(.2, .7), t.rng.uniform(-1, 1))
        if k: pads(ch, t, pr, k * 8, 1, 3, 49, .5 + .15 * k)
    lb.mel(0, ASH, -1, .7); lb.mel(32, ASH, -1, .75); hn.mel(48, "5:3 6 | 5:2 4:2 | 3:2 2:2 | 1:4", 0, .7)
    lb.mel(64, ASH, -1, .9); hn.mel(64, ASH, 0, .8, shift=4)
    return t


def ashen_night():
    """Embers: a chant on two notes, a deep bell, the mountain turning over."""
    t = Track(52, 4, 16, 54, "phrygian", 12, rev=5.0, revdark=2600, dly=1.5)
    ch = t.stem("chant", CHOIR_O, -5, .45, 0, 75)
    tb = t.stem("bell", TUBULAR, -9, .5, 0, 60, 5000)
    lo = t.stem("low", SYNTHPAD, -9, .25, 0, 32, 450)
    ce = t.stem("cello", CELLO, -7, .4, .1, 60, pan=.2)
    bo = t.stem("boom", BOOM, -12, .4, 0, 28, 600)
    cr = t.stem("crackle", WOOD, -27, .3, .2, 1500)
    t.bed("embers", -23, 90, 500, 1.0)
    for b in range(0, 16, 2):
        lo.at(b * 4, 30 if b % 8 != 4 else 31, 8, .7); lo.at(b * 4, 37, 8, .5)
        tb.at(b * 4, 54 if b % 4 == 0 else 49, 1, .6)
        bo.hits(b * 4, "x.....o.", .5, .7)
    ph = "1:1.5 1:.5 1:1 2:1 | 1:4 | 1:1 1:1 7,:1 1:1 | 1:4"
    ch.mel(0, ph, -1, .7); ch.mel(0, ph, -1, .5, tr=7)
    ch.mel(32, ph, -1, .75); ch.mel(32, ph, 0, .5); ch.mel(32, ph, -1, .5, tr=7)
    ce.mel(16, "5:2 6:1 5:1 | 4:2 3:2 | 2:3 3:1 | 1:4", 0, .75); ce.mel(48, "1':3 7:1 | 6:1 5:3 | 4:1 3:1 2:2 | 1:4", 0, .75)
    for _ in range(70): cr.at(t.rng.uniform(0, 64), 60, 1, t.rng.uniform(.2, .7), t.rng.uniform(-1, 1))
    return t


# ================================================================ THE SHIMMERGLASS WILDS
SHIM = "3:1.5 4:1.5 5:1 | 7:3 5:1 | 6:1.5 5:1.5 3:1 | 2:4 | 3:1.5 5:1.5 1':1 | 7:3 6:1 | 4:1.5 3:1.5 2:1 | 3:4"


def shimmer_day():
    """A lydian, quick glass figures in threes and fours that never line up the same way."""
    t = Track(116, 4, 40, 69, "lydian", 13, rev=3.2, revdark=9000, dly=.75)
    g1 = t.stem("arp", CELESTA, -8, .3, .35, 200)
    g2 = t.stem("glass", GLASS, -13, .4, .3, 500)
    sp = t.stem("synth", SYNTHPAD, -9, .35, 0, 120, 7000)
    ba = t.stem("bass", SYNTHPAD, -11, .1, 0, 45, 900)
    ld = t.stem("lead", GLASSPAD, -5.5, .4, .3, 250)
    sv = t.stem("soprano", SOPRANO, -8, .5, .2, 250, pan=.2)
    kb = t.stem("kalimba", KALIMBA, -11, .3, .4, 200, pan=-.4)
    ht = t.stem("tick", SHAKER, -25, .2, .2, 5000, pan=.4)
    pr = [1, 2, 6, 3, 4, 1, 2, 2]
    for k in range(5):
        for i, d in enumerate(pr):
            b = (k * 8 + i) * 4
            c = t.chord(d, 4, 69)
            if k != 3: arp(g1, b, c, [0, 2, 4, 1, 3, 5, 2, 4, 6, 3, 5, 1, 4, 2, 3, 1] if i % 2 else [0, 1, 3, 0, 2, 4, 1, 3, 5, 2, 4, 6, 3, 2, 1, 2], .25, .5, .7)
            if k: arp(kb, b, t.chord(d, 3, 64), [0, None, 2, None, 1, None, 3, None, 2, None, 1, None][:8 if i % 2 else 12], 1 / 3, .55, .3)
            if t.rng.random() < .7: g2.at(b + t.rng.choice([0, 1.5, 2.5]), t.rng.choice(c) + 12, 1, .5, t.rng.uniform(-.8, .8))
            if k in (1, 2, 4): ht.hits(b, "x.ox.ox.ox.ox.o.", .25, .5)
        pads(sp, t, pr, k * 8, 1, 4, 57, .55)
        if k: roots(ba, t, pr, k * 8, 1, -2, ((0, 1.4), (1.5, 2.4)), .7)
    ld.mel(32, SHIM, 0, .75); ld.mel(64, SHIM, 0, .8); sv.mel(80, "5:4 | 5:3 4 | 2:4 | 7,:4", 0, .6)
    sv.mel(96, SHIM, 0, .75); ld.mel(128, SHIM, 0, .7, orn=.4); sv.mel(128, "1:4 | 2:4 | 1:4 | 7,:4 | 1:4 | 3:4 | 2:4 | 2:4", 0, .5)
    return t


def shimmer_night():
    """The crystals ring by themselves: augmented lydian, half the speed, no ground."""
    t = Track(72, 6, 16, 57, "lydaug", 14, rev=5.5, revdark=9000, dly=1)
    gl = t.stem("glass", GLASS, -7, .5, .5, 300)
    gp = t.stem("pad", GLASSPAD, -8, .5, 0, 130)
    ch = t.stem("choir", CHOIR_A, -13, .6, 0, 200)
    sp = t.stem("synth", SYNTHPAD, -11, .4, 0, 50, 2500)
    bw = t.stem("bowl", BOWL, -11, .5, .2, 100)
    pr = [1, 3, 2, 6, 1, 4, 3, 2]
    pads(gp, t, pr, 0, 2, 4, 64, .6); pads(ch, t, pr, 0, 2, 3, 69, .45); pads(sp, t, pr, 0, 2, 3, 45, .5)
    for b in range(16):
        arp(gl, b * 6, t.chord(pr[b // 2], 4, 76), [[0, 2, 3, 5, None, None], [4, 3, 1, None, 0, None], [1, None, 4, None, 5, None], [0, 1, 2, 3, 4, 5]][b % 4], 1 if b % 4 != 3 else .5, .55, .8)
        if b % 2 == 0: bw.at(b * 6 + 3, t.chord(pr[b // 2], 3, 57)[b // 2 % 3], 1, .5)
    return t


# ================================================================ THE STONEHORN HIGHLANDS
# Eighth-note beats, 6 in a bar (a jig).
HI_A = "1:2 3:1 5:2 3:1 | 4:2 5:1 6:3 | 5:2 3:1 2:1 3 4 | 3:2 1:1 1:3 | 1:2 3:1 5:2 1':1 | 7:2 5:1 6:3 | 5:1 4 3 2:2 7,:1 | 1:3 1:3"
HI_B = "1':2 7:1 1':1 2' 3' | 2':2 7:1 5:3 | 6:2 7:1 1':2 6:1 | 5:3 3:3 | 1':2 7:1 1':1 2' 3' | 2':1 1' 7 5:3 | 4:1 5 6 5:1 3 2 | 1:3 -:3"


def highlands_day():
    """A mixolydian jig: pipes, fiddle, hammered dulcimer, bodhran."""
    t = Track(330, 6, 64, 69, "mixo", 15, rev=1.8, dly=0)
    pi = t.stem("pipes", PIPES, -7, .3, 0, 250, 8000, pan=.15)
    fi = t.stem("fiddle", FIDDLE, -5.5, .25, 0, 180, pan=-.2)
    dr = t.stem("drones", DRONEPIPE, -16, .3, 0, 60, 3000)
    du = t.stem("dulcimer", DULCIMER, -8, .22, 0, 120, pan=.3)
    bo = t.stem("bodhran", FRAME, -8, .15, 0, 45)
    tk = t.stem("stick", WOOD, -21, .15, 0, 500, pan=-.3)
    ce = t.stem("celli", CELLI, -10, .25, 0, 55)
    hn = t.stem("horn", HORN, -10, .4, 0, 100, pan=-.1)
    PA, PB = [1, 4, 5, 1, 1, 7, 4, 1], [1, 7, 4, 1, 1, 7, 4, 1]
    for k in range(8):
        pr = PB if k in (2, 3, 6) else PA
        for i, d in enumerate(pr):
            b = (k * 8 + i) * 6
            if k != 4: arp(du, b, t.chord(d, 3, 57), [0, 2, 3, 1, 2, 4] if i % 2 == 0 else [0, 2, 1, 3, 2, 1], 1, .62, .4)
            if k not in (0, 4): bo.hits(b, "XooXox" if i % 4 != 3 else "XoxXxx", 1, .75); tk.hits(b, "o.xo.x", 1, .6)
            if k in (2, 3, 5, 6, 7): ce.at(b, t.deg(d - 1 if d < 5 else d - 8, -2), 5.6, .7)
        for m in (45, 52, 57): dr.at(k * 48, m, 48, .6)
    fi.mel(0, HI_A, 0, .75, orn=.2); fi.mel(48, HI_A, 0, .8, orn=.4); pi.mel(96, HI_B, 0, .75, orn=.5); pi.mel(144, HI_B, 0, .8, orn=.5)
    hn.mel(96, "1:6 | 7,:6 | 6,:6 | 5,:6 | 1:6 | 7,:6 | 4:6 | 3:6", 0, .7)
    fi.mel(192, "5:6 | 6:4 5:2 | 5:3 3:3 | 2:6 | 1:6 | 2:3 3:3 | 4:3 2:3 | 1:6", 0, .7, orn=.3)
    hn.mel(192, "1:6 | 4:6 | 7,:6 | 5,:6 | 1:6 | 7,:6 | 4:6 | 1:6", 0, .6)
    pi.mel(240, HI_A, 0, .75, orn=.5); fi.mel(288, HI_B, 0, .8, orn=.4); pi.mel(288, HI_B, 0, .5)
    fi.mel(336, HI_A, 0, .8, orn=.3); pi.mel(336, HI_A, 0, .5, shift=2)
    return t


def highlands_night():
    """Slow air in A dorian: one fiddle, one harp, a great deal of sky."""
    t = Track(63, 3, 32, 69, "dorian", 16, rev=4.0, dly=1)
    fi = t.stem("fiddle", FIDDLE, -4.5, .45, .12, 170, 9000, pan=-.1)
    hp = t.stem("harp", HARP, -8, .4, .15, 70, pan=.15)
    st = t.stem("strings", SLOWSTR, -13, .5, 0, 130, 4500)
    dr = t.stem("drone", CELLI, -15, .35, 0, 50)
    hn = t.stem("horn", HORN, -13, .6, .2, 100, pan=.3)
    t.bed("wind", -30, 300, 1500, 1.1)
    pr = [1, 7, 4, 1, 3, 7, 5, 1]
    for k in range(4):
        for i, d in enumerate(pr):
            arp(hp, (k * 8 + i) * 3, t.chord(d, 3, 50), [0, 2, 3, None, 4, None] if i % 2 == 0 else [0, 1, 3, 4, None, None], .5, .6)
        if k: pads(st, t, pr, k * 8, 1, 3, 57, .5)
        for m in (45, 52): dr.at(k * 24, m, 24, .5)
    air = "1:1 3:.5 4:.5 5:1 | 7:1.5 6:.5 5:1 | 6:1 5:.5 4:.5 3:1 | 1:2 7,:1 | 3:1 5 1' | 7:2 5:1 | 4:.5 3:.5 2:1 7,:1 | 1:3"
    fi.mel(0, air, 0, .7, orn=.5); fi.mel(24, air, 0, .8, orn=.8)
    hn.mel(48, "5:3 | 4:3 | 6:2 5 | 3:3 | 5:3 | 4:2 5 | 2:3 | 1:3", -1, .6); fi.mel(60, "1':2 7:.5 6:.5 | 5:3 | 4:1 5:.5 4:.5 2 | 1:3", 0, .6)
    fi.mel(72, air, -1, .8, orn=.5)
    return t


# ================================================================ PLACES
def haven():
    """By the arches: F major, home is one step away. The Wall motif, at rest."""
    t = Track(68, 4, 20, 65, "ionian", 17, rev=3.0, dly=.75)
    pn = t.stem("piano", PIANO, -5, .35, .15, 60, 7000)
    st = t.stem("strings", SLOWSTR, -10, .45, 0, 110)
    hp = t.stem("harp", HARP, -10, .35, .2, 100, pan=.25)
    ce = t.stem("cello", CELLO, -7.5, .35, 0, 60, pan=-.2)
    ch = t.stem("choir", CHOIR_U, -14, .5, 0, 150)
    pr = [1, 5, 6, 4, 1, 5, 4, 1, 4, 1, 2, 5, 1, 5, 6, 4, 1, 4, 5, 1]
    pads(st, t, pr, 0, 1, 3, 57, .5); pads(ch, t, pr[8:], 8, 1, 3, 65, .5)
    for i, d in enumerate(pr):
        pn.at(i * 4, t.deg(d - 1 if d < 5 else d - 8, -2), 4, .55); pn.at(i * 4 + 2, t.chord(d, 3, 53)[1], 2, .4)
        arp(hp, i * 4, t.chord(d, 3, 60), [0, 1, 2, 3, 4, 3, 2, 1] if i % 2 == 0 else [0, 2, 3, 5, None, 3, None, 2], .5, .45)
    home = "5:1 1':2 7:.5 5:.5 | 6:3 5:1 | 3:1 5:1 6:1 1':1 | 6:2 5:2"
    pn.mel(0, home, 0, .7, slide=False); pn.mel(16, "5:1 1':2 7:.5 5:.5 | 2':2 7:2 | 1':1 6 5 4 | 3:4", 0, .7, slide=False)
    ce.mel(32, "6:3 5:1 | 3:4 | 4:2 3:1 2:1 | 5:4", -1, .7); ce.mel(48, home, -1, .75)
    pn.mel(64, "3:2 5:2 | 6:2 4:2 | 5:1 4:1 2:2 | 1:4", 0, .6, slide=False)
    return t


def cave():
    """Underground: C# hirajoshi, stone bowls, drops, air in a long throat."""
    t = Track(48, 4, 16, 49, "hirajoshi", 18, rev=6.5, revdark=3500, dly=1.5)
    bw = t.stem("bowls", BOWL, -6, .5, .1, 70)
    ka = t.stem("drops", KALIMBA, -10, .6, .5, 400)
    lf = t.stem("breath", LOWFLUTE, -8, .6, .25, 100, pan=-.3)
    lo = t.stem("low", SYNTHPAD, -8, .3, 0, 32, 380)
    lw = t.stem("stones", LOWWOOD, -19, .7, .4, 200)
    t.bed("air", -25, 140, 700, 1.0)
    for b in range(0, 16, 2):
        bw.at(b * 4, t.deg([0, 3, 4, 2, 0, 1, 3, 2][b // 2]), 1, .7, (-1) ** (b // 2) * .4); bw.at(b * 4 + 4.5, t.deg([3, 5, 2, 4, 6, 3, 5, 0][b // 2]), 1, .45)
        lo.at(b * 4, 37 if b % 8 < 6 else 32, 8, .7)
    for _ in range(46):
        ka.at(t.rng.uniform(0, 64), t.deg(int(t.rng.integers(0, 9)), 2), 1, t.rng.uniform(.2, .6), t.rng.uniform(-.9, .9))
    for _ in range(12): lw.at(t.rng.uniform(0, 64), 60, 1, t.rng.uniform(.2, .7), t.rng.uniform(-.9, .9))
    lf.mel(6, "1:3 2:1 | 4:5 | -:4 | 5:1 4:2 3:1 | 1:5", 1, .7); lf.mel(38, "4:2 5:1 1':3 | 5:4 | -:3 | 3:2 2:2 | 1:5", 1, .65)
    return t


def vault():
    """A secret found: chords a third apart, celesta and harp turning like a key."""
    t = Track(80, 3, 32, 64, "lydian", 19, rev=4.2, revdark=8000, dly=1)
    ce = t.stem("celesta", CELESTA, -6, .4, .3, 200)
    hp = t.stem("harp", HARP, -9, .35, .15, 100, pan=-.3)
    ch = t.stem("choir", CHOIR_U, -10, .55, 0, 150)
    st = t.stem("trem", TREM, -15, .4, 0, 250)
    tb = t.stem("bell", TUBULAR, -14, .5, .1, 100)
    lo = t.stem("low", CELLI, -13, .4, 0, 50)
    doors = [64, 60, 68, 64, 66, 62, 69, 64]   # each pair of bars opens on a new key
    for k in range(2):
        for i, r in enumerate(doors):
            b = (k * 16 + i * 2) * 3
            tri = [r, r + 4, r + 7, r + 11, r + 14, r + 18]
            for m in tri[:4]: ch.at(b, 59 + (m - 59) % 12, 6, .5)
            for m in tri[1:3]: st.at(b, 76 + (m - 76) % 12, 6, .35 + .15 * k)
            lo.at(b, r - 24, 6, .6)
            arp(hp, b, tri, [0, 1, 2, 3, 4, 5, 4, 3, 2, 1, 2, 3], .5, .5)
            for x, m in zip((0, 1, 3, 4, 4.5), (7, 12, 11, 7, 9) if k == 0 or i % 2 else (12, 7, 6, 4, 2)):   # the Wall motif
                ce.at(b + x, r + 12 + m, 1, .65 if x == 1 else .5, .25)
            if i % 4 == 0: tb.at(b, r - 12, 1, .5)
    return t


def castle():
    """G minor passacaglia: eight bars of falling bass, harpsichord, organ, then the hall fills."""
    t = Track(80, 3, 40, 55, "harmonic", 20, rev=4.4, revdark=5000, dly=0)
    hc = t.stem("harpsi", HARPSI, -7.5, .25, 0, 120, pan=.2)
    og = t.stem("organ", ORGAN, -11, .45, 0, 60, 6000)
    ce = t.stem("celli", CELLI, -8, .35, 0, 48)
    st = t.stem("strings", STRINGS, -8.5, .4, 0, 150, pan=-.1)
    ch = t.stem("choir", CHOIR_A, -10, .5, 0, 130)
    vc = t.stem("cello", CELLO, -6, .4, 0, 80, pan=-.15)
    ti = t.stem("timpani", TAIKO, -13, .4, 0, 40, 1500)
    tb = t.stem("bell", TUBULAR, -15, .5, 0, 80)
    # Gm  Dm/F  Eb  Bb/D  Cm  Gm/Bb  D  D
    ground = [43, 41, 39, 38, 36, 46, 38, 38]
    chords = [(55, 58, 62), (57, 62, 65), (55, 58, 63), (58, 62, 65), (55, 60, 63), (55, 58, 62), (57, 62, 66), (54, 57, 62)]
    for k in range(5):
        for i, c in enumerate(chords):
            b = (k * 8 + i) * 3
            ce.at(b, ground[i], 2.9, .75)
            for m in c: og.at(b, m, 3, .5)
            if k != 2: arp(hc, b, c, [0, 1, 2, 3, 2, 1] if k < 1 else [0, 2, 1, 3, 2, 4, 3, 5, 4, 2, 3, 1], .5 if k < 1 else .25, .6, .3)
            if k >= 3:
                for m in c: ch.at(b, 62 + (m - 62) % 12, 3, .6)
                ti.hits(b, "X...oo" if i < 7 else "X.xxxx", .5, .7)
        tb.at(k * 24, 43, 1, .6)
    vc.mel(24, "3:2 4 | 5:1 4:.5 3:.5 2 | 3:2 1 | 3:2 4:.5 5:.5 | 6:1.5 5:.5 4 | 3:2 1 | 2:1 3 2 | 7,:3", 0, .75, orn=.3)
    st.mel(48, "5:1 1':2 | b7:1.5 5:.5 5 | 6:3 | 5:2 3 | 4:1 6 1' | 1':2 5 | 4:.5 3:.5 2:1 4 | 2:3", 1, .7)
    vc.mel(48, "-:1 3 5 | -:1 2 5 | -:1 1 3 | -:1 3 5 | -:1 4 6 | -:1 3 5 | -:1 5 4 | 2:3", 0, .6)
    st.mel(72, "1':1.5 2':.5 3' | 2':2 b7 | 1':1.5 b7:.5 6 | 5:2 3 | 6:1.5 5:.5 4 | 5:2 1' | 7:1 1' 2' | 7:3", 1, .85)
    st.mel(96, "5:1 1':2 | b7:1.5 5:.5 5 | 6:1 5 3 | 3:3 | 4:1 5 6 | 5:2 3 | 2:1 4 3 | 2:2 7,:1", 1, .7)
    return t


def ruins():
    """What is left: F# minor, one cello, an old piano, long gaps."""
    t = Track(56, 4, 16, 54, "aeolian", 21, rev=4.6, revdark=4000, dly=1.5)
    vc = t.stem("cello", CELLO, -4, .45, .08, 60, pan=-.1)
    pn = t.stem("piano", PIANO, -8, .45, .2, 50, 5000, pan=.15)
    st = t.stem("strings", SLOWSTR, -14, .5, 0, 130, 4000)
    tb = t.stem("bell", TUBULAR, -18, .6, .2, 150, 5000, pan=.4)
    sv = t.stem("voice", SOPRANO, -12, .65, .2, 250, pan=.3)
    t.bed("wind", -29, 250, 1300, 1.1)
    pr = [1, 6, 4, 1, 3, 7, 6, 5, 1, 6, 4, 3, 6, 4, 5, 1]
    for i, d in enumerate(pr):
        c = t.chord(d, 4, 50)
        pn.at(i * 4, t.deg(d - 1 if d < 5 else d - 8, -2), 4, .55)
        for x, p in ((.75, 1), (1.5, 2), (2.5, 3)) if i % 2 == 0 else ((1, 2), (2, 1)): pn.at(i * 4 + x, c[p] + 12, 2, .42)
        if i % 4 == 0: tb.at(i * 4 + 3, 66, 1, .4)
    pads(st, t, pr, 0, 1, 3, 54, .45)
    vc.mel(0, "5:2.5 6:.5 5:1 | 3:3 1:1 | 4:1.5 3:.5 2:1 1:1 | 1:3 -:1 | 5:2 7:2 | 2':2.5 1':.5 7:1 | 1':1.5 7:.5 6:1 5:1 | 5:4", 0, .75)
    vc.mel(32, "-:4 | 1':3 7:1 | 6:1.5 5:.5 4:2 | 3:1 4:1 5:2 | 6:2.5 5:.5 3:1 | 4:2 2:2 | 2:1 3:1 7,:2 | 1:4", 0, .8)
    sv.mel(34, "5:3 -:3 5:2 3:4 -:8 5:2 4:2", 1, .5)
    return t


# ================================================================ DANGER, FIGHT, BOSS
def danger():
    """Something has seen you: a pulse in the low strings, air sucked through teeth."""
    t = Track(100, 4, 20, 49, "phrygian", 22, rev=2.4, revdark=3500, dly=.75)
    sp = t.stem("pulse", SPICC, -6, .2, .1, 50)
    lo = t.stem("low", SYNTHPAD, -10, .2, 0, 33, 600)
    tr = t.stem("trem", TREM, -11, .4, 0, 200)
    bo = t.stem("heart", BOOM, -9, .2, 0, 30, 900)
    wd = t.stem("wood", LOWWOOD, -17, .4, .4, 200, pan=.4)
    sw = t.stem("swell", SWELL, -17, .3, 0, 1000)
    hn = t.stem("horn", HORN, -9, .45, .2, 90, pan=-.3)
    ch = t.stem("choir", CHOIR_U, -14, .5, 0, 200)
    for b in range(20):
        r = 37 + [0, 0, 1, 0, 3][b // 4] * (b % 4 > 1)
        sp.hits(b * 4, "Xoooxooxoooxxoox" if b % 2 else "Xoooxoooxoooxooo", .25, .75, r)
        bo.hits(b * 4, "X.x.....", .5, .7)
        wd.hits(b * 4, ["..x.....", ".....x.o", "........", "...x.xx."][b % 4], .5, .6)
        if b % 2 == 0: lo.at(b * 4, r, 8, .7)
        if b % 4 == 3: sw.at(b * 4, 60, 4, .8)
    for b, ms in ((0, (61, 62)), (4, (61, 62, 68)), (8, (62, 65, 69)), (12, (61, 62, 67)), (16, (64, 65, 70))):
        for i, m in enumerate(ms): tr.at(b * 4 + i * 2, m + 12 * (i % 2), 15 - i * 2, .6)
        if b: ch.at(b * 4, ms[0], 14, .5); ch.at(b * 4, ms[1] + 12, 14, .4)
    hn.mel(16, "1:1.5 2:2.5 | -:4 | 1:1.5 4:2.5 | 3:1 2:3", 0, .7); hn.mel(48, "5:1.5 6:2.5 | -:4 | 5:1.5 4:.5 2:2 | 1:4", 0, .75)
    return t


GRN_T = "1:1.5 3:.5 5:2 | 4:.75 3:.75 4:.5 2:2 | 3:1.5 4:.5 5:1 7 | 6:1 5 4:2 | 1:1.5 3:.5 5:2 | 1':1.5 7:.5 5:2 | 6:.75 5:.75 4:.5 3:1 2 | 1:4"


def combat_green():
    """D dorian, 140: running strings, horns, frame drums. For the living lands."""
    t = Track(140, 4, 32, 62, "dorian", 23, rev=1.6, dly=0)
    sp = t.stem("ostinato", SPICC, -7, .18, 0, 60)
    hn = t.stem("horns", HORN, -5, .35, 0, 100, pan=-.1)
    fi = t.stem("fiddles", STRINGS, -7, .28, 0, 200, pan=.1)
    lb = t.stem("lowbrass", LOWBRASS, -11, .3, 0, 50)
    ta = t.stem("taiko", TAIKO, -6.5, .2, 0, 45)
    fr = t.stem("frame", TOM, -11, .2, 0, 70, pan=.25)
    sn = t.stem("snare", SNARE, -16, .2, 0, 150, pan=-.15)
    sh = t.stem("shaker", SHAKER, -22, .1, 0, 3000, pan=.4)
    cr = t.stem("crash", CRASH, -19, .25, 0, 1500)
    PR = [[1, 1, 7, 7, 4, 4, 1, 1], [1, 7, 3, 4, 1, 3, 4, 1], [6, 7, 1, 1, 6, 7, 4, 5], [1, 7, 3, 4, 1, 3, 4, 1]]
    for k, pr in enumerate(PR):
        for i, d in enumerate(pr):
            b = (k * 8 + i) * 4
            r = 38 + (t.deg(d - 1) - 38) % 12
            third = t.chord(d, 3)[1] - t.chord(d, 3)[0]
            arp(sp, b, [r, r + 12, r + 12 + third, r + 19], [0, 0, 1, 0, 2, 0, 1, 0, 3, 0, 2, 0, 1, 0, 2, 1], .25, .7, .5)
            lb.at(b, r, 1.4, .8); lb.at(b + 1.5, r, 2.4, .7)
            ta.hits(b, "X..x..X.X..x..x." if i % 4 != 3 else "X..x..X.X.x.XxXx", .25, .8)
            fr.hits(b, "..xo.xo..xxo.xoo", .25, .65)
            if k: sn.hits(b, "....X.o.....X..o" if i % 4 != 3 else "....X.o.x.xxXxxx", .25, .75)
            sh.hits(b, "xoxoxoxoxoxoxoxo", .25, .55)
            if k == 2:
                for m in t.chord(d, 3, 62): fi.at(b, m, 3.8, .7)
        cr.at(k * 32, 60, 1, .8)
    fi.mel(0, "5:.5 6:.5 5:.5 3:.5 5:2 | -:4 | 4:.5 5:.5 4:.5 2:.5 7,:2 | -:4 | 4:.5 5:.5 6:.5 1':.5 6:2 | -:4 | 5:.5 4:.5 3:.5 2:.5 1:2 | -:4", 0, .75)
    hn.mel(32, GRN_T, -1, .85)
    hn.mel(64, "6,:2 1:2 | 2:2 7,:2 | 1:4 | 5:4 | 6:2 5:2 | 4:2 2:2 | 4:4 | 5:4", 0, .8)
    hn.mel(96, GRN_T, -1, .9); fi.mel(96, GRN_T, 0, .85)
    return t


def combat_scorch():
    """E hijaz in seven, 156: brass knives, doumbek and oud. For stone, ash and ice."""
    t = Track(156, 3.5, 40, 64, "hijaz", 24, rev=1.5, dly=0)
    br = t.stem("brass", BRASS, -7, .25, 0, 120)
    ou = t.stem("oud", OUD, -7.5, .15, 0, 70, pan=-.25)
    sp = t.stem("ostinato", SPICC, -8, .18, 0, 55, pan=.15)
    lb = t.stem("lowbrass", LOWBRASS, -10, .25, 0, 45)
    tr = t.stem("trem", TREM, -12, .3, 0, 200)
    du = t.stem("duduk", DUDUK, -6.5, .3, .05, 180, pan=.1)
    ta = t.stem("taiko", TAIKO, -6.5, .18, 0, 45)
    dm = t.stem("doum", DOUM, -10, .15, 0, 60, pan=-.2)
    tk = t.stem("tek", TEK, -14, .18, 0, 250, pan=.3)
    an = t.stem("anvil", ANVIL, -20, .3, 0, 500, pan=.4)
    cr = t.stem("crash", CRASH, -19, .25, 0, 1500)
    R = 3.5
    prog = [1, 1, 2, 1, 1, 7, 2, 1]
    for b in range(40):
        d = prog[b % 8]; r = 40 + (t.deg(d - 1) - 40) % 12; x = b * R
        sp.hits(x, "XooxoxoXoxoxox", .25, .7, r)
        ta.hits(x, "X..x.x." if b % 4 != 3 else "X.xx.XX", .5, .85)
        dm.hits(x, "X.oxo.xoX.xoxo", .25, .7); tk.hits(x, "..x.xo.x.ox.xo", .25, .65)
        if b % 2 == 0: an.hits(x, "...x...", .5, .7)
        lb.at(x, r, 1.4, .8); lb.at(x + 1.5, r, 1.9, .75)
        if b >= 16:
            for m in t.chord(d, 3, 59): br.at(x, m, .4, .8); br.at(x + 1.5, m, .4, .7); br.at(x + 2.5, m, .6, .85)
        if b >= 24:
            for m in t.chord(d, 2, 76): tr.at(x, m, 3.5, .6)
        if b % 8 == 0: cr.at(x, 60, 1, .8)
    run = "1:.5 2:.25 3:.25 4:.5 3:.5 2:.5 3:.5 1:.5 | 5,:.5 7,:.5 1:.5 2:.5 1:1.5 | 2:.5 3:.25 4:.25 5:.5 4:.5 3:.5 2:.5 4:.5 | 3:.5 2:.5 1:2.5"
    ou.mel(0, run, 0, .85, slide=False); ou.mel(14, run, 0, .85, slide=False, orn=.3); ou.mel(28, run, 0, .8, slide=False)
    du.mel(28, "5:2 6:.5 5:1 | 4:1.5 3:2 | 2:1 3:.5 4:1 6:1 | 5:3.5 | 1':2 7:.5 6:1 | 5:1.5 4:2 | 3:.5 4:.5 3:.5 2:2 | 1:3.5", 0, .85)
    br.mel(84, "1:1.5 5:2 | 6:1.5 5:2 | 4:1 3:.5 2:2 | 1:3.5 | 1:1.5 5:2 | 1':1.5 7:2 | 6:1 5:.5 4:2 | 5:3.5", 0, .9)
    du.mel(112, "5:2 6:.5 5:1 | 1':3.5 | 7:1 6:.5 5:1 4:1 | 3:3.5 | 5:1 6:.5 5:1 4:1 | 3:1.5 2:2 | 3:1 2:.5 7,:2 | 1:3.5", 0, .85); ou.mel(112, run, 0, .8, slide=False)
    return t


BOSS_T = "5,:1 1:2 7,:1 | 5,:2 6,:2 | 5,:1 1:1 2:1 3:1 | 2:3 -:1 | 5,:1 1:2 7,:1 | 5:2 4:1 3:1 | 2:1 3:1 2:1 7,:1 | 1:4"
BOSS_PR = [1, 1, 6, 6, 4, 1, 5, 5, 1, 1, 6, 3, 4, 2, 5, 5, 1, 6, 4, 5, 6, 4, 2, 5, 6, 6, 4, 4, 5, 5, 1, 5]
BOSS_PR[8:16] = [1, 6, 1, 5, 1, 3, 5, 1]      # under the theme
BOSS_PR[0:8] = [1, 6, 1, 5, 1, 3, 5, 1]


def boss_chord(t, d, lo):
    """Diatonic, but III is plain E flat major (no raised fifth)."""
    return sorted(lo + ((70 if d == 3 and m % 12 == 11 else m) - lo) % 12 for m in t.chord(d, 3))


def boss():
    """C minor, 128. Three layers the same length: the thing itself, its fury, the end of it."""
    layers = []
    def new(seed):
        layers.append(Track(128, 4, 32, 60, "harmonic", seed, rev=2.2, dly=0))
        return layers[-1]
    # 1: ostinato, drums, choir, the Wall motif turned to minor in the horns.
    t = new(25)
    sp = t.stem("ostinato", SPICC, -7, .18, 0, 50)
    ta = t.stem("taiko", TAIKO, -5.5, .22, 0, 42)
    bo = t.stem("boom", BOOM, -12, .2, 0, 28, 800)
    ch = t.stem("choir", CHOIR_O, -8.5, .4, 0, 110)
    hn = t.stem("horns", HORN, -5.5, .35, 0, 90, pan=-.1)
    lb = t.stem("lowbrass", LOWBRASS, -9.5, .28, 0, 45)
    tb = t.stem("bell", TUBULAR, -15, .45, 0, 80)
    for i, d in enumerate(BOSS_PR):
        b = i * 4; r = 36 + (t.deg(d - 1) - 36) % 12
        arp(sp, b, [r, r + 7, r + 12], [0, 0, 2, 0, 0, 1, 0, 0, 2, 0, 0, 1, 0, 2, 0, 1], .25, .72, .15)
        ta.hits(b, "X.....X...X.x..." if i % 4 != 3 else "X.....X...X.XxXX", .25, .85)
        if i % 2 == 0: bo.at(b, 60, 1, .9)
        for m in boss_chord(t, d, 55): ch.at(b, m, 4, .65)
        lb.at(b, r, 1.4, .85); lb.at(b + 1.5, r, .9, .7); lb.at(b + 2.5, r, 1.4, .8)
        if i % 8 == 0: tb.at(b, 48, 1, .8)
    hn.mel(0, BOSS_T, 0, .8); hn.mel(32, BOSS_T, 0, .85)
    hn.mel(64, "5:3 4 | 3:2 1:2 | 4:3 6 | 5:4 | 1':3 7 | 1':2 6:2 | 4:2 2:2 | 5:4", -1, .8)
    hn.mel(96, "3:4 | 1:2 3:2 | 4:4 | 6:2 4:2 | 5:4 | 2:2 7,:2 | 1:4 | 7,:4", 0, .85)
    # 2: sixteenth strings, snare, brass stabs, women's voices.
    t = new(26)
    st = t.stem("runs", SPICC, -8, .2, 0, 180, pan=.2)
    br = t.stem("stabs", BRASS, -8.5, .25, 0, 150)
    sn = t.stem("snare", SNARE, -13, .2, 0, 150)
    ch = t.stem("women", CHOIR_A, -10, .45, 0, 250)
    tm = t.stem("toms", TOM, -10.5, .2, 0, 70, pan=-.25)
    sh = t.stem("shaker", SHAKER, -21, .1, 0, 3000, pan=.4)
    for i, d in enumerate(BOSS_PR):
        b = i * 4; c = boss_chord(t, d, 67)
        arp(st, b, c, [0, 1, 2, 1, 3, 2, 1, 2, 0, 1, 2, 3, 4, 3, 2, 1] if i % 2 else [3, 2, 1, 2, 0, 1, 2, 1, 3, 4, 3, 2, 1, 2, 1, 0], .25, .7, .3)
        for x in ((0, 1.5, 2.5) if i % 2 == 0 else (0, 1.5, 3, 3.5)):
            for m in boss_chord(t, d, 55): br.at(b + x, m, .35, .85)
        sn.hits(b, "....X..o....X.oo" if i % 4 != 3 else "....X..ox.x.Xxxx", .25, .8)
        tm.hits(b, "..x..x....xx....", .25, .75); sh.hits(b, "xoxoxoxoxoxoxoxo", .25, .6)
        if i >= 16:
            for m in c[:2]: ch.at(b, m, 4, .7)
    ch.mel(32, BOSS_T, 1, .7)
    # 3: double-time drums, trumpets over the top, anvil, tremolo at the ceiling.
    t = new(27)
    tp = t.stem("trumpets", BRASS, -6, .3, 0, 250, pan=.1)
    tr = t.stem("trem", TREM, -10, .3, 0, 400)
    ki = t.stem("kick", KICK, -9, .08, 0, 40)
    an = t.stem("anvil", ANVIL, -16, .3, 0, 500, pan=.4)
    cr = t.stem("crash", CRASH, -15, .25, 0, 1500)
    ta = t.stem("taiko2", TAIKO, -9, .2, 0, 45, pan=-.3)
    og = t.stem("organ", ORGAN, -11, .4, 0, 60)
    for i, d in enumerate(BOSS_PR):
        b = i * 4
        for m in boss_chord(t, d, 79)[:2]: tr.at(b, m, 4, .7)
        for m in boss_chord(t, d, 48): og.at(b, m, 4, .7)
        ki.hits(b, "X.xxX.xxX.xxX.xx" if i % 2 else "X.x.X.xxX.x.X.xx", .25, .8)
        ta.hits(b, "..xX..xX..xX.xXx", .25, .75); an.hits(b, "....X.......X...", .25, .8)
        if i % 4 == 0: cr.at(b, 60, 1, .85)
    tp.mel(16, "5:1 1':2 7:1 | 5:2 b7:2 | 5:1 4:1 2:2 | 5:4", 0, .85); tp.mel(32, BOSS_T, 1, .85)
    tp.mel(64, "1':.5 1':.5 1':1 3':2 | 1':4 | 6:.5 6:.5 6:1 1':2 | 7:4 | 1':.5 1':.5 1':1 3':2 | 1':4 | 4:1 5 6 2' | 7:4", 0, .85)
    tp.mel(96, "1':3 2' | 3':4 | 4':2 3':2 | 1':4 | 2':2 5':2 | 2':4 | 1':1 7 1' 2' | 7:4", 0, .9)
    return layers


SCORES = {f.__name__: f for f in (vale_day, vale_night, deepwood_day, deepwood_night, frost_day, frost_night, badlands_day,
    badlands_night, mire_day, mire_night, ashen_day, ashen_night, shimmer_day, shimmer_night, highlands_day, highlands_night,
    haven, cave, vault, castle, ruins, danger, combat_green, combat_scorch, boss)}
from songbook import SONGS   # the outpost's own songs (kept apart: they use the helpers above)
SCORES.update(SONGS)
# Loudness (about LUFS): night and places sit under the day, fights above it.
TARGET = {"haven": -22, "cave": -24, "vault": -21.5, "castle": -20, "ruins": -22, "danger": -20, "moonwell": -23, "rain_on_slate": -22.5, "last_light": -22,
          "lantern_way": -20.5, "ledge_jig": -20, "masons_reel": -20, "garden_waltz": -21, "old_stone": -21.5, "sixteen_gates": -19.5, "combat_green": -16.5, "combat_scorch": -16.5, "boss": -15}
