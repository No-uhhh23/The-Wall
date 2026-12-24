#!/bin/bash
# Land-only pictures in Vulkan (true haze, cloud, water), about 35 s to start and 20 s each:
#   bash tools/rim/air.sh OUTDIR name,x,z,up,yaw,pitch,hour ...     (log: OUTDIR.log)
cd "$(dirname "$0")/../.."
[ -f /opt/lavapipe/lvp_icd.json ] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
export XDG_DATA_HOME=${XDG_DATA_HOME:-/tmp/rimdata} LOAD_PACE=0
O=$1; shift; a=(); for v in "$@"; do case "$v" in --*) a+=("$v");; *) a+=("--v=$v");; esac; done; [ -n "$NORTH" ] && a+=(--north=1)
timeout 580 xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy ${FIXED:+--fixed-fps $FIXED} --path . --script res://tests/air_shots.gd -- --out="$O" ${SIZE:+--size=$SIZE} "${a[@]}" > "$O.log" 2>&1
grep -A4 "SHADER ERR\|SCRIPT ERR" "$O.log" | head -12; ls "$O"
