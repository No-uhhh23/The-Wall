"""Renders the music beyond the Wall: python tools/music/render_beyond.py [--draft] names
A piece with heat becomes <name>_1.ogg, <name>_2.ogg ...; --draft writes one wav of all
of it to /tmp/beyond/ instead (and one of the first layer alone)."""
import os, sys, time
for v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS"): os.environ.setdefault(v, "1")
from multiprocessing import Pool
import soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from beyond import BEYOND, FIGHTS, desk, SR
import numpy as np
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../audio/music"))
TARGET = {}


def job(a):
    name, draft = a
    t0 = time.time(); t = BEYOND[name](); t1 = time.time()
    L = desk(t.layers(), TARGET.get(name, -15.5 if name in FIGHTS else -20), .3 if name in FIGHTS else .15)
    if draft:
        os.makedirs("/tmp/beyond", exist_ok=True)
        sf.write("/tmp/beyond/%s_all.wav" % name, sum(L), SR); sf.write("/tmp/beyond/%s_1.wav" % name, L[0], SR)
    else:
        for k, x in enumerate(L):
            x = x.astype(np.float32)
            with sf.SoundFile(os.path.join(OUT, name + ("_%d" % (k + 1) if len(L) > 1 else "") + ".ogg"), "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=.62) as f:
                for i in range(0, len(x), 16384): f.write(x[i:i + 16384])
    return name, "%.0f s of music, notes %.0f s, mix %.0f s" % (t.N / SR, t1 - t0, time.time() - t1), t.odd[:4]


if __name__ == "__main__":
    names = [a for a in sys.argv[1:] if a[0] != "-"] or list(BEYOND)
    with Pool(min(3, len(names))) as p:
        for r in p.imap_unordered(job, [(n, "--draft" in sys.argv) for n in names]): print(*r, flush=True)
