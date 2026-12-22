// The chapel's glass: a road winding home through hills to a low sun, cut into
// pieces the way a glazier would. p: metres from the foot of the window's middle.
// seed: which window; tall: its height. Needs style_noise.

// The windows by number: height, half width, height of the head, 1 = a round one.
// 0..19 the small chapel's, 20 round, 30.. the cathedral's aisles, 50.. its high ones, 70.. its round end.
vec4 st_size(float n) {
	if (n < 19.5) return vec4(3.0, 0.475, 0.475, 0.0);
	if (n < 29.5) return vec4(1.2, 1.2, 0.0, 1.0);
	if (n < 39.5) return vec4(3.7, 0.80, 1.3, 0.0);
	if (n < 49.5) return vec4(3.4, 0.70, 1.2, 0.0);
	if (n < 69.5) return vec4(2.8, 0.80, 1.3, 0.0);
	return vec4(7.5, 0.60, 1.1, 0.0);
}

vec2 st_cell(vec2 i, float seed) {
	return i + 0.5 + 0.38 * (vec2(sn_hash(i + seed * 7.3), sn_hash(i.yx + seed * 3.1 + 40.0)) * 2.0 - 1.0);
}

// Nearest piece of glass: its middle (xy) and how far the lead beside it is (z).
vec3 st_pieces(vec2 q, float seed) {
	vec2 home = floor(q);
	vec2 best = vec2(0.0);
	float d0 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = st_cell(home + vec2(float(x), float(y)), seed);
		float d = length(c - q);
		if (d < d0) { d0 = d; best = c; }
	}
	float lead = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = st_cell(home + vec2(float(x), float(y)), seed);
		vec2 to = c - best;
		if (dot(to, to) > 0.001) lead = min(lead, dot(0.5 * (c + best) - q, normalize(to)));
	}
	return vec3(best, lead);
}

vec3 st_road(vec2 p, float seed, float tall) {
	float v = p.y / tall;
	float hue = fract(seed * 0.381);
	vec3 high = mix(vec3(0.05, 0.10, 0.52), vec3(0.24, 0.05, 0.46), hue);
	vec3 low = mix(vec3(0.95, 0.42, 0.10), vec3(0.85, 0.16, 0.18), fract(hue * 2.7));
	vec3 col = mix(low, high, smoothstep(0.42, 0.95, v));
	vec2 sun = vec2(0.10 * sin(seed * 2.0), tall * 0.72);
	float to = length(p - sun);
	float ray = step(0.5, fract(atan(p.y - sun.y, p.x - sun.x) / 6.2832 * 9.0 + seed * 0.3));
	col = mix(col, vec3(1.0, 0.62, 0.16), ray * 0.55 * smoothstep(0.9, 0.2, to));
	col = mix(col, vec3(1.0, 0.84, 0.34), step(to, 0.19));
	for (int k = 0; k < 4; k++) {      // hills, one before the other
		float f = float(k);
		float top = tall * (0.52 - f * 0.12) + 0.11 * sin(p.x * (4.0 + f) + seed * 1.7 + f * 2.1);
		vec3 hill = mix(vec3(0.16, 0.20, 0.55), vec3(0.04, 0.36, 0.16), f / 3.0);
		hill = mix(hill, vec3(0.05, 0.38, 0.42), 0.5 * fract(seed * 0.7 + f * 0.37));
		col = mix(col, hill, step(p.y, top));
	}
	float bend = 0.20 * sin(p.y * 4.2 + seed) * (1.0 - v);
	float wide = mix(0.15, 0.03, clamp(v / 0.52, 0.0, 1.0));
	col = mix(col, vec3(1.0, 0.90, 0.62), step(abs(p.x - bend), wide) * step(v, 0.52));
	return col;
}

// a round window: petals about an eye
vec4 st_rose(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2832;
	float lead = 1.0;
	vec3 col = vec3(1.0, 0.80, 0.30);
	float edge[4] = {0.24, 0.55, 0.92, 1.2};
	for (int k = 0; k < 4; k++) lead = min(lead, abs(r - edge[k]));
	float n = r < 0.55 ? 8.0 : (r < 0.92 ? 16.0 : 32.0);
	if (r > 0.24) {
		float s = a * n + (r < 0.55 ? 0.0 : 0.5);
		float k = mod(floor(s), n);
		lead = min(lead, min(fract(s), 1.0 - fract(s)) * 6.2832 * r / n);
		if (r < 0.55) col = mod(k, 2.0) < 1.0 ? vec3(0.80, 0.07, 0.08) : vec3(0.98, 0.52, 0.10);
		else if (r < 0.92) col = mod(k, 2.0) < 1.0 ? vec3(0.06, 0.14, 0.62) : vec3(0.10, 0.42, 0.60);
		else col = mod(k, 4.0) < 1.0 ? vec3(0.95, 0.72, 0.22) : (mod(k, 2.0) < 1.0 ? vec3(0.45, 0.08, 0.50) : vec3(0.06, 0.12, 0.45));
		if (r > 0.55 && r < 0.92) {      // a star in every petal
			vec2 q = vec2((fract(s) - 0.5) * 6.2832 * r / n, r - 0.74);
			float drop = length(q * vec2(1.0, 0.75)) - 0.068;
			lead = min(lead, abs(drop));
			if (drop < 0.0) col = vec3(1.0, 0.88, 0.55);
		}
	}
	return vec4(col, lead);
}
