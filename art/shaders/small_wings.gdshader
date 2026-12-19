shader_type spatial;
// Birds and butterflies (scripts/polish/wildlife.gd), one MultiMesh each.
// UV.x = how far out on the wing (0 = body, sign of x gives the side).
// INSTANCE_CUSTOM: beats per second, phase, spread 0 folded .. 1 open, nod.
render_mode cull_disabled, specular_disabled;

uniform float reach = 1.05;      // wing swing, radians each way

varying vec3 v_col;

void vertex() {
	float spread = INSTANCE_CUSTOM.z;
	float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
	if (UV.x > 0.0) {
		float beat = sin(TIME * INSTANCE_CUSTOM.x * 6.2832 + INSTANCE_CUSTOM.y * 6.2832 - UV.x * 0.9);
		float a = beat * reach * step(0.01, INSTANCE_CUSTOM.x) + 0.12;
		float x = abs(VERTEX.x);
		vec3 open = vec3(side * x * cos(a), VERTEX.y + x * sin(a), VERTEX.z);
		vec3 shut = vec3(side * (0.055 + x * 0.05), VERTEX.y - 0.01, VERTEX.z + x * 0.55);
		VERTEX = mix(shut, open, spread);
		NORMAL = normalize(vec3(-side * sin(a) * spread, 1.0, 0.0));
	} else if (VERTEX.z < -0.06) {
		VERTEX.y -= INSTANCE_CUSTOM.w * (-VERTEX.z - 0.06) * 1.6;   // pecking
	}
	v_col = COLOR.rgb;
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 0.9;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = v_col * 0.25;
}
