// The Wall: what makes one blade of turf unlike the next. Shared by the town's
// grass and the turf beyond. Everything is worked out from where the blade
// stands in the world, so the same mesh patch never grows the same way twice.

float tl_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

struct Blade {
	vec3 rel;      // from the root to this vertex
	vec3 side;     // across the blade
	float width;   // times the mesh's own width
	float tone;    // 0..1, this plant's own colour (tuft and blade together)
	float light;   // brightness of this blade
	float stalk;   // 1 = a seed stalk, bare below and thick near the top
};

// rel, side: as the mesh has them. t: height along the blade. dry: 0..1, how
// ready this ground is for seed stalks.
Blade tl_blade(vec2 root, vec3 rel, vec3 side, float t, float dry) {
	// The tuft it belongs to: the nearest of four loose points.
	vec2 g = root / 0.62;
	vec2 cell = floor(g - 0.5);   // the points keep to the middle half of their cells
	vec2 to = vec2(0.0);
	float best = 9.0;
	vec2 id = cell;
	for (int y = 0; y <= 1; y++) {
		for (int x = 0; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 o = c + 0.25 + 0.5 * vec2(tl_hash(c + 3.1), tl_hash(c + 17.9)) - g;
			float d = dot(o, o);
			if (d < best) { best = d; to = o; id = c; }
		}
	}
	float tuft = tl_hash(id + 41.3);
	vec2 cm = floor(root * 200.0);
	float h1 = tl_hash(cm + 5.0);
	float h2 = tl_hash(cm + 71.0);
	float h3 = tl_hash(cm + 137.0);

	Blade b;
	b.stalk = step(1.0 - 0.05 * dry, h3);
	// Turned its own way, some more upright, some lying over.
	float a = h1 * 6.2832;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	rel.xz = r * rel.xz * mix(0.45, 1.7, h2 * h2) * (1.0 - 0.7 * b.stalk);
	side.xz = r * side.xz;
	// Tall in the middle of a tuft, falling outward round its edge.
	float out_ = sqrt(best);
	rel.y *= mix(1.25, 0.72, smoothstep(0.1, 0.75, out_)) * mix(0.72, 1.22, tuft) * mix(0.75, 1.2, h3) * (1.0 + 0.55 * b.stalk);
	rel.xz -= to / max(out_, 0.05) * abs(rel.y) * t * 0.45 * smoothstep(0.05, 0.5, out_) * (1.0 - b.stalk);
	b.rel = rel;
	b.side = side;
	b.width = mix(0.55, 1.35, h2) * mix(0.45, 1.0, smoothstep(0.0, 0.3, t));   // narrow where it leaves the soil
	b.width = mix(b.width, t < 0.5 ? 0.28 : 1.0, b.stalk);
	b.tone = clamp(tuft * 0.45 + h1 * 0.55, 0.0, 0.9);
	b.tone = mix(b.tone, 0.95, max(b.stalk, step(0.965, h1)));
	b.light = mix(0.84, 1.16, h3) * mix(0.92, 1.08, tuft);
	return b;
}
