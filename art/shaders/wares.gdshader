shader_type spatial;
// The Wall: everything small a person made, grew, skinned or forged, in ONE
// surface: bread, hides, rope, letters, iron, brass, cut stones, potions...
// (TownMats.WARES). A shop full of goods is then a single draw, and each thing
// still has the finish of what it is made of.
//
// COLOR.rgb = its colour, COLOR.a = (kind + 0.5) / 32. A material of its own
// (get_mat("iron")) says both in `solo` and `solo_color` instead.
// UV in metres: x across, y along (hairs, rope and cane run along y).
//
// Metal is painted, not mirrored: it reflects a made-up smithy (dark floor,
// a pale horizon, soft light above), so it never turns the blue of the sky.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform int solo = -1;
uniform vec4 solo_color : source_color = vec4(1.0);

#define TOON_GLOSS
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

const int PLAIN = 0;
const int BREAD = 1;
const int FUR = 2;
const int LEATHER = 3;
const int SACKING = 4;
const int ROPE = 5;
const int FEATHER = 6;
const int IRON = 7;
const int STEEL = 8;
const int BRASS = 9;
const int COPPER = 10;
const int MAIL = 11;
const int PAPER = 12;
const int CLAY = 13;
const int COAL = 14;
const int WAX = 15;
const int MEAT = 16;
const int CHEESE = 17;
const int FRUIT = 18;
const int BONE = 19;
const int GEM = 20;
const int GLASS = 21;
const int POTION = 22;
const int BOOK = 23;
const int GOLD = 24;
const int INK = 25;
const int WICKER = 26;
const int PAINT = 27;

varying vec3 v_pos;
varying vec3 v_nrm;
varying vec4 v_tone;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_tone = solo >= 0 ? vec4(solo_color.rgb, float(solo)) : vec4(COLOR.rgb, floor(COLOR.a * 32.0));
	// Fire light and the picture's own contrast drive every warm colour toward
	// red: things that are not jewels or paint start out calmer.
	int k = int(v_tone.a + 0.5);
	float calm = k == GEM || k == POTION || k == GOLD ? 1.0 : (k == PAINT || k == FRUIT || k == GLASS ? 0.82 : (k == BREAD || k == CLAY || k == LEATHER ? 0.54 : 0.66));
	v_tone.rgb = mix(vec3(dot(v_tone.rgb, vec3(0.3, 0.59, 0.11))) * vec3(1.06, 1.0, 0.92), v_tone.rgb, calm);
	// ... nor should anything small and brown sink into black
	if (k != GEM && k != POTION && k != COAL && k != INK) v_tone.rgb = v_tone.rgb * 0.93 + vec3(0.022, 0.019, 0.016);
}

float w_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Noise in the round: no seams and no stretching, whatever the shape.
float w_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(w_hash(i), w_hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(w_hash(i + vec3(0.0, 1.0, 0.0)), w_hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(w_hash(i + vec3(0.0, 0.0, 1.0)), w_hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(w_hash(i + vec3(0.0, 1.0, 1.0)), w_hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// The slope of that noise, for dents that must stay round however close you look.
vec3 w_slope(vec3 p) {
	float o = w_noise(p);
	return vec3(w_noise(p + vec3(0.15, 0.0, 0.0)), w_noise(p + vec3(0.0, 0.15, 0.0)), w_noise(p + vec3(0.0, 0.0, 0.15))) / 0.15 - o / 0.15;
}

// What a polished thing shows of the room round it.
float smithy(float up, float dull) {
	float horizon = exp(-pow((up - 0.18) / mix(0.13, 0.42, dull), 2.0));
	float lamp = smoothstep(0.55, 0.95, up);
	return 0.52 + 0.34 * smoothstep(-0.1, 0.6, up) + mix(0.95, 0.42, dull) * horizon + 0.28 * lamp + 0.12 * smoothstep(-0.2, -0.9, up);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	int kind = int(v_tone.a + 0.5);
	vec3 c = v_tone.rgb;
	vec3 base = c;
	vec3 wn = normalize(v_nrm);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(6.0, 14.0, dist);
	float px = max(length(dFdx(UV)), length(dFdy(UV)));
	float up = wn.y;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 dents = vec3(0.0);
	float h = 0.0;        // height of the finish, metres
	float gloss = 0.0;
	vec3 glow = vec3(0.0);
	float tone = w_noise(v_pos * 9.0);
	bool metal = kind >= IRON && kind <= MAIL || kind == GOLD;
	float dull = 0.5;

	if (near > 0.0) {
		float grain = w_noise(v_pos * 46.0);
		if (kind == BREAD) {
			// baked brown where it rose highest, blistered, flour left in the folds
			float bake = clamp(up * 0.55 + tone * 0.7 + grain * 0.25 - 0.36, 0.0, 1.0);
			c = mix(c * vec3(1.12, 1.08, 0.98), c * vec3(0.60, 0.43, 0.31), bake * near);
			float blister = smoothstep(0.62, 0.78, w_noise(v_pos * 120.0));
			c *= 1.0 - blister * 0.22 * near;
			c = mix(c, vec3(0.86, 0.78, 0.63), smoothstep(0.55, 0.8, w_noise(v_pos * 21.0 + 5.0)) * smoothstep(0.1, 0.7, up) * 0.13 * near);
			h = grain * 0.0022 + blister * 0.0008;
		} else if (kind == FUR) {
			vec2 f = vec2(UV.x + (sn_noise(UV * vec2(11.0, 7.0)) - 0.5) * 0.04, UV.y);
			float hair = sn_noise(vec2(f.x * 380.0, f.y * 19.0));
			float lock_ = sn_noise(vec2(f.x * 74.0, f.y * 13.0 + 7.0));
			float fine = 1.0 - smoothstep(0.002, 0.007, px);
			c *= 0.50 + 0.62 * lock_ + (hair - 0.5) * 0.75 * fine + (tone - 0.5) * 0.5;
			c = mix(c, base * 1.45 + 0.03, smoothstep(0.5, 0.9, hair * lock_ * 1.9) * 0.55 * fine);
			h = lock_ * 0.0055 + hair * 0.0012 * fine;
		} else if (kind == LEATHER || kind == BOOK) {
			// darkened by hands, cracked where it bends, rubbed pale where it is thick
			float pores = w_noise(v_pos * 310.0);
			float crack = abs(w_noise(v_pos * vec3(34.0, 21.0, 34.0)) - 0.5) * 2.0;
			crack = 1.0 - smoothstep(0.0, 0.14, crack);
			c *= 0.82 + 0.42 * tone + (grain - 0.5) * 0.3 + (pores - 0.5) * 0.16;
			c = mix(c, c * vec3(1.5, 1.34, 1.12) + 0.012, smoothstep(0.6, 0.82, w_noise(v_pos * 17.0 + 3.0)) * 0.6);
			c *= 1.0 - crack * 0.3;
			h = -crack * 0.0006 + tone * 0.002;
			gloss = 0.10 + 0.14 * tone;
		} else if (kind == SACKING) {
			float slub = sn_noise(vec2(UV.x * 5.0, UV.y * 170.0)) + sn_noise(vec2(UV.x * 170.0 + 9.0, UV.y * 5.0));
			float weave = sin(UV.x * 1050.0) * sin(UV.y * 1050.0) * (1.0 - smoothstep(0.0008, 0.0024, px));
			c *= 0.80 + 0.30 * tone + (slub - 1.0) * 0.34 * (1.0 - smoothstep(0.002, 0.007, px)) + weave * 0.13;
			c = mix(c, vec3(0.27, 0.20, 0.13), smoothstep(0.58, 0.85, w_noise(v_pos * 6.0 + 11.0)) * 0.4);
			h = slub * 0.0007 + weave * 0.0004;
		} else if (kind == ROPE) {
			// three strands laid round each other, and what has frayed out of them
			float lay = fract(UV.y * 44.0 + UV.x * 30.0);
			float strand = 1.0 - pow(abs(lay - 0.5) * 2.0, 2.0);
			float yarn = sn_noise(vec2(UV.y * 90.0 + UV.x * 60.0, UV.x * 420.0 - UV.y * 300.0));
			float seen = 1.0 - smoothstep(0.004, 0.012, px);
			c = mix(c, vec3(dot(c, vec3(0.33))), 0.18) * (0.84 + 0.32 * tone); c *= 1.0 + ((strand - 0.62) * 0.75 + (yarn - 0.5) * 0.35) * seen;
			h = strand * 0.0032 * seen;
		} else if (kind == FEATHER) {
			float barb = sn_noise(vec2(abs(UV.x) * 60.0, UV.y * 330.0 + abs(UV.x) * 420.0));
			c *= 0.80 + 0.32 * barb + 0.12 * tone;
			c *= 0.82 + 0.28 * smoothstep(0.35, 0.6, sn_noise(vec2(3.0, UV.y * 46.0 + abs(UV.x) * 60.0)));
		} else if (kind == IRON) {
			// drawn out under the hammer, black from the fire, brown in the hollows
			float dent = w_noise(v_pos * 64.0);
			float scale = w_noise(v_pos * 23.0 + 4.0);
			c *= 0.76 + 0.5 * dent;
			c = mix(c, vec3(0.235, 0.125, 0.07), smoothstep(0.58, 0.88, scale) * 0.42);
			dents = w_slope(v_pos * 64.0) * 0.17 + w_slope(v_pos * 150.0) * 0.05;
			dull = 0.72 + 0.25 * scale;
			gloss = 0.35 * (1.0 - smoothstep(0.5, 0.75, scale));
		} else if (kind == STEEL) {
			// ground bright along its length, freckled with old rust
			float brush = w_noise(v_pos * vec3(420.0, 28.0, 420.0));
			c *= 0.86 + 0.24 * brush + (tone - 0.5) * 0.3;
			c = mix(c, vec3(0.33, 0.21, 0.13), smoothstep(0.71, 0.86, w_noise(v_pos * 38.0 + 8.0)) * 0.55);
			dents = w_slope(v_pos * 30.0) * 0.05;
			dull = 0.25 + 0.25 * tone;
			gloss = 0.9;
		} else if (kind == BRASS || kind == COPPER || kind == GOLD) {
			float dent = w_noise(v_pos * 52.0);
			float tarnish = smoothstep(0.45, 0.8, w_noise(v_pos * 15.0 + 2.0) + (grain - 0.5) * 0.3);
			c *= 0.84 + 0.3 * dent;
			c = mix(c, c * (kind == GOLD ? vec3(0.72, 0.55, 0.42) : vec3(0.52, 0.42, 0.34)), tarnish * (kind == GOLD ? 0.6 : 0.8));
			if (kind == COPPER) c = mix(c, vec3(0.23, 0.42, 0.34), smoothstep(0.66, 0.84, w_noise(v_pos * 27.0 + 9.0)) * 0.55);
			dents = w_slope(v_pos * 52.0) * 0.09;
			dull = 0.25 + 0.5 * tarnish;
			gloss = 1.0 - 0.75 * tarnish;
		} else if (kind == MAIL) {
			// riveted rings, every row hooked through the one above
			vec2 g = UV * vec2(105.0, 125.0);
			g.x += 0.5 * mod(floor(g.y), 2.0);
			vec2 q = fract(g) - 0.5;
			vec2 q2 = fract(g + vec2(0.5, 0.0)) - vec2(0.5, 0.0);
			q2.y -= q2.y > 0.5 ? 1.0 : 0.0;
			float ring = min(abs(length(q * vec2(1.0, 1.15)) - 0.42), abs(length(q2 * vec2(1.0, 1.15)) - 0.42));
			float seen = 1.0 - smoothstep(0.0016, 0.0042, px);
			float wire = 1.0 - smoothstep(0.07, 0.17, ring);
			c *= mix(0.85, 0.3 + 1.15 * wire, seen) * (0.8 + 0.4 * tone);
			c = mix(c, c * vec3(1.15, 0.8, 0.55), smoothstep(0.55, 0.8, w_noise(v_pos * 12.0 + 6.0)) * 0.6);
			h = wire * 0.0011 * seen;
			dull = 0.45;
			gloss = 0.7 * mix(0.4, wire, seen);
		} else if (kind == PAPER) {
			float fibre = w_noise(v_pos * vec3(240.0, 60.0, 90.0));
			c *= 0.88 + 0.18 * tone + (fibre - 0.5) * 0.14;
			c = mix(c, vec3(0.52, 0.36, 0.19), smoothstep(0.64, 0.86, w_noise(v_pos * 19.0 + 3.0)) * 0.42);
			h = tone * 0.002;
		} else if (kind == CLAY) {
			float turns = sn_noise(vec2(v_pos.y * 260.0, 2.0 + tone));
			c *= 0.80 + 0.28 * tone + (turns - 0.5) * 0.2;
			c = mix(c, c * vec3(0.55, 0.52, 0.52), smoothstep(0.6, 0.85, w_noise(v_pos * 14.0 + 8.0)) * 0.7);   // where the flame licked it
			h = turns * 0.0009 + grain * 0.0006;
			gloss = 0.12;
		} else if (kind == COAL) {
			float cut = floor(w_noise(v_pos * 38.0) * 5.0) / 5.0;
			c *= 0.6 + 1.0 * cut;
			h = cut * 0.006;
			gloss = 0.55 * step(0.5, w_noise(v_pos * 25.0 + 7.0));
		} else if (kind == WAX) {
			c *= 0.92 + 0.14 * tone;
			c = mix(c, c * vec3(1.05, 0.86, 0.6), smoothstep(0.0, 0.7, 1.0 - facing) * 0.45);
			gloss = 0.3;
		} else if (kind == MEAT) {
			float fibre = w_noise(v_pos * vec3(62.0, 15.0, 62.0));
			float fat = abs(w_noise(v_pos * vec3(24.0, 13.0, 24.0) + 5.0) - 0.5) * 2.0;
			fat = 1.0 - smoothstep(0.02, 0.10, fat);
			c *= 0.64 + 0.52 * fibre + 0.2 * tone;
			c = mix(c, vec3(0.78, 0.56, 0.42), fat * 0.2);
			c = mix(c, c * vec3(0.45, 0.32, 0.25), smoothstep(0.62, 0.86, w_noise(v_pos * 18.0)) * 0.7);
			h = fibre * 0.0018 + fat * 0.0008;
			gloss = 0.42;
		} else if (kind == CHEESE) {
			c *= 0.86 + 0.22 * tone;
			c = mix(c, c * vec3(0.72, 0.54, 0.36), smoothstep(0.46, 0.75, w_noise(v_pos * 24.0)) * 0.55);
			float pit = smoothstep(0.76, 0.86, w_noise(v_pos * 58.0));
			c *= 1.0 - pit * 0.4;
			h = -pit * 0.0025 + grain * 0.0008;
			gloss = 0.12;
		} else if (kind == FRUIT) {
			// streaked on the sunny side, freckled all over
			float streak = sn_noise(vec2(UV.x * 160.0, UV.y * 9.0));
			c = mix(c, vec3(0.50, 0.44, 0.10), smoothstep(0.30, 1.05, w_noise(v_pos * 9.0) + up * 0.25) * 0.5);
			c *= 0.76 + 0.42 * streak;
			gloss = 0.5;
		} else if (kind == BONE) {
			float vein = abs(w_noise(v_pos * vec3(48.0, 15.0, 48.0)) - 0.5) * 2.0;
			c *= 0.80 + 0.26 * tone;
			c = mix(c, vec3(0.38, 0.27, 0.16), (1.0 - smoothstep(0.0, 0.10, vein)) * 0.5);
			c = mix(c, c * vec3(0.80, 0.66, 0.47), smoothstep(0.5, 0.85, 1.0 - up + tone * 0.3 - 0.4) * 0.45);
			h = -(1.0 - smoothstep(0.0, 0.1, vein)) * 0.0007;
			gloss = 0.2;
		} else if (kind == WICKER) {
			// split cane passing over one stake and under the next
			vec2 g = vec2(UV.x / 0.030, UV.y / 0.0095);
			float row = floor(g.y);
			float over = sin(3.14159 * (g.x + row));
			float cane = 1.0 - pow(abs(fract(g.y) - 0.5) * 2.0, 2.0);
			float seen = 1.0 - smoothstep(0.003, 0.009, px);
			c *= 0.78 + 0.34 * sn_hash(vec2(row, 3.0)) + (tone - 0.5) * 0.3;
			c *= mix(0.88, 0.42 + 0.56 * cane + 0.24 * over, seen);
			h = (cane * 0.0022 + over * 0.0024) * seen;
			gloss = 0.1;
		} else if (kind == PAINT) {
			// brushed on over wood, knocked off again
			float brush = w_noise(v_pos * vec3(16.0, 180.0, 16.0));
			float chip = smoothstep(0.69, 0.72, w_noise(v_pos * 21.0 + 2.0) * 0.75 + w_noise(v_pos * 90.0) * 0.25);
			c *= 0.80 + 0.22 * brush + 0.18 * tone;
			vec3 wood = vec3(0.30, 0.19, 0.105) * (0.65 + 0.7 * w_noise(v_pos * vec3(120.0, 9.0, 120.0)));
			c = mix(c, wood, chip);
			h = -chip * 0.0012;
			gloss = 0.16 * (1.0 - chip);
		} else if (kind == PLAIN) {
			c *= 0.80 + 0.26 * tone + (grain - 0.5) * 0.2;
		}
		c = mix(base, c, near);
		gloss *= near;
	}

	vec3 n = NORMAL;
	if (h != 0.0) {
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		n = normalize(abs(det) * NORMAL - sign(det) * sn_tilt(dFdx(h) * r1 + dFdy(h) * r2, det) * near);
	}

	if (dents != vec3(0.0)) {
		vec3 g = dents - wn * dot(dents, wn);
		n = normalize(NORMAL - (VIEW_MATRIX * vec4(g, 0.0)).xyz * near);
	}

	if (metal) {
		vec3 seen = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
		c *= smithy(seen.y + (tone - 0.5) * 0.12, dull);
	} else if (kind == GLASS || kind == POTION) {
		// hand-blown: dark through the thick of it, light gathered low on the far
		// side, a window mirrored on the shoulder, a seed of air here and there
		float rim = pow(1.0 - facing, 2.2);
		float gather = smoothstep(0.35, -0.85, n.y + n.x * 0.35) * smoothstep(0.05, 0.6, facing);
		if (kind == POTION) {
			vec3 p = v_pos * 26.0;
			float swirl = w_noise(p + vec3(0.0, TIME * 0.10, 0.0) + 2.4 * w_noise(p * 0.7 + TIME * 0.05));
			c = base * (0.34 + 0.55 * swirl + 0.75 * gather);
			c = mix(c, base * vec3(0.30, 0.25, 0.34), rim * 0.65);
			glow = base * (0.05 + 0.13 * swirl * facing);
		} else {
			c = base * (0.42 + 0.95 * gather + 0.12 * tone);
			c = mix(c, base * 0.35 + vec3(0.26, 0.31, 0.28), rim * 0.6);
		}
		vec2 w = (n.xy - vec2(-0.36, 0.44)) / vec2(0.13, 0.19);
		float pane = smoothstep(1.0, 0.78, max(abs(w.x + w.y * 0.25), abs(w.y))) * smoothstep(0.08, 0.2, abs(w.y));
		c = mix(c, vec3(0.93, 0.95, 0.90), pane * 0.72);
		c += smoothstep(0.86, 0.93, w_noise(v_pos * 150.0)) * 0.04 * near;
		gloss = 0.5;
	} else if (kind == GEM) {
		// every facet throws back another corner of the room
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		vec3 deep = (INV_VIEW_MATRIX * vec4(refract(-VIEW, NORMAL, 0.6), 0.0)).xyz;
		float fire = 0.5 + 0.5 * sin(dot(deep, vec3(9.0, 14.0, 11.0)) + v_pos.x * 60.0);
		float side = 0.5 + 0.5 * sin(dot(deep, vec3(-13.0, 6.0, 8.0)) + v_pos.z * 60.0);
		c = base * (0.26 + 0.55 * fire * fire + 0.42 * side * side * side);
		c += (base * 0.7 + 0.22) * 0.55 * smoothstep(0.62, 0.95, r.y) + base * 0.35 * smoothstep(0.92, 0.99, fire);
		glow = base * 0.05 * fire;
		gloss = 1.0;
	}

	v_paint = tone;
	v_gloss = gloss;
	NORMAL = n;
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = glow;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
