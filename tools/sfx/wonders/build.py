"""Makes the sounds of the wonders beyond the Wall (audio/wonders/*.ogg) from nothing:
filtered noise, struck-metal partials and slow sung glides in a big empty room.
Needs numpy, scipy and ffmpeg:   python tools/sfx/wonders/build.py [names]"""
import subprocess, sys, os, tempfile
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.io import wavfile
R = 32000; OUT = os.path.join(os.path.dirname(__file__), "../../../audio/wonders")
rng = np.random.default_rng(7)
T = lambda s: np.arange(int(s * R)) / R
noise = lambda s: rng.normal(size=int(s * R))
def band(x, lo, hi, o=2): return sosfilt(butter(o, [max(lo, 5) / (R / 2), min(hi, R * .49) / (R / 2)], 'band', output='sos'), x)
def low(x, f, o=2): return sosfilt(butter(o, f / (R / 2), output='sos'), x)
def env(t, a, d, p=1.): return np.minimum(t / a, 1) ** p * np.exp(-np.maximum(t - a, 0) / d)
def curve(t, pts): x, y = zip(*pts); return np.interp(t, x, y)
def smooth(x, s): n = int(s * R); k = np.hanning(n); return np.convolve(np.pad(x, n, 'edge'), k / k.sum(), 'same')[n:-n]
def room(x, s=2.5, wet=.35, dull=2500, pre=.02):
    n = int(s * R); ir = low(rng.normal(size=n) * np.exp(-np.arange(n) / R * 6.9 / s), dull); ir[:int(pre * R)] = 0; ir /= np.sqrt((ir ** 2).sum())
    y = fftconvolve(np.pad(x, (0, n)), ir)[:len(x) + n]; return np.pad(x, (0, n)) * (1 - wet) + y * wet
def phase(f): return 2 * np.pi * np.cumsum(f) / R

def breath(out):
    t = T(4.4 if out else 3.9); e = curve(t, [(0, 0), (.9, .8), (2.0, 1), (3.1, .45), (4.4, 0)] if out else [(0, 0), (1.2, .55), (2.7, 1), (3.4, .5), (3.9, 0)]); e = smooth(e, .5)
    n = noise(t[-1] + 1 / R)[:len(t)]; flut = 1 + .22 * smooth(noise(len(t) / R)[:len(t)], .05) * 9
    x = band(n, 70, 260) * 1.6 + band(n, 260, 720) * .5 + band(n, 700, 1700) * .10
    x += np.sin(phase(curve(t, [(0, 42), (2, 47 if not out else 36), (4.4, 31)]))) * .35 * (1 if out else .4) * (1 + .5 * smooth(noise(len(t) / R)[:len(t)], .03) * 7)
    return room(x * e * flut, 1.6, .25, 900)
def groan(k):
    t = T(6); f = curve(t, [(0, 58), (1.5, 66), (3, 61), (4.4, 74), (6, 55)]) * (1 + .012 * smooth(noise(6), .08) * 12); x = 0
    for m, a in ((1, 1), (2.03, .6), (2.97, .5), (4.1, .3), (5.35, .22), (7.7, .12), (11.2, .06)): x = x + np.sin(phase(f * m) + m) * a
    stick = np.maximum(smooth(noise(6), .02) * 9, 0) ** 1.5; e = smooth(curve(t, [(0, 0), (.8, .7), (2.4, .35), (3.8, 1), (5.2, .3), (6, 0)]), .3)
    return room(x * e * (.35 + stick) + band(noise(6), 300, 1400) * e * stick * .10, 4.0, .5, 1800)
def knock():
    t = T(3.5); x = 0
    for f, a, d in ((61, 1, 1.1), (97.3, .8, .9), (163, .6, .8), (271, .42, .6), (415, .3, .45), (688, .2, .3), (1120, .12, .18), (1893, .06, .1)): x = x + np.sin(2 * np.pi * f * t + a) * a * np.exp(-t / d)
    return room((x + band(noise(3.5), 80, 2200) * np.exp(-t / .018) * 2) * np.minimum(t / .002, 1), 4.5, .4, 2200)
def lid():
    t = T(3.4); e = smooth(curve(t, [(0, 0), (.3, .7), (1.6, 1), (2.8, .4), (3.4, 0)]), .2); x = band(noise(3.4), 28, 110) * 2.2 * e
    for _ in range(46): i = int(rng.uniform(.1, 3.) * R); n = int(rng.uniform(.01, .05) * R); s = band(rng.normal(size=n + 400), 200, 1500)[:n] * np.exp(-np.arange(n) / n * 5); x[i:i + n] += s * rng.uniform(.1, .5)
    wet = band(noise(3.4), 500, 1300) * np.maximum(smooth(noise(3.4), .012) * 8, 0) ** 2 * curve(t, [(0, 0), (1.2, 0), (1.6, .3), (2.2, 0), (3.4, 0)])
    return room(x + wet, 1.4, .2, 1200)
def tear():
    t = T(2.2); x = 0
    for f, s in ((620, 0), (930, .06), (1395, .13)): u = np.maximum(t - s, 0); x = x + np.sin(2 * np.pi * f * u * (1 - .04 * np.exp(-u * 9))) * np.minimum(u / .012, 1) * np.exp(-u / .5) * .4
    return room(x, 2.6, .5, 5000)
def drag():
    t = T(1.5); e = smooth(curve(t, [(0, 0), (.12, 1), (.9, .7), (1.35, .8), (1.5, 0)]), .06); g = np.maximum(smooth(noise(1.5), .006) * 5, 0) ** 1.4
    return room((band(noise(1.5), 90, 420) * 1.2 + band(noise(1.5), 700, 2600) * .35) * e * (.2 + g), .9, .22, 2600)
def song(k):
    L = (9, 8, 10)[k]; t = T(L); P = ([(0, 92), (2, 128), (4.2, 118), (6, 164), (9, 84)], [(0, 150), (2.5, 139), (3.4, 186), (5.6, 124), (8, 110)], [(0, 74), (3, 82), (5, 123), (7, 117), (10, 69)])[k]
    f = smooth(curve(t, P), .9) * (1 + .010 * np.sin(2 * np.pi * 4.6 * t) * curve(t, [(0, 0), (L * .5, 1), (L, .3)])); e = smooth(curve(t, [(0, 0), (1.2, .8), (L * .45, 1), (L * .8, .5), (L, 0)]), .6)
    x = 0
    for m, a in ((1, 1), (2, .42), (3, .20), (4, .08), (1.5, .16)): x = x + np.sin(phase(f * m) + m * 2) * a * (1 + .2 * np.sin(2 * np.pi * (.3 + .13 * m) * t))
    return room(x * e + band(noise(L), 200, 900) * e * .04, 6.5, .62, 1700)
def wstep():
    t = T(2.4); return room((np.sin(phase(26 + 44 * np.exp(-t / .07))) * np.exp(-t / .42) + low(noise(2.4), 160) * 3 * np.exp(-t / .16) + band(noise(2.4), 200, 700) * .10 * np.exp(-np.maximum(t - .05, 0) / .4)) * np.minimum(t / .02, 1), 4, .5, 420)
def wstop():
    t = T(6); f = smooth(curve(t, [(0, 47), (3, 44), (6, 33)]), .8); x = sum(np.sin(phase(f * m) + m) * a for m, a in ((1, 1), (1.498, .5), (2.01, .4), (3.03, .15)))
    e = smooth(curve(t, [(0, 0), (1.6, 1), (3.6, .7), (6, 0)]), .7); return room((x + band(noise(6), 90, 380) * .7 * (1 + np.sin(2 * np.pi * 11 * t) * .5)) * e, 6, .55, 700)
def hush():
    t = T(3.2); x = band(noise(3.2), 250, 1900) * np.exp(-((t - .16) / .10) ** 2) * 1.2; x += band(noise(3.2), 60, 260) * smooth(curve(t, [(0, 0), (.4, .3), (2.2, .55), (3.2, 0)]), .3) * .5
    for _ in range(34): i = int(rng.uniform(1.1, 2.6) * R); u = T(.25); f = rng.uniform(1700, 4200); s = (np.sin(2 * np.pi * f * u) + .6 * np.sin(2 * np.pi * f * 2.41 * u)) * np.exp(-u / rng.uniform(.02, .06)); x[i:i + len(u)] += s * rng.uniform(.02, .09)
    return room(x, 1.2, .25, 3500)
def murmur():
    L = 6; t = T(L); x = np.zeros(len(t))
    for v in range(6):
        f0 = rng.uniform(95, 210); syl = np.maximum(smooth(noise(L), .09) * 14 + rng.uniform(-.6, .2), 0); syl = np.minimum(smooth(syl, .05), 1.4)
        src = sum(np.sin(phase(f0 * m * (1 + .05 * smooth(noise(L), .25) * 25))) / m for m in range(1, 9)); a, b = rng.uniform(350, 650), rng.uniform(900, 1500)
        x += (band(src, a * .8, a * 1.25) + .5 * band(src, b * .85, b * 1.2)) * syl
    for _ in range(9): i = int(rng.uniform(.4, 5.2) * R); u = T(.3); f = rng.uniform(2100, 3900); x[i:i + len(u)] += (np.sin(2 * np.pi * f * u) + .5 * np.sin(2 * np.pi * f * 2.7 * u)) * np.exp(-u / .05) * .25
    return room(low(x, 1500) * smooth(curve(t, [(0, 0), (1, 1), (5, 1), (6, 0)]), .5), 1.8, .45, 1500)
ALL = {"breath_in": lambda: breath(False), "breath_out": lambda: breath(True), "chain_groan": lambda: groan(0), "chain_knock": knock, "lid": lid, "tear": tear, "stone_drag": drag,
       "drifter_0": lambda: song(0), "drifter_1": lambda: song(1), "drifter_2": lambda: song(2), "walker_step": wstep, "walker_stop": wstop, "table_hush": hush, "table_murmur": murmur}
if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        x = ALL[n](); x = x - x.mean(); k = int(.25 * R); x[-k:] *= np.linspace(1, 0, k) ** 2; x = x / np.abs(x).max() * .75
        w = tempfile.mktemp(".wav"); wavfile.write(w, R, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, n + ".ogg")], check=True); os.remove(w); print(n, round(len(x) / R, 1), "s")
