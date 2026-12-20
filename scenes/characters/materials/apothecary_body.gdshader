// Apothecary body: plain warm human skin with a soft subsurface glow at the
// rim, faint rosy cheeks and knuckles, and a fine pore grain.
shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.93, 0.76, 0.64);
uniform vec3 blush : source_color = vec3(0.95, 0.58, 0.52);
uniform vec3 shade : source_color = vec3(0.78, 0.52, 0.44);

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 body_pos;

void vertex() {
	body_pos = CUSTOM0.xyz;
}

void fragment() {
	v_paint = 0.35;
	vec3 p = body_pos;
	float grain = noise3(p * 180.0);
	float big = fbm3(p * 6.0);
	float f = fres_pow(NORMAL, VIEW, 3.0);
	vec3 c = tint * (0.96 + 0.06 * big);
	// Warmth gathers where skin is thin: cheeks, nose, ears, hands.
	float warmth = smoothstep(0.55, 0.85, big) * 0.25;
	c = mix(c, blush, warmth);
	c = mix(c, shade, f * 0.25);
	ALBEDO = c;
	NORMAL = bump_normal(NORMAL, VERTEX, grain * 0.00012, 1.0);
	ROUGHNESS = 0.62 + grain * 0.1;
	SPECULAR = 0.35;
	BACKLIGHT = vec3(0.55, 0.22, 0.16);
}
