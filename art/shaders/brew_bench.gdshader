shader_type canvas_item;
// The bench behind the brewing game: old planks under a warm lamp, with the
// fire's light on them (heat) and the brew's colour creeping in (tint).
uniform float heat = 0.0;
uniform vec4 tint : source_color = vec4(0.0);
uniform float aspect = 1.78;
float hash(vec2 v) { return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 v) {
	vec2 i = floor(v); vec2 f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	float bend = (noise(vec2(p.x * 1.3, floor(p.y * 7.0))) - 0.5) * 0.02;
	float row = floor((p.y + bend) * 7.0);
	float inrow = fract((p.y + bend) * 7.0);
	float shift = hash(vec2(row, 3.0));
	vec2 g = vec2(p.x * 2.2 + shift * 40.0, p.y * 70.0);
	float grain = noise(g) * 0.55 + noise(g * vec2(3.0, 2.3)) * 0.3 + noise(p * 160.0) * 0.15;
	vec2 kc = vec2(fract(shift * 7.3) * aspect, (row + 0.5) / 7.0);
	float kd = length((p - kc) * vec2(1.0, 1.7));
	grain = mix(grain, 0.5 + 0.5 * sin(kd * 420.0), smoothstep(0.05, 0.01, kd) * 0.7);
	vec3 wood = mix(vec3(0.10, 0.06, 0.038), vec3(0.30, 0.19, 0.115), grain) * (0.8 + 0.35 * shift);
	float gap = smoothstep(0.0, 0.05, inrow) * smoothstep(1.0, 0.965, inrow);
	wood *= mix(0.22, 1.0, gap);
	wood *= 1.0 - 0.45 * smoothstep(0.62, 0.8, noise(p * 3.1 + 7.0));   // old spills
	float lamp = exp(-dot(p - vec2(aspect * 0.5, 0.42), p - vec2(aspect * 0.5, 0.42)) * 2.1);
	vec3 light = mix(vec3(0.34, 0.32, 0.42), vec3(1.6, 1.28, 0.9), lamp);
	float flick = 0.85 + 0.15 * noise(vec2(TIME * 7.0, 1.0));
	light += vec3(1.5, 0.5, 0.12) * heat * flick * exp(-length(p - vec2(aspect * 0.5, 0.8)) * 3.4);
	light += tint.rgb * tint.a * exp(-length(p - vec2(aspect * 0.5, 0.45)) * 4.0);
	COLOR = vec4(wood * light, 1.0);
}
