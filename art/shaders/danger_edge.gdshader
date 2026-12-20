shader_type canvas_item;
// Near death: dark red creeping in from the edges of the screen (CombatHud).
uniform float strength = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = pow(pow(abs(p.x), 4.0) + pow(abs(p.y), 4.0), 0.25);
	d += (noise(UV * vec2(9.0, 5.0) + TIME * 0.12) - 0.5) * 0.16;
	COLOR = vec4(0.30, 0.015, 0.02, smoothstep(0.68, 1.12, d) * 0.75 * strength);
}
