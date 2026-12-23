#!/usr/bin/env bash
# Third PC slot (Dec 23): town CPU breakdown, FirstSight test (branch claude/project-thread-ctjbbs),
# rides beyond on GitHub main (PR 260). Separate clone only, own APPDATA everywhere. ~35 min.
#   GODOT=/c/Godot/Godot_v4.8-stable_win64.exe bash run_slot3.sh
set -u
export GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/slot3"; mkdir -p "$R"
T0=$SECONDS; stamp() { echo "#### $1 ($((SECONDS - T0)) s)"; }

stamp "1 town CPU"
bash "$HERE/run_town_cpu.sh" 2>&1 | tee "$R/town_cpu.txt"

stamp "2 FirstSight"
F="$W/vfs"
if [ ! -d "$F" ]; then git -C "$W/repo" worktree add -qf --detach "$F" HEAD || exit 2; fi
cd "$F" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git claude/project-thread-ctjbbs || exit 2
git checkout -qf --detach FETCH_HEAD || exit 2
echo "first sight branch $(git log -1 --format=%h)"
[ -d .godot ] || cp -r "$W/vmain/.godot" .godot
rm -f .godot/global_script_class_cache.cfg
mkdir -p "$R/imp_fs"
APPDATA="$(cygpath -w "$R/imp_fs")" timeout 900 "$GODOT" --path . --headless --import >"$R/fs_import.txt" 2>&1
OUT="$R/first_sight" bash "$HERE/run_first_sight.sh" 2>&1 | tee "$R/first_sight.txt"
rm -f "$R"/first_sight/godot_*.exe

stamp "3 rides beyond (main with PR 260)"
cd "$W/vmain" || exit 2
echo "main $(git log -1 --format=%h)"
ride() {  # ride <name> <user folder> <args>
	local n=$1 u=$2; shift 2
	mkdir -p "$R/$u"
	APPDATA="$(cygpath -w "$R/$u")" timeout 400 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --script res://tests/ride_probe.gd -- "$@" >"$R/ride_$n.txt" 2>&1
	echo "== ride $n (exit $?, $((SECONDS - T0)) s)"
	grep -a -v -E '^(WARNING| +at:)' "$R/ride_$n.txt" | tail -45 | cut -c1-300
}
ride gate1_empty ud_ride --from=0,1500 --to=-1000,-3000 --speed=16 --seconds=40
ride gate1_filled ud_ride --from=0,1500 --to=-1000,-3000 --speed=16 --seconds=40
ride thornwatch ud_ride --from=816,1500 --to=816,900 --speed=16 --seconds=40
stamp "done; logs in $(cygpath -w "$R")"
