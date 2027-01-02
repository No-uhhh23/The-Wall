shader_type spatial;
// The Wall: monster bodies. One material for a whole animal: every part says
// what it is made of (fur, scale, shell, stone, bark, horn, metal, slime, plate, wet eye, feather, leather, cloth) in
// its vertex alpha, so a boar's hide, tusks and hooves are one draw call.
// The relief is worked out here from the part's own coordinates, so it never
// swims on a moving body and costs no triangles or textures.
//
// Mesh data (tools/sculpt/beast.py, baked by bake_mob.gd):
//   COLOR.rgb  paint         COLOR.a  (kind * 16 + glow cracks 0..15) / 255
//   UV         how much the rest pose faces sideways (x) and forward (y)
//   UV2        x openness (0 = deep crease), y 0 body .. 1 limb (hair falls
//              back on a body, down a limb); on horn, metres along it
//   CUSTOM0    where the point sits in the rest pose
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

group_uniforms surface;
// Drift from monster to monster; the paint itself is in the mesh.
uniform vec4 sheen : source_color = vec4(0.0);      // a black coat (a = 1): deeper than any other, and this colour where it turns away
uniform vec4 base_color : source_color = vec4(1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform float relief : hint_range(0.0, 3.0) = 1.0;
// Finer relief for big bodies.
uniform float fineness = 1.0;
// A short, close coat that lies flat like satin and lets the muscles show (1), or shaggy (0).
uniform float sleek : hint_range(0.0, 1.0) = 0.0;
// Metres from the camera where the fine relief is gone.
uniform float detail_end = 26.0;
// 0 alive .. 1 dying: emission_color only shows in seams that tear open.
uniform float burst : hint_range(0.0, 1.0) = 0.0;
// Burnt out: the paint gives way to ash.
uniform float ash : hint_range(0.0, 1.0) = 0.0;
group_uniforms cracks;
uniform vec4 crack_color : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform float heat : hint_range(0.0, 4.0) = 0.8;
// A boss about to strike.
uniform vec4 flare_color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float flare : hint_range(0.0, 2.0) = 0.0;
group_uniforms;

#define TOON_GLOSS
#define TOON_SHEEN
#define TOON_RIM_BODY
#define TOON_SELF_SHADE v_body
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_obj;
varying vec4 v_face;      // openness, limb, sideways, forward
varying flat float v_code;

void vertex() {
	v_obj = CUSTOM0.xyz * fineness;
	v_face = vec4(UV2, UV);
	v_code = floor(COLOR.a * 255.0 + 0.5);
}

// x = height 0..1, y = darkening, z = gloss.
// Fur lies in locks: each a drop that comes to a point, over the root of the
// next, combed a little this way and that. Close by every lock is made of hairs,
// each with its own shade; near = how close.
vec3 fur(vec2 q, float near) {
	float sway = sn_noise(q * vec2(0.10, 0.045)) - 0.5;
	q.x += sway * 9.0 + sin(q.y * 0.21 + sway * 7.0) * 0.8;
	vec2 g = q * vec2(0.50, 0.150);
	float h = 0.0;
	float id = 0.5;
	float bend = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 c = g + vec2(0.5, 0.5) * float(i);
		float col = floor(c.x);
		c.y += sn_hash(vec2(col, 7.0 + float(i))) * 3.0;
		float k = sn_hash(vec2(col, floor(c.y) + 31.0 * float(i)));
		vec2 f = vec2(fract(c.x) - 0.5, fract(c.y));
		float wide = mix(0.62, 0.08, f.y * f.y);              // pointed at the tip
		float lock = smoothstep(wide, wide * 0.2, abs(f.x + (k - 0.5) * 0.3 * f.y)) * smoothstep(0.0, 0.30, f.y) * (1.10 - 0.6 * f.y);
		if (lock > h) { h = lock; id = k; bend = (k - 0.5) * 2.2 * f.y + f.x * f.y * 1.6; }
	}
	// the hairs run to their own lock's point
	float x = q.x + bend;
	float hair = sn_noise(vec2(x * 2.6, q.y * 0.16));
	float fine = 0.5;
	if (near > 0.01) { fine = mix(0.5, sn_noise(vec2(x * 7.5 + 3.0, q.y * 0.30)) * 0.6 + sn_noise(vec2(x * 15.0, q.y * 0.42 + 9.0)) * 0.4, near); }
	float tall = h * 0.50 + hair * 0.24 + fine * 0.26;
	return vec3(tall, mix(0.80, 1.06, smoothstep(0.10, 0.55, h)) * (0.93 + 0.14 * id) * (0.66 + 0.68 * fine), 0.10 * (0.4 + fine));
}

// Scales as they grow: each rounded and keeled, lying over the root of the next.
// No two are quite the same size or colour, and light catches the lip of each.
vec3 scales(vec2 q) {
	q += (vec2(sn_noise(q * 0.13), sn_noise(q * 0.13 + 19.0)) - 0.5) * 2.6;      // the rows wander as they do round a body
	q *= vec2(0.56, 0.50);
	float base = floor(q.y);
	float shade = 1.0;
	vec3 got = vec3(0.1, 0.42, 0.0);
	// The scale whose root lies further forward is the one on top.
	for (int i = 1; i >= 0; i--) {
		float row = base - float(i);
		float x = q.x + 0.5 * mod(row, 2.0);
		float id = sn_hash(vec2(floor(x), row));
		x = fract(x) - 0.5;
		float t = (q.y - row) / (1.62 + 0.16 * (id - 0.5));
		float k = max(t - 0.30, 0.0) / 0.70;
		float wide = 0.53 * sqrt(max(1.0 - k * k, 0.0));
		float into = min(wide - abs(x), (1.0 - t) * 0.8);
		if (into > 0.0) {
			float lip = smoothstep(0.0, 0.085, into);
			float keel = exp(-x * x * 190.0) * smoothstep(0.10, 0.40, t) * (1.0 - smoothstep(0.75, 1.0, t));
			float grow = sn_noise(vec2(into * 26.0 + id * 9.0, id * 40.0));               // rings of growth along the edge
			float h = (0.30 + 0.55 * t) * mix(0.55, 1.0, lip) + 0.20 * keel + 0.05 * grow;
			float dim = mix(0.58, 1.0, smoothstep(0.0, 0.16, into)) * mix(0.80, 1.06, t) * (0.86 + 0.28 * id) * (0.95 + 0.10 * grow) + 0.14 * keel;
			got = vec3(h, dim * shade, (0.34 + 0.22 * id) * lip);
			break;
		}
		shade = mix(0.50, 1.0, smoothstep(0.0, 0.26, -into));      // the shadow it throws on the one below
	}
	return got;
}

vec3 chitin(vec2 q, vec3 p, vec3 n) {
	float ridge = sn_noise(vec2(q.x * 0.55, q.y * 0.07));
	float pit = smoothstep(0.66, 0.80, sn_noise(q * 0.8 + 3.0));
	float cloud = sn_triplanar(p * 9.0, n);
	return vec3(ridge * 0.5 + 0.5 - pit * 0.35, 0.78 + 0.34 * cloud - pit * 0.22, 0.42 * (1.0 - pit));
}

// Rock breaks in plates: straight cracks between them, each lying a little
// higher or lower, paler or darker than the next. x = way to the crack, y = which plate.
vec2 plates(vec2 q) {
	q = q * vec2(0.062, 0.085) + (vec2(sn_noise(q * 0.11), sn_noise(q * 0.11 + 31.0)) - 0.5) * 0.28;
	vec2 cell = floor(q);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			float h = sn_hash(c);
			float d = length(c + 0.15 + 0.7 * vec2(h, sn_hash(c + 57.3)) - q);
			if (d < d1) { d2 = d1; d1 = d; id = h; }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec2(d2 - d1, id);
}

vec3 stone(vec2 q, vec2 pl, vec3 p, vec3 n) {
	float id = pl.y;
	float crack = (1.0 - smoothstep(0.015, 0.06, pl.x)) * smoothstep(0.30, 0.42, sn_noise(q * 0.09 + 4.0));
	float grain = sn_triplanar(p * 34.0, n);
	float pit = sn_triplanar(p * 15.0 + 3.0, n);
	float h = id * 0.35 + grain * 0.3 + pit * 0.35 - crack * 0.5;
	return vec3(h, (0.80 + 0.22 * id + 0.42 * (pit - 0.5) + 0.40 * (grain - 0.5)) * (1.0 - 0.45 * crack), 0.0);
}

vec3 bark(vec2 q) {
	float warp = sn_noise(q * vec2(0.12, 0.06)) * 3.0;
	float r = abs(sn_noise(vec2(q.x * 0.42 + warp, q.y * 0.075)) - 0.5) * 2.0;
	float cross_cut = smoothstep(0.78, 0.9, sn_noise(vec2(q.x * 0.35, q.y * 0.55 + warp)));
	float grain = sn_noise(vec2(q.x * 2.4, q.y * 0.3));
	float h = smoothstep(0.05, 0.42, r) * (1.0 - 0.6 * cross_cut);
	return vec3(h * 0.85 + grain * 0.15, mix(0.38, 1.12, h) * (0.88 + 0.24 * grain), 0.0);
}

vec3 horn(vec2 q) {
	float ring = sn_noise(vec2(q.x * 0.08, q.y * 0.45));
	float grain = sn_noise(vec2(q.x * 2.6, q.y * 0.11));
	float split = smoothstep(0.66, 0.86, sn_noise(vec2(q.x * 1.5 + 7.0, q.y * 0.16)));       // where it has split and worn
	float chip = smoothstep(0.70, 0.84, sn_noise(q * vec2(0.9, 0.7) + 40.0));
	return vec3(ring * 0.35 + grain * 0.5 - split * 0.35 - chip * 0.25 + 0.2, 0.72 + 0.20 * ring + 0.26 * grain - 0.24 * split + 0.16 * chip, 0.62 * (1.0 - 0.6 * split));
}

vec3 metal(vec3 p, vec3 n) {
	float cloud = sn_triplanar(p * 12.0, n);
	float pit = smoothstep(0.66, 0.80, sn_noise(p.xy * 30.0 + p.z * 19.0)) * 0.55;
	float scratch = smoothstep(0.80, 0.92, sn_noise(vec2(p.x * 95.0 + p.z * 70.0, p.y * 9.0)));
	return vec3(0.6 + cloud * 0.2 - pit * 0.4, 0.72 + 0.45 * cloud - 0.35 * pit + 0.25 * scratch, 1.0 - pit);
}

vec3 skin(vec2 q, vec3 p, vec3 n) {
	float fold = sn_triplanar(p * vec3(16.0, 30.0, 16.0), n);
	float pore = sn_noise(q * 1.2);
	return vec3(fold * 0.75 + pore * 0.25, 0.8 + 0.3 * fold + 0.1 * (pore - 0.5), 0.15);
}

vec3 slime(vec3 p, vec3 n) {
	float a = sn_triplanar(p * 5.0 + vec3(0.0, TIME * 0.12, 0.0), n);
	return vec3(a * 0.6, 0.78 + 0.4 * a, 0.55);
}

// One great scale of its own shape (beasts_mount.py snug): along = 0 at its root .. 1 at its lip.
vec3 plate(vec2 q, float along) {
	float grow = sn_noise(vec2(along * 15.0, q.x * 0.05));
	float grain = sn_noise(vec2(q.x * 1.7, q.y * 0.45)) * 0.6 + sn_noise(q * 3.1) * 0.4;
	float worn = smoothstep(0.70, 1.0, along) * smoothstep(0.45, 0.75, sn_noise(q * 0.9 + 11.0));
	return vec3(grow * 0.30 + grain * 0.45 - worn * 0.3 + 0.2, (0.80 + 0.16 * grow + 0.24 * grain) * mix(1.0, 1.25, worn), 0.55 * (0.6 + 0.7 * grow) * (1.0 - worn * 0.5));
}

// One feather: a shaft with barbs running out and up from it, here and there
// unzipped. across 0 .. 1 (the shaft at 0.5), along in metres from the quill.
vec3 feather(float across, float along, vec2 q) {
	float out_ = abs(across - 0.5) * 2.0;
	float shaft = 1.0 - smoothstep(0.05, 0.13, out_);
	float run = along * 210.0 - out_ * 7.0;                   // the barbs lean to the tip
	float barb = sn_noise(vec2(run * 1.3, out_ * 2.0 + floor(across * 2.0) * 7.0));
	float fine = abs(fract(run) - 0.5) * 2.0;
	float split = smoothstep(0.74, 0.84, sn_noise(vec2(run * 0.22, floor(across * 2.0) * 5.0 + 2.0))) * smoothstep(0.25, 0.8, out_);
	return vec3(0.35 + shaft * 0.6 + barb * 0.25 + fine * 0.12 - split * 0.5 - out_ * 0.15,
			(0.74 + 0.30 * barb + 0.14 * fine) * mix(1.0, 1.35, shaft) * (1.0 - 0.45 * split), 0.16 + 0.2 * barb);
}

// Saddle leather: pebbled, creased where it bends, polished pale where a knee has rubbed it.
vec3 leather(vec2 q, vec3 p, vec3 n, float near) {
	vec2 g = q * 2.6 + (vec2(sn_noise(q * 0.9), sn_noise(q * 0.9 + 17.0)) - 0.5) * 1.6;
	vec2 cell = floor(g);
	float d1 = 9.0;
	float d2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			float d = length(c + 0.5 + 0.38 * (vec2(sn_hash(c), sn_hash(c + 41.7)) * 2.0 - 1.0) - g);
			if (d < d1) { d2 = d1; d1 = d; } else { d2 = min(d2, d); }
		}
	}
	float pebble = mix(0.7, smoothstep(0.02, 0.34, d2 - d1), near);
	float worn = smoothstep(0.50, 0.74, sn_triplanar(p * 6.5 + 2.0, n));
	float crease = 1.0 - smoothstep(0.0, 0.055, abs(sn_noise(q * vec2(0.34, 0.15) + sn_noise(q * 0.4) * 0.8) - 0.5));
	crease *= smoothstep(0.45, 0.65, sn_noise(q * 0.12 + 8.0));
	float oil = sn_triplanar(p * 15.0 + 9.0, n);
	return vec3(pebble * 0.55 + 0.3 - crease * 0.5 + oil * 0.15, (0.70 + 0.30 * pebble) * (0.78 + 0.44 * oil) * mix(1.0, 1.32, worn) * (1.0 - 0.42 * crease), 0.20 + 0.16 * worn * (1.0 - crease));
}

// Woven wool: threads over and under, thicker and thinner as they were spun.
vec3 weave(vec2 q, vec3 p, vec3 n, float near) {
	vec2 g = q * 4.2 + (vec2(sn_noise(q * 0.5), sn_noise(q * 0.5 + 23.0)) - 0.5) * 0.9;
	vec2 f = fract(g) - 0.5;
	float over = mod(floor(g.x) + floor(g.y), 2.0);
	float h = mix(cos(f.x * 3.14159) * (1.0 - 0.5 * abs(f.y)), cos(f.y * 3.14159) * (1.0 - 0.5 * abs(f.x)), over);
	float spun = sn_noise(vec2(floor(g.x) * 3.7 + over * 11.0, g.y * 0.35)) * 0.5 + sn_noise(vec2(floor(g.y) * 5.1, g.x * 0.35 + 7.0)) * 0.5;
	h = mix(0.72, h, near);
	float fade = sn_triplanar(p * 4.0 + 6.0, n);
	return vec3(h, (0.58 + 0.50 * h) * (0.86 + 0.28 * spun) * (0.84 + 0.32 * fade), 0.03);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float kind = floor(v_code / 16.0);
	float mask = (v_code - kind * 16.0) / 15.0;
	vec3 an = vec3(v_face.z, sqrt(max(0.0, 1.0 - dot(v_face.zw, v_face.zw))), v_face.w);
	// Lay hair, scales and bark on whichever way the surface faces most. The
	// border wanders with a little noise so it never shows as a line.
	vec3 w = an + (sn_noise(v_obj.yz * 23.0 + v_obj.x * 17.0) - 0.5) * vec3(0.22, 0.0, -0.22);
	float limb = kind > 8.5 && kind < 12.5 ? 0.0 : step(0.5, v_face.y);
	vec2 q;               // across, along; one cell is about 1.6 cm at size 1
	if (w.y > max(w.x, w.z)) { q = v_obj.xz; }
	else if (w.x > w.z) { q = mix(vec2(v_obj.y * 0.89 + v_obj.z * 0.45, v_obj.z * 0.89 - v_obj.y * 0.45), v_obj.zy, limb); }
	else { q = v_obj.xy; }
	q *= 62.0;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(detail_end * 0.45, detail_end, dist);
	bool rock = kind > 3.5 && kind < 4.5;
	vec2 pl = (rock || mask > 0.03) && near > 0.01 ? plates(q) : vec2(1.0, 0.5);
	vec3 s = vec3(0.5, 1.0, 0.0);
	float depth = 0.004;
	if (near < 0.01) { s = vec3(0.5, 0.94, 0.1); }      // too far to see any of it
	else if (kind < 0.5) { s = skin(q, v_obj, an); depth = 0.004; }
	else if (kind < 1.5) { s = fur(q, 1.0 - smoothstep(4.0, 11.0, dist)); depth = 0.0085; s = mix(s, vec3(0.5 + (s.x - 0.5) * 0.25, mix(1.0, s.y, 0.35), 0.16 + s.z), sleek); }
	else if (kind < 2.5) { s = scales(q); depth = 0.011; }
	else if (kind < 3.5) { s = chitin(q, v_obj, an); depth = 0.007; }
	else if (kind < 4.5) { s = stone(q, pl, v_obj, an); depth = 0.013; }
	else if (kind < 5.5) { s = bark(q); depth = 0.016; }
	else if (kind < 6.5) { s = horn(vec2(v_obj.x + v_obj.z, v_face.y * fineness) * 62.0); depth = 0.004; }
	else if (kind < 7.5) { s = metal(v_obj, an); depth = 0.003; }
	else if (kind < 8.5) { s = slime(v_obj, an); depth = 0.02; }
	else if (kind < 9.5) { s = plate(q, v_face.y); depth = 0.005; }
	else if (kind < 10.5) { s = vec3(0.5, 1.0, 1.6); depth = 0.0; }
	else if (kind > 12.5) {
		float seen = 1.0 - smoothstep(0.10, 0.42, max(length(dFdx(v_obj)), length(dFdy(v_obj))) * 62.0 * (kind > 13.5 ? 4.2 : 2.6) * 0.5);      // threads finer than a dot melt together
		s = kind > 13.5 ? weave(q, v_obj, an, seen) : leather(q, v_obj, an, seen);
		depth = (kind > 13.5 ? 0.0040 : 0.0018) * seen;
	}
	else { s = feather(v_face.x, v_face.y * fineness, q); depth = 0.0035; }

	// Paint as black as this is a pupil or the inside of a mouth: it stays black.
	float pupil = 1.0 - smoothstep(0.0013, 0.0022, max(COLOR.r, max(COLOR.g, COLOR.b)));
	vec3 c = dark_floor(base_color.rgb * COLOR.rgb, mix(mix(0.085, 0.030, sheen.a), 0.006, pupil));
	c = mix(c, vec3(0.075, 0.072, 0.07) + 0.10 * dot(c, vec3(0.3333)), ash);
	c *= mix(1.0, s.y, 0.25 + 0.75 * near);
	float deep_in = kind > 10.5 && kind < 12.5 ? 1.0 : mix(0.42, 1.0, v_face.x);
	c *= mix(vec3(deep_in), vec3(1.0), vec3(0.14, 0.03, 0.0) * (1.0 - deep_in));      // creases go warm, not grey
	// Within arm's reach: pores, scratches and dust, finer than any of the above.
	float close = 1.0 - smoothstep(2.5, 7.0, dist);
	if (close > 0.01 && kind != 1.0 && kind != 10.0) {
		float pore = sn_noise(q * 5.5) * 0.6 + sn_noise(q * 13.0 + 3.0) * 0.4;
		c *= 1.0 + (pore - 0.5) * 0.34 * close;
		s.x += (pore - 0.5) * 0.09 * close;
		s.z *= 1.0 + (pore - 0.5) * 0.4 * close;
	}
	if (kind < 3.5 || (kind > 7.5 && (kind < 9.5 || kind > 10.5))) {
		// Nothing alive is one colour: warmer here, cooler there, paler where the sun
		// has been at it, darker underneath, and the road on its feet.
		float drift = sn_triplanar(v_obj * 2.3 + 5.0, an) - 0.5;
		float lum = dot(c, vec3(0.3, 0.6, 0.1));
		c *= vec3(1.0) + vec3(0.30, 0.04, -0.26) * drift;
		c *= 1.0 + 0.34 * (1.0 - 0.6 * sleek) * (sn_triplanar(v_obj * 5.5, an) - 0.5);
		vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		c *= mix(0.80, 1.08, smoothstep(-0.7, 0.7, up.y));
		float road = (kind > 8.5 ? 0.0 : v_face.y) * (1.0 - smoothstep(0.0, 0.26, v_obj.y + drift * 0.16));
		c = mix(c, vec3(0.115, 0.085, 0.058) * (0.55 + 0.9 * lum + 0.4 * s.x), road * 0.5 * (1.0 - ash));
	}
	v_paint = s.x;
	v_gloss = s.z * mix(0.35, 1.0, smoothstep(0.02, 0.30, dot(c, vec3(0.3, 0.6, 0.1))));      // black things glint less, or the glint is all one sees
	v_tight = kind > 13.5 ? 6.0 : kind > 12.5 ? 22.0 : kind > 10.5 ? 14.0 : kind > 9.5 ? 160.0 : kind > 8.5 ? 24.0 : kind > 7.5 ? 70.0 : kind > 6.5 ? 46.0 : kind > 5.5 ? 26.0 : kind > 1.5 ? 18.0 : 9.0;
	v_body = NORMAL;
	if (near > 0.01) {
		// Bump from the height's own screen slope.
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		float hs = s.x * depth * relief * near / fineness;
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 slope = sign(det) * (dFdx(hs) * r1 + dFdy(hs) * r2);
		slope *= smoothstep(0.05, 0.45, dot(NORMAL, VIEW));      // seen edge-on a hair is thinner than a pixel, and only flickers
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(slope, det));
	}
	vec3 emit = emission_color.rgb * emission_energy;
	if (burst > 0.001) {
		// Dying: the light breaks out along seams that widen and run together. What
		// lies between them stays stone, iron and shadow.
		vec3 bq = v_obj * 3.2;
		float seam = abs(sn_triplanar(bq, an) - 0.5);
		float where = smoothstep(0.38, 0.66, sn_triplanar(bq * 0.37 + 21.0, an) + 0.10 * burst);
		float open_to = 0.003 + 0.042 * burst * burst * where;
		float core = (1.0 - smoothstep(open_to * 0.3, open_to, seam)) * where;
		emit *= core * core * 1.2 + 0.16 * where * exp(-seam * 16.0) * burst;
		c *= 1.0 - 0.45 * burst * (1.0 - core);
	}
	if (mask > 0.03) {
		// Fire under the skin: it shows where the plates part, more in one place
		// than the next, white hot in the depth and dull red at the lip.
		float patch = smoothstep(0.50, 0.80, sn_triplanar(v_obj * 2.6 + 11.0, an) + 0.24 * (mask - 0.4));
		float deep = 1.0 - v_face.x;
		float width = 0.02 + 0.10 * mask * patch * patch;
		float open = (1.0 - smoothstep(width * 0.2, width, pl.x)) * patch;
		open = max(open, smoothstep(0.35, 0.9, deep) * patch * 0.8);
		float breath = 0.82 + 0.18 * sin(TIME * 1.7 + v_obj.y * 4.0 + pl.y * 6.0);
		vec3 hot = mix(crack_color.rgb * vec3(0.75, 0.30, 0.25), crack_color.rgb * 1.5 + vec3(0.12, 0.07, 0.0), open * open);
		emit += hot * open * heat * breath * near * (0.5 + mask);
		c *= 1.0 - 0.5 * open;
	}
	// A breath of light along the edge of dark hides. Lost in daylight; at night
	// it is what tells a black hound from black grass.
	emit += vec3(0.62, 0.78, 1.0) * 0.05 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) * exp(-9.0 * max(dot(COLOR.rgb * base_color.rgb, vec3(0.3, 0.6, 0.1)), 0.0));
	emit += moon_on_pale(base_color.rgb * COLOR.rgb, clamp(c, 0.0, 1.0), dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	emit += sheen.rgb * sheen.a * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.8) * (0.55 + 0.45 * s.x);
	emit += flare_color.rgb * flare * 0.45 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = emit;
}      // FIRST_PASS
}
