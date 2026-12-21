shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// The painting behind the character select (scripts/ui/select_stage.gd): a
// full-screen quad on the far plane. Fades from one class's painting to the
// next, drifts slowly, follows the mouse a little, and darkens under the text.

uniform sampler2D from_tex : source_color, filter_linear, repeat_disable;
uniform sampler2D to_tex : source_color, filter_linear, repeat_disable;
uniform float mix_amount : hint_range(0.0, 1.0) = 1.0;
uniform float rect_aspect = 1.7778;
uniform float tex_aspect = 1.7778;
uniform float zoom = 1.08;
uniform vec2 look = vec2(0.0);
uniform float shade = 1.0;

void vertex() {
	// a real distance rather than a fixed depth, so both renderers put it behind everything
	vec4 back = PROJECTION_MATRIX * vec4(0.0, 0.0, -60.0, 1.0);
	POSITION = vec4(VERTEX.xy * 2.0 * back.w, back.z, back.w);
}

vec3 painting(sampler2D tex, vec2 uv) {
	vec2 fit = rect_aspect > tex_aspect ? vec2(1.0, tex_aspect / rect_aspect) : vec2(rect_aspect / tex_aspect, 1.0);
	vec2 drift = vec2(sin(TIME * 0.07), cos(TIME * 0.09)) * 0.006;
	return texture(tex, 0.5 + (uv - 0.5) * fit / zoom + drift + look * 0.012).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = painting(to_tex, uv);
	if (mix_amount < 1.0) {
		// the new painting washes in from the middle outward
		float edge = distance((uv - 0.5) * vec2(rect_aspect, 1.0), vec2(0.0)) / 1.1;
		float k = smoothstep(0.0, 0.45, mix_amount * 1.45 - edge);
		c = mix(painting(from_tex, uv), c, k);
	}
	float sides = smoothstep(0.42, 0.0, uv.x) * 0.62 + smoothstep(0.62, 1.0, uv.x) * 0.35;
	float foot = smoothstep(0.7, 1.0, uv.y) * 0.45;
	ALBEDO = c * shade * (1.0 - clamp(sides + foot, 0.0, 0.8));
}
