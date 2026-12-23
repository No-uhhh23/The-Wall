#!/usr/bin/env bash
# What makes the game stand still on a real graphics card. Run from the clone's root
# (%TEMP%\wall-perf). Uses its own empty APPDATA; never touches the game folder or saves.
#   GODOT=<Godot 4.8 exe> bash run_stop_hunt.sh        about 25-30 min; --quick: about 12
# 1-2: Direct3D 12 (what the game uses now), first and second run. 3-4: Vulkan, the same.
# 5: Direct3D 12 again with a second Godot open, like playing with the editor open: Windows
#    is said to lock its store of prepared shaders then.
set -u
GODOT="${GODOT:?set GODOT to the Godot 4.8 exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${OUT:-$PWD/stop_hunt_results}"; mkdir -p "$OUT"
[ -f tests/stop_hunt.gd ] || cp "$HERE/stop_hunt.gd" tests/
LEG=20; [ "${1:-}" = "--quick" ] && LEG=8
hunt() {  # hunt <name> <driver> <user folder>
	mkdir -p "$OUT/$3"
	APPDATA="$(cygpath -w "$OUT/$3")" timeout 600 "$GODOT" --path . --rendering-driver "$2" --audio-driver Dummy \
		--windowed --resolution 1920x1080 --position 12000,12000 \
		--script res://tests/stop_hunt.gd -- --leg=$LEG >"$OUT/$1.log" 2>&1
	echo "== $1 (exit $?)"; grep -a -E '^(HUNT|SUM|STUCK)' "$OUT/$1.log"
	grep -a '^STOP' "$OUT/$1.log" | sort -k2 -n -r | head -12 | cut -c1-400
}
hunt 1_d3d12_first  d3d12  ud_d3d
hunt 2_d3d12_second d3d12  ud_d3d
hunt 3_vulkan_first  vulkan ud_vk
hunt 4_vulkan_second vulkan ud_vk
# the second Godot: the title screen of the same clone, off screen
APPDATA="$(cygpath -w "$OUT/ud_other")" "$GODOT" --path . --rendering-driver d3d12 --audio-driver Dummy --windowed --resolution 320x180 --position 12000,12000 >/dev/null 2>&1 &
OTHER=$!
sleep 25
hunt 5_d3d12_beside_another_godot d3d12 ud_d3d
kill "$OTHER" 2>/dev/null   # only the one started above
echo "logs: $OUT"
