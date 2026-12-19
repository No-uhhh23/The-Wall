shader_type spatial;
// The Wall: soft round particles for chimney smoke and the spring's motes.
// Billboarded, unshaded, alpha from a soft disc times the particle colour.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float softness : hint_range(0.01, 1.0) = 0.6;
// > 0 makes the particle glow (motes).
uniform float glow = 0.0;

void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mv * mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = 1.0 - smoothstep(1.0 - softness, 1.0, d);
	ALBEDO = tint.rgb * COLOR.rgb * (1.0 + glow);
	ALPHA = a * tint.a * COLOR.a;
}
