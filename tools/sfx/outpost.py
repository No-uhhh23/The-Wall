"""Builds audio/sfx/outpost/*.ogg: what the outpost sounds like from day to day.

    pip install numpy scipy soundfile
    python tools/sfx/outpost.py <folder with <freesound id>.wav> <repo folder>

The recordings are clips of FSD50K (huggingface.co/datasets/Fhrozen/FSD50k), all
CC0; see audio/sfx/outpost/CREDITS.md. Loops join their own start without a seam.
How loud things are in the game is decided in scripts/outpost/outpost_sound.gd.
"""
import os, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt, fftconvolve, resample_poly

SR = 44100
SRC, OUT = sys.argv[1], os.path.join(sys.argv[2], "audio/sfx/outpost")
rng = np.random.default_rng(79)


def load(i, a=0., b=None):
    x, sr = sf.read(f"{SRC}/{i}.wav")
    x = x if x.ndim == 1 else x.mean(1)
    x = x if sr == SR else resample_poly(x, SR, sr)
    return x[int(a * SR):int(b * SR) if b else None].copy()


def band(x, lo=None, hi=None, n=2):
    for f, k in ((lo, "high"), (hi, "low")):
        if f: x = sosfiltfilt(butter(n, f, k, fs=SR, output="sos"), x)
    return x


def ring(x, fade=2.):
    """x over and over: its end runs into its start under a slow crossfade of equal power."""
    f = int(fade * SR); w = np.sin(np.linspace(0, np.pi / 2, f)); out = x[:-f].copy()
    out[:f] = x[:f] * w + x[-f:] * w[::-1]
    return out


def calm(x, most=2.2, secs=.12):
    """Nobody in a crowd may stand out: whatever rises over the rest is held down."""
    n = int(secs * SR); e = np.sqrt(np.convolve(x ** 2, np.hanning(n) / np.hanning(n).sum(), "same")); mid = np.median(e)
    return x * np.minimum(1., (most * mid / (e + 1e-9)) ** .75)


def even(x, db=-26., peak=.8):
    x = x * 10 ** (db / 20) / np.sqrt(np.mean(x ** 2) + 1e-12); m = abs(x).max()
    return np.tanh(x / peak) * peak if m > peak else x


def top(x, peak=.7): return x * peak / abs(x).max()


def loudness(x, secs=.4):
    """How loud the ear finds the start of x, dB (A-weighted)."""
    x = x[:int(secs * SR)]; p = abs(np.fft.rfft(x)) ** 2 / len(x) ** 2 * 2; f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1.) ** 2
    a = 12194. ** 2 * f ** 2 / ((f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194. ** 2))
    return 10 * np.log10((p * a ** 2).sum() + 1e-12) + 2.


def as_loud(x, db, peak=.85):
    """x as loud to the ear as the others of its kind; only its first edge is rounded off."""
    for _ in range(4): x = np.tanh(x * 10 ** ((db - loudness(x)) / 20) / peak) * peak
    return x


def hall(x, secs, dark=2500, wet=.3):
    t = np.arange(int(secs * SR)) / SR; ir = band(rng.normal(size=len(t)) * np.exp(-t * 6.9 / secs), 120, dark); ir /= np.sqrt((ir ** 2).sum())
    w = fftconvolve(x, ir); out = wet * w; out[:len(x)] += x; return out


def save(name, x, q=.45):
    os.makedirs(OUT, exist_ok=True); sf.write(f"{OUT}/{name}.ogg", np.clip(x, -1, 1).astype(np.float32), SR, format="OGG", subtype="VORBIS", compression_level=1 - q)
    print(name, "%.1f s, %.0f kB, peak %.2f" % (len(x) / SR, os.path.getsize(f"{OUT}/{name}.ogg") / 1e3, abs(x).max()))


def onsets(x, over=12., gap=.25, down=26.):
    h = SR // 200; e = 10 * np.log10(np.convolve(x ** 2, np.ones(h * 2) / h / 2, "same")[::h] + 1e-12); out = []
    for i in range(4, len(e)):
        if e[i] - e[i - 4] > over and e[i] > e.max() - down and (not out or i * h - out[-1] > gap * SR): out.append(i * h)
    return out


def cut(x, at, secs, before=.006):
    """One sound out of a take, starting at its first edge, faded out at the end."""
    a = max(at - int(.05 * SR), 0); y = abs(x[a:at + int(.05 * SR)]); a += int(np.argmax(y > y.max() * .12)) - int(before * SR); a = max(a, 0)
    y = x[a:a + int(secs * SR)].copy(); k = int(.004 * SR); y[:k] *= np.linspace(0, 1, k); n = int(len(y) * .45); y[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    return y


def bell():
    """One stroke of the church bell. Its street is left out: only the bell's own tones are
    kept, as strong as they are on the tape, and each dies away for as long as a great bell
    rings. A fifth lower: this one hangs in a cathedral."""
    x = load(426217); at = [int(t * SR) for t in (4.84, 8.03, 14.41)]; secs = 9.; n = int(secs * SR); t = np.arange(n) / SR
    out = np.zeros(n)
    for f, long in ((166.8, 12.), (333.4, 9.), (399., 7.), (515.5, 5.), (668.5, 5.), (849., 3.), (1000.5, 3.4), (1384.8, 2.), (1805., 1.5), (2230., 1.), (2690., .8)):
        a = []
        for p in at:
            y = x[p:p + int(2.4 * SR)]; k = np.arange(len(y)) / SR; w = np.exp(-k * 6.9 / long) * np.hanning(2 * len(y))[len(y):]
            a.append(abs((y * np.exp(-2j * np.pi * f * k) * w).sum()) / w.sum())
        amp = np.mean(a) * (2.2 if f < 350 else 1.)      # the tape has little bottom
        for d, g in ((-.35, .5), (.35, .5)): out += amp * g * np.sin(2 * np.pi * (f + d) * t + rng.random() * 6.28) * np.exp(-t * 6.9 / long)   # a cast bell beats against itself
    hit = band(x[at[0] - int(.004 * SR):at[0] + int(.25 * SR)], 500, 6000); k = np.arange(len(hit)) / SR; hit *= np.exp(-k * 22)
    out *= np.minimum(t * 400, 1); out /= abs(out).max(); out[:len(hit)] += .55 * hit / abs(hit).max()
    out = resample_poly(out, 3, 2); out = hall(out, 3.2, 2600, .16)[:int(11.5 * SR)]
    return out * np.cos(np.linspace(0, np.pi / 2, len(out))) ** .8


def saw(beat=.42, strokes=11):
    """Runs of saw strokes, one every `beat` s to the sample, so that an arm can keep time with them (street_work.gd)."""
    x = band(load(413155), 180, 11000); h = SR // 100; e = np.convolve(band(x, 800, 6000) ** 2, np.hanning(int(.09 * SR)), "same")[::h]
    low = [i for i in range(8, len(e) - 8) if e[i] == e[i - 8:i + 9].min()]; parts = []
    for i in low[:-1]:                                # from one turn of the blade to the next
        j = min((k for k in low if k > i), default=None); d = (j - i) / 100
        if .32 < d < .52: parts.append(x[i * h:j * h])
    parts = [p for p in parts if .5 < p.std() / np.median([q.std() for q in parts]) < 1.7]; print("saw strokes", len(parts)); n = int(beat * SR); f = int(.03 * SR); runs = []
    for r in range(3):
        out = np.zeros(int((strokes + .3) * beat * SR))
        for k in range(strokes):
            p = parts[(r * strokes + k) % len(parts)]; p = resample_poly(p, n + f, len(p)) if len(p) != n + f else p; p = p[:n + f].copy(); w = np.linspace(0, 1, f); p[:f] *= w; p[-f:] *= w[::-1]
            g = .6 if k == 0 else 1.; out[k * n:k * n + len(p)] += p * g
        runs.append(out)
    return runs


def main():
    # two crowds over each other, one a little deeper or higher: fuller, steadier, and no word stands out
    big = band(load(260123), 170, 5200); some = band(load(260122), 170, 5200)
    def crowd(a, b, step, by=.7):
        a = ring(calm(a)); b = ring(calm(resample_poly(b, step, 20))); b = np.resize(b, len(a) + 2 * SR); a = np.r_[a, a[:2 * SR]]
        return a / a.std() + by * b / b.std()
    save("market_0", even(ring(calm(crowd(big, some, 21))))); save("market_1", even(ring(calm(crowd(some, big, 19, 1.)))))
    room = ring(calm(crowd(big, np.roll(big, 9 * SR), 18, .9))); room = hall(np.r_[room, room, room], .5, 3000, .3)[len(room):2 * len(room) + 2 * SR]
    save("room", even(ring(room)))
    save("room_wall", even(ring(band(band(room, None, 420, 3), 90, 700)), -26.))     # the same talk, on the other side of a wall
    x = load(434339); hits = onsets(x); print("anvil", [round(h / SR, 2) for h in hits]); n = 0
    for h in hits:
        y = cut(x, h, 1.3)
        if abs(y).max() > .35 * abs(x).max() and n < 6: save("anvil_%d" % n, as_loud(band(y, 180, 9000), -27.)); n += 1
    for n, run in enumerate(saw()): save("saw_%d" % n, even(run, -24.))
    save("cathedral_bell", top(bell(), .75))


main()
