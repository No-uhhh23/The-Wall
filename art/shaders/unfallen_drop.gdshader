shader_type spatial;
// A drop the wave threw ahead of itself, hanging where it was: clear, bright at
// the rim, the thing it caught seen through it.
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 rim_color : source_color = vec3(0.62, 0.95, 0.90);
uniform vec3 old_day : source_color = vec3(1.0, 0.78, 0.45);
uniform float gone = 0.0;
varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
	float t = TIME * 0.7;
	VERTEX += NORMAL * (sin(VERTEX.y * 4.0 + t) + sin(VERTEX.x * 5.0 - t * 1.3)) * 0.018;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float f = 1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float ripple = texture(noise_tex, v_obj.xy * 0.35 + TIME * 0.01).r;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float sky = smoothstep(0.55, 0.95, dot(n, normalize(up + vec3(-0.5, 0.0, 0.6))));
	float low = smoothstep(0.1, 0.9, -dot(n, up)) * 0.5;
	ALBEDO = mix(rim_color * (0.35 + 0.8 * f), old_day, low) + sky * 0.9;
	ALPHA = clamp(0.10 + pow(f, 2.4) * 0.75 + sky * 0.55 + (ripple - 0.5) * 0.12 + low * 0.12, 0.0, 0.92) * (1.0 - gone);
}
