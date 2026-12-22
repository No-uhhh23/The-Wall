shader_type spatial;
// The paintings on her walls (art/lily/pictures.webp), under a coat of varnish.
render_mode ambient_light_disabled, specular_disabled;
#include "res://art/shaders/include/lily_house.gdshaderinc"

uniform sampler2D pictures : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	#include "res://art/shaders/include/lily_vertex.gdshaderinc"
}

void fragment() {
	vec3 col = texture(pictures, UV).rgb;
	float weave = texture(relief, vec3(UV * vec2(36.0, 27.0), 5.0)).b;
	vec3 n = normalize(NORMAL);
	vec3 way = normalize(v_way);
	EMISSION = col * baked(n, n, way) * (0.9 + 0.2 * weave) + vec3(0.02) * pow(max(dot(reflect(-VIEW, n), way), 0.0), 20.0) * lamp_light;
	ALBEDO = col;
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * smoothstep(0.2, 0.8, ATTENUATION);
	}
}
