shader_type spatial;
// A breaking wave: glassy at the foot, white where it curls over.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform float fade = 1.0;
varying float v_side;

void vertex() { v_side = COLOR.r; }      // 0 at the ends of the wave, 1 in the middle

void fragment() {
	float v = UV.y;                      // 0 behind, 1 at the lip
	vec2 w = vec2(UV.x * 9.0, v * 4.0);
	float n = sn_fbm(w * vec2(1.6, 0.8) - vec2(0.0, TIME * 3.0));
	float streak = sn_noise(vec2(UV.x * 46.0, v * 3.0 - TIME * 4.0));
	float foam = smoothstep(0.42, 0.72, v + (n - 0.5) * 0.9) + smoothstep(0.55, 0.75, streak) * smoothstep(0.1, 0.45, v) * 0.55 + smoothstep(0.62, 0.75, n) * 0.35 + (1.0 - smoothstep(0.0, 0.25, v_side + n * 0.2)) * 0.6;
	foam = clamp(foam, 0.0, 1.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float light = 0.82 + 0.18 * dot(FRONT_FACING ? NORMAL : -NORMAL, up);
	float a = mix(0.35 + 0.35 * v, 0.95, foam) * smoothstep(0.0, 0.12, v) * smoothstep(0.0, 0.15, v_side) * fade;
	vec3 c = mix(mix(vec3(0.01, 0.20, 0.36), vec3(0.06, 0.55, 0.68), v), vec3(0.92, 0.98, 1.0), foam) * light;
	ALBEDO = (fx_lit(c) + vec3(0.01, 0.07, 0.10)) * a;
	ALPHA = a;
}
