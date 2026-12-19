"""Slice long multi-take WAV recordings into single takes.

python slice.py list <wav>...            -> print takes (start, dur, peak dB)
Library use: load(path) -> (float mono @ 48 kHz), takes(x) -> [(a, b)], save(path, x)
"""
import sys, wave
import numpy as np
from scipy.signal import resample_poly

SR = 48000


def load(path):
    w = wave.open(path)
    ch, sw, fr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
    raw = w.readframes(n)
    if sw == 3:
        b = np.frombuffer(raw, np.uint8).reshape(-1, 3)
        v = (b[:, 0].astype(np.int32) | (b[:, 1].astype(np.int32) << 8) | (b[:, 2].astype(np.int32) << 16))
        v = np.where(v >= 1 << 23, v - (1 << 24), v)
        x = v / float(1 << 23)
    elif sw == 2:
        x = np.frombuffer(raw, np.int16) / 32768.0
    elif sw == 1:
        x = (np.frombuffer(raw, np.uint8).astype(np.float64) - 128) / 128.0
    elif sw == 4:
        x = np.frombuffer(raw, np.int32) / float(1 << 31)
    x = x.reshape(-1, ch).mean(axis=1)
    if fr != SR:
        from math import gcd
        g = gcd(fr, SR)
        x = resample_poly(x, SR // g, fr // g)
    return x


def env(x, win=0.01):
    k = max(1, int(win * SR))
    e = np.sqrt(np.convolve(x * x, np.ones(k) / k, mode="same"))
    return e


def takes(x, thresh_db=-38.0, min_gap=0.12, min_len=0.05, pre=0.005, tail_db=-55.0):
    e = env(x)
    peak = e.max() + 1e-9
    on = e > peak * 10 ** (thresh_db / 20)
    out = []
    i, n = 0, len(x)
    gap = int(min_gap * SR)
    while i < n:
        if not on[i]:
            i += 1
            continue
        a = i
        last = i
        while i < n and (on[i] or i - last < gap):
            if on[i]:
                last = i
            i += 1
        b = last
        # extend tail until the envelope falls well under the take's peak
        tp = e[a:b + 1].max()
        while b < n - 1 and e[b] > tp * 10 ** ((tail_db + 20) / 20) and b - last < SR:
            b += 1
        a = max(0, a - int(pre * SR))
        if (b - a) / SR >= min_len:
            out.append((a, b))
    # a take's tail never runs into the next take
    clean = []
    for k, (a, b) in enumerate(out):
        if k + 1 < len(out):
            b = min(b, out[k + 1][0] - 1)
        if b > a:
            clean.append((a, b))
    return clean


def save(path, x, sr=SR, norm_db=-1.0, fade_ms=8):
    x = np.asarray(x, np.float64).copy()
    f = int(fade_ms / 1000 * sr)
    if f and len(x) > 2 * f:
        x[-f:] *= np.linspace(1, 0, f)
        x[:min(48, len(x))] *= np.linspace(0, 1, min(48, len(x)))
    pk = np.abs(x).max() + 1e-9
    x = x / pk * 10 ** (norm_db / 20)
    if sr != SR:
        from math import gcd
        g = gcd(sr, SR)
        x = resample_poly(x, sr // g, SR // g)
    d = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    w = wave.open(path, "wb")
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(d)
    w.close()


if __name__ == "__main__":
    for p in sys.argv[2:]:
        x = load(p)
        ts = takes(x)
        print(f"{p}: {len(x)/SR:.1f}s, {len(ts)} takes")
        for a, b in ts[:40]:
            pk = 20 * np.log10(np.abs(x[a:b]).max() + 1e-9)
            print(f"   {a/SR:6.2f} {(b-a)/SR:5.2f}s {pk:6.1f}dB")
