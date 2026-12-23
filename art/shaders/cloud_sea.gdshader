shader_type spatial;
// The cloud the world's mountain stands in (BeyondRimLand): heaped domes with
// dark creases between them, slowly drifting. It thins where rock comes near its top.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 white : source_color = vec3(0.95, 0.95, 0.96);
uniform vec3 hollow : source_color = vec3(0.40, 0.48, 0.63);
uniform float soft = 70.0;           // metres over which rock fades into it

varying vec3 v_p;
varying vec3 v_up;
varying float v_h;

vec2 hash2(vec2 c) {
	return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
}

// Round heads of uneven size: 1 on top of one, 0 deep between them.
float heads(vec2 p) {
	vec2 cell = floor(p);
	float best = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 r = hash2(c);
			vec2 d = c + 0.2 + 0.6 * r - p;
			float size = 0.55 + 0.55 * fract(r.x * 7.3 + r.y * 3.1);
			best = max(best, size * sqrt(max(1.0 - dot(d, d) / (size * size), 0.0)));
		}
	}
	return best;
}

float heap(vec2 w) {
	float far = length(w + vec2(0.0, 2048.0));
	float t = TIME * 1.6;
	vec2 bend = (textureLod(noise_tex, w / 1700.0, 1.0).rg - 0.5) * 260.0;
	w += bend;
	float wide = textureLod(noise_tex, w / 5200.0, 1.0).g;
	return (wide - 0.5) * 190.0
			+ heads((w + vec2(t, 0.0)) / 620.0) * 135.0 * (1.0 - smoothstep(8500.0, 11000.0, far))
			+ heads((w + vec2(t * 1.5, t * 0.4)) / 235.0) * 58.0 * (1.0 - smoothstep(6400.0, 7600.0, far));
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = heap(w.xz);
	const float STEP = 34.0;
	v_up = normalize(vec3(h - heap(w.xz + vec2(STEP, 0.0)), STEP, h - heap(w.xz + vec2(0.0, STEP))));
	v_h = h;
	VERTEX.y += h - 110.0;
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_p.xz;
	float t = TIME * 0.0011;
	vec2 bend = (texture(noise_tex, p / 330.0 + t).rg - 0.5);
	float n = texture(noise_tex, p / 260.0 + bend * 0.25 + t).r * 0.6 + texture(noise_tex, p / 90.0 + bend * 0.4 - t).g * 0.4;
	vec3 up = normalize(v_up + vec3(bend.x, 0.0, bend.y) * 0.9 + vec3(n - 0.5, 0.0, 0.5 - n) * 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float high = smoothstep(-30.0, 190.0, v_h + (n - 0.5) * 80.0);
	ALBEDO = mix(hollow, white, high * smoothstep(0.1, 0.75, up.y));
	ROUGHNESS = 1.0;
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float behind = -v.z / v.w + VERTEX.z;
	ALPHA = clamp(behind / soft - 0.25 + (n - 0.5) * 2.4, 0.0, 1.0);
}
