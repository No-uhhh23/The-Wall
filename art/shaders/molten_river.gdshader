shader_type spatial;
// Molten metal running from the smith king's seat (scripts/beyond/gate_sights.gd, Stonehorn Rise): black crust in
// plates that drift with the flow, white-hot where it splits, dull red at the banks. UV in metres: across, along.
// COLOR.r: 1 in the middle, 0 at the bank. COLOR.g: 1 at its spring, 0 where it has gone cold.
render_mode blend_mix, depth_draw_opaque;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform float strength = 2.6;

void fragment() {
	vec2 q = vec2(UV.x * 0.9, UV.y * 0.55 - TIME * 0.10 * (0.4 + COLOR.r));
	vec2 bend = vec2(sn_noise(q * 0.9), sn_noise(q * 0.9 + 7.0)) - 0.5;
	float px = max(fwidth(UV.x), fwidth(UV.y));      // it may lie across the view as well as along it
	float a = abs(sn_noise(q * 1.1 + bend * 1.5) - 0.5);
	float b = abs(sn_noise(q * 2.7 + bend * 2.0 + 11.0) - 0.5);
	float seam = max(1.0 - smoothstep(0.0, 0.10, a), (1.0 - smoothstep(0.0, 0.07, b)) * 0.7 * smoothstep(0.8, 0.2, px));
	float skin = smoothstep(0.35, 0.75, sn_noise(q * 0.45 + 3.0));      // open pools between the plates
	// Seen low and from afar the plates are finer than a pixel: long slow streaks along the flow stand in for them.
	float far = smoothstep(0.35, 1.5, px);
	float streak = smoothstep(0.30, 0.75, sn_noise(vec2(UV.x * 0.55, UV.y * 0.035 - TIME * 0.006)));
	streak = mix(streak, sn_noise(vec2(UV.y * 0.09 - TIME * 0.02, 4.0)), smoothstep(0.4, 1.2, fwidth(UV.x)));
	float plates = mix(max(seam, skin * 0.8), 0.22 + 0.45 * streak, far);
	float hot = clamp(plates * (0.25 + 0.75 * COLOR.g) + COLOR.g * COLOR.g * 0.45, 0.0, 1.0) * smoothstep(0.0, 0.35, COLOR.r);
	float grain = mix(sn_noise(UV * 3.1), 0.5, smoothstep(0.08, 0.3, px));
	ALBEDO = mix(vec3(0.045, 0.038, 0.036), vec3(0.10, 0.075, 0.06), grain) * (1.0 - hot);
	EMISSION = mix(vec3(0.55, 0.045, 0.004), vec3(1.0, 0.42, 0.07), smoothstep(0.15, 0.75, hot)) * hot * strength + vec3(1.0, 0.75, 0.35) * pow(hot, 5.0) * strength * 0.6;
	ROUGHNESS = mix(0.75, 0.35, hot);
	SPECULAR = 0.3;
	ALPHA = smoothstep(0.0, 0.12, COLOR.r + (grain - 0.5) * 0.15);
}
