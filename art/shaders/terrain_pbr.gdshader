shader_type spatial;
// The Wall: photo-textured ground and rock for the land beyond.
//
// 15 CC0 texture sets (art/textures/terrain/CREDITS.md) in two texture
// arrays. Which ground and rock a pixel shows comes from the biome map,
// slope (grass -> dirt -> rock, rock triplanar), the generator's vertex
// colour (snow) and height (shore sand). Layers blend by their height maps.
//
// Repetition is hidden by tex_free (terrain_common): every photo is shown in
// wandering regions with their own offset, turn and mirroring, so there is no
// tile grid to see, near or far. Broad noise shifts brightness and turns
// ground drier or lusher; each rock has an alternate rock streaked through it.
//
// Far chunks have 8-32 m triangles. Lit by their own normals they show as big
// facets, so past ~200 m shading and the grass/rock/snow split use the land's
// full 4 m slopes from a baked map (land_normal) instead.
//
// Cost is kept down by distance: within ~100 m everything (normal maps);
// to ~450 m colour only; beyond that one large-scale sample per layer.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/include/terrain_common.gdshaderinc"
#include "res://art/shaders/include/trail_mask.gdshaderinc"   // worn trails (BeyondTrails)

group_uniforms tiling;
uniform float ground_tile = 3.5;     // metres per texture repeat on flat ground
uniform float rock_tile = 9.0;       // metres per repeat on cliffs
uniform float far_tile_mult = 6.0;   // far away, ground repeats this much larger
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
group_uniforms lod;
uniform float detail_end = 110.0;    // normal maps fade out by here (m)
uniform float far_start = 380.0;     // single-fetch far mode from here (m)
uniform float far_full = 520.0;
group_uniforms slopes;
uniform float dirt_slope_start : hint_range(0.0, 1.0) = 0.93;
uniform float dirt_slope_end : hint_range(0.0, 1.0) = 0.82;
uniform float rock_slope_start : hint_range(0.0, 1.0) = 0.80;
uniform float rock_slope_end : hint_range(0.0, 1.0) = 0.66;
uniform float shore_height = 2.6;
uniform float blend_sharpness : hint_range(0.05, 1.0) = 0.12;
group_uniforms land;
// Set by BeyondTerrain: normals of the whole height grid, one texel per 4 m.
uniform sampler2D land_normal : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_land_normal = false;
uniform float land_texel = 4.0;            // metres from one to the next (8 round the squares: BeyondRimLand)
uniform float land_normal_start = 170.0;   // must end before LOD 1 starts (300 m)
uniform float land_normal_full = 280.0;
group_uniforms look;
uniform vec2 old_way[16];      // the old way from the gate to its sight (gate_sights.gd way_line)
uniform int way_count = 0;

uniform float macro_variation : hint_range(0.0, 1.0) = 0.28;
uniform float dry_patches : hint_range(0.0, 1.0) = 0.55;
uniform float rock_variety : hint_range(0.0, 1.0) = 0.6;
uniform float strata_strength : hint_range(0.0, 1.0) = 0.22;
uniform float crag_strength : hint_range(0.0, 1.5) = 1.0;   // ledges and cracks on cliffs
#include "res://art/shaders/include/rim_regions.gdshaderinc"
#include "res://art/shaders/include/rim_cliff.gdshaderinc"
#include "res://art/shaders/include/rim_shore.gdshaderinc"
#include "res://art/shaders/include/rim_range.gdshaderinc"
uniform float rim_carved : hint_range(0.0, 1.0) = 0.0;       // the modelled rock on them (rim_cliffs.gd): COLOR.r is how open to the sky it lies, g how little of beds it shows; COLOR.b, on all land round the squares, 1 past the rim
uniform float rim_beds : hint_range(0.0, 1.0) = 0.0;         // great beds of rock in the cliffs at the rim of the world (BeyondRimLand)
uniform float shade_relief : hint_range(0.0, 1.0) = 0.8;     // how much of the ground's own relief shows out of the sun
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform float brightness : hint_range(0.0, 2.0) = 1.0;
group_uniforms;

// The average colour of a whole photo: its smallest picture.
vec3 photo_mean(int layer) {
	return textureLod(albedo_height, vec3(0.5, 0.5, float(layer)), 12.0).rgb;
}

// Biomes for which moderate slopes turn to dirt before rock.
const float DIRT_OF[12] = float[12](1.0, 0.8, 0.0, 0.0, 0.7, 0.0, 0.0, 1.0, 0.9, 0.0, 0.5, 0.75);

group_uniforms north;                       // the regions past the mountains
uniform float salt_cell = 2.6;              // metres across a salt polygon
uniform float salt_mirror : hint_range(0.0, 1.0) = 0.9;   // how much of the pan lies under a film of water
uniform vec3 vein_color : source_color = vec3(0.10, 0.75, 0.80);
uniform float vein_energy = 0.55;
group_uniforms;

global uniform float night_amount;
global uniform vec4 giant_deed;      // what the giant before the nearest gate has done to its land: x, z, how far, 1 burned, 2 trodden, 3 lit by its heart (gate_sights.gd DEEDS)
global uniform vec3 sun_toward;      // to the sun, by night to the moon (day_night.gd)
global uniform vec4 giant_step;      // where it came from (x, z), one stride, the length of a foot
global uniform vec2 rain_wet;      // how wet the ground is, how full its puddles (weather.gd)

#ifdef GATE      // the gates beyond the Wall, hewn into their land's own rock (beyond_arch.gd, models/gates, tools/cave/far_gates.py)
uniform sampler2D carving : filter_linear_mipmap_anisotropic, repeat_disable;      // the cave gate's own: slope (RG), how deep cut (B), dirt (A)
uniform sampler2D way_carving : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray keepers : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 stone_color : source_color = vec3(0.5);      // the crag's, which tells how snowed in the land is
uniform vec3 soil_color : source_color = vec3(0.4);
uniform vec3 moss_color : source_color = vec3(0.25, 0.32, 0.14);
uniform float moss_much = 0.3;
uniform vec3 cover_color : source_color = vec3(1.0);      // what blows about there: snow, sand, ash, salt
uniform float cover_much = 0.0;
uniform float uncut = 0.0;      // 1: a thing of the same stone without a picture on it (the fire bowls before the gate)
varying vec2 v_more;      // 0 the face, 1 the way in, 2 and up a keeper (which); then how near the dark end, or how far out of its niche
varying flat mat3 v_axes;
#endif
varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec2 cell_point(vec2 c) {
	return 0.5 + 0.38 * sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3))) * 1.7 + vec2(0.0, 2.1));
}

// Of the plates old ice splits into: x how far from a plate's middle, y how far from its edge.
vec2 ice_plates(vec2 g) {
	vec2 cell = floor(g);
	float a1 = 9.0; float a2 = 9.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 c0 = cell + vec2(float(i), float(j));
		vec2 v = c0 + fract(sin(vec2(dot(c0, vec2(127.1, 311.7)), dot(c0, vec2(269.5, 183.3)))) * 43758.5453) - g;
		float d = dot(v, v);
		if (d < a1) { a2 = a1; a1 = d; } else if (d < a2) a2 = d;
	}
	return vec2(sqrt(a1), sqrt(a2) - sqrt(a1));
}

// Metres to the nearest edge of the salt's crust polygons (xy: which way it lies).
vec3 crust_edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = p - n;
	vec2 near = vec2(0.0);
	float best = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 r = g + cell_point(n + g) - f;
		float d = dot(r, r);
		if (d < best) { best = d; near = r; }
	}
	vec3 edge = vec3(0.0, 0.0, 8.0);
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 r = g + cell_point(n + g) - f;
		vec2 away = r - near;
		if (dot(away, away) < 1e-4) continue;
		vec2 dir = normalize(away);
		float d = dot(0.5 * (near + r), dir);
		if (d < edge.z) edge = vec3(dir, d);
	}
	return edge;
}

// Where this spot lies by the old way: metres along it, metres aside (99: far from it).
vec2 way_at(vec2 xz, float dist) {
	vec2 at = vec2(0.0, 99.0);
	if (way_count < 2 || rim_beds > 0.0 || dist > 130.0) return at;
	vec2 whole = old_way[way_count - 1] - old_way[0];
	if (distance(xz, old_way[0] + whole * 0.5) > length(whole) * 0.5 + 12.0) return at;
	float leg = length(whole) / float(way_count - 1);
	for (int i = 0; i < way_count - 1; i++) {
		vec2 ab = old_way[i + 1] - old_way[i];
		float t = clamp(dot(xz - old_way[i], ab) / max(dot(ab, ab), 0.01), 0.0, 1.0);
		vec2 off_ = xz - old_way[i] - ab * t;
		float d = length(off_);
		if (d < abs(at.y)) at = vec2((float(i) + t) * leg, d * (ab.x * off_.y > ab.y * off_.x ? 1.0 : -1.0));
	}
	return at;
}

// How a photo of the ground is laid on: where this pixel is in it, and which way its right and up lie in the world.
struct Lay {
	vec2 xz;
	vec2 dx;
	vec2 dy;
	vec3 right;
	vec3 up;
};

// From the side, facing one of eight ways (a turn is 8).
Lay lay_side(float eighth, vec3 p, vec3 dpx, vec3 dpy) {
	float q = eighth * 0.7853982;
	vec2 t = vec2(sin(q), -cos(q));
	return Lay(vec2(dot(p.xz, t), -p.y), vec2(dot(dpx.xz, t), -dpx.y), vec2(dot(dpy.xz, t), -dpy.y), vec3(t.x, 0.0, t.y), vec3(0.0, 1.0, 0.0));
}

// Ground layer: fine scale near, large scale far, crossfaded between.
// k, kf: region numbers (see tex_free) for the two scales.
// Normal map only when detail > 0.
Surf ground_one(int layer, Lay lay, vec3 wn, float k, float kf, float detail, float far) {
	float fl = float(layer);
	Surf s;
	s.albedo = vec3(0.0); s.height = 0.0; s.n = wn; s.rough = 0.85;
	vec4 t;
	if (far < 1.0) {
		vec4 a = tex_free(fl, lay.xz / ground_tile, lay.dx / ground_tile * 0.6, lay.dy / ground_tile * 0.6, k + fl * 3.0, TAU, detail > 0.0, t);
		s.albedo = a.rgb; s.height = a.a;
		if (detail > 0.0) {
			vec3 tn = unpack_n(t, normal_strength);
			s.n = normalize(mix(wn, normalize(lay.right * tn.x + lay.up * tn.y + wn * tn.z), detail));
			s.rough = mix(0.85, t.b, detail);
		}
	}
	if (far > 0.0) {
		float ft = ground_tile * far_tile_mult;
		vec4 af = tex_free(fl, lay.xz / ft, lay.dx / ft, lay.dy / ft, kf + fl * 3.0, TAU, false, t);
		s.albedo = mix(s.albedo, af.rgb, far);
		s.height = mix(s.height, af.a, far);
	}
	return s;
}

// lay_b, over: a second way to lay it on and how much of it shows. Both are read only where one passes into the other.
Surf ground_layer(int layer, Lay lay_a, Lay lay_b, float over, vec3 wn, float k, float kf, float detail, float far) {
	if (over <= 0.0) return ground_one(layer, lay_a, wn, k, kf, detail, far);
	Surf b = ground_one(layer, lay_b, wn, k, kf, detail, far);
	if (over >= 1.0) return b;
	Surf a = ground_one(layer, lay_a, wn, k, kf, detail, far);
	float t = smoothstep(0.0, 1.0, clamp(over + (b.height - a.height) * 0.8 * over * (1.0 - over) * 4.0, 0.0, 1.0));
	a.albedo = mix(a.albedo, b.albedo, t); a.height = mix(a.height, b.height, t); a.rough = mix(a.rough, b.rough, t);
	a.n = normalize(mix(a.n, b.n, t));
	return a;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
#ifdef GATE
	v_more = UV2;
	v_axes = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
#endif
}

// The photo of snow has twigs and grit in it: on open ground most of them are
// covered, or the same few dark scratches show again and again.
vec3 swept(vec3 c, float how) {
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	return mix(c, c * (0.62 / max(l, 0.05)), smoothstep(0.56, 0.36, l) * how * 0.85);
}

#ifdef GATE
float within_far(bool within, float along) {      // nothing blows far into the way
	return within ? smoothstep(-0.2, -1.2, along) : 0.0;
}
#endif

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 p = v_world_pos;
	vec3 wn = normalize(v_world_normal);
	float dist = length(VERTEX);
	float detail = 1.0 - smoothstep(detail_end * 0.65, detail_end, dist);
	float far = smoothstep(far_start, far_full, dist);

	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);

	// Broad: brightness, dry patches, rock variety. Height slides the lookup,
	// so steep faces get patches too and not just vertical stripes.
	vec4 nb = noise_wide(p.xz + p.y * vec2(0.9, -0.7));
	// Medium: borders, worn patches. Bent by the broad noise so its own 37 m
	// repeat never lines up.
	// Height slides it too, so on a steep face it does not smear downhill.
	vec2 hs = p.y * vec2(0.83, -0.57);
	vec4 nm = noise_patch(p.xz + hs, nb);
	// Region numbers for the ground photos (tex_free), from the same noise.
	float kg = nm.g * 2.0 + nm.r * 2.0 + nb.g * 9.0;
	float kf = nb.g * 3.0 + nb.r * 4.0;

	// COLOR.a: 1 = a plain mesh using this material; below 0.75 = land, where
	// it carries the generator's snow cover (BeyondTerrain).
#ifdef GATE
	const bool is_land = false;
#else
	bool is_land = COLOR.a < 0.75;
#endif
	if (has_land_normal && is_land) {
		float lk = smoothstep(land_normal_start, land_normal_full, dist);
		if (lk > 0.0) {
			// Texel i holds the slope from sample i to i + 1, so its centre
			// already sits half way between them. 4 m per texel, plus one sample.
			vec2 s = 1.0 / (world_size + land_texel);
			vec3 ln = textureGrad(land_normal, (p.xz - world_min) * s, dpx.xz * s, dpy.xz * s).rgb * 2.0 - 1.0;
			wn = normalize(mix(wn, normalize(vec3(ln.x, ln.z, -ln.y)), lk));
		}
	}

	// Metre-sized noise: tears every border below, so none of the coarse grids
	// behind them (16 m biomes, 8 m slopes) shows its square cells.
	// From afar it is smaller than a pixel and averages out: not looked up.
	// On a steep face it is laid on from the side: from above it runs down one flank in combed lines.
	vec2 face = p.xz + hs;
	bool side_on = rim_beds == 0.0 && wn.y < 0.80;
	if (side_on) face = abs(wn.x) > abs(wn.z) ? p.zy : p.xy;
	vec4 nf = vec4(0.5);
	vec4 nf2 = vec4(0.5);
	float fine = 1.0 - smoothstep(420.0, 700.0, dist);
	if (fine > 0.0) {
		nf = mix(nf, noise4(face, 4.3), fine);
		nf2 = mix(nf2, noise4(face.yx, 13.7), fine);
	}
	vec2 tear = (nf.gr - 0.5) * 2.5 + (nf2.gr - 0.5) * 9.0;

	// The photos of soil and grass are laid on from above. On a bank they ran down it in streaks:
	// from some 42 degrees they pass over to lying on it from the side, facing the nearest of eight ways.
	// (Snow stays as it fell: it has no grain to run, and from the side it only looked rough and dark.)
	Lay fallen = Lay(p.xz, dpx.xz, dpy.xz, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, -1.0));
	Lay lay_a = fallen;
	Lay lay_b = fallen;
	float over = smoothstep(0.75, 0.70, wn.y + (nf.b - 0.5) * 0.06);
	if (over > 0.0) {
		float way = atan(wn.z, wn.x) * 1.2732395;
		if (over < 1.0) {
			lay_b = lay_side(floor(way + 0.5), p, dpx, dpy);
		} else {
			lay_a = lay_side(floor(way), p, dpx, dpy);
			lay_b = lay_side(floor(way) + 1.0, p, dpx, dpy);
			over = smoothstep(0.42, 0.58, fract(way));
		}
	}

	vec4 wa; vec4 wb; vec4 wc;
	// Where a border runs must not depend on height: on a steep face that drew
	// the two grounds as stripes along the contours.
	vec2 bw = noise4(p.xz + (nb.rg - 0.5) * 24.0, 83.0).rg - 0.5;
	// On cliffs it wanders far more, in one wide sweep: seen from the front it
	// would otherwise run straight up a wall hundreds of metres high.
	vec2 stray = (nb.rg - 0.5) * 260.0 * smoothstep(0.85, 0.5, wn.y);
	biome_weights(p.xz, bw * 72.0 + (nm.rg - 0.5) * 26.0 + tear * 0.8 + stray, wa, wb, wc);

	// Which ground goes where follows the land's slope over ~12 m (the baked
	// map, blurred), not the tilt of single 4 m triangles: borders then run
	// along the landform instead of breaking into triangle-shaped smudges.
	float up = wn.y;
	if (has_land_normal && is_land) {
		vec2 s = 1.0 / (world_size + land_texel);
		// Steepness from the two slope channels only: the third has 8 bits for
		// a value that hardly leaves 1, so its steps cut the ground into squares.
		vec2 lb = textureLod(land_normal, (p.xz + tear - world_min) * s, 1.6 + 2.4 * smoothstep(160.0, 900.0, dist)).rg * 2.0 - 1.0;
		float up_blur = sqrt(max(1.0 - dot(lb, lb), 0.0));
		up = mix(up, up_blur, 0.75);
		// Out there the blur is 24 m wide: a face steeper than its surroundings must still be rock, or the grass photo smears down it.
		if (rim_beds > 0.0) up = min(up, wn.y + 0.06);
	}
	float jitter = (nm.g - 0.5);
	if (side_on) jitter = noise4(face, 41.0).g - 0.5;
	// A short steep bank in the old land is level ground to that blur: past 45 degrees it shows its earth all the same.
	float bank_up = rim_beds > 0.0 ? up : min(up, wn.y + 0.11);
	float rockiness = smoothstep(rock_slope_start, rock_slope_end, up + jitter * 0.08);
	float first = rim_beds == 0.0 ? max(wb.z, smoothstep(460.0, 300.0, min(distance(p.xz, vec2(-330.0, -200.0)), distance(p.xz, vec2(-400.0, 270.0))))) : 0.0;      // (and Stonehorn Rise)      // the first land, by its map or by where it lies: its borders stray far on cliffs
	rockiness = max(rockiness, smoothstep(0.88, 0.76, up + jitter * 0.10) * smoothstep(40.0, 110.0, dist) * smoothstep(0.3, 0.7, first));      // the first land's hills show their bones from afar
	rockiness = max(rockiness, smoothstep(0.93, 0.82, up + jitter * 0.12) * smoothstep(60.0, 130.0, dist) * max(wa.w, wb.y));      // nor are the hills of the desert and of the ashes dunes and nothing else
	rockiness = max(rockiness, rim_carved);      // ledges are rock: rim_cliff greens and dusts them
	float dirtiness = smoothstep(dirt_slope_start, dirt_slope_end, bank_up + jitter * 0.06 + (nf.b - 0.5) * 0.05);
	float dryness = smoothstep(0.42, 0.68, nb.g) * dry_patches;

	// Ground: blend of the biomes present here.
	Surf g;
	g.albedo = vec3(0.0); g.height = 0.0; g.n = vec3(0.0); g.rough = 0.0;
	float dirt_amt = 0.0;
	vec3 rock_tint = vec3(0.0);
	float gsum = 0.0;
	for (int i = 0; i < BIOMES; i++) {
		float w = bw_at(wa, wb, wc, i);
		dirt_amt += DIRT_OF[i] * w;
		rock_tint += ROCK_TINT[i] * w;
		if (w < 0.03 || rockiness > 0.999) continue;
		Surf s = ground_layer(GROUND_OF[i], lay_a, lay_b, over, wn, kg, kf, detail, far);
		vec3 tint = mix(GROUND_TINT[i], GROUND_TINT[i] * GROUND_DRY[i], dryness);
		vec3 land = s.albedo * tint;
		// Shimmerglass: the green has gone out of the turf, silver and a breath of violet are left.
		if (i == 6) land = shimmer_turf(land, dryness);
		else if (i == 11) land = shore_heath(land, dryness);
		g.albedo += land * w;
		g.height += s.height * w;
		g.n += s.n * w;
		g.rough += s.rough * w;
		gsum += w;
	}
	if (gsum > 0.0) {
		g.albedo /= gsum; g.height /= gsum; g.rough /= gsum;
		g.n = normalize(g.n + wn * 1e-3);
	} else {
		g.n = wn; g.rough = 0.85;
	}

	// The old land seen from a hill: turf is never one green. Damp hollows, dry crowns and
	// tufts metres across, all from noise that is read already.
	float afar = rim_beds > 0.0 ? 0.0 : smoothstep(45.0, 170.0, dist);
	float turf = (wa.x + wb.w + 0.6 * wa.y) * afar;
	if (turf > 0.01) {
		float damp = smoothstep(0.40, 0.62, nm.b * 0.6 + nb.b * 0.4 + (0.95 - up) * 0.6);
		g.albedo *= mix(vec3(1.0), mix(vec3(1.13, 1.06, 0.86), vec3(0.70, 0.82, 0.72), damp), turf * 0.75);
		g.albedo *= 1.0 + (nf2.b - 0.5) * 0.9 * turf;
	}

	// The photo of ash has a few dark clots: on a whole mountain they line up like a leopard's coat.
	if (afar > 0.0 && wb.y > 0.02) {
		g.albedo = mix(g.albedo, photo_mean(L_ASH) * mix(GROUND_TINT[5], GROUND_TINT[5] * GROUND_DRY[5], dryness) * (0.8 + 0.4 * nm.b), wb.y * afar * 0.7);
		g.height = mix(g.height, 0.5, wb.y * afar * 0.85);
	}

	// Softer borders: about 0.6 near, 1.2 far (in hblend's units), so a border
	// is a mix of the two textures by their height maps, not a hard cut.
	float edge = mix(max(blend_sharpness, 0.6), 1.2, smoothstep(40.0, 260.0, dist));
	// Dirt on moderate slopes, and in worn patches on flat green ground.
	// (the edge is torn by finer noise, so it never reads as a cut-out)
	// Kept few and faded with distance: from afar the warped noise draws pale
	// curls across the grass that read as painted on, not worn into it.
	float worn = smoothstep(0.62, 0.80, nm.r * 0.6 + nm.g * 0.4 + (nf.g - 0.5) * 0.24 + (nf.b - 0.5) * 0.14) * 0.5;
	worn *= 1.0 - smoothstep(14.0, 55.0, dist);
	float dirt_t = max(dirtiness, worn) * dirt_amt * (1.0 - far);
	if (dirt_t > 0.01 && rockiness < 0.999 && far < 1.0) {
		Surf d = ground_layer(L_DIRT, lay_a, lay_b, step(0.5, over), wn, kg, kf, detail, far);
		// Bare earth on a slope is half grown over, not a pale ring round every hill: most of all from afar.
		if (rim_beds == 0.0) d.albedo = mix(d.albedo * vec3(0.90, 0.87, 0.82), g.albedo * 1.08, 0.38 + 0.27 * afar);
		d.albedo *= earth_of(wb, wc);
		g = hblend(g, d, dirt_t, edge);
	}

	// ... and does not vanish where the far picture takes over.
	if (rim_beds == 0.0 && far > 0.0) g.albedo = mix(g.albedo, photo_mean(L_DIRT), dirtiness * dirt_amt * far * 0.30);

	// Everfall: the litter lies in drifts of crimson, rust and gold.
	if (wc.x > 0.02) {
		float hue = smoothstep(0.36, 0.64, nm.r * 0.55 + nb.b * 0.45 + (nf.g - 0.5) * 0.35);
		vec3 drift = mix(vec3(0.98, 0.84, 0.74), vec3(1.0, 1.02, 0.86), hue);
		// Bare brown earth and moss between the drifts.
		float bare = smoothstep(0.50, 0.66, nm.b * 0.5 + nb.g * 0.5 + (nf.g - 0.5) * 0.3);
		drift = mix(drift, mix(vec3(0.62, 0.62, 0.62), vec3(0.62, 0.95, 0.62), smoothstep(0.4, 0.6, nm.g)), bare);
		float speck = texture(noise_tex, p.xz / 2.1).a;
		drift *= mix(vec3(1.0), mix(vec3(1.16, 0.84, 0.66), vec3(1.18, 1.10, 0.74), step(0.5, fract(speck * 7.3))), detail * step(0.62, speck) * 0.8);
		g.albedo *= mix(vec3(1.0), drift, wc.x);
		// Last week's leaves are brown already; only the fresh ones burn.
		float old_leaf = 0.30 + 0.34 * smoothstep(0.40, 0.62, nb.g * 0.6 + nm.b * 0.4);
		g.albedo = mix(g.albedo, dot(g.albedo, vec3(0.299, 0.587, 0.114)) * vec3(1.16, 0.98, 0.72), wc.x * old_leaf);
	}
	// Saltmirror: a crust of polygons with raised white rims, and broad
	// shallows where a finger of water makes the whole pan a mirror.
	float wet = 0.0;
	if (wc.y > 0.02) {
		float flat_salt = wc.y * (1.0 - rockiness) * smoothstep(0.97, 0.995, up);
		wet = flat_salt * salt_mirror * smoothstep(0.42, 0.66, nb.r * 0.8 + nm.g * 0.2);     // a broad, soft edge: the film thins out
		float close = 1.0 - smoothstep(60.0, 120.0, dist);
		if (close > 0.0) {
			vec3 e = crust_edge((p.xz + (nf.rg - 0.5) * 0.7) / salt_cell);
			float rim = smoothstep(0.055, 0.0, e.z) * close * wc.y * (1.0 - rockiness);
			g.albedo *= 1.0 + rim * 0.10;
			g.albedo = mix(g.albedo, g.albedo * vec3(0.93, 0.88, 0.87), smoothstep(0.1, 0.4, e.z) * close * wc.y);
			g.n = normalize(g.n - vec3(e.x, 0.0, e.y) * smoothstep(0.0, 0.02, e.z) * rim * 0.9 * detail);
			wet *= 1.0 - rim * 0.55 * smoothstep(0.95, 0.5, wet);     // the rims stand out where it is shallow
		}
		g.albedo = swept(g.albedo, wc.y * 0.8);
		// Old salt is stained: broad drifts of rose and grey, or at noon the pan is one white sheet.
		g.albedo *= mix(vec3(1.0), vec3(0.80, 0.72, 0.70), smoothstep(0.46, 0.70, nb.b * 0.7 + nm.b * 0.3) * wc.y);
		g.albedo = mix(g.albedo, vec3(0.58, 0.65, 0.73), wet);      // darker than the crust, or at noon the whole pan is one white
		g.n = normalize(mix(g.n, vec3(0.0, 1.0, 0.0), wet));
	}
	float lit_vein = 0.0;
	if (wc.z > 0.02) {
		// Nightfold: threads of something alive under the black soil.
		float thread = abs(nm.r - 0.5 + (nf.r - 0.5) * 0.10);
		lit_vein = smoothstep(0.022, 0.004, thread) * smoothstep(0.42, 0.62, nb.b) * wc.z;
		lit_vein *= (0.45 + 0.55 * sin(TIME * 0.7 + nb.r * 40.0 + nm.b * 9.0)) * (1.0 - smoothstep(90.0, 260.0, dist)) * smoothstep(0.86, 0.95, up);      // on level ground: down a slope they ran like paint
	}

	vec2 way_ = way_at(p.xz, dist);
	float glaze = 0.0;
	float smoulder = 0.0;
	float way_fire = 0.0;
	float slabs_ = 0.0;
	float charred = 0.0;
	if (wb.y > 0.05 && rockiness < 0.99) {
		// The Ashen lands: the crust has split, and it still burns down there.
		float split = min(abs(nm.r - 0.5 + (nf.r - 0.5) * 0.16), abs(nm.b - 0.47 + (nf.g - 0.5) * 0.18) + 0.006);
		float where = smoothstep(0.50, 0.66, nb.b * 0.65 + nm.g * 0.35) * wb.y * smoothstep(0.84, 0.94, up) * (1.0 - smoothstep(120.0, 300.0, dist));
		if (way_.y > -50.0 && way_.y < 50.0) where = max(where, 0.85 * wb.y * smoothstep(30.0, 9.0, abs(way_.y)) * smoothstep(0.30, 0.48, nm.g));      // most of all where one arrives
		smoulder = smoothstep(0.020, 0.003, split) * where * (0.55 + 0.45 * sin(TIME * 0.5 + nb.r * 50.0 + nm.b * 14.0));
		g.albedo *= 1.0 - 0.55 * smoothstep(0.075, 0.02, split) * where;
	}
	if (wa.w > 0.05 && rockiness < 0.99) {
		// The badlands: the wind has combed the sand between the tufts, and in the hollows the last water left a cracked skin.
		float comb = wa.w * (1.0 - rockiness) * (1.0 - smoothstep(14.0, 60.0, dist)) * smoothstep(0.40, 0.66, nm.b * 0.6 + nb.g * 0.4 + (nf.g - 0.5) * 0.10);
		const vec2 lay = vec2(0.60, 0.80);
		float ph = dot(p.xz, lay) * 11.0 + nb.r * 34.0 + nm.r * 10.0 + nf.r * 0.9;      // bent and forked, never ruled
		g.n = normalize(g.n + vec3(lay.x, 0.0, lay.y) * cos(ph) * 0.60 * comb * smoothstep(0.90, 0.98, wn.y));
		g.albedo = mix(g.albedo, vec3(0.66, 0.40, 0.21), 0.30 * wa.w * (1.0 - rockiness));
		g.albedo = mix(g.albedo, vec3(0.70, 0.43, 0.23), comb * 0.75) * (1.0 + sin(ph) * 0.22 * comb);
		g.albedo = mix(g.albedo, vec3(1.0, 0.68, 0.36), smoothstep(0.25, 1.0, sin(ph)) * comb * 0.15 * smoothstep(0.30, 0.62, nf.b * 0.5 + nm.g * 0.5));      // the low sun on every crest
		float sharp_ = wa.w * (1.0 - rockiness) * (1.0 - smoothstep(10.0, 30.0, dist)) * mix(0.25, 1.0, smoothstep(0.38, 0.58, nm.g * 0.55 + nf.r * 0.45));
		if (sharp_ > 0.01) {      // near the eye: small ripples across the great ones, every grain, blue in the lee
			vec4 s1 = noise4(p.xz, 0.9);
			float ph2 = dot(p.xz, vec2(0.45, 0.89)) * 30.0 + nm.b * 10.0 + nf.g * 1.1 + s1.r * 1.6;
			float edge_ = smoothstep(0.05, 0.55, sin(ph2)) * (1.0 - 0.7 * smoothstep(0.80, 1.0, sin(ph2 + 0.9)));      // a crisp brow and a soft back
			float grain_ = noise4(p.zx, 0.16).g;
			g.albedo *= mix(vec3(1.0), mix(vec3(0.66, 0.64, 0.80), vec3(1.14, 1.10, 1.04), edge_) * (0.74 + 0.52 * grain_), sharp_ * 0.9);
			g.n = normalize(g.n + vec3(0.45, 0.0, 0.89) * cos(ph2) * 0.40 * sharp_ + vec3(s1.g - 0.5, 0.0, s1.b - 0.5) * 0.35 * sharp_);
		}
	}

	// Shore sand.
	// (under trees that never stop shedding, and in the dark, only at the very edge)
	float beach = shore_height - 2.2 * clamp(wc.x + wc.z, 0.0, 1.0) + 5.5 * wc.w;
	if (rim_beds == 0.0) beach *= mix(0.42, 1.1, smoothstep(0.42, 0.60, nb.b * 0.6 + nm.r * 0.4));      // here the grass comes down to the water, there a beach opens
	float shore = smoothstep(beach + 0.8, beach - 0.6, p.y + jitter * 1.2);
	if (shore > 0.0) {
		Surf sand = ground_layer(L_SAND, lay_a, lay_b, over, wn, kg, kf, detail, far);
		sand.albedo *= beach_of(wb, wc);
		// Grey grit under snow and glass: yellow sand only where the land is warm.
		if (rim_beds == 0.0) sand.albedo = mix(sand.albedo, vec3(dot(sand.albedo, vec3(0.299, 0.587, 0.114))) * vec3(0.98, 1.0, 1.06), clamp(wa.z + wb.z, 0.0, 1.0) * 0.85);
		// The Wreckers' Shore keeps the marks of the tide: ripples, bent and broken up.
		float rip = wc.w * (1.0 - rockiness) * (1.0 - smoothstep(10.0, 45.0, dist)) * smoothstep(0.35, 0.6, nm.b + (nb.g - 0.5) * 0.5);
		if (rip > 0.01) {
			const vec2 lay = vec2(0.33, 0.944);
			float ph = dot(p.xz, lay) * 15.0 + nb.r * 60.0 + nm.r * 24.0 + nf.r * 2.5;
			sand.n = normalize(sand.n + vec3(lay.x, 0.0, lay.y) * cos(ph) * 0.55 * rip * smoothstep(0.93, 0.985, wn.y));
			sand.albedo *= 1.0 + (sin(ph) * 0.28 + 0.06) * rip;
		}
		g = hblend(g, sand, shore * (1.0 - rockiness), blend_sharpness);
		wet = max(wet, wc.w * (1.0 - rockiness) * max(smoothstep(1.5, 0.5, p.y + jitter * 0.8) * 0.8, 0.30 * smoothstep(0.42, 0.62, nb.r)));      // the sea's edge, and hollows that never dry
	}

	// Rock on steep faces.
	Surf result = g;
	if (rockiness > 0.001) {
		int b1 = 0; float w1 = -1.0;
		for (int i = 0; i < BIOMES; i++) {
			float w = bw_at(wa, wb, wc, i);
			if (w > w1) { w1 = w; b1 = i; }
		}
		// What belongs to one rock only fades out before the next one begins.
		float sure = 0.0;
		for (int i = 0; i < BIOMES; i++) if (i != b1) sure = max(sure, bw_at(wa, wb, wc, i));
		sure = smoothstep(0.02, 0.40, w1 - sure);
		// Strata: bands that follow height but rise, sag and fade along the
		// mountain, so no two faces carry the same stripes.
		// They lie nearly level: only slow noise over the ground plan bends them.
		float sy = p.y + (noise4(p.xz, 420.0).r - 0.5) * 14.0 + (nf.r - 0.5) * 0.7;
		vec4 st = noise4(vec2(sy, (p.x - p.z) * 0.035), 67.0);
		Surf r;
		if (far < 1.0) {
			r = rock_tri(ROCK_OF[b1], p, dpx, dpy, wn, rock_tile, vec2(0.0), detail, normal_strength);
			// Alternate rock in broad streaks that follow the strata.
			float alt = smoothstep(0.46, 0.80, st.r * 0.35 + noise4(p.xz, 283.0).g * 0.65) * rock_variety * sure * step(rim_beds, 0.5);      // (round the squares rim_range and rim_cliff do this)
			if (alt > 0.02 && ROCK_ALT[b1] != ROCK_OF[b1]) {
				Surf r2 = rock_tri(ROCK_ALT[b1], p, dpx, dpy, wn, rock_tile * 1.3, vec2(5.3, 2.9), detail, normal_strength);
				// The streaks lean toward the main rock's colour: veins, not patches.
				float l2 = dot(r2.albedo, vec3(0.299, 0.587, 0.114));
				float l1 = dot(r.albedo, vec3(0.299, 0.587, 0.114));
				r2.albedo = mix(r2.albedo, r.albedo * mix(1.0, l2 / max(l1, 0.02), 0.45), 0.6);
				r = hblend(r, r2, alt, max(blend_sharpness, 0.35));
			}
		}
		if (far > 0.0) {
			// Far away the rock is sampled 4x larger, so it still reads as
			// rock when the fine texture has shrunk to nothing.
			// Its patches are then ten metres wide and look like camouflage on a tall face, so only
			// its colour is taken there (coarser mips); beds and gullies draw the face instead.
			float plain = rim_beds > 0.0 ? 1.0 : mix(1.0, 7.0, far);
			Surf rf = rock_tri(ROCK_OF[b1], p, dpx * plain, dpy * plain, wn, rock_tile * 4.0, vec2(0.0), 0.0, normal_strength);
			if (rim_beds < 0.5) {
				float bed = noise4(vec2(sy + (nb.r - 0.5) * 10.0, (p.x + p.z) * 0.12), 260.0).g;
				float gully = noise4(p.xz + p.y * 0.06, 170.0).r;
				rf.albedo *= 1.0 + (smoothstep(0.38, 0.62, bed) - 0.5) * 0.34 + (smoothstep(0.34, 0.62, gully) - 0.6) * 0.55;
			}
			if (far >= 1.0) {
				r = rf;
			} else {
				r.albedo = mix(r.albedo, rf.albedo, far);
				r.height = mix(r.height, rf.height, far);
			}
		}
		// Every stone leans to the average colour of the rock within some 150 m, so one passes
		// into the next like weather: two flat colours meeting read as painted camouflage.
		vec3 round_about = vec3(0.0);
		if (rim_beds == 0.0) {
			vec2 buv = (p.xz - world_min) / world_size;
			vec4 ra = textureLod(biome_a, buv, 3.5);
			vec4 rb4 = textureLod(biome_b, buv, 3.5);
			vec4 rc = textureLod(biome_c, buv, 3.5);
			float all = 0.0;
			for (int i = 0; i < BIOMES; i++) {
				float w = bw_at(ra, rb4, rc, i);
				if (w < 0.04) continue;
				round_about += photo_mean(ROCK_OF[i]) * w;
				all += w;
			}
			round_about /= max(all, 0.01);
			r.albedo *= clamp(round_about / max(photo_mean(ROCK_OF[b1]), vec3(0.02)), 0.4, 2.5);
		}
		// At a region border the two rocks blend instead of meeting on a line.
		int b2 = b1; float w2 = -1.0;
		for (int i = 0; i < BIOMES; i++) {
			float w = bw_at(wa, wb, wc, i);
			if (i != b1 && w > w2) { w2 = w; b2 = i; }
		}
		if (w2 > 0.06 && ROCK_OF[b2] != ROCK_OF[b1]) {
			Surf rb = rock_tri(ROCK_OF[b2], p, dpx, dpy, wn, rock_tile * (far < 0.5 ? 1.0 : 4.0), vec2(2.1, 7.7), detail, normal_strength);
			float bt = clamp(w2 / max(w1 + w2, 1e-3), 0.0, 1.0);
			if (rim_beds == 0.0) {
				rb.albedo *= clamp(round_about / max(photo_mean(ROCK_OF[b2]), vec3(0.02)), 0.4, 2.5);
			}
			r = hblend(r, rb, bt, edge);
		}
		r.albedo *= rock_tint;
		// The same photo laid on four times larger: its cracks and ledges are then
		// metres across and still read as broken rock from the next hill.
		float cr = crag_strength * smoothstep(0.92, 0.72, wn.y) * (1.0 - smoothstep(550.0, 900.0, dist)) * sure * step(rim_beds, 0.5);
		// Half ground, half rock: the great cracks would come through as rows of dark clots.
		if (rim_beds == 0.0) cr *= smoothstep(0.45, 0.95, rockiness);
		if (cr > 0.01) {
			Surf big = rock_tri(ROCK_OF[b1], p, dpx, dpy, wn, rock_tile * 4.3, vec2(3.7, 1.3), 1.0, 1.7);
			vec3 tilt = big.n - wn * dot(big.n, wn);
			r.n = normalize(r.n + tilt * cr);
			r.albedo *= mix(1.0, mix(0.52, 1.22, smoothstep(0.15, 0.85, big.height)), cr * (1.0 - 0.8 * smoothstep(180.0, 480.0, dist)));
			r.height *= mix(1.0, 0.5 + big.height, cr * 0.6);
		}
		r.albedo *= 1.0 + ((st.g - 0.5) * 0.6 + (st.r - 0.5) * 0.5) * strata_strength;
		if (rim_beds == 0.0) {
			// Great level beds, some hard and pale, some soft and dark, seen from far off: a mountain laid down in ages, not one flat colour.
			float y = p.y + (nb.r - 0.5) * 16.0 + (st.r - 0.5) * 5.0;
			vec4 bed = noise4(vec2(y * 5.0, (p.x + p.z) * 0.35), 420.0);
			vec4 thin = noise4(vec2(y * 21.0, (p.x - p.z) * 0.5 + 90.0), 420.0);
			float hard = smoothstep(0.36, 0.64, bed.g * 0.65 + thin.g * 0.35);
			float much = (0.45 + 0.55 * first) * smoothstep(0.35, 0.8, rockiness) * smoothstep(15.0, 90.0, dist);
			r.albedo *= mix(vec3(1.0), mix(vec3(0.48, 0.45, 0.55), vec3(1.08, 1.0, 0.94), hard), much);
			if (much > 0.02) {      // and broken by fractures as tall as houses, or the beds are stripes painted on dough
				Surf mt = rock_tri(ROCK_OF[b1], p + vec3(0.0, (nb.r - 0.5) * 12.0, 0.0), dpx, dpy, wn, rock_tile * 15.0, vec2(1.9, 6.3), 1.0, 2.4);
				r.n = normalize(r.n + (mt.n - wn * dot(mt.n, wn)) * much * 1.3);
				r.albedo *= mix(1.0, mix(0.42, 1.38, smoothstep(0.22, 0.80, mt.height)), much);
			}
			r.albedo *= mix(1.0, 0.50, first * smoothstep(60.0, 200.0, dist));
		}
		// Between two regions the stone takes the dust of the ground it stands in:
		// no pale slab of the next land's cliff lying in the sand.
		r.albedo = mix(r.albedo, g.albedo * (0.55 + dot(r.albedo, vec3(0.299, 0.587, 0.114))), (1.0 - sure) * (rim_beds > 0.0 ? 0.65 : 0.65 * smoothstep(0.35, 0.75, up)));
		if (rim_beds == 0.0) r.albedo = mix(r.albedo, g.albedo, 0.55 * (1.0 - rockiness) * afar);
		result = hblend(g, r, rockiness, edge);
	}

	// Snow, from the generator's vertex colour (snow line, Frostpeaks).
	// The noise keeps the snow line off the far chunks' triangle edges.
	float snow_src = COLOR.a * 2.0;
	if (!is_land) {
#ifdef GATE
		vec3 vc = pow(mix(stone_color, soil_color, smoothstep(0.62, 0.80, up)), vec3(1.0 / 2.2));
#else
		vec3 vc = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
#endif
		snow_src = min(vc.r, min(vc.g, vc.b));
	}
	// From afar its edge is a soft drift, not a cut-out: torn edges read as camouflage on a mountain.
	float blown = rim_beds == 0.0 ? smoothstep(70.0, 320.0, dist) : 0.0;
	float snow = smoothstep(0.66 - 0.26 * blown, 0.88 + 0.08 * blown, snow_src + (jitter + nb.b - 0.5) * 0.12 * (1.0 - 0.6 * blown));
	snow *= smoothstep(0.45 + 0.10 * blown, 0.72 + 0.14 * blown, up + jitter * 0.25 * (1.0 - 0.75 * blown));
	if (rim_beds == 0.0 && first > 0.3 && snow > 0.0) {      // the first land's peaks: snow lies on the ledges and in the gullies, the rock between them is bare
		float led = noise4(vec2((p.y + (nb.r - 0.5) * 16.0) * 9.0, (p.x + p.z) * 0.6), 420.0).g;
		snow *= mix(1.0, smoothstep(0.60, 0.86, up + (led - 0.5) * 0.55 + (nm.b - 0.5) * 0.25), smoothstep(0.3, 0.7, first));
	}
	if (snow > 0.001) {
		vec3 soft_n = wn;      // the lie of the land without its ledges
		if (has_land_normal && is_land) {
			vec2 ls = textureLod(land_normal, (p.xz - world_min) / (world_size + land_texel), 2.6).rg * 2.0 - 1.0;
			soft_n = normalize(mix(wn, vec3(ls.x, sqrt(max(1.0 - dot(ls, ls), 0.0)), -ls.y), mix(0.25, 0.8, smoothstep(60.0, 260.0, dist))));
		}
		Surf sn = ground_one(L_SNOW, fallen, soft_n, kg, kf, detail, far);
		sn.albedo = swept(sn.albedo, smoothstep(0.40, 0.70, up));
		sn.albedo *= mix(vec3(1.0), vec3(0.72, 0.91, 1.14), wa.z);      // Frostpeaks: old snow, blue at heart, never mauve mud
		if (wa.z > 0.02) {      // its steeps are glacier: split level on level, and the ice shows deep blue in every split
			float steep = smoothstep(0.975, 0.90, up) * smoothstep(0.30, 0.50, up + 0.2) * wa.z * smoothstep(14.0, 40.0, dist);
			float lay_ = p.y + (nb.r - 0.5) * 46.0 + (nm.r - 0.5) * 7.0;
			float in_ = fract(lay_ / 15.0);
			float gash = smoothstep(0.0, 0.05, in_) * smoothstep(0.30 * nm.g + 0.10, 0.05, in_) * smoothstep(0.40, 0.56, nb.b * 0.6 + nm.b * 0.4);
			float lip_ = smoothstep(0.90, 1.0, in_) * smoothstep(0.40, 0.56, nb.b * 0.6 + nm.b * 0.4);
			sn.albedo = mix(sn.albedo, vec3(0.045, 0.20, 0.36) * (0.6 + 0.8 * nf.g), gash * steep * 0.9);
			sn.albedo *= 1.0 + 0.22 * lip_ * steep;
			sn.n = normalize(sn.n + vec3(0.0, (lip_ - gash) * 0.9, 0.0) * steep);
		}
		sn.height = 1.0 - sn.height * 0.5;   // fills the hollows first
		result = hblend(result, sn, snow, blend_sharpness);
		// Frostpeaks: the wind has cut the snow into long low ridges, sharp on one side.
		float drift_ = wa.z * snow * smoothstep(0.62, 0.86, up) * (1.0 - smoothstep(60.0, 260.0, dist));
		if (drift_ > 0.01) {
			const vec2 lay = vec2(0.80, 0.60);
			float ph = dot(p.xz, lay) * 1.7 + nb.r * 13.0 + nm.r * 6.0 + nf.r * 0.9;
			float saw = fract(ph / 6.2832);
			float ridge = smoothstep(0.0, 0.80, saw) * smoothstep(1.0, 0.86, saw);
			float lee = smoothstep(0.80, 0.90, saw) * smoothstep(1.0, 0.92, saw);
			float broken = smoothstep(0.35, 0.60, nm.b * 0.6 + nf.g * 0.4);
			result.n = normalize(result.n + vec3(lay.x, 0.0, lay.y) * (lee * 1.1 - 0.16 * ridge) * drift_ * broken);
			result.albedo *= 1.0 - (0.20 * lee - 0.05 * ridge) * drift_ * broken * vec3(1.0, 0.72, 0.42);
			float nigh = drift_ * (1.0 - smoothstep(14.0, 38.0, dist));
			if (nigh > 0.01) {      // near the eye: the small scales the wind leaves, a crust broken at the lip, and glitter
				float ph2 = dot(p.xz, lay) * 9.5 + nm.b * 15.0 + nf.g * 4.5 + dot(p.xz, vec2(-lay.y, lay.x)) * 1.1;
				float saw2 = fract(ph2 / 6.2832);
				float lee2 = smoothstep(0.66, 0.80, saw2) * smoothstep(1.0, 0.90, saw2) * smoothstep(0.40, 0.62, nf.r * 0.5 + nm.g * 0.5);
				float back2 = smoothstep(0.0, 0.66, saw2) * (1.0 - lee2);
				result.n = normalize(result.n + vec3(lay.x, 0.0, lay.y) * (lee2 * 1.3 - 0.14 * back2) * nigh);
				result.albedo *= 1.0 - (0.34 * lee2 - 0.06 * back2) * nigh * vec3(1.0, 0.74, 0.44);
				vec2 gl = floor(p.xz * 42.0);
				float spark = fract(sin(dot(gl, vec2(12.9898, 78.233)) + floor(dot(normalize(p - CAMERA_POSITION_WORLD), vec3(37.0, 51.0, 29.0)))) * 43758.5453);
				result.albedo += vec3(0.55, 0.62, 0.72) * smoothstep(0.9965, 0.9985, spark) * nigh * (1.0 - smoothstep(5.0, 14.0, dist));
			}
		}
		// Frostpeaks: the wind has swept the snow off old ice, blue and split deep down.
		float ice = wa.z * snow * smoothstep(0.90, 0.97, up) * (1.0 - smoothstep(150.0, 360.0, dist));
		float swept_ = nm.g * 0.46 + nb.r * 0.52 + (nf.g - 0.5) * 0.035;
		swept_ += 0.13 * smoothstep(7.5, 3.0, abs(way_.y + (nm.b - 0.5) * 5.0)) * smoothstep(4.0, 12.0, way_.x) * smoothstep(74.0, 58.0, way_.x);
		swept_ -= 0.30 * smoothstep(7.0, 22.0, abs(way_.y + (nm.r - 0.5) * 9.0));      // one sheet about the way, and little of it elsewhere
		ice *= smoothstep(0.955, 0.985, up);
		result.albedo = mix(result.albedo, vec3(0.93, 0.95, 1.0), ice * smoothstep(0.50, 0.555, swept_) * 0.85);      // the snow's lip stands bright over it
		float lip_ = ice * smoothstep(0.515, 0.548, swept_) * smoothstep(0.580, 0.562, swept_) * (1.0 - smoothstep(25.0, 70.0, dist));
		if (lip_ > 0.01) {      // and breaks off over it like a low step, a hand high
			vec3 px_ = dFdx(p);
			vec3 py_ = dFdy(p);
			vec3 down_ = (dFdx(swept_) * cross(py_, wn) + dFdy(swept_) * cross(wn, px_)) * sign(dot(px_, cross(py_, wn)));
			result.n = normalize(result.n + down_ / max(length(down_), 1e-9) * lip_ * 1.1);
		}
		float under_lip = smoothstep(0.600, 0.562, swept_);
		ice *= smoothstep(0.560, 0.574, swept_ + (nf.b - 0.5) * 0.05);      // powder still lies thin along the edge
		if (ice > 0.01) {
			float split = 1.0;      // straight splits where great plates met, not the wandering edge of a stain
			for (int s = 0; s < 2; s++) {
				vec2 g3 = p.xz * (s == 0 ? 0.17 : 0.43) + (nf.rg - 0.5) * (s == 0 ? 0.07 : 0.12) + (nm.rb - 0.5) * 0.50;
				vec2 cell3 = floor(g3);
				float a1 = 9.0; float a2 = 9.0;
				for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
					vec2 c0 = cell3 + vec2(float(i), float(j));
					vec2 v = c0 + fract(sin(vec2(dot(c0, vec2(127.1, 311.7)), dot(c0, vec2(269.5, 183.3)))) * 43758.5453) - g3;
					float d = dot(v, v);
					if (d < a1) { a2 = a1; a1 = d; } else if (d < a2) a2 = d;
				}
				split = min(split, (sqrt(a2) - sqrt(a1)) * (s == 0 ? 1.0 : 1.6));
			}
			float vein = smoothstep(0.012 + 0.045 * nm.r * nm.r, 0.0, split) * smoothstep(0.46, 0.70, nf.r + (nm.g - 0.5) * 0.9);
			vec3 deep = mix(vec3(0.012, 0.060, 0.11), vec3(0.055, 0.22, 0.31), smoothstep(0.3, 0.7, nf.g * 0.5 + nm.b * 0.5));
			result.albedo = mix(result.albedo, mix(deep, vec3(0.62, 0.78, 0.86), vein * 0.48 + 0.07 * smoothstep(0.16, 0.0, split) + 0.55 * smoothstep(0.60, 0.72, nf.b) * smoothstep(0.64, 0.57, swept_)) * (1.0 - 0.55 * under_lip), ice);
			float close_ = 1.0 - smoothstep(9.0, 26.0, dist);
			if (close_ > 0.01) {      // near the eye one sees down into it: pale walls of cracks far below, strings of frozen breath, hairlines on the top
				vec3 eye_ = normalize(p - CAMERA_POSITION_WORLD);
				vec2 under_ = eye_.xz / max(-eye_.y, 0.22);
				float wall_ = smoothstep(0.11, 0.0, ice_plates((p.xz + under_ * 0.55) * 0.55 + nm.rb * 0.25).y);
				float wall2 = smoothstep(0.07, 0.0, ice_plates((p.xz + under_ * 0.22) * 1.25 + nm.gb * 0.2).y);
				result.albedo = mix(result.albedo, vec3(0.10, 0.34, 0.45), ice * close_ * (wall_ * 0.42 + wall2 * 0.22) * smoothstep(0.25, 0.6, nf.r));
				vec2 breath_ = ice_plates((p.xz + under_ * 0.10) * 5.5);
				float flock_ = smoothstep(0.56, 0.68, nm.r * 0.6 + nf.g * 0.4);
				result.albedo = mix(result.albedo, vec3(0.66, 0.82, 0.88), ice * close_ * flock_ * smoothstep(0.24, 0.13, breath_.x) * 0.75);
				float hair_ = smoothstep(0.022, 0.004, ice_plates(p.xz * 1.9 + (nf.rg - 0.5) * 0.3).y) * smoothstep(0.52, 0.66, nm.b * 0.5 + nf.b * 0.5);
				result.albedo = mix(result.albedo, vec3(0.74, 0.87, 0.93), ice * close_ * hair_ * 0.7);
			}
			if (abs(way_.y) < 9.0) {      // deep in it lies something as long as the way itself, whole, ribs and all
				float a_ = way_.x;
				float s_ = way_.y - 1.1 * sin(a_ * 0.11);
				float girth = 5.6 * smoothstep(8.0, 20.0, a_) * smoothstep(66.0, 34.0, a_) + 0.3;
				float joints = 0.36 + 0.13 * sin(a_ * 5.2);
				float bone_ = smoothstep(joints + 0.16, joints - 0.06, abs(s_)) * smoothstep(7.0, 10.0, a_) * smoothstep(70.0, 62.0, a_);
				float rib_ = abs(fract((a_ + 0.14 * s_ * s_ + 0.5 * sin(a_ * 1.7)) / 2.1) - 0.5) * 2.1;
				bone_ = max(bone_, smoothstep(0.32 - 0.03 * abs(s_), 0.15 - 0.02 * abs(s_), rib_) * smoothstep(girth, girth - 0.7, abs(s_)) * 0.9);
				float dim = 0.62 * (0.6 + 0.8 * nf.g) * (1.0 - 0.7 * smoothstep(0.5, 0.75, nm.g));
				result.albedo = mix(result.albedo, vec3(0.012, 0.055, 0.105), ice * smoothstep(girth + 1.6, girth - 0.6, abs(s_)) * 0.55 * (1.0 - bone_));
				result.albedo = mix(result.albedo, vec3(0.50, 0.68, 0.74), ice * bone_ * dim);
			}
			// The wind has laid thin snow over it, in long tongues that fray at their edges; between them it is black and clear.
			vec2 blow_ = mat2(vec2(0.88, 0.47), vec2(-0.47, 0.88)) * p.xz;
			float dust_ = noise4(blow_ * vec2(0.28, 1.0) + (nm.rg - 0.5) * 4.0, 46.0).r * 0.62 + nf.r * 0.20 + noise4(blow_ * vec2(0.25, 1.0), 7.0).g * 0.18;
			dust_ = smoothstep(0.60, 0.68, dust_);
			result.albedo = mix(result.albedo * 0.82, vec3(0.60, 0.67, 0.80), ice * dust_ * 0.86);
			result.n = normalize(mix(result.n, wn, ice * 0.85));
			glaze = ice * (1.0 - 0.9 * dust_) * mix(1.0, 0.82, smoothstep(0.45, 0.65, nb.g)) * (1.0 - 0.6 * smoothstep(0.05, 0.0, split));      // one sheet, dull only where it has split
		}
	}

	// Far mountains keep their ribs and gullies: what the ground does over 4 m against what it
	// does over 40 is drawn a little stronger than it is.
	if (rim_beds == 0.0 && has_land_normal && is_land) {
		float rk = smoothstep(220.0, 700.0, dist) * smoothstep(0.93, 0.80, up);
		if (rk > 0.0) {
			vec2 wide = textureLod(land_normal, (p.xz - world_min) / (world_size + land_texel), 3.6).rg * 2.0 - 1.0;
			vec2 rib = wn.xz - vec2(wide.x, -wide.y);
			result.n = normalize(result.n + vec3(rib.x, 0.0, rib.y) * rk * 1.3);
			result.albedo *= 1.0 - 0.35 * rk * smoothstep(0.10, 0.55, length(rib)) * (1.0 - snow * 0.6);
		}
	}

	// Worn trails (off unless BeyondTrails turned them on).
	vec4 trail = trail_cover(p, nm);
	if (trail.x > 0.01) {
		Surf earth = ground_layer(L_DIRT, lay_a, lay_b, over, wn, kg, kf, detail, far);
		earth.albedo *= mix(vec3(1.0), earth_of(wb, wc), clamp(wc.w + wb.x, 0.0, 1.0));      // dark country: a dark road
		result = trail_blend(result, earth, trail, p, detail, far);
	}
	if (trail.x > 0.01 || abs(way_.y) < 50.0) {
		float laid = smoothstep(0.35, 0.75, trail.x) * smoothstep(0.5, 0.9, first) * (1.0 - rockiness) * (1.0 - smoothstep(45.0, 85.0, dist));
		float aside_ = way_.y;
		if (aside_ > -50.0 && aside_ < 50.0) {
			float kept_ = smoothstep(0.30, 0.44, nm.a * 0.6 + nb.b * 0.4);      // here and there it has sunk
			float trod = smoothstep(2.7, 1.5, abs(aside_) + (nm.r - 0.5) * 1.6) * mix(0.35, 1.0, kept_) * (1.0 - smoothstep(80.0, 125.0, dist));
			laid = max(laid, trod * (1.0 - 0.65 * wa.z) * (1.0 - smoothstep(0.55, 0.75, 1.0 - up)));
			if (wb.y > 0.05) {      // the Ashen lands: along it the ground has split, and one follows the fire
				float vein_ = abs(aside_ + (nm.g - 0.5) * 7.0 + (nf.r - 0.5) * 1.3);
				float fork = abs(aside_ * 0.6 - 2.2 + (nm.b - 0.5) * 9.0 + (nf.g - 0.5) * 1.1);
				way_fire = max(way_fire, max(smoothstep(0.50, 0.10, vein_), 0.8 * smoothstep(0.30, 0.05, fork)) * wb.y * smoothstep(9.0, 5.0, abs(aside_)));
			}
		}
		laid *= 1.0 - smoothstep(0.0, 0.3, glaze);      // no paving over the ice
		laid *= 1.0 - wa.w * smoothstep(0.008, 0.030, 1.0 - up);      // in the desert the dune has covered it wherever it climbs
		slabs_ = laid;
		if (laid > 0.01) {      // before the first gate somebody paved it, long ago: worn stones, half of them sunk, moss between
			float much_ = wa.y > 0.5 ? 2.7 : wb.w > 0.5 ? 0.95 : 1.55;      // every people paved in its own way: cobbles in the Deepwood, great flags in the highlands
			vec2 g2 = p.xz * much_ + (nf.rg - 0.5) * 0.35;
			vec2 cell = floor(g2);
			float d1 = 9.0; float d2 = 9.0; vec2 who = vec2(0.0); vec2 to1 = vec2(0.0);
			for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
				vec2 c0 = cell + vec2(float(i), float(j));
				vec2 h2 = fract(sin(vec2(dot(c0, vec2(127.1, 311.7)), dot(c0, vec2(269.5, 183.3)))) * 43758.5453);
				vec2 v = c0 + 0.18 + 0.64 * h2 - g2;
				float d = dot(v, v);
				if (d < d1) { d2 = d1; d1 = d; who = h2; to1 = v; } else if (d < d2) d2 = d;
			}
			float rim_ = sqrt(d2) - sqrt(d1);
			float log_ = 0.0;
			vec2 lie_ = vec2(1.0, 0.0);
			if (abs(way_.y) < 12.0 && max(wb.x, wa.w) > 0.5) {      // sawn blocks laid in courses in the badlands; in the fen a road of split logs
				log_ = step(0.5, wb.x);
				vec2 ahead_ = normalize(old_way[min(way_count - 1, 1)] - old_way[0]);
				vec2 on_ = way_;
				if (way_.x < 0.01) on_ = vec2(dot(p.xz - old_way[0], ahead_), ahead_.x * (p.z - old_way[0].y) - ahead_.y * (p.x - old_way[0].x));      // before its first stone it runs straight on
				float u = (on_.x + mix((nm.b - 0.5) * 1.2 + (nf.b - 0.5) * 0.10, (nm.b - 0.5) * 0.22 + (nf.b - 0.5) * 0.03, step(0.5, wb.x))) / mix(1.05, 0.40, log_);
				float row_ = floor(u);
				float shift_ = fract(sin(row_ * 91.7) * 437.5);
				float v_ = on_.y / mix(1.7, 30.0, log_) + shift_ * (1.0 - log_) + 0.5 * log_ + (nf.r - 0.5) * 0.05 * (1.0 - log_);
				who = fract(sin(vec2(row_ * 12.9 + floor(v_) * 78.2, row_ * 39.3 + floor(v_) * 11.1)) * 4375.5);
				vec2 in_ = vec2(0.5 - abs(fract(u) - 0.5), (0.5 - abs(fract(v_) - 0.5)) * 1.6);
				float end_ = 1.7 + 0.9 * who.x - abs(on_.y + (who.y - 0.5) * 0.8);      // no two logs as long
				rim_ = mix(min(in_.x, in_.y) * 1.3, min(in_.x * 1.1, end_), log_);
				to1 = -ahead_ * (fract(u) - 0.5) * 2.0;
				lie_ = ahead_;
			}
			float stone_ = smoothstep(0.05, 0.17, rim_ + (nf.b - 0.5) * 0.12) * step(0.20, who.x + (nm.g - 0.5) * 0.5 * (1.0 - log_)) * laid;
			float seam_ = smoothstep(0.20, 0.03, rim_) * laid;
			vec3 slab = mix(vec3(0.17, 0.155, 0.17), vec3(0.34, 0.30, 0.30), who.y) * (0.72 + 0.56 * nf.g) * mix(vec3(1.0), vec3(1.65, 1.30, 0.95), wa.w) * (1.0 - 0.45 * wb.y);
			slab *= mix(vec3(1.0), mix(vec3(0.62, 0.62, 0.56), vec3(0.28, 0.42, 0.14), smoothstep(0.44, 0.60, nm.g * 0.6 + nf.b * 0.4)), clamp(wa.x + wa.y + wb.w, 0.0, 1.0));      // green country: old, damp, mossed over
			if (log_ > 0.5) {      // grey wood gone dark with wet, its grain along the log
				float grain_ = noise4(vec2(dot(p.xz, vec2(-lie_.y, lie_.x)) * 0.35, dot(p.xz, lie_) * 5.0 + who.x * 40.0), 1.3).g;
				slab = mix(vec3(0.095, 0.075, 0.053), vec3(0.20, 0.17, 0.125), smoothstep(0.25, 0.75, grain_)) * (0.55 + 0.7 * who.y) * (0.45 + 0.75 * smoothstep(0.05, 0.42, rim_));      // round: dark where it turns under
			}
			result.albedo = mix(result.albedo, mix(result.albedo * 0.45, mix(vec3(0.07, 0.095, 0.05), vec3(0.030, 0.026, 0.028), wb.y), smoothstep(0.42, 0.62, nm.b)), seam_ * 0.75);
			float near_ = 1.0 - smoothstep(9.0, 26.0, dist);
			if (near_ > 0.0) {      // underfoot: chisel marks, pits and hair cracks, each slab cut in its own direction
				float turn_ = who.x * 6.283;
				vec2 q2 = mat2(vec2(cos(turn_), sin(turn_)), vec2(-sin(turn_), cos(turn_))) * p.xz;
				vec4 f1 = noise4(q2 * vec2(1.0, 2.2), 1.9);
				vec4 f2 = noise4(q2.yx + 7.0, 0.83);
				float pit_ = smoothstep(0.60, 0.80, f2.r) * 0.24 + smoothstep(0.018, 0.0, abs(f1.g - 0.5)) * 0.60 * step(0.45, who.y);
				slab *= mix(1.0, (0.80 + 0.45 * f1.r) * (1.0 - pit_), near_);
				slab *= 1.0 + 0.55 * near_ * smoothstep(0.10, 0.17, rim_) * smoothstep(0.30, 0.19, rim_);      // edges worn pale
				result.n = normalize(result.n + vec3(f1.b - 0.5, 0.0, f2.b - 0.5) * 0.55 * near_ * stone_);
			}
			result.albedo = mix(result.albedo, slab, stone_ * 0.88);
			result.n = normalize(result.n - vec3(to1.x, 0.0, to1.y) * smoothstep(0.24, 0.05, rim_) * stone_ * 0.9 + vec3(who.x - 0.5, 0.0, who.y - 0.5) * 0.16 * stone_);
		}
	}

	// The Ashen lands underfoot: cinders and scales of cooled crust, pale ash blown into the hollows, and skin on the fire in the cracks.
	float cinder = wb.y * (1.0 - rockiness) * (1.0 - smoothstep(16.0, 42.0, dist)) * (1.0 - snow);
	if (cinder > 0.01) {
		vec4 k1 = noise4(p.xz, 0.42);
		vec4 k2 = noise4(p.zx + 3.0, 1.7);
		float scale_ = smoothstep(0.035, 0.0, abs(k2.r - 0.5 + (k1.g - 0.5) * 0.25));      // edges of the scales
		vec3 burnt_ = mix(vec3(0.050, 0.043, 0.046), vec3(0.135, 0.105, 0.095), k1.r) * (1.0 - 0.65 * scale_);
		burnt_ = mix(burnt_, vec3(0.30, 0.275, 0.275), smoothstep(0.56, 0.74, k2.b * 0.55 + k1.b * 0.45) * 0.75);
		float open_ = cinder * (1.0 - 0.75 * smoothstep(0.35, 0.75, trail.x)) * (1.0 - 0.85 * slabs_);
		result.albedo = mix(result.albedo, burnt_, 0.72 * open_);
		result.n = normalize(result.n + vec3(k1.g - 0.5, 0.0, k1.a - 0.5) * 0.9 * open_ + vec3(k2.g - 0.5, 0.0, k2.a - 0.5) * 0.5 * open_);
		way_fire *= 1.0 - 0.80 * cinder * smoothstep(0.48, 0.62, k2.a * 0.6 + k1.r * 0.4);
	}

	// Its giant has left its mark on the land.
	if (giant_deed.w > 0.5 && giant_deed.w < 2.5 && rim_beds <= 0.0 && distance(p.xz, giant_deed.xy) < giant_deed.z * 1.25) {
		float far_ = distance(p.xz, giant_deed.xy) / giant_deed.z;
		float deed_ = smoothstep(1.0, 0.72, far_ + (nb.r - 0.5) * 0.55 + (nm.g - 0.5) * 0.30) * (1.0 - 0.5 * rockiness) * (1.0 - 0.6 * smoothstep(0.35, 0.75, trail.x));
		vec4 d1 = noise4(p.xz, 0.37);
		vec4 d2 = noise4(p.zx + 7.0, 1.4);
		if (giant_deed.w < 1.5) {      // burned: soot, pale ash in drifts (no glowing splits from noise4: near the eye they fell apart into rows of red dots)
			vec3 soot = mix(vec3(0.030, 0.026, 0.026), vec3(0.085, 0.068, 0.058), d1.r);
			soot = mix(soot, vec3(0.25, 0.225, 0.215), smoothstep(0.55, 0.72, d2.b * 0.5 + d1.b * 0.5) * 0.7);
			result.albedo = mix(result.albedo, soot, deed_ * 0.93 * (1.0 - 0.7 * slabs_));
			charred = deed_;
			result.n = normalize(result.n + vec3(d1.g - 0.5, 0.0, d1.a - 0.5) * 0.35 * deed_);
		} else {      // trodden: the turf torn to mud, and the pits of its feet, a pool in the deepest
			float torn = deed_ * smoothstep(0.42, 0.62, nm.r * 0.5 + d1.r * 0.5 + 0.10 * (1.0 - far_));
			result.albedo = mix(result.albedo, vec3(0.055, 0.040, 0.026) * (0.7 + 0.6 * d2.r), torn * 0.85);
			vec2 on_ = giant_step.xy;
			vec2 from_ = p.xz - giant_deed.xy;
			float back_ = dot(from_, on_);
			float nth = clamp(floor(back_ / giant_step.z + 0.5), 0.0, 7.0);
			vec2 foot_ = vec2(back_ - nth * giant_step.z, on_.x * from_.y - on_.y * from_.x - (mod(nth, 2.0) < 0.5 ? 1.0 : -1.0) * giant_step.z * 0.26);
			foot_ += (nm.rb - 0.5) * giant_step.w * 0.35;
			float pit = length(foot_ / vec2(giant_step.w * 0.5, giant_step.w * 0.27));
			float in_ = smoothstep(1.0, 0.86, pit);
			float lip_ = smoothstep(1.5, 1.05, pit) * (1.0 - in_);
			result.albedo = mix(result.albedo, vec3(0.040, 0.030, 0.020) * (0.6 + 0.8 * d2.g), max(in_ * 0.95, lip_ * 0.6));
			vec2 slope_ = (on_ * foot_.x + vec2(-on_.y, on_.x) * foot_.y) / max(length(foot_), 0.1);
			result.n = normalize(result.n + vec3(slope_.x, 0.0, slope_.y) * (lip_ * 0.9 - in_ * smoothstep(0.55, 0.95, pit) * 1.6));
			result.rough = mix(result.rough, 0.12, smoothstep(0.62, 0.50, pit + (d1.b - 0.5) * 0.3));
			wet = max(wet, smoothstep(0.62, 0.50, pit + (d1.b - 0.5) * 0.3) * 0.85);
		}
	}

	// The vale in flower: past the reach of the real blossoms its meadows still stand in drifts of white, violet and gold.
	float bloom_ = wa.x * (1.0 - step(0.001, rim_beds)) * smoothstep(0.86, 0.95, up) * (1.0 - rockiness) * (1.0 - smoothstep(0.05, 0.3, trail.x)) * smoothstep(12.0, 30.0, dist) * (1.0 - smoothstep(320.0, 620.0, dist)) * (1.0 - snow);
	if (bloom_ > 0.01) {
		vec4 nw_ = noise_wide(p.xz * 2.7 + 90.0);
		vec3 lots = smoothstep(vec3(0.50, 0.53, 0.55), vec3(0.62, 0.64, 0.66), vec3(nw_.r, nw_.g, nw_.b) + (nm.rgb - 0.5) * 0.30);
		// Loose drifts in them, torn at their edges; each is a scatter of specks no two alike, which flow together farther off.
		vec4 n5 = noise4(p.xz + (nm.rg - 0.5) * 5.0, 9.7);
		vec4 n6 = noise4(p.xz * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)), 2.6);
		vec2 s5 = p.xz * mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) + (n6.rb - 0.5) * 0.9;
		float speck_ = smoothstep(0.54, 0.66, noise4(s5, 1.37).b * 0.55 + noise4(s5.yx + 3.1, 0.61).r * 0.45);
		float clump_ = smoothstep(0.50, 0.66, n5.r * 0.6 + n6.g * 0.4);
		float seen_ = clump_ * mix(0.10 + 0.55 * speck_, 0.30, smoothstep(50.0, 130.0, dist));
		seen_ = mix(seen_, 0.08, smoothstep(150.0, 380.0, dist)) * smoothstep(30.0, 62.0, dist);      // nearer there are real ones
		float l_ = dot(result.albedo, vec3(0.3, 0.6, 0.1));
		result.albedo = mix(result.albedo, l_ * vec3(0.62, 1.28, 0.30), 0.55 * bloom_);      // and the grass between them is June's
		result.albedo *= 1.0 + 0.35 * (nw_.a - 0.5) - 0.20 * max(lots.x, max(lots.y, lots.z));      // deeper grass between them
		result.albedo = mix(result.albedo, vec3(0.80, 0.78, 0.70), lots.x * seen_ * bloom_);
		result.albedo = mix(result.albedo, vec3(0.30, 0.14, 0.62), lots.y * seen_ * bloom_);
		result.albedo = mix(result.albedo, vec3(0.80, 0.50, 0.06), lots.z * seen_ * bloom_ * 0.8);
	}

	// Large-scale tonal variation, so a whole valley is never one swatch.
	vec3 c = result.albedo;
	c *= 1.0 + (nb.r - 0.5) * 2.0 * macro_variation + (nm.r - 0.5) * macro_variation * 0.5;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation) * brightness;

	float sky = 1.0;       // how much of it the ground there sees
	if (rim_beds > 0.0) {
		vec3 gn = normalize(v_world_normal);
		rim_regions(c, result.n, result.rough, p, gn, nb, nm, wa, wb, wc, snow, dist);
		rim_cliff(c, result.n, result.rough, p, gn, nb, nm, wa, wb, wc, snow, rim_carved, COLOR.r, COLOR.g);
		// Not on a gorge's walls under a lip: they are steep and far below any lake's bank.
		float bank = max(smoothstep(0.30, 0.55, gn.y), smoothstep(-9.0, -3.0, p.y)) * step(-34.0, p.y);
		if (COLOR.b < 0.5 && bank > 0.0) {
			vec3 dry = c;
			vec3 dry_n = result.n;
			rim_shore(c, result.n, result.rough, p, gn, nb, nm, wa, wb, wc, snow);
			c = mix(dry, c, bank);
			result.n = normalize(mix(dry_n, result.n, bank));
		}
		vec4 wb_ash = vec4(wb.x, rim_burnt(p, nb, wb.y, snow), wb.zw);
		sky = rim_range(c, result.n, result.rough, p, dpx, dpy, wn, up, nb, nm, wa, wb_ash, wc, COLOR.a * 2.0, dist, rim_carved);
		c *= ash_tint(p, wb_ash.y) * (1.0 - 0.3 * wb_ash.y * smoothstep(0.88, 0.70, gn.y));
		if (max(wa.z, snow) > 0.02 && dist < 130.0) wind_ridges(c, result.n, p, gn, nm, max(wa.z, snow), dist);
	} else if (p.x > 1600.0 && abs(p.z - 230.0) < 1500.0) {      // the old land turns to lava rock on its way to the Cinder Horn
		float old_ash = wb.y * smoothstep(1600.0, 1900.0, p.x);
		rim_regions(c, result.n, result.rough, p, normalize(v_world_normal), nb, nm, vec4(0.0), vec4(0.0, old_ash, 0.0, 0.0), vec4(0.0), 0.0, dist);
		c *= ash_tint(p, rim_burnt(p, nb, old_ash, 0.0));
	}

	// Within a few steps of the eye one photo over metres of ground is a smear: grains, twigs and cracks the size of a finger come back.
	float close_ = (1.0 - smoothstep(8.0, 26.0, dist)) * (1.0 - wet) * (1.0 - glaze) * smoothstep(0.62, 0.80, up);
	if (close_ > 0.01 && rim_beds == 0.0) {
		int fine_ = max(wa.z, snow) > 0.5 ? L_SNOW : wb.y > 0.5 ? L_BASALT : wa.w > 0.5 ? L_BADLAND : wb.x > 0.5 ? L_MUD : slabs_ > 0.5 ? L_ROCK : wa.y > 0.5 ? L_FOREST : L_DIRT;
		const mat2 ASKEW = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79));
		vec2 q_ = ASKEW * p.xz / 0.95 + (nm.rg - 0.5) * 0.8;
		vec2 qx = ASKEW * dpx.xz / 0.95 * 0.7;
		vec2 qy = ASKEW * dpy.xz / 0.95 * 0.7;
		vec4 f_ = textureGrad(albedo_height, vec3(q_, float(fine_)), qx, qy);
		float mean_ = max(dot(photo_mean(fine_), vec3(0.3, 0.6, 0.1)), 0.01);
		float bite = fine_ == L_SNOW ? 0.35 : 0.62;
		c *= mix(1.0, clamp(mix(dot(f_.rgb, vec3(0.3, 0.6, 0.1)) / mean_, 0.35 + 1.3 * f_.a, 0.45), 0.35, 1.75), close_ * bite);
		vec2 g_ = (textureGrad(normal_rough, vec3(q_, float(fine_)), qx, qy).rg - 0.5) * vec2(1.0, -1.0) * ASKEW;
		result.n = normalize(result.n + vec3(g_.x, 0.0, g_.y) * 1.5 * close_ * bite);
	}

	// In the shade everything was lit alike from all round and the ground went flat. The open sky lies to the
	// north, away from the Wall: what faces it is paler, and the hollows between blades and stones are darker.
	if (detail > 0.0) {
		const vec3 OPEN = vec3(-0.40, 0.55, -0.73);
		c *= 1.0 + clamp(dot(result.n - wn, OPEN), -0.45, 0.45) * shade_relief * detail;
		c *= mix(1.0, mix(1.0 - 0.42 * shade_relief, 1.0 + 0.16 * shade_relief, smoothstep(0.12, 0.78, result.height)), detail * (1.0 - wet) * (1.0 - snow * 0.7));
	}

	if (snow > 0.05 && wa.z > 0.05) {      // steep snow is never smooth: it slides down in flutes, blue in between, and tears open where it hangs
		float steep_ = snow * wa.z * smoothstep(0.95, 0.80, up) * smoothstep(0.34, 0.52, up) * (1.0 - rockiness);
		if (steep_ > 0.01) {
			float along = p.y * 0.55 + (nb.g - 0.5) * 8.0;
			float side_ = smoothstep(0.35, 0.65, wn.x * wn.x / max(wn.x * wn.x + wn.z * wn.z, 1e-4));
			vec2 fx = noise_wide(vec2(p.x * 5.5, along)).rg * 0.62 + noise_wide(vec2(p.x * 15.0, along * 2.0) + 60.0).rg * 0.38;
			vec2 fz = noise_wide(vec2(p.z * 5.5, along) + 25.0).rg * 0.62 + noise_wide(vec2(p.z * 15.0, along * 2.0) + 90.0).rg * 0.38;
			vec2 flute = mix(fx, fz, side_);
			c = mix(c, c * vec3(0.42, 0.62, 0.88), steep_ * smoothstep(0.56, 0.34, flute.x) * 0.9);
			c = mix(c, vec3(0.92, 0.95, 1.0), steep_ * smoothstep(0.56, 0.70, flute.x) * 0.55);
		}
	}
	if (wa.z > 0.05 && up < 0.90 && rim_beds == 0.0) {      // the frozen land's cliffs: dark ribs of slate, snow caught on their ledges, old blue ice down the clefts
		float crag_ = smoothstep(0.45, 0.90, wa.z) * (1.0 - smoothstep(0.05, 0.3, first)) * smoothstep(0.90, 0.74, up + (nb.r - 0.5) * 0.16) * smoothstep(40.0, 90.0, dist);
		float side_ = smoothstep(0.35, 0.65, wn.x * wn.x / max(wn.x * wn.x + wn.z * wn.z, 1e-4));
		float lean_ = p.y * 0.5 + (nb.g - 0.5) * 30.0;
		vec2 rx = noise_wide(vec2(p.x * 1.5 + lean_ * 0.35, lean_ * 0.22)).rg * 0.60 + noise_wide(vec2(p.x * 5.0 + lean_, lean_ * 0.8) + 40.0).rg * 0.40;
		vec2 rz = noise_wide(vec2(p.z * 1.5 - lean_ * 0.35, lean_ * 0.22) + 70.0).rg * 0.60 + noise_wide(vec2(p.z * 5.0 - lean_, lean_ * 0.8) + 15.0).rg * 0.40;
		vec2 rib_ = mix(rx, rz, side_);
		float shelf = noise4(vec2((p.x + p.z) * 1.4 + lean_ * 1.2, p.y * 2.6 + rib_.x * 130.0), 420.0).g;      // (bent by the ribs: level, it drew straight stripes across a whole mountain)
		float caught = smoothstep(0.50 - 0.13 * smoothstep(150.0, 600.0, dist), 0.62, shelf * 0.34 + (1.0 - rib_.x) * 0.66 + (up - 0.66) * 0.55);
		vec3 slate = mix(vec3(0.030, 0.042, 0.070), vec3(0.15, 0.175, 0.23), smoothstep(0.32, 0.66, rib_.x));
		slate = mix(slate, vec3(0.07, 0.20, 0.33), smoothstep(0.62, 0.72, rib_.y) * smoothstep(0.52, 0.40, rib_.x) * 0.6);
		c = mix(c, mix(slate, vec3(0.80, 0.86, 0.96), caught), crag_ * 0.92);
	}
#ifdef GATE
	float gate_dark = 1.0;
	{
		bool bare = uncut > 0.5;
		bool keeper = !bare && v_more.x > 1.5;
		bool within = !bare && !keeper && v_more.x > 0.5;
		float floor_ = within ? 1.0 - COLOR.a : 0.0;
		vec3 X = v_axes[0], Y = v_axes[1], Z = v_axes[2];
		vec2 ux = dFdx(UV), uy = dFdy(UV);
		float area = ux.x * uy.y - uy.x * ux.y;
		vec3 to_right = normalize((dpx * uy.y - dpy * ux.y) * sign(area + 1e-12) + 1e-9);
		vec3 to_up = -normalize((dpy * ux.x - dpx * uy.x) * sign(area + 1e-12) + 1e-9);
		vec4 cut = vec4(0.5, 0.5, 0.5, 0.0);
		float stone = 1.0 - snow;
		vec2 on = vec2(0.0);
		float edge = 9.0;
		float band = 0.0;
		float open_ = bare ? 1.0 : COLOR.r;
		// Within some steps of the eye the cliff's photo, nine metres wide, is a smear: the same stone once more, a quarter as large.
		float near_ = (1.0 - smoothstep(16.0, 42.0, dist)) * stone * (1.0 - floor_);
		if (near_ > 0.01) {
			int b0 = 0; float w0 = -1.0;
			for (int i = 0; i < BIOMES; i++) { float w = bw_at(wa, wb, wc, i); if (w > w0) { w0 = w; b0 = i; } }
			Surf fine = rock_tri(ROCK_OF[b0], p, dpx, dpy, wn, rock_tile * 0.24, vec2(4.1, 0.7), 1.0, 1.0);
			float mean0 = max(dot(photo_mean(ROCK_OF[b0]), vec3(0.3, 0.6, 0.1)), 0.02);
			c *= mix(1.0, clamp(mix(dot(fine.albedo, vec3(0.3, 0.6, 0.1)) / mean0, 0.35 + 1.3 * fine.height, 0.4), 0.4, 1.6), near_ * (keeper ? 0.45 : 0.75));
			result.n = normalize(result.n + (fine.n - wn * dot(fine.n, wn)) * near_ * (keeper ? 0.35 : 0.9));
		}
		if (bare) {
		} else if (keeper) {
			vec4 f = texture(keepers, vec3(UV, round(v_more.x) - 2.0));
			vec2 flat_ = f.rg * 2.0 - 1.0;
			vec3 face_n = X * flat_.x + Y * flat_.y + Z * sqrt(max(1.0 - dot(flat_, flat_), 0.0));
			float whole = smoothstep(0.18, 0.45, dot(wn, Z)) * smoothstep(0.045, 0.020, abs(f.a * 0.66 - 0.06 - v_more.y));
			result.n = normalize(mix(mix(wn, result.n, 0.45), face_n + (result.n - wn) * 0.35, whole));
			cut.b = mix(0.55, f.b, whole);
			// Worn: the land's stone, calmer than on the cliff, dark in the folds, rubbed pale on what stands out.
			vec3 mean_ = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(1.06, 1.0, 0.92), 0.22);
			c = mix(c, mean_, 0.6 * stone);
			c *= max(1.0, 0.150 / max(dot(mean_, vec3(0.3, 0.6, 0.1)), 0.02)) * stone + snow;      // even black rock is grey where a chisel went over it
			c *= 0.80 * mix(1.0, mix(0.34, 1.0, smoothstep(0.30, 0.58, cut.b)) * (1.0 + 0.45 * smoothstep(0.60, 0.80, cut.b)), stone);
			open_ *= mix(0.7, 1.0, smoothstep(0.30, 0.60, cut.b));
		} else {
			cut = within ? texture(way_carving, UV) : texture(carving, UV);
			if (!within && (abs(UV.x - 0.5) > 0.492 || UV.y < 0.008 || UV.y > 0.992)) cut = vec4(0.5, 0.5, 0.5, 0.0);
			on = vec2(abs(UV.x - 0.5) * 10.24, 8.56 - UV.y * 8.96);
			if (!within) edge = (on.y < 3.7 ? on.x : length(on - vec2(0.0, 3.7))) - 2.3;
			float flank = within ? 0.0 : smoothstep(0.55, 0.25, abs(dot(wn, Z)));      // there the picture would be drawn out into stripes
			cut = mix(cut, vec4(0.5, 0.5, 0.5, 0.2), max(flank, floor_));
			vec2 slope = (cut.rg * 2.0 - 1.0) * stone;
			band = within ? 0.0 : smoothstep(0.30, 0.42, edge) * smoothstep(1.72, 1.50, edge) * smoothstep(3.0, 3.9, on.y);
			float hewn = COLOR.g * (1.0 - floor_);
			result.n = normalize(mix(result.n, wn, 0.45 * hewn));      // where it was dressed the rock's own cracks are shallower
			result.n = normalize(result.n + (within ? to_right * slope.x + to_up * slope.y : X * slope.x + Y * slope.y) * 1.7);
			float deep = smoothstep(0.47, mix(0.14, 0.30, smoothstep(14.0, 32.0, dist)), cut.b + (nf2.b - 0.5) * 0.30 * band);      // (from afar thin strokes average out)
			c *= 1.0 + (clamp(0.105 / max(dot(c, vec3(0.3, 0.6, 0.1)), 0.02), 1.0, 2.6) - 1.0) * max(band, 0.45 * hewn * (within ? 0.0 : 1.0)) * stone;
			c = mix(c, c * 1.45 + 0.022, 0.8 * band * stone);      // wiped clean, a little paler: the name stands on even stone
			c *= mix(1.0, mix(mix(0.20, 0.48, smoothstep(0.35, 0.75, nm.g)), mix(0.30, 0.20, smoothstep(12.0, 30.0, dist)) * (0.75 + 0.5 * nf.b), 0.8 * band) + (within ? 0.34 : 0.0), deep * stone) * (1.0 + 0.40 * smoothstep(0.6, 1.0, cut.b) * stone);
			// The groove's lower wall looks up at the sky, its upper wall lies in its own shade; dust has gathered at the bottom, and here and there an edge has broken away.
			c *= 1.0 + clamp(slope.y * 2.2, -0.55, 1.1) * (0.35 + 0.65 * band) * (within ? 0.0 : 1.0);
			c = mix(c, c * 1.9 + 0.02, band * stone * deep * smoothstep(0.56, 0.74, nf.r * 0.6 + nf2.g * 0.4));
			c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.66, 0.62, 0.56), 0.50 * cut.a * (1.0 - 0.5 * band) * stone);
			open_ *= mix(1.0, 0.72, deep);
		}
		// What lies on it in this land. Moss where the damp sits: in cuts, on ledges, up from the foot.
		float foot = smoothstep(0.55, 0.0, COLOR.b) * (keeper || bare ? 0.0 : 1.0);
		float damp = (0.55 - open_) * 0.5 + smoothstep(0.1, 0.7, up) * 0.55 + foot * 0.45 + smoothstep(0.5, 0.2, cut.b) * 0.25 - band * 0.35;
		float moss = smoothstep(0.52, 0.66, nm.b * 0.50 + nf.g * 0.30 + damp * 0.45 + (moss_much - 0.5) * 0.45) * smoothstep(0.02, 0.15, moss_much) * stone * (keeper ? 0.45 : 1.0) * (within ? smoothstep(-0.75, -0.1, UV.x) : 1.0);
		c = mix(c, moss_color * mix(vec3(0.34, 0.33, 0.30), vec3(0.72, 0.66, 0.50), smoothstep(0.3, 0.7, nf.r * 0.6 + result.height * 0.4)) * (0.5 + 0.9 * result.height), moss * 0.88);
		float blown = smoothstep(0.30, 0.72, up + (nf.g - 0.5) * 0.5 + foot * 0.25 + (cover_much - 0.5) * 0.3) * smoothstep(0.02, 0.2, cover_much) * smoothstep(0.10, 0.34, up) * (1.0 - within_far(within, UV.x)) * (bare ? smoothstep(0.70, 0.92, up) : 1.0);
		c = mix(c, cover_color * (0.75 + 0.4 * nf.b), blown * 0.92 * (1.0 - snow));
		result.n = normalize(mix(result.n, wn, 0.6 * blown));
		// Water has run down it for an age, from every ledge.
		float wander = dot(p, X) + (nf.r - 0.5) * 0.9 + (nm.g - 0.5) * 2.5;
		vec4 runs = texture(noise_tex, vec2(wander / 7.3, p.y / 33.0));
		c *= 1.0 - 0.45 * smoothstep(0.50, 0.68, runs.g) * smoothstep(0.38, 0.60, nb.g * 0.4 + nm.r * 0.6) * (1.0 - blown) * stone * (1.0 - floor_) * smoothstep(0.8, 0.3, up);
		c *= mix(0.55, 1.0, smoothstep(0.02, 0.30, COLOR.b + (nm.g - 0.5) * 0.25 + (keeper || bare ? 1.0 : 0.0)));
		gate_dark = mix(0.30, 1.0, smoothstep(0.05, 0.75, open_));
		if (within) {
			gate_dark = max(COLOR.r, 0.30) * mix(0.6, 1.0, smoothstep(0.1, 0.5, cut.b));
			c *= mix(0.75, 1.0, smoothstep(0.0, 0.8, COLOR.r)) * (1.0 - 0.8 * clamp(v_more.y, 0.0, 1.0));
		} else c *= mix(0.80, 1.12, smoothstep(0.05, 0.6, open_));      // (a little paler than the cliff: here the weathered skin was cut away)
	}
#endif
	ALBEDO = clamp(c, 0.0, 1.0);
	if (rim_beds > 0.0) wet *= smoothstep(-0.3, 0.1, p.y);      // no film of water on the bed of a lake
	// Dry ground: a low sun must not turn it to wet gravel.
	wet *= (1.0 - trail.x) * (1.0 - snow);
	wet = max(wet, glaze * 0.92);      // the old ice shows the sky
	ROUGHNESS = mix(clamp(result.rough, rim_beds > 0.0 ? 0.2 : 0.62, 1.0), mix(0.05, 0.40, night_amount * wc.y), wet);     // (by night the moon would blind on a mirror; round the lakes the shore is wet: rim_shore)
	SPECULAR = mix(mix(0.04, 0.6, wet), 0.34, glaze);      // (the evening's orange may lie on the ice, never cover its blue)
	ROUGHNESS = mix(ROUGHNESS, 1.0, charred);      // soot gives no sun back: a low one drew rows of red dots on it
	SPECULAR *= 1.0 - charred;
	METALLIC = 0.92 * wet * wc.y * (1.0 - 0.55 * night_amount);      // the pan under its film of water: the sky, upside down
	EMISSION = vein_color * max(lit_vein, 0.0) * vein_energy * (1.0 - rockiness) * (1.0 - trail.x);
	EMISSION += c * vec3(0.30, 0.95, 1.25) * glaze * mix(0.15, 0.07, night_amount);      // light goes into the ice and comes out blue
	EMISSION += mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.55, 0.14), smoothstep(0.5, 1.0, smoulder)) * smoulder * 2.6 * (1.0 - rockiness) * (1.0 - trail.x);
	EMISSION += mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.55, 0.14), smoothstep(0.5, 1.0, way_fire)) * way_fire * 2.4 * (1.0 - rockiness);
	ALBEDO *= 1.0 - 0.6 * way_fire;
	if (giant_deed.w > 2.5) {      // the cold fire in its ribs lies on the snow and goes down into the ice
		vec3 to_heart = vec3(giant_deed.x, giant_step.x, giant_deed.y) - p;
		float near_ = 1.0 - smoothstep(0.0, giant_deed.z, length(to_heart));
		EMISSION += (c * 0.8 + 0.06) * vec3(0.10, 0.52, 1.35) * near_ * near_ * (0.35 + 0.65 * max(dot(wn, normalize(to_heart)), 0.0)) * mix(3.4, 1.6, night_amount);
	}
	AO = mix(0.55, 1.0, result.height) * mix(1.0, COLOR.r, rim_carved) * sky;
	AO_LIGHT_AFFECT = mix(0.3, 0.5, max(rim_carved, rim_beds * 0.6));
#ifdef GATE
	AO = mix(0.7, 1.0, result.height) * gate_dark;
	AO_LIGHT_AFFECT = v_more.x > 0.5 && v_more.x < 1.5 && uncut < 0.5 ? 0.9 : 0.25;
	EMISSION *= gate_dark;
#endif
	if (rain_wet.x >= 0.0 && wb.x > 0.3 && dist < 130.0 && way_.y > -60.0 && way_.y < 60.0) {      // the fen about the old road: black peat, and still water in every dip of it
		float here_ = smoothstep(0.3, 0.8, wb.x) * (1.0 - rockiness) * (1.0 - smoothstep(34.0, 58.0, abs(way_.y))) * (1.0 - smoothstep(80.0, 130.0, dist));
		ALBEDO = mix(ALBEDO, mix(vec3(dot(ALBEDO, vec3(0.3, 0.6, 0.1))), ALBEDO, 0.55) * vec3(0.46, 0.52, 0.42), here_);
		vec4 dip = texture(noise_tex, p.xz / 17.0 + 0.37);
		float deep = dip.r * 0.60 + dip.b * 0.30 + (1.0 - result.height) * 0.14 - mix(0.60, 0.545, smoothstep(14.0, 3.0, abs(way_.y)));
		float lies = smoothstep(0.990, 0.998, min(up, wn.y)) * here_;
		float pool = smoothstep(0.002, 0.014, deep) * lies;
		ALBEDO *= 1.0 - 0.55 * smoothstep(-0.07, 0.002, deep) * lies;
		ALBEDO = mix(ALBEDO, vec3(0.012, 0.017, 0.010), pool * 0.92);
		ROUGHNESS = mix(mix(ROUGHNESS, 0.55, smoothstep(-0.06, 0.0, deep) * lies), 0.05, pool);
		SPECULAR = mix(mix(SPECULAR, 0.25, smoothstep(-0.06, 0.0, deep) * lies), 0.65, pool);
		AO = mix(AO, 1.0, pool);
		result.n = normalize(mix(result.n, vec3(0.006 * sin(p.x * 5.0 + TIME), 1.0, 0.006 * sin(p.z * 6.0 - TIME * 1.1)), pool * 0.97));
	}
	if (rain_wet.x > 0.0) {
		// Only where it rains, not in the sand or snow next door.
		float soaked = rain_wet.x * clamp(wa.x + wa.y + wb.x + wb.w + wc.x + wc.w, 0.0, 1.0) * (1.0 - snow) * (1.0 - wet);
		float pool = 0.0;
		if (rain_wet.y > 0.0 && dist < 90.0) {
			vec4 dip = texture(noise_tex, p.xz / 13.0);
			float low = dip.r * 0.62 + dip.b * 0.30 + (1.0 - result.height) * 0.10 + trail.x * 0.05;
			float deep = low - mix(0.80, 0.665, rain_wet.y);
			float lies = smoothstep(0.9925, 0.9986, min(up, wn.y)) * soaked * (1.0 - rockiness) * (1.0 - smoothstep(55.0, 90.0, dist));
			pool = smoothstep(0.002, 0.034, deep) * lies;
			// Soft dark mud round it, and the ground below lost in brown water where it is deeper.
			ALBEDO *= 1.0 - 0.45 * smoothstep(-0.034, 0.002, deep) * lies;
			ALBEDO = mix(ALBEDO, vec3(0.085, 0.070, 0.050), smoothstep(0.004, 0.05, deep) * lies * 0.85);
		}
		float earth = clamp(max(trail.x, max(dirt_t, rockiness)), 0.0, 1.0);
		ALBEDO *= mix(1.0, mix(0.64, 0.54, earth), soaked) * mix(1.0, 0.6, pool);
		// Grass only darkens: with a gloss on it whole meadows turned white against the sun. Earth and stone shine a little, near you.
		float bare = earth * (1.0 - smoothstep(25.0, 60.0, dist)) * soaked;
		ROUGHNESS = mix(mix(max(ROUGHNESS, 0.85 * soaked), 0.70, bare), 0.22, pool);
		SPECULAR = mix(mix(mix(SPECULAR, 0.10, soaked), 0.20, bare), 0.30, pool);      // brown rain water, no mirror
		AO = mix(AO, 1.0, pool);
		result.n = normalize(mix(result.n, vec3(0.0, 1.0, 0.0), pool * 0.96));
	}
	// A slope turned away from a low sun is in its own shade, whatever its small bumps face: the shadow map alone let the sun through in rows of dots.
	result.n = normalize(result.n - sun_toward * max(dot(result.n, sun_toward), 0.0) * smoothstep(0.10, 0.0, dot(wn, sun_toward)));
	NORMAL = normalize((VIEW_MATRIX * vec4(result.n, 0.0)).xyz);
}      // FIRST_PASS
}
