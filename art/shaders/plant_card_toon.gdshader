shader_type spatial;
// The Wall: the same leaf cards with the outpost's toon light
// (the Wallwood, town trees and bushes).
render_mode cull_disabled, depth_draw_opaque, world_vertex_coords;

#define PLANT_TOON
#define TOON_NO_RIM   // a leaf card has its crown's normal: whole boughs turned pale and flat
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/plant_card_body.gdshaderinc"
