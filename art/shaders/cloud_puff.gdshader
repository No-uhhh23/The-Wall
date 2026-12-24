shader_type spatial;
// Clouds and mist on cards that turn to you, one of four sculpted shapes each (tools/rim/bake_clouds.py).
// life 0: a cloud standing in the sea (rim_clouds.gd). life > 0: mist thrown up by a waterfall
// (rim_falls.gd), born small, growing, blown away and thinning within that many seconds.
// INSTANCE_CUSTOM: shape 0..3, seed 0..1, how dense, spare.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
#define BOW bow
uniform float bow = 0.0;
#include "res://art/shaders/include/cloud_light.gdshaderinc"

global uniform float night_amount;
uniform sampler2D puff_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 white : source_color = vec3(0.97, 0.96, 0.95);
uniform vec3 hollow : source_color = vec3(0.44, 0.54, 0.74);
uniform float life = 0.0;
uniform vec3 wind = vec3(14.0, 22.0, 6.0);   // metres it has gone when it is spent, in the world
uniform float thick = 1.0;
uniform float soft = 40.0;
uniform vec2 near = vec2(260.0, 520.0);      // metres: gone .. all there

varying flat vec4 v_do;     // shape, seed, density, side (1 or -1)
varying flat float v_age;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	v_age = life > 0.0 ? fract(TIME / life + INSTANCE_CUSTOM.y) : 0.5;
	if (life > 0.0) {
		float g = mix(0.35, 1.25, sqrt(v_age));
		size *= g;
		tall *= g;
		c += wind * v_age * (0.6 + 0.8 * fract(INSTANCE_CUSTOM.y * 7.0));
	}
	vec3 to = CAMERA_POSITION_WORLD - c;
	float far = length(to);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x));
	vec3 up = life > 0.0 ? normalize(cross(normalize(to), side)) : vec3(0.0, 1.0, 0.0);
	if (up.y < 0.0) up = -up;
	v_do = vec4(INSTANCE_CUSTOM.xyz, fract(INSTANCE_CUSTOM.y * 13.0) > 0.5 ? 1.0 : -1.0);
	v_do.z *= smoothstep(near.x, near.y, far);
	vec2 q = v_do.z > 0.004 ? UV - 0.5 : vec2(0.0);
	vec3 w = c + side * q.x * size - up * q.y * tall;
	NORMAL = normalize(to);
	TANGENT = side;
	BINORMAL = up;
	NORMAL = (VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	TANGENT = (VIEW_MATRIX * vec4(side, 0.0)).xyz;
	BINORMAL = (VIEW_MATRIX * vec4(up, 0.0)).xyz;
	vec3 e = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	float d = length(e);
	VERTEX = e;      // haze goes by how far it really is
	e *= d > 4500.0 ? (4500.0 + 1300.0 * (1.0 - exp((4500.0 - d) / 6000.0))) / d : 1.0;
	POSITION = PROJECTION_MATRIX * vec4(e, 1.0);
}

void fragment() {
	vec2 u = UV;
	vec2 n = texture(noise_tex, u * 0.55 + v_do.y * 7.0 + TIME * 0.004).rg - 0.5;
	u += n * (life > 0.0 ? 0.16 : 0.035);
	if (life <= 0.0) u += (texture(noise_tex, UV * 2.7 + v_do.y * 3.0).rg - 0.5) * 0.022;      // frayed edges
	if (v_do.w < 0.0) u.x = 1.0 - u.x;
	u = clamp(u, 0.01, 0.99);
	vec4 s = texture(puff_tex, (u + vec2(mod(v_do.x, 2.0), floor(v_do.x * 0.5))) * 0.5, life > 0.0 ? 2.6 : 0.0);
	vec2 slope = s.rg * 2.0 - 1.0;
	slope.x *= v_do.w;
	if (life > 0.0) slope *= 0.45;       // spray has no hard shape
	NORMAL = normalize(TANGENT * slope.x + BINORMAL * slope.y + NORMAL * sqrt(max(1.0 - dot(slope, slope), 0.04)));
	ALBEDO = life > 0.0 ? vec3(1.0) : mix(hollow, white, smoothstep(-0.2, 0.9, s.b)) * 0.92;
	ALBEDO *= mix(1.0, 0.6, night_amount);
	AO = life > 0.0 ? 1.0 : mix(1.0, max(s.b, 0.5), 0.8) * 0.72;
	if (life > 0.0) EMISSION = vec3(0.10, 0.115, 0.13) * (1.0 - night_amount * 0.85);      // spray carries the light of the open sky into the cliff's shade
	ROUGHNESS = 1.0;
	float a = s.a * thick * v_do.z;
	if (life > 0.0) {
		a *= smoothstep(0.0, 0.12, v_age) * pow(1.0 - v_age, 1.3) * smoothstep(-0.32, 0.22, n.x + 0.1);
	}
	float raw = texture(depth_tex, SCREEN_UV).r;
	bool open_sky = raw <= 0.0;      // nothing behind: the depth says 6 km there, and what is farther would be cut off
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	open_sky = raw >= 1.0;
	raw = raw * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	ALPHA = a * (open_sky ? 1.0 : smoothstep(0.0, soft, -v.z / v.w + VERTEX.z));
	v_thin = (1.0 - s.a) * 0.8 + 0.2 * s.b;
}
