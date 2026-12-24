#!/bin/bash
# What every function costs per frame, engine calls and Jolt's parts included, without a graphics card:
#   tools/perf_cloud/profile.sh LABEL [--scene=beyond] "--at=stay;0,1500,0"      (x,z in metres; "stay": where you arrive)
# Prints frame times and the solid things round the nearest bodies; the list by function goes to /tmp/prof_LABEL.txt.
# One number of hundreds of ms in a list is a glitch of the profiler. Loading takes 1-3 minutes.
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE/../.." || exit 1
L=$1; shift; PORT=$((6100 + RANDOM % 800)); G=${GODOT:-godot}; W=$(mktemp -d)
echo 'config_version=5' > "$W/project.godot"; cp "$HERE/profiler_server.gd" "$W/server.gd"
"$G" --headless --path "$W" --script "$W/server.gd" -- $PORT > "/tmp/prof_$L.txt" 2>&1 & S=$!
sleep 2
XDG_DATA_HOME="$W/data" LOAD_PACE=0 timeout 900 "$G" --headless --fixed-fps 60 --path . --remote-debug tcp://127.0.0.1:$PORT \
	--script "$HERE/probe.gd" -- "$@" > "/tmp/game_$L.txt" 2>&1
sleep 1; kill $S 2>/dev/null
grep -aE '^(SPOT|PLAIN|PAUSED|MOVE|BODY)|SCRIPT ERR' "/tmp/game_$L.txt" | cut -c1-200 | head -60
rm -rf "$W"
