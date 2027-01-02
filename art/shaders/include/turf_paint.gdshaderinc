// The Wall: what grass ground looks like between and behind the real blades.
// A painted sward of blades lying every which way, tussocks, clover, trodden
// earth and (under trees) fallen leaves, all in world space so nothing
// repeats and nothing is a flat wash of green. Needs style_noise first.

// Lawn seen from above, painted by tools/gen_sward.py (project.godot,
// [shader_globals]): R light, G height, B a random number per blade.
global uniform sampler2D turf_sward : filter_linear_mipmap, repeat_enable;

const float TP_SWARD_SIZE = 2.3;   // metres across the picture

// One cell's own view of that picture: shifted, turned and sometimes mirrored.
vec4 tp_sward_cell(vec2 cell, vec2 p, vec2 dx, vec2 dy) {
	float h = sn_hash(cell + 0.37);
	float a = h * 6.2832;
	float f = sn_hash(cell + 7.7) < 0.5 ? -1.0 : 1.0;
	mat2 r = mat2(vec2(cos(a) * f, sin(a) * f), vec2(-sin(a), cos(a)));
	vec2 o = vec2(sn_hash(cell + 13.1), sn_hash(cell + 29.3));
	return textureGrad(turf_sward, r * p / TP_SWARD_SIZE + o, r * dx / TP_SWARD_SIZE, r * dy / TP_SWARD_SIZE);
}

// The picture without its repeat: the land is cut into triangles about a
// metre wide, each corner shows its own view, and where two meet the taller
// blades win, so the join runs along blades instead of blurring them.
vec3 tp_sward(vec2 xz, vec2 dx, vec2 dy) {
	vec2 q = xz / 1.4;
	vec2 sk = vec2(q.x - q.y * 0.57735, q.y * 1.1547);
	vec2 i = floor(sk);
	vec3 f = vec3(fract(sk), 0.0);
	f.z = 1.0 - f.x - f.y;
	float s = step(0.0, -f.z);
	float t = 2.0 * s - 1.0;
	vec3 w = vec3(-f.z * t, s - f.y * t, s - f.x * t);
	// A corner this far off could not show anyway: most pixels read one or two.
	float need = max(max(w.x, w.y), w.z) * 0.42;
	vec4 a = w.x > need ? tp_sward_cell(i + vec2(s), xz, dx, dy) : vec4(0.0);
	vec4 b = w.y > need ? tp_sward_cell(i + vec2(s, 1.0 - s), xz, dx, dy) : vec4(0.0);
	vec4 c = w.z > need ? tp_sward_cell(i + vec2(1.0 - s, s), xz, dx, dy) : vec4(0.0);
	vec3 k = max(w - need, 0.0) * (0.15 + vec3(a.g, b.g, c.g));
	k = pow(k / max(max(k.x, k.y), k.z), vec3(4.0));
	return (a.rgb * k.x + b.rgb * k.y + c.rgb * k.z) / (k.x + k.y + k.z);
}

// Every blade its own plant: n (0..1) picks blue-green, yellow-green or straw.
vec3 tp_blade_hue(vec3 c, float n) {
	c *= mix(vec3(0.80, 0.97, 0.94), vec3(1.16, 1.05, 0.84), smoothstep(0.1, 0.75, n));
	return mix(c, c * vec3(1.32, 1.12, 0.86), smoothstep(0.90, 0.93, n));
}

// Out along the Wall, where nobody mows: whole drifts of ripe grass, of deep green and of red sorrel, forty to a hundred
// metres long and combed one way by the wind. x straw, y deep, z sorrel, w how tall it stands. The town (|x| < 268) has none.
vec4 tp_drift(vec2 xz) {
	float wild = smoothstep(268.0, 312.0, abs(xz.x));
	if (wild <= 0.0) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	vec2 q = vec2(xz.x * 0.86 + xz.y * 0.51, xz.y * 0.86 - xz.x * 0.51) * vec2(0.013, 0.027);
	float ragged = (sn_noise(xz * 0.19 + 60.0) - 0.5) * 0.20 + (sn_noise(xz * 0.9 + 6.0) - 0.5) * 0.15;
	float a = sn_noise(q + 31.0) * 0.72 + sn_noise(q * 2.9 + 5.0) * 0.28 + ragged;
	float b = sn_noise(q * 1.2 - 57.0) * 0.72 + sn_noise(q * 3.3 + 71.0) * 0.28 - ragged;
	float straw = smoothstep(0.50, 0.68, a) * wild;
	float sorrel = smoothstep(0.62, 0.72, b) * (1.0 - 0.6 * straw) * wild;
	float deep = smoothstep(0.50, 0.34, b) * (1.0 - straw) * wild;
	return vec4(straw, deep, sorrel, mix(mix(mix(1.0, 0.8, wild), 1.35, straw), 1.25, max(sorrel, deep * 0.6)));
}

// Town lawn: pale dry sweeps, darker hollows. The blades use the same sums.
vec3 tp_lawn(vec2 xz, vec3 grass, vec3 pale, vec3 shade, out float patches, out float hollow) {
	patches = smoothstep(0.42, 0.72, sn_fbm(xz * 0.03 + 7.0));
	hollow = smoothstep(0.55, 0.8, sn_fbm(xz * 0.05 - 3.0));
	vec3 c = mix(grass, pale, patches * 0.55);
	c = mix(c, shade, hollow * 0.5);
	// a few metres across: greener, drier, browner
	float a = sn_noise(xz * 0.31 + 40.0);
	float b = sn_noise(xz * 0.83 - 12.0);
	c *= 0.86 + 0.28 * a;
	c = mix(c, c * vec3(1.18, 1.02, 0.78), smoothstep(0.55, 0.9, b) * 0.6);
	if (abs(xz.x) > 268.0) {
		vec4 d = tp_drift(xz);
		c = mix(c, c * vec3(0.60, 0.80, 0.86), d.y * 0.85);
		float lum = dot(c, vec3(0.3, 0.6, 0.1));
		c = mix(c, vec3(1.72, 1.22, 0.46) * lum * 1.12, d.x * 0.72);
		c = mix(c, vec3(1.75, 0.86, 0.52) * lum, d.z * 0.58);
	}
	return c;
}

// Forest floor, d = 0 at the ring road, 1 at the Wall.
vec3 tp_forest(vec2 xz, float d, out float patches, out float bare) {
	patches = smoothstep(0.4, 0.75, sn_fbm(xz * 0.045 + 3.0));
	vec3 c = mix(vec3(0.085, 0.125, 0.040), vec3(0.170, 0.190, 0.065), patches);
	c = mix(c, vec3(0.045, 0.075, 0.045), clamp(d * 0.9, 0.0, 1.0));
	float a = sn_noise(xz * 0.27 + 11.0);
	c *= 0.8 + 0.4 * a;
	bare = smoothstep(0.50, 0.72, sn_fbm(xz * 0.13 - 8.0) + d * 0.16);
	return c;
}

// The open heath up the middle of the climb: the same sum as Rise.heath() (rise.gd), change both together.
float tp_heath(vec2 xz) {
	if (xz.y > -140.0 || abs(xz.x) > 60.0) {
		return 0.0;
	}
	float side = sign(xz.x) * 1.7;
	float wide = 25.0 + 5.0 * sin(xz.y * 0.061 + side) + 3.0 * sin(xz.y * 0.143 + side * 2.3) + 7.0 * (1.0 - smoothstep(-285.0, -235.0, xz.y));
	return (1.0 - smoothstep(wide, wide + 17.0, abs(xz.x))) * (1.0 - smoothstep(-160.0, -140.0, xz.y));
}

// How high the land and the brook stand on the climb: Rise.at() and Rise.brook() (rise.gd), change both together.
float tp_climb(float z) {
	float u = -80.0 - max(z, -120.0);
	float v = clamp(-252.0 - z, 0.0, 24.0);
	return z >= -80.0 ? 0.0 : 0.145 * (u * u / 80.0 + max(-120.0 - max(z, -252.0), 0.0) + v - v * v / 48.0);
}

float tp_brook(float z) {
	if (z >= -80.0) {
		return 0.0;
	}
	if (z <= -173.0) {
		return tp_climb(-173.0) + 0.36 * smoothstep(0.0, 2.5, -173.0 - z);
	}
	float u = (-80.0 - z) / 9.3;
	float k = floor(u);
	return mix(tp_climb(-80.0 - k * 9.3), tp_climb(-80.0 - (k + 1.0) * 9.3), 0.25 * (u - k) + 0.75 * smoothstep(0.76, 1.0, u - k));
}

// Stones that came down from the Wall: Rise.scree() (rise.gd), change both together.
float tp_scree(vec2 xz) {
	if (xz.y > -244.0 || abs(xz.x) > 2300.0) {
		return 0.0;
	}
	float front = -289.0 + 31.0 * (1.0 - smoothstep(92.0, 148.0, abs(xz.x))) * (1.0 - 0.28 * (1.0 - smoothstep(48.0, 100.0, abs(xz.x)))) * smoothstep(7.0, 12.0, abs(xz.x + 95.0)) + 16.0 * (1.0 - smoothstep(40.0, 84.0, abs(xz.x))) + 12.0 * (0.5 + 0.28 * sin(xz.x * 0.19 + 1.1) + 0.22 * sin(xz.x * 0.083 + 2.0)) + 1.6 * sin(xz.x * 0.71) + 0.8 * sin(xz.x * 1.9 + xz.y * 0.7);
	return (1.0 - smoothstep(front - 4.0, front + 2.5, xz.y)) * max(smoothstep(11.5, 16.0, abs(xz.x)), 0.8 * smoothstep(-261.0, -272.0, xz.y + 2.0 * sin(xz.x * 0.7)));
}

// How far the Wallwood's floor has taken over here: 0 lawn, 1 forest floor.
// Tongues and islands over some ninety metres, so there is no line anywhere.
float tp_wood(vec2 xz) {
	if (xz.y > -80.0) {
		return 0.0;      // (the noise reaches no further: most of the town)
	}
	float f = (-146.0 - xz.y) / 92.0;
	f += (sn_fbm(xz * 0.031 + 50.0) - 0.5) * 1.3 + (sn_noise(xz * 0.21 + 9.0) - 0.5) * 0.28;
	// (beside the town the trees keep closer to the Wall, and where the mountain ends there is only turf)
	f -= smoothstep(262.0, 330.0, abs(xz.x)) * mix(0.75, 3.0, smoothstep(1450.0, 1800.0, abs(xz.x)));
	// (grass all the way up the heath, thinning on the last metres of stony ground before the Wall)
	f -= tp_heath(xz) * mix(1.5, 0.55, 1.0 - smoothstep(-294.0, -266.0, xz.y));
	return smoothstep(0.18, 0.82, f) * (1.0 - smoothstep(-136.0, -112.0, xz.y));
}

// The ground from the town's lawn to the foot of the Wall, one painting.
// wood: tp_wood(), shade: hollows in the lawn, bare earth in the wood.
// Toward the great maw in the Wall the grass is duller and darker, by and by.
vec3 tp_sombre(vec3 c, vec2 xz) {
	float k = smoothstep(-176.0, -236.0, xz.y) * (1.0 - smoothstep(70.0, 170.0, abs(xz.x)));
	return mix(c, mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(0.92, 1.03, 0.95), 0.42) * 0.62, k);
}

vec3 tp_turf(vec2 xz, vec3 grass, vec3 pale, vec3 dark, float wood, out float patches, out float shade) {
	if (wood >= 1.0) {
		return tp_sombre(tp_forest(xz, clamp((-196.0 - xz.y) / 104.0, 0.0, 1.0), patches, shade), xz);
	}
	float p2;
	float s2;
	vec3 c = tp_lawn(xz, grass, pale, dark, patches, shade);
	if (wood > 0.001) {
		vec3 f = tp_forest(xz, clamp((-196.0 - xz.y) / 104.0, 0.0, 1.0), p2, s2);
		c = mix(c, f, wood);
		patches = mix(patches, p2, wood);
		shade = mix(shade, s2, wood);
	}
	return tp_sombre(c, xz);
}

// The grass of the manor that is yours is kept short (homestead_site.gd): x, z, half its side, 1 when there is one.
global uniform vec4 manor_lawn;

float tp_mown(vec2 xz) {
	vec2 q = abs(xz - manor_lawn.xy);
	return manor_lawn.w * (1.0 - smoothstep(manor_lawn.z - 0.5, manor_lawn.z, max(q.x, q.y)));
}

// ... and greener, in the bands the scythe left.
vec3 tp_lawn_hue(vec3 c, vec2 xz, float mown) {
	float band = smoothstep(-0.25, 0.25, sin((xz.x + xz.y * 0.12) * 2.6 + 0.4 * sn_noise(xz * 0.5)));
	float lum = dot(c, vec3(0.3, 0.6, 0.1));
	return mix(c, mix(c, vec3(0.62, 1.0, 0.42) * lum, 0.62) * mix(0.86, 1.08, band), mown);
}

// Small things lying about, drawn by tools/gen_litter.py: 64 pictures, eight
// by eight. Rows 0-2 leaves, 3 twigs, 4-5 clover, 6 flowers, 7 pebbles.
// R light, G accent (ribs, a flower's eye), A shape.
global uniform sampler2D turf_litter : filter_linear_mipmap, repeat_disable;
// Where leaves gather: under trees, against stones (scripts/plants/litter_map.gd).
global uniform sampler2D litter_map : filter_linear, repeat_disable;
const vec4 TP_LITTER_RECT = vec4(-274.0, -302.0, 548.0, 344.0);

float tp_gather(vec2 xz) {
	vec2 uv = (xz - TP_LITTER_RECT.xy) / TP_LITTER_RECT.zw;
	return clamp(uv, 0.0, 1.0) == uv ? textureLod(litter_map, uv, 0.0).r : 0.0;
}

// The foot of a rock: what rain and frost have washed against it. 1 right beside it, torn and gone within a stride.
float tp_foot(vec2 xz) {
	vec2 uv = (xz - TP_LITTER_RECT.xy) / TP_LITTER_RECT.zw;
	float g = clamp(uv, 0.0, 1.0) == uv ? textureLod(litter_map, uv, 0.0).g : 0.0;
	if (g < 0.02) return 0.0;
	return smoothstep(0.30, 0.78, g + (sn_noise(xz * 1.7 + 3.0) - 0.5) * 0.55 + (sn_noise(xz * 5.1) - 0.5) * 0.25);
}

// One loose layer of them. The plane is cut into squares `cell` metres wide,
// turned by `turn` so that layers never line up; each square may hold one
// thing, of its own size, place and turn. mid: the middle of that square on
// the land, for asking how thick things lie there; h: its random numbers.
struct Bit {
	vec2 o;      // from the thing's middle, -0.5..0.5 over the square
	vec2 mid;
	vec4 h;
	mat2 r;      // land to picture
};

Bit tp_bit(vec2 xz, float cell, float turn, float small, float big) {
	Bit b;
	float c = cos(turn);
	float s = sin(turn);
	mat2 m = mat2(vec2(c, -s), vec2(s, c));
	vec2 g = m * xz / cell + turn * 17.0;
	vec2 id = floor(g);
	b.h = vec4(sn_hash(id + 1.3), sn_hash(id + 8.9), sn_hash(id + 15.1), sn_hash(id + 27.7));
	float size = mix(small, big, b.h.x * b.h.x);
	vec2 room = (vec2(b.h.y, fract(b.h.z * 7.13)) - 0.5) * (1.0 - size);
	b.mid = (id + 0.5 + room - turn * 17.0) * m * cell;   // v * m = transpose(m) * v
	float a = b.h.z * 6.2832;
	float f = b.h.w < 0.5 ? -1.0 : 1.0;
	mat2 q = mat2(vec2(cos(a) * f, sin(a) * f), vec2(-sin(a), cos(a)));
	b.r = q * m * (1.0 / (cell * size));
	b.o = b.r * (xz - b.mid);
	return b;
}

vec4 tp_picture(Bit b, float first, float count, vec2 dx, vec2 dy) {
	if (max(abs(b.o.x), abs(b.o.y)) > 0.49) {
		return vec4(0.0);
	}
	float k = first + floor(fract(b.h.w * 13.7 + b.h.x * 3.1) * count * 0.9999);
	vec2 at = vec2(mod(k, 8.0), floor(k / 8.0));
	return textureGrad(turf_litter, (at + 0.5 + b.o) / 8.0, b.r * dx / 8.0, b.r * dy / 8.0);
}

// Fallen leaves of every tree, from gold to nearly black.
vec3 tp_leaf_color(vec4 h) {
	float k = fract(h.w * 5.7 + h.y);
	vec3 c = mix(vec3(0.50, 0.33, 0.07), vec3(0.42, 0.19, 0.045), smoothstep(0.0, 0.30, k));
	c = mix(c, vec3(0.30, 0.085, 0.030), smoothstep(0.30, 0.50, k));
	c = mix(c, vec3(0.19, 0.105, 0.050), smoothstep(0.50, 0.65, k));
	c = mix(c, vec3(0.10, 0.065, 0.040), smoothstep(0.75, 1.0, k));
	return mix(c, vec3(0.24, 0.27, 0.06), step(0.93, fract(h.x * 9.1))) * (0.75 + 0.6 * h.y);   // some still green
}

// Leaves and twigs, more of them the higher `leaves`; in drifts with clean
// ground between, thickest where tp_gather() says so.
void tp_fallen(inout vec3 c, inout float hgt, vec2 xz, vec2 dx, vec2 dy, float leaves, float show) {
	const vec4 CELLS = vec4(0.31, 0.12, 0.17, 0.23);
	const vec4 TURNS = vec4(0.42, 1.31, 2.27, 3.46);
	for (int k = 0; k < 4; k++) {
		Bit b = tp_bit(xz, CELLS[k], TURNS[k], 0.34, 0.92);
		if (max(abs(b.o.x), abs(b.o.y)) > 0.49) {
			continue;      // beside the thing: most squares, most of the time
		}
		float pile = tp_gather(b.mid);
		float pick = fract(b.h.z * 3.7 + b.h.y * 1.9);
		float rare = k == 0 ? 0.55 : 0.9;
		if (pick > (leaves * 1.53 + pile * 0.90) * rare) {
			continue;      // empty even in the thickest drift: skip the noise
		}
		float drift = smoothstep(0.42, 0.80, sn_noise(b.mid * 0.43 + 19.0) * 0.6 + sn_noise(b.mid * 1.9 + 3.0) * 0.4);
		float many = leaves * (0.03 + 1.5 * drift) + pile * (0.05 + 0.85 * drift);
		if (pick > many * rare) {
			continue;
		}
		bool twig = k == 0 && b.h.y > 0.72;
		vec4 t = twig ? tp_picture(b, 24.0, 8.0, dx, dy) : tp_picture(b, 0.0, 24.0, dx, dy);
		if (t.a < 0.01) {
			continue;
		}
		vec3 lc = twig ? mix(vec3(0.30, 0.20, 0.09), vec3(0.17, 0.12, 0.08), t.g) : tp_leaf_color(b.h) * mix(1.0, 0.8, t.g);
		c = mix(c, lc * t.r * 1.75, t.a * show);
		hgt = mix(hgt, 0.6 + t.r * 0.5, t.a * show);
	}
}

// Clover: thick little colonies that thin out at a torn edge, big plants in
// the middle, seedlings outside, each colony its own green.
void tp_clover(inout vec3 c, inout float hgt, vec2 xz, vec2 dx, vec2 dy, float room, float show) {
	float here = sn_fbm(xz * 0.22 + 60.0);
	if (here < 0.46) {
		return;
	}
	const vec4 CELLS = vec4(0.062, 0.088, 0.121, 0.170);
	const vec4 TURNS = vec4(0.77, 1.94, 2.83, 0.21);
	for (int k = 0; k < 4; k++) {
		Bit b = tp_bit(xz, CELLS[k], TURNS[k], 0.42, 0.98);
		float thick = sn_fbm(b.mid * 0.22 + 60.0);
		if (thick < 0.29) {
			continue;
		}
		thick += (sn_noise(b.mid * 1.35 + 31.0) - 0.5) * 0.42 + (sn_noise(b.mid * 4.7) - 0.5) * 0.16;
		thick = smoothstep(0.58, 0.76, thick) * room;
		thick *= mix(0.12, 1.0, smoothstep(0.36, 0.60, sn_noise(b.mid * 2.4 + 77.0)));      // grass breaks through the mat
		if (fract(b.h.z * 5.3 + b.h.y) > thick * (k == 0 ? 0.55 : 0.8)) {
			continue;
		}
		vec4 t = k == 3 ? tp_picture(b, 40.0, 8.0, dx, dy) : tp_picture(b, 32.0, 8.0, dx, dy);
		vec3 lc = mix(vec3(0.070, 0.165, 0.045), vec3(0.150, 0.240, 0.055), sn_noise(b.mid * 0.7 + 12.0));
		lc = mix(lc, vec3(0.23, 0.22, 0.07), step(0.985, b.h.y)) * (0.60 + 0.55 * b.h.x) * (0.8 + 0.1 * float(k));
		c = mix(c, c * 0.62, thick * 0.35 * show);
		c = mix(c, lc * t.r * 1.8, t.a * show);
		hgt = mix(hgt, 0.7 + 0.08 * float(k), t.a * show);
	}
}

// Small flowers in loose companies of one kind, a few on their own.
void tp_flowers(inout vec3 c, vec2 xz, vec2 dx, vec2 dy, float many, float show) {
	for (int k = 0; k < 2; k++) {
		Bit b = tp_bit(xz, k == 0 ? 0.19 : 0.27, k == 0 ? 1.1 : 2.6, 0.16, 0.36);
		if (max(abs(b.o.x), abs(b.o.y)) > 0.49 || fract(b.h.z * 4.1 + b.h.y) > many * 4.58) {
			continue;
		}
		float crowd = smoothstep(0.62, 0.86, sn_noise(b.mid * 0.39 + 80.0) * 0.65 + sn_noise(b.mid * 1.6) * 0.35);
		if (fract(b.h.z * 4.1 + b.h.y) > many * (0.08 + 4.5 * crowd)) {
			continue;
		}
		float kind = floor(fract(sn_noise(b.mid * 0.21 + 7.0) * 3.0 + b.h.x * 0.25) * 4.0);   // neighbours are mostly alike
		vec4 t = tp_picture(b, 48.0 + kind * 2.0 - step(2.5, kind), 2.0, dx, dy);
		vec3 fc = kind < 0.5 ? vec3(0.92, 0.89, 0.80) : (kind < 1.5 ? vec3(0.88, 0.80, 0.62) : (kind < 2.5 ? vec3(0.90, 0.66, 0.14) : vec3(0.56, 0.42, 0.80)));
		fc = mix(fc, kind < 1.5 ? vec3(0.90, 0.60, 0.70) : (kind < 2.5 ? vec3(0.90, 0.40, 0.12) : vec3(0.36, 0.48, 0.88)), smoothstep(0.55, 0.62, sn_noise(b.mid * 0.27 + 51.0)));      // the same flower in another colour
		c = mix(c, c * 0.7, t.a * show * 0.5);
		c = mix(c, mix(fc, vec3(0.75, 0.48, 0.08), t.g) * t.r * 1.05, t.a * show);
	}
}

// Stones trodden into a path: gravel in streaks, a few big ones alone.
void tp_pebbles(inout vec3 c, inout float hgt, vec2 xz, vec2 dx, vec2 dy, float show) {
	if (show < 0.01) {
		return;
	}
	const vec4 CELLS = vec4(0.050, 0.085, 0.150, 0.340);
	const vec4 TURNS = vec4(0.33, 1.57, 2.51, 0.95);
	for (int k = 0; k < 4; k++) {
		Bit b = tp_bit(xz, CELLS[k], TURNS[k], 0.20, 0.80);
		float pick = fract(b.h.z * 6.1 + b.h.y);
		if (pick > (k == 3 ? 0.135 : 0.58) || max(abs(b.o.x), abs(b.o.y)) > 0.49) {
			continue;      // empty even in the thickest streak: skip the noise
		}
		float streak = smoothstep(0.50, 0.82, sn_noise(b.mid * 0.62 + 44.0) * 0.55 + sn_noise(b.mid * 2.3 + 9.0) * 0.45);
		if (pick > (k == 3 ? 0.035 : 0.03) + streak * (k == 3 ? 0.10 : 0.55)) {
			continue;
		}
		vec4 t = tp_picture(b, 56.0, 8.0, dx, dy);
		vec3 pc = mix(vec3(0.27, 0.23, 0.17), vec3(0.33, 0.32, 0.31), fract(b.h.w * 3.3));
		pc = mix(pc, vec3(0.36, 0.24, 0.16), step(0.82, b.h.y)) * (0.65 + 0.65 * b.h.x);
		c = mix(c, c * 0.6, t.a * show * 0.8);
		c = mix(c, pc * t.r * 1.35, smoothstep(0.35, 0.75, t.a) * show);
		hgt = mix(hgt, 0.45 + t.r * 0.6, t.a * show);
	}
}

// Broken stone from a grain to a fist, in drifts; many: 0..1.
void tp_grit(inout vec3 c, inout float hgt, vec2 xz, vec2 dx, vec2 dy, float many, float show) {
	const vec3 CELLS = vec3(0.06, 0.10, 0.19);
	const vec3 TURNS = vec3(0.71, 1.93, 2.77);
	for (int k = 0; k < 3; k++) {
		Bit b = tp_bit(xz, CELLS[k], TURNS[k], 0.30, 0.85);
		if (max(abs(b.o.x), abs(b.o.y)) > 0.49 || fract(b.h.z * 5.3 + b.h.y * 2.1) > many * (0.15 + 1.1 * smoothstep(0.35, 0.75, sn_noise(b.mid * 0.9 + 7.0))) * (k == 2 ? 0.28 : 0.8)) {
			continue;
		}
		vec4 t = tp_picture(b, 56.0, 8.0, dx, dy);
		vec3 pc = mix(vec3(0.075, 0.064, 0.050), vec3(0.200, 0.182, 0.152), fract(b.h.w * 7.9)) * (0.45 + 0.9 * t.r);
		c = mix(c, pc, t.a * show);
		hgt = mix(hgt, 0.55 + t.r * 0.45, t.a * show);
	}
}

// Crumbs of earth. The two grains are turned against each other: value noise
// lies on a square grid, and on bare ground its rows showed as faint lines.
float tp_crumb(vec2 xz) {
	return sn_noise(mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * xz * 14.0) * 0.6 + sn_noise(mat2(vec2(0.36, -0.93), vec2(0.93, 0.36)) * xz * 37.0) * 0.4;
}

// Adds the close-up detail to base colour c. earth: soil colour, worn: 0..1
// how bare it is here, leaves: 0..1 how many lie about. dist: metres to the eye.
vec3 tp_detail(vec3 c, vec2 xz, vec2 dx, vec2 dy, vec3 earth, float worn, float leaves, float dist, out float hgt) {
	float near = 1.0 - smoothstep(5.0, 20.0, dist);
	float mid = 1.0 - smoothstep(30.0, 90.0, dist);
	float tus = sn_noise(xz * 2.3 + 5.0) * 0.6 + sn_noise(xz * 6.1 - 9.0) * 0.4;
	hgt = tus;
	c *= mix(1.0, 0.72 + 0.56 * tus, 0.35 + 0.45 * mid);
	float seen = 1.0 - smoothstep(16.0, 42.0, dist);   // past that it is one tone anyway
	if (seen > 0.01) {
		vec3 sw = tp_sward(xz, dx, dy);
		hgt = mix(tus, sw.g * 0.75 + tus * 0.25, near);
		vec3 blade = tp_blade_hue(c, sw.b) * mix(0.12, 2.15, sw.r);
		c = mix(c, blade, seen * (1.0 - worn * 0.6));
	}
	if (near > 0.01) {
		tp_clover(c, hgt, xz, dx, dy, 1.0 - worn, near);
	}
	// trodden through to the soil, with crumbs and small stones
	float open = worn + (tus - 0.5) * 0.5;
	if (open + 0.225 * near > 0.35) {
		float crumb = tp_crumb(xz);
		float w = smoothstep(0.35, 0.75, open + (crumb - 0.5) * 0.45 * near);
		c = mix(c, earth * (0.62 + 0.75 * crumb), w);
		hgt = mix(hgt, crumb * 0.5, w);
	}
	float fallen = 1.0 - smoothstep(24.0, 60.0, dist);
	if (fallen > 0.01) {
		tp_fallen(c, hgt, xz, dx, dy, leaves, fallen);
	}
	return c;
}

// The meadow from afar. Up close the blades give it depth; past them it was one
// smooth green, like felt. Here are the tussocks with their shaded side, dry
// stands of seed heads, damp hollows and drifts of flowers, all metres wide.
// wide: metres of ground under one pixel, length(fwidth(xz)).
vec3 tp_afar(vec3 c, vec2 xz, float wide, float dist, float worn, float wood) {
	float far = smoothstep(22.0, 62.0, dist) * (1.0 - worn * 0.7);
	if (far < 0.01) {
		return c;
	}
	mat2 turn = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86));
	vec2 q = turn * xz;
	float fine = 1.0 - smoothstep(0.35, 1.3, wide);
	float big = sn_fbm(q * 0.115 + 31.0);
	float tuft = sn_noise(q * vec2(0.62, 0.71) + big * 2.0) * 0.55 + sn_noise(q.yx * 1.55 + 17.0) * 0.45 * fine + 0.225 * (1.0 - fine);
	// what the blades' own shade takes away near by, and where it lies deepest
	vec3 f = c * mix(0.52, 1.22, smoothstep(0.18, 0.82, tuft * 0.62 + big * 0.38));
	f = mix(f, f * vec3(0.72, 0.92, 0.80), smoothstep(0.52, 0.68, sn_fbm(q * 0.052 + 90.0)));       // damp and lush
	if (wood < 1.0) {
		float dry = smoothstep(0.55, 0.74, sn_fbm(q * 0.071 - 44.0) + (tuft - 0.5) * 0.22);
		f = mix(f, f * vec3(1.42, 1.16, 0.80), dry * (1.0 - wood) * 0.8);                                // seed heads
		if (fine > 0.0) {
			float drift = smoothstep(0.60, 0.78, sn_fbm(q * 0.093 + 140.0) + (tuft - 0.5) * 0.30) * fine * (1.0 - wood);
			if (drift > 0.0) {
				float kind = sn_noise(q * 0.021 + 5.0);
				vec3 bloom = kind < 0.42 ? vec3(0.44, 0.42, 0.27) : (kind < 0.6 ? vec3(0.50, 0.37, 0.09) : vec3(0.30, 0.22, 0.34));      // never paler than the grass can bear: it read as spilt lime
				f = mix(f, bloom, drift * 0.34 * smoothstep(0.35, 0.8, sn_noise(q * 2.6 + 60.0)));
			}
		}
	}
	return mix(c, f, far);
}
