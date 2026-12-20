// Apothecary body: plain warm human skin with a soft subsurface glow at the
// rim, faint rosy cheeks and knuckles, and a fine pore grain.
shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.95, 0.835, 0.78);   // matched to Noah's model sheet
uniform vec3 blush : source_color = vec3(0.95, 0.58, 0.52);
uniform vec3 shade : source_color = vec3(0.78, 0.52, 0.44);
// Lily's face is Noah's model sheet itself (textures/apothecary/lily_face.png), laid
// over the front of the head: eyes at uv (0.27|0.73, 0.31), mouth at uv y 0.80.
uniform sampler2D face_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_face_tex = false;

vec4 sheet_face(vec3 p) {
	if (p.z > -0.03 || p.y < 1.5 || p.y > 1.66) {
		return vec4(0.0);
	}
	vec2 uv = vec2(0.5 - p.x / 0.172, 0.31 + (1.604 - p.y) / 0.104);
	vec2 q = (uv - vec2(0.5, 0.57)) / vec2(0.47, 0.5);
	float mask = 1.0 - smoothstep(0.82, 1.0, length(q));
	vec3 c = texture(face_tex, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	return vec4(c, mask);
}

// Lily's painted anime face (fallback when the sheet texture is missing) (body space: eye centres at +-x, face front is -z).
uniform vec2 eye_at = vec2(0.031, 1.602);
uniform vec2 eye_size = vec2(0.0165, 0.0135);
uniform vec3 iris_top : source_color = vec3(0.16, 0.26, 0.5);
uniform vec3 iris_low : source_color = vec3(0.55, 0.72, 0.95);
uniform vec3 lash : source_color = vec3(0.16, 0.09, 0.07);
uniform vec3 brow : source_color = vec3(0.62, 0.58, 0.52);
uniform vec3 lips : source_color = vec3(0.88, 0.5, 0.5);

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 body_pos;

void vertex() {
	body_pos = CUSTOM0.xyz;
	// Lily wears head_lily.res: a smooth face with no sculpted features under the sheet face.
}

// Paints the face over the skin. Returns colour in rgb and coverage in a.
vec4 anime_face(vec3 p) {
	if (p.z > -0.035 || p.y < 1.52 || p.y > 1.66) {
		return vec4(0.0);
	}
	vec4 o = vec4(0.0);
	float ax = abs(p.x);
	// eye: an oval, flattened on top under a heavy lash line
	vec2 e = vec2(ax - eye_at.x, p.y - eye_at.y) / eye_size;
	e.x -= e.y * 0.12;
	e.y += 0.18 * e.x * step(0.0, e.x);     // almond: the outer corner lifts                          // a slight outward tilt
	float r = length(e);
	float aa = 0.06;
	float eye = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
	eye *= 1.0 - smoothstep(0.72, 0.8, e.y);    // flat top
	if (eye > 0.0) {
		vec3 c = vec3(0.98, 0.97, 0.96);         // white
		vec2 ic = (e - vec2(-0.05, 0.02)) * vec2(1.0, 0.72);
		float ir = length(ic * vec2(1.25, 0.95));
		float iris = 1.0 - smoothstep(0.86, 0.92, ir * 0.82);
		vec3 ic_col = mix(iris_low, iris_top, smoothstep(-0.6, 0.5, ic.y));
		ic_col = mix(ic_col, iris_top * 0.5, smoothstep(0.5, 0.72, ir));    // dark rim
		float pupil = 1.0 - smoothstep(0.24, 0.3, length(ic * vec2(1.3, 0.9)));
		ic_col = mix(ic_col, vec3(0.04, 0.06, 0.05), pupil);
		c = mix(c, ic_col, iris);
		// shine: one big glint up-out, one small down-in
		float g1 = 1.0 - smoothstep(0.13, 0.18, length(e - vec2(0.22, 0.28)));
		float g2 = 1.0 - smoothstep(0.06, 0.1, length(e - vec2(-0.25, -0.35)));
		c = mix(c, vec3(1.0), max(g1, g2 * 0.85));
		// shadow from the lid
		c *= 1.0 - 0.25 * smoothstep(0.2, 0.75, e.y) * (1.0 - g1);
		o = vec4(c, eye);
	}
	// upper lash line, thick, with a flick at the outer corner
	float lid_y = 0.74 - 0.12 * e.x * e.x;
	float lid = (1.0 - smoothstep(0.07, 0.14, abs(e.y - lid_y - 0.03))) * (1.0 - smoothstep(1.05, 1.15, abs(e.x)));
	vec2 fl = e - vec2(1.12, 0.78);
	float flick = (1.0 - smoothstep(0.08, 0.14, abs(fl.y - fl.x * 0.7))) * step(0.0, fl.x) * (1.0 - smoothstep(0.2, 0.32, fl.x));
	float lower = (1.0 - smoothstep(0.03, 0.07, abs(r - 1.0))) * step(e.y, -0.2) * step(0.2, e.x) * 0.6;
	float l = max(max(lid, flick), lower);
	o = mix(o, vec4(lash, 1.0), l);
	// brows: thin soft arcs
	vec2 b = vec2(ax - eye_at.x - 0.002, p.y - eye_at.y - 0.026);
	float by = 0.0035 - 9.0 * b.x * b.x - 0.08 * b.x;
	float br = 0.7 * (1.0 - smoothstep(0.0009, 0.0016, abs(b.y - by))) * (1.0 - smoothstep(0.015, 0.02, abs(b.x)));
	o = mix(o, vec4(brow, 1.0), br * 0.9);
	// blush
	float bl = 1.0 - smoothstep(0.0, 1.0, length(vec2(ax - 0.046, p.y - 1.575) / vec2(0.014, 0.007)));
	o.rgb = mix(o.rgb, vec3(0.98, 0.55, 0.55), bl * (1.0 - o.a));
	o.a = max(o.a, bl * 0.6);
	// small mouth, a soft smile
	vec2 m = vec2(p.x, p.y - 1.557);
	float my = -0.0011 + 22.0 * m.x * m.x;
	float mouth = (1.0 - smoothstep(0.0005, 0.001, abs(m.y - my))) * (1.0 - smoothstep(0.007, 0.009, abs(m.x)));
	o = mix(o, vec4(lips * 0.8, 1.0), mouth);
	float lower_lip = 1.0 - smoothstep(0.0, 1.0, length(vec2(m.x, m.y + 0.0026) / vec2(0.0065, 0.0022)));
	o.rgb = mix(o.rgb, lips, lower_lip * 0.7 * (1.0 - o.a));
	o.a = max(o.a, lower_lip * 0.7);
	// a hint of nose
	float nose = 1.0 - smoothstep(0.0, 1.0, length(vec2(p.x + 0.002, p.y - 1.584) / vec2(0.0022, 0.0016)));
	o = mix(o, vec4(shade * 0.85, 1.0), nose * 0.4);
	return o;
}

void fragment() {
	v_paint = 0.35;
	vec3 p = body_pos;
	float grain = noise3(p * 180.0);
	float big = fbm3(p * 6.0);
	float f = fres_pow(NORMAL, VIEW, 3.0);
	vec3 c = tint * (0.96 + 0.06 * big);
	// Warmth gathers where skin is thin: cheeks, nose, ears, hands.
	float warmth = smoothstep(0.55, 0.85, big) * 0.25;
	c = mix(c, blush, warmth);
	c = mix(c, shade, f * 0.25);
	vec4 face = use_face_tex ? sheet_face(p) : anime_face(p);
	c = mix(c, face.rgb, face.a);
	ALBEDO = c;
	EMISSION = c * face.a * 0.3;   // keeps the sheet's colours from washing out in shade
	NORMAL = bump_normal(NORMAL, VERTEX, grain * 0.00012, 1.0);
	ROUGHNESS = 0.62 + grain * 0.1;
	SPECULAR = 0.35;
	BACKLIGHT = vec3(0.55, 0.22, 0.16) * (1.0 - face.a);
}
