"""Writes audio/music/keys.json: the note each recording rests on, every 8 seconds.

    python tools/music/keys.py            (pip install numpy scipy soundfile)

Moments (scripts/audio/moments.gd) plays its bells in the key the music is in just then.
One letter for each 8 s: A is C, B is C sharp ... L is B. Run it again when a song changes.
"""
import glob, json, os
import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

HERE = os.path.join(os.path.dirname(__file__), "../../audio/music")
SR, STEP = 11025, 8
MAJOR = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
MINOR = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])


def chroma(x):
    n = 8192; w = np.hanning(n); f = np.fft.rfftfreq(n, 1 / SR); ok = (f > 60) & (f < 2000)
    pc = np.round(12 * np.log2(f[ok] / 261.626)).astype(int) % 12; out = np.zeros(12)
    for i in range(0, len(x) - n, n // 2):
        s = np.abs(np.fft.rfft(x[i:i + n] * w))[ok]; s = np.where(s > .02 * s.max(), s, 0) if s.max() > 0 else s
        out += np.bincount(pc, np.sqrt(s), 12)
    return out


def keys(path):
    x, r = sf.read(path); x = x.mean(1) if x.ndim > 1 else x; x = resample_poly(x, SR, r) if r % SR else x[::1] if r == SR else resample_poly(x, 1, r // SR)
    k = max(1, int(np.ceil(len(x) / SR / STEP))); C = np.array([chroma(np.r_[x[i * STEP * SR:(i + 1) * STEP * SR], np.zeros(8192)]) for i in range(k)])
    S = np.zeros((k, 24))
    for i in range(k):
        c = C[max(0, i - 1):i + 2].sum(0)
        for t in range(12):
            for m, p in enumerate((MAJOR, MINOR)): S[i, t + 12 * m] = np.corrcoef(np.roll(p, t), c)[0, 1] if c.std() > 0 else 0
    # a song stays in its key unless it plainly leaves it
    cost = .22; best = S[0].copy(); back = []
    for i in range(1, k):
        j = best.argmax(); stay = best >= best[j] - cost; back.append(np.where(stay, np.arange(24), j)); best = np.where(stay, best, best[j] - cost) + S[i]
    p = [int(best.argmax())]
    for b in back[::-1]: p.append(int(b[p[-1]]))
    return "".join(chr(65 + v % 12) for v in p[::-1]), "".join("m" if v > 11 else "M" for v in p[::-1])


out = {}
for path in sorted(glob.glob(HERE + "/*.ogg")):
    name = os.path.basename(path)[:-4]
    if name.rsplit("_", 1)[-1] in ("2", "3", "blow", "end", "hunt") and not name.startswith("what_the_wall"): continue
    k, m = keys(path); out[name] = k; print(name, k, m[0] + m[-1])
json.dump(out, open(HERE + "/keys.json", "w"), indent=0, sort_keys=True)
