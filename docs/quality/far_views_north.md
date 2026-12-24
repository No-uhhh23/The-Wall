# What looked bad from afar in the north
33 faults, Dec 24, thread "Improve far views in the north" (Noah: list 100 things that look bad from a distance, then improve them;
the other 67 are in the lists of the threads for the Wall and the town). Things with one cause count once.

Camera: `tests/look.gd --scene=beyond` view `x,z,metres up,yaw,pitch | hour` (yaw 0 north, 90 west). opengl3 pictures judge shapes and
ground; haze and the wave's light only count in Vulkan: `NORTH=1 tools/rim/air.sh`.

Status: all 33 dealt with (the last nine in a second round, baked as VERSION 23). Not timed on a real graphics card.

## The ground and the mountains
| # | Place | Camera | What looked bad | What was done | Status |
|---|---|---|---|---|---|
| 1 | Everfall, north foot of the wave | -820,-3050,10,-170,0 / 12 | Peaks like thumbs, sliced by the wave | Low uneven crests inside the wave's ground (`_shape_places`) | fixed |
| 2 | Stillreed, ridge beside the wave | 760,-3000,20,180,-2 / 12 | Snow ridge cut off dead level | Its crest rises and falls | fixed |
| 3 | South of the wave | -180,-1200,20,0,8 / 12 | Even, rounded mountain tops | Uneven crests | fixed |
| 4 | Saltmirror, borders to desert and Shore | 1100,-3000,10,-20,0 and 1480,-4850,20,0,-3 / 12 | Whorls and fingers like marbled paper | Wide noise bends 70 m, not 300 | fixed |
| 5 | Desert by Nevertide, Everfall slopes | 1900,-3900,25,40,-4 / 12 | Contour rings in the sand, streaks down hills | Patches bend 9 m, not 40 (`noise_patch`) | fixed |
| 6 | Wreckers' Shore | 1380,-4950,20,0,-4 / 12 | A bright lawn by a wreck coast | Dark heath (`shore_heath`), dark beach | fixed |
| 7 | Wreckers' Shore, Nightfold | 1380,-4950,20,0,-4 / 12 | Trails in lime green and yellow | Trail earth takes the country's colour (`earth_of`) | fixed |
| 8 | Wreckers' Shore | 1000,-5000,20,0,0 / 23 | Pale scars on slopes that glowed at night | Dark basalt as the second rock | fixed |
| 9 | Stillreed | 760,-2250,40,0,-8 / 12 | A marsh that looked like a white beach | Dark mud at the water (`beach_of`) | fixed |
| 10 | Mirefen cliff feet | 1150,-2620,14,90,-2 / 12 | A pale fringe under every cliff | Same dark mud | fixed |
| 11 | Candlewake's lake | 640,150,20,125,-3 / 12 | A tropical beach under the ash | Brown earth shore | fixed |
| 12 | Nightfold | -1200,-3640,15,90,0 / 12 | Glowing veins ran down slopes like paint | Veins on level ground only | fixed |
| 13 | Nightfold cliffs | -600,-3700,20,20,-2 / 12 | Pale blobs and fringes | Second rock and earth darker; no fringe left in Vulkan | fixed |
| 14 | Saltmirror | 1100,-3000,10,-20,0 / 12 | The pan one flat white | Darker brine film; broad stains of rose and grey in the old salt | fixed |

## What stands on it
| # | Place | Camera | What looked bad | What was done | Status |
|---|---|---|---|---|---|
| 15 | Wreckers' Shore | 1480,-4850,20,0,-3 / 12 | Sea stacks like stacked toy blocks | New shape in groups (`sea_stack`) | fixed |
| 16 | Wreckers' Shore | -1350,-5000,20,0,-2 / 12 | Basalt heaps like crates | Taken away there | fixed |
| 17 | Wreckers' Shore | 1380,-4950,20,0,-4 / 12 | Boulders as black ovals | Lighter stone | fixed |
| 18 | Desert by Nevertide | 1900,-3900,25,40,-4 / 12 | Hoodoos sown evenly like chessmen | In stands with empty land between (`IN_STANDS`) | fixed |
| 19 | Saltmirror | 1050,-4400,12,-90,0 / 12 | Salt chimneys like traffic cones | Slimmer, smaller foot, salt that shades | fixed |
| 20 | Nightfold | -600,-3700,20,20,-2 / 12 | Fungi small, chalky and evenly spread | In stands, soft light from within (now `GreatFungus`, `great_fungus.gdshader`) | fixed |
| 21 | Nightfold | -1200,-3640,15,90,0 / 12 | Nothing stood out in the distance | 7 in 100 fungi are giants, pale mist behind them | fixed |
| 22 | Candlewake's and Stillreed's lakes | 640,150,20,125,-3 / 12 | Trees standing out in deep water | Drowned trees only where it is under 2 m deep | fixed |

## Air and the great wave
| # | Place | Camera | What looked bad | What was done | Status |
|---|---|---|---|---|---|
| 23 | Everfall | -900,-2500,6,30,0 / 12 | Haze turned everything one orange | Cooler, thinner air | fixed |
| 24 | The Unfallen | -180,-3300,30,180,8 / 18.3 | The wave went brown at dusk | Keeps its water's colour (`ember`) | fixed |
| 25 | The Unfallen | 900,-3300,40,140,6 / 23 | Flat pale green at night | Calmer glow, swells show | fixed |
| 26 | The Unfallen | 1480,-4000,12,180,-3 / 12 | A straight white stripe down its end | Spray in gusts, torn foam | fixed; a thin lit edge at dusk |
| 27 | The Unfallen | -180,-3300,30,180,8 / 12 | Its back like combed hair | Threads run together from 350 m on (`comb`), wide swells | fixed |

## The second round
| # | Place | Camera | What looked bad | What was done | Status |
|---|---|---|---|---|---|
| 28 | Cliffs by Stillreed | 760,-3000,20,180,-2 / 12 | Blotches like camouflage on the big faces | From afar only the rock's colour is taken from its photo; beds and gullies draw the face (`terrain_pbr`) | fixed |
| 29 | East of the wave | 760,-3000,20,180,-2 / 12 | The ridge ends in a sheer straight wall | Low ground where the wave's end comes down; an old baked way had held the wall up | fixed |
| 30 | The Unfallen | 760,-3000,20,180,-2 / 12 | Drops beside it like hard glass balls | From afar torn and pale, no dark skin or hard light | fixed |
| 31 | Saltmirror | 1100,-3000,10,-20,0 / 12 | Smooth grey mesas like dough | Buttes with bays, a ledge and an uneven top | fixed; plain cones from very far |
| 32 | Saltmirror | 1480,-4000,12,180,-3 / 23 | The moon glares white on the salt | The film is rougher and less of a mirror by night | fixed |
| 33 | Sky by Nevertide and the Shore | 1900,-3900,25,40,-4 / 12 | A horizon cloud with a dead straight side | Cured by PR 352; still cut off in opengl3 pictures only, whole in Vulkan, which the game uses | fixed |
