shader_type spatial;
// The kite's string.
render_mode unshaded, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.34, 0.30, 0.23);
	ALPHA = 0.75;
}
