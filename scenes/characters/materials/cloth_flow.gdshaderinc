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
//               hip_r.w > 0 = in the saddle: which block of ride_net is theirs, + 1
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

// Somebody in the saddle: skirts and capes are drawn through nets that ride_cloth.gd works out (weight, wind, the
// mount's stride, the true length of the cloth). Every rider has a block of rows in one picture.
global uniform sampler2D ride_net : filter_nearest, repeat_disable;
global uniform sampler2D ride_backs : filter_linear, repeat_enable;   // how far out every mount's back is, all round
const int RIDE_ROUND = 16;
const int RIDE_ROWS = 6;
const int RIDE_WIDE = 9;
const int RIDE_LONG = 8;
const int RIDE_BLOCK = 15;
const float RIDE_AHEAD = 0.7;
const float RIDE_REACH = 2.3;
const float RIDE_SLICES = 48.0;

vec4 ride_info(int slot, int k) {
	return texelFetch(ride_net, ivec2(k, slot * RIDE_BLOCK + RIDE_ROWS + RIDE_LONG), 0);
}

vec4 ride_spline(float t) {           // Catmull-Rom
	float t2 = t * t;
	float t3 = t2 * t;
	return 0.5 * vec4(-t3 + 2.0 * t2 - t, 3.0 * t3 - 5.0 * t2 + 2.0, -3.0 * t3 + 4.0 * t2 + t, t3 - t2);
}

vec4 ride_slope(float t) {
	float t2 = t * t;
	return 0.5 * vec4(-3.0 * t2 + 4.0 * t - 1.0, 9.0 * t2 - 10.0 * t, -9.0 * t2 + 8.0 * t + 1.0, 3.0 * t2 - 2.0 * t);
}

// The smooth surface through a net at (u, w) points; a is what the net keeps beside each point.
// (net_ names: every cloak shader that includes this has uniforms of its own, such as rows and deep, and only the real renderer minds a clash)
vec3 ride_surface(int slot, bool cape, float u, float w, out vec3 du, out vec3 dw, out float a) {
	int net_wide = cape ? RIDE_WIDE : RIDE_ROUND;
	int net_rows = cape ? RIDE_LONG : RIDE_ROWS;
	int net_top = slot * RIDE_BLOCK + (cape ? RIDE_ROWS : 0);
	float y = clamp(w, 0.0, float(net_rows - 1));
	int iu = cape ? clamp(int(floor(u)), 0, net_wide - 2) : int(floor(u));
	int iw = min(int(floor(y)), net_rows - 2);
	vec4 cu = ride_spline(u - float(iu));
	vec4 su = ride_slope(u - float(iu));
	vec4 cw = ride_spline(y - float(iw));
	vec4 sw = ride_slope(y - float(iw));
	int net_open = cape ? 99 : int(ride_info(slot, 11).x + 0.5);
	bool net_left = u - floor(u / 16.0) * 16.0 < 8.0;
	vec4 p = vec4(0.0);
	du = vec3(0.0);
	dw = vec3(0.0);
	for (int r = 0; r < 4; r++) {
		int net_row = net_top + clamp(iw + r - 1, 0, net_rows - 1);
		vec4 net_along = vec4(0.0);
		vec3 net_across = vec3(0.0);
		for (int c = 0; c < 4; c++) {
			int net_col = iu + c - 1;
			net_col = cape ? clamp(net_col, 0, net_wide - 1) : (net_col + net_wide) % net_wide;
			vec4 q;
			if (net_row - net_top >= net_open && (net_left ? net_col >= 8 && net_col < 11 : net_col <= 8 && net_col > 5)) {
				// beyond the edge of a coat that is open in front: straight on from its own side
				vec4 e = texelFetch(ride_net, ivec2(net_left ? 7 : 9, net_row), 0);
				vec4 f = texelFetch(ride_net, ivec2(net_left ? 6 : 10, net_row), 0);
				q = e + (e - f) * float(net_left ? net_col - 7 : 9 - net_col);
				q.w = e.w;
			} else {
				q = texelFetch(ride_net, ivec2(net_col, net_row), 0);
			}
			net_along += q * cu[c];
			net_across += q.xyz * su[c];
		}
		p += net_along * cw[r];
		du += net_across * cw[r];
		dw += net_along.xyz * sw[r];
	}
	a = p.w;
	return p.xyz + dw * clamp(w - y, 0.0, 0.3);
}

// Outside the mount, whatever else moved it: p in the garment's space.
vec3 ride_clear(int slot, bool on_chest, vec3 p, float gap) {
	int k = on_chest ? 4 : 1;
	vec4 a = ride_info(slot, k);
	vec4 b = ride_info(slot, k + 1);
	vec4 c = ride_info(slot, k + 2);
	vec4 v = vec4(p, 1.0);
	vec3 q = vec3(dot(a, v), dot(b, v), dot(c, v));
	float s = (q.z + RIDE_AHEAD) / RIDE_REACH;
	if (s <= 0.0 || s >= 1.0) {
		return p;
	}
	float high = float(textureSize(ride_backs, 0).y);
	float layer = ride_info(slot, 0).y;
	vec2 at = vec2(atan(q.x, q.y) / TAU + 0.5 / float(textureSize(ride_backs, 0).x), (layer * RIDE_SLICES + 0.5 + s * (RIDE_SLICES - 1.0)) / high);
	float out_to = textureLod(ride_backs, at, 0.0).r;
	float r = length(q.xy);
	if (out_to < 0.02 || r > out_to + gap) {
		return p;
	}
	vec2 d = q.xy * ((out_to + gap - r) / max(r, 0.001));
	return p + (a.xyz * d.x + b.xyz * d.y) / dot(a.xyz, a.xyz);
}

// kind: 0 loose (hair, tassels), 1 skirts and coats, 2 capes.
// free: metres of cloth hanging free at this point.
// uv: a class cloak's own, across and down; x < 0 for all other cloth.
void cloth_flow(inout vec3 v, inout vec3 n, float kind, float free, vec2 uv, mat4 model, float t) {
	if (kind < 0.5 && free < 0.002) {
		return;
	}
	vec3 up = kind < 0.5 ? vec3(0.0, 1.0, 0.0) : cloth_body.xyz;
	vec3 v_was = v;
	vec3 n_body = n;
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
		// In the saddle the net does this: a thigh that lies level would take the cloth at the belt out to the knee.
		bool sheet = uv.x >= 0.0;
		int slot = int(cloth_hip_r.w + 0.5) - 1;
		float seated = slot >= 0 && kind < 1.5 ? ride_info(slot, 0).z : 0.0;
		fl *= 1.0 - seated;
		fr *= 1.0 - seated;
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

		// In the saddle: through the rider's net.
		float ride = 0.0;
		float ride_thick = 0.0;
		vec3 ride_n = n;
		vec3 outward = to;
		if (slot >= 0) {
			vec4 info = ride_info(slot, 0);
			vec4 shape = ride_info(slot, 7);
			vec3 du;
			vec3 dw;
			float a;
			vec3 at;
			float thick;
			float fold_wide;         // metres of cloth to a fold
			float ph_r;
			float hang_on;
			if (kind > 1.5) {
				vec4 v4 = vec4(v_was, 1.0);      // back to where it was cut, however the chest leans
				vec3 cut = vec3(dot(ride_info(slot, 8), v4), dot(ride_info(slot, 9), v4), dot(ride_info(slot, 10), v4));
				vec2 q = sheet ? uv : vec2((atan(cut.x, cut.z) - shape.x) / max(shape.y - shape.x, 0.1), (shape.z - cut.y) / max(shape.w, 0.1));
				ride = info.w * smoothstep(0.12, 0.32, q.y);
				q *= vec2(float(RIDE_WIDE - 1), float(RIDE_LONG - 1));
				at = ride_surface(slot, true, q.x, q.y, du, dw, a);
				thick = sheet ? 0.0 : (dot(n, to) < 0.0 ? -0.003 : 0.003);
				ph_r = q.x * TAU * 0.75 + sin(q.x * 1.3 + 0.7) * 0.8;
				fold_wide = a / 0.75;
				hang_on = smoothstep(1.6, 4.0, q.y);
			} else {
				float round_at = atan(dot(rel, right), dot(rel, back)) / TAU * float(RIDE_ROUND);
				float down_at = dd / max(info.x, 0.05) * float(RIDE_ROWS - 1);
				ride = info.z * smoothstep(-0.07, 0.07, d);
				at = ride_surface(slot, false, round_at, down_at, du, dw, a);
				thick = max(clamp(ro - a, -0.030, 0.015) * 1.7 + 0.030, 0.002);
				thick -= dot(n, to) < 0.0 ? 0.014 : 0.0;      // the lining stays under the cloth where that bends upward      // what is worn over something else stays over it
				fold_wide = a * TAU / 9.0;
				ph_r = round_at / float(RIDE_ROUND) * TAU * 9.0 + sin(round_at / float(RIDE_ROUND) * TAU * 3.0 + 1.0) * 0.9;
				a *= TAU / float(RIDE_ROUND);
				hang_on = smoothstep(0.4, 2.5, down_at) * (1.0 - 0.85 * smoothstep(0.0, 0.7, -dot(rel, back) / max(ro, 0.01)));      // over the lap there are layers enough
			}
			// Pushed together it has cloth to spare: that goes into folds, no wider than what was cut.
			float full = clamp(length(du) / max(a, 0.001), 0.3, 1.0);
			float fold_deep = min(fold_wide * full / PI * sqrt(1.0 / full - 1.0), kind > 1.5 ? 0.024 * smoothstep(0.28, 0.62, full) : 0.016) * hang_on;      // a cloak pressed tight together lies in few soft folds, not in strings
			vec3 N = normalize(cross(dw, du));
			vec3 A = normalize(du);
			at += N * (thick + fold_deep * (1.0 + sin(ph_r)));
			float slope = fold_deep * cos(ph_r) * TAU / max(fold_wide * full, 0.02);
			vec3 flat_to = to - up * dot(to, up);
			flat_to /= max(length(flat_to), 1e-3);
			vec3 side_to = cross(up, flat_to);
			vec3 D = normalize(dw - A * dot(dw, A));
			N = cross(D, A);
			ride_thick = thick;
			ride_n = N * dot(n_body, flat_to) + A * dot(n_body, side_to) - D * dot(n_body, up);
			ride_n = normalize(ride_n - A * slope * 0.8 * dot(ride_n, N));
			v = mix(v, at, ride);
			outward = normalize(mix(to, N, ride));
		}

		// The belt stays put, unless a knee is drawn up against it (a roll).
		float on = smoothstep(-0.07, 0.02, d);
		float tuck = max(dot(cloth_knee_l.xyz - cloth_hip_l.xyz, up), dot(cloth_knee_r.xyz - cloth_hip_r.xyz, up));
		on = max(on, smoothstep(-0.05, 0.1, tuck) * smoothstep(0.0, 0.004, free)) * (1.0 - max(ride, seated));      // a net is clear of them already
		if (kind > 1.5) {
			v += cloth_clear(v, outward, up, cloth_hip_l.xyz, cloth_hip_r.xyz, 0.125, 0.125, gap, false) * (1.0 - ride);
		}

		// Twice: a folded leg pushes cloth off the shin into the thigh.
		for (int i = 0; i < 2; i++) {
			v += cloth_clear(v, outward, up, cloth_knee_l.xyz, cloth_ankle_l.xyz, 0.074, 0.062, gap, true) * on;
			v += cloth_clear(v, outward, up, cloth_knee_r.xyz, cloth_ankle_r.xyz, 0.074, 0.062, gap, true) * on;
			v += cloth_clear(v, outward, up, cloth_hip_l.xyz, cloth_knee_l.xyz, 0.098, 0.074, gap, false) * on;
			v += cloth_clear(v, outward, up, cloth_hip_r.xyz, cloth_knee_r.xyz, 0.098, 0.074, gap, false) * on;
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
		if (slot >= 0) {
			v = ride_clear(slot, sheet, v, (kind > 1.5 ? 0.050 : 0.008) + ride_thick);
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
