shader_type spatial;
// Drawn over the landing (sign_terrace.gdshader, its next pass): in the rain between the flags stands what is above it.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/gate_mirror.gdshaderinc"
#include "res://art/shaders/include/sign_flags.gdshaderinc"
varying vec3 at;
varying vec3 here;

void vertex() {
	at = VERTEX;
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(at.x, -at.z);
	ALPHA = 0.0;
	float level = step(0.6, dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	float wet = level > 0.0 ? smoothstep(0.545, 0.640, rain(p, height(p), flags(p).y)) : 0.0;
	if (wet > 0.0) {
		vec3 view = normalize(here - CAMERA_POSITION_WORLD);
		vec2 wave = vec2(sn_noise(p * 1.7 + TIME * 0.25) - 0.5, sn_noise(p * 1.7 + 30.0 - TIME * 0.22) - 0.5) * 0.050 + vec2(sn_noise(p * 7.0 + TIME * 0.5) - 0.5, sn_noise(p * 7.0 + 9.0 - TIME * 0.4) - 0.5) * 0.030;
		vec3 back = reflect(view, normalize(vec3(wave.x, 1.0, wave.y)));
		back.y = max(back.y, 0.01);
		ALBEDO = min(in_the_mirror(here, back, CAMERA_POSITION_WORLD, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX), vec3(0.55));      // (the sunlit gate is no lamp in it)
		ALPHA = wet * glance_of(back);
	}
}
