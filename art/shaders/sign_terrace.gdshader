shader_type spatial;
// The landing at the head of the stair (tools/sculpt/weeper.py `ring_terrace`): grey flags, moss in the joints,
// and light standing in the carved ring and in the channel that leads from it to the stair.
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.55, 0.80, 1.0);
uniform float strength = 1.1;
varying vec3 at;

void vertex() { at = VERTEX; }

float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }

void fragment() {
	vec2 p = vec2(at.x, -at.z);      // as in the sculpt: forward positive
	float row = floor((p.y + 20.0) / 1.25);
	float u = (p.x + 40.0 + mod(row, 2.0) * 0.9 + sin(row * 5.0) * 0.3) / 1.8;
	float flag = sn_hash(vec2(floor(u), row));
	u = fract(u);
	float v = fract((p.y + 20.0) / 1.25);
	float joint = min(min(u, 1.0 - u) * 1.8, min(v, 1.0 - v) * 1.25) + (sn_noise(p * 2.3) - 0.5) * 0.10;
	float cloud = sn_fbm(p * 1.1);
	float fine = sn_fbm(p * 5.0 + 2.2 * vec2(sn_fbm(p * 2.0), sn_fbm(p * 2.0 + 7.0)));
	vec3 stone = mix(vec3(0.30, 0.29, 0.34), vec3(0.50, 0.48, 0.52), flag * 0.6 + cloud * 0.4) * (0.80 + 0.22 * fine + 0.16 * sn_fbm(p * 26.0)) * (0.55 + 0.45 * smoothstep(0.02, 0.22, joint));
	float crack = abs(sn_noise(p * 1.7 + 60.0 + 0.4 * fine) - 0.5);
	stone *= 0.45 + 0.55 * smoothstep(0.0, 0.035, crack);
	stone = mix(stone, vec3(0.60, 0.62, 0.64), smoothstep(0.58, 0.80, sn_fbm(p * 3.1 + 9.0 + fine)) * 0.30);      // lichen
	float moss = smoothstep(0.16, 0.02, joint) + smoothstep(0.58, 0.72, sn_fbm(p * 0.8 + 30.0)) * 0.6;
	stone = mix(stone, mix(vec3(0.09, 0.12, 0.10), vec3(0.17, 0.21, 0.14), fine), clamp(moss, 0.0, 0.9));
	// the ring of signs
	vec2 c = p + vec2(0.0, 0.6);
	float r = length(c);
	float th = atan(c.y, c.x);
	float cut = max(max(line(r - 4.35, 0.045), line(r - 3.15, 0.045)), line(r - 1.15, 0.045));
	float k = th / 6.2831853 * 26.0;
	float i = floor(k);
	vec2 q = vec2((k - i - 0.5) * 6.2831853 / 26.0 * 3.75, r - 3.75);
	int n = int(mod(i * 5.0, 7.0));
	float t = float[7](0.0, 0.8, -0.7, 1.4, 0.3, -1.2, 0.6)[n];
	float sign_ = max(line(q.x * cos(t) + q.y * sin(t), 0.038), line(length(q * vec2(1.3, 1.0)) - 0.28, 0.038)) * step(abs(q.y), 0.44);
	cut = max(cut, sign_);
	cut = max(cut, line((abs(fract(th / 6.2831853 * 8.0) - 0.5)) * r, 0.04) * step(1.3, r) * step(r, 3.0));
	cut = max(cut, line(p.x + 0.12 * sin(p.y * 1.7), 0.07) * step(3.1, c.y));      // the channel to the stair
	float broken = smoothstep(0.45, 0.85, sn_noise(p * 0.9 + 4.0) + 0.35 * sn_noise(p * 4.0));      // it has not all stayed lit
	float pulse = 0.75 + 0.25 * sin(TIME * 0.8 - r * 1.4);
	float wet = smoothstep(0.54, 0.60, sn_fbm(p * 0.7 + 12.0) + 0.09 * (sn_fbm(p * 4.0) - 0.5) + 0.05 * smoothstep(0.2, 0.0, joint) - 0.05 * flag) * (1.0 - cut);      // rain stands in the hollows
	stone = mix(stone * vec3(0.50, 0.50, 0.56), stone * vec3(0.16, 0.17, 0.22), wet);
	ALBEDO = mix(stone, vec3(0.05, 0.06, 0.09), cut * 0.7);
	ROUGHNESS = mix(mix(0.8, 0.6, cloud), 0.06, wet);
	SPECULAR = mix(0.35, 0.8, wet);
	EMISSION = colour * cut * broken * pulse * strength * step(-0.4, at.y);
	vec2 e = vec2(0.03, 0.0);
	float h0 = sn_fbm(p * 14.0);
	vec3 bump = vec3(h0 - sn_fbm((p + e.xy) * 14.0), 0.0, -(h0 - sn_fbm((p + e.yx) * 14.0))) * 0.8;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz * (1.0 - cut), up + 0.02 * vec3(sin(p.x * 9.0 + TIME), 0.0, sin(p.y * 8.0 - TIME)), wet));
}
