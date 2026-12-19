shader_type spatial;
// Eyes in the cracks of the Wall. One quad per pair, always facing the
// viewer (so they always look at you). Each instance blinks on its own and
// some fade in and out over long cycles, so you are never sure how many there
// are. INSTANCE_CUSTOM: r,g,b = colour, a = seed (0..1).
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform float energy = 8.0;
uniform float gap = 0.62;          // distance between the two eyes (quad units)
uniform float always_open = 0.0;   // 1 = no fading cycle (the giant eyes)

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	// Billboard keeping the instance scale.
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(scale.x, 0, 0, 0), vec4(0, scale.y, 0, 0), vec4(0, 0, scale.z, 0), vec4(0, 0, 0, 1));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	float seed = v_custom.a;
	vec2 uv = UV * 2.0 - 1.0;       // -1..1
	uv.x *= 1.6;
	// Which eye: mirror around the centre.
	float side = sign(uv.x);
	vec2 e = vec2(abs(uv.x) - gap, uv.y);
	// Slight upward slant at the outer corners: an unfriendly look.
	e.y -= e.x * 0.28;
	// Blink: closes for ~0.15 s every few seconds.
	float period = 3.0 + hash(seed * 91.0) * 6.0;
	float t = mod(TIME + seed * 37.0, period);
	float blink = smoothstep(0.0, 0.07, abs(t - 0.1));
	// Long cycle: some eyes are only there part of the time.
	float cyc = sin(TIME * (0.05 + hash(seed * 13.0) * 0.12) + seed * 40.0);
	float present = mix(smoothstep(-0.3, 0.2, cyc), 1.0, always_open);
	float open = 0.38 * blink * present;
	// Almond shape.
	float almond = (e.x * e.x) / 0.16 + (e.y * e.y) / max(open * open, 1e-4);
	float inside = 1.0 - smoothstep(0.75, 1.0, almond);
	// Vertical slit pupil, looking slightly toward the centre.
	float px = e.x + 0.06 * side;
	float pupil = 1.0 - smoothstep(0.02, 0.06, abs(px) - 0.04 * (1.0 - abs(e.y) / max(open, 1e-3)));
	vec3 col = v_custom.rgb;
	vec3 c = mix(col * energy, vec3(0.02, 0.0, 0.0), pupil * 0.92);
	// Hot core.
	c += col * energy * 0.6 * (1.0 - smoothstep(0.0, 0.6, almond));
	// Faint glow around the eyes.
	float halo = exp(-max(almond - 1.0, 0.0) * 0.5) * 0.25 * present * blink;
	ALBEDO = c;
	// Fully shut eyes vanish (no dark slit left behind).
	ALPHA = clamp(inside + halo * (1.0 - inside), 0.0, 1.0) * smoothstep(0.01, 0.06, open);
	if (ALPHA < 0.01) discard;
}
