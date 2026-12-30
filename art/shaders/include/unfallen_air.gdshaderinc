// The air in front of the Unfallen and its spray (scripts/beyond/unfallen/unfallen.gd
// sets it every frame). By day thin haze that never hides it. After dark and in a
// storm it goes to the colour of the sky right behind it, as the land's fog does:
// the foot melts away and only the crest stands out.
uniform vec3 haze_color = vec3(0.45, 0.60, 0.80);   // linear
uniform vec3 sky_top = vec3(0.10, 0.25, 0.60);      // linear, for the sheen
uniform vec3 behind_low = vec3(0.45, 0.60, 0.80);   // the sky as it is drawn: at the horizon,
uniform vec3 behind_mid = vec3(0.35, 0.50, 0.75);   // a little up,
uniform vec3 behind_high = vec3(0.20, 0.35, 0.70);  // and high
uniform float haze_density = 0.00016;
uniform float haze_max = 0.62;
uniform float storm = 0.0;                          // how thick the weather is: 0 clear, 1 rain or worse

// The sky one would see in this direction (from the eye outward).
vec3 sky_behind(vec3 way) {
	return mix(mix(behind_low, behind_mid, smoothstep(0.0, 0.12, way.y)), behind_high, smoothstep(0.12, 0.45, way.y));
}

// How much of that air lies before a point: `y` its height, `dark` 0 day .. 1 night.
float dark_air(float dist, float y, float dark) {
	float off = smoothstep(150.0, 1100.0, dist);
	float foot = 1.0 - smoothstep(120.0, 760.0, y);
	float night_air = dark * off * (0.26 + 0.70 * foot * foot);
	float storm_air = storm * (1.0 - exp(-dist * mix(0.00062, 0.0013, foot)));
	return clamp(1.0 - (1.0 - night_air) * (1.0 - storm_air), 0.0, 0.97);
}
