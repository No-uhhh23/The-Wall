shader_type spatial;
// The soft light round a candle, always facing you.
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, shadows_disabled;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= max(1.0, length(MODELVIEW_MATRIX[3].xyz) / 22.0);      // a far light still reads as one
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.52, 0.20) * (exp(-d * d * 9.0) * 0.55 + exp(-d * d * 70.0) * 1.6) * smoothstep(1.0, 0.7, d);
}
