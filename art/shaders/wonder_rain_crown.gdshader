shader_type spatial;
// Splashes that never finished (scripts/wonders/kinds/standing_rain.gd).
render_mode cull_disabled, blend_mix, depth_draw_opaque, specular_schlick_ggx;

void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = mix(vec3(0.34, 0.40, 0.46), vec3(0.88, 0.93, 0.98), f);
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = mix(0.30, 0.85, f);
}
