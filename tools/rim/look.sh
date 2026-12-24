#!/bin/bash
# The whole scene with plants and buildings (opengl3; haze and water differ from the game's), about 90 s:
#   bash tools/rim/look.sh OUTDIR "--view=name:x,z,up,yaw,pitch" ...
cd "$(dirname "$0")/../.."
export XDG_DATA_HOME=${XDG_DATA_HOME:-/tmp/rimdata} LOAD_PACE=0
O=$1; shift
xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/look.gd -- --scene=beyond --out="$O" --no-mobs --hours=12 "$@" > "$O.log" 2>&1
grep -A4 "SHADER ERR\|SCRIPT ERR" "$O.log" | head -12; ls "$O"
