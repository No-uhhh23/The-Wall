shader_type spatial;
// The Wall: the heart in the Heart Tree's hollow. A seed of living amber: slow
// currents of light at two depths, folds that wind round it, brighter on each beat.
render_mode cull_back, unshaded, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/heart_beat.gdshaderinc"
uniform float emission_energy = 1.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.72, 0.5, 1.0);
varying vec3 v_o;
varying vec3 v_cam;

void vertex() {
	VERTEX *= 1.0 + 0.045 * heart_beat(TIME);
	v_o = VERTEX;
	v_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float current(vec3 p) {
	float a = atan(p.z, p.x) * 1.6 + p.y * 1.7;
	vec2 q = vec2(sin(a) * 1.3 + p.y * 0.8, p.y * 1.9 - TIME * 0.16);
	float n = sn_fbm(q + sn_noise(q * 1.7 + TIME * 0.09) * 0.9);
	return smoothstep(0.35, 0.75, n);
}

void fragment() {
	vec3 dir = normalize(v_o - v_cam);
	float skin = current(v_o * 1.6);
	float deep = current(v_o * 1.1 + dir * 0.5 + 4.0);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = mix(vec3(0.55, 0.05, 0.03), vec3(1.0, 0.24, 0.03), facing * 0.75 + deep * 0.25);
	c = mix(c, vec3(1.0, 0.58, 0.14), clamp(skin * 0.55 + deep * 0.45, 0.0, 1.0) * smoothstep(0.15, 0.9, facing));
	ALBEDO = c * (0.85 + 0.55 * heart_beat(TIME)) * mix(0.85, 1.25, clamp(emission_energy - 0.8, 0.0, 1.0));
}
