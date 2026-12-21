// Darkness hung in the fissure (CaveDressing._maw): deepens the black seen
// from the outpost, and fades out as the camera comes near the crack, so no
// one ever walks through a visible sheet.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float strength = 0.45;

void fragment() {
	float cz = CAMERA_POSITION_WORLD.z;
	float fade = smoothstep(-318.0, -302.0, cz);
	// soft at the sides and top, so no edge shows
	float sx = 1.0 - smoothstep(0.25, 0.5, abs(UV.x - 0.5));
	float sy = 1.0 - smoothstep(0.3, 0.5, abs(UV.y - 0.5));
	ALBEDO = vec3(0.0);
	ALPHA = strength * fade * sx * sy;
}
