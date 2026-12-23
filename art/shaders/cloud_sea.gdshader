shader_type spatial;
// The cloud the world's mountain stands in (BeyondRimLand). A broad sheet with
// slow billows; it thins where rock comes near its top, so spurs wade into it.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 white : source_color = vec3(0.90, 0.92, 0.95);
uniform vec3 hollow : source_color = vec3(0.46, 0.54, 0.68);
uniform float soft = 60.0;           // metres over which rock fades into it

varying vec3 v_p;

float billow(vec2 p) {
	float a = textureLod(noise_tex, p / 2900.0 + TIME * 0.00022, 0.0).r;
	float b = textureLod(noise_tex, p.yx / 1130.0 - TIME * 0.0004, 0.0).g;
	float c = textureLod(noise_tex, p / 470.0 + TIME * 0.0007, 1.0).r;
	return a * 0.52 + b * 0.32 + c * 0.16;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (billow(w.xz) - 0.5) * 230.0;
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_p.xz;
	float t = TIME * 0.0011;
	float far = length(VERTEX);
	vec2 bend = (texture(noise_tex, p / 610.0 + t * 0.4).rg - 0.5) * 0.35;
	float n = texture(noise_tex, p / 820.0 + bend + t).r * 0.55 + texture(noise_tex, p / 310.0 + bend * 1.7 - t).g * 0.30
			+ texture(noise_tex, p / 118.0 + bend * 3.0 + t * 2.0).r * 0.15;
	float big = billow(p);
	float e = 26.0;
	vec3 up = normalize(vec3(billow(p - vec2(e, 0.0)) - billow(p + vec2(e, 0.0)), 0.075, billow(p - vec2(0.0, e)) - billow(p + vec2(0.0, e))));
	up = normalize(up + vec3(bend.x, 0.0, bend.y) * 1.2);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ALBEDO = mix(hollow, white, smoothstep(0.38, 0.60, n * 0.45 + big * 0.55));
	ROUGHNESS = 1.0;
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float behind = -v.z / v.w + VERTEX.z;
	ALPHA = clamp(behind / soft - 0.25 + (n - 0.5) * 1.5, 0.0, 1.0);
}
