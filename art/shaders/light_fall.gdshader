shader_type spatial;
// Light poured from the Weeper's hands (scripts/beyond/gate_sights.gd). UV: across, and 0 at her hands .. 1 below.
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.72, 0.86, 1.0);
uniform float strength = 1.15;
uniform float thin = 0.0;      // from a drifting stone: frays, and is mist before it lands
uniform float seed = 0.0;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = pow(UV.y, 0.7);      // it falls faster and faster
	float seed_ = UV2.x * 40.0 + seed;
	float sway = (sn_noise(vec2(UV.x * 2.0 + seed_, y * 2.0 - TIME * 0.5)) - 0.5) * 0.5 * UV.y;
	float strand = sn_noise(vec2((x + sway) * 5.0 + seed_, y * 1.6 - TIME * 0.9));
	float fine = sn_noise(vec2((x + sway) * 15.0 + seed_, y * 5.0 - TIME * 2.2));
	float a = smoothstep(0.40, 0.74, strand * 0.62 + fine * 0.38 + 0.10 * (1.0 - UV.y));
	float rope = smoothstep(0.42, 0.66, sn_noise(vec2((x + sway) * 9.0 + seed_ * 2.0, y * 0.8 - TIME * 0.5)));      // it falls in ropes, with the dark robe between them
	float thread = smoothstep(0.60, 0.86, sn_noise(vec2((x + sway) * 34.0 + seed_, y * 0.7 - TIME * 0.8)));
	float bead = smoothstep(0.72, 0.90, sn_noise(vec2((x + sway) * 22.0 + seed_, y * 11.0 - TIME * 3.4)));
	float gust = smoothstep(0.22, 0.60, sn_noise(vec2(x * 1.6 + seed_, y * 3.2 - TIME * 1.1)));      // it comes in surges, with rents between them
	bead *= 0.30;
	a = a * rope * (0.80 + 0.5 * bead) * mix(1.0, gust, 0.25 + 0.65 * UV.y) + thread * (0.30 + 0.5 * bead) * mix(0.8, gust, UV.y) * (1.0 - 0.5 * UV.y) + exp(-x * x * 90.0) * 0.12 * (1.0 - UV.y);      // the heart of it
	float ragged = 1.0 - 0.45 * UV.y * sn_noise(vec2(x * 0.7 + seed_, y * 5.0 - TIME * 1.6));      // its edges fly off as it falls
	a *= smoothstep(ragged, ragged * 0.40, abs(x)) * smoothstep(0.0, 0.03, UV.y);
	a += 0.30 * smoothstep(0.55, 1.0, UV.y) * smoothstep(1.0, 0.1, abs(x)) * smoothstep(0.35, 0.75, sn_noise(vec2(x * 2.4 + seed_, UV.y * 6.0 - TIME * 0.9)));      // and burst into spray
	a *= mix(1.0, smoothstep(0.35 + 0.65 * strand, 0.1, UV.y) * 0.7, UV2.y);      // the short sheet over her fingers frays out
	if (thin > 0.0) {
		float body = 0.30 + 0.70 * UV.y;      // a rope at its lip, a scarf of spray lower down
		float torn = sn_noise(vec2(x * 3.0 + seed_, UV.y * 5.0 - TIME * 0.7));
		a = (smoothstep(0.30, 0.85, strand * 0.5 + fine * 0.5) * 0.7 + exp(-x * x * 90.0) * 0.7 * (1.0 - UV.y)) * smoothstep(body, body * 0.25, abs(x + sway));
		a *= mix(1.0, smoothstep(0.25, 0.7, torn), UV.y) * smoothstep(1.0, 0.72, UV.y) * smoothstep(0.0, 0.04, UV.y) * mix(1.1, 0.45, UV.y);
	}
	ALBEDO = colour * a * strength;
}
