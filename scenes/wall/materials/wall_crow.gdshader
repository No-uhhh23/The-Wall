shader_type spatial;
// Carrion birds circling in front of the Wall. Each instance circles its own
// centre (the instance origin). INSTANCE_CUSTOM: x = radius, y = angular
// speed, z = phase, w = size.
render_mode cull_disabled;

uniform vec4 body_color : source_color = vec4(0.11, 0.1, 0.12, 1.0);

void vertex() {
	float r = INSTANCE_CUSTOM.x;
	float spd = INSTANCE_CUSTOM.y;
	float ph = INSTANCE_CUSTOM.z;
	float size = INSTANCE_CUSTOM.w;
	float a = TIME * spd + ph;
	// Flap, with long glides.
	float glide = smoothstep(-0.2, 0.4, sin(TIME * 0.35 + ph * 3.0));
	float flap = sin(TIME * 6.5 + ph * 5.0) * (1.0 - glide) + 0.12 * glide;
	vec3 v = VERTEX * size;
	v.y += abs(VERTEX.x) * flap * 0.55 * size;
	// Bank into the turn.
	float bank = 0.35 * sign(spd);
	v = vec3(v.x * cos(bank) - v.y * sin(bank), v.x * sin(bank) + v.y * cos(bank), v.z);
	// Heading: tangent of the circle.
	float h = -a - sign(spd) * 1.5708;
	vec3 vr = vec3(v.x * cos(h) - v.z * sin(h), v.y, v.x * sin(h) + v.z * cos(h));
	vec3 off = vec3(cos(a) * r, sin(a * 0.7 + ph) * r * 0.08, sin(a) * r);
	VERTEX = vr + off;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = body_color.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
