#!/usr/bin/env bash
# Screenshots from an off-screen, muted window with its own empty save folder.
#   OUT=<dir> bash tests/qa_shots.sh --scene=beyond --view=vale:-1035,412,3,0,-5 ...
# Prints each shot's frame time, then any shader or script errors.
# Opens a game window off screen and loads the graphics card. Don't run it on Noah's PC
# without a fresh yes from Noah: the Dec 18 one was withdrawn on Dec 21.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
GODOT="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Temp/5d91f643-8a63-468f-81ef-50898a2b8a4b_Godot_v4.8-stable_win64.exe.zip.a4b/Godot_v4.8-stable_win64.exe}"
OUT="${OUT:-${TMPDIR:-/tmp}/the-wall-shots}"; mkdir -p "$OUT/ud"
APPDATA="$(cygpath -w "$OUT/ud")" timeout "${LIMIT:-240}" "$GODOT" --path . --audio-driver Dummy --windowed \
	--resolution "${RES:-1280x720}" --position 12000,12000 --script res://tests/qa_shots.gd -- "--out=$(cygpath -m "$OUT")" "$@" >"$OUT/log.txt" 2>&1; echo "exit $?"
grep -E '^SHOT' "$OUT/log.txt"
grep -E -A3 'SHADER ERROR|SCRIPT ERROR|Parse Error|Shader compilation failed' "$OUT/log.txt" | awk '!s[$0]++' | cut -c1-240 | head -30
