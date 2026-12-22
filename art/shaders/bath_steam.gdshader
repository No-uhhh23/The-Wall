shader_type spatial;
// Steam lying on the bath: upright cards, all in one mesh, each turned to the
// viewer round its own foot. UV: -0.5..0.5 across, 0..1 up; `size` as built.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.86, 0.90, 0.90);
uniform float thick = 0.42;
uniform vec2 size = vec2(2.4, 1.9);

varying vec2 v_q;
varying flat float v_seed;
varying float v_far;

void vertex() {
	vec3 foot = VERTEX - vec3(UV.x * size.x, UV.y * size.y, 0.0);
	v_seed = fract(foot.x * 3.7 + foot.z * 1.9) * 40.0;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 to = eye - foot;
	v_far = length(to.xz);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	VERTEX = foot + side * UV.x * size.x + vec3(0.0, UV.y * size.y, 0.0);
	v_q = vec2(UV.x * 2.0, UV.y);
}

void fragment() {
	float t = TIME * 0.16;
	vec2 p = v_q;
	p.x += (sn_noise(vec2(v_seed, p.y * 1.4 - t)) - 0.5) * 0.7 * p.y;
	float n = sn_fbm(vec2(p.x * 1.6 + v_seed, p.y * 2.0 - t * 1.5) + sn_noise(p * 2.0 + v_seed - t) * 0.6);
	float body = smoothstep(1.0, 0.1, abs(p.x)) * smoothstep(0.0, 0.10, p.y) * pow(1.0 - p.y, 1.2);
	ALPHA = clamp(body * smoothstep(0.34, 0.80, n) * thick * smoothstep(0.5, 1.8, v_far) * 1.6, 0.0, 0.6);
	ALBEDO = color;
}
