"""Renders the score to res://audio/music/*.ogg and measures it.
  python tools/music/render.py              render everything, then report
  python tools/music/render.py cave boss    only these
  python tools/music/render.py --check      only measure the files on disk
Needs numpy, scipy, soundfile (dev machine only; the game just plays the files)."""
import os, sys, time
for v in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS"): os.environ.setdefault(v, "1")
from multiprocessing import Pool
import numpy as np
import soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import *
from scores import SCORES, TARGET

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../audio/music"))
QUALITY = 0.72   # libsndfile compression level: higher = smaller files


def save(name, x):
    x = x.astype(np.float32)
    with sf.SoundFile(os.path.join(OUT, name + ".ogg"), "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=QUALITY) as f:
        for i in range(0, len(x), 16384): f.write(x[i:i + 16384])


def job(name):
    t0 = time.time()
    tgt = TARGET.get(name, -22 if name.endswith("_night") else -19.5)
    tr = SCORES[name]()
    many = isinstance(tr, list)
    tr = tr if many else [tr]
    odd = [o for t in tr for o in t.odd]
    for k, x in enumerate(master([t.mixdown() for t in tr], tgt)):
        save("%s_%d" % (name, k + 1) if many else name, x)
    return name, time.time() - t0, odd


def measure(path):
    x, sr = sf.read(path)
    N = len(x)
    # Seam: the step from last to first sample against ordinary steps around it.
    d = np.abs(np.diff(np.concatenate([x[-2000:], x[:2000]]), axis=0)).max(1)
    lv = lambda y: 10 * np.log10((y ** 2).mean() + 1e-12)
    m = x.mean(1)
    n = 8192; w = np.hanning(n); S = np.zeros(n // 2 + 1); ch = np.zeros(12); flux = []; last = None
    fr = np.fft.rfftfreq(n, 1 / sr); ok = (fr > 60) & (fr < 2000)
    pc = np.round(12 * np.log2(np.maximum(fr, 1) / 440) + 69).astype(int) % 12
    for i in range(0, N - n, n // 2):
        s = np.abs(np.fft.rfft(m[i:i + n] * w)); S += s ** 2
        ch += np.bincount(pc[ok], s[ok], 12)
    w2 = np.hanning(1024)
    for i in range(0, N - 1024, 1024):
        s = np.log1p(50 * np.abs(np.fft.rfft(m[i:i + 1024] * w2)))
        if last is not None: flux.append(np.maximum(s - last, 0).mean())
        last = s
    flux = np.array(flux)
    bands = [10 * np.log10(S[(fr >= a) & (fr < b)].sum() / S.sum() + 1e-6) for a, b in ((30, 120), (120, 300), (300, 700), (700, 1500), (1500, 3500), (3500, 12000))]
    ac = flux - flux.mean()
    ac = np.correlate(ac, ac, "full")[len(ac):len(ac) + 130] / (ac @ ac)
    return dict(sec=N / sr, kb=os.path.getsize(path) / 1024, peak=np.abs(x).max(), rms=lv(x), loud=loudness(x),
                seam=d[1999] / (np.percentile(d, 99) + 1e-6), dlev=lv(x[:4410]) - lv(x[-4410:]), clip=int((np.abs(x) >= .999).sum()),
                cent=(S * fr).sum() / S.sum(), onset=flux.mean(), width=np.std(x[:, 0] - x[:, 1]) / (np.std(m) * 2 + 1e-9),
                chroma=ch / ch.sum(), bands=np.array(bands), rhythm=ac)


def report():
    names = sorted(f[:-4] for f in os.listdir(OUT) if f.endswith(".ogg"))
    with Pool(3) as p: M = dict(zip(names, p.map(measure, [os.path.join(OUT, n + ".ogg") for n in names])))
    print("%-17s %5s %5s %5s %6s %6s %5s %6s %4s %6s %5s %5s" % ("track", "sec", "KB", "peak", "rms", "loud", "seam", "dLev", "clip", "centr", "onset", "width"))
    for n in names:
        print("%-17s %5.1f %5d %5.2f %6.1f %6.1f %5.2f %6.1f %4d %6d %5.2f %5.2f" % ((n,) + tuple(M[n][k] for k in "sec kb peak rms loud seam dlev clip cent onset width".split())))
    print("total %.1f MB, %.1f min" % (sum(m["kb"] for m in M.values()) / 1024, sum(m["sec"] for m in M.values()) / 60))

    def dist(a, b):   # notes used + tone balance + brightness + rhythm
        a, b = M[a], M[b]
        return (np.abs(a["chroma"] - b["chroma"]).sum() / .4 + np.abs(a["bands"] - b["bands"]).mean() / 5
                + abs(np.log2(a["cent"] / b["cent"])) + np.abs(a["rhythm"] - b["rhythm"]).mean() / .12)
    P = sorted((dist(a, b), a, b) for i, a in enumerate(names) for b in names[i + 1:] if not (a[:4] == b[:4] == "boss"))
    if P: print("closest pairs:", "; ".join("%s/%s %.2f" % (a, b, d) for d, a, b in P[:6]), "| median %.2f" % np.median([p[0] for p in P]))
    bad = [n for n in names if M[n]["clip"] or M[n]["peak"] > .95 or M[n]["seam"] > 2] + (["themes too alike"] if P and P[0][0] < .8 else [])
    print("OK" if not bad else "PROBLEM: " + ", ".join(bad))


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    os.makedirs(OUT, exist_ok=True)
    if "--check" not in sys.argv:
        with Pool(3) as p:
            for n, s, odd in p.imap_unordered(job, args or list(SCORES)): print("%s %.0fs %s" % (n, s, odd or ""), flush=True)
    report()
