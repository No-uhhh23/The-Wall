# Terrain textures

All CC0 (public domain), 1K maps, packed by layer into two texture arrays
(1024 x 1024 per layer, 15 layers stacked vertically):

- `terrain_albedo_height.webp`: RGB albedo, A height (displacement, stretched to 0..1)
- `terrain_normal_rough.webp`: RG OpenGL normal XY, B roughness, A unused

Imported as Texture2DArray (VRAM compressed, BPTC, mipmaps). Used by
`res://art/shaders/terrain_pbr.gdshader` through `art/materials/terrain_beyond.tres`.

| Layer | Use | Source |
|---|---|---|
| 0 | Verdant Vale grass | ambientCG Grass004 |
| 1 | Deepwood forest floor | Poly Haven forest_leaves_02 |
| 2 | Snow (Frostpeaks, snow line) | Poly Haven snow_02 |
| 3 | Sunscar Badlands ground | Poly Haven gravelly_sand |
| 4 | Mirefen mud | Poly Haven brown_mud_leaves_01 |
| 5 | Ashen Reach ash | Poly Haven burned_ground_01 |
| 6 | Shimmerglass Wilds cracked flats | Poly Haven dry_ground_01 |
| 7 | Stonehorn Highlands stony grass | Poly Haven rocky_terrain_02 |
| 8 | Shore sand | Poly Haven coast_sand_01 |
| 9 | Dirt on slopes | Poly Haven forrest_ground_01 |
| 10 | Mountain rock | Poly Haven rock_face_03 |
| 11 | Layered red cliffs (badlands) | Poly Haven cliff_side |
| 12 | Mossy rock (forest, marsh) | Poly Haven rock_wall_02 |
| 13 | Basalt (Ashen Reach) | Poly Haven dark_rock |
| 14 | Pale rock (Frostpeaks, Shimmerglass) | Poly Haven marble_cliff_05 |

To add or swap a layer: change the list in the packing script (kept in the
HANDOFF notes), re-pack, keep the layer order the shader's constants expect.
