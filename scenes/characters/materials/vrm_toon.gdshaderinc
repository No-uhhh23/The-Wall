// The Wall: a VRoid/VRM model's surfaces in the game's own toon light.
// VrmBody builds shaders from this with "#define VRM_MASK" (cut-out) or
// "#define VRM_BLEND" (see-through) and its own render_mode line.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float cutoff : hint_range(0.0, 1.0) = 0.5;
// (Green: how much it is drawn in, see tuck.)
// Shared base bodies: vertex colour red marks the skin under the class clothes,
// drawn as a close-fitting suit in the class colour instead.
uniform float suit = 0.0;
// ...and drawn in by this much (metres, model space), so the body under the clothes never pokes through them.
uniform float tuck = 0.0;
// The bare skull (blue) drawn in under the painted scalp. Never on a bald man: his skull is what shows.
uniform float skull_tuck = 0.0;
// The skin behind the ears and jaw (low alpha) drawn in under a helm.
uniform float helm_tuck = 0.0;
// Hair: pushes the surface out along its normals (metres, model space) for fuller hair.
uniform float puff = 0.0;
// Below this height (model space, about the brows) and on faces toward the front, no puff,
// so fringes keep their gaps and the eyes stay clear.
uniform float puff_from_y = 0.0;
// how far a beard is pulled down by the open mouth under it, m (VrmFace)
uniform float jaw_drop = 0.0;
uniform vec4 suit_color : source_color = vec4(0.1, 0.1, 0.12, 1.0);
// Age. grey: hair and brows go silver (1 = white). age_lines: wrinkles drawn on
// VRoid's standard face-skin layout (eyes at uv .34/.66, .54; mouth .5, .755).
// stubble: a shadow of beard (men), in stubble_color.
uniform float grey = 0.0;
// Hair dye: the texture's light and shade kept, its colour replaced (alpha = how much).
uniform vec4 recolor = vec4(0.0);
#ifdef VRM_DYE
// Painted cloth in new colours (LilyDress.DYES), its light and shade kept; gold trim and white lace stay.
uniform vec4 dye_blue : source_color = vec4(1.0);
uniform vec4 dye_black : source_color = vec4(1.0);
uniform vec4 dye_brown : source_color = vec4(1.0);
#endif
uniform float age_lines = 0.0;
uniform float stubble = 0.0;
// a hood's shade over the face, from the eyes up (hood_y, model units)
uniform float hood_shade = 0.0;
uniform float hood_y = 0.0;
// Under a beard: where it shades the cheeks too (men_hair.gd beard_shade; black = none).
uniform sampler2D beard_shade : hint_default_black, filter_linear_mipmap;
uniform vec4 stubble_color : source_color = vec4(0.25, 0.2, 0.17, 1.0);
// Balding: hair above this height (model space, rising a little toward the back) is not
// drawn, leaving a fringe round the back and sides that lies close at its upper edge.
// 0 = a full head of hair.
uniform float bald_y = 0.0;
uniform float bald_z = 0.0;
// Under a hat: no hair above this height (model space). 0 = no hat.
uniform float hat_y = 0.0;
uniform float hat_z = -100.0;   // middle of the head: behind it the brim dips, so a tail of hair comes out below it
uniform mat4 bald_xf = mat4(1.0);   // posed -> rest, so the line stays put as the head moves
// Gloves painted on the hands of a base body (UV2, VrmBody._mark_hands): colour, alpha 0 = bare.
// finger_plates: a gauntlet's plates over the backs of the fingers.
uniform vec4 glove : source_color = vec4(0.0);
uniform vec4 finger_plates : source_color = vec4(0.0);
varying float v_suit;
varying vec2 v_hand;
varying vec3 v_model;
// Faces are shaded mostly as one piece, by the way the person faces: by its own
// normals, a face with the sun behind it had a bright band across the nose.
uniform float face = 0.0;
varying vec3 v_ahead;
#define TOON_SELF_SHADE normalize(mix(NORMAL, v_ahead, face * 0.75))
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://scenes/characters/materials/vrm_bald.gdshaderinc"

void vertex() {
	if (jaw_drop > 0.0)      // the chin's hair goes down with the lower lip; moustache and cheeks stay
		VERTEX.y -= jaw_drop * (1.0 - smoothstep(-0.0235, -0.0205, VERTEX.y)) * (1.0 - smoothstep(0.035, 0.072, abs(VERTEX.x)));
	UV = UV * uv_scale + uv_offset;
	v_suit = COLOR.r * suit;
	v_ahead = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);   // a VRM model faces +Z
	v_hand = UV2;
	VERTEX += NORMAL * 0.0011 * step(0.5, UV2.x) * step(0.5, glove.a);
	VERTEX -= NORMAL * (tuck * COLOR.g + skull_tuck * COLOR.b + helm_tuck * (1.0 - COLOR.a));
	if (puff > 0.0) {
		float w = smoothstep(puff_from_y - 0.01, puff_from_y + 0.05, VERTEX.y) * clamp(1.0 - max(NORMAL.z, 0.0) * 1.3, 0.0, 1.0);
		VERTEX += NORMAL * puff * w;
	}
	v_model = (bald_xf * vec4(VERTEX, 1.0)).xyz;
	if (hat_y > 0.0 && hat_z - v_model.z > 0.10) {
		VERTEX += transpose(mat3(bald_xf)) * under_hat(v_model, hat_y, hat_z);
		v_model += under_hat(v_model, hat_y, hat_z);
	}
	if (press_c.w > 0.5) {
		vec3 by = press_in(v_model);
		VERTEX += transpose(mat3(bald_xf)) * by;
		v_model += by;
	}
	if (bald_y > 0.0) VERTEX -= NORMAL * bald_lie(v_model, bald_y, bald_z);
}

float _crease(float d, float w) { return 1.0 - smoothstep(0.0, w, abs(d)); }
float _hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// How deep the lines of age lie at this point of the face skin (0..1).
float age_mask(vec2 uv) {
	float m = 0.0;
	float x = uv.x - 0.5;
	float ax = abs(x);
	// three furrows across the brow, bowed a little
	for (int k = 0; k < 3; k++) {
		float y0 = 0.365 + float(k) * 0.03 + x * x * 0.35;
		m = max(m, _crease(uv.y - y0, 0.0035) * smoothstep(0.17, 0.08, ax) * (0.75 - float(k) * 0.15));
	}
	// a frown line between the brows
	m = max(m, _crease(ax - 0.018 - (uv.y - 0.47) * 0.15, 0.003) * smoothstep(0.43, 0.45, uv.y) * smoothstep(0.51, 0.49, uv.y) * 0.8);
	// crow's feet fanning from the outer eye corners
	vec2 e = vec2(ax - 0.255, uv.y - 0.545);
	for (int k = 0; k < 3; k++) {
		float a = -0.45 + float(k) * 0.45;
		vec2 dir = vec2(cos(a), sin(a));
		float t = dot(e, dir);
		float off = abs(e.x * dir.y - e.y * dir.x);
		m = max(m, _crease(off, 0.003) * smoothstep(0.004, 0.012, t) * smoothstep(0.055, 0.03, t) * 0.9);
	}
	// bags under the eyes
	vec2 b = vec2((ax - 0.165) / 0.07, (uv.y - 0.585) / 0.02);
	m = max(m, _crease(length(b) - 1.0, 0.09) * step(0.0, b.y) * 0.65);
	// folds from the nose wings round the mouth
	float fx = 0.058 + (uv.y - 0.68) * 0.35;
	m = max(m, _crease(ax - fx, 0.004) * smoothstep(0.665, 0.69, uv.y) * smoothstep(0.8, 0.76, uv.y));
	// little lines down from the mouth corners
	m = max(m, _crease(ax - 0.07 - (uv.y - 0.76) * 0.2, 0.003) * smoothstep(0.76, 0.775, uv.y) * smoothstep(0.83, 0.8, uv.y) * 0.7);
	return m;
}

void fragment() {
	v_paint = 0.5;
	vec4 c = texture(tex, UV) * tint;
	if (bald_y > 0.0 && bald_over(v_model, bald_y, bald_z) > bald_locks(v_model, bald_z)) discard;
	if (press_c.w > 0.5 && press_gone(v_model)) discard;
	if (hat_y > 0.0 && v_model.y > hat_y - smoothstep(0.05, 0.10, hat_z - v_model.z) * HAT_DIP) discard;
	if (recolor.a > 0.0) {
		float l0 = dot(c.rgb, vec3(0.3, 0.55, 0.15));
		c.rgb = mix(c.rgb, recolor.rgb * (0.3 + l0 * 1.25), recolor.a);
	}
#ifdef VRM_DYE
	{
		vec3 k = c.rgb / max(tint.rgb, vec3(0.01));
		float hi = max(k.r, max(k.g, k.b)), lo = min(k.r, min(k.g, k.b)), l = dot(k, vec3(0.3, 0.55, 0.15));
		float sat = (hi - lo) / max(hi, 0.001);
		float yellow = (k.g - k.b) / max(hi - lo, 0.001);           // 0 reddish brown .. 1 gold
		float black = smoothstep(0.085, 0.045, l) * smoothstep(0.55, 0.35, sat * smoothstep(0.01, 0.04, l));
		float blue = smoothstep(0.02, 0.12, k.b - k.r) * (1.0 - black);
		float brown = smoothstep(0.02, 0.07, sat + 0.08 * smoothstep(0.3, 0.15, l)) * smoothstep(0.02, 0.0, k.b - k.r) * smoothstep(0.66, 0.5, yellow) * smoothstep(0.5, 0.34, l) * (1.0 - black);
		vec3 d = k;
		d = mix(d, dye_brown.rgb * (0.55 + l * 4.5), brown);
		d = mix(d, dye_blue.rgb * (0.25 + l * 1.25), blue);
		d = mix(d, dye_black.rgb * (0.7 + l * 9.0), black);
		c.rgb = d * tint.rgb;
	}
#endif
	if (grey > 0.0) {
		float l = dot(c.rgb, vec3(0.3, 0.55, 0.15));
		if (bald_y > 0.0) l *= bald_strands(v_model, bald_z);
		vec3 silver = vec3(0.3 + l * 0.46) * vec3(0.98, 0.98, 1.0);
		c.rgb = mix(c.rgb, l * vec3(1.06, 1.0, 0.9), min(grey * 1.4, 1.0));   // the colour goes first, or red turns skin pink halfway
		c.rgb = mix(c.rgb, silver, grey);
	}
	if (age_lines > 0.0) {
		c.rgb *= 1.0 - age_mask(UV) * 0.5 * age_lines;
		c.rgb = mix(c.rgb, c.rgb * vec3(0.96, 0.92, 0.9), age_lines * 0.5);   // thinner, duller skin
		// the blush painted on young cheeks goes: the plain skin of the nose bridge in its place
		vec2 cheek = vec2((abs(UV.x - 0.5) - 0.19) / 0.13, (UV.y - 0.635) / 0.075);
		float rosy = smoothstep(1.0, 0.45, length(cheek)) * smoothstep(0.7, 1.3, age_lines);
		if (rosy > 0.0) {
			vec3 plain = textureLod(tex, vec2(0.5, 0.60), 3.0).rgb * tint.rgb * vec3(0.98, 0.96, 0.95);
			c.rgb = mix(c.rgb, plain * (1.0 - age_mask(UV) * 0.5 * age_lines), rosy * 0.9);
		}
	}
	if (stubble > 0.0) {
		vec2 j = vec2((UV.x - 0.5) / 0.2, (UV.y - 0.69) / 0.2);
		float jaw = smoothstep(0.0, 0.25, UV.y - 0.715) * smoothstep(1.05, 0.9, length(j * vec2(1.0, 0.85)));
		// The lips stay bare, the lower one a little redder than the skin.
		vec2 lip = vec2((UV.x - 0.5) / 0.074, (UV.y - 0.764) / 0.027);
		float bare = smoothstep(1.15, 0.8, length(lip));
		vec2 low = vec2((UV.x - 0.5) / 0.05, (UV.y - 0.769) / 0.011);
		c.rgb *= mix(vec3(1.0), vec3(0.93, 0.76, 0.74), smoothstep(1.1, 0.5, length(low)) * step(0.7575, UV.y));
		jaw *= 1.0 - bare;
		float dots = step(0.45, _hash(floor(UV * 380.0)));
		c.rgb = mix(c.rgb, stubble_color.rgb, jaw * stubble * (0.35 + 0.45 * dots));
		float cheek = texture(beard_shade, UV).r * (1.0 - bare);
		// Fine hairs combed down the cheek, thinning out toward the edge.
		float hairs = _hash(floor(UV * vec2(420.0, 46.0) + vec2(0.0, 7.0 * _hash(floor(UV.xx * 420.0)))));
		c.rgb = mix(c.rgb, stubble_color.rgb, smoothstep(hairs * 0.75, hairs * 0.75 + 0.35, cheek) * 0.82 * cheek);
	}
	if (hood_shade > 0.0) {
		float under = smoothstep(-0.016, 0.004, v_model.y - hood_y + abs(v_model.x) * 0.25);
		c.rgb *= mix(vec3(1.0), vec3(0.46, 0.43, 0.55), under * hood_shade);
	}
	ALBEDO = c.rgb;
	if (v_suit > 0.5) {
		float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
		ALBEDO = suit_color.rgb * (0.75 + 0.35 * lum);
	}
	if (glove.a > 0.5 && v_hand.x > 0.5) {
		float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
		ALBEDO = glove.rgb * (0.62 + 0.5 * lum);
		if (finger_plates.a > 0.5 && v_hand.y > 0.9) {
			// three plates along each finger, dark where one slides under the next, light along its edge
			float at = fract(v_hand.y);
			ALBEDO = finger_plates.rgb * mix(0.45, 1.0, smoothstep(0.02, 0.14, at)) * (1.0 + 0.25 * smoothstep(0.75, 0.9, at));
		}
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
#ifdef VRM_MASK
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
#endif
#ifdef VRM_BLEND
	ALPHA = c.a;
#endif
}
