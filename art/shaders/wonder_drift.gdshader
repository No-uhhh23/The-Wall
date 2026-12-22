shader_type spatial;
// Snow heaped against something (scripts/wonders/kinds/walked_ahead.gd): it thins out
// into the land's own snow instead of ending in an edge. COLOR.a = how deep it lies.
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 snow = vec3(0.60, 0.61, 0.625);
varying vec3 v_w;

void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float fine = sn_noise(v_w.xz * 38.0);
	float broad = sn_fbm(v_w.xz * 3.0);
	ALBEDO = snow * (0.90 + 0.09 * fine + 0.12 * broad);
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	ALPHA = smoothstep(0.10, 0.75, COLOR.a + (broad - 0.5) * 0.5);
}
