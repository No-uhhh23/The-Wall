# The round world: the critic's scores
Scored from pictures alone against Tears of the Kingdom and Elden Ring; 8 is the goal. Views are fixed in `tools/rim/critic_round.sh` (don't change them).
Air pictures (Vulkan) count for haze, light, water and cloud; foot pictures (opengl3) for shapes and planting only: their black leaves, dither and black water are not faults.
A round is taken when a builder has merged a real improvement. The whole is a judgement, not the average: the weakest area holds it down.
Each round from 2 on adds a spot or two that is not in the set, so nothing is tuned for the set alone.

| Round | main | Cliffs, mountains | Light, haze | Lakes, shores | Falls | Cloud sea | Tundra | Desert | Headlands | Volcano | Whole |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 0a76efca | 5 | 5 | 5 | 5 | 6 | 4 | 6 | 6 | 4.5 | **5.5** |
| 2 | 8639e43 cliffs, light; 055dfe25 water, cloud; 11fb93e2 regions | 7 | 6 | 7 | 6.5 | 6.5 | 6 | 7 | 6.5 | 6 | **6.5**, but 5.5 as merged (green cliffs) |
| 3 | 8be74977 falls, cloud | - | - | - | 7.5 | **8** | - | - | - | - | - |
| 4 | d885c979 falls | - | - | - | **8** | - | - | - | - | - | - |
| 5 | 539ce91 (VERSION 22), all | mountains **8**, rim cliffs 6.5 | 7 | **8** | (8) | (8) | 7 | 7 | 6.5 | 6.5 | **7** |
| 6 | 9dc6def cliffs, light, regions | mountains (8), rim cliffs 7 | 7.5 | (8) | (8) | (8) | 7 | 7.5 | 6.5 | 7 | **7** |
| 7 | 9abbaf4 regions | - | - | - | - | - | 7.5 | **8** | 7 | 7 | - |
| 8 | 8bd0684 cliffs, light; 5c8fdff regions | rim cliffs 7.5 | **8** | - | - | - | **8** | - | **8** | 7.5 | - |
| 9 | 74e9751 rim cliffs | **8** | - | - | - | - | - | - | - | - | - |
| 10 | 3fd7fe2, all on one main | **8** | **8** | **8** | **8** | (8) | **8** | **8** | **8** | **8** | **8** |

## Round 1, what costs most
- **Cliffs**: one evenly spaced striped texture on a nearly flat sheet (rimE, fallW): no ledge casts a shadow. Mountains are smooth melted cones with the same stripes at every distance (lake, eastcape). The top edge folds straight into the face, no broken lip.
- **Light**: rock in light and in shade are almost the same value (lake 16h, lakeW 9h); evening is one flat brown wash (fallW).
- **Lakes**: the bank is a smooth ramp with a ruler-clean waterline (lakeW): no stones, wet band or reeds. The far mountains leave no reflection. Bank grass tiles in visible rows.
- **Falls**: the water is a sheet laid on the cliff that fades out in mid air (rimE): no plunge, no spray, no wet rock. The lip is a clean cut.
- **Cloud**: cloud and snow have the same white and the same lumps, so the rim can't be read (south); the horizon is an empty band.
- **Tundra**: one bare white slope with two stones (tundra): nothing to walk to, no drifts, ice or rock breaking through.
- **Volcano**: lava is a disc of even pattern with a cut-out edge that doesn't light its walls (crater); the slopes are bare brown earth with straw, not lava rock (horn, horn_foot).
- **Desert**: dunes are round lumps with no crest or lee side; props are strewn evenly (dunes).
- **Headlands**: best area on foot; the hills behind are plain lumps.

## Round 2 (Dec 24), what costs most
- **Break, came in with the shores merge (055dfe25)**: every rim cliff below height 0 is flat olive green with a straight edge (fallW, rimE). Lakes thread told.
- **Cliffs, mountains**: all the same level stack of beds; yellow-brown outlines and sooty pits along ledges; stretched texture close up (4150,-2150,1.8,-60,8). **Light**: evening is one brown wash (fallW).
- **Lakes**: shore rocks in an even row like a wall; bank above still a smooth ramp with grass in rows; bed swirls like marbling.
- **Falls**: strands hard-edged like cut paper; spray like small grey smoke; blobs of foam before the lip.
- **Cloud**: horizon towers small, equal, crusty; near cloud burnt out at midday.
- **Volcano**: lava streams are bright flat tiles laid on the slope (stream); lake still ends in a cut-out edge; ground reads brown, near black on foot in shade (horn_foot).
- **Tundra**: the glacier valley is good (tun2, 7), the old slope still empty (tundra, 5). **Desert**: mesa skirts end in a hard line with white scratches (dunes); dune crests are waiting for the lead's bake. **Headlands**: big mushroom stems are plain tubes; the hills behind vanish in black.

## Round 3 (Dec 24), falls and cloud only
- **Cloud 8: done.** **Falls**: olive patches beside the lips; two or three equal thin ribbons, no heavy main body or break on a ledge; foam dashes all one size.
- Mountains got more evenly striped, snow in thin level lines (fallW, south). fallW took 178 s to draw in round 2 and 336 s now (rough: other runs beside both): lead asked to check triangles.

## Round 4 (Dec 24), falls only
- **Falls 8, only just: done.** Lakes (merged d2723c14), cliffs and the dunes' crests wait for the lead's bake (terrain VERSION 22), then score them together with light and all foot views.
- Air pictures at 1280x720 are enough and much quicker; two runs side by side fit in memory.

## Round 5 (Dec 24), everything (rimE timed out, not seen; falls and cloud not scored again)
- **Lakes 8: done. Mountains across the lakes 8.** Rim cliffs lost their ledges: soft with blurry patches (fallW). North over the lake at noon is one pale cut-out (1380,-4950). Rock close by is dark and plain.
- **Volcano**: streams still bright rectangles, lake edge cut out, brown slabs in horn. **Headlands**: tube stems, black distance. **Tundra**: waxy ice pillars, plain near snow. **Desert**: grey stains, scratched line under the mesas.
- View south now stands against a rock wall: raised from 14 to 160 m from round 6 on.

## Round 6 (Dec 24)
- **Rim cliffs**: rimE icy blue all over, bricks of one size; blurred stone and speckled snow close by. **Light**: evening and north at noon fixed, shade too blue.
- **Headlands** lowest, unchanged: tube stems, no glow on the ground, black across the water. **Volcano**: stream a flat panel, slabs in horn. **Tundra**: waxy pillars, bits lying on the snow. **Desert**: grey stains.
- fallW drew in 197 s in round 4 and 399 s now (software renderer, same size): lead asked to check the cost.

## Round 7 (Dec 24), regions only
- **Desert 8: done.** **Tundra**: small pieces lie on the snow, pebbles too even. **Headlands**: caps on the skyline are good, near ground of the fixed view empty and unlit, flat blue hillside (-2700,-3900,1.8,150,0). **Volcano**: horn brown clay, slope one even blue-grey.

## Rounds 8 and 9 (Dec 24)
- **Light, tundra, headlands, rim cliffs 8: done.** Left: **volcano 7.5**, only the horn valley (1950,900,30,-70,3, Vulkan): colonnades like flat black fences, no glow on the valley floor.
- Far water had even stripes from the new sun sparks (fallW, rimE, 4750,-1170,520,85,-4,14); lakes thread says fixed in PR 370 (6a1cd47), not yet checked by me.
- Next: when the volcano is merged, the whole of `critic_round.sh` on one main plus 4750,-1170,520,85,-4,14 and head2 -3300,-4300,1.8,-120,0, then the score of the whole.

## Round 10 (Dec 24), the last full look: 8
- Six far and eight foot pictures on 3fd7fe2. The horn valley is now one of the strongest views; the water's stripes are gone.
- Timed out, so not seen again: the crater (8 in round 8) and south (the cloud, 8 in round 3; the cloud's far cut-off was mended since).
- Never judged: the whole game in its own renderer with plants and light together (runs out of memory in the cloud), movement, framerate on a real card.
- What would lift it towards 9: near ground on foot (plain grass on the East Cape, the headland hillside at -2700,-3900 stretched and flat), the pebbly block in fallW, the lava stream's even width.
