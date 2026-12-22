shader_type spatial;
// The Wall: a bog pool (BeyondFeatures.pool, Mirefen). Tea-brown at the edge,
// black a hand's depth in, with duckweed and scum rafting against the shore.
// The ground cuts the sheet, so the shore is wherever the hollow says.
render_mode cull_back, diffuse_burley, specular_schlick_ggx, depth_draw_always;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 v_w;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 b = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
	#else
	vec4 b = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	#endif
	vec3 bed = (INV_VIEW_MATRIX * vec4(b.xyz / b.w, 1.0)).xyz;
	float deep = max(v_w.y - bed.y, 0.0);
	float t = TIME * 0.006;
	vec4 slow = texture(noise_tex, v_w.xz / 9.0 + t);
	vec4 fine = texture(noise_tex, v_w.xz / 1.3);
	vec4 big = texture(noise_tex, v_w.xz / 31.0 + t * 0.2);
	vec3 water = mix(vec3(0.085, 0.060, 0.026), vec3(0.010, 0.013, 0.009), smoothstep(0.0, 0.55, deep));
	// duckweed: a skin of tiny leaves, thick by the shore, torn into rafts
	float raft = big.r * 0.6 + slow.g * 0.4 + 0.22 * (1.0 - smoothstep(0.05, 0.7, deep));
	float weed = smoothstep(0.60, 0.66, raft + (fine.b - 0.5) * 0.16);
	vec4 dots = texture(noise_tex, v_w.xz / 0.42);
	vec3 leaf = mix(vec3(0.075, 0.115, 0.022), vec3(0.20, 0.25, 0.06), smoothstep(0.3, 0.75, dots.b));
	leaf = mix(leaf, vec3(0.16, 0.12, 0.05), smoothstep(0.55, 0.8, slow.b) * 0.6);
	ALBEDO = mix(water, leaf, weed);
	ALPHA = clamp(smoothstep(0.0, 0.10, deep) * mix(mix(0.62, 0.985, smoothstep(0.0, 0.45, deep)), 1.0, weed), 0.0, 1.0);
	ROUGHNESS = mix(0.10, 0.85, weed);
	SPECULAR = mix(0.22, 0.3, weed);
	vec2 r = (texture(noise_tex, v_w.xz / 3.0 + t * 3.0).rg - 0.5) * 0.10;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(r.x, 1.0, r.y) + vec3(dots.r - 0.5, 0.0, dots.g - 0.5) * 0.5 * weed), 0.0)).xyz);
}
