# The bigger land beyond (Dec 22)

Noah: "Double the land beyond map size and generate lots of fun extra areas... It should be full of
wonder and mystery, and terror obviously."

Owner: thread "Double the size of the land beyond". The coordinates live in code: wonders and passes in
`BeyondPlaces.PLACES` (`scripts/beyond/beyond_places.gd`), towns in `BeyondWorldGen.TOWNS`.
When this page and the code differ, the code is right.

## Outline

- The old land (x and z from -2048 to 2048) stays as it is: gates, castles, story places, hidden places
  and trails do not move.
- The new land lies to the north, behind the old north mountains: x -2048 to 2048, z -2048 to -6144.
  North is -Z. Open walking ground: 20.9 km2 (it was 8.4 before the north).
- The old north ring becomes a real range, **the Hushback Mountains**, with three ways through.
- West, east and far north used to end in mountains and open sea. Since Dec 23 the two squares lie in a round world, the tip of one huge
  mountain: lakes and capes round them, then a rim of cliffs that drops into cloud (HANDOFF.md, "The rim of the world"). The sea is now Wreckers' Lake.
- Same generator, height grid and trail network, but the new scenery is built after the loading screen
  lifts, and hand-made places only when someone gets near.

```
                    Wreckers' Lake, islands, fog, then the rim
 z -5450  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
          THE WRECKERS' SHORE                 Widow's Light
          Singing Stacks                          Wreck Field
 z -4850  ----------------------------------------------------
          THE NIGHTFOLD                 |  THE SALTMIRROR      | red desert
          the Throat, the Sleeper,      |  Moonfall, Leviathan | [NEVERTIDE]
          Black Orchard                 |  Mirror Door         |
 z -3500  ------------------------------+                     
          THE EVERFALL                  |   
          Listening Bowl, Leafmother    | marsh [STILLREED]
 z -2300  ----------------------------------------------------
          Hushback Mountains: West Stair | Middle Door | East Sluice
 z -2048  ====================================================
          the old land (first gate at -457, -182)
          [CANDLEWAKE] at 270, 410
 z +2048  the Wall
```

## New regions

| Biome id | Name | Mood | What makes it different |
|---|---|---|---|
| 8 `EVERFALL` | The Everfall | Wonder. Warm, golden, a little sad | An autumn that never ends: crimson and gold trees, leaves always falling, soft hills |
| 9 `SALTMIRROR` | The Saltmirror | Awe, exposure. Nowhere to hide | A high, dead flat white pan with polygon ridges, a crater, huge sky |
| 10 `NIGHTFOLD` | The Nightfold | Terror and beauty | The sun does not reach it. Always night under giant glowing fungi, blue-black earth, a sinkhole |
| 11 `SHORE` | The Wreckers' Shore | Mystery, loneliness | Black sand, sea stacks, drowned ships, fog, a lake too wide to see across |

Ids 0 to 7 keep their numbers. Any table indexed by biome needs entries 8 to 11. The new land also holds a
second Mirefen (round Stillreed) and a second stretch of Sunscar Badlands (round Nevertide).

## Difficulty

Old land unchanged (`EconomyBalance.zone_t`, 0 at the first gate to 1). North of the mountains it carries
on past 1: monsters from level 13 just past the range up to a floor of 26 on the shore, cap 40.

## Towns (thread "Build three new towns beyond the Wall")

| Town | Where | Ground | Level band there |
|---|---|---|---|
| Candlewake (early) | 270, 410, height 23 | Ashen Reach beside its lake, 940 m from the first gate, Duskhold on the skyline | 4 to 20 |
| Stillreed (middle) | 760, -2620, height 3.6 | a marsh below the East Sluice, first thing past the mountains | 13 to 40 |
| Nevertide (late) | 1480, -4400, height 31 | red dunes between the salt and the east mountains | 21 to 40 |

I level each spot when I shape the land; `BeyondTownGround.shape()` takes over once it is on main.
Lore note: the real sea is about a kilometre north of Nevertide, over a ridge. It is not *their* sea.

## Hand-made places in the new land (built by this thread)

| Key | Where | Ground |
|---|---|---|
| `middle_door`: the Unfallen | -180, -2070 (road x -180 from z -2040 to -2580) | the frozen wave of light; the road runs through it, a hanging street and its crest above (`scripts/beyond/unfallen/`) |
| `west_stair`, `middle_door`, `east_sluice` | -1560 / -180 / 760, -2048 | the floor of each mountain pass: a threshold you walk through |
| `listening_bowl` | -1240, -2800 | a natural amphitheatre |
| `leafmother` | 560, -2920 | a lone round hill |
| `halfwater` | -2716, 468 | lake bed as it is |
| `masks_mill` | -820, -3260 | level |
| `mirror_door` | 1500, -2800 | dead flat salt |
| `moonfall` | 1180, -3560 | the floor of a 260 m crater |
| `leviathan` | 860, -4200 | dead flat salt |
| `the_throat` | -1080, -4280 | the floor of a sinkhole 60 m deep, a path winding down |
| `the_sleeper` | -240, -4160 | a long hollow |
| `black_orchard` | -1540, -3640 | level |
| `singing_stacks` | -1350, -5290 | a beach |
| `wreck_field` | 1380, -5230 | a wide tidal flat |
| `widows_light` | 820, -5800 | an island, joined by a sandbar you can wade |
| `the_long_walk` | 2945, 240 (on the volcano at the rim) | as it is, a slope |

Everything else is free ground. The wonders thread fills the empty stretches of trail in old and new land by itself.

All twelve stand (Dec 22). Each holds a chest, one thing to do and one relic. Not built: thresholds at the West Stair
and the East Sluice.

## Adding a hand-made place

1. Add a row to `BeyondPlaces.PLACES`. `"pad": 0` leaves the ground alone. A level pad changes the ground, so
   the ways and trails must be baked again (HANDOFF.md "Ways through the land beyond").
2. Write `scripts/beyond/places/<key>.gd`, `extends BeyondPlace` (place.gd, which extends Wonder): `build()` puts it
   up (`await breathe()` between pieces), `tick(delta, d)` runs while the player is within `wake` metres, `rest()`
   when they leave. Local -Z looks toward the road; `g(x, z)` is the ground. Its relic goes into `ITEMS` there.
   Big soft shapes are sculpted in `tools/sculpt/places.py` (`bake_monuments.sh --places <name>`) and set with `figure()`.
   Look at it alone in 30 s with `tests/place_shots.gd`; `tests/places_test.gd` walks in and uses everything.
3. It is built when the player comes within `BUILD_RANGE` and stays. It shows on the map once found.

## Rules

- Every area has a way through (Noah). `tools/bake_beyond_passes.py --check` proves it.
- The loading animation never freezes. New scenery goes up after the curtain, in slices.
