shader_type spatial;
// art/shaders/outline.gdshader for a head whose features are painted: no line
// round the nose and lips, where from a few steps off it would draw a moustache.
render_mode unshaded, cull_front, depth_draw_opaque, fog_disabled, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.10, 0.07, 0.12, 1.0);
uniform float outline_width_px : hint_range(0.0, 8.0) = 1.6;
// The middle of the face, in head space.
const vec3 FACE = vec3(0.0, 0.062, -0.090);
uniform float fade_start = 25.0;
uniform float fade_end = 60.0;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	vec3 view_n = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec2 clip_n = (PROJECTION_MATRIX * vec4(view_n, 0.0)).xy;
	float dist = -view_pos.z;
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);
	fade *= smoothstep(0.022, 0.040, length((VERTEX - FACE) * vec3(1.0, 1.0, 0.6)));
	if (length(clip_n) > 0.0001) {
		clip.xy += normalize(clip_n) * (outline_width_px * fade) / VIEWPORT_SIZE * 2.0 * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
