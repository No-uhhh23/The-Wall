shader_type spatial;
// The Wall: the same far trees with the outpost's toon light.
render_mode cull_disabled, depth_draw_opaque, world_vertex_coords;

#define PLANT_TOON
#define PLANT_WHOLE
#define TOON_RIM_SOME   // the bark has it, the leaves do not (plant_card_toon)
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/plant_card_body.gdshaderinc"
