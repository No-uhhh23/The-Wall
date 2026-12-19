#!/bin/bash
# bash tools/sculpt/bake.sh kirin [most triangles]   (needs python with numpy and scipy)
set -e
G="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Temp/5d91f643-8a63-468f-81ef-50898a2b8a4b_Godot_v4.8-stable_win64.exe.zip.a4b/Godot_v4.8-stable_win64.exe}"
T="$(cygpath -m "${TMPDIR:-/tmp}")/sculpt_$1.bin"
python "tools/sculpt/$1.py" "$T"
"$G" --headless --path . --script res://tools/sculpt/bake_mount.gd -- "$T" "res://models/mounts/$1.res" "${2:-30000}" | grep -v '^Godot\|^$'
