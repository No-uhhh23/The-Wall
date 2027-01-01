// The Lamplighter's cloak and hood: heavy charcoal wool, a border of worn old gold worked into
// its edges, and a lining the colour of dusk.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 wool : source_color = vec3(0.105, 0.10, 0.118);
uniform vec3 worn : source_color = vec3(0.19, 0.18, 0.20);
uniform vec3 gold : source_color = vec3(0.56, 0.42, 0.19);
uniform vec3 lining : source_color = vec3(0.075, 0.06, 0.10);
uniform vec2 size = vec2(1.6, 1.3);      // metres round and down
uniform float hood = 0.0;                // 1: UV2.x says how near an edge is, UV2.y how far along it

uniform float cape_lift = 0.0;                // metres: the hood's cape hides what lies this close beneath it, however they bend

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	float lap = cape_lift * smoothstep(-0.075, -0.105, VERTEX.y);
	cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * at;
	if (lap > 0.0 && !IN_SHADOW_PASS) {
		// drawn where it is, but as if that much nearer
		vec4 nearer = PROJECTION_MATRIX * vec4(at.xyz * (1.0 - min(lap / max(length(at.xyz), 0.3), 0.5)), 1.0);
		clip.z = nearer.z / nearer.w * clip.w;
	}
	POSITION = clip;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	v_paint = 0.5;
	vec2 p = UV * size;
	float side = min(p.x, size.x - p.x);
	float down = size.y - p.y;
	float edge = mix(min(side, down), UV2.x, hood);
	float along = mix(side < down ? p.y : p.x, UV2.y, hood);
	float cloth = noise3(vec3(p * vec2(9.0, 5.0), 3.0));
	float px = fwidth(p.x) + fwidth(p.y);
	float weave = sin(p.x * 900.0) * sin(p.y * 900.0) * (1.0 - smoothstep(0.0006, 0.0022, px));
	vec3 col = mix(wool, worn, smoothstep(0.35, 0.85, cloth) * 0.55) * (1.0 + 0.16 * weave);
	col = mix(col, vec3(0.16, 0.135, 0.115), smoothstep(0.22, 0.0, down + 0.10 * (cloth - 0.5)) * 0.45 * (1.0 - hood));      // the road, on its hem
	// The border: a cord at the very edge, then a band of small lamps between two threads.
	float near = 1.0 - smoothstep(0.0012, 0.006, px);
	float cord = smoothstep(0.0095, 0.0075, abs(edge - 0.008)) * (0.8 + 0.2 * sin(along * 420.0) * near);
	float threads = smoothstep(0.0034, 0.0016, abs(edge - 0.022)) + smoothstep(0.0034, 0.0016, abs(edge - 0.058));
	vec2 g = vec2(fract(along * 17.0) - 0.5, (edge - 0.040) * 17.0);
	float lamp = smoothstep(0.04, 0.0, abs(abs(g.x) * 1.7 + abs(g.y) - 0.24)) + smoothstep(0.06, 0.03, length(g));
	lamp = mix(0.32, clamp(lamp, 0.0, 1.0), near) * step(abs(edge - 0.040), 0.0155);
	float g_on = clamp(max(max(cord, threads), lamp), 0.0, 1.0) * (0.62 + 0.38 * smoothstep(0.25, 0.6, noise3(vec3(along * 13.0, edge * 60.0, 1.0))));
	vec3 out_col = mix(col, gold * (0.85 + 0.3 * cloth), g_on);
	ALBEDO = FRONT_FACING ? out_col : mix(lining, gold * 0.7, cord);
	ROUGHNESS = mix(0.92, 0.5, g_on);
	SPECULAR = mix(0.12, 0.5, g_on);
	NORMAL = bump_normal(NORMAL, VERTEX, g_on * 0.0012, 1.0);
}      // FIRST_PASS
}
