"""The layers laid over a blow: what it met, the deep air of great weapons, a
stamping foot, and the fighters' breath. Adds to audio/combat (see CREDITS.md).

python3 -I impacts.py <download dir> <audio/combat>
The download dir holds one folder per OpenGameArt page, named like the page.
"""
import glob, os, sys
import numpy as np
import soundfile as sf
from scipy.signal import resample_poly, butter, sosfilt
from math import gcd

SR = 44100
DL, OUT = sys.argv[1], sys.argv[2]
rng = np.random.default_rng(23)


def load(pattern):
    x, sr = sf.read(sorted(glob.glob(os.path.join(DL, pattern), recursive=True))[0], always_2d=True)
    x = x.mean(axis=1)
    g = gcd(sr, SR)
    x = resample_poly(x, SR // g, sr // g) if sr != SR else x
    e = np.abs(x)
    on = np.where(e > e.max() * 0.06)[0]
    x = x[max(on[0] - 60, 0):]
    return x / (np.abs(x).max() + 1e-9)


def pitch(x, k):
    n = int(len(x) / k)
    return np.interp(np.arange(n) * k, np.arange(len(x)), x)


def band(x, lo=None, hi=None):
    if lo:
        x = sosfilt(butter(2, lo, "high", fs=SR, output="sos"), x)
    if hi:
        x = sosfilt(butter(2, hi, "low", fs=SR, output="sos"), x)
    return x


def mix(sec, *parts):
    n = int(sec * SR)
    out = np.zeros(n)
    for gain, x, at in parts:
        a = int(at * SR)
        m = min(n - a, len(x))
        out[a:a + m] += gain * x[:m]
    f = int(min(0.12, sec * 0.4) * SR)
    out[-f:] *= np.linspace(1, 0, f) ** 2
    return out


def thump(f0, f1, sec, sharp=7.0):
    t = np.arange(int(sec * SR)) / SR
    f = f1 + (f0 - f1) * np.exp(-t * 26)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * sharp / sec) * np.minimum(t / 0.002, 1)


def air(sec, low, high, peak=0.55):
    """A weapon passing: noise whose pitch rises and falls with its speed."""
    n = int(sec * SR)
    t = np.linspace(0, 1, n)
    sp = np.where(t < peak, np.sin(np.minimum(t / peak, 1) * np.pi / 2) ** 2.2, np.cos(np.clip(t - peak, 0, 1) / (1 - peak) * np.pi / 2) ** 1.6)
    out = np.zeros(n)
    noise = rng.standard_normal(n)
    bands = np.geomspace(low, high, 7)
    for i, f in enumerate(bands):
        b = sosfilt(butter(2, [f * 0.8, f * 1.25], "band", fs=SR, output="sos"), noise)
        b /= np.abs(b).max() + 1e-9
        out += b * np.exp(-((sp * 6.0 - i) / 1.6) ** 2) * sp
    flutter = 1 + 0.25 * np.sin(2 * np.pi * (17 + 9 * sp) * t * sec)
    return out * flutter / (np.abs(out).max() + 1e-9)


def save(name, i, x, peak=0.9):
    x = np.tanh(x / (np.abs(x).max() + 1e-9) * 1.35)
    x = x / np.abs(x).max() * peak
    x[:30] *= np.linspace(0, 1, 30)
    sf.write(os.path.join(OUT, "%s_%d.wav" % (name, i)), x, SR, subtype="PCM_16")


BF, MW = "75-cc0-breaking-falling-hit-sfx/**/bfh1_%s.ogg", "100-cc0-metal-and-wood-sfx/**/%s.ogg"
WC, SW = "35-wooden-crackshitsdestructions/**/%s*", "20-sword-sound-effects-attacks-and-clashes/**/%s.ogg"

for i, (a, b, k) in enumerate([("rock_breaking_01", "rock_falling_08", 0.8), ("rock_falling_01", "rock_hit_01", 0.75), ("rock_breaking_02", "rock_falling_04", 0.7),
        ("rock_falling_02", "rock_falling_07", 0.85), ("rock_breaking_03", "rock_falling_06", 0.65)], 1):
    save("met_stone", i, mix(0.62, (0.9, pitch(load(BF % a), k), 0.004), (0.55, load(BF % b), 0), (0.7, thump(150, 62, 0.16), 0), (0.2, load(MW % "metal_hit_04"), 0)))
for i, (a, b) in enumerate([("glass_hit_01", "rock_falling_05"), ("glass_breaking_02", "rock_falling_06"), ("glass_breaking_05", "rock_hit_01"), ("glass_hit_02", "rock_falling_09")], 1):
    save("met_ice", i, mix(0.6, (0.75, pitch(load(BF % a), 0.82), 0), (0.6, pitch(load(BF % b), 0.9), 0.003), (0.55, thump(170, 80, 0.12), 0)), 0.8)
for i, (a, b, k) in enumerate([("impactwood07", "wood_breaking_01", 1.0), ("impactwood11", "wood_hit_04", 0.95), ("impactwood14", "wood_breaking_02", 1.0),
        ("impactwood13", "wood_hit_01", 0.85), ("impactwood23", "wood_breaking_01", 0.8)], 1):
    save("met_wood", i, mix(0.55, (0.9, pitch(load(WC % a), k), 0), (0.4, load(MW % b), 0.004), (0.4, thump(140, 70, 0.12), 0)))
for i, (a, b, k) in enumerate([("wood_hit_06", "wood_hit_03", 1.25), ("wood_hit_01", "wood_hit_04", 1.35), ("wood_breaking_01", "wood_hit_03", 1.4), ("wood_hit_02", "wood_hit_06", 1.2)], 1):
    save("met_bone", i, mix(0.4, (0.9, pitch(load(MW % a), k), 0), (0.55, pitch(load(MW % b), 1.15), 0.012), (0.45, thump(180, 90, 0.09), 0)), 0.85)
for i, (a, b) in enumerate([("metal_sheet_01", "sword_clash.5"), ("metal_sheet_02", "sword_clash.2"), ("metal_hit_01", "sword_clash.8"), ("metal_sheet_05", "sword_clash.7"), ("metal_hit_03", "sword_clash.4")], 1):
    save("met_plate", i, mix(0.55, (0.9, pitch(load(MW % a), 0.85), 0), (0.3, band(load(SW % b), None, 7500), 0), (0.6, thump(160, 75, 0.13), 0)))
# two blades that meet: the bite of the edges, then the steel sings
for i, (a, k, f) in enumerate([("sword_clash.2", 0.9, 0.8), ("sword_clash.8", 0.85, 0.72), ("sword_clash.4", 0.92, 0.88), ("sword_clash.6", 0.88, 0.66)], 1):
    ring = pitch(load("metal-impact-sounds/bing1.wav"), f)
    save("clash", i, mix(1.05, (0.9, band(pitch(load(SW % a), k), None, 9000), 0), (0.34, ring * np.exp(-np.arange(len(ring)) / SR * 3.5), 0.006), (0.5, thump(210, 95, 0.1), 0)))
for i in range(1, 7):
    save("swing_great", i, mix(0.52, (1.0, air(0.46 + 0.02 * (i % 3), 85, 900 + 60 * i, 0.3 + 0.03 * (i % 3)), 0), (0.35, air(0.4, 500, 3200, 0.34), 0.01)), 0.85)
for i in range(1, 6):
    save("swing_thrust", i, mix(0.24, (1.0, air(0.2, 700, 4200 + 200 * i, 0.35), 0)), 0.6)
for i, (a, b) in enumerate([("rock_falling_08", 78), ("rock_falling_04", 70), ("rock_falling_07", 84), ("rock_falling_02", 74), ("rock_hit_01", 66)], 1):
    save("stomp", i, mix(0.42, (1.0, thump(b * 1.9, b * 0.62, 0.2), 0), (0.75, band(pitch(load(BF % a), 0.55), None, 3200), 0.004),
        (0.5, band(rng.standard_normal(9000) * np.exp(-np.arange(9000) / 1500), 200, 1800) , 0)))


def voice(name, i, x, sec):
    x = band(x, 90, 9000)
    save(name, i, mix(min(sec, len(x) / SR), (1.0, x, 0)), 0.7)


men = "15-vocal-male-strainhurtpainjump-sounds/**/slightscream-%02d.flac"
for i, n in enumerate([1, 3, 6, 8, 11, 12], 1):
    voice("effort_m", i, pitch(load(men % n), 0.93), 0.4)
for i, n in enumerate([2, 7, 9, 13, 5], 1):
    voice("hurt_m", i, pitch(load(men % n), 0.93), 0.5)
x, sr = sf.read(glob.glob(os.path.join(DL, "female-hurt-grunts-groans/*.ogg"))[0], always_2d=True)
x = resample_poly(x.mean(axis=1), SR // gcd(sr, SR), sr // gcd(sr, SR))
w = int(0.04 * SR)
en = np.sqrt(np.convolve(x * x, np.ones(w) / w, "same"))
on = en > en.max() * 0.07
edges = np.flatnonzero(np.diff(on.astype(int)))
cuts = [(a, b) for a, b in zip(edges[::2], edges[1::2]) if b - a > 0.1 * SR]
cuts.sort(key=lambda c: c[1] - c[0])
print("woman's voice:", ["%.2f" % ((b - a) / SR) for a, b in cuts])
half = len(cuts) // 2
for k, group in (("effort_f", cuts[:half][:6]), ("hurt_f", cuts[half:][:5])):
    for i, (a, b) in enumerate(group, 1):
        voice(k, i, x[max(a - 900, 0): b + 2500] / np.abs(x[a:b]).max(), 0.7)
