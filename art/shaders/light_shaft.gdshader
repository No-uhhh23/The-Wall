shader_type spatial;
// A shaft of light in the haze (scripts/beyond/gate_sights.gd): a ribbon along NORMAL that always turns its flat side
// to you. UV: across, and from where it comes 0 to where it lands 1. UV2.x: half its width in metres.
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(1.0, 0.7, 0.4);
uniform float strength = 0.16;

varying float off;

void vertex() {
	vec3 to = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX += normalize(cross(NORMAL, to)) * (UV.x * 2.0 - 1.0) * UV2.x * mix(0.6, 1.0, UV.y);
	off = length(to);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float dust = 0.65 + 0.35 * sn_noise(vec2(UV.x * 5.0 + UV2.y, UV.y * 3.0 - TIME * 0.02));
	float a = pow(max(1.0 - x * x, 0.0), 2.0) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.80, UV.y) * dust;
	ALBEDO = colour * a * strength * smoothstep(6.0, 40.0, off);
}
