shader_type spatial;
// The Wall: monster bodies. One material for a whole animal: every part says
// what it is made of (fur, scale, shell, stone, bark, horn, metal, slime) in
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
// next, combed a little this way and that. Hairs are only lines inside a lock.
vec3 fur(vec2 q) {
	float sway = sn_noise(q * vec2(0.10, 0.045)) - 0.5;
	q.x += sway * 9.0 + sin(q.y * 0.21 + sway * 7.0) * 0.8;
	vec2 g = q * vec2(0.36, 0.115);
	float h = 0.0;
	float id = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 c = g + vec2(0.5, 0.5) * float(i);
		float col = floor(c.x);
		c.y += sn_hash(vec2(col, 7.0 + float(i))) * 3.0;
		float k = sn_hash(vec2(col, floor(c.y) + 31.0 * float(i)));
		vec2 f = vec2(fract(c.x) - 0.5, fract(c.y));
		float wide = mix(0.58, 0.05, f.y * f.y);              // pointed at the tip
		float lock = smoothstep(wide, wide * 0.3, abs(f.x + (k - 0.5) * 0.3 * f.y)) * smoothstep(0.0, 0.22, f.y) * (1.12 - 0.8 * f.y);
		if (lock > h) { h = lock; id = k; }
	}
	float hair = sn_noise(vec2(q.x * 2.6, q.y * 0.16));
	h = h * 0.72 + hair * 0.28;
	return vec3(h, mix(0.72, 1.08, smoothstep(0.12, 0.62, h)) * (0.92 + 0.16 * id), 0.05);
}

vec3 scales(vec2 q) {
	q *= vec2(0.5, 0.42);
	float row = floor(q.y);
	vec2 f = vec2(fract(q.x + 0.5 * mod(row, 2.0)) - 0.5, fract(q.y));
	float id = sn_hash(vec2(floor(q.x + 0.5 * mod(row, 2.0)), row));
	// Each scale lifts toward its tip and tucks under the row before it.
	float edge = f.y + 1.9 * f.x * f.x * f.y;
	float tip = smoothstep(1.02, 0.86, edge);
	float side = smoothstep(0.5, 0.36, abs(f.x));
	float h = (0.35 + 0.65 * f.y) * tip * side;
	return vec3(h, mix(0.5, 1.0, tip * side) * (0.9 + 0.22 * id), 0.35 * tip * side);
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
	float grain = sn_noise(vec2(q.x * 1.3, q.y * 0.09));
	return vec3(ring * 0.6 + grain * 0.4, 0.74 + 0.22 * ring + 0.2 * grain, 0.55);
}

vec3 metal(vec3 p, vec3 n) {
	float cloud = sn_triplanar(p * 12.0, n);
	float pit = smoothstep(0.62, 0.78, sn_noise(p.xy * 44.0 + p.z * 27.0));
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

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float kind = floor(v_code / 16.0);
	float mask = (v_code - kind * 16.0) / 15.0;
	vec3 an = vec3(v_face.z, sqrt(max(0.0, 1.0 - dot(v_face.zw, v_face.zw))), v_face.w);
	// Lay hair, scales and bark on whichever way the surface faces most. The
	// border wanders with a little noise so it never shows as a line.
	vec3 w = an + (sn_noise(v_obj.yz * 23.0 + v_obj.x * 17.0) - 0.5) * vec3(0.22, 0.0, -0.22);
	float limb = step(0.5, v_face.y);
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
	else if (kind < 1.5) { s = fur(q); depth = 0.016; }
	else if (kind < 2.5) { s = scales(q); depth = 0.008; }
	else if (kind < 3.5) { s = chitin(q, v_obj, an); depth = 0.007; }
	else if (kind < 4.5) { s = stone(q, pl, v_obj, an); depth = 0.013; }
	else if (kind < 5.5) { s = bark(q); depth = 0.016; }
	else if (kind < 6.5) { s = horn(vec2(v_obj.x + v_obj.z, v_face.y * fineness) * 62.0); depth = 0.004; }
	else if (kind < 7.5) { s = metal(v_obj, an); depth = 0.003; }
	else if (kind < 8.5) { s = slime(v_obj, an); depth = 0.02; }

	// Paint as black as this is a pupil or the inside of a mouth: it stays black.
	float pupil = 1.0 - smoothstep(0.0013, 0.0022, max(COLOR.r, max(COLOR.g, COLOR.b)));
	vec3 c = dark_floor(base_color.rgb * COLOR.rgb, mix(mix(0.085, 0.030, sheen.a), 0.006, pupil));
	c = mix(c, vec3(0.075, 0.072, 0.07) + 0.10 * dot(c, vec3(0.3333)), ash);
	c *= mix(1.0, s.y, 0.25 + 0.75 * near);
	c *= mix(0.42, 1.0, v_face.x);
	if (kind < 3.5 || kind > 7.5) {
		// Nothing alive is one colour: warmer here, cooler there, paler where the sun
		// has been at it, darker underneath, and the road on its feet.
		float drift = sn_triplanar(v_obj * 2.3 + 5.0, an) - 0.5;
		float lum = dot(c, vec3(0.3, 0.6, 0.1));
		c *= vec3(1.0) + vec3(0.30, 0.04, -0.26) * drift;
		c *= 1.0 + 0.34 * (sn_triplanar(v_obj * 5.5, an) - 0.5);
		vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		c *= mix(0.80, 1.08, smoothstep(-0.7, 0.7, up.y));
		float road = v_face.y * (1.0 - smoothstep(0.0, 0.26, v_obj.y + drift * 0.16));
		c = mix(c, vec3(0.115, 0.085, 0.058) * (0.55 + 0.9 * lum + 0.4 * s.x), road * 0.5 * (1.0 - ash));
	}
	v_paint = s.x;
	v_gloss = s.z * mix(0.35, 1.0, smoothstep(0.02, 0.30, dot(c, vec3(0.3, 0.6, 0.1))));      // black things glint less, or the glint is all one sees
	v_tight = kind > 7.5 ? 70.0 : kind > 6.5 ? 46.0 : kind > 5.5 ? 26.0 : kind > 1.5 ? 18.0 : 9.0;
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
