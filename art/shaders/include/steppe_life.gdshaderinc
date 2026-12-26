// The Wall: how the Glasswind Steppe's grass grows (turf.gdshader, Shimmerglass only).
// The blades of the ordinary turf patch are drawn together into tufts: tall ones with
// seed heads, low cushions that lie flat, and bare grit between. Nothing is added:
// where a tuft is missing its blades stand in the next one.
// Needs turf_life.gdshaderinc (tl_hash, Blade).

const float ST_CELL = 0.44;       // metres from tuft to tuft

// The tuft a blade at `at` belongs to. xy: its middle, z: its own dice 0..1, w: 0 = no tuft near.
// full: 0 worn ground, 1 thick grass.
vec4 st_tuft(vec2 at, float full) {
	const mat2 turn = mat2(vec2(0.829, 0.559), vec2(-0.559, 0.829));      // its rows run with nothing else
	vec2 g = turn * at / ST_CELL;
	vec2 cell = floor(g - 0.5);
	float best = 1.7;
	vec4 found = vec4(at, 0.0, 0.0);
	for (int y = 0; y <= 1; y++) {
		for (int x = 0; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			float dice = tl_hash(c + 41.3);
			if (tl_hash(c + 23.7) > full) continue;
			vec2 mid = c + 0.12 + 0.76 * vec2(tl_hash(c + 3.1), tl_hash(c + 17.9));
			vec2 o = mid - g;
			float d = dot(o, o) * mix(1.5, 0.7, dice);      // a great tuft gathers more
			if (d < best) { best = d; found = vec4(mid * turn * ST_CELL, dice, 1.0); }
		}
	}
	return found;
}

// How wide it stands at the foot, in metres. Below 0.3 on its dice it is a cushion.
float st_foot(vec4 tuft) {
	return tuft.z < 0.30 ? 0.21 : mix(0.07, 0.17, fract(tuft.z * 9.7));
}

// Where in its tuft the blade that stood at `at` stands now.
vec2 st_root(vec2 at, vec4 tuft) {
	vec2 o = at - tuft.xy;
	float d = length(o);
	return tuft.xy + o / max(d, 0.01) * st_foot(tuft) * sqrt(clamp(d / (ST_CELL * 0.7), 0.0, 1.0));
}

// rel, side: as the mesh has them; t: height along the blade.
Blade st_blade(vec2 root, vec3 rel, vec3 side, float t, vec4 tuft, float phase) {
	float h1 = fract(phase * 13.37);
	float h2 = fract(phase * 71.93);
	float h3 = fract(phase * 191.7);
	vec2 o = root - tuft.xy;
	float d = length(o);
	float rim = clamp(d / st_foot(tuft), 0.0, 1.0);      // 0 in the middle, 1 at its edge
	vec2 out_ = d > 0.002 ? o / d : normalize(rel.xz + 1e-4);
	bool cushion = tuft.z < 0.30;
	Blade b;
	b.stalk = cushion ? 0.0 : step(0.86, h3) * step(0.42, tuft.z);
	float a = h1 * 6.2832;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	rel.xz = r * rel.xz * 0.6;
	float tall = cushion ? 0.34 : mix(1.0, 2.1, fract(tuft.z * 3.9));
	// Old short leaves outside, young tall ones within; the outer ones hang over.
	float lift = tall * mix(1.12, 0.55, rim * rim) * mix(0.6, 1.2, h2);
	rel.y *= lift;
	float hang = rel.y * t * (cushion ? 1.6 : mix(0.15, 0.80, rim) * mix(0.6, 1.2, h1));
	b.width = mix(0.60, 1.20, h2) * mix(0.6, 1.0, smoothstep(0.0, 0.3, t));
	if (b.stalk > 0.5) {
		// A seed head on a thin stem: the bend of the leaf moves up under the ear.
		float up = t < 0.1 ? 0.0 : t < 0.5 ? 0.58 : t < 0.9 ? 0.74 : 1.0;
		float k = t > 0.0 ? up / t : 0.0;
		rel.y *= k * 1.9 / max(lift, 0.2) * mix(0.9, 1.25, h1) * mix(0.85, 1.15, tuft.z);
		rel.xz *= k * k * 0.8;
		hang = rel.y * up * 0.22;
		b.width = t < 0.5 ? 0.20 : t < 0.9 ? 0.95 : 0.0;
	}
	rel.xz += out_ * hang;
	rel.y -= hang * t * 0.62;
	b.rel = rel;
	// A leaf hangs over its flat side, never over its edge.
	side.xz = r * side.xz;
	vec2 across = vec2(-out_.y, out_.x) * length(side.xz);
	side.xz = mix(side.xz, dot(across, side.xz) < 0.0 ? -across : across, smoothstep(0.0, 0.5, rim) * 0.85);
	b.side = side;
	b.tone = fract(tuft.z * 5.3);
	b.light = mix(0.84, 1.14, h2) * mix(0.9, 1.1, b.tone) * (1.0 + 0.8 * b.stalk * step(0.5, t));
	return b;
}
