shader_type spatial;
// The Wall: the outpost ground. Grass with soft lighter patches and tiny
// flowers, worn dirt paths, cobbled streets and flagstone plazas, all painted
// from one mask texture the town builder bakes from its road network.
// Edges are pushed around by noise so paths fray into the grass instead of
// ending on a ruler line. Same toon light as the rest of the art style.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/turf_paint.gdshaderinc"

// R = dirt path, G = cobbles, B = flagstones, A = stream bank / wet earth.
uniform sampler2D mask_tex : filter_linear, repeat_disable;
// World rect the mask covers: (min x, min z, size x, size z).
uniform vec4 mask_rect = vec4(-272.0, -200.0, 544.0, 240.0);
// Where in a dirt lane this is: R = metres from its middle (0.5 + m / 8), G = how much of a lane it is (0 at crossings).
uniform float open_land = 0.0;      // outside the town (1) bare earth thins out into the turf over metres, without a kerb. town_grass.gdshader too
uniform sampler2D lane_tex : filter_linear, repeat_disable;
uniform float stone_range = 44.0;   // cobbles.gd RANGE

group_uniforms grass;
uniform vec4 grass_color : source_color = vec4(0.36, 0.41, 0.23, 1.0);
uniform vec4 grass_light : source_color = vec4(0.54, 0.54, 0.31, 1.0);
uniform vec4 grass_shade : source_color = vec4(0.23, 0.31, 0.20, 1.0);
uniform float flower_density : hint_range(0.0, 0.2) = 0.03;
group_uniforms paths;
uniform vec4 dirt_color : source_color = vec4(0.56, 0.45, 0.32, 1.0);
uniform vec4 joint_color : source_color = vec4(0.36, 0.34, 0.27, 1.0);
uniform vec4 wet_color : source_color = vec4(0.30, 0.34, 0.22, 1.0);
uniform float edge_noise : hint_range(0.0, 1.0) = 0.45;
uniform float bump_strength : hint_range(0.0, 4.0) = 1.0;
group_uniforms;

#define TOON_NO_RIM
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

vec3 voronoi(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + h2(i + g) * 0.85 + 0.075 - f;
			float d = dot(r, r);
			if (d < f1) { f2 = f1; f1 = d; id = i + g; }
			else if (d < f2) { f2 = d; }
		}
	}
	return vec3(sqrt(f1), sqrt(f2), h2(id).x);
}

float frayed(float m, float n) {
	// Turn a soft mask into a ragged edge.
	return smoothstep(0.42, 0.58, m + (n - 0.5) * edge_noise);
}

// The paving past the last real stone: the same stones as cobbles.gdshader
// lays, in the same colours. It had colours of its own, twice as light, and
// every street and the plaza turned white 40 m away. rgb, a = height.
vec4 far_stones(vec2 xz, float size, float joint, float mossy, float fp) {
	vec3 v = voronoi(xz / size);
	vec3 h = fract(v.z * vec3(1.0, 7.13, 23.7));
	vec3 c = mix(vec3(0.50, 0.47, 0.42), vec3(0.60, 0.56, 0.49), h.x);
	c = mix(c, vec3(0.50, 0.43, 0.35), step(0.80, h.y) * 0.65);
	c = mix(c, vec3(0.44, 0.415, 0.375), step(h.y, 0.22) * 0.8);
	c = mix(c, vec3(0.63, 0.585, 0.50), step(0.90, h.z) * 0.7);
	// no finer than a pixel: whole stones blend into their average before they can flicker
	float seen = 1.0 - smoothstep(size * 0.35, size * 1.1, fp);
	c = mix(vec3(0.532, 0.493, 0.432), c, seen);
	c = pow(c, vec3(2.1)) * mix(0.90, 0.70 + 0.40 * h.z, seen);
	float up = mix(0.75, smoothstep(0.0, joint * 2.0, v.y - v.x), seen);
	// trodden, stained and dry stretches some metres wide
	c *= (0.66 + 0.72 * sn_fbm(xz * 0.21 + 60.0)) * (0.84 + 0.32 * sn_noise(xz * 0.9 + 17.0));
	c = mix(joint_color.rgb * 0.7, c, up);
	c = mix(c, vec3(0.055, 0.089, 0.024), smoothstep(0.52, 0.86, mossy + 0.12 - up * 0.10) * 0.6);
	return vec4(c, up);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Paving has a bed: the land lies a hand lower there, and the stones
	// (cobbles.gd) fill it back up to where you walk.
	vec4 bed = textureLod(mask_tex, (v_world_pos.xz - mask_rect.xy) / mask_rect.zw, 0.0);
	VERTEX.y -= 0.045 * smoothstep(0.3, 0.8, max(bed.g, bed.b));
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 xz = v_world_pos.xz;
	vec2 muv = (xz - mask_rect.xy) / mask_rect.zw;
	vec4 m = texture(mask_tex, muv);
	vec2 ddx = dFdx(xz);
	vec2 ddy = dFdy(xz);
	float wide = length(fwidth(xz));
	float dist = distance(v_world_pos, CAMERA_POSITION_WORLD);
	// This shader fills half the screen and is nearly all noise, so each kind of ground is only worked out where some
	// of it shows: no turf under whole paving or in the middle of a lane, no earth and no water under open grass.
	float n1 = 0.5;
	float n2 = 0.5;
	bool open_turf = max(max(m.r, m.g), max(m.b, m.a)) < 0.01;
	if (!open_turf) {
		n1 = sn_fbm(xz * 0.35);
		n2 = sn_noise(xz * 2.2);
	}
	float edge_n = n1 * 0.7 + n2 * 0.3;
	float cob = m.g > 0.18 ? frayed(m.g, edge_n) : 0.0;
	float flag = m.b > 0.18 ? frayed(m.b, edge_n) : 0.0;
	bool buried = max(cob, flag) >= 1.0;      // whole paving on top: nothing below it is seen

	// Where the lane is: how far into it (into), and the grass on its crown (tuft).
	float near_e = 1.0 - smoothstep(22.0, 55.0, dist);
	bool earth_here = m.r > 0.01 && !buried;
	float into = -0.5;
	float crown = 0.0;
	float side = 0.0;
	float rut = 0.0;
	float soft = 0.0;
	float blob = 0.0;
	float lane_side = 1.0;
	float tuft = 0.0;
	float lane_dirt = earth_here ? frayed(m.r, edge_n) : 0.0;
	if (earth_here && open_land > 0.0) lane_dirt = mix(lane_dirt, smoothstep(0.16, 0.86, m.r + (edge_n - 0.5) * 0.7 + (n2 - 0.5) * 0.45 + (sn_noise(xz * 0.9 + 33.0) - 0.5) * 0.45), open_land * 0.9);
	if (earth_here) {
		into = m.r - 0.5 + (edge_n - 0.5) * edge_noise * 0.7 + (sn_noise(xz * 1.15 + 80.0) - 0.5) * 0.66 + (sn_noise(xz * 4.7 + 9.0) - 0.5) * 0.20;
		into += open_land * ((sn_noise(xz * 2.3 + 51.0) - 0.5) * 0.50 + (sn_noise(xz * 9.0 + 17.0) - 0.5) * 0.34);
		earth_here = max(lane_dirt * (1.0 - near_e), step(-0.36, into) * near_e) > 0.0;
	}
	if (earth_here) {
		// Cart ruts: two hollows that wander, deep where the ground is soft and gone where it is hard, with a
		// crown between them where nobody treads. Rain stands in the lowest stretches.
		vec2 lane = texture(lane_tex, muv).rg;
		if (lane.g > 0.0) {
			float off = (lane.r - 0.5) * 8.0 + (sn_noise(xz * 0.31 + 17.0) - 0.5) * 0.9 + (sn_noise(xz * 1.3 + 3.0) - 0.5) * 0.16;
			soft = smoothstep(0.30, 0.62, sn_fbm(xz * 0.13 + 57.0));
			lane_side = off < 0.0 ? -1.0 : 1.0;
			blob = smoothstep(0.36, 0.66, sn_noise(xz * 0.47 + 5.0 + 23.0 * step(0.0, off)) * 0.75 + sn_noise(xz * 1.7 + 41.0) * 0.25);      // here it has run together, there it is dry
			rut = (1.0 - smoothstep(0.05, mix(0.28, 0.62, blob), abs(abs(off) - 0.74))) * lane.g * mix(0.25, 1.0, soft);
			crown = (1.0 - smoothstep(0.18, 0.48, abs(off))) * lane.g;
			side = smoothstep(1.15, 1.75, abs(off)) * lane.g;
			// the crown greens over where the lane is quiet
			if (crown > 0.0) {
				tuft = crown * smoothstep(0.46, 0.66, sn_noise(xz * 1.9 + 31.0) * 0.6 + sn_fbm(xz * 0.21 + 8.0) * 0.5);
			}
		}
	}
	// Grass creeping in where the path is barely used.
	float creep = smoothstep(0.55, 0.8, n2) * (1.0 - smoothstep(0.6, 0.95, m.r)) * 0.7;
	bool all_earth = earth_here && tuft <= 0.0 && creep <= 0.0
		&& (near_e >= 1.0 || lane_dirt >= 1.0) && (near_e <= 0.0 || into > 0.36);

	// Grass: big lighter patches, darker hollows, flecks of flowers.
	float close = 1.0 - smoothstep(20.0, 45.0, dist);
	vec3 c = vec3(0.0);
	float hgt = 0.5;
	float foot = 0.0;
	if (!buried && !all_earth) {
		float patches;
		float hollow;
		float wood = tp_wood(xz);      // the Wallwood's floor creeping in
		c = tp_turf(xz, grass_color.rgb, grass_light.rgb, grass_shade.rgb, wood, patches, hollow);
		c = tp_lawn_hue(c, xz, tp_mown(xz));
		// Worn thin beside the streets and on a few spots where people stand about.
		float worn = smoothstep(0.12, 0.45, max(max(m.r, m.g), m.b)) * 0.55 + smoothstep(0.66, 0.82, sn_fbm(xz * 0.17 + 33.0)) * 0.6;
		worn = max(worn, hollow * 0.75 * wood);
		foot = tp_foot(xz);
		worn = max(worn, max(foot * 0.85, smoothstep(0.03 + 0.25 * sn_noise(xz * 0.6 + 50.0), 0.48, m.r) * (1.0 - smoothstep(0.55, 0.75, m.r)) * 0.8));      // soil between the tufts beside a lane and round a stone
		float leaves = 0.0;
		if (dist < 60.0) {      // (tp_detail lays none further off)
			leaves = wood < 1.0 ? smoothstep(0.62, 0.8, sn_fbm(xz * 0.09 + 5.0)) * 0.35 : 0.0;
			leaves = mix(leaves, wood > 0.0 ? mix(0.25, 1.0, smoothstep(0.35, 0.65, sn_fbm(xz * 0.2 + 25.0))) : 0.0, wood);
		}
		c = tp_detail(c, xz, ddx, ddy, mix(dirt_color.rgb * vec3(0.46, 0.50, 0.40), vec3(0.115, 0.075, 0.045), wood), worn, leaves, dist, hgt);
		c = tp_afar(c, xz, wide, dist, worn * (1.0 - wood), wood);
		if (close > 0.01) {
			tp_flowers(c, xz, ddx, ddy, flower_density * 4.0 * (0.4 + patches) * (1.0 - wood) * (1.0 - worn), close);
		}
	}

	// Dirt paths: packed earth, wheel ruts, pebbles.
	// From near, the turf wears away over a stride: bitten out by feet and wheels, its tussocks standing on in the
	// trodden earth. (town_grass.gdshader does the same sum, so the blades thin out with it.)
	float pool = 0.0;
	into += (0.40 - hgt) * 0.42 + (tp_crumb(xz) - 0.5) * 0.22 * close;
	float dirt = earth_here ? mix(lane_dirt, smoothstep(-0.09 - 0.14 * open_land, 0.11 + 0.20 * open_land, into), near_e) : 0.0;
	hgt += 0.8 * near_e * smoothstep(0.02, 0.2, m.r);
	if (dirt > 0.0) {
		float near_d = 1.0 - smoothstep(7.0, 24.0, dist);
		float damp = sn_fbm(xz * 0.28 + 21.0);
		float crumb = tp_crumb(xz);
		float dents = sn_noise(xz * 2.7 + 4.0) * 0.6 + sn_noise(xz * 6.3) * 0.4;
		vec3 dc = dirt_color.rgb * mix(0.60, 0.98, smoothstep(0.25, 0.7, damp)) * (0.82 + 0.36 * dents);
		dc = mix(dc, dc * vec3(0.86, 0.90, 0.98), smoothstep(0.5, 0.8, sn_noise(xz * 0.9 + 70.0)) * 0.6);
		if (open_land > 0.0) dc *= mix(1.0, (0.80 + 0.40 * sn_fbm(xz * 0.12 + 5.0)) / (0.82 + 0.36 * dents) * (0.91 + 0.18 * dents), open_land);      // broad worn stretches instead of one size of spot
		dc *= mix(1.0, 0.66 + 0.68 * crumb, near_d);
		float stones = 0.25 + dents * 0.25 + crumb * 0.22 * near_d;
		if (open_land > 0.0 && close > 0.01) {      // a yard: trodden flat, scuffed by feet, dried and cracked where nobody walks
			vec2 lie = xz * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
			vec3 sole = voronoi(lie * vec2(3.9, 1.9) + sn_noise(xz * 1.1) * 0.5);      // where boots have gone, longer than they are wide
			float print_ = (1.0 - smoothstep(0.16, 0.30, sole.x)) * step(0.70, fract(sole.z * 9.7)) * smoothstep(0.42, 0.62, sn_noise(xz * 0.7 + 61.0)) * near_d;      // in comings and goings, not all over
			float baked = smoothstep(0.60, 0.68, sn_fbm(xz * 0.33 + 47.0)) * (1.0 - smoothstep(0.5, 0.7, sn_noise(xz * 0.9 + 70.0)));      // dried mud, cracked into plates
			vec2 wry = xz * 3.1 + (vec2(sn_noise(xz * 5.0), sn_noise(xz * 5.0 + 31.0)) - 0.5) * 0.55;
			vec3 plate = voronoi(wry);
			float gape = plate.y - plate.x + (crumb - 0.5) * 0.05;
			float worn_shut = sn_noise(xz * 1.9 + 9.0);      // trodden shut in places, gaping in others
			float crack = baked * (1.0 - smoothstep(0.004, 0.006 + 0.046 * smoothstep(0.38, 0.85, worn_shut), gape)) * smoothstep(0.40, 0.56, worn_shut);
			float curl = baked * smoothstep(0.03, 0.06, gape) * (1.0 - smoothstep(0.07, 0.17, gape));      // the plates turn up at their edges as they dry
			dc *= mix(1.0, (1.0 + 0.12 * baked) * (1.0 - 0.68 * crack) * (1.0 + 0.34 * curl) * mix(1.0, 0.93 + 0.14 * fract(plate.z * 7.0), baked), close * open_land);
			stones += (0.10 * baked + 0.35 * curl - 1.3 * crack) * close * open_land;
			float scuff = sn_noise(xz * 19.0 + sn_noise(xz * 5.0) * 3.0) * 0.45 + sn_noise(xz * 61.0) * 0.30 + sn_noise(xz * 173.0) * 0.25;
			dc *= mix(1.0, (0.66 + 0.68 * scuff) * (1.0 - 0.30 * print_), close * open_land);
			stones += (scuff * 0.30 - print_ * 0.50) * close * open_land;
			// under one's feet: crumbs and grit with an edge and a shadow to them, thick here and thin there
			float foot_px = sqrt(length(ddx) * length(ddy));
			float keen = (1.0 - smoothstep(0.006, 0.016, foot_px)) * open_land;
			if (keen > 0.0) {
				float strewn = 0.30 + 0.55 * smoothstep(0.35, 0.65, sn_noise(xz * 1.3 + 27.0));
				vec3 g1 = voronoi(xz / 0.034 + (vec2(sn_noise(xz * 74.0), sn_noise(xz * 74.0 + 19.0)) - 0.5) * 1.1);
				vec3 g2 = voronoi(xz / 0.013 + 9.0);
				float b1 = (1.0 - smoothstep(0.20, 0.34, g1.x + 0.14 * fract(g1.z * 5.3))) * step(1.0 - strewn * 0.62, fract(g1.z * 11.7));
				float b2 = (1.0 - smoothstep(0.22, 0.40, g2.x)) * step(1.0 - strewn * 0.8, fract(g2.z * 7.9)) * (1.0 - smoothstep(0.003, 0.008, foot_px));
				float under = (1.0 - smoothstep(0.34, 0.56, g1.x + 0.14 * fract(g1.z * 5.3))) * step(1.0 - strewn * 0.62, fract(g1.z * 11.7)) * (1.0 - b1);
				dc *= 1.0 - 0.13 * under * keen;
				dc = mix(dc, dc * (0.74 + 0.56 * fract(g1.z * 3.1)) * (1.16 - 0.9 * g1.x), b1 * keen);
				dc = mix(dc, dc * (0.70 + 0.66 * fract(g2.z * 3.7)), b2 * keen * 0.8);
				vec3 g0 = voronoi(xz / 0.085 + (vec2(sn_noise(xz * 31.0), sn_noise(xz * 31.0 + 13.0)) - 0.5) * 1.0 + 3.0);      // clods, trodden flat
				float b0 = (1.0 - smoothstep(0.26, 0.38, g0.x + 0.12 * fract(g0.z * 7.1))) * step(1.0 - strewn * 0.42, fract(g0.z * 9.3));
				dc *= mix(1.0, (0.80 + 0.44 * fract(g0.z * 4.7)) * (1.14 - 0.7 * g0.x), b0 * keen);
				stones += b0 * 0.40 * keen;
				stones += (b1 * 0.55 + b2 * 0.22 - under * 0.05) * keen;
			}
		}
		if (dirt > 0.01) {
			// chips of stone, washed out of the wheel tracks and thrown to the sides
			if (close > 0.01) {
				float where_k = smoothstep(0.46, 0.68, sn_fbm(xz * 0.8 + 11.0)) * (0.35 + 0.35 * crown + 0.6 * side);      // in drifts, bare earth between them
				where_k = mix(where_k, smoothstep(0.56, 0.70, sn_fbm(xz * 0.9 + 11.0)) * 0.62, open_land);      // swept together by rain, whole yards without one
				if (where_k > 0.0) {
					vec3 k1 = voronoi(xz / 0.062 + sn_noise(xz * 3.0));
					vec3 k2 = voronoi(xz / 0.19 + 5.0);
					float s1 = (1.0 - smoothstep(0.24, 0.42, k1.x)) * step(1.0 - 0.75 * where_k, fract(k1.z * 7.7));
					float s2 = (1.0 - smoothstep(0.20, 0.36 , k2.x + 0.12 * fract(k2.z * 5.0))) * step(1.0 - 0.28 * where_k, fract(k2.z * 13.1));
					vec3 kc = mix(dirt_color.rgb * 0.62, vec3(0.33, 0.30, 0.255), 0.35 + 0.5 * fract(k1.z * 3.3));
					dc = mix(dc, kc * (1.05 - k1.x * 0.8) * (1.0 - 0.30 * open_land), s1 * close * 0.75 * (1.0 - 0.7 * open_land));
					dc = mix(dc, mix(vec3(0.20, 0.175, 0.145), vec3(0.335, 0.30, 0.25), fract(k2.z * 9.1)) * (1.1 - k2.x * 0.7) * (1.0 - 0.28 * open_land), s2 * close * 0.85 * (1.0 - 0.9 * open_land));
					stones = mix(stones, 0.55, s1 * close * (1.0 - 0.5 * open_land));
					stones = mix(stones, 0.95, s2 * close * (1.0 - 0.9 * open_land));
				}
				tp_fallen(dc, stones, xz, ddx, ddy, 0.03, close);
			}
			dc *= mix(1.0, 0.70, rut * 0.9);
			dc = mix(dc, dc * vec3(1.10, 1.07, 1.0), crown * 0.6);
			stones -= rut * 0.85;
			stones += rut * near_d * 0.25 * sin((xz.x + xz.y) * 34.0 + 3.0 * n2) * soft;      // the tread of a wheel in the mud
			dc = mix(dc, c * 0.86, tuft * 0.8);
			float low = smoothstep(0.60, 0.68, sn_fbm(xz * vec2(0.17, 0.21) + 91.0) + 0.10 * (n2 - 0.5) + 0.05 * rut);
			float wetness = rut * low;
			dc = mix(dc, dc * vec3(0.62, 0.59, 0.57), smoothstep(0.02, 0.6, wetness));
			float shore = wetness * mix(0.25, 1.12, blob) + (dents - 0.5) * 0.50 + (crumb - 0.5) * 0.22 + (sn_noise(xz * 0.83 + 13.0) - 0.5) * 0.85;      // broken up, never a strip
			// never both ruts at once: a matched pair of puddles looks laid out
			shore -= 0.55 * smoothstep(0.02, -0.06, (sn_noise(xz * 0.10 + 7.0) - 0.5) * lane_side);
			float level = smoothstep(0.988, 0.997, normalize(v_world_normal).y);      // water does not stand on a slope
			dc = mix(dc, dc * vec3(0.62, 0.585, 0.56), smoothstep(0.15, 0.80, shore) * level);      // mud round it
			pool = smoothstep(0.64, 1.16, shore) * 0.88 * dirt * level;
		}
		dc = mix(dc, c, creep);
		float lip = (1.0 - smoothstep(0.0, 0.34, into)) * near_e;      // dark with roots and rotted leaves
		dc = mix(dc, dc * vec3(0.66, 0.63, 0.58), lip * (0.7 - 0.5 * open_land));
		c = mix(c, dc, dirt);
		hgt = mix(hgt, stones, dirt);
		c = mix(c, vec3(0.092, 0.072, 0.048), pool);
		hgt = mix(hgt, 0.0, pool);
	}

	// grit thrown out of the lane, and washed against stones
	float thrown = max(foot, smoothstep(0.10, 0.40, m.r) * (1.0 - smoothstep(0.10, 0.45, into)) * 0.75 * (1.0 - 0.7 * open_land));
	if (thrown > 0.05 && close > 0.01 && !buried) {
		tp_grit(c, hgt, xz, ddx, ddy, thrown, close);
	}

	// Wet stream banks: darker, mossier earth.
	float over = v_world_pos.y - (m.a > 0.05 ? tp_brook(xz.y) : 0.0);      // (the brook comes down the climb: TownGround.water_y())
	float wet = m.a > 0.18 && !buried ? frayed(m.a, edge_n) : 0.0;
	// (only where the water has been: higher up the bank it is turf again)
	if (wet > 0.0) {
		wet *= smoothstep(0.02, -0.26, over + (n2 - 0.5) * 0.22 + (sn_noise(xz * 1.9) - 0.5) * 0.2);
		c = mix(c, wet_color.rgb * vec3(0.72, 0.60, 0.62) * (0.7 + 0.6 * n2), wet * 0.9);
	}
	// The stream's bed, under water (TownGround.WATER_Y): washed gravel and
	// silt, the bigger stones on it are real (TownBuilder._stream_stones).
	float sunk = m.a <= 0.05 ? 0.0 : smoothstep(0.05, 0.3, m.a) * smoothstep(-0.14, -0.42, over + (n2 - 0.5) * 0.30 + (sn_noise(xz * 0.7 + 9.0) - 0.5) * 0.34);
	if (sunk > 0.0) {
		// two sizes of pebble, worn round, lying in the silt they sort out of
		vec3 silt = vec3(0.225, 0.19, 0.135) * (0.75 + 0.5 * n1) * (0.85 + 0.3 * sn_noise(xz * 23.0));
		vec2 drift = vec2(sn_noise(xz * 3.1), sn_noise(xz * 3.1 + 40.0)) * 0.12;
		vec3 g1 = voronoi((xz + drift) / 0.075);
		vec3 g2 = voronoi((xz - drift) / 0.21 + 7.0);
		float b1 = 1.0 - smoothstep(0.26, 0.46, g1.x + 0.12 * fract(g1.z * 5.1));
		float b2 = (1.0 - smoothstep(0.28, 0.42, g2.x + 0.16 * fract(g2.z * 3.7))) * step(0.52, fract(g2.z * 11.3));
		vec3 t1 = mix(vec3(0.21, 0.185, 0.145), vec3(0.36, 0.33, 0.275), fract(g1.z * 7.7));
		vec3 t2 = mix(vec3(0.20, 0.19, 0.17), vec3(0.40, 0.36, 0.29), fract(g2.z * 9.1)) * (1.08 - g2.x * 0.5);
		float bars = smoothstep(0.38, 0.62, sn_fbm(xz * 0.55 + 61.0));      // where the current has laid sand
		vec3 gravel = mix(silt, t1 * (1.1 - g1.x * 0.7), b1 * (1.0 - bars * 0.85));
		gravel = mix(gravel, t2, b2 * (1.0 - bars * 0.7));
		float gh = max(b1 * 0.5, b2);
		c = mix(c, gravel, sunk);
		hgt = mix(hgt, gh, sunk);
	}

	// Near the camera the stones are real and this is only the earth between
	// them; the painted pattern takes over where they end.
	float far = smoothstep(stone_range * 0.72, stone_range, distance(xz, CAMERA_POSITION_WORLD.xz));
	vec3 earth = mix(joint_color.rgb * 0.62, grass_shade.rgb * 0.8, smoothstep(0.45, 0.65, n1 * 0.6 + n2 * 0.4));

	// Cobbles, then flagstones (plazas).
	float paved = max(cob, flag);
	if (paved > 0.01) {
		float mossy = sn_fbm(xz * 0.45 + 11.0) + (1.0 - smoothstep(0.5, 1.0, max(m.g, m.b))) * 0.3;
		float fp = wide;
		if (cob > 0.01) {
			vec4 s = far > 0.01 ? far_stones(xz, 0.32, 0.12, mossy, fp) : vec4(earth, 0.5);
			c = mix(c, mix(earth, s.rgb, far), cob);
			hgt = mix(hgt, mix(n2, s.a, far), cob);
		}
		if (flag > 0.01) {
			vec4 s = far > 0.01 ? far_stones(xz, 0.62, 0.07, mossy, fp) : vec4(earth, 0.5);
			c = mix(c, mix(earth, s.rgb, far), flag);
			hgt = mix(hgt, mix(n2, s.a, far), flag);
		}
	}

	// Where the plateau is broken off: turf hanging over, roots and brown earth
	// under it, then the rock the town stands on, in tilted beds.
	vec3 face = cross(dFdx(v_world_pos), dFdy(v_world_pos));
	if (abs(face.y) < 0.35 * length(face)) {
		vec2 q = vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y);
		float down = -q.y + 0.22 * sn_fbm(vec2(q.x * 0.7, 3.0)) + 0.10 * sn_noise(vec2(q.x * 5.0, 9.0));
		float grit = sn_fbm(q * vec2(3.1, 5.2));
		vec3 soil = mix(vec3(0.115, 0.075, 0.045), vec3(0.235, 0.165, 0.10), grit) * (0.8 + 0.4 * sn_noise(q * 17.0));
		float bed_y = q.y * 2.3 + 0.18 * q.x + 1.3 * sn_fbm(q * 0.35);
		float bed = fract(bed_y);
		float crack = smoothstep(0.0, 0.10, bed) * smoothstep(1.0, 0.93, bed);
		vec3 rock = mix(vec3(0.27, 0.245, 0.21), vec3(0.43, 0.395, 0.335), sn_noise(vec2(q.x * 0.4, floor(bed_y) * 3.7)) * 0.6 + 0.4 * grit) * mix(0.45, 1.0, crack);
		rock = mix(rock, vec3(0.20, 0.23, 0.12), smoothstep(0.55, 0.75, sn_fbm(q * 0.9 + 40.0)) * 0.7);
		c = mix(c * 0.8, soil, smoothstep(0.16, 0.30, down));
		c = mix(c, rock, smoothstep(0.75, 1.0, down + 0.3 * grit));
		hgt = mix(grit, crack * 0.8 + 0.2 * grit, smoothstep(0.75, 1.0, down));
	}

	float n = sn_noise(xz * 0.12);
	v_paint = n;
	ALBEDO = clamp(c, 0.0, 1.0);

	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(hgt);
	float dhy = dFdy(hgt);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	float fade = 1.0 - smoothstep(10.0, 40.0, length(VERTEX));
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * bump_strength * 0.03 * fade, det));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, pool * 0.92));
	ROUGHNESS = mix(1.0, 0.13, pool);
	SPECULAR = 0.35 * pool;
}      // FIRST_PASS
}
