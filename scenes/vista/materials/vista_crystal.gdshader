shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Glowing crystal spires in the glimmering highlands.

#include "res://scenes/vista/materials/vista_common.gdshaderinc"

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
	// Flat faces, a bright line down each edge, clouds and cracks inside.
	vec3 n = normalize(cross(dFdy(wp), dFdx(wp)));
	float facet = 0.42 + 0.58 * abs(dot(n, normalize(sun_dir)));
	float side = abs(fract(UV.x * 6.0) - 0.5) * 2.0;
	facet += 0.55 * smoothstep(0.90, 0.99, side);
	float inside = texture(cloud_noise, vec2(UV.x * 2.0, UV.y * 1.6) + wp.xz * 0.00007).r;
	facet *= 0.70 + 0.75 * smoothstep(0.35, 0.75, inside);
	float pulse = 0.85 + 0.15 * sin(TIME * 0.9 + wp.x * 0.01 + wp.z * 0.013);
	vec3 col = mix(base_color, tip_color, smoothstep(0.05, 1.0, hgt)) * facet * pulse * brightness;
	ALBEDO = mix(col, haze_color, h * 0.8);
}
