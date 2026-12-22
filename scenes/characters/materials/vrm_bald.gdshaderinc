// The fringe of a balding man: where it ends, and how it lies. Shared by the hair
// (vrm_toon) and its ink line (vrm_outline). p is a point of the rest pose.

// Metres above the hairline: ear height at the temples, a little higher at the back.
float bald_over(vec3 p, float line_y, float mid_z) {
	return p.y - line_y + (p.z - mid_z) * 0.28;
}

// How far round the head a point is, in strands.
float bald_round(vec3 p, float mid_z) {
	return atan(p.x, p.z - mid_z) * 26.0;
}

// The edge is made of locks of uneven length (metres).
float bald_locks(vec3 p, float mid_z) {
	float a = bald_round(p, mid_z);
	return abs(sin(a)) * 0.007 + abs(sin(a * 2.7 + 1.3)) * 0.004 - 0.008;
}

// Drawn in toward the skull as it nears the edge, so it doesn't stand up like a rim.
float bald_lie(vec3 p, float line_y, float mid_z) {
	return 0.015 * smoothstep(-0.09, 0.005, bald_over(p, line_y, mid_z));
}

// Light and dark from strand to strand.
float bald_strands(vec3 p, float mid_z) {
	float a = bald_round(p, mid_z);
	return 0.88 + 0.07 * sin(a * 2.3 + sin(a * 0.31 + p.y * 30.0) * 2.0) + 0.05 * sin(a * 7.1 + p.y * 55.0);
}

// Under a hat (positions in model space, z forward). Its brim dips at the back by this much.
const float HAT_DIP = 0.08;

// How far to move a point of a tied-back tail so that it leaves the head below the
// brim: the higher up the tail, the closer it is drawn in to the back of the head.
vec3 under_hat(vec3 p, float line_y, float mid_z) {
	float t = smoothstep(line_y - HAT_DIP - 0.16, line_y - HAT_DIP, p.y);
	return vec3(-p.x * 0.35 * t, 0.0, ((mid_z - 0.10) - p.z) * t);
}
