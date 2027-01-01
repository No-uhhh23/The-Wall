shader_type spatial;
// The Wall: the Heart Tree's trunk and roots (tools/sculpt/heart_tree.py), bark
// like great_bark's but on one skin. UV and UV2 are where the spot sits on its
// two nearest limbs (x round it, y along it, metres); COLOR: r open (1) or in a
// crease (0), g share of the first limb, b earth instead of bark, a how much the
// heart in the hollow shines on it. Light runs up the furrows with every beat.
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/heart_beat.gdshaderinc"
uniform float emission_energy = 1.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.72, 0.5, 1.0);
varying float v_d;      // from the heart
varying vec3 v_w;
varying vec3 v_wn;
varying float v_y;      // above the paving

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_y = VERTEX.y;
	v_d = distance(VERTEX, HEART_AT);
}

// x: height of the bark, y: its slow colour noise
vec2 bark(vec2 q, float near) {
	float n = sn_noise(vec2(q.x * 0.9, q.y * 1.6));
	float bend = (n - 0.5) * 0.9 + (sn_noise(q * vec2(3.1, 2.0) + 7.0) - 0.5) * 0.25;
	float big = abs(sn_noise(vec2(q.x * 0.8, (q.y + bend * 0.45) * 6.5)) - 0.5) * 2.0;
	float small = abs(sn_noise(vec2(q.x * 2.4 + 5.0, (q.y + bend * 0.35) * 17.0)) - 0.5) * 2.0;
	return vec2(smoothstep(0.0, 0.30, big) * mix(0.8, smoothstep(0.0, 0.45, small) * 0.45 + 0.55, near), n);
}

// How far q is from a winding line, in line widths. The field's own steepness is
// divided out, so a thread keeps its width instead of pooling where the noise is flat.
float thread(float n, float per_metre, float width) {
	float steep = fwidth(n) / max(per_metre, 1e-5);
	return smoothstep(0.02, 0.16, steep) * (1.0 - smoothstep(0.15, 1.0, abs(n - 0.5) / (max(steep, 0.05) * width + fwidth(n) * 0.7)));
}

// Veins of light: long winding threads that split and meet again.
float vein(vec2 q) {
	float px = length(fwidth(q));
	float bend = (sn_noise(q * vec2(1.3, 0.55) + 3.0) - 0.5) * 0.7;
	float n = sn_noise(vec2(q.x * 1.15 + bend, q.y * 0.19 + 9.0));
	float m = sn_noise(vec2(q.x * 2.3 - bend, q.y * 0.34 + 31.0));
	float swell = 0.6 + 0.8 * sn_noise(q * vec2(0.7, 1.1) + 50.0);
	return clamp(thread(n, px, 0.050 * swell) + thread(m, px, 0.028 * swell) * 0.6 * smoothstep(0.42, 0.6, sn_noise(q * 0.4)), 0.0, 1.0);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(10.0, 40.0, dist);
	vec2 b = vec2(0.5);
	float fine = 0.5;
	float earth = smoothstep(0.35, 0.65, COLOR.b + (sn_noise(v_w.xz * 9.0) - 0.5) * 0.5);
	if (earth < 0.99) {
		b = bark(UV.yx, near);
		fine = sn_noise(UV.yx * vec2(14.0, 46.0));
		if (COLOR.g < 0.98) {       // two limbs grown together: the taller plate wins
			vec2 o = bark(UV2.yx, near);
			float k = smoothstep(0.3, 0.7, COLOR.g + (b.x - o.x) * 0.22);
			b = mix(o, b, k);
			fine = mix(sn_noise(UV2.yx * vec2(14.0, 46.0)), fine, k);
		}
	}
	float h = b.x * mix(1.0, 0.86 + 0.14 * fine, near);
	vec3 c = mix(vec3(0.034, 0.024, 0.017), mix(vec3(0.165, 0.112, 0.073), vec3(0.215, 0.165, 0.120), b.y), h);
	// worn pale on the low roots, where everybody steps
	c = mix(c, vec3(0.29, 0.235, 0.18) * (0.55 + 0.45 * h), smoothstep(0.72, 1.0, v_wn.y) * (1.0 - smoothstep(0.12, 0.45, v_y)) * 0.5);
	c *= mix(0.5, 1.15, smoothstep(0.0, 0.55, COLOR.r));
	// earth: crumbs, a few pebbles, dark in the joints
	float crumb = sn_noise(v_w.xz * 31.0 + v_w.y * 17.0);
	float clod = sn_fbm(v_w.xz * 6.0);
	vec3 dirt = mix(vec3(0.052, 0.036, 0.023), vec3(0.135, 0.098, 0.064), clod * 0.7 + crumb * 0.4);
	float grit = smoothstep(0.80, 0.86, sn_noise(v_w.xz * 17.0 + 40.0)) * near;
	dirt = mix(dirt, vec3(0.26, 0.235, 0.20), grit * 0.6);
	c = mix(c, dirt * mix(0.6, 1.0, COLOR.r), earth);
	// moss: in the shade of the buttresses, along the tops, where bark meets earth
	float low = 1.0 - smoothstep(0.1, 3.2, v_y);
	float foot = 1.0 - abs(COLOR.b - 0.5) * 2.0;
	float moss = smoothstep(0.50, 0.70, sn_fbm(v_w.xz * 0.9 + v_w.y * 0.5) * 0.70 + low * 0.11 + max(v_wn.y, 0.0) * 0.15 * (1.0 - earth)
			+ foot * 0.07 + (fine - 0.5) * 0.15 + (crumb - 0.5) * 0.12 - smoothstep(3.0, 9.0, v_y) * 0.1);
	float tuft = sn_noise(v_w.xz * 23.0 + v_w.y * 19.0);
	c = mix(c, vec3(0.075, 0.12, 0.028) * (0.6 + 0.8 * tuft), moss * 0.85);
	v_paint = b.y;
	ALBEDO = c;
	float hgt = mix(mix(h, 0.5 + clod * 0.5 + crumb * 0.25 + grit * 0.3, earth), 0.9 + tuft * 0.3, moss * 0.7);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	// light in the wood
	float lit = vein(UV) * smoothstep(0.55, 0.9, COLOR.g) * (1.0 - earth);
	float glow = sn_noise(UV * vec2(0.5, 0.35) + 20.0);
	lit *= smoothstep(0.30, 0.62, glow + 0.45 * exp(-v_d * 0.22)) * (1.0 - smoothstep(16.0, 24.0, v_d));
	float beat = heart_beat(TIME - v_d / 7.0);
	vec3 hue = mix(vec3(1.0, 0.36, 0.05), vec3(1.0, 0.13, 0.24), smoothstep(3.0, 15.0, v_d));
	float hollow = COLOR.a * COLOR.a * (0.35 + 0.65 * h);
	EMISSION = (hue * lit * (0.38 + 1.15 * beat) + vec3(1.0, 0.30, 0.05) * hollow * (0.42 + 0.32 * heart_beat(TIME))) * emission_energy;
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * mix(0.07, 0.03, earth) * (1.0 - smoothstep(8.0, 30.0, dist)), det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
