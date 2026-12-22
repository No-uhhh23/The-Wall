shader_type spatial;
// One spreading ring on still water (scripts/wonders/kinds/empty_boots.gd). t runs 0..1.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_schlick_ggx;
uniform float t = 0.0;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float at = mix(0.05, 0.92, pow(t, 0.6));
	float wave = 0.0;
	for (int i = 0; i < 3; i++) {
		float r = at - float(i) * 0.085;
		wave += exp(-pow((d - r) / 0.022, 2.0)) * step(0.0, r) * (1.0 - float(i) * 0.3);
	}
	ALBEDO = vec3(0.62, 0.70, 0.76);
	ROUGHNESS = 0.08;
	ALPHA = clamp(wave * 0.55 * pow(1.0 - t, 1.4), 0.0, 1.0);
}
