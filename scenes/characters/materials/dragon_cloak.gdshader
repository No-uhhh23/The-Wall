// Wingmantle: folded wing membranes stretched between bone ribs. The ribs
// end in claw points; the membrane between them scallops up. Lit from within.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 membrane : source_color = vec3(0.3, 0.04, 0.03);
uniform vec3 membrane_glow : source_color = vec3(1.0, 0.32, 0.06);
uniform vec3 bone : source_color = vec3(0.12, 0.07, 0.06);
uniform float ribs = 7.0;
uniform float scallop = 0.22;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	VERTEX = cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

void fragment() {
	v_paint = 0.5;
	float ru = UV.x * (ribs - 1.0);
	float cell = fract(ru);
	float to_rib = min(cell, 1.0 - cell) / (ribs - 1.0);
	float rib_w = mix(0.012, 0.004, UV.y);
	float rib = 1.0 - smoothstep(rib_w * 0.6, rib_w, to_rib);
	// Membrane hem curves up between ribs; ribs run to the bottom as claws.
	float hem = 1.0 - scallop * pow(sin(3.14159 * cell), 0.8);
	if (UV.y > hem && rib < 0.5) {
		discard;
	}
	if (UV.y > 0.995) {
		discard;
	}
	float d = hem - UV.y;
	float edge = (1.0 - smoothstep(0.0, 0.03, d)) * (1.0 - rib);
	vec3 v = voronoi3(vec3(UV.x * 14.0, UV.y * 9.0, 0.5));
	float vein = 1.0 - smoothstep(0.0, 0.05, v.y - v.x);
	float glow = (0.2 + 0.6 * UV.y) * (0.6 + 0.4 * vein);
	float flicker = 0.75 + 0.25 * sin(TIME * 1.8 + UV.x * 12.0);
	NORMAL = bump_normal(NORMAL, VERTEX, rib * 0.006 + vein * 0.001, 1.0);
	vec3 col = mix(membrane * (0.55 + 0.2 * vein), bone, rib);
	ALBEDO = col;
	METALLIC = rib * 0.2;
	ROUGHNESS = mix(0.55, 0.25, rib);
	SPECULAR = 0.5;
	EMISSION = (membrane_glow * glow * 0.32 * flicker + membrane_glow * edge * 1.6) * (1.0 - rib);
}
