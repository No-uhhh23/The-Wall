shader_type spatial;
// The small cloud over The Standing Rain: soft puffs that always face you.
// INSTANCE_CUSTOM: two random numbers and how high in the cloud it is.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float day = 1.0;
uniform vec3 tint = vec3(1.0);
varying vec3 v_c;

void vertex() {
	v_c = INSTANCE_CUSTOM.xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV - 0.5;
	float n = sn_fbm(UV * 3.2 + v_c.xy * 40.0);
	float d = length(p) * 2.0 + (n - 0.5) * 0.75;
	float near = smoothstep(1.0, 7.0, length(VERTEX));            // it thins as you put your head in it
	float top = clamp(0.5 - p.y * 0.9 + (v_c.z - 0.5) * 0.7 + (n - 0.5) * 0.6, 0.0, 1.0);
	vec3 lit = mix(vec3(0.27, 0.285, 0.33), vec3(0.86, 0.87, 0.90), top * top);
	ALBEDO = lit * tint * mix(vec3(0.060, 0.075, 0.12), vec3(1.0), day);
	ALPHA = smoothstep(0.95, 0.25, d) * 0.62 * near;
}
