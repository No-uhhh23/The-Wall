shader_type spatial;
// A camera-facing glow: the bright heart of a loot light (with slow star
// rays) and the motes that drift up from it (GPUParticles3D draw pass).
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.38, 1.0);
uniform float energy = 2.5;
uniform float rays = 0.0;     // 0 = soft dot, 1 = dot with four turning rays
uniform float core = 0.55;    // white-hot centre amount
uniform float bob = 0.0;      // metres the heart drifts up and down (0 for motes)

void vertex() {
	// Billboard that keeps the instance / particle scale.
	vec4 at = MODEL_MATRIX[3] + vec4(0.0, bob * sin(TIME * 1.6 + MODEL_MATRIX[3].x * 0.7), 0.0, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], at);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float glow = exp(-r * r * 7.0) * 0.9 + exp(-r * 3.2) * 0.35;
	float hot = exp(-r * r * 40.0) * core;
	float star = 0.0;
	if (rays > 0.0) {
		float ang = TIME * 0.35;
		mat2 rot = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
		vec2 s = rot * p;
		float a1 = exp(-abs(s.y) * 38.0) * exp(-abs(s.x) * 2.6);
		float a2 = exp(-abs(s.x) * 38.0) * exp(-abs(s.y) * 2.6);
		vec2 d = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * s;
		float a3 = (exp(-abs(d.y) * 60.0) * exp(-abs(d.x) * 5.0) + exp(-abs(d.x) * 60.0) * exp(-abs(d.y) * 5.0)) * 0.45;
		star = (a1 + a2 + a3) * rays * (0.8 + 0.2 * sin(TIME * 2.1));
	}
	float edge = 1.0 - smoothstep(0.75, 1.0, r);
	float a = (glow + star) * edge * fade * COLOR.a;
	vec3 col = tint.rgb * COLOR.rgb * a + vec3(1.0, 0.98, 0.92) * hot * fade * COLOR.a;
	ALBEDO = col * energy;
}
