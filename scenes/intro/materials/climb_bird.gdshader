shader_type spatial;
// Small dark birds; the wings flap from the vertex shader (wing tips are the
// vertices far from x = 0).
render_mode cull_disabled, unshaded, shadows_disabled;

uniform vec4 color : source_color = vec4(0.16, 0.13, 0.14, 1.0);
uniform float flap_speed = 7.0;

void vertex() {
	float phase = INSTANCE_CUSTOM.x * 6.283;
	float glide = step(0.0, sin(TIME * 0.6 + phase * 3.0));
	float f = sin(TIME * flap_speed + phase) * mix(1.0, 0.15, glide);
	VERTEX.y += abs(VERTEX.x) * f * 0.9;
}

void fragment() {
	ALBEDO = color.rgb;
}
