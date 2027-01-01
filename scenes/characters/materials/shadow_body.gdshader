// Voidborn body: a glossy obsidian void with depth inside and a glowing
// outline. The hard outline itself is the next pass (shadow_outline).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"

uniform vec3 void_color : source_color = vec3(0.022, 0.018, 0.032);
uniform vec3 edge_col : source_color = vec3(0.7, 0.5, 1.0);
uniform vec3 nebula_color : source_color = vec3(0.32, 0.12, 0.62);
uniform float edge_power = 3.5;
uniform float edge_strength = 1.6;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 body_pos;

void vertex() {
	body_pos = CUSTOM0.xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	v_paint = 0.5;
	vec3 view_w = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float f = fres_pow(NORMAL, VIEW, edge_power);
	// Parallax: sample the nebula "behind" the surface so it shifts as you move.
	vec3 q = body_pos * 2.6 - view_w * 0.4 + vec3(0.0, TIME * 0.04, TIME * 0.02);
	float neb = smoothstep(0.42, 0.9, fbm3(q));
	vec3 sp = body_pos * 48.0 - view_w * 1.6;
	float sh = hash13(floor(sp));
	float star = step(0.988, sh) * (0.55 + 0.45 * sin(TIME * 2.0 + sh * 60.0));
	// Faint obsidian conchoidal ripples in the gloss.
	float ripple = fbm3(body_pos * 9.0);
	NORMAL = bump_normal(NORMAL, VERTEX, ripple * 0.004, 1.0);
	ALBEDO = void_color;
	METALLIC = 0.0;
	ROUGHNESS = 0.05 + ripple * 0.08;
	SPECULAR = 0.85;
	EMISSION = nebula_color * neb * 0.22 + edge_col * star * 0.9 + edge_col * f * edge_strength;
}      // FIRST_PASS
}
