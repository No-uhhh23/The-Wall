shader_type spatial;
// A stroke of magic from one point to another: a rope of water, a tear of
// shadow, speed lines of steel. The mesh is a strip along Y that always turns
// its flat side to the camera. See SpellArt.ribbon.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform int kind = 5;
uniform vec4 tint : source_color = vec4(1.0);
uniform float head = 1.0;       // how far it has come
uniform float tail = 0.0;       // how far its end has followed
uniform float span = 5.0;       // metres
uniform float wide = 0.4;
uniform float thin = 0.0;       // 1: a trail, that thins away behind

void vertex() {
	vec3 mid = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - mid) + vec3(1e-4, 0.0, 0.0));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(mid + side * VERTEX.x * wide, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;      // 0 where the stroke starts
	float m = y * span;
	float on = smoothstep(tail - 0.02, tail + 0.18, y) * (1.0 - smoothstep(head - 0.03, head, y));
	float taper = smoothstep(0.0, 0.12, y - tail) * smoothstep(0.0, 0.07, head - y);
	vec3 c;
	float a;
	if (kind == 1) {
		float s1 = sin(m * 3.2 - TIME * 14.0) * 0.38;
		float body = 1.0 - smoothstep(0.32, 0.46, abs(x - s1 * 0.35) / max(taper, 0.05));
		float str = fx_line(x - s1, 0.16) + fx_line(x + s1, 0.13);
		float foam = smoothstep(0.5, 0.8, sn_noise(vec2(x * 4.0, m * 2.6 - TIME * 16.0)));
		a = clamp(body * (0.6 + foam * 0.35) + str * 0.8, 0.0, 1.0) * on;
		c = fx_lit(mix(vec3(0.02, 0.34, 0.62), vec3(0.80, 0.97, 1.0), clamp(foam * 0.6 + str * 0.6, 0.0, 1.0))) * a + vec3(0.02, 0.14, 0.24) * a;
	} else if (kind == 3) {
		float n = sn_fbm(vec2(x * 2.4, m * 0.9 - TIME * 5.0));
		float d = n - 0.33 - x * x * 0.42 - (1.0 - taper) * 0.3;
		float body = smoothstep(0.0, 0.14, d);
		float edge = smoothstep(-0.05, 0.02, d) * (1.0 - smoothstep(0.02, 0.14, d));
		a = (body * 0.8 + edge * 0.35) * on;
		c = (fx_lit(vec3(0.075, 0.03, 0.15)) * body * 0.8 + vec3(0.42, 0.12, 1.05) * edge * 0.95) * on;
	} else if (kind == 4) {
		float l = 0.0;
		for (int i = 0; i < 5; i++) {
			float f = float(i);
			l += fx_line(x - (sn_hash(vec2(f, 2.0)) * 1.7 - 0.85), 0.07) * smoothstep(0.35, 0.6, sn_noise(vec2(m * 0.7 + f * 17.0, f)));
		}
		a = clamp(l, 0.0, 1.0) * on * 0.75;
		c = vec3(0.62, 0.85, 1.15) * a * 1.2;
	} else {
		float n = sn_noise(vec2(x * 3.0, m * 2.0 - TIME * 9.0));
		float body = 1.0 - smoothstep(0.25, 0.7, abs(x) + (n - 0.5) * 0.4);
		float core = 1.0 - smoothstep(0.05, 0.25, abs(x));
		vec3 k = kind == 0 ? fx_heat(0.55 + 0.3 * n) : (kind == 2 ? vec3(0.20, 0.70, 0.08) : tint.rgb);
		a = body * taper * on * 0.75;
		c = (k * body + vec3(0.9, 0.85, 0.7) * core * 0.8) * taper * on;
	}
	float k = mix(1.0, y * y, thin);
	ALBEDO = c * k;
	ALPHA = a * k;
}
