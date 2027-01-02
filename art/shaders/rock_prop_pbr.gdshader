shader_type spatial;
// The Wall: boulders, outcrops and spires of the land beyond, in the same
// photo textures as the cliffs around them (terrain_common). Each rock:
//   - takes the rock of the biome it stands in (read from the biome map at
//     the instance's origin), with an alternate rock blended in for some,
//   - gets its own texture offset and brightness (no two rocks match),
//   - wears a cap of that biome's ground on its top faces: moss and grass in
//     green lands, snow up high and in the Frostpeaks, sand on shores, and a
//     dark damp band where it meets the ground.
// Works on MultiMesh instances and on plain meshes.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/include/terrain_common.gdshaderinc"

uniform float rock_tile = 4.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.1;
uniform float cap_amount : hint_range(0.0, 1.0) = 0.75;
uniform float detail_end = 70.0;
uniform float far_start = 160.0;
uniform bool one_rock = false;   // pieces of one cliff: never the alternate rock
// 0 = ignore the instance colour; 1 = tint fully by it (relative to grey).
uniform float instance_tint : hint_range(0.0, 1.0) = 0.25;
// For BeyondRocks meshes (scripts/beyond/beyond_rocks.gd); off for all others.
uniform bool piece_uv = false;   // UV.x = depth in a crack, UV.y = random per piece
uniform float carved : hint_range(0.0, 1.0) = 0.0;   // vertex colour is shade: old dirt sits in what was cut
uniform bool own_up = false;     // "above the ground" follows the instance's own up axis
uniform int cap_force = -1;      // this ground on top, whatever the region (L_ numbers)
uniform vec3 cap_tint : source_color = vec3(1.0);
uniform float lift = 1.0;         // brighter than the photo
uniform float own_grey : hint_range(0.0, 1.0) = 0.0;   // the photo's relief and grain in a colour of our own (OutpostRock)
uniform vec3 own_color : source_color = vec3(0.5);
uniform float damp_height = 0.9; // metres of damp stone above the ground line; below 0: none, for meshes of many stones on uneven ground
uniform float bury_height = 0.0; // metres of the region's ground heaped up the sides
uniform float waterline : hint_range(0.0, 1.0) = 0.0;   // stands in a lake (level at y = 0): wet and dark at the water, no sand on top
uniform float ground_match : hint_range(0.0, 1.0) = 0.0;   // pull toward the ground's colour

// Ground on top of rocks per biome (moss on the grass ones).
const int CAP_OF[12] = int[12](L_GRASS, L_FOREST, L_SNOW, L_BADLAND, L_MUD, L_ASH, L_SHIMMER, L_HIGHLAND,
	L_FOREST, L_SNOW, L_MUD, L_SAND);

// What the land's own shader makes of that photo on top of GROUND_TINT (measured beside it, tests/cover_shots.gd --lands):
// without it the soil at a stone's foot was paler than the soil it lay on.
const vec3 CAP_FIT[12] = vec3[12](vec3(1.0), vec3(0.87, 0.84, 0.80), vec3(0.87, 1.0, 1.14), vec3(1.20, 1.40, 1.75),
	vec3(0.90, 0.87, 0.75), vec3(1.38, 1.34, 1.50), vec3(0.54, 0.57, 0.77), vec3(1.0),
	vec3(1.0), vec3(1.0), vec3(1.0), vec3(1.0));

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_origin;
varying flat int v_biome;
varying flat int v_alt;
varying float v_seed;
varying float v_snow;
varying vec3 v_up;
varying float v_above;           // over its own ground line
varying flat vec3 v_match;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

global uniform vec2 rain_wet;      // x: how wet the rain has made it (weather.gd)
varying flat float v_wet;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_origin = MODEL_MATRIX[3].xyz;
	vec4 wa; vec4 wb; vec4 wc;
	biome_weights(v_origin.xz, vec2(0.0), wa, wb, wc);
	int best = 0; float bwt = -1.0;
	for (int i = 0; i < BIOMES; i++) {
		float w = bw_at(wa, wb, wc, i);
		if (w > bwt) { bwt = w; best = i; }
	}
	v_biome = best;
	v_seed = hash13(floor(v_origin * 3.0) + 0.5);
	v_alt = v_seed > 0.7 && !one_rock && !(ground_match > 0.0 && best == L_ASH) ? 1 : 0;   // no red strata loose on black ash
	v_up = own_up ? normalize(MODEL_MATRIX[1].xyz) : vec3(0.0, 1.0, 0.0);
	// Along its own upright, so a stand of columns sheared to a slope has its line along the slope.
	v_above = own_up ? VERTEX.y * length(MODEL_MATRIX[1].xyz) : v_world_pos.y - v_origin.y;
	v_match = vec3(1.0);
	if (ground_match > 0.0) {
		// Average colour of the ground here over that of the rock (last mips).
		vec3 ga = textureLod(albedo_height, vec3(0.5, 0.5, float(CAP_OF[best])), 9.0).rgb * GROUND_TINT[best] * CAP_FIT[best];
		vec3 ra = textureLod(albedo_height, vec3(0.5, 0.5, float(v_alt == 1 ? ROCK_ALT[best] : ROCK_OF[best])), 9.0).rgb * ROCK_TINT[best];
		// Mostly its brightness: stones on grass should not turn green.
		float lum = dot(ga, vec3(0.333)) / max(dot(ra, vec3(0.333)), 0.02);
		vec3 want = mix(vec3(lum), ga / max(ra, vec3(0.02)), 0.3);
		v_match = mix(vec3(1.0), clamp(want, 0.5, 1.8), best == 5 ? max(ground_match, 0.8) : ground_match);      // on ash a stone left black reads as a hole
	}
	// A stone of the other kind keeps its grain but takes the colour of the cliffs round it:
	// from afar the brown ones lay on white peaks like litter.
	if (v_alt == 1) {
		vec3 own = textureLod(albedo_height, vec3(0.5, 0.5, float(ROCK_OF[best])), 12.0).rgb;
		vec3 oth = textureLod(albedo_height, vec3(0.5, 0.5, float(ROCK_ALT[best])), 12.0).rgb;
		v_match *= mix(vec3(1.0), own / max(oth, vec3(0.02)), 0.8);
	}
	v_snow = max(bw_at(wa, wb, wc, 2), smoothstep(185.0, 235.0, v_origin.y));
	v_wet = rain_wet.x * clamp(wa.x + wa.y + wb.x + wb.w + wc.x + wc.w, 0.0, 1.0);      // only in the lands where it rains
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 p = v_world_pos;
	vec3 wn = normalize(v_world_normal);
	float dist = length(VERTEX);
	float detail = 1.0 - smoothstep(detail_end * 0.6, detail_end, dist);
	vec2 off = vec2(v_seed * 37.0, fract(v_seed * 13.7) * 41.0);
	if (piece_uv) off += vec2(UV.y * 19.0, UV.y * 31.0);

	int layer = v_alt == 1 ? ROCK_ALT[v_biome] : ROCK_OF[v_biome];
	float tile = rock_tile * (0.85 + v_seed * 0.4);
	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);
	// Past far_start the photo is laid on from one side only, in one lookup.
	float far = smoothstep(far_start, far_start * 1.25, dist);
	Surf r;
	if (far < 1.0) r = rock_tri(layer, p, dpx, dpy, wn, tile, off, detail, normal_strength);
	if (far > 0.0) {
		vec3 a = abs(wn);
		vec2 uv; vec2 dx; vec2 dy;
		if (a.y > a.x && a.y > a.z) { uv = p.xz; dx = dpx.xz; dy = dpy.xz; }
		else if (a.x > a.z) { uv = -p.zy; dx = -dpx.zy; dy = -dpy.zy; }
		else { uv = vec2(p.x, -p.y); dx = vec2(dpx.x, -dpx.y); dy = vec2(dpy.x, -dpy.y); }
		vec4 t = textureGrad(albedo_height, vec3((uv + off) / tile, float(layer)), dx / tile, dy / tile);
		Surf f;
		f.albedo = t.rgb; f.height = t.a; f.n = wn; f.rough = 0.85;
		if (far >= 1.0) {
			r = f;
		} else {
			r.albedo = mix(r.albedo, f.albedo, far);
			r.height = mix(r.height, f.height, far);
			r.rough = mix(r.rough, f.rough, far);
		}
	}
	vec3 tint = ROCK_TINT[v_biome] * (0.86 + fract(v_seed * 7.31) * 0.28);
	vec3 ic = COLOR.rgb / max(dot(COLOR.rgb, vec3(0.3333)), 1e-3);
	r.albedo *= tint * mix(vec3(1.0), ic, instance_tint) * v_match * lift;
	if (own_grey > 0.0) {
		float l = dot(r.albedo, vec3(0.30, 0.59, 0.11)) / 0.15;      // (0.15: the rock photo's own mean)
		r.albedo = mix(r.albedo, own_color * mix(l, l * l, 0.35), own_grey);
	}
	if (piece_uv) r.albedo *= (0.85 + UV.y * 0.3) * (1.0 - 0.6 * clamp(UV.x, 0.0, 1.0));

	float shade = mix(1.0, clamp(dot(COLOR.rgb, vec3(0.3333)), 0.0, 1.0), carved);
	r.albedo *= shade;

	// Cap of ground on the upward faces, broken up by noise.
	vec4 nm = noise4(p.xz + v_origin.zx, 9.0);
	float up = wn.y;
	float cap = smoothstep(0.45, 0.85, up + (nm.g - 0.5) * 0.5) * cap_amount * shade;
	int cap_layer = CAP_OF[v_biome];
	if (v_snow > 0.3) { cap_layer = L_SNOW; cap = max(cap, smoothstep(0.25, 0.6, up) * v_snow); }
	else if (waterline > 0.0) { cap *= smoothstep(0.9, 2.4, p.y); }
	else if (v_origin.y < 3.0) { cap_layer = L_SAND; }
	if (cap_force >= 0) { cap_layer = cap_force; }
	float above = v_above;
	float even = own_up ? COLOR.a : 1.0;      // 0 on a slope: there one height is no ground line
	vec3 cap_n = wn;
	if (bury_height > 0.0) {
		float heap = 1.0 - smoothstep(0.0, bury_height, above + (nm.b - 0.5) * bury_height * 1.2);
		// Where a slope falls away from under it, the rock shows again.
		heap *= smoothstep(-bury_height * 3.5, -bury_height * 1.5, above) * even;
		cap = max(cap, heap);
		cap_n = normalize(mix(wn, v_up, heap * 0.75));   // heaped ground catches the light like the ground
	}
	Surf result = r;
	float soil = 0.0;
	if (cap > 0.01) {
		// Laid flat from above; on a steep side from that side, or it would run in stripes.
		vec2 lie = abs(wn.y) > 0.5 ? p.xz : (abs(wn.x) > abs(wn.z) ? p.zy : p.xy);
		vec2 uv = (lie + off) / 3.0;
		vec4 a = texture(albedo_height, vec3(uv, float(cap_layer)));
		Surf c;
		c.albedo = a.rgb * (cap_force >= 0 ? cap_tint : GROUND_TINT[v_biome] * (cap_layer == CAP_OF[v_biome] ? CAP_FIT[v_biome] : vec3(1.0)));
		c.height = a.a;
		c.n = cap_n;
		c.rough = 0.9;
		if (detail > 0.0) {
			vec4 t = texture(normal_rough, vec3(uv, float(cap_layer)));
			vec3 tn = unpack_n(t, 1.0);
			c.n = normalize(mix(cap_n, normalize(vec3(tn.x, 0.0, -tn.y) + cap_n * tn.z), detail));
			c.rough = t.b;
		}
		result = hblend(r, c, cap, 0.15);
		soil = smoothstep(0.3, 0.7, cap);
	}

	// Damp, darker stone near the ground line.
	float damp = 1.0 - smoothstep(0.0, damp_height, above + (nm.b - 0.5) * damp_height * 0.67);
	damp *= even * step(0.0, damp_height);
	result.albedo *= 1.0 - damp * 0.3;
	result.rough = mix(result.rough, 0.6, damp * 0.5);

	if (waterline > 0.0) {
		float wl = p.y + (nm.b - 0.5) * 0.6 + (nm.r - 0.5) * 0.3;
		float wet = (1.0 - smoothstep(0.10, 0.42, wl)) * waterline;
		result.albedo = mix(result.albedo, vec3(dot(result.albedo, vec3(0.3, 0.5, 0.2))), 0.35);
		// Weed below the level, a dark band where the waves reach, dry pale stone above.
		result.albedo = mix(result.albedo, vec3(0.055, 0.065, 0.030), wet * smoothstep(0.12, -0.25, wl) * (0.35 + nm.g * 0.5));
		result.albedo *= mix(1.0, 0.46, wet);
		result.rough = mix(result.rough, 0.35, wet);
	}

	ALBEDO = clamp(result.albedo, 0.0, 1.0);
	ROUGHNESS = clamp(result.rough, mix(0.35, 0.88, own_grey), 1.0);      // (dry: the moss photo is of a wet wall)
	SPECULAR = 0.35;
	if (piece_uv) {      // soil and moss never shine, dry stone barely
		ROUGHNESS = max(ROUGHNESS, mix(mix(0.72, 0.5, damp), 0.95, soil) * (1.0 - step(0.01, waterline)));
		SPECULAR = mix(0.3, 0.08, soil);
	}
	AO = mix(0.5, 1.0, result.height);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(result.n, 0.0)).xyz);
	if (v_wet > 0.0) {
		ALBEDO *= mix(1.0, 0.66, v_wet);
		ROUGHNESS *= mix(1.0, 0.75, v_wet);
		SPECULAR = max(SPECULAR, (1.0 - smoothstep(25.0, 60.0, length(VERTEX))) * 0.45 * v_wet);
	}
}      // FIRST_PASS
}
