#!/usr/bin/env bash
# Warm "Continue" reruns on D3D12 with GitHub main (has PR 253, the town-load hang fix).
# Separate clone only; APPDATA = a COPY of the player's user folder. ~20 min.
#   GODOT=/c/Godot/Godot_v4.8-stable_win64.exe bash run_warm_continue.sh
set -u
GODOT="${GODOT:-/c/Godot/Godot_v4.8-stable_win64.exe}"
W="$(cygpath -u "$TEMP")/wall-perf"; R="$W/results/warm_continue"; mkdir -p "$R"
git -C "$W/vmain" fetch -q https://github.com/No-uhhh23/The-Wall.git main || exit 2
git -C "$W/vmain" checkout -qf --detach FETCH_HEAD
cd "$W/vmain" && echo "main $(git log -1 --format=%h)"; git log --oneline -40 | grep -c "#253" | sed 's/^/has PR 253: /'
timeout 900 "$GODOT" --path . --headless --import >"$R/import.txt" 2>&1
rm -rf "$R/ud"; mkdir -p "$R/ud"; cp -r "$(cygpath -u "$APPDATA")/Godot" "$R/ud/Godot"
for i in 0 1 2 3 4 5; do
	t=$SECONDS
	APPDATA="$(cygpath -w "$R/ud")" timeout 600 "$GODOT" --path . --audio-driver Dummy --windowed --resolution 1920x1080 \
		--position 12000,12000 --script res://tests/load_stall_test.gd -- --only=continue --top=8 --limit=0 --totals >"$R/run$i.txt" 2>&1
	echo "== run $i ($([ $i = 0 ] && echo 'builds the stored town' || echo warm)) exit $? in $((SECONDS - t)) s"
	grep -a -E 'LOAD PHASE|TOTAL' "$R/run$i.txt" | head -12 | cut -c1-200
done
