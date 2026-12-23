#!/bin/bash
# Bodies, starter outfits and armour sets (people.py) and their surface patterns.
#   bash tools/sculpt/bake_people.sh                 everything (a few minutes)
#   bash tools/sculpt/bake_people.sh body            just the bodies
#   bash tools/sculpt/bake_people.sh wallwarden --sex=male
#   bash tools/sculpt/bake_people.sh patterns
#   bash tools/sculpt/bake_people.sh lily            her own head (clothes: garb_apothecary --sex=female)
# Needs python with numpy, scipy and pillow. No window, no sound.
set -e
command -v python >/dev/null || python() { python3 "$@"; }
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
G="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Temp/5d91f643-8a63-468f-81ef-50898a2b8a4b_Godot_v4.8-stable_win64.exe.zip.a4b/Godot_v4.8-stable_win64.exe}"
T="$(cygpath -m "${TMPDIR:-/tmp}" 2>/dev/null || echo "${TMPDIR:-/tmp}")/people_$$.bin"
run() { "$G" --headless --audio-driver Dummy --path . --script "res://tools/sculpt/$1" -- "$T" | grep -v '^Godot\|^$'; }
if [ $# = 0 ] || [ "$1" = patterns ]; then python tools/sculpt/patterns.py "$T"; run bake_patterns.gd; [ "$1" = patterns ] && { rm -f "$T"; exit 0; }; fi
python tools/sculpt/people.py "$T" "$@"
run bake_people.gd
run trim_gloves.gd    # hands: only cuffs and plates stay, the glove is painted on the fingers
rm -f "$T"
