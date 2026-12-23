shader_type spatial;
// The Wall: where a thin fall of water lands in a pool. A flat card just above the
// water, UV 0..1 across it: a churn of bubbles in the middle and rings running out.
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float churn = 0.13;     // how much of the card the bubbles fill
uniform float rings = 7.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float n = sn_noise(p * 5.0 + vec2(TIME * 0.7, -TIME * 0.5));
	float r = length(p) + (n - 0.5) * 0.06;
	float fade = 1.0 - smoothstep(0.15, 1.0, r);
	float phase = r * rings * 6.2832 - TIME * 7.0;
	float crest = smoothstep(0.55, 1.0, sin(phase)) * fade * fade * smoothstep(0.2, 0.6, n + 0.15);
	float bubbles = sn_noise(p * 26.0 + vec2(sin(TIME * 3.0), TIME * 1.9)) * 0.6 + sn_noise(p * 51.0 - TIME * 2.3) * 0.4;
	float foam = (1.0 - smoothstep(churn * 0.5, churn * 2.0, r)) * smoothstep(0.3, 0.6, bubbles);
	vec2 away = p / max(r, 0.02) * cos(phase) * fade * 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(away.x, 1.0, away.y, 0.0)).xyz);
	ALBEDO = mix(vec3(0.62, 0.80, 0.84), vec3(0.93, 0.96, 0.96), foam);
	ALPHA = max(crest * 0.34, foam * 0.8);
	ROUGHNESS = mix(0.12, 0.8, foam);
}
