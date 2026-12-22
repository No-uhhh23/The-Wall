// Water that reacts: rings, foam collars and wakes round whoever is in it.
// Shared by every water shader; the touch_* uniforms are filled by
// scripts/water/water_world.gd (counts 0 = no cost).
//
// A wake is the path actually travelled: points left behind in the water, each
// with its age. The waves run out sideways from where they were made, so the
// arms bend through a turn and fade in place; nothing swings with the body.
group_uniforms touch;
uniform float touch_strength = 1.0;
uniform vec4 touch_bounds = vec4(0.0);   // min x, min z, max x, max z of it all
uniform int touch_ring_count = 0;
uniform int touch_body_count = 0;
uniform int touch_trail_count = 0;
uniform vec4 touch_rings[20];            // x, z, age (s), strength
uniform vec4 touch_bodies[8];            // x, z, radius, strength
uniform float touch_speeds[8];           // m/s
uniform vec4 touch_trails[8];            // first point, how many, body radius, -
uniform vec4 touch_boxes[8];             // min x, min z, max x, max z of a trail
uniform vec4 touch_path[96];             // x, z, age (s), strength; oldest first
group_uniforms;

// How far out the waves of a wake have run after `age` seconds.
float wake_reach(float age, float radius, float power) {
	return radius * 0.85 + mix(0.75, 1.9, power) * (1.0 - exp(-age * 0.75)) / 0.75;
}

// What the people in the water do to it: slope in xy, foam in z.
vec3 touch_water(vec2 xz, float now) {
	vec2 s = vec2(0.0);
	float foam = 0.0;
	for (int i = 0; i < min(touch_ring_count, 20); i++) {
		vec4 r = touch_rings[i];
		vec2 d = xz - r.xy;
		float dist = length(d);
		float front = 0.15 + r.z * (1.1 + r.w * 0.7);
		float x = (dist - front) / (0.16 + r.z * 0.22 + r.w * 0.12);
		if (x > 2.5) {
			continue;
		}
		float fade = smoothstep(0.0, 0.12, r.z) * exp(-r.z * 1.3) * (1.0 - smoothstep(2.3, 3.0, r.z));
		float env = exp(-x * x);
		s -= d / max(dist, 0.05) * sin((dist - front) * 9.0 / (0.7 + r.w)) * env * fade * r.w;
		// Only real splashes leave white water.
		float white = max(r.w - 0.3, 0.0) * fade;
		foam += white * (env * 0.9 + exp(-dist * dist / (0.2 + front * front * 0.4)));
	}
	for (int i = 0; i < min(touch_body_count, 8); i++) {
		vec4 b = touch_bodies[i];
		vec2 d = xz - b.xy;
		float dist = length(d);
		if (dist > b.z + 4.0) {
			continue;
		}
		// Round the body: small waves running out, and a foam collar.
		float fast = clamp(touch_speeds[i] / 8.0, 0.0, 1.0);
		float gap = dist - b.z;
		float close = exp(-max(gap, 0.0) * 1.6) * b.w;
		s += d / max(dist, 0.05) * sin(gap * 11.0 - now * 5.5) * close * (0.12 + 0.2 * fast);
		float lip = (gap - 0.05) / 0.11;
		foam += exp(-lip * lip) * b.w * (0.45 + 0.5 * fast);
	}
	for (int i = 0; i < min(touch_trail_count, 8); i++) {
		vec4 box = touch_boxes[i];
		if (xz.x < box.x || xz.y < box.y || xz.x > box.z || xz.y > box.w) {
			continue;
		}
		int first = int(touch_trails[i].x);
		int last = first + int(touch_trails[i].y) - 1;
		float radius = touch_trails[i].z;
		// The stretch of path whose waves are passing here now, and the stretch
		// nearest by (for the churn and the waves across).
		float best = 0.0;
		vec2 arm = vec2(0.0);
		float near = 1e9;
		vec4 mid = vec4(0.0);      // age, strength, heading
		for (int k = first; k < last; k++) {
			vec4 a = touch_path[k];
			vec4 b = touch_path[k + 1];
			vec2 ab = b.xy - a.xy;
			float len2 = max(dot(ab, ab), 1e-6);
			float along = dot(xz - a.xy, ab) / len2;
			float at = clamp(along, 0.0, 1.0);
			vec4 q = mix(a, b, at);
			vec2 d = xz - q.xy;
			float dist = length(d);
			float x = (dist - wake_reach(q.z, radius, q.w)) / (0.10 + q.z * 0.13);
			// Waves leave a path sideways: past the ends of a stretch only enough
			// to close the fan on the outside of a bend.
			float past = abs(along - at) * sqrt(len2) / (0.10 + dist * 0.16);
			float show = q.w * exp(-q.z * 1.0 - past * past) * smoothstep(0.0, 0.10, q.z);
			float ridge = exp(-x * x * 0.22) * show;
			if (ridge > best) {
				best = ridge;
				arm = d / max(dist, 0.04) * (x * exp(-x * x) * 1.6 + sin(x * 3.2) * exp(-x * x * 0.22) * 0.35) * show;
			}
			if (dist < near) {
				near = dist;
				mid = vec4(q.z, q.w, ab / sqrt(len2));
			}
		}
		s -= arm * 0.95;
		float fade = mid.y * exp(-mid.x * 1.5) * smoothstep(0.0, 0.12, mid.x);
		float reach = wake_reach(mid.x, radius, mid.y);
		float inside = 1.0 - smoothstep(0.55, 1.0, near / reach);
		s += mid.zw * sin(mid.x * 13.0) * inside * fade * 0.26;
		float churn = near / (radius * 0.6 + mid.x * 0.20);
		foam += exp(-churn * churn) * fade * 0.62 * smoothstep(0.35, 0.95, mid.y);
		foam += best * best * 0.75 * smoothstep(0.35, 0.95, mid.y);
	}
	return vec3(s, foam);
}

// The same, bounded and faded out with distance: call this.
vec3 touch_at(vec2 xz, float view_dist) {
	if (touch_ring_count + touch_body_count + touch_trail_count == 0 || view_dist > 60.0
			|| xz.x < touch_bounds.x || xz.y < touch_bounds.y || xz.x > touch_bounds.z || xz.y > touch_bounds.w) {
		return vec3(0.0);
	}
	vec3 w = touch_water(xz, TIME) * touch_strength * (1.0 - smoothstep(38.0, 60.0, view_dist));
	return vec3(clamp(w.xy, vec2(-1.2), vec2(1.2)), clamp(w.z, 0.0, 1.0));
}
