shader_type spatial;
// The Wall: ploughed earth (scripts/outpost/reach/places/farm_things.gd). The furrows are modelled; this lays the clods,
// crumbs, washed-out stones, damp and last year's stubble on them, in the light the ground round them stands in.
// COLOR: r = height in the furrow (0 its bottom, 1 the back of the ridge), a = how far inside the field (0 at its rim).
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

uniform vec4 dry : source_color = vec4(0.455, 0.365, 0.268, 1.0);
uniform vec4 yard : source_color = vec4(0.56, 0.45, 0.32, 1.0);      // dirt_color of town_ground.gdshader
uniform vec4 damp : source_color = vec4(0.315, 0.238, 0.172, 1.0);

varying vec3 v_world;

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// x = to the nearest clod's heart, y = to the crack beside it, z = which clod
vec3 clods(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 8.0;
	float b = 8.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + h2(i + g) * 0.8 + 0.1 - f);
			if (d < a) { b = a; a = d; id = i + g; }
			else if (d < b) { b = d; }
		}
	}
	return vec3(a, b - a, h2(id).x);
}

// heaped tilth: lumps in lumps, torn by noise, with no tidy cells to be seen
float relief(vec2 p, float near, out float which) {
	vec2 bent = p + (vec2(sn_noise(p * 4.1), sn_noise(p * 4.1 + 19.0)) - 0.5) * 0.22;
	vec3 big = clods(bent * 6.3);
	which = sn_noise(p * 9.0 + 3.0);
	float round_ = 1.0 - big.x * big.x;
	float h = round_ * 0.50 * smoothstep(0.35, 0.95, big.z) * smoothstep(0.0, 0.30, big.y) + sn_fbm(p * 7.0) * 0.55;
	if (near > 0.0) {
		vec3 small = clods(bent * 21.0 + 7.3);
		h += ((1.0 - small.x * small.x) * 0.26 * smoothstep(0.2, 0.8, small.z) * smoothstep(0.0, 0.32, small.y) + sn_noise(p * 52.0) * 0.20 + sn_noise(p * 117.0) * 0.12) * near;
	}
	return h;
}

// bare earth just as town_ground.gdshader paints it (its dirt with open_land at 1), so that the eye finds no seam
vec3 yard_earth(vec2 xz, float near_d, float close) {
	float dents = sn_noise(xz * 2.7 + 4.0) * 0.6 + sn_noise(xz * 6.3) * 0.4;
	float crumb = sn_noise(mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * xz * 14.0) * 0.6 + sn_noise(mat2(vec2(0.36, -0.93), vec2(0.93, 0.36)) * xz * 37.0) * 0.4;
	vec3 dc = yard.rgb * mix(0.60, 0.98, smoothstep(0.25, 0.7, sn_fbm(xz * 0.28 + 21.0))) * (0.80 + 0.40 * sn_fbm(xz * 0.12 + 5.0)) * (0.91 + 0.18 * dents);
	dc = mix(dc, dc * vec3(0.86, 0.90, 0.98), smoothstep(0.5, 0.8, sn_noise(xz * 0.9 + 70.0)) * 0.6);
	dc *= mix(1.0, 0.66 + 0.68 * crumb, near_d);
	float scuff = sn_noise(xz * 19.0 + sn_noise(xz * 5.0) * 3.0) * 0.45 + sn_noise(xz * 61.0) * 0.30 + sn_noise(xz * 173.0) * 0.25;
	return dc * mix(1.0, 0.66 + 0.68 * scuff, close);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	// its rim falls apart into clods and crumbs over the headland
	float ragged = sn_fbm(p * 1.3) * 0.26 + sn_noise(p * 5.1) * 0.20 + sn_noise(p * 21.0) * 0.20 + sn_noise(p * 61.0) * 0.34;
	if (COLOR.a < smoothstep(0.28, 0.74, ragged) * 0.80) discard;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(9.0, 24.0, dist);
	float mid = 1.0 - smoothstep(30.0, 75.0, dist);
	float which;
	float h = relief(p, near, which);
	float e = 0.012;
	float q;
	float hx = (relief(p + vec2(e, 0.0), near, q) - h) / e;
	float hz = (relief(p + vec2(0.0, e), near, q) - h) / e;
	vec3 tilt = (VIEW_MATRIX * vec4(hx, 0.0, hz, 0.0)).xyz * 0.085 * mid;
	NORMAL = normalize(NORMAL - clamp(tilt, vec3(-0.8), vec3(0.8)));
	float torn = (sn_noise(p * 3.1 + 5.0) - 0.5) * 0.55 + (sn_noise(p * 11.0) - 0.5) * 0.60;      // earth falls in clods, not in soft bands
	float wet = smoothstep(0.30, 0.72, sn_fbm(p * 0.23 + 40.0) * 0.75 + (1.0 - COLOR.r + torn) * 0.42);
	vec3 c = mix(dry.rgb, damp.rgb, wet * 0.72);
	c *= mix(0.74, 1.08, smoothstep(0.02, 0.75, COLOR.r + torn * 0.8 + (h - 0.35) * 0.5));
	c *= mix(1.0, 0.46 + 0.86 * h, max(mid, 0.25));
	c *= 0.84 + 0.32 * which;
	c = mix(dry.rgb * vec3(1.16, 1.14, 1.10) * (0.72 + 0.50 * h), c, smoothstep(0.42, 1.0, COLOR.a + (h - 0.5) * 0.4));      // trodden into the headland
	// where it runs out it has dried to the colour of the yard (town_ground.gdshader, dirt)
	float out_ = smoothstep(0.45, 0.98, COLOR.a + (ragged - 0.5) * 0.4);
	c = mix(yard_earth(p, 1.0 - smoothstep(7.0, 24.0, dist), 1.0 - smoothstep(20.0, 45.0, dist)), c, out_);
	c = mix(c, c * vec3(1.05, 0.99, 0.91), smoothstep(0.45, 0.7, sn_noise(p * 0.7 + 9.0)));
	if (near > 0.0) {
		// stones the plough has turned up, and chopped stubble half buried
		vec3 st = clods(p * 5.9 + 31.0);
		float stone = (1.0 - smoothstep(0.13, 0.21, st.x + 0.10 * sn_noise(p * 31.0))) * step(0.93, st.z) * near;
		c = mix(c, vec3(0.185, 0.160, 0.128) * (1.2 - st.x * 1.5), stone);
		vec2 cell = floor(p * 4.0);
		float turn = h2(cell).x * 3.14;
		vec2 b = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (p - (cell + 0.5) / 4.0 - (h2(cell + 7.0) - 0.5) * 0.12);
		float straw = step(0.62, h2(cell + 3.0).y) * (1.0 - smoothstep(0.0022, 0.0042, abs(b.y + 0.35 * b.x * b.x))) * step(abs(b.x), 0.045);
		c = mix(c, vec3(0.27, 0.20, 0.10) * (0.7 + 0.6 * h), straw * near * 0.75);
	}
	v_paint = which;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
