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

// Moonlight caught by a dark coat, brightest from above: a black hound on moonlit
// grass is dark blue with a back and flanks, not a hole. Add it to EMISSION.
// Only dark paint takes it: pale bone and iron have the moon itself, and glowed white with more.
// c = the finished paint, up = how far the surface faces the sky (-1..1).
vec3 moon_fill(vec3 c, float up) {
	c = max(c, vec3(0.0));
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	return mix(vec3(l), c, 0.5) * vec3(0.62, 0.8, 1.0) * night_amount * 2.8 * exp(-12.0 * l) * mix(0.3, 1.0, smoothstep(-0.4, 0.9, up));
}
