shader_type spatial;
// The fire in the Duel Ring's dragons (duel_arena.gd): many small billows of burning gas that are born between the teeth,
// drift out, swell, turn over and burn out. One mesh of cards for a fire: UV = corner (-1..1), UV2.x = the billow's turn in
// the row, UV2.y = its own number. Everything moves here.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform float energy = 1.2;
instance uniform float grow = 1.0;
instance uniform float breath = 0.0;      // 0 a fire between the teeth, 1 a breath of it along the mesh's own x, `reach` metres
instance uniform float reach = 3.0;
instance uniform float thick = 1.0;
instance uniform float cold = 0.0;      // the black dragon's fire

varying vec2 v_q;
varying flat vec4 v_own;      // age 0..1, its number, heat, how much there is of it

vec3 three(float n) { return fract(sin(vec3(n, n + 1.7, n + 3.1) * vec3(43.7, 17.3, 91.1)) * 437.585) - 0.5; }

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 along = normalize(MODEL_MATRIX[0].xyz);
	float blown = smoothstep(0.0, 0.25, breath);
	float t = mod(TIME, 1000.0) * mix(1.05, 1.9, blown) + foot.x * 0.37 + foot.z * 0.71;
	float turn = UV2.x + t;
	float age = fract(turn);
	float n = UV2.y * 61.0 + mod(floor(turn), 97.0) * 7.0;
	vec3 r = three(n);
	vec3 side = normalize(cross(along, vec3(0.0, 1.0, 0.0)));
	vec3 sway = vec3(sin(n * 3.0 + age * 5.0 + t), cos(n * 5.0 + age * 4.0), sin(n * 7.0 - age * 6.0)) * 0.5;
	// in the jaws: out past the lips, then up round the nose
	vec3 quiet = foot + along * (0.14 + age * 0.66 + r.x * 0.16) * grow + side * (r.y * 0.20 + sway.x * 0.10 * age) * grow + vec3(0.0, (age * age * 0.62 - 0.02 + r.z * 0.05) * grow, 0.0);
	float run = pow(age, 1.15);
	vec3 thrown = foot + along * (0.10 + run * reach * breath) + (side * (r.y + sway.x * 0.5) + vec3(0.0, r.z + sway.y * 0.5, 0.0)) * 0.62 * age + vec3(0.0, age * age * 0.55, 0.0);
	float wide = mix((0.10 + 0.15 * sin(3.14 * pow(age, 0.7))) * grow, 0.10 + 0.52 * pow(age, 0.8), blown) * (0.8 + 0.5 * (r.x + 0.5));
	vec3 at = mix(quiet, thrown, blown);
	vec3 to = normalize(CAMERA_POSITION_WORLD - at);
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), to) + vec3(1e-4, 0.0, 0.0));
	vec3 y = cross(to, x);
	float a = n * 2.4 + age * (r.y * 5.0);
	vec2 c = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * UV;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + (x * c.x + y * c.y) * wide, 1.0)).xyz;
	v_q = UV;
	float there = smoothstep(0.0, mix(0.16, 0.05, blown), age) * smoothstep(1.0, mix(0.55, 0.45, blown), age);
	v_own = vec4(age, n, 1.0 - age, there * thick);
}

void fragment() {
	vec2 q = v_q;
	float age = v_own.x;
	vec2 o = vec2(fract(v_own.y * 0.137), fract(v_own.y * 0.311)) * 40.0;
	float n = sn_noise(q * 1.7 + o + vec2(0.0, -age * 2.0)) * 0.62 + sn_noise(q * 4.1 - o.yx + vec2(age * 1.5, -age * 3.0)) * 0.38;
	float fine = sn_noise(q * 8.0 + o.yx - vec2(0.0, age * 5.0));
	float d = 1.0 - length(q) + (n - 0.5) * 1.15 + (fine - 0.5) * 0.25;
	float body = smoothstep(0.12 + 0.28 * age, 0.72 + 0.10 * age, d) * smoothstep(1.0, 0.80, length(q));
	float heat = clamp(body * (1.08 - age * 1.0) + (n - 0.5) * 0.5, 0.0, 1.0);
	vec3 c = mix(vec3(0.10, 0.030, 0.016), vec3(0.80, 0.11, 0.015), smoothstep(0.02, 0.22, heat));
	c = mix(c, vec3(1.0, 0.36, 0.05), smoothstep(0.18, 0.42, heat));
	c = mix(c, vec3(1.0, 0.70, 0.22), smoothstep(0.40, 0.70, heat));
	c = mix(c, vec3(1.0, 0.94, 0.72), smoothstep(0.70, 1.0, heat));
	vec3 ice = mix(vec3(0.015, 0.025, 0.09), vec3(0.015, 0.13, 0.85), smoothstep(0.02, 0.22, heat));
	ice = mix(ice, vec3(0.06, 0.42, 1.0), smoothstep(0.18, 0.42, heat));
	ice = mix(ice, vec3(0.34, 0.78, 1.0), smoothstep(0.40, 0.70, heat));
	ice = mix(ice, vec3(0.86, 0.97, 1.0), smoothstep(0.70, 1.0, heat));
	c = mix(c, ice, cold);
	ALBEDO = c * energy * mix(0.75, 1.35, heat);
	ALPHA = clamp(body * v_own.w * mix(0.50, 0.88, heat), 0.0, 1.0);
}
