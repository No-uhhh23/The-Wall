shader_type spatial;
// The dark inside The Dry Well (scripts/wonders/small/dry_well.gd): courses of stone going
// down, seen through a flat disc by following the eye to the wall of a deep round shaft.
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float day = 1.0;
#include "res://art/shaders/include/style_noise.gdshaderinc"
varying vec3 v_l;
varying vec3 v_eye;

void vertex() {
	v_l = VERTEX;
	v_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	if (length(v_l.xz) > 0.93) { discard; }
	vec3 d = normalize(v_l - v_eye);
	float a = dot(d.xz, d.xz);
	float b = dot(v_l.xz, d.xz);
	float c = dot(v_l.xz, v_l.xz) - 0.87;
	float t = (-b + sqrt(max(b * b - a * c, 0.0))) / max(a, 0.0001);
	vec3 p = v_l + d * t;
	float deep = -p.y;
	float row = floor(deep / 0.24);
	float ang = atan(p.z, p.x) / 6.2832 * 13.0 + row * 0.43;
	vec2 cell = abs(vec2(fract(ang), fract(deep / 0.24)) - 0.5) * 2.0;
	float joint = smoothstep(0.96, 0.72, max(cell.x, cell.y));
	float s = 0.6 + 0.5 * sn_noise(vec2(floor(ang), row) * 3.1) + 0.3 * (sn_noise(vec2(ang * 5.0, deep * 20.0)) - 0.5);
	float lit = exp(-deep * 1.15) * mix(0.10, 1.0, day);
	ALBEDO = vec3(0.145, 0.135, 0.115) * s * mix(0.25, 1.0, joint) * lit;
}
