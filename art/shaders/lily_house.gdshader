shader_type spatial;
// Everything solid in Lily's house, one material for a whole floor.
render_mode ambient_light_disabled, specular_disabled;
#include "res://art/shaders/include/lily_house.gdshaderinc"

uniform float quiet = 0.0;           // how far every pattern but metal's gives way to its own broad tone (the stores)
uniform float calm_stone = 0.0;      // 1 = big quiet planes in place of a rough hide (the stores)

void vertex() {
	#include "res://art/shaders/include/lily_vertex.gdshaderinc"
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec4 rel = texture(relief, vec3(UV, v_layer));
	float calm = abs(v_layer - STONE) < 0.5 ? calm_stone : 0.0;
	rel.xyz = mix(rel.xyz, vec3(0.5), vec3(calm, calm, calm * 0.7));
	vec3 col = lifted(texture(surfaces, vec3(UV, v_layer), calm * 3.0).rgb * v_tint);
	if (quiet > 0.0 && abs(v_layer - METAL) > 0.5 && v_layer < 29.5) {      // (30 and up were painted for the stores)
		vec3 broad = lifted(textureLod(surfaces, vec3(UV, v_layer), 5.5).rgb * v_tint);
		col = mix(col, broad, quiet);
		rel.xyz = mix(rel.xyz, vec3(0.5), quiet * 0.8);
	}
	if (abs(v_layer - PLASTER) < 0.5) {      // a second, finer coat, so the walls stay crisp up close
		vec2 at = UV * 5.3 + 0.37;
		vec4 grit = textureGrad(relief, vec3(at, v_layer), dFdx(at), dFdy(at));
		rel.xy += (grit.xy - 0.5) * 0.28 * (1.0 - quiet);
		rel.b += (grit.b - 0.5) * 0.35 * (1.0 - quiet);
		col *= 0.97 + 0.06 * grit.b;
	}
	vec3 n = normalize(NORMAL);
	bool metal = v_layer > METAL - 0.5 && v_layer < METAL + 0.5;
	vec3 fine = perturbed(n, VERTEX, UV, (rel.xy * 2.0 - 1.0) * (metal ? 0.45 : 1.0));
	float gloss = clamp(rel.a * v_own.z, 0.0, 1.0);
	vec3 way = normalize(v_way);
	vec3 lit = baked(n, fine, way) * (0.72 + 0.56 * rel.b);
	lit = tamed(lit);
	vec3 world_r = transpose(house_basis) * (INV_VIEW_MATRIX * vec4(reflect(-VIEW, fine), 0.0)).xyz;
	float f = pow(1.0 - clamp(dot(fine, VIEW), 0.0, 1.0), 5.0);
	vec4 r = reflected(world_r, metal ? 2.0 + 2.5 * (1.0 - gloss) : 5.5 - 4.0 * gloss);
	vec3 mirror = r.rgb * lamp_light + r.a * sky_light;
	float hot = pow(max(dot(reflect(-VIEW, fine), way), 0.0), mix(12.0, 90.0, gloss)) * gloss;   // the lamp itself, on polish
	vec3 seen = col * lit;
	if (metal) {
		vec3 shine = mix(col, vec3(dot(col, vec3(0.4, 0.45, 0.15))) * vec3(1.32, 0.96, 0.66), 0.55);
		seen = shine * (lit * 0.45 + mirror * 1.6 + lit * hot * 3.5) + f * mirror * 0.4;
	} else {
		seen += (mirror * (0.03 + 0.45 * f) + lit * hot * 0.55) * gloss;
	}
	float beat = 1.0 - v_own.y * 0.65 * (0.5 + 0.5 * sin(TIME * (0.9 + 1.7 * fract(v_own.y * 7.31)) + v_own.y * 91.0));
	seen += col * v_own.x * glow_level * beat * glow_tint;
	ALBEDO = col;
	NORMAL = fine;
	ROUGHNESS = 1.0;
	EMISSION = seen;
}      // FIRST_PASS
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// only the sun and the moon reach in; every lamp is in the bake
		float shade = smoothstep(0.2, 0.8, ATTENUATION);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * clamp(dot(NORMAL, LIGHT) * 1.15 + 0.05, 0.0, 1.0) * shade;
	}
}
