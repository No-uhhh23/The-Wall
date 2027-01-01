shader_type spatial;
// The travelling trunk (scripts/wonders/small/knocking_trunk.gd): worn hide over planks, iron
// straps and corners, bare boards inside. COLOR.r = openness.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 hide : source_color = vec3(0.2, 0.1, 0.05);
varying vec3 v_o;
varying vec3 v_n;

void vertex() { v_o = VERTEX; v_n = NORMAL; }

float tri(vec3 p, vec3 w) { return sn_noise(p.zy) * w.x + sn_noise(p.xz + 7.0) * w.y + sn_noise(p.xy + 13.0) * w.z; }

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 w = v_n * v_n;
	float broad = tri(v_o * 6.0, w);
	float fine = tri(v_o * 75.0, w);
	float grain = tri(v_o * vec3(3.0, 40.0, 40.0), w);
	vec3 c = hide * (0.55 + 0.75 * broad + 0.35 * fine);
	c = mix(c, hide * 2.4 + vec3(0.05, 0.04, 0.03), smoothstep(0.55, 0.85, tri(v_o * 21.0, w)) * 0.35);       // scuffs
	c = mix(c, vec3(0.42, 0.29, 0.17), smoothstep(0.88, 1.0, COLOR.r + (fine - 0.5) * 0.15) * 0.35);         // rubbed through at the edges
	float inside = smoothstep(0.468, 0.460, abs(v_o.x)) * smoothstep(0.55, 0.45, COLOR.r + 0.12 * step(0.0, -v_n.y));
	c = mix(c, vec3(0.30, 0.21, 0.13) * (0.6 + 0.6 * grain), inside);
	float iron = max(smoothstep(0.034, 0.029, abs(abs(v_o.x) - 0.30)), smoothstep(0.462, 0.468, abs(v_o.x)) * step(0.255, max(abs(v_o.z), 0.0)));
	iron = max(iron, smoothstep(0.060, 0.055, abs(v_o.x)) * step(0.300, -v_o.z) * step(0.0, 0.47 - v_o.y));
	iron *= 1.0 - inside;
	float rust = smoothstep(0.45, 0.75, tri(v_o * 12.0 + 3.0, w));
	c = mix(c, mix(vec3(0.075, 0.072, 0.070), vec3(0.19, 0.085, 0.040), rust * 0.75) * (0.7 + 0.6 * fine), iron);
	ALBEDO = c * mix(0.25, 1.0, smoothstep(0.08, 0.60, COLOR.r));
	METALLIC = iron * 0.4 * (1.0 - rust);
	ROUGHNESS = mix(0.72, 0.5 + 0.4 * rust, iron);
	SPECULAR = 0.4;
	AO = mix(0.45, 1.0, COLOR.r);
}      // FIRST_PASS
}
