shader_type spatial;
// The Wall: a small fire (TownMesh.flame). One card per fire that turns to
// the viewer; tongues of flame are cut out of rising noise, hot at the root.
//
// VERTEX  foot of the fire (every corner)    UV.x  -half width .. +half width
// UV.y    0 at the foot, height at the top
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.42, 0.1);
uniform float energy = 1.55;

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

// One tongue: how far inside it p lies (0 at its skin, 1 in its heart).
float tongue(vec2 p, float at, float wide, float tall, float seed, float t) {
	float y = p.y / tall;
	if (y > 1.0) return 0.0;
	float sway = (sn_noise(vec2(seed, y * 1.7 - t * 1.5)) - 0.5) * 1.0 * y
		+ (sn_noise(vec2(seed + 9.0, y * 4.5 - t * 3.1)) - 0.5) * 0.35 * y;
	float w = wide * pow(1.0 - y, 0.75) * (0.55 + 0.45 * smoothstep(0.0, 0.22, y));
	return clamp(1.0 - abs(p.x - at * (1.0 - y * 0.55) - sway) / max(w, 0.001), 0.0, 1.0);
}

void fragment() {
	vec2 p = v_p;
	float t = TIME + v_seed;
	float beat = 0.88 + 0.12 * sn_noise(vec2(t * 2.3, v_seed));
	float f = tongue(p, 0.0, 0.50, 0.95 * beat, v_seed, t);
	f = max(f, tongue(p, -0.42, 0.34, 0.60 + 0.16 * sn_noise(vec2(t * 1.7, 3.0)), v_seed + 17.0, t * 1.15));
	f = max(f, tongue(p, 0.40, 0.36, 0.66 + 0.16 * sn_noise(vec2(t * 1.9, 7.0)), v_seed + 31.0, t * 1.08));
	// Rising gaps tear the upper half open.
	float tear = sn_noise(vec2(p.x * 3.4 + v_seed, p.y * 3.2 - t * 2.4)) * 0.7 + sn_noise(vec2(p.x * 8.0, p.y * 7.0 - t * 3.6)) * 0.3;
	f -= smoothstep(0.15, 1.0, p.y) * tear * 0.75;
	float heat = clamp(f * 1.5 - p.y * 0.55, 0.0, 1.0);
	vec3 skin = tint * vec3(0.85, 0.55, 0.6);
	vec3 c = mix(skin, tint * 1.15, smoothstep(0.0, 0.25, heat));
	c = mix(c, mix(tint, vec3(1.0, 0.86, 0.5), 0.62) * 1.2, smoothstep(0.2, 0.65, heat));
	ALBEDO = c * energy;
	ALPHA = smoothstep(0.02, 0.20, f) * (1.0 - smoothstep(0.75, 1.0, p.y) * 0.6) * smoothstep(-0.01, 0.05, p.y);
}
