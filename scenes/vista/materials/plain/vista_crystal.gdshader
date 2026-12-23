shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Glowing crystal spires in the glimmering highlands.

#include "res://scenes/vista/materials/plain/vista_common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.42, 0.24, 0.85);
uniform vec3 tip_color : source_color = vec3(0.45, 1.0, 0.95);
uniform float brightness = 2.6;

varying vec3 wp;
varying float hgt;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hgt = VERTEX.y + 0.5;
}

void fragment() {
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float facet = 0.55 + 0.45 * abs(dot(n, normalize(sun_dir)));
	float pulse = 0.85 + 0.15 * sin(TIME * 0.9 + wp.x * 0.01 + wp.z * 0.013);
	vec3 col = mix(base_color, tip_color, smoothstep(0.05, 1.0, hgt)) * facet * pulse * brightness;
	ALBEDO = mix(col, haze_color, h * 0.8);
}
