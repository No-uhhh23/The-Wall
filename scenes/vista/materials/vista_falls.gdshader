shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// Waterfall pouring off a floating island: a narrow stream at the lip that
// frays into veils, swings a little and is gone as drifting mist.

#include "res://scenes/vista/materials/vista_common.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 water_color : source_color = vec3(0.86, 0.93, 0.98);

varying vec3 wp;

void vertex() {
	// UV.y: 0 at the lip, 1 at the foot
	VERTEX.x *= mix(0.30, 3.2, pow(UV.y, 1.3));
	VERTEX.x += sin(UV.y * 2.6 - TIME * 0.25 + MODEL_MATRIX[3].x) * UV.y * UV.y * 9.0;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	float x = UV.x - 0.5;
	// Long threads high up, round puffs low down.
	float threads = texture(detail_noise, vec2(x * mix(0.10, 0.30, UV.y) + 0.3, UV.y * 0.16 - TIME * 0.035)).r;
	float puffs = texture(detail_noise, vec2(x * 0.42 + 0.7, UV.y * 0.75 - TIME * 0.05)).r;
	float body = mix(threads, puffs, smoothstep(0.15, 0.8, UV.y));
	float thick = 1.0 - smoothstep(0.10, 0.5, abs(x) + (puffs - 0.5) * 0.35 * UV.y);
	float cut = mix(0.22, 0.62, smoothstep(0.0, 1.0, UV.y));
	float a = smoothstep(cut, cut + mix(0.22, 0.34, UV.y), body) * thick * (1.0 - smoothstep(0.45, 1.0, UV.y));
	vec3 lit = water_color * clamp(sun_light * 0.55 + sky_light * 0.75, 0.0, 1.0) * mix(0.84, 1.0, body);
	ALBEDO = mix(lit, haze_color, h);
	ALPHA = a * mix(0.95, 0.6, UV.y) * (1.0 - h * 0.5);
}
