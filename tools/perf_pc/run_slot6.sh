#!/usr/bin/env bash
# Slot 6: homestead spot kept/off x3 (loading thread), Thornwatch on PR 322 cold + later and
# first_draw --crowd=3000 (land thread). Vulkan, separate clone, test folders only. ~50 min.
#   cd "$TEMP/wall-perf" && WARM=<Vulkan-warm test folder> bash tools/run_slot6.sh
set -u
export GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/slot6"; mkdir -p "$R"
stamp() { echo "#### $1 $(date +%H:%M:%S)"; }
stamp "1 homestead"; bash "$HERE/run_homestead.sh"; cp -r "$W/results/homestead" "$R/homestead"; rm -rf "$R/homestead/ud"
stamp "2 Thornwatch PR 322"
AT=a83067f2; F="$W/results/first_look_$AT"; rm -rf "$F"; mkdir -p "$F"
cd "$W/vfl" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git claude/project-thread-jg1wfz && git checkout -qf --detach $AT || exit 2
echo "at $(git log -1 --format=%h), vulkan"
mkdir -p "$F/imp"; APPDATA="$(cygpath -w "$F/imp")" timeout 900 "$GODOT" --path . --headless --import >"$F/import.txt" 2>&1
for n in cold later; do
	mkdir -p "$F/ud"
	APPDATA="$(cygpath -w "$F/ud")" timeout 400 "$GODOT" --path . --rendering-driver vulkan --audio-driver Dummy --windowed \
		--resolution 1920x1080 --position 12000,12000 --script res://tests/ride_probe.gd -- --from=816,1500 --to=816,900 \
		--speed=16 --seconds=40 >"$F/ride_$n.txt" 2>&1
	echo "== $n (exit $?)"; grep -a -E '^(RIDE|\[stall\])' "$F/ride_$n.txt" | cut -c1-700
done
stamp "3 first draw --crowd=3000"
mkdir -p "$F/ud_fd"
APPDATA="$(cygpath -w "$F/ud_fd")" timeout 600 "$GODOT" --path . --rendering-driver vulkan --audio-driver Dummy --windowed \
	--resolution 1920x1080 --position 12000,12000 --script res://tests/first_draw.gd -- --crowd=3000 >"$F/first_draw_crowd.txt" 2>&1
echo "== first draw crowd (exit $?)"; grep -a -E '^(FIRST DRAW|RESULT)' "$F/first_draw_crowd.txt"
cp -r "$F" "$R/"; rm -rf "$R/first_look_$AT"/ud* "$R/first_look_$AT/imp"
stamp "done"
