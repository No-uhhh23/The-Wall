shader_type spatial;
// The Wall: waxy plant flesh (cacti, agave, lily pads, reeds) from
// scripts/beyond/beyond_features.gd. The colour is in the vertices; this adds
// mottling, scars, dust and the light that comes through a thin leaf.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

varying vec3 v_o;
varying vec3 v_n;
varying float v_id;

void vertex() {
	v_o = VERTEX;
	v_n = NORMAL;
	v_id = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.37, 0.11, 0.53)));
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 w = abs(normalize(v_n));
	w /= w.x + w.y + w.z;
	vec3 p = v_o * 3.0 + v_id * 20.0;
	float broad = sn_noise(p.zy) * w.x + sn_noise(p.xz) * w.y + sn_noise(p.xy) * w.z;
	p *= 7.0;
	float fine = sn_noise(p.zy) * w.x + sn_noise(p.xz) * w.y + sn_noise(p.xy) * w.z;
	vec3 c = COLOR.rgb * (0.72 + 0.42 * broad + 0.18 * (fine - 0.5));
	c = mix(c, c * vec3(1.25, 1.02, 0.72), smoothstep(0.55, 0.85, broad) * 0.6);         // sun-yellowed
	c = mix(c, vec3(0.36, 0.27, 0.18), smoothstep(0.80, 0.95, fine * 0.6 + broad * 0.5) * 0.5);  // scars
	c *= 0.92 + 0.16 * v_id;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = c;
	ROUGHNESS = 0.55 + 0.25 * broad;
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.35;
}      // FIRST_PASS
}
