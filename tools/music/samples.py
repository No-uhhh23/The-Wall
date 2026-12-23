"""Real recorded instruments for the scores (numpy + scipy + soundfile).
The recordings are the Versilian Community Sample Library and VSCO 2 Community
Edition, both CC0 (public domain): github.com/sgossner/VCSL and /VSCO-2-CE.
They are not in this repository; clone both into one folder and point
WALL_SAMPLES at it (default ~/wall_samples). Only the rendered songs ship.

Each maker returns play(f, dur, vel, rng, prev), the same shape as the
synthesised voices in engine.py, so a score can use either."""
import glob, os, re
import numpy as np
import soundfile as sf
from scipy.signal import resample_poly
from scipy.ndimage import uniform_filter1d
from engine import SR, hz

ROOT = os.environ.get("WALL_SAMPLES", os.path.expanduser("~/wall_samples"))
CACHE = os.path.expanduser("~/.cache/wall_music")
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
NOTE = re.compile(r"(?:^|_)([A-G]#?)(-?\d)(?=[_.])")
LEVEL = re.compile(r"_(pp|mp|p|mf|ff|f|soft|med|medium|loud|vl?\d+)(?=[_.\d])", re.I)
SOFTNESS = {"pp": 0, "p": 1, "soft": 1, "mp": 2, "med": 3, "medium": 3, "mf": 3, "f": 4, "loud": 4, "ff": 5}


def available():
    return os.path.isdir(os.path.join(ROOT, "VCSL")) and os.path.isdir(os.path.join(ROOT, "VSCO-2-CE"))


def _read(path):
    x, sr = sf.read(path, dtype="float32", always_2d=True)
    x = x[:, :2] if x.shape[1] > 1 else np.repeat(x, 2, 1)
    if sr != SR:
        g = np.gcd(sr, SR)
        x = resample_poly(x, SR // g, sr // g, axis=0).astype(np.float32)
    env = np.abs(x).max(1)
    on = int(np.argmax(env > env.max() * .04))
    x = x[max(0, on - int(.004 * SR)):]
    # drop the silence after the note
    env = np.abs(x).max(1)
    live = np.nonzero(env > env.max() * .002)[0]
    return x[:min(live[-1] + 1, 9 * SR)].copy()   # nine seconds is plenty, and memory is not free


def _pitch(x, cls):
    """The note actually played, as a fractional midi number of pitch class `cls`:
    file names disagree about octaves, and old instruments about tuning."""
    m = x.mean(1)
    a = int(min(.12 * SR, len(m) * .15))
    m = m[a:a + int(.55 * SR)]
    m = m * np.hanning(len(m))
    n = 1 << 18
    S = np.abs(np.fft.rfft(m, n))
    fr = np.arange(len(S)) * SR / n
    best = (-1, 60.0)
    for octave in range(1, 10):
        for cents in range(-60, 61, 6):
            f = hz(12 * octave + cls + cents / 100)
            if not 25 < f < 5000: continue
            k = np.arange(1, 9) * f
            k = k[k < 12000]
            i = np.round(k * n / SR).astype(int)
            half = np.round((k - f / 2) * n / SR).astype(int)
            # a harmonic comb, less whatever sits half way between its teeth
            score = ((S[i] ** .5 - S[half] ** .5) / np.arange(1, len(k) + 1) ** .6).sum()
            if score > best[0]: best = (score, 12 * octave + cls + cents / 100)
    return best[1]


def _pitches(key, zones):
    """Measured once per machine: listening to every take is most of a render's time."""
    os.makedirs(CACHE, exist_ok=True)
    f = os.path.join(CACHE, re.sub(r"\W+", "_", key) + "_%d.npy" % len(zones))
    if os.path.exists(f): return list(np.load(f))
    raw = [_pitch(z[2], z[0] % 12) for z in zones]
    np.save(f[:-4] + ".%d.npy" % os.getpid(), raw); os.replace(f[:-4] + ".%d.npy" % os.getpid(), f)
    return raw


class Bank:
    """The takes of one instrument: (midi, softness, audio), loaded on first use."""
    def __init__(s, folder, pick=""):
        s.folder, s.pick, s.zones = folder, pick, None

    def load(s):
        if s.zones is not None: return s
        zones = []
        for p in sorted(glob.glob(os.path.join(glob.escape(os.path.join(ROOT, s.folder)), "*.wav"))):
            b = os.path.basename(p)
            if s.pick and not re.search(s.pick, b): continue
            n, v = NOTE.search(b), LEVEL.search(b)
            soft = 3
            if v:
                w = v[1].lower()
                soft = SOFTNESS[w] if w in SOFTNESS else int(re.sub(r"\D", "", w))
            x = _read(p)
            if len(x) < 200: continue
            named = 12 * (int(n[2]) + 1) + NAMES[n[1]] if n else None
            zones.append([named, soft, x, b])
        if any(z[0] is not None for z in zones): zones = [z for z in zones if z[0] is not None]
        if not zones: raise FileNotFoundError("no samples in " + s.folder)
        if zones[0][0] is not None:
            raw = _pitches(s.folder + s.pick, zones)
            # one octave convention per folder: the commonest wins over a misheard take
            off = [round((r - z[0]) / 12) for r, z in zip(raw, zones)]
            o = max(set(off), key=off.count)
            for z, r in zip(zones, raw):
                fine = (r - z[0] + 6) % 12 - 6
                z[0] = z[0] + 12 * o + fine
        s.zones = zones
        return s

    def take(s, midi, vel, rng):
        near = min(abs(z[0] - midi) for z in s.zones)
        z = [z for z in s.zones if abs(z[0] - midi) < near + .7]
        lv = sorted({q[1] for q in z})
        want = lv[min(len(lv) - 1, int(vel * len(lv)))]
        z = [q for q in z if q[1] == want]
        return z[int(rng.integers(len(z)))]


def _shift(x, ratio, n):
    """n samples of x, read `ratio` times as fast (cubic)."""
    p = np.arange(n) * ratio
    p = p[p < len(x) - 3]
    i = p.astype(np.int64); t = (p - i).astype(np.float32)[:, None]
    a, b, c, d = x[np.maximum(i - 1, 0)], x[i], x[i + 1], x[i + 2]
    return b + .5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))


def _even(x):
    """Every take at the same loudness: the score decides who is loud."""
    k = min(len(x), int(.5 * SR))
    return x * (.12 / (np.sqrt((x[:k] ** 2).mean()) + 1e-9))


def struck(folder, pick="", ring=3.0, damp=.25, tune=0, held=False):
    """Plucked or struck: rings out, up to `ring` seconds. held = stops with the note."""
    bank = Bank(folder, pick)

    def play(f, dur, vel, rng, prev):
        midi = 69 + 12 * np.log2(f / 440) + tune
        z = bank.load().take(midi, vel, rng)
        n = int((min(ring, dur + damp) if held else ring) * SR)
        y = _shift(_even(z[2]), 2 ** ((midi - z[0]) / 12), n).copy()
        k = min(len(y), int(damp * SR))
        y[-k:] *= (np.cos(np.linspace(0, np.pi / 2, k)) ** 2)[:, None]
        return y * vel ** 1.2
    play.cache = not held
    return play


def bowed(folder, pick="", a=.02, r=.25, legato=.07, tune=0, width=1.0, swell=.25):
    """Bowed or blown: held as long as the note, by crossfading the steady part."""
    bank = Bank(folder, pick)

    def play(f, dur, vel, rng, prev):
        midi = 69 + 12 * np.log2(f / 440) + tune
        z = bank.load().take(midi, vel, rng)
        n = int((dur + r) * SR)
        ratio = 2 ** ((midi - z[0]) / 12)
        y = _shift(_even(z[2]), ratio, int(len(z[2]) / ratio)).copy()
        # Recorded long notes take a while to speak. Come in nearer the bloom when
        # the note is short or slurred, or quick tunes sound late and faint.
        k = uniform_filter1d(np.abs(y[:SR]).max(1), 441, mode="constant")
        full = np.percentile(k, 80)
        gate = .7 if dur < .3 else (.5 if prev or dur < .7 else .2)
        y = y[max(0, int(np.argmax(k > full * gate)) - int(.008 * SR)):]
        e = np.sqrt(uniform_filter1d((y ** 2).mean(1), 2205, mode="constant").clip(0))
        steady = np.nonzero(e > np.percentile(e, 75) * .5)[0]
        end = int(steady[-1]) if len(steady) else len(y)
        if n > end:   # not long enough: overlap the middle of the note onto itself
            lo = int(end * .3); seg = y[lo:int(end * .88)]
            x = max(64, int(len(seg) * .35)); fade = np.sin(np.linspace(0, np.pi / 2, x))[:, None].astype(np.float32)
            out = y[:lo + len(seg)].copy()
            while len(out) < n:
                out[-x:] = out[-x:] * fade[::-1] + seg[:x] * fade
                out = np.concatenate([out, seg[x:]])
            y = out
        y = y[:n]
        n = len(y)
        t = np.arange(n) / SR
        rise = min(max(a, legato) if prev else a, max(.012, dur * .35))   # quick notes start quickly
        env = np.minimum(t / rise, 1) ** .7
        k = min(n, int((r + min(.04, dur * .2)) * SR))
        env[-k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 1.5
        env *= 1 - swell + swell * np.sin(np.pi * np.clip(t / max(dur, .05), 0, 1)) ** .7
        if width != 1:
            m = y.mean(1, keepdims=True); y = m + (y - m) * width
        return y * (env * vel ** 1.2).astype(np.float32)[:, None]
    return play


def split(*parts):
    """((below this midi note, voice), ..., (None, voice)): one player per register."""
    def play(f, dur, vel, rng, prev):
        midi = 69 + 12 * np.log2(f / 440)
        for top, v in parts:
            if top is None or midi < top: return v(f, dur, vel, rng, prev)
    play.cache = all(getattr(v, "cache", False) for _, v in parts)
    return play


def hit(folder, pick, ring=1.2, tune=0.0):
    """Unpitched: one drum, its takes picked by loudness."""
    bank = Bank(folder, pick)

    def play(f, dur, vel, rng, prev):
        z = bank.load().zones
        lv = sorted({q[1] for q in z})
        want = lv[min(len(lv) - 1, int(vel * len(lv)))]
        z = [q for q in z if q[1] == want]
        x = z[int(rng.integers(len(z)))][2]
        x = x / (np.abs(x).max() + 1e-9)
        y = _shift(x, 2 ** (tune / 12), int(ring * SR)).copy()
        k = min(len(y), int(.08 * SR))
        y[-k:] *= np.linspace(1, 0, k)[:, None]
        return y * vel ** 1.2
    play.cache = True
    return play


V, O = "VCSL/", "VSCO-2-CE/"
_W, _P = V + "Aerophones/Edge-blown Aerophones/", V + "Idiophones/Struck Idiophones/"
_D, _S = V + "Membranophones/Struck Membranophones/", O + "Strings/"

HARP = struck(V + "Chordophones/Composite Chordophones/Concert Harp", ring=3.2, damp=.8)
FOLKHARP = struck(V + "Chordophones/Composite Chordophones/Folk Harp", ring=3.2)
STRUM = struck(V + "Chordophones/Composite Chordophones/Strumstick/Finger", ring=2.2)
ZITHER = struck(V + "Chordophones/Zithers/Dan Tranh/Normal", ring=3.0)
PSALTERY = struck(V + "Chordophones/Zithers/Psaltery, Bowed and Plucked/Pluck", ring=3.0)
BOWPSALT = bowed(V + "Chordophones/Zithers/Psaltery, Bowed and Plucked/LongBow", r=.6)
HARPSI = struck(V + "Chordophones/Zithers/Harpsichord, French/Sustains", ring=2.6)
PIANO = struck(V + "Chordophones/Zithers/Upright Piano, Knight/Sustains", ring=6.0, damp=.35, held=True)
KALIMBA = struck(V + "Idiophones/Plucked Idiophones/Kalimba, Kenya", ring=2.4)
GLOCK = struck(_P + "Glockenspiel", ring=2.4)
CHIME = struck(_P + "Hand Chimes", ring=4.0)
MARIMBA = struck(_P + "Marimba", ring=1.6)
TUBULAR = struck(_P + "Tubular Bells 1", ring=6.0)
PIZZ = split((50, struck(_S + "Cello Section/pizzT", ring=1.2)), (62, struck(_S + "Viola Section/pizz", ring=1.0)),
             (None, struck(_S + "Violin Section/Pizz", ring=.9)))
SPICC = split((50, struck(_S + "Cello Section/spic", ring=.6)), (62, struck(_S + "Viola Section/spic", ring=.55)),
              (None, struck(_S + "Violin Section/Spic", ring=.5)))
BASSPIZZ = struck(_S + "Solo Contrabass/Pizz", ring=1.6)

SOPREC = bowed(_W + "Baroque Soprano Recorder/Sustain", a=.012, r=.12, legato=.03, swell=.12)
ALTOREC = bowed(_W + "Baroque Alto Recorder/SusVib", a=.02, r=.16, legato=.04, swell=.15)
TENREC = bowed(_W + "Baroque Tenor Recorder/SusVib", a=.03, r=.2, legato=.05)
BASSREC = bowed(_W + "Baroque Bass Recorder/SusVib", a=.04, r=.25)
OCARINA = bowed(_W + "Ocarina, Typical/Sustains/SusVib", a=.03, r=.2, legato=.05)
CHAMBER = bowed(_W + "Renaissance Organ/8'", a=.03, r=.35, swell=0)
FLUTE = bowed(O + "Woodwinds/Flute/susvib", a=.04, r=.25, legato=.06)
OBOE = bowed(O + "Woodwinds/Oboe/Vib", a=.03, r=.2, legato=.05)
CLARINET = bowed(O + "Woodwinds/Clarinet/susLong", a=.04, r=.22, legato=.05)
BASSOON = bowed(O + "Woodwinds/Bassoon/vib", a=.03, r=.2, legato=.05)
HORN = bowed(O + "Brass/F Horn/sus", a=.05, r=.35)
TRUMPET = bowed(O + "Brass/Trumpet/sus", a=.02, r=.22)
TROMBONE = bowed(O + "Brass/Tenor Trombone/sus", a=.04, r=.3)
TUBA = bowed(O + "Brass/Tuba/sus", a=.04, r=.3)
FIDDLE = bowed(_S + "Solo Violin/Arco Vib", a=.03, r=.16, legato=.045, swell=.3)
CELLO = bowed(_S + "Cello Section/susvib", a=.08, r=.4, legato=.09, width=.5)
CELLI = bowed(_S + "Cello Section/susvib", a=.18, r=.5)
BASS = bowed(_S + "Solo Contrabass/SusVib", a=.08, r=.4)
_sections = lambda sub, **k: split((50, bowed(_S + "Cello Section/" + sub[0], **k)), (64, bowed(_S + "Viola Section/" + sub[1], **k)),
                                   (None, bowed(_S + "Violin Section/" + sub[2], **k)))
STRINGS = _sections(("susvib", "susvib", "susVib"), a=.25, r=.7)
SLOWSTR = _sections(("susvib", "susvib", "susVib"), a=.9, r=1.4)
TREM = _sections(("trem", "trem", "Trem"), a=.1, r=.5)
BRASS = split((55, TROMBONE), (None, TRUMPET))
LOWBRASS = split((43, TUBA), (62, TROMBONE), (None, HORN))
LOWREED = split((58, BASSOON), (None, CLARINET))
LOWFLUTE = split((57, BASSREC), (None, TENREC))

FRAME = hit(_D + "Frame Drum", r"HDrumL_Hit_", 1.4)
FRAMEMUTE = hit(_D + "Frame Drum", r"HDrumL_HitMuted", .8)
DOUM = hit(_D + "Darbuka", r"Darbuka_1_", 1.0, .36)   # its ring lands on a true D
TEK = hit(_D + "Darbuka", r"Darbuka_2_", .7)
TOM = hit(_D + "Tom 1/Mallet", r"HitM", 1.4)
BIGDRUM = hit(_D + "Bass Drum 1", r"_hit_", 2.6)
SNARE = hit(_D + "Snare Drum, Rope Tension/Low", r"low_sn", .7)
TAMB = hit(_P + "Tambourine 1", r"_Hit_", .6)
SHAKER = hit(_P + "Shaker, Small", r"HighFaster", .3)
CLAPS = hit(_P + "Claps", r"^Clap_", .6)
WOOD = hit(_P + "Woodblock", r"wood_click_", .5)
ANVIL = hit(_P + "Anvil", r"Hit1", 1.6)
