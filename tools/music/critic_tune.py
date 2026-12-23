"""Two checks on the tune, beside critic.py (put it in tools/music and commit it with the pieces):
  python critic_tune.py wrong SCORE             long tune notes a semitone from what another part holds
  python critic_tune.py stand SCORE FILE [..]   how far each tune stands out of a finished mix, per 8 bars
`wrong` lists suspects: a leaning note that resolves is fine, one that ends a phrase is not.
`stand` is a rough gauge. Town songs: Masons' Reel fiddle 69 to 100%, +1.6 to +4.5 dB; Lantern Way recorder 54 to 95%, +0.4 to +2.7 dB.
Octave doublings do not count as rivals."""
import os, sys
sys.path.insert(0, os.environ.get("MUSIC_TOOLS", os.path.dirname(os.path.abspath(__file__))))
import numpy as np
import critic


def wrong(score):
    for t, st in critic.read(score):
        for n, s in st.items():
            for a, m, d in s["line"]:
                if d < .9: continue
                bad = []
                for o, q in st.items():
                    if q["drum"] or o == n: continue
                    hit = [(min(a + d, b + e) - max(a, b), critic.name(p)) for b, p, e, _ in q["notes"]
                           if min(a + d, b + e) > max(a, b) and round(m - p) % 12 in (1, 11)]
                    if sum(h[0] for h in hit) >= .7: bad.append("%s %s for %.1f" % (o, "/".join(sorted({h[1] for h in hit})), sum(h[0] for h in hit)))
                if bad: print("bar %d beat %g  %s %s (%g long): %s" % (a // t.bpb + 1, a % t.bpb, n, critic.name(m), d, "; ".join(bad)))


def strength(x, sr, midi):
    n = 1 << 16
    S, f = np.abs(np.fft.rfft(x * np.hanning(len(x)), n)), np.fft.rfftfreq(n, 1 / sr)
    S = S * np.sqrt(f / 1000 + .05)
    out = []
    for m in midi:
        f0 = 440 * 2 ** ((m - 69) / 12)
        out.append(sum(S[(f > f0 * h * .985) & (f < f0 * h * 1.015)].max() / h ** .5 for h in range(1, 7)))
    return np.array(out)


def stand(score, path):
    t, st = critic.read(score)[0]
    x, sr = critic.load(path)
    x, cand = x.mean(1), np.arange(43, 97)
    print("== %s in %s" % (score, os.path.basename(path)))
    for n, s in st.items():
        for b in range(0, int(t.bars), 8):
            first, gap = [], []
            for a, p, d in s["line"]:
                i = int((a * t.spb + .04) * sr)
                seg, k = x[i:i + int(min(d * t.spb - .04, .6) * sr)], int(round(p)) - 43
                if not b <= a / t.bpb < b + 8 or d * t.spb < .28 or len(seg) < 3000 or not 0 <= k < len(cand): continue
                v = strength(seg, sr, cand)
                rival = max(v[j] for j in range(len(cand)) if (j - k) % 12)
                first.append(v[k] > rival); gap.append(20 * np.log10(v[k] / rival))
            if len(gap) > 3: print("  bars %3d-%3d %-10s %2d long notes: strongest pitch %3.0f%%, %+5.1f dB against the strongest rival" % (b + 1, b + 8, n, len(gap), 100 * np.mean(first), np.median(gap)))


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) < 2: print(__doc__)
    elif a[0] == "wrong": wrong(a[1])
    else:
        for f in a[2:]: stand(a[1], f)
