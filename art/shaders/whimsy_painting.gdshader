shader_type spatial;
// Lily's paintings (apothecary_whimsy.gd): small storybook scenes painted in
// soft brushy colour, one per `theme`. UV (0,0) top left of the canvas.
render_mode cull_back;
uniform int theme = 0;
uniform float seed = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 13.7) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.3) * 0.3 + noise(p * 5.1) * 0.15; }
float disc(vec2 p, vec2 c, float r) { return smoothstep(r, r - 0.012, length(p - c)); }

vec3 flowers(vec2 p, vec3 base, float y0, float dens) {
	vec3 col = base;
	vec2 g = p * vec2(26.0, 26.0);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(id);
	if (p.y > y0 && h < dens) {
		vec3 petal = h < dens * 0.33 ? vec3(0.95, 0.55, 0.7) : (h < dens * 0.66 ? vec3(0.98, 0.9, 0.45) : vec3(0.75, 0.6, 0.95));
		col = mix(col, petal, smoothstep(0.32, 0.18, length(f + (hash(id + 3.1) - 0.5) * 0.3)));
	}
	return col;
}

void fragment() {
	vec2 p = UV;
	p.y = 1.0 - p.y;                       // 0 at the bottom
	float b = fbm(p * 9.0 + seed);          // brush texture
	vec3 col;
	if (theme == 0) {          // flower meadow at sunrise
		col = mix(vec3(0.98, 0.78, 0.6), vec3(0.6, 0.75, 0.95), smoothstep(0.35, 1.0, p.y));
		col = mix(col, vec3(1.0, 0.92, 0.6), disc(p, vec2(0.7, 0.62), 0.12));
		float hill = 0.38 + sin(p.x * 5.0 + seed) * 0.05 + fbm(p * 4.0) * 0.05;
		if (p.y < hill) col = flowers(p, mix(vec3(0.42, 0.62, 0.3), vec3(0.3, 0.5, 0.25), p.y * 2.0), 0.0, 0.35);
	} else if (theme == 1) {   // moon over a glowing mushroom wood
		col = mix(vec3(0.08, 0.08, 0.22), vec3(0.25, 0.2, 0.45), p.y);
		col += vec3(1.0) * step(0.985, hash(floor(p * 60.0))) * step(0.45, p.y);
		col = mix(col, vec3(0.98, 0.95, 0.8), disc(p, vec2(0.28, 0.78), 0.1) - disc(p, vec2(0.32, 0.8), 0.09));
		float ground = 0.22 + fbm(p * 3.0) * 0.06;
		if (p.y < ground) col = vec3(0.1, 0.18, 0.15);
		for (int i = 0; i < 4; i++) {
			float x = 0.18 + float(i) * 0.22 + (hash(vec2(float(i))) - 0.5) * 0.08;
			float h = 0.12 + hash(vec2(float(i), 2.0)) * 0.12;
			if (abs(p.x - x) < 0.018 && p.y < ground + h && p.y > ground - 0.02) col = vec3(0.85, 0.85, 0.75);
			vec2 q = (p - vec2(x, ground + h)) / vec2(0.09, 0.05);
			if (length(q) < 1.0 && q.y > -0.2) col = mix(vec3(0.3, 0.95, 0.8), vec3(0.95, 0.4, 0.6), float(i % 2)) * (0.8 + 0.3 * b);
		}
	} else if (theme == 2) {   // still life: a jug of wildflowers
		col = mix(vec3(0.95, 0.88, 0.75), vec3(0.85, 0.78, 0.68), b);
		vec2 q = (p - vec2(0.5, 0.25)) / vec2(0.16, 0.2);
		if (length(q) < 1.0) col = vec3(0.45, 0.6, 0.75) * (0.85 + 0.25 * b);
		if (p.y < 0.08) col = vec3(0.55, 0.38, 0.25);
		for (int i = 0; i < 9; i++) {
			vec2 c = vec2(0.5 + (hash(vec2(float(i), 1.0)) - 0.5) * 0.5, 0.55 + hash(vec2(float(i), 7.0)) * 0.3);
			if (abs(p.x - mix(0.5, c.x, (p.y - 0.4) / max(c.y - 0.4, 0.01))) < 0.006 && p.y > 0.4 && p.y < c.y) col = vec3(0.3, 0.5, 0.25);
			vec3 pc = i % 3 == 0 ? vec3(0.95, 0.5, 0.6) : (i % 3 == 1 ? vec3(0.98, 0.85, 0.35) : vec3(0.65, 0.5, 0.95));
			col = mix(col, pc, disc(p, c, 0.045 + hash(vec2(float(i), 3.0)) * 0.02));
			col = mix(col, vec3(1.0, 0.95, 0.6), disc(p, c, 0.015));
		}
	} else if (theme == 3) {   // a fairy among the stars
		col = mix(vec3(0.3, 0.25, 0.55), vec3(0.85, 0.6, 0.8), p.y);
		col += vec3(1.0, 0.95, 0.7) * step(0.98, hash(floor(p * 50.0))) * 0.8;
		vec2 c = vec2(0.5, 0.5);
		vec2 d = p - c;
		float wings = smoothstep(0.2, 0.18, length(vec2(abs(d.x) - 0.12, d.y - 0.05) * vec2(1.0, 1.6)));
		col = mix(col, vec3(0.75, 0.95, 1.0) * (0.85 + 0.2 * b), wings * 0.75);
		col = mix(col, vec3(0.98, 0.85, 0.75), disc(p, c + vec2(0.0, 0.13), 0.045));
		col = mix(col, vec3(0.95, 0.8, 0.45), disc(p, c + vec2(0.0, 0.16), 0.05) * step(0.15, d.y));
		if (abs(d.x) < 0.035 - d.y * 0.1 && d.y < 0.09 && d.y > -0.16) col = vec3(0.95, 0.55, 0.7);
		col += vec3(1.0, 0.9, 0.6) * smoothstep(0.35, 0.0, length(d)) * 0.25;
	} else if (theme == 4) {   // a big butterfly, pinned like a specimen
		col = vec3(0.93, 0.9, 0.82) * (0.92 + 0.1 * b);
		vec2 d = p - vec2(0.5, 0.5);
		float up = smoothstep(0.24, 0.22, length(vec2(abs(d.x) - 0.15, d.y - 0.08) * vec2(1.0, 1.25)));
		float lo = smoothstep(0.15, 0.13, length(vec2(abs(d.x) - 0.11, d.y + 0.12)));
		vec3 wing = mix(vec3(0.95, 0.55, 0.25), vec3(0.4, 0.5, 0.95), smoothstep(0.0, 0.3, abs(d.x) + d.y * 0.3));
		col = mix(col, wing, max(up, lo));
		col = mix(col, vec3(0.1), max(up, lo) * smoothstep(0.03, 0.0, abs(length(vec2(abs(d.x) - 0.15, d.y - 0.08) * vec2(1.0, 1.25)) - 0.2)));
		col = mix(col, vec3(1.0), disc(vec2(abs(d.x), d.y), vec2(0.22, 0.13), 0.025) * up);
		if (abs(d.x) < 0.015 && abs(d.y) < 0.2) col = vec3(0.15, 0.1, 0.08);
	} else {                   // the cottage on the hill
		col = mix(vec3(0.75, 0.88, 0.98), vec3(0.5, 0.7, 0.95), p.y);
		col = mix(col, vec3(1.0), smoothstep(0.6, 0.75, fbm(vec2(p.x * 3.0, p.y * 8.0) + seed)) * step(0.6, p.y));
		float hill = 0.35 + sin(p.x * 3.0 + 1.0) * 0.08;
		if (p.y < hill) col = flowers(p, vec3(0.45, 0.65, 0.32), 0.0, 0.2);
		vec2 h = p - vec2(0.55, hill + 0.02);
		if (abs(h.x) < 0.08 && h.y > -0.02 && h.y < 0.09) col = vec3(0.95, 0.9, 0.8);
		if (h.y >= 0.09 && h.y < 0.17 - abs(h.x) * 1.0 && abs(h.x) < 0.1) col = vec3(0.7, 0.35, 0.3);
		if (abs(h.x + 0.02) < 0.015 && h.y > -0.02 && h.y < 0.04) col = vec3(0.4, 0.28, 0.2);
		if (abs(h.x - 0.04) < 0.015 && abs(h.y - 0.05) < 0.015) col = vec3(1.0, 0.85, 0.45);
	}
	col *= 0.9 + 0.18 * b;                      // brush strokes
	col = mix(col, vec3(dot(col, vec3(0.33))), 0.08);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
}
