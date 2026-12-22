shader_type spatial;
// The Wall: petals falling from the Heart Tree (particles). Each turns over as it
// drifts; they keep a little of the crown's light.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float emission_energy = 1.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.72, 0.5, 1.0);
varying float v_turn;

void vertex() {
	float seed = float(INSTANCE_ID) * 1.618;
	float spin = TIME * (0.5 + fract(seed) * 0.7) + seed * 6.28;
	float flip = sin(TIME * (1.3 + fract(seed * 3.1)) + seed * 9.0);
	float s = length(MODEL_MATRIX[0].xyz);
	vec2 p = VERTEX.xy * vec2(0.35 + 0.65 * abs(flip), 1.0);
	p = vec2(p.x * cos(spin) - p.y * sin(spin), p.x * sin(spin) + p.y * cos(spin)) * s;
	vec3 mid = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = mid + vec3(p, 0.0);
	v_turn = flip;
}

void fragment() {
	// an egg with a notch at the broad end
	vec2 q = (UV - 0.5) * 2.0;
	float w = 0.62 * sqrt(max(1.0 - q.y * q.y, 0.0)) * (0.78 - 0.30 * q.y);
	float notch = smoothstep(0.0, 0.22, abs(q.x) + (q.y + 0.95) * 0.8);
	float a = smoothstep(0.0, 0.12, w - abs(q.x)) * notch;
	vec3 c = mix(vec3(0.95, 0.72, 0.66), vec3(0.80, 0.30, 0.45), UV.y * 0.8);
	ALBEDO = c * (0.62 + 0.25 * v_turn) * mix(0.8, 1.0, clamp(emission_energy, 0.0, 1.0));
	ALPHA = a * COLOR.a;
}
