"""Builds audio/foley/steps/*.ogg (and the wading steps in audio/water/) from recordings.

    pip install numpy scipy soundfile      (ffmpeg on the path)
    python tools/sfx/steps/build.py <source folder> <repo folder> [surface ...]

<source folder>/fsd/<freesound id>.wav are the clips of FSD50K named below
(huggingface.co/datasets/Fhrozen/FSD50k, clips/dev or clips/eval), and
<source folder>/<OpenGameArt page slug>/ the unpacked packs. Credits and
licences: audio/foley/steps/CREDITS.md.

Every footfall is found in its recording, lifted out, cleaned of the
recording's own hiss, and brought to the same loudness to the ear as all the
others: how loud a surface is in the game is decided only in
scripts/polish/foley.gd (GROUND). The most typical footfalls are kept, so no
take sticks out.
"""
import glob, os, subprocess, sys, zlib
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt, stft, istft, fftconvolve

SR = 44100
SRC, REPO = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3:]
LOUD = -24.0        # A-weighted level of the loudest 50 ms, dBFS
PEAK = 0.7

OGA_GRASS = "nature-sounds-pack/Nature Sounds Pack/Footstep/FootstepGrass0%d.wav"
STONE = "fantozzis-footsteps-grasssand-stone/Fantozzi-footsteps/flac/Fantozzi-Stone%s.flac"
SAND = "fantozzis-footsteps-grasssand-stone/Fantozzi-footsteps/flac/Fantozzi-Sand%s.flac"
BONES = "bones-rattle/%d.ogg"

# surface: takes, longest take (s), low cut Hz, high cut Hz, recordings.
# "@" in front: the file is one footfall already.
SURFACES = {
    "grass":  [8, .42, 90, 11000, ["fsd/413036.wav"] + ["@" + OGA_GRASS % n for n in (1, 2, 3, 8, 9)]],
    "straw":  [7, .42, 110, 12000, ["fsd/370931.wav", "fsd/319206.wav"]],
    "dirt":   [6, .40, 70, 6500, ["fsd/353799.wav"]],
    "leaves": [8, .48, 110, 13000, ["fsd/207125.wav"]],
    "forest": [8, .45, 80, 13000, ["fsd/264470.wav"]],
    "gravel": [8, .42, 100, 12000, ["fsd/398778.wav"]],
    "cobble": [6, .33, 80, 9000, ["@" + STONE % n for n in ("L1", "L2", "L3", "R1", "R2", "R3")]],
    "stone":  [8, .32, 70, 8000, ["fsd/403167.wav"]],
    "rock":   [8, .34, 80, 9000, ["fsd/166295.wav", "fsd/166306.wav"]],
    "wood":   [8, .34, 60, 8000, ["fsd/405112.wav"]],
    "bridge": [8, .42, 55, 8000, ["fsd/152785.wav"]],
    "carpet": [8, .30, 60, 5000, ["fsd/234855.wav"]],
    "snow":   [8, .48, 80, 11000, ["fsd/215137.wav"]],
    "ice":    [8, .40, 100, 12000, ["fsd/379019.wav"]],
    "sand":   [6, .36, 90, 8000, ["@" + SAND % n for n in ("L1", "L2", "L3", "R1", "R2", "R3")]],
    "mud":    [8, .50, 80, 9000, ["fsd/30934.wav", "fsd/85604.wav"]],
    "ash":    [8, .42, 70, 3200, ["fsd/187381.wav"]],
    "glass":  [8, .34, 200, 13000, ["fsd/336622.wav"]],
    "bone":   [8, .25, 120, 9000, ["@" + BONES % n for n in range(10)]],
    "metal":  [5, .40, 70, 8000, ["@fsd/421134.wav", "@fsd/421147.wav", "fsd/50724.wav"]],
    "water":  [6, .55, 90, 11000, ["@fsd/204014.wav", "@fsd/204013.wav", "@fsd/204018.wav", "@fsd/204017.wav", "@fsd/270423.wav", "fsd/249911.wav"]],
    "wade":   [6, .85, 80, 5500, ["fsd/256316.wav"]],
}
# Laid under a surface: (other surface, dB). Crushed crystal still has a floor under it.
UNDER = {"glass": ("stone", -5.0), "bone": ("dirt", -4.0), "rock": ("cobble", -9.0)}
OUT_NAME = {"water": "audio/water/step_%d.ogg", "wade": "audio/water/wade_%d.ogg"}


def load(path):
    hit = sorted(glob.glob(os.path.join(glob.escape(SRC), glob.escape(path))))
    if not hit:
        raise SystemExit("missing recording: " + path)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", hit[0], "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def band(x, lo, hi):
    x = np.concatenate([np.zeros(2000), x, np.zeros(2000)])
    x = sosfiltfilt(butter(2, lo, "high", fs=SR, output="sos"), x)
    x = sosfiltfilt(butter(2, hi, "low", fs=SR, output="sos"), x)
    return x[2000:-2000]


def ear(x):
    """x as the ear weighs it (A curve)."""
    n = len(x) + 4096
    f2 = np.fft.rfftfreq(n, 1 / SR) ** 2
    a = 12194 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2))
    return np.fft.irfft(np.fft.rfft(x, n) * a * 1.2589, n)[:len(x)]


def level(x, win=.05):
    n = int(win * SR)
    p = np.convolve(ear(x) ** 2, np.ones(n) / n)
    return 10 * np.log10(p.max() + 1e-12)


def env(x, n=221):
    k = len(x) // n
    e = np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1) + 1e-14)
    return 20 * np.log10(np.convolve(e, [.25, .5, .25], "same") + 1e-9), n


def clean(x):
    """Takes the steady hiss of the recording out: what is there in its quiet moments."""
    if len(x) < SR:
        return x
    f, t, Z = stft(x, SR, nperseg=1024, noverlap=768)
    mag = abs(Z)
    noise = np.percentile(mag, 12, axis=1, keepdims=True) * 1.6
    gain = np.clip(1.0 - (noise / (mag + 1e-12)) ** 2, .06, 1.0)
    k = np.ones((3, 3)) / 9.0                       # smooth, or the hiss turns to chirps
    from scipy.ndimage import convolve
    y = istft(Z * convolve(gain, k, mode="nearest"), SR, nperseg=1024, noverlap=768)[1]
    return y[:len(x)]


def footfalls(x, longest):
    apart = .24 if longest < .6 else .5
    db, n = env(x)
    top = np.percentile(db, 98)
    starts, last = [], -999
    for i in range(3, len(db)):
        if db[i] > top - 11 and db[max(0, i - 14):i].min() < db[i] - 7 and i - last > int(apart * SR / n):
            j = i                                    # back to where the foot first touches
            while j > 1 and db[j - 1] < db[j] and i - j < 10:
                j -= 1
            starts.append(j)
            last = i
    out = []
    for q, s in enumerate(starts):
        a = max(0, s * n - int(.004 * SR))
        room = (starts[q + 1] * n - int(.02 * SR) if q + 1 < len(starts) else len(x)) - a
        b = a + min(int(longest * SR), room)
        if b - a > .11 * SR:
            out.append(x[a:b])
    return out


def shape(x, longest):
    """Trims the silence, ends the take softly."""
    db, n = env(x)
    # Starts at the touch, not at the rustle before it: the sound must meet the foot.
    a = max(0, np.argmax(db > db.max() - 9) * n - int(.008 * SR))
    end = np.argmax(db)                              # up to the first real silence
    for i in range(end, len(db)):
        if db[i] > db.max() - 30:
            end = i
        elif i - end > .06 * SR / n:
            break
    b = min(len(x), (end + 1) * n + int(.03 * SR), a + int(longest * SR))
    x = x[a:b].copy()
    i, o = int(.003 * SR), min(int(.09 * SR), len(x) // 2)
    x[:i] *= np.linspace(0, 1, i)
    x[-o:] *= np.cos(np.linspace(0, np.pi / 2, o)) ** 2
    return x


def look(x):
    """What a take is like: brightness, length, how sharp it is."""
    P = abs(np.fft.rfft(x, 65536)) ** 2
    f = np.fft.rfftfreq(65536, 1 / SR)
    c = np.cumsum(P) / P.sum()
    db, n = env(x)
    return [np.log2(f[np.searchsorted(c, .5)] + 50), np.log2(f[np.searchsorted(c, .9)] + 50),
            (db > db.max() - 18).sum() * n / SR * 6, level(x) / 6]


def takes(name):
    want, longest, lo, hi, recs = SURFACES[name]
    got = []
    for r in recs:
        single = r.startswith("@")
        x = band(load(r.lstrip("@")), lo, hi)
        x = clean(x)
        x /= abs(x).max() + 1e-9
        got += [shape(y, longest) for y in ([x] if single else footfalls(x, longest))]
    if len(got) > want:                              # the most typical ones
        L = np.array([look(g) for g in got])
        far = (abs(L - np.median(L, 0)) / (np.median(abs(L - np.median(L, 0)), 0) + .05)).max(1)
        got = [got[i] for i in sorted(np.argsort(far)[:want])]
    return [even(g) for g in got]


def even(x):
    x = x * 10 ** ((LOUD - level(x)) / 20)
    top = abs(x).max()
    if top > PEAK:                                   # round the click off, keep the loudness
        x = np.tanh(x / PEAK) * PEAK
    return x


def main():
    cache = {}
    for name in ONLY or SURFACES:
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        t = takes(name)
        if name in UNDER:
            other, db = UNDER[name]
            low = cache.setdefault(other, takes(other))
            for i, x in enumerate(t):
                y = low[i % len(low)] * 10 ** (db / 20)
                z = np.zeros(max(len(x), len(y)))
                z[:len(x)] += x
                z[:len(y)] += y
                t[i] = even(z)
        out = OUT_NAME.get(name, "audio/foley/steps/" + name + "_%d.ogg")
        for old in glob.glob(os.path.join(REPO, out.replace("%d", "*"))):
            os.remove(old)
        for i, x in enumerate(t):
            p = os.path.join(REPO, out % i)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            sf.write(p + ".wav", x, SR, subtype="PCM_24")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", p + ".wav", "-c:a", "libvorbis", "-q:a", "6", p], check=True)
            os.remove(p + ".wav")
        print("%-7s %d takes, %s s, level %s, peak %s" % (name, len(t), " ".join("%.2f" % (len(x) / SR) for x in t),
              " ".join("%.0f" % level(x) for x in t), " ".join("%.2f" % abs(x).max() for x in t)))


main()
