#!/bin/bash
# Two copies of the game play together on this computer (tests/together_test.gd), without graphics, each with a save
# folder of its own. Needs an imported project. Exit code 0 or 1. All of it takes longer than ten minutes: run it in four
# goes, one after the other (both use the same ports): TOGETHER_PARTS=town,beyond,drop, =share, =folk,quest and =fight,hand,leave
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-godot}
OUT=$(mktemp -d)
export TOGETHER_DIR="$OUT/words"
mkdir -p "$TOGETHER_DIR" "$OUT/host" "$OUT/guest"
for who in host guest; do
	XDG_DATA_HOME="$OUT/$who" timeout 560 "$GODOT" --headless --path . --script res://tests/together_test.gd -- --$who > "$OUT/$who.log" 2>&1 &
done
wait 2>/dev/null
bad=0
for who in host guest; do
	grep -a "^\[together\]" "$OUT/$who.log" | { [ -n "$VERBOSE" ] && cat || grep -a "FAIL\|PASSED"; }
	grep -aq "^\[together\] $who PASSED" "$OUT/$who.log" || bad=1
done
if [ $bad = 0 ]; then echo "TOGETHER PASSED"; rm -rf "$OUT"; else echo "TOGETHER FAILED (full logs: $OUT)"; fi
exit $bad
