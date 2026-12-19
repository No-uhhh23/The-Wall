// Body shared by plant_bark.gdshader and plant_bark_toon.gdshader: trunks,
// branches, roots and logs with photo bark. One colour and one normal read.
// UV.x = repeats around the trunk, UV.y = metres along it. UV2 and CUSTOM0.g
// as in plant_card_body.

#include "res://art/shaders/include/plant_motion.gdshaderinc"

uniform sampler2DArray albedo_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int layer = 0;                  // 0 oak, 1 pine
uniform float tile = 1.5;               // metres per repeat, along the trunk
uniform vec3 bark_tint : source_color = vec3(1.0);
uniform float bark_grey : hint_range(0.0, 1.0) = 0.0;   // wash the bark's own hue out
uniform float birch : hint_range(0.0, 1.0) = 0.0;       // dark scars on pale bark
uniform bool tint_from_instance = false;                // dead and burnt wood
uniform vec3 moss_color : source_color = vec3(0.25, 0.33, 0.12);
uniform float moss : hint_range(0.0, 1.0) = 0.35;
uniform float detail_end = 45.0;

varying vec4 v_info;   // height over the foot, ao, seed, shown

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 fade = plant_lod(origin);
	v_info = vec4(VERTEX.y - origin.y, CUSTOM0.g, fract(dot(origin.xz, vec2(0.371, 0.593))), 1.0);
	// Bark swaps mid-way through the leaves' hand-over, so one LOD always shows.
	if (fade.x <= 0.5 || fade.y < 0.5) {
		VERTEX = origin;
	} else {
		VERTEX = plant_move(VERTEX, origin, length(MODEL_MATRIX[1].xyz), UV2.x, UV2.y, 0.0);
	}
}

void fragment() {
	vec2 uv = vec2(UV.x, -UV.y / tile) + vec2(v_info.z * 3.0, v_info.z * 7.0);
	vec4 a = texture(albedo_height, vec3(uv, float(layer)));
	vec3 nn = NORMAL;
	float detail = 1.0 - smoothstep(detail_end * 0.6, detail_end, length(VERTEX));
	float rough = 0.9;
	if (detail > 0.0) {
		vec4 t = texture(normal_rough, vec3(uv, float(layer)));
		vec2 xy = (t.rg * 2.0 - 1.0) * detail * 1.2;
		vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		vec3 tx = cross(up_v, nn);
		tx = dot(tx, tx) > 0.01 ? normalize(tx) : vec3(1.0, 0.0, 0.0);
		nn = normalize(nn + tx * xy.x + cross(nn, tx) * xy.y);
		rough = mix(0.9, t.b, detail);
	}
	float lum = dot(a.rgb, vec3(0.299, 0.587, 0.114));
	vec3 c = mix(a.rgb, vec3(lum), bark_grey) * bark_tint * (0.85 + 0.3 * v_info.z);
	if (tint_from_instance) {
		float il = dot(COLOR.rgb, vec3(0.3333));
		vec3 hue = COLOR.rgb / max(max(COLOR.r, max(COLOR.g, COLOR.b)), 1e-3);
		c = mix(vec3(lum), a.rgb, 0.35) * hue * mix(0.35, 1.15, smoothstep(0.01, 0.06, il));
	}
	if (birch > 0.0) {
		float scar = smoothstep(0.62, 0.8, fract(UV.y * 2.3 + sin(UV.x * 9.0) * 0.12 + v_info.z)) * smoothstep(0.2, 0.6, sin(UV.x * 12.566 + floor(UV.y * 2.3) * 2.4));
		c = mix(c, vec3(0.05, 0.045, 0.04), scar * birch);
	}
	// Moss on what faces the sky and around the foot, in the bark's hollows.
	vec3 wn = (INV_VIEW_MATRIX * vec4(nn, 0.0)).xyz;
	float m = clamp(wn.y * 0.9 + 0.2, 0.0, 1.0) + (1.0 - smoothstep(0.0, 1.6, v_info.x)) * 0.8;
	m = smoothstep(0.75, 1.15, m + (0.5 - a.a) * 0.5) * moss;
	c = mix(c, moss_color * (0.6 + lum), m);
	float ao = v_info.y * mix(0.6, 1.0, a.a);
	ALBEDO = clamp(c * mix(0.6, 1.0, v_info.y), 0.0, 1.0);
	NORMAL = nn;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(rough, 0.95, m);
#ifdef PLANT_TOON
	SPECULAR = 0.0;
	v_paint = a.a;
#else
	SPECULAR = 0.3;
#endif
}
