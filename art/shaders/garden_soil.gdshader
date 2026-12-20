shader_type spatial;
// Dug earth for Lily's herb field (ApothecaryHome, and the mound under every
// plant). COLOR.r: 1 dug bed, 0 trodden path; COLOR.a fades the rim.
// Rich, dark, crumbly tilth: clods with lit tops and shaded cracks, crumbs,
// a few pale grits and bits of straw, damp darker hollows. The path is
// packed lighter earth.
varying vec3 w;
float hash(vec2 v) { return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 v) { return fract(sin(vec2(dot(v, vec2(127.1, 311.7)), dot(v, vec2(269.5, 183.3)))) * 43758.5453); }
float noise(vec2 v) {
	vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// distance to the nearest clod centre and to the crack between clods
vec2 cells(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float d1 = 8.0; float d2 = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = hash2(i + g) * 0.8 + 0.1;
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return vec2(d1, d2 - d1);
}
float height(vec2 p, float bed) {
	// loose tilth: lumps of every size heaped together, no tidy crack lines
	vec2 c = cells(p * 16.0 + noise(p * 5.0) * 0.8);
	vec2 c2 = cells(p * 41.0 + 7.3);
	float clod = (1.0 - c.x) * 0.6 + smoothstep(0.0, 0.25, c.y) * 0.15;
	float crumb = (1.0 - c2.x) * 0.35;
	return mix(noise(p * 30.0) * 0.3, clod * 0.7 + crumb + noise(p * 70.0) * 0.2, bed);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = noise(w.xz * 2.1) * 0.5 + noise(w.xz * 9.0) * 0.3 + noise(w.xz * 31.0) * 0.2;
	if (COLOR.a < 0.25 + n * 0.6) discard;
	float bed = smoothstep(0.3, 0.7, COLOR.r + (n - 0.5) * 0.5);
	float h = height(w.xz, bed);
	float e = 0.004;
	float hx = height(w.xz + vec2(e, 0.0), bed) - h;
	float hz = height(w.xz + vec2(0.0, e), bed) - h;
	// tilt the normal by the clods' slope (world x/z), so each one catches the light
	vec3 slope = (VIEW_MATRIX * vec4(hx / e, 0.0, hz / e, 0.0)).xyz * 0.035;
	NORMAL = normalize(NORMAL - slope);
	// tilth: dark chocolate, warmer on the clod tops, near black in the cracks and damp hollows
	float damp = smoothstep(0.35, 0.75, noise(w.xz * 0.9 + 3.0));
	vec3 deep = vec3(0.1, 0.066, 0.044);
	vec3 top = mix(vec3(0.22, 0.15, 0.1), vec3(0.28, 0.19, 0.12), noise(w.xz * 4.0));
	vec3 soil = mix(deep, top, smoothstep(0.15, 0.95, h));
	soil = mix(soil, soil * 0.68, damp * 0.6);
	// grits and pale stones, and the odd bit of straw
	vec2 g = w.xz * 70.0;
	float grit = step(0.965, hash(floor(g))) * step(length(fract(g) - 0.5), 0.33);
	soil = mix(soil, vec3(0.52, 0.47, 0.4), grit * 0.8);
	vec2 sp = w.xz * vec2(9.0, 40.0);
	float straw = step(0.992, hash(floor(sp))) * step(abs(fract(sp.y) - 0.5), 0.12);
	soil = mix(soil, vec3(0.62, 0.52, 0.3), straw);
	// the path: packed, lighter, flecked
	vec3 path = mix(vec3(0.3, 0.24, 0.17), vec3(0.42, 0.35, 0.26), n) * (0.85 + 0.3 * noise(w.xz * 18.0));
	path = mix(path, vec3(0.5, 0.46, 0.4), grit * 0.6);
	ALBEDO = mix(path, soil, bed);
	ROUGHNESS = mix(0.95, 0.88, damp * bed);
	SPECULAR = 0.15;
}
