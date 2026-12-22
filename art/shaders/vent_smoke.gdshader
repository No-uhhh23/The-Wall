shader_type spatial;
// Smoke and steam over a lava vent (BeyondFeatures.lava_vent, surface 1) and
// out of the outpost's chimneys (TownFx.smoke):
// upright cards, each turned to the viewer round its own foot. Lit red from
// the crater below, thin, and gone before it would cost anything far off.
// UV: -0.5..0.5 across, 0..1 up. UV2: the card's width and height.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform float night_amount;
uniform vec3 color : source_color = vec3(0.52, 0.47, 0.45);
uniform vec3 glow : source_color = vec3(1.0, 0.34, 0.08);
uniform float thick = 0.55;
uniform float by_day = 1.0;          // how much denser it is in daylight
uniform float full = 0.0;            // 0 torn wisps .. 0.3 a full column
uniform vec3 by_night : source_color = vec3(0.35);   // what is left of the colour at night
uniform vec2 fade = vec2(130.0, 210.0);
uniform vec2 wind = vec2(0.0);      // metres the top drifts along x and z

varying vec2 v_q;
varying flat float v_seed;
varying float v_far;

void vertex() {
	vec3 foot = VERTEX - vec3(UV.x * UV2.x, UV.y * UV2.y, 0.0);
	v_seed = fract(foot.x * 3.7 + foot.z * 1.9 + MODEL_MATRIX[3].x * 0.37) * 40.0;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 to = eye - foot;
	v_far = length(to.xz) * length(MODEL_MATRIX[0].xyz);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	VERTEX = v_far > fade.y ? foot : foot + side * UV.x * UV2.x + vec3(wind.x * UV.y * UV.y, UV.y * UV2.y, wind.y * UV.y * UV.y);
	v_q = vec2(UV.x * 2.0, UV.y);
}

void fragment() {
	float t = TIME * 0.11;
	vec2 p = v_q;
	// it leans and wanders more the higher it gets, and spreads as it goes
	p.x += (sn_noise(vec2(v_seed, p.y * 1.7 - t)) - 0.5) * 1.1 * p.y;
	p.x /= mix(0.34, 1.0, smoothstep(0.0, 0.8, p.y));
	float n = sn_fbm(vec2(p.x * 1.5 + v_seed, p.y * 3.0 - t * 2.4) + sn_noise(p * 2.0 + v_seed - t) * 0.7);
	float body = smoothstep(1.0, 0.0, abs(p.x)) * smoothstep(0.0, 0.08, p.y) * pow(max(1.0 - p.y, 0.0), 1.4);
	float seen = smoothstep(1.5, 5.0, v_far) * (1.0 - smoothstep(fade.x, fade.y, v_far));
	ALPHA = clamp(body * smoothstep(0.30 - full, 0.78 - full * 0.8, n) * thick * mix(by_day, 1.0, night_amount) * seen * 1.7, 0.0, 0.62 * mix(by_day, 1.0, night_amount));
	ALBEDO = color * mix(vec3(1.0), by_night, night_amount) * mix(0.75, 1.1, n) + glow * pow(max(1.0 - p.y * 2.2, 0.0), 2.0) * 0.5;
}
