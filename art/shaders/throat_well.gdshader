shader_type spatial;
// Looks down a shaft that is not there: a flat disc drawn as the inside of a deep
// ringed throat (scripts/beyond/places/the_throat.gd). breath: -1 in, 1 out.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform float radius = 6.6;
uniform float breath = 0.0;
varying vec3 v_o;
varying vec3 v_eye;

void vertex() {
	v_o = VERTEX;
	v_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 d = normalize(v_o - v_eye);
	d.y = min(d.y, -0.03);
	float r = radius * (1.0 + 0.03 * breath);
	float a = dot(d.xz, d.xz);
	float b = dot(v_o.xz, d.xz);
	float c = dot(v_o.xz, v_o.xz) - r * r;
	float t = (-b + sqrt(max(b * b - a * c, 0.0))) / max(a, 1e-4);
	vec3 p = v_o + d * t;
	float deep = -p.y;
	float ang = atan(p.x, p.z);
	float n = sn_noise(vec2(ang * 2.5, deep * 0.6));
	float ring = 0.5 + 0.5 * sin((deep + n * 1.1 + breath * 0.35) * 2.6);
	float fold = 0.5 + 0.5 * sin(ang * 26.0 + n * 7.0);
	vec3 flesh = mix(vec3(0.016, 0.006, 0.010), vec3(0.115, 0.036, 0.042), pow(ring, 1.6) * (0.6 + 0.4 * fold));
	float light = exp(-deep * 0.20);
	float ember = exp(-pow((deep - 22.0) / 7.0, 2.0)) * (0.55 + 0.45 * breath);
	ALBEDO = flesh * light * 1.6 + vec3(0.16, 0.030, 0.018) * ember * (0.4 + 0.6 * ring);
}      // FIRST_PASS
}
