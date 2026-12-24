shader_type spatial;
// The Wall: textured surfaces for the outpost (stone, planks, shingles,
// cobbles, thatch, plaster, brick, flagstones, slate). Same soft toon light
// as art/shaders/toon_soft, plus a procedural pattern drawn from the mesh UVs,
// which the town builder writes in metres (so a 0.4 m stone is 0.4 m on every
// wall). The pattern also bumps the normal a little, so the toon terminator
// breaks along the joints and the surface reads as hand-made, not flat.
//
// pattern: 0 plain, 1 masonry, 2 planks, 3 shingles, 4 cobbles, 5 thatch,
//          6 plaster, 7 brick, 8 flagstones, 9 slate, 10 log ends / rings,
//          11 leaded glass (diamond lattice; sky reflection by day, emission glows behind)
//          12 one dressed block: no joints, the real edges are in the mesh
//          (TownMesh.hewn; UV.x / 100, rounded down, is the block's number)
// Stone with `hewn` on (walls, cobbles, flagstones, single blocks; all but the
// column drums) reads hand carved stones from art/textures/stone, made by
// tools/sculpt/stonework.py. TownMats.carve picks the sheet.
render_mode cull_back, depth_draw_opaque;

#include "res://scenes/outpost/materials/town_surface.gdshaderinc"
