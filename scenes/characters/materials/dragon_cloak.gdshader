// Wingmantle: a shed wing, folded. Thin brown-red leather between finger bones, veined,
// scuffed, holed in a place or two; the torn edge still holds fire and breathes with it.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 membrane : source_color = vec3(0.150, 0.038, 0.026);
uniform vec3 thin : source_color = vec3(0.300, 0.095, 0.045);
uniform vec3 vein_color : source_color = vec3(0.055, 0.016, 0.014);
uniform vec3 bone : source_color = vec3(0.125, 0.090, 0.066);
uniform vec3 ember : source_color = vec3(1.0, 0.30, 0.06);
uniform float ribs = 7.0;
uniform float scallop = 0.20;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

varying float crease;   // 1 in the valleys between folds

void vertex() {
	crease = CUSTOM0.w;
	cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

void fragment() {
	v_paint = 0.5;
	float ru = UV.x * (ribs - 1.0);
	float cell = fract(ru);
	float to_rib = min(cell, 1.0 - cell) / (ribs - 1.0);
	float knuckle = 1.0 + 0.7 * exp(-pow((UV.y - 0.36) * 22.0, 2.0)) + 0.5 * exp(-pow((UV.y - 0.70) * 26.0, 2.0));
	float rib_w = mix(0.0115, 0.0040, UV.y) * knuckle;
	float rib = 1.0 - smoothstep(rib_w * 0.75, rib_w, to_rib);
	float ragged = noise3(vec3(UV.x * 48.0, 2.0, 1.0)) * 0.050 + noise3(vec3(UV.x * 130.0, 7.0, 1.0)) * 0.018;
	float hem = 0.985 - scallop * pow(sin(3.14159 * cell), 0.8) - ragged * (1.0 - rib);
	if ((UV.y > hem && rib < 0.5) || UV.y > 0.995) {
		discard;
	}
	float holes = noise3(vec3(UV.x * 17.0, UV.y * 9.0, 6.0)) - 0.13 - 0.10 * smoothstep(0.5, 1.0, UV.y);
	if (holes < 0.0 && rib < 0.5 && UV.y > 0.45) {
		discard;
	}
	float d = hem - UV.y;
	// veins run out from the bones, and branch
	float wob = noise3(vec3(UV.x * 22.0, UV.y * 14.0, 0.0)) * 0.8;
	float y2 = UV.y * 11.0 + min(cell, 1.0 - cell) * 3.2 + wob;
	float v1 = 1.0 - smoothstep(0.02, 0.09, abs(fract(y2) - 0.5));
	float v2 = 1.0 - smoothstep(0.02, 0.12, abs(fract(y2 * 2.6 + cell * 5.0) - 0.5));
	float vein = max(v1, v2 * 0.45) * (1.0 - rib);
	float scuff = fbm3(vec3(UV.x * 9.0, UV.y * 6.0, 3.0));
	vec3 c = mix(membrane, thin, sin(3.14159 * cell) * (0.25 + 0.6 * UV.y) * scuff * 1.3);
	c = mix(c, vein_color, vein * 0.75);
	c = mix(c, vec3(0.030, 0.022, 0.020), (1.0 - smoothstep(0.0, 0.075, d + (scuff - 0.5) * 0.06)) * (1.0 - rib) * 0.85);
	float grain = noise3(vec3(UV.x * 40.0, UV.y * 9.0, 0.0));
	c = mix(c, bone * (0.75 + 0.5 * grain), rib);
	NORMAL = bump_normal(NORMAL, VERTEX, rib * 0.007 + vein * 0.0011 + scuff * 0.001, 1.0);
	float breath = 0.50 + 0.32 * sin(TIME * 0.9) + 0.18 * sin(TIME * 2.3 + UV.x * 9.0);
	float rim = max(1.0 - smoothstep(0.0, 0.011, d), (1.0 - smoothstep(0.0, 0.022, holes)) * step(0.45, UV.y));
	rim *= (1.0 - rib) * smoothstep(0.30, 0.62, noise3(vec3(UV.x * 34.0, UV.y * 12.0, TIME * 0.10)));
	ALBEDO = dark_floor(c * (1.0 - 0.40 * crease * (1.0 - rib)), 0.03);
	ROUGHNESS = mix(0.75, 0.5, rib);
	SPECULAR = 0.25;
	EMISSION = ember * rim * breath * 0.95;
}
