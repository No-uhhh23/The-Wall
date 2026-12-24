#!/usr/bin/env python3
"""Writes shaders of another commit as single files, for tests/shader_cost.gd --with=DIR.
   tools/flat_shaders.py COMMIT OUTDIR scenes/outpost/materials/town_ground.gdshader ..."""
import pathlib, re, subprocess, sys

commit, out = sys.argv[1], pathlib.Path(sys.argv[2])


def flat(path):
    text = subprocess.run(["git", "show", f"{commit}:{path}"], check=True, capture_output=True, text=True).stdout
    return re.sub(r'^\s*#include "res://([^"]+)".*$', lambda m: flat(m[1]), text, flags=re.M)


out.mkdir(parents=True, exist_ok=True)
for p in sys.argv[3:]:
    (out / pathlib.Path(p).name).write_text(flat(p))
