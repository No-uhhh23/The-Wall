#!/usr/bin/env bash
# Loading thread: keep-the-land prototype (PR 273 at ${KEEP_AT:-82997985}, critic-passed), kept vs today's way. Real drawing,
# same warm COPY of the saves for both. Separate clone (worktree vkp). ~25 min.
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/keep"; mkdir -p "$R"
K="$W/vkp"
[ -d "$K" ] || git -C "$W/repo" worktree add -qf --detach "$K" HEAD || exit 2
cd "$K" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git "${KEEP_AT:-82997985}" 2>/dev/null || git fetch -q https://github.com/No-uhhh23/The-Wall.git claude/keep-beyond-proto-1797997454 || exit 2
git checkout -qf --detach ${KEEP_AT:-82997985} || exit 2
echo "keep proto $(git log -1 --format=%h)"
[ -d .godot ] || cp -r "$W/vmain/.godot" .godot; rm -f .godot/global_script_class_cache.cfg
mkdir -p "$R/imp"; APPDATA="$(cygpath -w "$R/imp")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
: "${WARM:?set WARM to an earlier TEST user folder that has a save, never the real APPDATA}"
for mode in kept today; do
	rm -rf "$R/ud"; cp -r "$WARM" "$R/ud"   # the same warm copy for both
	if [ $mode = kept ]; then export KEEP_BEYOND=1; else unset KEEP_BEYOND; fi
	APPDATA="$(cygpath -w "$R/ud")" timeout 1200 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --rendering-driver "${DRIVER:-vulkan}" --script res://tests/load_stall_test.gd -- --only=keep --trips=3 --town-frames --top=1 --limit=0 --max=150 \
		>"$R/${mode}_${DRIVER:-vulkan}.txt" 2>&1
	echo "== $mode (exit $?)"; grep -a -E "^(KEEP|LOAD keep)" "$R/${mode}_${DRIVER:-vulkan}.txt"
done
