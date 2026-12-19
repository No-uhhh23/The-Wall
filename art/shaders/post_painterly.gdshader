shader_type spatial;
// The Wall: full-screen finishing pass. Put res://art/post/painterly_post.tscn
// under the active Camera3D (ArtStyle.add_post(camera) does this).
// - thin ink lines from depth edges on nearby objects, fading with distance
// - colour grade: cool lifted shadows, warm highlights (BotW / E33 light)
// - gentle saturation boost, vignette and canvas grain
// The quad has render_priority -128 so every transparent object (water,
// the water class, slashes, Label3D) draws AFTER it, on top. They get no
// lines or grade, which is intended. Do not raise that priority: anything
// drawn before the quad would be painted over.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

group_uniforms lines;
uniform float line_strength : hint_range(0.0, 1.0) = 0.55;
uniform vec4 line_color : source_color = vec4(0.16, 0.10, 0.18, 1.0);
// Relative depth jump that counts as an edge.
uniform float line_threshold : hint_range(0.001, 0.5) = 0.04;
uniform float line_fade_start = 20.0;
uniform float line_fade_end = 70.0;
group_uniforms grade;
uniform vec4 shadow_tint : source_color = vec4(0.82, 0.86, 1.08, 1.0);
uniform vec4 highlight_tint : source_color = vec4(1.06, 1.01, 0.92, 1.0);
uniform float grade_strength : hint_range(0.0, 1.0) = 0.6;
uniform float saturation : hint_range(0.0, 2.0) = 1.08;
group_uniforms finish;
uniform float vignette : hint_range(0.0, 1.0) = 0.22;
uniform float grain : hint_range(0.0, 0.2) = 0.025;
uniform bool enabled = true;
group_uniforms;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float raw = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	if (enabled) {
		vec2 px = 1.0 / VIEWPORT_SIZE;
		float d = linear_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
		float dl = linear_depth(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
		float dr = linear_depth(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
		float du = linear_depth(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
		float dd = linear_depth(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
		// Only the near side of an edge draws, so lines sit on the object outline.
		float jump = max(max(dl, dr), max(du, dd)) - d;
		float edge = smoothstep(line_threshold, line_threshold * 2.0, jump / max(d, 0.001));
		edge *= 1.0 - smoothstep(line_fade_start, line_fade_end, d);
		col = mix(col, col * line_color.rgb, edge * line_strength);

		float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		float shadows = 1.0 - smoothstep(0.0, 0.35, l);
		float highs = smoothstep(0.5, 1.2, l);
		col *= mix(vec3(1.0), shadow_tint.rgb, shadows * grade_strength);
		col *= mix(vec3(1.0), highlight_tint.rgb, highs * grade_strength);
		col = mix(vec3(l), col, saturation);

		vec2 c = SCREEN_UV - 0.5;
		col *= 1.0 - dot(c, c) * vignette * 1.6;
		float g = fract(sin(dot(SCREEN_UV * VIEWPORT_SIZE, vec2(12.9898, 78.233))) * 43758.5453);
		col += (g - 0.5) * grain * (0.3 + l);
	}
	ALBEDO = max(col, vec3(0.0));
}
