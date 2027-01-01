shader_type spatial;
// The Wall: fallen logs (lying along X). Furrowed bark, moss on the upper
// side, growth rings on the broken ends.
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
varying vec3 v_o;
varying vec3 v_n;
varying vec3 v_w;

void vertex() {
	v_o = VERTEX;
	v_n = NORMAL;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = atan(v_o.y - 0.35, v_o.z);
	VERTEX += NORMAL * (sn_noise(vec2(v_o.x * 1.6 + v_w.z, a * 2.0)) - 0.5) * 0.09 * step(abs(NORMAL.x), 0.6);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float a = atan(v_o.y - 0.35, v_o.z);
	float id = floor(MODEL_MATRIX[3].x) * 0.37;
	float n = sn_noise(vec2(v_o.x * 5.0, a * 3.0) + id);
	float f = abs(sn_noise(vec2(v_o.x * 2.6 + id, a * 9.0 + (n - 0.5) * 1.6)) - 0.5) * 2.0;
	float fine = sn_noise(vec2(v_o.x * 22.0, a * 26.0));
	float h = smoothstep(0.02, 0.45, f) * (0.75 + 0.25 * fine);
	vec3 c = mix(vec3(0.022, 0.016, 0.012), vec3(0.135, 0.095, 0.062), h) * (0.75 + 0.5 * n);
	float end = step(0.75, abs(v_n.x));
	float r = length(vec2(v_o.y - 0.3, v_o.z));
	float rings = 0.5 + 0.5 * sin(r * 130.0 + n * 3.0);
	vec3 wood = mix(vec3(0.17, 0.105, 0.055), vec3(0.30, 0.20, 0.115), rings) * mix(0.35, 1.0, smoothstep(0.02, 0.12, r));
	c = mix(c, wood * (0.7 + 0.4 * fine), end);
	float up = smoothstep(0.15, 0.85, v_n.y);
	float moss = smoothstep(0.45, 0.7, sn_fbm(v_w.xz * 1.6) * 0.75 + up * 0.35 + (fine - 0.5) * 0.25) * (1.0 - end);
	c = mix(c, vec3(0.085, 0.13, 0.030) * (0.55 + 0.9 * sn_noise(v_w.xz * 31.0)), moss);
	v_paint = n;
	ALBEDO = c;
	float hgt = mix(h, 1.0 + fine * 0.3, moss);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.03 * (1.0 - smoothstep(5.0, 16.0, length(VERTEX))), det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
