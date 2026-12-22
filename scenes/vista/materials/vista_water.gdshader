shader_type spatial;
render_mode fog_disabled;
// Lakes and rivers: one plane at water level; land dips below it.

#include "res://scenes/vista/materials/vista_common.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 deep_color : source_color = vec3(0.04, 0.24, 0.30);
uniform vec3 glow_color : source_color = vec3(0.2, 0.75, 0.8);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	vec2 uv = wp.xz / 380.0;
	float n1 = texture(detail_noise, uv + TIME * 0.004).r;
	float n2 = texture(detail_noise, uv * 1.7 - TIME * 0.003).r;
	// Ripples for whoever looks closely; each size goes when a pixel outgrows it.
	float fp = length(fwidth(wp.xz));
	vec2 fine = (vec2(texture(detail_noise, wp.xz / 90.0 + TIME * 0.02).r, texture(detail_noise, wp.zx / 74.0 - TIME * 0.017).r) - 0.5)
			* 0.5 * (1.0 - smoothstep(1.5, 8.0, fp));
	fine += (vec2(texture(detail_noise, wp.xz / 23.0 - TIME * 0.05).r, texture(detail_noise, wp.zx / 19.0 + TIME * 0.045).r) - 0.5)
			* 0.5 * (1.0 - smoothstep(0.3, 2.0, fp));
	vec3 nw = normalize(vec3((n1 - 0.5) * 0.25 + fine.x, 1.0, (n2 - 0.5) * 0.25 + fine.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = deep_color * (1.0 - h);
	ROUGHNESS = 0.1;
	SPECULAR = 0.5 * (1.0 - h);
	EMISSION = glow_color * 0.12 * (1.0 - h) + haze_color * h;
}
