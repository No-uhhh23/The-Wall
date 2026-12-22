"""Builds audio/sfx/towns/*.ogg: what the three towns beyond the Wall sound like.

    pip install numpy scipy soundfile
    python tools/sfx/towns.py <folder with <freesound id>.wav> <repo folder>

The recordings are clips of FSD50K (huggingface.co/datasets/Fhrozen/FSD50k), all
CC0; see audio/sfx/towns/CREDITS.md. The watch drum and the Hark are made here.
Loops join their own start without a seam. Everything is equally loud: how loud
it is in the game is decided in scripts/beyond/towns/town_sound.gd.
"""
import os, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt, fftconvolve, resample_poly

SR = 44100
SRC, OUT = sys.argv[1], os.path.join(sys.argv[2], "audio/sfx/towns")
rng = np.random.default_rng(4)


def load(i, a=0., b=None):
    x, sr = sf.read(f"{SRC}/{i}.wav")
    x = x if x.ndim == 1 else x.mean(1)
    x = x if sr == SR else resample_poly(x, SR, sr)
    return x[int(a * SR):int(b * SR) if b else None].copy()


def band(x, lo=None, hi=None, n=2):
    for f, k in ((lo, "high"), (hi, "low")):
        if f: x = sosfiltfilt(butter(n, f, k, fs=SR, output="sos"), x)
    return x


def loop(x, secs, fade=1.6):
    """secs of x, over and over, each time joined under a slow crossfade; the end runs into the start."""
    f = int(min(fade, len(x) / SR / 3) * SR); n = int(secs * SR); out = np.zeros(n); w = np.sin(np.linspace(0, np.pi / 2, f)); at = 0
    piece = x.copy(); piece[:f] *= w; piece[-f:] *= w[::-1]; step = len(x) - f; k = max(1, round(n / step)); at = np.round(np.arange(k) * n / k).astype(int)
    if n / k > step: piece = np.r_[piece]; k += 1; at = np.round(np.arange(k) * n / k).astype(int)
    for a in at: np.add.at(out, (a + np.arange(len(piece))) % n, piece)
    return out


def even(x, db=-26., peak=.8):
    x = x * 10 ** (db / 20) / np.sqrt(np.mean(band(x, 120, 9000) ** 2) + 1e-12); m = abs(x).max()
    return np.tanh(x / peak) * peak if m > peak else x


def hall(x, secs, dark=2500):
    t = np.arange(int(secs * SR)) / SR; ir = band(rng.normal(size=len(t)) * np.exp(-t * 5 / secs), 120, dark); ir /= np.sqrt((ir ** 2).sum()); return fftconvolve(x, ir)


def save(name, x, q=.45):
    os.makedirs(OUT, exist_ok=True); sf.write(f"{OUT}/{name}.ogg", np.clip(x, -1, 1).astype(np.float32), SR, format="OGG", subtype="VORBIS", compression_level=1 - q); print(name, "%.1f s, %.0f kB, peak %.2f" % (len(x) / SR, os.path.getsize(f"{OUT}/{name}.ogg") / 1e3, abs(x).max()))


def drum(f0, secs=2.2):
    """A big slack skin, hit softly in the middle."""
    t = np.arange(int(secs * SR)) / SR; f = f0 * (1 + .35 * np.exp(-t * 26)); ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) * np.exp(-t * 3.4) + .5 * np.sin(1.59 * ph + .4) * np.exp(-t * 6.5) + .28 * np.sin(2.14 * ph) * np.exp(-t * 9) + .15 * np.sin(2.65 * ph) * np.exp(-t * 13)
    hit = band(rng.normal(size=len(t)), 90, 900) * np.exp(-t * 60) * .9; x = (x + hit) * np.minimum(t * 700, 1); w = hall(x, 1.6, 900)[:len(x)]
    return (x + .22 * w * abs(x).max() / abs(w).max()) * np.linspace(1, 0, len(x)) ** .5


def hark():
    """Something too large to have a throat, turning over under the water."""
    n = int(7.5 * SR); t = np.arange(n) / SR; f = 46 + 17 * np.sin(np.pi * np.clip(t / 7.5, 0, 1)) ** 2 + 2.5 * np.sin(t * 5.1 + np.sin(t * 2.3)); ph = 2 * np.pi * np.cumsum(f) / SR
    x = sum(np.sin(ph * k + k * k) * a for k, a in ((1, 1.), (2, .8), (3, .55), (4, .35), (5, .3), (7, .16), (9, .08))) * (1 + .3 * np.sin(2 * np.pi * 11 * t + 2 * np.sin(t * 3)))
    x = band(x, 35, 420) * np.sin(np.pi * np.clip(t / 7.5, 0, 1)) ** 1.4; x /= abs(x).max(); w = hall(x, 3., 500); x = np.r_[x, np.zeros(len(w) - n)] * .6 + w / abs(w).max(); return x * np.clip((len(x) - np.arange(len(x))) / SR, 0, 1)


def main():
    low = band(load(236285, .3, 6.6), 70, 1400); crack = band(load(429967), 500, 9000); c = loop(low, 24) / low.std() + .35 * loop(crack, 24) / crack.std(); t = np.arange(len(c)) / SR
    save("burning", even(c * (1 + .22 * np.sin(2 * np.pi * t / 6.))))
    save("bees", even(loop(band(load(400393), 110, 5000), 12)))
    save("reeds", even(loop(band(load(411846, .2, 9.9), 180, 12000), 26)))
    save("lapping", even(loop(band(load(431627, 2, 25), 200, 4200), 22)))
    save("rigging", even(loop(band(load(179900, .3, 11.2), 90, 6500), 21)))
    s = band(load(388408, .3, 20), 90, 2600); s = np.r_[s, np.zeros(SR * 3)]; w = hall(s, 3.5, 1800)[:len(s)]; save("ghost_surf", even(loop(.45 * s / s.std() + w / w.std(), 34, 3.)))
    for i, f in enumerate((58., 54.)): save("watch_drum_%d" % i, even(drum(f), -20, .85))
    save("hark", even(hark(), -20, .85))
    x = load(280205); e = np.convolve(abs(x), np.ones(2000) / 2000, "same"); done = 0
    for p in np.argsort(-e[::4000]) * 4000:
        if done < 3 and p > SR * .4 and p < len(x) - SR and all(abs(p - q) > SR for q in (main.__dict__.setdefault("at", []))):
            main.at.append(p); y = band(x[p - int(.25 * SR):p + int(.7 * SR)], 60, 5000); y *= np.hanning(len(y)) ** .5; save("canvas_%d" % done, even(y, -24)); done += 1
    b = load(353233); b = resample_poly(b, 5, 4); w = hall(b, 2.5, 4000)[:len(b)]; b = b / abs(b).max() + .25 * w / abs(w).max(); save("ship_bell", even(b * np.linspace(1, 0, len(b)) ** .4, -26))
    k = band(load(13837), 150, 7000); save("creak", even(resample_poly(k, 7, 5), -26))


main()
