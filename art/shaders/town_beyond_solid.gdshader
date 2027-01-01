shader_type spatial;
// The towns beyond the Wall: everything solid, one material a town.
render_mode diffuse_lambert;
#include "res://art/shaders/include/town_beyond.gdshaderinc"

void vertex() {
	UNPACK

}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec4 rel = texture(relief, vec3(UV, v_layer));
	vec4 tex = texture(surfaces, vec3(UV, v_layer));
	vec3 col = tex.rgb * v_tint;
	vec3 n = normalize(NORMAL);
	vec3 fine = perturbed(n, VERTEX, UV, (rel.xy * 2.0 - 1.0));
	float open = clamp(v_open.x * 1.15, 0.0, 1.0);
	v_gloss = clamp(rel.a * v_own.z, 0.0, 1.0);
	bool metal = v_layer > METAL - 0.5 && v_layer < METAL + 0.5;
	vec3 lit = lamps(n, fine) * (0.72 + 0.56 * rel.b) * (1.0 - 0.9 * clamp(v_own.x, 0.0, 1.0));      // a jar is lit from within
	lit = mix(lit, 2.0 - exp(1.0 - lit), step(vec3(1.0), lit));      // right beside a flame: bright, never bare white
	float hot = pow(max(dot(reflect(-VIEW, fine), normalize(v_way)), 0.0), mix(10.0, 80.0, v_gloss)) * v_gloss;
	float beat = 1.0 - v_own.y * 0.5 * (0.5 + 0.5 * sin(TIME * 1.7 + v_own.y * 91.0));
	float shine = v_own.x;
	if (v_layer > GLAZE - 0.5 && v_layer < GLAZE + 0.5 && shine > 0.2) {
		// A lamp of thick glass: the light sits inside it, the glass darkens
		// toward its edge, and the edge itself catches what is around.
		float face = clamp(dot(fine, VIEW), 0.0, 1.0);
		shine *= mix(0.08, 0.72, smoothstep(0.25, 0.95, face)) + 1.15 * pow(face, 9.0) + 0.16 * pow(1.0 - face, 5.0);
		lit *= 0.15;
		col *= 0.16;
	}
	ALBEDO = col;
	NORMAL = fine;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	v_ao = open * (0.7 + 0.3 * rel.b);
	AO = v_ao;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = col * lit + lit * hot * (metal ? 1.2 : 0.35) * mix(vec3(1.0), col, metal ? 0.7 : 0.0) + tex.rgb * v_tint * shine * glow_level * beat * glow_tint;
}      // FIRST_PASS
}
