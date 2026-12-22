shader_type spatial;
// The words of a sign from far off (scripts/polish/carving.gd, NEAR): only the
// openings and the pale bottoms of the letters, flat on the board, all lines in one piece.
render_mode cull_back, shadows_disabled;

uniform vec3 inlay : source_color = vec3(0.97, 0.88, 0.66);
uniform vec3 wall_col : source_color = vec3(0.27, 0.17, 0.1);
global uniform float night_amount;   // DayNight: the lime needs little help in the dark
uniform float inlay_glow = 0.24;

void vertex() {
	// towards the eye in depth only, more with distance: never flickers on the board
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * view;
	float far = max(length(view.xyz), 0.001);
	view.xyz *= 1.0 - min((0.01 + far * 0.004) * (1.0 + COLOR.r) / far, 0.2);
	vec4 c = PROJECTION_MATRIX * view;
	POSITION.z = c.z / c.w * POSITION.w;
}

void fragment() {
	ALBEDO = mix(wall_col * 0.5, inlay * 0.95, COLOR.r);
	EMISSION = inlay * inlay_glow * mix(1.0, 0.45, night_amount) * COLOR.r;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
