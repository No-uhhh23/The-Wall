shader_type spatial;
// The light inside the Elder Tree's wound (beyond_sites.gd): deep in, past ribs of old wood, not a painted patch.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 core : source_color = vec3(0.92, 1.0, 0.80);
uniform vec3 colour : source_color = vec3(0.24, 0.85, 0.46);
uniform vec3 wood : source_color = vec3(0.015, 0.035, 0.022);

varying vec3 v_look;

void vertex() {
	v_look = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	// Three sheets further and further in, each sliding behind the one before as you walk past.
	vec3 look = normalize(v_look);
	vec2 slip = look.xy / max(-look.z, 0.35);
	float d = length(UV);
	float breath = 0.90 + 0.10 * sin(TIME * 0.9);
	vec3 c = vec3(0.0);
	float seen = 1.0;
	for (int i = 0; i < 3; i++) {
		vec2 p = UV + slip * float(i) * 0.16;
		float a = atan(p.x, p.y);
		float l = length(p);
		float ribs = sn_noise(vec2(a * (3.0 + float(i) * 2.0) + float(i) * 9.0, l * 1.6 + float(i) * 5.0));
		float open = 1.0 - smoothstep(0.86 - float(i) * 0.20, 0.98 - float(i) * 0.16, l + (ribs - 0.5) * 0.55);
		c += seen * (1.0 - open) * mix(wood, colour * 0.55, float(i) * 0.33 + (1.0 - l) * 0.3);
		seen *= open;
	}
	float deep = exp(-d * d * 3.2);
	c += seen * mix(colour, core, deep) * (0.8 + 1.5 * deep) * breath;
	ALBEDO = c;
}      // FIRST_PASS
}
