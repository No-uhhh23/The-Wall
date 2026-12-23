"""Renders the music beyond the Wall: python tools/music/render_beyond.py [--draft | --both] names
A piece with heat becomes <name>_1.ogg, <name>_2.ogg ...; --draft writes one wav of all
of it to /tmp/beyond/ instead (and one of the first layer alone). Every fight also gets
<name>_hunt.ogg (before the first blow), <name>_blow.ogg (over an entrance) and <name>_end.ogg (after the last): --around does
only those."""
import os, sys, time
for v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS"): os.environ.setdefault(v, "1")
from multiprocessing import Pool
import soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from beyond import BEYOND, FIGHTS, hunted, ending, blow, desk, SR
from band import ride, loudness
import numpy as np
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../audio/music"))
HUNTS = [n for n in FIGHTS if n != "what_the_wall_was_for"]     # bosses give no warning
HIGH = {"night_without_walls": -21.5, "crown_of_the_far_hills": -19.5}
TARGET = {"night_without_walls": -23.5, "what_the_wall_was_for": -14.8}


def ogg(path, x):
    x = x.astype(np.float32)
    with sf.SoundFile(path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=.62) as f:
        for i in range(0, len(x), 16384): f.write(x[i:i + 16384])


def job(a):
    name, part, draft = a
    t0 = time.time(); t = {"": BEYOND.get(name), "_hunt": lambda: hunted(name), "_end": lambda: ending(name), "_blow": lambda: blow(name)}[part](); t1 = time.time()
    L = t.layers()
    if name not in FIGHTS:      # a walk must never be as loud as a fight, nor sink under your own footsteps
        L[0] = L[0] * 10 ** ((TARGET.get(name, -20.5) - loudness(L[0])) / 20)
        L[0] = L[0] * ride(L[0], -28, HIGH.get(name, -18.5))[:, None]
    L = desk(L, {"_hunt": -23, "_end": -16, "_blow": -15}.get(part) or TARGET.get(name, -15.5 if name in FIGHTS else -20.5), .3 if name in FIGHTS else .15, ceil=.73 if name == "what_the_wall_was_for" else .77)
    if part in ("_end", "_blow"):      # not a loop: whatever rang on past the end is faded, not wrapped
        L = [x * np.clip((len(x) - np.arange(len(x))) / (1.2 * SR), 0, 1)[:, None] ** 1.5 for x in L]
    if draft != "ogg":
        os.makedirs("/tmp/beyond", exist_ok=True)
        for k in range(len(L)):      # what you hear at each heat; _all is everything
            sf.write("/tmp/beyond/%s%s.wav" % (name, part or ("_all" if k == len(L) - 1 else "_%d" % (k + 1))), sum(L[:k + 1]), SR)
    if draft != "wav":
        for k, x in enumerate(L): ogg(os.path.join(OUT, name + part + ("_%d" % (k + 1) if len(L) > 1 else "") + ".ogg"), x)
    return name + part, "%.0f s of music, notes %.0f s, mix %.0f s" % (t.N / SR, t1 - t0, time.time() - t1), t.odd[:4]


if __name__ == "__main__":
    names = [a for a in sys.argv[1:] if a[0] != "-"] or list(BEYOND)
    how = "wav" if "--draft" in sys.argv else "both" if "--both" in sys.argv else "ogg"
    todo = [(n, "", how) for n in names if "--around" not in sys.argv]
    todo += [(n, p, how) for n in names if n in FIGHTS for p in ("_hunt", "_end", "_blow") if p == "_end" or n in HUNTS]
    with Pool(min(3, len(todo))) as p:
        for r in p.imap_unordered(job, todo): print(*r, flush=True)
