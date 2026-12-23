#!/usr/bin/env bash
# Direct3D 12 against Vulkan on Noah's PC, same build, same views, warm caches.
# Separate clone only (%TEMP%\wall-perf\vmain, updated to the game folder's main,
# read-only). Each driver keeps its own APPDATA so its shader store stays warm.
# One warm-up run per driver, then 3 rounds alternating. ~25 min.
#   GODOT=/c/Godot/Godot_v4.8-stable_win64.exe bash run_drivers.sh
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
GAME="${GAME:-/c/Users/noahm/OneDrive/Documents/the-wall}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/drivers"; mkdir -p "$R"
rm -f "$W/STOP"
git -C "$W/repo" fetch -q "$GAME" main && git -C "$W/vmain" checkout -qf --detach "${REV:-b28d81a7}" || { echo "checkout failed"; exit 1; }
cp "$HERE/gpu_probe.gd" "$W/vmain/tests/gpu_probe.gd"
cd "$W/vmain" && echo "main $(git log -1 --format=%h)"
mkdir -p "$R/ud_import"; APPDATA="$(cygpath -w "$R/ud_import")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
run() {  # run <driver> <tag> <scene args...>
	local d=$1 t=$2; shift 2
	[ -e "$W/STOP" ] && { echo "== $d $t SKIPPED (PC in use)"; return; }
	mkdir -p "$R/ud_$d"; local o="$R/${d}_$t"; mkdir -p "$o"
	APPDATA="$(cygpath -w "$R/ud_$d")" timeout 400 "$GODOT" --path . --rendering-driver "$d" --audio-driver Dummy \
		--windowed --resolution 1920x1080 --position 12000,12000 --script res://tests/gpu_probe.gd -- \
		"--out=$(cygpath -m "$o")" "$@" >"$o/log.txt" 2>&1
	echo "== $d $t (exit $?)"; grep -a -E '^(SHOT|WHERE|FX)' "$o/log.txt"
}
for d in d3d12 vulkan; do run $d warm_town --scene=outpost --hour=14 --view=town:0,-20,1.7,0,-3; done
for i in 1 2 3; do
	for d in d3d12 vulkan; do
		run $d town$i --scene=outpost --hour=14 --view=town:0,-20,1.7,0,-3 --view=overlook:0,30,25,0,-15
		run $d beyond$i --scene=beyond --hour=14 --cpu=1
	done
done
