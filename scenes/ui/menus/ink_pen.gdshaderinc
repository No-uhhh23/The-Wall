// The hand that draws every map (ink_land, town_chart_ground): paper, ink, noise, and strokes down a slope.
// Before including it: float high(vec2 world, float lod), metres, and GRID, the metres between its samples.
const vec3 PAPER = vec3(0.855, 0.775, 0.615);
const vec3 INK = vec3(0.17, 0.115, 0.085);
const vec2 TO_SHADE = vec2(0.70, 0.71);      // the sun stands in the north-west

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 57.31)); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float rough(vec2 p) { return noise(p) * 0.55 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1 + 3.0) * 0.15; }

float over(float px) { return 1.0 - smoothstep(-0.7, 0.7, px); }      // covers where px < 0, soft over a pixel

// Strokes down the slopes, as an engraver lays them: short, along the fall of the land, heavier where it is steep
// and turned from the sun.
// `tall` draws the land that much steeper than it is.
float strokes(vec2 w, float cell, float tall) {
	vec2 q = w / cell, base = floor(q);
	float lod = log2(max(cell / GRID, 1.0)), e = max(cell * 0.7, GRID), ink = 0.0;
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
		vec2 id = base + vec2(float(i), float(j));
		vec2 r = hash2(id);
		vec2 c = id + 0.5 + (r - 0.5) * 0.55;
		vec2 at = c * cell;
		vec2 g = vec2(high(at + vec2(e, 0), lod) - high(at - vec2(e, 0), lod), high(at + vec2(0, e), lod) - high(at - vec2(0, e), lod)) / (2.0 * e);
		float s = length(g) * tall;
		vec2 down = -g * tall / max(s, 0.001);
		float shade = dot(down, TO_SHADE);
		float force = smoothstep(0.34, 1.05, s * (1.0 + 0.75 * shade) + (r.x - 0.5) * 0.16);
		if (force <= 0.0) continue;
		vec2 p = q - c;
		float along = dot(p, down), across = dot(p, vec2(-down.y, down.x));
		across += 0.05 * sin(along * 4.0 + r.y * 6.3);
		float reach = mix(0.28, 0.92, force) * (0.75 + 0.4 * r.y);
		float t = (along + reach) / (2.0 * reach);      // 0 at its upper end, where the pen is set down
		float wide = mix(0.035, 0.115, force) * (0.62 + 0.55 * shade) * (1.0 - 0.75 * clamp(t, 0.0, 1.0));
		float px = cell / mpp;
		ink = max(ink, over((abs(across) - wide) * px) * over((abs(along) - reach) * px) * min(1.0, 0.35 + force * 1.3));
	}
	return ink;
}

