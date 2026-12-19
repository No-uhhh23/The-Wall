shader_type spatial;
// The Wall: a thin fall of water (fountain spouts). UV.y runs down the fall.
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.72, 0.88, 0.95, 1.0);

void fragment() {
	float down = UV.y * 3.2 - TIME * 2.6;
	float s = sn_noise(vec2(UV.x * 7.0 + UV2.x * 5.0, down)) * 0.6 + sn_noise(vec2(UV.x * 17.0, down * 1.7)) * 0.4;
	float side = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float torn = smoothstep(0.25 + UV.y * 0.22, 0.75, s);
	ALBEDO = mix(tint.rgb * 0.55, vec3(0.95), torn * 0.7);
	ALPHA = side * mix(0.28, 0.85, torn) * smoothstep(1.0, 0.93, UV.y);
	ROUGHNESS = 0.15;
}
