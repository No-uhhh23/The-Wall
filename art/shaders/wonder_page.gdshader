shader_type spatial;
// A page somebody wrote on, and the weather since.
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

void fragment() {
	float edge = min(min(UV.x, 1.0 - UV.x) * 0.75, min(UV.y, 1.0 - UV.y)) + (sn_noise(UV * 14.0) - 0.5) * 0.035;
	ALPHA = step(0.004, edge);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 c = mix(vec3(0.60, 0.51, 0.35), vec3(0.74, 0.67, 0.51), sn_fbm(UV * 4.0));
	float row = UV.y * 13.0;
	float word = step(0.38, sn_noise(vec2(UV.x * 20.0, floor(row) * 7.3))) * step(0.12, UV.x) * step(UV.x, 0.88 - 0.3 * step(8.5, row) * step(row, 9.9));
	float ink = word * smoothstep(0.30, 0.16, abs(fract(row) - 0.5 + (sn_noise(UV * vec2(90.0, 8.0)) - 0.5) * 0.5)) * step(1.0, row) * step(row, 10.0);
	ALBEDO = mix(c, vec3(0.10, 0.065, 0.045), ink * 0.8) * (0.82 + 0.18 * smoothstep(0.0, 0.08, edge));
	BACKLIGHT = c * 0.3;
}
