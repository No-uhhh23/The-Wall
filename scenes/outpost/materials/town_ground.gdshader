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
uniform vec4 cobble_color : source_color = vec4(0.60, 0.56, 0.50, 1.0);
uniform vec4 flag_color : source_color = vec4(0.70, 0.66, 0.58, 1.0);
uniform vec4 joint_color : source_color = vec4(0.36, 0.34, 0.27, 1.0);
uniform vec4 wet_color : source_color = vec4(0.30, 0.34, 0.22, 1.0);
uniform float edge_noise : hint_range(0.0, 1.0) = 0.45;
uniform float bump_strength : hint_range(0.0, 4.0) = 1.0;
group_uniforms;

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
	vec3 c = tp_lawn(xz, grass_color.rgb, grass_light.rgb, grass_shade.rgb, patches, hollow);
	float hgt;
	// Worn thin beside the streets and on a few spots where people stand about.
	float worn = smoothstep(0.12, 0.45, max(max(m.r, m.g), m.b)) * 0.55 + smoothstep(0.66, 0.82, sn_fbm(xz * 0.17 + 33.0)) * 0.6;
	c = tp_detail(c, xz, dirt_color.rgb * 0.62, worn, smoothstep(0.62, 0.8, sn_fbm(xz * 0.09 + 5.0)) * 0.35, distance(v_world_pos, CAMERA_POSITION_WORLD), hgt);
	vec2 fc = floor(xz * 3.0);
	vec2 fr = h2(fc);
	if (fr.x < flower_density * (0.4 + patches)) {
		vec2 fo = h2(fc + 9.0) * 0.6 + 0.2;
		float d = length(fract(xz * 3.0) - fo);
		float petal = 1.0 - smoothstep(0.07, 0.12, d);
		vec3 fcol = fr.y < 0.33 ? vec3(0.95, 0.9, 0.75) : (fr.y < 0.66 ? vec3(0.95, 0.78, 0.3) : vec3(0.72, 0.55, 0.9));
		c = mix(c, fcol, petal);
	}

	// Dirt paths: packed earth, wheel ruts, pebbles.
	float dirt = frayed(m.r, edge_n);
	vec3 dc = dirt_color.rgb * (0.9 + 0.2 * sn_noise(xz * 0.6));
	vec3 pv = voronoi(xz * 5.0);
	float pebble = (1.0 - smoothstep(0.18, 0.3, pv.x)) * step(0.72, pv.z);
	dc = mix(dc, dc * 1.25, pebble);
	// Grass creeping in where the path is barely used.
	dc = mix(dc, c, smoothstep(0.55, 0.8, n2) * (1.0 - smoothstep(0.6, 0.95, m.r)) * 0.7);
	c = mix(c, dc, dirt);
	hgt = mix(hgt, 0.5 + pebble * 0.4, dirt);

	// Wet stream banks: darker, mossier earth.
	float wet = frayed(m.a, edge_n);
	c = mix(c, wet_color.rgb * (0.85 + 0.3 * n2), wet * 0.85);

	// Near the camera the stones are real and this is only the earth between
	// them; the painted pattern takes over where they end.
	float far = smoothstep(stone_range * 0.72, stone_range, distance(xz, CAMERA_POSITION_WORLD.xz));
	vec3 earth = mix(joint_color.rgb * 0.62, grass_shade.rgb * 0.8, smoothstep(0.45, 0.65, n1 * 0.6 + n2 * 0.4));

	// Cobbles.
	float cob = frayed(m.g, edge_n);
	vec3 cv = voronoi(xz / 0.32);
	float ch = smoothstep(0.0, 0.12, cv.y - cv.x) * (1.0 - cv.x * cv.x * 0.5);
	vec3 cc = cobble_color.rgb * (0.82 + 0.36 * cv.z);
	cc = mix(cc, cc * vec3(1.06, 1.0, 0.9), step(0.7, fract(cv.z * 5.3)));
	cc = mix(joint_color.rgb, cc, smoothstep(0.0, 0.4, ch));
	// Moss in the joints toward the edges of the street.
	cc = mix(cc, grass_shade.rgb, (1.0 - smoothstep(0.0, 0.3, ch)) * (1.0 - smoothstep(0.5, 0.9, m.g)) * 0.8);
	c = mix(c, mix(earth, cc, far), cob);
	hgt = mix(hgt, mix(n2, ch, far), cob);

	// Flagstones (plazas).
	float flag = frayed(m.b, edge_n);
	vec3 fv = voronoi(xz / 0.62);
	float fh = smoothstep(0.0, 0.05, fv.y - fv.x);
	vec3 fcl = flag_color.rgb * (0.86 + 0.28 * fv.z) * (0.95 + 0.1 * sn_noise(xz * 4.0));
	fcl = mix(joint_color.rgb, fcl, smoothstep(0.0, 0.5, fh));
	c = mix(c, mix(earth, fcl, far), flag);
	hgt = mix(hgt, mix(n2, fh, far), flag);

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
	NORMAL = normalize(abs(det) * NORMAL - grad * bump_strength * 0.03 * fade);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
