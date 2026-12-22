"""Hums: "Hm.", "Mm.", "Hmm?", "Hrm." in somebody's own voice.

A speech model has no word for a closed-mouth hum. It reads "Mm" as the letters
"em em em" and "Hm" as "hum" or "hammer". So a hum is made here instead: the
person says a sentence with long m's in it, the steadiest m is kept, and WORLD
(pip install pyworld) holds that sound for as long as a hum lasts, with the
fall or rise of one. Used by render.py for every sentence that is only a hum.
"""
import re

import numpy as np

HUM = re.compile(r"^[\W_]*(h+r*m+|m+)([\s,-]+(h*m+))?[\W_]*$", re.I)
CARRIER = "Mum came home at some warm time, humming the same calm hymn to them."
STEP = 0.005    # seconds between WORLD frames

# seconds, breath before the voice, pitch from start to end as a share of the person's own
SHAPES = {
    "hm": (0.36, 0.07, [1.00, 1.03, 0.94, 0.84]),
    "mm": (0.42, 0.0, [0.94, 1.03, 1.00, 0.86]),
    "hmm": (0.62, 0.07, [0.98, 1.02, 0.97, 0.92, 0.84]),
    "hrm": (0.50, 0.06, [0.88, 0.90, 0.82, 0.74]),
    "?": (0.44, 0.06, [0.92, 0.94, 1.08, 1.30]),
}


def is_hum(text):
    # "M.'" is somebody's initial, not a hum
    return bool(HUM.match(text)) and len(re.sub(r"[^A-Za-z]", "", text)) > 1


def _shape(text):
    word = re.sub(r"[^a-z]", "", text.lower())
    if "?" in text:
        return SHAPES["?"]
    if "r" in word:
        return SHAPES["hrm"]
    if word.startswith("h"):
        return SHAPES["hm" if word == "hm" else "hmm"]
    return SHAPES["mm"]


def _steadiest_m(sp, f0, sr):
    """Frames (from, to) of the longest stretch with the mouth shut: voiced, and nearly all of it under 450 Hz."""
    f = np.linspace(0, sr / 2, sp.shape[1])
    low = sp[:, (f > 80) & (f < 450)].sum(1)
    high = sp[:, (f >= 450) & (f < 4000)].sum(1)
    shut = (f0 > 0) & (low > 0.05 * np.percentile(low, 90))
    ratio = 10 * np.log10(high / np.maximum(low, 1e-20) + 1e-9)
    need = int(0.05 / STEP)
    for limit in np.arange(-20, 0, 1.0):    # as shut as this voice gets
        best, start = (0, 0), None
        for i, ok in enumerate(np.append(shut & (ratio < limit), False)):
            if ok and start is None:
                start = i
            elif not ok and start is not None:
                if i - start > best[1] - best[0]:
                    best = (start, i)
                start = None
        if best[1] - best[0] >= need:
            return best
    raise ValueError("no m found in this voice")


def hum(text, speech, sr):
    """The hum `text` asks for, in the voice of `speech` (that person saying CARRIER)."""
    import pyworld as pw
    x = np.asarray(speech, np.float64)
    f0, t = pw.harvest(x, sr, f0_floor=60, f0_ceil=420, frame_period=STEP * 1000)
    sp = pw.cheaptrick(x, f0, t, sr)
    ap = pw.d4c(x, f0, t, sr)
    a, b = _steadiest_m(sp, f0, sr)
    cut = max(1, (b - a) // 6)    # leave out the lips closing and opening
    a, b = a + cut, b - cut
    own = float(np.median(f0[f0 > 0]))

    secs, breath, curve = _shape(text)
    n, nb = int(secs / STEP), int(breath / STEP)
    rng = np.random.default_rng(sum(map(ord, text)))
    # Wander to and fro through the real m, so the sound lives and never loops.
    walk = np.cumsum(rng.uniform(0.2, 1.0, n + nb))
    span = max(b - a - 1, 1)
    at = a + np.round(np.abs((walk + span) % (2 * span) - span)).astype(int)
    k = np.ones(9) / 9
    env = np.exp(np.apply_along_axis(lambda c: np.convolve(np.pad(c, 4, "edge"), k, "valid"), 0, np.log(sp[at])))
    air = np.minimum(ap[at], np.median(ap[a:b], axis=0))
    pitch = own * np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(curve)), curve)
    pitch *= 1 + 0.006 * np.convolve(rng.standard_normal(n + 8), k, "valid") * 3
    pitch = np.concatenate([np.zeros(nb), pitch])
    air[:nb] = 1.0
    # loudness: a little breath through the nose, a soft start, a long let-go
    s = np.linspace(0, 1, n)
    loud = np.minimum(1, s * secs / 0.05) * np.minimum(1, (1 - s) / 0.45) ** 1.3
    loud = np.concatenate([0.10 * np.sin(np.linspace(0, np.pi / 2, nb)), np.maximum(loud, 0.1 * (s < 0.1) * (nb > 0))])
    loud = np.maximum(loud, 1e-4)    # WORLD takes the logarithm
    env /= env.sum(1, keepdims=True)
    y = pw.synthesize(pitch, np.ascontiguousarray(env * (loud ** 2)[:, None]), np.ascontiguousarray(air), sr, STEP * 1000)
    return (y / max(1e-9, np.abs(y).max()) * 0.5).astype(np.float32)
