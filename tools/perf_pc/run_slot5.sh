#!/usr/bin/env bash
# Slot 5 (Noah's yes, Dec 23 08:47 UTC): Vulkan checks for PR 277, then rides, keep, crowd.
# Separate clone only, test user folders only, never the real saves. ~75-85 min.
#   cd "$TEMP/wall-perf" && WARM=<test user folder with a save> bash tools/run_slot5.sh
set -u
export GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/slot5"; mkdir -p "$R"
T0=$SECONDS; stamp() { echo "#### $1 ($(( (SECONDS - T0) / 60 )) min) $(date +%H:%M:%S)"; }
cd "$W/vmain" || exit 2
git fetch -q https://github.com/No-uhhh23/The-Wall.git main && git checkout -qf --detach FETCH_HEAD || exit 2
echo "main $(git log -1 --format=%h)"
mkdir -p "$R/imp"; APPDATA="$(cygpath -w "$R/imp")" timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
[ -f tests/stop_hunt.gd ] || cp "$HERE/stop_hunt.gd" tests/

stamp "1 Vulkan first start, empty user folder (stop hunt --quick)"
rm -rf "$R/ud_vk_first"; mkdir -p "$R/ud_vk_first"
APPDATA="$(cygpath -w "$R/ud_vk_first")" timeout 600 "$GODOT" --path . --rendering-driver vulkan --audio-driver Dummy \
	--windowed --resolution 1920x1080 --position 12000,12000 --script res://tests/stop_hunt.gd -- --leg=8 >"$R/1_vulkan_first.log" 2>&1
echo "== exit $?"; grep -a -E '^(HUNT|SUM|STUCK)' "$R/1_vulkan_first.log"
grep -a '^STOP' "$R/1_vulkan_first.log" | sort -k2 -n -r | head -12 | cut -c1-400

stamp "2 faces at 18.5 h, Vulkan and D3D12"
for d in vulkan d3d12; do
	o="$R/faces_$d"; mkdir -p "$o" "$R/ud_face_$d"
	APPDATA="$(cygpath -w "$R/ud_face_$d")" LOAD_PACE=0 timeout 600 "$GODOT" --path . --rendering-driver $d --audio-driver Dummy \
		--windowed --resolution 1920x1080 --position 12000,12000 --script res://tests/look.gd -- --scene=outpost \
		"--out=$(cygpath -m "$o")" --people=3 --at=face:0,-20,1.4,0,1.6 --at=face2:0,-20,2.5,30,1.6 --hours=18.5,12 --seed=7 \
		>"$o.log" 2>&1
	echo "== faces $d (exit $?), $(ls "$o" | wc -l) pictures"; grep -a -E 'SHADER ERROR|SCRIPT ERROR' "$o.log" | sort | uniq -c | head
done

stamp "3 renamed exe"
bash "$HERE/run_renamed.sh"; cp -r "$W/results/renamed" "$R/renamed_logs" 2>/dev/null; rm -rf "$R"/renamed_logs/ud_*
cd "$W/vmain"; git checkout -qf --detach FETCH_HEAD 2>/dev/null

stamp "4 graphics memory over trips"
for d in vulkan d3d12; do
	mkdir -p "$R/ud_trip_$d"
	APPDATA="$(cygpath -w "$R/ud_trip_$d")" timeout 900 "$GODOT" --path . --rendering-driver $d --audio-driver Dummy \
		--windowed --resolution 1920x1080 --position 12000,12000 --script res://tests/trip_memory_test.gd -- --trips=4 --stay=20 \
		>"$R/trip_mem_$d.txt" 2>&1
	echo "== trip memory $d (exit $?)"; grep -a -E '^(MEMORY|PASS|FAIL)' "$R/trip_mem_$d.txt"
done

stamp "5 Thornwatch first look (PR 278)"
bash "$HERE/run_first_look.sh"; cp -r "$W/results/first_look" "$R/first_look" 2>/dev/null

stamp "6 keep the land (PR 273)"
bash "$HERE/run_keep.sh"; cp -r "$W/results/keep" "$R/keep" 2>/dev/null

stamp "7 crowd cost"
cd "$W/vmain"
for n in 1 2; do
	mkdir -p "$R/ud_crowd"
	APPDATA="$(cygpath -w "$R/ud_crowd")" LOAD_PACE=0 timeout 300 "$GODOT" --headless --fixed-fps 60 --path . \
		--script res://tests/crowd_cost.gd -- --at=0,-20 --view --kinds >"$R/crowd_$n.txt" 2>&1
	echo "== crowd $n (exit $?)"; grep -a -v -E '^(WARNING| +at:)' "$R/crowd_$n.txt" | tail -30
done
stamp "done"
