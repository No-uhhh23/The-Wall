// Veil of the Hollow: an obsidian-dark shroud whose hem tears and dissolves
// upward into smoke, edged with violet embers. dissolve = 0 for the hood.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 cloth : source_color = vec3(0.03, 0.022, 0.045);
uniform vec3 ember : source_color = vec3(0.72, 0.45, 1.0);
uniform vec3 nebula_color : source_color = vec3(0.3, 0.1, 0.55);
uniform float dissolve = 1.0;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

void vertex() {
	cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

void fragment() {
	v_paint = 0.5;
	vec2 uv = UV;
	float n = fbm3(vec3(uv.x * 7.0, uv.y * 3.0 - TIME * 0.22, TIME * 0.05));
	float hem = mix(2.0, 0.72 + 0.22 * n + 0.03 * sin(uv.x * 55.0 + TIME), dissolve);
	float d = hem - uv.y;
	if (d < 0.0) {
		discard;
	}
	// Tears near the hem that open and close slowly.
	float holes = fbm3(vec3(uv.x * 16.0, uv.y * 7.0 - TIME * 0.15, 3.0));
	float hole_cut = 1.1 - smoothstep(0.35, 0.55, uv.y) * 0.3 - smoothstep(0.45, 1.0, uv.y) * 0.18;      // whole cloth over the shoulders
	if (dissolve > 0.5 && holes > hole_cut) {
		discard;
	}
	float burn = (1.0 - smoothstep(0.0, 0.045, d)) * dissolve;
	burn = max(burn, (1.0 - smoothstep(0.0, 0.03, hole_cut - holes)) * dissolve);
	float folds = fbm3(vec3(uv.x * 30.0, uv.y * 2.0, 1.0));
	NORMAL = bump_normal(NORMAL, VERTEX, folds * 0.006, 1.0);
	vec3 view_w = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float neb = smoothstep(0.5, 0.9, fbm3(vec3(uv * 4.0, 0.0) - view_w * 0.3 + vec3(0.0, TIME * 0.05, 0.0)));
	ALBEDO = dark_floor(cloth, 0.05);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	EMISSION = ember * burn * 2.6 + nebula_color * neb * 0.18 + ember * fres_pow(NORMAL, VIEW, 4.0) * 0.35;
}
