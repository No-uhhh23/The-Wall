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
varying vec3 v_o;
varying float v_in;
void vertex() {
	v_o = VERTEX;
	v_in = UV2.x;
	VERTEX -= NORMAL * (0.10 * sin(v_o.x * 0.5 + TIME * 0.7) + 0.22 * beat + 0.55 * pressed * exp(-distance(v_o, touch) * 0.55)) * v_in;
}
vec2 cell(vec2 p) {      // distance to the nearest wall between cells, and which cell
	vec2 g = floor(p);
	vec2 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 c = vec2(float(i), float(j));
		float h = fract(sin(dot(g + c, vec2(127.1, 311.7))) * 43758.5);
		float k = fract(h * 57.31);
		float d = length(c + 0.5 + 0.42 * vec2(sin(h * 6.28), cos(k * 6.28)) - f);
		if (d < a) { b = a; a = d; id = h; } else if (d < b) { b = d; }
	}
	return vec2(b - a, id);
}
#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	vec2 p = vec2(atan(v_o.x, -v_o.z) * 13.0, v_o.y * 0.55);
	p += (vec2(sn_noise(v_o.xy * 0.4), sn_noise(v_o.yz * 0.4 + 5.0)) - 0.5) * 1.6;
	vec2 big = cell(p * 0.42);
	vec2 small = cell(p * 1.5 + 3.0);
	float cord = smoothstep(0.13, 0.02, big.x);
	float thread = smoothstep(0.10, 0.015, small.x);
	float hole = smoothstep(0.0, 0.06, gone * 1.35 - 0.12 - v_in * 0.0 - (1.0 - v_in) * 0.75 - 0.25 * sn_fbm(v_o.xy * 0.5 + v_o.z) + 0.10 * (1.0 - cord)) * step(0.001, gone);
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = mix(0.72, 0.97, max(cord, thread * 0.6));
	a = mix(a, 0.98, pow(1.0 - face, 2.0));
	ALPHA = a * (1.0 - hole);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 skin = mix(vec3(0.20, 0.17, 0.24), vec3(0.36, 0.30, 0.38), sn_fbm(p * 0.9));
	ALBEDO = mix(skin, vec3(0.50, 0.46, 0.50), max(cord, thread * 0.5));
	ROUGHNESS = 0.32;
	SPECULAR = 0.5;
	float run = exp(-pow((fract(length(v_o) * 0.03 - TIME * 0.11 + big.y * 0.15) - 0.5) * 7.0, 2.0));
	float inner = (1.0 - cord) * (0.16 + 0.20 * small.y) * (0.5 + 0.5 * face);
	float rim = exp(-pow((gone * 1.35 - 0.12 - (1.0 - v_in) * 0.75 - 0.10) * 9.0, 2.0)) * step(0.001, gone);
	EMISSION = light * (inner * (0.55 + 0.45 * beat) + thread * (1.0 - cord) * 0.10 + cord * run * 0.35 + rim * 0.5);
	NORMAL = normalize(NORMAL + vec3(dFdx(big.x + small.x * 0.4), dFdy(big.x + small.x * 0.4), 0.0) * -1.2);
	}
}
