// Shared by the spell effects (SpellArt). Every school of magic has its own
// stuff: 0 fire, 1 water, 2 life, 3 void, 4 metal, 5 light. All of them write
// colour already multiplied by its cover (blend_premul_alpha), so one drawing
// can both glow and darken: flames with soot, shadow with a bright edge. That
// keeps them readable on bright grass and at night.
#include "res://art/shaders/include/style_noise.gdshaderinc"
global uniform float night_amount;

// What does not shine by itself goes dimmer at night.
vec3 fx_lit(vec3 c) { return c * mix(1.0, 0.45, night_amount); }

float fx_line(float x, float w) { return 1.0 - smoothstep(w * 0.4, w, abs(x)); }

// Fire from cold (0) to white hot (1).
vec3 fx_heat(float h) {
	vec3 c = mix(vec3(0.20, 0.015, 0.01), vec3(0.95, 0.14, 0.015), smoothstep(0.05, 0.38, h));
	c = mix(c, vec3(1.35, 0.52, 0.05), smoothstep(0.35, 0.65, h));
	return mix(c, vec3(1.7, 1.25, 0.55), smoothstep(0.68, 1.0, h));
}
