shader_type spatial;
// The fallen tree on the climb. COLOR.r how deep in a furrow, COLOR.g worn through to the wood by
// boots. UV metres along it, metres round it.
render_mode cull_back;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
varying vec3 v_n;

void vertex() {
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 bent = UV + 0.10 * (texture(noise_tex, UV * 0.37).rg - 0.5);
	vec4 plate = texture(noise_tex, bent * vec2(0.30, 0.85));
	vec4 fine = texture(noise_tex, bent * vec2(2.1, 3.7));
	vec4 broad = texture(noise_tex, UV * 0.07 + 0.3);
	float crack = max(COLOR.r, smoothstep(0.58, 0.70, plate.g));
	// and across: bark breaks into plates a hand long
	float over = abs(fract(UV.x * 5.5 + plate.b * 1.7 + 3.0 * floor(UV.y * 9.0 + plate.r * 1.5) * 0.37) - 0.5);
	crack = max(crack, 0.8 * smoothstep(0.07, 0.02, over) * smoothstep(0.35, 0.55, fine.b));
	vec3 c = mix(vec3(0.17, 0.135, 0.105), vec3(0.34, 0.29, 0.235), fine.g * 0.7 + broad.r * 0.3);
	c = mix(c, vec3(0.028, 0.020, 0.016), crack * 0.9);
	c = mix(c, vec3(0.36, 0.37, 0.31), smoothstep(0.62, 0.75, texture(noise_tex, UV * 0.5 + 0.6).g) * 0.35 * (1.0 - crack));       // lichen
	// moss in cushions, from the top down, thinning out into single tufts
	float moss = v_n.y * 0.46 + texture(noise_tex, UV * vec2(0.42, 0.55) + 0.2).g * 0.75 + (texture(noise_tex, UV * 1.7).g - 0.5) * 0.5 - 0.25;
	moss = smoothstep(0.30, 0.52, moss + (texture(noise_tex, UV * 6.1).g - 0.5) * 0.45);
	c = mix(c, mix(vec3(0.055, 0.075, 0.020), vec3(0.17, 0.19, 0.055), fine.g), moss * (1.0 - COLOR.g) * 0.92);
	// the path: grey wood, long splits in it, a shine of boot leather
	float grain = texture(noise_tex, UV * vec2(0.06, 2.6)).g;
	float split = smoothstep(0.70, 0.78, texture(noise_tex, UV * vec2(0.05, 1.3) + 0.2).g);
	vec3 wood = mix(vec3(0.20, 0.155, 0.115), vec3(0.46, 0.39, 0.30), grain) * (1.0 - 0.7 * split);
	c = mix(c, wood, smoothstep(0.35, 0.65, COLOR.g + (fine.b - 0.5) * 0.4));
	if (COLOR.b > 0.5) {
		float ring = 0.5 + 0.5 * sin(UV.x * 210.0 + 4.0 * texture(noise_tex, vec2(UV.y * 0.16, UV.x)).g);
		float check = smoothstep(0.10, 0.02, abs(fract(UV.y * 0.9 + 0.2) - 0.5) * (0.4 + 3.0 * UV.x));
		c = mix(vec3(0.17, 0.12, 0.075), vec3(0.40, 0.30, 0.19), ring) * (0.7 + 0.4 * smoothstep(0.0, 0.18, UV.x)) * (1.0 - 0.75 * check);
	}
	float hgt = (fine.g * 0.006 - crack * 0.016) * (1.0 - COLOR.g) + grain * 0.004 * COLOR.g;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	float near = 1.0 - smoothstep(6.0, 22.0, length(VERTEX));
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2) * near, det));
	v_paint = broad.g;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
