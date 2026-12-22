shader_type spatial;
// The mark over a marked enemy: an open eye in a broken ring.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.62, 0.42, 1.0, 1.0);
uniform float power = 1.0;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
float mark(vec2 p, float w) {
	float r = length(p);
	float ang = atan(p.y, p.x) + TIME * 0.7;
	float ring = fx_line(r - 0.78, w) * step(0.18, fract(ang * 3.0 / 6.28318));
	float lid = 0.36 * (1.0 - pow(abs(p.x) / 0.56, 2.0));
	float eye = fx_line(abs(p.y) - lid, w) * step(abs(p.x), 0.56 + w);
	float slit = 1.0 - smoothstep(0.0, 0.05 + w * 0.5, abs(p.x) * 2.6 + abs(p.y) * 0.45 - 0.12);
	return clamp(max(ring, max(eye, slit)), 0.0, 1.0);
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float dark = mark(p, 0.15);
	float line = mark(p, 0.075);
	ALBEDO = (vec3(0.02, 0.007, 0.045) * dark * 0.8 + tint.rgb * line * 1.5) * power;
	ALPHA = clamp(dark * 0.75, 0.0, 1.0) * power;
}
