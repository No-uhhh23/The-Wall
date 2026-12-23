shader_type spatial;
// The bath at Steamhollow: clear warm water over a tiled basin. The basin is not
// there: the shader follows the eye's ray down through the ripples to walls and a
// floor `deep` below the water. UV: metres from the middle of the pool.
render_mode unshaded, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec2 half_pool = vec2(4.0, 3.0);
uniform float deep = 1.25;
uniform vec3 roof : source_color = vec3(0.34, 0.24, 0.16);

varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
}

float swell(vec2 p) {
	float h = sn_noise(p * 1.7 + TIME * vec2(0.21, 0.13)) * 0.6 + sn_noise(p * 3.9 - TIME * vec2(0.24, -0.31)) * 0.28 + sn_noise(p * 8.3 + TIME * vec2(-0.4, 0.33)) * 0.09;
	float r = length(p - vec2(0.0, -half_pool.y + 0.31));      // rings from the spout
	return h * 0.055 + 0.012 * sin(r * 15.0 - TIME * 6.0) * exp(-r * 0.75) / (0.6 + r);
}

float net(vec2 p) {      // light gathered by the ripples
	vec2 w = vec2(sn_noise(p * 1.3 + TIME * 0.18), sn_noise(p * 1.3 + 31.0 - TIME * 0.15)) * 1.3;
	float a = abs(sn_noise(p * 2.1 + w + TIME * 0.12) - 0.5);
	float b = abs(sn_noise(p * 2.7 - w - TIME * 0.10 + 9.0) - 0.5);
	return pow(1.0 - min(a, b) * 2.0, 9.0);
}

vec3 tiles(vec2 q, float blur, vec3 a, vec3 b) {
	vec2 i = floor(q / 0.115);
	vec2 f = abs(fract(q / 0.115) - 0.5);
	float joint = smoothstep(0.43 - blur, 0.47 + blur, max(f.x, f.y)) * (1.0 - min(blur * 1.5, 0.8));
	return mix(mix(a, b, sn_hash(i)), vec3(0.62, 0.66, 0.60), joint * 0.6);
}

void fragment() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 d = normalize(v_p - eye);
	vec2 p = UV;
	float e = 0.04;
	float h = swell(p);
	vec3 n = normalize(vec3((h - swell(p + vec2(e, 0.0))) / e, 1.0, (h - swell(p + vec2(0.0, e))) / e));
	vec3 r = refract(d, n, 0.75);
	vec2 side = (sign(r.xz) * half_pool - p) / (r.xz + vec2(1e-5));
	float t_floor = deep / max(-r.y, 0.05);
	float t = min(t_floor, min(side.x, side.y));
	vec3 at = vec3(p.x, 0.0, p.y) + r * t;
	float far = length(v_p - eye);
	float blur = clamp((far + t) * 0.022 - 0.05, 0.0, 0.5);
	vec3 bed;
	if (t < t_floor) {      // the side of the basin, a dark band under the rim
		vec2 q = vec2(side.x < side.y ? at.z : at.x, at.y);
		bed = tiles(q, blur, vec3(0.16, 0.44, 0.46), vec3(0.25, 0.55, 0.53));
		bed = mix(bed, vec3(0.05, 0.14, 0.30), step(abs(at.y + 0.17), 0.058));
		bed *= 0.78;
	} else {      // the floor, a sun laid in the middle of it
		bed = tiles(at.xz, blur, vec3(0.30, 0.60, 0.57), vec3(0.42, 0.70, 0.64));
		vec2 m = floor(at.xz / 0.0575) * 0.0575 + 0.029;
		// two carp chasing each other round a lotus, laid by a patient hand
		float c = length(m);
		float jit = 0.78 + 0.44 * sn_hash(m * 17.0);
		vec3 deep_ = vec3(0.13, 0.27, 0.33);
		if (c < 1.50) bed = mix(deep_, vec3(0.19, 0.36, 0.40), step(0.62, sn_noise(m * 3.0 + 5.0))) * jit;
		float a = atan(m.y, m.x);
		for (int k = 0; k < 2; k++) {
			float s = fract((a / 6.2832) + 0.5 * float(k));         // along the fish, tail to nose
			float body = 0.17 * sqrt(max(sin(clamp((s - 0.10) / 0.36, 0.0, 1.0) * 3.1416), 0.0)) * (0.65 + 0.35 * smoothstep(0.1, 0.36, s));
			float off = c - 1.02 - 0.09 * sin(s * 17.0);
			vec3 fish = k == 0 ? vec3(0.72, 0.36, 0.20) : vec3(0.74, 0.66, 0.50);
			if (s > 0.02 && s < 0.12 && abs(off) < 0.20 * (0.13 - s) / 0.11 && abs(off) > 0.05 * (0.10 - s) / 0.08) bed = fish * 0.85 * jit;
			if (abs(off) < body) {
				bed = mix(fish, vec3(0.80, 0.73, 0.58), step(0.60, sn_noise(m * 9.0 + float(k) * 7.0))) * jit;
				if (fract(s * 38.0 + abs(off) * 5.0) < 0.28 && s < 0.36) bed *= 0.72;
			}
			if (abs(off - 0.05) < 0.032 && abs(s - 0.415) < 0.007) bed = vec3(0.05);
			if (off > body && off < body + 0.09 * smoothstep(0.2, 0.27, s) * smoothstep(0.36, 0.30, s)) bed = fish * 0.7 * jit;
		}
		float petal = 0.30 + 0.17 * abs(cos(a * 4.0));
		if (c < petal) bed = mix(vec3(0.72, 0.52, 0.47), vec3(0.80, 0.74, 0.64), smoothstep(0.12, 0.42, c)) * jit;
		if (c < 0.12) bed = vec3(0.70, 0.52, 0.24) * jit;
		if (abs(c - 1.52) < 0.045) bed = vec3(0.74, 0.68, 0.54) * jit;
		if (abs(c - 1.65) < 0.05 && fract(a * 9.0) < 0.5) bed = vec3(0.55, 0.32, 0.22) * jit;
		vec2 rim = half_pool - abs(at.xz);
		if (abs(min(rim.x, rim.y) - 0.34) < 0.06) bed = vec3(0.06, 0.18, 0.36);
	}
	bed *= 0.76 + 0.5 * net(at.xz + at.y);
	vec3 col = mix(vec3(0.07, 0.27, 0.29), bed, exp(-t * vec3(0.30, 0.10, 0.10))) * 0.85;
	// the room in it: rafters, and the candles at its corners
	vec3 m = reflect(d, n);
	float f = 0.03 + 0.85 * pow(1.0 - max(dot(-d, n), 0.0), 4.5);
	vec3 up = roof * (0.75 + 0.35 * step(0.55, fract((p.x + m.x / max(m.y, 0.1) * 3.6) * 0.9)));
	col = mix(col, up, clamp(f, 0.0, 0.8));
	for (int k = 0; k < 4; k++) {
		vec2 corner = vec2(k < 2 ? -1.0 : 1.0, k % 2 == 0 ? -1.0 : 1.0) * (half_pool + 0.2);
		vec3 lamp = normalize(vec3(corner.x - p.x, 0.75, corner.y - p.y));
		col += vec3(1.0, 0.66, 0.30) * pow(max(dot(m, lamp), 0.0), 260.0) * 1.6;
	}
	float splash = length(p - vec2(0.0, -half_pool.y + 0.31));
	col = mix(col, vec3(0.78, 0.86, 0.84), smoothstep(0.22, 0.03, splash) * (0.35 + 0.5 * sn_noise(p * 40.0 + TIME * 5.0)));
	ALBEDO = col;
}
