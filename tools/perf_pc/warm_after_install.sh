#!/usr/bin/env bash
# Right after an install on Noah's PC: do the slow parts of the first start ourselves, so
# Noah's own first start is like any other. In Git Bash from the game folder:
#   GODOT=<Godot 4.8 exe> bash tools/perf_pc/warm_after_install.sh        about 10-15 min
# 1. builds the town and the land under the cliff (the same copy the title starts, TownAhead),
# 2. plays a scripted tour in a window off screen (town, a trip beyond, home, death), which
#    compiles the shaders and fills the graphics card's pipeline store,
# all in a COPY of the user folder, then 3. hands only the caches back to the real folder
# (cache/, shader_cache/, vulkan/, vista_*): saves, settings and logs are never touched.
set -u
GODOT="${GODOT:?set GODOT to the Godot 4.8 exe}"
REAL="$APPDATA/Godot/app_userdata/The Wall"
W="${TEMP:-/tmp}/the-wall-warm"
busy() { tasklist 2>/dev/null | grep -qi godot; }
if busy; then echo "STOP: a Godot is running"; exit 3; fi
rm -rf "$W"; mkdir -p "$W/Godot/app_userdata"
cp -r "$REAL" "$W/Godot/app_userdata/The Wall"
U="$W/Godot/app_userdata/The Wall"
rm -rf "$U"/ziva* "$U/logs" "$U/objectdb_snapshots"
export APPDATA="$(cygpath -w "$W" 2>/dev/null || echo "$W")"
t0=$SECONDS
mkdir -p "$U/cache"
( while true; do printf 2 >"$U/cache/ahead_go"; sleep 5; done ) & KEEP=$!   # "a loading screen waits": full speed
timeout 900 "$GODOT" --headless --path . -- --town-ahead=user://cache >"$W/ahead.out" 2>&1
kill $KEEP 2>/dev/null; rm -f "$U/cache/ahead_go" "$U/cache/ahead_at"
echo "town built in $((SECONDS - t0)) s: $(ls -d "$U"/cache/town_* 2>/dev/null | xargs -n1 basename | tr '\n' ' ')"
t1=$SECONDS
timeout 1500 "$GODOT" --path . --rendering-driver vulkan --audio-driver Dummy --windowed --resolution 1920x1080 \
	--position 12000,12000 --script res://tests/stop_hunt.gd -- --leg=8 >"$W/tour.log" 2>&1
echo "tour: exit $?, $((SECONDS - t1)) s"; grep -a '^SUM' "$W/tour.log" | cut -c1-200
# The tour ends itself (OS.kill): the pipeline store is whole only once the game's helper has
# cut it to its header's length (scripts/ui/loading/pipeline_store.gd). Wait for that.
for f in "$U"/vulkan/*.cache; do
	[ -f "$f" ] || continue
	for i in $(seq 60); do
		want=$(( $(od -An -tu4 -j4 -N4 "$f" | tr -d ' ') + 48 ))
		[ "$(stat -c %s "$f")" -eq "$want" ] && break
		sleep 1
	done
	[ "$(stat -c %s "$f")" -eq "$want" ] || { echo "STOP: $f never came whole, nothing handed back"; exit 6; }
done
if busy; then echo "STOP: a Godot is running now, nothing handed back"; exit 4; fi
for d in cache shader_cache vulkan; do
	[ -d "$U/$d" ] && { rm -rf "$REAL/$d.old"; [ -d "$REAL/$d" ] && mv "$REAL/$d" "$REAL/$d.old"; cp -r "$U/$d" "$REAL/$d" && rm -rf "$REAL/$d.old"; }
done
cp "$U"/vista_* "$REAL/" 2>/dev/null
echo "handed back: cache shader_cache vulkan vista; total $((SECONDS - t0)) s"
