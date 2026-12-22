shader_type spatial;
// Trodden sand: only makes what lies under it darker or lighter, so it is right
// by day and by night (tools/towns/tracks.py draws the picture).
render_mode blend_mul, unshaded, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D tracks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float depth = 1.0;

void vertex() {
	// A hand nearer to the eye than the sand it lies on.
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 to = eye - VERTEX;
	VERTEX += to * min(0.012, 0.6 / max(length(to), 0.001));
}

void fragment() {
	vec3 v = vec3(texture(tracks, UV).r * 1.25);
	ALBEDO = mix(vec3(1.0), pow(v, vec3(1.7, 2.2, 2.4)), depth);
}
