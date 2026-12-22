shader_type spatial;
// The openings of carved letters (scripts/polish/carving.gd): draws nothing,
// only marks in the stencil where a letter is cut.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 37;

void vertex() {
	// A hair towards the eye, more with distance, so the opening never
	// flickers against the surface it is cut into.
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * view;
	float far = max(length(view.xyz), 0.001);
	view.xyz *= 1.0 - min((0.004 + far * 0.004) / far, 0.2);
	vec4 c = PROJECTION_MATRIX * view;
	POSITION.z = c.z / c.w * POSITION.w;
	// Seen from behind there is nothing: far off, the small pull towards the eye
	// would else bring the letters of the other face through the board, mirrored.
	if (dot(MODELVIEW_MATRIX[2].xyz, view.xyz) >= 0.0) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
