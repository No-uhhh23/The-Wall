#!/usr/bin/env bash
# Slot 4b: second start on each driver in the real game (stop hunt --quick, runs 2 and 4 matter),
# then pictures on both drivers. GitHub main in vmain. Separate clone only. ~30 min.
set -u
export GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/slot4b"; mkdir -p "$R"
cd "$W/vmain" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git main && git checkout -qf --detach FETCH_HEAD || exit 2
echo "main $(git log -1 --format=%h)"
mkdir -p "$R/imp"; APPDATA="$(cygpath -w "$R/imp")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
echo "#### stop hunt --quick"
OUT="$R/stop_hunt" bash "$HERE/run_stop_hunt.sh" --quick 2>&1 | tee "$R/stop_hunt.txt"
echo "#### driver pictures"
OUT="$R/driver_pictures" bash "$HERE/run_driver_pictures.sh" 2>&1 | tee "$R/driver_pictures.txt"
