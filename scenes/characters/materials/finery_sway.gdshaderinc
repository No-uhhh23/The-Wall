// How coat tails, capes and loose hair move: see cloth_flow.gdshaderinc.
// CUSTOM1.r: metres of cloth hanging free at this point. UV2.y: the surface
// pattern + 16 * what hangs there (0 loose, 1 skirt, 2 cape).

#include "res://scenes/characters/materials/cloth_flow.gdshaderinc"

void finery_sway(inout vec3 v, inout vec3 n, float tag, float free, mat4 model, float t) {
	cloth_flow(v, n, floor((tag + 0.5) / 16.0), free, vec2(-1.0), model, t);
}
