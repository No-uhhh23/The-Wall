// Wyrmkin body: domed crimson scales with ember light glowing in the
// cracks between them, and an oil-slick sheen at grazing angles.
shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"

uniform vec3 scale_hi : source_color = vec3(0.55, 0.08, 0.04);
uniform vec3 scale_lo : source_color = vec3(0.13, 0.02, 0.035);
uniform vec3 belly : source_color = vec3(0.75, 0.45, 0.2);
uniform vec3 ember : source_color = vec3(1.0, 0.38, 0.06);
uniform vec3 sheen : source_color = vec3(1.0, 0.7, 0.25);
uniform float scale_size = 24.0;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 body_pos;

void vertex() {
	body_pos = CUSTOM0.xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	v_paint = 0.5;
	vec3 p = body_pos * vec3(scale_size, scale_size * 0.8, scale_size);
	vec3 v = voronoi3(p);
	float edge = v.y - v.x;
	float dome = 1.0 - clamp(v.x * 1.25, 0.0, 1.0);
	float crack = 1.0 - smoothstep(0.0, 0.09, edge);
	// Lighter belly plates down the front of the torso.
	float bel = smoothstep(0.03, -0.09, body_pos.z) * smoothstep(0.85, 0.95, body_pos.y)
			* smoothstep(1.45, 1.35, body_pos.y) * smoothstep(0.13, 0.06, abs(body_pos.x));
	NORMAL = bump_normal(NORMAL, VERTEX, dome * 0.003 - crack * 0.002, 1.0);
	float f = fres_pow(NORMAL, VIEW, 3.0);
	vec3 col = mix(scale_lo, scale_hi, dome * (0.55 + 0.45 * v.z));
	col = mix(col, belly * (0.5 + 0.4 * dome), bel * 0.45);
	// Iridescence: hue drifts with the cell and the angle.
	vec3 iri = 0.5 + 0.5 * cos(6.2831 * (v.z * 0.3 + f * 0.8 + vec3(0.0, 0.33, 0.67)));
	ALBEDO = col + sheen * iri * f * 0.25;
	METALLIC = 0.35;
	ROUGHNESS = mix(0.28, 0.75, crack);
	SPECULAR = 0.6;
	float flicker = 0.65 + 0.35 * sin(TIME * 2.2 + v.z * 40.0);
	EMISSION = ember * crack * flicker * 0.6 * (1.0 - bel);
}      // FIRST_PASS
}
