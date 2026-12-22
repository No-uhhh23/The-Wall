shader_type spatial;
// Magic that clings to a body: laid over its own surfaces (material_overlay),
// or worn alone by the shape it leaves behind (SpellArt.ghost).
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform int kind = 5;
uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform float power = 1.0;       // fades it in and out
uniform float cover = 0.0;       // 1: the body is made of it
uniform float grow = 0.008;
varying vec3 v_world;

void vertex() {
	VERTEX += NORMAL * grow;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec2 q = vec2(v_world.x + v_world.z, v_world.y);
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (kind == 0) {
		float n = sn_fbm(q * vec2(5.0, 3.0) - vec2(0.0, TIME * 2.2));
		float f = smoothstep(0.48, 0.75, n + rim * 0.45);
		c = fx_heat(0.3 + f * 0.6) * f + vec3(1.1, 0.32, 0.03) * rim * 0.9;
		a = max(f * 0.55, rim * 0.5);
	} else if (kind == 1) {
		float n = sn_fbm(q * vec2(4.0, 2.5) + vec2(0.0, TIME * 1.2));
		float net = fx_line(n - 0.5, 0.06);
		a = max(rim * 0.6, cover * 0.72);
		c = fx_lit(mix(vec3(0.03, 0.36, 0.62), vec3(0.75, 0.96, 1.0), clamp(rim + net, 0.0, 1.0))) * a + vec3(0.12, 0.42, 0.62) * (net * 0.35 + rim * 0.5);
	} else if (kind == 2) {
		float n = sn_fbm(q * vec2(5.0, 2.2) + 5.0);
		float vine = fx_line(n - 0.5, 0.05);
		a = clamp(vine * 0.8 + rim * 0.3, 0.0, 1.0);
		c = fx_lit(vec3(0.10, 0.34, 0.05)) * vine + vec3(0.22, 0.72, 0.10) * (rim * 0.8 + vine * 0.25);
	} else if (kind == 3) {
		float n = sn_fbm(q * vec2(4.0, 2.6) - vec2(0.0, TIME * 0.9));
		a = clamp(mix(0.45, 0.9, cover) * smoothstep(0.25, 0.6, n + rim * 0.3 + cover * 0.3), 0.0, 1.0);
		c = vec3(0.02, 0.007, 0.045) * a + vec3(0.42, 0.11, 1.05) * rim * (0.5 + n);
	} else if (kind == 4) {
		// a sky and a ground in the polish
		float h = dot(reflect(-VIEW, NORMAL), up);
		vec3 sky = mix(vec3(0.15, 0.17, 0.20), vec3(0.46, 0.50, 0.56), smoothstep(-0.35, 0.25, h));
		sky = mix(sky, vec3(1.0, 1.05, 1.1), fx_line(h - 0.45, 0.16));                  // one hard glint
		sky *= 0.86 + 0.28 * sn_noise(q * vec2(9.0, 5.0));
		float sweep = fx_line(fract(v_world.y * 0.45 - TIME * 0.55) - 0.5, 0.08);
		a = max(cover, rim * 0.6);
		c = fx_lit(sky) * a + vec3(0.65, 0.82, 1.05) * (rim * rim * 1.1 + sweep * 0.5);
	} else {
		a = rim * 0.4;
		c = tint.rgb * rim * 0.9;
	}
	ALBEDO = c * power;
	ALPHA = a * power;
}
