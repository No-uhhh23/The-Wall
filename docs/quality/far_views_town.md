# Far views: the town, the Wall, the climb and the view off the cliff
33 of the 100 things that looked bad from a distance (Noah, Dec 24). Camera: x, z, height above the ground (`=` absolute), where it looks.
Pictures: `tests/town_far_shots.gd` (true colours, options at its top); "vista" means `tests/vista_zoom_shots.gd`.
Not counted: speckled cloud edges (one frame of a dither that FSR 2 averages in the game). Faults on the new mountaintop went to the threads that own it.

| # | Place | Camera | What looked bad | What was done | State |
|---|---|---|---|---|---|
| 1 | Heart Tree plaza from a roof | 0,-150,28 looking south | Paving turns to a white, glaring sheet past 40 m | Far stones drawn stone by stone in the near ones' own colours, blending into their average before they flicker | fixed |
| 2 | Streets and the main road from above | 0,10,28 north | Same white ribbons; every road brighter than the houses | As 1; worn and stained stretches some metres wide | fixed |
| 3 | Duel ring | -120,-80,28 east | White disc in the middle of the meadow | As 1 | fixed (still plain) |
| 4 | Meadows | 0,10,28 north | Flat green felt once the blades end | Tussocks, damp hollows, seed heads and flower drifts past the blades (turf_paint tp_afar) | fixed |
| 5 | Steep bank by the watchtower | 250,30,3 north-west | Grass texture smeared down the slope | As 4; no blades grow on it still | better |
| 6 | Wall, ledges | 0,10,28 north | Chalk-white lines along every ledge | Dark soil and moss on what faces up, weaker rim light | fixed |
| 7 | Wall, sloping ledges | 0,10,28 north, right | Saw-tooth stairs: ledge tops thinner than the mesh | Ledge tops slope back over two rows of the mesh | fixed |
| 8 | Wall's outer ends | 200,20,40 north-west | A comb of thin spikes against the sky | Breaks into great shoulders where it turns away | fixed |
| 9 | Foot of the Wall | 0,10,28 north, noon | Hard line: hazy woods against crisp black rock | The scene's own haze at the Wall's foot, thinning upwards | fixed |
| 10 | Foot of the Wall at dawn | same, 06:30 | The same line glows orange | The haze takes the low sun too | fixed |
| 11 | Wall at night | same, 23:00 | A pale blue sheet, brighter than the town | Sinks with the night | fixed |
| 12 | The fissure | 0,-120,14 north | A pale tan wedge leaning on the rock | Dark inside seen from town, opens up as you walk in | fixed |
| 13 | Side ridges, colour | -120,-80,28 east | Brown, like another place's cliffs set against the Wall | Kin of the Wall's rock | fixed |
| 14 | Side ridges, shape | same | A row of separate stumps | Grown into each other, uneven heights | fixed |
| 15 | Ridge ends from the climb | -140,75,=-40 yaw 60 | A cut slab hanging in the air beside the cliff | A foot of rock down the cliff | fixed |
| 16 | Sun at dusk | 0,42,3 yaw 150, 18:24 | A white ball some 30 degrees wide | A sun of some 4 degrees with a glow round it (also beyond the Wall) | fixed |
| 17 | Land below, sides | -60,38,2.2 west | An upright seam: fine land against bare white lumps | Fine land runs on until the plateau hides its edge | fixed |
| 18 | Land below, sides, height | same | The two lands did not meet in height | As 17 | fixed |
| 19 | Far forests | 0,42,2 south, down | Dark stains on the hills | Drawn as crowns with a sunny side | fixed |
| 20 | Trees through the telescope | vista, bearing -26, fov 12 | Flat one-colour cut-outs (Noah's note) | Frayed crowns, boughs, light and shade | fixed |
| 21 | Firs below | vista, bearing -26, fov 12 | Bare trunk the whole height, few tiers | New fir | fixed |
| 22 | Floating islands, colour | 0,42,2 south, down | Neon green discs | Dried colours, woods on top | fixed |
| 23 | Floating islands, shape | same | Flat as coins | Hills, crags, torn lips; the dry ones are mesas | fixed |
| 24 | Island waterfalls | same | Ruler-straight sticks | A stream that frays into veils and mist | fixed |
| 25 | Crystals, shape | vista, bearing 20 | Plain cones | Uneven quartz points | fixed |
| 26 | Crystals, footing | same | Hanging in the air with cut-off feet | Seated on the finer land | fixed |
| 27 | Crystals, colour | same | Washed out white | Own colours, sun and sky light | fixed |
| 28 | Lakes below | vista, bearing 20 | Flat teal with repeating ripples | Sky in them, larger ripples, glint | fixed |
| 29 | Climb, the face | -230,110,=-20 yaw -60, 17:00 | Smooth wavy bands of colour, like planed wood | Rebuilt by the climb's own thread, "Refurbish the prologue, climb and opening story" | handed over |
| 30 | Climb, waterfall | -135,110,=-40 north | A white stick, cut through by rocks | Body wanders, frays, clear of the rock | fixed |
| 31 | Climb, the spring | same | A round black ball stuck on the face | Rebuilt by the climb's own thread, "Refurbish the prologue, climb and opening story" | handed over |
| 32 | Climb, firs and bushes | -140,75,=-40 yaw 60 | Smooth stacked cones, pale green lumps | Rebuilt by the climb's own thread, "Refurbish the prologue, climb and opening story" | handed over |
| 33 | Frost Teeth from the edge | -60,38,2.2 west | White cloud on white snow: one white mess | Rock shows between the snow there since 17; the clouds themselves unchanged | better |
