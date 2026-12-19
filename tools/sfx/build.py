"""Builds the game's combat sound takes from the downloaded CC0 / OGA-BY packs.

python -I build.py <download dir> <output dir>
Writes <event>_<n>.wav (mono, 16-bit, 44.1 kHz) for each CombatSounds event.
"""
import glob, os, sys
import numpy as np
import soundfile as sf
from scipy.signal import resample_poly, butter, sosfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import slice as sl

SR = sl.SR
DL, OUT = sys.argv[1], sys.argv[2]
OUT_SR = 44100
rng = np.random.default_rng(20261217)
os.makedirs(OUT, exist_ok=True)
report = []


def P(*parts):
    return os.path.join(DL, *parts)


def load(path):
    if path.lower().endswith(".wav"):
        try:
            return sl.load(path)
        except Exception:
            pass
    x, sr = sf.read(path, always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        from math import gcd
        g = gcd(sr, SR)
        x = resample_poly(x, SR // g, sr // g)
    return x


def trim(x, db=-50.0, pre=0.003):
    e = sl.env(x, 0.004)
    pk = e.max() + 1e-12
    idx = np.where(e > pk * 10 ** (db / 20))[0]
    if len(idx) == 0:
        return x
    a = max(0, idx[0] - int(pre * SR))
    return x[a: idx[-1] + 1]


def norm(x, db=0.0):
    return x / (np.abs(x).max() + 1e-12) * 10 ** (db / 20)


def fit(x, sec):
    n = int(sec * SR)
    x = x[:n].copy()
    f = min(len(x) // 3, int(0.04 * SR))
    if f > 0:
        x[-f:] *= np.linspace(1, 0, f) ** 2
    return x


def mix(*layers):
    """layers: (signal, gain_db, offset_sec)"""
    n = max(int(o * SR) + len(s) for s, g, o in layers)
    out = np.zeros(n)
    for s, g, o in layers:
        a = int(o * SR)
        out[a:a + len(s)] += norm(s) * 10 ** (g / 20)
    return out


def pitch(x, factor):
    """Resample to shift pitch (and length) by factor (>1 higher)."""
    up, down = 100, int(round(100 * factor))
    return resample_poly(x, up, down)


def hp(x, hz):
    return sosfilt(butter(2, hz, "hp", fs=SR, output="sos"), x)


def lp(x, hz):
    return sosfilt(butter(2, hz, "lp", fs=SR, output="sos"), x)


def sub(freq=70.0, sec=0.16, drop=2.0):
    """A low body thump: sine sweeping down from freq*drop, fast decay."""
    t = np.arange(int(sec * SR)) / SR
    f = freq * (1 + (drop - 1) * np.exp(-t * 35))
    ph = np.cumsum(2 * np.pi * f / SR)
    env = np.exp(-t / (sec * 0.3)) * np.minimum(1, t * 2000)
    return np.tanh(np.sin(ph) * env * 1.6)


def sat(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def slices(path, n, min_dur=0.05, max_dur=2.0, thresh_db=-38.0, loudest=True, tail=0.0):
    x = load(path)
    ts = sl.takes(x, thresh_db=thresh_db)
    cands = []
    for a, b in ts:
        d = (b - a) / SR
        if min_dur <= d <= max_dur:
            seg = x[a: min(len(x), b + int(tail * SR))]
            cands.append((np.abs(seg).max(), seg))
    if loudest:
        cands.sort(key=lambda c: -c[0])
    return [trim(c[1]) for c in cands[:n]]


def files(pattern):
    return sorted(glob.glob(P(*pattern.split("/"))))


def write(event, takes, gain_db=-1.0):
    for f in glob.glob(os.path.join(OUT, event + "_*.wav")):
        os.remove(f)
    for i, x in enumerate(takes, 1):
        x = sat(norm(x, 0), 1.2)
        sl.save(os.path.join(OUT, f"{event}_{i}.wav"), x, sr=OUT_SR, norm_db=gain_db)
    lens = [len(x) / SR for x in takes]
    report.append(f"{event:16s} {len(takes)} takes, {min(lens):.2f}-{max(lens):.2f}s")


def pick(lst, k):
    return [lst[i % len(lst)] for i in range(k)]


# --- sources ----------------------------------------------------------------------
flesh_sword = [load(f) for f in files("fleshy/sword-*.wav")]
flesh_pierce = [load(f) for f in files("fleshy/piercing-*.wav")]
flesh_hammer = [load(f) for f in files("fleshy/hammer-*.wav")]
flesh_punch = [load(f) for f in files("fleshy/punch*.wav")]
punches = [trim(load(f)) for f in files("hits/hits/hit*.flac")]
punch_short = [fit(p, 0.35) for p in punches]
swooshes = [trim(load(f)) for f in files("swoosh/swosh-*.flac")]

blade_blade = []
for f in ["wow1/Sabre Norse Sword Blade on Blade.wav", "wow1/Norse Sword Katana Blade on Blade.wav",
          "wow1/Axe Norse Sword Blade on Blade.wav", "wow2/Spear Norse Sword Blade on Blade.wav",
          "wow1/Sabre Katana Blade on Blade.wav", "wow2/Seax Norse Sword Blade on Blade.wav"]:
    if os.path.exists(P(f)):
        blade_blade += slices(P(f), 3, min_dur=0.12, max_dur=1.2, tail=0.35)
haft = []
for f in ["wow1/Axe Norse Sword Haft on Blade.wav", "wow2/Spear Norse Sword Haft on Blade.wav",
          "wow1/Axe Spear Haft on Haft.wav", "wow2/Spear Spear Haft on Haft.wav"]:
    if os.path.exists(P(f)):
        haft += slices(P(f), 3, min_dur=0.08, max_dur=1.2, tail=0.2)
mace = []
for f in ["wow1/Mace Norse Sword Blade.wav", "wow1/Mace Sabre Blade.wav", "wow1/Mace Spear Haft.wav"]:
    if os.path.exists(P(f)):
        mace += slices(P(f), 3, min_dur=0.08, max_dur=1.2, tail=0.3)

# --- swings -----------------------------------------------------------------------
light = [s for s in swooshes if 0.18 <= len(s) / SR <= 0.45]
light.sort(key=lambda s: -np.abs(s).max())
sabre = slices(P("tex2/Sabre Swing.wav"), 4, min_dur=0.15, max_dur=0.6, thresh_db=-45)
dagger = slices(P("tex2/Dagger Swing.wav"), 3, min_dur=0.12, max_dur=0.6, thresh_db=-45)
write("swing_light", [hp(s, 180) for s in (sabre + dagger + light[:4])][:9])

heavy = [pitch(s, 0.88) for s in slices(P("tex2/Axe Swing.wav"), 6, min_dur=0.15, max_dur=1.0, thresh_db=-30)]
heavy += [pitch(s, 0.78) for s in slices(P("tex1/Katana Swing.wav"), 3, min_dur=0.15, max_dur=0.6, thresh_db=-45)]
write("swing_heavy", [fit(hp(s, 60), 0.8) for s in heavy][:8])

feint = [fit(pitch(s, 1.15), 0.3) for s in light[4:8]]
write("feint", feint, gain_db=-6)
dodge = [s for s in swooshes if 0.4 <= len(s) / SR <= 0.95]
write("perfect_dodge", [fit(mix((s, 0, 0), (pitch(s, 1.5), -8, 0.03)), 0.8) for s in dodge[:4]])

# --- body hits (the satisfying part) ---------------------------------------------
# Each hit = recorded flesh layer + a meaty punch body + a sub thump for weight.
slash = []
for i in range(8):
    f = flesh_sword[i % len(flesh_sword)]
    pu = punch_short[(i * 5 + 3) % len(punch_short)]
    slash.append(fit(mix((f, 0, 0), (lp(pu, 2500), -5, 0.0), (sub(75 + 6 * (i % 3), 0.18), -4, 0.0)), 0.55))
write("hit_slash", slash)

pierce = []
for i in range(8):
    f = flesh_pierce[i % len(flesh_pierce)]
    pu = punch_short[(i * 7 + 1) % len(punch_short)]
    pierce.append(fit(mix((f, 0, 0), (lp(pu, 2200), -6, 0.005), (sub(85 + 5 * (i % 3), 0.14), -4, 0.0)), 0.5))
write("hit_pierce", pierce)

blunt = []
for i in range(8):
    f = flesh_hammer[i % len(flesh_hammer)]
    pu = punch_short[(i * 3 + 2) % len(punch_short)]
    blunt.append(fit(mix((f, -2, 0), (pu, 0, 0.0), (sub(58 + 4 * (i % 3), 0.24, 2.5), -2, 0.0)), 0.6))
write("hit_blunt", blunt)

crit = []
for i in range(6):
    f = flesh_sword[i % len(flesh_sword)]
    h = flesh_hammer[(i + 1) % len(flesh_hammer)]
    pu = punches[(i * 4 + 6) % len(punches)]
    crit.append(fit(mix((f, 0, 0), (h, -3, 0.0), (pu, -2, 0.0), (sub(52, 0.32, 3.0), 0, 0.0),
                        (hp(blade_blade[i % len(blade_blade)], 1500), -14, 0.0)), 0.8))
write("hit_crit", crit)

# --- magic ------------------------------------------------------------------------
spells = [trim(load(f)) for f in files("rpg80/spell_0*.ogg")]
fire = [trim(load(f)) for f in files("rpg80/spell_fire_*.ogg")]
magic1 = trim(load(P("rpg/RPG Sound Pack/battle/magic1.wav")))
hm = []
for i in range(6):
    s = spells[i % len(spells)] if i < 3 else fire[i % len(fire)]
    hm.append(fit(mix((pitch(s, 1.0 + 0.08 * (i % 3)), 0, 0), (flesh_punch[i % len(flesh_punch)], -7, 0),
                      (sub(80, 0.16), -5, 0)), 0.9))
write("hit_magic", hm)
write("spell_hit", [fit(mix((f, 0, 0), (sub(65, 0.25), -4, 0)), 1.1) for f in fire[:6]])
write("cast", [fit(pitch(s, r), 0.7) for s in spells for r in (1.0, 1.12)] + [fit(magic1, 0.8)])
write("cast_heavy", [fit(mix((pitch(f, 0.85), 0, 0), (pitch(magic1, 0.8), -6, 0)), 1.4) for f in fire[:5]])
write("nova", [fit(mix((pitch(f, 0.7), 0, 0.02), (sub(45, 0.5, 3.0), 0, 0), (punches[(i * 9) % len(punches)], -6, 0)), 1.4)
               for i, f in enumerate(fire[:5])])

# --- blocks, parries --------------------------------------------------------------
write("block_metal", [fit(b, 0.7) for b in blade_blade[:9]])
write("block_wood", [fit(mix((h, 0, 0), (sub(140, 0.08), -10, 0)), 0.5) for h in haft[:8]])
par = sorted(blade_blade, key=lambda b: -len(b))[:5]
write("parry", [fit(mix((p, 0, 0), (pitch(p, 1.5), -9, 0.0), (hp(punch_short[i], 800), -14, 0)), 1.1) for i, p in enumerate(par)])
write("guard_break", [fit(mix((m, 0, 0), (punches[(i * 11 + 4) % len(punches)], -2, 0.0), (sub(48, 0.35, 3.0), -1, 0.0)), 0.9)
                      for i, m in enumerate(mace[:5])])
write("exposed", [fit(mix((pitch(m, 0.9), 0, 0), (sub(55, 0.3), -4, 0)), 0.9) for m in mace[2:6]])
write("riposte", [fit(mix((b, -3, 0), (flesh_sword[i % 4], 0, 0.06), (punches[(i * 6 + 2) % len(punches)], -3, 0.06),
                          (sub(50, 0.34, 3.0), 0, 0.06)), 0.9) for i, b in enumerate(blade_blade[3:8])])

# --- bows, crossbows --------------------------------------------------------------
rel = slices(P("tex1/English Longbow Shoot.wav"), 4, min_dur=0.15, max_dur=1.3)
rel += slices(P("tex1/Scythian Recurve Shoot.wav"), 3, min_dur=0.25, max_dur=0.5)
write("bow_release", [fit(r, 0.6) for r in rel])
draw = load(P("tex1/English Longbow Draw.wav"))
dts = sl.takes(draw, thresh_db=-10, min_gap=0.12)
dtakes = [trim(draw[max(0, a - int(0.25 * SR)):b]) for a, b in dts if 0.6 < (b - a) / SR < 2.0]
if not dtakes:
    seg = int(0.9 * SR)
    dtakes = [draw[i * seg * 3: i * seg * 3 + seg] for i in range(4)]
write("bow_draw", [fit(d, 1.0) for d in dtakes[:4]], gain_db=-3)
write("crossbow_fire", [fit(mix((c, 0, 0), (sub(120, 0.08), -8, 0)), 0.5)
                        for c in slices(P("tex1/Crossbow Shoot.wav"), 6, min_dur=0.05, max_dur=0.6, tail=0.15)])
rl = slices(P("tex1/Crossbow Set Nut Against Sear.wav"), 2, min_dur=0.3, max_dur=1.5)
rl += slices(P("tex1/Crossbow Place Bolt.wav"), 2, min_dur=0.3, max_dur=1.2)
write("crossbow_reload", [fit(r, 1.0) for r in rl], gain_db=-3)
woods = [trim(load(f)) for f in files("rpg80/wood_0*.ogg")]
write("arrow_stick", [fit(mix((w, 0, 0), (flesh_pierce[i % 4], -12, 0), (sub(110, 0.07), -8, 0)), 0.4)
                      for i, w in enumerate(woods)])
passby = slices(P("tex1/Scythian Recurve Arrow Passby.wav"), 3, min_dur=0.1, max_dur=1.2, thresh_db=-35)
passby += slices(P("tex1/Crossbow Bolt Passby.wav"), 2, min_dur=0.1, max_dur=1.2, thresh_db=-35)
write("arrow_whiz", [fit(p, 0.8) for p in passby], gain_db=-2)

# --- sheath -----------------------------------------------------------------------
dr = slices(P("tex2/Sabre Draw Fast.wav"), 3, min_dur=0.3, max_dur=0.8)
dr += slices(P("tex2/Katana Draw Fast.wav"), 2, min_dur=0.3, max_dur=0.8)
write("draw", [fit(d, 0.8) for d in dr], gain_db=-3)
sh = slices(P("tex2/Sabre Sheath Fast.wav"), 3, min_dur=0.3, max_dur=1.0)
sh += slices(P("tex2/Dagger Sheath Fast.wav"), 2, min_dur=0.25, max_dur=1.0)
write("sheathe", [fit(s, 0.9) for s in sh], gain_db=-3)

# --- player feedback (non-positional) -------------------------------------------
# kill_confirm: a heavy, final low hit under the regular hit when your blow kills.
write("kill_confirm", [fit(mix((sub(42, 0.55, 3.5), 0, 0), (lp(punches[(i * 13 + 5) % len(punches)], 1800), -3, 0),
                               (lp(pitch(dodge[i % len(dodge)], 0.6), 1200), -12, 0.02)), 0.9) for i in range(4)])

print("\n".join(report))
