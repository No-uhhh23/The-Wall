#!/bin/bash
# The full playtest (tests/playtest.gd): new game, town, fight, beyond, dying,
# save and reload. No graphics, a save folder of its own. Prints a few lines
# and ends with PLAYTEST PASSED or PLAYTEST FAILED (exit code 0 or 1).
#   tools/playtest.sh                 everything
#   tools/playtest.sh --skip-intro    without the climb and the tour, to look into a failure
# GODOT=path if `godot` is not on the PATH.
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-godot}
OUT=$(mktemp -d)
export XDG_DATA_HOME="$OUT/data"
mkdir -p "$XDG_DATA_HOME"
bad=0

if ! timeout 1800 "$GODOT" --headless --import > "$OUT/import.log" 2>&1; then
	echo "[playtest] FAIL  import ended with an error"; bad=1
fi

run() {
	{ timeout "$2" "$GODOT" --headless --fixed-fps 60 --path . --script res://tests/playtest.gd -- $3 > "$OUT/$1.log" 2>&1; } 2>/dev/null
	grep -a "^\[playtest\]" "$OUT/$1.log" | grep -v "PART PASSED" | cut -c1-400 | head -40
	if ! grep -aq "^\[playtest\] PART PASSED" "$OUT/$1.log"; then
		bad=1
		grep -aq "^\[playtest\] [0-9]* FAILED" "$OUT/$1.log" || { echo "[playtest] FAIL  $1: crashed or hung, last lines:"; tail -n 8 "$OUT/$1.log" | cut -c1-300; }
	fi
}
# Weapon models older than their code are shaped while the game runs, 25 to 55 ms each: tests/weapons_bake.gd makes them.
{ timeout 300 "$GODOT" --headless --path . --script res://tests/weapons_bake.gd -- check > "$OUT/weapons.log" 2>&1; } 2>/dev/null &
run play 2400 $1
wait
if ! grep -aq "^weapons_bake: .* 0 problems" "$OUT/weapons.log"; then
	echo "[playtest] FAIL  weapon models: $(grep -am1 "^FAIL\|^weapons_bake" "$OUT/weapons.log" | cut -c1-200)"; bad=1
fi
[ -f "$XDG_DATA_HOME/godot/app_userdata/The Wall/playtest.json" ] && run reload 900 --reload

if [ $bad = 0 ]; then echo "PLAYTEST PASSED"; rm -rf "$OUT"; else echo "PLAYTEST FAILED (full logs: $OUT)"; fi
exit $bad
