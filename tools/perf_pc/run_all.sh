#!/usr/bin/env bash
# Every PC measurement of Dec 23, one after the other, in the separate clone
# %TEMP%\wall-perf. Never the game folder, never the real saves: runs that need a
# save get a COPY of the user folder as their APPDATA. Closes only what it starts.
#   GODOT=/c/Godot/Godot_v4.8-stable_win64.exe bash run_all.sh
set -u
export GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"
R="$W/results"; mkdir -p "$R"
T0=$SECONDS
stamp() { echo "#### $1 ($((SECONDS - T0)) s)"; }

stamp "1 graphics card: PR 112 vs main (town, beyond, fight, effect costs)"
LIMIT=200 bash "$HERE/run_compare.sh" 2>&1 | tee "$R/compare.txt"

M="$W/vmain"; cd "$M" || exit 2
cp "$HERE/stop_hunt.gd" tests/ 2>/dev/null
SAVES="$(cygpath -u "$APPDATA")/Godot"
copy_saves() {  # copy_saves <dir>: a fresh copy of the player's user folder
	rm -rf "$1"; mkdir -p "$1"; cp -r "$SAVES" "$1/Godot"
}
stamp "2 loading: continue + beyond, cold then warm (loading thread)"
copy_saves "$R/ud_load"
for k in cold warm; do
	APPDATA="$(cygpath -w "$R/ud_load")" timeout 900 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --script res://tests/load_stall_test.gd -- --only=continue,beyond --top=8 --limit=0 --totals \
		>"$R/load_$k.txt" 2>&1
	echo "== load $k (exit $?, $((SECONDS - T0)) s)"
	grep -a -E 'LOAD PHASE|TOTAL|job|stall|STALL|Hz|refresh|FAIL|ERROR' "$R/load_$k.txt" | cut -c1-300 | head -80
done

stamp "3 rides beyond (land thread)"
copy_saves "$R/ud_ride"
ride() {  # ride <name> <args>
	local n=$1; shift
	APPDATA="$(cygpath -w "$R/ud_ride")" timeout 400 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --script res://tests/ride_probe.gd -- "$@" >"$R/ride_$n.txt" 2>&1
	echo "== ride $n (exit $?, $((SECONDS - T0)) s)"
	grep -a -v -E '^(WARNING| +at:)' "$R/ride_$n.txt" | tail -45 | cut -c1-300
}
ride gate1 --from=0,1500 --to=-1000,-3000 --speed=16 --seconds=40
ride thornwatch --from=816,1500 --to=816,900 --speed=16 --seconds=40
ride lake --from=-700,300 --to=-2500,300 --speed=16 --seconds=40
ride gate2 --from=0,1500 --to=-1000,-3000 --speed=16 --seconds=40

stamp "4 stop hunt: D3D12 vs Vulkan shader store (freeze thread)"
OUT="$R/stop_hunt" bash "$HERE/run_stop_hunt.sh" ${HUNT:-} 2>&1 | tee "$R/stop_hunt.txt"
stamp "done; everything is in $(cygpath -w "$R")"
