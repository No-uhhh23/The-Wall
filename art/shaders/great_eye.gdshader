shader_type spatial;
// The ball of the great eye in the Wall (scripts/story/great_eye.gd): dark and wet, an amber iris
// sunk under a clear dome, a black rim, a slit that opens and closes a little as it breathes.
// Local +Z looks out; `gaze` is where the iris is.
render_mode cull_back, diffuse_burley, specular_schlick_ggx, ambient_light_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 amber : source_color = vec3(1.0, 0.5, 0.12);
uniform vec3 gaze = vec3(0.0, 0.0, 1.0);
uniform float how_open = 1.0;
uniform vec2 half_size = vec2(56.0, 21.0);
uniform float ball = 70.0;
varying vec3 v_p;
varying vec3 v_eye;

const float IRIS = 0.335;

void vertex() {
	v_p = VERTEX;
	v_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// Veins from the corner of the eye towards the iris, each thinning out where it ends: `many`
// lanes over the height of the ball, that wind together and draw closer near the corner.
float vein(vec2 p, float many, float seed, float thick) {
	float x = abs(p.x);
	float y = p.y * many / (1.45 - 0.75 * x) + (p.x < 0.0 ? 40.5 : 0.0) + seed * 7.0;
	y += 1.5 * (sn_noise(vec2(x * 8.0 + seed, seed)) - 0.5) + 1.1 * (sn_noise(vec2(x * 21.0, y * 0.7)) - 0.5) + 0.4 * (sn_noise(vec2(x * 60.0, y)) - 0.5);
	float start = mix(0.30, 0.62, sn_hash(vec2(floor(y), seed)));
	float grown = clamp((x - start) / (0.80 - start), 0.0, 1.0);
	float wide = thick * grown;
	return (1.0 - smoothstep(wide * 0.45, wide + 0.02, abs(fract(y) - 0.5))) * smoothstep(0.0, 0.12, grown);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 p = normalize(v_p);
	vec3 g = normalize(gaze);
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), g));
	vec3 u = cross(g, r);
	vec2 q = vec2(dot(p, r), dot(p, u));
	// The iris lies under the dome: what is seen of it shifts with where you stand.
	vec3 to_eye = normalize(v_eye - v_p);
	vec2 slant = vec2(dot(to_eye, r), dot(to_eye, u)) / max(dot(to_eye, g), 0.35);
	float dome = 1.0 - smoothstep(IRIS * 0.7, IRIS * 1.02, length(q));
	vec2 i = q - slant * 0.050 * dome;
	vec2 hole = q - slant * 0.085 * dome;
	float d = length(i) / IRIS;
	float a = atan(i.y, i.x);
	float fib = sn_noise(vec2(a * 14.0, d * 3.0)) * 0.55 + sn_noise(vec2(a * 37.0, d * 5.0 + 7.0)) * 0.45;
	float knot = sn_noise(vec2(a * 5.0, d * 6.0) + fib);

	// The white is not white: old and yellowed round the iris, raw towards the corners, stained
	// in patches, with veins creeping in.
	float n = sn_fbm(p.xy * 5.0);
	float stain = sn_fbm(p.xy * vec2(15.0, 21.0) + 3.0);
	float raw = smoothstep(0.34, 0.78, abs(p.x) + (n - 0.5) * 0.22);
	vec3 white = mix(vec3(0.40, 0.29, 0.17), vec3(0.17, 0.095, 0.070), smoothstep(0.30, 0.72, n));
	white *= 0.40 + 1.15 * stain;
	white = mix(white, vec3(0.25, 0.050, 0.036) * (0.6 + 0.8 * stain), raw * 0.75);
	float veins = max(vein(p.xy, 9.0, 1.0, 0.22), max(vein(p.xy, 17.0, 5.0, 0.20) * 0.9, vein(p.xy, 34.0, 11.0, 0.20) * 0.6));
	white = mix(white, vec3(0.17, 0.006, 0.005), veins * mix(0.60, 1.0, raw));

	// Amber: hot at the slit, deep and brown to the rim, spokes and a ragged collar round the hole.
	float collar = smoothstep(0.30, 0.44, d + (fib - 0.5) * 0.34);
	vec3 hot = mix(amber, vec3(1.0, 0.86, 0.45), 0.42);
	vec3 iris = mix(hot, amber * vec3(0.80, 0.66, 0.60), collar);
	iris = mix(iris, amber * vec3(0.26, 0.13, 0.08), smoothstep(0.55, 0.98, d + (fib - 0.5) * 0.22));
	iris *= 0.34 + 1.05 * fib;
	iris *= 1.0 - 0.35 * smoothstep(0.45, 0.85, knot) * collar;
	iris *= 1.0 - 0.94 * smoothstep(0.84, 1.0, d);

	float breath = 0.5 + 0.5 * sin(TIME * 0.37) * sin(TIME * 0.23 + 1.0);
	vec2 s = vec2(hole.x / mix(0.034, 0.058, breath), hole.y / (IRIS * 0.86));
	float slit = 1.0 - smoothstep(0.86, 1.10, abs(s.x) + s.y * s.y + (fib - 0.5) * 0.10);
	iris *= 1.0 - slit;

	float on = 1.0 - smoothstep(0.96, 1.03, d);
	vec3 c = mix(white * (1.0 - 0.85 * smoothstep(1.35, 1.0, d)), iris, on);

	// Shade under the lids, deepest under the upper one, and the wet line along them.
	float w = sqrt(max(1.0 - pow(v_p.x / half_size.x, 2.0), 0.0));
	float bow = pow(w, 1.24);
	float mid = (-4.0 + v_p.x * 0.07 - 5.0 * w * w) * (1.0 - how_open * 0.5);
	float up = mid + half_size.y * 1.12 * bow * how_open - v_p.y;
	float low = v_p.y - mid + half_size.y * 0.95 * bow * how_open;
	float shade = smoothstep(-1.0, 13.0, up) * smoothstep(-1.0, 6.0, low);
	c *= mix(0.10, 1.0, shade);
	float wet = (1.0 - smoothstep(0.4, 1.8, abs(low - 1.6))) * 0.5;

	// The sky in it, bent small and high, as in any wet round thing.
	vec3 nw = normalize(mat3(MODEL_MATRIX) * p);
	vec3 vw = normalize(mat3(MODEL_MATRIX) * (v_p - v_eye));
	vec3 m = reflect(vw, nw);
	float gleam = smoothstep(0.02, 0.0, length((q - vec2(-0.105, 0.135)) * vec2(1.0, 1.5)) - 0.030 - 0.012 * n) * 0.9
		+ smoothstep(0.012, 0.0, length(q - vec2(0.10, -0.11)) - 0.010) * 0.35;
	float edge = pow(1.0 - clamp(dot(-vw, nw), 0.0, 1.0), 3.0) * 0.18;

	ALBEDO = c * 0.55;
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
	EMISSION = iris * on * mix(0.12, 1.0, shade) * 1.35
		+ white * (1.0 - on) * shade * 0.30
		+ vec3(0.80, 0.90, 1.0) * ((gleam * smoothstep(3.0, 7.0, up) + wet * 0.35 + edge * shade) * 0.8);
	// Its own thin haze: storm, rain and fog take the Wall round it, never the eye.
	FOG = vec4(0.36, 0.36, 0.42, 0.10);
}      // FIRST_PASS
}
