shader_type spatial;
// Coloured windows of the chapel (scripts/outpost/town/great_rooms.gd) and the cathedral (cathedral.gd).
// UV: metres from the foot of the window's middle, U + 10 x the window's number;
// number 20 is the round one (UV from its centre), sizes in st_size(). Number + 100 is that
// window seen from the street: dark by day, lit from within at night. DayNight sets `daylight`.
render_mode unshaded, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/stained.gdshaderinc"

uniform float daylight : hint_range(0.0, 1.0) = 1.0;

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float n = floor((UV.x + 5.0) / 10.0);
	vec2 p = vec2(UV.x - n * 10.0, UV.y);
	bool outside = n > 99.5;
	if (outside) n -= 100.0;
	vec4 size_of = st_size(n);
	vec3 col;
	float lead;
	vec2 piece;
	if (size_of.w > 0.5) {
		vec4 rose = st_rose(p);
		col = rose.rgb;
		lead = rose.a;
		piece = floor(p * 7.0);
	} else {
		float size = n < 20.0 ? 0.135 : 0.17;
		vec3 v = st_pieces(p / size, n);
		piece = v.xy;
		lead = v.z * size;
		col = st_road(v.xy * size, n, size_of.x);
		float in_from = size_of.y - abs(p.x);
		if (in_from < 0.075 && (n < 20.0 || p.y < size_of.x - size_of.z)) {      // a border of small squares
			float k = floor(p.y / 0.15);
			col = mod(k + n, 3.0) < 1.0 ? vec3(0.75, 0.06, 0.08) : (mod(k + n, 3.0) < 2.0 ? vec3(0.08, 0.16, 0.60) : vec3(0.95, 0.66, 0.18));
			lead = min(0.075 - in_from, min(fract(p.y / 0.15), 1.0 - fract(p.y / 0.15)) * 0.15);
			piece = vec2(k, sign(p.x));
		}
	}
	float tint = 0.72 + 0.5 * sn_hash(piece + n);
	float wobble = 0.82 + 0.36 * sn_fbm(p * 13.0 + piece);      // streaks and seeds in the glass
	float aa = max(fwidth(p.y), fwidth(p.x));
	float glass = smoothstep(0.008 - aa * 0.5, 0.008 + aa, lead);
	vec3 day = col * tint * wobble * 1.5;
	vec3 night = col * tint * wobble * 0.5 + vec3(0.012, 0.014, 0.022);      // only the candles on it
	if (outside) {      // the sky on old glass, a breath of colour in it; then the candles behind it
		float shine = 0.6 + 0.4 * sn_hash(piece * 1.7 + n);
		day = mix(vec3(0.10, 0.12, 0.15) * shine, col * 0.30, 0.55) * wobble;
		night = col * tint * wobble * 0.85;
	}
	ALBEDO = mix(vec3(0.016, 0.015, 0.018), mix(night, day, daylight), glass);
}      // FIRST_PASS
}
