#!/usr/bin/env bash
# Does the game look the same on Vulkan as on Direct3D 12? The same places and hours with both, and Direct3D 12 twice:
# the difference between its own two runs is the noise (wind, clouds, people). Run from the root of a clone of main,
# imported once. Own user folders, off screen, muted.   GODOT=<Godot 4.8 exe> bash run_driver_pictures.sh     about 15 min
set -u
GODOT="${GODOT:?set GODOT to the Godot 4.8 exe}"
OUT="${OUT:-$PWD/driver_pictures}"; mkdir -p "$OUT"
shots() {  # shots <name> <driver> <look.gd options>
	local d="$OUT/$1"; mkdir -p "$d" "$OUT/ud_$2"
	APPDATA="$(cygpath -w "$OUT/ud_$2")" timeout 600 "$GODOT" --path . --rendering-driver "$2" --audio-driver Dummy --windowed \
		--resolution 1920x1080 --position 12000,12000 --script res://tests/look.gd -- "--out=$(cygpath -m "$d")" --seed=7 "${@:3}" >"$d.log" 2>&1
	echo "== $1 (exit $?), $(ls "$d" | wc -l) pictures"; grep -a -E 'SHADER ERROR|SCRIPT ERROR|Shader compilation failed' "$d.log" | sort | uniq -c | head -5
}
for run in d3d12_1:d3d12 d3d12_2:d3d12 vulkan:vulkan; do
	n=${run%%:*}; d=${run##*:}
	shots "${n}_town" "$d" --scene=outpost --random=4 --people=6 --at=square:0,0,14 --hours=12,18.5,23
	shots "${n}_beyond" "$d" --scene=beyond --random=5 --no-mobs --hours=12,18.5,23
done
echo "pictures: $OUT"
