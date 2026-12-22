#!/usr/bin/env python3
"""Records everything said in Lily's apothecary and in her romances (Kokoro-82M, Apache 2.0).

    godot --headless --path . --script res://tools/voices/dump_shop.gd
    python tools/voices/lily_shop.py                       # what's missing
    python tools/voices/lily_shop.py --voice hob --force   # one person again

Unlike the town's bank (render.py, sentence by sentence) every line here is one
take, so the breath and the tune run through it. A speech recogniser listens
back; a line with a word it can't make out, or that isn't clear, is read again
a little slower and a little faster, and the best take is kept. Then audio/voices/<voice>.vpack is written.

Needs the Kokoro model (see render.py; KOKORO_DIR). The listening back needs
    pip install sherpa-onnx scipy
and, in KOKORO_DIR/asr, sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8 from
https://github.com/k2-fsa/sherpa-onnx/releases/tag/asr-models, and in
KOKORO_DIR/mos, DNSMOS/sig_bak_ovr.onnx from github.com/microsoft/DNS-Challenge.
"""
import argparse
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor, as_completed

import render as bank
import pack as vpack

LINES = os.path.join(bank.ROOT, "tools", "voices", "shop_lines.tsv")
HEAR = os.path.join(bank.KOKORO_DIR, "asr", "sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8")
MOS = os.path.join(bank.KOKORO_DIR, "mos", "sig_bak_ovr.onnx")

# Blend of Kokoro voices, pace, accent.
CAST = {
    "lily":    ({"af_heart": 0.8, "af_bella": 0.2}, 1.03, "en-us"),    # warm, dry, quick
    "edda":    ({"bf_alice": 0.5, "af_kore": 0.5}, 1.00, "en-gb"),     # fen mapmaker, easy
    "corin":   ({"am_michael": 0.5, "bm_daniel": 0.5}, 0.95, "en-us"),  # tired captain
    "hob":     ({"am_liam": 0.6, "am_eric": 0.4}, 1.14, "en-us"),      # nineteen and in love with a dragon
    "anwen":   ({"bf_emma": 0.6, "af_nova": 0.4}, 0.92, "en-gb"),      # sits with the dying
    "rusk":    ({"am_echo": 0.6, "am_adam": 0.4}, 1.06, "en-us"),      # thief, deadpan
    "marta":   ({"bf_isabella": 0.7, "af_river": 0.3}, 1.12, "en-gb"),  # novelist, never stops
    "garrick": ({"bm_lewis": 0.7, "am_onyx": 0.3}, 0.92, "en-gb"),     # old mason
    "isolde":  ({"af_kore": 0.6, "af_alloy": 0.4}, 1.06, "en-us"),     # drake hunter, short of words
    "wim":     ({"am_eric": 0.5, "bm_fable": 0.5}, 1.00, "en-gb"),     # shy
    "brigid":  ({"af_alloy": 0.4, "bf_alice": 0.3, "af_nova": 0.3}, 1.08, "en-gb"),  # loud foreman
    # Lily's four (scripts/romance/)
    "juno":    ({"bf_lily": 0.7, "af_kore": 0.3}, 1.08, "en-gb"),      # glassblower, loud and quick
    "bastian": ({"am_michael": 0.6, "bm_lewis": 0.4}, 0.94, "en-gb"),  # low, careful, tired
    "cass":    ({"bm_daniel": 0.6, "am_eric": 0.4}, 1.03, "en-gb"),    # wry, light
    "thess":   ({"bf_emma": 0.45, "af_sarah": 0.3, "af_nicole": 0.25}, 0.98, "en-gb"),  # smoky, theatrical
}
CAST.update({k: bank.CAST[k] for k in ("dorran", "maren", "hask", "odric")})   # they have a part in those
PACES = (1.0, 0.95, 1.05)
CLEAR = 3.3           # a take this clear, with every word right, is kept
LOUDNESS = 0.112      # RMS of the speaking parts, the bank's -19 dBFS

_ear = None
_mos = None


def _init():
    global _ear, _mos
    bank._worker_init()
    if os.path.isdir(HEAR):
        import sherpa_onnx
        p = HEAR + os.sep
        _ear = sherpa_onnx.OfflineRecognizer.from_transducer(
            p + "encoder.int8.onnx", p + "decoder.int8.onnx", p + "joiner.int8.onnx", p + "tokens.txt",
            num_threads=1, model_type="nemo_transducer")
    if os.path.exists(MOS):
        import onnxruntime as ort
        so = ort.SessionOptions()
        so.intra_op_num_threads = 1
        _mos = ort.InferenceSession(MOS, so, providers=["CPUExecutionProvider"])


NUMBERS = {"1": "one", "2": "two", "3": "three", "4": "four", "5": "five", "6": "six", "7": "seven", "8": "eight",
           "9": "nine", "10": "ten", "11": "eleven", "12": "twelve", "19": "nineteen", "20": "twenty", "30": "thirty",
           "40": "forty", "50": "fifty", "60": "sixty", "100": "hundred"}


def _words(t):
    t = t.lower().replace("\u2019", "'").replace("-", " ")
    return [NUMBERS.get(w, w) for w in re.sub(r"[^a-z0-9' ]+", " ", t).split()]


def missed(written, heard):
    """How many words the listener got differently (edit distance)."""
    r, h = _words(written), _words(heard)
    d = list(range(len(h) + 1))
    for i, x in enumerate(r, 1):
        last, d[0] = d[0], i
        for j, y in enumerate(h, 1):
            last, d[j] = d[j], min(d[j] + 1, d[j - 1] + 1, last + (x != y))
    return d[-1]


def hear(a, sr):
    s = _ear.create_stream()
    s.accept_waveform(16000, _to16(a, sr))
    _ear.decode_stream(s)
    return s.result.text


def _to16(a, sr):
    import scipy.signal as ss
    return a if sr == 16000 else ss.resample_poly(a, 16000, sr).astype("float32")


def clarity(a, sr):
    """DNSMOS overall, 1 to 5."""
    import numpy as np
    x = _to16(a, sr)
    n = int(9.01 * 16000)
    while len(x) < n:
        x = np.concatenate([x, x])
    got = [_mos.run(None, {"input_1": x[i:i + n][None]})[0][0][2] for i in range(0, len(x) - n + 1, 32000)]
    o = float(np.mean(got))
    return -0.06766283 * o * o + 1.11546468 * o + 0.04602535


def finish(a, sr):
    """Trim, even the loudness, soften the ends, add the lead and the breath."""
    import numpy as np
    loud = np.where(np.abs(a) > 0.01)[0]
    if loud.size:
        a = a[max(loud[0] - int(0.02 * sr), 0): loud[-1] + int(0.06 * sr)].copy()
    n = max(1, int(0.02 * sr))
    env = np.sqrt(np.convolve(a * a, np.ones(n) / n, "same"))
    speaking = a[env > 0.1 * env.max()]
    a *= LOUDNESS * 1.12 / max(1e-5, float(np.sqrt(np.mean(speaking ** 2))))
    peak = float(np.max(np.abs(a)))
    if peak > 0.89:   # a soft knee rather than turning the whole line down
        over = np.abs(a) > 0.7
        a[over] = np.sign(a[over]) * (0.7 + 0.19 * np.tanh((np.abs(a[over]) - 0.7) / 0.19))
    f = int(0.008 * sr)
    a[:f] *= np.linspace(0, 1, f)
    a[-f:] *= np.linspace(1, 0, f)
    return np.concatenate([np.zeros(int(0.03 * sr), np.float32), a, np.zeros(int(0.16 * sr), np.float32)]).astype("float32")


def record(voice, name, text):
    import numpy as np
    import soundfile as sf
    blend, speed, lang = CAST[voice]
    style = bank._style(blend)
    best = None
    for pace in PACES:
        a, sr = bank._k.create(bank.say_as(text), voice=style, speed=speed * pace, lang=lang)
        a = np.asarray(a, dtype=np.float32)
        wrong = missed(text, hear(a, sr)) if _ear else 0
        clear = clarity(a, sr) if _mos else 0.0
        if best is None or (-wrong, clear) > best[0]:
            best = ((-wrong, clear), a, sr)
        if (not _ear or wrong == 0) and (not _mos or clear >= CLEAR):
            break
    out = os.path.join(bank.BANK, voice, name + ".ogg")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    sf.write(out + ".tmp", finish(best[1], best[2]), best[2], format="OGG", subtype="VORBIS", compression_level=0.3)
    os.replace(out + ".tmp", out)
    return voice, text, -best[0][0], best[0][1]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--voice", help="only this person")
    ap.add_argument("--force", action="store_true", help="again even if the clip is in the bank")
    ap.add_argument("--workers", type=int, default=max(1, (os.cpu_count() or 2) - 1))
    args = ap.parse_args()
    with open(LINES, encoding="utf-8") as f:
        rows = [l.rstrip("\n").split("\t") for l in f if l.strip()]
    have = {v: vpack.read_pack(os.path.join(bank.BANK, v + ".vpack")) for v in CAST}
    todo = [r for r in rows if r[0] in CAST and (not args.voice or r[0] == args.voice)
            and (args.force or (r[1] not in have[r[0]] and not os.path.exists(os.path.join(bank.BANK, r[0], r[1] + ".ogg"))))]
    print(f"{len(rows)} lines, {len(todo)} to record", flush=True)
    scores, unsure = [], []
    with ProcessPoolExecutor(args.workers, initializer=_init) as ex:
        for i, fu in enumerate(as_completed([ex.submit(record, *r) for r in todo]), 1):
            voice, text, wrong, clear = fu.result()
            scores.append(clear)
            if wrong:
                unsure.append(f"{voice}\t{wrong}\t{text}")
            if i % 40 == 0:
                print(f"{i}/{len(todo)}", flush=True)
    if scores:
        print(f"clarity {sum(scores) / len(scores):.2f}, lines where a word was heard differently: {len(unsure)}")
        print("\n".join(sorted(unsure)))
    vpack.main()


if __name__ == "__main__":
    main()
