"""Writes what the sculpts decided into the game's scripts: the hollow in the
crest and the way up. Run it after wave.py and inside.py.

    python3 tools/unfallen/place.py
"""
import json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
CODE = os.path.join(HERE, "..", "..", "scripts", "beyond", "unfallen")


def swap(name, rules):
    path = os.path.join(CODE, name)
    s = open(path).read()
    for old, new in rules:
        s, n = re.subn(old, lambda _: new, s, count=1, flags=re.S)
        assert n == 1, old
    open(path, "w").write(s)


x, y, z = json.load(open("/tmp/unfallen/spots.json"))["crest"]
way = [p.strip().rstrip(",") for p in open("/tmp/unfallen/path.txt") if p.strip()]
rows = ",\n".join("\t" + ", ".join(way[i:i + 4]) for i in range(0, len(way), 4))
swap("unfallen.gd", [(r"const CREST := Vector3\([^)]*\)", "const CREST := Vector3(%.1f, %.1f, %.1f)" % (x, y, z))])
swap("unfallen_crest.gd", [(r"const WAY: Array\[Vector3\] = \[\n.*?\]\n", "const WAY: Array[Vector3] = [\n" + rows + "]\n"),
                           (r"const LANDING := Vector3\([^)]*\)", "const LANDING := Vector3(%.1f, %.1f, %.1f)" % (x, y + 1.4, z + 6.9))])
print("crest", x, y, z, "way", len(way))
