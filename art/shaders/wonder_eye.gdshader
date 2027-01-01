shader_type spatial;
// The eye in The Hill That Breathes (scripts/wonders/kinds/breathing_hill.gd).
// The mesh is a sphere of radius 1; it looks along `gaze` (its own space).
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 gaze = vec3(0.0, 0.0, -1.0);
uniform float pupil : hint_range(0.05, 1.0) = 0.5;   // how wide the slit stands open
uniform float shine = 0.0;                           // its own light, at night
varying vec3 v_p;

void vertex() { v_p = VERTEX; }

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 p = normalize(v_p);
	vec3 g = normalize(gaze);
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), g));
	vec3 u = cross(g, r);
	vec2 q = vec2(dot(p, r), dot(p, u));
	float front = step(0.0, dot(p, g));
	float d = length(q);
	float a = atan(q.y, q.x);
	// The white: old ivory, veins crowding in from the corners.
	float n = sn_noise(p.xy * 5.0 + p.z * 3.0);
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(sn_noise(vec2(a * 5.0 + n * 1.6, d * 3.4)) - 0.5));
	float vein2 = 1.0 - smoothstep(0.0, 0.03, abs(sn_noise(p.yx * 11.0 + n * 2.0) - 0.5));
	vec3 c = mix(vec3(0.66, 0.60, 0.46), vec3(0.48, 0.36, 0.24), n * 0.6);
	c = mix(c, vec3(0.42, 0.10, 0.06), (vein * 0.55 + vein2 * 0.3) * smoothstep(0.50, 0.95, d));
	// The iris: fibres, a dark rim, gold toward the slit.
	float iris = 1.0 - smoothstep(0.535, 0.56, d);
	float fib = sn_noise(vec2(a * 16.0, d * 5.0)) * 0.6 + sn_noise(vec2(a * 41.0, d * 9.0 + 7.0)) * 0.4;
	vec3 ic = mix(vec3(0.62, 0.36, 0.05), vec3(0.16, 0.17, 0.05), smoothstep(0.15, 0.52, d + (fib - 0.5) * 0.24));
	ic *= 0.55 + 0.9 * fib;
	ic *= 1.0 - 0.8 * smoothstep(0.44, 0.55, d);
	// A goat's slit, lying level, frayed at its edge.
	vec2 s = vec2(q.x / 0.40, q.y / mix(0.05, 0.30, pupil));
	float slit = 1.0 - smoothstep(0.86, 1.06, pow(pow(abs(s.x), 2.6) + pow(abs(s.y), 2.6), 1.0 / 2.6) + (fib - 0.5) * 0.16);
	ic = mix(ic, vec3(0.004, 0.004, 0.006), slit);
	c = mix(c, ic, iris * front);
	// The lids' shadow, and wet along them.
	c *= mix(0.30, 1.0, smoothstep(-0.05, 0.62, -v_p.z));
	ALBEDO = c;
	ROUGHNESS = mix(0.22, 0.10, iris * front);
	SPECULAR = 0.55;
	EMISSION = (ic * iris * front * (1.0 - slit) * vec3(1.5, 1.0, 0.7) + c * (1.0 - iris * front) * 0.06) * shine;
}      // FIRST_PASS
}
