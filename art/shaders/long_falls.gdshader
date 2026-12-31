shader_type spatial;
// Water that falls two hundred metres down the Wall: a rope of it at the lip that frays into veils and is spray at the foot.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform float spray = 0.0;      // 1: the cloud of it at the foot
varying vec3 wp;

void vertex() {
	if (spray > 0.5) {      // turns to whoever looks, upright
		vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
		vec2 d = normalize(to.xz);
		VERTEX = vec3(d.y * VERTEX.x, VERTEX.y, -d.x * VERTEX.x);
	} else {
		VERTEX.x *= mix(0.42, 1.25, pow(UV.y, 0.8));
		VERTEX.x += sin(UV.y * 5.0 - TIME * 0.4 + MODEL_MATRIX[3].x) * UV.y * 1.6;
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a;
	float light;
	if (spray > 0.5) {
		vec2 p = (UV - 0.5) * 2.0;
		float n = sn_fbm(vec2(UV.x * 5.0 + MODEL_MATRIX[3].x, UV.y * 3.0 + TIME * 0.10)) * 0.65 + sn_fbm(vec2(UV.x * 11.0 - TIME * 0.05, UV.y * 7.0 + TIME * 0.17)) * 0.35;
		a = smoothstep(1.0, 0.15, length(p * vec2(1.0, 1.05)) + (0.5 - n) * 0.9) * 0.62;
		light = 0.86 + 0.14 * n;
	} else {
		float x = UV.x - 0.5;
		float y = UV.y * 11.0 + 0.12 * UV.y * sin(x * 9.0);
		float fall = TIME * 0.95;
		float threads = sn_noise(vec2(x * 34.0 + 3.0, y * 0.55 - fall * 0.8)) * 0.55 + sn_noise(vec2(x * 80.0, y * 1.1 - fall * 1.3)) * 0.45;
		float puffs = sn_noise(vec2(x * 7.0 + 9.0, y * 1.5 - fall)) * 0.6 + sn_noise(vec2(x * 15.0, y * 3.2 - fall * 1.1)) * 0.4;
		float thick = 1.0 - smoothstep(0.16, 0.5, abs(x) + (puffs - 0.5) * 0.42 * (0.3 + UV.y));
		float body = mix(threads, puffs, UV.y * 0.55);
		a = thick * smoothstep(0.16, 0.62, body + 0.22 * (1.0 - UV.y)) * smoothstep(0.0, 0.01, UV.y) * mix(0.96, 0.70, UV.y);
		light = 0.80 + 0.28 * body;
	}
	ALBEDO = vec3(0.84, 0.90, 0.94) * light;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.8, 0.6, 0.0)).xyz);
	ROUGHNESS = 1.0;
	ALPHA = a;
}
