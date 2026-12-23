# Combat sound builder

Rebuilds `audio/combat/*.wav` from the source packs listed in `audio/combat/CREDITS.md`.

1. Download and extract the packs into one folder (names as in `build.py`: `tex1/`, `tex2/`, `wow1/`, `wow2/`, `fleshy/`, `hits/`, `swoosh/`, `rpg/`, `rpg80/`).
2. `pip install numpy scipy soundfile`
3. `python tools/sfx/build.py <download folder> audio/combat`

Hits are layered: a recorded flesh impact, a meaty punch body and a synthesized
sub-bass thump. Edit the recipes in `build.py` to change a sound.

`impacts.py` adds the layers over a blow (what it met, clashing steel, great swings, stamping feet, breath): its download folder holds one folder per OpenGameArt page, named like the page.
