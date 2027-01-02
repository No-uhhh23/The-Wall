# The Wall: handoff notes

Notes for whoever (human or AI) picks this project up next. Each part of the
game keeps its own section; update yours when you change it.

**Before building anything a player sees or hears:** read `docs/QUALITY_BAR.md` (what Noah calls good). Which asset has
been checked: `docs/quality/`. Pictures of any spot in the game: `tests/look.gd`.


## The farms of the east (Jan 1 2027)

- Noah asked for gentler land, small poor homes with very good insides, and farms with crops nobody can name. East side only (x > 272); the town is untouched.
- `ReachShape.HILLS_EAST` 15 -> 3.5 m. `ReachPlaces`: `farm_e0..e3` in SPOTS/NAMES/LEVEL/WAYS, `FIELDS` (ploughed land: no grass, painted as earth), `HOMES`, `TRODDEN` (worn ways). After changing any of these bake again: `tools/reach/bake_reach.gd -- east`.
- `places/farm_things.gd` (for both sides): `field_soil` + `plant` (rows of any crop, near and far meshes), `spots`, `round_field`, `rib_fence`, `wattle_fence`, `gate`, `rick`, `cart(load)`, `plough`, `trough`, `skeps`, `anchor`, `figurehead`, `oar`. Draw on the worker, `plant`/`set_out` on the main thread.
- `places/farm_crops.gd`: liftgourd (floats, pegged down), sailleaf (climbs a mast), pennon (reeds that fly little torn flags), keelroot (little upturned boats); picked: gourd, cutleaf, sheaf, keel. Shaders `farm_crops`, `ploughed_soil`.
- `places/farms_east.gd`: the four farms. Quirks: hen-house on gourds (`farm_sway.gd`), a clothes line held up by gourds, a cart that would fly off, a curing mast, a boat to wash roots in.
- Homes, open to walk in: `hull_home.gd` (upturned ship), `deck_home.gd` (ship's cabin). Outside is drawn with `tm.weather()`, inside without. Options give each its own face: `porch` (half a boat over the door), `afloat` (on gourds, a stove bolted down), `loft` (the leaf-weaver: loom, box bed, pot-bellied stove, hutch on the roof).
- `places/home_bits.gd`: `hearth`, and `pane`/`glaze`: every window pane of a farm is one MultiMesh (`home_pane.gdshader`: only the day's light through old glass from inside, a dark room or a lamp from outside).
- `home_bits.gd` `handle(tm)` turns all clean wood of a drawn piece into handled cabin wood (`cabin_wood`, `cabin_wood_dark`); called at the end of `farms_east.draw`. The leaf-weaver's own room (stove, box-bed, loom) is `_weaver` in `deck_home.gd`.
- Plots can have a reaped corner with stubs (`reaped`) and a crooked side (`lean`); `_yard` puts chopping block, `_billet` split wood and odds and ends by each home. Farmhands carry cut reed (`carry_farm` in `town_work.gd`).
- `open_land` (uniform in `town_ground` and `town_grass`, set to 1 by `reach.gd`, 0 in town): bare earth thins into the turf over metres. `bake_reach.gd` also runs the stamps of a farm's yard into one another and presses wheel ruts along TRODDEN ways.
- `ReachPlaces.worked(x, z)` is true on trodden and ploughed ground (no grass or litter there); a home's insides show within `ROOM_SEEN`.
- `weathered_wood.gdshader` (shared with shipyard and beacon): rain runs follow the nearer axis; before, boards far from the middle of the map wore a barcode of stripes.
- `_edges` in `farms_east.gd` strews tufts, small stones and `wisp` (blown straw) over bare earth after the painted ground, seen to 66 m. `open_land` also draws boot prints and cracked mud; the rim of `ploughed_soil` paints the same earth as `town_ground`, so change both together.
- `Farm.weather(tm)` is `tm.weather()` with old rope (`rope_old`). `Kit.limb(..., jag)` breaks off an old pole's top raggedly. New materials: `split_wood`, `log_end_split`, `reed_mauve`, `reed_grey`, `hand_reed`. `Farm.rick` gives back the top of its pole; `_tie_down` ties a rope from there to an `anchor` or a `stake`.
- `firewood.gdshader` (`log_bark`, `log_cleft`): bark split into long scales, and the pale face the axe opened. Inside hearths: `hearth*_cut`, laid in `mud_joint` with a second skin of stones behind the joints.
- The sun stands over the cliff now, so what faces the Wall lies in shade: old wood, straw, rope and logs out here get a warm shade from the `LIFTED` list in `reach.gd`. Add a new material there or it turns grey-blue. `straw.gdshader` cuts away everything past UV.y's end: give a part that must stay whole negative UV.y.
- Both sides' farms begin with `farm_`; `ReachPlaces.east_farm(n)` tells them apart. The map draws the east's from `FIELDS` and `HOMES` (`ReachChart._place`).
- Flags of the pennon take one light on both sides (`sheer`); with their own each they made the field look striped like bunting.
- `ReachPlaces.at_cart(p)`: keep grass and folk out of the loaded carts.
- `East.Farms.soil(p)` says how much of a spot is really ploughed (a field's crooked side is not); grass, paint and the bake ask it, not `in_field`. After moving a field, home, `TRODDEN` way or work spot: `bake_reach.gd -- east`.
- `hearth_stone.gdshader` (keys `fieldstone*`, `clay_joint`, `cast_iron`, `cast_rust` in `TownMats.HEARTHS`): stones and stoves indoors. Its light has a soft band: by lamplight the usual hard one ran over every stone in yellow flakes. Keep outside stones thinner than the wall, or they show through within.
- `_gable` (net and oar) for the tethered cabin; `_sawhorse`; crop kind `clod` (broken earth on the headlands); dry reeds `REEDS` in town_mats for ricks; `HomeBits.smoke` is thinner than the town's.
- A field's `rocks` (`SOWN`, [x, z, radius]) are ploughed round; the fence follows `lean`. `_great_stone` draws the stone itself.
- `HomeBits.light`: lamps and fires indoors cast shadows, or they light the grass outside through the floor; gone beyond 25 m. A flat piece that must stop such a light needs many corners (the shadow is drawn bent), see the unseen board under each cabin in `deck_home.gd`.
- `weathered_wood` with `age` under 0.3 (everything kept indoors, west homes too) shows year rings and fine pores instead of ridges. Cabin walls: `cabin_wall`. Hull homes: even seeds wear a sail (`_sailcloth`), odd ones a `_lean_to`.
- Fences in `SOWN`: `rib`, `wattle`, `stone` (`Farm.stone_fence`, dry wall of field stones), `oars` (`Farm.oar_fence`); `Farm.weeds` lets things grow along them. `_nook`: each farm's corner for work, each with its own wall against the wind (wattle, dry stone, `_leaf_screen`, `_sail_screen`) and its own things; `_yard`: what lies by each home (chopping block, wood stack, grindstone with its hoes).
  The eighth field is the leaf-weaver's kitchen plot. Sail leaves 4 to 6 are young, torn and very large.
- Relief in a shader from `dFdx(height)` comes out in squares of 2 x 2 pixels as soon as the grain is finer than that: `weathered_wood` lets each size of ridge go in time (`stand`), `firewood` works the height out at the pixel's own neighbours.
- Steps finer than about 4 pixels (year rings, hair cracks) must leave the relief first (`b3`, `b4` in `weathered_wood`): they came out as the teeth of a comb on every table edge.
- Keelroots send up a curled pale prow with seed cases, pennons end in a caged seed-house with one thin streamer, so that neither field looks like maize. `old_sail` (CROFT kind 8) is patched canvas out of doors. Hull homes have a sill along the stone (`_inside`) which hides the ship's rail; `Bits.basket` puts the dark under a basket that lamplight leaves out.
- Ways: `TRODDEN` in reach_places.gd also holds the cart ways between the fields; the bake keeps ways bare after turf has crept back. `_dry_feet` lays flagstones (farms 0 and 2) or boards (1 and 3) along the first of them to the door and along the one to the work corner.
- `HEDGES` (reach_places.gd): old hedges over clearance stone; `Reach.tufts` plants them. In the east tufts now stand in thickets with open turf between, each of one kind. The west is as it was.
- `weathered_wood`: sawn ends are told by `UV.y > 256` (old_wood.gd always, Joinery when the wood is WEATHERED or the TownMesh has meta "kept"); year rings are drawn there. UVs lose their thousands in the vertex shader (`v_lies`): at 6144 a number is too coarse for one pixel and the grain came out as combs. `check1` are the hairlines of wood out of doors. Indoors (`kept`, age under 0.45) it gets grease, smoke and a walked floor.
- `cabin_wall` is limewashed; `weathered_green` and `weathered_red` are what is left of old paint; `brick_worn` lies under the stove.
- `Bits.pad` (cushions, mattresses), `Bits.strung` (seed-houses threaded to dry), `rank` in SOWN (how uneven a crop stands), `netted` (a picked gourd in its cords).
- `wallstone*` (HEARTHS, `grown`, `mud`): house stone out of doors, with lichen, moss and mud.
- The picture tools do not smooth edges, the game does (FSR 2). Take pictures at twice the size and halve them, or critics score jagged edges the player never sees. `reach_place_shots` also leaves out planted weeds and the far trees.
- `reach_test` can call the first spot west "no ground" when the computer is busy: it looks before the ground is loaded. Run it alone.
- Tests: `tests/farm_homes_test.gd` walks a body into every home; `tests/reach_test.gd` walks the whole Long Walk.
- **Old wood out of doors is a picture now** (`art/textures/wood/old_board.png`, made by `tools/textures/old_board.py`: year rings as level lines of a slow field, knots that bend the grain, splits that follow it; 2.4 x 0.6 m, tiling). `weathered_wood` cuts every board from another part of it when `age` is over about 0.35; indoors (`cabin_*`, `house_*`) the grain is still worked out in the shader. This changes the shipyard, the ship and the beacon too, all for the better. Keep its texels at most twice as long as wide or fine cracks fall into dashes.
- The hull of farm 3 lies under sods (`_sods` in `hull_home.gd`), farm 0's wears a sail. Fields lie at their own angles; the bake keeps a yard bare only near its ways. `_gable_back` closes the back of a cabin under its bent roof.
- The floating house hangs 1.5 m up (`DeckHome.lift`), its gangplank is longer for it; field stones are slung in net under its belly. `Farm.stone_fence` is laid in courses with a cope of stones on edge, in `wallstone*`.
- `tests/reach_place_shots.gd` leaves parts of a place out when it is seen from afar along z (only the tool); check wide views with `tests/town_far_shots.gd --land`.


## Lips that fit the words (Jan 2, thread "Make mouths match the spoken words")

- **Every recording has its sounds written down**, with the moment of each: `audio/voices/<voice>.mouth`, made by `tools/voices/mouths.py` (a phoneme recogniser listens to the clips; nothing of it ships). `PeopleVoice._track` lays
  the keys of a line's clips on the player it speaks from, `VrmFace.at` turns the player's place into A I U E O: lips meet for m b p, round for oo and w, shut in pauses. **After recording a line:** `render.py` or `lily_shop.py`,
  `pack.py`, then `mouths.py`, which listens to new clips only. `tests/mouth_test.gd` fails for a clip without sounds.
- **Words that only stand on the screen** (no recording, or voices off) are mimed from their letters: `VrmFace.mime(body, text)`; `PeopleHud.bubble` and `PeopleVoice` call it. Something new that shouts through `Notices.shout` alone
  must call it too.
- **Whose mouth:** `PeopleVoice.body_of(who, me, SPEAKERS)` looks through everybody with a name (group `Adventurer.NAMED`). Before, Odric, Maren, the guide, shopkeepers and householders spoke from nowhere with their lips shut.
  Which people the talk view turns to (`FACES`) has not changed.
- A beard goes down with the lower lip (`jaw_drop` in `vrm_toon.gdshaderinc`, `VrmFace.JAW`), and the inside of the mouth is darker than VRoid's, or a bearded man's talking doesn't show.
- Pictures of every shape and of a line being said: `tests/mouth_test.gd -- --shots=<dir>` (xvfb, opengl3).

## The map in ink, sharp at every zoom (Jan 2, thread "Make the map super sharp when zoomed in")

- **Nothing on the Map tab is a stretched picture.** `scripts/ui/menus/ink_chart.gd` draws the part that is looked at, at the screen's own resolution, into a SubViewport that is drawn again only when the view moves. The land
  beyond: `ink_land.gdshader` from `MapCharts.ink` (heights every 4 m, colours, shores, woods, kinds; made once per land version on a worker, kept in user://), trails `ink_trail.gdshader`. The Outpost: one mesh of pen
  strokes (`ink_pen.gd`, drawn by `reach_chart.gd` on `town_chart.gd`) over `town_chart_ground.gdshader`, `MapCharts.outpost_sheet`. All share one hand: `ink_pen.gdshaderinc`. `map_paper.gdshader` is gone.
- **When the land, a trail or a house's place changes, nothing has to be drawn again:** the sheets come from the land itself. Only the small drawings are made by hand of a tool:
  castles, towns and ruins (`art/map/places/*.webp`, `places.json`), the town's houses (`art/map/town.webp`, `town.json`). A house whose size or turn no longer fits its drawing gets a plain one from `TownChart` by itself.
- **To redraw those:** `tools/map/shoot_places.gd` photographs the real thing (add `--town` for the houses, `--only=Name`; ALWAYS `--no-first-look`, or the photos are empty), then `tools/map/draw_places.py DIR [--town]` turns
  the photos into ink. The Heart Tree is drawn by the script itself (`heart_tree`). Trees and tufts: `tools/map/draw_stamps.py`. New pictures need mipmaps on and compress/mode=2 (stamps.png: mipmaps, lossless) in their .import.
- **Found or not:** a place's drawing and name appear once you have been there (`map_seen.gd`); towns follow `BeyondTowns.is_found`, gates `GateLocks`. Signs of the town's places: `map_signs.gd`, by shape.
- The corner map still uses pictures (`outpost_texture`, `side_textures`, 2 pixels a metre), printed from the same drawing.
- Pictures: `tests/ink_tab_shots.gd` (the real page, 8 views; at 3840x2160 and halved it looks as the game does with its smoothing, which opengl3 lacks), `tests/ink_map_shots.gd`, `tests/ink_town_shots.gd -- --kept`.
- Critic, five rounds against Elden Ring's map: 7.3 (castle view 8.2, town from afar 6.5). For more: ridges with one clear lit and one shaded side from afar, banks in town drawn with a brow line, region names curved along their land.
  Not measured on a real graphics card: how long one drawing of the view takes there.

## Every part of a monster can be shot (Jan 2, `scripts/mobs/mob_parts.gd`)
- The collision capsule is only the trunk: of the Veilneck's skin a shot could touch 24%, now all of it. `Mob.part_hit(a, b, wide)` says where a line meets head, neck, legs, wings or tail as they are posed now; `Projectile`, the hero's aim
  (`PlayerCombatInput._screen_aim_point`) and powers aimed up or down (`on_line`, `in_cone`) ask it after the capsule. Arrows stick to the joint they hit and ride along. Blows with a blade are as before (`nearest_part`).
- The boxes are measured from the meshes into `models/mobs/hit_parts.res`. **After a body is new or changed: `godot --headless --path . --fixed-fps 60 --script res://tests/mob_parts.gd -- --bake`** (25 s; it then checks every monster standing,
  walking and striking, and fails below 95% of the skin). A new kind without a bake can only be hit in the trunk. Real arrows: `tests/head_shot_test.gd` (20 s).
- Cost: nothing until the aim or a shot passes near. 60 in line with the aim at once: about 2 ms, aside: 0.05 ms (cloud).

## Small homes and farms on the outpost's west side (Jan 2, thread "Polish the outpost's west side")

- **Farms:** `scripts/outpost/reach/places/farms.gd`, all in one table, `FARMS`: Wick Garth (x -792, lantern gourds for the graves, an honesty table by the path), the Listening Acre (x -1540, earleaf, five seats facing the Wall and a wooden ear), Knucklefield (x -1758, bonegrain, a climber's coat on poles, a gate hung with sheaves, a threshing cloth). Homes, fields, fences, trodden earth (`worn`, a stamp for the baked land), where grass and stones keep out (`tilled`). Spots, names, level ground and ways are in `reach_places.gd`; people in `reach_folk.gd`; the map draws them from the same table. **Anything moved there: bake the land again** (`bake_reach.gd -- west`).
- **Homes:** `steading.gd` (`draw`, `finish`; kinds croft, mound, tree, barn, byre; any seed gives another one). Each is open and furnished. The mound is `mound_home.gd`, the hollow tree `tree_home.gd`, barn and byre `farm_houses.gd`, the thatch `straw_roof.gd`.
- **Crops:** `west_crops.gd` + `west_crops.gdshader`. Noah: no crop may be recognizable. Ears and gourds face the Wall (-z). Three finenesses a plant, a plain one throws the shade.
- **A lamp with a shadow draws the whole farm six times more.** The hearth's shadow is only there within 10 m (`Steading._fire`); before that one farm cost 11M triangles a frame.
- Pictures: `tests/west_studio.gd -- --what=home:croft:5 | crop:earleaf | bed:bonegrain | stone:...` (one thing alone, half a minute), `tests/town_far_shots.gd -- --land` (in the land; centres are at x above, z -79, -217 and about -174).
- Critic: every home, outbuilding and crop 8 or more.

## The outpost's map is one land, and so is the land (Jan 1, thread "Blend and load the whole outpost map")

- **Map.** `reach_chart.gd` draws the whole outpost as one drawing: the town (`town_chart.gd`, its base) and the land on both sides; the Map tab shows it live (section above), the corner map has three pictures of it at one sharpness. Ground and wood edge come from the place in the world alone (`town_chart_ground.gdshader`).
- **It follows the land by itself**, on every start: heights from the baked grid (`ReachShape.grid`), brink, `ReachPlaces.SPOTS` and `WAYS`, trees from `Reach._scatter`. No picture to bake. A new kind of place needs its small drawing in `ReachChart._place()`.
- **All three are there at once**, before the loading screen lifts: `MapCharts.capture_outpost()` reads the sides on a worker while the town is built, then prints the three pictures and hands them out together with the drawing. `capture_sides()` is gone. Test: `tests/map_load_test.gd` (prints the times). 
- **Land at x 272, both sides.** The wood's floor stopped 2 m short of Reach's land and the bare sheet under it shone through as a bright strip (`outpost_builder.gd`, `_forest_floor`). Ring road and Cliff Walk stopped 10 m short of the roads they run into (`TownBuilder._stamp_all`, its end), and so did the low wall along the brink (`Reach._brink`). On the map both roads are one stroke from end to end (`TownChart.RUN_ON`). The town's wood goes on for `Reach.JOIN` metres and thins out (`Reach._join_wood`, dice of its own: no older tree moved).
- Pictures: `tests/town_map_shots.gd -- --joins` (map), `tests/town_far_shots.gd` at x 272 and -272 (land, whole town needed).
- Critic: map 9, land 8.5. Left: the Wall's own rock changes from flat slabs to round rock in a straight upright line above both joins (x about 290 and -290), older than this; the Wall's files were not touched.
- Measured in the cloud, drawn by the processor: before, the middle came while loading and the sides took 3.0 s more when the map was opened (0.3 s now). The load itself does about half a second more work on the main thread here, all behind the loading screen; not timed on a real graphics card.
## One page at a time, and a little say in the air (Jan 2)
- **Never two menus.** The land beyond had two `GameMenu`s (beyond.gd's and one from Journey): losing the window opened the hidden one, Esc then only reached the other. Journey's is gone, and `OneMenu`
  (`scripts/ui/one_menu.gd`, one node in Essentials) watches over every page: the game menu gives way to a talk, shop, card or scene; of two other pages the newer stays; Esc nobody took closes the newest;
  "talk / use" never reaches the world behind a page; death and setting out through a gate shut all; hands or pointer a page forgot to give back come back after half a second.
  `GameMenu` doesn't open in the dark, on the way through a gate or in death. **A new page needs the group `modal_ui`, `is_open` and `close()`.**
- Esc turns the page of a talk, and gives the last answer if that is a leaving one (`DialogueBox.LEAVING`). Fast travel: nothing hurts you from the first step until you see again. Any blow shuts any page that has `close()`.
- Test: `tests/one_menu_test.gd` (108 pairs of pages, storms of keys, a gate, death; about 3 minutes).
- **Skill tree:** a click (A) only chooses a star (`SkillsTab._picked`: heavy ring with four points); its card stays and IMPROVE on it spends the point. Hovering reads while nothing is chosen; a click on the sky or B lets go. Test: `tests/skill_choose_test.gd`.
- **In the air** the player can bend or brake a jump by `Adventurer.AIR_CONTROL` (0.3) of its take-off speed, never faster, never round. Mounts: none, as before. Test: `jump_forgiven_test.gd`.


## Hidden test menu, F3 (Jan 1, `scripts/testing/`)
Press F3 on the title screen for a test journey; F3 again in the game opens its menu: gold, level, gear, any item, any story or side quest step,
any person or place, hour, weather, gates.
- It lives in a save of its own (`SaveGame.TEST_SLOT`, `user://test_journey.cfg`), in no list, never found by Continue. Everything in `test_journey.gd`
  asks `SaveGame.in_test()` first. It can't be played together. New tools belong behind the same question.
- `test_journey.gd` sets money, level and quests; `test_travel.gd` takes you somewhere and waits until the land stands; `test_menu.gd` is the pages.
- **A story step that gives or takes a thing, or sets a flag or a choice, needs its line in `GIVES`** (`test_journey.gd`), or a jump past it leaves you without.
- Test: `tests/test_menu_test.gd` (its head says how): `-- paper` about a minute after a quest change; `-- places` goes everywhere, 15 minutes;
  `-- --pictures=DIR` draws every page. Tests given to `--script` can't name autoloads, so the checks sit in `test_menu_checks.gd`.
## West of the town: gentler land, carved name stones, a crofter's home (Jan 2)
- Hills west of the town are 5 m high, not 15 (`ReachShape.HILLS_WEST`); the royal barrows keep their height. Bake again after any change: `tools/reach/bake_reach.gd -- west`.
- Name stones outside the town (`Carving.old_stone`): shape and letters are carved by `tools/reach/name_stones.py <cairns|kindled|crowns>`, packed by `tools/reach/pack_name_stones.gd`, then `--import`. Shader `name_stone.gdshader`.
- `places/steading.gd` draws a small home with its room: `draw()` on the worker, `finish()` for door, lights and smoke. Kind "croft" so far; not set down anywhere yet, farms follow.
  A new kind uses `_wall`, `_floor`, `_hearth`, `_pallet`, `_stone`, then `_settle()` (gives limewash, mud and floor their metres, so damp, soot and cracks run on) and `_handle()` (old dark wood).
- `places/straw_roof.gd`: thatch straw by straw with ropes and weights. Material keys in `town_mats.gd`: `hand_straw` (`_in`, `_new`), `hand_hay`, `croft_wash`, `clay_daub`, `earth_floor`, `field_stone`, `house_stone`,
  `hessian`, `roof_moss`, `house_wood` (`_dark`). Shaders `croft`, `straw`, `roof_moss`. A door look may carry `iron`, a colour for rusty fittings.
- One piece alone, a few seconds a picture: `tests/west_studio.gd --what=home:croft:3` or `stone:cairns`. Critic: land 8, stones 8, home 8 outside and inside. About 300,000 triangles and 220 draws close by.


## Rocks, where things meet the grass, paths, paving, the well (Jan 1)
- Rocks: `tools/rocks/carve.py` carves 13 shapes, `tools/rocks/pack.gd` packs them into `scripts/outpost/rocks/rock_*.res` (0-7 great, 8-12 small; all closed). Use `OutpostRock.great(k)`,
  `small(k)` and `lay(mesh, at, seats)`; `seat(over, fall, size)` tells a stone where the ground is, and `loose_rock.gdshader` lets soil and moss climb its foot. `TownProps.boulder()` uses the same shapes.
  Never put the Wall's own `rock_material` on loose stones: its pictures are 9 to 150 m wide, so a boulder looks blurred.
- Ground at the foot of a stone: second channel of `LitterMap`, read by `tp_foot()`; grit by `tp_grit()` (turf_paint include; forest floor and town ground).
- The trail to the Wall is painted into the forest floor (`ForestFloor.trail_picture()`); the see-through ribbon that lay over people's feet, and its shader, are gone.
  Town lanes: `town_ground.gdshader` and `town_grass.gdshader` work out the same `into`; change both.
- Grass on paving stands only in the gaps: `Cobbles._joint_map()` bakes the way to the nearest gap for one patch, `town_grass.gdshader` `under_stone()` repeats the sum of `cobbles.gdshader` that says which stones lie there.
- Well: `well_shaft.gdshader` is a flat lid that draws a shaft and water by following the eye (land and paving have no hole there).
- Statue (`old_giants.gd`): `_packed()` fills the base under broken blocks; collision follows the courses.
- Pictures: `tests/wood_edge_shots.gd` (slope before the Wall, Vulkan, `--serve=DIR`), `tests/place_studio.gd --grass --with=plaza` (town).


## Towards 90 fps in town and beyond (Jan 1)
Noah wants over 90 fps (a frame under 11.1 ms) in both on NoahsPC; the slow spots took 14 to 21 ms.
- Done: the potion slot (`quick_slot.gd`) sorts the pack only when it changes and is drawn on change; a gate more than
  435 m away works out its lamps and sights every 16th frame (`gate_sights.gd`). Cloud, beyond: 3.4-4.3 -> 3.1-3.5 ms.
- PC, Jan 1 (`/mnt/project-files/perf/jan1_part_cost/`): town 11-18 ms, held up by the processor; beyond 12-19 ms, held up
  by the graphics card. SSAO cost 4.4-5.8 ms beyond: it needs every normal, so Godot runs each opaque surface's whole
  fragment shader twice. `FirstPass` (`scripts/essentials/first_pass.gd`, `art/shaders/include/first_pass.gdshaderinc`)
  skips all of it the first time. A NEW OPAQUE SHADER of more than a few lines should use it too: wrap the body of
  `fragment()` as the include says. Not for shaders with discard, ALPHA or DEPTH.
  Shaders whose body sits in an include (town_surface, plant_bark_body, plant_card_body) were missed at first and have it since PR 626:
  the cloud draws one town building 23-46% faster, and it looks the same. `vrm_toon` and `climb_rock_body` cut holes and still do it all twice.
- Ruled out: `--render-thread separate` (Godot 4.8 hangs in the town: two of its own locks wait for each other).
- To measure: `tests/part_cost.gd` switches one thing off at a time at the 7 slowest spots (`--base`: only the frame
  times); PC runner `tools/perf_pc/part_cost.ps1`, which also tries `--render-thread separate`.
- The figure in the bag menu (inventory_tab.gd) has its stage's process_mode off while the bag is shut: it was posed, hair and all, every frame of play. Monsters out of view move every 12th frame unless they attack, and past 95/160 m every 6th/8th (MobRig._pace); cloud, 43 monsters out of view: 0.66 -> 0.25 ms a frame.
- People resting out of the picture (their shadow too, CharacterLook.could_be_seen) are taken out of the renderer as well (_take_out), said to the RenderingServer only. OutpostHosts asks far interactables less often. The compass strip and the minimap redraw only what moved; the minimap's rim is its own node. The strip is three layers: plate, band of letters (drawn once all the way round, slid, faded by compass_band.gdshader) and signs; no Controls, a Control whose own corner left the picture isn't drawn.
- Glasswind Steppe's glass grass (0.93 M triangles, drawn twice) is in squares, so what is behind you isn't drawn. `part_cost.gd --inside=NODE` switches the children of one node off, one kind at a time, and their shadows.
- `tests/part_cost.gd -- --passes` with `godot --gpu-profile` and `debug/settings/profiler/max_timestamp_query_elements=4096` in override.cfg: every pass of the renderer, graphics card and processor, nothing switched off. `godot -d --profiling` prints the dearest script functions once a second.
- **The desktop icon plays on Godot's engine for finished games** (Noah's yes, Jan 1; on the PC town 76 -> 81 fps, beyond 81 -> 90). `tools/windows/desktop-icon/Play The Wall.bat` still uses the editor engine to get a
  new version ready, then starts `TheWallFast.exe` from inside the game folder: that engine takes no `--path`, `--script` or `--import`. An empty file `old engine.txt` beside the bat goes back. It keeps printed lines
  back unless `run/flush_stdout_on_print` is on (project.godot; without it godot.log stays empty). Tests on it: `/mnt/project-files/perf/release_engine/README.md`.
- **A node kept outside the scene must be freed when the game closes**, or it outlives the renderer: the engine for finished games then crashes on every close (the editor engine usually gets away with it).
  `VrmBody` keeps the people read from files that way; `VrmBody.let_go()`, called as Journey leaves the tree, frees them. To look for more: `godot --headless --verbose`, quit, and search for "Leaked instance" of
  a MeshInstance3D or MultiMeshInstance3D, or print `Node.get_orphan_node_ids()` while playing. A `X.new()` followed by `continue`, or assigned over, leaks a node each time (reach.gd did, 3,600 of them). Still open: closing while scenery is being built leaves what the parked builder held (rare, the save is written before).
- **The land below the cliff is in pieces.** `CliffVista._in_parts` cuts the coarse land into NEAR, LEFT, RIGHT, SEAM and COVERED (node names `Terrain`, `TerrainLeft`, ...): COVERED is hidden once
  VistaFront's finer land stands, and only SEAM still cuts itself dot by dot (`vista_terrain_cut.gdshader`, same body as `vista_terrain.gdshader`). Everything else skips its work in the depth pass
  (FIRST_PASS), which a shader with `discard` cannot do. Before, this cost Noah's card about 1 ms at every town spot. Change the look in `vista_terrain_body.gdshaderinc`.
- **Fields of small things sleep while far off.** `scripts/essentials/near_only.gd` takes MultiMeshes with a `visibility_range_end` up to 1000 m out of the renderer until the camera comes near: the engine looks at every one in range or not, for the picture and for each distance of the sun's shadow. It watches the town, the healer's garden and the rim's shores and regions; `NearOnly.watch(root)` for a new field. Test: tests/near_only_test.gd (needs Vulkan).
- **Jan 1, the first gate and far things beyond.** The loose stones at the first gate cost 2.8 ms on Noah's card: Godot chooses one version for a whole MultiMesh, by its nearest corner and by the size of the mesh, not of its copies. So lay small copies in squares, sorted by size, and set `lod_bias` to the largest copy's scale (`GateSights._shingle`). A gate's carved blocks cast no shadow of their own any more; plain boxes turned inside out do (`ShaftGate._shade`). Castles, ruins and gate crags get coarser far versions after arrival, one surface at a time on a worker: `scripts/beyond/far_later.gd`; anything large made in code beyond should be handed to `FarLater.add`.

## The frozen wave goes up without holding the game up (Jan 1, thread "Make the land beyond run smoothly")

The uneven spots (-462,-116) and (-558,99) of the lag walk cost nothing themselves: the walk comes from (-395,-1651), and the Unfallen's street was
still going up 1,500 m behind it, for 17 s, in pieces of up to 130 ms.
- `BeyondHouse.put_up()` (`scripts/beyond/beyond_house.gd`) is `TownBuilding.build()` with walls, furniture and doors drawn on a worker. Use it for any
  house that goes up in play. The town keeps TownBuilding (its cache depends on that folder). Every mesh, solid shape and door swing came out the same.
- `LootModels.ready_made(id)` and `PlantMesh.whole_ready(species, toon)` shape a treasure or a far tree on a worker the first time; then `build()`/`whole()` as usual.
- Cloud, headless at 60 fps: frames over 25 ms 27 -> 2, worst 136 -> 42 ms, standing after 12.6 s instead of 17.4. Left: 35 ms for the wave's own
  solid shape (`wave_shape.res`), 33 ms for one sleeper's clothes.


## Land's End and the west side mended (Dec 31, thread "Fix the outpost's other far end")

Noah: check the outpost's other far end and fix anything that looks bad; a second agent as critic, nothing passes under 8.

- **Land's End** (`west.gd`): `draw_last_bell` (broken plinth, mended frame), `_end_stones`, `_rough` (knots of grass and scrub, blocks thrown in off the wall,
  clods at the road's edge), `_last_tree` (wind-bent, cloths and bells in it, a kneeling pilgrim), and a real camp beside each wagon (`_camp`, `CAMP`).
- **The brink's dry wall** (`reach.gd`, `_dry_wall`, `_wall_kind`): eight pieces, 0..3 stand, 4..6 worse and worse, 7 gone altogether with its stones rolled inward.
  All are as high at their ends (`WALL_END`). More fall toward both ends of the land; in the west whole gaps (the collision behind them is unchanged).
- **Stones in the open are not black** (`Reach.lift`, `in_open`): the sun stands behind the Wall, so one always sees the shaded side. Out here the stone
  materials are copies with a warm, brighter shade. The town keeps the cool one. A new stone surface for the reach: add its key to `LIFTED`.
- **Headstones** lean, and some have sunk (`West.rows`; the third entry is the turf's own place, which stays down). Theirs is a lighter shade still
  (`lift(mesh, true)`): at the `in_open` shade the small ones were black pegs against the straw. Plants on the barrows throw no shadow (`_place`): a low sun made stripes.
- **Grass** west of the graveyards stands tall here and short there (`_sow`, `high`). A patch may be taller than wide: `town_grass.gdshader` takes the
  blade's width from the X axis of the instance, not Y, or the blades turn into leaves.
- **Ground** (`town_ground.gdshader`, shared with the town): puddles run together in some places and are dry in others, soft muddy rims, none on slopes; road
  edges more ragged (same sum in `town_grass.gdshader`). `tp_afar`: painted far flowers no longer paler than the grass (they read as spilt lime).
- **Rubble** (`Rockfall.cover`): real stones over the heaps, rolled out past their edge. Fallen Wall rock closes the last strip instead of a masonry wall.
- **Galleries in the Wall** (`cliff.gd`) wear the Wall's own rock; their banners were plain white because `J.cloth` puts its dye in the vertex colours
  of the surface "canvas": a mesh built by hand must pass them on.
- **Dark line across the grass**: odd facets of the Wall's far pieces threw it. They cast no shade beyond x 270 (`TheWall._far_side`).
- **Old signs**: `Carving.post(..., 0.0, true)`; old name stones: `Carving.stone(..., true)`. The words stay whole.
- **Rest of the west**: graveyards without black stones, lodge walls in uneven courses, lychgate footings of field stone, the Kindled fire, barrows that have
  slumped (`ReachShape.height`), a dozen cairns by the path, mourners worn by frost, camps with stony banks.
- The lodge is left out of `in_open`: under its roof the brighter shade made the stones look like cut paper.
- **Bake again** (`tools/reach/bake_reach.gd`, west and east, 20 s) after changing ReachPlaces WAYS/STONES, ReachFolk POSTS or a stamp. Every ground piece now has a
  skirt at its ends, which closed the thin light seams.
- **Pictures**: `tests/town_far_shots.gd` with `--land --serve=DIR`; the new command `cast=x0,x1,z` prints what throws shade on that line.

## Twenty gates carved into the cave (Dec 31, thread "Carve the cave gates into rock", `tools/cave/gates.py`)

Noah: the 16 gates stuck out: they should blend in, be older and dirtier, not brightly coloured, not flat, look carved out
of the stone, with the name of the land they lead to engraved. And four more: Everfall, Saltmirror, Nightfold, Wreckers' Shore.

- **A gate is a skin of the cave's own rock** (`gates.sheet`, about 48,000 triangles close by, with levels of detail): passage, worn edge, name band, and out until
  it sinks under the cave's rock. Same shader (`cave_rock.gdshader`, `#define GATE`), same baked light. `field.py` leaves a niche for
  it. `CarvedDoorway` only holds the place and the measures now; no node, light or material of its own.
- **Letters, sign, pick marks, cracks, dirt** are in `art/cave/gates.webp` (one picture a gate, the last one tiles in the passages; RG slope,
  B hollow or edge, A dirt). The shader lights the cut wall that looks down, where the candles are: without that the names look painted.
- **Rebuild** after a change: `export_plan.gd`, `python3 tools/cave/gates.py` (2 min; also the ward), `tools/cave/build.py 10` (11 min on 4 cores; `build.py 10 repaint`, 2 min, if only the kind of stone changed, not its shape), `pack.gd`,
  `--import`. A quick look at a few gates: `build.py 4 -45,-400,36,-318 draft`. A new name or a changed plan needs all of it.
- **Round a gate only the plain broken stone** (ROCK) is laid, tinted like what was there: the grain of PALE and FLOW looked like bark (`hard` in the
  shader; how far out: `build.py main`). Each gate has its own broken rim (`gates.sheet`), soot over the candles and damp runs (`gates.height`).
- **Jan 1, second pass.** Two keepers stand in niches in the jambs of every gate (`gates._keeper`, a small distance field looked at from
  the front, so they have real faces and folds): hooded, crowned, antlered or helmed; one holds the land's sign on a tablet. Their
  features are in the picture, only their soft mass is in the points. The hood of the arch stands out 0.4 m in steps, chunks gone,
  keystones on two of three, a third fallen at every fourth gate; heads from flat to pointed, some lean (`world` in `sheet`).
- **The passage turns aside** 3.5 m (`bent`), with a lamp round the corner (`model.candles`), so nobody sees its end; never quite black there
  (`dusk`). Its pictures run along the way as one walks it (`paced`), and the shader lays rock by those, not from the side (it smeared).
- **Floor and wall**: the floor is banked up against the walls; UV2.x carries, behind the picture's number, how far it is to the other surface
  (`near` in the shader: 2.5 m = 0.4): soil climbs the wall by that.
- **Sealed**: `warded` (instance uniform, `CaveModel.build(body, spawns)`) lights the stone at the runes. `gates.py way` / `ward` rewrite only
  the passages' picture / the ward. If `gates.webp` is imported while it is being written, its import settings are lost: git restore the .import.
- **The guardians' place**: part of their gate's mesh, so the bake lights them (needs `pip install scikit-image fast-simplification`); niches `gates.SUNK` deep. UV2.y = -1 minus 1.5 times the height over the niche's ground marks them for the shader (`figure`, `out_of`). `BARE` (jambs without one, also a bit mask in the shader), `ROBBED` (only feet left). Changing a guardian or a niche = gates.py, build.py, pack.gd. Four kinds of hood (`form` in `sheet`). The band behind the name is smoother and paler (`name_band`).
- **The seal**: an inner arch stands out into every passage 1.5 m in (`STEP` in gates.py; `paced` counts its depth, so the picture isn't stretched on its
  front). On that front the outer runes are cut (`runes` in cave_rock, lit while `warded`), the wheel and the veil are `gate_seal`. `own` turns them
  differently at each gate. A second, plain arch stands 4.1 m in.
- Combed streaks on rock came from lookups squeezed by the slant: `larger` lays the rock 2.6 times as large there, and `wall()` leaves out a plane that
  a face is turned more than about 65 degrees from. Don't blur instead: that looks like clay.
- **Guardians from scans (Jan 2)**: `tools/cave/keepers.py` makes the eight who stand at the gates from free scans of real statues (makers in `models/cave/CREDITS.md`; fetched into /tmp/scans by `tools/sculpt/statues.py`), cut, worn, scaled; the lantern, antlers, slabs and pedestals are made there too. `python3 tools/cave/keepers.py [kinds]` writes /tmp/keepers/N.npz (body of 16,000 triangles and one picture seen from the front: normal RG, hollows B, depth A) and look.png; it must have run before `gates.py` (packs them into art/cave/keepers.webp) and `build.py`. 0 lantern bearer, 1 king with a keep, 2 antlered with a sword, 3 helmed with a banner; 4 veiled, 5 king with a banner, 6 antlered with keys, 7 with a lion: these four stand on a pedestal with the land's sign (`gates.sign`). Who stands where: `keepers.KIND`, mirrored by `TURNED`; `cave_rock.gdshader` repeats both formulas and `gates.BARE`. The shader takes the picture's normal where the body is seen from the front and its depth agrees, and models the faces with a light from the way. `out_way` (which way a gate faces) comes from cave.json `outs`. Close views: `tests/cave_shots.gd` c, d, q + gate number. Worn steps behind the seal at 5.5 m. Judged: 8 of 8 blind pairs won against PR 635, strict critic 6 to 7 before the last light on the faces. cave_walk_test needs `--fixed-fps 60` or it takes ten minutes.
- Trap: the first pictures after a shader change can lack whole walls (sky shows). Shoot twice. Trap: stopping build.py leaves its helpers writing for a moment.
- FLOW's own picture is no longer laid anywhere (it read as bark): broken stone in its colours. `slant`: seen at a slant the grain fades, else it looks
  combed. Crystals: dark garnet, `pure` in `cave_things`. Coloured light is paler (`LIGHT_IN`) and the cave darker away from lamps (`baked`).
  Stones no longer lie on steep walls (`model.stones`).
- **Which gates**: `BeyondTravel.SPAWNS`, easiest first. The four northern ones stand in `WallCavern.LATE_DOORS` (three at the end of dead ends:
  `door_spurs`), after the first 16, whose places did not move. In town they are Longfall, Saltway, Blind Door, Drowned Stair.
- **Sealed gates** show dull runes scratched on the dark (`GateSeal.build(..., worn)`, `art/cave/ward.webp`), not the bright ward of the far side.
- **Arriving in the north** builds the north behind the curtain (`beyond._build_north_now`); fast travel waits for it only when going there.
- The far-side trails leave the four gates out (`beyond_trails.gather_places`), so the shipped trail file still fits.
- Townspeople still speak of sixteen doors: the loading tip says the town counts sixteen and that there are four more.
- **The gates beyond the Wall (Jan 2)** are the twins of these, 2.15 times as large, hewn into their land's own rock. `tools/cave/far_gates.py [spawns]` calls `gates.sheet` without a cave (`A` None: a cliff of its own, `gates.cliff`, whose rim bends back 18 m out) and writes /tmp/far plus art/beyond/gates/*.webp (each gate's layer of gates.webp, so only the near one is loaded); `tools/cave/pack_far.gd` makes models/gates/<spawn>.res, `_solid.res`, keeper_N.res (shared by all gates; 100 + gate for the robbed ones) and gates.json (who stands where, `front`: how far out the face stands each metre, for ivy, roots and icicles: `ShaftGate._face`). Needs /tmp/cave/plan.json and /tmp/keepers. Run far_gates after any change to gates.py's carving.
  In the game `BeyondArch._hew` puts them up; their material is the terrain's own shader with `GATE` defined (`hewn_shader`), so rock, snow and colours are the land's; the block under `#ifdef GATE` near its end adds the carving, moss, dirt, what blows about there (`cover_*`, the colour of the ground) and lifts black rock a little where it was worked. `uncut` is for the fire bowls. The crag closes over the sheet's rim in `BeyondArch._carve`. ShaftGate with `hewn` set only makes the forecourt, fires and what grows there; its old masonry is used nowhere beyond any more.
  The way in is a mesh of its own (`<spawn>_way.res`), drawn without haze within 110 m (`HAZE_FROM`), or its dark looks like a wall.
  Ivy keeps off the engraved name (`_over_name`), roots follow the cliff's face, Stonehorn's standing stones are stretched boulders (`_drawn_out` turns their normals rightly: the land's shader takes a stretched stone's sides for tops otherwise). Icicles on the face were dropped: the metres grid of the face (`front`) is too coarse to hang them by.
  Blind against the old gates: 12 of 12 pairs won. Frames in a row: `--frames=10` with `--fixed-fps 30` (nothing flickered at four gates). Two Godots with the whole land at once run out of memory in the cloud.
  Look: `tests/far_gate_shots.gd` (any gates, seconds each after the first, no grass), `tests/arrival_shots.gd --views=gate,keeper` (the whole land, minutes). Check: `tests/beyond_arch_test.gd` (finds rock that hangs in the air).
- Look: `tests/cave_shots.gd -- <out> g0,n0,s0,i0 11 sealed` in Vulkan (gate 0 from the way, its name, the side, inside). Walk: `tests/cave_walk_test.gd -- 0,6`.

## The great maw round the fissure (Noah's picture, Dec 31)
The old narrow fissure is gone from sight: no crack above, no slit in the dark. `tools/wall/maw.py` holds the shape: `mass` (great
columns, up to 40 m out), `steps`/`sink` (the Wall sinks block by block over 90 m), `hole_half` (the opening), `SPIKES` (12 giants,
split like slate), `_rows` (second and third row behind them, darker each), tufts of teeth low down, `cleft` (the gully at x -95 to the
Whispering Crack). `great()` in `carve_foot.py` makes the rock: hollow at once behind the brim, `throat`/`black` make it dark.
`Rockfall.beside/face`, `Rise.scree` and `tp_scree` (turf_paint) follow `mass()`: change them together.
- After any change: `dump_face.gd` near + high, `carve_foot.py <dir>` / `maw` / `high`, `pack_foot.gd` (as `bake_all.sh`); maw only: about a minute.
- The cave's own mouth is still the narrow one (WallCavern HW0, TOP). It must not show: cave_rock's `from_town` and wall_stone's `seen`
  make both pure black from outside. Brighten a picture (gamma 0.4) to check.
- Mist: `MawBank` sheets (the_wall.gd) at both sides, `MawBreath` (cave_dressing.gd) inside, a 13 s breath. The bone ribs at the entrance are left
  out (`CaveDressing.ribs()`, `models/cave/ribs.res` are unused).
- The splinters are no voxels any more: `tools/wall/shards.py` cuts every one from flat slabs with planes (scipy), `carve_foot.py <dir> shards maw` paints them,
  `pack_foot.gd -- <dir> shards` writes `foot/shard_0/1.res` (20 s in all; UV = metres across and along). `split` in wall_stone.gdshader draws the cracks and blocks.
- `bank` in the storm sheets' shader: one unbroken bank along the foot (`MawBank0..2`), low at the way in (`keep_clear`). `tp_sombre` (turf_paint): duller grass up there.
- Since Jan 1 (Noah: on until a 9): `shards.py` also cuts the wall beside the hole (`blocks`, upright pillars, and dim blocks lining the hole) and `tall()` cuts the pillars over the
  whole Wall up to 750 m (`foot/tall_0/1.res`, `carve_foot.py <dir> tall high`); `loose()` makes six broken chunks (`foot/chunk_*.res`) which `Rockfall.strew` lays on the last steps.
  Detail comes from `art/textures/wall_slate.png` (`slate_tex.py`). `stone()` in `carve_foot.py` is the one place for the stone's colours. `MawGlow` (cave_dressing.gd,
  maw_glow.gdshader): the cold light far in, gone within 22 m. The pale slits beside the cave's mouth were the rim of the "Lower" face (wall_shape.gd, factor .02 behind the maw).
- The stone's surface is the cave's photo scan (`art/cave/rock.webp` layer 1), laid flat on every face. Pillars stand in two rows (`layer` in `blocks()`), the second fills the clefts of the
  first. `MawBack` (cave_dressing.gd): black sheet in the cave's crack, drawn only from 78 m off; without it the sky showed through at a slant. The blocks of one pillar share `column()` (shards.py:
  fold of the front, slate running on), so that it reads as one stone; the cracks across it are drawn in `wall_stone.gdshader`. An unseen steep
  roof over all that is solid (`roof` in `carve_foot.py shards()`, 31 m up) keeps whoever comes from above out of the crannies. `_gloom` (wallwood_builder.gd): duller leaves near the maw.
- To look: `tests/town_far_shots.gd` serves pictures without a restart, with `hide=NAME`, `show=NAME`, `foot` (reload the baked pieces), `ray=x,y` (what lies under a point).
- After moving rock: `way_out_test.gd -- --no-mobs --sets=town --at=0,-256,60` and `--at=-95,-275,24`. Two gaps it found are plugged in `carve_foot.py shards` and `SecretBuilder._crack`.
- Critic (blind, against the painting), closeness: 5, 6, 6, 6, 6; Jan 1: 6, 6, 6.5, 6.5, 7, 6, 5.5, 6, 6.5, 6.5, 5.5, 6, 6, 6.5, 6, 6.5, 6, 6, 6.5 (a critic alone swings by about 1).
- **The spikes are ridges of the Wall itself: `FANS` / `ridges()` in `shards.py`** (Jan 2; Noah: "like they are just rocks that were glued on. It should look like the natural formation of the wall, almost
  inlayed"). Each is one long pyramid whose foot is buried some fifty metres out in the cliff and whose point is over the dark; it is cut along the pillars' own joints, each piece a hand's breadth further in or
  out, and wears the slate of the pillar it crosses. A darker bundle behind each, short ones along the brim. Four traps: a flake's plane must be flatter than the ridge but still lean with it, or it takes the
  whole root off and leaves a flat cut; the foot goes under the LOWEST rock round it (`deep`), or its end shows in a gap; nothing is worn along a joint (`worn(joints)`), or pale lines cross the spike; only some joints cut through, each a little askew, or it looks sliced. Tried
  and dropped: pillars that bend over into the spikes (read as ribs or tentacles), bundles of loose plates (`fans()`, glued on). The older `SPIKES` ('giant', 'small', 'root') in `maw.py` are skipped in `build()`; they only remain
  because the teeth's and rows' chances follow on theirs: take them out together with the next new bake and run `way_out_test` after it.
- Rock that lies at its foot wears `OutpostRock.fallen()` (`loose()` in the face's dark colour; `Rockfall.strew` and `build` where `beside(x) > 0`): in the town's stone it lay there like chalk.
- The heaps there are whole mounds (Jan 2; Noah walked round them and saw open shells): `Rockfall.heap` falls off behind as before, the sheet runs 16 m back where `beside(x) > 0`, `strew`/`cover` also
  lie behind, and each strewn rock is told the true fall of the heap under it. Look at anything new at the foot from BEHIND as well (views from x +-13, z -286, back toward the town).
- **No seams** (Noah, Jan 1, night: "it looks pasted on"): pillars lean (`leaning()`), and one with nothing under it runs back into the rock (`hang`) instead of ending flat. `tall()` thins out and sinks from x 300 to 700, and the older rock darkens toward it
  (wall_stone). Inside, small stones go on over the cave's edge (`seam()`, light .49 = black from afar).
- The way in was pitch black for who stood in it: cave_rock's `face` (the Wall's look, sunk to 3 %) did not ask where the eye is. Now it and `from_town` both go by the camera's z (-254 to -282), `rim_of` greys the cave's
  edge, and wall_stone lifts what is painted black within 22 to 60 m (`painted`).
- `shaft()` cuts the big spikes and always reaches its point; `slab()` lost the long middle piece of most giants for a while, which is why they never read as one. `SPIKES` in `maw.py`: pairs that aim into the hole.

## Playing together (Dec 31, thread "Play together over home Wi-Fi", `scripts/net/`)
Two people on the same Wi-Fi, one the host, one the guest. **All three steps are built: being together, fighting together, sharing the town** (trading, Lily's
shelf, duels, quest steps, the strollers).
- **Whose is what.** Each computer runs its own whole game on its own save. What arrives is only ever shown, never saved as it comes, so neither save can be harmed by
  the other or by a lost line. Creatures are shared. Rival adventurers, companions, chests, shops and bought land are each player's own.
- `together.gd`, autoload `Together`: hosting, joining, finding worlds (a question by UDP broadcast on 24646, answered by hosts), the line (ENet on UDP
  24645), who sends what. Asleep (`set_process(false)`) for whoever plays alone. Messages are `[kind, data]` by `var_to_bytes`, not RPCs, so that two
  versions of the game can still say so to each other. **Raise `PROTOCOL` whenever a message changes**: the older game is then turned away in plain words.
  `SAME_GROUND` files that differ only bring a warning.
- `traveller.gd`: the other's body, an Adventurer without brain, walls or harm (`Combat.DOWN`, `Combat.AFAR`), 0.11 s behind the truth. `friend_mount.gd`: their
  animal. In the group "players", so people make way, and "friends", for which doors open; monsters hunt it, but what reaches it is settled in its own game.
- One sky: `WorldTime.shift` moves only `hour()` for the guest; `minutes`, `day()` and all that is saved stay the guest's own. `Weather.follow()`: the host's spells
  come and go for the guest too, each in the kind of the land they stand in. No shift during the guest's intro.
- The other plays Lily: `Together.lily_is_here`, and OutpostMerchants leaves her place behind the counter empty; the counter still trades.
- A line that breaks: the guest plays on alone and tries to get back for 3 minutes; the host's door stays open. Somebody silent for 8 s (a long freeze) is taken out
  of the picture until they are heard again.
- Menus: title, "Play Together" (`together_panel.gd`); in the game, the Friends page opens, closes or leaves a world.
- **One set of creatures** (`shared_mobs.gd`, child of Together; `friend_mob.gd`). Whichever game spawned a monster leads it; the other shows a `FriendMob`
  (`Mob.afar`), 0.15 s behind. Each blow is told when it begins (`Mob.attack_began`) and played on both sides. **Whether it lands on you is decided in your own game**,
  so rolls and parries count as you saw them. Your blows go to the leader as a share of its health, so each fights it at the level the place has for them.
- `bands.gd`: a name for every lair, camp, squad and warden band, so that the two games never fill the same place twice. A new way to spawn monsters beyond needs one.
  When both filled a place before they met, the guest's go, those still queued in `MobSpawner.waiting()` too.
- Monsters change hands (`give`, `take_over`) when their leader goes too far off, pauses for over a second, dies, leaves or the line breaks. So a settings page still
  holds your own world still (`WorldHold.alone()`), and theirs goes on.
- Loot and experience: each gets their own, for whatever they had a hand in or stood within 80 m of (`rewards`).
- `rescue.gd`: at zero beyond the Wall you go to your knees while the other can still come (30 s, then 20, then 12; within 250 m). They hold "Talk / use" beside you; hold
  it yourself to give up. Then you die as always. `traveller_mark.gd`: their name, health and the hand sign on your screen.
- **Trading** (`trade.gd`, page `trade_panel.gd`): "Talk / use" beside the other, or TRADE on the Friends page. Two piles; any change takes both yeses back. Once both
  agree the guest's pile is put aside in its save, the host settles and saves, then the guest does. A line that breaks or a game shut at any moment neither loses nor
  doubles anything: it is settled when the same two characters meet again (`met`). Quest things and favourites can't be given. What comes is checked by `pile_of`.
- **Lily's shelf** (`shelf.gd`, `shelf_panel.gd`): at her counter the other sees the bottles on the real Lily's shelf (`Brewing`) at her price, and the gold goes to
  her. On her Friends page she picks full price, half or a gift. The counter's own goods are one button further. The gold is put aside the same way until she has answered.
- **Duels** (`net_duel.gd`): the usual key (G) while you look at them, or the Friends page. `RingDuel` in town (each game places only its own player; it begins once both
  have chosen a weapon), on the spot beyond. Blows go over as a share of full health, so levels don't decide it, and land in the other's own game
  (`Combat.from_their_game`); whoever falls says so. `Combat.call_off`: the line broke, nobody has lost.
- **Quest steps** (`shared_quests.gd`): on the same step, both beyond and within 200 m, what one does counts for the other: creatures to fell, a boss, lights, things to
  find or pick up. `Journey.step_moved` and `SideQuests.step_moved` say so; `StoryBeyond.friend_did` and `QuestBeyond.friend_did` then do for their own player what
  they always do, so each gets their own items and words. Left to each alone: going somewhere, talks, choices, visions, duels, rivals, escorts, riddles, tones, and a
  quest only one has. A new kind of step that two can do together needs a line in `friend_did`. The Friends page says where the other's story stands.
- **Strollers** (`townsfolk.gd`): the 24 in the streets are the same people in both games (`seed_` and `cast`, told at the door) and the guest's walk after the host's
  (`NpcBrain.follow`, four times a second). Householders and shopkeepers live by the hour, which is shared already. The regulars (`PeopleOutpost`) are not led: whether they
  are in town and how they feel about you is in each save.
- Only three things from the other side reach a save: a trade, a bottle bought, and a quest step your own game then does for you.
- Tests: `tools/together_test.sh` (two copies on one computer; `TOGETHER_PARTS=town,beyond,drop`, `=share` (trade, shelf, duel), `=folk,quest` and `=fight,hand,leave`, each under ten minutes, one after the other;
  `VERBOSE=1` for every check). `tests/friend_mob_test.gd`: every kind of monster, one copy, about a minute: run it after a new monster or blow.
  Pictures: `tests/together_shots.gd` (`-- --town`, `-- --fight`), `tests/deal_page_shots.gd` (the two pages). Never tried yet on two real computers.

## The Far Beacon mended (Dec 31, thread "Fix the far beacon")

- Noah: "clearly there are a lot of issues at the far beacon". All in `east.gd` (`draw_beacon`, `_beacon_foot`, `_beacon_shed`).
- **Foot**: the three rings of big tilted blocks had one low drum for a body, so one sank in to the thighs, and the lean-to,
  wood, crate and barrel were stuck in them. Now worn flags to walk on, and ten boulders at the back, each solid in its own shape.
- **Lean-to and wood**: boards that end at the round wall, on rafters, posts and braces; logs stacked with `yard_things.logs`.
- **Things on the round wall** go by `beacon_face(y)` / `_on_face(angle, y)`: ivy (real `herb` leaves, off the door), mooring
  rings on eyes, window slits. They had stood up to 0.3 m off it.
- **Shelter** (`West.hut`) stood across the end of the Long Walk with the sign inside it: both are beside the road now. The hut
  has gables, a dark core (light showed through its joints), square corners and a footing; the gravekeeper's lodge is the same hut.
- **Fallen rock** (`Reach._rockfall`) keeps off the Long Walk and out of every place now; near the ends, where the land is
  narrow, it lay all over the path and in the wood shed. `ReachPlaces.SHELTER` is the hut's ground.
- `Towers._drum(..., rows)`: 4 = flat-faced stones; the default 2 looks like cushions from near by. The town's and mill's keep 2.
- `tm.weather()` is on for the whole place. Swept leaves (`folk_things`, "sweep") are a brown heap everywhere, mat `leaf_brown`.
- Tests: `beacon_solid_test.gd` (what one sees is what one stands on). Not timed on a real graphics card.

## The edge of the outpost blends (Dec 31, thread "Blend the edge of the world")

- Noah: "make sure the edge of the world blends" (hard bands of grass, brown and pale stone over the cliff; a ruler-straight
  grass edge, floating boulders and a black wedge in the minimap at the far east end).
- **The brow**: the turf rolls over the brink and hangs down the rock in torn tongues with earth along its edge.
  `ReachShape.brow / brow_drop / brow_out` give its shape; `bake_reach.gd` `_brow()` bakes it onto the rock's own triangles
  (meta "brow" of each piece); `scenes/outpost/materials/brink_brow.gdshader` paints and tears it. The rock starts right under
  the turf and is stained with earth at the top (vertex colour). Grass and the solid ground go down with it.
- **The cliff under the town** has the same rock and turf now (`land/town_0..4.res`, node group `town_cliff`); before it
  was the far landscape's smeared picture. `ClimbTrail` hides it while the intro's climb stands, which has its own face.
  It stays back behind the falls at x 140. Bake: `for s in west east town; ...` (see `bake_reach.gd`).
- **Far ends** (|x| > 2164): crumbled edge, rubble at the Wall's foot (`Reach.crags_of`), fallen rock never past the brink.
  The floating boulders were blocks in the carved Wall's own mesh: `tools/wall/trim_tips.gd` takes them out, and
  `bake_all.sh` now runs it last.
- `CliffVista._rim_z` lies behind the brink everywhere (it stuck out as a smeared shelf at x 300 to 370); if you move the
  brink, check that again. `TERRAIN_VERSION` 8.
- **Minimap**: shows the neighbouring sheet across the town's border (`beside`), and mirrors its last strip past a sheet's end.
- Tests: reach, cliff_safe, climb_course (run), under_town, town_map_shots. Not timed on a real graphics card.

## Round hills beyond (Dec 31, thread "Build the new giant fissure")

- Noah: "see how grassy hills are geometric? we should see if we can round these". The 4 m height grid bent too sharply.
- `BeyondWorldGen._round_row` (4 passes after `_break_row`, VERSION 26) spreads the bends on green ground; rock, snow, ash and
  steep faces keep their edges. Bends over 0.25 fell from 31% to about 7% there. `BeyondRim._round_row` does it outside the squares.
  Costs a few seconds, once, when the land is first made; nothing while playing.
- The order is now: break, round, `_cut_ways()` (passes, places, wave, castles), arrivals. So `generate(false)` is exactly
  what the passes are cut into.
- `BeyondWorldGen.ARRIVE` and `BeyondLandmarks.STANDS` pin the gates and landmarks: the hills can change and nothing moves.
- `bake_beyond_passes.py --mend` ends with "still walled in: 2" (354, 1747 and 1524, 921): main had the same two before.

## Every rock in the outpost is photographed stone (Dec 31, thread "Texture all the outpost rocks")

- Noah: "all the rocks in the outpost should be textured". The Wall's own fallen rock (`Rockfall`, the heath) already was; the
  boulders on the open land both sides, in the wood, the town, the stream, the shrine and round the gates were smooth colour.
- `scripts/outpost/outpost_rock.gd` (preload it): `OutpostRock.look("crag" | "boulder" | "wood" | "stream")`. It is
  `rock_prop_pbr` with the land's photographs (the view off the cliff has them in memory anyway), turned to the Wall's grey
  (`own_color`, `own_grey`, new in the shader and off elsewhere), moss on top. `damp_height` below 0 now means no damp band.
- In a TownMesh use the surface `"boulder"` (or `"river_stone"`) for any natural stone: `TownMats.ROCKS` sends both to it.
  They are drawn by themselves, not in the shared "walls" draw. `"ancient_cut"` is for stone somebody has dressed.
- `Kit.rubble` is `"boulder"` by default. Not changed: fallen masonry, laid paving, rocks of the land beyond.

## The shipyard: solid timber, sails in the wind (Dec 30, thread "Fix see-through shipyard pieces")

- Noah: things were see-through; make the yard "more realistic and randomized"; the drying sails should billow.
- **Cause: `Kit.limb` faced inward** (its normals pointed into the wood, and `TownMesh.tri` turns faces to their normals),
  so every pole drawn with it, in the whole outpost, was a half shell. Fixed there; its foot is closed too.
  Test: `tests/round_timber_test.gd` (a second).
- `Kit.trunk`: a felled log, sawn ends with rings (`log_end.gdshader`). Mats `bark_felled`, `timber_fresh`, `log_end`.
- `scripts/outpost/reach/places/yard_things.gd`: log piles (each log rests on two others), planks on laths, sawing horses,
  pole scaffold with a whole floor, casks, crates, chips, the drying line. Everything takes a seed. Use these elsewhere.
- **Cloth in the wind**: `market_cloth.gdshader` has `billow` (how much wind), `billow_line` (which way its rope runs) and
  `through` (sun on one side lights the other). It hangs from its top edge, UV.y = metres down; each 16 m of UV.x has gusts
  and stains of its own: give `J.cloth` a `shift`. Wind comes from `plant_wind`. Example: `Things.hang`.
- `Shipwright.hull` takes `beams`: woods to pick each rib from.
- Pictures of one place in a minute, without the rest of the world: `tests/reach_place_shots.gd` (`name*2:` = two moments).
- **Old wood (Dec 31).** Noah: "everything looks too perfect. give it character. have the wood be rough, the fence posts be
  worn. it should look old. the colors should not be so clean". `tm.weather()` before drawing (and `tm.weather(false)` after)
  turns all timber into `weathered_wood.gdshader` (silvered, split, mossy, water-stained; `ground_y` per mesh = mud at the
  foot), beams and boards into `old_wood.gd` (hewn by eye, chipped, some broken off), poles crooked with worn tops, crates
  and barrels battered, iron rusty. On in the shipyard and the ship only so far: any other place takes that one line.
  Costs about 1.5 times the triangles there. Sails: `soiled` in `market_cloth.gdshader` (stains, holes, mends).
- Not timed on a real graphics card. The yard draws about 0.1M more triangles than before from its busiest side.

## Smooth ground and level streets (Dec 31, thread "Build the new giant fissure")
- Noah: "the sharp angles in the grass gotta go" and the ring road "should probably all be pretty flat".
- `TownGround.soften(held, ways)` runs last, after `level_plots()`: whatever is steeper than `BANK` (0.42) becomes a soft
  bank, except under houses, yards, stalls, manors, the stream, and where `TownTerraces.holding()` says a wall, stair or pit
  will stand. `_level_ways` lays every road, door path and manor way level from side to side, smooth lengthwise.
- The first six rows (z < -196) stay as they were: the forest floor meets the town's ground there.
- `before`/`unclimbed` are not softened, so walls, stairs and planting stand where they stood.
- Test: `tests/ground_folds_test.gd` (20 s). `props_seated_test`: 20 or so, all old (twigs, hung goods, stream lip, smoke).

## The outpost runs along the whole Wall (Dec 30, thread "Open up both sides of the outpost")

- Noah: no side walls; the outpost reaches the edge of the mountain both ways, graveyards on one side, something
  creative on the other. The two side ridges are gone. Land goes on to x = -2200 and +2200 (`ReachShape.TIP`).
- **West, "The Long Rest"**: lychgate, the gravekeeper (Ivo Sallow), rows of graves, Kindled's Row (one stone for each
  time you died), climbers' cairns, the Kneeling Keeper, five royal barrows, willows round a pool, the last bell.
- **East, "The Moorings"**, Aster's old sky-ship harbour: gate, ropewalk, sail loft, the last shipyard (Marit Keel),
  kites, wreck orchard, three mills, the far beacon. Give Marit 300, 800, 1800 and 4000 gold (or parts of beasts) and
  her ship grows through four stages; then she flies you to the cairns and back. Wagons run between stops.
- **Code**: `scripts/outpost/reach/`: `reach_shape.gd` (land, road, brink), `reach_places.gd` (where things are: positions,
  level ground, footpaths, names on the map), `places/west.gd` and `east.gd` (`draw_<place>` on a TownMesh,
  `finish_<place>` for lights and signs), `reach.gd` (brings pieces in and out round the player, a worker makes them),
  `reach_works.gd` (ship, wagons, bell, graves, people; saved in `SaveGame.extra["reach"]`; loaded at runtime on
  purpose, since tools without autoloads compile the rest), `reach_lines.gd` (what the two say, recorded).
- **After changing ReachShape or ReachPlaces, bake the land again** (15 s, files in `reach/land/`):
  `for s in west east; do godot --headless --path . --script res://tools/reach/bake_reach.gd -- $s & done; wait`.
  Spoken lines: `tools/voices/dump_lines.gd`, then `tools/voices/render.py`. The Wall is carved full length: `tools/wall/bake_all.sh`.
- The turf is painted by the town's own `turf_paint.gdshaderinc`; `rise.gd` gives the climb to the Wall here too.
- Maps: `reach_chart.gd` draws both sides, `town_chart.gd` says where they begin, `map_tab.gd` shows the one drawing.
- Spruce, fir and pine 38 to 130 m off were bare poles in the whole game: their middle shape now has every whorl.
  Water without wind: material key `still`. Far snow in the cliff view settles to one calm colour with distance.
- Dec 31, second pass on the critic's words: `tp_drift()` (turf_paint) lays drifts of ripe, deep and red grass beyond
  |x| 268, blades and ground alike; graves lie on terraces (`ReachShape.TERRACES`, `West._terraces`, `_tomb`); a way in
  `ReachPlaces.WAYS` may carry its own points and gets cart ruts when wide; `Shipwright.hull` takes `torn`; `places/cliff.gd`
  hangs galleries, waterfalls (`long_falls.gdshader`) and birds on the Wall; `East.sunlit()` is cloth the sun shines
  through; `light_beam.gdshader` is the beacon's beam. Blind critic: 7 of 10 twice (best 8). What it still wants: large
  ledges and layers in the cliff itself, stronger light and shade by day, more people and wear round each landmark.
- The fallen rock at the Wall's foot runs on beyond |x| 267: `Reach._rockfall` lays it with `Rockfall`, a stretch at a time.
- Tests: `reach_test.gd` (both sides, ship, wagons, bell, graves, saving), `town_map_shots.gd`. Pictures in Vulkan:
  `town_far_shots.gd -- --land --ship=4` (only the land, ready in 30 s).
- Critic: 5.5, 6.5, 6.5, 6.5, 7, 7 (statue and pool redone after the last). What they still want: a wreck that reads as a ship from
  its bow, sunlit colour on the kites, more change of colour in the wide turf.

**People and wear (Dec 31).** Noah chose "Add people and wear only". `reach_folk.gd` has everybody: POSTS stand and work,
WALKS go to and fro, led without physics; they come within 120 m and leave at 150 m. The bake paints worn earth under them, so bake again
after a change there. `places/folk_things.gd` lays the things of each work round each post. New hands in TownWork: mourn, kneel, wind, fly,
marvel, talk. `town_far_shots.gd --land` shows them (pictures need CharacterLook.all_awake). Critic 7.0 again: what it still wants is
light with one bright subject by day, ledges and calm planes in the cliff, softer path edges; it also calls the ruins high on the cliff
see-through, the beacon's beam solid, the mill's tracks hard-edged and the Barrow's crown a toy. Left alone: outside this choice. Then more clutter
at the work places, one critic score, tests/reach_test.gd, tests/people_test.gd, town_cost, tools/playtest.sh, merge.

## The land climbs to the fissure (Dec 30, thread "Slope the land up to the fissure")

- Noah: town as it was, but from just north of the plaza the land goes UP to the Wall, so the fissure is on the
  horizon from anywhere and the town can watch you hike to it. Replaces the 7 m rise of item 5d below.
- `scripts/outpost/rise.gd`: starts at z -80, steady 14.5 % from z -120, level at `Rise.H` (23.8 m) from z -276.
  `Rise.over(h, z)` lays the climb over older ground without a dip; `heath(x, z)` is the open grass by the trail
  (no trees, few logs); `brook(z)` steps the stream into flat pools and short rapids. Works at any x.
- THREE COPIES must agree: `rise.gd`, `art/shaders/include/turf_paint.gdshaderinc` (tp_climb, tp_heath, tp_brook),
  and the pool lines in `town_builder.gd` `_rapids`. North of z -80 ask `ground.water_y(x, z)`, not `WATER_Y`.
- The brook starts at the Moonwell: `TownBuilder.spring()`. Rapids: `art/shaders/rapid.gdshader`.
- Trees and bushes stand where they always did: the dice that place them look at `ground.unclimbed` and at a throwaway
  copy of the old walls and ruins (`_dice_of_old`). Keep that if you reshape the ground again.
- North of z -200 the land also has swells, a shallow valley to the fissure and ground heaped against the Wall:
  `Rise.swell(x, z)`, read off `Rise.GRID`, on which both ground sheets lie. Ask `Rise.north(x, z)` there, not `at(z)`.
  The plants, outcrops, drifts and fallen rock on it: `wallwood_builder.gd` `_dress_heath()`. The Wall's face stands at
  z -292 to -298, so anything put nearer than wall_z + 6 is inside it.
- Old bug fixed: `PlantField.settle()`; near trees and ferns were drawn at the old ground, so they sank as one came near.
- Blind critic, land only: 5.5, 5.5, 6.2, 6.5, 6 of 10, NOT the 8 asked for. Side by side with the old land the new one
  won all three views (7:5, 6.5:6, 6.5:5.5). Its open wishes: more scree and broken rock where the Wall meets the grass,
  richer middle distance from the town, the boulder island in the trail. The stick-like shadows on the trail near
  z -245 at midday are real sun shadows, not from the wood or the trail; what casts them was not found.
- Dec 31, the critic's wishes: `wallwood/rockfall.gd` (`Rockfall.sites/cones/build_heaps/build`: slabs, scree and earth
  heaps along the Wall's foot, for any x; `heap()` adds to the height), `wallwood/trail_banks.gd` (turf lips, solid),
  `Rise.scree()` = `tp_scree()` (change both), rutted trail in `wallwood_floor.gdshader`, loose stones instead of
  stepping discs, `town/slope_meadow.gd` (drifts north of the houses). Blind critic after two rounds: 5.5 and 5.5, so
  stopped as agreed. Still wants: a really sunken trail (it is a ribbon laid on the ground), terraces and outcrops on
  the climb, denser clumped grass, the cobbled road less clean. Nothing done at the fissure's mouth: Noah is choosing a
  new shape; the four "hero" sites, the 12.5-17 m gap in `heap()` and `Rise.scree` must follow its width.
  Draws (Vulkan): from town (7,-121) 1402 before, 1460 now; on the trail (-7,-239) 890 before, 1020 now.
- Tests: outpost_test, bridge_test, street_clear_test, props_seated_test (21 not seated before, 23 now: two stable-yard
  pieces 6-7 cm, and a yard piece near (121, -167) hangs 0.31 m), town_test. They now ask Rise/ground for heights; write new ones the same way.

## Light, fog and puddles (Jan 1, thread "Improve the lighting and fog")
- **White mountains at night**: while a scene is being changed no scene is current, and `CliffVista` and `TheWall` then took the first light and air in the whole tree: the bag
  menu's own little picture (always day, no sky). Anything that looks for the sun or the air must ask for its own `get_world_3d()`. Check: `tests/town_far_shots.gd -- --land --bag`.
- **Town**: `day_night.gd` has an `AFTERGLOW`: until the sun is at -0.20 the bright sky still lights one side of things (never flatter than `LOWEST`), then the moon takes over;
  `moon_energy` is stronger in town than beyond (`BeyondAtmosphere` sets its own). `town_surface.gdshaderinc` sets AO by direction (open sky above and away from the Wall), so walls and statues have shape in shade.
- **Mist at the Wall's foot** (`MawBank`): 16 to 35 m high and before the pillars. At 118 m and between them it stood like pale columns with cut edges.
- **Rain beyond**: `depth` in `weather.gd` KINDS: thinner grey air, darker than the sky's bright edge, so ridges stand in layers. `_evening()` in `beyond_atmosphere.gd` lifts the shade when the sun is low.
- **Puddles** (`gate_mirror.gdshaderinc` `glance_of`, `gate_pool`, `sign_mirror`, `sign_terrace`, `terrain_pbr`): the ground shows through, damp edge, soft faint reflection. Ice and black glass keep their shine.
- Not timed on a real graphics card; no new pass, light or texture was added.

**Nothing may flash.** DayNight writes the plain light every 4th frame, BeyondAtmosphere (priority 100) tints it. Anything that reads `env` or the sun each frame must have `process_priority` above 100, or it sees plain and tinted by turns: a 15 Hz strobe (the Unfallen and all falling weather did, Jan 2). Check: `tests/no_flicker_test.gd`.

**Lights on the fen's water** (`water_pbr.gdshader`, `fen_lights`): thin broken streaks under the giant hands' lights and the huts on the toad, put out when something stands before the light. Reeds taller than the eye stand small within 3 m of the camera (`plant_card_body.gdshaderinc`).

**Sun and moon stand over the open side** (`WorldTime.open_side`, set by DayNight): out over the cliff in town, out over the land beyond, never behind the Wall. So the Wall's face is lit by day on both sides. `tests/day_night_test.gd` checks it.

**Water in square tiles** (Stillreed on a real graphics card): a noise whose `hash` is `fract(sin(..) * 43758)` can round one corner differently for the two cells sharing it. For water use the whole-number hash in `town_fen.gdshader`.

## The first look out of a gate beyond (Dec 30, thread "Make the land beyond look stunning")
Noah: every colour and texture was flat on arriving beyond; it must feel like mystery, horror, wonder.
- Ground mist: `scripts/beyond/ground_mist.gd` + `art/shaders/ground_mist.gdshader` (`include/ground_mist.gdshaderinc`), one full-screen
  pass right after the post pass. Exact, no noise per pixel, so no grain. It lies on the land's own height, blurred to 32 m. The lake shader calls the same code.
- Each land's air: `AIR` in `beyond_atmosphere.gd` (mist, its colour in sun and in shade, zenith, cloud). `SUN_PUNCH`, `SHADE_DEPTH` set sun against shade everywhere beyond.
- Sights: `scripts/beyond/gate_sights.gd`. Before each gate stands something enormous (robed watchers, a skull, planted swords, hands from the fen,
  a horned skull and its chain, people of ash, floating masks, giants holding a doorway). The table `SIGHTS` says what and where; a land's second gate
  has it mirrored and in other sizes. `lay_out` finds ground off the trails that no hill hides; trees keep the line of sight open.
  With them: `GLOWS` (the light in a skull, a hood, a doorway), `ELDERS` (giant trees framing the view), `MARKERS` (graves, swords, ribs along the
  old paved way), nine circling birds. The rocks hanging in the air at the two Shimmer gates are meant to.
- The land falls away before every gate: `BeyondWorldGen._open_view` (VERSION 24, trails baked again). `FIRST_LOOK` in `beyond.gd`: you arrive looking
  out over the land, not down at the paving.
- You arrive 14 m past the gate, on the lip (`_place_player`), turned up to 24 degrees toward the greatest sight (`GateSights.turn_to`).
- The Wall's far side now wears the same rock as the town side (`wall_stone.gdshader`, `iron` smooths the coarse mesh for a low sun). `wall_rock.gdshader`
  is no longer used; swapping it cut the frame time in software Vulkan by about a quarter at Shimmer.
- Sights keep off trails with their whole round, avoid hollows and never stand before the first one (`_spot`). `embers` in `monument.gdshader`: fire in the cracks.
- Pictures: `tests/arrival_shots.gd --plan=FILE` puts the sights where the real game put them (store_var of the land's `_sights`); without it they differ, as trails
  and landmarks are missing there. At Deepwood Hollow the Elder Tree is the sight, with a light behind it (`beyond_sites.gd`).
- Blind critics, a fresh one each round: 5, 5.5, 5.8, 6, 6.8, 7.0, 6.7 of 10 (desert 8, fen and frost lowest). They still want: water in the fen,
  darker woods in Deepwood, snow piled at the swords, a less bare hill behind the meadow. Compare `/mnt/project-files/beyond_look/`.
- The court's emblem (`ancient_stone.gdshader`, `medal_size`) is measured in metres now; it was one texture stretched over 5 m, the flat green disc.
- Ground relief from the open sky: `shade_relief` in `terrain_pbr.gdshader`.
- Pictures: `tests/arrival_shots.gd`, any gate and hour, Vulkan. With `--serve=DIR` it stays open and takes jobs (`gate`, `shoot`, `at`, `shader`, `run`);
  about 30 s a picture after the first. No towns, castles or mobs in it: the whole land does not fit in the cloud's memory.
- Not timed on a real graphics card.
- **Round three (Dec 31)**. Critic 6.5 (fresh one; side by side with round two five of six views won, one level). `VERSION` 25, trails baked again.
  - Mirefen Shallows: `_open_view` sinks the ground into the lake there (hummocks; trails on dry banks, read from the baked trails by `_ways_near`), the hands may
    stand in water, and `GateSights._still_water` gives the lake shader a still black round (`fen`) with the hands' lights as streaks (`fen_lights`).
  - `BeyondAtmosphere._mood_at`: within 110 m of a gate the air is wholly the gate's own land's (`GATE_LAND`): Deepwood Hollow had half a fen's, Old Root Grove the highlands'.
  - Elder Tree: `_heart_hollow` (`tree_hollow.gdshader`) faces the arrival at Deepwood Hollow; `Beyond._great_tree` makes you arrive turned to it.
    WHERE THE TREE STANDS is a search over the ground (`_find_site`): change the land near that gate and it jumps 400 m away. Check it after such changes.
  - `BANKS`/`_bank`: snow or burning rubble at a sight's foot. `monument.gdshader` `taper`: slimmer blades with a fuller. A sight with ten fields stands relative to the first one.
  - The far side of the Wall breaks down over its last 900 m (`WallShape._worn`). Fern card redrawn in `tools/gen_plant_cards.py` (leaflets two pixels wide read as a sieve of dots).
  - What the critic says keeps it from 9: sights larger in the frame and a second wonder far behind, a route down from a ledge in the dark lower third, finer sculpts
    (faces, knuckles, folds), a sky of its own per land, sharper ground.
- **One land first, Dec 31: Glasswind Steppe, the first land one enters (`GateLocks.FIRST_GATE`). Critic 7 / 7.5 / 6.5 by night (rebuild alone 6 / 6.5 / 6.5); the aim is 9,
  so it was not copied to the other lands.** Its sight is its own (`gate_sights.gd` `OWN`), all fixed places, so no `--plan` is needed for pictures.
  - The Weeper (`tools/sculpt/weeper.py`, 78 m; `python weeper.py out.png` from its folder draws her in 20 s) and the broken ring behind her (270 m wide, 440 m off).
  - `BeyondWorldGen._open_vale`: a ledge, a vale 9 m below, a gap in the ridge. `LIGHT_RIVER` is the river's course (ahead, right, half width) for the ground, the water,
    the crystals and what grows; its surface is flat at `LIGHT_LEVEL`. After changing it: VERSION, trails baked again, open_land_test.
  - `light_river.gdshader` mirrors her by reckoning (uniform `she`), no screen reflections; `light_fall.gdshader` is her fall, her tears and the islands' falls.
  - `day_night_sky.gdshader` `veils`: curtains of light, driven by `AIR[...]["veils"]`, so any land can have them.
  - What the critic says still keeps it from 9: mountains behind too near and too sharp (wants 3 to 4 paler layers and a far landmark), blotchy two-tone mountain rock and snow,
    one violet hue with weak shadows, a bare brown ledge with slabs that look laid on, islands too alike, figures too small to read.
  - Not timed on a real graphics card.
**Dec 31 afternoon UTC, newest state of the first land, going into main (critic 7.7, goal 9).**
Critic (arrival day / walk / night): 7.6/8.0/8.2 in the morning, then 8.2/8.0/8.3 (pictures: /mnt/project-files/beyond_look/round16/). Noah: at least 9.
What made the difference, worth copying to the other lands:
  - `cliff` in `monument.gdshader`: beds, ledges, moss, upright cracks and small lit windows on every `rim_*` piece. They tell its size.
  - `terrain_pbr.gdshader`: great beds in far rock (all lands), and near the first gate `first` turns steep turf into banded rock with snow on its ledges.
  - `rock` in `monument.gdshader`: the cave's photo scans (`art/cave/rock.webp`, layers 0 and 1) over every giant, statue and cliff in all lands, at two sizes (`rock_size`).
    Critics had called the stone clay for days; this was the cure. Only the scan's structure is used, never its hue (divided by its own mean).
  - Specks along folds: her shadow is cast 0.013 units leaner (`IN_SHADOW_PASS`), and normals that turn within a pixel are laid toward the eye.
  - `wonder_weeper_fallen`: the fallen queen's head beside the path. Try a pose in Python against the camera first (project the sculpt, z and x negated): guessing cost four pictures.
  - `sight_glow.gdshader` `hides`: by night the ring is a moon that covers the stars. `arrival_shots.gd` settles a new hour at 0.3 scale (a picture 407 s -> about 250 s).
  - Never run a second Godot beside the picture server: together they run out of memory and the server is killed.
  - Detail finer than a few pixels is left out of `monument.gdshader` (`px`, `see_*`): it had broken every giant up into blocks from afar.
  - Blocks on the Weeper's face came from detail finer than a pixel, not from shadows: `monument.gdshader` fades detail by pixel size (`px`). Her face is a finer sculpt
    of its own (`weeper_face`). Look at crops of 300 px, enlarged: that is where both faults showed.
  - `wonder_crag0..2` (tools/sculpt/giants.py): broken blocks for the big stones; `_lanterns` also sets the procession, graves and flames.
  - `VISION` (gate_sights.gd): pieces further than 235 m from their gate are not solid and fade out as one walks away; before that the far backdrops blocked trails of other places.
  - Trails (`_cell_weights` in beyond_trails.gd) now go round `GateSights.footing()`, the castles' walls and the crags of the northern gates. The trail at the first gate starts at the foot of the stair.
Tests of this state: trails baked (VERSION 28), open_land_test PASS, wonders_test 3872 passed. trails_test says "built nothing" on main too (old). Not timed on a real card.
Second land, Stonehorn Rise, begun (still to do: the stream looks woven, blotches on the great door, a plain dark foreground, a pale sky): OWN[&"stonehorn_rise"], `_pour_metal`, `SLAG`, `forge_king` (giants.py), `molten_river.gdshader`, `furnace.gdshader`.
Trap: a sculpt named in OWN without its `_shape.res` stops every piece after it from being built.

- **All eight lands have a sight of their own (`OWN`), Dec 31 evening UTC. Work goes on until each has 9 of 10 from a fresh critic (Noah).**
  Weeper (first land), smith king, mammoth's bones, toad, troll, sleeper, lion, burning horse: from free museum scans, `tools/sculpt/statues.py` (makers in `models/beyond/CREDITS.md`).
  - Bake: `GODOT=... bash tools/sculpt/bake_monuments.sh --wonders fen_toad`. Preview: `python3 tools/sculpt/statues.py fen_toad out.png`. The bake keeps x and turns z round: a scan's front (+z) is -z in the game.
  - A smooth ball added to a sculpt is thinned away by the bake. The toad's eyes are therefore put in by `_wake` (`toad_eye.gdshader`).
  - Sharpened scans (`crisp`) do not thin out into a light collision shape by themselves: `_shape` in bake_monuments.gd then gathers corners into cells.
  - Look at a giant from the walker's height first: from below the toad was only a chin until it was bent down over the way.
  - Scale is told by known things beside it: oaks on the sleeper (`_spring`), rows of arches in the king's steps (`monument.gdshader`, `molten`), windows, birds.
  - The Wall's far side seemed to hang in the air where the haze before it was brighter than its foot: `the_wall.gd` now gives it `foot_*` haze outside too.

- **PAUSED Dec 31 07:02 UTC (cap of three threads), nothing half done in the code. Noah: every land to 9 or higher, one at a time, the first included, and the giants
  very different from each other (being, pose, material, scale, what it does).** Plan for the first land, from 7 to 9 (metres ahead / to the right of its gate):
  - Depth: only the ridge from 200 to 480 m closes the view; behind it, at a bearing of 0.20 to 0.30, lies a low basin with a lake to 1,600 m and mountains of 150 to 450 m behind.
    Cut it open in `_open_vale` along (150,38) (215,48) (300,68) (400,92) (480,110), 26 to 60 m to each side, floor near -6. Only a trail fork stands there (285,114); bake trails again.
    MainQuest.CAMP_XZ is at (295,-60): leave it alone. Weeper to (100,48), ring to a bearing of 0.20 with its foot sunk in the opening, so one looks through it.
  - In the lake, at about 950 m, a dead city of spires (new sculpt, lit windows). Warm light through the ring: a gold glow, false shafts, one shadowed spot light toward the ledge. Darker nights.
  - `rim_buttress`, `rim_fang`, `rim_sisters` as real cliffs at both sides of the opening; in `terrain_pbr.gdshader` softer snow edges and stronger beds of rock from 100 to 500 m.
  - A carved broken stair (15,1) to (33,8), 9 m down, in place of the slabs. A whole skeleton by the pool (`place_leviathan_skull`, `vertebra`, pairs of `rib`).
  - Islands that differ (roots, a dead tree, ruins), and `wonder_leviathan` swimming slowly through the air round her.
  - After it: Stonehorn Rise. A ram-headed king sitting with his hammer, a forge burning in his chest; `place_door_frame` very large on the horizon.
    Ground: level to 135 m, a pass 0 to 70 m to the right, a drop to a basin at -50 from 400 m on.

- **Round 42 (Jan 1), the giant a second time at one's feet.** `_pools()` and `POOLS` in `gate_sights.gd` lay a thin sheet over the land's own triangles before a gate; `gate_pool.gdshader` opens it where noise and level ground say so, for certain at the traveller's feet and a third of the way on. The mirror itself is `include/gate_mirror.gdshaderinc`: one look at the picture and one at its depth (no second drawing, no SSR). See-through things are not in that picture: the bank behind the giant (`STAGE`, its `disc` too) and the king's metal (`pour`) are worked out again in the shader, flames and gleams are missing. The first landing's rain uses it as the next pass of its flags (`sign_mirror`), the fen's water through `still` in `water_pbr`. The knight's harness (laps, gilt borders, rivets) is in `monument.gdshader` under `knoll > 0`; the ash rider's sword is one tall fire behind a black blade (`_burning`).
- **Round 43 (Jan 1), the ground between the traveller and the giant.** The forge king's steps are real stones now (`TIERS` and `masonry()` in `tools/sculpt/statues.py`: each stone's own shade in COLOR.r, all but black inside the arches, where `monument.gdshader` `hewn`/`deep_in` lights the coals); his walkable shape gets the steps and the stair as plain blocks in `_pour_metal`, whatever the baked shape lost. The lion shows its flank (`sand_lion(turn, swing)`); a lift above 2 in `OWN` means "from the gate's height", under it "from the ground there", so a lift of -2.0 and -2.1 are 30 m apart. Ashen: `wonder_dead_city` with a fire behind it (`_stage`). Fen: `_village` also builds huts up the hill beside the toad, ruins on the crest. `gate_pool.gdshader`: on bare ice and glass the mirror shows the giant and little else (edges of hills in it read as seams). `tools/sculpt/bake_monuments.gd`: loose stones thin out to nothing at once, so a collision level under a quarter of the limit is not taken.
- **Round 44 (Jan 2), the giants themselves. Merged.** Shapes in `tools/sculpt/statues.py`, looks in `monument.gdshader`, places in `gate_sights.gd` `OWN`.
  - Vale: the knight kneels on his hill (`kneel()`, `sleeper()`), blue steel, rust in streaks, engraved borders (`knoll` block), lantern posts.
  - Sunscar: a sitting lion (Pendl, Vienna) in profile against the dusk, head toward the sun; `_dune` round him; `_lions_seat()` in beyond_world_gen.gd cuts the mountain back behind him. `face_at`: the mane darker than the face.
  - Stonehorn: bitten masonry; the king is old bronze lit by what runs from his beard (`molten` block). Ashen: the rider crowned, cloak in torn tongues.
  - Critic: first 8.1, by night 8.6, Frostpeak 8.1, Stonehorn 7.8, Ashen 7.7, fen 7.5, Sunscar 7.3, Deepwood 7.2, vale 6.9: giants different enough, what stands BEHIND them is the weak part (flat hills, smeared clouds). Round 45 works on that: great baked clouds, ranks of things in the middle distance.
- **Round 45 (Jan 2), what stands behind the giants.** `tools/sculpt/clouds.py` grows cloud volumes and bakes how they catch light from four sides into `art/textures/clouds/great_*.png`; `great_cloud.gdshader` lights them per land; `CLOUDS` in `gate_sights.gd` says which land has which (row: see its comment). The smeared clouds of the sky are halved in those lands (`cloud` in `beyond_atmosphere.gd`). `WOODS` = ranks of trees in Deepwood and the fen; giant swords on Stonehorn's hills; stair, lamps and golden grass on the knight's hill; sand wall behind the lion.
  - The picture server (`tests/arrival_shots.gd --serve`) grows with every gate: at most 5 gates a run on 15 GB, then start it again.
  - Critic: first 8.1, by night 8.5, Frostpeak 8.0, Ashen 8.0, fen 7.9, Sunscar 7.8, Stonehorn 7.5, vale 7.4, Deepwood 7.3. Next wish, for every land: each giant apart from what is behind it (dark front, one lit edge, pale gap behind the head), then crisp ground in the lower third; fewer repeated mourners, stumps and castles.
- **Round 46 (Jan 2), each giant apart from its sky.** `EDGE` in `gate_sights.gd` = the low light on the edge turned to the key (`monument.gdshader` `edge_light`, kept off shapes thinner than a pixel); `fevered` = the forge king's hammered black iron with fire in its splits; the near `VEILS` rows (first number below 0) lay a strip of mist across a giant's feet, which gives it its size; the lion's head stands before the sun (`STAGE` disc); the knight has a dark storm, rock ledges with collision (`HisRock`), and the ruined city's towers in the gap; `place_ash_*` travellers stand where the same mourners stood; frost and Stonehorn have ice fangs and thrown blades instead of the fluted columns (`_ruins`).
- **Round 47 (Jan 2), a forge front, real flames, a causeway.** `tools/sculpt/statues.py` masonry (pillars with plinth, cap and bowl, arches with voussoirs) for `wonder_forge_king`; `flame.gdshader` `grand` (0 to 1: separate tongues, for the rider's mane and the pillar fires); `_village` also hangs lantern strings from the toad to the huts on the hill, `_boards` lays the plank causeway (solid, `old_board.gdshader`, lanterns from `fen_huts.res`); the fire lake's base colour is negative on purpose, the haze adds the red back. Critic 7.4 (vale) to 8.5 (first land by night). Open wishes: faces (lion, moss walker, rider), one strong light on the face with the rest in quiet shadow, an aged knight, layered rocks in the vale, Ashen and Stonehorn are the two most alike (Stonehorn wants black iron and cold storm light), straight edge of the mist over the lion's legs.
- **Round 48 (Jan 2), faces.** `FACES` in `gate_sights.gd` gathers the light on a giant's face (`monument.gdshader` `face_in_light`), the rest stands a third darker. The lion turns and bows its head to the gate (`sand_lion`: twist, then nod; its eyes' glow, `FACES` and `face_at` are in the turned pose), the rider is half a head taller in the saddle (`fire_horse`, flames in `_burning` moved with him), moss beards hang from the knight (`sleeper`, `icicles`) and trees stand on him (`_overgrow`). Stonehorn is cold storm light now (LIGHT, EDGE, STAGE, CLOUDS, and `fog_sun_scatter` follows the land's `warm`). In a MultiMesh `buried` is measured from the node, not the rock: set it to 0.
  - Critic halfway through (before mist, old steel, black iron, city, fangs and blades): by night 8.3, Ashen 8.0, first 7.9, Frostpeak 7.9, Sunscar 7.8, fen 7.7, Deepwood 7.4, vale 7.2, Stonehorn 7.0. Its open wishes: a plain grey stair beside the king, the forge's jumbled slabs, a lion's face that reads, flames in layers, bridges and more windows on the toad, the crowned head hanging over the bank in the first land, the forest giant's head (boss thread).
  - The arrival picture server grows with every gate: at most five gates, then restart it, or the kernel kills it. Nothing else of 1 GB beside it.
- **Round 41 (Jan 1), one great light for each giant.** `LIGHT` in `gate_sights.gd`: where the light comes from in the giant's own axes, its shade, its bright side, and the land's air (`haze` in `monument.gdshader`) that lies over its far parts and its foot. Keep the shade cool and the rim (`RIM`) on one side only. `STAGE` may have an 8th entry, `disc`: a low sun in the still air (where on the sheet, how large, how wide the sheet is for its height). The sleeper lies flat as on a tomb, visor up, feet up; his oaks find their own height on the sculpt. The king's steps (own height under 0.01) are stone blocks, not iron. Sparks fade out within 4.5 m of the eye.
- **Round 40 (Jan 1), the ground and what stands on it.** `terrain_pbr`: a second, finger-sized layer of the ground's own photo within 26 m of the eye (`close_`), sharper mip choice in `ground_one`, 16x anisotropy in project.godot. `gate_sights.gd`: `_undergrowth` (`UNDERGROWTH`: clumps of ferns, heather, young trees beside the way) and `_ruins` (`RUINS`: columned halls with rubble, joined into 3 draws). `sight_glow`: a bank with `calm` and `above` (6th and 7th entry of `STAGE`) is still air, light low over the land, instead of smoke. `_sun_in_leaves` is gone again.
- **Round 39 (Jan 1), the middle distance.** `wonder_crag` and `wonder_keep` (free scans, `crag()`/`keep()` in tools/sculpt/statues.py) stand at both sides of seven giants; in `GateSights.OWN` the second and third numbers are metres ahead and metres to the right, not degrees. Both go down well below the ground, so they can stand on slopes. Every land got a colour of its own for the evening (`DUSK` in beyond_atmosphere.gd, `STAGE`/`VEILS` in gate_sights.gd): a sandstorm behind the lion, cold slate behind the smith king so that lava is the only warmth, clean blue for the frost. New: `_host` (burned army), `_sun_in_leaves` (forest), a heap of sand under the lion's paws in `_dune`, `hangs` in flame.gdshader for fires on something in the air. The knight's feet are cut off under the turf on purpose and his waterfall is gone.
- **Round 38, Jan 1 (after PR 610): the land belongs to its giant.**
  - Global shader vec4s `giant_deed` (x, z, reach, kind: 1 burned, 2 trodden, 3 lit by its heart) and `giant_step`, set by `gate_sights.gd` (`DEEDS`, `_did`) for the nearest gate; read by `terrain_pbr` and `turf`. `GateSights.spoils(x, z)` keeps plants off burned ground.
  - `sun_toward` (global vec3, `day_night.gd`): slopes of the ground turned from a low sun lie in their own shade. Never draw thin lines with `noise4` near the eye: they fall apart into rows of dots.
  - Each giant stands before its own weather: `STAGE` (one bank behind it) and `VEILS` (banks over what rivals it). Dark ones need about 4 x 3 of its size and .95 to 1.0, or the sunset shows through in brown patches.
  - Ashen: `wonder_fire_horse` is now a rider (Vercingetorix, scan, CC BY) with a made sword; `_fires()` joins any number of flames into one draw. The burnt lake in `water_pbr` starts below zero in green and blue, because the haze over it adds them back.
  - Sunscar: `_colonnade()` (`wonder_pillar`, `wonder_pillar_fallen`, every second one burning). Vale: the knight lifts his helmet off the ground (`sleeper()` in statues.py, turn 1.5, then .62 about the view); eyes are gleams in `INNER`. Fen: toad at 134 m, size 71.
  - Pictures: pass `--no-first-look` to `tests/arrival_shots.gd`, or FirstLook holds the giants back in the picture tool.
- **Round 37, Jan 1 (after PR 601).** Needs `pip install fast-simplification` beside the other Python tools.
  - `harness()` in statues.py: the sleeper lies in a real suit of armour (scan); `forge_king` wears a real helmet, its slits painted molten in helmet coordinates (`monument.gdshader`).
  - Godot's own thinning collapses scans with open edges (an armour went to 1,270 triangles): thin with `fast_simplification` in Python first.
  - `sand_lion`: Pendl's sitting lion from the Palace of Justice in Vienna, mirrored so that it looks into the setting sun, sunk in `_dune`. Eyes are two gleams (`INNER` table).
  - `_village` (huts and lanterns on the toad, 2 draws), `_burning` (flames along the horse's mane, 1 draw), `crag_` in `terrain_pbr.gdshader` (dark ribs and ice clefts on frozen cliffs).
  - Puddles show the sky of the gate visited before in a picture server: draw the first land and the fen first in a fresh one.

- **The old way**: `GateSights.way_line()` gives 16 points from gate to giant (`way_ends()` says where from and where to); the ground shader paves them (`old_way`, `way_count` in `terrain_pbr.gdshader`), also where no trail lies. Along it the Ashen ground has split and glows, Frostpeak's ice holds a giant skeleton, and `clearings()` keeps the grass off.
- **`ASIDE`** turns the traveller on arriving so that the giant stands beside them, never behind their back.
- **`BeyondWorldGen._own_ground()`** gives a gate its own land's ground: the vale's gate had stood on the Shimmer's. It raises VERSION, so the trails must be baked again.
- The sleeper lies with the face to the gate; the spring's path (`_spring()`) was measured on that front. After a new bake of the sleeper look at the spring again.
- Dec 31 evening: the sleeper is a knight's effigy on a hill of its own (COLOR.r = 1 marks the hill, shader `knoll`), the lion the one at the Vienna National Library (head bowed in the bake, breast-deep in the sand), the arch at Stonehorn is `place_horn_gate` (tools/sculpt/places.py; `place_door_frame` still belongs to the Saltmirror's mirror door).
- `_gate_light()`: two lamps just past each gate (not Glasswind) lift the dark first ground. `terrain_pbr.gdshader`: chiselled slabs on the old way, `cinder` (Ashen, underfoot), `glaze` (Frostpeak's ice). `storm_cloud.gdshader`: lit tops only where `air_share` > 0, so never in town.
- Critic, round 30 (before those): first 8.8, Deepwood 8.4, Ashen 8.0, Stonehorn 7.9, vale 7.9, fen 7.8, Frostpeak 7.7, Sunscar 7.3. Pictures in /mnt/project-files/beyond_look/round30/.
- Toad: eyes are spheres with `toad_eye.gdshader` (eyeballs thin away in the bake), its warts are painted (`throat` in `monument.gdshader`). Molten river: plates of crust, `strength` 1.8.
- Clouds beyond take the evening's rose by day too (`wall_storm.gd`).
- **Round 32 (Jan 1)**. Fresh critic, strict: first 8.2 / night 8.7, Deepwood 7.9, Stonehorn 7.6, Frostpeak 7.4, vale 7.2, Ashen 7.2, Mirefen 7.1, Sunscar 7.0.
  - `monument.gdshader`: `tint` (the rock's paint apart from its relief), `eroded` (sandstone beds), `swallowed` (0: the toad's hide without its throat light). `_lids`: the toad's lids, skin meshes round each eye.
  - `terrain_pbr.gdshader`: paving by land (`much_`, `log_`: cobbles, flags, sawn blocks, split logs), one sheet of ice by the way in Frostpeaks (SPECULAR 0.15, or the evening sky paints it pink), sand ripples near the eye.
  - OWN's seventh number sinks a piece by 3 x its size: 0.17 buried the lion to the nose. Use the height offset instead.
  - Pictures for judging at 1600x900: 1280x720 loses the sculpts' detail.
  - **Trails bug**: `user://beyond_trails_v4.json/.mask` were keyed only by the places joined, so a computer kept old trails (and their painted mask) after a new bake. Now they carry the md5 of BAKED and the trails' own course.
  - What the critic asks for next: the brightest air right behind each giant's whole outline, dark near ground, one light per giant that truly lights its surroundings; sharper, real things on the near ground; the hill under the sleeper is a smear.
- **Rounds 33 to 36 (Jan 1).** Critic of round 35: 6.7 (desert, its lion since replaced) to 8.7 (first land by night), all eight giants clearly different. Goal: every land 9 (Noah, Dec 31). Pictures: `/mnt/project-files/beyond_look/`.
  - `gate_sights.gd`: `STAGE` (one bank of lit cloud behind each giant), `VEILS` (more banks, to hide plain country), `RIM` (light round its edge), `key` (one great light, the other side dark;
    cracks at a giant's size), `_dune` (the land's own sand heaped against the lion, which is a whole scan since round 36). The forest giant and the fire horse stand in profile. Swords nail the sleeper (`_nail`), his hill is grown over from the visible mesh (`_spring`).
  - `beyond_atmosphere.gd` `DUSK`: a sky of its own per land. Deepwood's mist was halved: at 86 m it took three quarters of the giant.
  - `terrain_pbr.gdshader`: glacier ice and wind-cut snow in Frostpeaks, peat and still pools by the fen road, forked ripples in the desert. `molten_river.gdshader`: black crust that splits.
  - Trap in pictures: puddles mirror the sky of the gate drawn before. Draw the first land first in a fresh run. Not a fault in the game.
- **Noah's seven notes from playing (Jan 2).** The striped "stream" on the meadow near the fen lakes was the thin east end of the frozen wave: `tools/unfallen/wave.py`
  now sinks it. The pale peaks before the wave are hills (`BeyondWorldGen._shape_places`, VERSION 30, passes mended, trails baked). Falling water is one thing everywhere:
  `scripts/beyond/falls.gd` + `art/shaders/beyond_fall.gdshader` (hidden places, floating islands). The swimming skeleton finds its own way through open air
  (`gate_sights.gd open_air`, worked out on a worker), so it never goes through rock, and its vertebrae are spaced by their own size. Far flowers are torn clumps, not dots (`terrain_pbr`).
  The giant toad is a scan of a living one (`tools/sculpt/great_toad.py` + `.gd`, its hide `art/shaders/great_toad.gdshader`: breath, slime, moss, mud); its eyes
  (`great_toad_eye.gdshader`, `gate_sights.gd _wake/_stare`) turn to the camera and blink. Four stilt huts and a lantern post are built board by board by
  `tools/sculpt/fen_huts.py` + `.gd` into `models/beyond/fen_huts.res`; `_village` places them, `ON_THE_TOAD` says where on its back (measured on the sculpt).

## The tiles in the bath (Dec 30, thread "Make the bath house tiles beautiful")
Noah: the tiles in the water looked low quality. The round picture (two carp, lotus, wave frame) is now a sheet of about
31,000 stones laid by `tools/bath/mosaic.py` (`art/textures/bath/`): each part of the drawing gets its own stones, so none
crosses an edge. Floor, sides and blue band are one grid of glazed tiles in `bath_water.gdshader`; colours are picked per
tile, whole tiles from wall to wall. The ripples are longer and lower: the old ones tore the band into a wavy line.
Pictures: `tests/bath_shots.gd` (Vulkan, 1 min). Not timed on a real graphics card.

## Compass, minimap and map: told by shape, few at a time (Dec 30)
Noah is colour-blind: nothing may be told by colour alone, anywhere. `scripts/ui/mark_signs.gd` (MarkSigns) holds one
cut-out per kind of mark (gate, town, castle, chest, key, pack, skull, mask, flag, heart, ?, X, flame, sack), used by the
compass, the minimap and the map's pins and list. The tracked quest is the only star and the only gold; nothing else may
look like it. A new mark: add its shape there and its kind to the marker.
`scripts/essentials/compass_choice.gd` (CompassChoice) decides which marks the compass shows: none or one mostly, two at
most when something is near, never more than MOST (5). Beyond with no quest, the gate home stands alone; with a quest the
star does, and the gate joins it within 300 m or when you are badly hurt. `EssentialsHud._markers` is everything (for the
minimap), `EssentialsHud.shown` what the compass has. Only the quest tracked in the journal gets the star (`_one_star`).
On the map and minimap the nearest open gate wears a ring; creature country is hatched, crossed where likeliest.
Test and picture sheet: `tests/compass_signs_test.gd`. (`hud_agree_test` fails "the rim is red" on main too, older than this.)

## Chests face the person who finds them (Dec 30, thread "Turn treasure chests the right way")

- `LootCache.spawn(yaw)` is a turn in the **world**. It was set as a local turn, so under a turned parent (hidden places, wonders, hand-made places, caves, castles) it counted twice.
- `Stead.chest` takes degrees, `Wonder.chest`/`BeyondPlace.chest` radians. Before, steads' degrees were read as radians.
- `LootCache._face_out`: a chest whose front looks into something solid or over an edge turns to open ground, its back to what shelters it. `keep_facing` stops that (hidden places, cave niches).
- `stash_pieces._bedded` stones lie as measured; turned any way, the stone behind could swallow the chest.
- Test: `tests/chest_facing_test.gd` (4 min; `--list` names those that turned themselves).

## The camera always comes back level (Dec 30, thread "Stop camera tilting after bounty board")

- A talk (`TalkView`) turns the player's own camera. `CameraArm._go` only put its distance back, not its turn, so after a talk (worst: Finch, then the
  notice board) the view stayed up to 139 degrees off: you out of the picture, and the horizon tilting as you looked up or down. Now it sets the whole transform every frame.
- `PlayerController._be_seen`: once keys and view are the player's again, a body left hidden is shown after 0.4 s, with a warning in the log. Photo mode's H no longer outlasts photo mode.
- Test: `tests/view_comes_back_test.gd` (15 s). `tests/talk_view_test.gd` now checks the turn too, not only the place.

## Grass, stones and flowers that differ (Dec 30, thread "Add variety to grass, stones and flowers")

- **Beyond** (`beyond_groundcover.gd`, `beyond_rocks.gd`): 18 wild flowers (6 per color group), five tall grasses, weeds, five pebble shapes. `_kind_at` gives each kind its own ragged patch, `_company` puts seedlings and chips round a parent. Same seed, so the same every time. Each kind in a cell is a draw call: `_few_kinds` allows 2 per sort and cell, and far cells share meshes. Cover alone, before to after (draws, triangles): gate 68/640k to 59/721k, meadow 81/921k to 71/1,032k, field 89/1,101k to 74/1,197k, straight down 19/1,216k to 23/1,283k, stones 28/284k to 31/329k; so 285 to 258 over five views. The draw count of one and the same view now and then reads some 115 higher (gate 61, then 175; lawn in town 291, then 344), cause unknown: compare several runs, and don't trust a single jump. Far flowers share a star and a candle whose petals take their colour from the MultiMesh's custom data (accent on layer 15, `plant_card_body`), so stems stay green. Which tall grass grows where: `TALL_IN`.
- **Town** (`town/places/meadow.gd`): flower drifts, tall grass, weeds and stone spills on open lawn, at most 4 kinds per 28 m, seen to 46 m, no shadows. Planned on a worker while the paving is laid (`begin`, no node calls inside `_plan`), then set (`lay`). It isn't stored: the stored `PlantList` carries `built_on`, so a stored town gets exactly the meadow of a fresh one. Full town 1 to 2 % more draws and triangles (west 925 to 940, lane 2,184 to 2,209); stored load 18.3 s before, 17 to 21 s after.
- **Grass height and tint patches**: `turf.gdshader`, `town_grass.gdshader`. The Steppe's silver grass is left exactly as it was.
- **Wallwood**: six woodland flowers in small groups. The dice burnt there keep the rest of the wood in place.
- **Pictures in the renderer players use**, about 2 min each: `tests/cover_shots.gd` (beyond), `tests/meadow_shots.gd` (town land without houses), `tests/rock_gallery.gd -- tall`. Commands at the top of each file.

## Market booths into big stores (Dec 30, thread "Consolidate market booths into main stores")
- Noah: far too many booths; five or six main stores as rich as Lily's, a few small houses beside them, some booths stay for their
  looks with somebody to talk to. **No stall sells anything any more.** Five stand (plate, relics, gems, charms, rations);
  the other nine are in `TownBuilder.STALLS_GONE`: still planned so nothing else moves, `_plant_pitch` puts a seat, tree or crates there.
- Stores: Emberforge (weapons, ore, upgrades), Wallstone Armory (armour, shields), Grey Goose (bows, spears, arrows), Vell (staffs,
  wands, rings, amulets), **Needle & Hem is back** (Mirelle: clothes, Gideon: harnesses, Bram: packs), Moss & Wildflower (Linnet sells
  tonics, also when you are Lily). Old Mags at the Loot Exchange buys piece by piece at full worth. Oswin sells no maps now; Ilse does.
- `ShopCatalog.SHOPS` = who trades, `ShopCatalog.FOLK` = who only talks (`lines`: one talk each time you ask, in turn),
  `everybody()` = both. `staff: true` = beside the counter: `OutpostMerchants._free_spot` finds the place (clear, in sight of the door, never where
  a customer stands), or `at` in the house's frame. Changed words: tools/voices dump + render. A filter's `at_least` keeps a trade on the shelf.
- Ids still begin with `stall_`: saves and clothes go by them.
- Pictures: `tests/market_shots.gd` (street and stores with everybody in place). Tests: `shops_test`, `night_town_test`, `apothecary_test`.
- **Emberforge has its own modelled room and an anvil to work** (the example for the rest). To give another store one:
  1. `tools/<store>/room.py` with `make(k)` (Kit of `tools/lily_house/kit.py`; smith's shapes in `tools/emberforge/smithing.py`). Quick pictures:
     `python look.py door,back day 800x450` in that folder. Blender's python: `pip install bpy`; textures cut out of art/lily/surfaces.webp.
  2. Bake (8 min): `HOUSE=<store> python ../lily_house/bake.py 96 /tmp/<store>_bake`; `... bake.py like <old> <new>` (1 min) when only tints or a few
     things moved. Then `godot --headless --path . --script res://tools/lily_house/pack.gd -- /tmp/<store>_bake <store>` writes models/<store>/.
  3. A class on `scripts/outpost/stores/store_rooms.gd` (light by the hour, what one bumps into, people's lamps), its keeper's place in KEEPERS, `"rooms": "<store>"`
     in the house's spec in town_builder.gd (raise CACHE_VERSION), and a line in main.gd `_open_stores()`.
  - `k.group('Name', pivot)` makes a part that moves (`rooms.parts.Name`), `k.spot('name', p)` a place the game reads (`rooms.spots.name`).
  - The look's switches are in `store_rooms.gd` `_material`: `quiet` and `calm_stone` flatten the patterns, `tame` bends what the bake burns out beside flames,
    `floor_light` is the darkest dark. Lily's rooms leave them at 0. Additive cards need `fog_disabled`, or day fog draws them as pale squares.
  - Hands and other soft shapes: one skin from a distance field (`glove()` in smithing.py, needs scikit-image); separate tubes read as sausages.
  - Critic, Emberforge: 6, 6, 6.7, 6.8, 7, 7, 6.7, 6.5, 6.5. Armory 6.5, 6.5. Stopped there. What it names each time now: the plain fronts (5 to 6:
    no trade sign one can read, no smoke, clean stone, straight onto grass), wood and stone of one glossy finish, midday too like night beside the forge, coals and hands up close.
  - After new fronts: Emberforge 6.8, Armory 6.5. Left: wood too orange and glossy, midday too like night, window arches of loose wedges, the practice arm's blow not seen landing,
    cobbles ending hard at the grass.
  - **`thin.py` between bake and pack** drops every face nobody can see (`python thin.py <bake> <out> x0 x1 z0 z1 y0 y1`, 20 s, needs embreex): 12 % for nothing. Armour suits are simplified in `suit(thin=.42)`.
  - Fronts: `_smith` and `_armourer` in town_character.gd (`_wares_table`, `_trodden`); weathered walls "stone_keep" and "stone_smoked" in town_mats.gd (grime, streaks, moss are options of any stone).
  - `age(k, soot, path)` in smithing.py lays stains, soot and a trodden path over a whole room. `lamp_curve` in store_rooms.gd: nearer 1 = darker corners, warmer pools.
  - Break walls up (stone below, limewash and timber above): one wall of nothing but stones scored 6 of 10 with the critic, twice.
- The anvil (`anvil_station.gd`): Holt's forge page has WORK THE ANVIL YOURSELF. The upgrade is made and paid before the first blow, so leaving costs nothing;
  clean work gives back up to half the ore. Test `tests/anvil_test.gd` (needs --fixed-fps 60), pictures `tests/store_shots.gd`.
- **Wallstone Armory** (`tools/armory/`, `armory_rooms.gd`): a hall open to the roof with a gallery. `"hall": true` in the house's spec leaves the upper floor out (only a rim
  that closes the walls), and `StoreRooms.UPSTAIRS` says where its owner sleeps and the way up (Householders). The suits are the game's own armour sets (`suits.py`, cached in /tmp).
- **A bout with its practice arm** (`guard_station.gd`): twelve blows from left, right and above, met with the shield. Good for `armory_fit.gd`: up to +3 % armour until home from the
  next trip, once a day (in SkillRuntime beside the Moonwell's gift). Offered by OutpostHosts for whoever is in the group "guard_station". Test `tests/shield_bout_test.gd` (--fixed-fps 60).
- Anything done with one's own hands: extend `store_station.gd` (camera, hiding the interface, Esc) and `station_hud.gd` (words, closing ring). Things held in the hand must be
  modelled where they are held, or they carry the dark of the floor they were baked on.
- Stone and wood of the stores: layers `cutstone` and `oldwood` (textures.py). Windows let sun shafts in (`_sunrays`, store_rays.gdshader).
- Pictures: `tests/store_shots.gd -- <dir> <views|all|work> <hour> <emberforge|armory|runesmith|goose>`.
- **Grey Goose** (`tools/goose/`: `bowyer.py` the shapes, `room.py` the hall; `goose_rooms.gd`; bake 14 min). Its back wall is open over a sill (spec `"range": true`), and
  `goose_yard.gd` makes everything outside: the opening, oak gables, the front with its goose, the lane. `TownBuilder._stamp_all` levels the lane, `_on_lane` keeps trees off it.
- **Trying a bow there** (`range_station.gd`, `range_hud.gd`; group "range_station", offered by OutpostHosts): ten lent arrows, three butts (10, 17, 24 paces) and a wooden goose on a line.
  Bows draw and fly with their own `ItemCatalog.weapon_data`; its arrows are not Projectiles and hurt nobody. `range_prize.gd`: 5, 10 or 15 arrows for 40, 65, 90 points, once a day
  (`SaveGame.extra["goose_range"]`). Test `tests/range_test.gd` (--fixed-fps 60), pictures `store_shots.gd -- <dir> work <hour> goose`.
  Critic on the Goose: 6.6, 6.6 (day 7.1, evening 7.0, front and yard 6.2, range 5.8); merged so, left for a later pass:
  gloves without real fingers, and two forearms crossing when the bow is at rest; the sleeping goose hard to read; wood still one orange, blurry grain (take over Vell's
  less glossy look if it scores better); the back wall bare, its flap and staves thin and black; evening lit too evenly, the door dark under its lanterns; pots, price tags and the counter's feather crude.
- **Vell the Runesmith** (`tools/runesmith/`, `runesmith_rooms.gd`): a hall with a book loft (Vell's bed is up there, `UPSTAIRS`), a shard of the Wall turning over the round table. `room.py` takes the Armory's
  `room.py` as module `H` (walls, rails, windows) with its own sizes, woods and stones. Spec `turret_wall` = another stone for a corner tower ("stone_rune" in town_mats.gd). `props.book` is set to the light `tome`.
  Traps: the town's own tower wall stands 1.66 m round the tower's middle and hides anything deeper; the door's leaf opens over the front wall on the right, so nothing stands there; stones of two hues look like a chequerboard
  under warm lamps (one hue, small steps); red-brown tints on `oldwood` look like plastic. `store_shots.gd` shows no town, so sand outside the door is only in the pictures.
- **Cutting runes there** (`rune_station.gd`, `rune_hud.gd`; group "rune_station"): three runes, a light runs along the chalk and the point is kept on it (mouse, stick, keys). `rune_charm.gd`: up to +3 % ability
  damage until home from the next trip, once a day (`SaveGame.extra["rune_charm"]`). Test `tests/rune_slate_test.gd` (walks the stair too), pictures `store_shots.gd -- <dir> work <hour> runesmith`.
  Critic: 5.5, then 6.5 (composition 7.5, props and activity 7, materials, light and outside 5.5); midday made brighter after that. Left: clean, evenly jointed walls, a flat hanging crystal, grass meeting the front in a hard line,
  a nearly empty table outside, little dust from the cutting.
- **Needle & Hem** (`tools/needle/`, `needle_rooms.gd`), the last of the six: rose limewash over painted boards, four dyed cloths under the rafters, the turret's foot hung with thread reels, a loft with a loom and
  a bed. `sewing.py` has what tailors make and use; `dye(t)` goes round the dyer's wheel. Traps: `lathe` smooths its profile into many rows (a reel fell from 1,800 to 130 triangles without it); the game
  brightens and saturates cloth, so mix its colour towards grey; dark wood beside pale plaster turns black at night, so keep their tints close; a gap between boards shows white where nothing dark lies behind.
- **Sewing a strap there** (`seam_station.gd`, `seam_hud.gd`; group "seam_station"): hold the button, let go when the stitch is snug. `strap_gift.gd`: up to 10 stamina until home from the next trip, once a day
  (`SaveGame.extra["sewn_strap"]`). `slab_station.gd` is what it shares with Vell's slate. Test `tests/strap_test.gd` (walks the stair too), pictures `store_shots.gd -- <dir> work <hour> needle`.
  Critic: 6, then 6.5 (composition 7.5, props 7, materials, activity and outside 6, light 5.5). Left: lamps outshine the midday windows, stock too even on its shelves, stiff white stitches, the front meeting the grass in a
  hard line. Nobody minds a visitor upstairs yet (householders.gd has no "Tailor"; Mirelle's lines would have to be recorded).

## The town's map (Dec 25)

(Since Jan 2 drawn in ink, see "The map in ink" at the top.) `scripts/ui/menus/town_chart.gd` draws the town, once, from `TownBuilder`'s own plan (roads by width, stream,
houses with roofs tinted by purpose, yards, stalls, every tree, hills from the height grid); the ground is
`town_chart_ground.gdshader`. No photograph: same picture at any hour. `MapCharts.capture_outpost()` calls it, the
corner map takes the same picture. `map_signs.gd` draws the little signs (inn, shrine, cave...) on the sheet and in
the list; marks sit on the house, names find room beside their sign, the most wanted ones first. A new kind of house:
add its roof to `ROOFS` and its sign to `map_signs.gd`. Test and pictures: `tests/town_map_shots.gd`.
The menu's top bar shrinks and hides who/gold when the interface is large.

## The first minutes beyond the Wall, lighter (Dec 25)

- Pace (load_pace.gd), only after the curtain has lifted: a piece that overruns the 4 ms share is paid back (no building in the next frames), and a worker's job is waited for at most 0.5 ms inside a frame.
- Hidden places (`SecretBuilder._beside`), gates (`ShaftGate.build`) and the north's fungi and salt are drawn on a worker. What needs the main thread there (nodes, shapes, materials) goes through `ShaftGate._by_main()`; shapes through `TownMesh.box_shape` and its sisters. In the outpost the hidden places stay on the main thread: they feel for the ground with rays.
- The gates you did not arrive by: the crag goes up everywhere, the gate in it, the crag's collision and the way home only within `GATE_FROM` (1,800 m). `WayBack.area` is null until then. Fast travel waits for the gate itself.
- `BeyondScatter._share_shapes`: a handful of one kind in one square shares one shape (SHARE). Places, sizes and collision are the same.
- Cloud: builders 5.2 -> 0.9 s of main thread at the first gate, longest pieces 35 -> 3-9 ms; draws once filled in 1793/1937/2193/2551 -> 1679/1787/1891/2214 (yaw 0/90/180/270, OpenGL). Not timed on the PC.

## Overnight improvements (from Dec 25, thread "Build the overnight improvements")

- Items 126 and 127: chests one could see and not reach. Square watchtowers: the second flight comes up beside the floor onto a
  landing, the floor is cut away over it (`_tower_inside`); stilt huts: walls 0.5 m higher, so the eave clears one's head; no nest or
  arch hangs over a broken wall. All 194 towers, forts and huts: tests/tower_way_in_test.gd (1.5 min). The ship that came overland
  lies less deep (`SUNK`), her deck is higher, the hole goes down to the ground (tools/sculpt/wayside.py, then
  `bake_monuments.sh --wonders ship`). Her collision needs its 8,436 triangles: coarser ones put invisible sheets across the hold.
  Earth is banked against her (`_bank`). Pictures on her own land: overnight/tools/ship_on_land.gd. A real hero up all 55 square
  towers without a jump: overnight/tools/way_up_tower.gd (it finds what the walking measure cannot: a side one cannot step up).
  Walks: wonders_test (`_on_foot`), a real hero: overnight/tools/ship_walk.gd. Spires: the last three footholds stand clear of the lip.
- Item 125: castle walls wear real ivy (Herbs "ivy_wall": one shape, fewer and larger leaves, no shadow), which
  melt from 120 m on into green patches of the wall mesh itself (never a jump; the first pictures of a run lack the leaves), beside their buttresses, `BeyondCastles._ivy`; before, loose green squares. Draws and triangles at a castle as before. Briars'
  leaves grow on their canes. Only Caer Vel, Hollowmere and Thornwatch have ivy.
- Odric's tour can't stand still for ever (`IntroDirector._keep_going`): one playtest in 26 got stuck after the bout. Most
  likely the bot leaned on a wall 6 to 9 m from him (overnight/tools or tools/tour_corner.gd); the bot is led round now. When he hasn't moved for 14 s while you are with him and nobody talks, he is put where he was going; if you are under or
  over him, you are put beside him. It prints "[intro] ... stood still" with everybody's place. Test: tour_guard_test (3 min).
- Item 124: nothing hangs beside the gates beyond. The crag reads the land (`BeyondArch.land`): boulders and spurs stand on it
  (`_laid`), the big masses' feet go down after it (`rooted`). Slates' piles are stacked flat by each stone's own size, the geode's
  fallen crystal lies on the ground. Test: beyond_arch_test (`_hanging`). Pictures without the whole land, 1.5 min:
  overnight/tools/studio124.gd.
- Item 123: the cragback goes faster by longer strides (`MountSprawl.stride`, at most 3.4 a second instead of 4.6), its feet
  sound when they really land (`MountSprawl.offset`), one heavy thump for each pair. The "!" over a perilous attacker grows with
  its height and has a pale edge outside the dark one; the plain attack mark has a dark outer line, so it shows on snow; a
  comparison has its arrow (better, worse) in front of the number.
  Pictures: overnight/tools crag123.gd, fight123.gd, marks122.gd. Test: mount_sounds_test.
- Nothing told by colour alone (item 122; Noah is colour-blind): attack marks differ by their line (`MobTelegraphs.Line`: plain =
  block, double = parry or roll, barbed = roll away; `_edge` paints it, `_line_of` picks it) and the "!" stands until the blow.
  Rarity is 0 to 4 small diamonds (`UiTheme.draw_pips`, drawn by every ItemGlyph; `UiTheme.pips` beside plain text) and the same
  diamonds stand in the light over loot, with the bag's arrow under them for "better than yours" (`pips` in loot_beam.gdshader).
  Better or worse in a comparison is an arrow (`UiTheme.difference`). New things of either kind must do the same.
  Pictures in 1 min: /mnt/project-files/overnight/tools/marks122.gd, bag122.gd, fight122.gd. Test: combat_depth_test.
- People on Market Row (item 121): each place in `market_yard.gd` ERRANDS is [spot, looked at, kind, goods]; `NpcBrain` plays
  the kind through `TownWork.act` ("look", "pick", "reach", "weigh", "chat"/"answer") and puts the goods in the hand
  (`goods_*` in town_work.gd). Pairs fill up first and leave together. Three of the nine carry a basket or a sack (`BURDENS`,
  main.gd). A duel or a fight frees their hands. Test: market_stop_test. Close film of every movement in 1 min:
  /mnt/project-files/overnight/tools/work_studio.gd. In any such film set `CharacterLook.all_awake`, or people rest unposed.
- Mist at the Wall's foot (item 120): the sheets (`wall_cloud.gdshader`) fade over 3 m where they near what stands behind them,
  so the ground cuts no line into them, and thin to a fifth within 20 to 38 m of the cave's mouth (`keep_clear`, set in
  `the_wall.gd` `_build_foot_mist`). Pictures: /mnt/project-files/overnight/tools/mist120.gd (whole town, Vulkan).
- Market Row's heart (item 119): Odric's first stop stood on a lawn since the booths went. It is now where Needle & Hem,
  Grey Goose and the gem booth face each other: `town/places/market_yard.gd` (STOP, handcart, weighing beam, goods, and
  ERRANDS: where townspeople stand and what they look at). The paving reaches the doors through `Places.PAVED`. Nine of the
  24 strangers (`main.gd` SHOPPERS) do errands there from 8:30 to 18:30 (`npc_brain.gd`, `_free_errand`). His line changed and
  is recorded. After moving anything there also run `street_clear_test`. Test: `tests/market_stop_test.gd` (stop, boot, street, doors, standing places, how many people).
  `doors_test` run with `--fixed-fps 60` fails its last check on main too; run it without.
- **Jump presses are forgiven** (`adventurer.gd` `_late_jump`, `_early_jump`; the player on foot only): up to 7 ticks after an edge, up to 9 before landing. Counted in physics ticks, and an early
  press needs `hands_on` (PlayerController ran this very tick), so nothing jumps after a menu, talk, stun or scene. Test: `tests/jump_forgiven_test.gd`.
- **The attack press itself draws the weapon back** (`Combatant.State.READY`, `hold_ready`; the player's hands only). Let go: the light blow already under way, with the time held counted off its windup. Held for
  `HEAVY_HOLD`: the heavy, landing when it always did. READY costs nothing and is no windup to anybody watching. A roll, guard, stagger, menu or other weapon ends it, and `ready_spent` keeps that press from
  striking later. Behind a raised guard the guard holds meanwhile, without a parry. The body waits wound up with `PoseDriver.swing(..., true)` and goes on with `let_go(t)`; the foot steps only then.
  Test: `tests/press_blow_test.gd` (needs xvfb: a headless run can't catch the mouse). Strips: `fight_film.gd --mode=moves --moves=tap|hold`.
- **A large interface leaves room for the fight.** At 1.5 the picture is 768 points wide: your bars are then at most 30 % of it, a foe's 45 %, a boss's 41 % (`CombatHud._fit`, `BossFightBar._fit`; shorter, never lower, text as chosen), and clock and quest panel stand aside while you fight (`Notices.crowded`). At 1.0 and below nothing changed, except that the compass no longer writes a name across the foe's bar. `tests/fight_room_test.gd`: nothing covers anything at three sizes on three screens, foe and boss. The quest panel is also narrower there (`QuestCorner._fit`), so out of a fight it stays beside the ability slots; words shown as a fight ends stay put instead of sliding onto the compass.
- **The camera glides past posts and stalls** (`scripts/characters/camera_arm.gd`, placed at the end of `PlayerController._process`; the SpringArm3D no longer moves the camera itself). It feels .14 s ahead,
  lets thin things and people pass by, comes in in time for walls and eases back out. 4 to 35 us a frame. A post stands before you at most about .4 s, also one right behind your back (`tests/camera_posts.gd`). Trunks and pillars (upright, under 1.8 m wide) that slip in behind you are passed in a tenth of a second, never in one jump: no step over .47 m a frame running or galloping through 60 trunks, where it was 2.65 (`tests/camera_wood_test.gd -- 60` or `30`); walls still stop it at once. Test: `tests/camera_arm_test.gd`; a walk along the stalls in numbers or pictures: `tests/camera_walk.gd`.
- **A calmer screen.** The key list and the "Fighting" card are gone: `scripts/combat/fight_lessons.gd` teaches strike, guard or roll, riposte and lock-on one at a time, when each is of use, until it was done once
  (kept with the tips as "do_..."; journeys that saw the old card know it all; it stops its own process when nothing is left). In the outpost the bars, weapon name and ability slots always fade when idle (`CalmFade.step(..., calm_place)`),
  beyond it is still the setting. The walking keys are told once, only to those who start without the climb. Tests: `tests/fight_lessons_test.gd` (xvfb), `tests/hud_agree_test.gd`.
- **Quitting on the first evening keeps your place.** `IntroDirector._keep` writes `SaveGame.extra["intro"]` at every safe ledge, at the top, after each stop of the tour, at the inn and after the innkeeper; Continue then
  skips the prologue and goes on there (`_take_up`). `SaveGame.intro_stage(extra)` tells the stage, also for the save list. Saves without it start with the prologue as before. Test: `tests/intro_resume_test.gd` (one process per quit).
- **A crash while saving can't lose the character** (`save_game.gd`): a save goes to `save_N.cfg.new`, is read back, and then takes the place of `save_N.cfg`; the one before stays as `.bak` (at least a minute old when replaced). Reading takes the
  first whole one of the three. Only go through `SaveGame.exists/peek/load_game/erase`, never at the file itself. Test: `tests/save_safety_test.gd`.
- **Locked on, your back no longer hides the foe** (`PlayerCombatInput._lock_view`, eased; read by `PlayerController` as `lock_side`, `lock_lift`, `lock_tilt`, `lock_turn`, `lock_gap`): the view goes aside and turns in, higher and further
  back for a small foe, back and tilted up for a tall one. `_yaw` stays on the foe, so forward still leads to it. A new foe is faced within half a second, starting softly (`TURN_IN`). `CameraArm` also comes round in front of a thing that stands before you for longer
  than `HIDDEN` seconds and never backs out through a post. Test and pictures: `tests/lock_view_test.gd` (also `--slope=20`).
- **The first quest's packs lie along the trail** (`beyond_satchels.gd` `lay_out`, `_way_out`): about 25, 60 and 100 m out of the gate you came by, beside the trail, dry, under 22 degrees, in sight of one another. A level 1 shardling is at the
  second. `Journey.flags["packs"]` = {seed, taken, met, gate, spots}: the places are kept, since land read back from the disk differs by a hair; so a save in between finds the rest and the creature never comes twice. Trails stop at a place and go on at its other side: never follow `links` across such a gap.
  Test: `tests/first_packs_test.gd` (walks to every pack at 16 gates; `--story` for the quest, `--plan` for a quick look).
- **A blow pressed during a roll waits for its end** (`Combatant._take_intents`): however early, the latest press wins, one blow. A guard asked for after it, a stagger or another weapon forgets it (`_forget_blow`). Test: `tests/press_blow_test.gd`, last part.
- **A practice bout on the tour** (`practice_bout.gd`, called by `IntroDirector._bout` after the Duel Ring's story; words in `IntroLines.BOUT`, recorded): a blow, a held blow, a block, a roll with wooden swords, then on with the tour. Declining, Tab, walking
  off, drawing your own weapon or doing nothing for 16 s all end it. It is a duel with `practice` set (`Combat.start_duel`): blows land, nobody can lose, nothing is counted and no signal is sent. `Equipment.lend/give_back` puts a thing in the hand that is
  no item. The Ring's kerb has a way in at each end. Test: `tests/practice_bout_test.gd` (drawn with `--only=finish --shots=DIR` it plays with the real keys).
- **A controller works everywhere a new player goes** (`Controls`, `Essentials._pad_button`): the engine gives `ui_accept`
  and `ui_cancel` no controller button, so A and B did nothing in any menu; `Controls.PAD_UI` adds them. LB held is a second
  set (`Controls.HELD`): A B X Y = abilities 1-4, D-pad up whistles for the mount, down the songbook, left the aim view; LB
  no longer blocks (LT does). Menus made for the mouse: the first press lights their first button (`_first_focus`, group
  "modal_ui"); a new one should use `Controls.leaves(event)` to close and `Controls.say` / `say_on` with `{close}`,
  `{pick}` for its key names. A press that ended a talk calls `Controls.spend()`, so it isn't a jump too. View skips the
  climb. Test, controller presses only from the title to an ability: `tests/pad_test.gd`.
- A blow tapped in a roll is off when a menu opens before the roll ends (`Combatant.hands_off`).
- **Odric looks his eighty-two years** (`PeopleRoster.LOOKS.odric`): any regular may now have `lines` (how much the age lines show) and `garb` ([clothes, colour], worn without the class's cloak, `Adventurer._setup_look`). Picture: `tests/cast_shots.gd -- "--who=person:Odric"`.
- Not tried with a controller: a real one (only made-up presses), Lily's potion game (it has code for one, `brew_station.gd`); photo mode and typing a name need a keyboard.
- **Saves beyond the Wall** (`Essentials._save_beyond`, `SaveGame.begin_copy` / `copy_on`): 10 s after a find, kill or level, joined into one, never in a fight (a hunter that lands no blow for 25 s doesn't count) nor while a chest's pile lies at your feet. Copied 0.7 ms a frame, written on its own thread; any other save, a new find or quitting is safe meanwhile. Same setting as the autosave. Continue still puts you in town. Tests: `tests/save_beyond_test.gd`, `tests/save_safety_test.gd`. Open for Noah: whether quitting from the menu in a fight beyond should cost anything.
- **Story creatures come from out of sight** (`StoryBeyond._keep_guards`, `_spots`): the first three stand at the camp or castle before you can see it, later ones and all at the Beacon start 25 m or more away outside the picture and run in, calling. They are built ahead, a piece a frame (`_wings`). At the castle they used to land on the roof, out of reach. Test: `tests/story_guards_test.gd` (also leaving and loading halfway). At the camp one on foot is bent over the bedrolls (`_over_the_beds`, `Mob.picks_over`).
- **F11 and Alt+Enter** (`GameSettings.toggle_full_screen`, heard in `Essentials._on_window_input` before anything else, so Enter presses nothing): full screen or back to the window as it was, remembered, shown in Settings. A first start (no settings, no saves) opens borderless; anyone who has played keeps theirs. At 4K the 3D stays 1920x1080 (the 1080p cap); not timed on a real card. A game kept in a window opens at three quarters of a big screen, not at the engine's 1152x648. Untried: a live fight, the climb, Windows, inside the editor. Test: `tests/full_screen_test.gd` (needs a window manager, e.g. openbox).
- **The first quest ends whatever the order** (`Journey._paid_already`, `_one_find`, `_on_bag`): a night paid before the sale counts, saves stuck at "Pay Ilsabet" are freed by `_unstick`, a creature's loot is a find too, and with only a map or a kept part in the bag Quillon takes one piece. With empty hands the line reads `EMPTY_HANDED`. Test: `tests/first_quest_orders_test.gd` (1,850 checks; `--jam` / `--free` for saves of an older version).
- **Blows never take the last breath** (the quiet breath still wants Noah's ear) (`Combatant._spend_blow`): what a blow costs beyond the last point of stamina is owed (`_owed`) and paid back before the bar fills again, so blows come exactly as fast as before, but a roll is always there after clicking.
  A refused blow or roll sends `winded` (at once, then not for 2.5 s): the bar shakes and a quiet breath plays (`CombatHud._on_winded`). Test: `tests/winded_test.gd` (`-- --count` prints numbers to compare); bots: `tests/combat_playtest.gd -- --duels=20`.
- **No long stop after arriving beyond** (8 to 13 s in one frame, about 25 s in, on the first two trips after an update that changed the land). The loading screen
  stopped slicing after 30 quiet frames, and the plan of the rim's trees then ran on the main thread. Now `Beyond._build_north` and `_make_other_gates` hold
  `Pace` to their end, `Pace.on_worker` never runs a job in front of a player (`played`), and a builder left in the old land no longer counts itself off in the
  new one (`_loads`). The trees were worked out twice because freshly solved trails were exact and stored ones rounded, so trip 2 stood a little elsewhere; and
  the shipped `beyond_trails_baked.json` never matched, since the bake took its key after `solve()` had moved the ends. After moving places, bake again
  (`tests/trails_test.gd -- --bake`). Times every frame: `/mnt/project-files/overnight/tools/trips.gd`. A PC WITHOUT THIS CHANGE can stop like that on two trips.
- `SaveGame.new_game` and `load_game` drop a half-made copy (`drop_copy`), so one game can never be written into another's slot.
- **Your story fights are yours** (`NpcBrain.keep_off`, `kept_at`, `way_round`; `Mob.fell_to_others`): while a story or side quest fight is owed, roaming travellers
  walk round within 55 m of it, don't appear there and pick no quarrel with someone inside. Whoever keeps such a fight says `keep_off` every moment. A creature
  a traveller (`stranger` meta, set by RivalSpawner) killed and neither you nor yours had hurt doesn't count, the next one comes. Test: `tests/travellers_test.gd`.
- **What a fight writes on the screen** is laid out together by `FightMarks` (`scripts/combat/fight_marks.gd`, one Control in CombatHud): slim bars (`Mob._show_plate`
  registers, `plate_due`, `plate_text`), a name on the one you face or just hit, damage figures (added up within .15 s) and the lock diamond. Each finds the nearest free
  place clear of the HUD (`CombatHud.taken`, `Notices.taken`), the locked foe and your own head, and glides there. The bar at the top is always the locked foe's; a boss
  has only its own (`boss_fight_bar.gd`, same forged look). In a fight news stands under the top bar and key hints under yours (`Notices.fight_top`, `fight_left`).
  "Slash barely bites" is gone: the line under the bar shines when you learn it. Test and pictures: `tests/fight_marks_test.gd` (all sizes; `--shots=DIR` in Vulkan).
- In `--script` tests `await physics_frame` comes back *before* the bodies move in that tick: read what a press did one tick later.
- **The lost camp** (`scripts/story/lost_camp.gd`, a `SmallWonder` raised in small steps by `StoryBeyond._build_camp`): a cold fire, a fallen canvas between two poles, three bedrolls left three ways, their things, boot prints away. `StoryBeyond.camp_xz` picks
  the most level spot near the old one and `beyond.gd` keeps grass, trees and rocks off it. The journal and the castle's sigil are things now (`LostCamp.journal/sigil`, `_lay_out`), with a small light. `BeyondWorldGen.drawn_height_at` is the ground as drawn:
  use it for anything thin that lies flat (`height_at` is up to a hand off in the middle of a square). Pictures: `tests/lost_camp_shots.gd` (empty stage).
- **Vesper is a person** (`scripts/story/vesper.gd`: `Vesper.make(parent, at, player, flare)`, `await Vesper.leave(v)`), the same one on the ridge, at the temple, the Shrine, the pass and the end. Coat and face: `PeopleRoster.LOOKS.vesper` (`cloak` = another cut Hair under the hood: `tools/sculpt/men_hair.gd -- hair_hooded`; a sewn scarf stands in for the coat's collar (`take_collar`), and the hood's cape is drawn as if 9 cm nearer (`cape_lift`), so nothing under it can come through. For the Claim and the ending Vesper waits on open ground on your side (`StoryBeyond._waits_at`): before, on top of the gate and of the 120 m Beacon, where nobody could get to them. `tests/story_test.gd -- --pass` plays from Highcrag Pass to the end in two minutes.
- **Vesper on the pass is kept for the player**: `Combat.KEPT` (a meta on a body) means only the player and who crosses with them can harm it, and creatures look past it (`Mob._valid_target`; nor do they hunt anybody whose duel is on). `NpcBrain.post` is a spot somebody stands on and walks back to; before, the story's own `keep_off` drove Vesper 90 m away. "Claim broken" only by the player's hand; any other death brings them back. Test with everything that roams there: `tests/vesper_kept_test.gd` (3 min).
- **Ysolde Gale fights in three stages** ("The wind turns" at 68 %, "Until the wind drops" at 34 %). Her wind is the move kind `gust` (`boss_fight.gd _gust`, `boss_fight_hazards.gd _tick_gust`): the cloak swings round first (`MobRig.blown`, `MobMotion._wind`, joints gale0-3 and lock0-1 made in `tools/sculpt/beasts_rim.py`), then the ground shows the lane (`fx_gust_lane`), then it comes and carries you along (`fx_gust`). Near the rim it always blows inward. In the last stage the arena calls one every 7 s (`ambient` with kind `gust`). `next` on a blink picks what follows. Tests: `tests/ysolde_test.gd`, `tests/combat_playtest.gd -- --mobs --only=ysolde_gale,hollow_king --lives=60 --runs=3` (as long and as hard as the Hollow King), pictures `tests/boss_moves_film.gd` (`--castle=Windhallow` fights in the real court). A hit with `from_afar` in its info can be parried but leaves its caller standing. A boss reads the bodies of those it will call up when it enters the world (`BossFight._read_ahead`).
  from `CloakBuilder.SHEETS`, hood up); lantern, arm and turning head: `steady_lantern.gd` (its light skips their own body, `OWN_LAYER`). On the pass: `Lanternbound.spawn(..., 6, true)`. Built a piece a frame and hidden until ready, so check `visible` before
  a talk. In the group "story_voice", not "npcs" (town grudges rename people there). Every Lanternbound carries the sculpted lantern at the hip. Pictures: `tests/vesper_shots.gd`.
- A foe that dug under or was out of sight gets its bar back at once (`Mob._update_plate` tells `FightMarks`).
- **The great eye at the end of Act I** (`scripts/story/great_eye.gd`, `art/shaders/great_eye.gdshader`; the story's one eye, Noah's "no small eyes" still holds): carved while Odric talks, a few rows a frame, then stone lids heave out of the face and part. The
  lids are one mesh of the Wall's rock with a blend shape "open" (also the blink, every 7 to 19 s); the ball is a sphere whose slit follows the camera. It writes its own thin fog, so storm and rain never hide it. Two draws and one light that reaches only the
  rock. `StoryOutpost._carve_eye` / `_open_eye`; endings change `colour`, the Warden's has none. Pictures and film: `tests/great_eye_shots.gd`.

- **The first trip is a trip.** "Bring something back" now asks for two finds, or as many as there are packs (`Journey.ask_for_finds`); one is enough to go home with, and the first pack says so. The
  packs (`beyond_satchels.gd`) stand 26, 74 and 112 m along the trail, are solid, and the compass and map point to the next one until it is taken. The first creature is `Combat.KEPT`: only the
  player can hurt it and it goes for nobody else (travellers used to kill it before you came). What counts as a find is what comes into the bag, never your own fallen pack (`PlayerData.getting_back`). Old
  saves are carried over in `Journey._unstick`. Tests: `tests/first_quest_orders_test.gd`, `tests/first_trip_test.gd` (a dagger, no rolls, home alive).
- **In a talk the camera looks at whoever speaks** (`scripts/intro/talk_view.gd`, a child of `DialogueBox`): from two lines or a choice on, over your shoulder, round you and never through you. It moves the player's
  own camera after `PlayerController`, looks the whole way over first (`_look_ahead`), changes sides when somebody walks in between, and lets go at once when you are hurt, mount, open a menu or turn the
  view. Setting "Show faces in conversations"; without camera motion it cuts. Lily's own scenes, duels and visions are left alone. Test: `tests/talk_view_test.gd` (a room; `--town`, `--beyond`; close-ups in Vulkan
  with `--cast=Odric,Vesper --shots=DIR`; `--cost`).
- **What is said in passing has a dark band behind it**, as wide as the words, two rows at most (`notices.gd` `_speech`), under your feet while there are no ability slots, over the slots afterwards. A line stays at least 3 s
  and as long as fifteen letters a second take (`Notices.stay`). Contrast on snow 8 to 1. Test and pictures: `tests/line_shots.gd`.

- **One black screen for all** (`scripts/ui/blackout.gd`): a night, a death, a gate, Moonwell, town beds beyond. `Blackout.sheet(self)` gives a sheet on layer 48, over the HUD and under menus; sheets on layers of their own are
  reported with `Blackout.watch`. While it is dark `Notices` holds back news and key hints, swallows "interact" and lifts talk boxes and said lines over the sheet. New overlays over 48 must not show by themselves.
  The music card is up 8 s after a new song and when the book closes, never in a talk or with a tip. Test: `tests/blackout_test.gd` (xvfb for the music card).
- **The climb shows the cliff, not the interface** (`intro/road_quiet.gd`, `RoadQuiet`): from the foot until Odric has greeted you, bars only while you run or are hurt (`CombatHud`, 2 s linger), quest
  line a few seconds (`QuestCorner.show_for`), no level, map or compass, one line at a time with key hints first (`Notices`, on the lower edge: `_go_low`). `lift()` brings the rest back one part after the other.
  Stand 20 s or go 14 m back and the marker stands 16 m up the road, with the compass (`IntroDirector._show_the_way`). `EssentialsSettings.chosen(key)` knows what somebody switched by hand (section
  `hand` in essentials.cfg; the file itself lists every option, so its values prove nothing): those stay. Tests: `climb_course_test`, `intro_test`, `intro_resume_test`.
- **The class select says how each one plays** (`ui/character_select.gd`): one line on who they are, one sentence on fighting (`fights`), "Born with" and three powers with their signs from the skill
  tree; focus or pointer on a power explains it in full in the same place. What a class is born with stands only in `ClassCatalog.BORN` (Combatant applies it, `born_with()` words it), the few words
  per power in `IN_SHORT`. `tests/class_words_test.gd` holds all of it against a real body. The cloak's words are in the inventory where no item is chosen.
- **A large interface on a small screen**: `UiTheme.keep_fit(root, room)` shrinks a whole page until it is on the screen (every full page: menu, title, class select, stables, songbook, keys,
  potion book, dice, gifts). New full page: call it after `add_child` and give it a line in `tests/large_interface_test.gd` (seconds), which looks for words and buttons off the screen at 1.5.
- **What you see while somebody talks** (`intro/talk_view.gd`): among the places from which a face is free it takes the one with the best view behind the head (`_behind`: street and grass banks are worth
  nothing, houses, Wall and sky a lot, another head beside it costs), low ones included. A talk of four lines or more changes shoulder once, slowly, as a line begins. Bigger flames have a body on physics
  layer 23 (`TalkView.FIRE`, made by `TownMesh.flame`), which only looking feels. While it is on: other names fade (`NameTags`), news and passing remarks wait (`Notices._off_the_face`), walkers go
  round (`round_us`, asked by both brains). Things a line names: third entry of the line, a word from `TourProps.things` (boot, ring, gate, stone, keys) or `shrine`; `IntroDirector._seen_things` turns it
  into the node. New one: `_point(name, middle, height, seen from)`. Tests: `talk_view_test` (bare room), `first_talks_test` (every talk of the first day in the real town; `--shots=DIR --sex= --scale=`).
- **A new hero learns that there is a power to choose** (`skills/first_power.gd`, child of SkillCaster): one tip after 15 quiet seconds in town (Lily 45), one more beyond if the point is still there, silent for
  good once a point is spent (a tip still standing then goes, `EssentialsHud.done_with`). The Skills page opens on the class's first power and names its key; beside the level stands "K  1 skill point"
  (`SkillBar._badge`). In a fight beyond, `FightLessons` shows "key  use <power>" while it is ready and a foe is near, until it has gone off once (`Tips.mark("do_<id>")`, 3 fights at most). Every class
  can now take a power with its first point: Argent's Mirror Plate moved to level 1. Test: `first_power_test` (needs a window, about 1 min; all six, by keys and controller, one with a moved key).
- **The quest page at a large interface**: the menu still shrinks as a whole (`UiTheme.keep_fit`), the quest page grows back by as much (`QuestsTab._fit`) and shows list and quest one at a time under 900
  units of width. `MenuTab.step_back()` is what B does before it closes the menu, `first_focus()` where a controller starts. Test: `quest_page_test` (seconds; `--shots=DIR` with a window).
- **The notice board holds nothing still** (`quests/bounty_board.gd`): sheets are pinned one a frame before it fades in, likenesses follow one after another (`build_in_steps`, then the person is freed and only the
  SubViewport's picture stays, `_prints`), taking a job changes its own sheet. In town, headless: opening 65 to 13 ms, taking 68 to 11 ms. Test: `notice_board_test` (seconds).
- **Jobs that suit the hero** (`quests/contract_gen.gd` `pick`, `SideQuests.jobs`): each day one job within a level of you and under 1 km from an open gate, one 2 to 3 levels up, one a dare that pays 2.4 times
  as much; drawn once, kept in the save (`flags.side.board`), nothing two days running. A job is wholly in its id (`ct_<day>_<slot>_<arch>_<kind>_<what>`); three-part ids are from older saves and stay
  what they were. `QuestDanger` says how strong the creatures are at the spot and on the straight way from the nearest open gate, in the same words on the board, in the offer (`DialogueBox.ask(..., note)`)
  and on the quest page. Side quests and posters ask for about two levels under their creatures (list: `jobs_test -- --list`). Test: `jobs_test` (seconds).
  From level 12 the dare is two elites together (kind `pair`). A poster whose rogue moved (`was` in `bounty_data.gd`: Sable) stays as it was for whoever had taken it (`moved` in the quest's state).
- **The visions are shadow plays** (`story/story_vision.gd`, pictures `story/vision_play.gd`, a `ShadowPlay` with the sheet's `crystal` light): the Beacon's five pictures, the Ribs' two; the endings are words on a
  colour for now. A line is one entry of `BEACON`/`RIBS`: picture, step in it, seconds, sound. Any key or button goes on one line, Tab/View ends it. `StoryBeyond.play_vision` holds the
  world (`WorldHold`) through the vision and the talk after it, and keeps you from harm until 3 s after `_run` is through, also when the scene is left in the middle (`_shield`). Story talks beyond keep you from
  harm too. The Beacon's guardians are announced first and sent 5 s later (`_lull`). Never shown before the finale: an open eye, or anything glowing in the stone. Tests: `vision_test` (seconds; `--film=DIR` with a window),
  `vision_shots` (single pictures), `story_test` (the quest steps).
- **Your own crown's castle** (`MobSpawner.garrison_level`, `MainQuest.own_castle`): until you have its Sigil its garrison stands at your level (at least 3, never over what it was); land, other castles and
  everything after the Sigil as before. `MainQuest.danger()` gives the way to the waiting story step in the board's words: on the quest page, and spoken by Odric (`_road_to_castle`; `ODRIC_ROAD`, `_GATE`,
  `_SHUT_GATE`, all recorded). Test: `castle_level_test` (all six heroes; test fights, 3 minutes; `-- --runs=0` seconds).
- **One sign at a time beyond the Wall** (`Notices.land_title`): longer news waits for the name of the land, a quick word goes under it, the name waits for a card already up there, the journal looks again
  later. The compass drops the mark of a place where the story's own mark stands (`EssentialsHud.SAME_SPOT`). Test: `signs_test` (a minute, real land).
- **The endings in pictures** (`EndingPlay`, twelve on top of `VisionPlay`; `StoryVision.ENDINGS`, `StoryBeyond.play_ending`): a picture for every line, each ending in its own light (`sun` in
  shadow_sheet.gdshader), the last ones for those who sleep at the Shrine (`lying`). Tests: `vision_test` (`-- --film=DIR --only=warden`), `vision_shots` (`-- --ending=home --lying=2 --at=48:1:4`).
- **A crowd costs about half** (`tests/crowd_cost.gd -- --town=candlewake`; people of Candlewake 3.4 to 1.8 ms a frame without drawing). `CharacterLook.rest` from 8 m on (was 30), for
  everybody who can't be in the picture, nor their shadow: `WorldTime.shade` is where a shadow one metre high ends (`DayNight` keeps it). Who rests is looked after every tick, so a quick
  turn finds them awake on its first frame, straight in their pose (`PoseDriver.at_once`). `BeyondTownLife._pause` is gone. Photo mode wakes everybody first (`CharacterLook.all_awake`).
  `Adventurer._glides`: between 8 and 40 m calm people ask the ground every other tick only; whoever waits and already faces the right way rests on their feet. `VrmBody._apply` keeps what
  never changes per bone in `_pairs`. Test: `tests/crowd_rest_test.gd`.
- **The great eye's white** has stains and veins (`vein()` in `great_eye.gdshader`); its lamp has no gleam of its own, which lay as an ember in the pupil. **Vesper's hood** ends in one line at the crown.
- **People of the towns beyond** come up out of sight, one at a time and piece by piece (`BeyondTownLife._made_whole`, `TownFolk.make`): in no group and no list until they are dressed.
- **The Dimmed in Candlewake's ring** lead you back beside the last lamp you lit (`town_beyond.gd` `_back_to`, `_beside`), or to where the walk began, which counts as lit. The old spot, the town's
  middle, lay inside the great candle. `town_quests_test.gd -- town=candlewake rough` checks place and room (without `town=` it plays Stillreed).
- **The loading tip on pages** is `{menu_keys}` (`Controls._menu_keys`): your own keys, nothing for a page without one, buttons on a controller. Tips about an action without a key are never picked
  (`Controls.can_say`). Numpad keys are named as printed (`Controls.PRINTED`). Test: `key_words_test.gd`.
- **Closing the game** (`LoadingScreen.quit_safely`) ends at any moment, also in its first seconds and while a trip loads, where it hung for good, most of all on Vulkan. It draws frames until the two
  readers of the start, the builders' jobs and all files asked for with `Reads.ask` (use it instead of `ResourceLoader.load_threaded_request`) and threads named to `Reads.watch` are done; builders stop at their next `Pace.rest`.
  Then it draws no more and waits for a last task in the engine's slow lane: with one left there Godot 4.8 never counts its workers as done. `LAST_WORD` ends the game 10 s after that in any case.
  Since Jan 1 the window goes and the mouse is free before any of that (`_out_of_sight`; the world stands still, so nothing can hurt you meanwhile): it used to stay up, drawing nothing, for the up to 30 s
  the slow lane was given (Noah: "trapped there to watch it close"). That lane now gets 5 s, then the game has 4 s to write the save and end. Never ended while the store of pipelines is half written
  (`PipelineStore.being_written`). The log says `[closing] waited ...`. Test: `quit_play_test.gd` (`--beyond`, `--clogged` with workers that are busy for 30 s: gone at once, ended after 9 s, save whole).
- **The rings on the Mirefen loading screen** are drawn by the painting's own shader (`_art_shader`) on a level surface below the painted waterline (v 0.58), so they can't reach the shore; the lily pads are found by their green.
  Closing tests in the first seconds and while loading: `quit_early_test.gd`, `quit_mid_load_test.gd` (`--at=1 --beyond`); run both on Vulkan.
- **Never stuck in something solid.** Veilstep, Charge and Wingbeat share `SkillAbilities._landing`: as far as the way is clear, then back half a metre at a time to where the whole body fits (`Standing`).
  Without a spot a cast costs nothing and says "No room". A player caught all the same (pushing 3 s, getting nowhere, a slim body inside something that isn't a creature) is set back on the last
  ground they walked on (`WayBack`), so it skips no gate; only with no such ground within 40 m on the nearest open spot. Test: `stuck_test.gd`.
  The rescue fades to dark for a moment. No skill ends over a drop that would kill (`_is_deadly`): it stops 0.6 m before the brink, or works on the spot; gaps with ground beyond and smaller drops are crossed. The look follows ground too steep to stand on further down, and asks `Adventurer.lake_at` for the water at the landing (the lakes end at the rim). A mount called to somebody on boards or a bridge looks for the floor from their height (`ground_y(x, z, from)`).
- **Mounts keep to where there is room** (`mount.gd`): a whistle puts it on your right, else round about where you see it (`_place_near`), on foot you can only get up with a clear line to it (`sees`), and you get
  down left, right, behind or in front (`_step_off`). Without any room it stands where you are and lets you through (`_under_foot`) until you have stepped away.
- **Stolen packs** have one record, in `PlayerData.grudges` (`killer`, `items` with counts, `gold`, `state`, `who`, `settled_day`), saved with your bag; `Combat.grudge_against/settle_grudge/got_back` work on it. Whoever carries your things has the meta `Combat.HOLDS`: beaten beyond, or sparing them, gives them back and settles it, so nothing exists twice. One who robs you twice has it all in one record. Old saves are read in `_whole_grudge` and `People._from_dict`. The robber stands by the Duel Ring at home (`scripts/combat/robbers_home.gd`): built from `who` by `RivalSpawner.build`, at most three, marked (compass kind "robber", town chart), gone the morning after it is settled. Regulars only get the mark. Tests: grudge_test.gd, robber_test.gd.
- **While they wait** (`RobberWait`, a child of the robber): stand, walk in to the lowest seats of the Duel Ring, sit, come back; within 7.5 m of you, or called out, they get up. `CharacterLook.rest(false)` switches the Combatant back on, which drops the pose: the node puts it back. Open grudges come before settled ones among the three. The news of them uses `Notices.first` (before hints and deeds).
- **Rivals have a level** (`who.level`, yours -2 to +2; the first one ever 1 below and x0.8, `PlayerData.rival_fought`). `RivalSpawner.at_level` picks the weapon's look and clothes of the tier, `EconomyBalance.RIVAL_STRENGTH` scales health and blow between levels, `RivalSpawner.KIT_WORTH` evens out the kinds of weapon, `BLOW_MOST` caps one blow at 40 % of the victim's health. All of it was tuned with bot fights (`/mnt/project-files/overnight/tools/rivals2.gd`, options n= lv= cls= kit= off= gear= first= two= regular=); after changing any number run it for all six heroes. Packs: `rival_gear_chance`, `rival_gold`, about 28 % of a trip's loot. Bar and name through `FightMarks` (`Adventurer.plate`). `regular_strength` keeps companions from falling behind. People made without a level (townspeople, story, practice) are as before.
- **Rivals fight you one at a time** (`NpcCombatBrain`, only for people with a level and the meta "stranger"): the one who began first has their turn, the others stand off at `WAITS_AT` and fight back only if struck. Once the first is beaten, one below `NEXT` courage leaves, a braver one gives you `BREATH` seconds. They let go beyond `LETS_GO` metres or after `DRY` seconds without a blow. Test: `tests/rival_manners_test.gd`.
- **You can run from a wand** (`Combatant`, player only): a blow from behind or the side no longer brakes you as you run (every light bolt did), one from the front does, and a bolt that staggers stops you at most once in 4 s (`STEADY_MSEC`); breaking your poise still does. Six flights of 20 s at level 20: 0 to 5 health lost, 23 to 81 with the second change alone, and the rival gives up every time. Bot fights at level 12: 59 and 65 % won over all weapons, 76 % against wands (55 before). Test: `tests/rival_manners_test.gd`.
- **Packs strike one after another** (`Mob`): shots and blinks at one target take turns (`SHOT_TURN`, shorter with more than three archers; kept as meta `shot_turn` on the target), and `_held_back()` winds a blow up a little longer if it would land within `BLOW_GAP` of another one (meta `blows_due`, on the player for targets within 4 m of them). Bosses are exempt. Missiles of one shot share `struck`: a second one on the same body does `AGAIN` (35 %). Gale bowman 14 to 15 damage to make up for it; false lamp 19/27 to 16/21, combo 0.25. Standing hero in fitting gear, level 12/20/30: three bowmen 6.7/5.4/5.5 s (5.2/1.3/1.3 before), three lamps about 4.8/4.3/4.1 s. Test: `tests/pack_turns_test.gd`.
- **The air beyond the Wall is heard, and so is the cave** (`scripts/polish/air.gd`, clips from `tools/sfx/air.py`): five beds (grass, leaves, cold wind, dry hiss, reeds), one per land (`LAND`), two players that fade over 6 s; a new land must last 2 s first. Leaves too wherever seven trees stand within 34 m, only cold wind above 170 m. Stronger on a top, softer in a hollow, among trees, at night (-3 dB) and in a fight (-4 dB), dull under a roof (own channel "Air" with a filter, `Mix.muffle`, which runs into Ambience); gusts are `plant_gust` of the plant shader, worked out again in the script: **change both together**. Gives way to a spell of weather, to the towns' own beds, silent behind the curtain and in visions. Never louder than `MOST`. `scripts/wall/cave_sound.gd`: a low bed, drops only from the cave's pools, 3 to 11 s apart, and `WallAmbience.shut` keeps the wind outside. `scripts/polish/fire_sound.gd`: one player at the nearest fire within 9 m, town and beyond; a fire is a body on `TalkView.FIRE`, so new fires need nothing. Test: `tests/air_test.gd` (`-- beyond --no-mobs --no-loot`, `-- town`).
- `tests/gate_locks_test.gd` expected all 15 sealed arches beyond; since gates are built only within 1,800 m it now checks that every gate that stands is sealed.
- **The hero's powers mind the ground and what stands in the way.** `Cover.hides` (scripts/combat/cover.gd) is the one rule for creatures' attacks (`Mob._shielded`), for
  `SkillAbilities.near/in_cone/on_line/target_in_front` and for the staff's nova: hidden means the head and both shoulders are behind rock, wall or ground. New powers that find their targets
  through these four need nothing. A locked target behind a wall counts as nobody in reach and costs no mana. Spore Burst's pods burst at the foot of a wall they'd fly into (`_pod_lands`).
  `drag()` pulls in steps of 0.4 m over the ground (`_pulled`, up to about 66 degrees steep) and stops at walls, rocks, deep water and brinks; only `CharacterBody3D` are pulled. Test: `tests/powers_ground_test.gd`.
- **A companion joins your fights and starts none** (`CompanionBrain._is_threat`): their business is a creature that is after you, them or another of the party (its state and target, not its
  distance), or that you hurt in the last 10 s. Your lock-on only chooses among those, also in the middle of a fight once their blow is done; a creature that lets go of you is let go. One that has
  noticed you but not attacked: they face it and wait. Tests: `tests/companion_test.gd`, `tools/companion_fights.gd` (every kind, 15 m off, with and without a companion).
- **Loot stays where one can get it.** On water deeper than 1.1 m a light or your own pack floats and
  rocks (`LootBag.lay`, `_within_reach`); `FallenPack.restore` lifts packs that older saves left on the bottom.
  Over the brink of the world or in the crater it comes to the first ground one can stand on, towards the player,
  or towards where they last walked (`Beyond._ashore`, set as `LootBag.ashore`). Place new bags with `lay(p)`, not
  `global_position`. Test: `tests/afloat_test.gd`.
- **Creatures have eyes and ears.** `Mob.notices(t, reach)`: all of its reach within 60 degrees of its face, 60 %
  beside, 35 % behind, none through walls (`Cover.hides`); hearing 25 % (40 % when you sprint, gallop or fight) through
  walls, none through a floor. Bosses and creatures with the meta "story" know who is there, as before. One that
  notices you or is hit while calm calls the calm ones within 14 m that have you in reach (`_call_pack`). Prey
  that flees goes by the same rule. Guards on castle walls (`lookout`) stand at the battlements
  (`RimLife.at_parapet`) and look and shoot over them (`_outlook`). Test: `tests/notice_test.gd`; all kinds: overnight/tools/sneak.gd.
- **Creatures and deep water.** `Mob._mind_water`: a land creature wades to 0.6 of its height, then walks round or
  paces the bank. If none of its blows lands on a swimmer for 8 s, or it is shot at and has nothing to throw, it
  turns its back (`_turn_away`): out of bowshot, a boss to its lair, and its wounds close (`_stay_away`). Kinds with `"swims": true` in MobCatalog swim
  at the surface. Whoever ends up in deep water paddles ashore, its head out. Piers and bridges carry them
  (`_deep_at`). Creatures steered by a brain (MobHabits: otters) see to it themselves. Test: `tests/shore_test.gd`;
  all kinds: overnight/tools/swimmer.gd, real lakes: overnight/tools/lakes.gd.
- **A real pause (item 96).** Esc's settings page holds the world still, in town and beyond. Everything that pauses goes through `WorldHold` (scripts/essentials/world_hold.gd): `hold(who, on)`; `alone()` is where an online game says no. The game clock (`Combat.now_msec`) stands still too. **Timers in play code must be `create_timer(seconds, false)`**, or they run on through a pause (`tests/pause_test.gd` looks through all scripts). Losing the window beyond the Wall opens the settings page (not in talks, loading or scripted runs: `GameMenu.heeds_window`); any page that is open holds the world while the window is away. The other pages stay live, and the first blow that hurts shuts them in its own frame (`GameMenu._on_hurt`; poison already at work doesn't; menu keys are ignored for 0.4 s after it; nothing is written to disk). The sound bars play a sample once they rest, since the world is silent. The first time a creature turns its back on a swimmer a tip says why.
- **Eating and drinking you can see (item 97).** `Sip` (`scripts/combat/sip.gd`, child "Sip" of the player) is the one way to
  use a healing item, from the quick heal key and from the pack: the free hand takes the thing from the belt to the mouth,
  walking pace, no blow or power meanwhile. Swallow after 0.68 s: only then is the item used up (`PlayerData.use_up`), and
  health flows back over 0.6 s; the next one 3 s after the last. A roll or a new guard before the swallow breaks it off and
  costs nothing, a blow does not. Asked for in the middle of a blow it goes before the next one (`Combatant._take_intents`),
  however fast the player clicks. Flasks are drawn open (`LootModels.build(id, true)`, baked as `*_open.res`). Swimming and riding: same times, no motion. The motion is `PoseDriver._sip_layer` (elbow out
  and head over the shoulder, so it reads from behind); a shield goes to the back meanwhile (`Equipment.tuck`). Things to eat are
  baked (`tests/loot_bake.gd`: run it after adding one). A blow also shuts shops, stash, mount shop and songbook beyond
  (`PlayerAssist._shut_counters`), and clicks and page keys pressed just after a blow shut a page are swallowed
  (`GameMenu._late`). Tests: `tests/sip_test.gd`; `tests/fight_lessons_test.gd` needs a window (headless it fails 9 checks).
- **The quick slot (Dec 30, Noah's ask).** One potion or food ready at a key, right of the four ability slots: `scripts/ui/quick_slot.gd`
  (what is in it: `current`, `choices`, `next`, `put`; and its picture, drawn by `SkillBar.quick`). 5 (or R, d-pad up) uses it
  (`PlayerAssist.quick_use`, action still named `quick_heal`), F (LB + d-pad right) puts the next one in, the pack has a button for it.
  Weapon slots moved from 5-8 to 6-9 for it. Saved as `PlayerData.quick_item`; empty = the healing item that fits the wound, as before.
  A picked one that is used up is stood in for by the best of the same sort. New: mana vials (`"mana"` in an item's stats, `Sip` lets it flow back),
  sold wherever both tonics are. Heart or star plus a word, never colour alone. Test: `tests/quick_slot_test.gd`.
- **A parry is timed, not hammered (item 98).** A guard raised again less than 0.45 s after the last one came down only blocks
  (`Combatant.GUARD_RESTS_MSEC`, `_guard_rested`); a parry clears the wait; a guard that
  stood 0.45 s may be let go and raised again at once, but only once in 1.2 s (`GUARD_SPARED_MSEC`); and drawing the weapon into the guard doesn't count as
  lowering it. Same for people who fight you. The tip "hasty_guard" says it once. Tests: `tests/guard_test.gd`.
- **Reading cards wait for the end of a fight (item 99).** `EssentialsHud.tip` holds every card but `FIGHT_TIPS` until 3 s after
  the last fight (`Notices.quiet_for`); one that is up when a fight begins goes and comes back whole. A card counts as seen once it
  is up, not when it is asked for. A new tip that helps in the fight itself goes into `FIGHT_TIPS`. Praise goes through
  `Notices.after_fight`, which waits the same way. A controller that drops out
  beyond the Wall opens the settings page, which stops the world (`GameMenu._on_pad`). Tests: `tests/fight_cards_test.gd`,
  `tests/pause_test.gd` (the controller part needs a window).
- **The dead float.** (item 100) Killed while swimming, a person goes limp, sinks a little and rises onto their back (`PoseDriver._drift`, about 1.7 s), rocking with the same swell as the pack, which lies a metre beside them (`Combat` on death). Cloth in the water trails along the body (`ClothDriver.AFLOAT`). Reviving there blends back (`_come_round`). Dead creatures float too (`Mob._physics_dead`), those of stone sink (`DEAD_SINK`). The blow makes rings and a splash (`WaterWorld.stir`). Test: `tests/afloat_test.gd`.
- **Locked-on shots lead their target.** (item 101) `Combatant.lead_point()` aims the player's bolts, arrows, orbs and lances where the locked foe will be: its ground speed smoothed over 0.15 s, at most 0.8 s ahead, not for a stagger or shove, stopped by walls. Orbs steer to that point too (`Projectile`), and the body follows it all the time instead of snapping at each shot (`_to_foe`, `FOLLOWS`). Free aim, rivals, companions and archers aim as before. Test: `tests/lead_test.gd`; hits by speed and range: `/mnt/project-files/overnight/tools/lead2.gd`.
- **Fighting from the saddle.** (item 102) A ridden animal is a long shape (`Mount.edge`). `Combat.stand_in()` gives the edge of it in place of the rider: creatures measure their way and their reach from there (`Mob._at`), and give way when they are inside (`_stand_off`); the rider's reach starts there too, so blows landed and taken stay as on foot. With a melee weapon and a lock the horse keeps a near foe about 41 degrees off its neck on the sword side (`FOE_OFF_NECK`), the rider turns in the saddle (`Combatant.saddle_twist`, `PoseDriver._turn_in_saddle`); without a lock the blow goes where the player looks. New code that asks how far a player is should use `Combat.stand_in`. Test: `tests/saddle_fight_test.gd`; pictures: `/mnt/project-files/overnight/tools/saddle_shots2.gd`.
- **Powers from the air hit or are kept.** The lance, the spores and the ember breath aim in three dimensions at a target more than 3 m
  higher or lower (`SkillAbilities.aim_dir_steep`; nobody locked on: only at a near point below), with their usual reach. Whatever needs
  foes round you refuses when you are over 4 m up and nobody is in its reach: `too_high()`, "Too high up.", no mana, no cooldown. Wingbeat and
  Charge are leaps: only a rider is refused, on foot they carry you off any ledge. A new
  power that hurts gets a line there. Test: `powers_from_air_test.gd`; on a real griffin over real hills: `overnight/tools/griffin_powers.gd`.
  With nobody locked on a look down counts only off the ground; on foot the aim is level. Where the ground rises in the way of the level aim, it follows
  the slope to the target, locked or not. At a locked foe it takes the first of level, middle and head whose way is clear (item 117; why a lance
  misses on real land: `overnight/tools/lance_misses.gd`).
- **The stone that fell off the Wall is a piece of the Wall.** (item 118) `scripts/wall/foot/stone.res`, carved by `tools/wall/carve_stone.py` and
  `pack_stone.gd` the way the foot is; it wears `TheWall.rock_material`. Its metas: `solid` (collision), `shade` (casts the shadow, drawn in, or
  cracks speckle), `chip`. The ground it lies in (bare earth, a heaped rim of the painted ground, tufts) is `town/places/fallen_stone.gd`. No coarser steps on purpose: thinning drops the worn, paler place. The hero now steps up and lays the right palm on it:
  `PoseDriver.touch(at, out)`, INF lets go; good for anything a hand is laid on. Test: `tests/stone_touch_test.gd`. Vulkan pictures of the whole
  town in the cloud: `tests/tour_shots.gd` at 960x540 with the swap file on (OpenGL crashes there now).
- **Carved numbers are whole.** (item 116) `Cinzel-Bold.ttf`'s 8 was one stroke crossing itself, which TextMesh drops without a word; its
  overlap is united in the font file (fontTools `removeOverlaps`, same look). A sign line with a 3 uses curve_step 5. The sale boards' posts
  stand clear of the words. After changing the font or `Carving._straight`: `tests/carved_letters_test.gd`, a few seconds.
- **The first climb waits for its cliff.** The loading picture lifted 2.5 s after the scene stood, though the cliff could still be building: black
  screen and a hero not yet placed. `Pace.must` counts work the player cannot start without; the picture stays while it is above 0 (90 s at most).
- **The woken say a word.** Those the ending wakes say one line of their own the first time you talk to them, friend or foe, and a
  second if you sat at their bed: `LongSleep.WOKEN`, said by `people_outpost.gd _talk`, flags `woke` and `sat_with` in Journey. The one
  still asleep at dawn has new words at the bedside (`STILL`). Recorded. Saves already past the ending stay silent. Test: `long_sleep_test.gd`.
- **The manor you save up for feels like one.** `scripts/housing/`: `manor_dress.gd` furnishes the eight
  rooms, the hall and the landing. A room may stand in any of four sizes, so it keeps a book of what every
  wall holds (`book`, `spot`, `against`) and pieces ask it for a free stretch; chests, stands and boards come
  first, from `Rooms.plan()`, whose numbering the saves rely on: never make `places` shorter or reorder it.
  `manor_front.gd` has the bays, the balcony (its door is `BalconyDoor`) and the terrace behind the back door,
  which goes to the room that needs its walls least (`minds_door`); a stand or board in its way keeps its number
  and moves to the middle. `manor_garden.gd` has the walk, the beds and one thing for each plot. The lawn is
  the town's own grass, kept short by the global `manor_lawn` (turf_paint.gdshaderinc). `manor_sight.gd` draws
  only rooms one can see, by looking through two doorways in line: over 31 viewpoints 31% fewer triangles than
  before with far more in the rooms. New plaster is whole: a plaster with `crack_amount` 0 has no thin places.
  The house stands 2 m nearer the road (`HOUSE_AT` -3) to make room for the terrace. Test:
  `tests/manor_reach_test.gd` (1 min, no town): every kind of room in every slot, all chests, stands, beds and
  doors in reach. Pictures without a town: `/mnt/project-files/overnight/tools/manor.gd` (OUT, VIEWS, ROOMS, ONLY);
  `manor_walk.gd` beside it walks a hero through with real keys. It found that chimney hoods were not solid,
  so the camera went behind them: `F.fireplace` now has a shape for the hood, in the town too.
- **The first loading is short.** After an install or an update the town has to be built once (101 to 112 s of loading in the cloud, now 10 s when the title and story took long enough). `scripts/ui/loading/town_ahead.gd`: the title starts a second copy of the game (`--headless -- --town-ahead=<cache folder>`, no window, no sound), which builds the town and the land under the cliff (`VistaFront.keep`) into `user://` and ends itself. `TownBuilder.build()` waits for what is left of it (`TownAhead.wait`), or builds as before when it is not yet awake, gets stuck for 45 s or was never started (somebody pressed straight through). Quitting ends it; after a crash of the game it ends itself within a minute. It takes at most two workers for group jobs while the title is up. Its log: `ahead.log` in the cache folder; `AHEAD_LOG=1` adds the dearest pieces. Everything it writes is written as `.part` and renamed, or counts only with the town's `done`. Rule: every MultiMesh in the town is filled through `scripts/outpost/town/strewn.gd` (`at`, `tint`, `data`, `box`), because Godot without a renderer forgets where the pieces stand; one that isn't makes the copy give up with an error that names it. Test, with an empty user folder: `tests/town_ahead_test.gd`. A MultiMesh with custom data needs `use_colors` too: without it the Compatibility renderer drew the cliff wall's stones white once they came from the cache (Vulkan never did).
- **A blizzard at night is white, an ash storm has a glow.** After dark the haze takes 95 % of its colour from the sky, which is black, and the
  flakes take theirs from the haze. Kinds in `weather.gd` may now have a "veil": at night their air has its own colour ("night_air") and its
  daytime thickness, and "glow" lights the ground a little (ash only). Rain, sand and glass have none and are as they were. Tests:
  `weather_night_test`, `weather_test`; pictures: `weather_shots.gd` with FRAMES=12, with fewer the haze still shows the sky of the picture before.
- **The cave's outer rim is the Wall's own rock** (Noah's yes, Dec 30: colour only). The rock's look is one function, `wall_look()` in
  `art/shaders/include/wall_look.gdshaderinc`; `wall_stone.gdshader` writes it out, and the `MOUTH` variant of `cave_rock.gdshader` crosses over
  to it between z -307.5 and -301.5 (light too). `TheWall.wear_face(material)` makes a material follow the Wall's bounce, haze and foot fog. The
  edge sinks into the dark toward the inside, so from afar the way in stays as black as it was. No mesh, no collision, nothing inside touched.
- **A talk keeps its faces when its first line is nobody's.** `TalkView.line(.., opens)`: only a line that opens the box may begin a new talk.
  Before, one first line without a view (told by nobody, speaker too near) cost the whole talk its faces, at the gate for example. The other way
  round, a view that you turned away from now stays away until the talk is over. Test: `talk_view_test`.
- **A mount looking for its footing looks past people lying there** (`Mount._floor_hit`; `tests/mount_fallen_test.gd`).
- **Small things that hung in the air:** `Kit.rubble` sits its stones into a slope; milk and bread stand on the shut door's step; horseshoes touch
  the stable's gable. `props_seated_test` no longer reads MultiMeshes without a renderer (their places read as nothing there).
- **The dead lie like people.** `scripts/characters/anim/fallen.gd` (Fallen) holds four ways to lie (back, crumpled, side, face down), chosen by the side the last blow came from. A way is a map from above (which way each limb points, how high its end rests), and the joints are turned to fit the body itself, so hands and heels touch whatever the build or slope. `PoseDriver._do_death` buckles, topples, then lays the limbs down in 0.3 s. Cloaks and skirts drape over whoever lies there (`ClothDriver.lying`/`ground`, the "somebody lying" part of `cloth_flow.gdshaderinc`; `tests/cloth_test.gd` doesn't repeat that part), eyes close. Once still, `CharacterLook.lain` poses the body once a second only and `VrmBody` keeps the hair as it fell: ten dead cost 0.9 ms a frame headless instead of 7.4. The body's hips and those of the clothes now stay together in every pose (`VrmBody._apply`; was only for the sleepers). Test: `tests/lie_test.gd`.
- **Those who don't wake lie in beds, and you can sit with them.** `scripts/story/sleeper_bed.gd` (a carved bier in the
  Shrine's stone, mattress, pillow, patchwork quilt, hands folded, breathing within 24 m, each one's own thing from
  their `VIGIL` line), six places on the quiet north-east side of the fountain (`LongSleep.PLACES`, order of filling).
  `LongSleep.prepare()` decides who fell asleep and builds the beds behind the loading curtain; `homecoming()` only tells.
  `sleeper_company.gd`: a neighbour sits with them by day, Ottoline by night (while she wakes and isn't out herself);
  gone during the raid; they change only while you are over 34 m away. `bedside.gd` (the fountain bench's sitting,
  `fountain_seat.gd`, with another place, picture and words): "Sit with" really sits you down, camera on the face.
  `OutpostHosts.show_center` has a soft dark band under the words. Eyes stay shut lying down (`VrmBody._face_lod`).
  How each one's arms lie is worked out per body by `tools/sleepers/fold_hands.gd` (writes `sleeper_arms.gd`: arm turns and
  how high the body is under the quilt): run it again after bodies, clothes or the bed change.
  Nobody is drawn below the waist: legs shrink away and coat hems are drawn in (`_only_what_shows`, `_draw_in`), the quilt has one
  shape for all from the hips down (`LEGS`). `VrmBody.lies` keeps body and clothes together lying down: without it the clothes sit
  7 cm beside the body (true for anyone else who lies: fallen, asleep, swimming; not changed there).
  Cost: a full body each frame was 3.2 ms for all seven, so only the one you sit with is worked out like anyone; the
  others get three frames every 1.5 s and rise and sink every eighth frame (tools/sleepers_cost.gd there measures it).
  Test: `tests/long_sleep_test.gd`; pictures: /mnt/project-files/overnight/tools/sleepers.gd.
- **A companion who falls can be helped up.** At zero a companion beyond the Wall goes down on their knees (`FriendDown`, child of each
  companion; `Health.last_stand` asks it before anyone dies). `Combat.DOWN` on their body: nothing hits or hunts them. Hold "Talk / use" 2.5 s
  beside them (a blow, a roll or letting go breaks it off): up with 40 %. Quiet for 8 s: up alone with 25 %. The second time in a trip they go
  home once it is quiet, and stay in your party for the next trip. At home (`_last_raid`: `went`, `left`, `helped`) they remember it.
  `FriendMarks` in CombatHud: name and health line under your bars, a hand in a ring over them or at the edge of the picture.
  Test: tests/friend_down_test.gd. Puddles (terrain_pbr) are brown water with a dark muddy rim now, no grass showing through.
- **Weather that passes over, closes the sky and wets the land.** Another land's weather counts after 3 s there and fades in over 8 s (`weather.gd` `_mix`: each kind's share; `weather_fx.drive` draws both).
  Rain and ash close the sky under one lid (`overcast` in `day_night_sky.gdshader`, KINDS "gloom" and "lid"; under a full lid stars and clouds are not worked out). Rain wets everything in 40 s and it dries in
  2 min (`_soak`, the global shader number `rain_wet`: x wet, y puddles): ground, rocks, dry walls and grass, only in the lands where it rains; puddles near you on level ground. Test: `tests/weather_test.gd`,
  pictures: `tests/weather_shots.gd` (`rain@14@side@1` = soaked).
- **No free hunting from the air.** A walking creature shot at by somebody up on wings (`Mob._is_aloft`: off the floor, higher than it can bite) does what it does for a swimmer: it turns its
  back, runs `WINGSHOT` (78 m) away and heals 20 % a second, and runs again if the wings follow. A boss goes home and heals. Those that throw, spit or shoot fight on. Land, or come low, and it is back.
  Where a slope stops the straight way it searches the ground in 4 m steps (`Mob._way_out`, under 1 ms), past your feet if need be, and round what it gets stuck on (`_mind_the_way`).
  Tip "from_air" (`Mob.turned_tip`). Folded wings lie along the flanks (`MobPoses.FOLD_*`). Test: `tests/from_above_test.gd`; all kinds: `/mnt/project-files/overnight/tools/from_above.gd`.
- **No free target practice from a rock.** Animals that can't get at somebody more than 1.2 m above them (steeper than a slope, `Mob._mind_perch`) give ground
  after 3 s of trying, or at once when they are hurt at its foot: `_give_ground` looks for a rock or trunk to hide behind (`_behind`, 21 directions, once), each of the
  pack somewhere else, or without one outward as far as the ground lets it, up to 26 m (`_as_far_as`), over no edge (`_walkable`, `_edge_ahead`, also while staggered). They come back when you step down, move 3 m, or after 8 s, later 12 and 16 s at the same rock.
  Wounds stay. Bosses, flyers and all who shoot or throw are left out. Tests: `tests/perch_test.gd` (90 s).
- **Rock and wall protect you, and a breath looks like what it is.** `Mob._shielded(who, from)`: blow, breath, slam, bomb, ring wave and fire sweep do nothing
  to somebody whose head and both shoulders are behind something solid (rays, asked only about who would be hit). Blows start in the middle of the body, never at
  the claws. `_think` asks the same: whoever is after a hidden hero starts no blow at the rock but walks round it (`_covered`, `_round_it`); blinks, burrows,
  spikes and rain still find you. A charge that ended at a rock isn't tried again until you have moved 2 m (`_balked`). Breath flames take length and width
  from the attack (`MobRig.set_breath`), stop at a wall that fills their way, and are drawn by `fx_puff` (fire, or kind 10 `SpellArt.BILLOW` in `colors.breath`);
  they were untextured squares, 10 to 14 m long for everybody. They dive from the mouth to the ground, run along
  it (also up or down a slope) and fade within 2 to 6.5 m of the camera and where they touch the land (`clear`, `lift`, `ground` in `fx_puff`). Many rocks beyond are bodies without a node: a ray's `collider` can be null there.
  Test: `tests/cover_test.gd` (2 min).
- **A charge hurts where the beast arrives.** Charges, pounces and dives (`Mob._rushes`: a melee blow with a lunge of 3 m or more, 8 m for bosses)
  used to hurt anyone within the range they may START from: a rhino from 19 m off. Now the way is measured when the beast sets off (`_aim_rush`, at most
  15 m/s, bosses 22), it runs straight and hurts who its head or chest meets (`_rush_meets`). The mark on the ground is the lane it runs, as wide as it hurts.
  The second and third bomb of one volley do 0.35 of the first to the same one (`burn_ground(..., struck)`). A new rushing blow needs nothing but its
  `lunge`. Test: `tests/charge_test.gd` (35 s, every rush in the game).
- **A gentler step from level 4 to 8 near the first gate.** Everything that protected a new hero ended at level 5 at once (four wolves beat the bot 8 of 8). Within START_RADIUS of the first gate the dangers now ease in (EconomyBalance: EASING_THREAT, EASING_PACK, EASING_ALONE, fair_pack, is_calm_area): no elites or warbands before level 7, everything open at 8, farther out as before. `CarryHome` says once, 3 quiet seconds after a fight, that experience now has to be carried home. Test: tests/easing_test.gd. Bot fights: /mnt/project-files/overnight/tools/packs2.gd.
- **Creatures look right in a fight, by day and by night.** `mob_hide` and `boss_matter` take the edge light from the smooth body normal (`TOON_RIM_BODY`, `v_body`) and let the relief fade edge-on: no more rows of pale dots along fur and scales. `outline.gdshader` measures the ink at 1080 lines, so the smaller pictures of Automatic resolution no longer draw it 1.5 times too thick. `moon_fill` is gone: it lifted the darkest things most, so at 23:30 every creature, boss and mane was a pale grey ghost, brighter than at noon. Pale paint alone catches a little moon (`moon_on_pale`, by the plain paint, so wool, bone and horn read as pale at night). TRAP: without `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json` a cloud run falls back to OpenGL with one error line and draws dark things nearly black; check that the log says Forward+.
- **The Chronicle page keeps what it built** (`chronicle_tab.gd`): opening it took 15 to 22 ms, now about 2. Cards, numbers and trips are changed only when they are new; `chronicle_test` covers that. `menu_feel_test` waits by time for its fades and names the slowest page. Slowest now: map and friends, about 14 to 16 ms. Page tests must set `root.size` themselves: a headless window is not 1280x720, and `voice_settings_test` missed a page that scrolled.
- **Nights you can see in, and Brightness** (item 84): `DayNight` eases every environment's contrast to 1.0 and the moon's shadows to `MOON_SHADOW` (0.64) with `WorldTime.night_amount`; noon is untouched. The shadows matter most: under trees the toon light let nothing through, and more ambient light hardly helped. Below about 0.6 the moon's shadows fade out altogether. The Display page's Brightness (80 to 140 %) is `scripts/ui/brightness.gd`: a gamma curve (half floats) put on whichever environment the picture is drawn with, looked up just before each drawn frame, so the cave's, the bout's and any later copy need no word of it; at 100 % there is no curve. Test: `tests/brightness_test.gd`. Trap for pictures: with `disable_3d` or few drawn frames the sky's light keeps the old hour (nights come out too light): draw a dozen frames after setting the clock. The whole town in Vulkan needs about 14 GB here: add a swap file. The three moons beside the slider show the same curve.
- **The interface size reaches the letters of the full pages** (`UiTheme`, item 83): `fit` still shrinks a page until it is on the screen, but its letters stop at `LEAST` / shrink: 11 units at 1.0, 16 at 1.5, which is 27 px on 1080 lines (18 before, at any setting). It follows the slider with the page open. On a full page, set a size of its own with `UiTheme.letters(control, size)`, never `add_theme_font_size_override`; a theme inside the page with `UiTheme.wear`; drawn text takes `maxi(size, UiTheme.least(self))`; a control that must lay itself out anew has `_letters_changed()`. Made room: the menu's top bar gives up name, gold and place, and gold and level stand at the foot instead of the motto; the satchel's filters wrap; the skill tree, its left column and Mastery scroll when they are taller than the page. The quest page grows as a whole and opts out (`least` meta on its row). Test: `tests/letters_test.gd` (headless, a minute; `--shots`, `--list` to compare two versions); it does not see drawn letters.
- **Voices are set on the settings' Audio page, at the title and in the game** (`SettingsPanel`, item 82): volume and "Speech" are read from and kept by `PeopleVoice` (`_value`, `_put`), not `GameSettings`. The pages of that panel sit in a scroll box and fit without scrolling at 1280x720 (they used to run under the buttons); a page with more than eight rows will scroll. The Mirefen has a reed bed of its own (`audio/sfx/air/reeds.ogg`), Lily's fountain is on the Ambience channel. Shown words are British (favourite, Traveller's), ids stay `favorite`, `traveler`: they are in saves. The sample sentence must be a recorded line, or nothing is heard. Test: `tests/voice_settings_test.gd`.
- **The best moments have a sound of their own** (`scripts/audio/moments.gd`, clips from `tools/sfx/moments.py`): an errand done, a level, home alive, a chapter, a gate's seal, a duel won or lost. One family of bells, only root, fifth, octave (the climb that opens the Wall motif), moved into the key the music is in just then: `audio/music/keys.json` has a letter (A = C ... L = B) for every 8 s of every recording; **after new or changed music run `python3 tools/music/keys.py`**. Whoever shows the words rings the bells (`Notices.tell(..., sound)`, `SkillBar.banner(..., sound)`, `Moments.ring(name)`), so what waits is heard when it is read. Of two at once only the bigger rings; a bigger one lets a smaller end. Seal and chapter hold the music back 3 dB (`Mix.hush`). Test, in real time: `tests/moments_test.gd` (also measures how far under a sword blow each is: 4.7 to 10 dB).
- **The outpost is heard, and somebody makes the sound** (`scripts/outpost/outpost_work.gd` and `outpost_sound.gd`, put on by `polish.gd`): a striker at the Emberforge's open forge (7 to 18:30), a sawyer beside the Grey Goose (8 to 18), four guests each at the Last Hearth and the Ledge of an evening (`POSTS`, places in the house's own space: if `TownBuilding._tavern`, `_smith` or the seed changes, look at them again). `TownWork` moves their hands (kinds `smith`, `saw`, `table`; the first two go by the meta `arm`, so the ring and the arm are one thing). Market talk by day, as loud as there are people about; the inn's talk comes through the wall and opens over the doorway, only while guests sit there; the cathedral strikes once when an hour turns of itself, never when the clock leaps. All on Ambience, silent in the climb, behind curtains and during shadow plays (group `shadow_play`). `_level()` keeps `max_db` at the volume: Godot otherwise makes a sound up to 20 dB louder inside its `unit_size`. The Wall's wind is on Ambience too now. Clips: `tools/sfx/outpost.py`, sources in `audio/sfx/outpost/CREDITS.md`. Test: `tests/outpost_sound_test.gd`.
- **The mix** (`scripts/audio/mix.gd`, put on by `GameSettings` when a channel gets its volume): a hard limiter at -1 dB on the Master, a compressor on SFX (from -10 dB, 2.5 to 1, so steps and doors stay as they are), and a dip of everything while somebody near you speaks (`Mix.DIPS`, an effect of its own: the sliders' volumes are never touched). `PeopleVoice` decides how far: in full for talk and for barks within 9 m of the camera. The unblockable warning has its own channel `Warning` and never dips. Who speaks while fighting is 4 dB louder. Measured: fights -17 to -18 LUFS (-12 to -14 before), nothing over 0 dB with every slider at 100 %, Odric's advice in a bout 5 dB under the blows (18 before). Test: `tests/mix_test.gd` (real time, no --fixed-fps). How loud it feels needs an ear.
- **Goals you can read**: locked powers, their level marks and undone deeds use full `C.faint` or `C.dim` (4.9 to 1 or better on the page). Locked shows in the grey rune, ring and card, never through see-through words.
- A whistled mount arrives (`scripts/mounts/mount_arrival.gd`, `Mount.whistle`): it starts 11 to 22 m off, out of the picture, runs in (flyers glide down from 12 m) and stops a little ahead of you, in reach after about 1.1 s. The way is looked for once, 0.6 ms a frame: bends and straight lines first, then the ground round the goal cell by cell (towns, boards). It never comes closer to you than half a metre, and stands where you can get on (`PLACES`). No way free: it appears as before and the line only says it is here. It follows you if you walk or run on, for 8 s from the whistle (`_look_after_you`; corners among houses). `call_to` still sets it down at once.
- Weapons and armour from ordinary creatures (`scripts/loot/gear_finds.gd`, called by `Combat.on_monster_death` for your and your companions' kills beyond, not in `roll_loot`): the first find falls between kill 6 and 12, once per hero, a weapon of the kind you fight with, at most 1.5 times as strong as yours; then 1.5 % a kill, elites 20 %, never more than 60 kills without. Left lying, the first find comes again after 6 to 12 more kills. It alone has a tall light in the colour of its rarity (`LootBag.find`) and, once taken, one card (`scripts/ui/find_card.gd`, shown by `Notices` after the fight and before a deed that falls with it). Kept in the save (`gear_dry`, `first_find`, `first_card` until it has been shown). `TIERS` holds the quality down so that a kill pays what it did (materials, gems and treasure are a little rarer for it). The light over it is green and `LootFeed` says "Better than yours" with the key to the pack. Tests: gear_finds_test.gd, economy_test.gd.

## The 5.6 s stop after arriving beyond (Dec 25, thread "Make the land beyond run smoothly")

From Noah's first play of b8b036f1 (`/mnt/project-files/perf/dec25_noah_play/`).

- `FirstLook` kept new far things back for 3 to 8 s and then showed them, ready or not. After an update the queue of drawing programs is much longer than that (14 new shaders: 15 to 18 s on four cloud cores). Now it also waits until the queue has got past them (a low-priority worker task, as in `Pace.shaders_compiled`), at most 30 s. A field of many (MultiMesh) is judged by its nearest instance, not by its box, which is hundreds of metres wide. **That this was the 5.6 s stop is likely, not proven.** The log now says `[first look] N ms, the first frame with: ...` when a frame over 0.4 s showed something new: look there first.
- 66,500 lines `Index amount (272) must be a multiple of ...` came from the wild flowers (`PlantMesh.ground_from` ignored the index), mended in PR 396. **Whoever reads a mesh back with `surface_get_arrays` must use ARRAY_INDEX if there is one.**
- Cloud: `Illegal instruction` at the start of a rendered run means Mesa's shader cache came from another kind of processor. Set `MESA_SHADER_CACHE_DISABLE=true` and a fresh `XDG_CACHE_HOME`.

## The land beyond goes up only where you are (Dec 24, thread "Make the land beyond run smoothly")

After every arrival the land went on building for about a minute: trees and rocks of the whole round world, 34 hidden places, 64 hidden chests. On Noah's PC the first gate ran at 22-28 fps meanwhile.

- `BuildWhenNear` (`scripts/beyond/build_when_near.gd`, `Beyond.near`): `near.add(where, reach, builder)`. One part at a time, nearest first, once you are within its reach. Reaches lie past the distance to which anything of the part is drawn, so nothing is seen to appear. **Something new and big in the open land should go through it too.**
- Used by `BeyondScatter` (big rocks from 3.2 km, trees and the rest from 2.1), `Secrets` (`PLACE_FROM`, by form) and `HiddenStashes` (750 m). All places and chests are *known* from the start (`Secrets.places`, `stashes`), only not modelled.
- `north_ready` and `rim_ready` now mean "it is known where everything goes". Without a loading screen (most tests) everything still goes up at once; through one, `-- --whole-land` does that.
- The far gates' crags are shaped on a worker.
- Cloud, headless, standing at the first gate: building ends after 17 s instead of 30 (no frame cap), 7,400 fewer nodes. A frame costs 10-11 ms while it builds and 3.5 after.
- `tests/build_when_near_test.gd` (also with `--stay`) builds all the rest at the end and checks that none of it would have been in sight.
- `tests/drawn_parts.gd`: what each part of the land costs to draw, by hiding it.

## The full playtest: run it before merging (Dec 23, thread "Build an automatic playtest")
- `tools/playtest.sh` (headless, about 6 minutes, 15 lines or fewer, exit code 0 or 1). For changes to how the game plays, loads or saves; not for small looks, text or sound.
- A bot (`tests/playtest.gd`) goes title, new game, climb, tour, first night, every menu page, through the first gate, a real fight, loot, home, selling,
  out again, dying, waking, then a NEW process: Continue, and name, gold, level, bag, gear, quests and lost packs must be the same. Any script error also fails it.
- After a failure, `tools/playtest.sh --skip-intro` (4 minutes) starts after the first night. The full logs are kept in the folder it prints.
- Checked by breaking the game on purpose: a bag that isn't loaded and a script error in `loot_bag.gd` were both caught.
- Does not see: pictures, sound, framerate, freezes that need real drawing, real key presses (headless can't catch the mouse), each jump of the
  climb (`climb_course_test.gd`), the other 15 gates, bosses, Lily's own start. The bot is healed in the fight and hops the tour's long stretches.
- In `--script` tests a lambda can't assign to a local outside it (it gets a copy): fill an array instead.

## What the town costs to draw (Dec 24, thread "Make the town run much faster")
- The limit on the PC is the processor: every draw call costs it, triangles hardly. Counted across town with its people (opengl3, shadows included): across the square 4,257 to 2,330, from the homestead 3,742 to 2,180, west 2,091 to 1,161, plaza looking south 3,101 to 2,027. Triangles up to 10 % fewer. Not timed on a real card yet.
- **A house is about four draws, not twenty.** `TownMats.JOINED`: every plain material of a house shares `town_surfaces.gdshader`; each corner says in COLOR.a which row of a table
  texture (`_make_table`) holds its look. A new town material without a shader of its own joins by itself. The table is linear, but for OpenGL, which leaves colours as they are.
- **Houses share corners and have coarser versions** (`_thin_far_houses`, `FarVersions.of`): the stored town 409 to 201 MB. Loose triangles pushed into an ArrayMesh have neither.
- **A tree past its near range is one draw** (`PlantMesh.whole`, `plant_whole.gdshader`), bark and leaves in one mesh. The ground is 18 pieces of 3 x 3 squares (`town_ground.gd JOINED`).
- **From 10 m on one mesh throws a person's shadow, from 31 m on one more is all there is to see** (`VrmBody._as_one`, `_far_lift`, `ONE_FROM`), in place of 15 pieces. Both are put together on a worker by `scripts/characters/far_folk.gd` from `models/people/far_people.res`, which holds the versions Godot itself would draw from 31, 50, 80 and 125 m. After new clothes,
  armour, hair or bodies run `tools/sculpt/bake_far_people.gd` (1 min, headless); a piece the file lacks is simply drawn by itself. Code that changes how somebody looks calls
  `VrmBody.apart()` (set_covered, hatted, gloved do); what is replaced meanwhile is on no layer, `visible` stays its owner's.
  - Their drawing programs: `FarFolk.get_ready()` hangs a hidden triangle of each kind in the tree with the first person of the game, and nobody changes over
    before the pipeline queue has got past those (`may_be_seen`). Before, the shadow (10 m) started the one clock that the seen mesh (31 m) went by too, so
    the first of those was shown in the frame it asked for its programs: 1,955 ms on the PC just after the curtain (Dec 25). A new kind of far mesh needs a sample there too.
- The seen one has two surfaces: the clothes in the real `finery.gdshader` with all their corner data (colours painted into the corners looked wrong on 13 of 36 people), and skin, face and hair in `folk_far.gdshader`. The
  shadow (`folk_shade.gdshader`) holds only the pieces that throw one near by: with the armour plates in it, legs and boots lay in their own shadow. Measured on 36 people at 31 m, 1080p: only heads in pilgrim hoods
  differ (the pieces show black spots there, the one mesh doesn't) and boots, whose shadow used to vanish at 31 m.
- A house's handful of one kind of plant shares one shape (`herbs.gd _few`); quest props are joined by material.
- Tried and left out: hiding what stands behind houses (occluders) saved under 2 %. The climb has only 200 to 550 things in view: nothing to win there.

## Lights, effects and the town's ground: what they cost (Dec 24, thread "Make lights and effects cheaper")
- Processor side in town: clock, sun, lamps and particles come to about 0.2 ms a frame. No lamp but the sun throws a shadow, none is moved by a script, hidden particles don't run. Nothing to win there. The land beyond was read in code only.
- `town_ground.gdshader`, the Wallwood floor and its trails work out turf, bare earth, chips and wet banks only where they show. Same picture (1 step of 255 at most). In the cloud paving costs a twentieth of before, grass about three quarters. Not timed on a real card.
- The helpers in `turf_paint.gdshaderinc` take `dx, dy` (dFdx/dFdy of xz) from outside, because derivatives taken inside a branch go wrong at its edge. Take them at the top of `fragment()`.
- `tests/shader_cost.gd`: what each town material costs alone, about a minute. Old against new, with pictures: `tools/flat_shaders.py` first, then `--with=DIR --out=DIR`.

## Far views near the Wall (Dec 24, thread "Improve far views near the Wall")
- List of 34 with cameras: `docs/quality/far_views_wall.md`. Pictures: `tests/far_shots.gd` (Vulkan, about 11 GB in the cloud: run it alone). It stays open and takes `name:x,z,up,yaw,pitch,hour[,fov]` lines from `views.txt`.
- `terrain_pbr.gdshader`: everything here works only where `rim_beds == 0.0` (both squares, not the rim). Cliffs lean to the average rock colour round about, read from a blurred step of the biome map
  (`round_about`; the biome maps need their mipmaps, `beyond_terrain_tex.gd`). Noise on steep faces is laid on from the side (`side_on`), or it combs into lines.
- `beyond_scatter.gd`: `_wood()` gathers trees in woods and clearings, `OUTBREAKS` puts crystals and basalt along veins, stone pillars come in families and keep off trails. Raise `PLAN_VERSION` after changing any of it.
- Bog pools and frozen ponds: `_settle_pools()` moves each into the nearest hollow that holds it all the way round (`BeyondFeatures.pool_near`, up to 20 m, its own size) and drops it where there is none, so 135 stand where 315 did (277 of those spilled). `tests/pool_test.gd` checks every one (30 s); run it after changing the ground. Pictures: `beyond_gallery.gd -- --only=pool,ice`.
- Frostfang uses `stone_rime`, Hollowmere `stone_mere` (`beyond_mats.gd`), so they stand out from the snow.
- Cost: draw calls -8 to +5%, triangles -2 to +9% on the same land. The shader's own cost is not timed on a real card. Not cured: faint rows of spots on the ash mountain south of the Forge (100,1250).

## Far views in the north (Dec 24, thread "Improve far views in the north")
33 faults seen from afar, with camera, cause and status: `docs/quality/far_views_north.md`, all dealt with. What to keep to:
- **Marble in the ground comes from bending noise too far.** `noise_wide` bends 70 m, `noise_patch` 9 m (`terrain_common.gdshaderinc`). More gives whorls and rings.
- Dark countries have dark earth, beaches and trails: `earth_of`, `beach_of`, `shore_heath`, and `ROCK_ALT` = basalt in the Nightfold and on the Shore.
- Big props of the northern square stand in groups with empty land between (`IN_STANDS` in `beyond_scatter.gd`); 7 in 100 fungi are giants, for a
  skyline. Drowned trees stand only where it is under 2 m deep. Change any of this: raise `PLAN_VERSION`.
- The wave keeps its water's colour at dusk (`ember` in `unfallen.gdshader`); its spray comes in gusts (`gale` in `unfallen_spray.gdshader`): an even veil
  shows as a white stripe from the side.
- Tall cliffs of the old squares past 380 m: colour from the photo's coarse mips, form from `bed` and `gully` noise. The photo itself, enlarged, reads as camouflage.
- **A baked way keeps old ground alive.** Lower a hill and the way over it stays up as a wall. Before `bake_beyond_passes.py --mend` drop the ways
  whose heights no longer fit the new ground (compare with a dump of `generate(false)`). The tool needs `pip install scipy`.
- opengl3 cuts horizon clouds off straight and Vulkan does not: judge them in Vulkan.
- Haze and the wave's light in true colours: `NORTH=1 tools/rim/air.sh` (Vulkan, land, northern ground and wave only, no plants).

## Far views from town (Dec 24, thread "Improve far views from town")
- The 33 faults, cameras and fixes: `docs/quality/far_views_town.md`. Pictures in true colours: `tests/town_far_shots.gd` (Vulkan, about 45 s to
  start, 30 s a view, some 11 GB: nothing else beside it; `--climb` builds the cliff climb too, `--serve=DIR` takes more views).
- Ground: `town_ground.gdshader far_stones()` draws paving past the real cobbles, `turf_paint.gdshaderinc tp_afar()` the meadows past the blades.
- Wall: `wall_shape.gd` ledge tops slope over two mesh rows (`_row_step`), and past `flat_half` flutes give way to shoulders (`turn`);
  `wall_rock.gdshader` `ledge_growth`, `foot_*` (the scene's haze at its foot, set in `sync_with_scene`), `night_sink`. All off on the far side.
- Sky: `day_night_sky.gdshader` sun_size 0.0016 (0.035 was 30 degrees wide). Used beyond the Wall too.
- Land below: `vista_front.gd` VERSION 12 fans 104 degrees to each side, so its edge hides behind the plateau; islands carry woods (one draw each).
  It lies in four rings of ten pieces, each with coarser versions (`lods`, `RING_EASE`); trees and islands have them too, and the coarse land leaves out what is
  under the town. Bare-eyed view 1.01M to 0.56M triangles, telescope 4.4M to 0.4M, counted as a 4K screen at half scale draws it: `vista_zoom_shots.gd --parts`.

## Testing a big update before it goes on the PC (Dec 24, thread "Test the big PC update")
- Test the exact commit, next to the version the PC has (a second worktree), so that a failure can be called new or old.
- `tests/gates_there_and_back_test.gd`: all 16 gates out and home through the loading screen, on solid ground (45 s a gate, `--parts=4 --part=0`).
  With an empty save folder it also tests the first trip, when the land is built from nothing.
- `tests/rim_ride_test.gd`: fast rides along the rim's cliffs, then leaving while a block is being made (holes, hangs, lost worker jobs).
- `tests/way_out_test.gd -- --no-mobs --sets=places`: finds every spot one can fall into and not leave, then lets the player really try. Other sets: `castles`,
  `towns`, `sites`, `homes`, `rocks,elders`, `town` (the outpost); `--at=x,z,radius` for one place, `--map` draws it in letters. 10 to 80 s a place. Run it after
  building anything one can climb on or walk into. It found the slot beside every castle's roof stair (fixed in PR 384).
- `tests/drawn_count.gd`: draw calls and triangles as really drawn, at places of your choice, to compare two versions.
- Older saves: copy `tests/playtest.gd` into the old version, play it there (`--skip-intro` if its climb differs), then run the new version's
  `playtest.gd -- --reload` on that save folder. Saves from 750924f5 and from PR 269 came back complete in 454f0055.
- In the cloud (16 GB) run two tests at a time, one if it draws: a third gets killed for lack of memory, which looks like a test that ended itself
  (exit code 137 is also what tests that use `OS.kill` give; `dmesg | grep "Killed process"` tells them apart).
- Failing in 750924f5 too, so not new: `beyond_arch_test` (14), `arch_floor_test`, `beyond_polish_test` (script errors in the test), `forge_test` (3),
  `footsteps_test` (6 of 5000), `hidden_mounts_test` (gallop speed), `mount_sounds_test` (cragback), `crew_test` on a busy machine.
- Second round (454f0055 to 7368d704, same day). A stored town or land counts only for the version that made it: after moving to another commit make the test's save folder
  again (one `trip_memory_test`), or every test builds the town from nothing and runs into its time limit. Tests with a limit in frames or 60 s fail on a busy machine:
  repeat them alone before calling something broken. Left for later, all small: a crack in the ice wall at (-2841, -853) and gaps between the basalt pillars at
  (-3573, -3692) hold a player who slips in, and so does a 0.7 m gap behind the churchyard at (-117.5, -158).
- New but only in the test: `mount_test` "the outpost has a stable". It frees the land while its far plants are still being planned, which the
  game never does (the loading screen waits for them); the leftover jobs then slow the town down past the test's 400 frames.
- Against 750924f5 at Noah's settings, six views beyond: 0 to 56 % more draw calls, 8 % fewer to 31 % more triangles (most near Deepwood Hollow
  and in the north; first gate about level).
- 7368d704 against 454f0055, same settings: eleven views beyond 9 % fewer to 13 % more draw calls and about level in triangles, except Windhallow
  (4.0 instead of 2.0 million). Six views in town 3 to 23 % more draw calls (most in the west and on the cliff walk), 13 % fewer to 11 % more triangles.
- Third round (7368d704 to b8b036f1, the speed update, PRs 388 to 394). What it taught:
  - The land beyond goes up as you come near only when it is entered through the loading screen. A test that changes scene by itself gets the whole land at once
    and so never tests that; give it `-- --near` (the opposite of `--whole-land`).
  - Something placed by a ray before its hill stands ends up inside the hill. Wait for the place (`place.is_processing()`), as `fallen_notes.gd` does now.
  - The headless game never draws, so the map picture in `mini_charts.gd` waits for ever and `Pace.jobs` stays at 1 in town: closing takes `quit_safely`'s
    full 60 s there. Check that kind of thing in a drawn run (xvfb, `opengl3`, 320x180).
  - In the cloud's `opengl3`, anything joined into one mesh with its colour in the corners (`goods`, `metals`) comes out much darker than on Vulkan, which the
    game uses. Compare such colours with lavapipe before calling them a fault.
  - `--fixed-fps 60` lets the game run ahead of the clock, so what holds by the clock (`doors_test`: a tall man stands up again 350 ms after a low door) fails:
    repeat such a failure without it. `raid_zone_test`, `outpost_peace_test` and `quest_corner_test` need a screen (xvfb): headless never catches the mouse,
    and then the whole display on the screen stays away.

## Playing without Godot: the Windows download (Dec 23, thread "Make a downloadable Windows version")
- `export_presets.cfg` (Windows, and Linux for tests). `tools/windows/pack.sh OUT` exports and packs three zips under 500 MB, the most one shared project file may
  be (a bigger one is cut off without an error). `SET UP FIRST.bat` joins the parts on the player's PC. Finished zips: project files, `windows-build/`.
- Claude's cloud sessions may not create GitHub releases (403), so the zips are handed over in the project.
- Files that aren't Godot resources (vpack, vrm, json, bin) only get in through the preset's `include_filter`: a new kind of file needs a line there. Read them by their
  `res://` path; `ProjectSettings.globalize_path("res://...")` points nowhere in an exported game (that was the one thing to fix, in `vrm_body.gd` and `title_backdrop.gd`).
- Scripts are exported as text on purpose: the town's cache key hashes the `.gd` files.
- An exported game ignores `--script`. To drive one, export a copy of the project with an extra autoload.
- The Windows build runs in the cloud under Wine: `mkdir -p /run/user/0` first (or Wine aborts), and `WINEDLLOVERRIDES=dinput8=` (Wine's own fault, not the game's).

## Two hundred tacky things refurbished (Dec 23, thread "Refurbish 200 tacky-looking things")
The two lists (100 in the outpost, 100 beyond) are in the doc "200 tacky things to refurbish" (link in project memory).
- **Shared pieces to reuse before inventing new ones:** `scripts/outpost/town/street_art.gd` (`Street.gonfalon` woven banners,
  `string_over` lines of rags, pennants or charms, `_beast_head`, `_owl`, `_bud` carved tops), `room_art.gd` (painted friezes, curtains, counters),
  `room_pieces.gd` (four hearths), `town_character.gd` (what makes each house its own).
- **Dyes:** cloth is rust, moss, slate, oat, wine, brown (`cloth_*`; `old_cloth_*` is the same after years outside). Bright red, blue, purple and
  orange are gone from the land beyond (LOOK tables in `beyond_structures.gd`, `beyond_trail_props.gd`; DYES in `trail_pieces.gd`).
- **Rooms:** each workroom has one strong colour of its own (`room_colour.gd`: hangings with the trade's sign, painted wainscot, rugs, bunk curtains). Indoors use the
  `fresh_*` dyes, outdoors the aged `cloth_*` ones. A new kind of room gets a line in ROOMS.
- **Glow:** magic glows softly or not at all (`rune_old`, `mushroom_glow`, crystals at 0.6). Fire, candles and windows carry the light.
  The Runesmith's and the Relic Vault's stones are the exception, lit from inside (`gem_lit`, `gem_lit_violet`, `rune_lit`).
- **Speed:** `Herbs.commit` cuts plants spread over the whole town into squares (their shadows used to be drawn everywhere), a market stall's goods are their
  own mesh, gone 60 m off, rooms are gone 48 m off. The outpost weighs what it did before (within 3 %).
- **`BeyondMats` lost vertex colours** when it wrote its meshes, so every cloth beyond came out white. Fixed in `commit_paced` / `_fill`: keep passing `s.c`.
- **Ground:** trails take the colour of black sand, ash, salt and snow (`trail_blend`), the crystal land's turf is silver sage, autumn's old leaves are brown,
  stone at a border takes the dust of the ground it stands in. `BeyondScatter.PLAN_VERSION` and `TownBuilder.CACHE_VERSION` must go up when shapes change.
- **Cheap small things:** `TownMesh.sides_for(radius, sides)` caps the corners of anything thin. Do not raise it: a room holds hundreds of coins, rings and candles.
- **Castles:** each theme has its own arches, braziers, courtyard order and beasts (`beyond_castles.gd`: `_panel`, `_beast`, `_brazier`, `_banner`).
- Quick pictures: `tests/small_places_shots.gd --kinds=trail:signpost,camp --seeds=3`, `tests/chest_shots.gd`, `tests/room_shots.gd`, `tests/look.gd --scene=beyond --serve=DIR`.
- Tests that already failed before this work, still open: `beyond_arch_test` (gate seals stand in the mouth, 14), `trails_test` ("built nothing", 36: the test expects the old props).

## Fifty places in the town refurbished (Dec 24, thread "Refurbish the outpost town")

- **Places** are one script each in `scripts/outpost/town/places/`, listed in `places.gd` (script, circles kept clear of trees, worn earth, circles without grass). They draw in the world's frame with dice of their own (`J.dice(n)`). Rule: never change how often the town's shared `_rng` is asked, or everything after it moves; draw what you no longer want into a thrown-away `TownMesh` (`spare` in `town_builder.gd`).
- Added: arrival green with the climbers' tree, climb gate (`gatehouse.gd`), Lookout, cliff walk west and east, lane edges (`verges.gd`), Moonwell, duel ring, lantern road to the cave, crossings, stair garden, stone rings, ruined halls and houses (`old_rooms.gd`), hand, legs, head and throne of the old giants, four watchtowers, two camps, training, stable and bath yards, for-sale plots (`scripts/housing/plot_stories.gd`), 17 cottage gardens, churchyard of empty graves.
- Scores and what would lift each thing further: `docs/quality/refurbish_town_50.md` (all 50 at 8 or 9).
- **Lane edges**: `town_ground.gdshader` cuts the turf off at a ragged lip near the camera; `town_grass.gdshader` does the same sum so the blades stand up to it. Change both together. Graves (`churchyard.gd` `_grow`) use the ground's and the meadow's own materials (`town.ground_mat`, `town.grass_material()`).
- **Cost**: `commit_in_squares(..., fine_to)` puts materials with under 2.6 square metres in a square into a "Fine" mesh, not drawn past 75 m. Against main before: 2 to 5% more draw calls, 10 to 25% more triangles really drawn, inside the limits.
- `props_seated_test` also reports 19 things on main (Heart Tree twigs, stream lip, chimney smoke): not new. Do not save scripts while a picture run is loading: it stores the old town under the new files' key.
- **Houses remade** in `town_landmarks.gd`: mushroom house, armory, stash, windmill, map tower, stargazer, backs of the bunkhouses. **Indoors**: `rails.gd` (each owner's own stair rail), `tower_things.gd` (map tower and windmill floors), `cathedral.gd` `_altar`.
- **Look at one place in seconds**: `tests/place_studio.gd` builds only what you name: `--only=churchyard --houses=Windmill --with=cliff,ruins,stream,districts,plan,plots --grass "--view=name:x,y,z:x,y,z:fov"`; a view called `Windmill/a` is in the house's own frame. The whole town: `tests/outpost_tour.gd`.
- **Cutting into or strapping onto a hewn block** (Dec 30): `Stones.block` never has the flat faces of the size asked for, so marks set at half its depth hang in the air. Use `Kit.block_skin` and `Kit.touch` (see `lantern_road.gd` `_tally`).
- Traps: a material key that does not exist shows magenta in the studio; `TownMesh.hewn` does not take the `_cut` keys (use `Stones.block`); opengl3 pictures in the cloud show some flowers black.

- **`draw()` of a town place runs on a worker** (`places.gd`, `TownMesh.commit_in_squares_paced`): no nodes in there, they go into `finish()`. On the main thread rings, old giants, old rooms and gardens held the loading picture 0.8 to 1 s each at the first start after an update. Longest stop there now: 0.27 s (letters cut into signs, the cliff wall's gate).
- What it costs to draw (Dec 24, 1080 lines, shadows included): the plaza about 9 million triangles in 2,600 draws, the new land's places 1 to 2.7 million, Windhallow from outside 4.1. The town is the dearest place in the game: count it (`tests/drawn_count.gd --scene=outpost`) before adding to it.

## Fifty places in the new land refurbished (Dec 24, thread "Refurbish the new land's places")

- Castle Windhallow (20 things), the great rocks (12) and 18 hand-made places outside the two old squares. Critic's scores: `docs/quality/refurbish_dec24_scores.md` once that branch is in; the sheets are in the project files, `critic/dec24/places/`.
- **Places**: `scripts/beyond/places/<key>.gd` on `stead.gd`, spots in `beyond_places.gd`. `draw()` runs on a worker with the kit `k` (`far_kit.gd`, `place_kit.gd`), `dress()` on the main thread. `k._g(x, z)` is the ground in the place's own space: **anything with a flat floor must be built down to the lowest ground round it** (inn, well), or a corner hangs in the air on a dune. Look from three sides: `at=name:x,z,dist,20|140|260,up`.
- **Everything must be reachable on foot**: `tests/places_test.gd` walks to every spot and chest, also chests one wins there (`--only=key --trace` says how near one gets).
- **Blown sand** is `k.drift(..., "dune_drift")`: `art/shaders/sand_drift.gdshader` does the same sum as the red part of `rim_regions.gdshaderinc` (change both together) and takes the ground's slope at its rim. Long and low with thin ends; round heaps look like separate things.
- **Great rocks**: `tools/sculpt/regions.py`. Basalt (`colonnade`) and black glass are exact flat-faced meshes, not sculpted fields; in the glass, vertex colour means how thin it is. The crag (`nunatak`) is a height map worn by water (`worn()`), like the ranges. Ice cracks are straight lines in `region_ice.gdshader`.
- **Solid rocks** (Dec 24): the collision of the great rocks used to be thinned out face by face, and in flat-faced rocks whole faces vanished: 94 % of the basalt pillars, two thirds of the ice walls and sea gates were open, so one walked in and fell inside. `bake_monuments.gd` joins the corners first; `colonnade_solid` in `regions.py` gives the pillars their collision as plain prisms. After cutting a rock again run `tests/solid_rocks_test.gd` (it also takes names: `-- wonder_ship`) and `tests/way_out_test.gd -- --no-mobs --sets=rocks` (98 rocks, `--parts=8`, two at a time, 20 min). Only the shapes again: `bake_monuments.gd -- --shapes rim_dyke:7300`. All 98 passed Dec 25. The `buttress` at 2330, 742 must stay: its pillars are the only way out of the gully below it; the notch it kept at every turn holds a block (`WEDGED`). What trapped: slots between a rock and the hill behind it (`ice_wall`, `buttress`: stand them clear of it, or right in it), pools walled in by the pillars (`colonnade` at the shore), and pillars shorter than all round them (`drained()` in `regions.py` raises those). A new spot for a rock is quickest found by moving its collision about in one run of the test, as loading takes four minutes and a look twenty seconds. The older sculpts (`wonder_*`, `place_*`, `far_*`) still have their old collisions, some with the same holes; nobody has been found stuck in one.
- **Windhallow**: `windhallow.gd`, `windhallow_rooms.gd`; after changing walls, floors or stairs bake `tests/bake_castle_ways.gd -- --no-mobs` and commit the result.
- **The gap between a keep and its roof stair** (`_roof_stair`, all castles, x 20 to 24.2) is a way through: the arch under the stair's landing is the only way out for whoever steps off the stair on that side. `tests/way_out_test.gd -- --no-mobs --sets=castles` tries every spot (4 min, or `--parts=2` twice at once).
- `tests/look.gd`: `--eye=name:Landmark:x,y,z:x,y,z` looks from point to point in a landmark's own space (empty name: the world's); the weather is held still unless `--weather=1`. In `--serve` each view stands on its own line with ` | hour`.
- Shore boulders and shelves keep off hand-made places (`rim_shores.gd`, `rim_strewn.gd`).

## The game must never wait for itself (Dec 23, thread "Stop the game randomly freezing")
- What hung for good on "Continue" (seen on Noah's PC at 5 % processor use, repeated in the cloud 6 times out of 6): the stored town was read with
  330 `load_threaded_request()` at once. Those queue in the workers' SLOW lane (30 % of the threads, 3 on Noah's PC). Some parts stop there until the
  main thread draws or ends its frame, and Godot prepares graphics pipelines in the same lane. Something new comes into view: the main thread waits
  for its pipeline, the pipeline for a place in the lane, the lane for the main thread.
- Now `TownBuilder.StoredParts` reads them one after another on up to 3 threads of its own. For a few hours on Dec 23 those were worker jobs
  (`Pace.on_worker`), which was wrong too: see the next point.
- Worker jobs that load, side by side, files which share other files (materials) are not safe in Godot 4.8. It writes the job down as the loader of the
  shared file, and another thread letting go of that file makes the pool forget the job: `is_task_completed()` says "Invalid Task ID" and false for ever
  (seen in 5 of 10 loads on the PC). Now and then two such jobs wait for each other for good. `Pace.on_worker` no longer asks the pool, the job says
  itself that it is done; but use a `Thread` for such loads. `tests/lost_job_test.gd` (`-- --pool` shows both faults, `-- --threads` neither).
- Rules for new code: never queue many scenes with `load_threaded_request()` at once (one or two in flight are fine, sounds are fine). On the main
  thread never stand still for a job (`wait_for_task_completion()`, a plain `load()` of a file a worker is reading) that may still need the renderer
  or the end of a frame: poll it frame by frame, as `Pace.on_worker` does. `load_threaded_get()` is safe, it keeps answering the renderer.
- Never give a group job every worker (`add_group_task(..., -1, true)`): Godot sorts out what is in view on the workers too, so the picture stands
  still until the job is done. Pass `Pace.crew()` instead (all but two behind the curtain, a third in play). `tests/crew_test.gd`: 1016 ms against 20.
- A builder that waits for ever also keeps everything it holds: before PR 261 every trip beyond and back kept 1 to 2 GB. `tests/trip_memory_test.gd`
  (headless; `--trips= --stay= --how=walk|travel|death`) fails above 30 MB a trip; main is at about 1 MB.
- Headless never shows this. Test with real drawing: `tests/town_read_test.gd` (Vulkan or D3D12, 30 s; `-- --old` hangs).
- Closing the game: a worker job of ours that is still in a `load()` when the game closes crashes it (the next loading picture did, every time the
  game was closed right after a loading screen). Ask the engine with `load_threaded_request()` and look once a frame, it clears up its own loads.
- Windows draws with Vulkan instead of Direct3D 12 (`rendering_device/driver.windows`): Godot 4.8 keeps the graphics pipelines it has made on disk
  only with Vulkan. On Noah's PC, second starts: town 9.4 ms of graphics work against 12.3, 1.2 to 2.2 GB less video memory. First starts, one run
  each: 7.5 s of stops in play against 12.7; one frame of 21 s on the first trip beyond did not come back in a second run. Under a renamed exe D3D12
  starts from nothing again (frames of 42 and 30 s), Vulkan doesn't. Video memory stays level over trips on both. The pictures match. To go back,
  set it to "d3d12", or add `--rendering-driver d3d12` for one start. Not measured: input lag, other graphics cards.
- Godot 4.8 only gets new surfaces ready (pipelines) while something 3D is drawn, and does ALL of them again when a feature is drawn for the first
  time (ambient occlusion, FSR 2, a reflection probe). The loading screen turns 3D off, so everything fell on the first town frame: 2 to 3 s on every
  start, 14 s and more on the first. `scripts/ui/loading/load_peek.gd` draws a hidden 3D picture (72 pixels after scaling: FSR 2 fails below 64) ten times a second during the load, so pieces get ready as
  they go up. `tests/peek_test.gd` (needs real drawing; `-- --old` shows the stop): longest frame 11 s to 0.5 s in the cloud. Full game on the PC:
  `tools/perf_pc/run_peek.sh`. A test that sets `disable_3d` while it builds a place sees the same stop at its first picture: not a fault of that view.
- Shopkeepers are built out of sight, a piece a frame, when the player comes near (`OutpostMerchants._put_up`): at once they held the picture for 60 to
  430 ms at 21 of 24 shops. `tests/merchant_cost.gd` walks up to all of them (headless, 2 min, limit 60 ms). Until `visible` they are not in "merchants".
- `tests/stop_hunt.gd` plays by itself (town, menus, rides beyond, fights, death, home) and names every frame over 100 ms and what was
  drawn for the first time.

## The mount shop: a stage for each animal, feet, hair (Jan 2)

- `mount_shop.gd` is the page, `mount_stage.gd` the view behind it: painting (`art/mounts/<id>.webp`, made with SDXL, openrail++), a ledge of that country
  (`models/mounts/ledge.res`, `tools/bake_mount_ledge.gd`), light and air from the table `SETS`. Drawn at 1.5 times the screen with 4x MSAA, only while open.
  Paintings and bodies are read on loader threads; the last mount stays until the next is in. Winged ones hold their wings half open (`poses.wide`).
- **Feet**: `Beast.toe()` in `tools/sculpt/beast.py`: knuckles, pad, a fold of skin and the claw out of it, cut finer than the body (`patch`). `talon()` for
  hands and birds. Mounts (`rich`) get more of everything. All creatures with claws use it.
- **Hair**: a lock with kind HAIR is a broad strip that `steed_hair.gdshader` cuts into single hairs (UV: root to tip, count + number; UV2.x across).
  In the shader take widths from the plain coordinates: `fwidth` of a value that jumps from hair to hair draws dotted outlines.
- Other new surfaces in `mob_hide.gdshader`: plate, wet eye (`wet_eye()`), feather. Wing veins: `veins` in `toon_cloth.gdshader` (set by the sculpt's meta).
- Coats: `look.tint` and `look.sheen` in `mount_catalog.gd`. Paint under 0.002 stays pitch black (pupils): do not tint dark coats down, give them a `sheen`.
- After a new body: `tests/mob_parts.gd -- --bake`, `tests/mob_distance.gd -- --bake` (with `--fixed-fps 60`), `tools/bake_tack.gd` if the back changed.
  `bake_tack.gd` writes everything in seconds and then may hang on quitting: run it under `timeout 60`.
- **Second pass (Jan 2)**: heads are cut again in finer clay (`s.faces`, `Sculpt.cut_face`; `Steed.fine_face`, `Quad.go` does it for every mount). `feline()` and
  `cat_face()` are the two cats' skull and paint. `Quad.muscles()` gives the big beasts their muscles, `fore()`, `hind()` and `kirin_body()` the others; furrows
  between them are darkened by openness (`go()`, `Steed.finish()`; less on the ram, whose wool showed black pits).
- **Saddles**: kinds LEATHER and CLOTH in `mob_hide.gdshader`. Steeds: `Steed.tack()` (rolled edge, `stitch()`, buckles). The six beasts: `bake_tack.gd` paints its
  meshes for the same shader (`_coat`, STUFF), colours from `MountRig._saddlery()`. Dark dyes need `sheen` with alpha about 1 or they come up grey.
- **Hair**: `Steed.lock()` splits each lock in two thin ones; the shader cuts every strip to a point. Clamp UV at the strip's rim or its outline shows as a box.
  Most triangles: Swiftfang, 60,000 body and 135,000 hair (fewer locks further off, `_fewer_locks`). Not timed on a real graphics card.
- **A grown body (Jan 2, trial on the Starfire Kirin)**: its skin, head, antlers and ears come from a painted picture through TripoSG (MIT), put on our joints by
  `tools/sculpt/grown.py`; recipe and traps in `tools/sculpt/grow/README.md`, about an hour and a half of computing for one animal. Everything after the skin (paint, hair, tack, gait)
  is as before. `sleek` in `mob_hide.gdshader` is its short satin coat. Two blind critics: 5.6 against 4.6, then 5.5 against 4.1 for the sculpted one. Hair is now the weakest part.
  Pictures: `tests/mount_shop_shots.gd -- drake,pony whole,head,face,profile,feet,saddle,back,side`, `tests/feet_shots.gd`. Critics, second pass: 5.5, 5.5, 5.5 (scenes 7.5,
  faces 4.5 to 5, drake 7, lowest tide ray 4, wolf, stag and manticore 4.5). Still missing for a 9: heads of stag, tide ray and manticore, soft layered fur, courser's and wolf's necks.

## Hidden mounts (Dec 23, thread "Add hidden mounts to defeat and ride")

Four animals asleep far from any trail. Find one, wake it, beat it; it lies down instead of dying, and E makes it your mount: the same body, now with a saddle.

| id | Animal | Lair (xz) | As a mount |
|---|---|---|---|
| `aldervane` | autumn dragon | The Ember Hollow, Everfall (284, -3164) | flies, the fastest |
| `azkar` | manticore | The Red Den, Sunscar Badlands far north-east (1792, -4022) | flies |
| `hoarking` | winter stag | The Court of First Snow, mountain top (492, -2176) | sure-footed, high jumps |
| `umbrel` | night cat | The Unlit Ring, Nightfold (-678, -3710) | runs up walls, fastest on the ground |

- One id everywhere: `MobCatalog` (`"yields": true`), `boss_fight_moves.gd` FIGHTS, `MountCatalog`, `HiddenMounts.LAIRS`. `scripts/mounts/hidden_mounts.gd` explains who does what; the lair itself is `scripts/mounts/lairs/hidden_lair.gd`.
- Bodies: `tools/sculpt/beasts_mount.py` -> `models/mobs/<id>.res`; saddles: `tools/bake_tack.gd` (FIT table) -> `models/mounts/tack_<id>.res`. Bake the tack again after reshaping a back.
- Riding: `MountRig` kind `"beast"` hosts the monster's own `MobRig` (`mount_beast.gd`). Its saddle, not its middle, stands over the mount's origin; `rig.middle` says where the middle is.
- Sleeping and yielding: `MobPoses.lie/lie_goal/asleep`, `Mob._rest_or_wake`, `_give_in`, `lie_beaten`. It wakes at about half its "aggro" distance.
- Found, beaten and owned are kept in the save; a beaten one waits in its lair until you take it. The best treasure map fragments can mark a lair ("Something asleep").
- Tests: `tests/hidden_mounts_test.gd` (sleep to saddle in the real land, about 100 s; `--only=azkar,umbrel`), `tests/hidden_mount_shots.gd` (bodies), `tests/mount_shots.gd` (with a rider), `tests/place_shots.gd -- --place=azkar` (a lair alone).
- Cost: 34-45k triangles and 3-4 draws each. Nothing here was timed on a real graphics card.

## Fighting made real (Dec 23, thread "Make fighting feel exciting and real")
- **Hands hold things.** The base bodies always had finger bones; `HandGrip` (`scripts/characters/anim/hand_grip.gd`, made by
  `VrmBody`) bends them round whatever is held, from the haft's thickness (`scripts/items/weapons/grip_table.gd`, written by
  `tests/grip_table.gd`: run it after adding or reshaping weapons). `hold(side, radius)`: radius, 0 = fist, -1 = relaxed.
- **Weapon in the palm:** `Equipment._place_weapon` seats the haft in the palm, edge toward the knuckles (`HAFT`,
  `HAFT_POINT`, `STOCK_LINE`). The weapon never turns inside the fist: `Equipment` only says how it should point
  (`resting_basis`, `carry_weight`, `aim_weight`), `PoseDriver._place_hand` brings hand, wrist and elbow there with
  human limits (`WRIST_BEND`, `WRIST_TURN`). Second hand: `_second_hand` at the weapon's `OffGrip`.
- **Carrying:** great weapons on the shoulder, poles upright, blades low, crossbow in both hands (`_carry_basis`, `CARRY_AT`).
- **Gloves** are painted on the real fingers (`VrmBody.gloved`, UV2 of the body skin, `glove` / `finger_plates` in
  vrm_toon.gdshaderinc). The `*_hands_*.res` meshes keep only cuffs and hand plates plus metas "glove"/"plates":
  `tools/sculpt/trim_gloves.gd`, run by `bake_people.sh`. A new base body file needs the standard VRM finger bones, nothing else.
- **Swings are paths, not poses.** `scripts/characters/anim/swings.gd` holds every blow: `CUTS` (a plane: 0 = level from the right,
  90 = down, 180 = level from the left, -90 = up; fist angle from/to, body turn, step, hop, spin) and `LINES` (thrusts, punches).
  `CombatMoves._s()` puts them in the move tables; `PoseDriver.swing()` plays them ("blows" section: planted feet that step, hips that
  sink, elbows and wrists searched for the wanted blade). A blow HURTS at `contact`, when the blade arrives (`Combatant._land_blow`), not
  when it sets off; `time_to_strike()` counts to that moment. `Swings.push_of()` = the way a blow shoves.
- `Combatant.on_weapon_swap()`: pulls the new weapon from the hip or over the shoulder.
- **Blows land** (`scripts/combat/impact.gd`): `Combatant._hit` marks each blow with `info.at`, `info.push` (the way the blade was going) and
  `info.met` (flesh, stone, ice, crystal, wood, bone, slime, plate, spirit). `CombatFX.on_hit` throws blood, splinters or sparks along `push`,
  `PoseDriver` and `MobRig.shove` throw the body that way, `PoseDriver.meet()` lets the weapon bite or bounce off a guard,
  `PlayerCombatInput._punch_camera` moves the camera with it (setting "Camera shake on hits"). New monster kinds: check `Impact._made_of`.
- `Combatant._room()`: lunges stop at the weapon's best distance, and a fighter chest to chest takes a step back while winding up. Best is `fighting_distance()`:
  a body and most of the weapon.
- **Monsters keep their distance too** (`mob.gd`: `_ahead`, `_stand_range`, `_blow_step`, `_shoulder_out`). `MobReach.AHEAD` holds how far ahead
  of its middle each body reaches, at rest and in each blow. **After a new monster, blow, body or size run**
  `tests/mob_distance.gd --bake` (25 s, headless), then the same without `--bake` (2 min): it prints which blows end inside the other's body.
  Measured before: 32 of 73, now 15 of 88 (left: bosses, mostly Sandmaw and Rimecoil when they surface close by, a few boss swords, which swing through).
  They draw back in the wind-up, stop where the teeth meet the skin, and push out whoever stands inside their head.
- `Combat.gap_to()` / `Mob.nearest_part()`: distance to the nearest part, so the head of a long monster can be hit.
- The blade's trail covers only its outer third and lasts 0.09 s: wider, it hid the pose at the hit.
- **Sounds in layers:** `CombatSounds.met_event` (what was hit) over `hit_event`; `swing_great`, `swing_thrust`, `stomp`, `breath()`. Built by
  `tools/sfx/impacts.py`. Nobody has listened to them yet: only levels and pitch were measured.
- **Film a fight:** `tests/fight_film.gd --mode=film --items=arming_sword+heater_shield:iron_maul --secs=6` (the other side may be a monster id),
  its sound with `tools/sfx/film_sound.py`, then ffmpeg.
- Quick pictures (30 s): `tests/fight_film.gd --mode=grips --items=... --poses=guard,rest,block,draw_bow` and `--mode=moves`.

## Upper floors and whose house it is (Dec 23, thread "Build real upper floors in outpost")
Noah: buildings of two or three stories must have those stories inside, all of it walkable, and owners get upset in private rooms, above all at night.
- **Stairs:** `town/town_stairs.gd` `plan()` gives one flight per upper floor: straight (inn, tavern, armoury), corner (three steps, a landing, then
  along the back wall; stands in the corner away from the chimney) or spiral (round towers, needs `w` of 6.4 or more: a body is 0.8 wide).
  Every building with `floors` > 1 gets them; spec `"stairs": false` leaves the upper floors shut. `path()` is the way up, for tests and people.
- **Rooms:** `town/upper_rooms.gd`, one `_up_<trade_look>()` per household, things in `upper_things.gd`. Place with `wall()`, `middle()`, `corner()`,
  `picture()`: they keep off windows, stairs and landings. All in `TownBuilding.upper` ("MeshUpper", drawn within 20 m; goods 12 m).
  Every room has something of its own in the middle (`centre()`, `tea()`), some a curtained bed (`bed(..., {"curtains": cloth})`) or a `screen()`.
  The inn's landings: `inn_landing()`.
  Homes with a stair have a kitchen below (`parlour()`), the bed is upstairs. Dormers and the solid corner turrets are outside only: no rooms.
- **Owners:** `scripts/outpost/householders.gd` (rules, patience, body, walking) and `householders_lines.gd` (names, looks, every line). By day a greeting,
  upstairs they ask twice and then show you out; from 22 to 6 they wake, come down, show you out and the door is bolted to the player
  until 6 (`TownDoor.bar()`). Shops: only private rooms; the night bell still works. They read the building node's meta `house`.
- **Checks:** `tests/stairs_walk_test.gd` (every stair up and down, every floor reachable, 20 s; `--map` prints a floor),
  `tests/householders_test.gd` (all 21 households, takes names), `tests/upper_floors_shots.gd` (pictures and cost of every floor).

## Dialogue checked against the world (Dec 23, thread "Check dialogue against the world's changes")
Every spoken line, quest, hint and tip was read against the game as it is. What the words must agree with now:
- **Gates:** sixteen doors in one cave behind the crack in the Wall; only Glasswind Steppe's, the first, is open at first. Never "any shaft".
  `SideQuests.hint()` adds "still sealed, go in by X" by itself, and the outpost marker leads to the nearest open gate.
- **Death:** you wake in the Moonwell, not at the Shrine. **Church:** the Cathedral. **No tailor** in the outpost. **Emberforge:** east side.
- **Places:** Ashen Reach and Deepwood (never "Ember Wastes", "Thornwood"). Highcrag Pass lies under the northern mountains, the land goes on past them.
- **Names:** the lost crossers are Tamsa, Callum and Wick (Callum was "Jory", like Old Jory). The stablemaster is Bess Hale (was Maren).
- **Kindled:** people look like people, so nobody says you look like a river. Lily is of the Crown of Thorn (`MainQuest.class_id`); running stories keep theirs.
- **Quarrels end:** scenes take `need.rivals` (only while those two are at odds) and `need.before` (only until that quest is done).
- After changing a line: dump, render and pack as under "Voices", or nobody says it. In the cloud `HF_HUB_DISABLE_XET=1` gets the
  Qwen model, and `sig_bak_ovr.onnx` comes in the pip package `speechmos`.

## Carved stone everywhere (Dec 22, thread "Redo all stone as carved stone")

Noah disliked the flat polygon paving ("fake cobblestone") and the painted hatch lines on stone. Never bring either back:
no voronoi/polygon stones up close, no strokes drawn on a stone's face.

- **The stones are sculpted**, not drawn in the shader: `python3 tools/sculpt/stonework.py [wall face pave cobble]`
  writes `art/textures/stone/<name>_relief.png` (normal x, normal y, height, openness) and `<name>_paint.png`
  (stone id, ridge/hollow, stain, joint). They tile. Needs numpy, scipy and pillow. Reimport afterwards.
- **`town_surface.gdshader`** lays them: MASONRY takes `wall`, FLAGSTONE `pave`, COBBLES `cobble`, BLOCK (one single stone)
  `face`. `TownMats.carve()` hands out the sheets and `TownMats.PAVED` the sizes; colours still come from the key.
  So a new stone key needs nothing more. Use a `_cut` key (BeyondMats) for a single block, never a wall key.
- **The same face sheet** is in `masonry.gdshader` (`town/masonry.gd`, `stone()`), `cobbles.gdshader` (street stones), `castle_ornament.gdshader`
  (`stone` on: trim, frieze, tracery) and `court_stones.gdshader`.
- **Real stones** lie only on the terrace tops near you (`TownTerraces._paving`); far off it is the sheet.
- **Look at it:** `tests/stone_shots.gd` (every key in a row, about 30 s), then `tests/look.gd` for the real place.
- Beyond 32 m `town_ground.gdshader` still paints the streets' far pattern; it is too small to make out there.

## Signs, worn and readable from afar (Dec 22, `scripts/polish/carving.gd`)
- Noah: "the sign wood looks perfect and unworn while the letters are impossible to read ... worn, the letters look
  carved, but be super visible from far away." So: wear goes on the WOOD, never on the letters. No flaked gilding again.
- `Carving.slab()` cuts every board (shops, stalls, posts, towns): chewed edges, a corner gone, split ends. The damage
  stays outside `Carving.room_on()`. Stains, scuffs and lichen are the `slab` part of `town_surface.gdshader`. The wood is
  dark on purpose, so the pale letters stand out.
- Letters are real cuts with sloping sides and a solid pale bottom (`LOOKS.wood`); by day they shine a little themselves
  (`glow`), less at night (`night_amount`), so shade does not swallow them.
- Three versions by distance: the real cut; one flat piece (a single draw); then only the NAME, larger and heavier.
  A line without a capital first letter is small print ("bows & crossbows") and is left out of the last one.
- Shop boards are 1.8 x 1.1 m (`TownBuilding.SIGN`). After changing letters run `tools/towns/extras.gd` (the towns' are ready cut).
- Pictures: `tests/sign_gallery.gd` (20 s: every kind, close to 60 m, day, dusk, night); in place: `outpost_tour.gd`, `sign <n> [distance] [turn]`.
- Every board must hang from something (Noah, Dec 23, on the Bunkhouse: "that board is not attached haha"). Look at a new
  sign from the side: `sign <n> 3 62`. The Bunkhouses' beam lies on the two porch posts beside the door: `_sign_post()` carries
  the posts of `TownCharacter._bunk_laundry` / `_bunk_sod` on up to it, so move them together (x 1.9 / 1.7, z hd + 1.75 / 1.8).
  A round tower's sign arm runs back into its wall. In the three towns `TownBody._sign()` adds the iron clasps.

## The Cathedral (Dec 22, was the Chapel)
- `scripts/outpost/town/cathedral.gd` (kind `cathedral`): `shell()` outside, `inside()` within. The spec's name is still
  `Chapel`, so quests, people and saves find it. People call it "the Cathedral" (the Chapel of Names is Candlewake's own).
- `great_rooms.gd` keeps the small chapel for the Unfallen's hall. Windows of both: `stained.gdshaderinc` `st_size()`
  (a window's number gives its size; + 100 is the same glass from the street, lit at night).
- Its sign is a sun; the map's name comes from a nameless node with `Carving.place`.
- `old` in a building's spec = its size before it grew. `TownBuilder._outgrow` lets the planting dice see the old plot, so
  the other trees in town stay put; what would stand inside the new walls goes to a spare mesh.
- Cost: 278k triangles, 75 draws, 5 lights close by; 58k and 18 draws at 200 m.
- The four statues are `_saint()` (hood, face, hands; sword or lantern); pillars are four jointed drums each (`_drum`).
- It looked washed out towards the afternoon sun (Noah, Dec 30): the town's haze (`env_outpost_day.tres`) held too much sun. Now density 0.0013
  (was 0.0021), sun in it 0.12 (was 0.45); the Wall's foot follows by itself. Pictures: `tests/cathedral_shots.gd` (Vulkan, one building, 90 s).
- Stone keys: `minster_*` in `town_mats.gd`. `TownMesh.hewn` adds `_cut` itself: give it the plain key.

## The town drawn cheaper; fires redrawn (Dec 22)
- Weigh the town with `tests/town_weight.gd`: triangles, draws and sun-shadow cost per owner from six street corners.
- Anything spread over the whole town or wood must be cut into squares, or all of it is drawn and casts a shadow from
  everywhere: `TownMesh.commit_in_squares()` (lamps, districts, stream), `WallwoodBuilder._flush()` (stones, logs, fungus).
- The deep cave rock (`CaveModel.DEEP_Z`) is hidden while the camera is south of z -150.
- Low plants (`Herbs`) cast a shadow only within ~22 m, through a shadows-only twin; the town's ground casts none.
- Fires: one shader (`art/shaders/flame.gdshader`) for all; `TownProps.fire_bowl()` is the standing bowl and sets each foot
  on the ground. Pictures: `tests/fire_shots.gd`.
- Ruins and terrace walls: `TownMesh.part_stones()` before, `commit_stones()` after. Beyond 80 m, and for the shadow, the
  stones are plain blocks (`Stones.shape(plain = true)`).
- The outpost map takes its names from the carved signs: first line the name, other lines the trade (`map_tab.gd`, `TRADES`).
  `tests/outpost_map_test.gd` checks every titled building is there; `tests/smith_test.gd` that every keeper stands at the
  counter at noon on day 7 and Holt trades.
- Needle & Hem (`Tailor`) is out of town at Noah's wish: `TownBuilder.GONE`. Its plot still counts while the town is planned,
  so nothing else moved, and `_plant_plot()` makes it a small garden (`LanternGarden`). Seraphine's mornings and Thessaly's
  afternoons are there now. Nobody ever sold anything in the shop. Take the name out of `GONE` to bring the house back
  (and 39 -> 40 in `budget_check.gd` and `town_cost.gd`). The town has 39 buildings.

## The Unfallen (Dec 22, the colossal wonder seen from afar)

**Made cheaper (Dec 22 evening).** Draws at noon in the cloud: hall 3,051 -> about 1,200 (3.96M -> 2.04M triangles), road
2,610 -> 2,329, door 2,705 -> 2,319; longest frame while it is built 902 ms -> 118 ms. How: `_open_hall` draws the hall only
where `_looks_in` says one can look into it; `_shut_out` leaves out the land and the wave's outside where `_sealed` says no
mouth of the road is in sight (keep the sun: the grass needs its light, so only its shadow casters are cut to the walls);
the noon lamp casts only from INSIDE_LAYER, and `_let_cast` puts the player on it. `unfallen_test` `_sights` checks with
thousands of lines that nothing left out can be seen: run it after moving a wall, the road or a house.
Files are read one after the other with `_loaded`: all at once they fill every core and the frame waits.

**One shadow for a whole house.** `TownMesh.one_shadow = true` (or `TownMesh.cast_as_one(mesh_instance, surfaces)`) makes a
building cast from one merged shape, a child called "Shadow", instead of once per material. Used by town buildings, the town's
plaza, market, districts and nature meshes, castles, sites, small places and secret places: 33 to 40% fewer draws at a castle,
pictures the same. Whoever changes such a mesh's layers or visibility range has to do the same to "Shadow", and must
not turn its cast_shadow off (it would be drawn): hide or free it.
In the outpost "Shadow" also has coarser versions for the distance (`_thin_far_shadows` in town_builder.gd, once, before the
cache is written), and so have the garden plants (`herbs.gd`), both through `scripts/essentials/far_versions.gd`: a mesh put
together in code has none by itself and is drawn whole however far off. Fifth to a quarter of the town's triangles, pictures
the same (Dec 24). Plants keep at least a third of their triangles: with fewer, ivy and flower beds turned thin from 36 m.
Trap: Godot's triangle counter counts a MultiMesh whose mesh has coarser versions as ONE plant, so its numbers fall far more
than what is drawn. Compare those by hand, or compare pictures and leave them out of the count.

The flood of light from the broken Beacon ran north and came back as a wave. One heartbeat before it broke, 300 years ago, it stopped. It stands 1.3 km tall over the Hushback Mountains, seen from 84% of the old land and 95% of the new. Inside it is still that afternoon. Code: `scripts/beyond/unfallen/`, shapes and pictures: `tools/unfallen/README.md`.
- `unfallen.gd` puts it at (-180, 0, -2070) (`Unfallen.AT`; everything else is local to that, y = world height). The far version is two meshes, one shader (`art/shaders/unfallen.gdshader`), about 250k triangles with LODs, and casts no shadow. Within 900 m `build_near()` adds the inside in slices.
- Shape: a long shoulder rises to a crest that curls to the south-east, so it reads as a wave from the south. After reshaping run `wave.py`, `inside.py`, `place.py` (moves the crest house, the ride and the landing onto the new shape), then `pack.gd`; see `tools/unfallen/README.md`.
- `unfallen_runners.gd`: the nearest who ran as real bodies half out of the walls (casts: `tools/unfallen/runners.gd`); they and the shadows step 0.72 m south with every slip. The street's underside is `_torn`/`_skin`/`_hanging` with `art/shaders/unfallen_soil.gdshader`. Spray and white lip: `unfallen_spray.gdshader`.
- Ground: `BeyondWorldGen._wave_road`, `_summer_under_the_wave`, `BeyondPlaces.WAVE_*`. The road through it is the Middle Door.
- `unfallen_hall.gd`: the road between the shadows of those who ran, the hall, the street wound three turns up to a stone palm. `unfallen_crest.gd`: the ride up the light, the house and the table on the crest, the drops on the south side. `unfallen_finds.gd`: what was read or found (`SaveGame.extra.unfallen`).
- It changes: sun through the lip by day, red at sunset, its own light at night, wet in rain. At 19:00 it slips a hand's width (sound, pulse, slight shake that follows the camera shake setting) and the shadows inside come nearer.
- Inside, the camera has its own air (`_keep_that_day`), no weather comes in (`Unfallen.covers`), and things are lit by the hall's lights only (layers INSIDE_LAYER, SHELL_LAYER).
- Nobody falls fast near it: stepping off the crest is a slow way down.
- Tests: `tests/unfallen_test.gd` (30 s, headless: walks road, street, palm, ride, crest, fall, checks chests). Pictures: `tests/unfallen_shots.gd` (without the land, under a minute), `tests/look.gd --view=door:-176,-1905,1.8,2,12` (in the land).
- Night, dusk and storms (Dec 30): `unfallen_air.gdshaderinc` is the air before wave and spray. After dark and in a storm it goes to the colour of the sky behind (`_sky_at` in `unfallen.gd` repeats `day_night_sky.gdshader` in short: change both together), so the foot melts away; rain veils it. Its own glow sits in threads and swells (`pool`), never evenly. Judge it with `tests/unfallen_far_shots.gd` in Vulkan (20 s); opengl3 turns its dark colours black.

## Characters, creatures and items checked (Dec 22, thread "Check every character, creature and item")

State of each: `docs/quality/characters_items.md`.
- **Dark things**: the game's AgX curve turns anything under about 5 % light into flat black.
  `art/shaders/include/dark_floor.gdshaderinc` (`dark_floor(c, lowest)`) keeps dark hide, cloth and
  cloaks just above that. Monsters go through `ArtStyle.creature()` / `creature_cloth()`.
- **Weapons on the body** (`equipment.gd`): hip blades use `hip_carry()` and a scabbard
  (`weapons/scabbards.gd`, baked as `*_scabbard.res` by `tests/weapons_bake.gd`); axes, hammers and maces lie
  flat on the back. Over a gown (`CharacterLook.full_skirt()`) the blade lies on the skirt and the cloth isn't pressed in.
- **Names over heads**: `NameTags` (full to 7 m, gone at 10 m, nearer one wins). `NameTags.unused()` hands out names not in use.
- **Loot models**: `loot_kit`, `loot_creatures`, `loot_natural`, `loot_smith`, listed in `loot_models.gd`. The 15 ingredients Lily's
  bench shows are baked by `tests/loot_bake.gd`. After a change: `loot_icons.gd`, `loot_test.gd`.
- **Plain clothes**: `folk_smith`, `folk_vest`, `folk_gown` (women), `folk_coat` in `tools/sculpt/armory.py`, worn with
  `CharacterLook.set_garb(outfit, dye)`; trousers and boots are shared (`folk_legs`, `folk_feet`). Only cloth painted in `WOOL` takes the dye
  (`finery.gdshader`). Who wears what: `Wardrobe.TRADES`, `PLAIN`, `DYES`; `keeper()` dresses a shop by its id.
- **Beards**: strands get finer toward the cheek's edge, and `beard_shade.res` darkens the skin under them. Both come from
  `tools/sculpt/men_hair.gd` (`-- beard_shade,beard_short,...`).
- **Two-sided loot skins** need the small gap `loot_kit.surf` leaves, or they speckle black.
- **Armour icons**: `tests/items_icons.gd -- only=<set>_<slot>,...` lifts dark pieces by itself.
- **Fast pictures**: `GALLIVM_PERF=no_opt` with `--rendering-driver opengl3`. `tests/look.gd` takes `--mobs=ids` and
  `--people=N`. `tests/mob_test.gd` headless needs `--fixed-fps 60`.

## Every outpost asset checked (Dec 22, thread "Check every asset in the outpost")

State of each asset: `docs/quality/outpost.md`. Boxes and bare cylinders in the
rooms, streets and ruins were rebuilt. All in `scripts/outpost/town/`:

- `joinery.gd` (`Joinery`): hewn beams, turned legs, cushions, sheets.
  `arris` and `rough` are in **metres** (0.01-0.025), not a share of the size.
  `J.sheet`'s `face` must match the outward normal at the middle of the sheet,
  or the shape is inside out. `J.stamp` draws a piece once and lays it again.
- `room_fittings.gd`, `trade_furniture.gd`: windows, hearths, wainscot, ovens,
  forges, looms, armour stands. `town_furniture.gd` hands over to them.
- `street_props.gd` (`TownProps.Street`): lamps, fences, bridges, notice board,
  straw men, archery butts, bunting.
- `ruin_stones.gd` (`Carved` in `town_ruins.gd`): steles, menhirs, stone legs
  and faces. The open hand stands near (78, -83); its first spot was taken, so
  it had never been built.
- The building's shared `_rng` draws must stay the same in number. New variety
  uses its own dice (`J.dice`, `J.seed_at`), or every later prop moves.
- Pictures: `tests/room_shots.gd` (`--pieces`, `--street`, `--goods`) for a
  piece alone, `tests/outpost_tour.gd` for the real town by day and night.
  Black herbs, ivy and window flowers there are the OpenGL renderer's doing.
- Small plain goods get their worn surface from `ware` in
  `town_surface.gdshader` (material keys "goods" and "book_..."), only within
  9 m. The stream's pebble bed is painted in `town_ground.gdshader`; the bigger
  stones are `TownBuilder._stream_stones`, the water `TownMats.brook`.
- `great_rooms.gd`: the Relic Vault, Chapel, Loot Exchange, Warden Lodge and
  Bathhouse, each with its own shell. Their shaders: `stained_glass` and
  `stained_light` (DayNight sets `daylight`), `bath_water` (the basin is only in
  the shader), `bath_steam`, `land_map`. `tests/outpost_tour.gd` takes
  `house <Name> spot x,y,z to x,y,z` for a view inside.
- Rooms where people are still up get brighter with the dark (`EVENING` in
  `day_night.gd`); inn and tavern have candlelight over the tables
  (`town_dressing.gd`). Small goods inside houses fade out at 25 m.
- Nobody but the player jumps (Noah, Dec 23: "make it smoother not just leaping"). `Adventurer.step_up(dir, highest)`
  replaced `hop_up`: a high step onto a ledge with ground behind it, 1.8 m/s up, posed in CharacterLook (`_step*`: one foot up,
  hands on the edge when it is high). Ledges up to 0.55 m are taken in stride (`_kerb`), up to 1.1 m when a brain asks,
  1.4 m for companions and fighters. `_give_way` leans round people ahead in good time, near the camera only. People who stay stuck are moved
  to their next corner only out of view and onto free ground (`_free_ground`); the guide and regulars too, except after
  20 s, because story scenes wait for them. Test: `tests/smooth_people_test.gd` (20 s; `--town` 1 to 2 min).
- Nobody blocks a doorway (Noah, Dec 31). `scripts/outpost/town/doors/door_way.gd`, asked by DoorKeeper five times a second: whoever is
  in a doorway (any TownDoor) the player walks at goes out of it and to one side (`Adventurer.make_way`, which goes before their brain),
  waits, then carries on; nobody lingers in one; where there is no room, or they can't move, the two brush past after 0.6 s.
  `look.resting` means off camera, not asleep. Test: `tests/doorway_free_test.gd` (25 s; also that Q takes the red lock-on mark away).
- Nobody stays trapped (Noah, Dec 23: people stuck by slopes beyond). `scripts/world/ways.gd`, one per walking body
  (`Adventurer.ways`, `Mob.ways`), wakes after 1.4 s without getting nearer: AStarGrid2D over the land's heights round the
  walker, steep ground dear but open, things standing there felt with a ball cast and remembered. All searches share 350 us a tick.
  Where only steep ground is left they scramble (1.7 m/s, pose `_climb` in CharacterLook); 78 degrees and up is shut.
  Beyond and the town each call `Ways.set_land`. Brains that walk somewhere set `nav_goal`, or `way_goal` every tick for a goal that
  moves. Strolls pick spots one can walk to (`Ways.somewhere`, `clear_walk`), rivals arrive on level ground. A monster that cannot
  get back up a cliff settles where it is; a companion left below one catches up unseen. Test: `tests/trapped_test.gd` (1.5 min; `--town`, `--castles`, `--towns`).
  Inside castles and the three towns beyond they follow a baked map of every floor, door and stair (`scripts/world/castle_ways.res`,
  about 8-12,000 spots each, unpacked on a worker when first needed). AFTER CHANGING A CASTLE OR SUCH A TOWN run `tests/bake_castle_ways.gd -- --no-mobs` (headless, 1-2 min) or they walk by the old
  one. A companion drops a foe there is no way to (behind a wall) for 20 s and comes back.
- Streets stay clear (Noah, Dec 22: a wall and a sign stood in the street). Before placing anything solid ask
  `TownBuilder.in_street(p, margin)` (streets and door paths); terrace walls, lamps and rubble do. Test:
  `tests/street_clear_test.gd` (a minute, headless) walks every street and door path, and checks signs.
- Terrace walls: real stones on the face (`town_terraces.gd` `_facing`), torn ends instead of piers.
- Signs: `Carving.post` holds the board BETWEEN its legs. The letter shaders hide letters seen from behind; without
  that the back's words showed through the front, mirrored, from about 15 m. `outpost_tour.gd` views: `sign <n>`.
- Bare patches in plaster are drawn in `town_surface.gdshader` (pattern 6): coat, undercoat, round stones, shadow.
- Before removing a function here, search `scripts/beyond/` too: the sites
  there use these files (PR 131 broke the Drowned Temple that way).
- Cost against main: draws flat (at most 4 % up), triangles 6-12 % up. Not
  timed on a real graphics card.

## Wonders beyond the Wall (Dec 22)

Strange sights, small mysteries and night things that fill the empty stretches of the trails. Code: `scripts/wonders/`.
- `wonder_catalog.gd` lists them (name, lore, regions, how far off the trail, room needed, when to build and wake). `kinds/<script>.gd` is one wonder each, extending `Wonder` (`wonder.gd`: ground, sound, sculpt, chest, keepsake, use_spot, lamp helpers).
- `wonder_places.gd` puts each one at the point of a trail that is farthest from anything else in its regions, so new land fills by itself. Result is cached; change `Wonders.PLACES_VERSION` after touching the algorithm.
- Nothing is built during loading. Each goes up in 3 ms slices when the player comes near (`Wonder.breathe()`: call it between heavy steps). `roam` ones (Night Drifter, Long Walker) have no place and come at night.
- Every place a player can walk up to holds something: a chest out of sight, often a keepsake too. Finding one gives 60 XP, a banner and a pin on the map.
- Sculpts: `tools/sculpt/wonders.py` and `feast.py`; bake with `GODOT=godot bash tools/sculpt/bake_monuments.sh --wonders [names]`. Sounds: `tools/sfx/wonders/build.py`.
- Tests: `tests/wonders_test.gd` (45 s, headless). Pictures: `tests/wonder_shots.gd` (30 s on a test lawn, or `--land` for the real place; `--only`, `--views`, `--hours`, `--cost`).
- Flags: `--no-wonders`, `--wonders-debug` (prints where they stand).
- `"shore": true` in the catalog: stands where land runs into water and faces it. `"bare"`: metres kept free of short grass.
- North of z -2048 a wonder is only built once `beyond.north_ready`; ground of BeyondPlaces, towns and the Unfallen is left alone.
- `many()` draws one sculpt many times; use `mirrored()` for left and right (a negative scale turns a MultiMesh inside out).
- More catalog keys: `"sea"` (metres of open water in front), `"open"` (no trees between it and the trail), `"clear"` (radius kept free of trees and rocks when that is more than `room`).
- `carry(chest, node)`: for a chest that rides on something that moves (Old Moss, the Drumhead's stone). It keeps the save key of where it was made (`LootCache.saved_as`).
- Something people stand on while it moves must be an AnimatableBody3D moved in `_physics_process`, or they slide off (Old Moss).
- A shader that writes DEPTH needs `blend_mix, depth_draw_always` and ALPHA, or the depth pre-pass punches holes in it.
- Insides (the Long Barrow): `wonder_gloom` laid over chests and finds, because the toon light ignores the dark. The opengl3 pictures of it in the full land come out black (light limit); take them with `--rendering-method forward_plus --rendering-driver vulkan` on the lawn.
- `tests/wonder_play.gd` plays the five you do things with, using the real player's body (3 min, headless, `--fixed-fps 60`): the throw, the ride, the way out of the barrow, the bowling, the stones in the grass.
- Nodes in group `unseen_feet` bend the grass like a person does (plant_motion.gd).
- **Small things** between the wonders (`small_catalog.gd`, `small/<script>.gd` extending `SmallWonder`): sixteen kinds, four to seven of each, put where the road is still empty (`WonderPlaces.sprinkle`; `SmallCatalog.APART` is how far apart things may be on the road, `SAME` how far apart two of a kind). Ids like `crows#2`; `turn_of` tells one from the next, `mine([...])` picks its words, colours and find. No banner, pin or XP. Freed again when the player is 320 m away. Test: `tests/small_wonders_test.gd` (1 min) also prints how much of the road is far from anything. Pictures: `wonder_shots.gd --only=crows#0`.
- Unconfirmed: The Held Breath lights its oak on the test lawn, but its lamps did not show in cloud pictures (opengl3) of the full land at night. Likely the light limits of that renderer; look at it once in the real game.

## Three towns beyond the Wall (Dec 22, `scripts/beyond/towns/`, `tools/towns/`)

Candlewake (kilns round a 300-year-old candle), Stillreed (woven houses on black water,
no noise) and Nevertide (ships aground in a desert). Idea, rules, people and the contract
with quests and map: `docs/BEYOND_TOWNS.md`.

- **In the game**: `BeyondTownLife.attach(self)` in beyond.gd. A town is loaded within 900 m of the
  player (never behind the loading screen), its people come within 130 m, it is freed past 1500 m.
  `-- --no-towns` skips them. `BeyondTowns` holds all data and the static lookups, `TownFolk` looks and
  shops (own shop dictionaries, on purpose not in `ShopCatalog.SHOPS`), `TownLines` the small talk (recorded
  word for word: tell the quests work before changing a line), `town_sound.gd` the mix.
- **Fighting**: Stillreed and Nevertide are safe zones, Candlewake a truce (`BeyondTowns.keeps_peace`,
  asked by `Combat.can_harm`); duels only in the Sand Ring (`no_duel`, asked by `Combat.challenge`).
  Nobody in group `town_people` can be harmed.
- **Models** are built in Python (bpy for the light bake), one file a town: `tools/towns/<town>.py` on `tkit.py`,
  layout and named spots in `plan.py`. After a change (about 5 minutes):
  1. `python3 tools/towns/plan.py` if a place moved (writes `town_spots.gd`)
  2. `python3 tools/towns/build.py <town> 6` (writes /tmp/bake_<town>)
  3. `godot --headless --path . --script res://tools/towns/pack.gd -- /tmp/bake_<town> <town>` then `godot --headless --import`
  4. `godot --headless --path . --script res://tools/towns/walks.gd -- <town>` walks it on foot, names every
     place that can't be reached and writes the paths its people take (`town_walks.json`)
  Each `models/towns/<town>.scn` is 58 to 69 MB (GitHub's limit is 100): commit one only when it is final.
  What lies about between the houses (washing, beds, heaps, tools) comes from `tools/towns/yard.py`.
- **Stillreed's water** is its own sheet over the land's (`town_fen.gdshader`): dark peat, by night it mirrors the 64
  lamp jars nearest the eye. Mist in four thin sheets (`town_mist.gdshader`), thickest at dawn.
- **Nevertide's tide** (`town_tide.gdshader`) stands 4.9 m overhead by night, with fish and one whale.
- **People at work** (`town_work.gd`): `yard.post(k, kind, p, yaw)` in a town's Python marks a place (`work_<kind>` in the plan);
  `TownWork` puts somebody there with the thing in their hands and moves their arms. Drawn within 70 m, a few go on by
  night (`BY_NIGHT`; nobody in Nevertide, the sea is overhead). Besides them walkers who carry things and two apprentices a
  town. There are no child bodies in the game. Pictures: `--town=candlewake:work_dip;work_sit/2`.
  People further off than 22 m cast no shadow (`SHADOWS`): that halved what they cost (about 900 draws for 38 people in a street).
- **Clothes** (`town_folk.gd`): everyone with a trade wears work clothes (`CharacterLook.set_garb`) in the town's own `DYES`; `GARBS` says which outfit goes with which work. Armour is for the Watch (`GUARDS`), Candlewake's travellers and the few in `LOOKS` with a whole set; others in `LOOKS` keep one piece at most. Nobody in work clothes shows a cloak (`equipment.gd _update_cloak`).
- **Candlewake's homes** have a limewashed lower wall, a colour and a height for each family (`limewash()` in `candlewake.py`).
- **What a town costs** (`tests/town_perf.gd`: draws, triangles and script time from far off to the middle; `tests/town_hitch.gd`: longest
  frames while it goes up). Rooms are drawn only while their door is open or you are inside (`town_body.gd _open_rooms`). People further
  than 60 m, or in a shut room, are switched off (`town_life.gd _watch`); walkers glide on meanwhile. People are made one at a time,
  0.28 s apart, those at work only within 78 m. Letters on signs come ready cut, and the panes that
  stay when a room is put away ready made, from `models/towns/extras.res`: after `pack.gd` always run `tools/towns/extras.gd`. Sounds are read beside the game while a town goes up.
- **Something to find** (`town_finds.gd`, `town_finds.json`): `walks.gd` picks the corners (two a house, a chest in some, one
  on the lookout, five outside), away from people, ways and quest spots; `PlaceFinds` fills them once the town stands. Own
  kinds: `candlebox`, `creel`, `conch`. Pictures: `--town=nevertide:finds`. Test: `tests/place_finds_test.gd`.
- **Rooms**: `room_light` in `town_beyond.gdshaderinc` is what walls hand back indoors; without it furniture is black by night.
  Candlewake's six homes get their own things in `family()` (candlewake.py). Narrow doors: `walks.gd` says when one is blocked.
- **Nevertide's trodden sand**: `tools/towns/tracks.py` draws `nevertide_tracks.png`, multiplied over the land (`town_tracks.gdshader`).
- **Light**: every lamp is baked per vertex in three layers (small lamps, sky, the town's great light) and mixed by the
  hour in `town_body.gd`; live lamps light people, ground and signs only. No visible mesh casts a shadow, coarse
  `Shade_*` copies do: that halved the drawing.
- **Tests**: `tests/towns_lookup_test.gd`, `tests/town_life_test.gd` (people, shops, rules, 30 s a town),
  pictures alone `tests/town_preview.gd`, in the land `tests/look.gd -- --town=candlewake:gate;street`.

## The three towns' questlines and rewards (Dec 22, thread "Write questlines and rewards for new towns")

Twelve quests, four a town (Stillreed, Candlewake, Nevertide), each line with a last choice of three endings that changes the town (`BeyondTowns.set_state`).
Nobody asks anything until the town is found (`BeyondTowns.is_found`), so an old save starts them the same way as a new one.
- **Stories**: `scripts/quests/towns/{stillreed,candlewake,nevertide}_tale.gd` (QUESTS, ITEMS, AFTER = what people say once it is over). `town_tales.gd` gathers them: names, voices, endings.
- **Playing them**: `town_beyond.gd` (a child of `quest_beyond.gd`): offers, turn-ins, rounds, and the step kinds only these stories have: `round`, `hush` (a noise bar),
  `tones` (play a tune back), `dark` (stay near a light), `tide` (hold jump to swim up through a sea with no water), `duel`, `stage`. Nothing can fail for good. `town_shows.gd` = what is seen, `town_meter.gd` = the bar and the dark, `town_sounds.gd` = tones made in code.
- While a person is in a scene they carry the meta `quest_held`; their own habits must rest. `Journey.flags.wake_osk_gone`: Osk has left Candlewake for good.
- **Things and creatures** (jars, reeds, lamps, the Hark, tide sharks, the copier, the ray): `tools/sculpt/town_things.py`, bake with `tools/sculpt/bake_town_things.sh [ids]` into `models/quest/`. `QuestProps.make(kind)` uses a sculpt when there is one.
- **Rewards** (hidden from shops and drops): armour `hushweave`, `wakeglass`, `reefbound` (`tools/sculpt/armory.py`); weapons `merrows_rope`, `the_snuffer`, `the_kedge`; trinkets `kept_glow`, `candle_end`, `tide_glass`;
  the house in Candlewake (`SaveGame.extra.town_home`, bed and a chest of its own); the mount `tideray` (`"hidden": true` in MountCatalog; no legs, so its body is `scripts/mounts/mount_ray.gd`); a title per town in the Chronicle.
- **Voices**: 24 people, 567 lines, Qwen3-TTS like Lily's customers. `tools/voices/dump_towns.gd` writes `town_lines.tsv`, `town_cast.py --design <names>` casts, `town_cast.py` records. Changing a spoken line means recording it again.
- **Test**: `tests/town_quests_test.gd -- town=stillreed end=0` (about 80 s; `end` 0..2; `save=<cfg>` to go on from an old save; `rough` gets every step wrong once first), and `-- paper` (seconds: names, branches, recordings).
  It also checks that every quest object stands free of houses, props and water (`_open_spot`: steps can ask for a height with `"level": [lo, hi]`
  and for a turned ring with `"turn"`). Run it after moving anything in a town. `shots=<dir>` with xvfb takes a picture of every place.
- **Choices** (a step with `options`, asked by a person) get a close view of the speaker with the rest of the display moved away: `town_beyond.gd _close_up()`, `_step_back()`.
  `shots=<dir>/choose` in the test takes a picture of only that.
- **Hats and hair**: below a hat's brim long hair is drawn in to the head by the vertex shader (`under_hat()` in `vrm_bald.gdshaderinc`, height set by `VrmBody`).
- **Reins** of the ray follow the rider's hands (`MountRay._rein`, `MountRig.held_by`).
  Pictures: `tests/town_things_shots.gd`, `tests/mount_shots.gd -- --id=tideray --rider=1`, `tests/weapons_closeup.gd`.

## Made ahead, not on the spot (Dec 23)
- Attack markers (`mob_telegraphs.gd`): all shapes and colours are painted on a worker when the player arrives. Never call
  `get_image()` on a texture in play, it waits for the graphics card; the picture is in the texture's "img" meta.
- Trees and low plants near you (`plant_mesh.gd` `prepare`): modelled one after the other on a worker once a field stands.
- Wonders: use `await cut_rock(...)`, `await shell_of(mesh)` and `solid(...)`; collision goes in parts of 3,000 triangles.
- `tests/ride_probe.gd` prints for each long frame its parts (builders, scripts, physics, late, rest), the drawing, and what the
  card was given. `tests/first_draw.gd -- --crowd=3000` tries first drawing in a full scene.

## Hitches past Thornwatch on the PC: what is known (Dec 23, Vulkan)
- 50 to 105 ms frames ("sort", the engine setting the picture up) come in the first few starts after an update and were gone from
  the 4th ride in the same folder: worst 35 to 42 ms in the last four of seven rides. So time a change on the 4th start or later.
- `rendering_device/pipeline_cache/enable` on or off made no difference to them. Leave it on.
- Warm rides differ by themselves: 19 to 44 frames over 25 ms. One ride proves nothing.

## One of every kind of material stays alive (Dec 23)
Godot throws the shader of a StandardMaterial3D or ParticleProcessMaterial away with the last material that uses it, so an effect
that comes and goes was compiled again each time (cloud: spark 38 ms, puff 450 ms; 3 to 6 ms with one kept).
`scripts/essentials/kept_looks.gd` keeps one of each kind; FirstLook shows it everything new. It also makes the five kinds of world
text ready behind a loading screen: a Label3D with a new mix of shaded / double sided / no depth test / fixed size / billboard
belongs in its TEXTS list. `--kept-looks-debug` prints every kind that comes, and whether the last one had gone.
Measure with a renderer: tests/kept_looks_test.gd.

## New kinds of things stay unseen until the card is ready (Dec 23)
- The first thing with a new shader (or a new form of mesh under it) used to stop the frame while its pipelines were made:
  650-1040 ms each on Noah's PC (D3D12, `tests/first_draw.gd`), the stops at three wonders near Thornwatch. In the tree
  but hidden, the pipelines are made in the background: longest frame 19-33 ms, waiting included.
- `scripts/essentials/first_look.gd` (added by Essentials, everywhere in the game) does that for everything drawn in 3D.
  It hides only in the renderer; a node's `visible` is never touched. Its head says what it never keeps back (near and in the
  picture, alive, fights, `fx_` shaders, menus, whatever came behind a loading screen).
- `-- --first-look-debug` prints what is kept back (works headless too), `-- --no-first-look` switches it off.
  Test: `tests/first_look_test.gd`. It waits 3 s: on Vulkan (cold, PC) the worst stop was
  1543 ms at once, 672 after 1.5 s, 6 after 3 s, and 7 ms while hidden (`first_draw.gd -- --holds=0,1500,3000,6000`).

## The land beyond, drawn with half the draws (Dec 22, PR 215 and after)
- **`BeyondReach.fit(root, times)`** (`scripts/beyond/beyond_reach.gd`): call it once on anything new that stands in the open land. Whatever
  has no visibility range gets one by its size, lights get a distance fade. Meta `seen_from_afar` keeps a node as it is.
- **`BeyondMats.commit_paced`** puts materials that cover under 2 % of a building in `<name>Small`, not drawn past ~330 m.
- **Building in play**: put `Pace.build_in_play()` / `built_in_play()` round it (every way out), or `Pace.rest()` never waits and it all lands in one frame.
  Reading a mesh back (`get_faces`) or cutting letters goes on a worker.
- **`tests/wonder_cost.gd`** builds every wonder, small thing and northern place as a ride would and prints the longest frame of each (`--places`: the north only).
  In a wonder or place: `await breathe()` in every long loop, always `await boulders(...)` (it is a coroutine: without await the dice get mixed up),
  `await hull(mesh)` / `await shell_of(mesh)` instead of `create_convex_shape` / `create_trimesh_shape`.
- Many of one small thing (the Black Orchard's 1,236 apples) go in a MultiMesh per 20 m square, never a node each: 2,493 -> 53 pieces. Headless runs don't keep MultiMesh transforms; check them in a rendered run.
- **Chests, stashes, hidden places, far gates**: `ChestModels.make_beside` works a chest's shape out on a worker (13-46 ms of it was the top cause of long frames on the PC, Dec 23); `SecretMats.commit_beside` does the same for a place's stone. `Secrets` builds between `Pace.build_in_play/built_in_play`, so it stays sliced after the loading screen stops counting (60 s).
- **Collision made of triangles** is built by the physics engine the moment its node is added, whichever thread filled it: about 1.2 ms per 1,000 triangles. Add big ones in parts of 3,000 or so (`beyond_arch.gd`, `moonfall.gd`).
- **Detail levels**: laid stones (`carved_block.gd`), glass leaves and the Wall's face have far versions. A mesh drawn many times needs them:
  a MultiMesh is drawn at the level of its nearest corner, so finely cut kinds sit in 256 m squares (`FINE` in `beyond_scatter.gd`).
- **Detail levels on a 4K screen (Dec 24)**: Godot picks them by the window's width, not by the pixels drawn, so `GameSettings._apply_scale` sets `root.mesh_lod_threshold` to 1 / the
  drawing scale. To see in the cloud what Noah's PC draws: a window W wide with `mesh_lod_threshold = W / 1920`. A big sculpt whose coarser versions never show (Godot rates them metres off): `lod_bias` 0.25.
- **`Pace.on_worker()` in play works on the spot** unless `Pace.build_in_play()` / `built_in_play()` stand round it: closer blocks of the round land held up a frame for 15 ms that way.
- **Shaders**: `terrain_pbr` drops its metre-sized noise past 420-700 m, `rock_prop_pbr` uses one lookup past `far_start` (160 m).
  No gain could be measured in the cloud (software renderer); needs a real graphics card.
- **Probes**: `tests/ride_probe.gd` rides through the land and names every long frame (headless, 2 min); `tests/draw_count.gd` counts draws by part
  (headless leaves out MultiMeshes; with opengl3 set `LOAD_PACE=0`); `tests/look.gd` prints the engine's draws with each picture.
- **Shaders** must be compiled by the real renderer before a PC update: `tests/shader_compile_test.gd` (Forward+ on lavapipe; its header says how). Headless and opengl3 miss a local variable in an include named like a uniform of the shader that includes it; that crashed the game on Dec 22 (`deep` in `cloth_flow.gdshaderinc`). lavapipe itself crashes on `carved_logo` and `mirror_door`.
- **Haze** is only right in Vulkan: `tests/air_shots.gd` with `--rendering-driver vulkan` (apt `mesa-vulkan-drivers`). opengl3 treats `FOG` colours differently.
- **A crash not explained**: once, on a fresh save, signal 11 on a worker in `beyond_scatter.gd` `_place` (`_plan_all`, only runs when the plan is not in
  `user://cache/built`). Not seen again in 47 fresh loads. Ruled out: reading constant tables from many threads (stress-tested),
  shared dice (each cell has its own), the lists of clearings and trails (not written then). The one shared thing written was the result array,
  now under a lock, as `BeyondWorldGen` does; this is a precaution, not a proven fix. The Wall is sculpted on a worker at the same time.
  Seen once more on Jan 1, same signal 11 on a worker, this time in `beyond_world_gen.gd` `_biome_height` (from `_generate_row`) on the
  way through the first gate of a full playtest, with two other Godots running beside it. The same commit passed alone right after.

## The rim of the world: the land round the two squares (Dec 23, thread "Give the world natural borders")
Noah's canon: the whole world stands on the tip of one huge mountain, so it is a rough circle, ends in cliffs and cloud, and has **no sea round it**; most of its
water lies inside as lakes. New land Noah wants later goes where the lakes are: the rim is final. Middle (0, -2048), radius about 4.8 km.
- **Shape**: `tools/rim/bake_rim.py` draws it (coasts, islands, rivers over the rim, ranges, the Cinder Horn, regions) into `scripts/beyond/beyond_rim.bin`,
  a sample every 16 m. First `tools/rim/dump_land.gd` into the same folder: regions and relief of the old land, so both look alike. Change it, bump `BeyondWorldGen.VERSION`.
- **Data**: `BeyondRim` (`gen.rim`) keeps an 8 m height grid of the window x -5632..5632, z -7680..2560. `gen.height_at`, `biome_at`, `normal_at`, `snow_at` answer
  everywhere. `BeyondWorldGen.inside()` still means *in the squares*; for "can somebody stand here" use `gen.on_land(x, z, margin)`; `gen.rim.inside_by(x, z)` is metres to the rim.
- **Drawing**: `BeyondRimLand`: 512 m blocks (16 m apart from afar, 8 m near), a collision field each on the land's own body, the lakes' surface, cloud (`cloud_sea.gdshader`),
  waterfalls at `rim.lips` (`rim_fall.gdshader`), the crater (`lava_lake.gdshader`, burns). Its material is the land's with `land_texel` 8 and maps of its own.
- Water ends at the rim (`beyond.gd` switches `Adventurer.water_level`); who falls off comes back at their gate (`FALL_LIMIT`).
- Plants and rocks: `BeyondScatter.build_rim`, after the north (`beyond.rim_ready`). Grass uses `_rim_turf_for`. Monsters live there too. Names: `BeyondRim.LANDS`, `LAKES`.
- Map tab: `MapCharts.world_rect()` is the round sheet, `beyond_rect()` still the squares (minimap). `tools/bake_beyond_passes.py` now surveys the whole circle.
- Pictures: `tests/look.gd` (everything), `tests/air_shots.gd` (Vulkan, true haze and cloud, land only).
- **Mountains worn by water (Dec 24, VERSION 22)**: `tools/rim/wear.py` (15 s, needs gcc) lets rain cut the drawn ranges outside the squares: branching ridges, gullies, one leading peak a range.
  It writes `beyond_rim_worn.bin` (`BeyondRim.worn_at`, added to the drawn shape) and `rim_lie.png` (r gully, g crest, b how much mountain, a how much sky each spot sees). `rim_range.gdshaderinc` paints from
  that: dark rock with beds on edge, snow in gullies and on shoulders, soft shade in valleys. Untouched: volcano, Red Dunes, Windhallow, falls, ground under ~36 m. It also shapes Moon Lake's two islands and keeps an
  open valley in the Pale Reach. After any change of `beyond_rim.gd`'s shape: `dump_heights.gd -- /tmp/rh`, `wear.py /tmp/rh`, `--import`, bump VERSION, `bake_beyond_passes.py --mend` (first drop the ways that lie
  where heights changed), trails, dump again, `carve_cliffs.py`, `pack_cliffs.gd`.
- **Carved rock (Dec 24)**: every steep face near the rim wears modelled rock (`scripts/beyond/rim/rock/*.res`, 83 blocks of 512 m, 1.46M triangles at their finest, `lod_bias` 0.25 or the engine never coarsens them, the engine picks
  coarser ones by distance; shown by `rim/rim_cliffs.gd`). Made outside the game in 30 s: `tools/rim/dump_heights.gd`, `carve_cliffs.py` (its top tells the three commands; shape in `out()`),
  `pack_cliffs.gd`. **Do this again whenever the rim's ground heights change.** The ground is still what one stands on; the rock is solid within 90 m of the player (`meta "solid"`, only what can be
  bumped into). Whoever falls over the rim is back at their gate from -70 m (`LEDGE_LIMIT`), so nobody rests on a ledge. Colour: `rim_cliff.gdshaderinc` (same bed lines as the tool). Light outside
  the squares: `_mood_at` (`bare`): stronger sun, less ambient, thinner haze.
  Big shapes come first: `gap0`/`who0` (great breaks, about 235 m) in `carve_cliffs.py`, then beds, then thin ledges. Stone near the rim skips the `alt` and `cr` photo lookups (`rim_beds`), which nearly halved the time the cloud takes for a picture. Low sun is tinted cooler over bare land in `beyond_atmosphere.gd` `_mood_at`, or evening cliffs turn orange.
- **Blocks along the brink**: `RimShores._brink` (kind BLOCKS, solid, seen to 2 km). Worn trails exist inside the squares only (`BeyondTrails` drops places outside: its grid ends there).
- **Windhallow (Dec 24)**: the seventh castle, the only one outside the squares (4418, -1376), on the brink beside an eastern fall. Theme "gale" (`BeyondLandmarks.castle_theme`), ground by `gen.hill` in
  `BeyondRim.build`, hidden sword The Last Gale. No boss of its own yet. `COLOR.b` = 1 on ground and rock past the rim: `rim_shore` is left out there.
- **Five threads work on its look (Dec 24)**: owners, critic's list, picture commands in `docs/RIM_CREW.md`. Parts live in `scripts/beyond/rim/`, their ground shading in `art/shaders/include/rim_*.gdshaderinc`.
- **Falls and cloud sea (Dec 24, thread "Improve rim waterfalls and cloud sea")**: `rim/rim_falls.gd` follows each river down in 41 strips as water would go (free, breaking on rock, round the
  stones at the lip), so after a change of the land they fit themselves. UV.y is seconds since the lake: whatever `rim_fall.gdshader` draws falls at the water's speed. Mist goes up where strips hit
  hardest (`cloud_puff.gdshader`, `life` > 0), the wet rock is a decal (water and mist are on layer 19, so it isn't laid on them), the stones are solid. Cloud: `rim/rim_clouds.gd` + `cloud_sea.gdshader`
  over sculpted textures (`tools/rim/bake_clouds.py`, 5 s); the sea writes depth, so far heads never paint over near ones, and past 4.5 km cloud is drawn nearer and smaller, since the camera sees 6 km.
  The clouds on the horizon are few and very uneven on purpose (many equal ones read as coral); the sea takes less light from a high sun, or it burns out white.
  A crag is set into each cliff about halfway down, where the main body falls nearest to it (`_crag`), and the strips break on it. `_apart` decides when strips no longer hang together.
  Cost: 12 more draws all round for the clouds on the horizon, a fall 4 draws + up to 7 stones; a fall about 16k triangles, cloud 205k all round, a quarter in view. Not timed on a real graphics card.
- **Look round 2 (Dec 24)**: cloud is domes raised in the vertex shader; cliffs get tilted beds, joints and blocks in `terrain_pbr` (`rim_beds`); clear air near the rim (`_mood_at`).
  `water_pbr`: refraction is measured against flat water (it slid the bed down the screen and left a dark strip along the bottom, in every water of the game).
  Blind critic three times: 5, 5.5, 5.5 of 10. Paint won't raise it further; what's left is modelling: real ledges, overhangs and scree on the cliffs, rocky shores, mist at the falls, a crusted lava edge, stronger sun and shade.
- **The new regions (Dec 24, thread "Enrich tundra, desert, headlands and volcano")**: `rim/rim_regions.gd` sets 90 great forms by hand (`STANDS`: form, x, z, turn, size) out of 14 sculpts, in metres
  (`tools/sculpt/regions.py`; `GODOT=godot bash tools/sculpt/bake_monuments.sh --regions [names]`, 30 s). Shaders `region_rock`, `region_ice` heap ground round each foot by the land's real height; new materials get
  their photos from `rim_regions.dress()` (forget it and they turn white). `taken()` keeps plants off them. All of them together: 90 draws, about a million triangles up close, far fewer by their own distance levels; solid, group `great_rocks`.
  Ground colours: `include/rim_regions.gdshaderinc` (photos laid on afresh; the shared `nm` draws marble whorls). Volcano: `rim/rim_crater.gd` (crust shore, seven streams from `SPRINGS`; open stretches burn, dark crusted ones
  are safe to cross; where a trail runs the crust is always closed), `lava_lake`, `lava_stream`. The light over the volcano tints greys strongly: judge its rock in Vulkan at noon and at 16 h before changing it. Small things by the
  hundred: `rim/rim_strewn.gd` (drifts, broken ice, lava tongues, crust, scree; squares of 96 m drawn to 230 m; solid). `terrain_pbr` paints the old Ashen land east of x 1600 the same way, so there is no seam.
  Place: `places/the_long_walk.gd`, "The Long Walk Up" at (2945, 240): 22 people of ash (sculpts `ash_*` in `places.py`); take the hands on either side of the gap three times. It has no trail: the trails' grid stops at x 2048.
  Volcano: `rim_burnt` says where ash and black rock lie, `ash_tint` keeps them black in either light (last in `terrain_pbr`). The form `buttress` climbs a steep wall: `_stand` fits it to the slope and lays rubble below; its angle must point downhill. Two of the `SPRINGS` flow into the western valley.
  Headlands: `GreatFungus` makes every giant fungus of the Nightfold (ribbed stem, gills that glow), `FungusLight` hangs 9 lamps under the nearest ones, `rim_elders.gd` stands 20 tower-high ones on the hilltops and a grove on every stretch of the lakes' shores (`_shores`). Ice (`seracs`, `ice_wall`, `ice_arch`) is built from convex blocks with flat faces (`ice()` in `regions.py`), not on a grid. Outside the squares plants stand in groups (`BeyondScatter.GATHERED`). `BeyondRim.DUNES` is on since VERSION 22.
- **Lakes and shores (Dec 24)**: `BeyondRim.BANKS` (on since VERSION 22) adds bays, gullies and slumps. `BeyondRim._shored` cuts coves and broken banks into the last metres round the waterline; `BeyondRim.rocky_at` says how rocky a stretch is and
  `rim/rim_shores.gd` sets modelled shelves, boulders and cobbles by the same measure (seen to 1500, 600 and 75 m; shelves and big boulders are solid). Shingle, wet band, weed line and
  silt are `rim_shore.gdshaderinc`; stones there use `rock_prop_pbr` with `waterline` 1. `water_pbr` `mirror` (on in `water_lake.tres`) marches the picture for reflections of land: 18 depth reads
  a pixel at grazing angles, **not timed on a real graphics card**; set it to 0 to switch it off. Reeds outside the squares grow in clumps (`beyond_groundcover.gd`).
  `sparkle` (same material) breaks the sun's glint into sparks; the facets tilt only the light, never the refraction or the mirror. Critic: 8.
- **Halfwater (Dec 24)**: a stilt village on Lake Shimmer's east shore (-2716, 468), `places/halfwater.gd` (bell, the lamps and people under the water, keepsake) and
  `places/halfwater_build.gd` (carpentry on the small places' kit: `_house`, `_deck`, `_walk`, `_ramp`, reusable for another village on water). It stands on the lake bed as it is:
  pad 0, no VERSION. No trail leads there: the trails' grid stops at x -2048. `rim_shores.gd` keeps its rocks 26 m off. Trap: `roof()`'s eaves are solid, keep them over 2.1 m.
  Pictures: `tools/rim/air.sh OUT --place=halfwater --use=0 name,x,z,up,yaw,pitch,hour` (`--place` works for every hand-made place). `places_test.gd -- --only=halfwater` walks it.

## The creatures of the round land (Dec 24, thread "Refurbish the new land's mobs")
List of the 50 things and why: `docs/quality/refurbish_rim_mobs.md`. Critic's scores: `docs/quality/refurbish_dec24_scores.md`.
- **Bodies**: nineteen kinds in `tools/sculpt/beasts_rim.py`, baked by `tools/sculpt/bake_mobs.sh <id>` into `models/mobs/<id>.res`. Never edit the baked file.
- **Who lives where**: `scripts/mobs/rim_life.gd` (tables by land and lake, families, camps, rays along the brink, garrison of Windhallow, `QUIET` = people's places kept free of monsters). How they spend the day: `mob_habits.gd` (herds, shy ones, perches, ambush, drinking at dawn and dusk, otters afloat).
- **Homes**: fourteen kinds, 42 standing. Sculpts `tools/sculpt/homes.py` (`bake_homes.sh [id]`, about 20 s for all) into `models/homes/`; places, sizes, solid parts and finds in `scripts/beyond/rim/rim_homes.gd`. They are read from the disk only within 330 m and let go past 430 m; loading the land costs nothing. A pack that rolls within 150 m of its own home goes to live there (`RimLife._go_home`). Earth, sand and snow of a home run out raggedly into the land (`RAGGED`, added to the creatures' shader).
  After a change of the land (BeyondWorldGen.VERSION) run `tests/rim_life_test.gd -- --only=homes`: it says which home stands in water, in a rock or where nothing can come.
- **Warbands** of the new land: `ROUND_BANDS` in `mob_squads.gd`. They walk `scripts/mobs/rim_ways.gd`, unmarked ways from home to home (`rim_ways.json`, made with A* round water, cliffs and rocks), because the drawn trails stop at the old squares.
  Banners: `BandBanner.raise` (`band_banner.gd`), one painted sign and one hanging charm a band; a band without an entry in `SIGNS` gets chevrons.
- **Homes on uneven land**: those with own ground (`s.earth()` in homes.py) are laid over the land in the shader, by `drawn_ground` / `RimHomes._drawn`: two flat triangles between samples, as the land is drawn, not `height_at`. `Home.apron` = a strip of mud over sculpt and shore (mud slide; the wet shore round it is `RimHomes.WET`). Material kind 9 = dull, never glossy.
- **Skuas** sit on their ledges (`RimHomes.LEDGES`, meta "nest"). **Thunderquill** lifts its crest and rattles (`mob_fx.gd rattle`) before the fan of quills.
- **Films**: `tests/mob_live.gd --take=id:attack|death|hunt:distance` (one creature against a stand-in); `tools/rim/air.sh OUT --film=name:id*n:x:z:yaw:far:hour[:come[:gap[:up]]]` (a family in the real land with its own mind; `band <Band Name>*n` marches a warband), run it with FIXED=30. `tests/castle_preview.gd -- --castle=Windhallow --guards`.
- **Herds drink** (`MobHabits` DRINKS: they line up at a real shore, the leader watches) and **false lamps wait** (VIGIL: strung along the shore at least 15 m apart by `RimLife._harbour`, slow until about 17 m).
- **New buildings and homes**: after placing something new in the round land run `tests/rim_life_test.gd -- --only=homes`. It names homes that stand inside it; move them in `RimHomes.AT` and in `rim_ways.json`.
- **Lights** that must be seen from afar (false lamp, otter's moon, false beacon): `MobHalo`, one flat picture, no real light.
- **Blows**: quills stick where they land, lava bombs mark the ground before they fall (`mob_projectile.gd`), the lamp only takes who looks at it.
- **Pictures**: `tests/cast_shots.gd` (standing), `tests/mob_film.gd` (moves as strips), `tests/home_shots.gd` (homes alone, 1 minute for all), `tools/rim/air.sh` (standing in the real land, slow: 1 to 3 minutes each in the cloud).

## The bigger land beyond (Dec 22)
Plan and coordinates: `docs/BIGGER_BEYOND.md`. The map is 4 km wide and 8 km long: the old land (z > -2048) is
as it was, except the ground under Candlewake and the foot of the northern mountains.
- **Grid**: `BeyondWorldGen` SIZE x ROWS samples of 4 m, from (-HALF, -NORTH). Use `index_at()` and `inside()`, never `z * SIZE` by hand.
- **Four regions** (biomes 8 to 11): Everfall, Saltmirror, Nightfold (always night: `DayNight.gloom`), Wreckers' Shore. Tables that
  are indexed by biome need all twelve; `BeyondWorldGen.KIN` gives an old region to borrow from.
- **Loading**: the north goes up after the curtain lifts (`beyond.gd _build_north`, signal `north_built`, flag `north_ready`). Its small
  ruins are only marked out until the player is within 720 m (`BeyondStructures.raise_waiting`).
- **Hand-made places**: positions in `beyond_places.gd`, each built on approach from `scripts/beyond/places/<key>.gd`
  (`extends BeyondPlace`, places/place.gd) by `BeyondPlaceKeeper`, which also keeps what was found. A missing script is skipped.
  Sculpts: `tools/sculpt/places.py`. Pictures of one: `tests/place_shots.gd`. Check: `tests/places_test.gd` (40 s) walks in and uses everything.
- **Nights up there**: `"moonlit"` in `BeyondAtmosphere.MOODS` gives dark ground more moonlight.
- **After changing terrain formulas**: `python3 tools/bake_beyond_passes.py --mend` ("cut off: none, walled in: 0"), then
  `tests/trails_test.gd -- --bake --no-mobs`, then `open_land_test`, `trails_test`, `secrets_test`, `wonders_test`.
- **Leaving early**: `LoadingScreen` waits for `Pace.held(node)` before freeing a node whose method a worker is still running (`Pace.cached` jobs count too since Dec 22). A builder that awaits must check `is_inside_tree()` afterwards; test by leaving beyond within seconds, with `user://cache/built` empty.
- Pictures: `tests/look.gd -- --scene=beyond --view=name:x,z,up,yaw,pitch` (`--north=1 --random=N` for the new land).
- Not done yet: thresholds at the West Stair and East Sluice, music of its own for the north, frame times on a real graphics card.

## OPEN WORK (Dec 19 pause)
**Men's build, hair, and the "double legs" (Dec 21; merged with PR 46).**
Noah: men had small heads, were short, wanted masculine + styled hair; then saw black legs trailing the clothed ones.
- **Proportions redone Dec 22: Noah wants the men to come across like the men in Silver Palace** (Elementa's anime action RPG; match the feel, copy
  nothing). Read off its official pictures: 6.5 to 7.5 heads tall, shoulders about 2 heads wide, waist 0.6 of the shoulders, belt at 59% of the
  height, slim neck and arms, a man's head no bigger than a woman's, long lean face, calm narrow eyes, soft layered hair with a fringe.
- Build: `CharacterLook.DIMS["male"]` "size" 1.10, "girth" (written into skin binds, free per frame, so clothes follow without re-baking), shoulders
  0.171 (the sculpt's own joint stays 0.166), hips at 1.03; flesh under the clothes: `VrmBody.GIRTH`. Crown 1.92 m, as before. Face: `tools/men_face.py`,
  already applied to base_male.vrm (from the original export: `git show 3b59aead:models/people/base_male.vrm`); run it once on any new export, never twice.
- **Men's head size is one number: `CharacterLook.DIMS["male"]["head_tall"]`** (metres, chin to crown, before "size"; 0.29, then
  0.345 when Noah wanted bigger heads, 0.268 since the Silver Palace proportions: the same size as a woman's in the world). `VrmBody._measure_head` measures the worn model's own skull and scales it to that, and hair, beards (`_hair_fit`),
  helms (`ArmorBuilder.helm_fit`) and the hairline under open hoods (`ArmorBuilder.HOODS`) stretch to the same measurement.
- **Adding a male model** (VRoid Studio export, VRM 1.0, licence that allows changes):
  1. `python3 tools/slim_vrm.py` it like the others (see its header) and put it at `models/people/<name>.vrm`.
  2. To replace everybody's body: save it as `models/people/base_male.vrm`. To have it beside the current one: add its path to
     `CharacterLook.BASE_MORE["male"]`. Townsfolk then draw among them by `variant`; a named person or player picks with `features = {"body": 1}`
     (0 = base_male; anyone with chosen features and no "body" keeps 0). For one class or person with their own outfit, like Lily, use "vrm" in ClassCatalog.
  3. Optional: `tools/men_face.py` once, for the long lean face. Head size, hair, beards, helms, limbs and clothes fit themselves.
  4. Look at it: `tests/men_shots.gd -- <dir> heads,heads_side,helms,front`. Materials must keep VRoid's names (Face_00_SKIN, HairBack, Hair_00_HAIR).
- Double legs / black patches (both sexes): base VRM limbs were shorter and sloped differently from the clothes' skeleton.
  `VrmBody._limbs` moves arm/leg joints onto our pivots, `_fit` stretches flesh to match (+ `GIRTH`), `_setup` aligns rest directions,
  `tuck` in vrm_toon/vrm_outline draws the covered body in. Helms fit the measured skull (`ArmorBuilder.helm_fit`).
- Hair: 7 styles + 4 beards grown by `tools/sculpt/men_hair.gd` (headless, ~5 s) as plain meshes on the head pivot: no springs.
  Under a helm all hair is hidden and the painted scalp is drawn in by `SCALP_TUCK` (`VrmBody.hatted`), so no style can poke through.
  Circlets in `ArmorBuilder.OPEN_HEADS` keep the hair.
- Five soft cuts (Parted, Tail, High tail, Windswept, Ruffled) are warped from the VRoid hair by `tools/sculpt/men_hair_warp.gd`; run
  `people_lods.gd` afterwards. Townsmen draw mostly from `VrmBody.SOFT_HAIR`. After changing the face, re-bake `men_hair.gd` too.
- Dots of red light on faces with a low sun behind (seen on Noah's card, Vulkan only): the soft shadow's sampling let the sun through.
  `TOON_SELF_SHADE` in `toon_lighting.gdshaderinc` puts what faces away from the sun in shade; bodies use it. A face is shaded as one piece by where the person faces (`face`).
- `CharacterLook.features` = a person's own choices (hair_style, hair_color, eye_color, skin, beard) for the character select thread;
  sizes and names: `VrmBody.HAIR_STYLES/HAIR_NAMES/BEARDS/BEARD_NAMES/SKIN`.
- Checked: `tests/men_shots.gd` renders (opengl3), combat, items, mount, people tests and walk_metrics pass; npc_cost no dearer than main.
- Sprint is level on purpose (Noah, Dec 31: no quick bobbing, still not robotic): from 5 to 8 m/s the hips keep only a fifth of their rise and fall, and `CharacterLook._soften_knee` bends the carrying knee so feet stay on the ground. Head bob 2.5 cm (was 8.6); `tests/walk_metrics.gd` fails over 3.5. The camera never bobbed on flat ground.
  cloth_test never exits within 280 s, on main too, so it has no verdict. The real town was run once with the new men, no script errors; first_area_test passes.
- After the merge: "Tied back" strands no longer run down the forehead (`tied`'s "over" sends them over the crown); townsfolk never draw
  "Long fringe" (it hides the eyes; players can still pick it). Saves store indices into HAIR_STYLES/BEARDS: only append to them.
- **Lily's look** (Noah, Dec 31: mossy green, cottage, a little of the fairies, long straight blonde hair, no pigtails). Her model file is unchanged;
  `LilyDress` (scripts/characters/lily_dress.gd) changes it as it is read: `GONE` cloth and the pigtails go, `DYES` recolour the painted bodice and
  sleeves (`VRM_DYE` in vrm_toon.gdshaderinc), the skin under them is drawn as linen, `HAIR_FILE` made longer is her hair, `_crown` the daisies.
  The skirt is `lily_skirt.gd`: a 12 x 6 net that hangs by its own weight over her legs (about 0.3 ms a frame in the cloud), no springs, smoothed by
  lily_skirt.gdshader; its pictures come from tools/lily_dress/paint.py. In her bed it is put away under the quilt (`LilyLife._covered`), and
  the quilt is drawn taller (`LilyRooms.tuck_in`). Pictures: `tests/lily_look_shots.gd` (Vulkan), her bed: `tests/lily_rooms_shots.gd -- DIR asleep,asleep2 14 lily`.
- Women's bust, made smaller Dec 23 (Noah: "a bit much"). Three places that must agree: the clothes and armour are cut over the one bust
  `Ball` in `Human._torso()` (tools/sculpt/human.py; after a change: `bash tools/sculpt/bake_people.sh --sex=female --slot=chest`, 1-2 min);
  the base body under them is flattened by `VrmBody.BUST_FLAT`, `BUST_BACK` and `GIRTH` (too big and it shows through gowns);
  Lily's own model by `BUST_OWN`, `BUST_BACK_OWN`. Her bust chains no longer sway.
- Women's chests, earlier: `VrmBody.BUST_FLAT` shrinks the base body's bust under the clothes. The old PC-only refit of the clothes
  (modest_fit.gd, +4.5 cm forward) is gone: with the new body fit it made chests stick out and tore the side seams.
- The last dark specks (elbows, shoulder fronts) went with `TUCK` 0.026 and full tuck down to mid forearm.
- **Duels in the outpost are fought in the Duel Ring** (Noah, Dec 31). `Combat.answer` hands every accepted duel of yours in the safe zone to `RingDuel`
  (scripts/combat/ring_duel.gd): a short dark, both on the two round floors facing each other, helms on, `weapon_pick.gd` asks for a weapon (held, other
  slots, bag), then `Combat.start_duel`. Afterwards your own weapon is back in your hand and the bag as it was; the other walks out and is put back at
  their post once unseen. `ring_crowd.gd`: up to 14 of the 24 strolling townspeople come (none are added), some there at once, the rest walk in by the
  gaps; they cheer, clap and leave. Code that looks after a person must skip them while `RingDuel.holds(who)`. Duels beyond the Wall, story duels and the
  practice bout start on the spot. Test and pictures: `tests/ring_duel_test.gd` (`-- --out=DIR`).
- What E means (Noah, Dec 31: "who you are aimed at"): `AimedAt` (scripts/essentials/aimed_at.gd). Of all in reach, the one nearest the middle of the
  view wins, not the nearest one; the prompt holds on to the last a little, so it cannot flicker. `OutpostHosts`, `QuestBeyond`, `Secrets`, `Mount` and
  `LootBag.meant_by` all ask it, and `AimedAt.first` settles it between them. New prompts must too. Tests must point the camera. Test: `tests/aimed_at_test.gd`.
- Town: nobody shows a helm in the outpost, the player neither (Noah, Dec 31; setting "bare_heads", on by default). It stays equipped and protects;
  `Equipment.bareheaded()` decides, `call_helm(true)` puts it on anyway (duels, the figure in the bag). With the setting off, townspeople still
  leave face-covering ones off (`ArmorBuilder.covers_face`); meta "story_mask" keeps one. Test and pictures: `tests/helm_rule_test.gd`.
  Closer play camera: `REST_ARM_K` in player_combat_input.gd.

**Cavern of shafts (Dec 20, stopped at 89% usage; branch claude/project-thread-wjggpd, PR 6).**
Noah: replace the row of gates with one huge fissure in the Wall opening into a
big cavern; the 16 entrances are plain doorways carved into its rock with
symbols, easy lands near the front, hard ones at the back. Built, NOT yet
reviewed in pictures: `scripts/wall/wall_cavern.gd` (crack, shell, floor,
4 pillars, 5 lights), `scripts/wall/carved_doorway.gd` (round-headed opening,
carved surround + glowing symbol band from ShaftGate region materials, name
stone, passage, trigger), `WallShape` fissure (fissure_x/hw0/top, is_open),
`OutpostBuilder._build_wall_and_shafts` (FISSURE_X = 0, one trail, shafts
entries now have `out`), `main.gd` return facing, secrets crack fixed at x -95.
gate_locks_test passes. Shots (unchecked): project files gates/cavern_*.jpg.
Next:
1. Look at the shots (`tests/qa_shots.gd` views now take a 6th value, the
   ground ray's start height, so a camera can stand under the cavern roof:
   `--view=inside:0,-385,2.5,0,4,20`). Check the crack meets the face without
   gaps, the doorway holes in the shell sit inside their surrounds, light level.
2. Ground slope: the PC thread is raising the ground toward the Wall. The
   cavern assumes ground y = 0 at the foot of the Wall. Read the ground height
   at (FISSURE_X, WALL_Z + 2) at build time and lift the whole WallCavern node
   (and the crack's foot) by it.
3. The beyond-side arches (BeyondArch, ShaftGate) are still the big gates.
4. Framerate check inside the cavern (5 big + 16 small omni lights, no shadows).


**APOTHECARY CLASS: DONE (Dec 19, merged).** 6th class, **Lily only**, lives in town instead of climbing.

**Lily's look (Dec 19, "super attractive anime girl")**: she has her own head, `models/people/head_lily.res`
(`Human.anime_head` in tools/sculpt/human.py; bake with `bash tools/sculpt/bake_people.sh lily`), named in
`CharacterLook.OWN_HEADS`. The sculpt is smooth; eyes (they blink), lashes, brows, lips and blush are painted in
head space by `apothecary_face.gdshader`, with its own cel light, and `apothecary_face_outline.gdshader` leaves the
nose and lips without an ink line. Hair is `Outfit.lily_hair` (garments.py), clothes `garb_apothecary` (armory.py):
`bash tools/sculpt/bake_people.sh garb_apothecary --sex=female`. The body mesh has no hands: "bare hands" are skin-coloured
gloves. Look at her with `bash tests/people_shots.sh garb:apothecary:female --views=front_face,front_bust,three,back [--run]`.
**Lily as a VRoid model (Dec 20):** if `res://models/lily/lily.vrm` exists, `ClassCatalog` apothecary "vrm" makes
`CharacterLook.rebuild()` call `scripts/characters/vrm_body.gd` `wear()`: the VRM loads at runtime (GLTFDocument, no addon),
is scaled to our head height, follows our pivots (all our animations), and every sculpted mesh of that look is hidden.
No file = the sculpted Lily above. The .vrm is Noah's PC only and gitignored (pixiv sample licence: personal non-profit,
no redistribution); before any public release swap in a VRoid "Create New" model exported with Noah's own licence.
Dec 20 polish: game toon light on her surfaces (`scenes/characters/materials/vrm_toon.gdshaderinc`, ink line
`vrm_outline.gdshader`), hair/skirt sway from the file's springs (SpringBoneSimulator3D, simulated in model space so
running doesn't stream hair flat), arms hang 0.36 rad out to clear her skirt, armour never drawn on a VRM look
(Noah: she always wears her own outfit, player and NPC), bunny tail hidden (`LEFT_OFF`), file read on a worker thread
at boot (`Journey._ready` -> `warm`). Noah's model: his own VRoid build (his licence allows redistribution).
The export presets carry `*.vrm`; an export made without her file falls back to the sculpt.
**Shared base bodies (Dec 20, Noah):** `CharacterLook.BASE_VRM` = Noah's VRoid base models (his licence, in git):
`models/people/base_female.vrm` (Female Model 2), `base_male.vrm` (Male Model; men lose their starter "head" garb, which is sculpted hair). Missing file = old sculpted body.
Every look without its own class "vrm" wears the base under its class garb, cloak and armour (`VrmBody.wear(.., own=false)`
hides only `_parts`, arms hang like our sculpt so sleeves sit right). Read once, meshes and textures shared; `VrmBody.vary(seed)`
gives height 0.95-1.04, hair/eye/skin tints (only those materials copied). Seed = `CharacterLook.variant`, or the owner node's
name hash. Skin from the neck down (hands excepted, marked in vertex colour by `_mark_suit`) draws as a class-colour suit
(`VrmBody.SUIT`) because the class garb was cut as an outer layer over a painted body.
Hairstyles: `VrmBody.HAIR_STYLES` (women: base + `models/people/hair_female_2..5.vrm`, Noah's exports of the same base with other hair).
Men: base + `hair_male_2..4.vrm`; men's hair gets `MALE_HAIR_PUFF` (vertex push along normals above the brows, not on front-facing fringe) so it isn't flat. A style file keeps only its hair meshes (`_keep_hair`) and is worn beside the body as `VrmHair`, driven by the same pivots. 20 base women build in ~0.2 s.
Model files are slimmed with `tools/slim_vrm.py` (Dec 20): style files keep only the Hair mesh (~1 MB each, was 14 MB); bodies and Lily keep 14 of 57 face morphs (neutral/joy/angry/fun/sorrow/surprised, blinks, A I U E O) and drop the thumbnail. Run it on any new VRoid export before adding it: `python3 tools/slim_vrm.py in.vrm out.vrm --keep-mesh Hair` (hair) or `--targets <names>` (bodies). VRMs are read at runtime, so Godot's import never touches them.
**Lily's house:** rebuilt Dec 22, see "Lily's house: the rooms" below. Walk test: tests/apothecary_test.gd `_upstairs`.

(The Dec 20 interior, `apothecary_whimsy.gd` and `lily_finish.gd`, is gone.) Renders of the house in the real game: `tests/lily_house_shots.gd -- <out> [shot,shot]` (~8 min all shots, opengl3 + xvfb).
Town-wide in the same commit: chimney stacks get a stone shoulder to the wall; front/back door leaves now swing in against the inner wall (they pointed out through the wall before); each building gets a door-apron footprint so ruins/lamps never block a doorway (the moved Emberforge had a ruin in its door; town_test 40/40).
**Lily's garden (Dec 20; its flowers and the fountain since Dec 23: see "Lily's garden: the fountain court"):** `scripts/housing/apothecary_garden.gd`: path wanders (`path_x(z)`, used by soil + planting), pebbles (MultiMesh) + stepping stones, a dug mound under every plant (`mounds`), rows wave (`ApothecaryHome._row_wave`), wall dressing (`dress_wall`: cope flowers, trailing vines, ivy, clay pots, lanterns), birdhouse, two fairy doors. Render: tests/garden_shots.gd. (Herbs render black under opengl3 in the cloud; same before this change.)
**Lily's look is hers alone (Noah):** `ClassCatalog.NPC_IDS` (no apothecary) for random/friend classes; `CharacterLook.is_lily` must be true to wear the Apothecary look (player who chose her, select screen, her shop keeper "Lily"); any other apothecary NPC is shown as another class.
**Ages (Noah: anyone old in the lore must look old):** `PeopleRoster` entries carry "age" (Odric 82, Aurel 74, Jory 71, Maren 66, Dorran 63...); `Adventurer` sets `CharacterLook.age` from `PeopleRoster.age_of(display_name)`. `VrmBody.vary`: grey/white hair + brows (`grey`), wrinkles drawn on VRoid's face-skin UV layout (`age_mask` in vrm_toon.gdshaderinc), stubble for men, men 52+ often balding (75+ always: hair discarded above a receding line, `bald_y/bald_z`, kept in rest space by `bald_xf` per frame), slight shrink; `CharacterLook` adds a stoop to BEARING past 50 (leaning forward is minus). The bare skull is drawn in under the painted scalp (blue vertex colour, `skull_tuck`), but never on a bald man unless he wears a helm: that was Old Garrick's "concave head" (Dec 22). The fringe's shape is in `vrm_bald.gdshaderinc`, shared by the hair and its ink line.
**Voices in space (Dec 21, Noah: voices not directional, a bit loud):** you hear from `PlayerEars` (scripts/polish/player_ears.gd, AudioListener3D added by PlayerController): camera's facing, character's head position, steps aside when another camera is current. Dialogue lines play from the speaker's body (`PeopleVoice._talk_player_for`: nearest "npcs" node within 14 m matching people_key or display_name; else 2D): unit 3.5 m, -1 dB, pan 0.55, no muffling. Barks: unit 2.5 m, -3 dB, max_db 0, 26 m, muffled with distance (were unit 7 +3 dB). "Voice" bus at -4 dB (clips are ~-19 dBFS RMS; games anchor speech ~-24 LUFS); Music ducks -5 dB while anyone speaks (AudioEffectAmplify "VoiceDuck"). Test: tests/voice_space_test.gd (headless, --audio-driver Dummy, ~10 s).
**Voice bank is packed (Dec 20, Noah: cloud imports too slow):** 12,000 loose clips -> one `audio/voices/<voice>.vpack` per voice (tools/voices/pack.py; render.py packs after rendering). PeopleVoice reads clips from the packs (`_pack/_has_clip/_clip`, AudioStreamOggVorbis.load_from_buffer); `bank_path` keys unchanged. Godot doesn't import .vpack: when an export preset is made, add `*.vpack` to its non-resource include filter. Repo went from ~26,800 to ~2,600 files.
**Hair colours:** `VrmBody.HAIR` is a dye list (shader `recolor` keeps the texture's shading): 11 natural, 8 bright; 72% of people natural.
- Start: `GameFlow.begin_new_game` sends `ClassCatalog.starts_in_town()` classes straight to the town
  (`Journey.finish_intro()`, so the first quest still starts). `main.gd` puts her at her door on every load.
- Home: the town's own Apothecary on Lantern Way IS her shop, "Moss & Wildflower" (`town_builder.gd`, spec "Apothecary", back door).
  `scripts/housing/apothecary_home.gd` adds the sign, bench and walled garden in every game, in the shop's own space (+Z = out the front);
  wall and wicket: `garden_wall.gd`. Only Lily the player can pick, brew and get customers.
- Lily the NPC keeps the shop (`shop_catalog.gd` "apothecary"; she replaced Mother Ysolde). Playing as Lily, `ShopCatalog.away()` removes her.
- Sign: a slice of trunk, Noah's logo cut in by `art/shaders/carved_logo.gdshader`. Soil: `garden_soil.gdshader`.
- Test: `tests/apothecary_test.gd` (start, walk door -> shop -> back door -> field -> garden gate). It WRITES THE SAVE SLOT:
  `tests/lily_keeper_test.gd`: any other class meets her. Point APPDATA at a scratch folder first, as for every save test, or Noah's save is lost.
- **Potion making (rebuilt Dec 21, Noah: "a whole little game to live in Lily's apothecary")**, all in `scripts/alchemy/`,
  added by the home (`apothecary_work.gd`). Saved in `SaveGame.extra["alchemy"]`; older saves are brought up to date in `Brewing.data()`.
  - **Brewing happens at the station in the room**, no separate screen: `brew_station.gd` glides its own camera from Lily to the bench
    (grind, add, simmer, stir on the harder recipes, pour, cork) and moves the house's real tools; `brew_hud.gd` only draws gauges.
    Mouse or gamepad. The button is asked every frame, never remembered. Esc asks before leaving a brew. `autoplay` plays well, for tests.
    It reads every place from `ApothecaryHome`. The house owns the pot, the brew's surface, fire and light; the station owns bottles,
    ingredients, ladle, splashes and all sounds.
  - `bottles.gd`: nine blown-glass shapes with a real liquid level (`potion_glass` / `potion_liquid` shaders). Noah wants them curved, never
    geometric: each is a few points smoothed into one line (`outline()`), plus flat / box / flutes / ears / thread / crescent. The top shows
    the quality: cork, dripping wax, gold bow, gold star. `_curve`, `_grid`, `_tube` make other round things too (the ladle). ~10k triangles each.
    While pouring, the empty bottle has bright-edged glass (`Bottles.set_shown`) and a soft dusk (`_make_hush`) dims the shelf behind it. The dusk
    is drawn after all the room's glass and the bottle after that (`HUSH_ORDER`), or the shelf bottles show through the empty one.
  - `alchemy_menu.gd`: the recipe book (`recipe_book.gdshader`), ribbons for Recipes, Stores, Shelf, People (their stories so far), Bench (her craft, tools to buy).
    `_hush()` hides the world's bars, clock and quest tracker while it is open or she brews, held every frame because some turn themselves back on.
  - `alchemy_items.gd`: 8 herbs, 22 recipes, 12 craft levels, titles, bench tools, quality pay. **All the numbers to tune are here.**
    A bottle's item id carries its quality (`venomward@2` = Flawless). Town shops pay 35 %, so customers are the trade.
  - `brewing.gd`: the books. Craft XP comes from brewing and serving; levels widen the gold (`steadiness`), raise prices and open recipes;
    stars per recipe (known by heart) do the same for that recipe. A Masterwork needs two stars.
  - **Variety (Dec 31, Noah: "we need more variety ... busy times and light times more random")**: `Brewing.draw_day` draws each day anew (quiet,
    steady or busy: `Items.DAYS`), a rush or two at any hour, the rest dropped into the longest gaps; `Brewing.plan` holds the hours still to come.
    Whoever misses her tries later (`put_off`). Four fit in the shop (`ApothecaryHome.stand`). `Brewing.likely` draws the potion first: mending
    about 27 % of orders (`Items.MENDING`), always the most asked, seldom twice running; what was asked for lately stands back. Then somebody who
    needs it, whoever has been away longest likelier. A need may hold several problems, told in turn. `townsfolk.gd`: eight people of the town in
    work clothes (`garb`), three-scene stories, a keepsake for a gift. Test: `tests/potion_craft_test.gd`, `tests/alchemy_test.gd -- --part=rush`.
  - `explorers.gd`: ten explorers, each with needs, manners, a five-scene story (one a visit, while the last bottle was good) and a gift
    weapon at the end (`Brewing.gift_due`). From level 4 one customer a day may pay in goods (`Brewing.offer`).
    Every string is recorded, so no %s in them; `Explorers.all_lines()` lists them with voices, and the test fails on a line that is not in it.
    `features` and `wear` give each a face and clothes of their own; a chosen `wear` is the whole outfit, gloves too.
  - **Coming and going (Noah, Dec 22: "Make them leave normally")**: visitors, Lily's four included, walk with `GuideBrain.mannered`: a walk at
    `stroll` m/s (older = slower), a turn on the heel first, round Lily or past her in a doorway (`_round_her`, `slip_by`), never a hop, and never
    moved to another spot while she is near. It also sets `Adventurer.composed`, which turns off `_unstick`. They go only when she can't see them
    (`out_of_sight`). Test: `tests/shop_leaving_test.gd -- --part=0..3`, side by side, with `--fixed-fps 60` (about a minute).
  - Voices: one take per whole line, `audio/voices/<voice>.vpack`, made with Qwen3-TTS 1.7B (Apache 2.0, free to use in the game). After changing
    words run `tools/voices/dump_shop.gd`, then `tools/voices/lily_shop.py`: CAST at its top describes each person in words, their voice is kept in
    `tools/voices/cast/`, a speech recogniser listens back and bad takes are read again. A stopped run goes on where it was. Lily's own romance
    lines are in her pack too, in the same voice. `Explorers.lines_of(person)` lists a guest's words.
  - `apothecary_work.gd`: who comes, 4 to 11 a day, 6:30-21:00. For other stories: `come_in(who, recipe)`, signals `served(name, recipe, quality)` and
    `left(name)`, `paused`. A guest needs name, cls, sex, thrift, hello, thanks; missing words come from `Explorers.GUEST` and `NEED`.
  - Sounds: `audio/sfx/alchemy/`, made by `tools/sfx/alchemy.py` (sources in its CREDITS.md).
  - Tests: `tests/potion_craft_test.gd` (seconds: economy, levels, old saves; prints 30 days of takings) and `tests/alchemy_test.gd`
    (`-- --part=day` and `-- --part=stories`, run side by side, ~90 s each; same APPDATA warning).
- She starts in her own clothes; the starter armour is in her bag.

Noah paused all work to switch accounts. Start here. Noah's standing rule for
every session: commit, publish and update this section after each finished
chunk, so any session can take over. Tick things off here as they land.

Publishing from this PC: `bash tools/publish.sh "what changed"` (never a plain
`git push`; the local history must stay local). The branches below are on
https://github.com/No-uhhh23/The-Wall and grew from the published history, not
the local one, so bring them in by taking the branch's own changes (diff from
where it left the published `main`), not with a plain `git merge`.

**START HERE (handed over Dec 19, 17:30, at 95% usage). Noah's current order.**
   Noah's standing wishes: one helper at a time; test runs silent (`--audio-driver Dummy`
   or `--headless`); message Noah only at big milestones, with a picture; keep token use
   low; everything must look organic and modelled, never plain shapes with a pattern.
   Noah often plays while work runs: never stop Godot processes you did not start.
   Nothing is uncommitted and nothing is running.

   1. **Loading screens**: done enough (Dec 20, cloud thread). Headless, cold town:
      continue 82 ms worst, new game 90, shaft to beyond 79, back 99, death home 98,
      title 47; the first seconds in play stay under 30 ms. Leftovers (~50-100 ms):
      `secrets: place` (unmarked work just before the first outpost secret, likely the
      deferred merchants/stables plus the first physics step), `person: body` ~25,
      `town: stall`, `ruins: head/throne` ~40-50, beyond `menu frame` ~70 on the first
      trip. Some cloud runs show one-off 0.3-0.9 s spikes at random places (cold disk
      reads on a fresh machine); check on the PC before chasing them.
      Tests: smoke, loading_flow, crossing, death_home, intro pass with no script errors.
      story_test: "held the Beacon (0 kills)" fails with freed-node errors inside the
      test (story_test.gd:110-221) – check whether that is the test holding a node
      across the slower, paced beyond build.
   2. **The Wall's face is bare rock** (Dec 19, Noah: "just get rid of all those dark
      things"): spikes, bodies, cages, ropes, fangs, skeleton and red streaks are gone. Do
      not bring them back. The lighting stays (`light_like_rock()`, `_kin`, `bounce_color`
      in `the_wall.gd`). `wall_relics.gd` keeps only the sculpting `Bag`.
   Noah (Dec 19, 18:03): do what gives the most return for the effort first, keep token
   use low and framerate high, be creative. So the order is now: 4 (bars), 3a, 3b, 5, 6.
   Gate unlocking and fast travel belong to a cloud thread: leave
   `scripts/wall/shaft_gate.gd` and the gameplay in `scripts/beyond/` alone.
   3a. **Paving: DONE** (see "Cobblestones" below).
   3b. **Stream at the cliff edge: DONE**: `scripts/outpost/town/stream_lip.gd`. The orange
      lumps were the Smugglers' Shelf (a secret): `SecretBuilder._crag` now makes broken,
      smooth-edged rock for every secret place. Cliff rock relief: `climb_rock.gdshader`.
   4. **Health and stamina bars: DONE**: `scripts/ui/vital_bar.gd` + `art/shaders/vital_bar.gdshader`,
      near-death screen edge `danger_edge.gdshader`; see them with `tests/bars_shots.gd`.
   5. **Roots for all trees: DONE**. `PlantMesh._foot()`, one `ROOTS` entry per species.
      Gallery: `tests/tree_roots_shots.gd`.
      Trunks redone (Dec 21, Noah: "tree trunks look scuffed"): birch bark is drawn in
      `plant_bark_body.gdshaderinc` (`birch`: paper, thin dashes, rough scars, dark foot);
      `_tube(fit)` keeps bark proportions on thin limbs; the foot's UVs run the same way
      round as the trunk's (no seam). Roots lie on the slope: `PlantField.ground`
      (func(x, z) -> height) feeds INSTANCE_CUSTOM for the near trees; set it for any new
      field on uneven land. Side roots curl out of their root and thin to nothing
      (no elbows or cut ends). TownMesh keys `bark` / `bark_pale` now use
      `great_bark.gdshader` (were plank patterns): Elder Tree, stumps, hollow logs. Isle
      trees are real PlantField trees.
      Joins (Dec 30, Noah: "tree branches dont blend in"): near shapes only. `PlantMesh._limb`
      starts a branch on the trunk's skin as a collar that bends out into the limb; `_melt` lets
      roots rise out of the foot. Both wear the trunk's bark there and fade to their own: weight in
      CUSTOM0.a, the trunk's UV in UV2 instead of the sway (`_join`, plant_bark_body). Vertices next
      to a joined one need a valid UV2 too, or the bark streaks. Pines' feet now sit at the right
      height. Triangles about as before. Pictures: tests/tree_join_shots.gd.
      Lower in the earth (Dec 31, Noah: "make sure they are lower into the ground"): no root arches
      up any more (mossy trees stood on stilts), only their backs show; roots follow an even slope
      exactly, whichever way they run. Mossy trees have their own bark ("mossy": brown, moss in
      patches) instead of the strands' green. Slopes: tree_join_shots.gd -- --slope=28.
   5a. **Shaft gates, looks: DONE** (Dec 19). `scripts/wall/carved_block.gd`: finely cut
      blocks that `ancient_stone.gdshader` carves, chips and sags in its vertex step
      (instance parameter `sculpted`); `ShaftGate._stone()` puts one down, plain boxes
      stand in beyond `SCULPT_RANGE`. Same file: stone head, robe, boulders, mossy rock.
      Fire: `flame.gdshader` (noise cells repeat, large TIME made flat cuts). Hanging
      moss: redrawn in `tools/gen_plant_cards.py`. Gallery and collision check:
      `tests/gate_close_shots.gd`. The gates' places and gameplay belong to the gate thread.
   5b. **The Wallwood has no edge: DONE** (Dec 19; Noah: "get rid of the line with the
      forest and all of the signs ... flora gradually becoming more dense"). Planting ramps
      from z -98 to the Wall: `town/wood_edge.gd`, then `wallwood_builder._place_trees`.
      The ground does the same: `tp_wood()`/`tp_turf()` in `turf_paint.gdshaderinc`, used by
      town ground, grass and forest floor. The ring road is a 2.8 m woodland path. Signposts
      and waystones are gone. Shop signs in town and name stones stay.
   5c. **The gates move into one huge fissure cavern in the Wall** (Noah, Dec 19): the gate
      thread builds that, visuals too. Stay out of `shaft_gate.gd` and the Wall near the
      shafts. No trails to scattered gates any more.
   5d. **(Shape replaced Dec 30, see "The land climbs to the fissure" at the top.) DONE Dec 20 (branch claude/ground-rise):** `scripts/outpost/rise.gd` `Rise.at(z)`,
      0 south of z -198, S-curve up 7 m (H) by z -276, level to the Wall. OutpostBuilder
      builds the north at y 0, then `_lift_north()` bends everything but Ground/Wall/
      TunnelRock/Cavern onto it (`Rise._lift`: small nodes move whole, big meshes and trimesh
      colliders bend per vertex, MultiMesh per instance); `_north_ground` (subdivided sheet
      with a trimesh body) and the forest floor are bent too. Wall, TunnelRock and Cavern sit
      at y = Rise.H. Anything new north of the ring road: build at y 0 before `_lift_north`,
      or add Rise.at(z) yourself if built later. Cave build (WallCavern) cut 9.1 s -> 2.6 s on
      the cloud CPU (early-out deep in rock, capsule bounds, gradient normals from the grid).
   5e. **Cave mood (Dec 21, branch claude/cave-mood):** `scripts/wall/cave_dressing.gd`
      `CaveDressing.dress(cave)`, called at the end of `WallCavern.build`. Two interior
      ReflectionProbes make the ambient light near black inside (crack + halls), so only
      what glows lights the cave: dimmer warm room lights, glowing fungus clusters on the
      walls (teal, one small light per cluster), crystals in rooms 4-6. Stalagmites,
      stalactites, rubble (MultiMeshes, tall ones collide) and still black pools. Cave
      walls use `CaveDressing.wall_material()` (dark, wet, streaked); floor darker with mud.
      Entrance: giant ribs arch over the fissure mouth (bone_old tubes, colliding bases),
      bones in the grass, cold mist (GPUParticles3D), and orange eyes deep in the crack that
      open and close (`CaveDressing.CaveEyes`). gate_locks_test waits up to 90 s for the
      far arches beyond now (they are built in slices after the scene is up).
      Also: the fissure hole in the Wall face is cut per triangle along vertices snapped to
      its edge (`WallShape._snap_fissure`, `_tri_open`), no more square steps; cave rock
      casts double-sided shadows (sun came through the roof). Doorway 0 (the first gate,
      lowest level) is cut into the side of the crack (`WallCavern._try_door`), so it is the
      first one you pass. Rework (Dec 21 evening, after Noah: "needs SEVERE work"): cave meshes sit on
      render layer 20 (`CaveDressing.CAVE_LAYER`), which `SunKeeper` strips from every
      DirectionalLight3D, so sun and moon never light the rock from inside (self-shadow from
      above was the checkerboard and stray daylight); ambient (0.07) + room, doorway and
      fungus lights only. Smooth area-weighted normals. ancient_stone `tint_variation` 0 on
      cave rock and floor (per-block tint was the other checkerboard). Doorways sit in flat
      rock bays with level floors (`WallCavern._pads`, `_door_field`); no name stones, only
      symbols. Eyes and loose bones removed. Fungus every ~22 m along each tunnel.
      Round 3 (same night): cold light shafts from the roof in rooms 0/2/4/6
      (`WallCavern._shaft`, SpotLight + additive cone `cave_beam.gdshader`), warm room lights
      1.8/30 m, real mushrooms (`CaveDressing.mushroom_mesh`) with lights, `CaveAir` gives the
      camera its own environment inside (dark blue-black fog, faded, instant on teleport),
      the maw: rock fangs from the crack sides and roof (`_maw`), black veils deep in the
      crack that fade out as the camera nears (`cave_veil.gdshader`), one pair of eyes high
      up shown only from 25 m+ outside (`FarEyes`). Doorway glow sits inside the passage.
      Round 4: ambient 0.16 so room shapes always read; one rock material for floor and
      walls with dust on up-facing faces (`cover_amount`; no floor/wall seam, no black
      blotches); pools removed; scree across the threshold (`_threshold`); boulders wrap each
      doorway's edge (`CaveDressing.wrap_doors`); beams soft and streaked under a ragged
      sky crack; maw fangs moved to the sunlit "Entrance" node so they read from the outpost.
      Round 5: fangs rooted 4 m into the crack walls, darker; CaveAir ramps in from the mouth
      and zeroes `fog_aerial_perspective` (Forward+ on the PC tinted the cave fog sky-blue;
      the cloud's GL renderer doesn't show that); dark vertex-alpha overlay across the
      threshold (`ThresholdShade`); roof sky slivers removed; lichen off. PC GPU shots: Remote
      Control in %TEMP%\wall-perf clone, tests/qa_shots.sh (see project file gates/).
      Rounds 6-7 (PRs 73, 81): fang root lumps only inside the cliff; stalagmites sunk;
      cover grain off (no floor dashes). Surface-nets triangles whose facing disagrees with
      the SDF side are emitted both ways (no holes in creases); MESH_VERSION 9 (bump it on
      any mesher/SDF change, the cached mesh is reused otherwise). Final cloud pictures:
      project files gates/cave-final/. No more renders on Noah's PC without his yes.
      Round 8 (PR 91): cave rock = the Wall's wall_rock shader (CaveDressing.wall_material,
      bounce_color used as a faint warm fill, haze off); floor_material() drops jointed blocks.
      Teeth and stalagmites from CaveDressing.spike_into (ribbed, flared, curved cones).
      Pictures: gates/cave-round8/. Close-up teeth can still read as blades.
      Round 9 (PR 95): brighter fill (bounce_color 0.26/0.28/0.32, DARK ambient 0.24/0.26/0.31,
      room omnis 3.2), fungus patch in every shaft room (own rng seed 5150, up to 26
      clusters, each with a teal/blue/green omni), floor = cave_floor.gdshader, door rocks
      pushed into the wall. Pictures + before/after strips: gates/cave-round9/.

   5f. **The inside of the cave was rebuilt (Dec 22)** as a modelled place with baked light:
      see "The inside of the cave" below. The mouth, the teeth outside and the
      gates' places are as before (Noah and the coordinator: keep exactly).
      Old note follows. **(was) the land rises toward the Wall** (Noah, Dec 19: "The land going
      towards the wall should slope up a bit, so from the outpost you get a good view of the
      wall, the reason the town exists"). Nothing of it is in the code yet: the Wall's foot
      is still at y 0. Gate thread: ask before relying on a height there.
      Plan: one static function, e.g. `scripts/outpost/rise.gd` `Rise.at(z)`: 0 south of the
      ring road (z -190), a soft S-curve up, level again for the last 25 m or so before the
      Wall (try 10 m in all, under 8 degrees), so whatever stands at the Wall is simply
      lifted by one constant. Keep `town_ground.gd` as it is, so streets and houses stay level.
      Everything now placed at y 0 that has to use it:
      - `outpost_builder.gd`: ground slab and its collider (lines 105-110 and about 354), the
        `_forest_floor` box (needs a real sloped mesh), ridges, Wall node, TunnelRock, shaft
        groups, `mouth`, `_paths` users, arrival point (about 376);
      - `wallwood_builder.gd`: trees, trunk and boulder colliders, undergrowth, trail stones,
        lamps; `wallwood_trails.gd`: ribbons, cairns, mushrooms, fireflies;
        `forest_floor.gd`: grass blades;
      - the climb (`story_outpost.gd` 463), the secret places at the Wall, people who walk the
        trails, and where you stand when you come back from beyond.
      Check: outpost_test, town_test, crossing_test, secrets_test, then walk a trail up.
   6. Final look in the running game: interiors and market goods (item 4 below), storm
      clouds and giants (item 5 below), long tests, night views, walk to the three giant bosses.
   7. **Plain shapes, sweep goes on.** Done: (forge hall and rune pillars: `scripts/beyond/hewn.gd`, sculpted
      masonry for any ruin; shelf jars: `TownWares.jar`). Look: `beyond_sites_shots.gd`.
      Also done: the Giant's Stair (broken basalt columns; its watchtower used to float,
      now stands on them; not yet walked: climb up and go in at the door, north side).
      Dec 21 (PR "Replace remaining plain shapes"): Millbrook rebuilt: three real
      `TownBuilding` cottages (rooms, thatch, chimneys) on hewn footings with steps, one
      roofless stone ruin, a stone tower mill (door, windows, gallery, thatched cap, tail
      pole, lattice sails: two canvas, two furled), split-rail fence with fallen rails, the
      town well, haystack, cart. Elder Tree crown is leaf sprays ("crown" plants via
      `TownProps.grow`), not green balls. Drowned Temple: sculpted idol faces
      (`town_ruins.gd` `_face`), clumped reeds with cattails, notched lily pads. Site rocks
      (`_rock`) are `TownProps.boulder`. Hay bales everywhere are soft tied straw
      (`TownDetails.hay`). `BeyondMats.commit_paced` now also places `tm.pot` / `tm.herb`
      (they were silently dropped before). Far grass: worn dirt patches fade out by 140 m
      in `terrain_pbr.gdshader` (the pale curls). Look: `beyond_sites_shots.gd --
      --only=Millbrook,TheElderTree,TheDrownedTemple` (views mill, lane, ruin, under, idol).
      Dec 21 (thread "Make secret places look special", second PR): Geode Crown rim = rock
      slabs (`_mon._piece` stone1/3/4 on `Monuments.cliff_material`; those models are thin
      0.3 x 1.25 x 0.25 spikes, so scale x/z up a lot); Drowned Temple tiers faced with
      `Hewn.wall` courses, steps of laid blocks, columns of `Hewn.chimney` drums (some
      fallen), lintel stones (material `Hewn.stone("mire")`); `TownFurniture.crate` = boards,
      edge battens, braces (one box shape); tavern notice board = boards, frame, hood.
      Hidden-cave doorways use `tm.hewn` with the region stone: `BeyondMats` now makes
      `<key>_cut` for its own stone keys too. Views: beyond_sites_shots "steps", "rim".
      NEXT: Ember Forge obsidian spires.
   8. Full test run and framerate check: the new ground beyond the Wall (PR 3's shader,
      never measured), a walking crowd in the new clothes, then publish.
   Small things: a sword on the hip passes through long coats; riding in long clothes was
   seen only on the courser; the Heart Tree was not seen at night; `weapons_test` was run
   for a few daggers only (use `--only=`, the full run takes over 7 minutes); GitHub still
   showed PR 3 as open although its changes are in `main` (it can simply be closed).
   Also promised to Noah: a short list of places to visit, and a list of free music and
   art to choose from (ask before any download, with name, source and size).

1. **TOP PRIORITY: loading screens** (partly done, paused Dec 19). The
   interactive loading scene must never freeze.
   - Done (`1233253`, `a9d0f2d`): `scripts/ui/loading/load_pace.gd`. Builders call
     `await Pace.rest("name")` after each piece; under a loading screen they
     give way after `BUDGET_USEC` (15 ms) a frame, elsewhere they still build in
     one call. Callers must `await` builders. `main.gd` and the outpost say
     `built` when whole (`Pace.done_signal(node)` for plug-ins), the land beyond
     `world_ready`. The curtain waits for `built` and 8 calm frames. The town
     cache is now a folder, one file per town child, read on threads.
   - Measure: `tests/load_stall_test.gd -- --only=select,new,continue,beyond
     --nodes --top=20` names the piece behind each gap. It fails above 50 ms,
     and still does. `LOAD_PACE=0` gives the old behaviour to compare.
   - Numbers (headless, PC busy, so rough; worst gap): cold outpost 14971 ms
     before; about 250-350 now with the save at about 100. Warm 4845 ms before,
     296 in the last run (22 gaps over 50 ms, 11.3 s load). Edits made after that
     run (ground parts, trails, terraces, secrets) are not measured. People will
     change when the new bodies land.
   - Dec 19, later: the last uncommitted edits (land beyond, castles, sites,
     isles, secrets) were cut off halfway: some callers did not `await`. Finished
     and committed; secrets, beyond, arch, castles and crossing tests pass, and
     `load_stall_test` now runs every load, beyond included, with no script
     errors. It still fails its 50 ms limit. Its worst gaps name what is next.
   - Not measured at all: the land beyond (out, back, after death) and any
     windowed run, so shader and upload gaps are unknown.
   - Tests: smoke, loading_flow, town, outpost, beyond, plants, housing, secrets,
     wall_free pass. crossing_test and death_home_test exit 0 but printed script
     errors (a freed player in `secrets.gd`, since fixed; and a beyond_sites.gd
     caught mid-edit): rerun both. intro_test was never run to its end (it needs
     over 200 s), nor people_test.
   - Dec 19 evening (cloud thread, branch claude/project-thread-izkera):
     - 1.3 s at the end of every beyond load: Secrets built all hidden places
       and stashes at once on `world_ready`. Now a place a slice; secret
       clearings and trail solving via `Pace.on_worker`.
     - 1.1-1.6 s "weapon model dagger" on outpost loads: really the cliff-climb
       trail + scenery (IntroDirector `_start_climb`, deferred). Now a row/leg
       a slice; the player is held still until `ClimbTrail.built`.
     - 170 ms "town cache: part": the town ground's 545x241 HeightMapShape3D,
       which Jolt turns into a triangle mesh (only square 2^n+1 maps stay
       height fields). Now ~70 square tiles (`TownGround.build_shapes`),
       CACHE_VERSION 7.
     - Also sliced: terrain biome bake + collision heights on a worker, near
       chunks, ground cover cells, Wall eyes/crows/storm/mist, isles.
     - Numbers now (headless): beyond hops worst ~100 ms; outpost worst
       ~160-210 ms.
   - Next (biggest first): ~140 ms on outpost loads right after the scene is
     added, with no script running (between `scene: add` and the first
     deferred call; native, maybe first-time font/glyph work for the HUD or a
     native deferred update); ~100 ms at the start of every hop (curtain
     `_build`/fonts); climb lanes/greenery tails (~110-145 ms, after their
     loops); `secret: shelf` ~60; `wall: foot mist` ~80; `terrain: collision`
     ~64 (Jolt height field build); "menu frame" ~66; town save cache ~60
     each (cold only). Then a windowed run for shader compile stalls.
     Tracing trick that found these: temporary `print("TRACE %d ...")` at
     `_ready`, deferred functions and after every `await`, compared against the
     gap's start time; Performance TIME_PROCESS does not see these.

**Earlier list (all done except a's finale and f):**
   a. **Eyes on the Wall**: removed (Noah: they flickered). The story's great eye
      still opens at the end of Act I, at `TheWall.great_eye_spot()`. `qa_parse` and
      `wall_free_test` pass. `story_test` hit a 300 s limit with no script errors
      but did not finish: run it longer. Finale not looked at.
   b. **Hand-carved stone walls**: done (Dec 19), see "Hand-carved stone, cliff
      wall and pottery" at the end.
   c. **Heart Tree roots**: done (Dec 19), see "Heart Tree, well and seated
      props" at the end.
   d. **The town well floats**: done (Dec 19), with every other outdoor town prop
      checked by `tests/props_seated_test.gd`. Same section.
   e. **PR 3** (gate ivy, moss, ground patches): merged on Noah's yes, Dec 19.
      **Flowing clothes** landed Dec 19: see that section.
   f. Then item 2's sweep.
   `bash tools/pull_shared.sh` brings what others pushed into this clone; run it
   before starting and before `publish.sh`.

2. **Geometric shapes into real models** (on `main`, partly done): see
   "Paused 2026-12-18" at the end of this file for what is finished, the
   sculpts waiting to be placed, and the rest of the sweep.
3. **Carvings and crystals**: done (0111d6a), see "Gate carvings, courts and
   crystals" at the end. Not looked at: the Geode Crown and Frozen Falls up
   close with the new crystals, and the hanging moss. The gate ivy is still
   tubes and blobs.
4. **Interiors and market goods**: taken in and committed ("Interiors: ..."),
   tests pass; paused by Noah on Dec 19 before the check in the running town.
   Nothing of this is left uncommitted. Next: photograph Lantern Way and a few
   shops in the real town with `tests/qa_shots.sh --scene=outpost`, compare
   frame time with 0111d6a, and load the town twice to see that goods come
   back right from the build cache. See "Interiors and wares" at the end.
5. **Storm clouds at the Wall**: done (Dec 19), see "The Wall itself". The
   back face now fades into the scene's fog like the hills.
   Paused by Noah on Dec 19. Nothing of this item is uncommitted. Cost measured
   at 720p with only the Wall loaded; not measured again in the full town or
   beyond. Still to look at: the back face at dusk and night.
   **Giants** (head, hand, sword, hammer, anvil, ice fall): looked at, head and
   hammer resculpted, placed in `beyond_sites.gd` through `_mon._piece()`.
   Materials are in `beyond_monuments.gd` (`stone_material`, `iron_material`,
   `ice_material`, `cliff_material`; shaders `monument`, `ice_fall`); `heaps()`
   makes dunes out of the land's own material. Look: `tests/sculpt_shots.gd` (seconds) or
   `beyond_sites_shots.gd -- --only=TheSunkenColossus,TheEmberForge,TheFrozenFalls`.
   Titan's bone warmed a little. `beyond_castles_test` passes; `beyond_test` and
   `quests_test` were cut off by an 85 s limit on a busy PC, so run them again, and walk
   to the boss and chest at each of the three sites. Frame time there not measured.
   **Ground patches beyond the Wall**: done (PR 3, merged Dec 19; frame time not measured yet)
   `terrain_pbr.gdshader` now picks rock/dirt from a blurred
   slope, slides noise by height, widens blend edges (0.6 near, 1.2 far), blends the
   two rocks at region borders and tints ROCK_ALT streaks toward the main rock.
   Renders checked: `tests/ground_shots.gd` (views ribs, p600, p600_low, glimmer;
   `-- --only=`). Orange cliff smears at Glimmer and Titan's Ribs are gone. Some
   blocky dark smears on slopes remain; they look like sun shadow aliasing
   (beyond_atmosphere.gd shadow splits), not the terrain shader.
   Same branch, next commit: hanging moss on Mirefen dead trees was lit from below
   and tinted by the dark bark instance colour (read as black flags); plant_mesh
   `_hang` normals now lean up, and plant_card_body lifts layer 9 (MOSS) x2.4.
   Gate ivy (shaft_gate `_ivy`, `_leaf`, `_flower`, `_moss_drape`) is now a thin
   stem with cupped, lobed two-sided leaves and a cornice clump; mire gets
   strand drapes. Renders: `shaft_gate_shots.gd -- --only=verdant_ivy,...`
   (new `<region>_ivy` views), `ground_shots.gd -- --only=geode,geode_close,
   falls_a,falls_b,mire`. Geode Crown and Frozen Falls crystals checked: fine.
6. **Wall rock**: done. `claude/wall-rock-1797655423` is already in `main`.
7. **Characters and armour redesign**: done (Dec 19), waiting for Noah's eye.
   See "Characters and armour, second design" at the end; it replaces what the
   older sections say about how bodies, cloaks and armour are built. Riders
   were only looked at sitting still on the courser. Not looked at: the new
   people in the full running town.

Already in the game, worth a look in play: your own pack stays where you died
(beacon, map marker) and kills give off light instead of bags
(`scripts/combat/loot_bag.gd`, `fallen_pack.gd`).

## Ways through the land beyond (Dec 21)

Noah: the first area was a closed bowl. 10 of the 16 arrival points were walled in. Now every
gate, landmark, valley and big plateau joins up on foot.
- `BeyondWorldGen` (VERSION 11): escarpments ease into slopes every few hundred metres, then
  `_carve_passes()` cuts the baked ways in `scripts/beyond/beyond_passes.json` into the heights.
- After changing terrain formulas, `BeyondTravel.SPAWNS` or `BeyondLandmarks.SITES`, re-bake (needs numpy, scipy):
  1. `python3 tools/bake_beyond_passes.py <godot>`
  2. `godot --headless --path . --script res://tests/trails_test.gd -- --bake --no-mobs`
  3. the same tool with `--trails` (eases ground where a trail is still too steep), then step 2 again.
- Checks: `tools/bake_beyond_passes.py <godot> --check` (whole map), `tests/open_land_test.gd` (bodies with
  real physics walk every trail both ways, about a minute).
- Caches (heights, sites, trails, map) include `BeyondWorldGen.passes_key()`, so a re-bake is never hidden by an old one.
- Gates get their final facing in `Beyond._make_spawns`; trails start 24 m in front of the gate's crag.
- Level gate courts: arrival points are settled in the generator (`gen.arrivals`: name -> [position, yaw]) and
  `_level_gate()` flattens the ground there (`GATE_PAD`), 0.2 m under the paving, so no ground cuts through a plaza.
- Far-side gates carry no words, no name stone and no crest (Noah): only symbols carved along the edges.
- `beyond_arch_test` reports the seals of locked gates as blocked mouths (test older than the seals).

## Asset cleanup (Dec 20)

- Audit result: almost every asset is used. Most are loaded by a name built at
  runtime, so a plain grep calls them "unused" when they are not: armour
  meshes `models/people/<set>_<slot>_<sex>.res` and icons
  `art/items/icons/<id or icon_of>.png` (checked against ItemCatalog and
  LootCatalog: every icon and mesh is used), `audio/combat/` (whole folder
  loaded by CombatSounds), `audio/music/<region>_<day|night>.ogg`,
  `models/beyond/<name>[_shape].res`, `art/shaders/<key>.gdshader` (TownMats),
  `scenes/characters/materials/<class>_*.gdshader`, the VRMs. Check those
  patterns before deleting anything.
- Deleted (nothing loaded them): `art/materials/classes/` (old class presets),
  `art/materials/{cliff_warm,ice,sand,snow,foliage_*,terrain_highlands_snow}.tres`,
  `art/shaders/toon_liquid` and `toon_void` (only those presets used them),
  `scenes/wall/materials/wall_eyes.gdshader` (eyes removed Dec 19),
  `scenes/ui/menus/game_menu.tscn` (main.gd uses `GameMenu.new()`).
- Icons are NOT atlased: 368 icons, 9 MB, loaded by path in many menus; the
  gain is too small for the risk.
- Cloud import cache (`/mnt/project-files/cache/godot_import_cache.tgz`) held
  ~12,000 stale imported .ogg files from old voice clips (now `.vpack`).
  Pruned: `.godot/imported` went from 361 MB to 140 MB. To prune again, keep only
  files named in the `dest_files` of the repo's `.import` files.

## Rustic wood (Dec 20, `town_surface.gdshader` `pat_rustic`)
Noah: wood looked like a modern hardwood floor; wanted trees cut down and forced to work, every piece different, shapes unchanged.
- Pattern 2 (planks) now draws `pat_rustic` unless the material sets `rustic = false` (bark keys keep the old even strips).
  Boards: uneven widths with wavy edges, long boards with off-square ends, uneven shrinkage gaps, cupping, worn arrises,
  sawn growth rings (irregular spacing, arches where the pith ran close), knots the rings swirl round (some fallen out),
  drying checks from the board ends, pit-saw marks, two forged nails at some ends with rust bleeding down, grey weathering
  (`silver_amount`, 0.45 outdoors via PATTERN_WEATHER, 0 indoors via INDOOR), raised grain outdoors.
- Hewn timbers: `TownMesh` adds `TownMesh.SOLID_WOOD` (6144) to U on grain faces whose short side is under 0.6 m, thin grain
  lathes (circumference < 1.6 m) and grain tubes; the shader takes U > 4000 as "one piece": no boards, adze facets in patches,
  checks every ~23 cm, a timber's id drifts along it (never feed it to hashes). Kept small so UVs stay sub-millimetre precise.
- Every object gets its own trees: UV offset hashed from NODE_POSITION_WORLD.
- Signs: see "Signs, worn and readable from afar" near the top. Material option `slab` (shader uniform) forces one piece of wood.
- Hand-cut letters (Noah: "too clean"): Carving looks in HAND_CUT (wood, dark_wood) get a re-cut letter mesh: every edge
  split every 4 cm (TextMesh meshes are INDEXED, expand by ARRAY_INDEX), each triangle fanned from its middle, every point
  moved by `_wander` (whole letters lift, lean and resize; strokes wobble). Keep the fast wobble slow (freq ~4.5) or the
  caps and walls split differently tear apart. carving.gdshader `hand` adds chisel facets, pale torn fibres at the rim,
  gouged floors and patchy gilding. ~1.7k triangles a letter, meshes cached per line.
- Test: `tests/wood_shots.gd` (renders wood_wall/close/beams/post/sign/signpost/floor/shed, ~7 min on lavapipe; hangs at quit, shots are saved).

## Every town building has its own character (Dec 21, `scripts/outpost/town/town_character.gd`)

Noah: "each one has its own personality, based off what it is". All 40 buildings have a
`trade_look` in their spec; `TownCharacter.build()` picks one function per building (baker's
brick oven and pretzel, armoury as a small keep, domed baths, tavern cask, armillary tower...).
The 18 cottages got owners: `TownBuilder.FOLK` (fisher, gardener, woodcutter, mushroom house,
beekeeper, potter, quilter, stargazer, dove keeper, candle maker, cider maker, adventurer,
musician, painter, stone carver, hunter, cat lady, clockmaker), given out in order. Lily's
shop only got a garland; leave the rest of it alone.

- Spec keys: `trade_look`, `roof_form` (gable, flat, hip, terrace, steps; "open" for round
  ones), `gable_front`, `stack` (chimney size), `yard` (metres of props on the side
  `yard_side()`; TownBuilder keeps lamps, trees and ruins off it), `blind_yard` (no windows on
  that wall), `green`, `hood`, `banners`, `vane`, `turret_roof` ("" = open top).
- `b.tm` = shell, casts shadows. `b.trade` = props, no shadows, hidden beyond `TRADE_RANGE`
  (150 m). `_emblem(b)` gives the spot for a sign over the door; add the look to
  `TownBuilding.OVER_DOOR` to leave out the window there. `_spin()` for things that turn.
- `TownMesh.gable_roof`: gable walls now follow the roof's curve (they used to show through
  the roof as a pale stripe).
- `tm.flame` draws one card: use about 0.7 m or more, smaller ones can't be seen by day.
- See one building in seconds:
  `tests/building_personality_shots.gd -- Bakery,Cottage03 --out=DIR [--back|--other]`.

Cost, new town against old from the same spots (`tests/town_cost.gd`, draws / million tris):
Lantern Way 5208/15.8 against 5566/18.7, market 4657/17.5 against 4817/18.9, plaza 3673/14.6
against 3897/16.3, east side 5118/16.5 against 5134/17.4. town_test 40/40 and the first-night
walk pass. apothecary_test "no second Lily" depends on timing (merchants appear on a 0.5 s
timer) and fails on main as well now and then.

## Doors (Dec 22, `scripts/outpost/town/doors/`)

Noah: "openable/closable and decorative, each house door slightly different, Lily's completely unique."
- `door_designs.gd`: `LOOKS`, one design per `trade_look` (arch shape, how the boards are laid, paint, carved picture, border, hinges, handle, extras such as the cats' flap). A house with no entry is rolled from its name. `door_mesh.gd` cuts the pieces. Backs (`_inside()`, since Dec 30) are as finished as the street side: stiles and rails, carved belt, the house's picture, one of four lower fields, lock, bolt, the same handle at the same height. `DoorMesh.face_inside()` turns the joiner round; draw there as if from the street.
- `town_door.gd` (`TownDoor`): frame + one or two leaves on hinge nodes, saved in the town cache. `TownBuilding._hang_doors()` makes them after the furniture, so each knows how far it can swing. Leaves swing away from whoever opens them.
- `door_keeper.gd`: one node on the root, made by the first door. E prompt through OutpostHosts (priority -1: people come first) and QuestBeyond; running at a shut door pushes it open without a stop (see Pushing); townspeople open doors they walk up to; doors shut when nobody is near.
- A shut door is on physics layer 20 (`TownDoor.LAYER`); only the player's mask has it, so NPCs and old walking tests are never blocked.
- Look: one material (`art/shaders/door.gdshader`), one draw a leaf, a plain stand-in past 34 m. Carvings: `tools/sculpt/door_motifs.py` -> `art/textures/doors/` (icons from game-icons.net, CC BY 3.0: keep the credit; the planet is our own, its ring clear of any circle so it never reads as a Poké Ball). Sounds: `tools/sfx/doors.py`.
- Lily's: her teal and gold pairs are parts of her house model (`tools/lily_house/ground.py` door_leaf; `DoorFrontL/R`, `DoorBackL/R`, resting open). `ApothecaryHome._doors()` hangs them with `TownDoor.adopt()`, which takes leaves modelled elsewhere and swings them one way only: front pair into the shop, back pair out to the garden. The sign of each turn decides which way round it goes; the wrong one sweeps through the wall and still ends up right, so check a half-open picture (`tests/lily_rooms_shots.gd` views shut, ajar, door, shut3, ajar3, garden). The front pair rings the shop bell. The garden pair is held at 140 degrees, clear of the wall's stone foot (third number in a turn), and `_door_head()` fills the square hole over its round heads.
- Anything that feels ahead for a walker with a ray must leave out `TownDoor.LAYER`, or shut doors look like walls to it (GuideBrain._free and Adventurer do).
- Pushing (Dec 30, Noah: a bit of resistance, no wait, a hand out by the handle): `DoorKeeper._push()` sends the hand out 0.3 s ahead (`PoseDriver.push(side, spot)`, both hands for a pair, none if both are full), opens the door at arm's length (`ARM`), and `Adventurer.door_drag` cuts the pace to `HEAVY` and gives it back over `GIVES` seconds: those two are the resistance. `TownDoor._clear_of()` keeps the leaf an arm ahead however fast they come. Doors that only swing towards you start sooner. Check: `tests/door_push.gd` (15 s; also takes pictures).
- Nothing may hang where an open leaf goes: `tests/door_fit.gd` (headless, 60 s) measures every town door and the manor at three sizes, and takes pictures with `--dir=`. Windows beside a manor door keep `SHUTTER_CLEAR`. A roof butted against a wall must end inside it (the manor porch once showed in the hall as a dark arch).
- Tests: `tests/doors_test.gd` (headless, 40 s), pictures of every design: `tests/door_gallery.gd` (15 s).

## Lit windows and bedtimes (Dec 21, `scripts/outpost/town/town_hours.gd`)

Noah: windows were too bright, and at night some people should be asleep. `HOURS` gives every
`trade_look` its evening (first and last window dark, up again, share of empty rooms). The hours
of each window sit in the vertex colour of its "pane" glass; `town_surface.gdshader` compares
them with `glass_time`, which DayNight sets. No extra draws or nodes. White (or no colour) = lit
all night, so glass built elsewhere just stays on. Call `b.light_window(ground)` before each new
"pane" box. Lamps inside a sleeping house go down to `DayNight.ASLEEP` (node meta `town_bed`).
Brightness: `WINDOW_NIGHT` in day_night.gd; much above 2.3 the bloom eats the lead lattice.
See one house at an hour: `tests/building_personality_shots.gd -- Tailor --hour=22.6 --out=DIR`.

## Spawn at the Lookout, wake in the Moonwell (Dec 20)

- Every load of the outpost starts in the middle of the Lookout (`main.gd` LOOKOUT_SPAWN, TownBuilder space (0, 0.6, 36.5)), facing the view. Lily (apothecary) still starts at her door. Falling off the cliff also puts you back there.
- Death sends you to the Moonwell (`scripts/combat/moonwell_wake.gd`, MoonwellWake). Died in the outpost: fade to black, revive, lie in the pool. Died beyond: `woke_after_death` flag, `main.gd` reads it with `Combat.peek_meta_flag` before building and starts the wake once the curtain lifts.
- The motion is PoseDriver's "wake" sequence: `begin_wake()` holds you lying on your back; `release_wake()` plays a ~9 s keyframed timeline (WAKE_KEYS, smoothstep between keys): gasp with the head lifting, up onto the elbows, push up to sitting, five coughs with a hand at the mouth (small spring kicks, heavy breathing between), forearm on the knee for a breath, feet under you, stand. Thigh X in the WAKE_* poses is the leg's world angle (rig tilt taken off), so legs stay on the ground. Controls are held until it ends.
- Sounds (Dec 21, Noah: synthesised ones were too loud and fake): real recorded coughs and an inhale per sex in `audio/foley/moonwell/` (Coswara dataset, CC BY 4.0, credit in its CREDITS.md), played at about -15 to -17 dB; the splash comes as you rise onto your elbows.
- Checks: `tests/moonwell_wake_shots.gd` (rendered: spawn + wake frames; `BEYOND=1` headless: die beyond, wake in the well), `tests/anim_shots.gd -- --only=wake`.

## Sealed gates and fast travel (`scripts/beyond/gate_locks.gd`, Dec 20)

Noah's idea: on arrival only one of the 16 gates works. Go through it, find the
others beyond the Wall, beat the wardens keeping them, walk through to unlock.
- `GateLocks` (static): per-spawn state in `SaveGame.extra["gates"]`:
  none (hidden from maps) -> `found` (came within 140 m, shows "sealed") ->
  `broken` (wardens dead, seal gone) -> `open` (walked through). `FIRST_GATE`
  = `glasswind_steppe`, always open, because the story's first trip
  (`MainQuest.CAMP_SPAWN`) uses it. Old saves: only that gate open.
- `GateSeal`: glowing ward (shader `scenes/beyond/materials/gate_seal.gdshader`,
  arch-shaped, unshaded additive, one quad + light) with a solid body and a
  touch message. Outpost: `main.gd._seal_if_locked` puts one (warm orange) in
  each sealed shaft mouth at runtime, not in the cached town. Beyond:
  `beyond.gd._make_way_back` puts one (blue) in each sealed arch except the
  one you arrived by.
- `GateWardens` (beyond, after MobSpawner): within 190 m of a sealed gate a
  band gathers in its forecourt: the region's toughest monster as an elite
  leader plus a pack (MobSpawner.poi_keepers "shrine" + "camp"), land level
  +2, stay_put. All dead -> seal breaks. Leaving past 380 m disbands it.
  With `--no-mobs` seals break when you walk up (25 m).
- Walking into any arch now returns you by THAT gate's shaft (`_go_home(spawn)`
  sets `last_spawn`) and opens it; the outpost flashes that it is open.
- `BeyondTravel.enter` refuses sealed gates (sends you to FIRST_GATE).
- **Since Dec 31 (Noah): travel is chosen on the chart, not from a list of names.** Pins with `"to"` (a gate's
  spawn, `&""` = your manor) and `"why"` (reason it can't be used now, or "") are clickable in `map_tab.gd`
  `MapView`: a click within 20 px, a drag never counts; controller / arrow keys step from arch to arch, A goes.
  Test: `tests/map_travel_test.gd`.
- Fast travel, map tab "Fast travel" section: in the outpost, any open gate
  (`BeyondTravel.enter`); beyond, only while within 35 m of an open gate
  (`beyond.gate_at_player()`), to another open gate (`beyond.fast_travel`,
  a fade and `_place_player`, no reload). Never beyond -> outpost.
  Only open gates show on the maps, minimap and compass; the way home is named
  after the nearest one (`GateLocks.nearest_open`; Noah, Dec 30).
- Test: `tests/gate_locks_test.gd` (headless).
- Shaft positions (Noah, Dec 20: "scattered, no signs, players memorize"):
  `OutpostBuilder.SHAFT_XS` = -248, -226, -188, -167, -112, -52, -18, 4, 40,
  62, 118, 139, 171, 192, 221, 248 (x on the Wall face, z = WALL_Z -300),
  west to east in the order of `_spawns_west_to_east()`. Everything follows
  them (Wall holes, tunnel rock, ring road, trails, town cache key, the
  secret crack between the 5th and 6th). Ring-road signposts removed. The
  outpost map lists only shafts whose gate is open. For the forest
  and town blending (PC thread): keep ~13 m clear in front of each mouth.
- Ideas not done: a seal-break sound and burst, a sealed icon on the map,
  blocking outpost fast travel during a duel.

## Project basics

- Godot 4.8, Forward+, Jolt physics. Main scene: `res://scenes/ui/title_menu.tscn`
  (title screen); New Journey goes to character select, then `res://scenes/main.tscn`.
- The game: a safe outpost on a plateau between a cliff edge and a huge rock
  Wall. Shafts through the Wall lead to the land beyond (full PvP, loot).
  Other players are NPC stand-ins for now (`scripts/characters/npc_brain.gd`).
- Look and materials: read `art/STYLE_GUIDE.md` first.
- Headless tests: `godot --headless --path . --script res://tests/<name>.gd`.

## The outpost (`scenes/outpost/`, `scripts/outpost/`)

Everything on the plateau is built in code at load (a `@tool` script, so it
also shows in the editor). Nothing is saved into the .tscn: to change the
outpost, edit the scripts.

- `outpost_builder.gd` (`OutpostBuilder`): the plateau rock body, side
  ridges, the Wall and its 16 shafts, the Wallwood forest and its trails, the
  SafeZone, and `_build_town()`, which adds the town. Key numbers: cliff edge
  z = +40, Wall face z = -300, plateau x = -270..270, ring road z = -190,
  north is -Z. The Wallwood and everything north of z = -186 belong to the
  Wall thread.
- 16 shafts across the Wall, west to east (`SHAFT_NAMES`), each to a different
  spawn in `BeyondTravel.SPAWNS`. One forest trail per shaft starts at a
  signpost on the ring road. `ShaftEntrance` deep in each tunnel; `main.gd`
  fades and calls `BeyondTravel.enter`. Coming back, `OutpostBuilder.return_point`.
- Test: `tests/outpost_test.gd` (16 shafts, 16 destinations, walks 4 trails).

### The town (`scripts/outpost/town/`, `scenes/outpost/materials/`)

`TownBuilder` (node "Outpost/Town") builds everything between the cliff and
the ring road. The header comment in `town_builder.gd` has the map.

- Ground: `TownGround` bakes two 1 m grids: how flat the ground must be
  (roads, buildings, plazas stay at exactly y = 0) and a paint mask (R dirt,
  G cobbles, B flagstones, A wet banks). Height = gentle noise hills x (1 -
  flat) minus the stream carve. Hills fade to 0 at the cliff lip and north of
  z = -186. The mesh is 2 m, collision a 1 m HeightMapShape3D.
  `town.ground.height(x, z)` gives the ground height anywhere in town.
- `town_ground.gdshader` paints grass (patches, tiny flowers), worn dirt,
  cobbles and flagstones from the mask with frayed, noisy edges.
- Roads are Catmull-Rom splines (`_define_roads()`): Lantern Way (market
  street), Cliff Walk, Forge Lane (west), Hearth Lane (east), north lanes,
  hamlet loops, the ring road (passes exactly through every trail start).
  `nearest_road(p)` and `road_point(name, s)` are handy for placing things.
- The stream runs from the Moonwell spring (68, -178) south-east and falls
  off the cliff at x = 140. Bridges are placed automatically where roads cross it.
  `TownBuilder._plan_bridges()` centres each on the crossing before the ground is
  stamped, and `TownGround.stamp_abutments()` fills the bank in again under both
  ends, so a road may cross at a slant without a corner hanging over the water
  (`tests/bridge_test.gd`, 7 s). Ground with stream in it uses the 1 m grid.
- Buildings: `TownBuilding.build(parent, spec)` makes one enterable building
  from a spec (see the header of `town_building.gd` for keys). Real doorway
  on local +Z (no collider in it), furnished interior per `kind` (home, shop,
  tavern, inn, smithy, armory, runesmith, apothecary, bunkhouse, bath,
  cartographer, vault, stash, chapel, warden, exchange, bakery, tailor,
  stable), warm interior light, jettied upper floors, sagging roofs with
  flared eaves, timber framing, quoins, shutters, flower boxes, ivy, crooked
  chimneys with smoke, turrets with bent witch-hat roofs, hanging signs.
  Only buildings at least ~9 m wide get walkable stairs (the inn does); other
  upper floors are lofts you see from outside.
  Specs live in `TownBuilder._building_specs()`: give a rough centre `at`
  and the builder turns it to face the nearest road at a tidy distance.
- `TownMesh` batches a whole building into one mesh (one surface per
  material) and one StaticBody3D. UVs are in metres, which
  `town_surface.gdshader` uses to draw masonry, planks, shingles, cobbles,
  thatch, plaster, brick, flagstones and slate, with a small bump.
  `TownMats` is the one place materials come from (keys like "stone",
  "plaster_rose", "shingle_plum", "boards_blue", glows like "lantern",
  "rune", "spring").
- `TownFurniture`: tables, chairs, beds, bunks, shelves (books, potions,
  goods, jars), counters, fireplaces, chests, cauldrons, anvils, weapon racks
  (blades, axes, hammers, staves; no modern weapons), lanterns, pews...
- `TownProps`: trees (oak, blossom, autumn, gold, silver, poplar, pine),
  bushes, rocks, mushrooms, lamp posts, bunting, fences, market stalls,
  well, tents, campfires, bridges.
- Magic and life: the Heart Tree and the Shrine of Accord (floating crystal,
  spinning rune rings) on the plaza, the
  Moonwell with standing stones and motes, chimney smoke (`TownFx`), windmill
  sails (`TownAnim`).
- Places: Market (14 stalls + bakery, apothecary, scribe, fletcher),
  plaza (Loot Exchange, The Last Hearth inn, runesmith), forge quarter
  (Emberforge, Wallstone Armory, Stash House, training yard, duel ring,
  windmill), east (bunkhouses, The Ledge tavern, Steamhollow baths),
  north (Cartographer's tower, Relic Vault, chapel, stables, warden lodge,
  Moonwell), two wanderers' camps, 18 cottages, 4 watchtowers, cliff wall
  with the Lookout and the arrival trailhead.

Markers for the intro and NPCs (Marker3D under "Outpost/Town/Markers"):
- `OutpostArrival` (x = -70, on the cliff lip where the climb tops out, facing
  into town; ClimbGate closes the cliff wall there, see "The cliff edge is guarded").
- group `inn_markers`: InnDoor, InnkeeperSpot, FirstNightBed,
  FirstNightRoomDoor (Room 1 upstairs in The Last Hearth; doorway open, no
  collider). Also InnStairsFoot and InnUpstairs for walking there.
  `town.inn_info()` returns the same as a dictionary.
- group `tour_stops`: TourMarket, TourShrine, TourDuelRing, TourExchange (at
  the Loot Exchange counter), TourWallGate, TourInn.
- group `npc_spots`: "<Building>_Shopkeeper" / _Barkeep / _Appraiser / _Warden
  behind each counter. group `building_doors`: "<Building>_Door".

Tests: `tests/town_test.gd` (headless: walks into all 40 buildings and does
the inn door -> stairs -> first-night bed walk), `tests/town_shots.gd`
(renders views to `user://shots/town_*.png`; needs a renderer).
Build cache: the town takes ~3-4 s to build from scratch, so after a build
`TownBuilder` packs its whole subtree into `user://cache/town_<key>.scn`
(~12 MB) and later loads that instead (~0.5 s, including the road/ground
layout that is always recomputed). The key hashes every script in
`scripts/outpost/town/`, `outpost_kit.gd`, `art_style.gd`, the seed, grass
density, shaft positions and the building specs, so editing any of those
rebuilds automatically; shader edits need no rebuild (shaders are referenced,
not baked). Loaded meshes are relinked to the shared `TownMats` materials by
surface name. Building results (`door`, `markers`) live as node meta
(`town_door`, `town_markers`); moving parts as `town_anim` meta, picked up by
`TownAnim.rescan()`. `town.cache_status` says "built" or "cached";
`use_cache = false` turns it off; bump `CACHE_VERSION` to force a rebuild if
you change a build step outside the hashed files.

Surfaces and weathering (`town_surface.gdshader`, Dec 2026 polish): every
pattern now has fine detail inside each stone/board/tile (chisel pits, wood
fibre, trowel strokes), chipped pale edges, moss in joints and on ledges,
lichen spots on roofs and old stone, rain streaks down walls, hairline
cracks, nail heads on boards, and worn plaster that shows brick underneath.
All of it fades with distance. Defaults per pattern are in
`TownMats.PATTERN_WEATHER`; a key can override any uniform, and keys marked
`"indoor": true` (floors, furniture wood, straw) stay clean. Pattern 11 is
leaded glass: "pane" and "pane_cool" are now diamond-paned windows that
reflect the sky by day and glow through the panes (emission). `TownMesh.box`
runs wood grain along the long side of posts and beams (`TownMats.is_grain`).

Exterior details (`town_details.gd`, `TownDetails`, called from
`TownBuilding._details()` / `_round_details()`; own RNG so they never
reshuffle the rest): ridge capping and finials (crossed horns, turned
posts, stone pinnacles), weathervanes (fox or bird), a bell cote on the
chapel, drainpipes into rain barrels, door hoods, hanging baskets, door
pots, flower clumps along foundations, stone lintels/keystones/sills on
stone walls, iron bars on vault and stash windows, iron wall anchors,
swallow-tail banners on public buildings, herb bundles on the apothecary,
a shield plaque on the armory, telescope at the cartographer, and trade
clutter by the back and side walls (woodpiles, crates, barrels, hay with a
pitchfork, flour sacks, cart wheels, brooms, a grindstone and iron bars at
the forge). Fast check without the whole town: `tests/building_detail_shots.gd`
(renders 6 buildings in ~25 s to `user://shots/bld_*.png`).

Ideas not done yet: shop/stash/lodging interactions at the counters and
beds, NPC schedules using the npc_spots markers, night lighting (all the
lanterns and windows already glow).

## Characters and classes (`scripts/characters/`, `scenes/characters/materials/`, `scripts/ui/`)

Bodies, clothes and armour were redone on Dec 19: see "Characters and armour,
second design" at the end.

Five classes, each male or female, on one shared humanoid body. No
races, no skin or face options: the class material and cloak are the identity.

| id | Name | Body | Starter cloak |
|---|---|---|---|
| `shadow` | Voidborn | obsidian void with depth (nebula + stars), glowing violet outline | Veil of the Hollow: hood, hem dissolves into smoke and embers |
| `life` | Verdant | plant fibre, bark, moss, glowing leaf veins | Bloomcloak: shingled leaves, leaf ruff, blossoms, falling petals |
| `metal` | Argent | brushed silver in fitted sections with seams | Aegis Mantle: silver plate cape, standing collar, pauldrons, gold trim |
| `water` | Tidebound | see-through refracting water, drifting caustics, ripples | Tidecloak: falling-water sheet, wave collar, foam hem, drips |
| `dragon` | Wyrmkin | crimson scales with ember light in the cracks, brow horns | Wingmantle: wing membranes on bone ribs, horn pauldrons, embers |

How it fits together:

- `class_catalog.gd` (`ClassCatalog`): ids, names, descriptions, accent colours.
- `character_look.gd` (`CharacterLook`): builds the body (all procedural, no
  imported models), class details (eyes, horns, sprouts, visor) and calls
  `CloakBuilder`. It animates itself from its parent's `velocity`: idle
  breathing, walk/run cycle, lean, jump pose, landing squash, cloak streaming.
  Body proportions per sex are in `CharacterLook.DIMS`.
- `character_meshes.gd`: lathe mesh generator. Every vertex stores its rest
  body-space position in CUSTOM0 so the shaders paint one continuous pattern
  across separate limb meshes.
- `cloak_builder.gd`: one function per class cloak. Cloaks use UV.y = 0 at
  the shoulders and 1 at the hem; shared sway is in
  `materials/cloak_common.gdshaderinc` (`move_speed` uniform set by the look).
- `character_materials.gd`: loads/caches materials and sets the per-class
  values for the shared toon lighting (`art/shaders/include/toon_lighting`)
  plus the art outline. Shaders: `scenes/characters/materials/*.gdshader`.
- `Adventurer` (player and NPCs) now builds a `CharacterLook` in `_ready`.
  Exports `class_id` and `sex` ("random" or empty = random, which NPCs use);
  the player sets `use_player_choice` and reads `PlayerChoice`.
- Select screen: `scenes/ui/character_select.tscn` (reached from the title
  screen); it stores the pick in `PlayerChoice` (static, no autoload) and loads
  `scenes/main.tscn`. Running `main.tscn` directly gives a Voidborn male.

Armour later: attach meshes to `look.get_slot("head" | "chest" | "back" |
"hip" | "hand_l" | "hand_r" | "foot_l" | "foot_r")` and call
`look.set_cloak_visible(false)` when chest armour replaces the cloak.

Tests (need a renderer, not headless): `tests/character_lineup.gd` (all ten
looks in a row), `tests/character_closeup.gd -- <class> <sex>`,
`tests/character_select_shot.gd` (select screen, then running in game).

Not done yet: real skeletal rigs (limbs are pivots, fine for now), combat
poses in the Expedition 33 style, armour meshes, saving the choice.

## Sunken places in the town (the Sunken Court)

- `TownLevels.PITS` digs them. The far land's mountain top runs on under the whole town, so it is kept
  `CliffVista.UNDER_TOWN` lower there; it used to lie 2 m down and covered the court's floor. After digging deeper,
  or changing that mesh (bump `TERRAIN_VERSION`), run `tests/under_town_test.gd`.
- `TownBuilder.route` leads in and out of a pit by its stairs (`tests/sunken_court_test.gd`). Anybody who walks in
  town must use it, not a straight line.
- Name tags are solid (`ALPHA_CUT_DISCARD`) under FSR 2 and grow instead of fading: FSR 2 smears see-through text
  into two copies when the camera moves. Other `Label3D`s in the world still have that fault.

## The view off the cliff (`scenes/vista/`, `scripts/vista/cliff_vista.gd`)

Pure backdrop: the land far below the cliff that nobody can ever reach. No
collision, no gameplay. Instanced in `main.tscn` as `Vista` at (0, 0, 40),
i.e. origin on the cliff edge, +Z pointing out over the drop.

- Everything is built in code at runtime by `CliffVista`. The big terrain mesh
  (polar grid, dense near the cliff, ~100k vertices out to 24 km) is built on
  a worker thread and cached to `user://vista_terrain_v*.res`, so it pops in
  after a second or two on first run and instantly after. Bump `CACHE_VERSION`
  or change `world_seed` after editing the height function.
- Layout (bearing 0 = straight out, + = to the player's right):
  Frost Teeth (icy peaks, left, -80), Greenvale (valleys, forests, lakes,
  -26), Glimmerreach (teal hills, violet pinnacles, glowing seams and crystal
  spires, +20, with one 1.5 km "hero" spire at ~11.5 km), Ember Spires
  (terraced red dry ranges, right, +68), and a hazy rim of ranges at 15-23 km
  closing the horizon. `region_at_bearing()` returns the name.
- Our own mountain: the vista builds a cliff that wraps the plateau rectangle
  (`plateau_half_width` 270, `plateau_depth` 340; the outpost ground box
  must stay inside it) and flanks with buttress ridges falling ~2.5 km.
- Extras: one water plane at `water_level` (lakes/rivers are where land dips
  below it), a cloud sea at -1050 and valley mist at -2250 (transparent planes),
  7 floating islands with waterfalls (they bob slowly), crystal spires
  (MultiMesh), 4 flocks of great birds circling (animated in the shader).
- Shaders in `scenes/vista/materials/` share `vista_common.gdshaderinc`
  (haze, sun direction, cloud noise, cloud shadows). Terrain uses the shared
  toon lighting include from `art/`.
- Fog: scene fog would hide anything past ~4 km, so vista materials use
  `fog_disabled` and do their own aerial perspective (power-curve haze, denser
  low down, coloured from the sky's `horizon_color` blended with the
  environment's `fog_light_color`). `_sync_with_scene()` re-reads the
  WorldEnvironment and the first DirectionalLight3D every second, so the vista
  follows whatever environment the art pass sets.
- The vista raises the active camera's `far` to 30 km (`camera_far`), since the
  player camera ships with 2 km.
- Look test (needs a renderer): `godot --audio-driver Dummy --path . --script res://tests/vista_shots.gd -- --main`
  saves six views from the cliff to `user://shots/vista_*.png`. Without `--main`
  it uses a stand-in plateau. `--hide=CloudSea,ValleyMist` and
  `--set=haze_density=0.0` help when tuning.

Ideas not done yet: day/night (haze and cloud colours already follow the
sky), distant weather (rain curtains, lightning over the Frost Teeth), a
dragon or other huge creature that occasionally crosses the view, trees as
impostors on the nearest flanks, real names for the regions.

## Title screen, settings and save (`scenes/ui/title_menu.tscn`, `scripts/ui/`)

The title screen is now the project's main scene. Flow:
title -> New Journey -> class select -> `GameFlow.begin_new_game()` -> intro
(`res://scenes/intro/intro.tscn` if it exists, else `scenes/main.tscn`).
Continue loads the character played last and goes to the outpost (or back into
the intro if `intro_done` is false); Load Journey lists them all. Esc on the class select returns to the title.

- `title_menu.gd`: menu (Continue and Load Journey only when a save exists, New
  Journey never replaces a save, Settings, Quit). Keyboard, mouse and gamepad; hover
  focuses, so the gold diamond always marks the current entry. Fades in/out.
- `title_backdrop.gd` (`TitleBackdrop`, a CanvasLayer at layer -10): the
  living painting behind it (Dec 20 redesign). It shows Noah's painting of the
  outpost on its cliff beneath the Wall at dusk (`art/loading/lantern_night.jpg`,
  mirrored so the Wall's dark face sits behind the menu) through
  `art/title/title_painting.gdshader`: 2.5D mouse parallax and slow drift,
  twinkling stars, flickering windows with a warm halo, mist rolling over the
  sea of clouds, cloud wisps, a breathing sunset, the odd shooting star,
  vignette and grain. Lantern motes (CPUParticles2D) drift up on top. The
  shader reads `art/title/title_masks.png` (R depth, G stars, B windows,
  A mist zones), built by `python3 -I tools/make_title_masks.py`; rerun it if
  the painting changes. One texture and one full-screen pass, so it loads at
  once. Renders: `tests/title_shots.gd` (xvfb-run + `--rendering-driver opengl3`).
  The old procedural 3D Wall backdrop is gone.
- `title_theme.gd` (`TitleTheme`): fonts and Theme for the title screen and
  the settings panel (midnight-ink panels, gold hairlines, ivory serif). Fonts
  are Cinzel (headings) and EB Garamond (body) in `scenes/ui/fonts/`, both SIL
  OFL (licence files next to them). The in-game menus use the shared
  `UiTheme` (`scripts/ui/menus/ui_theme.gd`), which loads the same fonts.
- `settings_panel.gd` (`SettingsPanel`): reusable options screen (Audio,
  Display, Controls tabs; Q/E switch tabs; Esc or Back saves and emits
  `closed`). The pause menu can instance it with `apply_own_theme = false`.
- `game_settings.gd` (`GameSettings`, static): `user://settings.cfg`.
  Volumes (creates Music/SFX/Ambience buses if missing), window mode, vsync,
  fps limit, render scale (FSR below 100%), FOV, mouse sensitivity (multiplier),
  invert Y, camera shake. `GameSettings.get_value(key)`, `set_value` applies
  live, `changed()` is a signal for live updates. `PlayerController` reads FOV,
  sensitivity and invert Y.
- **Several characters (Dec 21).** Ten slots, `user://save_0.cfg` to
  `save_9.cfg` (slot 0 is the old single save, unchanged). `SaveGame.slot` is
  the one in play; `list()`, `peek(slot)`, `latest_slot()`, `first_free_slot()`
  look without touching it. `saves_panel.gd` is the list (play, erase with a
  question, new journey); no class_name on purpose, preload it.
  Always change character through `GameFlow.begin_new_game()` or
  `continue_game(tree, slot)`: they call `_fresh_session()`, which clears what
  statics and autoloads remember. **If you add player state that lives outside
  `SaveGame.extra` / `PlayerData`, clear it in `_fresh_session()`** or it leaks
  into the next character. `created_unix` is each character's identity.
  `SaveGame.save()` does nothing while no character is loaded.
  Test: `tests/save_slots_test.gd` (fresh XDG_DATA_HOME; refuses real saves).
- **Character select (Dec 21 rework).** `character_select.gd` (layout, choices) over `select_stage.gd` (the
  picture: one `art/loading/` painting per class, crossfaded by `art/title/select_backdrop.gdshader`; a rock crag
  drawn by `select_crag.gdshader`; matching light and motes; all in `SETS`). Name, body, hair, beard, eyes, skin,
  height; "Surprise me"; the camera goes to the face for face choices. Every control takes focus, so keys and
  gamepad work. `features()` is what gets saved. First looks per class: `FIRST_LOOK`. Lists come from `VrmBody`
  (HAIR_STYLES, HAIR_NAMES, BEARDS...): **only append to HAIR_STYLES and BEARDS**, saves hold the index.
  Name and looks live in `SaveGame.char_name` / `features` (section `player`), reach the game through
  `PlayerChoice`, and are worn by the player, the inventory figure and the player's own bounty poster. Saves
  without them look and read as before. Lily keeps her own name and look. Not built: changing an existing
  character's name or looks. Test + pictures: `tests/character_select_shot.gd`.
- `save_game.gd` (`SaveGame`, static), what one slot holds:
  name, features, class, sex, gold, nights_paid, nights_slept, intro_done, play time and a
  free-form `extra` dictionary for inventory/quests/stash. Changing a var does
  not write; call `SaveGame.save()`. Helpers that save: `add_gold`,
  `mark_intro_done`, `pay_night` (NIGHT_COST 10). `new_game()` gives the free
  first night.
- `game_flow.gd` (`GameFlow`, static): scene paths and transitions.
- Test: `tests/title_menu_test.gd` (headless for the flow, with a renderer it
  also saves `user://shots/title_*.png`). It erases every save slot:
  run it with a fresh XDG_DATA_HOME, never on Noah's PC.

Ideas not done yet: music and ambient wind for the title,
a credits screen, key rebinding in Controls, gamepad glyphs in the hint.

## In-game menus (`scripts/ui/menus/`, `scenes/ui/menus/`)

One full-screen menu over the blurred world: Inventory, Quests, Skills, Map,
Friends, Settings. `main.gd` adds it with `add_child(GameMenu.new())`; add the
same line to any other playable scene (the beyond scene does not have it yet).
Keys: Tab/I inventory, J quests, K skills, M map, O friends, Esc settings or
close, Q/E previous/next tab. While open it disables the local
`PlayerController` and frees the mouse. The world never pauses (online later).

- `UiTheme` (`ui_theme.gd`): the shared UI look. `control.theme =
  UiTheme.get_theme()`, plus helpers `label(text, variation)`, `button()`,
  `panel()`, `divider()`, `key_hint()`, `gold_amount()`, `rarity_color()`.
  Variations: TitleLabel, HeadingLarge, Heading, Subheading, Caption, Italic,
  Muted, StatValue, KeyCap; PrimaryButton (crimson), GhostButton, TabButton,
  ChipButton, ListButton; PanelContainer Glass, Card, Inset, TooltipCard.
  Fonts are the title screen's Cinzel / EB Garamond in `scenes/ui/fonts/`.
- `PlayerData` (`player_data.gd`): static store of everything the menus show
  (gold, bag, equipment, quests, skill ranks, friends, grudges) with a
  `notifier.changed(section)` signal. Other systems call `add_gold`,
  `add_item(id)`, `add_quest({...})`, `set_objective(quest, index, progress)`,
  `complete_quest`, `add_xp`, `add_grudge({killer, where, items, gold})`.
  `ensure_started()` seeds SAMPLE data (items, 4 quests incl. "A Bed for the
  Night", friends, one grudge) only when the game was not started from the
  title screen (main.tscn run directly, tests). A journey from the title
  screen (`SaveGame.loaded`) starts honest: starter gear, bread, SaveGame.gold,
  no sample loot or quests. Saved in `SaveGame.extra["player_data"]`
  (`PlayerData.save()`, called on menu close, scene exit and quit; every
  change also refreshes extra without writing to disk). Night price comes
  from `SaveGame.NIGHT_COST` via `PlayerData.lodging_cost()`.
- Items: `PlayerData.item(id)` reads `ItemCatalog.get_item(id)` (gear thread,
  `scripts/items/item_catalog.gd`) when that class exists, else
  `SAMPLE_ITEMS`. Keys: id, name, kind, slot, rarity, weapon_type, stats,
  value, weight, description, icon. `ItemGlyph` draws `icon` if set, otherwise
  a line drawing by weapon type / slot.
- Skills: `SkillTreeData` (data only, nothing applies effects yet): Blade &
  Hammer, Staff & Wand, Wanderer, and a 5-node tree for the player's class.
  Combat reads `PlayerData.rank_of(id)`.
- Map: `MapCharts` makes the pictures. The Beyond chart is painted from
  `BeyondWorldGen` on a worker thread the first time, then cached in
  `user://map_beyond_*.png`. The Outpost chart is a one-off orthographic
  photo of the live plateau (post pass hidden for that frame), inked by
  `map_paper.gdshader` (replaced Jan 2: "The map in ink"). Outpost place names come from the outpost's own
  Label3D signs, shafts from `OutpostBuilder.shafts`, so the map follows
  layout changes.
- Friends: companions, nearby NPCs (group "npcs"), requests, and Grudges (the
  loot rule: demand a duel to win your things back). Buttons for whisper,
  party and duel are placeholders until online play / the duel flow exist.
- Settings: instances the title screen's `SettingsPanel` (its own theme),
  controls list, return to game / title (`GameFlow.to_title`) / quit.
- Test (needs a renderer): `godot --audio-driver Dummy --path . --script res://tests/menus_shots.gd`
  (add `-- --plain` to skip the outpost). Checks equip/skills/quests, saves
  `user://shots/menu_*.png`.

### Shops and trading (`shop_catalog.gd`, `shop_menu.gd`, `outpost_merchants.gd`)

- `ShopCatalog`: every merchant (21 of them: 10 in buildings, 11 at the Lantern
  Way stalls), what they sell (filters over ItemCatalog, max tier 3, never
  legendaries), what they buy and at what share of value. Rules: you pay the
  item's value; merchants pay `buy_rate` (smiths and armourers 35-45 %, the
  Loot Barrow 80 %, map and relic dealers up to 100 %). Worn first-tier
  commons fetch 1 gold, so starter gear can't pay for a night. Stock is seeded
  per shop per day (`SaveGame.nights_slept`) and today's purchases and the
  buy-back shelf live in `SaveGame.extra["shops"]`. `buy/sell/buy_back` return
  "" or a reason. Selling loot or maps also fires `Journey.notify(&"sold_loot")`.
  Merchant names and greetings are invented placeholders; edit them there.
- `ShopMenu`: the trade screen (wares | item up close with stat compare | your
  pack, buy back list, gold pulse, messages). Double-click / Enter / right-click
  trades one, Shift the whole stack, Esc / E / Tab leave. In group `modal_ui`.
- `OutpostMerchants`: GameMenu adds it to any scene with `npc_spots` markers.
  Keepers stand at `<Building>_Shopkeeper` / `_Barkeep` markers or behind the
  stall whose sign text matches; bodies only exist within 45 m. Uses
  OutpostHosts' `add_interaction`, so the prompt is the usual "E  Trade with ...",
  off while the intro runs. Quillon's quick sell-all at the Loot Exchange and
  Ilsabet's night (10 gold) are unchanged.
- GameMenu stays shut while a dialogue, a shop or another `modal_ui` is open.
  Gamepad: Back = bag, Start = settings/close, LB/RB = tabs, B = close.
- Inventory: USE heals through Combat's Health by the item's `heal` stat
  (`PlayerData.use_item`); DROP asks twice and leaves a LootBag at your feet.
  Friends: duel buttons and "Demand a duel" call `Combat.challenge` on the real
  person (reclaim for grudges); companions show live (here / away).
- Tests: `tests/shops_test.gd` (headless, ~10 s, 220+ checks),
  `tests/shops_shots.gd` (renderer; saves `user://shots/shop_*.png`).

## Weapons, armour and equipment (`scripts/items/`, `art/items/icons/`)

No modern weapons: the most advanced thing in the world is the crossbow.
Everything is procedural (no imported models) and uses the art style's toon
shaders, so it sits in the same light as the rest of the game.

- `item_catalog.gd` (`ItemCatalog`): every item as a plain Dictionary. This is
  the shared item format the menus and combat threads agreed on:
  `get_item(id) -> Dictionary` ({} if unknown), `all_ids()`, `ids_by_kind()`,
  `ids_where(key, value)`, `set_pieces(set_id)`, `random_drop(tier, kind)`,
  `RARITY_COLORS`. Keys: id, name, kind ("weapon"/"armor"), slot
  (main_hand, off_hand, head, chest, hands, legs, feet), rarity (common ..
  legendary), tier 1-5, weapon_type (fine type, e.g. "falchion", "maul"),
  moveset (the combat kind it swings like: sword, dagger, greatsword, axe,
  hammer, mace, spear, staff, wand, bow, crossbow, shield), two_handed,
  damage_type, class_affinity, stats (numbers only), resistances (armour),
  spell + spell_color (staves/wands), value (gold), weight, description, icon,
  model (how it is built).
- Contents: 71 weapons + 6 shields (24 blades from knives to greatswords,
  5 hammers, 5 mauls, 5 maces, axes, spears, halberds, 7 staves, 7 wands,
  4 bows, 3 crossbows) and 9 armour sets of 5 pieces: Traveler's (leather),
  Outrider's (mail), Wallwarden (plate), one set per class (Voidweave,
  Thornbark, Argent Bastion, Tidescale, Wyrmscale) and Sunforged (legendary).
  Stats come from a per-type baseline scaled by tier and rarity, so tune
  `WEAPON_TYPES` / `ARMOR_BY_TIER` rather than single items.
- `weapon_builder.gd` + `weapons/`: one design per weapon (see below). Conventions: grip at the origin,
  blade/head along +Y with the edge toward +X; bows/crossbows shoot along -Z;
  shields face -Z. Markers: `Tip` (blade tip, for trails and hit sweeps),
  `Muzzle` (projectile start on staves, wands, bows, crossbows; -Z = shot
  direction), `OffGrip` (second hand on two-handers).
- `armor_builder.gd`: loads the sewn meshes in `models/people/` (see
  "Characters and armour, second design" at the end).
- `equipment.gd` (`Equipment`): `Equipment.of(character)` returns (and on
  first use creates) the "Equipment" child; no scene edits needed.
  `equip(id)`, `unequip(slot)`, `equip_many(ids)`, `get_all()`,
  `set_drawn(bool)` (weapon in hand vs sheathed on hip/back; by default it
  follows the parent's `in_safe_zone`: sheathed in the outpost, drawn beyond
  it, until someone calls set_drawn), `get_tip()`,
  `get_muzzle()`, `total_armor()`, `armor_reduction()` (0..0.8, armour /
  (armour + 150)), `resistances()`, `move_speed_multiplier()`,
  `random_loadout(tier)` for NPCs. Chest armour hides the class cloak. Gear
  survives `CharacterLook.rebuild()`. On change it calls `equip(WeaponData)`
  on a sibling "Combatant" (via `ItemCatalog.weapon_data(id)`, which fills the
  combat thread's `scripts/combat/weapon_data.gd`) and sets `armor` and
  `resistances` on the "Health" node, if those exist. Shields are also passed to
  `Combatant.equip`; an empty off hand calls `unequip_offhand()`.
- `item_visuals.gd` (`ItemVisuals.build(id)`): a standalone model of any
  item for inventory previews, shop displays and ground loot.
- `item_materials.gd`: cached toon materials by key (metals, woods, leather,
  cloth, `glow_<element>`, `sheet_<cloth>_<trim>` two-sided tabards).

Tests: `tests/items_test.gd` (headless: catalog, every model, Equipment),
`tests/items_icons.gd` (renders the 256 px icons in `art/items/icons/` and a
contact sheet; re-run after changing a model), `tests/items_lineup.gd`
(classes in full sets, sheathed and drawn). Icon and lineup tests need a
renderer, not `--headless`.

Not done yet: scabbards, dyeing.

### A design for every weapon (Dec 21)

Noah: "really detail all of the weapons. Have a model for each, be creative."
All 103 (97 weapons, 6 shields, the six hidden castle ones included) have their
own sculpted design now; nothing shares a shape any more.

- One method per weapon id in `scripts/items/weapons/`: `blades.gd`, `hafted.gd`
  (axes, hammers, mauls, maces), `polearms.gd`, `casters.gd`, `ranged.gd`,
  `shields.gd`. All use the tools in `weapon_kit.gd` (blade, bevelled plate with
  holes, turned work, tubes, lofts, gems, leaves, chains, wyrm heads, grips).
- `weapon_builder.gd` only finds the design, loads its meshes and dresses rarity
  and upgrades. The `model` dictionary in the catalog no longer shapes weapons;
  it still picks accent colours.
- **After editing a design or adding a weapon:** run `tests/weapons_bake.gd`
  (~20 s, headless; saves `art/items/weapons/<id>.res` with lower-detail versions
  for distance), then `tests/items_icons.gd -- only=<id>` (needs a renderer) and
  an import. `weapons_bake.gd -- check` finds missing or stale bakes. The editor
  shapes a stale one live, so nothing breaks in between, it just loads slower.
- New weapon without a design yet: it borrows its type's `STAND_IN`.
- Ornament on metal (scrolls, knots, scales, hammer marks, glowing cracks, stars)
  is `orn(key, kind, {...})`, drawn by `toon_gear.gdshader`.
- Bow strings rest at the limb tips, not inside the limbs.
- Parts under 14 cm stop drawing past 22 m.

### Weapon art (Dec 17)

- Weapons use their own shader, `art/shaders/toon_gear.gdshader`, through
  `ItemMaterials.weapon_mat(key, axis)` (armour still uses `get_mat`). Same
  toon light as everything else, plus: a painted sky/horizon/ground sheen on
  metal, brushing, pattern-weld (wallsteel, darksteel), wear (iron, rust),
  wood grain, spiral grip wraps, all in weapon space (no UVs).
- Rarity dressing in `WeaponBuilder._dress_rarity`: rare = dark etched runes,
  epic = faintly lit runes, legendary = bright breathing runes, a glint that
  runs up the blade, and `LegendaryAura` motes (no light: lights on the mesh
  blow pale metals out). Rune colour from `WeaponBuilder.accent_color(item)`.
  Each design calls `runes(...)` (blade strip or haft band). New items get
  all of this from their rarity, no extra keys needed.
- `tests/weapons_closeup.gd -- only=a,b` renders big side-on shots.

### Weapon feel and balance (Dec 2026)

- 81 weapons + 6 shields. Every family (daggers, swords, curved/duelling
  blades, greatswords, axes, greataxes, hammers, mauls, maces, spears,
  polearms, staves, wands, bows, crossbows, shields) has a tier 5 legendary.
  New: Widow's Kiss, Dawnwind Saber, Emberbite, Worldsplitter, Thunderclap,
  Dawnbringer, Skypiercer, Oathkeeper, Stormstring, Dragonmaw.
- Balance: `weapon_balance.gd` (`WeaponBalance.rating(id)`) turns stats and
  move timings into one power number. `WEAPON_TYPES` baselines are tuned so a
  tier 1 common of any melee type rates ~50 (ranged ~40, magic ~45), each
  type keeping its own shape. Families' best picks rate 180-207; tiers climb.
  Tune baselines, not single items, and re-run `tests/weapons_test.gd`
  (prints the table, fails if a family drops out of the band).
- Effects: item key `effects` {bleed, burn, lifesteal, armor_pierce,
  guard_break, chill}, written out in `effects_text` and appended to the
  description; WeaponData.effects carries them; `scripts/combat/weapon_effects.gd`
  applies them (DoT refreshes rather than stacks).
- Grips (`Equipment._place_weapon`): melee and staves along hand -Z (fist
  grip); bows and crossbows `FOREARM_LINE` (shot along the forearm). On top
  of the pose, `Equipment._aim_weapon` (process_priority 65) applies a carry
  angle out of combat and an aim layer: bows/crossbows/wands/staves point
  where they shoot, spear and dagger thrusts point at the target. It starts
  from the plain grip every frame and stands aside when the animation
  thread's PoseDriver says `is_orienting_weapon()`. `carry_weight()` lets IK fade.
- Auto draw: weapons come out in the outpost too when the Combatant is in
  combat (duels, lock-on), and go back when it cools down.
- Sheaths checked for clipping against torso and thighs (tests).

Tests: `tests/weapons_test.gd` (headless, ~1800 checks: every weapon builds,
equips, draws, lands light and heavy hits, trails, aims, thrusts, sheathes
without clipping, re-equips cleanly, no engine errors; walls stop swings;
effects; duels draw; balance bands). `tests/weapons_shots.gd` renders guard,
strike and sheathed sheets for every weapon (needs a renderer).

## Combat (`scripts/combat/`)

Everything that hurts anything goes through `Combat.deal_damage(attacker, target, amount, info)`.
It applies the rules first, then blocks, parries and dodges, then armour, then health.

Rules (`combat.gd`, `Combat`, static):
- In the outpost (`in_safe_zone`) nobody can hurt anybody unless the two accepted a duel.
  Duels end when the loser yields on 1 HP (no deaths). Walking out of the gold ring forfeits.
- Beyond the wall: full PvP. Monsters never hurt monsters.
- A player (or NPC stand-in) who dies beyond the wall drops a `LootBag` with everything they
  carried. Whoever picks it up (E, or an NPC that killed you) keeps it. If it was yours, that
  person gets a grudge: find them in the outpost, press G, and the duel is for your pack.
  Win and it comes back (`Combat.give_loot`), lose and the grudge is gone.
- On death your bag and gold (PlayerData, the menus) go into the pack; worn gear stays. Grudges also
  show in the Friends tab (PlayerData.add_grudge) and flip to won/lost after the duel.
- `Combat.events` has signals for HUD/quests/sound: hit_landed, killed, challenge_offered,
  duel_started/ended, loot_dropped/taken, grudge_added/settled, notice.

Pieces:
- `Health` (child "Health"): max_health, health, faction ("player"/"monster"), armor and
  resistances (owned by the Equipment node), trait_armor/trait_resistances (class bonuses),
  regen after 6 s unhurt. Signals damaged/healed/died/revived.
- `Combatant` (child "Combatant"): weapon, off-hand shield, stamina, mana, poise, the state
  machine (attack/cast/draw/reload/block/dodge/stagger/yield/dead), hit detection (cone in
  front, `hit_radius` on targets if set), held poses on the CharacterLook rig, and the
  movement hooks it writes into Adventurer (move_scale, push_velocity, push_weight, face_dir).
  `Combatant.attach(body)` (called from `Adventurer._ready`) adds Health, Combatant and a brain.
  Brains write intents: want_light, want_heavy, hold_attack, want_block, want_dodge, aim_point,
  lock_target. Class traits: Argent +HP/armour, Verdant regen, Tidebound mana, Wyrmkin poise
  and fire, Voidborn stamina and shadow.
- `WeaponData` (Resource): numbers per weapon; `kind` picks the move set. The armoury's
  `ItemCatalog.weapon_data(id)` fills it. `WeaponData.make(kind)` gives defaults.
- `CombatMoves`: move sets per kind (3-hit combos, heavies, spells) and the poses. Every attack
  is windup -> strike (hits land) -> hold -> recover (Expedition 33 rhythm). Pose conventions
  are in the header comment; `tests/combat_shots.gd` renders them for tuning.
- `Projectile`: bolts, arrows, orbs (light homing), lances. Ray-cast per step.
- `CombatFX`: slash trails (ArtStyle.spawn_slash), sparks, damage numbers, parry glint,
  shockwave, nova, duel ring, combat lighting (env_combat during duels), placeholder weapon
  meshes (only when no Equipment node exists).
- `PlayerCombatInput` + `CombatHud`: keys, aim at screen centre, lock-on camera, camera punch,
  hit-stop, duel prompts, pickups, death screen and respawn (beyond: wake at the outpost).
- `NpcCombatBrain`: NPC stand-ins fight back, answer duels (reclaim duels always accepted),
  block/dodge on your windups, loot packs. `aggression` > 0 hunts players beyond the wall.
- `RivalSpawner`: up to 3 armed rival adventurers with loot roam near you beyond the wall.

Keys: LMB attack (hold = heavy; bows draw while held), RMB block/parry or aim, Ctrl/C dodge,
Q/middle mouse lock on and off (wheel or right-stick flick switches target while locked), G duel, Y/N answer, E take pack, 1-0 practice weapons (off once an
Equipment node exists). All only while the mouse is captured, so menus never swing a sword.

For mobs: keep take_damage(amount, source, info), faction = "monster", group "damageable";
call `Combat.deal_damage(mob, target, amount, info)` to hit. Read info["parried"] to stagger.

Tests: `tests/combat_test.gd` (headless, 40 checks), `tests/combat_shots.gd` (renders).
Feel (Dec 2026): `weapon_trail.gd` (ribbon that follows the real blade from the
weapon's Tip during strike and hold), `combat_sounds.gd` (`CombatSounds.play(event,
pos, ctx)`: swings by weight, hits by damage type, blocks, parries, bow, crossbow,
spells, draw/sheathe; synthesised until real files are dropped in
`res://audio/combat/<event>.ogg` or `<event>_1.ogg`...; event list in the header),
hit-stop and camera kick from weapon weight (`WeaponEffects.hitstop_for/kick_for`
-> info.hitstop / info.kick), melee hits need a clear line (no hits through walls),
arrows and bolts stick in what they hit, projectiles never hit through walls.
Mana regen is 10/s (Tidebound 14); a staff's own nova/lance is its cheaper everyday spell.

Playtest pass (Dec 17): `tests/combat_playtest.gd` simulates ~140 fights headless in about a minute
(`godot --headless --fixed-fps 60 --script res://tests/combat_playtest.gd [-- --mobs|--weapons|--pvp|--only=id,id]`):
every monster and boss vs sword/maul/bow/staff, every weapon type vs monsters and a rival, mirror PvP,
an outpost duel and monster loot. It prints a row per fight and FLAG lines for anything broken.
Fixes from it: hit checks use `Combat.hit_radius_of/hit_span_of/aim_point_of` (monster capsules), so
swords reach the big bosses and arrows/spells hit small or hovering monsters; killing a monster fires
`events.killed` and drops a pack with its loot table plus gold (`Combat.on_monster_death`; the local
player also gets XP); dodge i-frames and the parry window run on game time (`Combat.now_msec()`, physics
frames) instead of the real clock; NPC fighters read monster windups (`Combat.is_winding_up`) and stand
at reach from a monster's body.

Not done yet: skill tree hooks, real online authority
(Combat is local; a server would own deal_damage later), boss/mob-specific moves.

### Combat depth (Dec 17, `combat_depth.gd`, `mob_telegraphs.gd`)

Skill over numbers. `Combat.deal_damage` calls `CombatDepth.modify()` (before the guard) and
`CombatDepth.after_hit()`; everything else hangs off those.
- Weak points: `CombatDepth.WEAKNESS` per species (or "weak"/"resist" arrays in a MobCatalog
  entry; new monsters fall back on their region). Weak x1.5 (bosses x1.35), resisted x0.6/x0.7,
  stance damage scales too. What you learn goes in the bestiary (SaveGame.extra["bestiary"]) and
  shows under the target's bar ("Weak: Fire   Resists: Frost").
- Stance and Exposed: a parry, a guard break, or wearing a foe's poise down leaves them Exposed
  (gold star over the head, "Exposed" pop, sound). The next hit is a Riposte: x2 (heavy x2.5,
  ranged x1.5), crit, unblockable. One blow from a full stance staggers people but doesn't expose.
- Flanking: hits from behind (115 deg off their facing) x1.3 (bosses x1.2), more stance damage.
- Perfect dodge: a roll in its first 0.15 s that avoids a hit = Focus (slow time, +12 stamina,
  next hit x1.3).
- Feint: press block during your own heavy windup to cancel it (8 stamina). Holding block before
  the swing doesn't count.
- Duels: 1.8 s "En garde ... Fight!" countdown before blows land (Combatant.DUEL_COUNTDOWN_MSEC).
- Telegraphs (`MobTelegraphs`, child of PlayerCombatInput): ground decals while a monster winds
  up: ivory ordinary, gold heavy/slam/breath, crimson perilous (unblockable, plus "!" and a
  warning sound). Fill grows over the windup and pulses in the last fifth. Reads Mob's attack state
  only; mob.gd is untouched. `MobTelegraphs.enabled` to switch off.
- NPC fighting styles (NpcCombatBrain.STYLES): duelist (parries on the strike, ripostes, feints),
  brute (heavies, presses guards), skirmisher (rolls, circles behind), marksman, brawler. People
  get theirs from roster traits (Seraphine = duelist), rivals roll one. Everyone punishes Exposed
  foes; parries are timed with CombatDepth.time_to_strike(); perilous blows get rolled.
- Breaking point beyond the Wall (not in duels): at 25% HP cowards flee; honourable ones beg
  (Mode.MERCY, kneeling, can still be killed). Y near them spares: ransom of half their gold and
  an item, People reputation "mercy" (+12 with a regular). Killing one who begs: "ruthless".
  Spared people never fight you again that run.
- Companions fight your lock-on target first, then anything Exposed near you.
- HUD: target stance bar, EXPOSED / Perilous / Begging tag, bestiary line; damage numbers say
  Riposte / Weak! / Resisted / Flank / Perfect dodge. Sounds: perilous, exposed, riposte,
  perfect_dodge, feint (synthesised; drop files in res://audio/combat/ to replace).
- Tests: `tests/combat_depth_test.gd` (headless, 40 checks), `tests/combat_depth_shots.gd`
  (renders telegraphs and the Exposed mark; Vulkan needed for decals). The playtest's stand-ins
  are fixed to "brawler" with courage 1; `-- --style=duelist` etc. to try a style.

## Monsters (`scripts/mobs/`, `scenes/mobs/`)

35 monsters for the land beyond, all built and animated in code (no imported
models). Look at them all: open `res://scenes/mobs/mob_gallery.tscn`, F6
(Left/Right pick a monster, 1-3 attacks, R roar, H hit, K kill, N reset,
W walk/run, A apply to all, C combat lighting).

| Region | Monsters |
|---|---|
| Verdant Vale | Thornback Boar, Mossling (passive), Stonehorn Ram, Briar Hound (packs, leaps) |
| Deepwood | Hollow Stalker (packs), Gloomweaver (spider, web shot), Mossling, Mire Serpent, Sporecap Shambler (spore breath) |
| Frostpeaks | Rimeclaw (yeti brute), Frostwisp (ice moth), Crag Sentinel, Glacier Wyrm (ice shards), Crag Gryphon |
| Sunscar Badlands | Dune Stinger (scorpion), Sunscar Vulture (dives), Sandscale Basilisk (sand breath, tail sweep) |
| Mirefen | Bog Lurker (blob, bile spit), Mire Serpent, Sporecap Shambler, Fen Strider (stilt spider, bile) |
| Ashen Reach | Cinder Imp (packs, fireballs), Slag Golem, Sunscar Vulture, Magma Hound (packs, fire breath) |
| Shimmerglass Wilds | Shardling (crystal crawler), Prism Wisp, Frostwisp, Shardhorn Stag (passive, crystal antlers) |
| Stonehorn Highlands | Stonehorn Ram (charges), Crag Sentinel, Crag Gryphon (dives) |
| Castle garrisons | Wallbound Revenant (armour, sword, cape), Revenant Archer (spectral bolts, on walls) |

Bosses (9), each with a lair; health bar at the top of the screen while one fights you:

| Boss | Where |
|---|---|
| The Rootwarden | Deepwood, near Old Root Grove |
| Ashmaw, the Cinder Drake | Ashen Reach, near Cinder Hollow |
| Hrimgar, the Frost Tyrant | Frostfang Citadel courtyard (frost breath, hurled ice) |
| The Hollow King | Hollowmere Keep courtyard (unblockable execution, soulfire) |
| Varkhul, the Ember Knight | Duskhold courtyard (eruption slam, flame) |
| The Glasswarden | Thornwatch courtyard (crystal golem, prism bolts) |
| Old Gnasher, the Ironhide | Ruins of Caer Vel courtyard (giant boar, long charge) |
| Sandmaw, the Dune Wyrm | The Sunken Colossus |
| The Bog Mother | The Drowned Temple (top tier) |

How it fits together:

- `mob_catalog.gd` (`MobCatalog`): every monster as data (body plan, shape,
  features, colours, stats, temperament, attacks, loot names). Add a monster
  by adding an entry; the spawner picks it up from its `biomes`. Bosses:
  `"boss": true` and `"lair": {"near": spawn, "offset": xz}` or
  `{"landmark": "Duskhold"}` (waits at that landmark's `boss_spot`).
  `"garrison": true` monsters hold castles instead of roaming.
- `mob_rig.gd` (`MobRig`): builds the body from one of six plans (quadruped,
  biped, blob, flyer, serpent, arachnid) and animates it procedurally:
  idle breathing/looking, gait timed from ground speed, attacks as
  windup (eyes flare: the tell) / snap strike / held pose / eased recovery,
  hit flinch + rim flash, death per plan, then the corpse sinks. Features
  vary a plan: e.g. biped `armor`, `blade`, `crown`, `cap`, `cape`,
  `crystals`; quadruped `crystals`, `antlers`, `crown`. `colors.breath`
  tints a breath attack (frost, spores, sand) instead of fire.
- `mob.gd` (`Mob`): stats, brain (idle, wander, alert roar, chase, attack,
  stagger, return home and heal when led past its leash), poise. Mobs whose
  attacks all need distance (dives, charges) hold off at that range instead of
  parking on top of you. Interface agreed with combat: groups `mobs` +
  `damageable`, `max_health`, `health`, `faction = "monster"`,
  `take_damage(amount, source, info)`, `is_dead()`, signals `damaged`,
  `died(mob)`. Mobs hurt things only through `Combat.deal_damage(mob, target,
  amount, info)`. Targets come from the `players` group; nobody in a safe zone
  is attacked. `roll_loot()` returns item names; combat drops them.
- `mob_projectile.gd`, `mob_fx.gd`: shots (fire, ice, web, bile, prism,
  seed pod, bolt) and effects.
- `mob_spawner.gd` (`MobSpawner`): one line in `beyond.gd`
  (`MobSpawner.attach(self)`). Streams packs into 100 m cells within
  215 m of the player, emptied past 275 m (max 54 alive; near and many rather
  than far and wide, since Jan 1), two thirds of them 16-38 m beside the trail
  where one crosses the cell, 42 m apart. `tests/mob_density_test.gd` (headless,
  90 s) walks 16 km of trails and counts: a pack every 14 s of running (was 32).
  Never within 70 m of a way-back shaft or 60 m of a
  landmark. Levels rise from 1 by the Wall to 6 in the far north. Bosses spawn
  at their lairs within 330 m and return 15 min after a kill. Castles fill
  with their garrison within 240 m (archers on walls and gate towers,
  swordsmen in courtyard and hall) and refill 10 min after being cleared.
  Boss bar: `BossBar` CanvasLayer. `-- --no-mobs` turns it all off.
- Tests: `tests/mob_test.gd` (headless: every monster builds, attacks, takes
  damage, dies), `tests/mob_beyond_test.gd` (real beyond scene at 8 spawns),
  `tests/beyond_castles_test.gd` (headless: every castle walkable, garrison
  on its floors, every boss has a lair), `tests/mob_shots.gd` (gallery
  pictures, needs a renderer).

### Bodies that must not tear, eyes, fire that dies (Dec 22)

- `Man.apart` (`beasts_biped.py`) cuts a thin gap between arms and trunk/legs and never shares bones across it. Set it for wide bodies whose hands hang against the hips, or raised arms drag the hips along.
- Rock bodies are built of `Crag` (`beast.py`): few deep flat faces; `beds` lays them in layers (Hoodoo Gargant). `mob_hide`'s stone breaks in plates.
- `Quad.eye_at` only notes the eye; `go()` sets it on the finished skin, and `tufts` keeps hair away from it.
- `mob_death.tint` with "embers": the body cools to dark ash within about 3.5 s of landing (`ash`, `heat` on `mob_hide`; the glow material goes out too).
- Dust and spores use `art/shaders/dust_puff.gdshader` through `MobFx.puff_mat` (soft, lit). `_drop_arms` lays a dead biped's arms on the ground.
- The material "wing" is thin skin that lets light through.
- Pictures: `tests/look.gd --mobs=ids --meet=1` (4 m, eye height) or `--meet=20`; `tests/death_shots.gd --frames=0,1.4,3,5,8`; `tests/mob_strips.gd` for attacks. Run `mob_test` with `--fixed-fps 60` and also count "SCRIPT ERROR" in its log: it says PASS even when there are some.

### Deaths (`mob_death.gd`, `mob_limp.gd`; Dec 17, redone Dec 30)

Noah, Dec 30: dying monsters that "turn over" look goofy; they should go limp.
So nothing tips over stiff, spins in the air or flips onto its back.
`MobDeath` moves only the trunk (the weight comes straight down about its
middle as the legs give, then settles). `MobLimp` hangs every leg, arm, neck,
tail, wing and held weapon from it as points that fall, swing, drag and stop on
the ground; after the body is still it only copies the last pose. Which death is
picked at random, leaning on the killing blow (it falls away from the killer):

| Plan | Deaths |
|---|---|
| quadruped | topple (all legs at once), buckle (front first), rear (haunches first), slump (stays on its belly), sink/fold (knees, haunches, side). Broad, low or shelled bodies always stay on the belly (`side_roll`) |
| biped | forward, backward (sits down hard, goes over), kneel (knees, then sideways), spin (half turned as it drops), crumble (strings cut) |
| blob | melt, burst (swells and pops), deflate |
| flyer | spiral (one wing still catches air), plummet, flutter; slack wings trail up as it falls; prism wisp shatters |
| serpent | thrash (one last writhe), coil, rear_fall |
| arachnid | splay, crumple (one side first); legs slide out, then slowly draw in |

After changing a death, a body or adding a monster run `tests/death_rest.gd`
(headless, 40 s): it measures the skin of every monster in every death and names
those that sink in or hang above the ground. Bodies thicker than their `torso`
go in `MobDeath.DEEPER`, long things in a hand in `MobLimp.HELD_THINGS`.

Bosses get a long death: stagger and shudder, a last roar (eyes flare), drop
to the knees, the final crash (shockwave, camera shake for players within
45 m), then the soul rises as a column of light. Boss corpses stay 25 s.

Death effects go off when the body hits the ground (`"death_fx"` in the
catalog, guessed from features when missing): dust, embers (body chars with
glowing cracks), shatter (crystal flare, the body bursts into shards and is
gone), frost, spirit (revenants: ghost glow, soul motes), spores, petals,
splash. `"deaths": [...]` narrows a monster's choices. The rig emits
`death_beat(kind, strength)` ("impact", "land", "roar", "release"); Mob turns
those into MobFx effects. `"splits": {"into": id, "count": n}` bursts a
monster into smaller ones (Magma Ooze -> 2 Ooze Droplets).

New monsters (Dec 17): Mossback Tortoise (Vale, Mirefen; passive), Thornkin
(Vale, Deepwood; packs, seed pods), Duskwing Bat (Deepwood, Mirefen,
Highlands; packs, swoops), Rotback Centipede (Deepwood, Mirefen), Cinderback
Centipede (Ashen, Badlands; fire), Glassback Tortoise (Shimmerglass; prism
shots, shatters), Sandscale Raider (Badlands; lizardfolk, javelins), Magma
Ooze (Ashen; splits), Rimefang Wolf (Frostpeaks, Highlands; packs), Mudclaw
Crab (Mirefen, Vale). New bosses for sites that had none: Kharzul, the
Forgebound (The Ember Forge), Rimecoil, the Falls Wyrm (The Frozen Falls),
The Sun-Scorned Warlord (Sunscar Bastion). New rig features: serpent
`legs`/`mandibles`/`plates` (centipedes, `shape.wave` damps the slither),
flyer style `bat`, quadruped `shell`, biped `hammer`.

Death filmstrips: `godot --audio-driver Dummy --path . --script res://tests/death_shots.gd --
--mob=thornback_boar:rear --mob=kharzul` (needs a renderer and `--fixed-fps 30`;
`--front`, `--near`, `--frames=0.2,1,3`).

Not done yet: sounds, real skeletal rigs, map markers for lairs and sites
(`MobSpawner.lair_positions()`, landmarks group), opening the reliquary chests.

## The land beyond: castles, sites and islands (`scripts/beyond/`)

- Terrain (`beyond_world_gen.gd`, VERSION 8): badlands mesas use wide S-curve
  risers and flat-floored canyons, ridges have one octave less, and terraced
  regions get one 3x3 blur, so cliffs no longer show sawtooth teeth. Bump
  VERSION when changing formulas (the cache and the map chart key off it).
- Night: `MobSpawner.night_amount()` reads `WorldTime` (day/night thread)
  when `scripts/time/world_time.gd` exists. Cells filled after dark get one
  more monster per pack and one level tougher; nothing changes without it.
- The main questline's crown castles (`StoryLines.CROWNS`) are these castles,
  so a story visit meets the garrison and the castle's boss as well as the
  story guardians. `SITES[name][1]` is only the hint; the built castle's real
  spot is the landmark node (`find_landmark(name)` / group `beyond_landmarks`).
- `beyond_landmarks.gd`: `SITES` lists every landmark as
  `[kind, approx xz, region]`. With a region, the site goes on the flattest
  open ground of that region near xz, 230 m from other sites and 140 m from
  spawns, and turns its front toward the nearest way-in. `find_landmark(name)`.
- `beyond_castles.gd` (`BeyondCastles`), rebuilt Dec 21: six castles about 100 m
  across. An octagonal curtain wall with a walkable top, a gatehouse between
  stone guardians, a lower ward (boss arena on the inlaid round), a grand stair
  to the upper court (`U` = 6 m), a keep with a great hall, a roof terrace and a
  great spire, a chapel, and a roof stair and bridge to the belvedere (tier-4
  chest). Roof style, stone, glass and dressing per region (`THEMES`). Three
  meshes: `Castle` (always drawn), `CastleFine` (to 260 m), `CastleRooms` (to
  130 m). Surfaces: `art/shaders/castle_ornament.gdshader` through keys like
  `frieze_frost`, `roofs_ashen`, `glass_vale` (`BeyondMats.PALETTES`).
  Use `_broken()` for rubble; `TownMesh.hewn` is twenty times the triangles.
  Metadata on each castle root: `boss_spot`, `garrison_spots`, `garrison_high`
  (archers' posts), `chest_spot`, `stairs`, `wardflames`, `crypt`, `castle_theme`.
- Castle ground: `BeyondWorldGen.CASTLES` fixes each castle's spot, height and
  facing; `_raise_castle_hill` shapes a hill with a level top and a graded road
  before the passes are cut and tidies the top after (VERSION 12). After moving
  one: `python3 tools/bake_beyond_passes.py godot --mend`, then
  `tests/trails_test.gd -- --bake --no-mobs`, then `tests/open_land_test.gd`.
- Hidden weapon (`castle_secret.gd`): lighting three cold wardflames (belvedere,
  chapel, wall-walk) opens a carved slab under the upper court; one unique
  legendary per castle lies on the crypt's plinth (`"hidden": true` in
  `ItemCatalog`: never dropped or sold). Saved in
  `SaveGame.extra["castle_secrets"]`.
- Castle checks: `tests/castle_walk_test.gd` (all six, headless, under a minute),
  `tests/castle_preview.gd -- "--castle=Duskhold"` (pictures without loading the
  land), `tests/beyond_castles_test.gd` (garrisons and bosses).
- `beyond_sites.gd` (`BeyondSites`): The Elder Tree (Deepwood), The Drowned
  Temple (Mirefen), The Geode Crown (Shimmerglass), The Ember Forge (Ashen),
  The Sunken Colossus (Badlands), The Frozen Falls (Frostpeaks), The Giant's
  Stair (Highlands), Millbrook hamlet with a turning windmill (Vale).
- `beyond_isles.gd` (`BeyondIsles`): floating islands over the Shimmerglass:
  irregular domed grass tops, layered rock undersides with hanging lobes and
  stalactites, silver trees, crystals, a ruined colonnade on the big ones,
  waterfalls (`scenes/beyond/materials/beyond_falls.gdshader`), slow bobbing.
- `beyond_mats.gd` (`BeyondMats`): extra surfaces (sandstone, frost, black,
  lilac stone, ice, obsidian, basalt...) and glows; everything else falls back
  to the town's `TownMats`. Builders draw with the town's `TownMesh` and
  commit with `BeyondMats.commit`.
- Pictures: `tests/beyond_sites_shots.gd -- --no-mobs [--only=Duskhold]`.

## The Wall itself (`scripts/wall/`, `scenes/wall/`)

**Counters and chests (Dec 26).** `RowList` (`scripts/ui/menus/row_list.gd`) keeps the rows of `ShopMenu` and `StashMenu`: a refresh writes
down what should stand there, rows that say the same stay, the others are built 3 ms a frame. A row's place is its meta `index`, never a
captured number. `ItemGlyph` reads icons on a worker (`ItemGlyph.fetch` to have them ready). `ShopCatalog.stock_for` is worked out once a day and
shop; `_fact(id)` is for looking only, `PlayerData.item(id)` for a copy of your own. Never call `get_script_method_list()` per item (it made
each look-up 0.47 ms). Test, alone: `tests/shop_cost_test.gd` (no frame over 14 ms, and trade adds up).
- **Large interface (1.5) in shops and chests:** below `ShopMenu.ROOM_FOR_THREE` a shop shows one list and the middle, with pages in the header
  (U or the pad's shoulders); a chest shows both lists, with the gold on a page of its own. At 1.0 nothing changes. Same test.
- **The first walk beyond (item 47):** built beside the game now: the story camp's place, the lost packs' leather (one set, copied), Candlewake's
  model and signs, every place's pots, cave floors. A town waits 2.5 s after arrival unless you arrive near it, travellers too. Menus come one a frame.
  **After changing anything in `scripts/items/item_meshes.gd` or `weapons/`, run `tests/weapons_bake.gd` (18 s)**: all 107 models were older than the
  code, and the editor then shapes each weapon in play (25 to 55 ms); the playtest now fails on it. `Pace.on_worker` must never be called from a job
  that is itself on a worker. To name what a slow frame does: the script profiler, frame by frame (`tools/perf_cloud/profiler_server.gd` prints sums only).

**Your own death (Dec 26).** `DeathCard` (`scripts/combat/death_card.gd`) draws the word, who did it and what it cost
(`DeathCard.cost`, from `PlayerAssist`), all on a layer of its own. Every other layer in play gets a clear `CanvasModulate` for that time, so
nothing on it is switched and nothing is lost: a new HUD layer needs `add_to_group(DeathCard.ASIDE)`. Notes, tips and titles wait
(`DeathCard.up`). `PlayerController._lying` raises the camera over the body. A creature that is one of a kind: `"named": true` in
MobCatalog (no "a"). Test and pictures: `tests/death_card_test.gd` (`--town`, `--shots=DIR`).

**Voices are read beside the game (Dec 26).** `PeopleVoice`: the lists of all voices (65, about 6 MB) are read on a worker at the
start, clips on a worker one after the other (`_read_next`, `_clips_read`), the last 3 MB are kept. Words never wait. Each
mouth carries a `ticket`; a clip whose ticket is old is dropped, so skipping never plays an old line. To silence a mouth that may
not have begun yet: `voice.forget(mouth)`, then `stop()`. Test, alone: `tests/voice_read_test.gd`.

**Solid things beyond the Wall (Dec 26).** Add all shapes to a body first and put it into the space last
(`beyond_scatter._build_rest`): Jolt builds a body in the space anew for each shape. Work of several ms (hiding places, puzzle
stones, stamps of stored plans) belongs in `Pace.on_worker`; a big array let go at once also holds up a frame.
Tests: `tests/solid_in_time_test.gd`; slow frames of a walk: `/mnt/project-files/overnight/tools/spikes.gd`.

**How the story opens (Dec 26).**
- One thing at a time: act and chapter title (`TitleCard`, alone, other HUD layers step aside), then the level banner
  (`SkillBar` owes it), then tips (`EssentialsHud`). A talk, a fight or a menu holds all three back; nothing owed is lost.
- A talk line may carry a thing as its third entry: `TalkView` glides to it and frames it above the box (`THING_*`),
  back to the face on the next line; without camera shake it cuts. Used in Maren's first talk for the crystal.
- `FailingLight` (`scripts/story/failing_light.gd`): while they look, the crystal darkens and a small flame gutters low in
  it (`candle`, `candle_at` in `crystal.gdshader`), then its own material comes back. Trap: `material_override` outranks
  a surface override, so a dimmed copy put on the surface is never drawn.
- Maren is sixty-six: `PeopleRoster.LOOKS.maren`. Keys: `lines`, `lids` (how heavy; 2.2 is shut), `hair_cut` (a hair file
  of either sex), `stoop` (over 0.5 the body comes through a `folk_gown`), `garb` [outfit, wool colour, colour of shawl and
  apron]. Heavy lids for anyone with `lines` over 0.6; past 0.7 the painted blush goes too.
- Test: `tests/story_opening_test.gd` (about 85 s headless; pictures with `--shots=DIR`, see its head).

**Turning to you (Dec 26).** Never set `rotation.y` of somebody in sight: `TurnTo.face(body, yaw)` or `face_point` (turns by
itself, then is gone), `TurnTo.back` when a talk is over (a breath first; `seated` or `planted` people turn only the head), or `TurnTo.track(body, yaw, delta)` for those who follow you every tick (`scripts/characters/turn_to.gd`).
Head first, body on a spring, feet step past 60 degrees (`CharacterLook.turning`). Tests: `tests/turn_to_test.gd` (30 and 60 fps),
in town `tests/story_opening_test.gd -- --only=turn`.

**Automatic picture size (Dec 26).** `scripts/essentials/picture_size.gd`, Display > Render resolution cap > Automatic (the
default; the old default 1080p turns into it once). Reads the graphics card's time and draws the land at 1080, 900 or 720 lines,
never fewer (a 900-line window: 900 or 720; one under 792 stays whole) and never stretched more than 2.7 times
(4K: 1080, 900 or 800), or FSR 2 leaves combs on every edge;
the rules are at the top of the file. Steps are logged as `[picture]`. Off in `--script` runs, so tests measure a fixed size.
Test: `tests/picture_size_test.gd`.

**Screens bigger than 4K (Dec 31).** `scripts/ui/big_screen.gd`: there the land is drawn by a SubViewport of 4K's pixel count,
through the game's own camera, and laid smoothly under the interface, which keeps every pixel. Reason: FSR 2 and the finished
picture cost by the window's pixels; at 5120x2813 an 8 GB card ran out of memory at 1440 lines (47 fps, then 13). Up to 4K
nothing changes. Never set `root.disable_3d` or read `root.scaling_3d_*` in the game: use `BigScreen.show_land`,
`BigScreen.drawn(root)`, `BigScreen.gpu_ms(root)`. Settings are now kept as they are chosen (`GameSettings.save_soon`): the in-game
menu never saved them. Not done: the game's own video memory, about 4 GB at 4K (town meshes stored uncompressed are the biggest part).

**The ground beyond the Wall (Dec 26).**
- Steep ground: `terrain_pbr` lays soil and grass (not snow) on from the side past ~42 degrees (`Lay`, `lay_side`: the nearest
  of eight ways; both lays are read only in the narrow strip where one passes into the other).
- Look: `tests/air_shots.gd -- --cover=1 [--scatter=1]` (Vulkan). Cost: `/mnt/project-files/overnight/landcost.gd`.
- Not on main: Glasswind Steppe grass drawn into tufts, and moss on its ground (item 35, both critic 7). Patches and what is wrong with each:
  `/mnt/project-files/overnight/wip/steppe/`.

**Carved rock on the outpost's side (Dec 25).** The plain face (`WallShape`) is only the bones there; what one
sees is carved: broken masses, leaning slabs, joints, beds that come and go, fallen blocks at the foot.
- `scripts/wall/foot/0..7.res`: 0-130 m, 0.62 m fine, solid below 15 m, casts shadows. `high_0..5.res`: 90-700 m,
  |x| < 600, 2.4 m fine, no shadows. Coarser versions inside. Loaded on the worker that builds the face (+0.1 s).
- Made by `tools/wall/dump_face.gd` -> `carve_foot.py <dir>` and `carve_foot.py <dir> high` -> `pack_foot.gd`
  (1.5 min). **Run all of them again after any change to WallShape's shape, `sunk()` or the great eye's place.**
- `WallShape.sunk()`: how far the plain mesh is set back behind the high rock. 0 round the great eye and at the top of
  the fissure, so both keep the face they were made for. `point()` and `sample()` know nothing of it.
- `wall_stone.gdshader` (outpost side, ridges, eyelids): one read of `wall_grain.webp` (lean, light, height; made by
  `tools/wall/bake_grain.py`, imported uncompressed) for each of two sizes of rock, never `rock_tri`: that cost twelve
  times the old face in software Vulkan, this 0.8 to 1.5 times. Nothing drawn on. COLOR.a = how open the rock lies (0.63 is plain). `wall_rock.gdshader` stays the far side's.
- Shadows of the foot come from a coarse mesh of their own (`shade` in each .res): a camera inside a piece's box always
  gets its finest step, and that was drawn again for every shadow ring.
- Cost: 22 more draws at most, 0.2-0.6 M triangles with shadows, 13+ MB of files.
- Look at it: `tests/wall_look.gd` (Vulkan, `--count=1` for draws, `--film=0` for the walk to the fissure).

The rock face between the outpost and the land beyond, built to be the most
frightening thing in view. `OutpostBuilder._build_wall_and_shafts()` creates a
`TheWall` node at (0, 0, WALL_Z) and passes it the shaft x positions; the
tunnel blocks, frames, labels and `ShaftEntrance` triggers stay in
OutpostBuilder. Local frame: x along the Wall, y up, face looks toward +Z.

- `wall_shape.gd` (`WallShape`): the face as a function. `point(x, y)`,
  `normal(x, y)`, `sample()` (offset, crack, gouge). ~1150 m high with a ragged
  crest, leans ~135 m out over the forest as it rises, curves back past
  |x| = 330 so it never seems to end. Fluted columns, deep cracks, ledges every
  ~40 m, five sets of giant claw gouges (pale fresh rock inside; one ends just
  above Widow's Door). Near the ground it stays within 0.35..3.2 m in front of
  z = 0 and flat around each mouth, and the mesh has holes at the mouths.
  Vertex colours carry wet streaks, lichen, ash near the crest and rust/blood
  under the stakes.
- `the_wall.gd` (`TheWall`): builds the face mesh on a worker thread
  (`finish_now()` blocks, for tests), concave collision for the bottom 90 m,
  and the props: iron stakes in rows with impaled carcasses, 8 gibbet cages on
  swaying chains with skeletons, a colossal fossil spine and ribs climbing the
  face, 5 failed climbs (pitons, cut ropes, broken platforms, bones at the
  foot), rock fangs around every shaft mouth, mist "breath" from each shaft
  (~3 s exhale every 8 s) (its blinking eyes were removed Dec 19 at Noah's wish),
  circling carrion birds, rockfall with dust
  every 14-38 s, low mist at the foot. `TheWall.rock_material(color)` gives
  the Wall's rock material to anything that should match it (the side ridges
  use it now).
- Only the bottom 130 m of the face casts shadows, on purpose: the sun comes
  from the north, and a full-height shadow would leave the town dark all day.
- `wall_storm.gd` (`WallStorm`) + `materials/storm_cloud.gdshader`: one bank of
  3D cloud walked through in short steps inside a box. `bank()` in the shader is
  its shape (follows the crest, sags and swells from a per-Wall `_table()`),
  `storm_noise.res` eats the billows (baked by `tools/sculpt/storm_noise.py` then
  `bake_storm_noise.gd`, which needs a window). Sun, sky and haze come from
  `set_light()` once a second. It stops at the depth buffer and thins over the
  last 45 m, so no edge at the rock. Lightning is a glow along `flash_a`..`flash_b`
  inside it; signal `lightning(pos, strength)`. Tune: `thickness`, `billow_size`,
  `step_size`, `steps`. Render scale under 100% picks fewer steps.
  GPU at 720p on a 3060 Ti: 0.2 to 0.8 ms (inside the cloud), cheap path 0.2 to 0.3;
  the old sheets took 0.25 to 0.3. Look and time: `tests/storm_shots.gd -- --scene=bare --time`
  (`--scene=outpost|beyond --hour=14,18.6,23 --strike`).
- `scene_fog` (on for the back face): the rock and storm use the environment's
  fog colour and density instead of the Wall's own dark haze.
- `wall_ambience.gd` (`WallAmbience`): synthesised sound, no audio files:
  moaning wind through resonant filters (louder near the Wall), deep rumble,
  thunder after each strike (delayed by distance), rock impacts.
- Shaders in `scenes/wall/materials/`. `wall_rock` uses the shared toon light
  but does its own haze (`FOG`), darker and colder than the scene fog, which
  bleached the face to pale blue. `wall_cloud` does the same for the storm.
- Test (needs a renderer): `godot --audio-driver Dummy --path . --script res://tests/wall_shots.gd`
  saves views to `user://shots/wall_*.png` and checks that all 16 mouths are
  open and the rock between them is solid. `tests/outpost_test.gd` still
  walks four trails into their tunnels.

- Back face: `TheWall.attach_back(beyond, gen)` (called in `beyond.gd`
  `_finish_loading`) puts a full-width Wall (seed 23, no rockfall, no sound)
  in front of the land beyond's 760 m south cliff, facing north. Exports
  `flat_half`, `half_extent`, `near_step`, `base_depth`, `collide_top`,
  `rockfall` make that possible. Test: `tests/wall_back_shots.gd -- --no-mobs`.
- Night: `sync_with_scene()` (every second) scales the Wall's haze, the storm
  and the foot mist by the environment's fog colour, so at night the Wall is a
  black mass with the eyes and lightning standing out. Preview with
  `tests/wall_shots.gd -- --night` (uses `TheWall.apply_night_preview`). When
  a day cycle exists, it only has to change the environment.
- Side ridges (`OutpostBuilder._build_ridges`): craggy meshes from
  `WallProps.rock_mesh(size, seed)` in the Wall's rock material; collision is
  still the old boxes.

Not done yet: a sculpted skull for the fossil (a primitive one was tried and
read badly).

## The Wallwood (`scripts/outpost/wallwood/wallwood_builder.gd`)

`OutpostBuilder._build_forest()` hands the forest between the ring road and
the Wall to `WallwoodBuilder`. It changes as you walk north: broadleaf oaks,
pale aspens, ferns and flowers at the road; dark tiered pines in the middle;
dead black trees, moss rocks and glowing fungus in the last stretch before the
Wall. Trees are procedural (curved trunks, branches, lumpy canopies), 4-6
variants per species, one MultiMesh per variant, foliage tinted per instance.
Trunks collide (cylinders grouped in 40 m strips). Every trail gets lanterns on
posts every ~21 m (some with real lights), edge stones, and cairns where it
meets the Wall. Trees keep 3.6 m clear of the trails (`_near_path`).

## The intro and the first night (`scripts/intro/`, `scenes/intro/`)

**Dec 24, the opening refurbished** (50 things, each judged 8 or more by a separate critic:
`docs/quality/opening_50.md`). Where it lives:
- `shadow_play.gd` + `shadow_sheet.gdshader`: the prologue as a painted, moving shadow-play; `intro_prologue.gd`
  runs it, Odric's voice tells it. The dream at the inn uses the same sheet. Pictures: `tests/shadow_play_shots.gd`.
- `title_card.gd`: the one design for every title (`hosts.show_title(title, under, hold, dusk)`; `dusk` = shade
  behind it, off over the climb).
- `climb_wayside.gd`: the bottom camp and what seven earlier climbers left at the bends, lanterns, waymark.
- `climb_rock.gdshader`: a photo laid from the nearest of 26 directions, so nothing is drawn out into streaks;
  moss by patches; `bare` for the Wall's own stone. Hand-made derivatives (textureGrad) are needed there, or
  every seam between two directions shows as a dotted line.
- `climb_scenery.gd`: `_ledge_beds` (broken stone under all ledges, near, plain and shadow copies), `_lip`
  (crags on the cliff's top, outside the town's wall), `_waterfall` (follows the rock, stays behind the road),
  `_spring_sill`, birds as one mesh with a beating shader.
- `climb_screen.gd` (Dec 24): the town is loaded but hidden by the cliff, so it is neither drawn nor cast into shadows
  while you climb (`RenderingServer.instance_set_visible`; the nodes' own `visible` stays theirs). Each thing has a
  steepness, the row is sorted by it, and the climb moves a mark along it. New things in town that must be seen from
  the road need nothing: a thing that shows over the edge is drawn. `climb_turf.gdshader` is apart from
  `climb_rock.gdshader` (same body) because only it uses `discard`, which makes every shadow of a shader dearer.
- `tour_props.gd`: what the tour stops show (the boot on the stall, the Wall stone you touch, the wall of keys).
- `beyond_satchels.gd`: the three lost packs, each with words of whoever dropped it.
- All words are in `intro_lines.gd`; the answer to Odric's "why did you climb" is kept and comes back later.
- Pictures without the town: `tests/climb_course_shots.gd` (`--only=camp,far,falls,shelf,under2,3.2.side`);
  the tour stops in town: `tests/tour_shots.gd` (opengl3, about 8 GB, run nothing else beside it).
- Traps: `wonder_ware` on hand-made meshes needs `"baked": 0.0` or they come out black. A step in `_rock_info`
  narrower than the 1.5 m grid shows as stairs. Recordings were made by machine and nobody has listened to them.

New game flow: title, class select, then `GameFlow` loads `scenes/intro/intro.tscn`
(a few prologue lines over black; Tab skips the climb), which loads
`scenes/main.tscn` with `Journey.intro_pending = true`.

- `journey.gd` is an autoload, **Journey** (`[autoload]` in project.godot).
  It plugs helpers into scenes as they load, so main.gd and beyond.gd are not
  edited: `OutpostHosts` into every main.tscn, `IntroDirector` into main.tscn
  until `SaveGame.intro_done`, `BeyondSatchels` into the beyond scene.
  It also owns the first quest (`a_bed_for_the_night`, same id the menus
  seeded, mirrored into `PlayerData.quests` so the quest log shows it) and the
  lodging rules. Gold and items are `PlayerData`'s; nights and intro progress
  are `SaveGame`'s (gold is mirrored into `SaveGame.gold`). Night cost is
  `SaveGame.NIGHT_COST` (10).
- `climb_trail.gd` (`ClimbTrail`): the last stretch of the mountain road, built
  at runtime on the cliff below the plateau (Dec 23: Noah found the old five
  ramps too easy; asked for about two minutes of rope bridges, missing planks
  and rock-to-rock jumps). Seven legs of 84 m, 15.7 m up each. Four ribs of
  rock stand out of the face and carry the ledges (`_ribs`, `ledges`); what lies
  between them is the table `COURSE` (kind, holes, rotten boards, missing rope).
  A place on the road is (leg, s): `road()`, `locate()`, `safe_spot()`.
  The rock is shaped round it in `_rock_info`: air behind crossings, a shoulder
  under ledges. The top leg ends level with the plateau at `OutpostArrival`.
- `climb_course.gd` (`ClimbCourse`) builds the crossings (bridges, plank walks,
  pillars, the fallen tree) and writes down `route`, the way a player goes.
  `timber_bag.gd` makes planks, poles, rope and lashings for one mesh per
  crossing (`climb_timber.gdshader`: grain, and the sway; collision stands
  still, so the sway is sideways and small). `climb_hazards.gd` moves what
  gives way: pale boards hold 0.75 s, gusts, creaks, pebbles.
- Falling: `IntroDirector` remembers where you last stood on the road; 9 m of
  fall, a landing 4 m lower or a second off the road, and you are back on the
  ledge before it after a 0.25 s fade, boards mended. Nothing is lost or loaded.
- After ANY change to COURSE, the ribs or the player's speed or jump run
  `tests/climb_course_test.gd` (walks and runs the whole way with the real body,
  1 min headless; also checks you can't get up without jumping). Pictures:
  `tests/climb_course_shots.gd` (climb without the town, Vulkan, 1 min;
  `--only=4.1.play` films a player crossing).
- Every pillar has a stake with a red rag (`ClimbCourse._stake`), because the tops lie
  below the rim. In sculpts, a `Loft` that runs exactly sideways has no thickness
  direction and grows a flat slab: give its rows a little slope.
- Traps: a crossing right after a hairpin has the leg below beside it: no
  pillars there. Collision ends of a deck must follow the road (`at()` past the
  ends) or they make a lip that stops people.
- `climb_scenery.gd` (`ClimbScenery`, built by ClimbTrail): boulders, cliff
  pines and bushes, grass and flowers along the path, the spring falls beside
  the trail (`falls_x`) and the lower town falls (x = +140), the Warden (a
  46 m colossus in a niche past the bottom camp, `statue_x`: sculpts `warden`,
  `warden_head`, `warden_arch` in `tools/sculpt/monuments.py`, bake with
  `bake_monuments.sh warden warden_head warden_arch`; keep the rock between him
  and the camp low, `_rock_info`; pictures `--only=warden`), prayer
  flags on the hairpins, circling birds, a cloud sea below. Renders:
  `tests/climb_shots.gd -- <prefix>` (xvfb + lavapipe in the cloud, ~5 min).
- `intro_director.gd`: climb (thought lines per leg, fall = back to the last
  landing; main.gd's fall_limit is lifted during the climb), arrival
  ("THE OUTPOST"), the guide Odric meets you, choice of the full tour or the
  short version, tour stops (markers `TourMarket`, `TourShrine`, `TourDuelRing`,
  `TourExchange`, `TourWallGate`), then the inn: Ilsabet the innkeeper explains
  the free first night and the cost after that, waypoints lead up the stairs
  to Room 1 (`InnStairsFoot`, `InnUpstairs`, `FirstNightRoomDoor`,
  `FirstNightBed`). Light turns golden at the inn; sleeping fades through the
  night to morning, marks the intro done and starts the quest.
- `outpost_hosts.gd`: the three story NPCs (Odric, Ilsabet, Quillon the
  assessor at the Loot Exchange), E-to-interact (talk, pay for a night, sell
  loot, sleep), quest tracker (top right), waypoint, toasts, fades.
  Markers are read by name; `FALLBACK` holds rough positions if one is missing.
- `guide_brain.gd`: walks an NPC to a point, waits for whoever it leads,
  steers round benches and fountains with feeler rays, leaves buildings by
  the nearest door, and pops to the target if it makes no progress for 7 s.
  Odric follows the streets (`g.town`, set by IntroDirector since Dec 21;
  before that he cut through houses and popped). Anyone with `town` set who
  ends up under the ground (it has an underside at y = -4 you can stand on)
  is lifted back out within 0.5 s, so `_wait_near` can't wait for ever.
- `dialogue_box.gd`: bottom panel with name plate, typewriter text, choices
  (1-4 or click). Freezes the player while open.
- `intro_lines.gd`: **every line of dialogue**, plus names (Odric, Ilsabet,
  Quillon). Edit words there. The outpost and the Wall have no names yet.
- `beyond_satchels.gd`: while the quest still needs loot, three glowing lost
  satchels near the shaft exit hold real loot items (cinder ore, frostpeak
  pelt, map fragment). Quillon buys every "loot" and "map" item in the bag.

Quest steps: rest (done on waking), cross the Wall, find loot, return home,
sell at the Exchange, pay Ilsabet for a night. Events: `Journey.notify(&"...")`.

Tests: `tests/intro_test.gd` (headless; climbs, walks the last leg, takes the
whole tour, sleeps, then runs the quest loop; ~2.5 min, its player enters the
inn by the door, it used to get pinned on the wall beside it) and `tests/intro_shots.gd`
(needs a renderer; saves `user://shots/intro_*.png`).

Not done yet: voices/sound, a real day/night cycle (the inn only swaps to the
golden-hour environment), saving the PlayerData bag (it is not persisted yet,
so loot carried across a restart is lost), the menus' sample seed (12 gold and
sample loot) still runs on first menu open.

## The main questline (`scripts/story/`)

Full story design (lore, cast, three acts, endings): the "The Wall: main
questline" doc (https://claude.ai/artifact/98RQMHvHfLXKJBDBhp3PaZ). Short
version: the Wall is a titan (the Sleeper) bound in stone to hold back the
wild light of the broken Beacon; the player is one of the Kindled, carrying
the light of one of five old crowns (one per class); Vesper the Lamplighter
is stealing sparks to relight the Beacon. All three acts are built (chapters 1-11,
three endings).

Act I starts by itself when "A Bed for the Night" is done (and on load for
older saves):
1. The Dimming Shard: Maren (Shrine) -> Warden Hask (Warden Lodge) -> lost
   camp on the Glasswind Steppe (built at runtime), 4 guardians, Wick's journal
   and the Unlit Lantern -> back to Maren.
2. What the Wall Remembers: Ilse Vane (Cartographer) -> Beacon of Aster, a
   full-screen vision, 5 guardians, the lantern figure on the ridge -> Odric's
   confession.
3. The Warden's Oath: the player's crown castle (shadow Duskhold, life
   Thornwatch, metal Frostfang Citadel, water Hollowmere Keep, dragon Ruins of
   Caer Vel), 6 guardians, Crown Sigil -> Custodian Aurel turns it into a
   legendary amulet -> Odric, the Act I finale: the Wall's great eye opens
   (and stays open: `Journey.flags.act1_done`).

- `main_quest.gd` (`MainQuest`): chapter data (`DEFS`, same shape as
  `Journey.QUEST_DEFS`; a third step entry is a count goal), `TARGETS` (what
  each step points at: an npc in the outpost or a site beyond), quest items
  (kind "quest": never dropped on death, never bought) and Sigils,
  `current()`, `ensure_started()`, per-player tokens.
- `story_lines.gd` (`StoryLines`): every line, plus the five crowns per class.
- `story_names.gd` (`StoryNames`): the Wall / outpost / land beyond / old
  realm / titan names are tokens ({wall}, {Outpost}...). Change the constant
  there to rename them everywhere in the questline.
- `story_outpost.gd` (`StoryOutpost`, added to main.tscn by Journey): Maren
  and Hask, story talks (E, priority 1 so they beat "Trade with" while the
  story waits on Ilse or Aurel), waypoint to the person or to the trail of the
  shaft nearest the next site, chapter title cards, reward toasts, finale.
- `story_beyond.gd` (`StoryBeyond`, added to the beyond scene by Journey):
  tracker + waypoint HUD, site triggers, the camp props, guardians (local-biome
  monsters, level 1/2/3; any still owed respawn when you come back within
  140 m), glowing pick-ups, the Beacon vision, the lantern figure.
- Hooks outside `scripts/story/`: Journey (story defs, counted steps
  `add_step_progress`, `step_label`, `flags`, `story_started` signal, plug-ins),
  OutpostHosts (`add_interaction(..., priority)`, tracker shows chapter and
  counts), PlayerData (`register_items`, kind "quest"), Combat
  (`take_all_loot` keeps quest items).
- Test: `godot --headless --path . --script res://tests/story_test.gd -- --no-mobs`
  (about 12 minutes; plays all three acts; `--act1` stops after Act I, `--act2` after Act II).
  `--ending=dawn|warden|home` picks the Beacon ending (default home). Dec 21: all three
  endings pass 96/96 on main after the gate/fissure/slope changes (~9 min each, run
  in parallel with separate XDG_DATA_HOME). The bot is invulnerable beyond the Wall
  (roaming PvP adventurers used to kill it and break "held the Beacon"), except for
  the Claim it must lose. Fixed then: the outpost quest marker now points at the
  nearest OPEN gate (`MainQuest.nearest_open_spawn`), never a sealed one; Vesper's
  vanish uses `MainQuest.squash_out` (never scale a physics body: Jolt floods the
  log); LootCache/SecretPlace stop if the scene was left mid-build.

Act II (Five Sparks, chapters 4-8) starts right after the Act I finale:
4. The Lantern in the Mirefen: Quillon (choice), 5 lantern lights to the
   Drowned Temple, Vesper (3-way choice), 3 Lanternbound ambush, Maren.
5. The Gardener's Grief: Odric, the Rootwarden at the Old Root Grove, race 2
   Lanternbound to the Spark of Thorn, then Maren (Shrine) or Quillon (400 gold).
6. Ash and Oath: Odric, queen's bridle at Caer Vel (chest_spot), Ashmaw at
   Cinder Hollow, Spark of the Wyrm.
7. Frost, Dusk and the Mere: Ilse, Hrimgar / Varkhul / the Hollow King at
   their castles (one spark each, crown letters), back to Ilse.
8. The Wall Opens Its Eyes: Maren, night (WorldTime.advance_to_hour(22)),
   `Combat.accord_failing` (in_safe_zone() is false for everyone), 5
   Lanternbound raid the Shrine, Vesper takes a spark, the Accord returns.

- Act II steps beyond the Wall are generic: `MainQuest.TARGETS` "kind" is
  reach / lights / meet / rivals / boss / pickup, handled in
  `StoryBeyond._act_two_step`. Sites: "temple", "caer_vel", "lair:<boss id>"
  (the boss's landmark `boss_spot`, or its spawn + offset). A boss step uses
  the spawner's boss if one is alive within 400 m, else spawns its own after
  3 s (so cooldowns and --no-mobs still work).
- `Lanternbound` (`lanternbound.gd`): npc.tscn crossers with a lantern who
  hunt the player (`Lanternbound.ambush(parent, center, n, player, on_death)`).
- Choices: `MainQuest.choose(id, pick, sway)` -> `Journey.record_choice` ->
  `flags.choices[id]` and signal `Journey.story_choice(id, pick, sway)`;
  sway keys odric, ilsabet, quillon, maren, hask, ilse, aurel, vesper (the
  NPC relationships thread's `People` autoload applies them).
  `MainQuest.is_foe(key)` reads People if it exists. Choice ids:
  quillon_glass, vesper_offer, thorn_spark, hask_help, vesper_shrine,
  odric_promise, sleeper_promise, claim, ending.
Act III (The Long Way Home, chapters 9-11) starts right after Act II:
9. The Titan's Ribs: Odric's confession (the Sleeper pays for every
   respawn), 3 Warden marks round the Titan's Ribs landmark, a vision and
   the dead titan's question (choice `sleeper_promise`: promised / truth /
   refused), 3 Lanternbound, back to Odric.
10. Highcrag Pass: Hask explains the Claim and gives a Warden's token; on
   the pass (80 m from the highcrag_pass spawn toward the Beacon) Vesper is a
   real npc.tscn fighter. "Invoke the Claim" calls `Combat.start_duel`, so
   it is an ordinary duel (ring, yield at 1 HP). Lose: she waits and you can
   re-invoke after 10 s (`flags.claims_lost`). Win: the spark she took at
   the Shrine comes back (`flags.vesper_took`). Killing her outside the
   Claim also ends it (choice `claim` = broken).
11. The Beacon: Maren's goodbye, then Vesper at the Beacon and the ending
   choice. Endings (`flags.ending`): dawn (relight with Vesper), warden (give
   your spark to the Wall), home (only if `MainQuest.sleeper_trusts()`).
   Each plays a vision; Odric's epilogue sets `flags.act3_done`.
- After the ending, StoryOutpost._apply_ending_look() recolours the Wall's
  great eye (gold for dawn, sea-green for home, closed for warden), and
  Odric and Maren get after-story lines. Crossing, loot and PvP are unchanged.
- New target kinds: echo (vision + choice), claim (duel), ending.
  `StoryBeyond.play_vision(lines, tint)` plays any full-screen vision.
- Not built from the doc: losing the Claim does not take your Sigil (she
  just keeps the spark until you win), and the dawn ending's walking titan
  is told in the vision, not shown.

## Day, night and game time (`scripts/time/`, `scenes/time/`)

A game clock with days and hours, and a sky and light that follow it in the
outpost and the land beyond. Nothing in main.gd, beyond.gd or the intro was
edited; it plugs in the same way Journey does.

- `world_time.gd` (`WorldTime`, static): the clock. `day()`, `hour()` (0..24),
  `clock_text()` ("18:40"), `part_of_day()` ("Dawn", "Morning", ... "Night"),
  `is_night()` (20:00-05:30), `night_amount()` (0 day .. 1 deep night, smooth),
  `sun_direction()`, `moon_direction()`, `advance_to_hour(h)`, `set_time(day, h)`,
  `sleep_until_morning()` (wakes at 07:00), `market_day()`.
  Speed: 30x from 05:30 to 20:30, 60x at night, so a day is ~40 real minutes.
  Change `DAY_SPEED` / `NIGHT_SPEED` to taste. (Since Jan 2: over the open side, see "Light, fog and puddles".) The sun rises behind-right of
  someone looking off the cliff, crosses the Wall's side of the sky (the art
  pass lights the town from the north) and sets out over the vista on the left;
  the moon rides the night sky over the vista.
- `game_clock.gd`, autoload **GameClock**: time passes only while main.tscn or
  beyond.tscn is the current scene. Adds a `DayNight` node to both as they load.
  Saved in `SaveGame.extra["clock"]` (`{minutes, created}`); a new journey starts
  day 1 at 15:30, an old save without a clock starts the morning after its last
  night. Signals: `hour_changed(h)`, `day_changed(d)`, `night_fell`, `dawn_broke`,
  `slept`. `skip_hours(h)`. Debug builds: F6 = +1 hour, Shift+F6 = +6 hours.
  Command line: `-- --hour=21.5`, `-- --no-daynight`.
- Sleeping: whenever `SaveGame.nights_slept` goes up (Journey.sleep_night(), the
  inn bed), GameClock waits for OutpostHosts' fade to black, then jumps to 07:00
  the next morning (the same morning if you lie down after midnight).
- The intro: while `SaveGame.intro_done` is false the afternoon runs at 0.4x and
  stops at 18:00; when the tour reaches the inn (IntroDirector swaps in the
  golden-hour environment) DayNight takes that as the cue and the sun really
  sets over ~8 seconds (to 18:45). The night lines and "Morning" now match the sky.
- `day_night.gd` (`DayNight`): works on a copy of whatever Environment the scene
  has, so the art pass's SSAO, glow, contrast and fog density stay; only colours,
  ambient, fog colour/density, saturation and the sky change. Looks are keyed by
  hour in `KEYS`/`LOOKS` (night, dawn, sunrise, day, golden, sunset, dusk); "day"
  takes its colours from the scene's own environment. Environments swapped in by
  others get the same treatment: duel lighting (CombatFX) is dark at night too,
  and `outpost_day`/`beyond_day`/`golden_hour` swaps are taken over.
  One DirectionalLight3D is the sun by day and a dim blue moon by night, so the
  Wall (`sync_with_scene` follows the fog colour) and the vista (reads the sky's
  `horizon_color` and the first directional light) follow on their own.
  Lamps: warm OmniLights outdoors (street lamps, trail lanterns, shaft torches)
  run at 0.45x by day and 1.35x by night; warm lantern glows 0.8x/1.5x; leaded
  window glass (`pane`) 0.7x/3.4x. Interiors (nodes with `town_door` meta), the
  Wall, characters and magic (blue/violet) lights are left alone.
- `scenes/time/day_night_sky.gdshader`: the art pass's painted sky (same uniform
  names as `art/shaders/stylized_sky.gdshader`) plus a moon with seas, wheeling
  twinkling stars and a faint star river; sun and moon come from uniforms, not
  LIGHT0.
- `clock_hud.gd` (`ClockHud`): plate under the zone label, top left: a half dial
  with the sun or moon, "Day 3", "18:40  Evening". Hidden during the climb and
  while the land beyond loads.
- Shops: `ShopCatalog` now restocks on `WorldTime.market_day()` (at 05:00 each
  day and every night slept) instead of only on nights slept.

Tests: `tests/day_night_test.gd` (headless, ~12 s: clock maths, day length, sleep,
market days, save, new-game start, outpost at noon and midnight, lamps, HUD,
duel lighting, intro sunset) and `tests/day_night_shots.gd` (renderer; saves
`user://shots/daynight_<view>_<hhmm>.png`, `-- --hours=6,12,23 --views=town,wall`).

Not done yet: NPCs going home at night / shops closing, weather, moon phases,
time passing in the intro prologue, night spawns beyond the Wall (the monsters
thread is adding those on its side with `WorldTime.is_night()`).

## Round minimap (`scripts/essentials/minimap.gd`, Dec 21)

Top right corner, in the outpost, the cave and beyond. Turns with the camera
(up = where you look, red N = north). `EssentialsHud` makes it and shares its
compass markers; gates come from `GateLocks.is_open`, so locked ones stay
hidden (the blue diamond is the nearest open gate home). Switch: Keys &
accessibility > "Round minimap" (`EssentialsSettings` "minimap").
- The world is never drawn a second time in play. `MiniCharts` makes the ground
  once a session behind the loading curtain: the outpost is the Map page's
  chart (`scripts/ui/menus/town_chart.gd`) plus a cave plan (cached; bump `PLAN_VERSION` if `_cave_plan`
  changes); beyond is painted by
  `minimap.gdshader` from the height grid, ground colours and trails.
- HUD panels in that corner call `Minimap.sit_below(panel)` after setting their
  offsets (quest trackers do). `Minimap.veil` fades them (homecoming card does).
- `MapCharts.capture_outpost` now starts below the Wall's overhang, so the Map
  page shows the forest and the trail to the fissure too.
- Test + pictures: `tests/minimap_shots.gd -- town|beyond OUTDIR` (opengl3, ~1-2 min).

## One place for passing words, real keys, loot at the side (Dec 23)

- **`Notices`** (`scripts/ui/notices.gd`, made by Essentials) is the only thing that shows passing words. Three rows low in the middle: short notices, spoken lines, the key prompt. Don't add a label of your own; call
  - `Notices.tell(text, seconds, title, sound)`: news, one at a time, in turn (deeds and companions' news come here too),
  - `Notices.quick(text)`: the answer to a key press ("Not enough mana."), now or never,
  - `Notices.say(who, text)`: story lines, never dropped; `Notices.shout(who, text)`: what people call out, waits for the story, forgotten after 5 s,
  - `Notices.ask(self, "interact", "Sit with Tam", rank)`: the prompt; `""` takes it back. The highest rank shows.
  - The old doors still work and lead there: `Combat.events.notice`, `CombatHud.notice/prompt`, `hosts.toast/subtitle`, `StoryBeyond.toast/thought`, `Secrets.notice`, `PeopleHud.notice/bubble`, `QuestHud.note`, `Mount.toast`.
  - They wait behind menus, shops and the loading screen. Big titles (`show_center`, banners) are still their own. Tip cards wait until nothing is being said; "The outpost is safe" also waits until the Accord holds.
- **Keys in text**: never write "E". `Controls.key("interact")` is the key the player bound, or the controller's button while they use one. `Controls.fill("Press {quick_heal}")` for sentences, `Controls.say(label, "{interact}  continue")` for a label that stays up. `call_mount` (H) can be rebound now.
- **`LootFeed.took(items, gold)`** (`scripts/ui/loot_feed.gd`): icons and names slide in at the right, best first. Used by packs and satchels.
- **New dot**: `PlayerData.is_new(id)` until `look_at(id)`. By kind of thing, so a second Wraith Ash is no news. Saved as `looked`.
- **Sell all loot** in shops: `ShopCatalog.loot_for/sell_loot`. Uses `Journey.sellable()`, so maps and the parts of your next upgrade stay. Says so when Quillon pays more. Buy back holds 40 kinds.
- Tests: `notices_test`, `key_words_test`, `bag_news_test` (headless, seconds), `raid_zone_test` (window).

## Favourites, the green arrow, bars that may fade (Dec 23)

- **Favourites**: F (Y on a controller) in the bag, a shop's "yours" list or the storehouse puts a star on a thing. `PlayerData.is_favorite/toggle_favorite`, by kind of thing, an upgraded weapon stays one, saved as `favorites`. Shops, "Sell all loot", the storehouse, "Store all loot" and DROP leave favourites alone. New ways to sell or store must ask `PlayerData.favorite_error(id)`. Dying, quests, crafting costs and gifts you pick yourself still take them.
- **Green arrow**: `GearCompare.beats_worn(id)`. Weapons against the best of the same family in any weapon slot (`WeaponBalance` power, 5% better or more), armour by its armour value, anything for an empty place. `ItemGlyph.mark(id)` draws both marks: bag, shop rows, storehouse, picked-up loot.
- **Fading bars**: setting "Fade health and ability bars when nothing is happening" (`bars_fade`, off at first). `CalmFade`: gone 4 s after you are whole, rested and out of a fight, back at once.
- Test: `bag_care_test` (headless, seconds).

## The zone name fades (`scripts/main.gd` `_set_zone`, Dec 23)

Coming into the outpost's safe zone shows its name for 4 s, leaving it shows
"OUTSIDE THE SAFE ZONE" in red for 8 s, then it fades (alpha only: the clock and
the intro use `visible`). While you are outside, the minimap's rim stays red.
Main asks `Combat.in_safe_zone(player)` every tick, like the rim, so the two
always agree. The safe ground ends 20 m into the cave: coming home through a gate
you start outside it, and it says so.
Test: `tests/zone_name_test.gd [OUTDIR]`, `tests/hud_agree_test.gd [OUTDIR]`,
`tests/raid_zone_test.gd [OUTDIR]` (the night the Accord fails) (xvfb).

## Quests put away with one key (`scripts/quests/quest_corner.gd`, Dec 23)

`QuestCorner` is the one quest panel under the minimap, in both worlds: the
story's part in gold, the tracked side quest's in sea-green, and the key in its
corner. Z (left on the D-pad, unless a duel is offered) hides or shows it all;
also in the Journal and Keys & accessibility. Saved as `EssentialsSettings`
"quests_hidden". Quests keep their progress, and walking into a story place
still plays it.
- New quest text: `QuestCorner.of(scene).part(color).put(title, words)`.
- Anything new that marks a quest in the world, on the compass or in big letters
  must ask `QuestCorner.hidden()` first. Gone when hidden: text, arrows, "!" and
  "?" signs, quest/beacon/romance marks, chapter titles. Kept: Stash, gates, way
  home, own marks, map-fragment X's, land the player asked the way to
  (`OutpostHosts.set_waypoint(..., asked = true)`).
- Gold is not a quest matter: it stands on the day and hour's plate, top left
  (`ClockHud`), with the inn nights paid ahead (Noah, Dec 30).
- Test: `tests/quest_corner_test.gd -- town|beyond [OUTDIR]` (xvfb, ~3 min).

## Genre essentials (`scripts/essentials/`, autoload `Essentials`)

Features every extraction game and open-world action RPG has, added in one
place. `Essentials` (autoload, after Journey) plugs into scenes as they load,
like Journey, so no other scripts were edited. Gap list and decisions left
open: the "Genre must-haves" Claude Doc in the project.

- `Controls`: every action with its default keys and gamepad buttons.
  `Controls.apply()` runs after each scene's own input setup: fills in missing
  actions with the same defaults, adds gamepad buttons, swaps in the player's
  own keys. Gamepad: LS move, RS look (`look_*` actions), A jump, B dodge,
  RB/RT attack, LB/LT block, Y talk/take, X duel, R3 lock, L3 sprint,
  D-pad up quick heal, down mark, left/right accept/decline. New actions:
  `quick_heal` (R), `mark_spot` (T). Add a new action to `ACTIONS` to make it
  rebindable.
- `EssentialsSettings` (`user://essentials.cfg`): UI size, colour-blind
  filter, HUD contrast, toggle sprint/block, stick speed/invert, vibration,
  compass, tips, autosave minutes, dynamic music, key bindings.
- `EssentialsPanel`: "Keys & accessibility" screen, opened from a button
  Essentials adds to every SettingsPanel's Controls page.
- `EssentialsHud` (outpost + beyond): compass strip (quest waypoint from
  OutpostHosts, Stash House, nearest shaft, nearest WayBack beyond, beacon,
  loot packs, bosses within 220 m, your mark), "Saving" sign, tip cards,
  death recap. Hides beyond.gd's text compass while on.
- `PlayerAssist` (child of the local player): quick heal, toggles, right-stick
  camera (writes PlayerController._yaw/_pitch), mark a spot, rumble, the
  situational tips.
- `Stash` + `StashMenu`: SaveGame.extra["stash"] = {items, gold}; "E Open
  your stash" at the StashHouse_Shopkeeper marker (via OutpostHosts).
- `Tips`: the tip texts; seen ids in SaveGame.extra["tips_seen"].
- Autosave: outpost only (nothing can be lost there), every 3 min by default,
  never during a duel, dialogue, shop or the intro. Calls Journey.save().
- `MusicDirector` + `MusicSynth`: moods calm / wild / fight / boss, crossfaded
  on the Music bus (adds a reverb). Placeholder loops are generated in code on
  a thread and cached in `user://music/`. Real music wins: drop
  `res://audio/music/<mood>.ogg` (or .mp3/.wav).
- Tests: `tests/essentials_test.gd` (headless, ~1 min, 79 checks),
  `tests/essentials_shots.gd` (renderer; `user://shots/essentials_*.png`).

## The Chronicle: homecoming tally, ledger, deeds (`scripts/chronicle/`, Dec 20)

Genre-favourites pass, part 1. Plugged in by Essentials (`Chronicle.attach` after polish).
- `chronicle.gd` (`Chronicle`, static): data in `SaveGame.extra["chronicle"]` = {stats, deeds, title,
  trips (last 12), gates, felled}. `DEEDS` (id -> name, how, title) and `LEDGER` are plain data:
  add a deed there and `award(id)` it where it happens. The open trip is a static var only, so
  quitting beyond the Wall never counts as a homecoming (that rule is still Noah's call).
- Trip: starts when the beyond scene is ready (`start_trip`), ends as the outpost loads
  (`end_trip_home`): haul = everything held now (bag + worn) minus at the start, valued by
  `PlayerData.item().value`, plus gold gained. Death beyond (`note_death`) ends it with no card and
  breaks the streak; the dropped pack's worth goes to `lost_value`.
- `chronicle_watch.gd`: kills (Mob, boss, elite, species), people bested, duels, reclaimed packs,
  distance walked (steps > 12 m ignored), last health fraction.
- `homecoming_card.gd`: the "HOME ALIVE" card (right side, 16 s, Space/Enter fades it).
- `chronicle_toast.gd`: "DEED EARNED" banner. `chronicle_tab.gd`: menu page **Chronicle (U)**:
  title picker (worn title shows in the menu header), ledger, last trips, all deeds.
- `fallen_notes.gd` (beyond only, added by attach): ~70 cairns with a chalk-scratched slate and a faint
  cold light (distance-faded) near gates, boss lairs (`boss_spot`), landmark sites, POIs and secret places;
  E reads it (SecretSpot, so the Secrets autoload shows the prompt). Lines point at what is really there
  (boss / secret / site / gate / wild). ~1 in 8 near sites or POIs marks a buried purse: a tier-1
  LootCache by the cairn. Read ids in chronicle `read`; deed "last_words" at 25. Built 4 s after
  ready_to_play, one cairn a frame. Placement is seeded by position, so cairns stay put.
- `wallbones.gd` + `wallbones_table.gd`: Wallbones, a poker-dice game with three regulars at The Ledge
  tavern (OutpostHosts interaction a few metres from the barkeep toward the door). Stakes 5/20/50, one
  re-throw (click dice or keys 1-5). `score()/compare()/rival_rerolls()` are static and tested. Net
  winnings = ledger "dice_won"; deed "bones" at 10 wins.
- Tests: `tests/chronicle_test.gd` (headless, 46 checks incl. Wallbones), `tests/chronicle_shots.gd`
  (renderer: card, page, dice), `tests/fallen_notes_shots.gd` (renderer, slow: the land beyond).
  Essentials does not plug into `--script` runs that add a scene in `_initialize`; the notes test calls
  `Chronicle.attach` itself.

## Loading screens, new toys (Jan 2)

- All 12 redone. Every painting moves by its own `_art_shader()`. Helpers in `ART_COMMON`: `stream` and `twinkle` (macros: a function handed TEXTURE makes the engine log errors), `fbm`, `within`, `lit` with `set_lamp()`. The old backdrop shaders (never seen since the paintings came) are gone.
- Toys: lanterns to fill and let go, constellations that get names, fireflies that form an animal while you hold, an aurora you draw, lilies to open, the desert sun with night and camp fires, drawing with embers and breathing with the volcano, crystals as an instrument, flocks that follow, silk ribbons, planting flowers, runes whose tune the relic plays back. `note()` plays on a five-note scale, so any order sounds well. Change `hint` at any time: the label follows.
- Sprites and sounds: `python3 tools/loading_bits.py` (`art/loading/bits.png`, `audio/ui/loading/`), read on the start-up thread. The title warms all 12 drawing programs off screen (`_warm_paintings`).
- Without a mouse: stick and A, or arrows and Space (`steer`, `steer_press`). Tips turn by themselves, with Q/E or LB/RB. A held toy keeps the curtain up.
- NOTHING MAY FLASH: run `tests/loading_flash_test.gd` after any change here (it caught the desert sun flicking day to night). Pictures: `tests/loading_play_shots.gd`. `tests/loading_flow_test.gd` also plays all 12 without a mouse.
- Loading time against main: the same (trip beyond 38.6 s against 39.5, home 14.9 against 14.9, headless in the cloud).

## Loading screens (`scripts/ui/loading/`, autoload `Loading`)

- Every heavy scene hop goes through `LoadingScreen.go(tree, path, info)`: title -> intro/outpost (GameFlow), prologue -> outpost, outpost <-> beyond (BeyondTravel), game -> title. The title -> class select hop stays direct (it's instant). If the autoload is missing, `go()` falls back to `change_scene_to_file`.
- How it works: an interactive painted vignette fades in, the scene loads on a thread (`ResourceLoader.load_threaded_request`), the old scene is frozen (process_mode disabled), the new one is swapped in behind the curtain, 8 frames settle, then the curtain fades. Scenes that build in `_ready()` still block the main thread for that moment; the curtain's last frame stays up, so no grey window. If the player has played with the vignette, it waits for a key / right-click / pad button ("PRESS ANY KEY TO CONTINUE").
- 12 vignettes in `vignettes/` (each = canvas shader backdrop + particles drawn in code + a toy): lantern_night, starfall, deepwood_fireflies, frostpeak_aurora, mirefen_waters, sunscar_mesas, ashen_embers, shimmer_prism, floating_isles, sea_of_clouds, verdant_petals, relic_shrine. Random each time, no repeats of the last 4, and 65% of the time one that suits the beyond region you're heading to (`REGION_OF_SPAWN`, vignette `tags`). Each has 3 random lore lines and a random shader seed.
- Painted backdrops: `art/loading/<vignette>.jpg` replaces the shader backdrop when present (`loading_vignette.gd` ~175). Dec 19: Noah supplied improved paintings for `frostpeak_aurora.jpg` (aurora over snowy peaks) and `starfall.jpg` (the Wall at night under the Milky Way), 2688x1512 like the others; keep his versions.
- Add one: extend `LoadingVignette`, set title/lore/hint/tags in `_init`, return fragment code from `_shader()` (helpers in `LoadingVignette.COMMON`: fbm, ridged, peaks, billow, star_field, below, finish), add its file name to `LoadingScreen.VIGNETTES`.
- `info` keys: destination, spawn, region, vignette (force one, for previews). Tips list: `LoadingScreen.TIPS` (keep them true to the game).
- Tests: `tests/loading_shots.gd -- <out_dir> [names]` renders every vignette with its overlay (needs a renderer; ~1 min in the cloud on lavapipe); `tests/loading_flow_test.gd` drives two hops with stand-in scenes in tests/loading/ and checks the key wait.

- **Dec 20 polish + speed pass** (thread "Polish loading screens and cut load times"):
  - Stage: painting and particle layers hang on one `_stage` that breathes (zoom 1.045 +- 0.012) and leans from the cursor. Input is converted to stage coordinates. Place things on the painting with `art(u, v)` / `art_uv(pos)` and `art_rect` (cover fit, 16:9), never fractions of `size`.
  - `_art_shader()`: optional canvas shader drawn over the painting (`ART_COMMON` header: `t`, `hash`). `load_later(path, cb)` reads extra textures on a thread.
  - sunscar_mesas: the painting is relit by the dragged sun (sky grade, stars, sun only where the sky is, so it sets behind the mesas; rims; relief light read off the brushwork; shadows of the 4 big mesas across the plain). Mask `art/loading/sunscar_mesas_mask.png` is made by `python3 tools/loading_masks.py` (r sky, g sky blurred, b foot row of the 4 big mesas). No alpha in masks: Godot's fix_alpha_border rewrites RGB under alpha 0.
  - shimmer_prism: rebuilt around the painted prism's corners (`PRISM`), light enters the facing edge, bends toward the base, leaves as a smooth 30-slice spectrum fan. Light wanders on its own when the cursor is still.
  - Fireflies / marsh wisps: no hard clamps (they piled up along a line); soft pull back instead.
  - Timing: `MIN_SHOW` 0.8 s, fades 0.3 / 0.6 s, settle waits only for quick frames with no worker job out (max 2.5 s). The curtain is held only while the player is still playing (`busy_for() < PLAY_GRACE` 1.5 s), not forever after one click. Leftover builder work after the lift goes on in thin slices (`Pace.end()` -> budget 4 ms, `Pace.finish()` once quiet); `Pace.lifted()` waits on `Pace.screen`.
  - Speed: `Pace.cached(what, fingerprint, job)` keeps a worker job's answer in `user://cache/built/` (used by the cobble band, `Cobbles.BAND_VERSION`: bump it when its code changes). Beyond builds only the arrival gate behind the curtain (`_make_other_gates` after the lift). Scripts/people models warm on a thread from boot. Cloud numbers: outpost hop 17-20 s -> ~7 s, beyond 21-24 s -> ~10 s.
  - `Pace.record` (tests) prints `LOAD PHASE` lines per hop and every worker job's time. Remaining big pieces beyond: landmarks ~3 s, scatter ~2.4 s, apothecary yard 0.3 s stall in the outpost.
  - Second pass (same thread): beyond scatter is planned per cell on all cores and cached (`beyond_scatter`, `BeyondScatter.PLAN_VERSION`; per-cell RNG, so the layout changed once), landmark site search is one cached job (`beyond_sites`, `SITES_VERSION`). Bump the version consts when that code changes. `SecretBuilder._g` no longer errors when the place is left mid-build. Cloud: beyond hop ~7.5-8.5 s cold cache of the session, ~5-6.5 s built phase on repeat trips.
  - PROPOSAL for Noah (not built, decision card open in that thread): "keep places loaded". Keep the outpost scene alive (detached, paused) while beyond, so the trip back is near instant, and optionally keep beyond alive too. Risks: ~30 scripts disconnect global signals in `_exit_tree` and reconnect in `_ready`/`_enter_tree` (would need checking one by one), autoloads attach per visit via `node_added` and one-shot `ready`/`built` signals, player state and group membership (e.g. `shafts`, mobs) would see both worlds, memory doubles. Safer variant: a settings toggle, default off, tested on Noah's PC first.

- **Birds, Dec 22** (Noah: "too geometric ... more realistic, though keep them representational
  and shadow-esque"): `scripts/ui/loading/bird_shadows.gd` (preload it, no class_name). Cranes in
  floating_isles, vultures in sunscar_mesas. Jointed 3D birds flattened to silhouettes: the wingbeat
  is worked out once on a worker thread into a small texture, the shader poses and soft-edges them,
  one draw for all (~2 us of script per bird). Shapes are the `CRANE` / `VULTURE` tables; look at
  every pose with `tests/bird_shadow_shots.gd`.


- **Smoothness pass, Dec 22** (Noah: "super glitchy when the loading screen first pops up", PRs 182, 187, 194, 203, 213, 225):
  - Before the curtain shows: it is drawn once off screen on the title (pipelines), the next vignette and painting are picked ahead, the old scene runs until the painting is in, and the scene load starts after the fade-in. Every `.gdshader` is loaded a few per frame on the title (`_warm_shaders`, main thread: a thread held up quitting).
  - Cold town (first load after an update): house meshes built on a worker (`TownMesh.commit_paced`); furnishing, ruins, districts, plaza, lanterns, signs a piece per slice. Worst frame 521 -> ~260 ms headless.
  - Gate hop: chests arrive one a frame (`LootCache._one_at_a_time`; ~30 at once was a 250-330 ms freeze), landmark small goods and BeyondMats surfaces packed on a worker, castle ward / drowned temple sliced, trail sign letters shaped on a worker. Worst frame ~340 -> ~110-130 ms.
  - `DayNight._scan_lamps` walks the town a couple of ms per frame (was 40-100 ms on arrival and every 20 s in play).
  - Finding stalls: `tests/load_stall_test.gd -- --only=continue,beyond --top=N --limit=0` plus `--deferred` (names the parent), `--in-order` (pieces in time order, each with the mark before it: an unlabeled gap is whatever ran after that mark), `--probes [--probes_in=beyond.tscn]` (splits the nodes' own _process), `--trace=NamePrefix` (stack of who adds it), `--physics`. Labels drift between runs on the 4-core cloud box: trust repeats.
  - Left (each ~80-130 ms headless): secret places (grotto, shaped, spire), "secrets: place" in the outpost, site hamlet/drowned temple, castle great hall, person body, weapon model, menu pages on arrival.
- **Shorter loads, Dec 23** (Noah: "loading screens take forever and glitch"; a critic thread checks every change, rules in the shared critic/smooth folder):
  - The headless trip beyond is ~24 s, but only ~10 s of that is main-thread work; the rest is ~2,300 loading-screen frames. The win is fewer near-empty frames: anything that waits on worker jobs one after another. `load_stall_test --totals` prints FRAMES and LIGHT (frames, and nearly empty frames, by the mark they ended after) to find them.
  - `Pace.cached` fingerprints must not hold nodes or other Objects: `var_to_bytes` writes object ids, new on every trip, so the scatter plan missed every time (PR 245).
  - Settle (PR 233, 241): no waiting on worker jobs; a frame where a builder marked a piece doesn't count as calm, at the full budget, within SETTLE_MAX.
  - PR 249 small places shaped one ahead; PR 251 gate blocks carved as one group task; PR 254 way-back crag arrays on a worker; PR 256 rests in hidden places (buried had none); PR 243 trail props within 80 m and fallen notes in sight are built before the lift; PR 241 shader wait + on_worker spins within the budget + chests at once behind the curtain.
  - Not fixed: the 30+ s first-start freeze is the driver building pipelines at the first draw (the queue probe doesn't see it); the first-sight warm-up on the title is another thread's work. Castles (biggest builder on the PC, 30-36 s "built" beyond) still shape on the main thread; moving that to a worker means deferring Shape3D/node creation out of the steps.


## The inside of the cave (`tools/cave/`, `models/cave/`, `scripts/wall/cave_model.gd`, Dec 22)

Noah: "The cave needs SEVERE work", floor, walls and lighting "underwhelming". Nine
rounds of shader patches on a 2.5 m mesh didn't do it, so the rock is now modelled
finely in Python, its light baked with Cycles, and the game only shows it.

- **The plan is still the game's**: `WallCavern` (ROOMS, LINKS, SPURS, `floor_y`, `sdf`,
  `_try_door`) decides where halls, tunnels, floor and the 20 doorways are.
  `export_plan.gd` writes that down and the modeller follows it. Change the plan ->
  rebuild the model, or doorways end up in rock. `WallCavern.COLUMNS` only matters
  to where doorways go; the columns you see are `layout.COLS`.
- **Rock** (`field.py`): one signed distance field at 0.5 m: ledges (hard and soft beds),
  broken blocks, flowstone curtains, columns, hanging teeth, scree against the walls,
  basins for pools, a hewn niche round every doorway. `ground()` keeps the walked
  ways (`layout.arrays` routes) and doorsteps level.
- **What stands where**: `layout.py` (hall heights, columns, pools, roof shafts, lanterns,
  fungus, crystals; `aside()` moves things off the walked ways by itself).
  `model.py` makes the pieces. Lanterns light the near halls and stop deeper in; the
  last ones have gone out. Hall colours: 0 daylight and teal, 1 green, 2 blue lake,
  3 low teal gallery, 4 violet, 5 red, 6 ice.
- **Light** is baked per point in three sets (daylight, lanterns, glow) and mixed by
  `CaveModel._set_light` (flicker, breathing, day and night). Real lights in the
  cave leave the rock out (render layer 20) and light only people
  (next point). `dark` in `cave_light.gdshaderinc` = how black the shadows may get.
- **People** (`cave_people_light.gd`, Dec 22; Noah saw Lily midnight blue before bright rock): two soft
  lights at the player, mixed from the baked light where they stand (`models/cave/people_light.res`,
  written by `tools/cave/people_light.gd`, which `pack.gd` runs), leave out rock and doorways. The
  sky's ambient light is swapped for the cave's `dark`. Lanterns' real lights now reach only doorways.
  Only the ground round the player is right: someone else more than about 9 m away gets the ambient light only.
  Check: `cave_shots.gd -- <out> p_hall,p_crack 12,19.2,21 lily` with `--rendering-method forward_plus`.
- **No mirrored or smeared rock** (`cave_rock`): side planes turn with the wall (`turn`), planes seen edge on
  are left out (`real`), loose ground stays off steep rock.
- **Shaders**: `cave_rock` (two or three texture layers by point weights), `cave_things`,
  `cave_mushroom` (caps, gills, spots; the mesh is `tools/cave/mushroom.gd`, 1152/288/80 triangles by
  distance, copies placed from `fungi` in cave.json), `cave_pool` (mirrors a picture of the hall baked from the water).
- **Mouth** (Dec 22, Noah: "smooth out this transition between the fissure and the outside world"): the
  model runs out through the Wall's face now (the mesh `WallCavern` built in GDScript is gone, so is its
  cache). `field.lip()` lets the cave's rock come round the edge of the crack and sink back into the
  Wall, here near, there far. The fangs' places come from `CaveDressing.fangs()` (exported, so ribs and the rest
  keep their random numbers); `model.fangs()` shapes them, `field` thickens the rock at their roots.
  Rock pieces nearest the face (`CaveModel.MOUTH_Z`) use `cave_rock` with `MOUTH` defined: sun and moon
  fall on them, their colour leans to the Wall's at the very edge, and they cast shadows.
  Outside, `CaveDressing._threshold` lays gravel (`cave_scree.gdshader`, `APRON`) over the forest floor,
  thinning out stone by stone, and it carries the cave's daylight on a few metres so the floor has no line.
  The last slab in `CaveModel._shade` stops a sun behind the Wall from lighting the floor through the rock.
  `cave_rock` writes its own fog (`CaveModel._fog`): full inside, a quarter of the scene's from outside; the
  Wall leaves the scene's fog out, and next to it fogged rock stood there pale as a ghost.
  The giant's ribs: `CaveDressing.ribs()` places them, `tools/cave/ribs.gd` shapes them into `models/cave/ribs.res`
  (run it after a change, no bake needed), `cave_bone.gdshader` ages them. Two are broken, their pieces lie below.
  Pictures: `tests/mouth_shots.gd` (real outpost, `--views=noah,front --hours=12,20`, two or three at a time).
- **Rebuild** (`pip install bpy numba scipy`):
  1. `python3 tools/cave/textures.py` (30 s, only if surfaces changed), then `--headless --import`
  2. `godot --headless --path . --script res://tools/cave/export_plan.gd -- /tmp/cave`
  3. `python3 tools/cave/build.py 12`; while working, one box: `build.py 6 -50,-440,45,-312 draft`
     (x0,z0,x1,z1; draft = no pool pictures; about 80 s)
  4. `godot --headless --path . --script res://tools/cave/pack.gd -- /tmp/cave`, then `--headless --import`
- **Pictures**: `tests/cave_shots.gd` (views at its top, about a minute, no outpost needed).
  Walk to all 20 doors: `godot --headless --fixed-fps 60 --path . --script res://tests/cave_walk_test.gd`
  (cave only, 2-3 min; `-- 0,7` = those doors). From town: `tests/outpost_test.gd`; gates: `tests/gate_locks_test.gd`.
- **Cost** (cloud, Dec 22): 150,000 to 1,020,000 triangles in view (old cave about 1.4 million), draw calls
  +/-30%. First load 9.9 s instead of 19.8 s (nothing is worked out on arrival any more).
  `solid.scn` is cut in 20 m squares, as one shape it froze the loading screen for 0.65 s.
  `cave_rock` branches: 4 to 8 lookups for most pixels, more where layers meet; walls plain, only the
  floor anisotropic. **Not yet timed on a real graphics card** (no runs on Noah's PC without a yes).

## Lily's house: the rooms (`tools/lily_house/`, `models/lily/`, Dec 22)

Noah: "redo all of the art to be super super high quality and make sure that the
entire house feels like magic". Both floors are modelled in Python (headless
Blender), lit by Cycles and packed for the game. The town's Apothecary spec has
`"rooms": "lily"`: `TownBuilding` then builds only the outside (walls with real
window holes, thin skin, no furniture, no lights) and `ApothecaryHome._rooms()`
puts `scripts/housing/lily/lily_rooms.gd` inside. In every game, not only hers.

- **Geometry**: `ground.py` (shop, brewing station, nook, stair, tree) and
  `upper.py` (bedroom under the blossom tree, sitting room, painted sky), from
  the pieces in `kit.py` / `props.py` / `shell.py`. House space: middle of the
  floor, +Z out of the front door, metres; shop floor .06, upper floor 3.955.
  `k.spot(name, p)` = places the game reads, `k.box` = what people bump into,
  `k.lamp` = light for the bake, `k.group(name, origin)` = a part that moves.
- **Nothing with flat facets** (Noah: "more curved and less geometrical, every
  detail of that house"): `lathe` rounds its corners and picks its sides by size,
  `tube` by thickness and bend; `board(round=)` rounds the corners of table tops and
  benches; petals and leaves get rounder as they get larger;
  `props.BOTTLES` holds the eight shelf bottles.
- **Her four door leaves** are loose parts, `rooms.parts["DoorFrontL" | "DoorFrontR" |
  "DoorBackL" | "DoorBackR"]`: hinge at the origin, painted on both sides. They
  rest open (rotation.y about 180 degrees); shut is `rotation.y = 0`.
  In the bake they block no light, so the wall behind them is lit when they shut; the
  back pair, out in the garden, takes the front pair's light. The right leaf carries
  the strip that covers the gap.
- **The storefront** (Noah: "this wall is right in front of the store and sign"):
  `TownBuilder.OPEN_FRONTS` is street that stays clear. Lamps, bunting poles, trees and
  old columns keep off it, and terrace wall inside it is not built. The big round sign
  hangs in its own bark frame at the street corner (`ApothecaryHome.SIGN`).
- **Old columns in town** (`town_ruins.gd _column`) are hewn plinth, turned base and
  fluted drums; a snapped one has its fallen piece beside it.
- **Bare patches in the cobbles** came from the ground mesh, not the stones: its 2 m
  grid skipped a dip and lay over them (`TownGround._fine`, `_buries_paving`).
- **Surfaces**: `textures.py` paints 30 layers into `art/lily/surfaces.webp` +
  `surfaces_relief.webp`; `pictures.py` paints her pictures. New layers go at the end of `LAYERS`
  (four to a row; raise `slices/vertical` in both `.webp.import` files when a row is added). The pages of
  her open recipe books are two of them (`page()`), written in La Belle Aurore (OFL, `tools/lily_house/fonts/`).
  Plaster gets a second, finer coat in `lily_house.gdshader`, so it stays crisp close up.
- **Light** is baked per point in four sets, mixed live by `lily_rooms.gd`
  `_set_light()`: lamps, daylight, cauldron, blossom tree. Tune by hour in `HOURS` and
  `CEILING` (the painted sky upstairs is night at night and day by day). Many
  candles cost nothing; only the sun and moon, and lamps for people, are live.
- **Rebuild** (needs `pip install bpy numba scipy`):
  1. `python3 tools/lily_house/textures.py` (30 s, only if surfaces changed; it also makes /tmp/lily_tex for the bake)
  2. `cd tools/lily_house && python3 bake.py 24 /tmp/lily_bake` (~8 min on 4 cores)
     For a small change of shape, `python3 bake.py like /tmp/lily_bake /tmp/lily_bake2` (3 min) gives every
     point the light of the nearest one in an earlier bake; pack that folder instead.
  3. `godot --headless --path . --script res://tools/lily_house/pack.gd -- /tmp/lily_bake` (10 s), then `--headless --import`
  `python3 look.py ground brew night` is a quick Cycles picture without baking.
- **Moves by itself**: brew (`lily_brew.gdshader`), fire, flames, steam, petals,
  motes, floating candles and books, quills, a stirring spoon, moon mobile.
- **Pictures**: `tests/lily_rooms_shots.gd -- <out> left,brew 21.5` (20 s; the
  views are named at its top, `near_*` are close-ups, `shut*` has the doors closed;
  `station:mending_draught` brews one at the bench).
- Not seen: from inside, the other floor is hidden except round the stair; past
  38 m the whole inside is, and the town's lit panes stand in the windows.

## Lily's garden: the fountain court and living flowers (Dec 23)

Noah: "Extend the garden to include a stunning fountain at the end where you have the option to
sit and look at it [...] carved from high quality material and be intricate. The water should look
sooooo good. The garden should be impossibly beautiful. Currently the plants dont even react".
All of it is in the home's own space (`ApothecaryHome`, +Z out of the front door): world x = -14.5 + z,
world z = -66 - x. In every game, not only hers.

- **Where**: a walled round behind the old end wall, `fountain_court.gd` (MIDDLE, RING, BENCHES, LAMPS). The
  ground under it is levelled by `TownBuilder.COURT_AT/COURT_R/COURT_NECK`; move both together. `at(angle, r)`.
- **Stone** is sculpted in Python (numpy, no Blender): `tools/garden/carve.py` (the library), `fountain.py` (about
  a minute to /tmp/gf), `court.py` (gate, bench, lamp, slabs), `paving.py` (an eighth of the pebble floor). Each writes raw
  meshes and one sheet (normal, and mask r = shade in the hollows, g = gilding, b = height). `tools/garden/bake.gd` packs them
  into `models/garden/*.res` with LODs (none on pieces under 800 triangles: they lose their shape). `fountain.json`
  holds the places the water needs (lips of the petals, bills, rims).
- **Water**: `fountain.gd` builds the streams from those marks; `fountain_pool` (rings from each stream, bent view
  of the mosaic, a short mirror through the depth picture), `fountain_fall`, `fountain_floor`, `fountain_spray`. All by
  `plant_wind.w`, no scripts. Anything see-through over the pool needs render_priority 1 or more.
- **Flowers**: `tools/garden/flora.py` sculpts 17 kinds (3 plants of each, 3 grades of detail), `bake_flora.gd` packs them into
  `models/garden/flora/`. `flora.gd`: `add(kind, xf, tint)`, `plant(...)` (drifts, low in front), `fill(...)`, `commit()`,
  `resize(where, size)`. Colours are in KINDS. Squares of 5.6 m; shadows are separate, in double squares with
  the plain grade, only for kinds over 50 cm: they were 308 draws before that, 44 after.
- **Plants spring back** (`scripts/plants/plant_wake.gd`, shader include `plant_wake`): a 64x64 texture that repeats every
  16 m keeps which way and when each 25 cm were trodden on; plants lean, stay while touched, then sway out.
  `PlantWake.join(material)` and `wake_lean` / `wake_bend` in the shader. The town's herbs (`herbs.gdshader`) use it too.
- **Sitting**: `fountain_seat.gd`, three benches. SHOTS is the camera's way round, measured from the bench. Mouse looks about,
  held jump lets the hours pass (`WorldTime.advance`), walking or E stands up. Test: `tests/fountain_seat_test.gd`.
- **Life**: `garden_life.gd`: butterflies, fireflies, koi, blossom are one MultiMesh each, moved in their shaders. Only the
  rustling (`audio/garden/rustle_*`, cut by `tools/garden/rustle.py`) is a script, eleven times a second, near you.
- **Seen from afar**: from outside a bed (`flora.beds`) each kind is one draw, which hides its squares through
  `visibility_parent` (`Flora._from_afar`). `resize` finds every copy of a plant by itself. The garden wall is drawn in four parts.
- **Marble in shade**: Forward+ skips `light()` where the sun's shadow is full, so anything a shader adds there for the shady
  side is lost; `garden_marble` adds a little EMISSION by `night_amount` instead. Judge it with `--rendering-driver vulkan`.
- **Sitting in a cloak**: `ClothDriver.seat_back` (metres behind the hips) and `seat_y` (world) keep tails and cloaks on a
  bench; set them for any other seat too, and seat_back = 0 when they get up.
- **Pictures**: `tests/garden_studio.gd` builds the garden without the town in about 40 s (views, `--hours`, `--cost=1`,
  `--film=N --walk=x,z:x,z` with `--fixed-fps 10`); `tests/fountain_shots.gd`, `tests/flora_shots.gd` show single pieces;
  `tests/garden_film.gd` films Lily walking through and sitting down (24 s, about 12 minutes in the cloud).

## Lily's house: living in it (`scripts/housing/lily/`, Dec 21)

Noah: sleep in the bed, use the chest, all new art, "the entire house feels like
magic". Only for a player who is Lily (`ApothecaryHome.lives_here()`).

- `lily_plan.gd`: where the bed, chest and so on stand, in the shop's own space.
- `lily_life.gd` (node "LilyLife"): **the bed**. From 18:30 it is "Sleep until
  morning" (one night slept, 07:00); by day "Lie down" offers a rest until
  19:00. She lies in the bed, the hours run past with the sky, she sits up and
  gets out, healed, and the game saves. Poses: `PoseDriver.begin_wake(true)`.
  **The chest** at its foot is `Stash.LILY`, 30 spaces, free, saved in
  `SaveGame.extra["lily_chest"]`.
- For the potion game (`scripts/alchemy/`) `ApothecaryHome` gives `cauldron`,
  `mortar_spot`, `bottling_spot`, `counter_spot`, `shelf_spots`, `tray_spots`,
  `book_spot`, `brew_view`, the radii, the loose `tools` (Pestle, Spoon,
  Bellows/BellowsTop) and `brew_look()` / `brew_flash()`. Keep these names.
- Test: `tests/lily_life_test.gd` headless (~70 s), `-- --shots=DIR` with a renderer.

## Storage and land (`scripts/housing/`)

Renting at the Stash House until you can afford land, then one of seven plots,
for good, and a manor on it that grows room by room (Dec 30, in place of
Cliffside Row's four plots). Essentials adds `Housing` to the outpost.

- `StorehouseLease` (static, SaveGame.extra["storehouse"]): tiers shelf / bay /
  strongroom = 15 / 35 / 70 spaces at 6 / 15 / 36 gold a week. First week of a
  shelf is free (once). Pay up to 4 weeks ahead; switching size credits the
  unused days. Rent counts WorldTime.day(); when it runs out the space is
  sealed (no in, no out, nothing lost) until you pay what's owed (capped at 14
  days) plus a week. `migrate()` gives old saves with a stash a week that fits.
  `reminder()` toasts once a day on the last day / when sealed.
- `Stash` stores: `STASH` (rented), `HOME` (the trunk in the hall, 30 spaces,
  SaveGame.extra["home_store"]) and `"manor/<slot>/<n>"`, a chest you bought (20
  spaces). Every call takes an optional `where`. `put_away(id)` ignores the limit.
- `Homestead` (static, SaveGame.extra["homestead"], v 2; rules and prices are at the
  top of the file): seven 30 x 30 m plots, 900 to 4800 gold. Cottage, four rooms
  round the hall, second storey, three rooms upstairs; builders finish at 06:00.
  Eight kinds of room, each once; up to four chests a room; any room can be made
  into another kind. A save from before is paid back in full (`settle_old`), its
  goods wait in HOME and Maud hands them out until there is a manor.
- `manor_house.gd` draws the house (22 x 16 m) from that state: walls between rooms
  are drawn once (`WALLS`, `WALLS_UP`), so any set of rooms makes a whole house.
  `manor_rooms.gd` furnishes rooms. `plan()` decides where stands, boards, plinths and
  chests go; the save keeps shown things by their number there, so changing SPACING or
  the order of places moves what people put up.
- `HomesteadSite` (Node3D "Manors") builds land, house, scaffold and shown things as
  separate nodes and rebuilds only what changed (`refresh()`, `settled()`).
- `Housing`: Maud's desk, buying, the builders' plans (at the gate and on the hall
  table), chests, armor stands (swap whole suits), boards and plinths, sleeping.
- Fast travel once the second storey stands: `map_tab.gd` `_travel_home`, from
  anywhere in town, or beyond the Wall while standing at an open gate.
- "Sleep" at any bed: `scripts/housing/bed_side.gd` (`BedSide.meets`): within 0.8 m of the bed and looking at it.
  In a manor a door you look at comes before the chests and stands beside it (`DoorKeeper.looked_at`).
- Arriving at the manor (`Homestead.arrives_home`, a choice at the gate and the plans table, off at
  first, from the cottage on): `main.gd` `_place_returning_player` puts you at your door when you come
  back through a gate or load the game. Whoever dies beyond still wakes in the Moonwell.
- The ground: `TownGround.level_plots()` levels the plots after everything else.
  `without_plots()` gives the land as it was; terraces and the planting dice look at
  that, so nothing else in town moved. Trees that fell on a plot are thrown away
  (`_taken`). Moving a plot: change `at` and `way` in PLOTS and run housing_test,
  which lists whatever of the town stands on it.
- Compass: any Node3D in group `compass_markers` with metas `compass_kind` and
  `compass_label` shows on the EssentialsHud strip (your manor = "land").
- Tests: `tests/housing_test.gd` (`-- --rules`: 5 s, without the town). Pictures in
  half a minute: `tests/place_studio.gd -- --only=none --with=plots
  --manor=<plot id>,<0 to 8>[,work][,full]`, views named `Manor/x` are in the house's frame.
- **What hangs on a board or stands on a stand or plinth is chosen on a page of its own** (`scripts/housing/show_pick.gd`, `Housing._from_bag`): a short list, and the thing up close on the very spot, in a small world of its own (`ManorDress.draw_board/draw_stand/draw_plinth` and `ManorRooms._things`, so it looks as in the room). Questions in the talk box draw pictures at most 34 points wide: never put a large picture there. Test: `tests/show_pick_test.gd` (10 s; `-- --shots=<folder>` with Vulkan for pictures).

## Skill trees and leveling (`scripts/skills/`, Skills tab)

- `ClassSkillTrees`: each class has three branches of seven skills and one
  ultimate (22). Grid 9 x 6; rows open at levels 1, 3, 7, 12, 18; the
  ultimate at 25 once any keystone is learned. Four actives per class.
  Voidborn: Veil / Hollow / Abyss. Verdant: Grove / Thorn / Bloom.
  Argent: Bulwark / Vanguard / Quicksilver. Tidebound: Current / Deep / Mist.
  Wyrmkin: Flame / Scale / Fury.
- `SkillTreeData` (menus folder): class tree + the shared Blade & Hammer,
  Staff & Wand and Wanderer trees; `blocker(id)` says why a skill is locked.
- `SkillRuntime`: sums each skill's `mods` per rank (list at the top of the
  file) and applies them. Hooks in other files, keep them when editing:
  `Combat.deal_damage` (before_damage / after_damage, both paths),
  `Combat.on_monster_death` (on_monster_kill gives XP),
  `Combatant._apply_class_traits` (apply_stats, also adds the SkillCaster),
  `Combatant.defend` (parry window, block bonus), `_try_dodge` (cost),
  `ShopCatalog.sell_price`, `PlayerData.use_item`, `Controls` (skill_1..4).
- `SkillCaster` (child of the local player): keys 1-4 use
  `PlayerData.ability_slots`, cooldowns, costs, charges, heals over time,
  zones, keystone triggers, level-up banners, PvP/duel XP, extra loot/gold.
  Abilities hold a short cast pose by putting the Combatant in STAGGER for
  0.25-0.4 s (no edit to the pose code). `SkillAbilities` = the 20 abilities,
  all damage through `Combat.deal_damage` with `info.ability = true`.
  `SkillFx` = their looks (glow meshes + CPUParticles3D). `SkillBar` = HUD.
- Leveling: 1-40, 1 point a level, 2 at 10/20/30/40. XP to next =
  90 + 55k + 3k^2 (k = level - 1), ~101k total. Kill XP beyond the Wall
  is carried (`PlayerData.carried_xp`): die there and half is lost, get home
  alive and it banks with +25%. Bosses' first kills give double XP.
- Respec: "Unlearn all" in the Skills tab, outpost only; first free, then
  25 gold x level.
- Open: no gamepad buttons for skill_1..4 yet; NPC stand-ins don't use
  skills; ability effects not yet looked at in a 3D render.
- Tests: `tests/skills_test.gd` (headless, ~1 min, 678 checks: data, XP,
  carried XP, respec, save round trip, every ability on monsters, passives),
  `tests/skills_shots.gd` (renderer; `user://shots/skills_<class>.png`).

## People: personalities, loyalties and voices (`scripts/people/`, autoload `People`)

Twelve regulars live in the outpost (PeopleRoster.REGULARS): Ardan Vey (veteran), Kes
(thief), Sister Ottoline (healer), Captain Dorran Ashby (ex-watch), Mordecai Thrale (relic
dealer), Pell Brightwater (drinker), Wren Ashdown (scholar), Grenn Halvard (raider), Seraphine
Duval (duelist), Tam Fennick (youngster), Margery "Madge" Coyle (trader), Old Jory Thistle
(trapper). Seven feuds: Ardan/Grenn, Ottoline/Mordecai, Dorran/Kes, Seraphine/Madge,
Wren/Grenn, Jory/Pell, Tam/Kes. The story cast (odric, ilsabet, quillon, maren, hask, ilse,
aurel, vesper) has entries too, for voices and opinions.

- `people_roster.gd`: who they are (traits courage/greed/honor/warmth/temper/humor, voice,
  kit, haunts, friends, rivals with reasons, starting feelings).
- `people_lines.gd`: every word (greetings per tier, memories, gossip, barks, raid calls,
  24 personal scenes in SCENES, 7 quarrels in DISPUTES).
- `people.gd` (autoload People): affinity toward you (-100..100, tiers nemesis..sworn),
  reactions by traits to tagged deeds (TAG_WEIGHTS), ripples to friends and rivals, memory,
  daily mood and "away on a run", party (max 2, joins at 25), betrayal_chance, thefts by
  greedy foes while you sleep (become Combat grudges: duel them with G), held packs,
  Journey.story_choice sway (1 unit = 8 points, "#tag" keys = reputation), save in
  SaveGame.extra["people"]. Hooks: Combat.events killed / loot_taken / duel_ended,
  GameClock day_changed / slept. Plugs PeopleOutpost into main.tscn and PeopleBeyond into
  beyond.tscn; `-- --no-people` skips both.
- `people_mind.gd`: picks and combines lines (greeting + memory, chat, gossip, quirks).
- `people_outpost.gd`: spawns them, daily routine (haunts by hour, inn at night, party waits
  at the Wall gate), barks and rival snipes, the talk menu (scenes, quarrels in person, chat,
  gossip, join/leave, gifts, pack back, make peace with foes), share-the-haul after a raid.
- `people_beyond.gd` + `companion_brain.gd`: companions follow and fight what threatens you;
  when you fall a loyal one carries your pack home, a disloyal one takes it; a companion
  who turns sour leaves or attacks; foes may ambush you (`-- --ambush` forces it); sworn
  friends may come running when you're low.
- `people_voice.gd`: "spoken" = the voice bank first: every sentence pre-rendered by the
  Kokoro-82M neural voice (Apache 2.0, offline) in each person's own cast voice, at
  `audio/voices/<voice>/<md5 of sentence>.ogg`. A line plays from the bank only when all its
  sentences are there (never two voices in one line); otherwise the system text-to-speech
  voice (project setting audio/general/text_to_speech=true) says it and, in debug builds, the
  missing sentences go to user://voice_missing.tsv. To add or redo voices:
  1. `godot --headless --path . --script res://tools/voices/dump_lines.gd` (lists every known
     line and its speaker into tools/voices/lines.tsv),
  2. `python tools/voices/render.py` (renders what's missing, including voice_missing.tsv;
     `--voice kes --force` redoes one person after changing CAST in that file),
  3. `godot --headless --path . --import`.
  Hums (Dec 22, Noah: "hmmm" was read as the letter m): a sentence that is only "Hm.", "Mm.", "Hrm." is
  made by tools/voices/hum.py (the person's own closed-mouth m, held; needs pyworld), not by Kokoro.
  `render.py --hums` redoes them all. Any other word with no vowel is spelled out by Kokoro: respell it in `say_as`.
  Strangers (not on the roster) get one of six stranger voices picked from their name.
  "murmur" =
  synthesized babble per person (formants, pitch, speed, breath, gravel); "off". Every
  DialogueBox line gets a voice (new signals DialogueBox.line_shown / box_closed). Choice in
  the Settings tab, stored in user://people.cfg.
- Other edits: Combat.can_harm (same "party" meta never hurt each other), Friends tab
  (bond line, memory, working invite for regulars).
- Test: `godot --headless --path . --script res://tests/people_test.gd -- --no-mobs`
  (~1 min, add `--quick` for the data-only part).

## Lily's four: the romances (`scripts/romance/`, Dec 21)
Only for a player who is Lily. Four grown people whose stories run beside the main questline, eight scenes each. She may
court one, stay friends with all of them, or keep to her potions; nothing in the main story needs any of it.
Names and stories are Claude's; Noah hasn't said who they should be, so they can be changed.
- **Juno Calder**, 28, glassblower behind the Emberforge (loud, warm, calls Lily "Moss"; some of her glass is cold, and holds
  somebody). **Bastian Ashby**, 34, walks out past the Wall for the lost (courteous, tired; Captain Dorran's son, not speaking).
  **Cass Wick**, 29, left the lantern-bearers and climbs over the garden wall at night (wry; brother of the boy Wick, whom
  Maren mourns). **Thessaly Rook**, 31, first voice of the Players' Stand (grand, teasing, "Wildflower"; has half of the
  Wall's lullaby in her head).
- `romance.gd`: the rules, all static, kept in `SaveGame.extra["romance"]`. The top of the file explains how a scene is
  written. A scene waits for its chapter (`stage` = main quests done) and the one before it, one a day per person.
  Answers with a heart are flirting; two of them and that person asks in scene 5. One sweetheart at a time; parting is a
  talk-menu choice. Scene 7 is the night before the Beacon (gone after it), 8 comes after the ending and knows which.
- `lines_*.gd`: every word. `suitors.gd`: looks, clothes, hours and places, what they order and bring, keepsakes.
- `romance_outpost.gd` (added to the town by `People`): the routine by hour, knocks at the shop door, notes under it, the
  talk menu (chat, a present once a day, an evening together, telling them, parting), barks, morning presents, meeting her
  at the gate after a crossing. As customers they go through `ApothecaryWork.come_in` with their own `SHOP` words.
  `place()` gives two standing spots; `_roomy()` shifts them until nothing is in the way, so moving stalls is safe.
- `scene_player.gd`: fade, bars, its own camera (picks the open side, cuts to whoever speaks), moods and small gestures.
  The display is moved off screen (layer offset, sign layers 0), not hidden, because the clock and quest signs set
  `visible` every frame. A kiss is a step closer, eyes shut, the picture goes dark, and it is told in a line.
  Poses: the `Combatant` clears anything on the PoseDriver it didn't ask for, every frame, so its `_process` is off for the
  two of them while a scene plays (`_own_bodies`). `{"sit": true}` seats them on the garden bench: feet stay on the ground
  because they stop colliding with the plank, and `VrmBody.lap()` lays a skirt over the thighs instead of up in front.
- `keepsakes.gd`: bench by the lavender, and what each leaves in the house and garden. Placed from
  `ApothecaryHome.from_door` and home-local (-6.0, -4.6); check it when the house or garden moves.
- `scripts/characters/vrm_face.gd`: blinking, lips (see "Lips that fit the words"), moods. **Every** VRM person has it within 14 m, whoever talks within 30;
  `VrmFace.set_mood(body, "joy|fun|soft|sorrow|surprised|angry|")`.
- Friends tab: whoever she has met is at the top of Companions, with hearts, a line and where to find them.
- Voices: keys juno, bastian, cass, thess, lily (and a few lines for Dorran, Maren, Hask, Odric), 722 lines, one take per
  line, checked word for word by a recogniser. The four speak with Qwen3-TTS 1.7B (Apache 2.0) since Dec 22: each voice is
  the reading in `tools/voices/cast/<key>.flac`, and every line is said in it. Dorran, Maren, Hask and Odric stay on Kokoro
  like the rest of the town. Cast and recorder: `tools/voices/lily_shop.py`, lines from `dump_shop.gd`
  (it reads `Romance.spoken()`), then `pack.py`. `romance_test` fails if a line has no recording: change a word, record it.
- Test: `tests/romance_test.gd` (`-- --only=rules` 2 s, `--only=places` 1 min, `--love=<key>` plays all 32 scenes, 3 min).
  Cost: all four beside her measured the same process time as none (within noise).

## Shaft gates and Wallwood trails (`scripts/wall/shaft_gate.gd`, `scripts/outpost/wallwood/wallwood_trails.gd`)

Every shaft mouth is an ancient carved gate (`ShaftGate`, built by
`OutpostBuilder._build_shaft`; trigger, labels and tunnel rock stay there and
did not move). The look follows the region the shaft leads to:
`ShaftGate.SPAWN_REGION` maps each BeyondTravel spawn to one of 8 `STYLES`
(verdant, deepwood, frost, mire, sunscar, ashen, shimmer, stonehorn): stone
colour, faded paint, moss/lichen, snow/sand/ash cover, carving motifs, glow
colour, arch shape (round, pointed, corbel, lintel, pylon), guardian head and
held item, crest sculpture, and extras (ivy, roots, icicles, reeds and pools,
sand drifts and an obelisk, obsidian shards, crystals and floating stones,
standing stones). Each gate: carved jambs with a glowing glyph strip,
voussoir arch with a medallion keystone, carved tympanum, frieze and name
tablet, two ~8.5 m guardian statues (some broken, head on the ground),
braziers, rubble, a flagstone forecourt with an inlaid medallion, and a carved,
ribbed tunnel lining up to a veil in the region's colour. One mesh and one
static body per gate (TownMesh); surfaces named `g_*` get region materials.

Carving is a shader, `scenes/wall/materials/ancient_stone.gdshader`: styles
ashlar / carved panels / frieze / rock-cut / medallion, 12 motifs (spiral,
interlace, vines, glyphs, sunburst, scales, crystal facets, eye, procession,
serpent, antlers, waves), worn-away patches, pigment in recesses, moss,
lichen, cover, cracks (can glow: Ashen Reach), pulsing glyph inlay. Per-gate
variation via instance uniform `gate_seed`.

`TheWall.carved_gates = true` moves the rock fangs above the gates and drops
the side fangs where the guardians stand.

Trails: `WallwoodTrails.make_path()` gives each shaft a smooth winding trail
(centripetal Catmull-Rom, lazy S bends, straight into the forecourt); about
half fork around a mossy boulder, a glowing-mushroom stump or a tiny candle
shrine. Painted into the floor since Jan 1 (`wallwood_floor.gdshader`; before, ribbons:
ruts, pebbles, mossy stepping stones, fallen leaves/needles, ragged edges),
with fairy rings, waystones with glowing glyphs and fireflies. The Wallwood
keeps trees clear of `_paths` (coarse trails) plus `_clear_paths` (forks and a
glade before each gate); its lanterns and edge stones follow the curves.
`outpost._trails` holds the dense curves.

Test (renderer): `godot --audio-driver Dummy --path . --script res://tests/shaft_gate_shots.gd`
checks 16 triggers unmoved, every mouth open at three heights, every trail
free of colliders, and saves `user://shots/gate_*.png` (one gate per region,
trails, tunnel). In the cloud the process can hang after quitting; the shots
are saved before that.

## Loot (`scripts/loot/`, Dec 2026)

Everything you find beyond the Wall that isn't a weapon or armour.

- `loot_catalog.gd` (`LootCatalog`): 130 items as data rows (name, category,
  rarity, value, weight, look, regions, description). Categories: monster
  parts, herbs, ores, gems, treasures, curios, boss trophies, trinkets (rings
  and amulets with real effects while worn), relics, region maps, elixirs.
  It also defines the 30 monster loot ids that had no entry (incl. the 7 boss
  relics). `PlayerData.item()` asks it after ItemCatalog, and
  `LootCatalog.decorate()` gives loot icons to items defined elsewhere
  (MOB_LOOT, SAMPLE_ITEMS) without touching their values. Values are the
  economy thread's to tune.
- Trinkets: `extra.mods` use SkillRuntime mod keys (max_health, armor,
  resist_fire, dmg_pct, crit_chance, move_speed_pct...).
  `SkillRuntime._recompute` adds the worn ring + amulet via
  `LootCatalog.add_worn_mods`, and re-applies on "equipment" changes.
- Collections: hold every piece and they join (`LootCatalog.watch_collections`,
  started by `LootCache.attach`): the Wanderer's Chessmen (8 pieces, one per
  region), the Sundered Crown (4 shards), Lanterns of the First Wardens (3).
- `loot_tables.gd` (`LootTables`): pools built from each item's regions.
  `monster_bonus(mob, rng)` (called at the end of `Mob.roll_loot`) adds
  region drops on kills (MOB_BONUS / BOSS_BONUS consts).
  `roll_cache(theme, tier, rng)` and `cache_gold(tier, rng)` fill chests
  (themes vale, deepwood, frost, badlands, mire, ashen, shimmer, highlands,
  outpost, vault; tiers 1-5). All chances are consts at the top.
- `loot_cache.gd` (`LootCache`): tiers 1-5, model from ChestModels (below). Walk up and the lid opens and a LootBag appears (E to take).
  `LootCache.attach(beyond)` (one line in beyond.gd) puts a reliquary in
  every castle hall (at chest_spot) and an ornate chest at every landmark
  site, and turns any node in group `loot_spots` (metas loot_theme,
  loot_tier, loot_yaw, loot_hidden_model) into a cache. `-- --no-loot` skips.
- `loot_models.gd` (`LootModels`): 68 hand-shaped toon models built from
  primitives (gems, pelts, crowns, chess pieces, potions...).
  `LootModels.build(id)`; unknown ids get a shape guessed from kind/slot/name.
- Icons: `art/items/icons/loot/<id>.png`, rendered by `tests/loot_icons.gd`
  (needs a renderer; `-- extra=id1,id2` renders loot other systems register).
- Test: `tests/loot_test.gd` (headless, ~8600 checks, ~20 s).

### Map fragments you can use (`treasure_maps.gd`, `TreasureMaps`, Dec 22)

Noah: using a fragment puts an X on the map over something important you
haven't found; the more important, the rarer. Rarity is the rule:
uncommon Torn Map Scrap = a hidden chest; rare regional fragments = a hidden
place or wonder in that region; epic Warden's Survey Sheet = a guarded hoard,
a town or a great place of the north; legendary Chart of the Dead Kings = a
castle's hidden weapon or the Wardens' Vault. A new kind of find needs a line in
`remember()`, `is_found()` and `label()`.

- `beyond.gd` calls `TreasureMaps.remember()` once everything has its place.
  The list is saved, so fragments also work in the outpost after the first
  crossing (before it they are kept, with a line saying why).
- Nothing left at a rank: same rank in another region, then rarer, then
  commoner. Everything found: the fragment is not used up.
- X's live in `SaveGame.extra["treasure_marks"]`. `EssentialsHud._scan` (twice a
  second) rubs out found ones and shows the nearest three on compass and
  minimap; the Map page shows all.
- Mapmakers sell scraps and regional fragments only (`SOLD`), one of each a
  day. "Sell all loot" leaves usable maps in the bag once the intro is over.
- Test: `tests/treasure_maps_test.gd`; pictures: `tests/treasure_maps_shots.gd`.

### Sculpted parts of chests (`loot_chests.gd`, Dec 22)

`TownMesh` boxes cannot do wicker, roots or worn stone. Such parts are shaped on the loot bench (`scripts/loot/loot_chests.gd`, centimetres) and listed in `LootModels.PARTS`; `tests/loot_bake.gd` bakes them to `art/items/loot/chest_*.res` (run it after every change, `loot_test` compares). A chest hangs them on with `info.grown` (body) and `info.grown_lid` (hinge space): `[[part id, Transform3D], ...]`. The finish `"rock"` is the land's own photo stone (`rock_prop_pbr` with `carved`: vertex colour is the dirt in the cuts).

### Chest kinds (`scripts/loot/chest_models.gd`, `ChestModels`, Dec 20)

Noah asked for many kinds of chest, plain to amazing, all far more detailed
than the old box-and-cylinder. 15 kinds, each built from real parts (separate
boards, barrel-lid staves, iron straps with rivets, hasps, padlocks, side
handles, filigree scrolls, claw feet, gems, runes) with TownMesh, so a chest is
two meshes (body + lid) whatever its detail:
satchel, hamper, crate, footlocker, trunk, traveller (plain); rootbound,
bonebound, frostbound (wild, themed); ornate, royal, reliquary (chapel with a
gabled lid and glowing arched windows), casket (stone, slab slides aside),
vault (steel, rune dial), hoard (gold dragon scales, horns).
- `ChestModels.pick(tier, theme, seed)`: kinds by tier range, themed ones 3x
  likelier in their regions (KINDS table at the top). Same spot, same chest.
- `ChestModels.make(node, kind, seed)` -> {pivot, open, slide, light, size...};
  `draw_closed(tm, kind, seed, pos, yaw_deg)` draws into a building mesh.
- Used by: LootCache (`kind` export or `loot_kind` meta; model built deferred
  so the position seeds it; lid opens by the kind's own angle, the casket
  slides), castle halls (LootCache now builds a reliquary or royal coffer at
  chest_spot instead of the castle drawing a static chest), secret caches
  (non-casket ones), and every TownFurniture.chest in town (plain kinds;
  ornate/royal where glint). chest_models.gd is in TownBuilder.CACHE_HASHED.
- Renders: `tests/chest_shots.gd` (all kinds closed and open; xvfb +
  `--rendering-driver opengl3`, ~1 min). Sheet: project files `chests/`.
- Ideas not done: mimic chests, lock-picking, chest sounds per kind.

## Economy and balance (`scripts/economy/economy_balance.gd`)

`EconomyBalance` (static) holds the numbers that decide how fast you level and
get rich; other systems call it instead of keeping their own formulas.

- Monster levels: each region has a floor..cap band, 1..12 around the first
  gate (`GateLocks.FIRST_GATE`, Glasswind Steppe) rising with distance from it
  to 13..40 from 2.6 km out (`zone_t`, which also orders the cave's doorways);
  monsters match your level (+-1) inside the band (`MobSpawner.level_at`).
  Night +1. Bosses: band level +2, never below 5. Per level: health +8 %,
  damage +7.5 % (`Mob.create`).
- First area (Dec 21; Noah was killed at once at level 1, because `zone_t` was
  measured from the Wall and the first gate sat in a level 8+ band). Below
  `SEASONED_LEVEL` (5): within `START_RADIUS` (320 m) of the gate only
  `START_MOBS` roam, 1-2 at a time, no elites, no warbands, no night bonus;
  farther out `fair_mobs` drops monsters with too much base health for your
  level (spawner, small places, gate wardens, story guards) and guarded places
  add at most 1 level. Rivals: one at a time and they don't start fights; no
  ambushes by townspeople. Kill XP x2.5/2/1.6/1.3 at levels 1-4 and it counts
  at once instead of being carried home.
  A cleared cell refills after `START_RESPAWN` (90 s) there, `RESPAWN_TIME`
  elsewhere; until Dec 21 cleared cells never refilled unless you walked 420 m
  away. Packs never appear within `NOT_IN_VIEW` (50 m).
  Check: `tests/first_area_test.gd` (`-- --fights`, `-- --land`, `-- --play`:
  the real player hunts to level 2, then walks the trail to Stonehorn Rise).
  Noticed, not fixed: a few packs stand on ledges that are hard to reach.
- Kill XP = max health x 0.15 (bosses 0.13, first kill of a kind x2 in
  SkillRuntime). Kill gold = level-1 health x 0.03 x (1 + 0.15 x (level-1)),
  +-40 %; bosses 0.04 x health. **Only `EconomyBalance.PURSES` have gold** (Noah,
  Dec 30: people, dragons, bag carriers; never a common creature, which has no
  `old_coin` in its table and no "treasure" bonus either). A new person-like
  monster must be added there. Everybody else pays in parts: chances in
  MobCatalog x0.25, and when nothing fell, one part listed at `SURE_PART` or
  more falls after all (a boar: hide 71 %, tusk 31 %, never neither); 0.03 x
  level extra ones. `part_chances` gives the true odds (Creatures page).
  Bosses' tables untouched. Check: `tests/economy_test.gd`.
  Boss relics: 50 % on your first kill of that boss, 6 % after
  (`mark_first_kill` from Combat.on_monster_death). Rival purses 8-16 + 3/level.
- Loot thread's `LootTables` consts were trimmed to fit: extra drops ~x0.4,
  level gain 2.5 %/level, chests worth ~60/150/220/600/1,700 by tier.
- Item values: TIER_VALUE [14, 40, 110, 260, 520], epic x3.6, legendary x5
  (tier 4 epic ~940, tier 5 legendary ~2,600; shops sell up to tier 3).
- Land: Lanternview 900, Millside 1,000, Oakshade 1,150, Hillcrest 1,400;
  shed +450, storehouse +1,400. Rent a week: shelf 8, bay 25, strongroom 60.
  Night 10 and respec 25 x level unchanged.
- People: betrayal = 0.08 + greed 0.75 + temper 0.12 - honour 0.45 - warmth
  0.12 - affinity/100 (Grenn ~55 % when he just joins, 20 % sworn; Kes 34 %;
  honourable people never). Gifts scale with sqrt(value) (bread ~2, relic up
  to the 18 cap). Peace price x(1 + 0.05 x your level).
- Targets the numbers were fitted to (tools/economy_sim.py): level 10 at ~4 h,
  20 at ~9, 30 at ~21, 40 at ~39; tier 2 kit ~2 h, first plot ~4 h, a manor's
  ground floor ~10-15 h, tier 3 kit in between. A level 1 kill is worth ~11 gold,
  a level 40 one ~34.
- Check: `godot --headless --path . --script res://tests/economy_test.gd`
  (~2 min, 45 checks; `-- --dump` writes user://economy_dump.json), then
  `python3 tools/economy_sim.py` for hours-to-level and when things are
  affordable. Re-run both after changing drops, values, prices or the XP curve.
- Open: gear drops and chests aren't in the hour model (real income a bit
  higher late); late game has few gold sinks beyond respec and gear.

## Photo-textured terrain and water (`art/shaders/terrain_pbr.gdshader`, `water_pbr.gdshader`, Dec 2026)

- The land beyond now uses real CC0 texture sets (Poly Haven, ambientCG) instead of
  flat vertex colours: 15 layers in two Texture2DArrays under `art/textures/terrain/`
  (see `CREDITS.md` there for which layer is which). `art/materials/terrain_beyond.tres`
  points at the new shader, so the terrain and anything built with its material (the
  arch crags) pick it up.
- What goes where: each biome has a ground layer and a rock layer. Slope decides
  grass -> dirt (green biomes only) -> rock; rock is triplanar with image "up" kept
  vertical so strata lie flat. Shores below ~2.6 m get sand. Snow comes from the
  generator's vertex colour (it already paints the snow line and Frostpeaks white),
  settles on ledges and slides off cliffs. Layers blend by their height maps.
- Biome map: `BeyondTerrainTex.apply(material, gen)` (called from `BeyondTerrain.setup`)
  bakes the generator's biome grid into two 257x257 RGBA textures (8 weights, 16 m
  per texel, ~0.2 s). The shader warps the lookup with noise so borders wander.
- Lighting: this shader uses Godot's PBR lighting, not the shared toon light. Noah
  asked for an AAA, realistic ground. Per-biome tints live in the shader's
  `GROUND_TINT` / `ROCK_TINT` tables; `saturation`, `brightness`, `macro_variation`,
  tiling and slope thresholds are uniforms.
- Water (`water_lake.tres`, also the outpost's water): Gerstner-like swells plus
  drifting chop, refraction of the bed with per-channel absorption, scattering
  colour, fresnel reflections via PBR specular, lapping shore foam.
- Re-pack: `tools/pack_terrain_textures.py`. Test: `tests/terrain_tex_test.gd` (headless:
  arrays load, biome map bakes). Shaders can only be compiled with a real renderer,
  so check them with `tests/beyond_shots.gd` in a window.

## Crash fixes: background threads (Dec 2026)

- Random crashes (both dumps in `%LOCALAPPDATA%\CrashDumps\Godot_v4.8-stable_win64.exe.*.dmp`
  were native crashes on WorkerThreadPool threads during editor play). Main cause:
  `TheWall` builds its face mesh on a worker task that writes `_result` into the node.
  A scene change (the Loading curtain frees the old scene) freed the Wall mid-build and
  the worker wrote into freed memory. Fix in `scripts/wall/the_wall.gd`: `_join_task()`
  runs in `_exit_tree`, on `NOTIFICATION_PREDELETE` and at the start of `build()` (a
  rebuild used to start a second task over the first). `_face_pending` adds the face
  if the node re-enters the tree.
- Smaller races fixed: `MapCharts._draw_beyond` no longer assigns the static
  `beyond_regions` from the worker (`_beyond_regions_new` gets swapped in on the main
  thread). `BeyondWorldGen` fills `_rows` under `_rows_lock`. `PeopleVoice._murmur_async`
  hands the worker a `duplicate(true)` of the voice dictionary.
- Rule for new code: a node that starts a Thread or a WorkerThreadPool task must wait
  for it before it can be freed (`_exit_tree`), and the worker must not write to
  shared/static data that the main thread reads.
- Tests (headless): `tests/wall_free_test.gd` frees Walls mid-build (old code crashed
  3/3, fixed code passes) and `tests/crash_soak.gd -- --hops=30` travels outpost <->
  beyond through the real Loading screen with random stays. (Noah dropped the old
  headless-only rule on 2026-12-18: windows are fine for tests, as long as they are quick.)
- `godot.log` keeps only 5 runs, so test runs push out the log from a crash quickly.
  Grab the crash dump instead.

## Recorded combat sound effects (`audio/combat/`, `scripts/combat/combat_sounds.gd`, Dec 2026)

- Noah said combat sounded awful and shooting someone must feel satisfying. The
  synthesized beeps are replaced by 160 recorded takes across 28 events in
  `audio/combat/<event>_N.wav`. `CombatSounds.streams()` already preferred files
  there, so the synth only remains as a fallback (e.g. `perilous` has no file).
- Hits are layered: recorded flesh impact + punch body + synthesized sub-bass
  thump. Blocks/parries/draws/swings/bows/crossbows are real medieval weapon
  recordings; spells are recorded magic SFX.
- `CombatSounds.play_2d(event)`: non-positional. `Combat._feedback` uses it for any
  hit that involves the local player, so ranged hits are always heard; a kill by
  the local player adds `kill_confirm`. Other fights stay 3D (unit_size 7, max 80 m).
- `Projectile._whiz_check`: enemy arrows/bolts passing within 4 m of the camera play
  `arrow_whiz` once.
- Sources: CC0 OpenGameArt packs plus "Fleshy Fight Sounds" by Will Leamon (OGA-BY 3.0,
  attribution required). Keep `audio/combat/CREDITS.md` and carry it into game credits.
- Rebuild/retune: `tools/sfx/build.py` (recipes per event; see `tools/sfx/README.md`).
  Test: `tests/combat_sounds_test.gd` (headless: every event loads recorded takes and plays).

## Mounts (`scripts/mounts/`, Dec 2026)

You buy a mount in town, and it waits for you beside the arch you come out of in the land beyond.
- `mount_catalog.gd` (`MountCatalog`): sells the Hill Pony (120 gold), the Wallrunner Courser (380) and the Stonehorn Ram (900, jumps high). It stores which ones you own and which one is active in `SaveGame.extra["mounts"] = {owned, active}`. Each entry holds the riding speeds and a MobRig quadruped def (`rig`) for the animal's body.
- `mount_stable.gd` (`MountStable`): the stablemaster Bess Hale and a pony at a hitching rail by the `Stables_Door` marker (town north quarter). You buy a mount or switch your active one through the `OutpostHosts` prompt and dialogue. `GameMenu._add_merchants` adds the stable next to `OutpostMerchants`.
- `mount.gd` (`Mount`): `Mount.attach(self)` in `beyond.gd` `_finish_loading`. The mount is placed from the spawn marker, not from the arch geometry. `WAIT_SPOTS` (marker space, arch behind at z≈+7) are tried in order until one is clear of solid shapes. Controls: E to ride or dismount, Shift to gallop, H (`call_mount`) to whistle it over. Pass `-- --no-mount` to skip it.
- How riding works: the player's `Adventurer` stays the physics body, so combat, the camera and the network split are unchanged. Riding swaps in the mount's walk, sprint and jump speeds and sets `CharacterLook.seat_height` and `seated`. Those two raise the drawn body onto the saddle and pose the legs astride, with hands on the reins. The animal follows the rider's interpolated look.
- Test: `godot --headless --path . --script res://tests/mount_test.gd -- --no-mobs --no-loot` (21 checks). After adding class_name scripts, run `--headless --path . --import` once.
- Not done yet: nobody has looked at the animal or saddle on screen (headless only), and there are no mount sounds.

## Input latency (`player_controller.gd`, `player_combat_input.gd`, `game_settings.gd`, Dec 2026)

- Noah said button presses felt laggy. Physics tick order for the local player is now
  PlayerAssist -20, PlayerController -10, PlayerCombatInput -5, Combatant -1 (set by
  PlayerCombatInput, player only), body 0. Before, the body (parent) ticked first and
  the Combatant ran before the combat input, so moves and attacks were one tick late.
  Keep intent writers at a lower `process_physics_priority` than what reads them.
- Local player only: `acceleration` 60 (was 30), `turn_speed` 16 (was 10). NPCs keep
  the defaults; Mount saves/restores these while riding (sets 20/6).
- V-Sync "on" now means `VSYNC_MAILBOX` (no tearing, newest frame shown, 1-2 frames
  less lag); `project.godot` has `window/vsync/vsync_mode=3` for boot.
- Light attacks are drawn back on the press and decided on release (Dec 25, see "Overnight improvements"). Physics stays 60 Hz.
- Test: `tests/input_latency_test.gd` (headless). `tests/mount_test.gd` gallop check
  relaxed from 1.4x to 1.3x because running on foot now accelerates faster.


## Natural voices for every speaking person (2026-12-17)

Noah: the old voices sounded bad and talked much too slowly; they should sound like real people.

- Before: Windows SAPI voices (David/Zira) through `DisplayServer.tts_speak`, slowed to 0.8-0.95.
- Now: `PeopleVoice` plays a pre-rendered voice bank first. Every sentence the game knows is
  rendered offline by Kokoro-82M (free, Apache 2.0) in that person's own voice, at
  `audio/voices/<voice>/<first 16 hex of md5(lowercased sentence)>.ogg`. A line is split into
  sentences (`PeopleVoice.sentences`) and plays as an `AudioStreamPlaylist`, both in the dialogue
  box (`speak`) and as positional barks (`say_at`, 28 m range). A line plays from the bank only if
  every sentence is there, so one line never mixes two voices. A missing sentence split once at its
  first comma also counts, which covers quirk prefixes like "Darling, ".
- Fallback for lines built at runtime (numbers, names joined in code): the SAPI voice, now at
  1.1-1.6x rate with pitch kept near natural, then murmur (also sped up 1.3x). In debug builds,
  missing sentences are appended to `user://voice_missing.tsv` so the next render picks them up.
- Cast: `CAST` in `tools/voices/render.py`, a blend of Kokoro voices, a speed and an accent per
  person (20 roster people plus 6 stranger voices; `PeopleVoice.bank_voice` picks a stranger
  voice from the name). Speeds run about 1.0-1.14, roughly 170-210 words per minute.
- Pipeline (also in the People section above): `tools/voices/dump_lines.gd` (headless) writes
  `tools/voices/lines.tsv` (about 10,660 sentences from PeopleLines, IntroLines, StoryLines and
  roster grievances, with tokens expanded), then `python tools/voices/render.py` renders what's
  missing (venv and model in `~/the-wall-voicegen`; CPU only, DirectML fails on this
  model; about 1.5 h for the full bank at low priority), then `godot --headless --path . --import`.
- Test: `tests/voice_test.gd` (headless). A sample of 10 voices is in
  `~/Downloads/The Wall/voice samples`.

## Audio latency pass (2026-12-17)

Goal: no sound waits on disk, synthesis or a free slot, and no audio work on the main thread at play time.

- **CombatSounds** (scripts/combat/combat_sounds.gd): `warm()` (called from Essentials._ready) threaded-loads every take in audio/combat/ at boot. Plays use a fixed player pool under root/"CombatSfx" (24 3D + 10 2D, lives across scene changes); when full, the oldest sound is cut instead of dropping the new one. `clear()` on quit.
- **WallAmbience** (scripts/wall/wall_ambience.gd): the per-sample wind/thunder synthesis runs on its own Thread; `_process` only sets closeness/gust and thunder/rock events are queued under a mutex. Thread joined in `_exit_tree`. Buffer 0.15 s.
- **SecretSfx** (scripts/secrets/secret_sfx.gd): `warm()` synthesises all sounds on a WorkerThreadPool task at boot; pitch is now the player's pitch_scale (one take per name). Essentials._exit_tree calls `finish_warm()` and `clear()`.
- **PeopleVoice**: compiled regexes are cached (`_re`); clip hashes are unchanged (checked against 3000 lines of lines.tsv).
- Rule: never `load()` or synthesise a sound on the main thread when it plays; warm it at boot.
- Test: `tests/audio_latency_test.gd` (headless). voice_test currently fails only because the voice bank is mid-render.

## Way-back arches in the land beyond (`scripts/beyond/beyond_arch.gd`, Dec 2026)

- Each spawn's exit (node `WayBack`, still at marker-local (0, 0, 7), turned to face the
  spawn) is now a `BeyondArch`: the region's `ShaftGate` (`ShaftGate.region_for_spawn`,
  so you exit through a twin of the gate you entered) at 1.25x scale, with
  "THE WAY BACK / to the Outpost" labels, cut into a procedural crag.
- Crag: noise-displaced icospheres (main mass, forward-curving shoulders, spires,
  boulders) with strata ledges. `_carve` pushes vertices out of the tunnel and off the
  gate face, guardians and forecourt; `_in_passage` drops any face left across the
  passage. Drawn with the terrain's own material (`terrain.material`) and vertex colours
  from `gen.sample` at the site (rock on slopes, ground on top), so it follows terrain
  shader changes. Trimesh collision (`CragBody`). Gate lights fade beyond 140 m.
- `BeyondArch.best_yaw` (called in `beyond.gd` `_make_way_back`) turns the spawn marker,
  never moves it, so the arch behind it sits on level ground with no terrain in the tunnel.
- `arch.area` is the trigger (a few metres inside the mouth); `beyond.gd` connects it to
  `_go_home`.
- Test (headless): `tests/beyond_arch_test.gd`: one arch per spawn, no crag inside the
  tunnel, clear walk from the spawn into the mouth, rock over/next to the tunnel, the
  trigger fires. Not yet seen in a renderer.

## Loading screen painted backdrops (2026-12-17)
- New art from Downloads\loading-art\loading-art-improved copied to res://art/loading/<vignette>.jpg (12 files, one per vignette, matched by eye).
- loading_vignette.gd `_ready()`: if res://art/loading/<script name>.jpg exists, a TextureRect (keep-aspect-covered) shows it and the shader ColorRect is hidden (material still exists so subclass uniform pushes are safe). Particles/toys still draw on top. Delete a jpg to fall back to the shader.
- Unused: 04111cfb134d1ba5 (2).jpeg (alt forest) and (5).jpeg (alt canyon).
- Reimported headless; tests/loading_flow_test.gd passes. Not committed.

## Land beyond polish: terrain shape, region moods, ground cover, props (Dec 2026)

- World gen VERSION 9 (`beyond_world_gen.gd`): domain-warped ranges, rolling hills
  (Vale/Deepwood/Shimmer), winding rivers cut below sea level so the lake water fills
  them (they fade into dry gullies on high ground), and a selective "relax" pass
  (`_relax`, twice) that takes the 4 m sawtooth off ridges. Shimmerglass ground is
  now silvery blue-green instead of lavender.
- `beyond_atmosphere.gd` (`BeyondAtmosphere.attach`, from beyond.gd): each biome
  has a fog colour and density, horizon tint, sun warmth and particles (pollen,
  fireflies, snow, dust, ash, embers, glass motes); they blend as you walk. It runs
  after DayNight (process_priority 100) and multiplies DayNight's values relative
  to `NEUTRAL`, so nights stay dark. It never moves the sun. `_base/_put` stop
  tints from piling up when nothing resets them each frame.
- **Rocks (Dec 22), `beyond_rocks.gd` (`BeyondRocks`)**: all loose stones, boulders,
  outcrops, stone stacks (SPIRE) and basalt columns. Stones are spheres cut by random
  fracture planes in three cuts (WORN, SPLIT, SLAB; `CUTS` picks per region); basalt
  is a Voronoi packing split into chipped drums, only the visible parts built. All
  wear `rock_prop_pbr` through `BeyondRocks.material("pebble"|"boulder"|"basalt")`:
  `ground_match` pulls the stone's brightness to the region's ground, `bury_height`
  heaps that ground up its foot, UV.x darkens cracks, UV.y varies each piece (all off
  by default for the shader's other users). Pebbles have a plain far mesh past 26 m,
  the rest engine LODs: fewer triangles than before in the same views, about 6% more draw calls.
  Pictures: `tests/rock_gallery.gd` (every mesh, 20 s), `tests/rock_shots.gd` (in the
  land, by region and kind). `BeyondShapes.basalt` and `stone_stack` are gone.
- `beyond_groundcover.gd` (`BeyondGroundCover.attach(scene, clearings)`): grass,
  flowers, ferns, reeds on shores, mushrooms and pebbles in 24 m cells within 84 m
  of the player, built one cell per frame. No collision.
- `beyond_scatter.gd`: `_meshes[kind]` is now an Array of variants (item key =
  kind*16+variant): 3 conifers, 3 broadleaf, 2 dead, 2 shrubs, 9 boulders (BeyondRocks); new
  OUTCROP (rock slabs on slopes, `OUTCROP_CHANCE`) and LOG (fallen trunks).
- `art/lighting/env_beyond_day.tres`: aerial perspective 0.65, sun scatter 0.45.
- Test: `tests/beyond_polish_test.gd` (headless). Not checked visually (headless
  only); values may need tuning by eye. Not yet verified with DayNight at night.

## Smoothness: framerate and stutter (2026-12-17)
- Probes (headless, CPU only; GPU cost needs a real window): `tests/perf_probe.gd` (walks the player through outpost + beyond, prints avg/p99/spikes and what was added on spike frames) and `tests/perf_breakdown.gd -- --scene=outpost|beyond` (cost per script, node-kind counts).
- Fixed a ~1.6 s freeze a few seconds into the land beyond: Jolt built the Wall's whole 577k-face collision shape on the main thread. `WallShape.build_arrays` now returns `strips` (24 m wide collision strips) instead of `collision`; `TheWall` adds one strip per frame (≤6.5 ms), nearest the camera first, only within `COLLIDE_RANGE` (260 m) of it. `finish_now()` still adds everything.
- Animation LOD: `CharacterLook` poses far / off-screen NPCs every 2-8 frames (with the missed time, so same pace); local player and anyone close + on screen still every frame. `PoseDriver` follows `look.anim_frame` and catches up in ≤0.05 s substeps. Outpost CPU frame went ~18.8 ms -> ~7.5-8 ms headless.
- Not done yet: terrain_pbr.gdshader is heavy per pixel (many texture taps + fbm noise); a distance LOD for it is the next GPU win. Beyond terrain still rebuilds chunk meshes on the main thread (6 ms budget/frame); moving that to a worker would remove small hitches. `_add_face` uploads ~40 ms of mesh in one frame.

## Land beyond: region scenery and new creatures (Dec 21, `scripts/beyond/beyond_shapes.gd`)

(Dec 22: the shapes were rebuilt in `beyond_features.gd`; see "Land beyond, seen again".)

- Survey (Dec 21): Deepwood and Vale already looked lush; Sunscar (bare dunes, plain pole
  spires), Ashen Reach (brown, black pebbles reading as holes, plain cone shards),
  Frostpeaks (empty snow), Mirefen (no bog water) and Shimmerglass (sparse) were plain.
- `BeyondShapes` (static builders, all organic, no primitives): `lathe()` (wobbly revolved
  profile with vertex colours, flutes) and `tube()` (tapering sweep). Pieces: `hoodoo`
  (banded sandstone, cap rock), `succulent` (0 saguaro with arms, 1 barrel cluster,
  2 agave), `lava_vent` (slag cone, glowing crater pool, lava
  tongue, glowing cracks), `glass_tree` (pale twisting trunk, CrystalCluster sprays), `pool` (ragged
  flat water with lily pads). NOTE lathe winding: front faces are clockwise; it was
  inverted once (looked hollow).
- `BeyondScatter`: new kinds HOODOO, SUCCULENT, BONES, BASALT, VENT, OBSIDIAN, GLASSTREE,
  POOL (PLAN_VERSION 2). SHARD is now ice clusters (Frostpeaks), OBSIDIAN obsidian
  clusters (Ashen), both CrystalCluster. POOL only in hollows (rim checked higher than the
  water); Frostpeaks pools use `_frozen_pools` (variant + 8 in the item key). Hoodoos use
  `_banded(rock)` (instance_tint 0.8 so the vertex colour bands show). Magma is
  `ArtStyle.glow`, no lights. Succulents/pools fade at 500 m, no shadows.
- Ground cover: Badlands more dry tufts, Ashen pebbles grey cinders, Badlands pebbles brown.
- New mobs (`mob_catalog.gd`, block "Dec 21"): Hoodoo Gargant (Sunscar, sandstone golem),
  Ember Salamander (Ashen, legged serpent, fire spit), Lantern Toad (Mirefen, tongue +
  bile), Glassmoth (Shimmerglass, moth flyer, dust slam + prism shard). Existing loot ids.
- Looks: `tests/beyond_shapes_shots.gd -- out.png` (all pieces on a plain floor, ~2 min),
  `tests/region_features_shots.gd -- --no-mobs --no-mount --no-loot --out=DIR
  [--kinds=HOODOO,VENT]` (each kind in the real land, ~2 min per shot in the cloud),
  `tests/region_survey.gd` (eye-level + raised view from deep inside each region).

## Carcasses beyond the Wall (Dec 22, `scripts/beyond/beyond_remains.gd`)

- Noah: "higher quality, more realistic, different creatures, be creative". The old `_bones()` of the trail props is gone.
  Nine bodies, sculpted bone by bone: elk, three-eyed bear, four-tusked mammoth, sand wyrm (serpent), tortoise, burnt drake,
  glass mantis, two-headed ox, hound. `LIVED` says which lie in which region (its own creature first and every other time),
  `LOOK` how each region weathers them (moss, snow, sand, soot, hair).
- Sculpt: `tools/sculpt/remains.py` (skulls, single bones, then `Body`: spine along a curve, ribs, torn hide, legs), baked by
  `GODOT=<godot> bash tools/sculpt/bake_remains.sh [names]` into `models/remains/*.res` (~30 s for all). One mesh, one draw,
  17-53k triangles before LOD; not timed on a real card yet.
- Material: `art/shaders/remains.gdshader`. COLOR.g = what a part is made of. The instance uniforms `lean` and `bow` bend the
  mesh to the ground, so bodies lie in the slope instead of floating; `_lies_well` in beyond_trail_props refuses rough spots.
- About 25 lie beside the trails, never within 1.9 m of a trail's middle. Trees and boulders keep off (`Props.clearings()`), grass does not.
  Collision: a few boxes from the mesh's meta "solid".
- `giant_spine` and `giant_skull` (same tool, ten times the size) replaced `BeyondShapes.ribcage` in the Sunscar scatter.
- Pictures: `tests/remains_shots.gd` (all of them on plain ground, 15 s), `tests/remains_land_shots.gd` (where they really lie, ~2 min).
- Seen while testing, not touched: a trail signpost takes ~190 ms to build the first time (`trails_test` prints it by kind).
- `SUNK` in beyond_remains.gd says how deep the mammoth and the elk have settled. Detail halves by itself: full up to
  20 m, half at 30 m (elk 43,000 to 21,600 triangles, mammoth 50,800 to 25,400), measured at 1080p.

## The traveller who sat down, and loose skulls (Dec 31, `scripts/wonders/small/sat_down.gd`)

- Noah: "this skeleton looks a little worse for wear make it more real looking". Four stand beyond, each in its land's own snow, salt, sand or moss
  (`weather()`, from `BeyondRemains.LOOK`; snowy ground in any land counts as Frostpeaks).
- Sculpt: `tools/sculpt/sat_down.py`, baked by `GODOT=<godot> bash tools/sculpt/bake_sat_down.sh [sitter] [sitter_pack] [loose_skull]` (~30 s).
  The skeleton is built bone by bone, then trousers, sleeves, coat and hooded cloak are sheets of cloth let fall on it (`fall()`), so they sink in.
  A tube of cloth creeps off the end of a limb unless its end is pinned and `along` holds it. `keep` < 0 is torn away in the shader, thread by thread.
- Material: `art/shaders/wonder_sitter.gdshader`, one draw for the body and one for the pack (47,000 and 11,000 triangles up close). Snow heaps against it only in the snow (`frost` 1).
- `TownWares.skull` (every loose human skull, in town and beyond) is the same skull without its jaw: `models/beyond/loose_skull.res`, plain numbers and not
  a mesh, because town pieces are drawn on workers, which must not ask the graphics card for one.
- Pictures: `tests/sat_down_shots.gd` (20 s, Vulkan, any land).

## Land beyond: smaller places between landmarks (`scripts/beyond/beyond_structures.gd`, rebuilt Dec 22)

- Ways in (Dec 30): `tests/tower_way_in_test.gd` (headless, ~1 min) puts up every watchtower and fort on real ground and checks one can walk
  in, reach the chest, and that no stone is pulled out of shape. Run it after changing towers, stairs or `Stones`. The arrays `Stones.shape()`
  returns are shared: duplicate one before changing it (the arch stones were not, and grew into long slabs the more arches were built).
- `small_places.gd` models the nine kinds (farmstead, watchtower, shrine, camp, fort ruin, lumber camp, cairns, dig site, stilt hut) with the tools in `place_kit.gd` (stone walls, log walls, thatch, tents, fences, stumps...). Three steps per kind: `plan` (where things go), `shape` (geometry, runs on a worker), `dress` (nodes, lights, collision). Every place is seeded: no two farms alike.
- Each kind also lists its `finds`: spots for things to find, `[position, yaw, "main" | "small" | "hidden"]`.
- Fast pictures: `tests/beyond_gallery.gd -- --only=farmstead,camp`. In the land: `tests/look.gd -- --site=StiltHut --hours=12,23` (sites and small places both). `tests/beyond_structures_test.gd` builds all of them headless.
- 17k to 60k triangles a place, small parts fade out at 150 m.

## Something to find in every place beyond (`scripts/loot/place_finds.gd`, `place_find.gd`, Dec 22)

- Noah's rule: no place you can explore is ever empty, and what is there varies. `PlaceFinds.attach(beyond)` runs at the end of loading and fills everything in the groups `beyond_pois` and `beyond_landmarks`; a wonder fills itself when it is built (`Wonders._make`).
- A new place needs nothing but one of those groups. To choose the spots yourself set the meta `finds`, or call `PlaceFinds.fill(place, spots, {"kind", "theme", "tier", "radius", "small", "main"})`. Without spots it looks for sheltered level corners itself.
- Small finds (`PlaceFind`, 15 kinds: purse, pack, bedroll, jar, skull...) are quick to search, sometimes empty-handed looking but never empty, now and then lucky. They refill with the game day like the chests.
- Set the meta `nothing_to_find` on a place nobody can reach (the floating islands have it).
- Check: `tests/place_finds_test.gd` (about a minute) builds the wonders too and fails if a place is empty or a find floats.

## Land beyond, seen again (Dec 22: Wall, ground, crystals, flowers)

- **The Wall from beyond**: `TheWall.attach_back` sets `crags`, a shape of its own in `wall_shape.gd` (`_plan_crags`, `_sample_crags`): broken crags of many widths. It is started right after the terrain, on a worker, and the curtain waits for it: before, the bare cliff behind it showed as a pale sheet. `sync_with_scene` keeps it darker than the sky at night. Pictures: `tests/wall_back_shots.gd [--night]`.
- **Square patches in the ground**: the shared noise texture had 8 bits, and shaders bend one lookup by another, so every step showed as a square. It is half float now, smoothed, 512 px. Do not go back to RGBA8.
- **Region pieces** (`beyond_features.gd`): hoodoos, cacti, lava vents, glass trees, pools. `vent_faces()` must wind clockwise from above, or people sink into the vents and cannot leave.
- **Crystals** (`crystal_cluster.gd`): crystals over 2.4 m get ribbed, stepped faces (`_grand`).
- **Ground cover** (`beyond_groundcover.gd`): wild flowers come from `Herbs` (kinds meadow, daisy, bells) with the old stars for a distance, `_mushrooms` are modelled, crystal shoots grow in the Shimmerglass. `tests/rock_gallery.gd -- --only=flower,mushroom,crystal,basalt` shows them in seconds.
- **Hideouts** (`scripts/secrets/secret_shapes.gd` holds the shapes, `secret_builder.gd` lays them out): cave skin and floor, dripstone, outcrops, statues, tablets, nests, dug earth, falls. Pictures: `tests/secrets_shots.gd`. Run `tests/secrets_test.gd` WITH `-- --no-mobs`, or monsters' packs confuse its relic check.
- **Beside the trails** (`trail_pieces.gd`, streamed and built on a worker by `beyond_trail_props.gd`): bridges, fords, camps, carts, wheels, cairns, milestones, way-poles, signposts. Camps and carts hold finds. `tests/beyond_gallery.gd` with `trail:VALE` (any region) shows them all in seconds.
- `BeyondRocks.Shell.add(..., flip)`: `true` reverses the winding; faces wound clockwise from the front need `false`.
- **Rock caps** (`rock_prop_pbr.gdshader`): moss and snow on steep sides is projected from the side, so it no longer runs in stripes.
- **Lake shores** (`water_pbr.gdshader`): foam goes by the depth straight down, not along the view. Along the view, a low bank showed a solid white sheet.
- **Lava vents** come in families: one big (up to 1.7) and small ones round it, never across a trail (`_reaches_trail`), with smoke (`vent_smoke.gdshader`, gone past 210 m) and burnt ground.
- **Night behind hills**: `BeyondAtmosphere._moonlit` raises the skylight after dark, so shaded ground is dark, not black. The Nightfold has its own.
- Hidden places wear darker, dirtier copies of the castles' stone (`SecretMats._underground`).
- **Leaves and ferns look near black in the cloud** (OpenGL renderer); do not brighten them for that.
- Castles: `BeyondMats` keys `lamp_<theme>` (window panes, `castle_ornament.gdshader`: `lamp_power`, dark by day), `flame_<theme>` (gate fires)
  and `<stone>_grand` (calmer stones, stains, damp foot, soot: the `grand` uniform of `town_surface.gdshader`).
- Ground cover at landmarks: the entry in `beyond.gd`'s `clear` list has a fourth value, the landmark. Trees keep the wide ring;
  grass and flowers ask the landmark's solid shapes, one ray a square metre, as cells near you are planted (`_is_built`).
  Meta `bare` = [[local x and z, radius]] for things without collision.
- Meta `paths` on a landmark = [[local points, wear]]: worn earth stamped into the trail mask at load (`_wear_paths`). No VERSION bump needed.
- Colossal crystals: `CrystalCluster._grand` with the shader's `tall` set (metres), so foot, edges and veils keep a walker's scale.

**Hidden chests and pieces on slopes (Dec 22, evening).** Noah saw a stump with
its chest half in the air, and volcanoes that were invisible from below.
- The 64 hidden chests (`scripts/secrets/hidden_stashes.gd`) are modelled by
  `scripts/secrets/stash_pieces.gd`, nine kinds, on a worker, drawn to 420 m.
  `SecretShapes.skin()` skins rings of points, `SecretShapes.stump()` is a small
  stump. Rings must run anticlockwise seen from outside, or you look through
  the near side at the far one. Pictures: `beyond_gallery.gd --only=stash:roots`.
- `LootCache._settle()` checks the four corners: a chest never stays half over an
  edge or on top of something narrow.
- `beyond_scatter.gd`: `FEET` says how wide and deep each kind stands; `_place()`
  lets it down until no side hangs, and leaves it out where that is not enough.
  Volcanoes shear with the slope (`_fall`), keep upright throats, and their hem
  (`lava_vent()`) dives 4.5 m under. Raise `PLAN_VERSION` after any change here.
- Vulkan works in the cloud too: `apt install mesa-vulkan-drivers`, then
  `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json ... --rendering-driver vulkan`.
  Fine for the gallery, too slow for the whole land.
- SOLVED: the flat brown oval on the Basilisk Burrow's hill was a "sand drift"
  piece (`_crag` in plain `sand_plain`) that stuck out where the hill is steep.
  PR 181 replaced it with stones. To chase a screenshot, look at the version
  that was being played, not only at main.

## Bow aiming: zoom and optional first-person aim (2026-12-17)
- Right mouse with a bow, crossbow, staff or wand now zooms in (Settings > Controls > "Aim zoom", default 1.6x, range 1-2.5) and pulls the camera to the shoulder. Drawing a bow without aiming zooms a little, and a full draw tightens a further 12%. The mouse slows by the zoom factor so the crosshair stays steady, and you can pitch up to 60 deg while aiming (eases back to 35 after).
- First-person aim: V toggles it (action `aim_view`, rebindable, in Controls.ACTIONS), or Settings > Controls > "First-person view when aiming". Saved as GameSettings `aim_first_person`. While aiming, the spring arm collapses and `PlayerController.eye_blend` moves the camera pivot to the eyes (head bone of CharacterLook, smoothed). Head meshes and the shadow class hood switch to shadows-only so they don't block the view; arms and bow stay visible.
- Code: `PlayerCombatInput._update_aim_camera` / `_hide_head` / `_toggle_aim_view`; `PlayerController.aim_sens_scale`, `eye_blend`, `_eye_point`. Camera FOV is now set every frame from the `fov` setting by PlayerCombatInput.
- Test: `tests/aim_camera_test.gd` (headless, passes). input_latency_test and combat_test still pass. Not checked by eye (headless only): eye offset or hood clipping may need tuning in a real window.
- Seen while testing, not mine: tests/mount_test.gd currently fails to parse scripts/mobs/mob.gd (missing `_vary`, `_make_elite`, ...), which another session is mid-way through editing.

## Textured trees and rocks, less repetitive terrain (2026-12-18)

- Shared code for the photo-textured land: `art/shaders/include/terrain_common.gdshaderinc`
  (layer constants, per-biome rock/ground/tint tables, `biome_weights`, height blend,
  cheap triplanar `rock_tri` that only samples projections that matter).
- `BeyondTerrainTex` now also bakes a 256 px seamless RGBA noise texture (broad, medium,
  fine, cells) used instead of per-pixel noise maths; `bake(gen)` once, then
  `apply_to(material)` on any material using terrain_common.
- Terrain (`terrain_pbr.gdshader`) anti-repetition: each ground texture is sampled twice
  (rotated + offset, height-aware noise mask), broad dry/lush patches (`GROUND_DRY`
  table, `dry_patches`), worn dirt patches in green biomes, an alternate rock streaked
  through each biome's rock (`ROCK_ALT`, `rock_variety`), far rock sampled 4x larger.
  Cost by distance: normal maps only within `detail_end` (110 m); colour only to
  `far_start` (380 m); one fetch per layer beyond `far_full` (520 m).
- Trees: `art/shaders/tree_pbr.gdshader` + `art/nature_mats.gd` (`NatureMats.bark("oak"|"pine"|"dead")`,
  `NatureMats.leaves("broadleaf"|"needles"|"shrub")`). Textures in `art/textures/nature/`
  (4-layer arrays: oak bark, pine bark from Poly Haven CC0; leaves and needles generated by
  `tools/gen_leaf_textures.py`, packed by `tools/pack_nature_textures.py`). Leaf textures
  are neutral grey: the MultiMesh instance colour still decides the green, so biome
  tints keep working. Per-tree offset/hue/brightness from the instance position.
- Rocks: `art/shaders/rock_prop_pbr.gdshader` via `NatureMats.rock()`: boulders, outcrops
  and spires use the rock of the biome they stand in (biome map read at the instance
  origin), 30% get the biome's alternate rock, random offset/scale/brightness per rock,
  ground cap on top faces (moss/grass, snow up high and in the Frostpeaks, sand on
  shores), darker damp band at the ground line.
- `beyond_scatter.gd`: conifers, shrubs, dead trees and logs now have their own
  placeholder materials (`needle`, `shrub`, `pinebark`, `deadwood`, `logwood`) so each gets
  the right texture; `_make_meshes` swaps in NatureMats when the textures exist, else the
  old toon materials. Crystals and shards keep their glossy toon look.
- Not checked in a window (headless only). `tests/terrain_tex_test.gd` checks the arrays,
  biome map, noise and all nature materials.

## More hidden caves and hidden chests beyond the Wall (`scripts/secrets/`, 2026-12-17)
- 16 new caves in `SecretCatalog.PLACES` (2 per region, listed after the Vault so older places keep their spots): weir_hollow, foxglove_den, weavers_larder, rootbound_shrine, frostbitten_den, wyrms_cradle, tomb_robbers_hole, basilisk_burrow, drowned_crypt, lurkers_gullet, smothered_forge, ember_hermitage, geode_heart, grotto_of_echoes, pipers_falls, sentinels_hall. All `form: grotto` with the existing seals (falls, cracked, illusory, moon, open), each with its own new relic (16 new rings/amulets in `ITEMS`). Hidden places beyond the Wall: 15 -> 31.
- `"deep": true` (8 of them) = cavern: `SecretBuilder._grotto(7.6, 1.6, seal, true)` + `_cavern_extras` (stalagmites with collision, stalactites, glowing clumps, two side niches). The niches are `anchors.side_chests`; `SecretPlace._make_side_chests` puts a LootCache (tier - 1, daily refill) in each. Deep caves all have guards (existing mob ids; `_release_guards` skips ids MobCatalog doesn't know). Clearing radius 27.
- `HiddenStashes` (`scripts/secrets/hidden_stashes.gd`): 64 hidden chests, 8 per region, deterministic (SEED + 9127), 160 m apart, away from spawns (140), landmarks (110) and hidden places (70). Kinds per region (`KINDS`): boulders, hollow log, giant roots, ledge under an overhang (faces downhill, steps up), ruin corner, overturned cart, cairn, ice crevice, crystal cluster; built with SecretBuilder/TownMesh in the region theme. Each is a LootCache (tier 2 near spawns, 3 mid, 4 far; cairns 1-2). A gold glint shows within 24 m until found; walking within 3.4 m finds it: XP 10 + 10/tier, "Hidden cache found (n of 64)", saved in `SaveGame.extra["stashes"]`.
- Hooked in the Secrets autoload only: `beyond_clearings` adds stash clearings (so scatter and BeyondStructures avoid them), `_build_beyond` builds them (`Secrets.stashes`). `-- --no-stashes` skips; `-- --secrets-debug` prints every spot. No change to beyond.gd.
- Test: `tests/secrets_test.gd -- --no-mobs` (headless) now also checks caverns' side chests and every stash (count, region, dry ground, apart, clear of places, chest, glint, finding saves). 5818 checks, 0 failed. Not seen in a renderer (headless only): the hiding-place shapes may need nudging by eye.
- Not done: stashes are not shown on the map; region map fragments (LootCatalog) could reveal nearby stashes; BeyondStructures' 48 named places have no chests yet.

## Mounts, second pass: new bodies, nine mounts, flying and climbing (`scripts/mounts/`, Dec 2026)

This replaces the MobRig bodies described in the Mounts section above.
- `mount_mesh.gd` (`MountMesh`): swept tubes for the tack and wing bones, feathers, wing membranes, curved horns.
- Bodies: see "Mounts, third pass" below (Dec 23). The older tube, hide and wing code is gone.
- Pictures: `tests/mount_shots.gd -- --out=DIR --id=swiftfang,ram --views=side,back,three,front --speeds=0,16 [--rider=1] [--fly=1] [--far=1.4]` (~15 s in the cloud with opengl3).
- `mount_catalog.gd`: 9 mounts. Hill Pony 120, Wallrunner Courser 380, Stonehorn Ram 900 (surefoot), Ironhoof Destrier 1200 (armoured), Swiftfang wolf 1600 (gallop 25), Cragback Climber 2200 (climb), Starfire Courser 3800 (gallop 30, glowing), Skyreaver Griffin 6000 (fly), Emberwing Drake 9500 (fly, 42 m/s). The old ids pony / courser / ram are kept, so existing saves still work.
- `mount.gd` abilities, run in `_physics_process` at priority -5 (after PlayerController -10, before the body 0):
  - fly: hold Space in the air to take off. Space climbs, Ctrl/C dives, and forward flight follows the camera pitch. Flight speeds come from `fly`. The rider lands on touching the ground, and the ceiling is 320 m above the ground below.
  - climb: push into a wall steeper than ~37° to run up it at `climb_speed`. Let go to drop, and the mount hops over the lip at the top.
  - surefoot: `floor_max_angle` 68° while riding.
  - Dodge is suppressed while mounted.
- Small hooks in shared files:
  - `Adventurer.gravity_scale`, so flying and climbing can turn gravity off.
  - `CharacterLook.seat_pitch`, so the rider leans with the mount about the hips.
- `mount_shop.gd` (`MountShop`): the Stables screen (UiTheme). It has the list of mounts, a SubViewport stage with the selected mount on a turntable, stat bars and Buy / "Take this one". It is in the modal_ui group and holds the player still while open. `MountStable.talk()` opens it. The Stables also has a griffin showpiece by the door when there is room.
- Test: `tests/mount_test.gd`, 50 checks. They cover every body building, riding, the whistle, flying (take off, +10 m climb, 30 m/s, dive, land), climbing a 40 m test wall, surefoot, the shop screen and the outpost stable.
- Speeds while riding belong to the mount. Anything that changes the player's own speeds goes through `Adventurer.set_foot_speeds()`, never `walk_speed` / `sprint_speed` directly: in the saddle it waits until they get down. (`SkillRuntime.apply_stats` used to overwrite the gallop on every XP gain, so mounts could not sprint until you remounted.) Test: `tests/mount_sprint_test.gd`, every mount.

## Menus: less clunky (2026-12-18)
- **No first-open hitch.** `GameMenu._prewarm()` builds and fills every page, one per frame, right after the scene loads (under the loading curtain). First open of a page went from 90-200 ms to ~10 ms headless. Gear preview models, icons and fonts load then too.
- **GameMenu is named "GameMenu"** (set in `_init`). Before, beyond.gd added it unnamed, so journey.gd's `get_node_or_null("GameMenu")` missed it and the land beyond had **two** menus answering every key. Fixed by the name.
- **One refresh per frame.** `_on_data_changed` collects sections and `_flush_changes` runs once, deferred (an equip used to rebuild the page 2-3 times). Shop and stash menus do the same (`_queue_refresh`), and the shop keeps keyboard focus on the same row after a trade.
- **Bag slots are reused** (`inventory_tab.refresh`), not freed and rebuilt: no blank frame, scroll stays put. Attribute numbers glow briefly when they change. `ItemSlot.set_item` skips identical items; `ItemGlyph` caches icon textures (the disk check cost ~0.5 ms a slot). `GameMenu.sync_equipment` caches the Equipment script instead of scanning the global class list each call.
- **Keys:** 1-6 (or keypad) jump to a page while the menu is open; tab buttons have tooltips listing their keys; bottom bar shows "Q / E Page". Page fade is quicker (0.14 s) and a fast flick through pages no longer leaves half-faded pages.
- **Pad:** when the last input was a joypad, focus goes to the first focusable thing in the page, so the d-pad works at once.
- **Interface sounds:** new `scripts/ui/ui_sfx.gd` (`UiSfx`): hover, click, tab (page turn), open, close, equip, deny, coin. Synthesised on a worker at boot (`Essentials._ready` -> `UiSfx.warm()`, joined/cleared in `_exit_tree`), played from a 6-player pool under root/"UiSfx" on the SFX bus. Every BaseButton in the game is wired by `Essentials._on_node_added` (hover tick + press click); opt out with `set_meta("ui_sfx", false)` or `"ui_sfx_click"` for the press only. Item slots tick on hover. GameMenu, ShopMenu, StashMenu and EssentialsPanel play open/close; shop plays coin / deny on trades; equipping plays a clink. Drop res://audio/ui/<name>.ogg to replace a sound.
- **Title screen:** any key / click / pad button during the opening fade skips it. Keys & accessibility panel fades in.
- Test (headless): `tests/menu_feel_test.gd` (timings under a 20 ms budget, slot reuse, number keys, Q/E, Esc, pad open/focus/close, sounds exist). shops_test, essentials_test, items_test still pass. Sounds not yet heard by ear: volumes in `UiSfx.VOLUME` may need tuning.
- Note: while testing, mount scripts from another thread (mount_rig.gd / MountShop) were mid-edit and failed to compile; game_menu.gd's `MountStable` line in `_add_merchants` is kept as is.

## Stuck quest markers (2026-12-18)
- Noah's save (user://save_0.cfg, backed up to user://save_backups/) is at Act I ch.3 "Travel to Frostfang Citadel"; its quest data is consistent. Walking to the castle from Ashgate moves the step on (probe: fires 69 m out).
- Cause of "I'm past it but the quest still wants me there": in the outpost the marker for a "go through this shaft" step sat at the trail start on the ring road, so once you walked up the Wallwood trail it pointed back behind you. `StoryOutpost._shaft_waypoint` now switches to the shaft mouth (grounded by a ray) once you reach the trail start or are on the trail.
- Beyond the Wall the compass had no quest marker. StoryBeyond's waypoint stores `target`/`label` metas and `EssentialsHud._scan` adds it as a "quest" marker.
- The castles/landmarks are placed up to ~200 m from their `BeyondLandmarks.SITES` hints (Frostfang: hint x=-1300, real x=-1093). `BeyondLandmarks.build` records real positions in `SaveGame.extra["landmark_xz"]` (with world VERSION); `BeyondLandmarks.placed_xz()` is used by `MainQuest.site_xz`, so the recommended shaft follows the real spot after the first trip beyond.
- Save recovery: `Journey._unstick()` (end of `_load`) runs `MainQuest.repair()`: closes any story step that sits before a done step, closes steps whose proof item is in the bag (journal, crown sigil, sparks, bridle; `PROOF_ITEMS`), and closes a quest whose steps are all done but never finished (re-completes the last step, so rewards and the next chapter happen). Prints "Journey: repaired N stuck quest step(s)".
- Test: `tests/quest_stuck_probe.gd` (headless, loads the real save, may autosave: back it up and restore). `tests/story_test.gd -- --no-mobs --act1` still passes (it overwrites save_0 too). Not committed.

## Monsters: more kinds, more detail, smarter fighting (2026-12-18)

- **Detail pass** (`scripts/mobs/mob_detail.gd`, `MobDetail.dress(rig)`, called by Mob right after
  `rig.setup`; mounts never go through it): teeth/fangs, slit pupils and angry brows, nostrils, claws on
  every foot (or split hooves: `"feet": "hoof"`, guessed from horns/antlers), shoulder/haunch muscle and a
  spine ridge, coat `"pattern"` stripes/spots (quadrupeds) or chitin bands (arachnids, serpents), chest and
  belly plates on bipeds, fingers, toe claws, visor glow on helms, leg spines and joint bands on
  arachnids, belly scutes on serpents, glowing cores and drips on blobs, talons and crests on flyers. New
  features: `bark`, `spikes`, `shield` (off hand, pivot "shield"), `scythes` (arachnid fore-claws),
  `teeth_big`, `core`. Every non-boss monster also drifts a little in size and colour (`Mob._vary`), so a
  pack isn't clones. Roughly doubles the part count (e.g. boar 37 -> 86 meshes).
- **Combat** (all in `mob.gd`, catalog-driven):
  - Ground lunges/pounces now take their speed at once (they used to accelerate at 14 m/s² and barely
    move); feet plant hard after the strike.
  - Pack slots: at most `MAX_ENGAGED` (2) monsters press one target; the rest circle at a ring, drifting
    round, and dart in after ~3.5-6 s. `engaged` is public.
  - Combos: attack `"combo": id, "combo_chance"` chains into the next blow with a 0.6x windup (still
    telegraphed). `"follow_only": true` attacks are only used as follow-ups. `"then": id` always follows.
  - Melee monsters sometimes step out after a blow (`"backoff"` chance, default 0.35).
  - `"agile": chance` hops aside when its target winds up / draws a bow (`Combat.is_winding_up`).
  - `"kite": [near, far]`: ranged monsters keep that distance and strafe (imps, thornkin, archers,
    fen witch, cinder wraith).
  - Projectiles lead moving targets (`"lead"`, default 0.65); `"count"` + `"spread"` fire a fan.
  - New attack kinds: `leap` (jumps to where you stand; disc telegraph there; slams on landing),
    `line` (spikes erupt along a lane, `"spike"`: stone/ice/crystal/root; lane telegraph; one hit per
    target), `burrow` (digs in, can't be hit, tunnels to you with a dust trail, surfaces into its `then`
    attack), `blink` (teleports beside/behind you, then its `then` attack), `summon` (`"into"`,
    `"count"`, `"max"` alive). MobTelegraphs knows leap/line and skips summon/blink/burrow.
  - Enrage: bosses (or `"enrage": true`) below 40% (`"enrage_at"`) roar, attack ~22% faster, move 15%
    faster, glow, and unlock `"phase": 2` attacks. Every boss got phase-2 moves (root/ice/crystal/fire
    spike lines, summons, leaps, Hollow King shadowstep, Rimecoil burrow); Sandmaw burrows from the start.
  - Shields: `"guard": 0.8` blocks that much from the front unless mid-swing/staggered or the blow is
    unblockable/a riposte; flank them or break their poise. Done through a new hook in
    `CombatDepth.modify` -> `target.incoming_damage_mult(attacker, info)` (sets info.guarded), so damage
    numbers stay right.
  - Elites (`Mob.elite`, rolled by `MobSpawner.roll_elite`: ~7-13%, +5% at night): 2.2x health, 1.25x
    damage, bigger, aura, gold name with the affix, loot table rolled twice. Affixes: frenzied (faster),
    juggernaut (no knockback, huge poise), vampiric (heals 40% of damage dealt), volatile (corpse swells
    and bursts 1.35 s after death), warded (bubble soaks 30% of max health; breaking it staggers; returns
    after 12 s).
- **New monsters** (9): Bramblehide Bear (Vale/Deepwood: swipe->maul combo, pounce leap, enrages),
  Barkhide Treant (Deepwood: root line, weak to fire), Rimehide Troll (Frostpeaks/Highlands: leap, claw
  combos, frost breath when enraged), Dunecarver (Badlands: burrows and erupts), Fen Witch (Mirefen:
  kites, hex volley, blinks behind you and rakes, root line), Cinder Wraith (Ashen: fire volleys, blinks
  in and bursts), Glassblade Mantis (Shimmerglass: scythe->scythe->impale combos, very agile, leaps),
  Stormhorn Aurochs (Highlands/Vale: passive herds, charge->stomp), Revenant Shieldbearer (castle
  garrisons, shield). Their loot items are in `LootCatalog.ITEMS` (bramble_pelt ... stormhorn). Several
  old monsters got combos/agile/kite flags.
- **Keepers at the smaller places**: `MobSpawner._update_pois` reads group `beyond_pois` (BeyondStructures)
  and fills each place within 200 m: fort ruins and watchtowers get revenants (shieldbearer, archers;
  hold their post), shrines/cairns one big guardian, camps and the rest a pack from the region; the
  leader is an elite 35% of the time. Refills 10 min after cleared. `poi_sites()`, `poi_keepers()`.
- Tests (headless, `--fixed-fps 60`): `tests/mob_tactics_test.gd` (new: detail, pack slots, combo, leap,
  line, burrow, blink, kite, enrage, summon, shield, elites), `tests/mob_test.gd` (58 monsters),
  `tests/mob_beyond_test.gd` (now also checks the smaller places get keepers), `tests/cave_guard_check.gd`
  (every secret place's guards build). combat_test, combat_depth_test, mount_test, secrets_test pass.
- Kiting reset fixed (same day): monsters used to give up at their leash and heal to full on the way
  home, so a bow could never finish a boss. Now (`Mob._leashed`, `_past_leash`, `_hurt_t`): a monster
  that is still being hurt keeps after its attacker up to 2x its leash; it gives up past that or after
  6 s without a hit; once it is walking home from beyond its leash it ignores re-aggro (no more
  flip-flopping) and only heals after 4 s without being hit. Playtest (`-- --mobs`, 8 bosses x 4
  weapons): unfinished fights went from 11 to 1 (staff vs Glasswarden, just low staff damage, boss at 27%).
- Not seen in a renderer (headless only): proportions of the new detail parts, the shield and scythes
  may need tuning by eye in the gallery (`scenes/mobs/mob_gallery.tscn`).

## Blacksmith: ore, better racks, upgrades (2026-12-18)
- The Emberforge (Holt) buys ore at 135% of its value (`ore_rate` in `ShopCatalog.SHOPS`); nobody else comes close. `ShopCatalog.is_ore` / `MORE_ORE` say what counts. Ore drops from rock, slag and metal monsters (`LootTables.MOB_ORE`) and chests.
- Better racks open with coin EARNED, not held (`PlayerData.gold_earned`, `ShopCatalog.RANKS`: 400 / 1500 / 7500 / 20000). Shops with `ranked: true` (Holt, Wenna, Vell) list locked weapons and what opens them. `PlayerData.already_earned()` stops a recovered purse or a buy-back counting twice.
- 10 new weapons at the end of `ItemCatalog`; the 5 legendary `smith: true` ones never drop. They borrow icons (`icon_of`) until `tests/items_icons.gd` renders their own; the new loot parts do the same (`tests/loot_icons.gd`).
- Upgrades +1 to +5 (`scripts/items/weapon_upgrade.gd`, screen `forge_panel.gd`, key U at Holt): gold + ore + a monster part chosen per weapon (`PARTS`); legendaries want a boss trophy for +5. An upgraded weapon is the id `"arming_sword+2"`: use `ItemCatalog.base_id()` before comparing ids. +6% damage a level, runes grow up the blade.
- Adding a weapon: give it a line in `PARTS`. Test: `tests/forge_test.gd`. `weapons_test` over every weapon now takes more than 7 minutes: use `-- --only=<ids>`.
- Not seen in a window: the UPGRADE list and the rune glow.
- Quick test runner: `bash tests/qa_run.sh [names]` (isolated saves); `qa_parse` loads every script.

## Boss fights: stages and rolling (`scripts/bosses/boss_fight*.gd`, 2026-12-18)
- Every `boss: true` monster gets a `BossFight` child (`mob.fight`). All 12 fights are data in `boss_fight_moves.gd` (header explains every field): 3-4 stages with marks at shares of health, an opener after each roar, tempo, rest between strings, and arena hazards.
- New attack kinds: halo, rain, spokes, ring, volley, beam, plus grabs, shockwaves and pools. They live in `boss_fight_hazards.gd`; `mob_telegraphs.gd` draws their ground marks. Crimson = can't be blocked or parried: roll.
- Roll (`Combatant`): 0.48 s, untouchable for the first 0.34 s, can cancel early windups and the follow-through, buffered 0.45 s, gets you up from the end of a stagger. `undodgeable`, `dot` and `riposte` hits ignore it.
- Breaking a boss's poise puts it down for `BREAK_SEC` and opens it; hits during a big move's recovery do +20%. No damage during the 2 s stage change. Leaving or dying resets the fight. `bonus_loot` adds gear on a first kill.
- `boss_fight_bar.gd` draws the top-of-screen bar (notches, poise, stage name); `MobSpawner`'s old bar skips these bosses.
- Music hook: calls `Essentials.music.set_boss(on, stage)` if it exists. Look hook: `set_phase`, `telegraph`, `enrage`.
- Test: `tests/boss_fight_test.gd` (every stage and every move of every boss, reset, death, roll). Not played by hand: difficulty needs Noah's feel; tune `tempo` and `rest` per stage first.

## Cliffs without boxes (2026-12-18)
- Textures: `terrain_common.gdshaderinc` samples each photo through wandering, randomly offset and mirrored regions (`region_at`, `region_hash`) instead of a grid; `terrain_pbr`, `rock_prop_pbr`, the climb, vista and Wall rock shaders share it.
- Shapes: `WallShape.sample` ledges dip along the Wall and come and go (`keep`), so they no longer cross the columns as a grid. Ridges beside the outpost use `WallProps.crag_mesh`.
- Seen in a real window: no shader errors, frame time the same or a little better than before.
- `bash tests/qa_shots.sh --scene=beyond --view=name:x,z,up,yaw,pitch ...` takes screenshots and GPU frame times from an off-screen muted window, and prints shader errors. Headless runs never compile shaders. Noah is fine with windows; keep runs quick.

## Trails and wandering squads beyond the Wall (2026-12-18)
- `beyond_trails.gd`: ~35 km of worn paths linking arches, castles, sites and small places, solved once and shipped in `beyond_trails_baked.json` (re-bake after moving places: `trails_test.gd -- --bake`). Painted by `trail_mask.gdshaderinc`; bridges, cairns, signposts and camps in `beyond_trail_props.gd`; inked on the map by `map_charts.gd`.
- `scripts/mobs/mob_squads.gd` (`MobSpawner.squads`): 16 named warbands (`BANDS`, by region) march the trails. Far ones are only numbers; at most 2 have bodies at once. `Mob.march` is where a marching monster wants to stand. Breaking a band pays gold and emits `broken(squad)`. `-- --no-squads` skips.
- The land north of the mountains is drawn seconds after `world_ready`, but its collision stands before it (`BeyondTerrain.solid`; monsters fell through for ever there, Dec 23).
- Tests: `trails_test`, `squads_test`.

## Solved: crash while the game starts (2026-12-18)
- Heap corruption (0xC0000374) in ~40% of starts with an empty shader cache. Cause: `audio/general/text_to_speech=true`, which starts Windows' speech engine while Godot compiles shaders on worker threads. Off now: 0 of 22. Seen in an otherwise empty project too, so it is the engine, not our code. **Do not switch it back on.** People fall back to the recorded or murmured voice.
- `tests/load_crash_probe.gd` is headless and cannot see this kind.

## Water that reacts (`scripts/water/`, 2026-12-18)
- `WaterWorld` (attached by main.gd and beyond.gd) finds every flat "water"/"spring" surface plus the sea level beyond, tracks players, people, monsters and mounts near the camera, and feeds rings, foam collars and wakes to `water_pbr.gdshader`. Dec 22: everything the shaders share lives in `art/shaders/include/water_touch.gdshaderinc` (`touch_at()`), used by `water_pbr` and the cave's pools (`cave_pool`, found by the surface name `cave_water`). Wakes are the path travelled (`touch_path`, up to 8 trails, 2.8 s), so they curve through turns and fade where they were made. Pictures: `tests/wake_shots.gd`, `tests/pool_shots.gd`. Spray, drips and sounds (`water_sfx.gd`, made at boot) are pooled. Costs nothing while everybody is dry. `event` signal for other code; `WaterWorld.shot()` for projectiles.
- The outpost stream runs in its own shallow valley now (`stamp_flat` along `stream_pts`); the hills used to bury most of it.
- Test: `tests/water_test.gd`. The ripples themselves have not been seen in a window.
- Small pools (Dec 23): `spring` is the Moonwell's own magic glow, nothing else may use it; ordinary pools are `water`
  (steaming ones too). Water falling from a pipe is `spill` + `splash` (see `TownCharacter._pour`, both drawn after the pool:
  `render_priority` 1, or the pool covers them). In `water_pbr` the shore foam's reach shrinks with `foam_width`; below 3 cm it
  used to flip and cover the whole pool in torn strips. Pictures: `tests/town_water_shots.gd` (Vulkan, about a minute a pool).

## Outpost: terraces, ruins, strangers (2026-12-18)
- Ground: `town_levels.gd` (terrace heights), `town_terraces.gd` (retaining walls, stairs), `town_ruins.gd` (colossi, broken halls, 8 readable stones in group `town_steles`; texts in `STELES`).
- Dec 23: one stair taken out by Noah's wish. To take out another: `GONE_STAIRS` in `town_terraces.gd` (nothing else in town moves). `STEPPED_ENDS`: a wall that
  runs out in a bank ends in level, broken steps there. The side walls of every stair go down to the ground (`_lowest`).
- People walk streets: `TownBuilder.route(a, b)` is used by `NpcBrain.town` and `GuideBrain.town`; `street_point(rng)` gives a random spot.
- `scripts/characters/wardrobe.gd` dresses everyone: `stranger` (crowd: pilgrims, Gravewatch, Listeners, corpse-finders, mercenaries), `regular` (named people, always the same), `fighter` (rivals). One piece per frame; NPC armour capped at 0.22; their armour casts no shadow and fades out at 35/80 m. `town_whispers.gd` holds the lines and stone prompts. Strangers stop, stare at old stones, and turn to look when you come close.
- 8 new armor sets in `ItemCatalog.ARMOR_SETS` with helms `mask`, `veil`, `beak`. They borrow icons (`icon_of`) until `tests/items_icons.gd` renders their own.
- Light: deeper cool shade, warm haze (`env_outpost_day.tres`); sun shadows reach 200 m instead of 400. With the armour rule that cut draws ~40% (court view 21-24 ms to 17.6 ms at 720p).
- `qa_shots.sh` extras: `--group=strangers` (portraits), `--hide=npcs` (cost of a group).
- Failing before this work too: housing_test (storage walk at Hillcrest and Millside, stage 0), day_night_test (lamps), people_test line ~301 (companion freed).

## Plants and trees (`scripts/plants/`, 2026-12-18)
- `plant_mesh.gd` grows 14 species (`SPECIES`) from a trunk, branches and leaf cards, in three detail levels (near 38 m, middle 130 m, far). `plant_field.gd` holds a forest: far trees in 256 m cells, near ones re-picked every 5 m. `plant_motion.gd` feeds the shader globals (wind, gusts, six nearest walkers, four springs); `PlantMotion.swing()` and `.impact()` are called from `combatant.gd` and `projectile.gd`.
- Used by `beyond_scatter.gd`, `wallwood_builder.gd`, `town_props.gd` (`TownProps.grow`; the town cache stores a `PlantList`), `homestead_site.gd`. Ground cover beyond uses `PlantMesh.ground_*`. The outpost uses the toon shader variants.
- Not done: felling trees (`PlantField.chop` returns false).
- Test: `plants_test`.

## Framerate notes (2026-12-18)
- Same town view at 720p: 17.0 ms before today, 14.3 ms now. The outpost is limited by scripts, not the graphics card. Savings: far people walk in fewer, longer steps and standing ones skip physics (`Adventurer._lod`, `_rest`); armour is one node per bone (`ArmorBuilder._merge`).
- `qa_shots.sh --cpu=1` splits a frame into scripts, physics and GPU, `--cpu=2` gives the cost per part of a person, `--profile=1` the draws per branch.

## Side quests and bounties (`scripts/quests/`, 2026-12-18)
- `SideQuests` (autoload, `side_quests.gd`) keeps score in `Journey.flags.side` and pays rewards. Words are data: `quest_data.gd` (its header documents every step kind), `bounty_data.gd`, `contract_gen.gd` (3 jobs a day from the date).
- `quest_outpost.gd`: offers, turn-ins, "!" and "?" signs, stone frogs, Finch the clerk, caught rogues in the stocks. `bounty_board.gd`: the posters. `quest_beyond.gd`: sites within 170 m of you are set up and cleared again. `quest_rogue.gd`: one bounty, including duels, surrender and the choice after. Spared rogues come back once when you are nearly dead.
- New quest: add it to `quest_data.gd` and run `quests_test` (plays every quest down every branch, then in both real scenes). Pictures: `tests/quest_shot.gd`.
- People a quest waits on never leave town (`People.is_away`).

## Sculpted monsters and attacks with weight (Dec 21)
- Bodies: recipes in `tools/sculpt/beasts_*.py` (built on `beast.py`), baked by
  `bash tools/sculpt/bake_mobs.sh [ids]` into `models/mobs/<id>.res` (one skinned mesh).
  The bake runs in an empty temp project, because short headless scripts hang on quit in this one.
- `MobBody` (a Skeleton3D) follows the `MobRig` pivots, so deaths and effects keep working.
  A mob with no `.res` still gets the old built-from-parts body plus `MobDetail`.
- Movement: `MobMotion` plants feet with IK, picks gaits by speed and stages every attack
  (coil, blow, follow-through). Damage timing still comes from the catalog; balance is unchanged.
- Sounds listen to `MobRig.sound_beat(kind, strength)`: footfall, wing, swing, jaw_close, ground_hit.
- All 46 roaming kinds are sculpted: four-legged (`beasts_quad`), bugs (`beasts_bug`), flyers
  (`beasts_fly`), humanoids (`beasts_biped`), serpents, centipedes and oozes (`beasts_soft`).
  Bosses are flesh from `beasts_boss.py` plus `BossLook` regalia (see "Boss bodies") and share the new movement. In `beast.py`, use `Chain` (not `Loft`)
  for parts that run across the body.
- Cost: hair and eyes cast no shadow; the shadow comes from a rougher copy (`Shade`). Bodies past
  28 m / 55 m animate every 2nd / 4th frame (`MobRig._pace`). Time a pack of 24, old bodies against new,
  with `tests/mob_pack_perf.gd` (needs a real graphics card).
- Look at it: `tests/mob_strips.gd -- ids look|walk|run|attacks` (OUT=dir), film strips in seconds.
- `wildlife_test` must run WITHOUT `--fixed-fps` (it waits for real loading).

## Boss bodies (Dec 18)

`scripts/bosses/boss_look.gd` replaces the plain MobRig shapes of every boss that has a recipe in
`boss_look_lords.gd` (two legs) or `boss_look_beasts.gd` (the rest). `MobDetail.dress` hooks it in.
Recipes draw with `boss_look_forge.gd` on a worker thread (15k to 25k triangles, about 15 ms, cached per
boss). Layers: `-2`/`-3` break off at that stage, `+2`/`+3` grow in, `~` is near-only detail. `BossFight`
drives `set_phase` and `telegraph`. Pictures: `tests/boss_look_shots.gd` (OUT, ONLY).
**Sculpted flesh (Dec 22):** the bosses listed in `RECIPES` of `tools/sculpt/beasts_boss.py` have a baked body like the
roaming monsters (`bash tools/sculpt/bake_mobs.sh kharzul`), and their `boss_look_*` recipe only draws what they wear,
what breaks off and what glows. Do not add flesh there again. Rimecoil, Glasswarden and Varkhul keep fully built bodies.
Two-legged ones use `Lord`: sculpted upright with the arms spread so they never fuse with the flanks; meta `spread` and
`bend` tell `MobBody` how to put the hunch and hanging arms back. `mob_hide.gdshader` has `fineness` (relief scale) and
`flare` (windup glow) for them. One-sided parts (a fist and an open hand) must be laid on as tubes, the sculpt itself is mirrored
left to right. Cost per sculpted boss: 11-38 draws, 20-54k triangles before LOD (not timed on a real card yet). Attack timing and numbers are untouched.
Signs: a pivot that points along -Z lifts with +x. Serpents and two-legged jaws had it backwards.
`toon_cloth` no longer flips NORMAL on back faces (Godot already does), so capes are not pale from behind.

## Music (Dec 18, big update Dec 21)

`MusicDirector.pick_mood()` decides calm / wild / danger / fight / boss and `pick_track()` which file in
`audio/music/` that is. Wild themes resume where they stopped and rest after two plays. Test: `tests/music_test.gd`.

**Beyond the Wall has its own two playlists** (Dec 23, `scripts/essentials/beyond_songs.gd`): ROAD, six pieces that take
turns with each region's own theme (theme, 10-24 s of quiet, a road piece, 50-95 s of quiet, theme again; castles, ruins,
caves and vaults keep only their own), and FIGHTS, six pieces for battle. Bosses have one piece in three stages. **B**
beyond the Wall opens that book (hearts and switches as in town, kept in the same settings; a click on a fight lets you
hear it at full heat until you close the book). Picture: `tests/songbook_shots.gd -- --wild`.
How a fight sounds (`music_director.gd`, "Fights"):
- *Read ahead*: the next ordinary and the next dire fight are always chosen and read on worker threads, so nothing loads at
  a blow. Dire (`dire_straits()`): a human after your pack, an elite, four hunters, under 40% health, or a pack worth 1500.
- *Hunted*: mood danger plays `<id>_hunt.ogg`, the coming fight's pulse in its own tempo and key. The first blow waits for
  that pulse's next beat (at most 0.57 s) and the fight comes in on a bar that opens with a hit (`enter`). `<id>_blow.ogg`,
  one hit in its key, is laid over every entrance but the strong first bars. If the first blow makes it dire (a human steps
  in while wolves hunt you), the dire piece takes over there and then.
- *Heat* (`heat()`, 0 to 1 and more: health lost, how many hunt you, elite or human, a rich pack, how long it has gone on):
  over 0.5 the second layer (`<id>_2.ogg`: more drums, trumpets, and guitars only in the two dire pieces) joins on the next
  barline; it leaves under 0.3 or after 8 s below 0.5. Boss stages change on barlines too.
- *Over*: at the next barline a closing chord (`<id>_end.ogg`, shifted to the key the piece had reached: `up`), then 12-22 s
  of nothing. Only when the last foe is down (`_foe_down`) or a duel is won: none if you ran, died, or it took under 14 s.
  People count as hunters too (`_hunters`: the brain's target), so a rival who circles keeps the music going. A fight that flares up within 45 s goes on where it stopped; after that
  the next one is never the same piece.
- Rows in BeyondSongs hold the count of bars and beats, entrances and key changes: **re-check them if a score changes length.**
Scores: `tools/music/beyond.py`, band and mixing desk `band.py`, `render_beyond.py [--draft | --both] names`. Extra samples: the
karoryfer.* libraries from github.com/sfzinstruments beside the other two (see the top of band.py). Their .gitattributes
turns line endings inside audio files and **breaks the guitars**: put `* -text` in `.git/info/attributes` and check out again.
Quality: `docs/MUSIC_BAR.md`, `critic.py` (loudness, colour, harmony), `critic_tune.py stand NAME FILE` (can the tune be heard).
Claude can't hear: all of this was measured and read, Noah's ears decide. Test: `tests/beyond_music_test.gd`.

**The outpost plays a ten-song playlist the player shapes** (`scripts/essentials/songbook.gd`). It moves on by
itself at the end of a time through, after about two minutes (`MusicDirector._next_song`, SONG_TIME). Per song: click to
hear it now, a heart (favorite: two turns per round instead of one), a switch (off: skipped; the last one can't be
switched off). Also repeat, next, volume. Kept in `EssentialsSettings` ("songs_favorite", "songs_off", "song_repeat"),
so shared by every save. Two ways in: **B** anywhere in the outpost, or **E at the Players' Stand**, a small canopied
stage at the plaza end of Lantern Way (`players_stand.gd`; the stage itself is `town/players_stage.gd`, in the town cache).
`songbook_menu.gd` is both the "now playing" plate (top left under the clock) and the list. Closed during the intro,
duels and while another screen is open. No controller button (the pad is full): use the stand.
Tests: `tests/songbook_test.gd` (headless), `tests/songbook_shots.gd` (renders + checks the Music bus has sound).
To add a song: write it in `tools/music/songbook.py`, render, add a row to `Songbook.SONGS`.

**Rendering** (dev machine only): `tools/music/render.py [names]` (numpy, scipy, soundfile; about 12 minutes for
all 36, 3 workers, 6 GB of memory: don't run Godot beside it on a 16 GB box). Since Dec 21 the instruments are real recordings (`samples.py`, CC0 libraries VCSL
and VSCO-2-CE, about 2.4 GB, not in the repo): clone both into one folder and set `WALL_SAMPLES` to it. Every take's
pitch is measured on load, because the file names disagree about octaves and tuning. Choirs, duduk, pipes, bowls and
deep drums are still synthesised (`engine.py`). Noah has heard the ten outpost songs and loves them; the older 27 re-recorded tracks he has not commented on.

## Deeper skills (Dec 18)

The three disciplines have 14 skills each on a 5 x 6 grid. The last row (level 25) is three oaths per tree,
kind "oath", ids `oath_*`: a strong gain with a price, one across all trees (`SkillTreeData.sworn()`).
`weapon_mastery.gd`: practice with ten weapon families, ranks 1 to 10, techniques at 3, 6 and 10, saved as
`PlayerData.mastery`. `SkillRuntime.hold(kind)` adds the held weapon's mods to every `total()`. New mods are
listed at the top of `skill_runtime.gd`. Splash damage carries info `echo` so it never triggers itself.
Tests: `skills_test.gd`; pictures: `skills_shots.gd`.

## Test run (Dec 18)

Every test passes on its own; `story_test` needs LIMIT=1700. New: `playthrough_test` (sheath, storm, loot across
the Wall, swimming, unsticking), `crossing_test` (ROUNDS=n, there and back). One crash (segfault, no trace) was
seen once in `playthrough_test` right after 30 s in the outpost; 23 crossings and 8 repeats did not show it again.

## Polish pack (Dec 18, `scripts/polish/`)

`polish.gd` `attach()` is called by Essentials in both play scenes.
- `foley.gd`: `step(surface)` gives the next recorded footfall (21 surfaces, 5-8 takes each, never the
  same twice running) and `GROUND` is how loud each is; also sounds made in code on a worker thread
  (heartbeat, rain, wind, thunder, hooves). `res://audio/foley/<name>.ogg|wav` wins.
- Footstep recordings (Dec 22, Noah: each thing you walk on its own sound, high quality, not too loud):
  `audio/foley/steps/<surface>_<n>.ogg`, all equally loud, built by `tools/sfx/steps/build.py`,
  credits beside them. To change one surface, swap its source there and run the script for it alone.
- `ground_underfoot.gd` says what a body stands on: water, rugs (`Underfoot.patch`), then the material
  each collision shape was built with (`TownMesh.add_shape(shape, xf, mat)`, `OutpostKit`: pass the
  material key, or "=bridge" to name a sound outright), then the painted ground. A new material key
  needs a word in `WORDS` only if its name does not say it. Check: `tests/footsteps_test.gd` (~50 s).
- Dec 30, Noah: steps and hooves far too loud, late, "like from underwater". They were nearly all bass
  (nothing over 500 Hz on wood, stone, hooves), so `build.py` now opens dull recordings up (`TONE`) and
  makes the heel the loudest moment. Sounds start `Foley.lead()` before the foot lands; the slider "Wireless
  speaker delay" (`speaker_delay`) adds to it. Your own feet and mount use plain players: a 3D one waits for
  the physics tick and cuts the highs. Volume: `LEVEL` in footsteps.gd and mount_sounds.gd. Check:
  `tests/step_contact.gd` + `.py` (records a walk and a ride; how loud, how clear, how late).
- Loudness as heard from the camera (A-weighted, loudest 0.1 s, effects at 90%): steps -51 (slow walk) to
  -40 (sprint), hooves -44 to -37 (Dec 30); water steps about -42 to -38, wading -40 to -36, strokes -32 to -28, jumping in -27
  to -21, monsters' calls -21, music -30 to -25, blows -20 to -11. `WaterSfx.EVEN` makes water sounds comparable.
- In water `WaterWorld` plays the steps (`audio/water/step_*`, `wade_*`), `footsteps.gd` stays silent.
- `footsteps.gd`: in time with `CharacterLook._phase`; you plus the four nearest people.
  `surface_under()` picks the ground from the biome or the collider's path.
- `weather.gd` (beyond only, child of Atmosphere): a spell every 4 to 9 minutes, 2 to 4 minutes
  long, by region. Writes `BeyondAtmosphere.weather`, `PlantMotion.wind` and
  `Mob.sight_scale`. `bring("rain")` starts one, `bring("")` clears it.
- `low_health.gd`: crimson edges and heartbeat under 30% health.
- `beast_log.gd` + `creatures_tab.gd`: the Creatures page (L). SaveGame.extra["beasts"];
  weaknesses still come from `CombatDepth.bestiary()`.
- `photo_mode.gd`: P. Pauses the tree; pictures in `user://photos/`.
- `ThemeDB.fallback_font` is now UiTheme's, so labels without a font match the rest.
- Monsters rock away from a blow (`MobRig.shove`), people flinch harder (`PoseDriver.kick`).
- Test: `tests/polish_test.gd` (with a window and OUT=<dir> it also saves pictures).
- Freed objects: without a debugger attached, Godot 4.8 does not check that an object still
  exists before calling it. Usually you get a script error, sometimes a segfault
  (`tests/death_home_test.gd` with POKE=1 shows it). After every `await`, check
  `is_instance_valid()` / `is_inside_tree()` before touching anything from before it.

## The long sleep: what the story costs (Dec 18, `scripts/story/long_sleep.gd`)

People you know come home breathing and do not wake; they lie on biers at the Shrine
(E "Sit with ..."), gone from their haunts, talks, parties and quests.
- `Journey.flags`: `sleepers` (keys, oldest first), `sleep_beats`, `sleep_debt`, `falls`
  (your deaths), `sleep_known`, `raid_lost`, `shrine_held`.
- Chapter 4 and 6 each take one (`BEATS`). The raid in chapter 8 has "The shard's light":
  every standing raider drains 0.32 a second, your death costs 20; at 0 the regular you like
  best falls asleep. After Odric's confession (chapter 9) dying beyond the Wall costs one
  person per homecoming. At most `MOST` (6).
- Never taken: party members and anyone in an open side quest (`SideQuests.involves`).
  Quests that need a sleeper are not offered.
- Endings: home and warden wake everyone; dawn leaves the first sleeper asleep.
- Tremors from Act II on, more often in Act III (respects the camera shake setting).
- A save loaded in the middle of the raid, or before Vesper's talk, now picks the night up
  again (it used to get stuck).
- Test: `tests/long_sleep_test.gd`. Words: `story_lines.gd` ("The long sleep").
- Fixed along the way: the raid's first wave came twice (three uncounted raiders fought on);
  `LoadingScreen` now remembers a crossing asked for while its curtain is still coming down
  (it used to be dropped); talk prompts hold a `weakref` (`OutpostHosts.place_of`), so people
  who die do not spam errors.

## Grass (Dec 18)

- `scripts/plants/turf_mesh.gd` makes a square patch of curved blades, ordered by rank on an
  even spread. Both lands scatter patches (MultiMesh); the shader thins high ranks with
  distance and widens the rest. Near chunks get bent blades, far ones plain triangles.
- Beyond: `art/shaders/turf.gdshader`, placed by `BeyondGroundCover`. Each blade reads the
  land's height grid (exact triangle), the terrain photo's mean colour, and the same noise and
  trail mask as `terrain_pbr`, so change those together. Cells are built a few rows per frame.
  A clearing's optional third number is how far turf stays away (5 m at arrival points).
- Outpost: `town_grass.gdshader` repeats `town_ground`'s grass colours and reads its paint mask.
  `TownBuilder.grass_density` (0 to 1) thins it.
- Cost: under 1 ms beyond at 1280x720, nothing measurable in town.

### Grass, richer and varied (Dec 21)

- **Under the blades:** `tools/gen_sward.py` paints `art/textures/turf/sward.png` (R light, G height, B random per blade), a
  shader global (`turf_sward` in project.godot), so no material has to set it. `tp_sward()` in `turf_paint.gdshaderinc` shows it
  through triangles that each shift, turn and mirror it, and the taller blades win at a join: no repeat to see. It replaced
  the blurry noise strokes. Used by town ground, forest floor and trails.
- **Blades:** `turf_life.gdshaderinc` `tl_blade()` works out each blade's turn, lean, height, width, tone and tuft from its
  place in the world, so the shared mesh patch never looks the same twice. Used by `town_grass` and `turf`. A few are seed stalks.
- **Black dots along blades** were the finishing pass's ink lines on things two pixels wide. Turf writes stencil 2;
  `post_painterly.gdshader` skips those pixels and its next pass `post_painterly_turf.gdshader` finishes them without lines.
  Both share `include/post_painterly.gdshaderinc`: change the look there. Letters use stencil 37; keep the numbers apart.
- Town blades define `TOON_NO_RIM`: the rim light turned the whole field pale at a low angle.
- Quick check: `tests/grass_shots.gd` (a small test field, about 40 s in the cloud; `--time` for cost). Pure lawn costs about 14%
  more than before on the software renderer, measured with the sward uncompressed (lavapipe unpacks BC7 very slowly, a real card
  does not). Not yet measured on a real card. If it matters there: `BLADES` in `town_builder.gd`, or the 16-42 m fade in `tp_detail()`.
- **Leaves, clover, flowers, pebbles (Dec 22):** one sheet, `tools/gen_litter.py` -> `litter.png` (8 x 8 pictures: 24 leaves,
  twigs, clover, flowers, stones; global `turf_litter`). `tp_bit()` lays them in layers, each turned its own way, every bit with
  its own size, place, turn and mirror; slow noise makes drifts, colonies, gravel streaks and bare gaps. Never lay ground detail
  on one straight grid: it shows from above.
- **Leaves gather:** `LitterMap` (`scripts/plants/litter_map.gd`, global `litter_map`) is a small top-down map of the outpost.
  `PlantField` with `litter = true` marks its trees and `TownProps.rock()` its stones. New trees or stones placed another way call
  `LitterMap.tree()/stone()` before `commit()`. Beyond the Wall the flowers, ferns and pebbles are meshes; `_drift()` in
  `beyond_groundcover.gd` gives them patches and bare stretches.
- **Fireflies** were flat pale squares by day. They are soft glows in the group `night_only`, which `day_night.gd` shows after dark.
- **Pale, square-edged fir boughs:** the plant cards took the rim light over the whole card and showed cards seen edge-on.
  `plant_card_toon` defines `TOON_NO_RIM`; edge-on cards thin out.
- `grass_shots.gd --north` shows the Wallwood's colours. Software renderer, against the version before: lawn -8 to +10%, a trail
  filling the view roughly +12 to +30% (runs vary). Not measured on a real card.

## Voices and wildlife (Dec 18, `scripts/polish/`)

- `voices.gd`: creature sounds. **Monsters use real recordings (Dec 21)**: `audio/mobs/<kind>_<act>_<n>.ogg`
  (acts: call, strike, hurt, death, idle) and `audio/mobs/fx_<name>_<n>.ogg` (bite, claw, ram, slam, breath,
  shots, steps, wings). Drop in another `_<n>` and it is used. Only horses and snorts are still made in code
  (`KINDS`). `kind_of(def, id)` picks the voice: `BY_ID` first, else from the body.
  A new monster needs nothing; give it a line in `BY_ID` if its body plan's voice does not suit.
- `tools/sfx/mobs/build.py` rebuilds the files from OpenGameArt CC0 packs (list and links in
  `audio/mobs/CREDITS.md`): each take is a few recordings layered at a chosen speed. Every file ends at the
  same loudness, so the mix lives only in `mob_voices.gd` (`LEVEL`, `REACH`).
- `mob_voices.gd`: watches state, health and the attack timeline (`_attack`, `_attack_t`, `_attack_struck`,
  `_attack_landed`: keep their meaning) of monsters within 46 m (bosses 90 m), and listens to
  `MobRig.sound_beat(name, strength)` when the rig has it (footfall, wing, ground_hit; heavy monsters step
  aloud). The throat strains 0.22 s before the blow, the blow sounds on the strike. `CHORUS` keeps packs from
  shouting in unison. Sounds follow the body, pan, dull and fade (small: gone by ~45 m; bosses carry 120 m).
  Test: `tests/mob_sounds_test.gd` (every monster and attack has a recording; levels per ear by distance).
- `mount_sounds.gd`: footfalls from MountRig's legs (`mount_gait.gd` `offset()` says when each lands) on
  the ground `Footsteps` reports. Dec 22, Noah: no "bones hit by a stick". The computer-made hoof tick is
  gone; `audio/foley/hooves/` holds recorded `hoof`, `hoof_hard` (stone; highs cut or it knocks), `paw`
  and `claw`, built by `tools/sfx/steps/build.py`, with the ground's own step quietly under the forefeet
  (none on stone). Snorts and neighs are recordings too (`audio/mobs/snort_idle_*`, `horse_call_*`).
  Sculpted mounts now trot between walk and gallop (`_trot`), with strides that grow with speed: before,
  15 footfalls a second at riding pace. Check: `tests/mount_sounds_test.gd` (15 s; `--log=` writes a ride down).
- `wildlife.gd`: ground flocks that startle, soaring birds, butterflies, songs per region and
  time of day (`LIFE`, `TOWN`). Shader `art/shaders/small_wings.gdshader`.
- Nobody has listened to these (or the recorded monster sounds) by ear yet; they were only measured (pitch, level, brightness).
- Test: `tests/wildlife_test.gd` (SHOT_OUT=<dir> with a window for pictures).

## Signs, captions, castle stairs, night (Dec 18)

- **No floating words.** `scripts/polish/carving.gd` cuts text into a surface (a stencil opening, then the letters' floor and walls seen through it). Use `stone()`, `post()`, `board()` or `cut()`; never add a Label3D for a place. Waypoints are a symbol only. `CombatFx.number()` drops everything but figures. `PeopleHud.bubble()` shows speech as a caption at the foot of the screen. Only name plates stay, and the player has none.
- `tests/sign_shots.gd` fails if any words float in the outpost, and takes front/side pictures with `--out=<dir>`.
- **Castle stairs** (`beyond_castles.gd`): the old collision slope ran the opposite way to the steps. Now a solid wedge, a landing, and `_on_stairs()` keeps crates, rubble, snow and crystals off. `beyond_castles_test` walks up every flight.
- **Night**: merchants close 22:00 to 6:00 (bell on the counter), a watchman walks (`scripts/polish/night_watch.gd`).
- **Publishing**: `bash tools/publish.sh "what changed"` after a commit.

## Mounts, third pass (Dec 23, the 150)

- **Steeds** (pony, courser, destrier, starfire, ram, swiftfang, cragback): `tools/sculpt/steeds.py` (class `Steed`; `beasts.py build()` gives the bodies of ram, wolf and lizard). Coat, eyes, hair, saddle, bridle and packs are all in the mesh. `GODOT=godot bash tools/sculpt/bake_steeds.sh [ids]` -> `models/mounts/<id>.res`. Never change a .res.
- **Griffin, drake and the four hidden mounts** are monsters' bodies: `tools/sculpt/beasts_mount.py` -> `models/mobs/<id>.res` (as `bake_mobs.sh`), then their saddle and neck rope: `godot --headless --path . --script res://tools/bake_tack.gd -- <ids>` (FIT table: `lift`, `long`, `rope`). Re-bake the saddle after every change to the body.
- **Reins** (`mount_reins.gd`, `rein.gdshader`): both in one draw, from the bit along the neck's own pivots to the rider's closed fists (`CharacterLook.holds_reins`, `fist(side)`). Where they run is mesh meta `reins`.
- `mount_gait.gd` walks upright animals, `mount_sprawl.gd` the cragback (a waddle, then a crocodile's bound); the rider goes with its back (`MountRig.carries`, `seat_now`).
- **Hair** that lies on the body needs a constant `along` (UV2.y) or the wind carries long braids away from the neck: `plait(..., lies=)`.
- **Paint**: coats darker than about sRGB .05 fall under `mob_hide.gdshader`'s threshold for pupils and mouths and turn pure black in blotches. For a black animal use the catalog colour `sheen` instead (rim colour, alpha = how deep the black).
- **Cost**: `MountRig._lighten()` sets `lod_bias` 0.5. One mount draws 75,000-165,000 triangles at 5 m and 8,000-70,000 at 40 m, in 3-15 draws. The Hoarking and Aldervane keep their full weight until about 20 m: there is only ever one of each.
- Look at one: `tests/mount_shots.gd -- --out=<dir> --id=courser --views=side,three --speeds=0,5,16 --rider=1`.
- Riding: E takes a pack beside you (`Mount._look_for_loot`), and only gets you down when there is nothing to take.
- Arch courts and tunnels have solid floors (`ShaftGate._mound`, `_tunnel`); `tests/arch_floor_test.gd` drops the player at all 16.
- The camera rides 0.62 m right of the back (`PlayerController.SIDE`), less beside a wall.

## Getting on a mount and hopping off (Dec 30, `scripts/mounts/mount_vault.gd`)

- E: a few quick steps round to its flank (whichever side they stand on), a foot in the stirrup, the far leg over its back, down into the saddle: 0.7 to 1.2 s and the steps. Off: a leg over, a drop, knees give: 0.6 to 1.1 s, taller animals longer.
- **Only the picture.** `Mount.ride()` / `dismount()` still put the body in its place at once (`mount`, `look.seated`, speeds). `CharacterLook.vault` draws the look on its way there and is null when it is over; its physics step keeps moves, jumps and blows waiting. Code and tests that ride and then move at once wait for `look.vault == null`, or set `MountVault.skipped`.
- The path is `UP` / `DOWN`, the limbs `UP_POSES` / `DOWN_POSES`, written for the left flank and mirrored; `PoseDriver._vault_layer` lays the pose and puts foot and palms on the animal. The reins are taken near the end. `MountRig.give()` makes the animal dip and lean under the weight.
- No vault: killed or let go in the air or water, and an animal that stands on the very spot of its rider.
- The camera follows `look.footing()` and `saddle_lift()`, so it glides up instead of jumping.
- The cloak is told a drawn-up knee hangs lower than it does (`ClothDriver`), or `cloth_flow`'s "tuck" pulls it through the chest.
- `tests/vault_test.gd`: every mount, broken off, killed half way (20 s). Pictures: `tests/vault_shots.gd -- --out=DIR --id=courser,ram --from=x,z --view=x,y,z`.

## Cobblestones (Dec 18)

- Streets, plaza and the Lookout are laid with separate stones: `scripts/outpost/town/cobbles.gd` builds one 8 m patch per kind, `cobbles.gdshader` stands each stone on the land and drops those outside the ground's paint (G cobbles, B plaza stones). To pave a new place, paint it in `TownBuilder._stamp_all`; nothing else is needed.
- Where street and plaza stones meet there is no line: `Cobbles._band` (2 s on a worker at load) fits single stones that grow from one size to the other (power diagram, big ones first); `band_tex` tells the patches to leave that ground free. `SIZES` sets the mix of sizes everywhere.
- The ground shader lies 4.5 cm lower under paving and shows bare earth there up close; past 44 m the painted pattern takes over.
- `tests/stacked_floor_test.gd` (`-- --scene=outpost|beyond`) lists floors of different materials at the same height: those flicker. Never lay a slab level with the ground.

## Aim, voices, shrine, grass (2026-12-18, evening)

- **Aiming:** `PlayerCombatInput._screen_aim_point()` uses `Camera3D.get_camera_transform()` (h_offset counts; `global_position` ignores it)
  and starts the ray level with the player's chest, so nothing behind you is hit. `Combatant._aim_dir(from, speed, drop)` holds over for
  `Projectile.DROP`. `tests/aim_true_test.gd` fires at walls in every mode and fails past 0.6 degrees. The crosshair is hairlines in `combat_hud.gd`.
- **Voices:** the made-up babble is gone for good (Noah hated it): a line with no recording is silent. `tools/voices/dump_lines.gd` now also
  lists side quests, bounties, contracts, the Lanternbound, the Long Sleep and battle barks. After rendering, run `--headless --import`.
- **Shrine of Accord:** `scripts/outpost/town/shrine.gd`, built from `masonry.gd` (bevelled blocks, turned bowls, boulders, crystals; UV.x = 0 on
  an arris) with `art/shaders/masonry.gdshader`, `crystal.gdshader`, `spill.gdshader`. The "crystal" town material uses the same crystal shader.
  The node name `ShrineCrystal` is used by the story; keep it.
  It has no name stone (Noah, Dec 23: "this sign is not necessary"). The nameless node `ShrineNamed` keeps it on the map.
- **Grass:** `art/shaders/include/turf_paint.gdshaderinc` paints ground between blades (strokes, clover, worn earth, leaves) for the town ground,
  the forest floor and the forest trails. Bend strokes by shifting, never by turning world coordinates (that gives static).
  `scripts/outpost/wallwood/forest_floor.gd` lays the forest floor and its blades; the blades' mask there has one channel.
  Town blades now grow on level ground too, except inside house footprints.
- **Mounts** stand on built floors (`Mount.ground_y` casts down), not on the land under them.
- **Windows:** `tests/window_clear_test.gd` fails if any window is covered by a wall, tower or roof. Signs go on their own post when a porch or low eave is in the way.
- **Garden plants:** `scripts/plants/herbs.gd` through `TownMesh.herb(kind, at, size, yaw, tint)`.
- **Voice bank complete (2026-12-18):** 12,113 known sentences rendered (all 20 people, six stranger voices). New dialogue is silent until you rerun
  `dump_lines.gd`, `render.py` and `--headless --import`.
- **Wall rock** (`wall_rock.gdshader`): bedding, joints and grain by a cloud thread; the beds fade in and out along the face on purpose, ruled lines read as a net.
- **Town, second look (2026-12-18, night):** fires are `TownMesh.flame()` (one viewer-facing card, `art/shaders/flame.gdshader`; gates use the key `g_flame`);
  Heart Tree bark and camp logs use the key `great_bark`; `shrine.gd` also builds the Moonwell; the brook is the surface key `stream`
  (water_world knows it) and is wider than its bed on purpose. Bumps from screen derivatives go through `sn_tilt()`, and ground and bark shaders
  define `TOON_NO_RIM`: without both, creases show as pale single-pixel specks.

## Paused 2026-12-18: replacing geometric shapes with real models

Noah asked for a pause here. Noah likes the current art style; keep it.

**Finished**
- Building walls (`town_surface.gdshader`): masonry, brick, shingle and slate have real depth (`relief_depth()`, a short ray walk near the camera), uneven hewn blocks, worn edges, mortar. 14 to 17 ms a frame in town, a little more than before. Close up the faces could take more grain.
- `TownFurniture.lantern()` is a glass and iron lantern (`lantern_glass.gdshader`) used everywhere; `TownProps.trail_lamp()`, `.mushroom()`, `.boulder()`; climb trail lamps and campfire use the town ones. Photographed at dusk in the Wallwood.
- Beyond the Wall: `beyond_monuments.gd` places sculpts for the Beacon, Sunscar Arch, Titan's Ribs and stone circles. Sculpts come from `tools/sculpt/monuments.py` via `bake_monuments.sh` into `models/beyond/`.
- Grass beyond the Wall, all voices, Wall rock relief, town pass: done earlier.

**In progress**
- New boulders, waystones, climb trail lamps, campfire and gate mushrooms have not been looked at in game yet.
- Trail lamp posts use "bark", which shows stepped plank lines; try "great_bark". Glowing mushrooms could be brighter at night.

**Queued from Noah, not done**
- The rest of the sweep: Elder Tree crown (use "crown" sprays as `_heart_tree` does), Geode Crown rim and crystals (`Masonry.crystal`), Drowned Temple idols and box reeds, obsidian spires, notice board, barrels, crates.
- Beyond the Wall ground: hard-edged dark rock patches and pale curls in distant grass (`terrain_pbr.gdshader`).
- Shop and house interiors, and real goods on the market stalls: a separate thread and branch.
- Later: higher-stakes story, sculpted ram, wolf, lizard, griffin and drake mounts, control hints overlapping skill slots, mist card edge at the shaft gates, two stalls missing in town.

Tools: `tests/qa_shots.sh --lights=Wallwood` photographs lamps; `tests/beyond_sites_shots.gd -- --only=<NodeName>` photographs landmarks.

## Gate carvings, courts and crystals (`scripts/wall/shaft_gate.gd`, `scripts/beyond/crystal_cluster.gd`)

- `ancient_stone.gdshader`: carvings have depth. Within 16 m a ray walk sinks
  the cuts in (`carve_depth`, metres; past about 0.14 motifs swim), bevels tilt
  the light, and every cut gets a shadow under its upper lip and a lit lower
  lip, because the gates stand in the Wall's shade. Fine cuts fade by pixel
  size so nothing shimmers. `carve()` holds the motifs.
- The court: separate stones right out to a ragged rim, a medallion inside a
  kerb of cut blocks (`_kerb`). Rubble is `TownProps.boulder`. Ashen gates have
  obsidian clusters instead of orange-rimmed spikes.
- Forest trails: the painted grey stepping stones are real slabs now
  (`wallwood_trails.gd`, `_stepping_stones`).
- `CrystalCluster` (preload it, no class name): `build(seed, height, spread)`,
  `place(...)`, `into_town_mesh(...)`; palettes violet, teal, blue, rose, ice,
  ember, obsidian. Material key `crystal_<palette>` in `BeyondMats`.
- Look: `tests/shaft_gate_shots.gd -- --only=<region>_front|_close|_court|_jamb,
  trail_a_down`; `--cost=<other shader file>` prints GPU time against another
  version of the stone shader. `tests/crystal_shots.gd` for the clusters.

## Interiors and wares (`scripts/outpost/town/town_wares.gd`, `town_dressing.gd`)

- `TownWares`: about 70 small props and the market stalls (`stall_wares` sets
  the main pieces, `stall_stock` fills the rest). `TownDressing.dress()` fits
  out each kind of building, `upstairs()` and `_inn_rooms()` the upper floors.
- `TownMesh.commit(..., goods_range)`: plain-coloured goods (`TownMats.GOODS`)
  become one surface with vertex colours; with a range they and `SMALL` go into
  "<name>Goods", without shadows and not drawn past it (45 m for buildings).
  New plain wares: add the colour to `SURFACES` and the key to `GOODS`.
- Rugs: `art/shaders/rug.gdshader`, colours in `TownMats.RUGS`. Four fields (guls, lozenges, medallions, trellis) picked by the size; repeats are fitted
  to whole numbers and drawn as smooth distances, never in square steps (Noah, Dec 30). Pictures: `tests/rug_shots.gd` (Vulkan, 15 s).
- A stall whose spot is taken moves to the nearest free one on the street.
- Counter goods on stalls are drawn `STALL_DISPLAY` (1.3x) larger than life
  about their own foot (`_zoom`), so they read from the street; shelf and wall
  goods stay real size. The blade stall shows its swords and axes on a slanted
  display board. Dec 20: all 20 building kinds re-rendered with
  `interior_shots.gd`, nothing floating or clipping seen.
- Look: `tests/interior_shots.gd -- home,inn,stalls` (no town build, 20 s;
  prints surfaces and triangles per building). Homes under 10.5 m wide have no
  walkable upstairs.

## Characters and armour, second design (Dec 19)

Slim, long-legged bodies and tailored court armour. 22 outfits: one starter
outfit per class (`garb_<class>`) and the 17 armour sets.

- Nothing is built at run time. `tools/sculpt/` makes the meshes in Python
  (numpy, scipy, Pillow) and Godot bakes them, with LODs, into
  `models/people/<outfit>_<slot>_<sex>.res`. One slot is one surface.
  - `human.py` the bodies and heads, `tailor.py` surfaces that follow the body,
    `garments.py` coats, collars, pauldrons, boots, hair and so on,
    `armory.py` the 22 outfits (about 15 lines each: edit here),
    `patterns.py` the ten surface patterns.
  - `bash tools/sculpt/bake_people.sh [body|patterns|<outfit> ...] --sex=male`
    (seconds for one outfit; bake both sexes after a change).
- `CharacterLook` still poses pivots; `PeopleSkeleton` copies them onto a
  Skeleton3D after everything else has run, and body, clothes and armour are
  skinned to it. Head pieces hang on the head pivot. A slot shows the class's
  own clothes unless armour covers it (`set_covered`, called by `Equipment`).
- The body mesh has no legs or hands under the clothes: a new outfit must cover
  them. Under the clothes the trunk is drawn in by 5.5 mm.
- `finery.gdshader` is the one material for clothes and armour. Colour, trim,
  pattern and kind (metal, cloth, leather, satin, hair, gem, bone) are stored in
  the vertices.
- `cloak_builder.gd` only makes the cloak sheet and its particles now; collars
  and pauldrons belong to the outfits.
- Icons: all 85 armour icons are new (`tests/items_icons.gd -- only=<ids>`, then
  `--import`). The eight newer sets no longer borrow icons.
- Cost, 1920x1080, off-screen, old and new one after the other
  (`tests/people_perf.gd`), median whole frame: 18 people in armour near
  4.9 ms before, 2.7 after; at 45 m 3.9 before, 1.8 after; one person near
  1.0 both. Draw calls for 18: 4175 before, 795 after. Near triangles went up
  (3.0 to 3.9 million with shadows), so GPU time near is 0.2 ms higher.
- Look: `bash tests/people_shots.sh voidweave:shadow:female garb:life:male
  --views=three,back,bust [--run]` (muted, off-screen; `OUT=` sets the folder).
- `tests/weapons_test.gd` measures the torso from the baked body and takes
  `--part=1/7`. Known, same in the old code: the first weapon of a run fails
  "drawn beyond the wall" and "in the right hand bone"; `menus_shots.gd` fails
  two skill point checks; `character_select_shot.gd` stops after the select
  screen because it looks for the player before loading is over (not compared
  with the old code).

## Hand-carved stone, cliff wall and pottery (Dec 19)

- **Walls**: every masonry key (town, beyond, secrets) reads 139 carved stones
  from `art/textures/stone/` (`python tools/sculpt/stonework.py`, then
  `--import`; keep `fix_alpha_border` off in the .import files, alpha is data).
  `TownMats.carve()` hands the sheets out; `ancient_drum` keeps the drawn pattern.
- **Real blocks**: `scripts/outpost/town/stones.gd`. `tm.hewn(...)` takes the
  same arguments as `tm.box(...)` and lays uneven blocks (a pier of courses when
  big; `crumble` leaves the top ragged). Use it for any box made of stone.
  `Stones.corner()` ties house and chimney corners. Material: the wall's key
  plus `_cut` (pattern 12, one dressed face per block).
- **Cliff edge**: `scripts/outpost/town/cliff_wall.gd`: drystone wall (two
  faces, through stones, copes on edge, fallen places every 15 to 34 m), the
  Lookout's parapet with one broken place, the arrival steps, cairns. Gaps are
  in `RUNS`; collision is a plain 1.4 m box per run, so fallen places are still
  safe. MultiMeshes per 24 m with three levels of detail (`NEAR`, `MID`,
  `FAR`); nodes with meta `town_mat` get their shared material back when the
  town comes from the cache. Loose stone kinds: `Stones.KINDS`.
- **Clay pots** (`scripts/outpost/town/pottery.gd`, `art/shaders/pottery.gdshader`): a seed makes
  the pot. `tm.pot("jar", at, seed, 1.0, {"moss": 0.4})` is one; `Pottery.group(tm, at, out, rng, 4,
  old)` is a huddle by a wall. Options: size, broken, plant, lying, lid, moss, ware, collide.
  - New shape: one line in `SHAPES` (radius, height points from the foot up).
  - New motif: draw a strip in `tools/sculpt/pottery_motifs.py` (red = figure, green = second
    colour), run it, add its name to `MOTIFS` in the same order, then to a ware's `likes`.
    16 strips fill the sheet: more means a taller sheet and the `16.0` in the shader.
  - New tradition (clay, paints, glazes): one line in `WARES`.
  - Look at a shelf of 30 in seconds: `tests/pottery_shots.gd` (`--out=<dir> --seed=7`).
  - One mesh near (24 m) and one far (85 m) per 16 m square. With many pots call
    `await tm.pottery.flush(parent, name)` before `tm.commit`, so loading stays sliced.
  - Placed: cliff wall, Lookout, arrival, every door (`TownFurniture.pot_plant`), stalls, the
    fountain, house yards, ruins. The small shelf jars indoors are still `TownWares.jar`.

## Windows seen from the room (Jan 2, thread "Fix the windows in town houses")
- The sill reaches 0.29 m into the room, curtains hang at 0.19: every kind (`RoomArt._draw_curtains`) ends a finger above it, short ones hang between the casings. Nothing may hang past the sill.
- `UpperRooms._ledge` (behind the stairwell of jettied houses) is as high as the sills and is the sill of the windows over it; `Fittings.windows(b, shelf)` draws only what is left of a sill beside it. Goods stand between the windows.
- Beds stand beside windows, or `SILL` out from the wall (`o.under` asks for that). A partition that meets an outer wall goes into `TownBuilding.wall_ends`: no curtain on that side.
- Pictures of every window: `tests/window_shots.gd` (names, `--most`, `--out`; all houses 2 minutes). After moving furniture upstairs: `tests/stairs_walk_test.gd` and `tests/householders_test.gd`.

## Running on foot (Jan 1, thread "Make running look natural")
- `scripts/characters/anim/run_gait.gd`: a running leg by where it is in its stride. On the ground the foot follows the floor (two-bone reach), in the swing hip and knee go through `KEYS`; `arm()` has the arms, `drop()` the hips. `CharacterLook._process` blends it over the walk from 2.4 m/s on (`runs`), jog to sprint over 4 to 8.5 m/s (`hard`). Same for townspeople and the player.
- Hands close loosely while running (`PoseDriver._close_fingers`); a drawn weapon's arm swings little and low. Steps are heard at `RunGait.TOUCH` (`footsteps.gd`, `DOWN_RUN`, must be the same).
- Pictures of a stride: `tests/run_shots.gd` (pace, view, clothes, weapon); numbers: `tests/walk_metrics.gd` (sprint head bob under 3.5 cm, Noah wants it smooth).

## Your mount in the outpost (Jan 2)

- Optional. `town_whistle.gd` (TownWhistle, added by GameMenu) hears `call_mount`; only then a `TownMount` exists, so the town costs nothing more without one. The model is read in the background at load.
- `town_mount.gd` (TownMount extends Mount, node name "Mount"): tap calls or strokes, hold (0.45 s) sends it home, also from the saddle. `mount_leaving.gd` is an arrival run backwards: it trots off to where you can't see it and is freed. Left 45 m behind it goes too.
- In town no flying, climbing or high jumps, 16 m/s at most, and not over the cliff (the rider gets KEEP_BACK in their mask).
- Doors: a TownDoor it heads into slows it down and you hop off 1.9 m before its nose is there. Low roofs: the rider has a second shape ("RiderHead"); what holds up only that gets you down. `_mind_nose` keeps its head out of walls, except inside an open gate.
- People: `_mind_folk` asks them aside (`Adventurer.make_way`), brakes for those still there and leans round those who can't.
- While you ride, OutpostHosts offers nothing: E gets you down. RingDuel takes you out of the saddle and the mount away.
- Test: `tests/town_mount_test.gd` (`--id=`, `--part=streets --roads=`, `--part=edges`, `--part=shots`), 30 to 100 s a part, two at a time.

## Mounts and the ground under them
- `scripts/mounts/mount_ground.gd` (one per Mount): rays under the four resting feet give a plane, the whole rig is laid along it (`Mount._follow_rider`, riderless `_on_its_own`), less so sideways. While it moves, four more rays look where each foot is in its stride; `MountRig.stand_on` hands every leg how far its ground is off the plane, and MountGait, MountSprawl and MobMotion add that to the foot's goal. Standing still for 40 frames, it looks only every 30th.
- The rider leans into the hill (`RiderMotion.step(..., ground)`): folded forward uphill, back downhill.
- The player on foot too (Jan 1; since Jan 2 with a little control, `AIR_CONTROL`): same `_in_a_leap`. The jump itself sets the speed asked for at once (`springs`), a direction pressed within 0.15 s still counts in full, a dodge in the air goes the way they fly (`leap_way`), a swing doesn't end the leap, a dodge or blow over an edge carries on at most at a walk, and any outside change of `velocity` ends it. Tests: `jump_forgiven_test.gd`, `climb_course_test.gd --only=walk|run` (its bot now jumps with keys only: no braking in the air).
- No steering in the air: `Adventurer._in_a_leap` keeps the speed and direction of take-off until a mount lands; from a stand the first direction asked for counts, at half speed; wedged for 0.35 s it can be steered out. Flying (gravity_scale 0), swimming and climbing are not touched.
- In the saddle `floor_snap_length` is 0.45: without it a downhill gallop left the ground at every step.
- Test: `tests/mount_ground_test.gd` (`--id=`, `--land=flat,up,down,across,steep,bumps`; all 14 take about 7 minutes in a row, so split them by id). Pictures: `tests/ride_shots.gd --slope=24 --way=0|90|180`.
- A flat test plain (WorldBoundaryShape3D) ends about 1300 m out under Jolt: long gallops fall off it.
- Jan 1: each leg now asks for its own ground (`under(i, place)`: one ray along the animal's up, exactly where the foot is in its stride), instead of the four stride rays above. The plane looks AHEAD 0.085 s, and the body soaks up kinks (GIVE). On hills the mount goes lower on bent legs (LOW), and downhill the croup sinks. Under 0.12 s off the floor without upward speed doesn't count as a leap, so steering stays on rough ground.
- The real lands: `tests/ride_land.gd` (headless numbers with `--rides --id --seed`; pictures with `--out --at=name:id:x:z:yaw[:pace[:hour[:view]]]`, about 2 minutes each under lavapipe).
- `plant_move` pushes softly near a mover's middle: before, a leaf with corners on both sides was torn into a big flat shard.

## Riding: the body and the clothes (Dec 31, thread "Make riding and clothes move naturally")

Noah: the rider must bounce with the mount; clothes in the saddle must not stretch, must stay their own size, must not go into the mount, must
react to the trot and the wind.
- The body: `scripts/mounts/rider_motion.gd` (RiderMotion). Mount moves its rig first and the rider in the same picture (`_follow_rider`), so nothing
  lags. Rising trot, two-point seat at a gallop, a spring for bumps and landings, feet held at the stirrups by the knees. It reads `MountRig.seat_now()`,
  `_phase` and `pace`. A friend's mount (FriendMount) is a Mount, so the second player has all of it.
- The clothes: `scripts/characters/anim/ride_cloth.gd` (RideCloth), made by ClothDriver from sitting down until well out of the saddle. One net for the skirt
  (16 x 6), one for the cape (9 x 8), stepped 60 times a second on a worker thread; the main thread only passes numbers, 0.2 to 0.3 ms a rider in the cloud. Up to 8 riders.
  cloth_flow.gdshaderinc draws every garment through its net (`ride_surface`), adds folds where it is pushed together, and `ride_clear` keeps it out of the mount.
- Measured things: `models/mounts/backs.res` (every mount's back with its saddle, as rings) and `models/people/cuts.res` (how long and wide every garment is), both
  by `tools/bake_riding.gd`. **Run it again after a new or re-sculpted mount (`-- backs`, 15 s) or a new or re-cut outfit (`-- cuts`, some minutes)**; without its numbers a mount or a
  garment simply keeps the cloth of somebody on foot.
- In front: a gown (wide hem in front) reaches over the thighs; a coat that is cut open there (`open` in cuts.res, column 8 empty) has its two edges untied and falls to
  both sides, and streams back above 5 to 10 m/s. In the saddle the walking rule "cloth lies along a raised leg" is off for skirts (`seated` in the shader): a level thigh
  took the cloth at the belt out to the knee, which looked like stiff boards with torn holes.
- Behind: tails fall behind the seat onto the rump, `_lift` swells the skirt when the hips come down and lets it hang when they go up, `_pin` holds the top ring. Rocks close
  behind a saddle (Cragback, `_stop`) are a wall: the coat slides down before them (`room`). `tools/bake_riding.gd` `_behind` leaves that gap open.
- At speed (`fast`, air above 5.5 to 9 m/s) nothing but the cloth holds a skirt's shape: `swell` runs down it, less weight, less spreading. Take stills of the Cragback 7 pictures apart; at 9 every
  picture catches the same moment of its stride. Blind critics gave 7.3 to 7.6 four times running; what they still name: coats change shape too little at a gallop, a cloak's fold at the hip.
- Feet: `stirrup` in backs.res is where the tread is; `RiderMotion.foothold` and `PoseDriver._stirrup_layer` keep the feet there and the knees outside the animal. Tideray has none.
- `saddled()` in finery_sway.gdshaderinc turns the edge light down on cloth over a mount; flat cloth seen from the side lit up white at the waist.
- **Names in cloth_flow.gdshaderinc must not match any uniform of the cloak shaders** (`rows`, `deep` did: leaf cloak white, water cloak refused, only on the real renderer). After touching it:
  `godot --headless --script res://tests/shader_compile_test.gd -- characters/materials`.
- Lily's own skirt (lily_skirt.gd) uses the same backs (`_ridden`).
- Mount bodies of kind "beast" used to be driven twice a frame (`set_process(false)` in setup() is undone when a node gets ready); they now run at half that pace, as meant.
- Test: `tests/ride_cloth_test.gd` (headless, `--id=` some mounts). Pictures: `tests/ride_shots.gd`; `--wear=bare:metal:female` shows Lily's skirt. Take pictures only through
  `frame_post_draw`: after `process_frame` + `force_draw` the mount is drawn a step behind its rider and everything looks torn.
- Jan 1: at a gallop cloaks stream with swells running down them and coat tails fly (`fast`, `stream`, `tail` in ride_cloth.gd). At a trot a cloak feels only 0.6 of the mount's push (`_cape_pull`), or it jumps at every bump; the vertical speed on a hill counts a quarter as wind. backs.res holds a second, bridged back (`_drape` in tools/bake_riding.gd) that cloth lies on, so it doesn't catch at bedrolls. Critics, pictures in project files riding/critic11 to 13: 6.5, 7, 7.2 (stricter panels than the 7.6 before). Two more rounds later that day: 7 and 6.5, with notes that contradict each other; still pictures have no more to say, judge it in play.
- `RiderMotion.heave` is the stride for loose cloth: skirts and coats rise with each bound. `quiet` keeps riders stiller and lower on quick-footed mounts.
- `scripts/mounts/hoof_shade.gd`: a decal under each pressing foot, placed after the legs have moved (priority 60).

## What clothes are made of (Dec 30)

Noah: "the clothes are pretty untextured aside from the helmet". Plain cloth and leather were one flat colour.
- `tools/sculpt/fabrics.py` draws seven seamless tiles (wool twill, linen, leather grain, plate, hanging folds, worn cloth, worn
  leather): slope, height, tone. `bake_fabrics.gd` packs them as `models/people/fabrics.res` (BPTC, 2.3 MB). Commands: top of the .py.
- `finery.gdshader` picks by what the mesh already says: kind (cloth, leather, satin, metal) and whether it hangs (UV2.y >= 16).
  Pale, uncoloured cloth is linen, the rest wool. No mesh was rebaked, nothing new needs marking for new outfits.
- Also there: braided trim and a row of stitches inside it, laid along the edge; dusty hems on hanging cloth; soft shading round folds.
  Tones average 0.5, so from afar every coat keeps its own colour. Rim light goes by the shape, not the weave (`v_edge`).
- `made` = 0 switches it all off: Lily's own dress (`CharacterMaterials.finery_plain`).
- Two more texture reads per point of cloth; not timed on a real graphics card.

## Flowing clothes (Dec 19)

Coats, robes, skirts, tabards, cloaks, capes, tassels and hair swing, ripple,
lie over the legs and stay out of the body, the ground and back weapons.

- `scripts/characters/anim/cloth_driver.gd` (one per CharacterLook, priority 68):
  two springs (the hem lags the upper cloth) pulled by the hips' own motion,
  gravity and `PlantMotion.wind`. Tune `DRAG`, `WIND`, `LEAN_*`, `HEM_*`, `MOST`.
  It hands each garment its numbers as instance uniforms in the garment's space.
- `cloth_flow.gdshaderinc` does the bending, for the colour, outline and shadow
  passes alike: swing, waves, cloth laid along a leg that has moved out past
  its slack, then pushed clear of hips, thighs and shins (`cloth_clear`), draped
  over a mount when riding, under a weapon on the back, flat on the floor.
- Baked in the chest meshes by `tools/sculpt/tailor.py`: `CUSTOM1.r` = metres
  hanging free; `UV2.y` = pattern + 16 * (1 skirt, 2 cape). Skirts follow the
  hips only; the shader does the legs. A new skirt needs `bone=o.SK`.
  `bake_people.sh <set> --slot=chest` bakes just that piece.
- Cost: legs and ground only within 22 m, swinging within 45 m, still beyond;
  idle or far people update 60 times a second at most.
- Test: `tests/cloth_test.gd` repeats the shader on the processor and looks for
  limbs through cloth, 44 outfits x 16 motions (`--part=1/4`, `--who=`,
  `--motions=`, `-v`). Change it together with the shader include.
  Look: `OUT=<dir> bash tests/cloth_shots.sh run,roll,ride garb:shadow:female sunforged:metal:male`.
- Known: a sheathed sword on the hip still passes through a long coat.

## Heart Tree, well and seated props (Dec 19)

- **Heart Tree** (rebuilt Dec 22: the plaza's centrepiece, 33 m tall, crown about 40 m across):
  - Wood: `tools/sculpt/heart_tree.py`, then `bash tools/sculpt/bake_heart_tree.sh` (4-5 min). Six
    strands wind up round a hollow and each becomes one great limb (`LIMBS`: how far, how high), so
    nothing is stuck on. `ROOTS`, `HEART` (which way the hollow looks) and `boughs()` are there too.
    Writes `models/town/heart_tree.res` (trunk, roots), `heart_tree_limbs.res` (the rest, plus meta
    `pads` = leaf clouds and `hangs` = spots to hang things from), `_shape.res` (collision, low
    roots can be walked over) and `_map.res`, read by `cobbles.gdshader` to lift or drop paving stones.
  - What grows on it: `scripts/outpost/town/heart_crown.gd` (leaves, bell-flower strands, lanterns
    that hang clear of the leaves, the heart, petals, 2 lights). Leaves are the PlantMesh species
    `heart_leaf` and `heart_bloom` (`shine` = own light).
  - Glow: `heart_bark` (veins), `heart_core`, `heart_bells`, `heart_petal` shaders; all beat together
    through `include/heart_beat.gdshaderinc`. If `HEART` moves, change `HEART_AT` there. DayNight
    dims them by day through `emission_energy`.
  - Needs level paving 10.4 m round it; streets for people stay 10 m away (`CLEAR`).
  - Pictures: `tests/heart_tree_shots.gd` (`--alone` for true colours with Vulkan; OpenGL shows
    distant leaves far too pale). A town cache saved by a headless run has empty MultiMeshes:
    delete `user://cache` or use another XDG_DATA_HOME before taking pictures.
  - Cost against the old tree (OpenGL count, 3 views): draws +4-6 %, triangles +3-7 %. Not timed on a real card.
- **Well** (`TownProps.well`): it hung up to 1.6 m over the bank beside the
  Mossbottle because it took the plaza's height. Now on level paving at
  (-13.5, -86), on a footing that goes below the lowest ground under it.
- **Seated props**: `tests/props_seated_test.gd` (headless, 1-2 min) takes every
  outdoor town mesh apart, joins what touches, and lists what hangs, is buried or
  shows a gap on a slope. `-- --near=x,z` for one place. It found and we fixed: stall
  braids, garlic and hams hanging from nothing, watchtower braces, roofs and lanterns
  that touched no leg, Moonwell mushrooms, shards and pots on slopes, the colossus'
  broken knee, arch piers on a bank. The shrine's rune rings float
  on purpose (`SKIP`).
- **Stacked floors**: `stacked_floor_test` is at 0 (was 10). The one at (12, -30) was
  a joint between two courses inside an arch pier at the ground's height: never seen,
  and the test now skips joints with another course on top. The others were real:
  stall cloths 5 mm over the counter, the Moonwell's rim.
- `weapons_test --only=<one>`: the game was right (beyond the Wall every weapon is
  in the hand). The test looked before the first drawn frame.
- `tests/heart_tree_test.gd`: walks rings over the roots, walks at the trunk from 16
  sides, checks the streets.

## Processor time per frame (Dec 24, thread "Cut processor work per frame")
- Noah's PC, main 7368d704: 20-34 ms a frame, 11-17 of them scripts and physics. At 30 fps every physics tick runs twice a frame.
- **Areas**: an Area3D that looks at layer 1 is tested against every wall and floor inside it on every tick. The town's SafeZone
  covers the whole town: 1.9 ms a tick (cloud), now 0.14. Zones that wait for people call `Adventurer.watch_for_people(area)`;
  people are on layer `Adventurer.PERSON` too. If you set a person's `collision_layer` to 1 again, add PERSON.
- **Bodies**: a move_and_slide or test_move gets dearer with every StaticBody3D in the space, however far away. 947 strewn rocks
  (rim_strewn) made a step at the first gate cost 152 us instead of 26; joined by 800 m squares: 13. Many shapes in few
  bodies, all shapes in before the body enters the tree.
- DayNight sets the sky every 4th frame unless the clock runs or `gloom` changes; `DayNight.stamp` tells BeyondAtmosphere to tint
  it again. Whoever else changes the sky after DayNight must follow `stamp` too.
- Clock plate, ability bar and VitalBar only redraw or set their shader when something changed. The outpost had five SkillCasters
  and ability bars on top of each other; now one.
- Far secret places, gates past 260 m and unridden mounts out of the picture rest between looks.
- Measure: `tools/perf_cloud/profile.sh` (each function's time, engine and Jolt included). What is left is spread thin: people about
  5 ms of the town's frame in the cloud, nothing else over 0.3.
- Failed before this too: mount_test (gallop, stable, flying), hud_agree_test and zone_name_test (the minimap's rim).

## Framerate, Dec 22 (PR 112 vs main)
- Beyond got slower after PR 112: 270-450 ms hitches when hidden places build after the curtain lifts (loading thread slicing them), about twice the lights and props (land thread). Town about the same.
- PR 190: loot chests check for players every 0.25 s instead of every frame; their glow is hidden until opened.
- PR 208: beyond sun shadows end at 300 m (was 450; that ring held ~300 shadow draws, 1.4M triangles). Splits 21/60/150/300 m. Raise it only with a reason; beyond.gd sets 300 too.
- PC graphics-card comparison ready, run only with Noah's yes: /mnt/project-files/perf/run_compare.sh (separate clone in %TEMP%\wall-perf, never the game folder or saves).

## Framerate pass (Dec 20, thread "Make the game run smoother")
- Noah's PC: RTX 3060 Ti driving a 3840x2160 screen at **30 Hz** (V-Sync caps the game at 30 fps until he sets 60 Hz in Windows).
- Fixed: VRM hair/skirt `SpringBoneSimulator3D` ran for all ~80 people every frame (~10 ms of the town's CPU frame). `VrmBody._spring_lod`: only within `SPRING_NEAR` (20 m) and on screen, fades over 0.35 s. Town CPU 14.4 -> 3.8 ms headless.
- Fixed: `CliffVista._sync_with_scene` did two `find_children` over the whole scene every second (~25 ms hitch). Now cached.
- New setting `render_cap` (Display > Render resolution cap, default 1080p): `GameSettings._apply_scale` lowers `scaling_3d_scale` so the 3D world is drawn at <= that many lines (FSR upscale), follows window resizes.
- `MeshMerge.merge_children(node)` (scripts/world/mesh_merge.gd): joins plain mesh children per pivot by material. Used by MountRig (built rigs) and Mob (non-boss rigs). Don't use on BossLook rigs (layers break off).
- VrmBody drops empty BoneAttachment3D tip nodes from imported VRMs.
- TownBuilding: shell -> `Mesh`, furnishing -> `MeshInside` (no sun shadow, `INSIDE_RANGE` 70 m).
- Probes: `tests/npc_cost.gd [-- --at=x,z]`, `tests/frame_split.gd`, `tests/perf_probe.gd` (all set `OS.low_processor_usage_mode_sleep_usec = 0`: headless otherwise sleeps ~6.9 ms a frame and every number floors there). GPU numbers only on Noah's PC: `tests/qa_shots.sh ... --cpu=1 --profile=1` (run it in a clone under %TEMP%, his working copy's class cache can be stale).
- Measured on his PC at 1080p before the draw-call work: town GPU ~10 ms, 5.6k draws / 19M tris (sun shadow ~3.3k draws), render-cpu ~6 ms.
- `qa_shots --fx=1` (Noah's PC, 1080p): SSAO 1.4 ms town / 2.6 ms beyond (now a setting `ao_quality`, default Low); glow 0.3, grass 0.3-0.5, lamps 0.2, sun shadows ~0, post ~0. After PR 18 town frame 15.8 ms (was 17.4), GPU ~10 ms is pixel work.
- Ideas not done: town building materials could share one shader with per-vertex material ids (30-40 surfaces per house); render thread model "Separate" (untested risk); sun shadow max distance/splits tuning in town.

## Spyglasses, and the far land up close (Dec 21)

- `scripts/outpost/spyglass.gd`: the brass spyglass. Places are markers put down by
  `TownDetails.spyglass_spot` (Lookout, stargazer's yard, cartographer's door); `people_outpost.gd` calls
  `Spyglass.register`, which stands one on each with the E prompt. Zoom 2.5 to 12 times (wheel, W/S, stick);
  E, Esc or dodge leaves. Don't name `Spyglass` in town scripts: it needs the autoloads and town_test stops compiling.
  `Spyglass.usable = false` switches them off. They were off Dec 22-23: a test stopped for good on Noah's PC as the lens opened. The
  lens needs new pipelines, and the town's reading then filled the lane they are made in ("The game must never wait for itself").
  It stays dark until the first pictures are drawn, then opens like an eye; turning has weight (`_lead`), sliding tubes blur and click.
  The lens is `art/shaders/spyglass_lens.gdshader`. Another one anywhere in town: one `spyglass_spot` line.
- `CliffVista.fine = false` (cliff_vista.gd) brings back the far scenery from before Dec 21 (old shaders kept in
  `scenes/vista/materials/plain/`, no VistaFront). Look at it with `vista_zoom_shots.gd -- --plain`.
- `scripts/vista/vista_front.gd`: finer land for the front 164 degrees (2.3 to 24 km), built by a worker after the vista
  and cached in `user://vista_front_v*.bin`. Bump `VERSION` after changing its shape or `CliffVista._sample`.
  The coarse land is cut away under it (`cut` in vista_terrain.gdshader).
- `CliffVista.set_lens(true)` while someone looks: 24k trees, the three things to spot (`vista_sights.gd`: beacon,
  wyrm, ship), more cloud steps, thinner haze. All off again afterwards, so the walking view doesn't pay for it.
- Clouds are thin ray-marched slabs. Their grain only moves with FSR 2, which averages it out; one frame looks speckled.
- Tests: `tests/spyglass_test.gd` (headless, ~25 s: walks up, looks, zooms, leaves). Pictures without the outpost:
  `tests/vista_zoom_shots.gd -- --out=DIR --views=name:bearing:pitch:fov` (`--sights=6.7`, `--spyglass`, `--avg=3`,
  `--hour=dusk`), about 25 s a view in the cloud at 640x360.
  Noah's PC, Dec 23 (3060 Ti, Vulkan, 4K, FSR 2 from half scale): 101 fps bare-eyed over the edge (old land 108, +2.6 ms GPU),
  90-105 through the lens, 78-80 at the two in town; the lens opens in 0.3 s (2.4 s on a first start).
- `tests/cliff_edge_shots.gd`: the same in the real outpost on a real card, with timings (`--only-time` for old commits).
  It starts a new save: run it with APPDATA set to a scratch folder. It opens a 4K window: Noah must say yes first.
- The two in town turn to the longest open view at the first look (`_open_way`) and leave out what is nearer than half the way
  to the first solid thing (`near` in `_place`), so grass at the lens never fills the picture.
- `vista_front` folds each square along its ridge (`_bump`) and evens heights a little (`_soften`): one fixed diagonal made saw teeth.
- Soft looks up close: `vista_front` reads its normals wide and its noise no finer than the mesh (else snow and turf come
  out as paper triangles); snow, turf and rock mix over a wide slope range plus photo grain in `vista_terrain`; the haze
  power (2.2, `vista_haze`) is what sets ridges apart; clouds bisect to their skin, so few steps don't show as stripes.

## Sharp far scenery (2026-12-21, thread "Make distant views sharp and detailed")
- Why it looked bad: the 1080p render cap was stretched to 4K with FSR 1 and no antialiasing at all, so far edges were
  stair steps and every dithered fade (trees between LODs) showed as dots. Setting `upscaler` (Display > Upscaling),
  default "Sharp (FSR 2)": temporal, rebuilds a 4K picture from several frames, also used at 100% scale as antialiasing.
  Needs Forward+; anything else falls back to FSR 1 / bilinear.
- Cost on Noah's 3060 Ti at 4K, beyond (his game was running, so only the ratios count): FSR 2 from 1080p about
  1.1-1.4x the old frame's GPU time, from 1440p about 1.6-1.8x. Hence the cap stays at 1080p. Worth re-timing with
  the game closed. During a fast camera turn edges still show a fine dotted fringe at the 1080p cap.
- Screen effects that differ per frame or read the pixel grid now go through a temporal filter: moving things need real
  motion vectors (node transforms and TIME are fine; plants driven by `plant_wind` are not covered, small sway only).
- BeyondTerrain: LOD step 8 dropped, ranges 450 / 1200 m (far ridges had flat 32 m facets).
- water_pbr: far swells bend and sink into gust patches, so lakes no longer look striped from a hill.
- `tests/far_view_shots.gd`: same far view per upscaler, `--pan` for ghosting, `--gpu=8` for timings taken in turns.
  FSR 2 does not get through on the cloud's software renderer (use `--modes=none:1` there); compare it on a real card.

## Secret places looks (2026-12-21, thread "Make secret places look special")
- Grotto hills (`SecretBuilder._knoll`): the heap of round "mound" blobs is gone. One height field over the chamber
  rises from under the ground to a lumpy crown, with a brow over the passage and a rock face at the mouth (open over
  the door). It uses the beyond terrain's own material (`SecretMats.land`, set in `Secrets._build_beyond`), so grass,
  dirt, rock on steep parts and snow come from terrain_pbr and the hill melts into the land. Vertex colour = how snowy
  the generator's ground is there (`_land_colour`). Underside in cave rock where the chamber could show it.
  Collision: one ConcavePolygonShape3D. `_kh(x, z)` = hill height, used by `_mound_dressing` / `_shrubs`.
  Rock outcrops, the face crags and the outer passage rocks use `nature_rock` (NatureMats.rock, photo-textured).
  Without the land material (outpost, tests) the hill falls back to the theme's mound key via TownMesh.
- Wardens' Sealed Vault facade (`_vault`): hewn "ancient" stone (Stones): pilasters, wedge-stone arch with the seven
  sockets on it, dark tympanum with the Wardens' eye, lintel, cornice and frieze panels, buttresses, fallen blocks,
  moss, hewn steps instead of the marble ramp. Theme "vault" stone is now `ancient_cut`.
- Relic Vault collector's bounty: selling a made-whole collection (chess set, Sundered Crown, First Wardens' lantern)
  to Custodian Aurel pays +50% once per collection (`LootCatalog.COLLECTOR_BOUNTY`, saved in
  `SaveGame.extra["collector_bounties"]`; `ShopCatalog.collector_bounty`). The vault buys those sets whatever their kind.
  Test: `tests/collector_bounty_test.gd` (headless; in the cloud Godot may not exit after quit(), use `timeout`).
- Renders: `tests/secrets_shots.gd -- --no-mobs --only=id1,id2` (new "front" view for grottos). Before-shots: project
  files `secrets-looks/`. secrets_test: 5818 checks, 0 failed.
- Not done: the grotto dolmen doorways are still themed masonry boxes (only `stone_warm` has a `_cut` key for hewn
  stone); interiors (pale crag walls) unchanged.

## Menus polish pass (2026-12-21)
- Rendered all 8 pages (`tests/menus_shots.gd`, now covers creatures + chronicle; `-- --plain` ~30 s, over the outpost ~12 min in the cloud).
- Inventory: Health / Stamina under Attributes read the player's real pools (were gear bonus only, so 0). Crit chance / block reduction show as % (were 0.08 / 0.3). Cost stats (stamina, mana) count lower as better in the green/red compare.
- Skills: the open tree has a tinted, accent-barred row; active skills wear corner brackets instead of a full square; hovered star glows; bottom row no longer runs into the key hints. The tree canvas takes pad / keyboard focus: d-pad or arrows walk between stars, A / Enter learns, left off the edge returns to the tree list. Tree-list focus survives its rebuild.
- Settings: `SettingsPanel.embedded` (set by the Settings tab) hides its own heading and Back button and wears UiTheme chips / ghost button, so it matches the other pages. Controls list adds L, U, 1-8. Voice volume slider has a label and %.
- Creatures: 4-column grid filling the width; known creatures are pad-focusable and select on focus; empty detail card explains the bestiary.
- Map: place names from signs with a line break show on one line ("The Ledge · tavern"); places and fast-travel buttons are pad-focusable.
- Tests: menus_shots ALL PASSED; menu_feel_test passes (its 20 ms timing checks flake under CPU load).

## Town detail pass (Dec 21, thread "Add detail to the outpost town")
Street-level survey (`tests/town_shots.gd`, new shot `duel_seats`) found the worst spots: blocky duel ring seats, red brick patches on plaster that read like blood stains, machine-even roof tiles, boxy stall counters and doorsteps.
- `town_surface.gdshader`: shingles (pattern 3) and slates (9) now have uneven widths (`sh_joint`), tiles hung high or skewed, cupping, cracked/slipped/missing tiles, ragged slate edges and flaking; moss cushions sit on the lower lips of roof tiles (scaled by `moss_amount`). Plaster (6): rising damp band with a salt tidemark at the foot (`v_local_y`), limewash layers, and fallen render now shows rubble stone in lime with a proud broken edge instead of red brick (`patch_amount` still drives it; Lily's keys have it off). Beyond castles share the shader, so their roofs and plaster changed too.
- Duel ring (`TownBuilder._duel_seats`): kerb of long hewn blocks, seats are curved tiers of `Stones.block` laid course on course with joints broken, weathered `timber` planks on top; one box collider per stretch. About 600 blocks (~65k tris, rows 3).
- Stall plinths on slopes get a worn front step and a few fallen stones; stall counters are upright boards of uneven widths with rails and a thick timber top with a rounded front edge (`TownProps.stall`).
- Every front and back door has a hewn doorstep (`TownBuilding._doorstep`, `flagstone_cut`, sometimes two stones and a pinning stone) instead of a flat box.
- Checks: `tests/town_test.gd` 40/40 buildings entered, first-night walk OK. Renders: `town_shots.gd -- duel,duel_seats,market_mid,inn_front`, `building_detail_shots.gd -- inn,inn_wall,roofs,cottage`.

## Combat bug sweep (Dec 21, `scripts/mobs/mob.gd`, `scripts/wall/wall_cavern.gd`)
- Sunscar Vulture and boss kiting were already fixed (Dec 18 entries above); `tests/combat_playtest.gd` confirms
  every weapon kills the Vulture and Gryphon, and bows chase bosses past their leash.
- Rimecoil reset to full health in about 1 fight in 4: after its burrow it surfaced on top of the player, and
  a CharacterBody standing on a turning body inherits its spin (moving-platform velocity), so it spiralled
  ~40 m away, passed its leash and healed. Mobs now ignore platforms (`platform_floor_layers = 0`,
  `PLATFORM_ON_LEAVE_DO_NOTHING`) and burrowers surface beside their target. 16 Rimecoil fights, no resets.
- Monster shots, slashes and dust crashed under GateWardens (a plain Node parent, so
  `get_parent_node_3d()` was null). `Mob._fx_root()` finds the nearest 3D ancestor instead.
- The cavern floor stood up as a 0.2 m, 65-degree lip at the Wall face, so walking straight into the fissure
  stopped dead. `WallCavern.floor_y` now starts 0.2 m under the outpost ground at the face (same height deeper
  in); `MESH_VERSION` 3 rebuilds the cached rock once.
- `tests/outpost_test.gd` now walks the one trail to the fissure, checks seals match GateLocks, lifts them,
  and walks the halls (`WallCavern.tunnels`, `door_rooms`) to doorways 0, 5, 10, 15: 4/4.
- Playtest flags left are balance, not bugs: staff vs big bosses often runs past 150 s (low staff dps).
- Staff balance (Dec 21, second PR): staves were mana-starved in boss fights (bolt 12 mana, 10/s regen ->
  ~0.8 casts/s, ~16 dps vs bow ~24). Base staff `mana_cost` 12 -> 10 (`ItemCatalog` weapon types), and
  `WeaponBalance` now weights sustained (mana-bound) damage more for staves and wands (burst share capped at
  0.6, was 0.85), so the paper rating matches the playtest. Playtest `--mobs`: 0 flags, staff ~18-20 dps on
  bosses, no more 150 s timeouts. `weapons_test --part=6/6` passes (wands rate ~10% lower on paper, same in play).

## Market stalls at street level (Dec 21, thread "Lower market stalls to eye level")
- The stalls stood on stone plinths up to 1.2 m tall, so counters were over the player's head. The plinths are gone:
  `TownBuilder._plan_stalls` picks every stall's place before the ground is shaped, and `_stamp_all` levels the ground
  under each at the height of the street in front (`TownGround.stamp_pad(..., yields)`: the houses' own ground wins).
  Furs, Gems, Bolts, Rope, Cloth and Shields moved to roomier spots.
- `_hits_footprint` now counts the stalls and the ground before their counters (`STALL_ROOM`), so ruins, trees and
  lamps stay clear. Lamps and bunting posts slide along the street past a stall (`_clear_roadside`).
- Pots stand past the crate or barrel instead of inside it. `CACHE_VERSION` 9: the town rebuilds once.
- Checks: ground under all 14 stalls level within 1 cm; `town_test` 40/40; `shops_test`; `props_seated_test` lists
  nothing in the market (3 left: two stream lips over the cliff, one terrace stone at (-241.6, -54.2)).

## Weather redrawn (Dec 22, thread "Make the weather effects look natural")
- Noah disliked the sandstorm: bright yellow bars, some right in front of the camera. `weather.gd` still decides what blows and how
  hard; the drawing moved to `scripts/polish/weather_fx.gd` + four shaders in `scenes/weather/`.
- Sandstorm = fine grains + 90 rolling dust sheets + two skins of sand running along the ground, all swept by the same gusts.
  Rain = thin drops + spray where they land. Snow, ash and glass had the same bars-near-the-camera flaw and use the drop shader too.
- Rules worth keeping: colour comes from the fog and sun each frame (`Weather._air_light`), never a fixed bright colour; everything
  fades out within a few metres of the camera; specks thinner than a pixel are drawn a pixel wide and fainter (no sparkle).
- The ground layers and splashes sit on a 64 m height map that follows you, sampled 4 rows a frame from `gen.height_at`,
  so castle floors above the land get no running sand or splashes.
- Pictures: `tests/weather_shots.gd` (real land and light, no plants, ~1 min). Take night and day in separate runs: the sky's
  light lags behind a jump in the clock and the fog comes out grey. Not yet timed on Noah's graphics card; in the cloud a storm
  frame costs the same as before.

## Market stalls and Players' Stand rebuilt (Dec 22, thread "Make market stalls rustic and detailed")
- Noah: "everything looks geometric, it should look rustic and worn", small details for each, the keeper's face clear,
  "especially the fabric". All 14 stalls are now `scripts/outpost/town/market_stall.gd` (`MarketStall`): `PLANS` gives each
  trade its width, roof (lean, ridge, hoop), cloth, weave, counter front, back wall and what hangs under the beam.
- Cloth: `Sheet` lays it over the poles with sag, folds and a cut hem; `art/shaders/market_cloth.gdshader` ("canvas" key)
  does weave, seams, patches, stains and frayed edges. Dye is in the vertex colour, distance to the edge in its alpha.
- `TownMesh.fine = 1.6` while building rounds small goods and turns plain cloth keys into canvas; `mottle_goods()` at the end.
- Face: goods keep 0.62 m clear either side of the middle, the hem is cut short there, and `light()` hangs one small lamp
  without shadows. Keepers stand `OutpostMerchants.STALL_STEP` behind the sign's anchor.
- Cost: a stall is 40-70k triangles in 14-24 surfaces, so it throws no shadow itself: `shade()` builds a plain stand-in
  (shadows only). The street is three meshes ("Market0..2"), small goods hidden past 65 m. Built on a worker (0.4 s each, once).
- The Players' Stand is `players_stage.gd`, built and cached with the town; `players_stand.gd` only adds words, light and "E".
  It has ground of its own now (`_claim_footprints`), so stalls, lamps and ruins keep off it. Terrace walls stop at a stall.
- The "Closed" board used to be mirror-written (a yaw for people faces -Z); on stalls it hangs from the counter's edge.
- Look: `tests/stall_shots.gd -- rations,stand --hour=13,18.6,22 --view=front,face,shop,...` (no town, 15 s).
- Cloth & Dyes is kept by **Mirelle**, a dyer (ShopCatalog `stall_cloth`: cloth gear, buys armour). A shop entry can now set
  `sex`, `class`, `features`, `wear` and its own `woken` lines. Merchants used to speak with the opposite sex's voice;
  `ShopCatalog.keeper_sex` now decides body and voice, and the lines they say when rung for at night are recorded
  (`tools/voices/dump_lines.gd`, then `render.py`; `tests/voice_test.gd` checks both). The shield seller is now called Jessamy,
  because Rook is also the deserter in Kes's parcel quest. Folded cloth and bolts (`TownWares.folded_cloth`, `cloth_roll`)
  were remade: they looked like stacked discs and hid the keeper.

## What magic is made of (Dec 22, thread "Check every character, creature and item")

- `scripts/skills/spell_art.gd` (SpellArt) draws every spell, shot, boss hazard and death effect. The colour a caller passes picks the
  school (`SpellArt.school`), the school picks the stuff: flames, water, leaves and thorns, torn shadow, steel, plain light. Callers
  keep using `SkillFx`, `CombatFX`, `MobFx`; those only arrange SpellArt's parts (puffs, ground, ribbon, trail, wall, skin, ghost).
- Shaders: `art/shaders/fx_*.gdshader`, shared part `include/fx_common.gdshaderinc`. They are unshaded with premultiplied alpha, so one
  drawing glows and darkens; keep `fog_disabled` (fog showed the empty corners of every quad). The AgX look washes out bright colours:
  stay near 1.0, never "energy 4".
- No opaque ball or flash may hide the enemy. Look at a change with `tests/fx_strips.gd` (every effect as a filmstrip, `--far`, `--night`)
  and in the real land with `tests/look.gd --mobs=moss_boar --meet=12 --fx=fire,water,life,void,metal`.
- One-shot CPUParticles3D: set `emitting = false`, add, place, then `emitting = true`. Otherwise the first puffs start at the origin.
- A tree drawn on its own (`PlantMesh.lod`) needs a MultiMesh with instance colours and a PlantField somewhere in the scene, or only its
  far shape shows.
- Night: `SpellArt.cast_light` gives one short light per cast (no shadows, at most 4 alive). Attack warnings: `MobTelegraphs.light_up` puts a
  glowing line with a dark rim on a ground decal, so it reads on snow, sand, ash and at night; use it for any new "get out" mark.
- A Decal paints everything inside its box, also beams, packs and see-through cards standing in it. Give such things their own layer and
  leave it out of the decal's `cull_mask` (LootBag.OWN_LAYER), or use `normal_fade`.
- Character select (`select_stage.gd`) has a linear tone curve: a light sum over about 1 burns skin white. Look at Lily and Argent after a change.
- `mob_test.gd` plays in real time unless started with `--fixed-fps 60`.
- Where a hand, a blade or anything on a bone really is: read it in `RenderingServer.frame_pre_draw` (see WeaponTrail). In `_process`, and even
  in `skeleton_updated`, bones still hold the raw animation without the combat pose, up to 1.7 m off.
- Duel ground: `CombatFX.duel_ring` / `duel_ring_end`. HUD layers in the group `DialogueBox.HUD_GROUP` hide while someone speaks.
- `tests/shops_shots.gd -- --plain` pictures the trade screens without building the town; `tests/fx_strips.gd --only=duel,swing,swing_heavy`.
- People with a story keep one face everywhere: `PeopleRoster.LOOKS` (hair, beard, skin); a shopkeeper who is on the roster also gets the roster's sex,
  so body and voice agree. Pictures of all 58: `tests/folk_shots.gd -- --out=<dir> --group=regulars|story|suitors|customers|keepers [--throat]`.
- Women's gown (`folk_gown`) has no man's cut: `Wardrobe.plain` gives a man the coat. `tools/sculpt/bake_people.sh` also runs on Linux now.
- Skill signs: `scripts/skills/skill_glyph.gd`. SIGNS gives each skill a picture, never the same one twice in a tree; `tests/skills_test.gd`
  fails if a new skill has none. All on one sheet: `tests/glyph_shots.gd`.

### Men's clothes, shields, and what this check leaves open (Dec 22)
- **Helmets and foreheads, Dec 30 (Noah: head and helmet "nowhere near similar", foreheads too big). What the next lines say about tucks and room is older.**
  Head pieces of armour are now cut for the VRoid heads: `Cut.worn` (tools/sculpt/tailor.py) carries heights drawn for the sculpted face to where
  the worn face has eyes and brows, `_round_skull` widens the surface to the worn skull. Both live in one box, `CharacterLook.SCULPT_HEAD`, which
  `ArmorBuilder.helm_fit` stretches over the head, so a new head model only needs `Cut.FACE` checked. Wide hats (`HATS`) keep the old cut and `HAT_ROOM`.
  Rebuild: `bash tools/sculpt/bake_people.sh <set> --slot=head`, then `bake_far_people.gd` and `tests/items_icons.gd`.
  The wearer's own hair shows in open helms (`ArmorBuilder.OPEN_FACED`) and under crowns (`CROWNS`, with the band's height): `press_in` in
  vrm_bald.gdshaderinc draws it in to the same skull shape. Tidescale and sunforged lost their built-in wigs for it.
  Hairlines of the seven grown men's cuts start at `FRONT` in men_hair.gd (8, was 18); the parted ponytail was lowered with `tools/lower_parting.py`;
  a man of 52 to 74 is bald 1 time in 8. Look: `tests/head_shots.gd` (every haircut, or `--sets=all`; ~1 min).
- Helmets: look at them with `tests/helm_shots.gd` (all sets, four sides, any hairstyle, both sexes). Under a helm the scalp, the skull and the
  skin behind the jaw are drawn in (`VrmBody.hatted`: SCALP_TUCK, SKULL_UNDER, JAW_TUCK); helm width is `ArmorBuilder.HELM_ROOM`. A helm that is
  wrapped only up to v .985 has a hole on top: end it with `o.close(...)` in `armory.py`.
- All clothes are cut from `Human(sex)._torso()` in `tools/sculpt/human.py`. A man's torso is straight from ribs to hips with a flat chest.
  After a change there, rebuild the pieces: `python3 tools/sculpt/people.py out.bin <names> --sex=male --slot=chest`, then
  `godot --headless --path . --script res://tools/sculpt/bake_people.gd -- out.bin`. Never rebuild `garb_apothecary` (Lily).
- Shields: `Equipment._face_shield` stands the shield upright, face to the enemy, while blocking.
- Small polish left (none of it plainly wrong): belts on the pale blue, gold and silver plate end square and a little wider than the
  waist; the white robe and gold plate still look slightly rounded on the chest, from their shading; the hand sits at the top edge of a
  shield, above the grip; one stiff loose strand on the "Tied back" hair (`hair_men_tail`); the slag golem's shoulders are two clean-cut
  boxes; small dark slits at the shoulders of the outrider and listener sets; Dunstan has a woman's body
  and voice under a man's name.
- Bows: `BowString` (`scripts/items/weapons/bow_string.gd`) draws the string to the drawing hand and nocks an arrow. In `ranged.gd`, anything
  that lies on the string must be modelled under a `#line` key (such as `"leather_dark#line"`), so that it is hidden while the string moves; then
  rerun `tests/weapons_bake.gd`. Arrows in flight: `Projectile.arrow_model`.
- People who fight with a plain kind of weapon (`WeaponData.make("sword")`) show a real one through `Equipment.carry` (list: `CARRIED`). It
  is only for show: their combat numbers don't change.
- Swimming: `CharacterLook._pose_swim`. Pictures: `tests/swim_shots.gd`.
- The dead lie on the ground they fell on: `GroundRest` (`scripts/combat/ground_rest.gd`) fits a plane under the body, tilts it, lets it slide on
  steep ground and stop at obstacles; made by `Mob._die` and `Combatant._on_died`, and `LootBag.follow` keeps the loot and ring with it. Checks:
  `tests/rest_test.gd` (every monster, 0-50 degrees), pictures on real slopes: `tests/rest_shots.gd`. Left: the Rootwarden dies propped on its long arms.
- People at a distance (Dec 22): `VrmBody._parse` gives every .vrm levels of detail while it loads, `_mark_suit` keeps them (`_lods_of`); past `INK_FAR` the
  thin ink goes, past `FACE_FAR` a four-surface face without shapes takes over, and one skin surface (`FaceShade`) throws the face's shadow. A townsperson at
  20 m went from 135,000-265,000 triangles (shadows counted) to 43,000-83,000, at 50 m from 114,000-248,000 to 16,000-31,000. After running men_hair.gd run
  `tools/sculpt/people_lods.gd`. Weights of everything: `tests/cost_list.gd`; near-to-far pictures and counts: `tests/people_far_shots.gd`.
- Clothes on a mount: see "Riding: the body and the clothes".
- People and monsters far off, scripts (Dec 22): `VrmBody._dress_for` takes off faded ink lines, hair jewels and needless shadows in STAGES (metres at fov 70);
  idle townspeople's Combatant looks ten times a second; Equipment and Combatant poses follow `CharacterLook.anim_frame`; idle monsters past 60 m take 3 to 5
  ticks in one (`Mob._far_steps`) and unseen ones move every 4th frame. Outpost scripts in tests/perf_breakdown.gd: 5.3 ms before, 2.8 ms after (cloud machine).
- **Monsters after you were the dearest thing beyond** (`tests/mob_chase_cost.gd`): `Mob._valid_target` went through Combat's whole method list each time it was asked, several times a tick for everything in CHASE. `_has_static` now remembers. Forty of them: 44 ms a tick became 2. Don't call `get_script_method_list` or `get_property_list` in anything that runs per tick. A monster is also built in pieces before it enters the scene (`Mob.build_next`, one a frame by `MobSpawner`; `_ready` does whatever is left).
- **People out of the picture rest** (`CharacterLook.rest`, `could_be_seen`; `tests/crowd_rest_test.gd`): further than 30 m from the camera and outside the picture (with a wide margin), a calm person's body, clothes, hair, face and gear stop working altogether and their legs move every 4th to 6th tick. The look checks five ticks apart whether to wake. Fighters, riders, swimmers and the dead never rest. In the picture, people who stand still are posed every 2nd frame from 9 m on and every 3rd past 20 m, walkers every 2nd from 15 m. `Health` only runs while there is something to heal (monsters too). `tests/crowd_cost.gd` measures the outpost's crowd (`--kinds`, `--gather`); switch scripts off to compare, not `process_mode`: taking bodies out of physics costs more than they do. Cloud, on a street: 3.0 ms a frame became 1.2.
- **Rivals beyond the Wall appear without a stop** (`tests/rival_cost.gd`; `-- --steps` shows the parts): right after the last one `RivalSpawner._get_ready` decides who comes next, reads their clothes, hair, armour and weapon on a worker thread, cuts the cloak there too (`CloakBuilder.warm`), then puts the person together out of sight, one piece a frame (`Adventurer.built_in_steps`, `CharacterLook.build_in_steps`), switched off and in no group. `spawn_one` only places them. Anybody else who has to appear during play can use the same two. In the cloud the longest frame went from 13-34 ms to 2-16, mostly about 5.
- **No stops when something first appears** (`tests/hitch_list.gd`: longest frame when monsters, weapons, people and spells show up, first and second time):
  - `MobSpawner.let_in(mob, ready, to)` is the way to put monsters into the land beyond: they come in one each frame and their models are read on another thread first. Until then a mob is NOT in the tree: check `is_inside_tree()` before its position; tests wait for `all_in()`. 20 castle guards: 93 -> 21 ms.
  - `WeaponBuilder.has_design` no longer loads a whole family's modelling script when the baked model is there (up to 689 ms for the first weapon of a kind -> about 20).
  - `SpellArt.warm()` models spell shapes and shows every spell and loot shader once on arrival; a new spell shape or shader goes in its lists.
  - `ProjectSettings.get_global_class_list()` builds the whole class list on every call: keep the answer.
- **How tall people are** is `CharacterLook.tall` (set by `VrmBody.vary` from build, age and the chosen height). `_follow_smoothly` used to drop it, so the choice only showed in menus. `PoseDriver` measures bones times `_tall()`; anything new that turns a bone in world space must put that size back (`.scaled(Vector3.ONE * _tall())`). `pose_sheet.gd -- --height=1.05 --sex=male` shows it. Long legs go out in front on the date bench (`ScenePlayer.shins`). Low doors: `DoorKeeper` asks tall people to bend (`CharacterLook.duck_under`, `TownDoor.headroom`). `tests/door_heads.gd` measures every doorway against the tallest man (2.17 m with his hair).
- Movement polish left: no hand gestures while talking; no climbing movement; the limbs of a bow don't bend; the stiff strand is on "Mane" too.
- Not checked: swimming in a long robe or a real lake; the cliff climb; the vault and hoard chests in place (none stands beyond the Wall).
  On a busy cloud machine `mount_test` ("galloping...") fails without these changes too.
  Sounds were measured, not listened to. Cost on a real graphics card is not measured.

## The menu's figure and the darkest skin (Dec 22)
- `PlayerChoice.dress(look)` is the one way to make a body the player's own; use it for anything that shows the player. Saves from
  before Dec 21 hold no looks (`features = {}`): they were drawn from the holder node's name, so world and menu showed two people.
- `VrmBody.DEEPEST_SKIN` / `limit_skin()`: nobody (players, townsfolk) is drawn darker than this deep tan (Noah). Lists and saves
  keep their darker values; change the one constant to undo. Character select offers only tones that differ after the limit.
- The inventory's figure is drawn at screen pixels (`InventoryTab._fit_preview`; the menu is laid out small and scaled up, so 4K showed
  a 176 px picture), only while the page is in sight, and in the town's midday light so skin and cloth match the world.
- OPEN: `CharacterLook._follow_smoothly` replaces the whole transform, so chosen height and men's `size` 1.07 are lost on everyone
  under a CharacterBody3D. Keeping the scale would resize the whole town: check seats, beds and doors with it.
- Test and pictures: tests/menu_figure_shots.gd (vulkan on lavapipe ~4 min at 4K, opengl3 ~1 min but its light differs from the game's).

## Fall damage (Dec 22)
- `scripts/combat/fall_damage.gd`, on the player only (`Adventurer.fall`; null for everybody else, who don't look where they walk). SAFE 4.5 m is free,
  9 m costs about 11%, 13 m 30%, 18 m 65%, DEADLY 22 m kills. Below that the last health point always stays. In the saddle a fall counts half.
- It measures the air under the feet, not the metres travelled, so hopping down a hill stays cheap (0 to about 20% a hop) and a cliff doesn't.
- Free: deep water, flight, the first landing after arriving or being moved more than 15 m, the whole intro (`fall.off`). New scenes that throw the
  player about can set `player.fall.off`, or slow the fall: only the real speed at landing counts.
- Off the outpost's cliff: death, the Moonwell, and the pack stays with you (`keeps_pack`; it would lie where nobody can reach). Somebody the
  ground let through is still put back unhurt (`went_over_the_edge`). Beyond the Wall a deadly fall is a normal death.
- Tests: `tests/fall_test.gd` (small world), `-- --town` (the real cliff), `-- --land` (real hills and cliffs beyond), about a minute each.

## Weapons do nothing in the outpost (Dec 23)

Noah could still fire an unseen crossbow in town: the model was sheathed, the attack was not. `Combat.arms_away(who)` (safe ground, no duel, Accord standing)
is now the one answer both for what is in the hand (Equipment) and what it may do (Combatant). While it is true: no blow, shot, spell, guard, aim zoom,
crosshair or reloading; what was under way is dropped (`_keep_peace`); rolling, lock-on and switching weapons still work. New ways to attack must go
through the Combatant's intents or ask `arms_away` themselves. Class abilities (keys 1-4) still go off in town and hurt nobody. On the night the Accord
fails weapons are now drawn (they stayed on the back before). Test: tests/outpost_peace_test.gd (real mouse buttons, needs xvfb).

## Weapon slots and backpacks (Dec 23, thread "Unlock weapon slots and backpack space")
- Noah: "You should be able to unlock extra weapon slots, extra backpack space." How they unlock is Claude's choice.
- `scripts/items/outfitting.gd` holds every step, price and keeper. Harnesses (slots II to IV) are sewn by Gideon at Rope &
  Climbing Gear, packs (42 to 84 spaces, plus carry weight) by Bram, both at Needle & Hem since Dec 30. Gold, hides, and for the later
  harnesses beaten bosses. Never lost on death.
- `PlayerData.weapon_sets` / `active_set`: the worn set lives in `equipment`, its own entry stays `{}`; use `hands_of()`,
  `switch_set()`, `owns()` and `has_room()` instead of reading the arrays. Old saves get one set and the 42 spaces; a bag
  that is already over-full keeps everything.
- `WeaponSwap` (on the player, X or 6 to 9, d-pad right) waits for a swing, roll or stagger to end. It calls
  `Combatant.on_weapon_swap()` if that exists. `WeaponStrip` is the row over the health bar, hidden with one slot.
- Waiting weapons hang on the body: `Equipment.set_ready_weapons()`, one on the back and one at the hip where free.
- A full pack is really full: loot that does not fit stays lying in the light (`loot_bag.gd`). Your own fallen pack always
  comes back whole.
- The fighting hints at the lower right are a narrow column above the ability slots (`combat_hud.gd`).
- Tests: `tests/outfits_test.gd` (headless, 20 s), `tests/outfits_shots.gd` (all pictures; `-- hud` only the lower edge of
  the screen at 1080p, 4K and the largest interface). Icons: `tests/loot_icons.gd -- outfits`.

## Rope and rings that follow the wood (Dec 23, thread "Fix rope floating off wooden posts")
- Posts are bowed and poles crooked (up to 9 cm), while ropes, straps and rings were drawn round the straight line, so they
  hung in the air beside the wood.
- Squared beams: `Joinery.beam()` and `sweep()` return their rings. `Joinery.wind()` lays rope round them, `collar()` fits a
  band, `skin()` gives the point on the face. Use these for anything tied to a beam with a `bow`.
- Round poles: `MarketStall.pole()` and `PlaceKit.pole()` note where they stand (`TownMesh.note_pole`), and `lash()` /
  `lashing()` move onto the one pole running their way (`on_pole`). Draw the pole first, then its rope. Bundles of several
  poles are tied as before; `lash(..., snug = false)` leaves a rope where it is asked for.
- `Joinery.cloth()` with one column (`nu` = 1) and torn sides ("l" and "r" in `free`) is torn away entirely: pass "b".
- Pictures: `tests/room_shots.gd -- --street=lamp_dress,lamp_rope,lamp_rope_behind,lamp_ribbons,lamp_heads`.

## Arrows (Dec 23, thread "Make bows and crossbows use arrows")
- Noah: arrows have to be bought, about 1 gold each, and count as bolts too for now. The rest here is Claude's choice.
- Item `PlayerData.ARROW`, kind "ammo" (stacks: `PlayerData.STACKING`). `Combatant.has_arrows()` / `_use_arrow()` spend one per shot, for the
  local player only; rivals, companions and duel partners never run out. Staves and wands use none.
- Sold by the Grey Goose, Rush & Sole, Kiln & Tongs and the Good Measure. Shift buys 20. No shop buys them back: at 1 gold
  each way they would count as gold earned and open the smiths' racks.
- The first bow or crossbow a character owns brings 30, once (`arrows_given` in the save); older saves with one get them on loading.
- They stay on you when you die, and don't count as loot in the homecoming tally.
- Count and warnings: weapon line over the health bar (`combat_hud.gd`), a notice at 10 and at the last one, the "arrows" tip.
- Test: `tests/arrows_test.gd` (headless, 20 s).

## Posts keep clear of porches (Dec 23)
- Footprints stop at the house wall and doorstep, so a lamp post stood through a bunkhouse hammock. `TownBuilder.FRONT_DEEP`
  says how far porches, washing lines and awnings reach out; lamps and string poles ask `_on_porch()`. A new house look with
  something out in front needs its line there.
- `tests/posts_clear_test.gd` (headless, 1 min) builds the town and checks lamps, strings, stall posts and trees against every mesh.

## Cloth on tables (Dec 23, thread "Fix cloth sinking through stall tables")
- The boards of a stall's counter bowed up to 1.5 cm, the cloth lay less than 1 cm over them: wood showed through it.
- `MarketStall.plank()` takes `max_bow`; counter tops use 1 mm. The cloth lies at `MarketStall.CLOTH_Y`. Goods are written at the height
  of the bare boards; `TownWares._zoom()` and `on_cloth()` raise what stands on the cloth. New goods on a counter: go through one of them.
- Runners on tables indoors (`RoomPieces.runner`) had the same fault, and cut through the ends of the boards: they now fold just past them.
- The wind in `market_cloth.gdshader` pushed free edges up to 2.7 cm along their normal, so into the table. Cloth laid on something has
  weave + 8 (`MarketStall.LAID`): only the part hanging straight down stirs. Any other cloth lying level is left still too.
- Test: `tests/stall_cloth_test.gd` (headless, 20 s) measures the air between wood and cloth. Pictures: `tests/stall_shots.gd -- --view=counter`.

## The cliff edge is guarded (Dec 23, thread "Make the cliff edge look safe")
- Noah: the gap in the cliff wall under the "welcome, climber" sign looked like an invitation to jump. Rule: nothing along the edge may look
  like a way off it. New openings in the wall need something across them.
- `town/cliff_guard.gd` (called by `cliff_wall.gd`, dice of its own, so the wall stays stone for stone): gateway where the climb comes up,
  hurdles lashed over every collapsed stretch, a water gate across the stream's fall, rails in the Lookout's broken parapet (below the spyglass).
- `town/climb_gate.gd` (`ClimbGate`): always shut and barred. Only the intro opens it: `open_now()` in `IntroDirector._start_climb`,
  `shut_behind([player, guide])` in `_arrive`. The sign says "The Outpost, welcome, climber" to climbers, "Cliff Edge, keep the gate barred" to the town.
- The box along the wall is 1.4 m, which a jump clears. The player still may; townspeople and companions meet a higher one on physics layer 21
  (`Adventurer.KEEP_BACK`). There are no children among the townspeople yet; ones made from Adventurer are kept back too.
- Test: `tests/cliff_safe_test.gd` (headless, about a minute) tries the whole edge every 25 cm, and the gate. Pictures: `tests/outpost_tour.gd`.
- `opengl3` draws some stones of the wall white once the town comes from its cache (it did before this too); the saved data are right. Not seen in play.

## The 150: characters, creatures and armor (Dec 23, thread "Refurbish 150 characters, creatures and armor")
Noah asked for 150 tacky or bad looking monsters, people, mounts, armor sets and player looks to be listed and remade,
with a second thread as critic. The list with what was wrong and what each becomes: `docs/quality/refurbish_150.md`.
Work goes in batches: 1-2 the 51 ordinary monsters (merged), 3 bosses and mounts, 4 armor and the player, 5 people.
- Monsters are Python sculpts: `tools/sculpt/beasts_*.py`, baked to `models/mobs/<id>.res` with `python3 tools/sculpt/monsters.py`
  through `tools/sculpt/bake.sh`. Colours and sizes come from `mob_catalog.gd` at bake time, so re-bake after editing them.
- New helpers in `beast.py`: `box` (bricks, planks), `wrap` (linen, cord), `sheet(holes=)`, `leaf`, `frond`, `cane`, `bracket`,
  `mottle`, `frost`, `heat`. In `beasts_biped.py`: `chain`, `surcoat`, `tower`, `dead` (any armoured corpse), `rocky`.
- Cloth on monsters: `mob_body.gd` gives bipeds and defs with `"rags": true` a dark, hardly see-through cloth. Real wings keep the light through them.
- After any change of body or size: `godot --headless --path . --fixed-fps 60 --script res://tests/mob_distance.gd -- --bake`.
- Judge colours only in Vulkan (`tests/cast_shots.gd --who=id,mount:x,set:x:female,garb:x:male`), opengl3 lies about them.
- `cast_shots` also does `boss:<id>:2|3|tell|dead2.5` (a stage, a wound-up blow, seconds into its death), `--from=yaw,pitch`, `--close=metres`, `--aim=x,y,z,size`.
- Bosses: flesh in `tools/sculpt/beasts_boss.py`, armour and stages in `scripts/bosses/boss_look_lords.gd` / `_beasts.gd` (layers "-2" breaks off, "+2" appears).
  Dying bodies split along glowing seams: `burst` in `mob_hide.gdshader` and `boss_matter.gdshader`, set by `MobDeath._seams`.
- Budget check counts a boss with its armour on since Dec 23; numbers before that were too low.
- Shop mounts except griffin and drake: `tools/sculpt/steeds.py` (paint, eyes, saddle, bridle and reins in one mesh; bodies of ram, wolf, lizard in
  `beasts.py`), baked by `GODOT=godot bash tools/sculpt/bake_steeds.sh [ids]` to `models/mounts/<id>.res`; `mount_rig.gd` dresses them in `_dress_steed`,
  manes move in `steed_hair.gdshader`. Rider pictures: `tests/mount_shots.gd -- --id=courser --rider=1 --speed=8 --views=side,three`.

## Nothing may be hollow (Dec 23, thread "Close see-through gaps in objects")
- Noah looked down into a broken pillar and saw through it: its top faced downwards. The same fault sat in some 150 other things.
- **The rule for `TownMesh.tri()` / `quad()`:** with normals, the face looks along them. Without, it looks along `cross(b - a, c - a)`.
  Points at `(cos a, y, sin a)` run clockwise seen from above, so a fan round them without normals looks DOWN. Give normals.
- `TownMesh.lathe()` / `Joinery.turned()`: the profile runs with the outside on its right (from the bottom outside, up, over the rim, then down
  inside). A vessel needs the inside too, and a profile that starts or ends off the axis leaves a hole there.
- `TownMesh.tube()` closes ends thicker than 1.5 cm by itself; `open = true` leaves them (the Warden's horn, which has a throat).
- `Joinery.sheet()`: the side seen is the one toward `face`, judged in the middle of the sheet; where that says too little and the sheet closes on
  itself, the room inside it decides. `both = true` for a cloth or plate seen from two sides.
- `LootKit.surf()` picks one outward side for the whole surface (round things by the room inside, sheets toward +Z). After changing anything in
  `scripts/loot/loot_*.gd` bake again: `tests/loot_bake.gd`.
- `BeyondCastles._arch_trim(..., free = true)` for an arch that stands in the open: it has a back.
- A dark sheet that makes a recess look deep (`ancient_dark`, `coal`, `void` at the back of shelves, hearths, doorways) needs stone BEHIND it when one
  can walk round: from outside it is a flat black panel (Dec 30, the old library's shelves, a chimney, the grave doors). hole_check can't see
  this, since nothing is open. Beyond the Wall all such sheets sit inside something solid.
- **The check:** `tests/hole_check.gd` paints the back of every one-sided face in a colour of its own and photographs everything from all
  round (`--scene=outpost|inside|items|beyond|castles|climb`; castles walks all six on their own hills, 11 minutes; `--only=Structures/,Secrets/ --tile=64`
  narrows beyond; two at once with `--part=0/2` and `1/2`; more than two towns do not fit in 15 GB). Then
  `python3 tools/holes_report.py <out> --sheet=<picture>` names the surface, how big the hole is and where. Close looks (`--at`) can cut
  through what stands before the camera: a flat pink area with a straight edge there is not a hole.
- False alarms: a full pink picture is the camera inside rock or a wall; mirrored pieces (Titan's Ribs, the cave's giant ribs) count as inside out
  but the engine turns them round by itself (not in a MultiMesh).
- Found inside out that way and now visible for the first time: the pointed shaft gates' arches (their curve ran past its tip), the silt banks round the Drowned Temple and the dunes against the Sunken Colossus.
- Left as they are, all under about 2 cm wide: the crack under a chest's lid, a few folds in sacks, the backs of far-away tree trunks inside their leaves.

## Five small things to find (Dec 23, thread "Make the game more fun")
Picked from what players praise and miss in games like this one: things that surprise you, an animal that is good for something, and proof at home of
what you did. None costs a frame: a timer while nothing happens, shapes made on a worker, one of each at a time.
- **Mounts smell hidden chests.** `Mount._sense()` looks every half second for a hidden chest within `SCENT_RANGE` (`HiddenStashes.nearest_hidden`); `MountRig.scent`
  brings the head and ears round to it. Beside your mount, H strokes its neck (`Mount.stroke`, `Combatant.gesture`) instead of calling it; H can be rebound now.
- **A coin in the Moonwell.** `scripts/polish/well_wish.gd` (prompt, throw, splash), `well_gifts.gd` (what it does): one coin a day, one small gift for your next
  crossing (health, breath, feet, purse, eye for loot), now and then the coin comes back. The gift is read in `SkillRuntime._recompute` and starts on arrival beyond.
- **The Filch.** `scripts/mobs/filch_visits.gd` brings one after 2.5-5 quiet minutes beyond, then every 7-12; never in a fight, near a gate, town or lair, or while flying.
  `filch.gd` is its brain (`Mob.brain`: `steer()`, `bonus_loot()`, `gold()`): creeps up, runs when seen, loses coins (`filch_coins.gd`), pants, digs in. Caught, its sack is worth
  a chest. Body: the cinder imp with `"tint"` and `"doused"` in the catalogue, plus hood, scarf and a sack that swings (`_swing`). `-- --no-filch` turns it off.
- **The mimic.** One in `LootCache.BITES` (13) of the ordinary chests beyond, others each day, never near the first gate, never the reward of a puzzle, a wonder or a hidden place
  (`may_bite` is set only by `LootCache.attach/populate` and `PlaceFinds`). Its lid stirs every few seconds when you are within 16 m: that is the tell. It holds what a chest one
  tier better would. `scripts/mobs/mimic_body.gd` is a `MobRig.guest`: a body with shapes and poses of its own, handed over with `Mob.wears`; it takes the chest's own
  nodes, so waking costs about 3 ms. Left alone it folds up again.
- **Trophies.** `scripts/housing/trophies.gd` hangs the heads of beaten bosses (`PlayerData.bosses_slain`) round the door inside your own shed (the six latest) or storehouse (all 12), the latest two at half as large again.
  The four mounts that yield are not among them. Heads are cut from the bodies: **after remaking a boss run** `godot --headless --path . --script res://tests/bake_trophies.gd`.
- `Mob.holds` / `holds_gold`: what a monster has swallowed or stolen, left with its own loot. `Mob.startle_at(who, s)`: awake and after them at once.
- Tests: `mimic_test`, `filch_test` (`-- --land` for its visits), `well_wish_test`, `mount_test`, `housing_test`. `mob_test` and `rest_test` finish in 2 minutes with `--fixed-fps 60`.
- Bigger ideas, written down for Noah and not built: `docs/IDEAS_FUN.md`.

## Keep the land beyond between trips (SHELVED Dec 23, draft PR 273, not merged)
Do not start over: it works and is fast, but costs GPU in town. Branch claude/keep-beyond-proto-1797997454 (last 0bb73376), off unless KEEP_BEYOND=1.
- How: Beyond.put_aside frees the trip's parts (children added after the land, Mobs, loose LootBags), rests SubViewports and GPU particles, and takes the land out one level down. re_enter puts it back in Pace slices, replays `ready` for the autoload hooks, then runs _dress. Hidden places and stashes are kept once Secrets marks them "whole". LoadingScreen keeps the land only beyond->outpost when settled(), with >2 GB free, on the same save and day.
- PC (Vulkan): trips 2+ beyond 3.5 s vs 26 s. +780 MB VRAM (about 4 of 8 GB; D3D12 measured +2 GB but was noisy). Normal town spot: level GPU and draws.
- Why shelved: at the homestead view after a death beyond, GPU was 43 vs 22 ms with identical draws, objects and primitives, over 3+3 alternating runs. Resting SubViewports and GPU particles didn't change it. Cause unknown: something in the kept land costs the GPU without being drawn.
- Test: load_stall_test --only=keep [--trips=N --town-frames --kinds --names]. PC scripts: tools/perf_pc/run_keep.sh, run_homestead.sh (smoother thread).
- Dec 23 follow-up: the town after a death beyond is not heavier than after a fresh load. A death wakes you at the homestead facing the whole town, about 4,000 draws against 1,800 at the arrival spot. tests/town_census_test.gd [--draws] is on the prototype branch.

## Seven piles for everything you own (Dec 30, thread "Declutter the inventory with categories")
- Noah: too much stuff in the bag all the time, pile it into categories. scripts/ui/menus/item_piles.gd sorts every item into Weapons, Armour & jewellery, Supplies, Ore & gems, Herbs & hides, Loot & relics, Maps & keepsakes. Only how things are shown: PlayerData.bag and the stores keep their order and format, so old saves need nothing.
- The bag, every chest (StashMenu) and your side of a counter (ShopMenu) use the same headings (ItemPiles.Heading). Up to 14 different things lie open, more come folded. What the player folds by hand is kept in SaveGame.extra["piles"]. At a counter the piles that keeper buys from lie open and the rest is folded, anew on each visit.
- The bag shows the same thing twice as one square with a number, and no empty squares. tab.bag_slots() = squares in sight, tab.reveal(bag_index) = unfolds the pile and gives its square (tests use these).
- Chests: "Store all" / "Take all" on each heading (X on a controller), Stash.deposit_pile / withdraw_pile. Favourites and quest things stay.
- A new item category needs a line in ItemPiles (_OF_CATEGORY or _OF_KIND), else it lands in Loot & relics.
- Rows in RowList no longer follow the bag's order: go by place_of(), beside(), focus_place(), not index + 1.
- Test: tests/piles_test.gd (headless; with a renderer and `-- --shots` it saves pictures).
- Failing before this too: outfits_test "stacks, one weapon and the gold", shops_test "the merchant shows up when you come near".

## A clean picture: no grain, no dots in the shade (Dec 30, thread "Clean up the grainy shadows")
Noah saw grain, worst in shadow, and wants a cleaner look, nearer Elden Ring. There were two causes:
- The finishing pass added film grain to everything. It is gone; do not add any back.
- Where sunlight only grazes a surface, or it faces away, the shadow map let the sun through in a weave of dots.
  `toon_lighting.gdshaderinc` now puts such surfaces in their own shade. `TOON_SHAPE` = the shape's normal without
  its relief (view space); `TOON_SELF_SHADE` = bodies; `TOON_THIN` = left out (leaves, blades, ground, the Wall's rough
  rock, which came out grittier with it). A new shader with its own `light()` needs the same line: see finery.gdshader.
- `TownMesh.blob` is smooth along its height for every material; flat rings showed as bands once the dots were gone.
Pictures: tests/clean_shots.gd (Vulkan, FSR 2, about a minute).
- The sun's `light_angular_distance` is 0 (sun_rig.tscn): any more and Godot draws shadows that widen with distance through a
  dither, which speckles wide shade under a low sun and costs more. `shadow_blur` keeps the edges soft.
- Noah then chose to lose the dark outlines too, on people, creatures, things and buildings. `ArtStyle.INK_LINES` is off, so
  `ArtStyle.outline()` gives null and no second pass is drawn; older notes about ink lines describe that switch turned on.
  The finishing pass has no lines at all (they and its turf pass were taken out). The Voidborn's glowing rim stays: it is not ink.

## What creatures drop, and where they live on the map (Dec 30, thread "Show creature drops and map habitats")
- Noah, after Palworld: the Creatures page lists a creature's drops (icon, name, how often) from the first kill, and has "Show on map" once you have met it (within 28 m, `beast_log.gd`).
- `scripts/ui/menus/habitats.gd` works it out from what the spawner uses (MobCatalog biomes/lands, RimLife, RimHomes, castles, lairs), so a new or moved creature needs nothing here. One with no country of its own goes in `Habitats.ANYWHERE`.
- Which land lies where: `MapCharts.life`, a byte per 30 m cell (`Habitats.code_at`), painted with the chart and kept beside it in user://. After changing code_at raise the number after `_r` in `MapCharts._cache_path()`; the chart is then drawn once more.
- The map: `map_tab.show_habitat(id)`, red wash `map_habitat.gdshader`, `_habitat_legend()`. Back (Esc / B) returns to the creature. Only open gates are drawn or named.
- Test: `tests/habitats_test.gd` (headless; with a renderer and a folder it saves pictures).

## Rocks stand in the ground (Dec 30)
Every sculpted rock keeps the lowest points of its pieces on its mesh as meta "feet" (BeyondRocks.Shell). BeyondScatter._settle_rocks lets each planted rock down until all of them are under the ground, or leaves it out (SETTLE); basalt stands are also sheared to the slope. The instance colour's alpha is 0 where the ground is uneven: rock_prop_pbr then heaps no soil and no damp at the rock's own ground line, which on a slope was a stripe in mid air. For one mesh of many stones use BeyondRocks.material("boulder_bare"). Bump PLAN_VERSION after changing a rock's shape. Check: tests/rocks_grounded_test.gd (40 s).

## The Duel Ring, sculpted (Jan 2, thread "Make the dueling ring insanely cool")

- Noah: "gotta make the dueling ring look insanely cool". Replaces every older note on how the ring, its seats and its beast posts look (not on how duels work: `RingDuel` is untouched, the two still stand at z +5.4 and -5.4, and the floor is still level).
- **What one sees**: a floor 0.6 m below the land with a seal of two dragons, pale (south, z > 0) and black (north), each coiled round the floor of its own fighter, heads meeting over the vow stone; a band of runes; steps; a serpent kerb; two banks of worn seats with one fallen end; eight dragons, each round one trunk, with fire in their jaws (three are damaged, one has lost its head and burns from the neck); four banners.
- **When a duel starts** fire runs from the two fighters through the seal, round the runes, up the steps, and the posts breathe: gold on the pale side, cold blue on the black one. Heavy hits make it swell slowly (never flash: Noah, Jan 2), a yield lets it die down. `scripts/outpost/town/duel_arena.gd` (`set_state(t, left)`) does all of it from `Combat.events`. It processes only during a duel.
- **Where it is made**: `tools/duel/` (README there): Python clay, baked onto light meshes, into `art/textures/duel/` and `models/duel/`. Nothing of it is drawn by TownMesh but the banner poles, planks, rubble; collision is in `places/duel_ring.gd` and `TownBuilder._duel_seats`. Change a shape in `stand.py` and the boxes there must follow.
- **The relief** needs its own light (`include/duel_light.gdshaderinc`): the town's two toon bands swallowed it.
- **Traps**: marching cubes gives the mesh inside out (`Clay.mesh` turns it by its volume; the dragons were inside out for hours and only looked "ragged"). Lean and turn maps are stacked grey pictures, because webp blurs colour.
- **Pictures**: `tests/duel_ring_shots.gd` (the ring alone, Vulkan, 30 s), `tests/look.gd --scene=outpost --duel=2.5 --eye=duelA::...` (in the town, a name starting with `duel` stages a duel). The whole town in Vulkan runs out of memory in the cloud.
- **Cost**: 30 draws, 250,000 triangles close by, 10 lights that fade out 48 m away. Not timed on a real graphics card.
- **Critic**: 7.3, 7.3, 7.5, 7.6, 7.6. Left for more: more poses among the dragons, heads of the seal modelled for real instead of a relief, a higher broken back to the stands, grass and soil over the rim.

## Moonfall: two keepers, a seal, and what hatched inside (Jan 2, thread "Turn giant landmarks into bosses")

The broken sphere on the pale flats is shut by a living skin until its two keepers are dead: Orrun (huge, slow, in shell plates) and Vael (thin, fast). When one falls the other goes straight into its wild stage. Leave with one dead and both are back. Inside hangs Ulune the Unhatched; low gravity in the shell; in the last stage it tears its cord, crawls, and six wall plates burst out. It leaves `first_crescent` once (effect "moonfall": heavy blows call down a small moon).
- `scripts/beyond/places/moonfall.gd`: keepers, seal, sleep, waking, felled, gift; `show_as("sealed|hang|crawl|cry|dead")` for pictures: `tests/place_shots.gd -- --place=moonfall --view=name:eye,at,hour,0.1:pose`.
- `scripts/bosses/hatchling/`: `hatch_body.gd` (joints as springs, like the Leafmother), `hatch_bones.gd` (joints and weights; move with the sculpt), `hatch_mob.gd` (palm, clap, rake, swoop, cry). Sculpts: `tools/sculpt/hatch.py` (`bake_mother.sh --hatch [trunk skull jaw hand heart]`), keepers `tools/sculpt/beasts_moon.py` (`bake_mobs.sh orrun vael`).
- Shaders `hatch_skin`, `hatch_heart`, `moon_caul` (the seal, with the sleeper's shadow on it).
- New for everybody: `BossFight.force_stage`, catalog `"breaks"` (a slam tips the ground up and cracks it), shape `"lies"` (how high a plated body lies when dead), `MobFx.dust_ring/shells/shell_drop`, `PlayerCombatInput.giant_until` (the camera stands 45 % further back while a giant fights you).
- Test: `tests/moonfall_test.gd` headless `--fixed-fps 60` (20 s). Film as for the Leafmother: `--moves=keepers | orrun,quake | vael,reap | palm,clap | stage3,cry,die`, 640 wide (the `--wide` ones take minutes).
- Blind critics: 4.9, 5.7, 5.1, 5.3, 5.4. They like the creature inside; weakest: limbs still smooth, wind-up and hit look alike in stills, Orrun's face muddled, the weapon toy-like. Not timed on a real graphics card.

## Landmarks that fight back: the Leafmother (Jan 2, thread "Turn giant landmarks into bosses")

The seated tree giant is a boss. She sits still until you strike her, or stand near her for 7 s with empty hands; the leaf offering calms her for the day. Felled, she lies there until the next day and has left her hammer, once (`mothers_heart`, effect "rootburst": heavy blows raise roots).
- `scripts/beyond/places/leafmother.gd` the place: asleep, watching, fighting, felled, the gift; `show_as(pose)` for pictures.
- `scripts/bosses/colossus/mother_body.gd` the body: every joint is a goal and a spring (`aim("lean", 0.5, 4.0)`, `hand(i, where, turned, curl, eagerness)`). `mother_mob.gd` the fight: an ordinary Mob with BossFight, rooted, with four kinds of blow of its own (palm, fists, sweep, cry). What can be hit: `_limbs()` and `PARTS`. Break her stance and her heart rolls out. The body is the place's, not the Mob's, so she stays lying there.
- Sculpt: `bash tools/sculpt/bake_mother.sh [parts]` (15 s). Joints: `mother_bones.gd`; move them with the sculpt.
- A next giant: catalog entry with `"own_mob"` (script), a FIGHTS entry in boss_fight_moves.gd, meta `own_fight` (each player has a fight of their own; not shared over the network).
- Effects for giants: `MobFx.heave` (ground breaks up in slabs), `MobFx.plume` (thrown earth), spike kind "bough" (thick roots).
- Test: `tests/leafmother_test.gd` headless `--fixed-fps 60`, 2 min. Film: Vulkan, `--fixed-fps 10 ... -- --film=DIR --moves=palm,down,die [--wide] [--side]`; at most 3 moves a run, two runs at once at most (memory). In the first pictures her leaves can be missing: that is the picture run, not the game.
- Blind critics: 6.5, 6, 6.8, 7.2, 7.2. Wishes left after the last round's answers: the face at fighting distance, finer bark on the arms, rock slabs less blocky. Not timed on a real graphics card; 319k triangles, parts of it one skinned mesh.
