shader_type spatial;
// The giant's ribs over the cave's mouth (tools/cave/ribs.gd): weathered bone,
// grained and split along its length, pitted, stained dark and mossy low down.
// UV: once round, metres along.
render_mode specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ground = 7.0;

varying vec3 v_p;
varying vec3 v_n;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// x: how high the bone stands, y: how deep in a split, z: how pitted. (Whole
// numbers of turns, so nothing breaks where the ring closes.)
vec3 skin(vec2 uv) {
	float bend = texture(noise_tex, vec2(uv.x, uv.y / 9.0)).b - 0.5;
	float grain = texture(noise_tex, vec2(uv.x * 4.0 + bend * 0.4, uv.y / 14.0)).r;
	float fine = texture(noise_tex, vec2(uv.x * 11.0 + bend, uv.y / 9.0)).g;
	float line = abs(texture(noise_tex, vec2(uv.x * 2.0 + bend * 0.8, uv.y / 17.0 + 0.3)).g - 0.5);
	float split = (1.0 - smoothstep(0.0, 0.028, line)) * smoothstep(0.45, 0.62, texture(noise_tex, vec2(uv.x, uv.y / 5.3 + 0.7)).r);
	float pit = smoothstep(0.70, 0.86, texture(noise_tex, vec2(uv.x * 9.0, uv.y / 0.6)).a) * smoothstep(0.60, 0.72, texture(noise_tex, vec2(uv.x + 0.4, uv.y / 3.7)).b);
	return vec3(grain * 0.5 + fine * 0.35 - split * 1.1 - pit * 0.7, split, pit);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 s = skin(UV);
	vec3 n = normalize(v_n);
	vec4 big = texture(noise_tex, v_p.xy / 7.0 + v_p.z / 9.0);
	float up = v_p.y - ground;
	// bump from the skin's own slope on screen
	vec3 dx = dFdx(v_p);
	vec3 dy = dFdy(v_p);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	float near = 1.0 - smoothstep(18.0, 45.0, length(VERTEX));
	vec3 g = sign(det) * (dFdx(s.x) * r1 + dFdy(s.x) * r2) * 0.055 * near;
	n = normalize(abs(det) * n - g + n * 1e-9);
	vec3 col = mix(vec3(0.50, 0.39, 0.25), vec3(0.78, 0.68, 0.50), smoothstep(0.15, 0.55, s.x));
	col *= 0.72 + 0.56 * big.r;
	col = mix(col, vec3(0.30, 0.25, 0.19), smoothstep(0.55, 0.78, big.g) * 0.5);      // old stains
	col *= 1.0 - 0.70 * s.y - 0.30 * s.z;
	float low = 1.0 - smoothstep(-0.5, 3.6, up + (big.b - 0.5) * 3.0);
	col = mix(col, col * vec3(0.38, 0.32, 0.26), low);
	float moss = smoothstep(0.35, 0.75, low * 0.95 + n.y * 0.30 + (big.a - 0.5) * 0.9 + (s.x - 0.4) * 0.3) + smoothstep(0.55, 0.85, n.y) * smoothstep(0.50, 0.66, big.a) * 0.8;
	col = mix(col, mix(vec3(0.055, 0.080, 0.022), vec3(0.13, 0.17, 0.045), s.x), clamp(moss, 0.0, 0.92));
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}      // FIRST_PASS
}
