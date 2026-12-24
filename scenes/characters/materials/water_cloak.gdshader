// Tidecloak: a slow river worn over the shoulders. Dark where it is deep, the current
// only a shift of light, thin lines of foam coming in along the hem and drawing back.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.022, 0.058, 0.085);
uniform vec3 mid : source_color = vec3(0.045, 0.145, 0.165);
uniform vec3 shoal : source_color = vec3(0.170, 0.300, 0.285);
uniform vec3 foam : source_color = vec3(0.60, 0.66, 0.62);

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
	float bend = fbm3(vec3(uv.x * 3.0, uv.y * 1.6 - TIME * 0.05, 1.0));
	float current = fbm3(vec3(uv.x * 11.0 + bend * 3.0, uv.y * 1.7 - TIME * 0.10, 5.0));
	float ripple = noise3(vec3(uv.x * 30.0 + bend * 6.0, uv.y * 9.0 - TIME * 0.32, 9.0));
	float breath = sin(TIME * 0.55) * 0.012;
	float hem = 0.955 + 0.022 * sin(uv.x * 17.0 + bend * 5.0) + breath;
	float d = hem - uv.y;
	if (d < 0.0) {
		discard;
	}
	float depth = clamp(uv.y * 1.05 + (current - 0.5) * 0.55, 0.0, 1.0);
	vec3 c = mix(deep, mid, smoothstep(0.10, 0.65, depth));
	c = mix(c, shoal, smoothstep(0.68, 1.02, depth) * 0.8);
	c *= 0.82 + 0.36 * smoothstep(0.45, 0.75, ripple);
	// three foam lines, each broken, each fainter
	float lines = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float at = 0.010 + 0.050 * k + 0.018 * k * sin(uv.x * (11.0 + 4.0 * k) + k * 2.0 + TIME * 0.18);
		float w = (0.0075 - 0.002 * k) * (0.35 + 1.3 * noise3(vec3(uv.x * 26.0, k * 3.0, TIME * 0.12)));
		lines = max(lines, (1.0 - smoothstep(w * 0.4, w, abs(d - at))) * (1.0 - 0.28 * k));
	}
	c = mix(c, foam, lines * smoothstep(0.25, 0.55, noise3(vec3(uv.x * 60.0, uv.y * 60.0, TIME * 0.2)) + 0.25));
	NORMAL = bump_normal(NORMAL, VERTEX, current * 0.010 + ripple * 0.0012 + lines * 0.0012, 1.0);
	float f = fres_pow(NORMAL, VIEW, 3.0);
	c = mix(c, shoal * 1.3, f * 0.45);
	c *= 1.0 - 0.45 * crease;
	ALBEDO = FRONT_FACING ? c : c * 0.7;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
}
