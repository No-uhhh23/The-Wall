#!/bin/bash
# bash tools/sculpt/bake_sat_down.sh [sitter] [sitter_pack] [loose_skull]   (needs python with numpy and scipy, and GODOT=<path to Godot>)
set -e
T="${TMPDIR:-/tmp}/sat_down"; rm -rf "$T"; mkdir -p "$T"
[ $# -gt 0 ] || set -- sitter sitter_pack loose_skull
for n in "$@"; do ${PYTHON:-python3} tools/sculpt/sat_down.py "$T" "$n" & done; wait
"${GODOT:-godot}" --headless --path . --script res://tools/sculpt/bake_sat_down.gd -- "$T" | grep -v '^Godot\|^$'
