shader_type spatial;
// The buzzards that circle the climb (ClimbScenery._bird_mesh, wings drawn flat, colours in COLOR).
// They hang on the rising air with their wings held up in a shallow V and beat only now and then.
render_mode cull_disabled, diffuse_burley, specular_disabled, shadows_disabled;

void vertex() {
	float k = float(INSTANCE_ID) * 1.7;
	float out_ = max(abs(VERTEX.x) - 0.05, 0.0);
	float flap = smoothstep(0.55, 0.85, sin(TIME * 0.55 + k * 2.3));
	float a = mix(0.20 + 0.05 * sin(TIME * 1.7 + k), sin(TIME * 7.5 + k) * 0.75, flap);
	a += out_ * mix(0.22, sin(TIME * 7.5 + k - 1.0) * 1.1, flap);
	float side = sign(VERTEX.x);
	float thick = VERTEX.y;
	if (out_ > 0.0) {
		VERTEX.x = side * (0.05 + out_ * cos(a) - thick * sin(a));
		VERTEX.y = out_ * sin(a) + thick * cos(a);
		NORMAL = normalize(vec3(-side * sin(a) * sign(NORMAL.y), cos(a) * sign(NORMAL.y), NORMAL.z * 0.3));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	BACKLIGHT = COLOR.rgb * 0.5 * COLOR.a;      // the sun comes through the feathers, not the body
	ROUGHNESS = 0.9;
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
}
