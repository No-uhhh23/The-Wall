shader_type spatial;
// The Wall: the burning inside of a boss (hearts, vents, runes, weapon
// edges). Slow churning light that gets hotter with `heat` and flashes to
// `flare_color` as a blow winds up. Vertex colour tints it.
render_mode cull_disabled, depth_draw_opaque, unshaded, shadows_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform vec4 flare_color : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform float heat : hint_range(0.0, 4.0) = 0.4;
uniform float flare : hint_range(0.0, 2.0) = 0.0;
uniform float energy : hint_range(0.0, 8.0) = 1.6;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	float t = TIME * 0.35;
	float n = sn_fbm(v_obj.xy * 9.0 + vec2(t, -t * 1.6)) * 0.6 + sn_fbm(v_obj.zy * 11.0 - vec2(t * 0.8, t)) * 0.4;
	float pulse = 0.88 + 0.12 * sin(TIME * (1.6 + heat));
	vec3 c = mix(core_color.rgb, flare_color.rgb, clamp(flare, 0.0, 1.0) * 0.75) * COLOR.rgb;
	float power = (0.25 + heat * 0.75 + flare * 1.5) * energy * pulse;
	// Crust floats on the light while the boss is calm, burns off later.
	float crust = smoothstep(0.35, 0.62, n + heat * 0.12);
	ALBEDO = c * power * mix(0.22, 1.0, crust) + vec3(pow(n, 4.0)) * power * 0.35;
}
