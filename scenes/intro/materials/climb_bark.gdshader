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

void fragment() {
	vec4 plate = texture(noise_tex, UV * vec2(0.11, 0.55));
	vec4 fine = texture(noise_tex, UV * vec2(0.9, 3.1));
	vec4 broad = texture(noise_tex, UV * 0.07 + 0.3);
	float crack = max(COLOR.r, smoothstep(0.60, 0.72, plate.g));
	vec3 c = mix(vec3(0.17, 0.135, 0.105), vec3(0.34, 0.29, 0.235), fine.g * 0.7 + broad.r * 0.3);
	c = mix(c, vec3(0.028, 0.020, 0.016), crack * 0.9);
	c = mix(c, vec3(0.36, 0.37, 0.31), smoothstep(0.62, 0.75, texture(noise_tex, UV * 0.5 + 0.6).g) * 0.35 * (1.0 - crack));       // lichen
	float moss = smoothstep(0.45, 0.66, broad.g * 0.55 + v_n.y * 0.42 + (fine.r - 0.5) * 0.25);
	c = mix(c, mix(vec3(0.055, 0.075, 0.020), vec3(0.17, 0.19, 0.055), fine.g), moss * (1.0 - COLOR.g) * 0.92);
	// the path: grey wood, long splits in it, a shine of boot leather
	float grain = texture(noise_tex, UV * vec2(0.06, 2.6)).g;
	float split = smoothstep(0.70, 0.78, texture(noise_tex, UV * vec2(0.05, 1.3) + 0.2).g);
	vec3 wood = mix(vec3(0.20, 0.155, 0.115), vec3(0.46, 0.39, 0.30), grain) * (1.0 - 0.7 * split);
	c = mix(c, wood, smoothstep(0.35, 0.65, COLOR.g + (fine.b - 0.5) * 0.4));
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
}
