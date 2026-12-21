// The Wall: what grass ground looks like between and behind the real blades.
// A painted sward of blades lying every which way, tussocks, clover, trodden
// earth and (under trees) fallen leaves, all in world space so nothing
// repeats and nothing is a flat wash of green. Needs style_noise first.

// Lawn seen from above, painted by tools/gen_sward.py (project.godot,
// [shader_globals]): R light, G height, B a random number per blade.
global uniform sampler2D turf_sward : filter_linear_mipmap, repeat_enable;

const float TP_SWARD_SIZE = 2.3;   // metres across the picture

// One cell's own view of that picture: shifted, turned and sometimes mirrored.
vec4 tp_sward_cell(vec2 cell, vec2 p, vec2 dx, vec2 dy) {
	float h = sn_hash(cell + 0.37);
	float a = h * 6.2832;
	float f = sn_hash(cell + 7.7) < 0.5 ? -1.0 : 1.0;
	mat2 r = mat2(vec2(cos(a) * f, sin(a) * f), vec2(-sin(a), cos(a)));
	vec2 o = vec2(sn_hash(cell + 13.1), sn_hash(cell + 29.3));
	return textureGrad(turf_sward, r * p / TP_SWARD_SIZE + o, r * dx / TP_SWARD_SIZE, r * dy / TP_SWARD_SIZE);
}

// The picture without its repeat: the land is cut into triangles about a
// metre wide, each corner shows its own view, and where two meet the taller
// blades win, so the join runs along blades instead of blurring them.
vec3 tp_sward(vec2 xz) {
	vec2 dx = dFdx(xz);
	vec2 dy = dFdy(xz);
	vec2 q = xz / 1.4;
	vec2 sk = vec2(q.x - q.y * 0.57735, q.y * 1.1547);
	vec2 i = floor(sk);
	vec3 f = vec3(fract(sk), 0.0);
	f.z = 1.0 - f.x - f.y;
	float s = step(0.0, -f.z);
	float t = 2.0 * s - 1.0;
	vec3 w = vec3(-f.z * t, s - f.y * t, s - f.x * t);
	// A corner this far off could not show anyway: most pixels read one or two.
	float need = max(max(w.x, w.y), w.z) * 0.42;
	vec4 a = w.x > need ? tp_sward_cell(i + vec2(s), xz, dx, dy) : vec4(0.0);
	vec4 b = w.y > need ? tp_sward_cell(i + vec2(s, 1.0 - s), xz, dx, dy) : vec4(0.0);
	vec4 c = w.z > need ? tp_sward_cell(i + vec2(1.0 - s, s), xz, dx, dy) : vec4(0.0);
	vec3 k = max(w - need, 0.0) * (0.15 + vec3(a.g, b.g, c.g));
	k = pow(k / max(max(k.x, k.y), k.z), vec3(4.0));
	return (a.rgb * k.x + b.rgb * k.y + c.rgb * k.z) / (k.x + k.y + k.z);
}

// Every blade its own plant: n (0..1) picks blue-green, yellow-green or straw.
vec3 tp_blade_hue(vec3 c, float n) {
	c *= mix(vec3(0.80, 0.97, 0.94), vec3(1.16, 1.05, 0.84), smoothstep(0.1, 0.75, n));
	return mix(c, c * vec3(1.32, 1.12, 0.86), smoothstep(0.90, 0.93, n));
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
	float seen = 1.0 - smoothstep(16.0, 42.0, dist);   // past that it is one tone anyway
	if (seen > 0.01) {
		vec3 sw = tp_sward(xz);
		hgt = mix(tus, sw.g * 0.75 + tus * 0.25, near);
		vec3 blade = tp_blade_hue(c, sw.b) * mix(0.12, 2.15, sw.r);
		c = mix(c, blade, seen * (1.0 - worn * 0.6));
	}
	if (near > 0.01) {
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
