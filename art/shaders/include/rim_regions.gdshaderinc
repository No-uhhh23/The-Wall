// Land round the two squares only (terrain_pbr with rim_beds > 0): tundra, black headlands, red desert, volcano slopes.
// c, n, rough: colour, world normal and roughness so far. p: world place. gn: the ground's own normal.
// nb, nm: wide and middling noise. wa, wb, wc: share of each of the twelve regions (4 a vec). snow: 0..1. dist: metres to the camera.
// Three more noise lookups a pixel, only in these four regions: nm is bent by nb and draws marble
// whorls where it is used for colour on its own.
void rim_regions(inout vec3 c, inout vec3 n, inout float rough, vec3 p, vec3 gn, vec4 nb, vec4 nm, vec4 wa, vec4 wb, vec4 wc, float snow, float dist) {
	float red = wa.w * smoothstep(1250.0, 1000.0, distance(p.xz, vec2(2850.0, -4480.0)));
	float cold = max(wa.z, snow);
	float burnt = wb.y;
	float black = wc.z;
	if (red + cold + burnt + black < 0.02) return;
	nb = mix(nb, texture(noise_tex, vec2(p.x * 0.94 + p.z * 0.34, p.z * 0.94 - p.x * 0.34) / 340.0), 0.75);
	nm = texture(noise_tex, vec2(p.x * 0.42 - p.z * 0.91, p.x * 0.91 + p.z * 0.42) / 47.0 + p.y * 0.006);
	float close = 1.0 - smoothstep(35.0, 120.0, dist);
	float steep = smoothstep(0.88, 0.70, gn.y + (nm.g - 0.5) * 0.16);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// The layers of the rock: height, sagging a little from place to place.
	float sy = p.y + (nb.r - 0.5) * 16.0 + (nm.r - 0.5) * 2.0;
	vec4 lay = texture(noise_tex, vec2(sy / 61.0, 0.37));
	float bed = clamp((lay.g - 0.5) * 1.3 + 0.5 + (nm.b - 0.5) * 0.7, 0.0, 1.0);

	if (red > 0.02) {
		// Sand from apricot to brick, combed by the wind; bare banded rock where it cannot lie.
		vec3 sand = mix(vec3(0.62, 0.25, 0.115), vec3(0.76, 0.385, 0.20), smoothstep(0.25, 0.75, nb.g * 0.6 + nm.r * 0.4)) * (0.55 + l * 1.05);
		vec2 lay_ = vec2(0.86, 0.51);
		float ph = dot(p.xz, lay_) * 2.1 + nb.r * 46.0 + nm.r * 11.0;
		float comb = close * (1.0 - steep) * smoothstep(0.30, 0.55, nm.b * 0.5 + nb.b * 0.5);
		n = normalize(n + vec3(lay_.x, 0.0, lay_.y) * cos(ph) * 0.20 * comb * red);
		sand *= 1.0 + sin(ph) * 0.07 * comb;
		vec3 rock = mix(vec3(0.33, 0.105, 0.060), vec3(0.77, 0.47, 0.30), bed) * (0.45 + l * 1.5);
		c = mix(c, mix(sand, rock, steep), red);
	}
	if (cold > 0.02) {
		// Snow packed by the wind lies in long ridges; hollows are swept down to blue ice; cliffs stand dark.
		vec4 w = texture(noise_tex, vec2(p.x * 0.8 + p.z * 0.6, (p.z * 0.8 - p.x * 0.6) * 2.2) / 44.0);
		float open_ = (1.0 - steep) * cold;
		float ridge = (w.r - 0.5) * 2.0;
		n = normalize(n + vec3(-0.6, 0.0, 0.8) * ridge * 0.30 * open_ * mix(0.35, 1.0, close));
		vec3 packed_ = mix(vec3(0.70, 0.78, 0.88), vec3(0.90, 0.92, 0.95), smoothstep(0.25, 0.65, w.g * 0.5 + nb.g * 0.5)) * (0.72 + l * 0.36);
		float ice = smoothstep(0.62, 0.72, nb.b * 0.65 + w.b * 0.35) * smoothstep(0.93, 0.985, gn.y) * open_;
		c = mix(c, packed_, open_ * 0.85);
		c = mix(c, mix(vec3(0.16, 0.36, 0.47), vec3(0.46, 0.68, 0.76), nm.g), ice * 0.8);
		rough = mix(rough, 0.25, ice);
		vec3 rock = mix(vec3(0.075, 0.085, 0.105), vec3(0.27, 0.28, 0.31), bed) * (0.5 + l * 1.2);
		// what little snow holds on a cliff lies along its ledges
		float ledge = smoothstep(0.60, 0.74, lay.g * 0.45 + nm.g * 0.35 + gn.y * 0.30);
		c = mix(c, mix(rock, vec3(0.78, 0.83, 0.90), ledge * 0.8), steep * cold * 0.92);
	}
	if (burnt > 0.02) {
		// Black flows, one over the other, rust where they are old, grey ash between.
		float flow = smoothstep(0.34, 0.66, nb.g * 0.55 + nm.r * 0.45);
		vec3 ash = mix(vec3(0.085, 0.078, 0.082), vec3(0.24, 0.215, 0.205), flow) * (0.35 + l * 3.0);
		ash = mix(ash, vec3(0.21, 0.095, 0.065) * (0.4 + l * 3.0), smoothstep(0.55, 0.80, nb.r * 0.6 + nm.b * 0.4) * 0.6);
		vec3 rock = mix(vec3(0.045, 0.040, 0.046), vec3(0.20, 0.145, 0.13), bed) * (0.45 + l * 2.6);
		c = mix(c, mix(ash, rock, steep), burnt * 0.92);
	}
	if (black > 0.02) {
		vec3 rock = mix(vec3(0.045, 0.050, 0.070), vec3(0.21, 0.22, 0.28), bed) * (0.45 + l * 2.2);
		c = mix(c, rock, black * steep * 0.9);
	}
}
