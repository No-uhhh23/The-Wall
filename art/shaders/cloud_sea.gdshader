shader_type spatial;
// The cloud the world's mountain stands in (rim_clouds.gd): sculpted heads (tools/rim/bake_clouds.py)
// laid twice, the higher one showing, slowly drifting. It thins where rock comes near its top.
render_mode blend_mix, depth_draw_always, cull_disabled, shadows_disabled;

uniform sampler2D heap_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 white : source_color = vec3(0.97, 0.96, 0.95);
uniform vec3 hollow : source_color = vec3(0.50, 0.58, 0.74);
uniform float soft = 60.0;           // metres over which rock fades into it

const float WIDE = 2100.0;           // metres one laying of the texture covers
const float LESS = 1230.0;
const mat2 TURN = mat2(vec2(0.788, 0.616), vec2(-0.616, 0.788));

varying vec3 v_p;
varying float v_h;

float swell(vec2 w) {
	return (textureLod(noise_tex, w / 9000.0, 1.0).g - 0.5) * 230.0;
}

// Slope x, slope z, openness, height in metres.
vec4 heads(vec4 a, vec4 b) {
	float ha = a.a * 250.0;
	float hb = b.a * 150.0 + 28.0;
	float k = smoothstep(-16.0, 16.0, hb - ha);
	vec2 sb = (b.rg * 2.0 - 1.0) * TURN;
	return vec4(mix(a.rg * 2.0 - 1.0, sb, k), mix(a.b, b.b, k) * (1.0 - 0.35 * (1.0 - abs(k * 2.0 - 1.0))), mix(ha, hb, k));
}

vec4 heads_at(vec2 w, float lod) {
	float t = TIME * 1.3;
	return heads(textureLod(heap_tex, (w + vec2(t, 0.0)) / WIDE, lod), textureLod(heap_tex, TURN * (w + vec2(t * 1.6, t * 0.5)) / LESS, lod + 0.4));
}

float shade(vec3 l) {
	float lit = 1.0;
	float from = v_h;
	for (int k = 0; k < 4; k++) {
		float s = 45.0 * pow(2.1, float(k));
		float over = heads_at(v_p.xz + l.xz * s, 2.0 + float(k) * 0.7).a - from - l.y * s;
		lit = min(lit, 1.0 - smoothstep(-6.0, 14.0 + s * 0.22, over));
	}
	return mix(0.12, 1.0, lit);
}
#define CLOUD_SHADE(l) shade(l)
#include "res://art/shaders/include/cloud_light.gdshaderinc"

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += swell(w.xz) + heads_at(w.xz, 3.2).a - 130.0;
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
	vec4 h = heads(texture(heap_tex, (q + vec2(t, 0.0)) / WIDE), texture(heap_tex, TURN * (q + vec2(t * 1.6, t * 0.5)) / LESS));
	float fine = texture(noise_tex, q / 120.0 + TIME * 0.002).r - 0.5;
	// near by, small heads on the large ones
	vec4 d = texture(heap_tex, TURN * q / 330.0 + 0.3);
	float close = 0.75 * (1.0 - smoothstep(500.0, 2200.0, -VERTEX.z)) * smoothstep(30.0, 110.0, h.a);
	h.xy = clamp(h.xy * 0.9 + (d.rg * 2.0 - 1.0) * close, -0.95, 0.95);
	h.z *= mix(1.0, d.b, close);
	v_h = h.a;
	vec3 up = vec3(h.x, sqrt(max(1.0 - dot(h.xy, h.xy), 0.02)), h.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float top = smoothstep(20.0, 170.0, h.a + fine * 40.0);
	float open = h.z * mix(0.55, 1.0, top);
	ALBEDO = mix(hollow, white, smoothstep(0.1, 0.85, open));
	AO = open;
	v_thin = 0.3 * top * h.z;
	ROUGHNESS = 1.0;
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float behind = -v.z / v.w + VERTEX.z;
	ALPHA = clamp(behind / soft + (h.a - 120.0) / 110.0 * 0.5 + fine * 1.3, 0.0, 1.0) * smoothstep(0.0, 12.0, behind);
}
