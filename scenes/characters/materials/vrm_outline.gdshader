shader_type spatial;
// Ink line round a VRM model: the surface pushed out along its normals, back faces only.
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 ink : source_color = vec4(0.06, 0.01, 0.015, 1.0);
uniform float width = 0.0015;
uniform float puff = 0.0;
uniform float tuck = 0.0;   // the body drawn in under its clothes (vrm_toon.gdshaderinc)
uniform float skull_tuck = 0.0;
uniform float helm_tuck = 0.0;
uniform float puff_from_y = 0.0;
uniform float bald_y = 0.0;
uniform float bald_z = 0.0;
uniform float hat_y = 0.0;   // hair ends here under a hat
uniform float hat_z = -100.0;   // middle of the head: behind it the brim dips, so a tail of hair comes out below it
uniform mat4 bald_xf = mat4(1.0);   // posed -> rest, so the line stays put as the head moves
varying vec3 v_model;
#include "res://scenes/characters/materials/vrm_bald.gdshaderinc"

void vertex() {
	VERTEX += NORMAL * puff * smoothstep(puff_from_y - 0.01, puff_from_y + 0.05, VERTEX.y) * clamp(1.0 - max(NORMAL.z, 0.0) * 1.3, 0.0, 1.0);
	v_model = (bald_xf * vec4(VERTEX, 1.0)).xyz;
	if (hat_y > 0.0 && hat_z - v_model.z > 0.10) {
		VERTEX += transpose(mat3(bald_xf)) * under_hat(v_model, hat_y, hat_z);
		v_model += under_hat(v_model, hat_y, hat_z);
	}
	if (press_c.w > 0.5) {
		vec3 by = press_in(v_model);
		VERTEX += transpose(mat3(bald_xf)) * by;
		v_model += by;
	}
	if (bald_y > 0.0) VERTEX -= NORMAL * bald_lie(v_model, bald_y, bald_z);
	VERTEX += NORMAL * (width - tuck * COLOR.g - skull_tuck * COLOR.b - helm_tuck * (1.0 - COLOR.a));
}

void fragment() {
	if (bald_y > 0.0 && bald_over(v_model, bald_y, bald_z) > bald_locks(v_model, bald_z)) discard;
	if (press_c.w > 0.5 && press_gone(v_model)) discard;
	if (hat_y > 0.0 && v_model.y > hat_y - smoothstep(0.05, 0.10, hat_z - v_model.z) * HAT_DIP) discard;
	ALBEDO = ink.rgb;
}
