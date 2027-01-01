shader_type spatial;
// The Wall: short grass around the player in the land beyond
// (BeyondGroundCover, mesh from scripts/plants/turf_mesh.gd).
//
// A blade takes its colour from the ground it stands on: the same photo,
// tint, dry patches and brightness that terrain_pbr gives that spot, so
// the turf melts into the land instead of lying on it. It keeps off worn
// earth, trails and shore sand by reading the same noise and masks.
//
// UV.x    rank, 0..1: with distance the high ranks go first and the rest
//         grow wider, so the field thins without looking thinner
// UV.y    height along the blade         NORMAL   direction of this edge
// CUSTOM0 blade root x, z, half width, phase
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#include "res://art/shaders/include/terrain_common.gdshaderinc"
#include "res://art/shaders/include/trail_mask.gdshaderinc"
#include "res://art/shaders/include/plant_motion.gdshaderinc"
#include "res://art/shaders/include/turf_life.gdshaderinc"

uniform float ground_tile = 3.5;
// Height of every 4 m corner of the land, so each blade stands exactly on
// the triangle under it (BeyondTerrain splits squares from +x to +z).
uniform sampler2D land_height : filter_nearest, repeat_disable;
uniform float land_step = 4.0;
uniform float far_share = 0.17;            // ranks below this are never thinned out
uniform vec2 thin = vec2(11.0, 25.0);      // thinning starts and ends here (m)
uniform vec2 edge = vec2(50.0, 76.0);      // the last blades sink into the ground
uniform float leaf_glow : hint_range(0.0, 1.0) = 0.5;

const float EARTH_OF[12] = float[12](1.0, 0.8, 0.0, 0.0, 0.7, 0.0, 0.0, 1.0, 0.9, 0.0, 0.5, 0.0);

float land_at(vec2 xz) {
	vec2 g = (xz - world_min) / land_step;
	ivec2 i = ivec2(floor(g));
	vec2 f = g - vec2(i);
	float hx = texelFetch(land_height, i + ivec2(1, 0), 0).r;
	float hz = texelFetch(land_height, i + ivec2(0, 1), 0).r;
	if (f.x + f.y < 1.0) {
		float h = texelFetch(land_height, i, 0).r;
		return h + (hx - h) * f.x + (hz - h) * f.y;
	}
	float h = texelFetch(land_height, i + ivec2(1, 1), 0).r;
	return h + (hz - h) * (1.0 - f.x) + (hx - h) * (1.0 - f.y);
}

varying vec3 v_col;
varying vec3 v_out;
varying float v_t;
varying float v_s;

global uniform vec4 giant_deed;      // (terrain_pbr)
global uniform vec2 rain_wet;      // x: how wet the rain has made it (weather.gd)
varying flat float v_wet;

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 up = MODEL_MATRIX[1].xyz / size;
	vec3 root = (MODEL_MATRIX * vec4(CUSTOM0.x, 0.0, CUSTOM0.y, 1.0)).xyz;
	VERTEX.y -= root.y;
	root.y = land_at(root.xz) - 0.01;
	VERTEX.y += root.y;
	float d = plant_viewer.w > 0.5 ? distance(root, plant_viewer.xyz) : 0.0;
	float rank = UV.x;
	float away = smoothstep(thin.x, thin.y, d);
	float keep = clamp((mix(1.0, far_share, away) - rank) * 14.0 + 1.0, 0.0, 1.0);
	keep *= 1.0 - smoothstep(edge.x, edge.y, d + rank / far_share * 8.0 * away);

	// The same noise as terrain_pbr, so bare spots match.
	vec4 nb = noise_wide(root.xz + root.y * vec2(0.9, -0.7));
	vec4 nm = noise_patch(root.xz, nb);
	vec4 wa; vec4 wb; vec4 wc;
	biome_weights(root.xz, (nm.rg - 0.5) * 40.0, wa, wb, wc);
	v_wet = rain_wet.x * clamp(wa.x + wa.y + wb.x + wb.w + wc.x + wc.w, 0.0, 1.0);      // only in the lands where it rains
	float dry = smoothstep(0.42, 0.68, nb.g) * 0.55;
	vec3 ground = vec3(0.0);
	float earth = 0.0;
	float silver = 0.0;
	float sum = 0.0;
	for (int i = 0; i < BIOMES; i++) {
		float w = bw_at(wa, wb, wc, i);
		earth += EARTH_OF[i] * w;
		if (w < 0.08) continue;
		vec3 a = textureLod(albedo_height, vec3(root.xz / ground_tile, float(GROUND_OF[i])), 5.0).rgb;
		vec3 land = a * mix(GROUND_TINT[i], GROUND_TINT[i] * GROUND_DRY[i], dry);
		if (i == 6) {
			land = shimmer_turf(land, dry);
			silver = w;
		} else if (i == 11) {
			land = shore_heath(land, dry);
		}
		ground += land * w;
		sum += w;
	}
	ground /= max(sum, 0.01);
	ground *= 1.0 + (nb.r - 0.5) * 0.56 + (nm.r - 0.5) * 0.14;

	float worn = smoothstep(0.645, 0.70, nm.r * 0.6 + nm.g * 0.4) * earth;   // where the earth really shows
	float lush = 1.0 - worn * 0.8;
	lush *= 1.0 - smoothstep(0.15, 0.55, trail_cover(root, nm).x);
	lush *= smoothstep(1.6, 3.0, root.y + (nm.g - 0.5) * 1.2);
	keep *= smoothstep(0.12, 0.5, lush + (fract(CUSTOM0.w * 7.31) - 0.5) * 0.3);
	float burned = 0.0;
	if (giant_deed.w > 0.5 && giant_deed.w < 2.5) {
		burned = smoothstep(1.05, 0.72, distance(root.xz, giant_deed.xy) / giant_deed.z + (nb.r - 0.5) * 0.55 + (nm.g - 0.5) * 0.30);
		keep *= 1.0 - burned * (giant_deed.w < 1.5 ? 1.0 : 0.45) * step(fract(CUSTOM0.w * 3.77), 0.93);
		keep *= step(0.25, keep);      // no stubble a pixel high: with the sun behind it stood there as rows of red dots
	}
	float tall = keep * mix(0.7, 1.3, nm.b) * mix(0.7, 1.0, lush);
	// Grazed lawn here, a deep stand there, some twenty metres across (not in the silver grass).
	float deep = smoothstep(0.34, 0.66, nb.b * 0.45 + nm.a * 0.55);
	tall *= mix(mix(0.55, 1.35, deep), 1.0, silver);

	v_t = UV.y;
	v_s = UV2.x;
	Blade b = tl_blade(root.xz, VERTEX - root, NORMAL, UV.y, dry * (1.0 - away));
	float wide = CUSTOM0.z * size * b.width * mix(1.1, 2.4, away) * sqrt(keep);
	VERTEX = root + b.rel * tall + b.side * wide;
	if (keep <= 0.001) {
		VERTEX = root;
	} else {
		VERTEX = plant_move(VERTEX, root, size, CUSTOM0.w, 0.0, UV.y * 0.6);
	}
	vec3 face = normalize(cross(b.side, up));
	v_out = normalize(up + face * 0.28 * (CUSTOM0.w > 0.5 ? 1.0 : -1.0) * (1.0 - away));
	v_col = mix(ground, COLOR.rgb, 0.3) * b.light;
	v_col *= mix(mix(vec3(1.10, 1.04, 0.90), vec3(0.88, 0.98, 0.94), deep), vec3(1.0), silver);
	v_col = mix(v_col, dot(v_col, vec3(0.3, 0.6, 0.1)) * vec3(0.62, 1.26, 0.30), 0.60 * wa.x);      // the vale is the greenest of all lands
	if (giant_deed.w < 1.5) v_col = mix(v_col, vec3(0.050, 0.036, 0.026), burned * 0.92);      // black straw
	vec3 warm = mix(vec3(0.88, 0.99, 0.95), vec3(1.10, 1.03, 0.88), smoothstep(0.1, 0.75, b.tone));
	warm *= mix(vec3(1.0), vec3(1.22, 1.08, 0.82), smoothstep(0.90, 0.93, b.tone));   // straw
	v_col *= mix(warm, vec3(dot(warm, vec3(0.34))), silver);      // no straw in silver grass
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	// Dark at the root, where the field shades itself; pale and warm at the tip.
	vec3 c = v_col * mix(0.62, 1.42, v_t) * (1.0 + 0.14 * smoothstep(-0.12, 0.12, v_s) - 0.07);
	c = mix(c, c * vec3(1.1, 1.06, 0.8), v_t * v_t);
	ALBEDO = clamp(c, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(v_out, 0.0)).xyz);
	AO = mix(0.45, 1.0, v_t);
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = 0.78;
	SPECULAR = 0.10;
	BACKLIGHT = ALBEDO * leaf_glow * v_t;
	if (v_wet > 0.0) {
		ALBEDO *= mix(1.0, 0.8, v_wet);
		ROUGHNESS = mix(ROUGHNESS, 0.85, v_wet);
		SPECULAR = mix(SPECULAR, 0.12, v_wet);
	}
}      // FIRST_PASS
}
