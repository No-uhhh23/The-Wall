#!/bin/bash
# bash tools/sculpt/bake_monuments.sh [--wonders|--places|--regions|--farland] [names...]   (needs python with numpy and scipy)
set -e
G="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Temp/5d91f643-8a63-468f-81ef-50898a2b8a4b_Godot_v4.8-stable_win64.exe.zip.a4b/Godot_v4.8-stable_win64.exe}"
T="${TMPDIR:-/tmp}/monuments.bin"; if command -v cygpath >/dev/null; then T="$(cygpath -m "${TMPDIR:-/tmp}")/monuments.bin"; fi
P=python; command -v python >/dev/null || P=python3
if [ "$1" = "--wonders" ]; then shift; $P tools/sculpt/wonders.py "$T" "$@"; elif [ "$1" = "--places" ]; then shift; $P tools/sculpt/places.py "$T" "$@"; elif [ "$1" = "--regions" ]; then shift; $P tools/sculpt/regions.py "$T" "$@"; elif [ "$1" = "--farland" ]; then shift; $P tools/sculpt/farland.py "$T" "$@"; else $P tools/sculpt/monuments.py "$T" "$@"; fi
"$G" --headless --path . --script res://tools/sculpt/bake_monuments.gd -- "$T" | grep -v '^Godot\|^$'
