shader_type spatial;
// The giant fungi of the Nightfold (BeyondNorthShapes.fungus): fibres down the
// stem, a mottled cap with pale scabs, and a little of the gills' light soaked
// into whatever turns away from the sky. COLOR is the paint of the mesh.
render_mode cull_back, diffuse_burley, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 glow : source_color = vec3(0.30, 0.58, 0.66);
uniform float glow_energy = 0.20;
varying vec3 v_l;
varying vec3 v_n;

void vertex() {
	v_l = VERTEX + MODEL_MATRIX[3].xyz * 0.37;
	v_n = NORMAL;
}

void fragment() {
	vec3 n = normalize(v_n);
	float side = 1.0 - smoothstep(0.10, 0.45, abs(n.y));      // stem and rim
	float near = 1.0 - smoothstep(40.0, 140.0, -VERTEX.z);
	float broad = sn_noise(v_l.xz * 1.1 + v_l.y * 0.35);
	float fibre = sn_noise(vec2(atan(n.z, n.x) * 9.0, v_l.y * 0.55));
	float fine = sn_noise(v_l.xz * 6.5 + v_l.y * 2.3);
	float scab = smoothstep(0.63, 0.76, sn_noise(v_l.xz * 3.1 + 7.0)) * smoothstep(0.12, 0.5, n.y);
	vec3 c = COLOR.rgb * mix(1.0, 0.62 + 0.76 * mix(broad, fibre, side), 0.35 + 0.65 * near);
	c *= mix(1.0, 0.82 + 0.36 * fine, near);
	c = mix(c, vec3(0.42, 0.38, 0.30), scab * 0.6);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	float under = smoothstep(0.75, -0.25, n.y);
	EMISSION = glow * glow_energy * under * (0.45 + 0.55 * broad) * (0.35 + 1.3 * COLOR.g);
}
