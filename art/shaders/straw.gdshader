shader_type spatial;
// Straw laid by hand: thatch, ricks, litter on a byre floor (straw_roof.gd). Every strand has its own colour and ends
// where it ends. UV.x: metres across the strands (a whole number of 10 more for another handful), UV.y: 0 where the
// handful goes in under the one above, 1 at its tips. Below 0 nothing is cut off (whole faces of straw).
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec3 fresh : source_color = vec3(0.60, 0.47, 0.25);
uniform vec3 old : source_color = vec3(0.40, 0.345, 0.255);
uniform vec3 dark : source_color = vec3(0.155, 0.118, 0.075);
uniform float soot = 0.0;          // kept over a fire for a hundred years
uniform float moss = 1.0;

varying vec3 v_at;
varying float v_up;
global uniform vec2 rain_wet;

float h1(float n) { return fract(sin(n * 127.1 + 11.7) * 43758.5453); }
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float soft(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

void fragment() {
	// strands as wide as a pixel can show: two or three together when seen from afar
	float w = max(length(vec2(dFdx(UV.x), dFdy(UV.x))), 1e-5);
	float wide = 0.0055 * max(1.0, exp2(ceil(log2(w / 0.0035))));
	float lean = (h1(floor(UV.x / 0.05)) - 0.5) * 0.030;
	float x = (UV.x + lean * UV.y) / wide;
	float id = floor(x);
	float f = fract(x) - 0.5;
	float a = h1(id);
	float b = h1(id + 51.3);
	float ends = 1.0 - a * a * 0.42 - 0.10 * h1(floor(x / 7.0));
	if (UV.y > ends) { discard; }
	float t = max(UV.y, 0.0);

	float age = soft(v_at * 0.55);
	float spot = soft(v_at * 2.3 + 7.0);
	vec3 col = mix(old, fresh, clamp(b * 0.75 + (age - 0.5) * 1.3 + 0.05, 0.0, 1.0));
	col *= 0.72 + 0.56 * a;
	col = mix(col, dark, smoothstep(0.34, 0.5, abs(f)) * 0.75);                        // between one strand and the next
	col = UV.y < 0.0 ? col * 0.8 : mix(dark * 1.3, col, smoothstep(-0.05, 0.55, t));      // in the shade of the course above
	col *= 1.0 + 0.16 * smoothstep(ends - 0.14, ends, t) * step(0.0, UV.y);
	// it rots from where the wet sits
	float wet = smoothstep(0.50, 0.78, age * 0.6 + spot * 0.5) * smoothstep(0.1, 0.5, v_up);
	col = mix(col, col * vec3(0.55, 0.52, 0.47), wet * 0.8);
	float green = moss * smoothstep(0.56, 0.72, soft(v_at * 1.1 + 3.0) * 0.7 + spot * 0.35) * smoothstep(0.15, 0.6, v_up);
	col = mix(col, vec3(0.145, 0.165, 0.055) * (0.6 + 0.9 * b), green * 0.72);
	col = mix(col, vec3(0.055, 0.045, 0.036) * (0.7 + 0.9 * b), soot);

	ALBEDO = col * mix(1.0, 0.68, rain_wet.x * smoothstep(0.1, 0.5, v_up));
	ROUGHNESS = mix(0.86, 0.6, rain_wet.x);
	SPECULAR = 0.22;
	AO = UV.y < 0.0 ? 0.8 : mix(0.45, 1.0, smoothstep(0.0, 0.6, t));
	AO_LIGHT_AFFECT = 0.3;
	// each strand is round
	vec3 across = dFdx(UV.x) * dFdx(VERTEX) + dFdy(UV.x) * dFdy(VERTEX);
	float far = smoothstep(0.010, 0.0045, wide);
	NORMAL = normalize(NORMAL + normalize(across + vec3(1e-6)) * f * 1.2 * mix(0.25, 1.0, far));
}
