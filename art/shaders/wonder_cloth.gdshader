shader_type spatial;
// Old sailcloth, rotted through in places (scripts/wonders/kinds/dry_ship.gd).
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 tone : source_color = vec3(0.43, 0.38, 0.30);
uniform vec3 stripe : source_color = vec3(0.25, 0.08, 0.06);

void fragment() {
	vec2 u = UV * vec2(6.1, 4.6);                 // metres
	float n = sn_fbm(u * 1.4);
	float fine = sn_noise(u * vec2(90.0, 24.0)) * 0.5 + sn_noise(u * vec2(22.0, 95.0)) * 0.5;
	float seam = smoothstep(0.47, 0.5, abs(fract(u.x * 1.15) - 0.5));
	vec3 c = mix(tone, stripe, smoothstep(0.46, 0.50, abs(fract(u.x * 0.575 + 0.02 * n) - 0.5) * 2.0) * (0.55 + 0.4 * n));
	c *= 0.62 + 0.55 * n + (fine - 0.5) * 0.25;
	c = mix(c, c * 0.45, seam * 0.7);
	c = mix(c, vec3(0.30, 0.24, 0.17), smoothstep(0.55, 0.95, UV.y) * 0.6);       // dust has it already
	float edge = min(min(UV.x, 1.0 - UV.x) * 6.0, (1.0 - UV.y) * 4.0);
	float hole = sn_fbm(u * 0.9 + 11.0) + sn_noise(u * 7.0) * 0.12;
	ALPHA = step(hole, 0.66) * step(sn_noise(u * vec2(9.0, 2.0)) * 0.55, edge + 0.08);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
