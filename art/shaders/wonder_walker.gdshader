shader_type spatial;
// The Long Walker (scripts/wonders/kinds/long_walker.gd): hide like wet bark,
// nearly black. It comes and goes grain by grain, like something seen in fog.
// COLOR.r = openness.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float fade : hint_range(0.0, 1.0) = 1.0;
varying vec3 v_o;

void vertex() { v_o = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); }

void fragment() {
	float g = sn_noise(vec2(atan(v_o.x, v_o.z) * 4.0, v_o.y * 0.35));
	float f = sn_noise(vec2(atan(v_o.x, v_o.z) * 13.0, v_o.y * 1.3));
	vec3 c = mix(vec3(0.020, 0.018, 0.020), vec3(0.085, 0.075, 0.070), g * 0.6 + f * 0.4);
	ALBEDO = c * mix(0.4, 1.0, COLOR.r);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA = fade > 0.999 ? 1.0 : step(fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))), fade * 0.999);
}
