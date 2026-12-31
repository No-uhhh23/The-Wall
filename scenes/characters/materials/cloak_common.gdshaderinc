// Cloth motion shared by every cloak: see cloth_flow.gdshaderinc. The sheet
// hangs from the shoulders (UV.y 0) to the hem (UV.y 1).

uniform float stiffness = 1.0;      // plate barely moves
uniform float flutter = 1.0;
uniform float cloth_length = 1.0;   // metres

#include "res://scenes/characters/materials/cloth_flow.gdshaderinc"

void cloak_sway(inout vec3 v, inout vec3 n, vec2 uv, mat4 model, float t) {
	float y = clamp(uv.y, 0.0, 1.0);
	float free = y * y / (y + 0.15) * cloth_length / sqrt(stiffness);
	v += n * (sin(t * 1.3 + uv.x * 6.0) * 0.012 + sin(t * 2.3 + uv.x * 14.0 + y * 5.0) * 0.006) * y * flutter / stiffness;
	cloth_flow(v, n, 2.0, free, uv, model, t);
}
