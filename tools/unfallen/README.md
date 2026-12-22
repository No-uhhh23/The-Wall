# The Unfallen: how its shapes are made

`scripts/beyond/unfallen/` builds the place in the game. Its large shapes and two pictures are made here.
Order (about 40 s in all; needs numpy, scipy and `pip install bpy`):

    python3 tools/unfallen/wave.py        # the wave, its crown of drops, the mouths of the road, what one can stand on
    python3 tools/unfallen/inside.py      # lining of road and hall, the stone arm, the way up   (or one: lining | arm | shaft)
    python3 tools/unfallen/place.py       # writes the crest and the way up into the scripts
    godot --headless --path . --script res://tools/unfallen/pack.gd       # /tmp/unfallen/*.glb -> models/beyond/unfallen/*.res

Pictures (each about 20 s, with `LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script ...`):
`held_day.gd` the town seen deep in the face, `crowd.gd` the shadows of those who ran.

Places that both sides know, change them together:

| what | here | in the game |
|---|---|---|
| the road's heights | `wave.py` ROAD | `Unfallen.ROAD`, `BeyondPlaces.WAVE_*` |
| the hall | `inside.py` HALL, R_AT | `Unfallen.HALL` |
| the hollow in the crest | printed by `wave.py` | `Unfallen.CREST` |
| the way up | `/tmp/unfallen/path.txt` | `UnfallenCrest.WAY` |

Look at the result: `tests/unfallen_shots.gd` (without the land, under a minute) and `tests/look.gd` (in the land).
- `runners.gd` (needs a display, `xvfb-run`): casts six people and a courser mid-stride into `models/beyond/unfallen/runner_N.res`, for `unfallen_runners.gd`.
- `wave.py` also makes `spray.glb`: the veils behind the crest and the torn fringe on the lip (`art/shaders/unfallen_spray.gdshader`).
