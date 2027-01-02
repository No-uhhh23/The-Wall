// The body of town_surface.gdshader and town_surfaces.gdshader.
#include "res://art/shaders/include/style_noise.gdshaderinc"

#ifdef MANY
// Many looks in one draw (TownMats.many): what is a uniform below is a row of a table here, and the vertex says which row
// (COLOR.a). The vertex shader reads the row; it is flat over a triangle.
uniform sampler2D looks : filter_nearest, repeat_disable, hint_default_black;
varying flat vec4 v_m0;
varying flat vec4 v_m1;
varying flat vec4 v_m2;
varying flat vec4 v_m3;
varying flat vec4 v_m4;
varying flat vec4 v_m5;
varying flat vec4 v_m6;
varying flat vec4 v_m7;
#define base_color vec4(v_m0.rgb, 1.0)
#define lived_in ((int(v_m2.w) & 1) != 0)
#define gap_color vec4(v_m1.rgb, 1.0)
#define pattern int(v_m0.w)
#define tile_size v_m2.xy
#define gap_width v_m1.w
#define tint_variation v_m4.x
#define alt_color vec4(v_m3.rgb, 1.0)
#define alt_amount v_m3.w
#define bump_strength v_m4.y
#define grime v_m4.z
#define use_vertex_color false
#define hewn ((int(v_m2.w) & 2) != 0)
#define sheet v_m2.z
#define grand 0.0
#define ware ((int(v_m2.w) & 8) != 0)
#define scour 0.0
#define detail_strength v_m4.w
#define edge_wear v_m5.x
#define moss_amount v_m5.y
#define lichen_amount v_m5.z
#define streak_amount v_m5.w
#define patch_amount v_m6.x
#define silver_amount v_m6.y
#define slab ((int(v_m2.w) & 4) != 0)
#define crack_amount v_m6.z
#define metallic v_m7.x
#define roughness v_m7.y
#define reflectivity v_m7.z
#define paint_strength v_m6.w
#endif

// (a new one goes into the table above too, and into TownMats._table)
#ifndef MANY
group_uniforms surface;
uniform vec4 base_color : source_color = vec4(0.8, 0.78, 0.72, 1.0);
// Stands in a room: trodden, smoked and handled instead of rained on.
uniform bool lived_in = false;
// Colour of the joints: mortar, gaps between boards, shadow under tiles.
uniform vec4 gap_color : source_color = vec4(0.35, 0.31, 0.28, 1.0);
uniform int pattern = 0;
// Size of one unit of the pattern in metres (width, height).
uniform vec2 tile_size = vec2(0.6, 0.35);
// Joint width as a fraction of the smaller tile side.
uniform float gap_width : hint_range(0.0, 0.5) = 0.08;
// Per-stone / per-board colour variation.
uniform float tint_variation : hint_range(0.0, 0.6) = 0.14;
// A second colour some tiles drift towards (moss on stone, sun-bleach on wood).
uniform vec4 alt_color : source_color = vec4(0.55, 0.6, 0.35, 1.0);
uniform float alt_amount : hint_range(0.0, 1.0) = 0.0;
uniform float bump_strength : hint_range(0.0, 4.0) = 1.0;
// Darkening near the ground (splash, dirt) and soot near the top, in metres.
uniform float grime : hint_range(0.0, 1.0) = 0.12;
uniform bool use_vertex_color = false;
uniform bool hewn = false;
// How many tiles the carved sheet is wide and high.
uniform float sheet = 12.0;
// Castle walls, seen whole from afar: calmer from stone to stone, with stains
// that lie over many of them (damp and moss at the foot, soot and rain above).
uniform float grand : hint_range(0.0, 1.0) = 0.0;
// Small plain goods (bread, leather, fruit, sacking): a surface that has been
// handled. Close by only, and no texture is read.
uniform bool ware = false;
// Stone that a wind has blown on for ages: honeycombed and bleached on the side
// it comes from, crusted with lichen in the lee.
uniform float scour : hint_range(0.0, 1.0) = 0.0;
// Fine texture inside each stone / board / tile (chisel marks, wood fibre,
// plaster trowel strokes). Fades out with distance so far walls stay calm.
uniform float detail_strength : hint_range(0.0, 1.0) = 0.55;
// Lighter, chipped edges on stones, tiles and board ends.
uniform float edge_wear : hint_range(0.0, 1.0) = 0.5;
// Moss creeping out of joints, low on walls and on top of ledges.
uniform float moss_amount : hint_range(0.0, 1.0) = 0.0;
// Yellow-green lichen dots (roofs, old stone).
uniform float lichen_amount : hint_range(0.0, 1.0) = 0.0;
// Dark rain streaks running down vertical walls.
uniform float streak_amount : hint_range(0.0, 1.0) = 0.25;
// Plaster only: patches where the plaster fell off and the bricks show.
uniform float patch_amount : hint_range(0.0, 1.0) = 0.0;
// How grey the weather has turned the wood outdoors.
uniform float silver_amount : hint_range(0.0, 1.0) = 0.0;
// One worn slab (signs): no boards, no adze, bold grain, scuffs and grime.
uniform bool slab = false;
// Fine hairline cracks (plaster, flagstones, slate).
uniform float crack_amount : hint_range(0.0, 1.0) = 0.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 1.0;
uniform float reflectivity : hint_range(0.0, 1.0) = 0.0;
uniform float paint_strength : hint_range(0.0, 1.0) = 0.10;
#endif
group_uniforms surface;
uniform sampler2D stone_relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D stone_paint : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D face_relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D face_paint : filter_linear_mipmap, repeat_enable, hint_default_black;
group_uniforms weathering;
uniform vec3 gale = vec3(0.77, 0.0, -0.64);     // where it blows to, in the world
uniform vec4 moss_color : source_color = vec4(0.36, 0.46, 0.2, 1.0);
uniform vec4 lichen_color : source_color = vec4(0.78, 0.74, 0.42, 1.0);
uniform vec4 under_color : source_color = vec4(0.62, 0.36, 0.27, 1.0);
// How deep the joints of each pattern go, in metres.
float relief_depth() {
	if (pattern == 1) return hewn ? 0.034 + 0.050 * tile_size.y : 0.030 + 0.030 * tile_size.y;
	if (pattern == 3) return 0.030;
	if (pattern == 4) return 0.10 * tile_size.y;
	if (pattern == 7) return 0.012;
	if (pattern == 8) return 0.032 * tile_size.y;
	if (pattern == 9) return 0.018;
	return 0.0;
}

// Surface height with the grain of the material on it.
float grained(vec2 uv, vec3 p, float amount) {
	if (pattern == 1) {
		vec2 q = uv + p.y * 53.0;
		return p.x + amount * p.x * ((sn_noise(q * 7.0) - 0.5) * 0.30 + (sn_noise(q * 21.0) - 0.5) * 0.15);
	}
	return p.x + amount * (sn_noise(uv * 34.0 + p.y * 31.0) - 0.5) * 0.14;
}

// Nail heads near the ends of boards (planks pattern).
uniform float nail_amount : hint_range(0.0, 1.0) = 1.0;
// Planks drawn as rustic, hand-worked wood (off: the old even boards, for bark).
uniform bool rustic = true;
group_uniforms surface_extra;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
// Glass: the clock, 0 at noon .. 1 at the next noon (DayNight). Every window
// carries its own hours in COLOR (scripts/outpost/town/town_hours.gd).
uniform float glass_time = 0.0;
group_uniforms painterly;
uniform float paint_scale : hint_range(0.01, 20.0) = 0.5;
group_uniforms;

varying vec3 v_world_normal;
#define TOON_SHAPE normalize(mat3(VIEW_MATRIX) * v_world_normal)
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying float v_local_y;   // height above the mesh origin: a building on a terrace still has a damp, mossy foot

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Returns (height 0..1, tile id 0..1, extra 0..1).
// Hewn stones laid by hand: courses of uneven height, blocks of uneven width
// with rounded corners, every face leaning its own way. Cheap on purpose (no
// noise): relief() walks along it several times for each pixel.
float ms_joint(float c, float row) { return c + (h1(c * 1.37 + row * 9.31) - 0.5) * 0.62; }

vec3 pat_masonry(vec2 uv) {
	vec2 ts = tile_size;
	float v = uv.y / ts.y + 0.018 * sin(uv.x * 2.3 + uv.y) / ts.y * 0.5;
	float yy = v + 0.20 * sin(v * 2.1 + 1.3);
	float row = floor(yy);
	float fy = yy - row;
	float hy = ts.y / (1.0 + 0.42 * cos(v * 2.1 + 1.3));
	float x = uv.x / ts.x + h1(row + 3.1) * 7.0 + 0.012 * sin(uv.y * 17.0 + row * 2.0) / ts.x;
	float c = floor(x);
	float j0 = ms_joint(c, row);
	if (x < j0) { c -= 1.0; j0 = ms_joint(c, row); }
	float j1 = ms_joint(c + 1.0, row);
	if (x >= j1) { c += 1.0; j0 = j1; j1 = ms_joint(c + 1.0, row); }
	float w = j1 - j0;
	float fx = (x - j0) / w;
	float id = h1(c * 3.3 + row * 17.7);
	float g = gap_width * min(ts.x, ts.y);
	vec2 d2 = vec2(min(fx, 1.0 - fx) * w * ts.x, min(fy, 1.0 - fy) * hy);
	d2 += 0.004 * vec2(sin(uv.y * 31.0 + id * 40.0), sin(uv.x * 27.0 + id * 60.0)) + 0.003 * vec2(sin(uv.y * 71.0 + id * 9.0), sin(uv.x * 83.0 + id * 5.0));
	float r = 0.16 * min(ts.x, ts.y);
	float d = r - length(max(r - d2, 0.0)) + max(min(d2.x, d2.y) - r, 0.0);
	float bevel = 0.05 + 0.10 * ts.y;
	float e = clamp((d - g * 0.35) / bevel, 0.0, 1.0);
	float hgt = sqrt(e * (2.0 - e));                       // a rounded arris
	vec2 lean = vec2(fract(id * 7.7), fract(id * 13.3)) - 0.5;
	hgt *= 0.82 + 0.13 * fract(id * 3.9) + dot(vec2(fx, fy) - 0.5, lean) * 0.30;
	return vec3(clamp(hgt, 0.0, 1.0), id, fy);
}

vec3 pat_brick(vec2 uv) {
	vec2 ts = tile_size;
	float row = floor(uv.y / ts.y);
	float x = uv.x / ts.x + mod(row, 2.0) * 0.5;
	float col = floor(x);
	float fx = fract(x);
	float fy = fract(uv.y / ts.y);
	float d = min(min(fx, 1.0 - fx) * ts.x, min(fy, 1.0 - fy) * ts.y);
	float hgt = smoothstep(0.0, gap_width * ts.y, d);
	return vec3(hgt, h1(col * 3.3 + row * 17.7), 0.0);
}

// The old even boards: still used for bark strips (rustic off).
vec3 pat_planks(vec2 uv) {
	// Boards run along U; tile_size = (board length, board width).
	vec2 ts = tile_size;
	float row = floor(uv.y / ts.y);
	float x = uv.x / (ts.x * (0.7 + h1(row) * 0.6)) + h1(row + 1.3) * 5.0;
	float col = floor(x);
	float fx = fract(x);
	float fy = fract(uv.y / ts.y);
	float dy = min(fy, 1.0 - fy) * ts.y;
	float dx = min(fx, 1.0 - fx) * ts.x;
	float hgt = smoothstep(0.0, gap_width * ts.y, dy) * smoothstep(0.0, 0.012, dx);
	float id = h1(col * 5.1 + row * 11.9);
	// Grain: long streaks plus the odd knot.
	float grain = sn_noise(vec2(uv.x * 1.5 + id * 30.0, uv.y * 34.0 / ts.y * 0.22));
	vec2 kc = vec2(fract(id * 7.0), 0.5);
	float knot = 1.0 - smoothstep(0.0, 0.18, length((vec2(fx, fy) - kc) * vec2(ts.x * 3.0, ts.y * 6.0)));
	knot *= step(0.7, fract(id * 13.0));
	return vec3(hgt * (0.94 + 0.06 * grain), id, grain * 0.7 + knot * 0.6);
}

// Rustic wood: boards and timbers cut from real trees and forced to work.
// Uneven boards with wavy edges and odd widths, long lengths with ends cut off
// square, growth rings sliced by the saw (long lines, arches where the pith ran
// close), knots the grain bends around, drying checks, adze scallops on hewn
// timber, the odd hand-forged nail. Every board (and every object, see
// fragment) gets its own tree.
// solid: one hewn piece (posts and beams: TownMesh marks them with U + 6144).
// Returns (height, board id, shade, rust); m = (crack, knot, silver mask, nail).
float wood_edge(float r, float u) {
	return r + (h1(r * 3.7) - 0.5) * 0.45 + (sn_noise(vec2(u * 0.55, r * 7.1)) - 0.5) * 0.3;
}

vec4 pat_rustic(vec2 uv, float px, bool solid, out vec4 m) {
	vec2 ts = tile_size;
	float a = uv.x;
	float b = uv.y;
	float w = 0.35;
	float len = 9.0;
	float endd = 9.0;
	float id = 0.5;
	float hgt = 1.0;
	if (solid) {
		// one piece: its colour drifts slowly along the length, never jumps
		id = sn_noise(vec2(a * 0.06, 7.7));
	} else {
		float vq = uv.y / ts.y;
		float row = floor(vq);
		if (vq < wood_edge(row, uv.x)) {
			row -= 1.0;
		} else if (vq >= wood_edge(row + 1.0, uv.x)) {
			row += 1.0;
		}
		float lo = wood_edge(row, uv.x);
		float hi = wood_edge(row + 1.0, uv.x);
		float fy = clamp((vq - lo) / max(hi - lo, 1e-3), 0.0, 1.0);
		w = (hi - lo) * ts.y;
		b = (fy - 0.5) * w;
		// long boards, ends sawn a little off square
		len = ts.x * (1.1 + 1.5 * h1(row * 1.9 + 0.3));
		float x = (uv.x + b * (h1(row * 5.3) - 0.5) * 0.6) / len + h1(row + 1.3) * 5.0;
		float col = floor(x);
		float fx = fract(x);
		a = fx * len;
		id = h1(col * 5.1 + row * 11.9);
		endd = min(fx, 1.0 - fx) * len;
		float dy = min(fy, 1.0 - fy) * w;
		// gaps where the boards shrank, wider in places, tight in others
		float gw = gap_width * ts.y * (0.3 + 1.4 * sn_noise(vec2(uv.x * 1.3, row * 3.3)));
		// (thinner than a pixel, a gap spreads over that pixel and pales: no dotted lines)
		float g = max(gw, 0.0015);
		float ge = 0.006 + gw * 0.4;
		float gp = max(g, px * 1.1);
		float gq = max(ge, px * 1.1);
		hgt = (1.0 - g / gp * (1.0 - smoothstep(0.0, gp, dy))) * (1.0 - ge / gq * (1.0 - smoothstep(0.0, gq, endd)));
		// worn round arrises and a board that cupped as it dried
		hgt *= 0.84 + 0.16 * smoothstep(0.0, 0.025, min(dy, endd));
		float cup = abs(fy - 0.5) * 2.0;
		hgt *= 1.0 - (0.04 + 0.08 * h1(id * 31.0)) * cup * cup;
	}
	// (a timber's id drifts along it, so it must not feed the hashes)
	float seed = solid ? 13.0 : id * 61.0;
	// where the heart of the tree ran: depth under this face and offset across it
	float dep = 0.006 + 0.2 * h1(seed + 1.0) * h1(seed + 1.7) + 0.05 * sn_noise(vec2(a * 0.45 + seed, 1.3));
	float off = (h1(seed + 2.0) - 0.5) * w * 2.2 + (sn_noise(vec2(a * 0.3 + seed, 4.1)) - 0.5) * 0.06;
	// a timber's UVs know nothing of its middle: a heart every 45 cm across
	if (solid) off = round(b / 0.45) * 0.45 + (sn_noise(vec2(a * 0.3, 4.1)) - 0.5) * 0.08;
	// knots, stretched along the grain; the rings swirl round them
	float S = solid ? 1.1 : 0.75;
	float kc = floor(a / S);
	float kh = h1(kc * 3.1 + seed * 0.28 + 0.5);
	vec2 kp = vec2((kc + 0.2 + 0.6 * fract(kh * 7.3)) * S, (fract(kh * 13.7) - 0.5) * w * 0.8);
	float has = step(0.66, fract(kh * 5.9));
	float kr = (0.007 + 0.017 * fract(kh * 19.1)) * (solid ? 1.6 : 1.0);
	vec2 kd = vec2(a, b) - kp;
	float kdist = length(kd * vec2(0.5, 1.0));
	float swirl = has * kr * 2.5 * exp(-kdist * kdist / (kr * kr * 10.0));
	// growth rings
	float bb = b - off + (sn_noise(vec2(a * 1.4 + seed, b * 5.0)) - 0.5) * 0.014;
	float r = sqrt(bb * bb + dep * dep) + swirl;
	float ring_w = (0.004 + 0.005 * h1(seed + 5.0)) * (slab ? 2.4 : 1.0);
	// good years and bad years: rings bunch up and spread out, some darker
	float rp = r / ring_w + sn_noise(vec2(r * 22.0 + seed, 0.5)) * 3.5;
	float ring = fract(rp);
	float rfade = 1.0 - smoothstep(0.2, 0.55, fwidth(rp));
	float late = smoothstep(0.42, 0.8, ring) * (1.0 - smoothstep(0.84, 1.0, ring)) * (0.35 + 0.9 * h1(floor(rp) + seed));
	late = mix(0.3, late, rfade);
	// streaks along the grain and fine fibres
	float streak = sn_noise(vec2(a * 0.8 + seed, b * 38.0 + seed));
	float ffade = 1.0 - smoothstep(0.0015, 0.005, px);
	float fibre = mix(0.5, sn_noise(vec2(a * 7.0 + seed, b * 320.0)), ffade);
	// knot: dark core, a darker rim, sometimes fallen out
	float core = has * (1.0 - smoothstep(kr * 0.65, kr, kdist));
	float halo = has * (1.0 - smoothstep(kr, kr * 2.2, kdist)) * 0.45;
	float hole = core * step(0.8, fract(kh * 23.0)) * (1.0 - smoothstep(kr * 0.2, kr * 0.55, kdist));
	float knot = max(core, halo);
	// drying checks: along the grain, opening up from the board ends (and anywhere on a big timber)
	float cb = (fract(id * 29.0) - 0.5) * w * 0.6 + (sn_noise(vec2(a * 3.5, seed)) - 0.5) * 0.008;
	float run = solid ? smoothstep(0.45, 0.65, sn_noise(vec2(a * 0.3 + seed, 2.0)))
		: (1.0 - smoothstep(0.03, 0.06 + 0.5 * fract(id * 41.0), endd)) * step(0.35, fract(id * 43.0));
	if (solid) {
		// a check every hand-span or so across the face, wandering along it
		float shift = (sn_noise(vec2(a * 0.1 + 4.0, 9.0)) - 0.5) * 1.2;
		float cs = b / 0.23 + shift;
		cb = (floor(cs) + 0.5 - shift) * 0.23 + (sn_noise(vec2(a * 3.5, floor(cs))) - 0.5) * 0.008;
		run *= step(0.35, h1(floor(cs) + 3.0));
	}
	// a slab only splits here and there, never right along it (that reads as two boards)
	if (slab) run = smoothstep(0.52, 0.72, sn_noise(vec2(a * 1.3 + floor(b / 0.23) * 5.0, 2.0)));
	float cw = slab ? 0.001 + 0.0055 * run : solid ? 0.0015 + 0.005 * run : 0.0008 + 0.0028 * run;
	float cp = max(cw, px * 1.1);
	float crack = run * (1.0 - smoothstep(cp * 0.4, cp, abs(b - cb))) * cw / cp;
	crack = mix(crack * 0.5, crack, 1.0 - smoothstep(cw, cw * 3.0, px));
	// tool marks: adze scallops across a hewn timber, saw marks across a board
	float tool;
	if (solid) {
		float t = a / 0.11 + sn_noise(vec2(b * 7.0, a * 0.9)) * 1.6 + sn_noise(vec2(a * 0.35, b * 2.0)) * 3.0;
		float sc = fract(t);
		tool = (1.0 - (2.0 * sc - 1.0) * (2.0 * sc - 1.0)) - 0.5;
		// the adze bit in patches; elsewhere the axe left broad, flat facets
		tool *= 0.07 * smoothstep(0.35, 0.65, sn_noise(vec2(a * 0.5 + 9.0, b * 3.0 + 2.0))) * (slab ? 0.0 : 1.0);
		tool += (sn_noise(vec2(a * 0.6 + seed, b * 4.0)) - 0.5) * 0.12;
	} else {
		float t = (a + b * (0.25 + 0.3 * h1(seed + 9.0))) / 0.014 + sn_noise(vec2(a * 2.0, b * 30.0)) * 1.5;
		tool = (sin(t * 6.2832) * 0.5) * 0.025 * ffade + (sn_noise(vec2(a * 1.1 + seed, b * 18.0)) - 0.5) * 0.05;
	}
	// hand-forged nails near some board ends, a rust bleed under them
	float nail = 0.0;
	float rust = 0.0;
	if (!solid && fract(id * 53.0) > 0.3) {
		float ne = 0.035 + 0.03 * fract(id * 67.0);
		float bleeds = step(0.5, fract(id * 79.0));
		for (int k = 0; k < 2; k++) {
			float nb = (float(k) * 2.0 - 1.0) * w * (0.2 + 0.08 * fract(id * (73.0 + float(k) * 4.0))) + (fract(id * 71.0 + float(k)) - 0.5) * 0.02;
			vec2 d = vec2(endd - ne, b - nb);
			nail += 1.0 - smoothstep(0.0045, 0.0075, max(abs(d.x), abs(d.y)));
			rust += bleeds * (1.0 - smoothstep(0.002, 0.009, abs(d.x + sin(d.y * 90.0) * 0.002))) * smoothstep(0.004, 0.012, -d.y) * (1.0 - smoothstep(0.0, 0.09, -d.y));
		}
		nail = min(nail, 1.0) * nail_amount;
		rust = min(rust, 1.0) * nail_amount;
	}
	// grey where sun and rain got at it: patches, board ends, some whole boards
	float silver = smoothstep(0.35, 0.75, sn_fbm(vec2(a * 0.45 + seed, b * 7.0 + seed)) + (h1(seed + 11.0) - 0.5) * 0.7)
		+ (1.0 - smoothstep(0.0, 0.35, endd)) * 0.5;
	// dark mineral streaks and water lines that soaked along the grain
	float mineral = smoothstep(0.62, 0.86, sn_noise(vec2(a * 0.3 + seed * 2.0, b * 11.0 + seed)));
	// a hewn timber is read from afar by its broad streaks and the adze's facets
	if (solid) streak = mix(streak, sn_noise(vec2(a * 0.22 + 3.0, b * 9.0)), 0.6);
	if (slab) {
		// years of hands, rain and sun: grimy blotches, rubbed-pale scuffs, scratches
		float blot = sn_fbm(vec2(a, b) * 2.3 + seed);
		late = mix(late, late * 1.4, 0.5);
		streak *= 0.75 + 0.5 * smoothstep(0.35, 0.7, blot);
		streak = streak * (1.0 - 0.4 * smoothstep(0.5, 0.8, blot)) + 0.22 * smoothstep(0.62, 0.85, sn_fbm(vec2(a, b) * 3.1 + 7.0));
	}
	float shade = (1.0 + tool * (solid ? 1.7 : 0.8)) * (0.78 + 0.3 * streak) * (1.0 - late * 0.24) * (0.9 + 0.2 * fibre) * (1.0 - mineral * 0.22);
	shade *= 1.0 - (1.0 - smoothstep(0.0, 0.2, endd)) * 0.18;   // end grain soaks up dirt
	// weather wears the soft wood between the rings away: raised grain outdoors
	hgt = hgt * (0.9 + tool) - hole * 0.5 - crack * 0.35 + (late - 0.3) * (0.02 + 0.08 * silver_amount) * rfade;
	m = vec4(crack, knot, clamp(silver, 0.0, 1.0), nail);
	return vec4(hgt, id, shade, rust);
}

// Joints along a course of roof tiles: tiles were never all one width.
float sh_joint(float c, float row) { return c + (h1(c * 1.37 + row * 9.31) - 0.5) * 0.45; }

vec3 pat_shingles(vec2 uv) {
	// V runs up the roof slope. Rounded tile bottoms, each row overlapping the
	// one below. Hand-made: every tile its own width, hung a little high or
	// skewed on its peg, cupped across; a few cracked, slipped or gone.
	vec2 ts = tile_size;
	float vy = uv.y / ts.y + 0.05 * sin(uv.x * 0.9 + h1(floor(uv.y / ts.y)) * 6.0);
	float row = floor(vy);
	float fy = vy - row;
	float x = uv.x / ts.x + h1(row * 1.91) * 9.0;
	float c = floor(x);
	float j0 = sh_joint(c, row);
	if (x < j0) { c -= 1.0; j0 = sh_joint(c, row); }
	float j1 = sh_joint(c + 1.0, row);
	if (x >= j1) { c += 1.0; j0 = j1; j1 = sh_joint(c + 1.0, row); }
	float fx = (x - j0) / (j1 - j0);
	float id = h1(c * 2.7 + row * 13.1);
	// hung high, and skewed on its peg
	float lift = fract(id * 5.3) * 0.13 + (fx - 0.5) * (fract(id * 9.1) - 0.5) * 0.16;
	float curve = 0.28 * pow(abs(fx * 2.0 - 1.0), 2.0) + lift;
	float bottom = smoothstep(curve, curve + 0.1, fy);
	float side = smoothstep(0.0, gap_width * (0.7 + 0.6 * fract(id * 3.7)), min(fx, 1.0 - fx));
	// thicker toward the exposed lower edge, and cupped across
	float hgt = bottom * side * (0.62 + 0.3 * (1.0 - fy)) * (0.86 + 0.14 * sin(PI * fx));
	// a crack across one tile now and then
	float ck = step(0.93, fract(id * 17.3)) * (1.0 - smoothstep(0.0, 0.03, abs(fx - 0.3 - 0.4 * fract(id * 23.1) - (fy - 0.5) * 0.3)));
	hgt *= 1.0 - ck * 0.7;
	// chipped and slipped tiles, and a rare one gone (the batten shows)
	hgt *= 1.0 - step(0.965, id) * 0.4;
	hgt *= 1.0 - step(0.992, fract(id * 31.7)) * 0.85;
	return vec3(clamp(hgt, 0.0, 1.0), id, fy);
}

vec3 pat_slate(vec2 uv) {
	// Split stone: uneven widths, ragged bottom edges, every slate its own lean.
	vec2 ts = tile_size;
	float row = floor(uv.y / ts.y);
	float fy = fract(uv.y / ts.y);
	float x = uv.x / ts.x + h1(row * 2.33) * 7.0;
	float c = floor(x);
	float j0 = sh_joint(c, row);
	if (x < j0) { c -= 1.0; j0 = sh_joint(c, row); }
	float j1 = sh_joint(c + 1.0, row);
	if (x >= j1) { c += 1.0; j0 = j1; j1 = sh_joint(c + 1.0, row); }
	float fx = (x - j0) / (j1 - j0);
	float id = h1(c * 2.7 + row * 13.1);
	float ragged = 0.07 * sn_noise(vec2(uv.x * 14.0, row * 3.1)) + fract(id * 5.3) * 0.06 + (fx - 0.5) * (fract(id * 9.1) - 0.5) * 0.1;
	float hgt = smoothstep(ragged, ragged + 0.06, fy) * smoothstep(0.0, gap_width, min(fx, 1.0 - fx));
	// worn, delaminating faces: a step in the slate here and there
	float flake = step(0.6, sn_noise(uv * 6.0 + id * 41.0)) * 0.1;
	hgt *= 0.7 + 0.3 * (1.0 - fy) - flake;
	hgt *= 1.0 - step(0.97, id) * 0.35;
	return vec3(clamp(hgt, 0.0, 1.0), id, fy);
}

vec3 voronoi(vec2 p, float jitter) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = h2(i + g) * jitter + (1.0 - jitter) * 0.5;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < f1) { f2 = f1; f1 = d; id = i + g; }
			else if (d < f2) { f2 = d; }
		}
	}
	return vec3(sqrt(f1), sqrt(f2), h2(id).x);
}

vec3 pat_thatch(vec2 uv) {
	vec2 ts = tile_size;
	float row = floor(uv.y / ts.y);
	float fy = fract(uv.y / ts.y);
	float streak = sn_noise(vec2(uv.x * 22.0, uv.y * 1.5 + row * 3.0));
	float streak2 = sn_noise(vec2(uv.x * 61.0, uv.y * 3.0));
	float hgt = (0.45 + 0.55 * smoothstep(0.0, 0.5, fy)) * (0.75 + 0.25 * streak);
	return vec3(hgt, h1(row), streak * 0.6 + streak2 * 0.4);
}

vec3 pat_rings(vec2 uv) {
	// growth rings round the pith (UV 0), uneven like the years were, and a few
	// drying checks running out from it
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	r += (sn_noise(uv * 7.0) - 0.5) * 0.03 + (sn_noise(vec2(a * 1.6, 3.0)) - 0.5) * r * 0.12;
	float years = r * 42.0 + sn_noise(vec2(r * 31.0, 1.7)) * 1.6;
	float fine = 1.0 - smoothstep(0.18, 0.6, fwidth(years));
	float rings = mix(0.55, smoothstep(0.1, 0.75, fract(years)) * (1.0 - smoothstep(0.86, 1.0, fract(years))), fine);
	float ray = abs(fract(a * 0.95 + (sn_noise(uv * 11.0) - 0.5) * 0.12) - 0.5) * r;
	float split = (1.0 - smoothstep(0.0, 0.004 + fwidth(r), ray)) * step(0.55, sn_noise(vec2(floor(a * 0.95) * 5.1, 9.0))) * smoothstep(0.02, 0.08, r);
	return vec3(0.9 + 0.1 * rings - split * 0.5, 0.5, rings * (1.0 - 0.8 * split));
}

vec3 eval_pattern(vec2 uv) {
	if (pattern == 1) return pat_masonry(uv);
	if (pattern == 2) return pat_planks(uv);
	if (pattern == 3) return pat_shingles(uv);
	if (pattern == 5) return pat_thatch(uv);
	if (pattern == 6) return vec3(0.92 + 0.08 * sn_fbm(uv * 1.7), 0.5, sn_fbm(uv * 0.35));
	if (pattern == 7) return pat_brick(uv);
	if (pattern == 9) return pat_slate(uv);
	if (pattern == 10) return pat_rings(uv);
	if (pattern == 11) {
		// diamond lattice of lead cames
		vec2 q = vec2(uv.x / tile_size.x + uv.y / tile_size.y, uv.x / tile_size.x - uv.y / tile_size.y);
		vec2 f = abs(fract(q) - 0.5);
		float lead = 1.0 - smoothstep(0.42, 0.46, max(f.x, f.y));
		return vec3(lead, h1(dot(floor(q), vec2(7.0, 13.0))), 0.0);
	}
	return vec3(1.0, 0.5, 0.5);
}

// Nail heads near the ends of boards (planks only), 0..1.
float nails(vec2 uv) {
	vec2 ts = tile_size;
	float row = floor(uv.y / ts.y);
	float len = ts.x * (0.7 + h1(row) * 0.6);
	float x = uv.x / len + h1(row + 1.3) * 5.0;
	float fx = fract(x);
	float fy = fract(uv.y / ts.y);
	vec2 q = vec2(min(fx, 1.0 - fx) * len - 0.06, (fy - 0.5) * ts.y);
	q.y = abs(q.y) - ts.y * 0.22;
	return 1.0 - smoothstep(0.008, 0.016, length(q));
}

// Hairline cracks: they wander, fork and run out, only where the stone is weak.
float cracks(vec2 uv) {
	float weak = smoothstep(0.56, 0.70, sn_fbm(uv * 0.45 + 7.3));
	if (weak <= 0.0) return 0.0;
	// about one in every metre and a half, leaning its own way (never a net or a ring)
	float t = uv.x * 0.7 + uv.y * 0.18 + (sn_noise(uv * 1.3 + 3.0) - 0.5) * 0.45 + (sn_noise(uv * 7.0) - 0.5) * 0.07 + (sn_noise(uv * 23.0) - 0.5) * 0.018;
	float line = 1.0 - smoothstep(0.0, 0.0045, abs(fract(t) - 0.5));
	return line * weak * smoothstep(0.35, 0.6, sn_noise(uv * vec2(1.1, 2.3) + 50.0));
}

void vertex() {
#ifdef MANY
	int look = int(COLOR.a * 255.0 + 0.5);
	v_m0 = texelFetch(looks, ivec2(0, look), 0);
	v_m1 = texelFetch(looks, ivec2(1, look), 0);
	v_m2 = texelFetch(looks, ivec2(2, look), 0);
	v_m3 = texelFetch(looks, ivec2(3, look), 0);
	v_m4 = texelFetch(looks, ivec2(4, look), 0);
	v_m5 = texelFetch(looks, ivec2(5, look), 0);
	v_m6 = texelFetch(looks, ivec2(6, look), 0);
	v_m7 = texelFetch(looks, ivec2(7, look), 0);
#endif
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_local_y = VERTEX.y;
}

// How deep the wind has eaten in here, 0..1: rounded cells, in drifts.
float eaten(vec2 q, float drift) {
	q += (vec2(sn_noise(q * 1.7), sn_noise(q * 1.7 + 31.0)) - 0.5) * 0.7;
	vec3 v = voronoi(q * vec2(1.7, 2.6), 0.95);
	float big = h1(v.z * 37.0);
	return smoothstep(0.20 + 0.42 * big, 0.04, v.x) * smoothstep(0.25, 0.5, big) * drift;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 uv = UV;
	// wood: posts and beams are one hewn piece (TownMesh adds 6144 to U), and
	// every object is cut from its own trees
	bool solid_wood = false;
	vec4 wm = vec4(0.0);
	float rust = 0.0;
	if (pattern == 2) {
		if (uv.x > 4000.0) {
			solid_wood = true;
			uv.x -= 6144.0;
		}
		solid_wood = solid_wood || slab;
		vec2 cell = floor(NODE_POSITION_WORLD.xz * 0.5);
		uv += vec2(h1(dot(cell, vec2(1.7, 9.3))) * 97.0, solid_wood ? 0.0 : h1(dot(cell, vec2(5.1, 2.9))) * 23.0);
	}
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(10.0, 40.0, dist);
	// Metres of wall under one pixel: detail finer than that only flickers.
	float px = max(length(dFdx(UV)), length(dFdy(UV)));
	// Stones, bricks and tiles have real depth: walk the view ray down into
	// the joints, so near faces cover far ones and edges shift as you pass.
	float deep = relief_depth();
	vec3 tang = vec3(0.0);
	vec3 bita = vec3(0.0);
	bool paved = pattern == 4 || pattern == 8;
	bool carved = hewn && (pattern == 1 || paved);
	bool block = pattern == 12;
	bool drum = pattern == 1 && !hewn;   // column drums: a drawn joint, the carved face
	float bid = 0.0;
	if (block) {
		bid = floor(UV.x / 100.0);
		uv.x -= bid * 100.0;
	}
	vec2 sc = 1.0 / (tile_size * sheet);
	vec2 sdx = dFdx(UV) * sc;
	vec2 sdy = dFdy(UV) * sc;
	if (deep > 0.0 || block) {
		vec3 q1 = dFdx(VERTEX);
		vec3 q2 = dFdy(VERTEX);
		vec2 u1 = dFdx(UV);
		vec2 u2 = dFdy(UV);
		vec3 c1 = cross(q2, NORMAL);
		vec3 c2 = cross(NORMAL, q1);
		tang = c1 * u1.x + c2 * u2.x;
		bita = c1 * u1.y + c2 * u2.y;
		float inv = 1.0 / max(sqrt(max(dot(tang, tang), dot(bita, bita))), 1e-12);
		tang *= inv;
		bita *= inv;
		// (the sign of the screen basis: UVs may run either way round)
		float sgn = dot(q1, c1) < 0.0 ? -1.0 : 1.0;
		tang *= sgn;
		bita *= sgn;
		float walk = deep > 0.0 ? 1.0 - smoothstep(9.0, 16.0, dist) : 0.0;
		if (walk > 0.0 && carved) {
			// seen along the wall the walk would smear: it gets shorter there
			float facing = dot(VIEW, NORMAL);
			vec2 slope = -vec2(dot(VIEW, tang), dot(VIEW, bita)) / max(facing, 0.42) * deep * walk * smoothstep(0.04, 0.4, facing);
			float lod = max(log2(max(min(length(sdx), length(sdy)) * float(textureSize(stone_relief, 0).x), 1.0)), 0.0);
			float was = 0.0;
			float hit = 1.0;
			float steps = paved ? 6.0 : 10.0;
			for (float i = 1.0; i <= steps; i += 1.0) {
				float z = i / steps;
				float over = z - (1.0 - textureLod(stone_relief, (UV + slope * z) * sc, lod).b);
				if (over >= 0.0) {
					hit = z - over / max(over - was, 1e-4) / steps;
					break;
				}
				was = over;
			}
			uv = UV + slope * clamp(hit, 0.0, 1.0);
		} else if (walk > 0.0) {
			vec2 slope = -vec2(dot(VIEW, tang), dot(VIEW, bita)) / max(dot(VIEW, NORMAL), 0.28) * deep * walk;
			const int STEPS = 9;
			float z = 0.0;
			float was = 0.0;
			float hit = 1.0;
			for (int i = 1; i <= STEPS; i++) {
				z = float(i) / float(STEPS);
				float over = z - (1.0 - eval_pattern(UV + slope * z).x);
				if (over >= 0.0) {
					hit = z - over / max(over - was, 1e-4) / float(STEPS);
					break;
				}
				was = over;
			}
			uv = UV + slope * clamp(hit, 0.0, 1.0);
		}
	}
	vec4 cut = vec4(0.5, 0.5, 1.0, 1.0);    // carved: slope, height, openness
	vec4 mark = vec4(0.5, 0.5, 0.5, 0.0);   // stone's number, ridge or hollow, stain, joint
	vec2 fine_cut = vec2(0.0);
	vec3 p = vec3(1.0, 0.5, 0.5);
	if (carved || block) {
		float fs = 1.0 / (carved ? clamp(tile_size.y * 1.5, 0.5, 1.2) : tile_size.y);
		vec2 fuv = uv * fs;
		if (block) {
			// every block was cut by another hand: turned, shifted, mirrored
			float a = floor(h1(bid * 1.7) * 4.0) * 1.5708 + (h1(bid * 2.9) - 0.5) * 0.6;
			mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
			fuv = turn * fuv + vec2(h1(bid * 3.1), h1(bid * 5.3)) * 7.0;
			vec2 fdx = turn * dFdx(UV) * fs;
			vec2 fdy = turn * dFdy(UV) * fs;
			cut = textureGrad(face_relief, fuv, fdx, fdy);
			mark = textureGrad(face_paint, fuv, fdx, fdy);
			vec2 nt = vec2(cut.r, 1.0 - cut.g) * 2.0 - 1.0;
			nt = nt * turn;
			cut.r = nt.x * 0.5 + 0.5;
			cut.g = 0.5 - nt.y * 0.5;
			mark.r = h1(bid * 7.7);
			mark.a = 0.0;
			p = vec3(0.75, mark.r, 0.5);
		} else {
			cut = textureGrad(stone_relief, uv * sc, sdx, sdy);
			mark = textureGrad(stone_paint, uv * sc, sdx, sdy);
			// up close every stone shows the grain, dents and pores of the big sheet
			float touch = 1.0 - smoothstep(5.0, 14.0, dist);
			if (touch > 0.0) {
				vec4 fc = textureGrad(face_relief, fuv, dFdx(UV) * fs, dFdy(UV) * fs);
				float bare = touch * (1.0 - mark.a);
				fine_cut = (vec2(fc.r, 1.0 - fc.g) * 2.0 - 1.0) * 0.7 * bare;
				cut.a *= mix(1.0, fc.a, 0.6 * bare);
				mark.g += (textureGrad(face_paint, fuv, dFdx(UV) * fs, dFdy(UV) * fs).g - 0.5) * 0.6 * bare;
			}
			p = vec3((1.0 - mark.a) * (0.35 + 0.65 * cut.b), mark.r, 0.5);
		}
	} else if (pattern == 2 && rustic) {
		vec4 rw = pat_rustic(uv, px, solid_wood, wm);
		p = rw.xyz;
		rust = rw.w;
	} else {
		p = eval_pattern(uv);
		if (drum) {
			vec2 at = uv * 0.85 + vec2(h1(p.y * 3.1), h1(p.y * 5.3)) * 7.0;
			vec2 fdx = dFdx(UV) * 0.85;
			vec2 fdy = dFdy(UV) * 0.85;
			cut = textureGrad(face_relief, at, fdx, fdy);
			mark = textureGrad(face_paint, at, fdx, fdy);
			fine_cut = (vec2(cut.r, 1.0 - cut.g) * 2.0 - 1.0) * 0.5 * (1.0 - smoothstep(18.0, 50.0, dist));
		}
	}
	float pit = 0.0;
	float weather_side = 0.0;
	if (scour > 0.0) {
		weather_side = smoothstep(-0.15, 0.75, dot(v_world_normal, -gale)) * scour;
		if (carved && weather_side > 0.0 && dist < 70.0) {
			float drift = smoothstep(0.52, 0.70, sn_fbm(uv * vec2(0.16, 0.30) + 7.0)) * weather_side * (1.0 - smoothstep(45.0, 70.0, dist));
			if (drift > 0.0) {
				pit = eaten(uv, drift);
				fine_cut += vec2(eaten(uv + vec2(0.02, 0.0), drift) - pit, eaten(uv + vec2(0.0, 0.02), drift) - pit) * 7.0;
			}
		}
	}
	float hgt = p.x;
	float id = p.y;
	vec3 wn = v_world_normal;
	float up = smoothstep(0.55, 0.9, wn.y);           // top of a ledge / sill
	float vertical = 1.0 - smoothstep(0.3, 0.6, abs(wn.y));
	vec3 c = base_color.rgb;
	if (use_vertex_color) {
		c *= COLOR.rgb;
	}
	if (ware) {
		float hand = 1.0 - smoothstep(4.0, 9.0, dist);
		if (hand > 0.0) {
			float blot = sn_triplanar(v_world_pos * 13.0, v_world_normal);
			float pore = sn_triplanar(v_world_pos * 95.0, v_world_normal);
			float mote = smoothstep(0.62, 0.8, sn_triplanar(v_world_pos * 41.0 + 7.0, v_world_normal));
			c *= 1.0 + hand * ((blot - 0.5) * 0.62 + (pore - 0.5) * 0.3 - mote * 0.16 + v_world_normal.y * 0.1);
			c = mix(c, c * vec3(1.12, 0.96, 0.78), hand * smoothstep(0.45, 0.8, blot) * 0.6);
		}
	}
	// Per-tile tint: brightness and a warm/cool shift.
	float t = (id - 0.5) * 2.0 * tint_variation * (1.0 - grand * 0.6);
	c *= 1.0 + t;
	c = mix(c, c * vec3(1.05, 0.98, 0.9), clamp(t * 2.0, -1.0, 1.0));
	// (one hewn piece drifts to the other colour and back, a pile of them each takes its own)
	float other = solid_wood ? 1.0 - abs(fract(id * 3.65) * 2.0 - 1.0) : fract(id * 7.31);
	c = mix(c, alt_color.rgb, alt_amount * (1.0 - grand * 0.62) * smoothstep(0.55, 0.9, other) * (block ? 0.55 + 0.4 * mark.b : 0.5 + 0.5 * sn_noise(uv * 0.8)));

	if (pattern == 1 || pattern == 4) {
		// a wall of one quarry's stone, not of every colour in the box
		c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(1.06, 1.0, 0.91), 0.42);
	}
	// Fine detail inside each unit; also feeds the bump.
	float fine = 0.5;
	if (carved || block || drum) {
		// pale ridges, dark hollows, stains that soaked in
		fine = 0.5;
		c *= 1.0 + (mark.g - 0.5) * mix(0.35, 0.75, near) * (0.4 + detail_strength);
		c *= mix(0.84 + 0.32 * mark.b, 1.0, grand * 0.5);
		c = mix(c, c * vec3(1.12, 0.98, 0.80), smoothstep(0.52, 0.72, sn_noise(uv * 0.9 + id * 23.0) * 0.35 + mark.b * 0.75) * (block || drum ? 0.28 : 0.45));
		c = mix(c, c * vec3(0.92, 0.96, 1.0), smoothstep(0.55, 0.9, fract(id * 17.3)) * 0.6 * (1.0 - grand * 0.7));
		c *= mix(1.0, cut.a * 0.75 + 0.25, 0.85);
	} else if (pattern == 9) {
		// stone: chisel pits and grain, different on every stone
		fine = sn_fbm(uv * 7.0 + id * 53.0) * 0.7 + sn_noise(uv * 23.0 + id * 11.0) * 0.3;
	} else if (pattern == 2 && rustic) {
		fine = 0.5;
	} else if (pattern == 2 || pattern == 10) {
		// wood: fine fibres along the board
		fine = mix(0.5, sn_noise(vec2(uv.x * 2.5 + id * 40.0, uv.y * 90.0)), 1.0 - smoothstep(0.003, 0.009, px)) * 0.6
			+ mix(0.5, sn_noise(vec2(uv.x * 9.0, uv.y * 260.0)), 1.0 - smoothstep(0.001, 0.003, px)) * 0.4;
	} else if (pattern == 3) {
		fine = sn_noise(vec2(uv.x * 40.0 + id * 9.0, uv.y * 12.0));
	} else if (pattern == 6) {
		// trowel strokes in the plaster
		fine = sn_fbm(vec2(uv.x * 3.0 + uv.y * 1.2, uv.y * 5.5) + 3.0) * 0.6 + sn_noise(uv * 31.0) * 0.4;
	} else if (pattern == 7) {
		fine = mix(0.5, sn_noise(uv * 38.0 + id * 7.0) * 0.6 + sn_noise(uv * 90.0) * 0.4, 1.0 - smoothstep(0.005, 0.015, px));
	} else if (pattern == 5) {
		fine = p.z;
	}
	if (grand > 0.0) {
		float along = v_world_pos.x * 0.8 + v_world_pos.z * 0.6;
		float cloud = sn_fbm(vec2(along * 0.075, v_world_pos.y * 0.11));
		float patchy = sn_fbm(vec2(along * 0.21 + 13.0, v_world_pos.y * 0.26));
		c *= 1.0 + grand * (cloud - 0.5) * 0.55;
		c = mix(c, c * vec3(1.10, 0.98, 0.82), grand * smoothstep(0.5, 0.75, patchy) * 0.7);
		// the damp climbs from the ground, and moss with it
		float damp = 1.0 - smoothstep(0.5, 6.5, v_local_y + (patchy - 0.5) * 7.0);
		c = mix(c, mix(c * vec3(0.60, 0.62, 0.56), alt_color.rgb * 0.7, 0.35 * smoothstep(0.4, 0.7, cloud)), grand * damp * vertical * 0.8);
		// rain has carried soot down from the wall-heads
		float run = sn_noise(vec2(along * 0.9, v_world_pos.y * 0.06)) * smoothstep(0.42, 0.7, cloud + (patchy - 0.5) * 0.4);
		c *= 1.0 - grand * vertical * smoothstep(0.35, 0.7, run) * 0.38;
	}
	if (scour > 0.0) {
		float drifts = sn_fbm(vec2((v_world_pos.x + v_world_pos.z) * 0.11, v_world_pos.y * 0.16) + 5.0);
		c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(1.16, 1.12, 1.03), weather_side * smoothstep(0.35, 0.65, drifts) * 0.7);
		float lee = smoothstep(0.1, 0.8, dot(v_world_normal, gale)) * scour * vertical;
		float crust = smoothstep(0.47, 0.60, drifts + (sn_noise(uv * 3.1) - 0.5) * 0.30 + (sn_noise(uv * 13.0) - 0.5) * 0.16);
		c = mix(c, mix(vec3(0.50, 0.47, 0.30), vec3(0.62, 0.42, 0.22), smoothstep(0.4, 0.7, sn_noise(uv * 0.7 + 9.0))) * (0.75 + 0.4 * sn_noise(uv * 21.0)), crust * lee * 0.55);
		c *= 1.0 - pit * 0.34;
	}
	float fd = detail_strength * near;
	c *= 1.0 + (fine - 0.5) * 0.32 * fd;

	if (pattern == 2 && rustic) {
		// no two boards from the same tree: honey, red-brown, dull grey-brown
		float tone = solid_wood ? 1.0 - abs(fract(id * 1.85) * 2.0 - 1.0) : fract(id * 3.71);
		c = mix(c, c * vec3(1.05, 0.94, 0.84), smoothstep(0.62, 0.8, tone) * 0.7);
		c = mix(c, c * vec3(0.9, 0.92, 0.95), (1.0 - smoothstep(0.15, 0.3, tone)) * 0.7);
		c *= 0.86 + 0.28 * (solid_wood ? 1.0 - abs(fract(id * 4.56) * 2.0 - 1.0) : fract(id * 9.13));
		c *= p.z;
		// knots: dark, a little red
		c = mix(c, c * vec3(0.55, 0.43, 0.34), wm.y * near);
		// weathered silver-grey outdoors, more on tops and where the sun sits
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		vec3 grey = vec3(lum * 1.0, lum * 0.98, lum * 0.95) * 1.08 + 0.035;
		// old timber is brown, not orange, whatever light falls on it
		c = mix(vec3(lum * 1.05, lum, lum * 0.90), c, 0.62);
		if (lived_in) {
			// where people walk and lean it is scrubbed pale; the rest keeps its dirt
			float trod = sn_fbm(v_world_pos.xz * 0.55 + 17.0) + (sn_noise(uv * vec2(2.0, 19.0)) - 0.5) * 0.16;
			float flat_up = smoothstep(0.8, 0.98, wn.y);
			c = mix(c, mix(grey * 1.12, c * 1.2, 0.45), flat_up * smoothstep(0.42, 0.66, trod) * 0.75);
			c *= 1.0 - flat_up * smoothstep(0.52, 0.30, trod) * 0.15;
			// spilt ale, wax and lamp oil
			float spill = sn_fbm(v_world_pos.xz * 1.9 + 41.0);
			c *= 1.0 - flat_up * smoothstep(0.66, 0.90, spill + (sn_noise(v_world_pos.xz * 9.0) - 0.5) * 0.12) * 0.1 * near;
		}
		c = mix(c, grey, clamp(silver_amount * (wm.z * 0.85 + up * 0.4 + (slab ? 0.45 : 0.0)), 0.0, 1.0));
		c = mix(c, c * vec3(1.08, 1.06, 1.03) + 0.02, up * 0.25);
		if (slab) {
			// a sign that has hung out for years: rain has run down it in dark
			// streaks, hands and wind rubbed it pale, lichen sits in the damp spots
			float runs = smoothstep(0.45, 0.75, sn_noise(vec2(uv.x * 8.0, uv.y * 0.9 + 3.0))) * smoothstep(0.35, 0.6, sn_fbm(uv * 1.3 + 4.0));
			c *= 1.0 - 0.45 * runs;
			c = mix(c, c * 1.5 + 0.015, smoothstep(0.5, 0.72, sn_fbm(uv * vec2(1.6, 5.0) + 9.0)) * 0.6);
			float lichen = smoothstep(0.69, 0.76, sn_fbm(uv * 3.4 + 21.0) + (sn_noise(uv * 40.0) - 0.5) * 0.2);
			c = mix(c, vec3(0.25, 0.26, 0.2) * (0.6 + 0.7 * sn_noise(uv * 70.0)), lichen * 0.6);
		}
		// checks, rust bleeding from the nails, the nails
		c *= 1.0 - wm.x * 0.8;
		c = mix(c, vec3(0.36, 0.17, 0.08) * (0.7 + 0.3 * c.r), rust * vertical * 0.55 * near);
		c = mix(c, vec3(0.13, 0.12, 0.12), wm.w * 0.9 * near);
		hgt -= wm.w * 0.15;
	} else if (pattern == 2) {
		c *= 0.88 + 0.24 * p.z;  // grain and knots
		// sun-bleached tops of boards
		c = mix(c, c * vec3(1.12, 1.1, 1.06) + 0.03, up * 0.35);
		// nail heads
		float nl = nails(uv) * near * nail_amount;
		c = mix(c, vec3(0.16, 0.15, 0.16), nl * 0.85);
		hgt -= nl * 0.25;
	} else if (pattern == 5) {
		c *= 0.8 + 0.35 * p.z;
	} else if (pattern == 6) {
		// Plaster: big soft stains, a bit warmer where the wash wore thin.
		c = mix(c, c * vec3(0.9, 0.85, 0.78), smoothstep(0.55, 0.85, p.z) * 0.6);
		// Rising damp: a darker band at the foot with a pale salt tidemark above it.
		float damp_top = 0.45 + 0.35 * sn_fbm(vec2((v_world_pos.x + v_world_pos.z) * 0.9, 3.0));
		float damp = 1.0 - smoothstep(damp_top - 0.12, damp_top, v_local_y);
		float tide = smoothstep(damp_top - 0.05, damp_top, v_local_y) * (1.0 - smoothstep(damp_top, damp_top + 0.07, v_local_y));
		c = mix(c, c * vec3(0.74, 0.76, 0.64), damp * patch_amount);
		c = mix(c, c * 1.07 + 0.02, tide * patch_amount * 0.6);
		// Limewash coat over coat: soft cloudy layers, a little warmer or cooler.
		float wash = sn_fbm(uv * 0.55 + vec2(11.0, 4.0));
		c = mix(c, c * vec3(1.03, 1.0, 0.95), smoothstep(0.45, 0.7, wash) * 0.8);
		c = mix(c, c * vec3(0.96, 0.98, 1.02), (1.0 - smoothstep(0.3, 0.5, wash)) * 0.6);
		if (lived_in) {
			// lamp smoke gathers under the ceiling and in the corners, brushes left
			// broad strokes, hands and chair backs polished a band at hip height
			float height = v_local_y;
			float smoke = sn_fbm(vec2((v_world_pos.x + v_world_pos.z) * 0.8, v_world_pos.y * 0.7 + 3.0));
			c = mix(c, c * vec3(0.70, 0.60, 0.48), smoothstep(0.42, 0.78, smoke) * 0.55);
			float strokes = sn_noise(vec2(uv.x * 5.0 + uv.y * 3.5, uv.y * 26.0 - uv.x * 20.0));
			float strokes2 = sn_noise(vec2(uv.x * 7.0 - uv.y * 4.0, uv.y * 24.0 + uv.x * 23.0));
			c *= 0.93 + 0.13 * mix(strokes, strokes2, smoothstep(0.4, 0.6, sn_noise(uv * 1.7)));
			fine = mix(fine, strokes, 0.6);
			c = mix(c, c * vec3(0.84, 0.76, 0.64), (1.0 - smoothstep(0.0, 0.5, abs(height - 1.0))) * smoothstep(0.4, 0.7, sn_noise(uv * vec2(1.1, 3.0) + 9.0)) * 0.5);
			// thin places where the straw and clay under the wash look through
			float thin = sn_fbm(uv * 1.25 + 31.0) + (sn_noise(uv * 23.0) - 0.5) * 0.12;
			if (crack_amount <= 0.0) thin = 0.0;      // new plaster is whole
			float bare = smoothstep(0.765, 0.785, thin);
			vec3 cob = vec3(0.36, 0.265, 0.17) * (0.75 + 0.5 * sn_noise(uv * vec2(30.0, 34.0)));
			cob = mix(cob, vec3(0.56, 0.45, 0.26), smoothstep(0.72, 0.8, sn_noise(vec2(uv.x * 70.0 + uv.y * 30.0, uv.y * 14.0 - uv.x * 9.0))) * 0.8);
			c = mix(c, cob, bare * 0.85);
			c *= 1.0 - smoothstep(0.74, 0.765, thin) * (1.0 - bare) * 0.12;
			hgt -= bare * 0.35;
		}
		// Where the render has fallen away: a ragged hole, the broken edge of the
		// coat standing proud with its shadow, rubble stone and lime inside.
		// Mostly low on the wall, where knocks and damp do their work.
		if (patch_amount > 0.0) {
			float pm = sn_fbm(uv * 0.75 + vec2(3.7, 1.9)) + (sn_noise(uv * 5.0) - 0.5) * 0.10 + (sn_noise(uv * 17.0) - 0.5) * 0.04;
			float low_bias = (1.0 - smoothstep(0.2, 1.8, v_local_y)) * 0.12;
			float th = 0.885 - patch_amount * 0.16 - low_bias;
			if (pm > th - 0.05) {
				float inside = smoothstep(th, th + 0.006, pm);      // the top coat is gone
				float deep_in = smoothstep(th + 0.018, th + 0.026, pm + (sn_noise(uv * 11.0 + 7.0) - 0.5) * 0.02);      // and the coat under it
				float rim = smoothstep(th - 0.02, th, pm) - inside;
				// round field stones bedded deep in sandy lime, never a net of straight lines
				vec2 q = uv + (vec2(sn_noise(uv * 4.0 + 3.0), sn_noise(uv * 4.0 + 21.0)) - 0.5) * 0.16;
				vec3 rv = voronoi(q * vec2(4.2, 6.4), 0.8);
				float body = smoothstep(0.05, 0.42, (rv.y - rv.x) + (sn_noise(uv * 23.0) - 0.5) * 0.09);
				vec3 lime = c * vec3(0.72, 0.67, 0.58) * (0.8 + 0.4 * sn_noise(uv * 60.0));
				vec3 rub = mix(vec3(0.50, 0.47, 0.42), under_color.rgb, 0.3) * (0.72 + 0.5 * h1(rv.z * 91.0));
				rub *= 0.85 + 0.3 * sn_fbm(uv * 9.0 + rv.z * 13.0);
				rub *= mix(0.55, 1.05, body);      // turning away at their edges
				rub = mix(lime * 0.72, rub, smoothstep(0.02, 0.2, body));
				vec3 coat = c * vec3(0.80, 0.74, 0.65) * (0.86 + 0.28 * sn_noise(uv * 34.0));      // coarse first coat
				vec3 open = mix(coat, rub, deep_in);
				// what hangs over the hole throws its shadow down into it
				vec2 over = uv + vec2(0.012, 0.045);
				float pa = sn_fbm(over * 0.75 + vec2(3.7, 1.9)) + (sn_noise(over * 5.0) - 0.5) * 0.10 + (sn_noise(over * 17.0) - 0.5) * 0.04;
				open *= mix(0.5, 1.0, smoothstep(th - 0.004, th + 0.02, pa));
				c = mix(c, open, inside);
				c = mix(c, c * 1.07 + 0.025, rim * 0.7);   // the broken edge of the coat catches light
				hgt = mix(hgt, mix(0.42, 0.12 + 0.55 * body, deep_in), inside);
			}
		}
	} else if (pattern == 10) {
		c *= 0.85 + 0.2 * p.z;
	} else if (pattern == 11) {
		// Old crown glass: each diamond a slightly different tint and wobble,
		// a cool sky reflection on top and a soft streak of sunlight.
		vec3 vdir = normalize(-VERTEX);
		float fres = pow(1.0 - clamp(dot(vdir, NORMAL), 0.0, 1.0), 2.0);
		float wob = sn_noise(uv * 9.0 + id * 20.0);
		vec3 sky = mix(vec3(0.32, 0.4, 0.52), vec3(0.62, 0.68, 0.76), clamp(0.5 + (uv.y - floor(uv.y)) * 0.4 + wob * 0.2, 0.0, 1.0));
		c = mix(c * (0.85 + 0.3 * id), sky, 0.22 + fres * 0.35);
		float streak = smoothstep(0.88, 0.97, sin((uv.x + uv.y) * 6.0 + wob * 1.5) * 0.5 + 0.5);
		c += streak * 0.12;
	}
	// Chipped, paler edges just inside each joint.
	if (!carved && (pattern == 1 || pattern == 3 || pattern == 7 || pattern == 9)) {
		float edge = smoothstep(0.35, 0.6, hgt) * (1.0 - smoothstep(0.6, 0.85, hgt));
		float chip = step(0.55, sn_noise(uv * 18.0 + id * 31.0));
		c = mix(c, c * 1.18 + 0.03, edge * chip * edge_wear * near);
	}
	// Hairline cracks.
	if (crack_amount > 0.0) {
		float ck = cracks(uv) * crack_amount * near;
		c *= 1.0 - ck * 0.45;
		hgt -= ck * 0.2;
	}
	// Joints and gaps.
	float joint = 1.0 - smoothstep(0.0, 0.35, hgt);
	vec3 gap = gap_color.rgb;
	// Moss and grass grow in the joints, more on the ground and low on walls.
	float low = 1.0 - smoothstep(0.0, 1.6, v_local_y);
	if (moss_amount > 0.0) {
		float mn = sn_fbm(v_world_pos.xz * 0.35 + v_world_pos.y * 0.5 + uv * 0.7);
		float ground_pave = paved ? 1.0 : 0.0;
		float spread = clamp(moss_amount * (0.55 + low * 0.6 * (1.0 - ground_pave) + up * 0.5 * (1.0 - ground_pave)) + (mn - 0.5) * 0.9, 0.0, 1.0);
		vec3 moss = moss_color.rgb * (0.8 + 0.4 * sn_noise(uv * 14.0));
		gap = mix(gap, moss, smoothstep(0.25, 0.6, spread));
		// moss also climbs onto the stones near the joints and over ledges
		// (ground paving keeps its moss in the joints)
		float ledge = paved ? 0.0 : up;
		float creep = smoothstep(0.55, 0.95, spread) * (1.0 - smoothstep(0.2, 0.9, hgt) * (1.0 - ledge));
		if (block) {
			// on a cut stone it sits in tufts, first in the hollows, and leaves the crowns bare
			float tuft = sn_fbm(uv * 5.0 + id * 17.0) + (0.5 - mark.g) * 0.7 + (sn_noise(uv * 38.0) - 0.5) * 0.25;
			creep *= smoothstep(0.50, 0.62, tuft);
			moss *= 0.62 + 0.6 * sn_noise(uv * 61.0);
		}
		c = mix(c, moss, creep * 0.75);
		if (pattern == 3 || pattern == 9) {
			// cushions of moss sit on the lower lip of old tiles, thickest where the roof stays shady and wet
			float cush = sn_fbm(v_world_pos.xz * 0.45 + uv * 0.3 + 19.0) + (sn_noise(uv * 9.0) - 0.5) * 0.25;
			float lip = 1.0 - smoothstep(0.08, 0.45, p.z);
			float pad = smoothstep(0.83 - moss_amount * 0.2, 0.9 - moss_amount * 0.2, cush) * lip * step(0.3, hgt);
			c = mix(c, moss * (1.05 + 0.25 * sn_noise(uv * 31.0)), pad * 0.85);
			hgt += pad * 0.25;
		}
	}
	if (deep > 0.0) {
		// mortar is rough, set back, and gets little sky
		gap *= (0.72 + 0.56 * sn_noise(uv * 41.0)) * 0.85;
		if (!carved) c *= mix(0.62, 1.0, smoothstep(0.15, 0.75, hgt));
		else {
			// lime and sand, crumbled out here and there
			if (!paved) {
				// sandy lime smeared nearly flush: joints are a soft line, never ink
				gap = mix(gap, base_color.rgb * vec3(0.86, 0.79, 0.68), 0.6 + 0.35 * smoothstep(0.25, 0.6, mark.b + (mark.g - 0.5) * 0.5));
				gap *= cut.a * 0.3 + 0.82;
			} else {
				// swept full of sand and trodden earth: a soft line, not a ditch
				gap = mix(gap, base_color.rgb * vec3(0.74, 0.65, 0.52), lived_in ? 0.75 : 0.42);
				gap *= cut.a * 0.35 + 0.72;
			}
		}
	}
	c = mix(gap, c, smoothstep(0.0, 0.35, hgt));
	// Lichen spots on tiles and old stone.
	if (lichen_amount > 0.0) {
		// crusts with a ragged rim, thin in the middle where the old part died
		float lq = sn_fbm(uv * 2.6 + id * 3.0 + 5.0) + (sn_noise(uv * 19.0) - 0.5) * 0.22 + (sn_noise(uv * 53.0) - 0.5) * 0.12 * near;
		float lt = 0.80 - lichen_amount * 0.16;
		float crust = smoothstep(lt, lt + 0.03, lq) * (1.0 - 0.6 * smoothstep(lt + 0.08, lt + 0.2, lq));
		crust *= smoothstep(0.35, 0.7, sn_fbm(uv * 0.6 + 11.0));
		c = mix(c, mix(lichen_color.rgb, vec3(0.70, 0.71, 0.64), step(0.5, fract(id * 5.7))) * (0.8 + 0.4 * sn_noise(uv * 31.0)), crust * 0.6);
	}
	// Rain streaks down vertical walls (world space, so they line up across pieces).
	if (streak_amount > 0.0 && pattern != 0) {
		float sx = v_world_pos.x * 0.7 + v_world_pos.z * 0.7;
		float st = sn_noise(vec2(sx * 6.0, v_world_pos.y * 0.25)) * sn_noise(vec2(sx * 1.7 + 4.0, v_world_pos.y * 0.6));
		st = smoothstep(0.25, 0.6, st) * vertical;
		c *= 1.0 - st * streak_amount * 0.35;
	}
	// Grime: darker low on walls, in world space so it follows the ground.
	c *= 1.0 - grime * low * vertical * (0.6 + 0.4 * sn_noise(v_world_pos.xz * 1.3 + v_world_pos.y));
	// Painterly breakup, like toon_soft.
	float n = sn_triplanar(v_world_pos * paint_scale, v_world_normal);
	v_paint = n;
	float k = (n - 0.5) * 2.0 * paint_strength;
	c *= 1.0 + k;
	ALBEDO = clamp(c, 0.0, 1.0);

	// Bump from the pattern height (surface-gradient method, no tangents needed).
	hgt += (fine - 0.5) * 0.18 * fd;
	if ((carved || block) && bump_strength > 0.0) {
		float fade = 1.0 - smoothstep(26.0, 70.0, dist) * 0.8;
		vec3 nt = vec3(cut.r * 2.0 - 1.0, 1.0 - cut.g * 2.0, 0.0);
		nt.z = sqrt(max(1.0 - dot(nt.xy, nt.xy), 0.1));
		if (block) nt.xy *= 0.5;
		vec2 tilt = (nt.xy / nt.z + fine_cut) * min(bump_strength, 1.5) * fade;
		tilt *= min(1.0, 1.4 / max(length(tilt), 1e-4));
		NORMAL = normalize(NORMAL + tang * tilt.x + bita * tilt.y);
	} else if (deep > 0.0 && bump_strength > 0.0) {
		// Slope of the real relief, measured on the wall and not on the screen.
		float fade = 1.0 - smoothstep(18.0, 50.0, dist);
		float e = max(0.004, px * 0.75);
		float grain = drum ? 0.0 : detail_strength * (1.0 - smoothstep(0.008, 0.022, px));
		vec3 pu = eval_pattern(uv + vec2(e, 0.0));
		vec3 pv = eval_pattern(uv + vec2(0.0, e));
		pu.y = id;
		pv.y = id;
		float h0 = grained(uv, p, grain);
		vec2 g = vec2(grained(uv + vec2(e, 0.0), pu, grain) - h0, grained(uv + vec2(0.0, e), pv, grain) - h0) / e * deep * min(bump_strength, 1.5);
		g *= min(1.0, 1.1 / max(length(g), 1e-5));
		NORMAL = normalize(NORMAL - (tang * g.x + bita * g.y) * fade + tang * fine_cut.x + bita * fine_cut.y);
	} else if (bump_strength > 0.0 && (pattern != 0 || crack_amount > 0.0)) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float dhx = dFdx(hgt);
		float dhy = dFdy(hgt);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
		// Fade the bump out with distance so far walls do not shimmer.
		float fade = 1.0 - smoothstep(12.0, 45.0, dist);
		float s = bump_strength * 0.04 * fade;
		// A gap between two boards is thinner than a pixel from a few steps
		// off, and its slope then lights up as a row of dots: let the paint say it.
		if (pattern == 2) s *= 1.0 - 0.9 * smoothstep(0.0008, 0.0032, px);
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * s, det));
	}
	// In shade and by night the light comes from the open sky, above and away from the Wall: what faces there is
	// brighter than what looks down or at the rock. One even light from all round left statues and walls flat.
	AO = mix(0.42, 1.0, smoothstep(-0.55, 0.85, dot(NORMAL, (VIEW_MATRIX * vec4(-0.30, 0.74, 0.60, 0.0)).xyz)));
	AO_LIGHT_AFFECT = 0.0;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = reflectivity;
	float glow_mask = 1.0;
	if (pattern == 11) {
		// r = goes dark, g = lit again, b = how bright; white = all night
		float lit = max(1.0 - smoothstep(COLOR.r, COLOR.r + 0.001, glass_time), step(COLOR.g, glass_time));
		if (COLOR.r > 0.995) lit = 1.0;
		// a lamp somewhere in the room, not a sheet of light
		float room = 0.62 + 0.55 * sn_noise(v_world_pos.xz * 1.9 + v_world_pos.y * 1.3);
		glow_mask = smoothstep(0.3, 0.6, p.x) * (0.75 + 0.4 * id) * lit * room * mix(0.6, 1.0, COLOR.b);
	}
	EMISSION = emission_color.rgb * emission_energy * glow_mask;
}      // FIRST_PASS
}
