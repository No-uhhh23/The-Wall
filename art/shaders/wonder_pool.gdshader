shader_type spatial;
// The Other Sky (scripts/wonders/kinds/star_pool.gd): a mirror of somewhere else.
// What it shows depends only on where you look from, as a real reflection would.
render_mode unshaded, cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 drops[4];              // x, z, seconds since, strength
uniform float over = -1.0;          // 0..1 while something crosses
uniform vec2 toward = vec2(0.0, 1.0); // the way it is seen from, so that it crosses in view
uniform float gone = 0.0;           // how many of its stars are out
varying vec3 v_l;

void vertex() { v_l = VERTEX; }

vec3 stars(vec2 p, float scale, float seed) {
	vec2 q = p * scale;
	vec2 id = floor(q);
	vec3 sum = vec3(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 c = id + vec2(float(i), float(j));
		float h = sn_hash(c + seed);
		if (h < 0.55) continue;
		vec2 at = c + vec2(sn_hash(c + seed + 3.1), sn_hash(c + seed + 7.7));
		float big = pow(sn_hash(c + seed + 11.3), 7.0);
		float d = length(q - at);
		float s = exp(-d * d * mix(260.0, 50.0, big)) * mix(0.35, 1.4, big);
		s *= step(gone, 0.02 + 0.97 * sn_hash(c + seed + 19.0));
		s *= 0.8 + 0.2 * sin(TIME * (1.0 + 3.0 * h) + h * 90.0);
		sum += s * mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.80, 0.58), step(0.8, sn_hash(c + seed + 23.0)));
	}
	return sum;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 slope = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 a = v_l.xz - drops[i].xy;
		float d = length(a);
		float t = drops[i].z;
		float x = d - t * 1.3;
		slope += normalize(a + 0.0001) * sin(x * 13.0) * exp(-x * x * 5.0) * exp(-t * 0.8) * drops[i].w * 0.16;
	}
	slope += (vec2(sn_noise(v_l.xz * 1.3 + TIME * 0.05), sn_noise(v_l.zx * 1.3 - TIME * 0.05 + 9.0)) - 0.5) * 0.012;
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec3 r = reflect(view, normalize(mat3(MODEL_MATRIX) * vec3(slope.x, 1.0, slope.y)));
	r = transpose(mat3(MODEL_MATRIX)) * r;                         // the same sky whichever way the pool is turned
	vec2 p = r.xz / max(r.y + 0.35, 0.15);                         // that other dome, laid flat
	vec3 c = mix(vec3(0.006, 0.008, 0.020), vec3(0.018, 0.022, 0.045), smoothstep(0.4, 1.8, length(p)));
	float band = exp(-pow((p.x * 0.7 - p.y * 0.6 + 0.25 * sn_fbm(p * 1.8)) / 0.42, 2.0));
	float dust = sn_fbm(p * 3.2 + 4.0);
	c += (vec3(0.055, 0.050, 0.095) * band * dust + vec3(0.075, 0.035, 0.040) * band * smoothstep(0.5, 0.8, sn_fbm(p * 5.0 + 20.0)) * 0.7) * (1.0 - gone * 0.8);
	vec3 s = stars(p, 9.0, 1.0) + stars(p, 19.0, 40.0) * 0.6 * (0.4 + band);
	// Two moons: one whole and close, one a thin nail.
	vec2 m = (p - vec2(0.36, 0.98)) / 0.25;
	float disc = 1.0 - smoothstep(0.97, 1.0, length(m));
	float craters = sn_fbm(m * 2.3 + 3.0) * 0.6 + sn_noise(m * 7.0) * 0.25;
	float lit = clamp(dot(vec3(m, sqrt(max(1.0 - dot(m, m), 0.0))), normalize(vec3(-0.5, 0.35, 0.75))), 0.0, 1.0);
	c = mix(c + s, vec3(0.62, 0.55, 0.47) * (0.45 + 0.75 * craters) * lit + 0.008, disc);
	vec2 m2 = (p - vec2(-0.52, 0.72)) / 0.085;
	float nail = (1.0 - smoothstep(0.96, 1.0, length(m2))) * smoothstep(0.93, 1.0, length(m2 - vec2(0.33, 0.12)));
	c = mix(c, vec3(0.62, 0.70, 0.80), nail);
	c += vec3(0.10, 0.09, 0.08) * exp(-dot(m, m) * 0.5) * 0.35;
	// What goes over: long, finned, blotting out the stars.
	if (over >= 0.0) {
		vec2 q = vec2(dot(p, vec2(toward.y, -toward.x)), dot(p, toward)) - vec2(mix(-2.6, 2.6, over), 1.05 + 0.14 * sin(over * 5.0));
		q *= 1.75;
		q.y += 0.07 * sin(q.x * 3.0 + over * 22.0);
		float x = clamp((q.x + 1.15) / 2.3, 0.0, 1.0);
		float girth = 0.30 * pow(sin(pow(x, 0.62) * PI), 0.8) + 0.012;
		float body = smoothstep(0.015, -0.015, abs(q.y) - girth * step(abs(q.x), 1.15));
		float fin = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 f = q - vec2(0.55 - float(i) * 0.36, 0.0);
			f.x += abs(f.y) * 0.75 + 0.06 * sin(over * 26.0 - float(i) * 1.3) * abs(f.y) * 4.0;
			fin = max(fin, smoothstep(0.012, -0.012, abs(f.x) - 0.10 * (1.0 - abs(f.y) / (0.72 - 0.11 * float(i)))) * step(abs(f.y), 0.72 - 0.11 * float(i)));
		}
		float dark = max(body, fin);
		c = mix(c, vec3(0.002, 0.002, 0.005), dark);
		c += vec3(0.055, 0.075, 0.13) * body * smoothstep(0.09, 0.0, girth - abs(q.y)) * step(q.y, 0.0) + vec3(0.016, 0.020, 0.036) * fin * (1.0 - body);
		vec2 e = (q - vec2(0.86, -0.035)) / 0.022;
		c += vec3(0.75, 0.42, 0.12) * exp(-dot(e, e) * 0.5);
	}
	// A little of our own sky at the edge, so that it is still water.
	float f = pow(1.0 - clamp(-view.y, 0.0, 1.0), 5.0);
	c += vec3(0.05, 0.065, 0.085) * f;
	ALBEDO = c;
}      // FIRST_PASS
}
