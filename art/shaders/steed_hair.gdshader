shader_type spatial;
// The Wall: manes, tails and tufts of a mount (tools/sculpt/steeds.py).
// Painted like the rest of the animal; every lock is drawn in strands, shines
// in one soft band and moves with the wind and the ride.
//   COLOR.rgb paint   UV2.y metres along the lock   CUSTOM0 rest pose
// A lock of hair (kind 12 in COLOR.a, as in mob_hide.gdshader) is a broad strip
// that is cut into single hairs here, each ending where it likes:
//   UV2.x across it, 0..1   UV.x 0 root .. 1 tip   UV.y how many hairs + its own number 0..1
// Too far off to tell them apart it is whole again, only pointed.
render_mode cull_disabled, depth_draw_opaque, alpha_to_coverage;      // each hair's edge in four steps where there is MSAA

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
varying flat float v_kind;

void vertex() {
	v_obj = CUSTOM0.xyz;
	v_along = UV2.y;
	v_kind = floor(floor(COLOR.a * 255.0 + 0.5) / 16.0);
	float t = clamp(UV2.y / 0.3, 0.0, 1.6);
	t *= t;
	vec3 p = VERTEX;
	VERTEX += drift * t;
	VERTEX += vec3(sin(TIME * 2.3 + p.y * 5.0 + p.z * 3.0), sin(TIME * 1.7 + p.z * 6.0) * 0.5, cos(TIME * 2.0 + p.y * 4.0)) * sway * t * (1.0 + length(drift) * 3.0);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	float one = 0.5;        // this hair's own number
	float whole = 1.0;
	float body = 0.5;       // 1 on its middle .. 0 at its edge
	if (v_kind > 11.5) {
		float many = floor(UV.y);
		float id = fract(UV.y) * 91.0;
		float across = clamp(UV2.x, 0.0, 1.0);             // at a triangle's rim the numbers run past its corners: without this the strip's outline shows
		float down = clamp(UV.x, 0.0, 1.0);
		float x = across * many + (sn_noise(vec2(id, v_along * 13.0)) - 0.5) * 3.0 * UV.x + (sn_noise(vec2(id + 7.0, UV2.x * 3.0 + v_along * 30.0)) - 0.5) * 0.9 * UV.x;
		float wide = fwidth(UV2.x) * many;                 // hairs in a pixel: from the plain coordinates, which have no jumps in them
		float far = smoothstep(0.40, 1.1, wide);
		one = sn_hash(vec2(floor(x), floor(id * 8.0)));
		body = 1.0 - abs(fract(x) - 0.5) * 2.0;
		float out_ = abs(across - 0.5) * 2.0;
		float ends = mix(1.04, 0.42, pow(out_, 1.4)) * mix(0.66 + 0.40 * one, 0.97, far);
		float t = down / ends;
		float gap = mix(0.14, 0.86, smoothstep(0.02, 0.95, t)) * (1.0 - far);
		// The lock itself comes to a point, its edge ragged by a hair here and there.
		float t_ = down * down;
		float lim = sqrt(max(1.0 - t_ * mix(0.80, 1.20, fract(id * 0.37)), 0.0)) * 0.94 + (one - 0.55) * 0.34 * smoothstep(0.0, 0.3, down) * (1.0 - t_);
		float rim = (min(lim, 0.97) - out_) / clamp(fwidth(across) * 4.0, 0.02, 0.5) + 0.5;
		whole = min((body - gap) / clamp(wide * 2.6, 0.05, 1.0) + 0.5, (1.0 - t) / clamp(fwidth(UV.x) / ends, 0.01, 0.12));
		whole = min(whole, rim);
	}
	ALPHA = clamp(whole, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.3;
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float near = 1.0 - smoothstep(9.0, 22.0, length(VERTEX));
	float strand = v_kind > 11.5 ? 0.72 : sn_noise(vec2((v_obj.x + v_obj.z) * 170.0 + v_obj.y * 40.0, v_along * 9.0));
	vec3 c = dark_floor(base_color.rgb * COLOR.rgb, 0.06);
	c *= mix(1.0, mix(0.62, 1.16, strand), near);
	c *= mix(v_kind > 11.5 ? 0.90 : 0.62, 1.0, smoothstep(0.0, 0.09, v_along));        // dark where it leaves the skin
	v_paint = strand;
	v_gloss = 0.16 * strand;
	v_tight = 10.0;
	if (v_kind > 11.5) {
		c *= mix(1.0, mix(0.74, 1.16, one) * mix(0.72, 1.04, body), near) * mix(0.64, 1.02, smoothstep(0.0, 0.6, UV.x));
		v_paint = mix(0.5, one, near);
		v_gloss = 0.24 * one * body;
		v_tight = 22.0;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * c * glow * smoothstep(0.08, 0.35, v_along);
}      // FIRST_PASS
}
