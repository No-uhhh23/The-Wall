shader_type spatial;
// The Company (scripts/wonders/kinds/company.gd): still water over salt, and the sky in it.
// The people in it are wonder_mirrored.gdshader.
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float radius = 9.0;
uniform float dark = 0.0;
varying vec3 v_l;

void vertex() { v_l = VERTEX; }

void fragment() {
	float d = length(v_l.xz);
	float edge = radius * (0.90 + 0.10 * sn_fbm(v_l.xz * 0.22 + 3.0) * 2.0 - 0.05);
	float wet = smoothstep(edge, edge - 1.4, d + sn_noise(v_l.xz * 2.4) * 0.7);
	if (wet < 0.01) discard;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 view = normalize(v_l - eye);
	vec2 slope = (vec2(sn_noise(v_l.xz * 1.1 + TIME * 0.03), sn_noise(v_l.zx * 1.1 - TIME * 0.03 + 9.0)) - 0.5) * 0.006;
	vec3 r = reflect(view, normalize(vec3(slope.x, 1.0, slope.y)));
	float up = clamp(r.y, 0.0, 1.0);
	vec3 sky = mix(vec3(0.70, 0.76, 0.82), vec3(0.24, 0.42, 0.68), pow(up, 0.55));
	float cloud = smoothstep(0.52, 0.78, sn_fbm(r.xz / (r.y + 0.12) * 0.75 + TIME * 0.004));
	sky = mix(sky, vec3(0.87, 0.88, 0.90), cloud * 0.75 * smoothstep(0.02, 0.25, up));
	vec3 nightly = mix(vec3(0.035, 0.05, 0.09), vec3(0.008, 0.012, 0.03), up);
	vec2 cell = floor(r.xz / (r.y + 0.3) * 46.0);
	nightly += step(0.985, sn_hash(cell)) * exp(-pow(length(fract(r.xz / (r.y + 0.3) * 46.0) - 0.5) * 5.0, 2.0)) * vec3(0.8, 0.85, 1.0);
	vec3 c = mix(sky, nightly, dark);
	float fresnel = mix(0.55, 1.0, pow(1.0 - clamp(-view.y, 0.0, 1.0), 2.0));
	ALBEDO = c;
	ALPHA = wet * max(fresnel, 0.86);
}
