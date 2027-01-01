#!/bin/bash
# Everything that is baked from WallShape for the outpost's Wall. Run after any change to its shape. About 5 min on 4 cores.
#   GODOT=godot tools/wall/bake_all.sh [folder]
cd "$(dirname "$0")/../.."; D=${1:-/tmp/wf}; G=${GODOT:-godot}; mkdir -p "$D"
run() { "$G" --headless --path . --script "$@" 2>&1 | grep -v "^Godot\|^$"; }
for p in near high w0 w1 w2 w3 H0 H1 H2 H3; do echo $p; done | xargs -P 4 -I{} sh -c "'$G' --headless --path . --script res://tools/wall/dump_face.gd -- '$D' {}; true" > "$D/dump.log" 2>&1
grep -i error "$D/dump.log" | head
python3 tools/wall/carve_foot.py "$D" & python3 tools/wall/carve_foot.py "$D" high & wait
python3 tools/wall/carve_foot.py "$D" wing & python3 tools/wall/carve_foot.py "$D" wing high & wait
python3 tools/wall/carve_foot.py "$D" maw; run res://tools/wall/pack_foot.gd -- "$D" maw &
(python3 tools/wall/carve_foot.py "$D" shards maw; python3 tools/wall/carve_foot.py "$D" tall high; run res://tools/wall/pack_foot.gd -- "$D" shards) &
run res://tools/wall/pack_foot.gd -- "$D" & run res://tools/wall/pack_foot.gd -- "$D" wing & run res://tools/wall/bake_wings.gd & wait
run res://tools/wall/trim_tips.gd
