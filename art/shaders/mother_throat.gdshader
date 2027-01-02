shader_type spatial;
// Behind the Leafmother's mask (mother_body.gd): black at the rim, the heat deep in the middle, folds running down into it.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float heat : hint_range(0.0, 1.5) = 0.0;
varying vec3 v_p;
void vertex() { v_p = VERTEX * 2.0; }
#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float a = atan(v_p.y, v_p.x);
	float fold = abs(sin(a * 7.0 + sn_noise(v_p.xy * 3.0) * 5.0));
	float d = length(v_p.xy * vec2(1.15, 0.95) - vec2(0.0, -0.08)) + (fold - 0.5) * 0.16;
	float core = smoothstep(0.62, 0.05, d);
	ALBEDO = vec3(0.035, 0.016, 0.010) * (0.5 + fold);
	ROUGHNESS = 0.45;
	SPECULAR = 0.3;
	EMISSION = (vec3(0.42, 0.055, 0.006) * core + vec3(1.0, 0.34, 0.06) * pow(core, 3.0) * 1.3 + vec3(1.0, 0.72, 0.32) * pow(core, 9.0) * 1.8) * heat * (0.55 + 0.45 * fold);
}
}
