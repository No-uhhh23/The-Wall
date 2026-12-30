"""Reads what step_contact.gd wrote: python3 tests/step_contact.py s.avi s.json
Loudness to the ear (A curve, loudest 0.1 s, dB), brightness, and how long after
the foot touches its sound is heard (ms; minus: before)."""
import json, subprocess, sys
import numpy as np
SR = 48000
x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", sys.argv[1], "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).astype(float)
d = json.load(open(sys.argv[2]))
def ear(x):
    f = np.fft.rfftfreq(len(x), 1 / SR) ** 2
    a = 12194 ** 2 * f ** 2 / ((f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194 ** 2))
    return np.fft.irfft(np.fft.rfft(x) * a * 1.2589, len(x))
for who, pace, g, a, b, downs in d["log"]:
    s = x[int((d["t0"] + a) * SR):int((d["t0"] + b) * SR)]
    if len(s) < SR or not s.any():
        print(who, pace, g, "silent"); continue
    n = SR // 10
    loud = 10 * np.log10(np.convolve(ear(s) ** 2, np.ones(n) / n).max() + 1e-12)
    P = np.abs(np.fft.rfft(s)) ** 2
    f = np.fft.rfftfreq(len(s), 1 / SR)
    hi = 100 * P[f > 1000].sum() / P.sum()
    h = SR // 1000
    e = np.sqrt(np.convolve(ear(x) ** 2, np.ones(2 * h) / (2 * h), "same"))[::h]
    late = []
    for t in downs:
        if t < a + 1:
            continue
        i = int((d["t0"] + t) * 1000)
        w = e[max(0, i - 150):i + 150]
        # the steepest rise near the touch
        r = 20 * np.log10(w + 1e-6); up = r[12:] - r[:-12]
        near = np.arange(len(up)) + 12 - 150
        late.append(near[np.argmax(up - np.abs(near) * .03)])
    print("%-6s %-7s %-7s loud %6.1f dB  over 1 kHz %3.0f%%  late %4.0f ms (n %d)" % (who, pace, g, loud, hi, np.median(late) if late else np.nan, len(late)))
