shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// Waterfall pouring off a floating island and dissolving into the air.

#include "res://scenes/vista/materials/vista_common.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 water_color : source_color = vec3(0.9, 0.96, 1.0);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	float s = texture(detail_noise, vec2(UV.x * 0.6, UV.y * 0.5 - TIME * 0.18)).r;
	float s2 = texture(detail_noise, vec2(UV.x * 1.4 + 0.3, UV.y * 1.2 - TIME * 0.31)).r;
	float edge = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float fade = 1.0 - smoothstep(0.35, 1.0, UV.y);
	float spread = mix(1.0, 0.5, UV.y);
	ALBEDO = mix(water_color, haze_color, h);
	ALPHA = smoothstep(0.38, 0.62, s * 0.6 + s2 * 0.4) * edge * fade * spread * (1.0 - h * 0.5);
}
