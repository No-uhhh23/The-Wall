# New tonight (Dec 22)

Checked by: **each builder fills in their own part**. How to fill this in: [README](README.md). Add a line for every new place, building style, creature, armour set and reward.

## The bigger land

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| terrain and coastlines | done | the map is 4 x 8 km (was 4 x 4); ground patches, borders and cliff relief redone; pictures from random spots | |
| joins between old land and new | done | the Hushback Mountains stand between them; three passes, one straight road under the Unfallen | |
| ways through | done | tools/bake_beyond_passes.py --check: 20.9 km2 open, none cut off; open_land_test and trails_test pass | |
| new regions or areas | done | Everfall, Saltmirror, Nightfold, Wreckers' Shore: own trees, ground, sky, weather, enemies; the hand-made places come next | |
| map and minimap | done | tall chart opens on the player, found places pinned; minimap not looked at in the north yet | |
| loading time and framerate | done | load beyond 9.6 to 11.6 s (was 11.1 to 12.2), worst hitch 209 to 271 ms (was 213 to 225), +45 MB memory; no graphics card here to time frames on | |

## Wonder and terror

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| The Mooring (chain into the sky) | done | adds 24 to 92 draws, up to 92k triangles | |
| The Hill That Breathes (the eye) | done | adds up to 192 draws, 374k triangles standing right at it | |
| The Onlookers (statues that move unseen) | done | up to 105 draws, 176k triangles | |
| The Long Table | done | up to 174 draws, 564k triangles leaning over the plates, half that from the trail | |
| The Night Drifter | done | 1 draw, 19k triangles | |
| The Long Walker | done | 15 draws, 31k triangles | |

## Town 1: Candlewake

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | review | kilns round the Long Candle, in the Ashen Reach | |
| houses outside | review | 8 homes and 6 public houses, two walled up | |
| houses inside | review | tavern, Wakehouse, chapel, chandlery, Kiln & Tongs, heart of the candle | |
| people | review | 8 by name, 7 about; tested in tests/town_life_test.gd | |
| questline | review | four quests, three endings that change the town; played start to end in tests/town_quests_test.gd; voices being recorded | |
| armour and rewards | review | Wakeglass set, The Snuffer, Candle End, the walled-up house, a title | |
| night | review | about 220 draws, 1.4M triangles for the town at its worst view | |

## Town 2: Stillreed

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | review | woven houses round the Bell Pool, in the Mirefen | |
| houses outside | review | 5 homes, Loom Hall, Eel House, inn, two shops, belfry | |
| houses inside | review | Loom Hall, Eel House, inn, two shops | |
| people | review | 8 by name, 6 about | |
| questline | review | four quests, three endings that change the town; played start to end in tests/town_quests_test.gd; voices being recorded | |
| armour and rewards | review | Hushweave set, Merrow's Rope, Kept Glow, a title | |
| night | review | about 265 draws, 2.0M triangles at its worst view | |

## Town 3: Nevertide

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | review | ten hulls round the Sand Ring, in the northern desert | |
| houses outside | review | flagship, inn, three shops, slip, lighthouse, crew ships | |
| houses inside | review | cabin, inn, three shops, lighthouse stair | |
| people | review | 8 by name, 6 about, none on the sand by night | |
| questline | review | four quests, three endings that change the town; played start to end in tests/town_quests_test.gd; voices being recorded | |
| armour and rewards | review | Reefbound set, The Kedge, Tide Glass, the tide ray to ride, a title | |
| night | review | about 220 draws, 1.2M triangles at its worst view | |

## Fixes already running

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| market stalls | review |  | good (relics sign hard to read in shade) |
| cave entrance and water | todo |  | good |
| carcasses | done | nine sculpted creatures, each in its own land (PR 124) | good |
| weather | todo |  | good |
| structures beyond | todo | | |
| clover, leaves and pebbles | todo |  | good |
| men's heads | todo |  | good; open helm edge in profile left |
| Lily's customers | review | all ten and Old Garrick's head seen in the shop, day and dusk; they walk out instead of hopping | |
