shader_type spatial;
// The river of light before the first gate beyond the Wall (scripts/beyond/gate_sights.gd): dark clear water with
// threads of light carried along in it. UV in metres: across, along. COLOR.r: how deep.
render_mode cull_disabled, blend_mix, depth_draw_opaque;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.72, 0.86, 1.0);
uniform float strength = 1.5;

void fragment() {
	vec2 q = UV;
	float bend = sn_noise(q * vec2(0.22, 0.10) + vec2(3.0, -TIME * 0.06)) * 2.6;
	float a = sn_noise(vec2(q.x * 0.9 + bend, q.y * 0.13 - TIME * 0.32));
	float b = sn_noise(vec2(q.x * 2.3 - bend * 1.4, q.y * 0.30 - TIME * 0.55) + 9.0);
	float thread = smoothstep(0.10, 0.0, abs(a - 0.5)) * 0.8 + smoothstep(0.09, 0.0, abs(b - 0.5)) * 0.5;
	float depth = COLOR.r;
	float shore = smoothstep(0.0, 0.05, depth) * smoothstep(0.26, 0.06, depth + (b - 0.5) * 0.2);
	float glow = 0.20 + thread * smoothstep(0.05, 0.4, depth) + shore * 0.9;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((a - 0.5) * 0.16, 0.0, (b - 0.5) * 0.16, 0.0)).xyz);
	ALBEDO = vec3(0.03, 0.04, 0.09);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	EMISSION = colour * glow * strength;
	ALPHA = smoothstep(0.0, 0.10, depth) * 0.94;
}
