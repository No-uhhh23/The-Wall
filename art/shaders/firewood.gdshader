shader_type spatial;
// The Wall: wood for the fire. Its bark, and the faces the axe has opened (scripts/outpost/reach/places/farms_east.gd).
// bark 1: UV = (metres round the log, metres along it). bark 0: UV = (metres along the grain, metres across it).
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
uniform float bark = 1.0;
uniform float stalk = 0.0;      // 1: a dry reed (bark 0), UV = (metres round it, metres along it)
uniform vec3 pale : source_color = vec3(0.66, 0.53, 0.375);
uniform vec3 deep : source_color = vec3(0.47, 0.335, 0.215);
uniform vec3 plate : source_color = vec3(0.385, 0.325, 0.265);
uniform vec3 furrow : source_color = vec3(0.275, 0.215, 0.160);

varying vec3 v_w;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
// how high the bark stands: long scales, split from one another and broken across
float scales(vec2 p, float px, out float own) {
	p.x += 0.030 * (sn_noise(p * vec2(17.0, 3.0) + 50.0) - 0.5);      // broad scales beside narrow ones
	p.x += 0.034 * (sn_noise(p * vec2(9.0, 7.0)) - 0.5) + 0.010 * (sn_noise(p * vec2(40.0, 26.0)) - 0.5);
	float col = p.x / 0.027;
	float i = floor(col);
	float y = p.y / (0.11 + 0.10 * sn_hash(vec2(i, 8.0))) + 7.0 * sn_hash(vec2(i, 3.0));
	y += 0.9 * (sn_noise(p * vec2(46.0, 19.0)) - 0.5);
	float j = floor(y);
	own = sn_hash(vec2(i, j));
	float gx = min(fract(col), 1.0 - fract(col)) * 0.027;
	float gy = min(fract(y), 1.0 - fract(y)) * 0.15;
	float gap = min(gx, gy * (own > 0.4 ? 0.9 : 3.0) + 0.0012 * step(own, 0.75) + px);      // split lengthwise, only cracked across
	return smoothstep(0.0006, 0.0085 + 1.6 * px, gap + 0.004 * (sn_noise(p * vec2(90.0, 34.0)) - 0.5)) * (0.72 + 0.28 * own);
}

// where the bark has come away: smooth wood beneath, with a broken rim round it
float gone_at(vec2 p) {
	return sn_noise(p * vec2(5.5, 3.2) + 71.0) * 0.7 + sn_noise(p * vec2(23.0, 13.0) + 5.0) * 0.3;
}

float bark_high(vec2 p, float px) {
	float own;
	float h = scales(p, px, own);
	return mix(h, 0.30, smoothstep(0.705, 0.735, gone_at(p)));
}

void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float px = max(length(dFdx(UV)), length(dFdy(UV)));
	float near = 1.0 - smoothstep(0.004, 0.016, px);
	vec3 c;
	float h;
	vec2 rise;      // how much higher one pixel to the right, and one down
	if (bark > 0.5) {
		float own;
		h = scales(UV, px, own);
		float fibre = sn_noise(UV * vec2(260.0, 30.0));
		c = mix(furrow, plate * (0.78 + 0.44 * own), mix(0.74, 0.34 + 0.66 * h, near));
		c *= 0.84 + 0.32 * mix(0.5, fibre, near);
		float gone = gone_at(UV);
		float bare = smoothstep(0.705, 0.735, gone);
		c = mix(c, c * 1.15, smoothstep(0.675, 0.705, gone) * (1.0 - bare));
		c = mix(c, vec3(0.235, 0.187, 0.138) * (0.80 + 0.36 * sn_noise(UV * vec2(120.0, 7.0))), bare);
		h = mix(h, 0.30, bare);
		// worked out at the pixel itself: dFdx(h) is one number for four pixels, and bark came out in little squares
		rise = near > 0.0 ? vec2(bark_high(UV + dFdx(UV), px), bark_high(UV + dFdy(UV), px)) - h : vec2(0.0);
		c = mix(c, c * vec3(1.16, 1.00, 0.78), smoothstep(0.45, 0.7, sn_noise(UV * 7.0)));
		c = mix(c, vec3(0.30, 0.33, 0.25) * (0.6 + 0.5 * own), 0.55 * h * smoothstep(0.60, 0.74, sn_fbm(UV * 9.0 + 30.0)));      // grey-green where it lay north
	} else {
		vec2 p = stalk > 0.5 ? UV.yx + vec2(0.0, 0.35 * floor(v_w.y * 3.0)) : UV;
		p.y += 0.010 * sn_noise(vec2(p.x * 5.0, p.y * 9.0));
		float year = sn_noise(vec2(p.x * 1.2, p.y * 95.0));
		float fibre = sn_noise(vec2(p.x * 11.0, p.y * 420.0)) * 0.6 + sn_noise(vec2(p.x * 24.0, p.y * 900.0)) * 0.4;
		h = mix(0.5, fibre * 0.6 + year * 0.4, near);
		c = mix(deep, pale, 0.25 + 0.75 * smoothstep(0.25, 0.75, year));
		c *= 0.80 + 0.40 * mix(0.5, fibre, near);
		float shred = smoothstep(0.70, 0.80, sn_noise(vec2(p.x * 7.0, p.y * 150.0)));
		c = mix(c, deep * 0.55, shred * 0.7 * near);      // splits that ran on
		c = mix(c, c * vec3(0.82, 0.84, 0.88), 0.6 * smoothstep(0.42, 0.7, sn_fbm(p * vec2(4.0, 12.0) + 9.0)));      // some rain since
		if (stalk > 0.5) {      // here bleached, there gone brown, and dark where it lies under another
			float age = sn_fbm(v_w.xz * 2.1 + v_w.y * 1.7);
			c *= 0.74 + 0.58 * sn_noise(v_w.xz * 13.0 + v_w.y * 5.0);
			c = mix(c, c * vec3(1.20, 1.05, 0.80), smoothstep(0.42, 0.66, age));
		}
	}
	if (bark < 0.5) rise = vec2(dFdx(h), dFdy(h)) * (1.0 - smoothstep(0.0008, 0.0026, px));
	// the relief, from the height itself
	vec3 vx = dFdx(VERTEX);
	vec3 vy = dFdy(VERTEX);
	vec3 r1 = cross(vy, NORMAL);
	vec3 r2 = cross(NORMAL, vx);
	float det = dot(vx, r1);
	vec3 grad = sign(det) * (rise.x * r1 + rise.y * r2) * (bark > 0.5 ? 0.0042 : 0.0016) * near;
	NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - clamp(grad, vec3(-abs(det)), vec3(abs(det))));
	v_paint = h;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
