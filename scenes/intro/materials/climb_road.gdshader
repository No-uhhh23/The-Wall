shader_type spatial;
// The trodden top of the climb's ledges: packed earth over rock, gravel that
// gathers in patches, the odd bedded stone, a paler worn line where feet go.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/terrain_common.gdshaderinc"
uniform vec4 earth : source_color = vec4(0.46, 0.37, 0.28, 1.0);
uniform vec4 earth_dark : source_color = vec4(0.31, 0.25, 0.20, 1.0);
uniform vec4 stone : source_color = vec4(0.63, 0.52, 0.41, 1.0);

#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_wp;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float nz(vec2 uv) {
	return texture(noise_tex, uv).g;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 p = v_wp.xz;
	float big = nz(p / 23.0);
	float mid = nz(p / 5.1 + 0.3);
	float fine = nz(p / 0.9);
	vec3 c = mix(earth_dark.rgb, earth.rgb, smoothstep(0.1, 0.75, big * 0.5 + mid * 0.3 + fine * 0.2));
	// Packed earth and grit from a photograph; rock comes through where boots have worn it away.
	vec3 mean = vec3(0.299, 0.587, 0.114);
	vec2 uv = p / 1.9 + (vec2(big, textureLod(noise_tex, p / 5.1 + 0.3, 5.0).g) - 0.5) * 0.35;
	vec4 dirt = texture(albedo_height, vec3(uv, float(L_DIRT)));
	vec4 dn = texture(normal_rough, vec3(uv, float(L_DIRT)));
	vec2 ruv = p.yx / 2.7 + 0.3;
	vec4 bare = texture(albedo_height, vec3(ruv, float(L_STRATA)));
	vec4 bn = texture(normal_rough, vec3(ruv, float(L_STRATA)));
	float worn = smoothstep(0.50, 0.68, big * 0.42 + mid * 0.38 + fine * 0.20 + (bare.a - dirt.a) * 0.34);
	float dl = dot(dirt.rgb, mean) / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(L_DIRT)), 9.0).rgb, mean), 0.03);
	float bl = dot(bare.rgb, mean) / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(L_STRATA)), 9.0).rgb, mean), 0.03);
	c *= clamp(dl, 0.35, 1.7) * (0.88 + 0.24 * fine);
	c = mix(c, stone.rgb * 0.64 * clamp(bl, 0.4, 1.5), worn * 0.8);
	// damp hollows
	c *= 1.0 - 0.18 * smoothstep(0.62, 0.40, big * 0.3 + mid * 0.7) * smoothstep(0.6, 0.3, dirt.a);
	vec3 t = mix(unpack_n(dn, 1.3), unpack_n(bn, 1.5), worn);
	vec3 wn = normalize(vec3(t.x, t.z, -t.y));
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz), 0.85 * (1.0 - smoothstep(40.0, 90.0, length(VERTEX)))));
	v_paint = mid;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
