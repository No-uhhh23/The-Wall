// Inverted hull outline for the Voidborn: back faces pushed out along the
// normal, drawn unshaded. Gives the crisp glowing silhouette.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec3 color : source_color = vec3(0.72, 0.52, 1.0);
uniform float width = 0.005;
uniform float energy = 2.2;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	float pulse = 0.85 + 0.15 * sin(TIME * 1.6);
	ALBEDO = color * energy * pulse;
}
