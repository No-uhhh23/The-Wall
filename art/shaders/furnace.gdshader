shader_type spatial;
// The fire in the smith king's breast (scripts/beyond/gate_sights.gd, Stonehorn Rise): banked coals, flames licking up over them.
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

varying vec3 v_m;

void vertex() {
	v_m = VERTEX * 2.0;
}

void fragment() {
	vec2 p = v_m.xy;
	float lick = sn_noise(vec2(p.x * 3.2, p.y * 1.7 - TIME * 1.1)) * 0.6 + sn_noise(vec2(p.x * 7.0 + 4.0, p.y * 3.6 - TIME * 2.0)) * 0.4;
	float coal = sn_noise(p * 6.5 + sn_noise(p * 3.0) * 1.5);
	float up = p.y * 0.5 + 0.5;
	float heat = clamp((1.0 - up) * 0.55 + smoothstep(0.30, 0.72, lick) * (1.15 - up * 0.75), 0.0, 1.0);
	heat *= mix(0.55 + 0.7 * coal, 1.0, smoothstep(0.15, 0.4, up));
	ALBEDO = mix(vec3(0.35, 0.02, 0.0), vec3(1.0, 0.30, 0.03), smoothstep(0.1, 0.5, heat)) * (0.35 + 2.4 * heat) + vec3(1.0, 0.75, 0.35) * pow(heat, 4.0) * 2.2;
}
