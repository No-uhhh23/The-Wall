"""Renders the voice bank: every sentence the game's people say, in each
person's own neural voice (Kokoro-82M, Apache 2.0, runs offline).

    python tools/voices/render.py              # render what's missing
    python tools/voices/render.py --voice kes --force   # redo one person
    python tools/voices/render.py --hums       # redo every "Hm.", "Mm.", "Hrm."
    python tools/voices/render.py --prune      # also delete clips no longer used

Reads tools/voices/lines.tsv (from dump_lines.gd) and the game's
user://voice_missing.tsv (sentences heard in play that weren't in the bank),
writes audio/voices/<voice>/<file>.ogg, then packs them into
audio/voices/<voice>.vpack (tools/voices/pack.py: the game reads the packs).
Change a person's sound in CAST below, then rerun with --voice <them> --force.

Needs the Kokoro model next to the venv (see KOKORO_DIR):
    python -m venv venv && venv/Scripts/pip install kokoro-onnx soundfile pyworld "setuptools<81"
    kokoro-v1.0.onnx and voices-v1.0.bin from
    https://github.com/thewh1teagle/kokoro-onnx/releases (model-files-v1.0)
"""
import argparse
import ctypes
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor, as_completed

from hum import is_hum

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BANK = os.path.join(ROOT, "audio", "voices")
LINES = os.path.join(ROOT, "tools", "voices", "lines.tsv")
MISSING = os.path.join(os.environ.get("APPDATA", ""), "Godot", "app_userdata", "The Wall", "voice_missing.tsv")
KOKORO_DIR = os.environ.get("KOKORO_DIR", os.path.join(os.path.expanduser("~"), "the-wall-voicegen"))

# Each person's voice: a blend of Kokoro voices (weights), how fast they talk,
# and accent ("en-gb" / "en-us"). Speeds above 1.0 are quicker than Kokoro's
# default read; real conversation runs a little faster than narration.
CAST = {
    # --- story cast
    "odric":    ({"bm_george": 0.7, "bm_fable": 0.3}, 1.06, "en-gb"),     # warm guide
    "ilsabet":  ({"bf_emma": 0.7, "af_heart": 0.3}, 1.08, "en-gb"),       # innkeeper
    "quillon":  ({"am_michael": 0.6, "bm_fable": 0.4}, 1.10, "en-us"),    # greedy assessor
    "maren":    ({"af_heart": 0.6, "bf_isabella": 0.4}, 1.02, "en-us"),   # shrine keeper
    "hask":     ({"am_fenrir": 0.5, "bm_lewis": 0.5}, 1.00, "en-gb"),     # stern warden
    "ilse":     ({"af_aoede": 0.7, "bf_emma": 0.3}, 1.08, "en-us"),       # cartographer
    "aurel":    ({"bm_fable": 0.6, "bm_george": 0.2, "am_echo": 0.2}, 1.00, "en-gb"),  # custodian
    "vesper":   ({"af_nicole": 0.6, "af_nova": 0.4}, 1.00, "en-us"),      # quiet, breathy
    # --- the regulars
    "ardan":    ({"am_fenrir": 0.6, "am_onyx": 0.4}, 1.00, "en-us"),      # scarred veteran
    "kes":      ({"af_bella": 0.6, "af_kore": 0.4}, 1.14, "en-us"),        # quick cheerful thief
    "ottoline": ({"bf_isabella": 0.6, "af_sarah": 0.4}, 1.00, "en-gb"),   # healer
    "dorran":   ({"bm_george": 0.5, "am_michael": 0.5}, 1.02, "en-gb"),   # retired captain
    "mordecai": ({"bm_fable": 0.7, "bm_lewis": 0.3}, 1.00, "en-gb"),      # soft-spoken dealer
    "pell":     ({"am_puck": 0.7, "am_echo": 0.3}, 1.12, "en-us"),        # loud singer
    "wren":     ({"af_nicole": 0.5, "af_sky": 0.5}, 1.14, "en-us"),        # nervous scholar
    "grenn":    ({"am_onyx": 0.5, "am_fenrir": 0.3, "am_santa": 0.2}, 1.00, "en-us"),  # the Butcher
    "seraphine": ({"bf_emma": 0.6, "bf_alice": 0.4}, 1.02, "en-gb"),      # proud duelist
    "tam":      ({"am_puck": 0.6, "am_liam": 0.4}, 1.14, "en-us"),         # eager youngster
    "madge":    ({"af_sarah": 0.6, "bf_lily": 0.4}, 1.10, "en-gb"),       # shrewd trader
    "jory":     ({"bm_daniel": 0.5, "bm_george": 0.5}, 1.00, "en-gb"),    # old trapper
    # --- strangers (merchants, rivals, anyone else), picked from their name
    "stranger_m0": ({"am_michael": 1.0}, 1.06, "en-us"),
    "stranger_m1": ({"am_fenrir": 0.5, "am_eric": 0.5}, 1.06, "en-us"),
    "stranger_m2": ({"bm_george": 0.6, "am_puck": 0.4}, 1.08, "en-gb"),
    "stranger_f0": ({"af_heart": 0.5, "af_kore": 0.5}, 1.08, "en-us"),
    "stranger_f1": ({"af_bella": 0.5, "bf_isabella": 0.5}, 1.06, "en-us"),
    "stranger_f2": ({"af_nova": 0.6, "af_aoede": 0.4}, 1.08, "en-us"),
}

SR = 24000
LEAD = int(0.03 * SR)   # silence before each clip
TAIL = int(0.16 * SR)   # and after: the breath between sentences


def say_as(text):
    """Spellings the voice reads better. The bank key stays the written line."""
    t = text
    # Without a vowel these are read out as letters ("em em"). A sentence that
    # is nothing but a hum never gets here: see hum.py.
    t = re.sub(r"\b(Hm+|Mm+|Hrm+)\b", "Hmm", t, flags=re.I)
    t = re.sub(r"\bgrr+\b", "gurr", t, flags=re.I)
    t = re.sub(r"\bshh+\b", "shush", t, flags=re.I)
    t = re.sub(r"^\.\.\.\s*", "", t)
    t = t.replace("...", "\u2026")
    return t


_k = None


def _worker_init():
    global _k
    try:  # stay out of the way of whatever else is running
        ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(), 0x4000)
    except Exception:
        pass
    import onnxruntime as ort
    from kokoro_onnx import Kokoro
    so = ort.SessionOptions()
    so.intra_op_num_threads = 2
    sess = ort.InferenceSession(os.path.join(KOKORO_DIR, "kokoro-v1.0.onnx"), so, providers=["CPUExecutionProvider"])
    _k = Kokoro.from_session(sess, os.path.join(KOKORO_DIR, "voices-v1.0.bin"))


def _style(blend):
    import numpy as np
    s = None
    for name, w in blend.items():
        v = _k.get_voice_style(name) * w
        s = v if s is None else s + v
    return s / sum(blend.values())


_carriers = {}


def _hum(voice, text):
    import hum
    if voice not in _carriers:
        blend, speed, lang = CAST[voice]
        _carriers[voice] = _k.create(hum.CARRIER, voice=_style(blend), speed=speed, lang=lang)
    speech, sr = _carriers[voice]
    return hum.hum(text, speech, sr), sr


def _render(voice, fname, text):
    import numpy as np
    import soundfile as sf
    if is_hum(text):
        audio, sr = _hum(voice, text)
    else:
        blend, speed, lang = CAST[voice]
        audio, sr = _k.create(say_as(text), voice=_style(blend), speed=speed, lang=lang)
    a = np.asarray(audio, dtype=np.float32)
    # Trim the model's own silence, then add our fixed lead and breath.
    loud = np.where(np.abs(a) > 0.01)[0]
    if loud.size:
        a = a[max(loud[0] - int(0.01 * sr), 0): loud[-1] + int(0.03 * sr)]
    # Even loudness across the cast: RMS to about -19 dBFS, peaks under -1 dBFS.
    rms = float(np.sqrt(np.mean(a * a))) if a.size else 0.0
    if rms > 1e-5:
        a *= 0.112 / rms
    peak = float(np.max(np.abs(a))) if a.size else 0.0
    if peak > 0.89:
        a *= 0.89 / peak
    a = np.concatenate([np.zeros(LEAD, np.float32), a, np.zeros(TAIL, np.float32)])
    out = os.path.join(BANK, voice, fname + ".ogg")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    tmp = out + ".tmp"
    sf.write(tmp, a, sr, format="OGG", subtype="VORBIS", compression_level=0.7)
    os.replace(tmp, out)
    return out


def read_rows(path):
    rows = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            for line in f:
                parts = line.rstrip("\n").split("\t")
                if len(parts) == 3 and parts[0] in CAST:
                    rows[(parts[0], parts[1])] = parts[2]
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--voice", help="only this person (a CAST key)")
    ap.add_argument("--force", action="store_true", help="render again even if the clip exists")
    ap.add_argument("--hums", action="store_true", help="render every hum again")
    ap.add_argument("--prune", action="store_true", help="delete clips no longer in any list")
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--workers", type=int, default=max(1, min(4, (os.cpu_count() or 4) // 4)))
    args = ap.parse_args()

    import pack as vpack
    packed = {}
    for v in os.listdir(BANK) if os.path.isdir(BANK) else []:
        if v.endswith(".vpack"):
            packed[v[:-6]] = set(vpack.read_pack(os.path.join(BANK, v)))
    rows = read_rows(LINES)
    rows.update(read_rows(MISSING))
    todo = [(v, f, t) for (v, f), t in sorted(rows.items())
            if (not args.voice or v == args.voice)
            and (args.force or (args.hums and is_hum(t)) or not (os.path.exists(os.path.join(BANK, v, f + ".ogg")) or f in packed.get(v, ())))]
    if args.limit:
        todo = todo[: args.limit]
    print(f"{len(rows)} sentences known, {len(todo)} to render with {args.workers} workers", flush=True)

    if args.prune:
        keep = {(v, f) for v, f in rows}
        for v in os.listdir(BANK) if os.path.isdir(BANK) else []:
            if v.endswith(".vpack"):
                clips = vpack.read_pack(os.path.join(BANK, v))
                kept = {k: c for k, c in clips.items() if (v[:-6], k) in keep}
                if len(kept) < len(clips):
                    vpack.write_pack(os.path.join(BANK, v), kept)
                continue
            d = os.path.join(BANK, v)
            for fn in os.listdir(d):
                if fn.endswith(".ogg") and (v, fn[:-4]) not in keep:
                    os.remove(os.path.join(d, fn))
                    imp = os.path.join(d, fn + ".import")
                    if os.path.exists(imp):
                        os.remove(imp)

    done = 0
    with ProcessPoolExecutor(args.workers, initializer=_worker_init) as ex:
        futs = [ex.submit(_render, *job) for job in todo]
        for fu in as_completed(futs):
            try:
                fu.result()
            except Exception as e:  # one bad line shouldn't stop the rest
                print("failed:", e, file=sys.stderr)
            done += 1
            if done % 200 == 0 or done == len(todo):
                print(f"{done}/{len(todo)}", flush=True)
    vpack.main()   # fold the new clips into the packs


if __name__ == "__main__":
    main()
