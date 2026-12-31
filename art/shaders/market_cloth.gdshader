shader_type spatial;
// The Wall: the cloth of the market (MarketStall): awnings, throws, patches and
// counter cloths that have hung in the weather for years. Hand-loomed widths
// sewn side by side, stripes that wander, sun-bleached backs, water marks,
// dirt along the hem and a frayed edge.
//
// COLOR.rgb = the dye, COLOR.a = how far the nearest edge is (1 = 0.3 m or more).
// UV in metres: x across the cloth, y down it. UV.y also carries the style,
// 64 m for each: 0 plain, 1 broad stripes, 2 narrow pairs, 3 a patch (stitched
// round its edge), 4 checks, 5 a band above the hem, 6 a hide with the fur on
// (hairs run along y). Add 8 for a cloth laid over a table: only what hangs straight down stirs.
render_mode cull_disabled, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 undyed : source_color = vec4(0.80, 0.72, 0.56, 1.0);
uniform vec4 dirt : source_color = vec4(0.27, 0.20, 0.13, 1.0);
uniform float loom_width = 0.66;    // metres of cloth between two seams
uniform float flutter = 0.018;
uniform float bump = 1.0;
uniform float fresh : hint_range(0.0, 1.0) = 0.0;     // new cloth: no bleaching, no tide marks (kites, the sails of the mills)

uniform float soiled : hint_range(0.0, 1.0) = 0.0;     // years of use: mildew, rust, a foot trodden in the mud, holes and mends
uniform float billow = 0.0;         // cloth pegged to a line along its top edge, out in the wind: how much of the wind it takes
uniform vec3 billow_line = vec3(1.0, 0.0, 0.0);     // which way that line runs (level; the mesh itself is not turned)
global uniform vec4 plant_wind;     // xy = direction, z = strength
uniform float through : hint_range(0.0, 1.0) = 0.0;     // how much sun one side passes on to the other
#define TOON_THROUGH through

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_pos;

// How far the wind carries a point `down` metres under the line, `along` it: x = out of the cloth's plane, y = up.
// Each cloth (id) has gusts of its own; ripples run down it and break at the free hem.
vec2 billowed(float along, float down, float id) {
	float t = TIME;
	float gust = 0.5 + 0.30 * sin(t * 0.62 - along * 0.35 + id * 0.9) + 0.20 * sin(t * 1.37 + id * 2.3);
	float force = billow * clamp(plant_wind.z, 0.15, 1.8);
	float lean = force * (0.10 + 0.52 * gust * gust) * (0.8 + 0.2 * sin(along * 1.9 + t * 0.9 + id));
	float loose = down / (down + 0.9);
	float ripple = 0.13 * sin(down * 3.1 - t * 3.4 + along * 1.3 + id * 1.7) + 0.06 * sin(down * 5.3 - t * 5.6 - along * 3.7 + id * 4.1)
		+ 0.05 * sin(along * 5.1 + t * 2.3 + id * 3.0);
	float belly = 0.22 * gust * sin(clamp(down / 2.2, 0.0, 1.0) * PI);
	return vec2(down * sin(lean) + force * (ripple * loose * (0.45 + 0.55 * gust) + belly), down * (1.0 - cos(lean)));
}

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// only the free edge stirs, and only where it hangs: cloth lying flat on a table would dip into the wood
	float loose = (1.0 - COLOR.a) * (1.0 - COLOR.a);
	float flat_ = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
	loose *= UV.y >= 511.9 ? 1.0 - smoothstep(0.05, 0.2, flat_) : 1.0 - smoothstep(0.96, 0.985, flat_);
	if (billow > 0.0) {
		vec3 across = normalize(cross(billow_line, vec3(0.0, 1.0, 0.0)));
		float blow = dot(vec3(plant_wind.x, 0.0, plant_wind.y), across);
		across *= (blow < 0.0 ? -1.0 : 1.0) * max(abs(blow), 0.55);      // along the line it still finds a way in
		float along = dot(v_pos, billow_line);
		float down = mod(UV.y, 64.0);
		float id = floor(UV.x / 16.0);
		vec2 here = billowed(along, down, id);
		vec2 da = (billowed(along + 0.04, down, id) - here) / 0.04;
		vec2 dd = (billowed(along, down + 0.04, id) - here) / 0.04;
		vec3 n = cross(billow_line + across * da.x + vec3(0.0, da.y, 0.0), vec3(0.0, dd.y - 1.0, 0.0) + across * dd.x);
		vec3 flat_n = normalize(cross(billow_line, vec3(0.0, -1.0, 0.0)));
		float way = dot(NORMAL, flat_n) < 0.0 ? -1.0 : 1.0;
		NORMAL = normalize(normalize(n) * way + NORMAL - flat_n * way);      // with the folds it was sewn and hung with
		VERTEX += across * here.x + vec3(0.0, here.y, 0.0);
	}
	VERTEX += NORMAL * flutter * loose * (sin(TIME * 1.7 + v_pos.x * 2.1 + v_pos.z * 1.7) + 0.5 * sin(TIME * 3.1 + v_pos.x * 5.3 - v_pos.z * 4.0));
}

void fragment() {
	float style = floor(UV.y / 64.0 + 0.001);
	vec2 p = vec2(UV.x, UV.y - style * 64.0);
	style = mod(style, 8.0);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float edge = COLOR.a * 0.3;

	// the hem has come undone, thread by thread
	float thread = sn_noise(vec2(p.x * 210.0, p.y * 9.0)) * 0.6 + sn_noise(vec2(p.x * 34.0, p.y * 34.0)) * 0.4;
	float worn = 0.003 + 0.017 * smoothstep(0.35, 0.75, sn_noise(p * 2.6 + 5.0));
	if (soiled > 0.0) worn = mix(worn, 0.006 + 0.075 * smoothstep(0.52, 0.86, sn_noise(p * 3.1 + 15.0)), soiled);     // bites out of the hem
	if (edge < worn * thread * 1.6) {
		discard;
	}
	float hole = 0.0;
	if (soiled > 0.0) {
		hole = sn_noise(p * vec2(4.3, 3.6) + 77.0) + (thread - 0.5) * 0.09;
		if (hole > 1.045 - 0.10 * soiled) discard;
		hole = smoothstep(0.83, 0.93, hole) * soiled;
	}

	if (style == 6.0) {
		// guard hairs over dark underfur, lying in locks; the skin's rim is ragged
		vec2 f = vec2(p.x + (sn_noise(p * vec2(9.0, 6.0)) - 0.5) * 0.05, p.y);
		float hair = sn_noise(vec2(f.x * 330.0, f.y * 16.0));
		float lock_ = sn_noise(vec2(f.x * 62.0, f.y * 11.0 + 7.0));
		float tuft = sn_noise(vec2(f.x * 24.0, f.y * 7.0 + 3.0));
		if (edge < 0.004 + 0.034 * hair * lock_ + 0.012 * tuft) {
			discard;
		}
		float far = 1.0 - smoothstep(0.002, 0.008, px);
		float tone = 0.55 + 0.45 * lock_ + (hair - 0.5) * 0.7 * far + (tuft - 0.5) * 0.35;
		vec3 fur = COLOR.rgb * tone * (0.72 + 0.6 * sn_fbm(p * 3.0));
		fur = mix(fur, COLOR.rgb * 1.5 + 0.03, smoothstep(0.62, 0.95, hair * lock_ * 1.9) * 0.6 * far);
		fur *= 0.72 + 0.28 * smoothstep(0.0, 0.07, edge);
		v_paint = lock_;
		ALBEDO = clamp(fur, 0.0, 1.0);
		float fh = (hair * 0.0012 * far + lock_ * 0.006 + tuft * 0.010) * bump;
		vec3 fx = dFdx(VERTEX);
		vec3 fy = dFdy(VERTEX);
		vec3 a1 = cross(fy, NORMAL);
		vec3 a2 = cross(NORMAL, fx);
		float fd = dot(fx, a1);
		NORMAL = normalize(abs(fd) * NORMAL - sign(fd) * sn_tilt(dFdx(fh) * a1 + dFdy(fh) * a2, fd));
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else {
	// loomed cloth: slubby yarn both ways, and the weave itself up close
	float slub = sn_noise(vec2(p.x * 3.0, p.y * 150.0)) + sn_noise(vec2(p.x * 150.0 + 9.0, p.y * 3.0));
	float yarn_fade = 1.0 - smoothstep(0.002, 0.007, px);
	float weave = sin(p.x * 1500.0) * sin(p.y * 1500.0) * (1.0 - smoothstep(0.0006, 0.0018, px));

	// dye, taken up unevenly
	vec3 c = COLOR.rgb;
	float bleach = sn_fbm(p * 0.9 + 3.7);
	vec2 q = p + vec2(sn_noise(vec2(p.y * 1.7, 2.0)) - 0.5, 0.0) * 0.045;
	float cream = 0.0;
	if (style == 1.0) {
		float s = abs(fract(q.x / 0.44) - 0.5) * 2.0;
		cream = smoothstep(0.49, 0.53, s + (sn_noise(p * 60.0) - 0.5) * 0.03);
	} else if (style == 2.0) {
		float s = fract(q.x / 0.33);
		cream = smoothstep(0.02, 0.05, s) * (1.0 - smoothstep(0.12, 0.15, s)) + smoothstep(0.20, 0.23, s) * (1.0 - smoothstep(0.28, 0.31, s));
	} else if (style == 4.0) {
		vec2 s = step(0.5, fract(vec2(q.x, p.y) / 0.19));
		cream = (s.x + s.y) * 0.42;
	} else if (style == 5.0) {
		cream = smoothstep(0.075, 0.08, edge) * (1.0 - smoothstep(0.125, 0.13, edge)) + smoothstep(0.145, 0.15, edge) * (1.0 - smoothstep(0.16, 0.165, edge));
	}
	c = mix(c, undyed.rgb * (0.88 + 0.2 * bleach), clamp(cream, 0.0, 1.0) * mix(0.30, 0.50, bleach));     // stripes woven in, half gone

	// years of sun: whole patches gone pale and dusty
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 pale = mix(vec3(grey), c, 0.62) * 1.22 + 0.035;
	c = mix(c, pale, smoothstep(0.36, 0.72, bleach) * 0.75 * (1.0 - 0.85 * fresh));

	// loom widths sewn together: each took the dye its own way, a ridge of
	// folded cloth between them with the stitches showing
	float w = p.x / loom_width + 0.31;
	float strip = floor(w);
	float seam = abs(fract(w) - 0.5);
	seam = (0.5 - seam) * loom_width;
	float ridge = 0.0;
	if (style != 3.0) {
		c *= 0.90 + 0.2 * sn_hash(vec2(strip, 4.0));
		ridge = 1.0 - smoothstep(0.004, 0.011, seam);
		float st = step(0.45, fract(p.y / 0.026)) * (1.0 - smoothstep(0.0015, 0.0035, abs(seam - 0.016)));
		c *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.006, abs(seam - 0.011)));
		c = mix(c, undyed.rgb * 0.8, st * 0.55 * (1.0 - smoothstep(0.003, 0.008, px)));
	}

	// rain: tide marks round old puddles in the sag, grey-green where it stays damp
	float wet = sn_fbm(p * 1.35 + 11.0);
	float tide = smoothstep(0.55, 0.585, wet) * (1.0 - smoothstep(0.585, 0.67, wet));
	c = mix(c, dirt.rgb, tide * 0.34 * (1.0 - fresh));
	c = mix(c, vec3(0.20, 0.21, 0.13), smoothstep(0.64, 0.82, wet) * 0.42 * (1.0 - fresh));
	float spots = smoothstep(0.80, 0.90, sn_noise(p * 7.0 + 31.0)) * sn_noise(p * 40.0);
	c = mix(c, dirt.rgb, spots * 0.55 * (1.0 - fresh));

	// hands, smoke and mud along the edge; then the turned hem and its thread
	float low = 1.0 - smoothstep(0.0, 0.13 + 0.12 * sn_noise(p * 3.0), edge);
	c = mix(c, dirt.rgb, low * (0.18 + 0.42 * sn_fbm(p * vec2(5.0, 2.2))));
	float turn = smoothstep(0.024, 0.027, edge);
	c *= mix(0.84, 1.0, turn);
	float dash_u = fract((p.x + p.y) / (style == 3.0 ? 0.034 : 0.022));
	float stitch_at = style == 3.0 ? 0.017 : 0.031;
	float stitch = step(0.42, dash_u) * (1.0 - smoothstep(0.0022, 0.0045, abs(edge - stitch_at)));
	c = mix(c, style == 3.0 ? vec3(0.62, 0.52, 0.34) : undyed.rgb * 0.7, stitch * 0.85 * (1.0 - smoothstep(0.004, 0.012, px)));

	if (soiled > 0.0) {
		float cloud = sn_fbm(p * 0.8 + 5.0);
		float blot = sn_fbm(p * 2.9 + 19.0);
		c = mix(c, c * vec3(0.66, 0.58, 0.45), soiled * smoothstep(0.30, 0.66, cloud));                 // yellowed
		c = mix(c, vec3(0.20, 0.20, 0.145), soiled * 0.55 * smoothstep(0.50, 0.68, blot * 0.75 + cloud * 0.3));     // mildew
		c = mix(c, vec3(0.25, 0.12, 0.055), soiled * 0.6 * smoothstep(0.72, 0.86, sn_noise(vec2(p.x * 4.1, p.y * 0.9) + 3.0)) * smoothstep(0.35, 0.6, blot));      // rust ran down it
		c = mix(c, dirt.rgb * 1.15, soiled * 0.6 * (1.0 - smoothstep(0.02, 0.10 + 0.30 * cloud * blot * 2.0, edge)) * smoothstep(0.25, 0.6, blot + 0.12));
		c *= 1.0 - 0.45 * hole;
		// a mend or two: another cloth, big stitches
		for (int k = 0; k < 2; k++) {
			float id = floor(UV.x / 16.0) + float(k) * 0.37;
			vec2 at = vec2(floor(UV.x / 16.0) * 16.0 + 1.5 + 8.5 * sn_hash(vec2(id, 1.0)), 0.5 + 1.4 * sn_hash(vec2(id, 2.0)));
			vec2 half_ = vec2(0.12, 0.10) + 0.13 * vec2(sn_hash(vec2(id, 3.0)), sn_hash(vec2(id, 4.0)));
			float lean = (sn_hash(vec2(id, 6.0)) - 0.5) * 0.5;
			vec2 m = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * (p - at);
			vec2 e = half_ - abs(m) + 0.012 * (sn_noise(m * 17.0) - 0.5);
			float in_ = min(e.x, e.y);
			if (in_ > 0.0) {
				c = mix(vec3(0.33, 0.25, 0.165), vec3(0.24, 0.255, 0.26), step(0.5, sn_hash(vec2(id, 7.0)))) * (0.75 + 0.5 * blot);
				c *= 0.72 + 0.28 * smoothstep(0.0, 0.010, in_);
				float dash = step(0.5, fract((e.x < e.y ? m.y : m.x) / 0.045));
				c = mix(c, vec3(0.50, 0.44, 0.33), dash * (1.0 - smoothstep(0.003, 0.006, abs(in_ - 0.017))) * 0.8);
				ridge = max(ridge, 1.0 - smoothstep(0.0, 0.012, in_));
			}
		}
	}
	c *= 1.0 + (slub - 1.0) * 0.17 * yarn_fade + weave * 0.05;
	if (!FRONT_FACING) {
		c *= mix(vec3(0.74, 0.68, 0.62), vec3(0.96), fresh);     // smoke and lamp black underneath
	}
	float n = sn_fbm(p * 2.1 + 71.0);
	v_paint = n;
	c *= 0.92 + 0.16 * n;
	ALBEDO = clamp(c, 0.0, 1.0);

	// creases that never came out, seams and hem standing proud
	float crease = abs(sn_noise(p * vec2(3.1, 2.3) + 50.0) - 0.5) * 2.0;
	crease = 1.0 - smoothstep(0.0, 0.16, crease);
	float h = (sn_fbm(p * 4.3) * 0.016 + crease * 0.0035 * smoothstep(0.4, 0.7, bleach) + ridge * 0.004 - turn * 0.002 + slub * 0.0006 * yarn_fade) * bump;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * sn_tilt(dFdx(h) * r1 + dFdy(h) * r2, det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	}
}
