shader_type spatial;
// White water where something came up out of the sea (scripts/wonders/kinds/audience.gd).
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float t = 0.0;
varying vec3 v_l;

void vertex() { v_l = VERTEX; }

void fragment() {
	vec2 p = v_l.xz / vec2(74.0, 36.0);
	float d = length(p);
	float grow = mix(0.30, 0.95, sqrt(t));
	float n = sn_fbm(v_l.xz * 0.16 + vec2(0.0, TIME * 0.25)) * 0.65 + sn_fbm(v_l.xz * 0.55 - TIME * 0.2) * 0.35;
	float body = smoothstep(grow, grow * 0.35, d);
	float ring = exp(-pow((d - grow) / 0.07, 2.0));
	ALBEDO = vec3(0.80, 0.84, 0.86);
	ALPHA = clamp((body * smoothstep(0.40, 0.62, n) + ring * smoothstep(0.35, 0.6, n)) * smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.65, 1.0, t)), 0.0, 0.92);
}
