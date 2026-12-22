shader_type spatial;
// What the coloured windows throw on the floor by day. UV as in stained_glass.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/stained.gdshaderinc"

uniform float daylight : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float n = floor((UV.x + 5.0) / 10.0);
	vec2 p = vec2(UV.x - n * 10.0, UV.y);
	vec4 size = st_size(n);
	// light from a window blurs on its way down: the picture, softly out of focus
	vec3 col = st_road(p, n, size.x) * 0.16;
	for (int k = 0; k < 12; k++) {
		float a = float(k) * 2.399963;
		float r = 0.27 * sqrt((float(k) + 0.5) / 12.0);
		col += st_road(p + vec2(cos(a), sin(a)) * r, n, size.x) * 0.07;
	}
	// it fades toward its edges, which follow the window's pointed head
	float rise = smoothstep(size.x - size.z, size.x, p.y);
	float half_wide = size.y * (1.0 - 0.85 * rise * rise);
	float soft = smoothstep(half_wide + 0.05, half_wide - 0.34, abs(p.x)) * smoothstep(0.0, 0.5, p.y) * smoothstep(size.x + 0.05, size.x - 0.7, p.y);
	ALBEDO = col * soft * daylight * 0.62 * (0.8 + 0.4 * sn_fbm(p * 2.0));
}
