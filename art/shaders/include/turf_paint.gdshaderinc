// The Wall: what grass ground looks like between and behind the real blades.
// Layers of thin strokes lying every which way, tussocks, clover, trodden
// earth and (under trees) fallen leaves, all in world space so nothing
// repeats and nothing is a flat wash of green. Needs style_noise first.

// One layer of blades lying along `a` (radians), bent by the offset `bend`.
// (Bend by shifting, never by turning: the plane is hundreds of metres wide.)
float tp_strokes(vec2 p, float a, vec2 bend) {
	vec2 d = vec2(cos(a), sin(a));
	p += bend;
	vec2 q = vec2(dot(p, vec2(-d.y, d.x)), dot(p, d));
	return sn_noise(vec2(q.x * 34.0, q.y * 4.2) + a * 31.0);
}

// Town lawn: pale dry sweeps, darker hollows. The blades use the same sums.
vec3 tp_lawn(vec2 xz, vec3 grass, vec3 pale, vec3 shade, out float patches, out float hollow) {
	patches = smoothstep(0.42, 0.72, sn_fbm(xz * 0.03 + 7.0));
	hollow = smoothstep(0.55, 0.8, sn_fbm(xz * 0.05 - 3.0));
	vec3 c = mix(grass, pale, patches * 0.55);
	c = mix(c, shade, hollow * 0.5);
	// a few metres across: greener, drier, browner
	float a = sn_noise(xz * 0.31 + 40.0);
	float b = sn_noise(xz * 0.83 - 12.0);
	c *= 0.86 + 0.28 * a;
	c = mix(c, c * vec3(1.18, 1.02, 0.78), smoothstep(0.55, 0.9, b) * 0.6);
	return c;
}

// Forest floor, d = 0 at the ring road, 1 at the Wall.
vec3 tp_forest(vec2 xz, float d, out float patches, out float bare) {
	patches = smoothstep(0.4, 0.75, sn_fbm(xz * 0.045 + 3.0));
	vec3 c = mix(vec3(0.085, 0.125, 0.040), vec3(0.170, 0.190, 0.065), patches);
	c = mix(c, vec3(0.045, 0.075, 0.045), clamp(d * 0.9, 0.0, 1.0));
	float a = sn_noise(xz * 0.27 + 11.0);
	c *= 0.8 + 0.4 * a;
	bare = smoothstep(0.50, 0.72, sn_fbm(xz * 0.13 - 8.0) + d * 0.16);
	return c;
}

// How far the Wallwood's floor has taken over here: 0 lawn, 1 forest floor.
// Tongues and islands over some ninety metres, so there is no line anywhere.
float tp_wood(vec2 xz) {
	float f = (-146.0 - xz.y) / 92.0;
	f += (sn_fbm(xz * 0.031 + 50.0) - 0.5) * 1.3 + (sn_noise(xz * 0.21 + 9.0) - 0.5) * 0.28;
	return smoothstep(0.18, 0.82, f) * (1.0 - smoothstep(-136.0, -112.0, xz.y));
}

// The ground from the town's lawn to the foot of the Wall, one painting.
// wood: tp_wood(), shade: hollows in the lawn, bare earth in the wood.
vec3 tp_turf(vec2 xz, vec3 grass, vec3 pale, vec3 dark, float wood, out float patches, out float shade) {
	float p2;
	float s2;
	vec3 c = tp_lawn(xz, grass, pale, dark, patches, shade);
	if (wood > 0.001) {
		vec3 f = tp_forest(xz, clamp((-196.0 - xz.y) / 104.0, 0.0, 1.0), p2, s2);
		c = mix(c, f, wood);
		patches = mix(patches, p2, wood);
		shade = mix(shade, s2, wood);
	}
	return c;
}

// Adds the close-up detail to base colour c. earth: soil colour, worn: 0..1
// how bare it is here, leaves: 0..1 how many lie about. dist: metres to the eye.
vec3 tp_detail(vec3 c, vec2 xz, vec3 earth, float worn, float leaves, float dist, out float hgt) {
	float near = 1.0 - smoothstep(5.0, 20.0, dist);
	float mid = 1.0 - smoothstep(30.0, 90.0, dist);
	float tus = sn_noise(xz * 2.3 + 5.0) * 0.6 + sn_noise(xz * 6.1 - 9.0) * 0.4;
	hgt = tus;
	c *= mix(1.0, 0.72 + 0.56 * tus, 0.35 + 0.45 * mid);
	if (near > 0.01) {
		vec2 sw = (vec2(sn_noise(xz * 2.1), sn_noise(xz * 2.1 + 31.0)) - 0.5) * 0.34;
		float s1 = tp_strokes(xz, 0.3, sw);
		float s2 = tp_strokes(xz * 1.13 + 3.0, 1.45, sw);
		float s3 = tp_strokes(xz * 0.9 - 7.0, 2.5, sw);
		float top = max(max(s1, s2 * 0.94), s3 * 0.9);
		float s = smoothstep(0.35, 0.92, top);
		hgt = mix(tus, s * 0.35 + tus * 0.4, near);
		vec3 blade = c * mix(0.60, 1.30, s);
		blade = mix(blade, blade * vec3(1.25, 1.12, 0.72), step(0.72, sn_noise(xz * 19.0)) * s * 0.6);
		c = mix(c, blade, near * (1.0 - worn * 0.75));
		// clover: round leaves in threes, in drifts
		float drift = smoothstep(0.60, 0.74, sn_fbm(xz * 0.22 + 60.0)) * (1.0 - worn);
		vec2 g = xz / 0.11;
		vec2 id = floor(g);
		float h1 = sn_hash(id + 3.7);
		vec2 o = fract(g) - 0.5 - (vec2(h1, sn_hash(id + 9.1)) - 0.5) * 0.35;
		float an = atan(o.y, o.x) + h1 * 6.28;
		float lobe = 0.20 + 0.15 * abs(cos(an * 1.5));
		float clo = (1.0 - smoothstep(lobe - 0.04, lobe, length(o))) * step(h1, drift * 0.85);
		c = mix(c, vec3(0.10, 0.20, 0.05) * (0.75 + 0.7 * h1) * (0.7 + length(o) * 1.4), clo * near * 0.85);
		hgt = mix(hgt, 0.95, clo * near);
	}
	// trodden through to the soil, with crumbs and small stones
	float crumb = sn_noise(xz * 14.0) * 0.6 + sn_noise(xz * 37.0) * 0.4;
	float w = smoothstep(0.35, 0.75, worn + (tus - 0.5) * 0.5 + (crumb - 0.5) * 0.45 * near);
	c = mix(c, earth * (0.62 + 0.75 * crumb), w);
	hgt = mix(hgt, crumb * 0.5, w);
	if (leaves > 0.01 && mid > 0.01) {
		for (int k = 0; k < 2; k++) {
			vec2 g = xz / (k == 0 ? 0.17 : 0.26) + float(k) * 13.7;
			vec2 id = floor(g);
			float h1 = sn_hash(id + 1.3);
			float h2 = sn_hash(id + 8.9);
			float h3 = sn_hash(id + 15.1);
			vec2 o = fract(g) - 0.5 - (vec2(h2, h3) - 0.5) * 0.4;
			float an = h1 * 6.28;
			o = vec2(o.x * cos(an) + o.y * sin(an), -o.x * sin(an) + o.y * cos(an));
			o.y += o.x * o.x * 0.7 * (h2 - 0.5);
			float body = abs(o.y) / max(0.15 * (1.0 - pow(abs(o.x) / 0.31, 2.0)), 0.001);
			float in_leaf = step(abs(o.x), 0.31) * (1.0 - smoothstep(0.8, 1.0, body)) * step(h3, leaves * 0.75);
			vec3 lc = mix(vec3(0.30, 0.15, 0.045), vec3(0.22, 0.075, 0.03), step(0.55, h1));
			lc = mix(lc, vec3(0.105, 0.065, 0.035), step(0.55, h2));
			lc = mix(lc, vec3(0.42, 0.29, 0.06), step(0.86, h3 + h1 * 0.2));
			lc *= 0.75 + 0.5 * h2;
			lc *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.14, body));   // the rib
			c = mix(c, lc, in_leaf * mid);
			hgt = mix(hgt, 1.0 - body * 0.2, in_leaf * mid);
		}
	}
	return c;
}
