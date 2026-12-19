shader_type spatial;
// The ink line round clothes and armour: art/shaders/outline.gdshader, moving
// with the cloth. Thinner, so fine work does not drown in black.
render_mode unshaded, cull_front, depth_draw_opaque, fog_disabled, shadows_disabled;

#include "res://scenes/characters/materials/finery_sway.gdshaderinc"

uniform vec4 outline_color : source_color = vec4(0.10, 0.07, 0.12, 1.0);
uniform float outline_width_px : hint_range(0.0, 8.0) = 1.1;
uniform float fade_start = 8.0;
uniform float fade_end = 30.0;

void vertex() {
	VERTEX = finery_sway(VERTEX, NORMAL, CUSTOM1.r, MODEL_MATRIX, TIME);
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	vec2 clip_n = (PROJECTION_MATRIX * vec4(normalize(mat3(MODELVIEW_MATRIX) * NORMAL), 0.0)).xy;
	float fade = 1.0 - smoothstep(fade_start, fade_end, -view_pos.z);
	if (length(clip_n) > 0.0001) {
		clip.xy += normalize(clip_n) * (outline_width_px * fade) / VIEWPORT_SIZE * 2.0 * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
