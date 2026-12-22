shader_type spatial;
// Sand running along the ground in long snaking ribbons. A grid that rides
// with the player and lies on the land by a small height map (weather_fx.gd).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D height_tex : repeat_disable, filter_nearest;
uniform float cells = 33.0;
uniform float lift = 0.08;
uniform vec3 light = vec3(1.0);
uniform float opacity = 0.5;
uniform vec2 wind = vec2(1.0, 0.0);
uniform float gust_travel = 0.0;
uniform float travel = 0.0;       // metres the ribbons have run
uniform float seed = 0.0;
uniform float reach = 30.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 v_world;
varying float v_edge;

void vertex() {
	VERTEX.y = texelFetch(height_tex, ivec2(UV * (cells - 1.0) + 0.5), 0).r + lift;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_edge = length(VERTEX.xz);
}

void fragment() {
	float a = dot(v_world.xz, wind);
	float c = dot(v_world.xz, vec2(-wind.y, wind.x));
	float bend = texture(noise_tex, vec2(a - travel * 0.35, c) / 70.0 + seed).r;
	c += (bend - 0.5) * 2.4;
	float ribbon = texture(noise_tex, vec2((a - travel) / 60.0, c / 9.0) + seed).r;
	float grain = texture(noise_tex, vec2((a - travel * 1.25) / 16.0, c / 1.7) + seed * 3.0).r;
	float g = texture(noise_tex, vec2(a - gust_travel, dot(v_world.xz, vec2(-wind.y, wind.x))) / vec2(110.0, 160.0)).r;
	float speck = texture(noise_tex, vec2((a - travel * 1.4) / 2.6, c / 0.7) + seed * 5.0).r;
	float body = smoothstep(0.42, 0.92, ribbon * 0.62 + grain * 0.30 + speck * 0.16);
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	ALBEDO = light * (0.92 + 0.16 * grain);
	ALPHA = clamp(opacity * body * (0.35 + smoothstep(0.3, 0.7, g)) * smoothstep(1.0, 4.0, dist) * (1.0 - smoothstep(reach * 0.5, reach, v_edge)), 0.0, 1.0);
}
