"""The music of the land beyond the Wall (Dec 23 2026): a playlist for the road and one
for fights. Original, written out by hand in note names: D5:1.5 = one and a half beats,
-:1 = rest, ! = accent; octave and length carry on until changed.

Two ideas run through all of it:
  the ROAD   1  5  b7  4   long, short, long, and a last note that will not settle.
             All fifths and sevenths, so it stays itself in any mode or metre.
  the WALL   5  1' 7  5  6   from the older pieces, hidden rather than announced.
Heat: every fight is two files that play together. 1 is the fight, 2 is what
joins in when it turns against you."""
from band import *
TAIKO, BOOM, CHOIR_A, CHOIR_O, CHOIR_U, DUDUK = synth.TAIKO, synth.BOOM, synth.CHOIR_A, synth.CHOIR_O, synth.CHOIR_U, synth.DUDUK

# ------------------------------------------------------------------- the hooks
# Bare, as sent to the critic; the pieces below use these very strings.
HOOKS = {
    # name: (beats a minute, beats in a bar, tonic, mode, tune)
    "past_the_last_lantern": (92, 4, 62, "mixo",
        "D4:1.5 A4:.5 C5:1.5 G4:3 A4:.5 B4 A4 | F#4:1.5 D5:.5 C5 B4:1 G4:.5 A4:3 E4:.5 F#4 | "
        "D4:1.5 A4:.5 C5:1.5 G4:2 C5:.5 D5:1 E5 | F5:2.5 E5:.5 D5 C5 D5:3 -:1"),
    "here_be_teeth": (118, 7, 48, "aeolian",
        "C3:.5 -:.5 C3:.5 Eb3 -:.5 F#3:.5 G3:1 B3:.5 C4 -:.5 Ab3:.5 G3 F#3 | "
        "C3:.5 -:.5 C3:.5 Eb3 -:.5 F#3:.5 G3 Bb3 A3:1 Ab3:.5 G3 Db3:1 | "
        "C4:.5 -:.5 C4:.5 Bb3 -:.5 A3:.5 Ab3:1 Eb3:.5 G3 -:.5 F3:.5 F#3:1 | G3:.5 F#3 G3 B2:1 D3:.5 C3:1 -:3"),
    "fireflies_and_bad_ideas": (144, 3, 64, "ionian",
        "B4:1 E5:.5 D#5 G#5:1 F#5:1.5 E5:.5 C#5:1.5 A4:.5 C#5 B4 F#5:1.5 E5:1.5 D#5:.5 D5 C5:3 | "
        "B4:1 E5:.5 D#5 B5:1.5 A5:.5 G#5 F#5 C#5:1 E5:.5 G#5 F#5:1.5 D#5:.5 C#5 B#4:1.5 C#5:.5 E5 G5:3"),
    "the_long_grass_moves": (104, 5, 57, "aeolian",
        "A4:1.5 E5:.5 G5:1.5 D5:2.5 Eb5:.5 D5 C5:1 A4:2 | A4:1.5 E5:.5 G5:1.5 C5:2 B4:.5 C5 D5 E5:2.5 -:.5 | "
        "F5:1.5 E5:.5 C5 A4:1.5 G4:1 Bb4:2.5 A4:.5 F4 E4:1.5"),
    "crown_of_the_far_hills": (138, 3, 64, "lydian",
        "B4:1 E5:1.5 D#5:.5 B4:1.5 C#5:2 B4:.5 A#4 G#4:1 E4:.5 F#4:2.5 B4:.5 | "
        "B4:1 G#5:1.5 F#5:.5 E5:1.5 D5:2 C#5:.5 A4 B4:1 C#5:.5 E5:3"),
    "night_without_walls": (58, 4, 54, "aeolian",
        "C#5:3.5 F#4:.5 A4:1.5 B4:.5 E5:3 D5:.5 C#5:1.5 A4:.5 | B4:3 C#5:.5 A4 F4:3.5 -:1"),
    "steel_before_breakfast": (152, 4, 67, "aeolian",
        "G4:.5 Bb4 D5:1.5 C5:.5 Bb4 A4:1 F4:.5 G4:1 D4 F4:.5 G4 | Bb4:.5 D5 F5:1.5 Eb5:.5 D5 C5:1 A4:.5 D5:3 | "
        "G4:.5 Bb4 D5:1.5 C5:.5 Bb4 A4:1 F4:.5 Eb5:1.5 D5:.5 C5 Bb4 | A4:.75 Bb4 C5:.5 D5:1.5 F#4:1 G4:2.5 -:1"),
    "teeth_and_torchlight": (156, 3.5, 62, "dorian",
        "D5:1 A4:.5 B4 C5 B4 A4 G#4 F4 G#4 A4:2.5 | E5:.5 D5 C5 D5 E5 F5:1 E5:.5 C5 D5:2 | "
        "D5:1 A4:.5 B4 C5 B4 A4 G#4 A4 B4 C5:1.5 B4:.5 | A4 F5:1 E5:.5 D5 C5 B4 A4 G#4 F4 D4:2"),
    "blood_on_the_map": (198, 3, 61, "harmonic",
        "C#4:1 G#4:.5 B4:1.5 F#4:1 A4:.5 G#4:1 F#4:.5 | E4:1 F#4:.5 D#4:1 C4:.5 C#4:2.5 G#4:.5 | "
        "C#5:1 B#4:.5 C#5:1 D#5:.5 E5:1.5 A4:1 B#4:.5 | C#5:1 G#4:.5 F#4:1 D4:.5 C#4:3"),
    "big_ugly_things": (318, 12, 47, "aeolian",
        "B2:2 B2:1 D3:2 E3:1 F3:2 E3:1 D3:3 | B2:2 A2:1 B2:3 -:2 F#3:1 E3:2 D3:1 | "
        "B2:2 B2:1 D3:2 E3:1 F3:2 F#3:1 A3:3 | G3:2 F#3:1 F3:2 D3:1 B2:5 -:1"),
    "everything_you_carry": (168, 4, 64, "aeolian",
        "B4:1 E5:2.5 D5:.5 B4:1.5 C5:2.5 | B4:.5 A4 G4:1 A4:.5 B4 D5:1.5 F#4:3.5 | "
        "B4:1 G5:2.5 F#5:.5 E5:1.5 D5:2.5 | C5:.5 D5 E5:1.5 D#5:.5 F#5:1 B4:3.5 -:.5"),
    "not_today": (176, 5, 65, "aeolian",
        "F4:1.5 C5:.5 Eb5:1.5 Bb4:2 Ab4:.5 Bb4 C5 G4:1.5 Ab4:1 | F4:1.5 C5:.5 Eb5:1.5 F5:2.5 Eb5:.5 C5 Db5:2 -:1.5"),
}


def sketch(name):
    """The bare tune over nothing, for the critic's reader."""
    bpm, bpb, tonic, mode, text = HOOKS[name]
    n = sum(d for *_, d, _ in synth.parse(Song(bpm, bpb, 1, tonic, mode, 1).degrees(text)))
    t = Song(bpm, bpb, max(1, int(np.ceil(n / bpb - 1e-6))), tonic, mode, 1)
    t.short = n
    t.tune(t.stem("tune", FIDDLE), 0, text)
    return t


# --------------------------------------------------------------------- helpers
def groove(s, bar, n, pats, step=.25, vel=.8, midi=60, fill=None, every=8):
    """Bars of drum patterns, never the same twice running and never quite as written:
    a drummer drops a ghost note here and adds one there. `fill` ends every `every` bars."""
    rng, last = s.t.rng, None
    for i in range(n):
        k = i % len(pats) if i < len(pats) else rng.choice([q for q in range(len(pats)) if q != last or len(pats) == 1])
        p, last = pats[k], k
        if i:
            p = "".join("." if c == "o" and rng.random() < .15 else "o" if c == "." and "o" in p and rng.random() < .05 else c for c in p)
        if fill and (i + 1) % every == 0: p = fill[(i // every) % len(fill)]
        s.hits((bar + i) * s.t.bpb, p, step, vel, midi)


def hold(s, bar, names, lo, vel=.6, n=None, beats=None, gap=0.0):
    """One chord a bar (or every `beats`)."""
    d = beats or s.t.bpb
    for i, c in enumerate(names.split()):
        for m in voiced(c, lo, n): s.at(bar * s.t.bpb + i * d, m, d - gap, vel)


def stab(s, bar, names, lo, at, vel=.85, n=None, dur=.25):
    for i, c in enumerate(names.split()):
        spots = at[i % len(at)]
        for b in spots:
            for m in voiced(c, lo, n): s.at((bar + i) * s.t.bpb + b, m, dur, vel * (1.1 if b == spots[0] else 1))


def bassline(s, bar, names, lo, pats, vel=.8, tr=0):
    """pats: per bar, (beat, semitones over the bass or 'r5','3', length)."""
    for i, c in enumerate(names.split()):
        b, r, q = chord(c)
        low = above(lo, b)
        third = above(low, q[1]) if len(q) > 1 else low
        fifth = above(low, q[2] if len(q) > 2 else q[-1])
        for at, what, d in pats[i % len(pats)]:
            m = {"r": low, "3": third, "5": fifth, "8": low + 12, "5,": fifth - 12}.get(what, low + (what if isinstance(what, int) else 0))
            s.at((bar + i) * s.t.bpb + at, m, d, vel * (1.12 if at == 0 else .95))


def shift_chords(names, k):
    F = "C Db D Eb E F F# G Ab A Bb B".split()
    def one(c):
        m = re.match(r"^([A-G][#b]?)([^/]*)(?:/([A-G][#b]?))?$", c)
        up = lambda n: F[(PC[n[0]] + {"#": 1, "b": -1}.get(n[1:], 0) + k) % 12]
        return up(m[1]) + m[2] + ("/" + up(m[3]) if m[3] else "")
    return " ".join(one(c) for c in names.split())


# ======================================================== TEETH AND TORCHLIGHT
def teeth_and_torchlight():
    """D, seven eighths (2+2+3), 156. The brawl that breaks out round a fire: fiddles, war
    tuba and hand drums. The tune bites on G sharp. Turn, lament, breakdown, up a tone."""
    t = Song(156, 3.5, 84, 62, "dorian", 41, rev=1.5, dly=0)
    R = 3.5
    # --- the fight
    fi = t.stem("fiddle", FIDDLES, -4.5, .22, 0, 180, pan=-.12)
    vi = t.stem("violins", VIOLINS, -7.5, .32, 0, 200, pan=.2)
    lead = t.stem("horncall", HORNS, -6, .32, 0, 90, pan=.12)
    bn = t.stem("bones", BONES, -9, .25, 0, 70, pan=.22)
    ri = t.stem("riff", STRSHORT, -7, .14, 0, 60, pan=.1)
    tu = t.stem("tuba", WARTUBA, -8.5, .12, 0, 38)
    ou = t.stem("strum", real.STRUM, -9.5, .14, 0, 120, pan=-.35)
    lf = t.stem("lowflute", real.TENREC, -8, .4, 0, 180, pan=.15)
    pad = t.stem("violas", real.STRINGS, -13, .35, 0, 140)
    bd = t.stem("bigdrum", BIGDRUM, -7, .16, 0, 36)
    fs = t.stem("field", FIELD, -10, .16, 0, 150, pan=.1)
    dk = t.stem("doum", real.DOUM, -9.5, .12, 0, 70, pan=-.22)
    tk = t.stem("tek", real.TEK, -12.5, .14, 0, 250, pan=.3)
    tb = t.stem("tamb", TAMB, -18, .12, 0, 2500, pan=.4)
    cy = t.stem("clash", CLASH, -14, .25, 0, 500)
    rs = t.stem("rise", RISE, -15, .2, 0, 800)
    # --- when it turns against you
    kk = t.stem("kick", KICK, -7, .05, 0, 38, heat=2, fx=squash(.4))
    sn = t.stem("snare", RIM, -8, .14, 0, 130, heat=2, fx=squash(.5))
    tm = t.stem("toms", TOM3, -9, .14, 0, 55, pan=-.2, heat=2)
    be = t.stem("bell", BELL, -17, .12, 0, 1500, pan=-.35, heat=2)
    ch = t.stem("china", CHINA, -16, .18, 0, 800, pan=.3, heat=2)
    tp = t.stem("trumpets", TRUMPETS, -7, .28, 0, 200, pan=.15, heat=2)
    hi = t.stem("runs", real.SPICC, -9.5, .2, 0, 300, pan=.3, heat=2)
    eb = t.stem("bassgtr", EBASS, -8.5, .03, 0, 38, heat=2, fx=growl(.5, 4))
    co = t.stem("choir", CHOIR_A, -13, .45, 0, 220, heat=2)

    A = HOOKS["teeth_and_torchlight"][4]
    TUNE_END2 = "A4:.5 F5:1 E5:.5 G#5 A5 F5 E5 D5 C5 A4:2"      # the second ending climbs
    A2 = " | ".join(A.split(" | ")[:3]) + " | " + TUNE_END2
    cA, cA2 = "Dm Dm/F Am/C G Dm E/G# F Dm", "Dm Bbmaj7 Am G/B Gm E/G# F A"
    cB = "Dm E/D Fm G/F Gm A7/G Bb7 A7"
    cC, cC2 = "Bb F/A C Dm Bb Gm Asus A7", "Bb C/Bb F/A Dm Gm Bb Asus A7"
    RIFF = [[(0, "r", .25), (.75, "r", .25), (1.25, 3, .25), (1.5, 5, .25), (2, 6, .5), (2.5, 7, .25), (3, 3, .25)],
            [(0, "r", .25), (.75, "r", .25), (1.25, -2, .25), (1.75, "5,", .5), (2.5, -2, .25), (3, "r", .25)]]
    WALK = [[(0, "r", .4), (.75, "5", .25), (1.25, "8", .25), (2, "5", .4), (2.75, "3", .25), (3, "5", .4)],
            [(0, "r", .4), (.5, "8", .25), (1, "5", .4), (1.75, "3", .25), (2, "r", .6), (3, "5,", .4)]]
    TUBA = [[(0, "r", .4), (1.25, "5", .3), (2, "r", .6), (3, "5,", .4)], [(0, "r", .6), (1, "5", .4), (2, "r", .4), (2.75, "5,", .3)]]
    BD = ["X.....x.X.....", "X..x....X...x.", "X.....x.X..x..", "X..x..x.X....."]
    BDF = ["X..X..X.X.X.XX", "X.X..X..X..XXX"]
    FD = ["o.oxo.oxX.ooxo", "o.ox.oo.X.oxoo", "ooox.oxoX.ooxx", "o..xo.oxXo.oxo"]
    FDF = ["x.xxX.xxXxxxXx", "X.oxX.oxXoxxxX"]
    DK = ["X..xX..xX..x.x", "X.xoX..xX.x..x", "X..x.xo.X.x.xo", "X..xX.x.X..xx."]
    TK = ["..x...x...x.x.", "..x.x.x...xx.o", ".ox...xo..x.x.", "..x...x.x.x.xo"]
    TB = ["xoxoxoxoxoxoxo", "xooxoxxoxoxxoo"]

    def low(bar, ch, pats, v=.8):
        bassline(ri, bar, ch, 38, pats, v)
        bassline(ri, bar, ch, 50, pats, v * .8)

    def drums(bar, n, v=.8, full=True):
        groove(bd, bar, n, BD, vel=v, fill=BDF); groove(dk, bar, n, DK, vel=v * .9)
        groove(tk, bar, n, TK, vel=v * .85); groove(tb, bar, n, TB, vel=v * .7)
        if full: groove(fs, bar, n, FD, vel=v * .9, fill=FDF)

    def kit(bar, n, v=.85, half=False):
        groove(kk, bar, n, ["X..x..x.....x.", "X.....x.x...x.", "X..x....x.x...", "X.x...x....x.x"], vel=v, fill=["X.X.X.X.X.XXXX"])
        groove(sn, bar, n, ["....o...X....o", "...o....X..o..", "....o..oX....o", "...o....X.o..o"] if not half else ["........X....."], vel=v, fill=["....X...X.XxXX", "o.x.X..xX.xXXX"])
        groove(tm, bar, n, ["..........x.xx", "..............", "....x.x.......", ".............."], vel=v * .9)
        groove(be, bar, n, ["X.x.X.x.X.x.x."], vel=v * .8)

    bar = 0   # ---- the riff, and a hit that says it has started
    cy.at(0, 60, 1, .95); bd.at(0, 60, 1, 1)
    low(bar, "Dm Dm Dm Dm", RIFF, .95); bassline(tu, bar, "Dm Dm Dm Dm", 26, TUBA, .85)
    drums(bar, 4, .85); kit(bar, 4)
    stab(bn, bar, "Dm Dm Bb7 A7", 50, [[0], [], [0, .75], [0, 1.25, 2, 3]], .9, 3)
    bassline(eb, bar, "Dm Dm Dm Dm", 26, RIFF, .8)
    bar = 4   # ---- the tune
    t.tune(fi, bar * R, A, vel=.88)
    low(bar, cA, RIFF, .8); bassline(tu, bar, cA, 26, TUBA, .8); drums(bar, 8, .8); kit(bar, 8)
    stab(ou, bar, cA, 57, [[.5, 1.5, 2.5, 3], [.5, 1, 1.75, 2.5]], .7, 3, .5)
    bassline(eb, bar, cA, 26, WALK, .8)
    stab(tp, bar, cA, 60, [[], [], [], [1.25, 2, 2.75]], .8, 3)
    bar = 12  # ---- again, harmonised, the brass answering in the holes
    t.tune(fi, bar * R, A2, vel=.92)
    t.tune(vi, bar * R, "A4:3.5 Bb4:1 D5 F4:1.5 | A4:2.5 C5:1 B4:3.5 | Bb4:2 D5:1.5 E5:1.5 B4:2 | C5:2 A4:1.5 C#5:3.5", vel=.75)
    low(bar, cA2, RIFF, .85); bassline(tu, bar, cA2, 26, TUBA, .85); drums(bar, 8, .85); kit(bar, 8)
    stab(ou, bar, cA2, 57, [[.5, 1.5, 2.5, 3], [.5, 1, 1.75, 2.5]], .7, 3, .5)
    stab(bn, bar, cA2, 50, [[], [2, 2.5, 3], [], [.5, 2, 3], [], [2, 2.5, 3], [0, 1.25], [0, .75, 1.5, 2, 3]], .85, 3)
    bassline(eb, bar, cA2, 26, WALK, .8)
    stab(tp, bar, cA2, 62, [[], [2, 2.5, 3]], .8, 3)
    cy.at(bar * R, 60, 1, .8)
    bar = 20  # ---- the turn: the Road, sharpened, called up by thirds; fiddles answer
    CALL = "D4:1.5 A4:.5 C5:1.5 G#4:3 -:.5 | F4:1.5 C5:.5 Eb5:1.5 B4:3 -:.5 | G4:1.5 D5:.5 F5:1.5 C#5:3 -:.5 | F5:1.5 D5:.5 G#4:1.5 A4:1 C#5 E5:1.5"
    t.tune(lead, bar * R, CALL, vel=.92); t.tune(bn, bar * R, CALL, tr=-12, vel=.8)
    t.tune(tp, bar * R, CALL, vel=.85)
    t.tune(fi, bar * R, "-:4.5 B4:.25 C5 D5 E5 F5:.5 E5 G#4 -:4.5 D5:.25 Eb5 F5 G5 Ab5:.5 G5 B4 -:4.5 E5:.25 F5 G5 A5 Bb5:.5 A5 C#5 | "
                         "D5:.25 F5 G#5 F5 D5 F5 G#5 A5 Bb5:.5 A5 G#5 A5:.25 G5 F5 E5 D5 E5 F5 G5 A5:1.5", vel=.85)
    low(bar, cB, [RIFF[0], [(0, "r", .25), (.5, "r", .25), (1, "8", .25), (1.5, "r", .25), (2, "8", .4), (2.75, "r", .25), (3, "5", .4)]], .85)
    bassline(tu, bar, cB, 26, [[(0, "r", 1.4), (2, "r", 1.2)]], .85)
    groove(bd, bar, 8, ["X..x..x.X...X.", "X.....X.X.x.x."], vel=.9, fill=BDF); groove(fs, bar, 8, FD, vel=.8, fill=FDF)
    groove(dk, bar, 8, DK[2:], vel=.8); groove(tb, bar, 8, TB, vel=.6); kit(bar, 8, .9)
    bassline(eb, bar, cB, 26, [RIFF[0]], .8); hold(co, bar, cB, 62, .6, 3)
    cy.at(bar * R, 60, 1, .85); cy.at((bar + 4) * R, 60, 1, .75)
    bar = 28  # ---- the lament: what you stand to lose, over the running engine
    L1 = "F5:4 E5:1 D5:.5 C5:1.5 | E5:4 D5:.5 C5 A4:2 | Bb4:1 D5 F5:2 A5:1.5 G5 | E5:3.5 F5:.5 E5 C#5:2.5"
    L2 = "F5:4 E5:1 D5:.5 G5:1.5 | A5:3 G5:1 F5 E5:.5 C5:1.5 | D5:1 F5 Bb5:3 A5:.5 G5:1.5 | A5:4.5 G5:1 E5:1.5"
    t.tune(vi, bar * R, L1, vel=.85); t.tune(vi, (bar + 8) * R, L2, vel=.95); t.tune(vi, (bar + 8) * R, L2, tr=-12, vel=.7)
    t.tune(lead, bar * R, "-:7 | -:3.5 A3:1 D4 F4:1.5 | F4:3.5 D4:1 Bb3:2.5 | E4:3.5 C#4 | "
                          "D4:3.5 E4:1 G4:2.5 | A4:3.5 F4:2 D4:1.5 | D4:3.5 F4:1 D4:2.5 | E4:3.5 C#4:2 E4:1.5", vel=.7)
    for b0, c in ((bar, cC), (bar + 8, cC2)):
        low(b0, c, WALK, .68 if b0 == bar else .8); bassline(tu, b0, c, 26, TUBA, .7); hold(pad, b0, c, 55, .55, 4)
        drums(b0, 8, .62 if b0 == bar else .78, b0 != bar); kit(b0, 8, .75, b0 == bar)
        bassline(eb, b0, c, 26, WALK, .75); hold(co, b0, c, 62, .55 if b0 == bar else .7, 3)
        stab(ou, b0, c, 57, [[.5, 1.5, 2.5, 3], [.5, 1, 1.75, 2.5]], .6, 3, .5)
    t.tune(tp, (bar + 8) * R, L2, vel=.75)
    bar = 44  # ---- the tune goes down to the horns; fiddles dance on top of it
    t.tune(lead, bar * R, A2, tr=-12, vel=.95); t.tune(bn, bar * R, A2, tr=-12, vel=.7)
    t.tune(fi, bar * R, "A5:.25 G#5 A5 F5 D5 F5 A5 F5 E5:.5 F5 D5 -:3.5 | A5:.25 G5 E5 C5 E5 G5 A5 G5 E5:.5 C5 A4 B4:.25 D5 G5 D5 B4 D5 G5:2 | "
                         "-:3.5 G#5:.25 B5 G#5 E5 B4 E5 G#5 E5 B5:.5 G#5 E5 | C5:.25 F5 A5 F5 C5 F5 A5 F5 C6:.5 A5 F5 E5:.25 C#5 A4 C#5 E5 A5 E5:.5 C#5:1", vel=.78)
    low(bar, cA2, RIFF, .9); bassline(tu, bar, cA2, 26, TUBA, .9); drums(bar, 8, .9); kit(bar, 8, .92)
    bassline(eb, bar, cA2, 26, RIFF, .85); stab(tp, bar, cA2, 62, [[0, .75], [2, 2.5, 3]], .8, 3)
    cy.at(bar * R, 60, 1, .85)
    bar = 52  # ---- the floor drops away: hand drums, a pluck, the Wall in a low flute
    cy.at(bar * R, 60, 1, .5); bd.at(bar * R, 60, 1, .7)
    t.tune(lf, bar * R, "-:3.5 A4:1.5 D5:.5 C5:1.5 A4:1 B4:3.5 -:1 G#4:.5 A4 F4 D4:2 | -:3 A4:1.5 D5:.5 F5:1.5 E5:2 C#5:2", vel=.85)
    bassline(ou, bar, "Dm Dm Dm Dm Gm Gm Bb7 A7", 50, RIFF, .7)
    groove(dk, bar, 8, [DK[0], DK[2]], vel=.62); groove(tk, bar, 8, [TK[0], TK[2]], vel=.5)
    bassline(ri, bar + 4, "Gm Gm Bb7 A7", 38, RIFF, .55); hold(pad, bar + 4, "Gm Gm Bb7 A7", 55, .5, 3)
    groove(fs, bar + 6, 2, ["oooooooxxxxxxx", "xxxxxxxXXXXXXX"], vel=.75); groove(bd, bar + 6, 2, ["X.......x.....", "X...x...X.X.XX"], vel=.8)
    groove(tm, bar + 4, 4, ["X.......x.....", "X.......x...x.", "X...x...x...x.", "X.x.x.x.X.xxXX"], vel=.75)
    groove(sn, bar + 7, 1, ["........X.X.XX"], vel=.9)
    rs.at((bar + 8) * R - 2.71 / t.spb, 60, 1, .9)
    K = 2
    bar = 60  # ---- everything, a tone higher
    for b0, a, c in ((bar, A, cA2), (bar + 8, A2, cA2)):
        c = shift_chords(c, K)
        t.tune(fi, b0 * R, a, tr=K, vel=.98)
        low(b0, c, RIFF, .95); bassline(tu, b0, c, 26, TUBA, .95); drums(b0, 8, .95); kit(b0, 8, 1)
        bassline(eb, b0, c, 26, RIFF, .9)
        stab(bn, b0, c, 50, [[0, .75], [2, 2.5, 3], [0, 1.25], [.5, 2, 3], [0, .75], [2, 2.5, 3], [0, 1.25], [0, .75, 1.5, 2, 3]], .9, 3)
        stab(tp, b0, c, 62, [[0, .75], [2, 2.5, 3], [0, 1.25], [.5, 2, 3]], .9, 3)
        hold(co, b0, c, 64, .75, 3); cy.at(b0 * R, 60, 1, .95); cy.at((b0 + 4) * R, 60, 1, .8)
        groove(ch, b0, 8, ["X.............", "..............", "........x.....", ".............."], vel=.8)
    # over the first time, a new counter-tune; over the second the violins take the tune up the octave
    t.tune(vi, bar * R, "B5:4.5 E5:1 G5:1.5 | F#5:4.5 E5:1 C#5:1.5 | E5:2 A5:1.5 C#5:3.5 | D5:2 B4:1.5 D#5:2.5 F#5:1", vel=.85)
    t.tune(vi, (bar + 8) * R, A2, tr=K + 12, vel=.85); t.tune(lead, (bar + 8) * R, A2, tr=K - 12, vel=.85)
    t.tune(hi, bar * R, "E6:.25 D6 B5 G5 E5 G5 B5 D6 E6 D6 B5 G5 E5 G5 " * 8, vel=.6)
    bar = 76  # ---- the call again, sinking a step at a time to where it began
    cD = "Em F#/E Dm E/D C#dim Bb7 Asus A7"
    t.tune(lead, bar * R, "E4:1.5 B4:.5 D5:1.5 A#4:3 -:.5 | D4:1.5 A4:.5 C5:1.5 G#4:3 -:.5 | E4:1.5 G4:.5 C#5:1.5 D5:3 C5:.5 | D5:1.5 E5:.5 D5:1.5 C#5:3.5", vel=.95)
    t.tune(bn, bar * R, "E3:1.5 B3:.5 D4:1.5 A#3:3 -:.5 | D3:1.5 A3:.5 C4:1.5 G#3:3 -:.5 | E3:1.5 G3:.5 C#4:1.5 G#3:3 F3:.5 | A3:1.5 E3:.5 A3:1.5 E3:3.5", vel=.85)
    t.tune(tp, bar * R, "E4:1.5 B4:.5 D5:1.5 A#4:3 -:.5 | D4:1.5 A4:.5 C5:1.5 G#4:3 -:.5 | E4:1.5 G4:.5 C#5:1.5 D5:3 C5:.5 | D5:1.5 E5:.5 D5:1.5 C#5:3.5", vel=.85)
    t.tune(fi, bar * R, "-:4.5 C#5:.25 D5 E5 F#5 G5:.5 F#5 A#4 -:4.5 B4:.25 C5 D5 E5 F5:.5 E5 G#4 -:4.5 G#4:.25 A#4 C5 D5 F5:.5 D5 Bb4 | A4:.25 B4 D5 E5 A4 B4 D5 E5 G5:.5 E5 D5 "
                         "C#5:.25 E5 A5 E5 C#5 E5 A5 E5 G5 A5 B5:.5 C#6:.5", vel=.85)
    low(bar, cD, [RIFF[0], [(0, "r", .25), (.5, "r", .25), (1, "8", .25), (1.5, "r", .25), (2, "8", .4), (2.75, "r", .25), (3, "5", .4)]], .88)
    bassline(tu, bar, cD, 26, [[(0, "r", 1.4), (2, "r", 1.2)]], .85)
    groove(bd, bar, 8, ["X..x..x.X...X.", "X.....X.X.x.x."], vel=.9, fill=["X.X.X.X.X.XXXX"]); groove(fs, bar, 8, FD, vel=.85, fill=["xxxxxxXXXXXXXX"])
    groove(dk, bar, 8, DK, vel=.8); groove(tb, bar, 8, TB, vel=.6); kit(bar, 8, .92)
    bassline(eb, bar, cD, 26, [RIFF[0]], .85); hold(co, bar, cD, 62, .65, 3); cy.at(bar * R, 60, 1, .9)
    t.arc = [(1, -1), (4.9, -1), (5, -2.5), (12.9, -2.5), (13, -1.2), (28.5, -.5), (29, -4), (36, -3), (37, -1), (52.9, -1), (53, -3), (59, -3), (61, 2), (76.9, 2), (77, .5), (85, -.5)]
    return t


# ======================================================== EVERYTHING YOU CARRY
def everything_you_carry():
    """E minor, 168. The pack on your back is about to be someone else's. The Wall motif
    turned minor is the tune; a lone cello has it in the middle; the last time it comes up
    a third, twice as fast underneath. Heat 2 is guitars, bass, choir and the second bass drum."""
    t = Song(168, 4, 92, 64, "aeolian", 42, rev=1.9, dly=0)
    B = 4
    st = t.stem("strings", STRMARC, -6, .28, 0, 150, pan=-.1)
    hn = t.stem("horns", HORNS, -6, .32, 0, 90, pan=.12)
    tp = t.stem("trumpets", TRUMPETS, -7, .28, 0, 200, pan=.2)
    bn = t.stem("bones", BONES, -8.5, .24, 0, 65, pan=.25)
    tu = t.stem("tuba", TUBAS, -11, .2, 0, 36)
    ri = t.stem("riff", STRSHORT, -6.5, .13, 0, 60, pan=.08)
    up = t.stem("runs", real.SPICC, -10, .2, 0, 250, pan=-.3)
    vc = t.stem("cello", CELLO1, -5, .38, 0, 70, pan=.05)
    pi = t.stem("piano", real.PIANO, -12, .35, 0, 60, pan=-.15)
    pad = t.stem("pad", real.STRINGS, -13, .4, 0, 140)
    ti = t.stem("timpani", TIMP, -9, .22, 0, 45)
    bd = t.stem("bigdrum", BIGDRUM, -8.5, .16, 0, 36)
    kk = t.stem("kick", KICK, -7, .04, 0, 38, fx=squash(.4))
    sn = t.stem("snare", RIM, -7, .15, 0, 130, fx=squash(.5))
    tm = t.stem("toms", TOM2, -10, .14, 0, 60, pan=-.2)
    ha = t.stem("hat", HAT, -18, .08, 0, 2000, pan=.35)
    rd = t.stem("bell", BELL, -17.5, .12, 0, 1500, pan=-.35)
    cr = t.stem("crash", CRASHK, -14, .22, 0, 500, pan=-.2)
    rs = t.stem("rise", RISE, -14, .2, 0, 800)
    gl = t.stem("guitar_l", GUITAR_L, -9, .06, 0, 80, pan=-.85, heat=2, fx=amp(10, 0))
    gr = t.stem("guitar_r", GUITAR_R, -9, .06, 0, 80, pan=.85, heat=2, fx=amp(8, 1))
    eb = t.stem("bassgtr", EBASS, -8, .02, 0, 36, heat=2, fx=growl(.45, 5))
    ch = t.stem("choir", CHOIR_A, -10, .45, 0, 200, heat=2)
    k2 = t.stem("kick2", KICK, -10, .04, 0, 38, heat=2)
    cn = t.stem("china", CHINA, -15, .15, 0, 800, pan=.3, heat=2)

    H = HOOKS["everything_you_carry"][4].replace("-:.5", "").rstrip()          # 31.5 beats: the last note is held over
    H1, H2 = H + " -:.5", " | ".join(H.split(" | ")[:3]) + " | C5:.5 D5 E5:1.5 G5:.5 A5:1 B5:3.5 A5:.5"
    cH, cH2 = "Em C G D Em G/B Am6/C B", "Em C G D/F# Em G/B C B"
    # E . E E . E . G . E F# . G . F .
    R1 = [(0, "r", .2), (.5, "r", .2), (.75, "r", .2), (1.25, "r", .2), (1.75, 3, .4), (2.25, "r", .2), (2.5, 2, .4), (3, 3, .4), (3.5, 1, .4)]
    R2 = [(0, "r", .2), (.5, "r", .2), (.75, "r", .2), (1.25, "r", .2), (1.75, 7, .4), (2.25, "r", .2), (2.5, 6, .4), (3, 3, .4), (3.5, 2, .4)]
    G1 = [(0, "r", .2), (.5, "r", .2), (.75, "r", .2), (1.25, "r", .2), (1.5, "r", .4), (2.25, "r", .2), (2.5, "r", .2), (3, "r", .4), (3.5, "r", .2), (3.75, "r", .2)]
    G2 = [(0, "r", .4), (.75, "r", .2), (1, "r", .2), (1.5, "8", .4), (2, "r", .2), (2.25, "r", .2), (2.75, "r", .2), (3, "5", .4), (3.5, "r", .2)]
    LONG = [(0, "r", 3.7)]
    PUSH = [(0, "r", 1.4), (1.5, "r", 1.4), (3, "r", .9)]

    def low(bar, c, pats, v=.85, dbl=True):
        bassline(ri, bar, c, 40, pats, v)
        if dbl: bassline(ri, bar, c, 28, pats, v * .8)

    def guitars(bar, c, pats, v=.85, fifths=False):
        for g in (gl, gr):
            bassline(g, bar, c, 40, pats, v)
            if fifths: bassline(g, bar, c, 40, [[(a, "5", d) for a, _, d in p] for p in pats], v * .9)
        bassline(eb, bar, c, 28, pats, v)

    KA = ["X..x..x.X.x...x.", "X.x...x...x.x...", "X..x..x...x..x..", "X.....x.X.x..x.."]
    SA = ["....X..o.o..X...", "....X..o.o..X..o", "....X.oo....X.o.", "....X..o.oo.X..."]
    SF = ["....X..o.oxxXxXX", "X..X..X.X.xxXXXX", "....X.xxX.xxXxXx"]
    FAST_K, FAST_S = ["X...X.x.X...X.x.", "X..xX...X.x.X...", "X...X..xX...X.xx"], ["..X...X...X...X.", "..X...Xo..X...X.", "..X..oX...X..oX."]

    def kit(bar, n, v=.9, fast=False, ride=False):
        groove(kk, bar, n, FAST_K if fast else KA, vel=v, fill=["X.x.X.x.X.X.X.X."]); groove(sn, bar, n, FAST_S if fast else SA, vel=v, fill=SF)
        groove(rd if ride else ha, bar, n, ["X...x...X...x...", "X...x...X.x.x..."] if ride else ["X.o.x.o.X.o.x.oo", "X.o.x.ooX.o.x.o."], vel=v * .8)
        groove(tm, bar, n, ["................"], fill=["........x.xx....", "..x..x....xxxx.x"])
        groove(k2, bar, n, ["..xx..xx..xx..xx", "xxxxxxxxxxxxxxxx"] if fast else ["......xx......xx"], vel=v * .8)

    def war(bar, n, v=.9):
        groove(bd, bar, n, ["X..x..x.X.......", "X.....x...X..x..", "X..x..X...x.x...", "X.....x.X..x..x."], vel=v, fill=["X.X.X.X.X.XXX.XX"])

    def timps(bar, c, pats=("X.....x.x.X.....", "X...x.....X.x.xx")):
        for i, name_ in enumerate(c.split()): ti.hits((bar + i) * B, pats[i % len(pats)], .25, .85, above(40, chord(name_)[0]))

    bar = 0    # ---- the riff
    cr.at(0, 60, 1, 1); bd.at(0, 60, 1, 1); stab(bn, 0, "Em Em Em F", 47, [[0], [], [0, 1.75], [0, .75, 1.5, 2, 2.5, 3, 3.5]], .95, 3)
    stab(tp, 0, "Em Em Em F", 62, [[0], [], [0, 1.75], [0, .75, 1.5, 2, 2.5, 3, 3.5]], .9, 3)
    low(0, "Em Em Em Em", [R1, R2], .95); guitars(0, "Em Em Em Em", [R1, R2], .9); kit(0, 4, .95); war(0, 4)
    bar = 4    # ---- the tune, over the engine
    t.tune(st, bar * B, H1, vel=.9); t.tune(hn, bar * B, H1, tr=-12, vel=.8)
    low(bar, cH, [R1, G1], .78); guitars(bar, cH, [G1, G2], .75); kit(bar, 8, .85); war(bar, 8, .75); timps(bar, cH)
    hold(pad, bar, cH, 55, .5, 3); cr.at(bar * B, 60, 1, .8)
    bar = 12   # ---- again: trumpets against it, new harmony, a climb at the end
    t.tune(st, bar * B, H2, vel=.95); t.tune(hn, bar * B, "-:2 E4:1.5 F#4:.5 G4:2 E4 | -:2 G4:1.5 A4:.5 A4:3 -:1 | -:2 B3:1.5 E4:.5 B4:2 G4 | G4:2 E4 D#4:3 -:1", vel=.8)
    stab(tp, bar, cH2, 62, [[], [2.5, 3, 3.5], [], [0, .75, 1.5], [], [2.5, 3, 3.5], [0, .75, 1.5], [0, .75, 1.5, 2.5, 3, 3.5]], .85, 3)
    stab(bn, bar, cH2, 50, [[0, 1.5], [0, 2.5, 3, 3.5]], .85, 3)
    low(bar, cH2, [G1, G2], .85); guitars(bar, cH2, [G2, G1], .82); kit(bar, 8, .92); war(bar, 8, .85); timps(bar, cH2)
    hold(ch, bar, cH2, 59, .6, 3); cr.at(bar * B, 60, 1, .85)
    bar = 20   # ---- the turn: the Road in the low brass, stepping up by semitones
    cP = "Em Em/D F F/Eb F# F#/E G B"
    RD = "E3:1.5 B3:.5 D4:1.5 A3:3 -:1.5 | F3:1.5 C4:.5 Eb4:1.5 Bb3:3 -:1.5 | F#3:1.5 C#4:.5 E4:1.5 B3:3 -:1.5 | G3:1.5 D4:.5 F#4:1.5 A4:1 B4:2 D#5:1.5"
    t.tune(bn, bar * B, RD, vel=.95); t.tune(hn, bar * B, RD, vel=.9); t.tune(tu, bar * B, RD, tr=-12, vel=.8)
    for i, c in enumerate(["Em", "F", "F#", "G"]):
        v = voiced(c, 71, 3); x = v + [v[1] + 12, v[0] + 12]
        for q in range(32):
            up.at((bar + 2 * i) * B + q * .25, x[[0, 1, 2, 1, 3, 2, 1, 2, 0, 2, 3, 4, 3, 2, 1, 2][q % 16]], .25, .62 + .1 * (q % 4 == 0) + .02 * i)
    low(bar, cP, [G1, G2], .85); guitars(bar, cP, [[(0, "r", 1.4), (1.5, "r", .4), (2, "r", 1.9)], G1], .85, True)
    kit(bar, 8, .92, ride=True); war(bar, 8, .9); timps(bar, cP); hold(ch, bar, cP, 60, .65, 3)
    cr.at(bar * B, 60, 1, .85); cr.at((bar + 4) * B, 60, 1, .85)
    # ---- the big one: slow notes over all that speed
    C1 = "B4:2 E5:3.5 D5:.5 E5:1 G5:1 | F#5:3 D5:1.5 E5:.5 F#5:1 D5 B4 | C5:2 G5:3.5 F#5:.5 E5:1 D5 | E5:2.5 C5:.5 A4:1 B4:4"
    C2 = "B4:2 E5:3.5 D5:.5 E5:1 B5:1 | A5:3 F#5:1.5 G5:.5 A5:1 F#5 D5 | C6:3 B5:.5 A5 G5:1.5 E5:2.5 | F5:3 A5:1 F#5:2.5 D#5:.5 B4:1"
    cC1, cC2 = "Em C G/B D C G/B Am B", "Em C D Bm C Am F B"

    def chorus(bar, tr=0, last=False):
        for b0, a, c in ((bar, C1, cC1), (bar + 8, C2, cC2)):
            c = shift_chords(c, tr) if tr else c
            t.tune(st, b0 * B, a, tr=tr, vel=.95); t.tune(tp, b0 * B, a, tr=tr - (0 if not last and b0 == bar else 0) - (12 if a is C2 or last else 0), vel=.85)
            t.tune(hn, b0 * B, a, tr=tr - 12, vel=.85)
            guitars(b0, c, [PUSH, [(0, "r", 1.9), (2, "r", .9), (3, "r", .9)]], .85, True); low(b0, c, [G1, G2], .75)
            stab(bn, b0, c, 48, [[0, 1.5, 3], [0, 1.5, 2.5, 3.5]], .8, 3, .4)
            hold(ch, b0, c, 60, .75, 4); kit(b0, 8, .95 if not last else 1, last, True); war(b0, 8, .9); timps(b0, c)
            cr.at(b0 * B, 60, 1, .95); cr.at((b0 + 4) * B, 60, 1, .85)
            for i, n_ in enumerate(c.split()):
                v = voiced(n_, 67 if not last else 71, 3); x = v + [v[0] + 12]
                for q in range(16): up.at((b0 + i) * B + q * .25, x[[0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1, 3, 2, 1, 2][(q + 3 * i) % 16]], .25, .55 + .12 * (q % 4 == 0))
    chorus(28)
    bar = 44   # ---- the riff, once more, coming apart
    low(bar, "Em Em Em F", [R1, R2, R1, [(0, "r", .4), (1.5, "r", .4), (3, "r", .4)]], .9); guitars(bar, "Em Em Em F", [R1, R2, R1, [(0, "r", 1.3), (1.5, "r", 1.3), (3, "r", .9)]], .88)
    stab(bn, bar, "Em Em Em F", 47, [[0], [2.5, 3, 3.5], [0, 1.75], [0, 1.5, 3]], .9, 3); kit(bar, 3, .92); sn.hits((bar + 3) * B, "X.....X.....X...", .25, .95); kk.hits((bar + 3) * B, "X.....X.....X...", .25, .95)
    war(bar, 4, .9); cr.at(bar * B, 60, 1, .9)
    bar = 48   # ---- nearly nothing: a cello has the tune, slowly, and a heart is beating
    cr.at(bar * B, 60, 1, .7); gb = bar * B
    t.tune(vc, gb, "-:4 B2:2 E3:5 D3:1 B2:3 C3:5 | B2:1 A2 G2:2 A2:1 B2 D3:3 F#2:3 | -:2 B2:2 G3:5 F#3:1 E3:3 D3:3", vel=.9)
    for i, c in enumerate("Em Em Em Cmaj7 C G Bm Em Em G/B Am B".split()):
        v = voiced(c, 55, 3); pi.at((bar + i) * B, above(28, chord(c)[0]), 3.8, .6)
        for q, k in enumerate((0, 1, 2, 1)): pi.at((bar + i) * B + 1 + q * .75, v[k] + (12 if i % 3 == 2 else 0), 1.2, .45)
        bd.hits((bar + i) * B, "x..o............", .25, .6)
    hold(pad, bar + 4, "C G Bm Em Em G/B Am B", 59, .5, 3); hold(ch, bar + 6, "Bm Em Em G/B Am B", 59, .45, 3)
    bar = 60   # ---- it gets up
    cU = "C C/D D B"
    hold(pad, bar, cU, 59, .7, 4); hold(ch, bar, cU, 60, .7, 3)
    t.tune(hn, bar * B, "E3:1.5 B3:.5 D4:2 G4:1.5 E4:.5 F#4:2 | F#4:1.5 D4:.5 A4:2 F4:1 F4:1 A4:.5 B4 D5:1", vel=.9)
    low(bar, cU, [[(q * .5, "r", .2) for q in range(8)]] * 2 + [[(q * .25, "r", .2) for q in range(16)]] * 2, .8)
    sn.hits(bar * B, "x...x...x...x...x.x.x.x.x.x.x.x.xxxxxxxxxxxxxxxxxxxxxxxxXXXXXXXX", .25, .8)
    groove(bd, bar, 4, ["X.......X.......", "X...X...X...X...", "X.X.X.X.X.X.X.X.", "XXXXXXXXXXXX...."], vel=.85); groove(tm, bar + 2, 2, ["x.x.x.x.X.x.X.x.", "XxXxXxXxXXXX...."], vel=.85)
    rs.at((bar + 4) * B - 2.71 / t.spb, 60, 1, .95)
    chorus(64, 3, True)   # ---- G minor, double time
    groove(cn, 64, 16, ["X.......X.......", "X.......X...X..."], vel=.8)
    bar = 80   # ---- the riff up there, then the long way down to the start
    cT = "Gm Gm Ebmaj7 Eb F F/Eb F#dim7/C B"
    low(bar, cT, [R1, R2, G1, G2, G1, G2, G1, G2], .92); guitars(bar, cT, [R1, R2, PUSH, G1, PUSH, G1, PUSH, G1], .9)
    t.tune(st, bar * B, "-:2 D5:1 G5:3.5 F5:.5 D5:1 | Eb5:3 D5:.5 C5 Bb4:2.5 G4:1.5 | A4:1.5 C5:.5 F5:3 Eb5:1 C5 A4 | C5:1.5 A4:.5 Eb5:2 D#5:1 C#5:.5 B4:2.5", vel=.95)
    t.tune(hn, bar * B, "-:2 D4:1 G4:3.5 F4:.5 D4:1 | Eb4:3 D4:.5 C4 Bb3:2.5 G3:1.5 | A3:1.5 C4:.5 F4:3 Eb4:1 C4 A3 | C4:1.5 A3:.5 Eb4:2 D#4:1 C#4:.5 B3:2.5", vel=.85)
    stab(tp, bar, cT, 60, [[0, 1.75], [2.5, 3, 3.5], [0, 1.5], [0, .75, 1.5]] * 2, .85, 3); stab(bn, bar, cT, 48, [[0, 1.75], [2.5, 3, 3.5], [0, 1.5], [0, .75, 1.5]] * 2, .9, 3)
    kit(bar, 8, .97); war(bar, 8, .95); timps(bar, cT); hold(ch, bar + 2, " ".join(cT.split()[2:]), 60, .7, 3); cr.at(bar * B, 60, 1, .95); cr.at((bar + 4) * B, 60, 1, .85)
    # four bars of the bare engine: somewhere to breathe, and to lean from
    low(88, "Em Em Em B", [R1, R2, R1, [(0, "r", .2), (.5, "r", .2), (.75, "r", .2), (1.25, "r", .2), (1.75, "5", .4), (2.5, "3", .4), (3, "r", .4), (3.5, 4, .4)]], .9)
    guitars(88, "Em Em Em B", [G1, G2], .75); war(88, 4, .9); groove(sn, 88, 4, ["....X..o.o..X...", "....X..o.o..X..o"], vel=.8, fill=["xxxxxxxxXXXXXXXX"], every=4); groove(kk, 88, 4, KA, vel=.9); timps(88, "Em Em Em B")
    t.arc = [(1, 0), (4.9, 0), (5, -2.5), (12.9, -2), (13, -1), (20.9, -1), (21, -1.5), (28.5, 0), (29, .8), (44.9, .8), (45, -.5), (48.9, -1), (49, 1), (60, 1), (61, -3), (64.9, 0), (65, 2), (80.9, 2), (81, .5), (88.9, 0), (89, -2), (93, -1)]
    return t


FIGHTS = {f.__name__: f for f in (teeth_and_torchlight, everything_you_carry)}
ROAD = {}
BEYOND = {**FIGHTS, **ROAD}
