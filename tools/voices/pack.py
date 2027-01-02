#!/usr/bin/env python3
"""Packs the voice bank: every audio/voices/<voice>/<hash>.ogg goes into one
audio/voices/<voice>.vpack, so Godot has ~30 files to track instead of 12,000
(it doesn't import .vpack; PeopleVoice reads the clips straight out of it).

Run after tools/voices/render.py, and tools/voices/mouths.py (the lips) after this. New loose clips are merged into the existing
pack (a loose clip replaces a packed one with the same hash), then the loose
.ogg and .ogg.import files are deleted.

Format (little-endian): b"VPK1", u32 count, count x (16-byte ascii hash,
u32 offset, u32 length) with offsets from the start of the file, then the
Ogg Vorbis files one after another.
"""
import os
import struct
import sys

BANK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio", "voices")


def read_pack(path, kind=b"VPK1"):
    clips = {}
    if not os.path.exists(path):
        return clips
    with open(path, "rb") as f:
        data = f.read()
    assert data[:4] == kind, path
    (count,) = struct.unpack_from("<I", data, 4)
    for i in range(count):
        h, off, ln = struct.unpack_from("<16sII", data, 8 + i * 24)
        clips[h.decode()] = data[off:off + ln]
    return clips


def write_pack(path, clips, kind=b"VPK1"):
    keys = sorted(clips)
    head = 8 + len(keys) * 24
    out = bytearray(kind + struct.pack("<I", len(keys)))
    off = head
    for k in keys:
        out += struct.pack("<16sII", k.encode(), off, len(clips[k]))
        off += len(clips[k])
    for k in keys:
        out += clips[k]
    tmp = path + ".tmp"
    with open(tmp, "wb") as f:
        f.write(out)
    os.replace(tmp, path)


def main(bank=None):
    bank = os.path.normpath(bank or BANK)
    for voice in sorted(os.listdir(bank)):
        d = os.path.join(bank, voice)
        if not os.path.isdir(d):
            continue
        pack = os.path.join(bank, voice + ".vpack")
        clips = read_pack(pack)
        loose = [f for f in os.listdir(d) if f.endswith(".ogg")]
        for f in loose:
            with open(os.path.join(d, f), "rb") as fh:
                clips[f[:-4]] = fh.read()
        write_pack(pack, clips)
        for f in os.listdir(d):
            if f.endswith(".ogg") or f.endswith(".ogg.import"):
                os.remove(os.path.join(d, f))
        if not os.listdir(d):
            os.rmdir(d)
        print("%-14s %5d clips (%d new)  %6.1f MB" % (voice, len(clips), len(loose), os.path.getsize(pack) / 1e6))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
