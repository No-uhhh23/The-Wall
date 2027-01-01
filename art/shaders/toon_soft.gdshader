shader_type spatial;
// The Wall: the default surface for almost everything (props, buildings,
// rocks, characters). Soft two-band toon light, cool shadows, warm rim,
// gentle painterly colour breakup in world space so big flat areas never
// look like plastic. See res://art/STYLE_GUIDE.md.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

// Living things set this so their darkest paint never turns flat black (dark_floor).
uniform float darkest : hint_range(0.0, 0.3) = 0.0;

group_uniforms surface;
uniform vec4 base_color : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec2 uv_scale = vec2(1.0);
// Multiply by mesh vertex colours (procedural meshes use these).
uniform bool use_vertex_color = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_texture = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.6;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 1.0;
// Sky reflections. Keep low except for metal, water, obsidian.
uniform float reflectivity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
group_uniforms painterly;
// Brightness and warm/cool wobble from world-space noise.
uniform float paint_strength : hint_range(0.0, 1.0) = 0.10;
// Noise frequency per metre. ~0.3 for buildings/rocks, 2 to 6 for characters.
uniform float paint_scale : hint_range(0.01, 20.0) = 0.6;
group_uniforms;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 c = base_color.rgb * texture(albedo_texture, UV * uv_scale).rgb;
	if (darkest > 0.0) {
		c = dark_floor(c, darkest);
	}
	if (use_vertex_color) {
		c *= COLOR.rgb;
	}
	float n = sn_triplanar(v_world_pos * paint_scale, v_world_normal);
	v_paint = n;
	float k = (n - 0.5) * 2.0 * paint_strength;
	c *= 1.0 + k;
	c = mix(c, c * vec3(1.06, 1.0, 0.9), clamp(k, -1.0, 1.0));
	ALBEDO = clamp(c, 0.0, 1.0);
	if (use_normal_texture) {
		NORMAL_MAP = texture(normal_texture, UV * uv_scale).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = reflectivity;
	EMISSION = emission_color.rgb * emission_energy;
}      // FIRST_PASS
}
