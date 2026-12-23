#!/usr/bin/env bash
# Fourth PC slot (Dec 23): town re-time (PR 264, 266), rides beyond (PRs 252, 258, 266, 269),
# Vulkan first-sight store test (freeze thread, worktree vfs at 9910bb92). Separate clone only. ~25 min.
#   GODOT=/c/Godot/Godot_v4.8-stable_win64.exe bash run_slot4.sh
set -u
export GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/slot4"; mkdir -p "$R"
T0=$SECONDS; stamp() { echo "#### $1 ($((SECONDS - T0)) s)"; }
quiet() {  # waits up to 5 min while another Godot (not started by this script) runs
	local n i
	for i in $(seq 1 30); do
		n=$(tasklist //FI "IMAGENAME eq Godot*" 2>/dev/null | grep -ci godot)
		[ "$n" = 0 ] && return 0
		echo "(another Godot is running, waiting)"; sleep 10
	done; echo "(still busy: numbers below may be spoiled)"
}
stamp "1 town CPU"
quiet; bash "$HERE/run_town_cpu.sh" 2>&1 | tee "$R/town_cpu.txt"
cp -r "$W/results/town_cpu" "$R/town_cpu_logs" 2>/dev/null

stamp "2 rides beyond"
cd "$W/vmain" || exit 2
echo "main $(git log -1 --format=%h)"
ride() {  # ride <name> <user folder> <args>
	local n=$1 u=$2; shift 2
	mkdir -p "$R/$u"; quiet
	APPDATA="$(cygpath -w "$R/$u")" timeout 400 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --script res://tests/ride_probe.gd -- "$@" >"$R/ride_$n.txt" 2>&1
	echo "== ride $n (exit $?, $((SECONDS - T0)) s)"
	grep -a -v -E '^(WARNING| +at:)' "$R/ride_$n.txt" | tail -45 | cut -c1-300
}
ride warmup ud_ride --from=0,1500 --to=0,1450 --speed=16 --seconds=8
ride gate1 ud_ride --from=0,1500 --to=-1000,-3000 --speed=16 --seconds=40
ride thornwatch ud_ride --from=816,1500 --to=816,900 --speed=16 --seconds=40
ride lake ud_ride --from=-700,300 --to=-2500,300 --speed=16 --seconds=40

stamp "3 Vulkan first-sight store"
cd "$W/vfs" || exit 2
git checkout -qf --detach 9910bb92 2>/dev/null || { git fetch -q https://github.com/No-uhhh23/The-Wall.git 9910bb92 && git checkout -qf --detach FETCH_HEAD; } || exit 2
echo "vfs $(git log -1 --format=%h)"
quiet; OUT="$R/first_sight_vulkan" bash "$HERE/run_first_sight_vulkan.sh" 2>&1 | tee "$R/first_sight_vulkan.txt"
stamp "done; logs in $(cygpath -w "$R")"
