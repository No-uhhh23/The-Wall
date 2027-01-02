shader_type spatial;
// The Duel Ring's banners (duel_arena.gd): heavy wool, a dragon woven in gold thread, torn and bleached at the foot. It hangs
// from a yard and stirs in the wind. UV 0..1 over the cloth, from the top; COLOR.r: how far it may swing.
render_mode cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
global uniform vec4 plant_wind;
global uniform vec2 rain_wet;
uniform sampler2D woven : filter_linear_mipmap_anisotropic;
instance uniform vec3 dye : source_color = vec3(0.36, 0.035, 0.03);
instance uniform vec3 thread : source_color = vec3(0.75, 0.50, 0.18);
instance uniform float own = 0.0;
#include "res://art/shaders/include/duel_light.gdshaderinc"

void vertex() {
	float t = mod(TIME, 1000.0) + own * 7.0;
	float v = UV.y;
	float gust = 0.35 + 0.65 * plant_wind.z;
	float sway = (sin(t * 1.1) * 0.06 + sin(t * 1.9 + v * 3.0) * 0.05 + 0.05 * sin(t * 3.1 + UV.x * 4.0 + v * 6.0)) * v * gust;
	float folds = 0.085 * sin(UV.x * 9.0 + own * 3.0 + 0.8 * sin(v * 3.0)) * smoothstep(0.0, 0.25, v);
	VERTEX += NORMAL * (sway + folds + 0.10 * v * v * gust);
	float d = 0.76 * cos(UV.x * 9.0 + own * 3.0 + 0.8 * sin(v * 3.0)) * smoothstep(0.0, 0.25, v) / 1.7;
	NORMAL = normalize(NORMAL - TANGENT * d);
	v_shape = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV;
	float n = sn_noise(uv * vec2(5.0, 15.0) + own * 9.0);
	float foot = 1.0 - 0.13 * abs(sin(uv.x * 3.14159 * 3.0)) - 0.07 * n - 0.03 * sn_noise(uv * vec2(40.0, 9.0));
	float hole = smoothstep(0.80, 0.84, sn_noise(uv * vec2(7.0, 21.0) + own * 17.0 + 3.0)) * smoothstep(0.35, 0.8, uv.y);
	if (uv.y > foot || hole > 0.5) discard;
	float gold = texture(woven, uv).r;
	gold *= smoothstep(0.16, 0.34, sn_noise(uv * vec2(17.0, 50.0)) + 0.30 * (1.0 - uv.y));
	float weave = 0.86 + 0.14 * sin(uv.x * 900.0) * sin(uv.y * 2700.0) * (1.0 - smoothstep(2.0, 7.0, length(VERTEX)));
	vec3 c = dye * (0.70 + 0.55 * n) * weave;
	c = mix(c, thread * (0.65 + 0.5 * sn_noise(uv * vec2(60.0, 300.0))), gold * 0.88);
	c = mix(c, vec3(dot(c, vec3(0.4))) * vec3(1.05, 0.98, 0.86) + 0.03, 0.34 * smoothstep(0.35, 1.0, uv.y + 0.3 * n));
	c *= 1.0 - 0.45 * smoothstep(0.05, 0.0, foot - uv.y);
	c *= mix(1.0, 0.6, rain_wet.x);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c;
	v_gloss = gold * 0.35;
	BACKLIGHT = c * 0.4;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
