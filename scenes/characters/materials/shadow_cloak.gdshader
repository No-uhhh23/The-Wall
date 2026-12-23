// Veil of the Hollow: charcoal wool that forgets, toward the hem, that it is cloth:
// it thins into drifting smoke and is gone before it reaches the ground.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_always, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 cloth : source_color = vec3(0.085, 0.080, 0.092);
uniform vec3 smoke : source_color = vec3(0.155, 0.145, 0.175);
uniform vec3 silk : source_color = vec3(0.20, 0.12, 0.30);

#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

varying float crease;   // 1 in the valleys between folds

void vertex() {
	crease = CUSTOM0.w;
	cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

void fragment() {
	v_paint = 0.5;
	vec2 uv = UV;
	float drift = fbm3(vec3(uv.x * 5.0 + sin(TIME * 0.21) * 0.3, uv.y * 3.2 - TIME * 0.16, TIME * 0.04));
	float wisp = fbm3(vec3(uv.x * 15.0 + drift * 2.5, uv.y * 4.5 - TIME * 0.24, 4.0));
	float gone = smoothstep(0.50, 1.02, uv.y + (drift - 0.5) * 0.42);         // how far the cloth has come apart
	float alpha = 1.0 - smoothstep(0.30, 0.98, gone + (wisp - 0.5) * 0.9 * gone);
	alpha *= 1.0 - smoothstep(0.90, 1.0, uv.y);
	if (alpha < 0.01) {
		discard;
	}
	float weave = noise3(vec3(uv.x * 260.0, uv.y * 190.0, 0.0));
	vec3 c = mix(cloth, smoke, gone * (0.45 + 0.55 * wisp));
	c = mix(c, silk, FRONT_FACING ? 0.0 : 0.75 * (1.0 - gone));
	c *= (0.88 + 0.2 * weave * (1.0 - gone)) * (1.0 - 0.45 * crease * (1.0 - gone * 0.6));
	ALBEDO = dark_floor(c, 0.045);
	ALPHA = alpha;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
