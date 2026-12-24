// Land round the two squares only (terrain_pbr with rim_beds > 0): where the new lakes meet the land (water lies at y = 0).
// c, n, rough: colour, world normal and roughness so far. p: world place. gn: the ground's own normal.
// nb, nm: wide and middling noise. wa, wb, wc: share of each of the twelve regions (4 a vec). snow: 0..1.

vec2 shingle_point(vec2 c) {
	return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5);
}

// Rounded stones, each of its own size, with room between them: xy = which way the surface leans,
// z = 0 between them to 1 on a crown, w = the stone's own number.
vec4 shingle(vec2 q) {
	vec2 i = floor(q);
	vec2 f = q - i;
	vec4 best = vec4(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 h = shingle_point(i + g);
		vec2 r = f - g - 0.15 - 0.7 * h;
		float id = fract(h.x * 91.7 + h.y * 37.3);
		// Longer than wide, turned any way, now and then a little square.
		float a = id * 6.2832;
		vec2 t = vec2(cos(a) * r.x + sin(a) * r.y, (cos(a) * r.y - sin(a) * r.x) * (1.1 + 0.6 * h.x));
		vec2 t2 = t * t;
		float d = sqrt(sqrt(dot(t2, t2) + t2.x * t2.y * 1.6)) / (0.30 + 0.34 * h.y * h.y + 0.06 * id);
		float crown = 1.0 - d * d * d;
		if (crown > best.z) best = vec4(r * d * 2.2, crown, id);
	}
	return best;
}

void rim_shore(inout vec3 c, inout vec3 n, inout float rough, vec3 p, vec3 gn, vec4 nb, vec4 nm, vec4 wa, vec4 wb, vec4 wc, float snow) {
	// The bank above: worn patches and tufts at several sizes, so its turf shows no rows.
	float bank = (1.0 - smoothstep(9.0, 22.0, p.y)) * smoothstep(0.6, 1.8, p.y) * (1.0 - snow) * (1.0 - clamp(wa.w, 0.0, 1.0));      // (sand has no turf to wear)
	if (bank > 0.0) {
		vec4 a = noise4(p.xz * mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) + p.y * vec2(0.6, -0.8), 67.0);
		vec4 b = noise4(p.zx + p.y * vec2(0.5, 0.7), 11.3);
		float l = dot(c, vec3(0.3, 0.6, 0.1));
		c = mix(c, vec3(0.23, 0.185, 0.135) * (0.40 + l * 1.5), smoothstep(0.52, 0.72, a.g * 0.5 + b.g * 0.5 + (0.97 - gn.y) * 1.2) * bank * 0.75);
		c *= mix(1.0, 0.62 + 0.76 * (a.r * 0.45 + b.r * 0.55), bank);
	}
	// Round Moon Lake the land lies white: dark stone comes through where it falls off, blown bare in streaks.
	float white = wc.y * (1.0 - smoothstep(45.0, 70.0, p.y)) * smoothstep(0.8, 2.5, p.y);
	if (white > 0.01) {
		vec4 a = noise4(p.xz * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)), 97.0);
		vec4 b = noise4(p.xz + p.y * vec2(0.7, -0.5), 13.0);
		vec4 d = noise4(p.zx + p.y * vec2(0.4, 0.8), 3.7);
		float show = smoothstep(0.50, 0.58, a.r * 0.35 + b.g * 0.42 + d.g * 0.23 + clamp(0.93 - gn.y, -0.04, 0.12) * 0.6) * white;
		vec3 stone = vec3(0.095, 0.092, 0.098) * mix(0.55, 1.45, b.b * 0.6 + a.r * 0.4);
		c = mix(c, stone, show * 0.9);
		n = normalize(n + vec3(b.r - 0.5, 0.0, b.b - 0.5) * 1.3 * show);
		c *= mix(1.0, 0.80 + 0.36 * a.b, white * (1.0 - show));
	}
	if (p.y > 4.5) return;
	float torn = (nm.g - 0.5) * 1.3 + (nm.b - 0.5) * 0.7;
	float y = p.y + torn;
	float beach = (1.0 - smoothstep(1.0, 2.1, y)) * smoothstep(0.62, 0.84, gn.y);
	if (beach > 0.01) {
		// Shingle: stones of the land behind, coarse on the storm ridge, fine where the waves sort it.
		float px = max(fwidth(p.x), fwidth(p.z));
		float dark = clamp(wb.y + wc.z + wc.w, 0.0, 1.0);
		vec3 stone = mix(vec3(0.245, 0.235, 0.22), vec3(0.085, 0.085, 0.092), dark);
		stone = mix(stone, vec3(0.36, 0.20, 0.13), clamp(wa.w, 0.0, 1.0) * 0.6);
		float fine_part = smoothstep(0.56, 0.40, nm.r * 0.6 + nb.b * 0.4 + clamp(p.y, 0.0, 1.0) * 0.12);
		vec3 bed = stone * mix(1.15, 0.85, nm.b);
		vec3 bn = gn;
		float close = 1.0 - smoothstep(0.03, 0.11, px);
		if (close > 0.0) {
			vec2 q = p.xz + (nm.rg - 0.5) * 0.3;
			vec4 big = shingle(q / 0.34);
			vec4 small = shingle(q / 0.115 + 31.0);
			// Small stones fill the gaps between the big ones, grit the gaps between those.
			vec4 s = big.z > 0.02 + step(big.w, fine_part * 0.9) ? big : small;
			float grit = smoothstep(0.0, 0.35, s.z);
			vec3 hue = mix(vec3(1.10, 0.98, 0.86), vec3(0.90, 0.98, 1.08), fract(s.w * 7.7));
			vec3 one = mix(stone * 0.62, stone * hue * mix(0.62, 1.38, fract(s.w * 3.3)) * mix(0.75, 1.05, s.z), grit);
			bed = mix(bed, one, close);
			bn = normalize(gn + vec3(s.x, 0.0, s.y) * grit * 1.1 * close);
		}
		// Coarse sand between the banks of stones.
		float sandy = smoothstep(0.46, 0.70, nb.g * 0.45 + nm.b * 0.55) * 0.8;
		bed = mix(bed, mix(c, stone * 1.35, 0.5), sandy);
		bn = normalize(mix(bn, n, sandy));
		c = mix(c, bed, beach);
		n = normalize(mix(n, bn, beach));
		// What the last storm left: a broken dark line of weed and twigs.
		float line = smoothstep(0.16, 0.04, abs(p.y + (nm.r - 0.5) * 0.7 - 0.85)) * smoothstep(0.45, 0.62, nm.a * 0.4 + nm.b * 0.6);
		c = mix(c, vec3(0.055, 0.045, 0.032), line * 0.7 * beach * (1.0 - snow));
	}
	vec4 mud = p.y < 0.6 ? noise4(p.xz * mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)), 19.0) : vec4(0.5);
	// Wet as far as the waves run up, and weed on what is always under water.
	// (not down a cliff: that is the rock beside a waterfall, not the bed of a lake)
	float lies = smoothstep(0.45, 0.75, gn.y);
	float wet = (1.0 - smoothstep(0.10, 0.48, p.y + (nm.b - 0.5) * 0.35)) * lies;
	c *= mix(1.0, 0.50, wet);
	rough = mix(rough, 0.42, wet);
	// Silt covers the stones where the water gets deeper.
	float silt = smoothstep(-0.4, -3.2, p.y + (mud.b - 0.5) * 1.6) * lies;
	c = mix(c, vec3(0.20, 0.185, 0.14) * mix(0.92, 1.06, mud.g), silt * 0.9);
	n = normalize(mix(n, gn, silt * 0.9));
	c = mix(c, c * vec3(0.72, 0.86, 0.52), smoothstep(-0.2, -1.6, p.y) * lies);
}
