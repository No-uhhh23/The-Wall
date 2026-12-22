shader_type spatial;
// A low wall of magic running out over the ground: the shock ring of a boss.
// The mesh is a ring of radius 1 and height 1, UV.x once around, UV.y 0 at the
// foot. Tall enough to read as "jump over this". See SpellArt.wall.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform int kind = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float power = 1.0;
varying float v_round;       // metres around

void vertex() { v_round = length(MODEL_MATRIX[0].xyz) * 6.28318; }

void fragment() {
	float y = UV.y;
	// noise that closes on itself where the ring meets
	float a = UV.x * 6.28318;
	float turns = clamp(v_round / 6.28318 * 3.6, 2.0, 90.0);
	vec2 q = vec2(cos(a), sin(a)) * turns;
	float n = sn_fbm(q + vec2(y * 0.8 - TIME * 1.8, y * 0.6));
	float fine = sn_noise(q * 3.0 + vec2(y * 2.0 - TIME * 4.0, 0.0));
	float top = n * 1.35 + fine * 0.18 - 0.05;
	float d = top - y;                                   // > 0 under the ragged edge
	float body = smoothstep(0.0, 0.22, d);
	float edge = smoothstep(-0.02, 0.05, d) * (1.0 - smoothstep(0.05, 0.25, d));
	vec3 c;
	float k;
	if (kind == 0) {
		k = body * 0.75;
		c = fx_heat(clamp(0.22 + d * 0.72 + fine * 0.15, 0.0, 1.0)) * body;
	} else if (kind == 1) {
		k = body * 0.7;
		c = fx_lit(mix(vec3(0.04, 0.38, 0.62), vec3(0.85, 0.97, 1.0), clamp(edge + fine * 0.4, 0.0, 1.0))) * k + vec3(0.02, 0.14, 0.22) * body;
	} else if (kind == 3) {
		k = body * 0.72 + edge * 0.2;
		c = fx_lit(vec3(0.075, 0.03, 0.15)) * k + vec3(0.42, 0.12, 1.05) * edge;
	} else {
		vec3 t = kind == 2 ? vec3(0.24, 0.75, 0.10) : (kind == 4 ? vec3(0.55, 0.80, 1.10) : tint.rgb);
		k = body * 0.5;
		c = t * (body * (0.35 + fine * 0.5) + edge * 0.8) + vec3(0.8, 0.75, 0.6) * (1.0 - smoothstep(0.0, 0.18, y)) * body * 0.5;
	}
	ALBEDO = c * power;
	ALPHA = k * power;
}
