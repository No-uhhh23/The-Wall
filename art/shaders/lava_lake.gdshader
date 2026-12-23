shader_type spatial;
// The crater lake of the Cinder Horn: dark crust adrift on molten rock.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.72, 0.22);
uniform vec3 warm : source_color = vec3(0.95, 0.22, 0.03);
uniform vec3 crust : source_color = vec3(0.09, 0.05, 0.05);

varying vec3 v_p;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_p.xz;
	float t = TIME * 0.006;
	vec2 bend = (texture(noise_tex, p / 130.0 + t * 0.6).rg - 0.5) * 0.5;
	float n = texture(noise_tex, p / 95.0 + bend + t).r * 0.6 + texture(noise_tex, p / 37.0 + bend * 1.6 - t).g * 0.4;
	float seam = 1.0 - smoothstep(0.0, 0.055, abs(n - 0.5));
	float pool = smoothstep(0.60, 0.70, n);
	float heat = clamp(seam * 0.85 + pool, 0.0, 1.0) * (0.85 + 0.15 * sin(TIME * 0.7 + n * 20.0));
	ALBEDO = mix(crust, mix(warm, hot, smoothstep(0.45, 1.0, heat)) * 1.9, smoothstep(0.05, 0.5, heat));
}
