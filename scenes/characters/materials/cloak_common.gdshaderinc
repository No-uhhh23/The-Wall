// Cloth motion shared by every cloak. CharacterLook sets move_speed (0..1)
// each frame; the cloak streams back when running and drifts in a breeze.

uniform float move_speed = 0.0;
uniform float stiffness = 1.0;
uniform float flutter = 1.0;

#include "res://scenes/characters/materials/cloth_flow.gdshaderinc"

// The sheet hangs from the shoulders (UV.y 0) to the hem (UV.y 1). Its swing,
// ripples and leg clearance come from cloth_flow (ClothDriver feeds it);
// stiffness and flutter keep each class's character (plate barely moves).
vec3 cloak_sway(vec3 v, vec3 n, vec2 uv, mat4 model, float t) {
	float side = uv.x * 2.0 - 1.0;
	float w = pow(clamp(uv.y, 0.0, 1.0), 1.5);
	// A little life even standing still in no wind.
	v.z += w * (sin(t * 1.3 + side * 3.0) * 0.012 + sin(t * 2.3 + side * 7.0 + uv.y * 5.0) * 0.006) * flutter / stiffness;
	return cloth_flow(v, n, clamp(uv.y, 0.0, 1.0), model, t, stiffness);
}
