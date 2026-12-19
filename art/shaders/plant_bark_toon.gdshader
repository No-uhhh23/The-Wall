shader_type spatial;
// The Wall: the same bark with the outpost's toon light.
render_mode cull_back, depth_draw_opaque, world_vertex_coords;

#define PLANT_TOON
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/plant_bark_body.gdshaderinc"
