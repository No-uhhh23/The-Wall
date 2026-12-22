shader_type spatial;
// Ink line round a VRM model: the surface pushed out along its normals, back faces only.
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 ink : source_color = vec4(0.06, 0.01, 0.015, 1.0);
uniform float width = 0.0015;
uniform float puff = 0.0;
uniform float tuck = 0.0;   // the body drawn in under its clothes (vrm_toon.gdshaderinc)
uniform float puff_from_y = 0.0;
uniform float bald_y = 0.0;
uniform float bald_z = 0.0;
uniform float hat_y = 0.0;   // hair ends here under a hat
uniform mat4 bald_xf = mat4(1.0);   // posed -> rest, so the line stays put as the head moves
varying vec3 v_model;

void vertex() {
	v_model = (bald_xf * vec4(VERTEX, 1.0)).xyz;
	float w = smoothstep(puff_from_y - 0.01, puff_from_y + 0.05, VERTEX.y) * clamp(1.0 - max(NORMAL.z, 0.0) * 1.3, 0.0, 1.0);
	VERTEX += NORMAL * (width + puff * w - tuck * COLOR.g);
}

void fragment() {
	if (bald_y > 0.0 && v_model.y > bald_y - (v_model.z - bald_z) * 0.6 + sin(v_model.x * 60.0) * 0.004) discard;
	if (hat_y > 0.0 && v_model.y > hat_y) discard;
	ALBEDO = ink.rgb;
}
