shader_type spatial;
// The fire under Lily's cauldron: a few cards, one behind the other, each with
// its own tongues climbing through moving noise.
// VERTEX the middle of a card's foot, UV corner (-1..1, 0..1), UV2 (width, height), COLOR.r seed
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;      // (fog would be added over the whole card)

uniform float level = 1.0;

varying vec2 v_p;
varying flat float v_seed;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - foot;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	v_p = UV;
	v_seed = COLOR.r * 31.0;
	vec3 at = foot + side * UV.x * UV2.x + vec3(0.0, UV.y * UV2.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float t = TIME * 1.15 + v_seed;
	vec2 p = v_p;
	float x = p.x * (1.0 + 0.22 * smoothstep(0.35, 0.0, p.y));
	x += (noise(vec2(p.y * 2.6 - t * 1.6, v_seed)) - 0.5) * p.y * 0.5 + (noise(vec2(p.y * 6.0 - t * 2.6, x * 1.5 + v_seed)) - 0.5) * p.y * 0.25;
	float reach = (0.42 + 0.75 * noise(vec2(x * 3.1 + v_seed * 1.7, t * 0.8))) * (1.0 - pow(min(abs(x), 1.0), 2.6));      // how high the fire stands here just now
	float lick = noise(vec2(x * 5.0 + v_seed, p.y * 1.6 - t * 2.6)) * 0.6 + noise(vec2(x * 11.0 - v_seed, p.y * 3.4 - t * 4.4)) * 0.4;
	float d = reach - p.y - (1.0 - lick) * (0.06 + 0.50 * p.y);
	float a = smoothstep(0.0, 0.20, d) * smoothstep(0.0, 0.26, p.y) * smoothstep(1.0, 0.7, abs(p.x)) * smoothstep(1.0, 0.72, p.y);
	float heat = clamp(d * 1.25, 0.0, 1.0) * (0.72 + 0.28 * lick);
	vec3 c = mix(vec3(0.95, 0.16, 0.02), vec3(1.0, 0.50, 0.10), smoothstep(0.0, 0.45, heat));
	c = mix(c, vec3(1.0, 0.86, 0.46), smoothstep(0.45, 0.95, heat));
	ALBEDO = c * a * 0.50 * level;
}
