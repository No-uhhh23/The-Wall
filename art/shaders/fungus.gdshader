shader_type spatial;
// Mushrooms of the outpost: a dry, fibrous skin that is darkest at the crown and cracks open toward the
// hem, true gills underneath, and a light in the gills that only the night brings out.
render_mode cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
global uniform float night_amount;
uniform vec3 crown : source_color = vec3(0.23, 0.155, 0.105);
uniform vec3 hem : source_color = vec3(0.58, 0.47, 0.34);
uniform vec3 gill : source_color = vec3(0.60, 0.50, 0.38);
uniform vec3 glow : source_color = vec3(0.30, 0.52, 0.46);
uniform float glow_strength = 0.8;
uniform float scale = 1.0;          // of the pattern: 1 for one the size of a plate
uniform float gills = 60.0;         // lines to a metre round the hem
uniform float kinds = 0.0;          // how much one differs from the next
varying vec3 v_w;
varying vec3 v_wn;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_wn);
	float under = smoothstep(0.05, -0.2, n.y);
	vec2 p = v_w.xz / scale;
	float fine = sn_noise(p * 46.0 + v_w.y / scale * 31.0);
	float broad = sn_noise(p * 9.0 + v_w.y / scale * 6.0);
	float kind = sn_noise(floor(v_w.xz * 1.1) * 3.7 + 0.5) * kinds;
	vec3 top = mix(crown, vec3(0.27, 0.22, 0.18), kind);
	vec3 low = mix(hem, vec3(0.55, 0.47, 0.37), kind);
	float open = smoothstep(0.97, 0.45, n.y + (broad - 0.5) * 0.35);
	float flakes = smoothstep(0.42, 0.58, sn_noise(p * 19.0 + v_w.y / scale * 14.0) + (1.0 - open) * 0.45 - open * 0.12);
	vec3 skin = mix(low, top, max(flakes * 0.8, 1.0 - open)) * (0.72 + 0.5 * fine);
	float line = 0.5 + 0.5 * sin(UV.x * gills * 6.2832);
	vec3 below = gill * mix(0.45, 1.05, smoothstep(0.1, 0.8, line)) * (0.85 + 0.25 * broad);
	v_paint = broad;
	ALBEDO = mix(skin, below, under);
	float breath = 0.82 + 0.18 * sin(TIME * 0.7 + v_w.x * 1.3 + v_w.z);
	EMISSION = glow * glow_strength * night_amount * breath * (under * (0.45 + 0.55 * line) + (1.0 - under) * open * (1.0 - flakes) * 0.16);
	ROUGHNESS = mix(0.85, 0.7, under);
	SPECULAR = 0.12;
}      // FIRST_PASS
}
