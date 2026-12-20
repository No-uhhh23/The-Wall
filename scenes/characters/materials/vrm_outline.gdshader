shader_type spatial;
// Ink line round a VRM model: the surface pushed out along its normals, back faces only.
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 ink : source_color = vec4(0.06, 0.01, 0.015, 1.0);
uniform float width = 0.0015;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = ink.rgb;
}
