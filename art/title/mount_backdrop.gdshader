shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// The place a mount comes from, behind it in the Stables (scripts/mounts/
// mount_stage.gd): a full-screen quad on the far plane. One painting washes
// into the next, the camera's turns shift it a little, and it goes out of
// focus as the camera comes close to the animal.

uniform sampler2D from_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D to_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float mix_amount : hint_range(0.0, 1.0) = 1.0;
uniform float rect_aspect = 1.7778;
uniform float tex_aspect = 1.75;
uniform float zoom = 1.1;
uniform vec2 look = vec2(0.0);
uniform float blur : hint_range(0.0, 1.0) = 0.0;
uniform vec4 haze : source_color = vec4(0.5, 0.5, 0.5, 1.0);   // what lies in the air where the ground meets the picture

void vertex() {
	// a real distance rather than a fixed depth, so both renderers put it behind everything
	vec4 back = PROJECTION_MATRIX * vec4(0.0, 0.0, -90.0, 1.0);
	POSITION = vec4(VERTEX.xy * 2.0 * back.w, back.z, back.w);
}

vec3 painting(sampler2D tex, vec2 uv) {
	vec2 fit = rect_aspect > tex_aspect ? vec2(1.0, tex_aspect / rect_aspect) : vec2(rect_aspect / tex_aspect, 1.0);
	uv = 0.5 + (uv - 0.5) * fit / zoom + vec2(sin(TIME * 0.05), cos(TIME * 0.06)) * 0.004 + look;
	if (blur < 0.02) { return texture(tex, uv).rgb; }
	// a lens' round blur: a ring of soft samples, so no blocks show
	vec3 c = vec3(0.0);
	float lod = blur * 3.2;
	float r = blur * 0.011;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.39996;
		vec2 o = vec2(cos(a), sin(a) * tex_aspect) * r * sqrt((float(i) + 0.5) / 12.0);
		c += textureLod(tex, uv + o, lod).rgb;
	}
	return c / 12.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = painting(to_tex, uv);
	if (mix_amount < 1.0) {
		float edge = distance((uv - 0.5) * vec2(rect_aspect, 1.0), vec2(0.0)) / 1.1;
		c = mix(painting(from_tex, uv), c, smoothstep(0.0, 0.45, mix_amount * 1.45 - edge));
	}
	float foot = smoothstep(0.66, 0.92, uv.y);
	c = mix(c, haze.rgb, foot * 0.35);
	ALBEDO = c;
}
