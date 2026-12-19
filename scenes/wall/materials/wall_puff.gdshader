shader_type spatial;
// Soft puff for the Wall's particles (breath from the shafts, rockfall dust).
// Colour and alpha come from the particle COLOR.
render_mode cull_disabled, depth_draw_never, blend_mix, diffuse_lambert, specular_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.75, 0.76, 0.8, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float n = sn_fbm(UV * 3.0 + COLOR.r * 7.0);
	float a = (1.0 - smoothstep(0.3, 1.0, r + (n - 0.5) * 0.5));
	ALBEDO = tint.rgb;
	ALPHA = a * COLOR.a * tint.a;
}
