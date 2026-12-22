shader_type spatial;
// Still black water in the cave. `room` is the hall seen from the pool
// (rgb: lanterns and glow, alpha: daylight), bent to fit where you stand.
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
uniform sampler2D room : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 half_room = vec3(22.0, 24.0, 17.0);
uniform vec3 sky_light = vec3(0.9, 0.95, 1.0);
varying vec3 v_p;

void vertex() { v_p = VERTEX; }

float wave(vec2 p) {
	return texture(noise_tex, p / 3.1 + TIME * vec2(0.006, 0.004)).r + 0.5 * texture(noise_tex, p / 1.3 - TIME * vec2(0.007, -0.009)).g;
}

void fragment() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 d = normalize(v_p - eye);
	float e = 0.03;
	float h = wave(v_p.xz);
	vec3 n = normalize(vec3((h - wave(v_p.xz + vec2(e, 0.0))) * 0.24, e * 6.0, (h - wave(v_p.xz + vec2(0.0, e))) * 0.24));
	// a drip now and then, its ring widening
	float beat = TIME / 5.0;
	vec2 drop = (vec2(fract(sin(floor(beat) * 12.9) * 437.5), fract(sin(floor(beat) * 78.2) * 437.5)) - 0.5) * 4.0;
	float r = length(v_p.xz - drop);
	float ring = fract(beat) * 5.0;
	n.xz += normalize(v_p.xz - drop + 1e-4) * sin((r - ring) * 14.0) * exp(-abs(r - ring) * 5.0) * 0.10 * (1.0 - fract(beat));
	n = normalize(n);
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
	ALBEDO = (c.rgb + c.a * sky_light) * f * 1.25 / max(mix(0.80, 1.0, f), 0.01) + vec3(0.001, 0.020, 0.024);
	ALPHA = mix(0.80, 1.0, f);
}
