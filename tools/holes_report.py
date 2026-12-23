#!/usr/bin/env python3
"""What tests/hole_check.gd found: every surface whose back can be seen, biggest first.

    python3 tools/holes_report.py <dir> [--min=cm2] [--sheet=out.jpg] [--gap=m] [--top=60] [--skip=word,word] [--only=word]

Area is the most of it seen in one picture. Needs numpy and pillow.
"""
import collections, glob, json, math, multiprocessing, re, sys, zlib
import numpy as np
from PIL import Image, ImageDraw

opt = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[2:])
out, PX = sys.argv[1], 1024
least = float(opt.get("min", 4))
gap = float(opt.get("gap", 0.04))
skip = [w for w in opt.get("skip", "").split(",") if w]
names, views = {}, []
for f in glob.glob(out + "/views_*.jsonl"):
    part = int(re.search(r"_(\d+)\.jsonl", f).group(1))
    for line in open(f):
        try:
            d = json.loads(line)
        except ValueError:
            continue
        if "id" in d:
            names[part, d["id"]] = d["what"]
        else:
            views.append(d)


def raw(name):
    return np.frombuffer(zlib.decompress(open(f"{out}/{name}", "rb").read()), np.uint8).reshape(PX * PX, 3)


def depth(name, where):
    d = raw(name)[where].astype(np.float64) - 64
    return np.where(d[:, 0] < 0, 0.0, (d[:, 0] + d[:, 1] / 190 + d[:, 2] / 36100) / 190 * 1024)      # nothing there: 0


# (surface, 2 m cell) -> [cm2, view, pixel box, place]
found = {}


def one(v):
    a = raw(v["view"] + ".bin")
    where = np.flatnonzero(a.max(1))
    if not len(where):
        return []
    c = (a[where].astype(np.int32) - 65).clip(0) // 3
    n = np.zeros(PX * PX, np.int32)
    n[where] = c[:, 0] | c[:, 1] << 6 | c[:, 2] << 12
    # a back with the right side just behind it (an inner skin poking through the outer one) can't be seen in the game
    dist, beh = depth(v["view"] + ".far", where), depth(v["view"] + ".beh", where)
    n[where[(beh > 0) & (beh - dist < gap)]] = 0
    far = np.zeros(PX * PX)
    far[where] = dist
    n, far = n.reshape(PX, PX), far.reshape(PX, PX)
    # only pixels in a 2 x 2 block of the same surface: a line one pixel wide is an edge, not a hole
    q = (n[:-1, :-1] > 0) & (n[:-1, :-1] == n[1:, :-1]) & (n[:-1, :-1] == n[:-1, 1:]) & (n[:-1, :-1] == n[1:, 1:])
    fy, fx = np.nonzero(q)
    if not len(fy):
        return []
    val = n[fy, fx]
    d = far[fy, fx]
    unit = np.full(len(d), v["ortho"] / PX) if v["ortho"] else 2 * math.tan(math.radians(v["fov"] / 2)) * d / PX
    o, x, y, z = (np.array(v[k]) for k in "oxyz")
    at = o + x * ((fx - PX / 2) * unit)[:, None] + y * ((PX / 2 - fy) * unit)[:, None] - z * d[:, None]
    key = np.column_stack([val, np.round(at / 2).astype(np.int64)])
    keys, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.ravel()
    cm2 = np.bincount(inv, unit * unit * 1e4)
    order = np.argsort(inv, kind="stable")
    ends = np.cumsum(np.bincount(inv))
    res = []
    for i, k in enumerate(keys):
        if cm2[i] < least:
            continue
        what = names.get((v["part"], int(k[0])))
        if what is None or any(w in what for w in skip) or opt.get("only", "") not in what:
            continue
        m = order[ends[i - 1] if i else 0 : ends[i]]
        res.append(((what, tuple(k[1:])), [cm2[i], v["view"], (fx[m].min(), fy[m].min(), fx[m].max(), fy[m].max()), np.median(at[m], 0)]))
    return res


with multiprocessing.Pool(2) as pool:
    for res in pool.imap_unordered(one, views, 8):
        for key, e in res:
            if key not in found or found[key][0] < e[0]:
                found[key] = e

by = collections.defaultdict(list)
for (what, _), e in found.items():
    if e[0] >= least:
        by[what].append(e)
rows = sorted(by.items(), key=lambda r: -max(e[0] for e in r[1]))
print(f"{len(rows)} surfaces show their back, {sum(len(r[1]) for r in rows)} places")
tiles = []
for what, es in rows[: int(opt.get("top", 60))]:
    es.sort(key=lambda e: -e[0])
    e = es[0]
    print("%8.0f cm2  %3d places  %s   at %.1f, %.1f, %.1f  %s" % (e[0], len(es), what, *e[3], e[1]))
    if "sheet" in opt:
        im = Image.open(f"{out}/{e[1]}.jpg")
        x0, y0, x1, y1 = e[2]
        r = max(x1 - x0, y1 - y0, 40) * 0.9
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        im = im.crop((int(mx - r), int(my - r), int(mx + r), int(my + r))).resize((300, 300))
        ImageDraw.Draw(im).text((4, 4), what[-46:] + "\n%.0f cm2 x%d" % (e[0], len(es)), fill=(255, 255, 0))
        tiles.append(im)
if tiles:
    w = 6
    s = Image.new("RGB", (300 * w, 300 * math.ceil(len(tiles) / w)))
    for i, t in enumerate(tiles):
        s.paste(t, (i % w * 300, i // w * 300))
    s.save(opt["sheet"], quality=85)
