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

## The Unfallen

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| the wave from afar (day, sunset, night, rain) | done | 2 meshes, 250k triangles before LODs, no shadow | |
| the road and the ones who ran | done | shadows step nearer once a day | |
| the hall and the hanging street | done | six houses, each its own kind and find; up to about 1850 draws, 2.2M triangles looking straight up | |
| the stone palm and the sleepers | done | sleepers only drawn within 70 m | |
| the ride up and the crest | done | 450 draws on top | |
| the drops at the south door | done | nine, each holds something else | |
| seven keepsakes with icons | done | | |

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
