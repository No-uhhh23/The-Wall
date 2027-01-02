#!/bin/bash
# The Leafmother's moving parts: bash tools/sculpt/bake_mother.sh [names...]   (python with numpy, scipy, scikit-image)
set -e
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
T="$(mktemp -d)"; G="${GODOT:-godot}"; export OPENBLAS_NUM_THREADS=1
N=("$@"); [ $# = 0 ] && N=(seat trunk ribs skull face_l face_r hand heart)
printf "%s\n" "${N[@]}" | xargs -P4 -I{} "${PYTHON:-python3}" tools/sculpt/mother.py "$T/{}.bin" {}
"$G" --headless --path . --script res://tools/sculpt/bake_mother.gd -- "$T"/*.bin | grep triangles || true
rm -rf "$T"
