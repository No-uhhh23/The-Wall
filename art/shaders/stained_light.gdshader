shader_type spatial;
// What the coloured windows throw on the chapel floor by day. UV as in stained_glass.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/stained.gdshaderinc"

uniform float daylight : hint_range(0.0, 1.0) = 1.0;
uniform float tall = 3.0;

void fragment() {
	float n = floor((UV.x + 5.0) / 10.0);
	vec2 p = vec2(UV.x - n * 10.0, UV.y);
	vec3 col = st_road(floor(p / 0.12 + 0.5) * 0.12, n, tall) * 0.5 + st_road(floor(p / 0.12) * 0.12, n, tall) * 0.5;
	float soft = smoothstep(0.47, 0.30, abs(p.x)) * smoothstep(0.0, 0.25, p.y) * smoothstep(tall, tall - 0.45, p.y);
	ALBEDO = col * soft * daylight * 0.8 * (0.8 + 0.4 * sn_fbm(p * 2.0));
}
