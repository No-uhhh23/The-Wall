// The Wall: shared pieces of the photo-textured land (terrain_pbr, rock_prop_pbr).
// Texture arrays and layer layout: art/textures/terrain/CREDITS.md.
// Biome map and noise are baked at runtime by BeyondTerrainTex and set on
// every material that uses this file (BeyondTerrainTex.apply_to).

uniform sampler2DArray albedo_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D biome_a : filter_linear, repeat_disable;
uniform sampler2D biome_b : filter_linear, repeat_disable;
uniform sampler2D biome_c : filter_linear, repeat_disable;
// R: broad patches (1 tile = 256 m at noise_scale 1), G: medium, B: fine, A: cells.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform bool has_biome_map = false;
// North-west corner and size of the land (BeyondTerrainTex.set_extent).
uniform vec2 world_min = vec2(-2048.0, -6144.0);
uniform vec2 world_size = vec2(4096.0, 8192.0);

const int L_GRASS = 0;
const int L_FOREST = 1;
const int L_SNOW = 2;
const int L_BADLAND = 3;
const int L_MUD = 4;
const int L_ASH = 5;
const int L_SHIMMER = 6;
const int L_HIGHLAND = 7;
const int L_SAND = 8;
const int L_DIRT = 9;
const int L_ROCK = 10;
const int L_STRATA = 11;
const int L_MOSSROCK = 12;
const int L_BASALT = 13;
const int L_PALEROCK = 14;

// Per biome (BeyondWorldGen.Biome order: VALE, DEEPWOOD, FROSTPEAKS,
// BADLANDS, MIREFEN, ASHEN, SHIMMER, HIGHLANDS, EVERFALL, SALTMIRROR,
// NIGHTFOLD, SHORE).
const int BIOMES = 12;
const int GROUND_OF[12] = int[12](L_GRASS, L_FOREST, L_SNOW, L_BADLAND, L_MUD, L_ASH, L_SHIMMER, L_HIGHLAND,
	L_FOREST, L_SNOW, L_MUD, L_HIGHLAND);
const int ROCK_OF[12] = int[12](L_ROCK, L_MOSSROCK, L_PALEROCK, L_STRATA, L_MOSSROCK, L_BASALT, L_PALEROCK, L_ROCK,
	L_ROCK, L_PALEROCK, L_BASALT, L_BASALT);
// A second rock that streaks through the first in big patches (variety on
// long mountain faces).
const int ROCK_ALT[12] = int[12](L_PALEROCK, L_ROCK, L_ROCK, L_ROCK, L_ROCK, L_STRATA, L_ROCK, L_MOSSROCK,
	L_MOSSROCK, L_PALEROCK, L_ROCK, L_ROCK);
const vec3 GROUND_TINT[12] = vec3[12](
	vec3(0.92, 0.97, 0.80), vec3(0.78, 0.86, 0.70), vec3(1.0, 1.0, 1.0), vec3(1.12, 0.86, 0.66),
	vec3(0.86, 0.90, 0.78), vec3(0.85, 0.82, 0.84), vec3(0.98, 0.88, 1.18), vec3(0.98, 1.02, 0.92),
	vec3(1.16, 0.84, 0.52), vec3(0.90, 0.87, 0.85), vec3(0.42, 0.50, 0.86), vec3(0.62, 0.74, 0.70));
// A drier / sun-bleached version of each ground, blended in broad patches.
const vec3 GROUND_DRY[12] = vec3[12](
	vec3(1.10, 1.00, 0.66), vec3(0.95, 0.85, 0.62), vec3(0.96, 0.98, 1.04), vec3(1.18, 0.95, 0.75),
	vec3(0.95, 0.92, 0.70), vec3(0.95, 0.92, 0.92), vec3(1.05, 0.95, 1.20), vec3(1.08, 1.0, 0.74),
	vec3(1.12, 0.80, 0.60), vec3(1.04, 0.95, 0.93), vec3(1.05, 0.85, 1.15), vec3(1.12, 0.92, 0.72));
const vec3 ROCK_TINT[12] = vec3[12](
	vec3(0.98, 0.97, 0.96), vec3(0.88, 0.94, 0.88), vec3(0.86, 0.92, 1.02), vec3(1.0, 0.95, 0.92),
	vec3(0.82, 0.88, 0.80), vec3(1.35, 1.28, 1.30), vec3(0.96, 0.86, 1.16), vec3(0.95, 0.95, 0.93),
	vec3(1.06, 0.92, 0.80), vec3(1.30, 1.22, 1.18), vec3(0.95, 1.05, 1.65), vec3(1.05, 1.08, 1.15));

struct Surf { vec3 albedo; float height; vec3 n; float rough; };

vec4 noise4(vec2 xz, float scale_m) {
	return texture(noise_tex, xz / scale_m);
}

// Broad noise that does not visibly repeat across the 4 km map: two scales,
// turned against each other, the smaller one bent by the larger.
vec4 noise_wide(vec2 xz) {
	vec4 b = texture(noise_tex, vec2(0.79 * xz.x - 0.61 * xz.y, 0.61 * xz.x + 0.79 * xz.y) / 811.0 + 0.37);
	vec4 a = texture(noise_tex, (xz + (b.rg - 0.5) * 300.0) / 283.0);
	return clamp((a + b - 1.0) * 0.8 + 0.5, 0.0, 1.0);
}

// 12 biome weights at a world position (sharpened, normalised): wa holds
// biomes 0-3, wb biomes 4-7, wc biomes 8-11.
void biome_weights(vec2 xz, vec2 warp, out vec4 wa, out vec4 wb, out vec4 wc) {
	if (!has_biome_map) {
		wa = vec4(1.0, 0.0, 0.0, 0.0);
		wb = vec4(0.0);
		wc = vec4(0.0);
		return;
	}
	vec2 uv = (xz + warp - world_min) / world_size;
	wa = textureLod(biome_a, uv, 0.0);
	wb = textureLod(biome_b, uv, 0.0);
	wc = textureLod(biome_c, uv, 0.0);
	wa *= wa;
	wb *= wb;
	wc *= wc;
	float t = max(dot(wa, vec4(1.0)) + dot(wb, vec4(1.0)) + dot(wc, vec4(1.0)), 1e-4);
	wa /= t;
	wb /= t;
	wc /= t;
}

float bw_at(vec4 wa, vec4 wb, vec4 wc, int i) {
	int k = i % 4;
	return i < 4 ? wa[k] : (i < 8 ? wb[k] : wc[k]);
}

vec3 unpack_n(vec4 t, float strength) {
	vec2 xy = (t.rg * 2.0 - 1.0) * strength;
	return vec3(xy, sqrt(max(1.0 - dot(xy, xy), 0.0)));
}

// Blend `top` over `base` by amount t, letting the taller texture win.
Surf hblend(Surf base, Surf top, float t, float sharp) {
	if (t <= 0.0) return base;
	if (t >= 1.0) return top;
	float x = mix(-1.0, 1.0, t) + (top.height - base.height) * 0.7;
	float f = smoothstep(-sharp, sharp, x);
	Surf s;
	s.albedo = mix(base.albedo, top.albedo, f);
	s.height = mix(base.height, top.height, f);
	s.n = normalize(mix(base.n, top.n, f));
	s.rough = mix(base.rough, top.rough, f);
	return s;
}

// ---- Sampling without visible repeats ------------------------------------
// A photo repeated on a grid shows as rows of identical squares from a
// distance. Instead, a smooth noise field `k` numbers wandering, tile-sized
// regions (1, 2, 3, ...) and each number shows the photo at its own random
// offset, mirroring and tilt. Neighbouring regions join along the photo's own
// height map. Costs 1 fetch inside a region, 2 near a join (about 1.5).

vec4 region_hash(float i) {
	return fract(abs(sin(i * vec4(12.9898, 78.233, 37.719, 53.17) + vec4(1.3, 2.1, 4.7, 0.9))) * 4375.8547);
}

// Region number field for a plane position `uv` in tiles.
float region_at(vec2 uv) {
	vec4 a = texture(noise_tex, vec2(0.83 * uv.x - 0.56 * uv.y, 0.56 * uv.x + 0.83 * uv.y) / 32.0);
	return a.g * 5.0 + a.r * 7.0;
}

// uv transform of region i. spread = largest full tilt range in radians:
// small for rock (strata stay level), TAU for ground.
mat2 region_xform(vec4 h, float spread) {
	float a = (h.z - 0.5) * spread;
	float c = cos(a);
	float s = sin(a);
	float f = h.w < 0.5 ? -1.0 : 1.0;
	return mat2(vec2(c * f, s * f), vec2(-s, c));
}

// Albedo (rgb) + height (a). dx, dy: screen derivatives of uv (explicit, so
// the jumps between regions do not break mipmapping). With want_n, `nr` gets
// the matching normal/roughness texel, its normal turned back to uv space.
vec4 tex_free(float layer, vec2 uv, vec2 dx, vec2 dy, float k, float spread, bool want_n, out vec4 nr) {
	float i = floor(k);
	float f = k - i;
	vec4 ha = region_hash(i);
	vec4 hb = region_hash(i + 1.0);
	mat2 ma = region_xform(ha, spread);
	mat2 mb = region_xform(hb, spread);
	vec4 ca = vec4(0.0);
	vec4 cb = vec4(0.0);
	float m = step(0.5, f);
	if (f < 0.75) ca = textureGrad(albedo_height, vec3(ma * uv + ha.xy, layer), ma * dx, ma * dy);
	if (f > 0.25) cb = textureGrad(albedo_height, vec3(mb * uv + hb.xy, layer), mb * dx, mb * dy);
	if (f > 0.25 && f < 0.75) m = smoothstep(0.4, 0.6, f + (cb.a - ca.a) * 0.15);
	nr = vec4(0.5, 0.5, 0.85, 0.0);
	if (want_n) {
		mat2 mm = m < 0.5 ? ma : mb;
		vec2 o = m < 0.5 ? ha.xy : hb.xy;
		nr = textureGrad(normal_rough, vec3(mm * uv + o, layer), mm * dx, mm * dy);
		// Slope along the photo's axes -> along uv (normal maps have Y up, uv Y down).
		vec2 g = vec2(nr.r - 0.5, 0.5 - nr.g) * mm;
		nr.rg = vec2(g.x, -g.y) + 0.5;
	}
	return mix(ca, cb, m);
}

// How far a cliff stands out here, in metres: uv = (along the face, up).
// Tall buttresses with gullies between them, a few long ledges that come and
// go, and a grain that runs mostly downhill. bend: how the whole face wanders.
float crag_height(vec2 uv, vec3 bend, float lod) {
	uv += (bend.xy - 0.5) * vec2(46.0, 30.0);
	float butt = textureLod(noise_tex, uv / vec2(118.0, 290.0) + 0.21, lod).r;
	vec4 c = textureLod(noise_tex, uv / vec2(64.0, 170.0) + 0.63, lod);
	float ledge = textureLod(noise_tex, uv / vec2(330.0, 86.0) + 0.4, lod).g;
	float h = (1.0 - abs(butt * 2.0 - 1.0)) * 9.0;
	h += smoothstep(0.36, 0.64, ledge) * 3.4 * smoothstep(0.35, 0.65, bend.z);
	// Fine grain by plain noise: a crack drawn along a noise's contour closes on
	// itself, and a hill full of those looks like marbled paper.
	h += c.g * 2.8 + c.b * 1.5 + (1.0 - abs(c.r * 2.0 - 1.0)) * 1.6;
	return h;
}

// The slope of that relief as a push on the normal, and its hollows (w).
// Holds up at a few hundred metres, where the photos' own relief is gone.
vec4 crags(vec3 p, vec3 wn, float dist) {
	float lod = max(log2(dist * 0.0068), 0.0);
	float e = 0.45 + dist * 0.004;
	vec2 w = wn.xz * wn.xz;
	w /= max(w.x + w.y, 1e-4);
	vec3 push = vec3(0.0);
	float deep = 0.0;
	vec3 bend = textureLod(noise_tex, (p.xz + p.y * vec2(0.6, -0.5)) / 307.0, 0.0).rgb;
	if (w.x > 0.05) {
		vec2 uv = vec2(p.z, p.y);
		float h = crag_height(uv, bend, lod);
		push += vec3(0.0, crag_height(uv + vec2(0.0, e), bend, lod) - h, crag_height(uv + vec2(e, 0.0), bend, lod) - h) * w.x / e;
		deep += h * w.x;
	}
	if (w.y > 0.05) {
		vec2 uv = vec2(p.x + 17.0, p.y);
		float h = crag_height(uv, bend, lod);
		push += vec3(crag_height(uv + vec2(e, 0.0), bend, lod) - h, crag_height(uv + vec2(0.0, e), bend, lod) - h, 0.0) * w.y / e;
		deep += h * w.y;
	}
	return vec4(push, clamp(deep / 16.0, 0.0, 1.0));
}

// Triplanar rock with image "up" kept vertical so strata lie flat. Only
// projections that matter are sampled. detail = 0 skips normal maps (far away).
// dpx, dpy = dFdx(p), dFdy(p).
Surf rock_tri(int layer, vec3 p, vec3 dpx, vec3 dpy, vec3 wn, float tile, vec2 offset, float detail, float nstrength) {
	vec3 w = abs(wn);
	w = w * w; w = w * w; w = w * w;   // ^8: crisp, so usually one projection
	w /= (w.x + w.y + w.z);
	float fl = float(layer);
	bool want_n = detail > 0.0;
	const float TILT = 0.45;
	Surf s;
	s.albedo = vec3(0.0); s.height = 0.0; s.rough = 0.0;
	vec3 n = vec3(0.0);
	vec4 t;
	if (w.x > 0.02) {
		float sx = wn.x < 0.0 ? -1.0 : 1.0;
		vec2 uv = (vec2(-p.z * sx, -p.y) + offset) / tile;
		vec4 a = tex_free(fl, uv, vec2(-dpx.z * sx, -dpx.y) / tile, vec2(-dpy.z * sx, -dpy.y) / tile,
			region_at(uv), TILT, want_n, t);
		s.albedo += a.rgb * w.x; s.height += a.a * w.x; s.rough += t.b * w.x;
		if (want_n) {
			vec3 tn = unpack_n(t, nstrength);
			n += (tn.x * vec3(0.0, 0.0, -sx) + tn.y * vec3(0, 1, 0) + wn * tn.z) * w.x;
		}
	}
	if (w.z > 0.02) {
		float sz = wn.z < 0.0 ? -1.0 : 1.0;
		vec2 uv = (vec2(p.x * sz, -p.y) + offset.yx) / tile;
		vec4 a = tex_free(fl, uv, vec2(dpx.x * sz, -dpx.y) / tile, vec2(dpy.x * sz, -dpy.y) / tile,
			region_at(uv + 5.3), TILT, want_n, t);
		s.albedo += a.rgb * w.z; s.height += a.a * w.z; s.rough += t.b * w.z;
		if (want_n) {
			vec3 tn = unpack_n(t, nstrength);
			n += (tn.x * vec3(sz, 0.0, 0.0) + tn.y * vec3(0, 1, 0) + wn * tn.z) * w.z;
		}
	}
	if (w.y > 0.02) {
		vec2 uv = (p.xz + offset) / tile;
		vec4 a = tex_free(fl, uv, dpx.xz / tile, dpy.xz / tile, region_at(uv + 11.9), TAU, want_n, t);
		s.albedo += a.rgb * w.y; s.height += a.a * w.y; s.rough += t.b * w.y;
		if (want_n) {
			vec3 tn = unpack_n(t, nstrength);
			n += (vec3(tn.x, 0.0, -tn.y) + wn * tn.z) * w.y;
		}
	}
	float tw = (w.x > 0.02 ? w.x : 0.0) + (w.z > 0.02 ? w.z : 0.0) + (w.y > 0.02 ? w.y : 0.0);
	s.albedo /= tw; s.height /= tw; s.rough /= tw;
	s.n = want_n ? normalize(mix(wn, normalize(n + wn * 1e-3), detail)) : wn;
	return s;
}
