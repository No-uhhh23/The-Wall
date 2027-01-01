// The flags of the landing and the signs cut into them (sign_terrace.gdshader, and sign_mirror.gdshader over its pools).
// x: distance to the joint, y: chance of this flag
vec2 flags(vec2 p) {
	float row = floor((p.y + 20.0) / 1.25);
	float u = (p.x + 40.0 + mod(row, 2.0) * 0.9 + sin(row * 5.0) * 0.3) / 1.8;
	float chance = sn_hash(vec2(floor(u), row));
	u = fract(u);
	float v = fract((p.y + 20.0) / 1.25);
	float edge = min(min(u, 1.0 - u) * 1.8, min(v, 1.0 - v) * 1.25);
	edge += (sn_noise(p * 3.1) - 0.5) * 0.07 + (sn_noise(p * 11.0) - 0.5) * 0.035;      // chipped
	return vec2(edge, chance);
}

float groove(float d, float w) { return 1.0 - smoothstep(w * 0.45, w, abs(d)); }

// One ring of signs, cut round the place where the traveller comes to stand.
float carving(vec2 p) {
	const float S = 2.05;
	vec2 c = (p - vec2(-1.44, 2.20)) * S;
	float r = length(c);
	float th = atan(c.y, c.x);
	float worn = 0.75 + 0.5 * sn_noise(p * 2.9 + 3.0);      // thinner here, deeper there
	float cut = max(max(groove(r - 4.35, 0.066 * worn), groove(r - 4.12, 0.030 * worn)), max(groove(r - 3.05, 0.058 * worn), groove(r - 2.86, 0.026 * worn)));
	float k = th / 6.2831853 * 18.0;
	float i = floor(k);
	vec2 q = vec2((k - i - 0.5) * 6.2831853 / 18.0 * 3.58, r - 3.58);
	int n = int(mod(i * 5.0, 7.0));
	float t = float[7](0.0, 0.8, -0.7, 1.4, 0.3, -1.2, 0.6)[n];
	float stroke = q.x * cos(t) + q.y * sin(t);
	float sign_ = max(groove(stroke, 0.050 * worn), max(groove(length(q * vec2(1.3, 1.0)) - 0.23, 0.046 * worn), groove(stroke - 0.19, 0.032) * step(3.0, float(n)))) * step(abs(q.y), 0.36);
	float gone = smoothstep(0.62, 0.72, sn_noise(p * 2.1 + 41.0) + 0.25 * (sn_noise(p * 9.0) - 0.5));      // worn quite away in places
	return max(cut, sign_) * smoothstep(0.02, 0.07, flags(p).x) * (1.0 - gone);
}

float height(vec2 p) {
	vec2 f = flags(p);
	float h = smoothstep(0.015, 0.075, f.x) * 0.055;
	h -= (1.0 - smoothstep(0.0, 0.022, abs(sn_noise(p * 1.3 + 60.0) - 0.5 + 0.10 * (sn_noise(p * 7.0) - 0.5)))) * 0.022 * smoothstep(0.55, 0.65, sn_noise(p * 0.7 + 90.0));      // cracks across
	h += (sn_fbm(p * 5.0) - 0.5) * 0.020 + (sn_noise(p * 31.0) - 0.5) * 0.0045 + (sn_noise(p * 73.0) - 0.5) * 0.0018;
	h -= smoothstep(0.55, 0.95, sn_noise(p * 6.5 + 20.0)) * 0.012;      // worn hollows
	return h - carving(p) * 0.030;
}


// How deep the rain stands here: over .58 it is a pool.
float rain(vec2 p, float h, float chance) {
	return sn_fbm(p * 0.6 + 12.0) - h * 1.6 - 0.05 * chance;
}
