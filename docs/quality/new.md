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
| The Standing Rain (Shimmerglass) | done | 40 draws, 376k triangles standing in it | passed |
| The Ship That Came Overland | done | 85 draws, 312k triangles; her own light is out by the time you arrive | passed |
| The Tree in Leaf (moths) | done | 47 draws, 44k triangles | passed |
| The Last Step (boots into the water) | done | 52 draws, 213k triangles | passed |
| The Other Sky (star pool) | done | 96 draws, 155k triangles | passed |
| The Held Breath (standing lightning) | done | 44 draws, 75k triangles before the finer bolt; second look asked for | |
| The One Who Walked Ahead (footprints) | done | 101 draws, 90k triangles; second look asked for | |
| The Procession (lanterns) | done | 36 draws, 6k triangles; night only; second look asked for | |

## Town 1

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | todo | | |
| houses outside | todo | | |
| houses inside | todo | | |
| people | todo | | |
| questline | todo | | |
| armour and rewards | todo | | |
| night | todo | | |

## Town 2

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | todo | | |
| houses outside | todo | | |
| houses inside | todo | | |
| people | todo | | |
| questline | todo | | |
| armour and rewards | todo | | |
| night | todo | | |

## Town 3

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | todo | | |
| houses outside | todo | | |
| houses inside | todo | | |
| people | todo | | |
| questline | todo | | |
| armour and rewards | todo | | |
| night | todo | | |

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
