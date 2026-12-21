// A shaft of cold light falling through the cave's dark (WallCavern._shaft).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.55, 0.65, 0.8, 1.0);
uniform float strength = 0.16;

varying float v_y;

void vertex() {
	v_y = VERTEX.y;
}

void fragment() {
	// UV.y runs 0 at the top to 1 at the bottom of a CylinderMesh.
	float along = 1.0 - UV.y;
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = strength * mix(0.25, 1.0, along) * smoothstep(0.0, 0.6, edge);
	ALBEDO = tint.rgb * a;
}
