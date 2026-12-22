shader_type spatial;
// The Wall: a waterfall pouring off a floating island in the land beyond.
// Streaks scroll down, the edges are soft, and the sheet frays into mist as
// it falls (UV.y 0 at the lip, 1 at the bottom). Scene fog stays on.
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, unshaded;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 water_color : source_color = vec3(0.86, 0.94, 1.0);
uniform vec3 deep_color : source_color = vec3(0.55, 0.75, 0.9);
uniform float speed = 0.35;
uniform float foot = 0.55;     // where it starts to fray into mist

void fragment() {
	vec2 uv = UV;
	float s1 = sn_fbm(vec2(uv.x * 7.0, uv.y * 3.0 - TIME * speed * 3.0));
	float s2 = sn_fbm(vec2(uv.x * 15.0 + 3.1, uv.y * 6.0 - TIME * speed * 5.0));
	float streak = s1 * 0.6 + s2 * 0.4;
	float edge = smoothstep(0.0, 0.25, uv.x) * smoothstep(1.0, 0.75, uv.x);
	float fray = mix(0.25, 0.62, smoothstep(0.1, 1.0, uv.y));
	float fade = 1.0 - smoothstep(foot, 1.0, uv.y);
	ALBEDO = mix(deep_color, water_color, smoothstep(0.35, 0.75, streak) * 0.8 + uv.y * 0.3);
	ALPHA = smoothstep(fray - 0.12, fray + 0.12, streak) * edge * fade * 0.9;
}
