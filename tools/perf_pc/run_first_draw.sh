#!/usr/bin/env bash
# Land thread: first draw of 8 wonder materials, at once vs after 1.5 s hidden. GitHub main >= 33ef12c1
# (PR 272). D3D12 twice, Vulkan once, own APPDATA, separate clone. ~6 min.
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/first_draw"; mkdir -p "$R"
cd "$W/vmain" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git main && git checkout -qf --detach FETCH_HEAD || exit 2
echo "main $(git log -1 --format=%h)"
mkdir -p "$R/imp"; APPDATA="$(cygpath -w "$R/imp")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
for run in d3d12_1:d3d12 d3d12_2:d3d12 vulkan_1:vulkan; do
	n=${run%%:*}; d=${run##*:}; mkdir -p "$R/ud_$n"
	APPDATA="$(cygpath -w "$R/ud_$n")" timeout 300 "$GODOT" --path . --rendering-driver "$d" --audio-driver Dummy --windowed \
		--resolution 1920x1080 --position 12000,12000 --script res://tests/first_draw.gd >"$R/$n.txt" 2>&1
	echo "== $n (exit $?)"; grep -a "^FIRST DRAW" "$R/$n.txt"
done
