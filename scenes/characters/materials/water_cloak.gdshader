// Tidecloak: a sheet of falling water with streaks racing down it, foam
// churning along a rippling hem, and refraction of the world behind.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always, specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.02, 0.22, 0.42);
uniform vec3 shallow : source_color = vec3(0.32, 0.82, 1.0);
uniform vec3 foam : source_color = vec3(0.9, 0.98, 1.0);
uniform float fall_speed = 1.3;
uniform float use_hem = 1.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	VERTEX = cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
	VERTEX += NORMAL * sin(UV.y * 34.0 - TIME * 7.0 + UV.x * 9.0) * 0.006 * UV.y;
}

void fragment() {
	v_paint = 0.5;
	float n = noise3(vec3(UV.x * 18.0, TIME * 0.8, 2.0));
	float hem = mix(2.0, 0.9 + 0.05 * sin(UV.x * 26.0 + TIME * 3.0) + 0.04 * n, use_hem);
	float d = hem - UV.y;
	if (d < 0.0) {
		discard;
	}
	float streak = fbm3(vec3(UV.x * 34.0, UV.y * 2.5 - TIME * fall_speed, 0.5));
	float fast = noise3(vec3(UV.x * 70.0, UV.y * 6.0 - TIME * fall_speed * 2.2, 8.0));
	float foamm = (1.0 - smoothstep(0.0, 0.07, d)) * use_hem;
	foamm = max(foamm, smoothstep(0.78, 0.95, fast) * 0.6);
	foamm = max(foamm, (1.0 - smoothstep(0.0, 0.05, UV.y)) * 0.8);
	NORMAL = bump_normal(NORMAL, VERTEX, streak * 0.008, 1.0);
	float f = fres_pow(NORMAL, VIEW, 3.0);
	vec3 behind = textureLod(screen_tex, SCREEN_UV + NORMAL.xy * 0.04, 1.5).rgb;
	vec3 col = mix(deep, shallow, smoothstep(0.25, 0.8, streak));
	ALBEDO = mix(mix(behind * shallow, col, 0.6), foam, foamm);
	ALPHA = clamp(0.6 + streak * 0.25 + foamm * 0.4 + f * 0.2, 0.0, 1.0);
	ROUGHNESS = mix(0.04, 0.5, foamm);
	SPECULAR = 0.7;
	EMISSION = shallow * streak * 0.12 + foam * foamm * 0.25;
}
