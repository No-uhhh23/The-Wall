#!/bin/bash
# The mounts you can buy (steeds.py) into models/mounts/<id>.res.
#   bash tools/sculpt/bake_steeds.sh [ids]      (no ids: all of them)
# Needs python with numpy and scipy. No window, no sound.
set -e
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
G="${GODOT:-godot}"
T="$(mktemp -d)"
mkdir -p "$T/p" "$T/in"
echo 'config_version=5' > "$T/p/project.godot"
cp tools/sculpt/bake_mob.gd "$T/p/"
export OPENBLAS_NUM_THREADS=1
IDS=("$@")
[ ${#IDS[@]} = 0 ] && read -ra IDS <<< "$("${PYTHON:-python3}" -c 'import sys; sys.path.insert(0, "tools/sculpt"); import steeds; print(*steeds.RECIPES)')"
for id in "${IDS[@]}"; do "${PYTHON:-python3}" tools/sculpt/steeds.py "$T/in" "$id" & done
for job in $(jobs -p); do wait "$job"; done
"$G" --headless --path "$T/p" --script res://bake_mob.gd -- "$T/in" "$PWD/models/mounts" | grep -v '^Godot\|^$'
rm -rf "$T"
