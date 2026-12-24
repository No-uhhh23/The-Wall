"""Builds audio/mobs/*.ogg: monster voices and attack sounds from CC0 recordings.

    pip install numpy scipy soundfile py7zr      (ffmpeg on the path)
    python tools/sfx/mobs/build.py <source folder> audio/mobs [kind ...]
    (everything takes ~3 minutes; several runs with different kinds go side by side)

<source folder>/<OpenGameArt page slug>/ holds each unpacked pack named in
audio/mobs/CREDITS.md. A take is a few recordings layered: each layer is
(recording, speed, dB, start s). Slower = lower and bigger, as a real throat is.
"""
import glob, os, subprocess, sys, zlib
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
SRC, OUT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3:]
_cache = {}


def hoot(notes):
    """An owl, played on nothing but breath and a soft pipe. notes: (start, length, pitch, loudness)"""
    x = np.zeros(int(SR * (max(a + l for a, l, _, _ in notes) + .1))); rng = np.random.default_rng(len(notes))
    for a, l, hz, amp in notes:
        n = int(l * SR); q = np.linspace(0, 1, n); f = hz * (1 + .05 * np.sin(np.pi * q) - .03 * q); ph = 2 * np.pi * np.cumsum(f) / SR
        air = sosfilt(butter(2, [hz * .8, hz * 2.4], "band", fs=SR, output="sos"), rng.normal(size=n)) * .5
        x[int(a * SR):int(a * SR) + n] += amp * np.sin(np.pi * q ** .7) ** 1.3 * (np.sin(ph) + .16 * np.sin(2 * ph) + .07 * np.sin(3 * ph) + air)
    return x


HOOTS = {"synth:hoot0": [(0, .34, 330, .8), (.52, .16, 338, .5), (.74, .60, 322, 1.0)], "synth:hoot1": [(0, .55, 318, 1.0), (.85, .20, 330, .6), (1.12, .70, 312, .9)],
         "synth:hoot2": [(0, .7, 325, .8)]}


def load(path):
    if path in HOOTS and path not in _cache:
        _cache[path] = hoot(HOOTS[path])
    if path not in _cache:
        hit = glob.glob(os.path.join(glob.escape(SRC), path))
        if not hit:
            raise SystemExit("missing recording: " + path)
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", sorted(hit)[0], "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                             capture_output=True, check=True).stdout
        _cache[path] = np.frombuffer(raw, np.float32).astype(np.float64)
    return _cache[path]


def filt(x, kind, hz, order=2):
    return sosfilt(butter(order, hz, kind, fs=SR, output="sos"), x)


# --- the recordings, by name -----------------------------------------------------

def cuts(path, spans):
    return [(path, a, b) for a, b in spans]


def files(pattern, names):
    return [(pattern % n, None, None) for n in names]


GULL = files("solo-seagull-sound-effects/%s.wav", ["Seagull Ambient 1", "Seagull Big Ambient 2", "Seagull Ambient 2", "Seagull Hit 5", "Seaguall Hit 1", "Seagull Ambient 3", "Seagull Ambient 5",
             "Seagull Hit 2", "Seagull Hit 3", "Seagull Big Hit", "Seagull Death 2", "Seagull Death 1", "Seagull Death 4", "Seagull Death 3"])
GORILLA = files("gorilla-sounds/%s.ogg", ["gorilla_roar", "gorilla_snarl_01", "gorilla_snarl_02", "gorilla_snarl_03", "gorilla_grunt"])
PENG = files("penguin-sounds/%s.ogg", ["penguin_01", "penguin_02"])
RAT = cuts("squeaky-rat/montage-sfx-*.ogg", [(0, 1.1), (1.1, 2.3)])
HOOT = files("%s", ["synth:hoot0", "synth:hoot1", "synth:hoot2"])
SNARL_ATK = cuts("monster-snarls/monster-snarl-attack.ogg", [(.08, 1.22), (1.64, 2.8), (3.4, 4.16), (5.18, 5.96), (6.74, 7.7),
                 (8.78, 9.8), (10.58, 11.76), (12.62, 13.86), (14.26, 15.6), (16.5, 17.6)])
SNARL = cuts("monster-snarls/monster-snarl-5.ogg", [(.32, 1.56), (2.02, 3.46), (4.04, 5.66), (6.3, 8.02), (8.9, 10.22),
             (10.96, 12.34), (13.08, 14.38), (15.04, 16.58), (17.04, 18.5)])
SNARL_LONG = cuts("monster-snarls/monsters-snarls-3_0.ogg", [(.3, 1.94), (2.92, 5.14), (6.16, 8.64), (9.48, 11.02), (12.1, 14.88), (15.56, 17.24)])
GROWL_LOW = cuts("monster-snarls/monster-snarls_0.ogg", [(.16, 3.5), (4.96, 8.66), (9.72, 12.64)])
GROWL_MID = cuts("monster-snarls/monster-snarls-2_0.ogg", [(.3, 4.14), (4.6, 6.7)])
TROLL_ROAR = cuts("big-scary-troll-sounds/troll-roars_0.ogg", [(.04, .98), (1.86, 2.9), (3.6, 4.44), (5.36, 6.32), (7.08, 8.7), (9.38, 10.12)])
TROLL_IDLE = cuts("big-scary-troll-sounds/troll-idle-noises_0.ogg", [(.08, 3.52), (3.96, 5.82), (6.92, 8.46), (8.76, 12.26),
                  (14.14, 16.42), (16.82, 18.74), (21.7, 22.52), (22.86, 23.86)])
TROLL_MISC = cuts("big-scary-troll-sounds/scrapped-troll-sounds.ogg", [(.02, 1.26), (1.66, 3.74), (4.12, 5.36), (5.78, 7.68), (8.18, 9.34)])
GHOUL = cuts("hungry-ghoul/hungry-ghoul_0.ogg", [(.12, 1.94), (2.28, 4.38), (5.4, 7.58), (8.46, 10.76), (11.96, 14.08), (15.14, 17.24),
             (18.38, 20.52), (21.82, 22.58), (23.32, 24.22), (24.92, 25.8), (26.5, 27.58), (28.4, 30.32), (32., 34.3)])
VICIOUS = cuts("tiny-vicious-creature/tiny-vicious-creature_0.ogg", [(.16, 2.02), (2.3, 3.18), (3.46, 3.8), (4.04, 4.6), (5.08, 5.24),
               (5.66, 5.84), (6.3, 6.88), (7.28, 7.96), (8.4, 9.)])
MOAN = cuts("zombie-moans/darsycho__zombie-moans_0.ogg", [(.28, 2.76), (3.68, 6.18), (6.66, 8.86), (9.34, 10.16), (10.44, 11.22), (14.82, 15.64)])
GROWL16 = files("16-monster-growls/monster.%d.ogg", range(1, 17))
ZOMBIE = files("zombies-sound-pack/zombies/zombie-%d.wav", range(1, 25))
OGRE1 = files("monster-sound-effects-pack/monster_sfx_pack/monster-%d.wav", range(1, 11))
OGRE2 = files("monster-sound-effects-2/monster_sfx_pack_2/monster-%d.wav", range(1, 18))
RASP = files("monster-sound-pack-volume-1/Monster-Sounds-Volume-2/[Mm]onster-%d.wav", range(1, 19))
BUG = files("80-cc0-crea*-sfx*/bug_%02d.ogg", range(1, 5)) + files("80-cc0-creture-sfx-2/bug_%02d.ogg", range(5, 14))
INSECT = files("insect-sounds/insect%d.ogg", range(6))
BUGSCREAM = files("%s", ["insect-or-alien-scream/insectoralien.flac", "insect-or-alien-scream-short/insectoralienshort_0.flac"])
BAT = files("bat-screeches/ogg/bat_%02d.ogg", [1, 2, 3])
GORILLA = files("gorilla-sounds/ogg/gorilla_%s.ogg", ["roar", "snarl_01", "snarl_02", "snarl_03", "snarl_04"])
BEAR = files("bear-growls/ogg/bear_%02d.ogg", [1, 2])
DOG = files("dog-snarl-grunt-grumble/dog/dog-%s.flac", ["growl", "grumble", "snarl"])
BEAST = files("monster-or-beast-sounds/Monsters or Beasts/%s.wav", ["Beast Growl", "Beast Growl 1", "Beast Growl 2", "Beast Growl 5",
              "Dieing Beast", "Spirit Shout", "Pixie", "Dieing pixie", "Demon Growl"])
SLIME = files("80-cc0-creture-sfx-2/slime_%02d.ogg", range(1, 9))
GOO = files("40-cc0-water-splash-slime-sfx/slime_%02d.ogg", range(1, 17))
SPLAT = files("8-wet-squish-slurp-impacts/impsplat/impactsplat%02d.mp3.flac", range(1, 9))
BURBLE = files("80-cc0-creature-sfx/burble_%02d.ogg", [1, 2])
FROG = files("mutant-frog/mutant_frog-%d.ogg", [1, 2])
DINO = ("small-dino-raspy-calls/small_dino_raspy_calls.mp3", None, None)
DONKEY = ("donkey-bray/donkey_bray_-_starninjas_0.ogg", None, None)
CAMEL = ("camel-groan/ogg/camel_01.ogg", None, None)
YAK = ("yak-imitation/yak_0.ogg", None, None)
VULTURE = ("vulture-imitation/vulture-1_0.ogg", None, None)
PEACOCK = ("peacock-scream/peacockscream.flac", None, None)
CROW = ("crow-caw/crow_caw.wav", None, None)
BOAR = ("boar-0/boar_0.ogg", None, None)
BREATH = ("ghost-breath/ghostbreath.flac", None, None)
DEEP = ("cc0-deep-monster-roar/monster_roar.wav", 0.0, 4.5)
WOLF = ("wolf-monster-sound/wolf_monster_6.mp3", None, None)
HOLLOW = files("undead-moans/undead-%d.ogg", [1, 2, 3, 4])

BFH = "75-cc0-breaking-falling-hit-sfx/"
GLASS_BREAK = files(BFH + "**bfh1_glass_breaking_%02d.ogg", range(1, 7))
GLASS_FALL = files(BFH + "**bfh1_glass_falling_%02d.ogg", range(1, 5))
GLASS_HIT = files(BFH + "**bfh1_glass_hit_%02d.ogg", [1, 2])
ROCK_BREAK = files(BFH + "**bfh1_rock_breaking_%02d.ogg", [1, 2, 3])
ROCK_FALL = files(BFH + "**bfh1_rock_falling_%02d.ogg", range(1, 10))
WOOD_BREAK = files(BFH + "**bfh1_wood_breaking_%02d.ogg", range(1, 5))
WOOD_FALL = files(BFH + "**bfh1_wood_falling_%02d.ogg", [1, 2])
THUD = files(BFH + "**bfh1_hit_%02d.ogg", [2, 7, 6])
METAL_FALL = files(BFH + "**bfh1_metal_falling_%02d.ogg", [1, 2])
ICE = files("ice-breakingshattering/IceShatters/LedasLuzta%s.ogg", ["", "2", "33", "4", "5"])
ICE_SPELL = files("ice-spells/%s.wav", ["ice", "coldsnap"])
STONE_DRAG = files("moving-boulder/%s.ogg", ["move_boulder_0", "boulder_drop_0"])
CAVE_IN = ("cave-in/cave_in_-_starninjas_0.ogg", None, None)
BELL = files("100-cc0-sfx/bell_%02d.ogg", [1, 2, 3])
FLAP = ("dragon-flap-0/dragonflap.wav", .05, 1.3)
AIR = files("100-cc0-sfx-2/sfx100v2_air_%02d.ogg", [1, 2, 3])
SPIT = files("80-cc0-creature-sfx/spit_%02d.ogg", [1, 2, 3])
EAT = files("80-cc0-creature-sfx/eat_%02d.ogg", [1, 3, 4])
CREAK = files("100-cc0-sfx/door_%02d.ogg", [1, 2])
STONES = files("100-cc0-sfx-2/sfx100v2_stones_%02d.ogg", [1, 2, 3])
WOODHIT = files(BFH + "**bfh1_wood_hit_%02d.ogg", [1, 2, 3])


# --- shaping --------------------------------------------------------------------

LIMIT = {"call": 2.0, "strike": .75, "hurt": .55, "death": 2.3, "idle": 1.8}
BIG = {"call": 4.0, "strike": 1.1, "hurt": .8, "death": 4.5, "idle": 3.0}


def layer(rec, speed, db, glide=1.0):
    path, a, b = rec
    x = load(path)
    if a is not None:
        x = x[int(a * SR):int(b * SR)]
    # trim silence
    n = 441
    k = len(x) // n
    e = np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1) + 1e-12)
    on = np.where(e > e.max() * .05)[0]
    x = x[on[0] * n:(on[-1] + 1) * n]
    # speed, sliding to speed * glide by the end
    m = int(len(x) / speed / (0.5 + 0.5 * glide))
    rate = np.linspace(1.0, glide, m)
    pos = np.cumsum(rate)
    pos *= (len(x) - 2) / pos[-1]
    y = np.interp(pos, np.arange(len(x)), x if speed * max(1, glide) <= 1 else filt(x, "low", min(20000, 20000 / speed), 4))
    y = filt(y, "high", 45)
    act = np.sqrt(np.mean(y ** 2)) + 1e-9
    return y / act * 10 ** (db / 20)


def fade(x, a, b):
    a, b = max(int(a * SR), 1), max(int(b * SR), 1)
    x = x.copy()
    a, b = min(a, len(x)), min(b, len(x))
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b) ** 1.5
    return x


def mix(layers, limit, glide=1.0, space=0.0, low=None, seed=0):
    parts = []
    for l in layers:
        rec, speed, db = l[:3]
        at = l[3] if len(l) > 3 else 0.0
        parts.append((int(at * SR), layer(rec, speed, db, glide)))
    n = min(max(o + len(p) for o, p in parts), int(limit * SR))
    y = np.zeros(n)
    for o, p in parts:
        p = p[:max(n - o, 0)]
        y[o:o + len(p)] += fade(p, .004, min(.12, len(p) / SR * .3))
    if low:
        y = filt(y, "low", low)
    y = fade(y, .003, min(.35, n / SR * .35))
    if space > 0:      # big creatures ring in the open air around them
        rng = np.random.default_rng(seed)
        t = np.arange(int(1.3 * SR)) / SR
        ir = filt(rng.standard_normal(len(t)) * np.exp(-t * 4.5), "low", 1800)
        ir[:int(.03 * SR)] = 0
        ir /= np.sqrt((ir ** 2).sum())
        y = np.concatenate([y, np.zeros(int(.9 * SR))])
        y = y + fftconvolve(y, ir)[:len(y)] * space
        y = fade(y, .002, .5)
    return y


def finish(y, name, rms=-18.0):
    """Every file ends equally loud (loudest 0.3 s at `rms`), so the game's own
    levels decide the mix. Peaks are rounded off, never clipped."""
    y = filt(y, "high", 40)
    w = min(int(.3 * SR), len(y))
    e = np.sqrt(np.convolve(y ** 2, np.ones(w) / w, "valid").max())
    y = y * 10 ** (rms / 20) / e
    knee = .4
    over = np.abs(y) > knee
    y[over] = np.sign(y[over]) * (knee + (0.72 - knee) * np.tanh((np.abs(y[over]) - knee) / (0.72 - knee)))
    p = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1",
                    "-c:a", "libvorbis", "-q:a", "4", p], input=y.astype(np.float32).tobytes(), check=True)


# --- voices ---------------------------------------------------------------------
# act -> takes; a take = layers (recording, speed, dB[, start])

def V(big=False, space=0.0, low=None, death_glide=.8, **acts):
    return {"big": big, "space": space, "low": low, "glide": death_glide, "acts": acts}


def each(recs, speed, *more):
    """One take per recording, with quiet extra layers taken in turn."""
    return [[(r, speed, 0)] + [(pool[i % len(pool)], s, db) + tuple(at) for pool, s, db, *at in more] for i, r in enumerate(recs)]


VOICES = {
    # wolves, hounds, stalkers: dog-family snarls
    "beast": V(call=each([SNARL[1], SNARL[2], SNARL[8]], 1.0, (DOG, .9, -8)), strike=each([SNARL_ATK[2], SNARL_ATK[3], SNARL_ATK[5], SNARL_ATK[7]], 1.05),
               hurt=each([GROWL16[0], GROWL16[1], DOG[2], SNARL_ATK[4]], 1.2), death=each([SNARL_LONG[3], SNARL[6], SNARL[7]], .95),
               idle=each([DOG[1], GROWL_MID[1], SNARL_LONG[5]], .85)),
    "boar": V(call=each([BEAST[2], GORILLA[3]], .8, ([BOAR], .7, -4)), strike=each([BOAR, BEAST[0], DOG[0]], .75, (OGRE2, .9, -7)),
              hurt=each([BOAR, GORILLA[1], RASP[4]], 1.0, (OGRE1, 1.0, -8)), death=each([GORILLA[2], BEAST[4]], .8, ([BOAR], .8, -5)),
              idle=each([BOAR, YAK, DOG[1]], .62)),
    "bear": V(call=each([BEAR[1], TROLL_ROAR[4]], .8, (SNARL_LONG[2:3], .7, -6)), strike=each([BEAR[0], SNARL_ATK[1], TROLL_ROAR[2]], .85),
              hurt=each([OGRE1[5], BEAR[0], GORILLA[4]], .9), death=each([BEAR[1], SNARL_LONG[4]], .7),
              idle=each([GROWL_LOW[2], DOG[1]], .75)),
    # the land round the two old squares (Dec 24): a gull slowed to a quarter is a trumpet, to a third a bugling
    # elk, to a sixth something singing out over the cloud; quickened penguins and rats are otters
    "mammoth": V(True, .35, call=each([GULL[1], GULL[9]], .30, ([GORILLA[0]], .42, -5)), strike=each([GULL[7], GULL[8], GULL[4]], .36, ([GORILLA[1]], .5, -3)),
                 hurt=each([GULL[3], GULL[5]], .34, ([GORILLA[2]], .45, -5)), death=each([GULL[10], GULL[11]], .26, ([GORILLA[0]], .36, -6)),
                 idle=each([GORILLA[4], GORILLA[3]], .34)),
    "elk": V(True, .5, call=each([GULL[0], GULL[6]], .42, ([GORILLA[4]], .6, -15)), strike=each([GORILLA[2], GORILLA[1], GORILLA[3]], .74), hurt=each([GULL[3], GULL[4]], .48),
             death=each([GULL[10], GULL[12]], .40), idle=each([GORILLA[4]], .62)),
    "owl": V(False, .45, call=[[(H, 1.0, 0)] for H in HOOT], strike=each([GULL[7], GULL[8]], .74), hurt=each([GULL[7], GULL[8], GULL[3]], .82),
             death=each([GULL[11], GULL[13]], .66), idle=[[(HOOT[2], 1.0, 0)], [(HOOT[2], .93, 0)]]),
    "skua": V(False, .15, call=each([GULL[0], GULL[1], GULL[2]], .84), strike=each([GULL[7], GULL[8], GULL[4]], .9), hurt=each([GULL[3], GULL[7], GULL[8]], 1.0),
              death=each([GULL[10], GULL[11], GULL[12]], .88), idle=each([GULL[2], GULL[5], GULL[6]], .82)),
    "otter": V(False, .05, call=each([PENG[0], PENG[1]], 2.1, ([RAT[0]], .9, -4)), strike=each([PENG[1], PENG[0]], 1.8, ([RAT[1]], 1.0, -6)), hurt=each([GULL[7], GULL[8]], 1.9),
               death=each([GULL[11], GULL[13]], 1.7), idle=each([RAT[0], RAT[1], PENG[0]], 1.35)),
    "ray": V(True, 1.0, 1500, call=each([GULL[0], GULL[2], GULL[6]], .17), strike=each([GULL[1], GULL[9]], .24), hurt=each([GULL[3], GULL[5]], .26), death=each([GULL[12], GULL[10]], .15),
             idle=each([GULL[5], GULL[6], GULL[2]], .15)),
    # rams, stags, aurochs: a bray slowed down is an elk's bellow
    "bellow": V(call=each([DONKEY, CAMEL], .62, ([YAK], .7, -7)), strike=each([YAK, OGRE2[8], DOG[0]], .8, (OGRE1, .8, -8)),
                hurt=each([YAK, OGRE2[13], OGRE1[4]], 1.1), death=each([CAMEL, DONKEY], .55), idle=each([YAK, DOG[1], OGRE1[6]], .65)),
    "stag": V(call=each([DONKEY, CAMEL], .82, (BELL, .5, -17), (GLASS_FALL, .6, -16)), strike=each([YAK, OGRE2[8], BOAR], .95, (GLASS_FALL, .8, -13)),
              hurt=each([YAK, OGRE1[4], OGRE2[11]], 1.3, (GLASS_HIT, .8, -10)), death=each([DONKEY, CAMEL], .7, (GLASS_BREAK, .6, -11, .5)),
              idle=each([YAK, DOG[1]], .8, (GLASS_FALL, .5, -14))),
    # tortoises: slow air through a big shell
    "rumble": V(low=5000, call=each([GROWL_LOW[1], TROLL_IDLE[4]], .75), strike=each([OGRE1[7], TROLL_IDLE[6], SNARL_ATK[1]], .7),
                hurt=each([OGRE1[0], OGRE2[0], OGRE1[9]], .7), death=each([TROLL_IDLE[1], GROWL_LOW[2]], .62), idle=each([TROLL_IDLE[5], TROLL_IDLE[2]], .65)),
    "glassback": V(call=each([GROWL_LOW[1], TROLL_IDLE[4]], .8, (GLASS_FALL, .45, -12), (STONE_DRAG, .6, -9)), strike=each([OGRE1[7], TROLL_IDLE[6], SNARL_ATK[1]], .75, (GLASS_HIT, .6, -11)),
                   hurt=each([OGRE1[0], OGRE2[0], OGRE1[9]], .75, (GLASS_HIT + GLASS_FALL, .7, -6)), death=each([TROLL_IDLE[1], GROWL_LOW[2]], .66, (GLASS_BREAK, .55, -6, .7)),
                   idle=each([TROLL_IDLE[5], TROLL_IDLE[2]], .7, (STONE_DRAG, .6, -9))),
    "brute": V(call=each([TROLL_ROAR[0], TROLL_ROAR[1], TROLL_ROAR[4]], .9), strike=each([TROLL_ROAR[2], OGRE2[2], OGRE1[0], TROLL_ROAR[5]], .9),
               hurt=each([OGRE2[3], OGRE2[13], TROLL_IDLE[6]], .9), death=each([TROLL_MISC[0], TROLL_ROAR[3], TROLL_MISC[4]], .75),
               idle=each([TROLL_IDLE[0], TROLL_IDLE[4], TROLL_IDLE[7]], .9)),
    "imp": V(call=each([VICIOUS[0], RASP[1], GROWL16[14]], 1.05), strike=each([VICIOUS[6], VICIOUS[8], RASP[2], RASP[0]], 1.1),
             hurt=each([VICIOUS[4], VICIOUS[5], RASP[6]], 1.1), death=each([VICIOUS[7], RASP[10], GROWL16[8]], .95), idle=each([VICIOUS[1], VICIOUS[3]], .95)),
    "raider": V(call=each([GROWL16[10], GROWL16[7], GHOUL[7]], .85), strike=each([RASP[4], RASP[13], GROWL16[2]], .85),
                hurt=each([RASP[12], RASP[14], GROWL16[0]], .9), death=each([GROWL16[6], GHOUL[8]], .75), idle=each([GROWL16[4], RASP[1]], .7)),
    "stone": V(call=each([TROLL_ROAR[3], OGRE1[7]], .55, (ROCK_BREAK, .5, -2), (STONE_DRAG, .55, -2)), strike=each([OGRE1[6], OGRE2[5], OGRE1[9]], .6, (STONES, .5, -3)),
               hurt=each([ROCK_FALL[1], ROCK_FALL[3], STONES[0]], .6, (OGRE1, .55, -5)), death=each([CAVE_IN, ROCK_BREAK[0]], .7, (TROLL_ROAR, .5, -5), (ROCK_BREAK, .5, -4, .4)),
               idle=each([STONE_DRAG[0], ROCK_FALL[0]], .5, (GROWL_LOW, .55, -7))),
    "treant": V(call=each([TROLL_ROAR[4], TROLL_MISC[1]], .6, (CREAK, .6, -4)), strike=each([OGRE1[6], TROLL_ROAR[5]], .6, (WOOD_BREAK, .5, -5)),
                hurt=each([WOOD_BREAK[0], WOOD_BREAK[2], WOOD_FALL[0]], .6, (OGRE2, .55, -4)), death=each([WOOD_FALL[0], WOOD_FALL[1]], .5, (TROLL_MISC, .55, -2), (CREAK, .5, -4)),
                idle=each([CREAK[0], CREAK[1]], .55, (TROLL_IDLE, .6, -8))),
    # small things made of twigs or caps: dry clicks and squeaks
    "sprite": V(call=each([GROWL16[1], RASP[16]], 1.2, (WOOD_BREAK, 1.1, -9)), strike=each([RASP[3], RASP[7], RASP[9]], 1.15), hurt=each([RASP[17], RASP[8], RASP[5]], 1.2, (WOOD_BREAK, 1.2, -10)),
                death=each([RASP[10], GROWL16[5]], 1.05, (WOOD_FALL, 1.0, -7, .2)), idle=each([VICIOUS[2], RASP[11]], .95)),
    "undead": V(call=each([GHOUL[2], GHOUL[8], ZOMBIE[16]], .9), strike=each([ZOMBIE[10], ZOMBIE[12], GHOUL[9], ZOMBIE[4]], .9), hurt=each([ZOMBIE[1], ZOMBIE[5], ZOMBIE[23]], .95),
                death=each([GHOUL[12], MOAN[0], GHOUL[11]], .82), idle=each([MOAN[1], ZOMBIE[15], MOAN[5]], .85)),
    "witch": V(call=each([GHOUL[4], GHOUL[5]], 1.15, ([BREATH], 1.1, -8)), strike=each([GHOUL[7], GHOUL[9], RASP[0]], 1.2), hurt=each([RASP[11], GHOUL[8]], 1.35),
               death=each([GHOUL[0], GHOUL[3]], 1.05, (HOLLOW, 1.1, -7)), idle=each([GHOUL[10], GHOUL[6]], 1.05)),
    # cold breath and thin bells, no throat
    "spirit": V(space=.35, call=each([BEAST[5], HOLLOW[1]], 1.25, ([BREATH], 1.2, -4), (BELL, .55, -13)), strike=each([BEAST[6], BEAST[5]], 1.1, (AIR, 1.0, -8)),
                hurt=each([BEAST[6], RASP[16]], 1.4, (BELL, .8, -12)), death=each([BEAST[7], HOLLOW[3]], .9, (BELL[::-1], .5, -9), ([BREATH], 1.0, -5)),
                idle=each([BREATH, HOLLOW[2]], 1.1, (BELL, .5, -14))),
    "wraith": V(space=.35, call=each([HOLLOW[0], HOLLOW[1]], .8, (GHOUL, .8, -5)), strike=each([GHOUL[9], GHOUL[7]], .8, (AIR, .8, -8)), hurt=each([GHOUL[8], ZOMBIE[10]], 1.0, ([BREATH], 1.3, -8)),
                death=each([HOLLOW[1], GHOUL[11]], .7, ([BREATH], .8, -4)), idle=each([BREATH, HOLLOW[3]], .8)),
    "bird": V(call=each([VULTURE, PEACOCK, CROW], .8, ([DINO], .85, -8)), strike=each([PEACOCK, DINO, CROW], 1.0), hurt=each([CROW, VULTURE], 1.1, ([PEACOCK], 1.1, -9)),
              death=each([PEACOCK, DINO], .75, ([CROW], .7, -6)), idle=each([CROW, VULTURE], .75)),
    "gryphon": V(call=each([PEACOCK, DINO], .6, (SNARL_ATK[6:7], .8, -5)), strike=each([PEACOCK, DINO], .75, (SNARL_ATK[2:4], .9, -6)), hurt=each([CROW, PEACOCK], .8, (OGRE1, .9, -7)),
                 death=each([DINO, PEACOCK], .5, (SNARL_LONG[3:4], .8, -5)), idle=each([VULTURE, CROW], .55)),
    "bat": V(call=each(BAT, 1.0), strike=each([BAT[2], BAT[0]], 1.15), hurt=each([BAT[1], BAT[0]], 1.3), death=each([BAT[2], BAT[1]], .85), idle=each([BAT[0], BAT[1]], .95)),
    "insect": V(call=each([BUGSCREAM[0], BUG[0], BUG[1]], .8, (INSECT, .8, -7)), strike=each([BUG[3], BUG[5], BUG[7], BUGSCREAM[1]], .8), hurt=each([BUG[4], BUG[8], BUG[10]], .9),
                death=each([BUGSCREAM[0], BUGSCREAM[1]], .6, (INSECT, .6, -6)), idle=each([INSECT[0], INSECT[2], INSECT[5]], .7)),
    # the shardling and the glassmoth: chitter on glass
    "glassbug": V(call=each([BUG[6], BUGSCREAM[1], BUG[1]], 1.05, (GLASS_FALL, .9, -7)), strike=each([BUG[8], BUG[10], BUG[2]], 1.05, (GLASS_HIT, 1.1, -8)), hurt=each([GLASS_HIT[0], GLASS_HIT[1], GLASS_FALL[0]], .9, (BUG, 1.2, -3)),
                  death=each([GLASS_BREAK[0], GLASS_BREAK[2], GLASS_BREAK[5]], .8, (BUGSCREAM[::-1], 1.0, -4)), idle=each([INSECT[1], INSECT[4], INSECT[3]], .85, (GLASS_FALL, .7, -11))),
    "mantis": V(call=each([BUGSCREAM[0], DINO], .7, (GLASS_FALL, .6, -9), (INSECT, .6, -8)), strike=each([DINO, BUG[0], BUGSCREAM[1]], .8, (GLASS_HIT, .8, -10)), hurt=each([BUG[4], BUG[8], GLASS_FALL[0]], .75, (GLASS_HIT, .7, -5)),
                death=each([BUGSCREAM[0], DINO], .52, (GLASS_BREAK, .6, -5, .3)), idle=each([INSECT[0], INSECT[2]], .55, (GLASS_FALL, .5, -12))),
    "serpent": V(call=each([GHOUL[0], RASP[0], GROWL16[15]], .8, (AIR[:2], .7, -5)), strike=each([RASP[1], AIR[2], GROWL16[3]], .85, (AIR[2:], .7, -3)), hurt=each([RASP[5], RASP[15]], .8, (AIR[2:], .9, -5)),
                 death=each([GHOUL[1], GROWL16[11]], .62, (AIR[1:2], .5, -4)), idle=each([AIR[0], AIR[1]], .7, (GROWL_MID, .7, -9))),
    "blob": V(call=each([BURBLE[0], BURBLE[1]], .85, (GOO, .8, -4)), strike=each([SLIME[1], SLIME[3], SLIME[6]], .9), hurt=each([SLIME[7], GOO[8], GOO[14]], 1.0), death=each([SPLAT[4], SPLAT[1]], .8, (BURBLE, .7, -5)),
              idle=each([GOO[9], SLIME[7], GOO[15]], .75)),
    "toad": V(call=each(FROG, .75, (BURBLE, .8, -9)), strike=each([FROG[0], OGRE2[8]], .95), hurt=each([FROG[1], FROG[0]], 1.3), death=each([FROG[1], FROG[0]], .6, (SPLAT, .8, -8)), idle=each([FROG[1], FROG[0]], .65)),

    # --- bosses: longer, deeper, with air around them ---
    "boar_king": V(True, .4, call=each([BEAST[2], TROLL_ROAR[4]], .55, (SNARL_LONG[2:3], .55, -4), ([BOAR], .4, -5, .1)), strike=each([BOAR, SNARL_ATK[1], BEAR[0]], .5, (OGRE1, .6, -4)),
                   hurt=each([BOAR, GORILLA[4], OGRE1[9]], .6), death=each([SNARL_LONG[2], BEAST[2]], .5, ([BOAR], .4, -5, .3), ([DEEP], .9, -5)), idle=each([DOG[1], GROWL_LOW[1]], .5, ([BOAR], .4, -5))),
    "wood_king": V(True, .4, call=each([TROLL_ROAR[4], TROLL_MISC[3]], .45, (CREAK, .5, -3), ([DEEP], .85, -4)), strike=each([TROLL_ROAR[5], TROLL_ROAR[2]], .5, (WOOD_BREAK, .45, -4)), hurt=each([WOOD_BREAK[0], WOOD_FALL[0], WOOD_BREAK[2]], .5, (OGRE1, .5, -2)),
                   death=each([TROLL_MISC[3], TROLL_MISC[1]], .42, (WOOD_FALL, .4, -2, .8), (CREAK, .45, -3), ([DEEP], .7, -4)), idle=each([CREAK[0], CREAK[1]], .45, (TROLL_IDLE, .5, -4))),
    "giant": V(True, .4, call=each([TROLL_ROAR[1], TROLL_ROAR[4]], .5, ([DEEP], .9, -3), (GORILLA[:1], .5, -7)), strike=each([TROLL_ROAR[2], TROLL_ROAR[5], TROLL_ROAR[0]], .6), hurt=each([TROLL_IDLE[6], OGRE2[3], OGRE1[0]], .6),
               death=each([TROLL_ROAR[4], TROLL_MISC[1]], .42, ([DEEP], .75, -3)), idle=each([TROLL_IDLE[0], TROLL_IDLE[4]], .6)),
    "dragon": V(True, .45, call=each([DEEP, SNARL_LONG[2]], .85, (SNARL_LONG[1:2], .5, -2), ([PEACOCK], .32, -9, .1)), strike=each([SNARL_ATK[6], SNARL_ATK[7], SNARL_ATK[8]], .6, ([DEEP], 1.2, -6)), hurt=each([SNARL_ATK[1], SNARL_ATK[4]], .6, ([PEACOCK], .4, -9)),
                death=each([DEEP, SNARL_LONG[4]], .7, (SNARL_LONG[1:2], .42, -2), ([PEACOCK], .25, -8, .4)), idle=each([GROWL_LOW[0], GROWL_LOW[1]], .6)),
    "king": V(True, .5, call=each([GHOUL[12], GHOUL[11]], .62, (HOLLOW, .6, -5), ([DEEP], .95, -6)), strike=each([ZOMBIE[4], GHOUL[9], ZOMBIE[14]], .65), hurt=each([ZOMBIE[5], ZOMBIE[1]], .7),
              death=each([GHOUL[12], GHOUL[3]], .5, (HOLLOW, .5, -4), ([DEEP], .7, -5)), idle=each([MOAN[1], HOLLOW[1]], .62)),
    "demon": V(True, .45, call=each([TROLL_ROAR[4], SNARL_LONG[1]], .58, (GHOUL[11:12], .6, -4), ([DEEP], 1.0, -4)), strike=each([SNARL_ATK[8], TROLL_ROAR[0], SNARL_ATK[5]], .62), hurt=each([GORILLA[4], OGRE2[13], SNARL_ATK[4]], .62),
               death=each([BEAST[8], TROLL_MISC[1]], .7, (SNARL_LONG[1:2], .5, -2), ([DEEP], .75, -4)), idle=each([GROWL_LOW[2], GROWL_MID[0]], .6)),
    "glass_king": V(True, .5, call=each([TROLL_ROAR[3], TROLL_MISC[1]], .5, (GLASS_BREAK, .35, -5), (BELL, .35, -9), ([DEEP], .9, -4)), strike=each([OGRE1[7], TROLL_ROAR[5]], .5, (GLASS_FALL, .4, -5)), hurt=each([GLASS_BREAK[0], GLASS_BREAK[3], GLASS_BREAK[1]], .5, (OGRE1, .5, -3)),
                    death=each([GLASS_BREAK[5], GLASS_BREAK[0]], .32, (GLASS_BREAK[2:5], .45, -2, .7), (GLASS_FALL, .4, -4, 1.4), ([DEEP], .7, -2)), idle=each([STONE_DRAG[0], TROLL_IDLE[4]], .5, (GLASS_FALL, .4, -8), (BELL, .3, -12))),
    "stone_king": V(True, .4, call=each([TROLL_ROAR[4], TROLL_ROAR[3]], .45, (ROCK_BREAK, .4, -3), ([DEEP], .85, -3)), strike=each([TROLL_ROAR[2], OGRE1[7]], .5, (STONES, .4, -4)), hurt=each([ROCK_FALL[1], ROCK_BREAK[1]], .5, (OGRE1, .5, -3)),
                    death=each([CAVE_IN, ROCK_BREAK[0]], .55, (TROLL_MISC[1:2], .42, -2), ([DEEP], .7, -3)), idle=each([STONE_DRAG[0], ROCK_FALL[0]], .45, (GROWL_LOW, .5, -4))),
    "wyrm": V(True, .45, call=each([DEEP, BEAST[2]], .8, (GHOUL[0:2], .55, -3), (AIR[:1], .5, -7)), strike=each([SNARL_ATK[8], GROWL16[15]], .55, (AIR[2:], .5, -4)), hurt=each([RASP[5], SNARL_ATK[4]], .5, (AIR[2:], .7, -7)),
              death=each([DEEP, BEAST[2]], .65, (GHOUL[1:3], .45, -3)), idle=each([AIR[0], GROWL_LOW[0]], .55, (GROWL_LOW, .5, -5))),
    "bog_queen": V(True, .35, call=each([BURBLE[0], FROG[1]], .4, (GOO[8:10], .45, -4), (TROLL_IDLE[4:5], .55, -2)), strike=each([SLIME[1], SPLAT[2]], .5, (OGRE1, .5, -5)), hurt=each([SPLAT[3], SPLAT[4], GOO[8]], .6), death=each([SPLAT[4], SPLAT[1]], .45, (BURBLE, .35, -3, .4), (TROLL_MISC[1:2], .5, -2)),
                   idle=each([BURBLE[1], GOO[9]], .4, (GROWL_LOW, .6, -8))),
}

# --- attacks and bodies ------------------------------------------------------------
# name -> (longest s, takes)
FX = {
    "bite": (.45, each([EAT[0], EAT[1], EAT[2]], .8, (WOODHIT, 1.3, -1), (WOOD_BREAK, 1.2, -9))),
    "bite_big": (.7, each([EAT[0], EAT[2], EAT[1]], .5, (WOODHIT, .75, 0), (WOOD_BREAK, .7, -8))),
    "claw": (.4, each([AIR[2], AIR[2], AIR[2]], .8, (STONES, 1.4, -10, .05))),
    "claw_big": (.7, [[(AIR[2], s, 0), (FLAP, 2.2, -6)] for s in (.5, .55, .46)]),
    "ram": (.6, each([THUD[1], WOODHIT[0], THUD[2]], .9, (AIR[2:], .6, -4), (OGRE2, .9, -9))),
    "ram_big": (.9, each([THUD[1], THUD[0]], .55, (AIR[2:], .4, -3), (WOODHIT, .5, -4), (OGRE1, .55, -8))),
    "pincer": (.35, each([WOOD_BREAK[0], WOOD_BREAK[2], WOOD_BREAK[3]], .8, (WOODHIT, 1.1, -3), (EAT, 1.0, -8))),
    "scythe": (.55, each([GLASS_HIT[0], GLASS_HIT[1], GLASS_FALL[2]], .8, (AIR[2:], .9, -2))),
    "slam": (.8, each([THUD[1], THUD[0], THUD[2]], .8, (ROCK_FALL, .7, -9))),
    "slam_big": (1.7, each([THUD[1], THUD[0], STONE_DRAG[1]], .5, (ROCK_BREAK, .55, -7), (ROCK_FALL, .6, -9, .15))),
    "slam_glass": (1.5, each([THUD[1], THUD[0]], .55, (GLASS_BREAK, .5, -5), (GLASS_FALL, .6, -9, .3))),
    "slam_wet": (.8, each([SPLAT[2], SPLAT[3], SPLAT[6]], .75, (THUD, .8, -6))),
    "ground": (2.2, each([CAVE_IN, ROCK_BREAK[0]], .6, (STONE_DRAG, .5, -3))),
    "spit": (.6, each(SPIT, .85, (GOO, 1.0, -7))),
    "shot_fire": (1.0, each([AIR[1], AIR[2]], .55, (THUD, .9, -5))),
    "shot_glass": (.9, each([GLASS_FALL[1], GLASS_FALL[2], GLASS_FALL[3]], 1.0, (AIR[2:], .9, -3), (BELL, .9, -13))),
    "shot_ice": (1.0, each([ICE[0], ICE[1], ICE[4]], .9, (AIR[2:], .8, -3))),
    "shot_dark": (1.0, each([BREATH, HOLLOW[1]], 1.8, (AIR[2:], .55, -2))),
    "throw": (.45, [[(AIR[2], s, 0)] for s in (.8, .9, .7)]),
    "breath_fire": (1.8, each([AIR[0], AIR[1]], .42, (GROWL_LOW, .7, -6), (ROCK_FALL, .4, -14))),
    "breath_cold": (1.8, each([AIR[0], AIR[1]], .8, (ICE_SPELL, .7, -8), ([BREATH], .9, -5))),
    "breath_dust": (1.6, each([AIR[0], AIR[1]], .6, (STONES, .5, -9))),
    "blink": (.9, each([BREATH, AIR[1]], 1.5, (BELL, .4, -13))),
    "wing": (.55, [[(AIR[2], s, 0), (FLAP, 3.0, -2)] for s in (.55, .6, .5)]),
    "wing_big": (1.1, [[(FLAP, s, 0), (AIR[2], s * .27, -3)] for s in (1.5, 1.7, 1.35)]),
    "step_big": (.6, each([THUD[1], THUD[0], WOODHIT[1]], .7, (ROCK_FALL, .7, -13))),
    "step_stone": (.8, each([THUD[1], STONE_DRAG[1], THUD[0]], .6, (ROCK_FALL, .6, -6))),
    "step_glass": (.7, each([THUD[1], THUD[0], THUD[1]], .65, (GLASS_FALL, .6, -9))),
}


def job(args):
    name, fn = args
    finish(fn(), name)


def main():
    todo = []
    for kind, v in VOICES.items():
        if ONLY and kind not in ONLY:
            continue
        lim = BIG if v["big"] else LIMIT
        for act, takes in v["acts"].items():
            for i, t in enumerate(takes):
                g = v["glide"] if act == "death" else 1.0
                name = "%s_%s_%d" % (kind, act, i)
                sp = v["space"] * (1.0 if act in ("call", "death", "idle") else .5)
                todo.append((name, lambda t=t, l=lim[act], g=g, sp=sp, lo=v["low"], n=name: mix(t, l, g, sp, lo, zlib.crc32(n.encode()))))
    for name, (limit, takes) in FX.items():
        if ONLY and name not in ONLY:
            continue
        for i, t in enumerate(takes):
            todo.append(("fx_%s_%d" % (name, i), lambda t=t, l=limit: mix(t, l)))
    os.makedirs(OUT, exist_ok=True)
    with ThreadPoolExecutor(2) as ex:
        list(ex.map(job, todo))
    print(len(todo), "files")


main()
