shader_type spatial;
// The mist on the land beyond, laid over the finished picture of everything solid (include/ground_mist).
// It comes right after the finishing pass (priority -128, see post_painterly), which would paint it over.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, blend_mix;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#include "res://art/shaders/include/ground_mist.gdshaderinc"

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(raw, 1e-6), 1.0);
	vec3 to = v.xyz / v.w;
	float dist = raw <= 1e-6 ? 1e5 : length(to);
	vec3 dir = normalize(mat3(INV_VIEW_MATRIX) * to);
	vec4 m = ground_mist(CAMERA_POSITION_WORLD, dir, dist);
	ALBEDO = m.rgb;
	ALPHA = m.a;
}
