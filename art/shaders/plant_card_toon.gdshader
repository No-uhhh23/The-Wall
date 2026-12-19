shader_type spatial;
// The Wall: the same leaf cards with the outpost's toon light
// (the Wallwood, town trees and bushes).
render_mode cull_disabled, depth_draw_opaque, world_vertex_coords;

#define PLANT_TOON
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/plant_card_body.gdshaderinc"
