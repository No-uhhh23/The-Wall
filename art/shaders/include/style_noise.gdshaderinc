// The Wall: shared noise helpers for the art style shaders.
// Cheap value noise. Good enough for painterly colour breakup, not for terrain shapes.

float sn_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float sn_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(sn_hash(i), sn_hash(i + vec2(1.0, 0.0)), f.x),
		mix(sn_hash(i + vec2(0.0, 1.0)), sn_hash(i + vec2(1.0, 1.0)), f.x),
		f.y);
}

// Three octaves, result roughly 0..1.
float sn_fbm(vec2 p) {
	float v = sn_noise(p) * 0.55;
	v += sn_noise(p * 2.03 + 17.1) * 0.30;
	v += sn_noise(p * 4.11 + 41.7) * 0.15;
	return v;
}

// World-space noise without UVs: blends three planar projections by the normal.
float sn_triplanar(vec3 p, vec3 n) {
	vec3 w = abs(n);
	w = pow(w, vec3(4.0));
	w /= (w.x + w.y + w.z + 1e-5);
	return sn_fbm(p.yz) * w.x + sn_fbm(p.xz) * w.y + sn_fbm(p.xy) * w.z;
}

// Caps how far a bump made from screen derivatives may tilt the normal. Without
// it a crease inside one pixel turns the normal right over, and shows as a speck.
vec3 sn_tilt(vec3 slope, float det) {
	float most = abs(det) * 0.7;
	return slope * min(1.0, most / max(length(slope), 1e-12));
}
