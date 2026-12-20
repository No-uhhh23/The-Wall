shader_type spatial;
// Dug earth for the herb field (ApothecaryHome). COLOR.r: 1 bed, 0 trodden path; COLOR.a fades the rim.
varying vec3 w;
float hash(vec2 v) { return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 v) {
	vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = noise(w.xz * 2.1) * 0.5 + noise(w.xz * 9.0) * 0.3 + noise(w.xz * 31.0) * 0.2;
	if (COLOR.a < 0.25 + n * 0.6) discard;
	vec3 bed = mix(vec3(0.10, 0.065, 0.04), vec3(0.25, 0.17, 0.11), n);
	vec3 path = mix(vec3(0.27, 0.21, 0.14), vec3(0.43, 0.35, 0.25), n);
	ALBEDO = mix(path, bed, smoothstep(0.3, 0.7, COLOR.r + (n - 0.5) * 0.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
