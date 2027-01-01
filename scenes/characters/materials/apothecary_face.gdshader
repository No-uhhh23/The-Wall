// Lily's face, drawn like an anime heroine's: the sculpt (human.py, anime_head)
// is smooth, and eyes, lashes, brows, lips and blush are painted here in the
// head's own space (metres; y from the head joint), crisp at any distance.
shader_type spatial;

uniform vec3 tint : source_color = vec3(1.0, 0.855, 0.765);
uniform vec3 blush : source_color = vec3(1.0, 0.52, 0.50);
uniform vec3 lip : source_color = vec3(0.90, 0.40, 0.42);
uniform vec3 lash : source_color = vec3(0.17, 0.09, 0.08);
uniform vec3 brow : source_color = vec3(0.66, 0.44, 0.20);
uniform vec3 iris_dark : source_color = vec3(0.07, 0.17, 0.42);
uniform vec3 iris_mid : source_color = vec3(0.16, 0.46, 0.82);
uniform vec3 iris_light : source_color = vec3(0.56, 0.90, 1.0);

// The same names as toon_lighting, so a class's settings reach both skins.
uniform vec4 shadow_tint : source_color = vec4(0.95, 0.62, 0.60, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);

const vec2 EYE = vec2(0.0310, 0.0890);   // middle of her eye
const float W = 0.0182;                  // half its width

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	// Light a face as one soft form, not by every little bump.
	vec3 round_n = normalize((VERTEX - vec3(0.0, 0.095, 0.015)) * vec3(1.0, 0.3, 1.0));
	NORMAL = normalize(mix(NORMAL, round_n, 0.95 * smoothstep(0.02, -0.03, VERTEX.z)));
}

float cut(float d, float px) {           // 1 inside (d < 0), one soft pixel at the edge
	return clamp(0.5 - d / px, 0.0, 1.0);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 c = tint * mix(vec3(0.86, 0.66, 0.62), vec3(1.0), smoothstep(0.0, 0.6, COLOR.a));
	float side = sign(at.x);
	vec2 p = vec2(abs(at.x), at.y);
	float px = max(length(fwidth(at.xy)) * 0.75, 0.00002);
	float front = smoothstep(0.02, 0.18, -facing.z) * step(at.z, 0.0);
	float eye_glow = 0.0;

	// blush: a warm wash over the cheeks and the tip of the nose
	vec2 b = (p - vec2(0.0390, 0.0645)) / vec2(0.0130, 0.0070);
	c = mix(c, blush, 0.40 * exp(-dot(b, b)) * front);
	b = (p - vec2(0.0, 0.0700)) / vec2(0.006, 0.005);
	c = mix(c, blush, 0.16 * exp(-dot(b, b)) * front);
	// nose: a small shadow under the tip, a dot of light on it
	b = (p - vec2(0.0, 0.0655)) / vec2(0.0030, 0.0011);
	c = mix(c, vec3(0.72, 0.33, 0.27), 0.55 * exp(-dot(b, b)) * front);
	b = (p - vec2(0.0, 0.0725)) / vec2(0.0012, 0.0016);
	c = mix(c, vec3(1.0, 0.97, 0.93), 0.75 * cut(length(b) - 1.0, px / 0.0014) * front);

	// mouth: a small closed smile
	float mx = p.x / 0.0115;
	float smile = 0.0478 + 0.0020 * mx * mx;
	float body_up = 0.0024 * max(0.0, 1.0 - pow(mx, 2.0)) * (1.0 - 0.30 * exp(-mx * mx * 30.0));
	float body_low = 0.0034 * max(0.0, 1.0 - pow(p.x / 0.0092, 2.0));
	float y = p.y - smile;
	c = mix(c, lip, 0.62 * cut(max(y - body_up, -y - body_low), px * 1.6) * front);
	b = (vec2(at.x - 0.0016, at.y - 0.0460)) / vec2(0.0030, 0.0008);
	c = mix(c, vec3(1.0, 0.90, 0.88), 0.7 * exp(-dot(b, b)) * front);
	float line = max(abs(y) - 0.00050 * (1.15 - mx * 0.5), p.x - 0.0119);
	c = mix(c, vec3(0.50, 0.13, 0.15), 0.9 * cut(line, px * 1.3) * front);

	// eyes
	float beat = fract(TIME * 0.23) * 4.35;          // seconds into each cycle
	float open = min(1.0, abs(beat - 0.12) / 0.10);
	open = beat > 0.3 ? 1.0 : smoothstep(0.1, 1.0, open);
	vec2 e = p - EYE;
	float t = clamp(e.x / W, -1.0, 1.0);
	float tilt = 0.0015 * t;
	float lo = -0.0125 * pow(1.0 - t * t, 0.62) + tilt;
	float up = mix(lo + 0.0012, 0.0150 * pow(1.0 - t * t * (t > 0.0 ? 0.94 : 1.0), 0.55) + tilt, open);
	float within = cut(max(max(e.y - up, lo - e.y), abs(e.x) - W), px);
	vec3 eye = mix(vec3(0.99, 0.98, 1.0), vec3(0.70, 0.72, 0.86), smoothstep(0.0062, 0.0, up - e.y));
	vec2 q = (e - vec2(-0.0010, 0.0006)) / vec2(0.0122, 0.0150);
	float r = length(q);
	float rp = px / 0.0135;
	vec3 iris = mix(iris_light, iris_mid, smoothstep(-0.75, -0.05, q.y));
	iris = mix(iris, iris_dark, smoothstep(-0.10, 0.75, q.y));
	iris *= 0.92 + 0.10 * sin(atan(q.y, q.x) * 26.0) * smoothstep(0.35, 0.7, r);
	iris = mix(iris, iris_dark * 0.6, smoothstep(0.80, 0.97, r));
	iris = mix(iris, vec3(0.02, 0.04, 0.12), 1.0 - smoothstep(0.36 - rp, 0.44 + rp, length(q * vec2(1.05, 0.92))));
	vec2 arc = q - vec2(0.0, 0.10);
	iris += iris_light * 0.45 * (1.0 - smoothstep(0.0, 0.13, abs(length(arc) - 0.74))) * smoothstep(-0.25, -0.65, q.y);
	eye = mix(eye, iris, cut(r - 1.0, rp));
	// light in them, from the same side in both
	vec2 s = vec2(at.x - side * EYE.x, e.y);
	float shine = cut(length((s - vec2(0.0046, 0.0060)) / vec2(0.0038, 0.0046)) - 1.0, px / 0.0033);
	shine = max(shine, cut(length((s - vec2(-0.0050, -0.0062)) / vec2(0.0020, 0.0023)) - 1.0, px / 0.0017));
	shine = max(shine, 0.8 * cut(length((s - vec2(0.0075, -0.0014)) / vec2(0.0011)) - 1.0, px / 0.0009));
	eye = mix(eye, vec3(1.0), shine);
	c = mix(c, eye, within * front);
	eye_glow = within * front;

	// upper lashes: a band that swells outward into a wing, with a few points
	float out_t = smoothstep(-0.9, 1.0, t);
	float thick = 0.0014 + 0.0023 * out_t;
	float tooth = 1.0 - abs(fract(t * 2.6 + 0.15) * 2.0 - 1.0);
	thick += 0.0022 * pow(tooth, 2.0) * smoothstep(0.15, 0.6, t) * open;
	float band = max(max(e.y - up - thick, up - 0.0005 - e.y), abs(e.x) - W);
	float wx = (e.x - W * 0.86) / 0.0078;
	float wing_y = 0.0030 * open + 0.0058 * wx;
	float wing = max(abs(e.y - wing_y) - 0.0021 * (1.0 - wx), max(-wx, wx - 1.0) * 0.0078);
	float ink = cut(min(band, wing), px);
	// lower lashes, outer half only, and the crease of the lid
	float low = max(abs(e.y - lo + 0.0002) - 0.00045 * smoothstep(-0.5, 0.9, t), abs(e.x) - W * 0.98);
	ink = max(ink, 0.8 * cut(low, px) * smoothstep(-0.35, 0.3, t));
	c = mix(c, lash, ink * front);
	float fold = abs(e.y - (0.0188 * pow(max(1.0 - t * t * 0.72, 0.0), 0.6) + tilt + 0.0012)) - 0.00035;
	c = mix(c, vec3(0.70, 0.36, 0.28), 0.65 * cut(fold, px) * smoothstep(1.0, 0.75, abs(t)) * front);
	// brows
	float bt = (p.x - 0.0300) / 0.0165;
	float by = 0.1165 + 0.0030 * (1.0 - (bt - 0.25) * (bt - 0.25));
	float hair = max(abs(p.y - by) - 0.0013 * (1.0 - 0.6 * smoothstep(-0.2, 1.0, bt)), abs(p.x - 0.0300) - 0.0165);
	c = mix(c, brow, 0.9 * cut(hair, px) * front);

	ALBEDO = pow(c, vec3(1.0));
	EMISSION = c * eye_glow * 0.10;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}

// Cel light: one soft step, a warm shadow, and only a hint of cast shadows, so
// her face stays clean under hair and leaves.
void light() {
	float x = dot(NORMAL, LIGHT);
	float lit = mix(0.62, 1.0, smoothstep(-0.12, 0.16, x)) * smoothstep(-1.0, -0.3, x);
	float cast = LIGHT_IS_DIRECTIONAL ? mix(0.72, 1.0, smoothstep(0.1, 0.9, ATTENUATION)) : ATTENUATION;
	vec3 lc = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += lc * mix(shadow_tint.rgb * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION) * 0.75, vec3(1.0), lit * cast) * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	float rim = smoothstep(0.80, 0.90, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	SPECULAR_LIGHT += lc * rim_color.rgb * rim * 0.10 * lit * cast;
}
