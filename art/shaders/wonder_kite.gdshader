shader_type spatial;
// The kite (scripts/wonders/small/kite.gd): sewn cloth, lit through by the sky. UV.y past 1 is its tail.
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 one : source_color = vec3(0.6, 0.1, 0.05);
uniform vec3 two : source_color = vec3(0.75, 0.66, 0.48);

void vertex() {
	float tail = max(UV.y - 1.0, 0.0);
	VERTEX.x += sin(TIME * 3.1 - tail * 11.0) * 0.32 * tail;
	VERTEX.z += sin(TIME * 2.3 - tail * 8.0) * 0.45 * tail + 0.012 * sin(TIME * 13.0 + UV.y * 9.0 + UV.x * 5.0);
}

void fragment() {
	vec3 c = ((UV.x < 0.5) != (UV.y > 0.68)) ? one : two;
	float seam = min(abs(UV.x - 0.5) * 1.2, abs(UV.y - 0.68) * 1.7);
	c *= mix(0.55, 1.0, smoothstep(0.004, 0.022, seam)) * (0.80 + 0.35 * sn_noise(UV * vec2(7.0, 11.0)));
	c = mix(c, c * vec3(0.72, 0.66, 0.55), smoothstep(0.5, 0.75, sn_noise(UV * 3.3 + 7.0)));
	c = UV.y > 1.0 ? mix(two, one, step(0.5, fract(UV.y * 6.5))) : c;
	ALBEDO = c;
	BACKLIGHT = c * 0.75;
	ROUGHNESS = 0.9;
}
