# New tonight (Dec 22)

Checked by: **each builder fills in their own part**. How to fill this in: [README](README.md). Add a line for every new place, building style, creature, armour set and reward.

## The bigger land

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| terrain and coastlines | done | the map is 4 x 8 km (was 4 x 4); ground patches, borders and cliff relief redone; pictures from random spots | good; snow folds and scratches left |
| joins between old land and new | done | the Hushback Mountains stand between them; three passes, one straight road under the Unfallen | |
| ways through | done | tools/bake_beyond_passes.py --check: 20.9 km2 open, none cut off; open_land_test and trails_test pass | |
| new regions or areas | done | Everfall, Saltmirror, Nightfold, Wreckers' Shore: own trees, ground, sky, weather, enemies; the hand-made places come next | good; a little less red in Everfall |
| map and minimap | done | tall chart opens on the player, found places pinned; minimap not looked at in the north yet | |
| loading time and framerate | done | load beyond 9.6 to 11.6 s (was 11.1 to 12.2), worst hitch 209 to 271 ms (was 213 to 225), +45 MB memory; no graphics card here to time frames on | |
| The Listening Bowl (ears taller than a house) | done | it whispers which way the nearest unfound wonder lies; places_test walks it |  |
| The Leafmother (a wooden giantess, shedding) | done | places_test walks it |  |
| The Mill of Masks | done | masks turn to you when unseen; wear one and see who owns them; places_test walks it |  |
| The Mirror Door | done | through it lies the other half of the day; places_test walks it |  |
| Moonfall (a hollow fallen moon) | done | outside not seen again in the land since it grew; places_test walks it |  |
| The Salt Leviathan | done | touch the heart and the sea comes back for half a minute; places_test walks it |  |
| The Throat | done | takes 25 gold or you; places_test walks it |  |
| The Sleeper | done | run near it and it turns over; costs a fifth of your health, never kills; places_test walks it |  |
| The Black Orchard | done | the third apple is taken back; places_test walks it |  |
| The Singing Stacks (five-note puzzle) | done | places_test walks it |  |
| The Wreck Field | done | places_test walks it |  |
| Widow's Light | done | the stair ended under the gallery; fixed, walked to the top by the test; places_test walks it |  |

## Wonder and terror

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| The Mooring (chain into the sky) | done | adds 24 to 92 draws, up to 92k triangles | good |
| The Hill That Breathes (the eye) | done | adds up to 192 draws, 374k triangles standing right at it | good; hide the shut lids a little more by day |
| The Onlookers (statues that move unseen) | done | up to 105 draws, 176k triangles | good |
| The Long Table | done | up to 174 draws, 564k triangles leaning over the plates, half that from the trail | good |
| The Night Drifter | done | 1 draw, 19k triangles | good |
| The Long Walker | done | 15 draws, 31k triangles | good |
| The Standing Rain (Shimmerglass) | done | 40 draws, 376k triangles standing in it | good |
| The Ship That Came Overland | done | 85 draws, 312k triangles; her own light is out by the time you arrive | good |
| The Tree in Leaf (moths) | done | 47 draws, 44k triangles | good |
| The Last Step (boots into the water) | done | 52 draws, 213k triangles | good |
| The Other Sky (star pool) | done | 96 draws, 155k triangles | good |
| The Held Breath (standing lightning) | done | 44 draws, 75k triangles before the finer bolt | good |
| The One Who Walked Ahead (footprints) | done | 101 draws, 90k triangles | good |
| The Procession (lanterns) | done | 36 draws, 6k triangles; night only | good |
| The Swing | done | 58 draws, 52k triangles | good, after a second look |
| The Unfalling (leaves that rise) | done | 83 draws, 94k triangles before roots and grass on the stones | good |
| The Company (only in the reflection) | done | 47 draws, 141k triangles | good |
| The Shadow of the House | done | 52 draws, 11k triangles | good |
| The Last of the Daylight | done | 84 draws, 95k triangles | good |
| The Fire Somebody Left (eyes) | done | 87 draws, 56k triangles | good |
| The Audience (chairs facing the sea) | done | 49 draws, 79k triangles | good |
| The Same Letter (bottles) | done | 18 draws, 49k triangles | good |
| The Tall Grass (it hunts you) | done | 95 draws, 344k triangles | good, after a second look |
| The Drumhead (throws you up) | done | 171 draws, 176k triangles | good, after a second look |
| The Long Barrow | done | 85 draws, 196k triangles | good, after a second look |
| Old Moss (the hill that walks) | done | 167 draws, 279k triangles | good, after a second look |
| The Giant's Ninepins | done | 139 draws, 131k triangles | good, after a second look |
| Small things on the quiet stretches (sixteen kinds, 75 places: scarecrow, crows, camp still warm, your own grave, dry well, chimes, stones that restack, caged bird, knocking trunk, kite, whispering stones, traveller who sat down, dandelions, watching flowers, leading light, music box) | done | 7 to 60 draws and 12k to 57k triangles each; road farther than 150 m from anything: 7.7 % before, 0.6 % now | good, after a second look |

## The Unfallen

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| the wave from afar (day, sunset, night, rain) | done | 2 meshes, 330k triangles before LODs, no shadow | good; wriggling lines on its back fixed |
| the road and the ones who ran | done | shadows step nearer once a day | good; the nearest are real bodies |
| the hall and the hanging street | done | six houses, each its own kind and find; up to about 1850 draws, 2.2M triangles looking straight up | good |
| the stone palm and the sleepers | done | sleepers only drawn within 70 m | |
| the ride up and the crest | done | 450 draws on top | |
| the drops at the south door | done | nine, each holds something else | |
| seven keepsakes with icons | done | | |

## Town 1: Candlewake

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | done | kilns round the Long Candle, in the Ashen Reach | good |
| houses outside | done | 8 homes and 6 public houses, two walled up | good |
| houses inside | done | tavern, Wakehouse, chapel, chandlery, Kiln & Tongs, heart of the candle, six homes each with its family's own things; brighter; something to find in each | good |
| people | done | 8 by name, 13 about and 17 at work by day, 9 about by night and some at work; tested in tests/town_life_test.gd | good |
| questline | done | four quests, three endings that change the town; played start to end in tests/town_quests_test.gd; voices recorded, not yet heard by a person | good to look at |
| armour and rewards | done | Wakeglass set, The Snuffer, Candle End, the walled-up house, a title | good; fixes made |
| night | done | about 245 draws, 1.8M triangles for the town at its worst view | good |

## Town 2: Stillreed

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | done | woven houses round the Bell Pool, in the Mirefen | good |
| houses outside | done | 5 homes, Loom Hall, Eel House, inn, two shops, belfry | good |
| houses inside | done | Loom Hall, Eel House, inn, two shops, five homes; something to find in each | good |
| people | done | 8 by name, 12 about and 12 at work by day, 3 about by night and some at work | good |
| questline | done | four quests, three endings that change the town; played start to end in tests/town_quests_test.gd; voices recorded, not yet heard by a person | good to look at |
| armour and rewards | done | Hushweave set, Merrow's Rope, Kept Glow, a title | good; fixes made |
| night | done | about 285 draws, 2.4M triangles at its worst view | good |

## Town 3: Nevertide

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outline and setting | done | ten hulls round the Sand Ring, in the northern desert | good |
| houses outside | done | flagship, inn, three shops, slip, lighthouse, crew ships | good |
| houses inside | done | cabin, inn, three shops, lighthouse stair; brighter; something to find in each | good |
| people | done | 8 by name, 8 about and 21 at work by day, none on the sand by night (the sea is overhead) | good |
| questline | done | four quests, three endings that change the town; played start to end in tests/town_quests_test.gd; voices recorded, not yet heard by a person | good to look at |
| armour and rewards | done | Reefbound set, The Kedge, Tide Glass, the tide ray to ride, a title | good; fixes made |
| night | done | about 270 draws, 1.4M triangles at its worst view | good |

## Fixes already running

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| market stalls | review |  | good |
| cave entrance and water | todo |  | good |
| carcasses | done | nine sculpted creatures, each in its own land (PR 124) | good |
| weather | todo |  | good |
| structures beyond | todo | | |
| clover, leaves and pebbles | todo |  | good |
| men's heads | todo |  | good; open helm edge in profile left |
| Lily's customers | review | all ten and Old Garrick's head seen in the shop, day and dusk; they walk out instead of hopping | good; side beards look scaly |

## The 200 refurbished things (Dec 23)

Checked by: **Refurbish 200 tacky-looking things**. What was wrong with each is in the doc "200 tacky things to refurbish"; how it was mended is in HANDOFF.md.

| Asset | State | Checker's note | Critic |
|---|---|---|---|
| outpost: signs, banners, lanterns, stalls and wares | review | muted dyes, woven banners, no two stalls alike | good from the pictures |
| outpost: house fronts, roofs, shutters | review | each front has its own carving and weathering | good; calmer and better than before, from eight houses |
| outpost: rooms (hearths, friezes, curtains, counters) | review | four hearths, painted bands by trade, five kinds of curtain | good; each trade has its own colour. Left: bare pale triangles high in the smithy's gables |
| outpost: plaza, stage, shrine, duelling ground, cliff wall | review | | not seen by the critic yet |
| beyond: castles | review | arches, beasts, braziers and courtyards by theme; cloth was white by a fault, now dyed | good from the pictures |
| beyond: landmarks | review | Elder Tree with three storeys of limbs, colossus sunk, temple overgrown, ribs half buried | good from the pictures |
| beyond: ground and trails | review | trails take the land's own colour, crystal turf silver, autumn browner | good after round two; crystal land silver again |
| beyond: trees, cacti, fungi, crystals | review | dead snags, muted colours, glow nearly gone | good after round two; crystals lit again |
| beyond: signposts, way poles, milestones, cairns, camps, barns, towers | review | carved heads, rag lines, ivy, thatch | good after round two; cloth torn, mill of stone |
| beyond: chests | review | aged brass instead of plain gold, alabaster panes instead of neon | good from the pictures |
