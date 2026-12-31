// A shaft of cold light falling through the cave's dark (WallCavern._shaft).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.55, 0.65, 0.8, 1.0);
uniform float strength = 0.2;

varying float v_y;

void vertex() {
	v_y = VERTEX.y;
}

void fragment() {
	// UV.y runs 0 at the top to 1 at the bottom of a CylinderMesh.
	float along = 1.0 - UV.y;
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	// soft everywhere: fades in below the roof crack, out toward the floor,
	// and to nothing at the cone's rim; broken into streaks round the cone
	float streak = 0.55 + 0.45 * sin(UV.x * TAU * 6.0 + sin(UV.x * TAU * 2.0) * 2.0) * sin(UV.x * TAU * 2.0 + 1.3);   // whole turns: no seam
	// From outside it is only a glimmer far in.
	streak = mix(0.75, streak, smoothstep(-294.0, -316.0, CAMERA_POSITION_WORLD.z)) * mix(0.40, 1.0, smoothstep(-294.0, -316.0, CAMERA_POSITION_WORLD.z));
	float a = strength * smoothstep(1.0, 0.82, along) * mix(0.15, 1.0, along) * pow(edge, 2.2) * streak;
	ALBEDO = tint.rgb * a;
}
