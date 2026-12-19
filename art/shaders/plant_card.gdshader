shader_type spatial;
// The Wall: leaves, needles, ferns, grass and flowers in the land beyond.
// See include/plant_card_body.gdshaderinc and include/plant_motion.gdshaderinc.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#include "res://art/shaders/include/plant_card_body.gdshaderinc"
