shader_type spatial;
// The Wall: a castle's flags in a wind that never stops (scripts/beyond/
// wind_flags.gd draws them all as one mesh). Loomed cloth in two dyes with the
// house's anchor in the middle, folds that run from the hoist to the fly, an end
// the wind has picked apart thread by thread.
//
// UV: x from the hoist (0) to the free end (1), y across. UV2: length and width
// in metres; the width below zero for a cloth that hangs on a wall (it only ever
// swings outward), the length below zero for plain cloth with nothing woven in. COLOR: the dye, and in a where it is in its swing.
// TANGENT: the way from the hoist to the free end. NORMAL: off the wall.
render_mode cull_disabled, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 salt : source_color = vec4(0.74, 0.70, 0.60, 1.0);
uniform vec4 storm : source_color = vec4(0.10, 0.16, 0.25, 1.0);
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying flat vec4 v_me;      // length, width, phase, on a wall
varying float v_fold;
varying float v_slope;

void vertex() {
	bool wall = UV2.y < 0.0;
	float len = abs(UV2.x);
	float wide = abs(UV2.y);
	float ph = COLOR.a * 6.2831 * 3.0;
	float u = UV.x;
	vec3 t = TANGENT.xyz;
	vec3 b = normalize(cross(NORMAL, t));
	float gust = 0.75 + 0.25 * sin(TIME * 0.61 + ph) + 0.15 * sin(TIME * 1.7 + ph * 2.0);
	float d;
	float du;
	float dv = 0.0;
	if (wall) {
		// pleats from the rod down, and rolls that run the whole length and crack at the foot;
		// the wall behind lets it out and never in
		float pl = 7.5 / max(wide, 0.7);
		float pleat = sin(UV.y * wide * pl + ph + 0.8 * sin(TIME * 2.1 + u * 3.0));
		float w1 = u * 7.5 - TIME * 7.4 + ph + UV.y * 1.1;
		float w2 = u * 15.0 - TIME * 12.6 + ph * 1.7 - UV.y * 1.6;
		float amp = 0.115 * len * gust;
		float env = u * (0.45 + 0.75 * u);
		float roll = 1.25 + sin(w1) + 0.42 * sin(w2);
		d = 0.05 * wide * (0.35 + u) * (1.0 + pleat) + amp * env * roll;
		du = 0.05 * wide * (1.0 + pleat) + amp * ((0.45 + 1.5 * u) * roll + env * (7.5 * cos(w1) + 6.3 * cos(w2)));
		dv = 0.05 * wide * (0.35 + u) * cos(UV.y * wide * pl + ph) * pl + amp * env * (1.1 * cos(w1) - 0.67 * cos(w2)) / wide;
		VERTEX += b * 0.045 * len * u * u * (sin(TIME * 2.9 + ph - u * 2.0) + 0.35 * sin(TIME * 7.4 + ph));
	} else {
		float a1 = u * 9.5 - TIME * 6.2 + ph + UV.y * 1.3;
		float a2 = u * 17.0 - TIME * 9.4 + ph * 1.7 - UV.y * 0.9;
		float amp = 0.095 * len * gust;
		float env = u * (1.4 - 0.4 * u);
		d = amp * env * (sin(a1) + 0.35 * sin(a2));
		du = amp * ((1.4 - 0.8 * u) * (sin(a1) + 0.35 * sin(a2)) + env * (9.5 * cos(a1) + 6.0 * cos(a2)));
		dv = amp * env * 1.3 * cos(a1) / wide;
		VERTEX += vec3(0.0, 1.0, 0.0) * 0.035 * len * u * u * sin(u * 6.0 - TIME * 3.9 + ph * 0.7);
	}
	VERTEX += NORMAL * d;
	v_fold = d / max(0.075 * len, 0.01);
	v_slope = du / len;
	NORMAL = normalize(NORMAL - t * du / len - b * dv);
	v_me = vec4(UV2.x, wide, COLOR.a, wall ? 1.0 : 0.0);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// The house's sign: an anchor whose arms are two seas breaking, in a circle
// of rope. p in -1..1, y down.
float anchor(vec2 p) {
	p.x = abs(p.x);
	float d = abs(length(p - vec2(0.0, -0.74)) - 0.15) - 0.05;
	d = min(d, seg(p, vec2(0.0, -0.58), vec2(0.0, 0.66)) - 0.075);
	d = min(d, seg(p, vec2(0.0, -0.36), vec2(0.40, -0.40)) - 0.06);
	vec2 q = p - vec2(0.0, 0.02);
	float arc = abs(length(q) - 0.66) - (0.09 - 0.05 * smoothstep(0.35, 0.66, q.x));
	d = min(d, max(arc, -q.y + 0.06));
	vec2 c = p - vec2(0.50, 0.04);                    // the crest, curling in
	float curl = abs(length(c) - 0.155) - 0.045;
	d = min(d, max(curl, c.y - 0.06));
	return d;
}

void fragment() {
	float len = abs(v_me.x);
	bool plain = v_me.x < 0.0;
	float wide = v_me.y;
	bool wall = v_me.w > 0.5;
	vec2 p = vec2(UV.x * len, (UV.y - 0.5) * wide);        // metres
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float id = v_me.z * 91.0;

	// its cut: a wall's banner ends in two tails, a streamer narrows to a fork
	float half_ = wall ? 0.5 * wide : 0.5 * wide * mix(1.0, 0.42, UV.x);
	float side = half_ - abs(p.y);
	float notch = wall ? 0.30 * wide : 0.9 * wide;
	float end = len - p.x - notch * max(1.0 - abs(p.y) / half_ * 1.25, 0.0);
	// threads let go one by one; the fly end has been eaten far in
	float thread = sn_noise(vec2(p.y * 190.0 + id, p.x * 5.0)) * 0.55 + sn_noise(vec2(p.y * 38.0 + id, p.x * 2.0)) * 0.45;
	float bite = sn_noise(vec2(p.y * 6.0 / max(wide, 0.5) + id, 3.0));
	float frayed = end - wide * (0.05 + 0.30 * bite * bite) * (0.35 + 0.65 * thread);
	float torn = sn_noise(vec2(p.x * 1.9 + id, p.y * 3.3)) + 0.16 * UV.x - 0.12 * thread;
	if (frayed < 0.0 || side < 0.012 * thread + 0.05 * smoothstep(0.62, 0.8, sn_noise(vec2(p.x * 2.2 + id, sign(p.y)))) || (torn > 0.90 && UV.x > 0.25)) {
		discard;
	}

	vec3 dye = COLOR.rgb;
	float pale = step(0.42, dot(dye, vec3(0.33)));
	vec3 other = mix(salt.rgb, storm.rgb, pale);
	vec3 c = dye;
	// a border woven in, and on a broad cloth a bar at the head
	float bw = 0.075 * wide;
	if (!plain) c = mix(c, other, (smoothstep(bw - px, bw + px, side) - smoothstep(bw * 1.7 - px, bw * 1.7 + px, side)) * 0.85);
	if (!plain && wide > 0.7 && len / wide < 6.0) {
		float r = wide * (wall ? 0.36 : 0.30);
		vec2 q = vec2(p.y, p.x - (wall ? len * 0.40 : len * 0.26)) / r;
		if (!wall) q = vec2(-q.y, q.x) * 1.15;           // upright on a streamer that lies along the wind
		if (!wall) q = vec2(q.x, q.y);
		q += (vec2(sn_noise(p * 9.0), sn_noise(p * 9.0 + 7.0)) - 0.5) * 0.05;
		float w = px / r;
		float d = anchor(q);
		c = mix(c, other, (1.0 - smoothstep(-w, w, d)) * (0.80 + 0.2 * sn_noise(p * 25.0)));
		float ring = abs(length(q) - 1.17) - 0.045 - 0.018 * sin(atan(q.y, q.x) * 34.0);
		c = mix(c, other, (1.0 - smoothstep(-w, w, ring)) * 0.8);
	}
	// yarn, bleaching, salt and soot
	float near = 1.0 - smoothstep(0.002, 0.008, px);
	float slub = sn_noise(vec2(p.x * 3.0, p.y * 150.0)) + sn_noise(vec2(p.x * 150.0 + 9.0, p.y * 3.0));
	c *= 1.0 + (slub - 1.0) * 0.26 * near;
	float bleach = sn_fbm(p * 0.8 + id);
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(c, mix(vec3(grey), c, 0.6) * 1.25 + 0.03, smoothstep(0.38, 0.7, bleach + 0.18 * UV.x) * 0.8);
	c *= 0.80 + 0.32 * sn_fbm(p * vec2(0.7, 2.6) + 4.0);
	c *= mix(0.72, 1.0, smoothstep(0.0, 0.06 * wide, side));
	c *= 0.90 + 0.12 * clamp(v_fold, -1.0, 1.0) - 0.26 * clamp(v_slope * 0.9, -0.7, 1.0);      // the rolls, light on top and dark below
	v_paint = bleach;
	ALBEDO = clamp(c, 0.0, 1.0);
	BACKLIGHT = c * 0.35;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
