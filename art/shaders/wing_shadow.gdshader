shader_type spatial;
// A bird's shadow with nothing to be seen above it (MobFx.wing_shadow). Soft while the
// bird is high, sharp when it is almost there.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float dark = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.4;
	float x = abs(p.x);
	float beat = 0.05 * sin(TIME * 9.0) * x;
	float mid = -0.10 + 0.22 * x * x + beat;                     // wings swept back towards the tips
	float deep = 0.24 * sqrt(max(1.0 - x * x, 0.0)) * (1.0 - 0.25 * smoothstep(0.55, 0.95, x) * (0.5 + 0.5 * sin(x * 60.0)));
	float wing = abs(p.y - mid) - deep;
	float body = length(p / vec2(0.17, 0.46)) * 0.17 - 0.17;
	float tail = max(abs(p.x) - 0.10 - 0.22 * (p.y - 0.30), abs(p.y - 0.46) - 0.16);
	float d = min(wing, min(body, tail));
	float soft = mix(0.42, 0.05, dark);
	ALBEDO = vec3(0.012, 0.016, 0.035);
	ALPHA = (1.0 - smoothstep(-soft, soft * 0.6, d)) * dark * 0.72;
}
