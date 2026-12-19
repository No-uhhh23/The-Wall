// How coat tails, capes and loose hair move. CUSTOM1.r says how freely a point
// hangs; move_speed (0..1, per character) is set by CharacterLook.
instance uniform float move_speed : hint_range(0.0, 2.0) = 0.0;

vec3 finery_sway(vec3 v, float hang, float t) {
	float w = hang * hang;
	float side = v.x * 6.0;
	float breeze = sin(t * 1.3 + side) * 0.018 + sin(t * 2.3 + side * 2.3 + v.y * 5.0) * 0.010;
	float run = move_speed * (0.34 + 0.05 * sin(t * 9.0 + v.y * 7.0 + side));
	v.z += w * (run + breeze);
	v.y += w * hang * move_speed * 0.14;
	v.x += w * sin(t * 1.7 + v.y * 4.0) * 0.012;
	return v;
}
