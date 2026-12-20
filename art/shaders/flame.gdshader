shader_type spatial;
// The Wall: a small fire (TownMesh.flame). One card per fire that turns to
// the viewer; tongues of flame are cut out of rising noise, hot at the root.
//
// VERTEX  foot of the fire (every corner)    UV.x  -half width .. +half width
// UV.y    0 at the foot, height at the top
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.42, 0.1);
uniform float energy = 1.2;

varying vec2 v_p;       // -1..1, 0..1
varying flat float v_seed;

void vertex() {
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_seed = fract(foot.x * 0.371 + foot.z * 0.713) * 40.0;
	vec3 to = CAMERA_POSITION_WORLD - foot;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	// Seen from above, the card leans back so the fire keeps its height.
	vec3 lean = -normalize(vec3(to.x, 0.0, to.z) + vec3(0.0, 0.0, 1e-4)) * clamp(to.y / max(length(to), 0.1), 0.0, 0.8);
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + lean);
	vec3 at = foot + side * UV.x + up * (UV.y - 0.06) + normalize(to) * abs(UV.x) * 0.3;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	v_p = vec2(sign(UV.x), UV.y > 0.0 ? 1.0 : 0.0);
}

// Value noise whose cells repeat every 64, so the numbers stay small however
// long the game has run (large ones made the two sides of a cell disagree, and
// the flame showed flat cuts).
float fn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 a = mod(i, 64.0);
	vec2 b = mod(i + 1.0, 64.0);
	return mix(mix(sn_hash(a), sn_hash(vec2(b.x, a.y)), f.x), mix(sn_hash(vec2(a.x, b.y)), sn_hash(b), f.x), f.y);
}

// One tongue: how far inside it p lies (0 at its skin, 1 in its heart).
float tongue(vec2 p, float at, float wide, float tall, float seed, float t) {
	float y = p.y / tall;
	if (y > 1.0) return 0.0;
	float sway = (fn(vec2(seed, y * 1.6 - t * 1.4)) - 0.5) * 0.95 * y
		+ (fn(vec2(seed + 9.0, y * 4.0 - t * 2.9)) - 0.5) * 0.30 * y;
	float w = wide * pow(1.0 - y, 0.8) * (0.6 + 0.4 * smoothstep(0.0, 0.25, y));
	float d = clamp(1.0 - abs(p.x - at * (1.0 - y * 0.6) - sway) / max(w, 0.001), 0.0, 1.0);
	return d * (1.0 - smoothstep(0.7, 1.0, y) * 0.5);
}

void fragment() {
	vec2 p = v_p;
	float t = mod(TIME, 2000.0) + v_seed;
	// the whole fire leans and boils
	p.x += (fn(vec2(p.x * 1.5 + v_seed, p.y * 2.2 - t * 1.9)) - 0.5) * 0.30 * smoothstep(0.05, 0.7, p.y);
	float beat = 0.86 + 0.14 * fn(vec2(t * 2.3, v_seed));
	float f = tongue(p, 0.0, 0.52, 0.96 * beat, v_seed, t);
	f = max(f, tongue(p, -0.40, 0.34, 0.56 + 0.2 * fn(vec2(t * 1.7, 3.0)), v_seed + 17.0, t * 1.15) * 0.9);
	f = max(f, tongue(p, 0.38, 0.36, 0.60 + 0.2 * fn(vec2(t * 1.9, 7.0)), v_seed + 31.0, t * 1.08) * 0.9);
	f = max(f, tongue(p, -0.17, 0.26, 0.72 + 0.2 * fn(vec2(t * 2.2, 11.0)), v_seed + 43.0, t * 1.25) * 0.85);
	f = max(f, tongue(p, 0.2, 0.24, 0.78 + 0.2 * fn(vec2(t * 2.0, 15.0)), v_seed + 57.0, t * 1.2) * 0.85);
	// Rising gaps: they tear the top open and leave darker licks in the body.
	float tear = fn(vec2(p.x * 3.2 + v_seed, p.y * 2.8 - t * 2.3)) * 0.65 + fn(vec2(p.x * 7.5 + v_seed, p.y * 6.0 - t * 3.8)) * 0.35;
	f -= smoothstep(0.05, 0.95, p.y) * tear * 0.72;
	float heat = clamp(f * 1.35 - p.y * 0.42 + (0.5 - tear) * 0.5, 0.0, 1.0);
	vec3 skin = tint * vec3(0.80, 0.42, 0.45);
	vec3 c = mix(skin, tint, smoothstep(0.0, 0.22, heat));
	c = mix(c, mix(tint, vec3(1.0, 0.80, 0.36), 0.6), smoothstep(0.18, 0.55, heat));
	c = mix(c, vec3(1.0, 0.93, 0.70), smoothstep(0.62, 1.0, heat) * 0.8);
	ALBEDO = c * energy * mix(0.75, 1.0, heat);
	ALPHA = smoothstep(0.0, 0.26, f) * smoothstep(-0.02, 0.12, p.y + f * 0.1) * 0.96;
}
