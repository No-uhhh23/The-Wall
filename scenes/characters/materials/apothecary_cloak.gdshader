// Herbwife's Shawl: soft undyed linen with a woven twill, a sage-green border
// and a scatter of embroidered sprigs and tiny flowers along the hem.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 linen : source_color = vec3(0.86, 0.8, 0.66);
uniform vec3 border : source_color = vec3(0.42, 0.55, 0.36);
uniform vec3 thread_a : source_color = vec3(0.62, 0.42, 0.78);
uniform vec3 thread_b : source_color = vec3(0.95, 0.78, 0.3);

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	v_paint = 0.5;
	vec2 uv = UV;
	// Twill: fine diagonal weave.
	float tw = sin((uv.x * 220.0 + uv.y * 220.0)) * 0.5 + 0.5;
	float slub = noise3(vec3(uv.x * 40.0, uv.y * 6.0, 1.0));
	vec3 col = linen * (0.9 + 0.06 * tw + 0.08 * slub);
	// Border band near the hem with a thin stripe above it.
	float band = smoothstep(0.86, 0.865, uv.y) + (smoothstep(0.80, 0.805, uv.y) - smoothstep(0.815, 0.82, uv.y));
	col = mix(col, border * (0.9 + 0.1 * tw), clamp(band, 0.0, 1.0));
	// Embroidered sprigs in the band above the border.
	vec2 g = vec2(uv.x * 14.0, (uv.y - 0.62) * 9.0);
	vec2 c = fract(g) - 0.5;
	float id = hash13(vec3(floor(g), 7.0));
	float in_row = step(0.0, uv.y - 0.62) * step(uv.y, 0.79);
	float stem = (1.0 - smoothstep(0.0, 0.035, abs(c.x + c.y * 0.2))) * step(abs(c.y), 0.38);
	float bloom = 1.0 - smoothstep(0.06, 0.1, length(c - vec2(0.07, -0.32)));
	col = mix(col, border * 0.8, stem * in_row);
	col = mix(col, mix(thread_a, thread_b, step(0.5, id)), bloom * in_row);
	NORMAL = bump_normal(NORMAL, VERTEX, tw * 0.0003 + (stem + bloom) * in_row * 0.0008, 1.0);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}      // FIRST_PASS
}
