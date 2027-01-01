shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Glowing crystal spires in the glimmering highlands.

#include "res://scenes/vista/materials/vista_common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.42, 0.24, 0.85);
uniform vec3 tip_color : source_color = vec3(0.45, 1.0, 0.95);
uniform float brightness = 1.15;

varying vec3 wp;
varying float hgt;
varying flat float own;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hgt = VERTEX.y + 0.5;
	own = fract(MODEL_MATRIX[3].x * 0.0137 + MODEL_MATRIX[3].z * 0.0219);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	// Flat faces, a bright line down each edge, clouds and cracks inside.
	vec3 n = normalize(cross(dFdy(wp), dFdx(wp)));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - wp);
	n *= sign(dot(n, eye));
	float sun = max(dot(n, normalize(sun_dir)), 0.0);
	float graze = 1.0 - max(dot(n, eye), 0.0);
	float inside = texture(cloud_noise, vec2(UV.x * 1.3 + own * 5.0, UV.y * 0.8 + own) ).r;
	float crack = smoothstep(0.46, 0.5, inside) * smoothstep(0.54, 0.5, inside);
	// Violet to sea green, deep in the foot and lighter up the point; no two alike.
	vec3 body = mix(base_color, tip_color, clamp(smoothstep(0.0, 1.05, hgt) + (own - 0.5) * 0.7, 0.0, 1.0));
	body *= 0.28 + 0.5 * smoothstep(0.3, 0.75, inside) + 0.25 * crack;
	float pulse = 0.85 + 0.15 * sin(TIME * 0.9 + wp.x * 0.01 + wp.z * 0.013);
	vec3 col = body * pulse * brightness * (0.75 + 0.5 * hgt);                     // its own light, all there is at night
	col += body * sun_light * sun * 1.1;
	col += sky_light * vec3(0.55, 0.62, 0.75) * pow(graze, 3.0) * 0.5;               // the sky on its flanks
	col += sun_light * pow(max(dot(reflect(-eye, n), normalize(sun_dir)), 0.0), 24.0) * 0.8;
	float side = abs(fract(UV.x * 6.0) - 0.5) * 2.0;
	col *= 1.0 + 0.45 * smoothstep(0.9, 1.0, side) * step(length(fwidth(UV)), 0.1);
	ALBEDO = mix(col, haze_color, h * 0.8);
}      // FIRST_PASS
}
