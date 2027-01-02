shader_type spatial;
// Mist lying over Stillreed's water: a few thin sheets that drift past each
// other, gone where they would meet the eye or anything solid.
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.70, 0.76, 0.70);
uniform float level = 0.5;
uniform float reach = 58.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 v_at;

// In whole numbers: with fract() and sin() of large ones a graphics card may round the same corner differently for the
// two cells that share it, and the water fell apart into square tiles.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) >> 8u) / 16777216.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_at = VERTEX;
}

void fragment() {
	vec2 way = vec2(cos(v_at.y * 5.0), sin(v_at.y * 5.0)) * TIME * 0.22;
	vec2 p = v_at.xz * 0.085 + v_at.y * 13.0 + way * 0.085;
	float n = noise(p) * 0.55 + noise(p * 2.3 + 3.1) * 0.30 + noise(p * 5.1 - way * 0.2) * 0.15;
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	float gap = VERTEX.z - w.z / w.w;
	float graze = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = tint;
	ALPHA = smoothstep(0.38, 0.78, n) * level * smoothstep(0.0, 1.6, gap) * smoothstep(1.0, 6.0, -VERTEX.z)
			* smoothstep(0.0, 0.05, graze) * (1.0 - smoothstep(reach * 0.6, reach, length(v_at.xz)));
}
