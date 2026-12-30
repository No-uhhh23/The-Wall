#!/usr/bin/env bash
# The loading bot: plays every kind of load (cold town, trip beyond, home, again, death),
# times each and counts the frames the loading screen stood still, and FAILS when a load
# got longer or less smooth than the baseline for this machine.
#   tools/loading_bot.sh                 compare with tools/loading_baseline/$MACHINE.txt
#   tools/loading_bot.sh --save          write that baseline from this run (after a real gain)
#   MACHINE=pc RENDER=1 tools/loading_bot.sh    on Noah's PC, drawn with Vulkan (sees the graphics card)
# Env: GODOT (default godot), MACHINE (default cloud), RENDER=1 for a window, KEEP=dir to keep the user folder.
# Each run starts from a copy of USERDIR (default: an empty folder = first start after an install).
# Exit 0 = no worse, 1 = worse (lines start with WORSE), 2 = a load did not arrive.
set -u
GODOT="${GODOT:-godot}"
MACHINE="${MACHINE:-cloud}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE="$HERE/tools/loading_baseline/$MACHINE.txt"
TMP="$(mktemp -d)"
UD="$TMP/ud"; mkdir -p "$UD"
[ -n "${USERDIR:-}" ] && cp -r "$USERDIR/." "$UD/"
args=(--path "$HERE" --audio-driver Dummy)
if [ "${RENDER:-0}" = 1 ]; then args+=(--rendering-driver vulkan --windowed --resolution 1920x1080); else args+=(--headless); fi
run() {  # run <log> <only>
	XDG_DATA_HOME="$UD" APPDATA="$UD" timeout 1500 "$GODOT" "${args[@]}" --script res://tests/load_stall_test.gd -- \
		--only="$2" --limit=0 --top=3 --max=600 --no-sleep >"$1" 2>&1
}
run "$TMP/bot.log" continue,beyond
# one line per load: name|seconds|frames over 50 ms|worst frame ms
grep -a '^LOAD [^ ]' "$TMP/bot.log" | grep -v 'first .* in play' | sed -E 's/^LOAD (.*): ([0-9.]+) s(  DID NOT ARRIVE)?, [0-9]+ frames, over 33 ms: [0-9]+, over 50 ms: ([0-9]+), worst ([0-9]+) ms.*/\1|\2|\4|\5|\3/' >"$TMP/now.txt"
grep -a 'SCRIPT ERROR' "$TMP/bot.log" | sort | uniq -c | head -5
echo "loading bot ($MACHINE): load | seconds | frames over 50 ms | worst frame"
status=0
while IFS='|' read -r name s o w bad; do
	line="$(printf '  %-46s %6.1f s %5d %6d ms' "$name" "$s" "$o" "$w")"
	[ -n "$bad" ] && { echo "$line  DID NOT ARRIVE"; status=2; continue; }
	b="$( [ -f "$BASE" ] && grep -F "$name|" "$BASE" | head -1)"
	if [ -z "$b" ]; then echo "$line  (no baseline)"; continue; fi
	IFS='|' read -r _ bs bo bw _ <<<"$b"
	why=""
	awk -v a="$s" -v b="$bs" 'BEGIN{exit !(a > b*1.15 + 3)}' && why+=" longer (was ${bs} s)"
	awk -v a="$o" -v b="$bo" 'BEGIN{exit !(a > b*1.5 + 5)}' && why+=" more stuck frames (was $bo)"
	awk -v a="$w" -v b="$bw" 'BEGIN{exit !(a > b*1.5 + 60)}' && why+=" worse worst frame (was $bw ms)"
	if [ -n "$why" ]; then echo "WORSE$line:$why"; [ $status = 0 ] && status=1; else echo "$line  ok (was $bs s, $bo, $bw ms)"; fi
done <"$TMP/now.txt"
[ -s "$TMP/now.txt" ] || { echo "no loads measured, log: $TMP/bot.log"; exit 2; }
if [ "${1:-}" = --save ]; then cp "$TMP/now.txt" "$BASE"; echo "baseline saved: $BASE"; fi
echo "full log: $TMP/bot.log"
[ -n "${KEEP:-}" ] && cp -r "$UD" "$KEEP"
exit $status
