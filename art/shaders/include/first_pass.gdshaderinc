// The corner shading (SSAO) needs every opaque surface's normal first, so Godot runs the whole fragment shader
// twice a frame: once for that, once for the colour. FIRST_PASS is true the first time: the mesh's own normal is
// enough there, and all the rest is skipped (4 to 6 ms a frame beyond the Wall, Jan 1). scripts/essentials/first_pass.gd
// writes the picture's size into this pixel between the two; anywhere else the sizes differ and nothing is skipped.
//	void fragment() {
//		if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
//			...
//		}
//	}
// Not for shaders that cut holes (discard, ALPHA, DEPTH): those must cut them both times.
global uniform sampler2D first_pass : filter_nearest, repeat_disable;
#define FIRST_PASS all(lessThan(abs(textureLod(first_pass, vec2(0.5), 0.0).rg - VIEWPORT_SIZE), vec2(0.5)))
