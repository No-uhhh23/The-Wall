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

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	vec2 uv = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wp.xz / 1450.0;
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
	// The sky lies on it the flatter you look, broken by lanes of wind.
	vec3 eye = normalize(CAMERA_POSITION_WORLD - wp);
	float mirror = 0.06 + 0.94 * pow(1.0 - max(dot(nw, eye), 0.0), 4.0);
	mirror *= mix(1.15, 0.55, smoothstep(0.48, 0.62, texture(detail_noise, wp.zx / 3300.0 + TIME * 0.0006).r));
	float glint = pow(max(dot(reflect(-eye, nw), normalize(sun_dir)), 0.0), 90.0);
	vec3 sky = haze_color * mix(0.75, 0.95, mirror);
	ALBEDO = deep_color * (1.0 - h);
	ROUGHNESS = 0.1;
	SPECULAR = 0.5 * (1.0 - h);
	EMISSION = (glow_color * 0.05 * sky_light + sky * clamp(mirror, 0.0, 0.85) + sun_light * glint * 0.8) * (1.0 - h) + haze_color * h;
}      // FIRST_PASS
}
