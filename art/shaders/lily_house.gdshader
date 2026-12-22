shader_type spatial;
// Everything solid in Lily's house, one material for a whole floor.
render_mode ambient_light_disabled, specular_disabled;
#include "res://art/shaders/include/lily_house.gdshaderinc"
#include "res://art/shaders/include/lily_vertex.gdshaderinc"

void vertex() {
	unpack(COLOR, CUSTOM0, CUSTOM1, CUSTOM2);
	v_way = (VIEW_MATRIX * MODEL_MATRIX * vec4(unoct(CUSTOM1.zw), 0.0)).xyz;
}

void fragment() {
	vec4 rel = texture(relief, vec3(UV, v_layer));
	vec3 col = texture(surfaces, vec3(UV, v_layer)).rgb * v_tint;
	vec3 n = normalize(NORMAL);
	vec3 fine = perturbed(n, VERTEX, UV, rel.xy * 2.0 - 1.0);
	float gloss = clamp(rel.a * v_own.z, 0.0, 1.0);
	bool metal = v_layer > METAL - 0.5 && v_layer < METAL + 0.5;
	vec3 way = normalize(v_way);
	vec3 lit = baked(n, fine, way) * (0.72 + 0.56 * rel.b);
	vec3 world_r = transpose(house_basis) * (INV_VIEW_MATRIX * vec4(reflect(-VIEW, fine), 0.0)).xyz;
	float f = pow(1.0 - clamp(dot(fine, VIEW), 0.0, 1.0), 5.0);
	vec4 r = reflected(world_r, metal ? 2.0 + 2.5 * (1.0 - gloss) : 5.5 - 4.0 * gloss);
	vec3 mirror = r.rgb * lamp_light + r.a * sky_light;
	float hot = pow(max(dot(reflect(-VIEW, fine), way), 0.0), mix(12.0, 90.0, gloss)) * gloss;   // the lamp itself, on polish
	vec3 seen = col * lit;
	if (metal) {
		seen = col * (lit * 0.35 + mirror * 1.5 + lit * hot * 5.0) + f * mirror * 0.4;
	} else {
		seen += (mirror * (0.03 + 0.45 * f) + lit * hot * 0.55) * gloss;
	}
	float beat = 1.0 - v_own.y * 0.65 * (0.5 + 0.5 * sin(TIME * (0.9 + 1.7 * fract(v_own.y * 7.31)) + v_own.y * 91.0));
	seen += col * v_own.x * v_own.x * glow_level * beat * glow_tint;
	ALBEDO = col;
	NORMAL = fine;
	ROUGHNESS = 1.0;
	EMISSION = seen;
}

void light() {
	// only the sun and the moon reach in; every lamp is in the bake
	float shade = smoothstep(0.2, 0.8, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * clamp(dot(NORMAL, LIGHT) * 1.15 + 0.05, 0.0, 1.0) * shade;
}
