shader_type spatial;
// Ground worn bare (scripts/wonders/kinds/swing.gd): earth showing through, gone at the edges.
// UV runs 0..1 over the patch.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 soil : source_color = vec3(0.24, 0.17, 0.11);
uniform float nearer = 0.28;                                     // metres: less where things stand on it
varying vec3 v_l;

void vertex() {
	v_l = VERTEX;
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX *= 1.0 - nearer / max(length(VERTEX), 1.5);           // a hand nearer, so that no bump of ground cuts it
	NORMAL = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = sn_fbm(v_l.xz * 2.6);
	float fine = sn_noise(v_l.xz * 21.0);
	float d = length(p) + (n - 0.5) * 0.65;
	float deep = smoothstep(0.55, 0.0, length(p * vec2(1.0, 1.5)));
	ALBEDO = soil * (0.65 + 0.5 * n + 0.25 * fine) * (1.0 - 0.30 * deep);
	ROUGHNESS = 0.95;
	ALPHA = 0.92 * smoothstep(0.86, 0.22, d + (fine - 0.5) * 0.22);
}
