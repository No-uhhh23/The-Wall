# The round world: the critic's scores
Scored from pictures alone against Tears of the Kingdom and Elden Ring; 8 is the goal. Views are fixed in `tools/rim/critic_round.sh` (don't change them).
Air pictures (Vulkan) count for haze, light, water and cloud; foot pictures (opengl3) for shapes and planting only: their black leaves, dither and black water are not faults.
A round is taken when a builder has merged a real improvement. The whole is a judgement, not the average: the weakest area holds it down.
Each round from 2 on adds a spot or two that is not in the set, so nothing is tuned for the set alone.

| Round | main | Cliffs, mountains | Light, haze | Lakes, shores | Falls | Cloud sea | Tundra | Desert | Headlands | Volcano | Whole |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 0a76efca | 5 | 5 | 5 | 5 | 6 | 4 | 6 | 6 | 4.5 | **5.5** |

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
