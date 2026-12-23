#!/usr/bin/env bash
# Where the town's 17 ms frame goes on Noah's PC (graphics card ~11 ms, so the processor
# is the limit): scripts / physics / render submission per view, and what fewer sun
# shadow passes would save in frame time as well as GPU. Separate clone only. ~8 min.
#   GODOT=/c/Godot/Godot_v4.8-stable_win64.exe bash run_town_cpu.sh
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/town_cpu"; mkdir -p "$R/ud" "$R/imp"
cd "$W/vmain" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git main || exit 2
git checkout -qf --detach FETCH_HEAD || exit 2
echo "main $(git log -1 --format=%h)"
cp "$HERE/gpu_probe.gd" tests/gpu_probe.gd
APPDATA="$(cygpath -w "$R/imp")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
for i in 1 2; do
	APPDATA="$(cygpath -w "$R/ud")" timeout 500 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --script res://tests/gpu_probe.gd -- "--out=$(cygpath -m "$R/run$i")" --scene=outpost --hour=14 \
		--view=town:0,-20,1.7,0,-3 --view=overlook:0,30,25,0,-15 --cpu=1 --fx=1 >"$R/run$i.txt" 2>&1
	echo "== run $i (exit $?)"; grep -a -E '^(SHOT|WHERE|FX)' "$R/run$i.txt"
done
