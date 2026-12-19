shader_type spatial;
// The Wall: hair and horn of a sculpted animal (see hide.gdshader).
// COLOR r shade, g how far along the lock (0 root .. 1 tip).
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 root_color : source_color = vec4(0.3, 0.1, 0.06, 1.0);
uniform vec4 tip_color : source_color = vec4(0.9, 0.5, 0.2, 1.0);
uniform float glow = 0.0;
uniform float sway = 0.0;             // metres at the tip
uniform vec3 drift = vec3(0.0);       // pushed back by speed, model space

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	float t = COLOR.g * COLOR.g;
	vec3 p = VERTEX;
	VERTEX += drift * t;
	VERTEX += vec3(sin(TIME * 2.3 + p.y * 5.0 + p.z * 3.0), sin(TIME * 1.7 + p.z * 6.0) * 0.5, cos(TIME * 2.0 + p.y * 4.0)) * sway * t * (1.0 + length(drift) * 3.0);
}

void fragment() {
	vec3 c = mix(root_color.rgb, tip_color.rgb, smoothstep(0.1, 1.0, COLOR.g)) * COLOR.r;
	v_paint = 0.5;
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = c * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
