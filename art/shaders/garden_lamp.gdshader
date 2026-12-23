shader_type spatial;
// The light held by the marble lilies in Lily's court: milky blown glass, a
// flame's warmth wandering inside it at night (lit 0..1).
render_mode shadows_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_wind;
uniform float lit = 0.0;
varying vec3 v_p;
varying float v_id;

void vertex() {
	v_p = VERTEX;
	v_id = fract(MODEL_MATRIX[3].x * 3.7 + MODEL_MATRIX[3].z * 1.9);
}

void fragment() {
	float t = plant_wind.w;
	float swirl = sn_noise(vec2(atan(v_p.z, v_p.x) * 1.6 + v_p.y * 14.0, v_p.y * 22.0 - t * 0.5));
	float flick = 0.88 + 0.12 * sn_noise(vec2(t * 2.7, v_id * 40.0));
	float mid = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = mix(vec3(0.80, 0.74, 0.62), vec3(0.95, 0.90, 0.80), swirl);
	EMISSION = mix(vec3(1.0, 0.42, 0.12), vec3(1.0, 0.80, 0.46), mid) * (0.10 + lit * flick * (1.5 + 2.2 * mid)) * (0.8 + 0.4 * swirl);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
