shader_type spatial;
// A rolling sheet of fine dust in a sandstorm: a big soft card, torn by moving
// noise, long across the view when the wind blows across it and round when it
// blows at you. Fades out near the camera and where it meets the ground.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform vec2 size = vec2(6.0, 3.0);
uniform vec3 light = vec3(1.0);
uniform float opacity = 0.2;
uniform float near_from = 5.0;
uniform float near_to = 11.0;
uniform float gust_amount = 0.0;
uniform vec2 wind = vec2(1.0, 0.0);
uniform float gust_travel = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying float v_alpha;
varying vec2 v_seed;
varying float v_age;
varying float v_stretch;

void vertex() {
	vec3 centre = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 w3 = mat3(VIEW_MATRIX) * vec3(wind.x, 0.0, wind.y);
	float dist = length(centre);
	vec3 to_eye = -centre / max(dist, 0.001);
	vec3 up = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0) + vec3(0.0001));
	vec3 side = normalize(cross(up, to_eye));
	float across = dot(w3, side);
	v_stretch = mix(1.0, 2.6, abs(across));
	v_seed = vec2(INSTANCE_CUSTOM.z, fract(INSTANCE_CUSTOM.z * 7.31));
	v_age = INSTANCE_CUSTOM.y * (across < 0.0 ? -1.0 : 1.0);
	float life = smoothstep(0.0, 0.25, INSTANCE_CUSTOM.y) * (1.0 - smoothstep(0.7, 1.0, INSTANCE_CUSTOM.y));
	vec2 p = MODEL_MATRIX[3].xz;
	float g = textureLod(noise_tex, vec2(dot(p, wind) - gust_travel, dot(p, vec2(-wind.y, wind.x))) / vec2(110.0, 160.0), 0.0).r;
	v_alpha = opacity * COLOR.a * life * smoothstep(near_from, near_to, dist) * mix(1.0, smoothstep(0.3, 0.7, g) * 1.5, gust_amount);
	if (v_alpha < 0.004 || s < 0.001) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		VERTEX = centre + side * VERTEX.x * size.x * s * v_stretch + up * VERTEX.y * size.y * s * (0.7 + 0.6 * v_seed.y);
	}
	NORMAL = to_eye;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float mask = smoothstep(1.0, 0.0, length(p));
	vec2 q = vec2(UV.x * v_stretch, UV.y) * 0.32 + v_seed;
	float n = texture(noise_tex, q - vec2(v_age * 0.35, 0.0)).r;
	float fine = texture(noise_tex, q * vec2(1.6, 3.4) + vec2(-v_age * 0.9, n * 0.25)).r;
	float body = smoothstep(0.32, 0.78, n * 0.6 + fine * 0.4 + mask * 0.18);
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	float gap = VERTEX.z - v.z / v.w;
	ALBEDO = light * COLOR.rgb * (0.9 + 0.2 * fine);
	ALPHA = clamp(v_alpha * mask * body * smoothstep(0.0, 2.5, gap), 0.0, 1.0);
}
