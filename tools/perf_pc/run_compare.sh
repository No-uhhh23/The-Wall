#!/usr/bin/env bash
# One graphics-card comparison on Noah's PC: PR 112 (873bcd69) against the newest main
# the PC has. Runs ONLY in a separate clone at %TEMP%\wall-perf. Never writes to the game
# folder or the saves (each run gets its own empty APPDATA). Never closes any program.
# Needs Noah's fresh yes (Dec 22 card "Yes, when I've stopped playing") and The Wall closed.
#   GAME=/c/Users/noahm/OneDrive/Documents/the-wall GODOT=<exe> bash run_compare.sh
set -u
GAME="${GAME:-/c/Users/noahm/OneDrive/Documents/the-wall}"
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
W="$(cygpath -u "$TEMP")/wall-perf"
PROBE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/gpu_probe.gd"
OUT="$W/results"; mkdir -p "$OUT"
T0=$SECONDS

# 1. The separate copy: a clone of the game folder's history, two worktrees.
[ -d "$W/repo/.git" ] || git clone -q --no-checkout "$GAME" "$W/repo"
git -C "$W/repo" fetch -q "$GAME" main && git -C "$W/repo" update-ref refs/heads/pcmain FETCH_HEAD
for v in v112:873bcd69 vmain:pcmain; do
	d="$W/${v%%:*}"; rev="${v#*:}"
	if [ -d "$d" ]; then git -C "$d" clean -qfdx -e .godot; git -C "$d" checkout -qf --detach "$rev"
	else git -C "$W/repo" worktree add -qf --detach "$d" "$rev"; fi
	# Start from the game's import cache (read only) so only changed files reimport.
	[ -d "$d/.godot" ] || cp -r "$GAME/.godot" "$d/.godot"
	rm -f "$d/.godot/global_script_class_cache.cfg"
	cp "$PROBE" "$d/tests/gpu_probe.gd"
	echo "== import ${v%%:*} ($(git -C "$d" log -1 --format=%h))"
	timeout 600 "$GODOT" --path "$d" --headless --import >"$OUT/${v%%:*}_import.txt" 2>&1
done
echo "setup took $((SECONDS - T0)) s"

# 2. The runs: town, beyond the Wall, a fight (all monsters on one field), 1920x1080 window
#    off screen, the player's default settings (1080p cap, FSR 2, ambient occlusion Low).
run() {  # run <version> <name> <args...>
	local v=$1 n=$2; shift 2
	local o="$OUT/${v}_$n"; rm -rf "$o"; mkdir -p "$o/ud"
	APPDATA="$(cygpath -w "$o/ud")" timeout "${LIMIT:-200}" "$GODOT" --path "$W/$v" --audio-driver Dummy \
		--windowed --resolution 1920x1080 --position 12000,12000 --script res://tests/gpu_probe.gd -- \
		"--out=$(cygpath -m "$o")" "$@" >"$o/log.txt" 2>&1
	echo "== $v $n (exit $?, $((SECONDS - T0)) s)"
	grep -E '^(SHOT|WHERE|FX)' "$o/log.txt"
	grep -cE 'SCRIPT ERROR|SHADER ERROR|Parse Error' "$o/log.txt" | sed 's/^/errors: /'
}
for v in v112 vmain; do
	run $v town   --scene=outpost --hour=14 --view=town:0,-20,1.7,0,-3 --fx=1
	run $v beyond --scene=beyond  --hour=14 --cpu=1 --fx=1
	run $v fight  --scene=gallery --hour=14 --cpu=1 --fx=1
done
echo "total $((SECONDS - T0)) s; logs and pictures in $(cygpath -w "$OUT")"
