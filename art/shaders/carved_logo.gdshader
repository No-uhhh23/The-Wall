shader_type spatial;
// A slice of timber with the shop's logo cut into it (ApothecaryHome).
// The picture's dark lines are the grooves; COLOR.r is bark (1) or face (0).
uniform sampler2D logo : filter_linear_mipmap, repeat_disable;
uniform float half_size = 0.85;
uniform float logo_half = 0.76;
varying vec3 p;
varying vec3 ax;
varying vec3 ay;

float hash(vec2 v) { return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 v) {
	vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float groove(vec2 q) {
	vec2 uv = vec2(q.x, -q.y) / (logo_half * 2.0) + 0.5;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return 0.0;
	return 1.0 - smoothstep(0.5, 0.93, dot(texture(logo, uv).rgb, vec3(0.333)));
}
float rings(vec2 q) {
	q += vec2(0.13, -0.09);   // the heart of a tree is never in the middle
	float r = length(q) + (noise(q * 3.0) - 0.5) * 0.09;
	return 0.5 + 0.5 * sin(r * 95.0 + noise(q * 7.0) * 2.0);
}
float height(vec2 q) {
	return -groove(q) * 0.011 + rings(q) * 0.0012 + noise(q * 38.0) * 0.0016;
}

void vertex() {
	p = VERTEX;
	ax = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	ay = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	if (COLOR.r > 0.5) {
		float a = atan(p.y, p.x);
		float b = noise(vec2(a * 22.0, p.z * 30.0));
		ALBEDO = mix(vec3(0.09, 0.055, 0.035), vec3(0.24, 0.17, 0.11), b);
		ROUGHNESS = 0.95;
	} else {
		vec2 q = p.xy;
		const float STEP = 0.004;
		float h = height(q);
		vec2 g = vec2(height(q + vec2(STEP, 0.0)) - h, height(q + vec2(0.0, STEP)) - h) / STEP;
		NORMAL = normalize(NORMAL - (normalize(ax) * g.x + normalize(ay) * g.y) * 0.8);
		float cut = groove(q);
		vec3 wood = mix(vec3(0.60, 0.34, 0.15), vec3(0.80, 0.51, 0.26), 0.35 * rings(q) + 0.65 * noise(q * vec2(6.0, 9.0)));
		wood *= 0.82 + 0.3 * noise(q * 5.0);
		wood *= 1.0 - 0.35 * smoothstep(0.8, 1.0, length(q) / half_size);   // weathered rim
		float crack = smoothstep(0.016, 0.0, abs(q.x - 0.5 * q.y - 0.5 + (noise(q * 14.0) - 0.5) * 0.06)) * smoothstep(0.5, 0.8, length(q));
		ALBEDO = mix(wood, vec3(0.10, 0.045, 0.02), max(cut * 0.92, crack * 0.8));
		ROUGHNESS = mix(0.72, 0.95, cut);
		AO = 1.0 - cut * 0.6;
	}
	SPECULAR = 0.25;
}      // FIRST_PASS
}
