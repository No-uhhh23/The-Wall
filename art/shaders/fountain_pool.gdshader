shader_type spatial;
// The water standing in Lily's fountain: the basin and the two open lilies.
// Rings run out from where the streams come down (drops), break on each other and
// froth; the carved stone and the mosaic under it are seen bent through it, and
// what stands round it is mirrored (a short walk through the depth picture).
render_mode blend_mix, cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, shadows_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/garden_water.gdshaderinc"
#include "res://art/shaders/include/water_touch.gdshaderinc"

global uniform vec4 plant_wind;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

const int DROPS = 16;
uniform int drop_count = 0;
uniform vec4 drops[DROPS];          // x, z in the model's space, strength, how wide it churns
uniform vec3 tint : source_color = vec3(0.10, 0.42, 0.44);
uniform vec3 absorb = vec3(1.9, 0.42, 0.34);     // per metre
uniform float ripple = 1.0;         // how lively
uniform float mirror = 1.0;
uniform vec3 glow_color : source_color = vec3(0.30, 0.86, 0.92);
uniform float glow = 0.0;           // the lamps under it, at night

varying vec2 v_at;
varying vec3 v_world;

void vertex() {
	v_at = VERTEX.xz;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float scene_z(vec2 uv, mat4 inv) {
	float raw = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 q = inv * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return q.z / q.w;
}

void fragment() {
	float t = plant_wind.w;
	vec2 p = v_at;
	float dist = length(VERTEX);
	// rings from every stream, none of them quite round
	vec2 slope = vec2(0.0);
	float froth = 0.0;
	vec2 warp = garden_noise_d(p * 2.3 + vec2(t * 0.21, -t * 0.17)).yz;
	for (int i = 0; i < min(drop_count, DROPS); i++) {
		vec2 d = p - drops[i].xy;
		float r = length(d) + 1e-4;
		float q = r / drops[i].w;
		float ph = r * 44.0 - t * 12.5 + float(i) * 1.73 + warp.x * 0.9;
		float amp = drops[i].z * exp(-r * 2.3) * smoothstep(0.0, 0.9, q);
		slope += d / r * (cos(ph) + 0.45 * cos(ph * 0.53 + t * 2.1 + 2.0)) * amp * 0.17;
		froth += drops[i].z * exp(-q * q * 1.1);
	}
	vec3 n1 = garden_noise_d(p * 3.1 + vec2(t * 0.34, t * 0.21));
	vec3 n2 = garden_noise_d(p * 7.7 - vec2(t * 0.52, -t * 0.43) + 9.0);
	vec3 n3 = garden_noise_d(p * 17.0 + vec2(-t * 0.9, t * 0.7) + 31.0);
	slope += (n1.yz * 0.045 + n2.yz * 0.030 + n3.yz * 0.012 * (1.0 + froth * 3.0)) * ripple;
	vec3 touched = touch_at(v_world.xz, dist);
	slope += touched.xy;
	slope *= mix(1.0, 0.45, smoothstep(5.0, 30.0, dist));
	vec3 wn = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(wn, 0.0)).xyz);

	// how deep, straight and then along the bent ray
	float bed = scene_z(SCREEN_UV, INV_PROJECTION_MATRIX);
	float deep = max(VERTEX.z - bed, 0.0);
	vec2 off = (normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(-slope.x + n3.y * 0.012, 1.0, -slope.y + n3.z * 0.012, 0.0)).xyz).xy - (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xy) * 0.105 * clamp(deep * 2.2, 0.0, 1.0) / max(-VERTEX.z * 0.35, 1.0);
	vec2 uv = SCREEN_UV + off;
	float bed2 = scene_z(uv, INV_PROJECTION_MATRIX);
	if (bed2 > VERTEX.z) {
		uv = SCREEN_UV;
	} else {
		deep = max(VERTEX.z - bed2, 0.0);
	}
	vec3 below = textureLod(screen_tex, uv, 0.0).rgb;
	vec3 through = exp(-absorb * deep);

	// what stands round it, mirrored
	vec3 view = normalize(VERTEX);
	vec3 flat_n = normalize(mix((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, NORMAL, 0.55));
	vec3 ray = reflect(view, flat_n);
	float hit = 0.0;
	vec3 seen = vec3(0.0);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	if (mirror > 0.0 && dist < 26.0) {
		vec3 at = VERTEX;
		float stride = 0.10 + 0.012 * dist;
		float last = 0.0;
		at += ray * stride * (0.4 + 0.6 * sn_hash(FRAGCOORD.xy));
		for (int i = 0; i < 18; i++) {
			vec4 c = PROJECTION_MATRIX * vec4(at, 1.0);
			vec2 s = c.xy / c.w * 0.5 + 0.5;
			if (c.w <= 0.0 || s.x < 0.0 || s.x > 1.0 || s.y < 0.0 || s.y > 1.0) {
				break;
			}
			float z = scene_z(s, INV_PROJECTION_MATRIX);
			float gap = z - at.z;
			if (gap > 0.0 && gap < stride * 2.2 + 0.12) {
				// (halfway back a few times, to the very edge)
				vec3 a = at - ray * stride;
				vec3 b = at;
				for (int k = 0; k < 4; k++) {
					vec3 m = (a + b) * 0.5;
					vec4 mc = PROJECTION_MATRIX * vec4(m, 1.0);
					s = mc.xy / mc.w * 0.5 + 0.5;
					if (scene_z(s, INV_PROJECTION_MATRIX) > m.z) {
						b = m;
					} else {
						a = m;
					}
				}
				vec2 e = smoothstep(vec2(0.0), vec2(0.08), s) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - s);
				hit = e.x * e.y;
				seen = textureLod(screen_tex, s, 0.0).rgb;
				break;
			}
			at += ray * stride;
			stride *= 1.22;
		}
	}
	hit *= mirror;

	// froth where the streams come down: fine bubbles, bursting and drifting out
	vec2 fp = p * 26.0 + slope * 6.0;
	float bubbles = sn_noise(fp + vec2(t * 1.9, -t * 1.3)) * 0.55 + sn_noise(fp * 2.3 - vec2(t * 2.6, t * 1.1)) * 0.45;
	float foam = smoothstep(0.62, 1.02, froth * 0.75 + bubbles * 0.62);
	foam = max(foam, touched.z * smoothstep(0.4, 0.7, bubbles));
	foam = max(foam, smoothstep(0.86, 0.97, froth * 0.35 + bubbles * 0.75) * 0.6);

	float crest = clamp(slope.x * 0.7 + slope.y * 0.5 + 0.35, 0.0, 1.0);
	vec3 lit_body = tint * (0.10 + 0.22 * crest);
	ALBEDO = mix(lit_body * (1.0 - through.g), vec3(0.93, 0.97, 0.98), foam);
	EMISSION = (below * through * (1.0 - fres) + seen * fres * hit
			+ glow_color * glow * (0.05 + 0.16 * crest * crest + froth * 0.10) * (1.0 - through.r * 0.5)) * (1.0 - foam);
	ROUGHNESS = mix(0.035, 0.7, foam);
	SPECULAR = 0.5 * (1.0 - hit) * (1.0 - foam * 0.7);
	METALLIC = 0.0;
	ALPHA = smoothstep(0.0, 0.012, deep);
}
