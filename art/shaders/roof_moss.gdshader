shader_type spatial;
// Moss and turf that have taken hold on old thatch (straw_roof.gd): photographed moss, its edges ragged.
// UV.y: 0 in the middle of a cushion, 1 at its edge; negative: 0 to -1 across the ridge.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec3 tone : source_color = vec3(0.42, 0.50, 0.26);
uniform sampler2DArray albedo_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

const float MOSSY = 12.0;      // layer of the lands' photographs
varying vec3 v_at;
varying vec3 v_n;

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec4 photo(vec3 p, out vec3 bend) {
	vec2 t = texture(normal_rough, vec3(p.xz, MOSSY)).rg * 2.0 - 1.0;
	bend = vec3(t.x, 0.0, -t.y);
	return texture(albedo_height, vec3(p.xz, MOSSY));
}

void fragment() {
	vec3 n = normalize(v_n);
	float e = UV.y >= 0.0 ? UV.y : abs(UV.y + 0.5) * 2.0;
	vec4 wide = texture(noise_tex, v_at.xz / 1.3 + v_at.y * 0.4);
	vec4 fine = texture(noise_tex, v_at.xz / 0.21 + v_at.y);
	if (e > 1.12 - 0.34 * wide.g - 0.30 * fine.r) { discard; }
	vec3 bend;
	vec4 a = photo(v_at / 0.62, bend);
	vec3 c = a.rgb * tone * 4.6 * (0.60 + 0.8 * wide.r);
	c = mix(c, c * vec3(1.35, 1.02, 0.62), smoothstep(0.48, 0.68, wide.b * 0.6 + fine.b * 0.4) * 0.8);      // dead in places
	c *= 0.55 + 0.75 * fine.g;
	n = normalize(n + (bend - n * dot(bend, n)) * 1.8);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = 0.55 + 0.45 * fine.g;

	AO_LIGHT_AFFECT = 0.35;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 0.97;
	SPECULAR = 0.15;
}
