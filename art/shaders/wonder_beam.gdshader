shader_type spatial;
// The shaft of The Last of the Daylight (scripts/wonders/kinds/last_daylight.gd): lit dust.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float near = 0.0;                 // 1 while you stand in it
varying vec3 v_l;

void vertex() { v_l = VERTEX; }

void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), VIEW)), 1.7);
	float h = UV.y;
	float motes = sn_fbm(vec2(atan(v_l.z, v_l.x) * 2.0 + v_l.y * 0.05, v_l.y * 0.22 - TIME * 0.03));
	float a = rim * (0.55 + 0.7 * motes) * smoothstep(0.0, 0.015, h) * pow(1.0 - h, 0.8);
	ALBEDO = vec3(1.0, 0.80, 0.50) * a * mix(0.17, 0.05, near);
}
