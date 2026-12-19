# The Wall: art style guide

**One line:** a soft, painted, sunlit world (Breath of the Wild) where combat cuts through it with sharp, theatrical, golden strokes (Clair Obscur: Expedition 33).

If you are an agent building a scene, read "Quick start" and "Rules" and you are done. The rest explains why.

## Quick start (for every thread)

```gdscript
# Any mesh
mesh.material_override = ArtStyle.toon(ArtStyle.PALETTE.stone)
mesh.material_override = load("res://art/materials/wood.tres")
# Whole scene built with StandardMaterial3D: convert at runtime, no scene edits
func _ready(): ArtStyle.toonify_tree(self)
# Lighting
$WorldEnvironment.environment = ArtStyle.environment("beyond_day")  # outpost_day, golden_hour, combat
add_child(load("res://art/lighting/sun_rig.tscn").instantiate())   # tuned sun + soft shadows
# Finishing pass (ink lines on near objects, colour grade, grain)
ArtStyle.add_post(camera)
# Combat flair
ArtStyle.spawn_slash(self, Transform3D(basis, position))
```

Preview everything: open `res://art/scenes/style_showcase.tscn`, press F6. Keys 1-4 switch lighting, P toggles post, Space plays a slash.

## What is in `art/`

| Path | What it is |
|---|---|
| `art_style.gd` | `ArtStyle` helper class: palette, material factories, `toonify_tree`, post, slash |
| `shaders/toon_soft` | Default surface for everything solid |
| `shaders/toon_cloth` | Two-sided cloth: cloaks, banners, awnings. Trim band + wind flutter |
| `shaders/toon_terrain` | Ground and rock. Drop-in for `scenes/beyond/materials/terrain.gdshader` |
| `shaders/toon_foliage` | Trees, bushes, grass cards. Soft "cloud" canopies + wind |
| `shaders/toon_water` | Lakes and rivers. Drop-in for `scenes/beyond/materials/water.gdshader` |
| `shaders/toon_void` | Shadow class body: obsidian with glowing silhouette |
| `shaders/toon_liquid` | Water class body: see-through flowing liquid |
| `shaders/outline` | Thin ink outline (next_pass). Characters and hero props only |
| `shaders/stylized_sky` | Painted sky with horizon haze and brushed clouds |
| `shaders/post_painterly` | Full-screen finish |
| `shaders/fx_slash` | Combat slash trail |
| `shaders/include/` | Shared toon lighting model and noise. Fix lighting here, every shader follows |
| `materials/*.tres` | Ready materials: rock, cliff, grass, snow, ice, wood, plaster, roofs, iron, gold, canvas, banner, foliage, terrain, water, portal, relic |
| `materials/classes/` | Starting body + cloak materials for the 5 classes |
| `lighting/` | 4 environments + `sun_rig.tscn` |
| `post/painterly_post.tscn` | The finishing pass node |

## Rules

1. **No StandardMaterial3D in shipped scenes.** (Exception, Dec 2026: the land beyond's ground and the water are photo-textured PBR on purpose, `terrain_pbr` / `water_pbr`; see HANDOFF.md.) Use the toon shaders (or call `toonify_tree`). PBR next to toon looks like plastic.
2. **Shadows are coloured, never grey.** Cool blue-violet in shadow, warm gold in light. That temperature split is most of the look.
3. **Albedo is calm, light is loud.** Base colours sit in the middle (0.3 to 0.85), slightly desaturated. Saturation comes from sun, rim, glow and the grade. No pure black or pure white albedo.
4. **Big shapes, few details.** Read the silhouette at 50 m. Paint variation comes from `paint_strength`, not from noisy textures. If you add a texture, keep it soft and low-frequency.
5. **Outlines only on characters and hero props.** Landscape, buildings and foliage get none (the post pass adds faint lines up close; it fades out by ~70 m).
6. **Distance is blue.** Use the environments' aerial perspective. Far ranges should stack in lighter, bluer layers. Exception: the cliff vista (3 to 24 km) disables scene fog and applies its own aerial haze coloured from the sky's horizon_color and the environment fog colour (see HANDOFF.md, "The view off the cliff"). Anything else far away keeps scene fog on.
7. **Gold and crimson are jewellery.** The Belle Époque accents (`PALETTE.gold`, `crimson`, `ivory`, `midnight`) go on trims, banners, relics, UI and combat effects. Not on whole buildings.
8. **Magic glows, nothing else does.** Emission is reserved for portals, relics, the shadow class edge, combat effects and fire.
9. **One look everywhere.** Tweak per-material uniforms, but if you need a different lighting model, change `shaders/include/toon_lighting.gdshaderinc` so the whole game moves together, and note it in this file.

## Palette

Defined in `ArtStyle.PALETTE`. Groups:

- **Land:** grass `#758A45`, grass light `#B3BD57`, moss, dirt, sand, stone, rock `#786B5E`, dark rock, warm cliff, snow `#EBF2FF`, ice, water.
- **Outpost:** wood, dark wood, plaster `#DBCCAD`, roof red / blue / plum / ochre, canvas, iron.
- **Belle Époque accents:** crimson `#9E141F`, gold `#D9A84D`, ivory, midnight `#1A1A38`, ink `#1A121F`.
- **Magic:** portal violet `#8C61FF`, relic teal `#4DF2D9`, ember.

Biome hints for the land beyond: meadows are yellow-green with lighter patches; icy ranges use `terrain_highlands_snow` and cool fog; dry jagged ranges lean on `cliff_warm` with stronger strata (`band_strength` 0.25); forests use `foliage_pine` darker and bluer at distance.

## The five classes

All share one rounded humanoid shape; the material does the talking. Each has a body and a cloak preset in `materials/classes/`.

| Class | Body | Cloak |
|---|---|---|
| Shadow | `toon_void`: near-black obsidian, glossy highlights, slow violet smoke inside, glowing violet silhouette | Black-violet with a glowing violet hem, rim light all round |
| Life | Woven leaf-green with mossy mottling; sunlight glows through it | Bark-brown outside, leaf-green inside, blossom-pink hem |
| Metal | Polished silver, crisp highlight stroke, cool rim | Midnight blue with a gold hem (the most E33 of the five) |
| Water | `toon_liquid`: see-through, refracting, flowing caustics, foam at the edges | Pale sea-foam with a turquoise hem, very translucent |
| Dragon | Deep red-bronze hide, warm gloss, ember rim | Dark leather outside, ember-orange inside, glowing ember hem |

Character thread: these are starting points. Replace parameters freely; dragon scales and leaf weave deserve real textures or procedural patterns later. Cloaks need UV.y = 1 at the hem for the trim and flutter to land in the right place.

## Animation principles

Two speeds, on purpose. The contrast between them is the style.

### Exploration and movement: soft (BotW)

- **Ease everything.** Starts and stops blend over 0.15 to 0.3 s. Nothing snaps.
- **Follow-through and overlap.** Cloaks, hair-like parts and gear lag behind the body and settle after it stops. Cloak flutter stays on.
- **Weight shifts, not poses.** Idle breathes; walking bobs gently; landing squashes slightly then recovers.
- **Camera floats.** Smoothed follow, slight lag, wide FOV (65 to 75) to show the world.
- **World is alive but calm.** Wind sways foliage and banners continuously at low strength.

### Combat: sharp (Expedition 33)

- **Strike, hold, release.** Fast anticipation (2 to 4 frames), a near-instant strike, then **hold the pose** for 0.1 to 0.25 s before easing back. The held pose is the picture people remember.
- **Silhouette first.** Every attack's key pose must read as a clear shape: extended limbs, cloak flaring out, weapon on a strong diagonal.
- **Accents, not noise.** One slash trail per swing (`ArtStyle.spawn_slash`): white-hot core, gold edge, crimson-ink tail breaking into brush flecks. Hits add a short hit-stop (40 to 80 ms) and a tiny camera punch.
- **Theatre lighting.** Switch to the `combat` environment for duels and bosses: darker ambient, more contrast, so rim light and effects pop. Clair-obscur literally means light and shadow.
- **Timing windows are visible.** Parry and dodge moments get a brief flash or gold glint on the defender (rim strength spike), so the player learns the rhythm by eye.
- **Camera frames the moment.** Pull in and tilt slightly on big hits; return to the soft follow camera when combat ends.

### Easing cheat sheet (Godot Tween)

| Moment | Trans / Ease | Time |
|---|---|---|
| Walk start/stop, camera follow | SINE / IN_OUT | 0.2 to 0.3 s |
| Cloak settle | ELASTIC or BACK / OUT | 0.4 to 0.6 s |
| Attack anticipation | QUAD / IN | 0.05 to 0.1 s |
| Strike | EXPO / OUT | 0.04 to 0.08 s |
| Hold | none | 0.1 to 0.25 s |
| Recovery | SINE / IN_OUT | 0.2 to 0.35 s |

## Performance notes

- The sky animates clouds with TIME, which redraws sky lighting each frame. Set `cloud_speed` to 0 if needed.
- Water and the water class read the depth or screen texture. Fine for a few big surfaces, not for hundreds of puddles.
- The post pass is cheap (5 depth samples). Toggle per camera.
- Foliage uses alpha scissor, not blending, so it stays in the opaque pass and casts shadows.

## Testing

`godot --path . --script res://tests/art_style_test.gd` (not headless: shaders need a GPU to compile). It loads every file in `art/`, renders the showcase and saves screenshots to `user://shots/`.

## References

- Breath of the Wild look: [cel shading overview](https://www.vfxapprentice.com/blog/cel-shading-video-games-zelda), [BotW toon shader study (Unity)](https://github.com/ccontinisio/zelda-botw-toon-shader), [BotW style recreation notes](https://wadeevencline.blogspot.com/2022/04/zelda-breath-of-wild-art-style-in-unity.html), [what it looks like without the shading](https://www.nintendolife.com/news/2021/11/random-ever-wondered-what-zelda-breath-of-the-wild-looks-like-without-cel-shading).
- Expedition 33: [ArtStation art blast](https://magazine.artstation.com/2025/05/sandfall-interactive-clair-obscur-expedition-33-art-blast/), [combat breakdown](https://news.xbox.com/en-us/2024/08/28/clair-obscur-expedition-33-combat-breakdown-preview/), [development interview](https://www.unrealengine.com/en-US/developer-interviews/inside-the-development-journey-of-clair-obscur-expedition-33).

We borrow principles (soft light, colour temperature, held combat poses, graphic trails), not assets, characters or designs.
