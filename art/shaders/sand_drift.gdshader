shader_type spatial;
// Sand blown up against walls and wrecks in the red desert (BeyondMats "dune_drift"). The very sand of the ground under it
// (rim_regions.gdshaderinc, the red part): same colours, same ripples, same deep red in the wind's shade, and toward its rim
// it takes the ground's own slope and thins out in tongues, so nobody can say where the dune ends and the drift begins.
// UV.x = metres above the land (far_kit.gd drift).
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/terrain_common.gdshaderinc"

uniform sampler2D land_height : filter_linear, repeat_disable;   // BeyondRim.height_map
uniform vec2 land_from = vec2(0.0);
uniform vec2 land_size = vec2(1.0);

varying vec3 v_w;
varying vec3 v_n;
varying vec3 v_ground;
varying float v_up;

float land(vec2 at) {
	return textureLod(land_height, (at - land_from + 4.0) / land_size, 0.0).r;
}

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_up = UV.x;
	v_ground = normalize(vec3(land(v_w.xz - vec2(4.0, 0.0)) - land(v_w.xz + vec2(4.0, 0.0)), 8.0, land(v_w.xz - vec2(0.0, 4.0)) - land(v_w.xz + vec2(0.0, 4.0))));
}

void fragment() {
	vec3 p = v_w;
	vec4 tongue = texture(noise_tex, p.xz / 23.0);
	vec4 grit = texture(noise_tex, p.xz / 2.7);
	// Its thin rim throws no shadow, or the land under the tongues turns black.
	if (v_up < (IN_SHADOW_PASS ? 1.3 : 0.22 * smoothstep(0.25, 0.75, tongue.r * 0.65 + grit.g * 0.35))) {
		discard;
	}
	vec3 gn = normalize(mix(normalize(v_ground), normalize(v_n), smoothstep(0.1, 1.0, v_up)));
	vec4 nb = texture(noise_tex, vec2(p.x * 0.94 + p.z * 0.34, p.z * 0.94 - p.x * 0.34) / 340.0);
	vec4 nm = texture(noise_tex, vec2(p.x * 0.42 - p.z * 0.91, p.x * 0.91 + p.z * 0.42) / 47.0 + p.y * 0.006);
	float close = 1.0 - smoothstep(35.0, 120.0, length(VERTEX));
	vec4 photo = texture(albedo_height, vec3(p.xz / 3.0, 8.0));
	float l = dot(photo.rgb, vec3(0.299, 0.587, 0.114));
	vec3 sand = mix(vec3(0.62, 0.25, 0.115), vec3(0.76, 0.385, 0.20), smoothstep(0.25, 0.75, nb.g * 0.6 + nm.r * 0.4)) * (0.55 + mix(l, 0.30, 0.7) * 1.05);
	vec2 way = vec2(0.86, 0.51);
	float ph = dot(p.xz, way) * 2.1 + nb.r * 46.0 + nm.r * 11.0;
	float comb = close * smoothstep(0.30, 0.55, nm.b * 0.5 + nb.b * 0.5);
	vec3 n = normalize(gn + vec3(way.x, 0.0, way.y) * cos(ph) * 0.20 * comb);
	vec3 bump = unpack_n(texture(normal_rough, vec3(p.xz / 3.0, 8.0)), 0.8);
	n = normalize(n + vec3(bump.x, 0.0, -bump.y) * close);
	sand *= 1.0 + sin(ph) * 0.07 * comb;
	float lee = smoothstep(0.16, 0.34, dot(gn.xz, vec2(0.80, 0.60)));
	float slid = texture(noise_tex, vec2(dot(p.xz, vec2(-0.60, 0.80)) / 9.0, p.y / 90.0)).g;
	sand = mix(sand, vec3(0.50, 0.170, 0.080) * mix(0.72, 1.12, smoothstep(0.3, 0.7, slid)), lee * 0.85);
	ALBEDO = sand;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
