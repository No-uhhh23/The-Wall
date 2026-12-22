shader_type spatial;
// The glow round the light that gets down from its lantern (scripts/wonders/small/leading_light.gd).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - d, 0.0), 2.6) * (0.85 + 0.15 * sin(TIME * 5.0));
	ALBEDO = vec3(1.0, 0.62, 0.26) * a * 0.75;
}
