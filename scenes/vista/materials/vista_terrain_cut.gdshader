shader_type spatial;
render_mode fog_disabled, cull_back;
// The seam between CliffVista's coarse land and VistaFront's fine one: the only part of either that is cut. A shader
// that cuts holes has to do all its work twice a frame, so the rest of the land does without.
#define CUT_AWAY
#include "res://scenes/vista/materials/vista_terrain_body.gdshaderinc"
