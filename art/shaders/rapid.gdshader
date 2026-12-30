shader_type spatial;
// The Wall: white water where the brook drops between two pools, laid just over its surface (town_builder.gd, _rapids).
// UV.x -1..1 from bank to bank, UV.y 0..1 down the rapid.
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 foam : source_color = vec4(0.80, 0.88, 0.88, 1.0);

void fragment() {
	float down = UV.y * 3.0;
	// long broken strands, dragged down the drop and swinging a little from side to side
	float x = UV.x * 2.4 + 0.22 * sin(down * 2.1 + UV.x * 3.0);
	float s = sn_noise(vec2(x * 2.6, down * 0.9 - TIME * 1.7)) * 0.55 + sn_noise(vec2(x * 6.5 + 9.0, down * 2.2 - TIME * 2.4)) * 0.45;
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.6, UV.y);
	float across = 1.0 - smoothstep(0.55, 1.0, abs(UV.x) + (sn_noise(vec2(down * 2.0, UV.x * 3.0)) - 0.5) * 0.4);
	float white = smoothstep(0.72 - 0.34 * along, 0.95 - 0.25 * along, s) * across;
	ALBEDO = foam.rgb * mix(0.75, 1.0, s);
	ALPHA = clamp(white * along * 1.2, 0.0, 0.85);
	ROUGHNESS = 0.6;
}
