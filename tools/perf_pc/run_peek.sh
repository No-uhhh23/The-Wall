#!/bin/bash
# Does the hidden 3D view behind the loading screen (load_peek.gd) take the long stop out of the
# first 3D frame, and is there one of its own at the first look over the cliff? About 22 minutes.
#   GODOT=/c/Godot/Godot_v4.8-stable_win64.exe OUT=<log folder> bash tools/perf_pc/run_peek.sh
# Run from a clone that has been imported. Never uses Noah's saves: each way has a user folder of its own.
# Vulkan (the project's own setting), a window off the screen, no sound.
set -u
: "${GODOT:?}" "${OUT:?}"
mkdir -p "$OUT"
one() {   # name, user folder, extra
	case " ${WANT:-$1} " in *" $1 "*) ;; *) return ;; esac   # WANT="2_new_first 4_new_second": only those
	APPDATA="$(cygpath -w "$OUT/$2")" timeout 560 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 --position 12000,12000 \
		--script res://tests/stop_hunt.gd -- --only=${4:-cliff,town} --leg=15 --ms=60 $3 > "$OUT/$1.log" 2>&1
	echo "== $1, exit $?"
	grep -a "^PEEK\|^HUNT\|^SUM\|SCRIPT ERROR\|SHADER ERROR\|LOAD PHASE" "$OUT/$1.log" | cut -c1-330
	echo "longest with the loading screen up:"; grep -a "^STOP.*(curtain)" "$OUT/$1.log" | sort -k2 -nr | head -3 | cut -c1-200
	echo "longest of all:"; grep -a "^STOP" "$OUT/$1.log" | sort -k2 -nr | head -6 | cut -c1-260
}
mkdir -p "$OUT/ud_old" "$OUT/ud_new"
one 1_old_first ud_old --no-peek
one 2_new_first ud_new ""
one 3_old_second ud_old --no-peek
one 4_new_second ud_new ""
one 5_old_third ud_old --no-peek
one 6_new_third ud_new ""
# there and back once: the rides are short, the loads are what counts
one 7_old_beyond ud_old --no-peek beyond
one 8_new_beyond ud_new "" beyond
