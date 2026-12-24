// Land round the two squares only (terrain_pbr with rim_beds > 0): tundra, black headlands, red desert, volcano slopes.
// c, n, rough: colour, world normal and roughness so far. p: world place. gn: the ground's own normal.
// nb, nm: wide and middling noise. wa, wb, wc: share of each of the twelve regions (4 a vec). snow: 0..1. dist: metres to the camera.
// Three more noise lookups a pixel and up to nine of the ground photos, only in these four regions: nm is bent by nb and draws marble
// whorls where it is used for colour on its own.
// A photo of the ground laid on twice, turned and three times larger, so that it never lines up.
// rgb: colour against its own mean, a: height.
vec4 region_photo(int layer, vec2 xz, float tile) {
	vec3 mean = textureLod(albedo_height, vec3(0.5, 0.5, float(layer)), 9.0).rgb;
	vec4 a = texture(albedo_height, vec3(xz / tile, float(layer)));
	vec4 b = texture(albedo_height, vec3(vec2(xz.x * 0.79 - xz.y * 0.61, xz.x * 0.61 + xz.y * 0.79) / (tile * 3.7), float(layer)));
	return vec4(sqrt(max(a.rgb * b.rgb, vec3(0.0))) / max(mean, vec3(0.02)), a.a * 0.5 + b.a * 0.5);
}

// Where a photo lies on a face: from above on the flat, from the side it looks to on a wall (from above it would smear down).
vec2 region_face(vec3 p, vec3 gn, float turn) {
	vec3 w = abs(gn) + vec3(0.0, 0.12, 0.0) + (turn - 0.5) * vec3(0.22, 0.0, -0.22);
	if (w.y > max(w.x, w.z)) return p.xz;
	return w.x > w.z ? vec2(p.z, -p.y) : vec2(p.x, -p.y);
}

vec3 region_bump(int layer, vec2 xz, float tile, float strength) {
	vec4 t = texture(normal_rough, vec3(xz / tile, float(layer)));
	vec3 v = unpack_n(t, strength);
	return vec3(v.x, 0.0, -v.y);
}

// Lava that cooled into upright pillars, tier over tier, snapped off at uneven heights.
// x: how light, y: which way it is rounded, z: a broken top, w: 0 where they would be too small to draw.
vec4 region_pillars(vec2 face, vec3 p, vec4 nb, vec4 nm) {
	float level = p.y / 19.0 + nb.r * 1.6;
	float tier = floor(level);
	float col = face.x / 3.6 + fract(tier * 0.618) * 9.0 + (nm.r - 0.5) * 0.9;
	float own = fract(sin(floor(col) * 12.99 + tier * 78.23) * 43758.5);
	float round_ = fract(col) - 0.5;
	float snapped = smoothstep(0.10, 0.0, fract(level) - own * 0.22);
	float light = mix(0.62, 1.45, own) * (1.0 - 0.80 * smoothstep(0.33, 0.48, abs(round_))) * (1.0 - 0.6 * snapped);
	return vec4(light, round_, snapped, 1.0 - smoothstep(0.10, 0.42, fwidth(face.x / 3.6)));
}

// Round the Cinder Horn ash and black rock lie over whatever land comes next, so no pale ground shows in torn patches:
// further to the west, where the valley up to it runs, and gone where the old land begins (x 1600). own: the volcano's own share.
float rim_burnt(vec3 p, vec4 nb, float own, float snow) {
	float reach = length(p.xz - vec2(3250.0, 230.0)) - 280.0 * smoothstep(2900.0, 2300.0, p.x);
	return max(own, smoothstep(1500.0, 1050.0, reach + (nb.g - 0.5) * 420.0) * (1.0 - snow) * smoothstep(1600.0, 1900.0, p.x));
}

// The air is brown in the west of the volcano's land and blue in its east; the rock is to look black in both. Laid on last.
vec3 ash_tint(vec3 p, float burnt) {
	return mix(vec3(1.0), mix(vec3(1.10, 1.0, 0.88), vec3(0.62, 0.82, 1.12), smoothstep(2900.0, 2300.0, p.x)), burnt);
}

void rim_regions(inout vec3 c, inout vec3 n, inout float rough, vec3 p, vec3 gn, vec4 nb, vec4 nm, vec4 wa, vec4 wb, vec4 wc, float snow, float dist) {
	float red = wa.w * smoothstep(1250.0, 1000.0, distance(p.xz, vec2(2850.0, -4480.0)));
	float cold = max(wa.z, snow);
	float off = length(p.xz - vec2(3250.0, 230.0));
	float burnt = rim_burnt(p, nb, wb.y, snow);
	float black = wc.z;
	if (red + cold + burnt + black < 0.02) return;
	nb = mix(nb, texture(noise_tex, vec2(p.x * 0.94 + p.z * 0.34, p.z * 0.94 - p.x * 0.34) / 340.0), 0.75);
	nm = texture(noise_tex, vec2(p.x * 0.42 - p.z * 0.91, p.x * 0.91 + p.z * 0.42) / 47.0 + p.y * 0.006);
	float close = 1.0 - smoothstep(35.0, 120.0, dist);
	vec2 face = region_face(p, gn, nm.b);
	float steep = smoothstep(0.88, 0.70, gn.y + (nm.g - 0.5) * 0.16);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// The layers of the rock: height, sagging a little from place to place.
	float sy = p.y + (nb.r - 0.5) * 16.0 + (nm.r - 0.5) * 2.0;
	vec4 lay = texture(noise_tex, vec2(sy / 61.0, 0.37));
	float bed = clamp((lay.g - 0.5) * 1.3 + 0.5 + (nm.b - 0.5) * 0.7, 0.0, 1.0);

	if (red > 0.02) {
		// Sand from apricot to brick, combed by the wind; bare banded rock where it cannot lie.
		vec3 sand = mix(vec3(0.62, 0.25, 0.115), vec3(0.76, 0.385, 0.20), smoothstep(0.25, 0.75, nb.g * 0.6 + nm.r * 0.4)) * (0.55 + mix(l, 0.30, 0.7) * 1.05);        // little of the ground beneath: its dark rock would lie on the sand as stains
		vec2 lay_ = vec2(0.86, 0.51);
		float ph = dot(p.xz, lay_) * 2.1 + nb.r * 46.0 + nm.r * 11.0;
		float comb = close * (1.0 - steep) * smoothstep(0.30, 0.55, nm.b * 0.5 + nb.b * 0.5);
		n = normalize(n + vec3(lay_.x, 0.0, lay_.y) * cos(ph) * 0.20 * comb * red);
		sand *= 1.0 + sin(ph) * 0.07 * comb;
		// On the great dunes the steep side is sand as well: in the wind's shade, deeper red, with streaks where it has slid.
		float dune = smoothstep(1080.0, 900.0, length(p.xz - vec2(2850.0, -4480.0))) * smoothstep(0.52, 0.66, gn.y);
		float lee = smoothstep(0.16, 0.34, dot(gn.xz, vec2(0.80, 0.60))) * dune;
		float slid = texture(noise_tex, vec2(dot(p.xz, vec2(-0.60, 0.80)) / 9.0, p.y / 90.0)).g;
		sand = mix(sand, vec3(0.50, 0.170, 0.080) * mix(0.72, 1.12, smoothstep(0.3, 0.7, slid)), lee * 0.85);
		vec3 rock = mix(vec3(0.33, 0.105, 0.060), vec3(0.77, 0.47, 0.30), bed) * (0.45 + l * 1.5);
		c = mix(c, mix(sand, rock, steep * (1.0 - dune)), red);
	}
	if (cold > 0.02) {
		// Snow packed by the wind lies in long ridges; hollows are swept down to blue ice; cliffs stand dark.
		vec4 w = texture(noise_tex, vec2(p.x * 0.8 + p.z * 0.6, (p.z * 0.8 - p.x * 0.6) * 2.2) / 44.0);
		vec4 ph = region_photo(L_SNOW, p.xz, 5.0);
		vec4 st = region_photo(L_ROCK, face, 6.0);
		float bare = smoothstep(0.35, 0.62, steep + (st.a - 0.5) * 0.9);
		// here and there the ground breaks through on the flat too
		bare = max(bare, smoothstep(0.60, 0.67, nm.g * 0.4 + nb.r * 0.6 + (st.a - 0.5) * 0.30));
		float open_ = (1.0 - bare) * cold;
		n = normalize(n + vec3(-0.6, 0.0, 0.8) * (w.r - 0.5) * 0.7 * open_ * mix(0.3, 1.0, close));
		vec3 packed_ = mix(vec3(0.44, 0.58, 0.77), vec3(0.88, 0.905, 0.945), smoothstep(0.30, 0.58, w.g * 0.6 + nb.g * 0.4)) * mix(1.0, ph.g, 0.35);
		float ice = smoothstep(0.53, 0.62, nb.b * 0.75 + w.b * 0.15 + ph.a * 0.10) * smoothstep(0.92, 0.98, gn.y) * open_;
		vec4 split = region_photo(L_PALEROCK, p.xz, 9.0);
		vec3 blue = mix(vec3(0.10, 0.30, 0.42), vec3(0.42, 0.66, 0.76), clamp(split.a * 1.5 - 0.25 + (nm.g - 0.5), 0.0, 1.0));
		c = mix(c, packed_, open_);
		c = mix(c, blue, ice * 0.9);
		n = normalize(mix(n, gn, ice * 0.8));
		rough = mix(rough, 0.18, ice);
		vec3 rock = mix(vec3(0.085, 0.092, 0.110), vec3(0.25, 0.26, 0.29), bed) * st.rgb;
		float ledge = smoothstep(0.52, 0.66, lay.g * 0.35 + nm.g * 0.35 + gn.y * 0.30);
		c = mix(c, mix(rock, vec3(0.78, 0.83, 0.90), ledge * 0.75), bare * cold);
		n = normalize(n + region_bump(L_ROCK, face, 6.0, 1.2) * bare * cold * close);
	}
	if (burnt > 0.02) {
		// Black flows, one over the other, their skin cracked into plates; grey ash lies between, rust where they are old.
		vec2 at = face;
		vec4 fl = region_photo(L_BASALT, at, 7.0);
		vec4 dust = region_photo(L_SAND, p.xz, 5.0);
		// tongues of old lava run down from the crater, narrow at the top, spread at the foot
		vec2 horn = p.xz - vec2(3250.0, 230.0);
		float turn = atan(horn.y, horn.x) + (nb.r - 0.5) * 0.35;
		vec4 tongue = textureGrad(noise_tex, vec2(turn * 12.0 / TAU, off / 1900.0 + (nm.g - 0.5) * 0.03), dFdx(p.xz) / 500.0, dFdy(p.xz) / 500.0);
		float run_ = mix(nb.g * 0.55 + nm.r * 0.45, 0.5 + (tongue.g - 0.5) * 1.25 + (nm.r - 0.5) * 0.35, 1.0 - smoothstep(900.0, 1500.0, off));
		float flow = smoothstep(-1.0, 1.0, (run_ + (fl.a - 0.5) * 0.14 - 0.48) / mix(0.13, 0.05, close));
		vec3 lava = mix(vec3(0.034, 0.037, 0.043), vec3(0.086, 0.091, 0.100), smoothstep(0.25, 0.75, fl.a)) * fl.g;
		lava = mix(lava, vec3(0.115, 0.055, 0.042) * fl.g, smoothstep(0.58, 0.76, nb.r * 0.6 + nm.b * 0.4) * 0.6);
		vec3 ash = mix(vec3(0.058, 0.060, 0.064), vec3(0.104, 0.105, 0.110), nm.g) * dust.g;
		float lies = flow * (1.0 - steep) * smoothstep(0.86, 0.96, gn.y);
		c = mix(c, mix(lava, ash, lies), burnt);
		n = normalize(n + region_bump(L_BASALT, at, 7.0, 1.6) * (1.0 - lies) * burnt * mix(0.25, 1.0, close));
		// Steep faces show how the mountain was built: flow upon flow, each with a broken dark front and ash on its back.
		vec4 crag = region_photo(L_BASALT, face, 34.0);
		vec3 wall = mix(vec3(0.026, 0.028, 0.032), vec3(0.086, 0.084, 0.086), smoothstep(0.28, 0.72, bed * 0.18 + crag.a * 0.52 + nm.g * 0.30)) * (0.45 + 0.75 * crag.g) * (0.6 + 0.5 * fl.g);
		vec4 col = region_pillars(face, p, nb, nm);
		float rows = smoothstep(0.36, 0.45, nb.b * 0.6 + nm.b * 0.4) * smoothstep(0.76, 0.62, gn.y) * col.w;
		wall *= mix(1.0, col.x, rows);
		n = normalize(n + (vec3(-gn.z, 0.0, gn.x) * col.y * 1.5 + vec3(0.0, 0.8, 0.0) * col.z) * rows * burnt);
		c = mix(c, wall, steep * burnt * 0.9);
		n = normalize(n + region_bump(L_BASALT, face, 34.0, 2.4) * steep * burnt);
		rough = mix(rough, mix(0.88, 0.97, lies), burnt);
	}
	if (black > 0.02) {
		vec4 st = region_photo(L_BASALT, face, 6.0);
		vec4 crag = region_photo(L_BASALT, face, 31.0);
		vec3 rock = mix(vec3(0.042, 0.042, 0.046), vec3(0.150, 0.142, 0.145), smoothstep(0.25, 0.75, bed * 0.25 + crag.a * 0.75)) * st.rgb * (0.4 + 0.8 * crag.g);
		vec4 col = region_pillars(face, p, nb, nm);
		float rows = smoothstep(0.36, 0.45, nb.b * 0.6 + nm.b * 0.4) * smoothstep(0.76, 0.62, gn.y) * col.w;
		rock *= mix(1.0, col.x, rows);
		if (close > 0.01) {
			// Within reach: chips and grain, black clefts, and lichen in rings where the damp stands.
			float grain = region_photo(L_PALEROCK, face, 2.3).g;
			rock *= mix(1.0, clamp(pow(grain, 2.2), 0.25, 1.9) * mix(0.30, 1.0, smoothstep(0.30, 0.46, crag.a * 0.6 + st.a * 0.4)), close);
			vec4 spots = texture(noise_tex, face / 7.0);
			float lichen = smoothstep(0.60, 0.68, spots.g * 0.7 + st.a * 0.3) * smoothstep(0.45, 1.0, grain);
			rock = mix(rock, mix(vec3(0.050, 0.105, 0.080), vec3(0.150, 0.150, 0.085), smoothstep(0.40, 0.62, spots.r)), lichen * 0.7 * close);
		}
		c = mix(c, rock, black * steep * 0.95);
		n = normalize(n + (region_bump(L_BASALT, face, 31.0, 2.2) + region_bump(L_BASALT, face, 4.3, 2.2) * close + (vec3(-gn.z, 0.0, gn.x) * col.y * 1.5 + vec3(0.0, 0.8, 0.0) * col.z) * rows) * steep * black);
	}
}

// Wind ridges in every snowfield near you, laid on last: long tongues with a sharp lee edge, blue in their
// shade, each with finer ones on its back.
void wind_ridges(inout vec3 c, inout vec3 n, vec3 p, vec3 gn, vec4 nm, float cold, float dist) {
	float near = 1.0 - smoothstep(45.0, 130.0, dist);
	float lie = cold * near * smoothstep(0.42, 0.60, min(c.r, c.g)) * smoothstep(0.78, 0.92, gn.y);
	if (lie < 0.01) return;
	vec2 at = vec2(p.x * 0.8 + p.z * 0.6, p.z * 0.8 - p.x * 0.6);
	vec4 w = texture(noise_tex, at * vec2(0.6, 1.5) / 60.0);
	vec4 f = texture(noise_tex, at * vec2(0.03, 0.09));
	at += (nm.rg - 0.5) * 1.6;
	float ra = fract(at.y / 3.7 + w.r * 1.5);
	float rb = fract(at.y / 0.83 + f.r * 2.6);
	lie *= mix(0.25, 1.0, smoothstep(0.40, 0.58, w.b));
	float lee = smoothstep(0.66, 0.84, ra) * smoothstep(1.0, 0.93, ra) * lie;
	float fine = smoothstep(0.62, 0.84, rb) * smoothstep(1.0, 0.90, rb) * lie * (1.0 - smoothstep(14.0, 40.0, dist));
	c *= mix(1.0, 0.72 + 0.20 * w.g + 0.12 * ra, lie);
	c = mix(c, vec3(0.24, 0.37, 0.58), lee * 0.36 + fine * 0.18);
	n = normalize(n + vec3(-0.6, 0.0, 0.8) * (lee * 0.52 + fine * 0.28 - lie * 0.06));
}
