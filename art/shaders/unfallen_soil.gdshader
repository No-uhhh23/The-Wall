shader_type spatial;
// Earth torn out of the ground (the underside of the Unfallen's hanging street,
// scripts/beyond/unfallen/unfallen_hall.gd): crumbled clods, stones still bedded
// in it, hair roots, dark mould on top going over into dry clay below.
// Everything is laid by place, so pieces run into each other without a seam.

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 mould : source_color = vec3(0.34, 0.25, 0.17);
uniform vec3 clay : source_color = vec3(0.56, 0.42, 0.29);
uniform vec3 dry : source_color = vec3(0.72, 0.59, 0.43);
uniform vec3 stone : source_color = vec3(0.60, 0.56, 0.50);
uniform vec3 root_color : source_color = vec3(0.60, 0.44, 0.27);
uniform vec3 grass : source_color = vec3(0.34, 0.38, 0.20);

varying vec3 v_w;
varying vec3 v_n;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec4 tri(vec3 p, vec3 w) {
	return texture(noise_tex, p.zy) * w.x + texture(noise_tex, p.xz) * w.y + texture(noise_tex, p.xy) * w.z;
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Nearest and second nearest lump, and the nearest one's own number.
vec3 lumps(vec3 p) {
	vec3 id = floor(p - 0.5);
	vec3 best = vec3(9.0, 9.0, 0.0);
	for (int i = 0; i < 8; i++) {
		vec3 c = id + vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1));
		vec3 h = hash3(c);
		float d = length(p - c - 0.18 - h * 0.64);
		if (d < best.x) {
			best = vec3(d, best.x, h.x);
		} else {
			best.y = min(best.y, d);
		}
	}
	return best;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_n);
	vec3 w = abs(n);
	w *= w;
	w /= w.x + w.y + w.z;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(25.0, 70.0, dist);
	vec4 broad = tri(v_w * 0.045, w);
	vec4 mid = tri(v_w * 0.23, w);
	vec4 fine = tri(v_w * 1.1, w);

	vec3 p = v_w + (mid.rgb - 0.5) * 0.28 + (fine.rgb - 0.5) * 0.10;
	vec3 big = lumps(p * 1.15);
	float seam = smoothstep(0.02, 0.24, big.y - big.x);        // dark where clods part
	float clod = (1.0 - big.x) * seam;
	seam = mix(1.0, seam, 0.15 + 0.75 * smoothstep(0.42, 0.62, broad.g * 0.5 + mid.r * 0.5));    // most of it holds together
	float mass = smoothstep(0.30, 0.70, mid.g * 0.6 + broad.b * 0.4);
	float crumb = 0.5;
	float pebble = 0.0;
	float grain = 0.0;
	if (near > 0.0) {
		vec3 small = lumps(p * 4.3 + 7.0);
		crumb = mix(0.5, (1.0 - small.x) * smoothstep(0.0, 0.2, small.y - small.x), near);
		vec3 s = lumps(v_w * vec3(2.1, 2.6, 2.1) + 31.0);
		float size = 0.16 + 0.24 * s.z * s.z;
		pebble = step(0.55, s.z) * smoothstep(size, size - 0.05, s.x) * near;
		grain = s.z;
	}
	// Beds: mould on top of clay, drier and paler where it broke.
	float bed = smoothstep(0.35, 0.65, broad.r * 0.7 + mid.g * 0.4);
	vec3 c = mix(mould, clay, bed);
	c = mix(c, dry, smoothstep(0.55, 0.85, clod + (fine.g - 0.5) * 0.5) * 0.55);
	c *= 0.70 + 0.12 * big.z + 0.36 * mass + (fine.r - 0.5) * 0.35;
	c *= mix(0.55, 1.0, seam) * mix(0.66, 1.12, smoothstep(0.05, 0.6, crumb));
	// Hair roots: thin pale lines, running mostly downward.
	float hair = abs(tri(v_w * vec3(0.62, 0.17, 0.62) + 3.0, w).b - 0.5);
	float roots = (1.0 - smoothstep(0.004, 0.020, hair)) * smoothstep(0.42, 0.60, mid.r) * near;
	c = mix(c, root_color * (0.7 + 0.5 * fine.g), roots * 0.85);
	c = mix(c, stone * (0.55 + 0.45 * grain + (fine.b - 0.5) * 0.3), pebble);
	// Grass where it still lies level.
	float lies = smoothstep(0.55, 0.85, n.y + (mid.b - 0.5) * 0.4);
	c = mix(c, grass * (0.7 + 0.6 * fine.r), lies);

	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	AO = mix(0.55, 1.0, seam);
	AO_LIGHT_AFFECT = 0.5;

	float h = clod * 0.22 + (crumb * 0.05 + pebble * 0.06 + roots * 0.03 + fine.r * 0.03) * near;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	float steep = abs(det);
	grad *= min(1.0, 1.4 * steep / max(length(grad), 1e-6));
	NORMAL = normalize(steep * NORMAL - grad * near * (1.0 - lies * 0.7));
}      // FIRST_PASS
}
