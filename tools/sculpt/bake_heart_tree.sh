#!/bin/bash
# bash tools/sculpt/bake_heart_tree.sh   (needs python with numpy, scipy, pillow; about three minutes)
set -e
G="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Temp/5d91f643-8a63-468f-81ef-50898a2b8a4b_Godot_v4.8-stable_win64.exe.zip.a4b/Godot_v4.8-stable_win64.exe}"
T="$(cygpath -m "${TMPDIR:-/tmp}")"
python tools/sculpt/heart_tree.py "$T/heart_tree.bin" "$T/heart_tree_map.png" "$T/heart_limbs.bin"
"$G" --headless --path . --script res://tools/sculpt/bake_heart_tree.gd -- "$T/heart_tree.bin" "$T/heart_tree_map.png" "$T/heart_limbs.bin" | grep -v '^Godot\|^$'
