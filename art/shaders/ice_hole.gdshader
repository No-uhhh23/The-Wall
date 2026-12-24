shader_type spatial;
render_mode cull_back;
// A hole in the ice: deep water, and now and then something long goes by under it.
uniform float eye : hint_range(0.0, 1.0) = 0.0;      // it looks up
uniform float offset = 0.0;
uniform float speed = 1.0;

float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float t = TIME * 0.5 + offset;
	float r = length(p);
	if (r > 0.90 + 0.09 * n2(p * 3.0 + offset)) {
		discard;
	}
	vec3 deep = mix(vec3(0.004, 0.018, 0.026), vec3(0.025, 0.115, 0.14), pow(clamp(r, 0.0, 1.0), 3.0));
	float glow = n2(p * 2.3 + vec2(t * 0.35, -t * 0.2)) * n2(p * 4.1 - vec2(t * 0.22, t * 0.3));
	vec3 c = deep + vec3(0.015, 0.085, 0.09) * glow;
	// the back of it: a long band that crosses, scales catching what light there is
	float go = fract(t * 0.05 * speed) * 9.0 - 4.5;
	vec2 q = vec2(p.x * 0.8 + p.y * 0.6 - go, p.y * 0.8 - p.x * 0.6 + 0.25 * sin(p.x * 2.0 + t));
	float body = (1.0 - smoothstep(0.42, 0.62, abs(q.y))) * (1.0 - smoothstep(1.6, 2.2, abs(q.x))) * (1.0 - eye);
	vec2 s = q * vec2(9.0, 11.0);
	s.x += 0.5 * mod(floor(s.y), 2.0);
	float scale_ = smoothstep(0.25, 0.75, length(fract(s) - vec2(0.5, 0.2)));
	c = mix(c, mix(vec3(0.02, 0.07, 0.08), vec3(0.16, 0.42, 0.40), scale_ * 0.55), body * 0.85);
	// the eye
	vec2 e = p * vec2(1.0, 1.0);
	float ball = 1.0 - smoothstep(0.66, 0.74, length(e));
	float iris = 1.0 - smoothstep(0.48, 0.52, length(e));
	float slit = 1.0 - smoothstep(0.02, 0.05, abs(e.x) - 0.10 * (1.0 - e.y * e.y * 4.0));
	float rays = n2(vec2(atan(e.y, e.x) * 9.0, length(e) * 3.0));
	vec3 look = mix(vec3(0.10, 0.17, 0.16), mix(vec3(0.85, 0.55, 0.12), vec3(0.98, 0.86, 0.35), rays), iris);
	look = mix(look, vec3(0.005, 0.008, 0.01), slit * iris);
	c = mix(c, look, ball * eye);
	ALBEDO = c;
	EMISSION = c * 0.35;
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
	NORMAL = normalize(NORMAL + TANGENT * (n2(p * 5.0 + t) - 0.5) * 0.12 + BINORMAL * (n2(p * 5.0 - t + 7.0) - 0.5) * 0.12);
}
