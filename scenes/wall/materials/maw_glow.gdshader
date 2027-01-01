shader_type spatial;
// A faint cold light far back in the great maw (CaveDressing): brightest low down, none at its edges. The ribs of rock before it
// stand out against it. Close by it is gone, so that nobody meets a sheet of light.
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(0.30, 0.46, 0.47);
uniform float strength = 0.085;

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.66)) * vec2(2.0, 1.55);
	float a = 1.0 - smoothstep(0.0, 1.0, length(p));
	a *= 0.82 + 0.18 * sin(TIME * 0.48);
	ALBEDO = color * strength * a * a * smoothstep(22.0, 48.0, length(VERTEX));
}
