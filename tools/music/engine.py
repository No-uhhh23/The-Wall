"""Small offline synthesiser behind tools/music/scores.py (numpy + scipy).
Every buffer is circular (tails, echoes and reverb wrap round), so every
piece loops without a seam by construction."""
import re
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.ndimage import maximum_filter1d, uniform_filter1d
from scipy.fft import rfft, irfft

SR = 44100
TAU = 2 * np.pi
MODES = {
    "ionian": [0, 2, 4, 5, 7, 9, 11], "dorian": [0, 2, 3, 5, 7, 9, 10], "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "lydian": [0, 2, 4, 6, 7, 9, 11], "mixo": [0, 2, 4, 5, 7, 9, 10], "aeolian": [0, 2, 3, 5, 7, 8, 10],
    "harmonic": [0, 2, 3, 5, 7, 8, 11], "hijaz": [0, 1, 4, 5, 7, 8, 10], "lydaug": [0, 2, 4, 6, 8, 9, 11],
    "altered": [0, 1, 3, 4, 6, 8, 10], "hirajoshi": [0, 2, 3, 7, 8],
}


def hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


# ------------------------------------------------------------- building blocks
def adsr(n, a, d, s, r):
    """n samples in all, the last r seconds are the release."""
    a, d, r = int(a * SR) + 1, int(d * SR) + 1, int(r * SR) + 1
    t = np.arange(n, dtype=np.float32)
    e = np.sin(np.minimum(t / a, 1.0) * np.pi / 2) ** 2
    e *= np.where(t > a, s + (1 - s) * np.exp(-np.maximum(t - a, 0) / d), 1.0)
    return (e * np.sin(np.clip((n - t) / r, 0, 1) * np.pi / 2) ** 2).astype(np.float32)


_tables = {}


def table(key, amps):
    if key not in _tables:
        sp = np.zeros(1025, complex)
        ph = np.random.default_rng(len(amps) * 7 + 1).uniform(0, TAU, len(amps))
        sp[1:len(amps) + 1] = amps * np.exp(1j * ph)
        w = irfft(sp, 2048)
        w /= np.sqrt(np.mean(w ** 2)) + 1e-9
        _tables[key] = np.append(w, w[0]).astype(np.float32)
    return _tables[key]


def osc(tab, f, n, phase):
    ph = (np.cumsum(np.broadcast_to(f, n)) / SR + phase) % 1.0 * 2048
    i = np.minimum(ph.astype(np.int32), 2047)
    fr = (ph - i).astype(np.float32)
    return tab[i] * (1 - fr) + tab[i + 1] * fr


def harm(f, top=15000):
    return np.arange(1, max(2, min(90, int(top / f))) + 1)


def drift(n, rng, rate=3.0):
    k = max(3, int(n / SR * rate) + 3)
    return np.interp(np.arange(n), np.linspace(0, n, k), rng.normal(0, 1, k)).astype(np.float32)


def bend(f, prev, n, t=0.07):
    """Slides in from the previous note of the line."""
    if not prev:
        return np.full(n, f)
    return f * (prev / f) ** np.exp(-np.arange(n) / (t * SR))


def vib(n, rng, rate, cents, delay):
    t = np.arange(n) / SR
    depth = cents * np.clip((t - delay) / 0.5, 0, 1)
    return 2 ** (depth * np.sin(TAU * rate * t + rng.uniform(0, TAU) + 0.6 * drift(n, rng)) / 1200)


def band(x, lo, hi):
    return sosfilt(butter(2, [max(lo, 20), min(hi, 20000)], "band", fs=SR, output="sos"), x)


# ----------------------------------------------------------- sustained voices
def ensemble(shape, voices=6, spread=7, vibc=9, vibr=5.4, a=0.35, r=0.7, width=0.8, dark=0.35, noise=0.0, s=0.85):
    """Many slightly detuned players; brightness follows the bow / breath."""
    def play(f, dur, vel, rng, prev):
        n = int((dur + r) * SR)
        k = harm(f)
        key = (shape.__name__, round(f, 2), dark)
        bright = table(key + ("b",), shape(k, f))
        soft = table(key + ("d",), shape(k, f) * np.exp(-(k - 1) * dark))
        env = adsr(n, min(a, dur * .6), 1.2, s, r)
        swell = np.sin(np.linspace(0, np.pi, n)) ** 2 ** .35
        mix = np.clip(vel * env * (.45 + .55 * swell), 0, 1).astype(np.float32)
        out = np.zeros((n, 2), np.float32)
        base = bend(f, prev, n)
        for v in range(voices):
            c = rng.normal(0, spread) + 2.5 * drift(n, rng, 1.5)
            fv = base * 2 ** (c / 1200) * vib(n, rng, vibr * rng.uniform(.92, 1.08), vibc, .15)
            p = rng.uniform()
            x = osc(soft, fv, n, p) * (1 - mix) + osc(bright, fv, n, p) * mix
            x *= 1 + .06 * drift(n, rng, 4)
            pan = .5 + (width * .5 * ((v + .5) / voices * 2 - 1) if voices > 1 else 0)
            out[:, 0] += x * np.cos(pan * np.pi / 2)
            out[:, 1] += x * np.sin(pan * np.pi / 2)
        if noise:
            out += (band(rng.normal(0, 1, n), f * 1.5, f * 9) * noise * voices ** .5)[:, None]
        return out * (env * vel / voices ** .5)[:, None]
    return play


def bumps(h, peaks, floor=.25):
    return floor + sum(g * np.exp(-((h - c) / w) ** 2) for c, w, g in peaks)


def padded(k, amps):
    a = np.zeros(len(k))
    m = min(len(k), len(amps))
    a[:m] = amps[:m]
    return a


def sh_strings(k, f):
    h = k * f
    return 1 / k * bumps(h, [(300, 160, .8), (700, 300, .7), (1600, 700, .6), (2800, 900, .5)], .4) * np.exp(-h / 5200)


def sh_cello(k, f):
    h = k * f
    return 1 / k ** .9 * bumps(h, [(220, 110, 1), (450, 180, .9), (1000, 350, .7), (2200, 600, .4)], .3) * np.exp(-h / 3400)


def _vowel(a, b, c):
    def sh(k, f):
        h = k * f
        return 1 / k ** .7 * bumps(h, [(a, 110, 1.6), (b, 150, 1.1), (c, 300, .35)], .06) * np.exp(-h / 5000)
    sh.__name__ = "vow%d" % a
    return sh


def sh_flute(k, f): return padded(k, [1, .42, .16, .06, .03, .015, .01])
def sh_whistle(k, f): return padded(k, [1, .14, .2, .05])
def sh_glass(k, f): return padded(k, [1, .06, .12])
def sh_organ(k, f): return padded(k, [1, .8, .35, .5, 0, .2, 0, .28, 0, 0, 0, .08, 0, 0, 0, .08])
def sh_saw(k, f): return 1 / k * np.exp(-k * f / 2600)


def sh_reed(k, f):
    h = k * f
    return np.where(k % 2 == 1, 1, .55) / k ** .7 * bumps(h, [(520, 200, 1.4), (1150, 300, .9), (2500, 500, .3)], .15) * np.exp(-h / 3800)


def sh_lowreed(k, f):
    h = k * f
    return np.where(k % 2 == 1, 1, .12) / k ** .8 * bumps(h, [(400, 250, 1)], .3) * np.exp(-h / 2200)


def sh_horn(k, f):
    h = k * f
    return 1 / k ** .55 * bumps(h, [(380, 200, 1.2), (800, 300, .6)], .25) * np.exp(-h / 1900)


def sh_brass(k, f):
    h = k * f
    return 1 / k ** .35 * bumps(h, [(600, 300, .6), (1300, 500, 1), (2400, 700, .5)], .3) * np.exp(-h / 3800)


def sh_pipe(k, f):
    h = k * f
    return 1 / k ** .25 * bumps(h, [(900, 350, .8), (1900, 700, 1)], .4) * np.exp(-h / 4200)


STRINGS = ensemble(sh_strings, 7, 8, 9)
SLOWSTR = ensemble(sh_strings, 7, 9, 7, a=1.4, r=1.8, dark=.6)
CELLI = ensemble(sh_cello, 4, 6, 9, a=.25, r=.5, width=.4)
CELLO = ensemble(sh_cello, 2, 3, 17, 5.2, a=.12, r=.45, width=.15, dark=.22, noise=.012)
FIDDLE = ensemble(sh_strings, 2, 4, 16, 5.8, a=.05, r=.22, width=.15, dark=.15, noise=.015)
CHOIR_A = ensemble(_vowel(720, 1150, 2600), 8, 11, 16, 5.2, a=.5, r=1.0)
CHOIR_O = ensemble(_vowel(420, 800, 2500), 8, 11, 14, 5.0, a=.7, r=1.3)
CHOIR_U = ensemble(_vowel(330, 700, 2300), 7, 9, 12, 4.8, a=1.0, r=1.6, noise=.01)
SOPRANO = ensemble(_vowel(480, 950, 2800), 2, 4, 24, 5.6, a=.22, r=.7, width=.2)
FLUTE = ensemble(sh_flute, 1, 0, 12, 5.0, a=.06, r=.22, width=0, noise=.05, dark=.5)
LOWFLUTE = ensemble(sh_flute, 1, 0, 16, 4.6, a=.1, r=.35, width=0, noise=.12, dark=.3)
WHISTLE = ensemble(sh_whistle, 1, 0, 10, 5.6, a=.025, r=.12, width=0, noise=.02, dark=.3)
DUDUK = ensemble(sh_reed, 2, 3, 22, 5.0, a=.1, r=.35, width=.1, noise=.02, dark=.2)
LOWREED = ensemble(sh_lowreed, 2, 3, 8, 4.8, a=.07, r=.2, width=.1, noise=.015, dark=.3)
HORN = ensemble(sh_horn, 3, 4, 5, 5.0, a=.1, r=.4, width=.3, dark=.55)
BRASS = ensemble(sh_brass, 4, 6, 6, 5.2, a=.035, r=.2, width=.6, dark=.5, s=.6)
LOWBRASS = ensemble(sh_brass, 4, 7, 4, 4.8, a=.12, r=.5, width=.6, dark=.45)
PIPES = ensemble(sh_pipe, 2, 3, 3, 5, a=.015, r=.05, width=.1, dark=.02, s=1)
DRONEPIPE = ensemble(sh_pipe, 3, 4, 0, 5, a=.8, r=1.2, width=.5, dark=.12, s=1)
ORGAN = ensemble(sh_organ, 3, 3, 0, 5, a=.05, r=.35, width=.7, dark=.05, s=1)
SYNTHPAD = ensemble(sh_saw, 6, 10, 3, .4, a=1.2, r=1.8, width=1, dark=.35)
GLASSPAD = ensemble(sh_glass, 4, 5, 4, 4.2, a=.9, r=1.6, width=1, dark=.2, noise=.004)


def SPICC(f, dur, vel, rng, prev):
    """Short bowed strings for ostinati."""
    n = int(.34 * SR)
    k = harm(f)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), np.float32)
    tab = table(("sp", round(f, 2)), sh_cello(k, f) * (1 + k * .05))
    for v in range(5):
        x = osc(tab, np.full(n, f * 2 ** (rng.normal(0, 7) / 1200)), n, rng.uniform())
        p = .25 + .125 * v
        out[:, 0] += x * np.cos(p * np.pi / 2); out[:, 1] += x * np.sin(p * np.pi / 2)
    out += (band(rng.normal(0, 1, n), 1500, 6000) * np.exp(-t * 60) * .5)[:, None]
    return out * (np.minimum(t / .012, 1) * np.exp(-t * 11) * np.clip((n / SR - t) / .04, 0, 1) * vel * .45)[:, None]


SPICC.cache = True


def TREM(f, dur, vel, rng, prev):
    """Tremolo strings."""
    x = STRINGS(f, dur, vel, rng, None)
    t = np.arange(len(x)) / SR
    return x * (.55 + .45 * np.sin(TAU * 13 * t + .8 * drift(len(x), rng, 6)))[:, None]


# ------------------------------------------------------------ struck / plucked
def modal(parts, length, click=0.0, click_hz=(1500, 6000), beat=0.0, a=.001):
    """parts(f) -> (ratios, amps, decays per second)."""
    def play(f, dur, vel, rng, prev):
        r, g, d = parts(f)
        keep = r * f < 17000
        r, g, d = r[keep], g[keep] * np.exp(-(r[keep] - 1) * (1 - vel) * .09), d[keep]
        n = int(length(f) * SR)
        t = np.arange(n) / SR
        out = np.zeros((n, 2), np.float32)
        for ch in (0, 1):
            x = np.zeros(n)
            for ri, gi, di in zip(r, g, d):
                m = min(n, int(8.5 / di * SR))
                det = 1 + (beat * (1 if ch else -1) * rng.uniform(.5, 1)) / (ri * f)
                x[:m] += gi * np.exp(-t[:m] * di) * np.sin((TAU * f * ri * det) * t[:m] + rng.uniform(0, .6))
            out[:, ch] = x
        if click:
            m = int(.06 * SR)
            out[:m] += (band(rng.normal(0, 1, m), *click_hz) * np.exp(-t[:m] * 90) * click)[:, None]
        return out * (np.minimum(t / a, 1) * np.clip((n / SR - t) / .05, 0, 1) * vel)[:, None]
    play.cache = True
    return play


def string(p, d0, d1, B, dark, nmax=40):
    def parts(f):
        k = np.arange(1, nmax + 1)
        return (k * np.sqrt(1 + B * k * k), np.abs(np.sin(np.pi * k * p)) / k * np.exp(-k * f / dark),
                d0 * (f / 220) ** .6 + d1 * k ** 1.6)
    return parts


def bars(r, g, d, pw=.5):
    r, g, d = np.array(r, float), np.array(g, float), np.array(d, float)
    return lambda f: (r, g, d * (f / 440) ** pw)


def L(a, b=.35):
    return lambda f: float(np.clip(a * (220 / f) ** b, .5, 8))


HARP = modal(string(.32, .9, .09, 6e-5, 5200), L(3.6), .03, beat=.25)
OUD = modal(string(.10, 2.6, .20, 1.2e-4, 4200), L(1.6), .16, (700, 3500), beat=.5)
DULCIMER = modal(string(.08, 1.1, .07, 2e-4, 9000), L(2.8), .10, (2500, 8000), beat=.9)
HARPSI = modal(string(.06, 1.6, .06, 1e-4, 14000, 60), L(2.2), .12, (3000, 9000), beat=.5)
PIANO = modal(string(.12, .8, .12, 3e-4, 2100), L(4.5), .04, (400, 1800), beat=.35, a=.003)
PIZZ = modal(string(.2, 6, .5, 1e-4, 3000), L(.7), .06, (500, 2500), beat=.6)
MARIMBA = modal(bars([1, 3.93, 9.2], [1, .28, .07], [5.5, 14, 30]), L(1.3), .05, (800, 3000), beat=.2)
KALIMBA = modal(bars([1, 2.02, 5.4, 8.9], [1, .12, .22, .08], [2.6, 5, 11, 20]), L(2.2), .06, beat=.4)
CELESTA = modal(bars([1, 2.0, 4.02, 7.1], [1, .22, .18, .05], [1.9, 3, 6, 12]), L(3), .03, beat=.5)
MUSICBOX = modal(bars([1, 3.01, 6.1, 10.3], [1, .3, .16, .07], [1.6, 3, 7, 13]), L(3), .05, (3000, 9000), beat=.9)
GLASS = modal(bars([1, 2.32, 4.25, 6.63, 9.38], [1, .5, .25, .12, .05], [1.1, 1.8, 3.2, 5, 8]), L(4.5), .02, beat=.7)
TUBULAR = modal(bars([.5, 1, 1.19, 1.5, 2, 2.52, 3.01, 4.1], [.5, 1, .45, .3, .5, .25, .18, .1], [.5, .7, .9, 1, 1.2, 1.8, 2.4, 3.5], .3), L(7, .1), .04, beat=.8)
BOWL = modal(bars([1, 2.71, 5.15, 8.1], [1, .55, .22, .07], [.45, .7, 1.3, 2.5], .3), L(8, .1), 0, beat=1.1, a=.02)


# ------------------------------------------------------------------ percussion
def drum(f0, drop, dec, noise=.2, nband=(200, 2500), ndec=40, length=.9, over=((1.59, .35, 1.6), (2.14, .18, 2.2))):
    def play(f, dur, vel, rng, prev):
        n = int(length * SR)
        t = np.arange(n) / SR
        ph = TAU * np.cumsum(f0 * (1 + drop * np.exp(-t * 28))) / SR
        x = np.sin(ph) * np.exp(-t * dec)
        for r, g, d in over:
            x += g * vel * np.sin(ph * r) * np.exp(-t * dec * d)
        x += band(rng.normal(0, 1, n), *nband) * np.exp(-t * ndec) * noise * (.4 + vel)
        x = np.tanh(x * (1 + .6 * vel)) * vel
        return (x * np.clip((length - t) / .05, 0, 1))[:, None] * np.ones((1, 2))
    play.cache = True
    return play


def noise_hit(lo, hi, dec, a=.001, length=.3, tone=()):
    def play(f, dur, vel, rng, prev):
        n = int(length * SR)
        t = np.arange(n) / SR
        x = np.stack([band(rng.normal(0, 1, n), lo, hi) for _ in (0, 1)], 1) * (np.exp(-t * dec) * np.minimum(t / a, 1))[:, None]
        for fr, g, d in tone:
            x += (g * np.sin(TAU * fr * t) * np.exp(-t * d))[:, None]
        return x * (vel * np.clip((length - t) / .02, 0, 1))[:, None]
    play.cache = True
    return play


TAIKO = drum(62, .8, 5.5, .35, (80, 1600), 30, 1.3)
BOOM = drum(38, 1.2, 2.8, .12, (40, 400), 14, 2.4)
FRAME = drum(88, .35, 8, .22, (150, 1800), 45, .8)
TOM = drum(118, .45, 9, .3, (200, 3000), 45, .6)
DOUM = drum(96, .25, 9, .18, (150, 1200), 50, .6)
KICK = drum(50, 2.2, 9, .15, (800, 4000), 120, .5)
TEK = noise_hit(1500, 7000, 55, length=.2, tone=((430, .8, 45), (910, .5, 60)))
SNARE = noise_hit(1200, 9000, 20, length=.35, tone=((190, .9, 28), (330, .5, 35)))
SHAKER = noise_hit(5000, 14000, 45, .015, .16)
WOOD = noise_hit(900, 4000, 120, length=.15, tone=((820, 1, 55), (1370, .5, 70)))
LOWWOOD = noise_hit(500, 2500, 120, length=.2, tone=((410, 1, 38), (690, .5, 55)))
ANVIL = noise_hit(2500, 9000, 40, length=1.4, tone=((1130, .5, 5), (2417, .6, 4), (3691, .4, 6), (5320, .3, 8)))
CRASH = noise_hit(2500, 15000, 2.2, .004, 2.6)


def SWELL(f, dur, vel, rng, prev):
    """Cymbal roll that rises over `dur` and lands on the next beat."""
    n = int((dur + .5) * SR)
    t = np.arange(n) / SR
    x = np.stack([band(rng.normal(0, 1, n), 2500, 13000) for _ in (0, 1)], 1)
    return x * (np.where(t < dur, (t / dur) ** 3, np.exp(-np.maximum(t - dur, 0) * 9)) * vel)[:, None]


# ---------------------------------------------------------------------- score
TOK = re.compile(r"^([#b]?)(\d+)([',]*)(?::([\d.]+))?(!?)$")


def parse(s):
    """'5 6:.5 b7:.5 1':2 -:1'  ->  [(step, acc, beats, accent)], step None = rest."""
    out = []
    for w in s.replace("|", " ").split():
        if w[0] == "-":
            out.append((None, 0, float(w[2:] or 1), 0)); continue
        m = TOK.match(w)
        if not m: raise ValueError("bad token " + w)
        acc = {"": 0, "#": 1, "b": -1}[m[1]]
        out.append(((int(m[2]) - 1, m[3].count("'") - m[3].count(",")), acc, float(m[4] or 1), 1 if m[5] else 0))
    return out


class Stem:
    def __init__(s, t, inst, lvl, rev, dly, lo, hi, pan, hum):
        s.t, s.inst, s.lvl, s.rev, s.dly, s.lo, s.hi, s.pan, s.hum = t, inst, lvl, rev, dly, lo, hi, pan, hum
        s.buf = np.zeros((t.N, 2), np.float32)
        s.cache = {}

    def at(s, beat, midi, beats=1.0, vel=.8, pan=None, prev=None):
        t, rng = s.t, s.t.rng
        f = hz(midi)
        if getattr(s.inst, "cache", False):
            key = (round(float(midi), 2), int(vel * 5), int(rng.integers(3)))
            if key not in s.cache:
                s.cache[key] = s.inst(f, 1, (key[1] + .5) / 5, rng, None).astype(np.float32)
            x = s.cache[key] * np.float32(vel / ((key[1] + .5) / 5))
        else:
            x = s.inst(f, beats * t.spb, vel, rng, hz(prev) if prev else None).astype(np.float32)
        p = np.clip((s.pan if pan is None else pan) * .5 + .5, 0, 1)
        x = x * (np.array([np.cos(p * np.pi / 2), np.sin(p * np.pi / 2)], np.float32) * np.float32(1.414))
        i = int(round((beat * t.spb + (rng.normal(0, s.hum) if s.hum else 0)) * SR)) % t.N
        while len(x):
            m = min(len(x), t.N - i)
            s.buf[i:i + m] += x[:m]
            x = x[m:]; i = 0
        return s

    def mel(s, beat, text, o=0, vel=.8, shift=0, orn=0.0, gate=.97, slide=True, tr=0):
        """A line. Bars (between |) must all be a whole bar long.
        shift = diatonic transposition; orn = chance of a turn on a long note."""
        t, prev = s.t, None
        if "|" in text:
            for b in text.split("|"):
                got = sum(n[2] for n in parse(b))
                if abs(got / t.bpb - round(got / t.bpb)) > 1e-6: t.odd.append((b.strip(), got))
        notes = parse(text)
        total = sum(n[2] for n in notes)
        b0 = beat
        for st, acc, d, ac in notes:
            if st is None:
                prev = None
            else:
                step = st[0] + shift
                m = t.deg(step, st[1] + o) + acc + tr
                v = min(1, vel * (.82 + .2 * np.sin(np.pi * (beat - b0) / total)) * (1.2 if ac or abs(beat % t.bpb) < .01 else 1))
                if orn and d >= 1 and t.rng.random() < orn:
                    g = min(.25 * .4 / t.spb, d / 6)
                    up = t.deg(step + 1, st[1] + o) + tr
                    s.at(beat, m, g * gate, v, prev=prev if slide else None)
                    s.at(beat + g, up, g * gate, v * .8, prev=m if slide else None)
                    s.at(beat + 2 * g, m, (d - 2 * g) * gate, v, prev=up if slide else None)
                else:
                    s.at(beat, m, d * gate, v, prev=prev if slide else None)
                prev = m
            beat += d
        return beat

    def hits(s, beat, pat, step=.5, vel=.8, midi=60, pan=None):
        """'X..x..o.'  X accent, x normal, o ghost."""
        for i, c in enumerate(pat):
            if c != ".":
                s.at(beat + i * step, midi, step, vel * {"X": 1.15, "x": .8, "o": .42}[c] * s.t.rng.uniform(.92, 1.05), pan)
        return s


class Track:
    def __init__(t, bpm, bpb, nbars, tonic, mode, seed, rev=2.6, revdark=4500, dly=.75):
        t.bpb, t.bars, t.tonic, t.mode, t.rng = bpb, nbars, tonic, MODES[mode], np.random.default_rng(seed)
        t.beats = bpb * nbars
        t.N = int(round(t.beats * 60 / bpm * SR / 4096)) * 4096
        t.spb = t.N / SR / t.beats
        t.rt, t.rd, t.dl = rev, revdark, dly
        t.stems, t.odd = {}, []

    def deg(t, step, o=0):
        n = len(t.mode)
        return t.tonic + 12 * (o + step // n) + t.mode[step % n]

    def chord(t, d, n=3, lo=None):
        """Diatonic chord on degree d (1-based), tones folded to sit just above `lo`."""
        tones = [t.deg(d - 1 + 2 * i) for i in range(n)]
        return tones if lo is None else sorted(lo + (m - lo) % 12 for m in tones)

    def stem(t, name, inst, lvl=0, rev=.25, dly=0., lo=60, hi=16000, pan=0., hum=.006):
        t.stems[name] = Stem(t, inst, lvl, rev, dly, lo, hi, pan, hum)
        return t.stems[name]

    def bed(t, name, lvl, lo, hi, gust=.5, rev=.2):
        """Seamless noise: wind, water, embers' breath."""
        s = t.stem(name, None, lvl, rev, 0, lo, hi)
        fr = np.fft.rfftfreq(t.N, 1 / SR)
        shape = np.exp(-(np.log(np.maximum(fr, 1) / np.sqrt(lo * hi)) / np.log(hi / lo) * 2.2) ** 2)
        for c in (0, 1):
            x = irfft(shape * np.exp(1j * t.rng.uniform(0, TAU, len(fr))), t.N)
            cyc = np.arange(t.N) / t.N * TAU
            g = sum(np.sin(cyc * k + t.rng.uniform(0, TAU)) / k ** .5 for k in (2, 3, 5, 8, 13))
            s.buf[:, c] = x / x.std() * np.exp(gust * g)
        return s

    def mixdown(t):
        """Each stem is set to its level by ear-weighted loudness, then sent to echo and room."""
        N, fr = t.N, np.fft.rfftfreq(t.N, 1 / SR)
        ear = (fr ** 2 / (fr ** 2 + 130 ** 2)) * (1 + 1.0 / (1 + (2200 / np.maximum(fr, 1)) ** 2)) / (1 + (fr / 13000) ** 4)
        n = min(N, int(t.rt * 1.3 * SR))
        tt = np.arange(n) / SR
        rr = np.random.default_rng(5)
        D, S, W = (np.zeros((N // 2 + 1, 2), np.complex64) for _ in range(3))
        for s in t.stems.values():
            eq = 1 / (1 + (s.lo / np.maximum(fr, .5)) ** 4) ** .5 / (1 + (fr / s.hi) ** 4) ** .5
            F = [rfft(s.buf[:, c]) * eq for c in (0, 1)]
            p = sum(irfft(f * ear, N) ** 2 for f in F)
            e = np.sqrt(uniform_filter1d(p.astype(np.float64), int(.4 * SR), mode="wrap")[::4410].clip(0))
            loud = np.percentile(e[e > e.max() * .05], 85) if e.max() > 0 else 1
            g = 10 ** (s.lvl / 20) / max(loud, 1e-9)
            for c in (0, 1):
                f = F[c] * g
                D[:, c] += f; S[:, c] += f * s.rev; W[:, c] += f * s.dly
            s.buf = None
        if t.dl:   # ping-pong echo, circular
            w = np.exp(-1j * TAU * fr * t.dl * t.spb) / (1 + (fr / 3800) ** 2) ** .5
            l, r = W[:, 0] + W[:, 1] * .3, W[:, 1] + W[:, 0] * .3
            fb = .42
            den = 1 - (fb * w) ** 2
            el, er = w * (l + fb * w * r) / den, w * (r + fb * w * l) / den
            D[:, 0] += el; D[:, 1] += er; S[:, 0] += el * .4; S[:, 1] += er * .4
        out = np.zeros((N, 2))
        for c in (0, 1):   # room: a noise tail whose highs die first, pre-delay, early reflections
            ir = np.zeros(n)
            for lo, hi, k in ((90, 500, 1.0), (500, 2000, .92), (2000, t.rd, .62), (t.rd, 14000, .3)):
                ir += band(rr.normal(0, 1, n), lo, hi) * np.exp(-6.9 * tt / (t.rt * k))
            ir *= np.minimum(tt / .03, 1)
            ir = np.roll(ir, int(.022 * SR)); ir[:int(.022 * SR)] = 0
            ir /= np.sqrt((ir ** 2).sum())
            for _ in range(6): ir[int(rr.uniform(.008, .05) * SR)] += rr.choice([-1, 1]) * rr.uniform(.08, .2)
            out[:, c] = irfft(D[:, c] + S[:, c] * rfft(ir, N), N)
        return out


# ------------------------------------------------------------------- mastering
def loudness(x):
    """Ear-weighted level in dB over the parts that sound (close to LUFS)."""
    N = len(x)
    fr = np.fft.rfftfreq(N, 1 / SR)
    ear = (fr ** 2 / (fr ** 2 + 60 ** 2)) * (1 + .58 / (1 + (1700 / np.maximum(fr, 1)) ** 2))
    p = sum(uniform_filter1d(irfft(rfft(x[:, c]) * ear, N) ** 2, int(.4 * SR), mode="wrap")[::4410] for c in (0, 1))
    p = p[p > p.max() * .01]
    return 10 * np.log10(p.mean()) - .7


def limit_gain(pk, ceil=.79):
    """Circular look-ahead limiter: a smooth gain that keeps `pk` under the ceiling."""
    g = np.minimum(1, ceil / np.maximum(pk, 1e-9))
    if g.min() >= 1: return g
    for w in (int(.012 * SR) | 1, int(.12 * SR) | 1):
        g = -maximum_filter1d(-g, w, mode="wrap")
        g = uniform_filter1d(g, w // 2 | 1, mode="wrap")
    return g


def subsonic(x):
    fr = np.fft.rfftfreq(len(x), 1 / SR)
    hp = 1 / (1 + (32 / np.maximum(fr, .1)) ** 6) ** .5
    return np.stack([irfft(rfft(x[:, c]) * hp, len(x)) for c in (0, 1)], 1)


def master(layers, target):
    """Layers share one gain curve taken from the loudest running sum, so playing
    layer 1, 1+2 or 1+2+3 never clips. A plain track is one layer."""
    layers = [subsonic(x) for x in layers]
    g = 10 ** ((target - loudness(sum(layers))) / 20)
    pk = np.maximum.reduce([np.abs(sum(layers[:k + 1])).max(1) for k in range(len(layers))]) * g
    curve = limit_gain(pk) * g
    return [x * curve[:, None] for x in layers]
