# The rim crew: five on one landscape (from Dec 24)
Goal: a blind critic gives the land round the two squares 8 or 9 of 10 (Tears of the Kingdom, Elden Ring). Shape canon: HANDOFF.md "The rim of the world".

## Who owns which files
| Area | Owner (thread) | Files |
|---|---|---|
| Cliffs, sun, shade, haze, all shared files | "Give the world natural borders" (lead) | `scripts/beyond/rim/rim_cliffs.gd`, `include/rim_cliff.gdshaderinc`, `include/rim_range.gdshaderinc`, `tools/rim/wear.py`, and the shared list below |
| Lakes, shores | "Make the mountain lakes look real" | `rim/rim_shores.gd`, `include/rim_shore.gdshaderinc`, `water_pbr.gdshader`, `water_lake.tres` |
| Waterfalls, mist, cloud sea | "Improve rim waterfalls and cloud sea" | `rim/rim_falls.gd`, `rim/rim_clouds.gd`, `rim_fall.gdshader`, `cloud_sea.gdshader` |
| Tundra, headlands, desert, volcano | "Enrich tundra, desert, headlands and volcano" | `rim/rim_regions.gd`, `rim/rim_crater.gd`, `include/rim_regions.gdshaderinc`, `lava_lake.gdshader`, the rim part of `beyond_scatter.gd` (`build_rim`) and of `beyond_groundcover.gd` |
| Scores | "Critique the new mountaintop land" | none, reads pictures only |

(`include/` = `art/shaders/include/`.) **Shared, ask the lead first**: `terrain_pbr.gdshader`, `terrain_common.gdshaderinc`, `beyond_rim.gd`, `beyond_rim.bin`, `tools/rim/bake_rim.py`,
`beyond_rim_land.gd`, `beyond_world_gen.gd` (VERSION), `beyond_atmosphere.gd`, `beyond.gd`, `map_charts.gd`, `tests/air_shots.gd`, `tests/look.gd`, `tests/rim_test.gd`. HANDOFF.md: only your own bullet under "The rim of the world".

## How a part plugs in
- `BeyondRimLand.setup` loads each `rim/rim_<part>.gd` in turn and awaits its `setup(land)`; `land.gen.height_at/normal_at/biome_at`, `land.rim.inside_by(x, z)` (metres to the rim), `land.material`, `land.viewer`.
- Heavy work on a worker (`Pace.on_worker`), one node a step with `await Pace.rest("rim: ...")`: the loading picture must never freeze. New collision goes on a StaticBody3D of your own.
- `rim_regions`, `rim_cliff`, `rim_shore` in the shader run in that order for every pixel outside the squares and change colour, normal, roughness. Texture reads cost: reuse `nb`, `nm`.
- Cheap for the card: MultiMesh by blocks with `visibility_range_end`, few materials, shadows only where they show. Say in your handoff bullet how many draws and triangles you add.
- `air_shots.gd` builds all parts through `BeyondRimLand`, so your work is in both kinds of pictures.

## Pictures
- `bash tools/rim/air.sh /tmp/a name,x,z,up,yaw,pitch,hour ...` Vulkan, land and rim parts only, true haze: about 80 s for one picture, 20 s for each more. `SIZE=1600x900` for the critic. Yaw 0 looks north, 90 west.
- `bash tools/rim/look.sh /tmp/b "--view=name:x,z,up,yaw,pitch"` everything with plants (opengl3), about 100 s.
- `python3 tools/rim/contact_sheet.py a.jpg b.jpg` puts them side by side in `/tmp/sheet.jpg`: one look instead of four.
- Standard views: `fallW,-5150,-1400,560,-75,-6,17.5` `rimE,5250,-3000,560,75,-14,9` `south,-2650,1500,14,60,-2,12` `lake,3000,-3300,40,-120,-4,16` `lakeW,-4300,-1500,25,-75,-7,9`
  `crater,3400,350,120,49,-38,18` and with look.sh `dunes:2800,-4450,16,120,-5` `horn:1950,900,30,-70,3`.

## Critic's list, Dec 24 (5.5 of 10)
1. West fall 6: cliff like wallpaper, no real ledges. 2. East fall 5: uniform strata, no plunge or mist. 3. Cloud 6: snow and cloud merge, empty horizon band. 4. East lake 5: washed-out lumpy mountains, little
light against shadow. 5. West lake 6: banks smooth bare ramps, texture tiling. 6. Crater 5: lava a flat even disc with a cut-out edge, hardly lights the walls. 7. Dunes 6: props evenly scattered, the blue wave (the
Unfallen, canon, stays) reads as an error from there. 8. Map 6: ruler-straight mountain bands, hard region borders.

## Rules
Commit, push and add your handoff bullet after each finished piece. Merge your own finished pieces after the checks that fit (`tests/rim_test.gd`; `open_land_test` when something solid was added); rebase on main first.
The lead runs `tools/playtest.sh` on everything together. Never Noah's PC. Every place keeps a way through; nothing hollow; no words on gates.
