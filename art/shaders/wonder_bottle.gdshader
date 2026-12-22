shader_type spatial;
// Sea-worn bottles (scripts/wonders/kinds/same_letter.gd): clear in places, blind in others.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 tint = vec3(0.10, 0.22, 0.12);
varying vec3 v_o;
varying float v_i;

void vertex() { v_o = VERTEX; v_i = float(INSTANCE_ID); }

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.4);
	float blind = smoothstep(0.42, 0.72, sn_fbm(vec2(atan(v_o.z, v_o.x) * 0.9, v_o.y * 9.0) + v_i * 3.7) + 0.15 * fract(v_i * 0.618));
	float cork = smoothstep(0.262, 0.266, v_o.y);
	vec3 c = mix(tint * (0.45 + rim), mix(tint, vec3(0.55, 0.58, 0.54), 0.6), blind * 0.8);
	ALBEDO = mix(c, vec3(0.30, 0.19, 0.10) * (0.7 + 0.5 * sn_noise(v_o.xz * 160.0)), cork);
	ROUGHNESS = mix(mix(0.05, 0.75, blind), 0.9, cork);
	SPECULAR = 0.6;
	ALPHA = max(mix(0.45 + 0.45 * rim, 0.94, blind), cork);
}
