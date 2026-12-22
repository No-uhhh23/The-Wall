#!/bin/bash
# Things and creatures of the town stories (town_things.py) into models/quest/<id>.res.
#   bash tools/sculpt/bake_town_things.sh                 all of them (a couple of minutes)
#   bash tools/sculpt/bake_town_things.sh glow_jar   just one
# Needs python with numpy, scipy and scikit-image. No window, no sound.
set -e
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
G="${GODOT:-godot}"
T="$(mktemp -d)"
mkdir -p "$T/p"
echo 'config_version=5' > "$T/p/project.godot"
cp tools/sculpt/bake_mob.gd "$T/p/"
export OPENBLAS_NUM_THREADS=1
"${PYTHON:-python3}" tools/sculpt/town_things.py "$T/in" "$@"
"$G" --headless --path "$T/p" --script res://bake_mob.gd -- "$T/in" "$PWD/models/quest" | grep -v '^Godot\|^$'
rm -rf "$T"
