shader_type spatial;
// The lighthouse's two arms of light over the desert. UV.y 0 at the lamp .. 1 at the end.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float level = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.90, 0.66);

void fragment() {
	float side = abs(dot(normalize(NORMAL), VIEW));
	float a = pow(side, 1.6) * pow(1.0 - UV.y, 1.7) * smoothstep(0.0, 0.02, UV.y);
	float dust = 0.85 + 0.15 * sin(UV.y * 90.0 - TIME * 0.7 + UV.x * 20.0);
	ALBEDO = tint * a * dust * 0.42 * level;
}
