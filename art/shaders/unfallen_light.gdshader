shader_type spatial;
// Old daylight standing in the air (scripts/beyond/unfallen/): the current that
// still climbs out of the stone palm. Soft at the edges, motes going up.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0, 0.80, 0.46);
uniform float strength = 0.5;
uniform float flow_time = 0.0;

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);
	float a = texture(noise_tex, vec2(UV.x * 2.0, UV.y * 0.7 + flow_time * 0.05)).r;
	float b = texture(noise_tex, vec2(UV.x * 5.0 + 0.3, UV.y * 1.9 + flow_time * 0.11)).g;
	float ends = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = tint * (0.35 + 0.9 * a * b * 2.0) * strength * edge * ends;
}
