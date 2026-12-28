shader_type spatial;
// The Wall: thin ink outline (inverted hull). Use as next_pass on a
// character or hero-prop material. Width is in pixels of a picture 1080 lines
// high, so it looks the same however many lines are drawn (Automatic goes down
// to 720) and stays thin at any distance, and it fades out far away so the landscape never
// gets outlines (BotW keeps lines on characters only).
// Colour is a dark warm violet, never pure black.
render_mode unshaded, cull_front, depth_draw_opaque, fog_disabled, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.10, 0.07, 0.12, 1.0);
uniform float outline_width_px : hint_range(0.0, 8.0) = 1.6;
uniform float fade_start = 25.0;
uniform float fade_end = 60.0;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	vec3 view_n = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec2 clip_n = (PROJECTION_MATRIX * vec4(view_n, 0.0)).xy;
	float dist = -view_pos.z;
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);
	if (length(clip_n) > 0.0001) {
		float px = max(outline_width_px * VIEWPORT_SIZE.y / 1080.0, min(outline_width_px, 1.0));      // under a pixel it breaks up
		clip.xy += normalize(clip_n) * (px * fade) / VIEWPORT_SIZE * 2.0 * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
