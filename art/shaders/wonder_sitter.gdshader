shader_type spatial;
// The traveller who sat down (scripts/wonders/small/sat_down.gd): wool gone to moss on whatever
// looks up, and what is left inside it. COLOR.r = openness.
render_mode cull_back, diffuse_burley, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 wool : source_color = vec3(0.15, 0.16, 0.12);
uniform vec3 moss : source_color = vec3(0.16, 0.20, 0.06);
varying vec3 v_o;
varying vec3 v_n;

void vertex() { v_o = VERTEX; v_n = NORMAL; }

float tri(vec3 p, vec3 w) { return sn_noise(p.zy) * w.x + sn_noise(p.xz + 7.0) * w.y + sn_noise(p.xy + 13.0) * w.z; }

void fragment() {
	vec3 w = v_n * v_n;
	float a = tri(v_o * 9.0, w);
	float b = tri(v_o * 70.0, w);
	float skull = 1.0 - smoothstep(0.080, 0.090, length((v_o - vec3(0.0, 0.782, 0.030)) * vec3(1.05, 0.88, 0.70) + vec3(0.0, 0.0, 0.020)));
	skull *= smoothstep(-0.028, -0.040, v_o.z);
	float hands = smoothstep(0.105, 0.095, abs(abs(v_o.x) - 0.105)) * smoothstep(-0.205, -0.225, v_o.z) * smoothstep(-0.42, -0.40, v_o.z) * smoothstep(0.340, 0.325, v_o.y) * smoothstep(0.135, 0.155, v_o.y) * smoothstep(0.03, 0.02, abs(abs(v_o.x) - 0.09) - 0.035);
	float bone = clamp(max(skull, hands), 0.0, 1.0);
	vec3 c = wool * (0.65 + 0.45 * a + 0.25 * b);
	c = mix(c, wool * 0.28, 1.0 - smoothstep(0.10, 0.60, COLOR.r));
	c = mix(c, vec3(0.17, 0.115, 0.07) * (0.7 + 0.5 * a), smoothstep(-0.42, -0.50, v_o.z) * smoothstep(0.13, 0.10, v_o.y));           // boots
	float grow = smoothstep(0.55, 0.95, v_n.y + (a - 0.5) * 0.9) * (1.0 - bone);
	c = mix(c, moss * (0.40 + 0.55 * b), grow * 0.55);
	vec3 bn = mix(vec3(0.18, 0.13, 0.08), vec3(0.60, 0.54, 0.41) * (0.75 + 0.4 * b), smoothstep(0.12, 0.62, COLOR.r));
	ALBEDO = mix(c, bn, bone);
	ROUGHNESS = mix(0.95, 0.65, bone);
	AO = mix(0.4, 1.0, COLOR.r);
}
