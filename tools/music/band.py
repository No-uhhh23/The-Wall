"""The bigger band for the land beyond the Wall: articulated brass, timpani, a rock
kit with its own microphones, guitars through an amplifier, and a mix desk.
Sits on engine.py and samples.py. Recordings (all CC0): VCSL, VSCO-2-CE and from
github.com/sfzinstruments karoryfer.big-rusty-drums, .black-and-green-guitars,
.growlybass and .war-tuba, cloned (or linked) into WALL_SAMPLES as big-rusty-drums,
black-and-green-guitars, growlybass and war-tuba."""
import glob, os, re
import numpy as np
from scipy.fft import rfft, irfft
from scipy.ndimage import uniform_filter1d, maximum_filter1d, minimum_filter1d
from engine import SR, Track, Stem, hz, limit_gain, loudness, subsonic
import engine as synth
import samples as real
from samples import Bank, _shift, _even, struck, bowed, split, hit

O, V = "VSCO-2-CE/", "VCSL/"
SHARP = {"c": 0, "db": 1, "d": 2, "eb": 3, "e": 4, "f": 5, "gb": 6, "g": 7, "ab": 8, "a": 9, "bb": 10, "b": 11}


# ------------------------------------------------------------------ instruments
class FlatBank(Bank):
    """Libraries that write notes as gb4, bb3."""
    def load(s):
        if s.zones is not None: return s
        z = []
        for p in sorted(glob.glob(os.path.join(real.ROOT, s.folder, "*.wav"))):
            b = os.path.basename(p)
            if s.pick and not re.search(s.pick, b): continue
            n = re.search(r"(?:^|_)([a-g]b?)(\d)_", b)
            if not n: continue
            v = re.search(r"_(pp|p|mf|ff|f|vl\d)(?=[_.])", b)
            w = v[1] if v else "mf"
            soft = real.SOFTNESS.get(w, int(w[-1]) if w[-1].isdigit() else 3)
            z.append([12 * (int(n[2]) + 1) + SHARP[n[1]], soft, p, b])
        # measuring every take would take minutes: a dozen, spread out, settle the octave
        some = z[::max(1, len(z) // 12)]
        off = [round((real._pitch(real._read(q[2]), q[0] % 12) - q[0]) / 12) for q in some]
        o = max(set(off), key=off.count)
        s.zones = [[q[0] + 12 * o, q[1], q[2], q[3]] for q in z]
        return s

    def take(s, midi, vel, rng):
        q = super().take(midi, vel, rng)
        if isinstance(q[2], str): q[2] = real._read(q[2])
        return q


def flat_struck(folder, pick="", ring=3.0, damp=.05, held=True):
    f = struck(folder, pick, ring, damp, held=held)
    f.__closure__[[c for c in f.__code__.co_freevars].index("bank")].cell_contents = FlatBank(folder, pick)
    return f


def by_length(short, long, at=.26):
    return lambda f, dur, vel, rng, prev: (short if dur < at else long)(f, dur, vel, rng, prev)


def several(inst, n=3, cents=7, late=.012, width=.7):
    """n players instead of one: other takes, a hair apart in pitch, time and place."""
    def play(f, dur, vel, rng, prev):
        out = None
        for k in range(n):
            x = inst(f * 2 ** (rng.normal(0, cents) / 1200), dur, vel, rng, prev)
            d = int(abs(rng.normal(0, late)) * SR) if k else 0
            p = .5 + width * .5 * ((k + .5) / n * 2 - 1)
            x = x * np.array([np.cos(p * np.pi / 2), np.sin(p * np.pi / 2)], np.float32) * 1.414
            if out is None: out = np.zeros((len(x) + int(.08 * SR), 2), np.float32)
            m = min(len(x), len(out) - d)
            out[d:d + m] += x[:m]
        return out / n ** .5
    return play


def marcato(short, long, at=.32, bite=.75):
    """Short notes are played short; long ones get the short one's attack."""
    def play(f, dur, vel, rng, prev):
        if dur < at: return short(f, dur, vel, rng, None)
        x = long(f, dur, vel, rng, prev).copy()
        y = short(f, dur, vel, rng, None) * bite * (.45 if prev else 1)
        m = min(len(x), len(y)); x[:m] += y[:m]
        return x
    return play


B_, S_ = O + "Brass/", O + "Strings/"
_st = lambda f, ring=.7: struck(f, ring=ring, damp=.15)
TRUMPETS = several(marcato(_st(B_ + "Trumpet/stac"), real.TRUMPET), 3)
TRUMPET1 = marcato(_st(B_ + "Trumpet/stac"), bowed(B_ + "Trumpet/susvib", a=.02, r=.2))
HORNS = several(marcato(_st(B_ + "F Horn/stac", .9), real.HORN), 4, 8)
BONES = several(marcato(_st(B_ + "Tenor Trombone/stac"), real.TROMBONE), 3)
TUBAS = marcato(_st(B_ + "Tuba/stac"), real.TUBA)
WARTUBA = flat_struck("war-tuba/Samples", r"_ss_.*_cnd", 1.2, .08)
LOWBRASS = split((43, TUBAS), (60, BONES), (None, HORNS))
HIBRASS = split((52, BONES), (60, HORNS), (None, TRUMPETS))
FIDDLE = marcato(struck(S_ + "Solo Violin/spic", ring=.45, damp=.1), real.FIDDLE, .22, .5)
FIDDLES = several(FIDDLE, 2, 5, .014, .5)
CELLO1 = real.CELLO
BASSES = marcato(struck(S_ + "Solo Contrabass/Spic", ring=.6), real.BASS, .35, .8)
VIOLINS = bowed(S_ + "Violin Section/susVib", a=.07, r=.3, legato=.06)
STRSHORT = split((45, struck(S_ + "Solo Contrabass/Spic", ring=.6)), (None, real.SPICC))
STRMARC = marcato(real.SPICC, real._sections(("susvib", "susvib", "susVib"), a=.05, r=.25), .3, .9)
BASSOON = marcato(_st(O + "Woodwinds/Bassoon/stac", .5), real.BASSOON, .3, .5)
CLAR = marcato(_st(O + "Woodwinds/Clarinet/stac", .5), real.CLARINET, .26, .4)
OBOE = marcato(_st(O + "Woodwinds/Oboe/Stacc", .5), real.OBOE, .26, .4)
FLUTE = marcato(_st(O + "Woodwinds/Flute/stac", .5), real.FLUTE, .24, .4)
PICC = bowed(O + "Woodwinds/Piccolo/Sus", a=.02, r=.12)
XYLO = struck(O + "Percussion/Xylo", ring=1.0)

GTR = flat_struck("black-and-green-guitars/Samples/green/ord", r"twang", 5, .05)
GTR2 = flat_struck("black-and-green-guitars/Samples/black/ord", r"twang", 5, .05)
GTRSTAC = flat_struck("black-and-green-guitars/Samples/green/stac", "", .6, .05)
GTRSTAC2 = flat_struck("black-and-green-guitars/Samples/black/stac", "", .6, .05)
EBASS = flat_struck("growlybass/sustain", "", 4, .06)


# ------------------------------------------------------------------------ drums
class Drum:
    """One piece of the kit: every take keeps its microphones in step."""
    def __init__(s, *mics, ring=1.5, tune=0.0, pick=""):
        s.mics, s.ring, s.tune, s.pick, s.t, s.cache = mics, ring, tune, pick, None, True

    def load(s):
        import soundfile as sf
        s.t = {}
        root, g0 = s.mics[0]
        for p in sorted(glob.glob(os.path.join(real.ROOT, root, "*.*"))):
            b = os.path.basename(p)
            if s.pick and not re.search(s.pick, b): continue
            v = re.search(r"_(?:vl?|dl)(\d+)", b)
            lv = int(v[1]) if v else {"ppp": 0, "pp": 1, "p": 2, "mp": 3, "mf": 4, "f": 5, "ff": 6, "fff": 7}.get((re.search(r"_(p+|mp|mf|f+)[_.]", b) or [0, "mf"])[1], 4)
            s.t.setdefault(lv, []).append([p, None])
        if not s.t: raise FileNotFoundError(root)

    def get(s, e):
        import soundfile as sf
        if e[1] is None:
            out = None
            for d, g in s.mics:
                x, sr = sf.read(os.path.join(real.ROOT, d, os.path.basename(e[0])), dtype="float32", always_2d=True)
                x = x[:, :2] if x.shape[1] > 1 else np.repeat(x, 2, 1)
                if sr != SR:
                    k = np.gcd(sr, SR); x = real.resample_poly(x, SR // k, sr // k, axis=0).astype(np.float32)
                x = x[:int((s.ring + .3) * SR * 1.5)]
                if out is None: out = x * g
                else:
                    m = min(len(x), len(out)); out = out[:m] + x[:m] * g
            env = np.abs(out).max(1)
            out = out[max(0, int(np.argmax(env > env.max() * .06)) - 40):]
            e[1] = out / (np.abs(out).max() + 1e-9)
        return e[1]

    def __call__(s, f, dur, vel, rng, prev):
        if s.t is None: s.load()
        lv = sorted(s.t)
        q = s.t[lv[min(len(lv) - 1, int(min(vel, .999) * len(lv)))]]
        y = _shift(s.get(q[int(rng.integers(len(q)))]), 2 ** (s.tune / 12), int(s.ring * SR)).copy()
        k = min(len(y), int(.12 * SR)); y[-k:] *= np.linspace(1, 0, k)[:, None]
        return y * vel ** 1.25


_K = "big-rusty-drums/Samples/"
_m = lambda piece, art, *mics: [(_K + "%s/%s/%s" % (piece, art, n), g) for n, g in mics]
KICK = Drum(*_m("kick_24", "kick", ("kick", 1), ("oh", .5)), ring=.7)
SNARE = Drum(*_m("snare_14", "center", ("top", 1), ("btm", .5), ("oh", .9)), ring=.7)
RIM = Drum(*_m("snare_14", "rimshot", ("top", 1), ("btm", .5), ("oh", 1)), ring=.8)
TOM1 = Drum(*_m("tom_14", "center", ("cl", 1), ("oh", .8)), ring=1.1)
TOM2 = Drum(*_m("tom_18", "center", ("cl", 1), ("oh", .8)), ring=1.4)
TOM3 = Drum(*_m("tom_22", "center", ("cl", 1), ("oh", .8)), ring=1.8)
FLOOR = Drum(*_m("tom_22", "mallet", ("cl", 1), ("oh", 1)), ring=2.0)
HAT = Drum(*_m("hihat_14", "tc", ("cl", .6), ("oh", 1)), ring=.25)
HATO = Drum(*_m("hihat_14", "ho", ("cl", .6), ("oh", 1)), ring=.6)
RIDE = Drum(*_m("ride_22", "rd", ("cl", .6), ("oh", 1)), ring=1.6)
BELL = Drum(*_m("ride_22", "bl", ("cl", .6), ("oh", 1)), ring=1.4)
CRASHK = Drum(*_m("crash_17", "cr", ("cl", .4), ("oh", 1)), ring=3)
CHINA = Drum(*_m("china_18", "cn", ("cl", .4), ("oh", 1)), ring=2.2)
_p = O + "Percussion"
BIGDRUM = Drum((_p, 1), ring=2.4, pick="^BDrumNewhit")
FIELD = Drum((_p, 1), ring=.7, pick="^Snare2-HitSN")
CLASH = Drum((_p, 1), ring=3.2, pick="^cymbal-crash1")
GONG = Drum((_p, 1), ring=6, pick="^gongHit")
TAMB = Drum((_p, 1), ring=.5, pick="^Tamb1-Hit")
BRAKE = Drum((_p, 1), ring=1.0, pick="^BrakeDrum1")
RISE = Drum((_p, 1), ring=4, pick="^susCymb1-cresc-Median")
LOGLO = Drum((_p, 1), ring=.8, pick="^LogDrumLo")
LOGHI = Drum((_p, 1), ring=.7, pick="^LogDrumHi")


class Timpani:
    """Five drums, each with its own pitch, tuned to the note asked for."""
    cache = True

    def __init__(s, pick="Hit", ring=2.2): s.pick, s.ring, s.z = pick, ring, None

    def load(s):
        s.z = []
        sub = "/Rolls" if s.pick == "Roll" else ""
        for p in sorted(glob.glob(os.path.join(real.ROOT, _p + "/Timpani" + sub, "*.wav"))):
            x = real._read(p)
            m = x[int(.06 * SR):int(1.2 * SR)].mean(1); m = m * np.hanning(len(m))
            S = np.abs(np.fft.rfft(m, 1 << 18)); fr = np.arange(len(S)) * SR / (1 << 18)
            S[(fr < 60) | (fr > 260)] = 0
            s.z.append([69 + 12 * np.log2(fr[S.argmax()] / 440), int(re.search(r"_v(\d)", p)[1]), x])

    def __call__(s, f, dur, vel, rng, prev):
        if s.z is None: s.load()
        midi = 69 + 12 * np.log2(f / 440)
        midi += 12 * np.ceil((40 - midi) / 12) if midi < 40 else 0
        near = min(abs(z[0] - midi) for z in s.z)
        z = [q for q in s.z if abs(q[0] - midi) < near + .8]
        lv = sorted({q[1] for q in z}); want = lv[min(len(lv) - 1, int(vel * len(lv)))]
        z = [q for q in z if q[1] == want]; q = z[int(rng.integers(len(z)))]
        n = int((s.ring if s.pick == "Hit" else dur + .25) * SR)
        y = _shift(q[2], 2 ** ((midi - q[0]) / 12), n).copy()
        y /= np.abs(y).max() + 1e-9
        k = min(len(y), int(.2 * SR)); y[-k:] *= np.linspace(1, 0, k)[:, None]
        return y * vel ** 1.2


TIMP, TIMPROLL = Timpani(), Timpani("Roll")
TIMPROLL.cache = False


# ---------------------------------------------------------------- boxes and desk
def _eq(x, *curve):
    """curve: (kind, hz, amount). Circular, so loops stay seamless."""
    fr = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), .5)
    H = np.ones(len(fr))
    for kind, f, a in curve:
        if kind == "hp": H = H / (1 + (f / fr) ** (2 * a)) ** .5
        elif kind == "lp": H = H / (1 + (fr / f) ** (2 * a)) ** .5
        elif kind == "peak": H = H * 10 ** (a / 20 * np.exp(-(np.log2(fr / f) / .7) ** 2))
        elif kind == "low": H = H * 10 ** (a / 20 / (1 + (fr / f) ** 2))
        elif kind == "high": H = H * 10 ** (a / 20 * (1 - 1 / (1 + (fr / f) ** 2)))
    return np.stack([irfft(rfft(x[:, c]) * H, len(x)) for c in range(x.shape[1])], 1).astype(np.float32)


def eq(*curve): return lambda x: _eq(x, *curve)


def _drive(m, g, bias):
    """Soft clipping at four times the rate, so it does not whistle."""
    n = len(m)
    up = irfft(np.concatenate([rfft(m), np.zeros(n * 2 - n // 2, complex)]), n * 4) * 4
    y = np.tanh(up * g + bias) - np.tanh(bias)
    return irfft(rfft(y)[:n // 2 + 1], n) / 4


def amp(gain=9, tone=0.0, lo=95):
    """A valve amplifier and a closed cabinet. Mono in, mono out: two guitars make it wide."""
    def fx(x):
        m = x.mean(1, keepdims=True)
        m = _eq(m, ("hp", lo, 2), ("peak", 800, 5), ("lp", 6500, 1))[:, 0]
        m /= np.percentile(np.abs(m)[np.abs(m) > 1e-5], 98) + 1e-9
        y = _drive(m, gain, .12)
        y = _drive(_eq(y[:, None], ("peak", 450, -4), ("hp", 60, 2))[:, 0], 1.6, 0)
        y = _eq(y[:, None], ("hp", 85, 3), ("peak", 120, 3), ("peak", 2600, 4 + tone), ("lp", 4900, 4))
        return np.repeat(y, 2, 1)
    return fx


def growl(mix=.5, gain=5):
    """Bass guitar: clean below, dirty above."""
    def fx(x):
        m = x.mean(1, keepdims=True); m = m / (np.percentile(np.abs(m)[np.abs(m) > 1e-5], 98) + 1e-9)
        lowp = _eq(m, ("hp", 38, 2), ("lp", 260, 2))
        d = _drive(_eq(m, ("hp", 180, 2))[:, 0], gain, .1)
        d = _eq(d[:, None], ("lp", 3600, 3), ("peak", 900, 3))
        return np.repeat(np.tanh(lowp * 1.4) * .7 + d * mix, 2, 1)
    return fx


def squash(amount=.6, thr=.18):
    """Parallel compression: the room comes up between the hits."""
    def fx(x):
        e = np.sqrt(uniform_filter1d((x ** 2).mean(1).astype(np.float64), int(.02 * SR), mode="wrap").clip(0))
        e = uniform_filter1d(maximum_filter1d(e, int(.03 * SR), mode="wrap"), int(.06 * SR), mode="wrap")
        ref = np.percentile(e[e > e.max() * .02], 90) + 1e-9
        g = 1 / np.maximum(e / ref / thr, .12) ** .75
        y = np.tanh(x / ref * g[:, None] * .5)
        return x + y * amount * ref
    return fx


def chain(*f):
    def fx(x):
        for g in f: x = g(x)
        return x
    return fx


NOTE = re.compile(r"^([A-G])([#b]?)(-?\d)?(?::([\d.]+))?(!?)$")
PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


class Song(Track):
    """A Track written in note names, whose stems belong to layers of heat."""
    def __init__(t, bpm, bpb, nbars, tonic, mode, seed, **k):
        super().__init__(bpm, bpb, nbars, tonic, mode, seed, **k)
        t.arc, t.lines, t.later, t.rooms = None, [], [], []

    def stem(t, name, inst, lvl=0, rev=.25, dly=0., lo=40, hi=17000, pan=0., hum=.007, heat=1, fx=None, arc=None):
        s = super().stem(name, inst, lvl, rev, dly, lo, hi, pan, hum)
        s.heat, s.fx, s.arc = heat, fx, arc
        return s

    def degrees(t, text):
        """'D5:1 A4:.5 B C5' -> the engine's scale steps; octave and length carry on."""
        out, o, d = [], 4, 1.0
        for w in text.replace("|", " ").split():
            if w[0] == "-":
                d = float(w[2:] or d) if len(w) > 1 else d
                out.append("-:%r" % d); continue
            m = NOTE.match(w)
            if not m: raise ValueError("bad note " + w)
            o = int(m[3]) if m[3] else o
            d = float(m[4]) if m[4] else d
            p = 12 * (o + 1) + PC[m[1]] + {"": 0, "#": 1, "b": -1}[m[2]] - t.tonic
            for acc, sign in ((0, ""), (1, "#"), (-1, "b")):
                q = p - acc
                if q % 12 in t.mode:
                    st, oc = t.mode.index(q % 12), q // 12
                    out.append("%s%d%s:%r%s" % (sign, st + 1, ("'" if oc > 0 else ",") * abs(oc), d, m[5])); break
        return " ".join(out)

    def tune(t, s, beat, text, tr=0, vel=.8, **k):
        """Plays a line written in note names; tr = semitones up. Returns the beat it ends on."""
        text, b = t.degrees(text), beat
        for st, acc, d, _ in synth.parse(text):
            if st is not None and d >= .75: t.lines.append((b, b + d, t.deg(st[0], st[1]) + acc + tr))
            b += d
        return s.mel(beat, text, 0, vel, tr=tr, **k)

    def finish(t):
        """Held chords go in last: a chord note that would sit a semitone from the tune stays out."""
        for s, beat, m, d, vel in t.later:
            rub = sum(max(0, min(b, beat + d) - max(a, beat)) for a, b, q in t.lines if (q - m) % 12 in (1, 11))
            if rub < .7: s.at(beat, m, d, vel)
        t.later = []
        return t

    def room(t, a, b, leads, up=2.0, down=3.0):
        """From the start of bar a to the end of bar b (counted from 1) these players have
        the tune: they step forward and everybody who plays in their range steps back."""
        t.rooms.append((a, b + 1, leads.split(), up, down))

    def layers(t):
        """Mixes each heat apart (one room, one balance), softest first."""
        out, all_ = [], t.stems
        for h in sorted({s.heat for s in all_.values()}):
            t.stems = {}
            for n, s in all_.items():
                if s.heat != h: continue
                if s.fx: s.buf = s.fx(s.buf).astype(np.float32)
                if s.arc is not None:
                    b = np.arange(t.N, dtype=np.float32) / SR / t.spb / t.bpb + 1
                    s.buf = s.buf * (10 ** (np.interp(b, *zip(*s.arc)) / 20))[:, None].astype(np.float32)
                b = np.arange(t.N, dtype=np.float32) / SR / t.spb / t.bpb + 1
                for a, z, leads, up, down in t.rooms:
                    d = up if n in leads else 0 if isinstance(s.inst, Drum) or s.lo < 45 else -down
                    e = .25 / t.spb / t.bpb       # a quarter of a second to step forward or back
                    if d: s.buf = s.buf * (10 ** (d * np.interp(b, (a - e, a, z - e, z), (0, 1, 1, 0)) / 20))[:, None].astype(np.float32)
                t.stems[n] = s
            x = t.mixdown()
            if t.arc:   # the shape of the whole piece, in decibels by bar
                b = np.arange(t.N) / SR / t.spb / t.bpb + 1
                x = x * (10 ** (np.interp(b, *zip(*t.arc)) / 20))[:, None]
            out.append(x)
        t.stems = all_
        return out


QUAL = {"": (0, 4, 7), "m": (0, 3, 7), "5": (0, 7), "sus": (0, 5, 7), "sus2": (0, 2, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10),
        "maj7": (0, 4, 7, 11), "add9": (0, 4, 7, 14), "madd9": (0, 3, 7, 14), "dim": (0, 3, 6), "dim7": (0, 3, 6, 9), "aug": (0, 4, 8), "b5": (0, 4, 6), "m6": (0, 3, 7, 9), "6": (0, 4, 7, 9)}


def chord(name):
    """'Bb/D' -> (bass class, root class, [classes])."""
    a, _, b = name.partition("/")
    m = re.match(r"^([A-G][#b]?)(.*)$", a)
    pc = lambda n: (PC[n[0]] + {"#": 1, "b": -1}.get(n[1:], 0)) % 12
    r = pc(m[1])
    return pc(b) if b else r, r, [(r + q) % 12 for q in QUAL[m[2]]]


def above(lo, pc): return lo + (pc - lo) % 12


def voiced(name, lo, n=None):
    """The chord's notes, each at its first place above `lo`."""
    v = sorted(above(lo, p) for p in chord(name)[2])
    while n and len(v) < n: v.append(v[len(v) - len(chord(name)[2])] + 12)
    return v[:n] if n else v


def ride(x, lo, hi):
    """A hand on the fader, slow as a conductor's: passages louder than `hi` LUFS come down to
    it and quieter than `lo` come up. Moves take about ten seconds, so nothing is squashed."""
    fr = np.fft.rfftfreq(len(x), 1 / SR)
    ear = (fr ** 2 / (fr ** 2 + 60 ** 2)) * (1 + .58 / (1 + (1700 / np.maximum(fr, 1)) ** 2))
    p = sum(irfft(rfft(x[:, c]) * ear, len(x)) ** 2 for c in (0, 1))
    e = 10 * np.log10(uniform_filter1d(p, int(4 * SR), mode="wrap").clip(1e-9)) - .7
    want = np.where(e > hi, hi - e, np.where(e < lo, np.minimum(lo - e, 9), 0)).astype(np.float32)
    want = minimum_filter1d(want, int(3 * SR), mode="wrap")
    for _ in range(2): want = uniform_filter1d(want, int(3 * SR), mode="wrap")
    return 10 ** (want / 20)


def desk(layers, target, glue=.35, bright=0.0, ceil=.77):
    """Mastering: one glue curve and one limiter, read from everything at once, so the
    layers still add up. target is the loudness with every layer playing."""
    layers = [subsonic(x) for x in layers]
    if bright: layers = [_eq(x.astype(np.float32), ("high", 3000, bright)) for x in layers]
    full = sum(layers)
    e = np.sqrt(uniform_filter1d((full ** 2).mean(1), int(.12 * SR), mode="wrap").clip(0))
    ref = np.percentile(e, 80)
    comp = uniform_filter1d(np.maximum(e / ref, 1) ** -glue, int(.08 * SR), mode="wrap")
    layers = [x * comp[:, None] for x in layers]
    for _ in range(2):   # the limiter costs a little loudness: aim twice
        g = 10 ** ((target - loudness(sum(layers))) / 20)
        pk = np.maximum.reduce([np.abs(sum(layers[:k + 1])).max(1) for k in range(len(layers))]) * g
        c = limit_gain(pk, ceil) * g
        layers = [x * c[:, None] for x in layers]
    return layers


GUITAR_L = by_length(GTRSTAC, GTR)
GUITAR_R = by_length(GTRSTAC2, GTR2)
