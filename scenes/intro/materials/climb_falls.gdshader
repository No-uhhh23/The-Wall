shader_type spatial;
// A thin waterfall sheeting down the climb cliff. UV.x across, UV.y down the
// fall in metres. Bright streaks race down; the edges fray into spray.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform float night_amount;
uniform vec4 water_color : source_color = vec4(0.70, 0.86, 0.92, 1.0);
uniform vec4 foam_color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform float speed = 7.0;
uniform float opacity = 0.9;
uniform float body = 0.33;       // half the water's width, as a share of the strip's

void fragment() {
	float y = UV.y;
	// Sampled no finer than a pixel, or from afar the streaks run together into a white stick.
	float px = length(fwidth(UV * vec2(5.0, 1.0)));
	float a = sn_noise(vec2(UV.x * 9.0, (y - TIME * speed) * 0.09));
	float b = sn_noise(vec2(UV.x * 23.0 + 4.0, (y - TIME * speed * 1.3) * 0.25));
	b = mix(b, 0.5, smoothstep(0.1, 0.6, px));
	float f = a * 0.6 + b * 0.4;
	// The body wanders, narrows and spreads as it strikes one shelf after another.
	float spread = body + 0.24 * (sn_fbm(vec2(y * 0.075, 3.0)) - 0.5) + 0.10 * smoothstep(20.0, 110.0, y);
	float mid = 0.5 + 0.16 * (sn_fbm(vec2(y * 0.055, 11.0)) - 0.5);
	float off = abs(UV.x - mid) / spread;
	float edge = 1.0 - smoothstep(0.45, 1.0, off + (sn_noise(vec2(UV.x * 7.0, (y - TIME * speed) * 0.22)) - 0.5) * 0.7);
	// Thrown up in pulses: denser clots of white falling through a thinner veil.
	float pulse = sn_fbm(vec2(UV.x * 2.5 + 7.0, (y - TIME * speed * 0.9) * 0.11));
	float veil = mix(0.95, 0.45 + 0.75 * pulse, smoothstep(3.0, 30.0, y));
	vec3 c = mix(water_color.rgb * 0.82, foam_color.rgb, smoothstep(0.35, 0.72, f * 0.6 + pulse * 0.4));
	ALBEDO = c * mix(1.0, 0.16, night_amount);
	ALPHA = clamp(edge * veil * opacity, 0.0, 1.0) * COLOR.a * smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
}
