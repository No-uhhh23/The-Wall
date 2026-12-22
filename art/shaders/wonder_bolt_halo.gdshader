shader_type spatial;
// The air round The Held Breath: brightest at the middle, nothing at the edge.
render_mode unshaded, cull_back, blend_add, fog_disabled, depth_draw_never, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float power = 1.0;
varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
	// Never thinner than a hair on the screen, however far off.
	VERTEX += NORMAL * max(length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) - 25.0, 0.0) * 0.0060;
}

void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float crawl = sn_noise(vec2(v_p.y * 0.35 - TIME * 0.22, 3.0));
	ALBEDO = vec3(0.24, 0.40, 0.95) * (pow(f, 3.0) * 0.38 + pow(f, 14.0) * 0.5) * power * (0.6 + 0.6 * crawl);
}
