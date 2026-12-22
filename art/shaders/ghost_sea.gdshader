shader_type spatial;
// The underside of a sea that is not there any more (places/leviathan.gd).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float strength : hint_range(0.0, 1.0) = 0.0;
varying vec2 v_p;

void vertex() { v_p = VERTEX.xz; }

float web(vec2 p) {                       // light folded by waves: bright seams between cells
	vec2 w = vec2(sn_noise(p * 0.7 + TIME * 0.21), sn_noise(p * 0.7 + 9.0 - TIME * 0.17)) - 0.5;
	float a = abs(sn_noise(p + w * 1.6) - 0.5);
	float b = abs(sn_noise(p * 1.7 - w * 1.3 + 4.0) - 0.5);
	return pow(1.0 - clamp(min(a, b * 1.2) * 5.0, 0.0, 1.0), 3.0);
}

void fragment() {
	float far = smoothstep(95.0, 35.0, length(v_p));
	float s = web(v_p * 0.085);
	ALBEDO = (vec3(0.03, 0.12, 0.20) + vec3(0.35, 0.75, 0.95) * s) * strength * far * 0.55;
}
