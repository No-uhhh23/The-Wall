shader_type spatial;
// Leaves, petals, curtains: seen from both sides, light comes through, a breath of air moves them.
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "res://art/shaders/include/lily_house.gdshaderinc"
#include "res://art/shaders/include/lily_vertex.gdshaderinc"

void vertex() {
	unpack(COLOR, CUSTOM0, CUSTOM1, CUSTOM2);
	v_way = (VIEW_MATRIX * MODEL_MATRIX * vec4(unoct(CUSTOM1.zw), 0.0)).xyz;
	float t = TIME * 0.9 + VERTEX.x * 2.1 + VERTEX.z * 1.7;
	VERTEX += vec3(sin(t) + 0.5 * sin(t * 2.3 + VERTEX.y * 3.0), 0.35 * sin(t * 1.4 + 2.0), cos(t * 0.8 + 1.0)) * 0.006 * v_own.y;
}

void fragment() {
	vec4 rel = texture(relief, vec3(UV, v_layer));
	vec3 col = texture(surfaces, vec3(UV, v_layer)).rgb * v_tint;
	vec3 n = normalize(NORMAL);
	vec3 fine = perturbed(n, VERTEX, UV, rel.xy * 2.0 - 1.0);
	vec3 way = normalize(v_way);
	float through = clamp(-dot(fine, way), 0.0, 1.0);
	vec3 lit = baked(n, fine, way) * (0.78 + 0.44 * rel.b);
	EMISSION = col * lit * (1.0 + 0.45 * through) + col * v_own.x * v_own.x * glow_level * glow_tint * (0.82 + 0.18 * sin(TIME * 0.8 + v_way.x * 3.0));
	ALBEDO = col;
	NORMAL = fine;
	ROUGHNESS = 1.0;
}

void light() {
	float shade = smoothstep(0.2, 0.8, ATTENUATION);
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (clamp(d, 0.0, 1.0) + 0.55 * clamp(-d, 0.0, 1.0)) * shade;
}
