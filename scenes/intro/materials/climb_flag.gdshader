shader_type spatial;
// The climb's prayer cloths: squares of old cloth sewn over a cord, printed from a block, rained on
// and bleached for years, their free edges gone to threads. UV: across, down. COLOR.rgb = dye,
// COLOR.a = a number of its own for each cloth.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void vertex() {
	float w = UV.y * UV.y;
	float a = TIME * 3.1 + COLOR.a * 40.0 + VERTEX.x * 1.3;
	VERTEX.z += w * (0.10 + 0.08 * sin(a) + 0.05 * sin(a * 2.3 + UV.x * 2.5));
	VERTEX.y += w * 0.04 * (1.0 + sin(a * 0.8 + 1.0));
	VERTEX.x += w * 0.05 * sin(a * 0.7 + UV.x * 3.0);
}

// The block's picture: a flame in a ring, or a hand, or a wheel; worn away in places.
float ink(vec2 p, float which) {
	float r = length(p);
	float ring = smoothstep(0.035, 0.015, abs(r - 0.30));
	float d;
	if (which < 0.34) {          // a flame
		vec2 q = vec2(p.x, p.y + 0.02);
		float wide = 0.11 * sqrt(clamp((0.17 + q.y) / 0.34, 0.0, 1.0)) * smoothstep(0.20, 0.02, q.y) ;
		d = smoothstep(0.02, 0.0, abs(q.x) - wide);
		return max(ring, d);
	}
	float an = atan(p.y, p.x);
	if (which < 0.67) {          // a wheel
		d = smoothstep(0.25, 0.75, abs(sin(an * 4.0))) < 0.35 && r < 0.29 && r > 0.07 ? 1.0 : 0.0;
		return max(max(ring, d), smoothstep(0.06, 0.04, r));
	}
	vec2 g = abs(p);             // a mountain over water
	d = smoothstep(0.02, 0.0, abs(p.y - (0.10 - g.x * 1.1)) - 0.018) * step(g.x, 0.24);
	d = max(d, smoothstep(0.02, 0.0, abs(p.y + 0.17 + 0.018 * sin(p.x * 40.0)) - 0.010) * step(g.x, 0.22));
	return d;
}

void fragment() {
	float id = COLOR.a;
	vec4 big = texture(noise_tex, UV * 0.23 + id * 7.0);
	vec4 fine = texture(noise_tex, UV * vec2(1.6, 0.8) + id * 3.0);
	// frayed below and at the sides, a bite out of some
	float edge = min(min(UV.x, 1.0 - UV.x) * 1.6, (1.0 - UV.y));
	float threads = texture(noise_tex, vec2(UV.x * 6.0 + id, UV.y * 0.15)).g;
	if (edge < (threads - 0.38) * 0.22 + step(0.6, fract(id * 9.0)) * (big.r - 0.52) * 0.8) discard;
	vec3 c = COLOR.rgb;
	c = mix(c, vec3(0.50, 0.46, 0.38), 0.18 + 0.42 * smoothstep(0.35, 0.8, big.g));
	c *= 0.72 + 0.45 * fine.r;
	float print = ink((UV - vec2(0.5, 0.52)) * vec2(1.0, -1.0), fract(id * 5.3)) * smoothstep(0.30, 0.55, fine.b + 0.18);
	c = mix(c, vec3(0.055, 0.045, 0.045), print * 0.72);
	c *= mix(0.62, 1.0, smoothstep(0.0, 0.10, UV.y));       // folded over the cord
	c = mix(c, c * vec3(0.55, 0.50, 0.44), smoothstep(0.6, 1.0, UV.y + (big.b - 0.5) * 0.5) * 0.6);
	ALBEDO = c;
	BACKLIGHT = c * 0.6;
	ROUGHNESS = 1.0;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
