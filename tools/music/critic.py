"""The music critic's instruments: reads a score note by note, and measures a render.
  python tools/music/critic.py score combat_green     the writing (no samples needed)
  python tools/music/critic.py audio path/to/a.ogg    the sound (several files: one row each)
  python tools/music/critic.py arc a.ogg              loudness and tone, a column every 4 s
  python tools/music/critic.py layers a.ogg b.ogg c.ogg    files that play together (boss)
Needs numpy, scipy, soundfile, pyloudnorm. The bar it serves: docs/MUSIC_BAR.md.
It measures; it does not hear. A clean report is needed for a pass, never enough for one."""
import collections, os, sys, warnings
from multiprocessing import Pool
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
warnings.filterwarnings("ignore")
PC = "C Db D Eb E F Gb G Ab A Bb B".split()
UNPITCHED = ("BIGDRUM TAIKO BOOM KICK SNARE SHAKER CRASH SWELL FRAME FRAMEMUTE DOUM TEK TOM WOOD LOWWOOD ANVIL CLAPS TAMB "
             "CASTANETS CYMBAL GONG BASSDRUM TIMP_ROLL").split()


def name(m): return "%s%d" % (PC[int(round(m)) % 12], int(round(m)) // 12 - 1)


# ------------------------------------------------------------------ the writing
def read(score):
    """Every note of a score: runs it with the instruments and the mixing left out."""
    import samples
    samples.available = lambda: True
    import engine
    events, lines = collections.defaultdict(list), collections.defaultdict(list)

    def at(s, beat, midi, beats=1.0, vel=.8, pan=None, prev=None):
        events[s].append((float(beat), float(midi), float(beats), float(vel)))
        return s
    real_mel, real_hits = engine.Stem.mel, engine.Stem.hits

    def mel(s, beat, text, o=0, vel=.8, shift=0, orn=0.0, gate=.97, slide=True, tr=0):
        b = beat
        for st, acc, d, _ in engine.parse(text):
            if st is not None: lines[s].append((b, s.t.deg(st[0] + shift, st[1] + o) + acc + tr, d))
            b += d
        return real_mel(s, beat, text, o, vel, shift, orn, gate, slide, tr)

    def hits(s, *a, **k):
        s.drum = True
        return real_hits(s, *a, **k)
    engine.Stem.at, engine.Stem.mel, engine.Stem.hits = at, mel, hits
    engine.Track.bed = lambda t, n, lvl, *a, **k: t.stem(n, None, lvl)
    import scores, beyond
    known = {**scores.SCORES, **{"hook:" + h: (lambda h=h: beyond.sketch(h)) for h in beyond.HOOKS}, **beyond.BEYOND}
    if score not in known: raise SystemExit("no score named %s; there are: %s" % (score, " ".join(known)))
    got = known[score]()
    out = []
    for t in got if isinstance(got, list) else [got]:
        st = {}
        for n, s in t.stems.items():
            pitches = {e[1] for e in events[s]}
            st[n] = dict(notes=sorted(events[s]), line=sorted(lines[s]), lvl=s.lvl,
                         drum=len(pitches) <= 1 and (getattr(s, "drum", False) or len(events[s]) > 0))
        out.append((t, st))
    return out


def bar_print(notes, b, bpb):
    return tuple(sorted((round(n[0] - b * bpb, 2), round(n[1]), round(n[2], 1)) for n in notes if b * bpb - .01 <= n[0] < (b + 1) * bpb - .01))


def score_report(score):
    for k, (t, st) in enumerate(read(score)):
        bpb, bars = t.bpb, t.bars
        print("\n=== %s%s   %.0f bpm, %g in a bar, %d bars, %.0f s, tonic %s" % (score, " layer %d" % (k + 1) if k else "", 60 / t.spb, bpb, bars, t.N / 44100, name(t.tonic)))
        if t.odd: print("BARS THAT DO NOT ADD UP:", t.odd)
        # who plays when: one column per bar
        print("\nBars played (# busy, + some, . silent)")
        for n, s in st.items():
            row, seen = "", set()
            for b in range(bars):
                p = bar_print(s["notes"], b, bpb)
                row += "." if not p else ("#" if len(p) >= bpb * 2 else "+")
                if p: seen.add(p)
            used = sum(c != "." for c in row)
            print("  %-10s %s  %2d of %2d bars differ" % (n[:10], " ".join(row[i:i + 8] for i in range(0, bars, 8)), len(seen), used))
        whole = [tuple(bar_print(s["notes"], b, bpb) for s in st.values()) for b in range(bars)]
        print("  whole-band bars that are exact repeats: %d of %d" % (bars - len(set(whole)), bars))
        # weight per 4 bars
        rows = []
        for b in range(0, bars, 4):
            ns = [(n, e) for n, s in st.items() for e in s["notes"] if b * bpb <= e[0] < (b + 4) * bpb]
            pit = [e[1] for n, e in ns if not st[n]["drum"]]
            rows.append("bars %2d-%2d: %2d parts, %5.1f notes a beat, %s to %s" % (b + 1, min(b + 4, bars), len({n for n, _ in ns}), len(ns) / (4 * bpb),
                        name(min(pit)) if pit else "-", name(max(pit)) if pit else "-"))
        print("\nWeight"); print("  " + "\n  ".join(rows))
        # harmony: what sounds in each bar
        seq, home = [], {(t.tonic + d) % 12 for d in t.mode}
        outside = total = 0
        for b in range(bars):
            w, low = np.zeros(12), 999
            for s in st.values():
                if s["drum"]: continue
                for a, m, d, v in s["notes"]:
                    x = min(a + d, (b + 1) * bpb) - max(a, b * bpb)
                    if x > 0:
                        w[int(round(m)) % 12] += x * v
                        if a < b * bpb + .3 and m < low: low = m
            total += w.sum(); outside += sum(w[p] for p in range(12) if p not in home)
            top = [PC[p] for p in np.argsort(-w)[:4] if w[p] > w.max() * .3]
            seq.append("%s(%s)" % (PC[int(round(low)) % 12] if low < 999 else "-", " ".join(sorted(top))))
        print("\nHarmony by bar: bass(strongest notes)")
        for i in range(0, bars, 8): print("  %2d  %s" % (i + 1, "  ".join(seq[i:i + 8])))
        basses = [q.split("(")[0] for q in seq]
        print("  different bars of harmony %d, bass moves on %d of %d barlines, %.0f%% of the sound is outside the home mode" % (
            len(set(seq)), sum(a != b for a, b in zip(basses, basses[1:])), bars - 1, 100 * outside / max(total, 1e-9)))
        # tunes
        print("\nTunes")
        for n, s in st.items():
            L = s["line"]
            if len(L) < 4: continue
            tops = {}
            for a, m, d in L: tops[a] = (m, d)
            L = [(a, *tops[a]) for a in sorted(tops)]
            iv = [int(round(y[1] - x[1])) for x, y in zip(L, L[1:]) if y[0] - x[0] - x[2] < .1]
            hi = max(L, key=lambda q: q[1])
            off = sum(abs(q[0] - round(q[0])) > .01 for q in L) / len(L)
            tie = sum(int((q[0] + q[2] - .01) // bpb) > int(q[0] // bpb) for q in L) / len(L)
            print("  %-10s %3d notes, %s-%s, top note first at bar %d, steps %d%% leaps of a 4th or more %d%% (widest %d), off the beat %d%%, over the barline %d%%, %d note lengths" % (
                n[:10], len(L), name(min(q[1] for q in L)), name(hi[1]), hi[0] // bpb + 1,
                100 * sum(abs(i) in (1, 2) for i in iv) / max(1, len(iv)), 100 * sum(abs(i) >= 5 for i in iv) / max(1, len(iv)), max([abs(i) for i in iv] or [0]),
                100 * off, 100 * tie, len({round(q[2], 3) for q in L})))
        # rubs: long notes a semitone (or minor ninth) apart, and crowding down low
        held = [(a, a + d, m, n) for n, s in st.items() if not s["drum"] for a, m, d, v in s["notes"] if d >= 1]
        held.sort()
        rub, mud = collections.Counter(), collections.Counter()
        for i, x in enumerate(held):
            for y in held[i + 1:]:
                if y[0] >= x[1]: break
                over = min(x[1], y[1]) - y[0]
                gap = abs(round(x[2] - y[2]))
                if over >= .9 and gap in (1, 13): rub[(int(y[0] // bpb) + 1, name(min(x[2], y[2])), name(max(x[2], y[2])), *sorted((x[3], y[3])))] += 1
                if over >= .9 and 0 < gap < 5 and max(x[2], y[2]) < 48: mud[(int(y[0] // bpb) + 1, *sorted((x[3], y[3])))] += 1
        print("\nHeld semitone rubs: %d%s" % (len(rub), "".join("\n  bar %d %s against %s (%s, %s)" % r for r in sorted(rub)[:14])))
        print("Low notes too close together (below C3): %d%s" % (len(mud), "".join("\n  bar %d (%s, %s)" % r for r in sorted(mud)[:6])))


# -------------------------------------------------------------------- the sound
BANDS = (("sub", 25, 60), ("bass", 60, 150), ("mud", 150, 400), ("body", 400, 1000), ("bite", 1000, 2500), ("edge", 2500, 6000), ("air", 6000, 14000))


def load(p):
    import soundfile as sf
    x, sr = sf.read(p, always_2d=True)
    return np.repeat(x, 2, 1)[:, :2] if x.shape[1] == 1 else x, sr


def kweight(x, sr):
    import pyloudnorm
    m = pyloudnorm.Meter(sr)
    y = x.copy()
    for f in m._filters.values():
        for c in range(2): y[:, c] = f.apply_filter(y[:, c])
    return y


def short(x, sr, win=3.0, hop=1.0):
    """Short-term loudness round the loop."""
    y = (kweight(np.concatenate([x[-sr * 3:], x, x[:int(sr * win)]]), sr)[sr * 3:] ** 2).sum(1)
    c = np.concatenate([[0], np.cumsum(y)])
    i = np.arange(0, len(x), int(hop * sr))
    return -.691 + 10 * np.log10((c[i + int(win * sr)] - c[i]) / (win * sr) + 1e-12)


def spectrum(m, sr, n=8192):
    k = max(1, (len(m) - n) // (n // 2))
    w = np.hanning(n)
    return sum(np.abs(np.fft.rfft(m[i * n // 2:i * n // 2 + n] * w)) ** 2 for i in range(k)) / k, np.fft.rfftfreq(n, 1 / sr)


def sound(x, sr):
    import pyloudnorm
    from scipy.signal import resample_poly, butter, sosfilt
    r = dict(sec=len(x) / sr, lufs=pyloudnorm.Meter(sr).integrated_loudness(x))
    st = short(x, sr)
    r["swing"] = np.percentile(st, 95) - np.percentile(st, 10)       # how far it breathes
    r["tp"] = 20 * np.log10(max(np.abs(resample_poly(x[i:i + sr * 10], 4, 1, axis=0)).max() for i in range(0, len(x), sr * 10)) + 1e-9)
    r["plr"] = r["tp"] - r["lufs"]                                   # punch left after limiting
    m = x.mean(1)
    S, f = spectrum(m, sr)
    for n, a, b in BANDS: r[n] = 10 * np.log10(S[(f >= a) & (f < b)].sum() / S.sum() + 1e-9)
    lo = sosfilt(butter(4, 120, "low", fs=sr, output="sos"), x, axis=0)
    r["lowmono"] = np.corrcoef(lo[:, 0], lo[:, 1])[0, 1]
    r["mono"] = 10 * np.log10((m ** 2).mean() / ((x ** 2).mean() + 1e-12) + 1e-12)   # lost when played in mono
    # attacks: how much each 10 ms rises above the 60 ms before it, at its hardest
    e = 10 * np.log10(np.convolve((x ** 2).mean(1), np.ones(sr // 100) / (sr // 100), "same")[::sr // 100] + 1e-9)
    rise = np.maximum(e[6:] - np.maximum.reduce([e[k:len(e) - 6 + k] for k in range(4)]), 0)
    pk = [i for i in range(1, len(rise) - 1) if rise[i] > 3 and rise[i] >= rise[i - 1] and rise[i] > rise[i + 1]]
    r["hits"] = len(pk) / r["sec"]; r["punch"] = np.mean(sorted(rise[pk])[-max(1, len(pk) // 4):]) if pk else 0
    # the seam: a click, a drop in level, a change of colour
    d = np.abs(np.diff(np.concatenate([x[-4000:], x[:4000]]), axis=0)).max(1)
    r["click"] = d[3999] / (np.percentile(d, 99.5) + 1e-9)
    r["gap"] = 10 * np.log10((x[:sr // 2] ** 2).mean() + 1e-12) - 10 * np.log10((x[-sr // 2:] ** 2).mean() + 1e-12)
    return r


KEYS = "sec lufs swing tp plr sub bass mud body bite edge air lowmono mono hits punch click gap".split()


def row(n, r): print("%-18s" % n[:18] + " ".join("%7.2f" % r[k] if k in ("lowmono", "click") else "%7.1f" % r[k] for k in KEYS))


def head(): print("%-18s" % "" + " ".join("%7s" % k for k in KEYS))


def arc(x, sr, hop=4.0):
    st = short(x, sr, hop, hop)
    print("  sec    LUFS                                brightness")
    for i, v in enumerate(st):
        seg = x[int(i * hop * sr):int((i + 1) * hop * sr)].mean(1)
        if len(seg) < 9000: continue
        S, f = spectrum(seg, sr)
        ok = f > 40
        print("  %4d  %6.1f  %-32s %5d Hz" % (i * hop, v, "#" * int(max(0, min(32, (v + 34) * 1.6))), np.exp((np.log(f[ok]) * S[ok] ** .5).sum() / (S[ok] ** .5).sum())))


def measure(p): return sound(*load(p))


def main(a):
    if len(a) < 2: return print(__doc__)
    if a[0] == "score":
        for n in a[1:]: score_report(n)
        return
    if a[0] == "layers":
        xs = [load(p) for p in a[1:]]
        head()
        if len({len(x) for x, _ in xs}) > 1: print("LAYERS DIFFER IN LENGTH:", [len(x) for x, _ in xs])
        n = min(len(x) for x, _ in xs)
        for k in range(len(xs)): row("1 to %d together" % (k + 1), sound(sum(x[:n] for x, _ in xs[:k + 1]), xs[0][1]))
        return
    head()
    with Pool(min(3, len(a) - 1)) as pool:
        for p, r in zip(a[1:], pool.imap(measure, a[1:])):
            row(os.path.basename(p), r)
            if a[0] == "arc": arc(*load(p))


if __name__ == "__main__":
    main(sys.argv[1:])
