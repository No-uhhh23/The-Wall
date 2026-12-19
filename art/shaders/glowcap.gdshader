shader_type spatial;
// The Wall: caps of the glowing mushrooms. The light sits in the gills and
// at the rim; the top is a dark, speckled skin.
render_mode cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
uniform vec3 glow : source_color = vec3(0.30, 0.95, 0.78);
uniform vec3 skin : source_color = vec3(0.16, 0.42, 0.42);
varying vec3 v_w;
varying vec3 v_wn;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float under = smoothstep(0.1, -0.35, v_wn.y);
	float rim = 1.0 - smoothstep(0.0, 0.6, v_wn.y);
	float spots = smoothstep(0.70, 0.78, sn_noise(v_wn.xz * 7.0 + floor(v_w.xz * 0.5)));
	float n = sn_noise(v_w.xz * 9.0);
	v_paint = n;
	ALBEDO = mix(skin * (0.7 + 0.5 * n), glow * 0.8, max(spots * 0.45, under));
	float breath = 0.85 + 0.15 * sin(TIME * 0.9 + v_w.x * 1.7 + v_w.z);
	EMISSION = glow * (under * 0.9 + rim * rim * 0.38 + spots * 0.22 + 0.04) * breath;
	ROUGHNESS = 0.6;
	SPECULAR = 0.0;
}
