shader_type spatial;
// The Wall: tree canopies, bushes, grass cards, vines. Soft blobby canopies
// in the BotW way: normals are bent toward a sphere around the canopy centre
// so a cluster of leaf cards shades like one soft cloud. Sunlight glows
// through from behind. Wind sway grows with height above the mesh origin.
render_mode cull_disabled, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

group_uniforms surface;
uniform vec4 base_color : source_color = vec4(0.34, 0.52, 0.22, 1.0);
// Colour at the top of the canopy (sun-bleached).
uniform vec4 tip_color : source_color = vec4(0.62, 0.72, 0.30, 1.0);
uniform float tip_height = 4.0;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform bool use_vertex_color = false;
// Cut-out for leaf/grass cards (uses texture alpha; solid meshes ignore it).
uniform float alpha_cutoff : hint_range(0.0, 1.0) = 0.5;
group_uniforms canopy;
// 0 = mesh normals, 1 = fully spherical canopy normals.
uniform float sphere_normals : hint_range(0.0, 1.0) = 0.7;
// Canopy centre in the mesh's local space.
uniform vec3 canopy_center = vec3(0.0, 3.0, 0.0);
group_uniforms wind;
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.4;
uniform vec2 wind_direction = vec2(1.0, 0.3);
group_uniforms painterly;
uniform float paint_strength : hint_range(0.0, 1.0) = 0.18;
uniform float paint_scale : hint_range(0.01, 20.0) = 0.8;
group_uniforms;

#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_height;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y, 0.0);
	float phase = TIME * wind_speed + origin.x * 0.13 + origin.z * 0.17;
	float sway = (sin(phase) * 0.7 + sin(phase * 2.3 + VERTEX.x) * 0.3) * wind_strength * h * 0.25;
	VERTEX.xz += normalize(wind_direction) * sway;
	vec3 sphere_n = normalize(VERTEX - canopy_center);
	NORMAL = normalize(mix(NORMAL, sphere_n, sphere_normals));
	v_height = VERTEX.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	vec3 c = mix(base_color.rgb, tip_color.rgb, smoothstep(0.0, tip_height, v_height)) * tex.rgb;
	if (use_vertex_color) {
		c *= COLOR.rgb;
	}
	float n = sn_triplanar(v_world_pos * paint_scale, v_world_normal);
	v_paint = n;
	c *= 1.0 + (n - 0.5) * 2.0 * paint_strength;
	ALBEDO = clamp(c, 0.0, 1.0);
	// Scissor keeps foliage in the opaque pass (casts shadows, no sorting issues).
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = max(alpha_cutoff, 0.01);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
