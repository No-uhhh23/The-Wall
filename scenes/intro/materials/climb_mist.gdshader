shader_type spatial;
// Soft drifting cloud: camera-facing quads, soft noisy edges, fading where
// they touch rock and as you get close.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.97, 0.93, 1.0);
uniform float density = 0.75;
uniform float drift = 0.012;
uniform float near_fade = 18.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

varying float v_seed;
varying vec3 v_wp;

void vertex() {
	// Billboard around the quad's centre, keeping its size.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	v_seed = fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].y * 0.071);
	v_wp = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv * vec2(1.0, 1.6));
	float n = sn_fbm(UV * 3.0 + vec2(TIME * drift * 10.0 + v_seed * 40.0, v_seed * 13.0));
	float shape = smoothstep(1.0, 0.25, r + (n - 0.5) * 0.9);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -vp.z / vp.w;
	float soft = clamp((scene_z - (-VERTEX.z)) / 12.0, 0.0, 1.0);
	float near = smoothstep(near_fade * 0.4, near_fade, -VERTEX.z);
	ALBEDO = tint.rgb * (0.92 + n * 0.12);
	ALPHA = shape * density * soft * near;
}
