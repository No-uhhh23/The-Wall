// Eyes and small glowing details.
shader_type spatial;
render_mode unshaded;

uniform vec3 color : source_color = vec3(1.0);
uniform float energy = 3.0;
uniform float pulse_speed = 1.2;

void fragment() {
	float pulse = 0.85 + 0.15 * sin(TIME * pulse_speed);
	ALBEDO = color * energy * pulse;
}
