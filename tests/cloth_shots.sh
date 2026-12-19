#!/usr/bin/env bash
# Pictures from cloth_shots.gd in a small off-screen, muted window with its own save folder.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
GODOT="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Temp/5d91f643-8a63-468f-81ef-50898a2b8a4b_Godot_v4.8-stable_win64.exe.zip.a4b/Godot_v4.8-stable_win64.exe}"
OUT="${OUT:-${TMPDIR:-/tmp}/the-wall-cloth}"; mkdir -p "$OUT/ud"
APPDATA="$(cygpath -w "$OUT/ud")" timeout "${LIMIT:-250}" "$GODOT" --path . --audio-driver Dummy --windowed \
	--fixed-fps 60 --resolution 64x64 --position 12000,12000 --script res://tests/cloth_shots.gd -- "--out=$(cygpath -m "$OUT")" "$@" >"$OUT/log.txt" 2>&1; echo "exit $?"
grep -E '^SHOT' "$OUT/log.txt"
grep -E -A3 'SHADER ERROR|SCRIPT ERROR|Parse Error|Shader compilation failed|^ERROR|No armour' "$OUT/log.txt" | awk '!s[$0]++' | cut -c1-240 | head -30
