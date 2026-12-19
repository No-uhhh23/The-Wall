#!/usr/bin/env bash
# Runs the headless tests, two at a time, each with its own empty user:// folder
# (so never Noah's saves). Prints one line per test, and failure lines only.
#   bash tests/qa_run.sh                      everything (parse check first)
#   bash tests/qa_run.sh combat_test mob_test just these
#   PROJECT=<dir> OUT=<dir> JOBS=2 LIMIT=420 GODOT=<exe> bash tests/qa_run.sh
# PASS  exit 0, no script errors     ERRS  exit 0, but script errors were printed
# FAIL  exit code not 0              TIME  stopped at LIMIT seconds
# Full logs: $OUT/<test>.log. Seconds depend on what else the PC is doing.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PROJECT="${PROJECT:-$(dirname "$HERE")}"
export GODOT="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Temp/5d91f643-8a63-468f-81ef-50898a2b8a4b_Godot_v4.8-stable_win64.exe.zip.a4b/Godot_v4.8-stable_win64.exe}"
export OUT="${OUT:-${TMPDIR:-/tmp}/the-wall-qa/$(date +%m%d-%H%M%S)-$$}"
export LIMIT="${LIMIT:-420}"
JOBS="${JOBS:-2}"
[ -x "$GODOT" ] || { echo "Godot not found: set GODOT=<exe>"; exit 2; }
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"

run_one() {
	local t="$1" log="$OUT/$1.log" t0=$SECONDS code state errs
	# a new folder each run: leftovers would make a rerun differ
	local ud; ud="$(mktemp -d "$OUT/ud_$t.XXXX")"
	cd "$PROJECT" || return 1
	local fps=""   # simulated time, not real time: many times quicker
	case "$t" in mob_*|boss_*|squads_*) fps="--fixed-fps 60" ;; esac
	APPDATA="$(cygpath -w "$ud")" timeout -k 10 "$LIMIT" "$GODOT" --headless $fps --path . \
		--script "res://tests/$t.gd" >"$log" 2>&1 </dev/null
	code=$?
	errs=$(grep -cE 'SCRIPT ERROR|Parse Error' "$log")
	if [ $code = 124 ] || [ $code = 137 ]; then state=TIME
	elif [ $code != 0 ]; then state=FAIL
	elif [ "$errs" != 0 ]; then state=ERRS
	else state=PASS; fi
	{
		printf '%s %-24s %4ss exit %s, %s script errors\n' "$state" "$t" $((SECONDS - t0)) "$code" "$errs"
		[ $state = PASS ] || grep -E -A1 'SCRIPT ERROR|Parse Error|FAIL|^ *(BAD|MISSING|WRONG)' "$log" |
			grep -v '^--' | awk '!seen[$0]++' | cut -c1-220 | head -12 | sed 's/^/     /'
	} | tee "$OUT/$t.result"
}
export -f run_one

if [ $# -gt 0 ]; then
	tests=("$@")
else
	# art_style_test needs a renderer; everything named *_test otherwise runs headless
	tests=(qa_parse)
	for f in "$PROJECT"/tests/*_test.gd "$PROJECT"/tests/cave_guard_check.gd; do
		n="$(basename "$f" .gd)"
		[ "$n" = art_style_test ] || tests+=("$n")
	done
fi
printf '%s\n' "${tests[@]%.gd}" | xargs -P "$JOBS" -I{} bash -c 'run_one {}'
bad=0
for t in "${tests[@]%.gd}"; do grep -q '^PASS' "$OUT/$t.result" 2>/dev/null || bad=$((bad + 1)); done
echo "qa_run: ${#tests[@]} tests, $bad not clean. Logs: $OUT"
[ $bad = 0 ]
