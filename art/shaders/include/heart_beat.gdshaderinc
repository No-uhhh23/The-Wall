// The Heart Tree's pulse, shared by its bark, its heart and its flowers.
// HEART_AT: the heart in the tree's own space (heart_tree.py, HEART).
const vec3 HEART_AT = vec3(1.225, 4.75, 2.122);

// Two soft beats, then rest; 0..1.
float heart_beat(float t) {
	float f = fract(t / 4.2) * 4.2;
	return exp(-pow((f - 0.6) * 2.9, 2.0)) + 0.55 * exp(-pow((f - 1.45) * 2.9, 2.0));
}
