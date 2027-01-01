// Argent body: brushed, mirror bright silver fitted from sections, with
// engraved seams. Needs a sky or reflection probe to shine.
shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.82, 0.84, 0.88);
uniform vec3 warm : source_color = vec3(1.0, 0.86, 0.62);
uniform float seam_spacing = 0.19;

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
	float brushed = noise3(vec3(p.x * 3.0, p.y * 260.0, p.z * 3.0));
	float big = fbm3(p * 3.0);
	// Horizontal seams every seam_spacing, gently warped.
	float sy = p.y / seam_spacing + (big - 0.5) * 0.25;
	float seam = 1.0 - smoothstep(0.0, 0.035, abs(fract(sy) - 0.5) - 0.465);
	seam = clamp(seam, 0.0, 1.0);
	// A centre line down the front and back like a forged join.
	seam = max(seam, 1.0 - smoothstep(0.003, 0.007, abs(p.x)));
	float h = -seam * 0.0015 + brushed * 0.0002;
	NORMAL = bump_normal(NORMAL, VERTEX, h, 1.0);
	float f = fres_pow(NORMAL, VIEW, 4.0);
	ALBEDO = mix(tint * (0.86 + 0.14 * brushed), warm, f * 0.35) * (1.0 - seam * 0.6);
	METALLIC = 0.45;
	ROUGHNESS = 0.1 + brushed * 0.1 + big * 0.05 + seam * 0.35;
	SPECULAR = 0.6;
}      // FIRST_PASS
}
