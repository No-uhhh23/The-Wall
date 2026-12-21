"""The outpost songbook: what the players on the bandstand know by heart.
Original tunes for The Wall, written like the ones in scores.py (which see for
the notation) and played on recorded instruments. The player picks between
them in the game: scripts/essentials/songbook.gd holds the titles."""
import sys
from engine import Track
from samples import *


def _s():   # scores.py imports this file, so reach its helpers late
    return sys.modules.get("scores") or sys.modules["__main__"]


def arp(*a, **k): _s().arp(*a, **k)
def pads(*a, **k): _s().pads(*a, **k)
def roots(*a, **k): _s().roots(*a, **k)


def strum(s, t, bar, d, beats, lo=55, vel=.6, n=3, spread=.03):
    """A chord brushed down then up, a string at a time."""
    c = t.chord(d, n, lo)
    c = c + [c[0] + 12]
    for i, b in enumerate(beats):
        for j, m in enumerate(c if i % 2 == 0 else c[::-1][:3]):
            s.at(bar * t.bpb + b + j * spread / t.spb, m, 1, vel * (1 if i == 0 else .72) * (1 - .07 * j))


# ------------------------------------------------------------- LANTERN WAY
LW_A = "5:1 6:.5 5:.5 3:1 1:1 | 2:.5 3:.5 5:1 2:2 | 6:1 1':.5 6:.5 5:1 3:1 | 2:1 3:.5 2:.5 1:2"
LW_A2 = "5:1 6:.5 5:.5 3:1 5:1 | 6:.5 7:.5 1':1 6:2 | 5:.5 3:.5 2:1 4:.5 3:.5 2:1 | 1:3 -:1"
LW_B = "1':1.5 7:.5 6:1 5:1 | 6:1.5 5:.5 4:2 | 5:1.5 4:.5 3:1 1:1 | 2:1 3:1 5:2"
LW_B2 = "1':1.5 2':.5 3':1 1':1 | 6:1 1':1 6:1 4:1 | 5:1 3:.5 1:.5 2:1.5 1:.5 | 1:3 -:1"
LW_PA, LW_PA2, LW_PB, LW_PB2 = [1, 5, 4, 5], [1, 4, 5, 1], [1, 4, 1, 5], [1, 4, 5, 1]


def lantern_way():
    """G major, a morning walk between the stalls: folk harp, recorder, strumstick."""
    t = Track(108, 4, 40, 67, "ionian", 101, rev=1.6, dly=.5)
    hp = t.stem("harp", FOLKHARP, -7, .25, .08, 80, pan=-.3)
    rc = t.stem("recorder", SOPREC, -5.5, .3, .08, 300, 9000, pan=.12)
    al = t.stem("alto", ALTOREC, -9.5, .3, .05, 250, 9000, pan=-.12)
    fd = t.stem("fiddle", FIDDLE, -8, .3, .05, 180, pan=.3)
    sk = t.stem("strum", STRUM, -11, .2, 0, 120, pan=.35)
    bs = t.stem("bass", BASSPIZZ, -8, .15, 0, 45)
    tb = t.stem("tamb", TAMB, -21, .2, 0, 800, pan=.4)
    fr = t.stem("frame", FRAME, -14, .2, 0, 50, pan=-.1)
    st = t.stem("strings", STRINGS, -15, .4, 0, 150)
    form = [LW_PA, LW_PA2, LW_PA, LW_PA2, LW_PB, LW_PB2, LW_PA, LW_PA2, LW_PB, LW_PB2]
    pr = [d for p in form for d in p]
    for i, d in enumerate(pr):
        b = i * 4
        arp(hp, b, t.chord(d, 3, 55), [0, 2, 3, 4, 5, 4, 3, 2] if i % 2 == 0 else [0, 3, 2, 4, 3, 5, 4, 2], .5, .6)
        if i >= 4:
            root = t.deg((d - 1) if d < 6 else d - 8, -2)
            bs.at(b, root, 1.5, .8); bs.at(b + 2, root + 7 if d != 7 else root, 1.5, .6)
            if i % 4 == 3: bs.at(b + 3, root + 2 if d == 1 else root, 1, .5)
            fr.hits(b, "X...o.x." if i % 2 else "X..o..x.", .5, .7)
        if i >= 8:
            strum(sk, t, i, d, (1, 1.5, 3, 3.5), 55, .6); tb.hits(b, "..x...x.", .5, .6)
    pads(st, t, pr[16:24], 16, 1, 3, 57, .5); pads(st, t, pr[32:], 32, 1, 3, 57, .55)
    a = LW_A + " | " + LW_A2; b = LW_B + " | " + LW_B2
    rc.mel(16, a, 0, .7, orn=.25)
    rc.mel(32, a, 0, .75, orn=.35); al.mel(48, LW_A2, 0, .55, shift=-2)
    fd.mel(64, b, 0, .75, orn=.2)
    rc.mel(96, a, 0, .75, orn=.35); fd.mel(96, a, -1, .55)
    rc.mel(128, b, 0, .8, orn=.3); al.mel(128, b, 0, .5, shift=-2); fd.mel(128, "1:4 | 4:4 | 3:4 | 2:4 | 1:4 | 4:4 | 2:4 | 1:4", -1, .5)
    return t


# ---------------------------------------------------------- THE LEDGE TAVERN
LJ_A = "1 3 5 5 3 5 | 6 5 4 3:2 1 | 2 4 2 7, 2 4 | 3 2 1 1:2 5, | 1 3 5 5 3 5 | 6 1' 6 5:2 3 | 4 3 2 7, 1 2 | 1:3 1:2 5,"
LJ_B = "1':2 1' 7 6 5 | 6:2 6 5 4 3 | 4 5 6 1' 6 4 | 2:3 2:2 5 | 1':2 1' 7 6 5 | 6 1' 6 4 6 4 | 2 4 2 7, 1 2 | 1:3 1:3"
LJ_C = "3 1 3 5 3 5 | 1' 5 1' 3':3 | 2' 7 5 7 5 4 | 5 4 2 4:3 | 3 1 3 5 3 5 | 1' 2' 1' 6:2 4 | 7 5 4 2 4 7, | 1:3 1:3"
LJ_PA, LJ_PB, LJ_PC = [1, 4, 7, 1, 1, 4, 7, 1], [1, 4, 4, 7, 1, 4, 7, 1], [1, 1, 7, 7, 1, 4, 7, 1]


def ledge_jig():
    """D mixolydian jig: fiddle, strumstick, bones on the table, the room clapping."""
    t = Track(336, 6, 72, 62, "mixo", 102, rev=1.1, revdark=5000, dly=0)
    fd = t.stem("fiddle", FIDDLE, -5, .22, 0, 180, pan=-.12)
    rc = t.stem("recorder", SOPREC, -9, .25, 0, 350, 9000, pan=.3)
    sk = t.stem("strum", STRUM, -9.5, .15, 0, 110, pan=.3)
    bs = t.stem("bass", BASSPIZZ, -8, .12, 0, 45)
    fr = t.stem("bodhran", FRAME, -11, .15, 0, 50, pan=-.25)
    mu = t.stem("muted", FRAMEMUTE, -15, .15, 0, 90, pan=-.25)
    cl = t.stem("claps", CLAPS, -17, .3, 0, 300, pan=.1)
    bo = t.stem("bones", WOOD, -21, .25, 0, 500, pan=.45)
    cb = t.stem("box", CHAMBER, -14, .25, 0, 130, 5000)
    A, B, C = (LJ_A, LJ_PA), (LJ_B, LJ_PB), (LJ_C, LJ_PC)
    form = [A, A, B, B, C, C, A, B, C]
    pr = [d for f in form for d in f[1]]
    for i, d in enumerate(pr):
        b = i * 6; s = i // 8
        root = t.deg(d - 1 if d < 6 else d - 8, -2)
        if s > 0 or i >= 4:
            bs.at(b, root, 2, .8); bs.at(b + 3, root + 7, 2, .62)
            strum(sk, t, i, d, (0, 2, 3, 5), 55, .6, spread=.018)
        if s > 0:
            fr.hits(b, "X..x.o" if i % 4 != 3 else "X.xx.x", 1, .75); mu.hits(b, ".oo.o." if i % 2 else "..o.oo", 1, .6)
        if s in (3, 5, 7, 8): cl.hits(b, "...X..", 1, .7)
        if s in (2, 3, 6, 8): bo.hits(b, "x.xx.x", 1, .6)
        if s in (4, 5, 8):
            for m in t.chord(d, 3, 57): cb.at(b, m, 5.8, .6)
    for k, (m, _) in enumerate(form):
        b = k * 48
        fd.mel(b, m, 1 if k in (1, 3, 5, 7, 8) else 0, .82, orn=.12, gate=.9) if m != LJ_C else fd.mel(b, m, 0, .82, orn=.12, gate=.9)
        if k in (3, 5, 7, 8): rc.mel(b, m, 1, .65, gate=.85)
    return t


# ----------------------------------------------------------------- MOONWELL
def moonwell():
    """D dorian, three in a bar, very late: hand chimes, thumb piano, an ocarina across the water."""
    t = Track(66, 3, 32, 62, "dorian", 103, rev=4.6, revdark=5200, dly=1.0)
    ch = t.stem("chimes", CHIME, -8, .45, .25, 150, 9000, pan=.2)
    ka = t.stem("kalimba", KALIMBA, -9, .4, .3, 150, 9000, pan=-.3)
    oc = t.stem("ocarina", OCARINA, -6, .5, .22, 250, 7000, pan=.1)
    st = t.stem("strings", SLOWSTR, -12, .5, 0, 110, 7000)
    ce = t.stem("cello", CELLO, -9, .4, 0, 60, pan=-.15)
    hp = t.stem("harp", HARP, -12, .45, .2, 70, pan=.35)
    pr = [1, 4, 1, 4, 3, 7, 1, 1] * 2 + [4, 1, 7, 1, 4, 3, 7, 1] + [1, 4, 1, 4, 3, 7, 1, 1]
    pads(st, t, pr, 0, 1, 3, 57, .5)
    for i, d in enumerate(pr):
        c = t.chord(d, 3, 62)
        ch.at(i * 3, c[i % 3] + 12, 3, .5); ch.at(i * 3 + 1.5, c[(i + 1) % 3], 2, .34)
        arp(ka, i * 3, c, [0, 2, 1, 3, 2, 1] if i % 2 == 0 else [2, None, 3, 1, None, 2], .5, .5)
        if i % 2 == 0: hp.at(i * 3, t.deg(d - 1 if d < 6 else d - 8, -2), 3, .5); hp.at(i * 3 + 1, t.deg(d - 1 if d < 6 else d - 8, -1), 3, .35)
    a = "5:2 4 | 6:2 1' | 5:3 | 4:1.5 2:.5 1 | 3:2 5 | 2:2 4 | 1:3 | -:3"
    oc.mel(24, a, 1, .68, orn=.3)
    ce.mel(48, "6:2 1' | 5:3 | 4:2 2 | 3:2 1 | 4:2 6 | 5:2 3 | 2:2 7, | 1:3", 0, .7)
    oc.mel(72, "5:2 1' | 6:2 4 | 5:3 | 4:1.5 2:.5 1 | 3:2 5 | 4:1 2:2 | 1:3 | -:3", 1, .65, orn=.3); ce.mel(72, "1:3 | 4:3 | 3:3 | 4:3 | 3:3 | 2:3 | 1:3 | 1:3", -1, .5)
    return t


# ------------------------------------------------------------ RAIN ON SLATE
def rain_on_slate():
    """A minor, a wet afternoon: upright piano, clarinet at the window, cellos."""
    t = Track(74, 4, 32, 69, "aeolian", 104, rev=2.4, revdark=4200, dly=.75)
    pn = t.stem("piano", PIANO, -5, .3, .1, 50, 9000)
    tn = t.stem("tune", PIANO, -5, .32, .12, 150, 10000, pan=.12)
    cl = t.stem("clarinet", CLARINET, -7, .4, .1, 150, 7000, pan=-.25)
    ce = t.stem("cellos", CELLI, -11, .4, 0, 60, 5000)
    st = t.stem("strings", SLOWSTR, -14, .45, 0, 180, 7000)
    t.bed("rain", -33, 1400, 9000, .25, .1)
    A, B = [1, 6, 3, 7, 1, 6, 4, 5], [6, 7, 3, 1, 4, 1, 7, 5]
    pr = A + A[:6] + [7, 1] + B + A[:6] + [7, 1]
    for i, d in enumerate(pr):
        b = i * 4; lo = t.deg(d - 1 if d < 5 else d - 8, -2)
        c = t.chord(d, 3, 57)
        pn.at(b, lo, 4, .55)
        for k, m in enumerate([lo + 12, c[1], c[2], c[1], c[0] + 12, c[2], c[1]]):
            pn.at(b + .5 + k * .5, m, min(2, 3.5 - k * .5), .3 + .06 * (k == 3))
    tune = "5:1.5 3:.5 2:1 1:1 | 3:3 1:1 | 5:1.5 7:.5 5:1 3:1 | 2:4 | 5:1.5 3:.5 2:1 1:1 | 6:2 5:1 3:1 | 4:1.5 3:.5 1:2 | 2:4"
    tune2 = "5:1.5 3:.5 2:1 1:1 | 3:3 1:1 | 5:1.5 7:.5 1':1 5:1 | 4:2 2:2 | 3:1.5 5:.5 1':2 | 6:2 5:1 3:1 | 2:1.5 3:.5 2:1 7,:1 | 1:4"
    tn.mel(0, tune, 0, .62, slide=False)
    cl.mel(32, tune2, 0, .7, orn=.1)
    tn.mel(64, "1':2 7:1 6:1 | 7:2 5:1 2:1 | 5:3 3:1 | 1:4 | 6:2 4:1 1:1 | 3:3 1:1 | 2:2 4:1 2:1 | 2:4", 0, .68, slide=False)
    cl.mel(64, "3:4 | 2:4 | 5:4 | 3:4 | 4:4 | 3:4 | 2:4 | 2:4", 0, .5)
    tn.mel(96, tune2, 0, .62, slide=False); cl.mel(96, tune2, -1, .5)
    pads(ce, t, pr[8:], 8, 1, 2, 45, .5); pads(st, t, pr[16:], 16, 1, 3, 60, .5)
    return t


# ------------------------------------------------------------- MASONS' REEL
MR_A = "1:1 1:.5 2:.5 3:.5 4:.5 5:1 | 7:.5 5:.5 4:.5 5:.5 3:.5 1:.5 1:1 | 7,:1 7,:.5 1:.5 2:.5 1:.5 2:.5 4:.5 | 5:.5 4:.5 3:.5 4:.5 5:2"
MR_A2 = "1:1 1:.5 2:.5 3:.5 4:.5 5:1 | 7:.5 1':.5 7:.5 5:.5 4:1 6:1 | 5:.5 4:.5 2:.5 4:.5 3:.5 2:.5 7,:1 | 1:2 1:1 -:1"
MR_B = "1':1 7:.5 1':.5 5:.5 7:.5 1':1 | 1':.5 2':.5 1':.5 7:.5 5:2 | 4:1 4:.5 5:.5 7:.5 5:.5 4:.5 2:.5 | 4:.5 5:.5 7:.5 5:.5 4:1 2:1"
MR_B2 = "1':1 7:.5 1':.5 5:.5 7:.5 1':1 | 1':.5 3':.5 2':.5 1':.5 6:1 4:1 | 5:.5 4:.5 2:.5 4:.5 3:.5 2:.5 7,:1 | 1:2 1:2"
MR_P = {"A": [1, 1, 7, 5, 1, 4, 7, 1], "B": [1, 1, 7, 7, 1, 4, 7, 1]}


def masons_reel():
    """E dorian reel, knocked out on whatever the builders have to hand."""
    t = Track(212, 4, 80, 64, "dorian", 105, rev=1.3, dly=0)
    fd = t.stem("fiddle", FIDDLE, -5.5, .22, 0, 180, pan=-.2)
    al = t.stem("alto", ALTOREC, -6, .28, 0, 250, 9000, pan=.2)
    sk = t.stem("strum", STRUM, -9, .15, 0, 110, pan=.35)
    pz = t.stem("harp", FOLKHARP, -11, .2, 0, 90, pan=-.4)
    bs = t.stem("bass", BASSPIZZ, -7.5, .12, 0, 45)
    dm = t.stem("doum", DOUM, -10, .15, 0, 60, pan=.1)
    tk = t.stem("tek", TEK, -15, .15, 0, 300, pan=.15)
    fr = t.stem("frame", FRAME, -13, .15, 0, 50, pan=-.15)
    an = t.stem("chisel", ANVIL, -27, .4, 0, 1500, pan=.6)
    cl = t.stem("claps", CLAPS, -18, .3, 0, 300)
    st = t.stem("strings", STRINGS, -14, .35, 0, 140)
    form = "AABBAABBAB"
    pr = [d for f in form for d in MR_P[f]]
    for i, d in enumerate(pr):
        b = i * 4; s = i // 8
        root = t.deg(d - 1 if d < 5 else d - 8, -2)
        bs.at(b, root, 2, .8); bs.at(b + 2, root + (7 if d != 6 else 0), 2, .6)
        if s > 0: strum(sk, t, i, d, (0, 1, 1.5, 2, 3, 3.5), 55, .58, spread=.014)
        if s in (4, 5, 8): arp(pz, b, t.chord(d, 3, 64), [0, 1, 2, 3, 2, 1, 2, 1], .5, .55)
        if s > 1: dm.hits(b, "X..x..x." if i % 2 == 0 else "X..xx.x.", .5, .8); tk.hits(b, "..x.o.xo" if i % 4 != 3 else "..x.xoxx", .5, .65)
        if s == 1 or s > 5: fr.hits(b, "X.....x.", .5, .7)
        if s in (3, 7, 9): cl.hits(b, ".x.x", 1, .7)
        if s > 1: an.hits(b, "...x" if i % 2 else "....", 1, .5)
    pads(st, t, pr[48:], 48, 1, 3, 59, .5)
    T = {"A": MR_A + " | " + MR_A2, "B": MR_B + " | " + MR_B2}
    for s, f in enumerate(form):
        if s not in (4,): fd.mel(s * 32, T[f], 0 if s in (0, 1, 5) else (0 if f == "B" else 1), .8, orn=.1, gate=.88)
        if s in (1, 3, 4, 5, 7, 8, 9): al.mel(s * 32, T[f], 1 if f == "A" else 0, .72, orn=.15, gate=.85)
    return t


# ------------------------------------------------------------ GARDEN WALTZ
GW_A = "3:2 5 | 1':2 7 | 6:2 5 | 5:3 | 4:2 6 | 5:2 3 | 2:2 3 | 2:3"
GW_A2 = "3:2 5 | 1':2 7 | 6:2 1' | 5:3 | 4 5 6 | 5:2 3 | 2:2 7, | 1:3"
GW_B = "6:2 1' | 2':2 1' | 7:2 5 | 5:3 | 6:2 7 | 1':2 6 | 5:2 #4 | 5:3"
GW_B2 = "6:2 1' | 2':2 1' | 7 1' 2' | 3':3 | 4':2 2' | 1':2 5 | 4:2 7, | 1:3"
GW_PA, GW_PA2 = [1, 1, 4, 1, 4, 1, 2, 5], [1, 1, 4, 1, 4, 1, 5, 1]
GW_PB, GW_PB2 = [4, 4, 5, 1, 4, 4, 5, 5], [4, 4, 5, 1, 4, 1, 5, 1]


def garden_waltz():
    """B flat major: a flute among the herb beds, harp, plucked strings, small bells."""
    t = Track(138, 3, 72, 70, "ionian", 106, rev=2.2, dly=1)
    fl = t.stem("flute", FLUTE, -5, .35, .08, 250, 10000, pan=.1)
    cl = t.stem("clarinet", CLARINET, -7.5, .3, .05, 150, 8000, pan=-.2)
    hp = t.stem("harp", HARP, -7.5, .3, .08, 70, pan=-.35)
    pz = t.stem("pizz", PIZZ, -9, .25, 0, 90, pan=.2)
    bs = t.stem("bass", BASSPIZZ, -9, .2, 0, 45)
    gl = t.stem("glock", GLOCK, -16, .4, .2, 600, 11000, pan=.4)
    st = t.stem("strings", STRINGS, -12.5, .4, 0, 150)
    ob = t.stem("oboe", OBOE, -8.5, .32, .05, 220, 9000, pan=.25)
    intro = [1, 4, 1, 5, 1, 4, 5, 1]
    pr = intro + GW_PA + GW_PA2 + GW_PB + GW_PB2 + GW_PA + GW_PA2 + GW_PB + GW_PB2
    for i, d in enumerate(pr):
        b = i * 3; c = t.chord(d, 3, 58)
        bs.at(b, t.deg(d - 1 if d < 5 else d - 8, -2 if d != 5 else -1) - (0 if d != 5 else 0), 1, .7)
        arp(hp, b, t.chord(d, 3, 58), [0, 1, 2, 3, 4, 3] if i % 2 == 0 else [0, 2, 3, 4, 3, 2], .5, .5)
        if i >= 8:
            for x in (1, 2):
                for m in c: pz.at(b + x, m, .5, .5 if x == 1 else .38)
        if i % 4 == 0 and i >= 24: gl.at(b, c[2] + 24, 1, .5); gl.at(b + 1, c[1] + 24, 1, .35); gl.at(b + 2, c[0] + 24, 1, .3)
    fl.mel(24, GW_A + " | " + GW_A2, 0, .72, orn=.12)
    cl.mel(72, GW_B, -1, .72); fl.mel(96, GW_B2, 0, .75, orn=.1)
    ob.mel(120, GW_A, 0, .7, orn=.12); fl.mel(144, GW_A2, 0, .72, orn=.12); cl.mel(144, "1:3 | 1:3 | 4:3 | 3:3 | 6:3 | 5:3 | 4:3 | 3:3", 0, .5)
    fl.mel(168, GW_B + " | " + GW_B2, 0, .78); ob.mel(168, GW_B + " | " + GW_B2, 0, .5, shift=-2)
    pads(st, t, pr[24:40], 24, 1, 3, 58, .5); pads(st, t, pr[56:], 56, 1, 3, 58, .6)
    return t


# --------------------------------------------------------------- OLD STONE
OS_A = "1:1.5 2:.5 3:1 5:1 | 4:1.5 3:.5 2:2 | 3:1.5 4:.5 5:1 1':1 | 7:2 5:2"
OS_A2 = "6:1.5 5:.5 4:1 6:1 | 5:1.5 3:.5 1:2 | 2:1 3:.5 2:.5 7,:1 2:1 | 1:4"
OS_B = "1':2 7:1 5:1 | 6:2 4:2 | 5:1.5 4:.5 3:1 1:1 | 2:4"
OS_PA, OS_PA2, OS_PB = [1, 7, 3, 5], [4, 1, 7, 1], [1, 4, 1, 5]


def old_stone():
    """A dorian pavane, older than the town: bowed psaltery, low recorders, a small organ."""
    t = Track(80, 4, 32, 69, "dorian", 107, rev=3.8, revdark=5000, dly=.5)
    ps = t.stem("psaltery", BOWPSALT, -6.5, .45, .1, 250, 9000, pan=.15)
    pl = t.stem("plucked", PSALTERY, -11, .4, .2, 300, 10000, pan=.4)
    tr = t.stem("tenor", TENREC, -6.5, .4, .06, 180, 8000, pan=-.1)
    br = t.stem("bass", BASSREC, -9, .35, 0, 120, 6000, pan=-.3)
    og = t.stem("organ", CHAMBER, -11, .45, 0, 70, 5000)
    hp = t.stem("harp", FOLKHARP, -9.5, .35, .1, 80, pan=-.35)
    fr = t.stem("drum", FRAME, -11, .35, 0, 50)
    tb = t.stem("tamb", TAMB, -24, .35, 0, 1000, pan=.3)
    pr = (OS_PA + OS_PA2) + (OS_PA + OS_PA2) + (OS_PB + OS_PA2) + (OS_PA + OS_PA2)
    for i, d in enumerate(pr):
        b = i * 4; root = t.deg(d - 1 if d < 5 else d - 8, -2)
        for m in (root, root + 7): og.at(b, m if m > 40 else m + 12, 4, .6)
        strum(hp, t, i, d, (0, 2) if i % 2 == 0 else (0, 2, 3), 57, .55, spread=.05)
        fr.hits(b, "X..xx.x." if i % 2 else "X...x.x.", .5, .7)
        if i >= 16: tb.hits(b, "..x...x.", .5, .5)
        if i >= 8: arp(pl, b, t.chord(d, 3, 72), [0, None, 2, 1, 3, None, 2, None], .5, .5)
    a = OS_A + " | " + OS_A2
    tr.mel(0, a, 0, .72, orn=.25)
    ps.mel(32, a, 0, .72); br.mel(32, "1:4 | 7,:4 | 3:4 | 2:4 | 4:4 | 3:4 | 2:4 | 1:4", -1, .6)
    tr.mel(64, OS_B + " | " + OS_A2, 0, .75, orn=.2); ps.mel(80, OS_A2, 0, .55)
    ps.mel(96, a, 0, .75); tr.mel(96, "6,:1.5 7,:.5 1:1 3:1 | 2:1.5 1:.5 7,:2 | 1:1.5 2:.5 3:1 3:1 | 5:2 2:2", 0, .6); tr.mel(112, OS_A2, 0, .6, shift=-2); br.mel(96, "1:4 | 7,:4 | 3:4 | 2:4 | 4:4 | 3:4 | 2:4 | 1:4", -1, .6)
    return t


# ----------------------------------------------------------- SIXTEEN GATES
SG_A = "5:1 1':2 7:.5 5:.5 | 6:3 5:1 | 4:1 6:2 5:.5 4:.5 | 5:4 | 5:1 1':2 7:.5 1':.5 | 2':2 1':1 6:1 | 5:1.5 6:.5 5:1 2:1 | 1:4"
SG_B = "3':2 2':1 1':1 | 7:2 5:2 | 6:1 1':1 6:1 5:1 | 5:4 | 4:1.5 5:.5 6:1 1':1 | 7:1.5 1':.5 2':2 | 1':2 7:1 6:1 | 7:4"
SG_PA, SG_PB = [1, 4, 4, 1, 1, 2, 5, 1], [6, 3, 4, 1, 4, 5, 6, 5]


def sixteen_gates():
    """C major, setting out: the Wall motif on horn and trumpet, a rope drum, all the strings."""
    t = Track(104, 4, 40, 60, "ionian", 108, rev=2.6, dly=0)
    hn = t.stem("horn", HORN, -5.5, .35, 0, 120, 7000, pan=-.2)
    tp = t.stem("trumpet", TRUMPET, -7, .35, 0, 220, 8000, pan=.2)
    st = t.stem("strings", STRINGS, -9, .35, 0, 120)
    sp = t.stem("spicc", SPICC, -9.5, .25, 0, 120, pan=.25)
    ce = t.stem("cellos", CELLI, -9, .3, 0, 50, pan=-.1)
    lb = t.stem("low", LOWBRASS, -12, .35, 0, 50, 4000)
    sn = t.stem("snare", SNARE, -16, .3, 0, 150)
    bd = t.stem("bigdrum", BIGDRUM, -11, .3, 0, 35)
    fl = t.stem("flute", FLUTE, -11, .4, 0, 300, 10000, pan=.35)
    pr = SG_PA + SG_PA + SG_PB + SG_PA + SG_PB
    for i, d in enumerate(pr):
        b = i * 4; s = i // 8; c = t.chord(d, 3, 60)
        root = t.deg(d - 1 if d < 5 else d - 8, -1)
        ce.at(b, root - 12, 2, .7); ce.at(b + 2, root - 12, 2, .6)
        arp(sp, b, c, [0, 0, 1, 0, 2, 0, 1, 0] if i % 2 == 0 else [0, 0, 2, 0, 3, 2, 1, 2], .5, .6, .2)
        sn.hits(b, "x.oox.x.x.ooxoxo" if i % 4 != 3 else "x.oox.x.xoxoxxxx", .25, .45 if s < 2 else .65)
        if i % 2 == 0 or s in (2, 4): bd.at(b, 60, 1, .7)
        if s in (2, 3, 4):
            for m in (root - 12, root - 5 if d != 7 else root - 6): lb.at(b, m, 3.8, .55)
    pads(st, t, pr[8:], 8, 1, 3, 60, .6)
    hn.mel(0, SG_A, 0, .7); hn.mel(32, SG_A, 0, .75); fl.mel(32, SG_A, 1, .6)
    tp.mel(64, SG_B, 0, .75); hn.mel(64, "1:4 | 2:4 | 1:4 | 3:4 | 4:4 | 5:4 | 3:4 | 2:4", 0, .6)
    hn.mel(96, SG_A, 0, .8); st.mel(96, SG_A, 1, .7)
    tp.mel(128, SG_B, 0, .85); st.mel(128, SG_B, 1, .75); fl.mel(128, SG_B, 1, .6); hn.mel(128, "1:4 | 2:4 | 1:4 | 3:4 | 4:4 | 5:4 | 3:4 | 2:4", 0, .65)
    return t


# ------------------------------------------------- LAST LIGHT ON THE CLIFF
def last_light():
    """D flat major, the sun going under the edge of the world: a cello and a harp."""
    t = Track(60, 4, 24, 61, "ionian", 109, rev=3.4, revdark=5500, dly=.75)
    hp = t.stem("harp", HARP, -7, .35, .12, 60, pan=.25)
    ce = t.stem("cello", CELLO, -4.5, .4, .04, 60, 8000, pan=-.15)
    st = t.stem("strings", SLOWSTR, -11, .5, 0, 110, 8000)
    hn = t.stem("horn", HORN, -13, .55, 0, 120, 4000, pan=-.35)
    ob = t.stem("oboe", OBOE, -8.5, .45, .08, 220, 8000, pan=.15)
    ch = t.stem("chimes", CHIME, -18, .5, .25, 400, 9000, pan=.45)
    A, B = [1, 3, 4, 1, 6, 4, 2, 5], [4, 5, 3, 6, 2, 5, 1, 1]
    pr = A + B + A[:6] + [5, 1]
    for i, d in enumerate(pr):
        b = i * 4; c = t.chord(d, 3, 58); root = t.deg(d - 1 if d < 5 else d - 8, -2)
        hp.at(b, root if root > 30 else root + 12, 4, .55)
        arp(hp, b + .5, c, [0, 1, 2, 3, 4, 3, 2] if i % 2 == 0 else [1, 2, 3, 5, 4, 3, 1], .5, .42, .3)
        if i >= 8 and i % 2 == 0: ch.at(b + 2, c[2] + 12, 3, .4)
    pads(st, t, pr[4:], 4, 1, 3, 56, .5)
    ce.mel(0, "5:3 3:1 | 7,:2 2:1 5,:1 | 1:1.5 2:.5 4:1 6:1 | 5:4 | 1':2 7:1 6:1 | 6:1.5 5:.5 4:1 1:1 | 2:1.5 3:.5 4:1 6:1 | 5:4", -1, .8)
    ob.mel(32, "6:2 1':1 6:1 | 7:2 5:2 | 5:1.5 7:.5 5:1 3:1 | 3:4 | 4:2 6:1 4:1 | 5:1.5 4:.5 2:2 | 1:4 | -:4", 0, .7)
    ce.mel(32, "4:4 | 2:4 | 7,:4 | 1:4 | 2:4 | 2:2 7,:2 | 1:4 | 3:2 5,:2", -1, .55)
    ce.mel(64, "5:3 3:1 | 7,:2 2:1 5,:1 | 1:1.5 2:.5 4:1 6:1 | 5:4 | 1':2 2':1 3':1 | 1':1.5 6:.5 4:1 6:1 | 5:1.5 4:.5 2:2 | 1:4", -1, .85)
    hn.mel(64, "3:4 | 5:4 | 4:4 | 3:4 | 1:4 | 4:4 | 2:4 | 1:4", -1, .5)
    return t


SONGS = {f.__name__: f for f in (lantern_way, ledge_jig, moonwell, rain_on_slate, masons_reel, garden_waltz, old_stone, sixteen_gates, last_light)}
