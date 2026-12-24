shader_type spatial;
// The sheet over the camp at the foot of the climb: an old sail cut down, darned and patched by
// whoever slept under it last. UV in metres across and down it, COLOR.r how much it is worn thin.
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 cloth : source_color = vec3(0.60, 0.53, 0.40);
uniform vec2 size = vec2(3.0, 2.2);

// how far inside a patch laid askew at `mid` (metres), below 0 outside
float patch_at(vec2 p, vec2 mid, vec2 half_size, float turn, out vec2 q) {
	p -= mid;
	q = vec2(p.x * cos(turn) + p.y * sin(turn), p.y * cos(turn) - p.x * sin(turn));
	vec2 d = half_size - abs(q) + 0.012 * sin(q.yx * 31.0);
	return min(d.x, d.y);
}

void fragment() {
	vec2 p = UV;
	float px = fwidth(p.x) + fwidth(p.y);
	vec4 big = texture(noise_tex, p * 0.21 + 0.3);
	vec4 mid = texture(noise_tex, p * 0.9);
	vec4 fine = texture(noise_tex, p * 5.3);
	vec3 c = cloth * (0.80 + 0.36 * big.g) * (0.90 + 0.20 * fine.g);
	// three cloths sewn side by side
	float along = p.x / size.x * 3.0 + 0.02 * sin(p.y * 5.0);
	float seam = abs(fract(along + 0.5) - 0.5) * size.x / 3.0;
	c *= 0.90 + 0.13 * fract(floor(along) * 0.618 + 0.3);
	float hgt = 0.006 * smoothstep(0.022, 0.016, seam);
	float thread = smoothstep(0.004, 0.0015, abs(seam - 0.014)) * step(0.45, fract(p.y * 34.0));
	// soot over the fire, rain rings, green where it stays wet
	c = mix(c, c * vec3(0.42, 0.37, 0.34), smoothstep(0.35, 0.95, p.y / size.y + (big.r - 0.5) * 0.9) * 0.55);
	float ring = abs(big.b - 0.5);
	c *= 1.0 - 0.10 * smoothstep(0.030, 0.0, ring) * smoothstep(0.4, 0.6, mid.g) - 0.07 * smoothstep(0.49, 0.51, big.b);
	c = mix(c, vec3(0.20, 0.22, 0.10), smoothstep(0.62, 0.80, mid.b) * smoothstep(0.35, 0.0, p.y / size.y) * 0.6);
	// patches: whatever was to hand
	const vec4 AT[5] = { vec4(0.62, 1.18, 0.21, 0.17), vec4(1.95, 0.72, 0.27, 0.20), vec4(2.42, 1.62, 0.16, 0.22), vec4(1.20, 1.86, 0.19, 0.12), vec4(0.35, 0.45, 0.13, 0.15) };
	const vec3 DYE[5] = { vec3(0.24, 0.085, 0.06), vec3(0.11, 0.13, 0.15), vec3(0.42, 0.34, 0.19), vec3(0.19, 0.20, 0.12), vec3(0.40, 0.34, 0.24) };
	for (int k = 0; k < 5; k++) {
		vec2 q;
		float into = patch_at(p, AT[k].xy, AT[k].zw, 0.25 * sin(float(k) * 2.4 + 0.6), q);
		if (into > -0.02) {
			vec3 d = DYE[k] * (0.75 + 0.5 * texture(noise_tex, q * 2.7 + float(k) * 0.3).g);
			if (k == 1) d *= 0.80 + 0.40 * step(0.5, fract(q.x * 11.0));       // ticking
			c = mix(c * smoothstep(-0.02, 0.0, into) + c * 0.55 * (1.0 - smoothstep(-0.02, 0.0, into)), d, smoothstep(-0.002, 0.004, into));
			hgt = max(hgt, 0.008 * smoothstep(0.0, 0.012, into));
			float edge = abs(into - 0.018);
			float run = abs(q.x) / AT[k].z > abs(q.y) / AT[k].w ? q.y : q.x;
			thread = max(thread, smoothstep(0.0045, 0.0015, edge) * step(0.42, fract(run * 26.0)));
		}
	}
	float close = 1.0 - smoothstep(0.004, 0.012, px);
	c = mix(c, vec3(0.62, 0.56, 0.45), thread * close * 0.9);
	float weave = sin(p.x * 700.0) * sin(p.y * 700.0) * (1.0 - smoothstep(0.0008, 0.0026, px));
	c *= 1.0 + weave * 0.16;
	// worn through along the hem, and one old hole
	float hem = min(size.y - p.y, min(p.x, size.x - p.x));
	if (hem < 0.05 * mid.r * step(0.42, mid.g) + 0.10 * smoothstep(0.60, 0.72, texture(noise_tex, p * 0.63 + 0.1).g)) discard;
	if (length((p - vec2(2.72, 1.05)) * vec2(1.0, 1.5)) < 0.045 + 0.03 * fine.r) discard;
	ALBEDO = c;
	BACKLIGHT = c * vec3(0.75, 0.62, 0.45);
	ROUGHNESS = 1.0;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 n = NORMAL;
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	hgt += 0.004 * mid.r + 0.0012 * weave;
	NORMAL = normalize(abs(det) * n - sn_tilt(sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2) * close, det));
}
