shader_type spatial;
// The cliff the intro climbs: warm sandstone in banded strata, dark water
// streaks running down the face, moss and grass on every shelf, pale lichen.
// Vertex colour: r = how sheltered the spot is (recesses darker),
// g = a per-rock tint shift (0.5 = none). Statues and boulders reuse it.
render_mode cull_back, depth_draw_opaque;

// The photographs of the land beyond (rock_tri) carry the grain; the colours are laid in here.
// ClimbScenery.rock_material sets the textures.
#include "res://art/shaders/include/terrain_common.gdshaderinc"

uniform bool use_vertex_color = true;
uniform bool color_is_openness = false;   // the Warden: a sculpt whose COLOR.r says how open a spot is
uniform vec4 stone_a : source_color = vec4(0.70, 0.53, 0.38, 1.0);
uniform vec4 stone_b : source_color = vec4(0.60, 0.42, 0.31, 1.0);
uniform vec4 stone_c : source_color = vec4(0.79, 0.66, 0.50, 1.0);
uniform vec4 stone_d : source_color = vec4(0.52, 0.39, 0.33, 1.0);
uniform vec4 moss_color : source_color = vec4(0.27, 0.32, 0.13, 1.0);
uniform vec4 moss_light : source_color = vec4(0.47, 0.46, 0.21, 1.0);
uniform vec4 lichen_color : source_color = vec4(0.86, 0.84, 0.62, 1.0);
uniform float band_scale = 0.045;
uniform float moss_amount : hint_range(0.0, 1.0) = 1.0;
uniform float streaks : hint_range(0.0, 1.0) = 0.5;
uniform float turf_mat : hint_range(0.0, 1.0) = 0.0;   // 1: torn turf hanging over the edge; COLOR.r .3 at the top .. .8 at the torn end
uniform float tint_shift : hint_range(-1.0, 1.0) = 0.0;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM   // the bumps would catch it as hard white flecks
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

float n_stain(vec3 p) {
	return texture(noise_tex, vec2(p.x / 5.3, p.y / 71.0)).g;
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
	if (color_is_openness) {
		sheltered = clamp(1.15 - COLOR.r * 1.25, 0.0, 1.0);
		tint = tint_shift;
	}
	// Old faults: every fifty metres or so the whole pile has slipped up or down.
	float fault = p.x / 57.0 + p.y / 410.0 + (broad.g - 0.5) * 0.35 + 0.31;
	float slip = fract(sin(floor(fault) * 12.9898) * 437.585) - 0.5;
	float gap = min(fract(fault), 1.0 - fract(fault)) * 57.0;
	if (color_is_openness) {
		slip = 0.0;
		gap = 9.0;
	}
	float level = p.y * band_scale * (0.62 + 0.5 * layer.b) + warp + slip * 0.9 + tint * 0.5 + 0.3;
	vec3 c = strata(level);
	// Whole stretches where the colours have run together: no neat layer cake.
	vec3 plain = (stone_a.rgb * 1.6 + stone_b.rgb + stone_c.rgb * 0.7) / 3.3;
	c = mix(c, plain, 0.15 + 0.60 * smoothstep(0.38, 0.62, nz(vec2(p.x / 233.0 + 0.4, p.y / 139.0 + p.x / 710.0)).g));
	c *= 1.0 - 0.38 * smoothstep(0.9, 0.1, gap + (broad.r - 0.5) * 0.8);
	// Fine bedding lines inside each band.
	float bed = nz(vec2((p.x + p.z) / 127.0 + p.y / 7.3, p.y / 2.9 + broad.g * 2.0)).g;
	c *= (0.94 + bed * 0.12) * (0.9 + layer.g * 0.2);
	// Dark water streaks running down from the shelves.
	float h = p.x + p.z * 0.5 + (broad.g - 0.5) * 7.0;
	float st = nz(vec2(h / 21.0, p.y / 530.0 + h / 67.0)).g;
	st = smoothstep(0.58, 0.85, st) * (0.6 + 0.4 * nz(vec2(h / 7.7, p.y / 61.0)).g);
	c *= 1.0 - st * streaks * 0.45;
	// And here and there a broad black stain below a seep, frayed at its edges.
	float seep = nz(vec2(p.x / 171.0 + 0.13, p.y / 613.0 + 0.5)).g;
	seep = smoothstep(0.55, 0.70, seep + (nz(vec2(h / 9.1, p.y / 97.0)).g - 0.5) * 0.30);
	c = mix(c, c * vec3(0.50, 0.49, 0.53), seep * streaks * 1.1 * (0.5 + 0.5 * n_stain(p)));
	// Recesses and cracks.
	c *= 1.0 - sheltered * 0.38;
	float n_paint = nz(vec2(0.74 * q.x + 0.67 * q.y, -0.67 * q.x + 0.74 * q.y) / 17.3 + broad.gr * 0.5).g;
	// Moss and grass on anything facing up.
	float up = v_wn.y + (n_paint - 0.5) * 0.5;
	float patchy = smoothstep(0.25, 0.65, nz((p.xz + p.y * vec2(0.3, -0.7)) / 89.0).g);
	float moss = smoothstep(0.38, 0.62, up) * moss_amount * (0.35 + 0.65 * patchy);
	vec3 mc = mix(moss_color.rgb, moss_light.rgb, smoothstep(0.4, 0.8, nz(p.zx / 41.0).g));
	c = mix(c, moss_color.rgb * 0.8, smoothstep(0.55, 0.9, sheltered) * smoothstep(0.52, 0.8, n_paint) * 0.45 * moss_amount);   // creeping down sheltered cracks
	// The stone itself: split beds from a photograph, twice, the finer one only near enough to touch.
	vec3 n = normalize(v_wn);
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	float dist = length(VERTEX);
	float detail = 1.0 - smoothstep(70.0, 150.0, dist);
	Surf r = rock_tri(L_STRATA, p, dx, dy, n, dist > 260.0 ? 26.0 : 7.5, vec2(3.1), detail, 1.7);
	vec3 mean = vec3(0.299, 0.587, 0.114);
	float grain = dot(r.albedo, mean) / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(L_STRATA)), 9.0).rgb, mean), 0.03);
	float touch = 1.0 - smoothstep(5.0, 22.0, dist);
	vec3 rn = r.n;
	if (touch > 0.0) {
		Surf f = rock_tri(L_ROCK, p, dx, dy, n, 2.3, vec2(7.7), touch, 1.3);
		float g2 = dot(f.albedo, mean) / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(L_ROCK)), 9.0).rgb, mean), 0.03);
		grain *= mix(1.0, g2, 0.55 * touch);
		rn = normalize(rn + (f.n - n) * 0.8 * touch);
	}
	c *= clamp(mix(1.0, grain, mix(0.92, 0.45, smoothstep(60.0, 220.0, dist))), 0.30, 1.55);
	// Moss lies on it: cushions that stop where the stone stands proud.
	moss = smoothstep(0.30, 0.62, moss + (0.5 - r.height) * 0.9 * step(0.02, moss));
	if (moss > 0.01) {
		vec4 turf = texture(albedo_height, vec3(p.xz / 2.1 + p.y * vec2(0.13, -0.31), float(L_GRASS)));
		float tl = dot(turf.rgb, mean) / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(L_GRASS)), 9.0).rgb, mean), 0.03);
		c = mix(c, mc * clamp(tl, 0.35, 1.7), moss * 0.93);
		rn = normalize(mix(rn, n, moss * 0.6));
	}
	// Pale lichen on the sunny faces.
	float li = smoothstep(0.72, 0.90, nz(q / 2.3 + broad.rg).g) * smoothstep(0.45, 0.7, nz(q.yx / 23.0).g);
	c = mix(c, lichen_color.rgb * clamp(grain, 0.5, 1.2), li * 0.22 * (1.0 - moss) * detail);
	if (turf_mat > 0.0) {
		float down = (COLOR.r - 0.3) * 2.0;
		vec4 tf = texture(albedo_height, vec3(vec2(p.x, p.y + p.z) / 1.3, float(L_GRASS)));
		vec4 so = texture(albedo_height, vec3(vec2(p.x, p.y) / 1.1, float(L_DIRT)));
		float torn = nz(vec2(p.x / 1.9, p.y / 9.0)).g;
		if (down > 0.35 + torn * 0.95) discard;
		vec3 g = mix(moss_color.rgb, moss_light.rgb, tf.a) * (0.35 + 1.5 * dot(tf.rgb, mean) / 0.25 * 0.5);
		c = mix(g, so.rgb * vec3(0.55, 0.48, 0.42), smoothstep(0.32, 0.62, down + (torn - 0.5) * 0.5));
		rn = n;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(rn, 0.0)).xyz);
	// Painterly breakup.
	c *= 0.92 + n_paint * 0.16;
	v_paint = n_paint;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
