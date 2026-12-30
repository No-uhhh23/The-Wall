shader_type spatial;
// The Wall: strands of small bell flowers under the Heart Tree's crown.
// COLOR: r how far down the strand (0 at the top), g this bell's own number,
// b 0 at a bell's throat, 1 at its rim (stems: a = 0).
render_mode cull_disabled;
#define TOON_NO_RIM
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/heart_beat.gdshaderinc"
uniform float emission_energy = 1.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.72, 0.5, 1.0);
global uniform vec4 plant_wind;
varying float v_down;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float t = TIME * 0.8 + at.x * 0.31 + at.z * 0.23;
	float swing = -VERTEX.y * 0.045 * (0.5 + plant_wind.z * 0.5);
	vec3 way = vec3(plant_wind.x, 0.0, plant_wind.y);
	vec3 push = way * (0.6 + sin(t)) * swing + vec3(-way.z, 0.0, way.x) * sin(t * 1.37 + VERTEX.y * 0.7) * swing * 0.6;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	v_down = COLOR.r;
}

void fragment() {
	float num = COLOR.g;
	vec3 top = mix(vec3(0.95, 0.70, 0.42), vec3(0.96, 0.60, 0.52), num);
	vec3 tip = mix(vec3(0.86, 0.26, 0.46), vec3(0.72, 0.28, 0.62), num);
	vec3 c = mix(top, tip, smoothstep(0.05, 0.85, v_down));
	vec3 bell = mix(c * 0.8, mix(c, vec3(1.0, 0.86, 0.74), 0.35), COLOR.b);
	ALBEDO = mix(vec3(0.16, 0.17, 0.06), bell, COLOR.a);
	float wave = 0.65 + 0.6 * heart_beat(TIME - 2.2 - v_down * 0.7);
	EMISSION = c * COLOR.a * mix(0.50, 0.20, COLOR.b) * wave * emission_energy;
	v_paint = num;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
