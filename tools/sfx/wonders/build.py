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
def voice(t, f, vib=.012): return sum(np.sin(phase(f * m * (1 + vib * np.sin(2 * np.pi * 5.6 * t + m)))) / m ** 1.25 for m in range(1, 10))
def swing_child():
    L = 5; t = T(L); x = np.zeros(len(t))
    for k, (a, f) in enumerate(((.10, 640), (.27, 760), (.44, 700), (.62, 820), (.82, 690), (1.05, 620))):      # a laugh, six catches of breath long
        u = T(.17); i = int(a * R); v = voice(u, f * (1 + .18 * np.sin(np.pi * u / .17)), .0); x[i:i + len(u)] += (band(v, 700, 1500) + .5 * band(v, 2300, 3600) + .2 * band(rng.normal(size=len(u)), 1500, 5000)) * np.sin(np.pi * u / .17) ** 1.2 * (1 - k * .09)
    for a, f in ((1.9, 494), (2.4, 587), (2.9, 494), (3.4, 440)): u = T(.46); i = int(a * R); v = voice(u, f + 0 * u); x[i:i + len(u)] += band(v, 350, 1100) * np.sin(np.pi * u / .46) ** .7 * .55      # then humming
    return room(x, 2.4, .42, 3200)
def leaves_up():
    L = 6; t = T(L); x = band(noise(L), 1800, 7500) * np.maximum(smooth(noise(L), .06) * 9 + .15, 0) * .5
    for _ in range(170): i = int(rng.uniform(.1, 5.4) * R); u = T(rng.uniform(.02, .07)); x[i:i + len(u)] += band(rng.normal(size=len(u)), 1500, 6500, 1) * np.linspace(0, 1, len(u)) ** 2 * rng.uniform(.3, 1.3)      # crackles, backwards
    for f in (392, 523.3, 659.3): x += np.sin(2 * np.pi * f * t + f) * .05 * (1 + np.sin(2 * np.pi * (.17 + f / 6000) * t))
    return room(x * np.sin(np.pi * t / L) ** .8, 2.5, .3, 4500)
def door_knock():
    t = T(1.8); x = np.zeros(len(t))
    for a, g in ((.02, 1), (.36, .85), (.70, 1)): u = T(.3); i = int(a * R); x[i:i + len(u)] += g * (sum(np.sin(2 * np.pi * f * u) * k * np.exp(-u / d) for f, k, d in ((118, 1, .05), (236, .6, .035), (411, .35, .02), (890, .15, .01))) + band(rng.normal(size=len(u)), 400, 2500) * np.exp(-u / .006) * .8)
    return room(x, 1.2, .3, 1800)
def eyes_click():
    t = T(1.6); x = np.zeros(len(t)); a = .05
    for k in range(9): u = T(.05); i = int(a * R); x[i:i + len(u)] += (np.sin(phase(1500 - 900 * u / .05)) + .6 * band(rng.normal(size=len(u)), 900, 3500)) * np.exp(-u / .006) * (1 - k * .08); a += .035 + .013 * k
    return room(x, 1.6, .35, 2600)
def fire_lit():
    L = 5; t = T(L); x = band(noise(L), 1500, 8000) * np.exp(-((t - .12) / .07) ** 2) * .9 + band(noise(L), 60, 420) * curve(t, [(0, 0), (.3, 0), (.9, 1), (3.6, .6), (5, 0)]) * (1 + smooth(noise(L), .05) * 8) * 1.1
    for _ in range(46): i = int(rng.uniform(.5, 4.6) * R); u = T(.03); x[i:i + len(u)] += band(rng.normal(size=len(u)), 900, 7000, 1) * np.exp(-u / .004) * rng.uniform(.5, 2.4)
    return room(x, .7, .12, 4000)
def summer_birds():
    L = 9; t = T(L); x = band(noise(L), 3800, 5600) * (.5 + .5 * np.sin(2 * np.pi * 21 * t)) ** 3 * .05 * np.sin(np.pi * t / L)      # crickets under it
    for _ in range(11):
        a, f0, k = rng.uniform(.2, 7), rng.uniform(2300, 4300), rng.integers(2, 7); sweep = rng.uniform(-.35, .35); dt = rng.uniform(.09, .2)
        for j in range(k): u = T(dt * .7); i = int((a + j * dt) * R); x[i:i + len(u)] += np.sin(phase(f0 * (1 + sweep * u / u[-1]) * (1 + .05 * (j % 2)))) * np.abs(np.sin(np.pi * u / u[-1])) ** 1.5 * rng.uniform(.25, .5)
    u = T(1.6); i = int(5.6 * R); x[i:i + len(u)] += np.sin(phase(2900 + 700 * np.sin(2 * np.pi * 13 * u) * np.sin(np.pi * u / 1.6))) * np.sin(np.pi * u / 1.6) * .22      # a lark
    return room(x, 1.8, .22, 6000)
def bottle_open(): t = T(1.3); return room(np.sin(phase(330 + 420 * np.clip((t - .05) / .03, 0, 1))) * np.exp(-((t - .07) / .028) ** 2) * 1.6 + band(noise(1.3), 300, 2200) * np.exp(-((t - .06) / .02) ** 2) + band(noise(1.3), 2500, 8000) * np.exp(-((t - .62) / .16) ** 2) * np.maximum(smooth(noise(1.3), .01) * 5, 0) * .3, .7, .15, 3500)
def hush():
    L = 4; t = T(L); m = murmur()[:len(t)]; m = np.pad(m, (0, max(0, len(t) - len(m)))); x = m / np.abs(m).max() * curve(t, [(0, .8), (.9, .7), (1.9, 0), (4, 0)])
    return x + room(band(noise(L), 2600, 6500) * np.exp(-((t - 1.6) / .32) ** 2) * .5 + band(noise(L), 200, 900) * np.exp(-((t - 2.9) / .03) ** 2) * .3, 1.2, .3, 4000)[:len(t)]
def sea_rise():
    L = 21; t = T(L); e = smooth(curve(t, [(0, 0), (3, .9), (9, .7), (14, .8), (17, 1), (21, 0)]), .8); x = band(noise(L), 40, 300) * e * 1.6 + band(noise(L), 300, 2600) * e ** 2 * .5
    f = smooth(curve(t, [(0, 41), (5, 41), (8, 62), (11, 55), (14, 73), (18, 36), (21, 33)]), .7); x += np.tanh(sum(np.sin(phase(f * m * (1 + .004 * np.sin(2 * np.pi * 3 * t + m)))) / m ** .9 for m in range(1, 9)) * .9) * smooth(curve(t, [(0, 0), (4.5, 0), (7, 1), (15, .9), (18, 0), (21, 0)]), .5) * .9
    x += band(noise(L), 50, 900) * np.maximum(0, np.minimum((t - 16.2) / .15, 1)) * np.exp(-np.maximum(t - 16.2, 0) / 1.3) * 2.6; return room(x, 6, .4, 1300)
def applause():
    L = 8; t = T(L); x = np.zeros(len(t))
    for p in range(34):
        a, beat = rng.uniform(.0, 1.3), rng.uniform(.20, .31); f = rng.uniform(700, 1900)
        while a < rng.uniform(5.2, 7.2): u = T(.045); i = int(a * R); x[i:i + len(u)] += band(rng.normal(size=len(u)), f * .6, f * 1.7, 1) * np.exp(-u / .009) * rng.uniform(.4, 1.); a += beat * rng.uniform(.9, 1.1)
    return room(x * curve(t, [(0, .5), (1.6, 1), (4.8, .9), (8, 0)]), 1.6, .3, 4200)
def grass_run():
    L = 1.1; t = T(L); return band(noise(L), 1200, 7500) * np.sin(np.pi * t / L) ** 1.3 * np.maximum(.35 + smooth(noise(L), .012) * 9, 0) + band(noise(L), 120, 500) * np.sin(np.pi * t / L) ** 3 * .5
def growl(L, f0, rate, bright):
    t = T(L); f = f0 * (1 + .10 * np.sin(2 * np.pi * .8 * t)); src = np.sign(np.sin(phase(f))) * .5 + band(noise(L), 80, 900) * .5; return band(src, 90, bright) * (.45 + .55 * np.maximum(np.sin(phase(rate * (1 + .15 * np.sin(2 * np.pi * 1.3 * t)))), 0) ** 1.5)
def grass_growl(): L = 2.4; t = T(L); return room(np.tanh(growl(L, 62, 27, 1100) * 1.6) * np.sin(np.pi * t / L) ** .7, 1.2, .2, 1600)
def grass_purr(): L = 3.4; t = T(L); return room(growl(L, 48, 23, 620) * (.4 + .6 * np.sin(np.pi * ((t * .62) % 1)) ** .6) * np.sin(np.pi * t / L) ** .4, .8, .12, 1500)
def grass_snap():
    L = 1.5; t = T(L); x = np.tanh(growl(L, 88, 41, 2600) * 3) * curve(t, [(0, 0), (.05, 1), (.5, .5), (.9, 0), (1.5, 0)])
    for a, g in ((.10, 1.4), (.34, 1.0)): u = T(.12); i = int(a * R); x[i:i + len(u)] += g * (band(rng.normal(size=len(u)), 500, 4500) * np.exp(-u / .008) + np.sin(2 * np.pi * 170 * u) * np.exp(-u / .03))
    return room(x, 1, .2, 2600)
def drum_rumble(): L = 2.3; t = T(L); return room(np.tanh((band(noise(L), 24, 120) * 3.2 + np.sin(phase(32 + 16 * (t / L) ** 2)) * .8) * (t / L) ** 1.5 * (1 + .5 * np.sin(phase(9 + 8 * t)))) + band(noise(L), 1500, 7000) * (t / L) ** 3 * .35, .6, .15, 900)
def drum_blast():
    L = 5; t = T(L); x = np.tanh(np.sin(phase(30 + 85 * np.exp(-t / .07))) * np.exp(-t / .55) * 2.4 + band(noise(L), 30, 1800) * np.exp(-t / .22) * 2.6) + band(noise(L), 900, 9000) * np.exp(-t / .5) * .6
    for _ in range(46): i = int((.5 + rng.exponential(.9)) * R); u = T(.05); x[i:i + len(u)] += (band(rng.normal(size=len(u)), 700, 4000, 1) * np.exp(-u / .007) * rng.uniform(.1, .5)) if i + len(u) < len(x) else 0      # gravel coming down
    return room(x, 3.6, .35, 1500)
def barrow_wake():
    L = 4.5; t = T(L); v = sum(voice(t, f * (1 + .22 * np.exp(-((t - 1.3) / .5) ** 2) - .10 * t / L)) for f in (73, 77.8, 110.5)); x = np.tanh((band(v, 180, 700) + .7 * band(v, 900, 1900) + band(noise(L), 250, 2600) * .9) * curve(t, [(0, 0), (.5, .4), (1.3, 1), (2.4, .7), (4.2, 0), (4.5, 0)]) * 1.6)
    return room(x + band(noise(L), 40, 260) * curve(t, [(0, 1), (.8, .6), (2, 0), (4.5, 0)]) * 1.2, 4, .5, 1100)
def barrow_step(): t = T(1.0); return room(np.sin(phase(38 + 60 * np.exp(-t / .03))) * np.exp(-t / .14) * 1.6 + band(noise(1.0), 60, 700) * np.exp(-t / .06) + band(noise(1.0), 900, 4200) * np.exp(-((t - .30) / .12) ** 2) * .16, 1.8, .45, 700)
def moss_step(): t = T(1.4); return room(np.sin(phase(30 + 34 * np.exp(-t / .06))) * np.exp(-t / .22) * 1.4 + band(noise(1.4), 70, 520) * np.exp(-t / .12) + band(noise(1.4), 900, 5000) * np.exp(-((t - .10) / .10) ** 2) * .18, .9, .15, 900)
def moss_low(): L = 4.2; t = T(L); v = voice(t, 58 * (1 + .16 * np.sin(np.pi * t / L) - .05 * t / L), .006); return room((band(v, 110, 420) + .25 * band(v, 600, 1100) + band(noise(L), 120, 500) * .18) * np.sin(np.pi * t / L) ** .8, 2.4, .3, 1200)
def moss_happy(): L = 4.6; t = T(L); v = voice(t, curve(t, [(0, 60), (.9, 92), (1.6, 80), (2.6, 116), (3.8, 84), (4.6, 78)]), .02); return room((band(v, 140, 560) + .35 * band(v, 700, 1500)) * (.6 + .4 * np.sin(phase(15 + 0 * t))) * np.sin(np.pi * t / L) ** .6 + band(noise(L), 300, 1400) * np.exp(-((t - 3.9) / .3) ** 2) * .5, 2, .25, 1700)
def knock(u, f): return sum(np.sin(2 * np.pi * f * m * u) * k * np.exp(-u / d) for m, k, d in ((1, 1, .09), (2.71, .6, .05), (5.2, .35, .025))) + band(rng.normal(size=len(u)), 400, 5000) * np.exp(-u / .004) * .7
def pins_knock(): t = T(1.0); x = knock(t, 205); i = int(.19 * R); x[i:] += .6 * knock(t[:-i], 240); return room(x, 1.3, .2, 2600)
def pins_crash():
    L = 3.2; t = T(L); x = np.zeros(len(t))
    for a in np.concatenate([[0, .05, .11, .16], rng.uniform(.18, 1.7, 17)]): u = T(.5); i = int(a * R); x[i:i + len(u)] += knock(u, rng.uniform(150, 290)) * (1 if a < .2 else .6 * np.exp(-a * .7))
    return room(np.tanh(x * .8) + np.sin(phase(45 + 50 * np.exp(-t / .05))) * np.exp(-t / .25), 2.6, .32, 2400)
def pins_roll(): L = .9; t = T(L); return room((band(noise(L), 35, 210) * 2 + band(noise(L), 300, 1500) * .3 * np.maximum(smooth(noise(L), .015) * 7, 0)) * np.sin(np.pi * t / L) ** .7, .8, .2, 700)
def pins_push(): L = 1.2; t = T(L); return room(band(noise(L), 40, 400) * np.sin(np.pi * t / L) ** 1.5 * 1.6 + band(noise(L), 400, 2200) * np.exp(-((t - .25) / .1) ** 2) * .5, .8, .2, 900)
def hill(L, beats):
    t = T(L); x = np.zeros(len(t))
    for a, d, f, g in beats: u = T(d); i = int(a * R); v = voice(u, f * (1 + .15 * np.sin(np.pi * u / d) - .1 * u / d), .008); x[i:i + len(u)] += g * np.sin(np.pi * u / d) ** .7 * (band(v, 120, 520) + .4 * band(v, 650, 1250) + band(rng.normal(size=len(u)), 90, 600) * .3)
    return room(np.tanh(x * 1.3) + band(noise(L), 25, 90) * np.abs(smooth(x, .2)) * 2, 6, .55, 700)
def hill_hum(): return hill(3.0, [(.1, .9, 52, .8), (1.15, 1.3, 46, 1)])
def hill_laugh(): return hill(5.2, [(.1 + i * .44, .36, f, g) for i, (f, g) in enumerate(((66, .8), (72, 1), (70, 1), (66, .95), (62, .9), (58, .8), (54, .7), (50, .55)))])
# --- the small things along the trails ---
def put(x, u, a, y): i = int(a * R); n = min(len(y), len(x) - i); x[i:i + n] += y[:n]
def caw(L, f): u = T(L); g = f * (1 + .16 * np.sin(np.pi * u / L) - .12 * u / L); s = np.tanh(voice(u, g, 0) * (1 + .8 * np.sin(phase(74 + 0 * u))) * 1.5) + band(rng.normal(size=len(u)), 700, 4200) * .8; return (band(s, 900, 1900) + .7 * band(s, 2100, 3400)) * np.sin(np.pi * np.clip(u / L, 0, 1)) ** .5
def crow_caw():
    x = np.zeros(int(2.4 * R))
    for a, f in ((.03, 470), (.50, 455), (.98, 440)): put(x, 0, a, caw(.33, f))
    return room(x, 1.6, .22, 3500)
def crows_up():
    L = 6; t = T(L); x = np.zeros(len(t))
    for b in range(17):
        a, f, far = rng.uniform(0, .5), rng.uniform(9, 13), rng.uniform(2.2, 4)
        for k in range(26): u = T(.07); put(x, u, a + k / f, band(rng.normal(size=len(u)), 180, 2400, 1) * np.sin(np.pi * u / .07) ** 2 * np.exp(-k / f / far) * rng.uniform(.4, .8))
    for k in range(15): put(x, 0, rng.uniform(.1, 4.6), caw(rng.uniform(.22, .36), rng.uniform(400, 540)) * rng.uniform(.25, .8))
    return room(x * curve(t, [(0, 1), (2.5, .7), (6, .1)]), 2, .28, 3200)
def click(u, f): return (np.sin(2 * np.pi * f * u) + .5 * np.sin(2 * np.pi * f * 2.3 * u)) * np.exp(-u / .018) + band(rng.normal(size=len(u)), 900, 6000) * np.exp(-u / .004) * .8
def stone_fall():
    x = np.zeros(int(4.2 * R)); a = .02; g = 1.
    for k, gap in enumerate((.30, .42, .30, .48, .26, .22)): u = T(.2); put(x, u, a, click(u, rng.uniform(380, 640)) * g); a += gap; g *= .62
    return room(x, 3.4, .75, 1500)
def tin(t, f): return ring(t, ((f, 1, .9), (f * 2.76, .45, .42), (f * 5.4, .22, .2), (f * 8.93, .12, .1))) * np.minimum(t / .001, 1)
def chime(): return room(tin(T(3), 1174.7), 2, .25, 6000)
def chimes_all():
    x = np.zeros(int(5.5 * R))
    for k in range(34): f = 1174.7 * 2 ** (rng.choice([-5, -3, 0, 2, 4, 7, 9]) / 12); put(x, 0, .05 + min(rng.exponential(.8), 3.6), tin(T(1.8), f) * rng.uniform(.15, .8)); u = T(.1); put(x, u, rng.uniform(.02, 1.8), click(u, rng.uniform(900, 1700)) * .3)
    return room(x, 2.2, .3, 6000)
def chime_answer():
    L = 7; t = T(L); x = np.zeros(len(t))
    for a, f in ((.1, 146.8), (1.5, 164.8), (3.0, 110)): u = T(3.8); put(x, u, a, ring(u, ((f, 1, 1.7), (f * 2.0, .5, 1.2), (f * 2.76, .4, .8), (f * 5.4, .1, .3), (f * .5, .6, 1.9))) * np.minimum(u / .03, 1))
    return room(x + band(noise(L), 60, 260) * np.sin(np.pi * t / L) * .15, 6, .8, 900)
def stones_down():
    x = np.zeros(int(2.2 * R))
    for a in sorted(np.concatenate([[.02, .07], rng.uniform(.08, 1.1, 15)])): u = T(.25); f = rng.uniform(170, 520); put(x, u, a, ((np.sin(2 * np.pi * f * u) + .6 * np.sin(2 * np.pi * f * 2.6 * u)) * np.exp(-u / .03) + band(rng.normal(size=len(u)), 500, 5000) * np.exp(-u / .008)) * np.exp(-a * .9) * rng.uniform(.5, 1))
    return room(x, .7, .12, 3000)
def bird_sing():
    x = np.zeros(int(2.6 * R)); a = .03
    for f, to, d in ((3100, 3900, .10), (3900, 3300, .09), (3500, 4600, .13), (2900, 3000, .22), (3000, 4100, .08), (4200, 3600, .08), (3400, 2700, .26)): u = T(d); put(x, u, a, np.sin(phase(f + (to - f) * u / d + 90 * np.sin(2 * np.pi * 32 * u))) * np.sin(np.pi * u / d) ** 1.1 * .8); a += d + .045
    return room(x, 1.4, .2, 6500)
def bird_free():
    x = np.zeros(int(3.2 * R)); u = T(.25); put(x, u, .02, (np.sin(2 * np.pi * 1900 * u) + np.sin(2 * np.pi * 2710 * u)) * np.exp(-u / .02) * .5 + band(rng.normal(size=len(u)), 300, 2500) * np.exp(-u / .05) * .4)
    for k in range(24): u = T(.034); put(x, u, .35 + k * .046, band(rng.normal(size=len(u)), 500, 4500, 1) * np.sin(np.pi * u / .034) ** 2 * np.exp(-k / 13))
    for k in range(5): u = T(.07); put(x, u, .7 + k * .11, np.sin(phase(3600 + 900 * u / .07)) * np.sin(np.pi * u / .07) * .35)
    return room(x, 1.2, .2, 5000)
def trunk_open():
    L = 1.9; t = T(L); f = curve(t, [(0, 0), (.12, 180), (.5, 330), (.8, 250), (1.9, 200)]); x = band(np.sign(np.sin(phase(f))) * np.maximum(smooth(noise(L), .008) * 7, 0), 400, 2600) * curve(t, [(0, 0), (.12, .9), (.7, .5), (.82, 0), (1.9, 0)]) * .4
    u = T(.2); put(x, u, .03, click(u, 1300) * .9); u = T(.4); put(x, u, .80, (np.sin(2 * np.pi * 112 * u) + .5 * np.sin(2 * np.pi * 240 * u)) * np.exp(-u / .06) * 1.2 + band(rng.normal(size=len(u)), 200, 1800) * np.exp(-u / .02)); return room(x, .8, .18, 2500)
def small_step(): t = T(.35); return room(np.sin(phase(150 + 120 * np.exp(-t / .01))) * np.exp(-t / .022) + band(noise(.35), 500, 3500) * np.exp(-t / .014) * .7, .4, .12, 2500)
def whisper():
    L = 2.3; t = T(L); e = np.zeros(len(t)); x = np.zeros(len(t)); a = .05
    while a < 1.95:
        d = rng.uniform(.07, .19); u = T(d); s = rng.normal(size=len(u)); f1, f2 = rng.uniform(350, 850), rng.uniform(1100, 2500)
        put(x, u, a, (band(s, 4200, 8500) * .7 if rng.random() < .3 else band(s, f1 * .8, f1 * 1.25) * .8 + band(s, f2 * .88, f2 * 1.12) * 1.1) * np.sin(np.pi * u / d) ** .8 * rng.uniform(.5, 1)); a += d * rng.uniform(.8, 1.25) + (.14 if rng.random() < .15 else 0)
    return room(x, 1., .2, 3500)
TUNE = ((0, 4), (.45, 7), (.9, 9), (1.35, 7), (1.8, 4), (2.7, 2), (3.15, 4), (3.6, 0), (4.8, 4), (5.25, 7), (5.7, 12), (6.15, 11), (6.6, 7), (7.5, 9), (7.95, 7), (8.4, 4), (9.6, 2), (10.1, 4), (10.6, 0), (11.3, -3))
def box_tune():
    x = np.zeros(int(13.5 * R))
    for k, (a, n) in enumerate(TUNE):
        a *= 1 + .012 * k / 2; f = 880 * 2 ** (n / 12) * (1 + rng.normal(0, .002)); u = T(1.7); put(x, u, a + .05, ring(u, ((f, 1, .55), (f * 2.01, .28, .3), (f * 6.27, .16, .05))) * np.minimum(u / .0015, 1)); u = T(.04); put(x, u, a + .04, band(rng.normal(size=len(u)), 1500, 6000) * np.exp(-u / .003) * .25)
        if k % 3 == 0: g = 440 * 2 ** ((n if n in (0, 4, 7, 12) else 0) / 12); u = T(1.6); put(x, u, a + .06, ring(u, ((g, .5, .6), (g * 2.01, .14, .3))))
    return room(x, 1.1, .15, 5000)
def hum_behind():
    L = 4.6; t = T(L); f = np.zeros(len(t)); lead = [(.1, 4), (.55, 2), (1.05, 4), (1.6, 0), (2.5, -3)]      # the last line, by heart
    f = 220 * 2 ** (smooth(curve(t, [(0, 4), (.5, 4), (.56, 2), (1.0, 2), (1.06, 4), (1.55, 4), (1.62, 0), (2.4, 0), (2.52, -3), (4.6, -3.2)]), .05) / 12); v = voice(t, f, .009)
    return room((band(v, 170, 520) + .10 * band(v, 700, 1400) + band(noise(L), 1200, 3800) * .02) * smooth(curve(t, [(0, 0), (.12, 1), (.5, .7), (.6, 1), (1.02, .7), (1.12, 1), (1.55, .7), (1.7, 1), (2.42, .5), (2.6, 1), (3.6, .7), (4.5, 0), (4.6, 0)]), .05), .5, .08, 1800)
def dig():
    L = 1.1; t = T(L); x = band(noise(L), 700, 6500) * np.sin(np.pi * np.clip(t / .16, 0, 1)) * np.maximum(.4 + smooth(noise(L), .004) * 5, 0) + np.sin(phase(1250 + 0 * t)) * np.exp(-t / .03) * .12
    for _ in range(40): u = T(.03); put(x, u, .55 + abs(rng.normal(0, .10)), band(rng.normal(size=len(u)), 250, 2600, 1) * np.exp(-u / .008) * rng.uniform(.3, 1.2))
    return room(x, .4, .08, 2500)
def tea():
    L = 2.6; t = T(L); x = np.zeros(len(t)); u = T(.25); put(x, u, .02, tin(u, 2100) * .25)
    for a in (.35, 1.0): u = T(.42); s = rng.normal(size=len(u)); put(x, u, a, band(s, 900, 3800) * np.maximum(smooth(rng.normal(size=len(u)), .012) * 6, 0) * np.sin(np.pi * u / .42) * .5); u = T(.16); put(x, u, a + .5, np.sin(phase(190 + 160 * u / .16)) * np.sin(np.pi * u / .16) ** 2 * .5)
    put(x, 0, 1.85, band(noise(.7), 500, 2600) * np.sin(np.pi * T(.7) / .7) ** 1.5 * .5); return room(x, .3, .06, 3500)
def fire_low():
    L = 4; t = T(L); x = band(noise(L), 60, 420) * np.sin(np.pi * t / L) ** .6 * (.5 + .5 * np.abs(smooth(noise(L), .05)) * 8) * .55
    for _ in range(30): u = T(.03); put(x, u, rng.uniform(.1, 3.8), band(rng.normal(size=len(u)), 900, 7000, 1) * np.exp(-u / .004) * rng.uniform(.2, 1.6))
    return room(x, .4, .08, 4500)
def reel():
    L = 2.4; x = np.zeros(int(L * R)); a = .03
    while a < 2.2: u = T(.03); put(x, u, a, click(u, rng.uniform(1500, 1800)) * .7); a += .062 + .02 * np.sin(a * 5)
    return room(x + band(noise(L), 300, 1500) * .05 * np.sin(np.pi * T(L) / L), .5, .1, 4500)
def page(): t = T(.8); return room(band(noise(.8), 1400, 8000) * np.maximum(smooth(noise(.8), .008) * 7 + .15, 0) * curve(t, [(0, 0), (.08, 1), (.25, .5), (.4, .9), (.62, 0), (.8, 0)]), .3, .06, 5000)
def seeds(): t = T(.9); return room(band(noise(.9), 2600, 9000) * np.sin(np.pi * t / .9) ** 2.5 * (.7 + 2 * np.abs(smooth(noise(.9), .02))), .5, .1, 7000)
ALL = {"breath_in": lambda: breath(False), "breath_out": lambda: breath(True), "chain_groan": lambda: groan(0), "chain_knock": knock, "lid": lid, "tear": tear, "stone_drag": drag,
       "drifter_0": lambda: song(0), "drifter_1": lambda: song(1), "drifter_2": lambda: song(2), "walker_step": wstep, "walker_stop": wstop, "table_hush": hush, "table_murmur": murmur,
       "ship_bell": ship_bell, "ship_sea": ship_sea, "ship_creak": ship_creak, "moths_up": moths_up, "rain_ting": rain_ting, "rain_falls": rain_falls, "bolt_hum": bolt_hum, "thunder": thunder, "wet_step": wet_step,
       "pool_pass": pool_pass, "snow_step": snow_step, "near_breath": near_breath, "procession": procession, "snuff": snuff,
       "swing_child": swing_child, "leaves_up": leaves_up, "door_knock": door_knock, "eyes_click": eyes_click, "fire_lit": fire_lit, "summer_birds": summer_birds, "bottle_open": bottle_open, "hush": hush, "sea_rise": sea_rise, "applause": applause,
       "grass_run": grass_run, "grass_growl": grass_growl, "grass_purr": grass_purr, "grass_snap": grass_snap, "drum_rumble": drum_rumble, "drum_blast": drum_blast, "barrow_wake": barrow_wake, "barrow_step": barrow_step, "moss_step": moss_step, "moss_low": moss_low, "moss_happy": moss_happy, "pins_knock": pins_knock, "pins_crash": pins_crash, "pins_roll": pins_roll, "pins_push": pins_push, "hill_hum": hill_hum, "hill_laugh": hill_laugh,
       "crow_caw": crow_caw, "crows_up": crows_up, "stone_fall": stone_fall, "chime": chime, "chimes_all": chimes_all, "chime_answer": chime_answer, "stones_down": stones_down, "bird_sing": bird_sing, "bird_free": bird_free, "trunk_open": trunk_open, "small_step": small_step, "whisper": whisper, "box_tune": box_tune, "hum_behind": hum_behind, "dig": dig, "tea": tea, "fire_low": fire_low, "reel": reel, "page": page, "seeds": seeds}
if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        x = ALL[n](); x = x - x.mean(); k = int(.25 * R); x[-k:] *= np.linspace(1, 0, k) ** 2; x = x / np.abs(x).max() * .75
        w = tempfile.mktemp(".wav"); wavfile.write(w, R, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, n + ".ogg")], check=True); os.remove(w); print(n, round(len(x) / R, 1), "s")
