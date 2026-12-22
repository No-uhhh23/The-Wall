"""Makes the sounds of Lily's shop: audio/sfx/alchemy/<name>_<n>.ogg.

    python tools/sfx/alchemy.py <folder with the unpacked sound packs>

Recordings are cut from the CC0 packs listed in audio/sfx/alchemy/CREDITS.md;
the bells are struck here (modal synthesis), so they are ours. Needs numpy,
scipy and soundfile.
"""
import os
import sys

import numpy as np
import soundfile as sf
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio", "sfx", "alchemy")
SRC = sys.argv[1]
rng = np.random.default_rng(7)
_files = {}
for d, _, names in os.walk(SRC):
    for n in names:
        if n.lower().endswith((".ogg", ".wav")) and not n.startswith("._"):
            _files.setdefault((os.path.basename(d) if n.startswith("splash_") else "") + n, os.path.join(d, n))
            _files.setdefault(n, os.path.join(d, n))


def load(name):
    x, r = sf.read(_files[name])
    if x.ndim > 1:
        x = x.mean(1)
    return resample_poly(x, SR, r) if r != SR else x


def band(x, lo=None, hi=None, order=2):
    if lo:
        x = sosfilt(butter(order, lo, "highpass", fs=SR, output="sos"), x)
    if hi:
        x = sosfilt(butter(order, hi, "lowpass", fs=SR, output="sos"), x)
    return x


def pitch(x, k):
    """Faster and higher (k > 1) or slower and lower."""
    n = int(len(x) / k)
    return np.interp(np.arange(n) * k, np.arange(len(x)), x)


def trim(x, start=0.0, long=None, fade=0.02):
    on = np.argmax(np.abs(x) > 0.02 * np.abs(x).max())
    x = x[max(0, on - 60) + int(start * SR):]
    if long:
        x = x[:int(long * SR)]
    n = min(len(x), int(fade * SR))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    x[:40] *= np.linspace(0, 1, 40)[:len(x[:40])]
    return x


def room(x, wet=0.16, long=0.5, tone=4200):
    """A small wooden room round a sound."""
    n = int(long * SR)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t * 6.9 / long)
    ir[:int(0.006 * SR)] = 0
    ir = band(ir, 220, tone)
    ir /= np.sqrt((ir ** 2).sum())
    y = np.concatenate([x, np.zeros(n)])
    w = fftconvolve(x, ir)
    y[:len(w)] += wet * w
    return y


def add(a, b, at=0.0, gain=1.0):
    i = int(at * SR)
    n = max(len(a), i + len(b))
    y = np.zeros(n)
    y[:len(a)] += a
    y[i:i + len(b)] += b * gain
    return y


def save(name, n, x, peak=0.8):
    x = x / np.abs(x).max() * peak
    end = np.nonzero(np.abs(x) > 0.0012)[0][-1]
    x = x[:end + 1]
    k = min(len(x), 400)
    x[-k:] *= np.linspace(1, 0, k)
    sf.write(os.path.join(OUT, f"{name}_{n}.ogg"), x.astype(np.float32), SR, format="OGG", subtype="VORBIS")


def loop(name, n, x, seam=0.5, peak=0.6):
    k = int(seam * SR)
    a, b = x[:k], x[-k:]
    w = np.linspace(0, 1, k)
    body = np.concatenate([a * np.sqrt(w) + b * np.sqrt(1 - w), x[k:-k]])
    body = body / np.abs(body).max() * peak
    sf.write(os.path.join(OUT, f"{name}_{n}.ogg"), body.astype(np.float32), SR, format="OGG", subtype="VORBIS")


def grains(sources, long, density, grain=(0.018, 0.05), lo=300, hi=5200, shape=None):
    """Many tiny pieces of recorded stone or leaf, laid over each other."""
    y = np.zeros(int(long * SR) + SR // 4)
    for _ in range(int(density * long)):
        s = sources[rng.integers(len(sources))]
        g = int(rng.uniform(*grain) * SR)
        i = rng.integers(0, max(1, len(s) - g))
        piece = pitch(s[i:i + g], rng.uniform(0.75, 1.3))
        piece = piece * np.hanning(len(piece))
        at = rng.uniform(0, long)
        k = shape(at / long) if shape else 1.0
        j = int(at * SR)
        rms = np.sqrt((piece ** 2).mean()) + 1e-4
        y[j:j + len(piece)] += piece / max(rms, 0.02) * k * rng.uniform(0.4, 1.0)
    return band(y, lo, hi)


def bell(f, long=2.2, bright=1.0, hard=0.6):
    """A small glass bell: a few modes that ring and die at their own pace."""
    t = np.arange(int(long * SR)) / SR
    y = np.zeros_like(t)
    for k, (ratio, amp, die) in enumerate([(1.0, 1.0, 1.0), (2.0, 0.32, 1.5), (2.76, 0.42 * bright, 2.3), (4.07, 0.16 * bright, 3.1),
                                           (5.40, 0.20 * bright, 4.6), (8.93, 0.09 * bright, 8.0)]):
        if f * ratio > 15000:
            continue
        for d in (-0.4, 0.4):       # each mode is really two, a hair apart: the shimmer
            y += 0.5 * amp * np.sin(2 * np.pi * (f * ratio + d * (1 + k * 0.5)) * t + rng.uniform(0, 6)) * np.exp(-t * die * 3.2 / long * 2.0)
    n = int(0.004 * SR)
    y[:n] *= np.linspace(0, 1, n)
    tick = band(rng.standard_normal(int(0.01 * SR)), 3000, 9000) * np.linspace(1, 0, int(0.01 * SR))
    return add(y, tick, 0, 0.05 * hard)


def note(semi):
    return 440.0 * 2 ** (semi / 12.0)


def main():
    os.makedirs(OUT, exist_ok=True)
    # pestle on stone, with leaves giving way under it
    stone = [load(f"stones_0{i}.ogg") for i in (1, 2, 3, 4)] + [load("item_stone_01.ogg")]
    leaf = [load(f"paper_0{i}.ogg") for i in (1, 3, 4)]
    swell = lambda u: np.sin(np.pi * u) ** 0.7
    for n in range(1, 7):
        y = grains(stone, 0.26, 420, lo=260, hi=3600, shape=swell)
        y = add(y, grains(leaf, 0.24, 150, lo=900, hi=6500, shape=swell), 0.01, 0.45)
        save("grind", n, room(y, 0.08, 0.25), 0.75)
    # things dropped in the pot
    for n, (p, s) in enumerate([("splash_09.ogg", 1.0), ("splash_10.ogg", 1.0), ("plop_01.ogg", 0.85), ("plop_02.ogg", 0.8)], 1):
        y = trim(load(p), 0, 0.45)
        y = add(pitch(y, s), trim(band(load(f"splash_1{n}.ogg"), 500, 6000), 0, 0.5, 0.2), 0.03, 0.25)
        save("plop", n, room(y, 0.14, 0.4))
    # single bubbles
    for n, (p, s) in enumerate([("pop.ogg", 1.0), ("pop.ogg", 0.8), ("pop.ogg", 1.25), ("bubble_02.ogg", 1.1), ("bubble_01.ogg", 1.0)], 1):
        save("bubble", n, room(pitch(trim(load(p), 0, 0.4), s), 0.12, 0.3), 0.7)
    # the pot on the boil, the fire under it, the pour: loops
    boil = load("loop_bubbles_02.ogg")
    boil2 = load("loop_bubbles_1.ogg")
    m = min(len(boil), len(boil2) * 2)
    loop("boil", 1, boil[:m] + 0.7 * np.tile(boil2, 2)[:m] + 0.10 * band(rng.standard_normal(m), 200, 900))
    long = 7 * SR
    t = np.arange(long) / SR
    fire = band(np.cumsum(rng.standard_normal(long)) * 0.02, 60, 420) * (1 + 0.35 * np.sin(2 * np.pi * 0.6 * t) * np.sin(2 * np.pi * 0.23 * t))
    fire = fire / np.abs(fire).max() * 0.35 + band(rng.standard_normal(long), 500, 2600) * 0.012
    for _ in range(95):
        k = int(rng.uniform(0.002, 0.014) * SR)
        c = rng.standard_normal(k) * np.exp(-np.linspace(0, 6, k))
        i = rng.integers(0, long - k - 1)
        fire[i:i + k] += band(c, rng.uniform(700, 2500)) * rng.uniform(0.05, 0.55) ** 1.6
    loop("fire", 1, fire)
    w = load("loop_water_03.ogg")
    loop("pour", 1, band(w, 350, 7000) + 0.4 * band(load("loop_water_01.ogg")[:len(w)], 300, 5000)[:len(w)] if len(load("loop_water_01.ogg")) >= len(w)
         else band(w, 350, 7000), 0.4, 0.7)
    # cork, glass, page, shop door
    pop = trim(load("pop.ogg"), 0, 0.2)
    for n, s in enumerate((0.9, 1.05), 1):
        y = add(pitch(pop, s) * 6, trim(load(f"item_wood_0{n}.ogg"), 0, 0.2), 0.0, 0.35)
        save("cork", n, room(y, 0.16, 0.3))
    for n, p in enumerate(("glass_01.ogg", "glass_03.ogg", "sfx100v2_glass_04.ogg"), 1):
        save("clink", n, room(trim(band(load(p), 400, 9000), 0, 0.6, 0.2), 0.14, 0.4), 0.6)
    for n, p in enumerate(("book_01.ogg", "book_03.ogg", "book_04.ogg", "bookFlip2.ogg"), 1):
        save("page", n, room(trim(load(p), 0, 0.9, 0.1), 0.08, 0.25), 0.7)
    for n in (1, 2):
        y = trim(load(f"doorOpen_{n}.ogg"), 0, 0.9, 0.3) * 0.5
        for k, (at, f, g) in enumerate([(0.10, 2093, 1.0), (0.22, 2349, 0.8), (0.31, 2093, 0.7), (0.45, 2349, 0.5), (0.62, 2093, 0.35)]):
            y = add(y, bell(f * (1 + 0.004 * n), 1.3, 1.2), at + 0.01 * n * k, 0.16 * g)
        save("door", n, room(y, 0.2, 0.7), 0.7)
    # air: something thrown, and the bellows breathing out over a creak of leather
    for n, p in enumerate(("sfx100v2_air_03.ogg", "sfx100v2_air_02.ogg"), 1):
        save("whoosh", n, band(trim(load(p), 0, 0.4, 0.2), 250, 3800), 0.5)
    for n in (1, 2, 3):
        long = int(0.62 * SR)
        u = np.linspace(0, 1, long)
        env = np.clip(u / 0.12, 0, 1) * np.clip((1 - u) / 0.6, 0, 1) ** 1.4
        air = band(rng.standard_normal(long), 260, 1500) * env + 0.35 * band(rng.standard_normal(long), 1500, 4200) * env ** 2
        y = add(air, trim(load(["handleSmallLeather.ogg", "handleSmallLeather2.ogg", "cloth2.ogg"][n - 1]), 0, 0.3), 0.0, 2.0)
        save("bellows", n, room(y, 0.1, 0.3), 0.7)
    # the spoon through the brew
    for n, p in enumerate(("splash_06.ogg", "splash_13.ogg", "splash_15.ogg", "splash_08.ogg"), 1):
        x = pitch(trim(load(p), 0, 0.4, 0.2), 0.72)
        u = np.linspace(0, 1, len(x))
        save("stir", n, room(band(x * np.sin(np.pi * u) ** 0.8, 160, 2600), 0.1, 0.3), 0.55)
    # bells: a good step, a flat one, and the one for a masterwork or a gift
    for n, notes in enumerate(((3, 7, 10), (3, 10, 15), (5, 10, 14)), 1):
        y = np.zeros(10)
        for k, s in enumerate(notes):
            y = add(y, bell(note(s + 12), 1.8), k * 0.07, 0.8 - 0.12 * k)
        save("chime", n, room(y, 0.35, 1.3, 6500), 0.6)
    y = add(bell(note(3), 0.7, 0.3, 0.2), bell(note(2), 0.7, 0.3, 0.2), 0.12, 0.8)
    save("dull", 1, room(band(y, None, 1800), 0.12, 0.4), 0.55)
    y = np.zeros(10)
    for k, s in enumerate((-9, 3, 7, 10, 14, 15, 19, 22, 27)):
        y = add(y, bell(note(s + 12), 3.4, 0.9, 0.4), k * 0.085, 0.85 * 0.93 ** k)
    for k in range(26):             # dust falling after it
        y = add(y, bell(note(rng.choice([27, 31, 34, 38, 39]) + 12), 1.0, 0.5, 0.2), 0.8 + rng.uniform(0, 1.6), 0.05 * rng.uniform(0.3, 1))
    save("wonder", 1, room(y, 0.5, 2.2, 7000), 0.7)


main()
