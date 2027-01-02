shader_type spatial;
// The skin over the holes of Moonfall while its two keepers live (scripts/beyond/places/moonfall.gd): cords and cells like
// the wing of something, light behind it, a slow beat going through. UV2.x = 0 at the edge of a hole .. 1 in its middle.
// `gone` eats it away from the middle outward.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 light : source_color = vec3(0.52, 0.70, 1.0);
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float beat : hint_range(0.0, 1.0) = 0.0;
uniform vec3 touch = vec3(0.0, -99.0, 0.0);      // where somebody leans on it (own space)
uniform float pressed : hint_range(0.0, 1.0) = 0.0;
const float SLEEPER = -7.5;
varying vec3 v_o;
varying float v_in;
void vertex() {
	v_o = VERTEX;
	v_in = UV2.x;
	VERTEX -= NORMAL * (0.10 * sin(v_o.x * 0.5 + TIME * 0.7) + 0.22 * beat + 0.55 * pressed * exp(-distance(v_o, touch) * 0.55)) * v_in;
}
// Where two slow noises meet: cords that branch and run together, thick and thin.
float cords(vec2 p, float thick) {
	vec2 q = p + (vec2(sn_noise(p * 0.7 + 3.0), sn_noise(p * 0.7 + 11.0)) - 0.5) * 2.2;
	float n = abs(sn_noise(q) - 0.5) * 2.0;
	return smoothstep(thick, thick * 0.12, n);
}
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 d = b - a;
	float k = clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0);
	return length(p - a - d * k) - mix(ra, rb, k);
}
float meet(float a, float b) {
	float h = clamp(0.5 + 0.5 * (b - a) / 0.8, 0.0, 1.0);
	return mix(b, a, h) - 0.8 * h * (1.0 - h);
}
// The shadow of what hangs behind it, turning in its sleep: the cord, a thin chest, a head with two long points, arms drawn up.
float sleeper(vec2 p) {
	p *= 1.05;
	float t = TIME * 0.33;
	float s = sin(t);
	float u = sin(t * 1.7 + 1.0);
	p -= vec2(1.0 * s, 0.4 * sin(t * 0.7));
	p += (vec2(sn_noise(p * 0.5 + 5.0), sn_noise(p * 0.5 + 15.0)) - 0.5) * 0.9;
	vec2 sh = vec2(0.3 * s, 4.6);
	float d = limb(p, vec2(-0.6, 13.0), vec2(-0.2, 8.6), 0.35, 0.75);
	d = meet(d, limb(p, vec2(-0.2, 8.6), sh, 0.75, 1.55));
	vec2 h = vec2(1.1 + 0.5 * u, 1.6);
	d = meet(d, limb(p, sh, h, 0.8, 0.55));
	d = meet(d, limb(p, h, h + vec2(0.5 + 0.3 * u, -2.7), 1.0, 0.22));
	d = meet(d, limb(p, h + vec2(-0.5, 0.3), h + vec2(-2.7, 0.6), 0.50, 0.36));
	d = min(d, limb(p, h + vec2(-2.7, 0.6), h + vec2(-3.9, 2.4), 0.36, 0.03));
	d = meet(d, limb(p, h + vec2(0.5, 0.3), h + vec2(2.5, 1.2), 0.50, 0.36));
	d = min(d, limb(p, h + vec2(2.5, 1.2), h + vec2(3.2, 3.3), 0.36, 0.03));
	vec2 e = vec2(-5.2, 5.8 + 0.5 * u);
	d = meet(d, limb(p, sh, e, 0.85, 0.42));
	d = meet(d, limb(p, e, vec2(-4.9 + 0.4 * s, -0.6), 0.45, 0.25));
	e = vec2(5.0, 3.2 - 0.4 * u);
	d = meet(d, limb(p, sh, e, 0.85, 0.42));
	d = meet(d, limb(p, e, vec2(6.6, -2.2 + 0.5 * s), 0.45, 0.25));
	return smoothstep(0.50, -0.30, d);
}
#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	vec2 p = vec2(atan(v_o.x, -v_o.z) * 13.0, v_o.y * 0.55 * 1.8);
	float cord = cords(p * vec2(0.20, 0.13), 0.20);
	float fine = max(cords(p * vec2(3.1, 2.1) + 37.0, 0.10), cords(p * vec2(6.5, 4.4) + 51.0, 0.11) * 0.6) * smoothstep(0.10, 0.02, length(fwidth(p)));
	float thread = max(cords(p * vec2(0.62, 0.40) + 9.0, 0.13), cords(p * vec2(1.5, 0.95) + 21.0, 0.10) * 0.55);
	cord = max(cord, smoothstep(0.30, 0.0, v_in));      // it thickens where it has grown onto the shell
	float cloud = sn_fbm(p * vec2(0.16, 0.11) + 4.0);
	float hole = smoothstep(0.0, 0.06, gone * 1.35 - 0.12 - (1.0 - v_in) * 0.75 - 0.25 * sn_fbm(v_o.xy * 0.5 + v_o.z) + 0.10 * (1.0 - cord)) * step(0.001, gone);
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = mix(0.80, 1.0, max(cord, thread * 0.5));
	a = mix(a, 1.0, pow(1.0 - face, 2.0));
	ALPHA = a * (1.0 - hole);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 skin = mix(vec3(0.055, 0.045, 0.085), vec3(0.20, 0.13, 0.20), cloud);
	vec3 rope = mix(vec3(0.34, 0.28, 0.33), vec3(0.52, 0.46, 0.48), sn_noise(p * 1.3));
	ALBEDO = mix(skin, rope, clamp(cord * 0.85 + thread * 0.35, 0.0, 1.0));
	ROUGHNESS = mix(0.24, 0.48, cord);
	SPECULAR = 0.55;
	float run = exp(-pow((fract(length(v_o.xy - vec2(0.0, -4.0)) * 0.035 - TIME * 0.10) - 0.5) * 6.0, 2.0));
	float inner = (1.0 - cord) * (1.0 - 0.6 * thread) * smoothstep(0.10, 0.75, cloud) * (0.35 + 0.65 * face) * smoothstep(0.0, 0.7, v_in);
	float rim = exp(-pow((gone * 1.35 - 0.12 - (1.0 - v_in) * 0.75 - 0.10) * 9.0, 2.0)) * step(0.001, gone);
	inner *= (1.0 - 0.55 * fine) * (1.0 - 0.94 * sleeper(v_o.xy - vec2(0.0, SLEEPER)) * step(v_o.z, 0.0));
	EMISSION = light * (inner * (0.20 + 0.34 * beat) + fine * 0.012 + thread * run * 0.16 + cord * run * 0.05 + rim * 0.4);
	float h = cord * 1.2 + thread * 0.35 + fine * 0.10;
	NORMAL = normalize(NORMAL + vec3(-dFdx(h), dFdy(h), 0.0) * 1.3);
	}
}
