// Lily's fountain: what its water surfaces, the pool's floor and the wet marble share.
// Needs style_noise.gdshaderinc before it. Times come from plant_wind.w, the
// garden's one clock, so light on the floor and waves above it agree.

// Bright lines of sunlight focused by the waves, wandering over whatever lies under them.
float garden_caustics(vec2 p, float t) {
	vec2 q = p * 3.1;
	vec2 i = q;
	float c = 1.0;
	for (int n = 0; n < 4; n++) {
		float s = t * 0.8 * (1.0 - 3.0 / float(n + 2));
		i = q + vec2(cos(s - i.x) + sin(s + i.y), sin(s - i.y) + cos(s + i.x));
		c += 1.0 / length(vec2(q.x / (sin(i.x + s) * 220.0 + 1e-3), q.y / (cos(i.y + s) * 220.0 + 1e-3)) + 1e-5) * 0.0;
		c += 0.012 / (abs(sin(i.x + s) * cos(i.y - s)) + 0.045);
	}
	return clamp(pow(max(c - 1.16, 0.0) * 1.9, 1.7), 0.0, 3.0);
}

// Value noise and its slope.
vec3 garden_noise_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = sn_hash(i);
	float b = sn_hash(i + vec2(1.0, 0.0));
	float c = sn_hash(i + vec2(0.0, 1.0));
	float d = sn_hash(i + vec2(1.0, 1.0));
	float k1 = b - a, k2 = c - a, k4 = a - b - c + d;
	return vec3(a + k1 * u.x + k2 * u.y + k4 * u.x * u.y, du * (vec2(k1, k2) + k4 * u.yx));
}
