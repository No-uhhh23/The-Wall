shader_type spatial;
// Stillreed's own water: a dark skin over the land's bright one, brown and green
// with peat, nearly a mirror. It thins out toward the shore of the mere.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 peat : source_color = vec3(0.085, 0.115, 0.060);
uniform vec3 weed : source_color = vec3(0.17, 0.21, 0.075);
uniform float reach = 56.0;
varying vec2 v_at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_at = VERTEX.xz;
}

void fragment() {
	float r = length(v_at) + 7.0 * (noise(v_at * 0.11) - 0.5);
	float scum = smoothstep(0.56, 0.80, noise(v_at * 0.23) * 0.6 + noise(v_at * 1.3 + 7.0) * 0.4);
	vec2 q = v_at * 0.9;
	float e = 0.12, t = TIME * 0.12;
	float a = noise(q + t), b = noise(q + vec2(e, 0) + t), c = noise(q + vec2(0, e) + t);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3((a - b) * 0.22, 1.0, (a - c) * 0.22)), 0.0)).xyz);
	ALBEDO = mix(peat, weed, scum * 0.8);
	ROUGHNESS = mix(0.10, 0.65, scum);
	SPECULAR = 0.45;
	ALPHA = (1.0 - smoothstep(reach * 0.72, reach, r)) * mix(0.80, 0.93, scum);
}
