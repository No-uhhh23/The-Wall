shader_type spatial;
// Posts, lanterns, fungus in the cave. COLOR: tint, which surface. CUSTOM2.x: glow.
render_mode ambient_light_disabled, specular_schlick_ggx;
uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://art/shaders/include/cave_light.gdshaderinc"

varying vec3 v_p;
varying vec3 v_n;
varying vec4 v_t;
varying float v_e;

void vertex() {
	v_p = VERTEX;
	v_n = NORMAL;
	v_t = COLOR;
	v_e = CUSTOM2.x;
	LIGHT_IN
}

void fragment() {
	vec3 n = normalize(v_n);
	float layer = round(v_t.a * 255.0);
	vec2 uv = (abs(n.y) > 0.75 ? v_p.xz : vec2(v_p.x + v_p.z, -v_p.y)) / 0.8;
	vec3 col = mix(vec3(0.6), texture(surfaces, vec3(uv, layer)).rgb, layer == 2.0 ? 0.35 : 1.0) * v_t.rgb;
	vec3 way = normalize(v_way);
	bool flame = layer == 7.0;
	vec3 own = v_t.rgb * v_e * v_e * (flame ? 9.0 * lamp_light.r : 1.5 * glow_light.g);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.7;
	vec3 lit = baked(n, n, way);
	lit /= 1.0 + 0.40 * max(lit.r, max(lit.g, lit.b));      // right beside a flame wax and pebbles were white cut-outs
	EMISSION = col * lit + own;
}
