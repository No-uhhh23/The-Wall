shader_type spatial;
// People who are only in the water (scripts/wonders/kinds/company.gd). They hang upside
// down under the pool, and are seen only where the pool is; the depth written is the
// water's own, so the land over them does not hide them and whatever stands in front does.
// Drawn with the see-through things, before the pool: a depth pre-pass would leave holes.
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float water = 0.0;                 // world height of the water
uniform vec3 pool = vec3(0.0);             // world x, z of its middle, and how far it reaches
uniform float dark = 0.0;
uniform vec3 cloth = vec3(0.05, 0.05, 0.06);
varying vec3 v_w;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float k = (eye.y - water) / max(eye.y - v_w.y, 0.001);
	vec3 at = eye + (v_w - eye) * k;                                       // where the water is crossed
	if (v_w.y > water - 0.15 || k <= 0.0 || length(at.xz - pool.xy) > pool.z * 0.93 + sn_noise(at.xz * 2.4) * 0.5 - 0.5) discard;
	float deep = length(v_w - eye);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + (eye - at) * (0.012 - 0.0001 * min(deep, 100.0)), 1.0);
	DEPTH = CURRENT_RENDERER == RENDERER_COMPATIBILITY ? clip.z / clip.w * 0.5 + 0.5 : clip.z / clip.w;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float day = 0.30 + 0.55 * clamp(-n.y, 0.0, 1.0) + 0.25 * clamp(dot(n, normalize(vec3(0.5, -0.4, 0.3))), 0.0, 1.0);      // lit from their own sky
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * step(0.02, dot(NORMAL, VIEW));
	float weave = 0.80 + 0.35 * sn_fbm(vec2(v_w.y * 2.0, (v_w.x + v_w.z) * 9.0));
	vec3 c = mix(cloth * 2.1, cloth * 1.4 + vec3(0.15, 0.21, 0.33), dark) * day * weave + rim * mix(vec3(0.16, 0.20, 0.25), vec3(0.20, 0.27, 0.42), dark);
	float down = (water - v_w.y) / 1.9;                                    // their feet are nearest us
	ALPHA = 1.0;
	ALBEDO = mix(c, mix(vec3(0.40, 0.52, 0.64), vec3(0.015, 0.022, 0.045), dark), 0.10 + 0.16 * clamp(down, 0.0, 1.0));
}
