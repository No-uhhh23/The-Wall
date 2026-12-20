// Lily's skin: smooth, fair and warm. Her face is apothecary_face.gdshader.
shader_type spatial;

uniform vec3 tint : source_color = vec3(1.0, 0.855, 0.765);
uniform float creases = 1.0;   // 0 for her hands: there COLOR.a is not the sculpted shade

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void fragment() {
	v_paint = 0.5;
	ALBEDO = tint * mix(vec3(0.86, 0.66, 0.62), vec3(1.0), max(smoothstep(0.1, 0.8, COLOR.a), 1.0 - creases));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
