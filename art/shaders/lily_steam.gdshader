shader_type spatial;
// Steam off the cauldron or a cup: one upright card of rising wisps, turned to the viewer.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform float thick = 0.4;
uniform float fine = 1.0;            // more and smaller billows for a wide cloud
uniform vec3 below = vec3(0.0);      // light from something hot under it
uniform vec2 size = vec2(0.5, 1.0);

varying vec2 v_p;
varying flat float v_seed;

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = mod(i, 64.0);
	vec2 b = mod(i + 1.0, 64.0);
	return mix(mix(sn_hash(a), sn_hash(vec2(b.x, a.y)), f.x), mix(sn_hash(vec2(a.x, b.y)), sn_hash(b), f.x), f.y);
}

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	v_seed = fract(foot.x * 3.7 + foot.z * 1.9) * 40.0;
	vec3 to = CAMERA_POSITION_WORLD - foot;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	v_p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(foot + side * v_p.x * size.x + vec3(0.0, v_p.y * size.y, 0.0), 1.0);
}

void fragment() {
	float t = mod(TIME, 3000.0) * 0.35;
	vec2 p = v_p;
	p.x += (vn(vec2(v_seed, p.y * 1.7 - t * 1.6)) - 0.5) * 0.9 * p.y;
	float w = mix(0.42, 0.95, p.y);
	float body = smoothstep(w, w * 0.15, abs(p.x));
	float n = vn(vec2(p.x * 2.6 * fine + v_seed, p.y * 2.4 * fine - t * 2.4)) * 0.6 + vn(vec2(p.x * 5.5 * fine + v_seed, p.y * 5.0 * fine - t * 4.0)) * 0.4;
	ALPHA = body * smoothstep(0.38, 0.85, n) * smoothstep(0.0, 0.12, p.y) * pow(1.0 - p.y, 1.3) * thick;
	ALBEDO = color + below * pow(1.0 - p.y, 4.0);
}
