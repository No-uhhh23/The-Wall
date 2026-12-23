#!/usr/bin/env bash
# What the homestead view (67,-182) costs on the graphics card, part by part (Wallwood, Cavern, Town...),
# against the town spot (0,-20). Vulkan, 1920x1080, on vmain (GitHub main). Test user folder. ~10 min.
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/homestead_view"; mkdir -p "$R/ud"
cd "$W/vmain" || exit 2
cp "$HERE/town_draw_probe.gd" tests/
APPDATA="$(cygpath -w "$R/ud")" LOAD_PACE=0 timeout 1200 "$GODOT" --path . --rendering-driver vulkan --audio-driver Dummy --windowed \
	--resolution 1920x1080 --position 12000,12000 --script res://tests/town_draw_probe.gd -- --gpu=60 \
	"--at=67,-182,0;67,-182,90;67,-182,180;67,-182,270;0,-20,0" "--deep=Outpost;Outpost/Wallwood" >"$R/probe.txt" 2>&1
echo "== exit $?"; grep -a -E '^DRAW|SCRIPT ERROR' "$R/probe.txt"
rm -f tests/town_draw_probe.gd
