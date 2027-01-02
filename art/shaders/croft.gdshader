shader_type spatial;
// What the farms outside the town are made of (scripts/outpost/reach/places/steading.gd): limewash over field stones,
// mud with chopped straw in it, trodden earth, the stones themselves, hessian. Photographed soil, rock and moss
// (the lands' own) under what hands and years have done to it.
// UV for 0, 1 and 2: metres along the wall and over the floor; the wall with the hearth in it lies about x = 100.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform int kind = 0;      // (moss on a roof, which has holes in it, is roof_moss.gdshader)  0 limewash, 1 mud, 2 floor, 3 stone, 4 hessian, 8 an old sail
uniform float moss = 1.0;      // (on stone)
uniform float beasts = 0.0;      // (on limewash) rubbed greasy by their flanks, muck thrown up below
uniform vec3 tone : source_color = vec3(0.70, 0.645, 0.54);
uniform sampler2DArray albedo_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float night_amount;
global uniform vec2 rain_wet;

const float ROCK = 10.0;
const float MOSSY = 12.0;
const float DIRT = 9.0;

varying vec3 v_at;
varying vec3 v_n;

vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float h1(float n) { return fract(sin(n * 127.1 + 3.1) * 43758.5453); }
float lum(vec3 c) { return dot(c, vec3(0.30, 0.59, 0.11)); }

// how far it is to the nearest crack, and which piece one is in
vec3 cracks(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 mg = vec2(0.0), mr = vec2(0.0);
	float md = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 r = g + h2(i + g) - f;
		float d = dot(r, r);
		if (d < md) { md = d; mr = r; mg = g; }
	}
	float edge = 8.0;
	for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
		vec2 g = mg + vec2(float(x), float(y));
		vec2 r = g + h2(i + g) - f;
		if (dot(mr - r, mr - r) > 0.00001) { edge = min(edge, dot(0.5 * (mr + r), normalize(r - mr))); }
	}
	return vec3(edge, h2(i + mg));
}

// how high the limewash stands, metres; y: how much of the newest coat is left
vec2 lime(vec2 p) {
	vec4 a = texture(noise_tex, p / 1.9);
	vec4 b = texture(noise_tex, p * vec2(0.9, 1.3) / 0.62 + 0.37);
	vec4 g = texture(noise_tex, p / 0.17);
	vec2 q = p + (a.xy - 0.5) * 0.5;
	float brush = texture(noise_tex, vec2(q.x * 0.9 + q.y * 0.35, q.y * 7.0 - q.x * 1.2)).g;      // the bristles
	vec4 w = texture(noise_tex, p / 4.7 + 0.6);
	float coat = smoothstep(0.405 - 0.25 * beasts, 0.455 + 0.05 * beasts, w.b * 0.62 + b.r * 0.26 + g.g * 0.12);
	return vec2((a.g - 0.5) * 0.020 + (b.g - 0.5) * 0.010 + (g.r - 0.5) * 0.0032 + (brush - 0.5) * 0.0014 + coat * 0.0016, coat);
}

// `n` leaned by a height that changes by d.x a metre along u and d.y along v
vec3 lean(vec3 n, vec3 at, vec2 uv, vec2 d) {
	vec3 px = dFdx(at);
	vec3 py = dFdy(at);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	float det = ux.x * uy.y - uy.x * ux.y;
	if (abs(det) < 1e-12) { return n; }
	vec3 t = (px * uy.y - py * ux.y) / det;
	vec3 b = (py * ux.x - px * uy.x) / det;
	return normalize(n - t * d.x / max(dot(t, t), 0.05) - b * d.y / max(dot(b, b), 0.05));
}

float w_noise(vec2 p) { return texture(noise_tex, p / 0.9 + 0.21).g; }

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// photographed ground laid on from the side the face looks to
vec4 photo(float layer, vec3 p, vec3 w, out vec3 bend) {
	vec4 a = vec4(0.0);
	bend = vec3(0.0);
	if (w.x > 0.0) { vec2 t = texture(normal_rough, vec3(p.z, -p.y, layer)).rg * 2.0 - 1.0; a += texture(albedo_height, vec3(p.z, -p.y, layer)) * w.x; bend += vec3(0.0, t.y, t.x) * w.x; }
	if (w.y > 0.0) { vec2 t = texture(normal_rough, vec3(p.xz, layer)).rg * 2.0 - 1.0; a += texture(albedo_height, vec3(p.xz, layer)) * w.y; bend += vec3(t.x, 0.0, -t.y) * w.y; }
	if (w.z > 0.0) { vec2 t = texture(normal_rough, vec3(p.x, -p.y, layer)).rg * 2.0 - 1.0; a += texture(albedo_height, vec3(p.x, -p.y, layer)) * w.z; bend += vec3(t.x, t.y, 0.0) * w.z; }
	return a;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 flat_n = normalize((INV_VIEW_MATRIX * vec4(cross(dFdy(VERTEX), dFdx(VERTEX)), 0.0)).xyz);
	vec3 n = normalize(v_n);
	vec3 w = pow(abs(mix(n, flat_n * sign(dot(flat_n, n) + 1e-4), 0.6)), vec3(5.0));
	w = max(w / (w.x + w.y + w.z) - 0.06, vec3(0.0));
	w /= w.x + w.y + w.z;
	vec3 c = tone;
	float rough = 0.95;
	float shade = 1.0;
	float shine = 0.18;
	vec4 big = texture(noise_tex, UV / 3.3);
	// soot: over the hearth, and up where the smoke hangs
	vec2 from = UV - vec2(100.0, 1.15);
	float up = from.y > 0.0 ? length(from * vec2(1.25, 0.62)) : length(from * vec2(1.1, 0.35));
	float soot = (1.0 - smoothstep(0.15, 1.25, up + (big.g - 0.5) * 0.6 + (texture(noise_tex, UV / 0.7).g - 0.5) * 0.35)) * 0.96;
	bool round_room = UV.x < -100.0 && UV.x > -300.0;      // a fire in the middle of the floor smokes all of its walls
	soot = max(soot, round_room ? smoothstep(1.15, 2.55, UV.y + (big.r - 0.5) * 1.0 + (texture(noise_tex, UV / 0.45).g - 0.5) * 0.25) * 0.80 : smoothstep(2.1, 4.6, UV.y + (big.r - 0.5) * 1.2) * 0.6);

	if (kind == 0) {
		vec2 p = UV;
		vec2 h = lime(p);
		const float STEP = 0.004;
		vec2 d = vec2(lime(p + vec2(STEP, 0.0)).x - h.x, lime(p + vec2(0.0, STEP)).x - h.x) / STEP;
		vec4 fine = texture(noise_tex, p / 0.45);
		vec3 k = cracks((p + (fine.xy - 0.5) * 0.10) * vec2(1.15, 0.85));
		float open = smoothstep(0.54, 0.64, big.b * 0.8 + fine.r * 0.2);      // only where the wall has moved
		float crack = (1.0 - smoothstep(0.0008, 0.0042, k.x)) * open;
		vec3 under = tone * vec3(0.93, 0.885, 0.80);      // the coats of other years are yellower
		c = mix(under, tone, h.y) * (0.80 + 0.40 * texture(noise_tex, p / 5.3 + 0.2).r) * (0.94 + 0.12 * fine.g);
		c = mix(c, tone * vec3(0.27, 0.22, 0.17), crack * 0.85);
		// wet climbs out of the ground and leaves its line
		float damp = UV.y + (big.g - 0.5) * 0.55 + (fine.b - 0.5) * 0.12;
		c *= mix(vec3(0.60, 0.565, 0.47), vec3(1.0), smoothstep(0.10, 0.52, damp));
		c = mix(c, c * vec3(0.78, 0.84, 0.60), (1.0 - smoothstep(0.0, 0.34, damp)) * smoothstep(0.45, 0.6, fine.r));
		c *= 1.0 - 0.16 * smoothstep(0.035, 0.0, abs(damp - 0.50));
		// mud kicked up
		c = mix(c, vec3(0.15, 0.11, 0.075), smoothstep(0.64, 0.68, texture(noise_tex, p / 0.11).b + 0.10 - UV.y * 0.35) * 0.55 * (1.0 - beasts));
		c = mix(c, vec3(0.040, 0.034, 0.030), soot * (0.90 + 0.15 * (fine.g - 0.5) * 2.0));
		rough = 0.93 - 0.18 * soot;
		if (beasts > 0.0) {
			float soft = (fine.g - 0.5) * 0.10;
			float thin = smoothstep(0.50, 0.62, big.g * 0.7 + w_noise(p * 0.5) * 0.3 + soft - 0.03 * UV.y);      // the lime is nearly off in places
			c = mix(c, vec3(0.25, 0.195, 0.135) * (0.75 + 0.5 * fine.g), thin * 0.55);
			float flank = smoothstep(0.50, 0.10, abs(UV.y + (big.r - 0.5) * 0.45 - 0.88)) * (0.75 + 0.5 * big.b);
			c = mix(c, vec3(0.105, 0.072, 0.045), clamp(flank, 0.0, 1.0) * 0.74);
			rough = mix(rough, 0.5, clamp(flank, 0.0, 1.0));
			float muck = smoothstep(0.50, 0.02, UV.y + (w_noise(p * 2.0) - 0.5) * 0.9 + soft * 2.0);
			c = mix(c, vec3(0.095, 0.072, 0.040) * (0.7 + 0.6 * fine.g), muck * 0.88);
		}
		NORMAL = lean(NORMAL, VERTEX, UV, d * 0.95 + vec2(0.0));
		shade = 1.0 - crack * 0.5;
	} else if (kind == 1 || kind == 2) {
		float tile = kind == 1 ? 0.8 : 1.15;
		vec3 bend;
		vec4 a = photo(DIRT, v_at / tile, w, bend);
		vec4 fine = texture(noise_tex, UV / 0.5);
		float l = lum(a.rgb) / max(0.02, lum(textureLod(albedo_height, vec3(0.5, 0.5, DIRT), 9.0).rgb));
		c = tone * mix(1.0, clamp(l, 0.35, 1.8), kind == 1 ? 0.8 : 0.62) * (0.82 + 0.36 * big.g);
		// chopped straw in the mud, trodden in on the floor
		vec2 q = UV * 22.0;
		vec2 id = floor(q);
		vec2 o = h2(id);
		float t = o.x * 6.283;
		vec2 f = (fract(q) - 0.5) * mat2(vec2(cos(t), -sin(t)), vec2(sin(t), cos(t)));
		float bit = smoothstep(0.050, 0.025, abs(f.y + 0.10 * f.x * f.x)) * smoothstep(0.42, 0.36, abs(f.x)) * step(kind == 1 ? 0.45 : 0.86, o.y);
		c = mix(c, vec3(0.42, 0.33, 0.185) * (0.6 + 0.6 * o.y), bit * 0.65);
		vec3 k = cracks((UV + (fine.xy - 0.5) * 0.06) * (kind == 1 ? 9.0 : 4.2));
		float crack = (1.0 - smoothstep(0.01, kind == 1 ? 0.06 : 0.035, k.x)) * smoothstep(kind == 1 ? 0.48 : 0.63, kind == 1 ? 0.60 : 0.72, big.b * 0.6 + fine.g * 0.4);
		c *= 1.0 - 0.6 * crack;
		shade = 1.0 - 0.5 * crack;
		float keep = 1.0;
		if (kind == 2) {
			// where feet go it is hard, dark and nearly polished; dust lies by the walls
			// (from the door to the fire, and round the table)
			vec2 way = vec2(-3.2, -1.7);
			vec2 o2 = UV - vec2(0.95, 1.9);
			float path = length(o2 - way * clamp(dot(o2, way) / dot(way, way), 0.0, 1.0));
			float worn = smoothstep(1.15, 0.25, path + (big.r - 0.5) * 0.9);
			c *= mix(vec3(1.22, 1.17, 1.05), vec3(0.78, 0.73, 0.66), worn);
			c = mix(c, vec3(0.25, 0.20, 0.145) * (0.7 + 0.5 * l), smoothstep(0.45, 0.85, fine.b * 0.3 + big.g * 0.7) * 0.3);      // ash, carried about
			rough = mix(0.96, 0.66, worn * (1.0 - smoothstep(1.0, 1.5, l)));
			shine = 0.3;
			keep = mix(0.9, 0.45, worn);
		} else {
			c = mix(c, c * vec3(0.62, 0.66, 0.52), 1.0 - smoothstep(-0.1, 0.5, UV.y + (big.g - 0.5) * 0.5));
			c *= 1.0 - 0.3 * rain_wet.x;
			c = mix(c, vec3(0.040, 0.034, 0.030), soot * step(60.0, UV.x));
		}
		n = normalize(n + (bend - n * dot(bend, n)) * 1.3 * keep);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	} else if (kind == 3) {
		float id = floor(UV.x / 100.0);
		float r1 = h1(id);
		float r2 = h1(id + 17.0);
		vec3 p = v_at / 0.95 + r1 * vec3(3.7, 5.3, 7.1);
		vec3 bend;
		vec4 a = photo(ROCK, p, w, bend);
		vec4 wide = texture(noise_tex, (v_at.xz + v_at.y) / 2.1);
		vec4 fine = texture(noise_tex, vec2(v_at.x + v_at.z, v_at.y) / 0.42 + r1);
		float l = lum(a.rgb) / 0.15;
		c = mix(vec3(0.40, 0.385, 0.35), vec3(0.47, 0.41, 0.325), r1);
		c = mix(c, vec3(0.29, 0.285, 0.28), step(0.80, r2));
		c = mix(c, vec3(0.53, 0.50, 0.43), step(r2, 0.12));
		c *= tone / 0.5 * (0.82 + 0.36 * fract(r1 * 7.3)) * mix(1.0, clamp(l, 0.3, 1.9), 0.9);
		c = mix(c, c * vec3(1.22, 0.98, 0.74), smoothstep(0.50, 0.70, wide.r * 0.6 + fine.b * 0.4) * 0.6);
		float spot = smoothstep(0.66, 0.80, fine.r * 0.55 + wide.b * 0.45);
		c = mix(c, vec3(0.43, 0.435, 0.35) * (0.6 + 0.45 * l), spot * 0.38);
		float m = smoothstep(0.55, 0.80, n.y * 0.55 + wide.g * 0.5 + (fine.g - 0.5) * 0.4) * moss;
		if (m > 0.01) {
			vec3 mc = texture(albedo_height, vec3(w.y > 0.5 ? p.xz : vec2(p.x + p.z, -p.y), MOSSY)).rgb * vec3(0.72, 0.90, 0.42);
			c = mix(c, mc, m * 0.85);
		}
		c *= 1.0 - 0.25 * rain_wet.x;
		c *= 1.0 - 0.45 * night_amount * moss;
		n = normalize(n + (bend - n * dot(bend, n)) * 1.5);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		shade = mix(0.6, 1.0, smoothstep(0.3, 0.9, l));
		EMISSION = c * vec3(0.17, 0.135, 0.09) * (1.0 - 0.9 * night_amount);      // light off the grass
	} else if (kind == 7) {      // tilled ground (west_crops.gd): crumbs on top, damp where it was last turned
		vec3 bend;
		vec3 bend2;
		vec4 a = photo(DIRT, v_at / 0.9, w, bend);
		vec4 b = photo(4.0, v_at / 0.34 + 0.31, w, bend2);
		vec4 fine = texture(noise_tex, UV / 0.5);
		float l = lum(a.rgb) / max(0.02, lum(textureLod(albedo_height, vec3(0.5, 0.5, DIRT), 9.0).rgb));
		float l2 = lum(b.rgb) / max(0.02, lum(textureLod(albedo_height, vec3(0.5, 0.5, 4.0), 9.0).rgb));
		c = tone * clamp(l * 0.6 + l2 * 0.5, 0.25, 1.9) * (0.72 + 0.56 * big.g);
		c = mix(c, c * vec3(1.5, 1.42, 1.25), smoothstep(0.50, 0.68, fine.r * 0.6 + big.b * 0.4) * 0.6);      // dried pale
		vec2 q = UV * 15.0;
		vec2 o = h2(floor(q));
		float t = o.x * 6.283;
		vec2 f = (fract(q) - 0.5) * mat2(vec2(cos(t), -sin(t)), vec2(sin(t), cos(t)));
		float heap = smoothstep(0.50, 0.66, texture(noise_tex, UV / 1.7 + 0.13).g);      // lies where it was dropped
		float long_ = 0.10 + 0.32 * fract(o.x * 17.0);
		c = mix(c, vec3(0.29, 0.235, 0.145) * (0.35 + 0.8 * fract(o.y * 31.0)), smoothstep(0.045, 0.02, abs(f.y + 0.3 * (o.x - 0.5) * f.x * f.x)) * smoothstep(long_ + 0.04, long_ - 0.03, abs(f.x)) * step(0.995 - 0.42 * heap * heap, o.y) * 0.65);
		c = mix(vec3(0.215, 0.145, 0.074) * clamp(l * 0.75 + l2 * 0.25, 0.4, 1.7) * (0.8 + 0.4 * big.g), c, smoothstep(0.1, 0.9, COLOR.r + (fine.g - 0.5) * 0.5 * step(0.01, 1.0 - COLOR.r)));      // its edge is trodden into the ground round it
		c *= 1.0 - 0.35 * rain_wet.x;
		n = normalize(n + (bend - n * dot(bend, n)) * 1.2 + (bend2 - n * dot(bend2, n)) * 0.9);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		shade = mix(0.55, 1.0, smoothstep(0.3, 0.9, l2));
	} else if (kind == 4) {
		// every thread over one and under the next
		vec2 q = UV / 0.0052;
		vec4 fine = texture(noise_tex, UV / 0.12);
		q += (fine.xy - 0.5) * 1.2;
		vec2 cell = floor(q);
		vec2 f = fract(q) - 0.5;
		float over = mod(cell.x + cell.y, 2.0);
		float a = over > 0.5 ? cos(f.x * 3.14) * (0.75 + 0.25 * cos(f.y * 3.14)) : cos(f.y * 3.14) * (0.75 + 0.25 * cos(f.x * 3.14));
		float far = smoothstep(0.35, 0.9, max(fwidth(q.x), fwidth(q.y)));
		float thread = over > 0.5 ? h1(cell.x) : h1(cell.y + 300.0);
		vec4 spot = texture(noise_tex, UV / 0.9 + 0.2);
		c = tone * mix((0.50 + 0.62 * a) * (0.80 + 0.40 * thread), 0.86, far) * (0.80 + 0.40 * spot.r);
		c = mix(c, c * vec3(0.70, 0.64, 0.55), smoothstep(0.50, 0.72, spot.b * 0.8 + fine.g * 0.2) * 0.7);
		shade = mix(0.6 + 0.4 * a, 0.9, far);
		vec2 d = vec2(over > 0.5 ? f.x : f.x * 0.3, over > 0.5 ? f.y * 0.3 : f.y) * -1.1 * (1.0 - far);
		NORMAL = lean(NORMAL, VERTEX, UV, d);
	} else if (kind == 8) {
		// canvas that has been to sea: cloths half an arm wide sewn edge to edge, gone grey, salt and rust and mildew in it
		vec4 fine = texture(noise_tex, UV / 0.11);
		vec4 spot = texture(noise_tex, UV / 0.83 + 0.2);
		vec4 big = texture(noise_tex, UV / 2.9 + 0.6);
		float cloth = UV.x / 0.46 + (spot.g - 0.5) * 0.05;
		float which = h1(floor(cloth));
		float seam = abs(fract(cloth) - 0.5) * 2.0;      // 1 at a seam
		c = tone * (0.90 + 0.13 * which) * (0.86 + 0.28 * spot.r) * (0.90 + 0.20 * fine.g);
		c = mix(c, vec3(0.30, 0.285, 0.25) * (0.7 + 0.5 * fine.r), smoothstep(0.42, 0.66, big.b * 0.65 + spot.b * 0.35) * 0.34);      // grey with weather
		c = mix(c, vec3(0.27, 0.145, 0.065), smoothstep(0.60, 0.78, spot.g * 0.6 + big.r * 0.4) * 0.42);      // rust off an old ring
		float runs = texture(noise_tex, vec2(UV.x / 1.1, UV.y / 4.4)).r;
		c *= 1.0 - 0.20 * smoothstep(0.50, 0.75, runs);
		c = mix(c, vec3(0.10, 0.11, 0.075), smoothstep(0.62, 0.72, fine.b * 0.45 + spot.r * 0.55) * 0.26);      // mildew in specks
		c *= 1.0 - 0.24 * smoothstep(0.92, 0.96, seam);
		float stitch = step(0.5, fract(UV.y / 0.021)) * smoothstep(0.80, 0.82, seam) * (1.0 - smoothstep(0.85, 0.87, seam));
		c = mix(c, vec3(0.56, 0.50, 0.38), stitch * 0.16 * (1.0 - smoothstep(0.004, 0.012, fwidth(UV.y))));
		shade = 0.9;
	}
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = shine;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	}
}
