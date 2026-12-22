shader_type spatial;
// The Wall: a pond frozen through (BeyondFeatures.pool, Frostpeaks). Dark ice
// with cracks and trapped bubbles at two depths that slide as you walk, wind-
// blown snow over most of it, thickest at the shore, where it
// runs out into the snowbanks.
render_mode cull_back, diffuse_burley, specular_schlick_ggx, depth_draw_always;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 v_w;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float cracks(vec2 p) {
	vec4 a = texture(noise_tex, p * 0.045);
	vec4 b = texture(noise_tex, p * 0.017 + 0.3);
	return max(1.0 - smoothstep(0.0, 0.010, abs(a.g - 0.5)), (1.0 - smoothstep(0.0, 0.006, abs(b.g - 0.5))) * 0.8);
}

void fragment() {
	vec3 look = normalize(v_w - CAMERA_POSITION_WORLD);
	vec2 in_dir = look.xz / max(-look.y, 0.25);
	float top = cracks(v_w.xz);
	float under = cracks(v_w.xz + in_dir * 0.25 + 3.0);
	vec4 n = texture(noise_tex, v_w.xz * 0.04);
	float bubble = smoothstep(0.66, 0.74, texture(noise_tex, (v_w.xz + in_dir * 0.4) * 0.35).b);
	vec3 ice = mix(vec3(0.045, 0.085, 0.115), vec3(0.16, 0.26, 0.31), n.g);
	ice = mix(ice, vec3(0.50, 0.62, 0.68), under * 0.35 + bubble * 0.3);
	ice = mix(ice, vec3(0.90, 0.96, 1.0), top * 0.6);
	float d = texture(depth_tex, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 bd = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
	#else
	vec4 bd = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	#endif
	float deep = max(v_w.y - (INV_VIEW_MATRIX * vec4(bd.xyz / bd.w, 1.0)).y, 0.0);
	float shore = 1.0 - smoothstep(0.05, 0.6, deep);
	// drifts lie in long tongues, their edges feathered
	float drift = texture(noise_tex, v_w.xz * vec2(0.075, 0.030)).r * 0.75 + texture(noise_tex, v_w.xz * 0.21).b * 0.25;
	float snow = smoothstep(0.56, 0.72, drift + shore * 0.45);
	ALPHA = smoothstep(0.0, 0.28, deep + (texture(noise_tex, v_w.xz * 0.5).b - 0.5) * 0.10);
	ALBEDO = mix(ice, vec3(0.80, 0.83, 0.88), snow);
	ROUGHNESS = mix(0.08 + top * 0.3, 0.9, snow);
	SPECULAR = 0.6;
}
