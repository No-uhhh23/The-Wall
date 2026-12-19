shader_type spatial;
// Lightning bolt ribbon. UV.x across the ribbon (0..1), white-hot core.
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform vec4 bolt_color : source_color = vec4(0.75, 0.7, 1.0, 1.0);
uniform float intensity = 0.0;
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.0, 0.35, x);
	float glow = 1.0 - smoothstep(0.2, 1.0, x);
	ALBEDO = (bolt_color.rgb * glow + vec3(1.0) * core) * intensity * 4.0;
}
