shader_type spatial;
// Light poured from the Weeper's hands (scripts/beyond/gate_sights.gd). UV: across, and 0 at her hands .. 1 below.
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.72, 0.86, 1.0);
uniform float strength = 1.5;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = pow(UV.y, 0.7);      // it falls faster and faster
	float seed = UV2.x * 40.0;
	float sway = (sn_noise(vec2(UV.x * 2.0 + seed, y * 2.0 - TIME * 0.5)) - 0.5) * 0.5 * UV.y;
	float strand = sn_noise(vec2((x + sway) * 5.0 + seed, y * 1.6 - TIME * 0.9));
	float fine = sn_noise(vec2((x + sway) * 15.0 + seed, y * 5.0 - TIME * 2.2));
	float a = smoothstep(0.34, 0.80, strand * 0.62 + fine * 0.38 + 0.18 * (1.0 - UV.y));
	a += exp(-x * x * 26.0) * 0.55 * (1.0 - 0.5 * UV.y);      // the heart of it
	a *= smoothstep(1.0, 0.45, abs(x)) * smoothstep(0.0, 0.03, UV.y);
	ALBEDO = colour * a * strength;
}
