shader_type spatial;
// The Wall: trunks, branches, roots and logs in the land beyond.
// See include/plant_bark_body.gdshaderinc.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#include "res://art/shaders/include/plant_bark_body.gdshaderinc"
