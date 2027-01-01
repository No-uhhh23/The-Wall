shader_type spatial;
// Wind-packed snow lying on the tundra at the rim (rim_strewn.gd). The same whites as the ground it lies
// on (rim_regions.gdshaderinc), so only its shape shows: a bright back, a blue hollow under the lip.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/terrain_common.gdshaderinc"

uniform sampler2D land_height : filter_linear, repeat_disable;   // BeyondRim.height_map
uniform vec2 land_from = vec2(0.0);
uniform vec2 land_size = vec2(1.0);

varying flat vec3 v_lee;
varying vec3 v_w;
varying vec3 v_n;
varying float v_up;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_lee = -normalize(MODEL_MATRIX[2].xyz);       // the undercut side
	v_up = v_w.y - textureLod(land_height, (v_w.xz - land_from + 4.0) / land_size, 0.0).r;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_n);
	// the ground's own colour at this very place
	vec4 wide = texture(noise_tex, vec2(v_w.x * 0.94 + v_w.z * 0.34, v_w.z * 0.94 - v_w.x * 0.34) / 340.0);
	vec4 w = texture(noise_tex, vec2(v_w.x * 0.8 + v_w.z * 0.6, (v_w.z * 0.8 - v_w.x * 0.6) * 2.2) / 44.0);
	vec4 fine = noise4(vec2(v_w.x * 0.8 + v_w.z * 0.6, (v_w.z * 0.8 - v_w.x * 0.6) * 4.0) + v_w.y * 3.0, 5.0);
	float open = smoothstep(0.15, 0.75, COLOR.r);
	vec3 snow = mix(vec3(0.44, 0.58, 0.77), vec3(0.88, 0.905, 0.945), smoothstep(0.30, 0.58, w.g * 0.6 + wide.g * 0.4) );
	snow = mix(snow, vec3(0.88, 0.905, 0.945), smoothstep(0.05, 0.45, v_up));
	snow = mix(vec3(0.42, 0.60, 0.80), snow, max(open * smoothstep(-0.35, 0.45, n.y), 1.0 - smoothstep(0.0, 0.10, v_up)));       // blue where it is hollow
	float lee = smoothstep(0.05, 0.55, dot(n, v_lee)) * smoothstep(0.0, 0.15, v_up);
	snow = mix(snow, vec3(0.40, 0.57, 0.78), lee * 0.75);
	snow *= 0.96 + 0.08 * fine.r;
	float near = 1.0 - smoothstep(25.0, 80.0, length(VERTEX));
	n = normalize(n + vec3(-0.6, 0.0, 0.8) * (fine.g - 0.5) * 0.5 * near);
	n = normalize(mix(vec3(0.0, 1.0, 0.0), n, smoothstep(-0.04, 0.07, v_up)));           // no edge where it meets the ground
	ALBEDO = snow;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.04, 0.07, 0.11);
	AO = mix(0.6, 1.0, max(open, 1.0 - smoothstep(0.0, 0.10, v_up)));
	AO_LIGHT_AFFECT = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}      // FIRST_PASS
}
