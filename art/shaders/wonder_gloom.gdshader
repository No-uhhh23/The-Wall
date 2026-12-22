shader_type spatial;
// Laid over things that stand in the dark, so that they are lit by candles and not by the
// day outside (scripts/wonders/kinds/barrow.gd). `glow` is how much candle is left.
render_mode blend_mul, unshaded, fog_disabled, shadows_disabled, depth_draw_never;
uniform float glow = 1.0;

void fragment() {
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, -1.0, 1.0);
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.035, 0.035, 0.05), vec3(0.40, 0.27, 0.16) * (0.62 + 0.45 * up) * (0.45 + 0.55 * edge), glow);
}
