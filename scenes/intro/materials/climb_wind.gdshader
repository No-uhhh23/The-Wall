shader_type spatial;
// What the wind carries past you on the climb (climb_hazards.gd): grit in streaks, dry leaves that
// tumble, thistledown that floats, and long veils of dust that run along the rock in a gust. Each instance keeps its own place in a box that goes with the
// camera; `blown` is how far the wind has gone so far, so a gust sweeps all of it along and calm lets
// it hang. INSTANCE_CUSTOM: four random numbers.
render_mode cull_disabled, diffuse_burley, specular_disabled, shadows_disabled, world_vertex_coords;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 blown = vec3(0.0);
uniform float gust = 0.0;
const vec3 BOX = vec3(19.0, 9.0, 15.0);

varying vec4 v_i;
varying flat float v_kind;      // 0 grit, 1 leaf, 2 down, 3 veil of dust
varying float v_soft;

void vertex() {
	v_i = INSTANCE_CUSTOM;
	v_kind = v_i.x < 0.07 ? 3.0 : v_i.x < 0.46 ? 0.0 : (v_i.x < 0.86 ? 1.0 : 2.0);
	float pace = v_kind < 0.5 ? 1.25 + 0.5 * v_i.y : (v_kind < 1.5 ? 0.75 + 0.4 * v_i.y : (v_kind < 2.5 ? 0.45 + 0.2 * v_i.y : 0.9 + 0.3 * v_i.y));
	vec3 home = vec3(v_i.y, v_i.z, v_i.w) * BOX;
	float t = TIME * (0.6 + v_i.z) + v_i.w * 60.0;
	vec3 at = home + blown * pace + vec3(0.0, sin(t) + 0.5 * sin(t * 2.3), cos(t * 0.8)) * (v_kind < 0.5 ? 0.15 : 0.55);
	at = mod(at - CAMERA_POSITION_WORLD, BOX) - BOX * 0.5;
	vec3 edge = smoothstep(vec3(0.5), vec3(0.40), abs(at) / BOX);
	float far = length(at);
	// calm: only a few things hang in the air
	float seen = smoothstep(0.0, 0.12, 0.10 + 1.0 * gust - fract(v_i.y * 7.31 + v_i.z * 3.7));
	float size = edge.x * edge.y * edge.z * smoothstep(0.7, 1.6, far) * seen;
	v_soft = size;
	at += CAMERA_POSITION_WORLD;
	vec2 q = UV * 2.0 - 1.0;
	vec3 to = normalize(CAMERA_POSITION_WORLD - at);
	vec3 along = normalize(vec3(1.0, 0.10, 0.16));
	if (v_kind < 0.5) {
		vec3 side = normalize(cross(along, to));
		VERTEX = at + (along * q.x * (0.02 + 0.26 * gust) + side * q.y * 0.0085) * size * (0.7 + v_i.w);
		NORMAL = to;
	} else if (v_kind < 1.5) {
		vec3 a = normalize(vec3(v_i.y - 0.5, 0.4, v_i.z - 0.5));
		float w = t * 1.7 + (blown.x * 0.9) * (0.5 + v_i.w);
		vec3 b = normalize(cross(a, vec3(0.0, 0.0, 1.0)));
		vec3 c = cross(a, b);
		vec3 u = b * cos(w) + c * sin(w);
		vec3 n = c * cos(w) - b * sin(w);
		vec3 l = a * q.y * 0.052 + u * q.x * 0.034 + n * (abs(q.x) * 0.015 - q.y * q.y * 0.018);
		VERTEX = at + l * size * (0.8 + 0.9 * v_i.w);
		NORMAL = normalize(n + vec3(0.0, 0.5, 0.0));
	} else if (v_kind > 2.5) {
		vec3 side = normalize(cross(along, to));
		VERTEX = at + along * q.x * (1.6 + 1.8 * v_i.w) + side * q.y * (0.28 + 0.35 * v_i.y);
		v_soft = edge.x * edge.y * edge.z * smoothstep(1.5, 4.5, far) * smoothstep(0.25, 0.9, gust);
		if (v_soft < 0.01) VERTEX = at;
		NORMAL = normalize(to + vec3(0.0, 1.0, 0.0));
	} else {
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
		VERTEX = at + (side * q.x + cross(to, side) * q.y) * 0.040 * size;
		NORMAL = normalize(to + vec3(0.0, 1.0, 0.0));
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	vec3 c;
	if (v_kind < 0.5) {
		a = (1.0 - p.x * p.x) * (1.0 - p.y * p.y) * 0.75;
		c = mix(vec3(0.36, 0.25, 0.16), vec3(0.62, 0.50, 0.36), v_i.z);
	} else if (v_kind < 1.5) {
		float half_wide = (1.0 - p.y * p.y) * (0.72 + 0.2 * sin(p.y * 9.0 + v_i.w * 20.0));
		a = smoothstep(half_wide, half_wide - 0.12, abs(p.x));
		c = mix(vec3(0.30, 0.13, 0.04), vec3(0.46, 0.35, 0.10), v_i.z) * (0.65 + 0.35 * smoothstep(0.02, 0.10, abs(p.x)));
		BACKLIGHT = c * 0.6;
	} else if (v_kind > 2.5) {
		// combed into strands, thin at both ends
		float comb = sn_noise(vec2(UV.x * 1.6 + v_i.w * 30.0, UV.y * 7.0 + 0.8 * sin(UV.x * 5.0 + v_i.z * 9.0)));
		float body = (1.0 - p.x * p.x) * (1.0 - p.y * p.y);
		a = body * body * smoothstep(0.30, 0.85, comb) * 0.42;
		c = mix(vec3(0.66, 0.52, 0.37), vec3(0.80, 0.70, 0.56), v_i.z);
	} else {
		float r = length(p);
		float ray = abs(sin(atan(p.y, p.x) * 7.0 + v_i.w * 9.0));
		a = smoothstep(1.0, 0.1, r) * mix(0.25, 1.0, smoothstep(0.80, 1.0, ray)) + smoothstep(0.16, 0.06, r);
		c = vec3(0.90, 0.87, 0.78);
		BACKLIGHT = vec3(0.5);
	}
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0) * min(v_soft, 1.0);
	ROUGHNESS = 1.0;
}
