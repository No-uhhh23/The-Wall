shader_type spatial;
// The Wall: manes, tails and tufts of a mount (tools/sculpt/steeds.py).
// Painted like the rest of the animal; every lock is drawn in strands, shines
// in one soft band and moves with the wind and the ride.
//   COLOR.rgb paint   UV2.y metres along the lock   CUSTOM0 rest pose
render_mode cull_disabled, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

uniform vec4 base_color : source_color = vec4(1.0);
uniform float glow : hint_range(0.0, 2.0) = 0.0;
uniform float sway = 0.016;           // metres, 30 cm along the lock
uniform vec3 drift = vec3(0.0);       // pushed back by speed, model space

#define TOON_GLOSS
#define TOON_SHEEN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_obj;
varying float v_along;

void vertex() {
	v_obj = CUSTOM0.xyz;
	v_along = UV2.y;
	float t = clamp(UV2.y / 0.3, 0.0, 1.6);
	t *= t;
	vec3 p = VERTEX;
	VERTEX += drift * t;
	VERTEX += vec3(sin(TIME * 2.3 + p.y * 5.0 + p.z * 3.0), sin(TIME * 1.7 + p.z * 6.0) * 0.5, cos(TIME * 2.0 + p.y * 4.0)) * sway * t * (1.0 + length(drift) * 3.0);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float near = 1.0 - smoothstep(9.0, 22.0, length(VERTEX));
	float strand = sn_noise(vec2((v_obj.x + v_obj.z) * 170.0 + v_obj.y * 40.0, v_along * 9.0));
	vec3 c = dark_floor(base_color.rgb * COLOR.rgb, 0.06);
	c *= mix(1.0, mix(0.62, 1.16, strand), near);
	c *= mix(0.62, 1.0, smoothstep(0.0, 0.09, v_along));        // dark where it leaves the skin
	v_paint = strand;
	v_gloss = 0.16 * strand;
	v_tight = 10.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * c * glow * smoothstep(0.08, 0.35, v_along);
}      // FIRST_PASS
}
