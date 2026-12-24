shader_type spatial;
// town_surface.gdshader for many materials in one draw: TownMesh joins the stone, wood, plaster and tiles of a house,
// and every vertex says what it is made of. A house of 15 surfaces is one draw, and looks the same.
render_mode cull_back, depth_draw_opaque;

#define MANY
#include "res://scenes/outpost/materials/town_surface.gdshaderinc"
