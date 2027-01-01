shader_type spatial;
// The Wall: ancient carved stone for the shaft gates (guardians, jambs,
// arches, friezes). Same soft toon light as the rest of the game, plus a
// procedural relief drawn from the mesh UVs (metres, see TownMesh):
//
//   style 0  ashlar: big chamfered blocks, the odd block carved with a motif
//   style 1  carved panels: framed panels, each holding one of three motifs
//   style 2  frieze: one long band (procession, serpent, waves...) per course
//   style 3  rock-cut: rough eroded stone, no joints (statues, rubble)
//   style 4  medallion: one motif centred on the UV origin (discs)
//
// Motifs: 0 spiral, 1 interlace, 2 vine and leaves, 3 glyph rows (incised,
// can glow), 4 sunburst, 5 scales, 6 crystal facets, 7 eye and rings,
// 8 procession of figures, 9 serpent, 10 antlers / branching, 11 waves.
//
// Age is part of the look: relief worn away in patches, chipped edges, faded
// pigment left in the recesses, moss and lichen in the grooves, a cover
// (snow, sand, ash) on everything facing up, rain streaks and hairline cracks.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

group_uniforms stone;
uniform vec4 base_color : source_color = vec4(0.62, 0.58, 0.52, 1.0);
uniform vec4 groove_color : source_color = vec4(0.27, 0.25, 0.25, 1.0);
// Old paint that survives in the recesses (ochre, lapis, cinnabar...).
uniform vec4 pigment_color : source_color = vec4(0.62, 0.3, 0.18, 1.0);
uniform float pigment_amount : hint_range(0.0, 1.0) = 0.3;
uniform float tint_variation : hint_range(0.0, 0.5) = 0.12;
group_uniforms carving;
uniform int style = 1;
uniform ivec3 motifs = ivec3(0, 1, 3);
uniform vec2 panel_size = vec2(1.1, 1.5);
uniform float border = 0.09;
// Share of carved panels left plain (dressed stone, no motif).
uniform float plain_panels : hint_range(0.0, 1.0) = 0.3;
uniform vec2 block_size = vec2(1.5, 0.75);
uniform float relief : hint_range(0.0, 4.0) = 1.0;
// Real depth of the carving in metres at relief 1. Close up it is drawn with
// parallax occlusion (the recess really sinks in and hides behind its rim).
// Deeper than about 0.14 the motifs start to swim as you walk past.
uniform float carve_depth = 0.11;
// A medallion's UVs run once across it: how many metres that is, so its grain, moss and cracks keep the size
// they have on every other stone.
uniform float medal_size = 1.0;
uniform float wear : hint_range(0.0, 1.0) = 0.45;
group_uniforms weathering;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.4;
uniform vec4 moss_color : source_color = vec4(0.33, 0.44, 0.2, 1.0);
uniform float lichen_amount : hint_range(0.0, 1.0) = 0.3;
uniform vec4 lichen_color : source_color = vec4(0.78, 0.74, 0.44, 1.0);
// Snow, sand or ash settled on top faces and in the upward grooves.
uniform float cover_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cover_color : source_color = vec4(0.92, 0.94, 1.0, 1.0);
uniform float streak_amount : hint_range(0.0, 1.0) = 0.4;
uniform float crack_amount : hint_range(0.0, 1.0) = 0.4;
group_uniforms glow;
// Inlay that glows in the incised glyphs (and in cracks when crack_glow > 0).
uniform vec4 glow_color : source_color = vec4(0.45, 0.78, 1.0, 1.0);
uniform float glow_energy : hint_range(0.0, 8.0) = 0.0;
uniform float glow_pulse : hint_range(0.0, 1.0) = 0.4;
uniform float crack_glow : hint_range(0.0, 8.0) = 0.0;
group_uniforms;
instance uniform float gate_seed = 0.0;
// 1 = a CarvedBlock mesh: the carving, chips and sag are pressed into the
// geometry itself (vertex()), so there is nothing left for parallax to fake.
instance uniform float sculpted = 0.0;

#define TOON_THIN   // rough rock in a wide soft band: no weave shows, and its own shade would only sharpen the grit
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_chip;


float h1(float n) { return fract(sin(n * 127.1 + gate_seed * 3.17) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + gate_seed * 1.37) * 43758.5453); }

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	float t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * t);
}

// Raised band of half-width w around distance d, with a soft rounded profile.
float band(float d, float w) {
	return 1.0 - smoothstep(w * 0.55, w, d);
}

// ------------------------------------------------------------ motifs
// p: panel-local, y in -0.5..0.5, x in -a/2..a/2. Returns relief 0..1
// (0 = deepest recess, 1 = the stone's face). out g = glow mask.

float m_spiral(vec2 p, float id) {
	float r = length(p);
	float ang = atan(p.y, p.x);
	float arms = 3.0;
	float s = sin(ang * arms - log(r + 0.03) * 7.0 + id * 6.0);
	float h = mix(0.45, 1.0, smoothstep(0.1, 0.55, s)) * (1.0 - smoothstep(0.38, 0.42, r));
	h = max(h, band(abs(r - 0.44), 0.035));
	h = max(h, (1.0 - smoothstep(0.05, 0.07, r)));
	return max(h, 0.45);
}

float m_interlace(vec2 p, float id) {
	float f = 2.0 * PI / 0.5;
	float y1 = 0.26 * sin(p.y * f + id * 3.0);
	float y2 = 0.26 * sin(p.y * f + id * 3.0 + PI);
	float d1 = abs(p.x - y1);
	float d2 = abs(p.x - y2);
	float b1 = band(d1, 0.075);
	float b2 = band(d2, 0.075);
	// Over/under: alternate which strand is on top at each crossing.
	float over = step(0.0, sin(p.y * f * 0.5 + id * 3.0));
	float edge1 = band(abs(d1 - 0.075), 0.012);
	float edge2 = band(abs(d2 - 0.075), 0.012);
	float top = mix(b1, b2, over);
	float bot = mix(b2, b1, over);
	float h = 0.45 + 0.4 * bot;
	h = mix(h, 1.0, top);
	h -= (mix(edge1, edge2, over)) * 0.25;
	return h;
}

float m_vine(vec2 p, float id) {
	float stem_x = 0.12 * sin(p.y * 9.0 + id * 5.0);
	float h = 0.45 + 0.5 * band(abs(p.x - stem_x), 0.03);
	float k = floor(p.y / 0.2 + 0.5);
	for (float j = -1.0; j <= 1.0; j += 1.0) {
		float kk = k + j;
		float side = mod(kk, 2.0) < 0.5 ? 1.0 : -1.0;
		float yk = kk * 0.2;
		float sx = 0.12 * sin(yk * 9.0 + id * 5.0);
		vec2 c = vec2(sx + side * 0.15, yk + 0.05);
		vec2 d = p - c;
		float ang = side * 0.6;
		d = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang))) * d;
		float e = length(d / vec2(0.15, 0.065));
		float leaf = 1.0 - smoothstep(0.85, 1.0, e);
		// midrib groove
		leaf -= band(abs(d.y), 0.008) * leaf * 0.35;
		h = max(h, 0.45 + 0.5 * leaf * (0.75 + 0.25 * (1.0 - e)));
	}
	return h;
}

// The ring round a great court: staves with two or three arms each, cut fine, so that they read as
// writing from a standing man's height. x: along the ring in runes, y: 0 inside .. 1 outside.
float m_staves(vec2 p, out float g) {
	float id = floor(p.x);
	vec2 f = vec2((fract(p.x) - 0.5) * 1.15, p.y - 0.5);
	float d = seg(f, vec2(0.0, -0.36), vec2(0.0, 0.36));
	for (int k = 0; k < 3; k++) {
		float r1 = h1(id * 7.31 + float(k) * 3.7);
		float r2 = h1(id * 3.17 + float(k) * 9.1);
		if (k == 2 && r1 > 0.5) continue;
		float side = r2 > 0.5 ? 0.24 : -0.24;
		float y = mix(-0.30, 0.30, floor(r1 * 4.99) / 4.0);
		d = min(d, seg(f, vec2(0.0, y), vec2(side, clamp(y + (h1(id + float(k) * 5.3) > 0.5 ? 0.2 : -0.2), -0.36, 0.36))));
	}
	if (h1(id * 13.9) > 0.8) d = min(d, abs(length(f - vec2(0.0, 0.02)) - 0.13));
	g = 1.0 - smoothstep(0.018, 0.042, d);
	return mix(0.62, 0.46, 1.0 - smoothstep(0.030, 0.060, d));
}

float m_glyphs(vec2 p, float id, out float g) {
	// 2 columns x 4 rows of glyphs, each a few strokes on a 3x3 lattice.
	vec2 cell = vec2(0.24, 0.22);
	vec2 q = p / cell;
	vec2 ci = floor(q);
	vec2 f = fract(q) - 0.5;
	float s = h2(ci + id * 17.0);
	float d = 10.0;
	vec2 pts[9];
	for (int i = 0; i < 9; i++) {
		pts[i] = vec2(float(i % 3) - 1.0, float(i / 3) - 1.0) * 0.32;
	}
	for (int k = 0; k < 4; k++) {
		float r1 = h1(s * 91.0 + float(k) * 7.3);
		float r2 = h1(s * 57.0 + float(k) * 3.1);
		int a = int(r1 * 8.99);
		int b = int(r2 * 8.99);
		if (a != b) {
			d = min(d, seg(f, pts[a], pts[b]));
		}
	}
	// a dot or ring on some glyphs
	if (h1(s * 13.0) > 0.6) {
		d = min(d, abs(length(f - vec2(0.0, 0.15)) - 0.1));
	}
	float groove = 1.0 - smoothstep(0.04, 0.075, d);
	g = groove;
	return 1.0 - groove * 0.75;
}

float m_sun(vec2 p, float id) {
	float r = length(p);
	float ang = atan(p.y, p.x);
	float rays = 16.0;
	float ra = abs(fract(ang / (2.0 * PI) * rays + id) - 0.5) * 2.0;
	float ray = (1.0 - smoothstep(0.35 * (1.0 - (r - 0.2) * 1.6), 0.45 * (1.0 - (r - 0.2) * 1.6), ra)) * step(0.22, r) * (1.0 - smoothstep(0.43, 0.46, r));
	float h = 0.45;
	h = max(h, 0.45 + 0.45 * ray);
	h = max(h, band(abs(r - 0.19), 0.03));
	h = max(h, 0.8 * (1.0 - smoothstep(0.13, 0.15, r)) + 0.2 * (1.0 - r * 5.0));
	// face in the disc: two eyes and a mouth line, incised
	vec2 e = vec2(abs(p.x) - 0.045, p.y - 0.03);
	h -= (1.0 - smoothstep(0.012, 0.022, length(e))) * 0.35;
	h -= band(abs(p.y + 0.05), 0.012) * step(abs(p.x), 0.05) * 0.3;
	return h;
}

float m_scales(vec2 p, float id) {
	vec2 s = vec2(0.16, 0.11);
	vec2 q = p / s;
	float row = floor(q.y);
	q.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(q) - vec2(0.5, 0.0);
	// each scale is a disc hanging from the row above
	float d = length(f * vec2(1.0, 1.35));
	float sc = 1.0 - smoothstep(0.5, 0.58, d);
	float bev = mix(0.55, 1.0, clamp(1.0 - d * 1.4, 0.0, 1.0));
	return mix(0.5, bev, sc);
}

float m_facets(vec2 p, float id) {
	// a field of cut diamond studs round one big table-cut crystal
	vec2 q = p / 0.2;
	q = vec2(q.x + q.y, q.y - q.x) * 0.7071;
	vec2 f = abs(fract(q) - 0.5);
	float h = 0.42 + 0.5 * clamp((0.46 - max(f.x, f.y)) * 2.6, 0.0, 1.0);
	vec2 c = abs(p) * vec2(2.4, 1.1);
	float cr = max(c.x + c.y * 0.35, c.y);
	float gem = 0.5 + 0.5 * clamp((0.44 - cr) * 4.5, 0.0, 1.0);
	// a deep cut frees the crystal from the studs round it
	float clear = smoothstep(0.43, 0.45, cr) * (1.0 - smoothstep(0.49, 0.51, cr));
	return mix(mix(h, gem, 1.0 - step(0.44, cr)), 0.3, clear);
}

float m_eye(vec2 p, float id, out float g) {
	float r = length(p);
	float h = 0.45;
	for (float k = 0.0; k < 3.0; k += 1.0) {
		h = max(h, band(abs(r - (0.28 + k * 0.07)), 0.022) * 0.95);
	}
	// almond
	float a1 = length(p - vec2(0.0, 0.16));
	float a2 = length(p + vec2(0.0, 0.16));
	float almond = step(a1, 0.27) * step(a2, 0.27);
	h = max(h, almond * 0.8);
	float iris = 1.0 - smoothstep(0.065, 0.08, r);
	h = mix(h, 0.35, iris);
	g = iris;
	return h;
}

float m_procession(vec2 p, float id) {
	// figures walking right, each with a staff; spacing 0.42
	float sp = 0.42;
	float k = floor(p.x / sp + 0.5);
	vec2 f = vec2(p.x - k * sp, p.y);
	float var = h1(k * 7.7 + id * 3.0);
	float d = 10.0;
	d = min(d, length(f - vec2(0.0, 0.26)) - 0.055);                  // head
	d = min(d, seg(f, vec2(0.0, 0.2), vec2(0.0, -0.05)) - 0.05);       // body
	// robe flare
	d = min(d, max(abs(f.x) - (0.05 + ( -0.05 - f.y) * 0.5), abs(f.y + 0.17) - 0.12));
	d = min(d, seg(f, vec2(0.0, 0.14), vec2(0.1, 0.06 + var * 0.12)) - 0.022);   // arm
	d = min(d, seg(f, vec2(0.12, -0.3), vec2(0.12, 0.34)) - 0.012);    // staff
	if (var > 0.6) {
		d = min(d, length(f - vec2(0.12, 0.36)) - 0.035);             // orb / lantern
	}
	float fig = 1.0 - smoothstep(0.0, 0.012, d);
	float ground = band(abs(p.y + 0.31), 0.02);
	return max(0.45 + 0.5 * fig, 0.45 + 0.4 * ground);
}

float m_serpent(vec2 p, float id) {
	float y = 0.18 * sin(p.x * 7.0 + id * 4.0);
	float d = abs(p.y - y);
	float w = 0.08 + 0.02 * sin(p.x * 3.0);
	float body = 1.0 - smoothstep(w * 0.8, w, d);
	float stripes = 0.85 + 0.15 * sin(p.x * 60.0);
	float edge = band(abs(d - w * 0.8), 0.01);
	return max(0.45, 0.45 + 0.5 * body * stripes - edge * 0.2);
}

float m_antlers(vec2 p, float id) {
	// a branching tree / antler rack growing up from the bottom
	float d = 10.0;
	vec2 a = vec2(0.0, -0.5);
	vec2 b = vec2(0.0, -0.1);
	d = min(d, seg(p, a, b) - 0.03);
	for (float s = -1.0; s <= 1.0; s += 2.0) {
		vec2 c = vec2(s * 0.2, 0.15);
		d = min(d, seg(p, b, c) - 0.025);
		d = min(d, seg(p, c, vec2(s * 0.3, 0.42)) - 0.018);
		d = min(d, seg(p, c, vec2(s * 0.08, 0.4)) - 0.016);
		vec2 m = mix(b, c, 0.5);
		d = min(d, seg(p, m, m + vec2(s * 0.2, -0.02)) - 0.014);
	}
	float br = 1.0 - smoothstep(0.0, 0.012, d);
	return 0.45 + 0.5 * br;
}

float m_waves(vec2 p, float id) {
	float y = p.y * 5.0 + 0.35 * sin(p.x * 9.0 + id * 3.0);
	float f = fract(y);
	float crest = smoothstep(0.0, 0.7, f) * (1.0 - smoothstep(0.85, 1.0, f));
	// curl at the crest
	return 0.5 + 0.45 * crest;
}

float motif(int m, vec2 p, float id, out float g) {
	g = 0.0;
	if (m == 0) return m_spiral(p, id);
	if (m == 1) return m_interlace(p, id);
	if (m == 2) return m_vine(p, id);
	if (m == 3) return m_glyphs(p, id, g);
	if (m == 4) return m_sun(p, id);
	if (m == 5) return m_scales(p, id);
	if (m == 6) return m_facets(p, id);
	if (m == 7) return m_eye(p, id, g);
	if (m == 8) return m_procession(p, id);
	if (m == 9) return m_serpent(p, id);
	if (m == 10) return m_antlers(p, id);
	return m_waves(p, id);
}

int pick(float r) {
	if (r < 0.42) return motifs.x;
	if (r < 0.78) return motifs.y;
	return motifs.z;
}

// ------------------------------------------------------------ layouts
// Returns (height, id, glow).

vec3 carve(vec2 uv) {
	float g = 0.0;
	if (style == 3) {
		float n = sn_fbm(uv * 1.3 + gate_seed) * 0.6 + sn_fbm(uv * 4.1) * 0.4;
		return vec3(0.55 + 0.45 * n, h2(floor(uv * 0.5)), 0.0);
	}
	if (style == 4) {
		// medallion: one motif centred on the UV origin, raised rim
		vec2 p = uv / panel_size.y;
		float r = length(p);
		float h;
		if (medal_size > 3.0) {      // the great one in the court: the sign within a ring of runes that still glow
			h = motif(motifs.x, p * 1.5, 0.37, g);
			float turn = atan(p.y, p.x) / (2.0 * PI) + 0.5;      // the field behind it: a mosaic laid in rings
			float ring = floor(r / 0.042);
			float many = 7.0 + ring * 6.0;
			float k = fract(turn * many + ring * 0.37);
			vec2 gap = vec2(min(k, 1.0 - k) * 2.0 * PI * max(r, 0.02) / many, (0.5 - abs(fract(r / 0.042) - 0.5)) * 0.042);
			float tile = h2(vec2(floor(turn * many + ring * 0.37), ring));
			float lost = step(0.93, tile);
			if (h < 0.6 && r < 0.325) {
				h = 0.34 + (0.26 + 0.12 * tile) * smoothstep(0.001, 0.0055, min(gap.x, gap.y)) * (1.0 - lost);
				return vec3(h, tile, 0.0);
			}
			h = mix(h, 0.62, smoothstep(0.325, 0.33, r));
			h = max(h, band(abs(r - 0.335), 0.012));
			if (r > 0.35) {
				h = m_staves(vec2((atan(p.y, p.x) / (2.0 * PI) + 0.5) * 28.0, clamp((r - 0.355) / 0.085, 0.0, 1.0)), g);
			}
		} else {
			h = motif(motifs.x, p * 1.12, 0.37, g);
		}
		float rim = band(abs(r - 0.47), 0.03);
		h = max(h * (1.0 - smoothstep(0.44, 0.45, r)), rim);
		h = mix(h, 0.95, smoothstep(0.49, 0.5, r));
		return vec3(h, 0.5, g);
	}
	if (style == 0) {
		vec2 bs = block_size;
		float row = floor(uv.y / bs.y);
		float x = uv.x / bs.x + h1(row + 2.0) * 3.0 * (1.0 - sculpted);
		float col = floor(x);
		vec2 f = vec2(fract(x), fract(uv.y / bs.y));
		float id = h2(vec2(col, row));
		vec2 dd = min(f, 1.0 - f) * bs;
		float d = min(dd.x, dd.y);
		float jw = 0.025 + 0.02 * sn_noise(uv * 3.0);
		float h = smoothstep(0.0, jw, d) * (0.82 + 0.18 * smoothstep(0.0, 0.12, d));
		// one block in five carries a carved motif
		if (id > 0.88 && d > 0.06) {
			vec2 p = (f - 0.5) * bs / bs.y;
			float inner = smoothstep(0.06, 0.09, d);
			float m = motif(pick(fract(id * 13.0)), p * 1.15, id, g);
			h = mix(h, h * m, inner);
			g *= inner;
		}
		return vec3(h, id, g);
	}
	vec2 ps = panel_size;
	if (style == 2) {
		// frieze: long panels, motif runs along x
		float row = floor(uv.y / ps.y);
		float len = ps.x * 3.0;
		float x = uv.x / len + h1(row) * 2.0 * (1.0 - sculpted);
		float col = floor(x);
		vec2 f = vec2(fract(x), fract(uv.y / ps.y));
		float id = h2(vec2(col, row) + 31.0);
		vec2 dd = min(f, 1.0 - f) * vec2(len, ps.y);
		float bd = dd.y;
		vec2 p = vec2((f.x - 0.5) * len / ps.y, f.y - 0.5);
		int m = (fract(id * 7.0) < 0.6) ? motifs.y : motifs.z;
		if (m == 3 || m == 0 || m == 4 || m == 7 || m == 10 || m == 6) m = 8;
		float h = motif(m, p * 1.08, id, g);
		float frame = smoothstep(border * 0.6, border, bd);
		float rim = band(abs(bd - border * 0.3), border * 0.25);
		h = mix(max(0.92, rim), h, frame);
		h *= smoothstep(0.0, 0.015, min(dd.x, dd.y)) * 0.15 + 0.85;
		return vec3(h, id, g * frame);
	}
	// carved panels
	float row = floor(uv.y / ps.y);
	float x = uv.x / ps.x + mod(row, 2.0) * 0.5 * (1.0 - sculpted);
	float col = floor(x);
	vec2 f = vec2(fract(x), fract(uv.y / ps.y));
	float id = h2(vec2(col, row));
	vec2 dd = min(f, 1.0 - f) * ps;
	float d = min(dd.x, dd.y);
	vec2 p = (f - 0.5) * ps / ps.y;
	float m = motif(pick(fract(id * 11.0)), p * 1.12, id, g);
	// some panels were left plain, or have been worn blank
	float blank = step(1.0 - plain_panels, fract(id * 5.31));
	m = mix(m, 0.86 + 0.08 * sn_fbm(uv * 2.0), blank);
	g *= 1.0 - blank;
	float frame = smoothstep(border * 0.7, border, d);
	// raised moulding around each panel with a fine incised line
	float mould = 0.94 - band(abs(d - border * 0.45), border * 0.12) * 0.3;
	float joint = smoothstep(0.0, 0.018, d);
	float h = mix(mould, m, frame) * (0.78 + 0.22 * joint);
	return vec3(h, id, g * frame);
}

// Worn-away relief: the carving fades into plain weathered stone in patches.
// x: how far it is worn, y: the height it is worn to.
vec2 erosion(vec2 uv) {
	if (style == 4) uv *= medal_size;
	float e = smoothstep(0.35, 0.85, sn_fbm(uv * 0.45 + gate_seed * 7.0) + (wear - 0.5) * 0.8);
	return vec2(e * wear, 0.7 + 0.25 * sn_fbm(uv * 3.0));
}

vec3 aged(vec2 uv, vec2 er) {
	vec3 c = carve(uv);
	c.x = mix(c.x, max(c.x, er.y), er.x);
	c.z *= 1.0 - er.x * 0.8;
	return c;
}

float cracks(vec2 uv) {
	float n = sn_fbm(uv * 1.4 + 9.0);
	float c = 1.0 - smoothstep(0.0, 0.012, abs(n - 0.5));
	c *= smoothstep(0.45, 0.65, sn_fbm(uv * 0.5 + 21.0 + gate_seed));
	return c;
}

float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = mod(i.xy + i.z * 17.0, 256.0);
	vec2 b = mod(i.xy + (i.z + 1.0) * 17.0, 256.0);
	float lo = mix(mix(sn_hash(a), sn_hash(a + vec2(1.0, 0.0)), f.x), mix(sn_hash(a + vec2(0.0, 1.0)), sn_hash(a + vec2(1.0, 1.0)), f.x), f.y);
	float hi = mix(mix(sn_hash(b), sn_hash(b + vec2(1.0, 0.0)), f.x), mix(sn_hash(b + vec2(0.0, 1.0)), sn_hash(b + vec2(1.0, 1.0)), f.x), f.y);
	return mix(lo, hi, f.z);
}

// How far the weather has taken the block back here, in metres. edge: metres
// to the nearest arris. Depends only on the place, so faces meet without a gap.
float worn_back(vec3 p, float edge) {
	vec3 q = p + vec3(gate_seed * 3.1, gate_seed * 1.7, 40.0);
	float big = smoothstep(0.56, 0.80, n3(q * 1.5)) * exp(-edge * 7.0) * 0.17;
	float small = smoothstep(0.35, 0.9, n3(q * 5.5)) * exp(-edge * 13.0) * 0.05;
	return big + small + (n3(q * 0.8) - 0.5) * 0.06;
}

void vertex() {
	v_chip = 0.0;
	if (sculpted > 0.5) {
		float edge = UV2.x;
		vec3 t1 = normalize(abs(NORMAL.y) < 0.9 ? cross(vec3(0.0, 1.0, 0.0), NORMAL) : cross(vec3(1.0, 0.0, 0.0), NORMAL));
		vec3 t2 = cross(NORMAL, t1);
		float w0 = worn_back(VERTEX, edge);
		float w1 = worn_back(VERTEX + t1 * 0.05, edge);
		float w2 = worn_back(VERTEX + t2 * 0.05, edge);
		float cut = (1.0 - aged(UV, erosion(UV)).x) * carve_depth * relief * smoothstep(0.02, 0.10, edge);
		v_chip = smoothstep(0.03, 0.10, w0) * exp(-edge * 6.0);
		vec3 nrm = NORMAL;
		VERTEX -= nrm * (w0 + cut);
		NORMAL = normalize(nrm + (t1 * (w1 - w0) + t2 * (w2 - w0)) / 0.05);
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Tangent frame from screen derivatives (UVs are metres on every face).
void uv_frame(vec3 vtx, vec3 nrm, vec2 uv, out vec3 T, out vec3 B) {
	vec3 dpdx = dFdx(vtx);
	vec3 dpdy = dFdy(vtx);
	vec2 duvdx = dFdx(uv);
	vec2 duvdy = dFdy(uv);
	vec3 dp2perp = cross(dpdy, nrm);
	vec3 dp1perp = cross(nrm, dpdx);
	T = dp2perp * duvdx.x + dp1perp * duvdy.x;
	B = dp2perp * duvdx.y + dp1perp * duvdy.y;
	float invmax = inversesqrt(max(dot(T, T), dot(B, B)) + 1e-12);
	T *= invmax;
	B *= invmax;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 uv = UV;
	if (style == 3) {
		// rough stone has no carving to follow: flat projections of the place
		// itself, so nothing stretches over a curve
		vec3 w = abs(v_world_normal) + (sn_noise(v_world_pos.xz * 2.0 + v_world_pos.y * 2.0) - 0.5) * 0.3;
		uv = w.y > max(w.x, w.z) ? v_world_pos.xz : (w.x > w.z ? v_world_pos.zy : v_world_pos.xy);
	}
	float dist = length(VERTEX);
	// metres of carving under one pixel: the finest cuts melt away before
	// they can shimmer
	vec2 fw = style == 3 ? vec2(length(fwidth(v_world_pos)) * 0.6) : fwidth(UV);
	float px = max(fw.x, fw.y);
	float metre = style == 4 ? 1.0 / medal_size : 1.0;      // a metre, in this stone's UVs
	vec3 T;
	vec3 B;
	uv_frame(VERTEX, NORMAL, UV, T, B);
	// Parallax occlusion: march the carving's height field along the view ray
	// so recesses sink in, rims hide what is behind them and the motif shifts
	// with the camera like real cut stone. Only close up (it costs a few taps).
	// (a medallion's UVs run once across it, about 4 m, so its depth shrinks)
	float depth_m = carve_depth * relief * (style == 4 ? (medal_size > 3.0 ? 0.12 : 0.3) : 1.0);
	vec3 v = normalize(-VERTEX);
	vec3 vt = vec3(dot(v, T), dot(v, B), dot(v, NORMAL));
	// flattens out at grazing angles, where the layers would show as stripes
	float pom = (1.0 - smoothstep(9.0, 16.0, dist)) * step(0.001, relief) * smoothstep(0.08, 0.4, vt.z);
	if (pom > 0.0 && style != 3 && sculpted < 0.5) {
		float n_layers = mix(20.0, 8.0, clamp(vt.z, 0.0, 1.0));
		vec2 shift = vt.xy / max(vt.z, 0.3) * depth_m * pom;
		float step_d = 1.0 / n_layers;
		vec2 duv = shift * step_d;
		float layer = 0.0;
		vec2 cuv = uv;
		float depth_here = 1.0 - carve(cuv).x;
		float prev_layer = 0.0;
		float prev_depth = depth_here;
		for (int i = 0; i < 20; i++) {
			if (float(i) >= n_layers || layer >= depth_here) break;
			prev_layer = layer;
			prev_depth = depth_here;
			cuv -= duv;
			layer += step_d;
			depth_here = 1.0 - carve(cuv).x;
		}
		// refine between the last two layers
		float a = depth_here - layer;
		float b = prev_depth - prev_layer;
		float w = a / min(a - b, -1e-4);
		uv = mix(cuv, cuv + duv, clamp(w, 0.0, 1.0));
	}
	vec2 er = erosion(uv);
	vec2 gu = uv / metre;      // grain, moss, cracks and lichen go by metres
	vec3 cv = aged(uv, er);
	if (style == 3) {
		cv.x = 0.5 + 0.5 * (sn_triplanar(v_world_pos * 1.3 + gate_seed, v_world_normal) * 0.6 + sn_triplanar(v_world_pos * 4.3, v_world_normal) * 0.4);
	}
	float raw = cv.x;
	float soft = 1.0 - smoothstep(0.012, 0.05, px / metre);
	cv.x = mix(0.8, cv.x, 0.35 + 0.65 * soft);
	cv.z *= soft;
	float hgt = cv.x;
	float id = cv.y;
	float gm = cv.z;
	float near = 1.0 - smoothstep(14.0, 55.0, dist);
	vec3 wn = v_world_normal;
	float up = smoothstep(0.45, 0.85, wn.y);
	float vertical = 1.0 - smoothstep(0.3, 0.6, abs(wn.y));

	vec3 c = base_color.rgb;
	float t = (id - 0.5) * 2.0 * tint_variation * (style == 4 && medal_size > 3.0 ? 3.0 : 1.0);
	c *= 1.0 + t;
	c *= 0.9 + 0.2 * sn_fbm(gu * 0.7 + 5.0);
	float fine = sn_fbm(gu * 9.0 + id * 40.0);
	c *= 1.0 + (fine - 0.5) * 0.25 * near;

	float recess = 1.0 - smoothstep(0.4, 0.85, hgt);
	// faded pigment left in the recesses
	float pig = pigment_amount * recess * smoothstep(0.35, 0.7, sn_fbm(gu * 0.9 + 13.0 + gate_seed));
	c = mix(c, pigment_color.rgb, pig * 0.38);
	// grime in the recesses: a little colour, the rest is light (AO, normals)
	c = mix(c, groove_color.rgb, recess * 0.22);
	c *= 1.0 - recess * 0.12;
	// Daylight falls from above on every gate: the upper lip of a cut throws
	// its shadow down into it and the lower lip catches the light. Drawn here,
	// because the gates stand in the shade of the Wall where no lamp would.
	if (relief > 0.0 && style != 3 && dist < 70.0) {
		vec3 sky = normalize((VIEW_MATRIX * vec4(0.35, 1.0, 0.25, 0.0)).xyz);
		vec2 su = vec2(dot(T, sky), dot(B, sky));
		su *= depth_m * 0.5 / max(length(su), 0.35);
		float above = aged(uv + su, er).x;
		float below = aged(uv - su * 0.35, er).x;
		float k = 0.4 + 0.6 * soft;
		c *= 1.0 - smoothstep(0.02, 0.45, above - raw) * 0.5 * k;
		c *= 1.0 + smoothstep(0.02, 0.4, raw - above) * 0.28 * k;
		c *= 1.0 - smoothstep(0.1, 0.5, below - raw) * 0.12 * k;
	}
	// a fresh break is paler and has lost its paint
	c = mix(c, base_color.rgb * 1.16, v_chip * 0.7);
	// pits in the worn face
	c *= 1.0 - smoothstep(0.62, 0.75, sn_noise(gu * 26.0 + 3.0)) * 0.14 * wear * near * soft;
	// worn, pale raised edges
	float crest = smoothstep(0.85, 1.0, hgt);
	c = mix(c, c * 1.12 + 0.03, crest * 0.4 * (1.0 - wear * 0.3));

	if (crack_amount > 0.0) {
		float ck = cracks(gu) * crack_amount;
		c *= 1.0 - ck * 0.6;
		hgt -= ck * 0.25;
		gm = max(gm, ck * step(0.01, crack_glow) * 0.8);
	}
	// moss in the grooves, low down and on top faces
	float low = 1.0 - smoothstep(0.0, 3.5, v_world_pos.y);
	if (moss_amount > 0.0) {
		float mn = sn_fbm(v_world_pos.xz * 0.3 + v_world_pos.y * 0.35 + (style == 3 ? vec2(0.0) : gu * 0.5));
		float spread = clamp(moss_amount * (0.35 + recess * 0.28 + low * 0.45 + up * 0.55) * (style == 4 ? 0.45 : 1.0) + (style == 4 ? recess * 0.16 : 0.0) + (mn - 0.5) * 1.1, 0.0, 1.0);
		vec3 moss = moss_color.rgb * (0.78 + 0.4 * sn_noise(gu * 17.0));
		c = mix(c, moss, smoothstep(0.42, 0.7, spread) * 0.8);
	}
	if (lichen_amount > 0.0) {
		vec2 lq = gu * 6.0 + id * 3.0;
		float spot = smoothstep(0.72 - lichen_amount * 0.2, 0.8 - lichen_amount * 0.2, sn_noise(lq) * 0.6 + sn_noise(lq * 3.1) * 0.4);
		spot *= smoothstep(0.4, 0.75, sn_fbm(gu * 0.5 + 11.0));
		// lichen lives on the weathered faces, not in the cuts, and is muted
		c = mix(c, mix(c, lichen_color.rgb, 0.55) * (0.85 + 0.3 * fine), spot * 0.45 * (1.0 - recess));
	}
	// rain streaks
	if (streak_amount > 0.0) {
		float sx = v_world_pos.x * 0.7 + v_world_pos.z * 0.7;
		float st = sn_noise(vec2(sx * 5.0, v_world_pos.y * 0.2)) * sn_noise(vec2(sx * 1.5 + 4.0, v_world_pos.y * 0.5));
		c *= 1.0 - smoothstep(0.25, 0.6, st) * vertical * streak_amount * 0.4;
	}
	// cover: snow / sand / ash on top faces and caught in carvings
	if (cover_amount > 0.0) {
		float cn = sn_fbm(v_world_pos.xz * 0.6 + gu * 0.8);
		float cov = clamp(cover_amount * (up * 1.3 + recess * vertical * 0.35) + (cn - 0.5) * 0.8, 0.0, 1.0);
		c = mix(c, cover_color.rgb * (0.92 + 0.12 * cn), smoothstep(0.35, 0.6, cov));
	}
	// dark foot where the stone meets the ground
	c *= 1.0 - (1.0 - smoothstep(0.0, 0.9, v_world_pos.y)) * 0.25;

	float n = sn_triplanar(v_world_pos * 0.5, wn);
	v_paint = n;
	c *= 1.0 + (n - 0.5) * 0.16;
	ALBEDO = clamp(c, 0.0, 1.0);

	// Bump from the relief (surface gradient, three taps): crisp bevels on
	// every cut edge, at the carving's real depth.
	float fade = 1.0 - smoothstep(25.0, 80.0, dist);
	if (style == 3) {
		vec3 px_ = dFdx(VERTEX);
		vec3 py_ = dFdy(VERTEX);
		vec3 r1 = cross(py_, NORMAL);
		vec3 r2 = cross(NORMAL, px_);
		float det = dot(px_, r1);
		vec3 g3 = sn_tilt(sign(det) * (dFdx(raw) * r1 + dFdy(raw) * r2) * 0.09 * relief * fade, det);
		NORMAL = normalize(abs(det) * NORMAL - g3);
	} else if (relief > 0.0 && fade > 0.0) {
		float e = max(0.014 * metre, px);
		float hx = aged(uv + vec2(e, 0.0), er).x;
		float hy = aged(uv + vec2(0.0, e), er).x;
		vec2 slope = vec2(hx - raw, hy - raw) / e * depth_m * fade * soft;
		slope /= max(1.0, length(slope) / 1.3);
		// a little tooth from the chisel
		float tooth = sn_noise(gu * 21.0);
		slope += (vec2(sn_noise(gu * 21.0 + vec2(0.4, 0.0)), sn_noise(gu * 21.0 + vec2(0.0, 0.4))) - tooth) * 0.22 * near * soft;
		NORMAL = normalize(NORMAL - (T * slope.x + B * slope.y));
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	// ambient occlusion in the recesses
	AO = mix(0.3, 1.0, smoothstep(0.2, 0.92, hgt));
	AO_LIGHT_AFFECT = 0.55;
	float pulse = 1.0 - glow_pulse * (0.5 + 0.5 * sin(TIME * 1.3 + v_world_pos.x * 0.25 + v_world_pos.y * 0.4));
	// inlay glows softly from deep in the groove, not like paint on top
	EMISSION = glow_color.rgb * gm * glow_energy * 0.5 * pulse;
	ALBEDO = mix(ALBEDO, ALBEDO * 0.45 + glow_color.rgb * 0.08, gm * step(0.01, glow_energy) * 0.6);
	if (crack_glow > 0.0) {
		EMISSION += glow_color.rgb * cracks(gu) * crack_glow * pulse;
	}
}      // FIRST_PASS
}
