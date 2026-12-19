// How coat tails, capes and loose hair move: see cloth_flow.gdshaderinc.
// CUSTOM1.r says how freely a point hangs (0 sewn on .. 0.45 hem).
// move_speed (0..1) is still set by CharacterLook; ClothDriver does the rest.
instance uniform float move_speed : hint_range(0.0, 2.0) = 0.0;

#include "res://scenes/characters/materials/cloth_flow.gdshaderinc"

vec3 finery_sway(vec3 v, vec3 n, float hang, mat4 model, float t) {
	return cloth_flow(v, n, hang / 0.45, model, t, 1.0);
}
