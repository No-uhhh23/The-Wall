shader_type spatial;
// The Wall: full-screen finishing pass. Put res://art/post/painterly_post.tscn
// under the active Camera3D (ArtStyle.add_post(camera) does this).
// - colour grade: cool lifted shadows, warm highlights (BotW / E33 light)
// - gentle saturation boost and vignette
// No grain and no ink lines (Dec 30): Noah chose the clean picture.
// The quad has render_priority -128 so every transparent object (water,
// the water class, slashes, Label3D) draws AFTER it, on top. They get no
// grade, which is intended. Do not raise that priority: anything
// drawn before the quad would be painted over.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

group_uniforms grade;
uniform vec4 shadow_tint : source_color = vec4(0.82, 0.86, 1.08, 1.0);
uniform vec4 highlight_tint : source_color = vec4(1.06, 1.01, 0.92, 1.0);
uniform float grade_strength : hint_range(0.0, 1.0) = 0.6;
uniform float saturation : hint_range(0.0, 2.0) = 1.08;
group_uniforms finish;
uniform float vignette : hint_range(0.0, 1.0) = 0.22;
uniform bool enabled = true;
group_uniforms;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	if (enabled) {
		float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		float shadows = 1.0 - smoothstep(0.0, 0.35, l);
		float highs = smoothstep(0.5, 1.2, l);
		col *= mix(vec3(1.0), shadow_tint.rgb, shadows * grade_strength);
		col *= mix(vec3(1.0), highlight_tint.rgb, highs * grade_strength);
		col = mix(vec3(l), col, saturation);

		vec2 c = SCREEN_UV - 0.5;
		col *= 1.0 - dot(c, c) * vignette * 1.6;
	}
	ALBEDO = max(col, vec3(0.0));
}
