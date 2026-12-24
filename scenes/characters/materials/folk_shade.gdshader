shader_type spatial;
// What throws the shadow of somebody more than 10 m away (scripts/characters/far_folk.gd): seen by the sun only.
// UV2 y and CUSTOM1 r as in finery.gdshader, so the hem's shadow moves with the hem.
render_mode unshaded;

#include "res://scenes/characters/materials/finery_sway.gdshaderinc"

void vertex() {
	finery_sway(VERTEX, NORMAL, UV2.y, CUSTOM1.r, MODEL_MATRIX, TIME);
}
