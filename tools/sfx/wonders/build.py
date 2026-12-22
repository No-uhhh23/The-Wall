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
def ring(t, parts): return sum(np.sin(2 * np.pi * f * t + f) * a * np.exp(-t / d) for f, a, d in parts)
def ship_bell():
    t = T(5); x = ring(t, ((392, 1, 1.6), (789, .55, 1.2), (941, .5, .9), (1180, .3, .7), (1595, .28, .5), (2110, .16, .3), (3160, .08, .12), (393.3, .5, 1.5))); u = np.maximum(t - .62, 0); x = x + .5 * np.interp(t - .62, t, x, left=0)
    return room(x * np.minimum(t / .001, 1), 3.2, .35, 4500)
def ship_sea():
    L = 19; t = T(L); e = smooth(curve(t, [(0, 0), (3, .8), (15, 1), (19, 0)]), 1.); w = .45 + .55 * np.maximum(np.sin(2 * np.pi * .125 * t - 1.2), 0) ** 1.6; w2 = .4 + .6 * np.maximum(np.sin(2 * np.pi * .105 * t + 1.6), 0) ** 2
    x = band(noise(L), 60, 420) * w * 1.3 + band(noise(L), 400, 3200) * w2 ** 2 * .34
    for _ in range(26): i = int(rng.uniform(1, 17) * R); u = T(.22); f = rng.uniform(260, 700); x[i:i + len(u)] += np.sin(phase(f * (1 + 1.6 * u / .22))) * np.exp(-u / .05) * np.minimum(u / .01, 1) * .22      # lapping at the planks
    for i0 in (6.2, 6.9, 7.4, 13.0, 13.5): i = int(i0 * R); u = T(.5); f = 1500 * (1 - .35 * u / .5) * (1 + .12 * np.sin(2 * np.pi * 9 * u)); x[i:i + len(u)] += (np.sin(phase(f)) + .4 * np.sin(phase(f * 2))) * np.sin(np.pi * u / .5) * .045     # gulls, a long way off
    return room(x * e, 1.5, .15, 3000)
def ship_creak():
    t = T(2.2); f = curve(t, [(0, 70), (.7, 118), (1.3, 92), (2.2, 135)]) * (1 + .05 * smooth(noise(2.2), .02) * 7); p = np.cumsum(f) / R; x = np.zeros(len(t)); k = np.flatnonzero(np.diff(np.floor(p)) > 0); x[k] = rng.uniform(.4, 1, len(k))
    x = band(x, 180, 900) * 6 + band(x, 900, 2400) * 2; return room(x * smooth(curve(t, [(0, 0), (.3, 1), (.9, .3), (1.4, .9), (2.2, 0)]), .1), 1.4, .3, 2200)
def moths_up():
    L = 6; t = T(L); x = np.zeros(len(t))
    for _ in range(420): i = int(min(abs(rng.normal(0, 1.7)) + .02, L - 1.1) * R); u = T(rng.uniform(.3, 1.)); f = rng.uniform(13, 26); b = np.maximum(np.sin(2 * np.pi * f * u + rng.uniform(0, 6)), 0) ** 6; c = rng.uniform(500, 2600); s = band(rng.normal(size=len(u)), c * .7, c * 1.5, 1); x[i:i + len(u)] += s * b * np.sin(np.pi * u / u[-1]) * rng.uniform(.2, 1)
    x += band(noise(L), 120, 500) * smooth(curve(t, [(0, 0), (.6, .5), (2.4, .2), (6, 0)]), .4) * .7; return room(x, 1.2, .25, 3000)
def rain_ting(): t = T(1.2); f = 2300.; return room(ring(t, ((f, 1, .16), (f * 1.52, .35, .09), (f * 2.76, .22, .05), (f * .5, .15, .2))) * np.minimum(t / .001, 1), 1.8, .35, 7000)
def rain_falls():
    L = 4.2; t = T(L); e = curve(t, [(0, .0), (.35, .3), (.9, 1), (1.35, .8), (1.7, .12), (3, .03), (4.2, 0)]); x = band(noise(L), 700, 7000) * e * .6 + band(noise(L), 120, 700) * e * .8
    for _ in range(500): i = int(np.clip(rng.normal(1.0, .32), .1, 3.8) * R); u = T(.05); f = rng.uniform(700, 3800); x[i:i + len(u)] += np.sin(phase(f * (1 + u * 8))) * np.exp(-u / .012) * rng.uniform(.1, .6)
    return room(x, 1.4, .25, 4000)
def bolt_hum(): t = T(6); x = sum(np.sin(2 * np.pi * f * t + f) * a for f, a in ((50, 1), (100.3, .7), (150, .4), (200.6, .35), (401, .10), (803, .05))) * (1 + .2 * np.sin(2 * np.pi * .7 * t)); x += band(noise(6), 2500, 7000) * np.maximum(smooth(noise(6), .008) * 6 - .5, 0) * .3; return room(x * np.sin(np.pi * np.clip(t / 6, 0, 1)) ** .7, .8, .15, 5000)
def thunder():
    L = 9; t = T(L); x = band(noise(L), 900, 9000) * np.exp(-t / .05) * 3 + band(noise(L), 200, 3000) * np.exp(-t / .22) * 2.5
    r = np.zeros(len(t))
    for a, d in ((.05, .5), (.45, .7), (1.1, .6), (1.7, 1.1), (2.9, .9), (4.2, 1.4)): r += np.maximum(0, np.minimum((t - a) / .06, 1)) * np.exp(-np.maximum(t - a, 0) / d) * (t >= a) * (1.2 - a * .16)
    x += low(noise(L), 130, 3) * r * 9 + band(noise(L), 90, 520) * r * (1 + smooth(noise(L), .03) * 6) * 1.0; return room(np.tanh(x * .9), 4.5, .4, 1500)
def wet_step(): t = T(1.1); x = band(noise(1.1), 250, 1600) * np.exp(-((t - .05) / .035) ** 2) * 1.2 + np.sin(phase(210 + 520 * np.clip((t - .08) / .12, 0, 1))) * np.exp(-((t - .13) / .04) ** 2) * .8 + band(noise(1.1), 700, 3500) * np.exp(-np.maximum(t - .1, 0) / .14) * (t > .1) * .16; return room(x, 1., .2, 2600)
def pool_pass(): t = T(11); f = smooth(curve(t, [(0, 38), (4, 55), (7, 44), (11, 31)]), 1.); x = sum(np.sin(phase(f * m) + m) * a for m, a in ((1, 1), (2.01, .5), (3.02, .28), (4.98, .10))); x = x * (1 + .3 * np.sin(2 * np.pi * .8 * t)) + band(noise(11), 60, 300) * .5; return room(x * np.sin(np.pi * t / 11) ** 1.6, 6, .6, 600)
def snow_step():
    t = T(.7); g = np.zeros(len(t))
    for _ in range(38): i = int(rng.uniform(.01, .2) * R); n = int(.007 * R); g[i:i + n] += np.hanning(n) * rng.uniform(.2, 1)
    return room(band(noise(.7), 900, 5200) * g * .7 + band(noise(.7), 120, 420) * np.exp(-((t - .06) / .04) ** 2) * 1.3, .5, .12, 3000)
def near_breath(): t = T(1.8); return room(band(noise(1.8), 500, 1500) * smooth(curve(t, [(0, 0), (.5, 1), (.9, .8), (1.8, 0)]), .15) + band(noise(1.8), 1500, 4200) * .22 * smooth(curve(t, [(0, 0), (.5, 1), (1.6, 0)]), .15), .3, .06, 2500)
def procession():
    L = 8; t = T(L); x = np.zeros(len(t))
    for v, n in ((98, 1.), (98.7, .8), (146.8, .6), (73.4, .7)): f = v * smooth(curve(t, [(0, 1), (3, 1), (3.6, 1.122), (5, 1.122), (5.6, 1), (8, 1)]), .4) * (1 + .006 * np.sin(2 * np.pi * 4.3 * t + v)); s = sum(np.sin(phase(f * m) + m * v) / m ** 1.3 for m in range(1, 8)); x += (band(s, 180, 420) + .35 * band(s, 420, 900)) * n
    x *= smooth(curve(t, [(0, 0), (1.5, 1), (6, .9), (8, 0)]), .6)
    for i in range(12): a = int((.25 + i * .62) * R); u = T(.3); x[a:a + len(u)] += band(rng.normal(size=len(u)), 150, 900) * np.sin(np.pi * u / .3) ** 2 * .35
    return room(x, 5, .6, 1200)
def snuff(): t = T(1.); return room(band(noise(1.), 600, 3000) * np.exp(-((t - .06) / .045) ** 2) + band(noise(1.), 2500, 7000) * np.exp(-np.maximum(t - .1, 0) / .12) * (t > .1) * .25, 1., .25, 3000)
ALL = {"breath_in": lambda: breath(False), "breath_out": lambda: breath(True), "chain_groan": lambda: groan(0), "chain_knock": knock, "lid": lid, "tear": tear, "stone_drag": drag,
       "drifter_0": lambda: song(0), "drifter_1": lambda: song(1), "drifter_2": lambda: song(2), "walker_step": wstep, "walker_stop": wstop, "table_hush": hush, "table_murmur": murmur,
       "ship_bell": ship_bell, "ship_sea": ship_sea, "ship_creak": ship_creak, "moths_up": moths_up, "rain_ting": rain_ting, "rain_falls": rain_falls, "bolt_hum": bolt_hum, "thunder": thunder, "wet_step": wet_step,
       "pool_pass": pool_pass, "snow_step": snow_step, "near_breath": near_breath, "procession": procession, "snuff": snuff}
if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        x = ALL[n](); x = x - x.mean(); k = int(.25 * R); x[-k:] *= np.linspace(1, 0, k) ** 2; x = x / np.abs(x).max() * .75
        w = tempfile.mktemp(".wav"); wavfile.write(w, R, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, n + ".ogg")], check=True); os.remove(w); print(n, round(len(x) / R, 1), "s")
