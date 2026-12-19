shader_type spatial;
// The soft pool of light on the ground under a loot light: an inner glow,
// a thin ring and a slow circle of rune dashes. Flat quad (PlaneMesh).
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.38, 1.0);
uniform float energy = 1.4;
uniform float runes = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	// The ring opens outward as it fades in.
	float rr = mix(0.25, 0.78, smoothstep(0.0, 1.0, fade));
	float pool = exp(-r * r * 5.0) * 0.55;
	float ring = exp(-pow((r - rr) * 26.0, 2.0)) * 0.8;
	float dashes = 0.0;
	if (runes > 0.0) {
		float seg = fract((ang / 6.28318) * 18.0 + TIME * 0.05);
		float on = smoothstep(0.1, 0.2, seg) * (1.0 - smoothstep(0.55, 0.65, seg));
		dashes = on * exp(-pow((r - rr - 0.11) * 40.0, 2.0)) * 0.7 * runes;
	}
	float breathe = 0.85 + 0.15 * sin(TIME * 1.7);
	float a = (pool + ring + dashes) * breathe * (1.0 - smoothstep(0.92, 1.0, r)) * fade;
	ALBEDO = tint.rgb * a * energy;
}
