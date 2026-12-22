shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Trees of the forests below, drawn only while someone looks through a lens.
// Mesh COLOR: r = shade in the crown, g = 1 leaf / 0 bark. INSTANCE_CUSTOM = tint.

#include "res://scenes/vista/materials/vista_common.gdshaderinc"
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

uniform vec2 reach = vec2(8500.0, 10000.0);

varying vec3 wp;
varying flat vec3 tint;
varying vec2 kind;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	kind = COLOR.rg;
	tint = INSTANCE_CUSTOM.rgb;
	float far = 1.0 - smoothstep(reach.x, reach.y, distance(foot, CAMERA_POSITION_WORLD));
	VERTEX *= vec3(1.0, far, 1.0) * step(0.02, far);
	VERTEX.x += sin(TIME * 0.9 + foot.x * 0.011 + foot.z * 0.017) * 0.012 * VERTEX.y;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 leaf = pow(tint, vec3(2.2)) * 2.3;
	float n = texture(cloud_noise, vec2(wp.x + wp.z * 0.6, wp.y * 1.3 + wp.z * 0.8) / 31.0).r;
	vec3 c = mix(vec3(0.05, 0.035, 0.022), leaf * (0.7 + 0.8 * n), step(0.5, kind.y)) * mix(0.35, 1.25, kind.x);
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	v_paint = n;
	ALBEDO = c * vista_cloud_shadow(wp, TIME) * (1.0 - h);
	EMISSION = haze_color * h;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
