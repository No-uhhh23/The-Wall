shader_type spatial;
// The river of light before the first gate beyond the Wall (scripts/beyond/gate_sights.gd): dark clear water with
// threads of light carried along in it. UV in metres: across, along. COLOR.r: how deep.
render_mode cull_disabled, blend_mix, depth_draw_opaque;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.30, 0.62, 1.0);
uniform float strength = 1.5;

void fragment() {
	vec2 q = UV;
	float bend = sn_noise(q * vec2(0.22, 0.10) + vec2(3.0, -TIME * 0.06)) * 2.6;
	float a = sn_noise(vec2(q.x * 1.5 + bend, q.y * 0.16 - TIME * 0.32));
	float b = sn_noise(vec2(q.x * 4.2 - bend * 1.4, q.y * 0.55 - TIME * 0.75) + 9.0);
	float far = clamp(fwidth(q.y) * 0.9, 0.0, 1.0);      // too fine to see from afar: an even shine
	float thread = mix(pow(smoothstep(0.09, 0.0, abs(a - 0.5)), 2.0) * 0.9 + pow(smoothstep(0.10, 0.0, abs(b - 0.5)), 2.0) * 0.5, 0.16, far);
	float depth = COLOR.r;
	float shore = smoothstep(0.0, 0.05, depth) * smoothstep(0.26, 0.06, depth + (b - 0.5) * 0.2);
	float near = COLOR.g;      // brightest where it falls in
	float drift = smoothstep(0.35, 0.75, sn_noise(vec2(q.x * 0.5, q.y * 0.12 - TIME * 0.2) + 4.0));
	float glow = 0.05 + near * 0.35 + thread * smoothstep(0.05, 0.4, depth) * (0.25 + 0.75 * drift) * (0.55 + near) + shore * 0.45;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((a - 0.5) * 0.16, 0.0, (b - 0.5) * 0.16, 0.0)).xyz);
	ALBEDO = vec3(0.02, 0.05, 0.13);
	ROUGHNESS = 0.08;
	SPECULAR = 0.2;
	EMISSION = colour * glow * strength;
	ALPHA = smoothstep(0.0, 0.10, depth) * 0.94;
}
