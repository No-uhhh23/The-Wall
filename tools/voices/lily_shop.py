#!/usr/bin/env python3
"""Records everything said in Lily's apothecary, with Qwen3-TTS 1.7B (Apache 2.0).

    godot --headless --path . --script res://tools/voices/dump_shop.gd
    python tools/voices/lily_shop.py                       # what's missing
    python tools/voices/lily_shop.py --voice hob --force   # one person again
    python tools/voices/lily_shop.py --design hob          # a new voice for hob
    python tools/voices/lily_shop.py --lines other.tsv     # other people's lines

Every person is described in CAST in plain words. --design has the VoiceDesign
model read a few lines as that person, keeps the best reading as their voice
(tools/voices/cast/<voice>.flac), and from then on the Base model says every
line in that same voice. A whole line is one take. A speech recogniser listens
back; a line with a word it can't make out, or that drifts from the person's
voice, or isn't clear, is read again and the best take kept. Then
audio/voices/<voice>.vpack is written.
On 4 cores with AMX this makes about a second of speech a second, more with
THP_MEM_ALLOC_ENABLE=1 MALLOC_MMAP_MAX_=0 MALLOC_TRIM_THRESHOLD_=-1 set.

Setup, everything under VOICE_DIR (default ~/the-wall-voicegen):
    pip install qwen-tts torch soundfile scipy sherpa-onnx
    VoiceDesign/ and Base/: Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign and -Base from
    huggingface.co. asr/: sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8 from
    github.com/k2-fsa/sherpa-onnx, release asr-models. mos/sig_bak_ovr.onnx:
    DNSMOS/ in github.com/microsoft/DNS-Challenge.
"""
import argparse
import ctypes
import json
import os
import re
import sys
import time

import numpy as np

import pack as vpack

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BANK = os.path.join(ROOT, "audio", "voices")
VOICES = os.path.join(ROOT, "tools", "voices", "cast")
LINES = os.path.join(ROOT, "tools", "voices", "shop_lines.tsv")
DIR = os.environ.get("VOICE_DIR", os.path.join(os.path.expanduser("~"), "the-wall-voicegen"))
HEAR = os.path.join(DIR, "asr", "sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8")
MARKS = os.path.join(DIR, "shop_marks.jsonl")    # how each new clip did, until they are packed
MOS = os.path.join(DIR, "mos", "sig_bak_ovr.onnx")

# voice: (how they sound, what they say into the microphone first)
CAST = {
    "lily": ("A woman of twenty-five with a warm, clear, slightly husky voice and a soft American accent. Close, "
        "intimate, unhurried but light on her feet. Dry humour, a smile you can hear. Natural conversational "
        "speech, like an actress in a quiet film scene.",
        "Oh, you're soaked through. Come in, sit by the fire. I was only talking to the plants, they don't mind "
        "waiting. Now, tell me what hurts, and don't be brave about it."),
    "edda": ("A weathered woman in her mid forties with a low, warm, easygoing voice and a West Country English "
        "accent. Amused at herself, tired from walking, kind. Natural conversational speech.",
        "I map the fens, love. Every spring the paths move a little. Last spring one of them moved while I was on "
        "it, and I'll tell you, that was a long way home in wet boots."),
    "corin": ("A man of fifty, a former captain. Low, rough, weary baritone with a plain American accent. Few words, "
        "long silences, controlled grief underneath. Quiet and close, natural speech.",
        "I'm not in a hurry. The ones in a hurry are the ones I've had to count. I took nine people up that road, "
        "and I came back down it with a good many less."),
    "hob": ("A man of twenty-eight, a farm worker, with a deep, low-pitched chest voice: a warm baritone, a little "
        "rough, with a rural Irish accent. Relaxed, sunny and open, smiling as he talks. Clearly a grown man.",
        "I found her nest! She wasn't in, so I left a turnip and a note. Do dragons like turnips? Gran says "
        "nobody likes turnips, but I think if you're very big you might just be polite about it."),
    "anwen": ("A woman of about sixty with a soft, low, gentle voice and a Welsh accent. Very calm, slow, tender. She "
        "has spent her life sitting with the dying. Natural, quiet speech, never preachy.",
        "There is no hurry, child. I have spent my life with people who are never in a hurry. I will sit here "
        "with your flowers, and you will tell me when it is ready."),
    "rusk": ("A man in his thirties, a thief. Smooth, dry, deadpan voice with a light London accent, quiet and quick, "
        "always a little amused, talking from the corner of his mouth.",
        "Back door's unlocked. I only looked. You've got four ways out of this room, if you're counting, and I am "
        "always counting. The fairy door's a tight squeeze, mind."),
    "marta": ("A woman of forty-five, a novelist, with a low-pitched, velvety, smoky alto and an educated English "
        "accent. Amused and theatrical, savouring every word, unhurried, speaking from the chest.",
        "Marvellous! I'll describe your ceiling while I wait, it deserves describing. What's a word for the smell "
        "of rain that isn't petrichor? Everyone has used petrichor. I used it twice on Tuesday."),
    "garrick": ("An old English stonemason in his late seventies with a Yorkshire accent. Deep, gravelly, slow and dry, "
        "breath a little short, with a chuckle under the words.",
        "Take as long as you like, girl. I'll just lean on this. Is it load-bearing? It is now. I laid stone on "
        "that Wall for fifty years, and I never once got the better of it."),
    "isolde": ("A woman in her early thirties, a monster hunter. Low, blunt, cool voice with a slight Scandinavian "
        "accent. Short sentences, no softness on the surface, rare dry humour. Natural close speech.",
        "It's as big as the inn. I said I'd do it, and I said it in front of people. So. I'll need something for "
        "the fire, something for the claws, and something for afterwards."),
    "wim": ("A shy, gentle young man of twenty-three with a soft light voice and a northern English accent. Hesitant, "
        "careful, sincere, often starting again. Quiet, natural speech.",
        "Hello. It's me again. It worked. I wanted to come and say so. I practised it on the way here, and I had "
        "it all in order, and then I saw the door and it went."),
    "brigid": ("A woman of fifty with a very deep, low-pitched, gravelly contralto and a broad Scottish accent. A gruff, "
        "warm forewoman, calm and solid, dry humour, a low chuckle in the chest. Never shrill.",
        "Lovely! I'll wait here. I'll try and do it quietly. This is quiet, for me. My whole crew's outside "
        "arguing about who got to come in, and I'll be honest with you, I cheated."),
    # the town's own people (scripts/alchemy/townsfolk.gd)
    "hettie": ("A woman in her late forties, a midwife, with a warm, low-pitched, slightly worn voice and a Lancashire accent. "
        "Brisk, tired, motherly and wry. Natural conversational speech.",
        "Don't get up, love. I only stopped because I saw a chair. I've two babies due tonight, at opposite ends of town, "
        "and I put my shoes in the oven this morning."),
    "jasper": ("A man in his late fifties, a town crier. A rich, rounded, low-pitched baritone with a grand old-fashioned English "
        "stage accent. Courteous, a little pompous, very fond of words, speaking indoors at an easy volume.",
        "Good day to this house. The time is now, and all is reasonably well. I rang the bell with great feeling this "
        "morning, and I am sorry to say that it came off onto my foot."),
    "dorcas": ("An old woman of eighty with a low, dry, creaky voice and a Cornish country accent. Sly, sharp and unhurried, "
        "a card player, with a wicked chuckle underneath. Natural speech.",
        "Let me look at you. You'll do. I've buried three husbands, my bird, and only one of them could dance. Do you play "
        "dice at all? Only for pennies."),
    "abel": ("A man of fifty, a night watchman, with a deep, soft, sleepy voice and a gentle Newcastle accent. Slow, kind, "
        "plain. Quiet and close, as if somebody were asleep next door.",
        "I walk past here every night, pet. It's the only window that smells nice. I sat down for a minute last night, "
        "just the one minute, and it was light when I stood up."),
    "juniper": ("A woman of thirty, a goat farmer, with a relaxed, low, slightly husky voice and an Australian accent. Easygoing, "
        "sunny, a bit apologetic. Natural conversational speech, a grown woman.",
        "I've got thirty goats, and one of them's outside. If you hear eating, that's Bishop. He ate a hat, and then he ate "
        "the hatbox. He's not sorry, but he's very round."),
    "lionel": ("A man of forty-five, a clerk, with a dry, thin, precise low tenor and an educated English accent. Worried, "
        "exact and entirely serious, never raising his voice. Natural speech.",
        "I coughed twice this morning. Once is a tickle. Twice is a pattern. I have brought a list of my symptoms, and it "
        "is in alphabetical order. Shall I begin?"),
    "imara": ("A woman of fifty, a ship's captain, with a deep, rich, commanding contralto and a Nigerian accent. Warm, proud, "
        "amused, unhurried. Natural speech from the chest.",
        "The ground is too still here, my friend. I am used to a floor with some opinion. We flew three days on your last "
        "bottle, and nobody was sick on me. That is a record."),
    "florian": ("A man of thirty-five, a hopeless duellist, with a warm, low, velvety baritone and a French accent. Charming, "
        "rueful, laughing at himself, never hurried. Natural conversational speech.",
        "I have a duel at noon. I also had a duel at ten, which is why I'm here. He was very good. He was also my dentist, "
        "and I don't think that I'll go back."),
    # Lily's four (scripts/romance/)
    "juno": ("A woman of twenty-eight, a glassblower. A grown woman's voice, low-pitched for a woman, strong, full and a little "
        "hoarse from the furnace, with a warm northern English accent. Quick, cheerful, blunt, a laugh never far off. "
        "Natural conversational speech, not shouting. Not a girl.",
        "There. Nobody died. Juno Calder, I blow the glass in this town. And you're the new apothecary who's been "
        "selling good medicine in jam jars. It's a disgrace. I've brought you a proper bottle."),
    "bastian": ("A man of thirty-four who was a soldier. A low-pitched, quiet, slightly rough baritone with a plain English "
        "country accent. Careful, courteous, tired, unhurried, kind underneath. Close, natural speech, never acting.",
        "When somebody dies beyond, the Shrine brings them back. Everybody knows that. But some don't die. They break a "
        "leg. They go down a hole. They sit in the dark being brave, and nobody comes. So I come."),
    "cass": ("A man of twenty-nine with a grown, light-weight, low-to-middle tenor voice and an educated English accent. Dry, "
        "wry, soft and amused, a little sleepless, with sadness kept well underneath. Speaks quietly, close, at night. "
        "Natural conversational speech.",
        "You've spelled comfrey correctly. I want you to know how rare that is. I've been over a lot of garden walls. "
        "Please don't scream. I've got a headache, and you've got neighbours."),
    "thess": ("A woman of thirty-one, a famous singer. A deep, smoky, low-pitched contralto, velvety and close, with an elegant "
        "English accent. Theatrical, teasing, warm, enjoys every word and takes her time over the good ones. Natural "
        "speech, like an actress talking late at night after the show.",
        "Moss and Wildflower. I heard the glass girl's already taken Moss. So you're Wildflower. Come and hear me, "
        "Wildflower. I'll be the one everybody's looking at."),
}
SR = 24000
LOUDNESS = 0.126      # RMS while speaking: -18 dBFS, like the rest of the town
BATCH = 24            # a step costs about the same for 24 voices as for one; 16 GB is just enough
LIKE = 0.45           # how close to their own voice a take must stay (cosine; a stranger is near 0)
CLEAR = 3.1           # DNSMOS overall

_ear = None
_mos = None


def listener():
    global _ear, _mos
    import onnxruntime as ort
    import sherpa_onnx
    p = HEAR + os.sep
    _ear = sherpa_onnx.OfflineRecognizer.from_transducer(
        p + "encoder.int8.onnx", p + "decoder.int8.onnx", p + "joiner.int8.onnx", p + "tokens.txt",
        num_threads=4, model_type="nemo_transducer")
    _mos = ort.InferenceSession(MOS, providers=["CPUExecutionProvider"])


NUMBERS = {"1": "one", "2": "two", "3": "three", "4": "four", "5": "five", "6": "six", "7": "seven", "8": "eight",
           "9": "nine", "10": "ten", "11": "eleven", "12": "twelve", "19": "nineteen", "20": "twenty", "30": "thirty",
           "40": "forty", "50": "fifty", "60": "sixty", "100": "hundred"}


# What sounds the same but is spelled another way is not a mistake.
SAME = {"colour": "color", "practised": "practiced", "coloured": "colored", "neighbours": "neighbors", "practising": "practicing",
        "marvellous": "marvelous", "rumour": "rumor", "favourite": "favorite", "honour": "honor", "grey": "gray",
        "pears": "pairs", "pear": "pair", "write": "right", "wear": "where", "know": "no", "your": "you're",
        "there": "their", "they're": "their", "mum": "mom", "bass": "base", "lilly": "lily", "c": "see", "t": "tea",
        "maren": "marin", "bastian": "bastion", "quillon": "quillen", "odric": "odrick", "hanne": "hannah",
        "steppe": "step", "cannot": "can not", "alright": "all right", "everyone": "every one", "anymore": "any more",
        "someone": "some one", "tomorrow": "to morrow", "tonight": "to night", "into": "in to", "ok": "okay"}


def _words(t):
    t = t.lower().replace("\u2019", "'").replace("-", " ")
    w = " ".join(NUMBERS.get(x, x) for x in re.sub(r"[^a-z0-9' ]+", " ", t).split())
    return " ".join(SAME.get(x, x) for x in w.split()).replace("'", "").split()


def missed(written, heard):
    """How many words the listener got differently (edit distance)."""
    r, h = _words(written), _words(heard)
    d = list(range(len(h) + 1))
    for i, x in enumerate(r, 1):
        last, d[0] = d[0], i
        for j, y in enumerate(h, 1):
            last, d[j] = d[j], min(d[j] + 1, d[j - 1] + 1, last + (x != y))
    return d[-1]


def _to16(a):
    import scipy.signal as ss
    return ss.resample_poly(a, 2, 3).astype("float32")


def hear(a):
    s = _ear.create_stream()
    s.accept_waveform(16000, _to16(a))
    _ear.decode_stream(s)
    return s.result.text


def clarity(a):
    """DNSMOS overall, 1 to 5."""
    x = _to16(a)
    n = int(9.01 * 16000)
    while len(x) < n:
        x = np.concatenate([x, x])
    got = [_mos.run(None, {"input_1": x[i:i + n][None]})[0][0][2] for i in range(0, len(x) - n + 1, 32000)]
    o = float(np.mean(got))
    return -0.06766283 * o * o + 1.11546468 * o + 0.04602535


def _level(a):
    n = int(0.02 * SR)
    return np.sqrt(np.convolve(a * a, np.ones(n) / n, "same"))


def longest_gap(a):
    """Seconds of the longest silence inside the line."""
    env = _level(a)
    on = np.where(env > 0.03 * env.max())[0]
    return float(np.max(np.diff(on))) / SR if on.size > 1 else 9.0


def finish(a):
    """Trim, even the loudness, soften the ends, add the lead and the breath."""
    env = _level(a)
    on = np.where(env > 0.02 * env.max())[0]
    a = a[max(on[0] - int(0.03 * SR), 0): on[-1] + int(0.08 * SR)].astype(np.float32).copy()
    env = _level(a)
    speaking = a[env > 0.1 * env.max()]
    a *= LOUDNESS / max(1e-5, float(np.sqrt(np.mean(speaking ** 2))))
    over = np.abs(a) > 0.7   # a soft knee rather than turning the whole line down
    a[over] = np.sign(a[over]) * (0.7 + 0.19 * np.tanh((np.abs(a[over]) - 0.7) / 0.19))
    f = int(0.008 * SR)
    a[:f] *= np.linspace(0, 1, f)
    a[-f:] *= np.linspace(1, 0, f)
    return np.concatenate([np.zeros(int(0.03 * SR), np.float32), a, np.zeros(int(0.16 * SR), np.float32)]).astype("float32")


def load(which):
    import torch
    from qwen_tts import Qwen3TTSModel
    gpu = torch.cuda.is_available()
    m = Qwen3TTSModel.from_pretrained(os.path.join(DIR, which), device_map="cuda:0" if gpu else "cpu",
                                      dtype=torch.bfloat16, attn_implementation="sdpa")
    whole = m.model.speech_tokenizer.decode

    def few(codes):    # turning codes into sound takes most of the memory
        return [a for i in range(0, len(codes), 4) for a in whole(codes[i:i + 4])[0]], SR
    m.model.speech_tokenizer.decode = few
    return m


def pitch(a):
    """Middle pitch of a reading in Hz."""
    import numpy as np
    n, got = int(.04 * SR), []
    for i in range(0, len(a) - 2 * n, n):
        w = a[i:i + 2 * n] - a[i:i + 2 * n].mean()
        c = np.correlate(w, w, "full")[2 * n - 1:]
        j = SR // 420 + c[SR // 420:SR // 60].argmax()
        if c[0] > 1e-4 * 2 * n and c[j] > .55 * c[0]:
            got.append(SR / j)
    return float(np.median(got)) if got else 0.0


def design(voices, tries):
    """Casts people: the clearest reading with every word right becomes their voice."""
    import numpy as np
    import soundfile as sf
    m = load("VoiceDesign")
    os.makedirs(VOICES, exist_ok=True)
    for i in range(0, len(voices), 4):          # four at a time fit beside other work
        some, best = voices[i:i + 4], {}
        for _ in range(tries):
            got, _sr = m.generate_voice_design(text=[CAST[v][1] for v in some], language=["English"] * len(some),
                                               instruct=[CAST[v][0] for v in some])
            for v, a in zip(some, got):
                mark = clarity(a) - 0.1 * missed(CAST[v][1], hear(a)) - 0.3 * (longest_gap(a) > 1.2)
                # a grown voice: men above 160 Hz and women above 235 sound like children
                mark -= 0.03 * max(0.0, pitch(np.asarray(a)) - (160 if CAST[v][0].split(",")[0].split()[-1] == "man" or " man of " in " " + CAST[v][0] else 235))
                if v not in best or mark > best[v]:
                    best[v] = mark
                    sf.write(os.path.join(VOICES, v + ".flac"), finish(a), SR)
        for v, mark in best.items():
            print("%-10s %.2f" % (v, mark), flush=True)


def _face(m, a, middle=0.0):
    """What makes a voice that voice, as numbers: how it differs from the middle of the cast."""
    e = m.model.extract_speaker_embedding(np.asarray(a, np.float32), SR).float().cpu().numpy().ravel() - middle
    return e / np.linalg.norm(e) if np.ndim(middle) else e


def good(b):
    return b is not None and b[1] == 0 and b[2] >= LIKE and b[3] >= CLEAR


def record(rows, takes):
    import soundfile as sf
    m = load("Base")
    codec = m.model.speech_tokenizer
    whole = codec.decode

    lead = []    # frames of the person's own voice in front of each line

    def short(codes):    # two seconds of lead are enough; silence stands in for the rest, which is cut off anyway
        skip = [max(n - 25, 0) for n in lead]
        out = whole([{"audio_codes": c["audio_codes"][k:]} for c, k in zip(codes, skip)])[0]
        return [np.concatenate([np.zeros(k * 1920, np.float32), a]) for k, a in zip(skip, out)], SR
    codec.decode = short
    speaks = {v: sf.read(os.path.join(VOICES, v + ".flac"), dtype="float32")[0] for v in CAST}
    middle = np.mean([_face(m, a) for a in speaks.values()], axis=0)
    mic = {v: m.create_voice_clone_prompt(ref_audio=(speaks[v], SR), ref_text=CAST[v][1])[0] for v in {r[0] for r in rows}}
    face = {v: _face(m, speaks[v], middle) for v in mic}
    libc = ctypes.CDLL("libc.so.6") if sys.platform == "linux" else None
    rows = sorted(rows, key=lambda r: -len(r[2]))    # lines of a length together, so none waits for another
    best = {}
    if os.path.exists(MARKS):    # a run that was stopped goes on where it was
        with open(MARKS, encoding="utf-8") as f:
            for b in map(json.loads, f):
                if os.path.exists(os.path.join(BANK, b[0], b[1] + ".ogg")):
                    best[(b[0], b[1])] = tuple(b[2:])
    todo = [r for r in rows if (r[0], r[1]) not in best]
    t0, said = time.time(), 0.0
    for take in range(takes):
        if not todo:
            todo = [r for r in rows if not good(best.get((r[0], r[1])))]
        for i in range(0, len(todo), BATCH):
            part = todo[i:i + BATCH]
            longest = max(len(r[2]) for r in part)
            lead[:] = [mic[r[0]].ref_code.shape[0] for r in part]
            got, _sr = m.generate_voice_clone(text=[r[2] for r in part], language=["English"] * len(part),
                                              voice_clone_prompt=[mic[r[0]] for r in part],
                                              max_new_tokens=int(50 + longest * 1.4))
            for r, a in zip(part, got):
                said += len(a) / SR
                a = np.asarray(a, np.float32)
                if len(a) < 0.2 * SR or np.abs(a).max() < 0.02:
                    continue
                a = finish(a)
                wrong, like, clear = missed(r[2], hear(a)), float(_face(m, a, middle) @ face[r[0]]), clarity(a)
                mark = -0.35 * wrong + 1.5 * like + 0.5 * clear - 0.6 * (longest_gap(a) > 1.3)
                k = (r[0], r[1])
                if k not in best or mark > best[k][0]:
                    best[k] = (mark, wrong, like, clear, r[2])
                    out = os.path.join(BANK, r[0], r[1] + ".ogg")
                    os.makedirs(os.path.dirname(out), exist_ok=True)
                    sf.write(out + ".tmp", a, SR, format="OGG", subtype="VORBIS", compression_level=0.3)
                    os.replace(out + ".tmp", out)
                    with open(MARKS, "a", encoding="utf-8") as f:
                        f.write(json.dumps([r[0], r[1], *best[k]]) + "\n")
            if libc:
                libc.malloc_trim(0)
            print("take %d  %d/%d  %.0f s of speech in %.0f s" % (take + 1, min(i + BATCH, len(todo)), len(todo), said, time.time() - t0), flush=True)
        # again, only what isn't right yet: a word misheard, not quite them, or not clear
        todo = [r for r in rows if not good(best.get((r[0], r[1])))]
        if not todo:
            break
    return best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--voice", help="only this person")
    ap.add_argument("--force", action="store_true", help="again even if the clip is in the bank")
    ap.add_argument("--design", nargs="+", help="cast these people anew, then stop")
    ap.add_argument("--takes", type=int, default=4)
    ap.add_argument("--lines", default=LINES)
    args = ap.parse_args()
    listener()
    if args.design:
        design(args.design, args.takes)
        return
    with open(args.lines, encoding="utf-8") as f:
        rows = [l.rstrip("\n").split("\t") for l in f if l.strip()]
    rows = [r for r in rows if r[0] in CAST and (not args.voice or r[0] == args.voice)]
    have = {v: vpack.read_pack(os.path.join(BANK, v + ".vpack")) for v in {r[0] for r in rows}}
    todo = [r for r in rows if args.force or (r[1] not in have[r[0]] and not os.path.exists(os.path.join(BANK, r[0], r[1] + ".ogg")))]
    print(f"{len(rows)} lines, {len(todo)} to record", flush=True)
    best = record(todo, args.takes)
    if best:
        n = len(best)
        print("clarity %.2f  likeness %.2f  words heard differently in %d lines" % (
            sum(b[3] for b in best.values()) / n, sum(b[2] for b in best.values()) / n, sum(b[1] > 0 for b in best.values())))
        for k, b in sorted(best.items()):
            if b[1] or b[2] < LIKE:
                print("  %-8s wrong %d  like %.2f  %s" % (k[0], b[1], b[2], b[4]))
    vpack.main()
    if os.path.exists(MARKS):
        os.remove(MARKS)


if __name__ == "__main__":
    main()
