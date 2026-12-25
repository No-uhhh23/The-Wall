shader_type spatial;
// A gust running over the ground: long threads of pale air that stretch out,
// lift and curl, with dust torn along at the foot. The mesh is the curling
// wave of SpellArt.wave_mesh, drawn long; nothing in it may hide who you fight.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform float fade = 1.0;
uniform float seed = 0.0;
varying float v_side;

void vertex() { v_side = COLOR.r; }      // 0 at the ends, 1 in the middle

void fragment() {
	float v = UV.y;                      // 0 far behind, 1 at the lip
	float bend = sn_noise(vec2(UV.x * 3.0 + seed, v * 2.0 - TIME * 1.4)) * 0.10;
	float u = UV.x + bend;
	float coarse = sn_noise(vec2(u * 15.0 + seed, v * 1.7 - TIME * 3.2));
	float fine = sn_noise(vec2(u * 44.0 - seed, v * 2.6 - TIME * 5.5));
	float thread = smoothstep(0.62, 0.68, coarse) * (1.0 - smoothstep(0.68, 0.76, coarse)) + smoothstep(0.72, 0.80, fine) * 0.45;
	float lip = smoothstep(0.72, 0.86, v + (coarse - 0.5) * 0.3) * (1.0 - smoothstep(0.86, 1.0, v));
	float dust = (1.0 - smoothstep(0.10, 0.45, v)) * smoothstep(0.35, 0.75, sn_fbm(vec2(u * 9.0, v * 5.0 - TIME * 3.0)));
	float ends = (1.0 - smoothstep(0.90, 1.0, v)) * smoothstep(0.05, 0.75, v_side) * smoothstep(0.0, 0.14, v) * fade;
	float air = clamp(thread * (0.35 + 0.65 * v) * 0.8 + lip * 0.22, 0.0, 1.0) * ends;
	float a = clamp(air * 0.60 + dust * 0.16 * ends, 0.0, 0.7);
	vec3 c = mix(vec3(0.42, 0.39, 0.34), vec3(0.86, 0.95, 1.0), clamp(air * 1.6, 0.0, 1.0));
	ALBEDO = fx_lit(c) * a + vec3(0.05, 0.08, 0.10) * air;
	ALPHA = a;
}
