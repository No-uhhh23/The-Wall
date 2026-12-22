shader_type spatial;
// Black water in the cave. `room` is the hall seen from the pool (rgb: lanterns
// and glow, alpha: daylight), bent to fit where you stand. It is never quite
// still: slow swells, a shiver of ripples, drips from the roof with their rings;
// and it answers to whoever wades in it (include/water_touch).
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
uniform sampler2D room : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 half_room = vec3(22.0, 24.0, 17.0);
uniform vec3 sky_light = vec3(0.9, 0.95, 1.0);
uniform vec2 half_pool = vec2(4.0, 3.0);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#include "res://art/shaders/include/water_touch.gdshaderinc"

varying vec3 v_p;
varying vec3 v_w;

void vertex() {
	v_p = VERTEX;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float wave(vec2 p) {
	return texture(noise_tex, p / 3.1 + TIME * vec2(0.021, 0.013)).r + 0.5 * texture(noise_tex, p / 1.3 - TIME * vec2(0.031, -0.037)).g;
}

vec2 hash2(float n) { return fract(sin(vec2(n * 12.9898, n * 78.233)) * 43758.5453); }

// Three drips falling in their own time, each leaving rings: slope.
vec2 drips(vec2 p) {
	vec2 s = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		float every = 3.7 + float(i) * 1.9;
		float beat = TIME / every + float(i) * 0.37;
		vec2 h = hash2(floor(beat) + float(i) * 57.0);
		float a = h.x * TAU;
		vec2 at = vec2(cos(a), sin(a)) * sqrt(h.y) * half_pool * 0.8;
		float age = fract(beat) * every;
		float r = length(p - at);
		float x = r - age * 0.75;
		float gone = exp(-age * 0.95) * smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(every - 0.6, every, age));
		s += (p - at) / max(r, 0.02) * sin(x * 19.0) * exp(-x * x * 9.0) * gone;
	}
	return s;
}

void fragment() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 d = normalize(v_p - eye);
	float e = 0.03;
	float h = wave(v_p.xz);
	vec2 slope = vec2(wave(v_p.xz + vec2(e, 0.0)) - h, wave(v_p.xz + vec2(0.0, e)) - h) * 0.24 / (e * 6.0);
	// slow swells crossing, enough to rock the lights
	slope += 0.022 * vec2(cos(v_p.x * 1.7 + v_p.z * 0.6 + TIME * 1.05), cos(v_p.z * 2.1 - v_p.x * 0.5 - TIME * 0.85));
	slope += drips(v_p.xz) * 0.30;
	vec3 touched = touch_at(v_w.xz, length(VERTEX));
	slope += touched.xy * 1.3;
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 m = reflect(d, n);
	m.y = abs(m.y);
	vec3 t = (sign(m) * half_room - v_p) / m;      // where that ray meets the hall
	vec3 at = v_p + m * max(min(t.x, min(t.y, t.z)), 0.1) - vec3(0.0, 1.2, 0.0);
	at = normalize(at);
	vec2 uv = vec2(0.5 + atan(at.x, -at.z) / TAU, acos(clamp(at.y, -1.0, 1.0)) / PI);
	vec4 c = textureLod(room, uv, 0.6);
	c *= c * 4.0;
	c = pow(c, vec4(0.80)) * 3.2;
	c.rgb = max(mix(vec3(dot(c.rgb, vec3(0.3, 0.6, 0.1))), c.rgb, 1.4) * vec3(0.82, 1.0, 1.08), 0.0);      // (the glow and the lamps carry it)
	c /= 1.0 + 1.6 * max(c.r, max(c.g, c.b));      // (never glaring)
	float f = 0.07 + 0.88 * pow(1.0 - max(dot(-d, n), 0.0), 3.5);
	vec3 col = (c.rgb + c.a * sky_light) * f * 1.25 / max(mix(0.80, 1.0, f), 0.01) + vec3(0.001, 0.020, 0.024);
	// White water, lit by the hall as a whole.
	vec4 all = textureLod(room, vec2(0.5, 0.4), 9.0);
	all *= all * 4.0;
	vec3 lit = pow(all.rgb + all.a * sky_light, vec3(0.6)) * 0.9 + vec3(0.05, 0.07, 0.08);
	float grain = texture(noise_tex, v_p.xz / 0.55 + TIME * 0.02).r * 0.55 + texture(noise_tex, v_p.xz / 0.21 - TIME * 0.03).g * 0.45;
	float foam = touched.z * smoothstep(0.24, 0.56, grain + touched.z * 0.35);
	ALBEDO = mix(col, lit, foam);
	// Thins out where the bank rises through it, unevenly, so it has no cut edge.
	float raw = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float deep = max(length(back.xyz / back.w) - length(VERTEX), 0.0) * abs(d.y);
	float shore = smoothstep(0.0, 0.16, deep + (grain - 0.5) * 0.10);
	ALPHA = max(mix(0.80, 1.0, f), foam) * shore;
}
