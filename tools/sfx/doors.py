"""The doors: audio/sfx/doors/{open,close}_<n>.ogg, layered from Kenney's
"50 RPG sound effects" (CC0). Numbers beyond the takes give each house its own voice.

    python tools/sfx/doors.py <folder with the unpacked pack>
"""
import os
import sys

import numpy as np
import soundfile as sf

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio", "sfx", "doors")
SRC = {n: os.path.join(d, n) for d, _, names in os.walk(sys.argv[1]) for n in names if n.endswith(".ogg")}


def load(name, speed=1.0):
    x, r = sf.read(SRC[name + ".ogg"])
    x = x.mean(1) if x.ndim > 1 else x
    n = int(len(x) * SR / r / speed)
    x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
    on = np.argmax(np.abs(x) > 0.02 * np.abs(x).max())
    return x[max(0, on - 50):] / np.abs(x).max()


def mix(*parts):
    n = max(int(at * SR) + len(x) for x, at, _ in parts)
    y = np.zeros(n)
    for x, at, vol in parts:
        i = int(at * SR)
        y[i:i + len(x)] += x * vol
    f = min(len(y), int(0.04 * SR))
    y[-f:] *= np.linspace(1, 0, f)
    return y / np.abs(y).max() * 0.8


os.makedirs(OUT, exist_ok=True)
opens = [("metalLatch", "doorOpen_1", "creak1", 0.85), ("metalClick", "doorOpen_2", "creak2", 0.8),
         ("metalLatch", "doorOpen_1", "creak3", 0.95), ("metalClick", "doorOpen_2", "creak1", 1.05)]
for i, (latch, door, creak, speed) in enumerate(opens):
    y = mix((load(latch, 0.9), 0, 0.35), (load(door, speed), 0.05, 0.9), (load(creak, speed)[:int(0.8 * SR)], 0.16, 0.22))
    sf.write(f"{OUT}/open_{i + 1}.ogg", y[:int(1.5 * SR)], SR)
for i in range(4):
    y = mix((load(f"doorClose_{i + 1}", 0.88), 0, 1.0), (load("metalLatch", 1.0 + 0.06 * i), 0.09, 0.28))
    sf.write(f"{OUT}/close_{i + 1}.ogg", y[:int(1.2 * SR)], SR)
