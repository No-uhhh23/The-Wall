shader_type spatial;
// Crows on the wing (scripts/wonders/small/crows.gd): the mesh is drawn with its wings flat, they beat here.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

void vertex() {
	float k = float(INSTANCE_ID) * 1.7;
	float out_ = max(abs(VERTEX.x) - 0.03, 0.0);
	float beat = sin(TIME * 17.0 + k) * (0.75 + 0.25 * sin(TIME * 0.9 + k * 2.0));
	float a = beat * 0.95 + out_ * sin(TIME * 17.0 + k - 1.1) * 1.4;
	VERTEX.y += out_ * sin(a);
	VERTEX.x = sign(VERTEX.x) * (min(abs(VERTEX.x), 0.03) + out_ * cos(a));
	VERTEX.y -= beat * 0.03;
}

void fragment() {
	ALBEDO = mix(vec3(0.006, 0.006, 0.009), vec3(0.030, 0.032, 0.044), COLOR.r);
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
}
