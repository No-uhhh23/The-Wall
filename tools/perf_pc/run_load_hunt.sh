#!/usr/bin/env bash
# What holds the loading screen still on Noah's PC. Run in Git Bash from the game folder
# (it only reads it). Every run uses a COPY of Noah's user folder under $OUT; the real
# one, its saves and settings are never written.
#   GODOT=<Godot 4.8 exe> bash tools/perf_pc/run_load_hunt.sh       about 40-50 min
# A: as Noah's next start would be (his caches from the last version), B: the same again,
# C: like B without the compiled shaders (user://shader_cache), D: like B without the
# graphics card's pipeline store (user://vulkan). The difference tells which one is the wait.
set -u
GODOT="${GODOT:?set GODOT to the Godot 4.8 exe}"
OUT="${OUT:-$TEMP/the-wall-load-hunt2}"
REAL="$APPDATA/Godot/app_userdata/The Wall"
if tasklist | grep -qi godot; then echo "STOP: a Godot is running"; exit 3; fi
[ -d "$OUT" ] && { echo "STOP: $OUT exists"; exit 5; }
mkdir -p "$OUT/ud/Godot/app_userdata"
cp -r "$REAL" "$OUT/ud/Godot/app_userdata/The Wall"
U="$OUT/ud/Godot/app_userdata/The Wall"
rm -rf "$U"/ziva* "$U/logs" "$U/objectdb_snapshots"
echo "copied: $(du -sh "$U" | cut -f1); top: $(ls "$U" | tr '\n' ' ')"
ls -la "$U/vulkan" 2>/dev/null | tail -n +2
hunt() {  # hunt <name>
	if tasklist | grep -qi godot; then echo "== $1 SKIPPED: a Godot is running"; return; fi
	local t0=$SECONDS
	APPDATA="$(cygpath -w "$OUT/ud")" timeout 900 "$GODOT" --path . --rendering-driver vulkan --audio-driver Dummy --verbose \
		--windowed --resolution 1920x1080 --position 12000,12000 --script res://tests/stop_hunt.gd -- --leg=8 >"$OUT/$1.log" 2>&1
	echo "== $1 (exit $?, $((SECONDS - t0)) s)"
	grep -a -E '^(SUM|STUCK)|Startup PSO|pipelines cache|Updated PSO' "$OUT/$1.log" | cut -c1-300
	echo "   shader cache misses: $(grep -a -c 'Shader cache miss' "$OUT/$1.log")"
	grep -a '^STOP' "$OUT/$1.log" | sort -k2 -n -r | head -10 | cut -c1-300
	cp "$U/cache/ahead.log" "$OUT/$1.ahead.log" 2>/dev/null && echo "   ahead.log: $(tail -3 "$OUT/$1.ahead.log" | tr '\n' ' ')"
	ls -la "$U/vulkan" 2>/dev/null | tail -n +2 | awk '{print "   vulkan " $5 " " $9}'
}
hunt A_next_start
hunt B_again
rm -rf "$U/shader_cache"
hunt C_no_shader_cache
rm -rf "$U/vulkan"
hunt D_no_pipeline_store
echo DONE
