shader_type spatial;
// The nearest of those who ran, standing half out of the wall of the road
// (scripts/beyond/unfallen/unfallen_runners.gd). They have become what holds
// them: deep still water with that afternoon's light along every edge.
render_mode cull_back, fog_disabled, shadows_disabled, specular_disabled, diffuse_lambert;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 old_day : source_color = vec3(1.0, 0.64, 0.27);
uniform vec3 old_high : source_color = vec3(1.0, 0.86, 0.56);
uniform vec3 water : source_color = vec3(0.07, 0.42, 0.44);
uniform vec3 water_deep : source_color = vec3(0.02, 0.13, 0.20);

varying vec3 v_world;
varying vec3 v_normal;
varying vec3 v_at;

void vertex() {
	v_at = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_world);
	float thread = texture(noise_tex, vec2(v_at.z * 0.55 + v_at.x * 0.4, v_at.y * 0.13)).r;
	float fine = texture(noise_tex, vec2(v_at.z * 1.9 + v_at.x, v_at.y * 0.5)).g;
	n = normalize(n + (vec3(thread, fine, thread * fine) - 0.45) * 0.22);
	float facing = clamp(dot(n, v), 0.0, 1.0);
	vec3 lit = mix(water_deep * 1.5, water * 0.8, smoothstep(0.35, 0.75, thread) * 0.7 + 0.2 * fine);
	// The light of the road falls from above and out of the walls.
	lit += old_day * (0.07 + 0.42 * smoothstep(-0.1, 1.0, n.y)) * (0.75 + 0.5 * fine);
	lit += old_high * pow(1.0 - facing, 2.0) * 0.80;
	lit += old_high * smoothstep(0.90, 0.99, dot(reflect(-v, n), normalize(vec3(0.0, 1.0, 0.25)))) * 0.35;
	// Feet go back into the ground's shade.
	lit *= mix(0.55, 1.0, smoothstep(0.0, 0.5, v_at.y));
	ALBEDO = vec3(0.0);
	EMISSION = lit;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
