// Tidebound body: living water. Refracts what is behind it, caustics drift
// upward through it, and the surface ripples constantly.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.02, 0.2, 0.4);
uniform vec3 shallow : source_color = vec3(0.3, 0.8, 0.98);
uniform vec3 foam : source_color = vec3(0.85, 0.97, 1.0);
uniform float refraction = 0.035;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 body_pos;

void vertex() {
	body_pos = CUSTOM0.xyz;
	float w = sin(body_pos.y * 28.0 - TIME * 3.5 + body_pos.x * 9.0) * 0.5
			+ sin(body_pos.y * 17.0 + TIME * 2.3 + body_pos.z * 13.0) * 0.5;
	VERTEX += NORMAL * w * 0.0035;
}

void fragment() {
	v_paint = 0.5;
	vec3 p = body_pos;
	float flow = fbm3(vec3(p.x * 5.0, p.y * 3.5 - TIME * 0.5, p.z * 5.0));
	vec3 vor = voronoi3(vec3(p.x * 9.0, p.y * 9.0 - TIME * 0.6, p.z * 9.0) + flow * 1.5);
	float caust = pow(1.0 - smoothstep(0.0, 0.14, vor.y - vor.x), 2.0);
	NORMAL = bump_normal(NORMAL, VERTEX, flow * 0.006 + caust * 0.0015, 1.0);
	float f = fres_pow(NORMAL, VIEW, 3.0);
	vec2 off = NORMAL.xy * refraction;
	vec3 behind = textureLod(screen_tex, SCREEN_UV + off, 1.5).rgb;
	vec3 col = mix(deep, shallow, smoothstep(0.2, 0.85, flow));
	ALBEDO = mix(behind * shallow * 1.1, col, 0.55) + foam * caust * 0.25;
	ALPHA = clamp(0.82 + f * 0.18, 0.0, 1.0);
	METALLIC = 0.0;
	ROUGHNESS = 0.03;
	SPECULAR = 0.75;
	EMISSION = shallow * caust * 0.35 + foam * f * 0.35;
}
