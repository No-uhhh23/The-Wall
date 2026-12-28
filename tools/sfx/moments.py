"""Builds audio/sfx/moments/*.ogg: the bells of the best moments, all one family.

    pip install numpy scipy soundfile
    python tools/sfx/moments.py <repo folder>

Struck bars of one instrument, made here. Only tonic, fifth and octave (the climb that
opens the Wall motif, 5 1'), so they fit a major and a minor song alike; written on C,
Moments (scripts/audio/moments.gd) moves them into the key the music is in.
"""
import os, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt, fftconvolve

SR = 44100
OUT = os.path.join(sys.argv[1], "audio/sfx/moments")
rng = np.random.default_rng(80)
C = 261.626
G3, C4, G4, C5, G5, C6 = C * .75, C, C * 1.5, C * 2, C * 3, C * 4


def band(x, lo=None, hi=None):
    for f, k in ((lo, "high"), (hi, "low")):
        if f: x = sosfiltfilt(butter(2, f, k, fs=SR, output="sos"), x)
    return x


def bar(f, long, secs, soft=.0):
    """One struck bar: a warm ground tone, two others that go sooner, felt on the hammer."""
    t = np.arange(int(secs * SR)) / SR; x = np.zeros(len(t))
    for m, a, d in ((1, 1., 1.), (2, .34, .6), (2.76, .20 * (1 - soft), .32), (5.4, .07 * (1 - soft), .14), (.5, .16, 1.2)):
        for off in (-.18, .18): x += .5 * a * np.sin(2 * np.pi * (f * m + off * m) * t + rng.random() * .4) * np.exp(-t * 6.9 / (long * d))
    tap = band(rng.normal(size=len(t)), 700, 4500) * np.exp(-t * 130) * .10 * (1 - soft)
    return (x + tap) * np.minimum(t * (90 if soft > .4 else 260), 1)


def hall(x, secs, wet, dark=3800):
    t = np.arange(int(secs * SR)) / SR; ir = band(rng.normal(size=(len(t))) * np.exp(-t * 6.9 / secs), 150, dark); ir /= np.sqrt((ir ** 2).sum())
    w = fftconvolve(x, ir); out = w * wet; out[:len(x)] += x; return out


def lay(secs, notes):
    x = np.zeros(int(secs * SR))
    for at, f, long, gain, soft in notes:
        y = bar(f, long, secs - at, soft) * gain; a = int(at * SR); x[a:a + len(y)] += y[:len(x) - a]
    return x


def save(name, x, peak=.8):
    n = len(x); x = x / abs(x).max() * peak; k = int(.35 * n); x[-k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    os.makedirs(OUT, exist_ok=True); sf.write(f"{OUT}/{name}.ogg", x.astype(np.float32), SR, format="OGG", subtype="VORBIS", compression_level=.5)
    print(name, "%.1f s, %.0f kB" % (n / SR, os.path.getsize(f"{OUT}/{name}.ogg") / 1e3))


save("quest", hall(lay(1.5, [(0, G4, 1.6, .8, .1), (.30, C5, 2.4, 1., .1)]), 1.1, .22)[:int(2.0 * SR)])
save("level", hall(lay(2.2, [(0, C5, 1.8, .8, 0), (.17, G5, 2.0, .85, 0), (.34, C6, 2.8, .9, 0), (.34, C4, 2.8, .5, .3)]), 1.6, .26)[:int(2.8 * SR)])
save("home", hall(lay(2.8, [(0, G3, 2.6, .7, .6), (.55, C4, 3.2, 1., .6), (.55, G4, 2.8, .35, .7)]), 2.0, .35)[:int(3.4 * SR)])
great = [(0, C / 4, 6., 1., .3), (0, C / 2, 5., .9, .2), (.16, G3, 4.5, .7, .2), (.34, C4, 4.5, .75, .15), (.54, G4, 4., .6, .1), (.80, C5, 4., .55, .1)]
save("chapter", hall(lay(3.4, great), 2.6, .34)[:int(4.4 * SR)])
save("seal", hall(lay(3.4, [(a * .8, f * .5 if f > C / 3 else f, l, g, min(s + .15, .5)) for a, f, l, g, s in great] + [(.95, G4, 4., .45, .1), (1.15, C5, 4., .5, .1), (.05, C4 / 2, 4.6, .55, .2), (.12, G3, 4.4, .75, .2), (.12, C4, 4.2, .5, .2)]), 3., .42, 3000)[:int(4.6 * SR)])
t = np.arange(int(.5 * SR)) / SR; steel = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, d in ((2093, 16), (3139, 22), (4710, 30), (6280, 40))) * .16 + band(rng.normal(size=len(t)), 1500, 9000) * np.exp(-t * 90) * .3
won = lay(1.8, [(.05, C4, 2.4, .9, 0), (.05, G4, 2.2, .7, 0), (.05, C5, 2.4, .8, 0), (.05, C / 2, 2.4, .7, .2)]); won[:len(steel)] += steel
save("won", hall(won, 1.4, .22)[:int(2.4 * SR)])
save("lost", band(hall(lay(1.4, [(0, C / 2, 1.3, 1., .8), (0, C / 4, 1.5, .6, .8)]), .9, .2, 900)[:int(1.8 * SR)], None, 650))
