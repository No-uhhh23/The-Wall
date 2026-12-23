#!/usr/bin/env bash
# Loading thread: homestead spot after trip 2, kept vs off, Vulkan, 3 each alternating.
# PR 273 (KEEP_AT, default 82997985) in worktree vkp; fresh copy of a Vulkan-warm TEST folder each run. ~35 min.
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/homestead"; mkdir -p "$R"
: "${WARM:?set WARM to a Vulkan-warm TEST user folder with a save, never the real APPDATA}"
cd "$W/vkp" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git "${KEEP_AT:-82997985}" 2>/dev/null || git fetch -q https://github.com/No-uhhh23/The-Wall.git claude/keep-beyond-proto-1797997454
git checkout -qf --detach "${KEEP_AT:-82997985}" || exit 2
echo "keep $(git log -1 --format=%h), vulkan"
for run in kept_1 off_1 kept_2 off_2 kept_3 off_3; do
	while tasklist 2>/dev/null | grep -i godot | grep -v -q "$$" && [ -n "$(tasklist //FI "IMAGENAME eq Godot*" 2>/dev/null | grep -i godot)" ]; do sleep 20; done
	rm -rf "$R/ud"; cp -r "$WARM" "$R/ud"
	if [ "${run%_*}" = kept ]; then export KEEP_BEYOND=1; else unset KEEP_BEYOND; fi
	APPDATA="$(cygpath -w "$R/ud")" timeout 900 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --rendering-driver vulkan --script res://tests/load_stall_test.gd -- --only=keep --trips=2 \
		--town-frames --top=1 --limit=0 --max=150 >"$R/$run.txt" 2>&1
	echo "== $run (exit $?) $(date +%H:%M:%S)"; grep -a -E "outpost, after trip 2|^KEEP.*outpost.*2|LOAD keep trip 2" "$R/$run.txt" | cut -c1-400
done
