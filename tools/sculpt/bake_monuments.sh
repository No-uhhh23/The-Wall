#!/bin/bash
# bash tools/sculpt/bake_monuments.sh [names...]   (needs python with numpy and scipy)
set -e
G="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Temp/5d91f643-8a63-468f-81ef-50898a2b8a4b_Godot_v4.8-stable_win64.exe.zip.a4b/Godot_v4.8-stable_win64.exe}"
T="$(cygpath -m "${TMPDIR:-/tmp}")/monuments.bin"
python tools/sculpt/monuments.py "$T" "$@"
"$G" --headless --path . --script res://tools/sculpt/bake_monuments.gd -- "$T" | grep -v '^Godot\|^$'
