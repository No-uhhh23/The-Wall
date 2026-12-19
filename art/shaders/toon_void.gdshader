shader_type spatial;
// The Wall: "shadow" class body. A dark, glossy obsidian interior with a
// glowing outline at the silhouette, and slow smoky depth that seems to sit
// inside the surface (parallax noise). Not flat black: highlights and a
// violet sheen keep the form readable. Pair with outline.gdshader if needed.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

group_uniforms void_body;
uniform vec4 core_color : source_color = vec4(0.035, 0.03, 0.055, 1.0);
uniform vec4 smoke_color : source_color = vec4(0.16, 0.10, 0.28, 1.0);
uniform float smoke_scale = 3.0;
uniform float smoke_speed = 0.15;
// How deep the smoke appears to sit under the surface.
uniform float smoke_depth = 0.25;
group_uniforms void_edge;
uniform vec4 edge_color : source_color = vec4(0.62, 0.45, 1.0, 1.0);
uniform float edge_energy : hint_range(0.0, 16.0) = 2.5;
uniform float edge_width : hint_range(0.0, 1.0) = 0.22;
uniform float edge_softness : hint_range(0.001, 0.5) = 0.08;
uniform float edge_pulse : hint_range(0.0, 1.0) = 0.15;
group_uniforms;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	// Parallax: sample the smoke a little "behind" the surface along the view ray.
	vec3 view_obj = normalize((inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	vec3 q = (v_obj_pos + view_obj * smoke_depth) * smoke_scale;
	float t = TIME * smoke_speed;
	float smoke = sn_fbm(q.xy + vec2(t, -t * 0.7)) * 0.5 + sn_fbm(q.zy * 1.3 - vec2(t * 0.6, t)) * 0.5;
	smoke = smoothstep(0.45, 0.85, smoke);
	vec3 c = mix(core_color.rgb, smoke_color.rgb, smoke);

	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = smoothstep(1.0 - edge_width - edge_softness, 1.0 - edge_width + edge_softness, fres);
	float pulse = 1.0 + sin(TIME * 2.0) * edge_pulse;

	v_paint = smoke;
	ALBEDO = c;
	METALLIC = 0.0;
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	EMISSION = edge_color.rgb * edge * edge_energy * pulse + smoke_color.rgb * smoke * 0.15;
}
