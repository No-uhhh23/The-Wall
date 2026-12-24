shader_type spatial;
// The cloud the world's mountain stands in (rim_clouds.gd): sculpted heads (tools/rim/bake_clouds.py)
// laid twice, the higher one showing, slowly drifting. It thins where rock comes near its top.
render_mode blend_mix, depth_draw_always, cull_disabled, shadows_disabled;

global uniform float night_amount;
uniform sampler2D heap_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 white : source_color = vec3(0.97, 0.96, 0.95);
uniform vec3 hollow : source_color = vec3(0.36, 0.48, 0.74);
uniform float soft = 130.0;           // metres over which rock fades into it

const float WIDE = 3000.0;           // metres one laying of the texture covers
const float LESS = 1690.0;
const mat2 TURN = mat2(vec2(0.788, 0.616), vec2(-0.616, 0.788));

varying vec3 v_p;
varying float v_h;

float swell(vec2 w) {
	return (textureLod(noise_tex, w / 9000.0, 1.0).g - 0.5) * 230.0;
}

// Slope x, slope z, openness, height in metres.
vec4 heads(vec4 a, vec4 b) {
	float ha = a.a * 225.0;
	float hb = b.a * 130.0 + 22.0;
	float k = smoothstep(-45.0, 45.0, hb - ha);
	vec2 sb = (b.rg * 2.0 - 1.0) * TURN;
	return vec4(mix(a.rg * 2.0 - 1.0, sb, k), mix(a.b, b.b, k), mix(ha, hb, k));
}

// 1 where cloud heaps up, 0 on the level lanes of haze between
float heaped(vec2 w) {
	return smoothstep(0.40, 0.60, textureLod(noise_tex, w / 5200.0 + 0.37, 1.5).r);
}

vec4 calm(vec4 h, vec2 w) {
	float k = mix(0.22, 1.0, heaped(w));
	return vec4(h.xy * k, mix(1.0, h.z, k), h.a * k + 26.0 * (1.0 - k));
}

vec4 heads_at(vec2 w, float lod) {
	float t = TIME * 1.3;
	return calm(heads(textureLod(heap_tex, (w + vec2(t, 0.0)) / WIDE, lod), textureLod(heap_tex, TURN * (w + vec2(t * 1.6, t * 0.5)) / LESS, lod + 0.4)), w);
}

float shade(vec3 l) {
	float lit = 1.0;
	float from = v_h;
	for (int k = 0; k < 4; k++) {
		float s = 45.0 * pow(2.1, float(k));
		float over = heads_at(v_p.xz + l.xz * s, 2.0 + float(k) * 0.7).a - from - l.y * s;
		lit = min(lit, 1.0 - smoothstep(-6.0, 14.0 + s * 0.22, over));
	}
	// a high sun would burn it all to one white: less of it, and least down between the heads
	return mix(0.12, 1.0, lit) * mix(1.0, 0.62, smoothstep(0.35, 0.95, l.y)) * mix(0.62, 1.0, smoothstep(20.0, 130.0, v_h));
}
#define CLOUD_SHADE(l) shade(l)
#include "res://art/shaders/include/cloud_light.gdshaderinc"

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rise = swell(w.xz) + heads_at(w.xz, 3.2).a - 100.0;
	VERTEX.y += max(rise, rise * 0.15 - 50.0);      // never down to the ground under it
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The camera sees 6 km. What lies past 4.5 is drawn nearer and smaller: it looks the same.
	vec3 e = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(e);
	e *= d > 4500.0 ? (4500.0 + 1300.0 * (1.0 - exp((4500.0 - d) / 6000.0))) / d : 1.0;
	POSITION = PROJECTION_MATRIX * vec4(e, 1.0);
}

void fragment() {
	vec2 q = v_p.xz;
	float t = TIME * 1.3;
	vec4 h = calm(heads(texture(heap_tex, (q + vec2(t, 0.0)) / WIDE, 0.9), texture(heap_tex, TURN * (q + vec2(t * 1.6, t * 0.5)) / LESS, 0.9)), q);
	float fine = texture(noise_tex, q / 120.0 + TIME * 0.002).r - 0.5;
	// near by, small heads on the large ones
	vec4 d = texture(heap_tex, TURN * q / 330.0 + 0.3, 0.8);
	float close = 0.34 * (1.0 - dot(h.xy, h.xy)) * (1.0 - smoothstep(500.0, 2200.0, -VERTEX.z)) * smoothstep(25.0, 85.0, h.a);
	h.xy = clamp(h.xy * 0.85 + (d.rg * 2.0 - 1.0) * close, -0.95, 0.95);
	h.z *= mix(1.0, d.b, close);
	v_h = h.a;
	vec3 up = vec3(h.x, sqrt(max(1.0 - dot(h.xy, h.xy), 0.02)), h.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float top = smoothstep(15.0, 135.0, h.a + fine * 40.0);
	float open = mix(1.0, h.z, 0.6) * mix(0.55, 1.0, top);
	float haze = 1.0 - smoothstep(10.0, 75.0, h.a + fine * 60.0);      // it lies thick between the heads and evens them out
	ALBEDO = mix(mix(hollow, white, smoothstep(0.25, 0.98, open)), mix(hollow, white, 0.45), haze);
	ALBEDO *= mix(0.88, 0.6, night_amount);
	AO = mix(open, 0.8, haze) * 0.62;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, haze * 0.8));
	v_thin = 0.3 * top * h.z;
	ROUGHNESS = 1.0;
	float raw = texture(depth_tex, SCREEN_UV).r;
	bool open_sky = raw <= 0.0;      // nothing behind: the depth says 6 km there, and what is farther would be cut off
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	open_sky = raw >= 1.0;
	raw = raw * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float behind = -v.z / v.w + VERTEX.z;
	if (open_sky) behind = 1e5;
	ALPHA = clamp(behind / soft + (h.a - 90.0) / 90.0 * 0.5 + fine * 0.6, 0.0, 1.0) * smoothstep(0.0, 12.0, behind);
	// the mountain's lowest slopes, and where the ground ends, are never to be seen
	vec3 rock = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float brink = max(abs(rock.x) - 5632.0, max(-7680.0 - rock.z, rock.z - 2560.0));
	ALPHA = max(ALPHA, max(smoothstep(-330.0, -395.0, rock.y), smoothstep(-190.0, -20.0, brink)) * smoothstep(0.0, 25.0, behind));
}
