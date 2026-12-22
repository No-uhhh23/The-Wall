shader_type spatial;
// The Held Breath (scripts/wonders/kinds/held_lightning.gd): the light itself.
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float power = 1.0;
varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
	// Never thinner than a hair on the screen, however far off.
	VERTEX += NORMAL * max(length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) - 25.0, 0.0) * 0.0011;
}

void fragment() {
	float crawl = sn_noise(vec2(v_p.y * 0.35 - TIME * 0.22, v_p.x * 0.4 + 3.0));
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.62, 0.70, 0.98), vec3(1.0, 0.985, 0.95), smoothstep(0.1, 0.7, f)) * (0.72 + 0.65 * crawl) * (0.9 + power * 0.5);
}
