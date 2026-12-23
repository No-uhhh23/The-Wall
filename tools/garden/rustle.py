"""Cuts the sound of walking through soft plants out of a recording of shrubs (audio/garden/CREDITS.md).
   python3 tools/garden/rustle.py 347557.wav audio/garden        (needs numpy, scipy, ffmpeg)"""
import subprocess, sys, tempfile, os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt

PIECES = 8
LONG = 0.62                      # seconds


def main():
    src, out = sys.argv[1], sys.argv[2]
    sr, a = wavfile.read(src)
    a = a.astype(float)
    a = (a.mean(1) if a.ndim > 1 else a) / 32768.
    a = sosfiltfilt(butter(2, [320, 7200], 'band', fs=sr, output='sos'), a)       # leaves, not thumps; soft, not crisp
    n = int(LONG * sr); hop = int(.02 * sr)
    loud = np.sqrt(np.convolve(a ** 2, np.ones(hop) / hop, 'same'))
    # the liveliest places: loud in the first third, quieter behind
    score = [(loud[i:i + n // 3].mean() / (loud[i + n * 2 // 3:i + n].mean() + 1e-5) * loud[i:i + n].mean() ** .3, i) for i in range(0, len(a) - n, hop)]
    taken = []
    for s, i in sorted(score, reverse=True):
        if all(abs(i - j) > n * .8 for j in taken):
            taken.append(i)
        if len(taken) == PIECES:
            break
    t = np.arange(n) / n
    shape = np.minimum(t / .10, 1.) ** 1.5 * np.minimum((1 - t) / .60, 1.) ** 1.6
    for k, i in enumerate(sorted(taken)):
        c = a[i:i + n] * shape
        c *= 10 ** (-26 / 20) / np.sqrt((c ** 2).mean())                          # all equally loud
        c = np.tanh(c * 1.6) / 1.6
        with tempfile.TemporaryDirectory() as d:
            w = os.path.join(d, 'x.wav')
            wavfile.write(w, sr, (np.clip(c, -1, 1) * 32767).astype(np.int16))
            subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', w, '-ac', '1', '-ar', '44100', '-c:a', 'libvorbis', '-q:a', '4', os.path.join(out, f'rustle_{k}.ogg')], check=True)


main()
