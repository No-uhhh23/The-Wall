#!/usr/bin/env bash
# Land thread: does the Vulkan pipeline store make new things stall ("sort" 40-65 ms)? Warm Thornwatch
# rides with the store on / off (override.cfg), alternating. Worktree vfl on GitHub main. Test folder only. ~30 min.
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/pcache"; mkdir -p "$R"
cd "$W/vfl" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git main && git checkout -qf --detach FETCH_HEAD || exit 2
echo "main $(git log -1 --format=%h), vulkan"
mkdir -p "$R/imp"; APPDATA="$(cygpath -w "$R/imp")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
U="$R/ud"; mkdir -p "$U"
ride() {  # ride <name> <on|off>
	rm -f override.cfg
	[ "$2" = off ] && printf '[rendering]\nrendering_device/pipeline_cache/enable=false\n' > override.cfg
	for i in $(seq 30); do tasklist 2>/dev/null | grep -qi "^godot" || break; echo "(other Godot running, waiting)"; sleep 20; done
	APPDATA="$(cygpath -w "$U")" timeout 400 "$GODOT" --path . --rendering-driver vulkan --audio-driver Dummy --windowed \
		--resolution 1920x1080 --position 12000,12000 --script res://tests/ride_probe.gd -- --from=816,1500 --to=816,900 \
		--speed=16 --seconds=40 >"$R/ride_$1.txt" 2>&1
	echo "== $1 store $2 (exit $?) $(date +%H:%M:%S)"
	grep -a -E '^RIDE [0-9]|^\[stall\]|LOAD|load town' "$R/ride_$1.txt" | cut -c1-300 | head -20
	rm -f override.cfg
	echo "store files:"; find "$U" -path '*vulkan*' -name '*.cache' -exec ls -l {} \; 2>/dev/null
}
ride warmup on
ride on_1 on; ride off_1 off; ride on_2 on; ride off_2 off; ride off_3 off; ride on_3 on
rm -f override.cfg
