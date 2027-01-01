shader_type spatial;
// The Long Barrow (scripts/wonders/kinds/barrow.gd): turf outside, old stone inside, and
// no daylight past the first bend. COLOR.r = openness.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 turf : source_color = vec3(0.2, 0.23, 0.08);
uniform vec3 turf_deep : source_color = vec3(0.07, 0.07, 0.03);
varying vec3 v_o;
varying vec3 v_n;

void vertex() { v_o = VERTEX; v_n = NORMAL; }

float tri(vec3 p, vec3 w) { return sn_noise(p.zy) * w.x + sn_noise(p.xz + 7.0) * w.y + sn_noise(p.xy + 13.0) * w.z; }

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 w = v_n * v_n;
	float a = tri(v_o * 2.3, w);
	float b = tri(v_o * 11.0, w);
	float c = tri(v_o * 38.0, w);
	float cx = v_o.z < -3.5 ? mix(0.9, 0.0, clamp((-3.5 - v_o.z) / 4.0, 0.0, 1.0)) : (v_o.z < 0.8 ? mix(0.9, -0.5, (v_o.z + 3.5) / 4.3) : -0.4);
	float within = smoothstep(2.9, 2.4, abs(v_o.x - cx)) * smoothstep(3.6, 3.2, v_o.y) * smoothstep(9.0, 8.4, v_o.z);
	vec3 rock = mix(vec3(0.135, 0.135, 0.130), vec3(0.245, 0.240, 0.225), a) * (0.72 + 0.35 * b + 0.2 * c);
	rock = mix(rock, vec3(0.10, 0.115, 0.055), smoothstep(0.55, 0.8, b * 0.6 + a * 0.5) * 0.5);                         // lichen, damp
	rock *= 0.80 + 0.35 * sn_noise(floor(vec2(v_o.z * 0.95, v_o.x * 0.4)) * 3.7);
	rock = mix(rock * 0.10, rock, smoothstep(0.22, 0.62, COLOR.r));                                                     // the joints
	float grow = smoothstep(0.30, 0.62, v_n.y + (a - 0.5) * 0.35) * (1.0 - within * step(v_o.y, 2.9));
	vec3 green = mix(turf_deep, turf, clamp(a * 0.7 + b * 0.5, 0.0, 1.0)) * (0.8 + 0.4 * c);
	float dark = within * smoothstep(-10.2, -6.6, v_o.z);                                                                  // the day stops here
	vec3 soil = vec3(0.075, 0.060, 0.045) * (0.6 + 0.8 * b);
	vec3 col = mix(rock, soil, within * smoothstep(0.75, 0.95, v_n.y) * step(v_o.y, 0.6));
	ALBEDO = mix(col, green, grow);
	ROUGHNESS = mix(0.72 + 0.2 * c, 0.95, grow);
	SPECULAR = 0.35;
	AO = mix(mix(0.4, 1.0, COLOR.r), 0.02, dark);
	AO_LIGHT_AFFECT = 0.0;
}      // FIRST_PASS
}
