shader_type spatial;
// The Mirror Door's glass (places/mirror_door.gd): the same salt under the other
// half of the day's sky, seen as in a mirror, with somebody standing in it.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float other_night : hint_range(0.0, 1.0) = 1.0;     // 1: it is night in there
uniform float near : hint_range(0.0, 1.0) = 0.0;            // how close the one inside has come
varying vec3 v_w;
varying vec3 v_n;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * vec3(0.0, 0.0, 1.0));
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec3 sky(vec3 d) {
	float up = clamp(d.y, 0.0, 1.0);
	vec3 night = mix(vec3(0.055, 0.075, 0.17), vec3(0.008, 0.012, 0.045), pow(up, 0.5));
	vec2 s = d.xz / (up + 0.25) * 34.0;
	float star = step(0.965, hash(floor(s))) * smoothstep(0.34, 0.05, length(fract(s) - 0.5));
	night += star * (0.5 + 0.5 * sin(TIME * 1.7 + hash(floor(s) + 3.0) * 40.0)) * smoothstep(0.02, 0.2, up);
	float river = sn_noise(d.xz * 2.2 + d.y) * smoothstep(0.35, 0.0, abs(d.x * 0.6 + d.y - 0.62));
	night += vec3(0.10, 0.09, 0.17) * river;
	vec3 day = mix(vec3(0.86, 0.84, 0.84), vec3(0.30, 0.50, 0.80), pow(up, 0.55));
	day += vec3(0.5) * smoothstep(0.55, 0.8, sn_noise(d.xz / (up + 0.2) * 1.4)) * up;
	return mix(day, night, other_night);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 d = normalize(v_w - CAMERA_POSITION_WORLD);
	vec3 n = v_n * -sign(dot(v_n, d));
	vec2 o = (UV - vec2(0.5, 0.86)) * vec2(4.26, -7.36);                         // metres on the pane, from its foot
	float wob = sn_noise(UV * vec2(5.0, 3.0) + TIME * 0.05) - 0.5;
	vec3 r = normalize(reflect(d, n) + vec3(wob, 0.0, wob) * 0.03);
	vec3 c;
	if (r.y > 0.0) {
		c = sky(r);
	} else {
		float t = 1.7 / max(-r.y, 0.004);
		vec2 g = (v_w.xz + r.xz * t) * 0.35;
		vec2 cell = abs(fract(g + 0.3 * sn_noise(g * 0.5)) - 0.5);
		float rim = smoothstep(0.44, 0.5, max(cell.x, cell.y)) * exp(-t * 0.05);
		vec3 pan = mix(vec3(0.70, 0.66, 0.66), vec3(0.055, 0.07, 0.13), other_night) * (1.0 + rim * 0.4);
		c = mix(pan, sky(vec3(r.x, 0.03, r.z)), smoothstep(8.0, 130.0, t));
	}
	// Hooded, tall, and nearer than it was. It keeps to the middle of the glass.
	float big = mix(0.10, 0.92, near * near);
	vec2 f = (o - vec2(wob * 0.08 + 0.35 * (1.0 - near), 0.55 * (1.0 - near))) / (big * 4.3);
	float body = length(max(abs(f - vec2(0.0, 0.33)) - vec2(0.045 + 0.055 * (0.6 - f.y), 0.30), 0.0)) - 0.055;
	float head = length((f - vec2(0.0, 0.80)) / vec2(0.78, 1.0)) - 0.095;
	float who = smoothstep(0.012, -0.012, min(body, head));
	c = mix(c, mix(vec3(0.10, 0.09, 0.10), vec3(0.004, 0.005, 0.014), other_night), who * smoothstep(0.02, 0.15, near + 0.1));
	float fres = pow(1.0 - abs(dot(d, n)), 3.0);
	float edge = smoothstep(0.34, 0.5, abs(UV.x - 0.5)) + smoothstep(0.40, 0.5, abs(UV.y - 0.5));
	c += vec3(0.20, 0.27, 0.42) * (fres * 0.3 + edge * 0.22);
	ALBEDO = c;
}      // FIRST_PASS
}
