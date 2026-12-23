#!/usr/bin/env bash
# Land thread, PR 278 (merged, main >= 54665957): Thornwatch ride with cold caches, first-look on vs --no-first-look.
# Own worktree vfl, fresh test user folders, never the real saves. ~8 min.
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/first_look"; rm -rf "$R"; mkdir -p "$R"
K="$W/vfl"; [ -d "$K" ] || git -C "$W/repo" worktree add -qf --detach "$K" HEAD || exit 2
cd "$K" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git main || exit 2
git checkout -qf --detach FETCH_HEAD || exit 2
echo "main (>= 54665957) $(git log -1 --format=%h)"
[ -d .godot ] || cp -r "$W/vmain/.godot" .godot; rm -f .godot/global_script_class_cache.cfg
mkdir -p "$R/imp"; APPDATA="$(cygpath -w "$R/imp")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
for run in on: off:--no-first-look; do
	n=${run%%:*}; x=${run#*:}; mkdir -p "$R/ud_$n"
	APPDATA="$(cygpath -w "$R/ud_$n")" timeout 400 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --script res://tests/ride_probe.gd -- --from=816,1500 --to=816,900 --speed=16 --seconds=40 $x \
		>"$R/ride_$n.txt" 2>&1
	echo "== $n (exit $?)"; grep -a -E '^(RIDE|\[stall\])' "$R/ride_$n.txt" | cut -c1-400
done
