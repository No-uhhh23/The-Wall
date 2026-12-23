"""The sound of a filmed fight: puts the takes listed in heard.txt (tests/fight_film.gd --mode=film) in their places.

python3 -I film_sound.py <project dir> <film dir>/heard.txt <out.wav>
"""
import sys
import numpy as np
import soundfile as sf

SR = 44100
root, heard, out = sys.argv[1:4]
rows = [l.split() for l in open(heard) if l.strip()]
mixed = np.zeros(int((float(rows[-1][0]) + 3) * SR) if rows else SR)
for t, path, db, pitch in rows:
    x, sr = sf.read(path.replace("res://", root + "/"), always_2d=True)
    x = x.mean(axis=1)
    n = int(len(x) * SR / sr / float(pitch))
    x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
    a = int(float(t) * SR)
    n = min(n, len(mixed) - a)
    mixed[a:a + n] += x[:n] * 10 ** (float(db) / 20) * 0.5
sf.write(out, np.tanh(mixed), SR, subtype="PCM_16")
