shader_type spatial;
// A great cloud far behind a giant (tools/sculpt/clouds.py, placed by scripts/beyond/gate_sights.gd `_great_clouds`).
// The picture holds how much light reaches it from the right (r), the left (g) and above (b), so each land lights it by its own sun.
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D cloud : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform vec3 from_right = vec3(1.0, 0.7, 0.4);
uniform vec3 from_left = vec3(0.0);
uniform vec3 from_above = vec3(0.2, 0.25, 0.35);
uniform vec3 shade = vec3(0.05, 0.06, 0.09);       // what its dark side still has from the sky
uniform vec3 foot = vec3(0.0);                     // the haze it stands in
uniform float foot_high = 0.0;                     // how far up that haze reaches (part of its height)
uniform float thick = 1.0;
uniform bool turned = false;       // mirrored, so that no two look alike
uniform float glow = 0.0;          // slow fire or far lightning inside: it swells and fades over seconds, never a flash
uniform vec3 glow_light = vec3(1.0, 0.4, 0.1);
uniform vec2 glow_at = vec2(0.5, 0.5);
uniform sampler2D behind : hint_depth_texture, repeat_disable, filter_nearest;
uniform float away = 400.0;        // how far from the gate it stands: nearer than a third of that it has thinned out
uniform float hour = 1.0;          // how much light is on it

void fragment() {
	vec2 at = UV;
	// It boils very slowly.
	vec2 churn = vec2(sn_noise(at * vec2(14.0, 7.0) + vec2(0.0, TIME * 0.020)), sn_noise(at * vec2(14.0, 7.0) + vec2(31.0, TIME * 0.017))) - 0.5;
	at += churn * vec2(0.008, 0.016);
	if (turned) {
		at.x = 1.0 - at.x;
	}
	vec4 c = texture(cloud, at);
	vec2 side = turned ? c.gr : c.rg;
	side = pow(side, vec2(1.35));
	vec3 lit = from_right * side.x + from_left * side.y + from_above * c.b * c.b + shade * (0.45 + 0.55 * c.b);
	float beat = glow > 0.0 ? 0.35 + 0.65 * smoothstep(0.35, 0.85, sn_noise(vec2(TIME * 0.16, 4.0))) : 0.0;
	lit += glow_light * glow * beat * exp(-dot((UV - glow_at) * vec2(2.0, 1.0), (UV - glow_at) * vec2(2.0, 1.0)) * 16.0) * (1.25 - c.b);
	float low = foot_high > 0.0 ? smoothstep(1.0 - foot_high, 1.0, UV.y) : 0.0;
	ALBEDO = mix(lit, foot, low * 0.85) * hour;
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(behind, SCREEN_UV, 0.0).r, 1.0);
	float gap = there.w > 1e-7 ? VERTEX.z - there.z / there.w : 1e4;      // no line where it meets a hill
	ALPHA = smoothstep(0.0, 0.10 * away, gap) * c.a * thick * smoothstep(0.30 * away, 0.60 * away, -VERTEX.z) * smoothstep(1.0, 0.94, UV.y)
			* smoothstep(0.0, 0.07, UV.x) * smoothstep(1.0, 0.93, UV.x) * smoothstep(0.0, 0.05, UV.y);      // where the picture ends nobody may see that it does
}
