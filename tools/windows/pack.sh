#!/bin/sh
# Exports the Windows game and packs it as three zips (each under 500 MB) in OUT.
#   tools/windows/pack.sh OUT      needs: godot 4.8 + its export templates, an imported project, zip
# models/lily/lily.vrm is not in git; without it Lily falls back to the old sculpted body.
set -eu
here=$(cd "$(dirname "$0")" && pwd); project=$(cd "$here/../.." && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd)
[ -f "$project/models/lily/lily.vrm" ] || { echo "models/lily/lily.vrm is missing" >&2; exit 1; }
work=$(mktemp -d "$out/work.XXXX"); mkdir "$work/1" "$work/2" "$work/3" "$work/all"
godot --headless --path "$project" --export-release "Windows" "$work/all/The Wall.exe"
size=$(stat -c %s "$work/all/The Wall.pck")
split -b $((size / 3 + 1)) -d -a1 --numeric-suffixes=1 "$work/all/The Wall.pck" "$work/wall."
for i in 1 2 3; do mv "$work/wall.$i" "$work/$i/wall-part-$i.bin"; done
mv "$work/all/The Wall.exe" "$work/1/"
sed 's/$/\r/' "$here/READ ME.txt" > "$work/1/READ ME.txt"
sed "s/@SIZE@/$size/; s/\$/\r/" "$here/SET UP FIRST.bat" > "$work/1/SET UP FIRST.bat"
{ echo "Sounds, music, icons and textures used in The Wall, with their authors and licences."
  cd "$project"; find art audio -name 'CREDITS.md' | sort | while read -r f; do printf '\n\n===== %s =====\n\n' "$f"; cat "$f"; done
  printf '\n\nMade with Godot Engine (MIT licence), https://godotengine.org/license\n'; } | sed 's/$/\r/' > "$work/1/CREDITS.txt"
rm -f "$out/The Wall.zip" "$out/The Wall part 2.zip" "$out/The Wall part 3.zip"
(cd "$work/1" && zip -q -5 "$out/The Wall.zip" ./*)
(cd "$work/2" && zip -q -5 "$out/The Wall part 2.zip" ./*)
(cd "$work/3" && zip -q -5 "$out/The Wall part 3.zip" ./*)
rm -r "$work"; ls -la "$out"
