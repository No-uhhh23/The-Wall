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
from band import _st   # noqa: private, but this is the same house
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
        "E5:2.5 Eb5:.5 D5 C5 A4:1 Bb4:3 A4:.5 G4 A4:1 | E5:1 G5:1.5 Eb5:.5 D5:1 C5 Bb4:1.5 C5:.5 A4:3 | F5:1.5 E5:.5 C5 A4:1.5 G4:1 Bb4:2.5 A4:.5 F4 E4:1.5"),
    "crown_of_the_far_hills": (138, 3, 64, "lydian",
        "E5:1 B4:.5 E5 F#5 G#5 A#5:2.5 G#5:.5 F#5:1 G#5:.5 E5:1.5 C#5:1.5 B4 | E5:1 B4:.5 E5 F#5 G#5 B5:2.5 A#5:.5 G#5:1 F#5:.5 C#6:1.5 B5:3"),
    "night_without_walls": (58, 4, 54, "aeolian",
        "C#5:3.5 F#4:.5 A4:1.5 B4:.5 E5:3 D5:.5 C#5:1.5 A4:.5 | B4:3 C#5:.5 A4 F4:3.5 -:1"),
    "steel_before_breakfast": (152, 4, 67, "aeolian",
        "D5:.5 D5:.25 C5 Bb4:.5 C5 D5:1 G4 F4:.5 Eb5:2 D5:.5 C5 Bb4 | C5:.5 C5:.25 Bb4 A4:.5 Bb4 C5:1 F4 Eb4:.5 D5:2 C5:.5 Bb4 A4 | D5:.5 D5:.25 Eb5 F5:.5 Eb5 D5:1 G5 F5:.5 Bb4:1.5 C5:.5 D5 Eb5:1 | D5:.5 D5:.25 C5 Bb4:.5 A4 F#4:1 A4 G4:3 -:1"),
    "teeth_and_torchlight": (156, 3.5, 62, "dorian",
        "D5:1 A4:.5 B4 C5 B4 A4 G#4 F4 G#4 A4:2.5 | E5:.5 D5 C5 D5 E5 F5:1 E5:.5 C5 D5:2 | "
        "D5:1 A4:.5 B4 C5 B4 A4 G#4 A4 B4 C5:1.5 B4:.5 | A4 F5:1 E5:.5 D5 C5 B4 A4 G#4 F4 D4:2"),
    "blood_on_the_map": (198, 3, 61, "harmonic",
        "C#4:1 G#4:.5 B4:1.5 F#4:1 A4:.5 G#4:1 F#4:.5 | E4:1 F#4:.5 D#4:1 C4:.5 C#4:2.5 G#4:.5 | E5:2 D#5:2 A4:2 | C#5:1 G#4:.5 F#4:1 D4:.5 C#4:3"),
    "big_ugly_things": (318, 21, 47, "aeolian",
        "B2:2 B2:1 F3:3 E3:2 C3:1 D3:3 B2:2 C3:1 D3:3 B2:3 | B2:2 B2:1 F3:3 G3:2 F3:1 E3:3 D3:2 C3:1 A#2:3 B2:3"),
    "everything_you_carry": (168, 4, 64, "aeolian",
        "B4:1 E5:2.5 D5:.5 B4:1.5 C5:2.5 | B4:.5 A4 G4:1 A4:.5 B4 D5:1.5 F#4:3.5 | "
        "B4:1 G5:2.5 F#5:.5 E5:1.5 D5:2.5 | C5:.5 D5 E5:1.5 D#5:.5 F#5:1 B4:3.5 -:.5"),
    "not_today": (176, 5, 65, "aeolian",
        "F4:1.5 C5:.5 Eb5:1.5 Bb4:3 G4:.5 Bb4 Db5:1.5 Ab4:1 | F4:1.5 C5:.5 Eb5:1.5 F5:2.5 Eb5:.5 C5 Db5:2 -:1 | Ab5:2.5 G5:.5 F5 Eb5:1.5 C5:1.5 Db5:.5 Eb5:1 Ab4:2 | F5:1 Ab5:2.5 Bb5:.5 C6:1 G5:1.5 E5:1 C5:2.5"),
    "what_the_wall_was_for": (144, 4, 62, "harmonic",
        "A4:1.5 D5:2.5 C#5:1.5 A4:.5 Bb4:2 | G4:1.5 C5:2.5 B4:1.5 G4:.5 Ab4:2 | F4:1 Bb4 D5:2 C#5:1 E5 G5:2 | F5:1.5 E5:.5 D5:1 Bb4 A4:4"),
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
        for m in voiced(c, lo, n): s.t.later.append((s, bar * s.t.bpb + i * d, m, d - gap, vel))


def stab(s, bar, names, lo, at, vel=.85, n=None, dur=.25):
    for i, c in enumerate(names.split()):
        spots = at[i % len(at)]
        for b in spots:
            for m in voiced(c, lo, n): s.at((bar + i) * s.t.bpb + b, m, dur, vel * (1.1 if b == spots[0] else 1))


def bassline(s, bar, names, lo, pats, vel=.8, home=None):
    """pats: per bar, (beat, 'r' '3' '5' '8' or semitones over the bass, length). Riffs in
    semitones are for the home chord only; over any other they bend to its own notes."""
    home = home or (names.split()[0] if len(set(names.split()[:2])) == 1 else {62: "Dm", 64: "Em", 67: "Gm", 61: "C#m", 65: "Fm", 59: "Bm", 47: "Bm"}.get(s.t.tonic))
    for i, c in enumerate(names.split()):
        b, r, q = chord(c)
        low = above(lo, b)
        third = above(low, q[1]) if len(q) > 1 else low
        fifth = above(low, q[2] if len(q) > 2 else q[-1])
        for at, what, d in pats[i % len(pats)]:
            if isinstance(what, int) and c != home: what = {3: "3", 5: "5", 6: "8", 7: "5"}.get(what, "r")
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
    fi = t.stem("fiddle", FIDDLES, -2.5, .22, 0, 180, pan=-.12)
    so = t.stem("solo", FIDDLE, -4, .3, 0, 180, pan=-.05)
    vi = t.stem("violins", VIOLINS, -6, .32, 0, 200, pan=.2)
    lead = t.stem("horncall", HORNS, -6, .32, 0, 90, pan=.12)
    bn = t.stem("bones", BONES, -9, .25, 0, 70, pan=.22)
    ri = t.stem("riff", STRSHORT, -8, .14, 0, 60, pan=.1)
    tu = t.stem("basses", BASSES, -9.5, .14, 0, 38)
    ou = t.stem("strum", real.STRUM, -9.5, .14, 0, 120, pan=-.35)
    lf = t.stem("lowflute", real.TENREC, -8, .4, 0, 180, pan=.15)
    pad = t.stem("violas", real.STRINGS, -15, .35, 0, 140)
    bd = t.stem("bigdrum", BIGDRUM, -9, .16, 0, 36)
    fs = t.stem("field", FIELD, -13, .16, 0, 150, pan=.1)
    dk = t.stem("doum", real.DOUM, -9.5, .12, 0, 70, pan=-.22)
    tk = t.stem("tek", real.TEK, -12.5, .14, 0, 250, pan=.3)
    tb = t.stem("tamb", TAMB, -18, .12, 0, 2500, pan=.4)
    cy = t.stem("clash", CLASH, -14, .25, 0, 500)
    rs = t.stem("rise", RISE, -15, .2, 0, 800)
    # --- when it turns against you
    kk = t.stem("kick", KICK, -9.5, .05, 0, 38, heat=2, fx=squash(.4))
    sn = t.stem("snare", RIM, -8, .14, 0, 130, heat=2, fx=squash(.5))
    tm = t.stem("toms", TOM3, -9, .14, 0, 55, pan=-.2, heat=2)
    be = t.stem("bell", BELL, -17, .12, 0, 1500, pan=-.35, heat=2)
    ch = t.stem("china", CHINA, -16, .18, 0, 800, pan=.3, heat=2)
    tp = t.stem("trumpets", TRUMPETS, -7, .28, 0, 200, pan=.15, heat=2)
    hi = t.stem("runs", real.SPICC, -9.5, .2, 0, 300, pan=.3, heat=2)
    co = t.stem("choir", CHOIR_A, -15, .45, 0, 220, heat=2)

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
    bar = 4   # ---- the tune
    t.tune(fi, bar * R, A, vel=.88)
    low(bar, cA, RIFF, .8); bassline(tu, bar, cA, 26, TUBA, .8); drums(bar, 8, .8); kit(bar, 8)
    stab(ou, bar, cA, 57, [[.5, 1.5, 2.5, 3], [.5, 1, 1.75, 2.5]], .7, 3, .5)
    stab(tp, bar, cA, 60, [[], [], [], [1.25, 2, 2.75]], .8, 3)
    bar = 12  # ---- again, harmonised, the brass answering in the holes
    t.tune(fi, bar * R, A2, vel=.92)
    t.tune(vi, bar * R, "A4:3.5 Bb4:1 D5 F4:1.5 | A4:2.5 C5:1 B4:3.5 | Bb4:2 D5:1.5 E5:3.5 | C5:2 A4:1.5 C#5:3.5", vel=.75)
    low(bar, cA2, RIFF, .85); bassline(tu, bar, cA2, 26, TUBA, .85); drums(bar, 8, .85); kit(bar, 8)
    stab(ou, bar, cA2, 57, [[.5, 1.5, 2.5, 3], [.5, 1, 1.75, 2.5]], .7, 3, .5)
    stab(bn, bar, cA2, 50, [[], [2, 2.5, 3], [], [.5, 2, 3], [], [2, 2.5, 3], [0, 1.25], [0, .75, 1.5, 2, 3]], .85, 3)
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
    hold(co, bar, cB, 62, .6, 3)
    cy.at(bar * R, 60, 1, .85); cy.at((bar + 4) * R, 60, 1, .75)
    bar = 28  # ---- the lament: what you stand to lose, over the running engine
    L1 = "F5:4 E5:1 D5:.5 C5:1.5 | E5:4 D5:.5 C5 A4:2 | Bb4:1 D5 F5:2 A5:1.5 G5 | E5:3.5 F5:.5 E5 C#5:2.5"
    L2 = "F5:4 E5:1 D5:.5 G5:1.5 | A5:3 G5:1 F5 E5:.5 C5:1.5 | D5:1 F5 Bb5:3 A5:.5 G5:1.5 | A5:4.5 G5:1 E5:1.5"
    t.tune(so, bar * R, L1, vel=.9); t.tune(so, (bar + 8) * R, L2, vel=.95); t.tune(vi, bar * R, L1, vel=.85); t.tune(vi, (bar + 8) * R, L2, vel=.95); t.tune(vi, (bar + 8) * R, L2, tr=-12, vel=.7)
    t.tune(lead, bar * R, "-:7 | -:3.5 A3:1 D4 F4:1.5 | F4:3.5 D4:1 Bb3:2.5 | E4:3.5 C#4 | "
                          "D4:3.5 E4:1 G4:2.5 | A4:3.5 F4:2 D4:1.5 | D4:3.5 F4:1 D4:2.5 | E4:3.5 C#4:2 E4:1.5", vel=.7)
    for b0, c in ((bar, cC), (bar + 8, cC2)):
        low(b0, c, WALK, .68 if b0 == bar else .8); bassline(tu, b0, c, 26, TUBA, .7); hold(pad, b0, c, 55, .55, 4)
        drums(b0, 8, .62 if b0 == bar else .78, b0 != bar); kit(b0, 8, .75, b0 == bar)
        hold(co, b0, c, 62, .55 if b0 == bar else .7, 3)
        stab(ou, b0, c, 57, [[.5, 1.5, 2.5, 3], [.5, 1, 1.75, 2.5]], .6, 3, .5)
    t.tune(tp, (bar + 8) * R, L2, vel=.75)
    bar = 44  # ---- the tune goes down to the horns; fiddles dance on top of it
    t.tune(lead, bar * R, A2, tr=-12, vel=.95); t.tune(bn, bar * R, A2, tr=-12, vel=.7)
    t.tune(fi, bar * R, "A5:.25 G#5 A5 F5 D5 F5 A5 F5 E5:.5 F5 D5 -:3.5 | A5:.25 G5 E5 C5 E5 G5 A5 G5 E5:.5 C5 A4 B4:.25 D5 G5 D5 B4 D5 G5:2 | "
                         "-:3.5 G#5:.25 B5 G#5 E5 B4 E5 G#5 E5 B5:.5 G#5 E5 | C5:.25 F5 A5 F5 C5 F5 A5 F5 C6:.5 A5 F5 E5:.25 C#5 A4 C#5 E5 A5 E5:.5 C#5:1", vel=.78)
    low(bar, cA2, RIFF, .9); bassline(tu, bar, cA2, 26, TUBA, .9); drums(bar, 8, .9); kit(bar, 8, .92)
    stab(tp, bar, cA2, 62, [[0, .75], [2, 2.5, 3]], .8, 3)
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
        t.tune(fi, b0 * R, a if a is A2 else a.replace("G#4 F4 D4:2", "G#4 F4 E4:2"), tr=K, vel=.98)
        for i, n_ in enumerate(c.split() if b0 == bar else []):
            v = voiced(n_, 74, 3); x = v + [v[0] + 12]
            for q, k in enumerate((3, 2, 1, 0, 1, 2, 3, 2, 1, 0, 1, 2, 1, 2)): hi.at((b0 + i) * R + q * .25, x[k], .25, .55 + .12 * (q in (0, 4, 8)))
        low(b0, c, RIFF, .95); bassline(tu, b0, c, 26, TUBA, .95); drums(b0, 8, .95); kit(b0, 8, 1)
        stab(bn, b0, c, 50, [[0, .75], [2, 2.5, 3], [0, 1.25], [.5, 2, 3], [0, .75], [2, 2.5, 3], [0, 1.25], [0, .75, 1.5, 2, 3]], .9, 3)
        stab(tp, b0, c, 62, [[0, .75], [2, 2.5, 3], [0, 1.25], [.5, 2, 3]], .9, 3)
        hold(co, b0, c, 64, .75, 3); cy.at(b0 * R, 60, 1, .95); cy.at((b0 + 4) * R, 60, 1, .8)
        groove(ch, b0, 8, ["X.............", "..............", "........x.....", ".............."], vel=.8)
    # over the first time, a new counter-tune; over the second the violins take the tune up the octave
    t.tune(vi, bar * R, "B5:4.5 E5:1 G5:1.5 | F#5:4.5 E5:1 C#5:1.5 | E5:2 A5:1.5 F#5:3.5 | D5:2 B4:1.5 D#5:2.5 F#5:1", vel=.85)
    t.tune(vi, (bar + 8) * R, A2, tr=K + 12, vel=.85); t.tune(lead, (bar + 8) * R, A2, tr=K - 12, vel=.85)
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
    hold(co, bar, cD, 62, .65, 3); cy.at(bar * R, 60, 1, .9)
    t.arc = [(1, -2.5), (4.9, -2.5), (5, -2), (12.9, -2), (13, -1.2), (28.5, -.5), (29, -4), (36, -3), (37, -1), (52.9, -1), (53, -3), (59, -3), (61, 2), (76.9, 2), (77, .5), (85, -.5)]
    return t.finish()


# ======================================================== EVERYTHING YOU CARRY
def everything_you_carry():
    """E minor, 168. The pack on your back is about to be someone else's. The Wall motif
    turned minor is the tune; a lone cello has it in the middle; the last time it comes up
    a third, twice as fast underneath. Heat 2 is guitars, bass, choir and the second bass drum."""
    t = Song(168, 4, 92, 64, "aeolian", 42, rev=1.9, dly=0)
    B = 4
    st = t.stem("strings", STRMARC, -4, .28, 0, 150, pan=-.1)
    hn = t.stem("horns", HORNS, -6, .32, 0, 90, pan=.12)
    tp = t.stem("trumpets", TRUMPETS, -7, .28, 0, 200, pan=.2)
    bn = t.stem("bones", BONES, -8.5, .24, 0, 65, pan=.25)
    tu = t.stem("tuba", TUBAS, -11, .2, 0, 36)
    ri = t.stem("riff", STRSHORT, -8, .13, 0, 60, pan=.08)
    up = t.stem("runs", real.SPICC, -10, .2, 0, 250, pan=-.3)
    vc = t.stem("cello", CELLO1, -5, .38, 0, 70, pan=.05)
    pi = t.stem("piano", real.PIANO, -12, .35, 0, 60, pan=-.15)
    pad = t.stem("pad", real.STRINGS, -13, .4, 0, 140)
    ti = t.stem("timpani", TIMP, -9, .22, 0, 45)
    bd = t.stem("bigdrum", BIGDRUM, -8.5, .16, 0, 36)
    kk = t.stem("kick", KICK, -9, .04, 0, 38, fx=squash(.4))
    sn = t.stem("snare", RIM, -7, .15, 0, 130, fx=squash(.5))
    tm = t.stem("toms", TOM2, -10, .14, 0, 60, pan=-.2)
    ha = t.stem("hat", HAT, -17, .08, 0, 2000, pan=.35, heat=2)
    rd = t.stem("bell", BELL, -17.5, .12, 0, 1500, pan=-.35)
    cr = t.stem("crash", CRASHK, -14, .22, 0, 500, pan=-.2)
    rs = t.stem("rise", RISE, -14, .2, 0, 800)
    gl = t.stem("guitar_l", GUITAR_L, -7.5, .06, 0, 80, pan=-.85, heat=2, fx=amp(10, 0))
    gr = t.stem("guitar_r", GUITAR_R, -8, .06, 0, 80, pan=.85, heat=2, fx=amp(8, 1))
    eb = t.stem("bassgtr", EBASS, -8, .02, 0, 36, heat=2, fx=growl(.45, 5))
    ch = t.stem("choir", CHOIR_A, -10, .45, 0, 200, heat=2)
    k2 = t.stem("kick2", KICK, -15, .04, 0, 38, heat=2)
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
            if last:   # both tunes at once: the brass has the first one, the strings the second
                a = a.replace("F#5:3 D5:1.5", "G5:3 D5:1.5")
                v = H1.replace("| B4:1 G5:2.5 F#5:.5", "| C5:1 G5:3")
                if b0 != bar: v = v.replace("E5:1.5 D#5:.5 F#5:1", "F5:1.5 E5:.5 F#5:1")
                t.tune(tp, b0 * B, v, tr=tr, vel=.95); t.tune(hn, b0 * B, v, tr=tr - 12, vel=.95)
                t.tune(st, b0 * B, a, tr=tr + (12 if b0 == bar else 0), vel=.95)
            else:
                t.tune(st, b0 * B, a, tr=tr, vel=.92); t.tune(hn, b0 * B, a, tr=tr - 12, vel=.8)
                if b0 != bar: t.tune(tp, b0 * B, a, tr=tr - 12, vel=.85)
            guitars(b0, c, [PUSH, [(0, "r", 1.9), (2, "r", .9), (3, "r", .9)]], .85, True); low(b0, c, [G1, G2], .75)
            if last or b0 != bar: stab(bn, b0, c, 48, [[0, 1.5, 3], [0, 1.5, 2.5, 3.5]], .8, 3, .4); hold(ch, b0, c, 60, .75, 4)
            kit(b0, 8, .95 if not last else 1, last, True); war(b0, 8, .9); timps(b0, c)
            cr.at(b0 * B, 60, 1, .95); cr.at((b0 + 4) * B, 60, 1, .85)
            for i, n_ in enumerate(c.split() if not (last and b0 != bar) else []):
                v = voiced(n_, 67 if not last else 71, 3); x = v + [v[0] + 12]
                for q in range(16): up.at((b0 + i) * B + q * .25, x[[0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1, 3, 2, 1, 2][(q + 3 * i) % 16]], .25, .55 + .12 * (q % 4 == 0))
    chorus(28)
    bar = 44   # ---- the riff, once more, coming apart
    low(bar, "Em Em Em F", [R1, R2, R1, [(0, "r", .4), (1.5, "r", .4), (3, "r", .4)]], .9); guitars(bar, "Em Em Em F", [R1, R2, R1, [(0, "r", 1.3), (1.5, "r", 1.3), (3, "r", .9)]], .88)
    stab(bn, bar, "Em Em Em F", 47, [[0], [2.5, 3, 3.5], [0, 1.75], [0, 1.5, 3]], .9, 3); kit(bar, 3, .92); sn.hits((bar + 3) * B, "X.....X.....X...", .25, .95); kk.hits((bar + 3) * B, "X.....X.....X...", .25, .95)
    war(bar, 4, .9); cr.at(bar * B, 60, 1, .9)
    bar = 48   # ---- nearly nothing: a cello has the tune, slowly, and a heart is beating
    cr.at(bar * B, 60, 1, .7); gb = bar * B
    t.tune(vc, gb, "-:4 B2:2 E3:5 D3:1 B2:3 C3:5 | B2:1 A2 G2:2 A2:1 B2 D3:3 F#2:3 | -:2 B2:2 G3:5 F#3:1 E3:3 D#3:3", vel=.9)
    for i, c in enumerate("Em Em Em Cmaj7 C G Bm Bm Em Em/G Am B".split()):
        v = voiced(c, 55, 3); pi.at((bar + i) * B, above(28, chord(c)[0]), 3.8, .6)
        for q, k in enumerate((0, 1, 2, 1)): pi.at((bar + i) * B + 1 + q * .75, v[k] + (12 if i % 3 == 2 else 0), 1.2, .45)
        bd.hits((bar + i) * B, "x..o............", .25, .6)
    hold(pad, bar + 4, "C G Bm Bm Em Em/G Am B", 59, .5, 3); hold(ch, bar + 6, "Bm Bm Em Em/G Am B", 59, .45, 3)
    bar = 60   # ---- it gets up
    cU = "C C/D D D7"
    hold(pad, bar, cU, 59, .7, 4); hold(ch, bar, cU, 60, .7, 3)
    t.tune(hn, bar * B, "E3:1.5 B3:.5 D4:2 G4:1.5 E4:.5 F#4:2 | F#4:1.5 D4:.5 A4:2 F#4:1 F#4:1 A4:.5 C5 D5:1", vel=.9)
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
    t.arc = [(1, -1.5), (4.9, -1.5), (5, -1.5), (12.9, -1.5), (13, -.8), (20.9, -1), (21, -1.5), (28.5, 0), (29, -.8), (36.9, -.8), (37, .3), (44.9, .3), (45, -.5), (48.9, -1), (49, 1), (60, 1), (61, -3), (64.9, 0), (65, 2), (80.9, 2), (81, .5), (88.9, 0), (89, -2), (93, -1)]
    return t.finish()


# ============================================================== THE OTHER FIGHTS
def drums(bar, n, vel, *parts, step=.25, every=8):
    """parts: (stem, patterns, fills, louder)"""
    for p in parts: groove(p[0], bar, n, p[1], step, vel * (p[3] if len(p) > 3 else 1), fill=p[2] if len(p) > 2 else None, every=every)


def roots(s, bar, names, pats, vel=.85, lo=40):
    """Timpani on the root of every bar."""
    for i, c in enumerate(names.split()): s.hits((bar + i) * s.t.bpb, pats[i % len(pats)], .25, vel, above(lo, chord(c)[0]))


def whirl(s, bar, names, lo, order, step=.25, vel=.6, n=3, beats=None):
    """Fast broken chords, accented on the beat, starting somewhere else each bar."""
    d = beats or s.t.bpb
    for i, c in enumerate(names.split()):
        v = voiced(c, lo, n); x = v + [m + 12 for m in v]
        for q in range(int(round(d / step))): s.at(bar * s.t.bpb + i * d + q * step, x[order[(q + 3 * i) % len(order)]], step, vel * (1.2 if q * step % 1 == 0 else 1))


def steel_before_breakfast():
    """G minor, 152, at a gallop. Somebody has kicked your boots awake. Fiddle and trumpet
    cross swords; the middle is a real duel, one stroke each; then up a tone and at them."""
    t = Song(152, 4, 72, 67, "aeolian", 61, rev=1.6, dly=0)
    B = 4
    fi = t.stem("fiddle", FIDDLES, -3, .24, 0, 180, pan=-.12)
    vi = t.stem("strings", STRMARC, -5, .28, 0, 170, pan=.1)
    tp = t.stem("trumpet", TRUMPETS, -7, .3, 0, 200, pan=.18)
    hn = t.stem("horns", HORNS, -6.5, .33, 0, 90, pan=.15)
    cl = t.stem("clarinet", CLAR, -6, .3, 0, 120, pan=.35)
    bn = t.stem("bones", BONES, -9.5, .24, 0, 65, pan=.25)
    ri = t.stem("riff", STRSHORT, -9, .14, 0, 60)
    ba = t.stem("basses", BASSES, -13, .14, 0, 38)
    gu = t.stem("strum", real.STRUM, -10, .14, 0, 120, pan=-.4)
    pad = t.stem("pad", real.STRINGS, -15, .4, 0, 140)
    ti = t.stem("timpani", TIMP, -13, .22, 0, 45)
    bd = t.stem("bigdrum", BIGDRUM, -13, .16, 0, 36)
    fs = t.stem("field", FIELD, -11.5, .16, 0, 150, pan=.08)
    tb = t.stem("tamb", TAMB, -19, .12, 0, 2500, pan=.4)
    cy = t.stem("clash", CLASH, -14, .25, 0, 500)
    rs = t.stem("rise", RISE, -15, .2, 0, 800)
    kk = t.stem("kick", KICK, -12, .05, 0, 38, heat=2, fx=squash(.4))
    sn = t.stem("snare", RIM, -8.5, .14, 0, 130, heat=2, fx=squash(.5))
    tm = t.stem("toms", TOM2, -11, .14, 0, 60, pan=-.2, heat=2)
    be = t.stem("bell", BELL, -17, .12, 0, 1500, pan=-.35, heat=2)
    up = t.stem("runs", real.SPICC, -9.5, .2, 0, 280, pan=-.3, heat=2)
    pc = t.stem("piccolo", PICC, -13, .3, 0, 400, pan=.3, heat=2)
    h2 = t.stem("shout", HIBRASS, -8, .28, 0, 150, pan=.2, heat=2)
    H = HOOKS["steel_before_breakfast"][4]
    cA, cA2 = "Gm Eb F Bb Gm Eb D7 Gm", "Gm/Bb Cm F/A Bb Bb/D Eb D7/F# Gm"
    GAL = [[(0, "r", .4), (.5, "r", .2), (.75, "r", .2), (1, "r", .4), (1.5, "5", .2), (1.75, "5", .2), (2, "8", .4), (2.5, "r", .2), (2.75, "r", .2), (3, "5", .4), (3.5, "3", .4)],
           [(0, "r", .4), (.5, "r", .2), (.75, "r", .2), (1, "5", .4), (1.5, "r", .2), (1.75, "r", .2), (2, "r", .4), (2.5, "3", .4), (3, "5", .4), (3.5, "8", .4)]]
    TWO = [[(0, "r", .9), (2, "5", .9), (3.5, "r", .4)], [(0, "r", 1.4), (1.5, "r", .4), (2, "5", .9), (3, "3", .9)]]
    FS = ["X.xxX.xxX.xxX.xx", "X.xxX.xxX.xXx.xx", "x.xXx.xxX.xxX.X.", "X.xxx.xXx.xxX.xx"]
    FF = ["X.xxX.xxXxXxXXXX", "X..X..X.XxxXxxXX"]
    BD = ["X.......X.....x.", "X.....x.X.......", "X..x....X.x.....", "X.......X..x..x."]
    KA, SA = ["X.....x.X.x...x.", "X..x..x...x.x...", "X.....x.X..x..x.", "X.x...x.X...x..x"], ["....X..o....X.oo", "....X.o..o..X...", "....X..o.o..X..x", "....X.oo..o.X.o."]

    def band(bar, c, v=.85, gal=True):
        n = len(c.split())
        bassline(ri, bar, c, 43, GAL if gal else TWO, v); bassline(ba, bar, c, 31, TWO, v)
        stab(gu, bar, c, 50, [[.5, 1.5, 2.5, 3.5], [.5, 1.5, 2.5, 3.25, 3.5]], v * .8, 3, .3)
        drums(bar, n, v, (fs, FS, FF), (bd, BD, ["X.X.X.X.X.X.X.XX"]), (tb, ["....x.......x...", "..x.x...x.x.x..."]), (kk, KA, ["X...X...X.X.X.X."]), (sn, SA, ["....X.xxX.xxXXXX", "X..X..X..XxXXxXX"]), (be, ["X...x...X...x.x.", "X...x.x.X...x..."]), (tm, ["................"], ["........xxx.X.X.", "x.x...x.x...xxxx"]))
        roots(ti, bar, c, ["X.......x.....x.", "X.....x.X......."], v); cy.at(bar * B, 60, 1, v)
    # boots, buckles, where is my other sword
    fs.hits(0, "X.xxX.xx........X.xxX.xxX.......X.xxX.xxX.xxX.xxXxxXxxXxXXXXXXXX", .25, .9); bd.hits(0, "X...............X.......X.......X.......X.......X.......X.X.X.X.", .25, .9)
    for q, m in ((0, "Gm"), (4, "Eb"), (6, "Eb"), (8, "F"), (12, "D")): [bn.at(q, x, .4, .95) for x in voiced(m, 48, 3)]; [h2.at(q, x, .4, .9) for x in voiced(m, 62, 3)]
    t.tune(fi, 0, "-:2 D5:.5 D5:.25 C5 Bb4:.5 A4 | G4:1 -:3 | -:2 F5:.5 F5:.25 Eb5 D5:.5 C5 | D5:.25 Eb5 D5 C5 D5 Eb5 F#5 G5 A5:1 F#5:.5 A5", vel=.9)
    t.tune(fi, 4 * B, H, vel=.92); t.tune(vi, 4 * B, H, tr=-12, vel=.7); band(4, cA, .8)
    t.tune(tp, 12 * B, H, vel=.82); t.tune(fi, 12 * B, H, tr=12, vel=.75); band(12, cA2, .88); hold(pad, 12, cA2, 55, .5, 3)
    t.tune(hn, 12 * B, "D4:3 G4:1 | Eb4:3 C4:1 | C4:2 A4:2 | Bb4:3 F4:1 | D4:2 F4:2 | G4:3 Bb4:1 | A4:2 F#4:2 | G4:3 -:1", vel=.7); stab(h2, 12, cA2, 62, [[], [3, 3.5], [], [2, 2.75, 3.5]], .8, 3)
    # the road, at speed: four notes, each time from higher up
    cB = "Bb7 Eb Cm7 F Dm7 G Eb7 D7"
    t.tune(hn, 20 * B, "Bb3:1.5 F4:.5 Ab4:1.5 Eb4:4.5 | C4:1.5 G4:.5 Bb4:1.5 F4:4.5 | D4:1.5 A4:.5 C5:1.5 G4:4.5 | Eb4:1.5 Bb4:.5 Db5:1.5 Ab4:.5 A4:2 F#4:2", vel=.95)
    t.tune(vi, 20 * B, "-:2 F5:2 G5:3 F5:1 | Eb5:2 G5 A5:3 G5:.5 F5 | F5:2 A5 B5:3 D6:1 | Db6:2 Bb5 A5 F#5", vel=.85)
    band(20, cB, .88, False); hold(pad, 20, cB, 55, .55, 4); whirl(up, 20, cB, 62, [0, 1, 2, 3, 2, 1, 2, 1], .25, .6); hold(bn, 20, cB, 46, .6, 3)
    # the big tune
    C = "D5:2 G5:3.5 F5:.5 D5:1 Bb4:1 | C5:3 Eb5:1.5 D5:.5 C5:1 A4 F4 | Bb4:2 D5 Eb5:2.5 G5:.5 F5:1 | A5:2.5 G5:.5 F#5:1 G5:3 -:1"
    cC = "Gm Gm/F Cm F7 Bb Eb D7 Gm"
    t.tune(vi, 28 * B, C, vel=.95); t.tune(hn, 28 * B, C, tr=-12, vel=.85); t.tune(fi, 28 * B, C, tr=0, vel=.7); band(28, cC, .95); hold(pad, 28, cC, 55, .6, 4)
    whirl(up, 28, cC, 67, [0, 1, 2, 3, 2, 1, 0, 2, 3, 4, 3, 2, 1, 2, 3, 1], .25, .55); stab(h2, 28, cC, 60, [[0, 1.5, 3], [.5, 1, 2.5, 3.5]], .75, 3, .35); stab(bn, 28, cC, 48, [[0, 1.5, 3], [0, 2.5, 3.5]], .85, 3, .35)
    # one stroke each
    cy.at(36 * B, 60, 1, .7)
    t.tune(fi, 36 * B, "G4:.5 Bb4 D5 G5 F#5 D5 Bb4 G4 A4:1 -:3 | Eb4:.5 Gb4 Bb4 Eb5 D5 Bb4 Gb4 Eb4 F4:1 -:3 | Bb4:.5 Db5 F5 Bb5 A5 F5 Db5 Bb4 C5:1 -:3 | D5:.25 Eb5 D5 C5 D5 F#5 A5 C6 -:2 -:2 D5:.25 F#5 A5 D6 C6 A5 F#5 D5", vel=.95)
    t.tune(cl, 36 * B, "-:4 -:1 D4:.5 G4 Bb4 D5 C#5 Bb4 | -:4 -:1 Bb3:.5 Eb4 Gb4 Bb4 A4 Gb4 | -:4 -:1 F4:.5 Bb4 Db5 F5 E5 Db5 | -:2 D4:.25 F#4 A4 C5 Eb5 C5 A4 F#4 D4 F#4 A4 C5 D5 C5 A4 F#4 -:2", vel=.95)
    stab(gu, 36, "Gm Gm Ebm Ebm Bbm Bbm D7 D7", 50, [[0, 2.5], [0]], .75, 3, .4); bassline(ba, 36, "Gm Gm Ebm Ebm Bbm Bbm D7 D7", 31, [[(0, "r", .4), (2.5, "r", .4)], [(0, "r", .4)]], .8)
    groove(fs, 36, 8, ["o.oo..o.o.oo..o.", "o.oo..o...o.o.oo"], vel=.6); groove(tb, 36, 8, ["....x.......x..."], vel=.6); bd.hits(42 * B, "x.......x.......x...x...x.x.x.x.", .25, .8)
    # again, all of you, and louder
    cU = "Ebmaj7 F F#dim7 E7"
    hold(pad, 44, cU, 57, .65, 4); t.tune(hn, 44 * B, "Bb3:1.5 D4:.5 G4:2 | A4:1.5 C5:.5 F5:2 | F#4:1 A4 C5 Eb5 | D5:1 E5 G#5:2", vel=.9)
    bassline(ri, 44, cU, 43, [[(q * .5, "r", .2) for q in range(8)], [(q * .25, "r", .2) for q in range(16)]], .8); fs.hits(44 * B, "x...x...x...x...x.x.x.x.x.x.x.x.xxxxxxxxxxxxxxxxXxxXxxXxXXXXXXXX", .25, .85); groove(bd, 44, 4, ["X.......X.......", "X...X...X...X...", "X.X.X.X.X.X.X.X.", "XXXXXXXXXXXX...."], vel=.85)
    sn.hits(46 * B, "x.x.x.x.x.x.x.x.xxxxxxxxXXXXXXXX", .25, .85); rs.at(48 * B - 2.71 / t.spb, 60, 1, .95)
    k = 2; c = shift_chords(cC, k)
    t.tune(vi, 48 * B, C, tr=k, vel=1); t.tune(tp, 48 * B, C, tr=k, vel=.85); t.tune(hn, 48 * B, C, tr=k - 12, vel=.95); band(48, c, 1); hold(pad, 48, c, 57, .6, 4)
    whirl(up, 48, c, 69, [0, 1, 2, 3, 2, 1, 0, 2, 3, 4, 3, 2, 1, 2, 3, 1], .25, .6); stab(bn, 48, c, 48, [[0, 1.5, 3], [0, 2.5, 3.5]], .9, 3, .35)
    c = shift_chords(cA2, k)
    t.tune(fi, 56 * B, H, tr=k + 12, vel=.95); t.tune(tp, 56 * B, H, tr=k, vel=.9); t.tune(pc, 56 * B, H, tr=k + 12, vel=.6); band(56, c, 1)
    t.tune(hn, 56 * B, "D4:3 G4:1 | Eb4:3 C4:1 | C4:2 A4:2 | Bb4:3 F4:1 | D4:2 F4:2 | G4:3 Bb4:1 | A4:2 F#4:2 | G4:3 -:1", tr=k, vel=.95); t.tune(bn, 56 * B, "D4:3 G4:1 | Eb4:3 C4:1 | C4:2 A4:2 | Bb4:3 F4:1 | D4:2 F4:2 | G4:3 Bb4:1 | A4:2 F#4:2 | G4:3 -:1", tr=k - 12, vel=.85); hold(pad, 56, c, 57, .6, 4)
    # and back down to where it started
    cT = "Am F Bb Eb Gm/Bb Cm D D7"
    band(64, cT, .9); t.tune(vi, 64 * B, "E5:1.5 C5:.5 A4:1 E5 | F5:3 E5:1 | D5:1.5 F5:.5 Bb5:1 F5 | G5:3 F5:1 | D5:1.5 Bb4:.5 G4:1 D5 | Eb5:3 D5:1 | C5:1.5 A4:.5 F#4:1 A4 | C5:2 A4:1 F#4", vel=.85)
    t.tune(hn, 64 * B, "A3:4 C4 D4 Bb3 | G3:4 Eb4 D4 D4:3 -:1", vel=.8); stab(h2, 64, cT, 62, [[0], [2, 2.75, 3.5]], .8, 3)
    t.arc = [(1, 0), (5, -1.5), (13, -1), (21, -1), (29, .5), (36.9, .5), (37, -2.5), (44, -2), (45, -2.5), (48.9, 0), (49, 2), (64.9, 2), (65, 0), (73, -.5)]
    return t.finish()


def blood_on_the_map():
    """C sharp minor, a tarantella at 198, in threes that keep being cut in two. Quick, low,
    lit from underneath; one bar in the tune stamps three equal feet."""
    t = Song(198, 3, 120, 61, "harmonic", 62, rev=1.7, dly=0)
    B = 3
    fi = t.stem("fiddle", FIDDLES, -3, .25, 0, 180, pan=-.12)
    so = t.stem("solo", FIDDLE, -3, .36, 0, 180)
    cl = t.stem("clarinet", CLAR, -7, .27, 0, 130, pan=.3)
    vi = t.stem("strings", STRMARC, -5, .3, 0, 160, pan=.1)
    hn = t.stem("horns", HORNS, -6, .33, 0, 90, pan=.15)
    vc = t.stem("celli", STRSHORT, -8.5, .15, 0, 60, pan=.1)
    ba = t.stem("basses", BASSES, -13, .15, 0, 38)
    gu = t.stem("strum", real.STRUM, -10, .14, 0, 120, pan=-.4)
    pad = t.stem("pad", real.STRINGS, -14.5, .4, 0, 140)
    fr = t.stem("frame", real.FRAME, -10, .16, 0, 50, pan=-.15)
    dk = t.stem("doum", real.DOUM, -10.5, .13, 0, 70, pan=.2)
    tb = t.stem("tamb", TAMB, -17, .14, 0, 2500, pan=.38)
    wd = t.stem("sticks", real.WOOD, -18, .2, 0, 400, pan=-.45)
    bd = t.stem("bigdrum", BIGDRUM, -12.5, .16, 0, 36)
    cy = t.stem("clash", CLASH, -14, .25, 0, 500)
    rs = t.stem("rise", RISE, -15, .2, 0, 800)
    kk = t.stem("kick", KICK, -12, .05, 0, 38, heat=2, fx=squash(.4))
    sn = t.stem("snare", RIM, -8.5, .14, 0, 130, heat=2, fx=squash(.5))
    fl = t.stem("floor", TOM3, -11, .14, 0, 55, pan=-.2, heat=2)
    be = t.stem("bell", BELL, -17, .12, 0, 1500, pan=-.35, heat=2)
    tp = t.stem("trumpets", TRUMPETS, -7.5, .28, 0, 200, pan=.2, heat=2)
    bn = t.stem("bones", BONES, -9, .24, 0, 65, pan=.25, heat=2)
    up = t.stem("runs", real.SPICC, -10, .2, 0, 280, pan=-.3, heat=2)
    ch = t.stem("choir", CHOIR_A, -14, .45, 0, 220, heat=2)
    H = HOOKS["blood_on_the_map"][4]
    cA, cA2 = "C#m F#m G# C#m A B7 F#m C#m", "C#m/E D G#/C C#m A/C# B7/D# Dmaj7 G#"
    H2 = " | ".join(H.split(" | ")[:3]) + " | C#5:1 A4:.5 F#4:1 A4:.5 C5:1 D#5:.5 F#5:1 G#5:.5"
    RUN = [[(0, "r", .4), (.5, "r", .4), (1, "5", .4), (1.5, "r", .4), (2, "8", .4), (2.5, "5", .4)], [(0, "r", .4), (.5, "5", .4), (1, "8", .4), (1.5, "5", .4), (2, "3", .4), (2.5, "5", .4)]]
    SIX = [[(0, "r", 1.2), (1.5, "5", 1.2)], [(0, "r", .9), (1, "r", .9), (2, "3", .9)]]
    FR = ["X..o..x..o..", "X..o..x...o.", "X...x...x...", "X..o..x.o.o."]
    KA, SA = ["X.....x...x.", "X..x....x...", "X.....x..x..", "X...x...x..."], ["......X...o.", "...o..X..o..", "......X.o.o.", "..o...X....."]

    def band(bar, c, v=.85, six=False):
        n = len(c.split()); bassline(vc, bar, c, 42, SIX if six else RUN, v); bassline(ba, bar, c, 30, SIX, v)
        stab(gu, bar, c, 50, [[.5, 1, 2, 2.5], [.5, 1, 2]], v * .8, 3, .3)
        drums(bar, n, v, (fr, FR, ["X.xx.xX.xXXX"]), (dk, ["..x.xx..x.xx", "..xx.x..x..x", "x.x.x.x.x.xx"], ["X.xxX.xxXXXX"]), (bd, ["X...........", "X.....x.....", "X.......x..."]), (tb, ["....x.....x.", "..x.x...x.x."]),
              (kk, KA, ["X..X..X.X.X."]), (sn, SA, ["X..X..XxXXXX", "..xX.xX.XXXX"]), (be, ["X..x..X..x..", "X..x..X.x.x."]), (fl, ["............"], ["....x.xxX.X."]))
        cy.at(bar * B, 60, 1, v)
    # torches going out one at a time
    groove(dk, 0, 8, ["X..x..x..x..", "X..x..x.x.x.", "X.x.x.x.x.xx"], vel=.85, fill=["X.xXx.XxXXXX"]); groove(tb, 0, 8, ["....x.....x."], vel=.7); bassline(vc, 0, "C#m C#m D C#m C#m C#m D G#", 42, RUN, .85)
    bd.hits(0, "X..................................." "X.......................X...X...X...", .25, .9); t.tune(fi, 0, "C#4:.5 D4 C#4 C4 C#4 G#3 C#4:2 -:1 | D4:.5 C#4 D4 F#4 A4 F#4 G#4:2 -:1 | C#5:.5 D5 C#5 C5 C#5 G#4 C#5:2 -:1 | D5:.5 C#5 D5 F#5 A5 F#5 G#5:1 F#5:.5 D#5 C5 G#4", vel=.8)
    stab(tp, 1, "C#m", 61, [[1]], .85, 3); stab(tp, 5, "C#m", 61, [[1]], .9, 3)
    t.tune(fi, 8 * B, H, vel=.95); t.tune(cl, 8 * B, H, vel=.7); band(8, cA, .8)
    t.tune(vi, 16 * B, H2, tr=12, vel=.85); t.tune(fi, 16 * B, H2, vel=.85); band(16, cA2, .9); hold(pad, 16, cA2, 56, .5, 3)
    t.tune(hn, 16 * B, "E4:3 F#4 G#4 E4 | C#4:3 A4 F#4 D#4", vel=.8); stab(tp, 16, cA2, 63, [[], [1, 2], [], [0, 1, 2]], .8, 3)
    # the road, with something running beside it
    cB = "E Bm7 A A G Dm7 C C Bb Fm7 Eb Eb G# D#m7 G# G#7"
    t.tune(hn, 24 * B, "E4:2 B4:1 D5:2 A4:7 | G4:2 D5:1 F5:2 C5:7 | Bb4:2 F5:1 Ab5:2 Eb5:7 | G#4:2 D#5:1 F#5:2 C#5:1 C5:6", vel=.9); t.tune(bn, 24 * B, "E3:2 B3:1 D4:2 A3:7 | G3:2 D4:1 F4:2 C4:7 | Bb3:2 F4:1 Ab4:2 Eb4:7 | G#3:2 D#4:1 F#4:2 C#4:1 C4:6", vel=.85)
    t.tune(fi, 24 * B, "-:6 C#5:.5 E5 A5 E5 C#5 A4 B4 C#5 E5 C#5 B4 A4 | -:6 E5:.5 G5 C6 G5 E5 C5 D5 E5 G5 E5 D5 C5 | -:6 G4:.5 Bb4 Eb5 Bb4 G4 Bb4 F5 G5 Bb5 G5 F5 Eb5 | -:6 D#5:.5 G#5 C6 G#5 D#5 C5 F#5 G#5 A5 G#5 F#5 D#5", vel=.85)
    band(24, cB, .87); hold(pad, 24, cB, 56, .5, 3)
    # the long tune over the top of it
    C = "G#5:6 E5:3 F#5 | D#5:4.5 C#5:1.5 C5:3 G#4 | A5:6 F#5:3 G#5 | E5:3 D#5 C#5:6"
    cC = "C#m C#m A F#m G# G# G#7/C G# F#m D B E A G# C#m C#m"
    def chorus(bar, k, v, top=0):
        c = shift_chords(cC, k) if k else cC
        t.tune(vi, bar * B, C, tr=k + top, vel=v); t.tune(hn, bar * B, C, tr=k - 12, vel=v * .95); t.tune(tp, bar * B, C, tr=k - (12 if not k else 0), vel=v * .85)
        band(bar, c, v, True); cy.at((bar + 8) * B, 60, 1, v); hold(pad, bar, c, 56, .6, 4); hold(ch, bar, c, 59, .65, 4); stab(bn, bar, c, 47, [[0, 1.5], [0, 1, 2]], v * .9, 3, .35)
        whirl(up, bar, c, 66, [0, 1, 2, 3, 2, 1, 2, 3, 4, 3, 2, 1], .25, .6 * v)
    chorus(40, 0, .93)
    # by candle: what you came for, and what it costs
    cS = "C#m Dmaj7 G#/C G# F#m B7 E C#m A F#m G# C#m D D G# G#7"
    cy.at(56 * B, 60, 1, .6); t.tune(so, 56 * B, "C#5:4.5 D5:1.5 C5:3 G#4 | A4:4.5 B4:1.5 G#4:6 | E5:4.5 F#5:1.5 D#5:3 C#5 | D5:4.5 C#5:1.5 C5:6", vel=.9)
    hold(pad, 56, cS, 54, .5, 4); bassline(ba, 56, cS, 30, [[(0, "r", 2.8)]], .7); wd.hits(56 * B, "x..........." * 8 + "x.....x....." * 4 + "x..x..x..x.." * 4, .25, .6); groove(fr, 60, 12, ["x...........", "x.....o....."], vel=.5)
    t.tune(cl, 60 * B, "C#4:3 D#4 E4 G#3 | C#4:3 A3 C4 E4 | F#4:3 A4 G#4 F#4", vel=.6)
    # go go go
    cU = "A A B B C C D B7"
    band(72, cU, .7); t.tune(fi, 72 * B, "E5:.5 C#5 A4 C#5 E5 A5 E5 C#5 A4 C#5 E5 A5 | F#5 D#5 B4 D#5 F#5 B5 F#5 D#5 B4 D#5 F#5 B5 | G5 E5 C5 E5 G5 C6 G5 E5 C5 E5 G5 C6 | A5 F#5 D5 F#5 A5 D6 B5 A5 F#5 D#5 F#5 B5", vel=.85)
    t.tune(hn, 72 * B, "A3:1.5 E4:.5 G4:1 E4:3 | B3:1.5 F#4:.5 A4:1 F#4:3 | C4:1.5 G4:.5 Bb4:1 G4:3 | D4:1.5 A4:.5 C5:1 D#5:3", vel=.9); bd.hits(76 * B, "X.....X.....X.....X.....X..X..X..X..XXXXXXXXXXXX", .25, .85); rs.at(80 * B - 2.71 / t.spb, 60, 1, .95)
    chorus(80, 3, 1)
    for b, c, h, o in ((96, cA, H, 0), (104, cA2, H2, 12)):
        c = shift_chords(c, 3); t.tune(fi, b * B, h, tr=3 + o, vel=.97); t.tune(vi, b * B, h, tr=3 + 12, vel=.9); t.tune(tp, b * B, h, tr=3 + (12 if o == 0 else 0), vel=.85); band(b, c, 1); hold(ch, b, c, 59, .6, 3)
        t.tune(hn, b * B, "G4:3 E4 D#4 G4 | E4:3 A4:1.5 F#4 A4:3 G4" if o == 0 else "E4:3 F#4 G#4 E4 | C#4:3 A4 F#4 D#4", tr=0 if o == 0 else 3, vel=.9); stab(bn, b, c, 47, [[0], [1, 2], [0, 1.5], [0, 1, 2]], .9, 3)
    # down, down, and round again
    cT = "Em Em C C A F#m G# G#7"
    band(112, cT, .92); t.tune(fi, 112 * B, "E5:.5 F5 E5 D#5 E5 B4 G4 B4 E5 G5 F#5 E5 | C5 D5 C5 B4 C5 G4 E4 G4 C5 E5 D5 C5 | A4 B4 A4 G#4 A4 E4 F#4 A4 C#5 F#5 E5 C#5 | G#4 A4 G#4 F#4 G#4 D#4 C4 D#4 F#4 G#4 A4 F#4", vel=.95)
    t.tune(hn, 112 * B, "B4:6 G4 | E4:3 F#4 D#4:6", vel=.85); stab(tp, 112, cT, 62, [[0], [0, 1, 2]], .85, 3)
    t.arc = [(1, -1), (9, -1.5), (17, -.7), (25, -.8), (40.9, -.3), (41, .8), (56.9, .8), (57, -3), (72, -2), (73, -3), (80.9, 0), (81, 2), (112.9, 2), (113, .3), (121, -.3)]
    return t.finish()


def big_ugly_things():
    """B minor, a limp: twelve and then nine. It is much bigger than you and it has all day.
    Tubas, bones, anything made of iron. In the middle you run between its feet."""
    t = Song(318, 21, 29, 47, "aeolian", 63, rev=1.9, dly=0)
    B = 21
    tu = t.stem("tuba", TUBAS, -7, .22, 0, 36)
    bo = t.stem("bones", BONES, -5, .26, 0, 65, pan=.15)
    bs = t.stem("bassoon", BASSOON, -7, .24, 0, 70, pan=-.2)
    ri = t.stem("riff", STRSHORT, -7.5, .16, 0, 45, pan=.08)
    hn = t.stem("horns", HORNS, -5.5, .34, 0, 90, pan=.15)
    vi = t.stem("strings", STRMARC, -4.5, .33, 0, 160, pan=-.1)
    cl = t.stem("clarinet", CLAR, -4.5, .28, 0, 130, pan=.3)
    xy = t.stem("xylo", XYLO, -11, .25, 0, 300, pan=-.35)
    pz = t.stem("pizz", real.PIZZ, -8, .2, 0, 70, pan=.2)
    pad = t.stem("pad", real.STRINGS, -14, .4, 0, 140)
    bd = t.stem("bigdrum", BIGDRUM, -9.5, .2, 0, 34)
    ti = t.stem("timpani", TIMP, -11, .24, 0, 45)
    br = t.stem("iron", BRAKE, -17, .3, 0, 400, pan=.35)
    fs = t.stem("field", FIELD, -13, .16, 0, 150, pan=.1)
    go = t.stem("gong", GONG, -16, .4, 0, 60)
    cy = t.stem("clash", CLASH, -14, .28, 0, 500)
    rs = t.stem("rise", RISE, -15, .2, 0, 800)
    kk = t.stem("kick", KICK, -11, .05, 0, 38, heat=2, fx=squash(.4))
    sn = t.stem("snare", RIM, -8.5, .15, 0, 130, heat=2, fx=squash(.5))
    fl = t.stem("floor", FLOOR, -9.5, .15, 0, 50, pan=-.2, heat=2)
    cn = t.stem("china", CHINA, -15.5, .18, 0, 800, pan=.3, heat=2)
    tp = t.stem("trumpets", TRUMPETS, -6.5, .3, 0, 200, pan=.2, heat=2)
    ch = t.stem("choir", CHOIR_A, -13, .45, 0, 200, heat=2)
    up = t.stem("runs", real.SPICC, -10, .2, 0, 280, pan=-.3, heat=2)
    H = HOOKS["big_ugly_things"][4]
    cA = "Bm F C D Bm D Bm  Bm F Eb C D F#/A# Bm"                 # a chord every three
    cB = "G G D Bm C Am F  D D Bm D Em Bm Em  Em Em G D Bm Bm G  C C Em F F#7 F#7 F#7"
    THIRDS = [(0, "r", 1.6), (2, "r", .8)]

    def under(bar, c, v=.85, chug=True):
        n = len(c.split()); K = n // 7
        for i, q in enumerate(c.split()):
            b = bar * B + i * 3; lo = above(35, chord(q)[0]); ti.at(b, above(40, chord(q)[0]), 2, v * (1 if i % 7 in (0, 4) else .7))
            for a in ((0, 1, 2) if chug else (0, 2)): ri.at(b + a, lo, .5, v * (1.1 if a == 0 else .8)); ri.at(b + a, lo + 12, .5, v * .7)
        drums(bar, K, v, (bd, ["X..x..X..x..X..x..X..", "X..x..X..x.xX..x..X.x", "X..x..X..x..X..X..X.."], ["X..x..X.xX.xX.XX.XXXX"]), (fs, ["..xX.x..xX.x..xX.x..x", "..xX.xx.xX.x..xX.xx.x"], ["..xX.x..xX.xXxxXxxXXX"]), (br, ["...X.....X.....X.....", "...X.....X..x..X....."]),
              (kk, ["X..x..X..x..X.xx..X..", "X.xx..X..x..X..x..X.x"]), (sn, ["...X..o..X.o...X..o..", "...X.o...X..o..X.o..o"], ["...X..o..X.xX.xX.xXXX"]), (fl, ["x.x...x.x...x.x...x.x", "x.x...x.xx..x.x..xx.x"]), (cn, ["X.....X.....X.....X.."]), step=1, every=4)
        cy.at(bar * B, 60, 1, v)
    def ch3(s, bar, c, lo, v, n=3, d=2.6): hold(s, bar, c, lo, v, n, 3, 3 - d)
    def hits(s, bar, c, lo, v, every=2): [s.at(bar * B + i * 3 + (2 if i % 7 in (2, 5) else 0), m, .7, v) for i, q in enumerate(c.split()) if i % every == 0 for m in voiced(q, lo, 3)]
    # the ground first
    for b, v in ((0, .8), (6, .85), (12, .9), (21, .9), (27, .95), (33, 1), (36, .9), (39, 1)): bd.at(b, 60, 1, v); ti.at(b, 46 if b in (33, 36, 39) else 47, 2, v)
    go.at(0, 60, 1, .7); t.tune(tu, 0, "B1:9 -:3 F2:6 -:3 | B1:6 C2:3 D2:3 A#1:9", vel=.9); t.tune(bs, 0, "-:9 B2:1 C3 D3 -:6 F3:1 E3 C3 | -:9 D3:1 C3 A#2 F#2:3 A#2 C#3", vel=.8); br.hits(B, "...x.....x.....X..X..", 1, .7)
    # it has seen you
    t.tune(tu, 2 * B, H, vel=.95); t.tune(bo, 2 * B, H, vel=.8); t.tune(bs, 2 * B, H, vel=.8); under(2, cA, .8)
    t.tune(bo, 4 * B, H, tr=12, vel=.95); t.tune(tu, 4 * B, H, vel=.95); under(4, cA, .9); hits(tp, 4, cA, 62, .85, 3)
    t.tune(vi, 4 * B, "-:3 C5:2 B4:1 A4:3 -:3 D5:2 C#5:1 F#5:3 D5 | -:3 C5:2 A4:1 G4:3 E5 F#5:2 A5:1 C#5:3 D5", vel=.8)
    # how small the road looks from up there
    M = "B4:6 D5:3 F#5 E5:6 C5:3 | D5:6 F#5:3 A5 G5:4 F#5:2 E5:3 | G5:6 B5:3 A5 F#5:6 D5:3 | E5:6 G5:3 F5 E5 C#5 A#4"
    t.tune(vi, 6 * B, M, vel=.92); t.tune(hn, 6 * B, M, tr=-12, vel=.85); under(6, cB, .85); ch3(pad, 6, cB, 55, .55, 4, 3); ch3(ch, 6, cB, 59, .6, 3, 3)
    t.tune(tu, 6 * B, "G2:6 F#2:3 B2 C2:6 F2:3 | D2:6 B1:3 D2 E2:3 B1 E2 | E2:6 G2:3 F#2 B1:6 G2:3 | C2:6 E2:3 F2 F#2:9", vel=.85); whirl(up, 6, cB, 66, [0, 1, 2, 3, 2, 1], .5, .6, 3, 3)
    t.tune(tp, 10 * B, H, tr=24, vel=.85); t.tune(bo, 10 * B, H, tr=12, vel=1); t.tune(tu, 10 * B, H, vel=1); under(10, cA, 1); hits(hn, 10, cA, 54, .85, 2); ch3(ch, 10, cA, 59, .6, 3)
    # between its feet
    cR = "D D A A Bm Bm F#  G G D D Em A A  Bm Bm F F Em C F#7  G A Bm Bm C F#7 F#7"
    t.tune(cl, 12 * B, "F#5:1 A5 F#5 D5:2 F#5:1 E5 C#5 A4 E5:2 C#5:1 D5 F#5 B5 A5:2 F#5:1 C#5 E5 A#4 | B4 D5 G5 D5:2 B4:1 A4 D5 F#5 A5:2 F#5:1 G5 E5 B4 C#5:2 E5:1 A5 G5 E5 | "
                      "D5 F#5 B5 D6:2 B5:1 C6 A5 F5 C6:2 A5:1 G5 B5 G5 E5:2 G5:1 F#5 E5 C#5 | B5 G5 D5 C#5:2 E5:1 F#5 D5 B4 D5:2 F#5:1 E5 G5 C6 A#5:2 F#5:1 E5 C#5 A#4", vel=.9)
    t.tune(xy, 14 * B, "D5 F#5 B5 D6:2 B5:1 C6 A5 F5 C6:2 A5:1 G5 B5 G5 E5:2 G5:1 F#5 E5 C#5 | B5 G5 D5 C#5:2 E5:1 F#5 D5 B4 D5:2 F#5:1 E5 G5 C6 A#5:2 F#5:1 E5 C#5 A#4".replace("D5 F#5", "D5:1 F#5", 1), vel=.7)
    for i, q in enumerate(cR.split()): pz.at(12 * B + i * 3, above(40, chord(q)[0]), .5, .7); [pz.at(12 * B + i * 3 + a, m, .4, .5) for a in (1, 2) for m in voiced(q, 57, 2)]
    for b in (12, 13, 14, 15): bd.at(b * B, 60, 1, .85); bd.at(b * B + 12, 60, 1, .9); ti.at(b * B + 12, above(40, chord(cR.split()[(b - 12) * 7 + 4])[0]), 2, .75); fs.hits(b * B, "..o..o..o..o..o..o.oo", 1, .5)
    t.tune(tu, 14 * B, "-:12 E2:3 C2 F#2 | -:12 C2:3 F#2:6", vel=.85)
    # it turns round
    cU = "G G G A A A A  Bb Bb C C C#dim7 A7 A7"
    under(16, cU, .8); t.tune(hn, 16 * B, "G3:2 D4:1 F4:3 D4:6 A3:2 E4:1 G4:3 E4 | Bb3:2 F4:1 Ab4:3 C5 G4 E4 G4 C#5", vel=.95); ch3(pad, 16, cU, 57, .65, 4, 3); fs.hits(17 * B, "x.xx.xx.xx.xxxxxxxxxx", 1, .85); rs.at(18 * B - 2.71 / t.spb, 60, 1, .95); go.at(18 * B, 60, 1, .7)
    # bigger, and somehow faster; D minor
    c = shift_chords(cA, 3); k = 3
    for b in (18, 20):
        t.tune(bo, b * B, H, tr=k + 12, vel=1); t.tune(tu, b * B, H, tr=k, vel=1); t.tune(tp, b * B, H, tr=k + 24, vel=.9); under(b, c, 1); ch3(ch, b, c, 60, .7, 3)
    t.tune(vi, 18 * B, "D5:6 C5:3 F5 A5:3 F5 D5 | D5:3 C5 Bb4 G5 A5 C#5 D5", vel=.9); t.tune(hn, 18 * B, "A4:3 F4 G4 A4 F4:3 A4 F4 | A4:3 C5 Bb4 G4 F4 A4 D4", vel=.85)
    t.tune(vi, 20 * B, "A5:3 Ab5 G5 F5 A5:3 C6 A5 | D6:3 C6 Bb5 G5 F5 E5 D5", vel=.95); t.tune(hn, 20 * B, "A4:3 F4 G4 A4 F4:3 A4 F4 | A4:3 C5 Bb4 G4 F4 A4 D4", vel=.9); whirl(up, 18, c + " " + c, 69, [0, 1, 2, 3, 2, 1], .5, .6, 3, 3)
    c = shift_chords(cB, 3)
    t.tune(vi, 22 * B, M, tr=3, vel=1); t.tune(tp, 22 * B, M, tr=3, vel=.85); t.tune(hn, 22 * B, M, tr=-9, vel=.95); under(22, c, 1); ch3(ch, 22, c, 60, .75, 4, 3); ch3(pad, 22, c, 57, .6, 4, 3); whirl(up, 22, c, 69, [0, 1, 2, 3, 2, 1], .5, .6, 3, 3)
    t.tune(tu, 22 * B, "G2:6 F#2:3 B2 C2:6 F2:3 | D2:6 B1:3 D2 E2:3 B1 E2 | E2:6 G2:3 F#2 B1:6 G2:3 | C2:6 E2:3 F2 F#2:9", tr=3, vel=.95)
    # and settles its weight
    cT = "Dm Dm Bb Bb C C A  Bm Bm G G C C F#7"
    under(26, cT, .9); t.tune(bo, 26 * B, "D3:2 D3:1 A3:3 Bb3:2 A3:1 F3:3 G3:2 E3:1 G3:3 E3 | B2:2 B2:1 F#3:3 G3:2 F#3:1 D3:3 E3:2 C3:1 G3:3 F#3", tr=12, vel=.95); t.tune(tu, 26 * B, "D2:6 Bb1 C2 A1:3 | B1:6 G2 C2 F#2:3", vel=.95); hits(tp, 26, cT, 62, .85, 2)
    ti.hits(28 * B, "X..x..X..x..X..X..XXX", 1, .85, 47); bd.hits(28 * B, "X..x..X..x..X..X..XXX", 1, .9); br.hits(28 * B, "...X.....X.....X.....", 1, .8); t.tune(bs, 28 * B, "-:3 B2:1 C3 D3 -:3 F3:1 E3 C3 D3:3 C3 A#2", vel=.85)
    t.arc = [(1, -1), (3, -1), (5, -.5), (7, 0), (10.9, 0), (11, .5), (12.9, .5), (13, -3), (16.9, -2), (17, -2.5), (18.9, 0), (19, 2), (26.9, 2), (27, .5), (29, -.5), (30, -1)]
    return t.finish()


def not_today():
    """F minor in five, 176. You, a cliff, no potions, and a decision. The Wall motif is the
    big tune; heat 2 is guitars, choir and both feet. A lone trumpet says it quietly first."""
    t = Song(176, 5, 68, 65, "aeolian", 64, rev=1.9, dly=0)
    B = 5
    st = t.stem("strings", STRMARC, -4, .28, 0, 160, pan=-.1)
    hn = t.stem("horns", HORNS, -5.5, .33, 0, 90, pan=.13)
    tp = t.stem("trumpets", TRUMPETS, -7, .28, 0, 200, pan=.2)
    so = t.stem("trumpet", TRUMPET1, -5, .45, 0, 180, pan=.05)
    bn = t.stem("bones", BONES, -9, .24, 0, 65, pan=.25)
    tu = t.stem("tuba", TUBAS, -13, .2, 0, 36)
    ri = t.stem("riff", STRSHORT, -8, .13, 0, 55, pan=.08)
    up = t.stem("runs", real.SPICC, -10.5, .2, 0, 250, pan=-.3)
    pi = t.stem("piano", real.PIANO, -11, .36, 0, 60, pan=-.15)
    pad = t.stem("pad", real.STRINGS, -13, .4, 0, 140)
    ti = t.stem("timpani", TIMP, -11.5, .22, 0, 45)
    bd = t.stem("bigdrum", BIGDRUM, -12, .16, 0, 36)
    kk = t.stem("kick", KICK, -11.5, .04, 0, 38, fx=squash(.4))
    sn = t.stem("snare", RIM, -7.5, .15, 0, 130, fx=squash(.5))
    tm = t.stem("toms", TOM2, -10, .14, 0, 60, pan=-.2)
    be = t.stem("bell", BELL, -17.5, .12, 0, 1500, pan=-.35)
    cr = t.stem("crash", CRASHK, -14, .22, 0, 500, pan=-.2)
    rs = t.stem("rise", RISE, -14, .2, 0, 800)
    gl = t.stem("guitar_l", GUITAR_L, -8.5, .06, 0, 80, pan=-.85, heat=2, fx=amp(10, 0))
    gr = t.stem("guitar_r", GUITAR_R, -9, .06, 0, 80, pan=.85, heat=2, fx=amp(8, 1))
    eb = t.stem("bassgtr", EBASS, -11, .02, 0, 36, heat=2, fx=growl(.45, 5))
    ch = t.stem("choir", CHOIR_A, -11, .45, 0, 200, heat=2)
    k2 = t.stem("kick2", KICK, -17, .04, 0, 38, heat=2)
    cn = t.stem("china", CHINA, -15, .15, 0, 800, pan=.3, heat=2)
    H = HOOKS["not_today"][4]
    cA, cA2 = "Fm Eb7 Fm/Ab Db Fm Ab Bbm7 C", "Dbmaj7 Eb7/G Fm Bbm Db Ab/C Bbm7 C7"
    C = "C5:2.5 F5 E5:3 C5:1 Db5 | Eb5:2.5 Ab5 G5:3 Eb5:1 F5 | F5:2.5 Bb5 Ab5:3 F5:1 G5 | C6:3 Bb5:1 Ab5 G5:2.5 E5"
    cC = "Fm C/E Ab Eb/G Bbm Fm/Ab Fm C7"
    # three and two; F F . F . F | Ab . Bb .
    R1 = [(0, "r", .2), (.5, "r", .2), (.75, "r", .2), (1.5, "r", .4), (2, 3, .4), (3, "r", .2), (3.5, "r", .2), (4, 5, .4), (4.5, 3, .4)]
    R2 = [(0, "r", .2), (.5, "r", .2), (.75, "r", .2), (1.5, 6, .4), (2, 5, .4), (2.5, 3, .4), (3, "r", .2), (3.5, 1, .4), (4, "r", .2), (4.25, "r", .2), (4.5, 1, .4)]
    G1 = [(0, "r", .2), (.5, "r", .2), (1, "r", .2), (1.5, "r", .4), (2.25, "r", .2), (2.5, "r", .2), (3, "r", .4), (4, "5", .4), (4.5, "r", .2)]
    PUSH = [(0, "r", 1.4), (1.5, "r", 1.4), (3, "r", .9), (4, "r", .9)]

    def low(bar, c, pats, v=.85): bassline(ri, bar, c, 41, pats, v, "Fm"); bassline(ri, bar, c, 29, pats, v * .75, "Fm")

    def guitars(bar, c, pats, v=.85, home="Fm"):
        for g in (gl, gr): bassline(g, bar, c, 40, pats, v, home)
        bassline(eb, bar, c, 28, pats, v, home)

    def kit(bar, n, v=.9, fast=False):
        drums(bar, n, v, (kk, ["X...x.....X.X...x.X."] if not fast else ["X.x.X.x.X.x.X.x.X.x.", "X.x.X.X.x.X.X.x.X.X."], ["X...X...X...X.X.X.X."]), (sn, ["......X..o......X..o", "......X.o..o....X.o.", "......X..o..o...X..."], ["......X..o.xX.xxXXXX", "X.....X.....X.xxXxXX"]),
              (be, ["X...x...X...X...x...", "X...x...x.x.X...x..."]), (tm, ["...................."], ["............x.x.xxxx", "........x.x.X.X.XX.."]), (bd, ["X.....x.....X.......", "X...x.......X.....x.", "X.....x.....X..x..x."]), (k2, ["..xx....xx....xx..xx"] if not fast else ["xxxxxxxxxxxxxxxxxxxx"]))
        cr.at(bar * B, 60, 1, v)
    T5 = ["X.....x.....X...x...", "X...........X.x.X.x."]
    # no
    [s.at(q, m, d, .95) for q, c, d in ((0, "Fm", .4), (5, "Fm", .4), (6.5, "Fm", .4), (10, "Fm", .4), (15, "Gb", .4), (16.5, "Gb", .4), (18, "Gb", .4), (19, "C", .4)) for s, lo in ((bn, 48), (tp, 61)) for m in voiced(c, lo, 3)]
    low(0, "Fm Fm Fm Fm", [R1, R2], .95); guitars(0, "Fm Fm Fm Fm", [R1, R2], .9); kit(0, 4, .95)
    t.tune(st, 4 * B, H, vel=.92); t.tune(hn, 4 * B, H, tr=-12, vel=.8); low(4, cA, [R1, G1], .8); guitars(4, cA, [G1], .75); kit(4, 8, .85); roots(ti, 4, cA, T5, .8); hold(pad, 4, cA, 53, .5, 3)
    t.tune(st, 12 * B, H, tr=12, vel=.9); t.tune(tp, 12 * B, H, vel=.82); low(12, cA2, [G1], .87); guitars(12, cA2, [G1, R1], .82); kit(12, 8, .93); roots(ti, 12, cA2, T5, .85); hold(ch, 12, cA2, 58, .6, 3)
    t.tune(hn, 12 * B, "-:2 Ab3:1.5 C4:1.5 | Db4:3 Bb3:2 | -:2 C4:1.5 F4:1.5 | F4:3 Db4:2 | -:2 Ab4:1.5 F4:1.5 | Eb4:3 C4:2 | Db4:2.5 F4 | E4:2.5 G4", vel=.85); stab(bn, 12, cA2, 48, [[0, 1.5], [0, 3, 4]], .85, 3)
    cB = "Fm7 Bb F#m7 B G#m7 C"
    RD = "F3:1.5 C4:.5 Eb4:1.5 Bb3:6.5 | Gb3:1.5 Db4:.5 E4:1.5 B3:6.5 | Ab3:1.5 Eb4:.5 Gb4:1.5 Db4:1.5 C4:5"
    t.tune(hn, 20 * B, RD, vel=.95); t.tune(bn, 20 * B, RD, vel=.95); t.tune(tu, 20 * B, RD, tr=-12, vel=.85); low(20, cB, [G1], .85); guitars(20, cB, [PUSH, G1], .85, "-"); kit(20, 6, .92); hold(ch, 20, cB, 58, .65, 3); whirl(up, 20, cB, 68, [0, 1, 2, 3, 2, 1, 2, 1], .25, .65)
    t.tune(st, 21 * B, "D5:2.5 F5 | -:5 | D#5:2.5 F#5 | -:5 | G5:2.5 C6", vel=.85)

    def chorus(bar, k, v, both=False):
        c = shift_chords(cC, k) if k else cC
        t.tune(st, bar * B, C, tr=k, vel=v); t.tune(hn, bar * B, C, tr=k - 12, vel=v * .92); t.tune(tp, bar * B, C, tr=k - (0 if both else 12), vel=v * .82)
        low(bar, c, [G1], v * .8); guitars(bar, c, [PUSH], v * .88, "-"); kit(bar, 8, v, both); cr.at((bar + 4) * B, 60, 1, v); roots(ti, bar, c, T5, v); hold(ch, bar, c, 60, .75, 4); hold(pad, bar, c, 56, .6, 4)
        stab(bn, bar, c, 47, [[0, 1.5, 3], [0, 1.5, 3, 4]], v * .85, 3, .4); whirl(up, bar, c, 68, [0, 1, 2, 3, 2, 1, 2, 3, 4, 3, 2, 1], .25, .55)
    chorus(26, 0, .94)
    # by yourself
    cS = "Fm Eb/G Db C Ab Bbm Ab/C C7"
    cr.at(34 * B, 60, 1, .7); t.tune(so, 34 * B, "F4:2.5 C5 Eb5 Bb4 Db5 Ab4 G4:5 | Ab4:2.5 Eb5 F5:3.5 Eb5:.5 Db5:1 C5:5 Bb4:2.5 G4:1.5 -:1", vel=.8)
    for i, c in enumerate(cS.split()):
        v = voiced(c, 53, 3); pi.at((34 + i) * B, above(29, chord(c)[0]), 4.8, .6); [pi.at((34 + i) * B + q, v[x], 1.4, .45) for q, x in ((1, 0), (1.5, 1), (2, 2), (3, 1), (4, 2))]; bd.hits((34 + i) * B, "x..o............", .25, .6)
    hold(pad, 36, " ".join(cS.split()[2:]), 53, .5, 3); hold(ch, 38, " ".join(cS.split()[4:]), 58, .45, 3)
    # up
    cU = "Db Eb F D7"
    low(42, cU, [[(q * .5, "r", .2) for q in range(10)], [(q * .25, "r", .2) for q in range(20)]], .8); hold(pad, 42, cU, 57, .7, 4); t.tune(hn, 42 * B, "Db4:1.5 Ab4:.5 F4:3 | Eb4:1.5 Bb4:.5 G4:3 | F4:1.5 C5:.5 A4:3 | F#4:1 A4 C5 D5 F#5", vel=.92)
    sn.hits(42 * B, "x...x...x...x...x...x.x.x.x.x.x.x.x.x.x.xxxxxxxxxxxxxxxxxxxxXxxxXxxxXXXXXXXXXXXX", .25, .85); groove(bd, 42, 4, ["X.........X.........", "X...X...X...X...X...", "X.X.X.X.X.X.X.X.X.X.", "XXXXXXXXXXXXXXXX...."], vel=.85); rs.at(46 * B - 2.71 / t.spb, 60, 1, .95)
    chorus(46, 2, 1, True); drums(46, 16, .85, (cn, ["X...........X......."]))
    c = shift_chords(cA2, 2)      # the first tune again, on top of everything
    t.tune(st, 54 * B, H, tr=14, vel=.98); t.tune(tp, 54 * B, H, tr=2, vel=.92); t.tune(hn, 54 * B, "C5:2.5 Ab4 G4:3 Eb4:2 F4:2.5 Ab4 F4:3 Db4:2 | F4:2.5 Ab4 Eb4:3 C4:2 Db4:2.5 F4 E4 G4", tr=2, vel=.95)
    low(54, c, [G1], .9); guitars(54, c, [PUSH, G1], .9, "-"); kit(54, 8, 1, True); roots(ti, 54, c, T5, .95); hold(ch, 54, c, 60, .72, 4); stab(bn, 54, c, 47, [[0, 1.5, 3], [0, 1.5, 3, 4]], .9, 3, .4)
    cT = "Gm Eb Cm Ab Db C7"
    low(62, cT, [G1], .9); guitars(62, cT, [PUSH, G1], .85, "-"); kit(62, 6, .93); hold(ch, 62, cT, 58, .6, 3); roots(ti, 62, cT, T5, .85); t.tune(st, 62 * B, "D5:3 Bb4:1 D5 G5:3 F5:1 Eb5 | Eb5:3 C5:1 Eb5 C5:3 Bb4:1 Ab4 | F5:3 Db5:1 F5 E5:2.5 Bb4", vel=.9); t.tune(hn, 62 * B, "G4:5 Eb4 | G4:5 Eb4 | F4:5 E4:4 -:1", vel=.8)
    t.arc = [(1, -.3), (5, -1.5), (13, -.8), (21, -1), (26.9, -.3), (27, .7), (34.9, .7), (35, -1), (42, -1), (43, -3), (46.9, 0), (47, 2), (62.9, 2), (63, .3), (69, -.5)]
    return t.finish()


def what_the_wall_was_for():
    """D minor, 144: the bosses. Somebody built that wall, and this is the reason. Three
    layers, one for each time it stops holding back. First horns and drums over a crawling
    bass; then the kit, guitars and trumpets; then a choir and a second tune nobody had heard."""
    t = Song(144, 4, 84, 62, "harmonic", 65, rev=2.3, dly=0)
    B = 4
    hn = t.stem("horns", HORNS, -4, .36, 0, 90, pan=.1)
    bn = t.stem("bones", BONES, -6, .27, 0, 60, pan=.2)
    tu = t.stem("tuba", TUBAS, -10, .22, 0, 36)
    st = t.stem("strings", STRMARC, -5, .32, 0, 160, pan=-.12)
    ri = t.stem("riff", STRSHORT, -7.5, .15, 0, 50, pan=.08)
    vc = t.stem("cello", CELLO1, -5, .42, 0, 60)
    tr = t.stem("trem", real.TREM, -13, .4, 0, 150)
    ti = t.stem("timpani", TIMP, -9.5, .24, 0, 45)
    bd = t.stem("bigdrum", BIGDRUM, -10.5, .2, 0, 34)
    fl = t.stem("floor", FLOOR, -11, .18, 0, 50, pan=-.2)
    br = t.stem("iron", BRAKE, -17, .3, 0, 400, pan=.35)
    go = t.stem("gong", GONG, -15, .4, 0, 60)
    cy = t.stem("clash", CLASH, -14, .28, 0, 500)
    rs = t.stem("rise", RISE, -14, .2, 0, 800)
    kk = t.stem("kick", KICK, -11, .04, 0, 38, heat=2, fx=squash(.4))
    sn = t.stem("snare", RIM, -7, .15, 0, 130, heat=2, fx=squash(.5))
    be = t.stem("bell", BELL, -17, .12, 0, 1500, pan=-.35, heat=2)
    tp = t.stem("trumpets", TRUMPETS, -6.5, .3, 0, 200, pan=.2, heat=2)
    gl = t.stem("guitar_l", GUITAR_L, -9, .06, 0, 80, pan=-.85, heat=2, fx=amp(10, 0))
    gr = t.stem("guitar_r", GUITAR_R, -9.5, .06, 0, 80, pan=.85, heat=2, fx=amp(8, 1))
    eb = t.stem("bassgtr", EBASS, -11.5, .02, 0, 36, heat=2, fx=growl(.45, 5))
    ch = t.stem("choir", CHOIR_A, -8, .5, 0, 180, heat=3)
    hv = t.stem("highstrings", VIOLINS, -5, .4, 0, 300, pan=-.2, heat=3)
    h3 = t.stem("shout", HIBRASS, -7.5, .3, 0, 130, pan=.25, heat=3)
    up = t.stem("runs", real.SPICC, -9.5, .22, 0, 280, pan=.3, heat=3)
    k2 = t.stem("kick2", KICK, -16, .04, 0, 38, heat=3)
    cn = t.stem("china", CHINA, -14.5, .16, 0, 800, pan=.3, heat=3)
    H = HOOKS["what_the_wall_was_for"][4]
    cA = "Dm A7 C G7 Bb A7 Bb A"
    D = "F5:4 E5:3 D5:1 | E5:4 D5:3 F5:1 | D5:2 F5 G5:3 Bb5:1 | Bb5:2 A5:1 G5 A5:4"          # what only the last stage knows
    C = "D5:3 A5:1 G5:3 F5:1 | E5:2 F5:1 G5 F5:2.5 E5:.5 D5:1 | Bb4:3 F5:1 Eb5:3 D5:1 | C#5:2 E5 D5:4"
    C_ = "D5:3 A5:1 Bb5:3 A5:1 | G5:2 A5:1 C6 A5:2.5 G5:.5 F5:1 | D5:3 G5:1 Bb5:3 G5:1 | E5:2 C#5 A4:4"
    cC, cC_ = "Dm Gm C Dm/F Bb Eb A7 Dm", "Dm Gm/Bb C F Gm Eb A7 A7"
    CRAWL = [[(q * .5, w, .3) for q, w in enumerate(("r", "r", 1, "r", 3, "r", 1, "r"))], [(q * .5, w, .3) for q, w in enumerate(("r", "r", 6, 5, "r", "r", 3, 1))]]
    EIGHT = [[(q * .5, w, .3) for q, w in enumerate(("r", "r", "5", "r", "3", "r", "5", "r"))], [(q * .5, w, .3) for q, w in enumerate(("r", "r", "8", "5", "r", "r", "3", "5"))]]
    CH = [[(0, "r", .4), (.75, "r", .2), (1, "r", .2), (1.5, "r", .4), (2.5, "r", .2), (2.75, "r", .2), (3, "r", .4), (3.5, "5", .4)], [(0, "r", 1.3), (1.5, "r", .4), (2, "r", .2), (2.5, "r", .2), (3, "3", .4), (3.5, "r", .2)]]
    PUSH = [[(0, "r", 1.4), (1.5, "r", 1.4), (3, "r", .9)], [(0, "r", 1.9), (2, "r", .9), (3, "r", .9)]]

    def low(bar, c, v, pats=EIGHT, home="-"): bassline(ri, bar, c, 38, pats, v, home); bassline(ri, bar, c, 26, pats, v * .75, home)

    def guitars(bar, c, v, pats=CH, home="-"):
        for g in (gl, gr): bassline(g, bar, c, 38, pats, v, home)
        bassline(eb, bar, c, 26, pats, v, home)

    def kit(bar, n, v, fast=False):
        drums(bar, n, v, (bd, ["X.....x.X.......", "X..x....X.....x.", "X.....x...X..x.."], ["X...X...X.X.X.XX"]), (fl, ["x.xxx.x.x.xxx.xx", "x.xxx.xxx.x.x.xx", "x..xx..xx..xx.xx"], ["X.xxX.xxXxxxXXXX"]), (br, ["....X.......X...", "....X.......X..x"]),
              (kk, ["X..x..x.X..x....", "X.....xxX.x...x.", "X..x..x...x.X..."] if not fast else ["X.x.X.x.X.x.X.x.", "X.xxX.x.X.xxX.x."], ["X.x.X.x.X.X.X.X."]), (sn, ["....X..o.o..X...", "....X.o..o..X..o", "....X..oo...X.o."], ["....X.xxX.xxXXXX", "X..X..X.XxXxXXXX"]), (be, ["X...x...X...x...", "X...x.x.X...x..."]), (k2, ["......xx......xx", "..xx......xx...."] if not fast else ["xxxxxxxxxxxxxxxx"]), (cn, ["X.......X......."]))
        cy.at(bar * B, 60, 1, v)
    T4 = ["X.....x.X.......", "X...x...X.x.x.x."]
    # it opens an eye
    go.at(0, 60, 1, .9); low(0, "Dm Dm Dm Dm", .9, CRAWL, "Dm"); kit(0, 4, .85); roots(ti, 0, "Dm Dm Dm Dm", T4, .9); guitars(0, "Dm Dm Dm Dm", .85, CH)
    [s.at(q, m, d, .95) for q, c, d in ((0, "Dm", 1), (8, "Eb", 1), (12, "A", .4), (13.5, "A", .4), (15, "A", .8)) for s, lo in ((bn, 45), (hn, 57), (h3, 62)) for m in voiced(c, lo, 3)]
    t.tune(hn, 4 * B, H, tr=-12, vel=.92); t.tune(bn, 4 * B, H, tr=-12, vel=.85); low(4, cA, .8); guitars(4, cA, .75); kit(4, 8, .82); roots(ti, 4, cA, T4, .8); t.tune(hv, 4 * B, D, vel=.85); hold(ch, 4, cA, 57, .65, 4)
    t.tune(tp, 4 * B, "-:4 -:2 A4:.5 Bb4 C#5 E5 | -:4 -:2 G4:.5 Ab4 B4 D5 | -:4 -:2 E5:.5 G5 E5 C#5 | -:4 -:1 A4:.5 C#5 E5:1 A5", vel=.85)
    cA2 = "Dm/F C#dim7 C/E Bdim7 Gm A7/C# Bb A7"
    t.tune(hn, 12 * B, H, vel=.95); t.tune(st, 12 * B, H, vel=.9); t.tune(bn, 12 * B, "D3:4 E3:2 G3 | C3:4 D3:2 F3 | G3:3 Bb3:1 C#4:2 A3 | Bb3:2 D4 C#4:4", vel=.85); low(12, cA2, .88); guitars(12, cA2, .85); kit(12, 8, .9); roots(ti, 12, cA2, T4, .85)
    t.tune(tp, 12 * B, H, tr=0, vel=.8); t.tune(hv, 12 * B, D, tr=0, vel=.95); hold(ch, 12, cA2, 57, .7, 4)
    # the Road, from the other end
    cB = "Dm7 G Fm7 Bb G#m7 C# Bb A7"
    RD = "D3:1.5 A3:.5 C4:1.5 G3:4.5 | F3:1.5 C4:.5 Eb4:1.5 Bb3:4.5 | Ab3:1.5 Eb4:.5 Gb4:1.5 Db4:4.5 | D4:1.5 Bb3:.5 F4:2 E4:2 C#4"
    t.tune(bn, 20 * B, RD, vel=.95); t.tune(tu, 20 * B, RD, tr=-12, vel=.9); t.tune(hn, 20 * B, RD, vel=.9); low(20, cB, .85); guitars(20, cB, .85, PUSH); kit(20, 8, .9); roots(ti, 20, cB, T4, .85)
    t.tune(st, 21 * B, "B4:.5 D5 G5:3 | -:4 | D5:.5 F5 Bb5:3 | -:4 | F5:.5 Ab5 Db6:3 | -:4 | C#5:.5 E5 A5:3", vel=.9); hold(ch, 20, cB, 57, .7, 4); whirl(up, 20, cB, 65, [0, 1, 2, 3, 2, 1, 2, 1], .25, .65)

    def big(bar, k, v, fast=False):
        for b, a, c in ((bar, C, cC), (bar + 8, C_, cC_)):
            c = shift_chords(c, k) if k else c
            t.tune(st, b * B, a, tr=k, vel=v); t.tune(hn, b * B, a, tr=k - 12, vel=v * .95); t.tune(tp, b * B, a, tr=k - (0 if fast else 12), vel=v * .85); t.tune(ch, b * B, a, tr=k, vel=.85)
            low(b, c, v * .82); guitars(b, c, v * .88, PUSH); kit(b, 8, v, fast); cy.at((b + 4) * B, 60, 1, v); roots(ti, b, c, T4, v); stab(bn, b, c, 46, [[0, 1.5, 3], [0, 2, 3]], v * .9, 3, .5); hold(ch, b, c, 55, .55, 3)
            whirl(up, b, c, 67, [0, 1, 2, 3, 2, 1, 0, 2, 3, 4, 3, 2, 1, 2, 3, 1], .25, .6); stab(h3, b, c, 60, [[.5, 1, 2.5], [1.5, 2, 3.5]], v * .75, 3)
            t.tune(hv, b * B, a, tr=k + 12, vel=.7 * v)
    big(28, 0, .93)
    # it stops. so do you. something older than either of you is singing
    cS = "Dm Dm Eb Eb Cm Cm D D7 Gm Gm E7 A"
    go.at(44 * B, 60, 1, .8); t.tune(vc, 44 * B, "A3:3 Bb3:1 A3:4 | G3:3 Bb3:1 Eb4:4 | D4:3 C4:1 G3:4 | F#3:3 A3:1 C4:4 | Bb3:2 D4 G3:4 | G#3:2 B3 A3 C#4", vel=.95); hold(tr, 44, cS, 57, .42, 3)
    bassline(tu, 44, cS, 26, [[(0, "r", 3.8)]], .65); bd.hits(44 * B, "x..o............" * 12, .25, .65); t.tune(ch, 48 * B, "C5:4 D5 | A4:4 F#5 | D5:4 Bb4 | B4 A4", vel=.7); br.hits(44 * B, "............x..................." * 6, .25, .5)
    cU = "Bb C D E7"
    low(56, cU, .8, [[(q * .5, "r", .2) for q in range(8)], [(q * .25, "r", .2) for q in range(16)]]); hold(tr, 56, cU, 58, .6, 4); t.tune(hn, 56 * B, "Bb3:1.5 F4:.5 D4:2 | C4:1.5 G4:.5 E4:2 | D4:1.5 A4:.5 F#4:2 | E4:1 G#4 B4 D5", vel=.95); t.tune(tp, 58 * B, "A4:1 D5 F#5 A5 | G#5:1 B5 G#5 E5", vel=.85)
    fl.hits(56 * B, "X...X...X...X...X.X.X.X.X.X.X.X.xxxxxxxxxxxxxxxxXXXXXXXXXXXXXXXX", .25, .9); groove(bd, 56, 4, ["X.......X.......", "X...X...X...X...", "X.X.X.X.X.X.X.X.", "XXXXXXXXXXXX...."], vel=.9); sn.hits(58 * B, "x.x.x.x.x.x.x.x.xxxxxxxxXXXXXXXX", .25, .9); rs.at(60 * B - 2.71 / t.spb, 60, 1, .95)
    go.at(60 * B, 60, 1, .9); big(60, 2, 1, True)
    # and then it says its name once more, all the way down
    low(76, cA, .92); guitars(76, cA, .9); kit(76, 8, .95); roots(ti, 76, cA, T4, .9); t.tune(hn, 76 * B, H, vel=1); t.tune(bn, 76 * B, H, tr=-12, vel=1); t.tune(st, 76 * B, H, tr=0, vel=.9); t.tune(tp, 76 * B, H, tr=0, vel=.85); t.tune(hv, 76 * B, D, vel=1); hold(ch, 76, cA, 57, .75, 4)
    t.arc = [(1, 0), (5, -1.5), (13, -.8), (21, -1), (28.9, -.3), (29, .7), (44.9, .7), (45, -1.5), (56, -1.5), (57, -3), (60.9, 0), (61, 2), (76.9, 2), (77, .3), (85, -.3)]
    return t.finish()


# ================================================================== THE ROAD
def picked(s, bar, names, lo, pat, step=.5, vel=.6, n=4, ring=1.0, beats=None):
    """Broken chords; pat holds chord tones counted up from `lo`, None = rest."""
    d = beats or s.t.bpb
    for i, c in enumerate(names.split()):
        v = voiced(c, lo, n); x = v + [m + 12 for m in v]
        p = pat[i % len(pat)] if isinstance(pat[0], (list, tuple)) else pat
        for q, k in enumerate(p):
            if k is not None and q * step < d: s.at(bar * s.t.bpb + i * d + q * step, x[k], min(ring, d - q * step), vel * (1.15 if q == 0 else s.t.rng.uniform(.8, 1)))


def past_the_last_lantern():
    """D, 92. The theme of the whole land: the lamp behind you, the Road ahead. A horn alone,
    then a company; a shadow falls across it; it arrives a tone higher, two thirds in."""
    t = Song(92, 4, 56, 62, "mixo", 51, rev=2.6, dly=0)
    B = 4
    hs = t.stem("horn", marcato(_st(B_ + "F Horn/stac", .9), real.HORN, .3, .3), -4, .42, 0, 90, pan=.1)
    hn = t.stem("horns", HORNS, -7, .4, 0, 90, pan=.2)
    fi = t.stem("fiddle", FIDDLE, -6, .32, 0, 180, pan=-.2)
    vi = t.stem("violins", VIOLINS, -6, .38, 0, 180, pan=-.12)
    st = t.stem("strings", real.SLOWSTR, -12, .42, 0, 120)
    ce = t.stem("celli", real.CELLI, -10, .3, 0, 50, pan=.15)
    sp = t.stem("spicc", real.SPICC, -13, .22, 0, 70, pan=.2)
    ha = t.stem("harp", real.HARP, -9, .32, 0, 70, pan=-.3)
    fl = t.stem("flute", FLUTE, -9, .42, 0, 250, pan=.25)
    bs = t.stem("bassoon", BASSOON, -9, .38, 0, 70, pan=.2)
    tp = t.stem("trumpets", TRUMPETS, -8.5, .4, 0, 180, pan=.15)
    lb = t.stem("lowbrass", LOWBRASS, -14, .35, 0, 50)
    fr = t.stem("frame", real.FRAME, -14, .22, 0, 50)
    ti = t.stem("timpani", TIMP, -15, .3, 0, 45)
    tb = t.stem("tamb", TAMB, -25, .2, 0, 2500, pan=.35)
    cy = t.stem("clash", CLASH, -18, .35, 0, 400)
    rs = t.stem("rise", RISE, -20, .3, 0, 800)
    A = HOOKS["past_the_last_lantern"][4]
    cA = "D5 C G/B A5 D5 C Bb D"
    BT = "B4:1.5 C#5:.5 D5:1 F#5 E5:3 B4:.5 C#5 | D5:1.5 E5:.5 F#5:1 A5 G5:2.5 F#5:.5 E5 D5 | C5:1.5 D5:.5 E5:1 G5 F5:3 E5:.5 D5 | E5:1.5 D5:.5 B4:1 E5 A5:2.5 G5:.5 E5 F#5"
    cB = "Bm E/G# D/F# G C F/A Asus A7"
    WALK = [[(0, "r", .9), (1, "5", .9), (2, "8", .9), (3, "5", .9)], [(0, "r", 1.4), (1.5, "5", .4), (2, "8", .9), (3, "3", .9)]]
    HP = [[0, 1, 2, 3, 2, 1, 2, 1], [0, 2, 1, 3, 4, 3, 2, 1]]
    FR = ["X.....o.x...o...", "X...o...x..o....", "X.....o.x.o.o...", "X..o..o.x...o.o."]
    # the lamp goes out of sight
    picked(ha, 0, "D5 D5 C/D D5", 50, HP, .5, .6, 4); bassline(ce, 2, "D5 D5", 38, WALK, .5)
    t.tune(hs, 4 * B, A, vel=.85)
    picked(ha, 4, cA, 50, HP, .5, .55); bassline(ce, 4, cA, 38, WALK, .55); groove(fr, 8, 4, FR, vel=.5)
    t.tune(fl, 7 * B, "-:1 D5:.5 E5 F#5:1 E5:.5 D5", vel=.55)
    # company
    t.tune(vi, 12 * B, BT, vel=.8); t.tune(fi, 16 * B, " | ".join(BT.split(" | ")[2:]), vel=.7)
    hold(st, 12, cB, 55, .5, 4); picked(ha, 12, cB, 50, HP, .5, .5); bassline(ce, 12, cB, 38, WALK, .65); groove(fr, 12, 8, FR, vel=.65)
    t.tune(hs, 12 * B, "-:4 G#4:1.5 B4:.5 A4:1 G#4 | F#4:2 D4 B3:2.5 -:1.5 | G4:3 E4:1 A4:2 C5 | D5:3 A4:1 C#5:4", vel=.55)
    # the tune again, with the band under it and a second tune against it
    t.tune(vi, 20 * B, A, vel=.85); t.tune(hn, 20 * B, A, tr=0, vel=.7)
    t.tune(fi, 20 * B, "F#5:2.5 E5:.5 D5:1 E5:3 -:1 | D5:2 G5 E5:2.5 -:.5 C#5:.5 D5 | F#5:2.5 A5:.5 G5:1 E5:2 G5 | D5:1.5 F5:.5 Bb5:2 A5:2.5 F#5:.5 E5 D5", vel=.65)
    hold(st, 20, cA, 55, .5, 4); picked(ha, 20, cA, 50, HP, .5, .5); bassline(ce, 20, cA, 38, WALK, .75)
    groove(fr, 20, 8, FR, vel=.8); groove(tb, 20, 8, ["....x.......x...", "....x.......x.o."], vel=.6)
    for i, c in enumerate(cA.split()): picked(sp, 20 + i, c, 50, [0, 0, 2, 0, 1, 0, 2, 1], .5, .6, 3, .3)
    cy.at(20 * B, 60, 1, .5)
    # something off the road: the same four notes, answered wrong
    cS = "Dm Dm/F Bb7 Ab/C Gm Eb/G C#dim7 A7"
    t.tune(bs, 28 * B, "D3:1.5 A3:.5 C4:1.5 Ab3:3 -:1.5 | F3:1.5 C4:.5 Eb4:1.5 C4:3 -:1.5 | G3:1.5 D4:.5 F4:1.5 Eb4:3 -:1.5 | Bb3:1.5 A3:.5 G3:1 E3:1 A3:3 -:1", vel=.8)
    t.tune(fl, 28 * B, "-:5.5 F5:.5 Ab5 F5 D5:1 | -:5.5 Eb5:.5 Ab5 G5 Eb5:1 | -:5.5 G5:.5 Bb5 G5 Eb5:1 | -:4 C#5:1 E5 G5:2", vel=.6)
    hold(st, 28, cS, 53, .42, 4); [ce.at((28 + i) * B, above(38, chord(c)[0]), 3.9, .6) for i, c in enumerate(cS.split())]
    groove(fr, 28, 8, ["x.......o.......", "x.....o.o......."], vel=.5); hold(lb, 32, "Gm Eb/G C#dim7 A7", 43, .45, 3)
    # gathering
    cG = "Em F#m G A"
    t.tune(hs, 36 * B, "E4:1.5 B4:.5 D5:1.5 A4:.5 | F#4:1.5 C#5:.5 E5:2 | G4:1.5 D5:.5 F#5:1.5 B4:.5 | E5:1.5 F#5:.5 G5:1 A5", vel=.8)
    hold(st, 36, cG, 55, .65, 4); bassline(ce, 36, cG, 38, WALK, .75); picked(sp, 36, cG, 50, [0, 0, 2, 0, 1, 0, 2, 1, 3, 0, 2, 0, 1, 0, 2, 1], .25, .55, 3, .2)
    groove(fr, 36, 4, FR, vel=.85, fill=["X.x.X.x.XxXxXXXX"], every=4); ti.hits(36 * B, "x.......x.......x.......x...x...x...x...x...x...x.x.x.x.xxxxxxxx", .25, .75, 45); rs.at(40 * B - 2.71 / t.spb, 60, 1, .8)
    # the far side of the hill, a tone higher
    cE = "E5 D A/C# B5 E5 D C D Am/C D"
    AE = " | ".join(A.split(" | ")[:3]) + " | F5:2.5 E5:.5 D5 F5 G5:2.5 F5:.5 E5 F5"
    t.tune(vi, 40 * B, AE, tr=2, vel=.95); t.tune(tp, 40 * B, AE, tr=2, vel=.75); t.tune(hn, 40 * B, AE, tr=-10, vel=.85)
    t.tune(vi, 48 * B, "C6:3 B5:.5 A5 A5:1.5 F#5:.5 A5:2", vel=.95); t.tune(tp, 48 * B, "C5:3 B4:.5 A4 A4:1.5 F#4:.5 A4:2", vel=.75); t.tune(hn, 48 * B, "E4:2 C5 D5:3 A4:1", vel=.85)
    t.tune(fi, 40 * B, "G#5:2.5 F#5:.5 E5:1 F#5:3 -:1 | E5:2 A5 F#5:2.5 -:.5 D#5:.5 E5 | G#5:2.5 B5:.5 A5:1 F#5:2 A5 | G5:1.5 E5:.5 C5:2 A4:1 D5 F#5 A5", vel=.7)
    hold(st, 40, cE, 57, .65, 4); hold(lb, 40, cE, 45, .7, 3); bassline(ce, 40, cE, 40, WALK, .9); picked(ha, 40, cE, 52, HP, .5, .6)
    picked(sp, 40, cE, 52, [0, 0, 2, 0, 1, 0, 2, 1, 3, 0, 2, 0, 1, 0, 2, 1], .25, .55, 3, .2)
    groove(fr, 40, 10, FR, vel=1); groove(tb, 40, 10, ["..o.x.o...o.x.o.", "..o.x.o...o.x.oo"], vel=.7)
    for i, c in enumerate(cE.split()): ti.hits((40 + i) * B, ["X.......x...x...", "X...........x.x."][i % 2], .25, .8, above(40, chord(c)[0]))
    for b in (40, 44, 48): cy.at(b * B, 60, 1, .8 if b == 40 else .55)
    # alone again, further on; the last note leans home
    t.tune(hs, 50 * B, "D4:1.5 A4:.5 C5:1.5 G4:4.5 | -:8 | D4:1.5 A4:.5 C5:1.5 E4:3 -:1.5", vel=.7)
    picked(ha, 50, "D5 C/D G/B Gm/Bb D5 A7", 50, HP, .5, .5); hold(st, 50, "D5 C/D G/B Gm/Bb D5 A7", 55, .4, 4); t.tune(fl, 52 * B, "-:1 D5:.5 G5 B5:2 Bb5:3 A5:.5 G5", vel=.55); bassline(ce, 50, "D5 C/D G/B Gm/Bb D5 A7", 38, WALK, .5)
    t.arc = [(1, -3), (5, -2), (13, -1.5), (21, 0), (28.9, 0), (29, -3), (36, -3), (41, 1.5), (50.9, 1.5), (51.5, -2), (57, -3)]
    return t.finish()


def here_be_teeth():
    """C minor, 118, four beats and then three. Two knocks and a creep on the bassoon; everybody
    stops to listen. Halfway through, something does knock back."""
    t = Song(118, 7, 36, 48, "aeolian", 52, rev=1.4, dly=0)
    B = 7
    bn = t.stem("bassoon", BASSOON, -3.5, .22, 0, 60, pan=.12)
    cl = t.stem("clarinet", CLAR, -5, .25, 0, 120, pan=-.25)
    fl = t.stem("flute", FLUTE, -6.5, .28, 0, 250, pan=.25)
    ob = t.stem("oboe", OBOE, -7, .25, 0, 200, pan=-.1)
    pz = t.stem("pizz", real.PIZZ, -8, .2, 0, 60, pan=-.15)
    db = t.stem("bass", real.BASSPIZZ, -9, .14, 0, 38)
    xy = t.stem("xylo", XYLO, -13, .25, 0, 300, pan=.35)
    ma = t.stem("marimba", real.MARIMBA, -10, .2, 0, 80, pan=-.35)
    tr = t.stem("trem", real.TREM, -12, .35, 0, 150)
    tu = t.stem("tuba", TUBAS, -11, .2, 0, 38, pan=.2)
    hn = t.stem("horns", HORNS, -10, .3, 0, 90)
    ll = t.stem("loglo", LOGLO, -13, .2, 0, 80, pan=-.4)
    lh = t.stem("loghi", LOGHI, -16, .2, 0, 200, pan=.4)
    bd = t.stem("bigdrum", BIGDRUM, -13, .25, 0, 38)
    tb = t.stem("tamb", TAMB, -24, .15, 0, 2500, pan=.3)
    H = HOOKS["here_be_teeth"][4]
    cH = "Cm Cm/Eb Ab7 G7"
    KN = [[(0, "r", .4), (1, "r", .4), (2.5, "5", .4), (4, "r", .4), (5.5, "5,", .4)], [(0, "r", .4), (1, "r", .4), (3, "5", .4), (4.5, "3", .4), (6, "r", .4)]]

    def knocks(bar, c, v=.7):
        bassline(db, bar, c, 36, KN, v)
        for i, n_ in enumerate(c.split()):
            for a in ((.5, 1.5, 3.5, 5, 6.5) if i % 2 == 0 else (1.5, 2.5, 5, 5.5)):
                for m in voiced(n_, 57, 3)[1:]: pz.at((bar + i) * B + a, m, .4, v * .8)
    t.tune(bn, 0, H, vel=.9); bassline(db, 0, cH, 36, KN, .6)
    groove(ll, 0, 4, ["X.X...........", "x.x.....o....."], .5, .7)
    t.tune(cl, 4 * B, H, tr=12, vel=.85); knocks(4, cH)
    t.tune(bn, 4 * B, "-:4 G2:.5 G#2 A2 B2 C3:1 | -:3 Eb3:1 D3:.5 C#3 C3:1 B2:1 | -:4 Ab2:.5 C3 Eb3 F#3 -:1 | G2:1 B2:.5 D3 F3 Ab3 G3:1 -:3", vel=.75)
    groove(ll, 4, 4, ["X.X..o.x...o..", "x.x...ox.o...."], .5, .7); groove(lh, 4, 4, [".....x....x.x.", "...x.....x..o."], .5, .7)
    # a brighter face: flute and oboe, in E flat, with the wrong fourth
    cB = "Ebmaj7 F/Eb Cm7 D/C Bbm Gb C7 Fm"
    t.tune(fl, 8 * B, "Bb4:.5 Eb5 G5:1 A5:.5 G5 F5 Eb5 -:.5 D5:.5 Eb5 C5:1 Bb4:.5 | C5:.5 F5 A5:1 Bb5:.5 A5 G5 F5 -:.5 E5:.5 F5 C5:1.5 | "
                      "Eb5:.5 G5 Bb5:1 C6:.5 Bb5 G5 Eb5 -:.5 F#5:.5 A5 C6:1 A5:.5 | F#5:1 -:.5 D5:.5 F#5 A5 C6 Eb6 D6:1 -:2", vel=.8)
    t.tune(ob, 12 * B, "F5:.5 Db5 Bb4:1 C5:.5 Db5 F5 E5 -:.5 F5:.5 Bb5 F5:1 Db5:.5 | Gb5:.5 Db5 Bb4:1 C5:.5 Db5 Gb5 F5 -:.5 Gb5:.5 Bb5 Gb5:1.5 | "
                       "E5:.5 C5 G4:1 Bb4:.5 C5 E5 F5 -:.5 G5:.5 E5 C5:1 Bb4:.5 | Ab4:1 -:.5 C5:.5 F5 Ab5 G5 F5 B4:1 -:2", vel=.8)
    t.tune(bn, 12 * B, "-:2 Bb2:.5 -:.5 Db3 -:.5 F3:1 E3:.5 Eb3 Db3:1 | -:2 Gb2:.5 -:.5 Bb2 -:.5 Db3:1 C3:.5 B2 Bb2:1 | -:2 C3:.5 -:.5 E3 -:.5 G3:1 F#3:.5 F3 E3:1 | F3:.5 E3 Eb3 D3 C3:1 Ab2 G2:1 -:2", vel=.75)
    knocks(8, cB, .7); picked(ma, 8, cB, 60, [0, None, 1, 2, None, 1, 3, 2, 0, None, 1, None, 2, 1], .5, .6, 3, .5); groove(tb, 8, 8, ["..x...x...x...", "..x..xx...x.x."], .5, .6)
    groove(ll, 8, 8, ["X.....x...X...", "x...o.x...x.o."], .5, .6)
    # the tune in the whole troupe
    t.tune(cl, 16 * B, H, tr=12, vel=.9); t.tune(bn, 16 * B, H, vel=.9); t.tune(fl, 16 * B, H, tr=24, vel=.6); t.tune(xy, 16 * B, H, tr=24, vel=.7)
    knocks(16, cH, .85); groove(ll, 16, 4, ["X.X..o.x...o..", "X.X...ox.o.x.."], .5, .85); groove(lh, 16, 4, [".....x....x.x.", "...x.....x..o."], .5, .8)
    t.tune(hn, 16 * B, "-:7 | -:4 G3:3 | -:7 | -:4 -:3", vel=.7); stab(tu, 16, "Cm Cm Ab7 G7", 36, [[0, 1], [0, 1, 4], [0, 1], [0]], .8, 1, .4)
    # nobody moves. two knocks, from somewhere else
    bd.at(20 * B + 2, 60, 1, .75); bd.at(20 * B + 3, 60, 1, .75)
    hold(tr, 21, "C#dim7 Cm F#dim7", 60, .38, 3); t.tune(tu, 21 * B, "C2:4 Db2:3 | C2:4 Gb2:3 | F2:4 G2:1 -:2", vel=.6)
    bd.at(21 * B + 4, 60, 1, .7); bd.at(21 * B + 5, 60, 1, .7); bd.at(22 * B + 4, 60, 1, .8); bd.at(22 * B + 5, 60, 1, .8)
    t.tune(bn, 22 * B, "-:5 C3:.5 Db3 -:1 | -:3 C3:.5 Db3 Eb3 F#3 G3 Ab3 B3:.5 -:.5", vel=.6)
    groove(ll, 21, 3, ["o.o.o.o.o.o.o."], .5, .5)
    # run
    cR = "Cm Db Cm Db Ebm Ebm Gb G"
    for i, c in enumerate(cR.split()):
        b = (24 + i * .5) * B; v = voiced(c, 48, 3)
        for q in range(14): (cl if q % 2 else bn).at(b + q * .25, [v[0], v[1], v[2], v[1] + 12, v[2], v[0] + 12, v[1]][q % 7] + (12 if q % 2 else 0), .22, .75)
        for a in (0, 1, 2): db.at(b + a, above(36, chord(c)[0]), .4, .8); [pz.at(b + a + .5, m, .3, .75) for m in voiced(c, 60, 3)]
        ll.hits(b, "XoxoXoxoXoxoxx", .25, .75); lh.hits(b, "..x...x..x..x.", .25, .7)
    t.tune(fl, 24 * B, "C6:1.5 G5:.5 Ab5:1 F5:.5 Db6:2 C6:.5 Ab5:1 | G5:1.5 Eb5:.5 Ab5:1 F5:.5 G#5:1.5 F5:.5 Db5:1.5 | Eb6:1.5 Bb5:.5 Gb5:1 F5:.5 Gb5:1.5 Bb5:.5 Eb6:1.5 | Db6:1.5 Bb5:.5 Gb5:1.5 B5:.5 D6 F6 D6 B5 G5 F5", vel=.75)
    stab(hn, 27, "Gb", 54, [[0, 1.5, 3.5, 5, 6]], .8, 3, .3)
    # laughing about it, a semitone too high, and creeping off
    t.tune(cl, 28 * B, H, tr=13, vel=.9); t.tune(bn, 28 * B, H, tr=1, vel=.85); t.tune(xy, 28 * B, H, tr=25, vel=.65); t.tune(ob, 28 * B, H, tr=13, vel=.6)
    cD = shift_chords(cH, 1); knocks(28, cD, .85); groove(ll, 28, 4, ["X.X..o.x...o..", "X.X...ox.o.x.."], .5, .85); groove(tb, 28, 4, ["..x...x...x..."], .5, .6)
    t.tune(bn, 32 * B, "Db3:.5 -:.5 Db3 E3 -:.5 G3 Ab3:1 -:3 | C3:.5 -:.5 C3 Eb3 -:.5 F#3 G3:1 -:3 | -:4 G2:.5 -:.5 G2 -:1.5 | -:4 G2:.5 G#2 A2 Bb2 B2:1", vel=.75)
    t.tune(cl, 32 * B, "-:4 E4:.5 Eb4 D4 Db4 C4:1 | -:4 D4:.5 Db4 C4 B3 Bb3:1 | -:7 | -:7", vel=.7); bassline(db, 32, "Db Cm G G7", 36, KN, .6); groove(ll, 32, 4, ["X.X...........", "x.x.....o.o..."], .5, .6)
    t.arc = [(1, -2), (5, -1), (17, 1), (20.9, 1), (21, -2), (24.9, -1), (25, 1.5), (32.9, 1.5), (33, -2), (37, -3)]
    return t.finish()


def fireflies_and_bad_ideas():
    """E major, 144, a waltz in fives whose cadences land next door. Follow the lights.
    They were never lanterns."""
    t = Song(144, 3, 99, 64, "ionian", 53, rev=2.6, dly=0)
    B = 3
    ch = t.stem("chimes", real.CHIME, -8, .4, 0, 250, pan=.3)
    gk = t.stem("glock", real.GLOCK, -13, .4, 0, 400, pan=-.3)
    fl = t.stem("flute", FLUTE, -4.5, .35, 0, 230, pan=.1)
    cl = t.stem("clarinet", CLAR, -6.5, .33, 0, 120, pan=-.25)
    vi = t.stem("violins", VIOLINS, -7, .4, 0, 180)
    ha = t.stem("harp", real.HARP, -8, .35, 0, 70, pan=-.2)
    pz = t.stem("pizz", real.PIZZ, -10.5, .28, 0, 70, pan=.2)
    ce = t.stem("cello", CELLO1, -7, .35, 0, 60, pan=.15)
    db = t.stem("bass", real.BASSPIZZ, -11, .2, 0, 38)
    st = t.stem("strings", real.SLOWSTR, -13, .45, 0, 140)
    tr = t.stem("trem", real.TREM, -14, .45, 0, 200)
    cu = t.stem("voices", CHOIR_U, -16, .55, 0, 180)
    bt = t.stem("drum", BIGDRUM, -16, .3, 0, 38)
    P1, P2 = HOOKS["fireflies_and_bad_ideas"][4].split(" | ")
    c1, c2 = "E F#7 D6 E Am/C", "E G#m C#m G#7 C"

    def waltz(bar, c, v=.6, low=True):
        for i, n_ in enumerate(c.split()):
            b = (bar + i) * B; x = voiced(n_, 55, 3); bass = above(38, chord(n_)[0])
            if low: db.at(b, bass if i % 2 == 0 else bass, .9, v)
            for a in (1, 2): [pz.at(b + a, m, .5, v * .8) for m in x]
            y = voiced(n_, 52, 4); [ha.at(b + q * .5, (y + [y[1] + 12, y[2] + 12])[k], min(1.5, 3 - q * .5), v * (.9 if q == 0 else .7)) for q, k in enumerate(((0, 1, 2, 3, 4, 3), (0, 2, 3, 5, 3, 2))[i % 2])]
    picked(ha, 0, "E C E C", 52, [[0, 1, 2, 3, 4, 3]], .5, .55); t.tune(ch, 0, "-:2 B5:1 G5:3 -:2 B5:1 G5:2 F#5:1", vel=.6)
    t.tune(fl, 4 * B, P1 + " | " + P2, vel=.85); waltz(4, c1 + " " + c2)
    t.tune(fl, 14 * B, P1 + " | " + P2, vel=.85); waltz(14, c1 + " " + c2, .7); t.tune(gk, 14 * B, P1, tr=12, vel=.5)
    t.tune(cl, 14 * B, "G#4:2 F#4:1 A#4:1.5 G#4:.5 F#4:1 F#4:2 D4:1 G#4:1.5 B4 A4:1 E4 C4 | B4:2 G#4:1 D#4:1.5 E4:.5 F#4:1 G#4:2 E4:1 C4:1.5 D#4 E4:1 G4 C5", vel=.65)
    hold(st, 14, c1 + " " + c2, 57, .45, 3)
    # deeper in: three phrases, each lit by a different lamp
    cB = "C#m B/D# E A F  Dm C/E F Bb Gb  Ebm Db/F Gb B B7"
    t.tune(vi, 24 * B, "G#4:1.5 C#5:.5 E5:1 F#5:1.5 D#5:.5 B4:1 G#5:2 E5:1 C#5:1.5 B4:.5 A4:1 C5:3 | A4:1.5 D5:.5 F5:1 G5:1.5 E5:.5 C5:1 A5:2 F5:1 D5:1.5 C5:.5 Bb4:1 Db5:3 | "
                      "Bb4:1.5 Eb5:.5 Gb5:1 Ab5:1.5 F5:.5 Db5:1 Bb5:2 Gb5:1 F#5:1.5 E5:.5 D#5:1 A4:1.5 B4:.5 D#5:1", vel=.8)
    waltz(24, cB, .65); t.tune(ce, 29 * B, "D3:3 C3:2 E3:1 F3:3 Bb2:2 D3:1 Gb3:3 | Eb3:3 Db3:2 F3:1 Gb3:3 B2:2 F#3:1 A3:3", vel=.65); hold(st, 29, " ".join(cB.split()[5:]), 57, .4, 3)
    t.tune(ch, 24 * B, "-:12 A5:.5 C6 F6:2 | -:12 Bb5:.5 Db6 Gb6:2 | -:12 -:3", vel=.5)
    # the lights stop. they turn round. the waltz goes on without its first beat
    cW = "Em Em C#dim7 Em Cm  Cm Cm Adim7 Cm Abm  Abm Abm Fdim7 E B7"
    cW = cW.replace("Adim7", "A" + "dim7")
    t.tune(ch, 39 * B, "B4:1 E5:.5 D#5 G5:1 F#5:1.5 E5:.5 C5:1 -:6 | -:3 G4:1 C5:.5 B4 Eb5:1 D5:1.5 C5:.5 Ab4:1 -:6 | -:3 Eb4:1 Ab4:.5 G4 B4:1 Bb4:1.5 Ab4:.5 F4:1 -:6", vel=.7)
    hold(tr, 39, cW, 64, .4, 3); hold(cu, 41, " ".join(cW.split()[2:]), 60, .5, 3)
    t.tune(ce, 39 * B, "-:3 E2:3 A#2:3 E2:3 C2:3 | C2:6 Gb2:3 C2:3 Ab2:3 | Ab2:6 D3:3 E3:3 B2:3", vel=.75)
    for i, n_ in enumerate(cW.split()): [pz.at((39 + i) * B + a, m, .5, .45) for a in (1, 2) for m in voiced(n_, 55, 2)]
    bt.hits(39 * B, "x.....x.....x.....x.....x.....x.....x.....x.....x...x.x...x.x...x.x...xxxxxxxxxxxx"[:90], .5, .55)
    # so you run, laughing, a third higher
    k = 3; cL = shift_chords(c1 + " " + c2, k)
    for b, v in ((54, .9), (64, .95)):
        t.tune(vi, b * B, P1 + " | " + P2, tr=k, vel=v); t.tune(fl, b * B, P1 + " | " + P2, tr=k + (12 if b == 64 else 0), vel=.75); waltz(b, cL, .85); hold(st, b, cL, 57, .55, 4)
        bt.hits(b * B, "x....." * 10, .5, .6)
    t.tune(cl, 54 * B, "B4:.5 D5 G5 D5 B4 G4 A4 C#5 E5 C#5 A4 G4 F4 A4 D5 A4 F4 D4 G4 B4 D5 F#5 D5 B4 C5 Eb5 G5 Eb5 C5 G4 | B4 D5 G5 D5 B4 G4 F#4 B4 D5 B4 F#4 D4 E4 G4 B4 G4 E4 B3 D#4 F#4 A4 F#4 D#4 A4 G4 Bb4 Eb5 G5 Eb5 Bb4", vel=.6)
    t.tune(ce, 64 * B, "G3:2 D3:1 A3:2 E3:1 F3:2 A3:1 G3:2 F#3:1 Eb3:3 | G3:2 D4:1 B3:2 F#3:1 E3:2 G3:1 B2:2 D#3:1 Eb3:2 F3:1", vel=.75); t.tune(gk, 64 * B, P1, tr=k + 12, vel=.55)
    # one more lamp, a long way off
    cZ = "Ab Gm Fm Eb Dm7 C#m B/D# E A F  E C E C E C E C Am B7 E C E C B7"
    waltz(74, " ".join(cZ.split()[:10]), .55); t.tune(cl, 74 * B, "C5:1.5 Ab4:.5 Eb4:1 D4:1.5 G4:.5 Bb4:1 Ab4:2 F4:1 G4:1.5 Eb4:.5 Bb3:1 C4:1.5 F4:.5 A4:1 | G#4:1.5 C#5:.5 E5:1 F#5:1.5 D#5:.5 B4:1 G#4:3 C#5:1.5 B4:.5 A4:1 C5:3", vel=.75)
    hold(st, 74, " ".join(cZ.split()[:10]), 57, .4, 3)
    picked(ha, 84, " ".join(cZ.split()[10:]), 52, [[0, 1, 2, 3, 4, 3]], .5, .5); t.tune(ch, 84 * B, "B4:1 E5:.5 D#5 G#5:1 G5:3 -:6 | B4:1 E5:.5 D#5 B5:1 G5:3 -:6 | C5:3 B4 -:3 G5:3 -:6 A4:1.5 B4:.5 D#5:1", vel=.6)
    t.tune(ce, 84 * B, "E2:3 C3 E2 C3 | E2 C3 E2 C3 A2 B2 | E2 C3 E2 C3 B2", vel=.45)
    t.arc = [(1, -4), (5, -2), (15, -1), (25, 0), (39.9, 0), (40, -4), (52, -2), (55, 1.5), (74.9, 2), (75, -1.5), (85, -3), (100, -4)]
    return t.finish()


def the_long_grass_moves():
    """A minor, five beats, 104. A cello walks the Road over and over; the tune above it keeps
    slipping a semitone. Then the walking stops, and the grass does not."""
    t = Song(104, 5, 50, 57, "aeolian", 54, rev=2.4, dly=0)
    B = 5
    lf = t.stem("lowflute", real.ALTOREC, -4, .38, 0, 180, pan=.1)
    ob = t.stem("oboe", OBOE, -6, .36, 0, 180, pan=-.2)
    vc = t.stem("cello", struck(S_ + "Cello Section/spic", ring=.7), -7, .2, 0, 60, pan=.12)
    pz = t.stem("pizz", real.PIZZ, -10, .25, 0, 60, pan=-.15)
    vi = t.stem("violins", VIOLINS, -6.5, .4, 0, 180, pan=-.1)
    hn = t.stem("horns", HORNS, -8.5, .4, 0, 90, pan=.2)
    st = t.stem("strings", real.SLOWSTR, -12, .42, 0, 130)
    tr = t.stem("trem", real.TREM, -14, .4, 0, 180)
    ce = t.stem("celli", real.CELLI, -10, .3, 0, 45)
    ha = t.stem("harp", real.HARP, -12, .35, 0, 80, pan=-.35)
    fr = t.stem("frame", real.FRAME, -12, .2, 0, 50, pan=-.1)
    dm = t.stem("doum", real.DOUM, -14, .18, 0, 70, pan=.25)
    sh = t.stem("shaker", real.SHAKER, -22, .15, 0, 3000, pan=.35)
    wd = t.stem("sticks", real.WOOD, -19, .3, 0, 300, pan=-.45)
    ti = t.stem("timpani", TIMP, -13, .3, 0, 45)
    cy = t.stem("clash", CLASH, -18, .35, 0, 400)
    H = HOOKS["the_long_grass_moves"][4]
    cH = "Am Gm/Bb C D/F# F Em"
    OST = [[(0, "r", .4), (1, "r", .4), (1.5, "5", .4), (2, 10, .4), (3, 10, .3), (3.5, 5, .4), (4.5, 5, .4)], [(0, "r", .4), (1.5, "5", .4), (2, 10, .4), (2.5, "8", .4), (3.5, 5, .4), (4, 3, .4), (4.5, 5, .4)]]
    OSC = [[(0, "r", .4), (1, "r", .4), (1.5, "5", .4), (2, "8", .4), (3, "8", .3), (3.5, "5", .4), (4.5, "3", .4)], [(0, "r", .4), (1.5, "5", .4), (2, "8", .4), (2.5, "5", .4), (3.5, "3", .4), (4, "5", .4), (4.5, "r", .4)]]
    FR = ["X..o....x.....x...o.", "X.....x...x...x.o...", "X..o..x.....o.x...x."]

    def walk(bar, c, v=.7, drum=.6):
        for i, n_ in enumerate(c.split()): bassline(vc, bar + i, n_, 45, [(OST if n_ == "Am" else OSC)[i % 2]], v, home="Am")
        if drum: groove(fr, bar, len(c.split()), FR, vel=drum); groove(sh, bar, len(c.split()), ["..o.x...o.x...o.x...", "o...x..o..x...o.x.o."], vel=drum)
    walk(0, "Am Am Am Am", .65, .5)
    t.tune(lf, 4 * B, H, vel=.85); walk(4, cH, .65, .55)
    walk(10, "Am Am", .7, .6); t.tune(ha, 11 * B, "-:2 E5:.5 Eb5 D5 A4:1.5", vel=.6)
    t.tune(ob, 12 * B, H, vel=.8); walk(12, cH, .75, .65); hold(st, 12, cH, 55, .45, 4); bassline(ce, 12, cH, 33, [[(0, "r", 4.8)]], .6)
    t.tune(lf, 12 * B, "-:2.5 A4:.5 B4 C5 E5:1 D5:3 C5:.5 Bb4 D5:1 | C5:2 G4:.5 A4 B4:1 C5 F#4:3 D4:2 | -:2.5 A4:.5 C5 F5:1.5 E5:2 G5:1.5 E5:1.5", vel=.6)
    # a view over all of it, and how much of it there is
    cV = "F G/F Em Am Dm Bb Bdim7 E"
    t.tune(vi, 18 * B, "C5:2 F5:2.5 E5:.5 D5:3 G5:2 | B5:3.5 A5:.5 G5:1 E5:3 A4:1 C5 | D5:2 F5:2.5 A5:.5 Bb5:3.5 A5:.5 F5:1 | G#5:3 F5:1 D5 E5:4 -:1", vel=.85)
    t.tune(hn, 18 * B, "-:5 B3:1.5 F4:.5 G4:3 | -:2 E4:1.5 G4:.5 B4:1 C5:5 | -:5 F4:1.5 Bb4:.5 D5:3 | -:1 F4:2 D4 B3:3 E4:2", vel=.65)
    hold(st, 18, cV, 55, .55, 4); bassline(ce, 18, cV, 33, [[(0, "r", 2.9), (3, "5", 1.9)]], .7); walk(18, cV, .6, .7); picked(ha, 18, cV, 57, [0, 1, 2, 3, 4, 3, 2, 1, 2, 1], .5, .5)
    # stop. listen
    cy.at(26 * B, 60, 1, .3)
    wd.hits(26 * B, "x..o......o........." "....x.o......x......" "..o..x....x.o..x...." "x.o.x..x.o.xx.o.x.xx" "xoxoxxoxoxxoxoxxoxox" , .25, .6)
    hold(tr, 27, "Am Gm/Bb Bdim7 E7", 57, .36, 3); t.tune(ce, 27 * B, "A1:5 Bb1:5 | B1:5 | E2:5", vel=.6); sh.hits(28 * B, "o.o.o.o.o.o.o.o.o.o.oooooooooooooooooooooooxxxxxxxxxxxxxxxx", .25, .6)
    t.tune(lf, 27 * B, "-:3.5 E5:.5 Eb5:1 | -:3 D5:.5 Eb5 D5 Bb4 | -:2 F5:.5 E5 Eb5 D5 B4:1 | -:2 G#4:.5 A4 B4 D5 F5:1", vel=.65)
    fr.hits(30 * B, "x...x...x.x.x.xxxxXX", .25, .7)
    # it is moving faster than you are
    for b, k, v in ((31, 0, .9), (37, 2, 1)):
        c = shift_chords(cH, k)
        t.tune(vi, b * B, H, tr=k + (12 if k else 0), vel=v); t.tune(hn, b * B, H, tr=k - 12, vel=.8); t.tune(ob, b * B, H, tr=k, vel=.7)
        for i, n_ in enumerate(c.split()): bassline(vc, b + i, n_, 45, [(OST if n_ == shift_chords("Am", k) else OSC)[i % 2]], v, home=shift_chords("Am", k))
        hold(st, b, c, 55, .6, 4); bassline(ce, b, c, 33, [[(0, "r", .9), (1.5, "r", .9), (3.5, "r", 1.4)]], .85); groove(fr, b, 6, FR, vel=v); groove(dm, b, 6, ["X..xX...X..x..X.x..x", "X.x...X...x.X..xX.x."], vel=v)
        groove(sh, b, 6, ["x.o.x.o.x.o.x.o.x.o."], vel=v * .8); cy.at(b * B, 60, 1, .6)
        for i, n_ in enumerate(c.split()): ti.hits((b + i) * B, "X.....x.......x.....", .25, .75, above(40, chord(n_)[0]))
        picked(pz, b, c, 57, [None, 1, 2, None, 3, 2, None, 1, 2, 3], .5, .7, 3, .4)
    # past. probably
    walk(43, "Am Am Gm/Bb Am F E", .6, .5); t.tune(lf, 43 * B, "-:5 | E5:2.5 Eb5:.5 D5 C5 A4:1 | Bb4:4 -:1 | -:5 | A4:1.5 C5:.5 F5:3 | G#4:3 -:2", vel=.7); hold(st, 45, "Gm/Bb Am F E", 55, .4, 3)
    walk(49, "E7", .6, .5)
    t.arc = [(1, -4), (5, -2.5), (13, -1.5), (19, 0), (26.9, 0), (27, -5), (30, -3), (32, .5), (38, 2), (43.9, 2), (44, -2.5), (51, -4)]
    return t.finish()


def crown_of_the_far_hills():
    """E lydian, 138, in a rolling two. Every ridge shows a higher one. Trumpet and strings;
    the raised fourth is the drop on the other side."""
    t = Song(138, 3, 104, 64, "lydian", 55, rev=2.8, dly=0)
    B = 3
    tp = t.stem("trumpet", TRUMPET1, -5, .42, 0, 180, pan=.1)
    vi = t.stem("violins", VIOLINS, -5, .38, 0, 180, pan=-.12)
    hn = t.stem("horns", HORNS, -6.5, .4, 0, 90, pan=.18)
    st = t.stem("strings", real.STRINGS, -12, .4, 0, 130)
    ce = t.stem("celli", real.CELLI, -9.5, .3, 0, 45)
    sp = t.stem("spicc", real.SPICC, -11, .22, 0, 80, pan=.2)
    ha = t.stem("harp", real.HARP, -9, .33, 0, 80, pan=-.3)
    pc = t.stem("piccolo", PICC, -12, .4, 0, 400, pan=.3)
    ob = t.stem("oboe", OBOE, -7, .38, 0, 180, pan=-.2)
    lb = t.stem("lowbrass", LOWBRASS, -13, .32, 0, 50)
    ti = t.stem("timpani", TIMP, -13, .28, 0, 45)
    fs = t.stem("field", FIELD, -18, .3, 0, 150)
    fr = t.stem("frame", real.FRAME, -14, .22, 0, 50)
    cy = t.stem("clash", CLASH, -16, .35, 0, 400)
    rs = t.stem("rise", RISE, -18, .3, 0, 800)
    H = HOOKS["crown_of_the_far_hills"][4]
    cH = "E F#/E F#/E A E G#m C#m B"
    ROLL = [[0, 1, 2, 3, 2, 1], [0, 2, 1, 3, 2, 1], [0, 1, 3, 2, 1, 2]]
    LOPE = [[(0, "r", .9), (1, "5", .4), (1.5, "8", .9), (2.5, "5", .4)], [(0, "r", 1.4), (1.5, "5", .9), (2.5, "r", .4)]]
    FR = ["X...o.x...o.", "X.....x.o.o.", "X...o.x..o.."]

    def ride(bar, c, v=.6, big=False):
        n = len(c.split()); picked(ha, bar, c, 52, ROLL, .5, v * .9); bassline(ce, bar, c, 40, LOPE, v)
        groove(fr, bar, n, FR, vel=v)
        if big:
            picked(sp, bar, c, 52, [0, 2, 1, 2, 3, 2, 1, 2, 3, 2, 1, 2], .25, .6, 3, .2); hold(lb, bar, c, 45, .65, 3)
            for i, q in enumerate(c.split()): ti.hits((bar + i) * B, ["X.....x...x.", "X.....x....."][i % 2], .25, .8, above(40, chord(q)[0]))
            groove(fs, bar, n, ["x..oo.x..oo.", "x..oo.x.xxxx"], vel=v * .8)
    ride(0, "E E F#/E F#/E", .5)
    t.tune(tp, 4 * B, H, vel=.78); ride(4, cH, .55)
    t.tune(vi, 12 * B, H, vel=.85); t.tune(hn, 12 * B, "G#4:3 F#4:3 C#4:1.5 E4 E4:3 | B4:3 F#4:2 A#4:1 G#4:3 D#4:1.5 F#4", tr=0, vel=.65); ride(12, cH, .7); hold(st, 12, cH, 55, .5, 4)
    # the valley between: other keys, other weather
    cB = "G G/B Em Cmaj7 G Bm A A  F F/A Dm Bb F Am G B"
    t.tune(ob, 20 * B, "B4:1.5 D5 G5:2 F#5:1 E5:2.5 D5:.5 B4:3 | D5:1.5 B4 D5 F#5 A5:2 G5:.5 F#5 E5:3", vel=.8)
    t.tune(vi, 28 * B, "A4:1.5 C5 F5:2 E5:1 F5:2.5 E5:.5 D5:3 | C5:1.5 F5 A5 C6 B5:2 A5:.5 G5 F#5:3", vel=.9)
    t.tune(hn, 20 * B, "-:6 G4:1 B4:.5 E5:1.5 G4:1.5 E4 | -:6 E4:1 A4:.5 C#5:1.5 A4:3 | -:6 F4:1 A4:.5 D5:1.5 Bb4 D5 | A4:3 E4 G4:1.5 D5 D#5:3", vel=.65)
    ride(20, " ".join(cB.split()[:8]), .6); ride(28, " ".join(cB.split()[8:]), .75); hold(st, 20, cB, 55, .5, 4)
    # wind on the edge; the path is a good deal narrower than it looked
    cS = "C#m C#m A#dim A#dim A Am G#m G  F#m F#m D#dim D#dim D D7 G#dim7 G7"
    t.tune(ce, 36 * B, "C#3:4.5 G#3:1.5 E3:3 C#3 | A3:3 C3 B2 D3 | F#3:4.5 C#3:1.5 A3:3 F#3 | D3:3 F#3 F3 G2", vel=.8); hold(st, 36, cS, 57, .42, 4)
    t.tune(tp, 36 * B, "-:6 C#4:1.5 E4:.5 A#4:4 | -:6 G#4:1.5 D#4:.5 D4:4 | -:6 F#4:1.5 A4:.5 D#5:4 | -:6 B4:1.5 D5:.5 F5:4", vel=.6)
    groove(fr, 36, 16, ["x...........", "x.....o....."], vel=.5); t.tune(pc, 38 * B, "-:1.5 E6:.5 C#6 A#5 E5:3 | -:18 | -:1.5 A6:.5 F#6 D#6 A5:3", vel=.5)
    # up
    cU = "C G/B Am G F Em Dm G7"
    t.tune(hn, 52 * B, "G4:1 D4:.5 G4 A4 B4 D5:3 | C5:1 G4:.5 C5 D5 E5 D5:3 | F4:1 C5:.5 F5 E5 C5 B4:3 | D5:1 A4:.5 D5 E5 F5 G5:1.5 F5", vel=.85)
    ride(52, cU, .8); hold(st, 52, cU, 55, .65, 4); picked(sp, 52, cU, 55, [0, 2, 1, 2, 3, 2, 1, 2, 3, 2, 1, 2], .25, .6, 3, .2)
    ti.hits(58 * B, "x.x.x.x.x.x.xxxxxxxxxxxx", .25, .8, 43); fs.hits(58 * B, "o.o.o.oooooooooxxxxxxxxx", .25, .8); rs.at(60 * B - 2.71 / t.spb, 60, 1, .85)
    # the top, twice: in C, then out of it
    for b, k in ((60, -4), (68, -1)):
        c = shift_chords(cH, k); top = 12 if k == -4 else 0
        t.tune(vi, b * B, H, tr=k + 0, vel=.95); t.tune(tp, b * B, H, tr=k, vel=.9); t.tune(hn, b * B, H, tr=k - 12, vel=.9)
        ride(b, c, .95, True); hold(st, b, c, 57, .65, 4); cy.at(b * B, 60, 1, .85); cy.at((b + 4) * B, 60, 1, .5)
    c3 = shift_chords("E F#/E F#/E A C G/B A B", 0)
    t.tune(vi, 76 * B, "E5:1 B4:.5 E5 F#5 G#5 A#5:2.5 G#5:.5 F#5:1 G#5:.5 E5:1.5 C#5:1.5 E5 | G5:1 E5:.5 G5 A5 B5 D6:2.5 C6:.5 B5:1 C#6:.5 E6:1.5 D#6:3", vel=1)
    t.tune(tp, 76 * B, "E5:1 B4:.5 E5 F#5 G#5 A#5:2.5 G#5:.5 F#5:1 G#5:.5 E5:1.5 C#5:1.5 E5 | G4:1 E4:.5 G4 A4 B4 D5:2.5 C5:.5 B4:1 C#5:.5 E5:1.5 D#5:3", vel=.9)
    t.tune(hn, 76 * B, "G#4:3 F#4 C#5 A4 | E4:1.5 G4 B4:2 D5:1 E5:3 F#5", vel=.9); ride(76, c3, 1, True); hold(st, 76, c3, 57, .7, 4); cy.at(76 * B, 60, 1, .9); cy.at(80 * B, 60, 1, .7)
    t.tune(pc, 76 * B, "-:3 A#5:.5 C#6 E6 F#6 E6 C#6 A#5 C#6 E6 F#6 E6 C#6 A5:.5 C#6 E6 A6 E6 C#6", vel=.55)
    # look back once, and down the other side
    cZ = "E E F#/E F#/E A A Am Am  E E C#m C#m F#m F#m B B  E F#/E A B"
    t.tune(ob, 84 * B, "B4:1.5 G#4 E4:3 | A#4:1.5 F#4 E4:3 | C#5:1.5 A4 E4:3 | C5:1.5 A4 E4:3", vel=.7); t.tune(tp, 92 * B, "E5:1 B4:.5 E5 F#5 G#5 A#4:1.5 B4 | G#4:3 E4 | F#4:1 C#4:.5 F#4 G#4 A4 A#4:3 | B4:6", vel=.6)
    ride(84, cZ, .5); hold(st, 84, cZ, 55, .42, 4)
    t.arc = [(1, -4), (5, -2.5), (13, -1), (21, -1.5), (29, -.5), (36.9, 0), (37, -4), (52, -3), (60, 0), (61, 1), (77, 2), (84.9, 2), (85, -2), (105, -4)]
    return t.finish()


def night_without_walls():
    """F sharp minor, 58. Nothing between you and all of it. A piano that would rather not be
    heard, a cello, and long holes for the crickets."""
    t = Song(58, 4, 34, 54, "aeolian", 56, rev=4.2, dly=0)
    B = 4
    pi = t.stem("piano", real.PIANO, -4, .45, 0, 60, pan=-.1)
    vc = t.stem("cello", CELLO1, -5, .45, 0, 60, pan=.15)
    fl = t.stem("lowflute", real.TENREC, -7, .5, 0, 150, pan=.3)
    vi = t.stem("violins", bowed(S_ + "Violin Section/susVib", a=.9, r=1.6), -13, .55, 0, 250, pan=-.2)
    st = t.stem("strings", real.SLOWSTR, -14, .5, 0, 110)
    ha = t.stem("harp", real.HARP, -11, .45, 0, 60, pan=-.35)
    ch = t.stem("chimes", real.CHIME, -15, .55, 0, 300, pan=.4)
    ba = t.stem("bass", real.BASS, -14, .3, 0, 38)
    dr = t.stem("drum", BIGDRUM, -19, .4, 0, 36)
    P1, P2 = HOOKS["night_without_walls"][4].split(" | ")
    t.tune(pi, 0, P1 + " | " + P2, vel=.7)
    for b, n in ((0, "F#m"), (2, "A/C#"), (3, "Bm"), (4, "Fdim"),): pi.at(b * B, above(30, chord(n)[0]), 6, .45); pi.at(b * B + 1, above(42, chord(n)[2][2]), 5, .35)
    ch.at(4 * B + 2.5, 89, 1, .4)
    c = "F#m D/F# E/G# A Bm Bm/A G C#7"
    t.tune(pi, 6 * B, "C#5:3.5 F#4:.5 A4:1.5 B4:.5 E5:3 D5:.5 C#5:1.5 A4:.5 E5:4 -:.5 | D5:3 E5:.5 F#5 A4:3.5 B4:.5 | D5:2 B4:1 A4 F4:4", vel=.75)
    hold(st, 6, c, 54, .42, 4); picked(ha, 6, c, 45, [0, None, 2, 3, None, 2, 1, None], .5, .42, 4, 3); [ba.at((6 + i) * B, above(30, chord(q)[0]), 3.9, .55) for i, q in enumerate(c.split())]
    # the cello takes the Road upside down
    c = "F#m Em/G A Fdim7 F#m D Bm6 C#7"
    t.tune(vc, 14 * B, "F#3:3 C#4:1 B3:2.5 G3:1.5 | E4:3 C#4:1 D4:3 B3:1 | C#4:1.5 F#3:.5 A3:4 F#4:1.5 E4:.5 | D4:2 G#3:1 B3 F3:3 -:1", vel=.85)
    hold(st, 14, c, 54, .5, 4); t.tune(vi, 16 * B, "E6:4 D6:4 | C#6:4 F#6 | D6:4 B5:3 -:1", vel=.4); picked(ha, 14, c, 45, [0, 2, 3, None, 4, 3, 2, None], .5, .45, 4, 3); [ba.at((14 + i) * B, above(30, chord(q)[0]), 3.9, .6) for i, q in enumerate(c.split())]
    # something breathes that is not the wind
    dr.hits(22 * B, "x.o.....x.o.....x.o.....x.o.....", .5, .6); hold(st, 22, "F#m G F#m G", 48, .4, 3); t.tune(ba, 22 * B, "F#1:4 G1:4 F#1:4 G1:4", vel=.6); t.tune(fl, 22 * B, "-:4.5 D4:1.5 C#4:2 | -:4.5 A4:1 G4:.5 D4:2", vel=.7)
    pi.at(24 * B + 2, 85, 3, .4); pi.at(25 * B + 3, 79, 3, .35)
    c = "F#m A/E D F#m/C# Bm C#7"
    t.tune(pi, 26 * B, "C#5:3.5 F#4:.5 A4:1.5 B4:.5 E5:2 A5:3 F#5:.5 D5 C#5:4 | B4:3 C#5:.5 A4 F4:4", vel=.72); t.tune(vc, 26 * B, "-:4 C#4:2 A3 F#3:4 A3:3 F#3:1 | D3:4 C#3:3 -:1", vel=.65)
    hold(st, 26, c, 54, .45, 4); [ba.at((26 + i) * B, above(30, chord(q)[0]), 3.9, .55) for i, q in enumerate(c.split())]; ch.at(31 * B + 2.5, 89, 1, .4); ch.at(32 * B + 2, 85, 1, .3)
    t.arc = [(1, -1), (7, -1), (15, 1), (22, 1), (23, -3), (26, -3), (27, 0), (33, -2), (35, -2)]
    return t.finish()


FIGHTS = {f.__name__: f for f in (steel_before_breakfast, teeth_and_torchlight, blood_on_the_map, big_ugly_things, everything_you_carry, not_today, what_the_wall_was_for)}
ROAD = {f.__name__: f for f in (past_the_last_lantern, here_be_teeth, fireflies_and_bad_ideas, the_long_grass_moves, crown_of_the_far_hills, night_without_walls)}
BEYOND = {**FIGHTS, **ROAD}
