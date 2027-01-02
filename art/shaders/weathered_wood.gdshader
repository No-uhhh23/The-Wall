shader_type spatial;
// The Wall: wood that has stood outside for a lifetime (TownMesh.weather()). Rain has washed the soft wood out from
// between the rings, so the grain stands up in ridges; the sun has silvered it in patches; it has split along its length,
// gone black where water runs and stands, green where it stays damp, and brown shows through where hands and ropes rub.
// UV.x = metres along the grain (TownMesh.SOLID_WOOD added; each 64 m is another piece of wood), UV.y = metres across.
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

uniform vec3 core : source_color = vec3(0.35, 0.25, 0.17);      // the wood under the grey
uniform vec3 silver : source_color = vec3(0.50, 0.47, 0.42);
uniform vec3 black : source_color = vec3(0.085, 0.070, 0.058);
uniform vec3 algae : source_color = vec3(0.23, 0.255, 0.15);
uniform vec3 moss : source_color = vec3(0.16, 0.20, 0.06);
uniform vec3 mud : source_color = vec3(0.27, 0.205, 0.14);
uniform float age : hint_range(0.0, 1.0) = 1.0;
uniform vec4 paint : source_color = vec4(0.4, 0.12, 0.08, 0.0);  // a = how much of an old coat is left
instance uniform float ground_y = -1000.0;                      // what stands on this is muddy and mossy at the foot

varying vec3 v_w;
varying vec3 v_wn;
varying vec2 v_lies;            // UV without the thousands in it: a screen pixel is less than a number that size can tell apart
varying flat float v_id;
varying float v_end;

void vertex() {
	v_end = step(256.0, UV.y);      // the sawn end of a beam: Joinery lays it this far aside, its height shrunk to 0.3
	v_lies = vec2(UV.x > 4000.0 ? UV.x - 6144.0 : UV.x, UV.y - 512.0 * v_end);
	v_id = floor((v_lies.x + 16.0) / 64.0);
	v_lies.x -= v_id * 64.0;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float stain(vec2 p) {
	return sn_noise(p * 1.3 + 3.0) * 0.50 + sn_noise(p * 4.3 + 17.0) * 0.32 + sn_noise(p * 13.0) * 0.18;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float ends = step(0.5, v_end);
	float along = v_lies.x;
	float id = v_id;
	vec2 own = vec2(id * 7.31, id * 3.17);
	float pa = length(vec2(dFdx(v_lies.y), dFdy(v_lies.y)));
	float px = max(pa, 0.22 * length(vec2(dFdx(v_lies.x), dFdy(v_lies.x))));      // (along the grain everything is long: seen down its length a board was blurred for nothing)
	float near = 1.0 - smoothstep(0.004, 0.016, px);
	float fine = 1.0 - smoothstep(0.0012, 0.004, px);

	// a knot now and then, and the grain going round it
	float cell = floor(along / 0.9);
	float dice = sn_hash(vec2(cell + id * 13.0, 3.0));
	float has = step(0.45, dice);
	vec2 k = vec2(along - (cell + 0.25 + 0.5 * fract(dice * 17.0)) * 0.9, v_lies.y - 0.30 * fract(dice * 41.0));
	k.x *= 0.5;
	float kr = 0.012 + 0.016 * fract(dice * 71.0);
	float kd = length(k);
	float swirl = has * exp(-kd * kd / (kr * kr * 9.0));
	float across = v_lies.y + 0.035 * (sn_noise(vec2(along * 0.55, v_lies.y * 2.0) + own) - 0.5) + sign(k.y) * swirl * kr * 0.9;

	across += 0.010 * (sn_noise(vec2(along * 2.3, v_lies.y * 11.0) + own) - 0.5);      // no grain runs ruled

	// ridges and furrows
	float r1 = sn_noise(vec2(along * 1.7, across * 46.0) + own);
	float r2 = sn_noise(vec2(along * 4.6, across * 140.0) + own * 2.0);
	float r3 = sn_noise(vec2(along * 15.0, across * 420.0));
	float ridge = r1 * mix(0.34, 0.24, near) + 0.05 * near + mix(0.5, smoothstep(0.18, 0.82, r2), near) * 0.42 + mix(0.5, smoothstep(0.15, 0.85, r3), fine) * 0.24;
	// kept indoors the pores stay sharp: thin dark hairs along the grain, in bands where a year grew fast
	float kept = 1.0 - smoothstep(0.25, 0.45, age);
	float hair = smoothstep(0.56, 0.74, sn_noise(vec2(along * 5.5 + 9.0, across * 330.0) + own)) * smoothstep(0.30, 0.62, sn_noise(vec2(along * 1.1, across * 27.0) + own + 11.0));
	// and the years themselves: a board sawn off the side of a round log shows them as long nested tongues down its middle
	float heart = 0.10 + 0.12 * sn_hash(vec2(id, 21.0));
	float deep = 0.022 + 0.060 * sn_hash(vec2(id, 22.0)) + 0.050 * sn_noise(vec2(along * 0.62, 3.0) + own);
	float years = length(vec2(across + 0.004 * sn_noise(vec2(along * 3.1, across * 24.0) + own) - heart, deep)) * 175.0;
	float turn = fract(years);
	float year = smoothstep(0.25, 0.86, turn) * (1.0 - smoothstep(0.90, 1.0, turn));
	year = mix(0.36, year, 1.0 - smoothstep(0.16, 0.50, px * 175.0)) * (0.55 + 0.45 * sn_noise(vec2(along * 0.9, across * 15.0) + own + 70.0));
	ridge = mix(ridge, 0.5 + (r1 - 0.5) * 0.16 + (mix(0.5, r3, fine) - 0.5) * 0.14 + (0.34 - year) * 0.25, kept);
	float clear_ = 1.0 - smoothstep(0.0022, 0.0062, px);
	// what of it still stands up as relief: a ridge narrower than two pixels only breaks the face into little squares
	float b1 = 1.0 - smoothstep(0.0050, 0.0130, pa);
	float b2 = 1.0 - smoothstep(0.0014, 0.0042, pa);
	float b3 = 1.0 - smoothstep(0.0004, 0.0014, pa);
	float b4 = 1.0 - smoothstep(0.00015, 0.0005, pa);      // (the years lie 6 mm apart and end in a step; from farther than this they came out as the teeth of a comb)
	float stand = 0.5 + (r1 - 0.5) * 0.46 * b1 + (r2 - 0.5) * 0.37 * b2 + (r3 - 0.5) * 0.17 * b3;
	stand = mix(stand, 0.5 + (r1 - 0.5) * 0.16 * b1 + (r3 - 0.5) * 0.14 * b3 + (0.34 - year) * 0.16 * b4, kept);
	// splits: long, dark, opening and closing
	// (told in metres from the crack's own middle: where the noise lies flat a crack once spread into a soft black smear)
	float lie = sn_noise(vec2(along * 0.42, across * 11.0) + own + 20.0);
	float steep = abs(sn_noise(vec2(along * 0.42, across * 11.0 + 0.05) + own + 20.0) - lie) * 220.0;
	float line = abs(lie - 0.5) / max(steep, 7.0);
	float open_ = smoothstep(0.40, 0.75, sn_noise(vec2(along * 0.8, across * 4.0) + own + 60.0));
	float split = (1.0 - smoothstep(0.0011 * open_, 0.0011 * open_ + 0.0009 + px * 0.7, line)) * open_ * near;
	float line2 = abs(sn_noise(vec2(along * 1.2, across * 33.0) + own + 40.0) - 0.5);
	float cut = split;
	// out of doors every year's soft wood has opened: hairlines all along it, sharp however near one comes
	float check1 = 0.0;
	if (kept < 1.0 && near > 0.0) {
		float w1 = across * 64.0 + 0.5 * r1;
		float n1 = sn_noise(vec2(along * 0.9, w1) + own + 130.0);
		float m1 = abs(n1 - 0.5) / max(abs(sn_noise(vec2(along * 0.9, w1 + 0.06) + own + 130.0) - n1) * 1067.0, 22.0);
		float w2 = across * 210.0;
		float n2 = sn_noise(vec2(along * 2.6, w2) + own + 170.0);
		float m2 = abs(n2 - 0.5) / max(abs(sn_noise(vec2(along * 2.6, w2 + 0.06) + own + 170.0) - n2) * 3500.0, 90.0);
		float some = smoothstep(0.34, 0.60, sn_noise(vec2(along * 1.9, across * 21.0) + own + 150.0));
		check1 = (1.0 - smoothstep(0.0002, 0.0005 + px * 0.9, m1)) * (0.45 + 0.55 * some) * near;
		check1 = max(check1, (1.0 - smoothstep(0.0, 0.0002 + px * 0.9, m2)) * 0.55 * fine * (0.4 + 0.6 * r1));
		check1 *= 1.0 - kept;
	}
	split = max(split, (1.0 - smoothstep(0.0, 0.05, line2)) * 0.55 * smoothstep(0.5, 0.8, sn_noise(vec2(along * 1.7, across * 9.0) + 90.0)) * near);

	float drift = sn_fbm(v_w.xz * 0.55 + v_w.y * vec2(0.7, 0.45) + own);
	float spot = sn_fbm(v_w.xz * 2.3 + v_w.y * vec2(1.9, 1.3) + 7.0);
	float up = clamp(v_wn.y, 0.0, 1.0);

	vec3 c = core * (0.72 + 0.52 * ridge) * (0.72 + 0.56 * sn_hash(vec2(id, 9.0)));
	float grey = age * smoothstep(0.24, 0.62, drift * 0.75 + up * 0.22 + ridge * 0.35 - 0.08);
	c = mix(c, silver * (0.56 + 0.64 * ridge) * (0.74 + 0.44 * sn_hash(vec2(id, 5.0))), grey * 0.9);
	if (ends > 0.5) {      // years in arcs, checks running out from the heart, dirt beaten into the open pores
		vec2 e = vec2(v_lies.y - 0.02 - heart, mod(along / 0.3, 0.9) + 0.05 + deep);
		float ring = length(e) * 150.0 + 1.4 * sn_noise(e * 22.0 + own);
		float ringed = smoothstep(0.2, 0.9, fract(ring)) * (1.0 - smoothstep(0.9, 1.0, fract(ring)));
		ringed = mix(0.45, ringed, 1.0 - smoothstep(0.15, 0.45, px * 150.0));
		float pores = mix(0.5, sn_noise(e * vec2(520.0, 520.0) + own), fine);
		float check = abs(sn_noise(vec2(atan(e.x, e.y) * 14.0, length(e) * 2.0) + own) - 0.5);
		c = mix(core, silver, 0.55 * age) * (mix(0.84, 1.15, kept) - 0.34 * ringed + 0.09 * (pores - 0.5)) * (0.80 + 0.40 * sn_noise(e * 31.0 + own));
		c *= 1.0 - 0.75 * (1.0 - smoothstep(0.01, 0.045, check)) * near * smoothstep(0.35, 0.6, sn_noise(e * 17.0 + own * 1.7));
		stand = 0.5;
		check1 = 0.0;
		split = 0.0;
		cut = 0.0;
	}
	// an old coat of paint, hanging on where the wood is smooth
	float coat = paint.a * smoothstep(0.44, 0.52, spot * 0.65 + ridge * 0.25 + drift * 0.2) * (1.0 - split);
	c = mix(c, paint.rgb * (0.72 + 0.4 * drift) * (0.85 + 0.25 * ridge), coat);
	c *= mix(1.0, 1.05 - mix(0.46, 0.30, kept) * hair, clear_);      // out of doors these are open: rain has washed the pores out
	c *= mix(1.0, 0.96 + 0.08 * smoothstep(0.35, 0.65, r1), kept * near);
	if (kept > 0.0) {      // lived with for sixty years: smoke under the roof, grease where hands go, a floor scuffed pale where everybody walks and black where nobody does
		vec3 by = pow(abs(v_wn), vec3(5.0));      // laid flat on each face: taken slantwise through the room it lay on the walls in slanting beams
		by /= by.x + by.y + by.z;
		float blotch = by.x * stain(v_w.zy) + by.y * stain(v_w.xz) + by.z * stain(v_w.xy);
		float grease = 0.9 * smoothstep(0.50, 0.70, blotch);
		float smoke = smoothstep(0.1, 0.8, -v_wn.y);
		float walked = smoothstep(0.75, 0.95, v_wn.y);
		float lean_ = sn_hash(floor(v_w.xz * 3.0)) * 3.1416;
		vec2 way = vec2(cos(lean_), sin(lean_));
		float scratch = smoothstep(0.80, 0.90, sn_noise(vec2(dot(v_w.xz, way) * 9.0, dot(v_w.xz, vec2(-way.y, way.x)) * 260.0))) * smoothstep(0.45, 0.65, sn_noise(v_w.xz * 5.0 + 40.0)) * clear_;
		vec3 was = c;
		c = mix(c, vec3(dot(c, vec3(0.33, 0.50, 0.17))) * vec3(1.10, 1.0, 0.86), 0.34);
		c *= 1.0 - 0.42 * clamp(grease, 0.0, 1.0) - 0.16 * smoke;
		c = mix(c, was * vec3(1.16, 1.15, 1.16), walked * (1.0 - clamp(grease, 0.0, 1.0)) * 0.45 * smoothstep(0.40, 0.62, sn_noise(v_w.xz * 1.9 + 11.0)));
		c *= 1.0 + 0.55 * scratch * walked;
		c = mix(was, c, kept);
	}
	// water: runs down upright faces, stands on level ones
	// (by the nearer axis: a slant of the face times a thousand metres from the origin would put stripes on every uneven board)
	float sideways = smoothstep(0.42, 0.58, abs(v_wn.x) / (abs(v_wn.x) + abs(v_wn.z) + 1e-4));
	float runs = mix(sn_noise(vec2(v_w.x * 8.5 + 0.9 * spot, v_w.y * 0.8)), sn_noise(vec2(v_w.z * 8.5 + 31.0 + 0.9 * spot, v_w.y * 0.8)), sideways);
	float run = smoothstep(0.52, 0.80, runs * 0.7 + spot * 0.38) * (1.0 - up);
	run *= (0.15 + 0.85 * smoothstep(0.25, 0.75, sn_hash(vec2(id, 31.0)))) * smoothstep(0.30, 0.62, sn_noise(vec2(along * 1.3, across * 3.0) + own + 50.0));      // each board drinks it in its own way: one run down all of them looked thrown on by a lantern
	float pool = smoothstep(0.50, 0.68, spot) * up;
	c = mix(c, c * vec3(0.36, 0.34, 0.33), max(run * 0.72, pool) * 0.80 * age);
	// damp: a green film on the shaded side and underneath, moss in the furrows on top
	float low = 1.0 - smoothstep(0.05, 0.85 + 0.5 * drift, v_w.y - ground_y);
	low *= step(-900.0, ground_y);
	float damp = smoothstep(0.47, 0.70, drift * 0.8 + low * 0.35 + max(-v_wn.z, 0.0) * 0.10);
	c = mix(c, algae * (0.55 + 0.75 * ridge), damp * 0.55 * age);
	float tuft = smoothstep(0.60, 0.74, spot * 0.75 + up * 0.18 + low * 0.24 + (0.5 - ridge) * 0.35) * age;
	c = mix(c, moss * (0.6 + 0.8 * sn_noise(v_w.xz * 60.0 + v_w.y * 47.0)), tuft * 0.85);
	// lichen: pale crusts, out of doors only (laid flat on the face they grow on, or they smear into slanting streaks)
	vec2 face = mix(mix(v_w.xy, v_w.zy, step(0.5, sideways)), v_w.xz, step(0.6, abs(v_wn.y)));
	float crust = smoothstep(0.30, 0.50, age) * smoothstep(0.66, 0.74, sn_noise(face * 34.0 + 31.0) * 0.50 + sn_noise(face * 97.0) * 0.30 + sn_noise(face * 210.0 + 7.0) * 0.20) * smoothstep(0.5, 0.66, drift) * smoothstep(0.52, 0.66, sn_noise(face * 5.5 + 3.0));      // in colonies, not all over
	c = mix(c, vec3(0.27, 0.28, 0.22) * (0.7 + 0.5 * r2), crust * 0.45 * age * near);
	// mud up from the ground
	c = mix(c, mud * (0.65 + 0.55 * spot), smoothstep(0.35, 0.85, low * 0.95 + (spot - 0.5) * 0.7) * 0.85);
	// knots, splits
	float eye = has * (1.0 - smoothstep(kr * 0.55, kr, kd + (r2 - 0.5) * 0.008));
	c = mix(c, black * 1.5 + 0.10 * core * fract(kd * 330.0), eye * 0.85 * near);
	c = mix(c, c * 0.34, check1 * (0.35 + 0.65 * sn_hash(vec2(id, 13.0))));
	c = mix(c, black, split * mix(0.35, 0.92, smoothstep(0.25, 0.6, age)));      // (indoors it has never been wet and dried again: hair cracks)

	v_paint = spot;
	ALBEDO = clamp(c, 0.0, 1.0);
	float h = (stand * 0.010 + coat * 0.0015 - (cut * b2 + (split - cut) * b3) * 0.014 - eye * 0.003 * near + tuft * 0.006) * (0.35 + 0.65 * near);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a1 = cross(dy, NORMAL);
	vec3 a2 = cross(NORMAL, dx);
	float det = dot(dx, a1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * sn_tilt(dFdx(h) * a1 + dFdy(h) * a2, det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
