#!/usr/bin/env bash
# Land thread: Thornwatch ride, cold caches, first look on vs --no-first-look, then a later session in
# the first ride's folder. FL_AT (default 28ff6f61, PR 320), DRIVER (default vulkan). Worktree vfl. ~12 min.
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"; AT="${FL_AT:-28ff6f61}"; D="${DRIVER:-vulkan}"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/first_look_$AT"; rm -rf "$R"; mkdir -p "$R"
K="$W/vfl"; [ -d "$K" ] || git -C "$W/repo" worktree add -qf --detach "$K" HEAD || exit 2
cd "$K" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git "$AT" 2>/dev/null || git fetch -q https://github.com/No-uhhh23/The-Wall.git claude/project-thread-jg1wfz main
git checkout -qf --detach "$AT" || exit 2
echo "at $(git log -1 --format=%h), $D"
[ -d .godot ] || cp -r "$W/vmain/.godot" .godot; rm -f .godot/global_script_class_cache.cfg
mkdir -p "$R/imp"; APPDATA="$(cygpath -w "$R/imp")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
for run in on:ud_on: off:ud_off:--no-first-look later:ud_on:; do
	IFS=: read n u x <<<"$run"; mkdir -p "$R/$u"
	for i in $(seq 30); do tasklist 2>/dev/null | grep -qi "^godot" || break; echo "(other Godot running, waiting)"; sleep 20; done
	APPDATA="$(cygpath -w "$R/$u")" timeout 400 "$GODOT" --path . --rendering-driver "$D" --audio-driver Dummy --windowed \
		--resolution 1920x1080 --position 12000,12000 --script res://tests/ride_probe.gd -- --from=816,1500 --to=816,900 \
		--speed=16 --seconds=40 $x >"$R/ride_$n.txt" 2>&1
	echo "== $n (exit $?) $(date +%H:%M:%S)"; grep -a -E '^(RIDE|\[stall\])' "$R/ride_$n.txt" | cut -c1-600
done
