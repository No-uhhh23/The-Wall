shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The crag under the character on the select screen (scripts/ui/select_stage.gd):
// weathered stone, all from noise. Broken layers, cracks, lichen on the worn
// top. The class's colour tints it.

uniform vec4 base_color : source_color = vec4(0.25, 0.25, 0.28, 1.0);
uniform vec4 top_color : source_color = vec4(0.3, 0.32, 0.2, 1.0);

// How many times larger than on the select screen the crag stands: the stone's grain stays its own size.
uniform float grain = 1.0;
// Grass, snow or sand lying over the top of it, 0..1.
uniform float cover : hint_range(0.0, 1.0) = 0.0;

varying vec3 at;
varying vec3 facing;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float relief(vec3 p) {
	vec3 q = p * vec3(1.0, 2.6, 1.0);   // beds lie flat
	float h = noise(q * 4.0) * 0.5 + noise(q * 9.0 + 7.0) * 0.27 + noise(q * 21.0 + 3.0) * 0.14 + noise(p * 48.0) * 0.07;
	float crack = abs(noise(p * 3.3 + noise(p * 7.0) * 0.6 + 20.0) - 0.5);
	if (cover > 0.0) {      // on the mounts' ledge, where one can come close: grit
		h += (noise(p * 110.0) - 0.5) * 0.10 + (noise(p * 240.0) - 0.5) * 0.07;
	}
	return h - (1.0 - smoothstep(0.0, 0.035, crack)) * 0.35;
}

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float h = relief(at * grain);
	// bump from how the relief changes across the screen
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * n - mix(0.055, 0.030, cover) * grad);
	float lichen = smoothstep(0.55, 0.9, normalize(facing).y + (noise(at * 6.0 * grain) - 0.5) * 0.7) * smoothstep(0.35, 0.6, noise(at * 3.0 * grain + 40.0));
	vec3 c = base_color.rgb * mix(0.45, 1.35, smoothstep(0.1, 0.8, h));
	c = mix(c, top_color.rgb * (0.7 + h * 0.6), lichen * 0.75);
	float lies = cover * smoothstep(-0.50, -0.20, at.y + (h - 0.5) * 0.35 + (noise(at * 2.2 * grain + 60.0) - 0.5) * 0.35);
	float blade = noise(at * 64.0 * grain) * 0.6 + noise(at * 150.0 * grain) * 0.4;
	lies *= smoothstep(0.30, 0.44, noise(at * 1.7 * grain + 80.0) * 0.65 + noise(at * 6.0 * grain + 13.0) * 0.35 + (cover - 0.55) * 0.5);      // the rock comes through here and there
	c = mix(c, top_color.rgb * (0.50 + 0.55 * noise(at * 3.0 * grain + 9.0) + 0.30 * noise(at * 14.0 * grain + 2.0) + 0.50 * (blade - 0.5)), lies);
	NORMAL = normalize(mix(NORMAL, n, lies * 0.4));
	ALBEDO = c * smoothstep(-1.5, -0.1, at.y);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}      // FIRST_PASS
}
