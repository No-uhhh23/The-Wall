shader_type spatial;
// Ink line round a VRM model: the surface pushed out along its normals, back faces only.
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 ink : source_color = vec4(0.06, 0.01, 0.015, 1.0);
uniform float width = 0.0015;
uniform float puff = 0.0;
uniform float puff_from_y = 0.0;

void vertex() {
	float w = smoothstep(puff_from_y - 0.01, puff_from_y + 0.05, VERTEX.y) * clamp(1.0 - max(NORMAL.z, 0.0) * 1.3, 0.0, 1.0);
	VERTEX += NORMAL * (width + puff * w);
}

void fragment() {
	ALBEDO = ink.rgb;
}
