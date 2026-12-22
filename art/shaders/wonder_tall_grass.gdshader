shader_type spatial;
// The Tall Grass (scripts/wonders/kinds/grass_hunter.gd): lies down before whatever runs
// through it, and round your own feet. COLOR.r height, .g which blade, .b gone to seed.
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 low = vec3(0.05, 0.06, 0.02);
uniform vec3 mid : source_color = vec3(0.24, 0.28, 0.08);
uniform vec3 high : source_color = vec3(0.55, 0.47, 0.20);
uniform vec4 beast = vec4(0.0);           // x, z, heading
uniform float fast = 0.0;
uniform vec3 path[14];                    // x, z, how flat still
uniform vec3 feet = vec3(0.0);
uniform mat4 home = mat4(1.0);
varying float v_tone;
varying float v_down;
varying float v_crest;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 at = (home * vec4(root, 1.0)).xz;
	float t = COLOR.r;
	vec2 lean = vec2(0.0);
	float down = 0.0;
	vec2 b = at - beast.xy;
	float ahead = dot(b, beast.zw);
	vec2 side = b - beast.zw * ahead;
	// A V of bent stalks: it opens from the nose backwards, wider the faster it goes.
	float off = length(side);
	float wing = 0.9 + max(-ahead + 1.8, 0.0) * 0.40;
	float in_v = smoothstep(wing + 0.7, wing - 0.3, off) * smoothstep(3.4, 1.2, ahead) * smoothstep(-8.0, -2.0, ahead);
	float crest = exp(-pow((off - wing) / 0.55, 2.0)) * smoothstep(3.0, 1.0, ahead) * smoothstep(-9.0, -1.0, ahead) * (0.25 + 0.75 * fast);
	crest = max(crest, exp(-dot(b - beast.zw * 2.0, b - beast.zw * 2.0) * 0.55) * fast);      // the grass heaped up before its nose
	lean += (beast.zw * 0.8 + normalize(side + 0.001) * 0.9) * (in_v + 0.5 * crest) * (0.35 + 0.95 * fast);
	down = in_v * (0.45 + 0.5 * fast);
	for (int i = 0; i < 14; i++) {
		vec2 q = at - path[i].xy;
		float f = exp(-dot(q, q) * 0.17) * path[i].z;
		lean += normalize(q + 0.001) * f * 0.9;
		down = max(down, f * 0.95);
	}
	vec2 y = at - feet.xy;
	float me = exp(-dot(y, y) * 2.2) * feet.z;
	lean += normalize(y + 0.001) * me * 0.8;
	down = max(down, me * 0.6);
	float gust = sn_noise(at * 0.16 + vec2(TIME * 0.55, TIME * 0.18));
	vec2 wind = vec2(0.30, 0.12) * (gust - 0.25) + vec2(sin(TIME * 2.3 + at.x * 1.7 + COLOR.g * 9.0), cos(TIME * 1.9 + at.y * 1.3)) * 0.035;
	float near = exp(-dot(b, b) * 0.09) * (0.3 + 0.7 * fast);                      // it all shakes round it
	wind += vec2(sin(TIME * 31.0 + at.x * 5.0 + COLOR.g * 9.0), cos(TIME * 27.0 + at.y * 6.0)) * 0.22 * near;
	lean = lean + wind * (1.0 - down);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = w.y - root.y;
	mat3 out_ = mat3(inverse(home));
	vec3 push = out_ * vec3(lean.x, 0.0, lean.y);
	w += push * h * t;
	w.y -= h * t * clamp(down * 0.95 + dot(lean, lean) * 0.22, 0.0, 0.90);
	w.y += h * t * 0.60 * crest * (1.0 - down * 0.7);                      // shouldered up: you see it come over the top of the rest
	v_crest = crest;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	v_tone = sn_noise(at * 0.35 + 4.0) * 0.6 + COLOR.g * 0.4 + gust * 0.25;
	v_down = down;
}

void fragment() {
	float t = COLOR.r;
	vec3 c = mix(low, mid * (0.75 + 0.5 * v_tone), smoothstep(0.05, 0.55, t));
	c = mix(c, high * (0.7 + 0.5 * v_tone), smoothstep(0.50, 1.0, t + COLOR.b * 0.25));
	if (COLOR.b > 0.5) {                                                   // an ear: two rows of grains on a stalk
		float v = UV.y * 2.0 - 1.0;
		float taper = 0.35 + 0.65 * sin(3.1416 * clamp(UV.x * 0.9 + 0.08, 0.0, 1.0));
		float s = v < 0.0 ? -1.0 : 1.0;
		float k = fract(UV.x * 8.0 + s * 0.25) - 0.5;
		float grain = length(vec2(k * 1.9, (abs(v) / taper - 0.42 - k * 0.55) / 0.40));
		if (grain > 1.0 && abs(v) > 0.09) { discard; }
		c = mix(vec3(0.68, 0.61, 0.34), vec3(0.36, 0.29, 0.13), smoothstep(0.3, 1.0, grain)) * (0.65 + 0.5 * v_tone);
	}
	c = mix(c, vec3(0.50, 0.44, 0.24) * (0.50 + 0.5 * v_tone) * smoothstep(0.0, 0.45, t), v_down * 0.8);                                          // laid flat, it shows its pale side
	c = mix(c, vec3(0.80, 0.70, 0.45), clamp(v_crest, 0.0, 1.0) * 0.55 * t);
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + vec3(0.0, 0.001, 0.0));
	ALBEDO = c;
	BACKLIGHT = c * 0.5;
	ROUGHNESS = 0.85;
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.7, t));
}
