shader_type spatial;
// The floor of Lily's fountain: glass tesserae laid by hand in rings, an open
// water lily from edge to edge, with the sun's light net playing over it.
// Model space: the middle of the pool is the origin.
render_mode world_vertex_coords;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/garden_water.gdshaderinc"

global uniform vec4 plant_wind;
uniform vec3 centre = vec3(0.0);
uniform float turn = 0.0;
uniform float glow = 0.0;

varying vec3 v_world;
varying float v_net;

const vec3 DEEP = vec3(0.010, 0.085, 0.150);
const vec3 TEAL = vec3(0.020, 0.270, 0.300);
const vec3 AQUA = vec3(0.180, 0.560, 0.540);
const vec3 PALE = vec3(0.700, 0.820, 0.740);
const vec3 GOLD = vec3(0.800, 0.460, 0.080);

// One petal of a ring of n, its tip at radius r1: > 0 inside.
float petal(float a, float r, float n, float r0, float r1, float wide) {
	float w = 6.28318 / n;
	float q = abs(mod(a + w * 0.5, w) - w * 0.5) * r;
	float u = clamp((r - r0) / (r1 - r0), 0.0, 1.0);
	return wide * pow(sin(3.14159 * pow(u, 0.75)), 0.8) - q;
}

vec3 design(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) + turn;
	vec3 c = mix(TEAL, DEEP, smoothstep(1.1, 2.3, r));
	c = mix(c, AQUA, step(0.5, fract(r * 3.2 + 0.18 * sin(a * 16.0))) * 0.22);
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		const float n = 16.0;
		float d = petal(a + f * 0.19635, r, n, 0.25, 2.22 - f * 0.48, 0.24 - f * 0.055);
		vec3 in_c = mix(mix(AQUA, TEAL, 0.45), PALE, (f + 0.4) / 3.0 * (0.55 + 0.45 * smoothstep(0.3, 1.9, r)));
		c = mix(c, in_c, step(0.0, d));
		c = mix(c, GOLD, step(abs(d - 0.012), 0.014) * step(0.3, r));
	}
	c = mix(c, GOLD, step(abs(r - 2.32), 0.02));
	return c;
}

void vertex() {
	v_world = VERTEX;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 p = v_world.xz - centre.xz;
	const float S = 0.043;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ring = floor(r / S);
	float n = max(floor(6.28318 * (ring + 0.5)), 3.0);
	float k = floor((a / 6.28318 + 0.5) * n + ring * 0.37);
	float mid_a = ((k + 0.5 - ring * 0.37) / n - 0.5) * 6.28318;
	float mid_r = (ring + 0.5) * S;
	float lot = sn_hash(vec2(ring, k));
	float lot2 = sn_hash(vec2(k + 7.0, ring * 1.3));
	vec3 c = design(vec2(cos(mid_a), sin(mid_a)) * (mid_r + (lot2 - 0.5) * 0.01));
	c *= 0.72 + 0.6 * lot;
	c = mix(c, c.brg, (lot2 - 0.5) * 0.18);
	// the joints between them, gone in the distance
	vec2 q = vec2(fract(r / S), fract((a / 6.28318 + 0.5) * n + ring * 0.37));
	vec2 e = min(q, 1.0 - q);
	float px = fwidth(r / S);
	float gap = 1.0 - smoothstep(0.05, 0.11 + px, min(e.x, e.y + (lot - 0.5) * 0.04));
	c = mix(c, vec3(0.20, 0.23, 0.20), gap * (1.0 - smoothstep(0.35, 0.9, px)) * 0.8);
	ALBEDO = clamp(c, 0.0, 1.0);
	vec3 wn = normalize(vec3((lot - 0.5) * 0.22, 1.0, (lot2 - 0.5) * 0.22));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = 0.25;
	SPECULAR = 0.5;
	v_net = garden_caustics(p + wn.xz * 0.15, plant_wind.w);
	EMISSION = c * vec3(0.4, 0.95, 1.0) * glow * (0.35 + 0.5 * v_net);
}      // FIRST_PASS
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.2, 0.8, ATTENUATION) : ATTENUATION;
	vec3 lc = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += lc * a * (0.45 + 0.55 * ndl) * (0.72 + (LIGHT_IS_DIRECTIONAL ? v_net * 0.85 : 0.0));
	DIFFUSE_LIGHT += lc * vec3(0.16, 0.24, 0.30) * (1.0 - a) * (LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0) * 0.5;
}
