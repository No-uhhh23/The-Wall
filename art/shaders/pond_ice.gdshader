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

vec2 cell_point(vec2 c) {
	return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
}

// Ice splits in long straight runs that meet at corners: the borders between
// scattered points. Some open wide, most stay hairlines, many heal over.
float net(vec2 p, float wide) {
	p += (texture(noise_tex, p * 0.11).rg - 0.5) * 0.35;
	vec2 c = floor(p);
	float a = 9.0;
	float b = 9.0;
	vec2 ca, cb;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 q = c + vec2(float(i), float(j));
			float d = length(q + cell_point(q) - p);
			if (d < a) { b = a; cb = ca; a = d; ca = q; }
			else if (d < b) { b = d; cb = q; }
		}
	}
	float own = fract(sin(dot(ca + cb, vec2(41.3, 17.9))) * 9173.1);
	float w = wide * own * own + fwidth(p.x) * 0.5;
	return (1.0 - smoothstep(0.0, w, b - a)) * step(0.45, own);
}

float cracks(vec2 p) {
	return max(net(p * 0.16, 0.05), net(p * 0.55 + 7.0, 0.035) * 0.45);
}

void fragment() {
	vec3 look = normalize(v_w - CAMERA_POSITION_WORLD);
	vec2 in_dir = look.xz / max(-look.y, 0.25);
	float top = cracks(v_w.xz);
	float under = cracks(v_w.xz + in_dir * 0.25 + 3.0);
	vec4 n = texture(noise_tex, v_w.xz * 0.04);
	float bubble = smoothstep(0.66, 0.74, texture(noise_tex, (v_w.xz + in_dir * 0.4) * 0.35).b);
	vec3 ice = mix(vec3(0.055, 0.075, 0.09), vec3(0.19, 0.25, 0.28), n.g);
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
	ROUGHNESS = mix(0.22 + top * 0.3, 0.9, snow);
	SPECULAR = 0.35;
}
