shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// A huge flat cloud layer drifting between the cliff and the land below.

#include "res://scenes/vista/materials/plain/vista_common.gdshaderinc"

uniform float layer_coverage = 0.4;
uniform float layer_scale = 9000.0;
uniform float opacity = 0.95;
uniform vec3 lit_color : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 shade_color : source_color = vec3(0.62, 0.68, 0.82);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = vista_cloud_density(wp.xz, layer_coverage, layer_scale, TIME);
	vec3 s = normalize(sun_dir);
	float d_sun = vista_cloud_density(wp.xz + s.xz * layer_scale * 0.02, layer_coverage, layer_scale, TIME);
	float lit = clamp(0.6 + (d - d_sun) * 1.4 + 0.3 * (1.0 - d), 0.0, 1.0);
	vec3 col = mix(shade_color, lit_color, lit);
	vec3 to_frag = wp - CAMERA_POSITION_WORLD;
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	float grazing = smoothstep(0.04, 0.15, abs(normalize(to_frag).y));
	ALBEDO = mix(col, haze_color, h * 0.9);
	ALPHA = d * opacity * grazing * mix(1.0, 0.4, h);
}
