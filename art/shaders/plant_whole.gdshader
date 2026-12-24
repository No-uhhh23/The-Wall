shader_type spatial;
// The Wall: the far trees of the land beyond, trunk and leaves in one piece.
// See include/plant_card_body.gdshaderinc and PlantMesh.whole().
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#define PLANT_WHOLE
#include "res://art/shaders/include/plant_card_body.gdshaderinc"
