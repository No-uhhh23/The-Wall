shader_type spatial;
// A fresh grave (scripts/wonders/small/own_grave.gd): turned earth, still damp, and new-sawn
// boards at its head. COLOR.r = openness.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 dirt : source_color = vec3(0.11, 0.07, 0.04);
varying vec3 v_o;
varying vec3 v_n;

void vertex() { v_o = VERTEX; v_n = NORMAL; }

float tri(vec3 p, vec3 w) { return sn_noise(p.zy) * w.x + sn_noise(p.xz + 7.0) * w.y + sn_noise(p.xy + 13.0) * w.z; }

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 w = v_n * v_n;
	float a = tri(v_o * 5.0, w);
	float b = tri(v_o * 38.0, w);
	float wood = smoothstep(0.985, 1.0, v_o.z) * smoothstep(0.02, 0.09, v_o.y);
	vec3 c = dirt * (0.55 + 0.6 * a + 0.55 * b);
	c = mix(c, dirt * 1.8, smoothstep(0.72, 0.9, b) * 0.4);                               // dry crumbs, pale small stones
	float upright = step(0.12, abs(v_o.x)) * step(1.075, v_o.z);
	vec3 along = mix(vec3(3.0, 44.0, 44.0), vec3(44.0, 3.0, 44.0), upright);
	float g = tri(v_o * along, w);
	vec3 plank = vec3(0.40, 0.30, 0.19) * (0.70 + 0.55 * g) * (0.85 + 0.3 * a);
	plank = mix(plank, dirt, smoothstep(0.34, 0.12, v_o.y + (a - 0.5) * 0.25) * 0.75);      // splashed from below
	c = mix(c, plank, wood);
	ALBEDO = c * mix(0.22, 1.0, smoothstep(0.10, 0.65, COLOR.r));
	ROUGHNESS = mix(0.92 - 0.25 * a, 0.75, wood);
	SPECULAR = 0.25;
	AO = mix(0.4, 1.0, COLOR.r);
}      // FIRST_PASS
}
