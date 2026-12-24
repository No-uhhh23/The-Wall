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

void fragment() {
	vec2 xz = v_world_pos.xz;
	vec2 muv = (xz - mask_rect.xy) / mask_rect.zw;
	vec4 m = texture(mask_tex, muv);
	float n1 = sn_fbm(xz * 0.35);
	float n2 = sn_noise(xz * 2.2);
	float edge_n = n1 * 0.7 + n2 * 0.3;

	// Grass: big lighter patches, darker hollows, flecks of flowers.
	float patches;
	float hollow;
	float wood = tp_wood(xz);      // the Wallwood's floor creeping in
	vec3 c = tp_turf(xz, grass_color.rgb, grass_light.rgb, grass_shade.rgb, wood, patches, hollow);
	float hgt;
	// Worn thin beside the streets and on a few spots where people stand about.
	float worn = smoothstep(0.12, 0.45, max(max(m.r, m.g), m.b)) * 0.55 + smoothstep(0.66, 0.82, sn_fbm(xz * 0.17 + 33.0)) * 0.6;
	worn = max(worn, hollow * 0.75 * wood);
	c = tp_detail(c, xz, mix(dirt_color.rgb * vec3(0.46, 0.50, 0.40), vec3(0.115, 0.075, 0.045), wood), worn, mix(smoothstep(0.62, 0.8, sn_fbm(xz * 0.09 + 5.0)) * 0.35, mix(0.25, 1.0, smoothstep(0.35, 0.65, sn_fbm(xz * 0.2 + 25.0))), wood), distance(v_world_pos, CAMERA_POSITION_WORLD), hgt);
	c = tp_afar(c, xz, distance(v_world_pos, CAMERA_POSITION_WORLD), worn * (1.0 - wood), wood);
	vec2 ddx = dFdx(xz);
	vec2 ddy = dFdy(xz);
	float close = 1.0 - smoothstep(20.0, 45.0, distance(v_world_pos, CAMERA_POSITION_WORLD));
	if (close > 0.01) {
		tp_flowers(c, xz, ddx, ddy, flower_density * 4.0 * (0.4 + patches) * (1.0 - wood) * (1.0 - worn), close);
	}

	// Dirt paths: packed earth, wheel ruts, pebbles.
	float dirt = frayed(m.r, edge_n);
	float near_d = 1.0 - smoothstep(7.0, 24.0, distance(v_world_pos, CAMERA_POSITION_WORLD));
	float damp = sn_fbm(xz * 0.28 + 21.0);
	float crumb = tp_crumb(xz);
	float dents = sn_noise(xz * 2.7 + 4.0) * 0.6 + sn_noise(xz * 6.3) * 0.4;
	vec3 dc = dirt_color.rgb * mix(0.60, 0.98, smoothstep(0.25, 0.7, damp)) * (0.82 + 0.36 * dents);
	dc = mix(dc, dc * vec3(0.86, 0.90, 0.98), smoothstep(0.5, 0.8, sn_noise(xz * 0.9 + 70.0)) * 0.6);
	dc *= mix(1.0, 0.66 + 0.68 * crumb, near_d);
	float stones = 0.25 + dents * 0.25 + crumb * 0.22 * near_d;
	if (dirt > 0.01 && close > 0.01) {
		tp_pebbles(dc, stones, xz, ddx, ddy, close);
		tp_fallen(dc, stones, xz, ddx, ddy, 0.03, close);
	}
	// Grass creeping in where the path is barely used.
	dc = mix(dc, c, smoothstep(0.55, 0.8, n2) * (1.0 - smoothstep(0.6, 0.95, m.r)) * 0.7);
	c = mix(c, dc, dirt);
	hgt = mix(hgt, stones, dirt);

	// Wet stream banks: darker, mossier earth.
	float wet = frayed(m.a, edge_n);
	c = mix(c, wet_color.rgb * (0.85 + 0.3 * n2), wet * 0.85);
	// The stream's bed, under water (TownGround.WATER_Y): washed gravel and
	// silt, the bigger stones on it are real (TownBuilder._stream_stones).
	float sunk = smoothstep(0.05, 0.3, m.a) * smoothstep(-0.36, -0.58, v_world_pos.y + (n2 - 0.5) * 0.12);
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
	float cob = frayed(m.g, edge_n);
	float flag = frayed(m.b, edge_n);
	float paved = max(cob, flag);
	if (paved > 0.01) {
		float mossy = sn_fbm(xz * 0.45 + 11.0) + (1.0 - smoothstep(0.5, 1.0, max(m.g, m.b))) * 0.3;
		float fp = length(fwidth(xz));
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
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
