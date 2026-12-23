#!/usr/bin/env bash
# Freeze thread: does each driver's shader store survive a "new game version"? A second start on
# each driver under a renamed copy of the exe, with copies of slot 4b's warm test user folders.
# Separate clone only; never the real saves. ~10 min.
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; S="$W/results/slot4b/stop_hunt"; R="$W/results/renamed"
rm -rf "$R"; mkdir -p "$R"
cp -r "$S/ud_d3d" "$R/ud_d3d" && cp -r "$S/ud_vk" "$R/ud_vk" || exit 2
NEW="$W/TheWall_v2_$(date +%s).exe"; cp "$GODOT" "$NEW" || exit 2
cd "$W/vmain" || exit 2
git checkout -qf b6e7ec17 2>/dev/null || true   # same build as slot 4b's hunt
echo "main $(git log -1 --format=%h), exe $(basename "$NEW")"
[ -f tests/stop_hunt.gd ] || cp "$HERE/stop_hunt.gd" tests/
for run in 6_d3d12_renamed:d3d12:ud_d3d 7_vulkan_renamed:vulkan:ud_vk; do
	IFS=: read n d u <<<"$run"
	APPDATA="$(cygpath -w "$R/$u")" timeout 600 "$NEW" --path . --rendering-driver "$d" --audio-driver Dummy \
		--windowed --resolution 1920x1080 --position 12000,12000 --script res://tests/stop_hunt.gd -- --leg=8 >"$R/$n.log" 2>&1
	echo "== $n (exit $?)"; grep -a -E '^(HUNT|SUM|STUCK)' "$R/$n.log"
	grep -a '^STOP' "$R/$n.log" | sort -k2 -n -r | head -12 | cut -c1-400
done
rm -f "$NEW"
