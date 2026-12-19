// Cloth motion shared by every cloak. CharacterLook sets move_speed (0..1)
// each frame; the cloak streams back when running and drifts in a breeze.

uniform float move_speed = 0.0;
uniform float stiffness = 1.0;
uniform float flutter = 1.0;

vec3 cloak_sway(vec3 v, vec2 uv, float t) {
	float w = pow(clamp(uv.y, 0.0, 1.0), 1.5);
	float side = uv.x * 2.0 - 1.0;
	float breeze = (sin(t * 1.3 + side * 3.0) * 0.025 + sin(t * 2.3 + side * 7.0 + uv.y * 5.0) * 0.012) * flutter;
	float run = move_speed * (0.55 + 0.1 * sin(t * 9.0 + uv.y * 6.0 + side * 4.0));
	v.z += w * (run + breeze) / stiffness;
	v.y += w * w * move_speed * 0.2 / stiffness;
	v.x += w * sin(t * 1.7 + uv.y * 4.0) * 0.012 * flutter / stiffness;
	return v;
}
