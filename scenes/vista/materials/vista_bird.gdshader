shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Great birds circling far below the cliff. Each MultiMesh instance sits at
// its flock centre; INSTANCE_CUSTOM = (radius, angular speed, phase, height).

#include "res://scenes/vista/materials/vista_common.gdshaderinc"

uniform vec3 bird_color : source_color = vec3(0.1, 0.1, 0.13);

varying vec3 wp;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float a = TIME * c.y + c.z;
	float flap = sin(TIME * 7.0 + c.z * 7.0);
	float glide = smoothstep(0.1, 0.6, sin(TIME * 0.21 + c.z * 3.0));
	vec3 v = VERTEX;
	v.y += abs(v.x) * mix(flap * 0.45, 0.08, glide);
	vec3 fwd = vec3(-sin(a), 0.0, cos(a)) * sign(c.y);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	vec3 up = cross(fwd, right);
	vec3 offset = vec3(cos(a) * c.x, c.w + sin(TIME * 0.3 + c.z) * 8.0, sin(a) * c.x);
	VERTEX = right * v.x + up * v.y + fwd * v.z + offset;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	ALBEDO = mix(bird_color, haze_color, h);
}
