#!/bin/bash
# The Leafmother's moving parts: bash tools/sculpt/bake_mother.sh [names...]; Moonfall's hatchling: bake_mother.sh --hatch [names...]   (python with numpy, scipy, scikit-image)
set -e
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
T="$(mktemp -d)"; G="${GODOT:-godot}"; export OPENBLAS_NUM_THREADS=1
W=mother; H=(); [ "$1" = --hatch ] && { W=hatch; H=(--hatch); shift; }
N=("$@"); [ $# = 0 ] && N=(seat trunk ribs skull face_l face_r hand heart)
[ $# = 0 ] && [ $W = hatch ] && N=(trunk skull jaw hand heart)
printf "%s\n" "${N[@]}" | xargs -P4 -I{} "${PYTHON:-python3}" tools/sculpt/$W.py "$T/{}.bin" {}
"$G" --headless --path . --script res://tools/sculpt/bake_mother.gd -- "${H[@]}" "$T"/*.bin | grep triangles || true
rm -rf "$T"
