shader_type spatial;
// Moss and turf that have taken hold on old thatch (straw_roof.gd): photographed moss, its edges ragged.
// UV.y: 0 in the middle of a cushion, 1 at its edge; negative: 0 to -1 across the ridge.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec3 tone : source_color = vec3(0.42, 0.50, 0.26);
uniform sampler2DArray albedo_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

uniform float layer = 12.0;      // of the lands' photographs: 12 moss, 0 grass
uniform float tile = 0.62;
uniform bool banks = false;      // steep sides take the picture from the side: UV.x goes round, in tiles
uniform float bright = 4.6;
uniform vec3 dead : source_color = vec3(1.0, 1.0, 1.0);      // what it turns to in patches (white: a little browner)
varying vec3 v_at;
varying vec3 v_n;
varying float v_round;

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_round = UV.x;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec4 photo(vec3 p, out vec3 bend) {
	if (banks) {
		vec2 q = vec2(v_round, -p.y);
		float w = smoothstep(0.80, 0.62, v_n.y);
		vec2 t2 = mix(texture(normal_rough, vec3(p.xz, layer)).rg, texture(normal_rough, vec3(q, layer)).rg, w) * 2.0 - 1.0;
		bend = vec3(t2.x, 0.0, -t2.y);
		return mix(texture(albedo_height, vec3(p.xz, layer)), texture(albedo_height, vec3(q, layer)), w);
	}
	vec2 t = texture(normal_rough, vec3(p.xz, layer)).rg * 2.0 - 1.0;
	bend = vec3(t.x, 0.0, -t.y);
	return texture(albedo_height, vec3(p.xz, layer));
}

void fragment() {
	vec3 n = normalize(v_n);
	float e = UV.y >= 0.0 ? UV.y : abs(UV.y + 0.5) * 2.0;
	vec4 wide = texture(noise_tex, v_at.xz / 1.3 + v_at.y * 0.4);
	vec4 fine = texture(noise_tex, v_at.xz / 0.21 + v_at.y);
	if (banks) {
		vec2 q = vec2(v_round * tile, v_at.y);
		float w = smoothstep(0.80, 0.62, v_n.y);
		wide = mix(texture(noise_tex, v_at.xz / 1.3), texture(noise_tex, q / 1.3), w);
		fine = mix(texture(noise_tex, v_at.xz / 0.21), texture(noise_tex, q / 0.21), w);
	}
	if (e > 1.12 - 0.34 * wide.g - 0.30 * fine.r) { discard; }
	vec3 bend;
	vec4 a = photo(v_at / tile, bend);
	vec3 c = a.rgb * tone * bright * (0.60 + 0.8 * wide.r);
	c = mix(c, c * vec3(1.35, 1.02, 0.62), smoothstep(0.48, 0.68, wide.b * 0.6 + fine.b * 0.4) * 0.8);      // dead in places
	c = mix(c, dot(c, vec3(0.3, 0.6, 0.1)) * dead * 2.2, step(dead.r, 0.99) * smoothstep(0.35, 0.60, wide.b * 0.7 + fine.g * 0.3));
	if (banks) {      // lush where the wet gathers, straw where it dries out, and worn to the earth in places
		vec4 vast = texture(noise_tex, vec2(v_round * tile, v_at.y * 1.6) / 7.0 + 0.31);
		c *= mix(0.50, 1.30, smoothstep(0.30, 0.68, vast.r * 0.75 + wide.r * 0.25));
		c = mix(c, dot(c, vec3(0.34, 0.56, 0.1)) * vec3(1.32, 1.05, 0.60), 0.75 * smoothstep(0.46, 0.62, vast.g * 0.7 + wide.g * 0.3));
		float bare = smoothstep(0.585, 0.625, vast.b * 0.62 + wide.b * 0.22 + fine.b * 0.16);
		c = mix(c, vec3(0.125, 0.088, 0.055) * (0.6 + 0.8 * fine.r), bare * 0.92);
	}
	c *= 0.55 + 0.75 * fine.g;
	n = normalize(n + (bend - n * dot(bend, n)) * 1.8);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = 0.55 + 0.45 * fine.g;

	AO_LIGHT_AFFECT = 0.35;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 0.97;
	SPECULAR = 0.15;
}
