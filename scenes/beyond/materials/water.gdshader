shader_type spatial;
// Placeholder lake/sea surface for the land beyond. Fallback only:
// beyond.gd uses res://art/materials/water_lake.tres when it exists.
render_mode blend_mix, cull_disabled, depth_draw_always, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.18, 0.48, 0.55);
uniform vec3 deep_color : source_color = vec3(0.04, 0.16, 0.26);

// In whole numbers: with fract() and sin() of large ones a graphics card may round the same corner differently for the
// two cells that share it, and the water fell apart into square tiles.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) >> 8u) / 16777216.0;
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * 0.15;
	float t = TIME * 0.4;
	float nx = vnoise(p + vec2(t, 0.0)) - vnoise(p * 1.7 - vec2(0.0, t));
	float nz = vnoise(p.yx + vec2(0.0, t)) - vnoise(p.yx * 1.3 + vec2(t, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(nx * 0.25, 1.0, nz * 0.25, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep_color, shallow_color, 0.4 + 0.3 * nx);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = mix(0.72, 0.95, fres);
}
