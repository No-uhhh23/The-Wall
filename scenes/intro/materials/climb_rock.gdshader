shader_type spatial;
// The cliff the intro climbs: warm sandstone in banded strata, dark water
// streaks running down the face, moss and grass on every shelf, pale lichen.
// Vertex colour: r = how sheltered the spot is (recesses darker),
// g = a per-rock tint shift (0.5 = none). Statues and boulders reuse it.
render_mode cull_back, depth_draw_opaque;

// Seamless smooth noise shared with the land beyond (ClimbScenery sets it).
// Not style_noise's value noise: its square cells show as boxes on a cliff.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;

uniform bool use_vertex_color = true;
uniform vec4 stone_a : source_color = vec4(0.70, 0.53, 0.38, 1.0);
uniform vec4 stone_b : source_color = vec4(0.60, 0.42, 0.31, 1.0);
uniform vec4 stone_c : source_color = vec4(0.79, 0.66, 0.50, 1.0);
uniform vec4 stone_d : source_color = vec4(0.52, 0.39, 0.33, 1.0);
uniform vec4 moss_color : source_color = vec4(0.40, 0.55, 0.24, 1.0);
uniform vec4 moss_light : source_color = vec4(0.62, 0.70, 0.30, 1.0);
uniform vec4 lichen_color : source_color = vec4(0.86, 0.84, 0.62, 1.0);
uniform float band_scale = 0.045;
uniform float moss_amount : hint_range(0.0, 1.0) = 1.0;
uniform float streaks : hint_range(0.0, 1.0) = 0.5;
uniform float tint_shift : hint_range(-1.0, 1.0) = 0.0;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_wp;
varying vec3 v_wn;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 strata(float t) {
	t = fract(t) * 4.0;
	vec3 a = stone_a.rgb, b = stone_b.rgb, c = stone_c.rgb, d = stone_d.rgb;
	if (t < 1.0) return mix(a, b, smoothstep(0.55, 1.0, t));
	if (t < 2.0) return mix(b, c, smoothstep(1.7, 2.0, t));
	if (t < 3.0) return mix(c, a, smoothstep(2.6, 3.0, t));
	return mix(a, d, smoothstep(3.0, 3.25, t) * (1.0 - smoothstep(3.75, 4.0, t)));
}

vec4 nz(vec2 uv) {
	return texture(noise_tex, uv);
}

void fragment() {
	vec3 p = v_wp;
	vec2 q = vec2(p.x + p.z * 0.23, p.y + p.z * 0.41);   // the face laid flat
	vec4 broad = nz(vec2(0.91 * q.x - 0.41 * q.y, 0.41 * q.x + 0.91 * q.y) / 251.0);
	// Band height varies: bands thicken, thin and change order up the cliff.
	vec4 layer = nz(vec2(p.x / 1900.0, p.y / 163.0));
	float warp = (broad.r - 0.5) * 0.9 + (layer.r - 0.5) * 0.9;
	float sheltered = use_vertex_color ? COLOR.r : 0.0;
	float tint = (use_vertex_color ? COLOR.g - 0.5 : 0.0) + tint_shift;
	vec3 c = strata(p.y * band_scale + warp + tint * 0.5 + 0.3);
	// Fine bedding lines inside each band.
	float bed = nz(vec2((p.x + p.z) / 127.0 + p.y / 7.3, p.y / 2.9 + broad.g * 2.0)).g;
	c *= (0.94 + bed * 0.12) * (0.9 + layer.g * 0.2);
	// Dark water streaks running down from the shelves.
	float h = p.x + p.z * 0.5 + (broad.g - 0.5) * 7.0;
	float st = nz(vec2(h / 21.0, p.y / 530.0 + h / 67.0)).g;
	st = smoothstep(0.58, 0.85, st) * (0.6 + 0.4 * nz(vec2(h / 7.7, p.y / 61.0)).g);
	c *= 1.0 - st * streaks * 0.45;
	// Recesses and cracks.
	c *= 1.0 - sheltered * 0.38;
	float n_paint = nz(vec2(0.74 * q.x + 0.67 * q.y, -0.67 * q.x + 0.74 * q.y) / 17.3 + broad.gr * 0.5).g;
	// Moss and grass on anything facing up.
	float up = v_wn.y + (n_paint - 0.5) * 0.5;
	float patchy = smoothstep(0.25, 0.65, nz((p.xz + p.y * 0.7) / 89.0).g);
	float moss = smoothstep(0.38, 0.62, up) * moss_amount * (0.35 + 0.65 * patchy);
	vec3 mc = mix(moss_color.rgb, moss_light.rgb, smoothstep(0.4, 0.8, nz(p.zx / 41.0).g));
	mc *= (0.62 + 0.62 * nz((p.xz + p.y * 0.4) / 1.3).g) * vec3(0.92, 0.86, 0.86);   // tufts, not paint
	c = mix(c, mc, moss);
	// Moss creeping down into sheltered cracks.
	c = mix(c, moss_color.rgb * 0.85, smoothstep(0.55, 0.9, sheltered) * smoothstep(0.5, 0.75, n_paint) * 0.6 * moss_amount);
	// Pale lichen spots on the sunny faces.
	float li = smoothstep(0.74, 0.84, nz(q / 2.3 + broad.rg).g) * smoothstep(0.45, 0.7, nz(q.yx / 23.0).g);
	c = mix(c, lichen_color.rgb, li * 0.3 * (1.0 - moss));
	// Near enough to touch: split along its beds and joints, chipped, pitted.
	float px = length(fwidth(p));
	float near = 1.0 - smoothstep(0.02, 0.16, px);
	float hgt = 0.0;
	if (near > 0.0) {
		float wob = nz(q / 13.0).g;
		// beds step out and in, joints run down through a few beds at a time
		float by = p.y / 1.35 + wob * 2.6 + broad.r * 3.0;
		float bf = fract(by);
		float ledge = smoothstep(0.0, 0.22, bf) * (1.0 - smoothstep(0.80, 1.0, bf));
		float jx = (p.x + p.z * 0.6) / 1.9 + wob * 1.7 + floor(by) * 0.37;
		float jf = abs(fract(jx) - 0.5) * 2.0;
		float joint = smoothstep(0.90, 0.985, jf + (nz(q / 3.1).g - 0.5) * 0.10) * smoothstep(0.35, 0.6, nz(vec2(floor(jx) * 0.31, p.y / 19.0)).g);
		vec4 grit = nz(q / 1.7 + p.z * 0.13);
		float pits = nz(q / 0.43).g;
		float crack = (1.0 - smoothstep(0.0, 0.03, abs(nz(vec2(q.x / 5.0, q.y / 17.0) + 0.37).g - 0.5))) * smoothstep(0.5, 0.7, nz(q / 29.0).g) * 0.7;
		hgt = ledge * 0.34 - joint * 0.30 - crack * 0.10 + grit.g * 0.12 + pits * 0.02;
		float keep = 1.0 - moss * 0.8;
		float dark = (1.0 - ledge) * 0.30 + joint * 0.45 + crack * 0.30;
		c *= 1.0 - clamp(dark, 0.0, 0.62) * near * keep;
		c *= 1.0 + (grit.g - 0.5) * 0.55 * near * keep;
		c = mix(c, vec3(dot(c, vec3(0.34, 0.5, 0.16))) * vec3(1.02, 1.0, 0.95), 0.28 * near * keep);   // dust and weather
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2) * near * keep * 0.55, det));
	}
	// Painterly breakup.
	c *= 0.92 + n_paint * 0.16;
	v_paint = n_paint;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
