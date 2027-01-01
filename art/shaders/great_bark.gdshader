shader_type spatial;
// The Wall: bark of the Heart Tree (TownMesh.tube: UV.y runs along the limb,
// UV.x round it, in metres). Deep furrows between long plates, moss low down.
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
uniform vec3 furrow : source_color = vec3(0.204, 0.168, 0.138);
uniform vec3 plate_a : source_color = vec3(0.444, 0.370, 0.300);
uniform vec3 plate_b : source_color = vec3(0.501, 0.444, 0.382);
uniform float swell = 0.22;          // metres the limb bulges in and out
uniform float moss_low = 0.28;       // extra moss just over world y 0 (the town)
uniform float wander = 1.0;          // how far the plates stray round the limb: a thin trunk wants less
uniform float fineness = 1.0;        // plates to the metre, against the Heart Tree's
uniform float moss_most = 0.85;      // how thick the moss gets
varying vec3 v_w;
varying vec3 v_wn;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// swellings, the same on both sides of the seam
	VERTEX += NORMAL * (sn_noise(v_w.xz * 1.3 + v_w.y * vec2(0.6, 0.45)) - 0.5) * swell * smoothstep(0.1, 1.0, abs(v_w.y + 1.0));
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 q = UV.yx;
	float n = sn_noise(vec2(q.x * 0.9, q.y * 1.6));
	float bend = (n - 0.5) * 0.9 + (sn_noise(q * vec2(3.1, 2.0) + 7.0) - 0.5) * 0.25;
	float big = abs(sn_noise(vec2(q.x * 0.8, (q.y + bend * 0.45 * wander) * 6.5 * fineness)) - 0.5) * 2.0;
	float small = abs(sn_noise(vec2(q.x * 2.4 + 5.0, (q.y + bend * 0.35 * wander) * 17.0 * fineness)) - 0.5) * 2.0;
	float fine = sn_noise(q * vec2(14.0, 46.0));
	float near = 1.0 - smoothstep(10.0, 40.0, length(VERTEX));
	float h = smoothstep(0.0, 0.30, big) * mix(0.8, smoothstep(0.0, 0.45, small) * 0.45 + 0.55, near) * mix(1.0, 0.86 + 0.14 * fine, near);
	vec3 c = mix(furrow, mix(plate_a, plate_b, n), h);
	float low = 1.0 - smoothstep(0.5, 5.0, v_w.y);
	float moss = smoothstep(0.50, 0.72, sn_fbm(v_w.xz * 0.9 + v_w.y * 0.5) * 0.7 + low * moss_low + max(v_wn.y, 0.0) * 0.35 + (fine - 0.5) * 0.15);
	c = mix(c, vec3(0.075, 0.12, 0.028) * (0.6 + 0.8 * sn_noise(v_w.xz * 23.0 + v_w.y * 19.0)), moss * moss_most);
	v_paint = n;
	ALBEDO = c;
	float hgt = mix(h, 0.9 + fine * 0.3, moss * 0.7);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.07 * (1.0 - smoothstep(8.0, 30.0, length(VERTEX))), det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
