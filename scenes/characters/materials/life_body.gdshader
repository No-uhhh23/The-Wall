// Verdant body: woven plant fibre, bark patches, moss and softly glowing
// leaf veins. Lets light through like a leaf held up to the sun.
shader_type spatial;
render_mode diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"

uniform vec3 leaf_dark : source_color = vec3(0.1, 0.26, 0.07);
uniform vec3 leaf_light : source_color = vec3(0.36, 0.6, 0.16);
uniform vec3 bark : source_color = vec3(0.28, 0.19, 0.11);
uniform vec3 moss : source_color = vec3(0.52, 0.68, 0.2);
uniform vec3 vein_glow : source_color = vec3(0.78, 1.0, 0.45);

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 body_pos;

void vertex() {
	body_pos = CUSTOM0.xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	v_paint = 0.5;
	vec3 p = body_pos;
	// Fibres run along the limbs (mostly vertical).
	float fib = fbm3(vec3(p.x * 26.0, p.y * 4.0, p.z * 26.0));
	vec3 vor = voronoi3(p * vec3(13.0, 9.0, 13.0));
	float edge = vor.y - vor.x;
	float vein = 1.0 - smoothstep(0.0, 0.07, edge);
	float barkm = smoothstep(0.55, 0.75, fbm3(p * 4.0 + 2.0));
	float mossm = smoothstep(0.55, 0.8, fbm3(p * 7.0 + 7.0));
	vec3 base = mix(leaf_dark, leaf_light, smoothstep(0.25, 0.8, fib));
	base = mix(base, bark * (0.7 + 0.6 * fib), barkm * 0.75);
	base = mix(base, moss, mossm * 0.45);
	base = mix(base, vein_glow * 0.7, vein * 0.3);
	float h = fib * 0.0025 - vein * 0.0015 + barkm * fib * 0.003;
	NORMAL = bump_normal(NORMAL, VERTEX, h, 1.0);
	ALBEDO = base;
	ROUGHNESS = mix(0.62, 0.4, vein) + barkm * 0.2;
	SPECULAR = 0.35;
	float pulse = 0.55 + 0.45 * sin(TIME * 1.4 - p.y * 5.0);
	EMISSION = vein_glow * vein * 0.28 * pulse + vec3(0.04, 0.09, 0.02) * fres_pow(NORMAL, VIEW, 2.5);
}      // FIRST_PASS
}
