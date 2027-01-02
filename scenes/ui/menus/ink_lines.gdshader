shader_type canvas_item;
// What scripts/ui/menus/ink_pen.gd drew: see there for what its corners carry.
uniform float mpp = 0.3;         // metres a pixel
uniform float ui = 1.0;          // pixels a unit of the pen
uniform sampler2D stamps : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D houses : filter_linear_mipmap_anisotropic, repeat_disable;      // art/map/town.webp
const vec3 INK = vec3(0.17, 0.115, 0.085);
varying vec2 at;
varying float fills;
varying float thin;              // how much is left of a fine stroke when the sheet is small

void vertex() {
	thin = 1.0;
	at = VERTEX;
	fills = UV.x > 50.0 || length(UV) > 0.0 ? 0.0 : 1.0;
	if (UV.x > 50.0 && UV.x < 150.0) {      // a tree: from far off fewer details and larger crowns, so that they close up to a wood
		vec2 q = fract((UV - 100.0) * vec2(8.0, 12.0)) - vec2(0.5, 0.94);      // from its foot
		if (UV.x > 110.0) q.x = -q.x;      // this one is drawn the other way round
		VERTEX += q * 7.0 * smoothstep(0.20, 0.55, mpp * ui);
	}
	if (UV.x < 50.0) {
		float w = length(UV) * 2.0;
		VERTEX += UV * ui * mpp;
		if (w > 0.0 && w < 0.42) thin = 1.0 - smoothstep(0.10, 0.24, mpp * ui);
	}
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	if (fills > 0.99) {      // thin colour lies unevenly on old paper
		float pool = noise(at * 0.55) * 0.6 + noise(at * 2.1 + 9.0) * 0.4;
		float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
		COLOR.rgb = mix(COLOR.rgb, vec3(0.855, 0.775, 0.615) * (0.25 + l), 0.30) * (0.94 + 0.10 * pool);
	}
	if (UV.x > 150.0) {
		COLOR = texture(houses, UV - 200.0);
	} else if (UV.x > 50.0) {
		vec3 s = texture(stamps, UV - vec2(UV.x > 110.0 ? 120.0 : 100.0, 100.0)).rgb;
		COLOR = vec4(mix(COLOR.rgb * (0.42 + 0.72 * s.b), INK, s.r), max(s.g, s.r) * COLOR.a);
	} else COLOR.a *= thin;
}
