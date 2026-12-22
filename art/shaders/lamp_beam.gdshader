shader_type spatial;
// A lamp's beam in misty air (Widow's Light): UV.x across, UV.y away from the lamp.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.6);
uniform float strength = 0.3;

void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = pow(1.0 - UV.y, 1.7) * smoothstep(0.0, 0.015, UV.y);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));       // a fan seen edge-on must not show as a line
	ALBEDO = tint * edge * edge * along * strength * smoothstep(0.02, 0.35, facing);
}
