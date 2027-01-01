shader_type spatial;
// Placeholder ground shader for the land beyond. Colour comes from the
// terrain mesh's vertex colours (biome ground vs rock by slope); this adds
// soft world-space mottling and rock banding so large areas are not flat.
// Fallback only: beyond.gd uses res://art/materials/terrain_beyond.tres
// (the shared toon terrain) when it exists.
render_mode cull_back, diffuse_burley, specular_disabled;

uniform float mottle_strength = 0.12;
uniform float band_strength = 0.10;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 c = COLOR.rgb;  // linear
	float m = vnoise(world_pos.xz * 0.08) * 0.6 + vnoise(world_pos.xz * 0.6) * 0.4;
	c *= 1.0 + (m - 0.5) * 2.0 * mottle_strength;
	// Horizontal strata on steep faces.
	float steep = 1.0 - smoothstep(0.55, 0.8, world_normal.y);
	float band = vnoise(vec2(world_pos.y * 0.35, (world_pos.x + world_pos.z) * 0.02));
	c *= 1.0 + (band - 0.5) * 2.0 * band_strength * steep;
	ALBEDO = c;
	ROUGHNESS = 0.95;
}      // FIRST_PASS
}
