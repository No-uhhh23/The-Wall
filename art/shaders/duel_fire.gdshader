shader_type spatial;
// The Wall: the fire in the Duel Ring's dragons (duel_arena.gd): flame.gdshader's gas, but it can grow, and be blown out of
// the jaws as a long breath. From there: a small fire (TownMesh.flame). One card per fire that turns to
// the viewer: one body of burning gas that billows as it climbs, bitten into
// licks by rising noise, hot at the root.
//
// VERTEX  foot of the fire (every corner)    UV.x  -half width .. +half width
// UV.y    0 at the foot, height at the top
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.42, 0.1);
uniform float energy = 1.2;
instance uniform float grow = 1.0;
instance uniform float breath = 0.0;      // 0 a fire, 1 a breath of it along the mesh's own x, `reach` metres
instance uniform float reach = 3.0;
instance uniform float thick = 1.0;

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
	float wide = UV.x * grow;
	float tall = UV.y * grow;
	vec3 along = normalize(MODEL_MATRIX[0].xyz);
	vec3 over = normalize(cross(along, to) + vec3(0.0, 1e-4, 0.0));
	vec3 fire_ = foot + side * wide + up * (tall - 0.06) + normalize(to) * abs(wide) * 0.1;
	vec3 blown = foot + over * sign(UV.x) * mix(0.15, 1.0, step(0.01, UV.y)) * (0.5 + 0.5 * breath) + along * step(0.01, UV.y) * reach * breath;
	vec3 at = mix(fire_, blown, smoothstep(0.0, 0.25, breath));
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
	float t = mod(TIME, 2000.0) * (1.0 + 1.6 * breath) + v_seed;
	vec2 p = v_p;
	float y = p.y;
	// Slow rolls push the whole body about, quick ones only its edge; both climb.
	float roll = fn(vec2(p.x * 1.1 + v_seed, y * 1.5 - t * 1.25)) - 0.5;
	float curl = fn(vec2(p.x * 2.3 - v_seed, y * 2.7 - t * 2.3)) - 0.5;
	float x = p.x + (roll * 0.85 + curl * 0.38) * smoothstep(0.0, 0.8, y);
	// The body: full at the root, drawn in towards the top.
	float wide = mix(0.80, 1.0, breath) * pow(clamp(1.0 - y, 0.0, 1.0), 0.75) * (0.82 + 0.18 * smoothstep(0.0, 0.16, y)) + 0.02;
	wide *= mix(sqrt(smoothstep(-0.02, 0.34, y)), 1.0, breath);      // round at the root: it licks up from between the teeth
	float body = 1.0 - abs(x) / wide;
	// Billows of burning gas climb through it. They split its top into licks that
	// come to a point, and tear pieces off that burn out on their own.
	float gas = fn(vec2(x * 3.1 + v_seed, y * 2.1 - t * 1.9)) * 0.60 + fn(vec2(x * 6.4 - v_seed, y * 4.4 - t * 3.2)) * 0.40;
	float f = min(body * 1.15, 0.80) + (gas - 0.55) * mix(0.45, 2.3, smoothstep(0.0, 0.65, y)) - y * 0.22;
	float skin = smoothstep(0.0, 0.16, f);
	float heat = clamp(f * 0.95 + (gas - 0.5) * 1.0 - y * 0.55 + 0.08, 0.0, 1.0);
	vec3 c = mix(tint * vec3(0.72, 0.30, 0.35), tint, smoothstep(0.0, 0.20, heat));
	c = mix(c, mix(tint, vec3(1.0, 0.74, 0.24), 0.75), smoothstep(0.16, 0.46, heat));
	c = mix(c, vec3(1.0, 0.92, 0.62), smoothstep(0.50, 0.92, heat) * 0.85);
	ALBEDO = c * energy * mix(0.8, 1.05, heat);
	// it starts as clear gas over the coals, and stays inside the card
	ALPHA = thick * skin * mix(smoothstep(0.0, 0.30, y + f * 0.10), smoothstep(-0.01, 0.14, y + f * 0.06), breath) * mix(0.72, 0.95, heat) * smoothstep(1.0, 0.86, max(abs(p.x), y));
}
