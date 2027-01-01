shader_type spatial;
// The Wall: the rich surfaces of the castles beyond (BeyondMats.ORNAMENTS).
// Same soft toon light as town_surface; every pattern is drawn from UVs in
// metres and eases into its own average colour before it gets finer than a
// pixel, so towers stay clean and calm from a kilometre away.
//
// pattern: 0 carved frieze (interlaced strands between two mouldings; one
//            band is unit.y tall, v = 0 at its foot)
//          1 glazed star tiles
//          2 stained glass (the light behind it is `emission`)
//          3 inlaid stone floor (stars in squares)
//          4 glazed roof scales with a diaper of accent colours (v runs up)
//          5 dressed trim stone: big quiet blocks with fine joints
//          6 chased metal
//          7 carved tracery panel (rows of pointed arches)
//          8 a window that tells something: bands of wind round a roundel. UV is the pane's own:
//            x -1 to 1 across it (plus 4 for each picture: ship, gull, star, anchor, towers), y in half widths from its foot
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform int pattern = 0;
uniform vec2 unit = vec2(0.6, 0.6);
uniform vec4 col_a : source_color = vec4(0.8, 0.7, 0.55, 1.0);   // field
uniform vec4 col_b : source_color = vec4(0.4, 0.3, 0.22, 1.0);   // recess / second
uniform vec4 col_c : source_color = vec4(0.85, 0.66, 0.3, 1.0);  // accent
uniform vec4 col_d : source_color = vec4(0.2, 0.3, 0.5, 1.0);    // second accent
uniform float gloss : hint_range(0.0, 1.0) = 0.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float weather : hint_range(0.0, 1.0) = 0.35;
uniform float emission : hint_range(0.0, 8.0) = 0.0;
// A room behind the glass where somebody keeps a light after dark.
uniform vec3 lamp : source_color = vec3(0.0);
uniform float lamp_power = 4.0;
global uniform float night_amount;
uniform float relief : hint_range(0.0, 2.0) = 1.0;
uniform bool stone = false;     // frieze, trim, tracery: cut in stone, with its grain and dents
// the dressed face every cut stone in the game shares (tools/sculpt/stonework.py)
uniform sampler2D face_relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D face_paint : filter_linear_mipmap, repeat_enable, hint_default_black;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// distance outside an 8-pointed star of half-width r (two squares crossed)
float star8(vec2 p, float r) {
	p = abs(p);
	return min(max(p.x, p.y), (p.x + p.y) * 0.7071) - r;
}

vec3 cells(vec2 p) {     // nearest distance, second nearest, id
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 9.0, b = 9.0, id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = vec2(sn_hash(i + g), sn_hash(i + g + 37.7)) * 0.75 + 0.12;
		float d = length(g + o - f);
		if (d < a) { b = a; a = d; id = sn_hash(i + g + 11.3); }
		else if (d < b) { b = d; }
	}
	return vec3(a, b, id);
}

// colour and height (0..1) of the surface; `aa` = metres under a pixel
vec4 look(vec2 uv, float aa, out float glow, out float block) {
	glow = 1.0;
	block = 0.0;
	vec3 c = col_a.rgb;
	float h = 1.0;
	if (pattern == 0) {
		vec2 p = vec2(uv.x / unit.x, uv.y / unit.y);
		float w = aa / unit.y;
		float edge = smoothstep(0.12 - w, 0.12 + w, min(fract(p.y), 1.0 - fract(p.y)));   // mouldings
		float y = (fract(p.y) - 0.5) * 2.0;
		float a = sin(p.x * PI) * 0.52;
		float da = abs(y - a), db = abs(y + a);
		float over = step(0.0, sin(p.x * TAU + 1.57));
		float sa = 1.0 - smoothstep(0.17, 0.23 + w * 2.0, da), sb = 1.0 - smoothstep(0.17, 0.23 + w * 2.0, db);
		float ga = smoothstep(0.23, 0.30, da), gb = smoothstep(0.23, 0.30, db);
		sa *= mix(1.0, gb + sb, over) ; sb *= mix(ga + sa, 1.0, over);
		float strand = clamp(max(sa, sb), 0.0, 1.0);
		// a boss in every eye
		float boss = 1.0 - smoothstep(0.20, 0.26 + w * 2.0, length(vec2((fract(p.x) - 0.5) * 2.0 * unit.x / unit.y, y)));
		h = mix(1.0, max(strand * 0.85, boss), edge);
		c = mix(col_b.rgb, col_a.rgb, h);
		c = mix(c, col_c.rgb, boss * edge * 0.30 * step(0.3, sn_hash(vec2(floor(p.x), 5.0))));      // gilding, where it has lasted
	} else if (pattern == 1) {
		vec2 q = uv / unit.x;
		vec2 g = floor(q);
		vec2 f = fract(q) - 0.5;
		float w = aa / unit.x;
		float s = star8(f, 0.30);
		float cr = star8(abs(f) - 0.5, 0.17);
		float id = sn_hash(g);
		vec3 star = id < 0.5 ? col_c.rgb : (id < 0.8 ? col_d.rgb : mix(col_c.rgb, col_d.rgb, 0.5));
		c = mix(col_a.rgb * (0.86 + 0.28 * sn_hash(g + step(0.0, f) * 3.1)), star, 1.0 - smoothstep(-w, w, s));
		c = mix(c, col_d.rgb * 0.9, 1.0 - smoothstep(-w, w, cr));
		c = mix(c, vec3(0.95, 0.92, 0.84), 1.0 - smoothstep(-w, w, star8(f, 0.10)));
		float grout = min(min(abs(s), abs(cr)), min(0.5 - abs(f.x), 0.5 - abs(f.y)));
		h = smoothstep(0.008, 0.035 + w, grout);
		c = mix(col_b.rgb, c, h);
		// no two fired alike, the glaze gone dull or lost altogether on some
		c *= 0.80 + 0.36 * sn_hash(g + 71.0);
		float lost = smoothstep(0.62, 0.70, sn_noise(uv * 1.7 + 4.0) * 0.6 + sn_hash(g + 13.0) * 0.4);
		c = mix(c, mix(col_b.rgb, vec3(0.50, 0.44, 0.36), 0.6) * (0.8 + 0.4 * sn_noise(uv * 23.0)), lost);
	} else if (pattern == 2) {
		vec2 q = uv / unit;
		vec3 v = cells(q);
		float w = aa / unit.x;
		float lead = smoothstep(0.03, 0.08 + w, v.y - v.x);
		vec3 hue = v.z < 0.34 ? col_a.rgb : (v.z < 0.62 ? col_c.rgb : (v.z < 0.86 ? col_d.rgb : vec3(0.95, 0.88, 0.7)));
		hue *= 0.7 + 0.6 * sn_hash(vec2(v.z * 91.0, 3.0));
		h = lead;
		c = mix(vec3(0.05, 0.05, 0.06), hue, lead);
		glow = lead * (0.65 + 0.5 * sn_noise(q * 0.7));
	} else if (pattern == 3) {
		vec2 q = uv / unit.x;
		vec2 g = floor(q);
		vec2 f = fract(q) - 0.5;
		float w = aa / unit.x;
		float s = star8(f, 0.27);
		float ring = abs(max(abs(f.x), abs(f.y)) - 0.43);
		float dia = abs(f.x) + abs(f.y);
		c = mix(col_a.rgb, col_b.rgb, mod(g.x + g.y, 2.0) * 0.45);
		c = mix(c, col_d.rgb, 1.0 - smoothstep(0.018, 0.018 + w * 1.5, ring));
		c = mix(c, col_d.rgb, 1.0 - smoothstep(-w, w, s));
		c = mix(c, col_c.rgb, 1.0 - smoothstep(-w, w, star8(f, 0.17)));
		c = mix(c, col_a.rgb, 1.0 - smoothstep(-w, w, dia - 0.12));
		float vein = abs(sn_fbm(uv * 1.3 + g * 5.0) - 0.5);
		c *= 0.88 + 0.2 * smoothstep(0.0, 0.10, vein);
		h = smoothstep(0.004, 0.012 + w, min(min(0.5 - abs(f.x), 0.5 - abs(f.y)), abs(s)));
		c *= 0.7 + 0.3 * h;
		// a floor walked on for five hundred years: the colour holds only in the lee of things
		float trod = smoothstep(0.30, 0.62, sn_fbm(uv * 0.21 + 3.0) + 0.25 * (sn_noise(uv * 1.9) - 0.5));
		c = mix(c, col_a.rgb * (0.74 + 0.3 * sn_noise(uv * 0.9 + g * 7.0)), 0.40 + 0.48 * trod);
	} else if (pattern == 4) {
		vec2 q = uv / unit;
		float w = aa / unit.y;
		float row = floor(q.y);
		// round-ended scales: the row above hangs over this one
		vec2 best = vec2(0.0);
		float rr = row;
		float x = q.x + mod(row, 2.0) * 0.5;
		vec2 f = vec2(fract(x) - 0.5, fract(q.y));
		float round_ = f.y + 0.0 - (0.5 - sqrt(max(0.25 - f.x * f.x, 0.0)));
		float col = floor(x);
		if (round_ < 0.0) { rr = row - 1.0; x = q.x + mod(rr, 2.0) * 0.5; col = floor(x); f = vec2(fract(x) - 0.5, f.y + 1.0); round_ = f.y - (0.5 - sqrt(max(0.25 - f.x * f.x, 0.0))); }
		float id = sn_hash(vec2(col, rr));
		// diaper: diamonds of accent tiles
		float u = col + mod(rr, 2.0) * -0.5;
		float m = abs(mod(u, 12.0) - 6.0) + abs(mod(rr * 0.5, 12.0) - 6.0);
		float dm = abs(m - 6.0);
		c = mix(col_a.rgb, col_b.rgb, id * 0.55);
		c = mix(c, col_c.rgb, (1.0 - step(0.8, dm)) * 0.28);
		c = mix(c, col_d.rgb, (1.0 - step(1.3, m)) * 0.35);
		c = mix(c, vec3(0.34, 0.35, 0.24), smoothstep(0.52, 0.72, sn_fbm(uv * 0.35 + 8.0)) * 0.45);      // lichen
		h = clamp(0.45 + 0.55 * smoothstep(0.0, 0.16 + w, round_) , 0.0, 1.0) * (0.75 + 0.25 * smoothstep(0.0, 1.2, f.y));
		c *= 0.55 + 0.5 * smoothstep(-0.02, 0.14 + w, round_);
	} else if (pattern == 5) {
		// joints a hand drew, not a ruler
		uv += (vec2(sn_noise(uv * 2.1), sn_noise(uv * 2.1 + 17.0)) - 0.5) * 0.035 + (vec2(sn_noise(uv * 11.0), sn_noise(uv * 11.0 + 9.0)) - 0.5) * 0.010;
		vec2 q = uv / unit;
		float row = floor(q.y);
		float x = q.x + sn_hash(vec2(row, 2.0));
		vec2 f = vec2(fract(x), fract(q.y));
		vec2 d = min(f, 1.0 - f) * unit;
		float j = min(d.x, d.y);
		h = smoothstep(0.0, 0.022 + 0.02 * sn_noise(uv * 6.0) + aa, j);
		float id = sn_hash(vec2(floor(x), row));
		block = id;
		c = col_a.rgb * (0.86 + 0.24 * id);
		c = mix(c, col_b.rgb, (1.0 - h) * 0.5);
	} else if (pattern == 6) {
		vec2 q = uv / unit;
		float z = abs(fract(q.x + abs(fract(q.y) - 0.5) * 1.0) - 0.5) * 2.0;
		h = smoothstep(0.15, 0.45, z);
		c = mix(col_b.rgb, col_a.rgb, h);
		c = mix(c, vec3(0.34, 0.45, 0.39), smoothstep(0.42, 0.62, sn_fbm(uv * 1.9 + 2.0)) * 0.75);      // gone green
	} else if (pattern == 9) {
		// bronze that has stood in salt wind: bare where it is rubbed, verdigris in
		// crusts and long runs, black in the pits
		vec3 w = v_world_pos;
		float slab = sn_fbm(vec2(w.x * 0.32 + w.z * 0.27, w.y * 0.21) + 3.0);
		float run = sn_noise(vec2((w.x - w.z) * 2.3 + sn_noise(w.xz * 0.7) * 2.0, w.y * 0.22));
		float fine = sn_fbm(uv * 2.7 + w.y * 0.4);
		float green = smoothstep(0.40, 0.56, slab * 0.62 + run * 0.30 + (fine - 0.5) * 0.55);
		h = 0.45 + green * 0.35 + (fine - 0.5) * 0.5;
		c = mix(col_a.rgb, col_b.rgb, smoothstep(0.45, 0.75, sn_fbm(uv * 1.3 + 9.0)));
		c *= 0.8 + 0.5 * fine;
		vec3 crust = mix(col_c.rgb, col_d.rgb, smoothstep(0.45, 0.75, sn_fbm(uv * 4.1 + 1.0)));
		c = mix(c, crust * (0.75 + 0.45 * run), green);
		c = mix(c, col_b.rgb, smoothstep(0.60, 0.72, sn_noise(uv * 9.0)) * 0.45);
	} else if (pattern == 8) {
		float pic = floor(uv.x / 4.0);
		vec2 p = vec2(uv.x - pic * 4.0 - 2.0, uv.y);
		float bend = 0.55 * sin(p.x * 1.4 + p.y * 0.6 + pic) + 0.16 * sin(p.x * 3.4 - p.y * 1.2);
		float t = (p.y + bend) * 1.3;
		float row = floor(t);
		float along = p.x * 0.9 + sn_hash(vec2(row, pic)) * 5.0;
		float edge = min(min(fract(t), 1.0 - fract(t)) / 1.3, min(fract(along), 1.0 - fract(along)) / 0.9);
		float id = sn_hash(vec2(row + pic * 13.0, floor(along)));
		float up = clamp((p.y + bend * 0.7) / 6.5, 0.0, 1.0);
		c = mix(col_a.rgb * vec3(0.34, 0.44, 0.62), col_a.rgb, smoothstep(0.0, 0.45, up));
		c = mix(c, vec3(0.86, 0.90, 0.88), smoothstep(0.4, 1.0, up) * 0.75);
		c = mix(c, col_d.rgb, step(0.62, id) * 0.6);
		c = mix(c, col_c.rgb, step(0.90, id) * 0.85);
		c *= 0.72 + 0.5 * sn_hash(vec2(id * 71.0, 3.0));
		vec2 q = (p - vec2(0.0, 3.2)) / 0.76;
		float d = length(q);
		if (d < 1.16) {
			edge = min(abs(d - 1.0), 1.16 - d) * 0.76;
			c = col_c.rgb * (0.75 + 0.3 * sn_hash(vec2(floor(atan(q.y, q.x) * 1.9), pic)));
			if (d < 1.0) {
				c = mix(vec3(0.93, 0.88, 0.72), col_a.rgb * 0.9, smoothstep(-0.1, 0.9, q.y));
				float s = 1.0;
				float ax = abs(q.x);
				if (pic < 0.5) {
					s = max(max(-0.52 - q.y, q.y + 0.22), ax - 0.66 - (q.y + 0.22) * 0.8);
					s = min(s, max(length(q - vec2(-0.45, 0.12)) - 0.62, -(length(q - vec2(-0.75, 0.12)) - 0.55)));
					s = min(s, max(length(q - vec2(-0.02, 0.18)) - 0.52, -(length(q - vec2(-0.32, 0.18)) - 0.50)));
				} else if (pic < 1.5) {
					s = abs(q.y - 0.42 * sin(ax * 3.3) + 0.16 + 0.1 * q.x) - 0.13 * (1.0 - ax * 1.2);
					s = min(s, length((q - vec2(0.0, -0.18)) * vec2(1.0, 0.7)) - 0.12);
				} else if (pic < 2.5) {
					s = star8(q * mat2(vec2(0.924, 0.383), vec2(-0.383, 0.924)), 0.22);
					s = min(s, (ax + abs(q.y)) - 0.24 - 0.45 * abs(ax - abs(q.y)));
				} else if (pic < 3.5) {
					s = max(ax - 0.06, abs(q.y + 0.05) - 0.5);
					s = min(s, abs(length(q - vec2(0.0, 0.58)) - 0.13) - 0.045);
					s = min(s, max(abs(q.y - 0.28) - 0.05, ax - 0.34));
					s = min(s, max(abs(length(q - vec2(0.0, -0.02)) - 0.52) - 0.07, q.y + 0.18));
				} else {
					s = max(max(ax - 0.13, -0.55 - q.y), q.y - 0.55);
					s = min(s, max(max(abs(ax - 0.36) - 0.11, -0.55 - q.y), q.y - 0.15));
					s = min(s, length((q - vec2(0.0, -0.95)) * vec2(0.7, 1.0)) - 0.52);
				}
				float in_ = 1.0 - smoothstep(-aa, aa + 0.02, s);
				c = mix(c, vec3(0.055, 0.10, 0.17), in_);
				edge = min(edge, mix(1.0, abs(s) * 0.76 + 0.012, step(abs(s), 0.05)));
			}
		}
		h = smoothstep(0.018, 0.045 + aa * 1.5, edge);
		c = mix(vec3(0.045, 0.045, 0.055), c, h);
		glow = h * (0.7 + 0.45 * sn_noise(p * 2.3));
	} else {
		vec2 q = uv / unit;
		float w = aa / unit.x;
		vec2 f = vec2(abs(fract(q.x) - 0.5), fract(q.y));
		// a pointed arch: two arcs meeting
		float r = length(vec2(f.x + 0.38, max(f.y - 0.45, 0.0) * unit.y / unit.x * 0.8)) - 0.78;
		float in_ = 1.0 - smoothstep(-w, w, max(r, 0.09 - f.y));
		float inner = 1.0 - smoothstep(-w, w, max(r + 0.10, 0.17 - f.y));
		float bead = 1.0 - smoothstep(0.06, 0.08 + w, length(vec2(fract(q.x) - 0.5, (f.y - 0.55) * unit.y / unit.x)) );
		h = 1.0 - in_ * 0.45 - inner * 0.5 + bead * inner * 0.7;
		c = mix(col_b.rgb, col_a.rgb, clamp(h, 0.0, 1.0));
		c = mix(c, col_c.rgb, bead * inner * 0.2);
	}
	return vec4(c, h);
}

vec3 average() {
	if (pattern == 0) return mix(col_b.rgb, col_a.rgb, 0.62);
	if (pattern == 1) return col_a.rgb * 0.62 + col_c.rgb * 0.16 + col_d.rgb * 0.18 + 0.03;
	if (pattern == 2) return (col_a.rgb + col_c.rgb + col_d.rgb) * 0.27;
	if (pattern == 3) return (col_a.rgb * 0.88 + col_d.rgb * 0.07 + col_c.rgb * 0.03) * 0.88;
	if (pattern == 4) return (col_a.rgb * 0.70 + col_b.rgb * 0.26 + col_c.rgb * 0.04) * 0.9;
	if (pattern == 5) return mix(col_a.rgb, col_b.rgb, 0.07) * 0.97;
	if (pattern == 6) return mix(col_b.rgb, col_a.rgb, 0.7);
	if (pattern == 9) return mix(col_a.rgb, col_c.rgb, 0.55) * 0.9;
	if (pattern == 8) return mix(col_a.rgb, vec3(0.75, 0.78, 0.74), 0.3) * 0.72;
	return mix(col_b.rgb, col_a.rgb, 0.6);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float aa = max(length(dFdx(UV)), length(dFdy(UV)));
	float small = min(unit.x, unit.y);
	float far = smoothstep(small * 0.22, small * 0.75, aa);
	float glow;
	float block;
	vec4 l = look(UV, aa, glow, block);
	vec3 c = mix(l.rgb, average(), far);
	float h = mix(l.a, 0.8, far);
	if (stone) {
		vec2 at = UV * 0.85 + vec2(sn_hash(vec2(block * 91.0, 1.0)), sn_hash(vec2(block * 57.0, 2.0))) * 7.0;
		vec4 cut = textureGrad(face_relief, at, dFdx(UV) * 0.85, dFdy(UV) * 0.85);
		vec4 mark = textureGrad(face_paint, at, dFdx(UV) * 0.85, dFdy(UV) * 0.85);
		c *= (0.86 + 0.28 * mark.b) * (1.0 + (mark.g - 0.5) * 0.6) * (0.45 + 0.55 * cut.a);
		h += (cut.b - 0.75) * 0.55 * (1.0 - far);
	}
	// relief from the height, as town_surface does it
	float amount = relief * (1.0 - smoothstep(0.02, 0.10, aa / small * 0.5)) * 0.035 * clamp(small / 0.5, 0.4, 1.6);
	if (amount > 0.0) {
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 slope = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * amount;
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(slope, det));
	}
	float n = sn_fbm(UV * 0.45 + 3.7);
	v_paint = n;
	c *= 0.8 + 0.34 * n;
	// rain streaks and dust, more on ledges
	float wall = 1.0 - abs(v_world_normal.y);
	float streak = sn_noise(vec2((v_world_pos.x + v_world_pos.z) * 2.1, v_world_pos.y * 0.17));
	c *= 1.0 - weather * 0.45 * wall * smoothstep(0.55, 0.95, streak);
	c = mix(c, c * vec3(0.78, 0.8, 0.74), weather * smoothstep(0.5, 0.9, sn_noise(UV * 0.23 + 9.0)));
	ALBEDO = c;
	METALLIC = metallic;
	ROUGHNESS = mix(1.0, 0.28, max(gloss, metallic * 0.8));
	SPECULAR = 0.5 * gloss;
	if (emission > 0.0) {
		float dusk = smoothstep(0.25, 0.8, night_amount);
		bool lit = lamp.r + lamp.g + lamp.b > 0.0;
		// after dark the panes of an empty room go out
		EMISSION = c * emission * mix(glow, 0.7, far) * mix(1.0, 0.05, dusk);
		if (lit) {
			float breathe = 0.92 + 0.08 * sin(TIME * 2.3 + v_world_pos.x * 0.7 + v_world_pos.y) * sin(TIME * 3.7);
			EMISSION += mix(c * 1.8, vec3(0.9), 0.4) * lamp * lamp * lamp_power * dusk * breathe * mix(glow, 0.75, far);
		}
	}
}      // FIRST_PASS
}
