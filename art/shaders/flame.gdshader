shader_type spatial;
// The Wall: a small fire (TownMesh.flame). One card per fire that turns to
// the viewer: one body of burning gas that billows as it climbs, bitten into
// licks by rising noise, hot at the root.
//
// VERTEX  foot of the fire (every corner)    UV.x  -half width .. +half width
// UV.y    0 at the foot, height at the top
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.42, 0.1);
uniform float energy = 1.2;
uniform float grand = 0.0;      // 1: a fire as tall as a house: many tongues one behind the other, dark red between them, pale only at the root
uniform float hangs = 0.0;      // 1: it burns on something in the air, and comes to a point below too

varying vec2 v_p;       // -1..1, 0..1
varying flat float v_seed;

void vertex() {
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_seed = fract(foot.x * 0.371 + foot.z * 0.713) * 40.0;
	vec3 to = CAMERA_POSITION_WORLD - foot;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	// Seen from above, the card leans back so the fire keeps its height.
	vec3 lean = -normalize(vec3(to.x, 0.0, to.z) + vec3(0.0, 0.0, 1e-4)) * clamp(to.y / max(length(to), 0.1), 0.0, 0.8);
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + lean);
	vec3 at = foot + side * UV.x + up * (UV.y - 0.06) + normalize(to) * abs(UV.x) * 0.3;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	v_p = vec2(sign(UV.x), UV.y > 0.0 ? 1.0 : 0.0);
}

// Value noise whose cells repeat every 64, so the numbers stay small however
// long the game has run (large ones made the two sides of a cell disagree, and
// the flame showed flat cuts).
float fn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 a = mod(i, 64.0);
	vec2 b = mod(i + 1.0, 64.0);
	return mix(mix(sn_hash(a), sn_hash(vec2(b.x, a.y)), f.x), mix(sn_hash(vec2(a.x, b.y)), sn_hash(b), f.x), f.y);
}

void fragment() {
	float t = mod(TIME, 2000.0) + v_seed;
	vec2 p = v_p;
	float y = p.y;
	// Slow rolls push the whole body about, quick ones only its edge; both climb.
	float roll = fn(vec2(p.x * 1.1 + v_seed, y * 1.5 - t * 1.25)) - 0.5;
	float curl = fn(vec2(p.x * 2.3 - v_seed, y * 2.7 - t * 2.3)) - 0.5;
	float x = p.x + (roll * 0.85 + curl * 0.38) * smoothstep(0.0, 0.8, y);
	// The body: full at the root, drawn in towards the top.
	float wide = 0.80 * pow(clamp(1.0 - y, 0.0, 1.0), 0.75) * (0.82 + 0.18 * smoothstep(0.0, 0.16, y)) + 0.02;
	wide *= mix(1.0, sqrt(smoothstep(-0.01, 0.26, y)), hangs);
	float body = 1.0 - abs(x) / wide;
	// Billows of burning gas climb through it. They split its top into licks that
	// come to a point, and tear pieces off that burn out on their own.
	float gas = fn(vec2(x * 3.1 + v_seed, y * 2.1 - t * 1.9)) * 0.60 + fn(vec2(x * 6.4 - v_seed, y * 4.4 - t * 3.2)) * 0.40;
	float f = min(body * 1.15, 0.80) + (gas - 0.55) * mix(0.45, 2.3, smoothstep(0.0, 0.65, y)) - y * 0.22;
	float tongues = 1.0;
	if (grand > 0.0) {
		float bend = fn(vec2(x * 4.0 + v_seed, y * 3.0 - t * 1.7)) - 0.5;
		float one = 1.0 - abs(2.0 * fn(vec2(x * 4.6 + bend * 2.2 - v_seed, y * 1.7 - t * 1.5)) - 1.0);
		float two = 1.0 - abs(2.0 * fn(vec2(x * 10.5 + bend * 4.0 + v_seed, y * 3.6 - t * 2.8)) - 1.0);
		tongues = mix(1.0, smoothstep(0.25, 0.95, one * 0.62 + two * 0.38), grand);
		f += (two - 0.62) * 0.55 * grand * smoothstep(0.05, 0.5, y) - (1.0 - tongues) * 0.34 * grand * smoothstep(0.10, 0.75, y);
	}
	float skin = smoothstep(0.0, mix(0.16, 0.30, grand), f);
	float heat = clamp(f * 0.95 + (gas - 0.5) * 1.0 - y * 0.55 + 0.08, 0.0, 1.0);
	heat *= mix(1.0, (0.30 + 0.70 * tongues) * mix(1.0, 0.62, smoothstep(0.1, 0.8, y)), grand);
	vec3 c = mix(tint * vec3(0.72, 0.30, 0.35), tint, smoothstep(0.0, 0.20, heat));
	c = mix(c, mix(tint, vec3(1.0, 0.74, 0.24), 0.75), smoothstep(0.16, 0.46, heat));
	c = mix(c, vec3(1.0, 0.92, 0.62), smoothstep(0.50, 0.92, heat) * 0.85);
	ALBEDO = c * energy * mix(0.8, 1.05, heat);
	// it starts as clear gas over the coals, and stays inside the card
	ALPHA = skin * smoothstep(-0.01, 0.14, y + f * 0.06) * mix(mix(0.72, 0.42 + 0.3 * tongues, grand), 0.95, heat) * smoothstep(1.0, 0.86, max(abs(p.x), y));
}
