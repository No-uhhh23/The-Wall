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
uniform bool one_rock = false;   // pieces of one cliff: never the alternate rock
// 0 = ignore the instance colour; 1 = tint fully by it (relative to grey).
uniform float instance_tint : hint_range(0.0, 1.0) = 0.25;

// Ground on top of rocks per biome (moss on the grass ones).
const int CAP_OF[8] = int[8](L_GRASS, L_FOREST, L_SNOW, L_BADLAND, L_MUD, L_ASH, L_SHIMMER, L_HIGHLAND);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_origin;
varying flat int v_biome;
varying flat int v_alt;
varying float v_seed;
varying float v_snow;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_origin = MODEL_MATRIX[3].xyz;
	vec4 wa; vec4 wb;
	biome_weights(v_origin.xz, vec2(0.0), wa, wb);
	int best = 0; float bwt = -1.0;
	for (int i = 0; i < 8; i++) {
		float w = bw_at(wa, wb, i);
		if (w > bwt) { bwt = w; best = i; }
	}
	v_biome = best;
	v_seed = hash13(floor(v_origin * 3.0) + 0.5);
	v_alt = v_seed > 0.7 && !one_rock ? 1 : 0;
	v_snow = max(bw_at(wa, wb, 2), smoothstep(185.0, 235.0, v_origin.y));
}

void fragment() {
	vec3 p = v_world_pos;
	vec3 wn = normalize(v_world_normal);
	float dist = length(VERTEX);
	float detail = 1.0 - smoothstep(detail_end * 0.6, detail_end, dist);
	vec2 off = vec2(v_seed * 37.0, fract(v_seed * 13.7) * 41.0);

	int layer = v_alt == 1 ? ROCK_ALT[v_biome] : ROCK_OF[v_biome];
	Surf r = rock_tri(layer, p, dFdx(p), dFdy(p), wn, rock_tile * (0.85 + v_seed * 0.4), off, detail, normal_strength);
	vec3 tint = ROCK_TINT[v_biome] * (0.86 + fract(v_seed * 7.31) * 0.28);
	vec3 ic = COLOR.rgb / max(dot(COLOR.rgb, vec3(0.3333)), 1e-3);
	r.albedo *= tint * mix(vec3(1.0), ic, instance_tint);

	// Cap of ground on the upward faces, broken up by noise.
	vec4 nm = noise4(p.xz + v_origin.zx, 9.0);
	float up = wn.y;
	float cap = smoothstep(0.45, 0.85, up + (nm.g - 0.5) * 0.5) * cap_amount;
	int cap_layer = CAP_OF[v_biome];
	if (v_snow > 0.3) { cap_layer = L_SNOW; cap = max(cap, smoothstep(0.25, 0.6, up) * v_snow); }
	else if (v_origin.y < 3.0) { cap_layer = L_SAND; }
	Surf result = r;
	if (cap > 0.01) {
		vec2 uv = (p.xz + off) / 3.0;
		vec4 a = texture(albedo_height, vec3(uv, float(cap_layer)));
		Surf c;
		c.albedo = a.rgb * GROUND_TINT[v_biome];
		c.height = a.a;
		c.n = wn;
		c.rough = 0.9;
		if (detail > 0.0) {
			vec4 t = texture(normal_rough, vec3(uv, float(cap_layer)));
			vec3 tn = unpack_n(t, 1.0);
			c.n = normalize(mix(wn, normalize(vec3(tn.x, 0.0, -tn.y) + wn * tn.z), detail));
			c.rough = t.b;
		}
		result = hblend(r, c, cap, 0.15);
	}

	// Damp, darker stone near the ground line.
	float ground_y = v_origin.y;
	float damp = 1.0 - smoothstep(0.0, 0.9, p.y - ground_y + (nm.b - 0.5) * 0.6);
	result.albedo *= 1.0 - damp * 0.3;
	result.rough = mix(result.rough, 0.6, damp * 0.5);

	ALBEDO = clamp(result.albedo, 0.0, 1.0);
	ROUGHNESS = clamp(result.rough, 0.35, 1.0);
	SPECULAR = 0.35;
	AO = mix(0.5, 1.0, result.height);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(result.n, 0.0)).xyz);
}
