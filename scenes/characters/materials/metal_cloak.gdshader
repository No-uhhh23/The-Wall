// Aegis Mantle: a travelling cloak of heavy blue wool, lined with mail, its border
// woven through with steel thread. The weight is all at the hem, so it barely flutters.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform sampler2DArray patterns : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;   // finery.gdshader's
uniform vec3 wool : source_color = vec3(0.060, 0.085, 0.150);
uniform vec3 steel : source_color = vec3(0.42, 0.44, 0.47);
uniform vec3 mail_dark : source_color = vec3(0.075, 0.078, 0.085);
uniform float cloth_width = 0.95;   // metres across

#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

varying float crease;   // 1 in the valleys between folds

void vertex() {
	crease = CUSTOM0.w;
	cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

void fragment() {
	v_paint = 0.5;
	vec2 m = vec2((UV.x - 0.5) * cloth_width, UV.y * cloth_length);
	float side = min(UV.x, 1.0 - UV.x) * cloth_width;
	float hem = 1.0 - 0.035 * (0.5 + 0.5 * sin(UV.x * 21.0));
	float d = min((hem - UV.y) * cloth_length, side + 0.004);
	if (d < 0.0) {
		discard;
	}
	float worn = texture(patterns, vec3(m / 0.42, 10.0)).r;
	float metal = 0.0;
	vec3 c;
	float h;
	if (FRONT_FACING) {
		h = texture(patterns, vec3(m / 0.055, 11.0)).r * 0.0005;
		c = wool * (0.72 + 0.42 * h / 0.0005) * (0.78 + 0.42 * worn);
		c = mix(c, vec3(0.13, 0.11, 0.085), smoothstep(0.80, 1.05, UV.y + worn * 0.10) * 0.55);   // road dust
		// the border: a plait between two cords, turned at the corner
		bool foot = (hem - UV.y) * cloth_length < side;
		vec2 p = foot ? vec2(d, m.x) : vec2(d, m.y);
		float band = smoothstep(0.012, 0.014, d) * (1.0 - smoothstep(0.078, 0.080, d));
		vec2 k = texture(patterns, vec3(vec2((p.x - 0.045) / 0.115 + 0.25, p.y / 0.115), 13.0)).rg;
		float cord = max(1.0 - smoothstep(0.0015, 0.003, abs(d - 0.010)), 1.0 - smoothstep(0.0015, 0.003, abs(d - 0.081)));
		c = mix(c, wool * 0.55, band);
		metal = max(k.g * band, cord);
		c = mix(c, steel * (0.65 + 0.5 * worn), metal);
		h += (k.r * band + cord) * 0.0012;
	} else {
		vec2 k = texture(patterns, vec3(m / 0.036, 3.0)).rg;
		c = mix(mail_dark, steel * (0.55 + 0.4 * worn), k.r);
		h = k.r * 0.0012;
		metal = k.r;
	}
	NORMAL = bump_normal(NORMAL, VERTEX, h, 1.0);
	ALBEDO = dark_floor(c * (1.0 - 0.50 * crease), 0.04);
	METALLIC = metal * 0.35;
	ROUGHNESS = mix(0.95, 0.40, metal);
	SPECULAR = mix(0.08, 0.5, metal);
}
