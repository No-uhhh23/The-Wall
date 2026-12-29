// Cloth that flows: coat tails, robes, tabards, cloaks, tassels and loose hair
// swing with the body and the wind, ripple, lie over the legs instead of
// letting them through, and stop at the ground and at weapons on the back.
//
// ClothDriver (scripts/characters/anim/cloth_driver.gd) sets these in MODEL
// space (the skeleton's, the chest's for the class cloak, the head's for hair).
// Offsets are per metre of cloth hanging free.
//   cloth_sway  xyz how the upper cloth leans; w how strongly it ripples
//   cloth_hem   xyz how the hem leans (it lags the upper part); w opening out
//   cloth_body  xyz which way is up along the hips; w height of the floor
//   cloth_hip/knee/ankle_l/r  leg joints. hip_l.w 1 = keep clear of the body,
//               hip_r.w > 0 = astride a mount with flanks this far out (metres)
//               knee_l.w > 0 = on a bench: its back is this far behind the hips,
//               knee_r.w the height of its seat (world)
//               Lying on the ground: knee_l.w = minus how far it has settled, ankle_l.w and ankle_r.w = the ground's
//               normal (world x and z), cloth_body.w = the ground's distance along that normal.
//   cloth_strap_a/b  a weapon on the back, from a to b: a.w half its width,
//               b.w gap to keep. Cloaks pass under it. b.w < 0: the weapon is
//               at the hip; cloth passes between it and the body.
// tests/cloth_test.gd repeats this on the processor: change both together.

instance uniform vec4 cloth_sway = vec4(0.0);
instance uniform vec4 cloth_hem = vec4(0.0);
instance uniform vec4 cloth_body = vec4(0.0, 1.0, 0.0, -1000.0);
instance uniform vec4 cloth_hip_l = vec4(0.0);
instance uniform vec4 cloth_knee_l = vec4(0.0);
instance uniform vec4 cloth_ankle_l = vec4(0.0);
instance uniform vec4 cloth_hip_r = vec4(0.0);
instance uniform vec4 cloth_knee_r = vec4(0.0);
instance uniform vec4 cloth_ankle_r = vec4(0.0);
instance uniform vec4 cloth_strap_a = vec4(0.0);
instance uniform vec4 cloth_strap_b = vec4(0.0);

// How far p must go along `to` to lie outside the limb a-b (radius ra to rb,
// plus `gap`), as a tent: cloth beside the limb slopes down to it.
vec3 cloth_clear(vec3 p, vec3 to, vec3 up, vec3 a, vec3 b, float ra, float rb, float gap, bool shin) {
	vec3 ab = b - a;
	float len = max(length(ab), 1e-4);
	ab /= len;
	float t = dot(p - a, ab) / len;
	float along = dot(to, ab);
	vec3 o = to - ab * along;                       // straight off the limb
	// A level limb: over it, or under a thigh that points the other way.
	o += (up - ab * dot(up, ab)) * (shin ? abs(along) : along);
	o /= max(length(o), 1e-3);
	float r = mix(ra, rb, clamp(t, 0.0, 1.0)) + gap;
	vec3 d = p - (a + ab * clamp(t, 0.0, 1.0) * len);
	float h = dot(d, o);
	vec3 q = d - o * h;
	float wide = mix(2.4, 8.0, along * along);      // a heel kicked back lifts a broad fold
	float lat2 = dot(q, q) / (r * r * wide);
	float need = r * sqrt(max(1.0 - lat2, 0.0)) * 1.04 - h;
	// Cloth on the far side of the limb belongs there: only lift what is near.
	float on = 1.0 - smoothstep(1.1 / wide, 1.0, lat2);
	return o * max(need, 0.0) * on;
}

// Lying: how high cloth rests here over the limb a-b (heights along g, from the ground), falling off like a tent.
float cloth_over(vec3 p, vec3 g, vec3 a, vec3 b, float ra, float rb) {
	vec3 ab = b - a;
	vec3 flat_ab = ab - g * dot(ab, g);
	vec3 ap = p - a;
	float t = clamp(dot(ap - g * dot(ap, g), flat_ab) / max(dot(flat_ab, flat_ab), 1e-4), 0.0, 1.0);
	vec3 q = ap - ab * t;
	q -= g * dot(q, g);
	float r = mix(ra, rb, t);
	float x = length(q) / r;
	float top = x < 0.7 ? sqrt(1.0 - x * x) : 0.714 - (x - 0.7) * 0.98;
	return dot(a + ab * t - p, g) + r * top;      // against where p is now
}

// Where a leg has gone, `d` metres down from the hip, against hanging straight.
vec3 cloth_leg(vec3 hip, vec3 knee, vec3 ankle, vec3 up, float d, out vec3 dir) {
	vec3 a = knee - hip;
	vec3 b = ankle - knee;
	float la = max(length(a), 1e-3);
	a /= la;
	b /= max(length(b), 1e-3);
	dir = mix(a, b, smoothstep(la - 0.08, la + 0.08, d));
	return a * min(d, la) + b * max(d - la, 0.0) + up * d;
}

// Where cloth `len` metres below the hips lies on a mount: over the back of the
// saddle and the rump, or sliding off to one side and hanging down the flank. It
// keeps its length, so it falls in folds instead of spreading out flat.
//   ring  the cloth's place round the hips, level; to its direction, out
//   wide  the mount's half width. N, T: out of the cloth and along it, there
const float SADDLE_BACK = 0.24;   // the cantle, behind the hips
vec3 cloth_ride(vec3 ring, vec3 to, vec3 right, vec3 back, vec3 up, float len, float wide, float t, out vec3 N, out vec3 T, out float fold) {
	float sd = dot(to, right);
	float hand = sd < 0.0 ? -1.0 : 1.0;
	float off = abs(sd);
	float on = max(dot(to, back), 0.0);
	float shut = mix(1.0, min(0.20 / max(length(ring), 0.05), 1.0), smoothstep(0.0, 0.3, len));
	ring *= shut;                                         // the flare goes into the folds
	float aft = 0.34 * (1.0 - exp(-len * on / 0.34));     // bunched up behind the saddle
	float down = len * off * 0.92;
	float z = dot(ring, back) + aft;
	float c = abs(dot(ring, right)) + down;
	float a = min(c / wide, 1.42);
	float tail = max(c - 1.42 * wide, 0.0);
	float high = z - SADDLE_BACK;
	float top = -0.095 + 0.150 * exp(-high * high * 34.0) * (1.0 - smoothstep(0.13, 0.30, c));
	float y = top - wide * (1.0 - cos(a)) - tail * 0.98;
	float lies = smoothstep(-0.02, 0.05, y + len);        // 0 = still falling from the hips
	y = max(y, -len);
	N = normalize(mix(to, right * hand * sin(a) + up * cos(a), lies));
	T = normalize(mix(-up, back * on * exp(-len * on / 0.34) * 0.7 + (right * hand * cos(a) - up * sin(a)) * (off + 0.02), lies));
	float turn = atan(sd, dot(to, back));
	float fold_deep = 0.034 * smoothstep(0.06, 0.55, len) * (0.12 + 0.88 * smoothstep(0.35, 0.9, off));
	float wave = turn * 12.0 + sin(turn * 5.0 + 1.0) * 0.9 + sin(t * 1.7 + turn * 3.0) * 0.25;
	fold = fold_deep * 12.0 * cos(wave) / max(length(ring) + len * 0.45, 0.12);
	return right * hand * (wide * sin(a) + tail * 0.15) + back * z + up * y + N * fold_deep * (1.0 + sin(wave));
}

// kind: 0 loose (hair, tassels), 1 skirts and coats, 2 capes.
// free: metres of cloth hanging free at this point.
void cloth_flow(inout vec3 v, inout vec3 n, float kind, float free, mat4 model, float t) {
	if (kind < 0.5 && free < 0.002) {
		return;
	}
	vec3 up = kind < 0.5 ? vec3(0.0, 1.0, 0.0) : cloth_body.xyz;
	vec3 bend = cloth_hem.xyz - cloth_sway.xyz;
	vec3 s = cloth_sway.xyz * free + bend * free * free * 0.6;
	vec3 ds = cloth_sway.xyz + bend * free * 1.2;

	// Soft waves travelling down and round the cloth.
	float ph = v.x * 8.0 - v.z * 6.0 - v.y * 7.5;
	float w1 = ph - t * 3.1 + model[3].x * 0.6;
	float w2 = ph * 1.9 - v.x * 5.0 - t * 7.7;
	float amp = (0.030 * sin(w1) + 0.020 * cloth_sway.w * sin(w2)) * cloth_sway.w;
	// Outward, not along the normal: a lining's points the other way.
	vec3 off = kind < 0.5 ? n : normalize(vec3(v.x, 0.0, v.z) + vec3(0.0, 1e-4, 0.0));
	s += off * amp * free;
	ds += off * (amp + free * cloth_sway.w * (0.22 * cos(w1) + 0.28 * cloth_sway.w * cos(w2)));

	if (kind > 0.5 && cloth_hip_l.w > 0.5) {
		vec3 pc = (cloth_hip_l.xyz + cloth_hip_r.xyz) * 0.5;
		vec3 right = normalize(cloth_hip_r.xyz - cloth_hip_l.xyz);
		vec3 back = cross(right, up);
		vec3 rel = v - pc;
		float d = -dot(rel, up);
		rel += up * d;
		float ro = length(rel);
		vec3 to = kind > 1.5 ? rel + back * 0.35 : rel;
		to /= max(length(to), 1e-3);
		s += to * cloth_hem.w * free;
		float rest = max(ro - 0.10, 0.0);
		if (kind > 1.5) {
			// A cloak lies over the coat or skirt and gives way with it.
			float coat = 0.150 + 0.27 * max(d + 0.10, 0.0);
			v += to * max(coat - ro, 0.0) * smoothstep(-0.22, -0.06, d);
			rest = min(rest, coat - 0.12);
		}

		// Over the legs: where a leg has moved out past its slack, the cloth
		// lies along it and keeps its length.
		float side = dot(rel, right);
		float dd = max(d, 0.0);
		vec3 dl;
		vec3 dr;
		vec3 ml = cloth_leg(cloth_hip_l.xyz, cloth_knee_l.xyz, cloth_ankle_l.xyz, up, dd, dl);
		vec3 mr = cloth_leg(cloth_hip_r.xyz, cloth_knee_r.xyz, cloth_ankle_r.xyz, up, dd, dr);
		float fl = length(ml);
		float fr = length(mr);
		fl = fl < 1e-3 ? 0.0 : smoothstep(-0.2, 0.75, dot(ml, to) / fl) * max(fl - rest * 0.75, 0.0) / fl;
		fr = fr < 1e-3 ? 0.0 : smoothstep(-0.2, 0.75, dot(mr, to) / fr) * max(fr - rest * 0.75, 0.0) / fr;
		float wl = smoothstep(0.10, -0.07, side);
		float wr = smoothstep(-0.10, 0.07, side);
		float sum = max(wl + wr, 1.0);
		fl *= wl / sum;
		fr *= wr / sum;
		vec3 lay = ml * fl + mr * fr;
		ds += (dl + up) * fl + (dr + up) * fr;
		// Blown inward it meets the body.
		float inward = -dot(s, to);
		if (inward > 0.0) {
			float room = max(rest * (kind > 1.5 ? 0.4 : 0.8), 0.004);
			float keep = room * (1.0 - exp(-inward / room));
			s += to * (inward - keep);
			ds += to * max(-dot(ds, to), 0.0) * (1.0 - keep / inward);
		}
		v += s * (1.0 - 0.6 * clamp(fl + fr, 0.0, 1.0)) + lay;
		float gap = 0.006 + 0.10 * min(rest, 0.25) - (dot(n, to) < 0.0 ? 0.003 : 0.0);   // the lining stays inside
		gap += kind > 1.5 ? 0.03 : 0.0;

		// Astride: what hangs beside and behind lies over the mount.
		float ride = 0.0;
		vec3 ride_n = n;
		vec3 outward = to;
		if (cloth_hip_r.w > 0.0) {
			ride = smoothstep(-0.30, 0.20, dot(to, back)) * smoothstep(-0.04, 0.10, d);
			vec3 flat_to = to - up * dot(to, up);
			flat_to /= max(length(flat_to), 1e-3);
			vec3 N;
			vec3 T;
			float fold;
			vec3 at = pc + cloth_ride(rel, flat_to, right, back, up, dd, cloth_hip_r.w, t, N, T, fold) + up * max(-d, 0.0);
			vec3 lift = s * 0.55;
			lift -= N * min(dot(lift, N), 0.0);           // wind and speed lift it, never press it in
			at += lift * smoothstep(0.1, 0.6, dd) + N * (gap + 0.25 * min(rest, 0.35) * smoothstep(0.0, 0.2, dd) - (dot(n, to) < 0.0 ? 0.006 : 0.0));   // coat over skirt
			v = mix(v, at, ride);
			vec3 side_to = cross(up, flat_to);
			vec3 side_n = cross(N, T);
			ride_n = N * dot(n, flat_to) - T * dot(n, up) + side_n * dot(n, side_to) - side_n * fold * dot(n, flat_to);
			outward = normalize(mix(to, N, ride));
		}

		// The belt stays put, unless a knee is drawn up against it (a roll).
		float on = smoothstep(-0.07, 0.02, d);
		float tuck = max(dot(cloth_knee_l.xyz - cloth_hip_l.xyz, up), dot(cloth_knee_r.xyz - cloth_hip_r.xyz, up));
		on = max(on, smoothstep(-0.05, 0.1, tuck) * smoothstep(0.0, 0.004, free));
		if (kind > 1.5) {
			v += cloth_clear(v, outward, up, cloth_hip_l.xyz, cloth_hip_r.xyz, 0.125, 0.125, gap, false);
		}

		// Twice: a folded leg pushes cloth off the shin into the thigh.
		for (int i = 0; i < 2; i++) {
			v += cloth_clear(v, outward, up, cloth_knee_l.xyz, cloth_ankle_l.xyz, 0.074, 0.062, gap, true) * on;
			v += cloth_clear(v, outward, up, cloth_knee_r.xyz, cloth_ankle_r.xyz, 0.074, 0.062, gap, true) * on;
			v += cloth_clear(v, outward, up, cloth_hip_l.xyz, cloth_knee_l.xyz, 0.098, 0.074, gap, false) * on;
			v += cloth_clear(v, outward, up, cloth_hip_r.xyz, cloth_knee_r.xyz, 0.098, 0.074, gap, false) * on;
		}

		// Astride: over the back and flanks of the mount.
		if (cloth_hip_r.w > 0.0) {
			float R = cloth_hip_r.w + 0.015 + gap * 0.5;
			vec3 q = v - pc + up * (cloth_hip_r.w + 0.035);
			q -= back * dot(q, back);
			float l = length(q);
			vec3 o = q - up * min(dot(q, up), 0.0);
			v += o / max(length(o), 1e-3) * max(R - l, 0.0) * (1.0 - ride);
		}
		// Under the weapon on the back.
		if (cloth_strap_a.w > 0.0) {
			vec3 ab = cloth_strap_b.xyz - cloth_strap_a.xyz;
			float k = clamp(dot(v - cloth_strap_a.xyz, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
			vec3 q = v - (cloth_strap_a.xyz + ab * k);
			// b.w < 0: a weapon at the hip, so "out" is from the hips toward it.
			vec3 sd = back;
			float gate = kind > 1.5 ? 1.0 : smoothstep(0.3, 0.8, dot(to, back));
			if (cloth_strap_b.w < 0.0) {
				vec3 m = (cloth_strap_a.xyz + cloth_strap_b.xyz) * 0.5 - pc;
				m -= up * dot(m, up);
				sd = m / max(length(m), 1e-3);
				gate = smoothstep(0.1, 0.6, dot(to, sd));
			}
			float over = dot(q, sd) + abs(cloth_strap_b.w) + (dot(n, to) < 0.0 ? 0.004 : 0.0);
			float aside = length(q - sd * dot(q, sd));
			over -= max(aside - cloth_strap_a.w, 0.0) * 1.3;
			v -= sd * max(over, 0.0) * gate;
		}
		// On a bench: what hangs behind the hips lies on the seat, before its back.
		if (cloth_knee_l.w > 0.0) {
			float aft = dot(v - pc, back);
			float sunk = cloth_knee_r.w + 0.010 + gap * 0.3 - (model * vec4(v, 1.0)).y;
			v += vec3(model[0].y, model[1].y, model[2].y) * max(sunk, 0.0) * smoothstep(-0.10, 0.02, aft);
			v -= back * max(aft - cloth_knee_l.w + gap * 0.3, 0.0);
		}
		// Somebody lying: it settles over the body, and what is under the body lies flat on the ground.
		float down = -cloth_knee_l.w;
		if (down > 0.0) {
			vec3 N = vec3(cloth_ankle_l.w, 0.0, cloth_ankle_r.w);
			N.y = sqrt(max(1.0 - dot(N, N), 0.0));
			vec3 g = vec3(dot(model[0].xyz, N), dot(model[1].xyz, N), dot(model[2].xyz, N));
			float h = dot((model * vec4(v, 1.0)).xyz, N) - cloth_body.w;
			float thick = (kind > 1.5 ? 0.046 : 0.018) + (dot(n, to) < 0.0 ? 0.0 : 0.004);
			float under = (kind > 1.5 ? 0.006 : 0.014) + (dot(n, to) < 0.0 ? 0.004 : 0.0);
			float cover = -h;
			cover = max(cover, cloth_over(v, g, cloth_hip_l.xyz, cloth_knee_l.xyz, 0.105, 0.078));
			cover = max(cover, cloth_over(v, g, cloth_hip_r.xyz, cloth_knee_r.xyz, 0.105, 0.078));
			cover = max(cover, cloth_over(v, g, cloth_knee_l.xyz, cloth_ankle_l.xyz, 0.076, 0.064));
			cover = max(cover, cloth_over(v, g, cloth_knee_r.xyz, cloth_ankle_r.xyz, 0.076, 0.064));
			cover = max(cover, cloth_over(v, g, cloth_hip_l.xyz, cloth_hip_l.xyz + up * 0.42, 0.125, 0.120));
			cover = max(cover, cloth_over(v, g, cloth_hip_r.xyz, cloth_hip_r.xyz + up * 0.42, 0.125, 0.120));
			float lit = kind > 1.5 ? smoothstep(-0.35, 0.2, dot(back, g)) : smoothstep(-0.75, 0.0, dot(to, g));
			// Pressed together, not cut off: what lay outside stays outside.
			float top = h + cover + thick;
			float off_top = h - top;
			float most = off_top > 0.0 ? 0.045 : 0.012;
			float pressed = top + sign(off_top) * most * (1.0 - exp(-abs(off_top) * 0.7 / most));
			float rest_h = mix(under + 0.05 * max(h, 0.0), off_top > 0.0 ? pressed : mix(h, pressed, smoothstep(0.45, 0.85, dot(to, g))), lit);
			v += g * (max(rest_h, under) - h) * down * smoothstep(0.0, 0.12, free);
			n = normalize(mix(n, dot(n, to) < 0.0 ? -g : g, 0.55 * lit * down));
			return;
		}
		// On the ground it piles up instead of sinking in.
		float high = (model * vec4(v, 1.0)).y - cloth_body.w - 0.015 - gap * 0.3;
		if (high < 0.0) {
			v -= vec3(model[0].y, model[1].y, model[2].y) * high;
		}
		if (ride > 0.0) {
			vec3 bent = n + up * dot(ds, n) / max(1.0 - dot(ds, up), 0.35);
			n = normalize(mix(normalize(bent), normalize(ride_n), ride));
			return;
		}
	} else {
		v += s;
	}
	// Turn the light with the bend: cloth measured by `free`, hanging along -up.
	n = normalize(n + up * dot(ds, n) / max(1.0 - dot(ds, up), 0.35));
}
