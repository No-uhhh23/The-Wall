"""Builds audio/sfx/air/*.ogg: the air beyond the Wall and in the cave.

    pip install numpy scipy soundfile
    python tools/sfx/air.py <folder with <freesound id>.wav> <repo folder>

The recordings are clips of FSD50K (huggingface.co/datasets/Fhrozen/FSD50k), all CC0;
see audio/sfx/air/CREDITS.md. Every bed is as loud to the ear as the next and level
from end to end: gusts are made in the game (scripts/polish/air.gd), so that grass and
sound move together. Loops join their own start without a seam.
"""
import os, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt, fftconvolve, resample_poly

SR = 44100
SRC, OUT = sys.argv[1], os.path.join(sys.argv[2], "audio/sfx/air")
rng = np.random.default_rng(81)
LONG = 22        # seconds of a bed


def load(i, a=0., b=None):
    x, sr = sf.read(f"{SRC}/{i}.wav")
    x = x if x.ndim == 1 else x.mean(1)
    x = x if sr == SR else resample_poly(x, SR, sr)
    return x[int(a * SR):int(b * SR) if b else None].copy()


def band(x, lo=None, hi=None, n=2):
    for f, k in ((lo, "high"), (hi, "low")):
        if f: x = sosfiltfilt(butter(n, f, k, fs=SR, output="sos"), x)
    return x


def ring(x, fade=2.):
    """x over and over: its end runs into its start under a slow crossfade of equal power."""
    f = int(fade * SR); w = np.sin(np.linspace(0, np.pi / 2, f)); out = x[:-f].copy()
    out[:f] = x[:f] * w + x[-f:] * w[::-1]
    return out


def swell(x, secs):
    n = int(secs * SR); w = np.hanning(n) / np.hanning(n).sum()
    return np.sqrt(np.maximum(fftconvolve(np.r_[x[-n:], x, x[:n]] ** 2, w, "same")[n:-n], 1e-14))


def level(x, secs=.8, by=.85):
    """Takes the tape's own gusts out, almost."""
    e = swell(x, secs); return x * (np.median(e) / e) ** by


def fill(x, step=20, turn=0.):
    """A short take, at 20/step of its speed, over and over until it is long enough."""
    x = ring(x if step == 20 else resample_poly(x, step, 20)); return np.roll(np.resize(x, (LONG + 2) * SR), int(turn * SR))


def unit(x): return x / x.std()


def loudness(x):
    """How loud the ear finds x, dB (A-weighted)."""
    x = x if x.ndim == 1 else x.mean(1); p = abs(np.fft.rfft(x)) ** 2 / len(x) ** 2 * 2; f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1.) ** 2
    a = 12194. ** 2 * f ** 2 / ((f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194. ** 2))
    return 10 * np.log10((p * a ** 2).sum() + 1e-12) + 2.


def save(name, x, q=.3):
    os.makedirs(OUT, exist_ok=True); sf.write(f"{OUT}/{name}.ogg", np.clip(x, -1, 1).astype(np.float32), SR, format="OGG", subtype="VORBIS", compression_level=1 - q)
    print(name, "%.1f s, %.0f kB, peak %.2f, %.1f dB(A)" % (len(x) / SR, os.path.getsize(f"{OUT}/{name}.ogg") / 1e3, abs(x).max(), loudness(x)))


def bed(name, x, db=-30., breath=None):
    """All round you: the two ears hear the same air, half a loop apart, a little of each in the other."""
    x = ring(level(unit(x)))
    if breath is not None: x = x * breath[:len(x)]
    y = np.roll(x, len(x) // 2); s = np.c_[x + .35 * y, y + .35 * x]
    s *= 10 ** ((db - loudness(s)) / 20); m = abs(s).max(); save(name, np.tanh(s / .9) * .9 if m > .9 else s)


def hall(x, secs, dark, wet):
    t = np.arange(int(secs * SR)) / SR; ir = band(rng.normal(size=len(t)) * np.exp(-t * 6.9 / secs), 120, dark); ir /= np.sqrt((ir ** 2).sum())
    w = fftconvolve(x, ir); out = wet * w; out[:len(x)] += x; return out


def hiss(lo, hi, grain):
    """Dry things blown along the ground: many small ticks, not a steady noise."""
    n = (LONG + 2) * SR; k = rng.random(n) < grain / SR; return band(rng.normal(size=n) * k, lo, hi)


def main():
    field = band(load(180328, .4, 8.6), 90, 1500); leaf = load(59251); a, b = load(407010, 1.2), load(407013, 1.2); sand = load(344887)
    soft = band(np.resize(ring(level(leaf)), (LONG + 2) * SR), 700, 6000)
    bed("grass", unit(level(fill(field))) + .8 * unit(level(fill(field, 23, 5.))) + .30 * unit(soft))
    bed("leaves", .3 * unit(fill(field, 18)) + unit(band(np.resize(ring(leaf), (LONG + 2) * SR), 350, 12000)))
    bed("cold", unit(level(band(fill(a), 90, 950))) + .8 * unit(level(band(fill(b, 21, 6.), 90, 900))))
    bed("dry", .55 * unit(level(band(fill(sand), 110, 800))) + .75 * unit(hiss(2200, 9500, 9000)))
    # reeds: only the dry top of them, stalks that tick against each other, and a slow breath through the whole bank
    reed = band(load(411846), 3600, 13000); t = np.arange(LONG * SR) / SR / LONG * 2 * np.pi
    slow = 10 ** ((3.2 * np.sin(2 * t + .4) + 1.6 * np.sin(3 * t + 2.)) / 20)
    bed("reeds", unit(np.resize(ring(level(reed)), (LONG + 2) * SR)) + .22 * unit(hiss(2600, 7000, 45)) + .10 * unit(fill(field)), -31., slow)
    bed("cave", unit(hall(level(band(fill(b, 30), 45, 260)), 3., 400, 1.)[:(LONG + 2) * SR]), -38.)
    # three drips off one tape, and two of them again as heavier drops in a wider hall
    x = band(load(249806), 700, 12000); e = swell(x, .01); at = []
    for p in np.argsort(-e):
        if len(at) == 3: break
        if .02 * SR < p < len(x) - .3 * SR and all(abs(p - q) > .35 * SR for q in at): at.append(p)
    for n, (p, step, far) in enumerate([(at[0], 20, .45), (at[1], 20, .5), (at[2], 20, .6), (at[1], 29, .7), (at[2], 26, .9)]):
        y = x[p - int(.012 * SR):p + int(.22 * SR)].copy(); k = int(.12 * SR); y[-k:] *= np.linspace(1, 0, k) ** 2; y[:200] *= np.linspace(0, 1, 200)
        y = resample_poly(y, step, 20); y = hall(np.r_[y, np.zeros(int(.2 * SR))], 2.4, 3200, far)[:int(2.4 * SR)]; y = np.r_[y, np.zeros(max(int(2.4 * SR) - len(y), 0))]
        y *= np.cos(np.linspace(0, np.pi / 2, len(y))) ** 1.5; y *= 10 ** ((-31 - loudness(y)) / 20); save("drip_%d" % n, np.tanh(y / .8) * .8)


main()
