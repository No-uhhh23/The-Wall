shader_type spatial;
// The heart in Moonfall: a thing of glassy flesh with the light of a moon in it. `beat` 0..1 comes from hatch_body.gd, slow and soft.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 light : source_color = vec3(0.56, 0.74, 1.0);
uniform float beat : hint_range(0.0, 1.0) = 0.0;
uniform float lit : hint_range(0.0, 2.0) = 1.0;
uniform float dead : hint_range(0.0, 1.0) = 0.0;
varying vec3 v_o;
void vertex() {
	v_o = CUSTOM0.xyz;
	VERTEX += NORMAL * 0.05 * beat * (0.6 + 0.4 * sin(v_o.y * 4.0));
}
#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float cav = COLOR.r;
	float n = sn_fbm(v_o.xy * 3.0 + v_o.z * 2.0);
	float vein = smoothstep(0.05, 0.01, abs(sn_noise(v_o.xy * 5.0 + v_o.z * 4.0) - 0.5));
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(vec3(0.30, 0.20, 0.32), vec3(0.12, 0.12, 0.22), n) * mix(1.0, 0.5, vein);
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	float core = pow(face, 1.6) * (0.55 + 0.6 * n);
	EMISSION = light * (core * 1.1 + vein * 0.9 + 0.12 + 0.4 * smoothstep(0.5, 0.1, cav)) * lit * (0.62 + 0.38 * beat) * (1.0 - dead);
	}
}
