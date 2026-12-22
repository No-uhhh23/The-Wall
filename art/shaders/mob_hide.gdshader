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
uniform vec4 base_color : source_color = vec4(1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform float relief : hint_range(0.0, 3.0) = 1.0;
// Finer relief for big bodies.
uniform float fineness = 1.0;
// Metres from the camera where the fine relief is gone.
uniform float detail_end = 26.0;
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
vec3 fur(vec2 q) {
	float clump = sn_noise(vec2(q.x * 0.30, q.y * 0.10));
	float bend = (clump - 0.5) * 2.4;
	float strand = sn_noise(vec2(q.x * 1.1 + bend, q.y * 0.13));
	float fine = sn_noise(vec2(q.x * 2.7 + bend * 1.6, q.y * 0.21 + 9.0));
	float h = clump * 0.45 + strand * 0.35 + fine * 0.2;
	return vec3(h, mix(0.62, 1.16, smoothstep(0.25, 0.72, h)), 0.0);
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
// higher or lower, paler or darker than the next.
vec3 stone(vec2 q, vec3 p, vec3 n) {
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
	float crack = (1.0 - smoothstep(0.015, 0.06, d2 - d1)) * step(0.35, sn_noise(q * 1.3 + 4.0));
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

void fragment() {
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
	vec3 s = vec3(0.5, 1.0, 0.0);
	float depth = 0.004;
	if (near < 0.01) { s = vec3(0.5, 0.94, 0.1); }      // too far to see any of it
	else if (kind < 0.5) { s = skin(q, v_obj, an); depth = 0.004; }
	else if (kind < 1.5) { s = fur(q); depth = 0.016; }
	else if (kind < 2.5) { s = scales(q); depth = 0.008; }
	else if (kind < 3.5) { s = chitin(q, v_obj, an); depth = 0.007; }
	else if (kind < 4.5) { s = stone(q, v_obj, an); depth = 0.013; }
	else if (kind < 5.5) { s = bark(q); depth = 0.016; }
	else if (kind < 6.5) { s = horn(vec2(v_obj.x + v_obj.z, v_face.y * fineness) * 62.0); depth = 0.004; }
	else if (kind < 7.5) { s = metal(v_obj, an); depth = 0.003; }
	else if (kind < 8.5) { s = slime(v_obj, an); depth = 0.02; }

	vec3 c = dark_floor(base_color.rgb * COLOR.rgb, 0.12);
	c = mix(c, vec3(0.075, 0.072, 0.07) + 0.10 * dot(c, vec3(0.3333)), ash);
	c *= mix(1.0, s.y, 0.25 + 0.75 * near);
	c *= mix(0.42, 1.0, v_face.x);
	v_paint = s.x;
	v_gloss = s.z;
	if (near > 0.01) {
		// Bump from the height's own screen slope.
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		float hs = s.x * depth * relief * near / fineness;
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 slope = sign(det) * (dFdx(hs) * r1 + dFdy(hs) * r2);
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(slope, det));
	}
	vec3 emit = emission_color.rgb * emission_energy;
	if (mask > 0.03) {
		// Glowing cracks: thin, branching, breathing.
		vec3 q = v_obj * 6.0;
		float a = sn_triplanar(q, an) - 0.5;
		float b = sn_triplanar(q * 1.9 + 7.3, an) - 0.5;
		float line = min(abs(a), abs(b) * 1.6);
		float width = mask * (0.012 + 0.012 * min(heat, 2.0));
		float crack = 1.0 - smoothstep(width * 0.45, width, line);
		float halo = (1.0 - smoothstep(width, width * 4.0, line)) * 0.18;
		emit += crack_color.rgb * (crack * 1.7 + halo) * heat * (0.85 + 0.15 * sin(TIME * 2.4 + v_obj.y * 5.0)) * mask;
	}
	// A breath of light along the edge of dark hides. Lost in daylight; at night
	// it is what tells a black hound from black grass.
	emit += vec3(0.62, 0.78, 1.0) * 0.14 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) * exp(-9.0 * dot(COLOR.rgb * base_color.rgb, vec3(0.3, 0.6, 0.1)));
	emit += moon_fill(c, dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	emit += flare_color.rgb * flare * 0.45 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = emit;
}
