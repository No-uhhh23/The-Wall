#!/usr/bin/env bash
# First-sight stops on Vulkan, where Godot keeps prepared pipelines on disk between starts (it does not on D3D12).
# Compare with perf/first_sight/*.txt (D3D12, Dec 23). Run from the root of a clone checked out at commit 9910bb92,
# imported once. Uses its own user folder.   GODOT=<Godot 4.8 exe> bash run_first_sight_vulkan.sh     about 3 min
set -u
GODOT="${GODOT:?set GODOT to the Godot 4.8 exe}"
OUT="${OUT:-$PWD/first_sight_vulkan}"; mkdir -p "$OUT/ud"
EVERY="${EVERY:-2}"; EXTRA="${EXTRA---windowed --resolution 1920x1080 --position 12000,12000}"
# The test ends with a kill, which would lose the store: this copy closes the game properly.
sed 's/OS.kill(OS.get_process_id())/quit()/' tests/first_sight_test.gd > tests/first_sight_quit.gd
if command -v cygpath >/dev/null; then export APPDATA="$(cygpath -w "$OUT/ud")"; else export XDG_DATA_HOME="$OUT/ud"; fi
A="$OUT/godot_vk_$(date +%s).exe"; cp "$GODOT" "$A"      # a new name: the driver has nothing stored for it
for name in fresh_without again_without third_without; do
	timeout 150 "$A" --path . --rendering-driver vulkan --audio-driver Dummy $EXTRA \
		--script res://tests/first_sight_quit.gd -- --every=$EVERY --wait=${WAIT:-5} --without >"$OUT/$name.txt" 2>&1
	echo "== $name (exit $?)"; grep -a -E '^(WAITED|SHOWN)|^   [0-9]+ ms|SCRIPT ERROR' "$OUT/$name.txt"
done
echo "Godot's store:"; find "$OUT/ud" -name "pipelines.*" -exec ls -la {} \;
rm -f "$A" tests/first_sight_quit.gd*
