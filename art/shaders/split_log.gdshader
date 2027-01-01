shader_type spatial;
// Split logs of an old road through the fen (gate_sights.gd `_split_log`), lying along X: long fibres, drying cracks,
// a pale worn middle, moss and wet toward the ends and on the bark below.
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
varying vec3 v_o;
varying vec3 v_w;
varying float v_id;

void vertex() {
	v_o = VERTEX;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_id = fract(float(INSTANCE_ID) * 0.618) * 40.0;
}

void fragment() {
	float near = 1.0 - smoothstep(7.0, 26.0, length(VERTEX));
	float bend = (sn_noise(vec2(v_o.x * 1.3 + v_id, v_o.z * 3.0)) - 0.5) * 0.045;      // the grain runs round old knots
	float across = v_o.z + v_o.y * 0.8 + bend;
	float px = fwidth(across);      // what is finer than a pixel turned into rows of dots
	float fibre = mix(sn_noise(vec2(v_o.x * 1.4 + v_id, across * 80.0)), 0.5, smoothstep(0.0025, 0.0080, px));
	float fine = mix(0.5, sn_noise(vec2(v_o.x * 5.0 - v_id, across * 190.0)), near * smoothstep(0.0034, 0.0012, px));
	float split = abs(sn_noise(vec2(v_o.x * 0.9 + v_id * 2.0, across * 21.0)) - 0.5) * 2.0;
	float crack = (1.0 - smoothstep(0.015, 0.11 + px * 8.0, split)) * smoothstep(0.030, 0.010, px);
	float broad = sn_noise(vec2(v_o.x * 2.3, v_o.z * 5.0) + v_id);
	float h = fibre * 0.55 + fine * 0.35 - crack * 0.9;
	float bark = smoothstep(-0.01, -0.05, v_o.y);
	vec3 c = mix(vec3(0.060, 0.045, 0.032), vec3(0.205, 0.165, 0.120), clamp(fibre * 0.75 + fine * 0.45, 0.0, 1.0));
	float trod = smoothstep(1.0, 0.2, abs(v_o.x)) * smoothstep(0.35, 0.6, broad);
	c = mix(c, vec3(0.36, 0.315, 0.245) * (0.65 + 0.6 * fine), trod * 0.55);
	c *= 1.0 - 0.85 * crack;
	c = mix(c, vec3(0.035, 0.026, 0.019) * (0.6 + 0.9 * fine), bark);
	float moss = smoothstep(0.54, 0.74, sn_fbm(v_w.xz * 1.9) * 0.8 + 0.26 * smoothstep(0.5, 1.2, abs(v_o.x)) + 0.20 * bark + (fine - 0.5) * 0.3);
	c = mix(c, vec3(0.058, 0.078, 0.020) * (0.5 + 1.0 * sn_noise(v_w.xz * 37.0)), moss);
	float wet = smoothstep(0.52, 0.66, sn_noise(v_w.xz * 0.9 + 7.0)) * (1.0 - moss);
	c *= 1.0 - 0.35 * wet;
	v_paint = broad;
	ALBEDO = c * 0.62;
	float hgt = mix(h, 0.7 + 0.6 * sn_noise(v_w.xz * 37.0), moss);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.0045 * near, det));
	ROUGHNESS = mix(0.95, 0.42, wet);
	SPECULAR = mix(0.15, 0.45, wet);
}
