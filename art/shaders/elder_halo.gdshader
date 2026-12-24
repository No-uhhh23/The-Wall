shader_type spatial;
// Lit air round the elder caps (rim_elders.gd): a soft light that always faces the eye, weak close by
// so that it never lies over what you look at, stronger far off where the gills are only a few pixels.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
instance uniform vec3 tint : source_color = vec3(0.4, 0.66, 0.56);

varying float v_far;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	v_far = length(CAMERA_POSITION_WORLD - at);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(at, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.4);
	ALBEDO = tint;
	ALPHA = a * (0.05 + 0.30 * smoothstep(60.0, 420.0, v_far)) * (1.0 - smoothstep(2600.0, 3600.0, v_far));
}
