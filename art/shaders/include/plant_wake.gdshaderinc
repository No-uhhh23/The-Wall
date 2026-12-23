// The wake people leave in soft plants (scripts/plants/plant_wake.gd): a small
// texture that repeats every 16 m, a cell every 25 cm. xy = how far whoever went by
// pressed the plants there, and which way; z = when they let go of them (HELD while
// they still touch), w = how high up they walked. Plants spring back by themselves, swaying as they settle.
// Needs plant_wind (w = time) declared before it.

uniform sampler2D wake_tex : filter_nearest, repeat_enable, hint_default_black;
const float WAKE_SPAN = 16.0;

// The lean of a plant that stands at `foot`, radians towards x and z.
vec2 wake_lean(vec3 at) {
	vec2 foot = at.xz;
	vec4 w = textureLod(wake_tex, foot / WAKE_SPAN, 0.0);
	if (abs(w.x) + abs(w.y) < 0.002 || abs(at.y - w.w) > 1.1) {
		return vec2(0.0);
	}
	float age = max(plant_wind.w - w.z, 0.0);
	float beat = 7.4 + 2.2 * fract(foot.x * 3.1 + foot.y * 5.7);
	return w.xy * exp(-age * 1.75) * mix(1.0, cos(age * beat), smoothstep(0.0, 0.25, age));
}

// p bent over by `lean` about its foot; soft = how much of the lean this height takes at 1 m.
vec3 wake_bend(vec3 p, vec3 foot, vec2 lean, float supple) {
	float h = max(p.y - foot.y, 0.0);
	float a = length(lean);
	if (a < 0.001 || h <= 0.0) {
		return p;
	}
	float q = a * clamp(h * supple, 0.0, 1.0);
	p.xz += lean / a * h * sin(q);
	p.y -= h * (1.0 - cos(q));
	return p;
}
