"""Sounds of the hand-made places beyond the mountains, made from sine waves and
filtered noise: audio/places/<name>.ogg.   python3 tools/place_sounds.py [names]"""
import subprocess, sys, numpy as np
SR = 44100
rng = np.random.default_rng(7)
T = lambda s: np.arange(int(s * SR)) / SR

def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(f * np.exp(-(np.maximum(0, lo - q) / (lo * .3 + 1)) ** 2 - (np.maximum(0, q - hi) / (hi * .3 + 1)) ** 2), len(x))

def room(x, secs=2.2, wet=.35, dark=2600):
    n = band(rng.normal(size=int(secs * SR)), 80, dark) * np.exp(-T(secs) * 5 / secs)
    y = np.fft.irfft(np.fft.rfft(x, len(x) + len(n)) * np.fft.rfft(n, len(x) + len(n)))
    x = np.pad(x, (0, len(n))); return x / np.abs(x).max() + wet * y[:len(x)] / np.abs(y).max()

def ship_bell():
    t = T(6); out = 0
    for r, a, d in [(.5, .35, 4.5), (1, 1, 3.2), (1.19, .55, 2.6), (1.5, .3, 2.0), (2, .6, 1.8), (2.52, .25, 1.0), (3.01, .3, .8), (4.1, .2, .45), (5.4, .12, .25)]:
        out = out + a * np.exp(-t / d) * (np.sin(2 * np.pi * 311 * r * t) + .6 * np.sin(2 * np.pi * 311 * r * 1.0021 * t + 1))
    return room(out + band(rng.normal(size=len(t)), 900, 5000) * np.exp(-t * 90) * .25)

def sea_answer():
    t = T(9); env = np.clip(t / 2.2, 0, 1) ** 1.5 * np.clip((9 - t) / 4, 0, 1)
    f = 43 + 5 * np.sin(t * .55) - 1.2 * t; ph = 2 * np.pi * np.cumsum(f) / SR; slow = band(rng.normal(size=len(t)), 1, 5); slow /= np.abs(slow).max()
    x = sum(np.sin(ph * k + k) / k ** .8 * (1 + .5 * slow) for k in range(1, 9))
    return room((x + band(rng.normal(size=len(t)), 60, 260) * 1.5) * env, 4, .7, 700)

def hull_creak():
    t = T(2.6); out = np.zeros(len(t)); at = .1
    while at < 2.2:                                     # stick and slip, slowing down
        i = int(at * SR); n = min(1800, len(t) - i); k = T(n / SR)[:n]
        out[i:i + len(k)] += np.exp(-k * 260) * np.sin(2 * np.pi * (420 + 190 * np.sin(at * 2.4)) * k) * rng.uniform(.4, 1) * np.sin(np.pi * at / 2.4)
        at += (.012 + .016 * abs(np.sin(at * 1.7))) * rng.uniform(.8, 1.25)
    return room(band(out, 150, 2600), 1.2, .4, 1500)

def heart():
    t = T(1.6); hit = lambda a, f, g: g * np.exp(-np.maximum(t - a, 0) * 13) * (t > a) * np.sin(2 * np.pi * f * (t - a) * np.exp(-np.maximum(t - a, 0) * 2.2)) * np.clip((t - a) / .012, 0, 1)
    return room(hit(.05, 52, 1) + hit(.41, 61, .7) + .3 * hit(.05, 104, 1), 2.6, .5, 400)

def stack_note():
    t = T(3.4); env = np.clip(t / .35, 0, 1) ** 1.3 * np.clip((3.4 - t) / 1.9, 0, 1) ** 1.2; f = 220 * (1 + .006 * np.sin(2 * np.pi * 4.6 * t) * np.clip(t - .5, 0, 1) - .03 * np.exp(-t * 9))
    ph = 2 * np.pi * np.cumsum(f) / SR; air = band(rng.normal(size=len(t)), 150, 900)
    x = np.sin(ph) + .33 * np.sin(2 * ph + .4) + .12 * np.sin(3 * ph) + .05 * np.sin(4 * ph)
    return room((x + air / np.abs(air).max() * .55) * env, 3, .55, 1800)

ALL = {k: v for k, v in globals().items() if k in ("ship_bell", "sea_answer", "hull_creak", "heart", "stack_note")}
if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        x = ALL[n](); x = x / np.abs(x).max() * .8; x[-2000:] *= np.linspace(1, 0, 2000)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", f"audio/places/{n}.ogg"], input=x.astype("<f4").tobytes(), check=True)
