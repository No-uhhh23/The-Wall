shader_type spatial;
// The trodden top of the climb's ledges: packed earth over rock, gravel that
// gathers in patches, the odd bedded stone, a paler worn line where feet go.
render_mode cull_back, depth_draw_opaque;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 earth : source_color = vec4(0.47, 0.36, 0.26, 1.0);
uniform vec4 earth_dark : source_color = vec4(0.33, 0.25, 0.19, 1.0);
uniform vec4 stone : source_color = vec4(0.63, 0.52, 0.41, 1.0);

#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_wp;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float nz(vec2 uv) {
	return texture(noise_tex, uv).g;
}

// Rounded stones on a jittered grid: (height, which stone).
vec2 pebbles(vec2 q) {
	vec2 cell = floor(q);
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = cell + vec2(float(x), float(y));
			vec3 h = fract(sin(vec3(dot(g, vec2(127.1, 311.7)), dot(g, vec2(269.5, 183.3)), dot(g, vec2(419.2, 371.9)))) * 43758.5453);
			vec2 d = q - g - 0.2 - 0.6 * h.xy;
			float a = h.z * 6.283;
			d = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * d * vec2(1.0, 1.0 + h.x * 0.7);
			float r = 0.18 + 0.30 * h.z * h.z;
			float up = 1.0 - dot(d, d) / (r * r);
			if (up > best.x) best = vec2(up, h.y);
		}
	}
	return best;
}

void fragment() {
	vec2 p = v_wp.xz;
	float big = nz(p / 23.0);
	float mid = nz(p / 5.1 + 0.3);
	float fine = nz(p / 0.9);
	vec3 c = mix(earth_dark.rgb, earth.rgb, smoothstep(0.3, 0.65, big * 0.4 + mid * 0.6));
	c *= 0.80 + fine * 0.4;
	float near = 1.0 - smoothstep(0.012, 0.05, length(fwidth(v_wp)));
	float hgt = mid * 0.05 + fine * 0.02;
	// bedded stones: broken outlines, half under the dirt
	vec2 warp = vec2(nz(p / 1.3), nz(p.yx / 1.3 + 0.4)) - 0.5;
	vec2 slab = pebbles(p / 0.62 + 7.0 + warp * 1.5);
	float bedded = smoothstep(0.02, 0.16, slab.x - 0.45 * nz(p / 0.45 + 0.7)) * step(0.55, slab.y);
	c = mix(c, stone.rgb * (0.50 + 0.6 * fine) * (0.75 + slab.y * 0.25), bedded * 0.7);
	hgt += bedded * 0.035;
	if (near > 0.0) {
		vec2 gravel = pebbles(p / 0.13);
		float there = smoothstep(0.40, 0.60, mid + (big - 0.5) * 0.6) * (1.0 - bedded) * near;
		float g = smoothstep(0.0, 0.5, gravel.x) * step(0.3, gravel.y) * there;
		c = mix(c, mix(earth_dark.rgb, stone.rgb, gravel.y) * 1.05, g * 0.85);
		hgt += g * 0.012;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2) * near, det));
	}
	v_paint = mid;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
