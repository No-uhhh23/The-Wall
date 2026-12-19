shader_type spatial;
// A thin waterfall sheeting down the climb cliff. UV.x across, UV.y down the
// fall in metres. Bright streaks race down; the edges fray into spray.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 water_color : source_color = vec4(0.70, 0.86, 0.92, 1.0);
uniform vec4 foam_color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform float speed = 7.0;
uniform float opacity = 0.9;

void fragment() {
	float y = UV.y;
	float a = sn_noise(vec2(UV.x * 9.0, (y - TIME * speed) * 0.09));
	float b = sn_noise(vec2(UV.x * 23.0 + 4.0, (y - TIME * speed * 1.3) * 0.25));
	float f = a * 0.6 + b * 0.4;
	float edge = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float ragged = smoothstep(0.25, 0.6, f + edge * 0.5);
	ALBEDO = mix(water_color.rgb, foam_color.rgb, smoothstep(0.45, 0.75, f));
	ALPHA = clamp(ragged * edge * opacity + smoothstep(0.7, 0.9, f) * 0.2, 0.0, 1.0) * COLOR.a;
}
