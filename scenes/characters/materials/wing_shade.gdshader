shader_type spatial;
// The shadow of a wing's skin. Seen from the lamp it lies a little behind the skin itself, or a sheet without
// thickness shades itself in rows of dots.
render_mode unshaded, cull_disabled;
uniform float behind = 0.14;      // metres

void vertex() {
	VERTEX += inverse(mat3(MODELVIEW_MATRIX)) * vec3(0.0, 0.0, -behind);
}
