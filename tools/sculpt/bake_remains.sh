#!/bin/bash
# bash tools/sculpt/bake_remains.sh [names...]   (needs python with numpy and scipy, and GODOT=<path to Godot>)
set -e
T="${TMPDIR:-/tmp}/remains"; rm -rf "$T"; mkdir -p "$T"
${PYTHON:-python3} tools/sculpt/remains.py "$T" "$@"
"${GODOT:-godot}" --headless --path . --script res://tools/sculpt/bake_remains.gd -- "$T" | grep -v '^Godot\|^$'
