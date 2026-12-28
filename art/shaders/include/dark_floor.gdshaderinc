// The Wall: keeps dark things readable. In sunlight, against bright ground,
// anything painted darker than about 5% came out as a flat black hole with no
// fur, folds or muscle in it. This lifts only the darkest paint, keeps a hint of its hue,
// and leaves everything brighter alone. Apply it to the plain paint, before
// creases and patterns darken it, so those still show.
vec3 dark_floor(vec3 c, float lowest) {
	c = max(c, vec3(0.0));      // paint runs below zero on the rim of a shape (MSAA), and exp() of that is a white flash
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	vec3 tint = mix((c + 0.006) / (l + 0.006), vec3(1.0), 0.55);
	return c + tint * lowest * exp(-l / lowest);
}

// 0 by day, 1 in deep night (DayNight sets it).
global uniform float night_amount;
