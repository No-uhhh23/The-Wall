#!/bin/bash
# Monster bodies (beasts_*.py) into models/mobs/<id>.res.
#   bash tools/sculpt/bake_mobs.sh                 all of them (a couple of minutes)
#   bash tools/sculpt/bake_mobs.sh magma_hound     just one
# Needs python with numpy, scipy and scikit-image. No window, no sound.
set -e
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
G="${GODOT:-godot}"
T="$(mktemp -d)"
mkdir -p "$T/p"
echo 'config_version=5' > "$T/p/project.godot"
cp tools/sculpt/bake_mob.gd "$T/p/"
export OPENBLAS_NUM_THREADS=1
"${PYTHON:-python3}" tools/sculpt/monsters.py "$T/in" "$@"
"$G" --headless --path "$T/p" --script res://bake_mob.gd -- "$T/in" "$PWD/models/mobs" | grep -v '^Godot\|^$'
rm -rf "$T"
