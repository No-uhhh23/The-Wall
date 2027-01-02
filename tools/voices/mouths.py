#!/usr/bin/env python3
"""Listens to every recorded line and writes down which shape the lips make
when: audio/voices/<voice>.mouth, read by PeopleVoice, shown by VrmFace.

Run after render.py and pack.py; only clips that are new are listened to.
(tests/mouth_test.gd fails for a clip without one.) About 40 minutes for the
whole bank on 4 cores, seconds for a few lines.

  pip install onnxruntime soundfile numpy
  python tools/voices/mouths.py --model DIR [--voice kes] [--force]

DIR holds model_fp16.onnx and vocab.json of the phoneme recogniser
huggingface.co/mouthfool/wav2vec2-xls-r-300m-english-phoneme-onnx-fp16 (Apache 2.0).
Nothing of it ships with the game.

Format (little-endian): b"MTH1", u32 count, count x (16-byte ascii hash,
u32 offset, u32 length), then per clip two bytes a key: steps of 20 ms since the
key before it, and shape (low 5 bits) | loudness 0..7 (high 3 bits).
Shapes: the order of SOUNDS here = VrmFace.SHAPES.
"""
import argparse
import io
import json
import multiprocessing as mp
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pack  # noqa: E402

# shape number -> the sounds made with it. 0 = lips at rest, in a pause.
SOUNDS = ["", "m b p", "f v", "θ ð", "t d n l ɾ", "s z", "ʃ ʧ ʤ", "k g ŋ h j", "ɹ", "w",
          "ɑ", "æ", "ə", "ɛ", "ɝ", "ɪ", "i", "ʊ", "u", "aɪ", "aʊ", "eɪ", "oʊ", "ɔɪ"]
SHAPE = {s: i for i, group in enumerate(SOUNDS) for s in group.split()}
STEP = 0.02
PAUSE = 0.14  # s of quiet that shut the lips


def resample(x, sr):
    n = int(len(x) * 16000 // sr)
    X = np.fft.rfft(x)
    k = n // 2 + 1
    X = X[:k] if len(X) >= k else np.pad(X, (0, k - len(X)))
    return (np.fft.irfft(X, n) * (n / len(x))).astype(np.float32)


def loudness(x):
    """Per 20 ms step, 0..1 against the loud parts of this clip."""
    n = len(x) // 320 + 1
    y = np.pad(x, (0, n * 320 - len(x))).reshape(n, 320)
    r = np.sqrt((y * y).mean(1))
    return r / max(np.percentile(r, 92), 1e-4)


def keys_of(frames, loud):
    """frames: the sound heard in each step ("" for none) -> [(step, shape, loudness)]"""
    keys = []
    before = ""
    for i, s in enumerate(frames):
        if s and s != before:
            keys.append([i, SHAPE[s]])
        before = s
    # quiet stretches: shut, from where the sound ends. The stop before a t or k is short, so it stays open.
    quiet = np.convolve(loud, np.ones(3) / 3, "same") < 0.07
    i = 0
    need = int(PAUSE / STEP)
    while i < len(quiet):
        j = i
        while j < len(quiet) and quiet[j]:
            j += 1
        if j - i >= need or (j == len(quiet) and j > i):
            # sounds "heard" inside the quiet belong to its edges
            for k in keys:
                if i <= k[0] < j:
                    k[0] = i - 1 if k[0] - i < j - k[0] else j
            keys.append([max(i, 0), 0])
        i = max(j, i + 1)
    keys = [k for k in keys if 0 <= k[0]]
    keys.sort(key=lambda k: k[0])
    out = []
    for at, shape in keys:
        if out and (at == out[-1][0] or shape == out[-1][1] == 0):
            if shape == out[-1][1] or out[-1][1] == 0 or shape == 0:
                if out[-1][1] == 0 and shape:
                    out[-1][1] = shape
                continue
            at = out[-1][0] + 1
        near = loud[max(at - 1, 0):at + 4]
        v = float(near.max()) if len(near) else 0.0
        out.append([at, shape, int(round(min(v, 1.0) * 7)) if shape else 0])
    if not out or out[-1][1] != 0:
        out.append([max(len(loud), out[-1][0] + 1 if out else 0), 0, 0])
    return out


def encode(keys):
    b = bytearray()
    at = 0
    for t, shape, v in keys:
        while t - at >= 255:
            b += bytes([255, 0])
            at += 255
        b += bytes([t - at, shape | v << 5])
        at = t
    return bytes(b)


_sess = _vocab = None


def _begin(folder):
    global _sess, _vocab
    import onnxruntime as ort
    o = ort.SessionOptions()
    o.intra_op_num_threads = 1
    _sess = ort.InferenceSession(os.path.join(folder, "model_fp16.onnx"), o)
    _vocab = {i: s for s, i in json.load(open(os.path.join(folder, "vocab.json"), encoding="utf8")).items()}


def _listen(job):
    import soundfile as sf
    voice, h, data = job
    x, sr = sf.read(io.BytesIO(data), dtype="float32")
    if x.ndim > 1:
        x = x.mean(1)
    y = resample(x, sr)
    z = (y - y.mean()) / (y.std() + 1e-7)
    if len(z) < 1600:
        z = np.pad(z, (0, 1600 - len(z)))
    best = _sess.run(None, {_sess.get_inputs()[0].name: z[None]})[0][0].argmax(1)
    frames = [_vocab.get(int(i), "") for i in best]
    return voice, h, encode(keys_of([s if s in SHAPE else "" for s in frames], loudness(y)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--voice")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--jobs", type=int, default=os.cpu_count())
    a = ap.parse_args()
    bank = os.path.normpath(pack.BANK)
    with mp.get_context("spawn").Pool(a.jobs, _begin, (a.model,)) as pool:
        for name in sorted(os.listdir(bank)):
            voice, ext = os.path.splitext(name)
            if ext != ".vpack" or (a.voice and voice != a.voice):
                continue
            clips = pack.read_pack(os.path.join(bank, name))
            path = os.path.join(bank, voice + ".mouth")
            old = {} if a.force else pack.read_pack(path, b"MTH1")
            done = {h: d for h, d in old.items() if h in clips}
            new = [(voice, h, d) for h, d in clips.items() if h not in done]
            if not new and len(done) == len(old):
                continue
            for _, h, d in pool.imap_unordered(_listen, new, 4):
                done[h] = d
            pack.write_pack(path, done, b"MTH1")
            print("%-14s %5d clips (%d new)  %5.0f kB" % (voice, len(done), len(new), os.path.getsize(path) / 1e3), flush=True)


if __name__ == "__main__":
    main()
