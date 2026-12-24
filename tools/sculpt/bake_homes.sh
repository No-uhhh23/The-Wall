#!/bin/bash
# Homes of the creatures of the round land (homes.py) into models/homes/<id>.res.
#   bash tools/sculpt/bake_homes.sh                 all of them (a couple of minutes)
#   bash tools/sculpt/bake_homes.sh lynx_den     just one
# Needs python with numpy, scipy and scikit-image. No window, no sound.
set -e
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
G="${GODOT:-godot}"
T="$(mktemp -d)"
mkdir -p "$T/p"
echo 'config_version=5' > "$T/p/project.godot"
cp tools/sculpt/bake_mob.gd "$T/p/"
export OPENBLAS_NUM_THREADS=1
"${PYTHON:-python3}" tools/sculpt/homes.py "$T/in" "$@"
"$G" --headless --path "$T/p" --script res://bake_mob.gd -- "$T/in" "$PWD/models/homes" | grep -v '^Godot\|^$'
rm -rf "$T"
