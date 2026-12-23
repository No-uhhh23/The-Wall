#!/usr/bin/env bash
# Does FirstSight (scripts/essentials/first_sight.gd) take the long stops away on a real graphics card,
# and does the title stay smooth meanwhile? Run from the root of a clone on branch claude/project-thread-ctjbbs
# (imported once with --headless --import). Uses its own empty APPDATA.
#   GODOT=<Godot 4.8 exe> bash run_first_sight.sh       about 5-10 min
# Windows and the driver keep prepared shaders per program, so "fresh" runs use renamed copies of Godot
# in the results folder: like a first start after an update.
set -u
GODOT="${GODOT:?set GODOT to the Godot 4.8 exe}"
OUT="${OUT:-$PWD/first_sight_results}"; mkdir -p "$OUT"
run() {  # run <name> <exe> <args...>
	local name=$1 exe=$2; shift 2
	mkdir -p "$OUT/ud_$name"
	APPDATA="$(cygpath -w "$OUT/ud_$name")" timeout 400 "$exe" --path . --rendering-driver d3d12 --audio-driver Dummy \
		--windowed --resolution 1920x1080 --position 12000,12000 \
		--script res://tests/first_sight_test.gd -- "$@" >"$OUT/$name.log" 2>&1
	echo "== $name (exit $?)"; grep -a -E '^(WAITED|SHOWN)|SCRIPT ERROR' "$OUT/$name.log"
}
STAMP=$(date +%s)
A="$OUT/godot_a_$STAMP.exe"; B="$OUT/godot_b_$STAMP.exe"
cp "$GODOT" "$A"; cp "$GODOT" "$B"
run fresh_without "$A" --every=2 --wait=10 --without
run fresh_with    "$B" --every=2 --wait=240
run again_with    "$B" --every=2 --wait=120
run again_without "$A" --every=2 --wait=10 --without
echo "logs: $OUT"
